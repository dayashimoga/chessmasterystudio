import 'dart:convert';
import 'dart:io';

import 'package:chess_mastery_studio/src/adaptive/adaptive_models.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/onboarding/onboarding_models.dart';
import 'package:chess_mastery_studio/src/openings/master_games_controller.dart';
import 'package:chess_mastery_studio/src/openings/master_games_models.dart';
import 'package:chess_mastery_studio/src/openings/prep_notebook_models.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/storage/storage_models.dart';
import 'package:chess_mastery_studio/src/storage/storage_sync_controller.dart';
import 'package:chess_mastery_studio/src/storage/studio_database.dart';
import 'package:chess_mastery_studio/src/ui/studio_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;

String _resolveNativeLibraryPath() {
  final List<String> candidates = <String>[
    if (Platform.isWindows) ...<String>[
      '../target/release/studio_ffi.dll',
      '../target/debug/studio_ffi.dll',
      'target/release/studio_ffi.dll',
      'target/debug/studio_ffi.dll',
    ] else if (Platform.isMacOS) ...<String>[
      '../target/release/libstudio_ffi.dylib',
      '../target/debug/libstudio_ffi.dylib',
    ] else ...<String>[
      '../target/release/libstudio_ffi.so',
      '../target/debug/libstudio_ffi.so',
    ],
  ];
  for (final String path in candidates) {
    if (File(path).existsSync()) {
      return path;
    }
  }
  throw StateError('Compiled studio_ffi shared library not found.');
}

void main() {
  late StudioBridge bridge;

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Subphase 11.1 Drift SQLite Hardening, Backup/Export & Sync Engine',
      () {
    test(
      'persists records transactionally in SQLite, verifies integrity, exports checksummed backups, and merges sync bundles',
      () async {
        final StudioDatabase db = StudioDatabase.inMemory();
        addTearDown(() async => db.close());

        expect(await db.verifyIntegrity(), equals('ok'));

        await db.upsertFsrsCard(
          const FsrsCardStateDto(
            cardId: 'tactic:pin_01',
            topicTag: 'pin',
            stability: 3.0,
            difficulty: 5.0,
            reps: 1,
            lapses: 0,
            elapsedDays: 0.0,
            scheduledDays: 3,
            dueDay: 15,
            lastReviewDay: 12,
            lastRating: FsrsRatingDto.good,
          ),
        );
        await db.upsertStudyNote(
          const StudyNotebookNoteDto(
            id: 'note_local_1',
            title: 'Local Pin Motif',
            fen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
            tag: 'opening',
            body: 'Pin on c6 knight with Bb5.',
          ),
        );
        await db.upsertSavedPgn(
          const SavedPgnEntryDto(
            id: 'pgn_local_1',
            title: 'Mini Ruy Lopez',
            white: 'Alice',
            black: 'Bob',
            result: '*',
            pgn: '1. e4 e5 2. Nf3 Nc6 3. Bb5 *',
            updatedAtEpochMs: 1000,
          ),
        );

        final Map<String, int> counts = await db.tableCounts();
        expect(counts['fsrs_cards'], equals(1));
        expect(counts['study_notes'], equals(1));
        expect(counts['saved_pgns'], equals(1));

        // Build remote bundle via Rust & test corrupted checksum rejection
        final int remoteNewerTs =
            DateTime.now().millisecondsSinceEpoch + 60000;
        final StudioSyncBundleDto remoteBundle = await bridge.exportSyncBundle(
          bundleId: 'remote_b1',
          deviceId: 'tablet_device',
          exportedAtEpochMs: remoteNewerTs,
          payload: StudioSyncPayloadDto(
            fsrsCards: const <FsrsCardStateDto>[
              FsrsCardStateDto(
                cardId: 'tactic:pin_01',
                topicTag: 'pin',
                stability: 8.5,
                difficulty: 4.5,
                reps: 3,
                lapses: 0,
                elapsedDays: 4.0,
                scheduledDays: 9,
                dueDay: 24,
                lastReviewDay: 15,
                lastRating: FsrsRatingDto.easy,
              ),
            ],
            studyNotes: const <StudyNotebookNoteDto>[
              StudyNotebookNoteDto(
                id: 'note_remote_2',
                title: 'Remote Lucena Reminder',
                fen: '3K4/3P4/5k2/8/8/8/1R6/3r4 w - - 0 1',
                tag: 'endgame',
                body: 'Bridge on 4th rank.',
              ),
            ],
            settings: StudioSettingsSnapshotDto(
              themePreset: 'wooden',
              syncEndpointUrl: 'https://sync.example.org/studio',
              updatedAtEpochMs: remoteNewerTs,
            ),
          ),
        );
        final String remoteJson = jsonEncode(remoteBundle.toJson());
        final String tamperedJson = remoteJson.replaceFirst(
          remoteBundle.checksumFnv1a64,
          'ffffffffffffffff',
        );

        await expectLater(
          bridge.verifyAndMergeSyncBundle(
            localPayload: await db.loadFullPayload(),
            incomingBundleJson: tamperedJson,
            mergeBundleId: 'bad_merge',
            mergeDeviceId: 'local_pc',
            mergedAtEpochMs: 4000,
          ),
          throwsA(isA<BridgeException>()),
        );

        await db.saveSettings(
          const StudioSettingsSnapshotDto(
            appThemeMode: 'dark',
            themePreset: 'classic',
            customThemeJson: '{"dark_square":4280303712}',
            updatedAtEpochMs: 1000,
          ),
        );

        // Optional self-hosted endpoint sync merges cleanly into SQLite
        Uri? postedUri;
        Map<String, dynamic>? postedOutgoingSettings;
        final StorageSyncController storageCtrl = StorageSyncController(
          bridge: bridge,
          database: db,
          customSyncPost: (Uri uri, String body) async {
            postedUri = uri;
            final Map<String, dynamic> decoded =
                jsonDecode(body) as Map<String, dynamic>;
            postedOutgoingSettings =
                (decoded['payload'] as Map<String, dynamic>)['settings']
                    as Map<String, dynamic>;
            return remoteJson;
          },
        );
        addTearDown(storageCtrl.dispose);

        final SyncMergeReportDto? report =
            await storageCtrl.syncWithSelfHostedEndpoint(
          rawEndpointUrl: 'https://sync.example.org/studio',
        );
        expect(postedUri?.host, equals('sync.example.org'));
        expect(postedOutgoingSettings?['app_theme_mode'], equals('dark'));
        expect(
          postedOutgoingSettings?['custom_theme_json'],
          equals('{"dark_square":4280303712}'),
        );
        expect(report, isNotNull);
        expect(report!.totalCards, equals(1));
        expect(report.totalNotes, equals(2));
        expect(report.totalPgns, equals(1));

        final List<FsrsCardStateDto> persistedCards = await db.loadFsrsCards();
        expect(persistedCards.single.reps, equals(3));
        final StudioSettingsSnapshotDto persistedSettings =
            await db.loadSettings();
        expect(persistedSettings.themePreset, equals('wooden'));
      },
    );

    testWidgets(
      'StudioShell opens Offline SQLite & Sync panel, verifies DB, exports backup, and merges JSON cleanly',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1366, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final StudioDatabase db = StudioDatabase.inMemory();
        addTearDown(() async => db.close());
        await db.upsertStudyNote(
          const StudyNotebookNoteDto(
            id: 'widget_note_1',
            title: 'Persisted Widget Note',
            fen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
            tag: 'general',
            body: 'Survives session restart cleanly.',
          ),
        );

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        final StorageSyncController storageCtrl = StorageSyncController(
          bridge: bridge,
          database: db,
        );
        await tester.runAsync(() async {
          await session.initialize();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              storageController: storageCtrl,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_storage_sync_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('open_storage_sync_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('storage_sync_panel')),
          findsOneWidget,
        );
        expect(find.text('SQLite Integrity: ok'), findsOneWidget);
        expect(find.textContaining('Notes: 1'), findsOneWidget);

        // Export Backup JSON
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('storage_export_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('storage_export_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();

        expect(storageCtrl.lastExportedBundle, isNotNull);
        expect(
          find.textContaining('Exported checksummed backup'),
          findsOneWidget,
        );

        // Verify & Merge exported backup cleanly
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('storage_import_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('storage_import_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Merged sync bundle'), findsOneWidget);

        await tester.runAsync(() async {
          storageCtrl.dispose();
          session.dispose();
        });
      },
    );

    test(
      'upgrades legacy v1 SQLite database non-destructively to v2, preserves all user data, and syncs Video/Onboarding/GM state via LWW',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('cms_migrate_v1_v2_');
        final String dbPath =
            '${tempDir.path}${Platform.pathSeparator}legacy_v1.sqlite';
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        // 1. Construct an authentic Stage 7/8 v1 SQLite database (`user_version = 1`)
        // without v2 columns (`updated_at_epoch_ms` on study_notes/custom_repertoires)
        // and without `video_export_presets`.
        final raw_sqlite.Database v1Db = raw_sqlite.sqlite3.open(dbPath);
        try {
          v1Db.execute('''
            CREATE TABLE fsrs_cards (
              card_id TEXT PRIMARY KEY,
              topic_tag TEXT NOT NULL,
              stability REAL NOT NULL,
              difficulty REAL NOT NULL,
              reps INTEGER NOT NULL,
              lapses INTEGER NOT NULL,
              elapsed_days REAL NOT NULL,
              scheduled_days INTEGER NOT NULL,
              due_day INTEGER NOT NULL,
              last_review_day INTEGER NOT NULL,
              last_rating TEXT
            );
            CREATE TABLE telemetry_events (
              event_id TEXT PRIMARY KEY,
              phase TEXT NOT NULL,
              motif TEXT NOT NULL,
              correct INTEGER NOT NULL,
              severity_win_loss_pct REAL NOT NULL,
              solve_time_ms INTEGER NOT NULL,
              hints_used INTEGER NOT NULL,
              recorded_day INTEGER NOT NULL
            );
            CREATE TABLE study_notes (
              id TEXT PRIMARY KEY,
              title TEXT NOT NULL,
              fen TEXT NOT NULL,
              tag TEXT NOT NULL,
              body TEXT NOT NULL,
              line_pgn TEXT
            );
            CREATE TABLE custom_repertoires (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              side TEXT NOT NULL,
              root_id INTEGER NOT NULL,
              line_count INTEGER NOT NULL,
              transposition_count INTEGER NOT NULL,
              nodes_json TEXT NOT NULL
            );
            CREATE TABLE saved_pgns (
              id TEXT PRIMARY KEY,
              title TEXT NOT NULL,
              white TEXT NOT NULL,
              black TEXT NOT NULL,
              result TEXT NOT NULL,
              pgn TEXT NOT NULL,
              updated_at_epoch_ms INTEGER NOT NULL
            );
            CREATE TABLE app_settings (
              settings_key TEXT PRIMARY KEY,
              payload_json TEXT NOT NULL,
              updated_at_epoch_ms INTEGER NOT NULL
            );
            CREATE TABLE gm_game_progress (
              game_id TEXT PRIMARY KEY,
              study_mode TEXT NOT NULL,
              last_ply INTEGER NOT NULL,
              completed INTEGER NOT NULL,
              prediction_attempts INTEGER NOT NULL,
              prediction_correct INTEGER NOT NULL,
              accuracy_pct REAL NOT NULL,
              updated_at_epoch_ms INTEGER NOT NULL
            );
            CREATE TABLE gm_game_bookmarks (
              bookmark_id TEXT PRIMARY KEY,
              game_id TEXT NOT NULL,
              ply INTEGER NOT NULL,
              fen TEXT NOT NULL,
              label TEXT NOT NULL,
              created_at_epoch_ms INTEGER NOT NULL
            );
            CREATE TABLE gm_game_notes (
              note_id TEXT PRIMARY KEY,
              game_id TEXT NOT NULL,
              ply INTEGER NOT NULL,
              fen TEXT NOT NULL,
              body TEXT NOT NULL,
              updated_at_epoch_ms INTEGER NOT NULL
            );
            CREATE TABLE gm_offline_packs (
              pack_id TEXT PRIMARY KEY,
              era TEXT NOT NULL,
              title TEXT NOT NULL,
              game_count INTEGER NOT NULL,
              downloaded INTEGER NOT NULL,
              bytes_size INTEGER NOT NULL,
              updated_at_epoch_ms INTEGER NOT NULL
            );
          ''');
          v1Db.execute('''
            INSERT INTO study_notes (id, title, fen, tag, body, line_pgn)
            VALUES (
              'v1_note',
              'Legacy v1 Fork Note',
              'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
              'tactics',
              'Preserved across v1->v2 migration',
              '1. e4 e5 *'
            );
            INSERT INTO fsrs_cards (
              card_id, topic_tag, stability, difficulty, reps, lapses,
              elapsed_days, scheduled_days, due_day, last_review_day, last_rating
            ) VALUES ('v1_card', 'pin', 4.5, 4.8, 3, 0, 2.0, 5, 18, 13, 'good');
            INSERT INTO gm_game_progress (
              game_id, study_mode, last_ply, completed, prediction_attempts,
              prediction_correct, accuracy_pct, updated_at_epoch_ms
            ) VALUES ('morphy_opera_1858', 'guess_move', 24, 1, 3, 3, 100.0, 5000);
            INSERT INTO app_settings (settings_key, payload_json, updated_at_epoch_ms)
            VALUES ('onboarding_state', '{"completed":true,"skill_level":"advanced","updated_at_epoch_ms":4000}', 4000);
          ''');
          v1Db.execute('PRAGMA user_version = 1;');
        } finally {
          v1Db.close();
        }

        // 2. Open with StudioDatabase (v2) -> non-destructive migration runs cleanly.
        final StudioDatabase upgradedDb = StudioDatabase.openFile(dbPath);
        try {
          expect(await upgradedDb.verifyIntegrity(), equals('ok'));
          final versionRow =
              await upgradedDb.customSelect('PRAGMA user_version').getSingle();
          expect(versionRow.read<int>('user_version'), equals(2));

          // All v1 user rows remain intact!
          final List<StudyNotebookNoteDto> notes =
              await upgradedDb.loadStudyNotes();
          expect(notes.length, equals(1));
          expect(notes.first.title, equals('Legacy v1 Fork Note'));

          final List<FsrsCardStateDto> cards = await upgradedDb.loadFsrsCards();
          expect(cards.length, equals(1));
          expect(cards.first.reps, equals(3));

          final List<GmGameProgressDto> gm =
              await upgradedDb.loadGmGameProgressAll();
          expect(gm.length, equals(1));
          expect(gm.first.completed, isTrue);

          final OnboardingStateDto onboarding =
              await upgradedDb.loadOnboardingState();
          expect(onboarding.completed, isTrue);
          expect(onboarding.skillLevel, equals(OnboardingSkillLevel.advanced));

          // v2 column & table additions verified!
          final studyNoteCols = await upgradedDb
              .customSelect('PRAGMA table_info(study_notes)')
              .get();
          expect(
            studyNoteCols.any((r) => r.read<String>('name') == 'updated_at_epoch_ms'),
            isTrue,
          );

          // Base workspace settings on Device A were untouched at t=5000, while
          // Video preset was saved at t=10000; LWW effective timestamp must reflect 10000!
          await upgradedDb.saveSettings(
            const StudioSettingsSnapshotDto(
              themePreset: 'classic',
              updatedAtEpochMs: 5000,
            ),
          );
          await upgradedDb.saveVideoSettings(
            const VideoSettingsSnapshotDto(
              aspect: 'portrait9x16',
              resolution: 'fullHd1080p',
              fps: 30,
              updatedAtEpochMs: 10000,
            ),
          );
          final VideoSettingsSnapshotDto loadedVideo =
              await upgradedDb.loadVideoSettings();
          expect(loadedVideo.aspect, equals('portrait9x16'));
          expect(loadedVideo.fps, equals(30));

          // Full sync payload roundtrip preserves Onboarding + Video defaults + effective t=10000!
          final StudioSyncPayloadDto full = await upgradedDb.loadFullPayload();
          expect(full.settings.onboardingCompleted, isTrue);
          expect(full.settings.onboardingSkillLevel, equals('advanced'));
          expect(full.settings.videoDefaultsJson, contains('portrait9x16'));
          expect(full.settings.updatedAtEpochMs, equals(10000));

          final StudioSyncBundleDto bundle = await bridge.exportSyncBundle(
            bundleId: 'b_v2_1',
            deviceId: 'device_a',
            exportedAtEpochMs: 10000,
            payload: full,
          );
          await upgradedDb.close();

          final StudioDatabase deviceB = StudioDatabase.inMemory();
          try {
            // Device B has conflicting settings at t=6000 (< Device A video t=10000).
            const StudioSyncPayloadDto deviceBStaleLocal = StudioSyncPayloadDto(
              settings: StudioSettingsSnapshotDto(
                themePreset: 'wooden',
                onboardingCompleted: false,
                updatedAtEpochMs: 6000,
              ),
            );
            final SyncMergeReportDto report = await bridge.verifyAndMergeSyncBundle(
              localPayload: deviceBStaleLocal,
              incomingBundleJson: jsonEncode(bundle.toJson()),
              mergeBundleId: 'm_v2_1',
              mergeDeviceId: 'device_b',
              mergedAtEpochMs: 11000,
            );
            await deviceB.replaceFullPayload(report.mergedBundle.payload);

            final OnboardingStateDto bOnboard =
                await deviceB.loadOnboardingState();
            expect(bOnboard.completed, isTrue);
            expect(bOnboard.skillLevel, equals(OnboardingSkillLevel.advanced));
            final VideoSettingsSnapshotDto bVideo =
                await deviceB.loadVideoSettings();
            expect(bVideo.aspect, equals('portrait9x16'));
            expect(bVideo.fps, equals(30));
          } finally {
            await deviceB.close();
          }
        } finally {
          await upgradedDb.close();
        }
      },
    );

    test(
      'WebStoreBackend roundtrips all StudioDatabase entities including GM packs and MasterGamesController stays resilient on DB error',
      () async {
        final StudioBridge bridge = createStudioBridge(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );
        await bridge.ensureInitialized();

        final StudioDatabase webDb = StudioDatabase.inMemoryWebStore();
        try {
          expect(await webDb.verifyIntegrity(), equals('ok'));

          await webDb.upsertFsrsCard(
            const FsrsCardStateDto(
              cardId: 'card_web_1',
              topicTag: 'tactics',
              stability: 3.5,
              difficulty: 4.2,
              reps: 2,
              lapses: 0,
              elapsedDays: 1,
              scheduledDays: 4,
              dueDay: 14,
              lastReviewDay: 10,
              lastRating: FsrsRatingDto.good,
            ),
          );
          await webDb.upsertGmGameProgress(
            const GmGameProgressDto(
              gameId: 'reti_bogoljubow_1924',
              studyMode: 'guess_the_move',
              lastPly: 12,
              completed: true,
              predictionAttempts: 6,
              predictionCorrect: 5,
              accuracyPct: 83.3,
              updatedAtEpochMs: 5000,
            ),
          );
          await webDb.upsertGmGameBookmark(
            const GmGameBookmarkDto(
              bookmarkId: 'bm_1',
              gameId: 'reti_bogoljubow_1924',
              ply: 12,
              fen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
              label: 'Queen-knight blockade',
              createdAtEpochMs: 5001,
            ),
          );
          await webDb.upsertGmGameNote(
            const GmGameNoteDto(
              noteId: 'gn_1',
              gameId: 'reti_bogoljubow_1924',
              ply: 12,
              fen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
              body: 'Hypermodern flank control',
              updatedAtEpochMs: 5002,
            ),
          );
          await webDb.upsertGmOfflinePack(
            const GmOfflinePackDto(
              packId: 'pack_hypermodern',
              era: MasterGameEraDto.hypermodern,
              title: 'Hypermodern Classics Pack',
              gameCount: 3,
              downloaded: true,
              bytesSize: 2200,
              updatedAtEpochMs: 5003,
            ),
          );

          final Map<String, int> counts = await webDb.tableCounts();
          expect(counts['fsrs_cards'], equals(1));
          expect(counts['gm_game_progress'], equals(1));
          expect(counts['gm_game_bookmarks'], equals(1));
          expect(counts['gm_game_notes'], equals(1));
          expect(counts['gm_offline_packs'], equals(1));

          final StudioSyncPayloadDto payload = await webDb.loadFullPayload();
          expect(payload.fsrsCards.length, equals(1));
          expect(payload.gmGameProgress.length, equals(1));
          expect(payload.gmGameBookmarks.length, equals(1));
          expect(payload.gmGameNotes.length, equals(1));
          expect(payload.gmOfflinePacks.length, equals(1));

          // Verify MasterGamesController initializes cleanly against WebStore.
          final MasterGamesController gmWeb = MasterGamesController(
            bridge: bridge,
            database: webDb,
          );
          await gmWeb.ensureLoaded(force: true);
          expect(gmWeb.games.length, equals(18));
          expect(gmWeb.completedGamesCount, equals(1));
          expect(gmWeb.errorMessage, isNull);
          gmWeb.dispose();
        } finally {
          await webDb.close();
        }

        // Verify MasterGamesController still loads all 18 games even if DB throws.
        final _FailingGmStudioDatabase failingDb = _FailingGmStudioDatabase();
        final MasterGamesController gmResilient = MasterGamesController(
          bridge: bridge,
          database: failingDb,
        );
        try {
          await gmResilient.ensureLoaded(force: true);
          expect(gmResilient.games.length, equals(18));
          expect(gmResilient.totalCatalogCount, equals(18));
          expect(gmResilient.errorMessage, isNull);
        } finally {
          gmResilient.dispose();
          await failingDb.close();
        }
      },
    );
  });
}

class _FailingGmStudioDatabase implements StudioDatabase {
  @override
  Future<void> close() async {}

  @override
  Future<List<GmGameProgressDto>> loadGmGameProgressAll() async {
    throw UnsupportedError('Simulated sql.js missing on Web');
  }

  @override
  Future<List<GmGameBookmarkDto>> loadGmGameBookmarks({String? gameId}) async {
    throw UnsupportedError('Simulated sql.js missing on Web');
  }

  @override
  Future<List<GmGameNoteDto>> loadGmGameNotes({String? gameId}) async {
    throw UnsupportedError('Simulated sql.js missing on Web');
  }

  @override
  Future<List<GmOfflinePackDto>> loadGmOfflinePacks() async {
    throw UnsupportedError('Simulated sql.js missing on Web');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

import 'dart:convert';
import 'dart:io';

import 'package:chess_mastery_studio/src/adaptive/adaptive_models.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/openings/prep_notebook_models.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/storage/storage_models.dart';
import 'package:chess_mastery_studio/src/storage/storage_sync_controller.dart';
import 'package:chess_mastery_studio/src/storage/studio_database.dart';
import 'package:chess_mastery_studio/src/ui/studio_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

        // Optional self-hosted endpoint sync merges cleanly into SQLite
        Uri? postedUri;
        final StorageSyncController storageCtrl = StorageSyncController(
          bridge: bridge,
          database: db,
          customSyncPost: (Uri uri, String body) async {
            postedUri = uri;
            return remoteJson;
          },
        );
        addTearDown(storageCtrl.dispose);

        final SyncMergeReportDto? report =
            await storageCtrl.syncWithSelfHostedEndpoint(
          rawEndpointUrl: 'https://sync.example.org/studio',
        );
        expect(postedUri?.host, equals('sync.example.org'));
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
  });
}

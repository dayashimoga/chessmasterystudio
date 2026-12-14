import 'dart:convert';
import 'dart:io';

import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
import 'package:chess_mastery_studio/src/openings/master_games_controller.dart';
import 'package:chess_mastery_studio/src/openings/master_games_models.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/storage/storage_models.dart';
import 'package:chess_mastery_studio/src/storage/studio_database.dart';
import 'package:chess_mastery_studio/src/ui/studio_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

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

class _StubCompareEngineService implements EngineService {
  final List<EngineEvaluationDto> _pending = <EngineEvaluationDto>[];

  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    return const EngineConnectionResult(
      engineId: 91,
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 GM Compare Fixture',
        supportsWdl: true,
      ),
    );
  }

  @override
  Future<void> requestSearch({
    required int engineId,
    required int sessionId,
    required int stateEpoch,
    required String fen,
    int multipv = 1,
    SearchLimitDto limit = const DepthLimitDto(14),
    bool analyseMode = true,
  }) async {
    _pending.add(
      EngineEvaluationDto(
        sessionId: sessionId,
        stateEpoch: stateEpoch,
        searchId: stateEpoch,
        depth: 12,
        seldepth: 16,
        nodes: 4820,
        nps: 241000,
        timeMs: 20,
        lines: const <PvLineDto>[
          PvLineDto(
            multipv: 1,
            score: CentipawnScoreDto(value: 265),
            bound: 'Exact',
            wdl: null,
            uciMoves: <String>['c3b5'],
            sanMoves: <String>['Nxb5'],
          ),
        ],
        bestMoveUci: 'c3b5',
        ponderMoveUci: null,
        isComplete: true,
      ),
    );
  }

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {}

  @override
  Future<EnginePollResult> poll(int engineId) async {
    final List<EngineEvaluationDto> batch =
        List<EngineEvaluationDto>.from(_pending);
    _pending.clear();
    return EnginePollResult(
      status: const EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 GM Compare Fixture',
        supportsWdl: true,
      ),
      evaluations: batch,
    );
  }

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  late StudioBridge bridge;

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Subphase 9.2 Master Games Archive & Tablebase FFI', () {
    test(
      'lists/filters annotated classics, enforces FIDE proof offline, and parses verified Syzygy JSON',
      () async {
        final List<MasterGameEntryDto> all = await bridge.listMasterGames();
        expect(all.length, equals(18));
        expect(all.first.id, equals('morphy_opera_1858'));
        expect(all.first.era, equals(MasterGameEraDto.romantic));
        expect(all.first.sourceAttribution, contains('instructional_illustration'));
        expect(all.first.predictionPoints, isNotEmpty);

        // Ensure all 5 eras are populated and verified
        for (final MasterGameEraDto era in MasterGameEraDto.values) {
          final List<MasterGameEntryDto> byEra = await bridge.listMasterGames(
            era: era,
          );
          expect(byEra.length, greaterThanOrEqualTo(3));
          for (final MasterGameEntryDto g in byEra) {
            expect(g.era, equals(era));
            expect(g.predictionPoints, isNotEmpty);
            expect(g.concepts, isNotEmpty);
            expect(g.eco, isNotEmpty);
          }
        }

        final List<MasterGameEntryDto> filteredHyper =
            await bridge.listMasterGames(
          era: MasterGameEraDto.hypermodern,
          concept: 'zugzwang',
          player: 'Nimzowitsch',
          opening: 'E18',
        );
        expect(filteredHyper.length, equals(1));
        expect(filteredHyper.first.id, equals('saemisch_nimzowitsch_1923'));

        final List<MasterGameEntryDto> withSideLines = all
            .where((MasterGameEntryDto g) => g.sideLines.isNotEmpty)
            .toList(growable: false);
        expect(withSideLines.length, greaterThanOrEqualTo(4));

        final List<MasterGameEntryDto> endgames = await bridge.listMasterGames(
          theme: 'endgame',
        );
        expect(endgames.length, greaterThanOrEqualTo(2));
        expect(
          endgames.any((MasterGameEntryDto g) => g.id == 'lucena_rook_masterpiece'),
          isTrue,
        );

        // FIDE-proven insufficient material: K+N vs K
        final EndgameTablebaseReportDto fideDraw = await bridge
            .inspectTablebasePosition('4k3/8/8/8/8/8/4N3/4K3 w - - 0 1');
        expect(fideDraw.provenanceTag, equals('fide_rules_proven'));
        expect(fideDraw.fideProvenTerminal, isTrue);
        expect(fideDraw.category, equals('draw'));

        // Ongoing 5-man Lucena offline -> strictly tablebase_unavailable
        const String lucenaFen = '3K4/3P4/5k2/8/8/8/1R6/3r4 w - - 0 1';
        final EndgameTablebaseReportDto offline =
            await bridge.inspectTablebasePosition(lucenaFen);
        expect(offline.totalPieces, equals(5));
        expect(offline.eligible7ManSyzygy, isTrue);
        expect(offline.provenanceTag, equals('tablebase_unavailable'));
        expect(offline.category, isNull);

        // Parse Syzygy payload -> filters illegal moves cleanly
        const String mockSyzygy =
            '{"category":"win","dtz":21,"dtm":25,"moves":[{"uci":"b2f2","san":"Rf2+","category":"loss","dtz":-20,"dtm":-24},{"uci":"a1h8","san":"FakeMove","category":"win","dtz":1,"dtm":1}]}';
        final EndgameTablebaseReportDto verified =
            await bridge.parseTablebaseResponse(
          fen: lucenaFen,
          rawJson: mockSyzygy,
        );
        expect(verified.provenanceTag, equals('syzygy_tablebase_verified'));
        expect(verified.category, equals('win'));
        expect(verified.dtz, equals(21));
        expect(verified.topMoves.length, equals(1));
        expect(verified.topMoves.first.san, equals('Rf2+'));
      },
    );

    testWidgets(
      'StudioShell Master Games filters classics, steps annotations, probes honest/Syzygy tablebase, and loads into session',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        late GameSessionController session;
        late MasterGamesController masterCtrl;
        Uri? lastSyzygyUri;

        await tester.runAsync(() async {
          session = GameSessionController(bridge: bridge);
          await session.initialize();
          masterCtrl = MasterGamesController(
            bridge: bridge,
            sessionController: session,
            customHttpGet: (Uri endpoint) async {
              lastSyzygyUri = endpoint;
              return '{"category":"win","dtz":21,"dtm":25,"moves":[{"uci":"b2f2","san":"Rf2+","category":"loss","dtz":-20,"dtm":-24}]}';
            },
          );
          await masterCtrl.ensureLoaded();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              masterGamesController: masterCtrl,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open Master Games & Tablebase from Board controls
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_master_games_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('open_master_games_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('master_games_panel')),
          findsOneWidget,
        );
        expect(find.textContaining('Morphy'), findsWidgets);

        // 2. Filter by Endgame theme -> select Lucena Rook Endgame & step annotations
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_theme_endgame')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        final int lucenaIdx = masterCtrl.games.indexWhere(
          (MasterGameEntryDto g) => g.id == 'lucena_rook_masterpiece',
        );
        expect(lucenaIdx, greaterThanOrEqualTo(0));
        masterCtrl.selectGame(lucenaIdx);
        await tester.pumpAndSettle();
        expect(find.textContaining('Lucena'), findsWidgets);

        // 3. Offline tablebase probe -> strictly tablebase_unavailable (zero fabrication!)
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('tablebase_probe_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('tablebase_probe_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(find.text('Provenance: tablebase_unavailable'), findsOneWidget);
        expect(lastSyzygyUri, isNull);

        // 4. Enable opt-in Online Syzygy probe & re-probe
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('tablebase_online_switch')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('tablebase_online_switch')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('tablebase_probe_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(lastSyzygyUri?.host, equals('tablebase.lichess.ovh'));
        expect(
          find.text('Provenance: syzygy_tablebase_verified'),
          findsOneWidget,
        );
        expect(find.textContaining('DTZ 21'), findsWidgets);

        // 5. Step Next & Load Game directly into Analysis Studio session
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_step_next_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_step_next_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('1. Rf2+'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_load_into_session_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_load_into_session_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('master_games_panel')),
          findsNothing,
        );
        expect(session.pgnMainlineSan, contains('Rf2+'));

        await tester.runAsync(() async {
          masterCtrl.dispose();
          session.dispose();
        });
      },
    );

    test(
      'persists gm_game_progress, bookmarks, notes, and offline packs across cold SQLite restart',
      () async {
        final Directory tempDir = await Directory.systemTemp.createTemp(
          'cms_gm_sqlite_',
        );
        final String dbPath = p.join(tempDir.path, 'gm_studio.sqlite');
        try {
          final StudioDatabase db1 = StudioDatabase.openFile(dbPath);
          expect(await db1.verifyIntegrity(), equals('ok'));

          await db1.upsertGmGameProgress(
            const GmGameProgressDto(
              gameId: 'morphy_opera_1858',
              studyMode: 'guess_move',
              lastPly: 31,
              completed: true,
              predictionAttempts: 2,
              predictionCorrect: 2,
              accuracyPct: 100.0,
              updatedAtEpochMs: 1700000100,
            ),
          );
          await db1.upsertGmGameBookmark(
            const GmGameBookmarkDto(
              bookmarkId: 'bm_opera_31',
              gameId: 'morphy_opera_1858',
              ply: 31,
              fen: '3rkb1r/p2nqppp/5n2/1B2p1B1/4P3/1Q6/PPP2PPP/2KR3R w k - 1 16',
              label: 'Decoy Queen Sacrifice 16. Qb8+',
              createdAtEpochMs: 1700000105,
            ),
          );
          await db1.upsertGmGameNote(
            const GmGameNoteDto(
              noteId: 'note_opera_19',
              gameId: 'morphy_opera_1858',
              ply: 19,
              fen: 'r3kb1r/p2nqppp/2p2n2/1p2p1B1/4P3/1QN2N2/PPP2PPP/R3KB1R w KQkq - 0 10',
              body: '10. Nxb5 opens the d-file before Black can castle.',
              updatedAtEpochMs: 1700000110,
            ),
          );
          await db1.upsertGmOfflinePack(
            const GmOfflinePackDto(
              packId: 'pack_romantic_era',
              era: MasterGameEraDto.romantic,
              title: 'Romantic Classics Pack',
              gameCount: 3,
              downloaded: true,
              bytesSize: 18432,
              updatedAtEpochMs: 1700000120,
            ),
          );

          final Map<String, int> counts = await db1.tableCounts();
          expect(counts['gm_game_progress'], equals(1));
          expect(counts['gm_game_bookmarks'], equals(1));
          expect(counts['gm_game_notes'], equals(1));
          expect(counts['gm_offline_packs'], equals(1));
          await db1.close();

          // Cold restart verification on a fresh StudioDatabase instance
          final StudioDatabase db2 = StudioDatabase.openFile(dbPath);
          final GmGameProgressDto? progress =
              await db2.loadGmGameProgress('morphy_opera_1858');
          expect(progress, isNotNull);
          expect(progress!.completed, isTrue);
          expect(progress.studyMode, equals('guess_move'));
          expect(progress.accuracyPct, equals(100.0));

          final List<GmGameBookmarkDto> bookmarks =
              await db2.loadGmGameBookmarks(gameId: 'morphy_opera_1858');
          expect(bookmarks.length, equals(1));
          expect(bookmarks.first.label, contains('16. Qb8+'));

          final List<GmGameNoteDto> notes =
              await db2.loadGmGameNotes(gameId: 'morphy_opera_1858');
          expect(notes.length, equals(1));
          expect(notes.first.body, contains('10. Nxb5'));

          final List<GmOfflinePackDto> packs = await db2.loadGmOfflinePacks();
          expect(packs.length, equals(1));
          expect(packs.first.era, equals(MasterGameEraDto.romantic));
          expect(packs.first.downloaded, isTrue);

          await db2.deleteGmGameBookmark('bm_opera_31');
          await db2.deleteGmGameNote('note_opera_19');
          expect(
            await db2.loadGmGameBookmarks(gameId: 'morphy_opera_1858'),
            isEmpty,
          );
          expect(
            await db2.loadGmGameNotes(gameId: 'morphy_opera_1858'),
            isEmpty,
          );
          await db2.close();
        } finally {
          if (tempDir.existsSync()) {
            await tempDir.delete(recursive: true);
          }
        }
      },
    );

    testWidgets(
      'Subphase 7.2.1 GM Studio filters by era & concept, persists bookmarks, notes, completion & offline packs across SQLite restart & sync JSON',
      (WidgetTester tester) async {
        final Directory tempDir = Directory.systemTemp.createTempSync(
          'cms_gm_studio_ui_',
        );
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final String dbPath = p.join(tempDir.path, 'gm_studio_ui.sqlite');
        final StudioDatabase db1 = StudioDatabase.openFile(dbPath);
        final GameSessionController session =
            GameSessionController(bridge: bridge);
        final MasterGamesController ctrl1 = MasterGamesController(
          bridge: bridge,
          sessionController: session,
          database: db1,
        );
        await tester.runAsync(() async {
          await session.initialize();
          await ctrl1.ensureLoaded();
        });

          await tester.pumpWidget(
            MaterialApp(
              home: StudioShell(
                bridge: bridge,
                controller: session,
                database: db1,
                masterGamesController: ctrl1,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // 1. Open Grandmaster Games Studio
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('open_master_games_button')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('open_master_games_button')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Grandmaster Games Studio'), findsOneWidget);
          expect(find.textContaining('0/18 Studied'), findsOneWidget);

          // 2. Filter by Hypermodern era + Zugzwang concept
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('master_era_hypermodern')),
          );
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(const ValueKey<String>('master_era_hypermodern')),
            );
            await Future<void>.delayed(const Duration(milliseconds: 30));
          });
          await tester.pumpAndSettle();
          expect(ctrl1.games.length, equals(3));

          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('master_concept_zugzwang')),
          );
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(const ValueKey<String>('master_concept_zugzwang')),
            );
            await Future<void>.delayed(const Duration(milliseconds: 30));
          });
          await tester.pumpAndSettle();
          expect(ctrl1.games.length, equals(1));
          expect(ctrl1.selectedGame?.id, equals('saemisch_nimzowitsch_1923'));

          // 3. Step to ply 1, bookmark position & mark completed
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('master_step_next_button')),
          );
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(const ValueKey<String>('master_step_next_button')),
            );
            await Future<void>.delayed(const Duration(milliseconds: 30));
          });
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.byKey(
              const ValueKey<String>('master_bookmark_toggle_button'),
            ),
          );
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(
                const ValueKey<String>('master_bookmark_toggle_button'),
              ),
            );
            await Future<void>.delayed(const Duration(milliseconds: 25));
          });
          await tester.pumpAndSettle();
          expect(ctrl1.isCurrentPlyBookmarked, isTrue);

          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('master_mark_completed_button')),
          );
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(
                const ValueKey<String>('master_mark_completed_button'),
              ),
            );
            await Future<void>.delayed(const Duration(milliseconds: 25));
          });
          await tester.pumpAndSettle();
          expect(ctrl1.completedGamesCount, equals(1));
          expect(find.textContaining('1/18 Studied'), findsOneWidget);

          // 4. Add personal note at ply 1
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('master_tab_notes')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('master_tab_notes')),
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey<String>('master_note_input')),
            'Nimzowitsch prophylaxis starts right after 1. d4.',
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('master_save_note_button')),
          );
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(const ValueKey<String>('master_save_note_button')),
            );
            await Future<void>.delayed(const Duration(milliseconds: 25));
          });
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const ValueKey<String>(
                'master_note_item_note_saemisch_nimzowitsch_1923_1',
              ),
            ),
            findsOneWidget,
          );

          // 5. Download Hypermodern offline era pack
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('master_tab_packs')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('master_tab_packs')),
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(
              const ValueKey<String>('master_offline_pack_toggle_hypermodern'),
            ),
          );
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(
                const ValueKey<String>(
                  'master_offline_pack_toggle_hypermodern',
                ),
              ),
            );
            await Future<void>.delayed(const Duration(milliseconds: 25));
          });
          await tester.pumpAndSettle();
          expect(
            ctrl1.isGameOfflineReady(ctrl1.selectedGame!),
            isTrue,
          );

          // 6. Export verified Sync Bundle & verify checksum/merge preserves GM data
          await tester.runAsync(() async {
            final StudioSyncPayloadDto payload = await db1.loadFullPayload();
            expect(payload.gmGameProgress.length, equals(1));
            expect(payload.gmGameBookmarks.length, equals(1));
            expect(payload.gmGameNotes.length, equals(1));
            expect(payload.gmOfflinePacks.length, equals(1));

            final StudioSyncBundleDto bundle = await bridge.exportSyncBundle(
              bundleId: 'gm_bundle_1',
              deviceId: 'test_dev',
              exportedAtEpochMs: 1700000500,
              payload: payload,
            );
            final SyncMergeReportDto merged =
                await bridge.verifyAndMergeSyncBundle(
              localPayload: const StudioSyncPayloadDto(),
              incomingBundleJson: jsonEncode(bundle.toJson()),
              mergeBundleId: 'gm_merge_1',
              mergeDeviceId: 'test_dev2',
              mergedAtEpochMs: 1700000600,
            );
            expect(merged.mergedBundle.payload.gmGameProgress.length, equals(1));
            expect(
              merged.mergedBundle.payload.gmGameProgress.first.completed,
              isTrue,
            );
            expect(
              merged.mergedBundle.payload.gmGameBookmarks.first.label,
              contains('1. d4'),
            );
            expect(
              merged.mergedBundle.payload.gmGameNotes.first.body,
              contains('prophylaxis'),
            );
            expect(
              merged.mergedBundle.payload.gmOfflinePacks.first.downloaded,
              isTrue,
            );

            ctrl1.dispose();
            session.dispose();
            await db1.close();
          });
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();

          // 7. Cold restart: fresh DB & controller restore all GM Studio state
          await tester.runAsync(() async {
            final StudioDatabase db2 = StudioDatabase.openFile(dbPath);
            final MasterGamesController ctrl2 = MasterGamesController(
              bridge: bridge,
              database: db2,
            );
            await ctrl2.ensureLoaded();
            expect(ctrl2.completedGamesCount, equals(1));
            expect(
              ctrl2.progressForGame('saemisch_nimzowitsch_1923')?.completed,
              isTrue,
            );
            expect(
              ctrl2.bookmarksForGame('saemisch_nimzowitsch_1923').length,
              equals(1),
            );
            expect(
              ctrl2.notesForGame('saemisch_nimzowitsch_1923').first.body,
              contains('prophylaxis'),
            );
            expect(
              ctrl2.offlinePacks
                  .firstWhere(
                    (GmOfflinePackDto p) =>
                        p.era == MasterGameEraDto.hypermodern,
                  )
                  .downloaded,
              isTrue,
            );
            ctrl2.dispose();
            await db2.close();
          });
      },
    );

    testWidgets(
      'Subphase 7.2.2 GM Studio delta playback, Auto-Play, Guess-the-Move hints/scoring, RAV variations, isolated What-If & honest/verified Engine Compare work',
      (WidgetTester tester) async {
        final Directory tempDir = Directory.systemTemp.createTempSync(
          'cms_gm_7_2_2_',
        );
        final String dbPath = p.join(tempDir.path, 'gm_7_2_2.sqlite');
        final StudioDatabase db = StudioDatabase.openFile(dbPath);
        addTearDown(() async {
          await db.close();
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final GameSessionController session =
            GameSessionController(bridge: bridge);
        final EngineController offlineEngine = EngineController(
          service: _StubCompareEngineService(),
          studioBridge: bridge,
        );
        final MasterGamesController ctrl = MasterGamesController(
          bridge: bridge,
          sessionController: session,
          database: db,
          engineController: offlineEngine,
          autoPlayInterval: const Duration(milliseconds: 30),
        );
        await tester.runAsync(() async {
          await session.initialize();
          await ctrl.ensureLoaded();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              database: db,
              engineController: offlineEngine,
              masterGamesController: ctrl,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open GM Studio
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_master_games_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('open_master_games_button')),
        );
        await tester.pumpAndSettle();

        // 2. Step forward -> authoritative Transition deltas produced (1. e4)
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_step_next_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_step_next_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 25));
        });
        await tester.pumpAndSettle();
        expect(ctrl.stepIndex, equals(1));
        expect(ctrl.currentTransition, isNotNull);
        expect(ctrl.currentTransition!.san, equals('e4'));
        expect(ctrl.currentTransition!.deltas, isNotEmpty);

        // 3. Auto-Play advances moves automatically and stops cleanly on pause
        await tester.runAsync(() async {
          ctrl.startAutoPlay();
          expect(ctrl.isAutoPlaying, isTrue);
          await Future<void>.delayed(const Duration(milliseconds: 110));
          ctrl.stopAutoPlay();
        });
        await tester.pumpAndSettle();
        expect(ctrl.isAutoPlaying, isFalse);
        expect(ctrl.stepIndex, greaterThan(1));

        // 4. Guess-the-Move prediction mode -> jumps to ply 18 (before 10. Nxb5),
        //    progressive hints + wrong move feedback + winning move solve & score!
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_mode_guess_move')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_mode_guess_move')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(ctrl.activePredictionPoint, isNotNull);
        expect(ctrl.activePredictionPoint!.ply, equals(19));

        // Reveal progressive hints 1, 2, 3 (3rd unlocks green target arrow)
        for (int i = 0; i < 3; i++) {
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('master_hint_button')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('master_hint_button')),
          );
          await tester.pumpAndSettle();
        }
        expect(ctrl.revealedHintCount, equals(3));
        expect(find.byKey(const ValueKey<String>('master_hint_text_2')), findsOneWidget);
        expect(ctrl.boardArrows, isNotEmpty);

        // Submit wrong legal move (e.g., h2h3) -> stays at ply 18
        await tester.runAsync(() async {
          await ctrl.handleBoardMove('h2', 'h3');
        });
        await tester.pumpAndSettle();
        expect(ctrl.stepIndex, equals(18));
        expect(
          ctrl.predictionFeedback?.status,
          equals(GmPredictionStatus.wrong),
        );
        expect(find.byKey(const ValueKey<String>('master_prediction_feedback')), findsOneWidget);

        // Engine Compare while Stockfish disconnected -> strictly engine_unavailable
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_engine_compare_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_engine_compare_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 25));
        });
        await tester.pumpAndSettle();
        expect(ctrl.engineCompare?.isAvailable, isFalse);
        expect(ctrl.engineCompare?.provenanceTag, equals('engine_unavailable'));
        expect(find.textContaining('Provenance: engine_unavailable'), findsOneWidget);

        // Submit Morphy's actual 10. Nxb5 (c3b5) -> animates delta, updates score, persists!
        await tester.runAsync(() async {
          await ctrl.handleBoardMove('c3', 'b5');
        });
        await tester.pumpAndSettle();
        expect(ctrl.stepIndex, equals(19));
        expect(
          ctrl.predictionFeedback?.status,
          equals(GmPredictionStatus.correct),
        );
        expect(ctrl.currentTransition?.san, equals('Nxb5'));
        expect(ctrl.selectedProgress?.predictionAttempts, equals(2));
        expect(ctrl.selectedProgress?.predictionCorrect, equals(1));
        expect(ctrl.selectedProgress?.accuracyPct, closeTo(50.0, 0.01));

        // 5. Connected Engine Compare at ply 18 returns verified depth/nodes/score
        await tester.runAsync(() async {
          await offlineEngine.connect();
          await ctrl.jumpToStep(18);
          final GmEngineCompareDto? cmp = await ctrl.compareWithEngine();
          expect(cmp, isNotNull);
          expect(cmp!.isAvailable, isTrue);
          expect(cmp.provenanceTag, equals('stockfish_uci_verified'));
          expect(cmp.engineBestSan, equals('Nxb5'));
          expect(cmp.depth, equals(12));
          expect(cmp.nodes, equals(4820));
          expect(cmp.evalDisplay, equals('+2.65'));
        });
        await tester.pumpAndSettle();

        // 6. Isolated What-If branch: plays moves, undoes, exits cleanly leaving game intact!
        final int preWhatIfStep = ctrl.stepIndex;
        final String preWhatIfFen = ctrl.currentFen!;
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_start_what_if_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_start_what_if_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 25));
        });
        await tester.pumpAndSettle();
        expect(ctrl.isWhatIfActive, isTrue);
        expect(find.byKey(const ValueKey<String>('master_what_if_card')), findsOneWidget);

        await tester.runAsync(() async {
          await ctrl.handleBoardMove('c4', 'b5');
          await ctrl.handleBoardMove('c6', 'b5');
        });
        await tester.pumpAndSettle();
        expect(ctrl.whatIfSanLine.length, equals(2));
        expect(ctrl.currentTransition?.deltas, isNotEmpty);
        expect(session.history, isEmpty);

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_what_if_undo_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_what_if_undo_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();
        expect(ctrl.whatIfSanLine.length, equals(1));

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_what_if_exit_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_what_if_exit_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 25));
        });
        await tester.pumpAndSettle();
        expect(ctrl.isWhatIfActive, isFalse);
        expect(ctrl.stepIndex, equals(preWhatIfStep));
        expect(ctrl.currentFen, equals(preWhatIfFen));

        // 7. Side Variation (RAV branch) exploration on Anderssen-Kieseritzky (1851)
        await tester.runAsync(() async {
          await ctrl.selectGameById('anderssen_kieseritzky_1851');
        });
        await tester.pumpAndSettle();
        expect(ctrl.selectedGame?.sideLines, isNotEmpty);
        final MasterGameVariationLineDto varLine = ctrl.selectedGame!.sideLines.first;
        await tester.ensureVisible(
          find.byKey(ValueKey<String>('master_variation_button_${varLine.id}')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(
              ValueKey<String>('master_variation_button_${varLine.id}'),
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 25));
        });
        await tester.pumpAndSettle();
        expect(ctrl.isInVariation, isTrue);
        expect(ctrl.variationStepIndex, equals(1));

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('master_variation_exit_button')),
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('master_variation_exit_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 25));
        });
        await tester.pumpAndSettle();
        expect(ctrl.isInVariation, isFalse);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.runAsync(() async {
          ctrl.dispose();
          offlineEngine.dispose();
          session.dispose();
          await db.close();
        });
      },
    );
  });
}

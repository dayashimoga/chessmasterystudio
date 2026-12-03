import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
import 'package:chess_mastery_studio/src/play/chess_clock.dart';
import 'package:chess_mastery_studio/src/play/play_mode_controller.dart';
import 'package:chess_mastery_studio/src/play/play_models.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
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

class _StubPlayEngineService implements EngineService {
  _StubPlayEngineService({this.failConnect = false});

  bool failConnect;
  EngineOptionsDto? lastConnectOptions;
  (int sessionId, int epoch, String fen)? lastSearch;
  bool? lastSearchAnalyseMode;
  EngineEvaluationDto? queuedEval;

  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    lastConnectOptions = options;
    if (failConnect) {
      throw const BridgeException(
        code: 'BinaryNotFound',
        message: 'Stockfish executable missing in offline test environment.',
      );
    }
    return const EngineConnectionResult(
      engineId: 91,
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 Play Test',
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
    lastSearch = (sessionId, stateEpoch, fen);
    lastSearchAnalyseMode = analyseMode;
  }

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {}

  @override
  Future<EnginePollResult> poll(int engineId) async {
    final EngineEvaluationDto? ev = queuedEval;
    queuedEval = null;
    return EnginePollResult(
      status: const EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 Play Test',
        supportsWdl: true,
      ),
      evaluations: ev != null
          ? <EngineEvaluationDto>[ev]
          : const <EngineEvaluationDto>[],
    );
  }

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  late StudioBridge bridge;

  setUpAll(() async {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
    await bridge.ensureInitialized();
  });

  group('ChessClockController', () {
    test('ticks active clock, applies increment, and detects flag', () {
      final ChessClockController clock = ChessClockController(
        preset: TimeControlPresetDto.blitz3p2,
      );
      addTearDown(clock.dispose);

      expect(clock.isTimed, isTrue);
      expect(clock.whiteRemainingMs, 180000);
      expect(clock.blackRemainingMs, 180000);

      clock.startForTurn(ChessColorDto.white);
      clock.advanceBy(const Duration(seconds: 5));
      expect(clock.whiteRemainingMs, 175000);
      expect(clock.blackRemainingMs, 180000);

      // Commit White move -> adds 2s increment (177000) and starts Black
      clock.onMoveCommitted(ChessColorDto.white);
      expect(clock.whiteRemainingMs, 177000);
      expect(clock.activeTurn, ChessColorDto.black);

      // Exhaust Black clock -> flags Black cleanly
      clock.advanceBy(const Duration(seconds: 200));
      expect(clock.blackRemainingMs, 0);
      expect(clock.flaggedColor, ChessColorDto.black);
      expect(clock.isRunning, isFalse);
    });
  });

  group('Rust FFI Playing Mode style selector', () {
    test('selectStyleMove picks Aggressive check+capture vs Solid quiet line', () async {
      const String tacticalFen = '4k3/4p3/8/3p4/4Q3/8/8/4K3 w - - 0 1';
      const EngineEvaluationDto evalDto = EngineEvaluationDto(
        sessionId: 1,
        stateEpoch: 1,
        searchId: 1,
        depth: 10,
        seldepth: 12,
        nodes: 45000,
        nps: 900000,
        timeMs: 50,
        bestMoveUci: 'e4e2',
        ponderMoveUci: null,
        isComplete: true,
        lines: <PvLineDto>[
          PvLineDto(
            multipv: 1,
            score: CentipawnScoreDto(value: 110),
            bound: 'Exact',
            wdl: null,
            uciMoves: <String>['e4e2'],
            sanMoves: <String>['Qe2'],
          ),
          PvLineDto(
            multipv: 2,
            score: CentipawnScoreDto(value: 95),
            bound: 'Exact',
            wdl: null,
            uciMoves: <String>['e4e7'],
            sanMoves: <String>['Qxe7+'],
          ),
        ],
      );

      final StyledEngineMoveDto? aggressive = await bridge.selectStyleMove(
        fen: tacticalFen,
        evaluation: evalDto,
        style: OpponentPlayingStyleDto.aggressive,
      );
      expect(aggressive, isNotNull);
      expect(aggressive!.uci, 'e4e7');
      expect(aggressive.san, 'Qxe7+');
      expect(aggressive.selectedMultipv, 2);

      final StyledEngineMoveDto? solid = await bridge.selectStyleMove(
        fen: tacticalFen,
        evaluation: evalDto,
        style: OpponentPlayingStyleDto.solid,
      );
      expect(solid, isNotNull);
      expect(solid!.uci, 'e4e2');
      expect(solid.selectedMultipv, 1);
    });
  });

  group('PlayPanelWidget & StudioShell integration', () {
    testWidgets(
      'surfaces Engine Unavailable honestly without fabricating moves when Stockfish is missing',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => session.initialize());
        addTearDown(session.dispose);

        final _StubPlayEngineService stub = _StubPlayEngineService(
          failConnect: true,
        );
        final EngineController engine = EngineController(
          service: stub,
          studioBridge: bridge,
        );
        addTearDown(engine.dispose);

        final PlayModeController offlinePlayCtrl = PlayModeController(
          bridge: bridge,
          sessionController: session,
          engineController: engine,
          opponentMode: PlayOpponentMode.stockfishOnly,
        );
        addTearDown(offlinePlayCtrl.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudioShell(
                bridge: bridge,
                controller: session,
                engineController: engine,
                playController: offlinePlayCtrl,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_play')));
        await tester.pumpAndSettle();

        final Finder startBtn = find.byKey(
          const ValueKey<String>('play_start_button'),
        );
        await tester.ensureVisible(startBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(startBtn);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('play_engine_status_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('Stockfish executable missing'), findsWidgets);
        expect(find.textContaining('Clock paused'), findsWidgets);
        expect(offlinePlayCtrl.clock.isRunning, isFalse);
        expect(offlinePlayCtrl.clock.isPaused, isTrue);

        // Playing 1. e4 while engine unavailable must NOT drain Black's clock!
        final int initialBlackMs = offlinePlayCtrl.clock.blackRemainingMs;
        await tester.runAsync(() => session.submitMove('e2', 'e4'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(offlinePlayCtrl.clock.isRunning, isFalse);
        expect(offlinePlayCtrl.clock.blackRemainingMs, equals(initialBlackMs));

        // Connecting Stockfish later automatically resumes Black's clock and requests the AI move!
        stub.failConnect = false;
        await tester.runAsync(() async {
          expect(await engine.connect(), isTrue);
        });
        await tester.pumpAndSettle();
        expect(offlinePlayCtrl.clock.isRunning, isTrue);
        expect(offlinePlayCtrl.clock.activeTurn, equals(ChessColorDto.black));
        expect(stub.lastSearch?.$2, equals(session.snapshot!.epoch));
      },
    );

    testWidgets(
      'plays calibrated engine game with clocks, style selection, pre-move queueing, and resign',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => session.initialize());
        addTearDown(session.dispose);

        final _StubPlayEngineService engineService = _StubPlayEngineService();
        final EngineController engine = EngineController(
          service: engineService,
          studioBridge: bridge,
        );
        addTearDown(engine.dispose);

        final PlayModeController playController = PlayModeController(
          bridge: bridge,
          sessionController: session,
          engineController: engine,
        );
        addTearDown(playController.dispose);
        playController.setDifficulty(OpponentDifficultyPresetDto.beginner);
        playController.setStyle(OpponentPlayingStyleDto.aggressive);
        playController.setTimeControl(TimeControlPresetDto.blitz3p2);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudioShell(
                bridge: bridge,
                controller: session,
                engineController: engine,
                playController: playController,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_play')));
        await tester.pumpAndSettle();

        final Finder startBtn = find.byKey(
          const ValueKey<String>('play_start_button'),
        );
        await tester.ensureVisible(startBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(startBtn);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();

        expect(engineService.lastConnectOptions?.limitStrength, isTrue);
        expect(engineService.lastConnectOptions?.skillLevel, 2);
        expect(engineService.lastConnectOptions?.multiPv, 3);
        expect(
          find.byKey(const ValueKey<String>('play_clock_bar')),
          findsOneWidget,
        );

        // 0. Takeback at starting root ply 0 degrades cleanly without throwing
        await tester.runAsync(() => playController.takeback());
        await tester.pumpAndSettle();
        expect(find.textContaining('Nothing to take back'), findsOneWidget);

        // 1. Human plays 1. e4 via Rust submitMove -> exact single +2000ms increment (never +4000ms!)
        final int whiteBeforeE4 = playController.clock.whiteRemainingMs;
        await tester.runAsync(() => session.submitMove('e2', 'e4'));
        await tester.pumpAndSettle();
        expect(
          playController.clock.whiteRemainingMs,
          inInclusiveRange(whiteBeforeE4 + 1500, whiteBeforeE4 + 2000),
        );

        expect(engineService.lastSearch?.$2, session.snapshot!.epoch);
        expect(engineService.lastSearchAnalyseMode, isFalse);

        // Tablet viewport (`760dp`) also renders PlayClockBar cleanly without overflow
        await tester.binding.setSurfaceSize(const Size(760, 720));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('studio_layout_tablet')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('play_clock_bar')),
          findsOneWidget,
        );
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        await tester.pumpAndSettle();

        // 2. While waiting for Black engine reply, queue pre-move g1 -> f3 on ChessBoardView
        await tester.tap(find.byKey(const ValueKey<String>('board_square_g1')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey<String>('board_square_f3')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('play_premove_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('Pre-Move Queued: g1 -> f3'), findsOneWidget);

        // 3. Deliver genuine engine evaluation for Black (c7c5) -> engine commits (+2s increment once!) & queued pre-move Nf3 auto-executes (+2s increment once!)
        final int whiteBeforePreMove = playController.clock.whiteRemainingMs;
        final int blackBeforeEngine = playController.clock.blackRemainingMs;
        engineService.queuedEval = EngineEvaluationDto(
          sessionId: session.sessionId!,
          stateEpoch: session.snapshot!.epoch,
          searchId: 1,
          depth: 6,
          seldepth: 8,
          nodes: 4200,
          nps: 800000,
          timeMs: 12,
          bestMoveUci: 'c7c5',
          ponderMoveUci: null,
          isComplete: true,
          lines: const <PvLineDto>[
            PvLineDto(
              multipv: 1,
              score: CentipawnScoreDto(value: 20),
              bound: 'Exact',
              wdl: null,
              uciMoves: <String>['c7c5'],
              sanMoves: <String>['c5'],
            ),
          ],
        );
        await tester.runAsync(() async {
          await engine.pollOnce();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();

        expect(session.lastTransition?.san, 'Nf3');
        expect(session.snapshot?.sideToMove, ChessColorDto.black);
        expect(find.textContaining('Pre-move Nf3 executed'), findsOneWidget);
        expect(
          playController.clock.blackRemainingMs,
          inInclusiveRange(blackBeforeEngine + 1500, blackBeforeEngine + 2000),
        );
        expect(
          playController.clock.whiteRemainingMs,
          inInclusiveRange(whiteBeforePreMove + 1500, whiteBeforePreMove + 2000),
        );

        // 4. Test Takeback undoes cleanly & restores turn to human without extra increment
        final Finder takebackBtn = find.byKey(
          const ValueKey<String>('play_takeback_button'),
        );
        await tester.ensureVisible(takebackBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(takebackBtn);
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();
        expect(session.snapshot?.sideToMove, ChessColorDto.white);
        expect(find.textContaining('Move taken back'), findsOneWidget);

        // 5. Test 1-click Post-Game Review from active Play stops clocks & opens review cleanly
        final Finder reviewBtn = find.byKey(
          const ValueKey<String>('play_open_review_button'),
        );
        await tester.ensureVisible(reviewBtn);
        await tester.pump();
        await tester.tap(reviewBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('post_game_review_panel')),
          findsOneWidget,
        );
        expect(playController.isPlayingGame, isFalse);
        expect(playController.clock.isRunning, isFalse);

        // Return to Play tab -> start fresh match -> test Clock Flag + Resign termination
        await tester.tap(find.byKey(const ValueKey<String>('review_close_button')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await playController.startNewGame();
        });
        await tester.pumpAndSettle();

        final Finder resignBtn = find.byKey(
          const ValueKey<String>('play_resign_button'),
        );
        await tester.ensureVisible(resignBtn);
        await tester.pump();
        await tester.tap(resignBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('play_result_banner')),
          findsOneWidget,
        );
        expect(find.text('Resigned — Black wins'), findsOneWidget);
        expect(playController.clock.isRunning, isFalse);

        // Restart and verify active clock timeout flag ends game cleanly
        await tester.runAsync(() async {
          await playController.startNewGame();
        });
        playController.clock.advanceBy(const Duration(minutes: 4));
        await tester.pumpAndSettle();
        expect(playController.outcome, PlayGameOutcomeKind.flagged);
        expect(find.text('Time Out — Black wins on time'), findsOneWidget);
        expect(playController.clock.isRunning, isFalse);

        // Cleanly stop any pending poll/review timers before test exit
        await tester.runAsync(() async {
          await engine.disconnect();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Built-In Tactician responds to 1. d4 offline with honest non-Stockfish provenance and active clocks',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => session.initialize());
        addTearDown(session.dispose);

        final _StubPlayEngineService missingStockfish = _StubPlayEngineService(
          failConnect: true,
        );
        final EngineController engine = EngineController(
          service: missingStockfish,
          studioBridge: bridge,
        );
        addTearDown(engine.dispose);

        // Default opponentMode is autoPreferStockfish: immediately falls back to Built-In Tactician offline.
        final PlayModeController playCtrl = PlayModeController(
          bridge: bridge,
          sessionController: session,
          engineController: engine,
        );
        addTearDown(playCtrl.dispose);
        expect(
          playCtrl.opponentMode,
          equals(PlayOpponentMode.autoPreferStockfish),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudioShell(
                bridge: bridge,
                controller: session,
                engineController: engine,
                playController: playCtrl,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_play')));
        await tester.pumpAndSettle();

        final Finder startBtn = find.byKey(
          const ValueKey<String>('play_start_button'),
        );
        await tester.ensureVisible(startBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(startBtn);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();

        expect(playCtrl.isGameActive, isTrue);
        expect(playCtrl.isUsingBuiltInOpponent, isTrue);
        expect(playCtrl.clock.isRunning, isTrue);
        expect(
          find.textContaining('Built-In Tactician (Offline — Not Stockfish)'),
          findsWidgets,
        );

        // Human plays 1. d4 -> Built-In Tactician responds legally as Black.
        await tester.runAsync(() async {
          await session.submitMove('d2', 'd4');
          await Future<void>.delayed(const Duration(milliseconds: 250));
        });
        await tester.pumpAndSettle();

        expect(session.history.length, equals(2));
        expect(session.history.first.san, equals('d4'));
        expect(session.snapshot?.sideToMove, equals(ChessColorDto.white));
        expect(
          playCtrl.lastOpponentSourceTag,
          equals('builtin_offline_sparring'),
        );
        expect(
          playCtrl.lastEngineMoveReason,
          contains('Built-In Tactician (Offline — Not Stockfish)'),
        );

        // Takeback reverts both plies back to starting position.
        await tester.runAsync(() => playCtrl.takeback());
        await tester.pumpAndSettle();
        expect(session.snapshot?.sideToMove, equals(ChessColorDto.white));
        expect(
          session.snapshot?.fen,
          equals('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'),
        );
        expect(session.pgnMainlineSan, isEmpty);
      },
    );
  });
}

import 'dart:io';

import 'package:chess_mastery_studio/main.dart';
import 'package:chess_mastery_studio/src/analysis/eval_bar_widget.dart';
import 'package:chess_mastery_studio/src/board/board_arrows.dart';
import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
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

class _StubAnalysisEngineService implements EngineService {
  final List<(int sessionId, int epoch, String fen)> requests =
      <(int, int, String)>[];
  List<EngineEvaluationDto> pollQueue = <EngineEvaluationDto>[];

  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    return const EngineConnectionResult(
      engineId: 77,
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 Test',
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
    requests.add((sessionId, stateEpoch, fen));
  }

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {}

  @override
  Future<EnginePollResult> poll(int engineId) async {
    final List<EngineEvaluationDto> batch = List<EngineEvaluationDto>.from(
      pollQueue,
    );
    pollQueue.clear();
    return EnginePollResult(
      status: const EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 Test',
        supportsWdl: true,
      ),
      evaluations: batch,
    );
  }

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  late StudioBridge liveBridge;

  setUpAll(() async {
    liveBridge = createStudioBridge(
      nativeLibraryPath: _resolveNativeLibraryPath(),
    );
    await liveBridge.ensureInitialized();
  });

  group('Null-move threat helper & Position legality via live Rust FFI', () {
    test('nullMoveFen toggles turn cleanly and returns null when in check', () async {
      final String? nulled = await liveBridge.nullMoveFen(
        'rnbqkbnr/ppp2ppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3',
      );
      expect(
        nulled,
        'rnbqkbnr/ppp2ppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR b KQkq - 1 3',
      );

      final String? inCheck = await liveBridge.nullMoveFen(
        '4k3/8/8/8/8/8/4R3/4K3 b - - 0 1',
      );
      expect(inCheck, isNull);
    });
  });

  group('EvalBar, Multi-PV, configurable arrow layers & Threat workflow', () {
    testWidgets(
      'displays Engine Unavailable honestly when disconnected, then live Multi-PV, EvalBar, configurable arrows, and Threat on connect',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final _StubAnalysisEngineService stubEngine =
            _StubAnalysisEngineService();
        final GameSessionController sessionCtrl = GameSessionController(
          bridge: liveBridge,
        );
        await sessionCtrl.initialize();
        addTearDown(sessionCtrl.dispose);

        final EngineController engineCtrl = EngineController(
          service: stubEngine,
          studioBridge: liveBridge,
        );
        addTearDown(engineCtrl.dispose);

        await tester.pumpWidget(
          ChessMasteryStudioApp(
            bridge: liveBridge,
            controller: sessionCtrl,
            engineController: engineCtrl,
          ),
        );
        await tester.pumpAndSettle();

        // Unavailable EvalBar shows N/A honestly
        expect(find.text('N/A'), findsOneWidget);

        // Switch to Analysis tab -> shows Engine Unavailable banner
        await tester.tap(
          find.byKey(const ValueKey<String>('inspector_tab_analysis')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Engine Unavailable'), findsOneWidget);

        // Connect engine & schedule primary analysis
        await tester.tap(
          find.byKey(const ValueKey<String>('connect_engine_button')),
        );
        await tester.pump(const Duration(milliseconds: 110));
        expect(engineCtrl.isAvailable, isTrue);
        expect(stubEngine.requests.length, 1);

        final int sid = sessionCtrl.sessionId!;
        stubEngine.pollQueue = <EngineEvaluationDto>[
          EngineEvaluationDto(
            sessionId: sid,
            stateEpoch: 0,
            searchId: 1,
            depth: 14,
            seldepth: 19,
            nodes: 5400,
            nps: 120000,
            timeMs: 42,
            lines: const <PvLineDto>[
              PvLineDto(
                multipv: 1,
                score: CentipawnScoreDto(value: 145),
                bound: 'exact',
                wdl: WinDrawLossDto(win: 620, draw: 300, loss: 80),
                uciMoves: <String>['e2e4', 'e7e5'],
                sanMoves: <String>['e4', 'e5'],
              ),
              PvLineDto(
                multipv: 2,
                score: CentipawnScoreDto(value: 95),
                bound: 'exact',
                wdl: null,
                uciMoves: <String>['d2d4', 'd7d5'],
                sanMoves: <String>['d4', 'd5'],
              ),
              PvLineDto(
                multipv: 3,
                score: CentipawnScoreDto(value: 20),
                bound: 'exact',
                wdl: null,
                uciMoves: <String>['g1f3', 'g8f6'],
                sanMoves: <String>['Nf3', 'Nf6'],
              ),
            ],
            bestMoveUci: 'e2e4',
            ponderMoveUci: 'e7e5',
            isComplete: true,
          ),
        ];

        await engineCtrl.pollOnce();
        await tester.pumpAndSettle();

        // Verify EvalBar + finite-depth badge + Multi-PV lines
        expect(find.text('+1.45'), findsOneWidget);
        expect(
          find.text('Finite search • Depth 14 • 5400 nodes • 42 ms'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('multipv_line_1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('multipv_line_2')),
          findsOneWidget,
        );

        // Threat search was automatically scheduled via live Rust nullMoveFen!
        expect(stubEngine.requests.length, 2);
        expect(stubEngine.requests.last.$1, 900000000 + sid);

        stubEngine.pollQueue = <EngineEvaluationDto>[
          EngineEvaluationDto(
            sessionId: 900000000 + sid,
            stateEpoch: 0,
            searchId: 2,
            depth: 10,
            seldepth: 12,
            nodes: 1200,
            nps: 90000,
            timeMs: 14,
            lines: const <PvLineDto>[
              PvLineDto(
                multipv: 1,
                score: CentipawnScoreDto(value: -30),
                bound: 'exact',
                wdl: null,
                uciMoves: <String>['e7e5'],
                sanMoves: <String>['e5'],
              ),
            ],
            bestMoveUci: 'e7e5',
            ponderMoveUci: null,
            isComplete: true,
          ),
        ];
        await engineCtrl.pollOnce();
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('threat_badge_card')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Threat (if side-to-move passes): e5'),
          findsOneWidget,
        );

        // Default layers enabled: best, candidate, threat (3 arrows on board)
        ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(board.arrows.length, 3);

        // Enable alternative & defense layers -> increases to 5 arrows!
        await tester.tap(
          find.byKey(const ValueKey<String>('arrow_layer_alternative')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('arrow_layer_defense')),
        );
        await tester.pumpAndSettle();

        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        expect(board.arrows.length, 5);

        await engineCtrl.disconnect();
      },
    );

    testWidgets(
      'rapid epoch-churn discards stale evaluations, avoids timer cancellation race, and previews PV cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final _StubAnalysisEngineService stubEngine =
            _StubAnalysisEngineService();
        final GameSessionController sessionCtrl = GameSessionController(
          bridge: liveBridge,
        );
        await sessionCtrl.initialize();
        addTearDown(sessionCtrl.dispose);

        final EngineController engineCtrl = EngineController(
          service: stubEngine,
          studioBridge: liveBridge,
        );
        addTearDown(engineCtrl.dispose);

        await tester.pumpWidget(
          ChessMasteryStudioApp(
            bridge: liveBridge,
            controller: sessionCtrl,
            engineController: engineCtrl,
          ),
        );
        await tester.pumpAndSettle();

        await engineCtrl.connect();
        await sessionCtrl.submitMove('e2', 'e4');
        await sessionCtrl.submitMove('e7', 'e5');
        await sessionCtrl.submitMove('g1', 'f3');
        await tester.pumpAndSettle();
        final int sid = sessionCtrl.sessionId!;
        stubEngine.requests.clear();

        // Concurrent epoch churn: epoch 1 -> epoch 2 -> epoch 3 while debounced
        await Future.wait(<Future<void>>[
          engineCtrl.scheduleAnalysis(
            sessionId: sid,
            stateEpoch: 1,
            fen: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
            debounce: const Duration(milliseconds: 25),
          ),
          engineCtrl.scheduleAnalysis(
            sessionId: sid,
            stateEpoch: 2,
            fen: 'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
            debounce: const Duration(milliseconds: 25),
          ),
          engineCtrl.scheduleAnalysis(
            sessionId: sid,
            stateEpoch: 3,
            fen: 'rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq - 1 2',
            debounce: const Duration(milliseconds: 25),
          ),
        ]);
        await tester.pump(const Duration(milliseconds: 40));

        // Only epoch 3 survives debounce!
        expect(stubEngine.requests.length, 1);
        expect(stubEngine.requests.single.$2, 3);

        // Stale epoch 1 & 2 evaluations arriving out-of-order MUST be discarded
        stubEngine.pollQueue = <EngineEvaluationDto>[
          EngineEvaluationDto(
            sessionId: sid,
            stateEpoch: 1,
            searchId: 1,
            depth: 20,
            seldepth: 22,
            nodes: 9000,
            nps: 100000,
            timeMs: 30,
            lines: const <PvLineDto>[
              PvLineDto(
                multipv: 1,
                score: CentipawnScoreDto(value: 999),
                bound: 'exact',
                wdl: null,
                uciMoves: <String>['e7e5'],
                sanMoves: <String>['e5'],
              ),
            ],
            bestMoveUci: 'e7e5',
            ponderMoveUci: null,
            isComplete: true,
          ),
        ];
        await engineCtrl.pollOnce();
        expect(engineCtrl.latestEvaluation, isNull);

        // Matching epoch 3 evaluation updates latestEvaluation cleanly
        stubEngine.pollQueue = <EngineEvaluationDto>[
          EngineEvaluationDto(
            sessionId: sid,
            stateEpoch: 3,
            searchId: 2,
            depth: 12,
            seldepth: 15,
            nodes: 2400,
            nps: 120000,
            timeMs: 20,
            lines: const <PvLineDto>[
              PvLineDto(
                multipv: 1,
                score: CentipawnScoreDto(value: 45),
                bound: 'exact',
                wdl: null,
                uciMoves: <String>['b8c6'],
                sanMoves: <String>['Nc6'],
              ),
            ],
            bestMoveUci: 'b8c6',
            ponderMoveUci: null,
            isComplete: true,
          ),
        ];
        await engineCtrl.pollOnce();
        expect(engineCtrl.latestEvaluation?.stateEpoch, 3);
        expect(engineCtrl.latestEvaluation?.bestMoveUci, 'b8c6');

        // PV line tap on Analysis panel enters isolated Preview without mutating GameSession!
        final int sessionEpochBefore = sessionCtrl.snapshot!.epoch;
        await tester.tap(
          find.byKey(const ValueKey<String>('inspector_tab_analysis')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey<String>('multipv_line_1')));
        await tester.pumpAndSettle();
        expect(sessionCtrl.preview.isActive, isTrue);
        expect(sessionCtrl.snapshot!.epoch, sessionEpochBefore);
        sessionCtrl.exitPreview();
        await tester.pump(const Duration(milliseconds: 100));
        await engineCtrl.disconnect();
      },
    );
  });

  group('Position Editor with authoritative Rust legality enforcement', () {
    testWidgets('rejects illegal pawn-on-rank-1 setup and applies valid Kings Only setup', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final GameSessionController sessionCtrl = GameSessionController(
        bridge: liveBridge,
      );
      await sessionCtrl.initialize();
      addTearDown(sessionCtrl.dispose);

      await tester.pumpWidget(
        ChessMasteryStudioApp(bridge: liveBridge, controller: sessionCtrl),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('open_position_editor_button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('position_editor_dialog')),
        findsOneWidget,
      );
      expect(find.text('Valid FIDE Position'), findsOneWidget);

      // Select White Pawn brush & place illegally onto a1 -> Rust rejects it!
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_brush_white_pawn')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('editor_sq_a1')));
      await tester.pumpAndSettle();

      expect(find.text('Valid FIDE Position'), findsNothing);
      final FilledButton applyBtnInvalid = tester.widget<FilledButton>(
        find.byKey(const ValueKey<String>('editor_apply_button')),
      );
      expect(applyBtnInvalid.onPressed, isNull);

      // Reset to legal Kings Only preset -> Apply button enables & commits cleanly
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_clear_kings')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Valid FIDE Position'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('editor_apply_button')),
      );
      await tester.pumpAndSettle();

      expect(sessionCtrl.snapshot!.pieces.length, 2);
      expect(sessionCtrl.snapshot!.fen, '4k3/8/8/8/8/8/8/4K3 w - - 0 1');
    });
  });

  group('Analysis arrows & EvalBar golden visual verification', () {
    testWidgets('matches EvalBar + multi-layer arrows golden snapshot', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(480, 440);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final GameSessionController controller = GameSessionController(
        bridge: liveBridge,
      );
      await controller.initialize();
      addTearDown(controller.dispose);

      const EngineEvaluationDto eval = EngineEvaluationDto(
        sessionId: 1,
        stateEpoch: 0,
        searchId: 1,
        depth: 16,
        seldepth: 22,
        nodes: 18400,
        nps: 450000,
        timeMs: 41,
        lines: <PvLineDto>[
          PvLineDto(
            multipv: 1,
            score: CentipawnScoreDto(value: 165),
            bound: 'exact',
            wdl: WinDrawLossDto(win: 650, draw: 280, loss: 70),
            uciMoves: <String>['e2e4', 'e7e5'],
            sanMoves: <String>['e4', 'e5'],
          ),
        ],
        bestMoveUci: 'e2e4',
        ponderMoveUci: 'e7e5',
        isComplete: true,
      );

      final StudioBoardTheme theme = BoardThemeRegistry.byPreset(
        BoardThemePreset.classic,
      );

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
            key: const ValueKey<String>('analysis_golden_root'),
            child: ColoredBox(
              color: const Color(0xFF1F2937),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      height: 400,
                      child: EvalBarWidget(
                        evaluation: eval,
                        status: const EngineStatusReportDto(
                          kind: EngineStateKind.ready,
                          engineName: 'Stockfish 17',
                        ),
                        theme: theme,
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox.square(
                      dimension: 400,
                      child: ChessBoardView(
                        snapshot: controller.snapshot!,
                        theme: theme,
                        arrows: const <BoardArrowSpec>[
                          BoardArrowSpec(
                            from: 'e2',
                            to: 'e4',
                            layer: BoardArrowLayer.best,
                          ),
                          BoardArrowSpec(
                            from: 'd2',
                            to: 'd4',
                            layer: BoardArrowLayer.candidate,
                            pvRank: 2,
                          ),
                          BoardArrowSpec(
                            from: 'g1',
                            to: 'f3',
                            layer: BoardArrowLayer.alternative,
                            pvRank: 3,
                          ),
                          BoardArrowSpec(
                            from: 'd8',
                            to: 'h4',
                            layer: BoardArrowLayer.threat,
                          ),
                          BoardArrowSpec(
                            from: 'e7',
                            to: 'e5',
                            layer: BoardArrowLayer.defense,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byKey(const ValueKey<String>('analysis_golden_root')),
        matchesGoldenFile('goldens/analysis_arrows_and_eval.png'),
      );
    });
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/coach/coach_adapter.dart';
import 'package:chess_mastery_studio/src/coach/coach_models.dart';
import 'package:chess_mastery_studio/src/coach/llm_coach_adapter.dart';
import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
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

class _StubCoachEngineService implements EngineService {
  _StubCoachEngineService({this.initialEval});

  EngineEvaluationDto? initialEval;

  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    return const EngineConnectionResult(
      engineId: 42,
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 Coach Test',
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
  }) async {}

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {}

  @override
  Future<EnginePollResult> poll(int engineId) async {
    final EngineEvaluationDto? pending = initialEval;
    initialEval = null;
    return EnginePollResult(
      status: const EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 Coach Test',
        supportsWdl: true,
      ),
      evaluations: pending != null
          ? <EngineEvaluationDto>[pending]
          : const <EngineEvaluationDto>[],
    );
  }

  @override
  Future<void> disconnect(int engineId) async {}
}

class _CustomTestCoachAdapter implements CoachAdapter {
  _CustomTestCoachAdapter(this._bridge);

  final StudioBridge _bridge;

  @override
  String get providerId => 'custom_mock_coach';

  @override
  String get displayName => 'Custom Adapter';

  @override
  Future<CoachExplanationDto> explainPosition({
    required String fen,
    String? engineName,
    List<GroundedPvSummaryDto> pvLines = const <GroundedPvSummaryDto>[],
    String? focusQuestion,
    CoachPersonaDto persona = CoachPersonaDto.beginner,
  }) async {
    final CoachExplanationDto base = await _bridge.explainPosition(
      fen: fen,
      engineName: engineName,
      pvLines: pvLines,
      focusQuestion: focusQuestion,
      persona: persona,
    );
    return CoachExplanationDto(
      providerId: providerId,
      providerKind: CoachProviderKindDto.customExternalAdapter,
      provenanceTag: base.provenanceTag,
      summary: 'Plugged Coach Override [focus=${focusQuestion ?? "none"}]: ${base.summary}',
      keyTakeaways: base.keyTakeaways,
      tacticalAlerts: base.tacticalAlerts,
      positionalFactors: base.positionalFactors,
      engineNotes: base.engineNotes,
      highlightedSquares: base.highlightedSquares,
      factSheet: base.factSheet,
      persona: persona,
      visualArrows: base.visualArrows,
    );
  }
}

void main() {
  late StudioBridge bridge;

  setUpAll(() async {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
    await bridge.ensureInitialized();
  });

  group('Rust FFI Coach bridge', () {
    test('explains fork/pin position offline vs engine-grounded honestly', () async {
      const String forkFen = 'r3k3/2N5/8/8/8/8/8/4K3 b - - 0 1';

      final CoachExplanationDto offline = await bridge.explainPosition(
        fen: forkFen,
        focusQuestion: 'threats',
      );
      expect(offline.providerId, 'offline_engine_grounded');
      expect(offline.provenanceTag, 'structural_facts_only');
      expect(offline.isEngineGrounded, isFalse);
      expect(offline.highlightedSquares, contains('c7'));
      expect(
        offline.tacticalAlerts.any((String a) => a.toLowerCase().contains('fork')),
        isTrue,
      );

      final CoachExplanationDto grounded = await bridge.explainPosition(
        fen: forkFen,
        engineName: 'Stockfish 17',
        pvLines: const <GroundedPvSummaryDto>[
          GroundedPvSummaryDto(
            multipv: 1,
            depth: 17,
            nodes: 310000,
            timeMs: 95,
            scoreCp: 620,
            pvMoves: <String>['Ke8-d7', 'Nc7xa8'],
          ),
        ],
        focusQuestion: 'plan',
      );
      expect(grounded.provenanceTag, 'engine_grounded');
      expect(grounded.isEngineGrounded, isTrue);
      expect(
        grounded.engineNotes.any(
          (String n) => n.contains('depth 17') && n.contains('Ke8-d7'),
        ),
        isTrue,
      );

      await expectLater(
        () => bridge.explainPosition(fen: 'bad fen'),
        throwsA(isA<BridgeException>()),
      );
    });
  });

  group('CoachPanelWidget inside StudioShell', () {
    testWidgets(
      'displays honest offline provenance, highlights squares, and supports pluggable adapters + engine grounding',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const String pinFen =
            'r3k2r/ppp2ppp/2n5/1B2p3/4P3/5N2/PPPP1PPP/R1BQK2R b KQkq - 0 1';

        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => controller.initialize(fen: pinFen));
        addTearDown(controller.dispose);

        final _StubCoachEngineService engineService = _StubCoachEngineService(
          initialEval: EngineEvaluationDto(
            sessionId: controller.sessionId!,
            stateEpoch: controller.snapshot!.epoch,
            searchId: 1,
            depth: 15,
            seldepth: 20,
            nodes: 185000,
            nps: 1500000,
            timeMs: 120,
            bestMoveUci: 'f8c5',
            ponderMoveUci: null,
            isComplete: true,
            lines: const <PvLineDto>[
              PvLineDto(
                multipv: 1,
                score: CentipawnScoreDto(value: 35),
                bound: 'Exact',
                wdl: null,
                uciMoves: <String>['f8c5', 'e1g1'],
                sanMoves: <String>['Bc5', 'O-O'],
              ),
            ],
          ),
        );
        final EngineController engineController = EngineController(
          service: engineService,
          studioBridge: bridge,
        );
        addTearDown(engineController.dispose);

        final CoachAdapterRegistry registry = CoachAdapterRegistry(
          adapters: <CoachAdapter>[
            OfflineEngineGroundedCoach(bridge: bridge),
            _CustomTestCoachAdapter(bridge),
          ],
        );
        addTearDown(registry.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudioShell(
                bridge: bridge,
                controller: controller,
                engineController: engineController,
                coachRegistry: registry,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          ),
        );
        await tester.pump();

        // 1. Switch to Coach tab (engine still disconnected -> offline honest mode)
        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_coach')));
        await tester.pump();

        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey<String>('coach_explain_button')));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('coach_provenance_badge')),
          findsOneWidget,
        );
        expect(
          find.text('Structural Facts Only (Engine Unavailable)'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('coach_highlight_all_button')),
          findsOneWidget,
        );

        // 2. Tap Highlight Key Squares -> updates ChessBoardView highlightedSquares
        final Finder highlightBtn = find.byKey(
          const ValueKey<String>('coach_highlight_all_button'),
        );
        await tester.ensureVisible(highlightBtn);
        await tester.pump();
        await tester.tap(highlightBtn);
        await tester.pump();
        final ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(board.highlightedSquares, isNotEmpty);
        expect(board.highlightedSquares, contains('b5'));

        // 3. Connect mocked Stockfish engine & receive genuine PV evaluation
        await tester.runAsync(() async {
          await engineController.connect();
          await engineController.scheduleAnalysis(
            sessionId: controller.sessionId!,
            stateEpoch: controller.snapshot!.epoch,
            fen: controller.snapshot!.fen,
            debounce: Duration.zero,
          );
          await engineController.pollOnce();
        });
        await tester.pump();

        // Switch focus chip -> auto refreshes with genuine engine grounding
        final Finder focusPlanBtn = find.byKey(
          const ValueKey<String>('coach_focus_plan'),
        );
        await tester.ensureVisible(focusPlanBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(focusPlanBtn);
        });
        await tester.pumpAndSettle();

        expect(
          find.text('Engine Grounded (Stockfish 17 Coach Test)'),
          findsOneWidget,
        );
        expect(find.textContaining('Bc5 O-O'), findsWidgets);

        // 4. Switch to plugged custom CoachAdapter
        final Finder customProviderBtn = find.byKey(
          const ValueKey<String>('coach_provider_custom_mock_coach'),
        );
        await tester.ensureVisible(customProviderBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(customProviderBtn);
        });
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Plugged Coach Override [focus=plan]'),
          findsOneWidget,
        );
      },
    );

    test(
      'Subphase 7.2 FFI candidate diagnosis, blunder ΔW, and OptionalLlmCoachAdapter grounding',
      () async {
        const String trapFen = '4k3/8/3p4/8/8/5N2/8/4K3 w - - 0 1';

        final CandidateMoveDiagnosisDto offlineDiag =
            await bridge.diagnoseCandidateMove(
          fen: trapFen,
          from: 'f3',
          to: 'e5',
        );
        expect(offlineDiag.moveSan, 'Ne5');
        expect(offlineDiag.provenanceTag, 'structural_facts_only');
        expect(offlineDiag.classification, MoveQualityTagDto.structuralOnly);
        expect(offlineDiag.winPctLoss, isNull);
        expect(
          offlineDiag.exposedHangingReasons
              .any((String r) => r.contains('e5')),
          isTrue,
        );

        final CandidateMoveDiagnosisDto blunderDiag =
            await bridge.diagnoseCandidateMove(
          fen: trapFen,
          from: 'f3',
          to: 'e5',
          beforeScoreCp: 320,
          afterScoreCp: -180,
          engineName: 'Stockfish 17',
          bestAlternativeSan: 'Nd4',
          bestAlternativePv: const <String>['Nd4', 'Kd7'],
        );
        expect(blunderDiag.provenanceTag, 'engine_grounded');
        expect(blunderDiag.classification, MoveQualityTagDto.blunder);
        expect(blunderDiag.winPctLoss, greaterThan(20.0));
        expect(
          blunderDiag.mistakeReasons
              .any((String r) => r.contains('Best engine alternative was Nd4')),
          isTrue,
        );

        // Enforce HTTPS/localhost security check on LLM URLs
        const LlmEndpointConfig insecureCfg = LlmEndpointConfig(
          enabled: true,
          endpointUrl: 'http://example.com/v1/chat/completions',
          model: 'gpt-4o-mini',
        );
        expect(
          () => insecureCfg.validateEndpointUri(),
          throwsA(isA<FormatException>()),
        );

        // Valid localhost endpoint sends strictly grounded Rust payload & strips bogus squares
        String capturedBody = '';
        final OptionalLlmCoachAdapter llmAdapter = OptionalLlmCoachAdapter(
          bridge: bridge,
          config: const LlmEndpointConfig(
            enabled: true,
            endpointUrl: 'http://127.0.0.1:11434/v1/chat/completions',
            model: 'llama3.2',
          ),
          transport: (
            Uri endpoint,
            Map<String, String> headers,
            String body,
          ) async {
            capturedBody = body;
            return jsonEncode(<String, dynamic>{
              'choices': <Map<String, dynamic>>[
                <String, dynamic>{
                  'message': <String, dynamic>{
                    'content': jsonEncode(<String, dynamic>{
                      'summary': 'Grounded LLM summary for White.',
                      'key_takeaways': <String>['Protect active knight on f3.'],
                      'highlighted_squares': <String>['f3', 'z9', 'e5'],
                    }),
                  },
                },
              ],
            });
          },
        );

        final CoachExplanationDto llmRes = await llmAdapter.explainPosition(
          fen: trapFen,
          focusQuestion: 'threats',
        );
        expect(capturedBody, contains('NEVER invent legal moves'));
        expect(capturedBody, contains('structural_facts_only'));
        expect(llmRes.summary, 'Grounded LLM summary for White.');
        // Must preserve honest offline provenance even when LLM narrates!
        expect(llmRes.provenanceTag, 'structural_facts_only');
        expect(llmRes.isEngineGrounded, isFalse);
        // Bogus 'z9' filtered strictly; valid squares kept.
        expect(llmRes.highlightedSquares, <String>['f3', 'e5']);
      },
    );

    testWidgets(
      'Subphase 7.2 UI diagnoses hanging candidate move and toggles Optional LLM adapter',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const String trapFen = '4k3/8/3p4/8/8/5N2/8/4K3 w - - 0 1';
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => controller.initialize(fen: trapFen));
        addTearDown(controller.dispose);

        final EngineController engineController = EngineController(
          service: _StubCoachEngineService(),
          studioBridge: bridge,
        );
        addTearDown(engineController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudioShell(
                bridge: bridge,
                controller: controller,
                engineController: engineController,
                initialTheme: BoardThemePreset.classic,
                llmTransport: (
                  Uri endpoint,
                  Map<String, String> headers,
                  String body,
                ) async {
                  return jsonEncode(<String, dynamic>{
                    'choices': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'message': <String, dynamic>{
                          'content': jsonEncode(<String, dynamic>{
                            'summary': 'UI Optional LLM narration.',
                            'key_takeaways': <String>['Watch d6 pawn control over e5.'],
                            'highlighted_squares': <String>['d6', 'e5'],
                          }),
                        },
                      },
                    ],
                  });
                },
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_coach')));
        await tester.pump();

        // Select f3e5 (knight walks onto pawn-attacked e5) in SAN and run Diagnose
        final Finder dropdown = find.byKey(
          const ValueKey<String>('coach_candidate_dropdown'),
        );
        await tester.ensureVisible(dropdown);
        await tester.pump();
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ne5').last);
        await tester.pumpAndSettle();

        final Finder diagnoseBtn = find.byKey(
          const ValueKey<String>('coach_diagnose_move_button'),
        );
        await tester.ensureVisible(diagnoseBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(diagnoseBtn);
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('coach_diagnosis_card')),
          findsOneWidget,
        );
        expect(find.textContaining('Ne5: Structural Check'), findsOneWidget);
        expect(
          find.textContaining('Leaves knight on e5 vulnerable'),
          findsOneWidget,
        );

        // Open Optional LLM config, enable it, apply, and verify narrated summary
        final Finder llmBtn = find.byKey(
          const ValueKey<String>('coach_llm_config_button'),
        );
        await tester.ensureVisible(llmBtn);
        await tester.pump();
        await tester.tap(llmBtn);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('coach_llm_enabled_switch')),
        );
        await tester.pump();

        final Finder saveBtn = find.byKey(
          const ValueKey<String>('coach_llm_save_button'),
        );
        await tester.ensureVisible(saveBtn);
        await tester.pump();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        final Finder explainBtn = find.byKey(
          const ValueKey<String>('coach_explain_button'),
        );
        await tester.ensureVisible(explainBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(explainBtn);
        });
        await tester.pumpAndSettle();

        expect(find.text('UI Optional LLM narration.'), findsOneWidget);
        expect(
          find.text('Structural Facts Only (Engine Unavailable)'),
          findsOneWidget,
        );
      },
    );

    test(
      'Subphase 7.3 FFI Think-Like-a-GM workflow scans opponent resources & blunder gate',
      () async {
        const String scholarsFen =
            'r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3';

        final GmWorkflowReportDto flagged = await bridge.evaluateGmWorkflow(
          fen: scholarsFen,
          candidates: const <GmCandidateMoveInputDto>[
            GmCandidateMoveInputDto(from: 'g8', to: 'f6'),
            GmCandidateMoveInputDto(from: 'g7', to: 'g6'),
          ],
          chosenUci: 'g8f6',
        );
        expect(flagged.provenanceTag, 'structural_facts_only');
        expect(flagged.blunderCheckPassed, isFalse);
        expect(flagged.chosenMoveUci, 'g8f6');
        expect(
          flagged.blunderWarnings.any((String w) => w.contains('Qxf7#')),
          isTrue,
        );

        final GmWorkflowReportDto safe = await bridge.evaluateGmWorkflow(
          fen: scholarsFen,
          candidates: const <GmCandidateMoveInputDto>[
            GmCandidateMoveInputDto(from: 'g8', to: 'f6'),
            GmCandidateMoveInputDto(from: 'g7', to: 'g6'),
          ],
          chosenUci: 'g7g6',
        );
        expect(safe.blunderCheckPassed, isTrue);

        await expectLater(
          () => bridge.evaluateGmWorkflow(
            fen: scholarsFen,
            candidates: const <GmCandidateMoveInputDto>[],
          ),
          throwsA(isA<BridgeException>()),
        );
      },
    );

    testWidgets(
      'Subphase 7.3 Think-Like-a-GM 4-step UI flags Qxf7# trap then commits safe g6 move',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const String scholarsFen =
            'r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3';
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => controller.initialize(fen: scholarsFen));
        addTearDown(controller.dispose);

        final EngineController engineController = EngineController(
          service: _StubCoachEngineService(),
          studioBridge: bridge,
        );
        addTearDown(engineController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudioShell(
                bridge: bridge,
                controller: controller,
                engineController: engineController,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          ),
        );
        await tester.pump();

        // Enter Coach tab -> Think Like a GM mode
        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_coach')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey<String>('coach_mode_gm')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('gm_workflow_panel')),
          findsOneWidget,
        );

        // Pick candidates g8f6 (blunder) and g7g6 (sound)
        final Finder chipNf6 = find.byKey(
          const ValueKey<String>('gm_candidate_chip_g8f6'),
        );
        await tester.ensureVisible(chipNf6);
        await tester.pump();
        await tester.tap(chipNf6);
        await tester.pump();

        final Finder chipG6 = find.byKey(
          const ValueKey<String>('gm_candidate_chip_g7g6'),
        );
        await tester.ensureVisible(chipG6);
        await tester.pump();
        await tester.tap(chipG6);
        await tester.pump();

        // Run GM workflow -> initial chosen is g8f6, flags Qxf7# checkmate!
        final Finder evalBtn = find.byKey(
          const ValueKey<String>('gm_evaluate_button'),
        );
        await tester.ensureVisible(evalBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(evalBtn);
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('gm_blunder_check_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('Qxf7#'), findsWidgets);

        // Switch final move choice to g7g6 -> blunder check passes
        final Finder chooseG6 = find.byKey(
          const ValueKey<String>('gm_choose_final_g7g6'),
        );
        await tester.ensureVisible(chooseG6);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(chooseG6);
        });
        await tester.pumpAndSettle();

        expect(find.textContaining('Blunder check PASSED for g6'), findsOneWidget);

        // Highlight resource squares onto ChessBoardView
        final Finder highlightBtn = find.byKey(
          const ValueKey<String>('gm_highlight_squares_button'),
        );
        await tester.ensureVisible(highlightBtn);
        await tester.pump();
        await tester.tap(highlightBtn);
        await tester.pump();
        final ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(board.highlightedSquares, isNotEmpty);

        // Commit safe g7g6 move cleanly through authoritative Rust transaction
        final Finder commitBtn = find.byKey(
          const ValueKey<String>('gm_commit_move_button'),
        );
        await tester.ensureVisible(commitBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(commitBtn);
        });
        await tester.pumpAndSettle();

        expect(controller.lastTransition?.san, 'g6');
        expect(controller.snapshot?.sideToMove, ChessColorDto.white);
      },
    );

    testWidgets(
      'Subphase 13.2.1 displays ranked SAN candidates without raw coordinates and auto-clears coach arrows on board move',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => controller.initialize());
        addTearDown(controller.dispose);

        final EngineController engineController = EngineController(
          service: _StubCoachEngineService(),
          studioBridge: bridge,
        );
        addTearDown(engineController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudioShell(
                bridge: bridge,
                controller: controller,
                engineController: engineController,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_coach')));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        // Zero raw coordinate strings anywhere in Coach candidate chips or dropdown.
        expect(find.textContaining('P:a2->a3'), findsNothing);
        expect(find.textContaining('PAWN a2 -> a3'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('coach_quick_diag_a2a3')),
          findsNothing,
        );

        // Quick candidate chips use crisp SAN prioritized by chess heuristics (e.g., e4).
        final Finder quickE4 = find.byKey(
          const ValueKey<String>('coach_quick_diag_e2e4'),
        );
        expect(quickE4, findsOneWidget);
        expect(
          find.descendant(of: quickE4, matching: find.text('e4')),
          findsOneWidget,
        );

        // Diagnosing e4 draws a Coach arrow onto the board.
        await tester.ensureVisible(quickE4);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(quickE4);
        });
        await tester.pumpAndSettle();

        final ChessBoardView boardWithArrow = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(boardWithArrow.arrows, isNotEmpty);

        // Advancing board FEN/epoch auto-clears stale _coachArrows immediately.
        await tester.runAsync(() => controller.submitMove('e2', 'e4'));
        await tester.pumpAndSettle();

        final ChessBoardView boardAfterMove = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(boardAfterMove.arrows, isEmpty);
      },
    );

    testWidgets(
      'Subphase 13.2.1 ranks promotion candidates cleanly across Rust FFI and UI',
      (WidgetTester tester) async {
        const String promoFen = '4k3/1P6/8/8/8/8/8/4K3 w - - 0 1';
        final List<RankedCandidateMoveDto> ranked = await tester.runAsync(
          () => bridge.rankCandidateMoves(fen: promoFen),
        ) as List<RankedCandidateMoveDto>;
        expect(ranked, isNotEmpty);
        final RankedCandidateMoveDto? promoQueen = ranked
            .cast<RankedCandidateMoveDto?>()
            .firstWhere(
              (RankedCandidateMoveDto? m) => m?.uci == 'b7b8q',
              orElse: () => null,
            );
        expect(promoQueen, isNotNull);
        expect(promoQueen!.promotion, PieceKindDto.queen);
        expect(promoQueen.san, startsWith('b8=Q'));

        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => controller.initialize(fen: promoFen));
        addTearDown(controller.dispose);

        final EngineController engineController = EngineController(
          service: _StubCoachEngineService(),
          studioBridge: bridge,
        );
        addTearDown(engineController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudioShell(
                bridge: bridge,
                controller: controller,
                engineController: engineController,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_coach')));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        await tester.pumpAndSettle();

        final Finder quickPromo = find.byKey(
          const ValueKey<String>('coach_quick_diag_b7b8q'),
        );
        expect(quickPromo, findsOneWidget);
        expect(
          find.descendant(
            of: quickPromo,
            matching: find.textContaining('b8=Q'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Subphase 14.2.1 switches across 4 Coach Personas with distinct advice and visual board arrows',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const String richFen =
            'r3k2r/ppp2ppp/2n5/1B2p3/4P3/5N2/PPPP1PPP/R1BQK2R b KQkq - 0 1';

        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => controller.initialize(fen: richFen));
        addTearDown(controller.dispose);

        final _StubCoachEngineService engineService = _StubCoachEngineService();
        final EngineController engineController = EngineController(
          service: engineService,
          studioBridge: bridge,
        );
        addTearDown(engineController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudioShell(
                bridge: bridge,
                controller: controller,
                engineController: engineController,
                initialTheme: BoardThemePreset.classic,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_coach')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('coach_persona_selector')),
          findsOneWidget,
        );

        final List<String> capturedSummaries = <String>[];
        for (final CoachPersonaDto persona in CoachPersonaDto.values) {
          final Finder chip = find.byKey(
            ValueKey<String>('coach_persona_${persona.wireName}'),
          );
          await tester.ensureVisible(chip);
          await tester.pump();
          await tester.runAsync(() async {
            await tester.tap(chip);
            await Future<void>.delayed(const Duration(milliseconds: 50));
          });
          await tester.pumpAndSettle();

          final Text summaryWidget = tester.widget<Text>(
            find.byKey(const ValueKey<String>('coach_summary_text')),
          );
          capturedSummaries.add(summaryWidget.data ?? '');
          expect(summaryWidget.data, contains('${persona.displayName} Coach'));
          expect(
            find.byKey(const ValueKey<String>('coach_persona_badge')),
            findsOneWidget,
          );
          expect(
            find.text('Structural Facts Only (Engine Unavailable)'),
            findsOneWidget,
          );

          final ChessBoardView board = tester.widget<ChessBoardView>(
            find.byType(ChessBoardView),
          );
          expect(board.arrows, isNotEmpty);
        }

        expect(capturedSummaries.toSet().length, 4);

        // Switching the board position via a legal move automatically clears Coach arrows.
        await tester.runAsync(() async {
          await controller.submitMove('a7', 'a6');
        });
        await tester.pumpAndSettle();
        final ChessBoardView boardAfterMove = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(boardAfterMove.arrows, isEmpty);
      },
    );
  });
}

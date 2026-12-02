import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_arrows.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/curriculum/curriculum_models.dart';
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

class _NoopEngineService implements EngineService {
  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    return const EngineConnectionResult(
      engineId: 64,
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish Stub',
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
    SearchLimitDto limit = const DepthLimitDto(10),
    bool analyseMode = true,
  }) async {}

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {}

  @override
  Future<EnginePollResult> poll(int engineId) async {
    return const EnginePollResult(
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish Stub',
      ),
      evaluations: <EngineEvaluationDto>[],
    );
  }

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  group('Subphase 4.1 Curriculum Schema, Lesson Player & Guided Annotations', () {
    test(
      'native Rust FFI listBuiltinCurriculum and compileCurriculumModule enforce schema & legality',
      () async {
        final StudioBridge bridge = createStudioBridge(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );
        final List<CompiledCurriculumModuleDto> modules =
            await bridge.listBuiltinCurriculum();

        expect(modules.length, 27);
        expect(modules.first.schemaVersion, '1.0.0');
        expect(modules.first.moduleId, 't1_movement_01');
        expect(modules.first.guidedDemos.first.steps.first.annotationSource,
            'instructional_illustration');
        expect(modules.first.guidedDemos.first.steps.first.autoPlaySan, 'e4');
        expect(
          modules.any(
            (CompiledCurriculumModuleDto m) =>
                m.moduleId == 't2_special_moves_01' && m.exercises.isNotEmpty,
          ),
          isTrue,
        );
        for (final String requiredId in const <String>[
          't2_checkmates_01',
          't3_opening_principles_01',
          't3_opening_traps_01',
          't4_forks_and_skewers_01',
          't4_discovered_and_deflection_01',
          't4_tactical_patterns_01',
          't5_calculation_scan_01',
          't5_calculation_tree_01',
          't6_pawn_structures_01',
          't6_piece_coordination_01',
          't6_opposition_endgames_01',
          't7_advanced_combinations_01',
          't7_pawn_break_trainer_01',
          't7_quiet_forced_drills_01',
          't8_weak_squares_outposts_01',
          't8_imbalances_01',
          't8_prophylaxis_01',
          't9_defensive_resources_01',
          't9_rook_endgames_01',
          't9_minor_queen_endgames_01',
        ]) {
          expect(
            modules.any(
              (CompiledCurriculumModuleDto m) =>
                  m.moduleId == requiredId && m.exercises.length == 2,
            ),
            isTrue,
            reason: 'Expected module $requiredId with 2 exercises',
          );
        }

        // Reject missing instructional_illustration provenance tag via Rust validator
        await expectLater(
          () => bridge.compileCurriculumModule('''
          {
            "schema_version": "1.0.0",
            "content_version": "2026.12.01",
            "module_id": "bad_src",
            "tier": 1,
            "title": "Bad",
            "estimated_minutes": 5,
            "items": [{
              "id": "demo_1",
              "kind": "guided_demo",
              "fen": "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
              "steps": [{
                "explanation": "Fake engine claim",
                "annotation_source": "stockfish_best",
                "highlights": ["e4"],
                "arrows": []
              }]
            }]
          }
          '''),
          throwsA(
            isA<BridgeException>().having(
              (BridgeException e) => e.code,
              'code',
              'IllegalAnnotationSource',
            ),
          ),
        );
      },
    );

    testWidgets(
      'StudioShell Learn tab browses modules, steps guided demos with instructional arrows, and plays step moves',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final StudioBridge bridge = createStudioBridge(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await controller.initialize();
        final EngineController engineController = EngineController(
          service: _NoopEngineService(),
          studioBridge: bridge,
        );
        addTearDown(() {
          controller.dispose();
          engineController.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: controller,
              engineController: engineController,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch inspector to Learn tab
        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_learn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('lesson_player_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('learn_honesty_badge')),
          findsOneWidget,
        );
        expect(find.text('Step 1 / 3'), findsOneWidget);

        // Board displays guided instructional arrows & square highlights
        ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(
          board.arrows.every(
            (BoardArrowSpec a) => a.layer == BoardArrowLayer.instructional,
          ),
          isTrue,
        );
        expect(board.highlightedSquares, containsAll(<String>['e4', 'd5', 'f5']));

        // Play Step 1 move (e2e4 -> White pawn advances to e4 with animated delta)
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_play_move_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_play_move_button')),
        );
        await tester.pumpAndSettle();

        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        expect(board.transition?.san, 'e4');
        expect(board.snapshot.fen, contains('4P3'));

        // Switch to Tier 4 Pins module and advance step
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_module_t4_pins_01')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_module_t4_pins_01')),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('absolute pin'),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_next_step_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_next_step_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Step 2 / 3'), findsOneWidget);

        // Visual Clarity Mode hides lesson arrows & highlights cleanly
        await tester.tap(
          find.byKey(const ValueKey<String>('visual_clarity_toggle')),
        );
        await tester.pumpAndSettle();
        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        expect(board.arrows, isEmpty);
        expect(board.highlightedSquares, isEmpty);
      },
    );

    testWidgets(
      'Interactive Exercise Engine reveals progressive hints, diagnoses mistakes, auto-plays replies, and grades Checkpoints',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final StudioBridge bridge = createStudioBridge(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await controller.initialize();
        final EngineController engineController = EngineController(
          service: _NoopEngineService(),
          studioBridge: bridge,
        );
        addTearDown(() {
          controller.dispose();
          engineController.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: controller,
              engineController: engineController,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter Learn -> Tier 4 Pins -> Practice & Checkpoint
        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_learn')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_module_t4_pins_01')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_module_t4_pins_01')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_mode_exercise')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_mode_exercise')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('learn_exercise_card')),
          findsOneWidget,
        );

        // Request Hint 1 -> highlights e7, e8 on board & accuracy drops to 90%
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_hint_button')),
        );
        await tester.tap(find.byKey(const ValueKey<String>('learn_hint_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('learn_revealed_hint_1')),
          findsOneWidget,
        );
        ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(board.highlightedSquares, containsAll(<String>['e7', 'e8']));
        expect(find.text('Accuracy: 90%'), findsOneWidget);

        // Submit wrong legal move a1 -> a7 via ChessBoardView.onMoveIntent
        board.onMoveIntent!.call('a1', 'a7');
        await tester.pumpAndSettle();
        expect(find.textContaining('escape the e-file pin'), findsOneWidget);
        expect(find.text('Accuracy: 65%'), findsOneWidget);

        // Submit winning move a1 -> e1 -> auto-plays Kf8 -> capture e1 -> e7 -> Solved & Checkpoint Failed (65% < 80%)
        board.onMoveIntent!.call('a1', 'e1');
        await tester.pumpAndSettle(const Duration(milliseconds: 300));
        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        board.onMoveIntent!.call('e1', 'e7');
        await tester.pumpAndSettle();

        expect(find.textContaining('Solved cleanly'), findsOneWidget);
        expect(find.textContaining('Checkpoint incomplete'), findsOneWidget);

        // Retry exercise cleanly with zero hints/mistakes -> Checkpoint PASSED!
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_retry_exercise_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_retry_exercise_button')),
        );
        await tester.pumpAndSettle();

        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        board.onMoveIntent!.call('a1', 'e1');
        await tester.pumpAndSettle(const Duration(milliseconds: 300));
        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        board.onMoveIntent!.call('e1', 'e7');
        await tester.pumpAndSettle();

        expect(find.textContaining('Checkpoint PASSED'), findsOneWidget);
      },
    );

    testWidgets(
      'Subphase 4.3 Notation Explorer, Encyclopedia & Concept Dependency Graph dynamically unlock modules',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final StudioBridge bridge = createStudioBridge(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await controller.initialize();
        final EngineController engineController = EngineController(
          service: _NoopEngineService(),
          studioBridge: bridge,
        );
        addTearDown(() {
          controller.dispose();
          engineController.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: controller,
              engineController: engineController,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_learn')));
        await tester.pumpAndSettle();

        // 1. Visual Notation Explorer: select '#' checkmate and animate Ra8#
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_mode_notation')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_mode_notation')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('notation_symbol_checkmate')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('notation_symbol_checkmate')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('notation_animate_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('notation_animate_button')),
        );
        await tester.pumpAndSettle();

        final ChessBoardView notationBoard = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(notationBoard.transition?.san, 'Ra8#');

        // 2. Chess Encyclopedia search & category filter
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_mode_encyclopedia')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_mode_encyclopedia')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('encyclopedia_search_input')),
          'pin',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('encyclopedia_item_abs_pin')),
          findsOneWidget,
        );

        // 3. Skill Graph shows t4_pins_01 locked until Tier 1 checkpoint passes
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_mode_skill_graph')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_mode_skill_graph')),
        );
        await tester.pumpAndSettle();
        final Text initialT4Status = tester.widget<Text>(
          find.byKey(const ValueKey<String>('dag_status_t4_pins_01')),
        );
        expect(initialT4Status.data, contains('Locked'));

        // Open Tier 1 via Skill Graph, solve exercise cleanly, and verify Tier 4 unlocks!
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('dag_open_t1_movement_01')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('dag_open_t1_movement_01')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_mode_exercise')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_mode_exercise')),
        );
        await tester.pumpAndSettle();

        ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        board.onMoveIntent!.call('d5', 'c7');
        await tester.pumpAndSettle(const Duration(milliseconds: 300));
        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        board.onMoveIntent!.call('c7', 'a8');
        await tester.pumpAndSettle();
        expect(find.textContaining('Checkpoint PASSED'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_mode_skill_graph')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_mode_skill_graph')),
        );
        await tester.pumpAndSettle();
        final Text unlockedT4Status = tester.widget<Text>(
          find.byKey(const ValueKey<String>('dag_status_t4_pins_01')),
        );
        expect(unlockedT4Status.data, contains('Unlocked'));
      },
    );

    testWidgets('golden: Lesson Player with Instructional Illustration board overlay', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final StudioBridge bridge = createStudioBridge(
        nativeLibraryPath: _resolveNativeLibraryPath(),
      );
      final GameSessionController controller = GameSessionController(
        bridge: bridge,
      );
      await controller.initialize();
      final EngineController engineController = EngineController(
        service: _NoopEngineService(),
        studioBridge: bridge,
      );
      addTearDown(() {
        controller.dispose();
        engineController.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
            key: const ValueKey<String>('lesson_player_golden_root'),
            child: StudioShell(
              bridge: bridge,
              controller: controller,
              engineController: engineController,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_learn')));
      await tester.pumpAndSettle();
      final Finder pinModuleBtn = find.byKey(
        const ValueKey<String>('learn_module_t4_pins_01'),
      );
      await tester.ensureVisible(pinModuleBtn);
      await tester.pumpAndSettle();
      await tester.tap(pinModuleBtn);
      await tester.pumpAndSettle();

      await expectLater(
        find.byKey(const ValueKey<String>('lesson_player_golden_root')),
        matchesGoldenFile('goldens/lesson_player_guided_demo.png'),
      );
    });

    testWidgets(
      'Subphase 6.1 Pawn-Break, Quiet-Move, and Forced-Move Trainers filter drills, coach mistakes, and enforce underpromotion',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final StudioBridge bridge = createStudioBridge(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await controller.initialize();
        final EngineController engineController = EngineController(
          service: _NoopEngineService(),
          studioBridge: bridge,
        );
        addTearDown(() {
          controller.dispose();
          engineController.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: controller,
              engineController: engineController,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_learn')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('learn_mode_exercise')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('learn_mode_exercise')),
        );
        await tester.pumpAndSettle();

        // Filter to Pawn-Break Trainer and launch t7_pawn_break_trainer_01_ex_1
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('trainer_filter_pawn_break')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('trainer_filter_pawn_break')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(
            const ValueKey<String>('trainer_jump_t7_pawn_break_trainer_01_ex_1'),
          ),
        );
        await tester.tap(
          find.byKey(
            const ValueKey<String>('trainer_jump_t7_pawn_break_trainer_01_ex_1'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pawn-Break Trainer'), findsOneWidget);
        expect(find.textContaining('structural pawn break'), findsOneWidget);

        // Filter to Quiet-Move Drills and verify Quiet-Move Drill coaching prompt
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('trainer_filter_quiet_move')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('trainer_filter_quiet_move')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(
            const ValueKey<String>('trainer_jump_t7_quiet_forced_drills_01_ex_1'),
          ),
        );
        await tester.tap(
          find.byKey(
            const ValueKey<String>('trainer_jump_t7_quiet_forced_drills_01_ex_1'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Quiet-Move Drill'), findsOneWidget);
        expect(find.textContaining('Look past noisy checks'), findsOneWidget);

        // Filter to Forced-Move Drills and test stalemate c8=Q diagnosis vs forced c8=R!
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('trainer_filter_forced_move')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('trainer_filter_forced_move')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(
            const ValueKey<String>('trainer_jump_t7_quiet_forced_drills_01_ex_2'),
          ),
        );
        await tester.tap(
          find.byKey(
            const ValueKey<String>('trainer_jump_t7_quiet_forced_drills_01_ex_2'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Forced-Move Drill'), findsOneWidget);

        ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        board.onMoveIntent!.call(
          'c7',
          'c8',
          promotion: PieceKindDto.queen,
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('instant stalemate draw'), findsOneWidget);

        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        board.onMoveIntent!.call(
          'c7',
          'c8',
          promotion: PieceKindDto.rook,
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Solved cleanly with c8=R'), findsOneWidget);

        // Subphase 6.3 Defense Filter: test Philidor 6th-rank defense (Rc6 vs Kf8)
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('trainer_filter_defense')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('trainer_filter_defense')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(
            const ValueKey<String>('trainer_jump_t9_rook_endgames_01_ex_1'),
          ),
        );
        await tester.tap(
          find.byKey(
            const ValueKey<String>('trainer_jump_t9_rook_endgames_01_ex_1'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Defensive Trainer'), findsOneWidget);

        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        board.onMoveIntent!.call('e8', 'f8');
        await tester.pumpAndSettle();
        expect(find.textContaining('2. Kf6!'), findsOneWidget);

        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        board.onMoveIntent!.call('c2', 'c6');
        await tester.pumpAndSettle();
        expect(find.textContaining('Solved cleanly with Rc6'), findsOneWidget);
      },
    );
  });
}

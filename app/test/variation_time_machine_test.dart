import 'dart:io';

import 'package:chess_mastery_studio/src/analysis/variation_tree_panel.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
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

class _StubEngineService implements EngineService {
  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    return const EngineConnectionResult(
      engineId: 55,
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
  group('Subphase 3.4 Variation Tree, What-If & Position Time Machine', () {
    testWidgets(
      'branches, collapses, annotates, promotes, deletes, and isolates What-If + Before/After',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 1020);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final StudioBridge bridge = createStudioBridge(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await controller.loadPgn(
          '1. e4 e5 (1... c5 2. Nf3 d6) 2. Nf3 Nc6 *',
        );
        final EngineController engineController = EngineController(
          service: _StubEngineService(),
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

        // Switch inspector to Tree tab
        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_tree')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('variation_tree_panel')),
          findsOneWidget,
        );

        final VariationTreeDto initialTree = controller.variationTree!;
        final VariationNodeDto e4Node = initialTree.nodes.firstWhere(
          (VariationNodeDto n) => n.san == 'e4',
        );
        final VariationNodeDto e5Node = initialTree.nodes.firstWhere(
          (VariationNodeDto n) => n.san == 'e5',
        );
        final VariationNodeDto c5Node = initialTree.nodes.firstWhere(
          (VariationNodeDto n) => n.san == 'c5',
        );

        // 1. Collapse & re-expand branch at e4
        await tester.ensureVisible(
          find.byKey(ValueKey<String>('tree_collapse_${e4Node.id}')),
        );
        await tester.tap(find.byKey(ValueKey<String>('tree_collapse_${e4Node.id}')));
        await tester.pumpAndSettle();
        expect(find.byKey(ValueKey<String>('tree_node_${c5Node.id}')), findsNothing);

        await tester.tap(find.byKey(ValueKey<String>('tree_collapse_${e4Node.id}')));
        await tester.pumpAndSettle();
        expect(find.byKey(ValueKey<String>('tree_node_${c5Node.id}')), findsOneWidget);

        // 2. Jump directly to c5 node (Time Machine jump)
        await tester.ensureVisible(
          find.byKey(ValueKey<String>('tree_node_${c5Node.id}')),
        );
        await tester.tap(find.byKey(ValueKey<String>('tree_node_${c5Node.id}')));
        await tester.pumpAndSettle();
        expect(controller.variationTree!.currentNodeId, c5Node.id);

        // 3. Annotate c5 with NAG (!) and study comment
        await tester.ensureVisible(
          find.byKey(ValueKey<String>('nag_toggle_1_${c5Node.id}')),
        );
        await tester.tap(find.byKey(ValueKey<String>('nag_toggle_1_${c5Node.id}')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(ValueKey<String>('tree_comment_button_${c5Node.id}')),
        );
        await tester.tap(
          find.byKey(ValueKey<String>('tree_comment_button_${c5Node.id}')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(ValueKey<String>('tree_comment_input_${c5Node.id}')),
        );
        await tester.enterText(
          find.byKey(ValueKey<String>('tree_comment_input_${c5Node.id}')),
          'Sharp asymmetrical Sicilian',
        );
        await tester.tap(
          find.byKey(ValueKey<String>('tree_comment_save_${c5Node.id}')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(ValueKey<String>('tree_node_comment_${c5Node.id}')),
          findsOneWidget,
        );
        expect(find.textContaining('1... c5!'), findsOneWidget);

        // 4. Promote c5 variation to mainline, verify e4 children_ids[0] == c5Node.id
        await tester.ensureVisible(
          find.byKey(ValueKey<String>('tree_promote_${c5Node.id}')),
        );
        await tester.tap(
          find.byKey(ValueKey<String>('tree_promote_${c5Node.id}')),
        );
        await tester.pumpAndSettle();
        final VariationNodeDto promotedE4 = controller.variationTree!.nodes
            .firstWhere((VariationNodeDto n) => n.id == e4Node.id);
        expect(promotedE4.childrenIds.first, c5Node.id);

        // 5. Delete sideline e5
        await tester.ensureVisible(
          find.byKey(ValueKey<String>('tree_delete_${e5Node.id}')),
        );
        await tester.tap(
          find.byKey(ValueKey<String>('tree_delete_${e5Node.id}')),
        );
        await tester.pumpAndSettle();
        expect(
          controller.variationTree!.nodes.any((VariationNodeDto n) => n.id == e5Node.id),
          isFalse,
        );

        // 6. Isolated What-If Exploration + Before/After Comparison Peek
        final int epochBeforeWhatIf = controller.snapshot!.epoch;
        final String fenBeforeWhatIf = controller.snapshot!.fen;

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('what_if_enter_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('what_if_enter_button')),
        );
        await tester.pumpAndSettle();

        await controller.stepPreviewMove('g1', 'f3');
        await controller.stepPreviewMove('d7', 'd6');
        await tester.pumpAndSettle();

        expect(controller.preview.isActive, isTrue);
        expect(controller.snapshot!.epoch, epochBeforeWhatIf);
        expect(controller.snapshot!.fen, fenBeforeWhatIf);
        expect(find.byKey(const ValueKey<String>('what_if_line_text')), findsOneWidget);

        // Peek Before -> board displays Anchor FEN
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('comparison_peek_before_toggle')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('comparison_peek_before_toggle')),
        );
        await tester.pumpAndSettle();
        ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(board.snapshot.fen, fenBeforeWhatIf);
        expect(board.isPreviewMode, isTrue);

        // Exit What-If cleanly
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('what_if_exit_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('what_if_exit_button')),
        );
        await tester.pumpAndSettle();
        expect(controller.preview.isActive, isFalse);
        expect(controller.snapshot!.fen, fenBeforeWhatIf);

        // 7. Position Time Machine Slow-Motion Replay From Start
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('tm_replay_from_start_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('tm_replay_from_start_button')),
        );
        await tester.pump();
        expect(controller.variationTree!.currentNodeId, 0);

        await tester.pump(ReplayPacePreset.slowMotion.interval);
        await tester.pump();
        expect(controller.variationTree!.currentNodeId, e4Node.id);

        await tester.pump(ReplayPacePreset.slowMotion.interval);
        await tester.pump();
        expect(controller.variationTree!.currentNodeId, c5Node.id);

        // Pause replay cleanly before teardown
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('tm_play_pause_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('tm_play_pause_button')),
        );
        await tester.pumpAndSettle();
      },
    );

    testWidgets('golden: StudioShell desktop Tree, What-If & Time Machine', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final StudioBridge bridge = createStudioBridge(
        nativeLibraryPath: _resolveNativeLibraryPath(),
      );
      final GameSessionController controller = GameSessionController(
        bridge: bridge,
      );
      await controller.loadPgn(
        '1. e4 e5 (1... c5 2. Nf3 d6) 2. Nf3 Nc6 *',
      );
      final VariationNodeDto c5Node = controller.variationTree!.nodes.firstWhere(
        (VariationNodeDto n) => n.san == 'c5',
      );
      await controller.jumpToNode(c5Node.id);
      await controller.setNodeNags(c5Node.id, const <int>[1]);
      await controller.setNodeComment(c5Node.id, 'Active Sicilian counterplay');

      final EngineController engineController = EngineController(
        service: _StubEngineService(),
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
            key: const ValueKey<String>('variation_tree_golden_root'),
            child: StudioShell(
              bridge: bridge,
              controller: controller,
              engineController: engineController,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_tree')));
      await tester.pumpAndSettle();

      await expectLater(
        find.byKey(const ValueKey<String>('variation_tree_golden_root')),
        matchesGoldenFile('goldens/variation_tree_time_machine.png'),
      );
    });
  });
}

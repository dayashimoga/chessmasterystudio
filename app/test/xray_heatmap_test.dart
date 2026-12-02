import 'dart:io';

import 'package:chess_mastery_studio/src/analysis/xray_models.dart';
import 'package:chess_mastery_studio/src/board/board_heatmap.dart';
import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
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

class _NoopEngineService implements EngineService {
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
        engineName: 'Stockfish Noop',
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
    SearchLimitDto limit = const DepthLimitDto(12),
    bool analyseMode = true,
  }) async {}

  @override
  Future<void> cancelStaleEpoch(int engineId, int currentEpoch) async {}

  @override
  Future<EnginePollResult> poll(int engineId) async {
    return const EnginePollResult(
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish Noop',
      ),
      evaluations: <EngineEvaluationDto>[],
    );
  }

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  group('Subphase 3.3 X-Ray, SEE & Heatmaps (native Rust FFI)', () {
    test(
      'studio_ffi analyzePosition returns pins, forks, SEE exchanges, structure, and mobility',
      () async {
        final StudioBridge bridge = createStudioBridge(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );

        // White knight on c7 forks Ra8 & Re8; Bb3 pins Nf7 to Kg8;
        // White Q@d1 + R@d2 form a d-file battery; pawn structure has isolated pawn on a2.
        const String fen = 'r3r1k1/2N2n2/8/8/8/1B6/P2R4/3Q3K w - - 0 1';
        final PositionXRayReportDto report = await bridge.analyzePosition(fen);

        expect(report.squares.length, 64);
        expect(report.pins.any((PinMotifDto p) => p.pinnedSquare == 'f7' && p.isAbsolute), isTrue);
        expect(
          report.forks.any(
            (ForkMotifDto f) =>
                f.attackerSquare == 'c7' &&
                f.targetSquares.contains('e8') &&
                f.targetSquares.contains('a8'),
          ),
          isTrue,
        );
        expect(
          report.batteries.any(
            (BatteryPairDto b) =>
                b.color == 'white' &&
                ((b.firstSquare == 'd1' && b.secondSquare == 'd2') ||
                    (b.firstSquare == 'd2' && b.secondSquare == 'd1')),
          ),
          isTrue,
        );
        expect(report.whitePawnStructure.isolatedPawns, contains('a2'));
        expect(report.whiteTotalMobility, greaterThan(10));
        expect(report.exchanges, isNotEmpty);
      },
    );

    testWidgets(
      'StudioShell X-Ray tab toggles heatmaps, highlights tactical motifs, and respects Visual Clarity Mode',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final StudioBridge bridge = createStudioBridge(
          nativeLibraryPath: _resolveNativeLibraryPath(),
        );
        const String tacticalFen = 'r3r1k1/2N2n2/8/8/8/1B6/P2R4/3Q3K w - - 0 1';
        final GameSessionController controller = GameSessionController(
          bridge: bridge,
        );
        await controller.initialize(fen: tacticalFen);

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

        // Switch inspector to X-Ray tab
        await tester.tap(find.byKey(const ValueKey<String>('inspector_tab_xray')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('xray_inspector_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('xray_material_balance_text')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('xray_mobility_totals_text')),
          findsOneWidget,
        );

        // Verify heatmap modes update ChessBoardView cleanly
        await tester.tap(
          find.byKey(const ValueKey<String>('heatmap_mode_attackControl')),
        );
        await tester.pumpAndSettle();
        ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(board.heatmapMode, HeatmapMode.attackControl);
        expect(board.xrayReport, isNotNull);

        await tester.tap(
          find.byKey(const ValueKey<String>('heatmap_mode_vulnerability')),
        );
        await tester.pumpAndSettle();
        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        expect(board.heatmapMode, HeatmapMode.vulnerability);

        // Tap a pin motif chip -> highlights pin squares on the board
        final Finder pinChip = find.byKey(const ValueKey<String>('motif_pin_0'));
        expect(pinChip, findsOneWidget);
        await tester.tap(pinChip);
        await tester.pumpAndSettle();

        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        expect(board.highlightedSquares, containsAll(<String>['b3', 'f7', 'g8']));

        // Enter Visual Clarity Mode -> hides X-Ray inspector & disables heatmap overlays
        await tester.tap(
          find.byKey(const ValueKey<String>('visual_clarity_toggle')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('studio_visual_clarity_view')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('xray_inspector_panel')),
          findsNothing,
        );
        board = tester.widget<ChessBoardView>(find.byType(ChessBoardView));
        expect(board.heatmapMode, HeatmapMode.none);
        expect(board.highlightedSquares, isEmpty);
      },
    );

    testWidgets('golden: board heatmap control & SEE risk overlays', (
      WidgetTester tester,
    ) async {
      final StudioBridge bridge = createStudioBridge(
        nativeLibraryPath: _resolveNativeLibraryPath(),
      );
      const String tacticalFen = 'r3r1k1/2N2n2/8/8/8/1B6/P2R4/3Q3K w - - 0 1';
      final GameSessionController controller = GameSessionController(
        bridge: bridge,
      );
      await controller.initialize(fen: tacticalFen);
      final PositionXRayReportDto xray = await bridge.analyzePosition(
        tacticalFen,
      );
      addTearDown(controller.dispose);

      final StudioBoardTheme theme = BoardThemeRegistry.byPreset(
        BoardThemePreset.classic,
      );

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
            key: const ValueKey<String>('heatmap_xray_golden_root'),
            child: ColoredBox(
              color: const Color(0xFF1F2937),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox.square(
                      dimension: 340,
                      child: ChessBoardView(
                        snapshot: controller.snapshot!,
                        theme: theme,
                        heatmapMode: HeatmapMode.attackControl,
                        xrayReport: xray,
                        highlightedSquares: const <String>{'b3', 'f7', 'g8'},
                      ),
                    ),
                    const SizedBox(width: 20),
                    SizedBox.square(
                      dimension: 340,
                      child: ChessBoardView(
                        snapshot: controller.snapshot!,
                        theme: theme,
                        heatmapMode: HeatmapMode.vulnerability,
                        xrayReport: xray,
                        highlightedSquares: const <String>{'c7', 'a8', 'e8'},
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
        find.byKey(const ValueKey<String>('heatmap_xray_golden_root')),
        matchesGoldenFile('goldens/board_heatmap_xray.png'),
      );
    });
  });
}

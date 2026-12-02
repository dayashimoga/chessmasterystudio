import 'dart:io';

import 'package:chess_mastery_studio/src/board/vector_piece_painter.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/labs/labs_models.dart';
import 'package:chess_mastery_studio/src/labs/visualization_labs_controller.dart';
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

void main() {
  late StudioBridge bridge;

  setUpAll(() {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
  });

  group('Subphase 8.3 Visualization, Blindfold & Memory Labs (Rust FFI)', () {
    test('fetches builtin drills, verifies knight hops, and grades memory recall', () async {
      final VisualizationLabsBundleDto bundle =
          await bridge.getVisualizationLabs();
      expect(bundle.coordinatePrompts.length, greaterThanOrEqualTo(12));
      expect(bundle.knightChallenges.length, equals(3));
      expect(bundle.memoryPuzzles.length, equals(3));
      expect(bundle.blindfoldChallenges.length, equals(3));

      // Knight path: legal hop a1 -> b3 -> d2 -> e4 (target)
      final KnightHopCheckResultDto step1 = await bridge.checkKnightHop(
        currentSquare: 'a1',
        nextSquare: 'b3',
        targetSquare: 'e4',
      );
      expect(step1.legal, isTrue);
      expect(step1.arrived, isFalse);
      expect(step1.remainingOptimalHops, equals(2));

      final KnightHopCheckResultDto step2 = await bridge.checkKnightHop(
        currentSquare: 'b3',
        nextSquare: 'd2',
        targetSquare: 'e4',
      );
      expect(step2.legal, isTrue);
      expect(step2.remainingOptimalHops, equals(1));

      final KnightHopCheckResultDto step3 = await bridge.checkKnightHop(
        currentSquare: 'd2',
        nextSquare: 'e4',
        targetSquare: 'e4',
      );
      expect(step3.legal, isTrue);
      expect(step3.arrived, isTrue);

      // Blocked obstacle square rejected cleanly
      final KnightHopCheckResultDto blocked = await bridge.checkKnightHop(
        currentSquare: 'b1',
        nextSquare: 'c3',
        targetSquare: 'd5',
        blockedSquares: const <String>['c3', 'd2'],
      );
      expect(blocked.legal, isFalse);

      // Memory grading: exact vs partial
      final MemoryPuzzleSpecDto first = bundle.memoryPuzzles.first;
      final MemoryGradeReportDto perfect = await bridge.gradeMemoryReconstruction(
        targetFen: first.fen,
        submitted: first.targetPieces,
      );
      expect(perfect.perfect, isTrue);
      expect(perfect.accuracyPct, equals(100.0));

      final MemoryGradeReportDto partial = await bridge.gradeMemoryReconstruction(
        targetFen: first.fen,
        submitted: <MemoryPiecePlacementDto>[first.targetPieces.first],
      );
      expect(partial.perfect, isFalse);
      expect(partial.exactMatches, equals(1));
      expect(partial.accuracyPct, lessThan(100.0));
    });

    testWidgets(
      'StudioShell Blindfold toggle hides vector pieces & Labs widget drives all 4 modes',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        late GameSessionController session;
        late VisualizationLabsController labs;

        await tester.runAsync(() async {
          session = GameSessionController(bridge: bridge);
          await session.initialize();
          labs = VisualizationLabsController(bridge: bridge);
          await labs.ensureLoaded();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              labsController: labs,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Standard starting position renders 32 vector pieces.
        expect(find.byType(VectorPieceWidget), findsNWidgets(32));

        // 1. Toggle global Blindfold Mode on Board tab -> hides vector pieces cleanly.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('blindfold_hide_pieces_toggle')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('blindfold_hide_pieces_toggle')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(VectorPieceWidget), findsNothing);

        // Toggle back off.
        await tester.tap(
          find.byKey(const ValueKey<String>('blindfold_hide_pieces_toggle')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(VectorPieceWidget), findsNWidgets(32));

        // 2. Open Visualization & Blindfold Labs panel -> Coordinates mode.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_labs_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('open_labs_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('visualization_labs_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('labs_coordinates_view')),
          findsOneWidget,
        );
        // First prompt is a1 (dark square).
        await tester.tap(
          find.byKey(const ValueKey<String>('labs_coord_guess_dark')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Score: 1/1'), findsOneWidget);

        // 3. Switch to Knight Path mode and tap b3 cleanly on the board.
        await tester.tap(
          find.byKey(const ValueKey<String>('labs_mode_knightPath')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('labs_knight_view')),
          findsOneWidget,
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('board_square_b3')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('2 optimal hop(s) remaining'), findsOneWidget);

        // 4. Switch to Memory Recall mode, hide position, place Kd8, and grade via Rust FFI.
        await tester.tap(
          find.byKey(const ValueKey<String>('labs_mode_memoryRecall')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('labs_memory_view')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('labs_memory_hide_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('board_square_d8')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('labs_memory_grade_button')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('labs_memory_grade_button')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('labs_memory_grade_card')),
          findsOneWidget,
        );
        expect(find.textContaining('Recalled 1/5'), findsOneWidget);

        // 5. Switch to Blindfold Sequence mode: pieces hidden initially, tapping 'e5' solves drill #1.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('labs_mode_blindfold')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('labs_mode_blindfold')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('labs_blindfold_view')),
          findsOneWidget,
        );
        expect(find.byType(VectorPieceWidget), findsNothing);

        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey<String>('board_square_e5')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Correct! Final move lands on e5'), findsOneWidget);
        expect(find.byType(VectorPieceWidget), findsWidgets);

        // Close back to Board tab cleanly.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('labs_close_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('labs_close_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('visualization_labs_panel')),
          findsNothing,
        );

        await tester.runAsync(() async {
          labs.dispose();
          session.dispose();
        });
      },
    );
  });
}

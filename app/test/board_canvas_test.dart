import 'dart:io';

import 'package:chess_mastery_studio/main.dart';
import 'package:chess_mastery_studio/src/board/board_coordinates.dart';
import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/board/vector_piece_painter.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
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

class _FailingStudioBridge implements StudioBridge {
  @override
  Future<void> ensureInitialized() async {
    throw StateError('Simulated bridge failure');
  }

  @override
  Future<SessionCreatedDto> createSession({String? fen}) async {
    throw StateError('Simulated bridge failure');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late StudioBridge bridge;
  late BoardSnapshotDto startingSnapshot;
  late List<LegalMoveDto> startingLegalMoves;
  late BoardSnapshotDto checkSnapshot;
  late List<LegalMoveDto> checkLegalMoves;

  setUpAll(() async {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
    final GameSessionController controller = GameSessionController(
      bridge: bridge,
    );
    await controller.initialize();
    startingSnapshot = controller.snapshot!;
    startingLegalMoves = controller.legalMoves;
    controller.dispose();

    // Genuine Rust-validated capture & check position: 1. e4 e5 2. Qh5 g6 3. Qxe5+
    final GameSessionController checkController = GameSessionController(
      bridge: bridge,
    );
    await checkController.initialize(
      fen: 'rnbqkbnr/pppp1p1p/6p1/4p2Q/4P3/8/PPPP1PPP/RNB1KBNR w KQkq - 0 3',
    );
    await checkController.submitMove('h5', 'e5');
    checkSnapshot = checkController.snapshot!;
    checkLegalMoves = checkController.legalMoves;
    checkController.dispose();
  });

  group('Board coordinates & orientation flip', () {
    test('algebraicToGrid and gridToAlgebraic invert cleanly on flip', () {
      final GridCoord a1White = algebraicToGrid('a1', flipped: false);
      expect(a1White.col, 0);
      expect(a1White.row, 7);
      expect(gridToAlgebraic(0, 7, flipped: false), 'a1');

      final GridCoord h8White = algebraicToGrid('h8', flipped: false);
      expect(h8White.col, 7);
      expect(h8White.row, 0);
      expect(gridToAlgebraic(7, 0, flipped: false), 'h8');

      final GridCoord a1Black = algebraicToGrid('a1', flipped: true);
      expect(a1Black.col, 7);
      expect(a1Black.row, 0);
      expect(gridToAlgebraic(7, 0, flipped: true), 'a1');

      final GridCoord h8Black = algebraicToGrid('h8', flipped: true);
      expect(h8Black.col, 0);
      expect(h8Black.row, 7);
      expect(gridToAlgebraic(0, 7, flipped: true), 'h8');

      // Standard FIDE square parity: a1 is dark, h1 is light, invariant under flip.
      expect(isLightSquareGrid(a1White.col, a1White.row), isFalse);
      expect(isLightSquareGrid(a1Black.col, a1Black.row), isFalse);
      expect(isLightSquareGrid(7, 7), isTrue); // h1 in white-bottom
    });
  });

  group('All 36 StudioBoardTheme presets & WCAG contrast', () {
    test('registry contains all 36 themes with WCAG >= 4.5 text contrast', () {
      expect(BoardThemeRegistry.all.length, 36);
      expect(
        BoardThemeRegistry.all.map((StudioBoardTheme t) => t.preset).toSet(),
        BoardThemePreset.values.toSet(),
      );

      for (final StudioBoardTheme theme in BoardThemeRegistry.all) {
        expect(
          StudioBoardTheme.contrastRatio(theme.coordOnLight, theme.lightSquare),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.preset.name} coordOnLight vs lightSquare',
        );
        expect(
          StudioBoardTheme.contrastRatio(theme.coordOnDark, theme.darkSquare),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.preset.name} coordOnDark vs darkSquare',
        );
        expect(
          StudioBoardTheme.contrastRatio(theme.frameText, theme.boardFrame),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.preset.name} frameText vs boardFrame',
        );
        expect(
          StudioBoardTheme.contrastRatio(theme.panelText, theme.panelSurface),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.preset.name} panelText vs panelSurface',
        );
        expect(
          StudioBoardTheme.contrastRatio(
            theme.previewBadgeText,
            theme.previewBorder,
          ),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.preset.name} previewBadgeText vs previewBorder',
        );
      }

      final StudioBoardTheme hc = BoardThemeRegistry.byPreset(
        BoardThemePreset.highContrast,
      );
      expect(hc.isHighContrast, isTrue);
      expect(
        StudioBoardTheme.contrastRatio(hc.lightSquare, hc.darkSquare),
        greaterThanOrEqualTo(7.0),
      );

      final StudioBoardTheme cb = BoardThemeRegistry.byPreset(
        BoardThemePreset.colorblindSafe,
      );
      expect(cb.isColorblindSafe, isTrue);

      final StudioBoardTheme darkTheme = BoardThemeRegistry.byPreset(
        BoardThemePreset.dark,
      );
      expect(
        StudioBoardTheme.contrastRatio(
          darkTheme.blackPieceStroke,
          darkTheme.darkSquare,
        ),
        greaterThanOrEqualTo(3.0),
      );
    });
  });

  group('Vector piece gallery & ChessBoardView rendering', () {
    testWidgets('paints all 6 piece kinds x 2 colors x 4 styles without error', (
      WidgetTester tester,
    ) async {
      final StudioBoardTheme theme = BoardThemeRegistry.byPreset(
        BoardThemePreset.classic,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Wrap(
              children: <Widget>[
                for (final VectorPieceStyle style in VectorPieceStyle.values)
                  for (final ChessColorDto color in ChessColorDto.values)
                    for (final PieceKindDto kind in PieceKindDto.values)
                      VectorPieceWidget(
                        kind: kind,
                        color: color,
                        theme: theme,
                        style: style,
                        size: 40,
                      ),
              ],
            ),
          ),
        ),
      );

      expect(
        find.byType(VectorPieceWidget),
        findsNWidgets(
          PieceKindDto.values.length *
              ChessColorDto.values.length *
              VectorPieceStyle.values.length,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'renders starting Rust snapshot, pieceId keys, semantics, preview badge bounds, and board flip',
      (WidgetTester tester) async {
        final StudioBoardTheme theme = BoardThemeRegistry.byPreset(
          BoardThemePreset.wooden,
        );
        String? tappedSquare;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox.square(
                  dimension: 400,
                  child: ChessBoardView(
                    snapshot: startingSnapshot,
                    theme: theme,
                    flipped: false,
                    coordinateMode: CoordinateDisplayMode.insideCorners,
                    selectedSquare: 'e2',
                    legalTargets: startingLegalMoves
                        .where((LegalMoveDto m) => m.from == 'e2')
                        .toList(),
                    isPreviewMode: true,
                    onSquareTap: (String sq) => tappedSquare = sq,
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(VectorPieceWidget), findsNWidgets(32));
        for (final PlacedPieceDto piece in startingSnapshot.pieces) {
          expect(find.byKey(ValueKey<int>(piece.pieceId)), findsOneWidget);
        }

        // Verify Preview Mode badge stays strictly inside ChessBoardView bounds.
        final Rect boardRect = tester.getRect(find.byType(ChessBoardView));
        final Rect badgeRect = tester.getRect(find.text('Preview Mode'));
        expect(badgeRect.top, greaterThanOrEqualTo(boardRect.top));
        expect(badgeRect.bottom, lessThanOrEqualTo(boardRect.bottom));
        expect(badgeRect.left, greaterThanOrEqualTo(boardRect.left));
        expect(badgeRect.right, lessThanOrEqualTo(boardRect.right));

        // Inside-corner coordinate labels present.
        expect(find.text('a'), findsOneWidget);
        expect(find.text('8'), findsOneWidget);

        expect(find.bySemanticsLabel('e1, white king'), findsOneWidget);
        expect(
          find.bySemanticsLabel('e4, empty square, legal destination'),
          findsOneWidget,
        );

        final Offset e1Unflipped = tester.getCenter(
          find.bySemanticsLabel('e1, white king'),
        );
        final Offset e8Unflipped = tester.getCenter(
          find.bySemanticsLabel('e8, black king'),
        );
        expect(e1Unflipped.dy, greaterThan(e8Unflipped.dy));

        await tester.tap(
          find.bySemanticsLabel('e4, empty square, legal destination'),
        );
        expect(tappedSquare, 'e4');

        // Re-render flipped with CoordinateDisplayMode.outsideFrame.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox.square(
                  dimension: 400,
                  child: ChessBoardView(
                    snapshot: startingSnapshot,
                    theme: theme,
                    flipped: true,
                    coordinateMode: CoordinateDisplayMode.outsideFrame,
                  ),
                ),
              ),
            ),
          ),
        );

        final Offset e1Flipped = tester.getCenter(
          find.bySemanticsLabel('e1, white king'),
        );
        final Offset e8Flipped = tester.getCenter(
          find.bySemanticsLabel('e8, black king'),
        );
        expect(e1Flipped.dy, lessThan(e8Flipped.dy));
        expect(find.text('Preview Mode'), findsNothing);
        expect(find.text('a'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);

        // Re-render with CoordinateDisplayMode.hidden -> no coordinate labels.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox.square(
                  dimension: 400,
                  child: ChessBoardView(
                    snapshot: startingSnapshot,
                    theme: theme,
                    coordinateMode: CoordinateDisplayMode.hidden,
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.text('a'), findsNothing);
        expect(find.text('1'), findsNothing);
      },
    );

    testWidgets('renders genuine Rust in-check & capture legal targets cleanly', (
      WidgetTester tester,
    ) async {
      expect(checkSnapshot.inCheck, isTrue);
      expect(checkSnapshot.checkingSquares, contains('e5'));

      final List<LegalMoveDto> captureAndBlockTargets = checkLegalMoves
          .where((LegalMoveDto m) => m.from == 'f8' || m.from == 'd8')
          .toList();
      expect(captureAndBlockTargets, isNotEmpty);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox.square(
                dimension: 400,
                child: ChessBoardView(
                  snapshot: checkSnapshot,
                  theme: BoardThemeRegistry.byPreset(BoardThemePreset.classic),
                  selectedSquare: 'f8',
                  lastMoveFrom: 'h5',
                  lastMoveTo: 'e5',
                  legalTargets: captureAndBlockTargets,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(VectorPieceWidget), findsNWidgets(31));
      expect(tester.takeException(), isNull);
    });
  });

  group('Responsive StudioShell across mobile, tablet, desktop', () {
    Future<void> pumpAtSize(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChessMasteryStudioApp(initialSnapshot: startingSnapshot),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    testWidgets(
      'mobile portrait (<600dp) renders vertical layout & switches theme, piece style, and coordinates',
      (WidgetTester tester) async {
        await pumpAtSize(tester, const Size(390, 844));
        expect(
          find.byKey(const ValueKey<String>('studio_layout_mobile')),
          findsOneWidget,
        );

        final Finder cbChip = find.byKey(
          const ValueKey<String>('theme_chip_colorblindSafe'),
        );
        await tester.ensureVisible(cbChip);
        await tester.pumpAndSettle();
        await tester.tap(cbChip);
        await tester.pumpAndSettle();

        final Finder minimalStyleChip = find.byKey(
          const ValueKey<String>('piece_style_minimalGeometric'),
        );
        await tester.ensureVisible(minimalStyleChip);
        await tester.pumpAndSettle();
        await tester.tap(minimalStyleChip);
        await tester.pumpAndSettle();

        final Finder outsideCoordChip = find.byKey(
          const ValueKey<String>('coord_mode_outsideFrame'),
        );
        await tester.ensureVisible(outsideCoordChip);
        await tester.pumpAndSettle();
        await tester.tap(outsideCoordChip);
        await tester.pumpAndSettle();

        final ChessBoardView board = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(board.theme.preset, BoardThemePreset.colorblindSafe);
        expect(board.pieceStyle, VectorPieceStyle.minimalGeometric);
        expect(board.coordinateMode, CoordinateDisplayMode.outsideFrame);

        final Finder hiddenCoordChip = find.byKey(
          const ValueKey<String>('coord_mode_hidden'),
        );
        await tester.ensureVisible(hiddenCoordChip);
        await tester.pumpAndSettle();
        await tester.tap(hiddenCoordChip);
        await tester.pumpAndSettle();

        final ChessBoardView boardHidden = tester.widget<ChessBoardView>(
          find.byType(ChessBoardView),
        );
        expect(boardHidden.coordinateMode, CoordinateDisplayMode.hidden);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('tablet (600-899dp) renders two-column layout', (
      WidgetTester tester,
    ) async {
      await pumpAtSize(tester, const Size(800, 600));
      expect(
        find.byKey(const ValueKey<String>('studio_layout_tablet')),
        findsOneWidget,
      );
    });

    testWidgets('desktop (>=900dp) renders studio layout & flips board', (
      WidgetTester tester,
    ) async {
      await pumpAtSize(tester, const Size(1440, 900));
      expect(
        find.byKey(const ValueKey<String>('studio_layout_desktop')),
        findsOneWidget,
      );

      final Offset e1Before = tester.getCenter(
        find.bySemanticsLabel('e1, white king'),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('flip_board_button')),
      );
      await tester.pumpAndSettle();
      final Offset e1After = tester.getCenter(
        find.bySemanticsLabel('e1, white king'),
      );
      expect(e1After.dy, lessThan(e1Before.dy));

      // Verify every built-in theme switches cleanly without overflow or error.
      for (final BoardThemePreset preset in BoardThemePreset.values) {
        final Finder chip = find.byKey(
          ValueKey<String>('theme_chip_${preset.name}'),
        );
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('shows honest bridge error UI and retry button on bridge failure', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ChessMasteryStudioApp(bridge: _FailingStudioBridge()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chess Core Bridge Unavailable'), findsOneWidget);
      expect(find.textContaining('Simulated bridge failure'), findsOneWidget);
      expect(find.text('Retry Initialization'), findsOneWidget);
      expect(find.byType(VectorPieceWidget), findsNothing);
    });
  });

  group('Visual golden verification', () {
    testWidgets(
      'matches classic & high-contrast flipped board golden snapshot',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(860, 440);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final StudioBoardTheme classicTheme = BoardThemeRegistry.byPreset(
          BoardThemePreset.classic,
        );
        final StudioBoardTheme highContrastTheme = BoardThemeRegistry.byPreset(
          BoardThemePreset.highContrast,
        );

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: const ValueKey<String>('board_golden_root'),
              child: ColoredBox(
                color: const Color(0xFF1F2937),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox.square(
                        dimension: 400,
                        child: ChessBoardView(
                          snapshot: startingSnapshot,
                          theme: classicTheme,
                          flipped: false,
                          pieceStyle: VectorPieceStyle.classicStaunton,
                          coordinateMode: CoordinateDisplayMode.insideCorners,
                          lastMoveFrom: 'e2',
                          lastMoveTo: 'e4',
                        ),
                      ),
                      const SizedBox(width: 20),
                      SizedBox.square(
                        dimension: 400,
                        child: ChessBoardView(
                          snapshot: startingSnapshot,
                          theme: highContrastTheme,
                          flipped: true,
                          pieceStyle: VectorPieceStyle.minimalGeometric,
                          coordinateMode: CoordinateDisplayMode.outsideFrame,
                          isPreviewMode: true,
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
          find.byKey(const ValueKey<String>('board_golden_root')),
          matchesGoldenFile('goldens/board_classic_and_high_contrast.png'),
        );
      },
    );
  });
}

import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/ui/studio_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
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

  group('Subphase 11.2 WCAG Contrast Audit & Custom Theme Safety', () {
    test('all 36 built-in presets pass WCAG AA+ audit across Light/Dark & auto-fix repairs bad foregrounds',
        () {
      expect(BoardThemeRegistry.all.length, greaterThanOrEqualTo(32));
      expect(BoardThemeRegistry.all.length, equals(36));
      for (final StudioBoardTheme presetTheme in BoardThemeRegistry.all) {
        final StudioThemeContrastAudit audit = presetTheme.auditContrast();
        expect(
          audit.passesWcagAa,
          isTrue,
          reason: 'Theme ${presetTheme.preset.name} failed WCAG AA+ audit',
        );
        for (final Brightness brightness in Brightness.values) {
          final StudioBoardTheme adapted =
              BoardThemeRegistry.adaptSurfaceBrightness(
            presetTheme,
            brightness,
          );
          expect(
            adapted.auditContrast().passesWcagAa,
            isTrue,
            reason:
                'Theme ${presetTheme.preset.name} failed WCAG in ${brightness.name} shell',
          );
          final StudioBoardTheme roundtripped =
              BoardThemeRegistry.fromOverrideMap(
            BoardThemeRegistry.toOverrideMap(adapted),
          );
          expect(
            roundtripped.auditContrast().passesWcagAa,
            isTrue,
          );
          expect(roundtripped.panelSurface, adapted.panelSurface);
        }
      }

      // Intentionally unreadable white-on-white panel + gray-on-cream coords
      final StudioBoardTheme broken = BoardThemeRegistry.byPreset(
        BoardThemePreset.classic,
      ).copyWith(
        panelSurface: Colors.white,
        panelText: const Color(0xFFF3F3F3),
        coordOnLight: const Color(0xFFE5E5D0),
      );
      expect(broken.auditContrast().passesWcagAa, isFalse);

      final StudioBoardTheme fixed = broken.withWcagSafeForegrounds();
      expect(fixed.auditContrast().passesWcagAa, isTrue);
    });
  });

  group('Subphase 11.2 Keyboard Navigation, Semantics & Theme Studio UI', () {
    testWidgets(
      'board exposes check/selection/last-move/cursor Semantics and navigates via Arrow/Enter keys',
      (WidgetTester tester) async {
        final SemanticsHandle semanticsHandle = tester.ensureSemantics();

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        try {
        // White pawn e2 -> e4 -> e5; check black king vs queen check test on custom FEN:
        const String checkFen =
            '4k3/8/8/8/8/8/4Q3/4K3 b - - 0 1';
        await tester.runAsync(() async {
          await session.initialize(fen: checkFen);
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox.square(
                  dimension: 400,
                  child: ChessBoardView(
                    snapshot: session.snapshot!,
                    theme: BoardThemeRegistry.byPreset(
                      BoardThemePreset.highContrast,
                    ),
                    allLegalMoves: session.legalMoves,
                    selectedSquare: 'e8',
                    lastMoveFrom: 'e1',
                    lastMoveTo: 'e2',
                    legalTargets: session.legalMovesFrom('e8'),
                    onMoveIntent: (String from, String to,
                        {PieceKindDto? promotion}) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final SemanticsNode e8Sem = tester.getSemantics(
          find.byKey(const ValueKey<String>('board_square_e8')),
        );
        expect(e8Sem.label, equals('e8, black king'));
        expect(e8Sem.value, contains('in check'));
        expect(e8Sem.value, contains('selected'));

        final SemanticsNode e2Sem = tester.getSemantics(
          find.byKey(const ValueKey<String>('board_square_e2')),
        );
        expect(e2Sem.label, equals('e2, white queen'));
        expect(e2Sem.value, contains('last move'));

        expect(
          find.bySemanticsLabel('d7, empty square, legal destination'),
          findsOneWidget,
        );

        // Move keyboard cursor down onto e1 and verify cursor Semantics updates
        final FocusNode focus = FocusNode();
        addTearDown(focus.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox.square(
                  dimension: 400,
                  child: ChessBoardView(
                    focusNode: focus,
                    snapshot: session.snapshot!,
                    theme: BoardThemeRegistry.byPreset(
                      BoardThemePreset.highContrast,
                    ),
                    allLegalMoves: session.legalMoves,
                    onMoveIntent: (String from, String to,
                        {PieceKindDto? promotion}) {},
                  ),
                ),
              ),
            ),
          ),
        );
        focus.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        // Starting base for unflipped board is e2 -> arrowDown moves to e1
        final SemanticsNode e1Sem = tester.getSemantics(
          find.byKey(const ValueKey<String>('board_square_e1')),
        );
        expect(e1Sem.label, equals('e1, white king'));
        expect(e1Sem.value, contains('keyboard cursor'));

        await tester.runAsync(() async {
          session.dispose();
        });
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'StudioShell opens Accessibility & Theme Studio, customizes board/surface colors, audits WCAG, and resets cleanly',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1366, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() async {
          await session.initialize();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_theme_studio_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('open_theme_studio_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('theme_studio_panel')),
          findsOneWidget,
        );
        expect(
          find.text('WCAG 2.1 AA+ Contrast Audit: PASS'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('keyboard_a11y_cheatsheet')),
          findsOneWidget,
        );

        // Customize dark square & surface palette & Okabe-Ito overlays
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('custom_dark_square_Deep Navy')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('custom_dark_square_Deep Navy')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('custom_surface_Studio Slate')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('custom_surface_Studio Slate')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('WCAG 2.1 AA+ Contrast Audit: PASS'),
          findsOneWidget,
        );

        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(
                  const ValueKey<String>('custom_dark_square_Deep Navy'),
                ),
              )
              .selected,
          isTrue,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('theme_studio_reset_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('theme_studio_reset_button')),
        );
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(
                  const ValueKey<String>('custom_dark_square_Deep Navy'),
                ),
              )
              .selected,
          isFalse,
        );
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(
                  const ValueKey<String>('custom_dark_square_Tournament Green'),
                ),
              )
              .selected,
          isTrue,
        );

        await tester.runAsync(() async {
          session.dispose();
        });
      },
    );

    testWidgets(
      '12.2.1 Quick Theme Picker filters 36 themes across categories, switches piece styles (modernNeo/tournamentClub), and updates StudioShell in 1 click',
      (WidgetTester tester) async {
        expect(
          BoardThemeRegistry.byCategory(BoardThemeCategory.tournament).length,
          equals(8),
        );
        expect(
          BoardThemeRegistry.byCategory(BoardThemeCategory.darkAndNeon).length,
          equals(8),
        );
        expect(
          BoardThemeRegistry.search(query: 'Cyber').single.preset,
          equals(BoardThemePreset.cyberTeal),
        );
        expect(VectorPieceStyle.values.length, equals(4));

        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => session.initialize());

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              initialTheme: BoardThemePreset.classic,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1-click Quick Theme Picker from top bar
        final Finder paletteBtn = find.byKey(
          const ValueKey<String>('quick_theme_picker_button'),
        );
        expect(paletteBtn, findsOneWidget);
        await tester.tap(paletteBtn);
        await tester.pumpAndSettle();
        final Finder dialog = find.byKey(
          const ValueKey<String>('quick_theme_picker_dialog'),
        );
        expect(dialog, findsOneWidget);

        // Filter to Dark & Neon category and select Emerald Night
        await tester.tap(
          find.descendant(
            of: dialog,
            matching: find.byKey(const ValueKey<String>('theme_cat_darkAndNeon')),
          ),
        );
        await tester.pumpAndSettle();
        final Finder emeraldChip = find.descendant(
          of: dialog,
          matching: find.byKey(const ValueKey<String>('theme_chip_emeraldNight')),
        );
        await tester.ensureVisible(emeraldChip);
        await tester.tap(emeraldChip);
        await tester.pumpAndSettle();

        // Also verify search field narrows presets cleanly
        await tester.enterText(
          find.descendant(
            of: dialog,
            matching: find.byKey(
              const ValueKey<String>('theme_picker_search_field'),
            ),
          ),
          'emerald',
        );
        await tester.pumpAndSettle();
        expect(emeraldChip, findsOneWidget);

        // Switch piece style to Modern Neo and Tournament Club
        final Finder modernNeoChip = find.descendant(
          of: dialog,
          matching: find.byKey(const ValueKey<String>('piece_style_modernNeo')),
        );
        await tester.ensureVisible(modernNeoChip);
        await tester.tap(modernNeoChip);
        await tester.pumpAndSettle();
        final Finder clubChip = find.descendant(
          of: dialog,
          matching: find.byKey(
            const ValueKey<String>('piece_style_tournamentClub'),
          ),
        );
        await tester.ensureVisible(clubChip);
        await tester.tap(clubChip);
        await tester.pumpAndSettle();

        // Close dialog
        await tester.tap(
          find.byKey(const ValueKey<String>('quick_theme_picker_close')),
        );
        await tester.pumpAndSettle();
        expect(dialog, findsNothing);

        await tester.runAsync(() async {
          session.dispose();
        });
      },
    );
  });
}

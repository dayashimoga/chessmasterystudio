import 'dart:io';

import 'package:chess_mastery_studio/main.dart';
import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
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

class _MobileStubEngineService implements EngineService {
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
        engineName: 'Stockfish 17 Mobile Test',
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
    return const EnginePollResult(
      status: EngineStatusReportDto(
        kind: EngineStateKind.ready,
        engineName: 'Stockfish 17 Mobile Test',
      ),
      evaluations: <EngineEvaluationDto>[],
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

  group('Subphase 2.1.1 Mobile Persistent Board & Independent Scroll', () {
    testWidgets(
      'keeps board & clocks pinned at top while bottom workspace scrolls, supports resize/compact toggle, and preserves tab scroll offset & game state',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => session.initialize());
        addTearDown(session.dispose);

        final EngineController engine = EngineController(
          service: _MobileStubEngineService(),
          studioBridge: bridge,
        );
        addTearDown(engine.dispose);

        final PlayModeController playCtrl = PlayModeController(
          bridge: bridge,
          sessionController: session,
          engineController: engine,
        );
        addTearDown(playCtrl.dispose);
        playCtrl.setTimeControl(TimeControlPresetDto.blitz5p0);
        await tester.runAsync(() => playCtrl.startNewGame());

        // Advance White clock by 4s so we can prove clock & board state survive resize/tab switch
        playCtrl.clock.advanceBy(const Duration(seconds: 4));
        final int expectedWhiteMsAfter4s = playCtrl.clock.whiteRemainingMs;

        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              engineController: engine,
              playController: playCtrl,
              initialTheme: BoardThemePreset.classic,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('studio_layout_mobile')),
          findsOneWidget,
        );

        final Rect boardRectInitial = tester.getRect(
          find.byType(ChessBoardView),
        );
        expect(boardRectInitial.top, greaterThanOrEqualTo(0));
        expect(boardRectInitial.bottom, lessThan(844));
        expect(
          find.byKey(const ValueKey<String>('play_clock_bar')),
          findsOneWidget,
        );

        // 1. Scroll the Board workspace all the way down to blindfold toggle
        final Finder blindfoldFinder = find.byKey(
          const ValueKey<String>('blindfold_hide_pieces_toggle'),
        );
        await tester.ensureVisible(blindfoldFinder);
        await tester.pumpAndSettle();

        // Board & Clocks MUST remain visible at top! No scrolling off-screen!
        final Rect boardRectAfterScroll = tester.getRect(
          find.byType(ChessBoardView),
        );
        expect(boardRectAfterScroll.top, equals(boardRectInitial.top));
        expect(boardRectAfterScroll.height, equals(boardRectInitial.height));
        expect(
          tester.getRect(find.byKey(const ValueKey<String>('play_clock_bar'))).top,
          greaterThanOrEqualTo(0),
        );
        expect(tester.takeException(), isNull);

        // 2. Verify _WorkspaceScrollBox preserves scroll offset when switching Board -> Analysis -> Board
        final Finder verticalScrollFinder = find
            .descendant(
              of: find.byKey(
                const ValueKey<String>('mobile_workspace_container'),
              ),
              matching: find.byWidgetPredicate(
                (Widget w) =>
                    w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first;
        final double scrolledOffsetBeforeSwitch = tester
            .state<ScrollableState>(verticalScrollFinder)
            .position
            .pixels;
        expect(scrolledOffsetBeforeSwitch, greaterThan(50));

        await tester.tap(
          find.byKey(const ValueKey<String>('inspector_tab_analysis')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('analysis_panel_root')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('inspector_tab_controls')),
        );
        await tester.pumpAndSettle();

        final ScrollableState restoredScroll = tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byKey(
                  const ValueKey<String>('mobile_workspace_container'),
                ),
                matching: find.byWidgetPredicate(
                  (Widget w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                ),
              )
              .first,
        );
        expect(
          restoredScroll.position.pixels,
          closeTo(scrolledOffsetBeforeSwitch, 1.0),
        );

        // 3. Compact Board toggle shrinks board height cleanly & keeps clocks/session alive
        await tester.tap(
          find.byKey(const ValueKey<String>('mobile_board_compact_toggle')),
        );
        await tester.pumpAndSettle();
        final double compactHeight = tester
            .getSize(find.byType(ChessBoardView))
            .height;
        expect(compactHeight, lessThan(boardRectInitial.height));
        expect(playCtrl.clock.whiteRemainingMs, lessThanOrEqualTo(expectedWhiteMsAfter4s));
        expect(playCtrl.clock.isRunning, isTrue);

        // 4. Vertical drag downward expands board back smoothly via resize handle
        await tester.drag(
          find.byKey(const ValueKey<String>('mobile_board_resize_handle')),
          const Offset(0, 120),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(ChessBoardView)).height,
          greaterThan(compactHeight),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders cleanly with zero overflow across 320x568 mini, 360x800 standard, and 568x320 landscape mobile viewports',
      (WidgetTester tester) async {
        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() => session.initialize());
        addTearDown(session.dispose);

        for (final Size viewport in const <Size>[
          Size(320, 568),
          Size(360, 800),
          Size(568, 320),
        ]) {
          await tester.binding.setSurfaceSize(viewport);
          await tester.pumpWidget(
            ChessMasteryStudioApp(
              bridge: bridge,
              controller: session,
              initialTheme: BoardThemePreset.classic,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('studio_layout_mobile')),
            findsOneWidget,
            reason: 'Expected mobile layout at $viewport',
          );
          final Rect boardRect = tester.getRect(find.byType(ChessBoardView));
          expect(boardRect.top, greaterThanOrEqualTo(0));
          expect(boardRect.bottom, lessThanOrEqualTo(viewport.height));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Unexpected overflow/exception at $viewport',
          );
        }
        await tester.binding.setSurfaceSize(null);
      },
    );
  });

  group(
    'Subphase 2.1.2 Desktop/Tablet Layout, Fullscreen Board & Workspace Hub',
    () {
      testWidgets(
        'renders adaptive layouts across 360dp, 768dp, and 1366dp, opens Workspace Hub in <=2 taps with board visible, verifies >=44dp targets, and toggles Fullscreen/Clarity preserving state',
        (WidgetTester tester) async {
          final GameSessionController session = GameSessionController(
            bridge: bridge,
          );
          await tester.runAsync(() => session.initialize());
          addTearDown(session.dispose);

          final EngineController engine = EngineController(
            service: _MobileStubEngineService(),
            studioBridge: bridge,
          );
          addTearDown(engine.dispose);

          final PlayModeController playCtrl = PlayModeController(
            bridge: bridge,
            sessionController: session,
            engineController: engine,
          );
          addTearDown(playCtrl.dispose);
          playCtrl.setTimeControl(TimeControlPresetDto.blitz5p0);
          await tester.runAsync(() => playCtrl.startNewGame());

          for (final (Size viewport, String layoutKey) in const <
              (Size, String)>[
            (Size(360, 800), 'studio_layout_mobile'),
            (Size(568, 320), 'studio_layout_mobile'),
            (Size(768, 900), 'studio_layout_tablet'),
            (Size(1366, 900), 'studio_layout_desktop'),
          ]) {
            await tester.binding.setSurfaceSize(viewport);
            await tester.pumpWidget(
              MaterialApp(
                home: StudioShell(
                  bridge: bridge,
                  controller: session,
                  engineController: engine,
                  playController: playCtrl,
                  initialTheme: BoardThemePreset.classic,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            expect(
              find.byKey(ValueKey<String>(layoutKey)),
              findsOneWidget,
              reason: 'Missing $layoutKey at $viewport',
            );
            expect(find.byType(ChessBoardView), findsOneWidget);

            // Verify >=44dp touch targets on AppBar controls & mobile compact button
            final Size hubBtnSize = tester.getSize(
              find.byKey(
                const ValueKey<String>('open_workspace_hub_appbar_button'),
              ),
            );
            expect(hubBtnSize.width, greaterThanOrEqualTo(44));
            expect(hubBtnSize.height, greaterThanOrEqualTo(44));
            if (viewport.width < 600 && viewport.height >= 450) {
              final Size compactSize = tester.getSize(
                find.byKey(
                  const ValueKey<String>('mobile_board_compact_toggle'),
                ),
              );
              expect(compactSize.width, greaterThanOrEqualTo(44));
              expect(compactSize.height, greaterThanOrEqualTo(44));
            }

            // Enter Fullscreen Board Mode at every breakpoint (portrait/landscape/tablet/desktop)
            await tester.tap(
              find.byKey(const ValueKey<String>('fullscreen_board_toggle')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const ValueKey<String>('studio_fullscreen_board_view')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey<String>('play_clock_bar')),
              findsOneWidget,
            );
            expect(find.byType(ChessBoardView), findsOneWidget);

            await tester.tap(
              find.byKey(const ValueKey<String>('exit_fullscreen_board_button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          // Switch to Analysis tab, open Workspace Hub in 1 tap, and reach Opening Repertoire in tap 2 with board still visible!
          await tester.tap(
            find.byKey(const ValueKey<String>('inspector_tab_analysis')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey<String>('open_workspace_hub_appbar_button'),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('studio_workspace_hub')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('workspace_hub_card_training')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('workspace_hub_card_openings')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('workspace_hub_card_system')),
            findsOneWidget,
          );
          expect(find.byType(ChessBoardView), findsOneWidget);

          final Finder repBtn = find.byKey(
            const ValueKey<String>('open_repertoires_button'),
          );
          expect(tester.getSize(repBtn).height, greaterThanOrEqualTo(44));
          await tester.tap(repBtn);
          await tester.pumpAndSettle();
          expect(find.byType(ChessBoardView), findsOneWidget);

          // Toggle Visual Clarity Mode -> hides chrome -> Exit restores Desktop layout cleanly
          await tester.tap(
            find.byKey(const ValueKey<String>('visual_clarity_toggle')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('studio_visual_clarity_view')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('exit_visual_clarity_button')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('studio_layout_desktop')),
            findsOneWidget,
          );
          expect(playCtrl.clock.isRunning, isTrue);

          // Verify Fullscreen Board Mode WITHOUT an active timed clock across portrait mobile, landscape mobile, and desktop
          for (final Size viewport in const <Size>[
            Size(360, 800),
            Size(568, 320),
            Size(1366, 900),
          ]) {
            await tester.binding.setSurfaceSize(viewport);
            await tester.pumpWidget(
              MaterialApp(
                home: StudioShell(
                  bridge: bridge,
                  controller: session,
                  engineController: engine,
                  initialTheme: BoardThemePreset.classic,
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey<String>('fullscreen_board_toggle')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const ValueKey<String>('studio_fullscreen_board_view')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey<String>('play_clock_bar')),
              findsNothing,
            );
            expect(find.byType(ChessBoardView), findsOneWidget);
            await tester.tap(
              find.byKey(const ValueKey<String>('exit_fullscreen_board_button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          await tester.binding.setSurfaceSize(null);
        },
      );
    },
  );
}

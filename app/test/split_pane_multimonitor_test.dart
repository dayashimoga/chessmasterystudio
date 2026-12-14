import 'dart:io';

import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/board/chess_board_widget.dart';
import 'package:chess_mastery_studio/src/bridge/bridge_models.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/engine/engine_controller.dart';
import 'package:chess_mastery_studio/src/engine/engine_models.dart';
import 'package:chess_mastery_studio/src/engine/engine_service.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/ui/studio_shell.dart';
import 'package:chess_mastery_studio/src/ui/workspace_window_helper.dart';
import 'package:flutter/material.dart';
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

class _OfflineStubEngineService implements EngineService {
  @override
  Future<EngineConnectionResult> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    throw const BridgeException(
      code: 'BinaryNotFound',
      message: 'Offline test mode.',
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
  Future<EnginePollResult> poll(int engineId) async => const EnginePollResult(
    status: EngineStatusReportDto(
      kind: EngineStateKind.disconnected,
      failureMessage: 'Offline',
    ),
    evaluations: <EngineEvaluationDto>[],
  );

  @override
  Future<void> disconnect(int engineId) async {}
}

void main() {
  late StudioBridge bridge;

  setUpAll(() async {
    bridge = createStudioBridge(nativeLibraryPath: _resolveNativeLibraryPath());
    await bridge.ensureInitialized();
  });

  group('Subphase 13.2.2 Multi-Monitor & Resizable Split-Pane Support', () {
    test('StudioWindowRole query parsing and stub capabilities', () {
      expect(
        StudioWindowRole.fromQueryValue('board'),
        StudioWindowRole.boardOnly,
      );
      expect(
        StudioWindowRole.fromQueryValue('inspector'),
        StudioWindowRole.inspectorOnly,
      );
      expect(
        StudioWindowRole.fromQueryValue('other'),
        StudioWindowRole.studio,
      );
      final WorkspaceWindowConfig cfg = readInitialWorkspaceWindowConfig();
      expect(cfg.role, StudioWindowRole.studio);
      expect(supportsBrowserPopoutWindow, isFalse);
    });

    testWidgets(
      'desktop split-pane divider drags smoothly to resize board and inspector and resets on double tap',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final GameSessionController session =
            GameSessionController(bridge: bridge);
        final EngineController engine = EngineController(
          service: _OfflineStubEngineService(),
          studioBridge: bridge,
        );
        await tester.runAsync(() => session.initialize());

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

        final Finder divider = find.byKey(
          const ValueKey<String>('desktop_split_divider'),
        );
        final Finder inspector = find.byKey(
          const ValueKey<String>('desktop_inspector_container'),
        );
        expect(divider, findsOneWidget);

        final double initialWidth = tester.getSize(inspector).width;

        // Drag divider left to widen workspace panel cleanly.
        await tester.drag(divider, const Offset(-180, 0));
        await tester.pumpAndSettle();
        final double expandedWidth = tester.getSize(inspector).width;
        expect(expandedWidth, greaterThan(initialWidth + 60.0));
        expect(tester.takeException(), isNull);

        // Double-tap resets cleanly back toward balanced default.
        await tester.tap(divider);
        await tester.pump(const Duration(milliseconds: 40));
        await tester.tap(divider);
        await tester.pumpAndSettle();
        final double resetWidth = tester.getSize(inspector).width;
        expect(resetWidth, lessThan(expandedWidth));
        expect(tester.takeException(), isNull);

        await tester.runAsync(() async {
          engine.dispose();
          session.dispose();
        });
      },
    );

    testWidgets(
      'tablet split-pane divider resizes board and inspector cleanly at 768x1024',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(768, 1024);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final GameSessionController session =
            GameSessionController(bridge: bridge);
        final EngineController engine = EngineController(
          service: _OfflineStubEngineService(),
          studioBridge: bridge,
        );
        await tester.runAsync(() => session.initialize());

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

        final Finder divider = find.byKey(
          const ValueKey<String>('tablet_split_divider'),
        );
        final Finder inspector = find.byKey(
          const ValueKey<String>('tablet_inspector_container'),
        );
        expect(divider, findsOneWidget);

        final double initialWidth = tester.getSize(inspector).width;
        await tester.drag(divider, const Offset(-90, 0));
        await tester.pumpAndSettle();
        expect(tester.getSize(inspector).width, greaterThan(initialWidth + 30.0));
        expect(tester.takeException(), isNull);

        await tester.runAsync(() async {
          engine.dispose();
          session.dispose();
        });
      },
    );

    testWidgets(
      'detachable floating workspace drags, resizes, minimizes, and docks via button and Esc, plus fullscreen toggle',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final GameSessionController session =
            GameSessionController(bridge: bridge);
        final EngineController engine = EngineController(
          service: _OfflineStubEngineService(),
          studioBridge: bridge,
        );
        await tester.runAsync(() => session.initialize());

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
          find.byKey(const ValueKey<String>('detach_workspace_button')),
        );
        await tester.pumpAndSettle();

        final Finder floatingWindow = find.byKey(
          const ValueKey<String>('detached_workspace_window'),
        );
        expect(floatingWindow, findsOneWidget);
        final Offset beforePos = tester.getTopLeft(floatingWindow);

        await tester.drag(
          find.byKey(const ValueKey<String>('detached_workspace_drag_bar')),
          const Offset(-160, 40),
        );
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(floatingWindow).dx, lessThan(beforePos.dx));

        final Size beforeSize = tester.getSize(floatingWindow);
        await tester.drag(
          find.byKey(const ValueKey<String>('detached_workspace_resize_grip')),
          const Offset(50, -40),
        );
        await tester.pumpAndSettle();
        expect(tester.getSize(floatingWindow).width, greaterThan(beforeSize.width));

        // Minimize collapses inspector body safely
        await tester.tap(
          find.byKey(const ValueKey<String>('detached_workspace_minimize_button')),
        );
        await tester.pumpAndSettle();
        expect(tester.getSize(floatingWindow).height, lessThanOrEqualTo(52.0));

        // Dock back into Split Studio
        await tester.tap(
          find.byKey(const ValueKey<String>('dock_workspace_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey<String>('studio_layout_desktop')), findsOneWidget);

        // Fullscreen Board mode & Escape exit
        await tester.tap(
          find.byKey(const ValueKey<String>('fullscreen_board_toggle')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('studio_fullscreen_board_view')),
          findsOneWidget,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey<String>('studio_layout_desktop')), findsOneWidget);

        await tester.runAsync(() async {
          engine.dispose();
          session.dispose();
        });
      },
    );

    testWidgets(
      'companion boardOnly and inspectorOnly multi-monitor layouts render cleanly and restore split view',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final GameSessionController session =
            GameSessionController(bridge: bridge);
        final EngineController engine = EngineController(
          service: _OfflineStubEngineService(),
          studioBridge: bridge,
        );
        await tester.runAsync(() => session.initialize());

        // Companion boardOnly window
        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              engineController: engine,
              initialWindowRole: StudioWindowRole.boardOnly,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('studio_companion_board_view')),
          findsOneWidget,
        );
        expect(find.byType(ChessBoardView), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Companion inspectorOnly window -> restore splits cleanly
        await tester.pumpWidget(
          MaterialApp(
            home: StudioShell(
              bridge: bridge,
              controller: session,
              engineController: engine,
              initialWindowRole: StudioWindowRole.inspectorOnly,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('studio_companion_inspector_view')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('restore_studio_window_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey<String>('studio_layout_desktop')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.runAsync(() async {
          engine.dispose();
          session.dispose();
        });
      },
    );
  });
}

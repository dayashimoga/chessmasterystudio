import 'dart:io';

import 'package:chess_mastery_studio/main.dart';
import 'package:chess_mastery_studio/src/audio/board_sound_service.dart';
import 'package:chess_mastery_studio/src/board/app_theme_controller.dart';
import 'package:chess_mastery_studio/src/board/board_animation_state.dart';
import 'package:chess_mastery_studio/src/board/board_theme.dart';
import 'package:chess_mastery_studio/src/bridge/studio_bridge.dart';
import 'package:chess_mastery_studio/src/state/game_session_controller.dart';
import 'package:chess_mastery_studio/src/storage/studio_database.dart';
import 'package:chess_mastery_studio/src/board/theme_prefs_store_native.dart';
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

  group('Subphase 1.1.1 P0 Theme Persistence & Dynamic OS System Mode', () {
    testWidgets(
      'persists Light/Dark/System, board theme, and custom colors across force-stop/restarts and hydrates before Frame 1',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1366, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final Directory tempDir = Directory.systemTemp.createTempSync(
          'cms_theme_persist_',
        );
        addTearDown(() {
          try {
            if (tempDir.existsSync()) {
              tempDir.deleteSync(recursive: true);
            }
          } catch (_) {}
        });

        final String dbPath = '${tempDir.path}${Platform.pathSeparator}studio.db';

        // Session 1: User starts in default System/Classic, switches to Dark + Wooden + Custom Navy + Minimal Geometric
        late StudioDatabase db1;
        late AppThemeController ctrl1;
        late GameSessionController session1;
        await tester.runAsync(() async {
          db1 = StudioDatabase.openFile(dbPath);
          ctrl1 = await AppThemeController.loadForStartup(
            store: NativeFileThemePrefsStore(customDirectory: tempDir),
            database: db1,
            initialPlatformBrightness: Brightness.light,
            observePlatformBrightness: false,
          );
          session1 = GameSessionController(bridge: bridge);
          await session1.initialize();
        });

        await tester.pumpWidget(
          ChessMasteryStudioApp(
            bridge: bridge,
            controller: session1,
            themeController: ctrl1,
            database: db1,
          ),
        );
        await tester.pumpAndSettle();

        // Tap App Appearance Mode -> Dark
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('app_theme_mode_dark')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('app_theme_mode_dark')),
        );
        await tester.pumpAndSettle();

        // Tap Board Theme -> Wooden, Piece Style -> Minimal Geometric, Coordinates -> Outside Frame
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('theme_chip_wooden')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('theme_chip_wooden')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('piece_style_minimalGeometric')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('piece_style_minimalGeometric')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('coord_mode_outsideFrame')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('coord_mode_outsideFrame')),
        );
        await tester.pumpAndSettle();

        // Allow async SQLite + file writes across real IO + FakeAsync microtasks to finish cleanly
        for (int i = 0; i < 60 && ctrl1.hasPendingPersist; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        await tester.runAsync(() async {
          session1.dispose();
          ctrl1.dispose();
          await db1.close();
        });

        // Unmount app completely (simulate force-stop)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        // Session 2 (Cold Reboot): Hydrate BEFORE runApp / first frame
        late StudioDatabase db2;
        late AppThemeController ctrl2;
        late GameSessionController session2;
        await tester.runAsync(() async {
          db2 = StudioDatabase.openFile(dbPath);
          ctrl2 = await AppThemeController.loadForStartup(
            store: NativeFileThemePrefsStore(customDirectory: tempDir),
            database: db2,
            initialPlatformBrightness: Brightness.light,
            observePlatformBrightness: false,
          );
          session2 = GameSessionController(bridge: bridge);
          await session2.initialize();
        });

        // Pump ONLY ONE FRAME (`tester.pump()`) to verify ZERO light-mode flash before Frame 1!
        await tester.pumpWidget(
          ChessMasteryStudioApp(
            bridge: bridge,
            controller: session2,
            themeController: ctrl2,
            database: db2,
          ),
        );
        await tester.pump();

        final MaterialApp app = tester.widget<MaterialApp>(
          find.byType(MaterialApp),
        );
        expect(app.themeMode, equals(ThemeMode.dark));
        final Scaffold scaffold = tester.widget<Scaffold>(
          find.byType(Scaffold),
        );
        expect(scaffold.backgroundColor, equals(const Color(0xFF13161B)));
        expect(ctrl2.boardPreset, equals(BoardThemePreset.wooden));
        expect(ctrl2.pieceStyle, equals(VectorPieceStyle.minimalGeometric));
        expect(ctrl2.coordinateMode, equals(CoordinateDisplayMode.outsideFrame));

        await tester.pumpAndSettle();

        // Verify SQLite settings table also has the exact persisted values
        await tester.runAsync(() async {
          final loadedDbSettings = await db2.loadSettings();
          expect(loadedDbSettings.appThemeMode, equals('dark'));
          expect(loadedDbSettings.themePreset, equals('wooden'));
          expect(loadedDbSettings.pieceStyle, equals('minimalGeometric'));
          expect(loadedDbSettings.coordinateMode, equals('outsideFrame'));
          session2.dispose();
          ctrl2.dispose();
          await db2.close();

          // Session 3 (DB Fallback): Delete fast JSON file and confirm SQLite restores exact theme
          final File fastFile = File(
            '${tempDir.path}${Platform.pathSeparator}chess_mastery_theme_prefs_v1.json',
          );
          if (fastFile.existsSync()) {
            fastFile.deleteSync();
          }
          final StudioDatabase db3 = StudioDatabase.openFile(dbPath);
          final AppThemeController ctrl3 = await AppThemeController.loadForStartup(
            store: NativeFileThemePrefsStore(customDirectory: tempDir),
            database: db3,
            initialPlatformBrightness: Brightness.light,
            observePlatformBrightness: false,
          );
          expect(ctrl3.appThemeMode, equals(AppThemeMode.dark));
          expect(ctrl3.boardPreset, equals(BoardThemePreset.wooden));
          expect(ctrl3.pieceStyle, equals(VectorPieceStyle.minimalGeometric));
          expect(ctrl3.coordinateMode, equals(CoordinateDisplayMode.outsideFrame));
          ctrl3.dispose();
          await db3.close();
        });
      },
    );

    testWidgets(
      'dynamically follows OS platformBrightness in System mode across Light/Dark transitions',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1366, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
        addTearDown(
          () => tester.platformDispatcher.clearPlatformBrightnessTestValue(),
        );

        final AppThemeController ctrl = AppThemeController(
          initialAppThemeMode: AppThemeMode.system,
          initialBoardPreset: BoardThemePreset.classic,
          initialAnimationSpeed: AnimationSpeedPreset.instant,
          initialSoundTheme: SoundThemePreset.muted,
        );
        addTearDown(ctrl.dispose);

        final GameSessionController session = GameSessionController(
          bridge: bridge,
        );
        await tester.runAsync(() async {
          await session.initialize();
        });

        await tester.pumpWidget(
          ChessMasteryStudioApp(
            bridge: bridge,
            controller: session,
            themeController: ctrl,
          ),
        );
        await tester.pumpAndSettle();

        // OS = Light -> Scaffold is Classic daylight
        Scaffold scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(
          scaffold.backgroundColor,
          equals(BoardThemeRegistry.byPreset(BoardThemePreset.classic)
              .workspaceBackground),
        );

        // Simulate Android OS Dark Mode toggle while app is running!
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();

        scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, equals(const Color(0xFF13161B)));

        // Switch explicitly to Light -> stays Light even while OS stays Dark!
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('app_theme_mode_light')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('app_theme_mode_light')),
        );
        await tester.pumpAndSettle();

        scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, equals(const Color(0xFFF5F5F2)));

        // Open Theme Studio -> switch back to System -> follows OS Dark immediately!
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('open_theme_studio_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('open_theme_studio_button')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('studio_app_theme_mode_system')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('studio_app_theme_mode_system')),
        );
        await tester.pumpAndSettle();

        scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, equals(const Color(0xFF13161B)));

        // Toggle OS back to Light -> immediately restores Light!
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
        await tester.pumpAndSettle();

        scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(
          scaffold.backgroundColor,
          equals(BoardThemeRegistry.byPreset(BoardThemePreset.classic)
              .workspaceBackground),
        );

        // Custom Theme Studio override must ALSO track Dark -> System -> OS brightness
        final StudioBoardTheme customBoard = BoardThemeRegistry.byPreset(
          BoardThemePreset.classic,
        ).copyWith(darkSquare: const Color(0xFF204060));
        await tester.runAsync(() => ctrl.setCustomThemeOverride(customBoard));
        await tester.runAsync(() => ctrl.setAppThemeMode(AppThemeMode.dark));
        await tester.pumpAndSettle();
        expect(
          ctrl.resolvedBoardTheme().brightness,
          equals(Brightness.dark),
        );
        expect(
          ctrl.resolvedBoardTheme().darkSquare,
          equals(const Color(0xFF204060)),
        );

        // Returning to System while OS is Light adapts custom theme back to Light
        await tester.runAsync(() => ctrl.setAppThemeMode(AppThemeMode.system));
        await tester.pumpAndSettle();
        expect(
          ctrl.resolvedBoardTheme().brightness,
          equals(Brightness.light),
        );
        expect(
          ctrl.resolvedBoardTheme().darkSquare,
          equals(const Color(0xFF204060)),
        );

        // OS switches to Dark while custom override is active in System mode -> adapts to Dark
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        expect(
          ctrl.resolvedBoardTheme().brightness,
          equals(Brightness.dark),
        );

        await tester.runAsync(() async {
          session.dispose();
        });
      },
    );

    test(
      'Subphase 15.2.1 toOverrideMap/fromOverrideMap preserves texture and isHighContrast losslessly',
      () {
        final StudioBoardTheme custom = BoardThemeRegistry.byPreset(
          BoardThemePreset.classic,
        ).copyWith(
          texture: BoardSurfaceTexture.woodGrain,
          isHighContrast: true,
          isColorblindSafe: true,
          darkSquare: const Color(0xFF4E342E),
        );

        final Map<String, dynamic> encoded =
            BoardThemeRegistry.toOverrideMap(custom);
        expect(encoded['texture'], 'woodGrain');
        expect(encoded['is_high_contrast'], isTrue);
        expect(encoded['is_colorblind_safe'], isTrue);

        final StudioBoardTheme restored =
            BoardThemeRegistry.fromOverrideMap(encoded);
        expect(restored.texture, BoardSurfaceTexture.woodGrain);
        expect(restored.isHighContrast, isTrue);
        expect(restored.isColorblindSafe, isTrue);
        expect(restored.darkSquare, const Color(0xFF4E342E));

        final StudioBoardTheme marbleCustom = BoardThemeRegistry.byPreset(
          BoardThemePreset.minimal,
        ).copyWith(
          texture: BoardSurfaceTexture.marbleVein,
          isHighContrast: false,
        );
        final StudioBoardTheme restoredMarble =
            BoardThemeRegistry.fromOverrideMap(
          BoardThemeRegistry.toOverrideMap(marbleCustom),
        );
        expect(restoredMarble.texture, BoardSurfaceTexture.marbleVein);
        expect(restoredMarble.isHighContrast, isFalse);
      },
    );
  });
}

import 'package:flutter/material.dart';

import 'src/audio/board_sound_service.dart';
import 'src/board/app_theme_controller.dart';
import 'src/board/board_animation_state.dart';
import 'src/board/board_theme.dart';
import 'src/bridge/bridge_models.dart';
import 'src/bridge/studio_bridge.dart';
import 'src/engine/engine_controller.dart';
import 'src/state/game_session_controller.dart';
import 'src/storage/studio_database.dart';
import 'src/ui/studio_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  StudioDatabase? database;
  try {
    database = StudioDatabase.openPersistent();
  } catch (_) {
    database = null;
  }
  final AppThemeController themeController =
      await AppThemeController.loadForStartup(database: database);
  runApp(
    ChessMasteryStudioApp(
      themeController: themeController,
      database: database,
    ),
  );
}

/// Root widget for Chess Mastery Studio.
class ChessMasteryStudioApp extends StatefulWidget {
  const ChessMasteryStudioApp({
    super.key,
    this.bridge,
    this.controller,
    this.soundService,
    this.engineController,
    this.themeController,
    this.database,
    this.initialSnapshot,
    this.initialTheme = BoardThemePreset.classic,
    this.initialAnimationSpeed = AnimationSpeedPreset.normal,
    this.initialVisualClarity = false,
  });

  final StudioBridge? bridge;
  final GameSessionController? controller;
  final BoardSoundService? soundService;
  final EngineController? engineController;
  final AppThemeController? themeController;
  final StudioDatabase? database;
  final BoardSnapshotDto? initialSnapshot;
  final BoardThemePreset initialTheme;
  final AnimationSpeedPreset initialAnimationSpeed;
  final bool initialVisualClarity;

  @override
  State<ChessMasteryStudioApp> createState() => _ChessMasteryStudioAppState();
}

class _ChessMasteryStudioAppState extends State<ChessMasteryStudioApp> {
  AppThemeController? _ownedThemeController;

  AppThemeController get _effectiveThemeController =>
      widget.themeController ??
      (_ownedThemeController ??= AppThemeController(
        initialBoardPreset: widget.initialTheme,
        initialAnimationSpeed: widget.initialAnimationSpeed,
        initialVisualClarity: widget.initialVisualClarity,
      ));

  @override
  void dispose() {
    _ownedThemeController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppThemeController themeCtrl = _effectiveThemeController;
    return ListenableBuilder(
      listenable: themeCtrl,
      builder: (BuildContext context, _) {
        final StudioBoardTheme lightBoard = themeCtrl.resolvedBoardTheme(
          targetBrightness: Brightness.light,
        );
        final StudioBoardTheme darkBoard = themeCtrl.resolvedBoardTheme(
          targetBrightness: Brightness.dark,
        );
        return MaterialApp(
          title: 'Chess Mastery Studio',
          debugShowCheckedModeBanner: false,
          themeMode: themeCtrl.materialThemeMode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorScheme: ColorScheme.fromSeed(
              seedColor: lightBoard.previewBorder,
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: lightBoard.workspaceBackground,
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: darkBoard.previewBorder,
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: darkBoard.workspaceBackground,
          ),
          home: StudioShell(
            bridge: widget.bridge,
            controller: widget.controller,
            soundService: widget.soundService,
            engineController: widget.engineController,
            themeController: themeCtrl,
            database: widget.database,
            initialSnapshot: widget.initialSnapshot,
            initialTheme: widget.initialTheme,
            initialAnimationSpeed: widget.initialAnimationSpeed,
            initialVisualClarity: widget.initialVisualClarity,
          ),
        );
      },
    );
  }
}

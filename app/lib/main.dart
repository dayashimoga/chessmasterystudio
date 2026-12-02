import 'package:flutter/material.dart';

import 'src/audio/board_sound_service.dart';
import 'src/board/board_animation_state.dart';
import 'src/board/board_theme.dart';
import 'src/bridge/bridge_models.dart';
import 'src/bridge/studio_bridge.dart';
import 'src/engine/engine_controller.dart';
import 'src/state/game_session_controller.dart';
import 'src/ui/studio_shell.dart';

void main() {
  runApp(const ChessMasteryStudioApp());
}

/// Root widget for Chess Mastery Studio.
class ChessMasteryStudioApp extends StatelessWidget {
  const ChessMasteryStudioApp({
    super.key,
    this.bridge,
    this.controller,
    this.soundService,
    this.engineController,
    this.initialSnapshot,
    this.initialTheme = BoardThemePreset.classic,
    this.initialAnimationSpeed = AnimationSpeedPreset.normal,
    this.initialVisualClarity = false,
  });

  final StudioBridge? bridge;
  final GameSessionController? controller;
  final BoardSoundService? soundService;
  final EngineController? engineController;
  final BoardSnapshotDto? initialSnapshot;
  final BoardThemePreset initialTheme;
  final AnimationSpeedPreset initialAnimationSpeed;
  final bool initialVisualClarity;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chess Mastery Studio',
      debugShowCheckedModeBanner: false,
      home: StudioShell(
        bridge: bridge,
        controller: controller,
        soundService: soundService,
        engineController: engineController,
        initialSnapshot: initialSnapshot,
        initialTheme: initialTheme,
        initialAnimationSpeed: initialAnimationSpeed,
        initialVisualClarity: initialVisualClarity,
      ),
    );
  }
}

import 'package:flutter/services.dart';

import 'board_sound_service.dart';

/// Platform sound sink for native/headless builds using Flutter [SystemSound]
/// (with silent no-op when no platform binary messenger is attached).
class PlatformBoardSoundSink implements BoardSoundSink {
  @override
  Future<void> playCue(SoundThemePreset theme, ChessSoundCue cue) async {
    if (theme == SoundThemePreset.muted) {
      return;
    }
    try {
      await SystemSound.play(
        cue == ChessSoundCue.illegal
            ? SystemSoundType.alert
            : SystemSoundType.click,
      );
    } catch (_) {
      // Headless or unsupported desktop channels safely no-op.
    }
  }
}

BoardSoundSink createDefaultBoardSoundSink() => PlatformBoardSoundSink();

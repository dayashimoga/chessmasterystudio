import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../bridge/bridge_models.dart';
import 'board_sound_sink_stub.dart'
    if (dart.library.js_interop) 'board_sound_sink_web.dart'
    as platform_sink;

/// Built-in board audio presets (`UI_UX_GUIDELINES.md` §5.1).
enum SoundThemePreset {
  woodThud('Wood Thud'),
  softFelt('Soft Felt'),
  crispDigital('Crisp Digital'),
  muted('Muted');

  const SoundThemePreset(this.label);
  final String label;
}

/// Distinct semantic board audio events.
enum ChessSoundCue {
  move,
  capture,
  check,
  castle,
  promotion,
  illegal,
}

/// Acoustic frequency & envelope parameters for deterministic synthesis.
@immutable
class SoundAcousticSpec {
  const SoundAcousticSpec({
    required this.startHz,
    required this.endHz,
    required this.durationSeconds,
    required this.gain,
  });

  final double startHz;
  final double endHz;
  final double durationSeconds;
  final double gain;

  static SoundAcousticSpec forThemeAndCue(
    SoundThemePreset theme,
    ChessSoundCue cue,
  ) {
    if (theme == SoundThemePreset.muted) {
      return const SoundAcousticSpec(
        startHz: 0,
        endHz: 0,
        durationSeconds: 0,
        gain: 0,
      );
    }

    final (double baseHz, double dur, double gain) = switch (theme) {
      SoundThemePreset.woodThud => (210.0, 0.085, 0.18),
      SoundThemePreset.softFelt => (145.0, 0.095, 0.12),
      SoundThemePreset.crispDigital => (520.0, 0.065, 0.09),
      SoundThemePreset.muted => (0.0, 0.0, 0.0),
    };

    return switch (cue) {
      ChessSoundCue.move => SoundAcousticSpec(
          startHz: baseHz,
          endHz: baseHz * 0.58,
          durationSeconds: dur,
          gain: gain,
        ),
      ChessSoundCue.capture => SoundAcousticSpec(
          startHz: baseHz * 1.45,
          endHz: baseHz * 0.45,
          durationSeconds: dur * 1.15,
          gain: gain * 1.2,
        ),
      ChessSoundCue.check => SoundAcousticSpec(
          startHz: baseHz * 1.9,
          endHz: baseHz * 1.25,
          durationSeconds: dur * 1.5,
          gain: gain * 1.25,
        ),
      ChessSoundCue.castle => SoundAcousticSpec(
          startHz: baseHz * 1.18,
          endHz: baseHz * 0.72,
          durationSeconds: dur * 1.35,
          gain: gain * 1.1,
        ),
      ChessSoundCue.promotion => SoundAcousticSpec(
          startHz: baseHz * 1.6,
          endHz: baseHz * 2.2,
          durationSeconds: dur * 1.4,
          gain: gain * 1.15,
        ),
      ChessSoundCue.illegal => SoundAcousticSpec(
          startHz: baseHz * 0.75,
          endHz: baseHz * 0.52,
          durationSeconds: dur * 1.1,
          gain: gain * 0.9,
        ),
    };
  }
}

/// Platform output backend for chess sound cues.
abstract interface class BoardSoundSink {
  Future<void> playCue(SoundThemePreset theme, ChessSoundCue cue);
}

/// Coordinates sound theme selection and derives cues strictly from Rust
/// [`CommittedTransitionDto`] outputs.
class BoardSoundService extends ChangeNotifier {
  BoardSoundService({
    SoundThemePreset initialPreset = SoundThemePreset.woodThud,
    BoardSoundSink? sink,
  })  : _preset = initialPreset,
        _sink = sink ?? platform_sink.createDefaultBoardSoundSink();

  SoundThemePreset _preset;
  final BoardSoundSink _sink;
  ChessSoundCue? _lastCue;

  SoundThemePreset get preset => _preset;
  ChessSoundCue? get lastCue => _lastCue;

  void setPreset(SoundThemePreset preset) {
    if (_preset == preset) return;
    _preset = preset;
    notifyListeners();
  }

  /// Derives the primary cue from authoritative Rust transition deltas/status.
  static ChessSoundCue cueForTransition(CommittedTransitionDto transition) {
    if (transition.snapshot.inCheck) {
      return ChessSoundCue.check;
    }
    var hasCapture = false;
    var hasCastle = false;
    var hasPromotion = false;
    for (final delta in transition.deltas) {
      switch (delta) {
        case PromotedDeltaDto():
          hasPromotion = true;
        case CastlingRookMovedDeltaDto():
          hasCastle = true;
        case CapturedDeltaDto():
        case EnPassantCapturedDeltaDto():
          hasCapture = true;
        case MovedDeltaDto():
        case RestoredDeltaDto():
          break;
      }
    }
    if (hasPromotion) return ChessSoundCue.promotion;
    if (hasCastle) return ChessSoundCue.castle;
    if (hasCapture) return ChessSoundCue.capture;
    return ChessSoundCue.move;
  }

  Future<void> playTransition(CommittedTransitionDto transition) {
    return playCue(cueForTransition(transition));
  }

  Future<void> playIllegalAttempt() {
    return playCue(ChessSoundCue.illegal);
  }

  Future<void> playCue(ChessSoundCue cue) async {
    _lastCue = cue;
    if (_preset == SoundThemePreset.muted) {
      notifyListeners();
      return;
    }
    notifyListeners();
    await _sink.playCue(_preset, cue);
  }

  /// Generates deterministic 16-bit PCM mono waveform samples for a cue/preset.
  static Int16List synthesizePcmSamples(
    SoundThemePreset theme,
    ChessSoundCue cue, {
    int sampleRate = 22050,
  }) {
    final spec = SoundAcousticSpec.forThemeAndCue(theme, cue);
    if (theme == SoundThemePreset.muted || spec.durationSeconds <= 0) {
      return Int16List(0);
    }
    final count = math.max(1, (spec.durationSeconds * sampleRate).round());
    final out = Int16List(count);
    var phase = 0.0;
    for (var i = 0; i < count; i++) {
      final t = i / (count - 1).clamp(1, count);
      final freq = spec.startHz + (spec.endHz - spec.startHz) * t;
      phase += 2.0 * math.pi * freq / sampleRate;
      final env = math.pow(1.0 - t, 1.8) * spec.gain;
      final wave = switch (theme) {
        SoundThemePreset.woodThud =>
          (math.sin(phase) * 0.75 + math.sin(phase * 2.1) * 0.25),
        SoundThemePreset.softFelt => math.sin(phase),
        SoundThemePreset.crispDigital => math.sin(phase) >= 0 ? 0.85 : -0.85,
        SoundThemePreset.muted => 0.0,
      };
      out[i] = (wave * env * 32767).round().clamp(-32768, 32767);
    }
    return out;
  }
}

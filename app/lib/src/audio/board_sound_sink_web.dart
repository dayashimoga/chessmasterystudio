import 'dart:js_interop';

import 'board_sound_service.dart';

@JS('AudioContext')
extension type _JsAudioContext._(JSObject _) implements JSObject {
  external factory _JsAudioContext();
  external _JsOscillatorNode createOscillator();
  external _JsGainNode createGain();
  external JSObject get destination;
  external double get currentTime;
  external String get state;
  external JSPromise<JSAny?> resume();
}

@JS()
extension type _JsAudioParam._(JSObject _) implements JSObject {
  external set value(double v);
  external void setValueAtTime(double value, double startTime);
  external void exponentialRampToValueAtTime(double value, double endTime);
}

@JS()
extension type _JsOscillatorNode._(JSObject _) implements JSObject {
  external set type(String v);
  external _JsAudioParam get frequency;
  external void connect(JSObject destination);
  external void start([double when]);
  external void stop([double when]);
}

@JS()
extension type _JsGainNode._(JSObject _) implements JSObject {
  external _JsAudioParam get gain;
  external void connect(JSObject destination);
}

/// Web Audio API synthesizer (`dart:js_interop` / Wasm-compatible).
class WebBoardSoundSink implements BoardSoundSink {
  _JsAudioContext? _ctx;

  @override
  Future<void> playCue(SoundThemePreset theme, ChessSoundCue cue) async {
    if (theme == SoundThemePreset.muted) {
      return;
    }
    try {
      final _JsAudioContext ctx = _ctx ??= _JsAudioContext();
      if (ctx.state == 'suspended') {
        await ctx.resume().toDart;
      }
      final double now = ctx.currentTime;
      final SoundAcousticSpec spec = SoundAcousticSpec.forThemeAndCue(
        theme,
        cue,
      );

      final _JsOscillatorNode osc = ctx.createOscillator();
      final _JsGainNode gain = ctx.createGain();
      osc.type = switch (theme) {
        SoundThemePreset.woodThud => 'triangle',
        SoundThemePreset.softFelt => 'sine',
        SoundThemePreset.crispDigital => 'square',
        SoundThemePreset.muted => 'sine',
      };

      osc.frequency.setValueAtTime(spec.startHz, now);
      osc.frequency.exponentialRampToValueAtTime(
        spec.endHz.clamp(40.0, 4000.0),
        now + spec.durationSeconds,
      );

      gain.gain.setValueAtTime(spec.gain, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + spec.durationSeconds);

      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(now);
      osc.stop(now + spec.durationSeconds);
    } catch (_) {
      // Autoplay/headless environment restrictions safely ignored.
    }
  }
}

BoardSoundSink createDefaultBoardSoundSink() => WebBoardSoundSink();

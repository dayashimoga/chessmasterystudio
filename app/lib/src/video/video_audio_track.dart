import 'dart:math' as math;
import 'dart:typed_data';

import '../audio/board_sound_service.dart';
import '../bridge/bridge_models.dart';
import 'video_models.dart';

/// Deterministic PCM audio & timed caption track synced to [`VideoRenderPlanDto`]
/// using [`BoardSoundService`] acoustics and exact cumulative frame timings.
class VideoSyncedAudioAndCaptions {
  const VideoSyncedAudioAndCaptions({
    required this.sampleRateHz,
    required this.totalSamples,
    required this.cueOffsetsSamples,
    required this.pcmInt16Samples,
    required this.srtCaptions,
    required this.vttCaptions,
  });

  final int sampleRateHz;
  final int totalSamples;
  final List<({int ply, int startSample, ChessSoundCue cue})> cueOffsetsSamples;
  final Int16List pcmInt16Samples;
  final String srtCaptions;
  final String vttCaptions;

  /// Little-endian 16-bit PCM byte stream (`sowt` sample entry compatible).
  Uint8List toLittleEndianPcmBytes() {
    final ByteData out = ByteData(pcmInt16Samples.length * 2);
    for (int i = 0; i < pcmInt16Samples.length; i++) {
      out.setInt16(i * 2, pcmInt16Samples[i], Endian.little);
    }
    return out.buffer.asUint8List();
  }
}

/// Synthesizes move-synchronized PCM audio cues and SRT/WebVTT subtitle tracks
/// strictly matching `plan.totalFrames / plan.fps`.
abstract final class VideoAudioTrackSynthesizer {
  static const int defaultSampleRateHz = 44100;

  static ChessSoundCue _cueForPly(VideoPlyFrameSpecDto ply) {
    if (ply.checkingKingSquare != null || ply.snapshot.inCheck) {
      return ChessSoundCue.check;
    }
    var hasCapture = false;
    var hasCastle = false;
    var hasPromotion = false;
    for (final PieceDeltaDto d in ply.deltas) {
      switch (d) {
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

  static VideoSyncedAudioAndCaptions build({
    required VideoRenderPlanDto plan,
    SoundThemePreset soundPreset = SoundThemePreset.woodThud,
    int sampleRateHz = defaultSampleRateHz,
  }) {
    final int totalSamples = math.max(
      1,
      ((plan.totalFrames * sampleRateHz) / plan.fps).round(),
    );
    final Int16List pcm = Int16List(totalSamples);
    final List<({int ply, int startSample, ChessSoundCue cue})> cueEvents =
        <({int ply, int startSample, ChessSoundCue cue})>[];

    final StringBuffer srt = StringBuffer();
    final StringBuffer vtt = StringBuffer('WEBVTT\n\n');

    int cumulativeFrames = 0;
    int captionIndex = 1;
    for (final VideoPlyFrameSpecDto f in plan.frames) {
      final int startSample =
          ((cumulativeFrames * sampleRateHz) / plan.fps).round();
      final int startMs = ((cumulativeFrames * 1000) / plan.fps).round();
      final int endFrames = cumulativeFrames + f.frameCount;
      final int endMs = ((endFrames * 1000) / plan.fps).round();

      if (f.ply > 0 && soundPreset != SoundThemePreset.muted) {
        final ChessSoundCue cue = _cueForPly(f);
        final SoundAcousticSpec spec = SoundAcousticSpec.forThemeAndCue(
          soundPreset,
          cue,
        );
        cueEvents.add((ply: f.ply, startSample: startSample, cue: cue));
        _mixEnvelopeIntoPcm(
          pcm: pcm,
          startSample: startSample,
          sampleRateHz: sampleRateHz,
          spec: spec,
        );
      }

      final String captionBody =
          (f.comment != null && f.comment!.trim().isNotEmpty)
              ? '${f.moveNumberLabel} — ${f.comment!.trim()}'
              : f.moveNumberLabel;
      srt
        ..writeln(captionIndex)
        ..writeln('${_fmtSrtTs(startMs)} --> ${_fmtSrtTs(endMs)}')
        ..writeln(captionBody)
        ..writeln();
      vtt
        ..writeln('${_fmtVttTs(startMs)} --> ${_fmtVttTs(endMs)}')
        ..writeln(captionBody)
        ..writeln();
      captionIndex += 1;
      cumulativeFrames = endFrames;
    }

    return VideoSyncedAudioAndCaptions(
      sampleRateHz: sampleRateHz,
      totalSamples: totalSamples,
      cueOffsetsSamples: cueEvents,
      pcmInt16Samples: pcm,
      srtCaptions: srt.toString(),
      vttCaptions: vtt.toString(),
    );
  }

  static void _mixEnvelopeIntoPcm({
    required Int16List pcm,
    required int startSample,
    required int sampleRateHz,
    required SoundAcousticSpec spec,
  }) {
    if (spec.gain <= 0 || spec.durationSeconds <= 0) return;
    final int cueSamples = (spec.durationSeconds * sampleRateHz).round();
    final int limit = math.min(pcm.length, startSample + cueSamples);
    double phase = 0.0;
    for (int i = startSample; i < limit; i++) {
      final double t = (i - startSample) / math.max(1, cueSamples);
      final double hz = spec.startHz + (spec.endHz - spec.startHz) * t;
      phase += (2.0 * math.pi * hz) / sampleRateHz;
      final double env = math.sin(t * math.pi) * (1.0 - t * 0.45);
      final int sample = (math.sin(phase) * env * spec.gain * 32767.0).round();
      final int mixed = (pcm[i] + sample).clamp(-32768, 32767);
      pcm[i] = mixed;
    }
  }

  static String _fmtSrtTs(int totalMs) => _fmtTs(totalMs, ',');
  static String _fmtVttTs(int totalMs) => _fmtTs(totalMs, '.');

  static String _fmtTs(int totalMs, String msSep) {
    final int safeMs = math.max(0, totalMs);
    final int h = safeMs ~/ 3600000;
    final int m = (safeMs % 3600000) ~/ 60000;
    final int s = (safeMs % 60000) ~/ 1000;
    final int ms = safeMs % 1000;
    return '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}$msSep'
        '${ms.toString().padLeft(3, '0')}';
  }
}

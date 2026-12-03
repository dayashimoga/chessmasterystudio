import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../audio/board_sound_service.dart';
import '../board/board_theme.dart';
import 'video_audio_track.dart';
import 'video_file_sink_native.dart'
    if (dart.library.js_interop) 'video_file_sink_stub.dart' as platform_sink;
import 'video_frame_rasterizer.dart';
import 'video_models.dart';
import 'video_mp4_writer.dart';

enum VideoEncoderBackendKind {
  platformHardware('platform_hardware_codec', 'Platform Hardware Codec'),
  externalPipeCli('external_pipe_encoder', 'External CLI Pipe (LGPL)'),
  builtinSoftwareAvcMp4('builtin_software_mp4', 'Built-In Software MP4'),
  unavailable('encoder_unavailable', 'Unavailable');

  const VideoEncoderBackendKind(this.provenanceTag, this.label);

  final String provenanceTag;
  final String label;
}

class VideoEncoderCapabilityReport {
  const VideoEncoderCapabilityReport({
    required this.activeBackend,
    required this.hardwareCodecAvailable,
    required this.externalPipeAvailable,
    required this.builtinSoftwareAvailable,
    this.externalBinaryPath,
    required this.summary,
  });

  final VideoEncoderBackendKind activeBackend;
  final bool hardwareCodecAvailable;
  final bool externalPipeAvailable;
  final bool builtinSoftwareAvailable;
  final String? externalBinaryPath;
  final String summary;
}

class VideoEncodeProgress {
  const VideoEncodeProgress({
    required this.renderedPlies,
    required this.totalPlies,
    required this.encodedFrames,
    required this.totalFrames,
    required this.fraction,
  });

  final int renderedPlies;
  final int totalPlies;
  final int encodedFrames;
  final int totalFrames;
  final double fraction;
}

class VideoEncodeResult {
  const VideoEncodeResult({
    required this.succeeded,
    required this.cancelled,
    required this.backend,
    required this.provenanceTag,
    required this.outputPath,
    this.captionSrtPath,
    this.captionVttPath,
    required this.encodedFrames,
    required this.totalDurationMs,
    required this.fileSizeBytes,
    this.mp4Inspection,
    this.webMp4Bytes,
    this.errorMessage,
  });

  final bool succeeded;
  final bool cancelled;
  final VideoEncoderBackendKind backend;
  final String provenanceTag;
  final String outputPath;
  final String? captionSrtPath;
  final String? captionVttPath;
  final int encodedFrames;
  final int totalDurationMs;
  final int fileSizeBytes;
  final Mp4InspectionReport? mp4Inspection;
  final Uint8List? webMp4Bytes;
  final String? errorMessage;
}

class VideoCancelToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
  }
}

/// Probes available GPL-free video encoding backends (`ADR-0008`).
abstract final class VideoEncoderCapabilityProbe {
  static VideoEncoderCapabilityReport detect({
    String? customExternalEncoderPath,
    bool allowBuiltinSoftwareFallback = true,
  }) {
    final String? customTrimmed = customExternalEncoderPath?.trim();
    final String? cli = (customTrimmed != null &&
            customTrimmed.isNotEmpty &&
            platform_sink.pathExistsSyncOnPlatform(customTrimmed))
        ? customTrimmed
        : platform_sink.findExternalCommandOnPath(<String>['ffmpeg']);
    final bool hasCli = cli != null;

    if (allowBuiltinSoftwareFallback) {
      return VideoEncoderCapabilityReport(
        activeBackend: VideoEncoderBackendKind.builtinSoftwareAvcMp4,
        hardwareCodecAvailable: false,
        externalPipeAvailable: hasCli,
        builtinSoftwareAvailable: true,
        externalBinaryPath: cli,
        summary: hasCli
            ? 'Built-In GPL-free Baseline MP4 active (external CLI also detected on PATH: $cli).'
            : 'Built-In GPL-free Baseline MP4 active (no external codec binary required).',
      );
    }
    if (hasCli) {
      return VideoEncoderCapabilityReport(
        activeBackend: VideoEncoderBackendKind.externalPipeCli,
        hardwareCodecAvailable: false,
        externalPipeAvailable: true,
        builtinSoftwareAvailable: false,
        externalBinaryPath: cli,
        summary:
            'External CLI binary detected ($cli), but out-of-process CLI pipe is disabled without built-in fallback.',
      );
    }
    return const VideoEncoderCapabilityReport(
      activeBackend: VideoEncoderBackendKind.unavailable,
      hardwareCodecAvailable: false,
      externalPipeAvailable: false,
      builtinSoftwareAvailable: false,
      summary:
          'No compatible hardware or external pipe encoder available on this host.',
    );
  }
}

/// Streaming single-frame-memory MP4 exporter with bounded LRU cache,
/// synced PCM audio & SRT/VTT captions, progress reporting, and deterministic
/// temp `.part` cleanup on cancellation or failure (`Subphase 8.2.1`).
class StreamingVideoEncoder {
  StreamingVideoEncoder({
    VideoFrameRasterizer? rasterizer,
    this.maxCachedPlySnapshots = 2,
  }) : _rasterizer = rasterizer ?? VideoFrameRasterizer();

  final VideoFrameRasterizer _rasterizer;
  final int maxCachedPlySnapshots;
  final LinkedHashMap<String, Uint8List> _frameCache =
      LinkedHashMap<String, Uint8List>();

  VideoFrameRasterizer get rasterizer => _rasterizer;
  int get cacheHitCount => _cacheHits;
  int _cacheHits = 0;

  void clearCache() {
    _frameCache.clear();
    _cacheHits = 0;
  }

  Future<VideoEncodeResult> encodePlanToMp4({
    required VideoRenderPlanDto plan,
    required String outputPath,
    required StudioBoardTheme theme,
    VectorPieceStyle pieceStyle = VectorPieceStyle.classicStaunton,
    CoordinateDisplayMode coordinateMode = CoordinateDisplayMode.insideCorners,
    bool flipped = false,
    bool forceCpuRasterizer = false,
    SoundThemePreset soundPreset = SoundThemePreset.woodThud,
    bool writeCompanionCaptions = true,
    bool useFrameCache = true,
    VideoCancelToken? cancelToken,
    VideoEncoderCapabilityReport? capabilityOverride,
    void Function(VideoEncodeProgress progress)? onProgress,
  }) async {
    final String trimmedPath = outputPath.trim();
    if (trimmedPath.isEmpty) {
      return VideoEncodeResult(
        succeeded: false,
        cancelled: false,
        backend: VideoEncoderBackendKind.unavailable,
        provenanceTag: VideoEncoderBackendKind.unavailable.provenanceTag,
        outputPath: outputPath,
        encodedFrames: 0,
        totalDurationMs: 0,
        fileSizeBytes: 0,
        errorMessage: 'Export output path must not be empty.',
      );
    }

    final VideoEncoderCapabilityReport caps = capabilityOverride ??
        VideoEncoderCapabilityProbe.detect();

    // Only stamp the backend that genuinely executes (`builtinSoftwareAvcMp4`).
    // Unattached hardware or disabled external CLI routes never fabricate provenance.
    final VideoEncoderBackendKind actualBackend;
    if (caps.activeBackend == VideoEncoderBackendKind.builtinSoftwareAvcMp4 ||
        (caps.activeBackend != VideoEncoderBackendKind.unavailable &&
            caps.builtinSoftwareAvailable)) {
      actualBackend = VideoEncoderBackendKind.builtinSoftwareAvcMp4;
    } else {
      return VideoEncodeResult(
        succeeded: false,
        cancelled: false,
        backend: VideoEncoderBackendKind.unavailable,
        provenanceTag: VideoEncoderBackendKind.unavailable.provenanceTag,
        outputPath: trimmedPath,
        encodedFrames: 0,
        totalDurationMs: 0,
        fileSizeBytes: 0,
        errorMessage: caps.activeBackend == VideoEncoderBackendKind.unavailable
            ? caps.summary
            : '${caps.activeBackend.label} execution is unavailable without built-in software MP4 fallback.',
      );
    }

    final platform_sink.PlatformVideoFileSink sink =
        platform_sink.createPlatformVideoSink(trimmedPath);
    final bool includeAudio = soundPreset != SoundThemePreset.muted;
    final VideoSyncedAudioAndCaptions audioAndCaptions =
        VideoAudioTrackSynthesizer.build(
      plan: plan,
      soundPreset: soundPreset,
    );

    final IsoBmffMp4StreamingMuxer muxer = IsoBmffMp4StreamingMuxer(
      width: plan.width,
      height: plan.height,
      fps: plan.fps,
      sink: sink,
      audioSampleRateHz: audioAndCaptions.sampleRateHz,
      includeAudioTrack: includeAudio,
    );

    int encodedFrames = 0;
    int renderedPlies = 0;
    final String srtPath = _withExt(trimmedPath, '.srt');
    final String vttPath = _withExt(trimmedPath, '.vtt');

    try {
      for (final VideoPlyFrameSpecDto plySpec in plan.frames) {
        if (cancelToken?.isCancelled ?? false) {
          await sink.abortAndDelete();
          return VideoEncodeResult(
            succeeded: false,
            cancelled: true,
            backend: actualBackend,
            provenanceTag: actualBackend.provenanceTag,
            outputPath: trimmedPath,
            encodedFrames: encodedFrames,
            totalDurationMs: ((encodedFrames * 1000) / plan.fps).round(),
            fileSizeBytes: 0,
          );
        }

        final String cacheKey = _cacheKeyFor(
          plan: plan,
          plySpec: plySpec,
          theme: theme,
          pieceStyle: pieceStyle,
          coordinateMode: coordinateMode,
          flipped: flipped,
        );
        Uint8List? rgba = useFrameCache ? _frameCache[cacheKey] : null;
        if (rgba != null) {
          _cacheHits += 1;
        } else {
          final VideoRasterizedFrame rasterized =
              await _rasterizer.rasterizePlyFrame(
            plan: plan,
            plySpec: plySpec,
            theme: theme,
            pieceStyle: pieceStyle,
            coordinateMode: coordinateMode,
            flipped: flipped,
            forceCpuRasterizer: forceCpuRasterizer,
          );
          rgba = rasterized.rgbaBytes;
          if (useFrameCache && maxCachedPlySnapshots > 0) {
            if (_frameCache.length >= maxCachedPlySnapshots) {
              _frameCache.remove(_frameCache.keys.first);
            }
            _frameCache[cacheKey] = Uint8List.fromList(rgba);
          }
        }

        if (cancelToken?.isCancelled ?? false) {
          await sink.abortAndDelete();
          return VideoEncodeResult(
            succeeded: false,
            cancelled: true,
            backend: actualBackend,
            provenanceTag: actualBackend.provenanceTag,
            outputPath: trimmedPath,
            encodedFrames: encodedFrames,
            totalDurationMs: ((encodedFrames * 1000) / plan.fps).round(),
            fileSizeBytes: 0,
          );
        }

        await muxer.writePlyFrameGroup(
          rgbaBytes: rgba,
          repeatFrameCount: plySpec.frameCount,
        );

        renderedPlies += 1;
        encodedFrames += plySpec.frameCount;
        onProgress?.call(
          VideoEncodeProgress(
            renderedPlies: renderedPlies,
            totalPlies: plan.frames.length,
            encodedFrames: encodedFrames,
            totalFrames: plan.totalFrames,
            fraction: plan.totalFrames > 0
                ? (encodedFrames / plan.totalFrames).clamp(0.0, 1.0)
                : 1.0,
          ),
        );

        // Yield cleanly to UI event loop between plies.
        await Future<void>.delayed(Duration.zero);
      }

      if (cancelToken?.isCancelled ?? false) {
        await sink.abortAndDelete();
        return VideoEncodeResult(
          succeeded: false,
          cancelled: true,
          backend: actualBackend,
          provenanceTag: actualBackend.provenanceTag,
          outputPath: trimmedPath,
          encodedFrames: encodedFrames,
          totalDurationMs: ((encodedFrames * 1000) / plan.fps).round(),
          fileSizeBytes: 0,
        );
      }

      if (includeAudio) {
        await muxer.writeLittleEndianPcmAudio(
          audioAndCaptions.toLittleEndianPcmBytes(),
        );
      }

      final Uint8List? webBytes = await muxer.finalize();
      if (writeCompanionCaptions) {
        await platform_sink.writeCompanionTextFile(
          srtPath,
          audioAndCaptions.srtCaptions,
        );
        await platform_sink.writeCompanionTextFile(
          vttPath,
          audioAndCaptions.vttCaptions,
        );
      }

      final Mp4InspectionReport? inspection;
      final int fileSize;
      if (webBytes != null) {
        fileSize = webBytes.lengthInBytes;
        inspection = Mp4Inspector.inspectBytes(webBytes);
      } else {
        final atomSummary =
            await platform_sink.inspectMp4FileAtomsOnPlatform(trimmedPath);
        fileSize = atomSummary.totalBytes;
        inspection = atomSummary.totalBytes > 0
            ? Mp4Inspector.inspectSplitAtoms(
                hasFtyp: atomSummary.hasFtyp,
                hasMoov: atomSummary.hasMoov,
                hasMdat: atomSummary.hasMdat,
                topLevelBoxTypes: atomSummary.topLevelBoxTypes,
                moovBodyBytes: atomSummary.moovBodyBytes,
                totalBytes: atomSummary.totalBytes,
              )
            : null;
      }

      return VideoEncodeResult(
        succeeded: true,
        cancelled: false,
        backend: actualBackend,
        provenanceTag: actualBackend.provenanceTag,
        outputPath: trimmedPath,
        captionSrtPath: writeCompanionCaptions ? srtPath : null,
        captionVttPath: writeCompanionCaptions ? vttPath : null,
        encodedFrames: encodedFrames,
        totalDurationMs: plan.totalDurationMs,
        fileSizeBytes: fileSize,
        mp4Inspection: inspection,
        webMp4Bytes: webBytes,
      );
    } catch (e) {
      await sink.abortAndDelete();
      return VideoEncodeResult(
        succeeded: false,
        cancelled: false,
        backend: actualBackend,
        provenanceTag: actualBackend.provenanceTag,
        outputPath: trimmedPath,
        encodedFrames: encodedFrames,
        totalDurationMs: ((encodedFrames * 1000) / plan.fps).round(),
        fileSizeBytes: 0,
        errorMessage: e.toString(),
      );
    }
  }

  String _cacheKeyFor({
    required VideoRenderPlanDto plan,
    required VideoPlyFrameSpecDto plySpec,
    required StudioBoardTheme theme,
    required VectorPieceStyle pieceStyle,
    required CoordinateDisplayMode coordinateMode,
    required bool flipped,
  }) {
    final String raw =
        '${plan.width}x${plan.height}|${plan.aspect.wireName}|${theme.preset.name}|'
        '${pieceStyle.name}|${coordinateMode.name}|$flipped|${plySpec.fen}|'
        '${plySpec.fromSquare}-${plySpec.toSquare}|${plySpec.checkingKingSquare}|'
        '${plySpec.comment ?? ""}';
    return base64Url.encode(utf8.encode(raw));
  }

  static String _withExt(String path, String ext) {
    final int sep = math.max(path.lastIndexOf('/'), path.lastIndexOf('\\'));
    final int dot = path.lastIndexOf('.');
    if (dot <= sep + 1) return '$path$ext';
    return '${path.substring(0, dot)}$ext';
  }
}

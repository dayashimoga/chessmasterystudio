/// Subphase 8.1.1 Chess Game-to-Video Timeline & Offscreen Vector Rasterizer
/// DTOs matching `crates/study_core/src/video.rs` and `crates/studio_ffi`.
library;

import 'dart:typed_data';

import '../bridge/bridge_models.dart';

enum VideoAspectPresetDto {
  landscape16x9('landscape16x9', '16:9 Landscape'),
  portrait9x16('portrait9x16', '9:16 Vertical'),
  square1x1('square1x1', '1:1 Square');

  const VideoAspectPresetDto(this.wireName, this.label);

  final String wireName;
  final String label;

  static VideoAspectPresetDto fromWire(String? raw) {
    for (final VideoAspectPresetDto p in values) {
      if (p.wireName == raw) return p;
    }
    return VideoAspectPresetDto.landscape16x9;
  }
}

enum VideoResolutionPresetDto {
  hd720p('hd720p', '720p HD'),
  fullHd1080p('full_hd1080p', '1080p Full HD');

  const VideoResolutionPresetDto(this.wireName, this.label);

  final String wireName;
  final String label;

  static VideoResolutionPresetDto fromWire(String? raw) {
    for (final VideoResolutionPresetDto p in values) {
      if (p.wireName == raw) return p;
    }
    return VideoResolutionPresetDto.hd720p;
  }
}

class VideoRenderRequestDto {
  const VideoRenderRequestDto({
    required this.pgn,
    this.title,
    this.aspect = VideoAspectPresetDto.landscape16x9,
    this.resolution = VideoResolutionPresetDto.hd720p,
    this.fps = 30,
    this.msPerPly = 1000,
    this.introMs = 800,
    this.outroMs = 1600,
    this.includeArrows = true,
    this.includeAnnotations = true,
    this.sourceAttribution,
  });

  final String pgn;
  final String? title;
  final VideoAspectPresetDto aspect;
  final VideoResolutionPresetDto resolution;
  final int fps;
  final int msPerPly;
  final int introMs;
  final int outroMs;
  final bool includeArrows;
  final bool includeAnnotations;
  final String? sourceAttribution;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'pgn': pgn,
        if (title != null) 'title': title,
        'aspect': aspect.wireName,
        'resolution': resolution.wireName,
        'fps': fps,
        'ms_per_ply': msPerPly,
        'intro_ms': introMs,
        'outro_ms': outroMs,
        'include_arrows': includeArrows,
        'include_annotations': includeAnnotations,
        if (sourceAttribution != null) 'source_attribution': sourceAttribution,
      };
}

class VideoPlyFrameSpecDto {
  const VideoPlyFrameSpecDto({
    required this.ply,
    required this.moveNumberLabel,
    required this.san,
    required this.uci,
    required this.sideToMove,
    required this.fen,
    this.fromSquare,
    this.toSquare,
    this.checkingKingSquare,
    this.arrowFrom,
    this.arrowTo,
    this.comment,
    required this.frameCount,
    required this.durationMs,
    required this.snapshot,
    required this.deltas,
  });

  factory VideoPlyFrameSpecDto.fromJson(Map<String, dynamic> json) {
    return VideoPlyFrameSpecDto(
      ply: (json['ply'] as num).toInt(),
      moveNumberLabel: json['move_number_label'] as String,
      san: json['san'] as String,
      uci: json['uci'] as String,
      sideToMove: json['side_to_move'] as String,
      fen: json['fen'] as String,
      fromSquare: json['from_square'] as String?,
      toSquare: json['to_square'] as String?,
      checkingKingSquare: json['checking_king_square'] as String?,
      arrowFrom: json['arrow_from'] as String?,
      arrowTo: json['arrow_to'] as String?,
      comment: json['comment'] as String?,
      frameCount: (json['frame_count'] as num).toInt(),
      durationMs: (json['duration_ms'] as num).toInt(),
      snapshot:
          BoardSnapshotDto.fromJson(json['snapshot'] as Map<String, dynamic>),
      deltas: (json['deltas'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) => PieceDeltaDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final int ply;
  final String moveNumberLabel;
  final String san;
  final String uci;
  final String sideToMove;
  final String fen;
  final String? fromSquare;
  final String? toSquare;
  final String? checkingKingSquare;
  final String? arrowFrom;
  final String? arrowTo;
  final String? comment;
  final int frameCount;
  final int durationMs;
  final BoardSnapshotDto snapshot;
  final List<PieceDeltaDto> deltas;
}

class VideoRenderPlanDto {
  const VideoRenderPlanDto({
    required this.title,
    required this.white,
    required this.black,
    required this.event,
    required this.date,
    required this.result,
    required this.aspect,
    required this.resolution,
    required this.width,
    required this.height,
    required this.fps,
    required this.totalPlies,
    required this.totalFrames,
    required this.totalDurationMs,
    required this.sourceAttribution,
    required this.frames,
  });

  factory VideoRenderPlanDto.fromJson(Map<String, dynamic> json) {
    return VideoRenderPlanDto(
      title: json['title'] as String,
      white: json['white'] as String,
      black: json['black'] as String,
      event: json['event'] as String,
      date: json['date'] as String,
      result: json['result'] as String,
      aspect: VideoAspectPresetDto.fromWire(json['aspect'] as String?),
      resolution:
          VideoResolutionPresetDto.fromWire(json['resolution'] as String?),
      width: (json['width'] as num).toInt(),
      height: (json['height'] as num).toInt(),
      fps: (json['fps'] as num).toInt(),
      totalPlies: (json['total_plies'] as num).toInt(),
      totalFrames: (json['total_frames'] as num).toInt(),
      totalDurationMs: (json['total_duration_ms'] as num).toInt(),
      sourceAttribution: json['source_attribution'] as String,
      frames: (json['frames'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                VideoPlyFrameSpecDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final String title;
  final String white;
  final String black;
  final String event;
  final String date;
  final String result;
  final VideoAspectPresetDto aspect;
  final VideoResolutionPresetDto resolution;
  final int width;
  final int height;
  final int fps;
  final int totalPlies;
  final int totalFrames;
  final int totalDurationMs;
  final String sourceAttribution;
  final List<VideoPlyFrameSpecDto> frames;
}

/// Bounded single-frame RGBA view yielded by `VideoFrameRasterizer`.
/// Notice `rgbaBytes` points directly to the single preallocated reusable
/// buffer (`O(width * height)` peak RAM, never holding multiple frames).
class VideoRasterizedFrame {
  const VideoRasterizedFrame({
    required this.ply,
    required this.width,
    required this.height,
    required this.frameCount,
    required this.moveNumberLabel,
    required this.nonTransparentPixelSampleCount,
    required this.rgbaBytes,
  });

  final int ply;
  final int width;
  final int height;
  final int frameCount;
  final String moveNumberLabel;
  final int nonTransparentPixelSampleCount;
  final Uint8List rgbaBytes;
}

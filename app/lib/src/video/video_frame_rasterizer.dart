import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../board/board_arrows.dart';
import '../board/board_coordinates.dart';
import '../board/board_theme.dart';
import '../board/chess_board_widget.dart';
import '../board/vector_piece_painter.dart';
import '../bridge/bridge_models.dart';
import 'video_cpu_rasterizer.dart';
import 'video_models.dart';

/// Deterministic offscreen bounded-memory vector rasterizer (`ADR-0008`).
///
/// Renders each ply of a `chess_core`-verified [`VideoRenderPlanDto`] directly
/// using the application's exact [`BoardSquaresPainter`], [`VectorPiecePainter`],
/// and [`BoardArrowOverlayPainter`] into ONE reusable single-frame RGBA buffer
/// (`O(width * height)` peak heap regardless of game length).
class VideoFrameRasterizer {
  Uint8List? _reusableRgba;
  int _peakAllocatedBufferBytes = 0;
  int _totalBufferAllocations = 0;

  /// Largest single-frame RGBA byte buffer allocated so far (`width * height * 4`).
  int get peakAllocatedBufferBytes => _peakAllocatedBufferBytes;

  /// Number of heap buffer allocations performed (1 per unique dimension change).
  int get totalBufferAllocations => _totalBufferAllocations;

  Uint8List _acquireBuffer(int width, int height) {
    final int requiredBytes = width * height * 4;
    final Uint8List? existing = _reusableRgba;
    if (existing != null && existing.lengthInBytes == requiredBytes) {
      return existing;
    }
    final Uint8List fresh = Uint8List(requiredBytes);
    _reusableRgba = fresh;
    _totalBufferAllocations += 1;
    if (requiredBytes > _peakAllocatedBufferBytes) {
      _peakAllocatedBufferBytes = requiredBytes;
    }
    return fresh;
  }

  /// Rasterizes `plySpec` offscreen and writes RGBA pixels into the single
  /// reusable frame buffer, immediately disposing GPU/Skia `Picture` and `Image`.
  ///
  /// Uses [`VideoCpuRasterizer`] directly on Flutter Web (`kIsWeb`) or when
  /// [forceCpuRasterizer] is true, and automatically falls back to CPU rasterization
  /// if GPU readback returns uniform/blank pixels.
  Future<VideoRasterizedFrame> rasterizePlyFrame({
    required VideoRenderPlanDto plan,
    required VideoPlyFrameSpecDto plySpec,
    required StudioBoardTheme theme,
    VectorPieceStyle pieceStyle = VectorPieceStyle.classicStaunton,
    CoordinateDisplayMode coordinateMode = CoordinateDisplayMode.insideCorners,
    bool flipped = false,
    List<BoardArrowSpec> extraArrows = const <BoardArrowSpec>[],
    bool forceCpuRasterizer = false,
  }) async {
    final int width = plan.width;
    final int height = plan.height;
    final Uint8List targetBuffer = _acquireBuffer(width, height);

    if (kIsWeb || forceCpuRasterizer) {
      VideoCpuRasterizer.rasterize(
        rgba: targetBuffer,
        plan: plan,
        plySpec: plySpec,
        theme: theme,
        pieceStyle: pieceStyle,
        coordinateMode: coordinateMode,
        flipped: flipped,
        extraArrows: extraArrows,
      );
    } else {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      );

      _paintComposition(
        canvas: canvas,
        size: Size(width.toDouble(), height.toDouble()),
        plan: plan,
        plySpec: plySpec,
        theme: theme,
        pieceStyle: pieceStyle,
        coordinateMode: coordinateMode,
        flipped: flipped,
        extraArrows: extraArrows,
      );

      ui.Picture? picture;
      ui.Image? image;
      bool gpuOk = false;
      try {
        picture = recorder.endRecording();
        image = await picture.toImage(width, height);
        final ByteData? byteData = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (byteData != null) {
          final Uint8List rawView = byteData.buffer.asUint8List(
            byteData.offsetInBytes,
            math.min(byteData.lengthInBytes, targetBuffer.lengthInBytes),
          );
          targetBuffer.setAll(0, rawView);
          gpuOk = _hasVisibleBoardContrast(targetBuffer, width, height);
        }
      } catch (_) {
        gpuOk = false;
      } finally {
        image?.dispose();
        picture?.dispose();
      }
      if (!gpuOk) {
        VideoCpuRasterizer.rasterize(
          rgba: targetBuffer,
          plan: plan,
          plySpec: plySpec,
          theme: theme,
          pieceStyle: pieceStyle,
          coordinateMode: coordinateMode,
          flipped: flipped,
          extraArrows: extraArrows,
        );
      }
    }

    int nonTransparentSample = 0;
    final int stride = math.max(4, (targetBuffer.lengthInBytes ~/ 512) & ~3);
    for (int i = 3; i < targetBuffer.lengthInBytes; i += stride) {
      if (targetBuffer[i] != 0) {
        nonTransparentSample += 1;
      }
    }

    return VideoRasterizedFrame(
      ply: plySpec.ply,
      width: width,
      height: height,
      frameCount: plySpec.frameCount,
      moveNumberLabel: plySpec.moveNumberLabel,
      nonTransparentPixelSampleCount: nonTransparentSample,
      rgbaBytes: targetBuffer,
    );
  }

  /// Streams every ply frame sequentially while keeping peak buffer memory
  /// strictly constant (`O(width * height)`).
  Future<int> streamPlanFrames({
    required VideoRenderPlanDto plan,
    required StudioBoardTheme theme,
    required Future<void> Function(VideoRasterizedFrame frame) onPlyFrame,
    VectorPieceStyle pieceStyle = VectorPieceStyle.classicStaunton,
    CoordinateDisplayMode coordinateMode = CoordinateDisplayMode.insideCorners,
    bool flipped = false,
    bool forceCpuRasterizer = false,
    bool Function()? isCancelled,
  }) async {
    int processedPlies = 0;
    for (final VideoPlyFrameSpecDto plySpec in plan.frames) {
      if (isCancelled != null && isCancelled()) {
        break;
      }
      final VideoRasterizedFrame frame = await rasterizePlyFrame(
        plan: plan,
        plySpec: plySpec,
        theme: theme,
        pieceStyle: pieceStyle,
        coordinateMode: coordinateMode,
        flipped: flipped,
        forceCpuRasterizer: forceCpuRasterizer,
      );
      await onPlyFrame(frame);
      processedPlies += 1;
    }
    return processedPlies;
  }

  static bool _hasVisibleBoardContrast(Uint8List rgba, int w, int h) {
    if (rgba.lengthInBytes < 16 || w < 16 || h < 16) return false;
    final int refR = rgba[0];
    final int refG = rgba[1];
    final int refB = rgba[2];
    int distinct = 0;
    for (int gy = 1; gy <= 7; gy++) {
      final int y = (h * gy) ~/ 8;
      for (int gx = 1; gx <= 7; gx++) {
        final int x = (w * gx) ~/ 8;
        final int p = (y * w + x) * 4;
        if ((rgba[p] - refR).abs() +
                (rgba[p + 1] - refG).abs() +
                (rgba[p + 2] - refB).abs() >
            12) {
          distinct += 1;
          if (distinct >= 4) return true;
        }
      }
    }
    return false;
  }

  void _paintComposition({
    required Canvas canvas,
    required Size size,
    required VideoRenderPlanDto plan,
    required VideoPlyFrameSpecDto plySpec,
    required StudioBoardTheme theme,
    required VectorPieceStyle pieceStyle,
    required CoordinateDisplayMode coordinateMode,
    required bool flipped,
    required List<BoardArrowSpec> extraArrows,
  }) {
    // 1. Theme-consistent background gradient
    final Paint bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          theme.workspaceBackground,
          Color.lerp(theme.workspaceBackground, theme.panelSurface, 0.45) ??
              theme.panelSurface,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final Rect boardRect;
    final Rect infoRect;
    if (plan.aspect == VideoAspectPresetDto.landscape16x9) {
      final double pad = size.height * 0.06;
      final double boardSide =
          math.min(size.height - pad * 2, size.width * 0.56);
      boardRect = Rect.fromLTWH(
        pad,
        (size.height - boardSide) / 2,
        boardSide,
        boardSide,
      );
      infoRect = Rect.fromLTWH(
        boardRect.right + pad,
        pad,
        size.width - boardRect.right - pad * 2,
        size.height - pad * 2,
      );
    } else if (plan.aspect == VideoAspectPresetDto.portrait9x16) {
      final double pad = size.width * 0.05;
      final double boardSide = size.width - pad * 2;
      final double headerH = size.height * 0.14;
      boardRect = Rect.fromLTWH(pad, headerH, boardSide, boardSide);
      infoRect = Rect.fromLTWH(
        pad,
        pad * 0.6,
        boardSide,
        size.height - pad * 1.2,
      );
    } else {
      final double pad = size.width * 0.04;
      final double boardSide = size.height * 0.70;
      boardRect = Rect.fromLTWH(
        (size.width - boardSide) / 2,
        size.height * 0.11,
        boardSide,
        boardSide,
      );
      infoRect = Rect.fromLTWH(
        pad,
        pad * 0.5,
        size.width - pad * 2,
        size.height - pad,
      );
    }

    // 2. Crisp board frame shadow & border
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        boardRect.inflate(boardRect.width * 0.012),
        const Radius.circular(10),
      ),
      Paint()..color = theme.boardFrame.withValues(alpha: 0.9),
    );

    // 3. Authoritative board squares, wood/marble grain, highlights & check ring
    canvas.save();
    canvas.translate(boardRect.left, boardRect.top);
    final Size boardSize = Size.square(boardRect.width);
    BoardSquaresPainter(
      theme: theme,
      flipped: flipped,
      selectedSquare: null,
      lastMoveFrom: plySpec.fromSquare,
      lastMoveTo: plySpec.toSquare,
      checkingKingSquare: plySpec.checkingKingSquare,
      dragHoverSquare: null,
      keyboardCursorSquare: null,
      legalTargets: const <String, LegalMoveDto>{},
    ).paint(canvas, boardSize);

    // 4. Coordinates inside corners
    if (coordinateMode != CoordinateDisplayMode.hidden) {
      _paintCoordinates(canvas, boardSize, theme, flipped);
    }

    // 5. All placed vector pieces via VectorPiecePainter
    final double sqSize = boardSize.width / 8.0;
    for (final PlacedPieceDto piece in plySpec.snapshot.pieces) {
      final GridCoord coord = algebraicToGrid(piece.square, flipped: flipped);
      canvas.save();
      canvas.translate(coord.col * sqSize, coord.row * sqSize);
      VectorPiecePainter(
        kind: piece.kind,
        color: piece.color,
        theme: theme,
        style: pieceStyle,
      ).paint(canvas, Size.square(sqSize));
      canvas.restore();
    }

    // 6. Directional move arrow + extra arrows
    final List<BoardArrowSpec> arrows = <BoardArrowSpec>[
      if (plySpec.arrowFrom != null && plySpec.arrowTo != null)
        BoardArrowSpec(
          from: plySpec.arrowFrom!,
          to: plySpec.arrowTo!,
          layer: BoardArrowLayer.instructional,
          label: plySpec.san,
        ),
      ...extraArrows,
    ];
    if (arrows.isNotEmpty) {
      BoardArrowOverlayPainter(arrows: arrows, flipped: flipped).paint(
        canvas,
        boardSize,
      );
    }
    canvas.restore();

    // 7. Player / Event / Move Notation / Commentary / Attribution overlays
    _paintOverlayText(
      canvas: canvas,
      size: size,
      boardRect: boardRect,
      infoRect: infoRect,
      plan: plan,
      plySpec: plySpec,
      theme: theme,
    );
  }

  void _paintCoordinates(
    Canvas canvas,
    Size boardSize,
    StudioBoardTheme theme,
    bool flipped,
  ) {
    final double sqSize = boardSize.width / 8.0;
    final double fontSize = (sqSize * 0.19).clamp(9.0, 18.0);
    for (int i = 0; i < 8; i++) {
      final String fileLabel = kFilesWhiteBottom[flipped ? 7 - i : i];
      final String rankLabel = kRanksWhiteBottom[flipped ? 7 - i : i];
      final Color fileTextColor =
          isLightSquareGrid(i, 7) ? theme.coordOnLight : theme.coordOnDark;
      final Color rankTextColor =
          isLightSquareGrid(0, i) ? theme.coordOnLight : theme.coordOnDark;

      _drawSimpleText(
        canvas,
        text: fileLabel,
        offset: Offset((i + 1) * sqSize - fontSize * 0.9, boardSize.height - fontSize * 1.15),
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: fileTextColor,
        ),
      );
      _drawSimpleText(
        canvas,
        text: rankLabel,
        offset: Offset(sqSize * 0.08, i * sqSize + sqSize * 0.06),
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: rankTextColor,
        ),
      );
    }
  }

  void _paintOverlayText({
    required Canvas canvas,
    required Size size,
    required Rect boardRect,
    required Rect infoRect,
    required VideoRenderPlanDto plan,
    required VideoPlyFrameSpecDto plySpec,
    required StudioBoardTheme theme,
  }) {
    final Color primaryText = theme.panelText;
    final Color mutedText = theme.panelText.withValues(alpha: 0.72);
    final double scale = (math.min(size.width, size.height) / 720.0).clamp(0.85, 1.8);

    if (plan.aspect == VideoAspectPresetDto.landscape16x9) {
      double y = infoRect.top;
      y += _drawParagraph(
        canvas,
        text: plan.title,
        offset: Offset(infoRect.left, y),
        maxWidth: infoRect.width,
        maxLines: 2,
        style: TextStyle(
          fontSize: 22 * scale,
          fontWeight: FontWeight.w800,
          color: primaryText,
        ),
      );
      y += 6 * scale;
      y += _drawParagraph(
        canvas,
        text: '${plan.white} vs ${plan.black} · ${plan.result}',
        offset: Offset(infoRect.left, y),
        maxWidth: infoRect.width,
        maxLines: 2,
        style: TextStyle(
          fontSize: 15 * scale,
          fontWeight: FontWeight.w600,
          color: mutedText,
        ),
      );
      y += 4 * scale;
      y += _drawParagraph(
        canvas,
        text: plan.date.isEmpty ? plan.event : '${plan.event} (${plan.date})',
        offset: Offset(infoRect.left, y),
        maxWidth: infoRect.width,
        maxLines: 1,
        style: TextStyle(fontSize: 13 * scale, color: mutedText),
      );
      y += 18 * scale;

      // Highlighted current ply pill
      final RRect plyPill = RRect.fromRectAndRadius(
        Rect.fromLTWH(infoRect.left, y, infoRect.width, 46 * scale),
        Radius.circular(10 * scale),
      );
      canvas.drawRRect(
        plyPill,
        Paint()..color = theme.selectedSquareTint.withValues(alpha: 0.45),
      );
      _drawParagraph(
        canvas,
        text: 'Ply ${plySpec.ply}/${plan.totalPlies} · ${plySpec.moveNumberLabel}',
        offset: Offset(infoRect.left + 12 * scale, y + 11 * scale),
        maxWidth: infoRect.width - 24 * scale,
        maxLines: 1,
        style: TextStyle(
          fontSize: 19 * scale,
          fontWeight: FontWeight.w800,
          color: primaryText,
        ),
      );
      y += 58 * scale;

      if (plySpec.comment != null && plySpec.comment!.trim().isNotEmpty) {
        _drawParagraph(
          canvas,
          text: plySpec.comment!.trim(),
          offset: Offset(infoRect.left, y),
          maxWidth: infoRect.width,
          maxLines: 5,
          style: TextStyle(fontSize: 14 * scale, color: primaryText),
        );
      }

      _drawParagraph(
        canvas,
        text: plan.sourceAttribution,
        offset: Offset(infoRect.left, infoRect.bottom - 20 * scale),
        maxWidth: infoRect.width,
        maxLines: 1,
        style: TextStyle(fontSize: 11 * scale, color: mutedText),
      );
    } else {
      // Portrait 9:16 & Square 1:1 top header + bottom footer framing board
      _drawParagraph(
        canvas,
        text: '${plan.title} · ${plan.result}',
        offset: Offset(infoRect.left, infoRect.top),
        maxWidth: infoRect.width,
        maxLines: 1,
        style: TextStyle(
          fontSize: 18 * scale,
          fontWeight: FontWeight.w800,
          color: primaryText,
        ),
      );
      _drawParagraph(
        canvas,
        text: '${plan.white} vs ${plan.black}',
        offset: Offset(infoRect.left, infoRect.top + 24 * scale),
        maxWidth: infoRect.width,
        maxLines: 1,
        style: TextStyle(fontSize: 13 * scale, color: mutedText),
      );

      final double footerTop = boardRect.bottom + 12 * scale;
      final double moveH = _drawParagraph(
        canvas,
        text: 'Ply ${plySpec.ply}/${plan.totalPlies} · ${plySpec.moveNumberLabel}',
        offset: Offset(infoRect.left, footerTop),
        maxWidth: infoRect.width,
        maxLines: 1,
        style: TextStyle(
          fontSize: 18 * scale,
          fontWeight: FontWeight.w800,
          color: primaryText,
        ),
      );
      if (plySpec.comment != null && plySpec.comment!.trim().isNotEmpty) {
        _drawParagraph(
          canvas,
          text: plySpec.comment!.trim(),
          offset: Offset(infoRect.left, footerTop + moveH + 4 * scale),
          maxWidth: infoRect.width,
          maxLines: plan.aspect == VideoAspectPresetDto.square1x1 ? 2 : 3,
          style: TextStyle(
            fontSize: (plan.aspect == VideoAspectPresetDto.square1x1 ? 12 : 13) *
                scale,
            color: primaryText,
          ),
        );
      }
      _drawParagraph(
        canvas,
        text: plan.sourceAttribution,
        offset: Offset(infoRect.left, size.height - 22 * scale),
        maxWidth: infoRect.width,
        maxLines: 1,
        style: TextStyle(fontSize: 10.5 * scale, color: mutedText),
      );
    }
  }

  void _drawSimpleText(
    Canvas canvas, {
    required String text,
    required Offset offset,
    required TextStyle style,
  }) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  double _drawParagraph(
    Canvas canvas, {
    required String text,
    required Offset offset,
    required double maxWidth,
    required int maxLines,
    required TextStyle style,
  }) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: maxLines,
      ellipsis: '...',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(1.0, maxWidth));
    tp.paint(canvas, offset);
    return tp.height;
  }
}

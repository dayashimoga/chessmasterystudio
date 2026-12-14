import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../board/board_arrows.dart';
import '../board/board_coordinates.dart';
import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import 'video_models.dart';

/// Pure-Dart zero-GPU bounded-memory RGBA rasterizer (`ADR-0008`).
///
/// Renders crisp chessboards, anti-aliased Staunton-inspired pieces, arrows,
/// highlights, coordinates, and crisp bitmap move commentary directly into the
/// single reusable `targetBuffer` (`O(W*H*4)`), bypassing WebGL/CanvasKit
/// `Image.toByteData(rawRgba)` readback bugs across browsers and GPUs.
abstract final class VideoCpuRasterizer {
  /// Renders `plySpec` directly into `rgba` (`width * height * 4`).
  static void rasterize({
    required Uint8List rgba,
    required VideoRenderPlanDto plan,
    required VideoPlyFrameSpecDto plySpec,
    required StudioBoardTheme theme,
    VectorPieceStyle pieceStyle = VectorPieceStyle.classicStaunton,
    CoordinateDisplayMode coordinateMode = CoordinateDisplayMode.insideCorners,
    bool flipped = false,
    List<BoardArrowSpec> extraArrows = const <BoardArrowSpec>[],
  }) {
    final int w = plan.width;
    final int h = plan.height;

    // 1. Background gradient
    final Color c0 = theme.workspaceBackground;
    final Color c1 =
        Color.lerp(theme.workspaceBackground, theme.panelSurface, 0.55) ??
            theme.panelSurface;
    _fillVerticalGradient(rgba, w, h, c0, c1);

    // 2. Layout matching VideoFrameRasterizer geometry
    final Rect boardRect;
    final Rect infoRect;
    if (plan.aspect == VideoAspectPresetDto.landscape16x9) {
      final double pad = h * 0.06;
      final double boardSide = math.min(h - pad * 2, w * 0.56);
      boardRect = Rect.fromLTWH(
        pad,
        (h - boardSide) / 2,
        boardSide,
        boardSide,
      );
      infoRect = Rect.fromLTWH(
        boardRect.right + pad,
        pad,
        w - boardRect.right - pad * 2,
        h - pad * 2,
      );
    } else if (plan.aspect == VideoAspectPresetDto.portrait9x16) {
      final double pad = w * 0.05;
      final double boardSide = w - pad * 2;
      final double headerH = h * 0.14;
      boardRect = Rect.fromLTWH(pad, headerH, boardSide, boardSide);
      infoRect = Rect.fromLTWH(pad, pad * 0.6, boardSide, h - pad * 1.2);
    } else {
      final double pad = w * 0.04;
      final double boardSide = h * 0.70;
      boardRect = Rect.fromLTWH((w - boardSide) / 2, h * 0.11, boardSide, boardSide);
      infoRect = Rect.fromLTWH(pad, pad * 0.5, w - pad * 2, h - pad);
    }

    // 3. Board frame border
    final int framePad = math.max(3, (boardRect.width * 0.012).round());
    _fillRect(
      rgba,
      w,
      h,
      boardRect.left.round() - framePad,
      boardRect.top.round() - framePad,
      boardRect.width.round() + framePad * 2,
      boardRect.height.round() + framePad * 2,
      theme.boardFrame,
    );

    // 4. 64 squares + last-move + check highlights
    final double sqSize = boardRect.width / 8.0;
    for (int row = 0; row < 8; row++) {
      final int y0 = (boardRect.top + row * sqSize).round();
      final int y1 = (boardRect.top + (row + 1) * sqSize).round();
      for (int col = 0; col < 8; col++) {
        final int x0 = (boardRect.left + col * sqSize).round();
        final int x1 = (boardRect.left + (col + 1) * sqSize).round();
        final String sqName = gridToAlgebraic(col, row, flipped: flipped);
        Color sqColor = isLightSquareGrid(col, row)
            ? theme.lightSquare
            : theme.darkSquare;
        if (sqName == plySpec.fromSquare || sqName == plySpec.toSquare) {
          sqColor = _alphaComposite(sqColor, theme.lastMoveTint.withValues(alpha: 0.52));
        }
        if (sqName == plySpec.checkingKingSquare) {
          sqColor = _alphaComposite(sqColor, theme.checkRing.withValues(alpha: 0.65));
        }
        _fillRect(rgba, w, h, x0, y0, x1 - x0, y1 - y0, sqColor);
      }
    }

    // 5. Coordinates inside corners
    if (coordinateMode != CoordinateDisplayMode.hidden) {
      final int coordScale = math.max(1, (sqSize / 42.0).round());
      for (int i = 0; i < 8; i++) {
        final String fLabel = kFilesWhiteBottom[flipped ? 7 - i : i];
        final String rLabel = kRanksWhiteBottom[flipped ? 7 - i : i];
        final Color fColor =
            isLightSquareGrid(i, 7) ? theme.coordOnLight : theme.coordOnDark;
        final Color rColor =
            isLightSquareGrid(0, i) ? theme.coordOnLight : theme.coordOnDark;
        _drawText(
          rgba,
          w,
          h,
          fLabel,
          (boardRect.left + (i + 1) * sqSize - 8 * coordScale).round(),
          (boardRect.bottom - 9 * coordScale).round(),
          coordScale,
          fColor,
        );
        _drawText(
          rgba,
          w,
          h,
          rLabel,
          (boardRect.left + 3 * coordScale).round(),
          (boardRect.top + i * sqSize + 3 * coordScale).round(),
          coordScale,
          rColor,
        );
      }
    }

    // 6. All placed chess pieces (anti-aliased silhouettes + crisp borders)
    for (final PlacedPieceDto piece in plySpec.snapshot.pieces) {
      final GridCoord coord = algebraicToGrid(piece.square, flipped: flipped);
      final double cx = boardRect.left + (coord.col + 0.5) * sqSize;
      final double cy = boardRect.top + (coord.row + 0.5) * sqSize;
      _drawPiece(
        rgba: rgba,
        w: w,
        h: h,
        cx: cx,
        cy: cy,
        sqSize: sqSize,
        kind: piece.kind,
        isWhite: piece.color == ChessColorDto.white,
        theme: theme,
        pieceStyle: pieceStyle,
      );
    }

    // 7. Directional move arrow + extra arrows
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
    for (final BoardArrowSpec arrow in arrows) {
      final GridCoord aFrom = algebraicToGrid(arrow.from, flipped: flipped);
      final GridCoord aTo = algebraicToGrid(arrow.to, flipped: flipped);
      final double x1 = boardRect.left + (aFrom.col + 0.5) * sqSize;
      final double y1 = boardRect.top + (aFrom.row + 0.5) * sqSize;
      final double x2 = boardRect.left + (aTo.col + 0.5) * sqSize;
      final double y2 = boardRect.top + (aTo.row + 0.5) * sqSize;
      _drawArrow(
        rgba,
        w,
        h,
        x1,
        y1,
        x2,
        y2,
        sqSize * 0.14,
        theme.previewBorder.withValues(alpha: 0.82),
      );
    }

    // 8. Title / Players / Move Badge / Move Annotations / Attribution
    _paintInfoOverlays(
      rgba: rgba,
      w: w,
      h: h,
      boardRect: boardRect,
      infoRect: infoRect,
      plan: plan,
      plySpec: plySpec,
      theme: theme,
    );
  }

  static void _paintInfoOverlays({
    required Uint8List rgba,
    required int w,
    required int h,
    required Rect boardRect,
    required Rect infoRect,
    required VideoRenderPlanDto plan,
    required VideoPlyFrameSpecDto plySpec,
    required StudioBoardTheme theme,
  }) {
    final Color primary = theme.panelText;
    final Color muted = theme.panelText.withValues(alpha: 0.78);
    final double scaleF = (math.min(w, h) / 720.0).clamp(0.85, 1.8);
    final int titleScale = math.max(2, (3 * scaleF).round());
    final int bodyScale = math.max(2, (2 * scaleF).round());
    final int smallScale = math.max(1, (1.7 * scaleF).round());

    if (plan.aspect == VideoAspectPresetDto.landscape16x9) {
      final int left = infoRect.left.round();
      final int maxW = math.max(60, infoRect.width.round());
      int y = infoRect.top.round();

      y += _drawWrappedText(
        rgba, w, h, plan.title, left, y, maxW, titleScale, primary, maxLines: 2,
      );
      y += (8 * scaleF).round();
      y += _drawWrappedText(
        rgba,
        w,
        h,
        plan.result.trim().isNotEmpty
            ? '${plan.white} vs ${plan.black} · ${plan.result}'
            : '${plan.white} vs ${plan.black}',
        left,
        y,
        maxW,
        bodyScale,
        muted,
        maxLines: 2,
      );
      y += (6 * scaleF).round();
      y += _drawWrappedText(
        rgba,
        w,
        h,
        plan.date.isEmpty ? plan.event : '${plan.event} (${plan.date})',
        left,
        y,
        maxW,
        smallScale,
        muted,
        maxLines: 1,
      );
      y += (16 * scaleF).round();

      // Highlighted move pill
      final int pillH = math.max(28, (44 * scaleF).round());
      _fillRect(
        rgba,
        w,
        h,
        left,
        y,
        maxW,
        pillH,
        _alphaComposite(theme.panelSurface, theme.selectedSquareTint.withValues(alpha: 0.52)),
      );
      _drawText(
        rgba,
        w,
        h,
        'Ply ${plySpec.ply}/${plan.totalPlies} · ${plySpec.moveNumberLabel}',
        left + (10 * scaleF).round(),
        y + (pillH - 7 * bodyScale) ~/ 2,
        bodyScale,
        primary,
        maxWidth: maxW - (20 * scaleF).round(),
      );
      y += pillH + (14 * scaleF).round();

      final String commentText = (plySpec.comment != null &&
              plySpec.comment!.trim().isNotEmpty)
          ? plySpec.comment!.trim()
          : (plySpec.ply == 0
                ? 'Starting position — press Play or Step Forward to follow.'
                : 'Move ${plySpec.moveNumberLabel} (${plySpec.fromSquare ?? ""}->${plySpec.toSquare ?? ""})');
      _drawWrappedText(
        rgba, w, h, commentText, left, y, maxW, bodyScale, primary, maxLines: 7,
      );

      _drawWrappedText(
        rgba,
        w,
        h,
        plan.sourceAttribution,
        left,
        infoRect.bottom.round() - 10 * smallScale,
        maxW,
        smallScale,
        muted,
        maxLines: 1,
      );
    } else {
      final int left = infoRect.left.round();
      final int maxW = math.max(60, infoRect.width.round());
      _drawWrappedText(
        rgba,
        w,
        h,
        '${plan.title} · ${plan.result}',
        left,
        infoRect.top.round(),
        maxW,
        bodyScale,
        primary,
        maxLines: 1,
      );
      _drawWrappedText(
        rgba,
        w,
        h,
        '${plan.white} vs ${plan.black}',
        left,
        infoRect.top.round() + 9 * bodyScale,
        maxW,
        smallScale,
        muted,
        maxLines: 1,
      );

      int footerY = boardRect.bottom.round() + (12 * scaleF).round();
      footerY += _drawWrappedText(
        rgba,
        w,
        h,
        'Ply ${plySpec.ply}/${plan.totalPlies} · ${plySpec.moveNumberLabel}',
        left,
        footerY,
        maxW,
        bodyScale,
        primary,
        maxLines: 1,
      );
      footerY += (6 * scaleF).round();
      if (plySpec.comment != null && plySpec.comment!.trim().isNotEmpty) {
        _drawWrappedText(
          rgba,
          w,
          h,
          plySpec.comment!.trim(),
          left,
          footerY,
          maxW,
          smallScale,
          primary,
          maxLines: plan.aspect == VideoAspectPresetDto.square1x1 ? 2 : 4,
        );
      }
      _drawWrappedText(
        rgba,
        w,
        h,
        plan.sourceAttribution,
        left,
        h - 12 * smallScale,
        maxW,
        smallScale,
        muted,
        maxLines: 1,
      );
    }
  }

  // ---- Pixel Compositing Primitives ----

  static Color _alphaComposite(Color dst, Color src) {
    final double sa = src.a;
    final double da = 1.0 - sa;
    final int r = ((src.r * 255.0) * sa + (dst.r * 255.0) * da).round().clamp(0, 255);
    final int g = ((src.g * 255.0) * sa + (dst.g * 255.0) * da).round().clamp(0, 255);
    final int b = ((src.b * 255.0) * sa + (dst.b * 255.0) * da).round().clamp(0, 255);
    return Color.fromARGB(255, r, g, b);
  }

  static void _blendPixel(Uint8List rgba, int w, int h, int x, int y, Color c, double cov) {
    if (x < 0 || y < 0 || x >= w || y >= h || cov <= 0.0) return;
    final double a = (c.a * cov).clamp(0.0, 1.0);
    if (a <= 0.0) return;
    final int idx = (y * w + x) * 4;
    final double inv = 1.0 - a;
    rgba[idx] = ((c.r * 255.0) * a + rgba[idx] * inv).round().clamp(0, 255);
    rgba[idx + 1] = ((c.g * 255.0) * a + rgba[idx + 1] * inv).round().clamp(0, 255);
    rgba[idx + 2] = ((c.b * 255.0) * a + rgba[idx + 2] * inv).round().clamp(0, 255);
    rgba[idx + 3] = 255;
  }

  static void _fillVerticalGradient(
    Uint8List rgba,
    int w,
    int h,
    Color top,
    Color bottom,
  ) {
    final double r0 = top.r * 255.0;
    final double g0 = top.g * 255.0;
    final double b0 = top.b * 255.0;
    final double dr = bottom.r * 255.0 - r0;
    final double dg = bottom.g * 255.0 - g0;
    final double db = bottom.b * 255.0 - b0;
    final int denom = math.max(1, h - 1);
    for (int y = 0; y < h; y++) {
      final double t = y / denom;
      final int r = (r0 + dr * t).round().clamp(0, 255);
      final int g = (g0 + dg * t).round().clamp(0, 255);
      final int b = (b0 + db * t).round().clamp(0, 255);
      int idx = y * w * 4;
      for (int x = 0; x < w; x++) {
        rgba[idx] = r;
        rgba[idx + 1] = g;
        rgba[idx + 2] = b;
        rgba[idx + 3] = 255;
        idx += 4;
      }
    }
  }

  static void _fillRect(
    Uint8List rgba,
    int w,
    int h,
    int rx,
    int ry,
    int rw,
    int rh,
    Color color,
  ) {
    final int x0 = math.max(0, rx);
    final int y0 = math.max(0, ry);
    final int x1 = math.min(w, rx + rw);
    final int y1 = math.min(h, ry + rh);
    final int r = (color.r * 255.0).round().clamp(0, 255);
    final int g = (color.g * 255.0).round().clamp(0, 255);
    final int b = (color.b * 255.0).round().clamp(0, 255);
    final double a = color.a;
    if (a >= 0.999) {
      for (int y = y0; y < y1; y++) {
        int idx = (y * w + x0) * 4;
        for (int x = x0; x < x1; x++) {
          rgba[idx] = r;
          rgba[idx + 1] = g;
          rgba[idx + 2] = b;
          rgba[idx + 3] = 255;
          idx += 4;
        }
      }
    } else {
      final double inv = 1.0 - a;
      for (int y = y0; y < y1; y++) {
        int idx = (y * w + x0) * 4;
        for (int x = x0; x < x1; x++) {
          rgba[idx] = (r * a + rgba[idx] * inv).round().clamp(0, 255);
          rgba[idx + 1] = (g * a + rgba[idx + 1] * inv).round().clamp(0, 255);
          rgba[idx + 2] = (b * a + rgba[idx + 2] * inv).round().clamp(0, 255);
          rgba[idx + 3] = 255;
          idx += 4;
        }
      }
    }
  }

  static void _fillCircle(
    Uint8List rgba,
    int w,
    int h,
    double cx,
    double cy,
    double radius,
    Color fill,
    Color stroke,
    double strokeW,
  ) {
    final double outer = radius + strokeW * 0.5;
    final int x0 = math.max(0, (cx - outer - 1).floor());
    final int x1 = math.min(w - 1, (cx + outer + 1).ceil());
    final int y0 = math.max(0, (cy - outer - 1).floor());
    final int y1 = math.min(h - 1, (cy + outer + 1).ceil());
    final double inner = math.max(0.0, radius - strokeW * 0.5);
    for (int y = y0; y <= y1; y++) {
      final double dy = y + 0.5 - cy;
      for (int x = x0; x <= x1; x++) {
        final double dx = x + 0.5 - cx;
        final double dist = math.sqrt(dx * dx + dy * dy);
        if (dist <= inner) {
          _blendPixel(rgba, w, h, x, y, fill, 1.0);
        } else if (dist <= outer + 1.0) {
          final double cov = (outer + 0.5 - dist).clamp(0.0, 1.0);
          if (dist < inner + 1.0) {
            final double t = (dist - inner).clamp(0.0, 1.0);
            _blendPixel(rgba, w, h, x, y, Color.lerp(fill, stroke, t) ?? stroke, cov);
          } else {
            _blendPixel(rgba, w, h, x, y, stroke, cov);
          }
        }
      }
    }
  }

  static void _fillPoly(
    Uint8List rgba,
    int w,
    int h,
    List<Offset> pts,
    Color fill,
    Color stroke,
    double strokeW,
  ) {
    if (pts.length < 3) return;
    double minX = pts[0].dx, maxX = pts[0].dx;
    double minY = pts[0].dy, maxY = pts[0].dy;
    for (final Offset p in pts) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }
    final double pad = strokeW + 1.5;
    final int x0 = math.max(0, (minX - pad).floor());
    final int x1 = math.min(w - 1, (maxX + pad).ceil());
    final int y0 = math.max(0, (minY - pad).floor());
    final int y1 = math.min(h - 1, (maxY + pad).ceil());

    final double halfStroke = strokeW * 0.5;
    for (int y = y0; y <= y1; y++) {
      final double py = y + 0.5;
      for (int x = x0; x <= x1; x++) {
        final double px = x + 0.5;
        final bool inside = _pointInPoly(px, py, pts);
        final double edgeDist = _minEdgeDist(px, py, pts);
        if (edgeDist <= halfStroke + 0.6) {
          final double cov = ((halfStroke + 0.6) - edgeDist).clamp(0.0, 1.0);
          _blendPixel(rgba, w, h, x, y, stroke, cov);
        } else if (inside) {
          _blendPixel(rgba, w, h, x, y, fill, 1.0);
        }
      }
    }
  }

  static bool _pointInPoly(double px, double py, List<Offset> pts) {
    bool inside = false;
    int j = pts.length - 1;
    for (int i = 0; i < pts.length; i++) {
      final Offset pi = pts[i];
      final Offset pj = pts[j];
      if (((pi.dy > py) != (pj.dy > py)) &&
          (px < (pj.dx - pi.dx) * (py - pi.dy) / ((pj.dy - pi.dy) == 0 ? 1e-6 : (pj.dy - pi.dy)) + pi.dx)) {
        inside = !inside;
      }
      j = i;
    }
    return inside;
  }

  static double _minEdgeDist(double px, double py, List<Offset> pts) {
    double best = double.infinity;
    int j = pts.length - 1;
    for (int i = 0; i < pts.length; i++) {
      final Offset a = pts[j];
      final Offset b = pts[i];
      final double vx = b.dx - a.dx;
      final double vy = b.dy - a.dy;
      final double wx = px - a.dx;
      final double wy = py - a.dy;
      final double len2 = vx * vx + vy * vy;
      final double t = len2 <= 1e-6 ? 0.0 : ((wx * vx + wy * vy) / len2).clamp(0.0, 1.0);
      final double dx = px - (a.dx + t * vx);
      final double dy = py - (a.dy + t * vy);
      final double d = math.sqrt(dx * dx + dy * dy);
      if (d < best) best = d;
      j = i;
    }
    return best;
  }

  static void _drawSegment(
    Uint8List rgba,
    int w,
    int h,
    double x1,
    double y1,
    double x2,
    double y2,
    double thickness,
    Color color,
  ) {
    final double r = thickness * 0.5;
    final int x0 = math.max(0, (math.min(x1, x2) - r - 1).floor());
    final int xm = math.min(w - 1, (math.max(x1, x2) + r + 1).ceil());
    final int y0 = math.max(0, (math.min(y1, y2) - r - 1).floor());
    final int ym = math.min(h - 1, (math.max(y1, y2) + r + 1).ceil());
    final double vx = x2 - x1;
    final double vy = y2 - y1;
    final double len2 = vx * vx + vy * vy;
    for (int y = y0; y <= ym; y++) {
      final double py = y + 0.5;
      for (int x = x0; x <= xm; x++) {
        final double px = x + 0.5;
        final double t = len2 <= 1e-6 ? 0.0 : (((px - x1) * vx + (py - y1) * vy) / len2).clamp(0.0, 1.0);
        final double dx = px - (x1 + t * vx);
        final double dy = py - (y1 + t * vy);
        final double dist = math.sqrt(dx * dx + dy * dy);
        if (dist <= r + 0.6) {
          final double cov = ((r + 0.6) - dist).clamp(0.0, 1.0);
          _blendPixel(rgba, w, h, x, y, color, cov);
        }
      }
    }
  }

  static void _drawArrow(
    Uint8List rgba,
    int w,
    int h,
    double x1,
    double y1,
    double x2,
    double y2,
    double thickness,
    Color color,
  ) {
    final double dx = x2 - x1;
    final double dy = y2 - y1;
    final double len = math.sqrt(dx * dx + dy * dy);
    if (len < 1.0) return;
    final double ux = dx / len;
    final double uy = dy / len;
    final double headLen = thickness * 2.3;
    final double headW = thickness * 1.55;
    final double shaftEndX = x2 - ux * headLen * 0.72;
    final double shaftEndY = y2 - uy * headLen * 0.72;
    _drawSegment(rgba, w, h, x1, y1, shaftEndX, shaftEndY, thickness, color);
    final double bx = x2 - ux * headLen;
    final double by = y2 - uy * headLen;
    final double px = -uy * headW;
    final double py = ux * headW;
    _fillPoly(
      rgba,
      w,
      h,
      <Offset>[Offset(x2, y2), Offset(bx + px, by + py), Offset(bx - px, by - py)],
      color,
      color,
      0.5,
    );
  }

  static void _drawPiece({
    required Uint8List rgba,
    required int w,
    required int h,
    required double cx,
    required double cy,
    required double sqSize,
    required PieceKindDto kind,
    required bool isWhite,
    required StudioBoardTheme theme,
    required VectorPieceStyle pieceStyle,
  }) {
    final Color fill = isWhite ? theme.whitePieceFill : theme.blackPieceFill;
    final Color stroke = isWhite ? theme.whitePieceStroke : theme.blackPieceStroke;
    final Color accent = isWhite
        ? stroke.withValues(alpha: 0.75)
        : Colors.white.withValues(alpha: 0.85);
    final double s = sqSize * 0.42;
    final double sw = math.max(1.4, sqSize * 0.032);

    Offset p(double nx, double ny) => Offset(cx + nx * s, cy + ny * s);

    switch (pieceStyle) {
      case VectorPieceStyle.minimalGeometric:
        _drawMinimalGeometricPiece(
          rgba: rgba,
          w: w,
          h: h,
          cx: cx,
          cy: cy,
          s: s,
          sqSize: sqSize,
          kind: kind,
          fill: fill,
          stroke: stroke,
          sw: sw,
          accent: accent,
        );
      case VectorPieceStyle.modernNeo:
        _drawModernNeoPiece(
          rgba: rgba,
          w: w,
          h: h,
          cx: cx,
          cy: cy,
          s: s,
          p: p,
          kind: kind,
          fill: fill,
          stroke: stroke,
          sw: sw,
          accent: accent,
        );
      case VectorPieceStyle.classicStaunton:
        _drawClassicStauntonPiece(
          rgba: rgba,
          w: w,
          h: h,
          cx: cx,
          cy: cy,
          s: s,
          p: p,
          kind: kind,
          fill: fill,
          stroke: stroke,
          sw: sw,
          accent: accent,
        );
      case VectorPieceStyle.tournamentClub:
        _drawClassicStauntonPiece(
          rgba: rgba,
          w: w,
          h: h,
          cx: cx,
          cy: cy,
          s: s,
          p: p,
          kind: kind,
          fill: fill,
          stroke: stroke,
          sw: sw,
          accent: accent,
        );
        _drawTournamentClubAccents(
          rgba: rgba,
          w: w,
          h: h,
          cx: cx,
          cy: cy,
          s: s,
          sw: sw,
          accent: accent,
        );
    }
  }

  static void _drawMinimalGeometricPiece({
    required Uint8List rgba,
    required int w,
    required int h,
    required double cx,
    required double cy,
    required double s,
    required double sqSize,
    required PieceKindDto kind,
    required Color fill,
    required Color stroke,
    required double sw,
    required Color accent,
  }) {
    _fillCircle(rgba, w, h, cx, cy, s * 0.76, fill, stroke, sw);
    final String glyph = switch (kind) {
      PieceKindDto.king => 'K',
      PieceKindDto.queen => 'Q',
      PieceKindDto.rook => 'R',
      PieceKindDto.bishop => 'B',
      PieceKindDto.knight => 'N',
      PieceKindDto.pawn => 'P',
    };
    final int tScale = math.max(1, (sqSize / 26.0).round());
    _drawText(
      rgba,
      w,
      h,
      glyph,
      (cx - 2.5 * tScale).round(),
      (cy - 3.5 * tScale).round(),
      tScale,
      accent,
    );
  }

  /// Procedural geometric Modern Neo silhouettes matching `VectorPiecePainter._paintModernNeoPiece`.
  static void _drawModernNeoPiece({
    required Uint8List rgba,
    required int w,
    required int h,
    required double cx,
    required double cy,
    required double s,
    required Offset Function(double nx, double ny) p,
    required PieceKindDto kind,
    required Color fill,
    required Color stroke,
    required double sw,
    required Color accent,
  }) {
    // Shared chamfered sleek base slab
    _fillPoly(
      rgba,
      w,
      h,
      <Offset>[p(-0.62, 0.84), p(0.62, 0.84), p(0.56, 0.60), p(-0.56, 0.60)],
      fill,
      stroke,
      sw,
    );

    switch (kind) {
      case PieceKindDto.pawn:
        _fillPoly(
          rgba,
          w,
          h,
          <Offset>[p(-0.42, 0.60), p(0.42, 0.60), p(0.20, -0.10), p(-0.20, -0.10)],
          fill,
          stroke,
          sw,
        );
        _fillCircle(rgba, w, h, cx, cy - 0.44 * s, s * 0.36, fill, stroke, sw);
        _drawSegment(
          rgba,
          w,
          h,
          cx - 0.22 * s,
          cy - 0.46 * s,
          cx - 0.12 * s,
          cy - 0.60 * s,
          sw,
          accent,
        );

      case PieceKindDto.rook:
        _fillPoly(
          rgba,
          w,
          h,
          <Offset>[p(-0.42, 0.60), p(0.42, 0.60), p(0.42, -0.36), p(-0.42, -0.36)],
          fill,
          stroke,
          sw,
        );
        _fillPoly(
          rgba,
          w,
          h,
          <Offset>[
            p(-0.52, -0.36), p(0.52, -0.36), p(0.52, -0.74), p(0.26, -0.74),
            p(0.26, -0.58), p(0.10, -0.58), p(0.10, -0.74), p(-0.10, -0.74),
            p(-0.10, -0.58), p(-0.26, -0.58), p(-0.26, -0.74), p(-0.52, -0.74),
          ],
          fill,
          stroke,
          sw,
        );
        _drawSegment(rgba, w, h, cx - 0.34 * s, cy - 0.20 * s, cx + 0.34 * s, cy - 0.20 * s, sw, accent);

      case PieceKindDto.bishop:
        _fillPoly(
          rgba,
          w,
          h,
          <Offset>[p(-0.45, 0.60), p(0.45, 0.60), p(0.36, -0.14), p(0.0, -0.76), p(-0.36, -0.14)],
          fill,
          stroke,
          sw,
        );
        _fillCircle(rgba, w, h, cx, cy - 0.86 * s, s * 0.12, fill, stroke, sw);
        _drawSegment(rgba, w, h, cx - 0.17 * s, cy - 0.40 * s, cx + 0.17 * s, cy - 0.12 * s, sw, accent);

      case PieceKindDto.knight:
        _fillPoly(
          rgba,
          w,
          h,
          <Offset>[
            p(-0.48, 0.60), p(0.48, 0.60), p(0.52, -0.04), p(0.32, -0.66),
            p(0.12, -0.82), p(-0.28, -0.66), p(-0.68, -0.36), p(-0.62, -0.10),
            p(-0.14, -0.18),
          ],
          fill,
          stroke,
          sw,
        );
        _fillCircle(rgba, w, h, cx - 0.20 * s, cy - 0.48 * s, math.max(1.9, s * 0.085), accent, accent, 0.4);

      case PieceKindDto.queen:
        _fillPoly(
          rgba,
          w,
          h,
          <Offset>[
            p(-0.50, 0.60), p(0.50, 0.60), p(0.69, -0.48), p(0.28, -0.10),
            p(0.0, -0.74), p(-0.28, -0.10), p(-0.69, -0.48),
          ],
          fill,
          stroke,
          sw,
        );
        for (final Offset orb in <Offset>[
          p(-0.69, -0.58), p(0.0, -0.84), p(0.69, -0.58),
        ]) {
          _fillCircle(rgba, w, h, orb.dx, orb.dy, s * 0.11, fill, stroke, sw * 0.85);
        }
        _drawSegment(rgba, w, h, cx - 0.38 * s, cy + 0.38 * s, cx + 0.38 * s, cy + 0.38 * s, sw, accent);

      case PieceKindDto.king:
        _fillPoly(
          rgba,
          w,
          h,
          <Offset>[
            p(-0.50, 0.60), p(0.50, 0.60), p(0.62, -0.28),
            p(0.0, -0.48), p(-0.62, -0.28),
          ],
          fill,
          stroke,
          sw,
        );
        // Sculpted cross finial blocks
        _fillPoly(
          rgba,
          w,
          h,
          <Offset>[p(-0.07, -0.50), p(0.07, -0.50), p(0.07, -0.94), p(-0.07, -0.94)],
          fill,
          stroke,
          sw * 0.85,
        );
        _fillPoly(
          rgba,
          w,
          h,
          <Offset>[p(-0.22, -0.68), p(0.22, -0.68), p(0.22, -0.82), p(-0.22, -0.82)],
          fill,
          stroke,
          sw * 0.85,
        );
        _drawSegment(rgba, w, h, cx - 0.38 * s, cy + 0.38 * s, cx + 0.38 * s, cy + 0.38 * s, sw, accent);
    }
  }

  /// Weighted pedestal ring & crest medallion matching `VectorPiecePainter._paintTournamentClubAccents`.
  static void _drawTournamentClubAccents({
    required Uint8List rgba,
    required int w,
    required int h,
    required double cx,
    required double cy,
    required double s,
    required double sw,
    required Color accent,
  }) {
    final double weightedSw = (sw * 1.35).clamp(1.6, 5.0);
    _drawSegment(
      rgba,
      w,
      h,
      cx - 0.50 * s,
      cy + 0.72 * s,
      cx + 0.50 * s,
      cy + 0.72 * s,
      weightedSw,
      accent,
    );
    _fillCircle(
      rgba,
      w,
      h,
      cx,
      cy + 0.31 * s,
      math.max(2.0, s * 0.095),
      accent.withValues(alpha: 0.65),
      accent,
      0.6,
    );
  }

  static void _drawClassicStauntonPiece({
    required Uint8List rgba,
    required int w,
    required int h,
    required double cx,
    required double cy,
    required double s,
    required Offset Function(double nx, double ny) p,
    required PieceKindDto kind,
    required Color fill,
    required Color stroke,
    required double sw,
    required Color accent,
  }) {
    switch (kind) {
      case PieceKindDto.pawn:
        _fillPoly(
          rgba, w, h,
          <Offset>[p(-0.56, 0.86), p(0.56, 0.86), p(0.42, 0.56), p(-0.42, 0.56)],
          fill, stroke, sw,
        );
        _fillPoly(
          rgba, w, h,
          <Offset>[p(-0.34, 0.56), p(0.34, 0.56), p(0.18, -0.14), p(-0.18, -0.14)],
          fill, stroke, sw,
        );
        _fillCircle(rgba, w, h, cx, cy - 0.36 * s, s * 0.34, fill, stroke, sw);

      case PieceKindDto.rook:
        _fillPoly(
          rgba, w, h,
          <Offset>[p(-0.62, 0.86), p(0.62, 0.86), p(0.48, 0.54), p(-0.48, 0.54)],
          fill, stroke, sw,
        );
        _fillPoly(
          rgba, w, h,
          <Offset>[p(-0.42, 0.54), p(0.42, 0.54), p(0.38, -0.34), p(-0.38, -0.34)],
          fill, stroke, sw,
        );
        _fillPoly(
          rgba, w, h,
          <Offset>[
            p(-0.56, -0.34), p(0.56, -0.34), p(0.56, -0.78), p(0.32, -0.78),
            p(0.32, -0.54), p(0.12, -0.54), p(0.12, -0.78), p(-0.12, -0.78),
            p(-0.12, -0.54), p(-0.32, -0.54), p(-0.32, -0.78), p(-0.56, -0.78),
          ],
          fill, stroke, sw,
        );
        _drawSegment(rgba, w, h, cx - 0.36 * s, cy + 0.54 * s, cx + 0.36 * s, cy + 0.54 * s, sw, accent);

      case PieceKindDto.knight:
        _fillPoly(
          rgba, w, h,
          <Offset>[p(-0.60, 0.86), p(0.60, 0.86), p(0.46, 0.56), p(-0.46, 0.56)],
          fill, stroke, sw,
        );
        _fillPoly(
          rgba, w, h,
          <Offset>[
            p(-0.36, 0.56), p(0.48, 0.56), p(0.56, -0.08), p(0.28, -0.58),
            p(0.06, -0.84), p(-0.12, -0.62), p(-0.58, -0.18), p(-0.44, 0.14),
            p(-0.08, -0.02),
          ],
          fill, stroke, sw,
        );
        _fillCircle(rgba, w, h, cx - 0.18 * s, cy - 0.34 * s, math.max(1.8, s * 0.09), accent, accent, 0.4);

      case PieceKindDto.bishop:
        _fillPoly(
          rgba, w, h,
          <Offset>[p(-0.60, 0.86), p(0.60, 0.86), p(0.44, 0.56), p(-0.44, 0.56)],
          fill, stroke, sw,
        );
        _fillPoly(
          rgba, w, h,
          <Offset>[
            p(-0.36, 0.56), p(0.36, 0.56), p(0.42, 0.04),
            p(0.0, -0.66), p(-0.42, 0.04),
          ],
          fill, stroke, sw,
        );
        _fillCircle(rgba, w, h, cx, cy - 0.74 * s, s * 0.14, fill, stroke, sw);
        _drawSegment(rgba, w, h, cx - 0.16 * s, cy - 0.18 * s, cx + 0.16 * s, cy + 0.10 * s, sw, accent);

      case PieceKindDto.queen:
        _fillPoly(
          rgba, w, h,
          <Offset>[p(-0.66, 0.86), p(0.66, 0.86), p(0.50, 0.54), p(-0.50, 0.54)],
          fill, stroke, sw,
        );
        _fillPoly(
          rgba, w, h,
          <Offset>[
            p(-0.46, 0.54), p(0.46, 0.54), p(0.76, -0.34), p(0.36, 0.04),
            p(0.30, -0.58), p(0.08, 0.0), p(0.0, -0.68), p(-0.08, 0.0),
            p(-0.30, -0.58), p(-0.36, 0.04), p(-0.76, -0.34),
          ],
          fill, stroke, sw,
        );
        for (final Offset orb in <Offset>[
          p(-0.76, -0.44), p(-0.30, -0.68), p(0.0, -0.78), p(0.30, -0.68), p(0.76, -0.44),
        ]) {
          _fillCircle(rgba, w, h, orb.dx, orb.dy, s * 0.11, fill, stroke, sw * 0.85);
        }

      case PieceKindDto.king:
        _fillPoly(
          rgba, w, h,
          <Offset>[p(-0.66, 0.86), p(0.66, 0.86), p(0.50, 0.54), p(-0.50, 0.54)],
          fill, stroke, sw,
        );
        _fillPoly(
          rgba, w, h,
          <Offset>[
            p(-0.44, 0.54), p(0.44, 0.54), p(0.64, -0.08),
            p(0.28, -0.34), p(0.0, -0.20), p(-0.28, -0.34), p(-0.64, -0.08),
          ],
          fill, stroke, sw,
        );
        _drawSegment(rgba, w, h, cx, cy - 0.88 * s, cx, cy - 0.28 * s, sw * 1.4, accent);
        _drawSegment(rgba, w, h, cx - 0.26 * s, cy - 0.62 * s, cx + 0.26 * s, cy - 0.62 * s, sw * 1.4, accent);
    }
  }

  // ---- Crisp 5x7 Bitmap Font & Wrapping ----

  static int _drawWrappedText(
    Uint8List rgba,
    int w,
    int h,
    String text,
    int x,
    int y,
    int maxWidth,
    int scale,
    Color color, {
    int maxLines = 4,
  }) {
    final int charAdvance = 6 * scale;
    final int lineHeight = 9 * scale;
    final int maxChars = math.max(1, maxWidth ~/ charAdvance);
    final List<String> lines = <String>[];
    final List<String> words = text.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    String current = '';
    for (final String word in words) {
      if (current.isEmpty) {
        current = word.length > maxChars ? word.substring(0, maxChars) : word;
      } else if (current.length + 1 + word.length <= maxChars) {
        current = '$current $word';
      } else {
        lines.add(current);
        if (lines.length >= maxLines) break;
        current = word.length > maxChars ? word.substring(0, maxChars) : word;
      }
    }
    if (current.isNotEmpty && lines.length < maxLines) {
      lines.add(current);
    }
    int curY = y;
    for (final String line in lines) {
      _drawText(rgba, w, h, line, x, curY, scale, color, maxWidth: maxWidth);
      curY += lineHeight;
    }
    return lines.length * lineHeight;
  }

  static void _drawText(
    Uint8List rgba,
    int w,
    int h,
    String text,
    int x,
    int y,
    int scale,
    Color color, {
    int? maxWidth,
  }) {
    final int advance = 6 * scale;
    int cx = x;
    for (int i = 0; i < text.length; i++) {
      if (maxWidth != null && (cx - x) + 5 * scale > maxWidth) break;
      final List<int> rows = _glyph(text.codeUnitAt(i));
      for (int r = 0; r < 7; r++) {
        final int bits = rows[r];
        for (int c = 0; c < 5; c++) {
          if ((bits & (1 << (4 - c))) != 0) {
            _fillRect(rgba, w, h, cx + c * scale, y + r * scale, scale, scale, color);
          }
        }
      }
      cx += advance;
    }
  }

  static List<int> _glyph(int ch) {
    return _glyphMap[ch] ?? _glyphMap[0x20]!;
  }

  static final Map<int, List<int>> _glyphMap = <int, List<int>>{
    0x20: <int>[0, 0, 0, 0, 0, 0, 0], // space
    0x21: <int>[4, 4, 4, 4, 0, 0, 4], // !
    0x22: <int>[10, 10, 0, 0, 0, 0, 0], // "
    0x23: <int>[10, 31, 10, 10, 31, 10, 0], // #
    0x27: <int>[4, 4, 0, 0, 0, 0, 0], // '
    0x28: <int>[2, 4, 8, 8, 8, 4, 2], // (
    0x29: <int>[8, 4, 2, 2, 2, 4, 8], // )
    0x2A: <int>[0, 21, 14, 31, 14, 21, 0], // *
    0x2B: <int>[0, 4, 4, 31, 4, 4, 0], // +
    0x2C: <int>[0, 0, 0, 0, 0, 4, 8], // ,
    0x2D: <int>[0, 0, 0, 31, 0, 0, 0], // -
    0x2E: <int>[0, 0, 0, 0, 0, 0, 4], // .
    0x2F: <int>[1, 2, 2, 4, 8, 8, 16], // /
    0x30: <int>[14, 17, 19, 21, 25, 17, 14], // 0
    0x31: <int>[4, 12, 4, 4, 4, 4, 14], // 1
    0x32: <int>[14, 17, 1, 2, 4, 8, 31], // 2
    0x33: <int>[30, 1, 1, 14, 1, 1, 30], // 3
    0x34: <int>[2, 6, 10, 18, 31, 2, 2], // 4
    0x35: <int>[31, 16, 16, 30, 1, 1, 30], // 5
    0x36: <int>[14, 16, 16, 30, 17, 17, 14], // 6
    0x37: <int>[31, 1, 2, 4, 8, 8, 8], // 7
    0x38: <int>[14, 17, 17, 14, 17, 17, 14], // 8
    0x39: <int>[14, 17, 17, 15, 1, 1, 14], // 9
    0x3A: <int>[0, 0, 4, 0, 4, 0, 0], // :
    0x3B: <int>[0, 0, 4, 0, 4, 4, 8], // ;
    0x3D: <int>[0, 0, 31, 0, 31, 0, 0], // =
    0x3E: <int>[16, 8, 4, 2, 4, 8, 16], // >
    0x3F: <int>[14, 17, 1, 2, 4, 0, 4], // ?
    0x41: <int>[14, 17, 17, 31, 17, 17, 17], // A
    0x42: <int>[30, 17, 17, 30, 17, 17, 30], // B
    0x43: <int>[14, 17, 16, 16, 16, 17, 14], // C
    0x44: <int>[28, 18, 17, 17, 17, 18, 28], // D
    0x45: <int>[31, 16, 16, 30, 16, 16, 31], // E
    0x46: <int>[31, 16, 16, 30, 16, 16, 16], // F
    0x47: <int>[14, 17, 16, 23, 17, 17, 15], // G
    0x48: <int>[17, 17, 17, 31, 17, 17, 17], // H
    0x49: <int>[14, 4, 4, 4, 4, 4, 14], // I
    0x4A: <int>[7, 2, 2, 2, 2, 18, 12], // J
    0x4B: <int>[17, 18, 20, 24, 20, 18, 17], // K
    0x4C: <int>[16, 16, 16, 16, 16, 16, 31], // L
    0x4D: <int>[17, 27, 21, 21, 17, 17, 17], // M
    0x4E: <int>[17, 25, 21, 19, 17, 17, 17], // N
    0x4F: <int>[14, 17, 17, 17, 17, 17, 14], // O
    0x50: <int>[30, 17, 17, 30, 16, 16, 16], // P
    0x51: <int>[14, 17, 17, 17, 21, 18, 13], // Q
    0x52: <int>[30, 17, 17, 30, 20, 18, 17], // R
    0x53: <int>[15, 16, 16, 14, 1, 1, 30], // S
    0x54: <int>[31, 4, 4, 4, 4, 4, 4], // T
    0x55: <int>[17, 17, 17, 17, 17, 17, 14], // U
    0x56: <int>[17, 17, 17, 17, 17, 10, 4], // V
    0x57: <int>[17, 17, 17, 21, 21, 27, 17], // W
    0x58: <int>[17, 17, 10, 4, 10, 17, 17], // X
    0x59: <int>[17, 17, 10, 4, 4, 4, 4], // Y
    0x5A: <int>[31, 1, 2, 4, 8, 16, 31], // Z
    0x61: <int>[0, 0, 14, 1, 15, 17, 15], // a
    0x62: <int>[16, 16, 22, 25, 17, 17, 30], // b
    0x63: <int>[0, 0, 15, 16, 16, 16, 15], // c
    0x64: <int>[1, 1, 13, 19, 17, 17, 15], // d
    0x65: <int>[0, 0, 14, 17, 31, 16, 14], // e
    0x66: <int>[6, 9, 8, 28, 8, 8, 8], // f
    0x67: <int>[0, 15, 17, 17, 15, 1, 14], // g
    0x68: <int>[16, 16, 22, 25, 17, 17, 17], // h
    0x69: <int>[4, 0, 12, 4, 4, 4, 14], // i
    0x6A: <int>[2, 0, 6, 2, 2, 18, 12], // j
    0x6B: <int>[16, 16, 18, 20, 24, 20, 18], // k
    0x6C: <int>[12, 4, 4, 4, 4, 4, 14], // l
    0x6D: <int>[0, 0, 26, 21, 21, 17, 17], // m
    0x6E: <int>[0, 0, 22, 25, 17, 17, 17], // n
    0x6F: <int>[0, 0, 14, 17, 17, 17, 14], // o
    0x70: <int>[0, 30, 17, 17, 30, 16, 16], // p
    0x71: <int>[0, 15, 17, 17, 15, 1, 1], // q
    0x72: <int>[0, 0, 22, 25, 16, 16, 16], // r
    0x73: <int>[0, 0, 15, 16, 14, 1, 30], // s
    0x74: <int>[8, 8, 28, 8, 8, 9, 6], // t
    0x75: <int>[0, 0, 17, 17, 17, 19, 13], // u
    0x76: <int>[0, 0, 17, 17, 17, 10, 4], // v
    0x77: <int>[0, 0, 17, 17, 21, 21, 10], // w
    0x78: <int>[0, 0, 17, 10, 4, 10, 17], // x
    0x79: <int>[0, 17, 17, 15, 1, 17, 14], // y
    0x7A: <int>[0, 0, 31, 2, 4, 8, 31], // z
    0xB7: <int>[0, 0, 0, 4, 0, 0, 0], // · middle dot
    0x2014: <int>[0, 0, 0, 31, 0, 0, 0], // em dash
  };
}

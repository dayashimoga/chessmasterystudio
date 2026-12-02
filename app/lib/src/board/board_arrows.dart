import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'board_coordinates.dart';

/// Configurable engine/analysis board arrow layers (`ROADMAP.md` Subphase 3.2,
/// `UI_UX_GUIDELINES.md` §5.2).
enum BoardArrowLayer {
  best('Best Move'),
  candidate('Candidate (#2)'),
  alternative('Alternative (#3+)'),
  threat('Threat'),
  defense('Defense Reply'),
  instructional('Instructional Illustration');

  const BoardArrowLayer(this.label);
  final String label;
}

/// Visual specification for a single directional arrow overlay on [`ChessBoardView`].
@immutable
class BoardArrowSpec {
  const BoardArrowSpec({
    required this.from,
    required this.to,
    required this.layer,
    this.pvRank = 1,
    this.label,
  });

  final String from;
  final String to;
  final BoardArrowLayer layer;
  final int pvRank;
  final String? label;

  bool get isDashed => layer == BoardArrowLayer.threat;

  Color resolveColor() {
    return switch (layer) {
      BoardArrowLayer.best => const Color(0xD80D9488), // Solid teal
      BoardArrowLayer.candidate => const Color(0xBD10B981), // Emerald
      BoardArrowLayer.alternative => const Color(0xB0D97706), // Muted amber
      BoardArrowLayer.threat => const Color(0xE0DC2626), // Dashed coral/crimson
      BoardArrowLayer.defense => const Color(0xCC2563EB), // Cobalt blue
      BoardArrowLayer.instructional => const Color(0xDD4F46E5), // Guided indigo
    };
  }

  double resolveStrokeScale() {
    return switch (layer) {
      BoardArrowLayer.best => 0.21,
      BoardArrowLayer.candidate => 0.16,
      BoardArrowLayer.alternative => 0.13,
      BoardArrowLayer.threat => 0.17,
      BoardArrowLayer.defense => 0.15,
      BoardArrowLayer.instructional => 0.19,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is BoardArrowSpec &&
            other.from == from &&
            other.to == to &&
            other.layer == layer &&
            other.pvRank == pvRank &&
            other.label == label);
  }

  @override
  int get hashCode => Object.hash(from, to, layer, pvRank, label);
}

/// Pure-Flutter vector painter drawing solid and dashed arrows with distinct heads
/// (`UI_UX_GUIDELINES.md` §5.2 & §6 color-independent patterns).
class BoardArrowOverlayPainter extends CustomPainter {
  const BoardArrowOverlayPainter({
    required this.arrows,
    required this.flipped,
  });

  final List<BoardArrowSpec> arrows;
  final bool flipped;

  @override
  void paint(Canvas canvas, Size size) {
    if (arrows.isEmpty) return;
    final double sqSize = size.width / 8.0;

    for (final BoardArrowSpec arrow in arrows) {
      if (!_isValidSquare(arrow.from) || !_isValidSquare(arrow.to)) continue;
      if (arrow.from == arrow.to) continue;

      final GridCoord fromCoord = algebraicToGrid(arrow.from, flipped: flipped);
      final GridCoord toCoord = algebraicToGrid(arrow.to, flipped: flipped);
      final Offset start = Offset(
        (fromCoord.col + 0.5) * sqSize,
        (fromCoord.row + 0.5) * sqSize,
      );
      final Offset end = Offset(
        (toCoord.col + 0.5) * sqSize,
        (toCoord.row + 0.5) * sqSize,
      );

      final Offset delta = end - start;
      final double dist = delta.distance;
      if (dist < 1.0) continue;
      final Offset dir = delta / dist;

      final double shaftWidth = (sqSize * arrow.resolveStrokeScale()).clamp(
        4.0,
        14.0,
      );
      final double headLength = (shaftWidth * 2.15).clamp(10.0, 26.0);
      final double headWidth = (shaftWidth * 2.4).clamp(12.0, 30.0);

      final Offset shaftStart = start + dir * (sqSize * 0.14);
      final Offset shaftEnd = end - dir * headLength * 0.85;
      final Color color = arrow.resolveColor();

      // Subtle dark outline halo improves legibility on both light and dark squares.
      final Paint outlinePaint = Paint()
        ..color = const Color(0x55000000)
        ..strokeWidth = shaftWidth + 2.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      final Paint shaftPaint = Paint()
        ..color = color
        ..strokeWidth = shaftWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      if (arrow.isDashed) {
        _drawDashedLine(
          canvas,
          shaftStart,
          shaftEnd,
          outlinePaint,
          dashLen: sqSize * 0.18,
          gapLen: sqSize * 0.12,
        );
        _drawDashedLine(
          canvas,
          shaftStart,
          shaftEnd,
          shaftPaint,
          dashLen: sqSize * 0.18,
          gapLen: sqSize * 0.12,
        );
      } else {
        canvas.drawLine(shaftStart, shaftEnd, outlinePaint);
        canvas.drawLine(shaftStart, shaftEnd, shaftPaint);
      }

      // Draw arrowhead triangle oriented along `dir`.
      final Offset perp = Offset(-dir.dy, dir.dx);
      final Offset tip = end - dir * (sqSize * 0.06);
      final Offset baseCenter = tip - dir * headLength;
      final Path headPath = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(
          baseCenter.dx + perp.dx * (headWidth / 2),
          baseCenter.dy + perp.dy * (headWidth / 2),
        )
        ..lineTo(
          baseCenter.dx - perp.dx * (headWidth / 2),
          baseCenter.dy - perp.dy * (headWidth / 2),
        )
        ..close();

      canvas.drawPath(
        headPath,
        Paint()
          ..color = const Color(0x55000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      canvas.drawPath(
        headPath,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );

      if (arrow.layer == BoardArrowLayer.defense) {
        // Double-ring distinct cue around defended destination for color-blindness clarity.
        canvas.drawCircle(
          end,
          sqSize * 0.23,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2,
        );
      }
    }
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    required double dashLen,
    required double gapLen,
  }) {
    final Offset delta = end - start;
    final double totalLen = delta.distance;
    if (totalLen <= 0.5) return;
    final Offset dir = delta / totalLen;
    var cursor = 0.0;
    while (cursor < totalLen) {
      final double segmentEnd = math.min(cursor + dashLen, totalLen);
      canvas.drawLine(
        start + dir * cursor,
        start + dir * segmentEnd,
        paint,
      );
      cursor += dashLen + gapLen;
    }
  }

  static bool _isValidSquare(String sq) {
    if (sq.length != 2) return false;
    final int f = sq.codeUnitAt(0);
    final int r = sq.codeUnitAt(1);
    return f >= 97 && f <= 104 && r >= 49 && r <= 56;
  }

  @override
  bool shouldRepaint(covariant BoardArrowOverlayPainter oldDelegate) {
    if (oldDelegate.flipped != flipped ||
        oldDelegate.arrows.length != arrows.length) {
      return true;
    }
    for (var i = 0; i < arrows.length; i++) {
      if (oldDelegate.arrows[i] != arrows[i]) return true;
    }
    return false;
  }
}

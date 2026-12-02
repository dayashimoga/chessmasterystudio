import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../analysis/xray_models.dart';
import 'board_coordinates.dart';

/// Toggleable board heatmap layers driven exclusively by Rust `analysis_core`
/// ([`PositionXRayReportDto`]).
enum HeatmapMode {
  none('Off'),
  attackControl('Control'),
  vulnerability('Risk / SEE'),
  mobility('Mobility');

  const HeatmapMode(this.label);
  final String label;
}

/// Renders square control, SEE vulnerability, piece mobility heatmaps, and
/// crisp non-color-only motif highlight frames over [`ChessBoardView`].
class BoardHeatmapOverlayPainter extends CustomPainter {
  const BoardHeatmapOverlayPainter({
    required this.mode,
    required this.report,
    required this.flipped,
    this.highlightedSquares = const <String>{},
  });

  final HeatmapMode mode;
  final PositionXRayReportDto? report;
  final bool flipped;
  final Set<String> highlightedSquares;

  @override
  void paint(Canvas canvas, Size size) {
    final double sqSize = size.width / 8.0;
    final PositionXRayReportDto? data = report;

    if (mode != HeatmapMode.none && data != null) {
      switch (mode) {
        case HeatmapMode.none:
          break;
        case HeatmapMode.attackControl:
          _paintAttackControl(canvas, sqSize, data);
        case HeatmapMode.vulnerability:
          _paintVulnerability(canvas, sqSize, data);
        case HeatmapMode.mobility:
          _paintMobility(canvas, sqSize, data);
      }
    }

    if (highlightedSquares.isNotEmpty) {
      _paintHighlightedSquares(canvas, sqSize);
    }
  }

  void _paintAttackControl(
    Canvas canvas,
    double sqSize,
    PositionXRayReportDto data,
  ) {
    for (final SquareHeatmapCellDto cell in data.squares) {
      if (!_isValidSquare(cell.square)) continue;
      if (cell.netControl == 0 &&
          cell.whiteAttackers == 0 &&
          cell.blackAttackers == 0) {
        continue;
      }

      final Rect rect = _squareRect(cell.square, sqSize);
      if (cell.netControl != 0) {
        final double strength =
            (cell.netControl.abs() / 4.0).clamp(0.18, 0.56);
        final Color fill = cell.netControl > 0
            ? Color.fromRGBO(13, 148, 136, strength) // White control (teal)
            : Color.fromRGBO(220, 38, 38, strength); // Black control (crimson)
        canvas.drawRect(rect, Paint()..color = fill);
      } else {
        // Contested equal control: subtle amber diagonal marker
        canvas.drawRect(
          rect,
          Paint()..color = const Color(0x28D97706),
        );
      }

      final String badgeText = cell.netControl > 0
          ? '+${cell.netControl}'
          : '${cell.netControl}';
      final Color badgeBg = cell.netControl > 0
          ? const Color(0xD90F766E)
          : (cell.netControl < 0
                ? const Color(0xD9B91C1C)
                : const Color(0xD9B45309));
      _drawCornerBadge(canvas, rect, badgeText, badgeBg);
    }
  }

  void _paintVulnerability(
    Canvas canvas,
    double sqSize,
    PositionXRayReportDto data,
  ) {
    final Map<String, ExchangeBreakdownDto> exchangeBySquare =
        <String, ExchangeBreakdownDto>{
      for (final ExchangeBreakdownDto ex in data.exchanges)
        ex.targetSquare: ex,
    };

    for (final SquareHeatmapCellDto cell in data.squares) {
      if (!_isValidSquare(cell.square)) continue;
      final ExchangeBreakdownDto? ex = exchangeBySquare[cell.square];
      final int seeGain = ex?.netCaptureGainCp ?? cell.seeGainCp;
      final int vuln = cell.vulnerabilityScore;
      if (vuln <= 0 && seeGain <= 0) continue;

      final Rect rect = _squareRect(cell.square, sqSize);
      final double intensity = math
          .max(vuln / 4.0, seeGain > 0 ? (seeGain / 600.0) : 0.0)
          .clamp(0.22, 0.62);
      final Color tint = seeGain > 0
          ? Color.fromRGBO(220, 38, 38, intensity)
          : Color.fromRGBO(217, 119, 6, intensity);
      canvas.drawRect(rect, Paint()..color = tint);

      canvas.drawRect(
        rect.deflate(sqSize * 0.04),
        Paint()
          ..color = seeGain > 0
              ? const Color(0xDD991B1B)
              : const Color(0xDDB45309)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, sqSize * 0.045),
      );

      final String label = seeGain > 0
          ? '+${(seeGain / 100.0).toStringAsFixed(seeGain % 100 == 0 ? 0 : 1)}'
          : '!$vuln';
      _drawCornerBadge(
        canvas,
        rect,
        label,
        seeGain > 0 ? const Color(0xE6991B1B) : const Color(0xE6B45309),
      );
    }
  }

  void _paintMobility(
    Canvas canvas,
    double sqSize,
    PositionXRayReportDto data,
  ) {
    for (final PieceMobilityItemDto item in data.pieceMobility) {
      if (!_isValidSquare(item.square)) continue;
      final Rect rect = _squareRect(item.square, sqSize);
      final double strength = (item.legalMoves / 10.0).clamp(0.16, 0.58);
      final Color fill = item.legalMoves == 0
          ? const Color(0x4764748B)
          : (item.color == 'white'
                ? Color.fromRGBO(37, 99, 235, strength)
                : Color.fromRGBO(147, 51, 234, strength));
      canvas.drawRect(rect, Paint()..color = fill);
      _drawCornerBadge(
        canvas,
        rect,
        '${item.legalMoves}',
        item.legalMoves == 0
            ? const Color(0xE0475569)
            : (item.color == 'white'
                  ? const Color(0xE01D4ED8)
                  : const Color(0xE06B21A8)),
      );
    }
  }

  void _paintHighlightedSquares(Canvas canvas, double sqSize) {
    final Paint outerStroke = Paint()
      ..color = const Color(0xFFF59E0B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.5, sqSize * 0.075);
    final Paint innerStroke = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, sqSize * 0.03);
    final Paint wash = Paint()..color = const Color(0x33F59E0B);

    for (final String square in highlightedSquares) {
      if (!_isValidSquare(square)) continue;
      final Rect rect = _squareRect(square, sqSize);
      canvas.drawRect(rect, wash);
      canvas.drawRect(rect.deflate(sqSize * 0.05), outerStroke);
      canvas.drawRect(rect.deflate(sqSize * 0.11), innerStroke);
    }
  }

  Rect _squareRect(String square, double sqSize) {
    final GridCoord coord = algebraicToGrid(square, flipped: flipped);
    return Rect.fromLTWH(
      coord.col * sqSize,
      coord.row * sqSize,
      sqSize,
      sqSize,
    );
  }

  void _drawCornerBadge(
    Canvas canvas,
    Rect rect,
    String text,
    Color background,
  ) {
    final double fontSize = (rect.width * 0.21).clamp(8.5, 13.0);
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final double hPad = math.max(2.5, rect.width * 0.06);
    final double vPad = math.max(1.5, rect.width * 0.035);
    final double badgeW = tp.width + hPad * 2;
    final double badgeH = tp.height + vPad * 2;
    final RRect pill = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        rect.right - badgeW - rect.width * 0.06,
        rect.top + rect.height * 0.06,
        badgeW,
        badgeH,
      ),
      const Radius.circular(4),
    );
    canvas.drawRRect(pill, Paint()..color = background);
    tp.paint(canvas, Offset(pill.left + hPad, pill.top + vPad));
  }

  bool _isValidSquare(String sq) {
    if (sq.length != 2) return false;
    final int f = sq.codeUnitAt(0);
    final int r = sq.codeUnitAt(1);
    return f >= 97 && f <= 104 && r >= 49 && r <= 56;
  }

  @override
  bool shouldRepaint(covariant BoardHeatmapOverlayPainter oldDelegate) {
    return oldDelegate.mode != mode ||
        oldDelegate.report != report ||
        oldDelegate.flipped != flipped ||
        !setEquals(oldDelegate.highlightedSquares, highlightedSquares);
  }
}

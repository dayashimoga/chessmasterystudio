import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../bridge/bridge_models.dart';
import 'board_theme.dart';

/// Crisp resolution-independent vector widget rendering a single chess piece.
class VectorPieceWidget extends StatelessWidget {
  const VectorPieceWidget({
    super.key,
    required this.kind,
    required this.color,
    required this.theme,
    this.style = VectorPieceStyle.classicStaunton,
    this.size = 48.0,
  });

  final PieceKindDto kind;
  final ChessColorDto color;
  final StudioBoardTheme theme;
  final VectorPieceStyle style;
  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: VectorPiecePainter(
          kind: kind,
          color: color,
          theme: theme,
          style: style,
        ),
      ),
    );
  }
}

/// Pure-Flutter `CustomPainter` rendering all 6 chess pieces in 100×100 unit space.
class VectorPiecePainter extends CustomPainter {
  VectorPiecePainter({
    required this.kind,
    required this.color,
    required this.theme,
    this.style = VectorPieceStyle.classicStaunton,
  });

  final PieceKindDto kind;
  final ChessColorDto color;
  final StudioBoardTheme theme;
  final VectorPieceStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= 0) return;

    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 100.0);

    final isWhite = color == ChessColorDto.white;
    final fillPaint = Paint()
      ..color = isWhite ? theme.whitePieceFill : theme.blackPieceFill
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final strokeWidth = (theme.pieceStrokeWidth * (100.0 / side)).clamp(1.6, 4.2);
    final strokePaint = Paint()
      ..color = isWhite ? theme.whitePieceStroke : theme.blackPieceStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final detailPaint = Paint()
      ..color = isWhite ? theme.whitePieceDetail : theme.blackPieceDetail
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeWidth * 0.78).clamp(1.2, 3.2)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    // Subtle ground shadow for physical depth
    final shadowPaint = Paint()
      ..color = const Color(0x28000000)
      ..style = PaintingStyle.fill;
    canvas.drawOval(const Rect.fromLTRB(20, 84, 80, 91), shadowPaint);

    switch (style) {
      case VectorPieceStyle.classicStaunton:
        _paintClassicPiece(canvas, fillPaint, strokePaint, detailPaint);
      case VectorPieceStyle.minimalGeometric:
        _paintMinimalPiece(canvas, fillPaint, strokePaint, detailPaint);
      case VectorPieceStyle.modernNeo:
        _paintModernNeoPiece(canvas, fillPaint, strokePaint, detailPaint);
      case VectorPieceStyle.tournamentClub:
        _paintClassicPiece(canvas, fillPaint, strokePaint, detailPaint);
        _paintTournamentClubAccents(canvas, detailPaint);
    }

    canvas.restore();
  }

  void _paintClassicPiece(
    Canvas canvas,
    Paint fillPaint,
    Paint strokePaint,
    Paint detailPaint,
  ) {
    switch (kind) {
      case PieceKindDto.pawn:
        final body = Path()
          ..moveTo(27, 84)
          ..lineTo(73, 84)
          ..lineTo(70, 77)
          ..lineTo(30, 77)
          ..close()
          ..moveTo(33, 77)
          ..cubicTo(36, 65, 42, 57, 42, 47)
          ..lineTo(58, 47)
          ..cubicTo(58, 57, 64, 65, 67, 77)
          ..close();
        final collar = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTRB(37, 41, 63, 47),
              const Radius.circular(3),
            ),
          );
        final head = Path()
          ..addOval(Rect.fromCircle(center: const Offset(50, 29), radius: 13));
        _fillAndStrokeAll(canvas, [body, collar, head], fillPaint, strokePaint);
        canvas.drawLine(const Offset(34, 80.5), const Offset(66, 80.5), detailPaint);

      case PieceKindDto.rook:
        final base = _standardBasePath(24, 76, 85);
        final tower = Path()
          ..moveTo(31, 75)
          ..lineTo(35, 39)
          ..lineTo(30, 34)
          ..lineTo(30, 20)
          ..lineTo(38, 20)
          ..lineTo(38, 26)
          ..lineTo(46, 26)
          ..lineTo(46, 20)
          ..lineTo(54, 20)
          ..lineTo(54, 26)
          ..lineTo(62, 26)
          ..lineTo(62, 20)
          ..lineTo(70, 20)
          ..lineTo(70, 34)
          ..lineTo(65, 39)
          ..lineTo(69, 75)
          ..close();
        _fillAndStrokeAll(canvas, [tower, base], fillPaint, strokePaint);
        canvas.drawLine(const Offset(35, 39), const Offset(65, 39), detailPaint);
        canvas.drawLine(const Offset(31, 72), const Offset(69, 72), detailPaint);
        canvas.drawLine(const Offset(29, 80.5), const Offset(71, 80.5), detailPaint);

      case PieceKindDto.bishop:
        final base = _standardBasePath(23, 77, 85);
        final finial = Path()
          ..addOval(Rect.fromCircle(center: const Offset(50, 14.5), radius: 4.5));
        final body = Path()
          ..moveTo(32, 76)
          ..cubicTo(32, 64, 38, 56, 40, 48)
          ..cubicTo(35, 38, 37, 24, 50, 19)
          ..cubicTo(63, 24, 65, 38, 60, 48)
          ..cubicTo(62, 56, 68, 64, 68, 76)
          ..close();
        final collar = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTRB(36, 46, 64, 52),
              const Radius.circular(3),
            ),
          );
        _fillAndStrokeAll(
          canvas,
          [finial, body, collar, base],
          fillPaint,
          strokePaint,
        );
        // Classic mitre slash + cross accent
        canvas.drawLine(const Offset(45, 29), const Offset(56, 39), detailPaint);
        canvas.drawLine(const Offset(50, 26), const Offset(50, 35), detailPaint);
        canvas.drawLine(const Offset(45.5, 30.5), const Offset(54.5, 30.5), detailPaint);
        canvas.drawLine(const Offset(29, 81), const Offset(71, 81), detailPaint);

      case PieceKindDto.knight:
        final base = _standardBasePath(22, 77, 85);
        final horse = Path()
          ..moveTo(31, 77)
          ..lineTo(31, 68)
          ..cubicTo(31, 56, 40, 50, 44, 44)
          ..cubicTo(37, 45, 29, 49, 25, 47)
          ..cubicTo(20, 44, 21, 37, 25, 33)
          ..lineTo(34, 24)
          ..lineTo(36, 15)
          ..lineTo(44, 20)
          ..lineTo(50, 13)
          ..lineTo(54, 20)
          ..cubicTo(69, 24, 75, 42, 72, 77)
          ..close();
        _fillAndStrokeAll(canvas, [horse, base], fillPaint, strokePaint);
        // Eye, nostril, and mane arc
        canvas.drawCircle(
          const Offset(38, 28),
          2.0,
          Paint()..color = detailPaint.color,
        );
        canvas.drawArc(
          const Rect.fromLTRB(52, 27, 68, 70),
          -1.1,
          1.4,
          false,
          detailPaint,
        );
        canvas.drawLine(const Offset(29, 81), const Offset(71, 81), detailPaint);

      case PieceKindDto.queen:
        final base = _standardBasePath(21, 77, 85);
        final crown = Path()
          ..moveTo(30, 76)
          ..lineTo(20, 31)
          ..lineTo(36, 49)
          ..lineTo(35, 22)
          ..lineTo(46, 47)
          ..lineTo(50, 19)
          ..lineTo(54, 47)
          ..lineTo(65, 22)
          ..lineTo(64, 49)
          ..lineTo(80, 31)
          ..lineTo(70, 76)
          ..close();
        final tips = [
          const Offset(19, 27),
          const Offset(34.5, 18.5),
          const Offset(50, 15.5),
          const Offset(65.5, 18.5),
          const Offset(81, 27),
        ];
        final orbs = Path();
        for (final t in tips) {
          orbs.addOval(Rect.fromCircle(center: t, radius: 3.6));
        }
        _fillAndStrokeAll(canvas, [orbs, crown, base], fillPaint, strokePaint);
        canvas.drawArc(
          const Rect.fromLTRB(30, 64, 70, 74),
          math.pi,
          math.pi,
          false,
          detailPaint,
        );
        canvas.drawLine(const Offset(28, 81), const Offset(72, 81), detailPaint);

      case PieceKindDto.king:
        final base = _standardBasePath(21, 77, 85);
        final cross = Path()
          ..addRect(const Rect.fromLTRB(47.2, 9, 52.8, 25))
          ..addRect(const Rect.fromLTRB(42, 13.2, 58, 18.8));
        final crown = Path()
          ..moveTo(30, 76)
          ..lineTo(23, 47)
          ..cubicTo(19, 34, 34, 24, 50, 33)
          ..cubicTo(66, 24, 81, 34, 77, 47)
          ..lineTo(70, 76)
          ..close();
        final band = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTRB(28, 69, 72, 76),
              const Radius.circular(3),
            ),
          );
        _fillAndStrokeAll(
          canvas,
          [cross, crown, band, base],
          fillPaint,
          strokePaint,
        );
        canvas.drawLine(const Offset(50, 33), const Offset(50, 68), detailPaint);
        canvas.drawArc(
          const Rect.fromLTRB(29, 36, 50, 66),
          math.pi * 0.7,
          math.pi * 0.85,
          false,
          detailPaint,
        );
        canvas.drawArc(
          const Rect.fromLTRB(50, 36, 71, 66),
          -math.pi * 0.55,
          math.pi * 0.85,
          false,
          detailPaint,
        );
        canvas.drawLine(const Offset(28, 81), const Offset(72, 81), detailPaint);
    }
  }

  void _paintMinimalPiece(
    Canvas canvas,
    Paint fillPaint,
    Paint strokePaint,
    Paint detailPaint,
  ) {
    final base = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(24, 76, 76, 85),
          const Radius.circular(4),
        ),
      );
    switch (kind) {
      case PieceKindDto.pawn:
        final stem = Path()
          ..moveTo(35, 76)
          ..lineTo(43, 42)
          ..lineTo(57, 42)
          ..lineTo(65, 76)
          ..close();
        final head = Path()
          ..addOval(Rect.fromCircle(center: const Offset(50, 30), radius: 13));
        _fillAndStrokeAll(canvas, [stem, head, base], fillPaint, strokePaint);

      case PieceKindDto.rook:
        final tower = Path()
          ..moveTo(32, 76)
          ..lineTo(32, 22)
          ..lineTo(40, 22)
          ..lineTo(40, 30)
          ..lineTo(46, 30)
          ..lineTo(46, 22)
          ..lineTo(54, 22)
          ..lineTo(54, 30)
          ..lineTo(60, 30)
          ..lineTo(60, 22)
          ..lineTo(68, 22)
          ..lineTo(68, 76)
          ..close();
        _fillAndStrokeAll(canvas, [tower, base], fillPaint, strokePaint);

      case PieceKindDto.bishop:
        final dome = Path()
          ..moveTo(32, 76)
          ..lineTo(38, 42)
          ..quadraticBezierTo(50, 14, 62, 42)
          ..lineTo(68, 76)
          ..close();
        _fillAndStrokeAll(canvas, [dome, base], fillPaint, strokePaint);
        canvas.drawLine(const Offset(45, 31), const Offset(55, 41), detailPaint);

      case PieceKindDto.knight:
        final geoKnight = Path()
          ..moveTo(32, 76)
          ..lineTo(32, 56)
          ..lineTo(43, 43)
          ..lineTo(25, 45)
          ..lineTo(24, 35)
          ..lineTo(46, 16)
          ..lineTo(66, 24)
          ..lineTo(69, 76)
          ..close();
        _fillAndStrokeAll(canvas, [geoKnight, base], fillPaint, strokePaint);
        canvas.drawCircle(
          const Offset(41, 29),
          2.2,
          Paint()..color = detailPaint.color,
        );

      case PieceKindDto.queen:
        final geoQueen = Path()
          ..moveTo(30, 76)
          ..lineTo(22, 26)
          ..lineTo(39, 44)
          ..lineTo(50, 18)
          ..lineTo(61, 44)
          ..lineTo(78, 26)
          ..lineTo(70, 76)
          ..close();
        _fillAndStrokeAll(canvas, [geoQueen, base], fillPaint, strokePaint);

      case PieceKindDto.king:
        final cross = Path()
          ..addRect(const Rect.fromLTRB(47.5, 10, 52.5, 26))
          ..addRect(const Rect.fromLTRB(42, 14.5, 58, 19.5));
        final shield = Path()
          ..moveTo(30, 76)
          ..lineTo(26, 36)
          ..lineTo(50, 27)
          ..lineTo(74, 36)
          ..lineTo(70, 76)
          ..close();
        _fillAndStrokeAll(canvas, [cross, shield, base], fillPaint, strokePaint);
        canvas.drawLine(const Offset(50, 33), const Offset(50, 70), detailPaint);
    }
  }

  /// Sleek sculptural Modern Neo silhouettes (`12.2.1`) with bold geometric
  /// silhouettes, soft chamfers, and high-visibility inner detail arcs.
  void _paintModernNeoPiece(
    Canvas canvas,
    Paint fillPaint,
    Paint strokePaint,
    Paint detailPaint,
  ) {
    final Path base = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(24, 75, 76, 85),
          const Radius.circular(5),
        ),
      );
    switch (kind) {
      case PieceKindDto.pawn:
        final Path body = Path()
          ..moveTo(32, 75)
          ..quadraticBezierTo(38, 56, 42, 46)
          ..lineTo(58, 46)
          ..quadraticBezierTo(62, 56, 68, 75)
          ..close();
        final Path orb = Path()
          ..addOval(Rect.fromCircle(center: const Offset(50, 31), radius: 14));
        _fillAndStrokeAll(canvas, [body, orb, base], fillPaint, strokePaint);
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(50, 31), radius: 9),
          3.4,
          1.6,
          false,
          detailPaint,
        );

      case PieceKindDto.rook:
        final Path tower = Path()
          ..addRRect(
            RRect.fromRectAndCorners(
              const Rect.fromLTRB(32, 34, 68, 75),
              topLeft: const Radius.circular(3),
              topRight: const Radius.circular(3),
            ),
          );
        final Path parapet = Path()
          ..moveTo(28, 34)
          ..lineTo(28, 19)
          ..lineTo(39, 19)
          ..lineTo(39, 25)
          ..lineTo(46, 25)
          ..lineTo(46, 19)
          ..lineTo(54, 19)
          ..lineTo(54, 25)
          ..lineTo(61, 25)
          ..lineTo(61, 19)
          ..lineTo(72, 19)
          ..lineTo(72, 34)
          ..close();
        _fillAndStrokeAll(canvas, [tower, parapet, base], fillPaint, strokePaint);
        canvas.drawLine(const Offset(36, 41), const Offset(64, 41), detailPaint);

      case PieceKindDto.bishop:
        final Path body = Path()
          ..moveTo(31, 75)
          ..quadraticBezierTo(32, 42, 50, 18)
          ..quadraticBezierTo(68, 42, 69, 75)
          ..close();
        final Path finial = Path()
          ..addOval(Rect.fromCircle(center: const Offset(50, 14), radius: 5));
        _fillAndStrokeAll(canvas, [finial, body, base], fillPaint, strokePaint);
        canvas.drawLine(const Offset(43, 33), const Offset(57, 45), detailPaint);

      case PieceKindDto.knight:
        final Path silhouette = Path()
          ..moveTo(30, 75)
          ..cubicTo(30, 52, 41, 48, 45, 42)
          ..lineTo(24, 46)
          ..quadraticBezierTo(21, 34, 38, 22)
          ..quadraticBezierTo(47, 13, 55, 16)
          ..cubicTo(71, 23, 73, 48, 70, 75)
          ..close();
        _fillAndStrokeAll(canvas, [silhouette, base], fillPaint, strokePaint);
        canvas.drawCircle(
          const Offset(42, 30),
          2.6,
          Paint()..color = detailPaint.color,
        );

      case PieceKindDto.queen:
        final Path body = Path()
          ..moveTo(29, 75)
          ..lineTo(21, 30)
          ..lineTo(38, 46)
          ..lineTo(50, 19)
          ..lineTo(62, 46)
          ..lineTo(79, 30)
          ..lineTo(71, 75)
          ..close();
        final List<Path> jewels = <Path>[
          for (final Offset o in const <Offset>[
            Offset(21, 26),
            Offset(50, 15),
            Offset(79, 26),
          ])
            (Path()..addOval(Rect.fromCircle(center: o, radius: 4))),
        ];
        _fillAndStrokeAll(canvas, [body, ...jewels, base], fillPaint, strokePaint);
        canvas.drawLine(const Offset(34, 66), const Offset(66, 66), detailPaint);

      case PieceKindDto.king:
        final Path body = Path()
          ..moveTo(29, 75)
          ..lineTo(24, 38)
          ..quadraticBezierTo(50, 26, 76, 38)
          ..lineTo(71, 75)
          ..close();
        final Path cross = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTRB(47.5, 10, 52.5, 29),
              const Radius.circular(2),
            ),
          )
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTRB(41, 15, 59, 20),
              const Radius.circular(2),
            ),
          );
        _fillAndStrokeAll(canvas, [cross, body, base], fillPaint, strokePaint);
        canvas.drawLine(const Offset(34, 66), const Offset(66, 66), detailPaint);
    }
  }

  /// Adds bold weighted base double-ring accents distinguishing Tournament Club
  /// from Classic Staunton (`12.2.1`).
  void _paintTournamentClubAccents(Canvas canvas, Paint detailPaint) {
    final Paint boldAccent = Paint()
      ..color = detailPaint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (detailPaint.strokeWidth * 1.25).clamp(1.6, 3.8)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawLine(const Offset(28, 79.5), const Offset(72, 79.5), boldAccent);
    canvas.drawCircle(
      const Offset(50, 63),
      3.0,
      Paint()..color = detailPaint.color.withValues(alpha: 0.55),
    );
  }

  static Path _standardBasePath(double left, double top, double bottom) {
    final right = 100.0 - left;
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, top, right, bottom),
          const Radius.circular(3.5),
        ),
      );
  }

  static void _fillAndStrokeAll(
    Canvas canvas,
    List<Path> paths,
    Paint fillPaint,
    Paint strokePaint,
  ) {
    for (final p in paths) {
      canvas.drawPath(p, fillPaint);
      canvas.drawPath(p, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant VectorPiecePainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.color != color ||
        oldDelegate.theme != theme ||
        oldDelegate.style != style;
  }
}

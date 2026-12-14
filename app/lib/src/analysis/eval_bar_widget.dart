import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import '../engine/engine_models.dart';

/// Formats a White-relative engine score (`+0.35`, `-1.40`, `M3`, `-M2`).
String formatNormalizedScore(NormalizedScoreDto score) {
  return switch (score) {
    CentipawnScoreDto(:final value) => _formatCp(value),
    MateInScoreDto(:final moves) => moves > 0 ? 'M$moves' : '-M${moves.abs()}',
  };
}

String _formatCp(int cp) {
  final double pawns = cp / 100.0;
  final String absStr = pawns.abs().toStringAsFixed(2);
  if (cp > 0) return '+$absStr';
  if (cp < 0) return '-$absStr';
  return '0.00';
}

/// Converts a White-relative score to White win probability in `[0.04, 0.96]`
/// (clamped for smooth eval bar visuals, `1.0` / `0.0` on forced mate), using
/// the calibrated logistic curve from `ENGINE_INTEGRATION.md` §6.
double whiteAdvantageFraction(NormalizedScoreDto? score) {
  if (score == null) return 0.5;
  return switch (score) {
    MateInScoreDto(:final moves) => moves >= 0 ? 1.0 : 0.0,
    CentipawnScoreDto(:final value) =>
      (1.0 / (1.0 + math.exp(-0.00368208 * value))).clamp(0.04, 0.96),
  };
}

/// Smooth vertical or horizontal evaluation bar grounded strictly in genuine
/// Stockfish [`EngineEvaluationDto`] outputs (`ENGINE_INTEGRATION.md` §1 & §4).
///
/// Displays neutral `0.5` with `"N/A"` when the engine is unavailable—never
/// fabricates evaluation bars or scores.
class EvalBarWidget extends StatelessWidget {
  const EvalBarWidget({
    super.key,
    required this.evaluation,
    required this.status,
    required this.theme,
    this.flipped = false,
    this.horizontal = false,
  });

  final EngineEvaluationDto? evaluation;
  final EngineStatusReportDto status;
  final StudioBoardTheme theme;
  final bool flipped;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final PvLineDto? topLine =
        evaluation != null && evaluation!.lines.isNotEmpty
            ? evaluation!.lines.first
            : null;
    final NormalizedScoreDto? score = topLine?.score;
    final bool hasGenuineEval = score != null;
    final double whiteFraction = whiteAdvantageFraction(score);
    final String label = hasGenuineEval
        ? formatNormalizedScore(score)
        : (status.isReadyOrSearching ? '...' : 'N/A');

    final Color whiteColor = const Color(0xFFF3F4F6);
    final Color blackColor = const Color(0xFF1F2937);

    final String semanticsText = hasGenuineEval
        ? 'Evaluation $label at depth ${evaluation!.depth}'
        : 'Engine unavailable, no evaluation';

    return Semantics(
      label: semanticsText,
      child: Tooltip(
        message: hasGenuineEval
            ? '$label (Depth ${evaluation!.depth}, ${evaluation!.nodes} nodes)'
            : 'Engine Unavailable — connect Stockfish in Engine Manager for UCI eval',
        child: Container(
          key: const ValueKey<String>('eval_bar_widget'),
          width: horizontal ? double.infinity : 28,
          height: horizontal ? 24 : double.infinity,
          decoration: BoxDecoration(
            color: blackColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: theme.panelText.withValues(alpha: 0.25),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: horizontal
              ? _buildHorizontal(whiteFraction, label, whiteColor, blackColor, hasGenuineEval)
              : _buildVertical(whiteFraction, label, whiteColor, blackColor, hasGenuineEval),
        ),
      ),
    );
  }

  Widget _buildVertical(
    double whiteFraction,
    String label,
    Color whiteColor,
    Color blackColor,
    bool hasGenuineEval,
  ) {
    // Unflipped: White at bottom; Flipped: White at top.
    final Alignment align =
        flipped ? Alignment.topCenter : Alignment.bottomCenter;
    final Color textColor =
        whiteFraction >= 0.5 ? blackColor : whiteColor;

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Opacity(
            opacity: hasGenuineEval ? 1.0 : 0.45,
            child: Align(
              alignment: align,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                heightFactor: whiteFraction,
                widthFactor: 1.0,
                child: ColoredBox(color: whiteColor),
              ),
            ),
          ),
        ),
        Align(
          alignment: whiteFraction >= 0.5
              ? (flipped ? Alignment.topCenter : Alignment.bottomCenter)
              : (flipped ? Alignment.bottomCenter : Alignment.topCenter),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 1),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: hasGenuineEval ? textColor : whiteColor,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHorizontal(
    double whiteFraction,
    String label,
    Color whiteColor,
    Color blackColor,
    bool hasGenuineEval,
  ) {
    final Alignment align =
        flipped ? Alignment.centerRight : Alignment.centerLeft;
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Opacity(
            opacity: hasGenuineEval ? 1.0 : 0.45,
            child: Align(
              alignment: align,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                widthFactor: whiteFraction,
                heightFactor: 1.0,
                child: ColoredBox(color: whiteColor),
              ),
            ),
          ),
        ),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: blackColor.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

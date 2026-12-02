import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import 'post_game_review_controller.dart';
import 'review_models.dart';

/// Post-Game Review, Move Classification, Accuracy%, Mistake DNA, and Critical
/// Moment Walkthrough panel (`ROADMAP.md` Subphase 8.2).
class PostGameReviewPanel extends StatelessWidget {
  const PostGameReviewPanel({
    super.key,
    required this.controller,
    required this.theme,
    required this.onClose,
  });

  final PostGameReviewController controller;
  final StudioBoardTheme theme;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final PostGameReviewReportDto? report = controller.report;
        final ReviewedPlySummaryDto? activeCritical =
            controller.currentCriticalMoment;

        return Column(
          key: const ValueKey<String>('post_game_review_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Post-Game Review',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: theme.panelText,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey<String>('review_close_button'),
                  onPressed: onClose,
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Back'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                FilledButton.icon(
                  key: const ValueKey<String>('review_run_button'),
                  onPressed: controller.isAnalyzing
                      ? null
                      : () => controller.runReview(),
                  icon: const Icon(Icons.analytics_outlined, size: 16),
                  label: Text(
                    controller.isAnalyzing ? 'Analyzing...' : 'Run Review',
                  ),
                ),
                if (report != null)
                  Container(
                    key: const ValueKey<String>('review_provenance_badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: report.isEngineGrounded
                          ? scheme.primaryContainer
                          : scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      report.isEngineGrounded
                          ? 'Engine Grounded (${report.engineName ?? 'UCI'})'
                          : 'Structural Facts Only (Engine Offline)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: report.isEngineGrounded
                            ? scheme.onPrimaryContainer
                            : scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
            if (controller.isAnalyzing) ...<Widget>[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                key: const ValueKey<String>('review_progress_bar'),
                value: controller.totalFens > 0 ? controller.progress : null,
              ),
              if (controller.totalFens > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Evaluating position ${controller.completedFens}/${controller.totalFens}...',
                    style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                  ),
                ),
            ],
            if (controller.errorMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                controller.errorMessage!,
                key: const ValueKey<String>('review_error_text'),
                style: TextStyle(fontSize: 12, color: scheme.error),
              ),
            ],
            if (report == null && !controller.isAnalyzing) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'Analyze the active game line for White & Black Accuracy%, move classifications, Critical Moment Walkthrough, and Mistake DNA.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ] else if (report != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                report.summary,
                key: const ValueKey<String>('review_summary_text'),
                style: TextStyle(fontSize: 12, color: theme.panelText),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _SideAccuracyCard(
                      key: const ValueKey<String>('review_white_accuracy_card'),
                      title: 'White',
                      stats: report.white,
                      scheme: scheme,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SideAccuracyCard(
                      key: const ValueKey<String>('review_black_accuracy_card'),
                      title: 'Black',
                      stats: report.black,
                      scheme: scheme,
                    ),
                  ),
                ],
              ),
              if (report.mistakeDna.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  'Mistake DNA',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: theme.panelText,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  key: const ValueKey<String>('review_mistake_dna_chips'),
                  spacing: 6,
                  runSpacing: 4,
                  children: report.mistakeDna
                      .map(
                        (MistakeDnaPatternDto bucket) => Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${bucket.patternKey}: ${bucket.occurrences}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
              const SizedBox(height: 10),
              _buildCriticalMomentCard(context, scheme, activeCritical),
              const SizedBox(height: 10),
              Text(
                'Move-by-Move Breakdown (${report.plies.length} plies)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: theme.panelText,
                ),
              ),
              const SizedBox(height: 6),
              if (report.plies.isEmpty)
                Text(
                  'Play or load moves first to generate a move-by-move review.',
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: report.plies.length,
                    separatorBuilder: (BuildContext _, int _) =>
                        const SizedBox(height: 4),
                    itemBuilder: (BuildContext context, int index) {
                      final ReviewedPlySummaryDto ply = report.plies[index];
                      final bool selected = controller.selectedPly == ply.ply;
                      return _ReviewedPlyTile(
                        ply: ply,
                        selected: selected,
                        scheme: scheme,
                        onTap: () => controller.jumpToReviewedPly(ply),
                      );
                    },
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildCriticalMomentCard(
    BuildContext context,
    ColorScheme scheme,
    ReviewedPlySummaryDto? critical,
  ) {
    final List<ReviewedPlySummaryDto> moments = controller.criticalMoments;
    return Container(
      key: const ValueKey<String>('review_critical_walkthrough_card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  moments.isEmpty
                      ? 'Critical Moments (0)'
                      : 'Critical Moment ${controller.criticalIndex + 1} of ${moments.length}',
                  key: const ValueKey<String>('review_critical_counter_label'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey<String>('review_critical_prev_button'),
                tooltip: 'Previous Critical Moment',
                visualDensity: VisualDensity.compact,
                onPressed: controller.canStepPreviousCritical
                    ? controller.previousCriticalMoment
                    : null,
                icon: const Icon(Icons.chevron_left, size: 18),
              ),
              IconButton(
                key: const ValueKey<String>('review_critical_next_button'),
                tooltip: 'Next Critical Moment',
                visualDensity: VisualDensity.compact,
                onPressed: controller.canStepNextCritical
                    ? controller.nextCriticalMoment
                    : null,
                icon: const Icon(Icons.chevron_right, size: 18),
              ),
            ],
          ),
          if (critical == null)
            Text(
              'No high-swing turning points flagged yet.',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            )
          else ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '${critical.moveNumberLabel} — ${critical.classification.label}'
              '${critical.specialTag != ReviewedSpecialTagDto.none ? ' (${critical.specialTag.label})' : ''}',
              key: const ValueKey<String>('review_critical_headline'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            if (critical.criticalReason != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                critical.criticalReason!,
                key: const ValueKey<String>('review_critical_reason'),
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                OutlinedButton(
                  key: const ValueKey<String>('review_jump_played_button'),
                  onPressed: () =>
                      controller.jumpToReviewedPly(critical, beforeMove: false),
                  child: const Text('Inspect Played'),
                ),
                OutlinedButton(
                  key: const ValueKey<String>('review_jump_before_button'),
                  onPressed: () =>
                      controller.jumpToReviewedPly(critical, beforeMove: true),
                  child: const Text('Inspect Before'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SideAccuracyCard extends StatelessWidget {
  const _SideAccuracyCard({
    super.key,
    required this.title,
    required this.stats,
    required this.scheme,
  });

  final String title;
  final SideReviewStatsDto stats;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final String accText = stats.accuracyPct == null
        ? 'Unreviewed'
        : '${stats.accuracyPct!.toStringAsFixed(1)}%';
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '$title Accuracy',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            accText,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Best ${stats.bestCount} · Mist ${stats.mistakeCount} · Blund ${stats.blunderCount}',
            style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _ReviewedPlyTile extends StatelessWidget {
  const _ReviewedPlyTile({
    required this.ply,
    required this.selected,
    required this.scheme,
    required this.onTap,
  });

  final ReviewedPlySummaryDto ply;
  final bool selected;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color badgeColor = _classificationColor(ply.classification, scheme);
    return InkWell(
      key: ValueKey<String>('review_ply_row_${ply.ply}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer.withValues(alpha: 0.45)
              : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                ply.moveNumberLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (ply.specialTag != ReviewedSpecialTagDto.none) ...<Widget>[
              Text(
                ply.specialTag.label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: scheme.error,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                ply.classification.label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: badgeColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _classificationColor(
    ReviewedMoveClassificationDto classification,
    ColorScheme scheme,
  ) {
    return switch (classification) {
      ReviewedMoveClassificationDto.best => Colors.green.shade700,
      ReviewedMoveClassificationDto.excellent => Colors.teal.shade700,
      ReviewedMoveClassificationDto.good => scheme.primary,
      ReviewedMoveClassificationDto.inaccuracy => Colors.amber.shade800,
      ReviewedMoveClassificationDto.mistake => Colors.deepOrange.shade700,
      ReviewedMoveClassificationDto.blunder => scheme.error,
      ReviewedMoveClassificationDto.unreviewed => scheme.outline,
    };
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import '../curriculum/curriculum_models.dart';
import 'adaptive_models.dart';
import 'adaptive_training_controller.dart';
import 'timed_tactical_panel.dart';

enum _AdaptiveSubTab {
  queue,
  timedTactics,
  analytics,
}

/// Stage 10.2 Adaptive Training Queue, Subphase 15.1.2 Timed Tactical Modes
/// (Puzzle Rush / Survival), Weakness Detection & Progress Analytics Dashboard.
class AdaptiveAnalyticsPanel extends StatefulWidget {
  const AdaptiveAnalyticsPanel({
    super.key,
    required this.controller,
    required this.theme,
    this.onLoadCardFen,
    this.onPresentationChanged,
    this.onClose,
  });

  final AdaptiveTrainingController controller;
  final StudioBoardTheme theme;
  final Future<void> Function(String fen)? onLoadCardFen;
  final ValueChanged<LessonBoardPresentation?>? onPresentationChanged;
  final VoidCallback? onClose;

  @override
  State<AdaptiveAnalyticsPanel> createState() => _AdaptiveAnalyticsPanelState();
}

class _AdaptiveAnalyticsPanelState extends State<AdaptiveAnalyticsPanel> {
  _AdaptiveSubTab _subTab = _AdaptiveSubTab.queue;

  Future<void> _handleLoadCard(AdaptiveQueueItemDto item) async {
    final AdaptiveStudyCardSpec? spec =
        widget.controller.specForCard(item.cardId);
    if (spec == null) return;
    final Future<void> Function(String fen)? cb = widget.onLoadCardFen;
    if (cb != null) {
      await cb(spec.fen);
    } else {
      await widget.controller.loadCardPositionToBoard(item.cardId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme theme = widget.theme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color mutedText = theme.panelText.withValues(alpha: 0.72);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, _) {
        final String? err = widget.controller.errorMessage;
        final String? status = widget.controller.statusMessage;
        return Column(
          key: const ValueKey<String>('adaptive_analytics_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Adaptive Queue & Analytics',
                    style: TextStyle(
                      color: theme.panelText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.controller.isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                if (widget.onClose != null)
                  IconButton(
                    key: const ValueKey<String>('adaptive_panel_close_button'),
                    onPressed: widget.onClose,
                    icon: Icon(Icons.close, color: mutedText),
                    tooltip: 'Close Adaptive Dashboard',
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                ChoiceChip(
                  key: const ValueKey<String>('adaptive_tab_queue'),
                  label: Text(
                    'Training Queue (${widget.controller.queue.length})',
                  ),
                  selected: _subTab == _AdaptiveSubTab.queue,
                  onSelected: (_) {
                    widget.onPresentationChanged?.call(null);
                    setState(() => _subTab = _AdaptiveSubTab.queue);
                  },
                ),
                ChoiceChip(
                  key: const ValueKey<String>('adaptive_tab_timed_tactics'),
                  avatar: const Icon(Icons.bolt_rounded, size: 15),
                  label: const Text('Puzzle Rush / Survival'),
                  selected: _subTab == _AdaptiveSubTab.timedTactics,
                  onSelected: (_) => setState(() {
                    _subTab = _AdaptiveSubTab.timedTactics;
                  }),
                ),
                ChoiceChip(
                  key: const ValueKey<String>('adaptive_tab_analytics'),
                  label: const Text('Mistake DNA & Stats'),
                  selected: _subTab == _AdaptiveSubTab.analytics,
                  onSelected: (_) {
                    widget.onPresentationChanged?.call(null);
                    setState(() => _subTab = _AdaptiveSubTab.analytics);
                  },
                ),
                OutlinedButton.icon(
                  key: const ValueKey<String>('adaptive_advance_day_button'),
                  onPressed: () => unawaited(widget.controller.advanceDay(1)),
                  icon: const Icon(Icons.fast_forward_outlined, size: 16),
                  label: Text('Day ${widget.controller.currentDay} (+1d)'),
                ),
              ],
            ),
            if (err != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey<String>('adaptive_error_banner'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
                ),
                child: Text(
                  err,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ),
            ] else if (status != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey<String>('adaptive_status_banner'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  status,
                  style: TextStyle(color: theme.panelText, fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 10),
            switch (_subTab) {
              _AdaptiveSubTab.queue => _buildQueueTab(theme, mutedText, scheme),
              _AdaptiveSubTab.timedTactics => TimedTacticalPanel(
                controller: widget.controller,
                theme: theme,
                onPresentationChanged: widget.onPresentationChanged,
                onViewMistakeDna: () => setState(() {
                  _subTab = _AdaptiveSubTab.analytics;
                }),
              ),
              _AdaptiveSubTab.analytics =>
                _buildAnalyticsTab(theme, mutedText, scheme),
            },
          ],
        );
      },
    );
  }

  Widget _buildQueueTab(
    StudioBoardTheme theme,
    Color mutedText,
    ColorScheme scheme,
  ) {
    final List<AdaptiveQueueItemDto> queue = widget.controller.queue;
    if (queue.isEmpty) {
      return Text(
        'Adaptive queue empty — initialize study telemetry or advance day.',
        style: TextStyle(color: mutedText, fontSize: 12.5),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < queue.length; i++)
          _buildQueueCard(theme, mutedText, scheme, i, queue[i]),
      ],
    );
  }

  Widget _buildQueueCard(
    StudioBoardTheme theme,
    Color mutedText,
    ColorScheme scheme,
    int index,
    AdaptiveQueueItemDto item,
  ) {
    final AdaptiveStudyCardSpec? spec =
        widget.controller.specForCard(item.cardId);
    final FsrsCardStateDto? card = widget.controller.cardById(item.cardId);
    final bool overdue = item.overdueDays >= 0;

    return Container(
      key: ValueKey<String>('adaptive_queue_card_$index'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.panelSurface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: (overdue ? scheme.primary : mutedText).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  spec?.title ?? item.cardId,
                  style: TextStyle(
                    color: theme.panelText,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: (overdue ? Colors.orange : scheme.primary)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Priority ${item.priorityScore.toStringAsFixed(1)}',
                  style: TextStyle(
                    color: theme.panelText,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (spec != null) ...<Widget>[
            const SizedBox(height: 3),
            Text(
              spec.prompt,
              style: TextStyle(color: mutedText, fontSize: 11.5),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            'Motif: ${item.topicTag}  |  Due day ${item.dueDay}  |  '
            'R=${(item.retrievability * 100).toStringAsFixed(0)}%  |  '
            'DNA=${item.dnaBoost.toStringAsFixed(1)}'
            '${card != null ? '  |  S=${card.stability.toStringAsFixed(1)}d' : ''}',
            style: TextStyle(color: mutedText, fontSize: 11),
          ),
          const SizedBox(height: 3),
          Text(
            item.reason,
            style: TextStyle(color: theme.panelText, fontSize: 11.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              if (spec != null)
                OutlinedButton.icon(
                  key: ValueKey<String>('adaptive_load_card_$index'),
                  onPressed: () => unawaited(_handleLoadCard(item)),
                  icon: const Icon(Icons.play_arrow_outlined, size: 16),
                  label: const Text('Load Position'),
                ),
              _rateButton(
                keyName: 'fsrs_rate_again_$index',
                label: 'Again',
                color: Colors.redAccent,
                onTap: () => unawaited(
                  widget.controller.submitCardReview(
                    item.cardId,
                    FsrsRatingDto.again,
                  ),
                ),
              ),
              _rateButton(
                keyName: 'fsrs_rate_hard_$index',
                label: 'Hard',
                color: Colors.orange,
                onTap: () => unawaited(
                  widget.controller.submitCardReview(
                    item.cardId,
                    FsrsRatingDto.hard,
                  ),
                ),
              ),
              _rateButton(
                keyName: 'fsrs_rate_good_$index',
                label: 'Good',
                color: Colors.green,
                onTap: () => unawaited(
                  widget.controller.submitCardReview(
                    item.cardId,
                    FsrsRatingDto.good,
                  ),
                ),
              ),
              _rateButton(
                keyName: 'fsrs_rate_easy_$index',
                label: 'Easy',
                color: scheme.primary,
                onTap: () => unawaited(
                  widget.controller.submitCardReview(
                    item.cardId,
                    FsrsRatingDto.easy,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _rateButton({
    required String keyName,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return OutlinedButton(
      key: ValueKey<String>(keyName),
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.55)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: const Size(0, 32),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11.5)),
    );
  }

  Widget _buildAnalyticsTab(
    StudioBoardTheme theme,
    Color mutedText,
    ColorScheme scheme,
  ) {
    final MistakeDnaProfileDto? profile = widget.controller.profile;
    if (profile == null) {
      return Text(
        'No Mistake DNA telemetry computed yet.',
        style: TextStyle(color: mutedText, fontSize: 12.5),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: const ValueKey<String>('adaptive_dna_summary_card'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: theme.panelSurface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: mutedText.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Progress & Mistake DNA (${profile.totalEvents} events)',
                style: TextStyle(
                  color: theme.panelText,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Accuracy: ${profile.overallAccuracyPct.toStringAsFixed(1)}%  |  '
                'Avg Time: ${(profile.meanSolveTimeMs / 1000.0).toStringAsFixed(1)}s  |  '
                'Hint Reliance: ${profile.hintReliancePct.toStringAsFixed(1)}%',
                style: TextStyle(color: mutedText, fontSize: 12),
              ),
              if (profile.dominantWeaknessMotif != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  'Top Weakness: ${profile.dominantWeaknessMotif}'
                  '${profile.dominantWeaknessPhase != null ? ' (${profile.dominantWeaknessPhase!.wireValue})' : ''}',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                profile.summary,
                style: TextStyle(color: theme.panelText, fontSize: 12),
              ),
            ],
          ),
        ),
        if (profile.byPhase.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'Weakness Profile by Game Phase',
            style: TextStyle(
              color: theme.panelText,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          for (final MistakeDnaAxisStatsDto phase in profile.byPhase)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                key: ValueKey<String>('adaptive_phase_bar_${phase.axisKey}'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${phase.axisKey.toUpperCase()} (${phase.attempts} attempts, ${phase.errors} err)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.panelText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Score ${phase.weaknessScore.toStringAsFixed(1)}',
                        style: TextStyle(color: mutedText, fontSize: 11.5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  LinearProgressIndicator(
                    value: (phase.weaknessScore / 100.0).clamp(0.0, 1.0),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 6),
        Text(
          'Ranked Motif Weaknesses & Coaching Focus',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        for (int i = 0; i < profile.topWeaknesses.length; i++)
          _buildWeaknessRow(theme, mutedText, i, profile.topWeaknesses[i]),
      ],
    );
  }

  Widget _buildWeaknessRow(
    StudioBoardTheme theme,
    Color mutedText,
    int index,
    MistakeDnaAxisStatsDto axis,
  ) {
    return Container(
      key: ValueKey<String>('adaptive_weakness_row_$index'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.panelSurface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: mutedText.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  axis.axisKey,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.panelText,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Weakness ${axis.weaknessScore.toStringAsFixed(1)} • ${axis.errorRatePct.toStringAsFixed(0)}% err',
                style: TextStyle(color: mutedText, fontSize: 11.5),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            axis.recommendedFocus,
            style: TextStyle(color: theme.panelText, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../board/board_arrows.dart';
import '../board/board_theme.dart';
import '../engine/engine_controller.dart';
import '../engine/engine_models.dart';
import 'eval_bar_widget.dart';

/// Multi-PV candidate lines, finite-depth honesty badges, arrow layer toggles,
/// and threat indicator panel (`ROADMAP.md` Subphase 3.2, `ENGINE_INTEGRATION.md`).
class AnalysisPanelWidget extends StatelessWidget {
  const AnalysisPanelWidget({
    super.key,
    required this.engineController,
    required this.theme,
    required this.onConnectRequested,
    this.onOpenEngineManager,
    this.onPreviewLine,
  });

  final EngineController engineController;
  final StudioBoardTheme theme;
  final VoidCallback onConnectRequested;
  final VoidCallback? onOpenEngineManager;
  final ValueChanged<PvLineDto>? onPreviewLine;

  @override
  Widget build(BuildContext context) {
    final EngineStatusReportDto status = engineController.status;
    final EngineEvaluationDto? eval = engineController.latestEvaluation;
    final EngineEvaluationDto? threatEval = engineController.threatEvaluation;
    final bool available = engineController.isAvailable;

    return Column(
      key: const ValueKey<String>('analysis_panel_root'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Container(
                key: const ValueKey<String>('engine_honesty_badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: theme.workspaceBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: available
                        ? theme.previewBorder
                        : theme.panelText.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      available
                          ? (status.engineName ?? 'UCI Engine Ready')
                          : 'Engine Unavailable',
                      style: TextStyle(
                        color: theme.panelText,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      available
                          ? (eval != null
                              ? 'Finite search • Depth ${eval.depth} • ${eval.nodes} nodes • ${eval.timeMs} ms'
                              : 'Ready • Awaiting search')
                          : (engineController.unavailableReason ??
                              'Stockfish binary/worker not connected.'),
                      style: TextStyle(
                        color: theme.panelText.withValues(alpha: 0.78),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!available) ...<Widget>[
              const SizedBox(width: 8),
              OutlinedButton(
                key: const ValueKey<String>('connect_engine_button'),
                onPressed: onConnectRequested,
                child: const Text('Connect'),
              ),
            ],
            if (onOpenEngineManager != null) ...<Widget>[
              const SizedBox(width: 6),
              IconButton(
                key: const ValueKey<String>(
                  'open_engine_manager_analysis_button',
                ),
                tooltip: 'Engine Manager & Diagnostics',
                onPressed: onOpenEngineManager,
                icon: Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: theme.panelText,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Arrow Layers',
          style: TextStyle(
            color: theme.panelText,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: BoardArrowLayer.values.map((BoardArrowLayer layer) {
            final bool enabled = engineController.enabledArrowLayers.contains(
              layer,
            );
            return FilterChip(
              key: ValueKey<String>('arrow_layer_${layer.name}'),
              label: Text(
                layer == BoardArrowLayer.threat
                    ? '${layer.label} (Dashed)'
                    : layer.label,
              ),
              selected: enabled,
              selectedColor: theme.previewBorder.withValues(alpha: 0.22),
              labelStyle: TextStyle(color: theme.panelText, fontSize: 12),
              backgroundColor: theme.workspaceBackground,
              onSelected: (_) => engineController.toggleArrowLayer(layer),
            );
          }).toList(),
        ),
        if (engineController.enabledArrowLayers.contains(
              BoardArrowLayer.threat,
            ) &&
            threatEval != null &&
            threatEval.lines.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey<String>('threat_badge_card'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: theme.checkRing.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: theme.checkRing.withValues(alpha: 0.55),
              ),
            ),
            child: Text(
              'Threat (if side-to-move passes): '
              '${threatEval.lines.first.sanMoves.isNotEmpty ? threatEval.lines.first.sanMoves.first : threatEval.lines.first.uciMoves.first} '
              '(Depth ${threatEval.depth})',
              style: TextStyle(
                color: theme.panelText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              'Multi-PV:',
              style: TextStyle(
                color: theme.panelText,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            for (final int count in <int>[1, 3, 5])
              ChoiceChip(
                key: ValueKey<String>('multipv_count_$count'),
                label: Text('$count'),
                selected: engineController.multiPvCount == count,
                labelStyle: TextStyle(color: theme.panelText, fontSize: 11),
                onSelected: (_) => engineController.setMultiPvCount(count),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (eval == null || eval.lines.isEmpty)
          Text(
            available
                ? 'Waiting for genuine engine principal variations...'
                : 'No live evaluation lines while engine is unavailable.',
            style: TextStyle(
              color: theme.panelText.withValues(alpha: 0.72),
              fontSize: 12,
            ),
          )
        else
          Column(
            children: eval.lines.map((PvLineDto line) {
              final String scoreText = formatNormalizedScore(line.score);
              final String sanPreview = line.sanMoves.take(6).join(' ');
              final String moveDisplay = sanPreview.isNotEmpty
                  ? sanPreview
                  : line.uciMoves.take(6).join(' ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  key: ValueKey<String>('multipv_line_${line.multipv}'),
                  onTap: onPreviewLine == null
                      ? null
                      : () => onPreviewLine!(line),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.workspaceBackground,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: theme.panelText.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.previewBorder.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '#${line.multipv} $scoreText',
                            style: TextStyle(
                              color: theme.panelText,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            moveDisplay,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.panelText,
                              fontSize: 12,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

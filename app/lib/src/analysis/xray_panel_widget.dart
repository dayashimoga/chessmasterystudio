import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../board/board_heatmap.dart';
import '../board/board_theme.dart';
import 'xray_models.dart';

/// Displays pure-Rust `analysis_core` structural detectors, board heatmap mode
/// toggles, tactical motifs (with tap-to-highlight board squares), SEE exchange
/// consequences, pawn structure, king safety, and piece mobility.
class XRayPanelWidget extends StatelessWidget {
  const XRayPanelWidget({
    super.key,
    required this.report,
    required this.heatmapMode,
    required this.onHeatmapModeChanged,
    required this.highlightedSquares,
    required this.onHighlightSquares,
    required this.theme,
    this.isLoading = false,
  });

  final PositionXRayReportDto? report;
  final HeatmapMode heatmapMode;
  final ValueChanged<HeatmapMode> onHeatmapModeChanged;
  final Set<String> highlightedSquares;
  final ValueChanged<Set<String>> onHighlightSquares;
  final StudioBoardTheme theme;
  final bool isLoading;

  void _toggleHighlightSet(Set<String> squares) {
    if (setEquals(highlightedSquares, squares)) {
      onHighlightSquares(const <String>{});
    } else {
      onHighlightSquares(squares);
    }
  }

  String _formatBalancePawns(int cp) {
    if (cp == 0) return '0.0';
    final String sign = cp > 0 ? '+' : '-';
    final double pawns = cp.abs() / 100.0;
    return '$sign${pawns.toStringAsFixed(pawns % 1 == 0 ? 1 : 2)}';
  }

  @override
  Widget build(BuildContext context) {
    final PositionXRayReportDto? data = report;

    return Column(
      key: const ValueKey<String>('xray_inspector_panel'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Position X-Ray & Heatmaps',
                style: TextStyle(
                  color: theme.panelText,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (isLoading)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Board Overlay',
          style: TextStyle(
            color: theme.panelText,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final HeatmapMode mode in HeatmapMode.values)
              ChoiceChip(
                key: ValueKey<String>('heatmap_mode_${mode.name}'),
                label: Text(mode.label),
                selected: heatmapMode == mode,
                onSelected: (_) => onHeatmapModeChanged(mode),
              ),
          ],
        ),
        if (highlightedSquares.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          ActionChip(
            key: const ValueKey<String>('xray_clear_highlight_chip'),
            avatar: const Icon(Icons.layers_clear_outlined, size: 16),
            label: Text('Clear focus (${highlightedSquares.join(", ")})'),
            onPressed: () => onHighlightSquares(const <String>{}),
          ),
        ],
        const SizedBox(height: 12),
        if (data == null)
          Text(
            isLoading
                ? 'Computing structural X-Ray in Rust analysis_core...'
                : 'No X-Ray report available for this position.',
            style: TextStyle(
              color: theme.panelText.withValues(alpha: 0.78),
              fontSize: 12,
            ),
          )
        else ...<Widget>[
          _buildMaterialAndMobilityCard(data),
          const SizedBox(height: 12),
          _buildTacticalMotifsSection(data),
          const SizedBox(height: 12),
          _buildExchangeBreakdownSection(data),
          const SizedBox(height: 12),
          _buildPawnAndKingSection(data),
        ],
      ],
    );
  }

  Widget _buildMaterialAndMobilityCard(PositionXRayReportDto data) {
    final String balanceStr = _formatBalancePawns(data.materialBalanceCp);
    final String whiteMat = (data.whiteMaterialCp / 100.0).toStringAsFixed(0);
    final String blackMat = (data.blackMaterialCp / 100.0).toStringAsFixed(0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.workspaceBackground.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.previewBorder.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Material Balance: $balanceStr (non-engine count)',
            key: const ValueKey<String>('xray_material_balance_text'),
            style: TextStyle(
              color: theme.panelText,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Material — White: $whiteMat | Black: $blackMat',
            style: TextStyle(
              color: theme.panelText.withValues(alpha: 0.85),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Legal Mobility — White: ${data.whiteTotalMobility} | Black: ${data.blackTotalMobility}',
            key: const ValueKey<String>('xray_mobility_totals_text'),
            style: TextStyle(
              color: theme.panelText.withValues(alpha: 0.85),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTacticalMotifsSection(PositionXRayReportDto data) {
    final List<Widget> motifChips = <Widget>[
      for (int i = 0; i < data.hangingPieces.length; i++)
        _motifChip(
          key: ValueKey<String>('motif_hanging_$i'),
          icon: Icons.warning_amber_rounded,
          label:
              'Hanging ${data.hangingPieces[i].kind} @ ${data.hangingPieces[i].square}',
          squares: <String>{data.hangingPieces[i].square},
        ),
      for (int i = 0; i < data.pins.length; i++)
        _motifChip(
          key: ValueKey<String>('motif_pin_$i'),
          icon: Icons.push_pin_outlined,
          label:
              '${data.pins[i].isAbsolute ? 'Abs ' : ''}Pin ${data.pins[i].pinnerSquare}→${data.pins[i].pinnedSquare}→${data.pins[i].pinnedToSquare}',
          squares: <String>{
            data.pins[i].pinnerSquare,
            data.pins[i].pinnedSquare,
            data.pins[i].pinnedToSquare,
          },
        ),
      for (int i = 0; i < data.forks.length; i++)
        _motifChip(
          key: ValueKey<String>('motif_fork_$i'),
          icon: Icons.call_split_rounded,
          label:
              'Fork ${data.forks[i].attackerSquare}→${data.forks[i].targetSquares.join('+')}',
          squares: <String>{
            data.forks[i].attackerSquare,
            ...data.forks[i].targetSquares,
          },
        ),
      for (int i = 0; i < data.skewers.length; i++)
        _motifChip(
          key: ValueKey<String>('motif_skewer_$i'),
          icon: Icons.linear_scale_rounded,
          label:
              'Skewer ${data.skewers[i].attackerSquare}→${data.skewers[i].frontSquare}→${data.skewers[i].behindSquare}',
          squares: <String>{
            data.skewers[i].attackerSquare,
            data.skewers[i].frontSquare,
            data.skewers[i].behindSquare,
          },
        ),
      for (int i = 0; i < data.discoveredAttacks.length; i++)
        _motifChip(
          key: ValueKey<String>('motif_discovered_$i'),
          icon: Icons.bolt_rounded,
          label:
              'Discovered ${data.discoveredAttacks[i].blockerSquare} / ${data.discoveredAttacks[i].batterySquare}→${data.discoveredAttacks[i].targetSquare}${data.discoveredAttacks[i].isDiscoveredCheck ? ' (+)' : ''}',
          squares: <String>{
            data.discoveredAttacks[i].blockerSquare,
            data.discoveredAttacks[i].batterySquare,
            data.discoveredAttacks[i].targetSquare,
          },
        ),
      for (int i = 0; i < data.batteries.length; i++)
        _motifChip(
          key: ValueKey<String>('motif_battery_$i'),
          icon: Icons.stacked_line_chart_rounded,
          label:
              'Battery ${data.batteries[i].firstSquare}+${data.batteries[i].secondSquare}',
          squares: <String>{
            data.batteries[i].firstSquare,
            data.batteries[i].secondSquare,
          },
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Tactical Motifs (${motifChips.length})',
          style: TextStyle(
            color: theme.panelText,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        if (motifChips.isEmpty)
          Text(
            'No immediate pins, forks, skewers, batteries, or hanging targets.',
            style: TextStyle(
              color: theme.panelText.withValues(alpha: 0.72),
              fontSize: 12,
            ),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: motifChips,
          ),
      ],
    );
  }

  Widget _motifChip({
    required Key key,
    required IconData icon,
    required String label,
    required Set<String> squares,
  }) {
    final bool selected = setEquals(highlightedSquares, squares);
    return FilterChip(
      key: key,
      avatar: Icon(icon, size: 15),
      label: Text(label, style: const TextStyle(fontSize: 11.5)),
      selected: selected,
      onSelected: (_) => _toggleHighlightSet(squares),
    );
  }

  Widget _buildExchangeBreakdownSection(PositionXRayReportDto data) {
    final List<ExchangeBreakdownDto> items = data.exchanges.take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Exchange Consequence (SEE)',
          style: TextStyle(
            color: theme.panelText,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        if (items.isEmpty)
          Text(
            'No contested targets on occupied squares.',
            style: TextStyle(
              color: theme.panelText.withValues(alpha: 0.72),
              fontSize: 12,
            ),
          )
        else
          Column(
            children: <Widget>[
              for (int i = 0; i < items.length; i++)
                _buildExchangeRow(items[i], i),
            ],
          ),
      ],
    );
  }

  Widget _buildExchangeRow(ExchangeBreakdownDto ex, int index) {
    final Set<String> squares = <String>{
      ex.targetSquare,
      ...ex.attackers.map((AttackerRefDto a) => a.square),
      ...ex.defenders.map((AttackerRefDto d) => d.square),
    };
    final bool selected = setEquals(highlightedSquares, squares);
    final String netText = _formatBalancePawns(ex.netCaptureGainCp);
    final String atkSquares = ex.attackers.map((AttackerRefDto a) => a.square).join(', ');
    final String defSquares = ex.defenders.isEmpty
        ? 'none'
        : ex.defenders.map((AttackerRefDto d) => d.square).join(', ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        key: ValueKey<String>('xray_exchange_$index'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => _toggleHighlightSet(squares),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? theme.previewBorder.withValues(alpha: 0.16)
                : theme.workspaceBackground.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? theme.previewBorder
                  : theme.previewBorder.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${ex.targetSquare} (${ex.targetColor} ${ex.targetKind})',
                      style: TextStyle(
                        color: theme.panelText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Atk: $atkSquares | Def: $defSquares',
                      style: TextStyle(
                        color: theme.panelText.withValues(alpha: 0.78),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                netText,
                style: TextStyle(
                  color: ex.netCaptureGainCp > 0
                      ? const Color(0xFFDC2626)
                      : theme.panelText,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPawnAndKingSection(PositionXRayReportDto data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Pawn Structure & King Safety',
          style: TextStyle(
            color: theme.panelText,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        _buildSideStructureCard(
          label: 'White',
          pawns: data.whitePawnStructure,
          king: data.whiteKingSafety,
        ),
        const SizedBox(height: 6),
        _buildSideStructureCard(
          label: 'Black',
          pawns: data.blackPawnStructure,
          king: data.blackKingSafety,
        ),
      ],
    );
  }

  Widget _buildSideStructureCard({
    required String label,
    required PawnStructureReportDto pawns,
    required KingSafetyReportDto king,
  }) {
    final List<({String name, List<String> squares})> buckets =
        <({String name, List<String> squares})>[
      if (pawns.passedPawns.isNotEmpty)
        (name: 'Passed', squares: pawns.passedPawns),
      if (pawns.isolatedPawns.isNotEmpty)
        (name: 'Isolated', squares: pawns.isolatedPawns),
      if (pawns.doubledPawns.isNotEmpty)
        (name: 'Doubled', squares: pawns.doubledPawns),
      if (pawns.backwardPawns.isNotEmpty)
        (name: 'Backward', squares: pawns.backwardPawns),
      if (pawns.outposts.isNotEmpty)
        (name: 'Outposts', squares: pawns.outposts),
      if (pawns.weakSquares.isNotEmpty)
        (name: 'Weak', squares: pawns.weakSquares),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: theme.workspaceBackground.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.previewBorder.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '$label — Islands: ${pawns.pawnIslands} | King ${king.kingSquare}: Shield ${king.pawnShieldCount}, Open ${king.openFilesNearKing}, Zone ${king.attackerZoneHits}, Score ${king.safetyScore}',
            style: TextStyle(
              color: theme.panelText,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (buckets.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (final ({String name, List<String> squares}) b in buckets)
                  ActionChip(
                    label: Text(
                      '${b.name}: ${b.squares.join(", ")}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => _toggleHighlightSet(b.squares.toSet()),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

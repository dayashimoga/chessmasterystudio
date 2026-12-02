import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import 'opening_repertoire_controller.dart';
import 'repertoire_models.dart';

/// Stage 9.1 Opening Repertoire Manager, Multi-Branch Opening Tree, Zobrist
/// Transposition Inspector, Custom PGN Importer, and Deviation Trainer UI.
class OpeningRepertoirePanel extends StatefulWidget {
  const OpeningRepertoirePanel({
    super.key,
    required this.controller,
    required this.theme,
    required this.onClose,
  });

  final OpeningRepertoireController controller;
  final StudioBoardTheme theme;
  final VoidCallback onClose;

  @override
  State<OpeningRepertoirePanel> createState() => _OpeningRepertoirePanelState();
}

class _OpeningRepertoirePanelState extends State<OpeningRepertoirePanel> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _pgnController = TextEditingController();
  RepertoireSideDto _importSide = RepertoireSideDto.white;

  @override
  void dispose() {
    _nameController.dispose();
    _pgnController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final OpeningRepertoireController ctrl = widget.controller;

    return ListenableBuilder(
      listenable: ctrl,
      builder: (BuildContext context, Widget? _) {
        final OpeningRepertoireDto? rep = ctrl.activeRepertoire;
        final RepertoireMoveNodeDto? current = ctrl.currentNode;

        return Column(
          key: const ValueKey<String>('opening_repertoire_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Opening Repertoire Studio',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: widget.theme.panelText,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey<String>('repertoire_close_button'),
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Back'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (ctrl.isLoading)
              const LinearProgressIndicator(
                key: ValueKey<String>('repertoire_loading_bar'),
              )
            else if (ctrl.repertoires.isEmpty)
              Text(
                ctrl.errorMessage ?? 'No opening repertoires loaded yet.',
                style: TextStyle(fontSize: 12, color: scheme.error),
              )
            else ...<Widget>[
              DropdownButtonFormField<int>(
                key: const ValueKey<String>('repertoire_selector_dropdown'),
                initialValue: ctrl.selectedIndex.clamp(
                  0,
                  ctrl.repertoires.length - 1,
                ),
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Active Repertoire',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: <DropdownMenuItem<int>>[
                  for (int i = 0; i < ctrl.repertoires.length; i++)
                    DropdownMenuItem<int>(
                      value: i,
                      child: Text(
                        '${ctrl.repertoires[i].name} (${ctrl.repertoires[i].side.label})',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
                onChanged: (int? v) {
                  if (v != null) ctrl.selectRepertoire(v);
                },
              ),
              const SizedBox(height: 8),
              if (rep != null)
                Text(
                  '${rep.nodes.length} nodes · ${rep.lineCount} lines · ${rep.transpositionCount} Zobrist transposition(s)',
                  key: const ValueKey<String>('repertoire_meta_label'),
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  ChoiceChip(
                    key: const ValueKey<String>('repertoire_mode_tree'),
                    label: const Text('Tree & Build'),
                    selected: !ctrl.drillMode,
                    onSelected: (_) => ctrl.exitDrillMode(),
                  ),
                  ChoiceChip(
                    key: const ValueKey<String>('repertoire_mode_drill'),
                    label: const Text('Drill & Deviations'),
                    selected: ctrl.drillMode,
                    onSelected: (_) => ctrl.startDrillMode(),
                  ),
                  if (ctrl.drillMode)
                    OutlinedButton.icon(
                      key: const ValueKey<String>('repertoire_hint_button'),
                      onPressed: ctrl.revealExpectedHintArrow,
                      icon: const Icon(Icons.lightbulb_outline, size: 15),
                      label: const Text('Show Book Move'),
                    ),
                ],
              ),
              if (ctrl.drillMode) ...<Widget>[
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey<String>('repertoire_drill_stats_banner'),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (ctrl.lastDrillResult?.deviationDetected ?? false)
                        ? scheme.errorContainer
                        : scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Book hits: ${ctrl.drillCorrect}/${ctrl.drillAttempts} · Deviations: ${ctrl.drillDeviations}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: (ctrl.lastDrillResult?.deviationDetected ?? false)
                          ? scheme.onErrorContainer
                          : scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
              if (ctrl.statusMessage != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  ctrl.statusMessage!,
                  key: const ValueKey<String>('repertoire_status_text'),
                  style: TextStyle(fontSize: 12, color: widget.theme.panelText),
                ),
              ],
              if (ctrl.errorMessage != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  ctrl.errorMessage!,
                  key: const ValueKey<String>('repertoire_error_text'),
                  style: TextStyle(fontSize: 12, color: scheme.error),
                ),
              ],
              if (current != null &&
                  current.transpositionNodeIds.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey<String>('repertoire_transposition_badge'),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        'Zobrist Transposition ->',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: scheme.onTertiaryContainer,
                        ),
                      ),
                      for (final int tid in current.transpositionNodeIds)
                        ActionChip(
                          key: ValueKey<String>('repertoire_transpose_jump_$tid'),
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            'Node #$tid (${rep?.nodes[tid].displayMoveLabel ?? ''})',
                            style: const TextStyle(fontSize: 10.5),
                          ),
                          onPressed: () => ctrl.jumpToNode(tid),
                        ),
                    ],
                  ),
                ),
              ],
              if (rep != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  'Opening Tree Lines (Play moves on board to extend!)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: widget.theme.panelText,
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 230),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: rep.nodes.length,
                    itemBuilder: (BuildContext context, int idx) {
                      final RepertoireMoveNodeDto node = rep.nodes[idx];
                      final bool selected = node.nodeId == ctrl.currentNodeId;
                      final double indent =
                          (node.ply.clamp(0, 6) * 8).toDouble();
                      return InkWell(
                        key: ValueKey<String>('repertoire_node_${node.nodeId}'),
                        onTap: () => ctrl.jumpToNode(node.nodeId),
                        child: Container(
                          margin: EdgeInsets.only(left: indent, bottom: 3),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? scheme.primaryContainer.withValues(alpha: 0.5)
                                : scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: selected
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  node.displayMoveLabel,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (node.transpositionNodeIds.isNotEmpty)
                                Text(
                                  'T×${node.transpositionNodeIds.length}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.tertiary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 10),
              ExpansionTile(
                key: const ValueKey<String>('repertoire_import_expander'),
                tilePadding: EdgeInsets.zero,
                title: Text(
                  'Import Custom PGN Repertoire',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: widget.theme.panelText,
                  ),
                ),
                children: <Widget>[
                  TextField(
                    key: const ValueKey<String>('repertoire_import_name'),
                    controller: _nameController,
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                      labelText: 'Repertoire Name',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: RepertoireSideDto.values
                        .map(
                          (RepertoireSideDto s) => ChoiceChip(
                            key: ValueKey<String>(
                              'repertoire_import_side_${s.wireName}',
                            ),
                            label: Text(s.label),
                            selected: _importSide == s,
                            onSelected: (_) => setState(() => _importSide = s),
                          ),
                        )
                        .toList(growable: false),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    key: const ValueKey<String>('repertoire_import_pgn'),
                    controller: _pgnController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                      hintText: '1. d4 d5 (1... Nf6 2. c4) 2. c4 *',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      key: const ValueKey<String>('repertoire_import_submit'),
                      onPressed: () => ctrl.importFromPgn(
                        name: _nameController.text,
                        side: _importSide,
                        pgn: _pgnController.text,
                      ),
                      child: const Text('Build Repertoire'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

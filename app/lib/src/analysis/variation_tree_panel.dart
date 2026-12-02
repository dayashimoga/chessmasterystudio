import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import '../state/game_session_controller.dart';
import 'xray_models.dart';

/// Slow-motion & normal playback presets for the Position Time Machine.
enum ReplayPacePreset {
  slowMotion('Slow 650ms', Duration(milliseconds: 650)),
  study('Study 450ms', Duration(milliseconds: 450)),
  normal('Normal 220ms', Duration(milliseconds: 220));

  const ReplayPacePreset(this.label, this.interval);
  final String label;
  final Duration interval;
}

/// Pure display helpers for Standard NAG symbols (non-chess-rule presentation only).
String nagSymbolForCode(int code) {
  return switch (code) {
    1 => '!',
    2 => '?',
    3 => '!!',
    4 => '??',
    5 => '!?',
    6 => '?!',
    10 => '=',
    14 => '+=',
    15 => '=+',
    16 => '±',
    17 => '∓',
    18 => '+-',
    19 => '-+',
    _ => '\$$code',
  };
}

const List<(int, String)> kEditableNags = <(int, String)>[
  (1, '!'),
  (2, '?'),
  (3, '!!'),
  (4, '??'),
  (5, '!?'),
  (6, '?!'),
];

/// Interactive Variation Tree, Isolated What-If Layer, Before/After Comparison,
/// and Position Time Machine panel (`ROADMAP.md` Subphase 3.4).
class VariationTreePanelWidget extends StatefulWidget {
  const VariationTreePanelWidget({
    super.key,
    required this.controller,
    required this.theme,
    required this.isReplaying,
    required this.replayPace,
    required this.isPeekingBefore,
    required this.beforeSnapshot,
    required this.beforeXray,
    required this.afterXray,
    required this.beforeLabel,
    required this.afterLabel,
    required this.onToggleReplay,
    required this.onReplayFromStart,
    required this.onReplayPaceChanged,
    required this.onTogglePeekBefore,
    required this.onPinBeforeCurrent,
    required this.onFeedback,
    this.onOpenReview,
  });

  final GameSessionController controller;
  final StudioBoardTheme theme;
  final bool isReplaying;
  final ReplayPacePreset replayPace;
  final bool isPeekingBefore;
  final BoardSnapshotDto? beforeSnapshot;
  final PositionXRayReportDto? beforeXray;
  final PositionXRayReportDto? afterXray;
  final String beforeLabel;
  final String afterLabel;
  final VoidCallback onToggleReplay;
  final VoidCallback onReplayFromStart;
  final ValueChanged<ReplayPacePreset> onReplayPaceChanged;
  final VoidCallback onTogglePeekBefore;
  final VoidCallback onPinBeforeCurrent;
  final ValueChanged<String?> onFeedback;
  final VoidCallback? onOpenReview;

  @override
  State<VariationTreePanelWidget> createState() =>
      _VariationTreePanelWidgetState();
}

class _VariationTreePanelWidgetState extends State<VariationTreePanelWidget> {
  final Set<int> _collapsedBranchRoots = <int>{};
  int? _editingCommentNodeId;
  final TextEditingController _commentController = TextEditingController();
  final TextEditingController _pgnImportController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    _pgnImportController.dispose();
    super.dispose();
  }

  Future<void> _guarded(Future<void> Function() action) async {
    try {
      widget.onFeedback(null);
      await action();
    } on BridgeException catch (e) {
      widget.onFeedback(e.message);
    }
  }

  void _openCommentEditor(VariationNodeDto node) {
    setState(() {
      if (_editingCommentNodeId == node.id) {
        _editingCommentNodeId = null;
      } else {
        _editingCommentNodeId = node.id;
        _commentController.text = node.comment ?? '';
      }
    });
  }

  Future<void> _saveComment(int nodeId) async {
    final String text = _commentController.text;
    await _guarded(() async {
      await widget.controller.setNodeComment(nodeId, text);
      if (mounted) {
        setState(() {
          _editingCommentNodeId = null;
        });
      }
    });
  }

  Future<void> _toggleNag(VariationNodeDto node, int nagCode) async {
    final List<int> next = List<int>.from(node.nags);
    if (next.contains(nagCode)) {
      next.remove(nagCode);
    } else {
      next.add(nagCode);
    }
    await _guarded(() => widget.controller.setNodeNags(node.id, next));
  }

  @override
  Widget build(BuildContext context) {
    final GameSessionController ctrl = widget.controller;
    final VariationTreeDto? tree = ctrl.variationTree;
    final Map<int, VariationNodeDto> nodeById =
        tree?.byId() ?? const <int, VariationNodeDto>{};
    final VariationNodeDto? currentNode =
        tree != null ? nodeById[tree.currentNodeId] : null;

    return Column(
      key: const ValueKey<String>('variation_tree_panel'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Variation Tree & Time Machine',
          style: TextStyle(
            color: widget.theme.panelText,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        _buildTimeMachineBar(ctrl, tree, nodeById, currentNode),
        const SizedBox(height: 10),
        _buildWhatIfSection(ctrl, currentNode),
        const SizedBox(height: 10),
        _buildBeforeAfterComparisonCard(),
        const SizedBox(height: 10),
        if (currentNode != null && currentNode.id != (tree?.rootId ?? 0)) ...<Widget>[
          _buildSelectedNodeAnnotationBar(currentNode),
          const SizedBox(height: 10),
        ],
        _buildTreeListSection(ctrl, tree, nodeById),
        const SizedBox(height: 10),
        _buildPgnQuickImport(ctrl),
        if (widget.onOpenReview != null) ...<Widget>[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const ValueKey<String>('tree_open_review_button'),
            onPressed: widget.onOpenReview,
            icon: const Icon(Icons.rate_review_outlined, size: 15),
            label: const Text('Review Game'),
          ),
        ],
      ],
    );
  }

  Widget _buildTimeMachineBar(
    GameSessionController ctrl,
    VariationTreeDto? tree,
    Map<int, VariationNodeDto> nodeById,
    VariationNodeDto? currentNode,
  ) {
    final bool hasRoot = tree != null;
    final bool canGoStart =
        hasRoot && (currentNode?.id != tree.rootId) && !ctrl.preview.isActive;
    final bool canUndo = currentNode?.parentId != null && !ctrl.preview.isActive;
    final bool canRedo =
        currentNode != null && currentNode.childrenIds.isNotEmpty && !ctrl.preview.isActive;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.workspaceBackground.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.theme.previewBorder.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Position Time Machine (Ply ${currentNode?.ply ?? 0})',
                  key: const ValueKey<String>('time_machine_ply_label'),
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (widget.isReplaying)
                Text(
                  'Replaying...',
                  style: TextStyle(
                    color: widget.theme.previewBorder,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: <Widget>[
              IconButton(
                key: const ValueKey<String>('tm_start_button'),
                tooltip: 'Jump to Start',
                onPressed: canGoStart
                    ? () => _guarded(() => ctrl.jumpToNode(tree.rootId))
                    : null,
                icon: const Icon(Icons.first_page_rounded, size: 18),
              ),
              IconButton(
                key: const ValueKey<String>('tm_back_button'),
                tooltip: 'Step Back',
                onPressed: canUndo ? () => _guarded(() => ctrl.undo()) : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
              ),
              FilledButton.tonalIcon(
                key: const ValueKey<String>('tm_play_pause_button'),
                onPressed: (canRedo || widget.isReplaying) && !ctrl.preview.isActive
                    ? widget.onToggleReplay
                    : null,
                icon: Icon(
                  widget.isReplaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 16,
                ),
                label: Text(widget.isReplaying ? 'Pause' : 'Play'),
              ),
              IconButton(
                key: const ValueKey<String>('tm_forward_button'),
                tooltip: 'Step Forward (Mainline)',
                onPressed: canRedo
                    ? () => _guarded(() => ctrl.redo(childIndex: 0))
                    : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
              ),
              IconButton(
                key: const ValueKey<String>('tm_replay_from_start_button'),
                tooltip: 'Slow-Motion Replay From Start',
                onPressed: hasRoot &&
                        (nodeById[tree.rootId]?.childrenIds.isNotEmpty ?? false) &&
                        !ctrl.preview.isActive
                    ? widget.onReplayFromStart
                    : null,
                icon: const Icon(Icons.replay_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              for (final ReplayPacePreset pace in ReplayPacePreset.values)
                ChoiceChip(
                  key: ValueKey<String>('tm_pace_${pace.name}'),
                  label: Text(pace.label, style: const TextStyle(fontSize: 11)),
                  selected: widget.replayPace == pace,
                  onSelected: (_) => widget.onReplayPaceChanged(pace),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWhatIfSection(
    GameSessionController ctrl,
    VariationNodeDto? currentNode,
  ) {
    final bool active = ctrl.preview.isActive;
    final String lineText = ctrl.preview.transitions.isEmpty
        ? 'No hypothetical moves yet — play directly on the board.'
        : ctrl.preview.transitions
            .map((CommittedTransitionDto t) => t.san)
            .join(' ');

    return Container(
      key: const ValueKey<String>('what_if_layer_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: active
            ? widget.theme.previewBorder.withValues(alpha: 0.14)
            : widget.theme.workspaceBackground.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: active
              ? widget.theme.previewBorder
              : widget.theme.previewBorder.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  active
                      ? 'What-If Exploration Active (Session Safe)'
                      : 'Isolated What-If Layer',
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'Anchor: ${currentNode?.san ?? "Start"}',
                style: TextStyle(
                  color: widget.theme.panelText.withValues(alpha: 0.72),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          if (active) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Hypothetical line: $lineText',
              key: const ValueKey<String>('what_if_line_text'),
              style: TextStyle(
                color: widget.theme.panelText,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              if (!active)
                FilledButton.tonalIcon(
                  key: const ValueKey<String>('what_if_enter_button'),
                  onPressed: ctrl.isInitialized && !widget.isReplaying
                      ? () => _guarded(
                            () => ctrl.enterPreview(const <PreviewMoveIntentDto>[]),
                          )
                      : null,
                  icon: const Icon(Icons.explore_outlined, size: 16),
                  label: const Text('Start What-If'),
                )
              else ...<Widget>[
                OutlinedButton.icon(
                  key: const ValueKey<String>('what_if_undo_step_button'),
                  onPressed: ctrl.preview.intents.isNotEmpty
                      ? () => _guarded(() => ctrl.undoPreviewStep())
                      : null,
                  icon: const Icon(Icons.undo_rounded, size: 16),
                  label: const Text('Undo Ply'),
                ),
                FilledButton.icon(
                  key: const ValueKey<String>('what_if_exit_button'),
                  onPressed: ctrl.exitPreview,
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Exit What-If'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBeforeAfterComparisonCard() {
    final PositionXRayReportDto? b = widget.beforeXray;
    final PositionXRayReportDto? a = widget.afterXray;
    final String matDelta = (b != null && a != null)
        ? '${_fmtCp(b.materialBalanceCp)} -> ${_fmtCp(a.materialBalanceCp)}'
        : 'N/A';
    final String mobDelta = (b != null && a != null)
        ? 'W ${b.whiteTotalMobility}->${a.whiteTotalMobility} | B ${b.blackTotalMobility}->${a.blackTotalMobility}'
        : 'N/A';
    final int? motifsBefore = b == null
        ? null
        : b.hangingPieces.length + b.pins.length + b.forks.length + b.skewers.length;
    final int? motifsAfter = a == null
        ? null
        : a.hangingPieces.length + a.pins.length + a.forks.length + a.skewers.length;

    return Container(
      key: const ValueKey<String>('before_after_comparison_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.workspaceBackground.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.theme.previewBorder.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Before / After Comparison',
            style: TextStyle(
              color: widget.theme.panelText,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.beforeLabel}  -->  ${widget.afterLabel}',
            style: TextStyle(
              color: widget.theme.panelText.withValues(alpha: 0.85),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Material: $matDelta | Mobility: $mobDelta',
            key: const ValueKey<String>('comparison_metrics_text'),
            style: TextStyle(
              color: widget.theme.panelText.withValues(alpha: 0.82),
              fontSize: 11.5,
            ),
          ),
          if (motifsBefore != null && motifsAfter != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              'Tactical Motifs: $motifsBefore -> $motifsAfter | Hanging: ${b!.hangingPieces.length} -> ${a!.hangingPieces.length}',
              style: TextStyle(
                color: widget.theme.panelText.withValues(alpha: 0.78),
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              FilterChip(
                key: const ValueKey<String>('comparison_peek_before_toggle'),
                avatar: Icon(
                  widget.isPeekingBefore
                      ? Icons.visibility_rounded
                      : Icons.compare_arrows_rounded,
                  size: 16,
                ),
                label: Text(
                  widget.isPeekingBefore ? 'Showing Before' : 'Show Before',
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: widget.isPeekingBefore,
                onSelected: widget.beforeSnapshot != null
                    ? (_) => widget.onTogglePeekBefore()
                    : null,
              ),
              OutlinedButton.icon(
                key: const ValueKey<String>('comparison_pin_before_button'),
                onPressed: widget.onPinBeforeCurrent,
                icon: const Icon(Icons.push_pin_outlined, size: 15),
                label: const Text('Pin Before', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedNodeAnnotationBar(VariationNodeDto node) {
    return Container(
      key: const ValueKey<String>('node_annotation_bar'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.theme.workspaceBackground.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.theme.previewBorder.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Annotate Move: ${_movePrefix(node)}${node.san ?? ""}',
                  style: TextStyle(
                    color: widget.theme.panelText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                key: ValueKey<String>('tree_comment_button_${node.id}'),
                onPressed: () => _openCommentEditor(node),
                icon: const Icon(Icons.comment_outlined, size: 15),
                label: Text(node.comment == null ? 'Add Note' : 'Edit Note'),
              ),
            ],
          ),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: <Widget>[
              for (final (int code, String sym) in kEditableNags)
                FilterChip(
                  key: ValueKey<String>('nag_toggle_${code}_${node.id}'),
                  label: Text(sym, style: const TextStyle(fontSize: 11.5)),
                  selected: node.nags.contains(code),
                  onSelected: (_) => _toggleNag(node, code),
                ),
            ],
          ),
          if (_editingCommentNodeId == node.id) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: ValueKey<String>('tree_comment_input_${node.id}'),
                    controller: _commentController,
                    style: TextStyle(color: widget.theme.panelText, fontSize: 12),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                      hintText: 'Enter study annotation note...',
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  key: ValueKey<String>('tree_comment_save_${node.id}'),
                  onPressed: () => _saveComment(node.id),
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTreeListSection(
    GameSessionController ctrl,
    VariationTreeDto? tree,
    Map<int, VariationNodeDto> nodeById,
  ) {
    if (tree == null) {
      return Text(
        'Variation tree loading...',
        style: TextStyle(color: widget.theme.panelText, fontSize: 12),
      );
    }

    final List<Widget> rows = <Widget>[];
    _collectBranchRows(
      rows: rows,
      ctrl: ctrl,
      tree: tree,
      nodeById: nodeById,
      nodeId: tree.rootId,
      depth: 0,
      isSidelineHead: false,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Move Tree (${tree.nodes.length - 1} plies / branches)',
          style: TextStyle(
            color: widget.theme.panelText,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        ...rows,
      ],
    );
  }

  void _collectBranchRows({
    required List<Widget> rows,
    required GameSessionController ctrl,
    required VariationTreeDto tree,
    required Map<int, VariationNodeDto> nodeById,
    required int nodeId,
    required int depth,
    required bool isSidelineHead,
  }) {
    final VariationNodeDto? node = nodeById[nodeId];
    if (node == null) return;

    final bool hasBranch = node.childrenIds.length > 1 || isSidelineHead;
    final bool isCollapsed = _collapsedBranchRoots.contains(nodeId);

    if (node.id != tree.rootId) {
      rows.add(
        _buildTreeNodeRow(
          ctrl: ctrl,
          tree: tree,
          node: node,
          depth: depth,
          hasCollapsibleChildren: node.childrenIds.isNotEmpty && hasBranch,
          isCollapsed: isCollapsed,
          canPromote: isSidelineHead,
        ),
      );
    }

    if (isCollapsed) return;

    if (node.childrenIds.isEmpty) return;

    // First child continues at same depth unless this node is root
    final int mainlineChild = node.childrenIds.first;
    final List<int> sidelines = node.childrenIds.skip(1).toList(growable: false);

    // Show sideline forks right after the parent node so variations visually branch under parent's next move cleanly
    _collectBranchRows(
      rows: rows,
      ctrl: ctrl,
      tree: tree,
      nodeById: nodeById,
      nodeId: mainlineChild,
      depth: depth,
      isSidelineHead: false,
    );

    for (final int sidChild in sidelines) {
      _collectBranchRows(
        rows: rows,
        ctrl: ctrl,
        tree: tree,
        nodeById: nodeById,
        nodeId: sidChild,
        depth: depth + 1,
        isSidelineHead: true,
      );
    }
  }

  Widget _buildTreeNodeRow({
    required GameSessionController ctrl,
    required VariationTreeDto tree,
    required VariationNodeDto node,
    required int depth,
    required bool hasCollapsibleChildren,
    required bool isCollapsed,
    required bool canPromote,
  }) {
    final bool isCurrent = tree.currentNodeId == node.id;
    final bool onActivePath = tree.activePathIds.contains(node.id);
    final String nagSuffix = node.nags.map(nagSymbolForCode).join();
    final String moveLabel = '${_movePrefix(node)}${node.san ?? ""}$nagSuffix';

    return Padding(
      padding: EdgeInsets.only(left: depth * 14.0, bottom: 4),
      child: Container(
        decoration: BoxDecoration(
          color: isCurrent
              ? widget.theme.previewBorder.withValues(alpha: 0.22)
              : (onActivePath
                    ? widget.theme.workspaceBackground.withValues(alpha: 0.28)
                    : Colors.transparent),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isCurrent
                ? widget.theme.previewBorder
                : widget.theme.previewBorder.withValues(alpha: 0.14),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (hasCollapsibleChildren)
                  IconButton(
                    key: ValueKey<String>('tree_collapse_${node.id}'),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    tooltip: isCollapsed ? 'Expand variation' : 'Collapse variation',
                    onPressed: () {
                      setState(() {
                        if (isCollapsed) {
                          _collapsedBranchRoots.remove(node.id);
                        } else {
                          _collapsedBranchRoots.add(node.id);
                        }
                      });
                    },
                    icon: Icon(
                      isCollapsed
                          ? Icons.chevron_right_rounded
                          : Icons.expand_more_rounded,
                      size: 16,
                    ),
                  )
                else
                  const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    key: ValueKey<String>('tree_node_${node.id}'),
                    onTap: () => _guarded(() => ctrl.jumpToNode(node.id)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        canPromote ? '[Var] $moveLabel' : moveLabel,
                        style: TextStyle(
                          color: widget.theme.panelText,
                          fontSize: 12.5,
                          fontWeight: isCurrent || onActivePath
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
                if (canPromote)
                  IconButton(
                    key: ValueKey<String>('tree_promote_${node.id}'),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    tooltip: 'Promote variation to mainline',
                    onPressed: () =>
                        _guarded(() => ctrl.promoteVariation(node.id)),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 15),
                  ),
                IconButton(
                  key: ValueKey<String>('tree_delete_${node.id}'),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: 'Delete variation branch',
                  onPressed: () => _guarded(() => ctrl.deleteVariation(node.id)),
                  icon: const Icon(Icons.delete_outline_rounded, size: 15),
                ),
              ],
            ),
            if (node.comment != null && node.comment!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 8, 6),
                child: Text(
                  node.comment!,
                  key: ValueKey<String>('tree_node_comment_${node.id}'),
                  style: TextStyle(
                    color: widget.theme.panelText.withValues(alpha: 0.78),
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPgnQuickImport(GameSessionController ctrl) {
    return ExpansionTile(
      key: const ValueKey<String>('pgn_import_expander'),
      tilePadding: EdgeInsets.zero,
      title: Text(
        'Load PGN Branching Study',
        style: TextStyle(
          color: widget.theme.panelText,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('pgn_import_input'),
          controller: _pgnImportController,
          maxLines: 3,
          style: TextStyle(color: widget.theme.panelText, fontSize: 12),
          decoration: const InputDecoration(
            isDense: true,
            border: OutlineInputBorder(),
            hintText: '1. e4 e5 (1... c5 2. Nf3) 2. Nf3 Nc6 *',
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.tonal(
            key: const ValueKey<String>('pgn_import_submit'),
            onPressed: () async {
              final String pgn = _pgnImportController.text.trim();
              if (pgn.isEmpty) return;
              await _guarded(() => ctrl.loadPgn(pgn));
            },
            child: const Text('Load PGN'),
          ),
        ),
      ],
    );
  }

  String _movePrefix(VariationNodeDto node) {
    if (node.ply == 0) return '';
    final int moveNumber = (node.ply + 1) ~/ 2;
    return node.ply.isOdd ? '$moveNumber. ' : '$moveNumber... ';
  }

  String _fmtCp(int cp) {
    if (cp == 0) return '0.0';
    final String sign = cp > 0 ? '+' : '-';
    final double p = cp.abs() / 100.0;
    return '$sign${p.toStringAsFixed(p % 1 == 0 ? 1 : 2)}';
  }
}

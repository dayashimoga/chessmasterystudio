import 'package:flutter/material.dart';

import '../board/board_arrows.dart';
import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import 'curriculum_models.dart';
import 'lesson_player_widget.dart';

/// Interactive Visual Notation Explorer widget driven by Rust `StudyAtlasDto`.
class NotationExplorerView extends StatefulWidget {
  const NotationExplorerView({
    super.key,
    required this.entries,
    required this.theme,
    required this.onPresentationChanged,
  });

  final List<NotationSymbolEntryDto> entries;
  final StudioBoardTheme theme;
  final ValueChanged<LessonBoardPresentation?> onPresentationChanged;

  @override
  State<NotationExplorerView> createState() => _NotationExplorerViewState();
}

class _NotationExplorerViewState extends State<NotationExplorerView> {
  int _selectedIndex = 0;
  bool _movePlayed = false;

  NotationSymbolEntryDto? get _activeEntry {
    if (widget.entries.isEmpty) return null;
    final int idx = _selectedIndex.clamp(0, widget.entries.length - 1);
    return widget.entries[idx];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _emit();
    });
  }

  @override
  void didUpdateWidget(covariant NotationExplorerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entries != widget.entries) {
      _selectedIndex = 0;
      _movePlayed = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _emit();
      });
    }
  }

  void _emit() {
    final NotationSymbolEntryDto? entry = _activeEntry;
    if (entry == null) {
      widget.onPresentationChanged(null);
      return;
    }
    final BoardSnapshotDto snap =
        _movePlayed ? entry.transition.snapshot : entry.snapshotBefore;
    final List<BoardArrowSpec> arrows = entry.arrows
        .map(
          (GuidedArrowDto a) => BoardArrowSpec(
            from: a.from,
            to: a.to,
            layer: BoardArrowLayer.instructional,
          ),
        )
        .toList(growable: false);
    widget.onPresentationChanged(
      LessonBoardPresentation(
        snapshot: snap,
        transition: _movePlayed ? entry.transition : null,
        arrows: arrows,
        highlights: entry.highlights.toSet(),
      ),
    );
  }

  void _select(int index) {
    setState(() {
      _selectedIndex = index;
      _movePlayed = false;
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final NotationSymbolEntryDto? entry = _activeEntry;
    if (entry == null) {
      return Text(
        'Loading visual notation catalog...',
        style: TextStyle(color: widget.theme.panelText, fontSize: 12),
      );
    }

    return Column(
      key: const ValueKey<String>('notation_explorer_view'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (int i = 0; i < widget.entries.length; i++)
              ChoiceChip(
                key: ValueKey<String>(
                  'notation_symbol_${widget.entries[i].id}',
                ),
                label: Text(
                  widget.entries[i].symbol,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                selected: i == _selectedIndex,
                onSelected: (_) => _select(i),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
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
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      entry.annotationSource == 'instructional_illustration'
                          ? 'Instructional Illustration'
                          : entry.annotationSource,
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  ),
                  Text(
                    entry.title,
                    key: const ValueKey<String>('notation_entry_title'),
                    style: TextStyle(
                      color: widget.theme.panelText,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                entry.summary,
                style: TextStyle(
                  color: widget.theme.panelText,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  FilledButton.tonalIcon(
                    key: const ValueKey<String>('notation_animate_button'),
                    onPressed: _movePlayed
                        ? null
                        : () {
                            setState(() => _movePlayed = true);
                            _emit();
                          },
                    icon: const Icon(Icons.play_arrow_rounded, size: 17),
                    label: Text(
                      _movePlayed
                          ? 'Played (${entry.transition.san})'
                          : 'Demonstrate (${entry.transition.san})',
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey<String>('notation_reset_button'),
                    onPressed: !_movePlayed
                        ? null
                        : () {
                            setState(() => _movePlayed = false);
                            _emit();
                          },
                    icon: const Icon(Icons.replay_rounded, size: 16),
                    label: const Text('Reset'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Offline searchable Chess Encyclopedia widget driven by Rust `StudyAtlasDto`.
class EncyclopediaExplorerView extends StatefulWidget {
  const EncyclopediaExplorerView({
    super.key,
    required this.entries,
    required this.theme,
    required this.onPresentationChanged,
    required this.onOpenModule,
  });

  final List<EncyclopediaEntryDto> entries;
  final StudioBoardTheme theme;
  final ValueChanged<LessonBoardPresentation?> onPresentationChanged;
  final ValueChanged<String> onOpenModule;

  @override
  State<EncyclopediaExplorerView> createState() =>
      _EncyclopediaExplorerViewState();
}

class _EncyclopediaExplorerViewState extends State<EncyclopediaExplorerView> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'all';
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _emitForSelection();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<EncyclopediaEntryDto> get _filteredEntries {
    final String query = _searchController.text.trim().toLowerCase();
    return widget.entries.where((EncyclopediaEntryDto e) {
      if (_selectedCategory != 'all' && e.category != _selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return e.title.toLowerCase().contains(query) ||
          e.summary.toLowerCase().contains(query) ||
          e.tags.any((String t) => t.toLowerCase().contains(query));
    }).toList(growable: false);
  }

  EncyclopediaEntryDto? get _activeEntry {
    final List<EncyclopediaEntryDto> list = _filteredEntries;
    if (list.isEmpty) return null;
    if (_selectedId != null) {
      for (final EncyclopediaEntryDto e in list) {
        if (e.id == _selectedId) return e;
      }
    }
    return list.first;
  }

  void _emitForSelection() {
    final EncyclopediaEntryDto? entry = _activeEntry;
    if (entry == null) {
      widget.onPresentationChanged(null);
      return;
    }
    widget.onPresentationChanged(
      LessonBoardPresentation(
        snapshot: entry.exampleSnapshot,
        arrows: entry.arrows
            .map(
              (GuidedArrowDto a) => BoardArrowSpec(
                from: a.from,
                to: a.to,
                layer: BoardArrowLayer.instructional,
              ),
            )
            .toList(growable: false),
        highlights: entry.highlights.toSet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<EncyclopediaEntryDto> filtered = _filteredEntries;
    final EncyclopediaEntryDto? active = _activeEntry;
    const List<(String, String)> categories = <(String, String)>[
      ('all', 'All'),
      ('rules', 'Rules'),
      ('tactics', 'Tactics'),
      ('strategy', 'Strategy'),
      ('endgames', 'Endgames'),
    ];

    return Column(
      key: const ValueKey<String>('encyclopedia_explorer_view'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('encyclopedia_search_input'),
          controller: _searchController,
          onChanged: (_) => setState(_emitForSelection),
          style: TextStyle(color: widget.theme.panelText, fontSize: 12.5),
          decoration: const InputDecoration(
            isDense: true,
            prefixIcon: Icon(Icons.search_rounded, size: 18),
            border: OutlineInputBorder(),
            hintText: 'Search pin, fork, en passant, outpost...',
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            for (final (String code, String label) in categories)
              ChoiceChip(
                key: ValueKey<String>('encyclopedia_cat_$code'),
                label: Text(label, style: const TextStyle(fontSize: 11)),
                selected: _selectedCategory == code,
                onSelected: (_) => setState(() {
                  _selectedCategory = code;
                  _emitForSelection();
                }),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          Text(
            'No matching encyclopedia topics.',
            style: TextStyle(color: widget.theme.panelText, fontSize: 12),
          )
        else ...<Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final EncyclopediaEntryDto item in filtered)
                ChoiceChip(
                  key: ValueKey<String>('encyclopedia_item_${item.id}'),
                  label: Text(item.title, style: const TextStyle(fontSize: 11.5)),
                  selected: active?.id == item.id,
                  onSelected: (_) => setState(() {
                    _selectedId = item.id;
                    _emitForSelection();
                  }),
                ),
            ],
          ),
          if (active != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const ValueKey<String>('encyclopedia_article_card'),
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: widget.theme.workspaceBackground.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: widget.theme.previewBorder.withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${active.title} (${active.category})',
                    style: TextStyle(
                      color: widget.theme.panelText,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    active.summary,
                    style: TextStyle(
                      color: widget.theme.panelText,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Takeaway: ${active.keyTakeaway}',
                    style: TextStyle(
                      color: widget.theme.panelText.withValues(alpha: 0.85),
                      fontSize: 11.5,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  if (active.relatedModuleId != null) ...<Widget>[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      key: ValueKey<String>(
                        'encyclopedia_open_module_${active.relatedModuleId}',
                      ),
                      onPressed: () =>
                          widget.onOpenModule(active.relatedModuleId!),
                      icon: const Icon(Icons.menu_book_rounded, size: 16),
                      label: const Text('Open Linked Lesson'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Interactive topological Concept Dependency Graph (DAG) visualizer.
class ConceptDagView extends StatelessWidget {
  const ConceptDagView({
    super.key,
    required this.dag,
    required this.theme,
    required this.onOpenModule,
  });

  final ConceptDagReportDto? dag;
  final StudioBoardTheme theme;
  final ValueChanged<String> onOpenModule;

  @override
  Widget build(BuildContext context) {
    final ConceptDagReportDto? report = dag;
    if (report == null) {
      return Text(
        'Loading Concept Dependency Graph...',
        style: TextStyle(color: theme.panelText, fontSize: 12),
      );
    }

    return Column(
      key: const ValueKey<String>('concept_dag_view'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Skill Progression Graph (${report.nodes.length} modules, ${report.edges.length} links)',
          style: TextStyle(
            color: theme.panelText,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        for (final ConceptDagNodeDto node in report.nodes)
          Padding(
            padding: EdgeInsets.only(
              left: node.depth.clamp(0, 4) * 12.0,
              bottom: 8,
            ),
            child: Container(
              key: ValueKey<String>('dag_node_${node.moduleId}'),
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: node.completed
                    ? const Color(0x2810B981)
                    : (node.unlocked
                          ? theme.workspaceBackground.withValues(alpha: 0.3)
                          : theme.workspaceBackground.withValues(alpha: 0.14)),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: node.completed
                      ? const Color(0xFF10B981)
                      : (node.unlocked
                            ? theme.previewBorder
                            : theme.previewBorder.withValues(alpha: 0.18)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        node.completed
                            ? Icons.check_circle_rounded
                            : (node.unlocked
                                  ? Icons.lock_open_rounded
                                  : Icons.lock_outline_rounded),
                        size: 16,
                        color: node.completed
                            ? const Color(0xFF10B981)
                            : theme.panelText,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'T${node.tier}: ${node.title}',
                          style: TextStyle(
                            color: theme.panelText,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        key: ValueKey<String>('dag_open_${node.moduleId}'),
                        onPressed: () => onOpenModule(node.moduleId),
                        child: const Text('Study'),
                      ),
                    ],
                  ),
                  Text(
                    node.completed
                        ? 'Completed • Unlocks: ${node.unlocks.isEmpty ? "End of track" : node.unlocks.join(", ")}'
                        : (node.unlocked
                              ? 'Unlocked${node.prerequisites.isEmpty ? " (Root module)" : " • Prereqs met"}'
                              : 'Locked • Requires: ${node.prerequisites.join(", ")}'),
                    key: ValueKey<String>('dag_status_${node.moduleId}'),
                    style: TextStyle(
                      color: theme.panelText.withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

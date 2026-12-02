import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import 'master_games_controller.dart';
import 'master_games_models.dart';

/// Stage 9.2 Master Game Explorer, Annotated Classics, One-Click Session Loader,
/// and Endgame Tablebase Lookup Panel.
class MasterGamesPanel extends StatefulWidget {
  const MasterGamesPanel({
    super.key,
    required this.controller,
    required this.theme,
    required this.onClose,
    this.onLoadedIntoSession,
  });

  final MasterGamesController controller;
  final StudioBoardTheme theme;
  final VoidCallback onClose;
  final VoidCallback? onLoadedIntoSession;

  @override
  State<MasterGamesPanel> createState() => _MasterGamesPanelState();
}

class _MasterGamesPanelState extends State<MasterGamesPanel> {
  final TextEditingController _searchController = TextEditingController();

  static const List<(String?, String)> _themeFilters = <(String?, String)>[
    (null, 'All'),
    ('development', 'Development'),
    ('sacrifice', 'Sacrifice'),
    ('bishop_pair', 'Bishop Pair'),
    ('endgame', 'Endgame'),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final MasterGamesController ctrl = widget.controller;

    return ListenableBuilder(
      listenable: ctrl,
      builder: (BuildContext context, Widget? _) {
        final MasterGameEntryDto? game = ctrl.selectedGame;
        final MasterGameMoveStepDto? step = ctrl.currentStep;
        final EndgameTablebaseReportDto? tb = ctrl.tablebaseReport;

        return Column(
          key: const ValueKey<String>('master_games_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Master Games & Tablebase',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: widget.theme.panelText,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey<String>('master_close_button'),
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text('Back'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const ValueKey<String>('master_search_input'),
                    controller: _searchController,
                    style: TextStyle(color: widget.theme.panelText, fontSize: 12),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                      hintText: 'Search Morphy, Lasker, endgame...',
                    ),
                    onSubmitted: (String q) => ctrl.refreshArchive(
                      query: q,
                      theme: ctrl.selectedTheme,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton.tonal(
                  key: const ValueKey<String>('master_search_button'),
                  onPressed: () => ctrl.refreshArchive(
                    query: _searchController.text,
                    theme: ctrl.selectedTheme,
                  ),
                  child: const Text('Find'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _themeFilters.map(((String?, String) entry) {
                return ChoiceChip(
                  key: ValueKey<String>(
                    'master_theme_${entry.$1 ?? 'all'}',
                  ),
                  label: Text(entry.$2, style: const TextStyle(fontSize: 10.5)),
                  selected: ctrl.selectedTheme == entry.$1,
                  onSelected: (_) => ctrl.refreshArchive(
                    query: _searchController.text,
                    theme: entry.$1,
                  ),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: 8),
            if (ctrl.isLoading)
              const LinearProgressIndicator(
                key: ValueKey<String>('master_loading_bar'),
              )
            else if (ctrl.games.isEmpty)
              Text(
                'No matching master games found.',
                key: const ValueKey<String>('master_empty_text'),
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              )
            else if (game != null) ...<Widget>[
              DropdownButtonFormField<int>(
                key: const ValueKey<String>('master_game_dropdown'),
                initialValue: ctrl.selectedGameIndex.clamp(
                  0,
                  ctrl.games.length - 1,
                ),
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Annotated Classic',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: <DropdownMenuItem<int>>[
                  for (int i = 0; i < ctrl.games.length; i++)
                    DropdownMenuItem<int>(
                      value: i,
                      child: Text(
                        '${ctrl.games[i].title} (${ctrl.games[i].year})',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
                onChanged: (int? idx) {
                  if (idx != null) ctrl.selectGame(idx);
                },
              ),
              const SizedBox(height: 8),
              Container(
                key: const ValueKey<String>('master_summary_card'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${game.white} vs ${game.black} · ${game.result}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${game.event} (${game.year}) · ${game.opening}',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      step?.comment ?? game.summary,
                      key: const ValueKey<String>('master_annotation_text'),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  OutlinedButton(
                    key: const ValueKey<String>('master_step_prev_button'),
                    onPressed: ctrl.canStepPrevious ? ctrl.previousStep : null,
                    child: const Text('Prev'),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      step == null
                          ? 'Start (Ply 0/${game.moves.length})'
                          : '${step.moveNumberLabel} (${ctrl.stepIndex}/${game.moves.length})',
                      key: const ValueKey<String>('master_step_label'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    key: const ValueKey<String>('master_step_next_button'),
                    onPressed: ctrl.canStepNext ? ctrl.nextStep : null,
                    child: const Text('Next'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (ctrl.sessionController != null)
                FilledButton.tonalIcon(
                  key: const ValueKey<String>('master_load_into_session_button'),
                  onPressed: () async {
                    final bool ok =
                        await ctrl.loadSelectedIntoStudioSession();
                    if (ok) {
                      widget.onLoadedIntoSession?.call();
                    }
                  },
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Load Game into Analysis Studio'),
                ),
            ],
            const SizedBox(height: 12),
            Container(
              key: const ValueKey<String>('tablebase_lookup_card'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Endgame Tablebase Lookup',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: widget.theme.panelText,
                    ),
                  ),
                  SwitchListTile.adaptive(
                    key: const ValueKey<String>('tablebase_online_switch'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text(
                      'Opt-In Online Syzygy Probe (Lichess)',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: ctrl.onlineSyzygyEnabled,
                    onChanged: ctrl.setOnlineSyzygyEnabled,
                  ),
                  FilledButton.icon(
                    key: const ValueKey<String>('tablebase_probe_button'),
                    onPressed: ctrl.isProbingTablebase
                        ? null
                        : () => ctrl.probeTablebase(),
                    icon: const Icon(Icons.saved_search_outlined, size: 16),
                    label: Text(
                      ctrl.isProbingTablebase
                          ? 'Probing...'
                          : 'Probe Current Endgame FEN',
                    ),
                  ),
                  if (tb != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      'Provenance: ${tb.provenanceTag}',
                      key: const ValueKey<String>('tablebase_provenance_label'),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tb.summary,
                      key: const ValueKey<String>('tablebase_summary_label'),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    if (tb.topMoves.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: tb.topMoves
                            .map(
                              (TablebaseMoveCandidateDto m) => Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  '${m.san}: ${m.category}${m.dtz != null ? ' (DTZ ${m.dtz})' : ''}',
                                  style: const TextStyle(fontSize: 10.5),
                                ),
                              ),
                            )
                            .toList(growable: false),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            if (ctrl.errorMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                ctrl.errorMessage!,
                key: const ValueKey<String>('master_error_text'),
                style: TextStyle(fontSize: 11.5, color: scheme.error),
              ),
            ],
          ],
        );
      },
    );
  }
}

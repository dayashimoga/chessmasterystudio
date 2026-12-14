import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import 'master_games_controller.dart';
import 'master_games_models.dart';

enum _GmDetailSection { study, bookmarks, notes, packs }

/// Subphase 7.2.1 Searchable Grandmaster Games Studio, Concept/Era Browser,
/// Bookmarks, Personal Notes, Offline Era Pack Manager & Endgame Tablebase UI.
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
  final TextEditingController _noteController = TextEditingController();
  String _lastSyncedNoteKey = '';
  _GmDetailSection _activeSection = _GmDetailSection.study;

  static const List<(String?, String)> _themeFilters = <(String?, String)>[
    (null, 'All'),
    ('development', 'Development'),
    ('sacrifice', 'Sacrifice'),
    ('bishop_pair', 'Bishop Pair'),
    ('endgame', 'Endgame'),
  ];

  static const List<(String, String)> _conceptFilters = <(String, String)>[
    ('pin', 'Pin'),
    ('prophylaxis', 'Prophylaxis'),
    ('zugzwang', 'Zugzwang'),
    ('outpost', 'Outpost'),
    ('queenside_majority', 'Queenside Majority'),
    ('king_hunt', 'King Hunt'),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _syncNoteFieldIfNeeded(MasterGamesController ctrl) {
    final MasterGameEntryDto? game = ctrl.selectedGame;
    final String key = '${game?.id ?? ''}:${ctrl.stepIndex}';
    if (key != _lastSyncedNoteKey) {
      _lastSyncedNoteKey = key;
      final String target = ctrl.noteAtCurrentPly?.body ?? '';
      if (_noteController.text != target) {
        _noteController.text = target;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final MasterGamesController ctrl = widget.controller;

    return ListenableBuilder(
      listenable: ctrl,
      builder: (BuildContext context, Widget? _) {
        _syncNoteFieldIfNeeded(ctrl);
        final MasterGameEntryDto? game = ctrl.selectedGame;
        final MasterGameMoveStepDto? step = ctrl.currentStep;
        final EndgameTablebaseReportDto? tb = ctrl.tablebaseReport;

        return Column(
          key: const ValueKey<String>('master_games_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildHeader(scheme, ctrl),
            const SizedBox(height: 8),
            _buildSearchAndFilters(scheme, ctrl),
            const SizedBox(height: 8),
            if (ctrl.isLoading)
              const LinearProgressIndicator(
                key: ValueKey<String>('master_loading_bar'),
              )
            else if (ctrl.games.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: <Widget>[
                    Text(
                      'No matching master games found.',
                      key: const ValueKey<String>('master_empty_text'),
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (ctrl.hasActiveFilters) ...<Widget>[
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () {
                          _searchController.clear();
                          ctrl.clearFilters();
                        },
                        child: const Text('Reset All Filters'),
                      ),
                    ],
                  ],
                ),
              )
            else if (game != null) ...<Widget>[
              _buildBrowserList(scheme, ctrl, game),
              const SizedBox(height: 8),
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
              _buildStudyModeSelector(scheme, ctrl),
              const SizedBox(height: 8),
              _buildSummaryCard(scheme, ctrl, game, step),
              if (ctrl.isWhatIfActive) ...<Widget>[
                const SizedBox(height: 8),
                _buildWhatIfCard(scheme, ctrl),
              ],
              if (ctrl.studyMode == GmStudyMode.guessMove ||
                  ctrl.predictionFeedback != null) ...<Widget>[
                const SizedBox(height: 8),
                _buildPredictionCard(scheme, ctrl, game),
              ],
              const SizedBox(height: 8),
              _buildPlaybackRow(ctrl, game, step),
              if (game.sideLines.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                _buildVariationsCard(scheme, ctrl, game),
              ],
              const SizedBox(height: 8),
              _buildEngineCompareCard(scheme, ctrl),
              const SizedBox(height: 6),
              if (ctrl.sessionController != null)
                FilledButton.tonalIcon(
                  key: const ValueKey<String>(
                    'master_load_into_session_button',
                  ),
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
              const SizedBox(height: 10),
              _buildSectionSwitcher(scheme, ctrl),
              const SizedBox(height: 8),
              if (_activeSection == _GmDetailSection.bookmarks)
                _buildBookmarksCard(scheme, ctrl)
              else if (_activeSection == _GmDetailSection.notes)
                _buildNotesCard(scheme, ctrl)
              else if (_activeSection == _GmDetailSection.packs)
                _buildOfflinePacksCard(scheme, ctrl),
            ],
            if (_activeSection != _GmDetailSection.packs && game == null)
              _buildOfflinePacksCard(scheme, ctrl),
            const SizedBox(height: 10),
            _buildTablebaseCard(scheme, ctrl, tb),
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

  Widget _buildHeader(ColorScheme scheme, MasterGamesController ctrl) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Grandmaster Games Studio',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: widget.theme.panelText,
              ),
            ),
            Text(
              '${ctrl.completedGamesCount}/${ctrl.totalCatalogCount} Studied · ${ctrl.games.length} Shown',
              key: const ValueKey<String>('master_progress_badge'),
              style: TextStyle(
                fontSize: 11,
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              key: const ValueKey<String>('master_offline_packs_toggle'),
              tooltip: 'Offline Era Packs',
              onPressed: () => setState(() {
                _activeSection = _activeSection == _GmDetailSection.packs
                    ? _GmDetailSection.study
                    : _GmDetailSection.packs;
              }),
              icon: Icon(
                Icons.download_for_offline_outlined,
                color: _activeSection == _GmDetailSection.packs
                    ? scheme.primary
                    : widget.theme.panelText,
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
      ],
    );
  }

  Widget _buildSearchAndFilters(
    ColorScheme scheme,
    MasterGamesController ctrl,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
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
                  hintText: 'Search player, opening, ECO, or title...',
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
            if (ctrl.hasActiveFilters) ...<Widget>[
              const SizedBox(width: 4),
              IconButton(
                key: const ValueKey<String>('master_clear_filters_button'),
                tooltip: 'Clear all filters',
                onPressed: () {
                  _searchController.clear();
                  ctrl.clearFilters();
                },
                icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              ChoiceChip(
                key: const ValueKey<String>('master_era_all'),
                label: const Text('All Eras', style: TextStyle(fontSize: 10.5)),
                selected: ctrl.selectedEra == null,
                onSelected: (_) => ctrl.setEraFilter(null),
              ),
              for (final MasterGameEraDto era in MasterGameEraDto.values) ...<Widget>[
                const SizedBox(width: 5),
                ChoiceChip(
                  key: ValueKey<String>('master_era_${era.wireName}'),
                  label: Text(era.label, style: const TextStyle(fontSize: 10.5)),
                  selected: ctrl.selectedEra == era,
                  onSelected: (_) =>
                      ctrl.setEraFilter(ctrl.selectedEra == era ? null : era),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 5,
          runSpacing: 4,
          children: <Widget>[
            ..._themeFilters.map(((String?, String) entry) {
              return ChoiceChip(
                key: ValueKey<String>('master_theme_${entry.$1 ?? 'all'}'),
                label: Text(entry.$2, style: const TextStyle(fontSize: 10.5)),
                selected: ctrl.selectedTheme == entry.$1,
                onSelected: (_) => ctrl.refreshArchive(
                  query: _searchController.text,
                  theme: entry.$1,
                ),
              );
            }),
            ..._conceptFilters.map(((String, String) entry) {
              final bool selected = ctrl.selectedConcept == entry.$1;
              return FilterChip(
                key: ValueKey<String>('master_concept_${entry.$1}'),
                label: Text(entry.$2, style: const TextStyle(fontSize: 10.5)),
                selected: selected,
                onSelected: (_) =>
                    ctrl.setConceptFilter(selected ? null : entry.$1),
              );
            }),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            FilterChip(
              key: const ValueKey<String>('master_filter_bookmarked'),
              avatar: const Icon(Icons.bookmark_outline, size: 14),
              label: Text(
                'Bookmarked (${ctrl.allBookmarks.length})',
                style: const TextStyle(fontSize: 10.5),
              ),
              selected: ctrl.bookmarksOnly,
              onSelected: (bool v) => ctrl.setLocalFilters(bookmarksOnly: v),
            ),
            FilterChip(
              key: const ValueKey<String>('master_filter_completed'),
              avatar: const Icon(Icons.check_circle_outline, size: 14),
              label: Text(
                'Studied (${ctrl.completedGamesCount})',
                style: const TextStyle(fontSize: 10.5),
              ),
              selected: ctrl.completedOnly,
              onSelected: (bool v) => ctrl.setLocalFilters(completedOnly: v),
            ),
            FilterChip(
              key: const ValueKey<String>('master_filter_offline'),
              avatar: const Icon(Icons.offline_pin_outlined, size: 14),
              label: const Text(
                'Offline Ready',
                style: TextStyle(fontSize: 10.5),
              ),
              selected: ctrl.offlineDownloadedOnly,
              onSelected: (bool v) =>
                  ctrl.setLocalFilters(offlineDownloadedOnly: v),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBrowserList(
    ColorScheme scheme,
    MasterGamesController ctrl,
    MasterGameEntryDto selectedGame,
  ) {
    return Container(
      key: const ValueKey<String>('master_browser_list'),
      constraints: const BoxConstraints(maxHeight: 164),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        padding: const EdgeInsets.all(6),
        itemCount: ctrl.games.length,
        separatorBuilder: (_, _) => const SizedBox(height: 4),
        itemBuilder: (BuildContext context, int i) {
          final MasterGameEntryDto g = ctrl.games[i];
          final bool isSelected = g.id == selectedGame.id;
          final bool isCompleted =
              ctrl.progressForGame(g.id)?.completed ?? false;
          final int bmCount = ctrl.bookmarksForGame(g.id).length;
          final bool offlineReady = ctrl.isGameOfflineReady(g);

          return InkWell(
            key: ValueKey<String>('master_game_card_${g.id}'),
            borderRadius: BorderRadius.circular(6),
            onTap: () => ctrl.selectGame(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? scheme.primaryContainer.withValues(alpha: 0.55)
                    : scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isSelected ? scheme.primary : scheme.outlineVariant,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${g.white} vs ${g.black} (${g.year})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${g.era.label} · ${g.eco} · ${g.opening} · ${g.difficultyTier}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (offlineReady)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.offline_pin,
                        size: 14,
                        color: scheme.primary,
                      ),
                    ),
                  if (bmCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.bookmark,
                        size: 14,
                        color: scheme.secondary,
                      ),
                    ),
                  if (isCompleted)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.check_circle,
                        size: 14,
                        color: scheme.tertiary,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSummaryCard(
    ColorScheme scheme,
    MasterGamesController ctrl,
    MasterGameEntryDto game,
    MasterGameMoveStepDto? step,
  ) {
    final bool isCompleted = ctrl.selectedProgress?.completed ?? false;
    return Container(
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
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${game.white} vs ${game.black} · ${game.result}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey<String>('master_bookmark_toggle_button'),
                tooltip: ctrl.isCurrentPlyBookmarked
                    ? 'Remove Bookmark'
                    : 'Bookmark This Ply',
                onPressed: () => ctrl.toggleBookmarkAtCurrentPly(),
                icon: Icon(
                  ctrl.isCurrentPlyBookmarked
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                  size: 18,
                  color: ctrl.isCurrentPlyBookmarked
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
              ),
              IconButton(
                key: const ValueKey<String>('master_mark_completed_button'),
                tooltip: isCompleted ? 'Marked Studied' : 'Mark Game Studied',
                onPressed: ctrl.toggleSelectedGameCompleted,
                icon: Icon(
                  isCompleted
                      ? Icons.check_circle
                      : Icons.check_circle_outline,
                  size: 18,
                  color: isCompleted
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          Text(
            '${game.event} (${game.year}) · ${game.opening} · ${game.era.label} · ${game.difficultyTier}',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Text(
            step?.comment ?? game.summary,
            key: const ValueKey<String>('master_annotation_text'),
            style: const TextStyle(fontSize: 11.5),
          ),
          if (game.concepts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: game.concepts
                  .take(4)
                  .map(
                    (String tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.secondaryContainer.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          fontSize: 10,
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
          if (game.sourceAttribution.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              game.sourceAttribution,
              style: TextStyle(
                fontSize: 10,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStudyModeSelector(
    ColorScheme scheme,
    MasterGamesController ctrl,
  ) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final GmStudyMode mode in GmStudyMode.values)
          ChoiceChip(
            key: ValueKey<String>('master_mode_${mode.wireName}'),
            label: Text(mode.label, style: const TextStyle(fontSize: 11)),
            selected: ctrl.studyMode == mode,
            onSelected: (_) => ctrl.setStudyMode(mode),
          ),
        ActionChip(
          key: const ValueKey<String>('master_start_what_if_button'),
          avatar: const Icon(Icons.alt_route, size: 14),
          label: const Text('What-If Here', style: TextStyle(fontSize: 11)),
          onPressed: () => ctrl.setStudyMode(GmStudyMode.freeAnalysis),
        ),
      ],
    );
  }

  Widget _buildWhatIfCard(
    ColorScheme scheme,
    MasterGamesController ctrl,
  ) {
    final String lineText = ctrl.whatIfSanLine.isEmpty
        ? 'Play legal moves on the board to explore a temporary branch.'
        : ctrl.whatIfSanLine.join(' ');
    return Container(
      key: const ValueKey<String>('master_what_if_card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.tertiary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Isolated What-If Branch (anchored at Ply ${ctrl.whatIfBasePly})',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(lineText, style: const TextStyle(fontSize: 11.5)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              OutlinedButton(
                key: const ValueKey<String>('master_what_if_undo_button'),
                onPressed: ctrl.whatIfSanLine.isEmpty ? null : ctrl.undoWhatIfMove,
                child: const Text('Undo Move'),
              ),
              FilledButton.tonal(
                key: const ValueKey<String>('master_what_if_exit_button'),
                onPressed: ctrl.exitWhatIf,
                child: const Text('Exit What-If'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPredictionCard(
    ColorScheme scheme,
    MasterGamesController ctrl,
    MasterGameEntryDto game,
  ) {
    final MasterGamePredictionPointDto? pred = ctrl.activePredictionPoint;
    final GmPredictionFeedbackDto? fb = ctrl.predictionFeedback;
    final GmGameProgressDto? prog = ctrl.selectedProgress;
    final int attempts = prog?.predictionAttempts ?? 0;
    final int correct = prog?.predictionCorrect ?? 0;
    final String scoreLabel = attempts == 0
        ? 'Score: 0/0'
        : 'Score: $correct/$attempts (${(prog?.accuracyPct ?? 0).toStringAsFixed(0)}%)';

    return Container(
      key: const ValueKey<String>('master_prediction_card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              Text(
                'Guess the GM Move · $scoreLabel',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              TextButton(
                key: const ValueKey<String>('master_next_prediction_button'),
                onPressed: game.predictionPoints.isEmpty
                    ? null
                    : ctrl.jumpToNextPrediction,
                child: const Text('Next Challenge'),
              ),
            ],
          ),
          if (pred != null) ...<Widget>[
            Text(
              'Ply ${pred.ply} (${pred.sideToMove}): ${pred.prompt}',
              style: const TextStyle(fontSize: 11.5),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  key: const ValueKey<String>('master_hint_button'),
                  onPressed: ctrl.revealedHintCount >= pred.hints.length
                      ? null
                      : ctrl.revealNextHint,
                  icon: const Icon(Icons.lightbulb_outline, size: 15),
                  label: Text(
                    'Hint (${ctrl.revealedHintCount}/${pred.hints.length})',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Play your candidate move directly on the board.',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            for (int i = 0; i < ctrl.revealedHintCount; i++)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Hint ${i + 1}: ${pred.hints[i]}',
                  key: ValueKey<String>('master_hint_text_$i'),
                  style: TextStyle(fontSize: 11, color: scheme.primary),
                ),
              ),
          ] else if (fb == null) ...<Widget>[
            Text(
              game.predictionPoints.isEmpty
                  ? 'No curated checkpoints in this classic.'
                  : 'Tap "Next Challenge" to jump directly to a critical GM decision.',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
          if (fb != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              fb.status == GmPredictionStatus.correct
                  ? '${fb.matchedAlternative ? 'Strong alternative!' : 'Exact GM move: ${fb.targetSan}!'} ${fb.rationale} (${fb.annotationSource})'
                  : 'Played ${fb.submittedUci}. Not the GM choice — check the hint and try again!',
              key: const ValueKey<String>('master_prediction_feedback'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: fb.status == GmPredictionStatus.correct
                    ? scheme.primary
                    : scheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVariationsCard(
    ColorScheme scheme,
    MasterGamesController ctrl,
    MasterGameEntryDto game,
  ) {
    final MasterGameVariationLineDto? activeVar = ctrl.activeVariation;
    return Container(
      key: const ValueKey<String>('master_variations_card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              const Text(
                'Annotated Side Variations',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              if (activeVar != null)
                TextButton(
                  key: const ValueKey<String>('master_variation_exit_button'),
                  onPressed: ctrl.exitVariation,
                  child: const Text('Return to Mainline'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: game.sideLines
                .map(
                  (MasterGameVariationLineDto line) => ChoiceChip(
                    key: ValueKey<String>('master_variation_button_${line.id}'),
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 188),
                      child: Text(
                        line.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5),
                      ),
                    ),
                    selected: activeVar?.id == line.id,
                    onSelected: (_) => activeVar?.id == line.id
                        ? ctrl.exitVariation()
                        : ctrl.enterVariation(line),
                  ),
                )
                .toList(growable: false),
          ),
        ],
      ),
    );
  }

  Widget _buildEngineCompareCard(
    ColorScheme scheme,
    MasterGamesController ctrl,
  ) {
    final GmEngineCompareDto? cmp = ctrl.engineCompare;
    return Container(
      key: const ValueKey<String>('master_engine_compare_card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              const Text(
                'Stockfish Engine Comparison',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              FilledButton.tonalIcon(
                key: const ValueKey<String>('master_engine_compare_button'),
                onPressed:
                    ctrl.isComparingEngine ? null : ctrl.compareWithEngine,
                icon: const Icon(Icons.memory_outlined, size: 15),
                label: Text(ctrl.isComparingEngine ? 'Analyzing...' : 'Compare'),
              ),
            ],
          ),
          if (cmp != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Provenance: ${cmp.provenanceTag}',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: cmp.isAvailable ? scheme.primary : scheme.error,
              ),
            ),
            const SizedBox(height: 2),
            Text(cmp.summary, style: const TextStyle(fontSize: 11.5)),
          ],
        ],
      ),
    );
  }

  Widget _buildPlaybackRow(
    MasterGamesController ctrl,
    MasterGameEntryDto game,
    MasterGameMoveStepDto? step,
  ) {
    final MasterGameVariationLineDto? activeVar = ctrl.activeVariation;
    final String labelText;
    if (ctrl.isWhatIfActive) {
      labelText =
          'What-If +${ctrl.whatIfSanLine.length} (from Ply ${ctrl.whatIfBasePly})';
    } else if (activeVar != null) {
      labelText = step == null
          ? '${activeVar.title} (Start)'
          : '${step.moveNumberLabel} (Var ${ctrl.variationStepIndex}/${activeVar.steps.length})';
    } else {
      labelText = step == null
          ? 'Start (Ply 0/${game.moves.length})'
          : '${step.moveNumberLabel} (${ctrl.stepIndex}/${game.moves.length})';
    }

    return Row(
      children: <Widget>[
        OutlinedButton(
          key: const ValueKey<String>('master_step_prev_button'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: const Size(0, 36),
          ),
          onPressed: ctrl.canStepPrevious ? ctrl.previousStep : null,
          child: const Text('Prev'),
        ),
        const SizedBox(width: 4),
        IconButton(
          key: const ValueKey<String>('master_autoplay_button'),
          visualDensity: VisualDensity.compact,
          tooltip: ctrl.isAutoPlaying ? 'Pause Auto-Play' : 'Auto-Play Moves',
          onPressed: (!ctrl.canStepNext && !ctrl.isAutoPlaying)
              ? null
              : ctrl.toggleAutoPlay,
          icon: Icon(
            ctrl.isAutoPlaying
                ? Icons.pause_circle_outline
                : Icons.play_circle_outline,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            labelText,
            key: const ValueKey<String>('master_step_label'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 4),
        OutlinedButton(
          key: const ValueKey<String>('master_step_next_button'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: const Size(0, 36),
          ),
          onPressed: ctrl.canStepNext ? ctrl.nextStep : null,
          child: const Text('Next'),
        ),
      ],
    );
  }

  Widget _buildSectionSwitcher(
    ColorScheme scheme,
    MasterGamesController ctrl,
  ) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        ChoiceChip(
          key: const ValueKey<String>('master_tab_study'),
          label: const Text('Overview', style: TextStyle(fontSize: 11)),
          selected: _activeSection == _GmDetailSection.study,
          onSelected: (_) =>
              setState(() => _activeSection = _GmDetailSection.study),
        ),
        ChoiceChip(
          key: const ValueKey<String>('master_tab_bookmarks'),
          label: Text(
            'Bookmarks (${ctrl.bookmarksForSelectedGame.length})',
            style: const TextStyle(fontSize: 11),
          ),
          selected: _activeSection == _GmDetailSection.bookmarks,
          onSelected: (_) =>
              setState(() => _activeSection = _GmDetailSection.bookmarks),
        ),
        ChoiceChip(
          key: const ValueKey<String>('master_tab_notes'),
          label: Text(
            'Notes (${ctrl.notesForSelectedGame.length})',
            style: const TextStyle(fontSize: 11),
          ),
          selected: _activeSection == _GmDetailSection.notes,
          onSelected: (_) =>
              setState(() => _activeSection = _GmDetailSection.notes),
        ),
        ChoiceChip(
          key: const ValueKey<String>('master_tab_packs'),
          label: const Text('Offline Packs', style: TextStyle(fontSize: 11)),
          selected: _activeSection == _GmDetailSection.packs,
          onSelected: (_) =>
              setState(() => _activeSection = _GmDetailSection.packs),
        ),
      ],
    );
  }

  Widget _buildBookmarksCard(
    ColorScheme scheme,
    MasterGamesController ctrl,
  ) {
    final List<GmGameBookmarkDto> bms = ctrl.bookmarksForSelectedGame;
    return Container(
      key: const ValueKey<String>('master_bookmarks_list'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Position Bookmarks',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => ctrl.toggleBookmarkAtCurrentPly(),
                icon: const Icon(Icons.bookmark_add_outlined, size: 15),
                label: Text(
                  ctrl.isCurrentPlyBookmarked
                      ? 'Unbookmark Ply ${ctrl.stepIndex}'
                      : 'Add Ply ${ctrl.stepIndex}',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (bms.isEmpty)
            Text(
              'No bookmarks in this classic yet.',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            )
          else
            ...bms.map(
              (GmGameBookmarkDto bm) => ListTile(
                key: ValueKey<String>('master_bookmark_item_${bm.bookmarkId}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(bm.label, style: const TextStyle(fontSize: 12)),
                subtitle: Text(
                  'Ply ${bm.ply}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                onTap: () => ctrl.jumpToStep(bm.ply),
                trailing: IconButton(
                  key: ValueKey<String>(
                    'master_bookmark_delete_${bm.bookmarkId}',
                  ),
                  icon: const Icon(Icons.delete_outline, size: 17),
                  onPressed: () => ctrl.deleteBookmark(bm.bookmarkId),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNotesCard(
    ColorScheme scheme,
    MasterGamesController ctrl,
  ) {
    final List<GmGameNoteDto> gameNotes = ctrl.notesForSelectedGame;
    return Container(
      key: const ValueKey<String>('master_notes_list'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Personal Study Note (Ply ${ctrl.stepIndex})',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const ValueKey<String>('master_note_input'),
            controller: _noteController,
            maxLines: 3,
            style: TextStyle(color: widget.theme.panelText, fontSize: 12),
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
              hintText: 'Write tactical or strategic takeaway for this ply...',
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              key: const ValueKey<String>('master_save_note_button'),
              onPressed: () => ctrl.saveNoteAtCurrentPly(_noteController.text),
              icon: const Icon(Icons.save_outlined, size: 16),
              label: const Text('Save Note'),
            ),
          ),
          if (gameNotes.isNotEmpty) ...<Widget>[
            const Divider(height: 14),
            ...gameNotes.map(
              (GmGameNoteDto note) => ListTile(
                key: ValueKey<String>('master_note_item_${note.noteId}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  note.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
                subtitle: Text(
                  'Ply ${note.ply}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                onTap: () => ctrl.jumpToStep(note.ply),
                trailing: IconButton(
                  key: ValueKey<String>('master_note_delete_${note.noteId}'),
                  icon: const Icon(Icons.delete_outline, size: 17),
                  onPressed: () => ctrl.deleteNote(note.noteId),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOfflinePacksCard(
    ColorScheme scheme,
    MasterGamesController ctrl,
  ) {
    final List<GmOfflinePackDto> packs = ctrl.offlinePacks;
    return Container(
      key: const ValueKey<String>('master_offline_packs_card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Offline Classical Era Packs',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Store era collections offline inside local SQLite storage.',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          ...packs.map(
            (GmOfflinePackDto pack) {
              final String kb =
                  (pack.bytesSize / 1024).clamp(1, 9999).toStringAsFixed(1);
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(pack.title, style: const TextStyle(fontSize: 12)),
                subtitle: Text(
                  '${pack.gameCount} classics · ~$kb KB',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                trailing: Switch.adaptive(
                  key: ValueKey<String>(
                    'master_offline_pack_toggle_${pack.era.wireName}',
                  ),
                  value: pack.downloaded,
                  onChanged: (_) => ctrl.toggleOfflinePack(pack.era),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTablebaseCard(
    ColorScheme scheme,
    MasterGamesController ctrl,
    EndgameTablebaseReportDto? tb,
  ) {
    return Container(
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
            onPressed: ctrl.isProbingTablebase ? null : () => ctrl.probeTablebase(),
            icon: const Icon(Icons.saved_search_outlined, size: 16),
            label: Text(
              ctrl.isProbingTablebase ? 'Probing...' : 'Probe Current Endgame FEN',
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
    );
  }
}

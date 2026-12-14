import 'dart:async';

import 'package:flutter/material.dart';

import '../board/board_theme.dart';
import 'prep_notebook_controller.dart';
import 'prep_notebook_models.dart';

enum _PrepSubTab {
  opponentPrep,
  deepCalculation,
  studyNotebook,
}

/// Stage 9.3 panel hosting Opponent PGN Preparation Studio, Ephemeral Deep
/// Calculation Tree verification, and Personal Study Notebook.
class PrepNotebookPanel extends StatefulWidget {
  const PrepNotebookPanel({
    super.key,
    required this.controller,
    required this.theme,
    required this.activeBoardFen,
    this.onLoadPgnToBoard,
    this.onLoadFenToBoard,
    this.onImportToRepertoire,
    this.onExportOpeningToFsrs,
    this.onExportAllOpeningsToFsrs,
    this.onClose,
  });

  final PrepNotebookController controller;
  final StudioBoardTheme theme;
  final String activeBoardFen;
  final Future<void> Function(String pgn)? onLoadPgnToBoard;
  final Future<void> Function(String fen)? onLoadFenToBoard;
  final Future<void> Function(String name, String pgn)? onImportToRepertoire;
  final Future<void> Function(String targetOpponent, OpponentOpeningStatDto stat)?
      onExportOpeningToFsrs;
  final Future<void> Function(OpponentPgnDossierDto dossier)?
      onExportAllOpeningsToFsrs;
  final VoidCallback? onClose;

  @override
  State<PrepNotebookPanel> createState() => _PrepNotebookPanelState();
}

class _PrepNotebookPanelState extends State<PrepNotebookPanel> {
  _PrepSubTab _subTab = _PrepSubTab.opponentPrep;

  late final TextEditingController _opponentController;
  late final TextEditingController _pgnController;

  late final TextEditingController _branch1LabelController;
  late final TextEditingController _branch1MovesController;
  late final TextEditingController _branch2LabelController;
  late final TextEditingController _branch2MovesController;

  late final TextEditingController _noteSearchController;
  late final TextEditingController _noteTitleController;
  late final TextEditingController _noteTagController;
  late final TextEditingController _noteFenController;
  late final TextEditingController _noteLinePgnController;
  late final TextEditingController _noteBodyController;

  @override
  void initState() {
    super.initState();
    _opponentController = TextEditingController(
      text: widget.controller.targetOpponent,
    );
    _pgnController = TextEditingController(
      text: widget.controller.samplePgn,
    );

    _branch1LabelController = TextEditingController(text: 'Main forcing line');
    _branch1MovesController = TextEditingController(
      text: 'e4 e5 Nf3 Nc6 Bb5 a6',
    );
    _branch2LabelController = TextEditingController(text: 'Sharp gambit');
    _branch2MovesController = TextEditingController(
      text: 'e4 e5 f4 exf4',
    );

    _noteSearchController = TextEditingController();
    _noteTitleController = TextEditingController();
    _noteTagController = TextEditingController(text: 'Opening');
    _noteFenController = TextEditingController(text: widget.activeBoardFen);
    _noteLinePgnController = TextEditingController();
    _noteBodyController = TextEditingController();
  }

  @override
  void didUpdateWidget(covariant PrepNotebookPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeBoardFen != oldWidget.activeBoardFen &&
        _noteFenController.text == oldWidget.activeBoardFen) {
      _noteFenController.text = widget.activeBoardFen;
    }
  }

  @override
  void dispose() {
    _opponentController.dispose();
    _pgnController.dispose();
    _branch1LabelController.dispose();
    _branch1MovesController.dispose();
    _branch2LabelController.dispose();
    _branch2MovesController.dispose();
    _noteSearchController.dispose();
    _noteTitleController.dispose();
    _noteTagController.dispose();
    _noteFenController.dispose();
    _noteLinePgnController.dispose();
    _noteBodyController.dispose();
    super.dispose();
  }

  List<String> _parseMovesInput(String raw) {
    return raw
        .split(RegExp(r'[\s,]+'))
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> _handleLoadSample() async {
    final String? pgn = await widget.controller.loadSampleOpponentPgn(
      analyzeImmediately: true,
    );
    if (pgn != null && mounted) {
      setState(() {
        _opponentController.text = widget.controller.targetOpponent;
        _pgnController.text = pgn;
      });
    }
  }

  Future<void> _handleAnalyzePgn() async {
    await widget.controller.analyzeOpponentPgn(
      targetOpponent: _opponentController.text,
      multiPgn: _pgnController.text,
    );
  }

  Future<void> _handleVerifyCalculation() async {
    final List<CalculationBranchInputDto> branches =
        <CalculationBranchInputDto>[];
    final List<String> m1 = _parseMovesInput(_branch1MovesController.text);
    if (m1.isNotEmpty) {
      branches.add(
        CalculationBranchInputDto(
          label: _branch1LabelController.text.trim().isEmpty
              ? 'Line 1'
              : _branch1LabelController.text.trim(),
          moves: m1,
        ),
      );
    }
    final List<String> m2 = _parseMovesInput(_branch2MovesController.text);
    if (m2.isNotEmpty) {
      branches.add(
        CalculationBranchInputDto(
          label: _branch2LabelController.text.trim().isEmpty
              ? 'Line 2'
              : _branch2LabelController.text.trim(),
          moves: m2,
        ),
      );
    }
    await widget.controller.verifyDeepCalculation(
      rootFen: widget.activeBoardFen,
      branches: branches,
    );
  }

  Future<void> _handleSaveNote() async {
    final String linePgn = _noteLinePgnController.text.trim();
    final StudyNotebookNoteDto? saved =
        await widget.controller.saveValidatedNote(
      id: '',
      title: _noteTitleController.text,
      fen: _noteFenController.text.trim().isEmpty
          ? widget.activeBoardFen
          : _noteFenController.text.trim(),
      tag: _noteTagController.text,
      body: _noteBodyController.text,
      linePgn: linePgn.isEmpty ? null : linePgn,
    );
    if (saved != null && mounted) {
      setState(() {
        _noteTitleController.clear();
        _noteBodyController.clear();
        _noteLinePgnController.clear();
      });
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
          key: const ValueKey<String>('prep_notebook_panel'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Prep Studio & Notebook',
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
                    key: const ValueKey<String>('prep_notebook_close_button'),
                    onPressed: widget.onClose,
                    icon: Icon(Icons.close, color: mutedText),
                    tooltip: 'Close Prep Studio',
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                ChoiceChip(
                  key: const ValueKey<String>('prep_tab_opponent'),
                  label: const Text('Opponent Prep'),
                  selected: _subTab == _PrepSubTab.opponentPrep,
                  onSelected: (_) => setState(() {
                    _subTab = _PrepSubTab.opponentPrep;
                  }),
                ),
                ChoiceChip(
                  key: const ValueKey<String>('prep_tab_calculation'),
                  label: const Text('Deep Calc'),
                  selected: _subTab == _PrepSubTab.deepCalculation,
                  onSelected: (_) => setState(() {
                    _subTab = _PrepSubTab.deepCalculation;
                  }),
                ),
                ChoiceChip(
                  key: const ValueKey<String>('prep_tab_notebook'),
                  label: const Text('Notebook'),
                  selected: _subTab == _PrepSubTab.studyNotebook,
                  onSelected: (_) => setState(() {
                    _subTab = _PrepSubTab.studyNotebook;
                  }),
                ),
              ],
            ),
            if (err != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey<String>('prep_error_banner'),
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
                key: const ValueKey<String>('prep_status_banner'),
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
              _PrepSubTab.opponentPrep => _buildOpponentPrepTab(theme, mutedText),
              _PrepSubTab.deepCalculation =>
                _buildDeepCalcTab(theme, mutedText),
              _PrepSubTab.studyNotebook => _buildNotebookTab(theme, mutedText),
            },
          ],
        );
      },
    );
  }

  Widget _buildOpponentPrepTab(StudioBoardTheme theme, Color mutedText) {
    final OpponentPgnDossierDto? dossier = widget.controller.dossier;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('prep_opponent_field'),
          controller: _opponentController,
          decoration: const InputDecoration(
            labelText: 'Target Opponent Name',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('prep_pgn_input_field'),
          controller: _pgnController,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Multi-Game PGN Corpus',
            hintText: 'Paste 1 or more [Event ...] PGNs here',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            OutlinedButton.icon(
              key: const ValueKey<String>('prep_load_sample_button'),
              onPressed: _handleLoadSample,
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Load Sample Dossier'),
            ),
            FilledButton.icon(
              key: const ValueKey<String>('prep_analyze_pgn_button'),
              onPressed: _handleAnalyzePgn,
              icon: const Icon(Icons.analytics_outlined, size: 18),
              label: const Text('Analyze PGN'),
            ),
          ],
        ),
        if (dossier != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            key: const ValueKey<String>('prep_dossier_summary_card'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.panelSurface.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: mutedText.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Dossier: ${dossier.targetOpponent} (${dossier.totalGames} games)',
                  style: TextStyle(
                    color: theme.panelText,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'White: ${dossier.whiteGames}  |  Black: ${dossier.blackGames}  |  Score: ${dossier.overallScorePct.toStringAsFixed(1)}%',
                  style: TextStyle(color: mutedText, fontSize: 12),
                ),
                for (final String note in dossier.prepNotes) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    '• $note',
                    style: TextStyle(color: theme.panelText, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 8),
                for (int i = 0; i < dossier.topOpenings.length; i++)
                  _buildOpeningRow(
                    theme,
                    mutedText,
                    dossier.targetOpponent,
                    i,
                    dossier.topOpenings[i],
                  ),
                if (widget.onExportAllOpeningsToFsrs != null &&
                    dossier.topOpenings.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey<String>('prep_export_all_fsrs_button'),
                    onPressed: () {
                      unawaited(widget.onExportAllOpeningsToFsrs!(dossier));
                    },
                    icon: const Icon(Icons.bolt_outlined, size: 16),
                    label: const Text('Export All Openings -> FSRS Drills'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildOpeningRow(
    StudioBoardTheme theme,
    Color mutedText,
    String targetOpponent,
    int index,
    OpponentOpeningStatDto stat,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            stat.lineSan,
            style: TextStyle(
              color: theme.panelText,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
            ),
          ),
          Text(
            '${stat.gamesCount}g (+${stat.wins} =${stat.draws} -${stat.losses}) • ${stat.scorePct.toStringAsFixed(1)}%',
            style: TextStyle(color: mutedText, fontSize: 11.5),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              TextButton(
                key: ValueKey<String>('prep_load_opening_$index'),
                onPressed: () {
                  final Future<void> Function(String pgn)? cb =
                      widget.onLoadPgnToBoard;
                  if (cb != null) {
                    unawaited(cb(stat.samplePgn));
                  } else {
                    unawaited(
                      widget.controller.loadPgnIntoSession(stat.samplePgn),
                    );
                  }
                },
                child: const Text('Load Game'),
              ),
              if (widget.onImportToRepertoire != null)
                TextButton(
                  key: ValueKey<String>('prep_send_repertoire_$index'),
                  onPressed: () {
                    unawaited(
                      widget.onImportToRepertoire!(
                        'Prep ($targetOpponent): ${stat.lineSan}',
                        stat.samplePgn,
                      ),
                    );
                  },
                  child: const Text('→ Repertoire'),
                ),
              if (widget.onExportOpeningToFsrs != null)
                TextButton(
                  key: ValueKey<String>('prep_export_fsrs_$index'),
                  onPressed: () {
                    unawaited(
                      widget.onExportOpeningToFsrs!(targetOpponent, stat),
                    );
                  },
                  child: const Text('→ FSRS Drill'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDeepCalcTab(StudioBoardTheme theme, Color mutedText) {
    final DeepCalculationReportDto? report =
        widget.controller.calculationReport;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Root FEN (non-mutating ephemeral verification):',
          style: TextStyle(color: mutedText, fontSize: 11.5),
        ),
        const SizedBox(height: 2),
        SelectableText(
          widget.activeBoardFen,
          style: TextStyle(
            color: theme.panelText,
            fontSize: 11.5,
            fontFamily: 'monospace',
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('calc_branch_1_label'),
          controller: _branch1LabelController,
          decoration: const InputDecoration(
            labelText: 'Branch 1 Label',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey<String>('calc_branch_1_moves'),
          controller: _branch1MovesController,
          decoration: const InputDecoration(
            labelText: 'Branch 1 SAN/UCI Moves',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('calc_branch_2_label'),
          controller: _branch2LabelController,
          decoration: const InputDecoration(
            labelText: 'Branch 2 Label',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey<String>('calc_branch_2_moves'),
          controller: _branch2MovesController,
          decoration: const InputDecoration(
            labelText: 'Branch 2 SAN/UCI Moves',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const ValueKey<String>('calc_verify_button'),
          onPressed: _handleVerifyCalculation,
          icon: const Icon(Icons.fact_check_outlined, size: 18),
          label: const Text('Verify Calculation Tree'),
        ),
        if (report != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            report.summary,
            key: const ValueKey<String>('calc_report_summary'),
            style: TextStyle(
              color: theme.panelText,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < report.branches.length; i++)
            _buildCalcBranchCard(theme, i, report.branches[i]),
        ],
      ],
    );
  }

  Widget _buildCalcBranchCard(
    StudioBoardTheme theme,
    int index,
    CalculationBranchReportDto branch,
  ) {
    final String statusBadge = branch.endsInCheckmate
        ? 'CHECKMATE'
        : branch.valid
            ? (branch.endsInCheck ? 'VALID (CHECK)' : 'LEGAL')
            : 'ILLEGAL';
    return Container(
      key: ValueKey<String>('calc_branch_result_$index'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.panelSurface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: (branch.valid ? Colors.green : Colors.red)
              .withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${branch.label} — $statusBadge (${branch.depthPlies} ply)',
            style: TextStyle(
              color: theme.panelText,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
          if (branch.normalizedSan.isNotEmpty)
            Text(
              'SAN: ${branch.normalizedSan.join(' ')}',
              style: TextStyle(color: theme.panelText, fontSize: 12),
            ),
          if (branch.errorMessage != null)
            Text(
              branch.errorMessage!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 11.5),
            ),
        ],
      ),
    );
  }

  Widget _buildNotebookTab(StudioBoardTheme theme, Color mutedText) {
    final List<StudyNotebookNoteDto> visibleNotes =
        widget.controller.filteredNotes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          key: const ValueKey<String>('notebook_search_field'),
          controller: _noteSearchController,
          onChanged: widget.controller.setNoteSearchQuery,
          decoration: const InputDecoration(
            labelText: 'Search Study Notes',
            prefixIcon: Icon(Icons.search, size: 18),
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('notebook_title_field'),
          controller: _noteTitleController,
          decoration: const InputDecoration(
            labelText: 'Note Title',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const ValueKey<String>('notebook_tag_field'),
                controller: _noteTagController,
                decoration: const InputDecoration(
                  labelText: 'Tag',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 6),
            TextButton(
              key: const ValueKey<String>('notebook_use_board_fen_button'),
              onPressed: () {
                _noteFenController.text = widget.activeBoardFen;
              },
              child: const Text('Sync Board FEN'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey<String>('notebook_fen_field'),
          controller: _noteFenController,
          decoration: const InputDecoration(
            labelText: 'Anchored FEN',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey<String>('notebook_line_pgn_field'),
          controller: _noteLinePgnController,
          decoration: const InputDecoration(
            labelText: 'Optional Illustrative Line PGN',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey<String>('notebook_body_field'),
          controller: _noteBodyController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Study Commentary',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const ValueKey<String>('notebook_save_button'),
          onPressed: _handleSaveNote,
          icon: const Icon(Icons.bookmark_add_outlined, size: 18),
          label: const Text('Validate & Save Note'),
        ),
        const SizedBox(height: 10),
        if (visibleNotes.isEmpty)
          Text(
            'No matching study notes yet. Validate and save a note anchored to any FEN.',
            style: TextStyle(color: mutedText, fontSize: 12),
          )
        else
          for (int i = 0; i < visibleNotes.length; i++)
            _buildNoteCard(theme, mutedText, i, visibleNotes[i]),
      ],
    );
  }

  Widget _buildNoteCard(
    StudioBoardTheme theme,
    Color mutedText,
    int index,
    StudyNotebookNoteDto note,
  ) {
    return Container(
      key: ValueKey<String>('notebook_note_card_$index'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.panelSurface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: mutedText.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${note.title} [${note.tag}]',
                  style: TextStyle(
                    color: theme.panelText,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
              TextButton(
                key: ValueKey<String>('notebook_load_fen_$index'),
                onPressed: () {
                  final Future<void> Function(String fen)? cb =
                      widget.onLoadFenToBoard;
                  if (cb != null) {
                    unawaited(cb(note.fen));
                  } else {
                    unawaited(widget.controller.jumpBoardToNoteFen(note));
                  }
                },
                child: const Text('Load FEN'),
              ),
              IconButton(
                key: ValueKey<String>('notebook_delete_$index'),
                onPressed: () => widget.controller.deleteNote(note.id),
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: mutedText,
                ),
                tooltip: 'Delete note',
              ),
            ],
          ),
          Text(
            note.body,
            style: TextStyle(color: theme.panelText, fontSize: 12),
          ),
          if (note.linePgn != null)
            Text(
              'Line: ${note.linePgn}',
              style: TextStyle(color: mutedText, fontSize: 11.5),
            ),
        ],
      ),
    );
  }
}

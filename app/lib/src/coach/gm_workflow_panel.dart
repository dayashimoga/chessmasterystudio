import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../engine/engine_controller.dart';
import 'coach_adapter.dart';
import 'coach_models.dart';

/// Structured 4-step Think-Like-a-GM decision protocol widget (`REQUIREMENTS.md` FR-05):
/// 1. Position Threat & Structure Scan
/// 2. Candidate Move Selection (1–5 Rust-legal moves)
/// 3. Opponent Resource Check (checks, captures, promotions)
/// 4. Pre-Commit Blunder Check & Transaction Commit
class GmWorkflowPanel extends StatefulWidget {
  const GmWorkflowPanel({
    super.key,
    required this.bridge,
    required this.snapshot,
    required this.legalMoves,
    required this.engineController,
    required this.highlightedSquares,
    required this.onHighlightSquares,
    this.onCommitMove,
  });

  final StudioBridge bridge;
  final BoardSnapshotDto? snapshot;
  final List<LegalMoveDto> legalMoves;
  final EngineController engineController;
  final Set<String> highlightedSquares;
  final ValueChanged<Set<String>> onHighlightSquares;
  final Future<void> Function(
    String from,
    String to,
    PieceKindDto? promotion,
  )? onCommitMove;

  @override
  State<GmWorkflowPanel> createState() => _GmWorkflowPanelState();
}

class _GmWorkflowPanelState extends State<GmWorkflowPanel> {
  final List<String> _selectedCandidateUcis = <String>[];
  String? _chosenUci;
  bool _loading = false;
  bool _committing = false;
  String? _error;
  GmWorkflowReportDto? _report;
  String? _evaluatedFen;
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    _syncCandidatesWithLegalMoves();
  }

  @override
  void didUpdateWidget(covariant GmWorkflowPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.legalMoves, widget.legalMoves) ||
        oldWidget.snapshot?.fen != widget.snapshot?.fen) {
      _syncCandidatesWithLegalMoves();
      if (oldWidget.snapshot?.fen != widget.snapshot?.fen) {
        _error = null;
      }
    }
  }

  void _syncCandidatesWithLegalMoves() {
    final Set<String> legalSet =
        widget.legalMoves.map((LegalMoveDto m) => m.uci).toSet();
    _selectedCandidateUcis.removeWhere((String uci) => !legalSet.contains(uci));
    if (_chosenUci != null && !_selectedCandidateUcis.contains(_chosenUci)) {
      _chosenUci =
          _selectedCandidateUcis.isNotEmpty ? _selectedCandidateUcis.first : null;
    }
  }

  void _toggleCandidate(String uci) {
    setState(() {
      if (_selectedCandidateUcis.contains(uci)) {
        _selectedCandidateUcis.remove(uci);
        if (_chosenUci == uci) {
          _chosenUci = _selectedCandidateUcis.isNotEmpty
              ? _selectedCandidateUcis.first
              : null;
        }
      } else if (_selectedCandidateUcis.length < 5) {
        _selectedCandidateUcis.add(uci);
        _chosenUci ??= uci;
      } else {
        _error = 'You can compare up to 5 candidate moves per GM cycle.';
      }
    });
  }

  Future<void> _runGmWorkflow({String? overrideChosenUci}) async {
    final BoardSnapshotDto? snap = widget.snapshot;
    if (snap == null) return;
    if (_selectedCandidateUcis.isEmpty) {
      setState(
        () => _error = 'Select 1 to 5 candidate moves in Step 2 first.',
      );
      return;
    }

    final Map<String, LegalMoveDto> byUci = <String, LegalMoveDto>{
      for (final LegalMoveDto m in widget.legalMoves) m.uci: m,
    };
    final List<GmCandidateMoveInputDto> candidates = _selectedCandidateUcis
        .map((String uci) => byUci[uci])
        .whereType<LegalMoveDto>()
        .map(
          (LegalMoveDto m) => GmCandidateMoveInputDto(
            from: m.from,
            to: m.to,
            promotion: m.promotion,
          ),
        )
        .toList(growable: false);
    if (candidates.isEmpty) return;

    final String chosen = overrideChosenUci ??
        (_chosenUci != null && _selectedCandidateUcis.contains(_chosenUci)
            ? _chosenUci!
            : _selectedCandidateUcis.first);

    final int token = ++_requestToken;
    setState(() {
      _chosenUci = chosen;
      _loading = true;
      _error = null;
    });

    try {
      final List<GroundedPvSummaryDto> pvLines =
          extractGenuinePvLines(widget.engineController, stateEpoch: snap.epoch);
      final GroundedPvSummaryDto? topPv =
          pvLines.isNotEmpty ? pvLines.first : null;
      final String? engineName = pvLines.isNotEmpty
          ? (widget.engineController.status.engineName ?? 'Stockfish UCI')
          : null;

      final GmWorkflowReportDto report = await widget.bridge.evaluateGmWorkflow(
        fen: snap.fen,
        candidates: candidates,
        chosenUci: chosen,
        beforeScoreCp: topPv?.scoreCp,
        beforeMateIn: topPv?.mateIn,
        engineName: engineName,
        pvLines: pvLines,
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _report = report;
        _evaluatedFen = snap.fen;
        _chosenUci = report.chosenMoveUci;
      });
    } catch (e) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _error = 'GM workflow failed: $e';
      });
    }
  }

  Future<void> _commitChosenMove(GmWorkflowReportDto report) async {
    final Future<void> Function(String, String, PieceKindDto?)? commit =
        widget.onCommitMove;
    if (commit == null || _committing) return;
    final LegalMoveDto? move = widget.legalMoves.cast<LegalMoveDto?>().firstWhere(
          (LegalMoveDto? m) => m?.uci == report.chosenMoveUci,
          orElse: () => null,
        );
    if (move == null) return;

    setState(() => _committing = true);
    try {
      await commit(move.from, move.to, move.promotion);
    } finally {
      if (mounted) {
        setState(() => _committing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final BoardSnapshotDto? snap = widget.snapshot;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final GmWorkflowReportDto? report = _report;
    final bool stale =
        report != null && snap != null && _evaluatedFen != snap.fen;

    return Column(
      key: const ValueKey<String>('gm_workflow_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Step 1 — Scan Threats & Step 2 — Pick 1–5 Candidates',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: 6),
        if (widget.legalMoves.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 136),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final LegalMoveDto m in widget.legalMoves)
                    FilterChip(
                      key: ValueKey<String>('gm_candidate_chip_${m.uci}'),
                      label: Text(
                        m.uci,
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _selectedCandidateUcis.contains(m.uci),
                      onSelected: (_) => _toggleCandidate(m.uci),
                    ),
                ],
              ),
            ),
          )
        else
          Text(
            'No legal candidate moves in current position.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const ValueKey<String>('gm_evaluate_button'),
          onPressed: (snap == null || _loading || _selectedCandidateUcis.isEmpty)
              ? null
              : () => _runGmWorkflow(),
          icon: _loading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.fact_check_outlined, size: 18),
          label: Text(
            'Run GM Check (${_selectedCandidateUcis.length}/5)',
          ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(color: scheme.error, fontSize: 12),
          ),
        ],
        if (report != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            key: const ValueKey<String>('gm_blunder_check_banner'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: report.blunderCheckPassed
                  ? scheme.primaryContainer
                  : scheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: report.blunderCheckPassed
                    ? scheme.primary.withValues(alpha: 0.45)
                    : scheme.error.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      report.blunderCheckPassed
                          ? Icons.verified_user_outlined
                          : Icons.warning_amber_rounded,
                      size: 16,
                      color: report.blunderCheckPassed
                          ? scheme.onPrimaryContainer
                          : scheme.onErrorContainer,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Step 4 — Blunder Check (${report.provenanceTag})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: report.blunderCheckPassed
                              ? scheme.onPrimaryContainer
                              : scheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  report.recommendation,
                  style: TextStyle(
                    fontSize: 12,
                    color: report.blunderCheckPassed
                        ? scheme.onPrimaryContainer
                        : scheme.onErrorContainer,
                  ),
                ),
                for (final String warn in report.blunderWarnings)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '• $warn',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: report.blunderCheckPassed
                            ? scheme.onPrimaryContainer
                            : scheme.onErrorContainer,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (stale) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Board moved since last GM check — re-run for current state.',
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: scheme.tertiary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Step 3 — Candidate & Opponent Resources',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          for (final GmCandidateOutcomeDto outcome in report.candidateOutcomes)
            Container(
              key: ValueKey<String>(
                'gm_outcome_card_${outcome.diagnosis.moveUci}',
              ),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: outcome.diagnosis.moveUci == report.chosenMoveUci
                    ? scheme.secondaryContainer.withValues(alpha: 0.45)
                    : scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: outcome.blunderCheckPassed
                      ? scheme.outlineVariant
                      : scheme.error.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      ChoiceChip(
                        key: ValueKey<String>(
                          'gm_choose_final_${outcome.diagnosis.moveUci}',
                        ),
                        label: Text(
                          '${outcome.diagnosis.moveSan} (${outcome.diagnosis.moveUci})',
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected:
                            outcome.diagnosis.moveUci == report.chosenMoveUci,
                        onSelected: (_) => _runGmWorkflow(
                          overrideChosenUci: outcome.diagnosis.moveUci,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        outcome.blunderCheckPassed ? 'PASS' : 'FLAGGED',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: outcome.blunderCheckPassed
                              ? scheme.primary
                              : scheme.error,
                        ),
                      ),
                    ],
                  ),
                  if (outcome.opponentResources.isEmpty)
                    Text(
                      'No immediate checks, captures, or promotions for opponent.',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  else
                    for (final OpponentReplyResourceDto rep
                        in outcome.opponentResources.take(4))
                      Text(
                        'Reply: ${rep.resourceNote}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              rep.isCheckmate ? FontWeight.w700 : FontWeight.w400,
                          color: rep.isCheckmate
                              ? scheme.error
                              : scheme.onSurface,
                        ),
                      ),
                ],
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              ActionChip(
                key: const ValueKey<String>('gm_highlight_squares_button'),
                label: const Text('Highlight Resources'),
                onPressed: () {
                  final Set<String> target = report.highlightedSquares.toSet();
                  widget.onHighlightSquares(
                    setEquals(widget.highlightedSquares, target)
                        ? const <String>{}
                        : target,
                  );
                },
              ),
              if (widget.onCommitMove != null && !stale)
                FilledButton(
                  key: const ValueKey<String>('gm_commit_move_button'),
                  onPressed:
                      _committing ? null : () => _commitChosenMove(report),
                  child: Text(
                    report.blunderCheckPassed
                        ? 'Commit ${report.chosenMoveUci}'
                        : 'Commit Anyway (${report.chosenMoveUci})',
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

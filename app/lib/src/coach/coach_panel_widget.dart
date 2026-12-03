import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../board/board_arrows.dart';
import '../board/board_theme.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../curriculum/learning_path_models.dart';
import '../engine/engine_controller.dart';
import 'coach_adapter.dart';
import 'coach_models.dart';
import 'gm_workflow_panel.dart';
import 'llm_coach_adapter.dart';

/// Displays deterministic/pluggable grounded coaching, candidate-move & mistake
/// diagnosis, optional BYO LLM setup, and Think-Like-a-GM mode inside StudioShell.
class CoachPanelWidget extends StatefulWidget {
  const CoachPanelWidget({
    super.key,
    required this.registry,
    required this.bridge,
    required this.snapshot,
    required this.legalMoves,
    required this.engineController,
    required this.highlightedSquares,
    required this.onHighlightSquares,
    required this.theme,
    this.llmTransport,
    this.onCommitMove,
    this.onArrowsChanged,
    this.recommendedWeakMotif,
    this.dueAdaptiveCount = 0,
    this.onOpenRecommendedLesson,
    this.onOpenRecommendedDrills,
    this.onOpenRecommendedGmGame,
    this.onLaunchSimulation,
  });

  final CoachAdapterRegistry registry;
  final StudioBridge bridge;
  final BoardSnapshotDto? snapshot;
  final List<LegalMoveDto> legalMoves;
  final EngineController engineController;
  final Set<String> highlightedSquares;
  final ValueChanged<Set<String>> onHighlightSquares;
  final ValueChanged<List<BoardArrowSpec>>? onArrowsChanged;
  final String? recommendedWeakMotif;
  final int dueAdaptiveCount;
  final VoidCallback? onOpenRecommendedLesson;
  final VoidCallback? onOpenRecommendedDrills;
  final ValueChanged<String>? onOpenRecommendedGmGame;
  final void Function(String fen, String title)? onLaunchSimulation;
  final StudioBoardTheme theme;
  final LlmJsonTransport? llmTransport;
  final Future<void> Function(
    String from,
    String to,
    PieceKindDto? promotion,
  )? onCommitMove;

  @override
  State<CoachPanelWidget> createState() => _CoachPanelWidgetState();
}

class _CoachPanelWidgetState extends State<CoachPanelWidget> {
  static const List<(String id, String label)> _focusOptions =
      <(String, String)>[
    ('overview', 'Overview'),
    ('threats', 'Threats'),
    ('plan', 'Plan'),
    ('king_safety', 'King Safety'),
  ];

  String _focus = 'overview';
  bool _gmMode = false;
  bool _loading = false;
  String? _error;
  CoachExplanationDto? _explanation;
  String? _explainedFen;
  int _requestToken = 0;

  // Candidate-Move Reasoning & Mistake Diagnosis state (Subphase 7.2)
  String? _selectedCandidateUci;
  bool _diagnosingMove = false;
  String? _diagnosisError;
  CandidateMoveDiagnosisDto? _candidateDiagnosis;
  String? _diagnosedFen;
  int _diagnosisToken = 0;

  // Optional BYO / Local LLM configuration state (strictly opt-in & in-memory)
  bool _showLlmConfig = false;
  LlmEndpointConfig _llmConfig = const LlmEndpointConfig();
  String? _llmConfigError;
  late final TextEditingController _llmUrlController;
  late final TextEditingController _llmModelController;
  late final TextEditingController _llmKeyController;

  @override
  void initState() {
    super.initState();
    widget.registry.addListener(_onRegistryChanged);
    _llmUrlController = TextEditingController(text: _llmConfig.endpointUrl);
    _llmModelController = TextEditingController(text: _llmConfig.model);
    _llmKeyController = TextEditingController(text: _llmConfig.apiKey);
    _syncSelectedCandidateMove();
  }

  @override
  void didUpdateWidget(covariant CoachPanelWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.registry != widget.registry) {
      oldWidget.registry.removeListener(_onRegistryChanged);
      widget.registry.addListener(_onRegistryChanged);
    }
    if (widget.snapshot?.fen != _explainedFen && !_loading) {
      _error = null;
    }
    if (widget.snapshot?.fen != _diagnosedFen && !_diagnosingMove) {
      _diagnosisError = null;
    }
    if (!listEquals(oldWidget.legalMoves, widget.legalMoves)) {
      _syncSelectedCandidateMove();
    }
  }

  @override
  void dispose() {
    widget.registry.removeListener(_onRegistryChanged);
    _llmUrlController.dispose();
    _llmModelController.dispose();
    _llmKeyController.dispose();
    super.dispose();
  }

  void _syncSelectedCandidateMove() {
    if (widget.legalMoves.isEmpty) {
      _selectedCandidateUci = null;
      return;
    }
    final bool exists = widget.legalMoves
        .any((LegalMoveDto m) => m.uci == _selectedCandidateUci);
    if (!exists) {
      _selectedCandidateUci = widget.legalMoves.first.uci;
    }
  }

  void _onRegistryChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _runExplain({String? overrideFocus}) async {
    final BoardSnapshotDto? snap = widget.snapshot;
    if (snap == null) return;
    final String focus = overrideFocus ?? _focus;
    final int token = ++_requestToken;
    setState(() {
      _focus = focus;
      _loading = true;
      _error = null;
    });

    try {
      final List<GroundedPvSummaryDto> pvLines =
          extractGenuinePvLines(widget.engineController, stateEpoch: snap.epoch);
      final String? engineName = pvLines.isNotEmpty
          ? (widget.engineController.status.engineName ?? 'Stockfish UCI')
          : null;

      final CoachExplanationDto res =
          await widget.registry.activeAdapter.explainPosition(
        fen: snap.fen,
        engineName: engineName,
        pvLines: pvLines,
        focusQuestion: focus,
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _explanation = res;
        _explainedFen = snap.fen;
      });
    } catch (e) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _error = 'Coach explanation failed: $e';
      });
    }
  }

  Future<void> _runDiagnoseCandidateMove() async {
    final BoardSnapshotDto? snap = widget.snapshot;
    final String? uci = _selectedCandidateUci;
    if (snap == null || uci == null) return;
    final LegalMoveDto? move = widget.legalMoves.cast<LegalMoveDto?>().firstWhere(
          (LegalMoveDto? m) => m?.uci == uci,
          orElse: () => null,
        );
    if (move == null) return;

    final int token = ++_diagnosisToken;
    setState(() {
      _diagnosingMove = true;
      _diagnosisError = null;
    });

    try {
      final List<GroundedPvSummaryDto> pvLines =
          extractGenuinePvLines(widget.engineController, stateEpoch: snap.epoch);
      final GroundedPvSummaryDto? topPv =
          pvLines.isNotEmpty ? pvLines.first : null;
      final String? engineName = topPv != null
          ? (widget.engineController.status.engineName ?? 'Stockfish UCI')
          : null;

      final CandidateMoveDiagnosisDto diag =
          await widget.bridge.diagnoseCandidateMove(
        fen: snap.fen,
        from: move.from,
        to: move.to,
        promotion: move.promotion,
        beforeScoreCp: topPv?.scoreCp,
        beforeMateIn: topPv?.mateIn,
        engineName: engineName,
        bestAlternativeSan:
            topPv != null && topPv.pvMoves.isNotEmpty ? topPv.pvMoves.first : null,
        bestAlternativePv: topPv?.pvMoves ?? const <String>[],
      );
      if (!mounted || token != _diagnosisToken) return;
      setState(() {
        _diagnosingMove = false;
        _candidateDiagnosis = diag;
        _diagnosedFen = snap.fen;
      });
      _emitDiagnosisArrow(diag);
    } catch (e) {
      if (!mounted || token != _diagnosisToken) return;
      setState(() {
        _diagnosingMove = false;
      _diagnosisError = 'Candidate diagnosis failed: $e';
      });
    }
  }

  void _emitDiagnosisArrow(CandidateMoveDiagnosisDto diag) {
    final ValueChanged<List<BoardArrowSpec>>? cb = widget.onArrowsChanged;
    if (cb == null) return;
    final BoardArrowLayer layer = switch (diag.classification) {
      MoveQualityTagDto.best || MoveQualityTagDto.excellent =>
        BoardArrowLayer.best,
      MoveQualityTagDto.good || MoveQualityTagDto.structuralOnly =>
        BoardArrowLayer.instructional,
      MoveQualityTagDto.inaccuracy => BoardArrowLayer.alternative,
      MoveQualityTagDto.mistake || MoveQualityTagDto.blunder =>
        BoardArrowLayer.threat,
    };
    cb(<BoardArrowSpec>[
      BoardArrowSpec(
        from: diag.from,
        to: diag.to,
        layer: layer,
        label: diag.moveSan,
      ),
    ]);
  }

  List<LegalMoveDto> _topQuickCandidates() {
    if (widget.legalMoves.isEmpty) return const <LegalMoveDto>[];
    final List<LegalMoveDto> prioritized = <LegalMoveDto>[];
    for (final LegalMoveDto m in widget.legalMoves) {
      if (m.isCapture) prioritized.add(m);
    }
    for (final LegalMoveDto m in widget.legalMoves) {
      if (!m.isCapture) prioritized.add(m);
    }
    return prioritized.take(4).toList(growable: false);
  }

  String _resolveRecommendedMotif(CoachExplanationDto? explanation) {
    final String joined =
        explanation?.tacticalAlerts.join(' ').toLowerCase() ?? '';
    if (joined.contains('pin')) return 'pin';
    if (joined.contains('fork')) return 'fork';
    if (joined.contains('check')) return 'tactics';
    if ((widget.recommendedWeakMotif ?? '').trim().isNotEmpty) {
      return widget.recommendedWeakMotif!.trim();
    }
    return 'opening';
  }

  void _applyLlmConfig() {
    final LlmEndpointConfig nextConfig = _llmConfig.copyWith(
      endpointUrl: _llmUrlController.text.trim(),
      model: _llmModelController.text.trim(),
      apiKey: _llmKeyController.text,
    );
    if (nextConfig.enabled) {
      try {
        nextConfig.validateEndpointUri();
        if (nextConfig.model.isEmpty) {
          throw const FormatException('Model name cannot be empty.');
        }
      } catch (e) {
        setState(() => _llmConfigError = e.toString());
        return;
      }
      widget.registry.register(
        OptionalLlmCoachAdapter(
          bridge: widget.bridge,
          config: nextConfig,
          transport: widget.llmTransport,
        ),
        activate: true,
      );
    } else {
      widget.registry.unregister('optional_llm_coach');
      widget.registry.selectAdapter('offline_engine_grounded');
    }

    setState(() {
      _llmConfig = nextConfig;
      _llmConfigError = null;
      _showLlmConfig = false;
    });
  }

  void _toggleHighlightSet(Set<String> squares) {
    if (setEquals(widget.highlightedSquares, squares)) {
      widget.onHighlightSquares(const <String>{});
    } else {
      widget.onHighlightSquares(squares);
    }
  }

  @override
  Widget build(BuildContext context) {
    final BoardSnapshotDto? snap = widget.snapshot;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final CoachExplanationDto? explanation = _explanation;
    final CandidateMoveDiagnosisDto? diagnosis = _candidateDiagnosis;
    final bool stale =
        explanation != null && snap != null && _explainedFen != snap.fen;
    final bool diagnosisStale =
        diagnosis != null && snap != null && _diagnosedFen != snap.fen;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            ChoiceChip(
              key: const ValueKey<String>('coach_mode_explain'),
              label: const Text('Position Coach'),
              selected: !_gmMode,
              onSelected: (_) => setState(() => _gmMode = false),
            ),
            ChoiceChip(
              key: const ValueKey<String>('coach_mode_gm'),
              label: const Text('Think Like a GM'),
              selected: _gmMode,
              onSelected: (_) => setState(() => _gmMode = true),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_gmMode)
          GmWorkflowPanel(
            bridge: widget.bridge,
            snapshot: snap,
            legalMoves: widget.legalMoves,
            engineController: widget.engineController,
            highlightedSquares: widget.highlightedSquares,
            onHighlightSquares: widget.onHighlightSquares,
            onCommitMove: widget.onCommitMove,
          )
        else ...<Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            for (final CoachAdapter adapter in widget.registry.adapters)
              ChoiceChip(
                key: ValueKey<String>('coach_provider_${adapter.providerId}'),
                label: Text(adapter.displayName),
                selected:
                    widget.registry.activeAdapterId == adapter.providerId,
                onSelected: (_) {
                  widget.registry.selectAdapter(adapter.providerId);
                  if (explanation != null) {
                    _runExplain();
                  }
                },
              ),
            ActionChip(
              key: const ValueKey<String>('coach_llm_config_button'),
              avatar: const Icon(Icons.tune, size: 16),
              label: Text(_showLlmConfig ? 'Hide LLM' : 'Optional LLM'),
              onPressed: () =>
                  setState(() => _showLlmConfig = !_showLlmConfig),
            ),
          ],
        ),
        if (_showLlmConfig) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey<String>('coach_llm_config_card'),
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
                        'Enable Optional BYO / Local LLM',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Switch(
                      key: const ValueKey<String>('coach_llm_enabled_switch'),
                      value: _llmConfig.enabled,
                      onChanged: (bool val) => setState(
                        () => _llmConfig = _llmConfig.copyWith(enabled: val),
                      ),
                    ),
                  ],
                ),
                TextField(
                  key: const ValueKey<String>('coach_llm_url_field'),
                  controller: _llmUrlController,
                  decoration: const InputDecoration(
                    labelText: 'OpenAI-compatible Endpoint URL (HTTPS / localhost)',
                    isDense: true,
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 6),
                TextField(
                  key: const ValueKey<String>('coach_llm_model_field'),
                  controller: _llmModelController,
                  decoration: const InputDecoration(
                    labelText: 'Model',
                    isDense: true,
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 6),
                TextField(
                  key: const ValueKey<String>('coach_llm_key_field'),
                  controller: _llmKeyController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'API Key (session memory only, optional for local)',
                    isDense: true,
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                if (_llmConfigError != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    _llmConfigError!,
                    style: TextStyle(color: scheme.error, fontSize: 11),
                  ),
                ],
                const SizedBox(height: 8),
                FilledButton.tonal(
                  key: const ValueKey<String>('coach_llm_save_button'),
                  onPressed: _applyLlmConfig,
                  child: const Text('Apply Endpoint'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final (String id, String label) in _focusOptions)
              ChoiceChip(
                key: ValueKey<String>('coach_focus_$id'),
                label: Text(label),
                selected: _focus == id,
                onSelected: (_) => _runExplain(overrideFocus: id),
              ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          key: const ValueKey<String>('coach_explain_button'),
          onPressed: (snap == null || _loading) ? null : () => _runExplain(),
          icon: _loading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.psychology_alt_outlined, size: 18),
          label: Text(
            explanation == null || stale
                ? 'Explain Position'
                : 'Refresh Explanation',
          ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey<String>('coach_error_banner'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _error!,
              style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
            ),
          ),
        ],
        if (explanation == null && _error == null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'Tap Explain Position to inspect verified tactical alerts, pawn & king factors, and live engine lines when connected.',
            style: TextStyle(
              fontSize: 12,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        if (explanation != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            key: const ValueKey<String>('coach_provenance_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: explanation.isEngineGrounded
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: explanation.isEngineGrounded
                    ? scheme.primary.withValues(alpha: 0.45)
                    : scheme.outlineVariant,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  explanation.isEngineGrounded
                      ? Icons.verified_outlined
                      : Icons.info_outline,
                  size: 16,
                  color: explanation.isEngineGrounded
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    explanation.isEngineGrounded
                        ? 'Engine Grounded (${explanation.factSheet.engineName ?? 'Stockfish UCI'})'
                        : 'Structural Facts Only (Engine Unavailable)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: explanation.isEngineGrounded
                          ? scheme.onPrimaryContainer
                          : scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (stale) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Board moved since last explanation — refresh for current position.',
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: scheme.tertiary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            explanation.summary,
            key: const ValueKey<String>('coach_summary_text'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          if (explanation.keyTakeaways.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            _buildBulletSection(
              context,
              title: 'Key Takeaways',
              items: explanation.keyTakeaways,
            ),
          ],
          if (explanation.tacticalAlerts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            _buildBulletSection(
              context,
              title: 'Tactical Alerts',
              items: explanation.tacticalAlerts,
            ),
          ],
          if (explanation.positionalFactors.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            _buildBulletSection(
              context,
              title: 'Positional & King Factors',
              items: explanation.positionalFactors,
            ),
          ],
          if (explanation.engineNotes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            _buildBulletSection(
              context,
              title: 'Engine / Provenance Notes',
              items: explanation.engineNotes,
            ),
          ],
          if (explanation.highlightedSquares.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                ActionChip(
                  key: const ValueKey<String>('coach_highlight_all_button'),
                  label: Text(
                    setEquals(
                      widget.highlightedSquares,
                      explanation.highlightedSquares.toSet(),
                    )
                        ? 'Clear Highlights'
                        : 'Highlight Key Squares',
                  ),
                  onPressed: () => _toggleHighlightSet(
                    explanation.highlightedSquares.toSet(),
                  ),
                ),
                for (final String sq in explanation.highlightedSquares)
                  FilterChip(
                    key: ValueKey<String>('coach_square_$sq'),
                    label: Text(sq),
                    selected: widget.highlightedSquares.contains(sq),
                    onSelected: (_) => _toggleHighlightSet(<String>{sq}),
                  ),
              ],
            ),
          ],
        ],
        const Divider(height: 24),
        Text(
          'Candidate Move & Mistake Diagnosis',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: 8),
        if (widget.legalMoves.isNotEmpty) ...<Widget>[
          Wrap(
            key: const ValueKey<String>('coach_quick_candidates_row'),
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final LegalMoveDto move in _topQuickCandidates())
                ActionChip(
                  key: ValueKey<String>('coach_quick_diag_${move.uci}'),
                  avatar: const Icon(Icons.alt_route_rounded, size: 14),
                  label: Text(
                    '${move.piece.name[0].toUpperCase()}:${move.from}->${move.to}${move.isCapture ? "x" : ""}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onPressed: _diagnosingMove
                      ? null
                      : () {
                          setState(() => _selectedCandidateUci = move.uci);
                          _runDiagnoseCandidateMove();
                        },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: const ValueKey<String>('coach_candidate_dropdown'),
                  initialValue: _selectedCandidateUci,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Legal Candidate Move',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: widget.legalMoves
                      .map(
                        (LegalMoveDto m) => DropdownMenuItem<String>(
                          value: m.uci,
                          child: Text(
                            '${m.piece.name.toUpperCase()} ${m.from} -> ${m.to}${m.promotion != null ? "=${m.promotion!.name[0].toUpperCase()}" : ""}${m.isCapture ? " (cap)" : ""}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (String? val) =>
                      setState(() => _selectedCandidateUci = val),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                key: const ValueKey<String>('coach_diagnose_move_button'),
                onPressed: (snap == null || _diagnosingMove)
                    ? null
                    : _runDiagnoseCandidateMove,
                child: _diagnosingMove
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Diagnose'),
              ),
            ],
          ),
        ] else
          Text(
            'No legal candidate moves in current position.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        if (_diagnosisError != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _diagnosisError!,
            style: TextStyle(color: scheme.error, fontSize: 12),
          ),
        ],
        if (diagnosis != null) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey<String>('coach_diagnosis_card'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: diagnosis.mistakeReasons.isNotEmpty
                    ? scheme.error.withValues(alpha: 0.45)
                    : scheme.outlineVariant,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: <Widget>[
                    Chip(
                      label: Text(
                        '${diagnosis.moveSan}: ${diagnosis.classification.displayLabel}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    Chip(
                      label: Text(
                        'Material Δ: ${diagnosis.materialDeltaCp >= 0 ? "+" : ""}${(diagnosis.materialDeltaCp / 100.0).toStringAsFixed(1)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
                if (diagnosisStale)
                  Text(
                    'Evaluated on an earlier board state — run Diagnose again for current position.',
                    style: TextStyle(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: scheme.tertiary,
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  diagnosis.summary,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (diagnosis.mistakeReasons.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  _buildBulletSection(
                    context,
                    title: 'Why This Fails / Risks',
                    items: diagnosis.mistakeReasons,
                  ),
                ],
                if (diagnosis.tacticalGains.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  _buildBulletSection(
                    context,
                    title: 'Tactical Consequences',
                    items: diagnosis.tacticalGains,
                  ),
                ],
                if (diagnosis.strategicEffects.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  _buildBulletSection(
                    context,
                    title: 'Positional & King Safety',
                    items: diagnosis.strategicEffects,
                  ),
                ],
                if (diagnosis.highlightedSquares.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  ActionChip(
                    key: const ValueKey<String>(
                      'coach_diagnosis_highlight_button',
                    ),
                    label: const Text('Highlight Candidate Squares'),
                    onPressed: () => _toggleHighlightSet(
                      diagnosis.highlightedSquares.toSet(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        _buildRecommendationsCard(context, explanation),
        ],
      ],
    );
  }

  Widget _buildRecommendationsCard(
    BuildContext context,
    CoachExplanationDto? explanation,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String focusMotif = _resolveRecommendedMotif(explanation);
    final AcademyStage stage = AcademyStage.forTopicTag(focusMotif);
    final bool hasActions =
        widget.onOpenRecommendedLesson != null ||
        widget.onOpenRecommendedDrills != null ||
        widget.onOpenRecommendedGmGame != null ||
        widget.onLaunchSimulation != null;

    return Container(
      key: const ValueKey<String>('coach_recommendations_card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.auto_awesome_outlined, size: 16, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Coach Study Plan · Focus: ${focusMotif.replaceAll('_', ' ')} (${stage.shortLabel})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            widget.dueAdaptiveCount > 0
                ? '${widget.dueAdaptiveCount} adaptive FSRS review card(s) due · Recommended GM Classic: ${stage.recommendedGmLabel}.'
                : 'Recommended path: ${stage.title} · Pair this position with ${stage.recommendedGmLabel}.',
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
          if (hasActions) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (widget.onOpenRecommendedLesson != null)
                  ActionChip(
                    key: const ValueKey<String>('coach_rec_lesson_button'),
                    avatar: const Icon(Icons.school_outlined, size: 14),
                    label: Text(
                      'Study ${stage.shortLabel} Lesson',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: widget.onOpenRecommendedLesson,
                  ),
                if (widget.onOpenRecommendedDrills != null)
                  ActionChip(
                    key: const ValueKey<String>('coach_rec_drills_button'),
                    avatar: const Icon(Icons.insights_outlined, size: 14),
                    label: Text(
                      widget.dueAdaptiveCount > 0
                          ? 'Practice Puzzles (${widget.dueAdaptiveCount} due)'
                          : 'Practice FSRS Puzzles',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: widget.onOpenRecommendedDrills,
                  ),
                if (widget.onOpenRecommendedGmGame != null)
                  ActionChip(
                    key: const ValueKey<String>('coach_rec_gm_button'),
                    avatar: const Icon(Icons.menu_book_outlined, size: 14),
                    label: const Text(
                      'Analyze Historic GM Game',
                      style: TextStyle(fontSize: 11),
                    ),
                    onPressed: () => widget.onOpenRecommendedGmGame!(
                      stage.recommendedGmGameId,
                    ),
                  ),
                if (widget.onLaunchSimulation != null)
                  ActionChip(
                    key: const ValueKey<String>('coach_rec_sim_button'),
                    avatar: const Icon(Icons.sports_esports_outlined, size: 14),
                    label: const Text(
                      'Run Live Simulation',
                      style: TextStyle(fontSize: 11),
                    ),
                    onPressed: () => widget.onLaunchSimulation!(
                      stage.simulationFen,
                      stage.simulationTitle,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBulletSection(
    BuildContext context, {
    required String title,
    required List<String> items,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: 4),
        for (final String item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              '• $item',
              style: const TextStyle(fontSize: 12, height: 1.3),
            ),
          ),
      ],
    );
  }
}

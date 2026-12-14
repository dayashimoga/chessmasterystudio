import 'dart:async';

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
  final ValueChanged<String>? onOpenRecommendedLesson;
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
  CoachPersonaDto _persona = CoachPersonaDto.beginner;
  bool _gmMode = false;
  bool _loading = false;
  String? _error;
  CoachExplanationDto? _explanation;
  String? _explainedFen;
  int _requestToken = 0;

  // Candidate-Move Reasoning & Mistake Diagnosis state (Subphases 7.2 & 13.2.1)
  String? _selectedCandidateUci;
  bool _userPickedCandidateOnFen = false;
  List<RankedCandidateMoveDto> _rankedCandidates =
      const <RankedCandidateMoveDto>[];
  String? _rankedFen;
  String _rankedPvSignature = '';
  int _rankToken = 0;
  bool _diagnosingMove = false;
  String? _diagnosisError;
  CandidateMoveDiagnosisDto? _candidateDiagnosis;
  String? _diagnosedFen;
  int _diagnosisToken = 0;

  // Optional BYO / Local LLM configuration state (strictly opt-in & in-memory)
  bool _showLlmConfig = false;
  final GlobalKey _llmConfigCardKey = GlobalKey();
  LlmEndpointConfig _llmConfig = const LlmEndpointConfig();
  String? _llmConfigError;
  late final TextEditingController _llmUrlController;
  late final TextEditingController _llmModelController;
  late final TextEditingController _llmKeyController;

  @override
  void initState() {
    super.initState();
    widget.registry.addListener(_onRegistryChanged);
    widget.engineController.addListener(_onEngineChanged);
    _llmUrlController = TextEditingController(text: _llmConfig.endpointUrl);
    _llmModelController = TextEditingController(text: _llmConfig.model);
    _llmKeyController = TextEditingController(text: _llmConfig.apiKey);
    _syncSelectedCandidateMove();
    unawaited(_refreshRankedCandidates());
  }

  @override
  void didUpdateWidget(covariant CoachPanelWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.registry != widget.registry) {
      oldWidget.registry.removeListener(_onRegistryChanged);
      widget.registry.addListener(_onRegistryChanged);
    }
    if (oldWidget.engineController != widget.engineController) {
      oldWidget.engineController.removeListener(_onEngineChanged);
      widget.engineController.addListener(_onEngineChanged);
    }
    final bool fenChanged = oldWidget.snapshot?.fen != widget.snapshot?.fen;
    if (fenChanged) {
      _userPickedCandidateOnFen = false;
    }
    if (widget.snapshot?.fen != _explainedFen && !_loading) {
      _error = null;
    }
    if (widget.snapshot?.fen != _diagnosedFen && !_diagnosingMove) {
      _diagnosisError = null;
    }
    if (fenChanged ||
        oldWidget.snapshot?.epoch != widget.snapshot?.epoch ||
        !listEquals(oldWidget.legalMoves, widget.legalMoves)) {
      _syncSelectedCandidateMove();
      unawaited(_refreshRankedCandidates());
    }
  }

  @override
  void dispose() {
    widget.registry.removeListener(_onRegistryChanged);
    widget.engineController.removeListener(_onEngineChanged);
    _llmUrlController.dispose();
    _llmModelController.dispose();
    _llmKeyController.dispose();
    super.dispose();
  }

  String _currentPvSignature() {
    final BoardSnapshotDto? snap = widget.snapshot;
    if (snap == null) return '';
    final List<GroundedPvSummaryDto> pvLines = extractGenuinePvLines(
      widget.engineController,
      stateEpoch: snap.epoch,
    );
    return pvLines
        .map((GroundedPvSummaryDto line) =>
            line.pvMoves.isNotEmpty ? line.pvMoves.first : '')
        .where((String s) => s.isNotEmpty)
        .join(',');
  }

  void _onEngineChanged() {
    if (!mounted) return;
    final String sig = _currentPvSignature();
    if (sig != _rankedPvSignature) {
      unawaited(_refreshRankedCandidates());
    }
  }

  Future<void> _refreshRankedCandidates() async {
    final BoardSnapshotDto? snap = widget.snapshot;
    if (snap == null || widget.legalMoves.isEmpty) {
      if (mounted && (_rankedCandidates.isNotEmpty || _rankedFen != null)) {
        setState(() {
          _rankedCandidates = const <RankedCandidateMoveDto>[];
          _rankedFen = snap?.fen;
          _rankedPvSignature = '';
        });
      }
      return;
    }
    final List<String> pvMoves = extractGenuinePvLines(
      widget.engineController,
      stateEpoch: snap.epoch,
    )
        .map((GroundedPvSummaryDto line) =>
            line.pvMoves.isNotEmpty ? line.pvMoves.first : '')
        .where((String s) => s.isNotEmpty)
        .toList(growable: false);
    final String pvSig = pvMoves.join(',');
    if (_rankedFen == snap.fen &&
        _rankedPvSignature == pvSig &&
        _rankedCandidates.length == widget.legalMoves.length) {
      return;
    }
    final int token = ++_rankToken;
    try {
      final List<RankedCandidateMoveDto> ranked =
          await widget.bridge.rankCandidateMoves(
        fen: snap.fen,
        enginePvMoves: pvMoves,
      );
      if (!mounted || token != _rankToken || widget.snapshot?.fen != snap.fen) {
        return;
      }
      setState(() {
        _rankedCandidates = ranked;
        _rankedFen = snap.fen;
        _rankedPvSignature = pvSig;
        if (!_userPickedCandidateOnFen && ranked.isNotEmpty) {
          _selectedCandidateUci = ranked.first.uci;
        } else {
          _syncSelectedCandidateMove();
        }
      });
    } catch (_) {
      // Keep canonical-SAN fallback ordering if bridge ranking throws.
    }
  }

  List<RankedCandidateMoveDto> _effectiveRankedCandidates() {
    final String? fen = widget.snapshot?.fen;
    if (fen != null &&
        _rankedFen == fen &&
        _rankedCandidates.isNotEmpty &&
        _rankedCandidates.length == widget.legalMoves.length) {
      return _rankedCandidates;
    }
    return _fallbackOrderedCandidates();
  }

  List<RankedCandidateMoveDto> _fallbackOrderedCandidates() {
    if (widget.legalMoves.isEmpty) return const <RankedCandidateMoveDto>[];
    final List<LegalMoveDto> sorted = List<LegalMoveDto>.of(widget.legalMoves)
      ..sort(
        (LegalMoveDto a, LegalMoveDto b) =>
            _fallbackMovePriority(b).compareTo(_fallbackMovePriority(a)),
      );
    return sorted
        .map(
          (LegalMoveDto m) => RankedCandidateMoveDto(
            from: m.from,
            to: m.to,
            uci: m.uci,
            san: m.displaySan,
            promotion: m.promotion,
            isCapture: m.isCapture,
            isCastle: m.isCastle,
            priorityScore: _fallbackMovePriority(m),
            tag: m.isCapture
                ? 'Capture'
                : (m.isCastle ? 'Castling' : 'Legal'),
          ),
        )
        .toList(growable: false);
  }

  int _fallbackMovePriority(LegalMoveDto m) {
    int score = 0;
    if (m.promotion != null) score += 800;
    if (m.isCapture) score += 400;
    if (m.isCastle) score += 250;
    final String san = m.displaySan;
    if (san.endsWith('#')) score += 2000;
    if (san.endsWith('+')) score += 180;
    if (m.to == 'e4' || m.to == 'd4' || m.to == 'e5' || m.to == 'd5') {
      score += 120;
    } else if (m.to.startsWith('c') ||
        m.to.startsWith('d') ||
        m.to.startsWith('e') ||
        m.to.startsWith('f')) {
      score += 45;
    }
    if (m.piece == PieceKindDto.knight || m.piece == PieceKindDto.bishop) {
      score += 35;
    }
    if ((m.from.startsWith('a') || m.from.startsWith('h')) &&
        m.piece == PieceKindDto.pawn &&
        !m.isCapture) {
      score -= 30;
    }
    return score;
  }

  void _syncSelectedCandidateMove() {
    final List<RankedCandidateMoveDto> ordered = _effectiveRankedCandidates();
    if (ordered.isEmpty) {
      _selectedCandidateUci = null;
      return;
    }
    final bool exists = ordered.any(
      (RankedCandidateMoveDto m) => m.uci == _selectedCandidateUci,
    );
    if (!exists || !_userPickedCandidateOnFen) {
      _selectedCandidateUci = ordered.first.uci;
    }
  }

  void _onRegistryChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _runExplain({
    String? overrideFocus,
    CoachPersonaDto? overridePersona,
  }) async {
    final BoardSnapshotDto? snap = widget.snapshot;
    if (snap == null) return;
    final String focus = overrideFocus ?? _focus;
    final CoachPersonaDto persona = overridePersona ?? _persona;
    final int token = ++_requestToken;
    setState(() {
      _focus = focus;
      _persona = persona;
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
        persona: persona,
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _explanation = res;
        _explainedFen = snap.fen;
      });
      final List<BoardArrowSpec> arrows = res.visualArrows
          .map((CoachVisualArrowDto a) => a.toBoardArrowSpec())
          .toList(growable: false);
      widget.onArrowsChanged?.call(arrows);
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

  List<RankedCandidateMoveDto> _topQuickCandidates() {
    final List<RankedCandidateMoveDto> ranked = _effectiveRankedCandidates();
    if (ranked.isEmpty) return const <RankedCandidateMoveDto>[];
    return ranked.take(4).toList(growable: false);
  }

  String _resolveRecommendedMotif(CoachExplanationDto? explanation) {
    final String tacticalText =
        explanation?.tacticalAlerts.join(' ').toLowerCase() ?? '';
    if (tacticalText.contains('pin')) return 'pin';
    if (tacticalText.contains('fork')) return 'fork';
    if (tacticalText.contains('skewer')) return 'skewer';
    if (tacticalText.contains('discovered')) return 'discovered';
    if (tacticalText.contains('hanging')) return 'hanging';
    if (tacticalText.contains('battery')) return 'coord';
    if (tacticalText.contains('check')) return 'tactics';

    final String weak = (widget.recommendedWeakMotif ?? '').trim();
    if (weak.isNotEmpty) {
      return weak;
    }

    final String positionalText =
        explanation?.positionalFactors.join(' ').toLowerCase() ?? '';
    if (positionalText.contains('outpost')) return 'outpost';
    if (positionalText.contains('passed pawn') ||
        positionalText.contains('isolated') ||
        positionalText.contains('backward')) {
      return 'pawn_structure';
    }
    if (_focus == 'king_safety') return 'king_safety';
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
        _buildSegmentedCoachModeBar(context),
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
        _buildPersonaSelector(context),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const ValueKey<String>('coach_explain_button'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
          ),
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
        const SizedBox(height: 8),
        _buildSegmentedFocusStrip(context),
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
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Chip(
                key: const ValueKey<String>('coach_persona_badge'),
                visualDensity: VisualDensity.compact,
                avatar: Icon(
                  _personaIcon(explanation.persona),
                  size: 14,
                  color: scheme.primary,
                ),
                label: Text(
                  explanation.visualArrows.isEmpty
                      ? '${explanation.persona.displayName} Coach'
                      : '${explanation.persona.displayName} Coach · ${explanation.visualArrows.length} arrow(s)',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (explanation.visualArrows.isNotEmpty)
                for (final CoachVisualArrowDto arrow
                    in explanation.visualArrows)
                  Chip(
                    key: ValueKey<String>(
                      'coach_arrow_chip_${arrow.from}_${arrow.to}_${arrow.layer}',
                    ),
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      arrow.label != null && arrow.label!.isNotEmpty
                          ? '${arrow.label!} (${arrow.from}→${arrow.to})'
                          : '${arrow.from}→${arrow.to}',
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  ),
            ],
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
              for (final RankedCandidateMoveDto move in _topQuickCandidates())
                Tooltip(
                  message: '${move.san} (${move.tag})',
                  child: ActionChip(
                    key: ValueKey<String>('coach_quick_diag_${move.uci}'),
                    avatar: Icon(
                      move.enginePvRank != null
                          ? Icons.bolt_rounded
                          : Icons.alt_route_rounded,
                      size: 14,
                    ),
                    label: Text(
                      move.san,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: _diagnosingMove
                        ? null
                        : () {
                            setState(() {
                              _selectedCandidateUci = move.uci;
                              _userPickedCandidateOnFen = true;
                            });
                            _runDiagnoseCandidateMove();
                          },
                  ),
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
                  items: _effectiveRankedCandidates()
                      .map(
                        (RankedCandidateMoveDto m) => DropdownMenuItem<String>(
                          value: m.uci,
                          child: Text(
                            m.enginePvRank != null
                                ? '${m.san} (${m.tag})'
                                : m.san,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (String? val) => setState(() {
                    _selectedCandidateUci = val;
                    _userPickedCandidateOnFen = true;
                  }),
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
        const SizedBox(height: 10),
        _buildProviderSettingsDrawer(context, explanation),
        ],
      ],
    );
  }

  Widget _buildSegmentedCoachModeBar(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    Widget segButton({
      required Key key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              key: key,
              borderRadius: BorderRadius.circular(8),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                decoration: BoxDecoration(
                  color: selected ? scheme.primaryContainer : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          segButton(
            key: const ValueKey<String>('coach_mode_explain'),
            label: 'Position Coach',
            selected: !_gmMode,
            onTap: () => setState(() => _gmMode = false),
          ),
          segButton(
            key: const ValueKey<String>('coach_mode_gm'),
            label: 'Think Like a GM',
            selected: _gmMode,
            onTap: () => setState(() => _gmMode = true),
          ),
        ],
      ),
    );
  }

  IconData _personaIcon(CoachPersonaDto persona) {
    return switch (persona) {
      CoachPersonaDto.beginner => Icons.school_outlined,
      CoachPersonaDto.tactical => Icons.bolt_outlined,
      CoachPersonaDto.strategic => Icons.account_tree_outlined,
      CoachPersonaDto.grandmaster => Icons.workspace_premium_outlined,
    };
  }

  Widget _buildPersonaSelector(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey<String>('coach_persona_selector'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Coaching Persona',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _persona.tagline,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final CoachPersonaDto persona in CoachPersonaDto.values)
                Tooltip(
                  message: persona.tagline,
                  child: ChoiceChip(
                    key: ValueKey<String>('coach_persona_${persona.wireName}'),
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(_personaIcon(persona), size: 14),
                    label: Text(
                      persona.displayName,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    selected: _persona == persona,
                    onSelected: _loading
                        ? null
                        : (_) => _runExplain(overridePersona: persona),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedFocusStrip(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey<String>('coach_focus_strip'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        alignment: WrapAlignment.spaceEvenly,
        children: <Widget>[
          for (final (String id, String label) in _focusOptions)
            ChoiceChip(
              key: ValueKey<String>('coach_focus_$id'),
              visualDensity: VisualDensity.compact,
              label: Text(label, style: const TextStyle(fontSize: 11)),
              selected: _focus == id,
              onSelected: (_) => _runExplain(overrideFocus: id),
            ),
        ],
      ),
    );
  }

  Widget _buildProviderSettingsDrawer(
    BuildContext context,
    CoachExplanationDto? explanation,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey<String>('coach_provider_settings_card'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.tune, size: 15, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Coach Engine: ${widget.registry.activeAdapter.displayName}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey<String>('coach_llm_config_button'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () {
                  final bool expanding = !_showLlmConfig;
                  setState(() => _showLlmConfig = expanding);
                  if (expanding) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      final BuildContext? ctx = _llmConfigCardKey.currentContext;
                      if (ctx != null) {
                        Scrollable.ensureVisible(
                          ctx,
                          alignment: 0.5,
                          duration: Duration.zero,
                        );
                      }
                    });
                  }
                },
                child: Text(
                  _showLlmConfig ? 'Hide LLM' : 'Optional LLM',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
          if (widget.registry.adapters.length > 1 || _showLlmConfig) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final CoachAdapter adapter in widget.registry.adapters)
                  ChoiceChip(
                    key: ValueKey<String>(
                      'coach_provider_${adapter.providerId}',
                    ),
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      adapter.displayName,
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected:
                        widget.registry.activeAdapterId == adapter.providerId,
                    onSelected: (_) {
                      widget.registry.selectAdapter(adapter.providerId);
                      if (explanation != null) {
                        _runExplain();
                      }
                    },
                  ),
              ],
            ),
          ],
          if (_showLlmConfig) ...<Widget>[
            const SizedBox(height: 8),
            KeyedSubtree(
              key: _llmConfigCardKey,
              child: Container(
                key: const ValueKey<String>('coach_llm_config_card'),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: scheme.surface,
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
                      labelText:
                          'OpenAI-compatible Endpoint URL (HTTPS / localhost)',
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
                      labelText:
                          'API Key (session memory only, optional for local)',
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
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecommendationsCard(
    BuildContext context,
    CoachExplanationDto? explanation,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String focusMotif = _resolveRecommendedMotif(explanation);
    final LessonRecommendationTarget targetLesson =
        AcademyStage.resolveForMotif(focusMotif);
    final AcademyStage stage = targetLesson.stage;
    final bool hasMistakeDnaMatch =
        (widget.recommendedWeakMotif ?? '').trim().isNotEmpty &&
        widget.recommendedWeakMotif!.trim().toLowerCase() ==
            focusMotif.toLowerCase();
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
                  hasMistakeDnaMatch
                      ? 'Mistake DNA Plan · ${focusMotif.replaceAll('_', ' ')} (${stage.shortLabel})'
                      : 'Coach Study Plan · Focus: ${focusMotif.replaceAll('_', ' ')} (${stage.shortLabel})',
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
                ? 'Target lesson: ${targetLesson.shortLessonTitle} · ${widget.dueAdaptiveCount} adaptive FSRS card(s) due.'
                : 'Target lesson: ${targetLesson.shortLessonTitle} (${stage.title}) · Pair with ${stage.recommendedGmLabel}.',
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
          if (hasActions) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (widget.onOpenRecommendedLesson != null)
                  Tooltip(
                    message:
                        'Open ${targetLesson.shortLessonTitle} (${targetLesson.moduleId})',
                    child: ActionChip(
                      key: const ValueKey<String>('coach_rec_lesson_button'),
                      avatar: const Icon(Icons.school_outlined, size: 14),
                      label: Text(
                        'Study: ${targetLesson.shortLessonTitle}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      onPressed: () =>
                          widget.onOpenRecommendedLesson!(targetLesson.moduleId),
                    ),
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

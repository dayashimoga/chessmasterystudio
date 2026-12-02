import 'package:flutter/foundation.dart';

import '../bridge/bridge_models.dart';
import '../engine/engine_controller.dart';
import '../engine/engine_models.dart';
import '../state/game_session_controller.dart';
import 'review_models.dart';

typedef ReviewFenEvaluator = Future<EngineEvaluationDto?> Function(String fen);

/// Coordinates Subphase 8.2 Post-Game Review: extracts mainline plies from Rust's
/// variation tree, collects genuine Stockfish evaluations when available (without
/// ever fabricating evals offline), evaluates `W(cp)` / `ΔW` / `Accuracy%` / Mistake
/// DNA in `study_core::review`, and drives Critical Moment Walkthrough board jumps.
class PostGameReviewController extends ChangeNotifier {
  PostGameReviewController({
    required this.sessionController,
    required this.engineController,
    ReviewFenEvaluator? customFenEvaluator,
  }) : _customFenEvaluator = customFenEvaluator;

  final GameSessionController sessionController;
  final EngineController engineController;
  final ReviewFenEvaluator? _customFenEvaluator;

  bool _isAnalyzing = false;
  bool _disposed = false;
  int _runGeneration = 0;
  int _completedFens = 0;
  int _totalFens = 0;
  String? _errorMessage;
  PostGameReviewReportDto? _report;
  int _criticalIndex = 0;
  int? _selectedPly;

  bool get isAnalyzing => _isAnalyzing;
  int get completedFens => _completedFens;
  int get totalFens => _totalFens;
  double get progress =>
      _totalFens <= 0 ? 0.0 : (_completedFens / _totalFens).clamp(0.0, 1.0);
  String? get errorMessage => _errorMessage;
  PostGameReviewReportDto? get report => _report;
  int get criticalIndex => _criticalIndex;
  int? get selectedPly => _selectedPly;

  List<ReviewedPlySummaryDto> get criticalMoments =>
      _report?.criticalMoments ?? const <ReviewedPlySummaryDto>[];

  ReviewedPlySummaryDto? get currentCriticalMoment {
    final List<ReviewedPlySummaryDto> items = criticalMoments;
    if (items.isEmpty) return null;
    final int idx = _criticalIndex.clamp(0, items.length - 1);
    return items[idx];
  }

  bool get canStepPreviousCritical =>
      criticalMoments.isNotEmpty && _criticalIndex > 0;

  bool get canStepNextCritical =>
      criticalMoments.isNotEmpty && _criticalIndex < criticalMoments.length - 1;

  /// Extracts chronological mainline plies from `sessionController.variationTree`.
  List<ReviewPlyEvalInputDto> extractMainlinePlies() {
    final VariationTreeDto? tree = sessionController.variationTree;
    if (tree == null) return const <ReviewPlyEvalInputDto>[];

    final Map<int, VariationNodeDto> byId = tree.byId();
    final Set<int> activeSet = tree.activePathIds.toSet();
    final List<ReviewPlyEvalInputDto> out = <ReviewPlyEvalInputDto>[];

    VariationNodeDto? current = byId[tree.rootId];
    while (current != null && current.childrenIds.isNotEmpty) {
      int nextId = current.childrenIds.first;
      for (final int candidateId in current.childrenIds) {
        if (activeSet.contains(candidateId) && candidateId != current.id) {
          nextId = candidateId;
          break;
        }
      }
      final VariationNodeDto? child = byId[nextId];
      if (child == null) break;
      out.add(
        ReviewPlyEvalInputDto(
          ply: child.ply,
          nodeId: child.id,
          parentNodeId: current.id,
          moveSan: child.san ?? '?',
          moveUci: child.uci ?? '',
          sideToMove: current.sideToMove,
          fenBefore: current.fen,
          fenAfter: child.fen,
        ),
      );
      current = child;
    }
    return out;
  }

  /// Runs a full Post-Game Review on the active game's mainline.
  ///
  /// When an engine evaluator or connected `EngineController` is available, searches
  /// each unique FEN cleanly at bounded `depth`. When offline, preserves strict
  /// `"structural_facts_only"` honesty (`accuracy_pct == null`, `Unreviewed`).
  Future<PostGameReviewReportDto?> runReview({
    int depth = 10,
    bool forceOffline = false,
  }) async {
    final int gen = ++_runGeneration;
    _errorMessage = null;
    _isAnalyzing = true;
    _completedFens = 0;
    _totalFens = 0;
    notifyListeners();

    try {
      final List<ReviewPlyEvalInputDto> rawPlies = extractMainlinePlies();
      if (rawPlies.isEmpty) {
        const SideReviewStatsDto emptyStats = SideReviewStatsDto(
          moveCount: 0,
          accuracyPct: null,
          bestCount: 0,
          excellentCount: 0,
          goodCount: 0,
          inaccuracyCount: 0,
          mistakeCount: 0,
          blunderCount: 0,
          unreviewedCount: 0,
          missedWinCount: 0,
          missedDefenseCount: 0,
        );
        const PostGameReviewReportDto emptyReport = PostGameReviewReportDto(
          provenanceTag: 'structural_facts_only',
          engineName: null,
          white: emptyStats,
          black: emptyStats,
          plies: <ReviewedPlySummaryDto>[],
          criticalMoments: <ReviewedPlySummaryDto>[],
          mistakeDna: <MistakeDnaPatternDto>[],
          summary: 'No played moves in the current line yet.',
        );
        if (_disposed || gen != _runGeneration) return null;
        _report = emptyReport;
        _criticalIndex = 0;
        _selectedPly = null;
        _isAnalyzing = false;
        notifyListeners();
        return emptyReport;
      }

      final ReviewFenEvaluator? evaluator = forceOffline
          ? null
          : (_customFenEvaluator ??
              (engineController.isAvailable
                  ? (String fen) => engineController.evaluateFenForReview(
                        fen: fen,
                        depth: depth,
                      )
                  : null));

      final Map<String, EngineEvaluationDto> evalByFen =
          <String, EngineEvaluationDto>{};

      if (evaluator != null) {
        final List<String> uniqueFens = <String>[];
        final Set<String> seen = <String>{};
        for (final ReviewPlyEvalInputDto ply in rawPlies) {
          if (seen.add(ply.fenBefore)) uniqueFens.add(ply.fenBefore);
          if (seen.add(ply.fenAfter)) uniqueFens.add(ply.fenAfter);
        }
        _totalFens = uniqueFens.length;
        notifyListeners();

        for (final String fen in uniqueFens) {
          if (_disposed || gen != _runGeneration) return null;
          final EngineEvaluationDto? ev = await evaluator(fen);
          if (_disposed || gen != _runGeneration) return null;
          if (ev != null && ev.lines.isNotEmpty) {
            evalByFen[fen] = ev;
          }
          _completedFens += 1;
          notifyListeners();
        }
      }

      final List<ReviewPlyEvalInputDto> enriched = rawPlies.map((ply) {
        final EngineEvaluationDto? before = evalByFen[ply.fenBefore];
        final EngineEvaluationDto? after = evalByFen[ply.fenAfter];
        final (int?, int?) beforeScore = _extractScore(before);
        final (int?, int?) afterScore = _extractScore(after);
        final PvLineDto? topBefore =
            (before != null && before.lines.isNotEmpty)
                ? before.lines.first
                : null;
        final String? bestUci = before?.bestMoveUci ??
            (topBefore != null && topBefore.uciMoves.isNotEmpty
                ? topBefore.uciMoves.first
                : null);
        final String? bestSan = (topBefore != null && topBefore.sanMoves.isNotEmpty)
            ? topBefore.sanMoves.first
            : null;
        return ReviewPlyEvalInputDto(
          ply: ply.ply,
          nodeId: ply.nodeId,
          parentNodeId: ply.parentNodeId,
          moveSan: ply.moveSan,
          moveUci: ply.moveUci,
          sideToMove: ply.sideToMove,
          fenBefore: ply.fenBefore,
          fenAfter: ply.fenAfter,
          beforeScoreCp: beforeScore.$1,
          beforeMateIn: beforeScore.$2,
          afterScoreCp: afterScore.$1,
          afterMateIn: afterScore.$2,
          bestMoveUci: bestUci,
          bestMoveSan: bestSan,
          searchDepth: before?.depth,
          searchNodes: before?.nodes,
          searchTimeMs: before?.timeMs,
        );
      }).toList(growable: false);

      final String? engineName = evalByFen.isEmpty
          ? null
          : (engineController.status.engineName ?? 'Stockfish UCI');

      final PostGameReviewReportDto report =
          await sessionController.bridge.evaluatePostGameReview(
        engineName: engineName,
        plies: enriched,
      );
      if (_disposed || gen != _runGeneration) return null;
      _report = report;
      _criticalIndex = 0;
      _selectedPly = report.criticalMoments.isNotEmpty
          ? report.criticalMoments.first.ply
          : (report.plies.isNotEmpty ? report.plies.first.ply : null);
      _isAnalyzing = false;
      notifyListeners();
      return report;
    } catch (e) {
      if (_disposed || gen != _runGeneration) return null;
      _errorMessage = e.toString();
      _isAnalyzing = false;
      notifyListeners();
      return null;
    }
  }

  static (int?, int?) _extractScore(EngineEvaluationDto? eval) {
    if (eval == null || eval.lines.isEmpty) return (null, null);
    return switch (eval.lines.first.score) {
      CentipawnScoreDto(:final value) => (value, null),
      MateInScoreDto(:final moves) => (null, moves),
    };
  }

  /// Steps to the previous critical moment and jumps the board to that move node.
  Future<void> previousCriticalMoment() async {
    if (!canStepPreviousCritical) return;
    await selectCriticalMoment(_criticalIndex - 1);
  }

  /// Steps to the next critical moment and jumps the board to that move node.
  Future<void> nextCriticalMoment() async {
    if (!canStepNextCritical) return;
    await selectCriticalMoment(_criticalIndex + 1);
  }

  /// Selects a critical moment index and jumps `GameSessionController` cleanly.
  Future<void> selectCriticalMoment(
    int index, {
    bool jumpBeforeMove = false,
  }) async {
    final List<ReviewedPlySummaryDto> items = criticalMoments;
    if (items.isEmpty) return;
    final int clamped = index.clamp(0, items.length - 1);
    _criticalIndex = clamped;
    final ReviewedPlySummaryDto item = items[clamped];
    _selectedPly = item.ply;
    notifyListeners();
    await jumpToReviewedPly(item, beforeMove: jumpBeforeMove);
  }

  /// Jumps the authoritative board session to either the move's resulting node
  /// (`nodeId`) or pre-move decision board (`parentNodeId`).
  Future<void> jumpToReviewedPly(
    ReviewedPlySummaryDto ply, {
    bool beforeMove = false,
  }) async {
    _selectedPly = ply.ply;
    notifyListeners();
    final int targetNodeId = beforeMove ? ply.parentNodeId : ply.nodeId;
    try {
      await sessionController.jumpToNode(targetNodeId);
    } on BridgeException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    }
  }

  void clear() {
    _runGeneration += 1;
    _isAnalyzing = false;
    _errorMessage = null;
    _report = null;
    _criticalIndex = 0;
    _selectedPly = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _runGeneration += 1;
    super.dispose();
  }
}

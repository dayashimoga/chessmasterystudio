import 'dart:async';

import 'package:flutter/foundation.dart';

import '../board/board_arrows.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import 'engine_models.dart';
import 'engine_service.dart';

/// Coordinates UCI engine lifecycle, 80ms rapid-scrub debouncing, strict
/// `(sessionId, stateEpoch)` filtering, configurable arrow layers, null-move
/// threat search, and honest unavailable diagnostics (`ENGINE_INTEGRATION.md`).
class EngineController extends ChangeNotifier {
  EngineController({
    required EngineService service,
    StudioBridge? studioBridge,
  })  : _service = service,
        _studioBridge = studioBridge;

  final EngineService _service;
  final StudioBridge? _studioBridge;

  static const int _threatSessionIdBase = 900000000;
  static const int _reviewSessionId = 800000000;

  int? _engineId;
  EngineStatusReportDto _status = const EngineStatusReportDto(
    kind: EngineStateKind.disconnected,
  );
  EngineEvaluationDto? _latestEvaluation;
  EngineEvaluationDto? _threatEvaluation;
  String? _unavailableReason;
  int? _activeSessionId;
  int _activeEpoch = 0;
  String? _activeFen;
  int _multiPvCount = 3;
  bool _threatRequestedForEpoch = false;
  int _reviewTokenCounter = 0;
  final Map<int, Completer<EngineEvaluationDto?>> _pendingReviewEvals =
      <int, Completer<EngineEvaluationDto?>>{};

  final Set<BoardArrowLayer> _enabledArrowLayers = <BoardArrowLayer>{
    BoardArrowLayer.best,
    BoardArrowLayer.candidate,
    BoardArrowLayer.threat,
  };

  Timer? _debounceTimer;
  Timer? _pollTimer;

  EngineStatusReportDto get status => _status;
  EngineEvaluationDto? get latestEvaluation => _latestEvaluation;
  EngineEvaluationDto? get threatEvaluation => _threatEvaluation;
  String? get unavailableReason => _unavailableReason;
  bool get isAvailable => _engineId != null && _status.isReadyOrSearching;
  int get multiPvCount => _multiPvCount;
  Set<BoardArrowLayer> get enabledArrowLayers =>
      Set<BoardArrowLayer>.unmodifiable(_enabledArrowLayers);

  void toggleArrowLayer(BoardArrowLayer layer) {
    if (_enabledArrowLayers.contains(layer)) {
      _enabledArrowLayers.remove(layer);
    } else {
      _enabledArrowLayers.add(layer);
    }
    notifyListeners();
    if (layer == BoardArrowLayer.threat &&
        _enabledArrowLayers.contains(BoardArrowLayer.threat)) {
      _maybeScheduleThreatSearch();
    }
  }

  void setMultiPvCount(int count) {
    final int clamped = count.clamp(1, 5);
    if (_multiPvCount == clamped) return;
    _multiPvCount = clamped;
    notifyListeners();
    final int? sid = _activeSessionId;
    final String? fen = _activeFen;
    if (sid != null && fen != null && isAvailable) {
      scheduleAnalysis(
        sessionId: sid,
        stateEpoch: _activeEpoch,
        fen: fen,
        multipv: _multiPvCount,
      );
    }
  }

  /// Computes visible board arrows strictly from genuine engine evaluations
  /// filtered by `enabledArrowLayers`. Returns empty list if unavailable.
  List<BoardArrowSpec> computeArrows() {
    final List<BoardArrowSpec> out = <BoardArrowSpec>[];
    final EngineEvaluationDto? mainEval = _latestEvaluation;
    if (mainEval != null && mainEval.lines.isNotEmpty) {
      for (final PvLineDto line in mainEval.lines) {
        if (line.uciMoves.isEmpty) continue;
        final String uci = line.uciMoves.first;
        if (uci.length < 4) continue;
        final String from = uci.substring(0, 2);
        final String to = uci.substring(2, 4);

        final BoardArrowLayer layer = switch (line.multipv) {
          1 => BoardArrowLayer.best,
          2 => BoardArrowLayer.candidate,
          _ => BoardArrowLayer.alternative,
        };
        if (_enabledArrowLayers.contains(layer)) {
          out.add(
            BoardArrowSpec(
              from: from,
              to: to,
              layer: layer,
              pvRank: line.multipv,
            ),
          );
        }

        // Defense arrow: opponent's best reply (ply 2 of PV #1) when enabled.
        if (line.multipv == 1 &&
            line.uciMoves.length >= 2 &&
            _enabledArrowLayers.contains(BoardArrowLayer.defense)) {
          final String reply = line.uciMoves[1];
          if (reply.length >= 4) {
            out.add(
              BoardArrowSpec(
                from: reply.substring(0, 2),
                to: reply.substring(2, 4),
                layer: BoardArrowLayer.defense,
                pvRank: 1,
                label: 'Best Reply',
              ),
            );
          }
        }
      }
    }

    final EngineEvaluationDto? threatEval = _threatEvaluation;
    if (_enabledArrowLayers.contains(BoardArrowLayer.threat) &&
        threatEval != null &&
        threatEval.lines.isNotEmpty) {
      final String? threatMove = threatEval.lines.first.uciMoves.isNotEmpty
          ? threatEval.lines.first.uciMoves.first
          : threatEval.bestMoveUci;
      if (threatMove != null && threatMove.length >= 4) {
        out.add(
          BoardArrowSpec(
            from: threatMove.substring(0, 2),
            to: threatMove.substring(2, 4),
            layer: BoardArrowLayer.threat,
            pvRank: 1,
            label: 'Threat (if side-to-move passes)',
          ),
        );
      }
    }

    return out;
  }

  /// Connects to the local Stockfish binary or WebWorker cleanly.
  /// Returns `false` with an honest `unavailableReason` instead of fabricating
  /// engine evaluations when Stockfish is missing/offline.
  Future<bool> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto options = const EngineOptionsDto(),
    String? stockfishWorkerScriptUrl,
  }) async {
    await disconnect();
    _unavailableReason = null;
    _status = const EngineStatusReportDto(kind: EngineStateKind.initializing);
    notifyListeners();

    try {
      final EngineConnectionResult res = await _service.connect(
        binaryPath: binaryPath,
        candidates: candidates,
        options: options,
        stockfishWorkerScriptUrl: stockfishWorkerScriptUrl,
      );
      _engineId = res.engineId;
      _status = res.status;
      _startPolling();
      notifyListeners();
      return true;
    } on BridgeException catch (e) {
      _engineId = null;
      _status = EngineStatusReportDto(
        kind: EngineStateKind.failed,
        failureMessage: e.message,
      );
      _unavailableReason = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _engineId = null;
      _status = EngineStatusReportDto(
        kind: EngineStateKind.failed,
        failureMessage: e.toString(),
      );
      _unavailableReason = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Debounces rapid move-history scrubbing (`80ms`) before submitting a search.
  Future<void> scheduleAnalysis({
    required int sessionId,
    required int stateEpoch,
    required String fen,
    int? multipv,
    SearchLimitDto limit = const DepthLimitDto(14),
    bool analyseMode = true,
    Duration debounce = const Duration(milliseconds: 80),
  }) async {
    final bool positionChanged =
        _activeSessionId != sessionId ||
        _activeEpoch != stateEpoch ||
        _activeFen != fen;
    _activeSessionId = sessionId;
    _activeEpoch = stateEpoch;
    _activeFen = fen;
    final int targetMultiPv = (multipv ?? _multiPvCount).clamp(1, 5);

    if (_latestEvaluation != null &&
        (_latestEvaluation!.sessionId != sessionId ||
            _latestEvaluation!.stateEpoch != stateEpoch)) {
      _latestEvaluation = null;
      _threatEvaluation = null;
      _threatRequestedForEpoch = false;
      notifyListeners();
    } else if (positionChanged) {
      _threatEvaluation = null;
      _threatRequestedForEpoch = false;
    }

    final int? eid = _engineId;
    if (eid == null) return;
    await _service.cancelStaleEpoch(eid, stateEpoch);

    _debounceTimer?.cancel();
    if (debounce == Duration.zero) {
      await _submitSearch(
        engineId: eid,
        sessionId: sessionId,
        stateEpoch: stateEpoch,
        fen: fen,
        multipv: targetMultiPv,
        limit: limit,
        analyseMode: analyseMode,
      );
      return;
    }

    _debounceTimer = Timer(debounce, () {
      _submitSearch(
        engineId: eid,
        sessionId: sessionId,
        stateEpoch: stateEpoch,
        fen: fen,
        multipv: targetMultiPv,
        limit: limit,
        analyseMode: analyseMode,
      );
    });
  }

  Future<void> _submitSearch({
    required int engineId,
    required int sessionId,
    required int stateEpoch,
    required String fen,
    required int multipv,
    required SearchLimitDto limit,
    required bool analyseMode,
  }) async {
    if (_activeSessionId != sessionId ||
        _activeEpoch != stateEpoch ||
        _engineId != engineId) {
      return;
    }
    try {
      await _service.requestSearch(
        engineId: engineId,
        sessionId: sessionId,
        stateEpoch: stateEpoch,
        fen: fen,
        multipv: multipv,
        limit: limit,
        analyseMode: analyseMode,
      );
    } on BridgeException catch (e) {
      _unavailableReason = e.message;
      notifyListeners();
    }
  }

  Future<void> _maybeScheduleThreatSearch() async {
    if (_threatRequestedForEpoch) return;
    final int? eid = _engineId;
    final int? sid = _activeSessionId;
    final String? fen = _activeFen;
    final StudioBridge? bridge = _studioBridge;
    if (eid == null ||
        sid == null ||
        fen == null ||
        bridge == null ||
        !_enabledArrowLayers.contains(BoardArrowLayer.threat)) {
      return;
    }

    final int epochSnapshot = _activeEpoch;
    _threatRequestedForEpoch = true;
    try {
      final String? nulled = await bridge.nullMoveFen(fen);
      if (nulled == null ||
          _activeSessionId != sid ||
          _activeEpoch != epochSnapshot ||
          _engineId != eid) {
        return;
      }
      await _service.requestSearch(
        engineId: eid,
        sessionId: _threatSessionIdBase + sid,
        stateEpoch: epochSnapshot,
        fen: nulled,
        multipv: 1,
        limit: const DepthLimitDto(10),
        analyseMode: true,
      );
    } catch (_) {
      // Null-move skip (e.g. in check) or transient failure does not break primary analysis.
    }
  }

  /// Polls engine status/evaluations explicitly (used by deterministic tests and periodic timer).
  Future<void> pollOnce() async {
    final int? eid = _engineId;
    if (eid == null) return;
    try {
      final EnginePollResult res = await _service.poll(eid);
      _status = res.status;
      bool completedPrimary = false;
      for (final EngineEvaluationDto ev in res.evaluations) {
        if (ev.sessionId == _reviewSessionId) {
          final Completer<EngineEvaluationDto?>? waiter =
              _pendingReviewEvals[ev.stateEpoch];
          if (waiter != null && !waiter.isCompleted && ev.isComplete) {
            waiter.complete(ev);
            _pendingReviewEvals.remove(ev.stateEpoch);
          }
          continue;
        }
        if (ev.stateEpoch != _activeEpoch || _activeSessionId == null) {
          continue;
        }
        if (ev.sessionId == _activeSessionId) {
          _latestEvaluation = ev;
          if (ev.isComplete) {
            completedPrimary = true;
          }
        } else if (ev.sessionId == _threatSessionIdBase + _activeSessionId!) {
          _threatEvaluation = ev;
        }
      }
      if (res.status.kind == EngineStateKind.failed &&
          res.status.failureMessage != null) {
        _unavailableReason = res.status.failureMessage;
      }
      notifyListeners();
      if (completedPrimary &&
          _enabledArrowLayers.contains(BoardArrowLayer.threat)) {
        await _maybeScheduleThreatSearch();
      }
    } on BridgeException catch (e) {
      _unavailableReason = e.message;
      _status = EngineStatusReportDto(
        kind: EngineStateKind.failed,
        failureMessage: e.message,
      );
      notifyListeners();
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 60),
      (_) => pollOnce(),
    );
  }

  /// Runs a bounded single-FEN Stockfish UCI search for Post-Game Review.
  /// Returns `null` cleanly if the engine is offline, disconnects, or times out.
  Future<EngineEvaluationDto?> evaluateFenForReview({
    required String fen,
    int depth = 10,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final int? eid = _engineId;
    if (eid == null || !isAvailable) {
      return null;
    }
    final int token = ++_reviewTokenCounter;
    final Completer<EngineEvaluationDto?> completer =
        Completer<EngineEvaluationDto?>();
    _pendingReviewEvals[token] = completer;
    try {
      await _service.requestSearch(
        engineId: eid,
        sessionId: _reviewSessionId,
        stateEpoch: token,
        fen: fen,
        multipv: 1,
        limit: DepthLimitDto(depth),
        analyseMode: true,
      );
    } catch (_) {
      _pendingReviewEvals.remove(token);
      if (!completer.isCompleted) {
        completer.complete(null);
      }
      return null;
    }
    final Stopwatch sw = Stopwatch()..start();
    while (!completer.isCompleted &&
        sw.elapsed < timeout &&
        _engineId == eid &&
        isAvailable) {
      await pollOnce();
      if (completer.isCompleted) break;
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    _pendingReviewEvals.remove(token);
    if (!completer.isCompleted) {
      completer.complete(null);
    }
    return completer.future;
  }

  Future<void> disconnect() async {
    for (final Completer<EngineEvaluationDto?> waiter
        in _pendingReviewEvals.values) {
      if (!waiter.isCompleted) {
        waiter.complete(null);
      }
    }
    _pendingReviewEvals.clear();
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;
    final int? eid = _engineId;
    _engineId = null;
    if (eid != null) {
      try {
        await _service.disconnect(eid);
      } catch (_) {}
    }
    _activeSessionId = null;
    _activeEpoch = 0;
    _activeFen = null;
    _latestEvaluation = null;
    _threatEvaluation = null;
    _threatRequestedForEpoch = false;
    _status = const EngineStatusReportDto(kind: EngineStateKind.disconnected);
    notifyListeners();
  }

  @override
  void dispose() {
    for (final Completer<EngineEvaluationDto?> waiter
        in _pendingReviewEvals.values) {
      if (!waiter.isCompleted) {
        waiter.complete(null);
      }
    }
    _pendingReviewEvals.clear();
    _debounceTimer?.cancel();
    _pollTimer?.cancel();
    final int? eid = _engineId;
    _engineId = null;
    if (eid != null) {
      _service.disconnect(eid).ignore();
    }
    super.dispose();
  }
}

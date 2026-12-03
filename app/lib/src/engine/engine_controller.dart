import 'dart:async';

import 'package:flutter/foundation.dart';

import '../board/board_arrows.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../storage/studio_database.dart';
import 'engine_models.dart';
import 'engine_platform_paths.dart';
import 'engine_service.dart';

/// Coordinates UCI engine lifecycle, 80ms rapid-scrub debouncing, strict
/// `(sessionId, stateEpoch)` filtering, configurable arrow layers, null-move
/// threat search, Engine Manager config persistence, and genuine UCI probes.
class EngineController extends ChangeNotifier {
  EngineController({
    required EngineService service,
    StudioBridge? studioBridge,
    StudioDatabase? database,
  })  : _service = service,
        _studioBridge = studioBridge,
        _database = database;

  final EngineService _service;
  final StudioBridge? _studioBridge;
  final StudioDatabase? _database;

  static const int _threatSessionIdBase = 900000000;
  static const int _reviewSessionId = 800000000;
  static const int _probeSessionId = 700000000;
  static const String _startingFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  int? _engineId;
  EngineStatusReportDto _status = const EngineStatusReportDto(
    kind: EngineStateKind.disconnected,
  );
  EngineDiscoveryReportDto? _diagnostics;
  EngineConfigDto _config = const EngineConfigDto();
  EngineProbeResultDto? _lastProbe;
  bool _probeRunning = false;
  EngineEvaluationDto? _latestEvaluation;
  EngineEvaluationDto? _threatEvaluation;
  String? _unavailableReason;
  int? _activeSessionId;
  int _activeEpoch = 0;
  String? _activeFen;
  int _multiPvCount = 3;
  bool _threatRequestedForEpoch = false;
  int _reviewTokenCounter = 0;
  int _probeTokenCounter = 0;
  bool _disposed = false;
  final Map<int, Completer<EngineEvaluationDto?>> _pendingReviewEvals =
      <int, Completer<EngineEvaluationDto?>>{};
  final Map<int, Completer<EngineEvaluationDto?>> _pendingProbeEvals =
      <int, Completer<EngineEvaluationDto?>>{};

  final Set<BoardArrowLayer> _enabledArrowLayers = <BoardArrowLayer>{
    BoardArrowLayer.best,
    BoardArrowLayer.candidate,
    BoardArrowLayer.threat,
  };

  Timer? _debounceTimer;
  Timer? _pollTimer;

  EngineStatusReportDto get status => _status;
  EngineDiscoveryReportDto? get diagnostics => _diagnostics;
  EngineConfigDto get config => _config;
  EngineProbeResultDto? get lastProbe => _lastProbe;
  bool get isProbeRunning => _probeRunning;
  EngineEvaluationDto? get latestEvaluation => _latestEvaluation;
  EngineEvaluationDto? get threatEvaluation => _threatEvaluation;
  String? get unavailableReason => _unavailableReason;
  bool get isAvailable => _engineId != null && _status.isReadyOrSearching;
  int get multiPvCount => _multiPvCount;
  Set<BoardArrowLayer> get enabledArrowLayers =>
      Set<BoardArrowLayer>.unmodifiable(_enabledArrowLayers);

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void toggleArrowLayer(BoardArrowLayer layer) {
    if (_enabledArrowLayers.contains(layer)) {
      _enabledArrowLayers.remove(layer);
    } else {
      _enabledArrowLayers.add(layer);
    }
    _safeNotify();
    if (layer == BoardArrowLayer.threat &&
        _enabledArrowLayers.contains(BoardArrowLayer.threat)) {
      _maybeScheduleThreatSearch();
    }
  }

  void setMultiPvCount(int count) {
    final int clamped = count.clamp(1, 5);
    if (_multiPvCount == clamped) return;
    _multiPvCount = clamped;
    _config = _config.copyWith(multiPv: clamped);
    _safeNotify();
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

  /// Loads persisted Engine Manager settings from SQLite `app_settings` cleanly.
  Future<void> loadSavedConfig() async {
    final StudioDatabase? db = _database;
    if (db == null || _disposed) return;
    try {
      final EngineConfigDto loaded = await db.loadEngineConfig();
      if (_disposed) return;
      _config = loaded;
      _multiPvCount = loaded.multiPv;
      _safeNotify();
    } catch (_) {}
  }

  /// Saves Engine Manager configuration and optionally reconnects using updated UCI options.
  Future<bool> updateConfig(
    EngineConfigDto next, {
    bool reconnect = false,
  }) async {
    final EngineConfigDto stamped = next.copyWith(
      updatedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
    _config = stamped;
    _multiPvCount = stamped.multiPv;
    _safeNotify();
    final StudioDatabase? db = _database;
    if (db != null) {
      try {
        await db.saveEngineConfig(stamped);
      } catch (_) {}
    }
    if (reconnect && !_disposed) {
      return connect();
    }
    await refreshDiagnostics(binaryPath: stamped.customBinaryPath);
    return isAvailable;
  }

  /// Attempts to mark a user-supplied Stockfish binary executable (`chmod 0755`).
  Future<bool> repairBinaryPermissions(String path) async {
    final bool ok = await EnginePlatformPaths.ensureExecutable(path);
    await refreshDiagnostics(binaryPath: path);
    return ok;
  }

  /// Executes a genuine live UCI handshake + depth-6 search probe (zero fabrication).
  Future<EngineProbeResultDto> runUciProbe({
    String fen = _startingFen,
    int depth = 6,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    if (_disposed) {
      return const EngineProbeResultDto(
        success: false,
        elapsedMs: 0,
        errorMessage: 'EngineController has been disposed.',
      );
    }
    _probeRunning = true;
    _safeNotify();
    final Stopwatch sw = Stopwatch()..start();
    try {
      if (!isAvailable) {
        final bool connected = await connect();
        if (!connected || !isAvailable) {
          final EngineProbeResultDto failed = EngineProbeResultDto(
            success: false,
            elapsedMs: sw.elapsedMilliseconds,
            errorMessage: _unavailableReason ??
                _diagnostics?.guidance ??
                'Stockfish binary/worker unavailable.',
          );
          _lastProbe = failed;
          return failed;
        }
      }

      final int? eid = _engineId;
      if (eid == null) {
        final EngineProbeResultDto failed = EngineProbeResultDto(
          success: false,
          elapsedMs: sw.elapsedMilliseconds,
          errorMessage: 'No active engine handle.',
        );
        _lastProbe = failed;
        return failed;
      }

      final int token = ++_probeTokenCounter;
      final Completer<EngineEvaluationDto?> completer =
          Completer<EngineEvaluationDto?>();
      _pendingProbeEvals[token] = completer;

      await _service.requestSearch(
        engineId: eid,
        sessionId: _probeSessionId,
        stateEpoch: token,
        fen: fen,
        multipv: 1,
        limit: DepthLimitDto(depth),
        analyseMode: true,
      );

      while (!completer.isCompleted &&
          sw.elapsed < timeout &&
          _engineId == eid &&
          isAvailable &&
          !_disposed) {
        await pollOnce();
        if (completer.isCompleted) break;
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      _pendingProbeEvals.remove(token);
      final EngineEvaluationDto? ev = completer.isCompleted
          ? await completer.future
          : null;
      if (ev == null) {
        final EngineProbeResultDto timeoutRes = EngineProbeResultDto(
          success: false,
          elapsedMs: sw.elapsedMilliseconds,
          engineName: _status.engineName,
          engineAuthor: _status.engineAuthor,
          transportLabel: _status.transportLabel,
          supportsWdl: _status.supportsWdl,
          errorMessage:
              'Connected to engine but probe search timed out before bestmove.',
        );
        _lastProbe = timeoutRes;
        return timeoutRes;
      }

      final EngineProbeResultDto okRes = EngineProbeResultDto(
        success: true,
        elapsedMs: sw.elapsedMilliseconds,
        engineName: _status.engineName,
        engineAuthor: _status.engineAuthor,
        transportLabel: _status.transportLabel,
        supportsWdl: _status.supportsWdl,
        sampleDepth: ev.depth,
        sampleNodes: ev.nodes,
        sampleBestMoveUci: ev.bestMoveUci ??
            (ev.lines.isNotEmpty && ev.lines.first.uciMoves.isNotEmpty
                ? ev.lines.first.uciMoves.first
                : null),
      );
      _lastProbe = okRes;
      return okRes;
    } catch (e) {
      final EngineProbeResultDto failed = EngineProbeResultDto(
        success: false,
        elapsedMs: sw.elapsedMilliseconds,
        errorMessage: e.toString(),
      );
      _lastProbe = failed;
      return failed;
    } finally {
      _probeRunning = false;
      _safeNotify();
    }
  }

  Future<EngineDiscoveryReportDto?> refreshDiagnostics({
    String? binaryPath,
    List<String> candidates = const <String>[],
  }) async {
    if (_disposed) return _diagnostics;
    final String? effectivePath = (binaryPath?.trim().isNotEmpty ?? false)
        ? binaryPath!.trim()
        : (_config.customBinaryPath?.trim().isNotEmpty ?? false)
        ? _config.customBinaryPath!.trim()
        : null;
    final List<String> platformCandidates =
        await EnginePlatformPaths.discoverCandidatePaths();
    final List<String> mergedCandidates = <String>[
      ...candidates,
      ...platformCandidates,
    ];
    final EngineService svc = _service;
    if (svc is EngineDiagnosticsProvider) {
      try {
        _diagnostics = await svc.discoverDiagnostics(
          binaryPath: effectivePath,
          candidates: mergedCandidates,
        );
        _safeNotify();
      } catch (_) {}
    }
    return _diagnostics;
  }

  /// Connects to the local Stockfish binary or WebWorker cleanly.
  /// Returns `false` with an honest `unavailableReason` instead of fabricating
  /// engine evaluations when Stockfish is missing/offline.
  Future<bool> connect({
    String? binaryPath,
    List<String> candidates = const <String>[],
    EngineOptionsDto? options,
    String? stockfishWorkerScriptUrl,
  }) async {
    if (_disposed) return false;
    await disconnect();
    if (_disposed) return false;
    _unavailableReason = null;
    _status = const EngineStatusReportDto(kind: EngineStateKind.initializing);
    _safeNotify();

    final String? effectiveBinaryPath =
        (binaryPath?.trim().isNotEmpty ?? false)
        ? binaryPath!.trim()
        : (_config.customBinaryPath?.trim().isNotEmpty ?? false)
        ? _config.customBinaryPath!.trim()
        : null;
    final String? effectiveWorkerUrl =
        (stockfishWorkerScriptUrl?.trim().isNotEmpty ?? false)
        ? stockfishWorkerScriptUrl!.trim()
        : (_config.webWorkerScriptUrl?.trim().isNotEmpty ?? false)
        ? _config.webWorkerScriptUrl!.trim()
        : null;
    final EngineOptionsDto effectiveOptions =
        options ?? _config.toUciOptions(multiPvOverride: _multiPvCount);

    final List<String> platformCandidates =
        await EnginePlatformPaths.discoverCandidatePaths();
    if (_disposed) return false;
    final List<String> mergedCandidates = <String>[
      ...candidates,
      for (final String path in platformCandidates)
        if (!candidates.contains(path)) path,
    ];

    try {
      final EngineConnectionResult res = await _service.connect(
        binaryPath: effectiveBinaryPath,
        candidates: mergedCandidates,
        options: effectiveOptions,
        stockfishWorkerScriptUrl: effectiveWorkerUrl,
      );
      if (_disposed) {
        await _service.disconnect(res.engineId);
        return false;
      }
      _engineId = res.engineId;
      _status = res.status;
      _startPolling();
      _safeNotify();
      unawaited(
        refreshDiagnostics(
          binaryPath: effectiveBinaryPath,
          candidates: mergedCandidates,
        ),
      );
      return true;
    } on BridgeException catch (e) {
      _engineId = null;
      _status = EngineStatusReportDto(
        kind: EngineStateKind.failed,
        failureMessage: e.message,
      );
      _unavailableReason = e.message;
      _safeNotify();
      unawaited(
        refreshDiagnostics(
          binaryPath: effectiveBinaryPath,
          candidates: mergedCandidates,
        ),
      );
      return false;
    } catch (e) {
      _engineId = null;
      _status = EngineStatusReportDto(
        kind: EngineStateKind.failed,
        failureMessage: e.toString(),
      );
      _unavailableReason = e.toString();
      _safeNotify();
      unawaited(
        refreshDiagnostics(
          binaryPath: effectiveBinaryPath,
          candidates: mergedCandidates,
        ),
      );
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
      _safeNotify();
    } else if (positionChanged) {
      _threatEvaluation = null;
      _threatRequestedForEpoch = false;
    }

    final int? eid = _engineId;
    if (eid == null) return;
    _debounceTimer?.cancel();
    await _service.cancelStaleEpoch(eid, stateEpoch);
    if (_disposed ||
        _engineId != eid ||
        _activeSessionId != sessionId ||
        _activeEpoch != stateEpoch) {
      return;
    }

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
      _safeNotify();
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
    if (eid == null || _disposed) return;
    try {
      final EnginePollResult res = await _service.poll(eid);
      if (_disposed) return;
      _status = res.status;
      bool completedPrimary = false;
      for (final EngineEvaluationDto ev in res.evaluations) {
        if (ev.sessionId == _probeSessionId) {
          final Completer<EngineEvaluationDto?>? probeWaiter =
              _pendingProbeEvals[ev.stateEpoch];
          if (probeWaiter != null && !probeWaiter.isCompleted && ev.isComplete) {
            probeWaiter.complete(ev);
            _pendingProbeEvals.remove(ev.stateEpoch);
          }
          continue;
        }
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
      _safeNotify();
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
      _safeNotify();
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
    for (final Completer<EngineEvaluationDto?> waiter
        in _pendingProbeEvals.values) {
      if (!waiter.isCompleted) {
        waiter.complete(null);
      }
    }
    _pendingProbeEvals.clear();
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
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final Completer<EngineEvaluationDto?> waiter
        in _pendingReviewEvals.values) {
      if (!waiter.isCompleted) {
        waiter.complete(null);
      }
    }
    _pendingReviewEvals.clear();
    for (final Completer<EngineEvaluationDto?> waiter
        in _pendingProbeEvals.values) {
      if (!waiter.isCompleted) {
        waiter.complete(null);
      }
    }
    _pendingProbeEvals.clear();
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

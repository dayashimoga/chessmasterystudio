import 'dart:async';

import 'package:flutter/foundation.dart';

import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../engine/engine_controller.dart';
import '../engine/engine_models.dart';
import '../state/game_session_controller.dart';
import 'chess_clock.dart';
import 'play_models.dart';

/// Orchestrates Playing Mode against calibrated Stockfish UCI or the built-in
/// offline Rust sparring opponent (`analysis_core::sparring`), with clocks,
/// pre-move queueing, and honest provenance labeling (`ADR-0004`).
class PlayModeController extends ChangeNotifier {
  PlayModeController({
    required StudioBridge bridge,
    required GameSessionController sessionController,
    required EngineController engineController,
    ChessClockController? clock,
    PlayOpponentMode opponentMode = PlayOpponentMode.autoPreferStockfish,
  })  : _bridge = bridge,
        _session = sessionController,
        _engine = engineController,
        _clock = clock ?? ChessClockController(),
        _ownsClock = clock == null,
        _opponentMode = opponentMode {
    _session.addListener(_onStateUpdated);
    _engine.addListener(_onStateUpdated);
    _clock.addListener(_onClockUpdated);
  }

  final StudioBridge _bridge;
  final GameSessionController _session;
  final EngineController _engine;
  final ChessClockController _clock;
  final bool _ownsClock;

  PlayOpponentMode _opponentMode;
  OpponentDifficultyPresetDto _difficulty =
      OpponentDifficultyPresetDto.intermediate;
  OpponentPlayingStyleDto _style = OpponentPlayingStyleDto.balanced;
  TimeControlPresetDto _timeControl = TimeControlPresetDto.blitz5p0;
  ChessColorDto _humanColor = ChessColorDto.white;
  bool _allowPreMove = true;

  bool _isPlayingGame = false;
  PlayGameOutcomeKind _outcome = PlayGameOutcomeKind.inProgress;
  String? _resultLabel;
  String? _lastEngineMoveReason;
  String? _lastOpponentSourceTag;
  String? _statusMessage;
  QueuedPreMoveDto? _queuedPreMove;

  int? _lastObservedEpoch;
  int? _pendingEngineEpoch;
  int? _committingEngineEpoch;
  bool _engineThinking = false;
  bool _disposed = false;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  ChessClockController get clock => _clock;
  PlayOpponentMode get opponentMode => _opponentMode;
  OpponentDifficultyPresetDto get difficulty => _difficulty;
  OpponentPlayingStyleDto get style => _style;
  TimeControlPresetDto get timeControl => _timeControl;
  ChessColorDto get humanColor => _humanColor;
  ChessColorDto get engineColor => _humanColor == ChessColorDto.white
      ? ChessColorDto.black
      : ChessColorDto.white;
  bool get allowPreMove => _allowPreMove;

  bool get isPlayingGame => _isPlayingGame;
  PlayGameOutcomeKind get outcome => _outcome;
  bool get isGameActive =>
      _isPlayingGame && _outcome == PlayGameOutcomeKind.inProgress;
  String? get resultLabel => _resultLabel;
  String? get lastEngineMoveReason => _lastEngineMoveReason;
  String? get lastOpponentSourceTag => _lastOpponentSourceTag;
  String? get statusMessage => _statusMessage;
  QueuedPreMoveDto? get queuedPreMove => _queuedPreMove;
  bool get engineThinking => _engineThinking;

  /// True whenever moves will be supplied by Rust `analysis_core::sparring`
  /// rather than an external Stockfish UCI process/worker.
  bool get isUsingBuiltInOpponent =>
      _opponentMode == PlayOpponentMode.builtInTactician ||
      (_opponentMode == PlayOpponentMode.autoPreferStockfish &&
          !_engine.isAvailable);

  /// Whether at least one legal opponent (Stockfish UCI or built-in offline) is active.
  bool get hasAnyPlayableOpponent =>
      _opponentMode != PlayOpponentMode.stockfishOnly || _engine.isAvailable;

  String get activeOpponentLabel {
    if (!isUsingBuiltInOpponent && _engine.isAvailable) {
      return '${_engine.status.engineName ?? "Stockfish"} (UCI)';
    }
    if (isUsingBuiltInOpponent) {
      return 'Built-In Tactician (Offline — Not Stockfish)';
    }
    return 'Stockfish UCI Unavailable';
  }

  bool get isClockPausedForUnavailableEngine =>
      isGameActive && _timeControl.isTimed && !hasAnyPlayableOpponent;
  bool get isHumanTurn =>
      isGameActive && _session.snapshot?.sideToMove == _humanColor;

  void setOpponentMode(PlayOpponentMode value) {
    if (_opponentMode == value) return;
    _opponentMode = value;
    _pendingEngineEpoch = null;
    _committingEngineEpoch = null;
    _engineThinking = false;
    notifyListeners();
    _onStateUpdated();
  }

  void setDifficulty(OpponentDifficultyPresetDto value) {
    if (_difficulty == value) return;
    _difficulty = value;
    notifyListeners();
  }

  void setStyle(OpponentPlayingStyleDto value) {
    if (_style == value) return;
    _style = value;
    notifyListeners();
  }

  void setTimeControl(TimeControlPresetDto value) {
    if (_timeControl == value) return;
    _timeControl = value;
    if (!isGameActive) {
      _clock.configure(value);
    }
    notifyListeners();
  }

  void setHumanColor(ChessColorDto color) {
    if (_humanColor == color) return;
    _humanColor = color;
    notifyListeners();
  }

  void setAllowPreMove(bool enabled) {
    _allowPreMove = enabled;
    if (!enabled) {
      _queuedPreMove = null;
    }
    notifyListeners();
  }

  void queuePreMove(QueuedPreMoveDto move) {
    if (!isGameActive || !_allowPreMove || isHumanTurn) return;
    _queuedPreMove = move;
    _statusMessage = 'Pre-move queued: ${move.from} -> ${move.to}';
    notifyListeners();
  }

  void clearPreMove() {
    if (_queuedPreMove == null) return;
    _queuedPreMove = null;
    _statusMessage = null;
    notifyListeners();
  }

  Future<void> startNewGame({String? fen}) async {
    _isPlayingGame = true;
    _outcome = PlayGameOutcomeKind.inProgress;
    _resultLabel = null;
    _lastEngineMoveReason = null;
    _lastOpponentSourceTag = null;
    _statusMessage = null;
    _queuedPreMove = null;
    _pendingEngineEpoch = null;
    _committingEngineEpoch = null;
    _engineThinking = false;

    await _session.initialize(fen: fen);
    if (_disposed) return;

    _lastObservedEpoch = _session.snapshot?.epoch;
    _clock.configure(_timeControl);

    final bool connected = _opponentMode == PlayOpponentMode.builtInTactician
        ? false
        : await _engine.connect(
            options: _difficulty.toUciOptions(multiPv: _style.requiredMultiPv),
          );
    if (_disposed) return;

    if (hasAnyPlayableOpponent) {
      if (_timeControl.isTimed && _session.snapshot != null) {
        _clock.startForTurn(_session.snapshot!.sideToMove);
      }
      if (!connected) {
        _statusMessage =
            'Playing Built-In Tactician (Offline — Not Stockfish). Connect Stockfish in Engine Manager for GM-level UCI strength.';
      }
    } else {
      final String baseReason = _engine.unavailableReason ??
          'Engine Unavailable — install/configure Stockfish to play engine moves.';
      _statusMessage = _timeControl.isTimed
          ? '$baseReason Clock paused until Stockfish connects.'
          : baseReason;
    }
    notifyListeners();
    _onStateUpdated();
  }

  void stopPlayingMode() {
    _isPlayingGame = false;
    _queuedPreMove = null;
    _engineThinking = false;
    _pendingEngineEpoch = null;
    _committingEngineEpoch = null;
    _clock.stop();
    notifyListeners();
  }

  void resign() {
    if (!isGameActive) return;
    final String winner =
        _humanColor == ChessColorDto.white ? 'Black' : 'White';
    _finishGame(
      PlayGameOutcomeKind.resigned,
      'Resigned — $winner wins',
    );
  }

  void claimDraw() {
    if (!isGameActive) return;
    final String? claimable = _session.snapshot?.claimableDraw;
    if (claimable == null) return;
    _finishGame(
      PlayGameOutcomeKind.drawClaimedOrAutomatic,
      'Draw claimed ($claimable)',
    );
  }

  Future<void> takeback() async {
    if (!isGameActive || _session.snapshot == null) return;
    _queuedPreMove = null;
    _engineThinking = false;
    _pendingEngineEpoch = null;
    _committingEngineEpoch = null;
    try {
      if (_session.snapshot!.sideToMove == engineColor) {
        await _session.undo();
      } else {
        await _session.undo();
        if (_session.snapshot != null &&
            _session.snapshot!.sideToMove != _humanColor) {
          await _session.undo();
        }
      }
      if (_disposed) return;
      _lastObservedEpoch = _session.snapshot?.epoch;
      if (_clock.isTimed &&
          hasAnyPlayableOpponent &&
          _session.snapshot != null) {
        _clock.startForTurn(_session.snapshot!.sideToMove);
      } else if (_clock.isRunning) {
        _clock.pause();
      }
      _statusMessage = 'Move taken back.';
    } on BridgeException catch (e) {
      if (_disposed) return;
      _statusMessage =
          e.code == 'CannotUndoAtRoot' ? 'Nothing to take back.' : e.message;
    }
    _safeNotify();
  }

  void _finishGame(PlayGameOutcomeKind kind, String label) {
    _outcome = kind;
    _resultLabel = label;
    _queuedPreMove = null;
    _engineThinking = false;
    _clock.stop();
    notifyListeners();
  }

  void _onClockUpdated() {
    if (_disposed || !isGameActive) return;
    final ChessColorDto? flagged = _clock.flaggedColor;
    if (flagged != null) {
      final String winner =
          flagged == ChessColorDto.white ? 'Black' : 'White';
      _finishGame(
        PlayGameOutcomeKind.flagged,
        'Time Out — $winner wins on time',
      );
    }
  }

  void _onStateUpdated() {
    if (_disposed || !isGameActive) return;
    final BoardSnapshotDto? snap = _session.snapshot;
    final int? sid = _session.sessionId;
    if (snap == null || sid == null) return;

    if (_checkTerminalStatus(snap)) {
      return;
    }

    // Freeze clocks immediately whenever neither Stockfish UCI nor built-in sparring is enabled.
    if (!hasAnyPlayableOpponent) {
      bool changed = false;
      if (_clock.isRunning) {
        _clock.pause();
        changed = true;
      }
      if (_lastObservedEpoch != null && snap.epoch != _lastObservedEpoch) {
        _lastObservedEpoch = snap.epoch;
        changed = true;
      }
      if (_engineThinking) {
        _engineThinking = false;
        changed = true;
      }
      final String baseReason = _engine.unavailableReason ??
          'Engine Unavailable — cannot generate engine opponent reply.';
      final String nextMsg = _timeControl.isTimed
          ? '$baseReason Clock paused until Stockfish connects.'
          : baseReason;
      if (_statusMessage == null) {
        _statusMessage = nextMsg;
        changed = true;
      }
      if (changed) {
        notifyListeners();
      }
      return;
    }

    // Resume clock if opponent became playable while timed game was paused.
    if (_timeControl.isTimed &&
        !_clock.isRunning &&
        _clock.flaggedColor == null &&
        _lastObservedEpoch == snap.epoch) {
      _clock.startForTurn(snap.sideToMove);
      if (_statusMessage != null &&
          _statusMessage!.contains('Clock paused until Stockfish connects')) {
        _statusMessage = 'Stockfish connected — clock resumed.';
      }
    }

    // Track move commit -> increment clock exactly once and trigger opponent search.
    // Non-move position jumps (`lastTransition == null` or `'undo'`) never add increment.
    if (_lastObservedEpoch != null && snap.epoch != _lastObservedEpoch) {
      final CommittedTransitionDto? tr = _session.lastTransition;
      if (tr != null && tr.epoch == snap.epoch && tr.uci != 'undo') {
        final ChessColorDto movedSide =
            snap.sideToMove == ChessColorDto.white
                ? ChessColorDto.black
                : ChessColorDto.white;
        _clock.onMoveCommitted(movedSide);
      }
      _lastObservedEpoch = snap.epoch;
    }

    if (snap.sideToMove != engineColor) {
      _engineThinking = false;
      return;
    }

    if (!isUsingBuiltInOpponent && _engine.isAvailable) {
      // Check if genuine completed Stockfish evaluation already arrived for this epoch.
      final EngineEvaluationDto? evalDto = _engine.latestEvaluation;
      if (evalDto != null &&
          evalDto.isComplete &&
          evalDto.sessionId == sid &&
          evalDto.stateEpoch == snap.epoch &&
          _committingEngineEpoch != snap.epoch) {
        _committingEngineEpoch = snap.epoch;
        unawaited(_commitEngineEvaluation(snap, evalDto));
        return;
      }

      // Otherwise schedule Stockfish search once for this epoch.
      if (_pendingEngineEpoch != snap.epoch) {
        _pendingEngineEpoch = snap.epoch;
        _engineThinking = true;
        unawaited(
          _engine.scheduleAnalysis(
            sessionId: sid,
            stateEpoch: snap.epoch,
            fen: snap.fen,
            multipv: _style.requiredMultiPv,
            limit: DepthLimitDto(_difficulty.searchDepth),
            analyseMode: false,
            debounce: Duration.zero,
          ),
        );
        notifyListeners();
      }
      return;
    }

    // Built-In Tactician (Offline — Not Stockfish): select deterministic FIDE-legal move via Rust.
    if (_pendingEngineEpoch != snap.epoch &&
        _committingEngineEpoch != snap.epoch) {
      _pendingEngineEpoch = snap.epoch;
      _committingEngineEpoch = snap.epoch;
      _engineThinking = true;
      unawaited(_commitBuiltinSparringMove(snap));
      notifyListeners();
    }
  }

  bool _checkTerminalStatus(BoardSnapshotDto snap) {
    if (snap.gameStatus == GameStatusDto.checkmate) {
      final ChessColorDto winnerColor = snap.winner ??
          (snap.sideToMove == ChessColorDto.white
              ? ChessColorDto.black
              : ChessColorDto.white);
      final String winner =
          winnerColor == ChessColorDto.white ? 'White' : 'Black';
      _finishGame(PlayGameOutcomeKind.checkmate, 'Checkmate — $winner wins');
      return true;
    }
    if (snap.gameStatus == GameStatusDto.stalemate) {
      _finishGame(PlayGameOutcomeKind.stalemate, 'Draw — Stalemate');
      return true;
    }
    if (snap.gameStatus == GameStatusDto.draw) {
      _finishGame(
        PlayGameOutcomeKind.drawClaimedOrAutomatic,
        'Draw (${snap.drawReason ?? "FIDE automatic"})',
      );
      return true;
    }
    return false;
  }

  Future<void> _commitEngineEvaluation(
    BoardSnapshotDto engineTurnSnap,
    EngineEvaluationDto evalDto,
  ) async {
    try {
      final StyledEngineMoveDto? picked = await _bridge.selectStyleMove(
        fen: engineTurnSnap.fen,
        evaluation: evalDto,
        style: _style,
      );
      if (picked == null) {
        if (_disposed ||
            !isGameActive ||
            _session.snapshot?.epoch != engineTurnSnap.epoch) {
          return;
        }
        _engineThinking = false;
        _statusMessage = 'Engine returned no legal move for position.';
        notifyListeners();
        return;
      }

      await _applySelectedOpponentMove(
        engineTurnSnap: engineTurnSnap,
        from: picked.from,
        to: picked.to,
        promotion: picked.promotion,
        reason: picked.styleReason,
        sourceTag: 'stockfish_uci',
      );
    } catch (e) {
      if (_disposed) return;
      _engineThinking = false;
      _queuedPreMove = null;
      _statusMessage = 'Opponent move failed: $e';
      _safeNotify();
    }
  }

  Future<void> _commitBuiltinSparringMove(
    BoardSnapshotDto engineTurnSnap,
  ) async {
    try {
      // Yield a short frame tick so human piece drop animation completes smoothly before reply.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (_disposed ||
          !isGameActive ||
          _session.snapshot?.epoch != engineTurnSnap.epoch) {
        return;
      }
      final BuiltinSparringMoveDto picked = await _bridge.selectSparringMove(
        fen: engineTurnSnap.fen,
        difficulty: _difficulty,
        style: _style,
        seed:
            engineTurnSnap.epoch + (_session.history.length * 31) + _difficulty.index,
      );
      await _applySelectedOpponentMove(
        engineTurnSnap: engineTurnSnap,
        from: picked.from,
        to: picked.to,
        promotion: picked.promotion,
        reason: '${picked.honestLabel}: ${picked.san} — ${picked.reason}',
        sourceTag: picked.sourceTag,
      );
    } catch (e) {
      if (_disposed) return;
      _engineThinking = false;
      _queuedPreMove = null;
      _statusMessage = 'Built-in opponent move failed: $e';
      _safeNotify();
    }
  }

  Future<void> _applySelectedOpponentMove({
    required BoardSnapshotDto engineTurnSnap,
    required String from,
    required String to,
    required PieceKindDto? promotion,
    required String reason,
    required String sourceTag,
  }) async {
    try {
      if (_disposed ||
          !isGameActive ||
          _session.snapshot?.epoch != engineTurnSnap.epoch ||
          !hasAnyPlayableOpponent ||
          (sourceTag == 'builtin_offline_sparring' &&
              !isUsingBuiltInOpponent)) {
        return;
      }

      _lastOpponentSourceTag = sourceTag;
      _lastEngineMoveReason = reason;
      _engineThinking = false;
      if (_session.preview.isActive) {
        _session.exitPreview();
      }
      final CommittedTransitionDto engineTr = await _session.submitMove(
        from,
        to,
        promotion: promotion,
      );
      if (_disposed) return;

      if (_lastObservedEpoch != engineTr.epoch) {
        _lastObservedEpoch = engineTr.epoch;
        _clock.onMoveCommitted(engineColor);
      }

      if (_checkTerminalStatus(engineTr.snapshot)) {
        return;
      }

      final QueuedPreMoveDto? pendingPre = _queuedPreMove;
      if (pendingPre != null &&
          isGameActive &&
          engineTr.snapshot.sideToMove == _humanColor) {
        _queuedPreMove = null;
        try {
          if (_session.preview.isActive) {
            _session.exitPreview();
          }
          final CommittedTransitionDto preTr = await _session.submitMove(
            pendingPre.from,
            pendingPre.to,
            promotion: pendingPre.promotion,
          );
          if (_disposed) return;
          if (_lastObservedEpoch != preTr.epoch) {
            _lastObservedEpoch = preTr.epoch;
            _clock.onMoveCommitted(_humanColor);
          }
          _statusMessage = 'Pre-move ${preTr.san} executed.';
          _checkTerminalStatus(preTr.snapshot);
        } on BridgeException {
          if (_disposed) return;
          _statusMessage =
              'Pre-move ${pendingPre.from}->${pendingPre.to} was illegal and cleared.';
        }
      }
      _safeNotify();
    } catch (e) {
      if (_disposed) return;
      _engineThinking = false;
      _queuedPreMove = null;
      _statusMessage = 'Opponent move failed: $e';
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _session.removeListener(_onStateUpdated);
    _engine.removeListener(_onStateUpdated);
    _clock.removeListener(_onClockUpdated);
    if (_ownsClock) {
      _clock.dispose();
    }
    super.dispose();
  }
}

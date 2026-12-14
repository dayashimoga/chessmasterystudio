import 'package:flutter/foundation.dart';

import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';

/// Isolated read-only preview / What-If state (`ADR-0003`: never mutates authoritative `GameSession`).
class PreviewLayerState {
  const PreviewLayerState({
    this.isActive = false,
    this.baseSnapshot,
    this.baseLegalMoves = const <LegalMoveDto>[],
    this.intents = const <PreviewMoveIntentDto>[],
    this.transitions = const <CommittedTransitionDto>[],
  });

  final bool isActive;
  final BoardSnapshotDto? baseSnapshot;
  final List<LegalMoveDto> baseLegalMoves;
  final List<PreviewMoveIntentDto> intents;
  final List<CommittedTransitionDto> transitions;

  /// Snapshot at the end of the hypothetical preview sequence, or null if inactive.
  BoardSnapshotDto? get activeSnapshot {
    if (!isActive) return null;
    if (transitions.isEmpty) return baseSnapshot;
    return transitions.last.snapshot;
  }

  /// Authoritative Rust legal moves at the hypothetical What-If position.
  List<LegalMoveDto> get activeLegalMoves {
    if (!isActive) return const <LegalMoveDto>[];
    if (transitions.isEmpty) return baseLegalMoves;
    return transitions.last.legalMoves;
  }

  /// Latest hypothetical transition for smooth delta animation inside What-If.
  CommittedTransitionDto? get lastTransition =>
      transitions.isEmpty ? null : transitions.last;
}

/// Authoritative application state & epoch coordinator backed by Rust `chess_core`.
///
/// Owns no chess rules: every move, undo, redo, PGN import, and isolated preview
/// delegates directly to Rust via [`StudioBridge`].
class GameSessionController extends ChangeNotifier {
  GameSessionController({required StudioBridge bridge}) : _bridge = bridge;

  final StudioBridge _bridge;

  int? _sessionId;
  BoardSnapshotDto? _snapshot;
  List<LegalMoveDto> _legalMoves = const <LegalMoveDto>[];
  final List<CommittedTransitionDto> _history = <CommittedTransitionDto>[];
  CommittedTransitionDto? _lastTransition;
  PreviewLayerState _preview = const PreviewLayerState();
  List<String> _pgnMainlineSan = const <String>[];
  VariationTreeDto? _variationTree;
  BridgeException? _lastError;
  bool _busy = false;
  bool _disposed = false;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  int? get sessionId => _sessionId;
  StudioBridge get bridge => _bridge;
  BoardSnapshotDto? get snapshot => _snapshot;
  List<LegalMoveDto> get legalMoves => _legalMoves;
  List<CommittedTransitionDto> get history =>
      List<CommittedTransitionDto>.unmodifiable(_history);
  CommittedTransitionDto? get lastTransition => _lastTransition;
  PreviewLayerState get preview => _preview;
  List<String> get pgnMainlineSan => _pgnMainlineSan;
  VariationTreeDto? get variationTree => _variationTree;
  BridgeException? get lastError => _lastError;
  bool get isBusy => _busy;
  bool get isInitialized => _sessionId != null && _snapshot != null;

  /// Initializes a fresh Rust session (standard start when `fen` is omitted).
  Future<void> initialize({String? fen}) async {
    await _disposeSessionQuietly();
    final created = await _bridge.createSession(fen: fen);
    _sessionId = created.sessionId;
    _snapshot = created.snapshot;
    _legalMoves = created.legalMoves;
    _history.clear();
    _lastTransition = null;
    _preview = const PreviewLayerState();
    _pgnMainlineSan = const <String>[];
    _variationTree = null;
    _lastError = null;
    await _refreshTreeQuietly();
    _safeNotify();
  }

  /// Parses PGN text via Rust `chess_core::parse_pgn` into an active session.
  Future<PgnSessionCreatedDto> loadPgn(String pgn) async {
    final created = await _bridge.parsePgn(pgn);
    await _disposeSessionQuietly();
    _sessionId = created.sessionId;
    _snapshot = created.snapshot;
    _legalMoves = created.legalMoves;
    _history.clear();
    _lastTransition = null;
    _preview = const PreviewLayerState();
    _pgnMainlineSan = created.mainlineSan;
    _variationTree = null;
    _lastError = null;
    await _refreshTreeQuietly();
    _safeNotify();
    return created;
  }

  /// Returns Rust-computed legal destination moves originating from `fromSquare`.
  List<LegalMoveDto> legalMovesFrom(String fromSquare) {
    return _legalMoves
        .where((m) => m.from == fromSquare)
        .toList(growable: false);
  }

  /// Submits a move using the controller's current authoritative epoch.
  ///
  /// Rejects moves while isolated Preview Mode is active so hypothetical
  /// exploration cannot accidentally mutate the real game.
  Future<CommittedTransitionDto> submitMove(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) {
    if (_preview.isActive) {
      throw const BridgeException(
        code: 'PreviewActive',
        message: 'Exit isolated preview mode before committing a game move.',
      );
    }
    final currentEpoch = _snapshot?.epoch ?? 0;
    return applyMoveWithEpoch(
      expectedEpoch: currentEpoch,
      from: from,
      to: to,
      promotion: promotion,
    );
  }

  /// Submits a move with an explicit `expectedEpoch` (enforcing Rust epoch guard).
  Future<CommittedTransitionDto> applyMoveWithEpoch({
    required int expectedEpoch,
    required String from,
    required String to,
    PieceKindDto? promotion,
  }) async {
    final sid = _requireSessionId();
    _busy = true;
    _lastError = null;
    try {
      final transition = await _bridge.applyMove(
        sid,
        MoveIntentDto(
          expectedEpoch: expectedEpoch,
          from: from,
          to: to,
          promotion: promotion,
        ),
      );
      _snapshot = transition.snapshot;
      _legalMoves = transition.legalMoves;
      _lastTransition = transition;
      _history.add(transition);
      await _refreshTreeQuietly();
      return transition;
    } on BridgeException catch (e) {
      _lastError = e;
      rethrow;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  /// Undoes one ply guarded by current (or caller-supplied) epoch.
  Future<CommittedTransitionDto> undo({int? expectedEpoch}) async {
    final sid = _requireSessionId();
    final epoch = expectedEpoch ?? _snapshot?.epoch ?? 0;
    _busy = true;
    _lastError = null;
    try {
      final transition = await _bridge.undo(sid, epoch);
      _snapshot = transition.snapshot;
      _legalMoves = transition.legalMoves;
      _lastTransition = transition;
      _preview = const PreviewLayerState();
      await _refreshTreeQuietly();
      return transition;
    } on BridgeException catch (e) {
      _lastError = e;
      rethrow;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  /// Redoes one ply along `childIndex` guarded by current (or caller-supplied) epoch.
  Future<CommittedTransitionDto> redo({
    int? expectedEpoch,
    int childIndex = 0,
  }) async {
    final sid = _requireSessionId();
    final epoch = expectedEpoch ?? _snapshot?.epoch ?? 0;
    _busy = true;
    _lastError = null;
    try {
      final transition = await _bridge.redo(
        sid,
        epoch,
        childIndex: childIndex,
      );
      _snapshot = transition.snapshot;
      _legalMoves = transition.legalMoves;
      _lastTransition = transition;
      _preview = const PreviewLayerState();
      await _refreshTreeQuietly();
      return transition;
    } on BridgeException catch (e) {
      _lastError = e;
      rethrow;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  /// Jumps directly to `nodeId` in the Rust variation tree.
  Future<BoardSnapshotDto> jumpToNode(
    int nodeId, {
    int? expectedEpoch,
  }) async {
    final sid = _requireSessionId();
    final epoch = expectedEpoch ?? _snapshot?.epoch ?? 0;
    _busy = true;
    _lastError = null;
    try {
      final snap = await _bridge.jumpToNode(sid, epoch, nodeId);
      final legal = await _bridge.legalMoves(sid);
      _snapshot = snap;
      _legalMoves = legal;
      _lastTransition = null;
      _preview = const PreviewLayerState();
      await _refreshTreeQuietly();
      return snap;
    } on BridgeException catch (e) {
      _lastError = e;
      rethrow;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  /// Reloads the authoritative branching variation tree from Rust.
  Future<SessionTreeSnapshotDto> refreshVariationTree() async {
    final sid = _requireSessionId();
    final res = await _bridge.getVariationTree(sid);
    _applyTreeResult(res);
    _safeNotify();
    return res;
  }

  /// Promotes `nodeId` to mainline (`children[0]`) of its parent node.
  Future<SessionTreeSnapshotDto> promoteVariation(
    int nodeId, {
    int? expectedEpoch,
  }) {
    final sid = _requireSessionId();
    final epoch = expectedEpoch ?? _snapshot?.epoch ?? 0;
    return _runTreeMutation(
      () => _bridge.promoteVariation(sid, epoch, nodeId),
    );
  }

  /// Deletes the variation branch rooted at `nodeId`.
  Future<SessionTreeSnapshotDto> deleteVariation(
    int nodeId, {
    int? expectedEpoch,
  }) {
    final sid = _requireSessionId();
    final epoch = expectedEpoch ?? _snapshot?.epoch ?? 0;
    return _runTreeMutation(
      () => _bridge.deleteVariation(sid, epoch, nodeId),
    );
  }

  /// Sets or clears (`null`/empty) the study comment on `nodeId`.
  Future<SessionTreeSnapshotDto> setNodeComment(
    int nodeId,
    String? comment, {
    int? expectedEpoch,
  }) {
    final sid = _requireSessionId();
    final epoch = expectedEpoch ?? _snapshot?.epoch ?? 0;
    return _runTreeMutation(
      () => _bridge.setNodeComment(sid, epoch, nodeId, comment),
    );
  }

  /// Replaces Numeric Annotation Glyphs (`$NAG`) on `nodeId`.
  Future<SessionTreeSnapshotDto> setNodeNags(
    int nodeId,
    List<int> nags, {
    int? expectedEpoch,
  }) {
    final sid = _requireSessionId();
    final epoch = expectedEpoch ?? _snapshot?.epoch ?? 0;
    return _runTreeMutation(
      () => _bridge.setNodeNags(sid, epoch, nodeId, nags),
    );
  }

  Future<SessionTreeSnapshotDto> _runTreeMutation(
    Future<SessionTreeSnapshotDto> Function() op,
  ) async {
    _busy = true;
    _lastError = null;
    try {
      final res = await op();
      _applyTreeResult(res);
      return res;
    } on BridgeException catch (e) {
      _lastError = e;
      rethrow;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  void _applyTreeResult(SessionTreeSnapshotDto res) {
    _snapshot = res.snapshot;
    _legalMoves = res.legalMoves;
    _variationTree = res.tree;
  }

  Future<void> _refreshTreeQuietly() async {
    final sid = _sessionId;
    if (sid == null) return;
    try {
      final res = await _bridge.getVariationTree(sid);
      _variationTree = res.tree;
    } catch (_) {}
  }

  /// Enters or updates isolated What-If exploration without mutating `GameSession`.
  Future<PreviewLayerState> enterPreview(
    List<PreviewMoveIntentDto> moves,
  ) async {
    final sid = _requireSessionId();
    final baseSnap = _preview.isActive ? _preview.baseSnapshot : _snapshot;
    final baseLegal =
        _preview.isActive ? _preview.baseLegalMoves : _legalMoves;
    final transitions = await _bridge.previewFromSession(sid, moves);
    _preview = PreviewLayerState(
      isActive: true,
      baseSnapshot: baseSnap,
      baseLegalMoves: baseLegal,
      intents: List<PreviewMoveIntentDto>.unmodifiable(moves),
      transitions: transitions,
    );
    _lastError = null;
    _safeNotify();
    return _preview;
  }

  /// Plays one hypothetical move in isolated What-If mode (`GameSession` untouched).
  Future<PreviewLayerState> stepPreviewMove(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) {
    final nextIntents = <PreviewMoveIntentDto>[
      if (_preview.isActive) ..._preview.intents,
      PreviewMoveIntentDto(from: from, to: to, promotion: promotion),
    ];
    return enterPreview(nextIntents);
  }

  /// Rewinds the last hypothetical move in isolated What-If mode.
  Future<PreviewLayerState> undoPreviewStep() {
    if (!_preview.isActive || _preview.intents.isEmpty) {
      return enterPreview(const <PreviewMoveIntentDto>[]);
    }
    return enterPreview(
      _preview.intents.sublist(0, _preview.intents.length - 1),
    );
  }

  /// Exits isolated Preview Mode, returning display to authoritative `_snapshot`.
  void exitPreview() {
    if (!_preview.isActive) return;
    _preview = const PreviewLayerState();
    _safeNotify();
  }

  int _requireSessionId() {
    final sid = _sessionId;
    if (sid == null) {
      throw const BridgeException(
        code: 'UninitializedSession',
        message: 'GameSessionController has not been initialized.',
      );
    }
    return sid;
  }

  Future<void> _disposeSessionQuietly() async {
    final sid = _sessionId;
    _sessionId = null;
    if (sid != null) {
      try {
        await _bridge.destroySession(sid);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final sid = _sessionId;
    _sessionId = null;
    if (sid != null) {
      _bridge.destroySession(sid).ignore();
    }
    super.dispose();
  }
}

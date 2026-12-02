import 'package:flutter/foundation.dart';

import '../board/board_arrows.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import 'repertoire_models.dart';

/// Coordinates Stage 9.1 Opening Repertoire Manager, Multi-Branch Opening Tree,
/// Zobrist Transposition Explorer, Custom PGN Builder, and Deviation Drill Trainer.
class OpeningRepertoireController extends ChangeNotifier {
  OpeningRepertoireController({required this.bridge});

  final StudioBridge bridge;

  bool _loading = false;
  bool _disposed = false;
  int _sessionGen = 0;
  String? _errorMessage;

  List<OpeningRepertoireDto> _repertoires = <OpeningRepertoireDto>[];
  int _selectedIndex = 0;
  int _currentNodeId = 0;
  bool _drillMode = false;

  BoardSnapshotDto? _boardSnapshot;
  List<LegalMoveDto> _legalMoves = const <LegalMoveDto>[];
  List<BoardArrowSpec> _arrows = const <BoardArrowSpec>[];

  RepertoireDrillStepResultDto? _lastDrillResult;
  int _drillAttempts = 0;
  int _drillCorrect = 0;
  int _drillDeviations = 0;
  String? _statusMessage;

  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;
  List<OpeningRepertoireDto> get repertoires =>
      List<OpeningRepertoireDto>.unmodifiable(_repertoires);
  int get selectedIndex => _selectedIndex;
  int get currentNodeId => _currentNodeId;
  bool get drillMode => _drillMode;

  OpeningRepertoireDto? get activeRepertoire {
    if (_repertoires.isEmpty) return null;
    final int idx = _selectedIndex.clamp(0, _repertoires.length - 1);
    return _repertoires[idx];
  }

  RepertoireMoveNodeDto? get currentNode {
    final OpeningRepertoireDto? rep = activeRepertoire;
    if (rep == null || _currentNodeId < 0 || _currentNodeId >= rep.nodes.length) {
      return null;
    }
    return rep.nodes[_currentNodeId];
  }

  BoardSnapshotDto? get boardSnapshot => _boardSnapshot;
  List<LegalMoveDto> get legalMoves => _legalMoves;
  List<BoardArrowSpec> get arrows => _arrows;
  RepertoireDrillStepResultDto? get lastDrillResult => _lastDrillResult;
  int get drillAttempts => _drillAttempts;
  int get drillCorrect => _drillCorrect;
  int get drillDeviations => _drillDeviations;
  String? get statusMessage => _statusMessage;

  Future<void> ensureLoaded({bool force = false}) async {
    if (_repertoires.isNotEmpty && !force) return;
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final List<OpeningRepertoireDto> loaded =
          await bridge.listBuiltinRepertoires();
      if (_disposed) return;
      _repertoires = List<OpeningRepertoireDto>.from(loaded);
      _selectedIndex = 0;
      _currentNodeId = _repertoires.isNotEmpty ? _repertoires.first.rootId : 0;
      _arrows = const <BoardArrowSpec>[];
      await _syncBoardToCurrentNode();
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString();
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> selectRepertoire(int index) async {
    if (index < 0 || index >= _repertoires.length) return;
    _selectedIndex = index;
    _currentNodeId = _repertoires[index].rootId;
    _drillMode = false;
    _lastDrillResult = null;
    _arrows = const <BoardArrowSpec>[];
    _statusMessage = null;
    await _syncBoardToCurrentNode();
    if (!_disposed) notifyListeners();
  }

  Future<void> jumpToNode(int nodeId) async {
    final OpeningRepertoireDto? rep = activeRepertoire;
    if (rep == null || nodeId < 0 || nodeId >= rep.nodes.length) return;
    _currentNodeId = nodeId;
    _lastDrillResult = null;
    _arrows = const <BoardArrowSpec>[];
    _statusMessage = null;
    await _syncBoardToCurrentNode();
    if (!_disposed) notifyListeners();
  }

  Future<void> startDrillMode() async {
    final OpeningRepertoireDto? rep = activeRepertoire;
    if (rep == null) return;
    _drillMode = true;
    _lastDrillResult = null;
    _arrows = const <BoardArrowSpec>[];
    _drillAttempts = 0;
    _drillCorrect = 0;
    _drillDeviations = 0;

    int startNodeId = rep.rootId;
    if (rep.side == RepertoireSideDto.black &&
        rep.nodes[startNodeId].childrenIds.isNotEmpty) {
      startNodeId = rep.nodes[startNodeId].childrenIds.first;
      final String whiteSan = rep.nodes[startNodeId].moveSan ?? '1...';
      _statusMessage = 'Opponent opens $whiteSan — play your repertoire reply!';
    } else {
      _statusMessage = 'Play your ${rep.side.label} repertoire line on the board.';
    }
    _currentNodeId = startNodeId;
    await _syncBoardToCurrentNode();
    if (!_disposed) notifyListeners();
  }

  Future<void> exitDrillMode() async {
    _drillMode = false;
    _arrows = const <BoardArrowSpec>[];
    _statusMessage = null;
    await _syncBoardToCurrentNode();
    if (!_disposed) notifyListeners();
  }

  void revealExpectedHintArrow() {
    final OpeningRepertoireDto? rep = activeRepertoire;
    final RepertoireMoveNodeDto? node = currentNode;
    if (rep == null || node == null) return;
    final List<BoardArrowSpec> out = <BoardArrowSpec>[];
    for (int i = 0; i < node.childrenIds.length && i < 3; i++) {
      final int cid = node.childrenIds[i];
      if (cid >= 0 && cid < rep.nodes.length) {
        final String? uci = rep.nodes[cid].moveUci;
        if (uci != null && uci.length >= 4) {
          out.add(
            BoardArrowSpec(
              from: uci.substring(0, 2),
              to: uci.substring(2, 4),
              layer: i == 0 ? BoardArrowLayer.best : BoardArrowLayer.candidate,
              pvRank: i + 1,
            ),
          );
        }
      }
    }
    _arrows = out;
    notifyListeners();
  }

  Future<OpeningRepertoireDto?> importFromPgn({
    required String name,
    required RepertoireSideDto side,
    required String pgn,
  }) async {
    _errorMessage = null;
    try {
      final String id = 'custom_${DateTime.now().millisecondsSinceEpoch}';
      final OpeningRepertoireDto built = await bridge.buildRepertoireFromPgn(
        id: id,
        name: name.trim().isEmpty ? 'Custom Repertoire' : name.trim(),
        side: side,
        pgn: pgn,
      );
      if (_disposed) return null;
      _repertoires.add(built);
      _selectedIndex = _repertoires.length - 1;
      _currentNodeId = built.rootId;
      _drillMode = false;
      _lastDrillResult = null;
      _arrows = const <BoardArrowSpec>[];
      _statusMessage =
          'Imported "${built.name}" (${built.lineCount} lines, ${built.transpositionCount} transpositions).';
      await _syncBoardToCurrentNode();
      if (!_disposed) notifyListeners();
      return built;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<void> handleBoardMove(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    final OpeningRepertoireDto? rep = activeRepertoire;
    if (rep == null) return;
    final String promoSuffix = switch (promotion) {
      PieceKindDto.queen => 'q',
      PieceKindDto.rook => 'r',
      PieceKindDto.bishop => 'b',
      PieceKindDto.knight => 'n',
      _ => '',
    };
    final String uci = '$from$to$promoSuffix';

    if (_drillMode) {
      await _handleDrillMove(rep, uci);
    } else {
      await _handleExtendMove(rep, uci);
    }
  }

  Future<void> _handleExtendMove(OpeningRepertoireDto rep, String uci) async {
    _errorMessage = null;
    try {
      final OpeningRepertoireDto updated = await bridge.addRepertoireMove(
        repertoire: rep,
        parentNodeId: _currentNodeId,
        moveUci: uci,
      );
      if (_disposed) return;
      _repertoires[_selectedIndex] = updated;
      // Find matching child on `_currentNodeId`.
      final RepertoireMoveNodeDto parent = updated.nodes[_currentNodeId];
      for (final int cid in parent.childrenIds) {
        if (updated.nodes[cid].moveUci?.toLowerCase() == uci.toLowerCase()) {
          _currentNodeId = cid;
          break;
        }
      }
      _statusMessage =
          'Added/selected ${updated.nodes[_currentNodeId].displayMoveLabel} in repertoire tree.';
      _arrows = const <BoardArrowSpec>[];
      await _syncBoardToCurrentNode();
      if (!_disposed) notifyListeners();
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> _handleDrillMove(OpeningRepertoireDto rep, String uci) async {
    _errorMessage = null;
    try {
      final RepertoireDrillStepResultDto res =
          await bridge.evaluateRepertoireDrill(
        repertoire: rep,
        currentNodeId: _currentNodeId,
        submittedUci: uci,
      );
      if (_disposed) return;
      _drillAttempts += 1;
      _lastDrillResult = res;
      _statusMessage = res.feedback;

      if (res.expectedMove) {
        _drillCorrect += 1;
        _arrows = const <BoardArrowSpec>[];
        if (res.nextNodeId != null) {
          _currentNodeId = res.nextNodeId!;
        }
        await _syncBoardToCurrentNode();
      } else {
        if (res.deviationDetected) {
          _drillDeviations += 1;
        }
        revealExpectedHintArrow();
      }
      if (!_disposed) notifyListeners();
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> _syncBoardToCurrentNode() async {
    final RepertoireMoveNodeDto? node = currentNode;
    if (node == null) return;
    final int gen = ++_sessionGen;
    try {
      final SessionCreatedDto created = await bridge.createSession(
        fen: node.fen,
      );
      await bridge.destroySession(created.sessionId);
      if (_disposed || gen != _sessionGen) return;
      _boardSnapshot = created.snapshot;
      _legalMoves = created.legalMoves;
    } catch (e) {
      if (_disposed || gen != _sessionGen) return;
      _errorMessage = e.toString();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sessionGen += 1;
    super.dispose();
  }
}

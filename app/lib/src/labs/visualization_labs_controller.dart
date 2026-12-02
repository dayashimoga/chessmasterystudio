import 'package:flutter/foundation.dart';

import '../board/board_arrows.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import 'labs_models.dart';

enum VisualizationLabMode {
  coordinates('Coordinates'),
  knightPath('Knight Path'),
  memoryRecall('Memory Recall'),
  blindfold('Blindfold');

  const VisualizationLabMode(this.label);
  final String label;
}

/// Manages Stage 8.3 Visualization, Coordinate, Knight-Tour, Memory Recall,
/// and Blindfold Chess Trainer Labs backed authoritatively by `study_core::labs`.
class VisualizationLabsController extends ChangeNotifier {
  VisualizationLabsController({required this.bridge});

  final StudioBridge bridge;

  bool _loading = false;
  bool _disposed = false;
  String? _errorMessage;
  VisualizationLabsBundleDto? _bundle;
  VisualizationLabMode _mode = VisualizationLabMode.coordinates;

  // Coordinates drill state
  int _coordIndex = 0;
  int _coordAttempts = 0;
  int _coordCorrect = 0;
  String? _coordFeedback;

  // Knight path state
  int _knightIndex = 0;
  String _knightCurrentSquare = 'a1';
  int _knightHops = 0;
  bool _knightArrived = false;
  final List<String> _knightTrail = <String>['a1'];
  String? _knightFeedback;

  // Memory recall state
  int _memoryIndex = 0;
  bool _memoryPeeking = true;
  BoardSnapshotDto? _memoryPeekSnapshot;
  ChessColorDto _selectedPlacementColor = ChessColorDto.white;
  PieceKindDto _selectedPlacementKind = PieceKindDto.king;
  final Map<String, ({ChessColorDto color, PieceKindDto kind})>
      _placedMemoryPieces =
      <String, ({ChessColorDto color, PieceKindDto kind})>{};
  MemoryGradeReportDto? _memoryGrade;

  // Blindfold sequence state
  int _blindfoldIndex = 0;
  bool _blindfoldShowStartPieces = false;
  bool _blindfoldSolved = false;
  BoardSnapshotDto? _blindfoldSnapshot;
  String? _blindfoldFeedback;

  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;
  VisualizationLabsBundleDto? get bundle => _bundle;
  VisualizationLabMode get mode => _mode;

  // Coordinate getters
  CoordinateDrillPromptDto? get currentCoordPrompt {
    final prompts = _bundle?.coordinatePrompts;
    if (prompts == null || prompts.isEmpty) return null;
    return prompts[_coordIndex % prompts.length];
  }

  int get coordAttempts => _coordAttempts;
  int get coordCorrect => _coordCorrect;
  String? get coordFeedback => _coordFeedback;

  // Knight path getters
  KnightPathChallengeDto? get currentKnightChallenge {
    final list = _bundle?.knightChallenges;
    if (list == null || list.isEmpty) return null;
    return list[_knightIndex % list.length];
  }

  String get knightCurrentSquare => _knightCurrentSquare;
  int get knightHops => _knightHops;
  bool get knightArrived => _knightArrived;
  List<String> get knightTrail => List<String>.unmodifiable(_knightTrail);
  String? get knightFeedback => _knightFeedback;

  // Memory recall getters
  MemoryPuzzleSpecDto? get currentMemoryPuzzle {
    final list = _bundle?.memoryPuzzles;
    if (list == null || list.isEmpty) return null;
    return list[_memoryIndex % list.length];
  }

  bool get memoryPeeking => _memoryPeeking;
  ChessColorDto get selectedPlacementColor => _selectedPlacementColor;
  PieceKindDto get selectedPlacementKind => _selectedPlacementKind;
  Map<String, ({ChessColorDto color, PieceKindDto kind})>
      get placedMemoryPieces => Map.unmodifiable(_placedMemoryPieces);
  MemoryGradeReportDto? get memoryGrade => _memoryGrade;

  // Blindfold getters
  BlindfoldLineChallengeDto? get currentBlindfoldChallenge {
    final list = _bundle?.blindfoldChallenges;
    if (list == null || list.isEmpty) return null;
    return list[_blindfoldIndex % list.length];
  }

  bool get blindfoldShowStartPieces => _blindfoldShowStartPieces;
  bool get blindfoldSolved => _blindfoldSolved;
  String? get blindfoldFeedback => _blindfoldFeedback;

  /// Whether pieces should be visually hidden on the active `ChessBoardView`.
  bool get blindfoldHidePieces {
    return switch (_mode) {
      VisualizationLabMode.coordinates => true,
      VisualizationLabMode.knightPath => false,
      VisualizationLabMode.memoryRecall => false,
      VisualizationLabMode.blindfold =>
        !_blindfoldShowStartPieces && !_blindfoldSolved,
    };
  }

  Set<String> get highlightedSquares {
    switch (_mode) {
      case VisualizationLabMode.coordinates:
        return const <String>{};
      case VisualizationLabMode.knightPath:
        final k = currentKnightChallenge;
        if (k == null) return const <String>{};
        return <String>{_knightCurrentSquare, k.targetSquare};
      case VisualizationLabMode.memoryRecall:
        final MemoryGradeReportDto? g = _memoryGrade;
        if (g == null) return const <String>{};
        return <String>{
          ...g.missingSquares,
          ...g.wrongPieceSquares,
          ...g.extraSquares,
        };
      case VisualizationLabMode.blindfold:
        final bf = currentBlindfoldChallenge;
        if (_blindfoldSolved && bf != null) {
          return <String>{bf.expectedFinalSquare};
        }
        return const <String>{};
    }
  }

  List<BoardArrowSpec> get arrows {
    if (_mode == VisualizationLabMode.knightPath && _knightTrail.length >= 2) {
      final List<BoardArrowSpec> out = <BoardArrowSpec>[];
      for (int i = 0; i + 1 < _knightTrail.length; i++) {
        out.add(
          BoardArrowSpec(
            from: _knightTrail[i],
            to: _knightTrail[i + 1],
            layer: BoardArrowLayer.instructional,
            pvRank: 1,
          ),
        );
      }
      return out;
    }
    return const <BoardArrowSpec>[];
  }

  BoardSnapshotDto get boardSnapshot {
    switch (_mode) {
      case VisualizationLabMode.coordinates:
        return _emptyLabSnapshot();
      case VisualizationLabMode.knightPath:
        final k = currentKnightChallenge;
        final List<PlacedPieceDto> pieces = <PlacedPieceDto>[
          PlacedPieceDto(
            pieceId: 1,
            square: _knightCurrentSquare,
            squareIndex: _sqIndex(_knightCurrentSquare),
            color: ChessColorDto.white,
            kind: PieceKindDto.knight,
          ),
          if (k != null)
            for (int i = 0; i < k.blockedSquares.length; i++)
              PlacedPieceDto(
                pieceId: 100 + i,
                square: k.blockedSquares[i],
                squareIndex: _sqIndex(k.blockedSquares[i]),
                color: ChessColorDto.black,
                kind: PieceKindDto.pawn,
              ),
        ];
        return _snapshotFromPieces(pieces);
      case VisualizationLabMode.memoryRecall:
        if (_memoryPeeking && _memoryPeekSnapshot != null) {
          return _memoryPeekSnapshot!;
        }
        int id = 1;
        final List<PlacedPieceDto> placed = _placedMemoryPieces.entries
            .map(
              (MapEntry<String, ({ChessColorDto color, PieceKindDto kind})> e) =>
                  PlacedPieceDto(
                pieceId: id++,
                square: e.key,
                squareIndex: _sqIndex(e.key),
                color: e.value.color,
                kind: e.value.kind,
              ),
            )
            .toList(growable: false);
        return _snapshotFromPieces(placed);
      case VisualizationLabMode.blindfold:
        return _blindfoldSnapshot ?? _emptyLabSnapshot();
    }
  }

  Future<void> ensureLoaded({bool force = false}) async {
    if (_bundle != null && !force) return;
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final VisualizationLabsBundleDto loaded =
          await bridge.getVisualizationLabs();
      if (_disposed) return;
      _bundle = loaded;
      _resetKnightState();
      await _loadMemoryPeekSnapshot();
      await _loadBlindfoldSnapshot();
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

  Future<void> setMode(VisualizationLabMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    if (mode == VisualizationLabMode.memoryRecall && _memoryPeekSnapshot == null) {
      await _loadMemoryPeekSnapshot();
    } else if (mode == VisualizationLabMode.blindfold &&
        _blindfoldSnapshot == null) {
      await _loadBlindfoldSnapshot();
    }
  }

  Future<void> handleBoardSquareTap(String square) async {
    switch (_mode) {
      case VisualizationLabMode.coordinates:
        _submitCoordinateSquareTap(square);
      case VisualizationLabMode.knightPath:
        await _submitKnightHop(square);
      case VisualizationLabMode.memoryRecall:
        _toggleMemoryPlacement(square);
      case VisualizationLabMode.blindfold:
        await submitBlindfoldAnswer(square);
    }
  }

  void _submitCoordinateSquareTap(String square) {
    final CoordinateDrillPromptDto? prompt = currentCoordPrompt;
    if (prompt == null) return;
    _coordAttempts += 1;
    if (square == prompt.square) {
      _coordCorrect += 1;
      _coordFeedback = 'Correct! Located ${prompt.square} cleanly.';
      _coordIndex += 1;
    } else {
      _coordFeedback =
          'Tapped $square, target is ${prompt.square}. Keep scanning files a–h & ranks 1–8.';
    }
    notifyListeners();
  }

  void submitCoordinateColorGuess(bool guessedLight) {
    final CoordinateDrillPromptDto? prompt = currentCoordPrompt;
    if (prompt == null) return;
    _coordAttempts += 1;
    if (prompt.isLight == guessedLight) {
      _coordCorrect += 1;
      _coordFeedback =
          'Correct! ${prompt.square} is a ${prompt.isLight ? "light" : "dark"} square.';
      _coordIndex += 1;
    } else {
      _coordFeedback =
          '${prompt.square} is actually a ${prompt.isLight ? "light" : "dark"} square.';
    }
    notifyListeners();
  }

  Future<void> selectKnightChallenge(int index) async {
    final list = _bundle?.knightChallenges;
    if (list == null || list.isEmpty) return;
    _knightIndex = index % list.length;
    _resetKnightState();
    notifyListeners();
  }

  void resetKnightChallenge() {
    _resetKnightState();
    notifyListeners();
  }

  void _resetKnightState() {
    final k = currentKnightChallenge;
    if (k == null) return;
    _knightCurrentSquare = k.startSquare;
    _knightHops = 0;
    _knightArrived = false;
    _knightTrail
      ..clear()
      ..add(k.startSquare);
    _knightFeedback = null;
  }

  Future<void> _submitKnightHop(String nextSquare) async {
    final k = currentKnightChallenge;
    if (k == null || _knightArrived) return;
    try {
      final KnightHopCheckResultDto res = await bridge.checkKnightHop(
        currentSquare: _knightCurrentSquare,
        nextSquare: nextSquare,
        targetSquare: k.targetSquare,
        blockedSquares: k.blockedSquares,
      );
      if (_disposed) return;
      _knightFeedback = res.reason;
      if (res.legal) {
        _knightCurrentSquare = nextSquare;
        _knightHops += 1;
        _knightTrail.add(nextSquare);
        _knightArrived = res.arrived;
      }
      notifyListeners();
    } catch (e) {
      if (_disposed) return;
      _knightFeedback = e.toString();
      notifyListeners();
    }
  }

  Future<void> selectMemoryPuzzle(int index) async {
    final list = _bundle?.memoryPuzzles;
    if (list == null || list.isEmpty) return;
    _memoryIndex = index % list.length;
    _memoryPeeking = true;
    _placedMemoryPieces.clear();
    _memoryGrade = null;
    await _loadMemoryPeekSnapshot();
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _loadMemoryPeekSnapshot() async {
    final MemoryPuzzleSpecDto? puzzle = currentMemoryPuzzle;
    if (puzzle == null) return;
    try {
      final BoardSnapshotDto snap = await bridge.validatePositionFen(puzzle.fen);
      if (_disposed) return;
      _memoryPeekSnapshot = snap;
      notifyListeners();
    } catch (_) {}
  }

  void beginMemoryReconstruction() {
    _memoryPeeking = false;
    _placedMemoryPieces.clear();
    _memoryGrade = null;
    notifyListeners();
  }

  void showMemoryPeekAgain() {
    _memoryPeeking = true;
    notifyListeners();
  }

  void setPlacementBrush({ChessColorDto? color, PieceKindDto? kind}) {
    if (color != null) _selectedPlacementColor = color;
    if (kind != null) _selectedPlacementKind = kind;
    notifyListeners();
  }

  void _toggleMemoryPlacement(String square) {
    if (_memoryPeeking) return;
    final existing = _placedMemoryPieces[square];
    if (existing != null &&
        existing.color == _selectedPlacementColor &&
        existing.kind == _selectedPlacementKind) {
      _placedMemoryPieces.remove(square);
    } else {
      _placedMemoryPieces[square] = (
        color: _selectedPlacementColor,
        kind: _selectedPlacementKind,
      );
    }
    _memoryGrade = null;
    notifyListeners();
  }

  Future<MemoryGradeReportDto?> submitMemoryGrade() async {
    final MemoryPuzzleSpecDto? puzzle = currentMemoryPuzzle;
    if (puzzle == null) return null;
    final List<MemoryPiecePlacementDto> submitted = _placedMemoryPieces.entries
        .map(
          (MapEntry<String, ({ChessColorDto color, PieceKindDto kind})> e) =>
              MemoryPiecePlacementDto(
            square: e.key,
            color: e.value.color == ChessColorDto.white ? 'white' : 'black',
            kind: switch (e.value.kind) {
              PieceKindDto.king => 'king',
              PieceKindDto.queen => 'queen',
              PieceKindDto.rook => 'rook',
              PieceKindDto.bishop => 'bishop',
              PieceKindDto.knight => 'knight',
              PieceKindDto.pawn => 'pawn',
            },
          ),
        )
        .toList(growable: false);
    try {
      final MemoryGradeReportDto grade = await bridge.gradeMemoryReconstruction(
        targetFen: puzzle.fen,
        submitted: submitted,
      );
      if (_disposed) return null;
      _memoryGrade = grade;
      notifyListeners();
      return grade;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<void> selectBlindfoldChallenge(int index) async {
    final list = _bundle?.blindfoldChallenges;
    if (list == null || list.isEmpty) return;
    _blindfoldIndex = index % list.length;
    _blindfoldSolved = false;
    _blindfoldFeedback = null;
    await _loadBlindfoldSnapshot();
    if (!_disposed) {
      notifyListeners();
    }
  }

  void toggleBlindfoldPeekStart() {
    _blindfoldShowStartPieces = !_blindfoldShowStartPieces;
    notifyListeners();
  }

  Future<void> _loadBlindfoldSnapshot() async {
    final BlindfoldLineChallengeDto? bf = currentBlindfoldChallenge;
    if (bf == null) return;
    try {
      final BoardSnapshotDto snap =
          await bridge.validatePositionFen(_blindfoldSolved ? bf.finalFen : bf.startFen);
      if (_disposed) return;
      _blindfoldSnapshot = snap;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> submitBlindfoldAnswer(String square) async {
    final BlindfoldLineChallengeDto? bf = currentBlindfoldChallenge;
    if (bf == null) return;
    final String normalized = square.trim().toLowerCase();
    if (normalized == bf.expectedFinalSquare) {
      _blindfoldSolved = true;
      _blindfoldFeedback =
          'Correct! Final move lands on ${bf.expectedFinalSquare}. Revealing final board.';
      await _loadBlindfoldSnapshot();
    } else {
      _blindfoldFeedback =
          'Visualized $normalized — keep tracking the sequence (${bf.sequenceSan.join(' ')}) cleanly.';
    }
    notifyListeners();
  }

  static int _sqIndex(String square) {
    if (square.length < 2) return 0;
    final int f = (square.codeUnitAt(0) - 97).clamp(0, 7);
    final int r = (square.codeUnitAt(1) - 49).clamp(0, 7);
    return (r * 8) + f;
  }

  static BoardSnapshotDto _emptyLabSnapshot() =>
      _snapshotFromPieces(const <PlacedPieceDto>[]);

  static BoardSnapshotDto _snapshotFromPieces(List<PlacedPieceDto> pieces) {
    return BoardSnapshotDto(
      epoch: 0,
      pieces: pieces,
      sideToMove: ChessColorDto.white,
      castlingRights: '-',
      enPassantTarget: null,
      halfmoveClock: 0,
      fullmoveNumber: 1,
      zobristHash: '0',
      fen: '8/8/8/8/8/8/8/8 w - - 0 1',
      inCheck: false,
      checkingSquares: const <String>[],
      gameStatus: GameStatusDto.ongoing,
      winner: null,
      drawReason: null,
      claimableDraw: null,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

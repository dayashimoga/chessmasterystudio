import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../board/board_arrows.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';
import '../engine/engine_controller.dart';
import '../engine/engine_models.dart';
import '../state/game_session_controller.dart';
import '../storage/studio_database.dart';
import 'master_games_models.dart';
import 'tablebase_http_native.dart'
    if (dart.library.js_interop) 'tablebase_http_web.dart' as tb_http;

typedef TablebaseHttpGet = Future<String> Function(Uri endpoint);

/// Coordinates Grandmaster Games Studio browsing, delta-animated playback,
/// Auto-Play, Guess-the-Move prediction scoring & progressive hints,
/// PGN RAV side variations, isolated What-If exploration, genuine Stockfish
/// comparison (`EngineController`), SQLite persistence, and Syzygy probes.
class MasterGamesController extends ChangeNotifier {
  MasterGamesController({
    required this.bridge,
    this.sessionController,
    this.database,
    this.engineController,
    this.autoPlayInterval = const Duration(milliseconds: 1200),
    TablebaseHttpGet? customHttpGet,
  }) : _httpGet = customHttpGet ?? tb_http.fetchTablebaseJsonGet;

  final StudioBridge bridge;
  final GameSessionController? sessionController;
  final StudioDatabase? database;
  final EngineController? engineController;
  final Duration autoPlayInterval;
  final TablebaseHttpGet _httpGet;

  bool _loading = false;
  bool _probingTablebase = false;
  bool _comparingEngine = false;
  bool _disposed = false;
  bool _onlineSyzygyEnabled = false;
  bool _autoPlaying = false;
  String? _errorMessage;

  String _searchQuery = '';
  MasterGameEraDto? _selectedEra;
  String? _selectedTheme;
  String? _selectedConcept;
  String? _selectedOpening;
  String? _selectedPlayer;
  bool _bookmarksOnly = false;
  bool _completedOnly = false;
  bool _offlineDownloadedOnly = false;

  List<MasterGameEntryDto> _allCatalog = const <MasterGameEntryDto>[];
  List<MasterGameEntryDto> _games = const <MasterGameEntryDto>[];
  int _selectedGameIndex = 0;
  int _stepIndex = 0;

  // Subphase 7.2.2 Study Mode, Transition Deltas, Variations, What-If & Engine
  GmStudyMode _studyMode = GmStudyMode.replay;
  MasterGameVariationLineDto? _activeVariation;
  int _variationStepIndex = 0;

  BoardSnapshotDto? _boardSnapshot;
  List<LegalMoveDto> _legalMoves = const <LegalMoveDto>[];
  CommittedTransitionDto? _currentTransition;
  EndgameTablebaseReportDto? _tablebaseReport;

  int _revealedHintCount = 0;
  GmPredictionFeedbackDto? _predictionFeedback;

  bool _whatIfActive = false;
  int _whatIfBasePly = 0;
  String? _whatIfBaseFen;
  final List<PreviewMoveIntentDto> _whatIfIntents = <PreviewMoveIntentDto>[];
  final List<CommittedTransitionDto> _whatIfTransitions =
      <CommittedTransitionDto>[];

  GmEngineCompareDto? _engineCompare;
  Timer? _autoPlayTimer;

  final Map<String, GmGameProgressDto> _progressByGame =
      <String, GmGameProgressDto>{};
  List<GmGameBookmarkDto> _bookmarks = const <GmGameBookmarkDto>[];
  List<GmGameNoteDto> _notes = const <GmGameNoteDto>[];
  final Map<MasterGameEraDto, GmOfflinePackDto> _offlinePacks =
      <MasterGameEraDto, GmOfflinePackDto>{};

  bool get isLoading => _loading;
  bool get isProbingTablebase => _probingTablebase;
  bool get isComparingEngine => _comparingEngine;
  bool get onlineSyzygyEnabled => _onlineSyzygyEnabled;
  bool get isAutoPlaying => _autoPlaying;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  MasterGameEraDto? get selectedEra => _selectedEra;
  String? get selectedTheme => _selectedTheme;
  String? get selectedConcept => _selectedConcept;
  String? get selectedOpening => _selectedOpening;
  String? get selectedPlayer => _selectedPlayer;
  bool get bookmarksOnly => _bookmarksOnly;
  bool get completedOnly => _completedOnly;
  bool get offlineDownloadedOnly => _offlineDownloadedOnly;
  List<MasterGameEntryDto> get games => _games;
  int get totalCatalogCount =>
      _allCatalog.isNotEmpty ? _allCatalog.length : _games.length;
  int get selectedGameIndex => _selectedGameIndex;
  int get stepIndex => _stepIndex;
  GmStudyMode get studyMode => _studyMode;
  MasterGameVariationLineDto? get activeVariation => _activeVariation;
  int get variationStepIndex => _variationStepIndex;
  bool get isInVariation => _activeVariation != null;
  BoardSnapshotDto? get boardSnapshot => _boardSnapshot;
  List<LegalMoveDto> get legalMoves => _legalMoves;
  CommittedTransitionDto? get currentTransition => _currentTransition;
  EndgameTablebaseReportDto? get tablebaseReport => _tablebaseReport;

  int get revealedHintCount => _revealedHintCount;
  GmPredictionFeedbackDto? get predictionFeedback => _predictionFeedback;
  bool get isWhatIfActive => _whatIfActive;
  int get whatIfBasePly => _whatIfBasePly;
  List<String> get whatIfSanLine => _whatIfTransitions
      .map((CommittedTransitionDto t) => t.san)
      .toList(growable: false);
  GmEngineCompareDto? get engineCompare => _engineCompare;

  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedEra != null ||
      _selectedTheme != null ||
      _selectedConcept != null ||
      (_selectedOpening != null && _selectedOpening!.trim().isNotEmpty) ||
      (_selectedPlayer != null && _selectedPlayer!.trim().isNotEmpty) ||
      _bookmarksOnly ||
      _completedOnly ||
      _offlineDownloadedOnly;

  int get completedGamesCount =>
      _progressByGame.values.where((GmGameProgressDto p) => p.completed).length;

  MasterGameEntryDto? get selectedGame {
    if (_games.isEmpty) return null;
    final int idx = _selectedGameIndex.clamp(0, _games.length - 1);
    return _games[idx];
  }

  MasterGameMoveStepDto? get currentStep {
    final MasterGameVariationLineDto? variation = _activeVariation;
    if (variation != null) {
      if (_variationStepIndex <= 0 ||
          _variationStepIndex > variation.steps.length) {
        return null;
      }
      return variation.steps[_variationStepIndex - 1];
    }
    final MasterGameEntryDto? game = selectedGame;
    if (game == null || _stepIndex <= 0 || _stepIndex > game.moves.length) {
      return null;
    }
    return game.moves[_stepIndex - 1];
  }

  String? get currentFen {
    if (_whatIfActive) {
      if (_whatIfTransitions.isNotEmpty) {
        return _whatIfTransitions.last.snapshot.fen;
      }
      return _whatIfBaseFen;
    }
    final MasterGameVariationLineDto? variation = _activeVariation;
    if (variation != null) {
      if (_variationStepIndex <= 0) return variation.anchorFen;
      return variation
          .steps[(_variationStepIndex - 1).clamp(0, variation.steps.length - 1)]
          .fenAfter;
    }
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return sessionController?.snapshot?.fen;
    if (_stepIndex <= 0) return game.startFen;
    return game.moves[(_stepIndex - 1).clamp(0, game.moves.length - 1)].fenAfter;
  }

  String? get activeLastMoveUci {
    if (_whatIfActive && _whatIfTransitions.isNotEmpty) {
      return _whatIfTransitions.last.uci;
    }
    return _currentTransition?.uci ?? currentStep?.moveUci;
  }

  MasterGamePredictionPointDto? get activePredictionPoint {
    if (_whatIfActive || _activeVariation != null) return null;
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return null;
    final int targetPly = _stepIndex + 1;
    for (final MasterGamePredictionPointDto p in game.predictionPoints) {
      if (p.ply == targetPly) return p;
    }
    return null;
  }

  bool get canMakeBoardMove {
    if (selectedGame == null) return false;
    if (_whatIfActive || _studyMode == GmStudyMode.freeAnalysis) {
      return _legalMoves.isNotEmpty;
    }
    if (_studyMode == GmStudyMode.guessMove && activePredictionPoint != null) {
      return _legalMoves.isNotEmpty;
    }
    return false;
  }

  List<BoardArrowSpec> get boardArrows {
    final List<BoardArrowSpec> out = <BoardArrowSpec>[];
    final GmEngineCompareDto? cmp = _engineCompare;
    final String? bestUci = cmp?.engineBestUci;
    if (cmp != null && cmp.isAvailable && bestUci != null && bestUci.length >= 4) {
      out.add(
        BoardArrowSpec(
          from: bestUci.substring(0, 2),
          to: bestUci.substring(2, 4),
          layer: BoardArrowLayer.best,
          label: cmp.evalDisplay,
        ),
      );
    }
    final MasterGamePredictionPointDto? pred = activePredictionPoint;
    if (_studyMode == GmStudyMode.guessMove &&
        pred != null &&
        _revealedHintCount >= 3 &&
        pred.targetUci.length >= 4) {
      out.add(
        BoardArrowSpec(
          from: pred.targetUci.substring(0, 2),
          to: pred.targetUci.substring(2, 4),
          layer: BoardArrowLayer.instructional,
          label: 'Hint',
        ),
      );
    }
    return out;
  }

  bool get canStepPrevious {
    if (_whatIfActive) return _whatIfIntents.isNotEmpty;
    if (_activeVariation != null) return _variationStepIndex > 0;
    return selectedGame != null && _stepIndex > 0;
  }

  bool get canStepNext {
    if (_whatIfActive) return false;
    final MasterGameVariationLineDto? variation = _activeVariation;
    if (variation != null) {
      return _variationStepIndex < variation.steps.length;
    }
    return selectedGame != null && _stepIndex < selectedGame!.moves.length;
  }

  GmGameProgressDto? progressForGame(String gameId) => _progressByGame[gameId];

  GmGameProgressDto? get selectedProgress {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return null;
    return _progressByGame[game.id];
  }

  List<GmGameBookmarkDto> get allBookmarks => _bookmarks;

  List<GmGameBookmarkDto> bookmarksForGame(String gameId) => _bookmarks
      .where((GmGameBookmarkDto b) => b.gameId == gameId)
      .toList(growable: false);

  List<GmGameBookmarkDto> get bookmarksForSelectedGame {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return const <GmGameBookmarkDto>[];
    return bookmarksForGame(game.id);
  }

  GmGameBookmarkDto? get bookmarkAtCurrentPly {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return null;
    for (final GmGameBookmarkDto bm in _bookmarks) {
      if (bm.gameId == game.id && bm.ply == _stepIndex) {
        return bm;
      }
    }
    return null;
  }

  bool get isCurrentPlyBookmarked => bookmarkAtCurrentPly != null;

  List<GmGameNoteDto> get allNotes => _notes;

  List<GmGameNoteDto> notesForGame(String gameId) => _notes
      .where((GmGameNoteDto n) => n.gameId == gameId)
      .toList(growable: false);

  List<GmGameNoteDto> get notesForSelectedGame {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return const <GmGameNoteDto>[];
    return notesForGame(game.id);
  }

  GmGameNoteDto? get noteAtCurrentPly {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return null;
    for (final GmGameNoteDto note in _notes) {
      if (note.gameId == game.id && note.ply == _stepIndex) {
        return note;
      }
    }
    return null;
  }

  List<GmOfflinePackDto> get offlinePacks => MasterGameEraDto.values
      .map(
        (MasterGameEraDto era) =>
            _offlinePacks[era] ?? _defaultPackForEra(era),
      )
      .toList(growable: false);

  bool isGameOfflineReady(MasterGameEntryDto game) =>
      _offlinePacks[game.era]?.downloaded ?? false;

  Future<void> ensureLoaded({bool force = false}) async {
    if (_games.isNotEmpty && !force) return;
    await refreshArchive();
  }

  Future<void> reloadPersistedState() async {
    final StudioDatabase? db = database;
    if (db == null) {
      _seedDefaultOfflinePacks();
      return;
    }
    try {
      final List<GmGameProgressDto> progressList =
          await db.loadGmGameProgressAll();
      final List<GmGameBookmarkDto> bookmarkList =
          await db.loadGmGameBookmarks();
      final List<GmGameNoteDto> noteList = await db.loadGmGameNotes();
      final List<GmOfflinePackDto> packList = await db.loadGmOfflinePacks();
      if (_disposed) return;

      _progressByGame
        ..clear()
        ..addEntries(
          progressList.map(
            (GmGameProgressDto p) =>
                MapEntry<String, GmGameProgressDto>(p.gameId, p),
          ),
        );
      _bookmarks = bookmarkList;
      _notes = noteList;
      _seedDefaultOfflinePacks();
      for (final GmOfflinePackDto pack in packList) {
        _offlinePacks[pack.era] = pack;
      }
    } catch (_) {
      // Never block curated classics from loading if browser/host persistence is restricted.
      _seedDefaultOfflinePacks();
    }
  }

  Future<void> refreshArchive({
    String? query,
    String? theme,
    MasterGameEraDto? era,
    bool updateEra = false,
    String? concept,
    bool updateConcept = false,
    String? opening,
    bool updateOpening = false,
    String? player,
    bool updatePlayer = false,
    bool? bookmarksOnly,
    bool? completedOnly,
    bool? offlineDownloadedOnly,
  }) async {
    stopAutoPlay(notify: false);
    if (query != null) _searchQuery = query;
    _selectedTheme = theme;
    if (updateEra) _selectedEra = era;
    if (updateConcept) _selectedConcept = concept;
    if (updateOpening) _selectedOpening = opening;
    if (updatePlayer) _selectedPlayer = player;
    if (bookmarksOnly != null) _bookmarksOnly = bookmarksOnly;
    if (completedOnly != null) _completedOnly = completedOnly;
    if (offlineDownloadedOnly != null) {
      _offlineDownloadedOnly = offlineDownloadedOnly;
    }

    _loading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      if (_allCatalog.isEmpty) {
        _allCatalog = await bridge.listMasterGames();
      }
      await reloadPersistedState();
      final List<MasterGameEntryDto> fetched = await bridge.listMasterGames(
        query: _searchQuery,
        theme: _selectedTheme,
        era: _selectedEra,
        concept: _selectedConcept,
        player: _selectedPlayer,
        opening: _selectedOpening,
      );
      if (_disposed) return;
      _games = _applyLocalStudyFilters(fetched);
      _selectedGameIndex = 0;
      _stepIndex = 0;
      _resetTransientStudyState();
      await _syncBoardToFen(currentFen);
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString();
    } finally {
      if (!_disposed) {
        _loading = false;
        _safeNotify();
      }
    }
  }

  void _resetTransientStudyState() {
    _activeVariation = null;
    _variationStepIndex = 0;
    _currentTransition = null;
    _tablebaseReport = null;
    _revealedHintCount = 0;
    _predictionFeedback = null;
    _whatIfActive = false;
    _whatIfBaseFen = null;
    _whatIfIntents.clear();
    _whatIfTransitions.clear();
    _engineCompare = null;
  }

  Future<void> setEraFilter(MasterGameEraDto? era) async {
    await refreshArchive(era: era, updateEra: true);
  }

  Future<void> setConceptFilter(String? concept) async {
    await refreshArchive(concept: concept, updateConcept: true);
  }

  Future<void> setOpeningFilter(String? opening) async {
    await refreshArchive(opening: opening, updateOpening: true);
  }

  Future<void> setPlayerFilter(String? player) async {
    await refreshArchive(player: player, updatePlayer: true);
  }

  Future<void> setLocalFilters({
    bool? bookmarksOnly,
    bool? completedOnly,
    bool? offlineDownloadedOnly,
  }) async {
    await refreshArchive(
      bookmarksOnly: bookmarksOnly,
      completedOnly: completedOnly,
      offlineDownloadedOnly: offlineDownloadedOnly,
    );
  }

  Future<void> clearFilters() async {
    await refreshArchive(
      query: '',
      theme: null,
      era: null,
      updateEra: true,
      concept: null,
      updateConcept: true,
      opening: null,
      updateOpening: true,
      player: null,
      updatePlayer: true,
      bookmarksOnly: false,
      completedOnly: false,
      offlineDownloadedOnly: false,
    );
  }

  List<MasterGameEntryDto> _applyLocalStudyFilters(
    List<MasterGameEntryDto> input,
  ) {
    if (!_bookmarksOnly && !_completedOnly && !_offlineDownloadedOnly) {
      return input;
    }
    final Set<String> bookmarkedGameIds =
        _bookmarks.map((GmGameBookmarkDto b) => b.gameId).toSet();
    return input.where((MasterGameEntryDto g) {
      if (_bookmarksOnly && !bookmarkedGameIds.contains(g.id)) {
        return false;
      }
      if (_completedOnly && !(_progressByGame[g.id]?.completed ?? false)) {
        return false;
      }
      if (_offlineDownloadedOnly && !isGameOfflineReady(g)) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  Future<void> selectGame(int index) async {
    if (index < 0 || index >= _games.length) return;
    stopAutoPlay(notify: false);
    _selectedGameIndex = index;
    _stepIndex = 0;
    _resetTransientStudyState();
    await _syncBoardToFen(currentFen);
    _safeNotify();
  }

  Future<void> selectGameById(String gameId) async {
    final int idx = _games.indexWhere((MasterGameEntryDto g) => g.id == gameId);
    if (idx < 0) return;
    await selectGame(idx);
  }

  Future<void> setStudyMode(GmStudyMode mode) async {
    stopAutoPlay(notify: false);
    if (_studyMode == mode) return;
    _studyMode = mode;
    _revealedHintCount = 0;
    _predictionFeedback = null;
    if (mode != GmStudyMode.freeAnalysis && _whatIfActive) {
      await exitWhatIf();
    } else if (mode == GmStudyMode.freeAnalysis &&
        !_whatIfActive &&
        selectedGame != null) {
      await startWhatIfHere();
    } else if (mode == GmStudyMode.guessMove &&
        selectedGame != null &&
        activePredictionPoint == null &&
        selectedGame!.predictionPoints.isNotEmpty) {
      await jumpToNextPrediction();
      return;
    }
    final MasterGameEntryDto? game = selectedGame;
    if (game != null) {
      await _persistProgressForGame(
        game,
        lastPly: _stepIndex,
        studyModeOverride: mode.wireName,
      );
    }
    _safeNotify();
  }

  Future<void> jumpToStep(int step) async {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return;
    if (_whatIfActive) {
      await exitWhatIf();
    }

    final MasterGameVariationLineDto? variation = _activeVariation;
    if (variation != null) {
      final int prev = _variationStepIndex;
      final int next = step.clamp(0, variation.steps.length);
      _variationStepIndex = next;
      _tablebaseReport = null;
      _engineCompare = null;
      if (next == prev + 1 && next > 0) {
        final String baseFen =
            prev == 0 ? variation.anchorFen : variation.steps[prev - 1].fenAfter;
        await _applySingleTransition(baseFen, variation.steps[next - 1].moveUci);
      } else {
        _currentTransition = null;
        await _syncBoardToFen(currentFen);
      }
      _safeNotify();
      return;
    }

    final int prev = _stepIndex;
    final int next = step.clamp(0, game.moves.length);
    _stepIndex = next;
    _tablebaseReport = null;
    _engineCompare = null;
    _revealedHintCount = 0;
    _predictionFeedback = null;

    if (next == prev + 1 && next > 0) {
      final String baseFen =
          prev == 0 ? game.startFen : game.moves[prev - 1].fenAfter;
      await _applySingleTransition(baseFen, game.moves[next - 1].moveUci);
    } else {
      _currentTransition = null;
      await _syncBoardToFen(currentFen);
    }

    await _persistProgressForGame(
      game,
      lastPly: _stepIndex,
      markCompletedIfAtEnd: true,
    );
    _safeNotify();
  }

  Future<void> nextStep() async {
    if (!canStepNext) return;
    if (_activeVariation != null) {
      await jumpToStep(_variationStepIndex + 1);
      return;
    }
    await jumpToStep(_stepIndex + 1);
  }

  Future<void> previousStep() async {
    if (_whatIfActive) {
      await undoWhatIfMove();
      return;
    }
    if (!canStepPrevious) return;
    if (_activeVariation != null) {
      await jumpToStep(_variationStepIndex - 1);
      return;
    }
    await jumpToStep(_stepIndex - 1);
  }

  void startAutoPlay() {
    if (_autoPlaying || !canStepNext || _whatIfActive) return;
    _autoPlaying = true;
    _safeNotify();
    _autoPlayTimer?.cancel();
    _autoPlayTimer = Timer.periodic(autoPlayInterval, (_) {
      unawaited(_onAutoPlayTick());
    });
  }

  void stopAutoPlay({bool notify = true}) {
    final bool wasPlaying = _autoPlaying;
    _autoPlaying = false;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    if (wasPlaying && notify) {
      _safeNotify();
    }
  }

  void toggleAutoPlay() {
    if (_autoPlaying) {
      stopAutoPlay();
    } else {
      startAutoPlay();
    }
  }

  Future<void> _onAutoPlayTick() async {
    if (_disposed || !_autoPlaying) return;
    if (!canStepNext ||
        (_studyMode == GmStudyMode.guessMove && activePredictionPoint != null)) {
      stopAutoPlay();
      return;
    }
    await nextStep();
    if (_disposed) return;
    if (!canStepNext ||
        (_studyMode == GmStudyMode.guessMove && activePredictionPoint != null)) {
      stopAutoPlay();
    }
  }

  Future<void> enterVariation(MasterGameVariationLineDto variation) async {
    stopAutoPlay(notify: false);
    if (_whatIfActive) {
      await exitWhatIf();
    }
    _activeVariation = variation;
    _variationStepIndex = 0;
    _stepIndex = variation.branchAtPly;
    _tablebaseReport = null;
    _engineCompare = null;
    if (variation.steps.isNotEmpty) {
      _variationStepIndex = 1;
      await _applySingleTransition(
        variation.anchorFen,
        variation.steps.first.moveUci,
      );
    } else {
      _currentTransition = null;
      await _syncBoardToFen(variation.anchorFen);
    }
    _safeNotify();
  }

  Future<void> exitVariation() async {
    final MasterGameVariationLineDto? prev = _activeVariation;
    if (prev == null) return;
    stopAutoPlay(notify: false);
    _activeVariation = null;
    _variationStepIndex = 0;
    _stepIndex = prev.branchAtPly;
    _currentTransition = null;
    _engineCompare = null;
    await _syncBoardToFen(currentFen);
    _safeNotify();
  }

  Future<void> jumpToNextPrediction() async {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null || game.predictionPoints.isEmpty) return;
    stopAutoPlay(notify: false);
    if (_whatIfActive) {
      await exitWhatIf();
    }
    if (_activeVariation != null) {
      await exitVariation();
    }
    MasterGamePredictionPointDto? target;
    for (final MasterGamePredictionPointDto p in game.predictionPoints) {
      if (p.ply - 1 > _stepIndex) {
        target = p;
        break;
      }
    }
    target ??= game.predictionPoints.first;
    _studyMode = GmStudyMode.guessMove;
    await jumpToStep(target.ply - 1);
  }

  void revealNextHint() {
    final MasterGamePredictionPointDto? pred = activePredictionPoint;
    if (pred == null) return;
    if (_revealedHintCount < pred.hints.length) {
      _revealedHintCount += 1;
      _safeNotify();
    }
  }

  Future<void> handleBoardMove(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    if (_disposed || selectedGame == null) return;
    if (_whatIfActive || _studyMode == GmStudyMode.freeAnalysis) {
      await _playWhatIfMove(from, to, promotion: promotion);
      return;
    }
    final MasterGamePredictionPointDto? pred = activePredictionPoint;
    if (_studyMode == GmStudyMode.guessMove && pred != null) {
      await submitPredictionMove(from, to, promotion: promotion);
    }
  }

  Future<GmPredictionFeedbackDto?> submitPredictionMove(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    final MasterGameEntryDto? game = selectedGame;
    final MasterGamePredictionPointDto? pred = activePredictionPoint;
    if (game == null || pred == null) return null;

    final String promoSuffix = switch (promotion) {
      PieceKindDto.queen => 'q',
      PieceKindDto.rook => 'r',
      PieceKindDto.bishop => 'b',
      PieceKindDto.knight => 'n',
      _ => '',
    };
    final String uci = '$from$to$promoSuffix'.toLowerCase();
    final bool isTarget = uci == pred.targetUci.toLowerCase();
    final bool isAlt =
        pred.altUcis.any((String alt) => alt.toLowerCase() == uci);
    final bool matched = isTarget || isAlt;

    final GmGameProgressDto? prev = _progressByGame[game.id];
    final int attempts = (prev?.predictionAttempts ?? 0) + 1;
    final int correct = (prev?.predictionCorrect ?? 0) + (matched ? 1 : 0);
    final double accuracy = (100.0 * correct) / attempts;

    if (matched) {
      await _applySingleTransition(pred.fenBefore, pred.targetUci);
      _stepIndex = pred.ply;
      _engineCompare = null;
    } else if (_revealedHintCount == 0 && pred.hints.isNotEmpty) {
      _revealedHintCount = 1;
    }

    final GmPredictionFeedbackDto feedback = GmPredictionFeedbackDto(
      ply: pred.ply,
      prompt: pred.prompt,
      status: matched ? GmPredictionStatus.correct : GmPredictionStatus.wrong,
      targetSan: pred.targetSan,
      rationale: pred.rationale,
      hintsRevealed: _revealedHintCount,
      hints: pred.hints,
      submittedUci: uci,
      matchedAlternative: !isTarget && isAlt,
      annotationSource: pred.annotationSource,
    );
    _predictionFeedback = feedback;

    await _persistProgressForGame(
      game,
      lastPly: _stepIndex,
      studyModeOverride: GmStudyMode.guessMove.wireName,
      predictionAttempts: attempts,
      predictionCorrect: correct,
      accuracyPct: accuracy,
      markCompletedIfAtEnd: matched,
    );
    _safeNotify();
    return feedback;
  }

  Future<void> startWhatIfHere() async {
    final String? base = currentFen;
    if (base == null || base.isEmpty) return;
    stopAutoPlay(notify: false);
    _whatIfActive = true;
    _whatIfBasePly = _stepIndex;
    _whatIfBaseFen = base;
    _whatIfIntents.clear();
    _whatIfTransitions.clear();
    _currentTransition = null;
    _engineCompare = null;
    await _syncBoardToFen(base);
    _safeNotify();
  }

  Future<void> _playWhatIfMove(
    String from,
    String to, {
    PieceKindDto? promotion,
  }) async {
    if (!_whatIfActive) {
      await startWhatIfHere();
    }
    final String? base = _whatIfBaseFen;
    if (base == null) return;
    final PreviewMoveIntentDto intent = PreviewMoveIntentDto(
      from: from,
      to: to,
      promotion: promotion,
    );
    final List<PreviewMoveIntentDto> candidate = <PreviewMoveIntentDto>[
      ..._whatIfIntents,
      intent,
    ];
    try {
      final List<CommittedTransitionDto> transitions =
          await bridge.previewFromFen(base, candidate);
      if (_disposed || transitions.isEmpty) return;
      _whatIfIntents
        ..clear()
        ..addAll(candidate);
      _whatIfTransitions
        ..clear()
        ..addAll(transitions);
      final CommittedTransitionDto last = transitions.last;
      _currentTransition = last;
      _boardSnapshot = last.snapshot;
      _legalMoves = last.legalMoves;
      _engineCompare = null;
      _errorMessage = null;
      _safeNotify();
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString();
      _safeNotify();
    }
  }

  Future<void> undoWhatIfMove() async {
    if (!_whatIfActive || _whatIfIntents.isEmpty) return;
    _whatIfIntents.removeLast();
    _whatIfTransitions.removeLast();
    _engineCompare = null;
    if (_whatIfTransitions.isNotEmpty) {
      final CommittedTransitionDto last = _whatIfTransitions.last;
      _currentTransition = last;
      _boardSnapshot = last.snapshot;
      _legalMoves = last.legalMoves;
    } else {
      _currentTransition = null;
      await _syncBoardToFen(_whatIfBaseFen);
    }
    _safeNotify();
  }

  Future<void> exitWhatIf() async {
    if (!_whatIfActive) return;
    _whatIfActive = false;
    _whatIfBaseFen = null;
    _whatIfIntents.clear();
    _whatIfTransitions.clear();
    _currentTransition = null;
    _engineCompare = null;
    if (_studyMode == GmStudyMode.freeAnalysis) {
      _studyMode = GmStudyMode.replay;
    }
    await _syncBoardToFen(currentFen);
    _safeNotify();
  }

  /// Evaluates `currentFen` strictly via genuine Stockfish UCI search on
  /// `engineController`. Degrades honestly with `"engine_unavailable"` when
  /// Stockfish is disconnected — never fabricates engine scores.
  Future<GmEngineCompareDto?> compareWithEngine() async {
    final String? fen = currentFen;
    if (fen == null || fen.isEmpty) return null;

    final MasterGameEntryDto? game = selectedGame;
    final String? gmNextSan = (!_whatIfActive &&
            _activeVariation == null &&
            game != null &&
            _stepIndex < game.moves.length)
        ? game.moves[_stepIndex].moveSan
        : null;

    final EngineController? eng = engineController;
    if (eng == null || !eng.isAvailable) {
      final GmEngineCompareDto offline = GmEngineCompareDto(
        isAvailable: false,
        fen: fen,
        gmMoveSan: gmNextSan,
        evalDisplay: 'Engine Disconnected',
        summary:
            'Stockfish is disconnected. Connect an authentic Stockfish UCI engine in Engine Manager to compare lines (no evaluation fabricated).',
        provenanceTag: 'engine_unavailable',
      );
      _engineCompare = offline;
      _safeNotify();
      return offline;
    }

    _comparingEngine = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final EngineEvaluationDto? eval =
          await eng.evaluateFenForReview(fen: fen, depth: 12);
      if (_disposed) return null;
      if (eval == null || eval.lines.isEmpty) {
        final GmEngineCompareDto none = GmEngineCompareDto(
          isAvailable: false,
          fen: fen,
          gmMoveSan: gmNextSan,
          evalDisplay: 'Unavailable',
          summary:
              'Engine search did not return a verified line for this position.',
          provenanceTag: 'engine_unavailable',
        );
        _engineCompare = none;
        return none;
      }
      final PvLineDto top = eval.lines.first;
      final String? bestUci =
          top.uciMoves.isNotEmpty ? top.uciMoves.first : eval.bestMoveUci;
      final String? bestSan =
          top.sanMoves.isNotEmpty ? top.sanMoves.first : bestUci;
      final String evalLabel = switch (top.score) {
        CentipawnScoreDto(:final int value) =>
          '${value >= 0 ? '+' : ''}${(value / 100.0).toStringAsFixed(2)}',
        MateInScoreDto(:final int moves) =>
          moves > 0 ? '#+$moves' : '#$moves',
      };
      final String gmPart = gmNextSan == null ? '' : 'GM played $gmNextSan · ';
      final GmEngineCompareDto report = GmEngineCompareDto(
        isAvailable: true,
        fen: fen,
        gmMoveSan: gmNextSan,
        engineBestSan: bestSan,
        engineBestUci: bestUci,
        evalDisplay: evalLabel,
        depth: eval.depth,
        nodes: eval.nodes,
        pvSan: top.sanMoves.take(5).toList(growable: false),
        summary:
            '${gmPart}Stockfish depth ${eval.depth} (${eval.nodes} nodes): ${bestSan ?? "-"} ($evalLabel).',
        provenanceTag: 'stockfish_uci_verified',
      );
      _engineCompare = report;
      return report;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = e.toString();
      return null;
    } finally {
      if (!_disposed) {
        _comparingEngine = false;
        _safeNotify();
      }
    }
  }

  Future<void> toggleSelectedGameCompleted() async {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return;
    final GmGameProgressDto? prev = _progressByGame[game.id];
    final bool nextCompleted = !(prev?.completed ?? false);
    await _persistProgressForGame(
      game,
      lastPly: _stepIndex,
      completedOverride: nextCompleted,
    );
    _safeNotify();
  }

  Future<void> toggleBookmarkAtCurrentPly({String? label}) async {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return;
    final GmGameBookmarkDto? existing = bookmarkAtCurrentPly;
    if (existing != null) {
      await deleteBookmark(existing.bookmarkId);
      return;
    }
    final String fen = currentFen ?? game.startFen;
    final String autoLabel = currentStep == null
        ? 'Start Position'
        : '${currentStep!.moveNumberLabel} (Ply $_stepIndex)';
    final GmGameBookmarkDto entry = GmGameBookmarkDto(
      bookmarkId: 'bm_${game.id}_$_stepIndex',
      gameId: game.id,
      ply: _stepIndex,
      fen: fen,
      label: (label != null && label.trim().isNotEmpty)
          ? label.trim()
          : autoLabel,
      createdAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
    await database?.upsertGmGameBookmark(entry);
    if (_disposed) return;
    _bookmarks = <GmGameBookmarkDto>[entry, ..._bookmarks];
    if (_bookmarksOnly) {
      _games = _applyLocalStudyFilters(_games);
    }
    _safeNotify();
  }

  Future<void> deleteBookmark(String bookmarkId) async {
    await database?.deleteGmGameBookmark(bookmarkId);
    if (_disposed) return;
    _bookmarks = _bookmarks
        .where((GmGameBookmarkDto b) => b.bookmarkId != bookmarkId)
        .toList(growable: false);
    if (_bookmarksOnly) {
      _games = _applyLocalStudyFilters(_games);
    }
    _safeNotify();
  }

  Future<void> saveNoteAtCurrentPly(String rawBody) async {
    final MasterGameEntryDto? game = selectedGame;
    if (game == null) return;
    final String body = rawBody.trim();
    final GmGameNoteDto? existing = noteAtCurrentPly;
    if (body.isEmpty) {
      if (existing != null) {
        await deleteNote(existing.noteId);
      }
      return;
    }
    final GmGameNoteDto entry = GmGameNoteDto(
      noteId: existing?.noteId ?? 'note_${game.id}_$_stepIndex',
      gameId: game.id,
      ply: _stepIndex,
      fen: currentFen ?? game.startFen,
      body: body,
      updatedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
    await database?.upsertGmGameNote(entry);
    if (_disposed) return;
    _notes = <GmGameNoteDto>[
      entry,
      ..._notes.where((GmGameNoteDto n) => n.noteId != entry.noteId),
    ];
    _safeNotify();
  }

  Future<void> deleteNote(String noteId) async {
    await database?.deleteGmGameNote(noteId);
    if (_disposed) return;
    _notes = _notes
        .where((GmGameNoteDto n) => n.noteId != noteId)
        .toList(growable: false);
    _safeNotify();
  }

  Future<void> toggleOfflinePack(MasterGameEraDto era) async {
    final GmOfflinePackDto current =
        _offlinePacks[era] ?? _defaultPackForEra(era);
    final GmOfflinePackDto updated = GmOfflinePackDto(
      packId: current.packId,
      era: era,
      title: current.title,
      gameCount: current.gameCount,
      downloaded: !current.downloaded,
      bytesSize: current.bytesSize,
      updatedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
    await database?.upsertGmOfflinePack(updated);
    if (_disposed) return;
    _offlinePacks[era] = updated;
    if (_offlineDownloadedOnly) {
      await refreshArchive();
      return;
    }
    _safeNotify();
  }

  Future<void> _persistProgressForGame(
    MasterGameEntryDto game, {
    required int lastPly,
    bool markCompletedIfAtEnd = false,
    bool? completedOverride,
    String? studyModeOverride,
    int? predictionAttempts,
    int? predictionCorrect,
    double? accuracyPct,
  }) async {
    final GmGameProgressDto? prev = _progressByGame[game.id];
    final bool reachedEnd =
        markCompletedIfAtEnd && game.moves.isNotEmpty && lastPly >= game.moves.length;
    final bool completed =
        completedOverride ?? ((prev?.completed ?? false) || reachedEnd);
    final GmGameProgressDto next = GmGameProgressDto(
      gameId: game.id,
      studyMode: studyModeOverride ?? prev?.studyMode ?? _studyMode.wireName,
      lastPly: lastPly,
      completed: completed,
      predictionAttempts: predictionAttempts ?? prev?.predictionAttempts ?? 0,
      predictionCorrect: predictionCorrect ?? prev?.predictionCorrect ?? 0,
      accuracyPct: accuracyPct ?? prev?.accuracyPct ?? 0.0,
      updatedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
    _progressByGame[game.id] = next;
    await database?.upsertGmGameProgress(next);
  }

  void _seedDefaultOfflinePacks() {
    for (final MasterGameEraDto era in MasterGameEraDto.values) {
      _offlinePacks.putIfAbsent(era, () => _defaultPackForEra(era));
    }
  }

  GmOfflinePackDto _defaultPackForEra(MasterGameEraDto era) {
    final List<MasterGameEntryDto> source =
        _allCatalog.isNotEmpty ? _allCatalog : _games;
    final List<MasterGameEntryDto> eraGames = source
        .where((MasterGameEntryDto g) => g.era == era)
        .toList(growable: false);
    final int byteCount = eraGames.fold<int>(
      0,
      (int sum, MasterGameEntryDto g) =>
          sum + utf8.encode(g.pgn).length + utf8.encode(g.summary).length,
    );
    return GmOfflinePackDto(
      packId: 'pack_${era.wireName}',
      era: era,
      title: '${era.label} Classics Pack',
      gameCount: eraGames.length,
      downloaded: false,
      bytesSize: byteCount > 0 ? byteCount : 4096,
      updatedAtEpochMs: 0,
    );
  }

  void setOnlineSyzygyEnabled(bool enabled) {
    _onlineSyzygyEnabled = enabled;
    _safeNotify();
  }

  Future<bool> loadSelectedIntoStudioSession() async {
    stopAutoPlay(notify: false);
    final MasterGameEntryDto? game = selectedGame;
    final GameSessionController? ctrl = sessionController;
    if (game == null || ctrl == null) return false;
    try {
      await ctrl.loadPgn(game.pgn);
      return true;
    } catch (e) {
      if (!_disposed) {
        _errorMessage = e.toString();
        notifyListeners();
      }
      return false;
    }
  }

  /// Evaluates an endgame position with strict provenance:
  /// FIDE terminal proof -> optional online Syzygy JSON (if enabled & <= 7-man)
  /// -> honest `"tablebase_unavailable"` offline.
  Future<EndgameTablebaseReportDto?> probeTablebase({String? overrideFen}) async {
    final String? fen = overrideFen ?? currentFen;
    if (fen == null || fen.isEmpty) return null;
    _probingTablebase = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final EndgameTablebaseReportDto offlineReport =
          await bridge.inspectTablebasePosition(fen);
      if (_disposed) return null;

      if (!offlineReport.fideProvenTerminal &&
          offlineReport.eligible7ManSyzygy &&
          _onlineSyzygyEnabled) {
        final Uri endpoint = Uri.https(
          'tablebase.lichess.ovh',
          '/standard',
          <String, String>{'fen': offlineReport.fen},
        );
        try {
          final String raw = await _httpGet(endpoint);
          if (_disposed) return null;
          final EndgameTablebaseReportDto verified =
              await bridge.parseTablebaseResponse(
            fen: offlineReport.fen,
            rawJson: raw,
          );
          if (_disposed) return null;
          _tablebaseReport = verified;
          return verified;
        } catch (e) {
          if (_disposed) return null;
          _tablebaseReport = offlineReport;
          _errorMessage = 'Online Syzygy lookup failed: $e';
          return offlineReport;
        }
      }

      _tablebaseReport = offlineReport;
      return offlineReport;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = e.toString();
      return null;
    } finally {
      if (!_disposed) {
        _probingTablebase = false;
        _safeNotify();
      }
    }
  }

  Future<void> _applySingleTransition(String baseFen, String moveUci) async {
    final PreviewMoveIntentDto? intent = _intentFromUci(moveUci);
    if (intent == null) {
      _currentTransition = null;
      await _syncBoardToFen(currentFen);
      return;
    }
    try {
      final List<CommittedTransitionDto> transitions =
          await bridge.previewFromFen(baseFen, <PreviewMoveIntentDto>[intent]);
      if (_disposed) return;
      if (transitions.isNotEmpty) {
        final CommittedTransitionDto last = transitions.last;
        _currentTransition = last;
        _boardSnapshot = last.snapshot;
        _legalMoves = last.legalMoves;
        return;
      }
    } catch (_) {
      // Fallback cleanly to authoritative FEN validation below.
    }
    _currentTransition = null;
    await _syncBoardToFen(currentFen);
  }

  PreviewMoveIntentDto? _intentFromUci(String uci) {
    final String clean = uci.trim().toLowerCase();
    if (clean.length < 4) return null;
    final String from = clean.substring(0, 2);
    final String to = clean.substring(2, 4);
    PieceKindDto? promo;
    if (clean.length >= 5) {
      promo = switch (clean[4]) {
        'q' => PieceKindDto.queen,
        'r' => PieceKindDto.rook,
        'b' => PieceKindDto.bishop,
        'n' => PieceKindDto.knight,
        _ => null,
      };
    }
    return PreviewMoveIntentDto(from: from, to: to, promotion: promo);
  }

  Future<void> _syncBoardToFen(String? fen) async {
    if (fen == null || fen.isEmpty) return;
    try {
      final SessionCreatedDto created = await bridge.createSession(fen: fen);
      await bridge.destroySession(created.sessionId);
      if (_disposed) return;
      _boardSnapshot = created.snapshot;
      _legalMoves = created.legalMoves;
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString();
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    super.dispose();
  }
}

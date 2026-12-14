import 'package:flutter/foundation.dart';

import '../bridge/studio_bridge.dart';
import '../review/review_models.dart';
import '../state/game_session_controller.dart';
import '../storage/studio_database.dart';
import 'adaptive_models.dart';

/// Authored training position linked to an FSRS card for instant board launch.
class AdaptiveStudyCardSpec {
  const AdaptiveStudyCardSpec({
    required this.cardId,
    required this.title,
    required this.prompt,
    required this.fen,
    required this.phase,
    required this.motif,
  });

  factory AdaptiveStudyCardSpec.fromJson(Map<String, dynamic> json) {
    return AdaptiveStudyCardSpec(
      cardId: json['card_id'] as String,
      title: json['title'] as String,
      prompt: json['prompt'] as String,
      fen: json['fen'] as String,
      phase: GamePhaseBucketDto.tryParse(json['phase'] as String?) ??
          GamePhaseBucketDto.middlegame,
      motif: json['motif'] as String? ?? 'general',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'card_id': cardId,
        'title': title,
        'prompt': prompt,
        'fen': fen,
        'phase': phase.wireValue,
        'motif': motif,
      };

  final String cardId;
  final String title;
  final String prompt;
  final String fen;
  final GamePhaseBucketDto phase;
  final String motif;
}

/// Coordinates Stage 10.2 Adaptive Training Queue, FSRS review scheduling,
/// Weakness Detection (Mistake DNA), and Progress Analytics Dashboard state.
class AdaptiveTrainingController extends ChangeNotifier {
  AdaptiveTrainingController({
    required this.bridge,
    this.sessionController,
    this.database,
  });

  final StudioBridge bridge;
  final GameSessionController? sessionController;
  final StudioDatabase? database;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  final Map<String, AdaptiveStudyCardSpec> _customCatalog =
      <String, AdaptiveStudyCardSpec>{};

  static const Map<String, AdaptiveStudyCardSpec> _builtinCatalog =
      <String, AdaptiveStudyCardSpec>{
    'tactic:pin_01': AdaptiveStudyCardSpec(
      cardId: 'tactic:pin_01',
      title: 'Absolute Pin on the e-File',
      prompt: 'Exploit the pinned knight along the open central file.',
      fen: '4r1k1/ppp2ppp/2n5/3q4/3P4/2N2N2/PP3PPP/R2QR1K1 w - - 0 15',
      phase: GamePhaseBucketDto.middlegame,
      motif: 'pin',
    ),
    'tactic:fork_01': AdaptiveStudyCardSpec(
      cardId: 'tactic:fork_01',
      title: 'Knight Fork Diagonal Geometry',
      prompt: 'Evaluate central knight outposts and double attacks.',
      fen: 'r2qkb1r/ppp2ppp/2n1pn2/3p4/3P1B2/2N2N2/PPP1PPPP/R2QKB1R w KQkq - 0 6',
      phase: GamePhaseBucketDto.middlegame,
      motif: 'fork',
    ),
    'opening:sicilian_01': AdaptiveStudyCardSpec(
      cardId: 'opening:sicilian_01',
      title: 'Najdorf 6. Be3 Development',
      prompt: 'Recall English Attack setup against 5...a6.',
      fen: 'rnbqkb1r/1p2pppp/p2p1n2/8/3NP3/2N5/PPP2PPP/R1BQKB1R w KQkq - 0 6',
      phase: GamePhaseBucketDto.opening,
      motif: 'repertoire_deviation',
    ),
    'endgame:lucena_01': AdaptiveStudyCardSpec(
      cardId: 'endgame:lucena_01',
      title: 'Lucena Bridge Technique',
      prompt: 'Build the rook shield on the 4th rank before stepping the king.',
      fen: '3K4/3P4/5k2/8/8/8/1R6/3r4 w - - 0 1',
      phase: GamePhaseBucketDto.endgame,
      motif: 'endgame_technique',
    ),
  };

  bool _loading = false;
  bool _initialized = false;
  bool _disposed = false;
  String? _errorMessage;
  String? _statusMessage;
  int _currentDay = 12;

  final List<FsrsCardStateDto> _cards = <FsrsCardStateDto>[];
  final List<StudyTelemetryEventDto> _events = <StudyTelemetryEventDto>[];
  MistakeDnaProfileDto? _profile;
  List<AdaptiveQueueItemDto> _queue = const <AdaptiveQueueItemDto>[];

  bool get isLoading => _loading;
  bool get isInitialized => _initialized;
  String? get errorMessage => _errorMessage;
  String? get statusMessage => _statusMessage;
  int get currentDay => _currentDay;
  List<FsrsCardStateDto> get cards =>
      List<FsrsCardStateDto>.unmodifiable(_cards);
  List<StudyTelemetryEventDto> get telemetryEvents =>
      List<StudyTelemetryEventDto>.unmodifiable(_events);
  MistakeDnaProfileDto? get profile => _profile;
  List<AdaptiveQueueItemDto> get queue => _queue;

  AdaptiveStudyCardSpec? specForCard(String cardId) =>
      _customCatalog[cardId] ?? _builtinCatalog[cardId];

  FsrsCardStateDto? cardById(String cardId) {
    for (final FsrsCardStateDto card in _cards) {
      if (card.cardId == cardId) return card;
    }
    return null;
  }

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    await initializeSampleWorkspace();
  }

  /// Populates realistic baseline FSRS cards & learner telemetry and runs
  /// both Mistake DNA aggregation and adaptive queue prioritization in Rust.
  Future<void> initializeSampleWorkspace() async {
    _loading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final StudioDatabase? db = database;
      List<FsrsCardStateDto> persistedCards = const <FsrsCardStateDto>[];
      List<StudyTelemetryEventDto> persistedEvents =
          const <StudyTelemetryEventDto>[];
      int? savedDay;
      List<Map<String, dynamic>> persistedCustomCatalog =
          const <Map<String, dynamic>>[];
      if (db != null) {
        try {
          savedDay = await db.loadAdaptiveDay();
          persistedCards = await db.loadFsrsCards();
          persistedEvents = await db.loadTelemetryEvents();
          persistedCustomCatalog = await db.loadCustomAdaptiveCatalog();
        } catch (_) {}
        if (_disposed) return;
      }

      for (final Map<String, dynamic> entry in persistedCustomCatalog) {
        try {
          final AdaptiveStudyCardSpec spec =
              AdaptiveStudyCardSpec.fromJson(entry);
          _customCatalog[spec.cardId] = spec;
        } catch (_) {}
      }

      _currentDay = savedDay ?? 12;
      if (persistedCards.isNotEmpty) {
        _cards
          ..clear()
          ..addAll(persistedCards);
        _events
          ..clear()
          ..addAll(persistedEvents);
      } else {
        _cards
          ..clear()
          ..addAll(const <FsrsCardStateDto>[
            FsrsCardStateDto(
              cardId: 'tactic:pin_01',
              topicTag: 'pin',
              stability: 2.2,
              difficulty: 6.4,
              reps: 2,
              lapses: 1,
              elapsedDays: 2.0,
              scheduledDays: 2,
              dueDay: 11,
              lastReviewDay: 9,
              lastRating: FsrsRatingDto.again,
            ),
            FsrsCardStateDto(
              cardId: 'opening:sicilian_01',
              topicTag: 'repertoire_deviation',
              stability: 3.5,
              difficulty: 5.5,
              reps: 1,
              lapses: 0,
              elapsedDays: 3.0,
              scheduledDays: 3,
              dueDay: 12,
              lastReviewDay: 9,
              lastRating: FsrsRatingDto.good,
            ),
            FsrsCardStateDto(
              cardId: 'endgame:lucena_01',
              topicTag: 'endgame_technique',
              stability: 6.0,
              difficulty: 4.8,
              reps: 2,
              lapses: 0,
              elapsedDays: 4.0,
              scheduledDays: 6,
              dueDay: 14,
              lastReviewDay: 8,
              lastRating: FsrsRatingDto.good,
            ),
            FsrsCardStateDto(
              cardId: 'tactic:fork_01',
              topicTag: 'fork',
              stability: 12.5,
              difficulty: 3.3,
              reps: 3,
              lapses: 0,
              elapsedDays: 2.0,
              scheduledDays: 12,
              dueDay: 22,
              lastReviewDay: 10,
              lastRating: FsrsRatingDto.easy,
            ),
          ]);

        _events
          ..clear()
          ..addAll(const <StudyTelemetryEventDto>[
            StudyTelemetryEventDto(
              eventId: 'seed_pin_1',
              phase: GamePhaseBucketDto.middlegame,
              motif: 'pin',
              correct: false,
              severityWinLossPct: 21.5,
              solveTimeMs: 18500,
              hintsUsed: 1,
              recordedDay: 10,
            ),
            StudyTelemetryEventDto(
              eventId: 'seed_pin_2',
              phase: GamePhaseBucketDto.middlegame,
              motif: 'pin',
              correct: false,
              severityWinLossPct: 16.0,
              solveTimeMs: 14200,
              hintsUsed: 0,
              recordedDay: 11,
            ),
            StudyTelemetryEventDto(
              eventId: 'seed_open_1',
              phase: GamePhaseBucketDto.opening,
              motif: 'repertoire_deviation',
              correct: false,
              severityWinLossPct: 7.5,
              solveTimeMs: 11000,
              hintsUsed: 1,
              recordedDay: 11,
            ),
            StudyTelemetryEventDto(
              eventId: 'seed_end_1',
              phase: GamePhaseBucketDto.endgame,
              motif: 'endgame_technique',
              correct: true,
              severityWinLossPct: 1.5,
              solveTimeMs: 8200,
              hintsUsed: 0,
              recordedDay: 11,
            ),
            StudyTelemetryEventDto(
              eventId: 'seed_fork_1',
              phase: GamePhaseBucketDto.middlegame,
              motif: 'fork',
              correct: true,
              severityWinLossPct: 0.0,
              solveTimeMs: 3100,
              hintsUsed: 0,
              recordedDay: 12,
            ),
          ]);
        if (db != null) {
          try {
            await db.saveAdaptiveDay(_currentDay);
            for (final FsrsCardStateDto c in _cards) {
              await db.upsertFsrsCard(c);
            }
            for (final StudyTelemetryEventDto ev in _events) {
              await db.upsertTelemetryEvent(ev);
            }
          } catch (_) {}
          if (_disposed) return;
        }
      }

      await _recomputeFromRust();
      if (_disposed) return;
      _initialized = true;
      _statusMessage = persistedCards.isNotEmpty
          ? 'Reloaded ${_cards.length} FSRS cards from SQLite for Day $_currentDay.'
          : 'Adaptive training queue & Mistake DNA synced for Day $_currentDay.';
    } catch (e) {
      if (_disposed) return;
      _errorMessage = '$e';
    } finally {
      _loading = false;
      _safeNotify();
    }
  }

  /// Submits an FSRS rating on `cardId`, records study telemetry, persists to
  /// SQLite (when available), and recomputes Mistake DNA + queue through Rust.
  Future<FsrsReviewOutcomeDto?> submitCardReview(
    String cardId,
    FsrsRatingDto rating, {
    int solveTimeMs = 6200,
    int hintsUsed = 0,
  }) async {
    final int idx = _cards.indexWhere((FsrsCardStateDto c) => c.cardId == cardId);
    if (idx < 0) return null;
    _loading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final FsrsCardStateDto card = _cards[idx];
      final FsrsReviewOutcomeDto outcome = await bridge.scheduleFsrsReview(
        card: card,
        rating: rating,
        reviewDay: _currentDay,
      );
      if (_disposed) return null;
      _cards[idx] = outcome.updatedCard;

      final AdaptiveStudyCardSpec? spec = specForCard(cardId);
      final StudyTelemetryEventDto newEvent = StudyTelemetryEventDto(
        eventId: 'review_${cardId}_${_events.length + 1}',
        phase: spec?.phase ?? GamePhaseBucketDto.middlegame,
        motif: spec?.motif ?? card.topicTag,
        correct: rating != FsrsRatingDto.again,
        severityWinLossPct: rating == FsrsRatingDto.again ? 14.0 : 0.0,
        solveTimeMs: solveTimeMs,
        hintsUsed: rating == FsrsRatingDto.hard ? (hintsUsed + 1) : hintsUsed,
        recordedDay: _currentDay,
      );
      _events.add(newEvent);

      final StudioDatabase? db = database;
      if (db != null) {
        try {
          await db.upsertFsrsCard(outcome.updatedCard);
          await db.upsertTelemetryEvent(newEvent);
        } catch (_) {}
        if (_disposed) return null;
      }

      await _recomputeFromRust();
      if (_disposed) return null;
      _statusMessage = outcome.summary;
      return outcome;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = '$e';
      return null;
    } finally {
      _loading = false;
      _safeNotify();
    }
  }

  /// Advances simulated day epoch and re-ranks due cards via Rust FSRS urgency.
  Future<void> advanceDay([int days = 1]) async {
    if (days <= 0) return;
    _currentDay += days;
    _loading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final StudioDatabase? db = database;
      if (db != null) {
        try {
          await db.saveAdaptiveDay(_currentDay);
        } catch (_) {}
        if (_disposed) return;
      }
      await _recomputeFromRust();
      if (_disposed) return;
      _statusMessage = 'Simulated Day $_currentDay: updated FSRS due queue.';
    } catch (e) {
      if (_disposed) return;
      _errorMessage = '$e';
    } finally {
      _loading = false;
      _safeNotify();
    }
  }

  /// Records a completed Post-Game Review's inaccuracies/mistakes/blunders into
  /// learner telemetry and refreshes Mistake DNA + Adaptive Queue.
  Future<void> ingestPostGameReview(PostGameReviewReportDto report) async {
    _loading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final List<StudyTelemetryEventDto> added = <StudyTelemetryEventDto>[];
      final List<FsrsCardStateDto> addedCards = <FsrsCardStateDto>[];
      for (final ReviewedPlySummaryDto ply in report.plies) {
        if (!ply.engineGrounded) continue;
        final bool isError =
            ply.classification == ReviewedMoveClassificationDto.inaccuracy ||
                ply.classification == ReviewedMoveClassificationDto.mistake ||
                ply.classification == ReviewedMoveClassificationDto.blunder;
        final GamePhaseBucketDto phase = ply.ply <= 16
            ? GamePhaseBucketDto.opening
            : (ply.ply <= 52
                ? GamePhaseBucketDto.middlegame
                : GamePhaseBucketDto.endgame);
        final String motif = switch (ply.specialTag) {
          ReviewedSpecialTagDto.missedWin => 'missed_win',
          ReviewedSpecialTagDto.missedDefense => 'missed_defense',
          ReviewedSpecialTagDto.none =>
            isError ? ply.classification.wireName : 'clean_play',
        };
        final StudyTelemetryEventDto ev = StudyTelemetryEventDto(
          eventId: 'pgr_${ply.ply}_${_events.length + 1}',
          phase: phase,
          motif: motif,
          correct: !isError,
          severityWinLossPct: ply.winPctLoss ?? 0.0,
          solveTimeMs: 7500,
          hintsUsed: 0,
          recordedDay: _currentDay,
        );
        _events.add(ev);
        added.add(ev);

        if ((ply.classification == ReviewedMoveClassificationDto.mistake ||
                ply.classification == ReviewedMoveClassificationDto.blunder) &&
            ply.fenBefore.trim().isNotEmpty) {
          final String cardId = 'review:ply_${ply.ply}';
          final AdaptiveStudyCardSpec spec = AdaptiveStudyCardSpec(
            cardId: cardId,
            title:
                '${ply.classification.label}: Move ${(ply.ply + 1) ~/ 2} (${ply.moveSan})',
            prompt: ply.bestMoveSan != null
                ? 'Find stronger play instead of ${ply.moveSan} (engine preferred ${ply.bestMoveSan}).'
                : 'Find stronger play instead of ${ply.moveSan}.',
            fen: ply.fenBefore,
            phase: phase,
            motif: motif,
          );
          _customCatalog[cardId] = spec;
          final FsrsCardStateDto drillCard = FsrsCardStateDto(
            cardId: cardId,
            topicTag: motif,
            stability: 1.5,
            difficulty: 6.0,
            reps: 0,
            lapses: 0,
            elapsedDays: 0.0,
            scheduledDays: 1,
            dueDay: _currentDay,
            lastReviewDay: _currentDay,
          );
          _upsertInMemoryCard(drillCard);
          addedCards.add(drillCard);
        }
      }
      final StudioDatabase? db = database;
      if (db != null && (added.isNotEmpty || addedCards.isNotEmpty)) {
        try {
          for (final StudyTelemetryEventDto ev in added) {
            await db.upsertTelemetryEvent(ev);
          }
          for (final FsrsCardStateDto c in addedCards) {
            await db.upsertFsrsCard(c);
          }
          if (addedCards.isNotEmpty) {
            await db.saveCustomAdaptiveCatalog(
              _customCatalog.values
                  .map((AdaptiveStudyCardSpec s) => s.toJson())
                  .toList(growable: false),
            );
          }
        } catch (_) {}
        if (_disposed) return;
      }
      await _recomputeFromRust();
      if (_disposed) return;
      _initialized = true;
      _statusMessage = addedCards.isNotEmpty
          ? 'Synced post-game review events & ${addedCards.length} blunder drill(s) into FSRS.'
          : 'Synced post-game review events into Mistake DNA.';
    } catch (e) {
      if (_disposed) return;
      _errorMessage = '$e';
    } finally {
      _loading = false;
      _safeNotify();
    }
  }

  /// Registers or refreshes a `chess_core`-validated custom FSRS drill card
  /// (e.g., from Opponent Prep Studio openings) and persists to SQLite.
  Future<FsrsCardStateDto?> upsertCustomDrillCard({
    required String cardId,
    required String title,
    required String prompt,
    required String fen,
    required GamePhaseBucketDto phase,
    required String motif,
  }) async {
    if (!_initialized) {
      await initializeSampleWorkspace();
      if (_disposed) return null;
    }
    _loading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      // Strictly validate FEN via Rust chess_core (no Dart FEN parsing).
      await bridge.validatePositionFen(fen);
      if (_disposed) return null;

      final AdaptiveStudyCardSpec spec = AdaptiveStudyCardSpec(
        cardId: cardId,
        title: title,
        prompt: prompt,
        fen: fen,
        phase: phase,
        motif: motif,
      );
      _customCatalog[cardId] = spec;

      final FsrsCardStateDto card = FsrsCardStateDto(
        cardId: cardId,
        topicTag: motif,
        stability: 1.8,
        difficulty: 5.5,
        reps: 0,
        lapses: 0,
        elapsedDays: 0.0,
        scheduledDays: 1,
        dueDay: _currentDay,
        lastReviewDay: _currentDay,
      );
      _upsertInMemoryCard(card);

      final StudioDatabase? db = database;
      if (db != null) {
        try {
          await db.upsertFsrsCard(card);
          await db.saveCustomAdaptiveCatalog(
            _customCatalog.values
                .map((AdaptiveStudyCardSpec s) => s.toJson())
                .toList(growable: false),
          );
        } catch (_) {}
        if (_disposed) return null;
      }

      await _recomputeFromRust();
      if (_disposed) return null;
      _statusMessage = 'Added "$title" to FSRS Adaptive Queue.';
      return card;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = '$e';
      return null;
    } finally {
      _loading = false;
      _safeNotify();
    }
  }

  void _upsertInMemoryCard(FsrsCardStateDto card) {
    final int idx = _cards.indexWhere(
      (FsrsCardStateDto existing) => existing.cardId == card.cardId,
    );
    if (idx >= 0) {
      _cards[idx] = card;
    } else {
      _cards.add(card);
    }
  }

  Future<void> loadCardPositionToBoard(String cardId) async {
    final AdaptiveStudyCardSpec? spec = specForCard(cardId);
    final GameSessionController? ctrl = sessionController;
    if (spec == null || ctrl == null) return;
    await ctrl.initialize(fen: spec.fen);
    if (_disposed) return;
    _statusMessage = 'Loaded "${spec.title}" onto board.';
    notifyListeners();
  }

  /// Fetches the difficulty-ordered Timed Tactical puzzle ladder from Rust `study_core` (`Subphase 15.1.2`).
  Future<List<TacticalLadderPuzzleDto>> loadTimedTacticalLadder() {
    return bridge.getTimedTacticalLadder();
  }

  /// Ingests a completed Puzzle Rush or Survival run directly into FSRS cards,
  /// custom drill specs, SQLite/Web persistence, and Mistake DNA telemetry (`Subphase 15.1.2`).
  Future<TimedTacticalRunSummaryDto> ingestTimedTacticalRun({
    required TimedTacticsModeDto mode,
    required int elapsedMs,
    required List<TimedTacticalAttemptDto> attempts,
    List<TacticalLadderPuzzleDto> puzzleCatalog =
        const <TacticalLadderPuzzleDto>[],
  }) async {
    if (!_initialized) {
      await initializeSampleWorkspace();
    }
    _loading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      for (final TacticalLadderPuzzleDto p in puzzleCatalog) {
        _customCatalog[p.cardId] = AdaptiveStudyCardSpec(
          cardId: p.cardId,
          title: '${p.title} (Tier ${p.tier})',
          prompt:
              'Timed Tactical drill (${p.motif.replaceAll('_', ' ')}, goal: ${p.goal ?? 'solve'}).',
          fen: p.initialFen,
          phase: p.phase,
          motif: p.motif,
        );
      }

      final TimedTacticalRunSummaryDto result =
          await bridge.completeTimedTacticalRun(
        mode: mode,
        currentDay: _currentDay,
        elapsedMs: elapsedMs,
        attempts: attempts,
        existingCards: _cards,
        existingEvents: _events,
      );
      if (_disposed) return result;

      _cards
        ..clear()
        ..addAll(result.updatedCards);
      _events.addAll(result.recordedEvents);
      _profile = result.updatedProfile;
      _queue = result.updatedQueue;
      _statusMessage = result.summary;

      final StudioDatabase? db = database;
      if (db != null) {
        try {
          for (final FsrsCardStateDto card in result.updatedCards) {
            await db.upsertFsrsCard(card);
          }
          for (final StudyTelemetryEventDto ev in result.recordedEvents) {
            await db.upsertTelemetryEvent(ev);
          }
          if (_customCatalog.isNotEmpty) {
            await db.saveCustomAdaptiveCatalog(
              _customCatalog.values
                  .map((AdaptiveStudyCardSpec s) => s.toJson())
                  .toList(growable: false),
            );
          }
        } catch (_) {}
      }
      return result;
    } finally {
      _loading = false;
      _safeNotify();
    }
  }

  Future<void> _recomputeFromRust() async {
    final MistakeDnaProfileDto profile = await bridge.analyzeMistakeDna(
      events: _events,
    );
    if (_disposed) return;
    final List<AdaptiveQueueItemDto> ranked = await bridge.rankAdaptiveQueue(
      cards: _cards,
      profile: profile,
      currentDay: _currentDay,
      maxItems: 20,
    );
    if (_disposed) return;
    _profile = profile;
    _queue = ranked;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

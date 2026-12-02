import 'package:flutter/foundation.dart';

import '../bridge/studio_bridge.dart';
import '../review/review_models.dart';
import '../state/game_session_controller.dart';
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
  });

  final StudioBridge bridge;
  final GameSessionController? sessionController;

  static const Map<String, AdaptiveStudyCardSpec> _catalog =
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

  AdaptiveStudyCardSpec? specForCard(String cardId) => _catalog[cardId];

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
    notifyListeners();
    try {
      _currentDay = 12;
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

      await _recomputeFromRust();
      if (_disposed) return;
      _initialized = true;
      _statusMessage =
          'Adaptive training queue & Mistake DNA synced for Day $_currentDay.';
    } catch (e) {
      if (_disposed) return;
      _errorMessage = '$e';
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Submits an FSRS rating on `cardId`, records study telemetry, and recomputes
  /// Mistake DNA + ranked adaptive queue through Rust.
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
    notifyListeners();
    try {
      final FsrsCardStateDto card = _cards[idx];
      final FsrsReviewOutcomeDto outcome = await bridge.scheduleFsrsReview(
        card: card,
        rating: rating,
        reviewDay: _currentDay,
      );
      if (_disposed) return null;
      _cards[idx] = outcome.updatedCard;

      final AdaptiveStudyCardSpec? spec = _catalog[cardId];
      _events.add(
        StudyTelemetryEventDto(
          eventId: 'review_${cardId}_${_events.length + 1}',
          phase: spec?.phase ?? GamePhaseBucketDto.middlegame,
          motif: spec?.motif ?? card.topicTag,
          correct: rating != FsrsRatingDto.again,
          severityWinLossPct: rating == FsrsRatingDto.again ? 14.0 : 0.0,
          solveTimeMs: solveTimeMs,
          hintsUsed: rating == FsrsRatingDto.hard ? (hintsUsed + 1) : hintsUsed,
          recordedDay: _currentDay,
        ),
      );

      await _recomputeFromRust();
      if (_disposed) return null;
      _statusMessage = outcome.summary;
      return outcome;
    } catch (e) {
      if (_disposed) return null;
      _errorMessage = '$e';
      return null;
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Advances simulated day epoch and re-ranks due cards via Rust FSRS urgency.
  Future<void> advanceDay([int days = 1]) async {
    if (days <= 0) return;
    _currentDay += days;
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _recomputeFromRust();
      if (_disposed) return;
      _statusMessage = 'Simulated Day $_currentDay: updated FSRS due queue.';
    } catch (e) {
      if (_disposed) return;
      _errorMessage = '$e';
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Records a completed Post-Game Review's inaccuracies/mistakes/blunders into
  /// learner telemetry and refreshes Mistake DNA + Adaptive Queue.
  Future<void> ingestPostGameReview(PostGameReviewReportDto report) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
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
        _events.add(
          StudyTelemetryEventDto(
            eventId: 'pgr_${ply.ply}_${_events.length + 1}',
            phase: phase,
            motif: motif,
            correct: !isError,
            severityWinLossPct: ply.winPctLoss ?? 0.0,
            solveTimeMs: 7500,
            hintsUsed: 0,
            recordedDay: _currentDay,
          ),
        );
      }
      await _recomputeFromRust();
      if (_disposed) return;
      _initialized = true;
      _statusMessage = 'Synced post-game review events into Mistake DNA.';
    } catch (e) {
      if (_disposed) return;
      _errorMessage = '$e';
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadCardPositionToBoard(String cardId) async {
    final AdaptiveStudyCardSpec? spec = _catalog[cardId];
    final GameSessionController? ctrl = sessionController;
    if (spec == null || ctrl == null) return;
    await ctrl.initialize(fen: spec.fen);
    if (_disposed) return;
    _statusMessage = 'Loaded "${spec.title}" onto board.';
    notifyListeners();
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

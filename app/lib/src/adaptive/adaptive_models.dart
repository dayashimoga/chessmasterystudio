/// Subphase 10.1 FSRS Spaced Repetition Scheduler, Mistake DNA Profiler, and
/// Adaptive Queue models matching `crates/study_core/src/adaptive.rs`.
library;

enum FsrsRatingDto {
  again('again'),
  hard('hard'),
  good('good'),
  easy('easy');

  const FsrsRatingDto(this.wireValue);
  final String wireValue;

  static FsrsRatingDto? tryParse(String? raw) {
    return switch (raw) {
      'again' => FsrsRatingDto.again,
      'hard' => FsrsRatingDto.hard,
      'good' => FsrsRatingDto.good,
      'easy' => FsrsRatingDto.easy,
      _ => null,
    };
  }
}

enum GamePhaseBucketDto {
  opening('opening'),
  middlegame('middlegame'),
  endgame('endgame');

  const GamePhaseBucketDto(this.wireValue);
  final String wireValue;

  static GamePhaseBucketDto? tryParse(String? raw) {
    return switch (raw) {
      'opening' => GamePhaseBucketDto.opening,
      'middlegame' => GamePhaseBucketDto.middlegame,
      'endgame' => GamePhaseBucketDto.endgame,
      _ => null,
    };
  }
}

class FsrsCardStateDto {
  const FsrsCardStateDto({
    required this.cardId,
    required this.topicTag,
    required this.stability,
    required this.difficulty,
    required this.reps,
    required this.lapses,
    required this.elapsedDays,
    required this.scheduledDays,
    required this.dueDay,
    required this.lastReviewDay,
    this.lastRating,
  });

  factory FsrsCardStateDto.fresh({
    required String cardId,
    required String topicTag,
    required int dueDay,
  }) {
    return FsrsCardStateDto(
      cardId: cardId,
      topicTag: topicTag,
      stability: 0.0,
      difficulty: 5.0,
      reps: 0,
      lapses: 0,
      elapsedDays: 0.0,
      scheduledDays: 0,
      dueDay: dueDay,
      lastReviewDay: 0,
    );
  }

  factory FsrsCardStateDto.fromJson(Map<String, dynamic> json) {
    return FsrsCardStateDto(
      cardId: json['card_id'] as String,
      topicTag: json['topic_tag'] as String,
      stability: (json['stability'] as num).toDouble(),
      difficulty: (json['difficulty'] as num).toDouble(),
      reps: (json['reps'] as num).toInt(),
      lapses: (json['lapses'] as num).toInt(),
      elapsedDays: (json['elapsed_days'] as num).toDouble(),
      scheduledDays: (json['scheduled_days'] as num).toInt(),
      dueDay: (json['due_day'] as num).toInt(),
      lastReviewDay: (json['last_review_day'] as num).toInt(),
      lastRating: FsrsRatingDto.tryParse(json['last_rating'] as String?),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'card_id': cardId,
        'topic_tag': topicTag,
        'stability': stability,
        'difficulty': difficulty,
        'reps': reps,
        'lapses': lapses,
        'elapsed_days': elapsedDays,
        'scheduled_days': scheduledDays,
        'due_day': dueDay,
        'last_review_day': lastReviewDay,
        if (lastRating != null) 'last_rating': lastRating!.wireValue,
      };

  final String cardId;
  final String topicTag;
  final double stability;
  final double difficulty;
  final int reps;
  final int lapses;
  final double elapsedDays;
  final int scheduledDays;
  final int dueDay;
  final int lastReviewDay;
  final FsrsRatingDto? lastRating;
}

class FsrsReviewOutcomeDto {
  const FsrsReviewOutcomeDto({
    required this.updatedCard,
    required this.retrievabilityBefore,
    required this.intervalDays,
    required this.nextDueDay,
    required this.summary,
  });

  factory FsrsReviewOutcomeDto.fromJson(Map<String, dynamic> json) {
    return FsrsReviewOutcomeDto(
      updatedCard: FsrsCardStateDto.fromJson(
        json['updated_card'] as Map<String, dynamic>,
      ),
      retrievabilityBefore: (json['retrievability_before'] as num).toDouble(),
      intervalDays: (json['interval_days'] as num).toInt(),
      nextDueDay: (json['next_due_day'] as num).toInt(),
      summary: json['summary'] as String,
    );
  }

  final FsrsCardStateDto updatedCard;
  final double retrievabilityBefore;
  final int intervalDays;
  final int nextDueDay;
  final String summary;
}

class StudyTelemetryEventDto {
  const StudyTelemetryEventDto({
    required this.eventId,
    required this.phase,
    required this.motif,
    required this.correct,
    this.severityWinLossPct = 0.0,
    this.solveTimeMs = 0,
    this.hintsUsed = 0,
    this.recordedDay = 0,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'event_id': eventId,
        'phase': phase.wireValue,
        'motif': motif,
        'correct': correct,
        'severity_win_loss_pct': severityWinLossPct,
        'solve_time_ms': solveTimeMs,
        'hints_used': hintsUsed,
        'recorded_day': recordedDay,
      };

  factory StudyTelemetryEventDto.fromJson(Map<String, dynamic> json) {
    return StudyTelemetryEventDto(
      eventId: json['event_id'] as String,
      phase: GamePhaseBucketDto.tryParse(json['phase'] as String?) ??
          GamePhaseBucketDto.middlegame,
      motif: json['motif'] as String,
      correct: json['correct'] as bool,
      severityWinLossPct:
          (json['severity_win_loss_pct'] as num?)?.toDouble() ?? 0.0,
      solveTimeMs: (json['solve_time_ms'] as num?)?.toInt() ?? 0,
      hintsUsed: (json['hints_used'] as num?)?.toInt() ?? 0,
      recordedDay: (json['recorded_day'] as num?)?.toInt() ?? 0,
    );
  }

  final String eventId;
  final GamePhaseBucketDto phase;
  final String motif;
  final bool correct;
  final double severityWinLossPct;
  final int solveTimeMs;
  final int hintsUsed;
  final int recordedDay;
}

class MistakeDnaAxisStatsDto {
  const MistakeDnaAxisStatsDto({
    required this.axisKey,
    required this.attempts,
    required this.errors,
    required this.errorRatePct,
    required this.avgSolveTimeMs,
    required this.hintRatePct,
    required this.avgWinLossPct,
    required this.weaknessScore,
    required this.recommendedFocus,
  });

  factory MistakeDnaAxisStatsDto.fromJson(Map<String, dynamic> json) {
    return MistakeDnaAxisStatsDto(
      axisKey: json['axis_key'] as String,
      attempts: (json['attempts'] as num).toInt(),
      errors: (json['errors'] as num).toInt(),
      errorRatePct: (json['error_rate_pct'] as num).toDouble(),
      avgSolveTimeMs: (json['avg_solve_time_ms'] as num).toInt(),
      hintRatePct: (json['hint_rate_pct'] as num).toDouble(),
      avgWinLossPct: (json['avg_win_loss_pct'] as num).toDouble(),
      weaknessScore: (json['weakness_score'] as num).toDouble(),
      recommendedFocus: json['recommended_focus'] as String,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'axis_key': axisKey,
        'attempts': attempts,
        'errors': errors,
        'error_rate_pct': errorRatePct,
        'avg_solve_time_ms': avgSolveTimeMs,
        'hint_rate_pct': hintRatePct,
        'avg_win_loss_pct': avgWinLossPct,
        'weakness_score': weaknessScore,
        'recommended_focus': recommendedFocus,
      };

  final String axisKey;
  final int attempts;
  final int errors;
  final double errorRatePct;
  final int avgSolveTimeMs;
  final double hintRatePct;
  final double avgWinLossPct;
  final double weaknessScore;
  final String recommendedFocus;
}

class MistakeDnaProfileDto {
  const MistakeDnaProfileDto({
    required this.totalEvents,
    required this.overallAccuracyPct,
    required this.meanSolveTimeMs,
    required this.hintReliancePct,
    required this.byPhase,
    required this.topWeaknesses,
    required this.summary,
    this.dominantWeaknessMotif,
    this.dominantWeaknessPhase,
  });

  factory MistakeDnaProfileDto.fromJson(Map<String, dynamic> json) {
    return MistakeDnaProfileDto(
      totalEvents: (json['total_events'] as num).toInt(),
      overallAccuracyPct: (json['overall_accuracy_pct'] as num).toDouble(),
      meanSolveTimeMs: (json['mean_solve_time_ms'] as num).toInt(),
      hintReliancePct: (json['hint_reliance_pct'] as num).toDouble(),
      byPhase: (json['by_phase'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                MistakeDnaAxisStatsDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      topWeaknesses: (json['top_weaknesses'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                MistakeDnaAxisStatsDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      dominantWeaknessMotif: json['dominant_weakness_motif'] as String?,
      dominantWeaknessPhase: GamePhaseBucketDto.tryParse(
        json['dominant_weakness_phase'] as String?,
      ),
      summary: json['summary'] as String,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'total_events': totalEvents,
        'overall_accuracy_pct': overallAccuracyPct,
        'mean_solve_time_ms': meanSolveTimeMs,
        'hint_reliance_pct': hintReliancePct,
        'by_phase': byPhase.map((e) => e.toJson()).toList(growable: false),
        'top_weaknesses':
            topWeaknesses.map((e) => e.toJson()).toList(growable: false),
        'dominant_weakness_motif': dominantWeaknessMotif,
        'dominant_weakness_phase': dominantWeaknessPhase?.wireValue,
        'summary': summary,
      };

  final int totalEvents;
  final double overallAccuracyPct;
  final int meanSolveTimeMs;
  final double hintReliancePct;
  final List<MistakeDnaAxisStatsDto> byPhase;
  final List<MistakeDnaAxisStatsDto> topWeaknesses;
  final String? dominantWeaknessMotif;
  final GamePhaseBucketDto? dominantWeaknessPhase;
  final String summary;
}

class AdaptiveQueueItemDto {
  const AdaptiveQueueItemDto({
    required this.cardId,
    required this.topicTag,
    required this.dueDay,
    required this.overdueDays,
    required this.retrievability,
    required this.dnaBoost,
    required this.priorityScore,
    required this.reason,
  });

  factory AdaptiveQueueItemDto.fromJson(Map<String, dynamic> json) {
    return AdaptiveQueueItemDto(
      cardId: json['card_id'] as String,
      topicTag: json['topic_tag'] as String,
      dueDay: (json['due_day'] as num).toInt(),
      overdueDays: (json['overdue_days'] as num).toInt(),
      retrievability: (json['retrievability'] as num).toDouble(),
      dnaBoost: (json['dna_boost'] as num).toDouble(),
      priorityScore: (json['priority_score'] as num).toDouble(),
      reason: json['reason'] as String,
    );
  }

  final String cardId;
  final String topicTag;
  final int dueDay;
  final int overdueDays;
  final double retrievability;
  final double dnaBoost;
  final double priorityScore;
  final String reason;
}

/// Available Timed Tactical Modes (`Subphase 15.1.2`).
enum TimedTacticsModeDto {
  rush3m('rush_3m', '3-Min Rush', 180, 3),
  rush5m('rush_5m', '5-Min Rush', 300, 3),
  survival('survival', 'Survival (3 Strikes)', 0, 3);

  const TimedTacticsModeDto(
    this.wireName,
    this.displayTitle,
    this.durationSeconds,
    this.maxStrikes,
  );

  final String wireName;
  final String displayTitle;
  final int durationSeconds;
  final int maxStrikes;

  bool get isTimed => durationSeconds > 0;

  static TimedTacticsModeDto fromWire(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'rush_5m' => TimedTacticsModeDto.rush5m,
      'survival' => TimedTacticsModeDto.survival,
      'rush_3m' || null || '' => TimedTacticsModeDto.rush3m,
      final other => throw FormatException('Unknown TimedTacticsMode: $other'),
    };
  }
}

class TacticalLadderPuzzleDto {
  const TacticalLadderPuzzleDto({
    required this.moduleId,
    required this.itemId,
    required this.cardId,
    required this.tier,
    required this.title,
    required this.motif,
    required this.phase,
    required this.initialFen,
    this.goal,
  });

  factory TacticalLadderPuzzleDto.fromJson(Map<String, dynamic> json) {
    return TacticalLadderPuzzleDto(
      moduleId: json['module_id'] as String,
      itemId: json['item_id'] as String,
      cardId: json['card_id'] as String,
      tier: (json['tier'] as num).toInt(),
      title: json['title'] as String,
      goal: json['goal'] as String?,
      motif: json['motif'] as String,
      phase: GamePhaseBucketDto.tryParse(json['phase'] as String?) ??
          GamePhaseBucketDto.middlegame,
      initialFen: json['initial_fen'] as String,
    );
  }

  final String moduleId;
  final String itemId;
  final String cardId;
  final int tier;
  final String title;
  final String? goal;
  final String motif;
  final GamePhaseBucketDto phase;
  final String initialFen;
}

class TimedTacticalAttemptDto {
  const TimedTacticalAttemptDto({
    required this.moduleId,
    required this.itemId,
    required this.motif,
    required this.phase,
    required this.solved,
    this.wrongMoves = 0,
    this.solveTimeMs = 0,
    this.hintsUsed = 0,
  });

  final String moduleId;
  final String itemId;
  final String motif;
  final GamePhaseBucketDto phase;
  final bool solved;
  final int wrongMoves;
  final int solveTimeMs;
  final int hintsUsed;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'module_id': moduleId,
      'item_id': itemId,
      'motif': motif,
      'phase': phase.wireValue,
      'solved': solved,
      'wrong_moves': wrongMoves,
      'solve_time_ms': solveTimeMs,
      'hints_used': hintsUsed,
    };
  }
}

class TimedTacticalRunSummaryDto {
  const TimedTacticalRunSummaryDto({
    required this.mode,
    required this.solvedCount,
    required this.failedCount,
    required this.bestStreak,
    required this.accuracyPct,
    required this.elapsedMs,
    required this.puzzlesPerMinute,
    required this.recordedEvents,
    required this.updatedCards,
    required this.updatedProfile,
    required this.updatedQueue,
    required this.summary,
  });

  factory TimedTacticalRunSummaryDto.fromJson(Map<String, dynamic> json) {
    return TimedTacticalRunSummaryDto(
      mode: TimedTacticsModeDto.fromWire(json['mode'] as String?),
      solvedCount: (json['solved_count'] as num).toInt(),
      failedCount: (json['failed_count'] as num).toInt(),
      bestStreak: (json['best_streak'] as num).toInt(),
      accuracyPct: (json['accuracy_pct'] as num).toInt(),
      elapsedMs: (json['elapsed_ms'] as num).toInt(),
      puzzlesPerMinute: (json['puzzles_per_minute'] as num).toDouble(),
      recordedEvents: (json['recorded_events'] as List<dynamic>)
          .map(
            (dynamic e) => StudyTelemetryEventDto.fromJson(
              e as Map<String, dynamic>,
            ),
          )
          .toList(growable: false),
      updatedCards: (json['updated_cards'] as List<dynamic>)
          .map(
            (dynamic e) =>
                FsrsCardStateDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      updatedProfile: MistakeDnaProfileDto.fromJson(
        json['updated_profile'] as Map<String, dynamic>,
      ),
      updatedQueue: (json['updated_queue'] as List<dynamic>)
          .map(
            (dynamic e) =>
                AdaptiveQueueItemDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      summary: json['summary'] as String,
    );
  }

  final TimedTacticsModeDto mode;
  final int solvedCount;
  final int failedCount;
  final int bestStreak;
  final int accuracyPct;
  final int elapsedMs;
  final double puzzlesPerMinute;
  final List<StudyTelemetryEventDto> recordedEvents;
  final List<FsrsCardStateDto> updatedCards;
  final MistakeDnaProfileDto updatedProfile;
  final List<AdaptiveQueueItemDto> updatedQueue;
  final String summary;
}

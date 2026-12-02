/// Subphase 8.2 Post-Game Review, move classification, accuracy%, critical moment,
/// and Mistake DNA models matching `crates/study_core/src/review.rs`.
library;

enum ReviewedMoveClassificationDto {
  best('best', 'Best'),
  excellent('excellent', 'Excellent'),
  good('good', 'Good'),
  inaccuracy('inaccuracy', 'Inaccuracy'),
  mistake('mistake', 'Mistake'),
  blunder('blunder', 'Blunder'),
  unreviewed('unreviewed', 'Unreviewed');

  const ReviewedMoveClassificationDto(this.wireName, this.label);

  final String wireName;
  final String label;

  static ReviewedMoveClassificationDto fromWire(String? raw) {
    return ReviewedMoveClassificationDto.values.firstWhere(
      (v) => v.wireName == raw,
      orElse: () => ReviewedMoveClassificationDto.unreviewed,
    );
  }
}

enum ReviewedSpecialTagDto {
  none('none', ''),
  missedWin('missed_win', 'Missed Win'),
  missedDefense('missed_defense', 'Missed Defense');

  const ReviewedSpecialTagDto(this.wireName, this.label);

  final String wireName;
  final String label;

  static ReviewedSpecialTagDto fromWire(String? raw) {
    return ReviewedSpecialTagDto.values.firstWhere(
      (v) => v.wireName == raw,
      orElse: () => ReviewedSpecialTagDto.none,
    );
  }
}

class ReviewPlyEvalInputDto {
  const ReviewPlyEvalInputDto({
    required this.ply,
    required this.nodeId,
    required this.parentNodeId,
    required this.moveSan,
    required this.moveUci,
    required this.sideToMove,
    required this.fenBefore,
    required this.fenAfter,
    this.beforeScoreCp,
    this.beforeMateIn,
    this.afterScoreCp,
    this.afterMateIn,
    this.bestMoveUci,
    this.bestMoveSan,
    this.searchDepth,
    this.searchNodes,
    this.searchTimeMs,
  });

  final int ply;
  final int nodeId;
  final int parentNodeId;
  final String moveSan;
  final String moveUci;
  final String sideToMove;
  final String fenBefore;
  final String fenAfter;
  final int? beforeScoreCp;
  final int? beforeMateIn;
  final int? afterScoreCp;
  final int? afterMateIn;
  final String? bestMoveUci;
  final String? bestMoveSan;
  final int? searchDepth;
  final int? searchNodes;
  final int? searchTimeMs;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ply': ply,
        'node_id': nodeId,
        'parent_node_id': parentNodeId,
        'move_san': moveSan,
        'move_uci': moveUci,
        'side_to_move': sideToMove,
        'fen_before': fenBefore,
        'fen_after': fenAfter,
        'before_score_cp': beforeScoreCp,
        'before_mate_in': beforeMateIn,
        'after_score_cp': afterScoreCp,
        'after_mate_in': afterMateIn,
        'best_move_uci': bestMoveUci,
        'best_move_san': bestMoveSan,
        'search_depth': searchDepth,
        'search_nodes': searchNodes,
        'search_time_ms': searchTimeMs,
      };
}

class ReviewedPlySummaryDto {
  const ReviewedPlySummaryDto({
    required this.ply,
    required this.nodeId,
    required this.parentNodeId,
    required this.moveSan,
    required this.moveUci,
    required this.sideToMove,
    required this.fenBefore,
    required this.fenAfter,
    required this.classification,
    required this.specialTag,
    required this.engineGrounded,
    this.winPctBefore,
    this.winPctAfter,
    this.winPctLoss,
    this.moveAccuracyPct,
    this.bestMoveSan,
    this.bestMoveUci,
    required this.criticalMoment,
    this.criticalReason,
    this.searchDepth,
    this.searchNodes,
    this.searchTimeMs,
  });

  factory ReviewedPlySummaryDto.fromJson(Map<String, dynamic> json) {
    return ReviewedPlySummaryDto(
      ply: (json['ply'] as num).toInt(),
      nodeId: (json['node_id'] as num).toInt(),
      parentNodeId: (json['parent_node_id'] as num?)?.toInt() ?? 0,
      moveSan: json['move_san'] as String,
      moveUci: json['move_uci'] as String,
      sideToMove: json['side_to_move'] as String,
      fenBefore: json['fen_before'] as String,
      fenAfter: json['fen_after'] as String,
      classification: ReviewedMoveClassificationDto.fromWire(
        json['classification'] as String?,
      ),
      specialTag: ReviewedSpecialTagDto.fromWire(json['special_tag'] as String?),
      engineGrounded: json['engine_grounded'] as bool? ?? false,
      winPctBefore: (json['win_pct_before'] as num?)?.toDouble(),
      winPctAfter: (json['win_pct_after'] as num?)?.toDouble(),
      winPctLoss: (json['win_pct_loss'] as num?)?.toDouble(),
      moveAccuracyPct: (json['move_accuracy_pct'] as num?)?.toDouble(),
      bestMoveSan: json['best_move_san'] as String?,
      bestMoveUci: json['best_move_uci'] as String?,
      criticalMoment: json['critical_moment'] as bool? ?? false,
      criticalReason: json['critical_reason'] as String?,
      searchDepth: (json['search_depth'] as num?)?.toInt(),
      searchNodes: (json['search_nodes'] as num?)?.toInt(),
      searchTimeMs: (json['search_time_ms'] as num?)?.toInt(),
    );
  }

  final int ply;
  final int nodeId;
  final int parentNodeId;
  final String moveSan;
  final String moveUci;
  final String sideToMove;
  final String fenBefore;
  final String fenAfter;
  final ReviewedMoveClassificationDto classification;
  final ReviewedSpecialTagDto specialTag;
  final bool engineGrounded;
  final double? winPctBefore;
  final double? winPctAfter;
  final double? winPctLoss;
  final double? moveAccuracyPct;
  final String? bestMoveSan;
  final String? bestMoveUci;
  final bool criticalMoment;
  final String? criticalReason;
  final int? searchDepth;
  final int? searchNodes;
  final int? searchTimeMs;

  int get moveNumber => ((ply - 1) ~/ 2) + 1;

  String get moveNumberLabel =>
      sideToMove == 'white' ? '$moveNumber. $moveSan' : '$moveNumber... $moveSan';
}

class SideReviewStatsDto {
  const SideReviewStatsDto({
    required this.moveCount,
    this.accuracyPct,
    required this.bestCount,
    required this.excellentCount,
    required this.goodCount,
    required this.inaccuracyCount,
    required this.mistakeCount,
    required this.blunderCount,
    required this.unreviewedCount,
    required this.missedWinCount,
    required this.missedDefenseCount,
  });

  factory SideReviewStatsDto.fromJson(Map<String, dynamic> json) {
    return SideReviewStatsDto(
      moveCount: (json['move_count'] as num).toInt(),
      accuracyPct: (json['accuracy_pct'] as num?)?.toDouble(),
      bestCount: (json['best_count'] as num).toInt(),
      excellentCount: (json['excellent_count'] as num).toInt(),
      goodCount: (json['good_count'] as num).toInt(),
      inaccuracyCount: (json['inaccuracy_count'] as num).toInt(),
      mistakeCount: (json['mistake_count'] as num).toInt(),
      blunderCount: (json['blunder_count'] as num).toInt(),
      unreviewedCount: (json['unreviewed_count'] as num).toInt(),
      missedWinCount: (json['missed_win_count'] as num).toInt(),
      missedDefenseCount: (json['missed_defense_count'] as num).toInt(),
    );
  }

  final int moveCount;
  final double? accuracyPct;
  final int bestCount;
  final int excellentCount;
  final int goodCount;
  final int inaccuracyCount;
  final int mistakeCount;
  final int blunderCount;
  final int unreviewedCount;
  final int missedWinCount;
  final int missedDefenseCount;
}

class MistakeDnaPatternDto {
  const MistakeDnaPatternDto({
    required this.patternKey,
    required this.occurrences,
    required this.samplePlies,
  });

  factory MistakeDnaPatternDto.fromJson(Map<String, dynamic> json) {
    return MistakeDnaPatternDto(
      patternKey: json['pattern_key'] as String,
      occurrences: (json['occurrences'] as num).toInt(),
      samplePlies: (json['sample_plies'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(growable: false),
    );
  }

  final String patternKey;
  final int occurrences;
  final List<int> samplePlies;
}

class PostGameReviewReportDto {
  const PostGameReviewReportDto({
    required this.provenanceTag,
    this.engineName,
    required this.white,
    required this.black,
    required this.plies,
    required this.criticalMoments,
    required this.mistakeDna,
    required this.summary,
  });

  factory PostGameReviewReportDto.fromJson(Map<String, dynamic> json) {
    return PostGameReviewReportDto(
      provenanceTag: json['provenance_tag'] as String,
      engineName: json['engine_name'] as String?,
      white: SideReviewStatsDto.fromJson(json['white'] as Map<String, dynamic>),
      black: SideReviewStatsDto.fromJson(json['black'] as Map<String, dynamic>),
      plies: (json['plies'] as List<dynamic>? ?? const [])
          .map((e) => ReviewedPlySummaryDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      criticalMoments: (json['critical_moments'] as List<dynamic>? ?? const [])
          .map((e) => ReviewedPlySummaryDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      mistakeDna: (json['mistake_dna'] as List<dynamic>? ?? const [])
          .map((e) => MistakeDnaPatternDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      summary: json['summary'] as String,
    );
  }

  final String provenanceTag;
  final String? engineName;
  final SideReviewStatsDto white;
  final SideReviewStatsDto black;
  final List<ReviewedPlySummaryDto> plies;
  final List<ReviewedPlySummaryDto> criticalMoments;
  final List<MistakeDnaPatternDto> mistakeDna;
  final String summary;

  bool get isEngineGrounded => provenanceTag == 'engine_grounded';
}

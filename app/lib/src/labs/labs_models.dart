/// Subphase 8.3 Visualization, Blindfold Chess, Knight-Tour & Memory Lab
/// models matching `crates/study_core/src/labs.rs`.
library;

class CoordinateDrillPromptDto {
  const CoordinateDrillPromptDto({
    required this.square,
    required this.isLight,
  });

  factory CoordinateDrillPromptDto.fromJson(Map<String, dynamic> json) {
    return CoordinateDrillPromptDto(
      square: json['square'] as String,
      isLight: json['is_light'] as bool,
    );
  }

  final String square;
  final bool isLight;
}

class KnightPathChallengeDto {
  const KnightPathChallengeDto({
    required this.id,
    required this.title,
    required this.difficulty,
    required this.startSquare,
    required this.targetSquare,
    required this.blockedSquares,
    required this.optimalHops,
  });

  factory KnightPathChallengeDto.fromJson(Map<String, dynamic> json) {
    return KnightPathChallengeDto(
      id: json['id'] as String,
      title: json['title'] as String,
      difficulty: json['difficulty'] as String,
      startSquare: json['start_square'] as String,
      targetSquare: json['target_square'] as String,
      blockedSquares: (json['blocked_squares'] as List<dynamic>? ?? const [])
          .cast<String>(),
      optimalHops: (json['optimal_hops'] as num).toInt(),
    );
  }

  final String id;
  final String title;
  final String difficulty;
  final String startSquare;
  final String targetSquare;
  final List<String> blockedSquares;
  final int optimalHops;
}

class KnightHopCheckResultDto {
  const KnightHopCheckResultDto({
    required this.legal,
    required this.arrived,
    this.remainingOptimalHops,
    required this.reason,
  });

  factory KnightHopCheckResultDto.fromJson(Map<String, dynamic> json) {
    return KnightHopCheckResultDto(
      legal: json['legal'] as bool,
      arrived: json['arrived'] as bool,
      remainingOptimalHops: (json['remaining_optimal_hops'] as num?)?.toInt(),
      reason: json['reason'] as String,
    );
  }

  final bool legal;
  final bool arrived;
  final int? remainingOptimalHops;
  final String reason;
}

class MemoryPiecePlacementDto {
  const MemoryPiecePlacementDto({
    required this.square,
    required this.color,
    required this.kind,
  });

  factory MemoryPiecePlacementDto.fromJson(Map<String, dynamic> json) {
    return MemoryPiecePlacementDto(
      square: json['square'] as String,
      color: json['color'] as String,
      kind: json['kind'] as String,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'square': square,
        'color': color,
        'kind': kind,
      };

  final String square;
  final String color;
  final String kind;
}

class MemoryPuzzleSpecDto {
  const MemoryPuzzleSpecDto({
    required this.id,
    required this.title,
    required this.difficulty,
    required this.peekSeconds,
    required this.fen,
    required this.targetPieces,
  });

  factory MemoryPuzzleSpecDto.fromJson(Map<String, dynamic> json) {
    return MemoryPuzzleSpecDto(
      id: json['id'] as String,
      title: json['title'] as String,
      difficulty: json['difficulty'] as String,
      peekSeconds: (json['peek_seconds'] as num).toInt(),
      fen: json['fen'] as String,
      targetPieces: (json['target_pieces'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                MemoryPiecePlacementDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final String id;
  final String title;
  final String difficulty;
  final int peekSeconds;
  final String fen;
  final List<MemoryPiecePlacementDto> targetPieces;
}

class MemoryGradeReportDto {
  const MemoryGradeReportDto({
    required this.totalTargetPieces,
    required this.exactMatches,
    required this.missingSquares,
    required this.wrongPieceSquares,
    required this.extraSquares,
    required this.accuracyPct,
    required this.perfect,
    required this.summary,
  });

  factory MemoryGradeReportDto.fromJson(Map<String, dynamic> json) {
    return MemoryGradeReportDto(
      totalTargetPieces: (json['total_target_pieces'] as num).toInt(),
      exactMatches: (json['exact_matches'] as num).toInt(),
      missingSquares: (json['missing_squares'] as List<dynamic>? ?? const [])
          .cast<String>(),
      wrongPieceSquares:
          (json['wrong_piece_squares'] as List<dynamic>? ?? const [])
              .cast<String>(),
      extraSquares: (json['extra_squares'] as List<dynamic>? ?? const [])
          .cast<String>(),
      accuracyPct: (json['accuracy_pct'] as num).toDouble(),
      perfect: json['perfect'] as bool,
      summary: json['summary'] as String,
    );
  }

  final int totalTargetPieces;
  final int exactMatches;
  final List<String> missingSquares;
  final List<String> wrongPieceSquares;
  final List<String> extraSquares;
  final double accuracyPct;
  final bool perfect;
  final String summary;
}

class BlindfoldLineChallengeDto {
  const BlindfoldLineChallengeDto({
    required this.id,
    required this.title,
    required this.difficulty,
    required this.startFen,
    required this.sequenceSan,
    required this.sequenceUci,
    required this.prompt,
    required this.expectedFinalSquare,
    required this.finalFen,
  });

  factory BlindfoldLineChallengeDto.fromJson(Map<String, dynamic> json) {
    return BlindfoldLineChallengeDto(
      id: json['id'] as String,
      title: json['title'] as String,
      difficulty: json['difficulty'] as String,
      startFen: json['start_fen'] as String,
      sequenceSan: (json['sequence_san'] as List<dynamic>? ?? const [])
          .cast<String>(),
      sequenceUci: (json['sequence_uci'] as List<dynamic>? ?? const [])
          .cast<String>(),
      prompt: json['prompt'] as String,
      expectedFinalSquare: json['expected_final_square'] as String,
      finalFen: json['final_fen'] as String,
    );
  }

  final String id;
  final String title;
  final String difficulty;
  final String startFen;
  final List<String> sequenceSan;
  final List<String> sequenceUci;
  final String prompt;
  final String expectedFinalSquare;
  final String finalFen;
}

class VisualizationLabsBundleDto {
  const VisualizationLabsBundleDto({
    required this.coordinatePrompts,
    required this.knightChallenges,
    required this.memoryPuzzles,
    required this.blindfoldChallenges,
  });

  factory VisualizationLabsBundleDto.fromJson(Map<String, dynamic> json) {
    return VisualizationLabsBundleDto(
      coordinatePrompts:
          (json['coordinate_prompts'] as List<dynamic>? ?? const [])
              .map(
                (dynamic e) => CoordinateDrillPromptDto.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList(growable: false),
      knightChallenges:
          (json['knight_challenges'] as List<dynamic>? ?? const [])
              .map(
                (dynamic e) =>
                    KnightPathChallengeDto.fromJson(e as Map<String, dynamic>),
              )
              .toList(growable: false),
      memoryPuzzles: (json['memory_puzzles'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                MemoryPuzzleSpecDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      blindfoldChallenges:
          (json['blindfold_challenges'] as List<dynamic>? ?? const [])
              .map(
                (dynamic e) => BlindfoldLineChallengeDto.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList(growable: false),
    );
  }

  final List<CoordinateDrillPromptDto> coordinatePrompts;
  final List<KnightPathChallengeDto> knightChallenges;
  final List<MemoryPuzzleSpecDto> memoryPuzzles;
  final List<BlindfoldLineChallengeDto> blindfoldChallenges;
}

/// Subphase 9.3 Opponent PGN Preparation Studio, Deep Calculation Verifier,
/// and Personal Study Notebook models matching `crates/study_core/src/prep.rs`.
library;

class OpponentOpeningStatDto {
  const OpponentOpeningStatDto({
    required this.lineSan,
    required this.gamesCount,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.scorePct,
    required this.samplePgn,
  });

  factory OpponentOpeningStatDto.fromJson(Map<String, dynamic> json) {
    return OpponentOpeningStatDto(
      lineSan: json['line_san'] as String,
      gamesCount: (json['games_count'] as num).toInt(),
      wins: (json['wins'] as num).toInt(),
      draws: (json['draws'] as num).toInt(),
      losses: (json['losses'] as num).toInt(),
      scorePct: (json['score_pct'] as num).toDouble(),
      samplePgn: json['sample_pgn'] as String,
    );
  }

  final String lineSan;
  final int gamesCount;
  final int wins;
  final int draws;
  final int losses;
  final double scorePct;
  final String samplePgn;
}

class OpponentPgnDossierDto {
  const OpponentPgnDossierDto({
    required this.targetOpponent,
    required this.totalGames,
    required this.whiteGames,
    required this.blackGames,
    required this.overallScorePct,
    required this.topOpenings,
    required this.prepNotes,
  });

  factory OpponentPgnDossierDto.fromJson(Map<String, dynamic> json) {
    return OpponentPgnDossierDto(
      targetOpponent: json['target_opponent'] as String,
      totalGames: (json['total_games'] as num).toInt(),
      whiteGames: (json['white_games'] as num).toInt(),
      blackGames: (json['black_games'] as num).toInt(),
      overallScorePct: (json['overall_score_pct'] as num).toDouble(),
      topOpenings: (json['top_openings'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                OpponentOpeningStatDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      prepNotes: (json['prep_notes'] as List<dynamic>? ?? const [])
          .cast<String>(),
    );
  }

  final String targetOpponent;
  final int totalGames;
  final int whiteGames;
  final int blackGames;
  final double overallScorePct;
  final List<OpponentOpeningStatDto> topOpenings;
  final List<String> prepNotes;
}

class CalculationBranchInputDto {
  const CalculationBranchInputDto({
    required this.label,
    required this.moves,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'label': label,
        'moves': moves,
      };

  final String label;
  final List<String> moves;
}

class CalculationBranchReportDto {
  const CalculationBranchReportDto({
    required this.label,
    required this.valid,
    required this.depthPlies,
    required this.normalizedSan,
    required this.normalizedUci,
    required this.finalFen,
    required this.endsInCheck,
    required this.endsInCheckmate,
    this.errorMessage,
  });

  factory CalculationBranchReportDto.fromJson(Map<String, dynamic> json) {
    return CalculationBranchReportDto(
      label: json['label'] as String,
      valid: json['valid'] as bool,
      depthPlies: (json['depth_plies'] as num).toInt(),
      normalizedSan: (json['normalized_san'] as List<dynamic>? ?? const [])
          .cast<String>(),
      normalizedUci: (json['normalized_uci'] as List<dynamic>? ?? const [])
          .cast<String>(),
      finalFen: json['final_fen'] as String,
      endsInCheck: json['ends_in_check'] as bool,
      endsInCheckmate: json['ends_in_checkmate'] as bool,
      errorMessage: json['error_message'] as String?,
    );
  }

  final String label;
  final bool valid;
  final int depthPlies;
  final List<String> normalizedSan;
  final List<String> normalizedUci;
  final String finalFen;
  final bool endsInCheck;
  final bool endsInCheckmate;
  final String? errorMessage;
}

class DeepCalculationReportDto {
  const DeepCalculationReportDto({
    required this.rootFen,
    required this.branches,
    required this.summary,
  });

  factory DeepCalculationReportDto.fromJson(Map<String, dynamic> json) {
    return DeepCalculationReportDto(
      rootFen: json['root_fen'] as String,
      branches: (json['branches'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                CalculationBranchReportDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      summary: json['summary'] as String,
    );
  }

  final String rootFen;
  final List<CalculationBranchReportDto> branches;
  final String summary;
}

class StudyNotebookNoteDto {
  const StudyNotebookNoteDto({
    required this.id,
    required this.title,
    required this.fen,
    required this.tag,
    required this.body,
    this.linePgn,
  });

  factory StudyNotebookNoteDto.fromJson(Map<String, dynamic> json) {
    return StudyNotebookNoteDto(
      id: json['id'] as String,
      title: json['title'] as String,
      fen: json['fen'] as String,
      tag: json['tag'] as String,
      body: json['body'] as String,
      linePgn: json['line_pgn'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'fen': fen,
        'tag': tag,
        'body': body,
        if (linePgn != null) 'line_pgn': linePgn,
      };

  final String id;
  final String title;
  final String fen;
  final String tag;
  final String body;
  final String? linePgn;
}

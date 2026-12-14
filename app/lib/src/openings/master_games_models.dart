/// Subphase 9.2 / 7.1.1 Master Game Explorer, Curated Multi-Era Classics,
/// Prediction Checkpoints, SQLite Study State & Endgame Tablebase DTOs.
library;

enum MasterGameEraDto {
  romantic('romantic', 'Romantic'),
  classical('classical', 'Classical'),
  hypermodern('hypermodern', 'Hypermodern'),
  sovietSchool('soviet_school', 'Soviet School'),
  modernComputational('modern_computational', 'Modern / Engine Era');

  const MasterGameEraDto(this.wireName, this.label);

  final String wireName;
  final String label;

  static MasterGameEraDto fromWire(String? raw) {
    final String norm = (raw ?? '').trim().toLowerCase();
    for (final MasterGameEraDto era in values) {
      if (era.wireName == norm) return era;
    }
    return MasterGameEraDto.classical;
  }
}

class MasterGameMoveStepDto {
  const MasterGameMoveStepDto({
    required this.ply,
    required this.moveSan,
    required this.moveUci,
    required this.sideToMove,
    required this.fenAfter,
    this.comment,
  });

  factory MasterGameMoveStepDto.fromJson(Map<String, dynamic> json) {
    return MasterGameMoveStepDto(
      ply: (json['ply'] as num).toInt(),
      moveSan: json['move_san'] as String,
      moveUci: json['move_uci'] as String,
      sideToMove: json['side_to_move'] as String,
      fenAfter: json['fen_after'] as String,
      comment: json['comment'] as String?,
    );
  }

  final int ply;
  final String moveSan;
  final String moveUci;
  final String sideToMove;
  final String fenAfter;
  final String? comment;

  String get moveNumberLabel {
    final int moveNumber = ((ply - 1) ~/ 2) + 1;
    return sideToMove == 'white' ? '$moveNumber. $moveSan' : '$moveNumber... $moveSan';
  }
}

class MasterGamePredictionPointDto {
  const MasterGamePredictionPointDto({
    required this.ply,
    required this.fenBefore,
    required this.sideToMove,
    required this.targetSan,
    required this.targetUci,
    required this.prompt,
    this.altSans = const <String>[],
    this.altUcis = const <String>[],
    required this.hints,
    required this.rationale,
    this.annotationSource = 'instructional_illustration',
  });

  factory MasterGamePredictionPointDto.fromJson(Map<String, dynamic> json) {
    return MasterGamePredictionPointDto(
      ply: (json['ply'] as num).toInt(),
      fenBefore: json['fen_before'] as String,
      sideToMove: json['side_to_move'] as String,
      targetSan: json['target_san'] as String,
      targetUci: json['target_uci'] as String,
      prompt: json['prompt'] as String,
      altSans: (json['alt_sans'] as List<dynamic>? ?? const []).cast<String>(),
      altUcis: (json['alt_ucis'] as List<dynamic>? ?? const []).cast<String>(),
      hints: (json['hints'] as List<dynamic>? ?? const []).cast<String>(),
      rationale: json['rationale'] as String,
      annotationSource:
          json['annotation_source'] as String? ?? 'instructional_illustration',
    );
  }

  final int ply;
  final String fenBefore;
  final String sideToMove;
  final String targetSan;
  final String targetUci;
  final String prompt;
  final List<String> altSans;
  final List<String> altUcis;
  final List<String> hints;
  final String rationale;
  final String annotationSource;
}

class MasterGameVariationLineDto {
  const MasterGameVariationLineDto({
    required this.id,
    required this.title,
    required this.branchAtPly,
    required this.anchorFen,
    this.annotationSource = 'instructional_illustration',
    required this.steps,
  });

  factory MasterGameVariationLineDto.fromJson(Map<String, dynamic> json) {
    return MasterGameVariationLineDto(
      id: json['id'] as String,
      title: json['title'] as String,
      branchAtPly: (json['branch_at_ply'] as num).toInt(),
      anchorFen: json['anchor_fen'] as String,
      annotationSource:
          json['annotation_source'] as String? ?? 'instructional_illustration',
      steps: (json['steps'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                MasterGameMoveStepDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final String id;
  final String title;
  final int branchAtPly;
  final String anchorFen;
  final String annotationSource;
  final List<MasterGameMoveStepDto> steps;
}

class MasterGameEntryDto {
  const MasterGameEntryDto({
    required this.id,
    this.era = MasterGameEraDto.classical,
    required this.title,
    required this.white,
    required this.black,
    required this.event,
    required this.year,
    this.eco = '',
    this.difficultyTier = 'Intermediate',
    required this.result,
    required this.opening,
    required this.themes,
    this.concepts = const <String>[],
    this.sourceAttribution = '',
    this.copyrightNotice = '',
    required this.summary,
    required this.startFen,
    required this.pgn,
    required this.moves,
    this.predictionPoints = const <MasterGamePredictionPointDto>[],
    this.sideLines = const <MasterGameVariationLineDto>[],
  });

  factory MasterGameEntryDto.fromJson(Map<String, dynamic> json) {
    return MasterGameEntryDto(
      id: json['id'] as String,
      era: MasterGameEraDto.fromWire(json['era'] as String?),
      title: json['title'] as String,
      white: json['white'] as String,
      black: json['black'] as String,
      event: json['event'] as String,
      year: (json['year'] as num).toInt(),
      eco: json['eco'] as String? ?? '',
      difficultyTier: json['difficulty_tier'] as String? ?? 'Intermediate',
      result: json['result'] as String,
      opening: json['opening'] as String,
      themes: (json['themes'] as List<dynamic>? ?? const []).cast<String>(),
      concepts: (json['concepts'] as List<dynamic>? ?? const []).cast<String>(),
      sourceAttribution: json['source_attribution'] as String? ?? '',
      copyrightNotice: json['copyright_notice'] as String? ?? '',
      summary: json['summary'] as String,
      startFen: json['start_fen'] as String,
      pgn: json['pgn'] as String,
      moves: (json['moves'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                MasterGameMoveStepDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      predictionPoints: (json['prediction_points'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                MasterGamePredictionPointDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      sideLines: (json['side_lines'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                MasterGameVariationLineDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final String id;
  final MasterGameEraDto era;
  final String title;
  final String white;
  final String black;
  final String event;
  final int year;
  final String eco;
  final String difficultyTier;
  final String result;
  final String opening;
  final List<String> themes;
  final List<String> concepts;
  final String sourceAttribution;
  final String copyrightNotice;
  final String summary;
  final String startFen;
  final String pgn;
  final List<MasterGameMoveStepDto> moves;
  final List<MasterGamePredictionPointDto> predictionPoints;
  final List<MasterGameVariationLineDto> sideLines;
}

class GmGameProgressDto {
  const GmGameProgressDto({
    required this.gameId,
    required this.studyMode,
    required this.lastPly,
    required this.completed,
    required this.predictionAttempts,
    required this.predictionCorrect,
    required this.accuracyPct,
    required this.updatedAtEpochMs,
  });

  factory GmGameProgressDto.fromJson(Map<String, dynamic> json) {
    return GmGameProgressDto(
      gameId: json['game_id'] as String,
      studyMode: json['study_mode'] as String,
      lastPly: (json['last_ply'] as num).toInt(),
      completed: json['completed'] as bool,
      predictionAttempts: (json['prediction_attempts'] as num).toInt(),
      predictionCorrect: (json['prediction_correct'] as num).toInt(),
      accuracyPct: (json['accuracy_pct'] as num).toDouble(),
      updatedAtEpochMs: (json['updated_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'game_id': gameId,
        'study_mode': studyMode,
        'last_ply': lastPly,
        'completed': completed,
        'prediction_attempts': predictionAttempts,
        'prediction_correct': predictionCorrect,
        'accuracy_pct': accuracyPct,
        'updated_at_epoch_ms': updatedAtEpochMs,
      };

  final String gameId;
  final String studyMode;
  final int lastPly;
  final bool completed;
  final int predictionAttempts;
  final int predictionCorrect;
  final double accuracyPct;
  final int updatedAtEpochMs;
}

class GmGameBookmarkDto {
  const GmGameBookmarkDto({
    required this.bookmarkId,
    required this.gameId,
    required this.ply,
    required this.fen,
    required this.label,
    required this.createdAtEpochMs,
  });

  factory GmGameBookmarkDto.fromJson(Map<String, dynamic> json) {
    return GmGameBookmarkDto(
      bookmarkId: json['bookmark_id'] as String,
      gameId: json['game_id'] as String,
      ply: (json['ply'] as num).toInt(),
      fen: json['fen'] as String,
      label: json['label'] as String,
      createdAtEpochMs: (json['created_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'bookmark_id': bookmarkId,
        'game_id': gameId,
        'ply': ply,
        'fen': fen,
        'label': label,
        'created_at_epoch_ms': createdAtEpochMs,
      };

  final String bookmarkId;
  final String gameId;
  final int ply;
  final String fen;
  final String label;
  final int createdAtEpochMs;
}

class GmGameNoteDto {
  const GmGameNoteDto({
    required this.noteId,
    required this.gameId,
    required this.ply,
    required this.fen,
    required this.body,
    required this.updatedAtEpochMs,
  });

  factory GmGameNoteDto.fromJson(Map<String, dynamic> json) {
    return GmGameNoteDto(
      noteId: json['note_id'] as String,
      gameId: json['game_id'] as String,
      ply: (json['ply'] as num).toInt(),
      fen: json['fen'] as String,
      body: json['body'] as String,
      updatedAtEpochMs: (json['updated_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'note_id': noteId,
        'game_id': gameId,
        'ply': ply,
        'fen': fen,
        'body': body,
        'updated_at_epoch_ms': updatedAtEpochMs,
      };

  final String noteId;
  final String gameId;
  final int ply;
  final String fen;
  final String body;
  final int updatedAtEpochMs;
}

class GmOfflinePackDto {
  const GmOfflinePackDto({
    required this.packId,
    required this.era,
    required this.title,
    required this.gameCount,
    required this.downloaded,
    required this.bytesSize,
    required this.updatedAtEpochMs,
  });

  factory GmOfflinePackDto.fromJson(Map<String, dynamic> json) {
    return GmOfflinePackDto(
      packId: json['pack_id'] as String,
      era: MasterGameEraDto.fromWire(json['era'] as String?),
      title: json['title'] as String,
      gameCount: (json['game_count'] as num).toInt(),
      downloaded: json['downloaded'] as bool,
      bytesSize: (json['bytes_size'] as num).toInt(),
      updatedAtEpochMs: (json['updated_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'pack_id': packId,
        'era': era.wireName,
        'title': title,
        'game_count': gameCount,
        'downloaded': downloaded,
        'bytes_size': bytesSize,
        'updated_at_epoch_ms': updatedAtEpochMs,
      };

  final String packId;
  final MasterGameEraDto era;
  final String title;
  final int gameCount;
  final bool downloaded;
  final int bytesSize;
  final int updatedAtEpochMs;
}

class TablebaseMoveCandidateDto {
  const TablebaseMoveCandidateDto({
    required this.san,
    required this.uci,
    required this.category,
    this.dtz,
    this.dtm,
  });

  factory TablebaseMoveCandidateDto.fromJson(Map<String, dynamic> json) {
    return TablebaseMoveCandidateDto(
      san: json['san'] as String,
      uci: json['uci'] as String,
      category: json['category'] as String,
      dtz: (json['dtz'] as num?)?.toInt(),
      dtm: (json['dtm'] as num?)?.toInt(),
    );
  }

  final String san;
  final String uci;
  final String category;
  final int? dtz;
  final int? dtm;
}

class EndgameTablebaseReportDto {
  const EndgameTablebaseReportDto({
    required this.fen,
    required this.provenanceTag,
    required this.totalPieces,
    required this.eligible7ManSyzygy,
    required this.fideProvenTerminal,
    this.category,
    this.dtz,
    this.dtm,
    required this.summary,
    required this.topMoves,
  });

  factory EndgameTablebaseReportDto.fromJson(Map<String, dynamic> json) {
    return EndgameTablebaseReportDto(
      fen: json['fen'] as String,
      provenanceTag: json['provenance_tag'] as String,
      totalPieces: (json['total_pieces'] as num).toInt(),
      eligible7ManSyzygy: json['eligible_7man_syzygy'] as bool,
      fideProvenTerminal: json['fide_proven_terminal'] as bool,
      category: json['category'] as String?,
      dtz: (json['dtz'] as num?)?.toInt(),
      dtm: (json['dtm'] as num?)?.toInt(),
      summary: json['summary'] as String,
      topMoves: (json['top_moves'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                TablebaseMoveCandidateDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final String fen;
  final String provenanceTag;
  final int totalPieces;
  final bool eligible7ManSyzygy;
  final bool fideProvenTerminal;
  final String? category;
  final int? dtz;
  final int? dtm;
  final String summary;
  final List<TablebaseMoveCandidateDto> topMoves;
}

enum GmStudyMode {
  replay('replay', 'Replay'),
  guessMove('guess_move', 'Guess Move'),
  freeAnalysis('free_analysis', 'What-If');

  const GmStudyMode(this.wireName, this.label);

  final String wireName;
  final String label;

  static GmStudyMode fromWire(String? raw) {
    for (final GmStudyMode m in values) {
      if (m.wireName == raw) return m;
    }
    return GmStudyMode.replay;
  }
}

enum GmPredictionStatus { prompting, correct, wrong }

class GmPredictionFeedbackDto {
  const GmPredictionFeedbackDto({
    required this.ply,
    required this.prompt,
    required this.status,
    required this.targetSan,
    required this.rationale,
    required this.hintsRevealed,
    required this.hints,
    this.submittedUci,
    this.matchedAlternative = false,
    this.annotationSource = 'instructional_illustration',
  });

  final int ply;
  final String prompt;
  final GmPredictionStatus status;
  final String targetSan;
  final String rationale;
  final int hintsRevealed;
  final List<String> hints;
  final String? submittedUci;
  final bool matchedAlternative;
  final String annotationSource;
}

class GmEngineCompareDto {
  const GmEngineCompareDto({
    required this.isAvailable,
    required this.fen,
    required this.evalDisplay,
    required this.summary,
    required this.provenanceTag,
    this.gmMoveSan,
    this.engineBestSan,
    this.engineBestUci,
    this.depth,
    this.nodes,
    this.pvSan = const <String>[],
  });

  final bool isAvailable;
  final String fen;
  final String? gmMoveSan;
  final String? engineBestSan;
  final String? engineBestUci;
  final String evalDisplay;
  final int? depth;
  final int? nodes;
  final List<String> pvSan;
  final String summary;
  final String provenanceTag;
}

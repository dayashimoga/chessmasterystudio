/// Subphase 9.2 Master Game Explorer, Annotated Classics & Endgame Tablebase
/// models matching `crates/study_core/src/master_games.rs`.
library;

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

class MasterGameEntryDto {
  const MasterGameEntryDto({
    required this.id,
    required this.title,
    required this.white,
    required this.black,
    required this.event,
    required this.year,
    required this.result,
    required this.opening,
    required this.themes,
    required this.summary,
    required this.startFen,
    required this.pgn,
    required this.moves,
  });

  factory MasterGameEntryDto.fromJson(Map<String, dynamic> json) {
    return MasterGameEntryDto(
      id: json['id'] as String,
      title: json['title'] as String,
      white: json['white'] as String,
      black: json['black'] as String,
      event: json['event'] as String,
      year: (json['year'] as num).toInt(),
      result: json['result'] as String,
      opening: json['opening'] as String,
      themes: (json['themes'] as List<dynamic>? ?? const []).cast<String>(),
      summary: json['summary'] as String,
      startFen: json['start_fen'] as String,
      pgn: json['pgn'] as String,
      moves: (json['moves'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                MasterGameMoveStepDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  final String id;
  final String title;
  final String white;
  final String black;
  final String event;
  final int year;
  final String result;
  final String opening;
  final List<String> themes;
  final String summary;
  final String startFen;
  final String pgn;
  final List<MasterGameMoveStepDto> moves;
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

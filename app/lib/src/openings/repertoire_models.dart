/// Subphase 9.1 Opening Repertoire Manager, Multi-Branch Opening Tree,
/// Zobrist Transpositions & Deviation Trainer models matching
/// `crates/study_core/src/repertoire.rs`.
library;

enum RepertoireSideDto {
  white('white', 'White'),
  black('black', 'Black');

  const RepertoireSideDto(this.wireName, this.label);

  final String wireName;
  final String label;

  static RepertoireSideDto fromWire(String? raw) {
    return raw == 'black' ? RepertoireSideDto.black : RepertoireSideDto.white;
  }
}

class RepertoireMoveNodeDto {
  const RepertoireMoveNodeDto({
    required this.nodeId,
    this.parentId,
    required this.childrenIds,
    required this.ply,
    this.moveSan,
    this.moveUci,
    required this.sideToMove,
    required this.fen,
    required this.zobristHash,
    required this.transpositionNodeIds,
    this.comment,
    required this.priority,
  });

  factory RepertoireMoveNodeDto.fromJson(Map<String, dynamic> json) {
    return RepertoireMoveNodeDto(
      nodeId: (json['node_id'] as num).toInt(),
      parentId: (json['parent_id'] as num?)?.toInt(),
      childrenIds: (json['children_ids'] as List<dynamic>? ?? const [])
          .map((dynamic e) => (e as num).toInt())
          .toList(growable: false),
      ply: (json['ply'] as num).toInt(),
      moveSan: json['move_san'] as String?,
      moveUci: json['move_uci'] as String?,
      sideToMove: json['side_to_move'] as String,
      fen: json['fen'] as String,
      zobristHash: json['zobrist_hash'] as String,
      transpositionNodeIds:
          (json['transposition_node_ids'] as List<dynamic>? ?? const [])
              .map((dynamic e) => (e as num).toInt())
              .toList(growable: false),
      comment: json['comment'] as String?,
      priority: (json['priority'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'node_id': nodeId,
        'parent_id': parentId,
        'children_ids': childrenIds,
        'ply': ply,
        'move_san': moveSan,
        'move_uci': moveUci,
        'side_to_move': sideToMove,
        'fen': fen,
        'zobrist_hash': zobristHash,
        'transposition_node_ids': transpositionNodeIds,
        'comment': comment,
        'priority': priority,
      };

  final int nodeId;
  final int? parentId;
  final List<int> childrenIds;
  final int ply;
  final String? moveSan;
  final String? moveUci;
  final String sideToMove;
  final String fen;
  final String zobristHash;
  final List<int> transpositionNodeIds;
  final String? comment;
  final int priority;

  String get displayMoveLabel {
    if (ply == 0 || moveSan == null) return 'Start';
    final int moveNumber = ((ply - 1) ~/ 2) + 1;
    return ply.isOdd ? '$moveNumber. $moveSan' : '$moveNumber... $moveSan';
  }
}

class OpeningRepertoireDto {
  const OpeningRepertoireDto({
    required this.id,
    required this.name,
    required this.side,
    required this.rootId,
    required this.nodes,
    required this.lineCount,
    required this.transpositionCount,
  });

  factory OpeningRepertoireDto.fromJson(Map<String, dynamic> json) {
    return OpeningRepertoireDto(
      id: json['id'] as String,
      name: json['name'] as String,
      side: RepertoireSideDto.fromWire(json['side'] as String?),
      rootId: (json['root_id'] as num).toInt(),
      nodes: (json['nodes'] as List<dynamic>? ?? const [])
          .map(
            (dynamic e) =>
                RepertoireMoveNodeDto.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      lineCount: (json['line_count'] as num).toInt(),
      transpositionCount: (json['transposition_count'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'side': side.wireName,
        'root_id': rootId,
        'nodes': nodes.map((RepertoireMoveNodeDto n) => n.toJson()).toList(),
        'line_count': lineCount,
        'transposition_count': transpositionCount,
      };

  final String id;
  final String name;
  final RepertoireSideDto side;
  final int rootId;
  final List<RepertoireMoveNodeDto> nodes;
  final int lineCount;
  final int transpositionCount;
}

class RepertoireDrillStepResultDto {
  const RepertoireDrillStepResultDto({
    required this.inBook,
    required this.expectedMove,
    required this.deviationDetected,
    this.matchedNodeId,
    required this.expectedMovesSan,
    required this.expectedMovesUci,
    this.autoReplyUci,
    this.autoReplySan,
    this.nextNodeId,
    required this.nextFen,
    required this.transpositionDetected,
    required this.feedback,
  });

  factory RepertoireDrillStepResultDto.fromJson(Map<String, dynamic> json) {
    return RepertoireDrillStepResultDto(
      inBook: json['in_book'] as bool,
      expectedMove: json['expected_move'] as bool,
      deviationDetected: json['deviation_detected'] as bool,
      matchedNodeId: (json['matched_node_id'] as num?)?.toInt(),
      expectedMovesSan:
          (json['expected_moves_san'] as List<dynamic>? ?? const [])
              .cast<String>(),
      expectedMovesUci:
          (json['expected_moves_uci'] as List<dynamic>? ?? const [])
              .cast<String>(),
      autoReplyUci: json['auto_reply_uci'] as String?,
      autoReplySan: json['auto_reply_san'] as String?,
      nextNodeId: (json['next_node_id'] as num?)?.toInt(),
      nextFen: json['next_fen'] as String,
      transpositionDetected: json['transposition_detected'] as bool,
      feedback: json['feedback'] as String,
    );
  }

  final bool inBook;
  final bool expectedMove;
  final bool deviationDetected;
  final int? matchedNodeId;
  final List<String> expectedMovesSan;
  final List<String> expectedMovesUci;
  final String? autoReplyUci;
  final String? autoReplySan;
  final int? nextNodeId;
  final String nextFen;
  final bool transpositionDetected;
  final String feedback;
}

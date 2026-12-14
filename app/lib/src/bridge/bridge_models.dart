/// Immutable Data Transfer Objects mirroring `crates/studio_ffi/src/dto.rs`.
///
/// Contains ZERO chess rules or move legality calculations (`ENGINEERING_CONTRACT.md`).
library;

/// Error thrown across the Rust ↔ Dart bridge (`StudioError` parity).
class BridgeException implements Exception {
  const BridgeException({required this.code, required this.message});

  factory BridgeException.fromJson(Map<String, dynamic> json) {
    return BridgeException(
      code: json['code'] as String? ?? 'UnknownError',
      message: json['message'] as String? ?? 'Unknown bridge error',
    );
  }

  final String code;
  final String message;

  @override
  String toString() => 'BridgeException($code): $message';
}

/// Piece color reported by `chess_core`.
enum ChessColorDto {
  white,
  black;

  static ChessColorDto fromWire(String value) {
    return switch (value) {
      'white' => ChessColorDto.white,
      'black' => ChessColorDto.black,
      _ => throw FormatException('Unknown ChessColorDto: $value'),
    };
  }
}

/// Chess piece kind reported by `chess_core`.
enum PieceKindDto {
  pawn,
  knight,
  bishop,
  rook,
  queen,
  king;

  static PieceKindDto fromWire(String value) {
    return switch (value.toLowerCase()) {
      'pawn' || 'p' => PieceKindDto.pawn,
      'knight' || 'n' => PieceKindDto.knight,
      'bishop' || 'b' => PieceKindDto.bishop,
      'rook' || 'r' => PieceKindDto.rook,
      'queen' || 'q' => PieceKindDto.queen,
      'king' || 'k' => PieceKindDto.king,
      _ => throw FormatException('Unknown PieceKindDto: $value'),
    };
  }
}

/// Overall authoritative game status.
enum GameStatusDto {
  ongoing,
  checkmate,
  stalemate,
  draw;

  static GameStatusDto fromWire(String value) {
    return switch (value) {
      'ongoing' => GameStatusDto.ongoing,
      'checkmate' => GameStatusDto.checkmate,
      'stalemate' => GameStatusDto.stalemate,
      'draw' => GameStatusDto.draw,
      _ => throw FormatException('Unknown GameStatusDto: $value'),
    };
  }
}

/// Placed piece with persistent `pieceId` for exact delta animation tracking.
class PlacedPieceDto {
  const PlacedPieceDto({
    required this.pieceId,
    required this.square,
    required this.squareIndex,
    required this.color,
    required this.kind,
  });

  factory PlacedPieceDto.fromJson(Map<String, dynamic> json) {
    return PlacedPieceDto(
      pieceId: json['piece_id'] as int,
      square: json['square'] as String,
      squareIndex: json['square_index'] as int,
      color: ChessColorDto.fromWire(json['color'] as String),
      kind: PieceKindDto.fromWire(json['kind'] as String),
    );
  }

  final int pieceId;
  final String square;
  final int squareIndex;
  final ChessColorDto color;
  final PieceKindDto kind;
}

/// Authoritative board snapshot produced by Rust `chess_core`.
class BoardSnapshotDto {
  const BoardSnapshotDto({
    required this.epoch,
    required this.pieces,
    required this.sideToMove,
    required this.castlingRights,
    required this.enPassantTarget,
    required this.halfmoveClock,
    required this.fullmoveNumber,
    required this.zobristHash,
    required this.fen,
    required this.inCheck,
    required this.checkingSquares,
    required this.gameStatus,
    required this.winner,
    required this.drawReason,
    required this.claimableDraw,
  });

  factory BoardSnapshotDto.fromJson(Map<String, dynamic> json) {
    return BoardSnapshotDto(
      epoch: json['epoch'] as int,
      pieces: (json['pieces'] as List<dynamic>)
          .map((e) => PlacedPieceDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      sideToMove: ChessColorDto.fromWire(json['side_to_move'] as String),
      castlingRights: json['castling_rights'] as String,
      enPassantTarget: json['en_passant_target'] as String?,
      halfmoveClock: json['halfmove_clock'] as int,
      fullmoveNumber: json['fullmove_number'] as int,
      zobristHash: json['zobrist_hash'] as String,
      fen: json['fen'] as String,
      inCheck: json['in_check'] as bool,
      checkingSquares: (json['checking_squares'] as List<dynamic>)
          .map((e) => e as String)
          .toList(growable: false),
      gameStatus: GameStatusDto.fromWire(json['game_status'] as String),
      winner: json['winner'] != null
          ? ChessColorDto.fromWire(json['winner'] as String)
          : null,
      drawReason: json['draw_reason'] as String?,
      claimableDraw: json['claimable_draw'] as String?,
    );
  }

  final int epoch;
  final List<PlacedPieceDto> pieces;
  final ChessColorDto sideToMove;
  final String castlingRights;
  final String? enPassantTarget;
  final int halfmoveClock;
  final int fullmoveNumber;
  final String zobristHash;
  final String fen;
  final bool inCheck;
  final List<String> checkingSquares;
  final GameStatusDto gameStatus;
  final ChessColorDto? winner;
  final String? drawReason;
  final String? claimableDraw;
}

/// Legal move metadata supplied by Rust for UI affordances only.
class LegalMoveDto {
  const LegalMoveDto({
    required this.from,
    required this.to,
    required this.uci,
    this.san,
    required this.piece,
    required this.promotion,
    required this.isCapture,
    required this.isCastle,
  });

  factory LegalMoveDto.fromJson(Map<String, dynamic> json) {
    return LegalMoveDto(
      from: json['from'] as String,
      to: json['to'] as String,
      uci: json['uci'] as String,
      san: json['san'] as String?,
      piece: PieceKindDto.fromWire(json['piece'] as String),
      promotion: json['promotion'] != null
          ? PieceKindDto.fromWire(json['promotion'] as String)
          : null,
      isCapture: json['is_capture'] as bool,
      isCastle: json['is_castle'] as bool,
    );
  }

  final String from;
  final String to;
  final String uci;
  final String? san;
  final PieceKindDto piece;
  final PieceKindDto? promotion;
  final bool isCapture;
  final bool isCastle;

  /// Canonical FIDE SAN when supplied by Rust, falling back cleanly if omitted.
  String get displaySan =>
      (san != null && san!.trim().isNotEmpty) ? san! : '$from -> $to';
}

/// Move intent submitted by the UI to Rust `apply_move`.
class MoveIntentDto {
  const MoveIntentDto({
    required this.expectedEpoch,
    required this.from,
    required this.to,
    this.promotion,
  });

  final int expectedEpoch;
  final String from;
  final String to;
  final PieceKindDto? promotion;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'expected_epoch': expectedEpoch,
        'from': from,
        'to': to,
        'promotion': promotion?.name,
      };
}

/// Hypothetical move intent for isolated preview exploration.
class PreviewMoveIntentDto {
  const PreviewMoveIntentDto({
    required this.from,
    required this.to,
    this.promotion,
  });

  final String from;
  final String to;
  final PieceKindDto? promotion;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'from': from,
        'to': to,
        'promotion': promotion?.name,
      };
}

/// Exact piece animation delta emitted by `chess_core`.
sealed class PieceDeltaDto {
  const PieceDeltaDto();

  factory PieceDeltaDto.fromJson(Map<String, dynamic> json) {
    return switch (json['type']) {
      'Moved' => MovedDeltaDto(
          pieceId: json['piece_id'] as int,
          from: json['from'] as String,
          to: json['to'] as String,
        ),
      'Captured' => CapturedDeltaDto(
          pieceId: json['piece_id'] as int,
          square: json['square'] as String,
          kind: PieceKindDto.fromWire(json['kind'] as String),
          color: ChessColorDto.fromWire(json['color'] as String),
        ),
      'EnPassantCaptured' => EnPassantCapturedDeltaDto(
          pieceId: json['piece_id'] as int,
          pawnSquare: json['pawn_square'] as String,
          color: ChessColorDto.fromWire(json['color'] as String),
        ),
      'CastlingRookMoved' => CastlingRookMovedDeltaDto(
          pieceId: json['piece_id'] as int,
          from: json['from'] as String,
          to: json['to'] as String,
        ),
      'Promoted' => PromotedDeltaDto(
          pieceId: json['piece_id'] as int,
          square: json['square'] as String,
          fromKind: PieceKindDto.fromWire(json['from_kind'] as String),
          toKind: PieceKindDto.fromWire(json['to_kind'] as String),
        ),
      'Restored' => RestoredDeltaDto(
          pieceId: json['piece_id'] as int,
          square: json['square'] as String,
          kind: PieceKindDto.fromWire(json['kind'] as String),
          color: ChessColorDto.fromWire(json['color'] as String),
        ),
      final other => throw FormatException('Unknown PieceDeltaDto type: $other'),
    };
  }
}

final class MovedDeltaDto extends PieceDeltaDto {
  const MovedDeltaDto({
    required this.pieceId,
    required this.from,
    required this.to,
  });

  final int pieceId;
  final String from;
  final String to;
}

final class CapturedDeltaDto extends PieceDeltaDto {
  const CapturedDeltaDto({
    required this.pieceId,
    required this.square,
    required this.kind,
    required this.color,
  });

  final int pieceId;
  final String square;
  final PieceKindDto kind;
  final ChessColorDto color;
}

final class EnPassantCapturedDeltaDto extends PieceDeltaDto {
  const EnPassantCapturedDeltaDto({
    required this.pieceId,
    required this.pawnSquare,
    required this.color,
  });

  final int pieceId;
  final String pawnSquare;
  final ChessColorDto color;
}

final class CastlingRookMovedDeltaDto extends PieceDeltaDto {
  const CastlingRookMovedDeltaDto({
    required this.pieceId,
    required this.from,
    required this.to,
  });

  final int pieceId;
  final String from;
  final String to;
}

final class PromotedDeltaDto extends PieceDeltaDto {
  const PromotedDeltaDto({
    required this.pieceId,
    required this.square,
    required this.fromKind,
    required this.toKind,
  });

  final int pieceId;
  final String square;
  final PieceKindDto fromKind;
  final PieceKindDto toKind;
}

final class RestoredDeltaDto extends PieceDeltaDto {
  const RestoredDeltaDto({
    required this.pieceId,
    required this.square,
    required this.kind,
    required this.color,
  });

  final int pieceId;
  final String square;
  final PieceKindDto kind;
  final ChessColorDto color;
}

/// Complete transaction result committed by Rust `chess_core`.
class CommittedTransitionDto {
  const CommittedTransitionDto({
    required this.epoch,
    required this.uci,
    required this.san,
    required this.deltas,
    required this.snapshot,
    required this.legalMoves,
  });

  factory CommittedTransitionDto.fromJson(Map<String, dynamic> json) {
    return CommittedTransitionDto(
      epoch: json['epoch'] as int,
      uci: json['uci'] as String,
      san: json['san'] as String,
      deltas: (json['deltas'] as List<dynamic>)
          .map((e) => PieceDeltaDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      snapshot:
          BoardSnapshotDto.fromJson(json['snapshot'] as Map<String, dynamic>),
      legalMoves: (json['legal_moves'] as List<dynamic>)
          .map((e) => LegalMoveDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final int epoch;
  final String uci;
  final String san;
  final List<PieceDeltaDto> deltas;
  final BoardSnapshotDto snapshot;
  final List<LegalMoveDto> legalMoves;
}

/// Session initialization handle returned by `createSession`.
class SessionCreatedDto {
  const SessionCreatedDto({
    required this.sessionId,
    required this.snapshot,
    required this.legalMoves,
  });

  factory SessionCreatedDto.fromJson(Map<String, dynamic> json) {
    return SessionCreatedDto(
      sessionId: json['session_id'] as int,
      snapshot:
          BoardSnapshotDto.fromJson(json['snapshot'] as Map<String, dynamic>),
      legalMoves: (json['legal_moves'] as List<dynamic>)
          .map((e) => LegalMoveDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final int sessionId;
  final BoardSnapshotDto snapshot;
  final List<LegalMoveDto> legalMoves;
}

/// PGN session initialization handle returned by `parsePgn`.
class PgnSessionCreatedDto {
  const PgnSessionCreatedDto({
    required this.sessionId,
    required this.result,
    required this.headers,
    required this.mainlineSan,
    required this.snapshot,
    required this.legalMoves,
  });

  factory PgnSessionCreatedDto.fromJson(Map<String, dynamic> json) {
    return PgnSessionCreatedDto(
      sessionId: json['session_id'] as int,
      result: json['result'] as String,
      headers: (json['headers'] as List<dynamic>)
          .map((e) {
            final pair = e as List<dynamic>;
            return (pair[0] as String, pair[1] as String);
          })
          .toList(growable: false),
      mainlineSan: (json['mainline_san'] as List<dynamic>)
          .map((e) => e as String)
          .toList(growable: false),
      snapshot:
          BoardSnapshotDto.fromJson(json['snapshot'] as Map<String, dynamic>),
      legalMoves: (json['legal_moves'] as List<dynamic>)
          .map((e) => LegalMoveDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final int sessionId;
  final String result;
  final List<(String, String)> headers;
  final List<String> mainlineSan;
  final BoardSnapshotDto snapshot;
  final List<LegalMoveDto> legalMoves;
}

/// Single active node in Rust's branching variation tree.
class VariationNodeDto {
  const VariationNodeDto({
    required this.id,
    required this.parentId,
    required this.childrenIds,
    required this.ply,
    required this.san,
    required this.uci,
    required this.fen,
    required this.sideToMove,
    required this.comment,
    required this.nags,
  });

  factory VariationNodeDto.fromJson(Map<String, dynamic> json) {
    return VariationNodeDto(
      id: json['id'] as int,
      parentId: json['parent_id'] as int?,
      childrenIds: (json['children_ids'] as List<dynamic>).cast<int>(),
      ply: json['ply'] as int,
      san: json['san'] as String?,
      uci: json['uci'] as String?,
      fen: json['fen'] as String,
      sideToMove: json['side_to_move'] as String,
      comment: json['comment'] as String?,
      nags: (json['nags'] as List<dynamic>).cast<int>(),
    );
  }

  final int id;
  final int? parentId;
  final List<int> childrenIds;
  final int ply;
  final String? san;
  final String? uci;
  final String fen;
  final String sideToMove;
  final String? comment;
  final List<int> nags;
}

/// Complete active variation tree serialized by Rust `chess_core`.
class VariationTreeDto {
  const VariationTreeDto({
    required this.epoch,
    required this.rootId,
    required this.currentNodeId,
    required this.activePathIds,
    required this.nodes,
  });

  factory VariationTreeDto.fromJson(Map<String, dynamic> json) {
    return VariationTreeDto(
      epoch: json['epoch'] as int,
      rootId: json['root_id'] as int,
      currentNodeId: json['current_node_id'] as int,
      activePathIds: (json['active_path_ids'] as List<dynamic>).cast<int>(),
      nodes: (json['nodes'] as List<dynamic>)
          .map((dynamic e) => VariationNodeDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final int epoch;
  final int rootId;
  final int currentNodeId;
  final List<int> activePathIds;
  final List<VariationNodeDto> nodes;

  Map<int, VariationNodeDto> byId() => <int, VariationNodeDto>{
        for (final VariationNodeDto n in nodes) n.id: n,
      };
}

/// Synchronized snapshot + legal moves + variation tree returned by tree operations.
class SessionTreeSnapshotDto {
  const SessionTreeSnapshotDto({
    required this.snapshot,
    required this.legalMoves,
    required this.tree,
  });

  factory SessionTreeSnapshotDto.fromJson(Map<String, dynamic> json) {
    return SessionTreeSnapshotDto(
      snapshot: BoardSnapshotDto.fromJson(json['snapshot'] as Map<String, dynamic>),
      legalMoves: (json['legal_moves'] as List<dynamic>)
          .map((dynamic e) => LegalMoveDto.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      tree: VariationTreeDto.fromJson(json['tree'] as Map<String, dynamic>),
    );
  }

  final BoardSnapshotDto snapshot;
  final List<LegalMoveDto> legalMoves;
  final VariationTreeDto tree;
}

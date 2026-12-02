import '../bridge/bridge_models.dart';

/// Builds a readable screen-reader description directly from Rust
/// [`CommittedTransitionDto`] without computing any chess rules in Dart.
String describeCommittedTransition(CommittedTransitionDto transition) {
  MovedDeltaDto? primaryMove;
  PromotedDeltaDto? promoDelta;
  CastlingRookMovedDeltaDto? castleDelta;
  var hasCapture = false;
  var isEnPassant = false;

  for (final PieceDeltaDto delta in transition.deltas) {
    switch (delta) {
      case MovedDeltaDto():
        primaryMove ??= delta;
      case PromotedDeltaDto():
        promoDelta = delta;
      case CastlingRookMovedDeltaDto():
        castleDelta = delta;
      case CapturedDeltaDto():
        hasCapture = true;
      case EnPassantCapturedDeltaDto():
        hasCapture = true;
        isEnPassant = true;
      case RestoredDeltaDto():
        break;
    }
  }

  // Note: sideToMove in post-move snapshot is the *next* player; mover is opposite
  // unless an undo snapshot shifted side. Identify mover directly from moved piece when present.
  PlacedPieceDto? movedPiece;
  if (primaryMove != null) {
    for (final p in transition.snapshot.pieces) {
      if (p.pieceId == primaryMove.pieceId) {
        movedPiece = p;
        break;
      }
    }
  }

  final String colorName = movedPiece != null
      ? _capitalize(movedPiece.color.name)
      : (transition.snapshot.sideToMove == ChessColorDto.white
          ? 'Black'
          : 'White');

  final String basePhrase;
  if (castleDelta != null) {
    final bool kingside =
        castleDelta.to.startsWith('f') || castleDelta.to.startsWith('h');
    basePhrase = kingside
        ? '$colorName castles kingside'
        : '$colorName castles queenside';
  } else if (promoDelta != null && primaryMove != null) {
    final captureWord = hasCapture ? ' captures on ${promoDelta.square} and' : '';
    basePhrase =
        '$colorName pawn${captureWord.isEmpty ? ' ${primaryMove.from} to ${primaryMove.to}' : captureWord} promotes to ${_capitalize(promoDelta.toKind.name)}';
  } else if (primaryMove != null && movedPiece != null) {
    final pieceLabel = _capitalize(movedPiece.kind.name);
    if (isEnPassant) {
      basePhrase =
          '$colorName pawn captures en passant ${primaryMove.from} to ${primaryMove.to}';
    } else if (hasCapture) {
      basePhrase =
          '$colorName $pieceLabel captures ${primaryMove.from} on ${primaryMove.to}';
    } else {
      basePhrase =
          '$colorName $pieceLabel moves ${primaryMove.from} to ${primaryMove.to}';
    }
  } else {
    basePhrase = 'Position updated (${transition.san})';
  }

  final statusSuffix = switch (transition.snapshot.gameStatus) {
    GameStatusDto.checkmate => ', checkmate',
    GameStatusDto.stalemate => ', stalemate',
    GameStatusDto.draw => ', draw',
    GameStatusDto.ongoing => transition.snapshot.inCheck ? ', check' : '',
  };

  return '$basePhrase$statusSuffix';
}

String _capitalize(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

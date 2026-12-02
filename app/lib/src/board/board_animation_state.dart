import '../bridge/bridge_models.dart';

/// Configurable board piece movement speed (`UI_UX_GUIDELINES.md` §4.2).
enum AnimationSpeedPreset {
  instant('Instant (0 ms)', Duration.zero),
  fast('Fast (90 ms)', Duration(milliseconds: 90)),
  normal('Normal (160 ms)', Duration(milliseconds: 160)),
  slowStudy('Slow Study (450 ms)', Duration(milliseconds: 450));

  const AnimationSpeedPreset(this.label, this.duration);
  final String label;
  final Duration duration;
}

/// Extracted from-to slide coordinates for a single piece ID.
class PieceSlideDelta {
  const PieceSlideDelta({
    required this.pieceId,
    required this.fromSquare,
    required this.toSquare,
  });

  final int pieceId;
  final String fromSquare;
  final String toSquare;
}

/// Temporary ghost visual for a piece removed during the current delta transition.
class FadingCaptureDelta {
  const FadingCaptureDelta({
    required this.pieceId,
    required this.square,
    required this.kind,
    required this.color,
    required this.isEnPassant,
  });

  final int pieceId;
  final String square;
  final PieceKindDto kind;
  final ChessColorDto color;
  final bool isEnPassant;
}

/// Pure UI animation plan derived exclusively from [`CommittedTransitionDto.deltas`].
class BoardAnimationPlan {
  const BoardAnimationPlan({
    required this.epoch,
    required this.slidesByPieceId,
    required this.fadingCaptures,
    required this.promotionsByPieceId,
    required this.restoredPieceIds,
  });

  factory BoardAnimationPlan.fromTransition(CommittedTransitionDto transition) {
    final slides = <int, PieceSlideDelta>{};
    final captures = <FadingCaptureDelta>[];
    final promotions = <int, PromotedDeltaDto>{};
    final restored = <int>{};

    for (final delta in transition.deltas) {
      switch (delta) {
        case MovedDeltaDto():
          slides[delta.pieceId] = PieceSlideDelta(
            pieceId: delta.pieceId,
            fromSquare: delta.from,
            toSquare: delta.to,
          );
        case CastlingRookMovedDeltaDto():
          slides[delta.pieceId] = PieceSlideDelta(
            pieceId: delta.pieceId,
            fromSquare: delta.from,
            toSquare: delta.to,
          );
        case CapturedDeltaDto():
          captures.add(
            FadingCaptureDelta(
              pieceId: delta.pieceId,
              square: delta.square,
              kind: delta.kind,
              color: delta.color,
              isEnPassant: false,
            ),
          );
        case EnPassantCapturedDeltaDto():
          captures.add(
            FadingCaptureDelta(
              pieceId: delta.pieceId,
              square: delta.pawnSquare,
              kind: PieceKindDto.pawn,
              color: delta.color,
              isEnPassant: true,
            ),
          );
        case PromotedDeltaDto():
          promotions[delta.pieceId] = delta;
        case RestoredDeltaDto():
          restored.add(delta.pieceId);
      }
    }

    return BoardAnimationPlan(
      epoch: transition.epoch,
      slidesByPieceId: slides,
      fadingCaptures: captures,
      promotionsByPieceId: promotions,
      restoredPieceIds: restored,
    );
  }

  final int epoch;
  final Map<int, PieceSlideDelta> slidesByPieceId;
  final List<FadingCaptureDelta> fadingCaptures;
  final Map<int, PromotedDeltaDto> promotionsByPieceId;
  final Set<int> restoredPieceIds;

  bool get hasAnyVisualDelta =>
      slidesByPieceId.isNotEmpty ||
      fadingCaptures.isNotEmpty ||
      promotionsByPieceId.isNotEmpty ||
      restoredPieceIds.isNotEmpty;
}

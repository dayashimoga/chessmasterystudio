import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../analysis/xray_models.dart';
import '../bridge/bridge_models.dart';
import 'board_animation_state.dart';
import 'board_arrows.dart';
import 'board_coordinates.dart';
import 'board_heatmap.dart';
import 'board_theme.dart';
import 'move_announcement.dart';
import 'promotion_picker.dart';
import 'vector_piece_painter.dart';

/// Pure-Flutter vector chessboard canvas driven solely by [`BoardSnapshotDto`]
/// and [`CommittedTransitionDto`].
///
/// Renders 8×8 squares, procedural textures, algebraic coordinates, orientation
/// flip, check/selection/last-move/legal-move highlights, isolated preview-mode
/// framing, transaction-synced delta animations, drag/tap/keyboard play, inline
/// promotion picker, and screen-reader semantics.
class ChessBoardView extends StatefulWidget {
  const ChessBoardView({
    super.key,
    required this.snapshot,
    required this.theme,
    this.flipped = false,
    this.pieceStyle = VectorPieceStyle.classicStaunton,
    this.coordinateMode = CoordinateDisplayMode.insideCorners,
    this.selectedSquare,
    this.lastMoveFrom,
    this.lastMoveTo,
    this.legalTargets = const <LegalMoveDto>[],
    this.allLegalMoves = const <LegalMoveDto>[],
    this.arrows = const <BoardArrowSpec>[],
    this.heatmapMode = HeatmapMode.none,
    this.xrayReport,
    this.highlightedSquares = const <String>{},
    this.preMoveSquares = const <String>{},
    this.allowPreMove = false,
    this.preMoveColor,
    this.transition,
    this.animationSpeed = AnimationSpeedPreset.normal,
    this.isPreviewMode = false,
    this.blindfoldHidePieces = false,
    this.perspective3dMode = false,
    this.focusNode,
    this.onSquareTap,
    this.onMoveIntent,
    this.onPreMoveIntent,
    this.onIllegalAttempt,
  });

  final BoardSnapshotDto snapshot;
  final StudioBoardTheme theme;
  final bool flipped;
  final VectorPieceStyle pieceStyle;
  final CoordinateDisplayMode coordinateMode;
  final String? selectedSquare;
  final String? lastMoveFrom;
  final String? lastMoveTo;
  final List<LegalMoveDto> legalTargets;
  final List<LegalMoveDto> allLegalMoves;
  final List<BoardArrowSpec> arrows;
  final HeatmapMode heatmapMode;
  final PositionXRayReportDto? xrayReport;
  final Set<String> highlightedSquares;
  final Set<String> preMoveSquares;
  final bool allowPreMove;
  final ChessColorDto? preMoveColor;
  final CommittedTransitionDto? transition;
  final AnimationSpeedPreset animationSpeed;
  final bool isPreviewMode;
  final bool blindfoldHidePieces;
  final bool perspective3dMode;
  final FocusNode? focusNode;
  final ValueChanged<String>? onSquareTap;
  final void Function(String from, String to, {PieceKindDto? promotion})?
      onMoveIntent;
  final void Function(String from, String to, {PieceKindDto? promotion})?
      onPreMoveIntent;
  final VoidCallback? onIllegalAttempt;

  @override
  State<ChessBoardView> createState() => _ChessBoardViewState();
}

class _ChessBoardViewState extends State<ChessBoardView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  BoardAnimationPlan? _activePlan;
  int? _lastAnimatedEpoch;

  String? _internalSelectedSquare;
  String? _keyboardCursorSquare;
  ({String from, String to, ChessColorDto color})? _pendingPromotion;

  String? _dragFromSquare;
  PlacedPieceDto? _dragPiece;
  Offset? _dragLocalPosition;
  String? _dragHoverSquare;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: widget.animationSpeed.duration,
    )..addStatusListener(_onAnimationStatus);
    _lastAnimatedEpoch = widget.transition?.epoch;
  }

  @override
  void didUpdateWidget(covariant ChessBoardView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.animationSpeed != widget.animationSpeed) {
      _animController.duration = widget.animationSpeed.duration;
    }

    final bool snapshotChanged =
        oldWidget.snapshot.epoch != widget.snapshot.epoch ||
        oldWidget.snapshot.zobristHash != widget.snapshot.zobristHash ||
        oldWidget.isPreviewMode != widget.isPreviewMode;

    if (snapshotChanged) {
      _internalSelectedSquare = null;
      _pendingPromotion = null;
      _clearDragState();
    }

    final CommittedTransitionDto? nextTransition = widget.transition;
    final bool isNewTransition =
        nextTransition != null &&
        nextTransition.epoch == widget.snapshot.epoch &&
        (nextTransition.epoch != _lastAnimatedEpoch ||
            !identical(oldWidget.transition, nextTransition));

    if (isNewTransition) {
      _lastAnimatedEpoch = nextTransition.epoch;
      _startTransitionAnimation(nextTransition);
      _announceTransition(nextTransition);
    } else if (snapshotChanged) {
      // Snap cleanly to non-delta position jumps (jumpToNode, preview toggle, reset).
      _snapAndClearAnimation();
    }
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _activePlan != null) {
      setState(() {
        _activePlan = null;
      });
    }
  }

  void _snapAndClearAnimation() {
    if (_animController.isAnimating) {
      _animController.stop();
    }
    _animController.reset();
    _activePlan = null;
  }

  void _startTransitionAnimation(CommittedTransitionDto transition) {
    // Interruption rule (`UI_UX_GUIDELINES.md` §4.2): snap previous animation
    // cleanly before starting any new delta so ghost captures never linger.
    _snapAndClearAnimation();

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Duration duration = disableAnimations
        ? Duration.zero
        : widget.animationSpeed.duration;

    if (duration == Duration.zero) {
      return;
    }

    final BoardAnimationPlan plan = BoardAnimationPlan.fromTransition(
      transition,
    );
    if (!plan.hasAnyVisualDelta) {
      return;
    }

    _activePlan = plan;
    _animController.duration = duration;
    _animController.forward(from: 0.0);
  }

  void _announceTransition(CommittedTransitionDto transition) {
    if (!mounted) return;
    final String description = describeCommittedTransition(transition);
    final view = View.maybeOf(context);
    if (view == null) return;
    SemanticsService.sendAnnouncement(
      view,
      description,
      Directionality.of(context),
    );
  }

  @override
  void dispose() {
    _animController.removeStatusListener(_onAnimationStatus);
    _animController.dispose();
    super.dispose();
  }

  String? get _effectiveSelectedSquare =>
      widget.selectedSquare ?? _internalSelectedSquare;

  List<LegalMoveDto> get _effectiveLegalTargets {
    if (widget.legalTargets.isNotEmpty || widget.selectedSquare != null) {
      return widget.legalTargets;
    }
    final String? origin = _dragFromSquare ?? _internalSelectedSquare;
    if (origin == null) {
      return const <LegalMoveDto>[];
    }
    return widget.allLegalMoves
        .where((LegalMoveDto m) => m.from == origin)
        .toList(growable: false);
  }

  (String?, String?) _effectiveLastMoveSquares() {
    if (widget.lastMoveFrom != null || widget.lastMoveTo != null) {
      return (widget.lastMoveFrom, widget.lastMoveTo);
    }
    final CommittedTransitionDto? tr = widget.transition;
    if (tr != null && tr.epoch == widget.snapshot.epoch) {
      for (final PieceDeltaDto d in tr.deltas) {
        if (d is MovedDeltaDto) {
          return (d.from, d.to);
        }
      }
    }
    return (null, null);
  }

  String? _checkedKingSquare() {
    if (!widget.snapshot.inCheck) return null;
    for (final PlacedPieceDto p in widget.snapshot.pieces) {
      if (p.kind == PieceKindDto.king && p.color == widget.snapshot.sideToMove) {
        return p.square;
      }
    }
    return null;
  }

  String? _localOffsetToSquare(Offset localOffset, double boardSize) {
    if (boardSize <= 0) return null;
    if (localOffset.dx < 0 ||
        localOffset.dy < 0 ||
        localOffset.dx >= boardSize ||
        localOffset.dy >= boardSize) {
      return null;
    }
    final double sqSize = boardSize / 8.0;
    final int col = (localOffset.dx / sqSize).floor().clamp(0, 7);
    final int row = (localOffset.dy / sqSize).floor().clamp(0, 7);
    return gridToAlgebraic(col, row, flipped: widget.flipped);
  }

  bool get _isPreMoveTurn =>
      widget.allowPreMove &&
      widget.onPreMoveIntent != null &&
      widget.preMoveColor != null &&
      widget.snapshot.sideToMove != widget.preMoveColor;

  void _handleSquareTap(String square) {
    if (widget.focusNode != null && !widget.focusNode!.hasFocus) {
      widget.focusNode!.requestFocus();
    }
    widget.onSquareTap?.call(square);

    if (_isPreMoveTurn) {
      final String? origin = _internalSelectedSquare;
      if (origin != null) {
        if (origin == square) {
          setState(() => _internalSelectedSquare = null);
          return;
        }
        setState(() => _internalSelectedSquare = null);
        widget.onPreMoveIntent?.call(origin, square);
        return;
      }
      final bool hasOwnPiece = widget.snapshot.pieces.any(
        (PlacedPieceDto p) =>
            p.square == square && p.color == widget.preMoveColor,
      );
      if (hasOwnPiece) {
        setState(() => _internalSelectedSquare = square);
      }
      return;
    }

    if (widget.onMoveIntent == null) {
      return;
    }

    if (_pendingPromotion != null) {
      setState(() {
        _pendingPromotion = null;
      });
      return;
    }

    final String? currentOrigin = _internalSelectedSquare;
    if (currentOrigin != null) {
      if (_tryCommitOrPromote(currentOrigin, square)) {
        return;
      }
      if (currentOrigin == square) {
        setState(() {
          _internalSelectedSquare = null;
        });
        return;
      }
      final bool hasMovesFromNew = widget.allLegalMoves.any(
        (LegalMoveDto m) => m.from == square,
      );
      if (hasMovesFromNew) {
        setState(() {
          _internalSelectedSquare = square;
        });
        return;
      }
      setState(() {
        _internalSelectedSquare = null;
      });
      widget.onIllegalAttempt?.call();
      return;
    }

    final bool hasOriginMoves = widget.allLegalMoves.any(
      (LegalMoveDto m) => m.from == square,
    );
    if (hasOriginMoves) {
      setState(() {
        _internalSelectedSquare = square;
      });
    } else {
      final bool occupied = widget.snapshot.pieces.any(
        (PlacedPieceDto p) => p.square == square,
      );
      if (occupied) {
        widget.onIllegalAttempt?.call();
      }
    }
  }

  bool _tryCommitOrPromote(String from, String to) {
    final List<LegalMoveDto> matches = widget.allLegalMoves
        .where((LegalMoveDto m) => m.from == from && m.to == to)
        .toList(growable: false);
    if (matches.isEmpty) {
      return false;
    }

    final bool needsPromotion =
        matches.length > 1 || matches.any((LegalMoveDto m) => m.promotion != null);
    if (needsPromotion) {
      setState(() {
        _pendingPromotion = (
          from: from,
          to: to,
          color: widget.snapshot.sideToMove,
        );
      });
      return true;
    }

    setState(() {
      _internalSelectedSquare = null;
      _pendingPromotion = null;
    });
    widget.onMoveIntent?.call(from, to);
    return true;
  }

  void _handleDragStart(
    DragStartDetails details,
    double boardSize,
    Map<String, PlacedPieceDto> pieceBySquare,
  ) {
    if ((widget.onMoveIntent == null && !_isPreMoveTurn) ||
        _pendingPromotion != null) {
      return;
    }
    final String? square = _localOffsetToSquare(details.localPosition, boardSize);
    if (square == null) return;
    final PlacedPieceDto? piece = pieceBySquare[square];
    if (piece == null) return;
    if (_isPreMoveTurn && piece.color != widget.preMoveColor) return;

    setState(() {
      _dragFromSquare = square;
      _dragPiece = piece;
      _dragLocalPosition = details.localPosition;
      _dragHoverSquare = square;
      if (_isPreMoveTurn ||
          widget.allLegalMoves.any((LegalMoveDto m) => m.from == square)) {
        _internalSelectedSquare = square;
      }
    });
  }

  void _handleDragUpdate(DragUpdateDetails details, double boardSize) {
    if (_dragPiece == null) return;
    setState(() {
      _dragLocalPosition = details.localPosition;
      _dragHoverSquare = _localOffsetToSquare(details.localPosition, boardSize);
    });
  }

  void _handleDragEnd(double boardSize) {
    final String? from = _dragFromSquare;
    final Offset? endPos = _dragLocalPosition;
    final String? to = endPos == null
        ? _dragHoverSquare
        : _localOffsetToSquare(endPos, boardSize);
    _clearDragState();

    if (from == null || to == null || to == from) {
      setState(() {});
      return;
    }

    if (_isPreMoveTurn) {
      setState(() => _internalSelectedSquare = null);
      widget.onPreMoveIntent?.call(from, to);
      return;
    }

    if (!_tryCommitOrPromote(from, to)) {
      setState(() {
        _internalSelectedSquare = null;
      });
      widget.onIllegalAttempt?.call();
    }
  }

  void _clearDragState() {
    _dragFromSquare = null;
    _dragPiece = null;
    _dragLocalPosition = null;
    _dragHoverSquare = null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (widget.onMoveIntent == null || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      final bool hadActiveSelection = _pendingPromotion != null ||
          _internalSelectedSquare != null ||
          _keyboardCursorSquare != null;
      if (!hadActiveSelection) {
        return KeyEventResult.ignored;
      }
      setState(() {
        _pendingPromotion = null;
        _internalSelectedSquare = null;
        _keyboardCursorSquare = null;
      });
      return KeyEventResult.handled;
    }

    int dCol = 0;
    int dRow = 0;
    if (key == LogicalKeyboardKey.arrowLeft) {
      dCol = -1;
    } else if (key == LogicalKeyboardKey.arrowRight) {
      dCol = 1;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      dRow = -1;
    } else if (key == LogicalKeyboardKey.arrowDown) {
      dRow = 1;
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space) {
      final String target =
          _keyboardCursorSquare ?? (widget.flipped ? 'e7' : 'e2');
      _keyboardCursorSquare = target;
      _handleSquareTap(target);
      return KeyEventResult.handled;
    } else {
      return KeyEventResult.ignored;
    }

    final String baseSquare =
        _keyboardCursorSquare ??
        _effectiveSelectedSquare ??
        (widget.flipped ? 'e7' : 'e2');
    final GridCoord coord = algebraicToGrid(baseSquare, flipped: widget.flipped);
    final int nextCol = (coord.col + dCol).clamp(0, 7);
    final int nextRow = (coord.row + dRow).clamp(0, 7);
    final String nextSquare = gridToAlgebraic(
      nextCol,
      nextRow,
      flipped: widget.flipped,
    );
    setState(() {
      _keyboardCursorSquare = nextSquare;
    });
    _announceKeyboardCursor(nextSquare);
    return KeyEventResult.handled;
  }

  void _announceKeyboardCursor(String square) {
    if (!mounted) return;
    final view = View.maybeOf(context);
    if (view == null) return;
    PlacedPieceDto? occupant;
    for (final PlacedPieceDto p in widget.snapshot.pieces) {
      if (p.square == square) {
        occupant = p;
        break;
      }
    }
    final String pieceDesc = occupant != null
        ? '${occupant.color.name} ${occupant.kind.name}'
        : 'empty';
    final bool isCheck = _checkedKingSquare() == square;
    final String msg = isCheck ? '$square, $pieceDesc, in check' : '$square, $pieceDesc';
    SemanticsService.sendAnnouncement(
      view,
      msg,
      Directionality.of(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasOutsideFrame =
        widget.coordinateMode == CoordinateDisplayMode.outsideFrame;
    final double sidePad = hasOutsideFrame ? 18.0 : 4.0;
    final double topPad = widget.isPreviewMode
        ? (hasOutsideFrame ? 24.0 : 22.0)
        : sidePad;
    final (String? resolvedLastFrom, String? resolvedLastTo) =
        _effectiveLastMoveSquares();
    final List<LegalMoveDto> activeLegalTargets = _effectiveLegalTargets;

    Widget board = AspectRatio(
      aspectRatio: 1.0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.theme.boardFrame,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: widget.isPreviewMode
                ? widget.theme.previewBorder
                : widget.theme.boardFrame,
            width: widget.isPreviewMode ? 3.5 : 2.0,
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x26000000),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(sidePad, topPad, sidePad, sidePad),
          child: Center(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double boardSize = constraints.biggest.shortestSide;
                final double squareSize = boardSize / 8.0;
                final Map<String, LegalMoveDto> legalBySquare =
                    <String, LegalMoveDto>{
                      for (final LegalMoveDto m in activeLegalTargets) m.to: m,
                    };
                final Map<String, PlacedPieceDto> pieceBySquare =
                    <String, PlacedPieceDto>{
                      for (final PlacedPieceDto p in widget.snapshot.pieces)
                        p.square: p,
                    };

                return SizedBox.square(
                  dimension: boardSize,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      if (hasOutsideFrame)
                        _OutsideCoordinatesOverlay(
                          boardSize: boardSize,
                          flipped: widget.flipped,
                          theme: widget.theme,
                        ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: SizedBox.square(
                          dimension: boardSize,
                          child: GestureDetector(
                            excludeFromSemantics: true,
                            behavior: HitTestBehavior.translucent,
                            onPanStart: (widget.onMoveIntent == null && !_isPreMoveTurn)
                                ? null
                                : (DragStartDetails details) => _handleDragStart(
                                    details,
                                    boardSize,
                                    pieceBySquare,
                                  ),
                            onPanUpdate: (widget.onMoveIntent == null && !_isPreMoveTurn)
                                ? null
                                : (DragUpdateDetails details) =>
                                    _handleDragUpdate(details, boardSize),
                            onPanEnd: (widget.onMoveIntent == null && !_isPreMoveTurn)
                                ? null
                                : (_) => _handleDragEnd(boardSize),
                            onPanCancel: (widget.onMoveIntent == null && !_isPreMoveTurn)
                                ? null
                                : () => setState(_clearDragState),
                            child: Stack(
                              children: <Widget>[
                                // 1. 8×8 Squares + subtle texture + highlights isolated from piece animation repaints
                                RepaintBoundary(
                                  child: CustomPaint(
                                    size: Size.square(boardSize),
                                    painter: BoardSquaresPainter(
                                      theme: widget.theme,
                                      flipped: widget.flipped,
                                      selectedSquare: _effectiveSelectedSquare,
                                      lastMoveFrom: resolvedLastFrom,
                                      lastMoveTo: resolvedLastTo,
                                      checkingKingSquare: _checkedKingSquare(),
                                      dragHoverSquare: _dragHoverSquare,
                                      keyboardCursorSquare: _keyboardCursorSquare,
                                      legalTargets: legalBySquare,
                                      preMoveSquares: widget.preMoveSquares,
                                    ),
                                  ),
                                ),

                                // 1b. Rust-computed Heatmap & Tactical Focus Ring Layer
                                if (widget.heatmapMode != HeatmapMode.none ||
                                    widget.highlightedSquares.isNotEmpty)
                                  IgnorePointer(
                                    child: CustomPaint(
                                      size: Size.square(boardSize),
                                      painter: BoardHeatmapOverlayPainter(
                                        mode: widget.heatmapMode,
                                        report: widget.xrayReport,
                                        flipped: widget.flipped,
                                        highlightedSquares:
                                            widget.highlightedSquares,
                                      ),
                                    ),
                                  ),

                                // 2. Inside-corner algebraic coordinates
                                if (widget.coordinateMode ==
                                    CoordinateDisplayMode.insideCorners)
                                  _InsideCoordinatesLayer(
                                    boardSize: boardSize,
                                    squareSize: squareSize,
                                    flipped: widget.flipped,
                                    theme: widget.theme,
                                  ),

                                // 3. Animated & static delta-driven pieces
                                AnimatedBuilder(
                                  animation: _animController,
                                  builder: (BuildContext context, Widget? _) {
                                    return Stack(
                                      children: _buildAnimatedPieceChildren(
                                        squareSize: squareSize,
                                      ),
                                    );
                                  },
                                ),

                                // 3b. Configurable Analysis Arrows (`best`, `candidate`, `alternative`, `threat`, `defense`)
                                if (widget.arrows.isNotEmpty)
                                  IgnorePointer(
                                    child: CustomPaint(
                                      size: Size.square(boardSize),
                                      painter: BoardArrowOverlayPainter(
                                        arrows: widget.arrows,
                                        flipped: widget.flipped,
                                      ),
                                    ),
                                  ),

                                // 4. Dragged floating piece preview (avoids occlusion)
                                if (!widget.blindfoldHidePieces &&
                                    _dragPiece != null &&
                                    _dragLocalPosition != null)
                                  Positioned(
                                    left:
                                        _dragLocalPosition!.dx -
                                        squareSize * 0.58,
                                    top:
                                        _dragLocalPosition!.dy -
                                        squareSize * 0.68,
                                    width: squareSize * 1.16,
                                    height: squareSize * 1.16,
                                    child: IgnorePointer(
                                      child: VectorPieceWidget(
                                        kind: _dragPiece!.kind,
                                        color: _dragPiece!.color,
                                        theme: widget.theme,
                                        style: widget.pieceStyle,
                                        size: squareSize * 1.12,
                                      ),
                                    ),
                                  ),

                                // 5. Accessible square semantics & tap targets
                                _BoardInteractionSemanticsLayer(
                                  squareSize: squareSize,
                                  flipped: widget.flipped,
                                  pieceBySquare: pieceBySquare,
                                  legalBySquare: legalBySquare,
                                  selectedSquare: _effectiveSelectedSquare,
                                  keyboardCursorSquare: _keyboardCursorSquare,
                                  checkingKingSquare: _checkedKingSquare(),
                                  lastMoveFrom: resolvedLastFrom,
                                  lastMoveTo: resolvedLastTo,
                                  interactive:
                                      widget.onSquareTap != null ||
                                      widget.onMoveIntent != null ||
                                      _isPreMoveTurn,
                                  onSquareTap: _handleSquareTap,
                                ),

                                // 6. Inline file-anchored Promotion Picker
                                if (_pendingPromotion != null)
                                  PromotionPickerOverlay(
                                    targetSquare: _pendingPromotion!.to,
                                    color: _pendingPromotion!.color,
                                    boardSize: boardSize,
                                    flipped: widget.flipped,
                                    theme: widget.theme,
                                    pieceStyle: widget.pieceStyle,
                                    onSelect: (PieceKindDto chosen) {
                                      final promo = _pendingPromotion!;
                                      setState(() {
                                        _pendingPromotion = null;
                                        _internalSelectedSquare = null;
                                      });
                                      widget.onMoveIntent?.call(
                                        promo.from,
                                        promo.to,
                                        promotion: chosen,
                                      );
                                    },
                                    onCancel: () {
                                      setState(() {
                                        _pendingPromotion = null;
                                        _internalSelectedSquare = null;
                                      });
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // 7. Isolated Preview Mode badge (`ADR-0003`) inside top frame
                      if (widget.isPreviewMode)
                        Positioned(
                          top: -19,
                          right: 0,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: widget.theme.previewBorder,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                child: Text(
                                  'Preview Mode',
                                  style: TextStyle(
                                    color: widget.theme.previewBadgeText,
                                    fontSize: 10,
                                    height: 1.2,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    if (widget.perspective3dMode) {
      board = Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.00085)
          ..rotateX(-0.22),
        child: board,
      );
    }

    if (widget.onMoveIntent != null) {
      board = Focus(
        focusNode: widget.focusNode,
        onKeyEvent: _handleKeyEvent,
        child: board,
      );
    }

    return board;
  }

  List<Widget> _buildAnimatedPieceChildren({required double squareSize}) {
    if (widget.blindfoldHidePieces) {
      return const <Widget>[];
    }
    final BoardAnimationPlan? plan = _animController.isAnimating
        ? _activePlan
        : null;
    final double rawT = _animController.value;
    final double easedT = Curves.easeOutCubic.transform(rawT);
    final List<Widget> children = <Widget>[];

    // Fading-out captured/EP victim pieces derived solely from `deltas`.
    if (plan != null) {
      for (final FadingCaptureDelta cap in plan.fadingCaptures) {
        final double opacity = (1.0 - (rawT / 0.65)).clamp(0.0, 1.0);
        if (opacity <= 0.01) continue;
        final GridCoord coord = algebraicToGrid(
          cap.square,
          flipped: widget.flipped,
        );
        final double scale = 1.0 - 0.28 * easedT;
        children.add(
          Positioned(
            key: ValueKey<String>('captured_ghost_${cap.pieceId}'),
            left: coord.col * squareSize,
            top: coord.row * squareSize,
            width: squareSize,
            height: squareSize,
            child: IgnorePointer(
              child: Opacity(
                opacity: opacity,
                child: Transform.scale(
                  scale: scale,
                  child: Padding(
                    padding: EdgeInsets.all(squareSize * 0.05),
                    child: VectorPieceWidget(
                      kind: cap.kind,
                      color: cap.color,
                      theme: widget.theme,
                      style: widget.pieceStyle,
                      size: squareSize * 0.9,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    for (final PlacedPieceDto piece in widget.snapshot.pieces) {
      if (_dragPiece != null && piece.pieceId == _dragPiece!.pieceId) {
        continue;
      }

      final GridCoord destCoord = algebraicToGrid(
        piece.square,
        flipped: widget.flipped,
      );
      double left = destCoord.col * squareSize;
      double top = destCoord.row * squareSize;
      PieceKindDto renderedKind = piece.kind;
      double opacity = 1.0;
      double scale = 1.0;

      if (plan != null) {
        final PieceSlideDelta? slide = plan.slidesByPieceId[piece.pieceId];
        if (slide != null) {
          final GridCoord fromCoord = algebraicToGrid(
            slide.fromSquare,
            flipped: widget.flipped,
          );
          final GridCoord toCoord = algebraicToGrid(
            slide.toSquare,
            flipped: widget.flipped,
          );
          left =
              (fromCoord.col + (toCoord.col - fromCoord.col) * easedT) *
              squareSize;
          top =
              (fromCoord.row + (toCoord.row - fromCoord.row) * easedT) *
              squareSize;
        }

        final PromotedDeltaDto? promo = plan.promotionsByPieceId[piece.pieceId];
        if (promo != null) {
          if (rawT < 0.55) {
            renderedKind = promo.fromKind;
          } else {
            renderedKind = promo.toKind;
            scale = 1.0 + 0.14 * math.sin(((rawT - 0.55) / 0.45) * math.pi);
          }
        }

        if (plan.restoredPieceIds.contains(piece.pieceId)) {
          opacity = (rawT / 0.6).clamp(0.0, 1.0);
          scale = 0.84 + 0.16 * easedT;
        }
      }

      Widget pieceChild = Padding(
        padding: EdgeInsets.all(squareSize * 0.05),
        child: VectorPieceWidget(
          kind: renderedKind,
          color: piece.color,
          theme: widget.theme,
          style: widget.pieceStyle,
          size: squareSize * 0.9,
        ),
      );
      if (scale != 1.0) {
        pieceChild = Transform.scale(scale: scale, child: pieceChild);
      }
      if (opacity < 1.0) {
        pieceChild = Opacity(opacity: opacity, child: pieceChild);
      }

      children.add(
        Positioned(
          key: ValueKey<int>(piece.pieceId),
          left: left,
          top: top,
          width: squareSize,
          height: squareSize,
          child: IgnorePointer(child: pieceChild),
        ),
      );
    }

    return children;
  }
}

class BoardSquaresPainter extends CustomPainter {
  BoardSquaresPainter({
    required this.theme,
    required this.flipped,
    required this.selectedSquare,
    required this.lastMoveFrom,
    required this.lastMoveTo,
    required this.checkingKingSquare,
    required this.dragHoverSquare,
    required this.keyboardCursorSquare,
    required this.legalTargets,
    this.preMoveSquares = const <String>{},
  });

  final StudioBoardTheme theme;
  final bool flipped;
  final String? selectedSquare;
  final String? lastMoveFrom;
  final String? lastMoveTo;
  final String? checkingKingSquare;
  final String? dragHoverSquare;
  final String? keyboardCursorSquare;
  final Map<String, LegalMoveDto> legalTargets;
  final Set<String> preMoveSquares;

  @override
  void paint(Canvas canvas, Size size) {
    final sqSize = size.width / 8.0;
    final lightPaint = Paint()..color = theme.lightSquare;
    final darkPaint = Paint()..color = theme.darkSquare;

    for (var row = 0; row < 8; row++) {
      for (var col = 0; col < 8; col++) {
        final rect = Rect.fromLTWH(col * sqSize, row * sqSize, sqSize, sqSize);
        final isLight = isLightSquareGrid(col, row);
        canvas.drawRect(rect, isLight ? lightPaint : darkPaint);

        if (theme.texture == BoardSurfaceTexture.woodGrain) {
          _drawWoodGrain(canvas, rect, isLight);
        } else if (theme.texture == BoardSurfaceTexture.marbleVein) {
          _drawMarbleVeins(canvas, rect, isLight);
        }

        final alg = gridToAlgebraic(col, row, flipped: flipped);
        if (alg == lastMoveFrom || alg == lastMoveTo) {
          canvas.drawRect(rect, Paint()..color = theme.lastMoveTint);
        }
        if (preMoveSquares.contains(alg)) {
          canvas.drawRect(rect, Paint()..color = const Color(0x553B82F6));
        }
        if (alg == selectedSquare) {
          canvas.drawRect(rect, Paint()..color = theme.selectedSquareTint);
        }
        if (alg == dragHoverSquare) {
          canvas.drawRect(
            rect.deflate(2.0),
            Paint()
              ..color = theme.previewBorder
              ..style = PaintingStyle.stroke
              ..strokeWidth = (sqSize * 0.07).clamp(2.0, 4.0),
          );
        }
        if (alg == keyboardCursorSquare) {
          canvas.drawRect(
            rect.deflate(3.0),
            Paint()
              ..color = theme.previewBorder
              ..style = PaintingStyle.stroke
              ..strokeWidth = (sqSize * 0.08).clamp(2.2, 4.5),
          );
        }
        if (alg == checkingKingSquare) {
          final checkGradient = Paint()
            ..shader = RadialGradient(
              colors: [
                theme.checkRing.withValues(alpha: 0.85),
                theme.checkRing.withValues(alpha: 0.0),
              ],
            ).createShader(rect);
          canvas.drawRect(rect, checkGradient);
        }

        final legalMove = legalTargets[alg];
        if (legalMove != null) {
          final center = rect.center;
          final indicatorPaint = Paint()..color = theme.legalIndicator;
          if (legalMove.isCapture) {
            indicatorPaint
              ..style = PaintingStyle.stroke
              ..strokeWidth = (sqSize * 0.09).clamp(2.5, 6.0);
            canvas.drawCircle(center, sqSize * 0.42, indicatorPaint);
          } else {
            canvas.drawCircle(center, sqSize * 0.16, indicatorPaint);
          }
        }
      }
    }
  }

  void _drawWoodGrain(Canvas canvas, Rect rect, bool isLight) {
    final grainPaint = Paint()
      ..color = (isLight ? const Color(0x106B3E16) : const Color(0x14261306))
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    for (var i = 1; i <= 4; i++) {
      final y = rect.top + (rect.height * i / 5.0);
      final path = Path()
        ..moveTo(rect.left, y)
        ..quadraticBezierTo(
          rect.center.dx,
          y + (i.isEven ? 1.5 : -1.5),
          rect.right,
          y,
        );
      canvas.drawPath(path, grainPaint);
    }
  }

  void _drawMarbleVeins(Canvas canvas, Rect rect, bool isLight) {
    final veinPaint = Paint()
      ..color = (isLight ? const Color(0x10475569) : const Color(0x18FFFFFF))
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(rect.left + rect.width * 0.15, rect.top)
      ..quadraticBezierTo(
        rect.center.dx,
        rect.center.dy,
        rect.right,
        rect.top + rect.height * 0.72,
      );
    canvas.drawPath(path, veinPaint);
  }

  @override
  bool shouldRepaint(covariant BoardSquaresPainter oldDelegate) {
    return oldDelegate.theme != theme ||
        oldDelegate.flipped != flipped ||
        oldDelegate.selectedSquare != selectedSquare ||
        oldDelegate.lastMoveFrom != lastMoveFrom ||
        oldDelegate.lastMoveTo != lastMoveTo ||
        oldDelegate.checkingKingSquare != checkingKingSquare ||
        oldDelegate.dragHoverSquare != dragHoverSquare ||
        oldDelegate.keyboardCursorSquare != keyboardCursorSquare ||
        !mapEquals(oldDelegate.legalTargets, legalTargets) ||
        !setEquals(oldDelegate.preMoveSquares, preMoveSquares);
  }
}

class _InsideCoordinatesLayer extends StatelessWidget {
  const _InsideCoordinatesLayer({
    required this.boardSize,
    required this.squareSize,
    required this.flipped,
    required this.theme,
  });

  final double boardSize;
  final double squareSize;
  final bool flipped;
  final StudioBoardTheme theme;

  @override
  Widget build(BuildContext context) {
    final fontSize = (squareSize * 0.2).clamp(9.0, 14.0);
    return IgnorePointer(
      child: Stack(
        children: [
          for (var row = 0; row < 8; row++)
            Positioned(
              left: 3,
              top: row * squareSize + 2,
              child: Text(
                rankLabelForRow(row, flipped: flipped),
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  height: 1.0,
                  color: isLightSquareGrid(0, row)
                      ? theme.coordOnLight
                      : theme.coordOnDark,
                ),
              ),
            ),
          for (var col = 0; col < 8; col++)
            Positioned(
              left: (col + 1) * squareSize - fontSize * 0.9,
              top: boardSize - fontSize * 1.25,
              child: Text(
                fileLabelForColumn(col, flipped: flipped),
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  height: 1.0,
                  color: isLightSquareGrid(col, 7)
                      ? theme.coordOnLight
                      : theme.coordOnDark,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OutsideCoordinatesOverlay extends StatelessWidget {
  const _OutsideCoordinatesOverlay({
    required this.boardSize,
    required this.flipped,
    required this.theme,
  });

  final double boardSize;
  final bool flipped;
  final StudioBoardTheme theme;

  @override
  Widget build(BuildContext context) {
    final squareSize = boardSize / 8.0;
    final style = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: theme.frameText,
      height: 1.0,
    );
    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var row = 0; row < 8; row++)
            Positioned(
              left: -15,
              top: row * squareSize + (squareSize - 11) / 2,
              width: 12,
              child: Text(
                rankLabelForRow(row, flipped: flipped),
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
          for (var col = 0; col < 8; col++)
            Positioned(
              left: col * squareSize,
              bottom: -15,
              width: squareSize,
              child: Text(
                fileLabelForColumn(col, flipped: flipped),
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}

class _BoardInteractionSemanticsLayer extends StatelessWidget {
  const _BoardInteractionSemanticsLayer({
    required this.squareSize,
    required this.flipped,
    required this.pieceBySquare,
    required this.legalBySquare,
    this.selectedSquare,
    this.keyboardCursorSquare,
    this.checkingKingSquare,
    this.lastMoveFrom,
    this.lastMoveTo,
    required this.interactive,
    this.onSquareTap,
  });

  final double squareSize;
  final bool flipped;
  final Map<String, PlacedPieceDto> pieceBySquare;
  final Map<String, LegalMoveDto> legalBySquare;
  final String? selectedSquare;
  final String? keyboardCursorSquare;
  final String? checkingKingSquare;
  final String? lastMoveFrom;
  final String? lastMoveTo;
  final bool interactive;
  final ValueChanged<String>? onSquareTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        for (var row = 0; row < 8; row++)
          for (var col = 0; col < 8; col++) _buildSquareTarget(row, col),
      ],
    );
  }

  Widget _buildSquareTarget(int row, int col) {
    final alg = gridToAlgebraic(col, row, flipped: flipped);
    final piece = pieceBySquare[alg];
    final isLegal = legalBySquare.containsKey(alg);
    final isSelected = selectedSquare == alg;
    final isFocused = keyboardCursorSquare == alg;
    final isCheck = checkingKingSquare == alg;
    final isLastMove = lastMoveFrom == alg || lastMoveTo == alg;

    final String baseDesc = piece != null
        ? '$alg, ${piece.color.name} ${piece.kind.name}'
        : '$alg, empty square';
    final String label = isLegal ? '$baseDesc, legal destination' : baseDesc;

    final List<String> statusParts = <String>[
      if (isSelected) 'selected',
      if (isCheck) 'in check',
      if (isLastMove) 'last move',
      if (isFocused) 'keyboard cursor',
    ];
    final String? valueText =
        statusParts.isEmpty ? null : statusParts.join(', ');

    return Positioned(
      left: col * squareSize,
      top: row * squareSize,
      width: squareSize,
      height: squareSize,
      child: Semantics(
        container: true,
        label: label,
        value: valueText,
        button: interactive,
        selected: isSelected,
        focused: isFocused,
        child: GestureDetector(
          key: ValueKey<String>('board_square_$alg'),
          behavior: HitTestBehavior.opaque,
          onTap: interactive && onSquareTap != null
              ? () => onSquareTap!(alg)
              : null,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

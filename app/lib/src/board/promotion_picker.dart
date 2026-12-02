import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bridge/bridge_models.dart';
import 'board_coordinates.dart';
import 'board_theme.dart';
import 'vector_piece_painter.dart';

/// Standard promotion choices ordered by Queen first (`UI_UX_GUIDELINES.md` §4.3).
const List<PieceKindDto> kPromotionChoices = <PieceKindDto>[
  PieceKindDto.queen,
  PieceKindDto.rook,
  PieceKindDto.bishop,
  PieceKindDto.knight,
];

/// Inline file-anchored pawn promotion picker modal (`Q / R / B / N`).
class PromotionPickerOverlay extends StatelessWidget {
  const PromotionPickerOverlay({
    super.key,
    required this.targetSquare,
    required this.color,
    required this.boardSize,
    required this.flipped,
    required this.theme,
    required this.pieceStyle,
    required this.onSelect,
    required this.onCancel,
  });

  final String targetSquare;
  final ChessColorDto color;
  final double boardSize;
  final bool flipped;
  final StudioBoardTheme theme;
  final VectorPieceStyle pieceStyle;
  final ValueChanged<PieceKindDto> onSelect;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final squareSize = boardSize / 8.0;
    final GridCoord targetCoord = algebraicToGrid(targetSquare, flipped: flipped);
    final bool anchorTop = targetCoord.row <= 3;
    final double left = (targetCoord.col * squareSize).clamp(
      0.0,
      boardSize - squareSize,
    );
    final double height = squareSize * 4.0;
    final double top = anchorTop ? 0.0 : boardSize - height;
    final List<PieceKindDto> ordered = anchorTop
        ? kPromotionChoices
        : kPromotionChoices.reversed.toList();

    return Focus(
      autofocus: true,
      onKeyEvent: (FocusNode node, KeyEvent event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          onCancel();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.digit1 ||
            event.logicalKey == LogicalKeyboardKey.keyQ) {
          onSelect(PieceKindDto.queen);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.digit2 ||
            event.logicalKey == LogicalKeyboardKey.keyR) {
          onSelect(PieceKindDto.rook);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.digit3 ||
            event.logicalKey == LogicalKeyboardKey.keyB) {
          onSelect(PieceKindDto.bishop);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.digit4 ||
            event.logicalKey == LogicalKeyboardKey.keyN) {
          onSelect(PieceKindDto.knight);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              key: const ValueKey<String>('promotion_picker_backdrop'),
              behavior: HitTestBehavior.opaque,
              onTap: onCancel,
              child: const ColoredBox(color: Color(0x55000000)),
            ),
          ),
          Positioned(
            left: left,
            top: top,
            width: squareSize,
            height: height,
            child: Material(
              key: const ValueKey<String>('promotion_picker_modal'),
              elevation: 8,
              borderRadius: BorderRadius.circular(8),
              color: theme.panelSurface,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.previewBorder, width: 2),
                ),
                child: Column(
                  children: [
                    for (final PieceKindDto kind in ordered)
                      Expanded(
                        child: Semantics(
                          label: 'Promote to ${kind.name}',
                          button: true,
                          child: InkWell(
                            key: ValueKey<String>(
                              'promote_choice_${kind.name}',
                            ),
                            onTap: () => onSelect(kind),
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.all(squareSize * 0.08),
                                child: VectorPieceWidget(
                                  kind: kind,
                                  color: color,
                                  theme: theme,
                                  style: pieceStyle,
                                  size: squareSize * 0.84,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

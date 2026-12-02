import 'package:flutter/material.dart';

import '../board/board_coordinates.dart';
import '../board/board_theme.dart';
import '../board/vector_piece_painter.dart';
import '../bridge/bridge_models.dart';
import '../bridge/studio_bridge.dart';

/// Legal-enforced Position Editor (`ROADMAP.md` Subphase 3.2).
///
/// Contains ZERO chess legality logic in Dart: builds a candidate FEN from the
/// edited board squares and validates strictly against Rust `chess_core::parse_fen`
/// via [`StudioBridge.validatePositionFen`].
class PositionEditorDialog extends StatefulWidget {
  const PositionEditorDialog({
    super.key,
    required this.initialSnapshot,
    required this.theme,
    required this.pieceStyle,
    required this.bridge,
  });

  final BoardSnapshotDto initialSnapshot;
  final StudioBoardTheme theme;
  final VectorPieceStyle pieceStyle;
  final StudioBridge? bridge;

  @override
  State<PositionEditorDialog> createState() => _PositionEditorDialogState();
}

class _PositionEditorDialogState extends State<PositionEditorDialog> {
  // 64 squares indexed row-major from rank 8 (index 0..7 -> a8..h8) down to rank 1.
  late List<(ChessColorDto, PieceKindDto)?> _grid;
  late ChessColorDto _sideToMove;
  bool _wk = true;
  bool _wq = true;
  bool _bk = true;
  bool _bq = true;

  (ChessColorDto, PieceKindDto)? _brush;
  bool _eraseMode = false;

  BoardSnapshotDto? _validatedSnapshot;
  String? _validationError;
  bool _validating = false;

  @override
  void initState() {
    super.initState();
    _loadFromSnapshot(widget.initialSnapshot);
  }

  void _loadFromSnapshot(BoardSnapshotDto snap) {
    _grid = List<(ChessColorDto, PieceKindDto)?>.filled(64, null);
    for (final PlacedPieceDto p in snap.pieces) {
      final GridCoord c = algebraicToGrid(p.square, flipped: false);
      _grid[c.row * 8 + c.col] = (p.color, p.kind);
    }
    _sideToMove = snap.sideToMove;
    _wk = snap.castlingRights.contains('K');
    _wq = snap.castlingRights.contains('Q');
    _bk = snap.castlingRights.contains('k');
    _bq = snap.castlingRights.contains('q');
    _brush ??= (ChessColorDto.white, PieceKindDto.queen);
    _revalidate();
  }

  void _setEmptyKingsOnly() {
    setState(() {
      _grid = List<(ChessColorDto, PieceKindDto)?>.filled(64, null);
      _grid[0 * 8 + 4] = (ChessColorDto.black, PieceKindDto.king); // e8
      _grid[7 * 8 + 4] = (ChessColorDto.white, PieceKindDto.king); // e1
      _sideToMove = ChessColorDto.white;
      _wk = false;
      _wq = false;
      _bk = false;
      _bq = false;
    });
    _revalidate();
  }

  void _setStartingPosition() {
    setState(() {
      const List<PieceKindDto> backRank = <PieceKindDto>[
        PieceKindDto.rook,
        PieceKindDto.knight,
        PieceKindDto.bishop,
        PieceKindDto.queen,
        PieceKindDto.king,
        PieceKindDto.bishop,
        PieceKindDto.knight,
        PieceKindDto.rook,
      ];
      _grid = List<(ChessColorDto, PieceKindDto)?>.filled(64, null);
      for (var col = 0; col < 8; col++) {
        _grid[0 * 8 + col] = (ChessColorDto.black, backRank[col]);
        _grid[1 * 8 + col] = (ChessColorDto.black, PieceKindDto.pawn);
        _grid[6 * 8 + col] = (ChessColorDto.white, PieceKindDto.pawn);
        _grid[7 * 8 + col] = (ChessColorDto.white, backRank[col]);
      }
      _sideToMove = ChessColorDto.white;
      _wk = true;
      _wq = true;
      _bk = true;
      _bq = true;
    });
    _revalidate();
  }

  String _buildCandidateFen() {
    final StringBuffer placement = StringBuffer();
    for (var row = 0; row < 8; row++) {
      var emptyRun = 0;
      for (var col = 0; col < 8; col++) {
        final (ChessColorDto, PieceKindDto)? cell = _grid[row * 8 + col];
        if (cell == null) {
          emptyRun++;
        } else {
          if (emptyRun > 0) {
            placement.write(emptyRun);
            emptyRun = 0;
          }
          placement.write(_fenChar(cell.$1, cell.$2));
        }
      }
      if (emptyRun > 0) {
        placement.write(emptyRun);
      }
      if (row < 7) placement.write('/');
    }

    final String sideChar = _sideToMove == ChessColorDto.white ? 'w' : 'b';
    final StringBuffer castling = StringBuffer();
    if (_wk) castling.write('K');
    if (_wq) castling.write('Q');
    if (_bk) castling.write('k');
    if (_bq) castling.write('q');
    final String castlingField =
        castling.isEmpty ? '-' : castling.toString();

    return '$placement $sideChar $castlingField - 0 1';
  }

  static String _fenChar(ChessColorDto color, PieceKindDto kind) {
    final String lower = switch (kind) {
      PieceKindDto.pawn => 'p',
      PieceKindDto.knight => 'n',
      PieceKindDto.bishop => 'b',
      PieceKindDto.rook => 'r',
      PieceKindDto.queen => 'q',
      PieceKindDto.king => 'k',
    };
    return color == ChessColorDto.white ? lower.toUpperCase() : lower;
  }

  Future<void> _revalidate() async {
    final StudioBridge? bridge = widget.bridge;
    if (bridge == null) {
      setState(() {
        _validatedSnapshot = null;
        _validationError =
            'Authoritative Rust validator unavailable (bridge missing).';
      });
      return;
    }

    final String fen = _buildCandidateFen();
    setState(() {
      _validating = true;
    });
    try {
      final BoardSnapshotDto validated = await bridge.validatePositionFen(fen);
      if (!mounted) return;
      setState(() {
        _validatedSnapshot = validated;
        _validationError = null;
        _validating = false;
      });
    } on BridgeException catch (e) {
      if (!mounted) return;
      setState(() {
        _validatedSnapshot = null;
        _validationError = e.message;
        _validating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _validatedSnapshot = null;
        _validationError = e.toString();
        _validating = false;
      });
    }
  }

  void _onTapCell(int index) {
    setState(() {
      if (_eraseMode) {
        _grid[index] = null;
      } else if (_brush != null) {
        if (_grid[index] == _brush) {
          _grid[index] = null;
        } else {
          _grid[index] = _brush;
        }
      }
    });
    _revalidate();
  }

  @override
  Widget build(BuildContext context) {
    final StudioBoardTheme theme = widget.theme;
    final bool isValid = _validatedSnapshot != null && _validationError == null;

    return AlertDialog(
      key: const ValueKey<String>('position_editor_dialog'),
      backgroundColor: theme.panelSurface,
      title: Text(
        'Position Editor (FIDE Legality Enforced)',
        style: TextStyle(color: theme.panelText, fontSize: 16),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Validation banner backed strictly by Rust `chess_core::parse_fen`
              Container(
                key: const ValueKey<String>('position_editor_validation_badge'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: (isValid ? Colors.green : theme.checkRing).withValues(
                    alpha: 0.14,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isValid ? Colors.green : theme.checkRing,
                  ),
                ),
                child: Text(
                  _validating
                      ? 'Validating via chess_core...'
                      : (isValid
                          ? 'Valid FIDE Position'
                          : (_validationError ?? 'Invalid Position')),
                  style: TextStyle(
                    color: theme.panelText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // 8x8 editable grid (compact square footprint so controls fit cleanly)
              Center(
                child: SizedBox.square(
                  dimension: 248,
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 8,
                        ),
                    itemCount: 64,
                    itemBuilder: (BuildContext context, int index) {
                      final int row = index ~/ 8;
                      final int col = index % 8;
                      final String alg = gridToAlgebraic(
                        col,
                        row,
                        flipped: false,
                      );
                      final (ChessColorDto, PieceKindDto)? cell = _grid[index];
                      final bool light = isLightSquareGrid(col, row);
                      return GestureDetector(
                        key: ValueKey<String>('editor_sq_$alg'),
                        onTap: () => _onTapCell(index),
                        child: Container(
                          color: light ? theme.lightSquare : theme.darkSquare,
                          padding: const EdgeInsets.all(1.5),
                          child: cell == null
                              ? null
                              : VectorPieceWidget(
                                  kind: cell.$2,
                                  color: cell.$1,
                                  theme: theme,
                                  style: widget.pieceStyle,
                                  size: 26,
                                ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Palette: White & Black pieces + Erase
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: <Widget>[
                  for (final ChessColorDto color in ChessColorDto.values)
                    for (final PieceKindDto kind in PieceKindDto.values)
                      ChoiceChip(
                        key: ValueKey<String>(
                          'editor_brush_${color.name}_${kind.name}',
                        ),
                        label: VectorPieceWidget(
                          kind: kind,
                          color: color,
                          theme: theme,
                          style: widget.pieceStyle,
                          size: 20,
                        ),
                        selected: !_eraseMode && _brush == (color, kind),
                        onSelected: (_) {
                          setState(() {
                            _eraseMode = false;
                            _brush = (color, kind);
                          });
                        },
                      ),
                  ChoiceChip(
                    key: const ValueKey<String>('editor_brush_erase'),
                    label: const Text('Erase'),
                    selected: _eraseMode,
                    onSelected: (_) {
                      setState(() {
                        _eraseMode = true;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  ChoiceChip(
                    key: const ValueKey<String>('editor_side_white'),
                    label: const Text('White to move'),
                    selected: _sideToMove == ChessColorDto.white,
                    onSelected: (_) {
                      setState(() => _sideToMove = ChessColorDto.white);
                      _revalidate();
                    },
                  ),
                  ChoiceChip(
                    key: const ValueKey<String>('editor_side_black'),
                    label: const Text('Black to move'),
                    selected: _sideToMove == ChessColorDto.black,
                    onSelected: (_) {
                      setState(() => _sideToMove = ChessColorDto.black);
                      _revalidate();
                    },
                  ),
                  TextButton(
                    key: const ValueKey<String>('editor_clear_kings'),
                    onPressed: _setEmptyKingsOnly,
                    child: const Text('Kings Only'),
                  ),
                  TextButton(
                    key: const ValueKey<String>('editor_start_pos'),
                    onPressed: _setStartingPosition,
                    child: const Text('Reset Start'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const ValueKey<String>('editor_cancel_button'),
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey<String>('editor_apply_button'),
          onPressed: isValid
              ? () => Navigator.of(context).pop(_validatedSnapshot!.fen)
              : null,
          child: const Text('Apply Position'),
        ),
      ],
    );
  }
}

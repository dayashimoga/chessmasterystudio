/// Pure visual coordinate projection between algebraic squares (`"a1"`..`"h8"`)
/// and 8×8 UI grid indices (`col: 0..7`, `row: 0..7` where `row 0` is top).
///
/// Contains ZERO chess rules (`ENGINEERING_CONTRACT.md`).
library;

/// File letters in standard White-bottom orientation (`a`..`h`).
const List<String> kFilesWhiteBottom = <String>[
  'a',
  'b',
  'c',
  'd',
  'e',
  'f',
  'g',
  'h',
];

/// Rank digits in standard White-bottom orientation from top row (`8`..`1`).
const List<String> kRanksWhiteBottom = <String>[
  '8',
  '7',
  '6',
  '5',
  '4',
  '3',
  '2',
  '1',
];

/// Visual grid position (`col`: `0..7` left->right, `row`: `0..7` top->bottom).
class GridCoord {
  const GridCoord({required this.col, required this.row});

  final int col;
  final int row;
}

/// Converts an algebraic square (e.g. `"e4"`) to visual `(col, row)`.
GridCoord algebraicToGrid(String algebraic, {required bool flipped}) {
  final file = algebraic.codeUnitAt(0) - 97; // 'a' = 97 -> 0..7
  final rank = algebraic.codeUnitAt(1) - 49; // '1' = 49 -> 0..7
  if (!flipped) {
    return GridCoord(col: file, row: 7 - rank);
  }
  return GridCoord(col: 7 - file, row: rank);
}

/// Converts visual `(col, row)` back to algebraic square string (e.g. `"e4"`).
String gridToAlgebraic(int col, int row, {required bool flipped}) {
  final file = flipped ? 7 - col : col;
  final rank = flipped ? row : 7 - row;
  return '${String.fromCharCode(97 + file)}${String.fromCharCode(49 + rank)}';
}

/// Returns true if `(col, row)` is a light square on a standard chessboard.
/// (`a1` is dark, `h1` is light; invariant under 180-degree board flip).
bool isLightSquareGrid(int col, int row) {
  return (col + row).isEven;
}

/// Returns the file label (`"a"`..`"h"`) for visual `col` (`0..7`).
String fileLabelForColumn(int col, {required bool flipped}) {
  return flipped ? kFilesWhiteBottom[7 - col] : kFilesWhiteBottom[col];
}

/// Returns the rank label (`"8"`..`"1"`) for visual `row` (`0..7`).
String rankLabelForRow(int row, {required bool flipped}) {
  return flipped ? kRanksWhiteBottom[7 - row] : kRanksWhiteBottom[row];
}

//! Attack map generation and king-safety queries across arbitrary occupancies.

use crate::bitboard::{king_attacks, knight_attacks, Bitboard};
use crate::board::BoardState;
use crate::types::{Color, PieceKind, Square};

/// Returns the bitboard of squares attacked by a pawn of `color` on `sq`.
#[inline]
pub const fn pawn_attacks_from(color: Color, sq: Square) -> Bitboard {
    let bb = Bitboard::from_square(sq);
    match color {
        Color::White => Bitboard(bb.north_east().raw() | bb.north_west().raw()),
        Color::Black => Bitboard(bb.south_east().raw() | bb.south_west().raw()),
    }
}

/// Returns the combined attack bitboard for all `pawns` of `color`.
#[inline]
pub const fn all_pawn_attacks(pawns: Bitboard, color: Color) -> Bitboard {
    match color {
        Color::White => Bitboard(pawns.north_east().raw() | pawns.north_west().raw()),
        Color::Black => Bitboard(pawns.south_east().raw() | pawns.south_west().raw()),
    }
}

/// Computes orthogonal (Rook/Queen) sliding attacks from `sq` given `occupancy`.
pub fn rook_attacks(sq: Square, occupancy: Bitboard) -> Bitboard {
    ray_attacks(sq, occupancy, &[(1, 0), (-1, 0), (0, 1), (0, -1)])
}

/// Computes diagonal (Bishop/Queen) sliding attacks from `sq` given `occupancy`.
pub fn bishop_attacks(sq: Square, occupancy: Bitboard) -> Bitboard {
    ray_attacks(sq, occupancy, &[(1, 1), (1, -1), (-1, 1), (-1, -1)])
}

/// Computes Queen sliding attacks from `sq` given `occupancy`.
#[inline]
pub fn queen_attacks(sq: Square, occupancy: Bitboard) -> Bitboard {
    rook_attacks(sq, occupancy) | bishop_attacks(sq, occupancy)
}

fn ray_attacks(sq: Square, occupancy: Bitboard, dirs: &[(i8, i8)]) -> Bitboard {
    let mut attacks = 0u64;
    let start_f = sq.file() as i8;
    let start_r = sq.rank() as i8;

    for &(df, dr) in dirs {
        let mut f = start_f + df;
        let mut r = start_r + dr;
        while (0..8).contains(&f) && (0..8).contains(&r) {
            let bit = 1u64 << (((r as u8) << 3) | (f as u8));
            attacks |= bit;
            if (occupancy.raw() & bit) != 0 {
                break;
            }
            f += df;
            r += dr;
        }
    }

    Bitboard(attacks)
}

/// Returns true if `sq` is attacked by `attacker_color` given custom `occupancy`
/// and optional `captured_mask` (squares whose enemy pieces were removed, e.g. captures / EP).
pub fn is_square_attacked_after(
    board: &BoardState,
    sq: Square,
    attacker_color: Color,
    occupancy: Bitboard,
    removed_enemy_mask: Bitboard,
) -> bool {
    let live_mask = !removed_enemy_mask;

    // 1. Enemy pawns attacking `sq`: reverse pawn attack from `sq` using defender's color.
    let enemy_pawns = board.pieces(attacker_color, PieceKind::Pawn) & live_mask;
    if !(pawn_attacks_from(attacker_color.opponent(), sq) & enemy_pawns).is_empty() {
        return true;
    }

    // 2. Enemy knights
    let enemy_knights = board.pieces(attacker_color, PieceKind::Knight) & live_mask;
    if !(knight_attacks(sq) & enemy_knights).is_empty() {
        return true;
    }

    // 3. Enemy king
    let enemy_kings = board.pieces(attacker_color, PieceKind::King) & live_mask;
    if !(king_attacks(sq) & enemy_kings).is_empty() {
        return true;
    }

    // 4. Orthogonal sliders (Rook + Queen)
    let enemy_ortho = (board.pieces(attacker_color, PieceKind::Rook)
        | board.pieces(attacker_color, PieceKind::Queen))
        & live_mask;
    if !(rook_attacks(sq, occupancy) & enemy_ortho).is_empty() {
        return true;
    }

    // 5. Diagonal sliders (Bishop + Queen)
    let enemy_diag = (board.pieces(attacker_color, PieceKind::Bishop)
        | board.pieces(attacker_color, PieceKind::Queen))
        & live_mask;
    if !(bishop_attacks(sq, occupancy) & enemy_diag).is_empty() {
        return true;
    }

    false
}

/// Returns true if `color`'s king is attacked on the current `board`.
pub fn is_king_in_check(board: &BoardState, color: Color) -> bool {
    let Some(king_sq) = board.pieces(color, PieceKind::King).lsb() else {
        return false;
    };
    is_square_attacked_after(
        board,
        king_sq,
        color.opponent(),
        board.all_occupancy(),
        Bitboard::EMPTY,
    )
}

/// Returns all enemy squares currently giving check to `king_color`'s king.
pub fn checking_squares(board: &BoardState, king_color: Color) -> Vec<Square> {
    let Some(king_sq) = board.pieces(king_color, PieceKind::King).lsb() else {
        return Vec::new();
    };
    let attacker = king_color.opponent();
    let occ = board.all_occupancy();
    let mut checkers = Vec::new();

    let pawns = board.pieces(attacker, PieceKind::Pawn) & pawn_attacks_from(king_color, king_sq);
    checkers.extend(pawns.iter());

    let knights = board.pieces(attacker, PieceKind::Knight) & knight_attacks(king_sq);
    checkers.extend(knights.iter());

    let ortho = (board.pieces(attacker, PieceKind::Rook)
        | board.pieces(attacker, PieceKind::Queen))
        & rook_attacks(king_sq, occ);
    checkers.extend(ortho.iter());

    let diag = (board.pieces(attacker, PieceKind::Bishop)
        | board.pieces(attacker, PieceKind::Queen))
        & bishop_attacks(king_sq, occ);
    checkers.extend(diag.iter());

    checkers
}

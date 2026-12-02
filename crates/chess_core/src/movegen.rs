//! Complete FIDE legal move generation for all piece types, castling, and king safety.
//!
//! Integrates `crate::pawn` as the sole authoritative source for pawn moves.

use crate::attacks::{
    bishop_attacks, is_king_in_check, is_square_attacked_after, queen_attacks, rook_attacks,
};
use crate::bitboard::{king_attacks, knight_attacks, Bitboard};
use crate::board::{BoardState, LowLevelUndo};
use crate::pawn::{generate_legal_pawn_moves, PawnMoveKind};
use crate::types::{CastlingRights, Color, PieceKind, Square, StudioError};

/// Castling side for king moves.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CastleSide {
    /// Kingside castling (`O-O`).
    Kingside,
    /// Queenside castling (`O-O-O`).
    Queenside,
}

/// Complete FIDE-legal move representation.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LegalMove {
    /// Origin square.
    pub from: Square,
    /// Destination square.
    pub to: Square,
    /// Moving piece kind (prior to promotion).
    pub piece: PieceKind,
    /// Promotion target piece kind, if any.
    pub promotion: Option<PieceKind>,
    /// Square of captured piece, if any (distinct from `to` for en passant).
    pub capture_square: Option<Square>,
    /// En passant target square created by this move (only on pawn double push).
    pub created_ep_target: Option<Square>,
    /// Castling side if this move is a castling king move.
    pub castle: Option<CastleSide>,
}

impl LegalMove {
    /// Formats the move in UCI coordinate notation (e.g. `"e2e4"`, `"e7e8q"`, `"e1g1"`).
    pub fn to_uci(self) -> String {
        let mut s = String::with_capacity(5);
        s.push_str(&self.from.to_algebraic());
        s.push_str(&self.to.to_algebraic());
        if let Some(promo) = self.promotion {
            s.push(promo.fen_char(Color::Black));
        }
        s
    }
}

/// Square-indexed mask for revoking castling rights whenever a piece leaves or lands on a square.
const fn build_castling_mask() -> [u8; 64] {
    let mut mask = [0b1111u8; 64];
    // a1 = 0, e1 = 4, h1 = 7, a8 = 56, e8 = 60, h8 = 63
    mask[0] &= !CastlingRights::WHITE_QUEENSIDE;
    mask[4] &= !(CastlingRights::WHITE_KINGSIDE | CastlingRights::WHITE_QUEENSIDE);
    mask[7] &= !CastlingRights::WHITE_KINGSIDE;
    mask[56] &= !CastlingRights::BLACK_QUEENSIDE;
    mask[60] &= !(CastlingRights::BLACK_KINGSIDE | CastlingRights::BLACK_QUEENSIDE);
    mask[63] &= !CastlingRights::BLACK_KINGSIDE;
    mask
}

static CASTLING_REVOKE_MASK: [u8; 64] = build_castling_mask();

/// Computes updated castling rights after a move from `from` to `to`.
#[inline]
pub fn updated_castling_rights(
    current: CastlingRights,
    from: Square,
    to: Square,
) -> CastlingRights {
    let bits = current.bits()
        & CASTLING_REVOKE_MASK[from.index() as usize]
        & CASTLING_REVOKE_MASK[to.index() as usize];
    CastlingRights::from_bits(bits)
}

/// Returns the `(rook_from, rook_to)` squares for castling of `color` on `side`.
pub const fn castling_rook_squares(color: Color, side: CastleSide) -> (u8, u8) {
    match (color, side) {
        (Color::White, CastleSide::Kingside) => (7, 5), // h1 -> f1
        (Color::White, CastleSide::Queenside) => (0, 3), // a1 -> d1
        (Color::Black, CastleSide::Kingside) => (63, 61), // h8 -> f8
        (Color::Black, CastleSide::Queenside) => (56, 59), // a8 -> d8
    }
}

/// Generates all FIDE-legal moves for `board.side_to_move()`.
pub fn generate_legal_moves(board: &BoardState) -> Result<Vec<LegalMove>, StudioError> {
    let side = board.side_to_move();
    let king_sq =
        board
            .pieces(side, PieceKind::King)
            .lsb()
            .ok_or(StudioError::BoardInvariantViolation(
                "missing friendly king",
            ))?;

    let mut moves = Vec::with_capacity(48);

    // 1. Authoritative pawn moves
    for pm in generate_legal_pawn_moves(board)? {
        let created_ep_target = match pm.kind {
            PawnMoveKind::DoublePush { ep_target } => Some(ep_target),
            _ => None,
        };
        moves.push(LegalMove {
            from: pm.from,
            to: pm.to,
            piece: PieceKind::Pawn,
            promotion: pm.promotion(),
            capture_square: pm.capture_square(),
            created_ep_target,
            castle: None,
        });
    }

    let all_occ = board.all_occupancy();
    let friendly_occ = board.occupancy_of(side);
    let enemy_occ = board.occupancy_of(side.opponent());

    // 2. Knights
    for from in board.pieces(side, PieceKind::Knight) {
        let targets = knight_attacks(from) & !friendly_occ;
        push_non_king_moves(
            board,
            king_sq,
            side,
            from,
            PieceKind::Knight,
            targets,
            enemy_occ,
            &mut moves,
        );
    }

    // 3. Bishops
    for from in board.pieces(side, PieceKind::Bishop) {
        let targets = bishop_attacks(from, all_occ) & !friendly_occ;
        push_non_king_moves(
            board,
            king_sq,
            side,
            from,
            PieceKind::Bishop,
            targets,
            enemy_occ,
            &mut moves,
        );
    }

    // 4. Rooks
    for from in board.pieces(side, PieceKind::Rook) {
        let targets = rook_attacks(from, all_occ) & !friendly_occ;
        push_non_king_moves(
            board,
            king_sq,
            side,
            from,
            PieceKind::Rook,
            targets,
            enemy_occ,
            &mut moves,
        );
    }

    // 5. Queens
    for from in board.pieces(side, PieceKind::Queen) {
        let targets = queen_attacks(from, all_occ) & !friendly_occ;
        push_non_king_moves(
            board,
            king_sq,
            side,
            from,
            PieceKind::Queen,
            targets,
            enemy_occ,
            &mut moves,
        );
    }

    // 6. King normal moves (remove moving king from occupancy so slider rays behind it are tested!)
    let king_targets = king_attacks(king_sq) & !friendly_occ;
    let occ_without_king = all_occ & !Bitboard::from_square(king_sq);
    for to in king_targets {
        if is_enemy_king_on(board, to) {
            continue;
        }
        let is_cap = enemy_occ.contains(to);
        let cap_mask = if is_cap {
            Bitboard::from_square(to)
        } else {
            Bitboard::EMPTY
        };
        let occ_after = occ_without_king | Bitboard::from_square(to);
        if !is_square_attacked_after(board, to, side.opponent(), occ_after, cap_mask) {
            moves.push(LegalMove {
                from: king_sq,
                to,
                piece: PieceKind::King,
                promotion: None,
                capture_square: if is_cap { Some(to) } else { None },
                created_ep_target: None,
                castle: None,
            });
        }
    }

    // 7. Castling (only when King is on home square and not in check)
    generate_castling_moves(board, king_sq, side, all_occ, &mut moves)?;

    Ok(moves)
}

#[allow(clippy::too_many_arguments)]
fn push_non_king_moves(
    board: &BoardState,
    king_sq: Square,
    side: Color,
    from: Square,
    piece: PieceKind,
    targets: Bitboard,
    enemy_occ: Bitboard,
    out: &mut Vec<LegalMove>,
) {
    let from_bb = Bitboard::from_square(from);
    let all_occ = board.all_occupancy();
    for to in targets {
        if is_enemy_king_on(board, to) {
            continue;
        }
        let is_cap = enemy_occ.contains(to);
        let cap_bb = if is_cap {
            Bitboard::from_square(to)
        } else {
            Bitboard::EMPTY
        };
        let occ_after = (all_occ & !from_bb) | Bitboard::from_square(to);
        if !is_square_attacked_after(board, king_sq, side.opponent(), occ_after, cap_bb) {
            out.push(LegalMove {
                from,
                to,
                piece,
                promotion: None,
                capture_square: if is_cap { Some(to) } else { None },
                created_ep_target: None,
                castle: None,
            });
        }
    }
}

#[inline]
fn is_enemy_king_on(board: &BoardState, sq: Square) -> bool {
    matches!(board.piece_at(sq), Some(p) if p.kind == PieceKind::King)
}

fn generate_castling_moves(
    board: &BoardState,
    king_sq: Square,
    side: Color,
    all_occ: Bitboard,
    out: &mut Vec<LegalMove>,
) -> Result<(), StudioError> {
    let rights = board.castling_rights();
    let (expected_king_idx, ks_flag, qs_flag, ks_empty, ks_check, qs_empty, qs_check) = match side {
        Color::White => (
            4u8, // e1
            CastlingRights::WHITE_KINGSIDE,
            CastlingRights::WHITE_QUEENSIDE,
            [5u8, 6u8],      // f1, g1
            [5u8, 6u8],      // f1, g1
            [1u8, 2u8, 3u8], // b1, c1, d1
            [3u8, 2u8],      // d1, c1
        ),
        Color::Black => (
            60u8, // e8
            CastlingRights::BLACK_KINGSIDE,
            CastlingRights::BLACK_QUEENSIDE,
            [61u8, 62u8],       // f8, g8
            [61u8, 62u8],       // f8, g8
            [57u8, 58u8, 59u8], // b8, c8, d8
            [59u8, 58u8],       // d8, c8
        ),
    };

    if king_sq.index() != expected_king_idx {
        return Ok(());
    }
    if !(rights.has(ks_flag) || rights.has(qs_flag)) {
        return Ok(());
    }
    if is_king_in_check(board, side) {
        return Ok(());
    }

    let enemy = side.opponent();

    // Kingside castling
    if rights.has(ks_flag) {
        let (rook_from_idx, _) = castling_rook_squares(side, CastleSide::Kingside);
        let rook_from = Square::from_index(rook_from_idx)?;
        let rook_present = matches!(
            board.piece_at(rook_from),
            Some(p) if p.color == side && p.kind == PieceKind::Rook
        );
        if rook_present
            && !all_occ.contains(Square::from_index(ks_empty[0])?)
            && !all_occ.contains(Square::from_index(ks_empty[1])?)
        {
            let pass_sq = Square::from_index(ks_check[0])?;
            let land_sq = Square::from_index(ks_check[1])?;
            if !is_square_attacked_after(board, pass_sq, enemy, all_occ, Bitboard::EMPTY)
                && !is_square_attacked_after(board, land_sq, enemy, all_occ, Bitboard::EMPTY)
            {
                out.push(LegalMove {
                    from: king_sq,
                    to: land_sq,
                    piece: PieceKind::King,
                    promotion: None,
                    capture_square: None,
                    created_ep_target: None,
                    castle: Some(CastleSide::Kingside),
                });
            }
        }
    }

    // Queenside castling
    if rights.has(qs_flag) {
        let (rook_from_idx, _) = castling_rook_squares(side, CastleSide::Queenside);
        let rook_from = Square::from_index(rook_from_idx)?;
        let rook_present = matches!(
            board.piece_at(rook_from),
            Some(p) if p.color == side && p.kind == PieceKind::Rook
        );
        if rook_present
            && !all_occ.contains(Square::from_index(qs_empty[0])?)
            && !all_occ.contains(Square::from_index(qs_empty[1])?)
            && !all_occ.contains(Square::from_index(qs_empty[2])?)
        {
            let pass_sq = Square::from_index(qs_check[0])?;
            let land_sq = Square::from_index(qs_check[1])?;
            if !is_square_attacked_after(board, pass_sq, enemy, all_occ, Bitboard::EMPTY)
                && !is_square_attacked_after(board, land_sq, enemy, all_occ, Bitboard::EMPTY)
            {
                out.push(LegalMove {
                    from: king_sq,
                    to: land_sq,
                    piece: PieceKind::King,
                    promotion: None,
                    capture_square: None,
                    created_ep_target: None,
                    castle: Some(CastleSide::Queenside),
                });
            }
        }
    }

    Ok(())
}

/// Validates that `mv` is legal on `board`, executes it, and returns [`LowLevelUndo`].
pub fn apply_legal_move(
    board: &mut BoardState,
    mv: LegalMove,
) -> Result<LowLevelUndo, StudioError> {
    if !generate_legal_moves(board)?.contains(&mv) {
        return Err(StudioError::IllegalMove {
            from: mv.from,
            to: mv.to,
            promotion: mv.promotion,
        });
    }
    apply_validated_legal_move(board, mv)
}

fn apply_validated_legal_move(
    board: &mut BoardState,
    mv: LegalMove,
) -> Result<LowLevelUndo, StudioError> {
    let castling_rook = match mv.castle {
        Some(side) => {
            let (rf, rt) = castling_rook_squares(board.side_to_move(), side);
            Some((Square::from_index(rf)?, Square::from_index(rt)?))
        }
        None => None,
    };
    let new_castling = updated_castling_rights(board.castling_rights(), mv.from, mv.to);
    board.apply_validated_in_place(
        mv.from,
        mv.to,
        mv.promotion,
        mv.capture_square,
        castling_rook,
        new_castling,
        mv.created_ep_target,
        mv.piece == PieceKind::Pawn || mv.capture_square.is_some(),
    )
}

/// Computes Perft node count at `depth` from `board` (using depth-1 bulk counting).
pub fn perft(board: &mut BoardState, depth: u8) -> Result<u64, StudioError> {
    if depth == 0 {
        return Ok(1);
    }
    let moves = generate_legal_moves(board)?;
    if depth == 1 {
        return Ok(moves.len() as u64);
    }
    let mut total = 0u64;
    for mv in moves {
        let undo = apply_validated_legal_move(board, mv)?;
        total += perft(board, depth - 1)?;
        board.revert_validated_in_place(&undo)?;
    }
    Ok(total)
}

/// Computes Perft node count without depth-1 bulk counting (exercises `apply` + `revert` at every leaf).
pub fn perft_no_bulk(board: &mut BoardState, depth: u8) -> Result<u64, StudioError> {
    if depth == 0 {
        return Ok(1);
    }
    let moves = generate_legal_moves(board)?;
    let mut total = 0u64;
    for mv in moves {
        let undo = apply_validated_legal_move(board, mv)?;
        total += perft_no_bulk(board, depth - 1)?;
        board.revert_validated_in_place(&undo)?;
    }
    Ok(total)
}

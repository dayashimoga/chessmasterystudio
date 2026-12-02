//! Dedicated FIDE pawn mechanics module (`CHESS_RULES.md` §3.1).
//!
//! Handles single advances, home-rank double advances, blocked paths, diagonal
//! captures, promotions (`Q/R/B/N`), en passant (including horizontal rank-pin
//! and discovered-check edge cases), and legal king-safety verification.

use crate::attacks::is_square_attacked_after;
use crate::bitboard::Bitboard;
use crate::board::BoardState;
use crate::types::{Color, PieceKind, Square, StudioError};

/// Classification of a legal pawn move.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PawnMoveKind {
    /// Quiet single advance (no promotion).
    SinglePush,
    /// Quiet double advance from home rank (creates `ep_target`).
    DoublePush {
        /// En passant skip-over target square created by this double push.
        ep_target: Square,
    },
    /// Standard diagonal capture onto destination square (no promotion).
    Capture,
    /// En passant capture removing the enemy pawn on `captured_pawn_square`.
    EnPassant {
        /// Square of the captured enemy pawn (`!= to`).
        captured_pawn_square: Square,
    },
    /// Quiet single advance onto promotion rank.
    PushPromotion(PieceKind),
    /// Diagonal capture onto promotion rank.
    CapturePromotion(PieceKind),
}

/// A fully validated legal pawn move.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LegalPawnMove {
    /// Origin pawn square.
    pub from: Square,
    /// Destination square.
    pub to: Square,
    /// Pawn move variant.
    pub kind: PawnMoveKind,
}

impl LegalPawnMove {
    /// Returns the promotion piece kind, if this move promotes.
    #[inline]
    pub const fn promotion(&self) -> Option<PieceKind> {
        match self.kind {
            PawnMoveKind::PushPromotion(k) | PawnMoveKind::CapturePromotion(k) => Some(k),
            _ => None,
        }
    }

    /// Returns the square of the captured piece, if any (distinct from `to` for en passant).
    #[inline]
    pub const fn capture_square(&self) -> Option<Square> {
        match self.kind {
            PawnMoveKind::Capture | PawnMoveKind::CapturePromotion(_) => Some(self.to),
            PawnMoveKind::EnPassant {
                captured_pawn_square,
            } => Some(captured_pawn_square),
            _ => None,
        }
    }
}

const PROMOTION_KINDS: [PieceKind; 4] = [
    PieceKind::Queen,
    PieceKind::Rook,
    PieceKind::Bishop,
    PieceKind::Knight,
];

#[inline]
const fn home_rank(color: Color) -> u8 {
    match color {
        Color::White => 1,
        Color::Black => 6,
    }
}

#[inline]
const fn promotion_rank(color: Color) -> u8 {
    match color {
        Color::White => 7,
        Color::Black => 0,
    }
}

#[inline]
const fn ep_capture_landing_rank(color: Color) -> u8 {
    match color {
        Color::White => 5, // Rank 6
        Color::Black => 2, // Rank 3
    }
}

#[inline]
const fn ep_capturing_pawn_rank(color: Color) -> u8 {
    match color {
        Color::White => 4, // Rank 5
        Color::Black => 3, // Rank 4
    }
}

#[inline]
const fn forward_delta(color: Color) -> i8 {
    match color {
        Color::White => 8,
        Color::Black => -8,
    }
}

/// Generates all FIDE-legal pawn moves for `board.side_to_move()`.
///
/// Enforces pinned-piece restrictions, king-safety after the move, blocked
/// single/double pushes, mandatory promotion piece selection (`Q/R/B/N`), and
/// en passant horizontal-pin king-safety verification.
pub fn generate_legal_pawn_moves(board: &BoardState) -> Result<Vec<LegalPawnMove>, StudioError> {
    let side = board.side_to_move();
    let king_sq =
        board
            .pieces(side, PieceKind::King)
            .lsb()
            .ok_or(StudioError::BoardInvariantViolation(
                "missing friendly king",
            ))?;

    let pawns = board.pieces(side, PieceKind::Pawn);
    let all_occ = board.all_occupancy();
    let enemy_occ = board.occupancy_of(side.opponent());
    let delta = forward_delta(side);
    let promo_rank = promotion_rank(side);
    let start_rank = home_rank(side);

    let mut moves = Vec::new();

    for from in pawns {
        let rank = from.rank();
        // Pawns cannot exist on rank 1 or 8; guard cleanly if called on unverified custom board.
        if rank == 0 || rank == 7 {
            continue;
        }

        // 1. Single push (+8 for White, -8 for Black)
        let one_step_idx = (from.index() as i8 + delta) as u8;
        let one_step = Square::from_index(one_step_idx)?;
        if !all_occ.contains(one_step) {
            if one_step.rank() == promo_rank {
                if is_pawn_move_king_safe(board, king_sq, side, from, one_step, None) {
                    for promo in PROMOTION_KINDS {
                        moves.push(LegalPawnMove {
                            from,
                            to: one_step,
                            kind: PawnMoveKind::PushPromotion(promo),
                        });
                    }
                }
            } else {
                if is_pawn_move_king_safe(board, king_sq, side, from, one_step, None) {
                    moves.push(LegalPawnMove {
                        from,
                        to: one_step,
                        kind: PawnMoveKind::SinglePush,
                    });
                }

                // 2. Initial double push (only from home rank, both intermediate & destination empty)
                if rank == start_rank {
                    let two_step_idx = (one_step_idx as i8 + delta) as u8;
                    let two_step = Square::from_index(two_step_idx)?;
                    if !all_occ.contains(two_step)
                        && is_pawn_move_king_safe(board, king_sq, side, from, two_step, None)
                    {
                        moves.push(LegalPawnMove {
                            from,
                            to: two_step,
                            kind: PawnMoveKind::DoublePush {
                                ep_target: one_step,
                            },
                        });
                    }
                }
            }
        }

        // 3. Diagonal captures (west / east relative to board files, clamped against file wrap)
        let file = from.file();
        let target_rank = (rank as i8 + if side == Color::White { 1 } else { -1 }) as u8;
        for df in [-1i8, 1i8] {
            let target_file = file as i8 + df;
            if !(0..8).contains(&target_file) {
                continue;
            }
            let target_sq = Square::from_coords(target_file as u8, target_rank)?;
            if enemy_occ.contains(target_sq) {
                // Never capture an enemy king in valid chess states; guard defensively.
                if let Some(target_piece) = board.piece_at(target_sq) {
                    if target_piece.kind == PieceKind::King {
                        continue;
                    }
                }
                if is_pawn_move_king_safe(board, king_sq, side, from, target_sq, Some(target_sq)) {
                    if target_rank == promo_rank {
                        for promo in PROMOTION_KINDS {
                            moves.push(LegalPawnMove {
                                from,
                                to: target_sq,
                                kind: PawnMoveKind::CapturePromotion(promo),
                            });
                        }
                    } else {
                        moves.push(LegalPawnMove {
                            from,
                            to: target_sq,
                            kind: PawnMoveKind::Capture,
                        });
                    }
                }
            } else if let Some(ep_sq) = board.en_passant_target() {
                // 4. En passant capture: target square must match empty `ep_sq` on landing rank,
                //    and an enemy pawn must stand on `(ep_sq.file(), ep_capturing_pawn_rank)`.
                if target_sq == ep_sq
                    && !all_occ.contains(ep_sq)
                    && ep_sq.rank() == ep_capture_landing_rank(side)
                {
                    let captured_pawn_sq =
                        Square::from_coords(ep_sq.file(), ep_capturing_pawn_rank(side))?;
                    if let Some(victim) = board.piece_at(captured_pawn_sq) {
                        if victim.color == side.opponent()
                            && victim.kind == PieceKind::Pawn
                            && is_pawn_move_king_safe(
                                board,
                                king_sq,
                                side,
                                from,
                                ep_sq,
                                Some(captured_pawn_sq),
                            )
                        {
                            moves.push(LegalPawnMove {
                                from,
                                to: ep_sq,
                                kind: PawnMoveKind::EnPassant {
                                    captured_pawn_square: captured_pawn_sq,
                                },
                            });
                        }
                    }
                }
            }
        }
    }

    Ok(moves)
}

/// Validates a specific pawn move intent `(from, to, promotion)` against legal pawn moves.
pub fn validate_pawn_move(
    board: &BoardState,
    from: Square,
    to: Square,
    promotion: Option<PieceKind>,
) -> Result<LegalPawnMove, StudioError> {
    let legal = generate_legal_pawn_moves(board)?;
    if let Some(found) = legal
        .into_iter()
        .find(|m| m.from == from && m.to == to && m.promotion() == promotion)
    {
        return Ok(found);
    }

    if let Some(promo) = promotion {
        if !promo.is_valid_promotion_target() {
            return Err(StudioError::InvalidPromotionTarget(promo));
        }
    }

    Err(StudioError::IllegalPawnMove {
        from,
        to,
        promotion,
    })
}

/// Returns true if at least one legal en passant capture exists for `board.side_to_move()`.
///
/// Used for Polyglot / FIDE Article 9.2 repetition equivalence (`CHESS_RULES.md` §2).
pub fn has_legal_en_passant(board: &BoardState) -> Result<bool, StudioError> {
    if board.en_passant_target().is_none() {
        return Ok(false);
    }
    let legal = generate_legal_pawn_moves(board)?;
    Ok(legal
        .iter()
        .any(|m| matches!(m.kind, PawnMoveKind::EnPassant { .. })))
}

fn is_pawn_move_king_safe(
    board: &BoardState,
    king_sq: Square,
    side: Color,
    from: Square,
    to: Square,
    captured_sq: Option<Square>,
) -> bool {
    let from_bb = Bitboard::from_square(from);
    let to_bb = Bitboard::from_square(to);
    let cap_bb = captured_sq.map_or(Bitboard::EMPTY, Bitboard::from_square);

    // Removing BOTH `from` and `captured_sq` (crucial for horizontal EP pins!) and adding `to`.
    let occ_after = (board.all_occupancy() & !from_bb & !cap_bb) | to_bb;

    !is_square_attacked_after(board, king_sq, side.opponent(), occ_after, cap_bb)
}

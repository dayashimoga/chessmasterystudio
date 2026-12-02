//! Attack/defense maps, X-ray ray revelation, and Static Exchange Evaluation (SEE).

use chess_core::attacks::{bishop_attacks, rook_attacks};
use chess_core::{
    king_attacks, knight_attacks, pawn_attacks_from, Bitboard, BoardState, Color, PieceKind, Square,
};

use crate::types::{
    piece_material_cp, AnalysisColor, AnalysisPieceKind, AttackerRef, ExchangeBreakdown,
    SquareHeatmapCell,
};

const SEE_ORDER: [PieceKind; 6] = [
    PieceKind::Pawn,
    PieceKind::Knight,
    PieceKind::Bishop,
    PieceKind::Rook,
    PieceKind::Queen,
    PieceKind::King,
];

/// Returns all pieces of `attacker_color` directly attacking `target` given `occupancy`.
pub fn attackers_to_square(
    board: &BoardState,
    target: Square,
    attacker_color: Color,
    occupancy: Bitboard,
) -> Bitboard {
    let pawns = board.pieces(attacker_color, PieceKind::Pawn) & occupancy;
    let knights = board.pieces(attacker_color, PieceKind::Knight) & occupancy;
    let bishops = board.pieces(attacker_color, PieceKind::Bishop) & occupancy;
    let rooks = board.pieces(attacker_color, PieceKind::Rook) & occupancy;
    let queens = board.pieces(attacker_color, PieceKind::Queen) & occupancy;
    let kings = board.pieces(attacker_color, PieceKind::King) & occupancy;

    let pawn_hits = pawn_attacks_from(attacker_color.opponent(), target) & pawns;
    let knight_hits = knight_attacks(target) & knights;
    let king_hits = king_attacks(target) & kings;
    let diag_hits = bishop_attacks(target, occupancy) & (bishops | queens);
    let ortho_hits = rook_attacks(target, occupancy) & (rooks | queens);

    pawn_hits | knight_hits | diag_hits | ortho_hits | king_hits
}

/// Computes sorted attackers/defenders list (by piece value ascending) given initial occupancy.
fn collect_ordered_attackers(
    board: &BoardState,
    target: Square,
    color: Color,
    occupancy: Bitboard,
) -> Vec<AttackerRef> {
    let hits = attackers_to_square(board, target, color, occupancy);
    let mut out = Vec::new();
    for kind in SEE_ORDER {
        let bb = hits & board.pieces(color, kind);
        for sq in bb {
            out.push(AttackerRef {
                square: sq.to_algebraic(),
                color: AnalysisColor::from(color),
                kind: AnalysisPieceKind::from(kind),
            });
        }
    }
    out
}

/// Simulates exact alternating captures on `target_sq` with X-ray ray-revelation
/// (minimax SEE swap evaluation).
pub fn evaluate_square_exchange(
    board: &BoardState,
    target_sq: Square,
) -> Option<ExchangeBreakdown> {
    let victim = board.piece_at(target_sq)?;
    let attacker_color = victim.color.opponent();
    let initial_occ = board.all_occupancy();

    let direct_attackers = collect_ordered_attackers(board, target_sq, attacker_color, initial_occ);
    if direct_attackers.is_empty() {
        return None;
    }
    let direct_defenders = collect_ordered_attackers(board, target_sq, victim.color, initial_occ);

    let (first_sq, first_kind) =
        least_valuable_attacker(board, target_sq, attacker_color, initial_occ)?;

    if first_kind == PieceKind::King {
        let occ_after_king = initial_occ.without(first_sq);
        let counter =
            attackers_to_square(board, target_sq, attacker_color.opponent(), occ_after_king);
        let net = if counter.is_empty() {
            piece_material_cp(victim.kind)
        } else {
            0
        };
        return Some(ExchangeBreakdown {
            target_square: target_sq.to_algebraic(),
            target_color: AnalysisColor::from(victim.color),
            target_kind: AnalysisPieceKind::from(victim.kind),
            target_value_cp: piece_material_cp(victim.kind),
            attackers: direct_attackers,
            defenders: direct_defenders,
            net_capture_gain_cp: net,
        });
    }

    let mut gain: [i32; 32] = [0; 32];
    let mut depth = 0usize;
    let mut occ = initial_occ.without(first_sq);
    let mut side = victim.color;
    let mut on_square_val = piece_material_cp(first_kind);

    gain[0] = piece_material_cp(victim.kind);

    while depth + 1 < gain.len() {
        let Some((cap_sq, cap_kind)) = least_valuable_attacker(board, target_sq, side, occ) else {
            break;
        };

        // King cannot legally capture into a defended square; treat as illegal and stop.
        if cap_kind == PieceKind::King {
            let occ_after_king = occ.without(cap_sq);
            let counter = attackers_to_square(board, target_sq, side.opponent(), occ_after_king);
            if !counter.is_empty() {
                break;
            }
            depth += 1;
            gain[depth] = on_square_val - gain[depth - 1];
            break;
        }

        // Remove captured/capturer piece so hidden battery Rooks/Bishops/Queens appear behind!
        occ = occ.without(cap_sq);
        depth += 1;
        gain[depth] = on_square_val - gain[depth - 1];
        on_square_val = piece_material_cp(cap_kind);
        side = side.opponent();
    }

    // Minimax negamax unwind from deepest ply back to depth 0.
    while depth > 0 {
        gain[depth - 1] = -((-gain[depth - 1]).max(gain[depth]));
        depth -= 1;
    }

    Some(ExchangeBreakdown {
        target_square: target_sq.to_algebraic(),
        target_color: AnalysisColor::from(victim.color),
        target_kind: AnalysisPieceKind::from(victim.kind),
        target_value_cp: piece_material_cp(victim.kind),
        attackers: direct_attackers,
        defenders: direct_defenders,
        net_capture_gain_cp: gain[0],
    })
}

fn least_valuable_attacker(
    board: &BoardState,
    target: Square,
    side: Color,
    occupancy: Bitboard,
) -> Option<(Square, PieceKind)> {
    let hits = attackers_to_square(board, target, side, occupancy);
    for kind in SEE_ORDER {
        let bb = hits & board.pieces(side, kind);
        if let Some(sq) = bb.lsb() {
            return Some((sq, kind));
        }
    }
    None
}

/// Computes square-level heatmaps (`a1..h8`) and contested exchange breakdowns.
pub fn compute_heatmaps_and_exchanges(
    board: &BoardState,
) -> (Vec<SquareHeatmapCell>, Vec<ExchangeBreakdown>) {
    let occ = board.all_occupancy();
    let mut cells = Vec::with_capacity(64);
    let mut exchanges = Vec::new();

    for idx in 0..64u8 {
        let Ok(sq) = Square::from_index(idx) else {
            continue;
        };
        let w_att = attackers_to_square(board, sq, Color::White, occ).count() as u8;
        let b_att = attackers_to_square(board, sq, Color::Black, occ).count() as u8;
        let net = (w_att as i16 - b_att as i16).clamp(-127, 127) as i8;

        let mut vulnerability_score = 0u8;
        let mut see_gain_cp = 0i32;

        if let Some(ex) = evaluate_square_exchange(board, sq) {
            if ex.target_kind != AnalysisPieceKind::King {
                if ex.net_capture_gain_cp > 0 {
                    see_gain_cp = ex.net_capture_gain_cp;
                    vulnerability_score =
                        ((ex.net_capture_gain_cp * 100) / 900).clamp(20, 100) as u8;
                } else if ex.defenders.is_empty() && !ex.attackers.is_empty() {
                    vulnerability_score = 50;
                }
                exchanges.push(ex);
            }
        }

        cells.push(SquareHeatmapCell {
            square: sq.to_algebraic(),
            white_attackers: w_att,
            black_attackers: b_att,
            net_control: net,
            vulnerability_score,
            see_gain_cp,
        });
    }

    (cells, exchanges)
}

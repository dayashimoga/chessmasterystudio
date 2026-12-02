//! Pawn structure, outposts, weak squares, king safety, piece mobility,
//! and complete [`PositionXRayReport`] assembly.

use chess_core::{
    all_pawn_attacks, generate_legal_moves, king_attacks, parse_fen, to_fen, Bitboard, BoardState,
    Color, PieceKind, Square, StudioError,
};

use crate::heatmaps::{attackers_to_square, compute_heatmaps_and_exchanges};
use crate::motifs::{detect_forks, detect_hanging_pieces, detect_ray_motifs};
use crate::types::{
    piece_material_cp, AnalysisColor, AnalysisPieceKind, KingSafetyReport, PawnStructureReport,
    PieceMobilityItem, PositionXRayReport,
};

/// Computes deterministic structural & tactical Position X-Ray metrics from `board`.
pub fn analyze_board(board: &BoardState) -> Result<PositionXRayReport, StudioError> {
    let fen = to_fen(board);
    let side_to_move = AnalysisColor::from(board.side_to_move());

    let white_material_cp = sum_material_cp(board, Color::White);
    let black_material_cp = sum_material_cp(board, Color::Black);
    let material_balance_cp = white_material_cp - black_material_cp;

    let (squares, exchanges) = compute_heatmaps_and_exchanges(board);
    let hanging_pieces = detect_hanging_pieces(&exchanges);
    let (pins, skewers, discovered_attacks, batteries) = detect_ray_motifs(board);
    let forks = detect_forks(board);

    let white_pawn_structure = compute_pawn_structure(board, Color::White);
    let black_pawn_structure = compute_pawn_structure(board, Color::Black);
    let white_king_safety = compute_king_safety(board, Color::White);
    let black_king_safety = compute_king_safety(board, Color::Black);
    let (white_total_mobility, black_total_mobility, piece_mobility) =
        compute_piece_mobility(board)?;

    Ok(PositionXRayReport {
        fen,
        side_to_move,
        white_material_cp,
        black_material_cp,
        material_balance_cp,
        squares,
        exchanges,
        hanging_pieces,
        pins,
        forks,
        skewers,
        discovered_attacks,
        batteries,
        white_pawn_structure,
        black_pawn_structure,
        white_king_safety,
        black_king_safety,
        white_total_mobility,
        black_total_mobility,
        piece_mobility,
    })
}

/// Parses and validates `fen` strictly via `chess_core::parse_fen` before running [`analyze_board`].
pub fn analyze_fen(fen: &str) -> Result<PositionXRayReport, StudioError> {
    let board = parse_fen(fen)?;
    analyze_board(&board)
}

fn sum_material_cp(board: &BoardState, color: Color) -> i32 {
    let kinds = [
        PieceKind::Pawn,
        PieceKind::Knight,
        PieceKind::Bishop,
        PieceKind::Rook,
        PieceKind::Queen,
    ];
    let mut sum = 0i32;
    for kind in kinds {
        sum += (board.pieces(color, kind).count() as i32) * piece_material_cp(kind);
    }
    sum
}

/// Computes isolated, doubled, backward, passed pawns, islands, outposts, and weak squares.
pub fn compute_pawn_structure(board: &BoardState, color: Color) -> PawnStructureReport {
    let friendly = board.pieces(color, PieceKind::Pawn);
    let enemy = board.pieces(color.opponent(), PieceKind::Pawn);

    let mut isolated_pawns = Vec::new();
    let mut doubled_pawns = Vec::new();
    let mut backward_pawns = Vec::new();
    let mut passed_pawns = Vec::new();

    for sq in friendly {
        let f = sq.file();
        let r = sq.rank();
        let file_mask = Bitboard::file_mask(f);
        let adj_mask = adjacent_files_mask(f);

        // 1. Doubled
        if (friendly & file_mask).count() > 1 {
            doubled_pawns.push(sq.to_algebraic());
        }

        // 2. Isolated
        if (friendly & adj_mask).is_empty() {
            isolated_pawns.push(sq.to_algebraic());
        }

        // 3. Passed: no enemy pawns ahead on same or adjacent files
        let front_span = forward_ranks_mask(color, r) & (file_mask | adj_mask);
        if (enemy & front_span).is_empty() {
            passed_pawns.push(sq.to_algebraic());
        }

        // 4. Backward: no friendly pawn behind or adjacent-equal rank, and stop square attacked by enemy pawn
        let behind_adj = (friendly & adj_mask) & rear_or_equal_ranks_mask(color, r);
        let stop_rank = match color {
            Color::White => r + 1,
            Color::Black => r.saturating_sub(1),
        };
        let has_valid_stop = match color {
            Color::White => r < 7,
            Color::Black => r > 0,
        };
        if behind_adj.is_empty() && !(friendly & adj_mask).is_empty() && has_valid_stop {
            if let Ok(stop_sq) = Square::from_coords(f, stop_rank) {
                let enemy_pawn_ctrl = all_pawn_attacks(enemy, color.opponent());
                if enemy_pawn_ctrl.contains(stop_sq) {
                    backward_pawns.push(sq.to_algebraic());
                }
            }
        }
    }

    // Pawn islands: contiguous occupied file runs (`a..h`)
    let mut pawn_islands = 0u8;
    let mut in_island = false;
    for f in 0..8u8 {
        let has_pawn = !(friendly & Bitboard::file_mask(f)).is_empty();
        if has_pawn && !in_island {
            pawn_islands += 1;
        }
        in_island = has_pawn;
    }

    let friendly_pawn_ctrl = all_pawn_attacks(friendly, color);
    let mut outposts = Vec::new();
    let mut weak_squares = Vec::new();
    let occ = board.all_occupancy();

    for idx in 0..64u8 {
        let Ok(sq) = Square::from_index(idx) else {
            continue;
        };
        let f = sq.file();
        let r = sq.rank();
        let adj_mask = adjacent_files_mask(f);

        // Outpost: enemy camp ranks (White: 4..=5 = ranks 5-6; Black: 2..=3 = ranks 3-4),
        // supported by friendly pawn, unattackable by enemy pawns ahead on adjacent files.
        let is_outpost_rank = match color {
            Color::White => r == 3 || r == 4 || r == 5,
            Color::Black => r == 2 || r == 3 || r == 4,
        };
        let enemy_adj_ahead = enemy & adj_mask & forward_ranks_mask(color, r);
        if is_outpost_rank && friendly_pawn_ctrl.contains(sq) && enemy_adj_ahead.is_empty() {
            outposts.push(sq.to_algebraic());
        }

        // Weak square (hole): own half ranks (White 1..=3 = ranks 2-4; Black 4..=6 = ranks 5-7),
        // cannot be attacked by any friendly pawn behind/on same side, and attacked by opponent.
        let is_own_camp = match color {
            Color::White => (1..=3).contains(&r),
            Color::Black => (4..=6).contains(&r),
        };
        if is_own_camp {
            let friendly_rear_adj = friendly & adj_mask & strictly_rear_ranks_mask(color, r);
            if friendly_rear_adj.is_empty() {
                let opp_hits = attackers_to_square(board, sq, color.opponent(), occ).count();
                if opp_hits > 0 {
                    weak_squares.push(sq.to_algebraic());
                }
            }
        }
    }

    PawnStructureReport {
        isolated_pawns,
        doubled_pawns,
        backward_pawns,
        passed_pawns,
        pawn_islands,
        outposts,
        weak_squares,
    }
}

/// Computes factual king shelter metrics for one side.
pub fn compute_king_safety(board: &BoardState, color: Color) -> KingSafetyReport {
    let Some(king_sq) = board.pieces(color, PieceKind::King).lsb() else {
        return KingSafetyReport {
            king_square: "none".to_owned(),
            pawn_shield_count: 0,
            open_files_near_king: 0,
            attacker_zone_hits: 0,
            safety_score: 0,
        };
    };

    let friendly_pawns = board.pieces(color, PieceKind::Pawn);
    let all_pawns = friendly_pawns | board.pieces(color.opponent(), PieceKind::Pawn);
    let kf = king_sq.file();
    let kr = king_sq.rank();

    let shield_ranks = match color {
        Color::White => {
            let mut m = Bitboard::EMPTY;
            if kr + 1 < 8 {
                m = Bitboard(m.raw() | Bitboard::rank_mask(kr + 1).raw());
            }
            if kr + 2 < 8 {
                m = Bitboard(m.raw() | Bitboard::rank_mask(kr + 2).raw());
            }
            m
        }
        Color::Black => {
            let mut m = Bitboard::EMPTY;
            if kr >= 1 {
                m = Bitboard(m.raw() | Bitboard::rank_mask(kr - 1).raw());
            }
            if kr >= 2 {
                m = Bitboard(m.raw() | Bitboard::rank_mask(kr - 2).raw());
            }
            m
        }
    };

    let files_near = Bitboard::file_mask(kf) | adjacent_files_mask(kf);
    let pawn_shield_count = (friendly_pawns & files_near & shield_ranks).count().min(6) as u8;

    let mut open_files_near_king = 0u8;
    for f in [kf.checked_sub(1), Some(kf), (kf + 1 < 8).then_some(kf + 1)]
        .into_iter()
        .flatten()
    {
        if (all_pawns & Bitboard::file_mask(f)).is_empty() {
            open_files_near_king += 1;
        }
    }

    let zone = king_attacks(king_sq) | Bitboard::from_square(king_sq);
    let occ = board.all_occupancy();
    let mut attacker_zone_hits = 0u8;
    for sq in zone {
        attacker_zone_hits = attacker_zone_hits
            .saturating_add(attackers_to_square(board, sq, color.opponent(), occ).count() as u8);
    }

    let raw_score = 70i32 + (pawn_shield_count as i32 * 8)
        - (open_files_near_king as i32 * 14)
        - (attacker_zone_hits as i32 * 6);

    KingSafetyReport {
        king_square: king_sq.to_algebraic(),
        pawn_shield_count,
        open_files_near_king,
        attacker_zone_hits,
        safety_score: raw_score.clamp(0, 100) as u8,
    }
}

fn compute_piece_mobility(
    board: &BoardState,
) -> Result<(u16, u16, Vec<PieceMobilityItem>), StudioError> {
    let active_side = board.side_to_move();
    let active_moves = generate_legal_moves(board)?;

    // In valid FIDE positions, opponent king is never in check, allowing exact legal mobility counts.
    let mut opp_board = board.clone();
    opp_board.set_side_to_move(active_side.opponent());
    let opp_moves = generate_legal_moves(&opp_board).unwrap_or_default();

    let (white_moves, black_moves) = match active_side {
        Color::White => (&active_moves, &opp_moves),
        Color::Black => (&opp_moves, &active_moves),
    };

    let mut per_square = [0u8; 64];
    for mv in white_moves {
        let i = mv.from.index() as usize;
        per_square[i] = per_square[i].saturating_add(1);
    }
    for mv in black_moves {
        let i = mv.from.index() as usize;
        per_square[i] = per_square[i].saturating_add(1);
    }

    let mut items = Vec::new();
    for idx in 0..64u8 {
        let Ok(sq) = Square::from_index(idx) else {
            continue;
        };
        if let Some(piece) = board.piece_at(sq) {
            items.push(PieceMobilityItem {
                square: sq.to_algebraic(),
                color: AnalysisColor::from(piece.color),
                kind: AnalysisPieceKind::from(piece.kind),
                legal_moves: per_square[idx as usize],
            });
        }
    }

    Ok((white_moves.len() as u16, black_moves.len() as u16, items))
}

fn adjacent_files_mask(file: u8) -> Bitboard {
    let mut raw = 0u64;
    if file > 0 {
        raw |= Bitboard::file_mask(file - 1).raw();
    }
    if file < 7 {
        raw |= Bitboard::file_mask(file + 1).raw();
    }
    Bitboard(raw)
}

fn forward_ranks_mask(color: Color, rank: u8) -> Bitboard {
    let mut raw = 0u64;
    match color {
        Color::White => {
            for r in (rank + 1)..8 {
                raw |= Bitboard::rank_mask(r).raw();
            }
        }
        Color::Black => {
            for r in 0..rank {
                raw |= Bitboard::rank_mask(r).raw();
            }
        }
    }
    Bitboard(raw)
}

fn rear_or_equal_ranks_mask(color: Color, rank: u8) -> Bitboard {
    let mut raw = 0u64;
    match color {
        Color::White => {
            for r in 0..=rank {
                raw |= Bitboard::rank_mask(r).raw();
            }
        }
        Color::Black => {
            for r in rank..8 {
                raw |= Bitboard::rank_mask(r).raw();
            }
        }
    }
    Bitboard(raw)
}

fn strictly_rear_ranks_mask(color: Color, rank: u8) -> Bitboard {
    let mut raw = 0u64;
    match color {
        Color::White => {
            for r in 0..rank {
                raw |= Bitboard::rank_mask(r).raw();
            }
        }
        Color::Black => {
            for r in (rank + 1)..8 {
                raw |= Bitboard::rank_mask(r).raw();
            }
        }
    }
    Bitboard(raw)
}

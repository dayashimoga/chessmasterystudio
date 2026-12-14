//! Built-in deterministic chess sparring move selector (`Stage 12` / `Subphase 12.1.1`).
//!
//! Strictly separated from Stockfish UCI (`ADR-0002`, `ADR-0004`): provides immediate,
//! 100% FIDE-legal offline Play vs Computer responsiveness on Web/Desktop/Mobile when no
//! external Stockfish binary or WASM worker is attached, while reporting explicit
//! `"builtin_offline_sparring"` provenance (never claiming to be Stockfish).

use chess_core::{
    apply_legal_move, format_san, generate_legal_moves, is_king_in_check, parse_fen, BoardState,
    Color, LegalMove, PieceKind, Square,
};
use serde::{Deserialize, Serialize};

const CHECKMATE_SCORE_CP: i32 = 30_000;
const STALEMATE_SCORE_CP: i32 = 0;
const MAX_SEARCH_NODES: u32 = 4_000;

/// Request payload for selecting a move with the built-in offline sparring opponent.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BuiltinSparringRequest {
    /// Canonical FEN of the current position.
    pub fen: String,
    /// Calibrated difficulty (`beginner`, `casual`, `intermediate`, `club`, `expert`, `master`).
    #[serde(default = "default_difficulty")]
    pub difficulty: String,
    /// Preferred stylistic bias (`balanced`, `aggressive`, `solid`, `endgame_focused`, `adaptive`).
    #[serde(default = "default_style")]
    pub style: String,
    /// Deterministic tie-breaker seed so varied natural lines can occur cleanly across games.
    #[serde(default)]
    pub seed: u64,
}

fn default_difficulty() -> String {
    "intermediate".to_owned()
}

fn default_style() -> String {
    "balanced".to_owned()
}

/// Selected move and transparent provenance returned by the built-in Rust sparring engine.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BuiltinSparringMove {
    /// Origin algebraic square (e.g., `"d7"`).
    pub from: String,
    /// Destination algebraic square (e.g., `"d5"`).
    pub to: String,
    /// Optional promotion piece (`"q"`, `"r"`, `"b"`, `"n"`).
    pub promotion: Option<String>,
    /// Compact UCI notation (`"d7d5"` or `"e7e8q"`).
    pub uci: String,
    /// Standard Algebraic Notation verified by `chess_core::format_san`.
    pub san: String,
    /// Static/search evaluation in centipawns from White's perspective.
    pub eval_cp_white: i32,
    /// Search depth in plies executed by the built-in search.
    pub depth_plies: u8,
    /// Number of legal nodes evaluated.
    pub nodes_evaluated: u32,
    /// Explicit non-Stockfish provenance tag (`"builtin_offline_sparring"`).
    pub source_tag: String,
    /// User-visible honest label distinguishing this opponent from Stockfish UCI.
    pub honest_label: String,
    /// Concise instructional rationale explaining the tactical/positional aim of the move.
    pub reason: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum SparringTier {
    Beginner,
    Casual,
    Intermediate,
    Club,
    Expert,
    Master,
}

impl SparringTier {
    fn from_raw(raw: &str) -> Self {
        let lower = raw.trim().to_ascii_lowercase();
        if lower.contains("beginner") || lower.contains("700") || lower.contains("800") {
            Self::Beginner
        } else if lower.contains("casual") || lower.contains("1200") {
            Self::Casual
        } else if lower.contains("club") || lower.contains("1950") || lower.contains("1900") {
            Self::Club
        } else if lower.contains("expert") || lower.contains("2200") {
            Self::Expert
        } else if lower.contains("master") || lower.contains("2350") || lower.contains("full") {
            Self::Master
        } else {
            Self::Intermediate
        }
    }

    const fn depth_plies(self) -> u8 {
        match self {
            Self::Beginner | Self::Casual => 1,
            Self::Intermediate => 2,
            Self::Club | Self::Expert | Self::Master => 3,
        }
    }

    const fn variance_window_cp(self) -> i32 {
        match self {
            Self::Beginner => 95,
            Self::Casual => 45,
            Self::Intermediate => 18,
            Self::Club | Self::Expert | Self::Master => 0,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum SparringStyle {
    Balanced,
    Aggressive,
    Solid,
    EndgameFocused,
}

impl SparringStyle {
    fn from_raw(raw: &str) -> Self {
        let lower = raw.trim().to_ascii_lowercase();
        if lower.contains("aggress") {
            Self::Aggressive
        } else if lower.contains("solid") {
            Self::Solid
        } else if lower.contains("endgame") {
            Self::EndgameFocused
        } else {
            Self::Balanced
        }
    }
}

/// Evaluates all legal FIDE moves from `req.fen` via deterministic alpha-beta + capture quiescence.
pub fn select_builtin_sparring_move(
    req: &BuiltinSparringRequest,
) -> Result<BuiltinSparringMove, String> {
    let board = parse_fen(req.fen.trim()).map_err(|e| format!("Invalid FEN: {e:?}"))?;
    let mut legal =
        generate_legal_moves(&board).map_err(|e| format!("Legal move generation failed: {e:?}"))?;
    if legal.is_empty() {
        return Err("Position has no legal moves (checkmate or stalemate)".to_owned());
    }

    let tier = SparringTier::from_raw(&req.difficulty);
    let style = SparringStyle::from_raw(&req.style);
    let depth = tier.depth_plies();
    let stm = board.side_to_move();
    let total_non_pawn_material = count_non_pawn_material(&board);

    let ordered_snapshot = legal.clone();
    order_moves(&board, &mut legal, style);

    let mut nodes: u32 = 0;
    let mut candidates: Vec<(LegalMove, i32, String)> = Vec::with_capacity(legal.len());

    for &mv in &legal {
        let mut next = board.clone();
        if apply_legal_move(&mut next, mv).is_err() {
            continue;
        }
        nodes = nodes.saturating_add(1);
        let san = format_san(&board, mv, &next, &ordered_snapshot).unwrap_or_else(|_| mv.to_uci());

        let search_cp_stm = -negamax(
            &next,
            depth.saturating_sub(1),
            1,
            -CHECKMATE_SCORE_CP - 1_000,
            CHECKMATE_SCORE_CP + 1_000,
            &mut nodes,
        );
        let style_bias_stm = move_style_bonus(&board, &next, mv, total_non_pawn_material, style);
        let adjusted_stm = search_cp_stm.saturating_add(style_bias_stm);
        let white_cp = match stm {
            Color::White => adjusted_stm,
            Color::Black => -adjusted_stm,
        };
        candidates.push((mv, white_cp, san));
        if nodes >= MAX_SEARCH_NODES && candidates.len() >= 4 {
            break;
        }
    }

    if candidates.is_empty() {
        return Err("Unable to evaluate any legal candidate move".to_owned());
    }

    candidates.sort_by(|a, b| match stm {
        Color::White => b.1.cmp(&a.1).then_with(|| a.2.cmp(&b.2)),
        Color::Black => a.1.cmp(&b.1).then_with(|| a.2.cmp(&b.2)),
    });

    let best_white_cp = candidates[0].1;
    let window = tier.variance_window_cp();
    let selected_idx = if window > 0 && candidates.len() > 1 {
        let pool_len = candidates
            .iter()
            .take(4)
            .take_while(|c| (c.1 - best_white_cp).abs() <= window)
            .count()
            .max(1);
        let mix = req.seed ^ board.zobrist_hash() ^ u64::from(board.fullmove_number());
        ((mix >> 3) as usize) % pool_len
    } else {
        0
    };

    let (chosen_mv, eval_cp_white, chosen_san) = candidates[selected_idx].clone();
    let mut after = board.clone();
    let _ = apply_legal_move(&mut after, chosen_mv);
    let reason = explain_sparring_move(&board, &after, chosen_mv, style);

    Ok(BuiltinSparringMove {
        from: chosen_mv.from.to_algebraic(),
        to: chosen_mv.to.to_algebraic(),
        promotion: chosen_mv.promotion.map(|p| promo_char(p).to_string()),
        uci: chosen_mv.to_uci(),
        san: chosen_san,
        eval_cp_white,
        depth_plies: depth,
        nodes_evaluated: nodes,
        source_tag: "builtin_offline_sparring".to_owned(),
        honest_label: "Built-In Tactician (Offline — Not Stockfish)".to_owned(),
        reason,
    })
}

fn negamax(
    board: &BoardState,
    depth: u8,
    ply_from_root: i32,
    mut alpha: i32,
    beta: i32,
    nodes: &mut u32,
) -> i32 {
    if *nodes >= MAX_SEARCH_NODES {
        return evaluate_stm_cp(board);
    }

    let mut legal = match generate_legal_moves(board) {
        Ok(v) => v,
        Err(_) => return evaluate_stm_cp(board),
    };
    if legal.is_empty() {
        return if is_king_in_check(board, board.side_to_move()) {
            -CHECKMATE_SCORE_CP + ply_from_root
        } else {
            STALEMATE_SCORE_CP
        };
    }

    if depth == 0 {
        return quiescence(board, 2, alpha, beta, nodes);
    }

    order_moves(board, &mut legal, SparringStyle::Balanced);
    let mut best = -CHECKMATE_SCORE_CP - 500;
    for mv in legal {
        let mut next = board.clone();
        if apply_legal_move(&mut next, mv).is_err() {
            continue;
        }
        *nodes = nodes.saturating_add(1);
        let score = -negamax(
            &next,
            depth.saturating_sub(1),
            ply_from_root + 1,
            -beta,
            -alpha,
            nodes,
        );
        if score > best {
            best = score;
        }
        if score > alpha {
            alpha = score;
        }
        if alpha >= beta || *nodes >= MAX_SEARCH_NODES {
            break;
        }
    }
    best
}

pub(crate) fn quiescence(
    board: &BoardState,
    q_depth: u8,
    mut alpha: i32,
    beta: i32,
    nodes: &mut u32,
) -> i32 {
    let stand_pat = evaluate_stm_cp(board);
    if q_depth == 0 || *nodes >= MAX_SEARCH_NODES {
        return stand_pat;
    }
    if stand_pat >= beta {
        return beta;
    }
    if stand_pat > alpha {
        alpha = stand_pat;
    }

    let legal = match generate_legal_moves(board) {
        Ok(v) => v,
        Err(_) => return stand_pat,
    };
    let mut tactical: Vec<LegalMove> = legal
        .into_iter()
        .filter(|mv| board.piece_at(mv.to).is_some() || mv.promotion.is_some())
        .collect();
    order_moves(board, &mut tactical, SparringStyle::Aggressive);

    for mv in tactical {
        let mut next = board.clone();
        if apply_legal_move(&mut next, mv).is_err() {
            continue;
        }
        *nodes = nodes.saturating_add(1);
        let score = -quiescence(&next, q_depth.saturating_sub(1), -beta, -alpha, nodes);
        if score >= beta {
            return beta;
        }
        if score > alpha {
            alpha = score;
        }
        if *nodes >= MAX_SEARCH_NODES {
            break;
        }
    }
    alpha
}

fn order_moves(board: &BoardState, moves: &mut [LegalMove], style: SparringStyle) {
    moves.sort_by_key(|mv| {
        let mut score: i32 = 0;
        if let Some(victim) = board.piece_at(mv.to) {
            let attacker_val = board
                .piece_at(mv.from)
                .map_or(100, |p| piece_value_cp(p.kind));
            score += piece_value_cp(victim.kind) * 10 - attacker_val + 1_000;
        }
        if let Some(promo) = mv.promotion {
            score += piece_value_cp(promo) + 900;
        }
        if is_center_square(mv.to) {
            score += 45;
        } else if is_extended_center(mv.to) {
            score += 20;
        }
        if let Some(moved) = board.piece_at(mv.from) {
            if moved.kind == PieceKind::King && mv.from.file().abs_diff(mv.to.file()) == 2 {
                score += if style == SparringStyle::Solid {
                    120
                } else {
                    80
                };
            }
            if matches!(moved.kind, PieceKind::Knight | PieceKind::Bishop) {
                score += 18;
            }
        }
        -score
    });
}

pub(crate) fn move_style_bonus(
    before: &BoardState,
    after: &BoardState,
    mv: LegalMove,
    non_pawn_material: i32,
    style: SparringStyle,
) -> i32 {
    let mut bonus = 0;
    let moved = before.piece_at(mv.from);
    let is_castle = moved.is_some_and(|p| p.kind == PieceKind::King)
        && mv.from.file().abs_diff(mv.to.file()) == 2;
    let gives_check = is_king_in_check(after, after.side_to_move());
    let is_capture = before.piece_at(mv.to).is_some();

    if before.fullmove_number() <= 8 {
        if let Some(p) = moved {
            if matches!(p.kind, PieceKind::Knight | PieceKind::Bishop) {
                let start_rank = match p.color {
                    Color::White => 0,
                    Color::Black => 7,
                };
                if mv.from.rank() == start_rank && is_extended_center(mv.to) {
                    bonus += 16;
                    if mv.from.file() >= 5 {
                        // Prefer clearing kingside pieces early for kingside castling
                        bonus += 8;
                    }
                }
            } else if p.kind == PieceKind::Pawn && is_center_square(mv.to) {
                bonus += 20;
            } else if p.kind == PieceKind::Queen && before.fullmove_number() <= 4 && !is_capture {
                bonus -= 16;
            } else if p.kind == PieceKind::Rook && before.fullmove_number() <= 6 && !is_castle {
                bonus -= 12;
            }
        }
    }

    match style {
        SparringStyle::Aggressive => {
            if gives_check {
                bonus += 24;
            }
            if is_capture {
                bonus += 12;
            }
            if is_center_square(mv.to) {
                bonus += 10;
            }
        }
        SparringStyle::Solid => {
            if is_castle {
                bonus += 32;
            }
            if moved.is_some_and(|p| p.kind == PieceKind::Pawn) && is_center_square(mv.to) {
                bonus += 14;
            }
        }
        SparringStyle::EndgameFocused => {
            if non_pawn_material <= 2_600 && moved.is_some_and(|p| p.kind == PieceKind::King) {
                bonus += if is_extended_center(mv.to) { 26 } else { 8 };
            }
            if is_capture {
                bonus += 8;
            }
        }
        SparringStyle::Balanced => {
            if is_castle {
                bonus += 20;
            }
            if gives_check {
                bonus += 10;
            }
        }
    }

    bonus
}

fn evaluate_stm_cp(board: &BoardState) -> i32 {
    let white_cp = evaluate_white_cp(board);
    match board.side_to_move() {
        Color::White => white_cp,
        Color::Black => -white_cp,
    }
}

fn evaluate_white_cp(board: &BoardState) -> i32 {
    let mut score: i32 = 0;
    let non_pawn = count_non_pawn_material(board);
    let endgame = non_pawn <= 2_400;

    for idx in 0..64u8 {
        if let Ok(sq) = Square::from_index(idx) {
            if let Some(piece) = board.piece_at(sq) {
                let sign = match piece.color {
                    Color::White => 1,
                    Color::Black => -1,
                };
                let val = piece_value_cp(piece.kind);
                let pst = positional_bonus_cp(piece.kind, piece.color, sq, endgame);
                score += sign * (val + pst);
            }
        }
    }

    if board.pieces(Color::White, PieceKind::Bishop).count() >= 2 {
        score += 28;
    }
    if board.pieces(Color::Black, PieceKind::Bishop).count() >= 2 {
        score -= 28;
    }
    if is_king_in_check(board, Color::White) {
        score -= 22;
    }
    if is_king_in_check(board, Color::Black) {
        score += 22;
    }
    score
}

pub(crate) const fn piece_value_cp(kind: PieceKind) -> i32 {
    match kind {
        PieceKind::Pawn => 100,
        PieceKind::Knight => 315,
        PieceKind::Bishop => 330,
        PieceKind::Rook => 500,
        PieceKind::Queen => 900,
        PieceKind::King => 10_000,
    }
}

pub(crate) fn count_non_pawn_material(board: &BoardState) -> i32 {
    let mut total = 0;
    for color in [Color::White, Color::Black] {
        total += (board.pieces(color, PieceKind::Knight).count() as i32) * 315;
        total += (board.pieces(color, PieceKind::Bishop).count() as i32) * 330;
        total += (board.pieces(color, PieceKind::Rook).count() as i32) * 500;
        total += (board.pieces(color, PieceKind::Queen).count() as i32) * 900;
    }
    total
}

fn positional_bonus_cp(kind: PieceKind, color: Color, sq: Square, endgame: bool) -> i32 {
    let rel_rank = match color {
        Color::White => sq.rank() as i32,
        Color::Black => 7 - (sq.rank() as i32),
    };
    let file_dist_center = ((sq.file() as i32) * 2 - 7).abs();
    let center_bonus = 7 - file_dist_center;

    match kind {
        PieceKind::Pawn => {
            let mut b = center_bonus * 3;
            if is_center_square(sq) {
                b += 20;
            }
            if rel_rank >= 4 {
                b += (rel_rank - 3) * 12;
            }
            b
        }
        PieceKind::Knight => {
            let rank_bonus = if (2..=5).contains(&rel_rank) { 14 } else { -6 };
            center_bonus * 5 + rank_bonus
        }
        PieceKind::Bishop => center_bonus * 3 + if rel_rank >= 1 { 8 } else { -4 },
        PieceKind::Rook => {
            let seventh = if rel_rank == 6 { 18 } else { 0 };
            (center_bonus / 2) * 2 + seventh
        }
        PieceKind::Queen => center_bonus * 2,
        PieceKind::King => {
            if endgame {
                let rank_center = 7 - ((rel_rank * 2 - 7).abs());
                (center_bonus + rank_center) * 4
            } else if rel_rank == 0 && (sq.file() == 1 || sq.file() == 2 || sq.file() == 6) {
                26
            } else {
                -rel_rank * 10
            }
        }
    }
}

pub(crate) const fn is_center_square(sq: Square) -> bool {
    matches!(sq.file(), 3 | 4) && matches!(sq.rank(), 3 | 4)
}

pub(crate) const fn is_extended_center(sq: Square) -> bool {
    matches!(sq.file(), 2..=5) && matches!(sq.rank(), 2..=5)
}

const fn promo_char(kind: PieceKind) -> char {
    match kind {
        PieceKind::Queen => 'q',
        PieceKind::Rook => 'r',
        PieceKind::Bishop => 'b',
        PieceKind::Knight => 'n',
        PieceKind::Pawn | PieceKind::King => 'q',
    }
}

fn explain_sparring_move(
    before: &BoardState,
    after: &BoardState,
    mv: LegalMove,
    style: SparringStyle,
) -> String {
    if is_king_in_check(after, after.side_to_move()) {
        return "Delivers check to seize tempo and restrict the king.".to_owned();
    }
    if mv.promotion.is_some() {
        return "Promotes pawn to convert material advantage.".to_owned();
    }
    if let Some(moved) = before.piece_at(mv.from) {
        if moved.kind == PieceKind::King && mv.from.file().abs_diff(mv.to.file()) == 2 {
            return "Castles king to safety and connects the rooks.".to_owned();
        }
        if let Some(victim) = before.piece_at(mv.to) {
            return format!(
                "Captures {:?} on {} cleanly.",
                victim.kind,
                mv.to.to_algebraic()
            );
        }
        if is_center_square(mv.to) {
            return "Contests the classical center squares.".to_owned();
        }
        if matches!(moved.kind, PieceKind::Knight | PieceKind::Bishop) {
            return format!(
                "Develops minor piece toward active square {}.",
                mv.to.to_algebraic()
            );
        }
    }
    match style {
        SparringStyle::Aggressive => "Increases piece activity and attacking pressure.".to_owned(),
        SparringStyle::Solid => "Consolidates pawn structure and king safety.".to_owned(),
        SparringStyle::EndgameFocused => "Improves piece coordination for the endgame.".to_owned(),
        SparringStyle::Balanced => "Maintains balanced piece harmony and king safety.".to_owned(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn responds_legally_after_1_d4_with_honest_provenance() {
        let req = BuiltinSparringRequest {
            fen: "rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b KQkq - 0 1".to_owned(),
            difficulty: "intermediate".to_owned(),
            style: "balanced".to_owned(),
            seed: 42,
        };
        let reply = select_builtin_sparring_move(&req);
        assert!(reply.is_ok(), "sparring failed: {reply:?}");
        if let Ok(mv) = reply {
            assert_eq!(mv.source_tag, "builtin_offline_sparring");
            assert!(mv.honest_label.contains("Not Stockfish"));
            assert!(!mv.san.is_empty());
            assert!(mv.nodes_evaluated > 0);
            assert!(
                matches!(mv.uci.as_str(), "d7d5" | "g8f6" | "e7e6" | "c7c5" | "b8c6"),
                "expected principled reply to 1.d4, got {} ({})",
                mv.uci,
                mv.san
            );
        }
    }

    #[test]
    fn finds_mate_in_one_and_rejects_bad_fen() {
        let mate_req = BuiltinSparringRequest {
            fen: "r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4".to_owned(),
            difficulty: "club".to_owned(),
            style: "aggressive".to_owned(),
            seed: 1,
        };
        let res = select_builtin_sparring_move(&mate_req);
        assert!(res.is_ok());
        if let Ok(mv) = res {
            assert_eq!(mv.san, "Qxf7#");
            assert_eq!(mv.uci, "h5f7");
            assert!(mv.eval_cp_white >= 20_000);
        }

        let bad = select_builtin_sparring_move(&BuiltinSparringRequest {
            fen: "not-a-fen".to_owned(),
            difficulty: "beginner".to_owned(),
            style: "solid".to_owned(),
            seed: 0,
        });
        assert!(bad.is_err());
    }
}

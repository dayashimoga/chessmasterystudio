//! Authoritative Visualization, Blindfold Chess, Knight-Tour & Memory Lab
//! engines backed by `chess_core` (`REQUIREMENTS.md` §FR-05, `CURRICULUM.md`).

use std::collections::{BTreeMap, BTreeSet, VecDeque};

use chess_core::{knight_attacks, parse_fen, Color, GameSession, MoveIntent, PieceKind, Square};
use serde::{Deserialize, Serialize};

/// Single coordinate & square-color vision drill prompt (`a1`..`h8`).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CoordinateDrillPrompt {
    /// Target algebraic square (`e4`, `f7`, ...).
    pub square: String,
    /// True when light-colored per `chess_core::Square::is_light`.
    pub is_light: bool,
}

/// Progressive Knight-Path / Knight-Tour navigation puzzle.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct KnightPathChallenge {
    /// Stable puzzle ID.
    pub id: String,
    /// Display title.
    pub title: String,
    /// Difficulty tier (`"beginner" | "intermediate" | "advanced"`).
    pub difficulty: String,
    /// Starting knight square.
    pub start_square: String,
    /// Destination square.
    pub target_square: String,
    /// Squares occupied/blocked that the knight cannot land on.
    pub blocked_squares: Vec<String>,
    /// Exact BFS shortest hop count via `chess_core::knight_attacks`.
    pub optimal_hops: usize,
}

/// Server-validated step outcome for a single submitted Knight hop.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct KnightHopCheckResult {
    /// Whether the hop is a legal non-blocked `chess_core::knight_attacks` jump.
    pub legal: bool,
    /// Whether `next_square == target_square` cleanly.
    pub arrived: bool,
    /// Remaining BFS shortest hops from the knight's position after this check.
    pub remaining_optimal_hops: Option<usize>,
    /// Concise feedback message.
    pub reason: String,
}

/// Piece placement descriptor used by Memory Recall challenges & grading.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MemoryPiecePlacement {
    /// Algebraic square (`a1`..`h8`).
    pub square: String,
    /// `"white"` or `"black"`.
    pub color: String,
    /// `"king" | "queen" | "rook" | "bishop" | "knight" | "pawn"`.
    pub kind: String,
}

/// Progressive Position-Reconstruction Memory Recall puzzle.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MemoryPuzzleSpec {
    /// Stable puzzle ID.
    pub id: String,
    /// Display title.
    pub title: String,
    /// Difficulty label.
    pub difficulty: String,
    /// Suggested study window before hiding pieces (seconds).
    pub peek_seconds: u8,
    /// Canonical FEN from `chess_core`.
    pub fen: String,
    /// Target pieces extracted from `chess_core::parse_fen`.
    pub target_pieces: Vec<MemoryPiecePlacement>,
}

/// Authoritative grade comparing a learner's blindfold reconstruction to `target_fen`.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MemoryGradeReport {
    /// Number of pieces in `target_fen`.
    pub total_target_pieces: usize,
    /// Exact `(square, color, kind)` matches.
    pub exact_matches: usize,
    /// Squares in `target_fen` missing from submission.
    pub missing_squares: Vec<String>,
    /// Squares where the learner placed the wrong color or piece kind.
    pub wrong_piece_squares: Vec<String>,
    /// Squares where the learner placed an extra piece absent in `target_fen`.
    pub extra_squares: Vec<String>,
    /// Reconstruction accuracy percentage (`0.0..=100.0`).
    pub accuracy_pct: f64,
    /// True iff `exact_matches == total_target_pieces` with zero extra/wrong pieces.
    pub perfect: bool,
    /// Factual grade summary.
    pub summary: String,
}

/// Authoritative Blindfold Move-Sequence Visualization drill verified by `chess_core`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BlindfoldLineChallenge {
    /// Stable drill ID.
    pub id: String,
    /// Title.
    pub title: String,
    /// Difficulty tier.
    pub difficulty: String,
    /// Starting FEN before blindfold calculation.
    pub start_fen: String,
    /// Mental sequence in authoritative SAN.
    pub sequence_san: Vec<String>,
    /// Same sequence in UCI.
    pub sequence_uci: Vec<String>,
    /// Verification prompt shown after mentally visualizing the sequence.
    pub prompt: String,
    /// Expected destination square of the final move (`a1`..`h8`).
    pub expected_final_square: String,
    /// Canonical post-sequence FEN compiled by `chess_core`.
    pub final_fen: String,
}

/// Complete built-in bundle for Visualization & Blindfold Labs.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct VisualizationLabsBundle {
    /// Progressive coordinate + square-color prompts.
    pub coordinate_prompts: Vec<CoordinateDrillPrompt>,
    /// Progressive Knight-Path puzzles.
    pub knight_challenges: Vec<KnightPathChallenge>,
    /// Progressive Memory Recall puzzles.
    pub memory_puzzles: Vec<MemoryPuzzleSpec>,
    /// Blindfold move-sequence visualization drills.
    pub blindfold_challenges: Vec<BlindfoldLineChallenge>,
}

fn color_wire(c: Color) -> String {
    match c {
        Color::White => "white".to_owned(),
        Color::Black => "black".to_owned(),
    }
}

fn kind_wire(k: PieceKind) -> String {
    match k {
        PieceKind::King => "king".to_owned(),
        PieceKind::Queen => "queen".to_owned(),
        PieceKind::Rook => "rook".to_owned(),
        PieceKind::Bishop => "bishop".to_owned(),
        PieceKind::Knight => "knight".to_owned(),
        PieceKind::Pawn => "pawn".to_owned(),
    }
}

fn parse_color_wire(s: &str) -> Result<Color, String> {
    match s.trim().to_ascii_lowercase().as_str() {
        "white" | "w" => Ok(Color::White),
        "black" | "b" => Ok(Color::Black),
        other => Err(format!("invalid piece color '{other}'")),
    }
}

fn parse_kind_wire(s: &str) -> Result<PieceKind, String> {
    match s.trim().to_ascii_lowercase().as_str() {
        "king" | "k" => Ok(PieceKind::King),
        "queen" | "q" => Ok(PieceKind::Queen),
        "rook" | "r" => Ok(PieceKind::Rook),
        "bishop" | "b" => Ok(PieceKind::Bishop),
        "knight" | "n" => Ok(PieceKind::Knight),
        "pawn" | "p" => Ok(PieceKind::Pawn),
        other => Err(format!("invalid piece kind '{other}'")),
    }
}

fn parse_uci_intent(epoch: u64, uci: &str) -> Result<MoveIntent, String> {
    let trimmed = uci.trim();
    if trimmed.len() != 4 && trimmed.len() != 5 {
        return Err(format!("invalid UCI move length '{uci}'"));
    }
    if !trimmed.is_ascii() {
        return Err(format!("non-ASCII UCI move '{uci}'"));
    }
    let from = Square::from_algebraic(&trimmed[0..2])
        .map_err(|e| format!("bad origin square in '{uci}': {e:?}"))?;
    let to = Square::from_algebraic(&trimmed[2..4])
        .map_err(|e| format!("bad dest square in '{uci}': {e:?}"))?;
    let promotion = if trimmed.len() == 5 {
        Some(match &trimmed[4..5] {
            "q" | "Q" => PieceKind::Queen,
            "r" | "R" => PieceKind::Rook,
            "b" | "B" => PieceKind::Bishop,
            "n" | "N" => PieceKind::Knight,
            other => return Err(format!("bad promotion char '{other}'")),
        })
    } else {
        None
    };
    Ok(MoveIntent {
        expected_epoch: epoch,
        from,
        to,
        promotion,
    })
}

/// Computes exact shortest Knight hops from `start` to `target` avoiding `blocked`,
/// using authoritative `chess_core::knight_attacks`.
pub fn compute_knight_shortest_hops(
    start: Square,
    target: Square,
    blocked: &BTreeSet<Square>,
) -> Option<usize> {
    if blocked.contains(&start) || blocked.contains(&target) {
        return None;
    }
    if start == target {
        return Some(0);
    }

    let mut visited = [false; 64];
    let mut queue: VecDeque<(Square, usize)> = VecDeque::new();
    visited[usize::from(start.index())] = true;
    queue.push_back((start, 0));

    while let Some((sq, dist)) = queue.pop_front() {
        let mut mask = knight_attacks(sq).raw();
        while mask != 0 {
            let idx = mask.trailing_zeros() as u8;
            mask &= mask - 1;
            let Ok(next_sq) = Square::from_index(idx) else {
                continue;
            };
            if blocked.contains(&next_sq) {
                continue;
            }
            if next_sq == target {
                return Some(dist + 1);
            }
            let vis_idx = usize::from(next_sq.index());
            if !visited[vis_idx] {
                visited[vis_idx] = true;
                queue.push_back((next_sq, dist + 1));
            }
        }
    }
    None
}

/// Validates a submitted Knight move step against `chess_core::knight_attacks` and blocked squares.
pub fn check_knight_hop(
    current_square: &str,
    next_square: &str,
    target_square: &str,
    blocked_squares: &[String],
) -> Result<KnightHopCheckResult, String> {
    let cur = Square::from_algebraic(current_square.trim())
        .map_err(|e| format!("invalid current_square '{current_square}': {e:?}"))?;
    let next = Square::from_algebraic(next_square.trim())
        .map_err(|e| format!("invalid next_square '{next_square}': {e:?}"))?;
    let target = Square::from_algebraic(target_square.trim())
        .map_err(|e| format!("invalid target_square '{target_square}': {e:?}"))?;

    let mut blocked = BTreeSet::new();
    for raw in blocked_squares {
        let sq = Square::from_algebraic(raw.trim())
            .map_err(|e| format!("invalid blocked square '{raw}': {e:?}"))?;
        blocked.insert(sq);
    }

    if blocked.contains(&next) {
        return Ok(KnightHopCheckResult {
            legal: false,
            arrived: false,
            remaining_optimal_hops: compute_knight_shortest_hops(cur, target, &blocked),
            reason: format!(
                "{} is blocked; find an open Knight jump.",
                next.to_algebraic()
            ),
        });
    }

    if !knight_attacks(cur).contains(next) {
        return Ok(KnightHopCheckResult {
            legal: false,
            arrived: false,
            remaining_optimal_hops: compute_knight_shortest_hops(cur, target, &blocked),
            reason: format!(
                "Knights move in an L-shape (2x1); {} -> {} is illegal.",
                cur.to_algebraic(),
                next.to_algebraic()
            ),
        });
    }

    let arrived = next == target;
    let remaining = compute_knight_shortest_hops(next, target, &blocked);
    let reason = if arrived {
        format!("Reached target square {} cleanly!", target.to_algebraic())
    } else if let Some(hops) = remaining {
        format!(
            "Legal Knight jump {} -> {} ({hops} optimal hop(s) remaining).",
            cur.to_algebraic(),
            next.to_algebraic()
        )
    } else {
        format!(
            "Legal Knight jump {} -> {}, though target is cut off from here.",
            cur.to_algebraic(),
            next.to_algebraic()
        )
    };

    Ok(KnightHopCheckResult {
        legal: true,
        arrived,
        remaining_optimal_hops: remaining,
        reason,
    })
}

/// Checks whether a coordinate's light/dark square color matches `chess_core::Square::is_light`.
pub fn check_square_color(square: &str, guessed_light: bool) -> Result<bool, String> {
    let sq = Square::from_algebraic(square.trim())
        .map_err(|e| format!("invalid square '{square}': {e:?}"))?;
    Ok(sq.is_light() == guessed_light)
}

/// Grades a learner's blindfold board reconstruction strictly against canonical `target_fen`.
pub fn grade_memory_reconstruction(
    target_fen: &str,
    submitted: &[MemoryPiecePlacement],
) -> Result<MemoryGradeReport, String> {
    let board = parse_fen(target_fen).map_err(|e| format!("invalid target_fen: {e:?}"))?;
    let snap = board.to_snapshot(0);

    let mut expected: BTreeMap<String, (Color, PieceKind)> = BTreeMap::new();
    for piece in &snap.pieces {
        expected.insert(piece.square.to_algebraic(), (piece.color, piece.kind));
    }

    let mut actual: BTreeMap<String, (Color, PieceKind)> = BTreeMap::new();
    for item in submitted {
        let sq = Square::from_algebraic(item.square.trim())
            .map_err(|e| format!("invalid submitted square '{}': {e:?}", item.square))?;
        let color = parse_color_wire(&item.color)?;
        let kind = parse_kind_wire(&item.kind)?;
        actual.insert(sq.to_algebraic(), (color, kind));
    }

    let total_target_pieces = expected.len();
    let mut exact_matches = 0usize;
    let mut missing_squares = Vec::new();
    let mut wrong_piece_squares = Vec::new();
    let mut extra_squares = Vec::new();

    for (sq, exp_piece) in &expected {
        match actual.get(sq) {
            Some(act_piece) if act_piece == exp_piece => exact_matches += 1,
            Some(_) => wrong_piece_squares.push(sq.clone()),
            None => missing_squares.push(sq.clone()),
        }
    }
    for sq in actual.keys() {
        if !expected.contains_key(sq) {
            extra_squares.push(sq.clone());
        }
    }

    let penalty = wrong_piece_squares.len() + extra_squares.len();
    let raw_score = if total_target_pieces == 0 {
        if extra_squares.is_empty() {
            100.0
        } else {
            0.0
        }
    } else {
        let weighted = (exact_matches as f64) - 0.5 * (penalty as f64);
        ((weighted.max(0.0) / (total_target_pieces as f64)) * 100.0).clamp(0.0, 100.0)
    };
    let accuracy_pct = (raw_score * 10.0).round() / 10.0;
    let perfect = exact_matches == total_target_pieces
        && wrong_piece_squares.is_empty()
        && extra_squares.is_empty();

    let summary = if perfect {
        format!("Perfect recall! All {total_target_pieces}/{total_target_pieces} pieces placed accurately.")
    } else {
        format!(
            "Recalled {exact_matches}/{total_target_pieces} exact pieces ({accuracy_pct:.1}%): {} missing, {} wrong piece, {} extra.",
            missing_squares.len(),
            wrong_piece_squares.len(),
            extra_squares.len(),
        )
    };

    Ok(MemoryGradeReport {
        total_target_pieces,
        exact_matches,
        missing_squares,
        wrong_piece_squares,
        extra_squares,
        accuracy_pct,
        perfect,
        summary,
    })
}

/// Builds and verifies all built-in Visualization & Blindfold Labs drills via `chess_core`.
pub fn build_builtin_visualization_labs() -> Result<VisualizationLabsBundle, String> {
    let raw_squares = [
        "a1", "h1", "a8", "h8", "e4", "d5", "c4", "f3", "c6", "g1", "b8", "f7", "c3", "d4", "e5",
        "g7",
    ];
    let mut coordinate_prompts = Vec::with_capacity(raw_squares.len());
    for raw in raw_squares {
        let sq = Square::from_algebraic(raw).map_err(|e| format!("bad square '{raw}': {e:?}"))?;
        coordinate_prompts.push(CoordinateDrillPrompt {
            square: sq.to_algebraic(),
            is_light: sq.is_light(),
        });
    }

    let knight_specs = [
        (
            "knight_corner_center",
            "Corner to Center Hop",
            "beginner",
            "a1",
            "e4",
            vec![],
        ),
        (
            "knight_outpost_route",
            "Bypass Blocked Central Pawns",
            "intermediate",
            "b1",
            "d5",
            vec!["c3", "d2"],
        ),
        (
            "knight_cross_board",
            "Full-Diagonal Knight Crossing",
            "advanced",
            "a1",
            "h8",
            vec!["c2", "d4", "e5"],
        ),
    ];
    let mut knight_challenges = Vec::with_capacity(knight_specs.len());
    for (id, title, diff, start_s, target_s, blocked_raw) in knight_specs {
        let start = Square::from_algebraic(start_s).map_err(|e| format!("{e:?}"))?;
        let target = Square::from_algebraic(target_s).map_err(|e| format!("{e:?}"))?;
        let mut blocked_set = BTreeSet::new();
        let mut blocked_vec = Vec::with_capacity(blocked_raw.len());
        for b in blocked_raw {
            let sq = Square::from_algebraic(b).map_err(|e| format!("{e:?}"))?;
            blocked_set.insert(sq);
            blocked_vec.push(sq.to_algebraic());
        }
        let optimal_hops = compute_knight_shortest_hops(start, target, &blocked_set)
            .ok_or_else(|| format!("unreachable knight challenge '{id}'"))?;
        knight_challenges.push(KnightPathChallenge {
            id: id.to_owned(),
            title: title.to_owned(),
            difficulty: diff.to_owned(),
            start_square: start.to_algebraic(),
            target_square: target.to_algebraic(),
            blocked_squares: blocked_vec,
            optimal_hops,
        });
    }

    let memory_specs = [
        (
            "mem_endgame_bridge",
            "Lucena Bridge Frame (5 Pieces)",
            "beginner",
            4u8,
            "3K4/3P4/8/8/8/8/2R5/1r2k3 w - - 0 1",
        ),
        (
            "mem_fork_motif",
            "Royal Fork Geometry (6 Pieces)",
            "intermediate",
            6u8,
            "4k3/4p3/8/3N4/8/8/4Q3/4K2q w - - 0 1",
        ),
        (
            "mem_greek_gift",
            "Classical Kingside Castle Shell (9 Pieces)",
            "advanced",
            8u8,
            "r1bq1rk1/pppn1ppp/4p3/3pP3/3P4/3B1N2/PPP2PPP/R1BQ1RK1 w - - 0 9",
        ),
    ];
    let mut memory_puzzles = Vec::with_capacity(memory_specs.len());
    for (id, title, diff, peek_seconds, fen) in memory_specs {
        let board = parse_fen(fen).map_err(|e| format!("bad memory fen in '{id}': {e:?}"))?;
        let snap = board.to_snapshot(0);
        let target_pieces = snap
            .pieces
            .iter()
            .map(|p| MemoryPiecePlacement {
                square: p.square.to_algebraic(),
                color: color_wire(p.color),
                kind: kind_wire(p.kind),
            })
            .collect();
        memory_puzzles.push(MemoryPuzzleSpec {
            id: id.to_owned(),
            title: title.to_owned(),
            difficulty: diff.to_owned(),
            peek_seconds,
            fen: snap.fen,
            target_pieces,
        });
    }

    let blindfold_specs = [
        (
            "bf_opening_tactics",
            "Sacrifice & Fork Tracking (3 Plies)",
            "beginner",
            "r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQ1RK1 w kq - 4 4",
            vec!["c4f7", "e8f7", "f3e5"],
            "After 1. Bxf7+ Kxf7 2. Nxe5+, on which square does the White Knight give check?",
        ),
        (
            "bf_back_rank_combo",
            "Back-Rank Deflection Tracking (3 Plies)",
            "intermediate",
            "4r1k1/3q1ppp/8/8/8/8/4QPPP/4R1K1 w - - 0 1",
            vec!["e2e8", "d7e8", "e1e8"],
            "After 1. Qxe8+ Qxe8 2. Rxe8#, on which square does the final rook capture occur?",
        ),
        (
            "bf_smothered_sequence",
            "Smothered Mate Final Square (3 Plies)",
            "advanced",
            "r6k/6pp/7N/8/2Q5/8/8/6K1 w - - 0 1",
            vec!["c4g8", "a8g8", "h6f7"],
            "After 1. Qg8+ Rxg8 2. Nf7#, on which square does the Knight deliver checkmate?",
        ),
    ];
    let mut blindfold_challenges = Vec::with_capacity(blindfold_specs.len());
    for (id, title, diff, start_fen, uci_list, prompt) in blindfold_specs {
        let mut session = GameSession::from_fen(start_fen)
            .map_err(|e| format!("bad blindfold fen '{id}': {e:?}"))?;
        let mut sequence_san = Vec::with_capacity(uci_list.len());
        let mut sequence_uci = Vec::with_capacity(uci_list.len());
        let mut last_sq = String::new();
        for uci in uci_list {
            let epoch = session.epoch();
            let intent = parse_uci_intent(epoch, uci)?;
            let dest_sq = intent.to.to_algebraic();
            let tr = session
                .apply_move(intent)
                .map_err(|e| format!("illegal blindfold step '{uci}' in '{id}': {e:?}"))?;
            last_sq = dest_sq;
            sequence_san.push(tr.san);
            sequence_uci.push(uci.to_owned());
        }
        let final_snap = session
            .snapshot()
            .map_err(|e| format!("blindfold snapshot err '{id}': {e:?}"))?;
        blindfold_challenges.push(BlindfoldLineChallenge {
            id: id.to_owned(),
            title: title.to_owned(),
            difficulty: diff.to_owned(),
            start_fen: start_fen.to_owned(),
            sequence_san,
            sequence_uci,
            prompt: prompt.to_owned(),
            expected_final_square: last_sq,
            final_fen: final_snap.fen,
        });
    }

    Ok(VisualizationLabsBundle {
        coordinate_prompts,
        knight_challenges,
        memory_puzzles,
        blindfold_challenges,
    })
}

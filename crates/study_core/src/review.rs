//! Authoritative Post-Game Review, Move Classification (`ENGINE_INTEGRATION.md` §6),
//! accuracy scoring, critical-moment walkthrough extraction, and Mistake DNA
//! aggregation (`ARCHITECTURE.md` §3).

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

/// Expected win-probability curve calibration constant (`ENGINE_INTEGRATION.md` §6).
pub const WIN_PROBABILITY_K: f64 = 0.003_682_08;

/// Input per mainline ply submitted to [`build_post_game_review`].
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ReviewPlyEvalInput {
    /// 1-based ply index along the reviewed line.
    pub ply: usize,
    /// Stable node identifier inside the `GameSession` variation tree for direct jump-to-board.
    pub node_id: usize,
    /// Parent node identifier (`0` or pre-move node) for inspecting the position *before* this ply.
    #[serde(default)]
    pub parent_node_id: usize,
    /// Authoritative FIDE SAN move played.
    pub move_san: String,
    /// Authoritative UCI move string played.
    pub move_uci: String,
    /// Moving side (`"white"` or `"black"`).
    pub side_to_move: String,
    /// Canonical FEN immediately before this ply.
    pub fen_before: String,
    /// Canonical FEN immediately after this ply.
    pub fen_after: String,
    /// Genuine UCI score BEFORE this move (White perspective, centipawns).
    #[serde(default)]
    pub before_score_cp: Option<i32>,
    /// Genuine UCI mate score BEFORE this move (White perspective).
    #[serde(default)]
    pub before_mate_in: Option<i32>,
    /// Genuine UCI score AFTER this move (White perspective, centipawns).
    #[serde(default)]
    pub after_score_cp: Option<i32>,
    /// Genuine UCI mate score AFTER this move (White perspective).
    #[serde(default)]
    pub after_mate_in: Option<i32>,
    /// Verified top engine UCI move from `fen_before` (`multipv 1`).
    #[serde(default)]
    pub best_move_uci: Option<String>,
    /// Verified top engine SAN move from `fen_before`.
    #[serde(default)]
    pub best_move_san: Option<String>,
    /// Genuine search depth completed by UCI engine.
    #[serde(default)]
    pub search_depth: Option<u16>,
    /// Genuine nodes searched.
    #[serde(default)]
    pub search_nodes: Option<u64>,
    /// Genuine elapsed search time in ms.
    #[serde(default)]
    pub search_time_ms: Option<u64>,
}

/// Move classification derived strictly from genuine Stockfish `ΔW` (`ENGINE_INTEGRATION.md` §6).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ReviewedMoveClassification {
    /// `ΔW <= 0.5%` or matches engine top choice.
    Best,
    /// `0.5% < ΔW <= 2.5%`.
    Excellent,
    /// `2.5% < ΔW <= 5.0%`.
    Good,
    /// `5.0% < ΔW <= 10.0%`.
    Inaccuracy,
    /// `10.0% < ΔW <= 20.0%`.
    Mistake,
    /// `ΔW > 20.0%` or misses/allows forced mate.
    Blunder,
    /// No genuine before/after UCI evaluations attached (honest offline mode).
    Unreviewed,
}

/// Special post-game diagnostic tag (`ENGINE_INTEGRATION.md` §6).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ReviewedSpecialTag {
    /// Standard move without special win/defense tag.
    None,
    /// Best move held >= +2.0 pawns (or forced mate) and played move dropped >= 15% win%.
    MissedWin,
    /// Best move saved a defendable/equal balance and played move dropped >= 15% win%.
    MissedDefense,
}

/// Evaluated telemetry for a single reviewed ply.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ReviewedPlySummary {
    /// 1-based ply number.
    pub ply: usize,
    /// Resulting node ID (`node_id` after move).
    pub node_id: usize,
    /// Pre-move parent node ID (`parent_node_id`) for jumping straight to the decision board.
    pub parent_node_id: usize,
    /// FIDE SAN move played.
    pub move_san: String,
    /// UCI move string played.
    pub move_uci: String,
    /// Side that played this move (`"white"` or `"black"`).
    pub side_to_move: String,
    /// Pre-move FEN.
    pub fen_before: String,
    /// Post-move FEN.
    pub fen_after: String,
    /// Classification (`Best`..`Blunder` or `Unreviewed`).
    pub classification: ReviewedMoveClassification,
    /// Special diagnostic tag (`None`, `MissedWin`, `MissedDefense`).
    pub special_tag: ReviewedSpecialTag,
    /// True iff both pre-move and post-move genuine UCI evals existed.
    pub engine_grounded: bool,
    /// Mover's expected win% before the move (`0..=100`).
    pub win_pct_before: Option<f64>,
    /// Mover's expected win% after the move (`0..=100`).
    pub win_pct_after: Option<f64>,
    /// Mover's win% loss (`>= 0.0`).
    pub win_pct_loss: Option<f64>,
    /// Single-move accuracy (`0.0..=100.0`).
    pub move_accuracy_pct: Option<f64>,
    /// Genuine top engine move SAN from `fen_before`.
    pub best_move_san: Option<String>,
    /// Genuine top engine move UCI from `fen_before`.
    pub best_move_uci: Option<String>,
    /// True when highlighted for Critical Moment Walkthrough.
    pub critical_moment: bool,
    /// Concise factual explanation of why this ply mattered.
    pub critical_reason: Option<String>,
    /// Genuine UCI search depth reported.
    pub search_depth: Option<u16>,
    /// Genuine UCI nodes searched.
    pub search_nodes: Option<u64>,
    /// Genuine UCI search time ms.
    pub search_time_ms: Option<u64>,
}

/// Per-color aggregate accuracy and move-quality distribution.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
pub struct SideReviewStats {
    /// Total plies played by this color.
    pub move_count: usize,
    /// Mean move accuracy (`0.0..=100.0`), `None` if zero engine-grounded moves.
    pub accuracy_pct: Option<f64>,
    /// Best move count.
    pub best_count: usize,
    /// Excellent move count.
    pub excellent_count: usize,
    /// Good move count.
    pub good_count: usize,
    /// Inaccuracy count.
    pub inaccuracy_count: usize,
    /// Mistake count.
    pub mistake_count: usize,
    /// Blunder count.
    pub blunder_count: usize,
    /// Unreviewed ply count (offline / incomplete).
    pub unreviewed_count: usize,
    /// Missed win count.
    pub missed_win_count: usize,
    /// Missed defense count.
    pub missed_defense_count: usize,
}

/// Mistake DNA error bucket recorded across the game (`FR-08`).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MistakeDnaPatternSummary {
    /// Pattern key (`"blunder"`, `"mistake"`, `"missed_win"`, `"opening_errors"`, etc.).
    pub pattern_key: String,
    /// Count of matching plies.
    pub occurrences: usize,
    /// Sample 1-based plies for direct study linking.
    pub sample_plies: Vec<usize>,
}

/// Complete Post-Game Review report (`FR-07`, `ENGINE_INTEGRATION.md` §6).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct PostGameReviewReport {
    /// Strict honesty provenance (`"engine_grounded"` vs `"structural_facts_only"`).
    pub provenance_tag: String,
    /// Genuine UCI engine name if attached.
    pub engine_name: Option<String>,
    /// White aggregate stats.
    pub white: SideReviewStats,
    /// Black aggregate stats.
    pub black: SideReviewStats,
    /// All reviewed plies in chronological game order.
    pub plies: Vec<ReviewedPlySummary>,
    /// High-swing critical moments ordered by severity (`ΔW` descending) for walkthroughs.
    pub critical_moments: Vec<ReviewedPlySummary>,
    /// Aggregated Mistake DNA pattern counts for adaptive review queues.
    pub mistake_dna: Vec<MistakeDnaPatternSummary>,
    /// Grounded headline summary.
    pub summary: String,
}

/// White-perspective win percentage (`0.0..=100.0`) from genuine UCI score (`ENGINE_INTEGRATION.md` §6).
///
/// Ambiguous `Some(0)` mate scores (which carry no side sign in UCI `mate 0` normalization)
/// return `None` so terminal positions are resolved authoritatively via `chess_core`.
#[must_use]
pub fn win_pct_from_uci_score(score_cp: Option<i32>, mate_in: Option<i32>) -> Option<f64> {
    if let Some(m) = mate_in {
        if m == 0 {
            return None;
        }
        return Some(if m > 0 { 100.0 } else { 0.0 });
    }
    score_cp.map(|cp| 100.0 / (1.0 + (-WIN_PROBABILITY_K * f64::from(cp)).exp()))
}

fn resolve_post_move_eval(item: &ReviewPlyEvalInput) -> (Option<f64>, Option<i32>) {
    if item.after_mate_in != Some(0) {
        if let Some(w) = win_pct_from_uci_score(item.after_score_cp, item.after_mate_in) {
            return (Some(w), item.after_mate_in);
        }
    }
    let before_grounded =
        item.before_score_cp.is_some() || item.before_mate_in.is_some_and(|m| m != 0);
    if before_grounded || item.after_mate_in == Some(0) {
        if let Ok(session) = chess_core::GameSession::from_fen(&item.fen_after) {
            if let Ok(snap) = session.snapshot() {
                match snap.game_status {
                    chess_core::GameStatus::Checkmate { winner } => {
                        return match winner {
                            chess_core::Color::White => (Some(100.0), Some(1)),
                            chess_core::Color::Black => (Some(0.0), Some(-1)),
                        };
                    }
                    chess_core::GameStatus::Stalemate | chess_core::GameStatus::Draw(_) => {
                        return (Some(50.0), None);
                    }
                    chess_core::GameStatus::Ongoing => {}
                }
            }
        }
    }
    (None, item.after_mate_in)
}

/// Per-move accuracy (`0.0..=100.0`) derived strictly from genuine `ΔW`.
#[must_use]
pub fn move_accuracy_from_win_loss(delta_win_pct: f64) -> f64 {
    let clamped = delta_win_pct.max(0.0);
    let raw = 103.1668 * (-0.043_54 * clamped).exp() - 3.1669;
    let bounded = raw.clamp(0.0, 100.0);
    (bounded * 10.0).round() / 10.0
}

fn round2(v: f64) -> f64 {
    (v * 100.0).round() / 100.0
}

fn is_winning_mate_for_mover(mate_in: Option<i32>, white_mover: bool) -> bool {
    match mate_in {
        Some(m) if white_mover => m > 0,
        Some(m) => m < 0,
        None => false,
    }
}

fn is_losing_mate_for_mover(mate_in: Option<i32>, white_mover: bool) -> bool {
    match mate_in {
        Some(m) if white_mover => m < 0,
        Some(m) => m > 0,
        None => false,
    }
}

fn phase_bucket(ply: usize) -> &'static str {
    if ply <= 16 {
        "opening_phase_errors"
    } else if ply <= 46 {
        "middlegame_phase_errors"
    } else {
        "endgame_phase_errors"
    }
}

/// Classifies all game plies strictly via `ENGINE_INTEGRATION.md` §6 win-probability loss (`ΔW`).
///
/// Never fabricates accuracy or move classifications when engine evaluations are absent.
pub fn build_post_game_review(
    engine_name: Option<&str>,
    inputs: &[ReviewPlyEvalInput],
) -> Result<PostGameReviewReport, String> {
    if inputs.is_empty() {
        return Err("Post-game review requires at least 1 played ply.".to_owned());
    }

    let mut white = SideReviewStats::default();
    let mut black = SideReviewStats::default();
    let mut white_acc_sum = 0.0_f64;
    let mut white_acc_n = 0usize;
    let mut black_acc_sum = 0.0_f64;
    let mut black_acc_n = 0usize;

    let mut reviewed_plies = Vec::with_capacity(inputs.len());
    let mut dna_buckets: BTreeMap<String, Vec<usize>> = BTreeMap::new();
    let mut any_engine_grounded = false;

    for item in inputs {
        let normalized_side = item.side_to_move.trim().to_ascii_lowercase();
        let white_mover = match normalized_side.as_str() {
            "white" => true,
            "black" => false,
            other => {
                return Err(format!(
                    "invalid side_to_move '{other}' at ply {}",
                    item.ply
                ));
            }
        };

        let before_white_w = win_pct_from_uci_score(item.before_score_cp, item.before_mate_in);
        let (after_white_w, resolved_after_mate) = resolve_post_move_eval(item);

        let stats = if white_mover { &mut white } else { &mut black };
        stats.move_count += 1;

        match (before_white_w, after_white_w) {
            (Some(wb), Some(wa)) => {
                any_engine_grounded = true;
                let mover_before = if white_mover { wb } else { 100.0 - wb };
                let mover_after = if white_mover { wa } else { 100.0 - wa };
                let raw_loss = (mover_before - mover_after).max(0.0);

                let matches_engine_top = item
                    .best_move_uci
                    .as_deref()
                    .is_some_and(|b| b.trim().eq_ignore_ascii_case(item.move_uci.trim()));

                let missed_mate = is_winning_mate_for_mover(item.before_mate_in, white_mover)
                    && !is_winning_mate_for_mover(resolved_after_mate, white_mover);
                let allowed_mate = !is_losing_mate_for_mover(item.before_mate_in, white_mover)
                    && is_losing_mate_for_mover(resolved_after_mate, white_mover);

                let classification = if missed_mate || allowed_mate {
                    ReviewedMoveClassification::Blunder
                } else if matches_engine_top || raw_loss <= 0.5 {
                    ReviewedMoveClassification::Best
                } else if raw_loss <= 2.5 {
                    ReviewedMoveClassification::Excellent
                } else if raw_loss <= 5.0 {
                    ReviewedMoveClassification::Good
                } else if raw_loss <= 10.0 {
                    ReviewedMoveClassification::Inaccuracy
                } else if raw_loss <= 20.0 {
                    ReviewedMoveClassification::Mistake
                } else {
                    ReviewedMoveClassification::Blunder
                };

                // ENGINE_INTEGRATION.md §6: Best move held +2.0 (W >= ~67.6%) or saved defendable draw, loss >= 15%.
                let plus_two_threshold = win_pct_from_uci_score(Some(200), None).unwrap_or(67.6);
                let special_tag = if raw_loss >= 15.0 && mover_before >= plus_two_threshold {
                    ReviewedSpecialTag::MissedWin
                } else if raw_loss >= 15.0 && (25.0..plus_two_threshold).contains(&mover_before) {
                    ReviewedSpecialTag::MissedDefense
                } else {
                    ReviewedSpecialTag::None
                };

                let accuracy = move_accuracy_from_win_loss(raw_loss);
                if white_mover {
                    white_acc_sum += accuracy;
                    white_acc_n += 1;
                } else {
                    black_acc_sum += accuracy;
                    black_acc_n += 1;
                }

                match classification {
                    ReviewedMoveClassification::Best => stats.best_count += 1,
                    ReviewedMoveClassification::Excellent => stats.excellent_count += 1,
                    ReviewedMoveClassification::Good => stats.good_count += 1,
                    ReviewedMoveClassification::Inaccuracy => {
                        stats.inaccuracy_count += 1;
                        dna_buckets
                            .entry("inaccuracy".to_owned())
                            .or_default()
                            .push(item.ply);
                        dna_buckets
                            .entry(phase_bucket(item.ply).to_owned())
                            .or_default()
                            .push(item.ply);
                    }
                    ReviewedMoveClassification::Mistake => {
                        stats.mistake_count += 1;
                        dna_buckets
                            .entry("mistake".to_owned())
                            .or_default()
                            .push(item.ply);
                        dna_buckets
                            .entry(phase_bucket(item.ply).to_owned())
                            .or_default()
                            .push(item.ply);
                    }
                    ReviewedMoveClassification::Blunder => {
                        stats.blunder_count += 1;
                        dna_buckets
                            .entry("blunder".to_owned())
                            .or_default()
                            .push(item.ply);
                        dna_buckets
                            .entry(phase_bucket(item.ply).to_owned())
                            .or_default()
                            .push(item.ply);
                    }
                    ReviewedMoveClassification::Unreviewed => stats.unreviewed_count += 1,
                }

                match special_tag {
                    ReviewedSpecialTag::MissedWin => {
                        stats.missed_win_count += 1;
                        dna_buckets
                            .entry("missed_win".to_owned())
                            .or_default()
                            .push(item.ply);
                    }
                    ReviewedSpecialTag::MissedDefense => {
                        stats.missed_defense_count += 1;
                        dna_buckets
                            .entry("missed_defense".to_owned())
                            .or_default()
                            .push(item.ply);
                    }
                    ReviewedSpecialTag::None => {}
                }

                let critical_moment = matches!(
                    classification,
                    ReviewedMoveClassification::Mistake | ReviewedMoveClassification::Blunder
                ) || special_tag != ReviewedSpecialTag::None
                    || raw_loss >= 12.0;

                let alt_note = item
                    .best_move_san
                    .as_deref()
                    .or(item.best_move_uci.as_deref())
                    .map(|b| format!(" Engine preferred {b}."))
                    .unwrap_or_default();

                let critical_reason = if critical_moment {
                    let prefix = match special_tag {
                        ReviewedSpecialTag::MissedWin => "Missed Win",
                        ReviewedSpecialTag::MissedDefense => "Missed Defense",
                        ReviewedSpecialTag::None => match classification {
                            ReviewedMoveClassification::Blunder => "Blunder",
                            ReviewedMoveClassification::Mistake => "Mistake",
                            _ => "Critical Swing",
                        },
                    };
                    Some(format!(
                        "{prefix} on {} (ΔW {:.1}%).{alt_note}",
                        item.move_san,
                        round2(raw_loss)
                    ))
                } else {
                    None
                };

                reviewed_plies.push(ReviewedPlySummary {
                    ply: item.ply,
                    node_id: item.node_id,
                    parent_node_id: item.parent_node_id,
                    move_san: item.move_san.clone(),
                    move_uci: item.move_uci.clone(),
                    side_to_move: normalized_side,
                    fen_before: item.fen_before.clone(),
                    fen_after: item.fen_after.clone(),
                    classification,
                    special_tag,
                    engine_grounded: true,
                    win_pct_before: Some(round2(mover_before)),
                    win_pct_after: Some(round2(mover_after)),
                    win_pct_loss: Some(round2(raw_loss)),
                    move_accuracy_pct: Some(accuracy),
                    best_move_san: item.best_move_san.clone(),
                    best_move_uci: item.best_move_uci.clone(),
                    critical_moment,
                    critical_reason,
                    search_depth: item.search_depth,
                    search_nodes: item.search_nodes,
                    search_time_ms: item.search_time_ms,
                });
            }
            _ => {
                stats.unreviewed_count += 1;
                reviewed_plies.push(ReviewedPlySummary {
                    ply: item.ply,
                    node_id: item.node_id,
                    parent_node_id: item.parent_node_id,
                    move_san: item.move_san.clone(),
                    move_uci: item.move_uci.clone(),
                    side_to_move: normalized_side,
                    fen_before: item.fen_before.clone(),
                    fen_after: item.fen_after.clone(),
                    classification: ReviewedMoveClassification::Unreviewed,
                    special_tag: ReviewedSpecialTag::None,
                    engine_grounded: false,
                    win_pct_before: None,
                    win_pct_after: None,
                    win_pct_loss: None,
                    move_accuracy_pct: None,
                    best_move_san: item.best_move_san.clone(),
                    best_move_uci: item.best_move_uci.clone(),
                    critical_moment: false,
                    critical_reason: None,
                    search_depth: item.search_depth,
                    search_nodes: item.search_nodes,
                    search_time_ms: item.search_time_ms,
                });
            }
        }
    }

    if white_acc_n > 0 {
        white.accuracy_pct = Some(((white_acc_sum / white_acc_n as f64) * 10.0).round() / 10.0);
    }
    if black_acc_n > 0 {
        black.accuracy_pct = Some(((black_acc_sum / black_acc_n as f64) * 10.0).round() / 10.0);
    }

    let mut critical_moments: Vec<ReviewedPlySummary> = reviewed_plies
        .iter()
        .filter(|p| p.critical_moment)
        .cloned()
        .collect();
    critical_moments.sort_by(|a, b| {
        let wa = a.win_pct_loss.unwrap_or(0.0);
        let wb = b.win_pct_loss.unwrap_or(0.0);
        wb.total_cmp(&wa).then_with(|| a.ply.cmp(&b.ply))
    });

    let mistake_dna: Vec<MistakeDnaPatternSummary> = dna_buckets
        .into_iter()
        .map(|(pattern_key, sample_plies)| MistakeDnaPatternSummary {
            occurrences: sample_plies.len(),
            pattern_key,
            sample_plies,
        })
        .collect();

    let provenance_tag = if any_engine_grounded {
        "engine_grounded".to_owned()
    } else {
        "structural_facts_only".to_owned()
    };

    let summary = if any_engine_grounded {
        format!(
            "Reviewed {} plies via {} — White {}% accuracy ({} blunders, {} mistakes), Black {}% accuracy ({} blunders, {} mistakes). {} critical moment(s).",
            reviewed_plies.len(),
            engine_name.unwrap_or("Stockfish UCI"),
            white
                .accuracy_pct
                .map_or_else(|| "N/A".to_owned(), |a| format!("{a:.1}")),
            white.blunder_count,
            white.mistake_count,
            black
                .accuracy_pct
                .map_or_else(|| "N/A".to_owned(), |a| format!("{a:.1}")),
            black.blunder_count,
            black.mistake_count,
            critical_moments.len(),
        )
    } else {
        format!(
            "Offline structural review of {} plies — Engine Unavailable; connect Stockfish UCI to score ΔW, Accuracy%, and Critical Moments.",
            reviewed_plies.len(),
        )
    };

    Ok(PostGameReviewReport {
        provenance_tag,
        engine_name: any_engine_grounded.then(|| engine_name.unwrap_or("Stockfish UCI").to_owned()),
        white,
        black,
        plies: reviewed_plies,
        critical_moments,
        mistake_dna,
        summary,
    })
}

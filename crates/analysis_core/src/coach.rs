//! Pluggable Coach Adapter contract & deterministic Offline Engine-Grounded Explainer.
//!
//! All tactical/positional observations derive strictly from `chess_core` + `analysis_core`,
//! and engine principal variations are included ONLY when genuine UCI search lines are supplied
//! (`AGENTS.md` §1, `ARCHITECTURE.md` §2 & §5).

use std::collections::BTreeSet;

use chess_core::{
    parse_fen, BoardSnapshot, DrawReason, GameSession, GameStatus, MoveIntent, PieceKind, Square,
    StudioError,
};
use serde::{Deserialize, Serialize};

use crate::structure::{analyze_board, analyze_fen};
use crate::types::{AnalysisColor, AnalysisPieceKind, PositionXRayReport};

/// Identifies whether a coach explanation comes from deterministic offline rules or a pluggable provider.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CoachProviderKind {
    /// Deterministic rule-and-engine-grounded local explainer inside `analysis_core`.
    OfflineEngineGrounded,
    /// External or optional BYO/LLM provider consuming only the verified [`GroundedCoachFactSheet`].
    CustomExternalAdapter,
}

/// Genuine engine search principal-variation line forwarded from Stockfish UCI (`engine_uci`).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GroundedPvSummary {
    /// 1-based Multi-PV index.
    pub multipv: u8,
    /// Search depth completed by UCI engine.
    pub depth: u16,
    /// Nodes searched by UCI engine.
    pub nodes: u64,
    /// Elapsed search time in milliseconds.
    pub time_ms: u64,
    /// White-perspective centipawn evaluation (`None` when forced mate score).
    #[serde(default)]
    pub score_cp: Option<i32>,
    /// White-perspective mate-in-N plies/moves (`None` when centipawn score).
    #[serde(default)]
    pub mate_in: Option<i32>,
    /// Verified SAN/UCI principal variation tokens emitted by the UCI engine.
    #[serde(default)]
    pub pv_moves: Vec<String>,
}

/// Authoritative, hallucination-free board + structural + engine fact bundle fed to any [`CoachAdapter`].
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GroundedCoachFactSheet {
    /// Validated canonical FEN.
    pub fen: String,
    /// Active turn (`"white"` or `"black"`).
    pub side_to_move: String,
    /// FIDE status (`"ongoing"`, `"check"`, `"checkmate"`, `"stalemate"`, etc.).
    pub game_status: String,
    /// True iff genuine UCI engine PV lines were supplied by caller.
    pub engine_grounded: bool,
    /// Active UCI engine identifier when `engine_grounded == true`.
    pub engine_name: Option<String>,
    /// Strict honesty provenance tag (`"engine_grounded"` vs `"structural_facts_only"`).
    pub provenance_tag: String,
    /// Genuine tactical motifs derived from `PositionXRayReport`.
    pub tactical_alerts: Vec<String>,
    /// Genuine positional structure, king safety, and mobility metrics.
    pub positional_factors: Vec<String>,
    /// Verified engine PV lines (never fabricated offline).
    pub engine_pv_notes: Vec<String>,
    /// Union of squares highlighted across tactical & positional observations.
    pub highlighted_squares: Vec<String>,
    /// Embedded structural report for downstream custom adapters.
    pub structural_report: PositionXRayReport,
}

/// Final structured coaching response produced by any [`CoachAdapter`].
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CoachExplanationResponse {
    /// Adapter unique identifier (e.g., `"offline_engine_grounded"`).
    pub provider_id: String,
    /// Provider kind (`offline_engine_grounded` or `custom_external_adapter`).
    pub provider_kind: CoachProviderKind,
    /// Strict honesty provenance (`"engine_grounded"` or `"structural_facts_only"`).
    pub provenance_tag: String,
    /// Concise synthesized summary grounded strictly in `fact_sheet`.
    pub summary: String,
    /// Top actionable coaching takeaways.
    pub key_takeaways: Vec<String>,
    /// Forwarded grounded tactical alerts.
    pub tactical_alerts: Vec<String>,
    /// Forwarded grounded positional factors.
    pub positional_factors: Vec<String>,
    /// Verified UCI PV notes or honest unavailable disclosure.
    pub engine_notes: Vec<String>,
    /// Highlighted board squares matching explanations.
    pub highlighted_squares: Vec<String>,
    /// Full underlying grounded fact packet.
    pub fact_sheet: GroundedCoachFactSheet,
}

/// Pluggable AI / Offline Coach interface (`ARCHITECTURE.md` §2 & §5).
pub trait CoachAdapter {
    /// Stable adapter identifier.
    fn provider_id(&self) -> &str;

    /// Classification tag (`OfflineEngineGrounded` vs `CustomExternalAdapter`).
    fn provider_kind(&self) -> CoachProviderKind;

    /// Generates an explanation grounded strictly in `fact_sheet`.
    fn explain(
        &self,
        fact_sheet: &GroundedCoachFactSheet,
        focus_question: Option<&str>,
    ) -> Result<CoachExplanationResponse, String>;
}

/// Built-in deterministic zero-network Offline Engine-Grounded Coach.
#[derive(Debug, Clone, Copy, Default)]
pub struct OfflineGroundedCoach;

fn piece_label(kind: AnalysisPieceKind) -> &'static str {
    match kind {
        AnalysisPieceKind::Pawn => "pawn",
        AnalysisPieceKind::Knight => "knight",
        AnalysisPieceKind::Bishop => "bishop",
        AnalysisPieceKind::Rook => "rook",
        AnalysisPieceKind::Queen => "queen",
        AnalysisPieceKind::King => "king",
    }
}

fn format_status(status: GameStatus) -> &'static str {
    match status {
        GameStatus::Ongoing => "ongoing",
        GameStatus::Checkmate { winner: _ } => "checkmate",
        GameStatus::Stalemate => "stalemate",
        GameStatus::Draw(DrawReason::InsufficientMaterial) => "insufficient_material",
        GameStatus::Draw(DrawReason::FiftyMoveRule) => "fifty_move_rule",
        GameStatus::Draw(DrawReason::SeventyFiveMoveRule) => "seventy_five_move_rule",
        GameStatus::Draw(DrawReason::ThreefoldRepetition) => "threefold_repetition",
        GameStatus::Draw(DrawReason::FivefoldRepetition) => "fivefold_repetition",
    }
}

fn format_pv_eval(pv: &GroundedPvSummary) -> String {
    let eval_text = match (pv.mate_in, pv.score_cp) {
        (Some(m), _) if m > 0 => format!("#{m}"),
        (Some(m), _) => format!("#-{m_abs}", m_abs = m.saturating_abs()),
        (None, Some(cp)) => format!("{:+.2}", f64::from(cp) / 100.0),
        (None, None) => "0.00".to_owned(),
    };
    let moves = if pv.pv_moves.is_empty() {
        "(no PV moves)".to_owned()
    } else {
        pv.pv_moves
            .iter()
            .take(6)
            .cloned()
            .collect::<Vec<_>>()
            .join(" ")
    };
    format!(
        "Line {}: {} (depth {}, {} nodes, {} ms) — {}",
        pv.multipv, eval_text, pv.depth, pv.nodes, pv.time_ms, moves
    )
}

/// Builds a strictly verified [`GroundedCoachFactSheet`] from `chess_core` + `analysis_core` + genuine PV lines.
pub fn build_grounded_fact_sheet(
    fen: &str,
    engine_name: Option<&str>,
    pv_lines: &[GroundedPvSummary],
) -> Result<GroundedCoachFactSheet, StudioError> {
    let state = parse_fen(fen)?;
    let snapshot: BoardSnapshot = state.to_snapshot(0);
    let report = analyze_board(&state)?;

    let side_to_move = if report.side_to_move == AnalysisColor::Black {
        "black".to_owned()
    } else {
        "white".to_owned()
    };
    let game_status = format_status(snapshot.game_status).to_owned();

    let mut highlights: BTreeSet<String> = BTreeSet::new();
    let mut tactical_alerts = Vec::new();

    if snapshot.in_check {
        tactical_alerts.push(format!(
            "{} king is currently in check!",
            if side_to_move == "white" {
                "White"
            } else {
                "Black"
            }
        ));
    }
    for h in &report.hanging_pieces {
        tactical_alerts.push(format!(
            "Hanging {} on {} (capture gain ~{:.1} pawns).",
            piece_label(h.kind),
            h.square,
            f64::from(h.best_capture_gain_cp) / 100.0
        ));
        highlights.insert(h.square.clone());
    }
    for p in &report.pins {
        tactical_alerts.push(format!(
            "{} pin: {} on {} pins {} on {} toward {} on {}.",
            if p.is_absolute {
                "Absolute"
            } else {
                "Relative"
            },
            piece_label(p.pinner_kind),
            p.pinner_square,
            piece_label(p.pinned_kind),
            p.pinned_square,
            piece_label(p.pinned_to_kind),
            p.pinned_to_square,
        ));
        highlights.insert(p.pinner_square.clone());
        highlights.insert(p.pinned_square.clone());
    }
    for f in &report.forks {
        tactical_alerts.push(format!(
            "Fork motif: {} on {} hits {}.",
            piece_label(f.attacker_kind),
            f.attacker_square,
            f.target_squares.join(", "),
        ));
        highlights.insert(f.attacker_square.clone());
        for t in &f.target_squares {
            highlights.insert(t.clone());
        }
    }
    for s in &report.skewers {
        tactical_alerts.push(format!(
            "Skewer motif: {} on {} attacks {} on {} in front of {} on {}.",
            piece_label(s.attacker_kind),
            s.attacker_square,
            piece_label(s.front_kind),
            s.front_square,
            piece_label(s.behind_kind),
            s.behind_square,
        ));
        highlights.insert(s.attacker_square.clone());
        highlights.insert(s.front_square.clone());
        highlights.insert(s.behind_square.clone());
    }
    for d in &report.discovered_attacks {
        tactical_alerts.push(format!(
            "{} potential: {} on {} shields {} on {} aimed at {}.",
            if d.is_discovered_check {
                "Discovered check"
            } else {
                "Discovered attack"
            },
            piece_label(d.blocker_kind),
            d.blocker_square,
            piece_label(d.battery_kind),
            d.battery_square,
            d.target_square,
        ));
        highlights.insert(d.blocker_square.clone());
        highlights.insert(d.target_square.clone());
    }
    for b in &report.batteries {
        tactical_alerts.push(format!(
            "Aligned {} battery on {} and {}.",
            b.ray_kind, b.first_square, b.second_square
        ));
    }

    let mut positional_factors = Vec::new();
    if !report.white_pawn_structure.outposts.is_empty() {
        positional_factors.push(format!(
            "White outpost squares: {}.",
            report.white_pawn_structure.outposts.join(", ")
        ));
        for sq in &report.white_pawn_structure.outposts {
            highlights.insert(sq.clone());
        }
    }
    if !report.black_pawn_structure.outposts.is_empty() {
        positional_factors.push(format!(
            "Black outpost squares: {}.",
            report.black_pawn_structure.outposts.join(", ")
        ));
        for sq in &report.black_pawn_structure.outposts {
            highlights.insert(sq.clone());
        }
    }
    if !report.white_pawn_structure.isolated_pawns.is_empty()
        || !report.white_pawn_structure.backward_pawns.is_empty()
    {
        positional_factors.push(format!(
            "White pawn targets — isolated: [{}], backward: [{}].",
            report.white_pawn_structure.isolated_pawns.join(", "),
            report.white_pawn_structure.backward_pawns.join(", "),
        ));
    }
    if !report.black_pawn_structure.isolated_pawns.is_empty()
        || !report.black_pawn_structure.backward_pawns.is_empty()
    {
        positional_factors.push(format!(
            "Black pawn targets — isolated: [{}], backward: [{}].",
            report.black_pawn_structure.isolated_pawns.join(", "),
            report.black_pawn_structure.backward_pawns.join(", "),
        ));
    }
    if !report.white_pawn_structure.passed_pawns.is_empty() {
        positional_factors.push(format!(
            "White passed pawns: {}.",
            report.white_pawn_structure.passed_pawns.join(", ")
        ));
    }
    if !report.black_pawn_structure.passed_pawns.is_empty() {
        positional_factors.push(format!(
            "Black passed pawns: {}.",
            report.black_pawn_structure.passed_pawns.join(", ")
        ));
    }
    positional_factors.push(format!(
        "King safety — White ({}: shield {}, {} open files, {} zone hits) | Black ({}: shield {}, {} open files, {} zone hits).",
        report.white_king_safety.king_square,
        report.white_king_safety.pawn_shield_count,
        report.white_king_safety.open_files_near_king,
        report.white_king_safety.attacker_zone_hits,
        report.black_king_safety.king_square,
        report.black_king_safety.pawn_shield_count,
        report.black_king_safety.open_files_near_king,
        report.black_king_safety.attacker_zone_hits,
    ));

    let engine_grounded = !pv_lines.is_empty();
    let provenance_tag = if engine_grounded {
        "engine_grounded".to_owned()
    } else {
        "structural_facts_only".to_owned()
    };
    let engine_pv_notes = if engine_grounded {
        pv_lines.iter().map(format_pv_eval).collect()
    } else {
        vec![
            "Engine Unavailable — no Stockfish PV search attached; coaching reflects verified chess_core rules and structural X-Ray facts only.".to_owned(),
        ]
    };

    Ok(GroundedCoachFactSheet {
        fen: report.fen.clone(),
        side_to_move,
        game_status,
        engine_grounded,
        engine_name: engine_grounded.then(|| engine_name.unwrap_or("Stockfish UCI").to_owned()),
        provenance_tag,
        tactical_alerts,
        positional_factors,
        engine_pv_notes,
        highlighted_squares: highlights.into_iter().collect(),
        structural_report: report,
    })
}

impl CoachAdapter for OfflineGroundedCoach {
    fn provider_id(&self) -> &str {
        "offline_engine_grounded"
    }

    fn provider_kind(&self) -> CoachProviderKind {
        CoachProviderKind::OfflineEngineGrounded
    }

    fn explain(
        &self,
        fact_sheet: &GroundedCoachFactSheet,
        focus_question: Option<&str>,
    ) -> Result<CoachExplanationResponse, String> {
        let turn_label = if fact_sheet.side_to_move == "black" {
            "Black to move"
        } else {
            "White to move"
        };
        let normalized_focus = focus_question
            .map(|q| q.trim().to_ascii_lowercase())
            .unwrap_or_default();

        let mut takeaways = Vec::new();
        if normalized_focus.contains("threat") || normalized_focus.contains("tactic") {
            if fact_sheet.tactical_alerts.is_empty() {
                takeaways.push("No immediate pins, forks, skewers, or hanging pieces detected by analysis_core.".to_owned());
            } else {
                takeaways.extend(fact_sheet.tactical_alerts.iter().take(3).cloned());
            }
        } else if normalized_focus.contains("safety") || normalized_focus.contains("king") {
            if let Some(king_note) = fact_sheet.positional_factors.last() {
                takeaways.push(king_note.clone());
            }
            if !fact_sheet.tactical_alerts.is_empty() {
                takeaways.push(fact_sheet.tactical_alerts[0].clone());
            }
        } else {
            if let Some(first_tactic) = fact_sheet.tactical_alerts.first() {
                takeaways.push(first_tactic.clone());
            }
            if let Some(first_pos) = fact_sheet.positional_factors.first() {
                takeaways.push(first_pos.clone());
            }
            if fact_sheet.engine_grounded {
                if let Some(best_line) = fact_sheet.engine_pv_notes.first() {
                    takeaways.push(format!("Top engine line: {best_line}"));
                }
            } else {
                takeaways.push(
                    "Connect Stockfish UCI to add genuine finite-depth engine candidate variations.".to_owned(),
                );
            }
        }

        let summary = format!(
            "{turn_label} (status: {}) — {} tactical alert(s), {} structural observations. Provenance: {}.",
            fact_sheet.game_status,
            fact_sheet.tactical_alerts.len(),
            fact_sheet.positional_factors.len(),
            fact_sheet.provenance_tag,
        );

        Ok(CoachExplanationResponse {
            provider_id: self.provider_id().to_owned(),
            provider_kind: self.provider_kind(),
            provenance_tag: fact_sheet.provenance_tag.clone(),
            summary,
            key_takeaways: takeaways,
            tactical_alerts: fact_sheet.tactical_alerts.clone(),
            positional_factors: fact_sheet.positional_factors.clone(),
            engine_notes: fact_sheet.engine_pv_notes.clone(),
            highlighted_squares: fact_sheet.highlighted_squares.clone(),
            fact_sheet: fact_sheet.clone(),
        })
    }
}

/// Runs grounded board/structural extraction and delegates explanation synthesis cleanly to `adapter`.
pub fn explain_position_with_adapter<A: CoachAdapter>(
    adapter: &A,
    fen: &str,
    engine_name: Option<&str>,
    pv_lines: &[GroundedPvSummary],
    focus_question: Option<&str>,
) -> Result<CoachExplanationResponse, String> {
    let fact_sheet = build_grounded_fact_sheet(fen, engine_name, pv_lines)
        .map_err(|e| format!("failed to build grounded coach facts: {e:?}"))?;
    adapter.explain(&fact_sheet, focus_question)
}

/// Move classification tags aligned with `ENGINE_INTEGRATION.md` §6 win-probability calibration.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum MoveQualityTag {
    /// Optimal move (`delta_win_pct <= 0.5%`).
    Best,
    /// Strong precision (`0.5% < delta <= 2.5%`).
    Excellent,
    /// Playable (`2.5% < delta <= 5.0%`).
    Good,
    /// Noticeable inaccuracy (`5.0% < delta <= 10.0%`).
    Inaccuracy,
    /// Significant mistake (`10.0% < delta <= 20.0%`).
    Mistake,
    /// Decisive blunder (`delta > 20.0%`).
    Blunder,
    /// Offline mode without genuine before/after UCI engine evaluations.
    StructuralOnly,
}

/// Input bundle for candidate-move / mistake diagnosis over an authoritative FEN.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct CandidateMoveEvalInput {
    /// Origin square (`"e2"`..`"h8"`).
    pub from: String,
    /// Destination square (`"e4"`..`"h8"`).
    pub to: String,
    /// Optional promotion piece (`"queen"`, `"rook"`, `"bishop"`, `"knight"` or `"q"`/`"r"`/`"b"`/`"n"`).
    #[serde(default)]
    pub promotion: Option<String>,
    /// Genuine pre-move UCI centipawn score (White perspective).
    #[serde(default)]
    pub before_score_cp: Option<i32>,
    /// Genuine pre-move UCI mate score (White perspective).
    #[serde(default)]
    pub before_mate_in: Option<i32>,
    /// Genuine post-move UCI centipawn score (White perspective).
    #[serde(default)]
    pub after_score_cp: Option<i32>,
    /// Genuine post-move UCI mate score (White perspective).
    #[serde(default)]
    pub after_mate_in: Option<i32>,
    /// Verified UCI engine name when engine evals are supplied.
    #[serde(default)]
    pub engine_name: Option<String>,
    /// Optional genuine engine best alternative SAN at the root position.
    #[serde(default)]
    pub best_alternative_san: Option<String>,
    /// Optional genuine PV moves supporting `best_alternative_san`.
    #[serde(default)]
    pub best_alternative_pv: Vec<String>,
}

/// Grounded structural, tactical, and (when available) UCI win%-loss diagnosis for a candidate move.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct CandidateMoveDiagnosis {
    /// FIDE SAN of the validated candidate move.
    pub move_san: String,
    /// Canonical UCI notation (`"e2e4"` or `"e7e8q"`).
    pub move_uci: String,
    /// Origin square.
    pub from: String,
    /// Destination square.
    pub to: String,
    /// Resulting canonical FEN after applying the candidate move ephemerally.
    pub resulting_fen: String,
    /// True iff genuine pre-move AND post-move UCI scores were supplied.
    pub engine_grounded: bool,
    /// Strict honesty provenance (`"engine_grounded"` vs `"structural_facts_only"`).
    pub provenance_tag: String,
    /// Classification derived strictly from genuine UCI win% loss (or `structural_only`).
    pub classification: MoveQualityTag,
    /// Expected win% loss (`ENGINE_INTEGRATION.md` §6) when `engine_grounded == true`.
    pub win_pct_loss: Option<f64>,
    /// Material delta from mover's perspective (`after - before`, centipawns).
    pub material_delta_cp: i32,
    /// Own pieces exposed/hanging after the candidate move.
    pub exposed_hanging_reasons: Vec<String>,
    /// Tactical gains or threats created against the opponent.
    pub tactical_gains: Vec<String>,
    /// Positional & king safety consequences.
    pub strategic_effects: Vec<String>,
    /// Concise `"Why this fails"` diagnostic bullets when risks/mistakes are detected.
    pub mistake_reasons: Vec<String>,
    /// Grounded one-paragraph candidate reasoning summary.
    pub summary: String,
    /// Highlighted squares relevant to the candidate move and its consequences.
    pub highlighted_squares: Vec<String>,
}

/// Sanitized, schema-strict system + grounded fact prompt payload for optional external LLM adapters.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GroundedLlmPromptPayload {
    /// Non-negotiable grounding instructions prohibiting hallucinated rules or evals.
    pub system_prompt: String,
    /// Structured JSON facts bundle grounded exclusively in `chess_core` + `analysis_core` (+ genuine UCI).
    pub user_prompt_json: String,
}

fn parse_promotion_piece(raw: Option<&str>) -> Result<Option<PieceKind>, String> {
    let Some(token) = raw.map(str::trim).filter(|s| !s.is_empty()) else {
        return Ok(None);
    };
    match token.to_ascii_lowercase().as_str() {
        "q" | "queen" => Ok(Some(PieceKind::Queen)),
        "r" | "rook" => Ok(Some(PieceKind::Rook)),
        "b" | "bishop" => Ok(Some(PieceKind::Bishop)),
        "n" | "knight" => Ok(Some(PieceKind::Knight)),
        other => Err(format!("invalid promotion piece: {other}")),
    }
}

/// Computes White-perspective win percentage (`0.0..=100.0`) from genuine UCI score (`ENGINE_INTEGRATION.md` §6).
#[must_use]
pub fn expected_win_pct_from_score(score_cp: Option<i32>, mate_in: Option<i32>) -> Option<f64> {
    if let Some(m) = mate_in {
        return Some(if m >= 0 { 100.0 } else { 0.0 });
    }
    score_cp.map(|cp| 100.0 / (1.0 + (-0.00368208 * f64::from(cp)).exp()))
}

fn classify_win_pct_loss(delta_win_pct: f64) -> MoveQualityTag {
    if delta_win_pct <= 0.5 {
        MoveQualityTag::Best
    } else if delta_win_pct <= 2.5 {
        MoveQualityTag::Excellent
    } else if delta_win_pct <= 5.0 {
        MoveQualityTag::Good
    } else if delta_win_pct <= 10.0 {
        MoveQualityTag::Inaccuracy
    } else if delta_win_pct <= 20.0 {
        MoveQualityTag::Mistake
    } else {
        MoveQualityTag::Blunder
    }
}

fn format_quality_label(tag: MoveQualityTag) -> &'static str {
    match tag {
        MoveQualityTag::Best => "Best",
        MoveQualityTag::Excellent => "Excellent",
        MoveQualityTag::Good => "Good",
        MoveQualityTag::Inaccuracy => "Inaccuracy",
        MoveQualityTag::Mistake => "Mistake",
        MoveQualityTag::Blunder => "Blunder",
        MoveQualityTag::StructuralOnly => "Structural Check (No Engine Eval)",
    }
}

/// Evaluates a candidate move ephemerally via `chess_core::GameSession` and before/after `analysis_core` diffs.
pub fn diagnose_candidate_move(
    fen: &str,
    input: &CandidateMoveEvalInput,
) -> Result<CandidateMoveDiagnosis, String> {
    let from = Square::from_algebraic(input.from.trim())
        .map_err(|e| format!("invalid origin square: {e:?}"))?;
    let to = Square::from_algebraic(input.to.trim())
        .map_err(|e| format!("invalid destination square: {e:?}"))?;
    let promotion = parse_promotion_piece(input.promotion.as_deref())?;

    let before_report =
        analyze_fen(fen).map_err(|e| format!("failed to analyze initial FEN: {e:?}"))?;
    let mut session = GameSession::from_fen(fen)
        .map_err(|e| format!("failed to open ephemeral session: {e:?}"))?;
    let transition = session
        .apply_move(MoveIntent {
            expected_epoch: 0,
            from,
            to,
            promotion,
        })
        .map_err(|e| format!("illegal or invalid candidate move: {e:?}"))?;

    let after_report = analyze_fen(&transition.snapshot.fen)
        .map_err(|e| format!("failed to analyze resulting FEN: {e:?}"))?;

    let mover_color = before_report.side_to_move;
    let opponent_color = if mover_color == AnalysisColor::White {
        AnalysisColor::Black
    } else {
        AnalysisColor::White
    };

    let before_material = if mover_color == AnalysisColor::White {
        before_report.material_balance_cp
    } else {
        -before_report.material_balance_cp
    };
    let after_material = if mover_color == AnalysisColor::White {
        after_report.material_balance_cp
    } else {
        -after_report.material_balance_cp
    };
    let material_delta_cp = after_material - before_material;

    let mut highlights: BTreeSet<String> = BTreeSet::new();
    highlights.insert(from.to_string());
    highlights.insert(to.to_string());

    let mut exposed_hanging_reasons = Vec::new();
    let mut tactical_gains = Vec::new();
    let mut strategic_effects = Vec::new();
    let mut mistake_reasons = Vec::new();

    // Detect own pieces hanging after the candidate move (that weren't already as vulnerable).
    for h in &after_report.hanging_pieces {
        if h.color == mover_color {
            let msg = format!(
                "Leaves {} on {} vulnerable to capture (~{:.1} pawns).",
                piece_label(h.kind),
                h.square,
                f64::from(h.best_capture_gain_cp) / 100.0
            );
            exposed_hanging_reasons.push(msg.clone());
            mistake_reasons.push(msg);
            highlights.insert(h.square.clone());
        } else {
            let msg = format!(
                "Targets undefended enemy {} on {} (~{:.1} pawns).",
                piece_label(h.kind),
                h.square,
                f64::from(h.best_capture_gain_cp) / 100.0
            );
            tactical_gains.push(msg);
            highlights.insert(h.square.clone());
        }
    }

    if material_delta_cp > 0 {
        tactical_gains.push(format!(
            "Wins +{:.1} pawns of immediate material.",
            f64::from(material_delta_cp) / 100.0
        ));
    }

    if transition.snapshot.in_check {
        tactical_gains.push("Delivers check to enemy King.".to_owned());
    }
    if matches!(
        transition.snapshot.game_status,
        GameStatus::Checkmate { .. }
    ) {
        tactical_gains.push("Delivers forced checkmate!".to_owned());
    } else if matches!(
        transition.snapshot.game_status,
        GameStatus::Stalemate | GameStatus::Draw(_)
    ) {
        strategic_effects.push(format!(
            "Results in terminal draw ({}).",
            format_status(transition.snapshot.game_status)
        ));
    }

    for f in &after_report.forks {
        if f.attacker_color == mover_color {
            tactical_gains.push(format!(
                "Creates {} fork on {} hitting {}.",
                piece_label(f.attacker_kind),
                f.attacker_square,
                f.target_squares.join(", ")
            ));
            highlights.insert(f.attacker_square.clone());
        } else {
            let msg = format!(
                "Allows enemy {} fork from {} onto {}.",
                piece_label(f.attacker_kind),
                f.attacker_square,
                f.target_squares.join(", ")
            );
            mistake_reasons.push(msg);
            highlights.insert(f.attacker_square.clone());
        }
    }

    for p in &after_report.pins {
        if p.pinner_color == mover_color {
            tactical_gains.push(format!(
                "Creates {} pin along {}-{} against {}.",
                if p.is_absolute {
                    "absolute"
                } else {
                    "relative"
                },
                p.pinner_square,
                p.pinned_square,
                p.pinned_to_square
            ));
            highlights.insert(p.pinned_square.clone());
        } else if !before_report
            .pins
            .iter()
            .any(|old| old.pinner_square == p.pinner_square && old.pinned_square == p.pinned_square)
        {
            mistake_reasons.push(format!(
                "Walks into {} pin on {} from {}.",
                if p.is_absolute {
                    "absolute"
                } else {
                    "relative"
                },
                p.pinned_square,
                p.pinner_square
            ));
            highlights.insert(p.pinner_square.clone());
            highlights.insert(p.pinned_square.clone());
        }
    }

    let (before_king, after_king, enemy_after_king) = if mover_color == AnalysisColor::White {
        (
            &before_report.white_king_safety,
            &after_report.white_king_safety,
            &after_report.black_king_safety,
        )
    } else {
        (
            &before_report.black_king_safety,
            &after_report.black_king_safety,
            &after_report.white_king_safety,
        )
    };
    let shield_diff =
        i16::from(after_king.pawn_shield_count) - i16::from(before_king.pawn_shield_count);
    let zone_diff =
        i16::from(after_king.attacker_zone_hits) - i16::from(before_king.attacker_zone_hits);
    if shield_diff < 0 {
        let msg = format!(
            "Reduces own king pawn shield by {} pawn(s).",
            shield_diff.abs()
        );
        strategic_effects.push(msg.clone());
        if zone_diff > 0 {
            mistake_reasons.push(format!(
                "{msg} Enemy zone pressure increases by +{zone_diff} hits."
            ));
        }
    } else if shield_diff > 0 {
        strategic_effects.push(format!("Improves own king shield (+{shield_diff})."));
    }

    let before_enemy_king = if opponent_color == AnalysisColor::Black {
        &before_report.black_king_safety
    } else {
        &before_report.white_king_safety
    };
    let enemy_zone_delta = i16::from(enemy_after_king.attacker_zone_hits)
        - i16::from(before_enemy_king.attacker_zone_hits);
    if enemy_zone_delta > 0 {
        strategic_effects.push(format!(
            "Increases attacker pressure near opponent King by +{enemy_zone_delta} square(s)."
        ));
    }

    let before_pawns = if mover_color == AnalysisColor::White {
        &before_report.white_pawn_structure
    } else {
        &before_report.black_pawn_structure
    };
    let after_pawns = if mover_color == AnalysisColor::White {
        &after_report.white_pawn_structure
    } else {
        &after_report.black_pawn_structure
    };
    if after_pawns.passed_pawns.len() > before_pawns.passed_pawns.len() {
        strategic_effects.push(format!(
            "Creates passed pawn(s): {}.",
            after_pawns.passed_pawns.join(", ")
        ));
    }
    if after_pawns.doubled_pawns.len() > before_pawns.doubled_pawns.len() {
        strategic_effects.push("Introduces doubled pawns in own structure.".to_owned());
    }

    let before_win = expected_win_pct_from_score(input.before_score_cp, input.before_mate_in);
    let after_win = expected_win_pct_from_score(input.after_score_cp, input.after_mate_in);
    let (engine_grounded, win_pct_loss, classification) = match (before_win, after_win) {
        (Some(w_before), Some(w_after)) => {
            let mover_before = if mover_color == AnalysisColor::White {
                w_before
            } else {
                100.0 - w_before
            };
            let mover_after = if mover_color == AnalysisColor::White {
                w_after
            } else {
                100.0 - w_after
            };
            let loss = (mover_before - mover_after).max(0.0);
            let cls = classify_win_pct_loss(loss);
            if matches!(
                cls,
                MoveQualityTag::Inaccuracy | MoveQualityTag::Mistake | MoveQualityTag::Blunder
            ) {
                let alt = input
                    .best_alternative_san
                    .as_deref()
                    .map(|san| {
                        if input.best_alternative_pv.is_empty() {
                            format!(" Best engine alternative was {san}.")
                        } else {
                            format!(
                                " Best engine alternative was {san} ({}).",
                                input
                                    .best_alternative_pv
                                    .iter()
                                    .take(4)
                                    .cloned()
                                    .collect::<Vec<_>>()
                                    .join(" ")
                            )
                        }
                    })
                    .unwrap_or_default();
                mistake_reasons.insert(
                    0,
                    format!(
                        "Drops {loss:.1}% expected win probability per {}.{alt}",
                        input.engine_name.as_deref().unwrap_or("Stockfish UCI")
                    ),
                );
            }
            (true, Some((loss * 100.0).round() / 100.0), cls)
        }
        _ => (false, None, MoveQualityTag::StructuralOnly),
    };

    let provenance_tag = if engine_grounded {
        "engine_grounded".to_owned()
    } else {
        "structural_facts_only".to_owned()
    };

    let summary = if let Some(loss) = win_pct_loss {
        format!(
            "{} classified as {} (ΔW {:.1}%). {} tactical gain(s), {} risk/mistake note(s). Provenance: {}.",
            transition.san,
            format_quality_label(classification),
            loss,
            tactical_gains.len(),
            mistake_reasons.len(),
            provenance_tag
        )
    } else {
        format!(
            "{} — structural check complete (Engine Unavailable for ΔW scoring). {} tactical gain(s), {} risk alert(s). Provenance: {}.",
            transition.san,
            tactical_gains.len(),
            mistake_reasons.len(),
            provenance_tag
        )
    };

    Ok(CandidateMoveDiagnosis {
        move_san: transition.san,
        move_uci: transition.uci,
        from: from.to_string(),
        to: to.to_string(),
        resulting_fen: transition.snapshot.fen,
        engine_grounded,
        provenance_tag,
        classification,
        win_pct_loss,
        material_delta_cp,
        exposed_hanging_reasons,
        tactical_gains,
        strategic_effects,
        mistake_reasons,
        summary,
        highlighted_squares: highlights.into_iter().collect(),
    })
}

/// Builds a strict, grounded JSON prompt envelope suitable for optional BYO/LLM adapters.
#[must_use]
pub fn build_llm_coach_prompt(
    fact_sheet: &GroundedCoachFactSheet,
    focus_question: Option<&str>,
    candidate_diagnosis: Option<&CandidateMoveDiagnosis>,
) -> GroundedLlmPromptPayload {
    let system_prompt = "You are a Chess Coach summarizing strictly verified facts from Rust chess_core and analysis_core. \
Rules: (1) NEVER invent legal moves, alter FENs, or guess board coordinates outside the supplied fact bundle. \
(2) NEVER fabricate Stockfish evaluations, centipawns, or depth/nodes when engine_grounded is false; preserve provenance_tag honestly. \
(3) Respond as strict JSON with keys {\"summary\": string, \"key_takeaways\": string[], \"highlighted_squares\": string[]}."
        .to_owned();

    let payload = serde_json::json!({
        "focus_question": focus_question.unwrap_or("overview"),
        "provenance_tag": fact_sheet.provenance_tag,
        "engine_grounded": fact_sheet.engine_grounded,
        "engine_name": fact_sheet.engine_name,
        "fen": fact_sheet.fen,
        "side_to_move": fact_sheet.side_to_move,
        "game_status": fact_sheet.game_status,
        "tactical_alerts": fact_sheet.tactical_alerts,
        "positional_factors": fact_sheet.positional_factors,
        "engine_pv_notes": fact_sheet.engine_pv_notes,
        "highlighted_squares": fact_sheet.highlighted_squares,
        "candidate_diagnosis": candidate_diagnosis,
    });

    GroundedLlmPromptPayload {
        system_prompt,
        user_prompt_json: payload.to_string(),
    }
}

/// Candidate move entry supplied to [`evaluate_gm_thinking_workflow`].
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GmCandidateMoveInput {
    /// Origin square (`"e2"`..`"h8"`).
    pub from: String,
    /// Destination square (`"e4"`..`"h8"`).
    pub to: String,
    /// Optional promotion piece kind.
    #[serde(default)]
    pub promotion: Option<String>,
    /// Optional genuine post-move UCI centipawn score (White perspective).
    #[serde(default)]
    pub after_score_cp: Option<i32>,
    /// Optional genuine post-move UCI mate distance.
    #[serde(default)]
    pub after_mate_in: Option<i32>,
}

/// Single verified opponent forcing reply or counterplay resource after a candidate move.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct OpponentReplyResource {
    /// Authoritative FIDE SAN of opponent's reply.
    pub reply_san: String,
    /// Canonical UCI notation of opponent's reply.
    pub reply_uci: String,
    /// Opponent origin square.
    pub from: String,
    /// Opponent destination square.
    pub to: String,
    /// True if the reply gives check (or checkmate).
    pub is_check: bool,
    /// True if the reply delivers immediate checkmate.
    pub is_checkmate: bool,
    /// True if the reply captures an opposing piece or pawn.
    pub is_capture: bool,
    /// Human-readable resource note grounded strictly in `chess_core`.
    pub resource_note: String,
}

/// Step 2 + Step 3 evaluation for one candidate move inside Think-Like-a-GM mode.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct GmCandidateOutcome {
    /// Structural, tactical, and (when available) genuine UCI diagnosis of the candidate move.
    pub diagnosis: CandidateMoveDiagnosis,
    /// Top opponent forcing checks, checkmates, captures, or promotions after this candidate.
    pub opponent_resources: Vec<OpponentReplyResource>,
    /// True iff zero critical blunder warnings or hanging-piece regressions remain.
    pub blunder_check_passed: bool,
    /// Concise pre-commit warnings (checkmate allowed, hanging piece left en prise, or engine blunder).
    pub blunder_warnings: Vec<String>,
}

/// Input packet for evaluating the 4-step Think-Like-a-GM structured workflow.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct GmWorkflowInput {
    /// Authoritative current FEN.
    pub fen: String,
    /// Candidate moves (1..=5) chosen by the learner in Step 2.
    pub candidates: Vec<GmCandidateMoveInput>,
    /// Selected final move UCI for Step 4 pre-commit blunder check (defaults to first candidate).
    #[serde(default)]
    pub chosen_uci: Option<String>,
    /// Optional genuine pre-move UCI centipawn score.
    #[serde(default)]
    pub before_score_cp: Option<i32>,
    /// Optional genuine pre-move UCI mate distance.
    #[serde(default)]
    pub before_mate_in: Option<i32>,
    /// Verified UCI engine name when engine scores/PVs are attached.
    #[serde(default)]
    pub engine_name: Option<String>,
    /// Genuine UCI PV lines for Step 1 scan grounding.
    #[serde(default)]
    pub pv_lines: Vec<GroundedPvSummary>,
}

/// Complete 4-step Think-Like-a-GM structured workflow evaluation report.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct GmWorkflowReport {
    /// Strict honesty provenance (`"engine_grounded"` vs `"structural_facts_only"`).
    pub provenance_tag: String,
    /// Step 1: Verified baseline scan of current threats, pins, forks, and king safety.
    pub scan_fact_sheet: GroundedCoachFactSheet,
    /// Step 2 & Step 3: Per-candidate diagnostics + verified opponent forcing resources.
    pub candidate_outcomes: Vec<GmCandidateOutcome>,
    /// Selected final candidate UCI evaluated in Step 4.
    pub chosen_move_uci: String,
    /// True iff Step 4 blunder check found zero critical tactical/engine failures.
    pub blunder_check_passed: bool,
    /// Step 4 warnings for the chosen move.
    pub blunder_warnings: Vec<String>,
    /// Final pre-commit GM recommendation grounded strictly in Rust facts.
    pub recommendation: String,
    /// Highlighted squares relevant to chosen move and opponent resources.
    pub highlighted_squares: Vec<String>,
}

fn collect_opponent_resources(resulting_fen: &str) -> Result<Vec<OpponentReplyResource>, String> {
    let sess = GameSession::from_fen(resulting_fen)
        .map_err(|e| format!("failed to inspect resulting FEN for opponent replies: {e:?}"))?;
    let legal = sess
        .legal_moves()
        .map_err(|e| format!("failed to list opponent legal moves: {e:?}"))?;

    let mut scored: Vec<(u8, OpponentReplyResource)> = Vec::new();
    for m in legal {
        let mut branch = sess.clone();
        let tr = branch
            .apply_move(MoveIntent {
                expected_epoch: 0,
                from: m.from,
                to: m.to,
                promotion: m.promotion,
            })
            .map_err(|e| format!("opponent reply application failed: {e:?}"))?;
        let is_checkmate = matches!(tr.snapshot.game_status, GameStatus::Checkmate { .. });
        let is_check = tr.snapshot.in_check;
        let is_capture = m.capture_square.is_some();
        let is_promo = m.promotion.is_some();

        if !is_checkmate && !is_check && !is_capture && !is_promo {
            continue;
        }
        let severity: u8 = if is_checkmate {
            4
        } else if is_check && is_capture {
            3
        } else if is_check || is_promo {
            2
        } else {
            1
        };
        let mut tags = Vec::new();
        if is_checkmate {
            tags.push("CHECKMATE");
        } else if is_check {
            tags.push("check");
        }
        if is_capture {
            tags.push("capture");
        }
        if is_promo {
            tags.push("promotion");
        }
        let resource_note = format!("{} ({})", tr.san, tags.join(" + "));
        scored.push((
            severity,
            OpponentReplyResource {
                reply_san: tr.san,
                reply_uci: tr.uci,
                from: m.from.to_algebraic(),
                to: m.to.to_algebraic(),
                is_check,
                is_checkmate,
                is_capture,
                resource_note,
            },
        ));
    }

    scored.sort_by(|a, b| {
        b.0.cmp(&a.0)
            .then_with(|| a.1.reply_uci.cmp(&b.1.reply_uci))
    });
    Ok(scored.into_iter().take(6).map(|(_, r)| r).collect())
}

/// Evaluates the 4-step Think-Like-a-GM protocol (`Scan -> Candidates -> Opponent Resources -> Blunder Check`).
pub fn evaluate_gm_thinking_workflow(input: &GmWorkflowInput) -> Result<GmWorkflowReport, String> {
    if input.candidates.is_empty() {
        return Err("Think-Like-a-GM workflow requires at least 1 candidate move.".to_owned());
    }
    if input.candidates.len() > 5 {
        return Err("Think-Like-a-GM workflow accepts at most 5 candidate moves.".to_owned());
    }

    let scan_fact_sheet =
        build_grounded_fact_sheet(&input.fen, input.engine_name.as_deref(), &input.pv_lines)
            .map_err(|e| format!("failed to scan position for GM workflow: {e:?}"))?;

    let top_alt_san = input
        .pv_lines
        .first()
        .and_then(|pv| pv.pv_moves.first())
        .cloned();
    let top_alt_pv = input
        .pv_lines
        .first()
        .map(|pv| pv.pv_moves.clone())
        .unwrap_or_default();

    let mut outcomes = Vec::with_capacity(input.candidates.len());
    for cand in &input.candidates {
        let diag = diagnose_candidate_move(
            &input.fen,
            &CandidateMoveEvalInput {
                from: cand.from.clone(),
                to: cand.to.clone(),
                promotion: cand.promotion.clone(),
                before_score_cp: input.before_score_cp,
                before_mate_in: input.before_mate_in,
                after_score_cp: cand.after_score_cp,
                after_mate_in: cand.after_mate_in,
                engine_name: input.engine_name.clone(),
                best_alternative_san: top_alt_san.clone(),
                best_alternative_pv: top_alt_pv.clone(),
            },
        )?;

        let opponent_resources = collect_opponent_resources(&diag.resulting_fen)?;
        let mut blunder_warnings = diag.mistake_reasons.clone();

        for reply in &opponent_resources {
            if reply.is_checkmate {
                blunder_warnings.insert(
                    0,
                    format!("Allows immediate checkmate reply: {}!", reply.reply_san),
                );
            } else if reply.is_capture && reply.to == diag.to {
                let already_noted = blunder_warnings.iter().any(|w| w.contains(&diag.to));
                if !already_noted {
                    blunder_warnings.push(format!(
                        "Opponent can immediately challenge destination square {} with {}.",
                        diag.to, reply.reply_san
                    ));
                }
            }
        }

        let fatal_engine_drop = matches!(
            diag.classification,
            MoveQualityTag::Mistake | MoveQualityTag::Blunder
        );
        let allows_mate = opponent_resources.iter().any(|r| r.is_checkmate);
        let leaves_hanging = !diag.exposed_hanging_reasons.is_empty();
        let blunder_check_passed = !allows_mate
            && !leaves_hanging
            && !fatal_engine_drop
            && diag.mistake_reasons.is_empty();

        outcomes.push(GmCandidateOutcome {
            diagnosis: diag,
            opponent_resources,
            blunder_check_passed,
            blunder_warnings,
        });
    }

    let requested_uci = input
        .chosen_uci
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty());
    let chosen = match requested_uci {
        Some(target) => outcomes
            .iter()
            .find(|o| o.diagnosis.move_uci == target)
            .ok_or_else(|| format!("chosen_uci '{target}' was not among submitted candidates."))?,
        None => &outcomes[0],
    };

    let any_engine_grounded =
        scan_fact_sheet.engine_grounded || outcomes.iter().any(|o| o.diagnosis.engine_grounded);
    let provenance_tag = if any_engine_grounded {
        "engine_grounded".to_owned()
    } else {
        "structural_facts_only".to_owned()
    };

    let mut highlights: BTreeSet<String> = chosen
        .diagnosis
        .highlighted_squares
        .iter()
        .cloned()
        .collect();
    for r in chosen.opponent_resources.iter().take(3) {
        highlights.insert(r.from.clone());
        highlights.insert(r.to.clone());
    }

    let recommendation = if chosen.blunder_check_passed {
        format!(
            "Blunder check PASSED for {} ({} opponent forcing replies scanned). Safe to commit.",
            chosen.diagnosis.move_san,
            chosen.opponent_resources.len()
        )
    } else {
        format!(
            "Blunder check FLAGGED {} risk(s) on {} — review opponent resources before committing.",
            chosen.blunder_warnings.len(),
            chosen.diagnosis.move_san
        )
    };

    Ok(GmWorkflowReport {
        provenance_tag,
        scan_fact_sheet,
        candidate_outcomes: outcomes.clone(),
        chosen_move_uci: chosen.diagnosis.move_uci.clone(),
        blunder_check_passed: chosen.blunder_check_passed,
        blunder_warnings: chosen.blunder_warnings.clone(),
        recommendation,
        highlighted_squares: highlights.into_iter().collect(),
    })
}

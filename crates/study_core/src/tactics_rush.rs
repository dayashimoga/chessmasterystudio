//! Timed Tactical Modes (`Puzzle Rush` 3m / 5m & `Survival` 3-strikes) integrated
//! directly with FSRS v4.5 spaced repetition and Mistake DNA telemetry (`Subphase 15.1.2`).
//!
//! All tactical puzzles compile directly from `builtin_curriculum_modules()`
//! (`chess_core`-verified FENs, FIDE legality, and solution sequences).

#![forbid(unsafe_code)]

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use crate::adaptive::{
    analyze_mistake_dna_profile, rank_adaptive_review_queue, recommend_fsrs_rating_from_attempt,
    schedule_fsrs_review, AdaptiveQueueItem, FsrsCardState, FsrsParameters, GamePhaseBucket,
    MistakeDnaProfile, StudyTelemetryEvent,
};
use crate::curriculum::{builtin_curriculum_modules, ItemKind};

/// Available timed tactical drill modes (`Subphase 15.1.2`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TimedTacticsMode {
    /// 3-minute countdown timed Puzzle Rush (`180`s, up to `3` strikes).
    #[serde(rename = "rush_3m")]
    Rush3m,
    /// 5-minute countdown timed Puzzle Rush (`300`s, up to `3` strikes).
    #[serde(rename = "rush_5m")]
    Rush5m,
    /// Untimed Survival ladder ending after `3` strikes.
    Survival,
}

impl TimedTacticsMode {
    /// Canonical lowercase wire key.
    #[must_use]
    pub const fn wire_name(self) -> &'static str {
        match self {
            Self::Rush3m => "rush_3m",
            Self::Rush5m => "rush_5m",
            Self::Survival => "survival",
        }
    }

    /// Time budget in seconds (`0` for untimed Survival).
    #[must_use]
    pub const fn duration_seconds(self) -> u32 {
        match self {
            Self::Rush3m => 180,
            Self::Rush5m => 300,
            Self::Survival => 0,
        }
    }

    /// Maximum allowed wrong puzzle attempts before ending the run.
    #[must_use]
    pub const fn max_strikes(self) -> u8 {
        3
    }

    /// Human-readable mode title.
    #[must_use]
    pub const fn display_title(self) -> &'static str {
        match self {
            Self::Rush3m => "3-Min Puzzle Rush",
            Self::Rush5m => "5-Min Puzzle Rush",
            Self::Survival => "Survival (3 Strikes)",
        }
    }
}

/// Difficulty-sorted tactical puzzle descriptor compiled strictly from built-in curriculum.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct TacticalLadderPuzzle {
    /// Source curriculum module ID (`"t4_pins_01"`, etc.).
    pub module_id: String,
    /// Curriculum item ID within `module_id`.
    pub item_id: String,
    /// Canonical FSRS card key (`"rush:<module_id>:<item_id>"`).
    pub card_id: String,
    /// Curriculum difficulty tier (`1..=9`).
    pub tier: u8,
    /// Module title shown after/around solve.
    pub title: String,
    /// Concise goal string (`"win_material"`, `"checkmate"`, etc.).
    pub goal: Option<String>,
    /// Normalized Mistake DNA motif axis (`"pin"`, `"fork"`, `"endgame_technique"`, etc.).
    pub motif: String,
    /// Game phase classification (`opening`, `middlegame`, `endgame`).
    pub phase: GamePhaseBucket,
    /// Verified starting FEN from `chess_core`.
    pub initial_fen: String,
}

/// Recorded outcome for one puzzle inside a Puzzle Rush / Survival session.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct TimedTacticalAttempt {
    /// Curriculum module ID.
    pub module_id: String,
    /// Curriculum item ID.
    pub item_id: String,
    /// Normalized Mistake DNA motif axis.
    pub motif: String,
    /// Game phase bucket.
    pub phase: GamePhaseBucket,
    /// True if puzzle solution completed without strikeout.
    pub solved: bool,
    /// Count of wrong FIDE moves made on this puzzle.
    #[serde(default)]
    pub wrong_moves: u32,
    /// Time spent solving or failing this puzzle (milliseconds).
    #[serde(default)]
    pub solve_time_ms: u32,
    /// Progressive hints requested (`0` typically in rush).
    #[serde(default)]
    pub hints_used: u8,
}

/// Request payload for [`evaluate_timed_tactical_run`].
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TimedTacticalRunRequest {
    /// Mode played (`rush_3m`, `rush_5m`, `survival`).
    pub mode: TimedTacticsMode,
    /// Active study day epoch for FSRS scheduling & Mistake DNA.
    pub current_day: u32,
    /// Total elapsed wall time of run (milliseconds).
    pub elapsed_ms: u32,
    /// Ordered puzzle attempts completed in the run.
    #[serde(default)]
    pub attempts: Vec<TimedTacticalAttempt>,
    /// Existing persistent FSRS cards to update in place.
    #[serde(default)]
    pub existing_cards: Vec<FsrsCardState>,
    /// Existing telemetry history to merge new puzzle events into.
    #[serde(default)]
    pub existing_events: Vec<StudyTelemetryEvent>,
    /// Maximum prioritized queue items returned.
    #[serde(default = "default_queue_limit")]
    pub max_queue_items: usize,
}

const fn default_queue_limit() -> usize {
    24
}

/// Authoritative Rust output summarizing a finished Timed Tactical run and updating FSRS + Mistake DNA.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TimedTacticalRunSummary {
    /// Mode played.
    pub mode: TimedTacticsMode,
    /// Total solved puzzles.
    pub solved_count: usize,
    /// Total failed puzzles (strikes incurred).
    pub failed_count: usize,
    /// Best consecutive clean-solve streak achieved.
    pub best_streak: usize,
    /// Solve accuracy percentage (`0..=100`).
    pub accuracy_pct: u8,
    /// Elapsed run time (milliseconds).
    pub elapsed_ms: u32,
    /// Solve pace in solved puzzles per minute (0 when `elapsed_ms == 0`).
    pub puzzles_per_minute: f64,
    /// Newly emitted telemetry events for persistence.
    pub recorded_events: Vec<StudyTelemetryEvent>,
    /// Updated full FSRS card set ready for SQLite/WebStorage persistence.
    pub updated_cards: Vec<FsrsCardState>,
    /// Recomputed Mistake DNA profile after ingesting run events.
    pub updated_profile: MistakeDnaProfile,
    /// Recomputed prioritized FSRS queue after ingesting run events.
    pub updated_queue: Vec<AdaptiveQueueItem>,
    /// Concise headline summary for UI feedback.
    pub summary: String,
}

fn infer_motif_and_phase(
    module_id: &str,
    tier: u8,
    concepts: &[String],
) -> (String, GamePhaseBucket) {
    let joined = format!("{} {}", module_id, concepts.join(" ")).to_ascii_lowercase();
    let motif = if joined.contains("pin") {
        "pin"
    } else if joined.contains("fork") || joined.contains("skewer") {
        "fork"
    } else if joined.contains("discovered") || joined.contains("deflection") {
        "discovered_attack"
    } else if joined.contains("opposition") {
        "endgame_opposition"
    } else if joined.contains("rook_endgame")
        || joined.contains("fortress")
        || joined.contains("endgame")
    {
        "endgame_technique"
    } else if joined.contains("prophylaxis") {
        "prophylaxis"
    } else if joined.contains("outpost") || joined.contains("weak_square") {
        "outpost"
    } else if joined.contains("pawn_break") || joined.contains("pawn_structure") {
        "pawn_structure"
    } else if joined.contains("calc") {
        "calculation"
    } else if joined.contains("trap") || joined.contains("opening") {
        "opening"
    } else if joined.contains("checkmate") || joined.contains("mate") {
        "checkmate"
    } else {
        "tactics"
    }
    .to_owned();

    let phase = if tier <= 3 {
        GamePhaseBucket::Opening
    } else if motif.contains("endgame") {
        GamePhaseBucket::Endgame
    } else {
        GamePhaseBucket::Middlegame
    };
    (motif, phase)
}

/// Builds the full difficulty-ordered timed tactical ladder from `builtin_curriculum_modules()`.
pub fn build_timed_tactical_ladder() -> Result<Vec<TacticalLadderPuzzle>, String> {
    let modules = builtin_curriculum_modules()
        .map_err(|e| format!("failed to compile built-in tactical ladder: {e:?}"))?;
    let mut sorted_modules: Vec<_> = modules.iter().collect();
    sorted_modules.sort_by_key(|m| (m.tier, m.module_id.as_str()));

    let mut ladder = Vec::new();
    for m in sorted_modules {
        let (motif, phase) = infer_motif_and_phase(&m.module_id, m.tier, &m.concepts);
        for item in &m.items {
            if item.kind == ItemKind::GuidedDemo {
                continue;
            }
            ladder.push(TacticalLadderPuzzle {
                module_id: m.module_id.clone(),
                item_id: item.id.clone(),
                card_id: format!("rush:{}:{}", m.module_id, item.id),
                tier: m.tier,
                title: m.title.clone(),
                goal: item.goal.clone(),
                motif: motif.clone(),
                phase,
                initial_fen: item.initial_snapshot.fen.clone(),
            });
        }
    }
    Ok(ladder)
}

/// Grades/ingests a completed Puzzle Rush or Survival run directly into FSRS v4.5
/// and Mistake DNA telemetry using authoritative `study_core::adaptive` algorithms.
pub fn evaluate_timed_tactical_run(
    request: &TimedTacticalRunRequest,
) -> Result<TimedTacticalRunSummary, String> {
    let ladder = build_timed_tactical_ladder()?;
    let valid_keys: BTreeMap<(&str, &str), &TacticalLadderPuzzle> = ladder
        .iter()
        .map(|p| ((p.module_id.as_str(), p.item_id.as_str()), p))
        .collect();

    let mut card_map: BTreeMap<String, FsrsCardState> = request
        .existing_cards
        .iter()
        .cloned()
        .map(|c| (c.card_id.clone(), c))
        .collect();
    let mut all_events = request.existing_events.clone();
    let mut recorded_events = Vec::with_capacity(request.attempts.len());
    let params = FsrsParameters::default();

    let mut solved_count = 0usize;
    let mut failed_count = 0usize;
    let mut current_streak = 0usize;
    let mut best_streak = 0usize;
    let base_idx = all_events.len();

    for (i, att) in request.attempts.iter().enumerate() {
        let Some(puzzle) = valid_keys.get(&(att.module_id.as_str(), att.item_id.as_str())) else {
            return Err(format!(
                "unknown tactical puzzle '{}:{}' in timed run",
                att.module_id, att.item_id
            ));
        };

        let clean_solve = att.solved && att.wrong_moves == 0;
        if att.solved {
            solved_count += 1;
            if clean_solve {
                current_streak += 1;
                best_streak = best_streak.max(current_streak);
            } else {
                current_streak = 0;
            }
        } else {
            failed_count += 1;
            current_streak = 0;
        }

        let rating = recommend_fsrs_rating_from_attempt(
            att.solved,
            att.solve_time_ms,
            u32::from(att.hints_used),
            att.wrong_moves,
        );
        let existing = card_map.get(&puzzle.card_id).cloned().unwrap_or_else(|| {
            FsrsCardState::new(&puzzle.card_id, &puzzle.motif, request.current_day)
        });
        let scheduled = schedule_fsrs_review(&existing, rating, request.current_day, &params)?;
        card_map.insert(puzzle.card_id.clone(), scheduled.updated_card);

        let severity = if !att.solved {
            16.0
        } else if att.wrong_moves > 0 {
            6.5
        } else {
            0.0
        };
        let event = StudyTelemetryEvent {
            event_id: format!(
                "{}_d{}_{}",
                request.mode.wire_name(),
                request.current_day,
                base_idx + i + 1
            ),
            phase: att.phase,
            motif: if att.motif.trim().is_empty() {
                puzzle.motif.clone()
            } else {
                att.motif.trim().to_ascii_lowercase()
            },
            correct: clean_solve,
            severity_win_loss_pct: severity,
            solve_time_ms: att.solve_time_ms,
            hints_used: u32::from(att.hints_used),
            recorded_day: request.current_day,
        };
        all_events.push(event.clone());
        recorded_events.push(event);
    }

    let total_attempts = request.attempts.len();
    let accuracy_pct = (solved_count * 100)
        .checked_div(total_attempts)
        .map_or(0, |v| u8::try_from(v).unwrap_or(100));
    let puzzles_per_minute = if request.elapsed_ms == 0 || solved_count == 0 {
        0.0
    } else {
        let raw = (solved_count as f64) * 60_000.0 / f64::from(request.elapsed_ms);
        (raw * 100.0).round() / 100.0
    };

    let updated_cards: Vec<FsrsCardState> = card_map.into_values().collect();
    let updated_profile = analyze_mistake_dna_profile(&all_events);
    let max_items = if request.max_queue_items == 0 {
        24
    } else {
        request.max_queue_items
    };
    let updated_queue = rank_adaptive_review_queue(
        &updated_cards,
        &updated_profile,
        request.current_day,
        max_items,
    );

    let weak_note = updated_profile
        .dominant_weakness_motif
        .as_deref()
        .map(|m| format!(" Top Mistake DNA focus: {m}."))
        .unwrap_or_default();

    let summary = format!(
        "{} finished: {solved_count} solved, {failed_count} strike(s), streak {best_streak} ({accuracy_pct}% accuracy).{weak_note}",
        request.mode.display_title()
    );

    Ok(TimedTacticalRunSummary {
        mode: request.mode,
        solved_count,
        failed_count,
        best_streak,
        accuracy_pct,
        elapsed_ms: request.elapsed_ms,
        puzzles_per_minute,
        recorded_events,
        updated_cards,
        updated_profile,
        updated_queue,
        summary,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn builds_difficulty_ordered_ladder_across_tiers() {
        let Ok(ladder) = build_timed_tactical_ladder() else {
            panic!("build_timed_tactical_ladder failed");
        };
        assert!(ladder.len() >= 25);
        for pair in ladder.windows(2) {
            assert!(pair[0].tier <= pair[1].tier);
        }
    }

    #[test]
    fn ingests_puzzle_rush_attempts_into_fsrs_and_mistake_dna() {
        let Ok(ladder) = build_timed_tactical_ladder() else {
            panic!("ladder failed");
        };
        let solved_puzzle = ladder
            .iter()
            .find(|p| p.module_id == "t2_checkmates_01")
            .unwrap_or(&ladder[0]);
        let failed_pin = ladder
            .iter()
            .find(|p| p.motif == "pin")
            .unwrap_or(&ladder[1]);

        let req = TimedTacticalRunRequest {
            mode: TimedTacticsMode::Rush3m,
            current_day: 14,
            elapsed_ms: 45_000,
            attempts: vec![
                TimedTacticalAttempt {
                    module_id: solved_puzzle.module_id.clone(),
                    item_id: solved_puzzle.item_id.clone(),
                    motif: solved_puzzle.motif.clone(),
                    phase: solved_puzzle.phase,
                    solved: true,
                    wrong_moves: 0,
                    solve_time_ms: 2_800,
                    hints_used: 0,
                },
                TimedTacticalAttempt {
                    module_id: failed_pin.module_id.clone(),
                    item_id: failed_pin.item_id.clone(),
                    motif: failed_pin.motif.clone(),
                    phase: failed_pin.phase,
                    solved: false,
                    wrong_moves: 1,
                    solve_time_ms: 19_000,
                    hints_used: 0,
                },
            ],
            existing_cards: Vec::new(),
            existing_events: Vec::new(),
            max_queue_items: 12,
        };

        let Ok(res) = evaluate_timed_tactical_run(&req) else {
            panic!("evaluate_timed_tactical_run failed");
        };
        assert_eq!(res.solved_count, 1);
        assert_eq!(res.failed_count, 1);
        assert_eq!(res.best_streak, 1);
        assert_eq!(res.accuracy_pct, 50);
        assert_eq!(res.recorded_events.len(), 2);
        assert_eq!(res.updated_cards.len(), 2);
        assert_eq!(
            res.updated_profile.dominant_weakness_motif.as_deref(),
            Some("pin")
        );
        // Missed pin puzzle must be ranked ahead of solved mate puzzle in next-day FSRS queue.
        assert_eq!(res.updated_queue[0].card_id, failed_pin.card_id);
    }
}

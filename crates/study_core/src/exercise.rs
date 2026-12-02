//! Authoritative interactive exercise engine, progressive hint reveal, wrong-move
//! diagnosis, and mastery checkpoint grading (`CURRICULUM.md` §1 & §3).

use std::collections::BTreeMap;

use chess_core::{
    BoardSnapshot, CommittedTransition, GameSession, LegalMove, MoveIntent, PieceKind, Square,
    StudioError,
};
use serde::{Deserialize, Serialize};

use crate::curriculum::{
    CheckpointSpec, CompiledCurriculumItem, CompiledCurriculumModule, CurriculumError, HintSpec,
    ItemKind,
};

/// Result status returned when evaluating a candidate learner exercise move.
#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum ExerciseOutcomeKind {
    /// Learner played a winning line move; opponent auto-replied (or further moves needed).
    CorrectStep,
    /// Learner completed the full exercise solution sequence.
    Solved,
    /// FIDE-legal move outside all valid solution lines.
    Incorrect,
    /// FIDE-illegal move rejected cleanly by `chess_core`.
    IllegalMove,
}

/// Snapshot & progress state of an active [`ExerciseSession`].
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ExerciseStateReport {
    /// Module identifier.
    pub module_id: String,
    /// Exercise item identifier.
    pub item_id: String,
    /// Exercise kind.
    pub kind: ItemKind,
    /// Objective label (e.g., `"win_material"`, `"checkmate"`).
    pub goal: Option<String>,
    /// Current authoritative `BoardSnapshot`.
    pub snapshot: BoardSnapshot,
    /// Authoritative FIDE legal moves at `snapshot`.
    pub legal_moves: Vec<LegalMove>,
    /// Revealed progressive hints in level order.
    pub hints_revealed: Vec<HintSpec>,
    /// Total hints available on this item.
    pub total_hints_available: u8,
    /// Maximum hints allowed by module checkpoint rules (if configured).
    pub max_hints_allowed: Option<u8>,
    /// Number of incorrect legal moves attempted so far.
    pub wrong_attempts: u32,
    /// Current accuracy percentage (`0..=100`).
    pub accuracy_pct: u8,
    /// True once a full solution line or alternative has been completed.
    pub completed: bool,
    /// True when completed without exceeding penalty bounds (wrong attempts > 0 lowers accuracy).
    pub passed: bool,
    /// Human-readable status feedback.
    pub last_feedback: Option<String>,
    /// Specific diagnosis matched from `mistake_diagnoses` on wrong attempts.
    pub last_diagnosis: Option<String>,
    /// Union of squares highlighted by currently revealed hints.
    pub hint_highlights: Vec<String>,
}

/// Result of submitting one move to an active [`ExerciseSession`].
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ExerciseMoveResult {
    /// Whether the move matched a valid solution line (`CorrectStep` / `Solved`).
    pub accepted: bool,
    /// Fine-grained evaluation classification.
    pub outcome: ExerciseOutcomeKind,
    /// Updated exercise session state.
    pub state: ExerciseStateReport,
    /// Learner's animated move transition when `accepted == true`.
    pub learner_transition: Option<CommittedTransition>,
    /// Optional automatic opponent reply transition along the solution line.
    pub opponent_reply_transition: Option<CommittedTransition>,
}

/// Summary record for a single item submitted toward a [`CheckpointEvaluation`].
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ItemAttemptSummary {
    /// Curriculum item ID.
    pub item_id: String,
    /// Whether the item was solved cleanly.
    pub completed: bool,
    /// Item accuracy score (`0..=100`).
    pub accuracy_pct: u8,
    /// Hints revealed on this item.
    pub hints_used: u8,
}

/// Graded mastery checkpoint evaluation (`CURRICULUM.md` §3).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CheckpointEvaluation {
    /// Module ID being evaluated.
    pub module_id: String,
    /// True only if all required items completed cleanly meeting `min_accuracy_pct` and `max_hints_allowed`.
    pub passed: bool,
    /// Aggregate accuracy percentage across evaluated items (`0..=100`).
    pub accuracy_pct: u8,
    /// Required accuracy threshold (`1..=100`).
    pub min_accuracy_pct: u8,
    /// Count of items solved.
    pub items_passed: usize,
    /// Total required checkpoint items.
    pub items_total: usize,
    /// Total progressive hints revealed across evaluated items.
    pub total_hints_used: u8,
    /// Maximum hints allowed by checkpoint policy.
    pub max_hints_allowed: u8,
    /// Summary explanation message.
    pub summary: String,
}

/// Authoritative stateful exercise runner backed exclusively by `chess_core::GameSession`.
#[derive(Debug, Clone)]
pub struct ExerciseSession {
    module_id: String,
    item_id: String,
    kind: ItemKind,
    goal: Option<String>,
    game: GameSession,
    candidate_lines: Vec<Vec<String>>,
    played_uci: Vec<String>,
    all_hints: Vec<HintSpec>,
    hints_revealed_count: usize,
    max_hints_allowed: Option<u8>,
    wrong_attempts: u32,
    completed: bool,
    mistake_diagnoses: BTreeMap<String, String>,
    last_feedback: Option<String>,
    last_diagnosis: Option<String>,
}

impl ExerciseSession {
    /// Creates an active [`ExerciseSession`] for `item_id` within `module`.
    pub fn start(
        module: &CompiledCurriculumModule,
        item_id: &str,
    ) -> Result<Self, CurriculumError> {
        let item = module
            .items
            .iter()
            .find(|it| it.id == item_id)
            .ok_or_else(|| {
                CurriculumError::InvalidField(format!(
                    "item '{item_id}' not found in module '{}'",
                    module.module_id
                ))
            })?;

        Self::from_item(
            module.module_id.clone(),
            item,
            module.checkpoint.as_ref().map(|c| c.max_hints_allowed),
        )
    }

    /// Creates an active [`ExerciseSession`] directly from a [`CompiledCurriculumItem`].
    pub fn from_item(
        module_id: String,
        item: &CompiledCurriculumItem,
        max_hints_allowed: Option<u8>,
    ) -> Result<Self, CurriculumError> {
        let game = GameSession::from_fen(&item.fen).map_err(CurriculumError::ChessCore)?;
        let mut candidate_lines = item.solution_lines_uci.clone();
        candidate_lines.extend(item.acceptable_alternatives_uci.iter().cloned());

        if candidate_lines.is_empty() {
            return Err(CurriculumError::InvalidField(format!(
                "exercise item '{}' has no compiled solution lines",
                item.id
            )));
        }

        let mut sorted_hints = item.hints.clone();
        sorted_hints.sort_by_key(|h| h.level);

        Ok(Self {
            module_id,
            item_id: item.id.clone(),
            kind: item.kind,
            goal: item.goal.clone(),
            game,
            candidate_lines,
            played_uci: Vec::new(),
            all_hints: sorted_hints,
            hints_revealed_count: 0,
            max_hints_allowed,
            wrong_attempts: 0,
            completed: false,
            mistake_diagnoses: item.mistake_diagnoses.clone(),
            last_feedback: Some(trainer_initial_prompt(item.kind).to_owned()),
            last_diagnosis: None,
        })
    }

    /// Computes accuracy percentage (`100` for clean 1st-attempt solve; penalized by wrong attempts & hints).
    pub fn accuracy_pct(&self) -> u8 {
        let penalty = self.wrong_attempts.saturating_mul(25)
            + u32::try_from(self.hints_revealed_count)
                .unwrap_or(10)
                .saturating_mul(10);
        if penalty >= 100 {
            0
        } else {
            (100 - penalty) as u8
        }
    }

    /// Builds a snapshot of current progress, revealed hints, and authoritative legal moves.
    pub fn state_report(&self) -> Result<ExerciseStateReport, StudioError> {
        let snapshot = self.game.snapshot()?;
        let legal_moves = if self.completed {
            Vec::new()
        } else {
            self.game.legal_moves()?
        };
        let revealed = self.all_hints[..self.hints_revealed_count].to_vec();
        let mut hint_highlights = Vec::new();
        for hint in &revealed {
            for sq in &hint.highlights {
                if !hint_highlights.contains(sq) {
                    hint_highlights.push(sq.clone());
                }
            }
        }

        Ok(ExerciseStateReport {
            module_id: self.module_id.clone(),
            item_id: self.item_id.clone(),
            kind: self.kind,
            goal: self.goal.clone(),
            snapshot,
            legal_moves,
            hints_revealed: revealed,
            total_hints_available: self.all_hints.len().min(u8::MAX as usize) as u8,
            max_hints_allowed: self.max_hints_allowed,
            wrong_attempts: self.wrong_attempts,
            accuracy_pct: self.accuracy_pct(),
            completed: self.completed,
            passed: self.completed && self.accuracy_pct() > 0,
            last_feedback: self.last_feedback.clone(),
            last_diagnosis: self.last_diagnosis.clone(),
            hint_highlights,
        })
    }

    /// Reveals the next progressive hint tier (capped by available hints and optional limit).
    pub fn reveal_next_hint(
        &mut self,
        override_limit: Option<u8>,
    ) -> Result<ExerciseStateReport, CurriculumError> {
        let cap = override_limit
            .or(self.max_hints_allowed)
            .map(usize::from)
            .unwrap_or(self.all_hints.len())
            .min(self.all_hints.len());

        if self.hints_revealed_count < cap {
            self.hints_revealed_count += 1;
            let text = self.all_hints[self.hints_revealed_count - 1].text.clone();
            self.last_feedback = Some(format!("Hint {}: {text}", self.hints_revealed_count));
        } else if self.all_hints.is_empty() {
            self.last_feedback = Some("No progressive hints configured for this item.".to_owned());
        } else {
            self.last_feedback = Some("All allowed progressive hints revealed.".to_owned());
        }

        self.state_report().map_err(CurriculumError::ChessCore)
    }

    /// Evaluates one learner move `(from, to, promotion)` strictly against FIDE legality & solution lines.
    pub fn submit_move(
        &mut self,
        from: &str,
        to: &str,
        promotion: Option<PieceKind>,
    ) -> Result<ExerciseMoveResult, CurriculumError> {
        if self.completed {
            return Ok(ExerciseMoveResult {
                accepted: true,
                outcome: ExerciseOutcomeKind::Solved,
                state: self.state_report().map_err(CurriculumError::ChessCore)?,
                learner_transition: None,
                opponent_reply_transition: None,
            });
        }

        let from_sq = Square::from_algebraic(from.trim())
            .map_err(|_| CurriculumError::InvalidSquare(from.to_owned()))?;
        let to_sq = Square::from_algebraic(to.trim())
            .map_err(|_| CurriculumError::InvalidSquare(to.to_owned()))?;

        let mut test_session = self.game.clone();
        let intent = MoveIntent {
            expected_epoch: test_session.epoch(),
            from: from_sq,
            to: to_sq,
            promotion,
        };

        let transition = match test_session.apply_move(intent) {
            Ok(tr) => tr,
            Err(err) => {
                self.last_feedback = Some(format!("Illegal move: {err:?}"));
                self.last_diagnosis = None;
                return Ok(ExerciseMoveResult {
                    accepted: false,
                    outcome: ExerciseOutcomeKind::IllegalMove,
                    state: self.state_report().map_err(CurriculumError::ChessCore)?,
                    learner_transition: None,
                    opponent_reply_transition: None,
                });
            }
        };

        let uci = transition.uci.to_ascii_lowercase();
        let next_ply_index = self.played_uci.len();
        let matching_line_idx = self.candidate_lines.iter().position(|line| {
            line.len() > next_ply_index
                && line[..next_ply_index] == self.played_uci[..]
                && line[next_ply_index] == uci
        });

        let Some(line_idx) = matching_line_idx else {
            // Valid FIDE move, but does not solve the exercise: leave board unchanged for retry
            self.wrong_attempts = self.wrong_attempts.saturating_add(1);
            let diagnosis = self.mistake_diagnoses.get(&uci).cloned();
            self.last_diagnosis = diagnosis.clone();
            self.last_feedback = Some(
                diagnosis.unwrap_or_else(|| trainer_mistake_fallback(self.kind, &transition.san)),
            );
            return Ok(ExerciseMoveResult {
                accepted: false,
                outcome: ExerciseOutcomeKind::Incorrect,
                state: self.state_report().map_err(CurriculumError::ChessCore)?,
                learner_transition: None,
                opponent_reply_transition: None,
            });
        };

        // Accepted move on winning line: commit on authoritative GameSession!
        let learner_transition = self
            .game
            .apply_move(MoveIntent {
                expected_epoch: self.game.epoch(),
                from: from_sq,
                to: to_sq,
                promotion,
            })
            .map_err(CurriculumError::ChessCore)?;
        self.played_uci.push(uci);
        self.last_diagnosis = None;

        let chosen_line = self.candidate_lines[line_idx].clone();
        if self.played_uci.len() >= chosen_line.len() {
            self.completed = true;
            self.last_feedback = Some(format!(
                "Solved cleanly with {}! Accuracy: {}%",
                learner_transition.san,
                self.accuracy_pct()
            ));
            return Ok(ExerciseMoveResult {
                accepted: true,
                outcome: ExerciseOutcomeKind::Solved,
                state: self.state_report().map_err(CurriculumError::ChessCore)?,
                learner_transition: Some(learner_transition),
                opponent_reply_transition: None,
            });
        }

        // Auto-play the opponent's response ply along the solution line
        let reply_uci = chosen_line[self.played_uci.len()].clone();
        let reply_intent = parse_reply_uci(self.game.epoch(), &reply_uci)?;
        let opponent_reply = self
            .game
            .apply_move(reply_intent)
            .map_err(CurriculumError::ChessCore)?;
        self.played_uci.push(reply_uci);

        if self.played_uci.len() >= chosen_line.len() {
            self.completed = true;
            self.last_feedback = Some(format!(
                "Solved cleanly! ({} ... {}) Accuracy: {}%",
                learner_transition.san,
                opponent_reply.san,
                self.accuracy_pct()
            ));
            return Ok(ExerciseMoveResult {
                accepted: true,
                outcome: ExerciseOutcomeKind::Solved,
                state: self.state_report().map_err(CurriculumError::ChessCore)?,
                learner_transition: Some(learner_transition),
                opponent_reply_transition: Some(opponent_reply),
            });
        }

        self.last_feedback = Some(format!(
            "Correct ({}) — opponent replies {}. Continue!",
            learner_transition.san, opponent_reply.san
        ));

        Ok(ExerciseMoveResult {
            accepted: true,
            outcome: ExerciseOutcomeKind::CorrectStep,
            state: self.state_report().map_err(CurriculumError::ChessCore)?,
            learner_transition: Some(learner_transition),
            opponent_reply_transition: Some(opponent_reply),
        })
    }
}

fn parse_reply_uci(expected_epoch: u64, uci: &str) -> Result<MoveIntent, CurriculumError> {
    let trimmed = uci.trim();
    if trimmed.len() != 4 && trimmed.len() != 5 {
        return Err(CurriculumError::InvalidField(format!(
            "reply UCI '{uci}' invalid"
        )));
    }
    let from = Square::from_algebraic(&trimmed[0..2])
        .map_err(|_| CurriculumError::InvalidSquare(trimmed[0..2].to_owned()))?;
    let to = Square::from_algebraic(&trimmed[2..4])
        .map_err(|_| CurriculumError::InvalidSquare(trimmed[2..4].to_owned()))?;
    let promotion = if trimmed.len() == 5 {
        Some(match (trimmed.as_bytes()[4] as char).to_ascii_lowercase() {
            'q' => PieceKind::Queen,
            'r' => PieceKind::Rook,
            'b' => PieceKind::Bishop,
            'n' => PieceKind::Knight,
            other => {
                return Err(CurriculumError::InvalidField(format!(
                    "invalid promotion char '{other}'"
                )))
            }
        })
    } else {
        None
    };
    Ok(MoveIntent {
        expected_epoch,
        from,
        to,
        promotion,
    })
}

/// Evaluates whether recorded exercise attempt summaries pass `module`'s mastery checkpoint.
pub fn evaluate_checkpoint(
    module: &CompiledCurriculumModule,
    attempts: &[ItemAttemptSummary],
) -> CheckpointEvaluation {
    let default_cp = CheckpointSpec {
        min_accuracy_pct: 80,
        max_hints_allowed: 2,
        item_ids: module
            .items
            .iter()
            .filter(|i| i.kind != ItemKind::GuidedDemo)
            .map(|i| i.id.clone())
            .collect(),
    };
    let cp = module.checkpoint.as_ref().unwrap_or(&default_cp);
    let required_ids: Vec<String> = if cp.item_ids.is_empty() {
        default_cp.item_ids.clone()
    } else {
        cp.item_ids.clone()
    };

    let mut total_acc: u32 = 0;
    let mut items_passed: usize = 0;
    let mut total_hints: u8 = 0;

    for req_id in &required_ids {
        if let Some(att) = attempts.iter().find(|a| &a.item_id == req_id) {
            total_acc += u32::from(att.accuracy_pct);
            total_hints = total_hints.saturating_add(att.hints_used);
            if att.completed && att.accuracy_pct > 0 {
                items_passed += 1;
            }
        }
    }

    let items_total = required_ids.len();
    let accuracy_pct = if items_total == 0 {
        100
    } else {
        (total_acc / items_total as u32).min(100) as u8
    };

    let passed = (items_total == 0 || items_passed == items_total)
        && accuracy_pct >= cp.min_accuracy_pct
        && total_hints <= cp.max_hints_allowed;

    let summary = if passed {
        format!(
            "Checkpoint PASSED ({items_passed}/{items_total} solved, {accuracy_pct}% accuracy >= {}%, {total_hints}/{} hints used).",
            cp.min_accuracy_pct, cp.max_hints_allowed
        )
    } else {
        format!(
            "Checkpoint incomplete ({items_passed}/{items_total} solved, {accuracy_pct}% accuracy, {total_hints}/{} hints used; requires {}%).",
            cp.max_hints_allowed, cp.min_accuracy_pct
        )
    };

    CheckpointEvaluation {
        module_id: module.module_id.clone(),
        passed,
        accuracy_pct,
        min_accuracy_pct: cp.min_accuracy_pct,
        items_passed,
        items_total,
        total_hints_used: total_hints,
        max_hints_allowed: cp.max_hints_allowed,
        summary,
    }
}

/// Returns a domain-tailored initial coaching prompt for each curriculum trainer mode.
fn trainer_initial_prompt(kind: ItemKind) -> &'static str {
    match kind {
        ItemKind::PawnBreakTrainer => {
            "Pawn-Break Trainer: Find the structural pawn break that undermines the center or opens lines."
        }
        ItemKind::QuietMoveDrill => {
            "Quiet-Move Drill: Look past noisy checks and captures — find the quiet winning or prophylactic move."
        }
        ItemKind::ForcedMoveDrill => {
            "Forced-Move Drill: Only one move wins or saves the position — calculate precisely!"
        }
        ItemKind::CandidateMoveDrill => {
            "Candidate-Move Drill: Scan all Checks, Captures, and Threats before choosing your variation."
        }
        ItemKind::DefensiveResourceTrainer => {
            "Defensive Trainer: Find active defense, counterplay, stalemate, or check defense."
        }
        ItemKind::TacticalExercise
        | ItemKind::InteractiveExercise
        | ItemKind::GuidedDemo
        | ItemKind::BlindfoldMemoryDrill => "Find the winning move on the board.",
    }
}

/// Returns a trainer-specific wrong-move coaching prompt when no explicit `mistake_diagnoses` entry matched.
fn trainer_mistake_fallback(kind: ItemKind, san: &str) -> String {
    match kind {
        ItemKind::PawnBreakTrainer => format!(
            "{san} is legal, but does not strike at the key pawn chain tension or break. Try again."
        ),
        ItemKind::QuietMoveDrill => format!(
            "{san} misses the quiet positional, prophylactic, or unstoppable-threat move. Try again."
        ),
        ItemKind::ForcedMoveDrill => format!(
            "{san} allows an escape or counterplay — find the single forced winning move!"
        ),
        _ => format!("{san} is legal, but not the best continuation. Try again."),
    }
}

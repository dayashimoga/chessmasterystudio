//! Versioned curriculum JSON schema, `chess_core` move/FEN validation, and
//! deterministic lesson compilation (`CURRICULUM.md`).

use std::collections::{BTreeMap, BTreeSet};
use std::fmt;

use chess_core::{
    parse_fen, BoardSnapshot, CommittedTransition, GameSession, MoveIntent, PieceKind, Square,
    StudioError,
};
use serde::{Deserialize, Serialize};

/// Current supported curriculum bundle schema version.
pub const SUPPORTED_SCHEMA_VERSION: &str = "1.0.0";

/// Maximum accepted raw JSON size per curriculum module (`512 KiB`).
pub const MAX_CURRICULUM_JSON_BYTES: usize = 512 * 1024;

/// Supported pedagogical item types (`CURRICULUM.md` §3).
#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum ItemKind {
    /// Step-by-step narrated walkthrough tagged `"instructional_illustration"`.
    GuidedDemo,
    /// Tactical pattern exercise validated by `chess_core`.
    TacticalExercise,
    /// General interactive move-by-move exercise.
    InteractiveExercise,
    /// Multi-candidate move selection drill.
    CandidateMoveDrill,
    /// Non-forcing quiet move drill.
    QuietMoveDrill,
    /// Structural pawn-break identification drill.
    PawnBreakTrainer,
    /// Active defense / fortress / perpetual resource drill.
    DefensiveResourceTrainer,
    /// Single winning/saving forced move drill.
    ForcedMoveDrill,
    /// Piece-hidden visualization / memory drill.
    BlindfoldMemoryDrill,
}

/// Curated directional arrow inside a [`DemoStepSpec`].
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct GuidedArrowSpec {
    /// Origin square (`a1`..`h8`).
    pub from: String,
    /// Destination square (`a1`..`h8`).
    pub to: String,
    /// Visual style hint (defaults to `"instructional"`).
    #[serde(default = "default_arrow_style")]
    pub style: String,
}

fn default_arrow_style() -> String {
    "instructional".to_owned()
}

/// Single step in a `guided_demo` sequence.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct DemoStepSpec {
    /// Human-readable coaching narrative for this step.
    pub explanation: String,
    /// Must strictly equal `"instructional_illustration"` (`AGENTS.md` §1).
    pub annotation_source: String,
    /// Highlighted algebraic squares (`a1`..`h8`).
    #[serde(default)]
    pub highlights: Vec<String>,
    /// Instructional arrows overlaid on the board.
    #[serde(default)]
    pub arrows: Vec<GuidedArrowSpec>,
    /// Optional legal UCI move demonstrated when stepping through this card.
    #[serde(default)]
    pub auto_play_uci: Option<String>,
}

/// Progressive hint tier for interactive exercise items.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct HintSpec {
    /// Progressive reveal level (`1..=3`).
    pub level: u8,
    /// Optional algebraic squares illuminated at this hint tier.
    #[serde(default)]
    pub highlights: Vec<String>,
    /// Hint explanation shown to the learner.
    pub text: String,
}

/// Optional checkpoint assessment rule for a module.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CheckpointSpec {
    /// Minimum required accuracy percentage (`1..=100`).
    pub min_accuracy_pct: u8,
    /// Maximum hints allowed during checkpoint attempts.
    pub max_hints_allowed: u8,
    /// Item IDs evaluated by the checkpoint.
    #[serde(default)]
    pub item_ids: Vec<String>,
}

/// Raw curriculum item parsed from versioned JSON.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CurriculumItemSpec {
    /// Unique item identifier within the module.
    pub id: String,
    /// Item category.
    pub kind: ItemKind,
    /// Authoritative starting FEN validated via `chess_core::parse_fen`.
    pub fen: String,
    /// Guided demonstration cards (`GuidedDemo` items).
    #[serde(default)]
    pub steps: Vec<DemoStepSpec>,
    /// Optional goal tag (e.g. `"win_material"`, `"checkmate"`).
    #[serde(default)]
    pub goal: Option<String>,
    /// Primary UCI solution lines validated via `chess_core::GameSession`.
    #[serde(default)]
    pub solution_lines: Vec<Vec<String>>,
    /// Alternative winning UCI continuations validated via `chess_core`.
    #[serde(default)]
    pub acceptable_alternatives: Vec<Vec<String>>,
    /// Progressive hints.
    #[serde(default)]
    pub hints: Vec<HintSpec>,
    /// Mapped wrong-move UCI -> instructional diagnosis text.
    #[serde(default)]
    pub mistake_diagnoses: BTreeMap<String, String>,
}

/// Raw curriculum module JSON document (`CURRICULUM.md` §3).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CurriculumModuleSpec {
    /// Schema semantic version (must equal [`SUPPORTED_SCHEMA_VERSION`]).
    pub schema_version: String,
    /// Content revision stamp.
    pub content_version: String,
    /// Unique module slug.
    pub module_id: String,
    /// Curriculum mastery tier (`1..=10`).
    pub tier: u8,
    /// Human-readable module title.
    pub title: String,
    /// Prerequisite module IDs in the concept DAG.
    #[serde(default)]
    pub prerequisites: Vec<String>,
    /// Concept tags taught by this module.
    #[serde(default)]
    pub concepts: Vec<String>,
    /// Estimated completion time in minutes.
    pub estimated_minutes: u16,
    /// Ordered module lessons and exercises.
    pub items: Vec<CurriculumItemSpec>,
    /// Optional mastery checkpoint specification.
    #[serde(default)]
    pub checkpoint: Option<CheckpointSpec>,
}

/// Errors emitted while validating or compiling curriculum JSON bundles.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CurriculumError {
    /// Raw JSON exceeds [`MAX_CURRICULUM_JSON_BYTES`].
    PayloadTooLarge(usize),
    /// Malformed JSON syntax.
    ParseError(String),
    /// Schema version mismatches [`SUPPORTED_SCHEMA_VERSION`].
    UnsupportedSchemaVersion(String),
    /// Structural field validation error (e.g. out-of-range tier, duplicate item ID).
    InvalidField(String),
    /// Non-algebraic square reference in highlight, arrow, or move.
    InvalidSquare(String),
    /// Guided annotation lacks `"instructional_illustration"` honesty tag.
    IllegalAnnotationSource(String),
    /// Illegal move inside guided demo or exercise solution line.
    IllegalMoveSequence {
        /// Item ID where the illegal move occurred.
        item_id: String,
        /// Invalid or FIDE-illegal UCI string.
        uci: String,
        /// Underlying `chess_core` error description.
        reason: String,
    },
    /// Underlying `chess_core` failure.
    ChessCore(StudioError),
}

impl fmt::Display for CurriculumError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::PayloadTooLarge(len) => {
                write!(
                    f,
                    "curriculum payload ({len} bytes) exceeds limit of {MAX_CURRICULUM_JSON_BYTES}"
                )
            }
            Self::ParseError(msg) => write!(f, "invalid curriculum JSON: {msg}"),
            Self::UnsupportedSchemaVersion(ver) => write!(
                f,
                "unsupported curriculum schema_version '{ver}' (expected {SUPPORTED_SCHEMA_VERSION})"
            ),
            Self::InvalidField(msg) => write!(f, "invalid curriculum field: {msg}"),
            Self::InvalidSquare(sq) => write!(f, "invalid algebraic square '{sq}'"),
            Self::IllegalAnnotationSource(src) => write!(
                f,
                "guided step annotation_source must be 'instructional_illustration', got '{src}'"
            ),
            Self::IllegalMoveSequence {
                item_id,
                uci,
                reason,
            } => write!(f, "illegal move '{uci}' in item '{item_id}': {reason}"),
            Self::ChessCore(err) => write!(f, "chess_core validation failed: {err:?}"),
        }
    }
}

impl std::error::Error for CurriculumError {}

/// Compiled guided demonstration step carrying pre-validated `chess_core` board states.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CompiledDemoStep {
    /// Zero-based index inside the item's demo sequence.
    pub step_index: usize,
    /// Explanation narrative shown to the learner.
    pub explanation: String,
    /// Guaranteed `"instructional_illustration"` provenance tag.
    pub annotation_source: String,
    /// Validated highlight squares.
    pub highlights: Vec<String>,
    /// Validated instructional arrows.
    pub arrows: Vec<GuidedArrowSpec>,
    /// Optional auto-play UCI move executed by this step.
    pub auto_play_uci: Option<String>,
    /// SAN representation formatted by `chess_core` when `auto_play_uci` is present.
    pub auto_play_san: Option<String>,
    /// Authoritative board state at entry to this step.
    pub snapshot_before: BoardSnapshot,
    /// Authoritative committed transition if `auto_play_uci` executed.
    pub transition: Option<CommittedTransition>,
}

/// Validated & compiled curriculum item ready for FFI serialization and playback.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CompiledCurriculumItem {
    /// Unique item ID.
    pub id: String,
    /// Item classification.
    pub kind: ItemKind,
    /// Starting FEN string.
    pub fen: String,
    /// Authoritative initial `BoardSnapshot` from `chess_core`.
    pub initial_snapshot: BoardSnapshot,
    /// Compiled guided demonstration steps.
    pub steps: Vec<CompiledDemoStep>,
    /// Optional learning objective tag.
    pub goal: Option<String>,
    /// Validated primary UCI solution lines.
    pub solution_lines_uci: Vec<Vec<String>>,
    /// Validated alternative UCI solution lines.
    pub acceptable_alternatives_uci: Vec<Vec<String>>,
    /// Legal SAN-converted primary solution lines.
    pub solution_lines_san: Vec<Vec<String>>,
    /// Legal SAN-converted alternative solution lines.
    pub acceptable_alternatives_san: Vec<Vec<String>>,
    /// Progressive hints with validated highlight squares.
    pub hints: Vec<HintSpec>,
    /// Wrong-move UCI -> explanation mappings.
    pub mistake_diagnoses: BTreeMap<String, String>,
}

/// Validated & compiled curriculum module ready for lesson browsing & playback.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CompiledCurriculumModule {
    /// Schema semantic version (`1.0.0`).
    pub schema_version: String,
    /// Content revision stamp.
    pub content_version: String,
    /// Unique module ID.
    pub module_id: String,
    /// Mastery tier (`1..=10`).
    pub tier: u8,
    /// Module title.
    pub title: String,
    /// Prerequisite module IDs.
    pub prerequisites: Vec<String>,
    /// Concept tags.
    pub concepts: Vec<String>,
    /// Estimated study minutes.
    pub estimated_minutes: u16,
    /// Validated & compiled items.
    pub items: Vec<CompiledCurriculumItem>,
    /// Optional mastery checkpoint specification.
    pub checkpoint: Option<CheckpointSpec>,
}

/// Parses `uci` (`e2e4` or `a7a8q`) against `expected_epoch` using `chess_core::Square`.
fn parse_uci_to_intent(expected_epoch: u64, uci: &str) -> Result<MoveIntent, CurriculumError> {
    let trimmed = uci.trim();
    if trimmed.len() != 4 && trimmed.len() != 5 {
        return Err(CurriculumError::InvalidField(format!(
            "UCI move '{uci}' must be 4 or 5 ASCII characters"
        )));
    }
    if !trimmed.is_ascii() {
        return Err(CurriculumError::InvalidField(format!(
            "UCI move '{uci}' must be ASCII"
        )));
    }
    let from = Square::from_algebraic(&trimmed[0..2])
        .map_err(|_| CurriculumError::InvalidSquare(trimmed[0..2].to_owned()))?;
    let to = Square::from_algebraic(&trimmed[2..4])
        .map_err(|_| CurriculumError::InvalidSquare(trimmed[2..4].to_owned()))?;
    let promotion = if trimmed.len() == 5 {
        let ch = trimmed.as_bytes()[4] as char;
        Some(match ch.to_ascii_lowercase() {
            'q' => PieceKind::Queen,
            'r' => PieceKind::Rook,
            'b' => PieceKind::Bishop,
            'n' => PieceKind::Knight,
            _ => {
                return Err(CurriculumError::InvalidField(format!(
                    "invalid promotion piece '{ch}' in '{uci}'"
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

fn validate_square(sq: &str) -> Result<String, CurriculumError> {
    let parsed = Square::from_algebraic(sq.trim())
        .map_err(|_| CurriculumError::InvalidSquare(sq.to_owned()))?;
    Ok(parsed.to_algebraic())
}

fn validate_move_line(
    item_id: &str,
    fen: &str,
    uci_line: &[String],
) -> Result<Vec<String>, CurriculumError> {
    let mut sess = GameSession::from_fen(fen).map_err(CurriculumError::ChessCore)?;
    let mut san_line = Vec::with_capacity(uci_line.len());
    for raw_uci in uci_line {
        let intent = parse_uci_to_intent(sess.epoch(), raw_uci)?;
        let transition =
            sess.apply_move(intent)
                .map_err(|e| CurriculumError::IllegalMoveSequence {
                    item_id: item_id.to_owned(),
                    uci: raw_uci.clone(),
                    reason: format!("{e:?}"),
                })?;
        san_line.push(transition.san);
    }
    Ok(san_line)
}

/// Validates raw JSON bytes against `CURRICULUM.md` schema + `chess_core` FIDE rules
/// and compiles executable step transitions.
pub fn compile_curriculum_module_json(
    raw_json: &str,
) -> Result<CompiledCurriculumModule, CurriculumError> {
    if raw_json.len() > MAX_CURRICULUM_JSON_BYTES {
        return Err(CurriculumError::PayloadTooLarge(raw_json.len()));
    }

    let spec: CurriculumModuleSpec =
        serde_json::from_str(raw_json).map_err(|e| CurriculumError::ParseError(e.to_string()))?;

    if spec.schema_version != SUPPORTED_SCHEMA_VERSION {
        return Err(CurriculumError::UnsupportedSchemaVersion(
            spec.schema_version,
        ));
    }
    if spec.module_id.trim().is_empty() || spec.title.trim().is_empty() {
        return Err(CurriculumError::InvalidField(
            "module_id and title must be non-empty".to_owned(),
        ));
    }
    if !(1..=10).contains(&spec.tier) {
        return Err(CurriculumError::InvalidField(format!(
            "tier {} outside valid 1..=10 range",
            spec.tier
        )));
    }
    if spec.items.is_empty() {
        return Err(CurriculumError::InvalidField(
            "curriculum module must contain at least one item".to_owned(),
        ));
    }

    let mut seen_ids = BTreeSet::new();
    let mut compiled_items = Vec::with_capacity(spec.items.len());

    for item in spec.items {
        if item.id.trim().is_empty() || !seen_ids.insert(item.id.clone()) {
            return Err(CurriculumError::InvalidField(format!(
                "duplicate or empty item id '{}'",
                item.id
            )));
        }

        // Validate starting FEN strictly via chess_core
        let _board = parse_fen(&item.fen).map_err(CurriculumError::ChessCore)?;
        let mut sess = GameSession::from_fen(&item.fen).map_err(CurriculumError::ChessCore)?;
        let initial_snapshot = sess.snapshot().map_err(CurriculumError::ChessCore)?;

        let mut compiled_steps = Vec::with_capacity(item.steps.len());
        for (idx, step) in item.steps.into_iter().enumerate() {
            if step.annotation_source != "instructional_illustration" {
                return Err(CurriculumError::IllegalAnnotationSource(
                    step.annotation_source,
                ));
            }
            if step.explanation.trim().is_empty() {
                return Err(CurriculumError::InvalidField(format!(
                    "step {idx} in '{}' has empty explanation",
                    item.id
                )));
            }

            let mut highlights = Vec::with_capacity(step.highlights.len());
            for sq in &step.highlights {
                highlights.push(validate_square(sq)?);
            }

            let mut arrows = Vec::with_capacity(step.arrows.len());
            for arrow in step.arrows {
                arrows.push(GuidedArrowSpec {
                    from: validate_square(&arrow.from)?,
                    to: validate_square(&arrow.to)?,
                    style: arrow.style,
                });
            }

            let snapshot_before = sess.snapshot().map_err(CurriculumError::ChessCore)?;
            let (auto_play_uci, auto_play_san, transition) =
                if let Some(uci_raw) = step.auto_play_uci {
                    let intent = parse_uci_to_intent(sess.epoch(), &uci_raw)?;
                    let committed = sess.apply_move(intent).map_err(|e| {
                        CurriculumError::IllegalMoveSequence {
                            item_id: item.id.clone(),
                            uci: uci_raw.clone(),
                            reason: format!("{e:?}"),
                        }
                    })?;
                    let san = committed.san.clone();
                    (Some(committed.uci.clone()), Some(san), Some(committed))
                } else {
                    (None, None, None)
                };

            compiled_steps.push(CompiledDemoStep {
                step_index: idx,
                explanation: step.explanation,
                annotation_source: step.annotation_source,
                highlights,
                arrows,
                auto_play_uci,
                auto_play_san,
                snapshot_before,
                transition,
            });
        }

        if item.kind == ItemKind::GuidedDemo && compiled_steps.is_empty() {
            return Err(CurriculumError::InvalidField(format!(
                "guided_demo item '{}' must have at least one step",
                item.id
            )));
        }

        let mut solution_lines_uci = Vec::with_capacity(item.solution_lines.len());
        let mut solution_lines_san = Vec::with_capacity(item.solution_lines.len());
        for line in &item.solution_lines {
            solution_lines_san.push(validate_move_line(&item.id, &item.fen, line)?);
            solution_lines_uci.push(line.iter().map(|u| u.trim().to_ascii_lowercase()).collect());
        }

        let mut acceptable_alternatives_uci =
            Vec::with_capacity(item.acceptable_alternatives.len());
        let mut acceptable_alternatives_san =
            Vec::with_capacity(item.acceptable_alternatives.len());
        for line in &item.acceptable_alternatives {
            acceptable_alternatives_san.push(validate_move_line(&item.id, &item.fen, line)?);
            acceptable_alternatives_uci
                .push(line.iter().map(|u| u.trim().to_ascii_lowercase()).collect());
        }

        let mut validated_hints = Vec::with_capacity(item.hints.len());
        for hint in item.hints {
            let mut h_squares = Vec::with_capacity(hint.highlights.len());
            for sq in &hint.highlights {
                h_squares.push(validate_square(sq)?);
            }
            validated_hints.push(HintSpec {
                level: hint.level,
                highlights: h_squares,
                text: hint.text,
            });
        }

        let mut validated_diagnoses = BTreeMap::new();
        for (raw_uci, note) in item.mistake_diagnoses {
            let _ = parse_uci_to_intent(0, &raw_uci)?;
            if note.trim().is_empty() {
                return Err(CurriculumError::InvalidField(format!(
                    "mistake_diagnoses entry for '{raw_uci}' in '{}' must have non-empty explanation",
                    item.id
                )));
            }
            validated_diagnoses.insert(raw_uci.trim().to_ascii_lowercase(), note);
        }

        compiled_items.push(CompiledCurriculumItem {
            id: item.id,
            kind: item.kind,
            fen: item.fen,
            initial_snapshot,
            steps: compiled_steps,
            goal: item.goal,
            solution_lines_uci,
            acceptable_alternatives_uci,
            solution_lines_san,
            acceptable_alternatives_san,
            hints: validated_hints,
            mistake_diagnoses: validated_diagnoses,
        });
    }

    if let Some(cp) = &spec.checkpoint {
        if !(1..=100).contains(&cp.min_accuracy_pct) {
            return Err(CurriculumError::InvalidField(
                "checkpoint.min_accuracy_pct must be within 1..=100".to_owned(),
            ));
        }
        for cp_id in &cp.item_ids {
            if !seen_ids.contains(cp_id) {
                return Err(CurriculumError::InvalidField(format!(
                    "checkpoint references unknown item id '{cp_id}'"
                )));
            }
        }
    }

    Ok(CompiledCurriculumModule {
        schema_version: spec.schema_version,
        content_version: spec.content_version,
        module_id: spec.module_id,
        tier: spec.tier,
        title: spec.title,
        prerequisites: spec.prerequisites,
        concepts: spec.concepts,
        estimated_minutes: spec.estimated_minutes,
        items: compiled_items,
        checkpoint: spec.checkpoint,
    })
}

const BUILTIN_CURRICULUM_JSONS: &[&str] = &[
    include_str!("../../../assets/curriculum/t1_movement_01.json"),
    include_str!("../../../assets/curriculum/t1_board_basics_01.json"),
    include_str!("../../../assets/curriculum/t1_pawns_and_captures_01.json"),
    include_str!("../../../assets/curriculum/t2_check_and_defense_01.json"),
    include_str!("../../../assets/curriculum/t2_checkmates_01.json"),
    include_str!("../../../assets/curriculum/t2_special_moves_01.json"),
    include_str!("../../../assets/curriculum/t3_opening_principles_01.json"),
    include_str!("../../../assets/curriculum/t3_opening_traps_01.json"),
    include_str!("../../../assets/curriculum/t4_forks_and_skewers_01.json"),
    include_str!("../../../assets/curriculum/t4_pins_01.json"),
    include_str!("../../../assets/curriculum/t4_discovered_and_deflection_01.json"),
    include_str!("../../../assets/curriculum/t4_tactical_patterns_01.json"),
    include_str!("../../../assets/curriculum/t5_calculation_scan_01.json"),
    include_str!("../../../assets/curriculum/t5_calculation_tree_01.json"),
    include_str!("../../../assets/curriculum/t6_pawn_structures_01.json"),
    include_str!("../../../assets/curriculum/t6_piece_coordination_01.json"),
    include_str!("../../../assets/curriculum/t6_endgames_01.json"),
    include_str!("../../../assets/curriculum/t6_opposition_endgames_01.json"),
    include_str!("../../../assets/curriculum/t7_advanced_combinations_01.json"),
    include_str!("../../../assets/curriculum/t7_pawn_break_trainer_01.json"),
    include_str!("../../../assets/curriculum/t7_quiet_forced_drills_01.json"),
    include_str!("../../../assets/curriculum/t8_weak_squares_outposts_01.json"),
    include_str!("../../../assets/curriculum/t8_imbalances_01.json"),
    include_str!("../../../assets/curriculum/t8_prophylaxis_01.json"),
    include_str!("../../../assets/curriculum/t9_defensive_resources_01.json"),
    include_str!("../../../assets/curriculum/t9_rook_endgames_01.json"),
    include_str!("../../../assets/curriculum/t9_minor_queen_endgames_01.json"),
];

/// Returns the compiled built-in curriculum starter bundle validated against `chess_core`.
pub fn builtin_curriculum_modules() -> Result<Vec<CompiledCurriculumModule>, CurriculumError> {
    let mut out = Vec::with_capacity(BUILTIN_CURRICULUM_JSONS.len());
    for raw in BUILTIN_CURRICULUM_JSONS {
        out.push(compile_curriculum_module_json(raw)?);
    }
    Ok(out)
}

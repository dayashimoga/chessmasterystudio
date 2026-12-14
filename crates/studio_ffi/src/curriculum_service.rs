//! Safe curriculum bundle compilation and FFI DTO serialization (`CURRICULUM.md`).

#![forbid(unsafe_code)]

use std::collections::BTreeMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};

use chess_core::PieceKind;
use serde::{Deserialize, Serialize};
use study_core::{
    add_repertoire_move, analyze_mistake_dna_profile, analyze_opponent_pgn_dossier,
    build_builtin_study_atlas, build_builtin_visualization_labs, build_post_game_review,
    build_repertoire_from_pgn, build_timed_tactical_ladder, build_video_render_plan,
    builtin_curriculum_modules, builtin_opening_repertoires, check_knight_hop,
    compile_curriculum_module_json, evaluate_certification_exam, evaluate_checkpoint,
    evaluate_repertoire_drill_move, evaluate_timed_tactical_run, export_verified_sync_bundle,
    get_certification_overview, grade_memory_reconstruction, inspect_endgame_tablebase_offline,
    parse_verified_syzygy_tablebase_response, rank_adaptive_review_queue, sample_opponent_prep_pgn,
    schedule_fsrs_review, search_master_games_filtered, validate_study_note,
    verify_and_merge_sync_bundles, verify_deep_calculation_tree, AdaptiveQueueItem,
    CalculationBranchInput, CertificationExamOutcome, CertificationExamRequest,
    CertificationOverviewReport, CheckpointEvaluation, CheckpointSpec, CompiledCurriculumItem,
    CompiledCurriculumModule, CompiledDemoStep, ConceptDagReport, CurriculumError,
    DeepCalculationReport, EncyclopediaCategory, EncyclopediaEntry, EndgameTablebaseReport,
    ExerciseMoveResult, ExerciseOutcomeKind, ExerciseSession, ExerciseStateReport, FsrsCardState,
    FsrsParameters, FsrsRating, FsrsReviewOutcome, GuidedArrowSpec, HintSpec, ItemAttemptSummary,
    ItemKind, KnightHopCheckResult, MasterGameEntry, MasterGameEra, MasteryCertificate,
    MemoryGradeReport, MemoryPiecePlacement, MistakeDnaProfile, NotationSymbolEntry,
    OpeningRepertoire, OpponentPgnDossier, PostGameReviewReport, RepertoireDrillStepResult,
    RepertoireSide, ReviewPlyEvalInput, StudioSyncBundle, StudioSyncPayload, StudyAtlas,
    StudyNotebookNote, StudyTelemetryEvent, SyncMergeReport, TacticalLadderPuzzle,
    TimedTacticalRunRequest, TimedTacticalRunSummary, VideoAspectPreset, VideoRenderPlan,
    VideoRenderRequest, VideoResolutionPreset, VisualizationLabsBundle,
};

use crate::dto::{
    BoardSnapshotDto, BridgeEnvelope, BridgeErrorDto, CommittedTransitionDto, LegalMoveDto,
    PieceDeltaDto,
};

/// Serializable curated arrow DTO inside a guided demo step.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct GuidedArrowDto {
    /// Origin square.
    pub from: String,
    /// Destination square.
    pub to: String,
    /// Visual style tag (`"instructional"`).
    pub style: String,
}

impl From<&GuidedArrowSpec> for GuidedArrowDto {
    fn from(a: &GuidedArrowSpec) -> Self {
        Self {
            from: a.from.clone(),
            to: a.to.clone(),
            style: a.style.clone(),
        }
    }
}

/// Compiled guided demonstration step DTO ready for Flutter animation & playback.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CompiledDemoStepDto {
    /// Zero-based step index.
    pub step_index: usize,
    /// Narrative coaching explanation.
    pub explanation: String,
    /// Strict `"instructional_illustration"` honesty provenance tag.
    pub annotation_source: String,
    /// Highlighted algebraic squares.
    pub highlights: Vec<String>,
    /// Instructional arrows.
    pub arrows: Vec<GuidedArrowDto>,
    /// Optional auto-play UCI move.
    pub auto_play_uci: Option<String>,
    /// Authoritative SAN move from `chess_core`.
    pub auto_play_san: Option<String>,
    /// Authoritative board state entering this step.
    pub snapshot_before: BoardSnapshotDto,
    /// Exact transition deltas & post-move snapshot when `auto_play_uci` executes.
    pub transition: Option<CommittedTransitionDto>,
}

impl From<&CompiledDemoStep> for CompiledDemoStepDto {
    fn from(step: &CompiledDemoStep) -> Self {
        Self {
            step_index: step.step_index,
            explanation: step.explanation.clone(),
            annotation_source: step.annotation_source.clone(),
            highlights: step.highlights.clone(),
            arrows: step.arrows.iter().map(GuidedArrowDto::from).collect(),
            auto_play_uci: step.auto_play_uci.clone(),
            auto_play_san: step.auto_play_san.clone(),
            snapshot_before: BoardSnapshotDto::from(&step.snapshot_before),
            transition: step
                .transition
                .as_ref()
                .map(|t| CommittedTransitionDto::from_core(t, &[])),
        }
    }
}

/// Hint specification DTO.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct HintSpecDto {
    /// Hint tier (`1..=3`).
    pub level: u8,
    /// Highlighted squares.
    pub highlights: Vec<String>,
    /// Hint text.
    pub text: String,
}

impl From<&HintSpec> for HintSpecDto {
    fn from(h: &HintSpec) -> Self {
        Self {
            level: h.level,
            highlights: h.highlights.clone(),
            text: h.text.clone(),
        }
    }
}

/// Compiled curriculum lesson or exercise item DTO.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CompiledCurriculumItemDto {
    /// Unique item ID.
    pub id: String,
    /// Item kind string (`"guided_demo"`, `"interactive_exercise"`, etc.).
    pub kind: ItemKind,
    /// Initial board snapshot validated by `chess_core`.
    pub initial_snapshot: BoardSnapshotDto,
    /// Compiled guided demonstration steps.
    pub steps: Vec<CompiledDemoStepDto>,
    /// Optional learning objective tag.
    pub goal: Option<String>,
    /// Primary SAN solution lines.
    pub solution_lines_san: Vec<Vec<String>>,
    /// Alternative SAN solution lines.
    pub acceptable_alternatives_san: Vec<Vec<String>>,
    /// Progressive hints.
    pub hints: Vec<HintSpecDto>,
    /// Mapped wrong-move UCI -> explanation notes.
    pub mistake_diagnoses: BTreeMap<String, String>,
}

impl From<&CompiledCurriculumItem> for CompiledCurriculumItemDto {
    fn from(item: &CompiledCurriculumItem) -> Self {
        Self {
            id: item.id.clone(),
            kind: item.kind,
            initial_snapshot: BoardSnapshotDto::from(&item.initial_snapshot),
            steps: item.steps.iter().map(CompiledDemoStepDto::from).collect(),
            goal: item.goal.clone(),
            solution_lines_san: item.solution_lines_san.clone(),
            acceptable_alternatives_san: item.acceptable_alternatives_san.clone(),
            hints: item.hints.iter().map(HintSpecDto::from).collect(),
            mistake_diagnoses: item.mistake_diagnoses.clone(),
        }
    }
}

/// Compiled versioned curriculum module DTO.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CompiledCurriculumModuleDto {
    /// Schema version (`"1.0.0"`).
    pub schema_version: String,
    /// Content revision stamp.
    pub content_version: String,
    /// Unique module ID.
    pub module_id: String,
    /// Mastery tier (`1..=10`).
    pub tier: u8,
    /// Display title.
    pub title: String,
    /// Prerequisite module IDs.
    pub prerequisites: Vec<String>,
    /// Concept tags.
    pub concepts: Vec<String>,
    /// Estimated completion time in minutes.
    pub estimated_minutes: u16,
    /// Compiled lesson & exercise items.
    pub items: Vec<CompiledCurriculumItemDto>,
    /// Optional checkpoint criteria.
    pub checkpoint: Option<CheckpointSpec>,
}

impl From<&CompiledCurriculumModule> for CompiledCurriculumModuleDto {
    fn from(m: &CompiledCurriculumModule) -> Self {
        Self {
            schema_version: m.schema_version.clone(),
            content_version: m.content_version.clone(),
            module_id: m.module_id.clone(),
            tier: m.tier,
            title: m.title.clone(),
            prerequisites: m.prerequisites.clone(),
            concepts: m.concepts.clone(),
            estimated_minutes: m.estimated_minutes,
            items: m
                .items
                .iter()
                .map(CompiledCurriculumItemDto::from)
                .collect(),
            checkpoint: m.checkpoint.clone(),
        }
    }
}

fn curriculum_err_dto(e: &CurriculumError) -> BridgeErrorDto {
    let code = match e {
        CurriculumError::PayloadTooLarge(_) => "PayloadTooLarge",
        CurriculumError::ParseError(_) => "InvalidCurriculumJson",
        CurriculumError::UnsupportedSchemaVersion(_) => "UnsupportedSchemaVersion",
        CurriculumError::InvalidField(_) => "InvalidCurriculumField",
        CurriculumError::InvalidSquare(_) => "InvalidSquare",
        CurriculumError::IllegalAnnotationSource(_) => "IllegalAnnotationSource",
        CurriculumError::IllegalMoveSequence { .. } => "IllegalCurriculumMove",
        CurriculumError::ChessCore(core) => return BridgeErrorDto::from_studio(core),
    };
    BridgeErrorDto::bridge(code, e.to_string())
}

fn serialize_curriculum_envelope<T: Serialize>(env: BridgeEnvelope<T>) -> String {
    match serde_json::to_string(&env) {
        Ok(json) => json,
        Err(e) => format!(
            r#"{{"ok":false,"data":null,"error":{{"code":"SerializationError","message":"{}"}}}}"#,
            e.to_string().replace('"', "\\\"")
        ),
    }
}

/// Validates and returns the compiled built-in curriculum module bundle.
pub fn handle_list_builtin_curriculum() -> String {
    match builtin_curriculum_modules() {
        Ok(modules) => {
            let dtos: Vec<CompiledCurriculumModuleDto> = modules
                .iter()
                .map(CompiledCurriculumModuleDto::from)
                .collect();
            serialize_curriculum_envelope(BridgeEnvelope::success(dtos))
        }
        Err(e) => serialize_curriculum_envelope(
            BridgeEnvelope::<Vec<CompiledCurriculumModuleDto>>::err(curriculum_err_dto(&e)),
        ),
    }
}

/// Validates and compiles a single JSON curriculum module payload via `study_core`.
pub fn handle_compile_curriculum_module(raw_json: &str) -> String {
    match compile_curriculum_module_json(raw_json) {
        Ok(module) => serialize_curriculum_envelope(BridgeEnvelope::success(
            CompiledCurriculumModuleDto::from(&module),
        )),
        Err(e) => serialize_curriculum_envelope(
            BridgeEnvelope::<CompiledCurriculumModuleDto>::err(curriculum_err_dto(&e)),
        ),
    }
}

static NEXT_EXERCISE_ID: AtomicU64 = AtomicU64::new(1);
static EXERCISES: OnceLock<Mutex<BTreeMap<u64, ExerciseSession>>> = OnceLock::new();

fn exercise_map() -> &'static Mutex<BTreeMap<u64, ExerciseSession>> {
    EXERCISES.get_or_init(|| Mutex::new(BTreeMap::new()))
}

/// Request payload to start an active curriculum exercise session.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StartExerciseRequestDto {
    /// Target module ID from builtin curriculum.
    pub module_id: String,
    /// Target item ID inside `module_id`.
    pub item_id: String,
}

/// Request payload for submitting one learner exercise move.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SubmitExerciseMoveRequestDto {
    /// Origin square (`a1`..`h8`).
    pub from: String,
    /// Destination square (`a1`..`h8`).
    pub to: String,
    /// Optional promotion kind (`"queen"`, `"rook"`, `"bishop"`, `"knight"`).
    pub promotion: Option<String>,
}

/// Request payload for grading a module mastery checkpoint.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct EvaluateCheckpointRequestDto {
    /// Module ID being evaluated.
    pub module_id: String,
    /// Recorded item attempt summaries.
    pub attempts: Vec<ItemAttemptSummary>,
}

/// Current state DTO of an active [`ExerciseSession`].
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ExerciseStateDto {
    /// Assigned exercise session handle.
    pub exercise_id: u64,
    /// Parent module identifier.
    pub module_id: String,
    /// Active item identifier.
    pub item_id: String,
    /// Item kind.
    pub kind: ItemKind,
    /// Objective tag.
    pub goal: Option<String>,
    /// Authoritative current snapshot.
    pub snapshot: BoardSnapshotDto,
    /// Authoritative FIDE legal moves at `snapshot`.
    pub legal_moves: Vec<LegalMoveDto>,
    /// Progressive hints revealed so far.
    pub hints_revealed: Vec<HintSpecDto>,
    /// Total hints authored for this item.
    pub total_hints_available: u8,
    /// Maximum hints allowed by checkpoint policy.
    pub max_hints_allowed: Option<u8>,
    /// Count of wrong legal moves attempted.
    pub wrong_attempts: u32,
    /// Current accuracy percentage (`0..=100`).
    pub accuracy_pct: u8,
    /// True once exercise solved.
    pub completed: bool,
    /// True once completed cleanly above 0% accuracy.
    pub passed: bool,
    /// Human-readable coaching feedback.
    pub last_feedback: Option<String>,
    /// Curated mistake diagnosis on incorrect attempts.
    pub last_diagnosis: Option<String>,
    /// Highlight squares from revealed hints.
    pub hint_highlights: Vec<String>,
}

impl ExerciseStateDto {
    fn from_report(exercise_id: u64, rep: &ExerciseStateReport) -> Self {
        Self {
            exercise_id,
            module_id: rep.module_id.clone(),
            item_id: rep.item_id.clone(),
            kind: rep.kind,
            goal: rep.goal.clone(),
            snapshot: BoardSnapshotDto::from(&rep.snapshot),
            legal_moves: LegalMoveDto::vec_from_fen(&rep.snapshot.fen, &rep.legal_moves),
            hints_revealed: rep.hints_revealed.iter().map(HintSpecDto::from).collect(),
            total_hints_available: rep.total_hints_available,
            max_hints_allowed: rep.max_hints_allowed,
            wrong_attempts: rep.wrong_attempts,
            accuracy_pct: rep.accuracy_pct,
            completed: rep.completed,
            passed: rep.passed,
            last_feedback: rep.last_feedback.clone(),
            last_diagnosis: rep.last_diagnosis.clone(),
            hint_highlights: rep.hint_highlights.clone(),
        }
    }
}

/// Evaluation result DTO for a learner move in an interactive exercise.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ExerciseMoveResultDto {
    /// Whether the move matched a valid solution line.
    pub accepted: bool,
    /// Granular outcome classification.
    pub outcome: ExerciseOutcomeKind,
    /// Updated exercise state.
    pub state: ExerciseStateDto,
    /// Animated learner move transition when accepted.
    pub learner_transition: Option<CommittedTransitionDto>,
    /// Optional automatic opponent response transition along the solution line.
    pub opponent_reply_transition: Option<CommittedTransitionDto>,
}

impl ExerciseMoveResultDto {
    fn from_core(exercise_id: u64, res: &ExerciseMoveResult) -> Self {
        Self {
            accepted: res.accepted,
            outcome: res.outcome,
            state: ExerciseStateDto::from_report(exercise_id, &res.state),
            learner_transition: res
                .learner_transition
                .as_ref()
                .map(|t| CommittedTransitionDto::from_core(t, &[])),
            opponent_reply_transition: res
                .opponent_reply_transition
                .as_ref()
                .map(|t| CommittedTransitionDto::from_core(t, &[])),
        }
    }
}

fn parse_promo_kind(promo: Option<&str>) -> Result<Option<PieceKind>, BridgeErrorDto> {
    let Some(raw) = promo.map(str::trim).filter(|s| !s.is_empty()) else {
        return Ok(None);
    };
    match raw.to_ascii_lowercase().as_str() {
        "queen" | "q" => Ok(Some(PieceKind::Queen)),
        "rook" | "r" => Ok(Some(PieceKind::Rook)),
        "bishop" | "b" => Ok(Some(PieceKind::Bishop)),
        "knight" | "n" => Ok(Some(PieceKind::Knight)),
        _ => Err(BridgeErrorDto::bridge(
            "InvalidPromotion",
            format!("unsupported promotion piece '{raw}'"),
        )),
    }
}

/// Starts a stateful interactive exercise session from the built-in curriculum bundle.
pub fn handle_start_exercise(req_json: &str) -> String {
    let req: StartExerciseRequestDto = match serde_json::from_str(req_json) {
        Ok(r) => r,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseStateDto>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad StartExerciseRequest: {e}")),
            ));
        }
    };
    let modules = match builtin_curriculum_modules() {
        Ok(m) => m,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseStateDto>::err(
                curriculum_err_dto(&e),
            ));
        }
    };
    let Some(module) = modules.iter().find(|m| m.module_id == req.module_id) else {
        return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseStateDto>::err(
            BridgeErrorDto::bridge(
                "ModuleNotFound",
                format!("unknown module '{}'", req.module_id),
            ),
        ));
    };
    let sess = match ExerciseSession::start(module, &req.item_id) {
        Ok(s) => s,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseStateDto>::err(
                curriculum_err_dto(&e),
            ));
        }
    };
    let report = match sess.state_report() {
        Ok(r) => r,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseStateDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    let id = NEXT_EXERCISE_ID.fetch_add(1, Ordering::Relaxed);
    let mut guard = match exercise_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseStateDto>::err(
                BridgeErrorDto::bridge("MutexPoisoned", "exercise registry poisoned"),
            ));
        }
    };
    guard.insert(id, sess);
    serialize_curriculum_envelope(BridgeEnvelope::success(ExerciseStateDto::from_report(
        id, &report,
    )))
}

/// Evaluates one candidate learner move on an active exercise session.
pub fn handle_submit_exercise_move(exercise_id: u64, req_json: &str) -> String {
    let req: SubmitExerciseMoveRequestDto = match serde_json::from_str(req_json) {
        Ok(r) => r,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseMoveResultDto>::err(
                BridgeErrorDto::bridge(
                    "InvalidPayload",
                    format!("bad SubmitExerciseMoveRequest: {e}"),
                ),
            ));
        }
    };
    let promo = match parse_promo_kind(req.promotion.as_deref()) {
        Ok(p) => p,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseMoveResultDto>::err(e));
        }
    };
    let mut guard = match exercise_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseMoveResultDto>::err(
                BridgeErrorDto::bridge("MutexPoisoned", "exercise registry poisoned"),
            ));
        }
    };
    let Some(sess) = guard.get_mut(&exercise_id) else {
        return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseMoveResultDto>::err(
            BridgeErrorDto::bridge(
                "InvalidExercise",
                format!("unknown exercise id {exercise_id}"),
            ),
        ));
    };
    match sess.submit_move(&req.from, &req.to, promo) {
        Ok(res) => serialize_curriculum_envelope(BridgeEnvelope::success(
            ExerciseMoveResultDto::from_core(exercise_id, &res),
        )),
        Err(e) => serialize_curriculum_envelope(BridgeEnvelope::<ExerciseMoveResultDto>::err(
            curriculum_err_dto(&e),
        )),
    }
}

/// Reveals the next progressive hint tier on an active exercise session.
pub fn handle_request_exercise_hint(exercise_id: u64, max_limit: i32) -> String {
    let limit = u8::try_from(max_limit).ok();
    let mut guard = match exercise_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseStateDto>::err(
                BridgeErrorDto::bridge("MutexPoisoned", "exercise registry poisoned"),
            ));
        }
    };
    let Some(sess) = guard.get_mut(&exercise_id) else {
        return serialize_curriculum_envelope(BridgeEnvelope::<ExerciseStateDto>::err(
            BridgeErrorDto::bridge(
                "InvalidExercise",
                format!("unknown exercise id {exercise_id}"),
            ),
        ));
    };
    match sess.reveal_next_hint(limit) {
        Ok(rep) => serialize_curriculum_envelope(BridgeEnvelope::success(
            ExerciseStateDto::from_report(exercise_id, &rep),
        )),
        Err(e) => serialize_curriculum_envelope(BridgeEnvelope::<ExerciseStateDto>::err(
            curriculum_err_dto(&e),
        )),
    }
}

/// Destroys a previously created interactive exercise session.
pub fn handle_destroy_exercise(exercise_id: u64) -> String {
    let mut guard = match exercise_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<bool>::err(
                BridgeErrorDto::bridge("MutexPoisoned", "exercise registry poisoned"),
            ));
        }
    };
    serialize_curriculum_envelope(BridgeEnvelope::success(
        guard.remove(&exercise_id).is_some(),
    ))
}

/// Evaluates whether a set of item attempt summaries passes a module mastery checkpoint.
pub fn handle_evaluate_checkpoint(req_json: &str) -> String {
    let req: EvaluateCheckpointRequestDto = match serde_json::from_str(req_json) {
        Ok(r) => r,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<CheckpointEvaluation>::err(
                BridgeErrorDto::bridge(
                    "InvalidPayload",
                    format!("bad EvaluateCheckpointRequest: {e}"),
                ),
            ));
        }
    };
    let modules = match builtin_curriculum_modules() {
        Ok(m) => m,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<CheckpointEvaluation>::err(
                curriculum_err_dto(&e),
            ));
        }
    };
    let Some(module) = modules.iter().find(|m| m.module_id == req.module_id) else {
        return serialize_curriculum_envelope(BridgeEnvelope::<CheckpointEvaluation>::err(
            BridgeErrorDto::bridge(
                "ModuleNotFound",
                format!("unknown module '{}'", req.module_id),
            ),
        ));
    };
    serialize_curriculum_envelope(BridgeEnvelope::success(evaluate_checkpoint(
        module,
        &req.attempts,
    )))
}

/// Interactive Visual Notation Explorer entry DTO.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct NotationSymbolEntryDto {
    /// Entry slug.
    pub id: String,
    /// SAN/PGN symbol (`"#"`, `"+"`, `"O-O-O"`, `"e.p."`, etc.).
    pub symbol: String,
    /// Human-readable title.
    pub title: String,
    /// Concise notation explanation.
    pub summary: String,
    /// Provenance tag (`"instructional_illustration"`).
    pub annotation_source: String,
    /// Validated highlight squares.
    pub highlights: Vec<String>,
    /// Validated instructional arrows.
    pub arrows: Vec<GuidedArrowDto>,
    /// Board state before example move.
    pub snapshot_before: BoardSnapshotDto,
    /// Authoritative move transition demonstrating the symbol.
    pub transition: CommittedTransitionDto,
}

impl From<&NotationSymbolEntry> for NotationSymbolEntryDto {
    fn from(n: &NotationSymbolEntry) -> Self {
        Self {
            id: n.id.clone(),
            symbol: n.symbol.clone(),
            title: n.title.clone(),
            summary: n.summary.clone(),
            annotation_source: n.annotation_source.clone(),
            highlights: n.highlights.clone(),
            arrows: n.arrows.iter().map(GuidedArrowDto::from).collect(),
            snapshot_before: BoardSnapshotDto::from(&n.snapshot_before),
            transition: CommittedTransitionDto::from_core(&n.transition, &[]),
        }
    }
}

/// Offline verified Chess Encyclopedia article DTO.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct EncyclopediaEntryDto {
    /// Entry slug.
    pub id: String,
    /// Article title.
    pub title: String,
    /// Classification category.
    pub category: EncyclopediaCategory,
    /// Searchable tags.
    pub tags: Vec<String>,
    /// Detailed explanation.
    pub summary: String,
    /// Key strategic/tactical takeaway.
    pub key_takeaway: String,
    /// Optional deep-link curriculum module ID.
    pub related_module_id: Option<String>,
    /// Provenance tag (`"instructional_illustration"`).
    pub annotation_source: String,
    /// Validated highlight squares.
    pub highlights: Vec<String>,
    /// Validated instructional arrows.
    pub arrows: Vec<GuidedArrowDto>,
    /// Authoritative illustrative board snapshot.
    pub example_snapshot: BoardSnapshotDto,
}

impl From<&EncyclopediaEntry> for EncyclopediaEntryDto {
    fn from(e: &EncyclopediaEntry) -> Self {
        Self {
            id: e.id.clone(),
            title: e.title.clone(),
            category: e.category,
            tags: e.tags.clone(),
            summary: e.summary.clone(),
            key_takeaway: e.key_takeaway.clone(),
            related_module_id: e.related_module_id.clone(),
            annotation_source: e.annotation_source.clone(),
            highlights: e.highlights.clone(),
            arrows: e.arrows.iter().map(GuidedArrowDto::from).collect(),
            example_snapshot: BoardSnapshotDto::from(&e.example_snapshot),
        }
    }
}

/// Complete Subphase 4.3 Study Atlas DTO (Concept DAG + Notation + Encyclopedia).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct StudyAtlasDto {
    /// Acyclic prerequisite DAG with live lock/unlock state.
    pub concept_dag: ConceptDagReport,
    /// Interactive Visual Notation symbols.
    pub notation_symbols: Vec<NotationSymbolEntryDto>,
    /// Offline Chess Encyclopedia articles.
    pub encyclopedia: Vec<EncyclopediaEntryDto>,
}

impl From<&StudyAtlas> for StudyAtlasDto {
    fn from(a: &StudyAtlas) -> Self {
        Self {
            concept_dag: a.concept_dag.clone(),
            notation_symbols: a
                .notation_symbols
                .iter()
                .map(NotationSymbolEntryDto::from)
                .collect(),
            encyclopedia: a
                .encyclopedia
                .iter()
                .map(EncyclopediaEntryDto::from)
                .collect(),
        }
    }
}

/// Compiles and returns the Subphase 4.3 Study Atlas parameterized by `completed_module_ids` JSON (`Vec<String>`).
pub fn handle_get_study_atlas(completed_json: &str) -> String {
    let trimmed = completed_json.trim();
    let completed: Vec<String> = if trimmed.is_empty() {
        Vec::new()
    } else {
        match serde_json::from_str(trimmed) {
            Ok(v) => v,
            Err(e) => {
                return serialize_curriculum_envelope(BridgeEnvelope::<StudyAtlasDto>::err(
                    BridgeErrorDto::bridge(
                        "InvalidPayload",
                        format!("bad completed module list JSON: {e}"),
                    ),
                ));
            }
        }
    };

    match build_builtin_study_atlas(&completed) {
        Ok(atlas) => {
            serialize_curriculum_envelope(BridgeEnvelope::success(StudyAtlasDto::from(&atlas)))
        }
        Err(e) => serialize_curriculum_envelope(BridgeEnvelope::<StudyAtlasDto>::err(
            curriculum_err_dto(&e),
        )),
    }
}

/// Request payload for `studio_ffi_evaluate_post_game_review`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PostGameReviewRequestDto {
    /// Optional genuine UCI engine name (`None` for honest offline review).
    #[serde(default)]
    pub engine_name: Option<String>,
    /// Chronological mainline plies with optional before/after UCI evaluations.
    #[serde(default)]
    pub plies: Vec<ReviewPlyEvalInput>,
}

/// Evaluates Post-Game Review, move classifications (`ENGINE_INTEGRATION.md` §6),
/// accuracy%, critical moments, and Mistake DNA via `study_core::review`.
pub fn handle_evaluate_post_game_review(payload_json: &str) -> String {
    let trimmed = payload_json.trim();
    let req: PostGameReviewRequestDto = if trimmed.is_empty() {
        PostGameReviewRequestDto {
            engine_name: None,
            plies: Vec::new(),
        }
    } else {
        match serde_json::from_str(trimmed) {
            Ok(v) => v,
            Err(e) => {
                return serialize_curriculum_envelope(BridgeEnvelope::<PostGameReviewReport>::err(
                    BridgeErrorDto::bridge(
                        "InvalidPayload",
                        format!("bad post-game review request JSON: {e}"),
                    ),
                ));
            }
        }
    };

    match build_post_game_review(req.engine_name.as_deref(), &req.plies) {
        Ok(report) => serialize_curriculum_envelope(BridgeEnvelope::success(report)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<PostGameReviewReport>::err(
            BridgeErrorDto::bridge("InvalidReviewInput", message),
        )),
    }
}

/// Request payload for `studio_ffi_check_knight_hop`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CheckKnightHopRequestDto {
    /// Current algebraic knight square.
    pub current_square: String,
    /// Candidate destination square.
    pub next_square: String,
    /// Goal square.
    pub target_square: String,
    /// Blocked squares (`a1`..`h8`).
    #[serde(default)]
    pub blocked_squares: Vec<String>,
}

/// Request payload for `studio_ffi_grade_memory_reconstruction`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct GradeMemoryRequestDto {
    /// Target position canonical FEN.
    pub target_fen: String,
    /// Learner-placed pieces.
    #[serde(default)]
    pub submitted: Vec<MemoryPiecePlacement>,
}

/// Returns built-in Visualization, Coordinate, Knight-Tour & Blindfold Labs bundle.
pub fn handle_get_visualization_labs() -> String {
    match build_builtin_visualization_labs() {
        Ok(bundle) => serialize_curriculum_envelope(BridgeEnvelope::success(bundle)),
        Err(message) => {
            serialize_curriculum_envelope(BridgeEnvelope::<VisualizationLabsBundle>::err(
                BridgeErrorDto::bridge("VisualizationLabsError", message),
            ))
        }
    }
}

/// Validates a submitted Knight jump step against `chess_core::knight_attacks` and blocked squares.
pub fn handle_check_knight_hop(payload_json: &str) -> String {
    let req: CheckKnightHopRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<KnightHopCheckResult>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad knight hop JSON: {e}")),
            ));
        }
    };
    match check_knight_hop(
        &req.current_square,
        &req.next_square,
        &req.target_square,
        &req.blocked_squares,
    ) {
        Ok(res) => serialize_curriculum_envelope(BridgeEnvelope::success(res)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<KnightHopCheckResult>::err(
            BridgeErrorDto::bridge("InvalidSquare", message),
        )),
    }
}

/// Grades a blindfold memory reconstruction submission against canonical `target_fen`.
pub fn handle_grade_memory_reconstruction(payload_json: &str) -> String {
    let req: GradeMemoryRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<MemoryGradeReport>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad memory grade JSON: {e}")),
            ));
        }
    };
    match grade_memory_reconstruction(&req.target_fen, &req.submitted) {
        Ok(report) => serialize_curriculum_envelope(BridgeEnvelope::success(report)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<MemoryGradeReport>::err(
            BridgeErrorDto::bridge("InvalidMemorySubmission", message),
        )),
    }
}

/// Request payload for `studio_ffi_build_repertoire_from_pgn`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BuildRepertoireRequestDto {
    /// Stable identifier.
    pub id: String,
    /// Display name.
    pub name: String,
    /// `"white"` or `"black"`.
    pub side: RepertoireSide,
    /// Multi-branch PGN source.
    pub pgn: String,
}

/// Request payload for `studio_ffi_add_repertoire_move`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AddRepertoireMoveRequestDto {
    /// Existing opening repertoire state.
    pub repertoire: OpeningRepertoire,
    /// Target parent node ID.
    pub parent_node_id: usize,
    /// Legal UCI move string (`"e2e4"`, `"g1f3"`).
    pub move_uci: String,
    /// Optional commentary.
    #[serde(default)]
    pub comment: Option<String>,
}

/// Request payload for `studio_ffi_evaluate_repertoire_drill`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct EvaluateRepertoireDrillRequestDto {
    /// Existing opening repertoire state.
    pub repertoire: OpeningRepertoire,
    /// Active node ID being drilled.
    pub current_node_id: usize,
    /// Learner's submitted UCI move.
    pub submitted_uci: String,
}

/// Returns built-in curated Opening Repertoires compiled via `chess_core::parse_pgn`.
pub fn handle_list_builtin_repertoires() -> String {
    match builtin_opening_repertoires() {
        Ok(list) => serialize_curriculum_envelope(BridgeEnvelope::success(list)),
        Err(message) => {
            serialize_curriculum_envelope(BridgeEnvelope::<Vec<OpeningRepertoire>>::err(
                BridgeErrorDto::bridge("RepertoireError", message),
            ))
        }
    }
}

/// Builds a branching [`OpeningRepertoire`] with Zobrist transpositions from multi-line PGN.
pub fn handle_build_repertoire_from_pgn(payload_json: &str) -> String {
    let req: BuildRepertoireRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<OpeningRepertoire>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad repertoire PGN JSON: {e}")),
            ));
        }
    };
    match build_repertoire_from_pgn(&req.id, &req.name, req.side, &req.pgn) {
        Ok(rep) => serialize_curriculum_envelope(BridgeEnvelope::success(rep)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<OpeningRepertoire>::err(
            BridgeErrorDto::bridge("InvalidRepertoirePgn", message),
        )),
    }
}

/// Adds a legal move branch to an [`OpeningRepertoire`] and updates Zobrist transpositions.
pub fn handle_add_repertoire_move(payload_json: &str) -> String {
    let mut req: AddRepertoireMoveRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<OpeningRepertoire>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad add move JSON: {e}")),
            ));
        }
    };
    match add_repertoire_move(
        &mut req.repertoire,
        req.parent_node_id,
        &req.move_uci,
        req.comment.as_deref(),
    ) {
        Ok(_) => serialize_curriculum_envelope(BridgeEnvelope::success(req.repertoire)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<OpeningRepertoire>::err(
            BridgeErrorDto::bridge("IllegalRepertoireMove", message),
        )),
    }
}

/// Evaluates a learner drill move in an [`OpeningRepertoire`] with auto-reply & deviation detection.
pub fn handle_evaluate_repertoire_drill(payload_json: &str) -> String {
    let req: EvaluateRepertoireDrillRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(
                BridgeEnvelope::<RepertoireDrillStepResult>::err(BridgeErrorDto::bridge(
                    "InvalidPayload",
                    format!("bad drill JSON: {e}"),
                )),
            );
        }
    };
    match evaluate_repertoire_drill_move(&req.repertoire, req.current_node_id, &req.submitted_uci) {
        Ok(res) => serialize_curriculum_envelope(BridgeEnvelope::success(res)),
        Err(message) => {
            serialize_curriculum_envelope(BridgeEnvelope::<RepertoireDrillStepResult>::err(
                BridgeErrorDto::bridge("IllegalDrillMove", message),
            ))
        }
    }
}

/// Request payload for `studio_ffi_list_master_games`.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct ListMasterGamesRequestDto {
    /// Optional free-text player / opening / title query.
    #[serde(default)]
    pub query: Option<String>,
    /// Optional theme tag filter (`"development"`, `"endgame"`, etc.).
    #[serde(default)]
    pub theme: Option<String>,
    /// Optional historical era filter (`"romantic"`, `"classical"`, `"hypermodern"`, `"soviet_school"`, `"modern_computational"`).
    #[serde(default)]
    pub era: Option<String>,
    /// Optional strategic/tactical concept tag (`"pin"`, `"zugzwang"`, `"minority_attack"`, etc.).
    #[serde(default)]
    pub concept: Option<String>,
    /// Optional player name substring filter.
    #[serde(default)]
    pub player: Option<String>,
    /// Optional opening name or ECO code substring filter (`"C41"`, `"Sicilian"`, ...).
    #[serde(default)]
    pub opening: Option<String>,
}

/// Request payload for `studio_ffi_inspect_tablebase_position`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct InspectTablebaseRequestDto {
    /// Target board FEN to inspect.
    pub fen: String,
}

/// Request payload for `studio_ffi_parse_tablebase_response`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ParseTablebaseResponseRequestDto {
    /// Queried FEN.
    pub fen: String,
    /// Raw JSON string returned by genuine Syzygy HTTP probe.
    pub raw_json: String,
}

/// Filters and returns curated Master Games verified move-by-move by `chess_core::parse_pgn`.
pub fn handle_list_master_games(payload_json: &str) -> String {
    let trimmed = payload_json.trim();
    let req: ListMasterGamesRequestDto = if trimmed.is_empty() {
        ListMasterGamesRequestDto::default()
    } else {
        match serde_json::from_str(trimmed) {
            Ok(v) => v,
            Err(e) => {
                return serialize_curriculum_envelope(BridgeEnvelope::<Vec<MasterGameEntry>>::err(
                    BridgeErrorDto::bridge(
                        "InvalidPayload",
                        format!("bad master games query JSON: {e}"),
                    ),
                ));
            }
        }
    };
    let era = match req.era.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
        Some(raw) => match MasterGameEra::parse_filter(raw) {
            Some(parsed) => Some(parsed),
            None => {
                return serialize_curriculum_envelope(BridgeEnvelope::<Vec<MasterGameEntry>>::err(
                    BridgeErrorDto::bridge(
                        "InvalidPayload",
                        format!("unknown master game era: {raw}"),
                    ),
                ));
            }
        },
        None => None,
    };
    match search_master_games_filtered(
        req.query.as_deref(),
        req.theme.as_deref(),
        era,
        req.concept.as_deref(),
        req.player.as_deref(),
        req.opening.as_deref(),
    ) {
        Ok(list) => serialize_curriculum_envelope(BridgeEnvelope::success(list)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<Vec<MasterGameEntry>>::err(
            BridgeErrorDto::bridge("MasterGamesError", message),
        )),
    }
}

/// Inspects an endgame position strictly via `chess_core` without fabricating offline tablebase outcomes.
pub fn handle_inspect_tablebase_position(payload_json: &str) -> String {
    let req: InspectTablebaseRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<EndgameTablebaseReport>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad tablebase FEN JSON: {e}")),
            ));
        }
    };
    match inspect_endgame_tablebase_offline(&req.fen) {
        Ok(report) => serialize_curriculum_envelope(BridgeEnvelope::success(report)),
        Err(message) => {
            serialize_curriculum_envelope(BridgeEnvelope::<EndgameTablebaseReport>::err(
                BridgeErrorDto::bridge("InvalidFen", message),
            ))
        }
    }
}

/// Validates and parses an authentic online Syzygy JSON payload against FIDE legal moves.
pub fn handle_parse_tablebase_response(payload_json: &str) -> String {
    let req: ParseTablebaseResponseRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<EndgameTablebaseReport>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad parse tablebase JSON: {e}")),
            ));
        }
    };
    match parse_verified_syzygy_tablebase_response(&req.fen, &req.raw_json) {
        Ok(report) => serialize_curriculum_envelope(BridgeEnvelope::success(report)),
        Err(message) => {
            serialize_curriculum_envelope(BridgeEnvelope::<EndgameTablebaseReport>::err(
                BridgeErrorDto::bridge("InvalidTablebaseResponse", message),
            ))
        }
    }
}

/// Request DTO for opponent multi-game PGN preparation scouting (`Subphase 9.3`).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AnalyzeOpponentPgnRequestDto {
    /// Target player name matched against PGN `[White]` / `[Black]` headers.
    pub target_opponent: String,
    /// Multi-game PGN text to split and compile through `chess_core::parse_pgn`.
    pub multi_pgn: String,
}

/// Request DTO for ephemeral multi-branch deep calculation verification (`Subphase 9.3`).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct VerifyDeepCalculationRequestDto {
    /// Starting FEN from which all calculation lines begin.
    pub root_fen: String,
    /// Candidate branches containing SAN or UCI moves.
    pub branches: Vec<CalculationBranchInput>,
}

/// Request DTO for validating a Personal Study Notebook entry (`Subphase 9.3`).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ValidateStudyNoteRequestDto {
    /// Stable note identifier (optional; blank generates a normalized key).
    pub id: String,
    /// Note headline.
    pub title: String,
    /// Anchored FEN validated through `chess_core::GameSession::from_fen`.
    pub fen: String,
    /// Short classification tag (e.g. `Opening`, `Tactics`, `Endgame`).
    pub tag: String,
    /// Markdown / plain-text study commentary.
    pub body: String,
    /// Optional illustrative line in PGN format verified via `chess_core::parse_pgn`.
    #[serde(default)]
    pub line_pgn: Option<String>,
}

/// Analyzes multi-game opponent PGN input into an authoritative opening preparation dossier.
pub fn handle_analyze_opponent_pgn(payload_json: &str) -> String {
    let req: AnalyzeOpponentPgnRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<OpponentPgnDossier>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad opponent PGN JSON: {e}")),
            ));
        }
    };
    match analyze_opponent_pgn_dossier(&req.target_opponent, &req.multi_pgn) {
        Ok(dossier) => serialize_curriculum_envelope(BridgeEnvelope::success(dossier)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<OpponentPgnDossier>::err(
            BridgeErrorDto::bridge("OpponentPrepError", message),
        )),
    }
}

/// Verifies candidate deep-calculation lines against `chess_core` without mutating active sessions.
pub fn handle_verify_deep_calculation(payload_json: &str) -> String {
    let req: VerifyDeepCalculationRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<DeepCalculationReport>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad deep calculation JSON: {e}")),
            ));
        }
    };
    match verify_deep_calculation_tree(&req.root_fen, &req.branches) {
        Ok(report) => serialize_curriculum_envelope(BridgeEnvelope::success(report)),
        Err(message) => {
            serialize_curriculum_envelope(BridgeEnvelope::<DeepCalculationReport>::err(
                BridgeErrorDto::bridge("CalculationError", message),
            ))
        }
    }
}

/// Validates and normalizes a Personal Study Notebook entry via `chess_core`.
pub fn handle_validate_study_note(payload_json: &str) -> String {
    let req: ValidateStudyNoteRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<StudyNotebookNote>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad study note JSON: {e}")),
            ));
        }
    };
    match validate_study_note(
        &req.id,
        &req.title,
        &req.fen,
        &req.tag,
        &req.body,
        req.line_pgn.as_deref(),
    ) {
        Ok(note) => serialize_curriculum_envelope(BridgeEnvelope::success(note)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<StudyNotebookNote>::err(
            BridgeErrorDto::bridge("InvalidStudyNote", message),
        )),
    }
}

/// Returns a deterministic multi-game sample PGN bundle for Opponent Preparation Studio demos.
pub fn handle_sample_opponent_prep_pgn() -> String {
    serialize_curriculum_envelope(BridgeEnvelope::success(sample_opponent_prep_pgn()))
}

/// Request DTO for scheduling an FSRS spaced-repetition card review (`Subphase 10.1`).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ScheduleFsrsReviewRequestDto {
    /// Current card memory state.
    pub card: FsrsCardState,
    /// Recall rating (`"again"`, `"hard"`, `"good"`, `"easy"`).
    pub rating: FsrsRating,
    /// Day index when this review was completed.
    pub review_day: u32,
    /// Optional custom FSRS parameters (uses calibrated defaults when omitted).
    #[serde(default)]
    pub params: Option<FsrsParameters>,
}

/// Request DTO for aggregating telemetry events into a Mistake DNA profile (`Subphase 10.1`).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AnalyzeMistakeDnaRequestDto {
    /// Study/drill/post-game telemetry observations.
    pub events: Vec<StudyTelemetryEvent>,
}

/// Request DTO for prioritizing FSRS review cards against a Mistake DNA profile (`Subphase 10.1`).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RankAdaptiveQueueRequestDto {
    /// Candidate FSRS cards.
    pub cards: Vec<FsrsCardState>,
    /// Precomputed Mistake DNA profile (or pass `events` via `analyze_mistake_dna_profile`).
    pub profile: MistakeDnaProfile,
    /// Current day epoch used to measure overdue/retrievability risk.
    pub current_day: u32,
    /// Maximum items to return (`0` returns all).
    #[serde(default)]
    pub max_items: usize,
}

/// Schedules one FSRS spaced-repetition review step (`Subphase 10.1`).
pub fn handle_schedule_fsrs_review(payload_json: &str) -> String {
    let req: ScheduleFsrsReviewRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<FsrsReviewOutcome>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad FSRS review JSON: {e}")),
            ));
        }
    };
    let params = req.params.unwrap_or_default();
    match schedule_fsrs_review(&req.card, req.rating, req.review_day, &params) {
        Ok(outcome) => serialize_curriculum_envelope(BridgeEnvelope::success(outcome)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<FsrsReviewOutcome>::err(
            BridgeErrorDto::bridge("FsrsError", message),
        )),
    }
}

/// Aggregates study telemetry events into a ranked Mistake DNA weakness profile (`Subphase 10.1`).
pub fn handle_analyze_mistake_dna(payload_json: &str) -> String {
    let req: AnalyzeMistakeDnaRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<MistakeDnaProfile>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad Mistake DNA JSON: {e}")),
            ));
        }
    };
    let profile = analyze_mistake_dna_profile(&req.events);
    serialize_curriculum_envelope(BridgeEnvelope::success(profile))
}

/// Prioritizes FSRS review cards using forgetting-curve urgency + Mistake DNA boost (`Subphase 10.1`).
pub fn handle_rank_adaptive_queue(payload_json: &str) -> String {
    let req: RankAdaptiveQueueRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<Vec<AdaptiveQueueItem>>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad adaptive queue JSON: {e}")),
            ));
        }
    };
    let ranked =
        rank_adaptive_review_queue(&req.cards, &req.profile, req.current_day, req.max_items);
    serialize_curriculum_envelope(BridgeEnvelope::success(ranked))
}

/// Request DTO for exporting a verified local-first backup/sync bundle (`Subphase 11.1`).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ExportSyncBundleRequestDto {
    /// Unique bundle identifier.
    pub bundle_id: String,
    /// Originating device identifier.
    pub device_id: String,
    /// Export timestamp in milliseconds since Unix epoch.
    pub exported_at_epoch_ms: u64,
    /// Full local-first state payload to verify and checksum.
    pub payload: StudioSyncPayload,
}

/// Request DTO for verifying checksum/chess integrity and merging an incoming sync bundle (`Subphase 11.1`).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct VerifyMergeSyncBundleRequestDto {
    /// Current local-first payload.
    pub local_payload: StudioSyncPayload,
    /// Incoming serialized `StudioSyncBundle` JSON string.
    pub incoming_bundle_json: String,
    /// Merge output bundle identifier.
    pub merge_bundle_id: String,
    /// Local device identifier recording the merge.
    pub merge_device_id: String,
    /// Merge timestamp in milliseconds since Unix epoch.
    pub merged_at_epoch_ms: u64,
}

/// Validates and exports a checksum-authenticated backup/sync bundle (`Subphase 11.1`).
pub fn handle_export_sync_bundle(payload_json: &str) -> String {
    let req: ExportSyncBundleRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<StudioSyncBundle>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad sync export JSON: {e}")),
            ));
        }
    };
    match export_verified_sync_bundle(
        &req.bundle_id,
        &req.device_id,
        req.exported_at_epoch_ms,
        req.payload,
    ) {
        Ok(bundle) => serialize_curriculum_envelope(BridgeEnvelope::success(bundle)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<StudioSyncBundle>::err(
            BridgeErrorDto::bridge("SyncExportError", message),
        )),
    }
}

/// Verifies integrity checksum and chess validity of incoming backup/sync bundle and merges cleanly (`Subphase 11.1`).
pub fn handle_verify_and_merge_sync_bundle(payload_json: &str) -> String {
    let req: VerifyMergeSyncBundleRequestDto = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<SyncMergeReport>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad sync merge JSON: {e}")),
            ));
        }
    };
    match verify_and_merge_sync_bundles(
        &req.local_payload,
        &req.incoming_bundle_json,
        &req.merge_bundle_id,
        &req.merge_device_id,
        req.merged_at_epoch_ms,
    ) {
        Ok(report) => serialize_curriculum_envelope(BridgeEnvelope::success(report)),
        Err(message) => serialize_curriculum_envelope(BridgeEnvelope::<SyncMergeReport>::err(
            BridgeErrorDto::bridge("SyncMergeError", message),
        )),
    }
}

/// FFI-serializable per-ply frame specification with full authoritative `BoardSnapshotDto`
/// and `PieceDeltaDto` list (`Subphase 8.1.1`).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct VideoPlyFrameSpecDto {
    /// 0-based ply index (`0` = initial board).
    pub ply: usize,
    /// Move notation label (`"Start"`, `"1. e4"`, `"1... c5"`).
    pub move_number_label: String,
    /// FIDE SAN move (`"Start"` for ply 0).
    pub san: String,
    /// UCI string (`""` for ply 0).
    pub uci: String,
    /// Mover side (`"initial"`, `"white"`, `"black"`).
    pub side_to_move: String,
    /// Canonical FEN from `chess_core`.
    pub fen: String,
    /// Move origin square highlight.
    pub from_square: Option<String>,
    /// Move destination square highlight.
    pub to_square: Option<String>,
    /// Checked king square if side-to-move is in check.
    pub checking_king_square: Option<String>,
    /// Directional arrow origin square.
    pub arrow_from: Option<String>,
    /// Directional arrow destination square.
    pub arrow_to: Option<String>,
    /// Optional PGN annotation text.
    pub comment: Option<String>,
    /// Allocated output frames (`>= 1`).
    pub frame_count: u32,
    /// Hold duration in milliseconds.
    pub duration_ms: u32,
    /// Full authoritative board snapshot for vector offscreen rendering.
    pub snapshot: BoardSnapshotDto,
    /// Exact piece deltas from previous ply -> this ply.
    pub deltas: Vec<PieceDeltaDto>,
}

/// Complete FFI-serializable Game-to-Video render plan (`Subphase 8.1.1`).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct VideoRenderPlanDto {
    /// Banner title.
    pub title: String,
    /// White player header.
    pub white: String,
    /// Black player header.
    pub black: String,
    /// Event header.
    pub event: String,
    /// Date header.
    pub date: String,
    /// Canonical PGN result.
    pub result: String,
    /// Aspect ratio preset.
    pub aspect: VideoAspectPreset,
    /// Resolution preset.
    pub resolution: VideoResolutionPreset,
    /// Frame pixel width.
    pub width: u32,
    /// Frame pixel height.
    pub height: u32,
    /// Target FPS.
    pub fps: u32,
    /// Number of mainline moves (`frames.len() - 1`).
    pub total_plies: usize,
    /// Sum of `frame_count` across all plies.
    pub total_frames: u32,
    /// Sum of `duration_ms` across all plies.
    pub total_duration_ms: u32,
    /// Legal/source attribution footer text.
    pub source_attribution: String,
    /// Chronological per-ply frames (`0..=total_plies`).
    pub frames: Vec<VideoPlyFrameSpecDto>,
}

/// Compiles any PGN into a deterministic per-ply [`VideoRenderPlanDto`] via `chess_core::parse_pgn`.
pub fn handle_build_video_render_plan(payload_json: &str) -> String {
    let req: VideoRenderRequest = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<VideoRenderPlanDto>::err(
                BridgeErrorDto::bridge("InvalidPayload", format!("bad video plan JSON: {e}")),
            ));
        }
    };
    let plan: VideoRenderPlan = match build_video_render_plan(&req) {
        Ok(p) => p,
        Err(message) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<VideoRenderPlanDto>::err(
                BridgeErrorDto::bridge("VideoPlanError", message),
            ));
        }
    };

    let mut dto_frames = Vec::with_capacity(plan.frames.len());
    for f in plan.frames {
        let Some(ref core_snap) = f.core_snapshot else {
            return serialize_curriculum_envelope(BridgeEnvelope::<VideoRenderPlanDto>::err(
                BridgeErrorDto::bridge(
                    "VideoPlanError",
                    format!("missing core snapshot at ply {}", f.ply),
                ),
            ));
        };
        dto_frames.push(VideoPlyFrameSpecDto {
            ply: f.ply,
            move_number_label: f.move_number_label,
            san: f.san,
            uci: f.uci,
            side_to_move: f.side_to_move,
            fen: f.fen,
            from_square: f.from_square,
            to_square: f.to_square,
            checking_king_square: f.checking_king_square,
            arrow_from: f.arrow_from,
            arrow_to: f.arrow_to,
            comment: f.comment,
            frame_count: f.frame_count,
            duration_ms: f.duration_ms,
            snapshot: BoardSnapshotDto::from(core_snap),
            deltas: f.core_deltas.iter().map(PieceDeltaDto::from).collect(),
        });
    }

    serialize_curriculum_envelope(BridgeEnvelope::success(VideoRenderPlanDto {
        title: plan.title,
        white: plan.white,
        black: plan.black,
        event: plan.event,
        date: plan.date,
        result: plan.result,
        aspect: plan.aspect,
        resolution: plan.resolution,
        width: plan.width,
        height: plan.height,
        fps: plan.fps,
        total_plies: plan.total_plies,
        total_frames: plan.total_frames,
        total_duration_ms: plan.total_duration_ms,
        source_attribution: plan.source_attribution,
        frames: dto_frames,
    }))
}

/// Request payload for `handle_get_certification_overview`.
#[derive(Debug, Clone, Deserialize)]
pub struct CertificationOverviewRequestDto {
    /// Completed built-in curriculum module IDs tracked by the learner.
    #[serde(default)]
    pub completed_module_ids: Vec<String>,
    /// Already-earned mastery certificates persisted in SQLite/Web storage.
    #[serde(default)]
    pub earned_certificates: Vec<MasteryCertificate>,
}

/// Returns the 6-tier Mastery Certification progress overview (`Subphase 15.1.1`).
pub fn handle_get_certification_overview(payload_json: &str) -> String {
    let req: CertificationOverviewRequestDto = if payload_json.trim().is_empty() {
        CertificationOverviewRequestDto {
            completed_module_ids: Vec::new(),
            earned_certificates: Vec::new(),
        }
    } else {
        match serde_json::from_str(payload_json.trim()) {
            Ok(v) => v,
            Err(e) => {
                return serialize_curriculum_envelope(
                    BridgeEnvelope::<CertificationOverviewReport>::err(BridgeErrorDto::bridge(
                        "InvalidPayload",
                        format!("bad CertificationOverviewRequest: {e}"),
                    )),
                );
            }
        }
    };
    match get_certification_overview(&req.completed_module_ids, &req.earned_certificates) {
        Ok(report) => serialize_curriculum_envelope(BridgeEnvelope::success(report)),
        Err(msg) => {
            serialize_curriculum_envelope(BridgeEnvelope::<CertificationOverviewReport>::err(
                BridgeErrorDto::bridge("CertificationOverviewError", msg),
            ))
        }
    }
}

/// Grades a Mastery Certification assessment in Rust and returns a signed SVG/Markdown certificate if passed (`Subphase 15.1.1`).
pub fn handle_evaluate_certification_exam(payload_json: &str) -> String {
    let req: CertificationExamRequest = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<CertificationExamOutcome>::err(
                BridgeErrorDto::bridge(
                    "InvalidPayload",
                    format!("bad CertificationExamRequest: {e}"),
                ),
            ));
        }
    };
    match evaluate_certification_exam(&req) {
        Ok(outcome) => serialize_curriculum_envelope(BridgeEnvelope::success(outcome)),
        Err(msg) => serialize_curriculum_envelope(BridgeEnvelope::<CertificationExamOutcome>::err(
            BridgeErrorDto::bridge("CertificationExamError", msg),
        )),
    }
}

/// Returns the difficulty-ordered Timed Tactical puzzle ladder compiled from built-in curriculum (`Subphase 15.1.2`).
pub fn handle_get_timed_tactical_ladder() -> String {
    match build_timed_tactical_ladder() {
        Ok(ladder) => serialize_curriculum_envelope(BridgeEnvelope::success(ladder)),
        Err(msg) => {
            serialize_curriculum_envelope(BridgeEnvelope::<Vec<TacticalLadderPuzzle>>::err(
                BridgeErrorDto::bridge("TimedTacticsError", msg),
            ))
        }
    }
}

/// Ingests a finished Puzzle Rush or Survival run directly into FSRS v4.5 cards, telemetry & Mistake DNA (`Subphase 15.1.2`).
pub fn handle_complete_timed_tactical_run(payload_json: &str) -> String {
    let req: TimedTacticalRunRequest = match serde_json::from_str(payload_json.trim()) {
        Ok(v) => v,
        Err(e) => {
            return serialize_curriculum_envelope(BridgeEnvelope::<TimedTacticalRunSummary>::err(
                BridgeErrorDto::bridge(
                    "InvalidPayload",
                    format!("bad TimedTacticalRunRequest: {e}"),
                ),
            ));
        }
    };
    match evaluate_timed_tactical_run(&req) {
        Ok(summary) => serialize_curriculum_envelope(BridgeEnvelope::success(summary)),
        Err(msg) => serialize_curriculum_envelope(BridgeEnvelope::<TimedTacticalRunSummary>::err(
            BridgeErrorDto::bridge("TimedTacticsError", msg),
        )),
    }
}

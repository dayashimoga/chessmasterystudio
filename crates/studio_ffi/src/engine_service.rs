//! Safe engine registry and JSON request handlers backing native subprocess
//! and WebWorker UCI protocol endpoints (`ADR-0002`, `ADR-0006`).

#![forbid(unsafe_code)]

use std::collections::BTreeMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};

use analysis_core::{
    build_grounded_fact_sheet, build_llm_coach_prompt_for_persona, diagnose_candidate_move,
    evaluate_gm_thinking_workflow, explain_position_with_persona, rank_candidate_moves,
    select_builtin_sparring_move, BuiltinSparringMove, BuiltinSparringRequest,
    CandidateMoveDiagnosis, CandidateMoveEvalInput, CoachExplanationResponse, CoachPersona,
    GmWorkflowInput, GmWorkflowReport, GroundedLlmPromptPayload, GroundedPvSummary,
    OfflineGroundedCoach, RankedCandidateMove,
};
use chess_core::GameSession;
use engine_uci::{
    null_move_fen, select_style_move_from_evaluation, EngineError, EngineEvaluation, EngineOptions,
    EngineStatusReport, OpponentPlayingStyle, SearchRequest, StyledEngineMove, UciStateMachine,
};
use serde::{Deserialize, Serialize};

use crate::dto::{BoardSnapshotDto, BridgeEnvelope, BridgeErrorDto};

#[cfg(not(target_arch = "wasm32"))]
use std::path::PathBuf;
#[cfg(not(target_arch = "wasm32"))]
use std::time::Duration;

#[cfg(not(target_arch = "wasm32"))]
use engine_uci::{diagnose_engine_discovery, EngineDiscoveryReport, NativeUciEngine};

static NEXT_ENGINE_ID: AtomicU64 = AtomicU64::new(1);
static MACHINES: OnceLock<Mutex<BTreeMap<u64, UciStateMachine>>> = OnceLock::new();

#[cfg(not(target_arch = "wasm32"))]
static NATIVE_ENGINES: OnceLock<Mutex<BTreeMap<u64, NativeUciEngine>>> = OnceLock::new();

fn machine_map() -> &'static Mutex<BTreeMap<u64, UciStateMachine>> {
    MACHINES.get_or_init(|| Mutex::new(BTreeMap::new()))
}

#[cfg(not(target_arch = "wasm32"))]
fn native_engine_map() -> &'static Mutex<BTreeMap<u64, NativeUciEngine>> {
    NATIVE_ENGINES.get_or_init(|| Mutex::new(BTreeMap::new()))
}

fn serialize_envelope<T: Serialize>(env: BridgeEnvelope<T>) -> String {
    match serde_json::to_string(&env) {
        Ok(json) => json,
        Err(e) => format!(
            r#"{{"ok":false,"data":null,"error":{{"code":"SerializationError","message":"{}"}}}}"#,
            e.to_string().replace('"', "\\\"")
        ),
    }
}

fn err_json<T: Serialize>(code: &str, msg: impl Into<String>) -> String {
    serialize_envelope(BridgeEnvelope::<T>::err(BridgeErrorDto::bridge(code, msg)))
}

fn engine_err_code(err: &EngineError) -> &'static str {
    match err {
        EngineError::BinaryNotFound(_) => "BinaryNotFound",
        EngineError::InvalidBinaryPath(_) => "InvalidBinaryPath",
        EngineError::ProcessSpawnFailed(_) => "ProcessSpawnFailed",
        EngineError::HandshakeTimeout(_) => "HandshakeTimeout",
        EngineError::InvalidPositionFen(_) => "InvalidPositionFen",
        EngineError::MalformedUciOutput(_) => "MalformedUciOutput",
        EngineError::BrokenPipe(_) => "BrokenPipe",
        EngineError::WatchdogTimeout(_) => "WatchdogTimeout",
        EngineError::UnsupportedPlatform(_) => "UnsupportedPlatform",
    }
}

fn err_from_engine<T: Serialize>(err: &EngineError) -> String {
    err_json::<T>(engine_err_code(err), err.to_string())
}

/// Request payload for spawning/connecting a native or worker engine.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct EngineConnectRequestDto {
    /// Optional explicit path to a standalone Stockfish executable.
    pub binary_path: Option<String>,
    /// Candidate executable paths to probe before `STOCKFISH_PATH` / `PATH`.
    #[serde(default)]
    pub candidates: Vec<String>,
    /// Initial UCI engine options.
    pub options: Option<EngineOptions>,
    /// Descriptive transport label (e.g. `"stockfish-worker"`).
    pub transport_label: Option<String>,
}

/// Response returned after connecting a native OS child-process engine.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NativeEngineConnectedDto {
    /// Engine handle ID for future searches and shutdown.
    pub engine_id: u64,
    /// Verified UCI status snapshot.
    pub status: EngineStatusReport,
}

/// Snapshot returned when polling native subprocess evaluations.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NativeEnginePollDto {
    /// Current engine status.
    pub status: EngineStatusReport,
    /// Newly emitted White-relative evaluations since the previous poll.
    pub evaluations: Vec<EngineEvaluation>,
}

/// Transport-agnostic step output returned by `UciStateMachine` endpoints.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MachineStepDto {
    /// UCI command lines to transmit to the WebWorker/process.
    pub outgoing_commands: Vec<String>,
    /// Evaluation produced by the incoming line/transition, if any.
    pub evaluation: Option<EngineEvaluation>,
    /// Current engine state report.
    pub status: EngineStatusReport,
}

/// Creation payload for a transport-agnostic `UciStateMachine`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MachineCreatedDto {
    /// State machine handle ID.
    pub machine_id: u64,
    /// Initial handshake step (`["uci"]`).
    pub step: MachineStepDto,
}

/// Spawns and performs UCI handshake with a native standalone Stockfish binary.
#[cfg(not(target_arch = "wasm32"))]
pub fn handle_native_engine_connect(payload_json: &str) -> String {
    let req: EngineConnectRequestDto = if payload_json.trim().is_empty() {
        EngineConnectRequestDto::default()
    } else {
        match serde_json::from_str(payload_json) {
            Ok(r) => r,
            Err(e) => {
                return err_json::<NativeEngineConnectedDto>(
                    "InvalidJson",
                    format!("Invalid connect payload: {e}"),
                )
            }
        }
    };

    let options = req.options.unwrap_or_default();
    let engine_res = if let Some(path) = req
        .binary_path
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        NativeUciEngine::spawn(&PathBuf::from(path), options)
    } else {
        let candidates: Vec<PathBuf> = req.candidates.into_iter().map(PathBuf::from).collect();
        NativeUciEngine::spawn_discovered(&candidates, options)
    };

    let mut engine = match engine_res {
        Ok(eng) => eng,
        Err(e) => return err_from_engine::<NativeEngineConnectedDto>(&e),
    };

    let status = match engine.wait_until_ready(Duration::from_millis(2500)) {
        Ok(s) => s,
        Err(e) => {
            engine.shutdown();
            return err_from_engine::<NativeEngineConnectedDto>(&e);
        }
    };

    let id = NEXT_ENGINE_ID.fetch_add(1, Ordering::Relaxed);
    let mut guard = match native_engine_map().lock() {
        Ok(g) => g,
        Err(_) => {
            engine.shutdown();
            return err_json::<NativeEngineConnectedDto>(
                "MutexPoisoned",
                "native engine registry poisoned",
            );
        }
    };
    guard.insert(id, engine);

    serialize_envelope(BridgeEnvelope::success(NativeEngineConnectedDto {
        engine_id: id,
        status,
    }))
}

/// Fallback when compiled cleanly for `wasm32`: native OS child process unavailable.
#[cfg(target_arch = "wasm32")]
pub fn handle_native_engine_connect(_payload_json: &str) -> String {
    err_json::<NativeEngineConnectedDto>(
        "UnsupportedPlatform",
        "Native OS child-process engine unavailable on WebAssembly; use WebWorker transport",
    )
}

/// Probes cross-platform Stockfish paths and returns structured availability diagnostics.
#[cfg(not(target_arch = "wasm32"))]
pub fn handle_native_engine_discover(payload_json: &str) -> String {
    let req: EngineConnectRequestDto = if payload_json.trim().is_empty() {
        EngineConnectRequestDto::default()
    } else {
        match serde_json::from_str(payload_json) {
            Ok(r) => r,
            Err(e) => {
                return err_json::<EngineDiscoveryReport>(
                    "InvalidJson",
                    format!("Invalid discover payload: {e}"),
                )
            }
        }
    };

    let mut candidates: Vec<PathBuf> = Vec::new();
    if let Some(explicit) = req
        .binary_path
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        candidates.push(PathBuf::from(explicit));
    }
    candidates.extend(req.candidates.into_iter().map(PathBuf::from));
    let report = diagnose_engine_discovery(&candidates);
    serialize_envelope(BridgeEnvelope::success(report))
}

/// Fallback when compiled for `wasm32`: returns WebWorker discovery guidance.
#[cfg(target_arch = "wasm32")]
pub fn handle_native_engine_discover(_payload_json: &str) -> String {
    #[derive(Serialize)]
    struct WebDiscoveryReport {
        platform: &'static str,
        arch: &'static str,
        subprocess_supported: bool,
        discovered_path: Option<String>,
        is_executable: bool,
        sha256_hex: Option<String>,
        probed_candidates: Vec<String>,
        guidance: &'static str,
    }
    serialize_envelope(BridgeEnvelope::success(WebDiscoveryReport {
        platform: "web",
        arch: "wasm32",
        subprocess_supported: false,
        discovered_path: None,
        is_executable: false,
        sha256_hex: None,
        probed_candidates: vec!["stockfish_worker.js".to_owned()],
        guidance: "Web/PWA uses isolated WebWorker UCI transport (`stockfish_worker.js`). Configure a Stockfish WASM worker script URL when using local live analysis.",
    }))
}

/// Submits a search request to a connected native engine.
#[cfg(not(target_arch = "wasm32"))]
pub fn handle_native_engine_search(engine_id: u64, payload_json: &str) -> String {
    let req: SearchRequest = match serde_json::from_str(payload_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<bool>("InvalidJson", format!("Invalid SearchRequest JSON: {e}"))
        }
    };
    let guard = match native_engine_map().lock() {
        Ok(g) => g,
        Err(_) => return err_json::<bool>("MutexPoisoned", "native engine registry poisoned"),
    };
    let Some(engine) = guard.get(&engine_id) else {
        return err_json::<bool>("InvalidEngineId", format!("Unknown engine_id {engine_id}"));
    };
    match engine.request_search(req) {
        Ok(()) => serialize_envelope(BridgeEnvelope::success(true)),
        Err(e) => err_from_engine::<bool>(&e),
    }
}

/// Cancels any active native search not matching `current_epoch`.
#[cfg(not(target_arch = "wasm32"))]
pub fn handle_native_engine_cancel_epoch(engine_id: u64, current_epoch: u64) -> String {
    let guard = match native_engine_map().lock() {
        Ok(g) => g,
        Err(_) => return err_json::<bool>("MutexPoisoned", "native engine registry poisoned"),
    };
    let Some(engine) = guard.get(&engine_id) else {
        return err_json::<bool>("InvalidEngineId", format!("Unknown engine_id {engine_id}"));
    };
    match engine.cancel_stale_epoch(current_epoch) {
        Ok(()) => serialize_envelope(BridgeEnvelope::success(true)),
        Err(e) => err_from_engine::<bool>(&e),
    }
}

/// Polls status and drains newly completed/in-flight evaluations from a native engine.
#[cfg(not(target_arch = "wasm32"))]
pub fn handle_native_engine_poll(engine_id: u64) -> String {
    let guard = match native_engine_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<NativeEnginePollDto>(
                "MutexPoisoned",
                "native engine registry poisoned",
            )
        }
    };
    let Some(engine) = guard.get(&engine_id) else {
        return err_json::<NativeEnginePollDto>(
            "InvalidEngineId",
            format!("Unknown engine_id {engine_id}"),
        );
    };
    let _ = engine.check_watchdog();
    let status = match engine.status() {
        Ok(s) => s,
        Err(e) => return err_from_engine::<NativeEnginePollDto>(&e),
    };
    let evaluations = match engine.drain_evaluations() {
        Ok(ev) => ev,
        Err(e) => return err_from_engine::<NativeEnginePollDto>(&e),
    };
    serialize_envelope(BridgeEnvelope::success(NativeEnginePollDto {
        status,
        evaluations,
    }))
}

/// Shuts down and removes a native engine handle cleanly.
#[cfg(not(target_arch = "wasm32"))]
pub fn handle_native_engine_destroy(engine_id: u64) -> String {
    let mut guard = match native_engine_map().lock() {
        Ok(g) => g,
        Err(_) => return err_json::<bool>("MutexPoisoned", "native engine registry poisoned"),
    };
    let removed = guard.remove(&engine_id).is_some();
    serialize_envelope(BridgeEnvelope::success(removed))
}

/// Fallback on `wasm32`: native OS child-process search unavailable.
#[cfg(target_arch = "wasm32")]
pub fn handle_native_engine_search(_engine_id: u64, _payload_json: &str) -> String {
    err_json::<bool>("UnsupportedPlatform", "Use uci_machine endpoints on WASM")
}

/// Fallback on `wasm32`: native OS child-process epoch cancel unavailable.
#[cfg(target_arch = "wasm32")]
pub fn handle_native_engine_cancel_epoch(_engine_id: u64, _current_epoch: u64) -> String {
    err_json::<bool>("UnsupportedPlatform", "Use uci_machine endpoints on WASM")
}

/// Fallback on `wasm32`: native OS child-process polling unavailable.
#[cfg(target_arch = "wasm32")]
pub fn handle_native_engine_poll(_engine_id: u64) -> String {
    err_json::<NativeEnginePollDto>("UnsupportedPlatform", "Use uci_machine endpoints on WASM")
}

/// Fallback on `wasm32`: native OS child-process shutdown unavailable.
#[cfg(target_arch = "wasm32")]
pub fn handle_native_engine_destroy(_engine_id: u64) -> String {
    serialize_envelope(BridgeEnvelope::success(false))
}

/// Creates a transport-agnostic `UciStateMachine` (used by WebWorker Stockfish WASM bridge).
pub fn handle_uci_machine_create(payload_json: &str, now_ms: u64) -> String {
    let req: EngineConnectRequestDto = if payload_json.trim().is_empty() {
        EngineConnectRequestDto::default()
    } else {
        match serde_json::from_str(payload_json) {
            Ok(r) => r,
            Err(e) => {
                return err_json::<MachineCreatedDto>(
                    "InvalidJson",
                    format!("Invalid machine config JSON: {e}"),
                )
            }
        }
    };

    let mut machine = UciStateMachine::new(req.options.unwrap_or_default());
    let step = machine.begin_handshake(now_ms, req.transport_label);
    let status = machine.status_report();

    let id = NEXT_ENGINE_ID.fetch_add(1, Ordering::Relaxed);
    let mut guard = match machine_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<MachineCreatedDto>("MutexPoisoned", "machine registry poisoned")
        }
    };
    guard.insert(id, machine);

    serialize_envelope(BridgeEnvelope::success(MachineCreatedDto {
        machine_id: id,
        step: MachineStepDto {
            outgoing_commands: step.outgoing_commands,
            evaluation: step.evaluation,
            status,
        },
    }))
}

/// Feeds an incoming UCI line (from WebWorker) into a `UciStateMachine`.
pub fn handle_uci_machine_on_line(machine_id: u64, line: &str, now_ms: u64) -> String {
    let mut guard = match machine_map().lock() {
        Ok(g) => g,
        Err(_) => return err_json::<MachineStepDto>("MutexPoisoned", "machine registry poisoned"),
    };
    let Some(machine) = guard.get_mut(&machine_id) else {
        return err_json::<MachineStepDto>(
            "InvalidMachineId",
            format!("Unknown machine_id {machine_id}"),
        );
    };
    match machine.on_uci_line(line, now_ms) {
        Ok(step) => serialize_envelope(BridgeEnvelope::success(MachineStepDto {
            outgoing_commands: step.outgoing_commands,
            evaluation: step.evaluation,
            status: machine.status_report(),
        })),
        Err(e) => {
            machine.mark_failed(e.clone(), now_ms);
            err_from_engine::<MachineStepDto>(&e)
        }
    }
}

/// Queues or launches a search on a `UciStateMachine`.
pub fn handle_uci_machine_request_search(machine_id: u64, req_json: &str, now_ms: u64) -> String {
    let req: SearchRequest = match serde_json::from_str(req_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<MachineStepDto>("InvalidJson", format!("Invalid SearchRequest: {e}"))
        }
    };
    let mut guard = match machine_map().lock() {
        Ok(g) => g,
        Err(_) => return err_json::<MachineStepDto>("MutexPoisoned", "machine registry poisoned"),
    };
    let Some(machine) = guard.get_mut(&machine_id) else {
        return err_json::<MachineStepDto>(
            "InvalidMachineId",
            format!("Unknown machine_id {machine_id}"),
        );
    };
    match machine.request_search(req, now_ms) {
        Ok(step) => serialize_envelope(BridgeEnvelope::success(MachineStepDto {
            outgoing_commands: step.outgoing_commands,
            evaluation: step.evaluation,
            status: machine.status_report(),
        })),
        Err(e) => err_from_engine::<MachineStepDto>(&e),
    }
}

/// Cancels any stale epoch on a `UciStateMachine`.
pub fn handle_uci_machine_cancel_epoch(machine_id: u64, current_epoch: u64, now_ms: u64) -> String {
    let mut guard = match machine_map().lock() {
        Ok(g) => g,
        Err(_) => return err_json::<MachineStepDto>("MutexPoisoned", "machine registry poisoned"),
    };
    let Some(machine) = guard.get_mut(&machine_id) else {
        return err_json::<MachineStepDto>(
            "InvalidMachineId",
            format!("Unknown machine_id {machine_id}"),
        );
    };
    let step = machine.cancel_stale_epoch(current_epoch, now_ms);
    serialize_envelope(BridgeEnvelope::success(MachineStepDto {
        outgoing_commands: step.outgoing_commands,
        evaluation: step.evaluation,
        status: machine.status_report(),
    }))
}

/// Checks watchdog timers on a `UciStateMachine`.
pub fn handle_uci_machine_check_watchdog(machine_id: u64, now_ms: u64) -> String {
    let mut guard = match machine_map().lock() {
        Ok(g) => g,
        Err(_) => {
            return err_json::<EngineStatusReport>("MutexPoisoned", "machine registry poisoned")
        }
    };
    let Some(machine) = guard.get_mut(&machine_id) else {
        return err_json::<EngineStatusReport>(
            "InvalidMachineId",
            format!("Unknown machine_id {machine_id}"),
        );
    };
    match machine.check_watchdog(now_ms) {
        Ok(()) => serialize_envelope(BridgeEnvelope::success(machine.status_report())),
        Err(e) => err_from_engine::<EngineStatusReport>(&e),
    }
}

/// Destroys a `UciStateMachine` handle.
pub fn handle_uci_machine_destroy(machine_id: u64) -> String {
    let mut guard = match machine_map().lock() {
        Ok(g) => g,
        Err(_) => return err_json::<bool>("MutexPoisoned", "machine registry poisoned"),
    };
    let removed = guard.remove(&machine_id).is_some();
    serialize_envelope(BridgeEnvelope::success(removed))
}

/// Computes an ephemeral null-move FEN (`Option<String>`) via `engine_uci` + `chess_core`
/// for genuine threat search (`ENGINE_INTEGRATION.md` §5.1). Returns `null` when side-to-move is in check.
pub fn handle_null_move_fen(fen: &str) -> String {
    match null_move_fen(fen) {
        Ok(res) => serialize_envelope(BridgeEnvelope::success(res)),
        Err(e) => err_from_engine::<Option<String>>(&e),
    }
}

/// Authoritatively validates a candidate FEN in Rust (`chess_core::parse_fen` + `GameSession`)
/// for Position Editor live legality checks without mutating active sessions.
pub fn handle_validate_position_fen(fen: &str) -> String {
    let sess = match GameSession::from_fen(fen) {
        Ok(s) => s,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<BoardSnapshotDto>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    match sess.snapshot() {
        Ok(snap) => serialize_envelope(BridgeEnvelope::success(BoardSnapshotDto::from(&snap))),
        Err(e) => serialize_envelope(BridgeEnvelope::<BoardSnapshotDto>::err(
            BridgeErrorDto::from_studio(&e),
        )),
    }
}

/// Computes deterministic structural, tactical, SEE exchange, heatmap, pawn-structure,
/// king-safety, and mobility analytics via `analysis_core::analyze_fen`.
pub fn handle_analyze_position(fen: &str) -> String {
    match analysis_core::analyze_fen(fen) {
        Ok(report) => serialize_envelope(BridgeEnvelope::success(report)),
        Err(e) => serialize_envelope(BridgeEnvelope::<analysis_core::PositionXRayReport>::err(
            BridgeErrorDto::from_studio(&e),
        )),
    }
}

/// Request payload for `handle_explain_position`.
#[derive(Debug, Clone, Deserialize)]
pub struct ExplainPositionRequestDto {
    /// Target FEN string to validate and analyze via `chess_core` + `analysis_core`.
    pub fen: String,
    /// Optional genuine UCI engine name when engine search PVs are attached.
    #[serde(default)]
    pub engine_name: Option<String>,
    /// Genuine UCI principal-variation lines (empty when running offline).
    #[serde(default)]
    pub pv_lines: Vec<GroundedPvSummary>,
    /// Optional coaching focus (`"overview"`, `"threats"`, `"plan"`, `"king_safety"`, etc.).
    #[serde(default)]
    pub focus_question: Option<String>,
    /// Coaching persona (`"beginner"`, `"tactical"`, `"strategic"`, `"grandmaster"`).
    #[serde(default)]
    pub persona: CoachPersona,
}

/// Generates a verified offline/engine-grounded explanation via `analysis_core::OfflineGroundedCoach`.
pub fn handle_explain_position(payload_json: &str) -> String {
    let req: ExplainPositionRequestDto = match serde_json::from_str(payload_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<CoachExplanationResponse>(
                "InvalidPayload",
                format!("Failed to parse explain_position payload: {e}"),
            );
        }
    };
    let adapter = OfflineGroundedCoach;
    match explain_position_with_persona(
        &adapter,
        &req.fen,
        req.engine_name.as_deref(),
        &req.pv_lines,
        req.persona,
        req.focus_question.as_deref(),
    ) {
        Ok(res) => serialize_envelope(BridgeEnvelope::success(res)),
        Err(msg) => err_json::<CoachExplanationResponse>("ExplainPositionFailed", msg),
    }
}

/// Request payload for `handle_diagnose_candidate_move`.
#[derive(Debug, Clone, Deserialize)]
pub struct DiagnoseCandidateMoveRequestDto {
    /// Source FEN validated by `chess_core`.
    pub fen: String,
    /// Candidate move origin square (`"e2"`).
    pub from: String,
    /// Candidate move destination square (`"e4"`).
    pub to: String,
    /// Optional promotion piece kind (`"queen"`, `"rook"`, `"bishop"`, `"knight"`).
    #[serde(default)]
    pub promotion: Option<String>,
    /// Genuine pre-move UCI centipawns (White perspective).
    #[serde(default)]
    pub before_score_cp: Option<i32>,
    /// Genuine pre-move UCI mate distance.
    #[serde(default)]
    pub before_mate_in: Option<i32>,
    /// Genuine post-move UCI centipawns (White perspective).
    #[serde(default)]
    pub after_score_cp: Option<i32>,
    /// Genuine post-move UCI mate distance.
    #[serde(default)]
    pub after_mate_in: Option<i32>,
    /// Verified UCI engine name when engine scores are attached.
    #[serde(default)]
    pub engine_name: Option<String>,
    /// Genuine best alternative SAN from root engine search.
    #[serde(default)]
    pub best_alternative_san: Option<String>,
    /// Genuine PV moves supporting `best_alternative_san`.
    #[serde(default)]
    pub best_alternative_pv: Vec<String>,
}

/// Evaluates a candidate move ephemerally via `analysis_core::diagnose_candidate_move`.
pub fn handle_diagnose_candidate_move(payload_json: &str) -> String {
    let req: DiagnoseCandidateMoveRequestDto = match serde_json::from_str(payload_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<CandidateMoveDiagnosis>(
                "InvalidPayload",
                format!("Failed to parse diagnose_candidate_move payload: {e}"),
            );
        }
    };
    let input = CandidateMoveEvalInput {
        from: req.from,
        to: req.to,
        promotion: req.promotion,
        before_score_cp: req.before_score_cp,
        before_mate_in: req.before_mate_in,
        after_score_cp: req.after_score_cp,
        after_mate_in: req.after_mate_in,
        engine_name: req.engine_name,
        best_alternative_san: req.best_alternative_san,
        best_alternative_pv: req.best_alternative_pv,
    };
    match diagnose_candidate_move(&req.fen, &input) {
        Ok(diag) => serialize_envelope(BridgeEnvelope::success(diag)),
        Err(msg) => err_json::<CandidateMoveDiagnosis>("DiagnoseCandidateMoveFailed", msg),
    }
}

/// Request payload for `handle_build_llm_coach_prompt`.
#[derive(Debug, Clone, Deserialize)]
pub struct BuildLlmPromptRequestDto {
    /// Target FEN string verified by `chess_core`.
    pub fen: String,
    /// Optional genuine UCI engine name.
    #[serde(default)]
    pub engine_name: Option<String>,
    /// Genuine UCI principal-variation lines (empty when offline).
    #[serde(default)]
    pub pv_lines: Vec<GroundedPvSummary>,
    /// Optional coaching focus (`"overview"`, `"threats"`, `"mistake"`, etc.).
    #[serde(default)]
    pub focus_question: Option<String>,
    /// Optional already-verified candidate move diagnosis to embed in prompt context.
    #[serde(default)]
    pub candidate_diagnosis: Option<CandidateMoveDiagnosis>,
    /// Active coaching persona (`"beginner"`, `"tactical"`, `"strategic"`, `"grandmaster"`).
    #[serde(default)]
    pub persona: CoachPersona,
}

/// Builds a sanitized, grounded LLM prompt envelope backed by Rust `analysis_core`.
pub fn handle_build_llm_coach_prompt(payload_json: &str) -> String {
    let req: BuildLlmPromptRequestDto = match serde_json::from_str(payload_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<GroundedLlmPromptPayload>(
                "InvalidPayload",
                format!("Failed to parse build_llm_coach_prompt payload: {e}"),
            );
        }
    };
    let sheet = match build_grounded_fact_sheet(&req.fen, req.engine_name.as_deref(), &req.pv_lines)
    {
        Ok(s) => s,
        Err(e) => {
            return serialize_envelope(BridgeEnvelope::<GroundedLlmPromptPayload>::err(
                BridgeErrorDto::from_studio(&e),
            ));
        }
    };
    let payload = build_llm_coach_prompt_for_persona(
        &sheet,
        req.persona,
        req.focus_question.as_deref(),
        req.candidate_diagnosis.as_ref(),
    );
    serialize_envelope(BridgeEnvelope::success(payload))
}

/// Evaluates the 4-step Think-Like-a-GM structured workflow via `analysis_core::evaluate_gm_thinking_workflow`.
pub fn handle_evaluate_gm_workflow(payload_json: &str) -> String {
    let req: GmWorkflowInput = match serde_json::from_str(payload_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<GmWorkflowReport>(
                "InvalidPayload",
                format!("Failed to parse evaluate_gm_workflow payload: {e}"),
            );
        }
    };
    match evaluate_gm_thinking_workflow(&req) {
        Ok(report) => serialize_envelope(BridgeEnvelope::success(report)),
        Err(msg) => err_json::<GmWorkflowReport>("EvaluateGmWorkflowFailed", msg),
    }
}

/// Request payload for `handle_select_style_move`.
#[derive(Debug, Clone, Deserialize)]
pub struct SelectStyleMoveRequestDto {
    /// Current canonical position FEN.
    pub fen: String,
    /// Genuine Stockfish evaluation containing Multi-PV candidate lines.
    pub evaluation: EngineEvaluation,
    /// Desired playing style filter (`balanced`, `aggressive`, `solid`, `endgame_focused`).
    pub style: OpponentPlayingStyle,
}

/// Selects a FIDE-verified move from genuine UCI Multi-PV output matching playing style.
pub fn handle_select_style_move(payload_json: &str) -> String {
    let req: SelectStyleMoveRequestDto = match serde_json::from_str(payload_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<Option<StyledEngineMove>>(
                "InvalidPayload",
                format!("Failed to parse select_style_move payload: {e}"),
            );
        }
    };
    match select_style_move_from_evaluation(&req.fen, &req.evaluation, req.style) {
        Ok(picked) => serialize_envelope(BridgeEnvelope::success(picked)),
        Err(e) => err_from_engine::<Option<StyledEngineMove>>(&e),
    }
}

/// Selects a deterministic, FIDE-legal built-in computer sparring move (`Subphase 12.1.1`)
/// with explicit non-Stockfish provenance when external Stockfish UCI is unavailable.
pub fn handle_select_sparring_move(payload_json: &str) -> String {
    let req: BuiltinSparringRequest = match serde_json::from_str(payload_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<BuiltinSparringMove>(
                "InvalidPayload",
                format!("Failed to parse select_sparring_move payload: {e}"),
            );
        }
    };
    match select_builtin_sparring_move(&req) {
        Ok(picked) => serialize_envelope(BridgeEnvelope::success(picked)),
        Err(msg) => err_json::<BuiltinSparringMove>("SparringMoveFailed", msg),
    }
}

/// Request payload for `handle_rank_candidate_moves`.
#[derive(Debug, Clone, Deserialize)]
pub struct RankCandidateMovesRequestDto {
    /// Target FEN string to rank legal candidate moves for.
    pub fen: String,
    /// Optional genuine UCI/SAN Multi-PV first moves to prioritize at the top.
    #[serde(default)]
    pub engine_pv_moves: Vec<String>,
}

/// Formats canonical FIDE SAN and ranks all legal candidate moves via `analysis_core::rank_candidate_moves`.
pub fn handle_rank_candidate_moves(payload_json: &str) -> String {
    let req: RankCandidateMovesRequestDto = match serde_json::from_str(payload_json) {
        Ok(r) => r,
        Err(e) => {
            return err_json::<Vec<RankedCandidateMove>>(
                "InvalidPayload",
                format!("Failed to parse rank_candidate_moves payload: {e}"),
            );
        }
    };
    match rank_candidate_moves(&req.fen, &req.engine_pv_moves) {
        Ok(ranked) => serialize_envelope(BridgeEnvelope::success(ranked)),
        Err(msg) => err_json::<Vec<RankedCandidateMove>>("RankCandidateMovesFailed", msg),
    }
}

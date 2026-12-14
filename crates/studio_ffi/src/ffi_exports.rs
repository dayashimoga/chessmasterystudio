//! Isolated `extern "C"` C-ABI and WASM linear-memory FFI entrypoints (`ADR-0006`).
//!
//! All `unsafe` pointer conversions are strictly confined to this module.

use core::slice;
use core::str;
use std::ffi::{c_char, CString};
use std::sync::atomic::{AtomicU32, Ordering};

use crate::{curriculum_service, engine_service, service};

static LAST_WASM_LEN: AtomicU32 = AtomicU32::new(0);

fn to_cstring_raw(s: String) -> *mut c_char {
    let safe_str = if s.contains('\0') {
        s.replace('\0', "\\u0000")
    } else {
        s
    };
    match CString::new(safe_str) {
        Ok(cs) => cs.into_raw(),
        Err(_) => {
            let fallback = CString::new(
                r#"{"ok":false,"data":null,"error":{"code":"CStringError","message":"null byte"}}"#,
            );
            match fallback {
                Ok(f) => f.into_raw(),
                Err(_) => core::ptr::null_mut(),
            }
        }
    }
}

fn read_utf8_slice<'a>(ptr: *const u8, len: usize) -> Result<&'a str, String> {
    if len == 0 {
        return Ok("");
    }
    if ptr.is_null() {
        return Err("null input pointer with non-zero length".to_owned());
    }
    if len > isize::MAX as usize {
        return Err("input buffer length exceeds platform address limit".to_owned());
    }
    // SAFETY: Caller guarantees `[ptr .. ptr + len]` is valid, readable memory for the duration of this FFI call.
    let bytes = unsafe { slice::from_raw_parts(ptr, len) };
    str::from_utf8(bytes).map_err(|e| format!("invalid UTF-8 input: {e}"))
}

fn invalid_utf8_json(msg: &str) -> String {
    format!(
        r#"{{"ok":false,"data":null,"error":{{"code":"InvalidUtf8","message":"{}"}}}}"#,
        msg.replace('"', "\\\"")
    )
}

/// Frees a C string previously returned by `studio_ffi_*` native functions.
///
/// # Safety
/// `ptr` must be either null or a pointer previously returned by `studio_ffi_*`
/// that has not yet been freed.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_free_cstring(ptr: *mut c_char) {
    if ptr.is_null() {
        return;
    }
    // SAFETY: Caller guarantees `ptr` came from `CString::into_raw` and is freed once.
    unsafe {
        drop(CString::from_raw(ptr));
    }
}

/// Creates a new chess session (optional FEN UTF-8 buffer) and returns a JSON `BridgeEnvelope<SessionCreatedDto>`.
#[no_mangle]
pub extern "C" fn studio_ffi_create_session(fen_ptr: *const u8, fen_len: usize) -> *mut c_char {
    let json = if fen_ptr.is_null() || fen_len == 0 {
        service::handle_create_session(None)
    } else {
        match read_utf8_slice(fen_ptr, fen_len) {
            Ok(fen) => service::handle_create_session(Some(fen)),
            Err(e) => invalid_utf8_json(&e),
        }
    };
    to_cstring_raw(json)
}

/// Destroys a session handle.
#[no_mangle]
pub extern "C" fn studio_ffi_destroy_session(session_id: u64) -> *mut c_char {
    to_cstring_raw(service::handle_destroy_session(session_id))
}

/// Returns current authoritative `BoardSnapshotDto` JSON.
#[no_mangle]
pub extern "C" fn studio_ffi_snapshot(session_id: u64) -> *mut c_char {
    to_cstring_raw(service::handle_snapshot(session_id))
}

/// Returns current `Vec<LegalMoveDto>` JSON.
#[no_mangle]
pub extern "C" fn studio_ffi_legal_moves(session_id: u64) -> *mut c_char {
    to_cstring_raw(service::handle_legal_moves(session_id))
}

/// Applies a `MoveIntentDto` JSON payload to `session_id`.
#[no_mangle]
pub extern "C" fn studio_ffi_apply_move(
    session_id: u64,
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => service::handle_apply_move(session_id, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Undoes one ply on `session_id` guarded by `expected_epoch`.
#[no_mangle]
pub extern "C" fn studio_ffi_undo(session_id: u64, expected_epoch: u64) -> *mut c_char {
    to_cstring_raw(service::handle_undo(session_id, expected_epoch))
}

/// Redoes one ply along `child_index` on `session_id` guarded by `expected_epoch`.
#[no_mangle]
pub extern "C" fn studio_ffi_redo(
    session_id: u64,
    expected_epoch: u64,
    child_index: usize,
) -> *mut c_char {
    to_cstring_raw(service::handle_redo(
        session_id,
        expected_epoch,
        child_index,
    ))
}

/// Jumps directly to `node_id` on `session_id` guarded by `expected_epoch`.
#[no_mangle]
pub extern "C" fn studio_ffi_jump_to_node(
    session_id: u64,
    expected_epoch: u64,
    node_id: usize,
) -> *mut c_char {
    to_cstring_raw(service::handle_jump_to_node(
        session_id,
        expected_epoch,
        node_id,
    ))
}

/// Runs isolated read-only preview moves from `session_id`.
#[no_mangle]
pub extern "C" fn studio_ffi_preview_from_session(
    session_id: u64,
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => service::handle_preview_from_session(session_id, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Runs isolated read-only preview moves from a FEN payload.
#[no_mangle]
pub extern "C" fn studio_ffi_preview_from_fen(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => service::handle_preview_from_fen(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Parses a PGN UTF-8 buffer into a new session.
#[no_mangle]
pub extern "C" fn studio_ffi_parse_pgn(pgn_ptr: *const u8, pgn_len: usize) -> *mut c_char {
    let json = match read_utf8_slice(pgn_ptr, pgn_len) {
        Ok(pgn) => service::handle_parse_pgn(pgn),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Spawns and initializes a native Stockfish engine process cleanly via C-ABI.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_engine_connect(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_native_engine_connect(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Probes cross-platform Stockfish paths and returns structured diagnostics via C-ABI.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_engine_discover(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_native_engine_discover(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Submits an epoch-tagged search request to a native Stockfish process.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `SearchRequest` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_engine_search(
    engine_id: u64,
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_native_engine_search(engine_id, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Cancels any active native engine search whose epoch != `current_epoch`.
#[no_mangle]
pub extern "C" fn studio_ffi_engine_cancel_epoch(
    engine_id: u64,
    current_epoch: u64,
) -> *mut c_char {
    to_cstring_raw(engine_service::handle_native_engine_cancel_epoch(
        engine_id,
        current_epoch,
    ))
}

/// Polls status and drains newly arrived White-relative evaluations from a native engine.
#[no_mangle]
pub extern "C" fn studio_ffi_engine_poll(engine_id: u64) -> *mut c_char {
    to_cstring_raw(engine_service::handle_native_engine_poll(engine_id))
}

/// Gracefully shuts down and frees a native engine handle.
#[no_mangle]
pub extern "C" fn studio_ffi_engine_destroy(engine_id: u64) -> *mut c_char {
    to_cstring_raw(engine_service::handle_native_engine_destroy(engine_id))
}

/// Computes an ephemeral null-move FEN (`Option<String>`) in Rust for threat detection.
///
/// # Safety
/// If `fen_len > 0`, `fen_ptr` must point to readable UTF-8 bytes.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_null_move_fen(
    fen_ptr: *const u8,
    fen_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(fen_ptr, fen_len) {
        Ok(fen) => engine_service::handle_null_move_fen(fen),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Validates a candidate Position Editor FEN via `chess_core` returning `BoardSnapshotDto` or FIDE error.
///
/// # Safety
/// If `fen_len > 0`, `fen_ptr` must point to readable UTF-8 bytes.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_validate_position(
    fen_ptr: *const u8,
    fen_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(fen_ptr, fen_len) {
        Ok(fen) => engine_service::handle_validate_position_fen(fen),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Computes structural & tactical Position X-Ray analytics via `analysis_core`.
///
/// # Safety
/// If `fen_len > 0`, `fen_ptr` must point to readable UTF-8 bytes.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_analyze_position(
    fen_ptr: *const u8,
    fen_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(fen_ptr, fen_len) {
        Ok(fen) => engine_service::handle_analyze_position(fen),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Computes grounded offline/engine coaching explanations via `analysis_core::OfflineGroundedCoach`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes (`ExplainPositionRequestDto`).
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_explain_position(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_explain_position(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Evaluates a candidate move ephemerally via `analysis_core::diagnose_candidate_move`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes (`DiagnoseCandidateMoveRequestDto`).
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_diagnose_candidate_move(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_diagnose_candidate_move(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Builds a sanitized grounded LLM coach prompt payload from `analysis_core`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes (`BuildLlmPromptRequestDto`).
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_build_llm_coach_prompt(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_build_llm_coach_prompt(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Evaluates the 4-step Think-Like-a-GM workflow (`Scan -> Candidates -> Opponent Resources -> Blunder Check`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes (`GmWorkflowInput`).
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_evaluate_gm_workflow(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_evaluate_gm_workflow(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Filters genuine UCI Multi-PV evaluation lines by Playing Mode opponent style via `chess_core`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes (`SelectStyleMoveRequestDto`).
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_select_style_move(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_select_style_move(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Selects a deterministic, FIDE-legal built-in computer sparring move (explicitly tagged non-Stockfish).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes (`BuiltinSparringRequest`).
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_select_sparring_move(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_select_sparring_move(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Formats canonical FIDE SAN and ranks legal candidate moves via `analysis_core::rank_candidate_moves`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes (`RankCandidateMovesRequestDto`).
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_rank_candidate_moves(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => engine_service::handle_rank_candidate_moves(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Returns the active variation tree snapshot for `session_id`.
#[no_mangle]
pub extern "C" fn studio_ffi_get_variation_tree(session_id: u64) -> *mut c_char {
    to_cstring_raw(service::handle_get_variation_tree(session_id))
}

/// Promotes `node_id` to mainline branch of its parent in the variation tree.
#[no_mangle]
pub extern "C" fn studio_ffi_promote_variation(
    session_id: u64,
    expected_epoch: u64,
    node_id: usize,
) -> *mut c_char {
    to_cstring_raw(service::handle_promote_variation(
        session_id,
        expected_epoch,
        node_id,
    ))
}

/// Deletes the variation subtree rooted at `node_id`.
#[no_mangle]
pub extern "C" fn studio_ffi_delete_variation(
    session_id: u64,
    expected_epoch: u64,
    node_id: usize,
) -> *mut c_char {
    to_cstring_raw(service::handle_delete_variation(
        session_id,
        expected_epoch,
        node_id,
    ))
}

/// Sets or clears (`null` JSON) the comment on variation node `node_id`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes (`Option<String>`).
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_set_node_comment(
    session_id: u64,
    expected_epoch: u64,
    node_id: usize,
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => {
            service::handle_set_node_comment(session_id, expected_epoch, node_id, payload)
        }
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Replaces Numeric Annotation Glyphs (`Vec<u8>`) on variation node `node_id`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 JSON bytes (`Vec<u8>`).
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_set_node_nags(
    session_id: u64,
    expected_epoch: u64,
    node_id: usize,
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => service::handle_set_node_nags(session_id, expected_epoch, node_id, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Validates and returns the compiled built-in curriculum bundle.
#[no_mangle]
pub extern "C" fn studio_ffi_list_builtin_curriculum() -> *mut c_char {
    to_cstring_raw(curriculum_service::handle_list_builtin_curriculum())
}

/// Validates and compiles a single JSON curriculum module payload via `study_core`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 curriculum JSON bytes.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_compile_curriculum_module(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_compile_curriculum_module(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Starts a stateful interactive curriculum exercise session.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `StartExerciseRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_start_exercise(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_start_exercise(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Evaluates one candidate learner move against an active curriculum exercise session.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `SubmitExerciseMoveRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_submit_exercise_move(
    exercise_id: u64,
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_submit_exercise_move(exercise_id, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Reveals the next progressive hint tier on an active curriculum exercise session.
#[no_mangle]
pub extern "C" fn studio_ffi_request_exercise_hint(
    exercise_id: u64,
    max_limit: i32,
) -> *mut c_char {
    to_cstring_raw(curriculum_service::handle_request_exercise_hint(
        exercise_id,
        max_limit,
    ))
}

/// Destroys a stateful interactive curriculum exercise session handle.
#[no_mangle]
pub extern "C" fn studio_ffi_destroy_exercise(exercise_id: u64) -> *mut c_char {
    to_cstring_raw(curriculum_service::handle_destroy_exercise(exercise_id))
}

/// Evaluates a module mastery checkpoint from attempt summaries.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `EvaluateCheckpointRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_evaluate_checkpoint(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_evaluate_checkpoint(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Returns the Subphase 4.3 Study Atlas (Concept DAG + Notation + Encyclopedia).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `Vec<String>` JSON bytes.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_get_study_atlas(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_get_study_atlas(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Evaluates Post-Game Review, move classifications (`ENGINE_INTEGRATION.md` §6),
/// accuracy%, critical moments, and Mistake DNA via `study_core::review`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `PostGameReviewRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_evaluate_post_game_review(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_evaluate_post_game_review(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Returns built-in Visualization, Coordinate, Knight-Tour & Blindfold Labs bundle.
#[no_mangle]
pub extern "C" fn studio_ffi_get_visualization_labs() -> *mut c_char {
    to_cstring_raw(curriculum_service::handle_get_visualization_labs())
}

/// Validates a submitted Knight jump step against `chess_core::knight_attacks` and blocked squares.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `CheckKnightHopRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_check_knight_hop(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_check_knight_hop(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Grades a blindfold memory reconstruction submission against canonical `target_fen`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `GradeMemoryRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_grade_memory_reconstruction(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_grade_memory_reconstruction(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Returns built-in curated Opening Repertoires compiled via `chess_core::parse_pgn`.
#[no_mangle]
pub extern "C" fn studio_ffi_list_builtin_repertoires() -> *mut c_char {
    to_cstring_raw(curriculum_service::handle_list_builtin_repertoires())
}

/// Builds a multi-branch Opening Repertoire with Zobrist transpositions from PGN.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `BuildRepertoireRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_build_repertoire_from_pgn(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_build_repertoire_from_pgn(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Adds a legal move node to an Opening Repertoire and recomputes transpositions.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `AddRepertoireMoveRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_add_repertoire_move(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_add_repertoire_move(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Evaluates a learner drill move in an Opening Repertoire with auto-reply & deviation detection.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `EvaluateRepertoireDrillRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_evaluate_repertoire_drill(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_evaluate_repertoire_drill(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Filters and returns curated Master Games compiled via `chess_core::parse_pgn`.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `ListMasterGamesRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_list_master_games(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_list_master_games(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Inspects an endgame position offline for FIDE termination proof and 7-man Syzygy eligibility.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `InspectTablebaseRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_inspect_tablebase_position(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_inspect_tablebase_position(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Parses and FIDE-validates an authentic online Syzygy Tablebase JSON response.
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `ParseTablebaseResponseRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_parse_tablebase_response(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_parse_tablebase_response(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Analyzes multi-game opponent PGN input into an opening preparation dossier (`Subphase 9.3`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `AnalyzeOpponentPgnRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_analyze_opponent_pgn(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_analyze_opponent_pgn(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Verifies multi-branch deep calculation lines via `chess_core` (`Subphase 9.3`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `VerifyDeepCalculationRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_verify_deep_calculation(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_verify_deep_calculation(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Validates a Personal Study Notebook entry against `chess_core` FEN/PGN rules (`Subphase 9.3`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `ValidateStudyNoteRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_validate_study_note(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_validate_study_note(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Returns the deterministic multi-game sample PGN bundle for Opponent Prep Studio (`Subphase 9.3`).
#[no_mangle]
pub extern "C" fn studio_ffi_sample_opponent_prep_pgn() -> *mut c_char {
    to_cstring_raw(curriculum_service::handle_sample_opponent_prep_pgn())
}

/// Schedules an FSRS spaced-repetition card review (`Subphase 10.1`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `ScheduleFsrsReviewRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_schedule_fsrs_review(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_schedule_fsrs_review(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Aggregates study telemetry events into a Mistake DNA profile (`Subphase 10.1`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `AnalyzeMistakeDnaRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_analyze_mistake_dna(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_analyze_mistake_dna(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Ranks adaptive FSRS review cards with Mistake DNA prioritization (`Subphase 10.1`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `RankAdaptiveQueueRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_rank_adaptive_queue(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_rank_adaptive_queue(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Validates and exports a checksum-authenticated backup/sync bundle (`Subphase 11.1`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `ExportSyncBundleRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_export_sync_bundle(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_export_sync_bundle(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Verifies integrity checksum and merges an incoming sync bundle (`Subphase 11.1`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `VerifyMergeSyncBundleRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_verify_and_merge_sync_bundle(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_verify_and_merge_sync_bundle(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Compiles any PGN into a deterministic per-ply `VideoRenderPlanDto` (`Subphase 8.1.1`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `VideoRenderRequest` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_build_video_render_plan(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_build_video_render_plan(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Returns the 6-tier Mastery Certification progress overview & exam specifications (`Subphase 15.1.1`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `CertificationOverviewRequestDto` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_get_certification_overview(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_get_certification_overview(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Grades a tier mastery exam and issues a signed vector SVG certificate when passed (`Subphase 15.1.1`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `CertificationExamRequest` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_evaluate_certification_exam(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_evaluate_certification_exam(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

/// Returns the difficulty-ordered Timed Tactical puzzle ladder (`Subphase 15.1.2`).
#[no_mangle]
pub extern "C" fn studio_ffi_get_timed_tactical_ladder() -> *mut c_char {
    to_cstring_raw(curriculum_service::handle_get_timed_tactical_ladder())
}

/// Evaluates a Puzzle Rush / Survival run into FSRS cards & Mistake DNA telemetry (`Subphase 15.1.2`).
///
/// # Safety
/// If `payload_len > 0`, `payload_ptr` must point to readable UTF-8 `TimedTacticalRunRequest` JSON.
#[no_mangle]
pub unsafe extern "C" fn studio_ffi_complete_timed_tactical_run(
    payload_ptr: *const u8,
    payload_len: usize,
) -> *mut c_char {
    let json = match read_utf8_slice(payload_ptr, payload_len) {
        Ok(payload) => curriculum_service::handle_complete_timed_tactical_run(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    to_cstring_raw(json)
}

// ============================================================================
// WebAssembly Linear-Memory Exports (used by Flutter Web via WebAssembly API)
// ============================================================================

fn alloc_wasm_result(json: String) -> u32 {
    let bytes = json.into_bytes();
    let len = bytes.len();
    let mut boxed = bytes.into_boxed_slice();
    let ptr = boxed.as_mut_ptr();
    core::mem::forget(boxed);
    LAST_WASM_LEN.store(len as u32, Ordering::SeqCst);
    ptr as usize as u32
}

/// Allocates `len` bytes in linear memory for JS -> WASM string writes.
#[no_mangle]
pub extern "C" fn studio_wasm_alloc(len: u32) -> u32 {
    let mut buf = vec![0u8; len as usize].into_boxed_slice();
    let ptr = buf.as_mut_ptr();
    core::mem::forget(buf);
    ptr as usize as u32
}

/// Frees `len` bytes previously allocated via `studio_wasm_alloc` or returned by `studio_wasm_*`.
#[no_mangle]
pub extern "C" fn studio_wasm_dealloc(ptr: u32, len: u32) {
    if ptr == 0 || len == 0 {
        return;
    }
    // SAFETY: `(ptr, len)` was allocated via `into_boxed_slice` of exact byte length `len`.
    unsafe {
        let slice_ptr = core::ptr::slice_from_raw_parts_mut(ptr as usize as *mut u8, len as usize);
        drop(Box::from_raw(slice_ptr));
    }
}

/// Returns byte length of the JSON buffer returned by the most recent `studio_wasm_*` call.
#[no_mangle]
pub extern "C" fn studio_wasm_last_len() -> u32 {
    LAST_WASM_LEN.load(Ordering::SeqCst)
}

/// WASM entrypoint: creates a session (returns linear-memory pointer; read `studio_wasm_last_len()`).
#[no_mangle]
pub extern "C" fn studio_wasm_create_session(fen_ptr: u32, fen_len: u32) -> u32 {
    let json = if fen_ptr == 0 || fen_len == 0 {
        service::handle_create_session(None)
    } else {
        match read_utf8_slice(fen_ptr as usize as *const u8, fen_len as usize) {
            Ok(fen) => service::handle_create_session(Some(fen)),
            Err(e) => invalid_utf8_json(&e),
        }
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: destroys a session (pass `session_id` as `f64` or two `u32` halves for JS compatibility).
#[no_mangle]
pub extern "C" fn studio_wasm_destroy_session(sid_lo: u32, sid_hi: u32) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    alloc_wasm_result(service::handle_destroy_session(sid))
}

/// WASM entrypoint: snapshots a session.
#[no_mangle]
pub extern "C" fn studio_wasm_snapshot(sid_lo: u32, sid_hi: u32) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    alloc_wasm_result(service::handle_snapshot(sid))
}

/// WASM entrypoint: fetches legal moves for a session.
#[no_mangle]
pub extern "C" fn studio_wasm_legal_moves(sid_lo: u32, sid_hi: u32) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    alloc_wasm_result(service::handle_legal_moves(sid))
}

/// WASM entrypoint: applies a move intent JSON payload.
#[no_mangle]
pub extern "C" fn studio_wasm_apply_move(
    sid_lo: u32,
    sid_hi: u32,
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => service::handle_apply_move(sid, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: undoes one ply.
#[no_mangle]
pub extern "C" fn studio_wasm_undo(sid_lo: u32, sid_hi: u32, ep_lo: u32, ep_hi: u32) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    let ep = (u64::from(ep_hi) << 32) | u64::from(ep_lo);
    alloc_wasm_result(service::handle_undo(sid, ep))
}

/// WASM entrypoint: redoes one ply.
#[no_mangle]
pub extern "C" fn studio_wasm_redo(
    sid_lo: u32,
    sid_hi: u32,
    ep_lo: u32,
    ep_hi: u32,
    child_index: u32,
) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    let ep = (u64::from(ep_hi) << 32) | u64::from(ep_lo);
    alloc_wasm_result(service::handle_redo(sid, ep, child_index as usize))
}

/// WASM entrypoint: jumps to node.
#[no_mangle]
pub extern "C" fn studio_wasm_jump_to_node(
    sid_lo: u32,
    sid_hi: u32,
    ep_lo: u32,
    ep_hi: u32,
    node_id: u32,
) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    let ep = (u64::from(ep_hi) << 32) | u64::from(ep_lo);
    alloc_wasm_result(service::handle_jump_to_node(sid, ep, node_id as usize))
}

/// WASM entrypoint: isolated preview from session.
#[no_mangle]
pub extern "C" fn studio_wasm_preview_from_session(
    sid_lo: u32,
    sid_hi: u32,
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => service::handle_preview_from_session(sid, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: isolated preview from FEN.
#[no_mangle]
pub extern "C" fn studio_wasm_preview_from_fen(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => service::handle_preview_from_fen(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: parses PGN into a new session.
#[no_mangle]
pub extern "C" fn studio_wasm_parse_pgn(pgn_ptr: u32, pgn_len: u32) -> u32 {
    let json = match read_utf8_slice(pgn_ptr as usize as *const u8, pgn_len as usize) {
        Ok(pgn) => service::handle_parse_pgn(pgn),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: creates a `UciStateMachine` for WebWorker coordination.
#[no_mangle]
pub extern "C" fn studio_wasm_uci_create(payload_ptr: u32, payload_len: u32, now_ms: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => engine_service::handle_uci_machine_create(payload, u64::from(now_ms)),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: feeds an incoming UCI line from WebWorker into `UciStateMachine`.
#[no_mangle]
pub extern "C" fn studio_wasm_uci_on_line(
    mid_lo: u32,
    mid_hi: u32,
    line_ptr: u32,
    line_len: u32,
    now_ms: u32,
) -> u32 {
    let mid = (u64::from(mid_hi) << 32) | u64::from(mid_lo);
    let json = match read_utf8_slice(line_ptr as usize as *const u8, line_len as usize) {
        Ok(line) => engine_service::handle_uci_machine_on_line(mid, line, u64::from(now_ms)),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: queues or dispatches an epoch-tagged search on `UciStateMachine`.
#[no_mangle]
pub extern "C" fn studio_wasm_uci_request_search(
    mid_lo: u32,
    mid_hi: u32,
    req_ptr: u32,
    req_len: u32,
    now_ms: u32,
) -> u32 {
    let mid = (u64::from(mid_hi) << 32) | u64::from(mid_lo);
    let json = match read_utf8_slice(req_ptr as usize as *const u8, req_len as usize) {
        Ok(req) => engine_service::handle_uci_machine_request_search(mid, req, u64::from(now_ms)),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: cancels stale searches for epochs != `current_epoch`.
#[no_mangle]
pub extern "C" fn studio_wasm_uci_cancel_epoch(
    mid_lo: u32,
    mid_hi: u32,
    ep_lo: u32,
    ep_hi: u32,
    now_ms: u32,
) -> u32 {
    let mid = (u64::from(mid_hi) << 32) | u64::from(mid_lo);
    let ep = (u64::from(ep_hi) << 32) | u64::from(ep_lo);
    alloc_wasm_result(engine_service::handle_uci_machine_cancel_epoch(
        mid,
        ep,
        u64::from(now_ms),
    ))
}

/// WASM entrypoint: checks handshake and 500ms stop watchdog timers.
#[no_mangle]
pub extern "C" fn studio_wasm_uci_check_watchdog(mid_lo: u32, mid_hi: u32, now_ms: u32) -> u32 {
    let mid = (u64::from(mid_hi) << 32) | u64::from(mid_lo);
    alloc_wasm_result(engine_service::handle_uci_machine_check_watchdog(
        mid,
        u64::from(now_ms),
    ))
}

/// WASM entrypoint: destroys a `UciStateMachine` handle.
#[no_mangle]
pub extern "C" fn studio_wasm_uci_destroy(mid_lo: u32, mid_hi: u32) -> u32 {
    let mid = (u64::from(mid_hi) << 32) | u64::from(mid_lo);
    alloc_wasm_result(engine_service::handle_uci_machine_destroy(mid))
}

/// WASM entrypoint: computes ephemeral null-move FEN (`Option<String>`).
#[no_mangle]
pub extern "C" fn studio_wasm_null_move_fen(fen_ptr: u32, fen_len: u32) -> u32 {
    let json = match read_utf8_slice(fen_ptr as usize as *const u8, fen_len as usize) {
        Ok(fen) => engine_service::handle_null_move_fen(fen),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: validates candidate Position Editor FEN via `chess_core`.
#[no_mangle]
pub extern "C" fn studio_wasm_validate_position(fen_ptr: u32, fen_len: u32) -> u32 {
    let json = match read_utf8_slice(fen_ptr as usize as *const u8, fen_len as usize) {
        Ok(fen) => engine_service::handle_validate_position_fen(fen),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: computes `analysis_core::PositionXRayReport` JSON.
#[no_mangle]
pub extern "C" fn studio_wasm_analyze_position(fen_ptr: u32, fen_len: u32) -> u32 {
    let json = match read_utf8_slice(fen_ptr as usize as *const u8, fen_len as usize) {
        Ok(fen) => engine_service::handle_analyze_position(fen),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: computes grounded `CoachExplanationResponse` JSON.
#[no_mangle]
pub extern "C" fn studio_wasm_explain_position(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => engine_service::handle_explain_position(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: computes `CandidateMoveDiagnosis` JSON via `analysis_core`.
#[no_mangle]
pub extern "C" fn studio_wasm_diagnose_candidate_move(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => engine_service::handle_diagnose_candidate_move(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: builds sanitized `GroundedLlmPromptPayload` JSON for optional external LLM adapters.
#[no_mangle]
pub extern "C" fn studio_wasm_build_llm_coach_prompt(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => engine_service::handle_build_llm_coach_prompt(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: evaluates the 4-step Think-Like-a-GM workflow via `analysis_core`.
#[no_mangle]
pub extern "C" fn studio_wasm_evaluate_gm_workflow(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => engine_service::handle_evaluate_gm_workflow(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: filters genuine UCI Multi-PV evaluation lines by Playing Mode style.
#[no_mangle]
pub extern "C" fn studio_wasm_select_style_move(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => engine_service::handle_select_style_move(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: selects a deterministic FIDE-legal built-in offline sparring move.
#[no_mangle]
pub extern "C" fn studio_wasm_select_sparring_move(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => engine_service::handle_select_sparring_move(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: returns serialized `SessionTreeSnapshotDto`.
#[no_mangle]
pub extern "C" fn studio_wasm_get_variation_tree(sid_lo: u32, sid_hi: u32) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    alloc_wasm_result(service::handle_get_variation_tree(sid))
}

/// WASM entrypoint: promotes `node_id` to mainline branch of its parent.
#[no_mangle]
pub extern "C" fn studio_wasm_promote_variation(
    sid_lo: u32,
    sid_hi: u32,
    ep_lo: u32,
    ep_hi: u32,
    node_id: u32,
) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    let ep = (u64::from(ep_hi) << 32) | u64::from(ep_lo);
    alloc_wasm_result(service::handle_promote_variation(sid, ep, node_id as usize))
}

/// WASM entrypoint: deletes variation branch rooted at `node_id`.
#[no_mangle]
pub extern "C" fn studio_wasm_delete_variation(
    sid_lo: u32,
    sid_hi: u32,
    ep_lo: u32,
    ep_hi: u32,
    node_id: u32,
) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    let ep = (u64::from(ep_hi) << 32) | u64::from(ep_lo);
    alloc_wasm_result(service::handle_delete_variation(sid, ep, node_id as usize))
}

/// WASM entrypoint: sets or clears `Option<String>` JSON comment on `node_id`.
#[no_mangle]
pub extern "C" fn studio_wasm_set_node_comment(
    sid_lo: u32,
    sid_hi: u32,
    ep_lo: u32,
    ep_hi: u32,
    node_id: u32,
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    let ep = (u64::from(ep_hi) << 32) | u64::from(ep_lo);
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => service::handle_set_node_comment(sid, ep, node_id as usize, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: replaces Numeric Annotation Glyphs (`Vec<u8>` JSON) on `node_id`.
#[no_mangle]
pub extern "C" fn studio_wasm_set_node_nags(
    sid_lo: u32,
    sid_hi: u32,
    ep_lo: u32,
    ep_hi: u32,
    node_id: u32,
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let sid = (u64::from(sid_hi) << 32) | u64::from(sid_lo);
    let ep = (u64::from(ep_hi) << 32) | u64::from(ep_lo);
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => service::handle_set_node_nags(sid, ep, node_id as usize, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: returns compiled built-in curriculum modules.
#[no_mangle]
pub extern "C" fn studio_wasm_list_builtin_curriculum() -> u32 {
    alloc_wasm_result(curriculum_service::handle_list_builtin_curriculum())
}

/// WASM entrypoint: validates and compiles a single JSON curriculum module.
#[no_mangle]
pub extern "C" fn studio_wasm_compile_curriculum_module(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_compile_curriculum_module(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: starts an interactive curriculum exercise session.
#[no_mangle]
pub extern "C" fn studio_wasm_start_exercise(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_start_exercise(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: submits a candidate learner move to an active exercise session.
#[no_mangle]
pub extern "C" fn studio_wasm_submit_exercise_move(
    ex_lo: u32,
    ex_hi: u32,
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let ex_id = (u64::from(ex_hi) << 32) | u64::from(ex_lo);
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_submit_exercise_move(ex_id, payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: requests the next progressive hint on an active exercise.
#[no_mangle]
pub extern "C" fn studio_wasm_request_exercise_hint(ex_lo: u32, ex_hi: u32, max_limit: i32) -> u32 {
    let ex_id = (u64::from(ex_hi) << 32) | u64::from(ex_lo);
    alloc_wasm_result(curriculum_service::handle_request_exercise_hint(
        ex_id, max_limit,
    ))
}

/// WASM entrypoint: destroys an active exercise session handle.
#[no_mangle]
pub extern "C" fn studio_wasm_destroy_exercise(ex_lo: u32, ex_hi: u32) -> u32 {
    let ex_id = (u64::from(ex_hi) << 32) | u64::from(ex_lo);
    alloc_wasm_result(curriculum_service::handle_destroy_exercise(ex_id))
}

/// WASM entrypoint: evaluates a module mastery checkpoint.
#[no_mangle]
pub extern "C" fn studio_wasm_evaluate_checkpoint(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_evaluate_checkpoint(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: returns the compiled Study Atlas (Concept DAG + Notation + Encyclopedia).
#[no_mangle]
pub extern "C" fn studio_wasm_get_study_atlas(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_get_study_atlas(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: evaluates Post-Game Review, move classifications, accuracy%, and Mistake DNA.
#[no_mangle]
pub extern "C" fn studio_wasm_evaluate_post_game_review(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_evaluate_post_game_review(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: returns built-in Visualization, Coordinate, Knight-Tour & Blindfold Labs bundle.
#[no_mangle]
pub extern "C" fn studio_wasm_get_visualization_labs() -> u32 {
    alloc_wasm_result(curriculum_service::handle_get_visualization_labs())
}

/// WASM entrypoint: validates a Knight jump step against `chess_core::knight_attacks` and obstacles.
#[no_mangle]
pub extern "C" fn studio_wasm_check_knight_hop(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_check_knight_hop(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: grades a blindfold memory reconstruction submission against `target_fen`.
#[no_mangle]
pub extern "C" fn studio_wasm_grade_memory_reconstruction(
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_grade_memory_reconstruction(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: returns built-in curated Opening Repertoires.
#[no_mangle]
pub extern "C" fn studio_wasm_list_builtin_repertoires() -> u32 {
    alloc_wasm_result(curriculum_service::handle_list_builtin_repertoires())
}

/// WASM entrypoint: builds a multi-branch Opening Repertoire with Zobrist transpositions from PGN.
#[no_mangle]
pub extern "C" fn studio_wasm_build_repertoire_from_pgn(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_build_repertoire_from_pgn(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: adds a legal move node to an Opening Repertoire.
#[no_mangle]
pub extern "C" fn studio_wasm_add_repertoire_move(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_add_repertoire_move(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: evaluates a learner drill move in an Opening Repertoire.
#[no_mangle]
pub extern "C" fn studio_wasm_evaluate_repertoire_drill(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_evaluate_repertoire_drill(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: returns curated Master Games filtered by optional query/theme.
#[no_mangle]
pub extern "C" fn studio_wasm_list_master_games(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_list_master_games(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: inspects endgame position for FIDE termination proof and Syzygy eligibility.
#[no_mangle]
pub extern "C" fn studio_wasm_inspect_tablebase_position(
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_inspect_tablebase_position(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: validates and parses an authentic Syzygy Tablebase JSON response.
#[no_mangle]
pub extern "C" fn studio_wasm_parse_tablebase_response(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_parse_tablebase_response(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: analyzes multi-game opponent PGN input into an opening preparation dossier.
#[no_mangle]
pub extern "C" fn studio_wasm_analyze_opponent_pgn(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_analyze_opponent_pgn(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: verifies multi-branch deep calculation lines via `chess_core`.
#[no_mangle]
pub extern "C" fn studio_wasm_verify_deep_calculation(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_verify_deep_calculation(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: validates a Personal Study Notebook entry via `chess_core`.
#[no_mangle]
pub extern "C" fn studio_wasm_validate_study_note(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_validate_study_note(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: returns the deterministic sample multi-game opponent PGN bundle.
#[no_mangle]
pub extern "C" fn studio_wasm_sample_opponent_prep_pgn() -> u32 {
    alloc_wasm_result(curriculum_service::handle_sample_opponent_prep_pgn())
}

/// WASM entrypoint: schedules one FSRS spaced-repetition card review.
#[no_mangle]
pub extern "C" fn studio_wasm_schedule_fsrs_review(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_schedule_fsrs_review(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: aggregates study telemetry events into a Mistake DNA profile.
#[no_mangle]
pub extern "C" fn studio_wasm_analyze_mistake_dna(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_analyze_mistake_dna(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: ranks adaptive FSRS review cards with Mistake DNA prioritization.
#[no_mangle]
pub extern "C" fn studio_wasm_rank_adaptive_queue(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_rank_adaptive_queue(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: validates and exports a checksum-authenticated backup/sync bundle.
#[no_mangle]
pub extern "C" fn studio_wasm_export_sync_bundle(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_export_sync_bundle(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: verifies integrity checksum and merges an incoming sync bundle.
#[no_mangle]
pub extern "C" fn studio_wasm_verify_and_merge_sync_bundle(
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_verify_and_merge_sync_bundle(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: compiles a PGN into a deterministic per-ply `VideoRenderPlanDto`.
#[no_mangle]
pub extern "C" fn studio_wasm_build_video_render_plan(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_build_video_render_plan(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: formats canonical FIDE SAN and ranks legal candidate moves via `analysis_core`.
#[no_mangle]
pub extern "C" fn studio_wasm_rank_candidate_moves(payload_ptr: u32, payload_len: u32) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => engine_service::handle_rank_candidate_moves(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: returns the 6-tier Mastery Certification overview & exam items (`Subphase 15.1.1`).
#[no_mangle]
pub extern "C" fn studio_wasm_get_certification_overview(
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_get_certification_overview(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: grades a Mastery Certification exam and issues a signed SVG certificate if passed (`Subphase 15.1.1`).
#[no_mangle]
pub extern "C" fn studio_wasm_evaluate_certification_exam(
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_evaluate_certification_exam(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

/// WASM entrypoint: returns the difficulty-ordered Timed Tactical puzzle ladder (`Subphase 15.1.2`).
#[no_mangle]
pub extern "C" fn studio_wasm_get_timed_tactical_ladder() -> u32 {
    alloc_wasm_result(curriculum_service::handle_get_timed_tactical_ladder())
}

/// WASM entrypoint: ingests a Puzzle Rush / Survival run into FSRS & Mistake DNA (`Subphase 15.1.2`).
#[no_mangle]
pub extern "C" fn studio_wasm_complete_timed_tactical_run(
    payload_ptr: u32,
    payload_len: u32,
) -> u32 {
    let json = match read_utf8_slice(payload_ptr as usize as *const u8, payload_len as usize) {
        Ok(payload) => curriculum_service::handle_complete_timed_tactical_run(payload),
        Err(e) => invalid_utf8_json(&e),
    };
    alloc_wasm_result(json)
}

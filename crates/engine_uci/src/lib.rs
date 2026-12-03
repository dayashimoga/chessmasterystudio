//! Arm's-length UCI protocol state machine and epoch-guarded Stockfish adapter.
//!
//! Communicates with GPLv3 Stockfish strictly via external process / WASM Worker boundaries (`ADR-0002`).

#![forbid(unsafe_code)]

pub mod machine;
pub mod parser;
pub mod playing;
#[cfg(not(target_arch = "wasm32"))]
pub mod process;
pub mod types;

pub use machine::{MachineStep, UciStateMachine};
pub use parser::{
    format_go_command, normalize_raw_score, normalize_wdl, null_move_fen, parse_uci_line,
    parse_uci_move_token, sanitize_fen, uci_pv_to_san, ParsedInfoLine, RawUciScore, UciEvent,
};
pub use playing::{
    select_style_move_from_evaluation, OpponentDifficultyPreset, OpponentPlayingStyle,
    StyledEngineMove,
};
#[cfg(not(target_arch = "wasm32"))]
pub use process::{
    default_platform_search_dirs, diagnose_engine_discovery, discover_stockfish_binary,
    ensure_executable_permissions, has_execute_permission, is_subprocess_supported,
    platform_binary_names, sha256_bytes_hex, sha256_file_hex, validate_binary_path,
    verify_file_sha256, EngineDiscoveryReport, NativeUciEngine,
};
pub use types::{
    normalize_cp_for_white, normalize_mate_for_white, EngineError, EngineEvaluation, EngineOptions,
    EngineState, EngineStatusReport, NormalizedScore, PvLine, ScoreBound, SearchLimit,
    SearchRequest, WinDrawLoss, HANDSHAKE_TIMEOUT_MS, MAX_MULTIPV_LINES, MAX_PV_MOVES,
    MAX_UCI_LINE_BYTES, SEARCH_DEBOUNCE_MS, STOP_WATCHDOG_TIMEOUT_MS,
};

//! Integration tests for `engine_uci` protocol state machine, Multi-PV normalization,
//! epoch cancellation, watchdog timeouts, SAN conversion, and native stream/process safety.

use std::io::{BufReader, BufWriter, Read, Write};
use std::path::PathBuf;
use std::sync::mpsc;
use std::thread;
use std::time::Duration;

use engine_uci::{
    discover_stockfish_binary, null_move_fen, select_style_move_from_evaluation,
    validate_binary_path, EngineError, EngineEvaluation, EngineOptions, EngineState,
    NativeUciEngine, NormalizedScore, OpponentDifficultyPreset, OpponentPlayingStyle, PvLine,
    ScoreBound, SearchLimit, SearchRequest, UciStateMachine, WinDrawLoss, HANDSHAKE_TIMEOUT_MS,
    MAX_UCI_LINE_BYTES, STOP_WATCHDOG_TIMEOUT_MS,
};

struct ChannelReader {
    rx: mpsc::Receiver<Vec<u8>>,
    buf: Vec<u8>,
    pos: usize,
}

impl ChannelReader {
    fn new(rx: mpsc::Receiver<Vec<u8>>) -> Self {
        Self {
            rx,
            buf: Vec::new(),
            pos: 0,
        }
    }
}

impl Read for ChannelReader {
    fn read(&mut self, out: &mut [u8]) -> std::io::Result<usize> {
        if self.pos >= self.buf.len() {
            match self.rx.recv() {
                Ok(chunk) => {
                    self.buf = chunk;
                    self.pos = 0;
                }
                Err(_) => return Ok(0),
            }
        }
        let avail = &self.buf[self.pos..];
        let n = avail.len().min(out.len());
        out[..n].copy_from_slice(&avail[..n]);
        self.pos += n;
        Ok(n)
    }
}

struct ChannelWriter {
    tx: mpsc::Sender<String>,
    pending: Vec<u8>,
}

impl ChannelWriter {
    fn new(tx: mpsc::Sender<String>) -> Self {
        Self {
            tx,
            pending: Vec::new(),
        }
    }
}

impl Write for ChannelWriter {
    fn write(&mut self, data: &[u8]) -> std::io::Result<usize> {
        self.pending.extend_from_slice(data);
        while let Some(pos) = self.pending.iter().position(|b| *b == b'\n') {
            let line = String::from_utf8_lossy(&self.pending[..pos]).into_owned();
            self.pending.drain(..=pos);
            let _ = self.tx.send(line);
        }
        Ok(data.len())
    }

    fn flush(&mut self) -> std::io::Result<()> {
        Ok(())
    }
}

#[test]
fn uci_handshake_options_and_multipv_black_perspective_normalization() {
    let mut machine = UciStateMachine::new(EngineOptions {
        threads: 2,
        hash_mb: 64,
        multi_pv: 2,
        analyse_mode: true,
        show_wdl: true,
        ..EngineOptions::default()
    });

    let init = machine.begin_handshake(10, Some("mock-stockfish".to_owned()));
    assert_eq!(init.outgoing_commands, vec!["uci"]);
    assert!(matches!(machine.state(), EngineState::Initializing));

    let _ = machine.on_uci_line("id name Stockfish 17", 15);
    let _ = machine.on_uci_line("id author The Stockfish developers", 16);
    let _ = machine.on_uci_line("option name UCI_ShowWDL type check default false", 17);
    let uciok = match machine.on_uci_line("uciok", 20) {
        Ok(s) => s,
        Err(e) => panic!("uciok failed: {e}"),
    };
    assert!(uciok
        .outgoing_commands
        .contains(&"setoption name Threads value 2".to_owned()));
    assert!(uciok
        .outgoing_commands
        .contains(&"setoption name UCI_ShowWDL value true".to_owned()));
    assert_eq!(
        uciok.outgoing_commands.last().map(String::as_str),
        Some("isready")
    );

    let ready = match machine.on_uci_line("readyok", 25) {
        Ok(s) => s,
        Err(e) => panic!("readyok failed: {e}"),
    };
    assert!(ready.outgoing_commands.is_empty());
    assert!(matches!(machine.state(), EngineState::Ready));

    // Position with Black to move after 1. e4: raw Black +120 cp => White -120 cp!
    let start_after_e4 = "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1";
    let search_step = match machine.request_search(
        SearchRequest {
            session_id: 7,
            state_epoch: 1,
            fen: start_after_e4.to_owned(),
            multipv: 2,
            limit: SearchLimit::Depth(12),
            analyse_mode: true,
        },
        30,
    ) {
        Ok(s) => s,
        Err(e) => panic!("request_search failed: {e}"),
    };
    assert_eq!(
        search_step.outgoing_commands,
        vec![
            format!("position fen {start_after_e4}"),
            "go depth 12".to_owned()
        ]
    );

    // Emit MultiPV 1 & 2 with side-to-move WDL + TT-broken suffix tail test
    let line1 = "info depth 12 seldepth 16 multipv 1 score cp 45 upperbound wdl 400 500 100 nodes 12345 nps 500000 time 24 pv e7e5 g1f3 b8c6";
    let step1 = match machine.on_uci_line(line1, 50) {
        Ok(s) => s,
        Err(e) => panic!("line1 failed: {e}"),
    };
    let eval1 = match step1.evaluation {
        Some(ev) => ev,
        None => panic!("expected evaluation update for multipv 1"),
    };
    assert_eq!(eval1.session_id, 7);
    assert_eq!(eval1.state_epoch, 1);
    assert_eq!(eval1.depth, 12);
    assert_eq!(eval1.lines.len(), 1);
    assert_eq!(eval1.lines[0].score, NormalizedScore::Centipawns(-45));
    assert_eq!(eval1.lines[0].bound, ScoreBound::UpperBound);
    // Inverted WDL for White when Black to move: (loss=100, draw=500, win=400)
    assert_eq!(
        eval1.lines[0].wdl,
        Some(WinDrawLoss {
            win: 100,
            draw: 500,
            loss: 400
        })
    );
    assert_eq!(eval1.lines[0].san_moves, vec!["e5", "Nf3", "Nc6"]);

    let line2 =
        "info depth 12 seldepth 15 multipv 2 score mate -3 nodes 12500 time 25 pv c7c5 e1e1";
    let step2 = match machine.on_uci_line(line2, 55) {
        Ok(s) => s,
        Err(e) => panic!("line2 failed: {e}"),
    };
    let eval2 = match step2.evaluation {
        Some(ev) => ev,
        None => panic!("expected evaluation update for multipv 2"),
    };
    assert_eq!(eval2.lines.len(), 2);
    // Black reports mate -3 (White mates Black in 3): normalized for White is +3!
    assert_eq!(eval2.lines[1].score, NormalizedScore::MateIn(3));
    // First SAN move ("c5") converts cleanly; illegal second move ("e1e1") stops conversion cleanly without crashing.
    assert_eq!(eval2.lines[1].san_moves, vec!["c5"]);

    let done = match machine.on_uci_line("bestmove e7e5 ponder g1f3", 60) {
        Ok(s) => s,
        Err(e) => panic!("bestmove failed: {e}"),
    };
    let final_eval = match done.evaluation {
        Some(ev) => ev,
        None => panic!("expected complete eval"),
    };
    assert!(final_eval.is_complete);
    assert_eq!(final_eval.best_move_uci.as_deref(), Some("e7e5"));
    assert_eq!(final_eval.ponder_move_uci.as_deref(), Some("g1f3"));
    assert!(matches!(machine.state(), EngineState::Ready));
}

#[test]
fn non_overlapping_go_cancels_active_search_and_discards_stale_lines() {
    let mut machine = UciStateMachine::new(EngineOptions::default());
    let _ = machine.begin_handshake(0, None);
    let _ = machine.on_uci_line("uciok", 5);
    let _ = machine.on_uci_line("readyok", 10);

    let start_fen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
    let first = match machine.request_search(
        SearchRequest {
            session_id: 1,
            state_epoch: 10,
            fen: start_fen.to_owned(),
            multipv: 1,
            limit: SearchLimit::Infinite,
            analyse_mode: true,
        },
        20,
    ) {
        Ok(s) => s,
        Err(e) => panic!("first search failed: {e}"),
    };
    assert_eq!(
        first.outgoing_commands.last().map(String::as_str),
        Some("go infinite")
    );

    // User advances epoch twice rapidly -> only latest queued request survives!
    let e4_fen = "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1";
    let interrupt1 = match machine.request_search(
        SearchRequest {
            session_id: 1,
            state_epoch: 11,
            fen: e4_fen.to_owned(),
            multipv: 1,
            limit: SearchLimit::Depth(14),
            analyse_mode: true,
        },
        30,
    ) {
        Ok(s) => s,
        Err(e) => panic!("interrupt1 failed: {e}"),
    };
    assert_eq!(interrupt1.outgoing_commands, vec!["stop"]);
    assert!(matches!(
        machine.state(),
        EngineState::Stopping {
            cancelling_search_id: 1
        }
    ));

    let e5_fen = "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2";
    let interrupt2 = match machine.request_search(
        SearchRequest {
            session_id: 1,
            state_epoch: 12,
            fen: e5_fen.to_owned(),
            multipv: 1,
            limit: SearchLimit::Depth(16),
            analyse_mode: true,
        },
        40,
    ) {
        Ok(s) => s,
        Err(e) => panic!("interrupt2 failed: {e}"),
    };
    // Never sends overlapping `stop`/`go` while Stopping!
    assert!(interrupt2.outgoing_commands.is_empty());

    // Late info & bestmove from search #1 MUST be discarded strictly!
    let stale_info = match machine.on_uci_line("info depth 15 score cp 99 pv d2d4", 45) {
        Ok(s) => s,
        Err(e) => panic!("stale info failed: {e}"),
    };
    assert!(stale_info.evaluation.is_none());

    let drained = match machine.on_uci_line("bestmove d2d4", 50) {
        Ok(s) => s,
        Err(e) => panic!("drain bestmove failed: {e}"),
    };
    assert!(drained.evaluation.is_none());
    // Immediately dispatches ONLY the latest queued epoch 12 search!
    assert_eq!(
        drained.outgoing_commands,
        vec![format!("position fen {e5_fen}"), "go depth 16".to_owned()]
    );
    assert_eq!(
        machine.state(),
        &EngineState::Searching {
            search_id: 2,
            state_epoch: 12
        }
    );

    // Explicit epoch cancellation (e.g. undo) triggers stop cleanly.
    let cancel = machine.cancel_stale_epoch(13, 60);
    assert_eq!(cancel.outgoing_commands, vec!["stop"]);
    assert!(matches!(
        machine.state(),
        EngineState::Stopping {
            cancelling_search_id: 2
        }
    ));
}

#[test]
fn watchdog_and_input_safety_bounds_enforce_limits() {
    let mut machine = UciStateMachine::new(EngineOptions::default());
    let _ = machine.begin_handshake(100, None);
    assert!(machine.check_watchdog(100 + HANDSHAKE_TIMEOUT_MS).is_ok());
    let err = machine.check_watchdog(100 + HANDSHAKE_TIMEOUT_MS + 1);
    assert!(matches!(err, Err(EngineError::HandshakeTimeout(_))));
    assert!(matches!(machine.state(), EngineState::Failed(_)));

    // Stop watchdog (500ms)
    let mut m2 = UciStateMachine::new(EngineOptions::default());
    let _ = m2.begin_handshake(0, None);
    let _ = m2.on_uci_line("uciok", 5);
    let _ = m2.on_uci_line("readyok", 10);
    let _ = m2.request_search(
        SearchRequest {
            session_id: 1,
            state_epoch: 0,
            fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1".to_owned(),
            multipv: 1,
            limit: SearchLimit::Infinite,
            analyse_mode: true,
        },
        20,
    );
    let _ = m2.cancel_stale_epoch(1, 30);
    assert!(m2.check_watchdog(30 + STOP_WATCHDOG_TIMEOUT_MS).is_ok());
    let stop_err = m2.check_watchdog(30 + STOP_WATCHDOG_TIMEOUT_MS + 1);
    assert!(matches!(stop_err, Err(EngineError::WatchdogTimeout(_))));

    // Forged/illegal FEN rejected before emitting UCI position command
    let mut m3 = UciStateMachine::new(EngineOptions::default());
    let _ = m3.begin_handshake(0, None);
    let _ = m3.on_uci_line("uciok", 1);
    let _ = m3.on_uci_line("readyok", 2);
    let bad_fen = m3.request_search(
        SearchRequest {
            session_id: 1,
            state_epoch: 0,
            fen: "invalid fen\nquit".to_owned(),
            multipv: 1,
            limit: SearchLimit::Depth(5),
            analyse_mode: true,
        },
        5,
    );
    assert!(matches!(bad_fen, Err(EngineError::InvalidPositionFen(_))));

    // Oversized UCI line cap enforced cleanly
    let huge = format!("info string {}", "x".repeat(MAX_UCI_LINE_BYTES));
    assert!(matches!(
        m3.on_uci_line(&huge, 6),
        Err(EngineError::MalformedUciOutput(_))
    ));

    // Non-ASCII 4/5-byte PV tokens must never panic on UTF-8 char boundaries
    let _ = m3.on_uci_line("uciok", 7);
    let _ = m3.on_uci_line("readyok", 8);
    let _ = m3.request_search(
        SearchRequest {
            session_id: 2,
            state_epoch: 0,
            fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1".to_owned(),
            multipv: 1,
            limit: SearchLimit::Depth(4),
            analyse_mode: true,
        },
        9,
    );
    let non_ascii = match m3.on_uci_line("info depth 4 score cp 10 pv aéb e2aéb", 10) {
        Ok(s) => s,
        Err(e) => panic!("non-ASCII PV caused error: {e}"),
    };
    let eval_non_ascii = match non_ascii.evaluation {
        Some(ev) => ev,
        None => panic!("expected evaluation on valid info with bad pv"),
    };
    assert!(eval_non_ascii.lines[0].san_moves.is_empty());
}

#[test]
fn null_move_fen_toggles_turn_clears_ep_and_skips_when_in_check() {
    let ep_fen = "rnbqkbnr/ppp2ppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3";
    let nulled = match null_move_fen(ep_fen) {
        Ok(Some(f)) => f,
        other => panic!("expected Some(null_fen), got {other:?}"),
    };
    assert_eq!(
        nulled,
        "rnbqkbnr/ppp2ppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR b KQkq - 1 3"
    );

    // Side currently in check cannot legally generate a null-move FEN
    let in_check_fen = "4k3/8/8/8/8/8/4R3/4K3 b - - 0 1";
    assert_eq!(null_move_fen(in_check_fen), Ok(None));
}

#[test]
fn native_engine_handles_missing_binary_cleanly_without_panicking() {
    let missing = PathBuf::from("nonexistent_stockfish_binary_987654.exe");
    let res = NativeUciEngine::spawn(&missing, EngineOptions::default());
    assert!(matches!(res, Err(EngineError::BinaryNotFound(_))));

    let empty = PathBuf::new();
    let empty_res = validate_binary_path(&empty);
    assert!(matches!(empty_res, Err(EngineError::InvalidBinaryPath(_))));

    let discovered = discover_stockfish_binary(&[missing]);
    if std::env::var_os("STOCKFISH_PATH").is_none() {
        // When no binary is bundled on dev host, discovery gracefully yields None or PATH match.
        let _ = discovered;
    }
}

#[test]
fn native_engine_stream_loop_executes_full_handshake_search_and_shutdown() {
    let (to_engine_tx, to_engine_rx) = mpsc::channel::<String>();
    let (from_engine_tx, from_engine_rx) = mpsc::channel::<Vec<u8>>();

    let engine_thread = thread::spawn(move || {
        while let Ok(cmd) = to_engine_rx.recv() {
            match cmd.as_str() {
                "uci" => {
                    let _ = from_engine_tx.send(b"id name TestStockfish\nuciok\n".to_vec());
                }
                "isready" => {
                    let _ = from_engine_tx.send(b"readyok\n".to_vec());
                }
                "go depth 6" => {
                    let _ = from_engine_tx.send(
                        b"info depth 6 multipv 1 score cp 28 nodes 512 nps 12000 time 12 pv e2e4\nbestmove e2e4\n".to_vec(),
                    );
                }
                "quit" => break,
                _ => {}
            }
        }
    });

    let mut engine = match NativeUciEngine::from_streams(
        Box::new(BufReader::new(ChannelReader::new(from_engine_rx))),
        Box::new(BufWriter::new(ChannelWriter::new(to_engine_tx))),
        "channel-loopback".to_owned(),
        EngineOptions::default(),
        None,
    ) {
        Ok(e) => e,
        Err(e) => panic!("from_streams failed: {e}"),
    };

    let status = match engine.wait_until_ready(Duration::from_secs(2)) {
        Ok(s) => s,
        Err(e) => panic!("wait_until_ready failed: {e}"),
    };
    assert_eq!(status.engine_name.as_deref(), Some("TestStockfish"));

    if let Err(e) = engine.request_search(SearchRequest {
        session_id: 9,
        state_epoch: 0,
        fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1".to_owned(),
        multipv: 1,
        limit: SearchLimit::Depth(6),
        analyse_mode: true,
    }) {
        panic!("request_search failed: {e}");
    }

    let mut collected = Vec::new();
    for _ in 0..40 {
        if let Ok(mut batch) = engine.drain_evaluations() {
            collected.append(&mut batch);
        }
        if collected.iter().any(|ev| ev.is_complete) {
            break;
        }
        thread::sleep(Duration::from_millis(15));
    }

    assert!(collected
        .iter()
        .any(|ev| ev.is_complete && ev.best_move_uci.as_deref() == Some("e2e4")));
    engine.shutdown();
    let _ = engine_thread.join();
}

#[test]
fn difficulty_presets_configure_uci_options_and_style_selects_among_genuine_multipv_lines() {
    let beginner_opts = OpponentDifficultyPreset::Beginner.uci_options(3);
    assert!(beginner_opts.limit_strength);
    assert_eq!(beginner_opts.skill_level, Some(2));
    assert!(!beginner_opts.analyse_mode);

    let mut m = UciStateMachine::new(OpponentDifficultyPreset::Master.uci_options(1));
    let _ = m.begin_handshake(0, None);
    let step = match m.on_uci_line("uciok", 5) {
        Ok(s) => s,
        Err(e) => panic!("uciok failed: {e}"),
    };
    assert!(step
        .outgoing_commands
        .contains(&"setoption name UCI_LimitStrength value true".to_owned()));
    assert!(step
        .outgoing_commands
        .contains(&"setoption name UCI_Elo value 2350".to_owned()));

    // Style selection on genuine MultiPV candidate lines:
    // White can play quiet Bd3 (+40 cp) or checking Bb5+ (+30 cp). Aggressive picks Bb5+; Solid picks Bd3!
    let fen = "r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3";
    let eval = EngineEvaluation {
        session_id: 1,
        state_epoch: 1,
        search_id: 1,
        depth: 10,
        seldepth: 12,
        nodes: 45_000,
        nps: 900_000,
        time_ms: 50,
        lines: vec![
            PvLine {
                multipv: 1,
                score: NormalizedScore::Centipawns(40),
                bound: ScoreBound::Exact,
                wdl: None,
                uci_moves: vec!["f1c4".to_owned()],
                san_moves: vec!["Bc4".to_owned()],
            },
            PvLine {
                multipv: 2,
                score: NormalizedScore::Centipawns(30),
                bound: ScoreBound::Exact,
                wdl: None,
                uci_moves: vec!["f1b5".to_owned()],
                san_moves: vec!["Bb5".to_owned()],
            },
            PvLine {
                multipv: 3,
                score: NormalizedScore::Centipawns(-120),
                bound: ScoreBound::Exact,
                wdl: None,
                uci_moves: vec!["d2d4".to_owned()],
                san_moves: vec!["d4".to_owned()],
            },
        ],
        best_move_uci: Some("f1c4".to_owned()),
        ponder_move_uci: None,
        is_complete: true,
    };

    let balanced =
        match select_style_move_from_evaluation(fen, &eval, OpponentPlayingStyle::Balanced) {
            Ok(Some(m)) => m,
            other => panic!("unexpected balanced result: {other:?}"),
        };
    assert_eq!(balanced.uci, "f1c4");

    // Note: evaluate captures/checks — let's also test capture+check vs quiet line within 35 cp!
    let tactical_fen = "4k3/4p3/8/3p4/4Q3/8/8/4K3 w - - 0 1";
    let tactical_eval = EngineEvaluation {
        session_id: 1,
        state_epoch: 1,
        search_id: 2,
        depth: 12,
        seldepth: 14,
        nodes: 60_000,
        nps: 1_000_000,
        time_ms: 60,
        lines: vec![
            PvLine {
                multipv: 1,
                score: NormalizedScore::Centipawns(110),
                bound: ScoreBound::Exact,
                wdl: None,
                uci_moves: vec!["e4e2".to_owned()],
                san_moves: vec!["Qe2".to_owned()],
            },
            PvLine {
                multipv: 2,
                score: NormalizedScore::Centipawns(95),
                bound: ScoreBound::Exact,
                wdl: None,
                uci_moves: vec!["e4e7".to_owned()],
                san_moves: vec!["Qxe7+".to_owned()],
            },
        ],
        best_move_uci: Some("e4e2".to_owned()),
        ponder_move_uci: None,
        is_complete: true,
    };

    let aggr = match select_style_move_from_evaluation(
        tactical_fen,
        &tactical_eval,
        OpponentPlayingStyle::Aggressive,
    ) {
        Ok(Some(m)) => m,
        other => panic!("unexpected aggressive pick: {other:?}"),
    };
    assert_eq!(aggr.uci, "e4e7");
    assert_eq!(aggr.selected_multipv, 2);

    let solid = match select_style_move_from_evaluation(
        tactical_fen,
        &tactical_eval,
        OpponentPlayingStyle::Solid,
    ) {
        Ok(Some(m)) => m,
        other => panic!("unexpected solid pick: {other:?}"),
    };
    assert_eq!(solid.uci, "e4e2");
}

#[test]
fn adversarial_uci_lines_and_invalid_binary_paths_fail_safely() {
    use engine_uci::validate_binary_path;
    use std::path::Path;

    assert!(matches!(
        validate_binary_path(Path::new("")),
        Err(EngineError::InvalidBinaryPath(_))
    ));
    assert!(matches!(
        validate_binary_path(Path::new("nonexistent_stockfish_binary_12345.exe")),
        Err(EngineError::BinaryNotFound(_))
    ));
    assert!(matches!(
        validate_binary_path(Path::new(".")),
        Err(EngineError::InvalidBinaryPath(_))
    ));

    let mut m = UciStateMachine::new(EngineOptions::default());
    let _ = m.begin_handshake(0, None);
    let _ = m.on_uci_line("uciok", 1);
    let _ = m.on_uci_line("readyok", 2);

    // Carriage return / command injection in FEN must fail upfront before spawning/writing
    for injected_fen in [
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1\rquit",
        "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1\nsetoption name Hash value 999999",
        "8/8/8/8/8/8/8/8 w - - 0 1",
    ] {
        let res = m.request_search(
            SearchRequest {
                session_id: 1,
                state_epoch: 0,
                fen: injected_fen.to_owned(),
                multipv: 1,
                limit: SearchLimit::Depth(4),
                analyse_mode: true,
            },
            5,
        );
        assert!(res.is_err(), "expected error for injected FEN: {injected_fen}");
    }

    // Malformed/adversarial stdout lines never panic and huge lines stay bounded
    for junk in [
        "",
        "   ",
        "info string garbage \0 with null",
        "info depth 9999999999999999999 score cp -9999999999999 pv",
        "bestmove (none) ponder invalid",
        "readyok unexpected",
    ] {
        let _ = m.on_uci_line(junk, 10);
    }
    let giant = format!("info string {}", "A".repeat(70 * 1024));
    let _ = m.on_uci_line(&giant, 20);
    assert!(matches!(m.state(), EngineState::Ready));
}

#[test]
fn cross_platform_discovery_sha256_verification_and_permission_helpers_work() {
    use engine_uci::{
        diagnose_engine_discovery, ensure_executable_permissions, is_subprocess_supported,
        platform_binary_names, sha256_bytes_hex, sha256_file_hex, verify_file_sha256,
    };

    // Official NIST SHA-256 vector for "abc"
    assert_eq!(
        sha256_bytes_hex(b"abc"),
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    );

    let stamp = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_nanos())
        .unwrap_or(0);
    let temp_dir = std::env::temp_dir().join(format!("cms_engine_disc_{stamp}"));
    if let Err(e) = std::fs::create_dir_all(&temp_dir) {
        panic!("create temp engine dir failed: {e}");
    }

    let names = platform_binary_names();
    assert!(!names.is_empty());
    let candidate = temp_dir.join(names[0]);
    if let Err(e) = std::fs::write(&candidate, b"dummy-uci-binary-payload") {
        panic!("write dummy engine failed: {e}");
    }

    let digest = match sha256_file_hex(&candidate) {
        Ok(d) => d,
        Err(e) => panic!("compute file sha256 failed: {e}"),
    };
    assert!(verify_file_sha256(&candidate, &digest).is_ok());
    assert!(verify_file_sha256(&candidate, &"0".repeat(64)).is_err());

    let exec_ready = match ensure_executable_permissions(&candidate) {
        Ok(v) => v,
        Err(e) => panic!("ensure permissions failed: {e}"),
    };
    assert!(exec_ready);

    // Directory candidate must expand cleanly to platform_binary_names()
    let report = diagnose_engine_discovery(std::slice::from_ref(&temp_dir));
    assert_eq!(report.subprocess_supported, is_subprocess_supported());
    assert!(report.discovered_path.is_some());
    assert!(report.is_executable);
    assert_eq!(report.sha256_hex.as_deref(), Some(digest.as_str()));

    let _ = std::fs::remove_dir_all(&temp_dir);
}

#[test]
fn stockfish_19_lite_wasm_uci_lines_parse_cleanly_across_handshake_and_multipv() {
    let mut machine = UciStateMachine::new(EngineOptions {
        threads: 1,
        hash_mb: 16,
        multi_pv: 2,
        analyse_mode: true,
        show_wdl: true,
        limit_strength: false,
        uci_elo: None,
        skill_level: None,
    });
    let init = machine.begin_handshake(1, Some("stockfish-wasm-singlethread".to_owned()));
    assert_eq!(init.outgoing_commands, vec!["uci".to_owned()]);

    // Exact lines emitted by Stockfish 19 Lite WASM worker
    for line in [
        "Stockfish 19 Lite WASM by the Stockfish developers (see AUTHORS file)",
        "id name Stockfish 19 Lite WASM",
        "id author the Stockfish developers (see AUTHORS file)",
        "option name Threads type spin default 1 min 1 max 1",
        "option name Hash type spin default 16 min 1 max 33554432",
        "option name MultiPV type spin default 1 min 1 max 256",
        "option name UCI_ShowWDL type check default false",
    ] {
        let step = match machine.on_uci_line(line, 2) {
            Ok(s) => s,
            Err(e) => panic!("unexpected parse failure on '{line}': {e}"),
        };
        assert!(step.outgoing_commands.is_empty());
    }

    let uciok_step = match machine.on_uci_line("uciok", 3) {
        Ok(s) => s,
        Err(e) => panic!("uciok failed: {e}"),
    };
    assert!(uciok_step.outgoing_commands.contains(&"isready".to_owned()));

    let _ = machine.on_uci_line("No such option: UCI_AnalyseMode", 4);
    let _ = match machine.on_uci_line("readyok", 5) {
        Ok(s) => s,
        Err(e) => panic!("readyok failed: {e}"),
    };
    let st = machine.status_report();
    assert_eq!(st.state, EngineState::Ready);
    assert_eq!(st.engine_name.as_deref(), Some("Stockfish 19 Lite WASM"));
    assert!(st.supports_wdl);

    let _ = machine.request_search(
        SearchRequest {
            session_id: 1,
            state_epoch: 0,
            fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1".to_owned(),
            multipv: 2,
            limit: SearchLimit::Depth(6),
            analyse_mode: true,
        },
        6,
    );
    let _ = machine.on_uci_line(
        "info string Network replica 1: Local memory. Shared memory not supported by the OS.",
        7,
    );
    let _ = machine.on_uci_line(
        "info depth 6 seldepth 15 multipv 1 score cp 23 wdl 50 943 7 nodes 4236 nps 63223 hashfull 1 time 67 pv e2e4 e7e5",
        8,
    );
    let _ = machine.on_uci_line(
        "info depth 6 seldepth 13 multipv 2 score cp 20 wdl 40 950 10 nodes 4236 nps 63223 hashfull 1 time 67 pv d2d4 d7d5",
        9,
    );
    let best_step = match machine.on_uci_line("bestmove e2e4 ponder e7e5", 10) {
        Ok(s) => s,
        Err(e) => panic!("bestmove failed: {e}"),
    };
    let eval = match best_step.evaluation {
        Some(ev) => ev,
        None => panic!("expected evaluation on bestmove"),
    };
    assert_eq!(eval.depth, 6);
    assert_eq!(eval.best_move_uci.as_deref(), Some("e2e4"));
    assert_eq!(eval.lines.len(), 2);
    assert_eq!(
        eval.lines[0].san_moves,
        vec!["e4".to_owned(), "e5".to_owned()]
    );
}

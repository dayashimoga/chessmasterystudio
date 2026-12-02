//! Transport-agnostic, epoch-guarded UCI protocol state machine (`ENGINE_INTEGRATION.md` §3).

use std::collections::BTreeMap;

use crate::parser::{
    format_go_command, normalize_raw_score, normalize_wdl, parse_uci_line, sanitize_fen,
    uci_pv_to_san, ParsedInfoLine, UciEvent,
};
use crate::types::{
    EngineError, EngineEvaluation, EngineOptions, EngineState, EngineStatusReport, PvLine,
    ScoreBound, SearchRequest, HANDSHAKE_TIMEOUT_MS, MAX_MULTIPV_LINES, STOP_WATCHDOG_TIMEOUT_MS,
};

#[derive(Debug, Clone)]
struct ActiveSearchContext {
    search_id: u64,
    session_id: u64,
    state_epoch: u64,
    canonical_fen: String,
    white_to_move: bool,
    depth: u16,
    seldepth: u16,
    nodes: u64,
    nps: u64,
    time_ms: u64,
    lines_by_multipv: BTreeMap<u16, PvLine>,
}

/// Output produced by [`UciStateMachine`] transitions.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct MachineStep {
    /// Serialized UCI command lines to transmit to the engine process/worker.
    pub outgoing_commands: Vec<String>,
    /// Newly assembled or terminal evaluation snapshot (always White-relative).
    pub evaluation: Option<EngineEvaluation>,
}

/// Deterministic UCI state machine shared identically across desktop/mobile OS
/// child processes and Web WASM Worker transports.
#[derive(Debug, Clone)]
pub struct UciStateMachine {
    state: EngineState,
    options: EngineOptions,
    engine_name: Option<String>,
    engine_author: Option<String>,
    supports_wdl: bool,
    transport_label: Option<String>,
    state_entered_ms: u64,
    next_search_id: u64,
    active_search: Option<ActiveSearchContext>,
    pending_search: Option<(SearchRequest, String, bool)>,
    applied_multipv: Option<u16>,
    applied_analyse_mode: Option<bool>,
}

impl Default for UciStateMachine {
    fn default() -> Self {
        Self::new(EngineOptions::default())
    }
}

impl UciStateMachine {
    /// Creates a new disconnected state machine configured with `options`.
    pub fn new(options: EngineOptions) -> Self {
        Self {
            state: EngineState::Disconnected,
            options,
            engine_name: None,
            engine_author: None,
            supports_wdl: false,
            transport_label: None,
            state_entered_ms: 0,
            next_search_id: 1,
            active_search: None,
            pending_search: None,
            applied_multipv: None,
            applied_analyse_mode: None,
        }
    }

    /// Current protocol state.
    pub fn state(&self) -> &EngineState {
        &self.state
    }

    /// Current status metadata for UI / FFI inspection.
    pub fn status_report(&self) -> EngineStatusReport {
        EngineStatusReport {
            state: self.state.clone(),
            engine_name: self.engine_name.clone(),
            engine_author: self.engine_author.clone(),
            supports_wdl: self.supports_wdl,
            transport_label: self.transport_label.clone(),
        }
    }

    /// Begins the UCI handshake (`"uci"` -> await `"uciok"` -> setoptions -> `"isready"`).
    pub fn begin_handshake(&mut self, now_ms: u64, transport_label: Option<String>) -> MachineStep {
        self.state = EngineState::Initializing;
        self.state_entered_ms = now_ms;
        self.engine_name = None;
        self.engine_author = None;
        self.supports_wdl = false;
        self.transport_label = transport_label;
        self.active_search = None;
        self.pending_search = None;
        self.applied_multipv = None;
        self.applied_analyse_mode = None;
        MachineStep {
            outgoing_commands: vec!["uci".to_owned()],
            evaluation: None,
        }
    }

    /// Marks the engine as permanently failed/unavailable (`Engine Unavailable` in UI).
    pub fn mark_failed(&mut self, err: EngineError, now_ms: u64) {
        self.state = EngineState::Failed(err);
        self.state_entered_ms = now_ms;
        self.active_search = None;
        self.pending_search = None;
    }

    /// Resets back to `Disconnected` prior to reconnection.
    pub fn disconnect(&mut self, now_ms: u64) -> MachineStep {
        let was_active = matches!(
            self.state,
            EngineState::Initializing
                | EngineState::Ready
                | EngineState::Searching { .. }
                | EngineState::Stopping { .. }
        );
        self.state = EngineState::Disconnected;
        self.state_entered_ms = now_ms;
        self.active_search = None;
        self.pending_search = None;
        MachineStep {
            outgoing_commands: if was_active {
                vec!["quit".to_owned()]
            } else {
                Vec::new()
            },
            evaluation: None,
        }
    }

    /// Queues or launches a search request, strictly enforcing no overlapping `go`.
    pub fn request_search(
        &mut self,
        request: SearchRequest,
        now_ms: u64,
    ) -> Result<MachineStep, EngineError> {
        let (canonical_fen, white_to_move) = sanitize_fen(&request.fen)?;

        match &self.state {
            EngineState::Disconnected => {
                Err(EngineError::BrokenPipe("Engine is disconnected".to_owned()))
            }
            EngineState::Failed(err) => Err(err.clone()),
            EngineState::Initializing | EngineState::Stopping { .. } => {
                self.pending_search = Some((request, canonical_fen, white_to_move));
                Ok(MachineStep::default())
            }
            EngineState::Ready => {
                Ok(self.dispatch_search(request, canonical_fen, white_to_move, now_ms))
            }
            EngineState::Searching { search_id, .. } => {
                let cancelling_search_id = *search_id;
                self.active_search = None;
                self.pending_search = Some((request, canonical_fen, white_to_move));
                self.state = EngineState::Stopping {
                    cancelling_search_id,
                };
                self.state_entered_ms = now_ms;
                Ok(MachineStep {
                    outgoing_commands: vec!["stop".to_owned()],
                    evaluation: None,
                })
            }
        }
    }

    /// Invalidates any running or queued search whose epoch != `current_epoch`.
    pub fn cancel_stale_epoch(&mut self, current_epoch: u64, now_ms: u64) -> MachineStep {
        if let Some((pending, _, _)) = &self.pending_search {
            if pending.state_epoch != current_epoch {
                self.pending_search = None;
            }
        }

        if let EngineState::Searching {
            search_id,
            state_epoch,
        } = self.state
        {
            if state_epoch != current_epoch {
                self.active_search = None;
                self.state = EngineState::Stopping {
                    cancelling_search_id: search_id,
                };
                self.state_entered_ms = now_ms;
                return MachineStep {
                    outgoing_commands: vec!["stop".to_owned()],
                    evaluation: None,
                };
            }
        }

        MachineStep::default()
    }

    /// Advances protocol timers and detects hung handshake or `stop` watchdogs.
    pub fn check_watchdog(&mut self, now_ms: u64) -> Result<(), EngineError> {
        let elapsed = now_ms.saturating_sub(self.state_entered_ms);
        match self.state {
            EngineState::Initializing if elapsed > HANDSHAKE_TIMEOUT_MS => {
                let err = EngineError::HandshakeTimeout(format!(
                    "Engine handshake did not complete within {HANDSHAKE_TIMEOUT_MS}ms"
                ));
                self.mark_failed(err.clone(), now_ms);
                Err(err)
            }
            EngineState::Stopping {
                cancelling_search_id,
            } if elapsed > STOP_WATCHDOG_TIMEOUT_MS => {
                let err = EngineError::WatchdogTimeout(format!(
                    "Engine failed to emit bestmove within {STOP_WATCHDOG_TIMEOUT_MS}ms after stop (search {cancelling_search_id})"
                ));
                self.mark_failed(err.clone(), now_ms);
                Err(err)
            }
            _ => Ok(()),
        }
    }

    /// Processes a single incoming UCI line from child stdout or WebWorker.
    pub fn on_uci_line(&mut self, raw_line: &str, now_ms: u64) -> Result<MachineStep, EngineError> {
        let event = parse_uci_line(raw_line)?;
        match event {
            UciEvent::Ignored => Ok(MachineStep::default()),
            UciEvent::IdName(name) => {
                self.engine_name = Some(name);
                Ok(MachineStep::default())
            }
            UciEvent::IdAuthor(author) => {
                self.engine_author = Some(author);
                Ok(MachineStep::default())
            }
            UciEvent::OptionAdvertised { name } => {
                if name.eq_ignore_ascii_case("UCI_ShowWDL") {
                    self.supports_wdl = true;
                }
                Ok(MachineStep::default())
            }
            UciEvent::UciOk => Ok(self.handle_uciok()),
            UciEvent::ReadyOk => Ok(self.handle_readyok(now_ms)),
            UciEvent::Info(info) => Ok(self.handle_info(info)),
            UciEvent::BestMove { best_move, ponder } => {
                Ok(self.handle_bestmove(best_move, ponder, now_ms))
            }
        }
    }

    fn handle_uciok(&mut self) -> MachineStep {
        if !matches!(self.state, EngineState::Initializing) {
            return MachineStep::default();
        }
        let mut cmds = Vec::new();
        cmds.push(format!(
            "setoption name Threads value {}",
            self.options.threads.clamp(1, 4)
        ));
        cmds.push(format!(
            "setoption name Hash value {}",
            self.options.hash_mb.clamp(1, 1024)
        ));
        let multipv = self.options.multi_pv.clamp(1, MAX_MULTIPV_LINES);
        cmds.push(format!("setoption name MultiPV value {multipv}"));
        self.applied_multipv = Some(multipv);

        cmds.push(format!(
            "setoption name UCI_AnalyseMode value {}",
            self.options.analyse_mode
        ));
        self.applied_analyse_mode = Some(self.options.analyse_mode);

        if self.supports_wdl {
            cmds.push(format!(
                "setoption name UCI_ShowWDL value {}",
                self.options.show_wdl
            ));
        }
        if self.options.limit_strength {
            cmds.push("setoption name UCI_LimitStrength value true".to_owned());
            if let Some(elo) = self.options.uci_elo {
                cmds.push(format!("setoption name UCI_Elo value {elo}"));
            }
        }
        if let Some(skill) = self.options.skill_level {
            cmds.push(format!(
                "setoption name Skill Level value {}",
                skill.min(20)
            ));
        }
        cmds.push("isready".to_owned());
        MachineStep {
            outgoing_commands: cmds,
            evaluation: None,
        }
    }

    fn handle_readyok(&mut self, now_ms: u64) -> MachineStep {
        if !matches!(self.state, EngineState::Initializing) {
            return MachineStep::default();
        }
        self.state = EngineState::Ready;
        self.state_entered_ms = now_ms;
        if let Some((req, canonical_fen, white_to_move)) = self.pending_search.take() {
            return self.dispatch_search(req, canonical_fen, white_to_move, now_ms);
        }
        MachineStep::default()
    }

    fn dispatch_search(
        &mut self,
        req: SearchRequest,
        canonical_fen: String,
        white_to_move: bool,
        now_ms: u64,
    ) -> MachineStep {
        let search_id = self.next_search_id;
        self.next_search_id = self.next_search_id.saturating_add(1);

        let mut cmds = Vec::new();
        let target_multipv = req.multipv.clamp(1, MAX_MULTIPV_LINES);
        if self.applied_multipv != Some(target_multipv) {
            cmds.push(format!("setoption name MultiPV value {target_multipv}"));
            self.applied_multipv = Some(target_multipv);
        }
        if self.applied_analyse_mode != Some(req.analyse_mode) {
            cmds.push(format!(
                "setoption name UCI_AnalyseMode value {}",
                req.analyse_mode
            ));
            self.applied_analyse_mode = Some(req.analyse_mode);
        }
        cmds.push(format!("position fen {canonical_fen}"));
        cmds.push(format_go_command(&req.limit));

        self.active_search = Some(ActiveSearchContext {
            search_id,
            session_id: req.session_id,
            state_epoch: req.state_epoch,
            canonical_fen,
            white_to_move,
            depth: 0,
            seldepth: 0,
            nodes: 0,
            nps: 0,
            time_ms: 0,
            lines_by_multipv: BTreeMap::new(),
        });
        self.state = EngineState::Searching {
            search_id,
            state_epoch: req.state_epoch,
        };
        self.state_entered_ms = now_ms;

        MachineStep {
            outgoing_commands: cmds,
            evaluation: None,
        }
    }

    fn handle_info(&mut self, info: ParsedInfoLine) -> MachineStep {
        // Strictly ignore `info` unless currently `Searching` (discards `Stopping` late lines!).
        if !matches!(self.state, EngineState::Searching { .. }) {
            return MachineStep::default();
        }
        let Some(ctx) = self.active_search.as_mut() else {
            return MachineStep::default();
        };

        if let Some(d) = info.depth {
            ctx.depth = d;
        }
        if let Some(sd) = info.seldepth {
            ctx.seldepth = sd;
        }
        if let Some(nodes) = info.nodes {
            ctx.nodes = nodes;
        }
        if let Some(nps) = info.nps {
            ctx.nps = nps;
        }
        if let Some(time_ms) = info.time_ms {
            ctx.time_ms = time_ms;
        }

        let Some(raw_score) = info.score else {
            return MachineStep::default();
        };

        let multipv = info.multipv.unwrap_or(1).clamp(1, MAX_MULTIPV_LINES);
        let score = normalize_raw_score(raw_score, ctx.white_to_move);
        let wdl = normalize_wdl(info.wdl, ctx.white_to_move);
        let san_moves = uci_pv_to_san(&ctx.canonical_fen, &info.pv_uci);

        ctx.lines_by_multipv.insert(
            multipv,
            PvLine {
                multipv,
                score,
                bound: info.bound.unwrap_or(ScoreBound::Exact),
                wdl,
                uci_moves: info.pv_uci,
                san_moves,
            },
        );

        MachineStep {
            outgoing_commands: Vec::new(),
            evaluation: Some(EngineEvaluation {
                session_id: ctx.session_id,
                state_epoch: ctx.state_epoch,
                search_id: ctx.search_id,
                depth: ctx.depth,
                seldepth: ctx.seldepth,
                nodes: ctx.nodes,
                nps: ctx.nps,
                time_ms: ctx.time_ms,
                lines: ctx.lines_by_multipv.values().cloned().collect(),
                best_move_uci: None,
                ponder_move_uci: None,
                is_complete: false,
            }),
        }
    }

    fn handle_bestmove(
        &mut self,
        best_move: Option<String>,
        ponder: Option<String>,
        now_ms: u64,
    ) -> MachineStep {
        match self.state {
            EngineState::Stopping { .. } => {
                // Cancelled search drained cleanly; never emit stale result.
                self.active_search = None;
                self.state = EngineState::Ready;
                self.state_entered_ms = now_ms;
                if let Some((req, canonical_fen, white_to_move)) = self.pending_search.take() {
                    return self.dispatch_search(req, canonical_fen, white_to_move, now_ms);
                }
                MachineStep::default()
            }
            EngineState::Searching { .. } => {
                let eval = self.active_search.take().map(|ctx| EngineEvaluation {
                    session_id: ctx.session_id,
                    state_epoch: ctx.state_epoch,
                    search_id: ctx.search_id,
                    depth: ctx.depth,
                    seldepth: ctx.seldepth,
                    nodes: ctx.nodes,
                    nps: ctx.nps,
                    time_ms: ctx.time_ms,
                    lines: ctx.lines_by_multipv.values().cloned().collect(),
                    best_move_uci: best_move,
                    ponder_move_uci: ponder,
                    is_complete: true,
                });
                self.state = EngineState::Ready;
                self.state_entered_ms = now_ms;
                if let Some((req, canonical_fen, white_to_move)) = self.pending_search.take() {
                    let mut next_step =
                        self.dispatch_search(req, canonical_fen, white_to_move, now_ms);
                    next_step.evaluation = eval;
                    return next_step;
                }
                MachineStep {
                    outgoing_commands: Vec::new(),
                    evaluation: eval,
                }
            }
            _ => MachineStep::default(),
        }
    }
}

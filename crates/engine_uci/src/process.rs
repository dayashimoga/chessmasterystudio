//! OS subprocess UCI transport (`#[cfg(not(target_arch = "wasm32"))]`).
//!
//! Spawns Stockfish directly via `std::process::Command` without shell
//! wrappers (`SECURITY.md` §2) and enforces strict arm's-length GPLv3 process
//! isolation (`ADR-0002`).

use std::collections::VecDeque;
use std::io::{BufRead, BufReader, BufWriter, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::{Arc, Condvar, Mutex};
use std::thread::{self, JoinHandle};
use std::time::{Duration, Instant};

use crate::machine::{MachineStep, UciStateMachine};
use crate::types::{
    EngineError, EngineEvaluation, EngineOptions, EngineState, EngineStatusReport, SearchRequest,
    MAX_UCI_LINE_BYTES,
};

/// Validates a candidate Stockfish executable path before `Command::new`.
pub fn validate_binary_path(path: &Path) -> Result<PathBuf, EngineError> {
    if path.as_os_str().is_empty() {
        return Err(EngineError::InvalidBinaryPath(
            "Stockfish binary path is empty".to_owned(),
        ));
    }
    if !path.exists() {
        return Err(EngineError::BinaryNotFound(format!(
            "Stockfish executable not found at '{}'",
            path.display()
        )));
    }
    let meta = std::fs::metadata(path).map_err(|e| {
        EngineError::InvalidBinaryPath(format!(
            "Unable to inspect binary '{}': {e}",
            path.display()
        ))
    })?;
    if !meta.is_file() {
        return Err(EngineError::InvalidBinaryPath(format!(
            "Engine path '{}' is not a regular file",
            path.display()
        )));
    }
    std::fs::canonicalize(path).map_err(|e| {
        EngineError::InvalidBinaryPath(format!(
            "Failed to canonicalize binary '{}': {e}",
            path.display()
        ))
    })
}

/// Discovers an available Stockfish executable across explicit paths or `PATH`.
pub fn discover_stockfish_binary(explicit_candidates: &[PathBuf]) -> Option<PathBuf> {
    for candidate in explicit_candidates {
        if validate_binary_path(candidate).is_ok() {
            return Some(candidate.clone());
        }
    }

    if let Ok(env_path) = std::env::var("STOCKFISH_PATH") {
        let p = PathBuf::from(env_path);
        if validate_binary_path(&p).is_ok() {
            return Some(p);
        }
    }

    let names: &[&str] = if cfg!(windows) {
        &["stockfish.exe", "stockfish"]
    } else {
        &["stockfish"]
    };

    if let Some(path_var) = std::env::var_os("PATH") {
        for dir in std::env::split_paths(&path_var) {
            for name in names {
                let candidate = dir.join(name);
                if validate_binary_path(&candidate).is_ok() {
                    return Some(candidate);
                }
            }
        }
    }

    None
}

struct SharedEngineInner {
    machine: UciStateMachine,
    evaluations: VecDeque<EngineEvaluation>,
    closed: bool,
}

/// Thread-safe native UCI engine coordinator managing background stdout parsing,
/// stdin command writes, epoch cancellation, and graceful subprocess shutdown.
pub struct NativeUciEngine {
    shared: Arc<(Mutex<SharedEngineInner>, Condvar)>,
    writer: Arc<Mutex<Box<dyn Write + Send>>>,
    started_at: Instant,
    child: Mutex<Option<Child>>,
    reader_handle: Option<JoinHandle<()>>,
}

impl NativeUciEngine {
    /// Spawns a Stockfish child process cleanly (`ios` App Store targets return
    /// [`EngineError::UnsupportedPlatform`] per `ADR-0002` / `ENGINE_INTEGRATION.md`).
    pub fn spawn(binary_path: &Path, options: EngineOptions) -> Result<Self, EngineError> {
        if cfg!(target_os = "ios") {
            return Err(EngineError::UnsupportedPlatform(
                "Local subprocess spawning is unsupported on App Store iOS targets (ADR-0002)"
                    .to_owned(),
            ));
        }

        let canonical = validate_binary_path(binary_path)?;
        let mut child = Command::new(&canonical)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
            .map_err(|e| {
                EngineError::ProcessSpawnFailed(format!(
                    "Failed to launch Stockfish '{}': {e}",
                    canonical.display()
                ))
            })?;

        let stdin = child.stdin.take().ok_or_else(|| {
            EngineError::ProcessSpawnFailed("Child stdin pipe unavailable".to_owned())
        })?;
        let stdout = child.stdout.take().ok_or_else(|| {
            EngineError::ProcessSpawnFailed("Child stdout pipe unavailable".to_owned())
        })?;

        Self::from_streams(
            Box::new(BufReader::new(stdout)),
            Box::new(BufWriter::new(stdin)),
            canonical.display().to_string(),
            options,
            Some(child),
        )
    }

    /// Discovers a local Stockfish binary from `candidates`, `STOCKFISH_PATH`, or `PATH`,
    /// returning [`EngineError::BinaryNotFound`] cleanly when offline/unconfigured.
    pub fn spawn_discovered(
        candidates: &[PathBuf],
        options: EngineOptions,
    ) -> Result<Self, EngineError> {
        let Some(found) = discover_stockfish_binary(candidates) else {
            return Err(EngineError::BinaryNotFound(
                "Stockfish executable not configured or absent from PATH".to_owned(),
            ));
        };
        Self::spawn(&found, options)
    }

    /// Connects [`UciStateMachine`] over arbitrary read/write streams (used by
    /// both `Child` pipes and deterministic subprocess integration tests).
    pub fn from_streams(
        reader: Box<dyn BufRead + Send>,
        writer: Box<dyn Write + Send>,
        transport_label: String,
        options: EngineOptions,
        child: Option<Child>,
    ) -> Result<Self, EngineError> {
        let started_at = Instant::now();
        let mut machine = UciStateMachine::new(options);
        let init_step = machine.begin_handshake(0, Some(transport_label));

        let shared = Arc::new((
            Mutex::new(SharedEngineInner {
                machine,
                evaluations: VecDeque::new(),
                closed: false,
            }),
            Condvar::new(),
        ));
        let writer_arc = Arc::new(Mutex::new(writer));

        write_commands(&writer_arc, &init_step.outgoing_commands)?;

        let reader_shared = Arc::clone(&shared);
        let reader_writer = Arc::clone(&writer_arc);
        let reader_started = started_at;

        let handle = thread::spawn(move || {
            run_reader_loop(reader, reader_shared, reader_writer, reader_started);
        });

        Ok(Self {
            shared,
            writer: writer_arc,
            started_at,
            child: Mutex::new(child),
            reader_handle: Some(handle),
        })
    }

    fn elapsed_ms(&self) -> u64 {
        self.started_at.elapsed().as_millis() as u64
    }

    /// Blocks up to `timeout` until UCI handshake reaches [`EngineState::Ready`]
    /// or [`EngineState::Failed`].
    pub fn wait_until_ready(&self, timeout: Duration) -> Result<EngineStatusReport, EngineError> {
        let deadline = Instant::now() + timeout;
        let (lock, cvar) = &*self.shared;
        let mut guard = lock
            .lock()
            .map_err(|_| EngineError::BrokenPipe("Engine state mutex poisoned".to_owned()))?;

        loop {
            match guard.machine.state() {
                EngineState::Ready | EngineState::Searching { .. } => {
                    return Ok(guard.machine.status_report());
                }
                EngineState::Failed(err) => return Err(err.clone()),
                EngineState::Disconnected => {
                    return Err(EngineError::BrokenPipe(
                        "Engine disconnected during handshake".to_owned(),
                    ));
                }
                _ => {}
            }

            let now_ms = self.elapsed_ms();
            guard.machine.check_watchdog(now_ms)?;

            let remaining = deadline.saturating_duration_since(Instant::now());
            if remaining.is_zero() {
                let err = EngineError::HandshakeTimeout(
                    "Timed out waiting for engine readyok".to_owned(),
                );
                guard.machine.mark_failed(err.clone(), now_ms);
                return Err(err);
            }
            let wait_slice = remaining.min(Duration::from_millis(25));
            let (next_guard, _) = cvar
                .wait_timeout(guard, wait_slice)
                .map_err(|_| EngineError::BrokenPipe("Engine wait lock poisoned".to_owned()))?;
            guard = next_guard;
        }
    }

    /// Submits a search request bound to `(session_id, state_epoch)`.
    pub fn request_search(&self, request: SearchRequest) -> Result<(), EngineError> {
        let now_ms = self.elapsed_ms();
        let step = {
            let (lock, cvar) = &*self.shared;
            let mut guard = lock
                .lock()
                .map_err(|_| EngineError::BrokenPipe("Engine state mutex poisoned".to_owned()))?;
            let step = guard.machine.request_search(request, now_ms)?;
            cvar.notify_all();
            step
        };
        write_commands(&self.writer, &step.outgoing_commands)
    }

    /// Cancels any active or queued search not matching `current_epoch`.
    pub fn cancel_stale_epoch(&self, current_epoch: u64) -> Result<(), EngineError> {
        let now_ms = self.elapsed_ms();
        let step = {
            let (lock, cvar) = &*self.shared;
            let mut guard = lock
                .lock()
                .map_err(|_| EngineError::BrokenPipe("Engine state mutex poisoned".to_owned()))?;
            let step = guard.machine.cancel_stale_epoch(current_epoch, now_ms);
            cvar.notify_all();
            step
        };
        write_commands(&self.writer, &step.outgoing_commands)
    }

    /// Checks protocol timers (handshake and 500ms stop watchdog).
    pub fn check_watchdog(&self) -> Result<(), EngineError> {
        let now_ms = self.elapsed_ms();
        let (lock, cvar) = &*self.shared;
        let mut guard = lock
            .lock()
            .map_err(|_| EngineError::BrokenPipe("Engine state mutex poisoned".to_owned()))?;
        let res = guard.machine.check_watchdog(now_ms);
        cvar.notify_all();
        res
    }

    /// Drains any newly available White-relative evaluation snapshots cleanly.
    pub fn drain_evaluations(&self) -> Result<Vec<EngineEvaluation>, EngineError> {
        let (lock, _) = &*self.shared;
        let mut guard = lock
            .lock()
            .map_err(|_| EngineError::BrokenPipe("Engine state mutex poisoned".to_owned()))?;
        Ok(guard.evaluations.drain(..).collect())
    }

    /// Returns the latest status report.
    pub fn status(&self) -> Result<EngineStatusReport, EngineError> {
        let (lock, _) = &*self.shared;
        let guard = lock
            .lock()
            .map_err(|_| EngineError::BrokenPipe("Engine state mutex poisoned".to_owned()))?;
        Ok(guard.machine.status_report())
    }

    /// Gracefully sends `quit` and shuts down child process resources.
    pub fn shutdown(&mut self) {
        let step = if let Ok(mut guard) = self.shared.0.lock() {
            guard.closed = true;
            let step = guard.machine.disconnect(self.elapsed_ms());
            self.shared.1.notify_all();
            step
        } else {
            MachineStep::default()
        };

        let _ = write_commands(&self.writer, &step.outgoing_commands);

        if let Ok(mut child_guard) = self.child.lock() {
            if let Some(mut child) = child_guard.take() {
                let _ = child.kill();
                let _ = child.wait();
            }
        }
        if let Some(handle) = self.reader_handle.take() {
            let _ = handle.join();
        }
    }
}

impl Drop for NativeUciEngine {
    fn drop(&mut self) {
        self.shutdown();
    }
}

fn write_commands(
    writer: &Arc<Mutex<Box<dyn Write + Send>>>,
    commands: &[String],
) -> Result<(), EngineError> {
    if commands.is_empty() {
        return Ok(());
    }
    let mut guard = writer
        .lock()
        .map_err(|_| EngineError::BrokenPipe("Engine writer lock poisoned".to_owned()))?;
    for cmd in commands {
        writeln!(guard, "{cmd}")
            .map_err(|e| EngineError::BrokenPipe(format!("Failed to write UCI command: {e}")))?;
    }
    guard
        .flush()
        .map_err(|e| EngineError::BrokenPipe(format!("Failed to flush UCI stdin: {e}")))?;
    Ok(())
}

fn run_reader_loop(
    mut reader: Box<dyn BufRead + Send>,
    shared: Arc<(Mutex<SharedEngineInner>, Condvar)>,
    writer: Arc<Mutex<Box<dyn Write + Send>>>,
    started_at: Instant,
) {
    let mut buf = Vec::new();
    loop {
        buf.clear();
        match read_bounded_line(&mut *reader, &mut buf, MAX_UCI_LINE_BYTES + 2) {
            Ok(0) => {
                let now_ms = started_at.elapsed().as_millis() as u64;
                if let Ok(mut guard) = shared.0.lock() {
                    if !guard.closed && !matches!(guard.machine.state(), EngineState::Disconnected)
                    {
                        guard.machine.mark_failed(
                            EngineError::BrokenPipe("Engine closed stdout unexpectedly".to_owned()),
                            now_ms,
                        );
                    }
                    shared.1.notify_all();
                }
                break;
            }
            Ok(n) if n > MAX_UCI_LINE_BYTES => {
                let now_ms = started_at.elapsed().as_millis() as u64;
                if let Ok(mut guard) = shared.0.lock() {
                    guard.machine.mark_failed(
                        EngineError::MalformedUciOutput(format!(
                            "Engine emitted line exceeding {} byte cap",
                            MAX_UCI_LINE_BYTES
                        )),
                        now_ms,
                    );
                    shared.1.notify_all();
                }
                break;
            }
            Ok(_) => {
                let line = String::from_utf8_lossy(&buf).into_owned();
                let now_ms = started_at.elapsed().as_millis() as u64;
                let outgoing = {
                    let Ok(mut guard) = shared.0.lock() else {
                        break;
                    };
                    if guard.closed {
                        break;
                    }
                    match guard.machine.on_uci_line(&line, now_ms) {
                        Ok(step) => {
                            if let Some(eval) = step.evaluation {
                                guard.evaluations.push_back(eval);
                            }
                            shared.1.notify_all();
                            step.outgoing_commands
                        }
                        Err(err) => {
                            guard.machine.mark_failed(err, now_ms);
                            shared.1.notify_all();
                            break;
                        }
                    }
                };
                if !outgoing.is_empty() && write_commands(&writer, &outgoing).is_err() {
                    let now_ms = started_at.elapsed().as_millis() as u64;
                    if let Ok(mut guard) = shared.0.lock() {
                        if !guard.closed {
                            guard.machine.mark_failed(
                                EngineError::BrokenPipe("Failed to reply to engine".to_owned()),
                                now_ms,
                            );
                        }
                        shared.1.notify_all();
                    }
                    break;
                }
            }
            Err(e) => {
                let now_ms = started_at.elapsed().as_millis() as u64;
                if let Ok(mut guard) = shared.0.lock() {
                    if !guard.closed {
                        guard.machine.mark_failed(
                            EngineError::BrokenPipe(format!("Engine read error: {e}")),
                            now_ms,
                        );
                    }
                    shared.1.notify_all();
                }
                break;
            }
        }
    }
}

fn read_bounded_line(
    reader: &mut dyn BufRead,
    out: &mut Vec<u8>,
    max_bytes: usize,
) -> std::io::Result<usize> {
    let mut total = 0usize;
    loop {
        let available = reader.fill_buf()?;
        if available.is_empty() {
            return Ok(total);
        }
        let newline_pos = available.iter().position(|b| *b == b'\n');
        let take = match newline_pos {
            Some(idx) => idx + 1,
            None => available.len(),
        };
        let remaining_cap = max_bytes.saturating_sub(total);
        let copy_len = take.min(remaining_cap);
        out.extend_from_slice(&available[..copy_len]);
        total += take;
        reader.consume(take);
        if newline_pos.is_some() || total > max_bytes {
            return Ok(total);
        }
    }
}

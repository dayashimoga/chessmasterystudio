//! OS subprocess UCI transport (`#[cfg(not(target_arch = "wasm32"))]`).
//!
//! Spawns Stockfish directly via `std::process::Command` without shell
//! wrappers (`SECURITY.md` §2) and enforces strict arm's-length GPLv3 process
//! isolation (`ADR-0002`).

use std::collections::VecDeque;
use std::fs::File;
use std::io::{BufRead, BufReader, BufWriter, Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::{Arc, Condvar, Mutex};
use std::thread::{self, JoinHandle};
use std::time::{Duration, Instant};

use serde::{Deserialize, Serialize};

use crate::machine::{MachineStep, UciStateMachine};
use crate::types::{
    EngineError, EngineEvaluation, EngineOptions, EngineState, EngineStatusReport, SearchRequest,
    MAX_UCI_LINE_BYTES,
};

/// Returns `true` when the target OS permits spawning a standalone Stockfish subprocess (`ADR-0002`).
pub const fn is_subprocess_supported() -> bool {
    !cfg!(target_os = "ios")
}

/// Returns ordered candidate binary filenames for the active OS.
pub fn platform_binary_names() -> &'static [&'static str] {
    if cfg!(windows) {
        &[
            "stockfish.exe",
            "stockfish-windows-x86-64-avx2.exe",
            "stockfish-windows-x86-64.exe",
            "stockfish",
        ]
    } else if cfg!(target_os = "android") {
        &[
            "libstockfish.so",
            "stockfish",
            "stockfish-android-armv8",
            "stockfish-android-armv7",
        ]
    } else if cfg!(target_os = "macos") {
        &[
            "stockfish",
            "stockfish-macos-m1-apple-silicon",
            "stockfish-macos-x86-64-avx2",
        ]
    } else {
        &[
            "stockfish",
            "libstockfish.so",
            "stockfish-ubuntu-x86-64-avx2",
        ]
    }
}

/// Returns standard platform-specific directories where bundled or user-installed
/// Stockfish executables may reside.
pub fn default_platform_search_dirs() -> Vec<PathBuf> {
    let mut dirs = Vec::new();
    if let Ok(exe) = std::env::current_exe() {
        if let Some(parent) = exe.parent() {
            dirs.push(parent.to_path_buf());
            dirs.push(parent.join("bin"));
            dirs.push(parent.join("engines"));
            if cfg!(target_os = "macos") {
                if let Some(contents) = parent.parent() {
                    dirs.push(contents.join("Resources"));
                    dirs.push(contents.join("Frameworks"));
                }
            }
        }
    }
    if cfg!(target_os = "android") {
        dirs.push(PathBuf::from("/data/local/tmp"));
    } else if cfg!(target_os = "macos") {
        dirs.push(PathBuf::from("/opt/homebrew/bin"));
        dirs.push(PathBuf::from("/usr/local/bin"));
    } else if cfg!(unix) {
        dirs.push(PathBuf::from("/usr/games"));
        dirs.push(PathBuf::from("/usr/local/bin"));
        dirs.push(PathBuf::from("/usr/bin"));
    }
    dirs
}

/// Returns `true` if `path` exists as a regular file and has execute bits where applicable.
pub fn has_execute_permission(path: &Path) -> bool {
    let Ok(meta) = std::fs::metadata(path) else {
        return false;
    };
    if !meta.is_file() {
        return false;
    }
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        (meta.permissions().mode() & 0o111) != 0
    }
    #[cfg(not(unix))]
    {
        true
    }
}

/// Ensures executable permissions (`chmod 0755` on Unix) when needed so
/// sideloaded or downloaded user-space binaries can run cleanly.
pub fn ensure_executable_permissions(path: &Path) -> Result<bool, EngineError> {
    let canonical = validate_binary_path(path)?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let meta = std::fs::metadata(&canonical).map_err(|e| {
            EngineError::InvalidBinaryPath(format!(
                "Unable to inspect permissions on '{}': {e}",
                canonical.display()
            ))
        })?;
        let mode = meta.permissions().mode();
        if (mode & 0o111) != 0 {
            return Ok(true);
        }
        let mut perms = meta.permissions();
        perms.set_mode(mode | 0o755);
        std::fs::set_permissions(&canonical, perms).map_err(|e| {
            EngineError::InvalidBinaryPath(format!(
                "Cannot mark '{}' executable (chmod 0755 failed): {e}",
                canonical.display()
            ))
        })?;
        Ok(has_execute_permission(&canonical))
    }
    #[cfg(not(unix))]
    {
        let _ = canonical;
        Ok(true)
    }
}

/// Computes lowercase hex SHA-256 of an in-memory slice (zero-dependency FIPS 180-4).
pub fn sha256_bytes_hex(data: &[u8]) -> String {
    const K: [u32; 64] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4,
        0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe,
        0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f,
        0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
        0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc,
        0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
        0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116,
        0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7,
        0xc67178f2,
    ];
    let mut state: [u32; 8] = [
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab,
        0x5be0cd19,
    ];
    let bit_len = (data.len() as u64).saturating_mul(8);
    let mut padded = Vec::with_capacity(data.len() + 72);
    padded.extend_from_slice(data);
    padded.push(0x80);
    while (padded.len() % 64) != 56 {
        padded.push(0);
    }
    padded.extend_from_slice(&bit_len.to_be_bytes());

    let (blocks, _) = padded.as_chunks::<64>();
    for block in blocks {
        let mut w = [0u32; 64];
        let (words, _) = block.as_chunks::<4>();
        for (i, word_bytes) in words.iter().enumerate() {
            w[i] = u32::from_be_bytes(*word_bytes);
        }
        for i in 16..64 {
            let s0 = w[i - 15].rotate_right(7) ^ w[i - 15].rotate_right(18) ^ (w[i - 15] >> 3);
            let s1 = w[i - 2].rotate_right(17) ^ w[i - 2].rotate_right(19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16]
                .wrapping_add(s0)
                .wrapping_add(w[i - 7])
                .wrapping_add(s1);
        }
        let [mut a, mut b, mut c, mut d, mut e, mut f, mut g, mut h] = state;
        for i in 0..64 {
            let s1 = e.rotate_right(6) ^ e.rotate_right(11) ^ e.rotate_right(25);
            let ch = (e & f) ^ ((!e) & g);
            let temp1 = h
                .wrapping_add(s1)
                .wrapping_add(ch)
                .wrapping_add(K[i])
                .wrapping_add(w[i]);
            let s0 = a.rotate_right(2) ^ a.rotate_right(13) ^ a.rotate_right(22);
            let maj = (a & b) ^ (a & c) ^ (b & c);
            let temp2 = s0.wrapping_add(maj);

            h = g;
            g = f;
            f = e;
            e = d.wrapping_add(temp1);
            d = c;
            c = b;
            b = a;
            a = temp1.wrapping_add(temp2);
        }
        state[0] = state[0].wrapping_add(a);
        state[1] = state[1].wrapping_add(b);
        state[2] = state[2].wrapping_add(c);
        state[3] = state[3].wrapping_add(d);
        state[4] = state[4].wrapping_add(e);
        state[5] = state[5].wrapping_add(f);
        state[6] = state[6].wrapping_add(g);
        state[7] = state[7].wrapping_add(h);
    }

    let mut hex = String::with_capacity(64);
    for word in state {
        use std::fmt::Write as _;
        let _ = write!(&mut hex, "{word:08x}");
    }
    hex
}

/// Computes lowercase hex SHA-256 of a local Stockfish binary (capped at 256 MiB safety bound).
pub fn sha256_file_hex(path: &Path) -> Result<String, EngineError> {
    const MAX_ENGINE_BINARY_BYTES: u64 = 256 * 1024 * 1024;
    let canonical = validate_binary_path(path)?;
    let meta = std::fs::metadata(&canonical).map_err(|e| {
        EngineError::InvalidBinaryPath(format!("Unable to stat '{}': {e}", canonical.display()))
    })?;
    if meta.len() > MAX_ENGINE_BINARY_BYTES {
        return Err(EngineError::InvalidBinaryPath(format!(
            "Engine binary '{}' exceeds 256 MiB safety limit",
            canonical.display()
        )));
    }
    let mut file = File::open(&canonical).map_err(|e| {
        EngineError::InvalidBinaryPath(format!("Failed to read '{}': {e}", canonical.display()))
    })?;
    let mut bytes = Vec::with_capacity(meta.len() as usize);
    file.read_to_end(&mut bytes).map_err(|e| {
        EngineError::InvalidBinaryPath(format!("Failed reading '{}': {e}", canonical.display()))
    })?;
    Ok(sha256_bytes_hex(&bytes))
}

/// Verifies a Stockfish binary against a caller-provided expected SHA-256 hex digest.
pub fn verify_file_sha256(path: &Path, expected_hex: &str) -> Result<(), EngineError> {
    let normalized_expected = expected_hex.trim().to_ascii_lowercase();
    if normalized_expected.len() != 64
        || !normalized_expected.bytes().all(|b| b.is_ascii_hexdigit())
    {
        return Err(EngineError::InvalidBinaryPath(
            "Expected SHA-256 digest must be 64 hex characters".to_owned(),
        ));
    }
    let actual = sha256_file_hex(path)?;
    if actual != normalized_expected {
        return Err(EngineError::InvalidBinaryPath(format!(
            "SHA-256 verification failed for '{}': expected {normalized_expected}, got {actual}",
            path.display()
        )));
    }
    Ok(())
}

/// Structured cross-platform engine availability & path-probing report.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct EngineDiscoveryReport {
    /// Target OS (`"windows" | "linux" | "macos" | "android" | "ios"`).
    pub platform: String,
    /// Target CPU architecture (`"x86_64" | "aarch64" | ...`).
    pub arch: String,
    /// False on iOS per `ADR-0002` subprocess restrictions.
    pub subprocess_supported: bool,
    /// Discovered candidate path, if found.
    pub discovered_path: Option<String>,
    /// True when the discovered binary exists and is executable.
    pub is_executable: bool,
    /// Lowercase SHA-256 digest of the discovered binary, if readable.
    pub sha256_hex: Option<String>,
    /// Deduplicated candidate file paths checked during discovery.
    pub probed_candidates: Vec<String>,
    /// Actionable setup or platform constraint guidance.
    pub guidance: String,
}

fn expand_candidate_targets(candidate: &Path, out: &mut Vec<PathBuf>) {
    if candidate.as_os_str().is_empty() {
        return;
    }
    if candidate.is_dir() {
        for name in platform_binary_names() {
            out.push(candidate.join(name));
        }
    } else {
        out.push(candidate.to_path_buf());
    }
}

fn collect_probe_paths(explicit_candidates: &[PathBuf]) -> Vec<PathBuf> {
    let mut raw = Vec::new();
    for candidate in explicit_candidates {
        expand_candidate_targets(candidate, &mut raw);
    }
    if let Ok(env_path) = std::env::var("STOCKFISH_PATH") {
        expand_candidate_targets(&PathBuf::from(env_path.trim()), &mut raw);
    }
    for dir in default_platform_search_dirs() {
        for name in platform_binary_names() {
            raw.push(dir.join(name));
        }
    }
    if let Some(path_var) = std::env::var_os("PATH") {
        for dir in std::env::split_paths(&path_var) {
            for name in platform_binary_names() {
                raw.push(dir.join(name));
            }
        }
    }
    let mut deduped = Vec::new();
    for item in raw {
        if !deduped.contains(&item) {
            deduped.push(item);
        }
    }
    deduped
}

/// Evaluates all cross-platform candidate paths and returns rich diagnostics.
pub fn diagnose_engine_discovery(explicit_candidates: &[PathBuf]) -> EngineDiscoveryReport {
    let platform = std::env::consts::OS.to_owned();
    let arch = std::env::consts::ARCH.to_owned();
    let supported = is_subprocess_supported();
    if !supported {
        return EngineDiscoveryReport {
            platform,
            arch,
            subprocess_supported: false,
            discovered_path: None,
            is_executable: false,
            sha256_hex: None,
            probed_candidates: Vec::new(),
            guidance: "iOS App Store targets forbid spawning local child processes (ADR-0002). Use Analysis/Learning tools offline or configure an approved remote UCI endpoint."
                .to_owned(),
        };
    }

    let candidates = collect_probe_paths(explicit_candidates);
    let probed_candidates: Vec<String> = candidates
        .iter()
        .take(32)
        .map(|p| p.display().to_string())
        .collect();

    let discovered = discover_stockfish_binary(explicit_candidates);
    let is_exec = discovered
        .as_deref()
        .map(has_execute_permission)
        .unwrap_or(false);
    let sha = discovered.as_deref().and_then(|p| sha256_file_hex(p).ok());

    let guidance = match (&discovered, is_exec) {
        (Some(path), true) => format!("Stockfish binary ready at '{}'.", path.display()),
        (Some(path), false) => format!(
            "Found Stockfish at '{}' but execute permission is missing. Run Engine Manager repair (chmod 0755) or install inside Android nativeLibraryDir.",
            path.display()
        ),
        (None, _) if cfg!(target_os = "android") => {
            "Stockfish executable not found in Android nativeLibraryDir or app storage. Package libstockfish.so in jniLibs/<abi> (extractNativeLibs=true) or select an arm64-v8a Stockfish binary in Engine Manager."
                .to_owned()
        }
        (None, _) => {
            "Stockfish executable not found. Select a verified Stockfish binary in Engine Manager or set STOCKFISH_PATH / add stockfish to PATH."
                .to_owned()
        }
    };

    EngineDiscoveryReport {
        platform,
        arch,
        subprocess_supported: true,
        discovered_path: discovered.map(|p| p.display().to_string()),
        is_executable: is_exec,
        sha256_hex: sha,
        probed_candidates,
        guidance,
    }
}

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

/// Discovers an available Stockfish executable across explicit paths,
/// `STOCKFISH_PATH`, OS bundle/install dirs, and `PATH`.
pub fn discover_stockfish_binary(explicit_candidates: &[PathBuf]) -> Option<PathBuf> {
    if !is_subprocess_supported() {
        return None;
    }

    let probes = collect_probe_paths(explicit_candidates);
    probes
        .into_iter()
        .find(|candidate| validate_binary_path(candidate).is_ok())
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
        if !is_subprocess_supported() {
            return Err(EngineError::UnsupportedPlatform(
                "Local subprocess spawning is unsupported on App Store iOS targets (ADR-0002)"
                    .to_owned(),
            ));
        }

        let canonical = validate_binary_path(binary_path)?;
        if !has_execute_permission(&canonical) {
            let _ = ensure_executable_permissions(&canonical);
        }
        let mut child = Command::new(&canonical)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
            .map_err(|e| {
                if cfg!(target_os = "android") && e.kind() == std::io::ErrorKind::PermissionDenied {
                    return EngineError::ProcessSpawnFailed(format!(
                        "Android blocked executing '{}': {e}. Android 10+ W^X blocks execution from writable app storage; use bundled jniLibs (nativeLibraryDir) or an approved executable path.",
                        canonical.display()
                    ));
                }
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

    /// Discovers a local Stockfish binary from `candidates`, `STOCKFISH_PATH`, OS dirs, or `PATH`,
    /// returning [`EngineError::UnsupportedPlatform`] on iOS and [`EngineError::BinaryNotFound`] cleanly when offline/unconfigured.
    pub fn spawn_discovered(
        candidates: &[PathBuf],
        options: EngineOptions,
    ) -> Result<Self, EngineError> {
        if !is_subprocess_supported() {
            return Err(EngineError::UnsupportedPlatform(
                "Local subprocess spawning is unsupported on App Store iOS targets (ADR-0002)"
                    .to_owned(),
            ));
        }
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

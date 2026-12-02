# Engine Integration Specification (`ENGINE_INTEGRATION.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.2)  
**Authoritative Implementation Target:** `crates/engine_uci` (Rust) + Platform Transport Adapters  
**Engine:** Stockfish (GPLv3, isolated via arm's-length UCI protocol boundary)  

---

## 1. Core Principles & Honesty Contract

1. **Genuine Engine Output Only:** Every evaluation score (`cp` / `mate`), principal variation (PV), best-move arrow, threat arrow, and engine opponent move comes from a live UCI engine search.
2. **Never Fabricate Strength or Certainty:**
   - Finite-depth search values (`depth N`, `nodes M`, `time T ms`) are always exposed in UI metadata.
   - Never claim a finite search proves theoretical draw/win unless Stockfish reports a forced mate (`score mate ±k`) or a verified endgame tablebase lookup is explicitly labeled as such.
   - If the engine is missing, disabled, or failed to start, the UI displays **`Engine Unavailable`**—never a synthetic score or dummy progress bar.
3. **Zero Stale Results:** Every search command is bound to `(session_id, state_epoch, search_id)`. Late UCI lines arriving after a position change or undo/redo are silently discarded in `engine_uci`.

---

## 2. Platform Execution Matrix & Constraints

| Platform | Transport Mechanism | Binary / Runtime Strategy | Known Restrictions |
|----------|---------------------|---------------------------|--------------------|
| **Windows / Linux / macOS** | OS Child Process (`stdin`/`stdout` pipe) | Bundled or user-configured standalone Stockfish executable (`stockfish.exe` / `stockfish`), isolated process | GPLv3 source/notice compliance required for redistributed Stockfish binary |
| **Android** | Native Child Process (`ProcessBuilder` / `tokio::process`) | ABI-specific Stockfish binary (`arm64-v8a`, `armeabi-v7a`, `x86_64`) packaged under native executable permissions | Must respect Android API target `W^X` / `nativeLibraryDir` exec rules |
| **Web / PWA** | Dedicated WebWorker (`postMessage` UCI bridge) | Stockfish WASM (`stockfish.wasm` + JS worker), single-thread fallback when `SharedArrayBuffer` COOP/COEP headers are absent | Multi-threaded NNUE WASM requires `Cross-Origin-Opener-Policy: same-origin` & `Cross-Origin-Embedder-Policy: require-corp` |
| **iOS** | Remote / Self-Hosted UCI over TLS (or compliant fallback) | **Restriction:** iOS App Store forbids `fork`/`exec` of external child processes, and static linking of GPLv3 Stockfish conflicts with App Store terms (`ADR-0002`). | Local offline Stockfish subprocess is **unsupported** on standard App Store iOS; documented transparently in `BUILD_AND_RELEASE.md` |

---

## 3. UCI Protocol State Machine

```mermaid
stateDiagram-v2
    [*] --> Disconnected
    Disconnected --> Initializing: spawn() / connect()
    Initializing --> Ready: "uci" -> "uciok" -> setoption -> "isready" -> "readyok"
    Initializing --> Failed: timeout / spawn error / invalid handshake
    Ready --> Searching: "position fen ... moves ..." + "go ..."
    Searching --> Stopping: new epoch / cancel() -> send "stop"
    Searching --> Ready: "bestmove ..." received
    Stopping --> Ready: "bestmove ..." drained (stale results discarded)
    Searching --> Failed: process crash / broken pipe / watchdog timeout
    Failed --> Disconnected: reset / retry
```

### Strict Rules for the State Machine
1. **No Overlapping `go` Commands:** Never send a second `go` while in `Searching`. Always send `stop`, await `bestmove` (with a bounded 500ms watchdog before force-restarting a hung engine), then issue the next `position` + `go`.
2. **Debounce During Rapid Scrubbing:** When the user scrubs rapidly through move history (`< 80ms` between epoch changes), hold launching the next `go` until `80ms` of stability so Stockfish isn't thrashing on intermediate plies.
3. **Standard UCI Options Managed:**
   - `Threads` (bounded to `min(available_cores / 2, 4)` by default to preserve UI responsiveness)
   - `Hash` (default: `64 MB` desktop, `32 MB` mobile, `16 MB` Web single-thread)
   - `MultiPV` (`1`–`5`, configurable in Analysis Mode)
   - `UCI_AnalyseMode` (`true` in Analysis Mode, `false` in Playing Mode)
   - `UCI_ShowWDL` (`true` when supported by `uciok` options)
   - `UCI_LimitStrength` & `UCI_Elo` / `Skill Level` (used in Playing Mode for calibrated difficulty)

---

## 4. Score Normalization & Multi-PV Data Contract

UCI engines report `score cp X` and `score mate N` **from the perspective of the side to move**. To prevent sign-inversion bugs across UI components:

- `engine_uci` **immediately normalizes** every evaluation to **White-perspective** (`+` favors White, `-` favors Black) using `snapshot.side_to_move`.
- `EngineEvaluation` DTO emitted across FFI:
  ```rust
  pub struct EngineEvaluation {
      pub session_id: u64,
      pub state_epoch: u64,
      pub search_id: u64,
      pub depth: u16,
      pub seldepth: u16,
      pub nodes: u64,
      pub nps: u64,
      pub time_ms: u64,
      pub lines: Vec<PvLine>, // Ordered by multipv 1..=N
  }

  pub struct PvLine {
      pub multipv: u16,
      pub score: NormalizedScore, // Centipawns(i32) or MateIn(i16), White-relative
      pub wdl: Option<(u16, u16, u16)>, // (win, draw, loss) permille, White-relative
      pub uci_moves: Vec<String>,
      pub san_moves: Vec<String>, // Converted via authoritative chess_core!
  }
  ```
- Notice that `uci_moves` from Stockfish are converted into `san_moves` using `chess_core`—never hand-formatted in Dart.

---

## 5. Threat Detection & Playing-Mode Opponent Calibration

### 5.1 Genuine Threat Detection
- To identify the opponent's immediate threat in Analysis Mode without fabricating arrows:
  - Create an ephemeral null-move copy of the position (when side-to-move is **not** in check) where the opponent gets the immediate turn, and run a bounded-depth UCI search (e.g., `depth 10` or `150ms`) on that null-move FEN.
  - The resulting `bestmove` is rendered as a distinct **Threat Arrow** (`from -> to`), explicitly tagged as `Threat (if side-to-move passes)` so learners understand its exact meaning.

### 5.2 Playing Mode Opponent Strength & Styles
- **Difficulty Presets:** Mapped transparently to Stockfish `UCI_LimitStrength` / `UCI_Elo` (e.g., `400`–`3190+` range supported by modern Stockfish, plus `Skill Level 0–20` for lower beginner play where `UCI_Elo` floor is higher, e.g., `1320`).
- **Playing Styles (Genuine Multi-PV Selection):**
  - Instead of fake scripted blunders, style presets request `MultiPV 3..5` with calibrated `Skill Level` / `Contempt` / opening-book filters and select among near-equal candidate lines matching tactical complexity (higher eval variance / captures / checks for *Aggressive*; low-volatility solid moves for *Positional/Solid*).
  - Every move returned by Stockfish is still **validated and committed through `chess_core::apply_move`** before updating board state.

---

## 6. Post-Game Review & Move Classification Thresholds

Post-game review evaluates every ply using expected win-probability loss ($\Delta W$) derived from Stockfish centipawn-to-win% sigmoid (Lichess/standard logistic calibration):
$$W(cp) = \frac{100}{1 + e^{-0.00368208 \cdot cp}}$$

| Classification | Win% Loss ($\Delta W$) | Additional Condition |
|----------------|------------------------|----------------------|
| **Best** | $\Delta W \le 0.5\%$ | Matches engine top choice (`multipv 1`) or forced equivalent |
| **Excellent** | $0.5\% < \Delta W \le 2.5\%$ | Strong sound move |
| **Good** | $2.5\% < \Delta W \le 5.0\%$ | Playable without serious concession |
| **Inaccuracy** | $5.0\% < \Delta W \le 10.0\%$ | Noticeable precision loss |
| **Mistake** | $10.0\% < \Delta W \le 20.0\%$ | Significant advantage lost or defense missed |
| **Blunder** | $\Delta W > 20.0\%$ | Decisive swing (or missing forced mate / allowing mate) |
| **Missed Win / Missed Defense** | Special tag | Best move held $+2.0$ / saved draw, played move dropped $\ge 15\%$ win probability |

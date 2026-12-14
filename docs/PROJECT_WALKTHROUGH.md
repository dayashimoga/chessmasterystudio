# Chess Mastery Studio — Complete Project Walkthrough

**Version:** Release `v0.1.0` (Stages `0–11` Complete)  
**Target Platforms:** Android, Windows, Linux, macOS, iOS *(unsigned/no-Stockfish build)*, and Web/PWA (`wasm32`)  
**Repository Layout:** Hybrid **Rust Workspace (`crates/*`)** + **Flutter UI (`app/`)** + **Verified Curriculum Assets (`assets/curriculum/`)**

---

## 1. Architectural Philosophy & Non-Negotiable Invariants

Chess Mastery Studio separates **authoritative chess logic & heavy analytics** from **cross-platform visual rendering & persistence** using five core invariants documented in [`ENGINEERING_CONTRACT.md`](../ENGINEERING_CONTRACT.md) and [`docs/adr/README.md`](./adr/README.md):

1. **Single Authoritative Chess Core (`crates/chess_core`):**
   - Every FIDE rule (castling rights/obstruction/through-check, en passant pins & ineffective EP repetition rules, underpromotion, threefold/fivefold repetition, 50/75-move rules, insufficient material, FEN, SAN, and PGN parsing/serialization) executes exclusively in Rust.
   - Flutter/Dart (`app/lib/`) contains **zero** move-legality or game-rule logic.
2. **Transaction-Only State Mutation & Delta Parity (`ADR-0003`):**
   - Board moves execute strictly through `GameSession::apply_move(MoveIntent) -> CommittedTransition`.
   - Each move increments a monotonic `state_epoch` and returns ordered `PieceDelta` records (`Move`, `Capture`, `Promote`, etc.). The Flutter canvas animates **only** those committed deltas so mid-animation interruptions, captures, castling rook hops, and en passant removals never produce ghost pieces.
3. **Preview & What-If Isolation (`ADR-0003`):**
   - Hypothetical line exploration (`What-If`), coach previews, and before/after comparisons run against isolated ephemeral preview state rather than mutating the active `GameSession`.
4. **Analysis Honesty & Stockfish GPLv3 Containment (`ADR-0002`, `ADR-0004`):**
   - Engine evaluations, Multi-PV lines, WDL bars, threats, and move classifications come strictly from genuine Stockfish UCI search with epoch-checked staleness rejection.
   - When Stockfish is not connected, panels display **`Engine Unavailable`** or **`Structural Facts Only`** — scores/best-moves are never fabricated. Static lesson arrows carry the explicit `'instructional_illustration'` tag.
   - Stockfish (`GPL-3.0`) runs strictly behind an OS subprocess pipe (`Command::new`, never `sh -c`/`cmd /c`) on Desktop/Android or an isolated WebWorker (`app/web/stockfish_worker.js`) on Web, and is excluded from iOS App Store builds (`UnsupportedPlatform`). Zero GPL libraries (`shakmaty`, `chessground`, `python-chess`, `dartchess`) exist anywhere in `Cargo.lock` or `app/pubspec.yaml`.
5. **Lean Cross-Platform FFI & WASM Bridge (`ADR-0006`):**
   - Instead of heavy generated codegen bindings, `crates/studio_ffi` exports a lean C-ABI (`extern "C"` returning heap-allocated UTF-8 JSON `CString`s on native) and `wasm32` linear-memory exports consumed via `app/web/wasm_bridge.js` on Web.

---

## 2. End-to-End Move Lifecycle

When a player taps, drags, or presses `Enter` on the chessboard (`e2 -> e4`):

```text
User Input (Tap / Drag / Arrow+Enter in ChessBoardView)
   │
   ▼
GameSessionController.tryMove(from, to, promotion)
   │  Passes current `state_epoch`
   ▼
StudioBridge (Native FFI via DynamicLibrary / Web WASM via wasm_bridge.js)
   │
   ▼
studio_ffi::service -> chess_core::GameSession::apply_move(MoveIntent)
   │  Validates `expected_epoch == session.epoch` & FIDE legality
   │  Computes SAN (`e4`), updates Zobrist history & variation tree
   ▼
CommittedTransition { new_epoch, fen, deltas: [PieceDelta], check, san, status }
   │
   ├──▶ ChessBoardView animates exact `deltas` (no direct board mutation)
   ├──▶ BoardSoundService triggers tactile audio cue (move / capture / check / castle / promo)
   ├──▶ SemanticsService announces move / keyboard cursor cleanly
   └──▶ EngineController increments `epoch`, sends `stop` to stale search, debounces new UCI search
```

---

## 3. Rust Workspace Deep Dive (`crates/`)

Every safe core crate enforces `#![forbid(unsafe_code)]`, denies `.unwrap()` / `.expect()` via workspace Clippy lints (`Cargo.toml`), and sets `publish = false`.

| Crate | Primary Modules | Key Responsibilities |
|-------|-----------------|----------------------|
| **`crates/chess_core`** | `bitboard.rs`, `attacks.rs`, `pawn.rs`, `movegen.rs`, `board.rs`, `fen.rs`, `san.rs`, `pgn.rs`, `zobrist.rs`, `session.rs`, `types.rs` | Bitboard tables & sliding rays; dedicated pawn push/capture/EP/pin/promotion engine; legal move generator; FEN/SAN/PGN parser & serializer (2 MB PGN limit, 32 RAV depth cap, 2,000 branch plies); `GameSession` variation tree (`undo`, `redo`, `jump_to_node`, `promote_variation`, `delete_variation`, comments, NAGs) + FIDE draws & Perft benchmarks (`97.54%` lines covered). |
| **`crates/analysis_core`** | `heatmaps.rs`, `motifs.rs`, `structure.rs`, `coach.rs`, `types.rs` | Per-square White/Black attack & defense tension maps; exact Static Exchange Evaluation (`SEE`) with X-ray discovery; tactical motif detectors (pins, forks, skewers, discovered attacks, batteries, hanging pieces); pawn structure/outposts/weak squares/king safety; deterministic offline `CoachAdapter` fact sheets, candidate blunder checks, and 5-step *"Think Like a GM"* workflow. |
| **`crates/study_core`** | `curriculum.rs`, `exercise.rs`, `knowledge.rs`, `review.rs`, `labs.rs`, `repertoire.rs`, `master_games.rs`, `master_games_catalog.rs`, `prep.rs`, `adaptive.rs`, `video.rs`, `storage.rs` | Validates all `28` JSON lessons (`assets/curriculum/`) against `chess_core`; progressive-hint exercise grading; Study Atlas & prerequisite DAG; engine-grounded Post-Game Review; Blindfold/Knight-Hop/Memory labs; Opening Repertoire + Zobrist transpositions; 18-classic GM catalog + Syzygy parser; Opponent Prep + notebook validation; FSRS v4.5 scheduler + Mistake DNA; GPL-free Video render planning (`ADR-0008`); FNV-1a checksummed LWW sync bundles. |
| **`crates/engine_uci`** | `machine.rs`, `parser.rs`, `playing.rs`, `process.rs`, `types.rs` | Pure UCI protocol state machine (`Idle -> Handshaking -> Ready -> Searching -> Stopping`) rejecting stale-epoch `info`/`bestmove` outputs; FEN/command-injection sanitization; calibrated opponent presets & Multi-PV style selector (`Adaptive`, `Solid`, `Aggressive`, `Tactical`); direct `Command::new` OS subprocess runner (`validate_binary_path`, zero shell invocation, iOS exclusion). |
| **`crates/studio_ffi`** | `ffi_exports.rs`, `service.rs`, `engine_service.rs`, `curriculum_service.rs`, `dto.rs` | Isolates all `extern "C"` / WASM linear-memory pointer handling (`read_utf8_slice`, `to_cstring_raw`, `studio_ffi_free_cstring`) inside `ffi_exports.rs`; delegates JSON requests cleanly to safe service modules (`#![forbid(unsafe_code)]`). |

---

## 4. Flutter Application Architecture (`app/lib/`)

Bootstrapped in [`app/lib/main.dart`](../app/lib/main.dart), the UI selects `createStudioBridge()` natively via `dart:ffi` (`studio_bridge_native.dart` resolving `$exeDir` across Windows/macOS/Linux/Android/iOS) or WebAssembly (`studio_bridge_web.dart` + `app/web/wasm_bridge.js`), then renders [`StudioShell`](../app/lib/src/ui/studio_shell.dart).

### 4.1 Responsive Workspace & Primary Panel Tabs

`StudioShell` adapts across **Mobile (`<600dp`)**, **Tablet (`600–899dp`)**, and **Desktop (`>=900dp`)** breakpoints and organizes tools around the central chessboard:

- **Board & Canvas (`app/lib/src/board/`):**
  - `ChessBoardView`: pure-Flutter `CustomPainter` board wrapped in `RepaintBoundary` with `mapEquals`/`setEquals` `shouldRepaint` guards, crisp vector pieces (`Classic Staunton` & `Minimal Geometric` in `vector_piece_painter.dart`), animated `CommittedTransition` deltas (`board_animation_state.dart`), multi-layer tactical/PV/threat arrows (`board_arrows.dart`), X-Ray/SEE overlays (`board_heatmap.dart`), inline promotion picker (`promotion_picker.dart`), full keyboard play (`Arrow` keys + `Enter`/`Space`) with screen-reader `SemanticsService.sendAnnouncement`, `Visual Clarity Mode` (`V`), and optional zero-dependency `Matrix4` 2.5D perspective mode (`perspective3dMode`).
  - `BoardThemeRegistry`: 8 built-in WCAG 2.1 AA+ audited presets (`>= 4.5:1` text/coordinates, `>= 3.0:1` piece separation) + `withWcagSafeForegrounds()` + Okabe-Ito colorblind-safe overlays.
- **Right/Bottom Side Panel (`_StudioPanelTab`):**
  1. **`Controls`** — Theme, piece style, coordinate mode, animation speed, flip board, undo/redo, PGN import/export, Blindfold hide-pieces toggle, and launchers for modal Feature Studios.
  2. **`Analysis`** — `EvalBarWidget` + `AnalysisPanelWidget` (Stockfish binary connect/disconnect, Multi-PV depths, arrow layer toggles, null-move threat check, legal `PositionEditorDialog`).
  3. **`X-Ray`** — `XRayPanelWidget` (tactical motifs, SEE exchange risk overlays, pawn-structure health heatmap, outposts, and mobility scores).
  4. **`Coach`** — `CoachPanelWidget` + `GmWorkflowPanel` (honest grounded explanations, blunder check on candidate moves, optional BYO-key HTTPS `OptionalLlmCoachAdapter`, and 5-step GM workflow).
  5. **`Play`** — `PlayPanelWidget` + `ChessClockController` (play calibrated Stockfish opponents with pre-moves, clocks, resign, and 1-click transition to Post-Game Review).
  6. **`Tree`** — `VariationTreePanel` (interactive variation graph, branch promote/collapse/delete, NAG/comment editing, isolated `What-If` preview toggle, and `Time Machine` stepping).
  7. **`Learn`** — `LessonPlayerWidget` + `KnowledgeExplorerWidget` (28 built-in curriculum modules, guided demos with `'instructional_illustration'` arrows, progressive-hint exercises, Notation Encyclopedia, and Concept Dependency Graph).
- **Integrated Modal / Studio Panels (Launched from Controls / Top Bar):**
  - **Post-Game Review (`review/`):** Accuracy %, Best/Inaccuracy/Mistake/Blunder breakdown, Mistake DNA aggregation, and critical-moment walkthrough.
  - **Visualization & Blindfold Labs (`labs/`):** Coordinate colors, Knight-Hop calculation drills, Blindfold sequences, and Memory Reconstruction.
  - **Opening Repertoire Studio (`openings/opening_repertoire_*`):** PGN import, Zobrist transposition detection, custom tree builder, and deviation drilling.
  - **GM Games & Tablebase Studio (`openings/master_games_*`):** `18` annotated classics across 5 eras + honest local/verified Syzygy tablebase probe.
  - **Game-to-Video Studio (`video/`):** Single-buffer RGBA frame rasterizer (`VideoFrameRasterizer`), PCM move-synced audio + SRT/VTT subtitles, clean-room ISO-BMFF Baseline `avc1` + `'sowt'` streaming MP4 muxer (`ADR-0008`), live board storyboard preview, and cancel-safe batch export queue.
  - **Opponent PGN Prep & Study Notebook (`openings/prep_notebook_*`):** Multi-game opponent dossier scouting, one-click `→ Repertoire` & `→ FSRS Drill` conversion, multi-branch deep calculation verification, and FEN/PGN-validated notes.
  - **Adaptive Training Dashboard & Onboarding (`adaptive/`, `onboarding/`):** FSRS v4.5 due review queue (`Again`/`Hard`/`Good`/`Easy`) + blunder-deck ingestion + Mistake DNA weakness breakdown + dismissible 3-step `OnboardingWizardCard`.
  - **Offline SQLite v2 & Sync (`storage/`):** Non-destructive `schemaVersion 2` local-first `drift`/`sqlite3` persistence (`PRAGMA foreign_keys = ON`, `_migrateV1ToV2`), checksum-verified LWW JSON export/import, and optional HTTPS/localhost self-hosted sync.
  - **Theme & Accessibility Studio (`board/theme_studio_panel.dart`):** Live WCAG audit card, custom light/dark square & surface colors, Okabe-Ito overlays, stroke width slider, and keyboard cheatsheet.
  - **Performance & 3D Evaluation (`performance/`):** `FrameBudgetMonitor` (`NFR-01` 60Hz `16.67 ms` / 120Hz `8.33 ms` P95 telemetry with 500 ms notification throttling + warm Rust FFI `< 1 ms` latency probes) & `Performance3dPanel` (`ADR-0007` evaluation + 2.5D toggle).

---

## 5. Security, Supply Chain & Licensing Highlights

- **Automated Policy ([`deny.toml`](../deny.toml)) & Manifest Audit:** All 16 Cargo crates (`Cargo.lock`) are permissive (`MIT`, `MIT OR Apache-2.0`, `Unlicense OR MIT`, `(MIT OR Apache-2.0) AND Unicode-3.0`) with **0 vulnerabilities** (`cargo audit`). All 59 Flutter/Dart packages (`app/.dart_tool/package_config.json`) carry **0** GPL/AGPL dependencies.
- **Untrusted Input Fuzzing ([`SUBPHASE_11_1_AUDIT_REPORT.md`](./audit/SUBPHASE_11_1_AUDIT_REPORT.md)):** Adversarial fuzz testing uncovered and fixed a 1-byte stray-`}` infinite-loop OOM DoS vulnerability in `crates/chess_core/src/pgn.rs::tokenize_movetext`, backed by 2,000 mutated PGN cases, 500 adversarial FENs, UCI injection tests, and 300 Stage 6–10 C-ABI null/`usize::MAX`/mutated payload fuzz checks (`crates/studio_ffi/src/lib.rs`).
- **CI Security Gate ([`.github/workflows/ci.yml`](../.github/workflows/ci.yml)):** `security-license-audit` runs `cargo-deny-action@v2`, `rustsec/audit-check@v2`, and manifest/lockfile GPL guards before any platform build job executes.

---

## 6. Quality Gates, Coverage & CI/CD Release Pipeline

- **Verification Baseline (`Stages 0–11`):**
  - **Rust Workspace:** `cargo fmt --all -- --check`, strict `cargo clippy` (native & `wasm32`), `82` active Rust workspace tests (`1` deep Perft benchmark verified in `33.81s` via `cargo test -p chess_core --release -- --ignored perft`).
  - **`chess_core` Coverage (`cargo llvm-cov -p chess_core --summary-only`):** **97.54% Lines**, **97.87% Functions**, **95.65% Regions** (`>= 95%` gate; see [`SUBPHASE_11_1_AUDIT_REPORT.md`](./audit/SUBPHASE_11_1_AUDIT_REPORT.md)).
  - **Flutter & Goldens:** `flutter analyze` (`0` issues), `102/102` Flutter tests passing (using `app/test/flutter_test_config.dart` for `0%` Windows exact matching and `<= 1.5%` cross-OS Linux/macOS CI font-rasterization tolerance), `87.95%` Flutter LCOV coverage (`14,453 / 16,434` lines).
- **Release Pipeline ([`.github/workflows/release.yml`](../.github/workflows/release.yml) & [`RELEASE_PROVENANCE_v0.1.0.md`](./release/RELEASE_PROVENANCE_v0.1.0.md)):**
  - Builds & checksums **Web/PWA** (locally smoke-tested & SHA-256 verified), **Android (`.apk`/`.aab` + `cargo-ndk` JNI + GPLv3 Stockfish binary & notices)**, **Windows x64**, **Linux x64**, **macOS**, and **iOS (`UNSIGNED`, no Stockfish)**, with SLSA provenance attestation (`actions/attest-build-provenance@v2`) on version tags (`v*.*.*`).

---

## 7. Quick Developer Runbook

```powershell
# 1. Verify Rust formatting, strict Clippy lints, unit/fuzz tests & deep Perft
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace
cargo test -p chess_core --release -- --ignored perft

# 2. Verify supply chain, advisories & licenses
cargo deny check
cargo audit

# 3. Build native FFI DLL (for Windows Flutter tests) & WASM Web core
cargo build -p studio_ffi --release
cargo build -p studio_ffi --target wasm32-unknown-unknown --release
Copy-Item target\wasm32-unknown-unknown\release\studio_ffi.wasm app\assets\wasm\studio_ffi.wasm -Force

# 4. Verify Flutter static analysis, 102 widget/FFI/golden tests & Web release build
Set-Location app
flutter pub get
flutter analyze
flutter test -j 1 --reporter compact
flutter build web --release
```

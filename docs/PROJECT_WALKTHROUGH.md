# Chess Mastery Studio — Comprehensive Project Walkthrough

**Version / Current State:** Stage `0–12` Complete (`v0.1.0` + Stage `12` Post-Release Remediation & Enhancements, pushed through `efc0d3b`)  
**Target Platforms:** Android, Windows, Linux, macOS, iOS *(unsigned/no-Stockfish build per `ADR-0002`)*, and Web/PWA (`wasm32`)  
**Architecture:** Hybrid **Rust Workspace (`crates/*`)** + **Flutter UI (`app/`)** + **Rust-Compiled Curriculum Assets (`assets/curriculum/`)**

---

## 1. Architectural Philosophy & Non-Negotiable Invariants

Chess Mastery Studio strictly separates **authoritative FIDE chess rules, engine IPC, and domain analytics** from **cross-platform UI rendering and persistence** using five invariants governed by [`ENGINEERING_CONTRACT.md`](../ENGINEERING_CONTRACT.md) and [`docs/adr/README.md`](./adr/README.md):

1. **Single Authoritative Chess Core (`crates/chess_core`):**
   - All FIDE move legality, castling rights/obstruction/through-check rules, en passant pins & ineffective EP repetition rules, underpromotion, threefold/fivefold repetition, 50/75-move draws, insufficient material, FEN, SAN, and PGN parsing/serialization execute exclusively in Rust.
   - Flutter/Dart (`app/lib/`) contains **zero** chess move-generation or legality logic.
2. **Transaction-Only State Mutation & Delta Parity (`ADR-0003`):**
   - Board state advances solely through `GameSession::apply_move(MoveIntent) -> CommittedTransition`.
   - Every move increments a monotonic `state_epoch` and emits ordered `PieceDelta` records (`Move`, `Capture`, `Promote`, etc.). `ChessBoardView` animates **only** those committed deltas, preventing ghost pieces during castling, captures, promotions, undo/redo, or rapid interruptions.
3. **Preview & What-If Isolation (`ADR-0003`):**
   - Variation tree browsing, `What-If` branching, coach diagnosis overlays, lesson walkthroughs, and before/after position peeks run on isolated preview snapshots without mutating the active `GameSession`.
4. **Analysis Honesty & GPLv3 Containment (`ADR-0002`, `ADR-0004`):**
   - Engine scores, Multi-PV lines, WDL bars, and Stockfish evaluations come strictly from genuine UCI search tagged with depth/nodes/time and rejected on stale epochs.
   - When Stockfish is unavailable, Play Mode explicitly labels offline sparring as **`"Built-In Tactician (Offline — Not Stockfish)"`**, Eval/Analysis surfaces **`"Engine Unavailable"`**, Coach surfaces **`"Structural Facts Only"`**, and lesson illustrations carry **`"instructional_illustration"`**.
   - Stockfish (`GPL-3.0`) executes strictly out-of-process over OS stdio (`Command::new`, never `sh -c`/`cmd /c`) or an isolated WebWorker (`app/web/stockfish_worker.js`), and is excluded from iOS builds. Zero GPL/AGPL libraries (`chessground`, `shakmaty`, `python-chess`) appear in `Cargo.lock` or `app/pubspec.yaml`.
5. **Lean C-ABI & WASM Bridge (`ADR-0006`):**
   - `crates/studio_ffi` exports a lean JSON C-ABI (`extern "C"` returning heap-allocated UTF-8 strings) natively and `123` `wasm32` linear-memory exports consumed by [`app/web/wasm_bridge.js`](../app/web/wasm_bridge.js) on Web.

---

## 2. End-to-End Move Lifecycle

```text
User Input (Tap / Drag / Arrow+Enter / Quick Move / Computer Reply)
   │
   ▼
GameSessionController / PlayModeController (carries expected `state_epoch`)
   │
   ▼
StudioBridge (Native dart:ffi -> studio_ffi | Web WASM -> wasm_bridge.js)
   │
   ▼
chess_core::GameSession::apply_move(MoveIntent)
   │  Validates FIDE legality & epoch match; computes SAN + Zobrist + variation node
   ▼
CommittedTransition { new_epoch, fen, deltas: [PieceDelta], check, san, status }
   │
   ├──▶ ChessBoardView animates exact `deltas` (no direct board mutation)
   ├──▶ BoardSoundService triggers contextual audio cue
   ├──▶ SemanticsService announces move / keyboard cursor for accessibility
   └──▶ EngineController / PlayModeController cancels stale search & schedules next reply
```

---

## 3. Rust Workspace Architecture (`crates/`)

All core Rust crates enforce `#![forbid(unsafe_code)]`, forbid production `.unwrap()` / `.expect()` via workspace Clippy lints, and set `publish = false`:

| Crate | Primary Modules | Implemented Responsibilities |
|---|---|---|
| **`crates/chess_core`** | `attacks.rs`, `bitboard.rs`, `board.rs`, `fen.rs`, `lib.rs`, `movegen.rs`, `pawn.rs`, `pgn.rs`, `san.rs`, `session.rs`, `types.rs`, `zobrist.rs` | Bitboard slider/knight/king tables; dedicated pawn movement/EP/promotion engine; FEN/SAN/PGN parser & serializer (`2 MiB` PGN cap, 32 RAV depth cap, 2,000 branch ply limit, stray-`}` OOM protection); `GameSession` variation tree (`undo`, `redo`, `jump_to_node`, `promote_variation`, `delete_variation`, comments, NAGs) + FIDE draws & Perft benchmarks (`97.54%` line coverage). |
| **`crates/analysis_core`** | `coach.rs`, `heatmaps.rs`, `lib.rs`, `motifs.rs`, `sparring.rs`, `structure.rs`, `types.rs` | White/Black attack-defense tension heatmaps; exact Static Exchange Evaluation (`SEE`) with X-ray discovery; tactical motif detectors (pins, forks, skewers, discovered attacks, batteries, hanging pieces); pawn structure/outposts/weak squares/king safety; deterministic offline `CoachAdapter` + candidate move diagnostics + *"Think Like a GM"* 5-step workflow; deterministic offline `sparring::select_sparring_move` for FIDE-legal offline sparring. |
| **`crates/study_core`** | `adaptive.rs`, `curriculum.rs`, `exercise.rs`, `knowledge.rs`, `labs.rs`, `lib.rs`, `master_games.rs`, `master_games_catalog.rs`, `prep.rs`, `repertoire.rs`, `review.rs`, `storage.rs`, `video.rs` | Compiles & validates all `27` built-in lessons (`assets/curriculum/`); progressive-hint exercise grading; Study Atlas (Notation, Encyclopedia, Concept DAG); Post-Game Review accuracy/blunder tagging; Blindfold/Knight-Hop/Memory labs; Opening Repertoire + Zobrist transpositions; `18`-game multi-era GM Classics catalog + Syzygy parser; Opponent PGN dossier scouting & notebook; FSRS v4.5 + Mistake DNA; GPL-free video render planning (`ADR-0008`); FNV-1a checksummed LWW sync bundles. |
| **`crates/engine_uci`** | `lib.rs`, `machine.rs`, `parser.rs`, `playing.rs`, `process.rs`, `types.rs` | Pure UCI protocol state machine (`Disconnected/Initializing/Ready/Searching/Stopping`) with epoch staleness rejection; FEN/command sanitization; difficulty & Multi-PV style selector (`Adaptive`, `Solid`, `Aggressive`, `Tactical`); safe `Command::new` binary runner & cross-platform discovery/SHA-256 verification. |
| **`crates/studio_ffi`** | `curriculum_service.rs`, `dto.rs`, `engine_service.rs`, `ffi_exports.rs`, `lib.rs`, `service.rs` | Isolates `extern "C"` & `wasm32` memory pointer marshaling in `ffi_exports.rs`; delegates JSON commands cleanly into safe Rust service modules. |

---

## 4. Flutter Application Walkthrough (`app/lib/src/`)

Bootstrapped in [`app/lib/main.dart`](../app/lib/main.dart), startup synchronously hydrates saved Light/Dark/System theme preferences via `theme_prefs_store` before the first frame (`Frame 1`) to eliminate theme flash, instantiates `StudioBridge` (`dart:ffi` or WASM), and renders [`StudioShell`](../app/lib/src/ui/studio_shell.dart).

### 4.1 Responsive Workspace & Low-Click UX (`ui/studio_shell.dart`)
- **Breakpoints:** Adapts smoothly across **Mobile (`<600dp`)** (pinned resizable/compact top chessboard + independently scrollable tabbed workspace), **Tablet (`600–899dp`)**, and **Desktop (`>=900dp`)**.
- **Pinned `quick_launch_bar` (Stage `12.3.1`):** Horizontally scrollable 1-click launcher pinned above workspace tabs on mobile, tablet, and desktop:
  - `Play AI` • `Academy` • `AI Coach` • `GM Classics` • `Puzzles & DNA` • `Video` • `Themes`
- **Top Bar & Display Modes:** Quick Theme Picker (`Icons.palette_outlined`), grouped 3-card `Workspace Hub`, Engine Manager status badge, Fullscreen Board (`F`), Visual Clarity Mode (`V`), Flip Board, and Blindfold Mode.

### 4.2 Chessboard Rendering & 36 WCAG Themes (`board/`)
- **Vector Board & Piece Canvas:** [`chess_board_widget.dart`](../app/lib/src/board/chess_board_widget.dart) wraps `_BoardSquaresPainter` in `RepaintBoundary` with `mapEquals`/`setEquals` `shouldRepaint` guards, animates `CommittedTransition` deltas (`board_animation_state.dart`), renders multi-layer `BoardArrowSpec` arrows (`board_arrows.dart`), heatmaps (`board_heatmap.dart`), inline promotion picker, keyboard navigation (`Arrow` + `Enter`/`Space`) with screen-reader announcements, and optional pure-Flutter `Matrix4` 2.5D perspective mode (`ADR-0007`).
- **36 Board Themes & 4 Vector Piece Styles (Stage `12.2.1`):**
  - [`board_theme.dart`](../app/lib/src/board/board_theme.dart) provides **36 presets** across 5 categories (`Tournament` `8`, `Stone & Wood` `7`, `Dark & Neon` `8`, `Editorial & Pastel` `7`, `Accessibility` `6`), each passing WCAG 2.1 AA+ text/coordinate (`>= 4.5:1`) and piece (`>= 3.0:1`) contrast audits across Light and Dark surfaces.
  - [`vector_piece_painter.dart`](../app/lib/src/board/vector_piece_painter.dart) paints **4 clean-room piece sets**: `classicStaunton`, `minimalGeometric`, `modernNeo`, and `tournamentClub`.
  - [`board_theme_picker.dart`](../app/lib/src/board/board_theme_picker.dart) delivers live search, wrapped category filters, and miniature 2×2 board swatches inside both the top-bar dialog and Board Controls.

### 4.3 Structured Beginner-to-GM Academy (`curriculum/`)
- **5-Stage Mastery Path (Stage `12.3.1`):** [`learning_path_models.dart`](../app/lib/src/curriculum/learning_path_models.dart) organizes all 27 Rust-validated curriculum modules (Tiers `1–9`) into 5 progressive stages:
  1. `Stage 1 · Foundations` *(Beginner · Tiers 1–2)*
  2. `Stage 2 · Core Tactics & Openings` *(Improver · Tiers 3–4)*
  3. `Stage 3 · Calculation & Middlegame` *(Club · Tiers 5–6)*
  4. `Stage 4 · Strategy & Combinations` *(Master · Tiers 7–8)*
  5. `Stage 5 · Endgame Mastery & Defense` *(Grandmaster · Tier 9)*
- **Interactive Lesson & Drill Player:** [`lesson_player_widget.dart`](../app/lib/src/curriculum/lesson_player_widget.dart) renders the `academy_learning_path_card` progress bar, stage filter chips, `Continue` recommendation CTA, Guided Demo walkthroughs, Interactive Exercises (with progressive hints, blunder diagnoses, and checkpoint grading), Trainer filters (Pawn-Break, Quiet/Forced, Combinations, Defense), Notation Explorer, Chess Encyclopedia, Concept DAG (`knowledge_explorer_widget.dart`), and 1-click links into matching GM Classics, FSRS Drills, and Play Simulations.

### 4.4 Visual AI Coach & Study Recommendations (`coach/`)
- [`coach_panel_widget.dart`](../app/lib/src/coach/coach_panel_widget.dart) supports `Overview`, `Threats`, `Plan`, and `King Safety` explanations grounded in `analysis_core` (plus optional in-memory BYO HTTPS LLM configuration in `llm_coach_adapter.dart`) and the *"Think Like a GM"* workflow (`gm_workflow_panel.dart`).
- **Stage `12.3.1` Visual Enhancements:**
  - `coach_quick_candidates_row` surfaces 1-tap candidate pills that diagnose moves via Rust and draw color-coded `BoardArrowSpec` arrows (`best`, `instructional`, `alternative`, `threat`) onto the board.
  - `coach_recommendations_card` combines live board tactical motifs and Mistake DNA / FSRS due counts with 1-click actions to study lessons, drill FSRS puzzles, inspect a matching historic GM game, or launch a live simulation.

### 4.5 Play vs Computer, Offline Tactician & Guided Simulations (`play/`, `engine/`)
- [`play_mode_controller.dart`](../app/lib/src/play/play_mode_controller.dart) and [`play_panel_widget.dart`](../app/lib/src/play/play_panel_widget.dart) provide 3 explicit opponent modes (`Auto Prefer Stockfish`, `Built-In Tactician`, `Stockfish UCI Only`), pre-move queueing, calibrated Elo/style presets, digital `PlayClockBar` clocks, resign/takeback, and Post-Game Review handoff.
- **Built-In Offline Tactician (Stage `12.1.1`):** Immediately answers moves (including offline Web) via Rust `sparring.rs` with transparent `"Built-In Tactician (Offline — Not Stockfish)"` labeling.
- **Guided Practice Simulations (Stage `12.3.1`):** One-click chips (`Italian Opening`, `Pawn Opposition`, `Lucena Rook Endgame`, `Checkmate Conversion`) initialize FIDE FENs through Rust `chess_core` directly into active sparring.
- [`engine_manager_panel.dart`](../app/lib/src/engine/engine_manager_panel.dart) manages Stockfish discovery, UCI diagnostic probes, custom binary paths, Threads/Hash, and GPL-3.0 notices.

### 4.6 Analysis, X-Ray, Tree, GM Classics, Study Studios & Storage
- **Analysis & X-Ray (`analysis/`, `review/`):** EvalBar, Multi-PV engine arrows, null-move threat visualization, legal `PositionEditorSheet`, SEE/pin/fork/outpost heatmaps (`XRayPanelWidget`), variation graph + isolated `What-If` + Time Machine (`VariationTreePanelWidget`), and Post-Game Review blunder taxonomy.
- **GM Games Studio (`openings/master_games_*`):** Searchable `18`-game multi-era catalog, era/concept/theme filters, Guess-the-Move prediction checkpoints with 3-tier hints, PGN RAV side lines, bookmarks/notes/offline packs, and opt-in online Lichess Syzygy probe (`tablebase_http_*`).
- **Training & Prep Studios (`labs/`, `openings/`, `adaptive/`, `onboarding/`):** Visualization/Blindfold/Knight-Hop/Memory labs; Opening Repertoire tree + Zobrist transpositions + deviation training; Opponent PGN Dossier Prep (`→ Repertoire` / `→ FSRS Drill`); FSRS v4.5 spaced-repetition queue + Mistake DNA analytics; dismissible 3-step `OnboardingWizardCard`.
- **Resilient Persistence (`storage/`):** Schema `v2` Drift/SQLite store (`studio_database.dart`, `PRAGMA foreign_keys = ON`, non-destructive `_migrateV1ToV2`), checksummed LWW sync export/import, plus pure-Dart browser `localStorage` backend ([`web_store_backend.dart`](../app/lib/src/storage/web_store_backend.dart), `storage_web_kv_*`) eliminating Web `sql.js` crashes.

### 4.7 Game-to-Video Studio (`video/`)
- **CPU Rasterizer + Pure-Dart H.264 Baseline CAVLC Encoder (Stage `12.1.2`):**
  - [`video_cpu_rasterizer.dart`](../app/lib/src/video/video_cpu_rasterizer.dart) & [`video_frame_rasterizer.dart`](../app/lib/src/video/video_frame_rasterizer.dart) render boards, pieces, arrows, highlights, and mixed-case `5x7` move annotations inside one reusable `O(W*H*4)` RGBA buffer (fixing blank Web CanvasKit readbacks).
  - [`video_h264_cavlc.dart`](../app/lib/src/video/video_h264_cavlc.dart) & [`video_mp4_writer.dart`](../app/lib/src/video/video_mp4_writer.dart) implement clean-room ITU-T H.264 Constrained Baseline (`Intra_16x16` + Chroma `8x8` CAVLC, emulation prevention, BT.601 VUI, `MaxFrameNum = 256` GOP splits, `dart2js`-safe non-negative chroma math) + `'sowt'` PCM wood audio & SRT/WebVTT subtitles.
  - [`game_to_video_studio_panel.dart`](../app/lib/src/video/game_to_video_studio_panel.dart) provides Rewind, Prev, Play/Pause, Next, End, Loop, `0.25x–2.0x` playback speed, `0.8s–3.5s/move` export pace, live Move Annotation Card, clickable Move Timeline, PGN import/split, and cancel-safe batch queue.

---

## 5. Quality Verification & Security Evidence

Verified across Stage `11–12` commits (`1aa0a64`, `efc0d3b`):

- **Rust Verification (`cargo 1.99.1`):**
  - `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, and `wasm32` checks clean.
  - **`84/84` active Rust tests** passing + release deep Perft (`perft_deep_release_benchmarks` `ok` in `33.81s` from Stage 11.1 audit).
  - `chess_core` coverage (`SUBPHASE_11_1_AUDIT_REPORT.md`): **97.54% Lines**, **97.87% Functions**, **95.65% Regions** (`>= 95%` gate).
  - Security & Licensing: `cargo deny check licenses`, `cargo deny check advisories bans sources` clean (`0` CVEs across `16` crates, `0` GPL dependencies in app manifests).
- **Flutter & Web Release Verification:**
  - `flutter analyze`: **`0` issues**.
  - `flutter test -j 1 --reporter compact`: **`110/110` passing** (including golden snapshots, CAVLC/rasterizer tests, `PlayMode` offline tests, Web persistence tests, 36-theme WCAG audits, and 12.3.1 Academy/Quick-Launch integration tests).
  - `flutter build web --release`: clean production output in `app/build/web/`.
  - Real H.264/MP4 Decoder Check (`Stage 12.1.2`): Exported CAVLC MP4 decoded cleanly via `vlc.exe --video-filter=scene` with crisp visible chessboard, pieces, arrows, and commentary text.

---

## 6. Pending Items, Host Constraints & Scope for Enhancements (`Stage 13+`)

While **all planned subphases across Stages `0–12` are `COMPLETE`**, the following constraints and high-value improvement opportunities exist:

### 6.1 Operational & Environment Notes
1. **Desktop/Mobile Native Toolchains:** This Windows host currently lacks Visual Studio C++ and Android SDK `cmdline-tools`/NDK; Windows `.exe`, Android `.apk`/`.aab`, Linux, macOS, and iOS `UNSIGNED` binaries are compiled on GitHub CI runners via [`.github/workflows/ci.yml`](../.github/workflows/ci.yml) and [`.github/workflows/release.yml`](../.github/workflows/release.yml). Production signing (`ANDROID_KEYSTORE_*`, `APPLE_*`, `WINDOWS_CERT_*`) activates once secrets are configured.
2. **Browser Remote Debugging (`DevToolsActivePort`):** Chrome remote debugging is disabled on the host user profile; automated browser subagents require enabling `chrome://inspect/#remote-debugging` in Chrome to attach live.
3. **Full Stockfish WASM in Browser:** Without hosting an external Stockfish WASM worker bundle + `COOP`/`COEP` headers, Web Play/Analysis runs transparently on `Built-In Tactician` / structural coaching rather than multi-threaded Stockfish WASM.

### 6.2 Observed Technical Debt (`Minor Non-Blocking QA Notes`)
1. **`VideoCpuRasterizer` Full 4-Style Piece Silhouettes (`video/video_cpu_rasterizer.dart`):** Currently maps the 4 `VectorPieceStyle` values onto 2 software silhouettes (`classic` vs `minimal`), whereas live `VectorPiecePainter` distinguishes all 4 (`classicStaunton`, `minimalGeometric`, `modernNeo`, `tournamentClub`). Adding dedicated procedural silhouettes for `modernNeo` and `tournamentClub` will give exported MP4s 100% style parity.
2. **Auto-Clear Coach Arrows on Move (`ui/studio_shell.dart`):** `_coachArrows` clears when leaving the Coach tab or starting simulations, but remains until refreshed if a user makes a board move directly while staying on the Coach tab. Clearing `_coachArrows` alongside FEN changes (`_refreshXrayForSnapshot`) keeps board overlays strictly fresh.
3. **Module-Specific Coach Recommendation Deep-Links (`ui/studio_shell.dart`, `coach/coach_panel_widget.dart`):** `coach_rec_lesson_button` currently navigates to the Academy tab at the active selection; passing a target `moduleId` matching the detected weak motif/stage will jump the learner straight into the exact lesson.
4. **Explicit `texture` / `isHighContrast` Serialization (`board/board_theme.dart`):** `toOverrideMap`/`fromOverrideMap` currently restores `texture` and `isHighContrast` through preset lookup; explicit map serialization makes custom theme sharing/sync lossless.
5. **Release Provenance Refresh (`docs/release/RELEASE_PROVENANCE_v0.1.0.md`):** Re-generating release checksum provenance (`SHA256SUMS.txt` + updated metrics) for `v0.2.0` aligns provenance docs with Stage 12 artifacts.

### 6.3 Recommended Stage 13+ Product Enhancements
- **Zero-Config Stockfish WASM Option on Web:** Bundle or fetch an explicit single-threaded permissive/isolated Stockfish WASM worker option so Web users get real grandmaster UCI evaluation & Multi-PV arrows out of the box alongside offline `Built-In Tactician`.
- **Interactive Timed Tactical Modes (Puzzle Rush / Survival):** Build a timed puzzle ladder inside `AdaptiveAnalyticsPanel` / `LessonPlayerWidget` feeding directly into FSRS Mistake DNA telemetry.
- **Interactive Opening Spaced-Repetition Coach:** Scheduled daily "Due Opening Lines" banner inside `quick_launch_bar` launching instant move-recall drills from `OpeningRepertoireController`.
- **Video Audio & Narration Polish:** Optional captured Web Audio / voiceover subtitle burn-in improvements and configurable intro/outro title cards (`Title • Players • Event • Result`) inside `VideoCpuRasterizer` + `H264BaselineIntraEncoder`.
- **Pass-and-Play / Asynchronous PGN Challenge Links:** Local two-player tournament clock mode + shareable encoded PGN/FEN study challenge links for mobile & Web.

---

## 7. Quick Developer Runbook

```powershell
# 1. Verify Rust formatting, strict Clippy lints, unit/fuzz tests & license policy
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace
cargo deny check

# 2. Rebuild native DLL (for Windows Flutter tests) & WASM Web core after Rust changes
cargo build -p studio_ffi --release
cargo build -p studio_ffi --target wasm32-unknown-unknown --release
Copy-Item target\wasm32-unknown-unknown\release\studio_ffi.wasm app\assets\wasm\studio_ffi.wasm -Force

# 3. Verify Flutter static analysis, 110 widget/FFI/golden tests & Web release build
Set-Location app
flutter pub get
flutter analyze
flutter test -j 1 --reporter compact
flutter build web --release
```

# Chess Mastery Studio — Master Development Roadmap (`Stages 0 → 11`)

**Governance:** Strictly one subphase executed at a time in dependency order; phase boundaries require explicit user approval before advancing (`Section 6`). Lifecycle states live in [`STATUS_REGISTER.md`](./STATUS_REGISTER.md): `NOT_STARTED → IN_PROGRESS → BLOCKED → IMPLEMENTED → TESTED → VERIFIED → COMPLETE`.

> **Truthful Pre-Stage Audit Baseline (2026-12-03):** The initial `v0.1.0` codebase verified `77` active Rust tests (`chess_core` `97.22%` lines), `73/73` Flutter widget/golden tests, `deny.toml` (`0` CVEs), and Web/WASM compilation. However, live Android inspection & code audit uncovered **real P0/P1 defects and missing full-scope features**: (1) `main.dart` starts synchronously without restoring saved Light/Dark/System theme before frame 1 and ignores OS theme transitions; (2) `engine_uci` / Android APK lacks any runnable Stockfish binary, `chmod +x` setup, Engine Manager, or clock guard when unavailable; (3) Mobile portrait scrolls the board off-screen inside a single outer `SingleChildScrollView`; (4) Grandmaster Games Studio and Chess Game-to-Video Studio are not yet built to full scope.

---

## Stage 0 — Repository Audit, Requirements, Architecture, Roadmap, Agents & Engineering Setup

### Phase 0.1 — Truthful Baseline Audit & Governance Setup
- **0.1.1** — **Repository, Screenshot & Runtime Defect Audit** *(Small, Max 1h)*
  - **Objective:** Inspect actual code, Git history, CI workflows, artifacts, and supplied Android screenshots to establish truthful baseline without relying on prior completion claims.
  - **Deliverables:** Verified defect inventory covering P0 Theme, P0 Android Stockfish, P1 Responsive Mobile Board, Stage 7 GM Studio gaps, and Stage 8 Video Studio gaps.
  - **Requirements:** Audit Contract §1, §5, §6.
  - **Dependencies & Affected Components:** Entire repo (`app/`, `crates/`, `.github/workflows/`, docs).
  - **Acceptance Criteria:** Root causes verified by direct file/line evidence; gaps logged without omission.
  - **Tests / Evidence:** Direct code read (`main.dart`, `studio_shell.dart`, `engine_service_native.dart`, `master_games.rs`, `ci.yml`) + Android screenshots.
  - **Risks:** Missed hidden platform assumptions (mitigated by reading entrypoint & native bridge files directly).

- **0.1.2** — **Refined Stages 0–11 Roadmap, Status Register & Contract Alignment** *(Small, Max 1h)*
  - **Objective:** Establish the full dependency-ordered `Stage → Phase → Subphase` plan, timeboxes, acceptance criteria, and persistent lifecycle tracking register.
  - **Deliverables:** Updated `ROADMAP.md`, new `STATUS_REGISTER.md`, synchronized `REQUIREMENTS.md` addendum / `TODO.md` / `CHANGELOG.md`.
  - **Requirements:** §3, §5, §7, §10.
  - **Dependencies & Affected Components:** `ROADMAP.md`, `STATUS_REGISTER.md`, `TODO.md`, `CHANGELOG.md`.
  - **Acceptance Criteria:** Every Stage `0..11` decomposed into concrete timeboxed subphases with acceptance criteria and verification plans.
  - **Tests / Evidence:** Cross-reference matrix covering all user requirements (`P0`, `P1`, GM Studio, Video Studio, releases).
  - **Risks:** Undersized timeboxes on Video Studio / Android NDK (mitigated by splitting multi-platform packaging & encoding into bounded <=6h subphases).

---

## Stage 1 — Theme Persistence, Android Stockfish & Genuine AI Gameplay

### Phase 1.1 — Theme Persistence & Dynamic System Mode (`P0 — Theme`)
- **1.1.1** — **Pre-First-Frame Theme Restoration, Persistent `AppThemeMode` & Dynamic OS Brightness** *(Medium, Max 2.5h — Completed)*
  - **Objective:** Eliminate light-mode flash on launch/restart/force-stop, persist `System | Light | Dark` + board preset + custom surface overrides reliably across app restarts/force-stops on Android/Desktop/Web, and dynamically follow OS dark/light transitions in `System` mode.
  - **Deliverables:**
    - `app_theme_mode` (`system | light | dark`) in `study_core::storage::StudioSettingsSnapshot`, `storage_models.dart`, and synced through FFI/WASM + SQLite/fast local settings cache.
    - Synchronous pre-frame preference restoration before `runApp` (fast local config file / SQLite warm-load so first frame renders with exact saved brightness & palette — zero white flash!).
    - `MaterialApp` `theme`, `darkTheme`, and `themeMode` driven live by persisted `AppThemeController` + `WidgetsBindingObserver.didChangePlatformBrightness` when `System` mode is selected.
    - Explicit `System / Light / Dark` segmented control in Controls & Theme Studio + auto-sync board light/dark default when `System` toggles if user hasn't pinned a contrasting custom board.
  - **Requirements:** P0 Theme Persistence (`Section 2`).
  - **Dependencies & Affected Components:** `Stage 0`, `crates/study_core/src/storage.rs`, `app/lib/main.dart`, `app/lib/src/storage/*`, `app/lib/src/board/board_theme.dart`, `app/lib/src/board/theme_studio_panel.dart`, `app/lib/src/ui/studio_shell.dart`.
  - **Acceptance Criteria:** Saved preference restores before frame 1; OS brightness switch updates UI immediately in `System` mode; theme survives restart & simulated DB reopen/force-stop; zero test regressions.
  - **Tests / Evidence:** Rust `storage.rs` schema test; Flutter unit/widget tests simulating `MediaQuery` / `PlatformDispatcher.platformBrightness` changes, cold `main()` hydration, DB reopen / force-stop persistence, and `flutter test -j 1`.
  - **Risks:** Async SQLite open latency causing frame-1 flicker (mitigated via fast atomic synchronous pre-frame JSON settings file alongside Drift `app_settings` + `StudioDatabase`).

### Phase 1.2 — Android Stockfish Discovery, Packaging & Engine Manager (`P0 — Stockfish/AI`)
- **1.2.1** — **Cross-Platform Engine Discovery, Android Binary Strategy & Process Lifecycle Fix** *(Large, Max 4h — Completed)*
  - **Objective:** Fix missing Stockfish on Android and make engine path resolution reliable across Android (`nativeLibraryDir` / app-private `bin` + `chmod 0755`), Windows, Linux, macOS, and WebWorker, while preventing broken clock countdown when Engine is unavailable.
  - **Deliverables:** Android `libstockfish.so` native-dir / downloadable arm64-v8a Stockfish manager + SHA-256 verification, `chmod 0755` native launcher/Rust `process.rs` Android search paths, explicit iOS `UnsupportedPlatform` explanation (`ADR-0002`), and Play clock freeze/guard when no engine is connected (fixing Screenshot 1 draining Black clock!).
  - **Requirements:** P0 Stockfish/AI (`Section 2`).
  - **Dependencies & Affected Components:** `Phase 1.1`, `crates/engine_uci/src/process.rs`, `app/android/`, `app/lib/src/engine/*`, `app/lib/src/play/play_mode_controller.dart`.
  - **Acceptance Criteria:** Real UCI handshake (`uci` -> `uciok` -> `isready` -> `readyok`) succeeds cleanly where binary exists; Android discovery finds bundled/installed `stockfish`; missing engine surfaces actionable setup rather than silent failure or clock drain.
  - **Tests / Evidence:** Rust `process.rs` discovery & permissions tests + Flutter Play/Engine guard tests + Android APK native packaging check.
  - **Risks:** Play Store / Android 10+ W^X restrictions disallowing execution from writable app-data dir (mitigated by packaging Stockfish as ABI `.so` in `jniLibs` (`extractNativeLibs="true"`) so Android installs it into executable `nativeLibraryDir` AND supporting custom user binary path/download cleanly!).

- **1.2.2** — **Engine Manager UI, Strength/UCI Diagnostics & Genuine AI Gameplay Verification** *(Medium, Max 3h — Completed)*
  - **Objective:** Build an intuitive **Engine Manager** sheet/panel displaying live engine status, path/ABI diagnostics, GPL-3.0 attribution/license notice, download/import/custom-path controls, UCI test probe, Threads/Hash/`UCI_Elo`/`Skill Level` controls, and genuine AI match flow across Play & Analysis.
  - **Deliverables:** `EngineManagerPanel` wired cleanly into Analysis & Play tabs + top status badge; persisted engine config in SQLite; genuine AI opponent gameplay & Multi-PV verification with real Stockfish process mock/binary.
  - **Requirements:** P0 Stockfish/AI (`Section 2`).
  - **Dependencies & Affected Components:** `1.2.1`, `app/lib/src/engine/*`, `app/lib/src/analysis/*`, `app/lib/src/play/*`, `LICENSES.md`.
  - **Acceptance Criteria:** Zero fabricated evaluations; user can inspect diagnostics, configure strength/options, connect/disconnect cleanly, and play full FIDE games (promotion/castle/EP/checkmate) against engine.
  - **Tests / Evidence:** Engine Manager widget tests + live UCI handshake/search lifecycle integration tests + QA sign-off.
  - **Risks:** Android/Web process cleanup leaks on dispose (mitigated by guaranteed `quit`/kill + epoch cancellation tests).

---

## Stage 2 — Persistent-Board Responsive Workspace & UX Improvements

### Phase 2.1 — Mobile Persistent Board, Independent Scroll & Contextual Controls (`P1`)
- **2.1.1** — **Persistent Resizable/Compact Mobile Board & Independently Scrollable Workspace** *(Medium, Max 3h — Completed)*
  - **Objective:** Refactor `_buildMobileLayout` so the chessboard, clocks, and compact EvalBar remain pinned at the top while the feature tabs & workspace scroll independently below, with a drag-handle/compact-toggle to resize board height cleanly without losing game state, clocks, or tab scroll offsets.
  - **Deliverables:** Pinned/resizable mobile board header, `IndexedStack` / `PageStorageKey` tab preservation, compact top bar / quick actions, and zero overflow across `320x568`, `360x800`, and landscape viewports.
  - **Requirements:** P1 Responsive Workspace (`Section 2`).
  - **Dependencies & Affected Components:** `Stage 1`, `app/lib/src/ui/studio_shell.dart`.
  - **Acceptance Criteria:** Scrolling long feature panels (Controls, Learn, Coach, Tree) never pushes the chessboard off-screen; clocks & board resize stay live; `PageStorageKey` preserves scroll offsets across tab switches.
  - **Tests / Evidence:** Responsive golden & widget scroll tests proving board rect stays within top viewport while panel scrolls to bottom controls.
  - **Risks:** Keyboard popup clipping on small screens (mitigated via `resizeToAvoidBottomInset` & compact mode collapse).

- **2.1.2** — **Desktop/Tablet Adaptive Layout, Fullscreen Board & UX Navigation Polish** *(Medium, Max 2.5h — Completed 2026-12-03, Actual 1.2h)*
  - **Objective:** Organize feature studio launchers into clean grouped navigation cards/drawer instead of 35 ungrouped buttons, polish Tablet/Desktop split proportions, add interactive Fullscreen Board toggle alongside `Visual Clarity Mode (V)`, and verify touch targets/accessibility (`>=44dp`).
  - **Deliverables:** Grouped Workspace Hub/Navigation Drawer, Fullscreen Board mode, polished Tablet/Desktop layout proportions, updated responsive tests.
  - **Requirements:** P1 Responsive Workspace (`Section 2`).
  - **Dependencies & Affected Components:** `2.1.1`, `app/lib/src/ui/studio_shell.dart`.
  - **Acceptance Criteria:** All existing features accessible in <=2 taps with board visible; Fullscreen & Clarity (`V`) restore previous layout state cleanly.
  - **Tests / Evidence:** Multi-breakpoint layout & navigation tests (`360dp`, `768dp`, `1366dp`) + QA review.
  - **Risks:** Breaking existing widget test `ValueKey` selectors (mitigated by preserving all existing keys!).

---

## Stage 3 — Verified Chess Core, State Integrity & Regression Corrections

### Phase 3.1 — Chess Core, FFI/WASM Parity & State Integrity Audit
- **3.1.1** — **Deep Chess Integrity, Edge-Case Regression & ≥95% Workspace Coverage Audit** *(Medium, Max 3h — Completed 2026-12-03, Actual 1.0h)*
  - **Objective:** Re-verify every invariant across `crates/chess_core`, `studio_ffi`, and `GameSessionController` after Stages 1–2 changes (FIDE rules, pawn/EP/underpromotion, FEN/PGN roundtrips, property fuzzing, stale-epoch races, WASM parity) and verify ≥95% critical coverage.
  - **Deliverables:** Rebuilt `studio_ffi` native + WASM binaries, expanded property/edge-case tests if gaps exist, zero Dart-side rule leakage check, `pawn-movement-verifier` + `qa-reviewer` sign-off.
  - **Requirements:** Section 1, 3, 4.
  - **Dependencies & Affected Components:** `Stage 2`, `crates/chess_core/*`, `crates/studio_ffi/*`, `app/lib/src/state/*`.
  - **Acceptance Criteria:** `cargo test --workspace`, release `perft`, `cargo llvm-cov -p chess_core` (`>=95%`), and Flutter bridge tests 100% green.
  - **Tests / Evidence:** Verified `cargo llvm-cov`, release `perft`, and dual specialist sign-offs.
  - **Risks:** FFI JSON schema drift on new `AppThemeMode` / engine DTO fields (mitigated by Rust↔Dart schema roundtrip tests).

---

## Stage 4 — Complete Board, Rendering, Animation & Accessibility Verification

### Phase 4.1 — Board Canvas, Animation Determinism & WCAG AA+ Verification
- **4.1.1** — **Transition Delta Rendering, Accessibility Semantics & Visual Golden Audit** *(Medium, Max 2.5h — Completed 2026-12-03, Actual 0.7h)*
  - **Objective:** Verify normal/capture/EP/castling/promotion delta animations, rapid-input interruption safety, preview layer isolation, Visual Clarity Mode, Keyboard Arrow+Enter navigation, screen-reader announcements, and WCAG contrast across all 8 presets + Light/Dark/System shells.
  - **Deliverables:** Updated golden baselines where intentional Stage 1/2 chrome changed + zero unintentional pixel drift across board rendering.
  - **Requirements:** Section 3, 4.
  - **Dependencies & Affected Components:** `Stage 3`, `app/lib/src/board/*`, `app/test/*`.
  - **Acceptance Criteria:** `0` ghost pieces on mid-animation interrupts; all 8 presets >=4.5:1 text & >=3.0:1 piece contrast; goldens 100% pass on Windows + CI Linux.
  - **Tests / Evidence:** `board_canvas_test.dart`, `board_interaction_test.dart`, `accessibility_theme_studio_test.dart`, `qa-reviewer`.
  - **Risks:** Golden drift across OS runners (mitigated cleanly via `flutter_test_config.dart`).

---

## Stage 5 — Engine, Analysis, X-Ray, Coach, Variations & Gameplay

### Phase 5.1 — Analysis Honesty, Tactical X-Ray & Variation Integrity Audit
- **5.1.1** — **Live Engine Analysis, X-Ray, Coach & GM Workflow End-to-End Verification** *(Medium, Max 2.5h — Completed 2026-12-03, Actual 0.8h)*
  - **Objective:** Verify Multi-PV lines, EvalBar, configurable arrow layers, null-move threat, legal Position Editor, X-Ray motifs/SEE, grounded Coach/LLM prompt honesty, 5-step GM workflow, What-If preview isolation, and Variation Tree + Time Machine under live/offline engine states.
  - **Deliverables:** Any regression fixes uncovered during live Stockfish/offline sweeps + integration test hardening.
  - **Requirements:** Section 3, 4.
  - **Dependencies & Affected Components:** `Stage 4`, `crates/analysis_core/*`, `app/lib/src/analysis/*`, `app/lib/src/coach/*`.
  - **Acceptance Criteria:** Zero fabricated scores; stale epochs discarded cleanly; What-If never mutates session history.
  - **Tests / Evidence:** `analysis_mode_test.dart`, `xray_heatmap_test.dart`, `coach_panel_test.dart`, `variation_time_machine_test.dart`.
  - **Risks:** Async race conditions on fast scrubbing + engine restart (explicitly tested with epoch-churn tests).

### Phase 5.2 — Calibrated Engine Gameplay & Post-Game Review Verification
- **5.2.1** — **Full Clock/Pre-Move/Takeback/Resign & Post-Game Review Pipeline Audit** *(Small, Max 1.5h — Completed 2026-12-03, Actual 0.7h)*
  - **Objective:** Verify Play Mode (`White`/`Black`, `Skill Level`/`UCI_Elo`, Multi-PV playing styles, clocks, takebacks, resign, pre-moves) and 1-click Post-Game Review accuracy/blunder/DNA walkthrough end-to-end against real Stockfish protocol flows.
  - **Deliverables:** Verified game-to-review transitions and clock pause guarantees across engine disconnects.
  - **Requirements:** Section 3, 4.
  - **Dependencies & Affected Components:** `5.1.1`, `app/lib/src/play/*`, `app/lib/src/review/*`.
  - **Acceptance Criteria:** Clocks never run illegally; pre-moves validate strictly on live turn via `chess_core`; terminal checkmate/draw scores 100% accurate.
  - **Tests / Evidence:** `play_mode_test.dart`, `post_game_review_test.dart`.
  - **Risks:** Engine thinking on already-terminated board (guarded by terminal status & epoch checks).

---

## Stage 6 — Curriculum, Lessons, Labs & Adaptive Learning

### Phase 6.1 — Curriculum, Interactive Exercises, Visualization Labs & FSRS Verification
- **6.1.1** — **28-Module Curriculum, Atlas DAG, Blindfold/Memory Labs & FSRS Pipeline Verification** *(Medium, Max 2h — Completed 2026-12-03, Actual 0.8h)*
  - **Objective:** Verify all 28 curriculum JSON modules compile cleanly via `chess_core`, progressive hints/diagnostics/checkpoints, Notation & Concept DAG unlocking, Visualization/Blindfold/Knight-Hop/Memory labs, and FSRS v4.5 + Mistake DNA adaptive queue persistence.
  - **Deliverables:** Verified adaptive & curriculum persistence integration (including real SQLite reload after rating FSRS cards).
  - **Requirements:** Section 3, 4.
  - **Dependencies & Affected Components:** `Stage 5`, `crates/study_core/*`, `assets/curriculum/*`, `app/lib/src/curriculum/*`, `app/lib/src/labs/*`, `app/lib/src/adaptive/*`.
  - **Acceptance Criteria:** All 28 modules strictly legal; FSRS intervals and SQLite records survive restart cleanly.
  - **Tests / Evidence:** `curriculum_tests.rs`, `curriculum_lesson_player_test.dart`, `visualization_labs_test.dart`, `adaptive_fsrs_dna_test.dart`.
  - **Risks:** Curriculum annotations leaking illegal moves (prevented by Rust `compile_curriculum_module` validation).

---

## Stage 7 — Grandmaster Games Studio

### Phase 7.1 — Curated Multi-Era Master Library & Authoritative Study Engine (`study_core` + `studio_ffi`)
- **7.1.1** — **Curated Multi-Era Classics Catalog, Rich Annotations, Concept Filters & Provenance Schema** *(Large, Max 4h — Completed 2026-12-03, Actual 0.8h)*
  - **Objective:** Expand `crates/study_core/src/master_games.rs` into a rich, curated multi-era Grandmaster catalog (Romantic, Classical, Hypermodern, Soviet School, Modern Computational; >= 15–20 verified historical classics) with authentic PGNs, full metadata/source attribution, key concept tags (`fork`, `pin`, `endgame`, `prophylaxis`, `minority_attack`, `exchange_sacrifice`, etc.), structured move explanations, candidate prediction targets, progressive hints, and verified FIDE move steps.
  - **Deliverables:** Extended Rust `MasterGameEntry` / catalog, FFI/WASM JSON filters & concept query APIs, SQLite persistence schema (`gm_game_progress`, `gm_game_bookmarks`, `gm_game_notes`, offline downloaded game packs).
  - **Requirements:** Section 3 (Grandmaster Games Studio).
  - **Dependencies & Affected Components:** `Stage 6`, `crates/study_core/src/master_games.rs`, `crates/studio_ffi/*`, `app/lib/src/storage/studio_database.dart`.
  - **Acceptance Criteria:** 100% of curated games & hints validate cleanly via `chess_core::parse_pgn`; clear copyright/historical public-domain attribution on every game.
  - **Tests / Evidence:** Rust validation tests across every game + SQLite persistence tests for bookmarks/notes/progress/offline packs.
  - **Risks:** Subtle PGN typo in historical annotations (mitigated by strict `parse_pgn` build-time test across all entries).

### Phase 7.2 — Interactive Grandmaster Games Studio UI
- **7.2.1** — **Searchable Browser, Concept Filters, Bookmarks, Notes & Offline Pack Manager** *(Medium, Max 3h — Completed 2026-12-03, Actual 0.7h)*
  - **Objective:** Build full-featured searchable **Grandmaster Games Studio** workspace with era/player/opening/concept filtering, bookmarking, completion progress tracking, personal game notes, and offline library pack downloads/storage management.
  - **Deliverables:** Upgraded `MasterGamesController`, `MasterGamesStudioPanel` (browser, filters, progress badges, bookmark & note editor, offline toggle).
  - **Requirements:** Section 3 (Grandmaster Games Studio).
  - **Dependencies & Affected Components:** `7.1.1`, `app/lib/src/openings/master_games*`, `app/lib/src/ui/studio_shell.dart`.
  - **Acceptance Criteria:** Filters, bookmarks, notes, and completion progress persist cleanly in SQLite and sync backup JSON.
  - **Tests / Evidence:** Widget & persistence integration tests.
  - **Risks:** UI clutter on mobile portrait (mitigated by persistent board + clean tabbed detail sheet).

- **7.2.2** — **Interactive Move Playback, Guess-the-Move Predictions, Hints, Variations, Engine Compare & What-If** *(Large, Max 4h — Completed 2026-12-03, Actual 0.8h)*
  - **Objective:** Connect GM Studio playback to live board deltas with step/auto-play, interactive **Prediction / Guess-the-Move** mode (score user intuition against GM moves with progressive hints), exploration of annotated side variations, live Stockfish comparison (`What-If` branch without mutating game record), and tablebase lookup for <=7-piece endings.
  - **Deliverables:** Prediction challenge engine, interactive annotation/variation tree integration, Engine Compare & What-If bridge in GM Studio.
  - **Requirements:** Section 3 (Grandmaster Games Studio).
  - **Dependencies & Affected Components:** `7.2.1`, `app/lib/src/openings/master_games*`, `app/lib/src/engine/*`, `app/lib/src/state/*`.
  - **Acceptance Criteria:** Every ply reflects authoritative `chess_core` FEN & deltas; What-If leaves original game intact; Engine Compare degrades honestly if Stockfish is disconnected.
  - **Tests / Evidence:** End-to-end widget + FFI prediction/variation/What-If tests + QA sign-off.
  - **Risks:** Mixed preview vs mainline state corruption (strictly isolated via `previewMoves` / separate controller epoch).

---

## Stage 8 — Chess Game-to-Video Studio

### Phase 8.1 — Video Pipeline Architecture, Frame Determinism & Licensing Audit
- **8.1.1** — **ADR & Authoritative Frame-by-Ply Renderer (`chess_core` + Offscreen Bounded-Memory Vector Rasterizer)** *(Large, Max 4.5h — Completed 2026-12-03, Actual 0.9h)*
  - **Objective:** Evaluate MP4 encoding backends per `LICENSES.md`/`ADR-0002` (GPL-free LGPL/MIT/platform native MediaCodec/AVFoundation/MediaFoundation vs WebCodecs/`mp4-muxer` vs optional external LGPL/CLI FFmpeg binary with explicit user attribution/licensing guard — **never** linking GPL x264 statically into app binary!) via `ADR-0008`, and build deterministic bounded-memory RGBA frame rendering for **every individual ply** (White and Black moves, highlights, arrows, move notation, player/event banner, theme, transitions).
  - **Deliverables:** `ADR-0008-game-to-video-encoding.md`, `VideoRenderPlan` / ply timeline generator backed by `chess_core`, bounded-memory offscreen `dart:ui` `PictureRecorder` frame rasterizer, unit tests proving 1-ply == 1 authoritative board frame + highlight/arrow parity.
  - **Requirements:** Section 3 (Chess Game-to-Video Studio) & Section 4 (GPL Audit).
  - **Dependencies & Affected Components:** `Stage 7`, `docs/adr/`, `LICENSES.md`, `crates/study_core/*`, `app/lib/src/video/*`.
  - **Acceptance Criteria:** Zero missing plies (initial + every White & Black ply rendered accurately via `chess_core`); peak memory bounded to sliding single-frame buffer (no full-video RGBA array in RAM!); strict GPL safety verified by `security-licensing-auditor`.
  - **Tests / Evidence:** Frame-per-ply parity test across castling/EP/promotion games + memory-bound check + security/license review.
  - **Risks:** Linking GPL `libx264` or high RAM consumption on 100+ move games at 1080p (mitigated by streaming pipe / platform hardware encoders & 1-frame buffer recycling).

### Phase 8.2 — Streaming MP4 Encoding, Audio/Captions & Cross-Platform Export
- **8.2.1** — **Streaming Hardware/Software MP4 Encoder, Narration/Audio Sync, Preview & Cancellation** *(Large, Max 5.5h — ✅ Complete)*
  - **Objective:** Implement streaming frame-by-frame video encoding with configurable resolution (`720p` / `1080p`), format (`16:9` landscape / `9:16` portrait / `1:1` square), move speed/hold duration, move audio cues / optional caption/narration track, hardware-accelerated platform encoders with software fallback (or clean honest status when codec binary missing on constrained hosts), live progress, cancellation, frame caching, and temp-file cleanup.
  - **Deliverables:** Streaming encoder adapter ([`video_encoder.dart`](./app/lib/src/video/video_encoder.dart), [`video_mp4_writer.dart`](./app/lib/src/video/video_mp4_writer.dart), [`video_file_sink_native.dart`](./app/lib/src/video/video_file_sink_native.dart)), audio/SFX PCM & SRT/WebVTT sync track ([`video_audio_track.dart`](./app/lib/src/video/video_audio_track.dart)), preview player/scrubber & export controller ([`video_export_controller.dart`](./app/lib/src/video/video_export_controller.dart)), deterministic cleanup on cancel/error.
  - **Requirements:** Section 3 (Chess Game-to-Video Studio).
  - **Dependencies & Affected Components:** `8.1.1`, `app/lib/src/video/*`, `app/lib/src/audio/*`.
  - **Acceptance Criteria:** Exported MP4 contains valid `ftyp`/`moov`/`mdat` atoms (`O(moov)` inspected on disk), exact expected frame count & duration parity (`total_frames == sum(ply_frames)`), synced `'sowt'` little-endian audio track, clean cancellation without orphan `.mp4`/`.part` temp files.
  - **Tests / Evidence:** `app/test/video_encoder_test.dart` (`6` tests) + `96/96` Flutter suite, `flutter analyze` (`0` issues), `flutter build web --release`, `81` Rust tests + `cargo deny check`, dual `security-licensing-auditor` (`5e43cd3b`) + `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`.
  - **Risks:** Platform codec divergence (mitigated by `ADR-0008` capability probe + honest built-in GPL-free ISO-BMFF Baseline `avc1` fallback + strict `encoder_unavailable` provenance reporting).

- **8.2.2** — **Game-to-Video Studio UI, PGN Upload/Paste, Batch Conversion & Export/Share** *(Medium, Max 3h — ✅ Complete)*
  - **Objective:** Build the user-facing **Chess Game-to-Video Studio** UI inside `StudioShell` supporting library pick (from GM Studio / Saved PGNs / Current Session), PGN paste/file import with `chess_core` validation, batch queue conversion, theme/arrow/overlay customization, live storyboard preview, cancel/progress bar, legal source attribution footer, and file save/download/share.
  - **Deliverables:** [`GameToVideoStudioPanel`](./app/lib/src/video/game_to_video_studio_panel.dart), batch controller & multi-game splitter ([`video_export_controller.dart`](./app/lib/src/video/video_export_controller.dart)), cross-platform save/share/download integration ([`video_file_sink_native.dart`](./app/lib/src/video/video_file_sink_native.dart), [`video_file_sink_stub.dart`](./app/lib/src/video/video_file_sink_stub.dart)), [`StudioShell`](./app/lib/src/ui/studio_shell.dart) Workspace Hub + live board preview wiring, updated [`USER_GUIDE.md`](./USER_GUIDE.md).
  - **Requirements:** Section 3 (Chess Game-to-Video Studio).
  - **Dependencies & Affected Components:** `8.2.1`, `app/lib/src/video/*`, `app/lib/src/ui/studio_shell.dart`.
  - **Acceptance Criteria:** Works completely offline for local PGNs; preserves legal source attribution; passes widget + batch export tests & QA review.
  - **Tests / Evidence:** [`video_studio_ui_test.dart`](./app/test/video_studio_ui_test.dart) (`2` E2E widget & batch tests), `98/98` Flutter suite, `flutter analyze` (`0` issues), `flutter build web --release`, `81` Rust tests + `cargo deny check`, and dual `security-licensing-auditor` (`5e43cd3b`) + `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`.
  - **Risks:** Long batch blocking UI isolate (mitigated by cooperative cancellation and per-ply/per-game frame scheduling yields).

---

## Stage 9 — Advanced Learning, GM Preparation & Approved Enhancements

### Phase 9.1 — Repertoire, Opponent Prep, Endgames & Onboarding Enhancements
- **9.1.1** — **Interactive First-Run Onboarding, Opening/Endgame Drill Depth & Opponent Prep Integration Audit** *(Medium, Max 3h — ✅ Complete)*
  - **Objective:** Evaluate and integrate high-value improvements (first-run Skill-Level & Theme/Engine onboarding wizard, unified PGN Prep -> Repertoire -> FSRS drill pipeline, endgame tablebase study link, blunder-pattern review deck), verifying value/cost/risk before adding scope.
  - **Deliverables:** Lightweight dismissible 3-step [`OnboardingWizardCard`](./app/lib/src/onboarding/onboarding_wizard_card.dart) (persisted in SQLite `app_settings` via [`StudioDatabase`](./app/lib/src/storage/studio_database.dart)), unified Prep -> Repertoire & Prep -> FSRS drill export in [`PrepNotebookPanel`](./app/lib/src/openings/prep_notebook_panel.dart) & [`AdaptiveTrainingController`](./app/lib/src/adaptive/adaptive_training_controller.dart) (plus automatic `review:ply_*` blunder drill cards in `ingestPostGameReview`).
  - **Requirements:** Section 3 (Further enhancements).
  - **Dependencies & Affected Components:** `Stage 8`, `app/lib/src/openings/*`, `app/lib/src/adaptive/*`, `app/lib/src/onboarding/*`, `app/lib/src/ui/studio_shell.dart`.
  - **Acceptance Criteria:** Zero bloat; new users guided cleanly in `<= 3` steps inline without obscuring returning workflows or tests; persisted dismissal survives cold restart.
  - **Tests / Evidence:** [`onboarding_prep_fsrs_test.dart`](./app/test/onboarding_prep_fsrs_test.dart) (`2` E2E widget & SQLite restart tests), `100/100` Flutter suite, `flutter analyze` (`0`), `flutter build web --release`, `81` Rust tests + `cargo deny check`, `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`.
  - **Risks:** Annoying returning users or failing existing tests (mitigated cleanly by inline first-run banner `database != null && !state.completed` + explicit Workspace Hub launch).

---

## Stage 10 — Offline, Sync, Cross-Platform & Performance Optimization

### Phase 10.1 — SQLite Reliability, Sync & NFR-01 Frame-Budget Verification
- **10.1.1** — **Cross-Platform SQLite Persistence, Conflict-Safe Sync & Performance Optimization** *(Medium, Max 2.5h)* — **✅ Complete** *(0.7h actual; dual-approved by `security-licensing-auditor` & `qa-reviewer`)*
  - **Objective:** Audit `StudioDatabase` across all tables (including GM Studio bookmarks/notes/progress and Video settings), test multi-device LWW sync roundtrips, profile frame build/raster & FFI timings under rapid drag/animation/video workloads (`< 16.67 ms` 60Hz, `< 8.33 ms` 120Hz, `< 1 ms` core tx).
  - **Deliverables:** Idempotent non-destructive `schemaVersion => 2` DB migration (`_migrateV1ToV2()` adding `updated_at_epoch_ms` on `study_notes`/`custom_repertoires`, `video_export_presets`, v2 indexes) preserving all existing user data; backward-compatible onboarding & video settings sync DTOs + `loadFullPayload()` effective LWW timestamp (`max(base, onboarding, video)`); Rust `studio_ffi.dll` & `studio_ffi.wasm` rebuilt.
  - **Requirements:** Section 3, 4.
  - **Dependencies & Affected Components:** `Stage 9`, `crates/study_core/src/storage.rs`, `app/lib/src/storage/*`, `app/lib/src/performance/*`.
  - **Acceptance Criteria:** Non-destructive DB upgrade `v1 -> v2`; zero sync data loss; NFR-01 frame budget verified.
  - **Tests / Evidence:** `cargo test --workspace` (`81` active tests passing + `1` ignored deep Perft, incl. `storage_sync_bundle_integrity_validation_and_conflict_merge_work`), `cargo deny check`, `cargo audit` (`0` vulnerabilities), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`102/102` passing incl. `storage_sync_test.dart` `3/3` & `performance_frame_budget_test.dart` `4/4`), `flutter build web --release`.
  - **Risks:** Breaking existing user SQLite DBs on upgrade (mitigated via `_hasTableColumn` + `IF NOT EXISTS` + raw `PRAGMA user_version = 1` upgrade test in `storage_sync_test.dart`).

---

## Stage 11 — Security, Licensing, Full QA & Release Verification

### Phase 11.1 — Security, Dependency/GPL Audit & Full Coverage Gate
- **11.1.1** — **Adversarial Fuzzing, Dependency/GPL Audit & ≥95% Coverage Certification** *(Medium, Max 2.5h)* — **✅ Complete** *(0.6h actual; tri-approved by `security-licensing-auditor`, `pawn-movement-verifier`, and `qa-reviewer`)*
  - **Objective:** Re-run full `cargo llvm-cov` (`>=95%` critical core), Flutter LCOV, `cargo deny check`, `cargo audit`, secret/keystore hygiene, GPL boundary checks across Stockfish & Video encoder additions, untrusted PGN/FEN/FFI fuzzing, and obtain independent specialist sign-offs.
  - **Deliverables:** [`docs/audit/SUBPHASE_11_1_AUDIT_REPORT.md`](./docs/audit/SUBPHASE_11_1_AUDIT_REPORT.md) + Stage 6–10 C-ABI adversarial fuzz & boundary suite [`ffi_exports_stage6_to_10_c_abi_roundtrips_and_adversarial_fuzz`](./crates/studio_ffi/src/lib.rs#L962-L1150).
  - **Requirements:** Section 4.
  - **Dependencies & Affected Components:** `Stage 10`, `deny.toml`, `LICENSES.md`, `.github/workflows/ci.yml`.
  - **Acceptance Criteria:** `0` RustSec advisories, `0` GPL library leaks, `chess_core` >=95%, `0` analyzer/Clippy warnings.
  - **Tests / Evidence:** `cargo deny check` (`ok`), `cargo audit` (`1,597` advisories, `0` CVEs across `16` crates, `59` Dart pkgs), `0` tracked secrets/keystores, `cargo llvm-cov -p chess_core --summary-only` (`97.54%` lines / `97.87%` fns / `95.65%` regions), Flutter LCOV (`14,453/16,434` = `87.95%`), `82` active Rust tests + release deep Perft (`33.81s`), `102/102` Flutter + Web release build, and tri-specialist approvals.
  - **Risks:** New Video/Android dependency introducing GPL/CVE exposure (mitigated & verified: zero `shakmaty`/`chessground`/`python-chess`/`dartchess`/`x264`/`ffmpeg` leaks and isolated clean-room Video encoder + out-of-process Stockfish).

### Phase 11.2 — Cross-Platform Release Artifacts, Real Artifact Testing & Final Sync
- **11.2.1** — **Multi-Platform CI/CD Verification, Real Artifact Smoke Checks, Provenance & Final Docs** *(Large, Max 3.5h)* — **✅ Complete** *(0.7h actual; `qa-reviewer` `PASS / APPROVED`)*
  - **Objective:** Verify clean GitHub Actions builds across **Web/PWA, Android (`.apk`/`.aab`), Windows, Linux, macOS, and iOS (`UNSIGNED`)**, test built local Web & Android/host artifacts genuinely (never skipping real artifact smoke tests), update `BUILD_AND_RELEASE.md`, `USER_GUIDE.md`, `CODEBASE_MAP.md`, `PROJECT_WALKTHROUGH.md`, `README.md`, `STATUS_REGISTER.md`, and generate final `RELEASE_PROVENANCE`.
  - **Deliverables:** Validated 6-platform workflows (`.github/workflows/ci.yml`, `release.yml`), locally built release artifacts (`studio_ffi.dll`, `libstudio_ffi.a`, `studio_ffi.wasm`, `app/build/web/` with `36/36` `SHA256SUMS.txt`), [`docs/release/RELEASE_PROVENANCE_v0.1.0.md`](./docs/release/RELEASE_PROVENANCE_v0.1.0.md), and synchronized final docs (`BUILD_AND_RELEASE.md`, `USER_GUIDE.md`, `CODEBASE_MAP.md`, `docs/PROJECT_WALKTHROUGH.md`, `README.md`, `STATUS_REGISTER.md`).
  - **Requirements:** Section 4, 10.
  - **Dependencies & Affected Components:** `11.1.1`, `.github/workflows/*`, `docs/*`, root `*.md`.
  - **Acceptance Criteria:** Every deliverable implemented, tested, reviewed, and documented cleanly with zero unverified claims.
  - **Tests / Evidence:** Full post-build suites (`cargo fmt`, strict `clippy`, `82` active Rust tests + release deep Perft `33.81s`, `cargo deny check`, `flutter analyze` `0` issues, `102/102` Flutter tests against rebuilt `studio_ffi.dll`), live HTTP bundle (`200` + `00 61 73 6D`) + Node WASM execution (`123` exports: `create_session`, `1. e4`, `build_video_render_plan` `7` plies / `282` frames, `destroy_session`), `36/36` Web SHA-256 verification, and `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`.
  - **Risks:** Host runner vs target OS toolchains (honestly documented: Chrome `DevToolsActivePort` and local Visual Studio C++ / Android `cmdline-tools` absent on this Windows host; native `.exe`/`.apk`/`.aab`/Linux/macOS/iOS release builds stay automated via GitHub CI runners).


---

## Stage 12 — Post-Release User Remediation, Video & AI Fixes, 32+ Themes & Guided Academy

### Phase 12.1 — Critical Runtime Fixes (`Web DB`, `Computer Play`, `MP4 Video & Playback`)
- **12.1.1** — **Web Persistence (`sql.js` Fix), GM Games Studio Recovery & Built-In Computer Sparring** *(Large, Max 3.5h)* — `COMPLETE`
  - **Objective:** Fix Web `StudioDatabase` crash (`Could not access the sql.js javascript library`) breaking GM Studio (`0 Shown`) & persistence on Flutter Web; add deterministic Rust-backed Built-In Adaptive Computer Sparring (`analysis_core` + `studio_ffi` + `PlayModeController`, explicitly labeled non-Stockfish) so Play vs Computer responds immediately out of the box even offline without external Stockfish WASM; clean up overlapping board tooltip overlays.
  - **Deliverables:** Pure-Dart Web persistence store + resilient `MasterGamesController`, `crates/analysis_core/src/sparring.rs` + FFI/WASM `select_sparring_move`, updated `PlayModeController`/`PlayPanelWidget`, rebuilt `.dll` & `.wasm`.
  - **Acceptance Criteria:** GM Classics loads all 18 games & persists bookmarks/notes/progress cleanly on Web; `1. d4` in Play gets an immediate legal computer reply & active clock; zero `sql.js` crash; `cargo test`, `flutter test`, `cargo deny`.
- **12.1.2** — **Decodable H.264 CAVLC MP4 Encoder, Web CanvasKit Rasterizer Fix & Video Playback Controls** *(Large, Max 3.5h)* — `COMPLETE`
  - **Objective:** Fix blank/crimson exported `.mp4` videos (`VideoFrameRasterizer` cross-platform rasterization + fix `dart2js` unsigned chroma `>>` bug + universally decodable H.264 Baseline CAVLC MP4 frames); add Rewind/Pause/Play/Forward/Step/Speed (`0.25x`–`2x`)/Loop + rich live move annotation cards.
  - **Acceptance Criteria:** Exported `.mp4` renders crisp visible chessboard, pieces, arrows & annotations in real decoders; all storyboard playback & speed controls verified.

### Phase 12.2 — Board Visual Customization (`32+ Themes` & Rich Piece Styles)
- **12.2.1** — **32+ WCAG-Audited Board Themes, Extra Vector Piece Styles & Instant Visual Theme Picker** *(Medium, Max 2.5h)* — `COMPLETE`
  - **Objective:** Expand `BoardThemeRegistry` from `8` to `32+` categorized WCAG 2.1 AA+ board themes + extra vector piece styles + 1-click searchable visual theme picker.
  - **Delivered:** `36` categorized `BoardThemePreset`s across `BoardThemeCategory`, `4` pure-Flutter `VectorPieceStyle` sets (`classicStaunton`, `minimalGeometric`, `modernNeo`, `tournamentClub`), searchable `BoardThemePicker` with miniature 2×2 board swatches & category filters, plus top-bar `quick_theme_picker_button` (`quick_theme_picker_dialog`), verified (`flutter analyze` `0` issues, `108/108` Flutter tests, `flutter build web --release`, `cargo deny`/`cargo audit` clean, `security-licensing-auditor` + `qa-reviewer` `APPROVED`).

### Phase 12.3 — Guided Beginner-to-GM Academy & Low-Click UX Overhaul
- **12.3.1** — **Structured Beginner-to-GM Learning Paths, AI Coaching Recommendations, Game Simulations & Intuitive UX** *(Large, Max 3.5h)* — `COMPLETE`
  - **Objective:** Deliver a unified Beginner → Intermediate → Club → Master → Grandmaster learning hub with visual explanations, historic GM analysis, AI coaching recommendations, puzzles & game simulations, and 1-click top-bar/quick-nav UX reducing clicks across all core features.
  - **Delivered:** `AcademyStage` 5-stage path (`learning_path_models.dart`), `academy_learning_path_card` & stage/simulation/GM cross-links (`lesson_player_widget.dart`), Visual Coach diagnosis arrows + quick candidate chips + Study Plan recommendations (`coach_panel_widget.dart`), 4 FIDE-verified Guided Practice Simulations (`play_panel_widget.dart`), and pinned 1-click `quick_launch_bar` (`studio_shell.dart`); verified (`flutter analyze` `0` issues, `110/110` Flutter tests, `flutter build web --release`, `cargo deny check` clean, `security-licensing-auditor` + `qa-reviewer` `APPROVED`).



---

## Stages 13–17 — Post-Stage 12 Evolution Plan (`v0.2.0`)

### Stage 13 — UX/UI Excellence, Layout & Visual Clarity
- **13.1.1** — **Desktop Layout & Navigation Consolidation** *(Medium, Max 2.5h)* — `COMPLETE`
  - **Delivered:** Eliminated wide-desktop dead space (`ConstrainedBox(maxWidth: 1680)`, proportional `420–640px` `desktop_inspector_container` + snug `24px` gutter), consolidated 3-row duplicate nav (`quick_launch_bar` + duplicate `Play`/`Learn`/`Coach` tabs) into unified `primary_nav_bar` (`_buildUnifiedPrimaryNavItems`), fixed AppBar right-edge clipping (`flip_board_button`) and `GM Classics` label truncation; verified across `1280×720`, `1920×1080`, `768×1024`, `360×800`, `flutter analyze` (`0`), `114/114` Flutter tests + refreshed shell goldens, `flutter build web --release`, and `qa-reviewer` (`APPROVED`).
- **13.1.2** — **Academy & Coach Visual Declutter** *(Medium, Max 2.0h)* — `COMPLETE`
  - **Delivered:** Removed `schema v...` developer leak (`lesson_player_widget.dart`), replaced truncating Tier 7–9 `ChoiceChip`s with wrapping multi-line `_buildModuleSelectorPill` cards (`softWrap: true`), elevated full-width `Explain Position` hero CTA above segmented mode/focus strips, and moved secondary provider/LLM config into `_buildProviderSettingsDrawer` (`coach_panel_widget.dart`); verified `flutter analyze` (`0`), `114/114` Flutter tests + refreshed `lesson_player_guided_demo.png`, `flutter build web --release`, and `qa-reviewer` (`APPROVED`).
- **13.2.1** — **SAN Candidate Ranking & Auto-Clear Overlays** *(Medium, Max 2.5h)* — `COMPLETE`
  - **Delivered:** Canonical FIDE `san` via `chess_core::format_san` on `LegalMoveDto` + `analysis_core::coach::rank_candidate_moves` C-ABI/WASM exports (`studio_ffi_rank_candidate_moves`/`studio_wasm_rank_candidate_moves`) prioritizing genuine Multi-PV lines & chess heuristics (`e4`, `d4`, `Nf3`, `b8=Q+`), pure-SAN chips/dropdown in `coach_panel_widget.dart` (zero `P:a2->a3`/`PAWN a2 -> a3`), immediate `_coachArrows` clearing on FEN/epoch change in `studio_shell.dart`, `PieceKindDto.fromWire` short/long promo fix, and `serde_json` `1.0.157` advisory update; verified `cargo fmt`/`clippy`/`test` (`88` passed + `1` ignored Perft), `cargo deny`/`audit`, rebuilt `.dll`/`.wasm`, `flutter analyze` (`0`), `116/116` Flutter tests, `flutter build web --release`, and `security-licensing-auditor` + `qa-reviewer` (`APPROVED`).
- **13.2.2** — **Multi-Monitor & Resizable Split-Pane Support** *(Large, Max 3.0h)* — `COMPLETE`
  - **Delivered:** Smooth draggable `_buildVerticalSplitDivider` across Desktop (`[0.28, 0.58]`) and Tablet (`[0.32, 0.56]`) with double-tap reset, `detach_workspace_button` & `workspace_layout_menu_button` (`LayoutBuilder` `>=600px` gated), floating draggable/resizable/minimizable `_buildDetachedWorkspaceLayout`, `StudioWindowRole.boardOnly`/`inspectorOnly` multi-monitor companion browser window popout + `BroadcastChannel` live FEN sync (`workspace_window_*.dart`, `wasm_bridge.js`), and `Esc` exit shortcut (`ChessBoardView` passive `Escape` bubbling); verified `flutter analyze` (`0`), `121/121` Flutter tests (incl. `split_pane_multimonitor_test.dart` & refreshed shell goldens), `flutter build web --release`, Rust `fmt`/`clippy`/`cargo deny` ok, and `qa-reviewer` (`APPROVED`).

### Stage 14 — Live Web Engine & Personalized AI Coaching
- **14.1.1** — **Zero-Config Stockfish WASM for Web** *(Large, Max 3.5h)* — `COMPLETE`
  - **Delivered:** Bundled isolated `stockfish@19.0.2` (`stockfish-19-lite.{js,wasm}` & `stockfish-19-lite-single.{js,wasm}` + `Copying.txt` & SHA-256 `NOTICE.txt` under `app/web/stockfish/`, synced `LICENSES.md`), added browser COOP/COEP + `SharedArrayBuffer` probe (`wasm_bridge.js`, `web_engine_capabilities.dart`), automatic multi-thread → single-thread fallback in `engine_service_web.dart` & `stockfish_worker.js`, zero-config Web auto-connect + `750ms` Web search budget in `studio_shell.dart`, and Rust/Flutter tests (`uci_protocol_tests.rs`, `engine_manager_test.dart`); verified `cargo fmt`/`clippy`/`test` (`89` passed + `1` ignored Perft), `cargo deny`/`audit`, `flutter analyze` (`0`), `122/122` Flutter tests, `flutter build web --release`, and `security-licensing-auditor` + `qa-reviewer` (`APPROVED`).
- **14.2.1** — **4-Persona AI Coach System (`Beginner`, `Tactical`, `Strategic`, `Grandmaster`)** *(Large, Max 3.5h)* — `COMPLETE`
  - **Delivered:** Implemented Rust `CoachPersona` (`Beginner`, `Tactical`, `Strategic`, `Grandmaster`) and `CoachVisualArrow` synthesis in `analysis_core::coach` + `studio_ffi` (emitting genuine `"best"`/`"candidate"`/`"alternative"` arrows strictly from UCI Multi-PVs and `"instructional"`/`"threat"`/`"defense"` arrows offline, plus `build_llm_coach_prompt_for_persona`), wired `CoachPersonaDto` / `CoachVisualArrowDto` across Dart bridges and `OptionalLlmCoachAdapter`, and added `coach_persona_selector`, `coach_persona_badge`, arrow chips, and direct `onArrowsChanged` board arrow projection in `coach_panel_widget.dart`; verified `cargo fmt`/`clippy`/`test` (`90` active + `1` ignored Perft), `cargo deny check`, rebuilt `.dll`/`.wasm`, `flutter analyze` (`0`), `123/123` Flutter tests, `flutter build web --release`, and `security-licensing-auditor` + `qa-reviewer` (`APPROVED`).
- **14.2.2** — **Deep-Linked Study Plans & Weakness Routing** *(Medium, Max 2.0h)* — `COMPLETE`
  - **Delivered:** Added `LessonRecommendationTarget` and canonical `AcademyStage.resolveForMotif` in `learning_path_models.dart` (`forTopicTag` delegates directly without rule duplication), expanded Coach Study Plan weakness/motif routing (`onOpenRecommendedLesson: ValueChanged<String>?`, `Mistake DNA Plan` / `Study: <Lesson>` labeling, plus `coach_arrow_chip_*` layer key fix in `coach_panel_widget.dart`), wired `_openAcademyTab(moduleId: moduleId)` in `studio_shell.dart`, and fixed `LessonPlayerWidget.initState()` to jump directly to `widget.requestedModuleId` on fresh Academy mount (`lesson_player_widget.dart`); verified `flutter analyze` (`0`), `126/126` Flutter tests (3 new routing/E2E tests in `academy_ux_overhaul_test.dart`), `flutter build web --release`, `cargo fmt`/`deny` ok, and `qa-reviewer` (`APPROVED`).

### Stage 15 — Mastery Certifications, Timed Tactics & Tech Debt Closure
- **15.1.1** — **Mastery Certification Engine (`crates/study_core`, `curriculum/`)** *(Large, Max 3.5h)* — `COMPLETE`
  - **Delivered:** Implemented authoritative 6-tier `study_core::certification` (`Beginner`, `Intermediate`, `Advanced`, `Expert`, `Master`, `Grandmaster`) with pass thresholds (`75%..90%`), hint caps (`3..0`), compiled exam pools from `builtin_curriculum_modules()`, FNV-1a64 digests, and sanitized SVG/Markdown certificate generation; exposed C-ABI/WASM endpoints (`studio_ffi`/`wasm_bridge.js`), SQLite & `WebStoreBackend` persistence, `CertificationPanel` (`Certificates` sub-mode in `LessonPlayerWidget`), and SVG/printable-HTML export (`certificate_exporter*.dart`); verified `cargo fmt`/`clippy`/`test` (`92` active + `1` ignored Perft), `cargo deny`/`audit`, rebuilt `.dll`/`.wasm`, `flutter analyze` (`0`), `129/129` Flutter tests, `flutter build web --release`, and `security-licensing-auditor` + `qa-reviewer` (`APPROVED`).
- **15.1.2** — **Timed Tactical Modes (Puzzle Rush / Survival)** *(Large, Max 3.0h)* — `COMPLETE`
  - **Delivered:** Implemented `study_core::tactics_rush` (`Rush3m` `180s`, `Rush5m` `300s`, `Survival` 3 strikes) compiling sorted challenges from `builtin_curriculum_modules()`, grading & ingesting attempts into FSRS v4.5 cards, `StudyTelemetryEvent`s, Mistake DNA, and queue priority; exposed C-ABI/WASM endpoints, `AdaptiveTrainingController.ingestTimedTacticalRun`, `TimedTacticalPanel` (`Puzzle Rush / Survival` tab), and `StudioShell._adaptivePresentation` live board routing (plus `15.1.1` HTML escaping & exercise disposal polish); verified `cargo fmt`/`clippy`/`test` (`94` active + `1` ignored Perft), `cargo deny`/`audit`, rebuilt `.dll`/`.wasm`, `flutter analyze` (`0`), `132/132` Flutter tests (`timed_tactical_modes_test.dart`), `flutter build web --release`, and `security-licensing-auditor` + `qa-reviewer` (`APPROVED`).
- **15.2.1** — **Video Studio & Theme Debt Closure** *(Medium, Max 2.0h)* — `COMPLETE`

### Stage 16 — Antigravity IDE Multi-Agent Configuration
- **16.1.1** — **Multi-Agent Workspace Setup** *(Medium, Max 2.0h)* — `COMPLETE`
  - **Delivered:** Configured authoritative `.antigravity/` suite (`workspace.json`, `contracts/engineering-contract.md`, `11` specialist agent profiles under `.antigravity/agents/`, `4` skills under `.antigravity/skills/` registered cleanly via `.agents/skills.json`, and `3` multi-agent workflows under `.antigravity/workflows/`), synchronized `AGENTS.md` and `AGENT_GUIDELINES.md`, and added automated config + file-path verification in `app/test/antigravity_workspace_config_test.dart`; verified `cargo fmt`/`deny` ok, `flutter analyze` (`0` issues), `135/135` Flutter tests passing, `flutter build web --release`, and independent `qa-reviewer` (`APPROVED`).

### Stage 17 — Production CI/CD, Manual Target Matrix & Release Sign-Off
- **17.1.1** — **GitHub Actions Manual Platform Matrix** *(Medium, Max 2.0h)* — `COMPLETE`
  - **Delivered:** Upgraded `.github/workflows/ci.yml` and `.github/workflows/release.yml` for manual `workflow_dispatch` across `all` or any single target (`windows`, `linux`, `macos`, `android`, `ios`, `web`) with `arch` (`auto`/`x64`/`arm64`), `version_override` regex hardening, `env:`-bound steps, least-privilege `permissions: contents: read`, `prepare-release-metadata` (`BUILD_VERSION.json` + `CHANGELOG_GENERATED.md`), `packaging/windows/chess_mastery_studio.iss` + versioned platform archives/APKs/checksums, and separated `chess-mastery-studio-web-*` release packages; synced `BUILD_AND_RELEASE.md` and added `app/test/github_workflows_validation_test.dart`; verified `cargo fmt`/`deny` ok, `flutter analyze` (`0`), `136/136` Flutter tests passing, `flutter build web --release`, and `security-licensing-auditor` + `qa-reviewer` (`APPROVED`).
- **17.1.2** — **`v0.2.0` Release Provenance & Full Sign-Off** *(Medium, Max 2.0h)* — `COMPLETE`
  - **Delivered:** Bumped studio versions to `0.2.0` (`Cargo.toml`, `crates/chess_core/src/lib.rs` `0.2.0-stage17`, `app/pubspec.yaml` `0.2.0+2`), synchronized `BUILD_AND_RELEASE.md`, rebuilt fresh `v0.2.0` native DLL (`studio_ffi.dll`), staticlib (`libstudio_ffi.a`), `wasm32` (`studio_ffi.wasm`), and Web/PWA release bundle (`0.2.0+2`), generated `SHA256SUMS.txt` (`9/9` tracked assets matched) and `app/build/web/SHA256SUMS.txt` (`42/42` matched, `0` mismatches), authored `docs/release/RELEASE_PROVENANCE_v0.2.0.md`, verified HTTP `200` serving + Node `studio_ffi.wasm` execution (`134` exports / `68` `studio_wasm_*`), release Perft (`33.71s`), `94` active Rust tests, `cargo deny check`, `cargo audit` (`0` CVEs), `flutter analyze` (`0`), `136/136` Flutter tests passing, and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.

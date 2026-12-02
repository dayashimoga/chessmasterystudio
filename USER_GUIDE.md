# User Guide — Chess Mastery Studio (`USER_GUIDE.md`)

**Document Status:** Release v0.1.0 (Stage 12 Complete)  

---

## Current Build Status (Release v0.1.0 — All Stages 0–12 Complete)

> **Honest Status Notice:** All planned core modules (`Stages 0–12`) are implemented, tested, and security/QA audited across the Rust core (`chess_core`, `analysis_core`, `study_core`, `engine_uci`, `studio_ffi`) and Flutter workspace (`app/`). Stockfish analysis and calibrated opponents require either connecting a local Stockfish binary (Desktop/Android) or WebWorker binary (Web); when no engine binary is connected, analysis panels honestly display **Engine Unavailable** / **Structural Facts Only** and never fabricate evaluations. Unsigned desktop/iOS CI builds are clearly labeled until production signing secrets are added.

---

## Workspace Capabilities & Navigation

1. **Interactive Vector Chessboard & Accessibility:**
   - Pure-Flutter crisp 2D vector canvas (`Classic Staunton` and `Minimal Geometric`), smooth `CommittedTransition` piece animations, pre-move queueing, inline promotion picker, keyboard play (`Arrow` keys + `Enter`/`Space` with spoken screen-reader announcements), `Visual Clarity Mode` (`V`), and optional `Matrix4` 2.5D perspective mode (`Performance & 3D` panel).
2. **Learning Mode & Study Atlas:**
   - Verified 10-tier mastery curriculum with guided demonstrations (with explicit `instructional_illustration` overlays), interactive progressive-hint exercises, notation encyclopedia, and concept dependency graph.
3. **Analysis Mode, X-Ray Heatmaps & Think Like a GM:**
   - Connect Stockfish for Multi-PV candidate lines, WDL evaluation bar, threat visualization, and configurable arrow layers.
   - Inspect deterministic attack/defense heatmaps, SEE risk overlays, pins/forks/skewers, pawn structure, isolated `What-If` exploration, full variation branching & `Time Machine`, and grounded AI Coach / 5-step GM workflow explanations.
4. **Playing Mode & Post-Game Review:**
   - Play against calibrated Stockfish presets (`Adaptive` / `Solid` / `Aggressive` / `Tactical`) with chess clocks and pre-moves, then launch 1-click Post-Game Review accuracy analysis (or honest offline move-fact summary) and critical-moment walkthroughs.
5. **Visualization, Blindfold & Memory Labs:**
   - Practice Blindfold board mode, Square Color & Knight Hop mental calculation drills, and Position Memory reconstruction graded via `chess_core`.
6. **Openings, Master Games & Opponent Prep Notebook:**
   - Import custom opening PGNs, detect Zobrist transpositions, drill repertoire deviations, browse annotated Classics with honest local/verified Syzygy tablebase inspection, scout multi-game opponent PGN dossiers, verify deep calculation trees, and record FEN/PGN-validated study notes.
7. **Adaptive Training, Offline SQLite Sync, Theme Studio & Performance:**
   - Review FSRS v4.5 due drills & Mistake DNA analytics, export/import checksum-authenticated backup JSON or sync to an optional HTTPS/localhost server, customize WCAG AA+ board themes with Okabe-Ito colorblind-safe overlays, and monitor `NFR-01` 60Hz/120Hz frame budgets and Rust FFI latencies.

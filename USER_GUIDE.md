# User Guide — Chess Mastery Studio (`USER_GUIDE.md`)

**Document Status:** Release `v0.1.0` — All Stages `0–11` Integrated (`v0.1.0` Final Release Verification)  

---

## Current Build Status (Stages `0–11` Integrated)

> **Honest Status Notice:** Rust core modules (`chess_core`, `analysis_core`, `study_core`, `engine_uci`, `studio_ffi`) and the Flutter workspace (`app/`) implement interactive Board/Theme/Audio studios, GM Classics Study Studio (`Stage 7`), offline GPL-free Game-to-Video MP4 Studio (`Stage 8`), interactive Onboarding & Prep→Repertoire→FSRS pipeline (`Stage 9`), cross-platform SQLite `v1→v2` LWW persistence (`Stage 10`), and certified Stage 11 security/licensing/coverage & release provenance. Stockfish analysis and calibrated opponents require connecting a local Stockfish binary (Desktop/Android) or WebWorker binary (Web); when no engine binary is connected, analysis panels honestly display **Engine Unavailable** / **Structural Facts Only** and never fabricate evaluations. Unsigned desktop/iOS CI builds are clearly labeled until production signing secrets are added.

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
8. **Grandmaster Games Studio (`Stage 7`), Video Studio (`Stage 8`) & Guided Onboarding (`Stage 9–10`):**
   - **GM Studio:** Search `18` curated classics across `5` chess eras (`Romantic` through `Modern Computational`), filter by tactical motif/concept, step through delta-animated moves, Guess-the-Move predictions with 3-tier hints, PGN side variations, isolated `What-If` exploration, and offline-honest Stockfish comparisons backed by SQLite bookmarks/notes/packs.
   - **Game-to-Video Studio (`Workspace Hub -> Game-to-Video Studio`):** Import games directly from the active board session, the curated GM Classics catalog, pasted single/multi-game PGNs, or local `.pgn` files (all validated by `chess_core::parse_pgn`), customize `16:9` / `9:16` / `1:1` and `720p` / `1080p` formats, audio (`wood_thud` / `muted`), arrows, annotations, and legal attribution banners, scrub/play live storyboard frames on the board, and stream GPL-free MP4 exports (with `.srt` / `.vtt` captions) singly or via the multi-game batch queue with mid-export cancellation & save/download sharing.
   - **Onboarding Wizard & Cross-Platform Persistence (`Stages 9–10`):** Complete or skip the interactive 3-step `OnboardingWizardCard` (tailored skill tier persisted across SQLite `app_settings` + LWW sync, re-openable anytime from Workspace Hub), convert Opponent Prep dossiers directly into custom Opening Repertoires (`→ Repertoire`) or adaptive FSRS review cards (`→ FSRS Drill` / `Export All -> FSRS Drills`), and back up all study/onboarding/video settings seamlessly across `schemaVersion 2` upgrades.

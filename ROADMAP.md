# Development Roadmap — Chess Mastery Studio

**Execution Rule:** Strictly execute **one subphase at a time**, complete implementation + tests + visual verification + docs, and **stop for explicit user approval** before beginning the next subphase.

**Complexity Timebox Scale:**
- **Small (S):** 30–45 min active work
- **Medium (M):** 60–90 min active work
- **Large (L):** 90–150 min active work (split further if exceeded)

---

## Stage 0 — Product Requirements, Architecture, Curriculum, Agents, Repository & CI/CD

### Phase 0.1 — Foundation, Specs, Governance & CI/CD
- **Subphase 0.1** *(Completed)* — **Environment Baseline, Requirements, Core Architecture, ADRs & Tracking Foundation**
  - *Dependencies:* None
  - *Timebox:* Medium (90 min)
  - *Deliverables:* Environment report, `git init`, `.gitignore`, `.gitattributes`, `REQUIREMENTS.md`, `ARCHITECTURE.md`, `docs/adr/ADR-0001..0005`, `ROADMAP.md`, `TODO.md`, `CHANGELOG.md`, `README.md`.
  - *Acceptance Criteria:* Toolchain baseline verified; architecture & licensing decisions documented; full Stage 0–12 roadmap decomposed; append-only logs initialized.
- **Subphase 0.2** *(Completed)* — **Domain Specifications (Chess Rules, Engine, Curriculum & UI/UX)**
  - *Dependencies:* Subphase 0.1 approved
  - *Timebox:* Medium (90 min)
  - *Deliverables:* `CHESS_RULES.md`, `ENGINE_INTEGRATION.md`, `CURRICULUM.md`, `UI_UX_GUIDELINES.md`.
  - *Acceptance Criteria:* All FIDE rules, edge cases, Perft targets, UCI state machine/epoch contract, 10-tier curriculum taxonomy, and minimal clutter-free UX specs complete.
- **Subphase 0.3** *(Completed)* — **Engineering Governance, Security, Testing, License Inventory & Antigravity Setup**
  - *Dependencies:* Subphase 0.2 approved
  - *Timebox:* Medium (90 min)
  - *Deliverables:* `ENGINEERING_CONTRACT.md`, `AGENT_GUIDELINES.md`, `SECURITY.md`, `TESTING.md`, `LICENSES.md`, `.agents/` project rules, specialist subagent definitions, and project skills.
  - *Acceptance Criteria:* All specialist roles, QA independence gates, security/license policies, and Antigravity workspace customizations configured and validated.
- **Subphase 0.4** *(Completed)* — **Repository Scaffolding, Developer Docs & GitHub Actions CI/CD**
  - *Dependencies:* Subphase 0.3 approved
  - *Timebox:* Large (120 min)
  - *Deliverables:* Rust Cargo workspace skeleton (`crates/*`), Flutter app skeleton (`app/`), `BUILD_AND_RELEASE.md`, `CONTRIBUTING.md`, `CODEBASE_MAP.md`, `ONBOARDING.md`, `USER_GUIDE.md` (v0.1), `.github/workflows/` (test-before-build, matrix builds for Android/Windows/Linux/macOS/iOS/Web, manual dispatch per platform/arch/profile, standalone artifacts, checksums).
  - *Acceptance Criteria:* `cargo test` and `flutter test` pass locally on skeleton; Flutter Web smoke build compiles; CI YAML validated; GitHub remote setup instructions/verification documented.

---

## Stage 1 — Authoritative Chess Core, Legal Movement, Special Rules, History & FEN/PGN/SAN

### Phase 1.1 — Bitboard Representation & Piece Movement
- **Subphase 1.1** *(Completed)* — **Board State, Bitboards, Zobrist Hashing & Stable Piece IDs**
  - *Dependencies:* Stage 0 complete
  - *Timebox:* Medium (90 min)
  - *Acceptance Criteria:* Bitboard primitives, Zobrist key generation, deterministic piece identity tracking across moves/undo.
- **Subphase 1.2** *(Completed)* — **Dedicated Pawn Mechanics Module & Exhaustive Pawn Tests**
  - *Dependencies:* Subphase 1.1
  - *Timebox:* Medium (90 min)
  - *Acceptance Criteria:* Single push, home-rank double push, blocked push, diagonal capture, promotion (Q/R/B/N), en passant capture & horizontal pin edge case; 100% branch coverage on pawn logic.
- **Subphase 1.3** *(Completed)* — **Sliding/Leaping Pieces, Castling, King Safety & Legal Move Generation**
  - *Dependencies:* Subphase 1.2
  - *Timebox:* Large (120 min)
  - *Acceptance Criteria:* Complete legal move generation (pins, double check, check evasions, castling through/out of check); **Perft** exact match on initial position (depth 1–6) and KiwiPete/Perft edge-case suite.

### Phase 1.2 — Transactions, FIDE Draws, History & Notation
- **Subphase 1.4** *(Completed)* — **Transaction Move Pipeline (`MoveTransition`), Undo/Redo & Variation Tree**
  - *Dependencies:* Subphase 1.3
  - *Timebox:* Medium (90 min)
  - *Acceptance Criteria:* Exact piece deltas (`Moved`, `Captured`, `EnPassantCapture`, `CastlingRook`, `Promoted`), monotonic epochs, deterministic undo/redo & branching variations, isolated `preview_moves` API, property-based fuzz tests.
- **Subphase 1.5** *(Completed)* — **FIDE Endings, Draw Rules, FEN, SAN & PGN Parser/Serializer**
  - *Dependencies:* Subphase 1.4
  - *Timebox:* Large (120 min)
  - *Acceptance Criteria:* Checkmate, stalemate, 3-fold/5-fold repetition, 50-move/75-move, insufficient material; full FEN/SAN/PGN round-trip tests; bounded untrusted-PGN DoS tests; independent QA sign-off on `chess_core`.

---

## Stage 2 — Premium Board Rendering, Pieces, Input, Animations, Themes & Responsive UX

### Phase 2.1 — FFI Bridge & Pure-Flutter Vector Board Renderer
- **Subphase 2.1** *(Completed)* — **Typed C-ABI / WASM Bridge (`ADR-0006`) & App State/Epoch Coordinator**
  - *Dependencies:* Stage 1 complete
  - *Timebox:* Medium (90 min)
  - *Acceptance Criteria:* Typed Dart↔Rust bindings working on native & Web WASM; zero chess rules in Dart; unit tests verifying epoch rejection & preview isolation.
- **Subphase 2.2** *(Completed)* — **Custom Vector Pieces, Board Canvas, Themes & Accessibility Palettes**
  - *Dependencies:* Subphase 2.1
  - *Timebox:* Large (120 min)
  - *Acceptance Criteria:* Crisp 2D vector pieces, Classic/Wooden/Marble/Minimal/Dark/Light/High-Contrast/Colorblind-safe themes, coordinates, board flip, responsive scaling across mobile/tablet/desktop.
- **Subphase 2.3** *(Completed)* — **Transaction-Synced Animations, Input Modes, Audio & Visual Clarity Mode**
  - *Dependencies:* Subphase 2.2
  - *Timebox:* Large (120 min)
  - *Acceptance Criteria:* Drag/drop, click/tap, keyboard cursor/move entry, promotion picker, castling/EP/capture exact delta animations, interruption/fast-complete tests, Visual Clarity Mode, sound themes, screen reader semantics, golden/widget visual verification.

---

## Stage 3 — Stockfish/UCI, Evaluation, Candidate Moves, Arrows, Threats & Variation Trees

### Phase 3.1 — Engine Lifecycle & UCI Protocol
- **Subphase 3.1** *(Completed)* — **`engine_uci` Crate (Desktop/Android Subprocess & Web WASM Worker)**
  - *Dependencies:* Stage 2 complete
  - *Timebox:* Large (120 min)
  - *Acceptance Criteria:* Genuine Stockfish UCI handshake, Multi-PV parsing, epoch-tagged search cancellation (`stop` + discard stale), graceful offline/missing-binary handling.
- **Subphase 3.2** *(Completed)* — **Analysis Mode UI: Eval Bar, Multi-PV Lines, Arrows & Threats**
  - *Dependencies:* Subphase 3.1
  - *Timebox:* Medium (90 min)
  - *Acceptance Criteria:* Configurable arrow layers (best, candidate, alternative, threat, defense), finite-depth honesty badges, live evaluation bar, position editor with legality enforcement.

### Phase 3.2 — Positional/Tactical Detectors & Variation Explorer
- **Subphase 3.3** *(Completed)* — **`analysis_core` Structural Detectors & Board Heatmaps/X-Ray**
  - *Dependencies:* Subphase 3.2
  - *Timebox:* Large (120 min)
  - *Acceptance Criteria:* Attack/defense maps, mobility/influence/vulnerability overlays, hanging pieces, pins/forks/skewers/discovered attacks, pawn structure, king safety, Position X-Ray, material exchange consequence panel.
- **Subphase 3.4** *(Completed)* — **Interactive Variation Tree, What-If Layer & Position Time Machine**
  - *Dependencies:* Subphase 3.3
  - *Timebox:* Medium (90 min)
  - *Acceptance Criteria:* Branching/collapsing/annotating variation tree, isolated What-If exploration, before/after comparison, slow-motion replay.

---

## Stage 4 — Curriculum Infrastructure, Lessons, Guided Board, Exercises, Hints & Mastery Tracking

- **Subphase 4.1** *(Completed)* — **Versioned Curriculum Schema, Lesson Player & Guided Board Annotations** (M, 90 min)
- **Subphase 4.2** *(Completed)* — **Interactive Exercise Engine, Progressive Hints & Mastery Checkpoints** (M, 90 min)
- **Subphase 4.3** *(Completed)* — **Visual Notation Explorer, Chess Encyclopedia & Concept Dependency Graph** (M, 90 min)

---

## Stage 5 — Complete Beginner-to-Intermediate Curriculum

- **Subphase 5.1** *(Completed)* — **Tier 1–2 Content: Board, Piece Movement, Rules, Checkmates & Special Moves** (M, 90 min)
- **Subphase 5.2** *(Completed)* — **Tier 3–4 Content: Opening Principles, Core Tactics & Pattern Recognition** (L, 120 min)
- **Subphase 5.3** *(Completed)* — **Tier 5–6 Content: Fundamental Strategy, Basic Calculation & Essential Endgames** (L, 120 min)

---

## Stage 6 — Advanced Tactics, Calculation, Positional Strategy, Defense & Endgames

- **Subphase 6.1** *(Completed)* — **Advanced Tactical Combinations & Pawn-Break / Quiet-Move / Forced-Move Trainers** (L, 120 min)
- **Subphase 6.2** *(Completed)* — **Positional Mastery: Weak Squares, Outposts, Imbalances & Prophylaxis** (L, 120 min)
- **Subphase 6.3** *(Completed)* — **Defensive-Resource Trainer & Complex Endgames (Rook, Minor Piece, Queen)** (L, 120 min)

---

## Stage 7 — AI Coaching, Explanations, Mistake Diagnosis & GM Thinking

- **Subphase 7.1** *(Completed)* — **Pluggable Coach Adapter & Offline Engine-Grounded Explainer** (M, 90 min)
- **Subphase 7.2** *(Completed)* — **Optional LLM Integration, Mistake Diagnosis & Candidate-Move Reasoning** (M, 90 min)
- **Subphase 7.3** *(Completed)* — **Think-Like-a-GM Structured Workflow Mode** (M, 90 min)

---

## Stage 8 — AI Opponents, Gameplay, Post-Game Analysis & Training Laboratories

- **Subphase 8.1** *(Completed)* — **Playing Mode: Engine Opponents, Difficulty/Styles, Clocks & Pre-Move** (L, 120 min)
- **Subphase 8.2** *(Completed)* — **Post-Game Review, Move Classification & Critical Moment Walkthrough** (M, 90 min)
- **Subphase 8.3** *(Completed)* — **Visualization, Blindfold Chess & Chess Memory Trainer Labs** (M, 90 min)

---

## Stage 9 — Master Games, Advanced Openings, Deep Calculation & Grandmaster-Level Study

- **Subphase 9.1** *(Completed)* — **Opening Repertoire Manager, Opening Tree & Deviation Trainer** (L, 120 min)
- **Subphase 9.2** *(Completed)* — **Master Game Explorer, Annotated Classics & Endgame Tablebase Lookup** (M, 90 min)
- **Subphase 9.3** *(Completed)* — **Opponent PGN Preparation Studio, Deep Calculation & Personal Study Notebook** (L, 120 min)

---

## Stage 10 — Adaptive Intelligence, Weakness Detection, Spaced Repetition & Personalized Learning

- **Subphase 10.1** *(Completed)* — **`study_core` Spaced Repetition Scheduler (FSRS) & Mistake DNA Profiler** (M, 90 min)
- **Subphase 10.2** *(Completed)* — **Adaptive Training Queue, Weakness Detection & Progress Analytics Dashboard** (M, 90 min)

---

## Stage 11 — Offline Operation, Synchronization, Accessibility, Customization & Performance

- **Subphase 11.1** *(Completed)* — **Local-First SQLite (`drift`) Hardening, Backup/Export & Optional Self-Hostable Sync** (L, 120 min)
- **Subphase 11.2** *(Completed)* — **Full Accessibility Audit (Keyboard/Screen Reader/Contrast) & Theme Customization Studio** (M, 90 min)
- **Subphase 11.3** *(Completed)* — **Performance Profiling, Frame-Budget Optimization & Optional 3D Board Evaluation** (M, 90 min)

---

## Stage 12 — Full QA, Chess/Visual/Security Audits, Platform Builds, Release & Documentation

- **Subphase 12.1** *(Completed)* — **Independent Chess Core, Engine Honesty & Visual Regression Audit (≥95% Coverage Gate)** (L, 120 min)
- **Subphase 12.2** *(Completed)* — **Security, Untrusted PGN Fuzzing & Full Dependency/GPL License Audit** (M, 90 min)
- **Subphase 12.3** *(Completed)* — **Cross-Platform Release Builds (Android/Windows/Linux/macOS/iOS/Web), Provenance & Final Docs** (L, 120 min)

# Product Requirements — Chess Mastery Studio

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.1)  
**Last Updated:** 2026-12-02  

---

## 1. Product Vision & Scope

**Chess Mastery Studio** is a premium, minimal, visually rich, interactive, AI-assisted, cross-platform chess education platform designed to guide learners from absolute beginner (board setup and piece movement) through intermediate, advanced, expert, and grandmaster-level study and tournament preparation.

It is a **complete guided chess mastery environment**—combining an authoritative FIDE-compliant chess core, a custom precision vector board renderer, genuine Stockfish UCI analysis, structured interactive curriculum, advanced positional/tactical visualizations, AI coaching, engine-powered opponents, adaptive spaced repetition, and local-first study management.

---

## 2. Target Platforms & Observed Environment Baseline

### 2.1 Target Platforms
- **Mobile:** Android (APK/AAB), iOS (IPA; signed when credentials permit, simulator/unsigned clearly labeled)
- **Desktop:** Windows (standalone + installer), Linux (AppImage/DEB/portable), macOS (APP/DMG)
- **Web:** Web / Progressive Web App (PWA)

### 2.2 Observed Development Environment Baseline (2026-12-02)
- **Workspace:** `H:\chessmasterystudio` (initialized on `main`)
- **Available Locally:**
  - Git `2.56.0.windows.2`
  - Rust `1.99.1` & Cargo `1.99.1` (targets: `x86_64-pc-windows-gnullvm`, `wasm32-unknown-unknown`)
  - Flutter `3.38.4` (stable) & Dart `3.10.3` (Web/Chrome target active)
  - Node.js `v25.8.2`
- **Not Installed Locally (Requires CI Runners or Local Tooling Setup):**
  - `gh` (GitHub CLI)
  - Visual Studio Desktop C++ workload (required for local Windows desktop Flutter builds)
  - Android SDK `cmdline-tools` (required for local Android builds)
  - `cmake`, `ninja`, `stockfish`, `python`
- **Implication:** Core Rust tests (`cargo test`), Flutter unit/widget tests (`flutter test`), and Flutter Web builds can be executed and verified locally immediately; native desktop/mobile binary builds will execute on OS-specific GitHub-hosted CI runners unless local SDKs are installed later.

---

## 3. Non-Negotiable Chess Correctness Requirements

| ID | Requirement | Verification Criteria |
|----|-------------|-----------------------|
| **CR-01** | **Single Authoritative Rules Engine:** Exactly one authoritative chess rules/state engine in Rust (`chess_core`). UI, coach, and curriculum layers never duplicate move legality or rule logic. | Codebase audit confirms zero move-legality logic in Dart/UI; all state transitions originate from `chess_core`. |
| **CR-02** | **Complete FIDE Rules:** Support all piece movements, pawn single/double advances, diagonal captures, blocked paths, en passant, kingside/queenside castling (including check/through-check/attacked-square constraints), pawn promotion (Q/R/B/N), check, checkmate, stalemate, 3-fold/5-fold repetition, 50-move/75-move rule, insufficient material, and draw claims. | 100% pass on Perft reference positions (depth 1–6+), dedicated pawn/castling/EP/promotion/pin suites, and property-based tests. |
| **CR-03** | **Transaction-Based Move Pipeline:** Every move follows `validate -> compute complete transition -> commit authoritative state -> animate exact committed transition`. Rendering never invents or alters moves. | Integration tests verify state/animation parity under normal moves, captures, castling, en passant, and promotion. |
| **CR-04** | **Deterministic History & Undo/Redo:** Exact FEN, PGN, SAN, move history, deterministic undo/redo, branching variation tree, and full position restoration. | Round-trip FEN/PGN/SAN tests and randomized undo/redo fuzzing match original hashes 100%. |
| **CR-05** | **Concurrency & Interruption Safety:** Rapid user input, mid-animation interruption, cancellation, and late/out-of-order engine responses are handled safely via monotonic state epochs. | Stress tests with rapid move spam + concurrent async engine results never corrupt state or desync board visuals. |
| **CR-06** | **Preview Layer Isolation:** Hypothetical ("What-If"), hint, and instructional preview moves use an isolated preview state and never mutate authoritative game state. | Automated tests prove preview exploration leaves authoritative FEN, history, and turn untouched. |
| **CR-07** | **Analysis Honesty:** Engine evaluations, arrows, threats, and candidate lines come from genuine Stockfish search (with explicit depth/nodes/time shown) or are explicitly labeled as static instructional illustrations. Never fabricate evaluations or playing strength. | UI audit and engine-bridge tests verify all evals trace to UCI output or static educational annotations. |

---

## 4. Functional Requirements

### FR-01: Authoritative Chess Core & Positional Analysis Primitives
- Bitboard-backed legal move generation, attack maps, pin/check/xray ray calculation, and fast Perft validation.
- Dedicated, exhaustively tested pawn mechanics module (single push, double push from home rank, blocked pushes, en passant target creation/expiration/horizontal-pin edge cases, promotion, captures).
- Full FEN parsing/serialization, SAN formatting/disambiguation/parsing, PGN parsing/exporting with variations, comments, NAGs, and headers.
- Structural/tactical detector primitives derived directly from authoritative board state (hanging pieces, pins, forks, skewers, discovered attacks, weak squares, outposts, pawn islands/isolated/doubled/passed pawns, king safety/shield, piece mobility).

### FR-02: Premium Cross-Platform Chessboard & UX
- **Three Integrated Board Experiences:** Learning Mode, Analysis Mode, Playing Mode.
- **Responsive Layout:** Adapts cleanly across mobile portrait/landscape, tablet, laptop, and desktop; supports fullscreen/expanded board focus.
- **Visual Clarity Mode:** One-action toggle (and contextual auto-hide) to conceal non-essential panels, text, and annotations so the board commands maximum attention.
- **Input Methods:** Smooth drag-and-drop, click/tap-to-move, full keyboard navigation (square cursor, algebraic entry), legal-move indicators, pre-move option in Playing mode, board flipping, adjustable animation speed (instant to slow-motion).
- **Customization:** Multiple curated themes for board, pieces (crisp 2D vector; optional 3D where feasible), background, coordinates, highlights, arrows, and sound effects—including Classic, Wooden, Marble, Minimal, Dark, Light, High-Contrast, Colorblind-safe, and custom user presets.
- **Accessibility:** Screen reader announcements (piece, coordinates, captures, checks, state changes), high-contrast & colorblind-safe overlays, complete keyboard operability.

### FR-03: Genuine Stockfish / UCI Engine & Analysis Studio
- Authentic Stockfish integration via UCI (external process on desktop/Android where supported; isolated WASM/WebWorker on Web; platform constraints explicitly documented for iOS).
- Multi-PV candidate lines, centipawn/mate evaluation bar, WDL probabilities (when supported by engine), best-move/alternative/threat/defensive arrows, and depth/time/node budgets.
- Interactive variation tree with branching, collapsing, promoting lines, NAG annotations, and side-by-side line comparison.
- Position Editor (setup any legal position, validate legality via `chess_core` before allowing play/analysis, copy/paste FEN/PGN).

### FR-04: Structured Curriculum (Beginner to Grandmaster)
- Complete, versioned curriculum covering 10 progression tiers:
  1. Board, Coordinates & Piece Movement
  2. Rules, Check, Checkmate, Stalemate & Special Moves
  3. Opening Principles & Core Structures
  4. Tactical Motifs & Combination Vision
  5. Calculation, Candidate Moves & Visualization
  6. Positional Play & Strategic Planning
  7. Essential & Advanced Endgames
  8. Opening Theory & Repertoire Construction
  9. Master Games, Classics & Defensive Mastery
  10. Grandmaster-Level Study, Deep Calculation & Tournament Preparation
- Interactive lessons, guided step-by-step demonstrations, tactical/strategic exercises, scenario drills, timed checkpoints, and mastery gates.

### FR-05: Advanced Visualization & Training Laboratories
- **Board Visualizations (all toggleable):** Best/candidate/alternative/threat/defensive arrows; legal-move dots; attacked-square maps; piece influence, control, mobility, and vulnerability heatmaps; hanging piece, pin, fork, skewer, and discovered-attack highlights; king safety, weak square, outpost, and coordination overlays; Position X-Ray; material balance & exchange consequence breakdown.
- **Interactive Exploration Tools:** What-If exploration layer, Position Time Machine (scrubbing any game), Before/After move comparison, slow-motion game replay.
- **Specialized Training Laboratories:**
  - Opening Lab (repertoire tree, spaced-repetition drill, deviation trainer)
  - Tactical & Calculation Lab (pawn-break, quiet-move, forced-move, defensive-resource trainers)
  - Endgame Lab (key theoretical endgames + optional tablebase lookup)
  - Visualization & Blindfold Lab (blindfold mode, progressive coordinate/knight-tour/memory trainers)
  - Think-Like-a-GM Mode (structured candidate-move selection, opponent resource check, blunder check before committing)
  - Master Game Explorer & Opponent PGN Preparation Studio
  - Personal Study Notebook & Mistake DNA profiler

### FR-06: AI Chess Coach (Pluggable)
- Provider-agnostic coach interface: works **offline** via deterministic rule/engine-grounded explanation templates and optionally integrates with user-configured LLM APIs.
- Grounding rule: The AI coach **receives** authoritative `chess_core` facts (legal moves, hanging pieces, motifs, pawn structure) and Stockfish PV/eval deltas; it **never** acts as a rules engine or invents unverified move sequences.
- Capabilities: contextual move explanations, progressive multi-tier hints (nudge → concept → candidate region → solution), mistake diagnosis ("why this fails"), candidate-move comparison, and personalized study recommendations.

### FR-07: Playing Mode & Post-Game Review
- Play against genuine engine-powered opponents with configurable strength (Elo/skill presets), time controls (bullet, blitz, rapid, classical, untimed), and playing-style profiles (e.g., solid, tactical, endgame-focused via book/multi-PV selection).
- Automated post-game review: classification of moves (best, excellent, inaccuracy, mistake, blunder, missed win/defense), accuracy summary, critical moment walkthrough, and Mistake DNA recording.

### FR-08: Adaptive Learning, Spaced Repetition & Analytics
- Track learner accuracy, solve speed, hint reliance, and motif/phase error patterns ("Mistake DNA").
- Spaced repetition (FSRS/SM-2 style scheduler in `study_core`) for opening lines, tactical patterns, and endgame positions.
- Personalized daily training queue targeting detected weaknesses.

### FR-09: Local-First Persistence & Optional Sync
- SQLite local-first storage for user progress, Mistake DNA, study notebooks, repertoires, PGN libraries, and settings—fully functional offline.
- Optional self-hostable synchronization protocol (export/import encrypted/versioned sync bundles or self-hosted sync server) without mandatory cloud lock-in.

---

## 5. Non-Functional Requirements

| Category | Requirement | Target / Budget |
|----------|-------------|-----------------|
| **Testing & Coverage** | Automated unit, integration, Perft, property-based, and UI widget/golden tests | 100% pass on critical chess rules; ≥95% meaningful coverage target |
| **Performance (UI)** | Smooth 60fps+ piece dragging and transition animations across platforms | Frame build/raster time < 16.6ms (60Hz target); zero UI jank during engine search |
| **Performance (Core)** | Move validation and state transition latency | < 1 ms per `apply_move` transaction on desktop/mobile |
| **Memory & Engine** | Bounded hash/threads for local Stockfish | Configurable hash (default 64–256 MB desktop, 16–64 MB mobile/web) |
| **Security & Robustness** | Safe parsing of untrusted PGN/FEN inputs; no arbitrary code execution; zero hardcoded secrets | Bounded PGN nesting/size limits; fuzz-tested parsers; signed releases where authorized |
| **Licensing** | Clear separation/audit of GPLv3 dependencies (Stockfish) vs permissive app/core code | Full license inventory maintained; zero unreviewed GPL contamination |

---

## 6. Subphase 0.1 Specification, Acceptance Criteria & Timebox

- **Identifier:** Stage 0 → Phase 0.1 → Subphase 0.1
- **Title:** Environment Inspection, Product Requirements, Core Architecture & Roadmap/Tracking Foundation
- **Estimated Complexity:** Medium-High (foundational architectural design & full roadmap decomposition)
- **Complexity-Based Active-Work Timebox:** **90 minutes** (maximum active work before checkpoint/re-estimation)
- **Deliverables:**
  1. Verified environment & toolchain report.
  2. Initialized Git repository (`main`) with `.gitignore` and `.gitattributes`.
  3. `REQUIREMENTS.md` (this document).
  4. `ARCHITECTURE.md` (system architecture, module boundaries, move pipeline, licensing strategy).
  5. Foundational ADRs (`docs/adr/ADR-0001` through `ADR-0005`).
  6. `ROADMAP.md` (complete Stage 0–12 breakdown with phases, subphases, dependencies, acceptance criteria, and timeboxes).
  7. Append-only `TODO.md` and `CHANGELOG.md`, plus `README.md`.
- **Acceptance Criteria:**
  - [ ] Workspace environment and installed toolchains inspected and accurately documented without assumptions.
  - [ ] Git repository initialized cleanly on `main` with appropriate ignore/line-ending rules.
  - [ ] `REQUIREMENTS.md` covers all prompt product, correctness, UX, visualization, architecture, QA, and licensing requirements.
  - [ ] `ARCHITECTURE.md` establishes clear module boundaries, FFI/WASM bridge, transaction-based move pipeline, preview isolation, and GPL compliance strategy.
  - [ ] ADRs 0001–0005 document evaluated alternatives, trade-offs, and concrete decisions.
  - [ ] `ROADMAP.md` decomposes all 13 stages (0–12) into dependency-aware, independently verifiable phases and subphases with timeboxes.
  - [ ] `TODO.md` and `CHANGELOG.md` created as append-only tracking logs with Subphase 0.1 recorded, and `README.md` provides clear navigation.
  - [ ] Work stops at Subphase 0.1 completion for explicit user approval.

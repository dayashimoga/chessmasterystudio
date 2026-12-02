# System Architecture — Chess Mastery Studio

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.1)  
**Last Updated:** 2026-12-02  

---

## 1. Architectural Principles

1. **Single Authoritative Chess Core:** All FIDE chess rules, move legality, FEN/PGN/SAN parsing, and state transitions reside exclusively in the Rust `chess_core` crate. No UI component or AI prompt may duplicate rule logic.
2. **Transaction-Based State Transitions:** Every actual move executes atomically as `validate -> compute exact transition -> commit state -> animate committed transition`. Rendering never invents or extrapolates moves.
3. **Strict Preview Layer Isolation:** Hypothetical exploration ("What-If"), hint previews, and instructional illustrations operate on cloned/ephemeral preview snapshots and never mutate authoritative game state.
4. **Epoch-Guarded Async Concurrency:** Rapid inputs, animation cancellations, and asynchronous Stockfish UCI responses are tagged with monotonic `state_epoch` / `search_id` tokens; stale engine outputs are discarded atomically.
5. **Genuine & Honest Engine Analysis:** Stockfish UCI drives all real evaluations, threats, and engine opponents. UI surfaces exact search depth/nodes/time and never implies mathematical proof from finite search.
6. **Offline-First, Modular Simplicity:** Local SQLite persistence and local chess/engine computation work completely offline. No unnecessary microservices; optional sync is a clean, self-hostable export/sync boundary.
7. **License Hygiene (GPLv3 Containment):** Permissive core/UI licensing (Apache-2.0 / MIT internal workspace) strictly isolated from GPLv3 components (Stockfish runs as a separate UCI process or isolated WASM WebWorker; GPLv3 UI/core libraries such as `chessground` and `shakmaty` are not linked into the application binary).

---

## 2. High-Level System Architecture

```mermaid
flowchart TD
    UI["Flutter Cross-Platform UI (Dart)<br/>Learning | Analysis | Playing | Visual Clarity"]
    Renderer["Custom Pure-Flutter Vector Board Renderer<br/>Canvas Pieces | Exact Transition Animator | Overlays"]
    Preview["Isolated Preview & What-If Controller<br/>Non-mutating Snapshots | Instructional Layers"]
    StateBus["App State & Epoch Coordinator<br/>Transaction Dispatcher | Cancellation | Undo/Redo"]
    Bridge["FFI / WASM Bridge (flutter_rust_bridge)<br/>Typed Zero-Copy/Compact DTOs"]

    subgraph RustWorkspace["Rust Core Workspace (Apache-2.0 / MIT)"]
        ChessCore["crates/chess_core<br/>Bitboards | FIDE Rules | Pawn Engine | FEN/PGN/SAN | Perft"]
        AnalysisCore["crates/analysis_core<br/>Attack/Defense Maps | X-Ray | Motifs | Structure Metrics"]
        StudyCore["crates/study_core<br/>SRS (FSRS/SM-2) | Mistake DNA | Curriculum Validator"]
        EngineUCI["crates/engine_uci<br/>UCI State Machine | Epoch Guard | Multi-PV | Strength Config"]
    end

    Stockfish["Stockfish Engine (GPLv3 Isolated Boundary)<br/>OS Subprocess (Desktop/Android) | WASM Worker (Web)"]
    SQLite["Local-First SQLite (Drift / sqlite3)<br/>Progress | Repertoires | Notebook | PGN Library | Settings"]
    Coach["Pluggable AI Coach Interface<br/>Offline Rule-Grounded Explainer | Optional LLM Provider"]
    Sync["Optional Self-Hostable Sync Adapter<br/>Versioned Encrypted Bundles"]

    UI --> Renderer
    UI --> Preview
    UI --> StateBus
    StateBus --> Bridge
    Preview -. read-only / ephemeral .-> Bridge
    Bridge --> ChessCore
    Bridge --> AnalysisCore
    Bridge --> StudyCore
    Bridge --> EngineUCI
    EngineUCI <-->|UCI stdin/stdout or Worker messages| Stockfish
    UI <--> SQLite
    UI <--> Coach
    Coach -. grounded facts from .-> AnalysisCore
    Coach -. grounded PV from .-> EngineUCI
    SQLite <--> Sync
```

---

## 3. Module Boundaries & Ownership

| Layer / Crate | Language | Responsibilities | Explicit Non-Responsibilities |
|---------------|----------|------------------|-------------------------------|
| `crates/chess_core` | Rust | Board representation, legal move gen, FIDE draws, dedicated pawn mechanics, transaction commits (`MoveTransition`), FEN/PGN/SAN, deterministic variation tree, Perft. | UI rendering, network calls, persistence, engine search. |
| `crates/analysis_core` | Rust | Deterministic board-derived analytics: attack/defense matrices, piece mobility, X-Ray rays, pin/fork/skewer/discovered-attack detectors, pawn structure, king safety, material exchange evaluators. | Heuristic engine search (belongs to Stockfish), LLM prose generation. |
| `crates/engine_uci` | Rust | UCI protocol parser/encoder, engine lifecycle management, Multi-PV aggregation, search cancellation, epoch filtering, strength/time-control configuration. | Chess rule validation (delegated to `chess_core`), UI arrows. |
| `crates/study_core` | Rust | Spaced repetition scheduler, Mistake DNA aggregation, curriculum checkpoint evaluation, move classification thresholds from UCI eval deltas. | Database driver I/O, UI widgets. |
| `crates/studio_ffi` | Rust | Thin `flutter_rust_bridge` API surface exposing immutable snapshots, transitions, analysis overlays, and engine streams to Dart. | Business logic duplication. |
| `app/` (Flutter) | Dart | Cross-platform UI, custom Canvas/Vector board renderer, animation state machine synchronized to `MoveTransition`, themes, audio, SQLite (`drift`), AI coach client, curriculum viewer. | Any chess move validation, FEN/PGN rule parsing, or direct Stockfish parsing. |

---

## 4. Transaction-Based Move & Animation Pipeline

```mermaid
sequenceDiagram
    participant User
    participant BoardUI as Flutter Board Renderer
    participant Coord as State & Epoch Coordinator
    participant Core as Rust chess_core
    participant Engine as Rust engine_uci / Stockfish

    User->>BoardUI: Drag/Drop or Click/Tap or Key Move (from, to, promo?)
    BoardUI->>Coord: Submit MoveIntent(epoch, from, to, promo)
    Coord->>Core: apply_move(session_id, intent)
    alt Illegal or Stale Epoch
        Core-->>Coord: Reject(Reason)
        Coord-->>BoardUI: Snap piece back / show subtle invalid feedback
    else Legal Move
        Core-->>Coord: CommittedTransition(new_epoch, move_meta, deltas, updated_snapshot, game_status)
        Coord->>BoardUI: Commit authoritative snapshot & animate exact deltas
        Note over BoardUI: Moves exact piece(s), removes captured/EP pawn,<br/>moves castling rook, or swaps promoted piece.<br/>If interrupted by new input, fast-completes visual to committed state.
        Coord->>Engine: Cancel previous search & start analysis(new_epoch, fen)
        Engine-->>Coord: SearchUpdate(epoch, depth, multi_pv)
        Coord->>Coord: Discard if update.epoch != current_epoch
        Coord-->>BoardUI: Render genuine engine evaluation & arrows
    end
```

### Key Correctness Guarantees in This Pipeline
1. **Atomic Delta Representation (`MoveTransition`):** Rust returns explicit piece deltas (`Moved { id, from, to }`, `Captured { id, square }`, `Promoted { id, square, new_kind }`, `CastlingRook { from, to }`, `EnPassantCapture { square }`, `NewEnPassantTarget`, `UpdatedStatus`). The Flutter renderer executes animations directly from these deltas—never guessing whether a move was castling or en passant.
2. **Animation Interruption Safety:** If the user initiates a new legal move or clicks Undo/Redo while an animation is mid-flight, the animation controller immediately snaps visual state to the latest committed `BoardSnapshot` before starting the next transition.
3. **Preview Isolation:** Clicking a variation preview, hovering a threat, or stepping through an AI coach hypothetical line uses a separate `PreviewBoardController` backed by `chess_core::preview_sequence(base_fen, moves)` without touching the active `GameSession`.

---

## 5. Technology & License Evaluation Summary

| Component | Evaluated Candidates | Selected Choice | License | Rationale |
|-----------|----------------------|-----------------|---------|-----------|
| **Cross-Platform UI** | Flutter, React Native, Tauri | **Flutter (3.38+)** | BSD-3-Clause | Single codebase for Mobile, Desktop, and Web; deterministic 60/120fps `CustomPainter` canvas for board precision. |
| **Chess Core** | `shakmaty` (GPL-3.0+), `chess` (BSD-3), custom Rust crate | **Custom Rust `chess_core`** | Apache-2.0 / MIT | `shakmaty` is GPL-3.0+ (infects closed/permissive distribution). Custom bitboard core gives zero GPL contagion, tailored `MoveTransition` deltas, and full auditability. |
| **Board Renderer** | `chessground` (GPL-3.0), custom Flutter Vector Canvas | **Custom Flutter Vector Renderer** | Project License (MIT/Apache-2.0) | `chessground` (Lichess Dart/TS) is GPL-3.0. Custom Flutter renderer avoids GPL contagion and natively supports X-Ray, heatmaps, and transaction-synced animations. |
| **Chess Engine** | Stockfish, Fairy-Stockfish, custom engine | **Stockfish (UCI)** | GPL-3.0 | Industry-standard GM-strength genuine analysis. Isolated via separate OS subprocess (Desktop/Android) or WebWorker WASM (Web) so the app communicates strictly at arm's length via standard UCI text protocol. *(iOS subprocess restrictions documented in ADR-0002).* |
| **FFI / Web Bridge** | Manual `dart:ffi` + `wasm_bindgen`, `flutter_rust_bridge` | **`flutter_rust_bridge` v2** | MIT | Automates safe typed bindings across native FFI and Web WASM targets. |
| **Local Persistence** | `rusqlite`, `sqflite`, `drift` (`sqlite3`) | **`drift` (`sqlite3` / WASM IndexedDB)** | MIT | First-class reactive SQL migrations across Mobile, Desktop, and Web/PWA without native `rusqlite` WASM friction. |
| **AI Coach** | Direct hardcoded LLM calls, Pluggable interface | **Pluggable Coach Adapter** | Project License | Supports offline rule-grounded explanations + optional BYO/configured LLM endpoint without locking into one vendor or leaking rules to LLM. |

---

## 6. Performance Budgets & Error Handling

### 6.1 Performance Budgets
- `chess_core::legal_moves`: `< 50 µs` per position.
- `chess_core::apply_move` (including repetition/50-move/SAN): `< 1 ms`.
- `analysis_core` full board metrics (attack maps, pins, mobility): `< 2 ms`.
- Flutter frame budget: `< 16.6 ms` (60fps baseline), `< 8.3 ms` target on 120Hz displays.
- Engine UCI throttling: UI updates debounced/coalesced at most every `50–100 ms` during fast search nodes so Flutter frame rates stay locked.

### 6.2 Error Handling Policy
- **No silent panics in Rust FFI:** All public `chess_core` / `engine_uci` APIs return structured `Result<T, StudioError>`.
- **Untrusted Input Guardrails:** PGN/FEN parsers enforce hard limits on input byte size, variation nesting depth, and move count to prevent stack overflow or OOM DoS.
- **Engine Failure Degradation:** If Stockfish binary is missing, fails healthcheck, or crashes, the app gracefully reports engine unavailability (never fabricating evaluations) and keeps all chess rules, curriculum, and offline drills 100% functional.

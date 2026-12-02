# Engineering Contract (`ENGINEERING_CONTRACT.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.3)  
**Scope:** Global rules binding on all contributors and AI agents working in `chessmasterystudio`.  

---

## 1. Non-Negotiable Engineering Invariants

1. **Zero Duplicated Chess Logic:** Only `crates/chess_core` computes legal moves, checks, draws, FEN, SAN, or PGN. Any rule logic found in Dart/Flutter, AI prompts, or curriculum loaders is a release-blocking defect.
2. **Zero Ghost / Fake / Mocked Chess Behavior:** Never fabricate evaluations, simulate move animations independently of `CommittedTransition`, or ship stub controls labeled as complete.
3. **Preview Isolation:** What-If exploration, hints, and demos must never mutate the authoritative `GameSession`.
4. **Epoch-Safe Concurrency:** Every async engine response or UI transition validates `state_epoch` before applying effects.
5. **Single Subphase Execution Gate:** Work strictly one subphase at a time within its complexity-based timebox. Do not advance without explicit user approval.
6. **Append-Only History:** `TODO.md` and `CHANGELOG.md` are strictly append-only; never rewrite or delete past entries.

---

## 2. Code Ownership & Module Boundaries

| Directory / Crate | Owner Role | Allowed Dependencies | Forbidden Dependencies |
|-------------------|------------|----------------------|------------------------|
| `crates/chess_core` | Chess Rules / Rust Core Lead | Rust `std` / pure permissive math crates | Network, filesystem I/O, UI, GPL crates (`shakmaty`) |
| `crates/analysis_core` | Visualization & Analysis Lead | `chess_core` | UI widgets, Stockfish process I/O |
| `crates/engine_uci` | Engine Analysis Lead | `chess_core`, async process/worker I/O | UI state, LLM APIs |
| `crates/study_core` | Curriculum & Adaptive Learning Lead | `chess_core` | UI widgets, SQLite driver |
| `crates/studio_ffi` | Architecture & Integration Lead | `chess_core`, `analysis_core`, `engine_uci`, `study_core`, `flutter_rust_bridge` | Direct UI logic |
| `app/lib/src/board/` | Board Rendering & Animation Lead | `studio_ffi` DTOs, Flutter `painting`/`animation` | Any chess legality calculation, GPL UI crates (`chessground`) |
| `app/lib/src/features/` | Flutter UI/UX & Domain Leads | `studio_ffi` DTOs, `drift`, `coach_client` | Direct mutation of `BoardSnapshot` outside transactions |
| `assets/curriculum/` | Curriculum & Chess Education Lead | Validated against `chess_core` schema tool | Unverified FENs or illegal move sequences |

---

## 3. Coding Standards & Quality Rules

### 3.1 Rust (`crates/*`)
- Edition 2021+, `#![forbid(unsafe_code)]` in `chess_core`, `analysis_core`, and `study_core` (only `studio_ffi` may use `flutter_rust_bridge` generated FFI glue).
- Zero `.unwrap()` or `.expect()` in production library paths; return typed `Result<T, StudioError>`.
- Every public struct, enum, trait, and function must carry concise doc comments.
- Mandatory formatting & linting: `cargo fmt --check` and `cargo clippy --all-targets -- -D warnings`.

### 3.2 Flutter / Dart (`app/`)
- Sound null safety; `flutter_lints` strict profile with zero analyzer warnings/errors (`flutter analyze`).
- Small, single-purpose widgets and controllers; no duplicated animation or theme logic.
- All user-visible strings and semantic labels kept clean and accessible.

### 3.3 Continuous Course Correction
- Reject scope creep, premature microservices, or unnecessary dependencies.
- Propose genuinely valuable improvements explicitly with benefits, cost, dependencies, and risks before adopting material architecture or scope changes.
- Keep all documentation (`CODEBASE_MAP.md`, `ROADMAP.md`, `TODO.md`, `CHANGELOG.md`, `LICENSES.md`) synchronized with actual code on disk.

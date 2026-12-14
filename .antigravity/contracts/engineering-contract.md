# Antigravity Multi-Agent Engineering Contract

This contract binds all 11 specialist agent profiles under [`.antigravity/agents/`](./../agents/) alongside [`AGENTS.md`](../../AGENTS.md), [`ENGINEERING_CONTRACT.md`](../../ENGINEERING_CONTRACT.md), and [`AGENT_GUIDELINES.md`](../../AGENT_GUIDELINES.md).

## 1. Non-Negotiable Architecture & Safety Rules

1. **Single Authoritative Chess Core (`ADR-0001`, `ADR-0003`):** All FIDE rules, move legality, castling/en-passant/promotion, threefold/50-move draws, FEN, SAN, and PGN parsing run exclusively inside `crates/chess_core`. Zero rule logic is allowed in Dart/Flutter, coach prompts, or curriculum loaders.
2. **Transaction-Only State Mutation & Delta Parity (`ADR-0003`):** Board state mutates solely via `GameSession::apply_move(MoveIntent) -> CommittedTransition` carrying a monotonic `state_epoch`. `ChessBoardView` animates only committed `PieceDelta`s. Preview/What-If exploration and lesson demos run on isolated snapshots.
3. **Engine Isolation & Analysis Honesty (`ADR-0002`, `ADR-0004`):** Stockfish (`GPL-3.0`) executes strictly out-of-process over UCI stdio (desktop/Android) or an isolated WebWorker (`app/web/stockfish/` + COOP/COEP multi-thread with automatic single-thread fallback) and is excluded from iOS builds. Engine evaluations must verify `state_epoch`; instructional demos must carry `"instructional_illustration"`.
4. **License & Dependency Hygiene (`ADR-0002`, `LICENSES.md`):** Zero GPL/AGPL crates or Dart packages in `Cargo.lock` or `app/pubspec.yaml` (`cargo deny check` must pass).
5. **Memory & Error Safety:** `#![forbid(unsafe_code)]` in `chess_core`, `analysis_core`, and `study_core`; zero `.unwrap()` / `.expect()` in production Rust paths; strict HTML/SVG/JSON escaping at all export and FFI boundaries.
6. **Lean Dual-Target Bridge (`ADR-0006`):** Every new cross-layer capability implemented in `crates/studio_ffi` must maintain matching C-ABI native and `wasm32` WASM signatures plus `app/web/wasm_bridge.js` parity.

## 2. 11-Agent Ownership Matrix

| Specialist Role | Primary Code / Docs Scope | Mandatory Reviewer Pair |
|-----------------|---------------------------|-------------------------|
| `product-architect` | `REQUIREMENTS.md`, `ARCHITECTURE.md`, `docs/adr/` | `qa` + `security` |
| `chess-engine` | `crates/chess_core`, `engine_uci`, `analysis_core` | `qa` + `security` |
| `learning-experience` | `crates/study_core`, `curriculum/`, `adaptive/`, `coach/` | `chess-engine` + `qa` |
| `ux-ui` | `UI_UX_GUIDELINES.md`, `app/lib/src/ui/`, `board_theme.dart` | `qa` + `frontend` |
| `frontend` | `app/lib/src/board/`, `analysis/`, `play/`, `review/`, `video/` | `qa` + `ux-ui` |
| `backend` | `crates/studio_ffi`, `app/lib/src/bridge/`, `storage/`, `app/web/` | `security` + `qa` |
| `devops` | `.github/workflows/`, `BUILD_AND_RELEASE.md`, `deny.toml` | `security` + `release-management` |
| `qa` | `TESTING.md`, `app/test/`, `crates/chess_core/tests/` | Independent of implementer |
| `security` | `SECURITY.md`, `LICENSES.md`, `deny.toml`, `Cargo.lock` | `devops` + `product-architect` |
| `performance` | `app/lib/src/performance/`, CPU rasterizer, Perft/frame budgets | `qa` + `frontend` |
| `release-management` | `ROADMAP.md`, `STATUS_REGISTER.md`, `TODO.md`, `CHANGELOG.md`, provenance | `security` + `devops` + `qa` |

## 3. Mandatory Verification & Subphase Gate Protocol

- Execute **strictly one subphase at a time** and keep `TODO.md` + `CHANGELOG.md` **append-only**.
- After the final edit of any subphase:
  - Rust gate (when Rust/FFI/deps touched): `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace`, `cargo deny check`, plus native DLL & `wasm32` rebuild.
  - Flutter gate: `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`100%` pass), `flutter build web --release`.
- Obtain independent `qa` sign-off (and `security` sign-off when Rust/FFI/deps/UCI/parsers/exports are modified) before closing the gate for user approval.

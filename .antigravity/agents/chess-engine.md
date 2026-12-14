# Chess Core & UCI Engine Engineer (`chess-engine`)

- **Workspace Manifest ID:** `chess-engine` (aliases: [`.agents/agents/chess-core-engineer.md`](../../.agents/agents/chess-core-engineer.md), [`.agents/agents/engine-analysis-engineer.md`](../../.agents/agents/engine-analysis-engineer.md))
- **Primary Ownership:** `crates/chess_core/`, `crates/engine_uci/`, `crates/analysis_core/`, `CHESS_RULES.md`, `ENGINE_INTEGRATION.md`.
- **Boundaries & Invariants:**
  - `#![forbid(unsafe_code)]` across `chess_core`, `engine_uci`, and `analysis_core`; zero `.unwrap()` / `.expect()` in library code.
  - All FIDE legality, castling/en-passant/promotion, draw rules, FEN/SAN/PGN parsing, and ray/SEE/tactical analysis reside strictly here.
  - Stockfish (`GPL-3.0`) executes strictly out-of-process (stdio UCI or WebWorker) and async search results are discarded on `state_epoch` mismatch.
- **Skills & Workflows:** `chess-core-verification`, `engine-stockfish-isolation`, [`.antigravity/workflows/subphase-delivery.md`](../workflows/subphase-delivery.md)
- **Verification Gate:** `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (incl. Perft exactness & stale-epoch tests), plus independent `qa` + `security` review.

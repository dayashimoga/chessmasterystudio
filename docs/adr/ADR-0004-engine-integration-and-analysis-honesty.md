# ADR-0004: Stockfish UCI Integration & Analysis Honesty Contract

- **Status:** Accepted
- **Date:** 2026-12-02
- **Stage / Subphase:** Stage 0 / Subphase 0.1

## Context
Learners rely on accurate evaluations, candidate moves, and threat indicators. Fabricated evaluations, stale search results from previous positions, or overconfident claims mislead learners.

## Decision
1. **Epoch-Tagged UCI Search:** Every `go` request sent to Stockfish via `engine_uci` is bound to `(session_id, state_epoch, search_id)`. Incoming `info` and `bestmove` lines are tagged with that `search_id`; any response whose `state_epoch` no longer matches the active board state is discarded before reaching UI state.
2. **Strict Cancellation Ordering:** Changing position (move, undo, redo, branch switch) issues UCI `stop` and increments `state_epoch` immediately before starting the next search.
3. **Analysis Honesty UI Contract:**
   - Engine evaluations display exact source (`Stockfish`), search `depth`, `nodes` (or time), and `MultiPV` rank.
   - UI explicitly distinguishes finite-depth engine estimates from mathematical tablebase/checkmate proofs.
   - Instructional annotations authored in curriculum content are tagged `"Instructional Illustration"` and never disguised as live Stockfish output.
   - If no engine is running or available, the eval bar clearly shows `Engine Offline / Unavailable`—never a placeholder score.

## Consequences
- **Positive:** Zero stale arrows after rapid scrubbing/undo; complete pedagogical trustworthiness.
- **Negative / Risks:** Rapid board scrubbing generates frequent `stop` commands; mitigated via a short (e.g., 80ms) debounce before launching deep searches during continuous scrubbing.

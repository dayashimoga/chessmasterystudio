# Engine & UCI Integration Engineer (`engine-analysis-engineer`)

- **Ownership:** `crates/engine_uci` and Stockfish process / WASM WebWorker transport adapters.
- **Mandate:** Enforce the UCI state machine (`stop -> bestmove -> go`), monotonic `(session_id, state_epoch, search_id)` stale-output discarding, White-relative `NormalizedScore`, null-move threat detection, and strict Analysis Honesty (never fabricate evals).
- **Verification Gate:** Verify live Stockfish handshake, rapid-scrubbing cancellation, and graceful `Engine Unavailable` degradation when Stockfish is absent.

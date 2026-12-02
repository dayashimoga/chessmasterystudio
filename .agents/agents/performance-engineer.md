# Performance & Profiling Engineer (`performance-engineer`)

- **Ownership:** Rust Criterion microbenchmarks, Flutter frame-budget profiling, Stockfish thread/hash resource caps.
- **Mandate:** Keep `chess_core::legal_moves` < 50 µs, `apply_move` < 1 ms, `analysis_core` < 2 ms, Flutter frame build/raster < 16.6 ms (60fps), and UI throttling smooth during high-NPS Stockfish searches.
- **Verification Gate:** Benchmark numbers measured on release builds and compared against `ARCHITECTURE.md` budgets.

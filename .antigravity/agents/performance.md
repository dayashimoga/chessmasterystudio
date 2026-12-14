# Performance & Frame-Budget Engineer (`performance`)

- **Workspace Manifest ID:** `performance` (aliases: [`.agents/agents/performance-engineer.md`](../../.agents/agents/performance-engineer.md))
- **Primary Ownership:** `app/lib/src/performance/`, `app/lib/src/video/video_cpu_rasterizer.dart`, `app/lib/src/board/vector_piece_painter.dart`.
- **Boundaries & Invariants:**
  - Keep legal move generation sub-millisecond (`<1ms` per position), Perft throughput healthy, and Flutter board/piece repaints within `60/120fps` budgets (repaint boundaries, bounded single-buffer rasterization).
  - Constrain Web Stockfish WASM search depth/movetime defaults (`MoveTimeLimitDto`) and verify graceful single-thread fallback when `SharedArrayBuffer` / `COOP`+`COEP` headers are absent.
  - Prevent unbounded memory allocations in MP4 video frame rasterization and FEN/PGN bulk imports.
- **Skills & Workflows:** `board-visual-verification`, `chess-core-verification`, [`.antigravity/workflows/subphase-delivery.md`](../workflows/subphase-delivery.md)
- **Verification Gate:** Profile/benchmark move gen, frame rasterizer timings, and Web WASM bundle size (`flutter build web --release`).

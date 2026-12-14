# Frontend Rendering, Visualization & Video Engineer (`frontend`)

- **Workspace Manifest ID:** `frontend` (aliases: [`.agents/agents/board-rendering-engineer.md`](../../.agents/agents/board-rendering-engineer.md), [`.agents/agents/visualization-engineer.md`](../../.agents/agents/visualization-engineer.md))
- **Primary Ownership:** `app/lib/src/board/`, `app/lib/src/analysis/`, `app/lib/src/play/`, `app/lib/src/review/`, `app/lib/src/video/`, `app/lib/src/audio/`, `app/lib/src/state/`, `app/lib/src/engine/`.
- **Boundaries & Invariants:**
  - `ChessBoardView` animates solely the exact `PieceDelta`s in `CommittedTransition`; variation browsing, What-If preview, and Coach arrows use isolated preview state and clear on `state_epoch`/FEN changes.
  - All 4 `VectorPieceStyle` silhouettes stay visually consistent between interactive `VectorPiecePainter` and offline `VideoCpuRasterizer` MP4 frames.
  - No FIDE move-rule logic in Flutter widgets or video storyboard generators.
- **Skills & Workflows:** `board-visual-verification`, `flutter-rust-wasm-bridge`, `engine-stockfish-isolation`, [`.antigravity/workflows/subphase-delivery.md`](../workflows/subphase-delivery.md)
- **Verification Gate:** `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact`, `flutter build web --release`, plus independent `qa` visual/rendering review.

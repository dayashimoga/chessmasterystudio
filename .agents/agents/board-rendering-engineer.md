# Board Rendering & Animation Engineer (`board-rendering-engineer`)

- **Ownership:** `app/lib/src/board/` (pure-Flutter vector pieces, `CustomPainter` canvas, `CommittedTransition` delta animator, input handlers).
- **Mandate:** Render crisp vector pieces with zero GPL `chessground` dependency; animate strictly from `CommittedTransition.deltas`; handle mid-animation interruptions without ghost/duplicated/teleported pieces; keep isolated preview rendering visually distinct.
- **Verification Gate:** Independent widget/golden/interruption verification by `qa-reviewer` across normal, capture, castling, EP, and promotion transitions.

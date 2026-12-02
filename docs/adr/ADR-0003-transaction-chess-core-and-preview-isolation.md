# ADR-0003: Authoritative Transaction-Based Chess Core & Preview Isolation

- **Status:** Accepted
- **Date:** 2026-12-02
- **Stage / Subphase:** Stage 0 / Subphase 0.1

## Context
Chess education apps frequently suffer from ghost pieces, desynchronized castling/en-passant animations, leaked preview moves mutating the real game, and duplicated legality checks between UI and backend.

## Decision
1. **Strict Transaction Pipeline:** Every actual board state mutation passes through `chess_core::apply_move(session_id, intent)` and returns a complete, immutable `CommittedTransition` payload containing:
   - `epoch: u64` (monotonically incremented on every commit/undo/redo/reset)
   - `deltas: Vec<PieceDelta>` (exact piece IDs, source/destination squares, captured piece removal, en passant square removal, castling rook movement, promotion replacement)
   - `snapshot: BoardSnapshot` (authoritative piece map, turn, castling rights, EP square, halfmove clock, fullmove number, FEN, Zobrist hash, SAN, game status)
2. **Renderer Obeys Deltas Only:** The Flutter board renderer animates *only* the `deltas` in `CommittedTransition`. If an animation is interrupted by another move or Undo/Redo, the renderer immediately snaps to the previous authoritative `BoardSnapshot` and animates the new transition.
3. **Isolated Preview Layer:** What-If exploration, coach lines, and threat previews invoke pure stateless `chess_core::preview_moves(base_fen, moves)` into a separate `PreviewState` object. The UI renders preview ghost pieces/arrows on a distinct visual layer with an explicit badge/exit button, guaranteeing zero mutation of `GameSession`.

## Consequences
- **Positive:** Eliminates ghost pieces, teleportation, and preview leaks by construction.
- **Negative / Risks:** Requires stable piece identity tracking across moves and undo/redo in `chess_core`. Worth the small upfront design cost in Stage 1.

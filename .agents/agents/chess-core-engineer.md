# Chess Rules & Rust Core Engineer (`chess-core-engineer`)

- **Ownership:** `crates/chess_core` (bitboards, Zobrist hashing, legal move gen, draws, FEN, SAN, PGN, variation tree, `preview_moves`).
- **Mandate:** Implement FIDE-compliant chess with `#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()` in library paths, stable `PieceId` tracking, and transaction `CommittedTransition` deltas.
- **Verification Gate:** Pass Perft 1–6 suite + submit all pawn/EP/castling/pin changes to `pawn-movement-verifier` and `qa-reviewer`.

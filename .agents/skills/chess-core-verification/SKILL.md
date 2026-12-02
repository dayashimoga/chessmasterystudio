---
name: chess-core-verification
description: >-
  Run authoritative verification for crates/chess_core including Perft benchmarks,
  dedicated pawn/en-passant/castling/promotion tests, property-based undo/redo
  fuzzing, and independent QA checks. Use whenever modifying chess_core.
---

# Chess Core Verification Workflow

## Steps

1. Run formatting and strict Clippy lints:
   `cargo fmt --check` and `cargo clippy -p chess_core --all-targets -- -D warnings`.
2. Execute the full `chess_core` unit and dedicated pawn test suite:
   `cargo test -p chess_core`.
3. Execute the Perft reference benchmark suite in release mode:
   `cargo test -p chess_core --release -- --ignored perft` (or configured Perft test target).
4. Verify zero `unsafe` usage (`#![forbid(unsafe_code)]`) and zero `.unwrap()`/`.expect()` in non-test library files.
5. Invoke the `pawn-movement-verifier` and `qa-reviewer` specialist roles independently before closing any Stage 1+ subphase.

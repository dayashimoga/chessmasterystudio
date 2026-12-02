# Stage 12 → Subphase 12.1 Independent Audit Report

**Scope:** Independent Chess Core, Engine Honesty & Visual Regression Audit (≥95% Coverage Gate)  
**Date:** 2026-12-02  
**Verdict:** **PASS / APPROVED** (`pawn-movement-verifier` + `qa-reviewer`)

---

## 1. Authoritative Chess Core (`crates/chess_core`) ≥95% Coverage & Perft Gate

Added four targeted runtime unit/integration tests covering compile-time-evaluated `const fn` Zobrist & Bitboard builders, bitwise operator traits, `GameSession` annotation/guard error paths, invalid promotion targets, glued PGN move tokens, and malformed SAN branches (with zero edits to production chess rules):

- `crates/chess_core/src/zobrist.rs`: `zobrist_runtime_table_generation_matches_static_tables`
- `crates/chess_core/src/bitboard.rs`: `bitboard_operators_and_const_table_builders_match_runtime`
- `crates/chess_core/tests/transaction_fuzz_tests.rs`: `session_comments_nags_path_and_invalid_promotion_guards`
- `crates/chess_core/tests/pgn_draw_tests.rs`: `glued_pgn_move_numbers_and_malformed_san_branches_are_handled_safely`

### Measured `cargo llvm-cov -p chess_core --summary-only`
| Metric | Total | Missed | Coverage | Gate (≥95%) |
|--------|------:|-------:|---------:|:-----------:|
| **Lines** | 3,407 | 101 | **97.04%** | PASS |
| **Functions** | 235 | 8 | **96.60%** | PASS |
| **Regions** | 5,361 | 268 | **95.00%** | PASS |

### Perft & Workspace Suite
- **Deep Perft (`--release -- --ignored perft`):** `perft_deep_release_benchmarks ... ok` (`26.89s` in clean runner; `46.22s` & `49.28s` independently re-verified by reviewers).
- **Formatting & Clippy:** `cargo fmt --all -- --check` and `cargo clippy --workspace --all-targets -- -D warnings` both exited `0` with zero warnings.
- **Workspace Test Suite:** **74 active tests passed**, `0` failed, `1` ignored deep Perft benchmark (`analysis_core` 9, `chess_core` 43 active + 1 deep Perft, `engine_uci` 7, `studio_ffi` 3, `study_core` 12).

---

## 2. Engine Honesty, Panic Safety & Boundary Isolation

- **`#![forbid(unsafe_code)]`:** Enforced across `chess_core`, `analysis_core`, `engine_uci`, `study_core`, and `studio_ffi`'s safe submodules; raw C-ABI pointer glue remains isolated in `crates/studio_ffi/src/ffi_exports.rs`.
- **Zero Non-Test `.unwrap()` / `.expect()`:** Confirmed zero hits across non-test Rust crate sources.
- **No Duplicated Chess Rules / Zero Fabricated Evals:** Confirmed zero GPL chess libraries (`chessground`, `shakmaty`, `python-chess`, `dartchess`) or rule replication in `app/lib/`, honest `Engine Unavailable` handling when Stockfish is absent, and explicit `instructional_illustration` tagging on non-engine curriculum arrows.

---

## 3. Visual Golden & Flutter Regression

- **`flutter analyze`:** `No issues found!`
- **`flutter test -j 1 --reporter expanded`:** **73/73 tests passed**, including all visual golden PNG snapshots (`board_canvas_test`, `analysis_mode_test`, `board_interaction_test`, `variation_time_machine_test`, `xray_heatmap_test`) and `performance_frame_budget_test`.
- **`flutter test -j 1 --coverage` (`app/coverage/lcov.info`):** `9,633 / 11,091` lines hit (**86.85%** total line coverage across `app/lib/`, including `100%` on `vector_piece_painter.dart` and `performance_3d_panel.dart`).

---

## 4. Independent Specialist Sign-Offs

- **Pawn & Chess Core Verifier (`pawn-movement-verifier`):** `PASS / APPROVED`
- **Independent QA Reviewer (`qa-reviewer`):** `PASS / APPROVED`

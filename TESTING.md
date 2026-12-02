# Testing & Quality Assurance Strategy (`TESTING.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.3)  

---

## 1. Mandatory Quality Gates

1. **100% Pass Rate on Critical Chess Rules & State Integrity:** Zero failing tests allowed in `chess_core` legality, pawn mechanics, castling, en passant, promotion, pins, draws, or transaction undo/redo.
2. **≥ 95% Meaningful Automated Test Coverage Target:** Measured across Rust (`cargo llvm-cov` / `tarpaulin`) and Dart (`flutter test --coverage`). Uncovered branches must be reported honestly—never hidden via trivial tests or relaxed assertions.
3. **Independent QA Verification:** Chess core, pawn mechanics, engine honesty, and visual rendering require review/verification by an independent QA agent or suite separate from the implementer.

---

## 2. Test Pyramid & Required Suites

| Suite | Scope | Tooling | Execution Frequency |
|-------|-------|---------|---------------------|
| **Perft & Reference Suite** | Initial (depth 1–6), KiwiPete (1–5), Positions 3–6 (exact node counts) | `cargo test --release` (Perft suite) | Every Stage 1+ core change & nightly/CI |
| **Dedicated Pawn & Special Rules** | Single/double advance, blocked paths, horizontal EP pins, discovered check via EP, promotion Q/R/B/N, castling through/out of check | Rust unit + branch-coverage tests | Every commit |
| **Property-Based & Fuzz Tests** | Random legal move sequences + arbitrary undo/redo/FEN/PGN round-trips; malformed PGN/FEN fuzzing | `proptest` / `cargo-fuzz` | Stage 1+ & CI |
| **Transaction & Concurrency Tests** | `MoveIntent` epoch mismatches, preview isolation, mid-animation interruption, out-of-order engine UCI messages | Rust + Dart integration tests | Stages 2–3+ |
| **Genuine Engine Tests** | Real Stockfish UCI handshake, Multi-PV, `stop` cancellation, White-relative eval sign parity, missing-binary graceful degradation | Rust integration tests (with real Stockfish in CI) | Stage 3+ & CI |
| **Curriculum Content Validator** | Validates 100% of `assets/curriculum/` FENs, solution moves, and alternative lines against `chess_core` | Rust CLI / test harness | Every curriculum change |
| **UI Widget, Golden & A11y Tests** | Vector board rendering, delta animations, themes, Visual Clarity Mode, responsive breakpoints, keyboard navigation, screen-reader `Semantics` | `flutter test` + golden tests | Stage 2+ & CI |
| **Performance Benchmarks** | `legal_moves` (<50 µs), `apply_move` (<1 ms), `analysis_core` (<2 ms), Flutter frame build time (<16.6 ms) | `criterion` (Rust) + Flutter integration benchmarks | Stage 1, 2, 11, 12 |

---

## 3. Honest Reporting Rules
- Never report a suite as "passing" if assertions were relaxed, tests were skipped, or a real binary (e.g., Stockfish) was replaced with a mock without explicitly scoping the report.
- Report exact command outputs, passed/failed/skipped counts, and coverage percentages in `TODO.md` at every subphase gate.

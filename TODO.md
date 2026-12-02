# Chess Mastery Studio — Append-Only Project Tracking (`TODO.md`)

> **POLICY:** This file is **APPEND-ONLY**. Never delete or overwrite historical entries. Add new status updates, time logs, evidence, and newly scheduled subphases at the bottom under chronological entries.

---

## [2026-12-02] Stage 0 → Phase 0.1 → Subphase 0.1 — Environment Baseline, Requirements, Core Architecture, ADRs & Tracking Foundation

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** None (Initial workspace inspection)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~12 minutes
- **Acceptance Criteria:**
  - [x] Environment & toolchains inspected (`git`, `rustc`, `cargo`, `flutter`, `dart`, `node`, installed Rust targets, `flutter doctor`).
  - [x] Git repository initialized on `main` with `.gitignore` and `.gitattributes`.
  - [x] `REQUIREMENTS.md` authored covering product scope, non-negotiable chess correctness, functional/non-functional specs, and Subphase 0.1 acceptance criteria.
  - [x] `ARCHITECTURE.md` authored covering module boundaries, `flutter_rust_bridge` FFI/WASM boundary, transaction move pipeline, preview isolation, licensing containment, performance budgets, and error handling.
  - [x] Foundational ADRs `ADR-0001` through `ADR-0005` authored in `docs/adr/`.
  - [x] `ROADMAP.md` decomposed across Stage 0 through Stage 12 with subphases, dependencies, acceptance criteria, and timeboxes.
  - [x] Append-only `TODO.md` and `CHANGELOG.md` initialized; `README.md` created.
- **Verification / Evidence:**
  - Inspected `H:\chessmasterystudio` (confirmed empty prior to `git init`).
  - Verified `rustc 1.99.1`, `cargo 1.99.1` (`x86_64-pc-windows-gnullvm`, `wasm32-unknown-unknown`), `flutter 3.38.4` (`dart 3.10.3`, Chrome/Web ready), `git 2.56.0.windows.2`.
  - Verified `git status` and repository file tree cleanly contain all Subphase 0.1 deliverables.
- **Decisions Recorded:** `ADR-0001` (Flutter + Rust), `ADR-0002` (GPLv3 isolation, avoiding `chessground`/`shakmaty` in shipped app, Stockfish UCI boundary & iOS constraint), `ADR-0003` (Transaction-based `chess_core` + isolated preview), `ADR-0004` (Epoch-guarded UCI & analysis honesty), `ADR-0005` (`drift`/SQLite local-first + optional sync).
- **Risks & Limitations Observed:**
  - Local Windows host lacks Visual Studio C++ workload (for local Windows Flutter desktop builds), Android `cmdline-tools`, `gh` CLI, and `stockfish` binary. Web/Chrome Flutter builds and native Rust tests work locally; full cross-platform binary builds will use OS-specific GitHub-hosted runners.
  - iOS App Store restrictions prohibit spawning external GPLv3 Stockfish subprocesses; documented in `ADR-0002` and will be tracked in `BUILD_AND_RELEASE.md` and `LICENSES.md`.
- **Next Proposed Subphase (Awaiting Approval):** Stage 0 → Phase 0.1 → **Subphase 0.2** (Domain Specifications: `CHESS_RULES.md`, `ENGINE_INTEGRATION.md`, `CURRICULUM.md`, `UI_UX_GUIDELINES.md`).

---

## [2026-12-02] Stage 0 → Phase 0.1 → Subphase 0.2 — Domain Specifications (Chess Rules, Engine, Curriculum & UI/UX)

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 0.1 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~8 minutes
- **Acceptance Criteria:**
  - [x] `CHESS_RULES.md` authored covering FIDE compliance, Rust↔Flutter transaction DTO contracts (`PieceId`, `MoveIntent`, `PieceDelta`, `CommittedTransition`, `BoardSnapshot`), dedicated pawn mechanics & horizontal EP pin edge case, castling/pin/check/draw rules, FEN/SAN/PGN specs with DoS guardrails, and Perft benchmark targets (Initial, KiwiPete, Positions 3–6).
  - [x] `ENGINE_INTEGRATION.md` authored covering Stockfish UCI state machine, platform execution matrix (Desktop/Android subprocess, Web WASM Worker, documented iOS App Store restriction), epoch/search_id cancellation, White-relative score normalization, null-move threat detection, Multi-PV style/strength calibration, and post-game win-probability classification thresholds.
  - [x] `CURRICULUM.md` authored covering 10-tier beginner-to-grandmaster mastery progression, versioned curriculum JSON schema, 8 interactive exercise/drill types, `"instructional_illustration"` tagging, and Mistake DNA / FSRS taxonomy.
  - [x] `UI_UX_GUIDELINES.md` authored covering board-first minimalism, Learning/Analysis/Playing modes, responsive breakpoints, Visual Clarity Mode, custom vector renderer & interruption-safe animations, curated/accessible themes, distinct arrow/overlay hierarchy, and WCAG AA+ accessibility rules.
  - [x] `ROADMAP.md`, `README.md`, `TODO.md`, and `CHANGELOG.md` updated cleanly (append-only for `TODO.md` and `CHANGELOG.md`).
- **Verification / Evidence:**
  - Verified all four domain specification documents exist and cover all cross-references (`CR-01`–`CR-07`, `ADR-0001`–`ADR-0005`) without contradictions.
  - Verified `git status -u` and file sizes.
- **Decisions & Clarifications Recorded:**
  - Standardized all engine scores across FFI as White-relative (`NormalizedScore`) to eliminate side-to-move sign-inversion bugs.
  - Defined explicit visual distinction between Stockfish arrows, null-move threat arrows, defensive arrows, static instructional illustrations, and isolated What-If preview mode.
- **Risks & Limitations:**
  - Perft benchmarks and engine handshake tests are specified here and will be executed against real Rust/Stockfish binaries starting in Stages 1 and 3.
- **Next Proposed Subphase (Awaiting Approval):** Stage 0 → Phase 0.1 → **Subphase 0.3** (Engineering Governance, Security, Testing, License Inventory & Antigravity Agent Setup: `ENGINEERING_CONTRACT.md`, `AGENT_GUIDELINES.md`, `SECURITY.md`, `TESTING.md`, `LICENSES.md`, `.agents/`).

---

## [2026-12-02] Stage 0 → Phase 0.1 → Subphase 0.3 — Engineering Governance, Security, Testing, License Inventory & Antigravity Setup

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 0.2 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~9 minutes
- **Acceptance Criteria:**
  - [x] `ENGINEERING_CONTRACT.md` authored defining invariants, crate/directory ownership boundaries, Rust `#![forbid(unsafe_code)]` / zero-unwrap rules, Dart lint standards, and course-correction discipline.
  - [x] `AGENT_GUIDELINES.md` authored establishing lead-agent ownership, mandatory independent QA separation (`qa-reviewer`, `pawn-movement-verifier`, `security-licensing-auditor`), and all 14 specialist roles.
  - [x] `SECURITY.md` authored covering threat model, PGN/FEN DoS bounds, non-shell UCI execution, secret storage, TLS sync, and CVE scanning policy.
  - [x] `TESTING.md` authored covering 100% critical chess-rule pass gate, ≥95% coverage target, Perft suite, property-based/fuzz suites, real Stockfish verification, and honest reporting rules.
  - [x] `LICENSES.md` authored with initial dependency & license inventory (approving permissive core/UI + process-isolated Stockfish GPLv3, explicitly rejecting `chessground`, `shakmaty`, and `python-chess` from shipped binaries).
  - [x] Root `AGENTS.md` rule file created (<24 KB, no frontmatter per Antigravity rule discovery).
  - [x] 14 specialist agent definitions created under `.agents/agents/` and 4 reusable workspace skills created under `.agents/skills/` (`chess-core-verification`, `subphase-gate-protocol`, `license-and-gpl-audit`, `board-visual-verification`).
  - [x] `ROADMAP.md`, `README.md`, `TODO.md`, and `CHANGELOG.md` updated cleanly (append-only for `TODO.md` and `CHANGELOG.md`).
- **Verification / Evidence:**
  - Verified `AGENTS.md` size is well under the 24,000-byte Antigravity rule cap.
  - Verified all 4 `SKILL.md` files include required `name` and `description` YAML frontmatter.
  - Verified all 14 specialist role prompts exist in `.agents/agents/`.
  - Verified workspace file inventory via `git status -u` and `Get-ChildItem -Recurse -File`.
- **Decisions & Clarifications Recorded:**
  - Enforced `#![forbid(unsafe_code)]` across `chess_core`, `analysis_core`, and `study_core`, restricting FFI unsafe glue strictly to `studio_ffi` (`flutter_rust_bridge`).
- **Risks & Limitations:**
  - Automated CI license/CVE checks (`cargo deny`, `cargo audit`) and workspace builds will be wired and verified in Subphase 0.4.
- **Next Proposed Subphase (Awaiting Approval):** Stage 0 → Phase 0.1 → **Subphase 0.4** (Repository Scaffolding, Remaining Developer/User Docs & GitHub Actions CI/CD Workflows).

---

## [2026-12-02] Stage 0 → Phase 0.1 → Subphase 0.4 — Repository Scaffolding, Developer Docs & GitHub Actions CI/CD

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 0.3 (Approved)
- **Estimated Timebox:** 120 minutes (Large)
- **Actual Active Time Spent:** ~15 minutes
- **Acceptance Criteria:**
  - [x] Rust Cargo workspace (`Cargo.toml`) and 5 crates (`chess_core`, `analysis_core`, `study_core`, `engine_uci`, `studio_ffi`) scaffolded with `#![forbid(unsafe_code)]`, strict clippy lints (`unwrap_used = "deny"`, `expect_used = "deny"`), and clean module boundaries.
  - [x] Flutter multi-platform app scaffolded in `app/` (`android`, `ios`, `windows`, `linux`, `macos`, `web`) with honest Stage 0 shell (`app/lib/main.dart`) and widget test (`app/test/widget_test.dart`).
  - [x] `BUILD_AND_RELEASE.md`, `CONTRIBUTING.md`, `CODEBASE_MAP.md`, `ONBOARDING.md`, and `USER_GUIDE.md` authored; `LICENSES.md` updated with `cupertino_icons` (`MIT`) and `flutter_lints` (`BSD-3-Clause`).
  - [x] GitHub Actions CI/CD workflows created in `.github/workflows/ci.yml` (test-before-build gate, matrix builds for Web/Android/Windows/Linux/macOS/iOS, `workflow_dispatch` per platform/arch/mode, `workflow_call`, SHA-256 checksums, standalone artifacts, explicit `UNSIGNED` labeling on iOS no-codesign builds) and `.github/workflows/release.yml` (tag release + provenance attestation).
  - [x] `ROADMAP.md`, `README.md`, `TODO.md`, and `CHANGELOG.md` updated cleanly (append-only for `TODO.md` and `CHANGELOG.md`).
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code 0).
  - `cargo clippy --all-targets -- -D warnings`: Passed with 0 warnings/errors.
  - `cargo test`: 6 passed, 0 failed across `analysis_core` (1), `chess_core` (2), `engine_uci` (1), `studio_ffi` (1), `study_core` (1).
  - `cargo check --target wasm32-unknown-unknown`: Passed cleanly.
  - `flutter analyze`: `No issues found! (ran in 43.3s)`.
  - `flutter test`: `+1: All tests passed!` (`Stage 0 foundation shell renders title and honest status`).
  - `flutter build web --release`: `Wasm dry run succeeded.` and `√ Built build\web` (62.1s).
  - YAML formatting check on `.github/workflows/ci.yml` (`11,275` bytes, 0 tabs) and `.github/workflows/release.yml` (`1,796` bytes, 0 tabs): Passed.
- **Decisions & Clarifications Recorded:**
  - Enforced workspace-level Rust lints forbidding `unsafe_code`, `unwrap_used`, and `expect_used` across all crates.
  - Wired `ci.yml` to support both `workflow_dispatch` (manual single-platform/mode/arch selection) and `workflow_call` (for `release.yml`), gating all platform builds behind `test-rust` and `test-flutter`.
- **Risks & Limitations:**
  - Remote GitHub repository creation and live GitHub Actions execution could not be run locally because `gh` CLI and remote origin credentials are not configured on this host (`CONTRIBUTING.md` documents the exact `git remote add origin` + `git push` steps).
  - Windows desktop (`Visual Studio C++` missing) and Android (`cmdline-tools` missing) native Flutter builds were not executed locally and rely on GitHub-hosted CI runners until local SDKs are installed.
- **Next Proposed Subphase (Awaiting Approval):** Stage 1 → Phase 1.1 → **Subphase 1.1** (*Board State, Bitboards, Zobrist Hashing & Stable Piece IDs* in `crates/chess_core`).

---

## [2026-12-02] Stage 1 → Phase 1.1 → Subphase 1.1 — Board State, Bitboards, Zobrist Hashing & Stable Piece IDs

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Stage 0 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~12 minutes
- **Acceptance Criteria:**
  - [x] `crates/chess_core/src/types.rs` implemented (`PieceId`, `Color`, `PieceKind`, `Square`, `CastlingRights`, `PlacedPiece`, `DrawReason`, `GameStatus`, `PieceDelta`, `StudioError`).
  - [x] `crates/chess_core/src/bitboard.rs` implemented (64-bit `Bitboard`, file/rank/light/dark masks, non-wrapping directional shifts, `lsb`/`pop_lsb`/`BitboardIter`, compile-time `knight_attacks`, `king_attacks`, and `between_squares`).
  - [x] `crates/chess_core/src/zobrist.rs` implemented (compile-time deterministic `SplitMix64` 793-key table + incremental lookup helpers).
  - [x] `crates/chess_core/src/board.rs` implemented (`BoardState`, `BoardSnapshot`, `LowLevelUndo`, `starting_position()`, atomic `apply_primitive_transition` / `revert_primitive_transition`, `PieceId` preservation, and `verify_invariants()`).
  - [x] Independent QA audit completed by `qa-reviewer` (`Verdict: PASS`) with all Medium findings resolved (atomic clone-and-commit error rollback, `InvalidPromotionTarget`, `next_piece_id` overflow fix, and 4 additional unit test suites).
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code 0).
  - `cargo clippy --all-targets -- -D warnings`: Passed (0 warnings).
  - `cargo test --workspace`: Passed (`11` in `chess_core` + `1` each in `analysis_core`, `study_core`, `engine_uci`, `studio_ffi` = `15` passed, `0` failed).
  - `cargo check --workspace --target wasm32-unknown-unknown`: Passed cleanly.
  - Independent `qa-reviewer` re-audit verified `#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()` in production paths, `cargo fmt --check`, `cargo clippy -p chess_core --all-targets -- -D warnings`, and `cargo test -p chess_core` (`11 passed; 0 failed`).
- **Decisions & Deferred Items:**
  - Polyglot / FIDE effective-EP Zobrist hashing (`CHESS_RULES.md` §2: XORing `ep_file_key` only when an actual legal/pseudo-legal EP capture exists) is tracked for Subphase 1.2/1.4 once pawn EP capture legality is implemented.
- **Risks & Limitations:**
  - Full move legality, pawn mechanics, castling checks, and Perft benchmarks are scoped to Subphases 1.2–1.3.
- **Next Proposed Subphase (Awaiting Approval):** Stage 1 → Phase 1.1 → **Subphase 1.2** (*Dedicated Pawn Mechanics Module & Exhaustive Pawn Tests*).

---

## [2026-12-02] Stage 1 → Phase 1.1 → Subphase 1.2 — Dedicated Pawn Mechanics Module & Exhaustive Pawn Tests

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 1.1 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~14 minutes
- **Acceptance Criteria:**
  - [x] `crates/chess_core/src/attacks.rs` implemented (`pawn_attacks_from`, `all_pawn_attacks`, `rook_attacks`, `bishop_attacks`, `queen_attacks`, `is_square_attacked_after`, `is_king_in_check`).
  - [x] `crates/chess_core/src/pawn.rs` implemented (`generate_legal_pawn_moves`, `validate_pawn_move`, `has_legal_en_passant`, `LegalPawnMove`, `PawnMoveKind`) covering single push, home-rank double push, blocked paths, diagonal captures, 4-way promotion (`Q/R/B/N`), and en passant including horizontal rank-pin & discovered-check edge cases.
  - [x] Dedicated exhaustive pawn & attack test suite (`crates/chess_core/tests/pawn_tests.rs`, 8 comprehensive test functions) verified across both colors.
  - [x] Independent audit by `pawn-movement-verifier` completed (`Verdict: PASS`): caught and fixed Bug 1 (forged EP target occupied by a friendly piece), removed redundant dead rank check, and expanded branch coverage across all pawn & attack paths.
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code 0).
  - `cargo clippy --all-targets -- -D warnings`: Passed (0 warnings).
  - `cargo test --workspace`: Passed (`11` unit tests in `chess_core` + `8` integration tests in `pawn_tests.rs` + `4` workspace crate tests = `23` passed, `0` failed).
  - `cargo check --workspace --target wasm32-unknown-unknown`: Passed cleanly.
  - Independent `pawn-movement-verifier` re-audit verified Bug 1 fix and full branch coverage (`Verdict: PASS`).
- **Decisions & Deferred Items:**
  - `has_legal_en_passant` provides the exact Polyglot / FIDE Article 9.2 EP check needed for repetition hashing in Subphases 1.4–1.5.
- **Risks & Limitations:**
  - Full non-pawn legal move generation (Knight/Bishop/Rook/Queen/King), castling, and Perft benchmarks are scoped to Subphase 1.3.
- **Next Proposed Subphase (Awaiting Approval):** Stage 1 → Phase 1.1 → **Subphase 1.3** (*Sliding/Leaping Pieces, Castling, King Safety & Legal Move Generation + Perft 1–6 Suite*).

---

## [2026-12-02] Stage 1 → Phase 1.1 → Subphase 1.3 — Sliding/Leaping Pieces, Castling, King Safety & Legal Move Generation + Perft

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 1.2 (Approved)
- **Estimated Timebox:** 120 minutes (Large)
- **Actual Active Time Spent:** ~16 minutes
- **Acceptance Criteria:**
  - [x] `crates/chess_core/src/movegen.rs` implemented (`generate_legal_moves`, `apply_legal_move`, `updated_castling_rights`, `LegalMove::to_uci`, `perft`, `perft_no_bulk`), integrating `crate::pawn` with zero rule duplication.
  - [x] King shadow bug prevented (`occ_without_king` occupancy check for King moves), full castling rules implemented (home king/rook check, empty path, not in check, pass/landing unattacked, `b1`/`b8`/`a1`/`a8` allowed attacked), and corner-rook capture castling revocation via `CASTLING_REVOKE_MASK`.
  - [x] `crates/chess_core/src/fen.rs` implemented (`parse_fen`, `to_fen`) with strict castling-geometry validation, EP rank/side/pawn-geometry validation, and opponent-not-in-check guard.
  - [x] Full Perft benchmark suite (`crates/chess_core/tests/perft_tests.rs`) matching exact FIDE node counts across Initial (depth 1–6: `20` .. `119,060,324`), KiwiPete (depth 1–5: `48` .. `193,690,690`), Position 3 (depth 1–6: `14` .. `11,030,083`), Position 4 (depth 1–5: `6` .. `15,833,292`), Position 5 (depth 1–5: `44` .. `89,941,194`), and Position 6 (depth 1–5: `46` .. `164,075,551`).
  - [x] Independent QA audit & re-audit by `qa-reviewer` (`Verdict: PASS / APPROVED`).
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code 0).
  - `cargo clippy --all-targets -- -D warnings`: Passed (0 warnings).
  - `cargo test --workspace`: Passed (`11` unit + `8` pawn + `7` fast perft/fen/castling + `4` workspace crate tests = `30` passed, `0` failed, `1` deep release test ignored in debug mode).
  - `cargo test -p chess_core --release -- --ignored perft`: Passed (`perft_deep_release_benchmarks ... ok` in `27.22s` after final edits).
  - `cargo check --workspace --target wasm32-unknown-unknown`: Passed cleanly.
- **Decisions & Deferred Items:**
  - Public `apply_legal_move` validates `mv` against `generate_legal_moves` and returns `StudioError::IllegalMove` if forged, while internal `apply_validated_legal_move` keeps Perft throughput fast (~593M nodes in 27.22s).
  - Polyglot effective-EP Zobrist hashing and full SAN/PGN/draw rules remain scoped for Subphases 1.4–1.5.
- **Risks & Limitations:**
  - Castling strings like `"qkQK"` out of canonical order are currently accepted permissively by `parse_fen` (canonical ordering check can be tightened in Subphase 1.5 if strict PGN/FEN linting is desired).
- **Next Proposed Subphase (Awaiting Approval):** Stage 1 → Phase 1.2 → **Subphase 1.4** (*Transaction Move Pipeline `MoveTransition`, Undo/Redo & Variation Tree + Property-Based Fuzz Tests*).

---

## [2026-12-02] Stage 1 → Phase 1.2 → Subphase 1.4 — Transaction Move Pipeline (`MoveTransition`), Undo/Redo & Variation Tree

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 1.3 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~14 minutes
- **Acceptance Criteria:**
  - [x] `BoardSnapshot` expanded with `fen`, `in_check`, `checking_squares`, `game_status`, and `claimable_draw`; `checking_squares()` added to `attacks.rs`.
  - [x] `crates/chess_core/src/san.rs` implemented (`format_san` with `O-O`/`O-O-O`, minimal file/rank/square disambiguation over legal moves, `x`, `=Q/R/B/N`, `+`, `#`).
  - [x] `crates/chess_core/src/session.rs` implemented (`GameSession`, `MoveIntent`, `CommittedTransition`, `VariationNode`, `NodeId`, `apply_move`, `undo`, `redo`, `jump_to_node`, `promote_variation`, `delete_variation`, `fide_repetition_hash`).
  - [x] Isolated `preview_moves_from_session(&GameSession, ...)` and `preview_moves_from_fen(...)` implemented (compile-time immutable `&GameSession` borrow guarantee).
  - [x] Transaction, SAN, variation tree, stalemate/repetition/50-75-move, preview isolation, and deterministic seeded property-based fuzz tests (`40` random games x up to `80` plies with random undo/redo/preview checks) implemented in `crates/chess_core/tests/transaction_fuzz_tests.rs`.
  - [x] Independent QA audit & re-audit by `qa-reviewer` (`Verdict: PASS / APPROVED`), resolving promotion `undo_deltas` ordering and expanding draw/stalemate/epoch/deletion test coverage.
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code 0).
  - `cargo clippy --all-targets -- -D warnings`: Passed (0 warnings).
  - `cargo test --workspace`: Passed (`11` unit + `8` pawn + `7` fast perft + `9` transaction/fuzz + `4` workspace crate tests = `39` passed, `0` failed, `1` deep release Perft ignored in debug mode).
  - `cargo check --workspace --target wasm32-unknown-unknown`: Passed cleanly.
- **Decisions & Deferred Items:**
  - Deterministic SplitMix64 property-based fuzzing implemented with zero external crate dependencies (`0` new license surface, 100% reproducible seeds).
  - `DrawReason::InsufficientMaterial`, SAN parsing (`parse_san`), and full PGN parser/serializer with DoS limits remain scoped for Subphase 1.5.
- **Risks & Limitations:**
  - `preview_moves_from_session` starts an ephemeral session from the current `BoardState` (carrying `halfmove_clock` but not prior ancestor repetition hashes across the session/preview boundary).
- **Next Proposed Subphase (Awaiting Approval):** Stage 1 → Phase 1.2 → **Subphase 1.5** (*FIDE Insufficient Material, SAN Parser, Bounded PGN Parser/Serializer & Final Stage 1 QA Sign-Off*).

---

## [2026-12-02] Stage 1 → Phase 1.2 → Subphase 1.5 — FIDE Insufficient Material, SAN Parser, Bounded PGN & Stage 1 QA/Security Sign-Off

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 1.4 (Approved)
- **Estimated Timebox:** 120 minutes (Large)
- **Actual Active Time Spent:** ~18 minutes
- **Acceptance Criteria:**
  - [x] FIDE `has_insufficient_material` (`K vs K`, `K+N vs K`, `K+B vs K`, same-color `K+B(s) vs K+B(s)`) implemented and wired into `GameSession::evaluate_status_at`.
  - [x] `san::parse_san` implemented supporting castling (`O-O`/`0-0`/`O-O-O`/`0-0-0`), promotions (`=Q`/`Q`), strict capture-marker validation, file/rank/full disambiguation, and `InvalidSan`/`AmbiguousSan` diagnostics.
  - [x] Bounded `crates/chess_core/src/pgn.rs` implemented (`parse_pgn`, `serialize_pgn`, `PgnGame`, `PgnResult`) with 7-tag roster, `SetUp`/`FEN` support, `{...}` and `;` comments, `$NAG` and symbolic NAGs, iterative RAV stack (nested & sibling variations), and DoS bounds (`MAX_PGN_BYTES = 2 MB`, `MAX_RAV_DEPTH = 32`, `MAX_BRANCH_PLIES = 2,000`).
  - [x] `GameSession::set_comment` and `O(N)` `GameSession::append_comment` + `add_nag` implemented.
  - [x] `MAX_FEN_BYTES = 1,024` added to `fen.rs::parse_fen`.
  - [x] Independent QA Sign-Off (`qa-reviewer`, `PASS / APPROVED`) and Independent Security & Licensing Sign-Off (`security-licensing-auditor`, `PASS`, resolving quadratic comment-merge DoS and verifying `cargo audit` 0 CVEs & 0 GPL dependencies).
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code 0).
  - `cargo clippy --all-targets -- -D warnings`: Passed (0 warnings).
  - `cargo test --workspace`: Passed (`11` unit + `8` pawn + `7` fast perft + `4` pgn/draw/DoS + `9` transaction/fuzz + `4` workspace crate tests = `43` passed, `0` failed, `1` deep release Perft ignored in debug mode).
  - `cargo check --workspace --target wasm32-unknown-unknown`: Passed cleanly.
  - `cargo audit`: Passed (`1,594` advisories loaded, `0` vulnerabilities across 5 workspace crates).
  - License & dependency audit: 0 external GPL/AGPL crates (`Cargo.toml`, `Cargo.lock`, `app/pubspec.yaml`, `app/pubspec.lock`).
- **Decisions & Deferred Items:**
  - `deny.toml` configuration for automated `cargo deny check licenses` in CI will be added alongside Stage 2/Stage 12 CI checks.
- **Risks & Limitations:**
  - Note that `perft_deep_release_benchmarks` (`27.22s`) was verified in `--release` during Subphase 1.3; `movegen.rs` was unchanged in Subphases 1.4–1.5.
- **Next Proposed Subphase (Awaiting Approval):** Stage 2 → Phase 2.1 → **Subphase 2.1** (*`flutter_rust_bridge` Bindings & App State/Epoch Coordinator*).

---

## [2026-12-02] Stage 2 → Phase 2.1 → Subphase 2.1 — Typed C-ABI / WASM Bridge (`ADR-0006`) & App State/Epoch Coordinator

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Stage 1 (Approved) + User Approval of `ADR-0006`
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~17 minutes
- **Acceptance Criteria:**
  - [x] `ADR-0006` documented (user-approved lean typed C-ABI + WASM linear-memory JSON DTO bridge amending `ADR-0001`), `docs/adr/README.md`, `LICENSES.md`, and `.github/workflows/ci.yml` updated.
  - [x] `crates/studio_ffi` implemented (`dto.rs` & `service.rs` with `#![forbid(unsafe_code)]`, `ffi_exports.rs` with isolated `// SAFETY:` C-ABI & WASM linear-memory exports, `serde`/`serde_json` `MIT OR Apache-2.0`).
  - [x] Dart typed bridge (`app/lib/src/bridge/`) implemented (`bridge_models.dart`, `studio_bridge.dart`, `studio_bridge_native.dart` via `dart:ffi`, `studio_bridge_web.dart` via `dart:js_interop` + `app/web/wasm_bridge.js`), with zero chess rules in Dart.
  - [x] `GameSessionController` (`app/lib/src/state/game_session_controller.dart`) implemented with strict epoch forwarding, isolated `PreviewLayerState`, undo/redo/jumpToNode, and PGN loading.
  - [x] Live Rust FFI Dart tests (`app/test/bridge_coordinator_test.dart`) and Web release bundle (`app/assets/wasm/studio_ffi.wasm` -> `app/build/web/assets/assets/wasm/studio_ffi.wasm`) verified.
  - [x] Independent QA (`qa-reviewer`, `PASS / APPROVED`) and Security/Licensing (`security-licensing-auditor`, `PASS`) audits completed.
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code 0).
  - `cargo clippy --all-targets -- -D warnings`: Passed (0 warnings).
  - `cargo test --workspace`: Passed (`44` passed, `0` failed, `1` deep release Perft ignored in debug mode).
  - `cargo build --release -p studio_ffi`: Built `target/release/studio_ffi.dll` cleanly.
  - `cargo build --release --target wasm32-unknown-unknown -p studio_ffi`: Built `studio_ffi.wasm` (`322,457` bytes copied to `app/assets/wasm/studio_ffi.wasm`).
  - `flutter analyze` (in `app/`): `No issues found! (ran in 21.3s)`.
  - `flutter test --reporter expanded` (in `app/`): `5 passed; All tests passed!` (4 live Rust `studio_ffi.dll` integration tests + 1 widget test).
  - `flutter build web --release` (in `app/`): `√ Built build\web` in `37.7s` (`app/build/web/assets/assets/wasm/studio_ffi.wasm` verified `322,457` bytes).
  - `cargo audit`: Passed (`0` vulnerabilities across 16 Cargo dependencies / 1,594 advisories; all 11 added crates verified permissive `MIT`/`Apache-2.0`/`Unlicense`/`Unicode-3.0`).
- **Decisions & Deferred Items:**
  - `ADR-0006` adopted with user approval: replaced `flutter_rust_bridge` codegen with zero-CLI-dependency `C-ABI + WASM + serde_json`.
  - Minor polish notes from QA (`history` log semantics vs active-line moves, `applyMoveWithEpoch` preview clearing, headless Chrome WASM smoke test) and Security (`isize::MAX` guard in `read_utf8_slice`, `unsafe extern "C"` on all pointer-taking FFI fns) tracked for Stage 2.2/2.3 hardening.
- **Risks & Limitations:**
  - Web WASM bridge (`studio_bridge_web.dart` + `wasm_bridge.js`) was verified by static analysis (`flutter analyze`), `flutter build web --release`, and asset placement; live browser JS execution test is not yet automated in `flutter test`.
- **Next Proposed Subphase (Awaiting Approval):** Stage 2 → Phase 2.1 → **Subphase 2.2** (*Custom Vector Pieces, Board Canvas, Themes & Accessibility Palettes*).


---

## [2026-12-02] Stage 2 → Phase 2.1 → Subphase 2.2 — Custom Vector Pieces, Board Canvas, Themes & Accessibility Palettes

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 2.1 (Approved)
- **Estimated Timebox:** 120 minutes (Large)
- **Actual Active Time Spent:** ~22 minutes
- **Acceptance Criteria:**
  - [x] Pure-Flutter 2D vector chess pieces implemented in `app/lib/src/board/vector_piece_painter.dart` (`VectorPieceWidget` + `VectorPiecePainter`) supporting all 6 piece kinds × 2 colors across `classicStaunton` and `minimalGeometric` styles.
  - [x] Pure visual coordinate projection implemented in `app/lib/src/board/board_coordinates.dart` (`algebraicToGrid`, `gridToAlgebraic`, `isLightSquareGrid`, `fileLabelForColumn`, `rankLabelForRow`) with zero chess rules in Dart.
  - [x] All 8 built-in themes & accessibility palettes implemented in `app/lib/src/board/board_theme.dart` (`classic`, `wooden`, `marble`, `minimal`, `dark`, `light`, `highContrast`, `colorblindSafe` with `woodGrain`/`marbleVein` procedural textures, WCAG `contrastRatio`, and dynamic `previewBadgeText`).
  - [x] `ChessBoardView` implemented in `app/lib/src/board/chess_board_widget.dart` driven strictly by `BoardSnapshotDto`, keyed by persistent `ValueKey<int>(piece.pieceId)`, with `insideCorners` / `outsideFrame` / `hidden` coordinates, board flip, check/selection/last-move/legal highlights, per-square `Semantics`, and bounded top-frame `Preview Mode` badge.
  - [x] Responsive `StudioShell` implemented in `app/lib/src/ui/studio_shell.dart` and wired in `app/lib/main.dart` across mobile (`< 600dp`), tablet (`600–899dp`), and desktop (`>= 900dp`), including `preview.activeSnapshot` routing and honest unavailable-bridge error/retry fallback.
  - [x] Widget, theme/WCAG-contrast, piece gallery, board flip, in-check/capture, responsive breakpoint, bridge-error fallback, and visual golden tests (`app/test/board_canvas_test.dart`, `app/test/widget_test.dart`, `app/test/goldens/board_classic_and_high_contrast.png`) verified + independent `qa-reviewer` (`PASS / APPROVED`).
- **Verification / Evidence:**
  - `flutter analyze` (in `app/`): `No issues found!` (`2.8s` our run; `2.1s` `qa-reviewer` independent run).
  - `flutter test --reporter expanded` (in `app/`): `15 passed, 0 failed` (`10` in `board_canvas_test.dart` including golden match, `4` in `bridge_coordinator_test.dart`, `1` in `widget_test.dart`), matching `qa-reviewer` (`flutter test -j 1 --reporter expanded`, `15/15` passed).
  - `flutter build web --release` (in `app/`): `Wasm dry run succeeded.` and `√ Built build\web` in `41.7s`.
  - Visual golden verification (`app/test/goldens/board_classic_and_high_contrast.png`) inspected directly by both implementer and `qa-reviewer`.
- **Decisions & Deferred Items:**
  - Refined `darkSquare` / `lightSquare` / `blackPieceStroke` across themes (`classic`, `wooden`, `marble`, `dark`) and added `StudioBoardTheme.previewBadgeText` so every text/coordinate/preview-badge pair enforces `>= 4.5:1` WCAG AA contrast and `dark` black piece outlines meet `>= 3.0:1`.
  - Transaction-synced piece movement animations, drag/drop/keyboard interaction, promotion picker, Visual Clarity Mode dimmings/overlays, and sound themes remain scoped for **Subphase 2.3**.
- **Risks & Limitations:**
  - `darkTheme.blackPieceFill` vs `darkSquare` contrast relies on the high-contrast `#AAB3C0` outer stroke (`5.57:1`) and `#D1D7E0` inner detailing; no issues flagged in visual inspection.
- **Next Proposed Subphase (Awaiting Approval):** Stage 2 → Phase 2.1 → **Subphase 2.3** (*Transaction-Synced Animations, Input Modes, Audio & Visual Clarity Mode*).


---

## [2026-12-02] Stage 2 → Phase 2.1 → Subphase 2.3 — Transaction-Synced Animations, Input Modes, Audio & Visual Clarity Mode

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 2.2 (Approved)
- **Estimated Timebox:** 120 minutes (Large)
- **Actual Active Time Spent:** ~16 minutes
- **Acceptance Criteria:**
  - [x] `BoardAnimationPlan` & `AnimationSpeedPreset` (`instant` 0ms, `fast` 90ms, `normal` 160ms, `slowStudy` 450ms) implemented in `app/lib/src/board/board_animation_state.dart` driving exact `MovedDeltaDto`, `CastlingRookMovedDeltaDto`, `CapturedDeltaDto`, `EnPassantCapturedDeltaDto`, `PromotedDeltaDto`, and `RestoredDeltaDto` transitions in `app/lib/src/board/chess_board_widget.dart`, with mid-animation interruption snapping (zero ghost pieces) and OS reduced-motion (`MediaQuery.disableAnimations`) support.
  - [x] Interactive click/tap, lifted drag-and-drop, keyboard cursor (`Arrow` keys + `Enter`/`Space` + `Escape`), inline file-anchored `PromotionPickerOverlay` (`Q/R/B/N`, keyboard shortcuts `1-4`/`Q/R/B/N`/`Escape`), and Quick UCI move entry implemented with zero chess rules in Dart.
  - [x] Screen-reader move descriptions (`describeCommittedTransition` in `app/lib/src/board/move_announcement.dart`) wired via `SemanticsService.sendAnnouncement` alongside `Semantics(container: true)` per square.
  - [x] Built-in audio themes (`woodThud`, `softFelt`, `crispDigital`, `muted`) and all 6 semantic cues (`move`, `capture`, `check`, `castle`, `promotion`, `illegal`) implemented in `app/lib/src/audio/board_sound_service.dart`, `board_sound_sink_web.dart` (`dart:js_interop` Web Audio), and `board_sound_sink_stub.dart` with zero external pub dependencies.
  - [x] Visual Clarity Mode (`V` keyboard shortcut + AppBar/panel toggles + restore pill), Undo/Redo/Reset controls, speed selector, and sound selector wired cleanly in `app/lib/src/ui/studio_shell.dart` and `app/lib/main.dart`.
  - [x] Interaction, delta animation, interruption, reduced-motion, audio, Visual Clarity, and promotion golden tests (`app/test/board_interaction_test.dart`, `app/test/goldens/board_promotion_picker.png`) verified + independent `qa-reviewer` (`PASS / APPROVED`).
- **Verification / Evidence:**
  - `flutter analyze` (in `app/`): `No issues found!` (`2.6s` our run; `2.2s` `qa-reviewer` independent run).
  - `flutter test --reporter expanded` (in `app/`): `23 passed, 0 failed` (`10` in `board_canvas_test.dart`, `8` in `board_interaction_test.dart` including `board_promotion_picker.png` golden, `4` in `bridge_coordinator_test.dart`, `1` in `widget_test.dart`), confirmed by `qa-reviewer` (`flutter test -j 1 --reporter expanded`, `23/23` passed).
  - `flutter build web --release` (in `app/`): `Wasm dry run succeeded.` and `√ Built build\web` in `42.0s`.
  - Visual golden verification (`app/test/goldens/board_promotion_picker.png` & `board_classic_and_high_contrast.png`) inspected cleanly by both implementer and `qa-reviewer`.
- **Decisions & Deferred Items:**
  - Implemented zero-dependency synthesized audio (`AudioContext` via `dart:js_interop` on Web + `SystemSound` fallback on native + deterministic PCM sample synthesis) to keep licensing strictly permissive and cross-platform builds dependency-free.
  - Minor polish note from QA (`_lastSoundEpoch = null` when `controller.lastTransition` becomes null externally) can be folded cleanly into Stage 3 controller integration.
- **Risks & Limitations:**
  - Live browser audio playback requires a user gesture to unlock `AudioContext` in Chrome/Safari per standard browser autoplay policy; tested via headless Web build + `BoardSoundService` & `_RecordingSoundSink` tests.
- **Next Proposed Subphase (Awaiting Approval):** Stage 3 → Phase 3.1 → **Subphase 3.1** (*Stockfish / UCI Sidecar Boundary, Process/Worker Transport, Bounded Output & Epoch Guard*).


---

## [2026-12-02] Stage 3 → Phase 3.1 → Subphase 3.1 — `engine_uci` Crate (Desktop/Android Subprocess & Web WASM Worker)

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Stage 2 (Approved)
- **Estimated Timebox:** 120 minutes (Large)
- **Actual Active Time Spent:** ~24 minutes
- **Acceptance Criteria:**
  - [x] `crates/engine_uci` implemented (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`) covering `types.rs` (`NormalizedScore`, `WinDrawLoss`, `PvLine`, `EngineEvaluation`, `EngineOptions`, `SearchRequest`, `EngineState`, `EngineError`, `EngineStatusReport`), `parser.rs` (bounded `parse_uci_line`, `sanitize_fen` via `chess_core::parse_fen`/`to_fen`, `uci_pv_to_san` via `chess_core::GameSession`, ASCII-guarded `parse_uci_move_token`), `machine.rs` (`UciStateMachine` enforcing non-overlapping `go`, latest-wins queued search, stale `Stopping` discard, `cancel_stale_epoch`, `5000ms` handshake watchdog, `500ms` stop watchdog), and `process.rs` (`#[cfg(not(target_arch = "wasm32"))]` `NativeUciEngine`, `validate_binary_path`, `discover_stockfish_binary`, zero shell wrappers, iOS `UnsupportedPlatform` guard, `MAX_UCI_LINE_BYTES` bounded reader).
  - [x] `crates/studio_ffi` extended cleanly (`src/engine_service.rs`, `src/ffi_exports.rs`) with `studio_ffi_engine_*` native C-ABI endpoints, `studio_wasm_uci_*` linear-memory WASM endpoints sharing `engine_uci::UciStateMachine`, and `isize::MAX` slice guard in `read_utf8_slice`.
  - [x] Dedicated WebWorker (`app/web/stockfish_worker.js`), `wasm_bridge.js` bindings, and Flutter/Dart engine layer (`app/lib/src/engine/engine_models.dart`, `engine_service.dart`, `engine_service_native.dart`, `engine_service_web.dart`, `engine_controller.dart`) implemented with 80ms rapid-scrub debounce, strict `(sessionId, stateEpoch)` filtering, and honest `BinaryNotFound` / `Engine Unavailable` reporting.
  - [x] Rust integration tests (`crates/engine_uci/tests/uci_protocol_tests.rs`, `5` tests), `studio_ffi` tests (`3` tests), and Flutter engine bridge tests (`app/test/engine_bridge_test.dart`, `2` tests) implemented and verified.
  - [x] Independent QA (`qa-reviewer`, `PASS / APPROVED`) and Security/Licensing (`security-licensing-auditor`, `PASS / APPROVED`) audits passed cleanly after resolving `(sessionId, stateEpoch)` cross-session filtering and non-ASCII UTF-8 PV token boundary slicing.
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code `0`).
  - `cargo clippy --all-targets -- -D warnings` & `cargo clippy --target wasm32-unknown-unknown -- -D warnings`: Passed (`0` warnings/errors).
  - `cargo test --workspace`: Passed (`49` passed, `0` failed, `1` ignored deep release Perft).
  - `cargo build --release -p studio_ffi` & `cargo build --release --target wasm32-unknown-unknown -p studio_ffi`: Built `studio_ffi.dll` and updated `app/assets/wasm/studio_ffi.wasm` cleanly.
  - `cargo audit`: Passed (`1,594` advisories loaded, `0` vulnerabilities across 16 Cargo dependencies; zero GPL/AGPL crates added).
  - `flutter analyze` (`app/`): `No issues found!` (`2.7s` `qa-reviewer`; `2.5s` `security-licensing-auditor`).
  - `flutter test --reporter expanded` (`app/`): `25 passed, 0 failed` (`10` `board_canvas_test.dart`, `8` `board_interaction_test.dart`, `4` `bridge_coordinator_test.dart`, `2` `engine_bridge_test.dart`, `1` `widget_test.dart`).
  - `flutter build web --release` (`app/`): `Wasm dry run succeeded.` and `√ Built build\web` in `33.5s`.
- **Decisions & Deferred Items:**
  - Shared `engine_uci::UciStateMachine` across both OS subprocesses (`NativeUciEngine`) and WebAssembly Workers (`studio_wasm_uci_*` + `app/web/stockfish_worker.js`) so protocol state, score/WDL perspective normalization, and `chess_core` SAN conversion live in a single authoritative Rust crate.
  - Live Evaluation Bar, Multi-PV inspector lines, tactical/best-move/threat arrows, and null-move threat search orchestration are scoped for **Subphase 3.2**.
- **Risks & Limitations:**
  - Host test environment does not pre-install a `stockfish` executable or `stockfish.wasm` asset; live engine connection fails gracefully with `BinaryNotFound` (`Engine Unavailable`), while protocol handshake, Multi-PV normalization, SAN conversion, watchdog timers, and stream I/O are verified via `uci_protocol_tests.rs` and `engine_service` loopback tests.
- **Next Proposed Subphase (Awaiting Approval):** Stage 3 → Phase 3.1 → **Subphase 3.2** (*Analysis Mode UI: Eval Bar, Multi-PV Lines, Arrows & Threats*).


---

## [2026-12-02] Stage 3 → Phase 3.1 → Subphase 3.2 — Analysis Mode UI: Eval Bar, Multi-PV Lines, Arrows & Threats

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 3.1 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~18 minutes
- **Acceptance Criteria:**
  - [x] Null-move threat FEN generator (`null_move_fen` in `crates/engine_uci/src/parser.rs`) and authoritative Position Editor validator (`handle_null_move_fen`, `handle_validate_position_fen` in `crates/studio_ffi/src/engine_service.rs` & `ffi_exports.rs`) wired cleanly across native FFI and Web WASM (`app/web/wasm_bridge.js`, `app/lib/src/bridge/`).
  - [x] Configurable board arrow overlay (`app/lib/src/board/board_arrows.dart` + `ChessBoardView`) supporting `best` (solid teal), `candidate` (emerald), `alternative` (amber), `threat` (dashed crimson/coral), and `defense` (cobalt + destination ring) with color-independent pattern differentiation.
  - [x] Smooth `EvalBarWidget` (`app/lib/src/analysis/eval_bar_widget.dart`) using calibrated sigmoid `1 / (1 + exp(-0.00368208 * cp))`, flip orientation alignment, and honest `N/A` neutral state when disconnected.
  - [x] `EngineController` (`app/lib/src/engine/engine_controller.dart`) extended with configurable Multi-PV (`1/3/5`), arrow layer toggles, and automatic dual-purpose null-move threat search (`Depth(10)`) upon primary search completion without overwriting primary eval.
  - [x] `AnalysisPanelWidget`, `PositionEditorDialog` (enforcing FIDE legality strictly via Rust `chess_core::parse_fen`), and `StudioShell` inspector tabbing (`Board` / `Analysis` + `Edit`) implemented with zero chess rules in Dart.
  - [x] Analysis, threat, configurable arrow, legal position editor, and golden visual tests (`app/test/analysis_mode_test.dart`, `app/test/goldens/analysis_arrows_and_eval.png`) verified + independent `qa-reviewer` (`PASS / APPROVED`).
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code `0`).
  - `cargo clippy --all-targets -- -D warnings`: Passed (`0` warnings/errors).
  - `cargo test --workspace`: Passed (`50` passed, `0` failed, `1` ignored deep release Perft).
  - `flutter analyze` (`app/`): `No issues found!` (`2.4s` our run; `2.1s` `qa-reviewer`).
  - `flutter test --reporter expanded` (`app/`): `29 passed, 0 failed` (`4` `analysis_mode_test.dart` including golden snapshot, `10` `board_canvas_test.dart`, `8` `board_interaction_test.dart`, `4` `bridge_coordinator_test.dart`, `2` `engine_bridge_test.dart`, `1` `widget_test.dart`), confirmed by `qa-reviewer` (`29/29`).
  - `flutter build web --release` (`app/`): `Wasm dry run succeeded.` and `√ Built build\web` in `39.2s`.
- **Decisions & Deferred Items:**
  - Enforced Position Editor FIDE legality and null-move threat FEN synthesis solely inside Rust (`chess_core` + `engine_uci`), adding zero chess logic in Dart.
  - Structural positional/tactical detectors (`analysis_core` attack/defense maps, pins/forks/skewers, hanging pieces, Position X-Ray) are scoped for **Subphase 3.3**.
- **Risks & Limitations:**
  - Live Stockfish evaluations remain dependent on a user/distribution-provided binary or `stockfish.wasm` bundle; when absent, `EvalBarWidget` and `AnalysisPanelWidget` display honest `N/A` / `Engine Unavailable` states.
- **Next Proposed Subphase (Awaiting Approval):** Stage 3 → Phase 3.2 → **Subphase 3.3** (*`analysis_core` Structural Detectors & Board Heatmaps/X-Ray*).



---

## [2026-12-02] Stage 3 → Phase 3.2 → Subphase 3.3 — `analysis_core` Structural Detectors & Board Heatmaps/X-Ray

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 3.2 (Approved)
- **Estimated Timebox:** 120 minutes (Large)
- **Actual Active Time Spent:** ~28 minutes
- **Acceptance Criteria:**
  - [x] `crates/analysis_core` (`#![forbid(unsafe_code)]`) implemented (`types.rs`, `heatmaps.rs`, `motifs.rs`, `structure.rs`, `lib.rs`) covering 64-square attack/defense/net-control maps, vulnerability scores, exact least-valuable-attacker negamax SEE with X-ray ray revelation (`evaluate_square_exchange`, skipping `King` capture targets), hanging pieces, absolute/relative pins, forks, skewers, discovered attacks/checks, aligned slider batteries, pawn structure (`isolated`, `doubled`, `backward`, `passed`, `pawn_islands`, `outposts`, `weak_squares`), non-engine king safety (`pawn_shield_count`, `open_files_near_king`, `attacker_zone_hits`, `safety_score`), and legal piece mobility via `chess_core::generate_legal_moves`.
  - [x] `analyze_position` / `handle_analyze_position` exposed cleanly across `crates/studio_ffi` (native C-ABI `studio_ffi_analyze_position` + WASM `studio_wasm_analyze_position`), `app/web/wasm_bridge.js`, and Dart (`app/lib/src/analysis/xray_models.dart`, `app/lib/src/bridge/studio_bridge*.dart`) with zero chess rules in Dart.
  - [x] Toggleable `HeatmapMode` overlays (`off`, `attackControl`, `vulnerability`, `mobility`) with collision-free top-right numeric badges & non-color-only motif rings rendered in `app/lib/src/board/board_heatmap.dart` and `app/lib/src/board/chess_board_widget.dart`.
  - [x] `XRayPanelWidget` (`app/lib/src/analysis/xray_panel_widget.dart`) wired into `StudioShell` (`app/lib/src/ui/studio_shell.dart`) with explicit non-engine Material Balance card, interactive motif/SEE/structure square highlights, and full Visual Clarity Mode separation.
  - [x] Rust integration tests (`crates/analysis_core/tests/structural_tests.rs`, `4` tests), `studio_ffi` unit tests (`3` tests), Flutter FFI/widget/UI tests (`app/test/xray_heatmap_test.dart`, `3` tests including golden `app/test/goldens/board_heatmap_xray.png`), and independent `qa-reviewer` re-review (`PASS / APPROVED`) verified.
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code `0`).
  - `cargo clippy --workspace --all-targets -- -D warnings` & `cargo clippy -p studio_ffi -p analysis_core --target wasm32-unknown-unknown -- -D warnings`: Passed (`0` warnings/errors).
  - `cargo test --workspace`: Passed (`54` passed, `0` failed, `1` ignored deep release Perft).
  - `cargo audit`: Passed (`1,594` advisories, `0` vulnerabilities across 16 Crate dependencies).
  - `flutter analyze` (`app/`): `No issues found!`.
  - `flutter test -j 1 --reporter expanded` (`app/`): `32 passed, 0 failed` (`3` in `xray_heatmap_test.dart` including `board_heatmap_xray.png` golden snapshot, plus all 29 prior Stage 2–3.2 tests).
  - `flutter build web --release` (`app/`): `Wasm dry run succeeded.` and `√ Built build\web` with updated `app/assets/wasm/studio_ffi.wasm` (`501,132` bytes).
- **Decisions & Deferred Items:**
  - Filtered `AnalysisPieceKind::King` out of `exchanges` and `vulnerability_score` in `crates/analysis_core/src/heatmaps.rs` per QA review so SEE breakdown stays strictly focused on capturable pieces.
  - Interactive branching variation tree, isolated What-If exploration layer, before/after comparison, and position time machine remain scoped for **Subphase 3.4**.
- **Risks & Limitations:**
  - `analyzePosition` currently evaluates statically in Rust `analysis_core` (sub-millisecond) on active FEN changes and does not fabricate Stockfish evaluations; live Web browser WASM execution remains validated via Rust WASM clippy/compilation and `flutter build web --release` dry-run rather than live headless Chrome DOM runner.
- **Next Proposed Subphase (Awaiting Approval):** Stage 3 → Phase 3.2 → **Subphase 3.4** (*Interactive Variation Tree, What-If Layer & Position Time Machine*).



---

## [2026-12-02] Stage 3 → Phase 3.2 → Subphase 3.4 — Interactive Variation Tree, What-If Layer & Position Time Machine (Stage 3 Complete)

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 3.3 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~15 minutes
- **Acceptance Criteria:**
  - [x] `crates/chess_core/src/session.rs` extended cleanly with read-only `nodes(&self) -> &[VariationNode]` accessor and epoch-guarded, order-deduplicated `set_nags(&mut self, expected_epoch, target, nags)`.
  - [x] Synchronized variation tree DTOs (`VariationNodeDto`, `VariationTreeDto`, `SessionTreeSnapshotDto`) and tree endpoints (`get_variation_tree`, `promote_variation`, `delete_variation`, `set_node_comment`, `set_node_nags`) implemented across `crates/studio_ffi` (native `pub unsafe extern "C"` for pointer-taking C-ABI fns + `studio_wasm_*`), `app/web/wasm_bridge.js`, and Dart (`app/lib/src/bridge/`).
  - [x] `GameSessionController` (`app/lib/src/state/game_session_controller.dart`) extended with synchronized `variationTree`, tree mutation methods, and interactive isolated `PreviewLayerState` (`stepPreviewMove`, `undoPreviewStep`, `activeLegalMoves`, `lastTransition`) preserving `GameSession` epoch isolation.
  - [x] `VariationTreePanelWidget` (`app/lib/src/analysis/variation_tree_panel.dart`) and `StudioShell` (`app/lib/src/ui/studio_shell.dart`) `Tree` tab implemented with collapsible branching subtrees, mainline promotion, branch deletion, `!/?/!!/??/!?/?!` NAG toggles, inline comments, PGN study loader, isolated What-If exploration on the board, Before/After comparison metrics + Peek Before board toggle, and Position Time Machine slow-motion replay (`Slow 650ms` / `Study 450ms` / `Normal 220ms`) with safe `dispose()` timer cleanup.
  - [x] End-to-end Rust FFI & Flutter UI/golden tests (`crates/studio_ffi/src/lib.rs`, `app/test/variation_time_machine_test.dart`, `app/test/goldens/variation_tree_time_machine.png`) verified + independent `qa-reviewer` re-review (`PASS / APPROVED`).
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code `0`).
  - `cargo clippy --workspace --all-targets -- -D warnings` & `cargo clippy -p studio_ffi --target wasm32-unknown-unknown -- -D warnings`: Passed (`0` warnings/errors).
  - `cargo test --workspace`: Passed (`54` passed, `0` failed, `1` ignored deep release Perft).
  - `cargo audit`: Passed (`1,594` advisories, `0` vulnerabilities across 16 Cargo dependencies).
  - `flutter analyze` (`app/`): `No issues found!`.
  - `flutter test -j 1 --reporter expanded` (`app/`): `34 passed, 0 failed` (`2` in `variation_time_machine_test.dart` including visual golden `variation_tree_time_machine.png`, plus all 32 prior Stage 2–3.3 tests).
  - `flutter build web --release` (`app/`): `Wasm dry run succeeded.` and `√ Built build\web` in `40.0s` (with `app/assets/wasm/studio_ffi.wasm`).
- **Decisions & Deferred Items:**
  - Before/After board peek and What-If board steps reuse Rust `validatePositionFen`, `analyzePosition`, and `previewFromSession` (`CommittedTransitionDto.legalMoves`) so zero FEN parsing or move legality logic exists in Dart.
  - Fixed `_buildDesktopLayout` width reservation in `app/lib/src/ui/studio_shell.dart` (`constraints.maxWidth - 472`) eliminating the `2.0px` `RenderFlex` overflow at square desktop aspect ratios.
  - Curriculum infrastructure, versioned lessons, guided board annotations, and interactive exercises begin in **Stage 4 → Subphase 4.1**.
- **Risks & Limitations:**
  - Live Web browser WASM DOM execution for the new tree endpoints is verified by WASM clippy, `studio_ffi.wasm` compilation, and `flutter build web --release` dry-run rather than an automated headless Chrome test runner.
- **Next Proposed Subphase (Awaiting Approval):** Stage 4 → **Subphase 4.1** (*Versioned Curriculum Schema, Lesson Player & Guided Board Annotations*).



---

## [2026-12-02] Stage 4 → Subphase 4.1 — Versioned Curriculum Schema, Lesson Player & Guided Board Annotations

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Stage 3 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~12 minutes
- **Acceptance Criteria:**
  - [x] Versioned JSON curriculum schema (`schema_version: "1.0.0"`, `MAX_CURRICULUM_JSON_BYTES = 512 KiB`) and authoritative validator/compiler implemented in `crates/study_core/src/curriculum.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`): enforces tier `1..=10`, unique item IDs, checkpoint validity, FIDE-legal FEN via `chess_core::parse_fen`, algebraic squares via `Square::from_algebraic`, strict `"instructional_illustration"` provenance tag on guided steps, and replays every `auto_play_uci`, `solution_lines`, and `acceptable_alternatives` sequence through `chess_core::GameSession` (compiling pre-validated snapshots, `CommittedTransition` deltas, and SAN).
  - [x] Starter curriculum JSON bundle authored under `assets/curriculum/` (`manifest.json`, `t1_movement_01.json`, `t4_pins_01.json`, `t6_endgames_01.json`) and embedded/verified by `study_core::builtin_curriculum_modules()`.
  - [x] Exposed `list_builtin_curriculum` and `compile_curriculum_module` across `crates/studio_ffi` (`curriculum_service.rs`, C-ABI `pub unsafe extern "C"` for pointer inputs + `studio_wasm_*`), `app/web/wasm_bridge.js`, and Dart (`app/lib/src/curriculum/curriculum_models.dart`, `app/lib/src/bridge/`).
  - [x] Added distinct `BoardArrowLayer.instructional` (`Instructional Illustration`, indigo `#4F46E5`) in `app/lib/src/board/board_arrows.dart` and interactive `LessonPlayerWidget` (`app/lib/src/curriculum/lesson_player_widget.dart`) wired into `StudioShell` `Learn` tab with module switcher, metadata/prerequisites/concept tags, Prev/Play Move/Next/Auto-Play/Restart controls driving animated deltas & guided board highlights, and Visual Clarity suppression.
  - [x] Rust integration tests (`crates/study_core/tests/curriculum_tests.rs`, `2` tests), `studio_ffi` test assertions, Flutter FFI/UI/golden tests (`app/test/curriculum_lesson_player_test.dart`, `3` tests including `lesson_player_guided_demo.png` golden), and independent `qa-reviewer` audit (`PASS / APPROVED`) completed.
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code `0`).
  - `cargo clippy --workspace --all-targets -- -D warnings` & `cargo clippy -p studio_ffi -p study_core --target wasm32-unknown-unknown -- -D warnings`: Passed (`0` warnings/errors).
  - `cargo test --workspace`: Passed (`56` passed, `0` failed, `1` ignored deep release Perft).
  - `cargo audit`: Passed (`1,594` advisories, `0` vulnerabilities across 16 Cargo dependencies).
  - `flutter analyze` (`app/`): `No issues found!`.
  - `flutter test -j 1 --reporter expanded` (`app/`): `37 passed, 0 failed` (`3` in `curriculum_lesson_player_test.dart` including `lesson_player_guided_demo.png` golden, plus refreshed `variation_tree_time_machine.png` and all 34 prior Stage 2–3.4 tests).
  - `flutter build web --release` (`app/`): `Wasm dry run succeeded.` and `√ Built build\web` in `40.7s` (with updated `app/assets/wasm/studio_ffi.wasm`).
- **Decisions & Deferred Items:**
  - Pre-compiling guided demonstration steps (`snapshot_before`, `transition`, SAN, validated arrows/highlights) in Rust `study_core` eliminates any need for FEN parsing or move legality checks in Dart.
  - Interactive exercise solving, progressive hint reveal, wrong-move diagnosis feedback (including validating `mistake_diagnoses` UCI keys against `item.fen` per QA note), and mastery checkpoints are scoped cleanly for **Subphase 4.2**.
- **Risks & Limitations:**
  - Live Web browser execution of the new `wasm_bridge.js` curriculum entrypoints is verified via WASM compilation/clippy and `flutter build web --release` dry-run rather than an automated headless Chrome DOM test runner.
- **Next Proposed Subphase (Awaiting Approval):** Stage 4 → **Subphase 4.2** (*Interactive Exercise Engine, Progressive Hints & Mastery Checkpoints*).



---

## [2026-12-02] Stage 4 → Subphase 4.2 — Interactive Exercise Engine, Progressive Hints & Mastery Checkpoints

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 4.1 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~18 minutes
- **Acceptance Criteria:**
  - [x] Validated and normalized `mistake_diagnoses` UCI keys inside `crates/study_core/src/curriculum.rs` (`compile_curriculum_module_json`), resolving Subphase 4.1 QA note.
  - [x] Implemented stateful `ExerciseSession` and `evaluate_checkpoint` in `crates/study_core/src/exercise.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`): backed by `chess_core::GameSession` for FIDE legality (never mutating board on illegal or wrong moves), matching `solution_lines` & `acceptable_alternatives` with automatic opponent reply transitions, progressive hint tiers with highlight squares, accuracy scoring, curated wrong-move diagnoses, and module checkpoint pass/accuracy grading.
  - [x] Extended bundled curriculum modules (`assets/curriculum/t4_pins_01.json`, `t6_endgames_01.json`) with FIDE-verified interactive exercises (`t4_pins_01_ex_1` pin + capture, `t6_endgames_01_ex_1` `a8=Q#` forced mate) and checkpoints alongside `t1_movement_01.json`.
  - [x] Exposed `start_exercise`, `submit_exercise_move`, `request_exercise_hint`, `destroy_exercise`, and `evaluate_checkpoint` across `crates/studio_ffi` (native `pub unsafe extern "C"` with `# Safety` docs + symmetric `studio_wasm_*`), `app/web/wasm_bridge.js`, and Dart (`app/lib/src/curriculum/curriculum_models.dart`, `app/lib/src/bridge/`).
  - [x] Extended `LessonPlayerWidget` (`app/lib/src/curriculum/lesson_player_widget.dart`) and `StudioShell` (`app/lib/src/ui/studio_shell.dart`) with `Guided Demo` vs `Practice & Checkpoint` sub-modes, live on-board interactive exercise solving, sequential animated learner + opponent auto-reply transitions, Hint reveal + highlight rings, feedback/diagnosis banner, Retry, and Checkpoint evaluation banner.
  - [x] Rust integration & FFI tests (`crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`), Flutter live FFI exercise/hint/diagnosis/checkpoint tests (`app/test/curriculum_lesson_player_test.dart`), and independent `qa-reviewer` audit (`PASS / APPROVED`) completed.
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code `0`).
  - `cargo clippy --workspace --all-targets -- -D warnings` & `cargo clippy -p studio_ffi -p study_core --target wasm32-unknown-unknown -- -D warnings`: Passed (`0` warnings/errors).
  - `cargo test --workspace`: Passed (`57` passed, `0` failed, `1` ignored deep release Perft).
  - `cargo audit`: Passed (`0` vulnerabilities across 16 Cargo dependencies).
  - `flutter analyze` (`app/`): `No issues found!`.
  - `flutter test -j 1 --reporter expanded` (`app/`): `38 passed, 0 failed` (`4` in `curriculum_lesson_player_test.dart`, plus all 34 Stage 2–3.4 tests).
  - `flutter build web --release` (`app/`): `Wasm dry run succeeded.` and `√ Built build\web` in `40.1s` (with `app/assets/wasm/studio_ffi.wasm`).
- **Decisions & Deferred Items:**
  - Pre-existing Stage 1 pointer C-ABI exports (`studio_ffi_exports.rs:74-181`) noted by QA for `# Safety` cleanup remain untouched outside Subphase 4.2 scope.
  - Visual Notation Explorer (`# + x = O-O e.p.`), Chess Encyclopedia, and interactive Concept Dependency Graph (DAG) are scoped for **Subphase 4.3**.
- **Risks & Limitations:**
  - Live Web browser execution of the WASM exercise/checkpoint endpoints is verified via WASM compilation/clippy and `flutter build web --release` dry-run rather than an automated headless Chrome test runner.
- **Next Proposed Subphase (Awaiting Approval):** Stage 4 → **Subphase 4.3** (*Visual Notation Explorer, Chess Encyclopedia & Concept Dependency Graph*).



---

## [2026-12-02] Stage 4 → Subphase 4.3 — Visual Notation Explorer, Chess Encyclopedia & Concept Dependency Graph (Stage 4 Complete)

- **Status:** `COMPLETED (Pending User Approval)`
- **Dependencies:** Subphase 4.2 (Approved)
- **Estimated Timebox:** 90 minutes (Medium)
- **Actual Active Time Spent:** ~12 minutes
- **Acceptance Criteria:**
  - [x] Implemented `crates/study_core/src/knowledge.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`, `#![warn(missing_docs)]`):
    - `build_concept_dag`: Kahn's topological sort verifying strict DAG acyclicity, rejecting missing prerequisites & self-loops, computing topological depth, `unlocks`, `unlocked`, and `completed` status dynamically.
    - `builtin_notation_symbols`: 8 curated Visual Notation entries (`x`, `+`, `#`, `O-O`, `O-O-O`, `=Q`, `e.p.`, `Rae1`) compiled through `chess_core::GameSession` with pre/post `BoardSnapshot`, exact animated `CommittedTransition`, validated `highlights`/`arrows`, and strict `"instructional_illustration"` provenance.
    - `builtin_encyclopedia_entries`: 5 offline verified articles across `Rules`, `Tactics`, `Strategy`, and `Endgames` with searchable tags, key takeaways, `related_module_id` deep-links, and validated illustrative snapshots.
  - [x] Exposed `get_study_atlas` across `crates/studio_ffi` (`curriculum_service.rs`, `studio_ffi_get_study_atlas` marked `pub unsafe extern "C"` with `# Safety` docs + `studio_wasm_get_study_atlas`), `app/web/wasm_bridge.js`, and Dart (`curriculum_models.dart`, `studio_bridge*.dart`).
  - [x] Implemented `NotationExplorerView`, `EncyclopediaExplorerView`, and `ConceptDagView` (`app/lib/src/curriculum/knowledge_explorer_widget.dart`) wired into `LessonPlayerWidget` (`Notation`, `Encyclopedia`, `Skill Graph` tabs) with dynamic prerequisite unlocking when checkpoints pass and one-click lesson deep-links.
  - [x] Rust integration & FFI tests (`crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`), Flutter E2E tests (`app/test/curriculum_lesson_player_test.dart`: `Ra8#` notation animation, Encyclopedia search, Skill Graph initial Lock -> Tier 1 checkpoint pass -> dynamic Unlock), updated golden `lesson_player_guided_demo.png`, and independent `qa-reviewer` audit (`PASS / APPROVED`) verified.
- **Verification / Evidence:**
  - `cargo fmt --check`: Passed (exit code `0`).
  - `cargo clippy --workspace --all-targets -- -D warnings` & `cargo clippy -p studio_ffi -p study_core --target wasm32-unknown-unknown -- -D warnings`: Passed (`0` warnings/errors).
  - `cargo test --workspace`: Passed (`58` passed, `0` failed, `1` ignored deep release Perft).
  - `cargo audit`: Passed (`0` vulnerabilities across 16 Cargo dependencies).
  - `flutter analyze` (`app/`): `No issues found!`.
  - `flutter test -j 1 --reporter expanded` (`app/`): `39 passed, 0 failed` (`5` in `curriculum_lesson_player_test.dart` including golden verification, plus all 34 prior Stage 2–3.4 tests).
  - `flutter build web --release` (`app/`): `Wasm dry run succeeded.` and `√ Built build\web` in `40.8s` (with `app/assets/wasm/studio_ffi.wasm`).
- **Decisions & Deferred Items:**
  - Normalized disambiguation notation example (`Rae1`) king square to `g8` so `Ra1-e1` outputs clean `Rae1` without check.
  - Comprehensive beginner-to-intermediate curriculum bundles (`Tier 1–6`) begin in **Stage 5 → Subphase 5.1**.
- **Risks & Limitations:**
  - Live Web browser DOM execution of the `wasm_bridge.js::getStudyAtlas` wrapper is verified by WASM clippy/compilation and `flutter build web --release` dry-run rather than an automated headless Chrome runner.
- **Next Proposed Subphase (Awaiting Approval):** Stage 5 → **Subphase 5.1** (*Tier 1–2 Content: Board, Piece Movement, Rules, Checkmates & Special Moves*).

## Stage 5 — Subphase 5.1 (Tier 1–2 Content: Board, Piece Movement, Rules, Checkmates & Special Moves)
- [x] Author `assets/curriculum/t1_board_basics_01.json` covering ranks/files/diagonals, coordinate fluency, piece values, and undefended material capture (`K+R vs K`)
- [x] Author `assets/curriculum/t1_pawns_and_captures_01.json` covering pawn 1/2-square pushes, blocked pawns, and forward-diagonal captures
- [x] Author `assets/curriculum/t2_check_and_defense_01.json` covering check recognition and all 3 legal defenses (capture, block, king move)
- [x] Author `assets/curriculum/t2_checkmates_01.json` covering back-rank mate, ladder mate, K+Q mate (`Qb7#`/`Qf8#`), and stalemate avoidance (`Qc7` trap)
- [x] Author `assets/curriculum/t2_special_moves_01.json` covering castling (`O-O`) and en passant capture (`exd6` / `dxc6`)
- [x] Register all 8 Tier 1–6 modules in `assets/curriculum/manifest.json` and `BUILTIN_CURRICULUM_JSONS` (`crates/study_core/src/curriculum.rs`)
- [x] Validate 100% of Tier 1–2 FENs, moves, guided demos (`instructional_illustration`), solutions, alternatives, and `mistake_diagnoses` against `chess_core` + update unit/widget/FFI tests & golden
- [x] Independent `qa-reviewer` audit & re-verification (`Verdict: PASS / APPROVED`) after fixing defending-king positions in `t1_board_basics_01_ex_1` and `t2_check_and_defense_01_ex_1`

## Stage 5 — Subphase 5.2 (Tier 3–4 Content: Opening Principles, Core Tactics & Pattern Recognition)
- [x] Author `assets/curriculum/t3_opening_principles_01.json` (center control, knight/bishop development, castling king safety vs premature `Qh5` / flank `g4`)
- [x] Author `assets/curriculum/t3_opening_traps_01.json` (early queen punishment, `Qxe5+` fork on undefended `e5`, Scholar's Mate `...g6` defense vs `...Nf6` mate blunder)
- [x] Author `assets/curriculum/t4_forks_and_skewers_01.json` (`Ba2+` skewer, `Nf6+` royal knight fork, and `d4` pawn fork)
- [x] Author `assets/curriculum/t4_discovered_and_deflection_01.json` (`Bc4+` discovered check, `Rxb7` back-rank deflection, and `Bxf6` removal of defender)
- [x] Author `assets/curriculum/t4_tactical_patterns_01.json` (`Rf8+` decoy sacrifice into `Ne6+` royal fork, `Qd8+` Queen double attack, and `Qxd8` back-rank combination)
- [x] Register all 13 modules symmetrically in `assets/curriculum/manifest.json` and `BUILTIN_CURRICULUM_JSONS` (`crates/study_core/src/curriculum.rs`) with 14 Concept DAG edges
- [x] Update Rust/FFI/Flutter test suites & `lesson_player_guided_demo.png` golden, rebuild native + WASM `studio_ffi` & Web release, and obtain `qa-reviewer` (`PASS / APPROVED`)

## Stage 5 — Subphase 5.3 (Tier 5–6 Content: Fundamental Strategy, Basic Calculation & Essential Endgames)
- [x] Author `assets/curriculum/t5_calculation_scan_01.json` covering CCT scan, 3v2 attacker-defender counting (`1. Bxe5 Nxe5 2. Rxe5 Rxe5 3. Qxe5`), pinned-knight pawn attack (`1. b4 Re8 2. bxc5`), and `zwischenzug` (`1. Re8+ Rxe8 2. Qxd6`)
- [x] Author `assets/curriculum/t5_calculation_tree_01.json` covering 5-ply forcing tree (`1. Rxe8+ Rxe8 2. Qxd8+ Rxd8 3. Rxd8#`), queen-shield non-check calculation (`1. Qxf8+ Kxf8 2. Re8#` vs `1. Re8`), and smothered mate (`1. Qg8+ Rxg8 2. Nf7#`)
- [x] Author `assets/curriculum/t6_pawn_structures_01.json` covering backward-pawn outposts (`1. Nd5 Kf8 2. Rc1`), IQP blockade (`1. Nd4`), and central pawn break (`8. c4` vs `8. b4` blunder)
- [x] Author `assets/curriculum/t6_piece_coordination_01.json` covering 7th-rank rook control (`1. Re7 Rb8 2. Kf2`), bad-vs-good bishop trade (`1. Ba3` vs `1. Bd2`), and quiet back-rank prophylaxis (`1. h3`/`g3`/`f3`/`h4` vs `1. Qxa7 Rd1#`)
- [x] Author `assets/curriculum/t6_opposition_endgames_01.json` covering direct king opposition (`1. Ke6 Kf8 2. Kd7`), 6th-rank key-square king lead (`1. Kd6`/`1. Kf6` vs `1. e5` draw), and key-square outflank (`1. Kd6 Ke8 2. Ke6` vs `1. e6+`)
- [x] Register all 18 modules symmetrically in `assets/curriculum/manifest.json` and `BUILTIN_CURRICULUM_JSONS` (`crates/study_core/src/curriculum.rs`) with acyclic Concept DAG (18 nodes, 20 edges)
- [x] Verify Rust workspace (58 passed), native + WASM `studio_ffi`, Flutter analyzer & test suite (39/39), Web release build, and independent `qa-reviewer` (`PASS / APPROVED`)

## Stage 6 — Subphase 6.1 (Advanced Tactical Combinations & Pawn-Break / Quiet-Move / Forced-Move Trainers)
- [x] Add specialized trainer coaching prompts (`trainer_initial_prompt`) and wrong-move fallbacks (`trainer_mistake_fallback`) in `crates/study_core/src/exercise.rs`
- [x] Add cross-module Trainer Mode Filter strip (`Module Drills`, `Pawn Breaks`, `Quiet Moves`, `Forced Moves`, `Combinations`) and `learn_trainer_kind_chip` badge in `app/lib/src/curriculum/lesson_player_widget.dart`
- [x] Author `assets/curriculum/t7_advanced_combinations_01.json` (clearance sacrifice `1. Ne7+ Kh8 2. Qxh7#` and Novotny interference `1. Nd7 Bxd7 2. Qd8+ Be8 3. Qxe8#` / `1... Rxd7 2. Re8#`)
- [x] Author `assets/curriculum/t7_pawn_break_trainer_01.json` (minority attack `1. b5 cxb5 2. Nxb5` and central fork pawn breaks `1. d5` & `1. e5`)
- [x] Author `assets/curriculum/t7_quiet_forced_drills_01.json` (`1. Qh6! f6 2. Ng5!` quiet double-threat, `1. Qf6!` non-check mate threat, and forced `1. c8=R!` stalemate-avoiding underpromotion)
- [x] Register all 21 modules symmetrically in `assets/curriculum/manifest.json` and `BUILTIN_CURRICULUM_JSONS` (`crates/study_core/src/curriculum.rs`, 21 DAG nodes / 25 edges)
- [x] Add E2E trainer filter + stalemate/underpromotion widget test in `app/test/curriculum_lesson_player_test.dart` (40/40 Flutter pass, 58/58 Rust pass, `qa-reviewer` `PASS / APPROVED`)

## Stage 6 — Subphase 6.2 (Positional Mastery: Weak Squares, Outposts, Imbalances & Prophylaxis)
- [x] Author `assets/curriculum/t8_weak_squares_outposts_01.json` (outpost transformation `1. Nd5 Nxd5 2. exd5`, `1. Nd5` + `Ne7+` hole occupation, and `1. a5!` light-square pawn fixation)
- [x] Author `assets/curriculum/t8_imbalances_01.json` (Bishop Pair center-opening `1. cxd5 Nxd5 2. Be4`, two-wing `1. Bf3 Nf6 2. Bxb7`, and opposite-colored bishop `1. Qg3` dark-square attack)
- [x] Author `assets/curriculum/t8_prophylaxis_01.json` (prophylactic clamp `1. a4 Rfd8 2. g4`, `1. a4` preventing `...b5`, and `1. h3` halting `...Bg4`/`...Ng4`)
- [x] Link `isolated_pawn` to `t6_pawn_structures_01` and add `bishop_pair` + `prophylaxis_rule` verified entries in `crates/study_core/src/knowledge.rs` (7 Encyclopedia entries total)
- [x] Register all 24 modules symmetrically in `assets/curriculum/manifest.json` and `BUILTIN_CURRICULUM_JSONS` (`crates/study_core/src/curriculum.rs`, 24 DAG nodes / 29 edges)
- [x] Update Rust/FFI/Flutter test expectations, rebuild native + WASM `studio_ffi`, verify 40/40 Flutter + 58/58 Rust tests & Web build, and obtain `qa-reviewer` (`PASS / APPROVED`)

## Stage 6 — Subphase 6.3 (Defensive-Resource Trainer & Complex Endgames: Rook, Minor Piece, Queen)
- [x] Add `Defense` trainer filter chip (`trainer_filter_defense`) in `app/lib/src/curriculum/lesson_player_widget.dart` and cap Concept DAG left indentation (`node.depth.clamp(0, 4) * 12.0`) in `app/lib/src/curriculum/knowledge_explorer_widget.dart` to eliminate deep-graph horizontal overflow
- [x] Author `assets/curriculum/t9_defensive_resources_01.json` covering desperado stalemate (`1. Re3+ Qxe3`), perpetual check (`1. Qh3+ Kg8 2. Qe6+`), and opposite-colored bishop fortress (`1. Bc5+` vs `1. Kc3`)
- [x] Author `assets/curriculum/t9_rook_endgames_01.json` covering Lucena 4th-rank Bridge (`1... Rd1+ 2. Rd4! Kb7 3. d8=Q`), Philidor 6th-rank defense (`1... Rc6` vs `1... Kf8`/`1... Rc1`), and rank-6 cut-off (`1. Rb6!`)
- [x] Author `assets/curriculum/t9_minor_queen_endgames_01.json` covering Queen cross-check simplification (`1. Qc4+ Qxc4+ 2. Kxc4`), wrong-color bishop corner draw (`1... Kh8!`), and minor-piece `1. Bf5 Kd5 2. Bc8` zugzwang
- [x] Add `lucena_bridge` and `fortress_defense` Encyclopedia entries in `crates/study_core/src/knowledge.rs` (9 total) and register all 27 modules symmetrically in `assets/curriculum/manifest.json` + `crates/study_core/src/curriculum.rs` (34 DAG edges)
- [x] Add Subphase 6.3 Defense filter + Philidor widget test, verify 58/58 Rust tests & 40/40 Flutter tests + `flutter build web --release`, and obtain `qa-reviewer` (`PASS / APPROVED`)


## Stage 7 — Subphase 7.1 (Pluggable Coach Adapter & Offline Engine-Grounded Explainer)
- [x] Implement pluggable `CoachAdapter` trait, `OfflineGroundedCoach`, `GroundedPvSummary`, `GroundedCoachFactSheet`, `CoachExplanationResponse`, `build_grounded_fact_sheet`, and `explain_position_with_adapter` in `crates/analysis_core/src/coach.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`) with strict `"structural_facts_only"` vs `"engine_grounded"` honesty tags
- [x] Expose `ExplainPositionRequestDto` and `handle_explain_position` across `crates/studio_ffi` (`engine_service.rs`, `ffi_exports.rs` `studio_ffi_explain_position` / `studio_wasm_explain_position`), `app/web/wasm_bridge.js`, and Dart bridge (`studio_bridge.dart`, `studio_bridge_native.dart`, `studio_bridge_web.dart`)
- [x] Implement Dart pluggable `CoachAdapter`, `OfflineEngineGroundedCoach`, `extractGenuinePvLines` (with `stateEpoch` stale-PV guard), `CoachAdapterRegistry`, and `CoachPanelWidget` wired into `StudioShell` (`inspector_tab_coach` + square highlights)
- [x] Add Rust Coach tests (`crates/analysis_core/tests/structural_tests.rs`, `crates/studio_ffi/src/lib.rs`), Flutter Coach FFI & widget tests (`app/test/coach_panel_test.dart`), and refresh affected side-panel goldens (`lesson_player_guided_demo.png`, `variation_tree_time_machine.png`) with visual inspection
- [x] Verify `cargo fmt --check`, strict native + WASM Clippy, `cargo test --workspace` (`60` passed, `1` ignored deep Perft), `cargo audit`, `flutter analyze` (0 issues), `flutter test -j 1` (`42/42` passed), `flutter build web --release`, and independent `qa-reviewer` (`PASS / APPROVED`)

## Stage 7 — Subphase 7.2 (Optional LLM Integration, Mistake Diagnosis & Candidate-Move Reasoning)
- [x] Implement `MoveQualityTag`, `CandidateMoveEvalInput`, `CandidateMoveDiagnosis`, `GroundedLlmPromptPayload`, `expected_win_pct_from_score`, `diagnose_candidate_move` (ephemeral `chess_core::GameSession` + before/after `analysis_core` diffs + `ENGINE_INTEGRATION.md` §6 win% calibration), and `build_llm_coach_prompt` in `crates/analysis_core/src/coach.rs` (`#![forbid(unsafe_code)]`)
- [x] Expose `handle_diagnose_candidate_move` and `handle_build_llm_coach_prompt` (`studio_ffi_diagnose_candidate_move`, `studio_ffi_build_llm_coach_prompt`, `studio_wasm_diagnose_candidate_move`, `studio_wasm_build_llm_coach_prompt`) across `crates/studio_ffi`, `app/web/wasm_bridge.js`, `app/lib/src/bridge/studio_bridge*.dart`, and `app/lib/src/coach/coach_models.dart`
- [x] Implement zero-dependency cross-platform HTTPS/localhost HTTP transports (`llm_transport_native.dart`, `llm_transport_web.dart`), `LlmEndpointConfig`, and strictly grounded `OptionalLlmCoachAdapter` (`llm_coach_adapter.dart`, preserving Rust `provenance_tag` & sanitizing squares `^[a-h][1-8]$`), plus Candidate Move / Mistake Reasoner and Optional LLM settings UI in `CoachPanelWidget` & `StudioShell`
- [x] Add Rust (`structural_tests.rs`, `studio_ffi/src/lib.rs`) and Flutter (`app/test/coach_panel_test.dart`) tests covering offline hanging-move checks, UCI `ΔW` blunder diagnosis, insecure HTTP rejection, hallucinated-square sanitization, and full UI workflows
- [x] Verify `cargo fmt --check`, strict native + WASM Clippy, `cargo test --workspace` (`61` passed, `1` ignored deep Perft), `cargo audit`, release native + WASM `studio_ffi` builds, `flutter analyze` (`0` issues), `flutter test -j 1` (`44/44` passed), `flutter build web --release`, and independent `qa-reviewer` (`PASS / APPROVED`)

## Stage 7 — Subphase 7.3 (Think-Like-a-GM Structured Workflow Mode — Stage 7 Complete)
- [x] Implement `GmCandidateMoveInput`, `OpponentReplyResource`, `GmCandidateOutcome`, `GmWorkflowInput`, `GmWorkflowReport`, `collect_opponent_resources`, and `evaluate_gm_thinking_workflow` (`Scan -> Candidates -> Opponent Resources -> Blunder Check`) in `crates/analysis_core/src/coach.rs` (`#![forbid(unsafe_code)]`)
- [x] Expose `handle_evaluate_gm_workflow` (`studio_ffi_evaluate_gm_workflow` & `studio_wasm_evaluate_gm_workflow`) across `crates/studio_ffi`, `app/web/wasm_bridge.js`, `app/lib/src/bridge/studio_bridge*.dart`, and `app/lib/src/coach/coach_models.dart`
- [x] Implement interactive 4-step `GmWorkflowPanel` (`app/lib/src/coach/gm_workflow_panel.dart`) inside `CoachPanelWidget` (`coach_mode_gm`) wired to `StudioShell` (`onCommitMove` via `GameSessionController.submitMove`), plus resolved Subphase 7.2 QA polish items (`25s` `AbortController` timeout in `llm_transport_web.dart`, `CoachAdapterRegistry.unregister`)
- [x] Add Rust (`structural_tests.rs`, `studio_ffi/src/lib.rs`) and Flutter FFI/widget (`coach_panel_test.dart`) tests covering Scholar's Mate `g8f6` -> `Qxf7#` blunder flagging, `g7g6` pass + live board commit, and square highlight toggling
- [x] Verify `cargo fmt --check`, strict native + WASM Clippy, `cargo test --workspace` (`62` passed, `1` ignored deep Perft), `cargo audit`, native + WASM `studio_ffi` release builds, `flutter analyze` (`0` issues), `flutter test -j 1` (`46/46` passed), `flutter build web --release` (including `--wasm` verified by QA), and independent `qa-reviewer` (`PASS / APPROVED`)

## Stage 8 — Subphase 8.1 (Playing Mode: Engine Opponents, Difficulty/Styles, Clocks & Pre-Move)
- [x] Implement `OpponentDifficultyPreset`, `OpponentPlayingStyle`, `StyledEngineMove`, and FIDE-validated Multi-PV line selection (`select_style_move_from_evaluation`) in `crates/engine_uci/src/playing.rs` (`#![forbid(unsafe_code)]`, zero fake blunders)
- [x] Expose `handle_select_style_move` (`studio_ffi_select_style_move` & `studio_wasm_select_style_move`) across `crates/studio_ffi`, `app/web/wasm_bridge.js`, `app/lib/src/bridge/studio_bridge*.dart`, and `.toJson()` serialization on `EngineEvaluationDto` / `PvLineDto`
- [x] Implement `ChessClockController` (`chess_clock.dart`, Bullet/Blitz/Rapid/Classical/Untimed with increment + flag detection), `PlayModeController` (`play_mode_controller.dart`), `PlayPanelWidget` + `PlayClockBar` across mobile, tablet, and desktop layouts, `analyseMode: false` search forwarding in `EngineController`, and zero-rule-duplication `QueuedPreMoveDto` handling in `ChessBoardView` + `StudioShell`
- [x] Add Rust (`uci_protocol_tests.rs`, `studio_ffi/src/lib.rs`) and Flutter (`app/test/play_mode_test.dart`) tests covering clocks/flags, Aggressive vs Solid style filtering, pre-move queueing & commit, `analyseMode: false` forwarding, tablet `PlayClockBar` responsiveness, resign, and honest offline Engine Unavailable reporting; refreshed affected side-panel goldens (`lesson_player_guided_demo.png`, `variation_tree_time_machine.png`)
- [x] Verify `cargo fmt --check`, strict native + WASM Clippy, `cargo test --workspace` (`63` passed, `1` ignored deep Perft), `cargo audit`, release native + WASM `studio_ffi` builds, `flutter analyze` (`0` issues), `flutter test -j 1` (`50/50` passed), `flutter build web --release`, and independent `qa-reviewer` re-verification (`PASS / APPROVED`)


## Stage 8 — Subphase 8.2 (Post-Game Review, Move Classification & Critical Moment Walkthrough)
- [x] Implement `build_post_game_review`, `win_pct_from_uci_score`, `move_accuracy_from_win_loss`, `ReviewedMoveClassification` (`Best..Blunder` + `Unreviewed`), `ReviewedSpecialTag` (`MissedWin`, `MissedDefense`), `SideReviewStats`, `MistakeDnaPatternSummary`, and authoritative `chess_core` terminal checkmate/stalemate/draw resolution for UCI `score mate 0` / empty terminal PVs in `crates/study_core/src/review.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`, never fabricates Accuracy% offline)
- [x] Expose `handle_evaluate_post_game_review` (`studio_ffi_evaluate_post_game_review` & `studio_wasm_evaluate_post_game_review`) across `crates/studio_ffi` (`curriculum_service.rs`, `ffi_exports.rs`), `app/web/wasm_bridge.js`, and Dart bridge (`studio_bridge*.dart`, `app/lib/src/review/review_models.dart`)
- [x] Implement isolated single-FEN `evaluateFenForReview` sweep on `EngineController`, `PostGameReviewController` (0-ply clean empty report, FEN-deduped sweep, generation cancellation, `jumpToNode` stepping), `PostGameReviewPanel`, and 1-click transitions from `PlayPanelWidget` (`play_open_review_button`) & `VariationTreePanelWidget` (`tree_open_review_button`) in `StudioShell`
- [x] Add Rust (`crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`) and Flutter (`app/test/post_game_review_test.dart`) tests covering 0-ply offline, engine-grounded classification/Accuracy%/Mistake DNA, Fool's Mate `mate 0` Black checkmate resolution, 1-click transition, and Critical Moment board jumps (`variation_time_machine_test.dart` updated with `ensureVisible` on line 256 keeping all goldens green)
- [x] Verify `cargo fmt --all -- --check`, strict native + WASM Clippy, `cargo test --workspace` (`64` passed, `1` ignored deep Perft), `cargo audit`, rebuilt release native + WASM `studio_ffi`, `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`55/55` passed), `flutter build web --release`, and independent `qa-reviewer` re-verification (`PASS / APPROVED`)


## Stage 8 — Subphase 8.3 (Visualization, Blindfold Chess & Chess Memory Trainer Labs — Stage 8 Complete)
- [x] Implement `build_builtin_visualization_labs`, `compute_knight_shortest_hops` (BFS over `chess_core::knight_attacks`), `check_knight_hop`, `check_square_color` (`chess_core::Square::is_light`), `grade_memory_reconstruction` (`chess_core::parse_fen`), and `chess_core::GameSession`-verified `BlindfoldLineChallenge` drills in `crates/study_core/src/labs.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`)
- [x] Expose `handle_get_visualization_labs`, `handle_check_knight_hop`, and `handle_grade_memory_reconstruction` (`studio_ffi_*` + `studio_wasm_*`) across `crates/studio_ffi` (`curriculum_service.rs`, `ffi_exports.rs`), `app/web/wasm_bridge.js`, and Dart bridge (`studio_bridge*.dart`, `app/lib/src/labs/labs_models.dart`)
- [x] Add `blindfoldHidePieces` to `ChessBoardView` (`app/lib/src/board/chess_board_widget.dart`) preserving coordinates, highlights, square taps, and accessibility semantics, and build `VisualizationLabsController` + `VisualizationLabsPanel` (`Coordinates`, `Knight Path`, `Memory Recall`, `Blindfold`) wired with global `blindfold_hide_pieces_toggle` & `open_labs_button` in `StudioShell`
- [x] Add Rust (`crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`) and Flutter FFI/widget tests (`app/test/visualization_labs_test.dart`) verifying FFI drills, Knight BFS obstacle rejection, Memory Recall grading, global blindfold piece hiding, and all 4 interactive Lab modes on `StudioShell`
- [x] Verify `cargo fmt --all -- --check`, strict native + WASM Clippy, `cargo test --workspace` (`65` passed, `1` ignored deep Perft), `cargo audit`, rebuilt release native + WASM `studio_ffi`, `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`57/57` passed), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`)


## Stage 9 — Subphase 9.1 (Opening Repertoire Manager, Opening Tree & Deviation Trainer)
- [x] Implement `OpeningRepertoire`, `RepertoireMoveNode`, `RepertoireDrillStepResult`, `build_repertoire_from_pgn` (`chess_core::parse_pgn`), `add_repertoire_move` (`GameSession::from_fen` + `apply_move`), Zobrist transposition aggregation (`transposition_node_ids`), `evaluate_repertoire_drill_move`, and `builtin_opening_repertoires` (White `1. e4`, Black Sicilian, White `1. d4` QGD move-order transposition web) in `crates/study_core/src/repertoire.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`)
- [x] Expose `handle_list_builtin_repertoires`, `handle_build_repertoire_from_pgn`, `handle_add_repertoire_move`, and `handle_evaluate_repertoire_drill` (`studio_ffi_*` + `studio_wasm_*`) across `crates/studio_ffi` (`curriculum_service.rs`, `ffi_exports.rs`), `app/web/wasm_bridge.js`, and Dart bridge (`studio_bridge*.dart`, `app/lib/src/openings/repertoire_models.dart`)
- [x] Implement `OpeningRepertoireController` (`opening_repertoire_controller.dart`) with leak-free ephemeral scratch session sync (`createSession` + immediate `destroySession`), Tree Explorer, Transposition jump chips, Custom PGN Importer, Book Hint arrows, and Deviation Trainer (`opening_repertoire_panel.dart`) wired cleanly into `StudioShell` (`open_repertoires_button`)
- [x] Add Rust (`crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`) and Flutter FFI/widget tests (`app/test/opening_repertoire_test.dart`) verifying PGN import, QGD Zobrist transposition links, adding legal moves, in-book auto-replies, and deviation detection
- [x] Verify `cargo fmt --all -- --check`, strict native + WASM Clippy, `cargo test --workspace` (`66` passed, `1` ignored deep Perft), `cargo audit`, rebuilt release native + WASM `studio_ffi`, `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`59/59` passed), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`)


## Stage 9 — Subphase 9.2 (Master Game Explorer, Annotated Classics & Endgame Tablebase Lookup)
- [x] Implement `MasterGameEntry`, `MasterGameMoveStep`, `TablebaseMoveCandidate`, `EndgameTablebaseReport`, `builtin_master_games` (Morphy Opera 1858, Lasker vs Bauer 1889, Lucena Bridge Rook Endgame 1924 via `chess_core::parse_pgn`), `search_master_games`, `inspect_endgame_tablebase_offline` (FIDE-proven `"fide_rules_proven"` vs ongoing `"tablebase_unavailable"`), and FIDE-legal move-verified `parse_verified_syzygy_tablebase_response` in `crates/study_core/src/master_games.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`)
- [x] Expose `handle_list_master_games`, `handle_inspect_tablebase_position`, and `handle_parse_tablebase_response` (`studio_ffi_*` + `studio_wasm_*`) across `crates/studio_ffi` (`curriculum_service.rs`, `ffi_exports.rs`), `app/web/wasm_bridge.js`, and Dart bridge (`studio_bridge*.dart`, `app/lib/src/openings/master_games_models.dart`)
- [x] Implement zero-dependency HTTPS/loopback `fetchTablebaseJsonGet` (`tablebase_http_native.dart`, `tablebase_http_web.dart` with 10s `AbortController`), `MasterGamesController` (default-OFF opt-in Lichess Syzygy probe + `sessionController.loadPgn` handoff), and `MasterGamesPanel` wired cleanly into `StudioShell` (`open_master_games_button`)
- [x] Add Rust (`crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`) and Flutter FFI/widget tests (`app/test/master_games_tablebase_test.dart`) verifying theme/text filtering, offline honesty, opt-in Syzygy JSON FIDE filtering, step playback, and 1-click session loading
- [x] Verify `cargo fmt --all -- --check`, strict native + WASM Clippy, `cargo test --workspace` (`67` passed, `1` ignored deep Perft), `cargo audit`, rebuilt release native + WASM `studio_ffi`, `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`61/61` passed), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`)


## Stage 9 — Subphase 9.3 (Opponent PGN Preparation Studio, Deep Calculation & Personal Study Notebook)
- [x] Implement `OpponentOpeningStat`, `OpponentPgnDossier`, `CalculationBranchInput`, `CalculationBranchReport`, `DeepCalculationReport`, `StudyNotebookNote`, `analyze_opponent_pgn_dossier`, `verify_deep_calculation_tree`, `validate_study_note`, and `sample_opponent_prep_pgn` in `crates/study_core/src/prep.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`, bounded PGN splitting, non-mutating ephemeral calculation verification via `chess_core`)
- [x] Expose `handle_analyze_opponent_pgn`, `handle_verify_deep_calculation`, `handle_validate_study_note`, and `handle_sample_opponent_prep_pgn` (`studio_ffi_*` + `studio_wasm_*`) across `crates/studio_ffi` (`curriculum_service.rs`, `ffi_exports.rs`), `app/web/wasm_bridge.js`, `app/lib/src/openings/prep_notebook_models.dart`, and `studio_bridge*.dart`
- [x] Implement `PrepNotebookController` & 3-tab `PrepNotebookPanel` (Opponent Prep with `Load Sample Dossier` & 1-click game load, Deep Calc verifier, Personal Study Notebook with search & FEN jump) integrated into `StudioShell` via `open_prep_notebook_button`
- [x] Add Rust (`crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`) and Flutter FFI/widget tests (`app/test/prep_notebook_test.dart`) covering dossier stats, SAN/UCI checkmate + illegal move verification, study note validation/search, and board handoffs
- [x] Verify `cargo fmt --all -- --check`, native + WASM Clippy (`-D warnings`), `cargo test --workspace` (`68` active passed, `1` ignored deep Perft), `cargo audit` (0 advisories), rebuilt release native + WASM `studio_ffi`, `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`63/63` passed), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`)


## Stage 10 — Subphase 10.1 (`study_core` Spaced Repetition Scheduler (FSRS) & Mistake DNA Profiler)
- [x] Implement deterministic FSRS v4.5-style spaced repetition scheduler (`FsrsRating`, `FsrsParameters`, `FsrsCardState`, `FsrsReviewOutcome`, `fsrs_retrievability`, `schedule_fsrs_review`, `recommend_fsrs_rating_from_attempt`), multi-axis `MistakeDnaProfile` aggregator (`analyze_mistake_dna_profile`), and adaptive queue prioritizer (`rank_adaptive_review_queue`) in `crates/study_core/src/adaptive.rs` (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`, NaN/bounds safety)
- [x] Expose `handle_schedule_fsrs_review`, `handle_analyze_mistake_dna`, and `handle_rank_adaptive_queue` (`studio_ffi_*` + `studio_wasm_*`) across `crates/studio_ffi` (`curriculum_service.rs`, `ffi_exports.rs`), `app/web/wasm_bridge.js`, `app/lib/src/adaptive/adaptive_models.dart`, and Dart bridge (`studio_bridge*.dart`)
- [x] Add Rust (`crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`) and Dart native FFI tests (`app/test/adaptive_fsrs_dna_test.dart`) verifying FSRS stability/difficulty progression, relapse intervals, telemetry rating mapping, Mistake DNA phase/motif ranking, and adaptive queue prioritization
- [x] Verify `cargo fmt --all -- --check`, native + WASM Clippy (`-D warnings`), `cargo test --workspace` (`69` active passed, `1` ignored deep Perft), `cargo audit` (0 advisories), rebuilt release native + WASM `studio_ffi`, `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`64/64` passed), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`)


## Stage 10 — Subphase 10.2 (Adaptive Training Queue, Weakness Detection & Progress Analytics Dashboard)
- [x] Build `AdaptiveTrainingController` (`app/lib/src/adaptive/adaptive_training_controller.dart`) delegating all FSRS scheduling (`scheduleFsrsReview`), Mistake DNA aggregation (`analyzeMistakeDna`), and queue ranking (`rankAdaptiveQueue`) strictly to Rust, with day simulation (`advanceDay`), 1-click board position handoff (`loadCardPositionToBoard`), and Post-Game Review telemetry ingestion (`ingestPostGameReview`)
- [x] Build responsive 2-tab `AdaptiveAnalyticsPanel` (`app/lib/src/adaptive/adaptive_analytics_panel.dart`) displaying prioritized FSRS training cards, `Again/Hard/Good/Easy` review buttons, `+1d` stepper, accuracy/latency/hint summary, phase weakness progress bars, and ranked Mistake DNA coaching focus cards
- [x] Wire `AdaptiveTrainingController` and `AdaptiveAnalyticsPanel` cleanly into `StudioShell` (`open_adaptive_dashboard_button`, unified `_hasOverlayOpen`/`_clearOverlays()` overlay management) leaving top 7 inspector `ChoiceChip`s and golden snapshots intact
- [x] Add `StudioShell` widget & controller tests (`app/test/adaptive_fsrs_dna_test.dart`) covering queue prioritization, FSRS card rating updates, day advancement, card FEN board load, Mistake DNA chart/row rendering, and Post-Game Review telemetry sync
- [x] Verify `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`69` active passed, `1` ignored deep Perft), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`65/65` passed), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`)


## Stage 11 — Subphase 11.1 (Local-First SQLite (`drift`) Hardening, Backup/Export & Optional Self-Hostable Sync)
- [x] Add MIT/BSD persistence dependencies (`drift: ^2.35.4`, `sqlite3: ^3.5.2`, `path_provider: ^2.1.6`, `path: ^1.9.1`) to `app/pubspec.yaml` and update `LICENSES.md` with zero GPL/AGPL contagion across all `58` pub packages and `16` Cargo crates
- [x] Implement versioned backup/sync integrity & conflict-safe merge engine in `crates/study_core/src/storage.rs` (`#![forbid(unsafe_code)]`, 4 MiB cap, schema v1 check, FNV-1a 64-bit checksum validation, `chess_core::parse_fen`/`parse_pgn` note & PGN re-validation, FSRS/event/note/repertoire/PGN/settings merge)
- [x] Expose `export_sync_bundle` & `verify_and_merge_sync_bundle` (`studio_ffi_*` + `studio_wasm_*`) across `crates/studio_ffi`, `app/web/wasm_bridge.js`, `app/lib/src/storage/storage_models.dart`, and Dart bridges (`studio_bridge*.dart`)
- [x] Implement cross-platform `StudioDatabase` (`app/lib/src/storage/studio_database.dart`, `storage_executor_native.dart`, `storage_executor_web.dart` with `PRAGMA foreign_keys = ON`, `PRAGMA integrity_check`, atomic `transaction(...)`), bounded HTTPS/loopback sync client (`sync_http_*.dart`), `StorageSyncController`, and `StorageSyncPanel` wired into `StudioShell` (`open_storage_sync_button`)
- [x] Add Rust (`curriculum_tests.rs`, `studio_ffi/src/lib.rs`) & Flutter SQLite/Sync/Widget tests (`app/test/storage_sync_test.dart`), verify `70` active Rust tests (`1` ignored deep Perft), `cargo audit` (0 advisories), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`67/67` passed), `flutter build web --release`, and obtain `security-licensing-auditor` (`PASS / APPROVED`) + `qa-reviewer` (`PASS / APPROVED`)


## Stage 11 — Subphase 11.2 (Full Accessibility Audit (Keyboard/Screen Reader/Contrast) & Theme Customization Studio)
- [x] Add `StudioThemeContrastAudit`, `auditContrast()`, `copyWith()`, `bestForegroundFor()`, and `withWcagSafeForegrounds()` to `app/lib/src/board/board_theme.dart`, and repair contrast gaps uncovered on `BoardThemePreset.minimal` and `BoardThemePreset.light` so all 8 built-in themes pass WCAG 2.1 AA+ (`>= 4.5:1` primary/coord text & `>= 3.0:1` piece-vs-square luminance separation)
- [x] Upgrade `ChessBoardView` (`app/lib/src/board/chess_board_widget.dart`) to announce Arrow-key keyboard cursor navigation (`_announceKeyboardCursor`) via `SemanticsService.sendAnnouncement` and expose structured square `Semantics` (`selected`, `focused`, `in check`, `last move`, `keyboard cursor`)
- [x] Implement interactive `ThemeStudioPanel` (`app/lib/src/board/theme_studio_panel.dart`) with live `wcag_audit_card`, light/dark square palettes, workspace surface modes, Okabe-Ito colorblind-safe overlays, stroke width slider, keyboard/screen-reader accessibility cheatsheet, and parent reset sync (`didUpdateWidget`), wired cleanly into `StudioShell` (`open_theme_studio_button`)
- [x] Add WCAG, Semantics, Keyboard Nav & Theme Studio tests (`app/test/accessibility_theme_studio_test.dart`), verify `70` active Rust tests (`1` ignored deep Perft), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`70/70` passed), `flutter build web --release`, and obtain independent `qa-reviewer` sign-off (`PASS / APPROVED`)



## Stage 11 — Subphase 11.3 (Performance Profiling, Frame-Budget Optimization & Optional 3D Board Evaluation)
- [x] Author [`ADR-0007`](file:///H:/chessmasterystudio/docs/adr/ADR-0007-2d-vs-3d-board-rendering.md) evaluating 2D vector canvas vs. heavy 3D/WebGL engines vs. zero-dependency pure-Flutter `Matrix4` 2.5D perspective mode, and index it in `docs/adr/README.md`
- [x] Optimize `ChessBoardView` (`app/lib/src/board/chess_board_widget.dart`) with `RepaintBoundary` around `_BoardSquaresPainter`, deep value-equality checks (`mapEquals` / `setEquals`) in `_BoardSquaresPainter.shouldRepaint`, and optional `perspective3dMode` (`false` default preserving golden snapshots cleanly)
- [x] Implement `FrameBudgetMonitor` (`app/lib/src/performance/frame_budget_monitor.dart`) with `NFR-01` 60Hz (`16.67 ms`) / 120Hz (`8.33 ms`) P95 telemetry, Rust FFI `< 1 ms` transaction probe timing, and throttled `SchedulerBinding` listener notifications (`timingsNotifyThrottle: 500ms`) preventing idle rebuild loops
- [x] Build interactive `Performance3dPanel` (`app/lib/src/performance/performance_3d_panel.dart`) and wire benchmark controls + 2.5D perspective toggle into `StudioShell` (`open_performance_3d_button`)
- [x] Add frame-budget, throttling, repaint isolation & 2.5D perspective tests (`app/test/performance_frame_budget_test.dart`), verify `70` active Rust tests (`1` ignored deep Perft), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`73/73` passed), `flutter build web --release`, and obtain independent `qa-reviewer` sign-off (`PASS / APPROVED`)



## Stage 12 — Subphase 12.1 (Independent Chess Core, Engine Honesty & Visual Regression Audit (≥95% Coverage Gate))
- [x] Execute `cargo test -p chess_core --release -- --ignored perft` (`perft_deep_release_benchmarks ... ok`) and establish `cargo llvm-cov -p chess_core` baseline (`90.50%` lines -> expanded with runtime Zobrist/Bitboard table tests, `GameSession` annotation/guard coverage, and malformed SAN / glued PGN checks)
- [x] Achieve ≥95% across all three `chess_core` coverage metrics (`97.04%` lines [`3,407`, `101` missed], `96.60%` functions [`235`, `8` missed], `95.00%` regions [`5,361`, `268` missed]) with zero changes to production rules, `#![forbid(unsafe_code)]`, and zero non-test `.unwrap()`/`.expect()` calls
- [x] Audit `app/lib/` for zero duplicated chess legality rules or fabricated engine scores, and generate Flutter LCOV (`9,633/11,091` = `86.85%` total line coverage) alongside `flutter test -j 1 --reporter expanded` (`73/73` passed including all visual golden PNG snapshots)
- [x] Write audit summary [`docs/audit/SUBPHASE_12_1_AUDIT_REPORT.md`](file:///H:/chessmasterystudio/docs/audit/SUBPHASE_12_1_AUDIT_REPORT.md) and obtain dual independent sign-offs (`pawn-movement-verifier` `PASS / APPROVED` and `qa-reviewer` `PASS / APPROVED`)



## Stage 12 — Subphase 12.2 (Security, Untrusted PGN Fuzzing & Full Dependency/GPL License Audit)
- [x] Discover & fix 1-byte unmatched-`}` infinite-loop OOM DoS in `crates/chess_core/src/pgn.rs::tokenize_movetext` (`InvalidPgn` on stray `b'}'` outside `{...}` comments + loop-progress invariant `if i == start`) uncovered by untrusted PGN adversarial fuzzing
- [x] Add adversarial fuzz & boundary security suites: 2,000 mutated PGN + 500 FEN fuzz cases (`crates/chess_core/tests/pgn_draw_tests.rs`), UCI path/injection/oversized-output tests (`crates/engine_uci/tests/uci_protocol_tests.rs`), and C-ABI FFI null-ptr/invalid-UTF-8 + `http://` remote sync URL + tampered FNV-1a checksum tests (`crates/studio_ffi/src/lib.rs`)
- [x] Configure [`deny.toml`](file:///H:/chessmasterystudio/deny.toml), mark `publish = false` on all 5 internal workspace crates, add `security-license-audit` job to [`.github/workflows/ci.yml`](file:///H:/chessmasterystudio/.github/workflows/ci.yml), update [`LICENSES.md`](file:///H:/chessmasterystudio/LICENSES.md), and audit all `16` Cargo crates (`0` CVEs in `cargo audit`), `58` pub packages (`0` GPL/AGPL deps), and tracked secret/keystore patterns (`0` leaks)
- [x] Re-verify after fix (`77` active Rust tests passed, release `perft_deep_release_benchmarks` passed in `29.13s`, `chess_core` `cargo llvm-cov` at `97.22%` lines / `97.02%` fns / `95.35%` regions, rebuilt native `studio_ffi.dll` & WASM `studio_ffi.wasm`, `flutter analyze` `0` issues, `73/73` Flutter tests), publish [`docs/audit/SUBPHASE_12_2_SECURITY_LICENSE_AUDIT.md`](file:///H:/chessmasterystudio/docs/audit/SUBPHASE_12_2_SECURITY_LICENSE_AUDIT.md), and obtain dual independent sign-offs (`security-licensing-auditor` `PASS / APPROVED` and `qa-reviewer` `PASS / APPROVED`)



## Stage 12 — Subphase 12.3 (Cross-Platform Release Builds (Android/Windows/Linux/macOS/iOS/Web), Provenance & Final Docs)
- [x] Harden `.github/workflows/ci.yml` and `.github/workflows/release.yml`: gate all 6 platform builds (`Web`, `Android`, `Windows`, `Linux`, `macOS`, `iOS UNSIGNED`) on `[test-rust, test-flutter, security-license-audit]`, wire `cargo-ndk` JNI builds (`Android`), bundle `studio_ffi` native libs alongside Windows/Linux/macOS runners, compile `aarch64-apple-ios` staticlib without Stockfish (`ADR-0002`), and upgrade `NativeStudioBridge._openLibrary` (`app/lib/src/bridge/studio_bridge_native.dart`) for exe-relative resolution
- [x] Build locally supported release artifacts cleanly (`target/release/studio_ffi.dll`, `target/release/libstudio_ffi.a`, `app/assets/wasm/studio_ffi.wasm`, and `flutter build web --release` across `36` files) and generate verified SHA-256 checksums (`app/build/web/SHA256SUMS.txt` + [`docs/release/RELEASE_PROVENANCE_v0.1.0.md`](file:///H:/chessmasterystudio/docs/release/RELEASE_PROVENANCE_v0.1.0.md)) while honestly reporting local SDK constraints (`flutter doctor`: Visual Studio C++ and Android `cmdline-tools` delegated to GitHub CI runners)
- [x] Synchronize final v0.1.0 documentation across [`USER_GUIDE.md`](file:///H:/chessmasterystudio/USER_GUIDE.md), [`CODEBASE_MAP.md`](file:///H:/chessmasterystudio/CODEBASE_MAP.md), [`BUILD_AND_RELEASE.md`](file:///H:/chessmasterystudio/BUILD_AND_RELEASE.md), [`README.md`](file:///H:/chessmasterystudio/README.md), [`ROADMAP.md`](file:///H:/chessmasterystudio/ROADMAP.md), `TODO.md`, and `CHANGELOG.md`
- [x] Re-run final verification (`cargo fmt`, `cargo clippy`, `77` active Rust tests + `1` deep Perft, `cargo deny check`, `cargo audit`, `flutter analyze` `0` issues, `flutter test -j 1 --reporter expanded` `73/73` passed, `flutter build web --release`) and obtain dual independent sign-offs (`security-licensing-auditor` `PASS / APPROVED` + `qa-reviewer` `PASS / APPROVED`)

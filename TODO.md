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



## Stage 0 (Re-Baseline Audit & Governance Sync — Phases 0.1.1 & 0.1.2)
- [x] `0.1.1`: Audited live repository state (`main.dart`, `studio_shell.dart`, `studio_database.dart`, `engine_service_native.dart`, `process.rs`, `master_games.rs`, `.github/workflows/ci.yml`) alongside supplied Android screenshots; documented root causes for P0 Theme persistence, P0 missing Android Stockfish & clock drain, P1 scrolling mobile board, and Stage 7/8 GM Studio & Game-to-Video gaps
- [x] `0.1.2`: Created [`STATUS_REGISTER.md`](file:///H:/chessmasterystudio/STATUS_REGISTER.md) and refined [`ROADMAP.md`](file:///H:/chessmasterystudio/ROADMAP.md) (`Stages 0 → 11` with dependency-ordered `Phases → Subphases`, acceptance criteria, risks, and complexity timeboxes)



## Stage 1 → Phase 1.1 — Subphase 1.1.1 (P0 — Pre-First-Frame Theme Persistence & Dynamic System Mode)
- [x] Extend `crates/study_core/src/storage.rs` (`StudioSettingsSnapshot::app_theme_mode`, `normalize_app_theme_mode`, optional `custom_theme_json`) and `app/lib/src/storage/storage_models.dart` (`StudioSettingsSnapshotDto`); rebuilt `target/release/studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`
- [x] Implement atomic pre-Frame-1 preference storage (`app/lib/src/board/theme_prefs_store.dart`, `theme_prefs_store_native.dart` temp+rename `chess_mastery_theme_prefs_v1.json`, `theme_prefs_store_web.dart` `dart:js_interop` `window.localStorage`) with SQLite `app_settings` fallback (`AppThemeController.loadForStartup` + serialized `_pendingPersist`/`flush()`)
- [x] Wire live OS brightness tracking (`WidgetsBindingObserver.didChangePlatformBrightness` -> `updatePlatformBrightness`), `AppThemeMode` (`system | light | dark`) in `MaterialApp(themeMode:, theme:, darkTheme:)`, and `BoardThemeRegistry.adaptSurfaceBrightness` across both built-in presets and custom Theme Studio overrides (`app/lib/main.dart`, `theme_studio_panel.dart`, `studio_shell.dart`)
- [x] Preserve `appThemeMode` and `customThemeJson` cleanly in `StorageSyncController.syncWithSelfHostedEndpoint` and add single-isolate `StudioDatabase.openFile(path)` test support (`storage_executor_native.dart`, `storage_executor_web.dart`, `studio_database.dart`)
- [x] Verify post-edit with `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`77` active passed, `1` deep Perft ignored), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`75/75` passed incl. `theme_persistence_test.dart`, `storage_sync_test.dart`, `board_canvas_test.dart` with zero hit-test warnings), `flutter build web --release`, and independent `qa-reviewer` (`PASS / APPROVED`)



## Stage 1 → Phase 1.2 — Subphase 1.2.1 (P0 — Cross-Platform Engine Discovery, Android Binary Packaging & Clock Lifecycle Fix)
- [x] Strengthen `crates/engine_uci/src/process.rs` (`#![forbid(unsafe_code)]`): cross-platform `platform_binary_names()`, `default_platform_search_dirs()`, `has_execute_permission()`, `ensure_executable_permissions()` (`chmod 0755`), zero-dep FIPS 180-4 SHA-256 verification (`256 MiB` bound), `diagnose_engine_discovery()`, explicit iOS `ADR-0002` `UnsupportedPlatform` guard in `spawn_discovered()`, and Android `W^X` / `nativeLibraryDir` permission diagnostics
- [x] Expose `studio_ffi_engine_discover` (`crates/studio_ffi/src/engine_service.rs`, `ffi_exports.rs`) with WASM fallback; rebuilt native `target/release/studio_ffi.dll` and Web `app/assets/wasm/studio_ffi.wasm`
- [x] Wire Android packaging & discovery: `android:extractNativeLibs="true"` + `INTERNET` permission (`AndroidManifest.xml`), AGP `useLegacyPackaging = true` (`app/build.gradle.kts`), `MainActivity.kt` `MethodChannel` (`getEnginePaths` + `ensureExecutable`), and `build-android` CI step compiling standalone GPLv3 Stockfish `sf_17.1` (`arm64-v8a` & `x86_64`) into `jniLibs/<abi>/libstockfish.so` (`.github/workflows/ci.yml`)
- [x] Implement Flutter `EnginePlatformPaths`, `EngineDiscoveryReportDto`, `EngineDiagnosticsProvider` (`engine_service_native.dart`, `engine_service_web.dart`), `EngineController.refreshDiagnostics()`, exe-relative `studio_ffi` resolution in `NativeEngineService._openLibrary`, and Play clock freeze/auto-resume (`ChessClockController.pause()`, `PlayModeController.isClockPausedForUnavailableEngine`)
- [x] Verify post-edit with `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`78` active passed, `1` ignored deep Perft), `cargo deny check` & `cargo audit` (`0` advisories), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter expanded` (`76/76` passed incl. `play_mode_test.dart` & `engine_bridge_test.dart`), `flutter build web --release`, and dual `PASS / APPROVED` (`qa-reviewer` + `security-licensing-auditor`)
- **Carried to Subphase `1.2.2`:** Add `_disposed` guard around async `notifyListeners()` in `EngineController`, plus bundle Stockfish `Copying.txt` + `STOCKFISH_SOURCE_OFFER.txt` in `app/dist/android/` / Engine Manager GPL-3.0 notice UI



## Stage 1 → Phase 1.2 — Subphase 1.2.2 (P0 — Engine Manager UI, Strength/UCI Diagnostics & Genuine AI Gameplay Verification — Stage 1 Complete)
- [x] Added `EngineConfigDto` & `EngineProbeResultDto` (`app/lib/src/engine/engine_models.dart`), SQLite `loadEngineConfig()` / `saveEngineConfig()` in `app/lib/src/storage/studio_database.dart`, `_disposed` / `_safeNotify()` hardening, `loadSavedConfig()`, `updateConfig()`, `repairBinaryPermissions()`, and genuine `runUciProbe()` search verification (`app/lib/src/engine/engine_controller.dart`)
- [x] Built `EngineManagerPanel` (`app/lib/src/engine/engine_manager_panel.dart`) with live engine & platform diagnostics, SHA-256 preview, `Fix +x Permission`, custom binary/WebWorker fields, `Run Live UCI Probe`, Threads/Hash/Multi-PV/`UCI_ShowWDL`/`Limit Strength` (`UCI_Elo` + `Skill Level`) controls, iOS `ADR-0002` `Platform Guard`, and `engine_gpl_notice_card`
- [x] Wired quick Engine Manager launchers across `StudioShell` AppBar (`open_engine_manager_appbar_button`), Controls (`open_engine_manager_button`), `AnalysisPanelWidget` (`open_engine_manager_analysis_button`), and `PlayPanelWidget` (`open_engine_manager_play_button`), plus `build-android` CI `STOCKFISH_GPL3_COPYING.txt` + `STOCKFISH_SOURCE_OFFER.txt` generation (`.github/workflows/ci.yml`) and refreshed affected AppBar goldens (`lesson_player_guided_demo.png`, `variation_tree_time_machine.png`)
- [x] Added `app/test/engine_manager_test.dart` (`2` tests: Engine Manager UI/SQLite reload/UCI Probe/iOS `ADR-0002` + mid-connect `dispose()` safety & multi-ply AI match `1. e4 c5 2. Nf3 d6`) and verified `cargo fmt`, `cargo clippy`, `78` active Rust tests (`1` deep Perft ignored), `cargo deny check`, `cargo audit` (`0` advisories), `flutter analyze` (`0` issues), `78/78` Flutter & golden tests, `flutter build web --release`, and dual `PASS / APPROVED` (`qa-reviewer` + `security-licensing-auditor`)
- **Informational Polish Notes (non-blocking):** Guard `sha256Hex` substring length defensively if short mock digests are ever passed; consider merging `EngineController.config` `threads`/`hashMb` into `PlayModeController.startNewGame()` options when tuning play hardware threads



## Stage 2 → Phase 2.1 — Subphase 2.1.1 (P1 — Persistent Resizable/Compact Mobile Board & Independently Scrollable Workspace)
- [x] Refactored `_buildMobileLayout` (`app/lib/src/ui/studio_shell.dart`) so portrait mobile keeps `PlayClockBar`, horizontal `EvalBarWidget`, `ChessBoardView` (`mobile_pinned_board_box`), drag resize handle (`mobile_board_resize_handle`), and `Compact` / `Expand` toggle (`mobile_board_compact_toggle`) pinned cleanly above an `Expanded` `_buildMobileScrollableWorkspace` (`mobile_pinned_tab_strip` + scrollable body), with side-by-side layout on short landscape screens (`maxHeight < 460 && maxWidth > maxHeight`)
- [x] Built `_WorkspaceScrollBox` (`keepScrollOffset: false` + `_workspaceScrollOffsets` map keyed by `ValueKey('tracked_scroll_$scrollKey')`) across Mobile, Tablet, and Desktop workspaces, preserving per-tab/overlay scroll positions cleanly without `PageStorage` slot collisions with child `ExpansionTile` / `TextField` widgets
- [x] Added `app/test/mobile_workspace_test.dart` (`2` tests: pinned board + clocks while scrolling bottom controls at `390x844`, scroll-offset preservation across `Board -> Analysis -> Board`, `Compact` / vertical-drag resizing preserving running clocks, and zero-overflow verification across `320x568`, `360x800`, and `568x320`)
- [x] Verified post-edit with `flutter analyze` (`0` issues in `4.6s`, QA re-run `2.3s`), `flutter test -j 1 --reporter expanded` (`80/80` passed), `flutter build web --release` (`52.0s`), and independent `qa-reviewer` (`5a9188bd`, `PASS / APPROVED`)
- **Carried to Subphase `2.1.2`:** Align `isLandscapeShort` clock width (`landscapeBoard + 34` to match `EvalBar` + gap + board), use `MediaQuery.orientationOf(context)` so soft keyboard on portrait stays portrait-stacked, and tidy 2 comments in `mobile_workspace_test.dart`


## Stage 2 → Phase 2.1 — Subphase 2.1.2 (P1 — Desktop/Tablet Adaptive Layout, Fullscreen Board & UX Navigation Polish — Stage 2 Complete)
- [x] Added 3-card grouped **Workspace Hub** (`_showingWorkspaceHub`, `_openWorkspaceHub`, `_buildWorkspaceHubPanel` in `app/lib/src/ui/studio_shell.dart`) organizing all 9 Studio launchers into semantic categories (`workspace_hub_card_training`, `workspace_hub_card_openings`, `workspace_hub_card_system`) reachable in `<=2` taps from any screen via `open_workspace_hub_appbar_button` (`>=44x44dp`) with the live board kept visible and all existing `open_*_button` keys preserved
- [x] Added interactive **Fullscreen Board Mode** (`_fullscreenBoardMode`, `_toggleFullscreenBoard()`, `F` shortcut, AppBar `fullscreen_board_toggle`, overlay `exit_fullscreen_board_button`) alongside `Visual Clarity Mode (V)`, using an inner `LayoutBuilder` over `Expanded` in `_buildFullscreenBoardLayout` so `boardExtent` scales overflow-free from exact available constraints (`evalReserve = 36.0`) with live `PlayClockBar`, `EvalBarWidget`, arrows, and active session preserved
- [x] Refined Tablet (`0.48` board factor at `>=720dp`) and Desktop (`410px` side panel at `>=1200dp`, `360px` below) split proportions, plus fixed a `9.7px` Tablet Play dropdown overflow by adding `isExpanded: true` and `TextOverflow.ellipsis` on all 3 `DropdownButtonFormField`s in `app/lib/src/play/play_panel_widget.dart`
- [x] Refreshed the 2 affected Desktop `StudioShell` goldens (`lesson_player_guided_demo.png`, `variation_tree_time_machine.png`), extended `app/test/mobile_workspace_test.dart` (`360x800`, `568x320`, `768x900`, `1366x900` timed & clockless Fullscreen + Hub + Clarity), and verified `flutter analyze` (`0` issues), `81/81` Flutter & golden tests, `flutter build web --release`, `78` active Rust tests (`1` ignored deep Perft), and `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`


## Stage 3 → Phase 3.1 — Subphase 3.1.1 (Deep Chess Integrity, Edge-Case Regression & >=95% Workspace Coverage Audit — Stage 3 Complete)
- [x] Verified `#![forbid(unsafe_code)]` (`chess_core`, `analysis_core`, `study_core`), zero `.unwrap()` / `.expect()` calls across non-test Rust crates, and zero Dart-side chess legality/rule duplication across `app/lib/src/state/`, `bridge/`, and `board/`
- [x] Verified `61/61` `studio_wasm_*` WASM exports vs `app/web/wasm_bridge.js` parity (`Compare-Object` empty) alongside `59` native C-ABI exports (`studio_ffi_*`), rebuilt release native `target/release/studio_ffi.dll` and WASM `app/assets/wasm/studio_ffi.wasm`, and added C-ABI `ffi_exports_c_abi_session_transaction_variation_and_analysis_roundtrip` (`crates/studio_ffi/src/lib.rs`)
- [x] Hardened `GameSessionController` (`app/lib/src/state/game_session_controller.dart`) with `_disposed` / `_safeNotify()` post-dispose async guard; added edge-case coverage in `app/test/bridge_coordinator_test.dart` (`203/203` `100.00%` LCOV on `game_session_controller.dart`) and `crates/chess_core/tests/pgn_draw_tests.rs` (`san_edge_malformed_inputs_compact_promo_perft0_and_type_helpers`)
- [x] Verified `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo check --workspace --target wasm32-unknown-unknown`, `cargo test --workspace` (`80` passed active, `0` failed, `1` ignored), release `perft_deep_release_benchmarks` (`ok`), `cargo llvm-cov -p chess_core` (`97.54%` Lines / `97.87%` Functions / `95.65%` Regions), `flutter analyze` (`0` issues), `flutter test -j 1 --coverage` (`82/82` passed, `86.81%` Dart LCOV), `flutter build web --release`, and dual `PASS / APPROVED` (`pawn-movement-verifier` `ee1c3768` + `qa-reviewer` `5a9188bd`)


## Stage 4 → Phase 4.1 — Subphase 4.1.1 (Transition Delta Rendering, Accessibility Semantics & Visual Golden Audit — Stage 4 Complete)
- [x] Audited `app/lib/src/board/*` confirming zero Dart chess legality/FEN/PGN leakage, exclusive `CommittedTransitionDto.deltas` driving slides, castling rooks, capture/en-passant ghosts, promotion morph/pulse, and undo restore fades, plus `_snapAndClearAnimation()` preventing lingering ghost pieces on rapid interruption
- [x] Expanded `app/test/accessibility_theme_studio_test.dart` verifying all 8 built-in themes pass `auditContrast().passesWcagAa` (`>=4.5:1` text, `>=3.0:1` piece/coord) across BOTH `Brightness.light` and `Brightness.dark` `adaptSurfaceBrightness()` conversions and `toOverrideMap()`/`fromOverrideMap()` serialization roundtrips (`board_theme.dart` LCOV `97.83%`)
- [x] Expanded `app/test/board_interaction_test.dart` covering mid-flight castling (`CastlingRookMovedDeltaDto`) + immediate interruption, flipped capture-promotion (`PromotedDeltaDto` + `FadingCaptureDelta`) across the 55% boundary, `PromotionPickerOverlay` `Escape` & `KeyB` keyboard shortcuts (`promotion_picker.dart` `91.38%`), and mid-flight `Undo` (`RestoredDeltaDto`) interrupted by `Redo` (`0` lingering ghosts; `board_animation_state.dart` `92.86%`)
- [x] Verified `app/test/flutter_test_config.dart` (`0%` strict Windows match, `<=1.5%` cross-OS FreeType tolerance), all `6` PNG goldens crisp, `flutter analyze` (`0` issues), `83/83` Flutter tests (`87.28%` total Dart LCOV), `flutter build web --release`, and independent `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`


## Stage 5 → Phase 5.1 — Subphase 5.1.1 (Live Engine Analysis, X-Ray, Coach & GM Workflow End-to-End Verification)
- [x] Fixed async epoch-churn race in `EngineController.scheduleAnalysis` (`app/lib/src/engine/engine_controller.dart`) by canceling `_debounceTimer` synchronously before `await _service.cancelStaleEpoch(eid, stateEpoch)` and re-checking `_disposed`, `_engineId`, `_activeSessionId`, and `_activeEpoch` afterwards
- [x] Wired `onPreviewLine: _previewEngineLine` on `AnalysisPanelWidget` in `StudioShell` (`app/lib/src/ui/studio_shell.dart`), converting up to 6 PV UCI moves into `PreviewMoveIntentDto` entries and executing isolated read-only preview via `enterPreview()` without mutating `GameSession`
- [x] Added concurrent epoch-churn (`epoch 1 -> 2 -> 3`), out-of-order stale evaluation discard, and Multi-PV isolated `Preview` integration test (`app/test/analysis_mode_test.dart`), alongside existing `xray_heatmap_test.dart`, `coach_panel_test.dart`, and `variation_time_machine_test.dart`
- [x] Verified `flutter analyze` (`0` issues), `84/84` Flutter & all `6` golden tests (`87.25%` total Dart LCOV; `analysis_panel_widget.dart` `98.32%`), `flutter build web --release`, `80` active Rust tests (`1` ignored deep Perft), and `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`


## Stage 5 → Phase 5.2 — Subphase 5.2.1 (Full Clock/Pre-Move/Takeback/Resign & Post-Game Review Pipeline Audit — Stage 5 Complete)
- [x] Fixed double clock increment bug across engine moves and human pre-moves (`app/lib/src/play/play_mode_controller.dart`) by guarding `_clock.onMoveCommitted` on `_lastObservedEpoch` transitions and ensuring `jumpToNode` (`lastTransition == null`) and `'undo'` never grant increment
- [x] Hardened `takeback()` against `BridgeException('CannotUndoAtRoot')` at ply `0`, exited active What-If preview before engine/pre-move commits, added `_disposed` / `_safeNotify()` guards in `PlayModeController` and `ChessClockController`, and updated `StudioShell._openPostGameReview()` to stop active Play Mode & clocks before jumping backward in Post-Game Review
- [x] Expanded `app/test/play_mode_test.dart` verifying root takeback (`CannotUndoAtRoot`), exact single `+2000ms` increment on `3+2` across human, engine, and auto-executed pre-moves, mid-game takeback, 1-click `play_open_review_button`, resign, and active timeout flag (`Time Out — Black wins on time`)
- [x] Verified `flutter analyze` (`0` issues), `84/84` Flutter & all `6` golden tests (`87.53%` total Dart LCOV; `play_panel_widget.dart` `92.86%`, `chess_clock.dart` `87.01%`, `play_mode_controller.dart` `79.31%`), `flutter build web --release`, `80` active Rust tests (`1` ignored deep Perft), and `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`


## Stage 6 → Phase 6.1 — Subphase 6.1.1 (28-Module Curriculum, Atlas DAG, Blindfold/Memory Labs & FSRS Pipeline Verification — Stage 6 Complete)
- [x] Verified all `28` JSON assets under `assets/curriculum/` (`manifest.json` + all `27` built-in curriculum modules in `crates/study_core/src/curriculum.rs`) compile strictly via `chess_core`, alongside Notation/Encyclopedia/Concept DAG and Visualization/Blindfold/Memory Labs
- [x] Added shared `_readSettingsPayload` / `_writeSettingsPayload` helpers plus `loadAdaptiveDay()` / `saveAdaptiveDay()` and `loadCompletedModuleIds()` / `saveCompletedModuleIds()` in `app/lib/src/storage/studio_database.dart`
- [x] Wired `StudioDatabase? database` into `AdaptiveTrainingController` (`app/lib/src/adaptive/adaptive_training_controller.dart`), `LessonPlayerWidget` (`app/lib/src/curriculum/lesson_player_widget.dart`), and `StudioShell` (`app/lib/src/ui/studio_shell.dart`) so FSRS cards, Mistake DNA telemetry, simulated day epoch, and passed Concept DAG module unlocks persist and reload from SQLite across restarts
- [x] Added real file-backed SQLite cold-restart reload test (`StudioDatabase.openFile`) in `app/test/adaptive_fsrs_dna_test.dart` and verified `flutter analyze` (`0` issues), `85/85` Flutter tests (`87.65%` total Dart LCOV; `adaptive_models` `100%`, `curriculum_models` `100%`, `labs_models` `100%`), `flutter build web --release`, `80` active Rust tests (`12` `study_core`), and `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`



## Stage 7 → Phase 7.1 — Subphase 7.1.1 (Curated Multi-Era Classics Catalog, Rich Annotations, Concept Filters & SQLite Schema — Phase 7.1 Complete)
- [x] Authored `18` curated historical classics in `crates/study_core/src/master_games_catalog.rs` and wired them into `crates/study_core/src/master_games.rs` / `lib.rs` across all `5` `MasterGameEra` values (`Romantic`, `Classical`, `Hypermodern`, `SovietSchool`, `ModernComputational`), with every PGN and RAV side line verified by `chess_core::parse_pgn`, prediction points & alternative moves verified by `chess_core::parse_san`, 3-tier hints, and explicit public-domain + `"instructional_illustration"` attribution
- [x] Exposed structured `era`, `concept`, `player`, `opening`, `theme`, and `query` filtering via `search_master_games_filtered` and `crates/studio_ffi/src/curriculum_service.rs`, and rebuilt native `target/release/studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`
- [x] Extended `app/lib/src/openings/master_games_models.dart`, `app/lib/src/bridge/studio_bridge*.dart`, and `app/lib/src/storage/studio_database.dart` with `MasterGameEraDto`, `MasterGamePredictionPointDto`, `MasterGameVariationLineDto`, and SQLite schema + CRUD for `gm_game_progress`, `gm_game_bookmarks`, `gm_game_notes`, and `gm_offline_packs`
- [x] Expanded `crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`, and `app/test/master_games_tablebase_test.dart` (including cold-restart `StudioDatabase.openFile` persistence test) and verified `cargo fmt --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo check --target wasm32-unknown-unknown`, `80` active Rust tests (`1` ignored deep Perft), `flutter analyze` (`0` issues), `86/86` Flutter tests, `flutter build web --release`, and `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`



## Stage 7 → Phase 7.2 — Subphase 7.2.1 (Searchable Browser, Concept Filters, Bookmarks, Notes & Offline Pack Manager UI)
- [x] Extended `crates/study_core/src/storage.rs` (`GmGameProgressSyncEntry`, `GmGameBookmarkSyncEntry`, `GmGameNoteSyncEntry`, `GmOfflinePackSyncEntry`), `app/lib/src/openings/master_games_models.dart`, `app/lib/src/storage/storage_models.dart`, and `app/lib/src/storage/studio_database.dart` (`loadFullPayload` / `replaceFullPayload`) so GM progress, bookmarks, notes, and offline packs persist in SQLite and merge cleanly in FNV-1a checksummed sync bundles
- [x] Rebuilt `target/release/studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm` after updating `study_core` sync schemas
- [x] Upgraded `MasterGamesController` (`app/lib/src/openings/master_games_controller.dart`) and wired `database: widget.database` in `app/lib/src/ui/studio_shell.dart` with multi-axis server+local filtering (`query`, `theme`, `era`, `concept`, `opening`, `player`, `bookmarksOnly`, `completedOnly`, `offlineDownloadedOnly`), completion toggle/progress tracking, bookmark CRUD, ply-anchored note CRUD, and offline era pack toggles
- [x] Upgraded `MasterGamesPanel` (`app/lib/src/openings/master_games_panel.dart`) into full **Grandmaster Games Studio** searchable browser, era/theme/concept/local filter chips, bounded scrollable classics list, completion/bookmark/note/offline pack tabs, and preserved Tablebase lookup card
- [x] Added full `Subphase 7.2.1` widget + cold-restart `StudioDatabase.openFile` + sync bundle export/merge test in `app/test/master_games_tablebase_test.dart` and sync tests in `crates/study_core/tests/curriculum_tests.rs`; verified `cargo fmt --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo check --target wasm32-unknown-unknown`, `80` active Rust tests (`1` ignored deep Perft), `flutter analyze` (`0` issues), `87/87` Flutter tests, `flutter build web --release`, and `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`



## Stage 7 → Phase 7.2 — Subphase 7.2.2 (Interactive Move Playback, Guess-the-Move Predictions, Hints, Variations, Engine Compare & What-If — Stage 7 Complete)
- [x] Added `GmStudyMode`, `GmPredictionStatus`, `GmPredictionFeedbackDto`, and `GmEngineCompareDto` in `app/lib/src/openings/master_games_models.dart`
- [x] Upgraded `MasterGamesController` (`app/lib/src/openings/master_games_controller.dart`) with sequential 1-ply `bridge.previewFromFen` `CommittedTransitionDto` delta animations, Auto-Play timer lifecycle, Guess-the-Move prediction challenge scoring (`targetUci` + `altUcis` + 3-tier progressive hints + SQLite persistence), PGN RAV side variation exploration (`enterVariation` / `exitVariation`), strictly isolated What-If exploration (`startWhatIfHere` / `handleBoardMove` / `undoWhatIfMove` / `exitWhatIf`), and honest/verified Stockfish Engine Comparison (`engine_unavailable` when offline, genuine `EngineController.evaluateFenForReview` when connected)
- [x] Wired `engineController: _engineController`, `CommittedTransitionDto? transition`, interactive `allLegalMoves` / `onMoveIntent`, board arrows, and close-safe Auto-Play stop into `app/lib/src/ui/studio_shell.dart` and upgraded `app/lib/src/openings/master_games_panel.dart` with Study Mode switcher, Auto-Play button, Prediction challenge card, RAV Side Variations card, isolated What-If card, and Engine Compare card (all responsive `Wrap`-safe on `276px` panels)
- [x] Added full `Subphase 7.2.2` end-to-end widget + FFI + SQLite + Engine Compare integration test in `app/test/master_games_tablebase_test.dart`; verified `cargo fmt --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo check --target wasm32-unknown-unknown`, `80` active Rust tests (`1` ignored deep Perft), `flutter analyze` (`0` issues), `88/88` Flutter tests, `flutter build web --release`, and `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`



## Stage 8 → Phase 8.1 — Subphase 8.1.1 (`ADR-0008` + Authoritative Per-Ply Bounded-Memory Vector Frame Renderer — Phase 8.1 Complete)
- [x] Authored `docs/adr/ADR-0008-game-to-video-encoding.md` (indexed in `docs/adr/README.md`) and updated `LICENSES.md` enforcing GPL-free platform native / BSD-2 `OpenH264` / WebCodecs or optional out-of-process external LGPL CLI pipe encoding (rejecting linked `libx264`/`libx265`)
- [x] Implemented `crates/study_core/src/video.rs` (`build_video_render_plan`) strictly backed by `chess_core::parse_pgn`, emitting `ply 0` + every White/Black mainline move (`1..=N`) with `BoardSnapshot`, `Vec<PieceDelta>`, `checking_king_square`, arrows, annotations, attribution, and frame count parity (`total_frames == sum(frame.frame_count)`), exposed via `studio_ffi_build_video_render_plan`, `studio_wasm_build_video_render_plan`, `app/web/wasm_bridge.js`, and `StudioBridge` (`native` + `web`), and rebuilt `target/release/studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`
- [x] Exposed `BoardSquaresPainter` in `app/lib/src/board/chess_board_widget.dart` and implemented `app/lib/src/video/video_models.dart` + `app/lib/src/video/video_frame_rasterizer.dart` (`VideoFrameRasterizer`) rendering offscreen via `ui.PictureRecorder` into a single preallocated reusable RGBA `Uint8List` (`O(width * height)` peak heap, immediate `picture.dispose()` & `image.dispose()`) across `16:9`, `9:16`, and `1:1` (`720p` / `1080p`)
- [x] Added Rust & Dart tests in `crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`, and `app/test/video_frame_rasterizer_test.dart`; verified `cargo fmt --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo check --target wasm32-unknown-unknown`, `81` active Rust tests (`1` ignored deep Perft), `cargo deny check`, `cargo audit`, `flutter analyze` (`0` issues), `90/90` Flutter tests, `flutter build web --release`, and dual `security-licensing-auditor` (`5e43cd3b`) + `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`



## Stage 8 → Phase 8.2 — Subphase 8.2.1 (Streaming MP4 Encoder, Audio/Captions Sync, Preview & Cancellation)
- [x] Resolved Subphase `8.1.1` `qa-reviewer` `square1x1` board/comment headroom advisory in `app/lib/src/video/video_frame_rasterizer.dart` (`boardSide = size.height * 0.70`, `top = size.height * 0.11`, comment `maxLines: 2`)
- [x] Implemented deterministic synced little-endian 16-bit PCM (`44100 Hz`, `'sowt'`) and exact cumulative frame-timed SRT/WebVTT caption synthesis in `app/lib/src/video/video_audio_track.dart` (`VideoAudioTrackSynthesizer`) reusing `BoardSoundService` / `SoundAcousticSpec`
- [x] Implemented cross-platform atomic temp `.part` disk sink (`app/lib/src/video/video_file_sink_native.dart` with `inspectMp4FileAtomsOnPlatform` seeking past `mdat` in `O(moov)` RAM) and Web memory sink (`app/lib/src/video/video_file_sink_stub.dart`)
- [x] Implemented clean-room GPL-free ISO/IEC 14496-12 Baseline `avc1` (`I_PCM` keyframes + `nal_ref_idc = 2` `P_SKIP` reference hold frames with `dec_ref_pic_marking`, `0xFFFFFFFF` 32-bit guard) and `'sowt'` PCM streaming muxer + `Mp4Inspector` (`inspectBytes` & `inspectSplitAtoms`) in `app/lib/src/video/video_mp4_writer.dart`
- [x] Implemented `VideoEncoderCapabilityProbe`, `StreamingVideoEncoder` (`O(W*H)` `1`-buffer bound, bounded LRU cache, live progress, post-loop cancel cleanup, empty-path & dotted-parent-dir safety, honest provenance) in `app/lib/src/video/video_encoder.dart` and `VideoExportController` (preview playback timer, scrubber, `_planEpoch` + encoding busy guard, `cancelExport`, `dispose()`) in `app/lib/src/video/video_export_controller.dart`
- [x] Added `6` comprehensive tests in `app/test/video_encoder_test.dart`; verified `flutter analyze` (`0` issues), `96/96` Flutter tests, `flutter build web --release`, `81` active Rust tests (`1` ignored deep Perft) + `cargo fmt`/`clippy`/`cargo deny check` clean, and obtained dual `security-licensing-auditor` (`5e43cd3b`) + `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`



## Stage 8 → Phase 8.2 — Subphase 8.2.2 (Game-to-Video Studio UI, PGN Upload/Paste, Batch Conversion & Export/Share — Stage 8 Complete)
- [x] Extended `app/lib/src/video/video_file_sink_native.dart` & `app/lib/src/video/video_file_sink_stub.dart` with `defaultVideoExportDirectoryOnPlatform`, `4 MiB`-capped `readLocalTextFileOnPlatform`, and `shareOrDownloadExportOnPlatform` (native disk status + Web `dart:js_interop` `Blob` download with `URL.revokeObjectURL`)
- [x] Extended `app/lib/src/video/video_export_controller.dart` with `VideoBatchItemStatus`, `VideoBatchQueueItem`, `ensureDefaultExportDirectory`, `ensureLibraryLoaded`, `buildPgnFromSession` (Rust `san`), `splitMultiGamePgn`, `extractPgnDisplayMeta`, `sanitizeFilenameSlug`, `loadPgnFileFromDisk`, `enqueueRawPgnCollection`, `runBatchQueue` (per-item error isolation & cooperative cancel), `cancelBatch`, `shareLastExport`, and `isPlanStale`
- [x] Built responsive `GameToVideoStudioPanel` (`app/lib/src/video/game_to_video_studio_panel.dart`) with active board game import, GM Classics library picker (preserving legal attribution), PGN paste / local `.pgn` loader, format/audio/overlay customization, live storyboard scrubber & play/pause, streaming export/cancel progress, save/download share, and Batch Queue card
- [x] Wired `GameToVideoStudioPanel` and live storyboard board preview (`_showingVideoStudio`, `_ensureVideoController`, `_openVideoStudio`, `open_video_studio_button`) cleanly into `app/lib/src/ui/studio_shell.dart` and updated `USER_GUIDE.md`
- [x] Added `2` E2E widget & batch PGN-to-Video tests (`app/test/video_studio_ui_test.dart` covering mobile `390x900` & desktop `1280x900`, invalid PGN rejection, 9:16 export, batch error isolation, and cancel orphan check); verified `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `81` active Rust tests (`1` ignored deep Perft), `cargo deny check`, `flutter analyze` (`0` issues), `98/98` Flutter tests, `flutter build web --release`, and dual `security-licensing-auditor` (`5e43cd3b`) + `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`
- [ ] Non-blocking `8.2.2` QA observations logged for future UX polish: (1) pause active video preview playback inside `StudioShell._clearOverlays()`, and (2) mark `isPlanStale` on direct text edits inside `GameToVideoStudioPanel`



## Stage 9 → Phase 9.1 — Subphase 9.1.1 (Interactive First-Run Onboarding, Opening/Endgame Drill Depth & Prep-to-FSRS Integration — Stage 9 Complete)
- [x] Implemented `OnboardingSkillLevel`, `OnboardingStateDto` (`app/lib/src/onboarding/onboarding_models.dart`), and SQLite persistence (`loadOnboardingState` / `saveOnboardingState` under `app_settings` in `app/lib/src/storage/studio_database.dart`, keeping v1 schema compatibility intact for Stage `10.1.1`)
- [x] Built lightweight 3-step dismissible `OnboardingWizardCard` (`app/lib/src/onboarding/onboarding_wizard_card.dart`) with inline first-run trigger (`database != null && !completed`) and Workspace Hub launcher (`open_onboarding_button`) in `app/lib/src/ui/studio_shell.dart`
- [x] Upgraded `AdaptiveTrainingController` (`app/lib/src/adaptive/adaptive_training_controller.dart`) with SQLite-persisted custom drill catalog (`loadCustomAdaptiveCatalog` / `saveCustomAdaptiveCatalog`), `upsertCustomDrillCard` (`chess_core::validatePositionFen`), and automatic `review:ply_*` blunder drill generation inside `ingestPostGameReview`
- [x] Wired `→ Repertoire`, `→ FSRS Drill`, and `Export All Openings -> FSRS Drills` across `PrepNotebookPanel` (`app/lib/src/openings/prep_notebook_panel.dart`) and `StudioShell` (`bridge.parsePgn` + `destroySession` cleanup — zero Dart chess rules), and resolved both `8.2.2` non-blocking QA items (`_clearOverlays()` video preview pause & `GameToVideoStudioPanel` text-edit `markPlanStale()`)
- [x] Added `2` E2E tests in `app/test/onboarding_prep_fsrs_test.dart` covering cold SQLite restart persistence, Workspace Hub re-open, Prep -> Repertoire -> FSRS export, blunder drill cards, and controller reload durability; verified `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `81` active Rust tests (`1` ignored deep Perft), `cargo deny check`, `flutter analyze` (`0` issues), `100/100` Flutter tests, `flutter build web --release`, and `qa-reviewer` (`5a9188bd`) `PASS / APPROVED`


## Stage 10 — Phase 10.1 — Subphase `10.1.1`: Cross-Platform SQLite Migration (`v1→v2`), Conflict-Safe Sync & Performance Optimization (`COMPLETE` — 0.7h)
- [x] Extended `crates/study_core/src/storage.rs` (`StudioSettingsSnapshot`) with backward-compatible `#[serde(default)]` onboarding & video defaults (`onboarding_completed`, `onboarding_skill_level`, `video_defaults_json`, `normalize_onboarding_skill_level`) and canonical LWW merge coverage in `crates/study_core/tests/curriculum_tests.rs`; rebuilt `target/release/studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`.
- [x] Upgraded `app/lib/src/storage/studio_database.dart` (`schemaVersion => 2`) with idempotent non-destructive `_migrateV1ToV2()` (`_hasTableColumn`, `updated_at_epoch_ms` columns, `video_export_presets` table, v2 indexes), added `VideoSettingsSnapshotDto`, `loadVideoSettings`/`saveVideoSettings`, and fixed `loadFullPayload()` to compute effective settings `updatedAtEpochMs = max(base, onboarding, video)` for LWW sync safety.
- [x] Added raw `PRAGMA user_version = 1` -> `v2` upgrade + multi-device LWW conflict tests (`app/test/storage_sync_test.dart`, `3/3`) and `NFR-01` FFI/raster stress benchmark (`app/test/performance_frame_budget_test.dart`, `4/4`).
- [x] Verified `cargo fmt --all -- --check`, `cargo clippy` (native & `wasm32`), `cargo test --workspace` (`81` active passed, `1` ignored), `cargo deny check`, `cargo audit` (`0` vulnerabilities), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`102/102`), `flutter build web --release`, plus dual approvals from `security-licensing-auditor` and `qa-reviewer`.
- [ ] **GATE (`10.1.1 → 11.1.1`):** Awaiting explicit user approval before starting Stage 11 (`11.1.1`).


## Stage 11 — Phase 11.1 — Subphase `11.1.1`: Security, Adversarial Fuzzing, Dependency/GPL Audit & ≥95% Coverage Certification (`COMPLETE` — 0.6h)
- [x] Added Stage 6–10 C-ABI roundtrip, bounds (`usize::MAX`, null-ptr), clamping, and 300-case deterministic adversarial fuzzing test (`ffi_exports_stage6_to_10_c_abi_roundtrips_and_adversarial_fuzz`) in `crates/studio_ffi/src/lib.rs`.
- [x] Verified `cargo fmt --all -- --check`, strict `cargo clippy` (native & `wasm32`), `82` active Rust tests + release deep Perft (`perft_deep_release_benchmarks ... ok`, `33.81s`), `cargo llvm-cov -p chess_core --summary-only` (`97.54%` lines, `97.87%` functions, `95.65%` regions; workspace `81.78%` lines), `cargo deny check`, `cargo audit` (`0` CVEs across `16` crates, `59` Dart packages, zero GPL/AGPL contagion, zero tracked secrets/keystores).
- [x] Verified `flutter analyze` (`0` issues), `flutter test -j 1 --coverage --reporter compact` (`102/102` passing; LCOV `14,453 / 16,434` lines = `87.95%`), and `flutter build web --release`.
- [x] Published [`docs/audit/SUBPHASE_11_1_AUDIT_REPORT.md`](file:///H:/chessmasterystudio/docs/audit/SUBPHASE_11_1_AUDIT_REPORT.md) and obtained tri-specialist approvals (`security-licensing-auditor`, `pawn-movement-verifier`, `qa-reviewer`).
- [ ] **GATE (`11.1.1 → 11.2.1`):** Awaiting explicit user approval before starting Stage 11 Phase `11.2` (`11.2.1`).


## Stage 11 — Phase 11.2 — Subphase `11.2.1`: 6-Platform CI/CD Verification, Real Artifact Testing, Provenance & Final Documentation (`COMPLETE` — 0.7h)
- [x] Rebuilt final release native/WASM/Web artifacts (`target/release/studio_ffi.dll` `4,100,096` B, `target/release/libstudio_ffi.a` `30,753,954` B, `app/assets/wasm/studio_ffi.wasm` `2,401,501` B, `app/build/web/` `36` files) and generated clean `app/build/web/SHA256SUMS.txt` (`36/36` verified with `0` mismatches).
- [x] Executed real local artifact smoke tests: HTTP `200` verification across all Web/PWA bundle assets (including `application/wasm` magic `00 61 73 6D`), direct Node WebAssembly instantiation of `app/build/web/assets/assets/wasm/studio_ffi.wasm` (`123` exports: `create_session`, `apply_move` `1. e4`, `build_video_render_plan` `7` plies / `282` frames, `destroy_session`), and post-build `102/102` Flutter FFI/golden tests directly against `target/release/studio_ffi.dll`.
- [x] Audited `.github/workflows/ci.yml` (`build-web`, `build-android`, `build-windows`, `build-linux`, `build-macos`, `build-ios-unsigned`) and `.github/workflows/release.yml`, honestly documenting local host gaps (`DevToolsActivePort` inactive, Visual Studio C++ & Android `cmdline-tools` not installed locally).
- [x] Published updated [`docs/release/RELEASE_PROVENANCE_v0.1.0.md`](file:///H:/chessmasterystudio/docs/release/RELEASE_PROVENANCE_v0.1.0.md), synchronized [`BUILD_AND_RELEASE.md`](file:///H:/chessmasterystudio/BUILD_AND_RELEASE.md), [`USER_GUIDE.md`](file:///H:/chessmasterystudio/USER_GUIDE.md), [`CODEBASE_MAP.md`](file:///H:/chessmasterystudio/CODEBASE_MAP.md), [`docs/PROJECT_WALKTHROUGH.md`](file:///H:/chessmasterystudio/docs/PROJECT_WALKTHROUGH.md), [`README.md`](file:///H:/chessmasterystudio/README.md), [`ROADMAP.md`](file:///H:/chessmasterystudio/ROADMAP.md), and [`STATUS_REGISTER.md`](file:///H:/chessmasterystudio/STATUS_REGISTER.md), and obtained `qa-reviewer` (`PASS / APPROVED`) final sign-off.
- [x] **RELEASE GATE COMPLETE (`Stages 0–11`):** All roadmap stages implemented, audited, verified, and documented (`v0.1.0`).


## Stage 12 — Phase 12.1 — Subphase `12.1.1`: Web Persistence Resilience, GM Studio Recovery & Built-In Offline Computer Sparring (`COMPLETE` — 1.8h)
- [x] Replaced failing `sql.js`-dependent browser initialization with pure-Dart `WebStoreBackend` (`app/lib/src/storage/storage_web_kv_stub.dart`, `storage_web_kv_web.dart`, `storage_executor_web.dart`, `web_store_backend.dart`, `studio_database.dart`) preserving `localStorage` state, `syncEndpointUrl`, `videoSettings`, FSRS/DNA telemetry, and all GM pack/progress/bookmark/note tables without requiring `sql.js`.
- [x] Wrapped `MasterGamesController.reloadPersistedState()` database hydration in `try/catch` guards so all `18` curated classics remain browsable and interactive even when persistence storage fails.
- [x] Added deterministic FIDE-legal offline sparring engine `crates/analysis_core/src/sparring.rs` (`#![forbid(unsafe_code)]`, `0` unwraps, strictly routed through `chess_core`) and exported `studio_ffi_select_sparring_move` / `studio_wasm_select_sparring_move` / `chessStudioWasm.selectSparringMove`, rebuilding `studio_ffi.dll` (`4,168,192` B) and `app/assets/wasm/studio_ffi.wasm` (`2,450,499` B).
- [x] Updated `PlayModeController`, `PlayPanelWidget`, and `play_models.dart` with `PlayOpponentMode` (`autoPreferStockfish` default, `builtInTactician`, `stockfishOnly`), immediately responding to `1. d4` offline with honest `"builtin_offline_sparring"` / `"Built-In Tactician (Offline — Not Stockfish)"` provenance while preserving strict Stockfish UCI separation; cleaned `EvalBarWidget` offline tooltip to avoid verbose text obscuring the board.
- [x] Verified full quality gates after final edits: `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo clippy --target wasm32-unknown-unknown`, `cargo test --workspace` (`84` active passed, `1` ignored deep Perft), `cargo deny check` (`ok`), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`104/104` passed), `flutter build web --release`, and independent `security-licensing-auditor` + `qa-reviewer` `APPROVED` verdicts.


## Stage 12 — Phase 12.1 — Subphase `12.1.2`: Decodable H.264 CAVLC MP4 Encoder, Web Rasterizer Fix & Playback Controls (`COMPLETE` — 1.5h)
- [x] Implemented clean-room pure-Dart ITU-T H.264 Constrained Baseline `Intra_16x16` + Chroma `8x8` CAVLC encoder ([video_h264_cavlc.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_h264_cavlc.dart)) with Tables 9-5/9-7/9-9/9-10, H.264 §7.3.1 `0x03` RBSP->EBSP emulation prevention, §8.3.4.1 Table 8-5 subblock Chroma DC prediction, and `dart2js`-safe non-negative arithmetic offsets (`(32896 - ...) >> 8` chroma + `65536 >> 6 - 1024` IDCT headroom).
- [x] Replaced raw `I_PCM` MBs and 4-bit wrapping `frame_num` in [video_mp4_writer.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_mp4_writer.dart) with `H264BaselineIntraEncoder`, `MaxFrameNum = 256` (`log2_max_frame_num_minus4 = 4`) + automatic IDR splits, `direct_8x8_inference_flag = 1`, explicit BT.601 VUI colorimetry, and `disable_deblocking_filter_idc = 1`, cutting file sizes dramatically (`~1 MB` for multi-ply HD + PCM audio) while decoding cleanly across Windows players, VLC, and browsers.
- [x] Built [video_cpu_rasterizer.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_cpu_rasterizer.dart) and wired it into [video_frame_rasterizer.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_frame_rasterizer.dart) (`kIsWeb`, `forceCpuRasterizer`, and automatic uniform-contrast GPU readback fallback) preserving strictly constant single-buffer `O(W*H*4)` RAM with crisp anti-aliased pieces, squares, arrows, and mixed-case `5x7` annotations.
- [x] Added study-friendly pacing (`msPerPly = 1800`, `1600 ms` preview interval, Export Pace chips `0.8s..3.5s/move`), Rewind / Prev / Play-Pause / Next / End / Loop transport, Playback Speed (`0.25x`..`2.0x`), Move Annotation Card, and clickable Move Timeline Chips across [video_export_controller.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_export_controller.dart) and [game_to_video_studio_panel.dart](file:///H:/chessmasterystudio/app/lib/src/video/game_to_video_studio_panel.dart).
- [x] Verified with real `vlc.exe` PNG decoding (`vlc_frame_*.png` visually confirmed crisp), `security-licensing-auditor` (`APPROVED`), `qa-reviewer` (`APPROVED`), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`107/107` passed after final edit), and `flutter build web --release`.



## Stage 12 — Phase 12.2 — Subphase `12.2.1`: 36 WCAG-Audited Board Themes, 4 Vector Piece Styles & Quick Theme Picker (`COMPLETE` — 0.8h)
- [x] Expanded `BoardThemePreset` and `BoardThemeRegistry` ([board_theme.dart](file:///H:/chessmasterystudio/app/lib/src/board/board_theme.dart)) from `8` to `36` categorized presets across `BoardThemeCategory` (`tournament`, `minimalAndStone`, `darkAndNeon`, `editorialAndPastel`, `accessibility`) with automatic WCAG 2.1 AA+ foreground repair, `byCategory(...)`, and `search(...)`.
- [x] Added `modernNeo` and `tournamentClub` pure-Flutter custom `Canvas` piece renderers (`4` `VectorPieceStyle` sets total) in [vector_piece_painter.dart](file:///H:/chessmasterystudio/app/lib/src/board/vector_piece_painter.dart) without external SVG/font dependencies.
- [x] Created searchable, wrap-categorized visual swatch picker [board_theme_picker.dart](file:///H:/chessmasterystudio/app/lib/src/board/board_theme_picker.dart) and wired a 1-click top-bar `quick_theme_picker_button` (`quick_theme_picker_dialog`) + Board Controls integration into [studio_shell.dart](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- [x] Updated & expanded widget/unit/golden tests ([accessibility_theme_studio_test.dart](file:///H:/chessmasterystudio/app/test/accessibility_theme_studio_test.dart), [board_canvas_test.dart](file:///H:/chessmasterystudio/app/test/board_canvas_test.dart), and AppBar chrome goldens), verifying `flutter analyze` (`0` issues), `108/108` Flutter tests passing, `flutter build web --release`, `cargo deny`/`cargo audit` clean, and independent `qa-reviewer` (`bea63454`) + `security-licensing-auditor` (`5a5f4b9c`) `APPROVED` verdicts.
- [ ] **GATE (`12.2.1 → 12.3.1`):** Awaiting explicit user approval before starting Stage 12 Phase `12.3` (`12.3.1`).


## Stage 12 — Phase 12.3 — Subphase `12.3.1`: Structured Beginner-to-GM Academy, Visual Coach & Low-Click UX (`COMPLETE` — 1.1h)
- [x] Created [learning_path_models.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/learning_path_models.dart) defining the 5 structured mastery stages (`AcademyStage`: `Beginner` T1–2, `Improver` T3–4, `Club` T5–6, `Master` T7–8, `Grandmaster` T9) and 4 FIDE-valid simulation scenarios (`GuidedSimulationPreset.presets`).
- [x] Upgraded [lesson_player_widget.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart) with `academy_learning_path_card` (completion progress bar, stage filter chips `academy_stage_*`, `Continue` CTA, and 1-click links to Historic GM Classics, FSRS Puzzles, and Guided Simulations).
- [x] Upgraded [coach_panel_widget.dart](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart) with live visual board arrows (`onArrowsChanged` -> `ChessBoardView.arrows`), 1-tap `coach_quick_candidates_row` pills, and `coach_recommendations_card` driven by Mistake DNA / FSRS due counts and current tactical motifs.
- [x] Added Guided Practice Simulations (`play_simulation_card` launching FENs strictly through `chess_core`) in [play_panel_widget.dart](file:///H:/chessmasterystudio/app/lib/src/play/play_panel_widget.dart) and pinned the 1-click `quick_launch_bar` (`Play AI`, `Academy`, `AI Coach`, `GM Classics`, `Puzzles & DNA`, `Video`, `Themes`) above workspace tabs across mobile, tablet, and desktop in [studio_shell.dart](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- [x] Added [academy_ux_overhaul_test.dart](file:///H:/chessmasterystudio/app/test/academy_ux_overhaul_test.dart), refreshed full-shell goldens ([lesson_player_guided_demo.png](file:///H:/chessmasterystudio/app/test/goldens/lesson_player_guided_demo.png), [variation_tree_time_machine.png](file:///H:/chessmasterystudio/app/test/goldens/variation_tree_time_machine.png)), verified `flutter analyze` (`0` issues), `110/110` Flutter tests passing, `flutter build web --release`, `cargo deny check` clean, and obtained independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) `APPROVED` verdicts.
- [x] **STAGE 12 GATE COMPLETE (`12.1.1 → 12.1.2 → 12.2.1 → 12.3.1`):** All user remediation & enhancement phases implemented, audited, verified, and documented.


## Stage 13 — Phase 13.1 — Subphase `13.1.1`: Desktop Layout & Navigation Consolidation (`COMPLETE` — 0.9h)
- [x] Fixed `AppBar` right-edge clipping on `flip_board_button` in [studio_shell.dart](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) (`titleSpacing: 12`, `MaterialTapTargetSize.shrinkWrap` 44×44 constraints, trailing `SizedBox(width: 8)`).
- [x] Redesigned `_buildDesktopLayout` in [studio_shell.dart](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) around a centered `ConstrainedBox(maxWidth: 1680)` composition pairing the chessboard cleanly (`24px` gap) with a proportional `420–640px` `desktop_inspector_container`, eliminating center-right wide-desktop void.
- [x] Consolidated redundant 3-row navigation into unified `_buildUnifiedPrimaryNavItems` (`primary_nav_bar`) removing duplicate `Play AI`/`Play`, `Academy`/`Learn`, and `AI Coach`/`Coach` rows and preventing `GM Classics` clipping across desktop, tablet, and mobile.
- [x] Expanded [academy_ux_overhaul_test.dart](file:///H:/chessmasterystudio/app/test/academy_ux_overhaul_test.dart) across `1280x720`, `1920x1080`, `768x1024`, and `360x800`, refreshed shell layout goldens ([lesson_player_guided_demo.png](file:///H:/chessmasterystudio/app/test/goldens/lesson_player_guided_demo.png), [variation_tree_time_machine.png](file:///H:/chessmasterystudio/app/test/goldens/variation_tree_time_machine.png)), verified `flutter analyze` (`0` issues), `114/114` Flutter tests passing, `flutter build web --release`, and `qa-reviewer` (`bea63454`) `APPROVED`.
- [ ] **GATE (`13.1.1 → 13.1.2`):** Awaiting explicit user approval before starting Subphase `13.1.2` (Academy & Coach Visual Declutter).


## Stage 13 — Phase 13.1 — Subphase `13.1.2`: Academy & Coach Visual Declutter (`COMPLETE` — 0.8h)
- [x] Removed leaked `schema v...` metadata from `_buildModuleMetadataCard` in [lesson_player_widget.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart), displaying learner-friendly `Stage · Tier · Study time` labels instead.
- [x] Replaced truncating single-line module `ChoiceChip`s (`...Fortresse`, `...Conver`) with wrapping multi-line `_buildModuleSelectorPill` containers in [lesson_player_widget.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart).
- [x] Elevated `coach_explain_button` (`Explain Position`, 44dp primary button) immediately under `_buildSegmentedCoachModeBar` and compact `_buildSegmentedFocusStrip` (`Overview | Threats | Plan | King Safety`), collapsing secondary provider/LLM controls into `_buildProviderSettingsDrawer` (with auto `Scrollable.ensureVisible`) in [coach_panel_widget.dart](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart).
- [x] Updated [academy_ux_overhaul_test.dart](file:///H:/chessmasterystudio/app/test/academy_ux_overhaul_test.dart) (`schema v` absence + Coach hierarchy checks) and refreshed [lesson_player_guided_demo.png](file:///H:/chessmasterystudio/app/test/goldens/lesson_player_guided_demo.png); verified `flutter analyze` (`0`), `114/114` Flutter tests passing, `flutter build web --release`, and `qa-reviewer` (`bea63454`) `APPROVED`.
- [ ] **GATE (`13.1.2 → 13.2.1`):** Awaiting explicit user approval before starting Phase `13.2` / Subphase `13.2.1` (SAN Candidate Ranking & Auto-Clear Overlays).


## Stage 13 — Phase 13.2 — Subphase `13.2.1`: SAN Candidate Ranking & Auto-Clear Overlays (`COMPLETE` — 1.3h)
- [x] Added authoritative FIDE `san: Option<String>` via `chess_core::format_san` on `LegalMoveDto` across all `studio_ffi` session, transition, PGN, variation-tree, and curriculum-exercise handlers ([dto.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/dto.rs), [service.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/service.rs), [curriculum_service.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs)).
- [x] Added `RankedCandidateMove` + `rank_candidate_moves` in [coach.rs](file:///H:/chessmasterystudio/crates/analysis_core/src/coach.rs) (prioritizing genuine UCI Multi-PV lines, checkmates/checks, promotions, captures, castling, and central development) and exposed `studio_ffi_rank_candidate_moves` / `studio_wasm_rank_candidate_moves` across [engine_service.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/engine_service.rs), [ffi_exports.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [wasm_bridge.js](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), and [studio_bridge.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart).
- [x] Updated [coach_panel_widget.dart](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart) (`coach_quick_candidates_row` + `coach_candidate_dropdown`) to display pure ranked FIDE SAN (`e4`, `Nf3`, `b8=Q+`), normalized `PieceKindDto.fromWire` in [bridge_models.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/bridge_models.dart), added segmented button `Semantics`/`InkWell`, and auto-cleared `_coachArrows` on FEN/epoch change in [studio_shell.dart](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- [x] Updated `serde_json` (`1.0.154 -> 1.0.157`), added Rust + Flutter regression tests ([coach_panel_test.dart](file:///H:/chessmasterystudio/app/test/coach_panel_test.dart)), rebuilt release `.dll` & `studio_ffi.wasm`, verified `cargo fmt`/`clippy`/`test` (`88` active + `1` ignored Perft), `cargo deny`/`audit`, `flutter analyze` (`0` issues), `116/116` Flutter tests, `flutter build web --release`, and obtained independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) `APPROVED` verdicts.
- [ ] **GATE (`13.2.1 -> 13.2.2`):** Awaiting explicit user approval before starting Subphase `13.2.2` (Multi-Monitor & Resizable Split-Pane Support).


## Stage 13 — Phase 13.2 — Subphase `13.2.2`: Multi-Monitor & Resizable Split-Pane Support (`COMPLETE` — 1.1h)
- [x] Added [workspace_window_helper.dart](file:///H:/chessmasterystudio/app/lib/src/ui/workspace_window_helper.dart), [workspace_window_stub.dart](file:///H:/chessmasterystudio/app/lib/src/ui/workspace_window_stub.dart), [workspace_window_web.dart](file:///H:/chessmasterystudio/app/lib/src/ui/workspace_window_web.dart), and `window.chessStudioWorkspaceWindow` in [wasm_bridge.js](file:///H:/chessmasterystudio/app/web/wasm_bridge.js) enabling Web companion popout windows (`?view=board|inspector&fen=...`) with live `BroadcastChannel('chess_mastery_studio_sync')` FEN synchronization across displays without adding external pub packages.
- [x] Implemented smooth draggable `_buildVerticalSplitDivider` on Desktop (`[0.28, 0.58]`) and Tablet (`[0.32, 0.56]`) with `SystemMouseCursors.resizeColumn`, semantic slider label, and double-tap balanced reset in [studio_shell.dart](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- [x] Added `LayoutBuilder` `>=600px`-gated AppBar layout switcher (`workspace_layout_menu_button` with split presets, popout, fullscreen), `detach_workspace_button`, draggable/resizable/minimizable `_buildDetachedWorkspaceLayout`, `StudioWindowRole.boardOnly`/`inspectorOnly` multi-monitor layouts + `restore_studio_window_button`, and `Esc` exit bubbling in [chess_board_widget.dart](file:///H:/chessmasterystudio/app/lib/src/board/chess_board_widget.dart).
- [x] Added [split_pane_multimonitor_test.dart](file:///H:/chessmasterystudio/app/test/split_pane_multimonitor_test.dart) (`5` tests), refreshed `StudioShell` goldens ([lesson_player_guided_demo.png](file:///H:/chessmasterystudio/app/test/goldens/lesson_player_guided_demo.png), [variation_tree_time_machine.png](file:///H:/chessmasterystudio/app/test/goldens/variation_tree_time_machine.png)), verified `flutter analyze` (`0` issues), `121/121` Flutter tests passing across `320x568`–`1920x1080`, `flutter build web --release`, Rust `fmt`/`clippy`/`cargo deny`, and obtained `qa-reviewer` (`bea63454`) `APPROVED`.
- [ ] **STAGE 13 GATE (`13.2.2 -> 14.1.1`):** Awaiting explicit user approval before starting Stage `14` — Subphase `14.1.1` (Zero-Config Stockfish WASM for Web).


## Stage 14 — Phase 14.1 — Subphase `14.1.1`: Zero-Config Stockfish WASM for Web (`COMPLETE` — 1.4h)
- [x] Bundled isolated upstream `stockfish@19.0.2` (`GPL-3.0`) WebWorker binaries (`stockfish-19-lite.js`, `stockfish-19-lite.wasm`, `stockfish-19-lite-single.js`, `stockfish-19-lite-single.wasm`) plus verbatim [Copying.txt](file:///H:/chessmasterystudio/app/web/stockfish/Copying.txt) and SHA-256 [NOTICE.txt](file:///H:/chessmasterystudio/app/web/stockfish/NOTICE.txt) under `app/web/stockfish/`, strictly isolated behind the browser WebWorker `postMessage` boundary (`ADR-0002`, [LICENSES.md](file:///H:/chessmasterystudio/LICENSES.md)).
- [x] Implemented automatic `COOP`/`COEP` (`crossOriginIsolated` + `SharedArrayBuffer`) capability detection in [wasm_bridge.js](file:///H:/chessmasterystudio/app/web/wasm_bridge.js) (`window.chessStudioWebEngine.detectCapabilities`) and [web_engine_capabilities.dart](file:///H:/chessmasterystudio/app/lib/src/engine/web_engine_capabilities.dart), routing multi-thread WASM cleanly with automatic single-thread fallback in [engine_service_web.dart](file:///H:/chessmasterystudio/app/lib/src/engine/engine_service_web.dart) and [stockfish_worker.js](file:///H:/chessmasterystudio/app/web/stockfish_worker.js).
- [x] Added zero-config Web startup auto-connect (`_autoConnectWebEngine`) and `MoveTimeLimitDto(750)` Web search cap in [studio_shell.dart](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart), plus updated Web hint text in [engine_manager_panel.dart](file:///H:/chessmasterystudio/app/lib/src/engine/engine_manager_panel.dart) and [engine_platform_paths_web.dart](file:///H:/chessmasterystudio/app/lib/src/engine/engine_platform_paths_web.dart).
- [x] Added Stockfish 19 WASM UCI regression tests in [uci_protocol_tests.rs](file:///H:/chessmasterystudio/crates/engine_uci/tests/uci_protocol_tests.rs) and `WebEngineWorkerPlan` unit tests in [engine_manager_test.dart](file:///H:/chessmasterystudio/app/test/engine_manager_test.dart); verified `cargo fmt`/`clippy`/`test` (`89` active + `1` ignored Perft), `cargo deny`/`audit`, `flutter analyze` (`0` issues), `122/122` Flutter tests, `flutter build web --release` (`app/build/web/stockfish/` SHA-256 verified), and obtained independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) `APPROVED` verdicts.
- [ ] **GATE (`14.1.1 -> 14.2.1`):** Awaiting explicit user approval before starting Subphase `14.2.1` (4-Persona AI Coach System).



## Stage 14 — Phase 14.2 — Subphase `14.2.1`: 4-Persona AI Coach System (`COMPLETE` — 0.9h)
- [x] Implemented `CoachPersona` (`Beginner`, `Tactical`, `Strategic`, `Grandmaster`), `CoachVisualArrow`, persona-tailored `OfflineGroundedCoach::explain_with_persona`, `explain_position_with_persona`, `build_llm_coach_prompt_for_persona`, and visual-first arrow generation in [coach.rs](file:///H:/chessmasterystudio/crates/analysis_core/src/coach.rs) & [lib.rs](file:///H:/chessmasterystudio/crates/analysis_core/src/lib.rs) (emitting `"best"`/`"candidate"`/`"alternative"` strictly from genuine UCI Multi-PV lines and `"instructional"`/`"threat"`/`"defense"` arrows offline).
- [x] Wired `persona` (`#[serde(default)]`) into `ExplainPositionRequestDto` and `BuildLlmPromptRequestDto` inside [engine_service.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/engine_service.rs) and rebuilt both native `studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`.
- [x] Added `CoachPersonaDto` & `CoachVisualArrowDto` (`toBoardArrowSpec`) in [coach_models.dart](file:///H:/chessmasterystudio/app/lib/src/coach/coach_models.dart), forwarded `persona` cleanly through [studio_bridge.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), [studio_bridge_native.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge_native.dart), [studio_bridge_web.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge_web.dart), [coach_adapter.dart](file:///H:/chessmasterystudio/app/lib/src/coach/coach_adapter.dart), and [llm_coach_adapter.dart](file:///H:/chessmasterystudio/app/lib/src/coach/llm_coach_adapter.dart).
- [x] Added 4-chip `coach_persona_selector`, `coach_persona_badge`, concise arrow callout pills, and live `onArrowsChanged` emission inside [coach_panel_widget.dart](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart).
- [x] Added Rust + Flutter persona/arrow regression tests ([coach.rs](file:///H:/chessmasterystudio/crates/analysis_core/src/coach.rs), [coach_panel_test.dart](file:///H:/chessmasterystudio/app/test/coach_panel_test.dart)); verified `cargo fmt`/`clippy`/`test` (`90` active passed + `1` ignored Perft), `cargo deny check`, `flutter analyze` (`0` issues), `123/123` Flutter tests passing, `flutter build web --release`, and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) `APPROVED` verdicts.
- [ ] **Non-blocking QA note for `14.2.2`:** Include `${arrow.layer}` in `ValueKey('coach_arrow_chip_${arrow.from}_${arrow.to}_${arrow.layer}')` in `coach_panel_widget.dart`.
- [ ] **GATE (`14.2.1 -> 14.2.2`):** Awaiting explicit user approval before starting Subphase `14.2.2` (Deep-Linked Study Plans & Weakness Routing).



## Stage 14 — Phase 14.2 — Subphase `14.2.2`: Deep-Linked Study Plans & Weakness Routing (`COMPLETE` — 0.5h)
- [x] Added `LessonRecommendationTarget` and canonical `AcademyStage.resolveForMotif` inside [learning_path_models.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/learning_path_models.dart) (`forTopicTag` delegates directly to it) mapping all tactical alerts, structural observations, and Mistake DNA weakness axes deterministically onto real `assets/curriculum/manifest.json` `moduleId`s.
- [x] Upgraded `onOpenRecommendedLesson` to `ValueChanged<String>?` in [coach_panel_widget.dart](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart), expanded `_resolveRecommendedMotif` across tactical, positional, and Mistake DNA signals, labeled `coach_rec_lesson_button` with `'Study: <Title>'` + `Mistake DNA Plan`, and applied the `14.2.1` QA key fix (`coach_arrow_chip_${arrow.from}_${arrow.to}_${arrow.layer}`).
- [x] Wired `_openAcademyTab(moduleId: moduleId)` into [studio_shell.dart](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) and updated `initState()` in [lesson_player_widget.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart) so freshly mounted Academy views open `widget.requestedModuleId` immediately when curriculum modules are already cached.
- [x] Added 3 Subphase `14.2.2` unit + `StudioShell` E2E tests in [academy_ux_overhaul_test.dart](file:///H:/chessmasterystudio/app/test/academy_ux_overhaul_test.dart); verified `flutter analyze` (`0` issues), `126/126` Flutter tests passing, `flutter build web --release`, `cargo fmt --all -- --check` & `cargo deny check` clean, and independent `qa-reviewer` (`bea63454`) **`APPROVED`**.
- [ ] **STAGE 14 GATE (`14.2.2 -> 15.1.1`):** Awaiting explicit user approval before starting Stage `15` — Subphase `15.1.1` (Mastery Certification Engine `crates/study_core`, `curriculum/`).



## Stage 15 — Phase 15.1 — Subphase `15.1.1`: Mastery Certification Engine (`COMPLETE` — 1.1h)
- [x] Implemented `MasteryTier` (`Beginner`, `Intermediate`, `Advanced`, `Expert`, `Master`, `Grandmaster`), `get_certification_overview`, `evaluate_certification_exam`, deterministic FNV-1a64 digest signing, and XML-escaped vector SVG + Markdown certificate synthesis in [certification.rs](file:///H:/chessmasterystudio/crates/study_core/src/certification.rs) & [lib.rs](file:///H:/chessmasterystudio/crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`).
- [x] Exposed `handle_get_certification_overview` and `handle_evaluate_certification_exam` across [curriculum_service.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [ffi_exports.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [wasm_bridge.js](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [studio_bridge.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), [studio_bridge_native.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge_native.dart), and [studio_bridge_web.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge_web.dart), rebuilding both native `studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`.
- [x] Added `MasteryCertificateDto` persistence in [studio_database.dart](file:///H:/chessmasterystudio/app/lib/src/storage/studio_database.dart) & [web_store_backend.dart](file:///H:/chessmasterystudio/app/lib/src/storage/web_store_backend.dart) and built printable `.svg` / `.html` exporter ([certificate_exporter.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/certificate_exporter.dart)) + interactive `CertificationPanel` (`Certificates` tab in [lesson_player_widget.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart)) driving live `ExerciseSession` exams on the chessboard.
- [x] Added Rust & Flutter unit/UI/E2E suites ([certification.rs](file:///H:/chessmasterystudio/crates/study_core/src/certification.rs), [certification_engine_test.dart](file:///H:/chessmasterystudio/app/test/certification_engine_test.dart)); verified `cargo fmt`/`clippy`/`test` (`92` active passed + `1` ignored Perft), `cargo deny`/`audit`, `flutter analyze` (`0` issues), `129/129` Flutter tests passing, `flutter build web --release`, and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.
- [ ] **Non-blocking polish notes for `15.1.2`:** (a) Escape `certificateId`/`verificationDigest` in `buildPrintableCertificateHtml` (`certificate_exporter.dart`); (b) Clear board presentation in `CertificationPanel._cancelExam()` and dispose idle `_activeExercise` when leaving `_LessonSubMode.exercise` (`lesson_player_widget.dart`).
- [ ] **GATE (`15.1.1 -> 15.1.2`):** Awaiting explicit user approval before starting Subphase `15.1.2` (Timed Tactical Modes — Puzzle Rush / Survival).



## Stage 15 — Phase 15.1 — Subphase `15.1.2`: Timed Tactical Modes (Puzzle Rush / Survival -> FSRS & Mistake DNA) (`COMPLETE` — 1.1h)
- [x] Implemented `TimedTacticsMode` (`rush_3m` 180s, `rush_5m` 300s, `survival` 3 strikes), `build_timed_tactical_ladder()` (difficulty-sorted Tiers 1..9 from `builtin_curriculum_modules()`), and `evaluate_timed_tactical_run()` (emitting `StudyTelemetryEvent`s, FSRS v4.5 card schedules, recomputed `MistakeDnaProfile`, and prioritized `AdaptiveQueueItem` list) inside [tactics_rush.rs](file:///H:/chessmasterystudio/crates/study_core/src/tactics_rush.rs) & [lib.rs](file:///H:/chessmasterystudio/crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`).
- [x] Exposed `handle_get_timed_tactical_ladder` and `handle_complete_timed_tactical_run` across [curriculum_service.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [ffi_exports.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [wasm_bridge.js](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [studio_bridge.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), [studio_bridge_native.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge_native.dart), and [studio_bridge_web.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge_web.dart), rebuilding `studio_ffi.dll` & `app/assets/wasm/studio_ffi.wasm`.
- [x] Added `AdaptiveTrainingController.loadTimedTacticalLadder` and `ingestTimedTacticalRun` (`rush:*` custom catalog + SQLite/`WebStoreBackend` persistence) in [adaptive_training_controller.dart](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_training_controller.dart), built [timed_tactical_panel.dart](file:///H:/chessmasterystudio/app/lib/src/adaptive/timed_tactical_panel.dart), and wired `adaptive_tab_timed_tactics` + live `_adaptivePresentation` chessboard routing into [adaptive_analytics_panel.dart](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_analytics_panel.dart) & [studio_shell.dart](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- [x] Resolved all `15.1.1` non-blocking polish items: `_escapeHtml` on all metadata fields in [certificate_exporter.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/certificate_exporter.dart), board presentation clear in `CertificationPanel._cancelExam()` ([certification_panel.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/certification_panel.dart)), and `_disposeActiveExerciseQuietly()` when leaving `_LessonSubMode.exercise` ([lesson_player_widget.dart](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart)).
- [x] Added [timed_tactical_modes_test.dart](file:///H:/chessmasterystudio/app/test/timed_tactical_modes_test.dart) (`3` tests); verified `cargo fmt`/`clippy`/`test` (`94` active passed + `1` ignored Perft), `cargo deny`/`audit`, `flutter analyze` (`0` issues), `132/132` Flutter tests passing, `flutter build web --release`, and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.
- [ ] **GATE (`15.1.2 -> 15.2.1`):** Awaiting explicit user approval before starting Phase `15.2` / Subphase `15.2.1` (Video Studio & Theme Debt Closure).


### Phase 15.2 — Video Studio & Theme Debt Closure (Subphase 15.2.1 Complete)
- [x] Added full procedural `modernNeo` silhouettes (`_drawModernNeoPiece`) and `tournamentClub` weighted pedestal/crest accents (`_drawTournamentClubAccents`) with exhaustive `VectorPieceStyle` parity in [video_cpu_rasterizer.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_cpu_rasterizer.dart) matching [vector_piece_painter.dart](file:///H:/chessmasterystudio/app/lib/src/board/vector_piece_painter.dart).
- [x] Explicitly serialized `'texture'` (`BoardSurfaceTexture`) and `'is_high_contrast'` (`bool`) with safe `base` fallbacks in [board_theme.dart](file:///H:/chessmasterystudio/app/lib/src/board/board_theme.dart) (`toOverrideMap` / `fromOverrideMap`).
- [x] Added lossless theme serialization test in [theme_persistence_test.dart](file:///H:/chessmasterystudio/app/test/theme_persistence_test.dart) and 4-style `VectorPieceStyle` silhouette parity test in [video_frame_rasterizer_test.dart](file:///H:/chessmasterystudio/app/test/video_frame_rasterizer_test.dart); verified `cargo fmt --all -- --check`, `cargo deny check`, `flutter analyze` (`0` issues), `134/134` Flutter tests passing, `flutter build web --release`, and independent `qa-reviewer` (`bea63454`) **`APPROVED`**.
- [ ] **STAGE 15 GATE (`15.2.1 -> 16.1.1`):** Awaiting explicit user approval before starting Stage `16` / Subphase `16.1.1` (Antigravity IDE Multi-Agent Configuration).

### Stage 16 — Antigravity IDE Multi-Agent Configuration (Subphase 16.1.1 Complete)
- [x] Created canonical [workspace.json](file:///H:/chessmasterystudio/.antigravity/workspace.json) manifest and [engineering-contract.md](file:///H:/chessmasterystudio/.antigravity/contracts/engineering-contract.md) declaring all 11 required specialist roles (`product-architect`, `chess-engine`, `learning-experience`, `ux-ui`, `frontend`, `backend`, `devops`, `qa`, `security`, `performance`, `release-management`) and binding legacy `.agents/agents/` aliases.
- [x] Authored 11 specialist agent profiles under [`.antigravity/agents/`](file:///H:/chessmasterystudio/.antigravity/agents/), 4 domain skills under [`.antigravity/skills/`](file:///H:/chessmasterystudio/.antigravity/skills/) (`engine-stockfish-isolation`, `flutter-rust-wasm-bridge`, `adaptive-learning-authoring`, `release-provenance-checklist`) registered cleanly via [skills.json](file:///H:/chessmasterystudio/.agents/skills.json), and 3 multi-agent workflows (`subphase-delivery.md`, `architecture-feature-spec.md`, `multi-platform-release.md`), synced into [AGENTS.md](file:///H:/chessmasterystudio/AGENTS.md) and [AGENT_GUIDELINES.md](file:///H:/chessmasterystudio/AGENT_GUIDELINES.md).
- [x] Added [antigravity_workspace_config_test.dart](file:///H:/chessmasterystudio/app/test/antigravity_workspace_config_test.dart) verifying manifest JSON, all 11 agents, skill YAML frontmatter, workflows, owned directories, and referenced concrete repo paths; observed `cargo fmt --all -- --check`, `cargo deny check`, `flutter analyze` (`0` issues), `135/135` Flutter tests passing, `flutter build web --release`, and independent `qa-reviewer` (`bea63454`) **`APPROVED`**.
- [ ] **STAGE 16 GATE (`16.1.1 -> 17.1.1`):** Awaiting explicit user approval before starting Stage `17` / Subphase `17.1.1` (GitHub Actions Manual Platform Matrix).

### Phase 17.1 — Production CI/CD & Manual Platform Matrix (Subphase 17.1.1 Complete)
- [x] Updated [ci.yml](file:///H:/chessmasterystudio/.github/workflows/ci.yml) & [release.yml](file:///H:/chessmasterystudio/.github/workflows/release.yml) for `workflow_dispatch` All or single target (`windows`, `linux`, `macos`, `android`, `ios`, `web`) gated behind `test-rust`, `test-flutter`, `security-license-audit`, and `prepare-release-metadata` (`BUILD_VERSION.json` + `CHANGELOG_GENERATED.md`).
- [x] Added [chess_mastery_studio.iss](file:///H:/chessmasterystudio/packaging/windows/chess_mastery_studio.iss), versioned/arch-aware packaging (`--build-name`/`--build-number`, separated `chess-mastery-studio-web-*` vs `chess-mastery-studio-web-site-*`), semver regex + `env:` injection hardening, and least-privilege `permissions: contents: read` with `publish-release` scoped writes; synced [BUILD_AND_RELEASE.md](file:///H:/chessmasterystudio/BUILD_AND_RELEASE.md).
- [x] Added YAML/matrix validation suite in [github_workflows_validation_test.dart](file:///H:/chessmasterystudio/app/test/github_workflows_validation_test.dart); observed `cargo fmt --all -- --check`, `cargo deny check`, `flutter analyze` (`0` issues), `136/136` Flutter tests passing, `flutter build web --release`, and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.
- [ ] **SUBPHASE GATE (`17.1.1 -> 17.1.2`):** Awaiting explicit user approval before starting Subphase `17.1.2` (`v0.2.0` Release Provenance & Full Sign-Off).

### Phase 17.1 — Production CI/CD & Manual Platform Matrix (Subphase 17.1.2 Complete — `v0.2.0` Signed Off)
- [x] Synchronized release version `0.2.0` / `0.2.0+2` across [Cargo.toml](file:///H:/chessmasterystudio/Cargo.toml), [lib.rs](file:///H:/chessmasterystudio/crates/chess_core/src/lib.rs), [pubspec.yaml](file:///H:/chessmasterystudio/app/pubspec.yaml), and [BUILD_AND_RELEASE.md](file:///H:/chessmasterystudio/BUILD_AND_RELEASE.md).
- [x] Rebuilt `v0.2.0` release binaries (`target/release/studio_ffi.dll`, `target/release/libstudio_ffi.a`, `app/assets/wasm/studio_ffi.wasm`, and `app/build/web/`), generated root [SHA256SUMS.txt](file:///H:/chessmasterystudio/SHA256SUMS.txt) (`9/9` verified) + `app/build/web/SHA256SUMS.txt` (`42/42` verified, `0` mismatches), and authored [RELEASE_PROVENANCE_v0.2.0.md](file:///H:/chessmasterystudio/docs/release/RELEASE_PROVENANCE_v0.2.0.md).
- [x] Completed full release gates: `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`94` active passed + `1` ignored Perft), `cargo test -p chess_core --release -- --ignored perft` (`33.71s`), `cargo deny check`, `cargo audit`, `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`136/136` passed), HTTP `200` bundle verification on `:8765`, Node WASM smoke execution (`134` exports / `68` `studio_wasm_*`), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.
- [x] **STAGES 13–17 COMPLETE (`v0.2.0`):** All Subphases `13.1.1` through `17.1.2` verified, audited, and signed off.

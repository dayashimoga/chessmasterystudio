# Changelog — Chess Mastery Studio

> **POLICY:** This file is **APPEND-ONLY**. Never overwrite or rewrite historical changelog entries.

---

## [0.0.1-subphase-0.1] — 2026-12-02

### Added
- Initialized Git repository on `main` with cross-platform `.gitignore` and `.gitattributes`.
- Created [REQUIREMENTS.md](./REQUIREMENTS.md) defining product vision, target platforms, non-negotiable chess correctness rules (`CR-01`–`CR-07`), functional/non-functional requirements, and Subphase 0.1 acceptance criteria.
- Created [ARCHITECTURE.md](./ARCHITECTURE.md) defining Rust/Flutter module boundaries, `flutter_rust_bridge` FFI/WASM contract, transaction-based move & animation pipeline, isolated preview layer, GPLv3 containment strategy, and performance budgets.
- Created foundational Architecture Decision Records in [docs/adr/](./docs/adr/README.md):
  - `ADR-0001`: Tech Stack Selection and Module Boundaries
  - `ADR-0002`: Licensing Strategy and GPLv3 Containment
  - `ADR-0003`: Authoritative Transaction-Based Chess Core & Preview Isolation
  - `ADR-0004`: Stockfish UCI Integration & Analysis Honesty Contract
  - `ADR-0005`: Local-First SQLite Persistence & Optional Sync
- Created [ROADMAP.md](./ROADMAP.md) detailing Stages 0–12 with dependency-aware subphases, acceptance criteria, and complexity-based timeboxes.
- Initialized append-only [TODO.md](./TODO.md), [CHANGELOG.md](./CHANGELOG.md), and [README.md](./README.md).

---

## [0.0.1-subphase-0.2] — 2026-12-02

### Added
- Created [CHESS_RULES.md](./CHESS_RULES.md) specifying FIDE laws, transaction DTOs, dedicated pawn/EP edge cases, FEN/SAN/PGN DoS limits, and Perft reference benchmarks.
- Created [ENGINE_INTEGRATION.md](./ENGINE_INTEGRATION.md) specifying Stockfish UCI state machine, platform execution & iOS constraints, epoch cancellation, White-relative score normalization, threat detection, and post-game move classification thresholds.
- Created [CURRICULUM.md](./CURRICULUM.md) specifying the 10-tier beginner-to-GM mastery progression, versioned JSON schema, interactive drill types, and Mistake DNA / SRS taxonomy.
- Created [UI_UX_GUIDELINES.md](./UI_UX_GUIDELINES.md) specifying the three integrated board experiences, responsive layouts, Visual Clarity Mode, custom vector board animations, themes, overlay semantics, and WCAG AA+ accessibility.

### Updated
- Updated [ROADMAP.md](./ROADMAP.md) status for Subphase 0.1 (`Completed`) and Subphase 0.2 (`Completed - Pending Approval`), and updated [README.md](./README.md) documentation index.
- Appended Subphase 0.2 execution record to [TODO.md](./TODO.md).

---

## [0.0.1-subphase-0.3] — 2026-12-02

### Added
- Created [ENGINEERING_CONTRACT.md](./ENGINEERING_CONTRACT.md), [AGENT_GUIDELINES.md](./AGENT_GUIDELINES.md), [SECURITY.md](./SECURITY.md), [TESTING.md](./TESTING.md), and [LICENSES.md](./LICENSES.md).
- Created repository-wide Antigravity rules in [AGENTS.md](./AGENTS.md).
- Created 14 specialist agent role definitions under `.agents/agents/` and 4 Antigravity workspace skills under `.agents/skills/` (`chess-core-verification`, `subphase-gate-protocol`, `license-and-gpl-audit`, `board-visual-verification`).

### Updated
- Updated [ROADMAP.md](./ROADMAP.md) status for Subphase 0.2 (`Completed`) and Subphase 0.3 (`Completed — Pending Approval`), and updated [README.md](./README.md) status and documentation index.
- Appended Subphase 0.3 execution record to [TODO.md](./TODO.md).

---

## [0.0.1-subphase-0.4] — 2026-12-02

### Added
- Created Rust Cargo workspace ([Cargo.toml](./Cargo.toml)) with 5 crates (`chess_core`, `analysis_core`, `study_core`, `engine_uci`, `studio_ffi`), strict lints, and initial smoke unit tests.
- Scaffolded cross-platform Flutter application under `app/` (`android`, `ios`, `windows`, `linux`, `macos`, `web`) with Stage 0 readiness shell ([main.dart](./app/lib/main.dart)) and widget test ([widget_test.dart](./app/test/widget_test.dart)).
- Created [BUILD_AND_RELEASE.md](./BUILD_AND_RELEASE.md), [CONTRIBUTING.md](./CONTRIBUTING.md), [CODEBASE_MAP.md](./CODEBASE_MAP.md), [ONBOARDING.md](./ONBOARDING.md), and [USER_GUIDE.md](./USER_GUIDE.md).
- Created GitHub Actions CI/CD workflows ([ci.yml](./.github/workflows/ci.yml) and [release.yml](./.github/workflows/release.yml)) supporting test-before-build gates, manual single-platform/mode selection, standalone artifacts, SHA-256 checksums, and release provenance.

### Updated
- Updated [LICENSES.md](./LICENSES.md) with `cupertino_icons` (`MIT`) and `flutter_lints` (`BSD-3-Clause`).
- Updated [ROADMAP.md](./ROADMAP.md) (`Subphase 0.3` Completed, `Subphase 0.4` Completed — Pending Approval), [README.md](./README.md), and [TODO.md](./TODO.md) (append-only).

---

## [0.1.0-subphase-1.1] — 2026-12-02

### Added
- Implemented `crates/chess_core` Subphase 1.1 foundation:
  - [`types.rs`](./crates/chess_core/src/types.rs): `PieceId`, `Color`, `PieceKind`, `Square`, `CastlingRights`, `PlacedPiece`, `DrawReason`, `GameStatus`, `PieceDelta`, and `StudioError`.
  - [`bitboard.rs`](./crates/chess_core/src/bitboard.rs): 64-bit `Bitboard`, non-wrapping shifts, light/dark/file/rank masks, iterators, and const `knight_attacks`, `king_attacks`, `between_squares` tables.
  - [`zobrist.rs`](./crates/chess_core/src/zobrist.rs): Compile-time deterministic `SplitMix64` Zobrist keys (793 distinct non-zero keys).
  - [`board.rs`](./crates/chess_core/src/board.rs): Synchronized bitboard + mailbox `BoardState`, `BoardSnapshot`, atomic `apply_primitive_transition` / `revert_primitive_transition` with persistent `PieceId` tracking, and `verify_invariants()`.
- Added 11 unit tests in [`crates/chess_core/src/lib.rs`](./crates/chess_core/src/lib.rs) covering coordinates, bitboards, Zobrist keys, transpositions, castling/promotion/en-passant undo, atomic error rollback, `PieceIdExhausted`, and invariant checks.
- Completed independent QA audit and re-audit via `qa-reviewer` (`PASS`).

### Updated
- Updated [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), [`TODO.md`](./TODO.md) (append-only), and cross-crate smoke tests (`analysis_core`, `study_core`, `studio_ffi`).

---

## [0.1.0-subphase-1.2] — 2026-12-02

### Added
- Implemented [`crates/chess_core/src/attacks.rs`](./crates/chess_core/src/attacks.rs): pawn, knight, king, rook, bishop, and queen attack queries plus occupancy-aware `is_square_attacked_after` and `is_king_in_check`.
- Implemented [`crates/chess_core/src/pawn.rs`](./crates/chess_core/src/pawn.rs): dedicated FIDE pawn mechanics (`generate_legal_pawn_moves`, `validate_pawn_move`, `has_legal_en_passant`) covering single/double pushes, blocked paths, diagonal captures, 4-way promotions, pins, check evasions, and en passant horizontal-pin / discovered-check verification.
- Added exhaustive pawn & attack test suite in [`crates/chess_core/tests/pawn_tests.rs`](./crates/chess_core/tests/pawn_tests.rs) (8 multi-scenario tests covering both colors and forged EP edge cases).
- Completed independent verification audit and re-audit via `pawn-movement-verifier` (`PASS`), fixing an edge-case bug where a forged friendly-occupied `en_passant_target` could be treated as an EP square.

### Updated
- Updated [`crates/chess_core/src/types.rs`](./crates/chess_core/src/types.rs) (`IllegalPawnMove`), [`crates/chess_core/src/lib.rs`](./crates/chess_core/src/lib.rs), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).

---

## [0.1.0-subphase-1.3] — 2026-12-02

### Added
- Implemented [`crates/chess_core/src/movegen.rs`](./crates/chess_core/src/movegen.rs): complete FIDE legal move generation for all pieces, castling, king slider-shadow safety, castling revocation mask, validated `apply_legal_move`, `LegalMove::to_uci`, and `perft` / `perft_no_bulk`.
- Implemented [`crates/chess_core/src/fen.rs`](./crates/chess_core/src/fen.rs): strict 6-field `parse_fen` and canonical `to_fen` serialization (with castling geometry, EP side/pawn geometry, and non-moving-king-not-in-check validation).
- Added [`crates/chess_core/tests/perft_tests.rs`](./crates/chess_core/tests/perft_tests.rs) covering fast + deep Perft benchmarks (593M+ nodes across Initial depth 1–6, KiwiPete depth 1–5, Positions 3–6), castling edge cases, king-shadow checks, 19 invalid FEN cases, and `to_uci()` / forged move rejection.
- Completed independent QA audit and re-audit via `qa-reviewer` (`PASS / APPROVED`).

### Updated
- Updated [`crates/chess_core/src/board.rs`](./crates/chess_core/src/board.rs), [`crates/chess_core/src/types.rs`](./crates/chess_core/src/types.rs), [`crates/chess_core/src/lib.rs`](./crates/chess_core/src/lib.rs), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).

---

## [0.1.0-subphase-1.4] — 2026-12-02

### Added
- Implemented [`crates/chess_core/src/san.rs`](./crates/chess_core/src/san.rs): canonical FIDE SAN formatting (`format_san`) with minimal disambiguation and `+` / `#` suffixes.
- Implemented [`crates/chess_core/src/session.rs`](./crates/chess_core/src/session.rs): epoch-guarded `GameSession`, `MoveIntent` -> `CommittedTransition` delta pipeline, `undo` / `redo` / `jump_to_node` / `promote_variation` / `delete_variation` variation tree, Polyglot / FIDE `fide_repetition_hash`, stalemate/repetition/50-75-move status checks, and isolated `preview_moves_from_session` / `preview_moves_from_fen`.
- Added [`crates/chess_core/tests/transaction_fuzz_tests.rs`](./crates/chess_core/tests/transaction_fuzz_tests.rs) (9 tests including property-based random game + undo/redo + preview fuzzing).
- Completed independent QA audit and re-audit via `qa-reviewer` (`PASS / APPROVED`).

### Updated
- Updated [`crates/chess_core/src/attacks.rs`](./crates/chess_core/src/attacks.rs) (`checking_squares`), [`crates/chess_core/src/board.rs`](./crates/chess_core/src/board.rs) (`BoardSnapshot`), [`crates/chess_core/src/types.rs`](./crates/chess_core/src/types.rs), [`crates/chess_core/src/lib.rs`](./crates/chess_core/src/lib.rs), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).

---

## [0.1.0-subphase-1.5] — 2026-12-02 (Stage 1 Complete)

### Added
- Implemented `has_insufficient_material` in [`crates/chess_core/src/session.rs`](./crates/chess_core/src/session.rs) covering FIDE dead positions (`K vs K`, `K+N vs K`, `K+B vs K`, same-color bishops) plus `set_comment`, `append_comment`, and `add_nag`.
- Implemented strict `parse_san` in [`crates/chess_core/src/san.rs`](./crates/chess_core/src/san.rs) with castling, promotion, capture-marker strictness, and `AmbiguousSan`/`InvalidSan` diagnostics.
- Implemented [`crates/chess_core/src/pgn.rs`](./crates/chess_core/src/pgn.rs): bounded `parse_pgn` & `serialize_pgn` (`2 MB` byte cap, `32`-level iterative RAV cap, `2,000`-ply branch cap), comments, NAGs, sibling/nested variations, and `SetUp`/`FEN` support.
- Added [`crates/chess_core/tests/pgn_draw_tests.rs`](./crates/chess_core/tests/pgn_draw_tests.rs) covering FIDE insufficient material, SAN parsing, PGN roundtrips, DoS limits, 50,000-comment linear-time merge, oversized FEN rejection, and malformed PGN fuzzing.
- Completed Stage 1 independent sign-off via `qa-reviewer` (`PASS / APPROVED`) and `security-licensing-auditor` (`PASS`, `cargo audit` 0 CVEs, 0 GPL dependencies).

### Updated
- Added `MAX_FEN_BYTES` (`1,024` bytes) guard in [`crates/chess_core/src/fen.rs`](./crates/chess_core/src/fen.rs).
- Updated [`crates/chess_core/src/types.rs`](./crates/chess_core/src/types.rs), [`crates/chess_core/src/lib.rs`](./crates/chess_core/src/lib.rs), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).

---

## [0.2.0-subphase-2.1] — 2026-12-02

### Added
- Recorded [`docs/adr/ADR-0006-lean-c-abi-and-wasm-bridge.md`](./docs/adr/ADR-0006-lean-c-abi-and-wasm-bridge.md) (user-approved amendment to `ADR-0001`).
- Implemented [`crates/studio_ffi`](./crates/studio_ffi/src/lib.rs) typed DTOs ([`dto.rs`](./crates/studio_ffi/src/dto.rs)), safe session registry ([`service.rs`](./crates/studio_ffi/src/service.rs)), and C-ABI + WASM linear-memory entrypoints ([`ffi_exports.rs`](./crates/studio_ffi/src/ffi_exports.rs)).
- Implemented Flutter/Dart bridge ([`bridge_models.dart`](./app/lib/src/bridge/bridge_models.dart), [`studio_bridge.dart`](./app/lib/src/bridge/studio_bridge.dart), [`studio_bridge_native.dart`](./app/lib/src/bridge/studio_bridge_native.dart), [`studio_bridge_web.dart`](./app/lib/src/bridge/studio_bridge_web.dart)) and WebAssembly JS loader ([`wasm_bridge.js`](./app/web/wasm_bridge.js)).
- Implemented [`GameSessionController`](./app/lib/src/state/game_session_controller.dart) with strict epoch guards and isolated `PreviewLayerState`.
- Added live Rust FFI integration tests in [`app/test/bridge_coordinator_test.dart`](./app/test/bridge_coordinator_test.dart) (`4` end-to-end tests passing against `studio_ffi.dll`).
- Completed independent QA (`qa-reviewer`: `PASS / APPROVED`) and Security/Licensing (`security-licensing-auditor`: `PASS`) audits.

### Updated
- Updated [`LICENSES.md`](./LICENSES.md) (`serde`/`serde_json` approved, `flutter_rust_bridge` superseded per `ADR-0006`), [`.github/workflows/ci.yml`](./.github/workflows/ci.yml) (build `studio_ffi` before `flutter test` & `flutter build web`), [`app/pubspec.yaml`](./app/pubspec.yaml), [`app/web/index.html`](./app/web/index.html), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).


---

## [0.2.0-subphase-2.2] — 2026-12-02

### Added
- Implemented pure-Flutter vector chess piece renderer in [`vector_piece_painter.dart`](./app/lib/src/board/vector_piece_painter.dart) (`VectorPieceWidget`, `VectorPiecePainter`) for all 6 piece kinds × 2 colors across `classicStaunton` and `minimalGeometric` styles.
- Implemented pure visual coordinate projection in [`board_coordinates.dart`](./app/lib/src/board/board_coordinates.dart) with zero chess logic in Dart.
- Implemented [`board_theme.dart`](./app/lib/src/board/board_theme.dart) (`StudioBoardTheme`, `BoardThemeRegistry`) with 8 curated themes (`classic`, `wooden`, `marble`, `minimal`, `dark`, `light`, `highContrast`, `colorblindSafe`), procedural wood-grain/marble textures, WCAG `contrastRatio`, and dynamic `previewBadgeText`.
- Implemented [`chess_board_widget.dart`](./app/lib/src/board/chess_board_widget.dart) (`ChessBoardView`) driven strictly by `BoardSnapshotDto`, keyed by `pieceId`, with inside/outside/hidden coordinates, flip, highlights, `Semantics`, and bounded top-frame `Preview Mode` badge.
- Implemented responsive [`studio_shell.dart`](./app/lib/src/ui/studio_shell.dart) (`StudioShell`) across mobile (`< 600dp`), tablet (`600–899dp`), and desktop (`>= 900dp`) viewports, wired into [`main.dart`](./app/lib/main.dart).
- Added comprehensive canvas, contrast, flip, responsive, bridge-error, and golden tests in [`board_canvas_test.dart`](./app/test/board_canvas_test.dart) (with golden baseline [`board_classic_and_high_contrast.png`](./app/test/goldens/board_classic_and_high_contrast.png)) and updated [`widget_test.dart`](./app/test/widget_test.dart).
- Completed independent QA review and re-review via `qa-reviewer` (`PASS / APPROVED`).

### Updated
- Updated [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).


---

## [0.2.0-subphase-2.3] — 2026-12-02 (Stage 2 Complete)

### Added
- Implemented [`board_animation_state.dart`](./app/lib/src/board/board_animation_state.dart) (`AnimationSpeedPreset`, `BoardAnimationPlan`) and transaction-synced delta animation playback in [`chess_board_widget.dart`](./app/lib/src/board/chess_board_widget.dart) supporting `Moved`, `CastlingRookMoved`, `Captured`, `EnPassantCaptured`, `Promoted`, `Restored`, mid-animation interruption snapping, and reduced-motion (`disableAnimations`) bypass.
- Added click/tap, drag-and-drop, keyboard cursor navigation (`Arrows`/`Enter`/`Space`/`Escape`), quick UCI entry, and inline file-anchored [`promotion_picker.dart`](./app/lib/src/board/promotion_picker.dart) (`PromotionPickerOverlay`).
- Implemented screen-reader transition descriptions in [`move_announcement.dart`](./app/lib/src/board/move_announcement.dart) dispatched via `SemanticsService.sendAnnouncement`.
- Implemented audio themes (`woodThud`, `softFelt`, `crispDigital`, `muted`) and all 6 semantic cues (`move`, `capture`, `check`, `castle`, `promotion`, `illegal`) in [`board_sound_service.dart`](./app/lib/src/audio/board_sound_service.dart), [`board_sound_sink_web.dart`](./app/lib/src/audio/board_sound_sink_web.dart), and [`board_sound_sink_stub.dart`](./app/lib/src/audio/board_sound_sink_stub.dart).
- Wired Visual Clarity Mode (`V` shortcut & toggle buttons), Undo/Redo/Reset, speed selector, and sound selector in [`studio_shell.dart`](./app/lib/src/ui/studio_shell.dart) and [`main.dart`](./app/lib/main.dart).
- Added comprehensive Subphase 2.3 test suite in [`board_interaction_test.dart`](./app/test/board_interaction_test.dart) (`8` tests including promotion golden [`board_promotion_picker.png`](./app/test/goldens/board_promotion_picker.png)).
- Completed independent QA audit via `qa-reviewer` (`PASS / APPROVED`).

### Updated
- Updated [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).


---

## [0.3.0-subphase-3.1] — 2026-12-02

### Added
- Implemented [`crates/engine_uci`](./crates/engine_uci/src/lib.rs) (`#![forbid(unsafe_code)]`, zero `.unwrap()`/`.expect()`) with domain normalization ([`types.rs`](./crates/engine_uci/src/types.rs)), bounded UCI parser + FEN sanitizer + `chess_core` PV-to-SAN converter ([`parser.rs`](./crates/engine_uci/src/parser.rs)), deterministic epoch-guarded UCI state machine ([`machine.rs`](./crates/engine_uci/src/machine.rs)), and native OS subprocess transport ([`process.rs`](./crates/engine_uci/src/process.rs)).
- Extended [`crates/studio_ffi`](./crates/studio_ffi/src/lib.rs) ([`engine_service.rs`](./crates/studio_ffi/src/engine_service.rs), [`ffi_exports.rs`](./crates/studio_ffi/src/ffi_exports.rs)) with native C-ABI engine endpoints (`studio_ffi_engine_*`), WASM `UciStateMachine` endpoints (`studio_wasm_uci_*`), and `isize::MAX` slice boundary hardening.
- Added dedicated WebWorker isolation ([`stockfish_worker.js`](./app/web/stockfish_worker.js)) and JS loader hooks ([`wasm_bridge.js`](./app/web/wasm_bridge.js)).
- Implemented Flutter engine bridge & coordinator in [`app/lib/src/engine/`](./app/lib/src/engine/engine_controller.dart) (`engine_models.dart`, `engine_service.dart`, `engine_service_native.dart`, `engine_service_web.dart`, `engine_controller.dart`) with 80ms rapid-scrub debounce, `(sessionId, stateEpoch)` filtering, and honest `Engine Unavailable` reporting.
- Added Rust & Flutter test suites in [`uci_protocol_tests.rs`](./crates/engine_uci/tests/uci_protocol_tests.rs) (`5` tests) and [`engine_bridge_test.dart`](./app/test/engine_bridge_test.dart) (`2` tests).
- Completed independent QA (`qa-reviewer`: `PASS / APPROVED`) and Security/Licensing (`security-licensing-auditor`: `PASS / APPROVED`) audits.

### Updated
- Updated [`crates/engine_uci/Cargo.toml`](./crates/engine_uci/Cargo.toml), [`LICENSES.md`](./LICENSES.md), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).


---

## [0.3.0-subphase-3.2] — 2026-12-02

### Added
- Added `null_move_fen` to [`crates/engine_uci/src/parser.rs`](./crates/engine_uci/src/parser.rs) and `handle_null_move_fen` / `handle_validate_position_fen` across [`crates/studio_ffi`](./crates/studio_ffi/src/engine_service.rs), [`wasm_bridge.js`](./app/web/wasm_bridge.js), and [`studio_bridge.dart`](./app/lib/src/bridge/studio_bridge.dart).
- Implemented configurable board arrow overlays in [`board_arrows.dart`](./app/lib/src/board/board_arrows.dart) (`best`, `candidate`, `alternative`, `threat` dashed, `defense` cobalt + destination ring) rendered cleanly by [`ChessBoardView`](./app/lib/src/board/chess_board_widget.dart).
- Implemented [`EvalBarWidget`](./app/lib/src/analysis/eval_bar_widget.dart), [`AnalysisPanelWidget`](./app/lib/src/analysis/analysis_panel_widget.dart), and [`PositionEditorDialog`](./app/lib/src/analysis/position_editor_sheet.dart) enforcing FIDE legality exclusively through Rust `chess_core`.
- Extended [`EngineController`](./app/lib/src/engine/engine_controller.dart) and [`StudioShell`](./app/lib/src/ui/studio_shell.dart) with Multi-PV `1/3/5` selection, arrow layer toggles, dual-purpose null-move threat search, and Visual Clarity separation.
- Added [`analysis_mode_test.dart`](./app/test/analysis_mode_test.dart) (`4` tests including golden baseline [`analysis_arrows_and_eval.png`](./app/test/goldens/analysis_arrows_and_eval.png)) and completed independent QA sign-off (`qa-reviewer`: `PASS / APPROVED`).

### Updated
- Updated [`game_session_controller.dart`](./app/lib/src/state/game_session_controller.dart), [`main.dart`](./app/lib/main.dart), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).



---

## [0.3.0-subphase-3.3] — 2026-12-02

### Added
- Implemented deterministic positional/tactical detectors & board heatmaps in [`crates/analysis_core`](./crates/analysis_core/src/lib.rs) (`#![forbid(unsafe_code)]`):
  - [`types.rs`](./crates/analysis_core/src/types.rs), [`heatmaps.rs`](./crates/analysis_core/src/heatmaps.rs) (`attackers_to_square`, exact SEE `evaluate_square_exchange` with X-ray ray-revelation, `compute_heatmaps_and_exchanges`), [`motifs.rs`](./crates/analysis_core/src/motifs.rs) (`detect_hanging_pieces`, `detect_ray_motifs`, `detect_forks`), and [`structure.rs`](./crates/analysis_core/src/structure.rs) (`analyze_board`, `analyze_fen`, `compute_pawn_structure`, `compute_king_safety`).
- Exposed `handle_analyze_position` across [`crates/studio_ffi`](./crates/studio_ffi/src/engine_service.rs), [`wasm_bridge.js`](./app/web/wasm_bridge.js), [`xray_models.dart`](./app/lib/src/analysis/xray_models.dart), and [`studio_bridge.dart`](./app/lib/src/bridge/studio_bridge.dart).
- Implemented [`board_heatmap.dart`](./app/lib/src/board/board_heatmap.dart) (`HeatmapMode`, `BoardHeatmapOverlayPainter`), [`xray_panel_widget.dart`](./app/lib/src/analysis/xray_panel_widget.dart) (`XRayPanelWidget`), and `X-Ray` inspector tab integration in [`chess_board_widget.dart`](./app/lib/src/board/chess_board_widget.dart) and [`studio_shell.dart`](./app/lib/src/ui/studio_shell.dart).
- Added Rust integration tests ([`structural_tests.rs`](./crates/analysis_core/tests/structural_tests.rs)) and Flutter FFI/UI/golden tests ([`xray_heatmap_test.dart`](./app/test/xray_heatmap_test.dart), [`board_heatmap_xray.png`](./app/test/goldens/board_heatmap_xray.png)), verified with independent QA sign-off (`qa-reviewer`: `PASS / APPROVED`).

### Updated
- Updated [`crates/analysis_core/Cargo.toml`](./crates/analysis_core/Cargo.toml), [`crates/studio_ffi/src/lib.rs`](./crates/studio_ffi/src/lib.rs), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).



---

## [0.3.0-subphase-3.4] — 2026-12-02 (Stage 3 Complete)

### Added
- Extended [`crates/chess_core/src/session.rs`](./crates/chess_core/src/session.rs) with `GameSession::nodes` accessor and epoch-guarded `GameSession::set_nags`.
- Added serialized variation tree & mutation endpoints (`get_variation_tree`, `promote_variation`, `delete_variation`, `set_node_comment`, `set_node_nags`) across [`dto.rs`](./crates/studio_ffi/src/dto.rs), [`service.rs`](./crates/studio_ffi/src/service.rs), [`ffi_exports.rs`](./crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](./app/web/wasm_bridge.js), [`bridge_models.dart`](./app/lib/src/bridge/bridge_models.dart), and [`studio_bridge.dart`](./app/lib/src/bridge/studio_bridge.dart).
- Extended [`GameSessionController`](./app/lib/src/state/game_session_controller.dart) (`variationTree`, tree mutations, interactive `stepPreviewMove` / `undoPreviewStep` in `PreviewLayerState`).
- Implemented [`variation_tree_panel.dart`](./app/lib/src/analysis/variation_tree_panel.dart) (`VariationTreePanelWidget`) and wired the `Tree` tab, slow-motion Position Time Machine replay, Before/After comparison + Peek Before board view, and interactive What-If board routing into [`studio_shell.dart`](./app/lib/src/ui/studio_shell.dart).
- Added end-to-end variation/What-If/Time-Machine widget & golden tests in [`variation_time_machine_test.dart`](./app/test/variation_time_machine_test.dart) ([`variation_tree_time_machine.png`](./app/test/goldens/variation_tree_time_machine.png)) and completed independent QA sign-off (`qa-reviewer`: `PASS / APPROVED`).

### Updated
- Updated [`crates/studio_ffi/src/lib.rs`](./crates/studio_ffi/src/lib.rs), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).



---

## [0.4.0-subphase-4.1] — 2026-12-02

### Added
- Created versioned starter curriculum JSON bundle in [`assets/curriculum/`](./assets/curriculum/manifest.json) ([`t1_movement_01.json`](./assets/curriculum/t1_movement_01.json), [`t4_pins_01.json`](./assets/curriculum/t4_pins_01.json), [`t6_endgames_01.json`](./assets/curriculum/t6_endgames_01.json)).
- Implemented versioned schema validation (`1.0.0`), strict `"instructional_illustration"` provenance enforcement, and `chess_core` FEN/move compiler in [`crates/study_core/src/curriculum.rs`](./crates/study_core/src/curriculum.rs) + [`curriculum_tests.rs`](./crates/study_core/tests/curriculum_tests.rs).
- Exposed `list_builtin_curriculum` and `compile_curriculum_module` across [`curriculum_service.rs`](./crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](./crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](./app/web/wasm_bridge.js), [`curriculum_models.dart`](./app/lib/src/curriculum/curriculum_models.dart), and [`studio_bridge.dart`](./app/lib/src/bridge/studio_bridge.dart).
- Added distinct `BoardArrowLayer.instructional` in [`board_arrows.dart`](./app/lib/src/board/board_arrows.dart) and implemented interactive [`lesson_player_widget.dart`](./app/lib/src/curriculum/lesson_player_widget.dart) integrated into [`studio_shell.dart`](./app/lib/src/ui/studio_shell.dart) `Learn` tab.
- Added Subphase 4.1 unit/widget/golden verification in [`curriculum_lesson_player_test.dart`](./app/test/curriculum_lesson_player_test.dart) ([`lesson_player_guided_demo.png`](./app/test/goldens/lesson_player_guided_demo.png)) and completed independent QA sign-off (`qa-reviewer`: `PASS / APPROVED`).

### Updated
- Updated [`crates/study_core/Cargo.toml`](./crates/study_core/Cargo.toml), [`crates/studio_ffi/src/lib.rs`](./crates/studio_ffi/src/lib.rs), [`variation_tree_time_machine.png`](./app/test/goldens/variation_tree_time_machine.png), [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).



---

## [0.4.0-subphase-4.2] — 2026-12-02

### Added
- Implemented stateful [`exercise.rs`](./crates/study_core/src/exercise.rs) (`ExerciseSession`, `ExerciseStateReport`, `ExerciseMoveResult`, `evaluate_checkpoint`, `CheckpointEvaluation`, `ItemAttemptSummary`) in [`crates/study_core`](./crates/study_core/src/lib.rs) backed strictly by `chess_core::GameSession`.
- Validated & normalized `mistake_diagnoses` UCI keys inside [`curriculum.rs`](./crates/study_core/src/curriculum.rs) and added interactive exercise + checkpoint specs to [`t4_pins_01.json`](./assets/curriculum/t4_pins_01.json) and [`t6_endgames_01.json`](./assets/curriculum/t6_endgames_01.json).
- Exposed `start_exercise`, `submit_exercise_move`, `request_exercise_hint`, `destroy_exercise`, and `evaluate_checkpoint` across [`curriculum_service.rs`](./crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](./crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](./app/web/wasm_bridge.js), [`curriculum_models.dart`](./app/lib/src/curriculum/curriculum_models.dart), and [`studio_bridge.dart`](./app/lib/src/bridge/studio_bridge.dart).
- Extended [`lesson_player_widget.dart`](./app/lib/src/curriculum/lesson_player_widget.dart) and [`studio_shell.dart`](./app/lib/src/ui/studio_shell.dart) with `Practice & Checkpoint` mode, direct board exercise moves, sequential learner/auto-reply delta animations, progressive hint reveal + square highlights, wrong-move diagnosis feedback, and checkpoint grading banner.
- Expanded [`curriculum_tests.rs`](./crates/study_core/tests/curriculum_tests.rs), [`studio_ffi/src/lib.rs`](./crates/studio_ffi/src/lib.rs), and [`curriculum_lesson_player_test.dart`](./app/test/curriculum_lesson_player_test.dart) (`38/38` Flutter tests passing), verified by independent `qa-reviewer` (`PASS / APPROVED`).

### Updated
- Refreshed [`lesson_player_guided_demo.png`](./app/test/goldens/lesson_player_guided_demo.png) and updated [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).



---

## [0.4.0-subphase-4.3] — 2026-12-02 (Stage 4 Complete)

### Added
- Implemented [`knowledge.rs`](./crates/study_core/src/knowledge.rs) (`build_concept_dag`, `builtin_notation_symbols`, `builtin_encyclopedia_entries`, `build_builtin_study_atlas`) in [`crates/study_core`](./crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`) with Kahn topological DAG validation, 8 `chess_core`-compiled notation transitions, and 5 searchable encyclopedia articles.
- Exposed `get_study_atlas` across [`curriculum_service.rs`](./crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](./crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](./app/web/wasm_bridge.js), [`curriculum_models.dart`](./app/lib/src/curriculum/curriculum_models.dart), and [`studio_bridge.dart`](./app/lib/src/bridge/studio_bridge.dart).
- Implemented [`knowledge_explorer_widget.dart`](./app/lib/src/curriculum/knowledge_explorer_widget.dart) (`NotationExplorerView`, `EncyclopediaExplorerView`, `ConceptDagView`) integrated into [`lesson_player_widget.dart`](./app/lib/src/curriculum/lesson_player_widget.dart) with live checkpoint-driven module unlocking.
- Expanded [`curriculum_tests.rs`](./crates/study_core/tests/curriculum_tests.rs), [`studio_ffi/src/lib.rs`](./crates/studio_ffi/src/lib.rs), and [`curriculum_lesson_player_test.dart`](./app/test/curriculum_lesson_player_test.dart) (`39/39` Flutter tests passing), verified with independent QA sign-off (`qa-reviewer`: `PASS / APPROVED`).

### Updated
- Refreshed [`lesson_player_guided_demo.png`](./app/test/goldens/lesson_player_guided_demo.png) and updated [`ROADMAP.md`](./ROADMAP.md), [`README.md`](./README.md), and [`TODO.md`](./TODO.md) (append-only).

### Stage 5 — Subphase 5.1: Tier 1–2 Curriculum Content (2026-12-02)
- Added five versioned (`schema_version: "1.0.0"`) Tier 1–2 curriculum bundles under `assets/curriculum/`:
  - `t1_board_basics_01.json` (Board coordinates, files/ranks/diagonals, piece values, and rook file capture drill)
  - `t1_pawns_and_captures_01.json` (Pawn single/double advance, forward blockage, and diagonal capture mechanics)
  - `t2_check_and_defense_01.json` (Checking piece detection and the three FIDE check defenses: capture, block, move)
  - `t2_checkmates_01.json` (Back-rank checkmate, two-rook ladder mate, Queen+King mate, and stalemate trap avoidance)
  - `t2_special_moves_01.json` (Kingside castling and immediate en passant capture rules)
- Registered all 8 modules in `assets/curriculum/manifest.json` and `crates/study_core/src/curriculum.rs` (`BUILTIN_CURRICULUM_JSONS`), preserving `t1_movement_01` first for existing Stage 4 UI defaults.
- Updated `crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`, `app/test/curriculum_lesson_player_test.dart`, and refreshed `app/test/goldens/lesson_player_guided_demo.png` for the 8-module list.
- Passed `cargo fmt --check`, strict `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (58 passed, 1 ignored deep Perft), `cargo audit`, native + WASM `studio_ffi` release builds, `flutter analyze`, `flutter test -j 1` (39/39 passed), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`).

### Stage 5 — Subphase 5.2: Tier 3–4 Opening Principles & Tactical Patterns (2026-12-02)
- Added five versioned (`schema_version: "1.0.0"`) Tier 3–4 curriculum bundles under `assets/curriculum/`:
  - `t3_opening_principles_01.json` (Classical `1. e4 e5 2. Nf3` center & development, kingside castling `O-O`, early `2. Qh5` / `g4` mistake diagnosis)
  - `t3_opening_traps_01.json` (Punishing premature queen sorties `2... Nc6 3. Bc4 g6`, `3. Qxe5+` royal fork, and Scholar's Mate defense `3... g6`)
  - `t4_forks_and_skewers_01.json` (Bishop skewer `1. Ba2+`, royal knight fork `1. Nf6+`, and pawn fork `1. d4`)
  - `t4_discovered_and_deflection_01.json` (Discovered check `1. Bc4+`, overloaded-queen deflection `1. Rxb7 Qxb7 2. Qe8#`, and removal of defender `1. Bxf6 gxf6 2. Qxh7#`)
  - `t4_tactical_patterns_01.json` (Decoy rook sacrifice `1. Rf8+ Kxf8 2. Ne6+ Kf7 3. Nxc7`, Queen double attack `1. Qd8+`, and back-rank combination `1. Qxd8 Rxd8 2. Rxd8#`)
- Registered all 13 curriculum bundles in `assets/curriculum/manifest.json` and `BUILTIN_CURRICULUM_JSONS` (`crates/study_core/src/curriculum.rs`), forming an acyclic Concept DAG of 13 nodes and 14 prerequisite edges.
- Updated `crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`, `app/test/curriculum_lesson_player_test.dart`, and refreshed `app/test/goldens/lesson_player_guided_demo.png`.
- Verified `cargo fmt --check`, strict `cargo clippy --workspace --all-targets -- -D warnings`, WASM clippy, `cargo test --workspace` (58 passed, 1 ignored deep Perft), `cargo audit`, native + WASM `studio_ffi` release builds, `flutter analyze`, `flutter test -j 1` (39/39 passed), `flutter build web --release`, and independent `qa-reviewer` (`PASS / APPROVED`).

### Stage 5 — Subphase 5.3: Tier 5–6 Strategy, Calculation & Endgames (2026-12-02)
- Added five versioned (`schema_version: "1.0.0"`) Tier 5–6 curriculum bundles under `assets/curriculum/`:
  - `t5_calculation_scan_01.json` (CCT attacker-counting capture sequence `1. Bxe5`, cheap pawn attacker on pinned knight `1. b4`, and `zwischenzug` `1. Re8+ Rxe8 2. Qxd6`)
  - `t5_calculation_tree_01.json` (5-ply forcing calculation tree `1. Rxe8+ ... 3. Rxd8#`, `1. Qxf8+ Kxf8 2. Re8#` mate in 2, and smothered checkmate `1. Qg8+ Rxg8 2. Nf7#`)
  - `t6_pawn_structures_01.json` (Outpost `1. Nd5 Kf8 2. Rc1`, IQP blockade `1. Nd4`, and central pawn break `8. c4`)
  - `t6_piece_coordination_01.json` (7th-rank rook `1. Re7`, bad-vs-good bishop trade `1. Ba3`, and quiet luft prophylaxis `1. h3`)
  - `t6_opposition_endgames_01.json` (Direct king opposition `1. Ke6`, 6th-rank king lead `1. Kd6`/`1. Kf6`, and key-square outflank `1. Kd6 Ke8 2. Ke6`)
- Registered all 18 curriculum modules in `assets/curriculum/manifest.json` and `BUILTIN_CURRICULUM_JSONS` (`crates/study_core/src/curriculum.rs`), validated an acyclic 18-node / 20-edge Concept DAG, and updated `crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`, and `app/test/curriculum_lesson_player_test.dart`.
- Fixed two `qa-reviewer` tactical findings (`Ra8`/`Ra1` in `t5_calculation_scan_01_ex_2` and `Ra7`/`Nb4` in `t5_calculation_tree_01_ex_1`) and verified `cargo fmt --check`, strict native + WASM `cargo clippy`, `cargo test --workspace` (58 passed, 1 ignored deep Perft), `cargo audit`, native + WASM `studio_ffi` release builds, `flutter analyze`, `flutter test -j 1` (39/39 passed), `flutter build web --release`, and `qa-reviewer` (`PASS / APPROVED`).

### Stage 6 — Subphase 6.1: Advanced Combinations & Specialized Drill Trainers (2026-12-02)
- Enhanced `crates/study_core/src/exercise.rs` with domain-tailored trainer prompts and fallback diagnostics (`trainer_initial_prompt`, `trainer_mistake_fallback`) for `PawnBreakTrainer`, `QuietMoveDrill`, `ForcedMoveDrill`, `CandidateMoveDrill`, and `DefensiveResourceTrainer`.
- Upgraded `app/lib/src/curriculum/lesson_player_widget.dart` with cross-module Trainer Mode Filter chips (`trainer_filter_all`, `trainer_filter_pawn_break`, `trainer_filter_quiet_move`, `trainer_filter_forced_move`, `trainer_filter_combinations`), direct drill-jump chips (`trainer_jump_<id>`), and active trainer badges (`learn_trainer_kind_chip`).
- Added three Tier 7 curriculum bundles (`assets/curriculum/t7_advanced_combinations_01.json`, `t7_pawn_break_trainer_01.json`, `t7_quiet_forced_drills_01.json`), bringing the verified catalog to 21 modules and 25 acyclic Concept DAG edges.
- Updated `crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`, and `app/test/curriculum_lesson_player_test.dart` (new Subphase 6.1 E2E trainer filter + `c8=Q` stalemate vs `c8=R!` underpromotion test), rebuilt native + WASM `studio_ffi`, verified `flutter analyze`, 40/40 Flutter tests, `flutter build web --release`, `cargo audit`, and independent `qa-reviewer` (`PASS / APPROVED`).

### Stage 6 — Subphase 6.2: Positional Mastery (2026-12-02)
- Added three Tier 8 positional curriculum bundles under `assets/curriculum/`:
  - `t8_weak_squares_outposts_01.json` (Outpost conversion `1. Nd5 Nxd5 2. exd5`, permanent `d5` hole occupation `1. Nd5`, and `1. a5!` color-complex fixation)
  - `t8_imbalances_01.json` (Bishop Pair open-board domination `1. cxd5 Nxd5 2. Be4`, two-wing `1. Bf3 Nf6 2. Bxb7`, and opposite-colored bishop initiative `1. Qg3`)
  - `t8_prophylaxis_01.json` (Prophylactic restriction `1. a4 Rfd8 2. g4`, clamping `...b5` with `1. a4`, and controlling `g4` with `1. h3`)
- Enriched `crates/study_core/src/knowledge.rs` (`builtin_encyclopedia_entries`, 7 verified entries): linked `isolated_pawn` -> `t6_pawn_structures_01` and added `bishop_pair` -> `t8_imbalances_01` and `prophylaxis_rule` -> `t8_prophylaxis_01`.
- Registered all 24 modules symmetrically in `assets/curriculum/manifest.json` and `BUILTIN_CURRICULUM_JSONS` (`crates/study_core/src/curriculum.rs`), forming an acyclic 24-node / 29-edge Concept DAG.
- Updated `crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`, and `app/test/curriculum_lesson_player_test.dart`; verified `cargo fmt --check`, strict native + WASM `cargo clippy`, `cargo test --workspace` (58 passed, 1 ignored deep Perft), `cargo audit`, native + WASM `studio_ffi` release builds, `flutter analyze`, `flutter test -j 1` (40/40 passed), `flutter build web --release`, and independent `qa-reviewer` (`PASS / APPROVED`).

### Stage 6 — Subphase 6.3: Defensive-Resource Trainer & Complex Endgames (2026-12-02)
- Added dedicated `Defense` trainer filter (`trainer_filter_defense`) in `app/lib/src/curriculum/lesson_player_widget.dart` and bounded Concept DAG card left-indentation (`node.depth.clamp(0, 4) * 12.0`) in `app/lib/src/curriculum/knowledge_explorer_widget.dart` to keep deep skill graphs overflow-free.
- Added three Tier 9 curriculum bundles (`assets/curriculum/t9_defensive_resources_01.json`, `t9_rook_endgames_01.json`, `t9_minor_queen_endgames_01.json`), covering desperado stalemate (`1. Re3+ Qxe3`), perpetual check (`1. Qh3+ Kg8 2. Qe6+`), opposite-colored bishop fortress (`1. Bc5+`), Lucena 4th-rank Bridge (`2. Rd4!`), Philidor defense (`1... Rc6`), 6th-rank cut-off (`1. Rb6!`), Queen cross-check trade (`1. Qc4+`), wrong-color bishop corner draw (`1... Kh8`), and minor-piece zugzwang (`1. Bf5 Kd5 2. Bc8`).
- Enriched `crates/study_core/src/knowledge.rs` (`builtin_encyclopedia_entries`, 9 entries) with `lucena_bridge` and `fortress_defense`, and registered all 27 modules symmetrically in `assets/curriculum/manifest.json` and `BUILTIN_CURRICULUM_JSONS` (27 DAG nodes, 34 acyclic edges).
- Updated `crates/study_core/tests/curriculum_tests.rs`, `crates/studio_ffi/src/lib.rs`, and `app/test/curriculum_lesson_player_test.dart`; resolved `qa-reviewer` `d3c3` diagnosis note; verified `cargo fmt --check`, strict native + WASM `cargo clippy`, `cargo test --workspace` (58 passed, 1 ignored deep Perft), `cargo audit`, native + WASM `studio_ffi` release builds, `flutter analyze`, `flutter test -j 1` (40/40 passed), `flutter build web --release`, and independent `qa-reviewer` (`PASS / APPROVED`).


### Stage 7 — Subphase 7.1: Pluggable Coach Adapter & Offline Engine-Grounded Explainer (2026-12-02)
- Implemented `CoachAdapter` trait, deterministic `OfflineGroundedCoach`, `GroundedPvSummary`, `GroundedCoachFactSheet`, `CoachExplanationResponse`, `build_grounded_fact_sheet`, and `explain_position_with_adapter` in `crates/analysis_core/src/coach.rs` (`#![forbid(unsafe_code)]`), deriving observations strictly from `chess_core` + `PositionXRayReport` and tagging explanations `"structural_facts_only"` offline or `"engine_grounded"` only when genuine UCI PVs are supplied.
- Exposed `ExplainPositionRequestDto` / `handle_explain_position` (`studio_ffi_explain_position` + `studio_wasm_explain_position`) across `crates/studio_ffi`, `app/web/wasm_bridge.js`, `app/lib/src/bridge/studio_bridge*.dart`, and `app/lib/src/coach/coach_models.dart`.
- Implemented Dart `CoachAdapter`, `OfflineEngineGroundedCoach`, epoch-guarded `extractGenuinePvLines`, `CoachAdapterRegistry`, and `CoachPanelWidget` integrated into `StudioShell` (`inspector_tab_coach`, focus selectors `Overview`/`Threats`/`Plan`/`King Safety`, provenance badge, and clickable board square highlight chips).
- Added Rust unit/FFI tests (`structural_tests.rs`, `studio_ffi/src/lib.rs`) and Flutter FFI/widget tests (`app/test/coach_panel_test.dart`), refreshed & visually verified `lesson_player_guided_demo.png` + `variation_tree_time_machine.png`, rebuilt native + WASM `studio_ffi` & Web release bundle, and passed independent `qa-reviewer` audit (`PASS / APPROVED`).

### Stage 7 — Subphase 7.2: Optional LLM Integration, Mistake Diagnosis & Candidate-Move Reasoning (2026-12-02)
- Implemented `MoveQualityTag`, `CandidateMoveEvalInput`, `CandidateMoveDiagnosis`, `GroundedLlmPromptPayload`, `expected_win_pct_from_score` (`ENGINE_INTEGRATION.md` §6 win% curve), ephemeral `diagnose_candidate_move`, and `build_llm_coach_prompt` in [`coach.rs`](file:///H:/chessmasterystudio/crates/analysis_core/src/coach.rs).
- Exposed `handle_diagnose_candidate_move` and `handle_build_llm_coach_prompt` across [`engine_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/engine_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs) (`studio_ffi_*` + `studio_wasm_*`), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), and [`coach_models.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_models.dart).
- Implemented cross-platform zero-dependency HTTP transports ([`llm_transport_native.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/llm_transport_native.dart), [`llm_transport_web.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/llm_transport_web.dart)), [`llm_coach_adapter.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/llm_coach_adapter.dart) (`LlmEndpointConfig`, `OptionalLlmCoachAdapter`), and Candidate-Move Diagnosis + Optional LLM settings controls in [`coach_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart) & [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- Expanded Rust & Flutter test suites (`structural_tests.rs`, `studio_ffi/src/lib.rs`, [`coach_panel_test.dart`](file:///H:/chessmasterystudio/app/test/coach_panel_test.dart)), verified `61/61` Rust workspace tests, `44/44` Flutter tests, `cargo audit`, `flutter analyze`, Web release build, and independent `qa-reviewer` (`PASS / APPROVED`).

### Stage 7 — Subphase 7.3: Think-Like-a-GM Structured Workflow Mode (2026-12-02 — Stage 7 Complete)
- Implemented 4-step Think-Like-a-GM evaluation (`GmCandidateMoveInput`, `OpponentReplyResource`, `GmCandidateOutcome`, `GmWorkflowInput`, `GmWorkflowReport`, `collect_opponent_resources`, `evaluate_gm_thinking_workflow`) in [`coach.rs`](file:///H:/chessmasterystudio/crates/analysis_core/src/coach.rs), scanning forcing checks, checkmates, captures, and promotions ephemerally through `chess_core::GameSession` + `analysis_core`.
- Exposed `handle_evaluate_gm_workflow` across [`engine_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/engine_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs) (`studio_ffi_evaluate_gm_workflow` + `studio_wasm_evaluate_gm_workflow`), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), and [`coach_models.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_models.dart).
- Implemented interactive [`gm_workflow_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/gm_workflow_panel.dart) inside [`coach_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart) + [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) with candidate toggles (`1–5`), opponent resource breakdown, pre-commit Blunder Check banner, square highlights, and transaction `Commit` routing (`GameSessionController.submitMove`); also resolved Subphase 7.2 polish (`AbortController` `25s` timeout in [`llm_transport_web.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/llm_transport_web.dart) and `unregister` in [`coach_adapter.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_adapter.dart)).
- Expanded Rust & Flutter tests (`structural_tests.rs`, `studio_ffi/src/lib.rs`, [`coach_panel_test.dart`](file:///H:/chessmasterystudio/app/test/coach_panel_test.dart)), verified `62/62` Rust workspace tests, `46/46` Flutter tests, `cargo audit`, `flutter analyze`, Web/WASM release build, and independent `qa-reviewer` (`PASS / APPROVED`).

### Stage 8 — Subphase 8.1: Playing Mode — Engine Opponents, Difficulty/Styles, Clocks & Pre-Move (2026-12-02)
- Implemented `OpponentDifficultyPreset`, `OpponentPlayingStyle`, `StyledEngineMove`, and FIDE-verified Multi-PV line selection (`select_style_move_from_evaluation`) in [`playing.rs`](file:///H:/chessmasterystudio/crates/engine_uci/src/playing.rs) and [`lib.rs`](file:///H:/chessmasterystudio/crates/engine_uci/src/lib.rs) (`#![forbid(unsafe_code)]`), honoring `ENGINE_INTEGRATION.md` §5.2 without fabricated blunders.
- Exposed `handle_select_style_move` (`studio_ffi_select_style_move` + `studio_wasm_select_style_move`) across [`engine_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/engine_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), and [`engine_models.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_models.dart).
- Implemented Playing Mode components under `app/lib/src/play/` ([`play_models.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_models.dart), [`chess_clock.dart`](file:///H:/chessmasterystudio/app/lib/src/play/chess_clock.dart), [`play_mode_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_mode_controller.dart), [`play_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_panel_widget.dart)), pre-move queueing & tint highlights in [`chess_board_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/board/chess_board_widget.dart), `analyseMode` search forwarding in [`engine_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_controller.dart), and `Play` tab + responsive mobile/tablet/desktop `PlayClockBar` integration in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- Added tests in [`uci_protocol_tests.rs`](file:///H:/chessmasterystudio/crates/engine_uci/tests/uci_protocol_tests.rs), `studio_ffi/src/lib.rs`, and [`play_mode_test.dart`](file:///H:/chessmasterystudio/app/test/play_mode_test.dart), refreshed & visually verified `lesson_player_guided_demo.png` + `variation_tree_time_machine.png`, verified `63/63` Rust tests, `50/50` Flutter tests, `flutter analyze`, `flutter build web --release`, and independent `qa-reviewer` (`PASS / APPROVED`).


### Stage 8 — Subphase 8.2: Post-Game Review, Move Classification & Critical Moment Walkthrough (2026-12-02)
- Implemented authoritative Post-Game Review, `ENGINE_INTEGRATION.md` §6 `W(cp)` / `ΔW` move classification (`Best..Blunder` + `Unreviewed`), `MissedWin`/`MissedDefense` tags, per-side `Accuracy%`, Mistake DNA bucketing, Critical Moment sorting, and `chess_core` terminal checkmate/stalemate resolution (`score mate 0` / empty terminal PV) in [`review.rs`](file:///H:/chessmasterystudio/crates/study_core/src/review.rs) and [`lib.rs`](file:///H:/chessmasterystudio/crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`), never fabricating accuracy offline.
- Exposed `handle_evaluate_post_game_review` (`studio_ffi_evaluate_post_game_review` + `studio_wasm_evaluate_post_game_review`) across [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), and [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart).
- Implemented [`review_models.dart`](file:///H:/chessmasterystudio/app/lib/src/review/review_models.dart), [`post_game_review_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/review/post_game_review_controller.dart), [`post_game_review_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/review/post_game_review_panel.dart), isolated `evaluateFenForReview` on [`engine_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_controller.dart), and 1-click transition buttons in [`play_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_panel_widget.dart), [`variation_tree_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/analysis/variation_tree_panel.dart), and [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- Added Rust & Flutter verification in [`curriculum_tests.rs`](file:///H:/chessmasterystudio/crates/study_core/tests/curriculum_tests.rs), `studio_ffi/src/lib.rs`, and [`post_game_review_test.dart`](file:///H:/chessmasterystudio/app/test/post_game_review_test.dart), rebuilt native + WASM `studio_ffi` & Web release bundle, verified `64/64` active Rust tests (`1` deep Perft ignored), `55/55` Flutter tests, `flutter analyze`, `cargo audit`, and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 8 — Subphase 8.3: Visualization, Blindfold Chess & Chess Memory Trainer Labs (2026-12-02 — Stage 8 Complete)
- Implemented authoritative Visualization & Blindfold Labs in [`labs.rs`](file:///H:/chessmasterystudio/crates/study_core/src/labs.rs) and [`lib.rs`](file:///H:/chessmasterystudio/crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`), including `check_square_color` (`chess_core::Square::is_light`), BFS `compute_knight_shortest_hops` + `check_knight_hop` (`chess_core::knight_attacks`), FEN-verified `grade_memory_reconstruction`, and `GameSession`-verified `BlindfoldLineChallenge` drills.
- Exposed `get_visualization_labs`, `check_knight_hop`, and `grade_memory_reconstruction` (`studio_ffi_*` + `studio_wasm_*`) across [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), and [`labs_models.dart`](file:///H:/chessmasterystudio/app/lib/src/labs/labs_models.dart).
- Added `blindfoldHidePieces` to [`chess_board_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/board/chess_board_widget.dart), implemented [`visualization_labs_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/labs/visualization_labs_controller.dart) and [`visualization_labs_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/labs/visualization_labs_panel.dart), and integrated global blindfold toggle + 4-mode Lab panel routing into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- Added Rust & Flutter verification in [`curriculum_tests.rs`](file:///H:/chessmasterystudio/crates/study_core/tests/curriculum_tests.rs), `studio_ffi/src/lib.rs`, and [`visualization_labs_test.dart`](file:///H:/chessmasterystudio/app/test/visualization_labs_test.dart), rebuilt native + WASM `studio_ffi` & Web release bundle, verified `65/65` active Rust tests (`1` deep Perft ignored), `57/57` Flutter tests, `flutter analyze`, `cargo audit`, and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 9 — Subphase 9.1: Opening Repertoire Manager, Opening Tree & Deviation Trainer (2026-12-02)
- Implemented authoritative Opening Repertoire tree management, `chess_core::parse_pgn` multi-branch compilation, 64-bit Zobrist transposition detection (`transposition_node_ids`), legal theory extension (`add_repertoire_move`), and auto-reply + deviation drill grading (`evaluate_repertoire_drill_move`) in [`repertoire.rs`](file:///H:/chessmasterystudio/crates/study_core/src/repertoire.rs) and [`lib.rs`](file:///H:/chessmasterystudio/crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`).
- Exposed `list_builtin_repertoires`, `build_repertoire_from_pgn`, `add_repertoire_move`, and `evaluate_repertoire_drill` (`studio_ffi_*` + `studio_wasm_*`) across [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), and [`repertoire_models.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/repertoire_models.dart).
- Implemented [`opening_repertoire_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/opening_repertoire_controller.dart) and [`opening_repertoire_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/opening_repertoire_panel.dart) with interactive Opening Tree navigation, Zobrist transposition jumps, custom PGN import, legal board move extension, book arrow hints, and Deviation Trainer integrated into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- Added Rust & Flutter verification in [`curriculum_tests.rs`](file:///H:/chessmasterystudio/crates/study_core/tests/curriculum_tests.rs), `studio_ffi/src/lib.rs`, and [`opening_repertoire_test.dart`](file:///H:/chessmasterystudio/app/test/opening_repertoire_test.dart), rebuilt native + WASM `studio_ffi` & Web release bundle, verified `66/66` active Rust tests (`1` deep Perft ignored), `59/59` Flutter tests, `flutter analyze`, `cargo audit`, and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 9 — Subphase 9.2: Master Game Explorer, Annotated Classics & Endgame Tablebase Lookup (2026-12-02)
- Implemented authoritative Annotated Classics archive, theme/text search, FIDE-proven endgame termination inspection, and FIDE-legal move-validated Syzygy Tablebase response parsing in [`master_games.rs`](file:///H:/chessmasterystudio/crates/study_core/src/master_games.rs) and [`lib.rs`](file:///H:/chessmasterystudio/crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`), honoring `ENGINE_INTEGRATION.md` §1 by never fabricating tablebase verdicts offline.
- Exposed `list_master_games`, `inspect_tablebase_position`, and `parse_tablebase_response` (`studio_ffi_*` + `studio_wasm_*`) across [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), and [`master_games_models.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_models.dart).
- Implemented cross-platform HTTPS-only bounded `fetchTablebaseJsonGet` ([`tablebase_http_native.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/tablebase_http_native.dart), [`tablebase_http_web.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/tablebase_http_web.dart)), [`master_games_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_controller.dart), and [`master_games_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_panel.dart) with classic stepping, 1-click loading into live `GameSessionController` Analysis Tree, and default-OFF opt-in Syzygy lookup integrated into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- Added Rust & Flutter verification in [`curriculum_tests.rs`](file:///H:/chessmasterystudio/crates/study_core/tests/curriculum_tests.rs), `studio_ffi/src/lib.rs`, and [`master_games_tablebase_test.dart`](file:///H:/chessmasterystudio/app/test/master_games_tablebase_test.dart), rebuilt native + WASM `studio_ffi` & Web release bundle, verified `67/67` active Rust tests (`1` deep Perft ignored), `61/61` Flutter tests, `flutter analyze`, `cargo audit`, and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 9 — Subphase 9.3: Opponent PGN Preparation Studio, Deep Calculation & Personal Study Notebook (2026-12-02)
- Implemented authoritative multi-game PGN scouting (`analyze_opponent_pgn_dossier`), ephemeral non-mutating branch verification (`verify_deep_calculation_tree` over SAN/UCI moves via `chess_core`), and FIDE FEN/PGN study note validation (`validate_study_note`) in [`prep.rs`](file:///H:/chessmasterystudio/crates/study_core/src/prep.rs) and [`lib.rs`](file:///H:/chessmasterystudio/crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`).
- Exposed `sampleOpponentPrepPgn`, `analyzeOpponentPgn`, `verifyDeepCalculation`, and `validateStudyNote` (`studio_ffi_*` + `studio_wasm_*`) across [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), and [`prep_notebook_models.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/prep_notebook_models.dart).
- Built [`prep_notebook_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/prep_notebook_controller.dart) and [`prep_notebook_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/prep_notebook_panel.dart) wired into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) (`open_prep_notebook_button`), enabling Opponent PGN Dossiers + 1-click session load, Deep Calculation verification without live board mutation, and searchable FEN-anchored Study Notes.
- Added verification in [`curriculum_tests.rs`](file:///H:/chessmasterystudio/crates/study_core/tests/curriculum_tests.rs), `studio_ffi/src/lib.rs`, and [`prep_notebook_test.dart`](file:///H:/chessmasterystudio/app/test/prep_notebook_test.dart), rebuilt native + WASM `studio_ffi` & Web release bundle, verified `68` active Rust tests (`1` ignored deep Perft), `63/63` Flutter tests, `flutter analyze`, `cargo audit`, and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 10 — Subphase 10.1: `study_core` Spaced Repetition Scheduler (FSRS) & Mistake DNA Profiler (2026-12-02)
- Implemented FSRS spaced repetition scheduling (`fsrs_retrievability`, `schedule_fsrs_review`, `recommend_fsrs_rating_from_attempt`), multi-signal Mistake DNA profiling across game phases, motifs, solve latency, hint reliance, and win% loss (`analyze_mistake_dna_profile`), and adaptive due-queue prioritization (`rank_adaptive_review_queue`) in [`adaptive.rs`](file:///H:/chessmasterystudio/crates/study_core/src/adaptive.rs) and [`lib.rs`](file:///H:/chessmasterystudio/crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`).
- Exposed `scheduleFsrsReview`, `analyzeMistakeDna`, and `rankAdaptiveQueue` (`studio_ffi_*` + `studio_wasm_*`) across [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [`adaptive_models.dart`](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_models.dart), and [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart).
- Added Rust & Dart FFI tests in [`curriculum_tests.rs`](file:///H:/chessmasterystudio/crates/study_core/tests/curriculum_tests.rs), `studio_ffi/src/lib.rs`, and [`adaptive_fsrs_dna_test.dart`](file:///H:/chessmasterystudio/app/test/adaptive_fsrs_dna_test.dart), rebuilt native + WASM `studio_ffi` & Web release bundle, verified `69` active Rust tests (`1` ignored deep Perft), `64/64` Flutter tests, `flutter analyze`, `cargo audit`, and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 10 — Subphase 10.2: Adaptive Training Queue, Weakness Detection & Progress Analytics Dashboard (2026-12-02)
- Implemented [`adaptive_training_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_training_controller.dart) and 2-tab [`adaptive_analytics_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_analytics_panel.dart) (`Training Queue` + `Mistake DNA & Stats`) wired cleanly into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) (`open_adaptive_dashboard_button`, consolidated `_hasOverlayOpen` / `_clearOverlays()` lifecycle).
- Connected live FSRS scheduling (`Again/Hard/Good/Easy`), simulated day progression (`+1d`), 1-click position loading into `GameSessionController`, phase/motif Mistake DNA weakness breakdown bars, and engine-grounded Post-Game Review telemetry ingestion (`ingestPostGameReview`).
- Added widget & controller verification in [`adaptive_fsrs_dna_test.dart`](file:///H:/chessmasterystudio/app/test/adaptive_fsrs_dna_test.dart), verified `69` active Rust tests (`1` ignored deep Perft), `flutter analyze` (`0` issues), `65/65` Flutter tests (including all golden snapshots), `flutter build web --release`, and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 11 — Subphase 11.1: Local-First SQLite (`drift`) Hardening, Backup/Export & Optional Self-Hostable Sync (2026-12-02)
- Added permissive persistence dependencies (`drift`, `sqlite3` [MIT], `path_provider`, `path` [BSD-3-Clause]) to [`pubspec.yaml`](file:///H:/chessmasterystudio/app/pubspec.yaml) and updated [`LICENSES.md`](file:///H:/chessmasterystudio/LICENSES.md) (`58` pub packages and `16` Cargo crates scanned, `0` GPL/AGPL hits, `0` `cargo audit` advisories).
- Implemented versioned checksum-authenticated backup export and conflict-safe merge (`export_verified_sync_bundle`, `verify_and_merge_sync_bundles`, `validate_sync_endpoint_url`) in [`storage.rs`](file:///H:/chessmasterystudio/crates/study_core/src/storage.rs) and [`lib.rs`](file:///H:/chessmasterystudio/crates/study_core/src/lib.rs) (`#![forbid(unsafe_code)]`), exposed across [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), [`storage_models.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/storage_models.dart), and [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart).
- Built cross-platform [`studio_database.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/studio_database.dart) (`PRAGMA foreign_keys = ON`, `PRAGMA integrity_check`, indexed SQLite tables, atomic transactions), bounded HTTPS/loopback sync client ([`sync_http_native.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/sync_http_native.dart), [`sync_http_web.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/sync_http_web.dart)), [`storage_sync_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/storage_sync_controller.dart), and [`storage_sync_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/storage_sync_panel.dart) wired into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- Added Rust & Flutter verification in [`curriculum_tests.rs`](file:///H:/chessmasterystudio/crates/study_core/tests/curriculum_tests.rs), `studio_ffi/src/lib.rs`, and [`storage_sync_test.dart`](file:///H:/chessmasterystudio/app/test/storage_sync_test.dart), rebuilt native + WASM `studio_ffi` & Web release bundle (`36.2s`), verified `70` active Rust tests (`1` ignored deep Perft), `flutter analyze` (`0` issues), `67/67` Flutter tests, and obtained `security-licensing-auditor` (`PASS / APPROVED`) + `qa-reviewer` (`PASS / APPROVED`).


### Stage 11 — Subphase 11.2: Full Accessibility Audit (Keyboard/Screen Reader/Contrast) & Theme Customization Studio (2026-12-02)
- Added WCAG 2.1 AA+ contrast audit & automatic safe foreground repair (`auditContrast`, `withWcagSafeForegrounds`, `copyWith`) in [`board_theme.dart`](file:///H:/chessmasterystudio/app/lib/src/board/board_theme.dart) and strengthened `minimal` & `light` dark-square contrast so all 8 built-in presets pass `>= 4.5:1` text/coordinate and `>= 3.0:1` piece separation.
- Upgraded [`chess_board_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/board/chess_board_widget.dart) with spoken Arrow-key cursor announcements (`SemanticsService.sendAnnouncement`) and structured square `Semantics` exposing `selected`, `in check`, `last move`, `keyboard cursor`, and `focused` state.
- Built [`theme_studio_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/board/theme_studio_panel.dart) and integrated custom theme overrides & WCAG audit UI into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) (`open_theme_studio_button`).
- Added verification in [`accessibility_theme_studio_test.dart`](file:///H:/chessmasterystudio/app/test/accessibility_theme_studio_test.dart), verified `70` active Rust tests (`1` ignored deep Perft), `flutter analyze` (`0` issues), `70/70` Flutter tests (including all golden PNG snapshots), `flutter build web --release`, and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).



### Stage 11 — Subphase 11.3: Performance Profiling, Frame-Budget Optimization & Optional 3D Board Evaluation (2026-12-02)
- Authored [`ADR-0007-2d-vs-3d-board-rendering.md`](file:///H:/chessmasterystudio/docs/adr/ADR-0007-2d-vs-3d-board-rendering.md) (indexed in [`README.md`](file:///H:/chessmasterystudio/docs/adr/README.md)), selecting our zero-dependency 2D vector canvas as primary precision mode plus optional pure-Flutter `Matrix4` 2.5D perspective rendering.
- Optimized [`chess_board_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/board/chess_board_widget.dart) by isolating `_BoardSquaresPainter` inside `RepaintBoundary`, switching `_BoardSquaresPainter.shouldRepaint` to deep `mapEquals`/`setEquals` equality checks, and adding optional `perspective3dMode` (`false` default so all visual goldens remain unchanged).
- Built [`frame_budget_monitor.dart`](file:///H:/chessmasterystudio/app/lib/src/performance/frame_budget_monitor.dart) (`FrameBudgetSample`, `FrameBudgetSnapshot`, `FrameBudgetMonitor` tracking 60Hz/120Hz P95 budgets, Rust FFI `< 1 ms` latency probes, and 500 ms notification throttling in `ingestSchedulerTimings` to eliminate idle timing-feedback rebuild loops) and [`performance_3d_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/performance/performance_3d_panel.dart) wired into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) (`open_performance_3d_button`).
- Added telemetry, throttling & 2.5D perspective tests in [`performance_frame_budget_test.dart`](file:///H:/chessmasterystudio/app/test/performance_frame_budget_test.dart), verified `70` active Rust tests (`1` ignored deep Perft), `flutter analyze` (`0` issues), `73/73` Flutter tests (including all golden snapshots), `flutter build web --release` (`37.3s`), and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).



### Stage 12 — Subphase 12.1: Independent Chess Core, Engine Honesty & Visual Regression Audit (2026-12-02)
- Added targeted runtime unit & integration coverage in [`zobrist.rs`](file:///H:/chessmasterystudio/crates/chess_core/src/zobrist.rs), [`bitboard.rs`](file:///H:/chessmasterystudio/crates/chess_core/src/bitboard.rs), [`transaction_fuzz_tests.rs`](file:///H:/chessmasterystudio/crates/chess_core/tests/transaction_fuzz_tests.rs), and [`pgn_draw_tests.rs`](file:///H:/chessmasterystudio/crates/chess_core/tests/pgn_draw_tests.rs), raising `chess_core` `cargo llvm-cov` coverage to **97.04% lines / 96.60% functions / 95.00% regions** (all `>= 95.00%`).
- Executed deep release Perft benchmarks (`cargo test -p chess_core --release -- --ignored perft` passed), workspace Rust formatting/Clippy/tests (`74` active passed + `1` deep Perft), boundary/honesty/safety scans (`#![forbid(unsafe_code)]`, zero non-test `.unwrap()`/`.expect()`, zero rule duplication in Dart), Flutter LCOV (`86.85%`, `9,633/11,091`), and all `73/73` Flutter & visual golden tests.
- Authored [`SUBPHASE_12_1_AUDIT_REPORT.md`](file:///H:/chessmasterystudio/docs/audit/SUBPHASE_12_1_AUDIT_REPORT.md) and obtained dual independent specialist sign-offs (`pawn-movement-verifier` `PASS / APPROVED` + `qa-reviewer` `PASS / APPROVED`).



### Stage 12 — Subphase 12.2: Security, Untrusted PGN Fuzzing & Full Dependency/GPL License Audit (2026-12-02)
- Fixed a 1-byte stray-`}` infinite-loop DoS bug in [`pgn.rs`](file:///H:/chessmasterystudio/crates/chess_core/src/pgn.rs) uncovered during fuzzing by rejecting `b'}'` outside `{...}` comments and guarding word-loop index progress (`if i == start`).
- Added adversarial PGN/FEN fuzzing (`2,000` PGN mutations + `500` FENs) in [`pgn_draw_tests.rs`](file:///H:/chessmasterystudio/crates/chess_core/tests/pgn_draw_tests.rs), UCI binary/newline-injection guards in [`uci_protocol_tests.rs`](file:///H:/chessmasterystudio/crates/engine_uci/tests/uci_protocol_tests.rs), and C-ABI null/UTF-8/`http://`/tampered-checksum tests in [`lib.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/lib.rs).
- Enforced automated supply-chain and GPL contagion policy in [`deny.toml`](file:///H:/chessmasterystudio/deny.toml), all 5 crate `Cargo.toml`s (`publish = false`), [`.github/workflows/ci.yml`](file:///H:/chessmasterystudio/.github/workflows/ci.yml) (`security-license-audit`), and [`LICENSES.md`](file:///H:/chessmasterystudio/LICENSES.md), achieving `cargo deny check` pass, `cargo audit` `0` advisories (`16` Cargo crates), `0` GPL pub dependencies (`58` packages scanned), and `0` tracked secret leaks.
- Rebuilt native/WASM `studio_ffi` binaries, confirmed `77` active Rust tests (`1` deep Perft passed in `29.13s`), `chess_core` coverage at **97.22% lines / 97.02% functions / 95.35% regions**, `flutter analyze` `0` issues, `73/73` Flutter tests, authored [`SUBPHASE_12_2_SECURITY_LICENSE_AUDIT.md`](file:///H:/chessmasterystudio/docs/audit/SUBPHASE_12_2_SECURITY_LICENSE_AUDIT.md), and obtained dual independent sign-offs (`security-licensing-auditor` `PASS / APPROVED` + `qa-reviewer` `PASS / APPROVED`).



### Stage 12 — Subphase 12.3 (Release v0.1.0 Complete): Cross-Platform Release Builds, Provenance & Final Docs (2026-12-02)
- Hardened the 6-platform CI/Release pipeline in [`ci.yml`](file:///H:/chessmasterystudio/.github/workflows/ci.yml) and [`release.yml`](file:///H:/chessmasterystudio/.github/workflows/release.yml) so every target build (`web`, `android`, `windows`, `linux`, `macos`, `ios-unsigned`) gates on `[test-rust, test-flutter, security-license-audit]`, bundles native `studio_ffi` libraries (`cargo-ndk` `jniLibs`, desktop runner libs, `aarch64-apple-ios` staticlib without Stockfish per `ADR-0002`), and supports consolidated `SHA256SUMS.txt` + SLSA `actions/attest-build-provenance@v2`.
- Enhanced executable-relative shared library discovery in [`studio_bridge_native.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge_native.dart) (`_openLibrary`) across Windows, macOS (`Contents/Frameworks/`), and Linux (`bundle/lib/`).
- Built locally verified release artifacts (`target/release/studio_ffi.dll`, `target/release/libstudio_ffi.a`, `app/assets/wasm/studio_ffi.wasm`, and `36`-file `app/build/web` PWA bundle with `app/build/web/SHA256SUMS.txt`), recorded exact byte counts and SHA-256 digests in [`RELEASE_PROVENANCE_v0.1.0.md`](file:///H:/chessmasterystudio/docs/release/RELEASE_PROVENANCE_v0.1.0.md), and synchronized [`USER_GUIDE.md`](file:///H:/chessmasterystudio/USER_GUIDE.md), [`CODEBASE_MAP.md`](file:///H:/chessmasterystudio/CODEBASE_MAP.md), [`BUILD_AND_RELEASE.md`](file:///H:/chessmasterystudio/BUILD_AND_RELEASE.md), [`README.md`](file:///H:/chessmasterystudio/README.md), [`ROADMAP.md`](file:///H:/chessmasterystudio/ROADMAP.md), [`TODO.md`](file:///H:/chessmasterystudio/TODO.md), and [`CHANGELOG.md`](file:///H:/chessmasterystudio/CHANGELOG.md).
- Confirmed final verification (`77` active Rust tests, `cargo deny check`, `cargo audit` `0` advisories, `flutter analyze` `0` issues, `73/73` Flutter & golden tests, `flutter build web --release`) and obtained dual independent sign-offs (`security-licensing-auditor` `PASS / APPROVED` + `qa-reviewer` `PASS / APPROVED`), completing Stages 0–12 (`Release v0.1.0`).



### Stage 0 Re-Baseline & Stages 0–11 Governance Alignment (2026-12-03)
- Performed a full code and Android screenshot audit identifying concrete P0/P1 defects (no pre-first-frame Light/Dark/System theme persistence, missing Android Stockfish executable & engine clock drain, non-sticky mobile scrolling board) and missing full-scope studios (Grandmaster Games Studio, Chess Game-to-Video Studio).
- Established persistent lifecycle tracking in [`STATUS_REGISTER.md`](file:///H:/chessmasterystudio/STATUS_REGISTER.md) and expanded [`ROADMAP.md`](file:///H:/chessmasterystudio/ROADMAP.md) across Stages `0 → 11` with bounded timeboxes and strict phase-boundary approval gates.



### Stage 1 → Phase 1.1 (Subphase 1.1.1): P0 Pre-First-Frame Theme Persistence & Dynamic System Mode (2026-12-03)
- Extended `crates/study_core/src/storage.rs` (`StudioSettingsSnapshot::app_theme_mode`, `normalize_app_theme_mode`, `custom_theme_json`) and `app/lib/src/storage/storage_models.dart`, rebuilding native `studio_ffi.dll` and Web `studio_ffi.wasm`.
- Implemented atomic temp+rename native cache ([`theme_prefs_store_native.dart`](file:///H:/chessmasterystudio/app/lib/src/board/theme_prefs_store_native.dart)) and `dart:js_interop` `localStorage` Web cache ([`theme_prefs_store_web.dart`](file:///H:/chessmasterystudio/app/lib/src/board/theme_prefs_store_web.dart)) alongside SQLite `app_settings` fallback in [`app_theme_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/board/app_theme_controller.dart), hydrated synchronously before Frame 1 in async [`main.dart`](file:///H:/chessmasterystudio/app/lib/main.dart).
- Connected `WidgetsBindingObserver.didChangePlatformBrightness` and `App Theme Appearance Mode` (`System | Light | Dark`) controls in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) and [`theme_studio_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/board/theme_studio_panel.dart), adapting both presets and custom Theme Studio overrides (`adaptSurfaceBrightness`, `toOverrideMap`, `fromOverrideMap`) and preserving settings across [`storage_sync_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/storage_sync_controller.dart).
- Added [`theme_persistence_test.dart`](file:///H:/chessmasterystudio/app/test/theme_persistence_test.dart) (`2` widget tests covering Frame-1 hydration, force-stop SQLite fallback, live OS brightness transitions, and custom-override `Dark -> System -> OS Light/Dark` parity), updated [`storage_sync_test.dart`](file:///H:/chessmasterystudio/app/test/storage_sync_test.dart) and [`board_canvas_test.dart`](file:///H:/chessmasterystudio/app/test/board_canvas_test.dart), verified `77` active Rust tests + `75/75` Flutter tests + `flutter build web --release`, and obtained independent `qa-reviewer` approval (`PASS / APPROVED`).



### Stage 1 → Phase 1.2 (Subphase 1.2.1): P0 Cross-Platform Engine Discovery, Android Packaging & Clock Lifecycle Fix (2026-12-03)
- Upgraded [`crates/engine_uci/src/process.rs`](file:///H:/chessmasterystudio/crates/engine_uci/src/process.rs) with cross-platform candidate path & executable directory discovery, Unix `chmod 0755` repair, zero-dependency FIPS 180-4 SHA-256 binary verification, `diagnose_engine_discovery()`, explicit Android `W^X` diagnostics, and `ADR-0002` iOS `UnsupportedPlatform` enforcement inside `spawn_discovered()`.
- Exposed `studio_ffi_engine_discover` (`handle_native_engine_discover`) across [`crates/studio_ffi/src/engine_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/engine_service.rs) and [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), rebuilding `studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`.
- Configured Android native extraction (`android:extractNativeLibs="true"` in [`AndroidManifest.xml`](file:///H:/chessmasterystudio/app/android/app/src/main/AndroidManifest.xml), `useLegacyPackaging = true` in [`build.gradle.kts`](file:///H:/chessmasterystudio/app/android/app/build.gradle.kts)), [`MainActivity.kt`](file:///H:/chessmasterystudio/app/android/app/src/main/kotlin/com/chessmasterystudio/chess_mastery_studio/MainActivity.kt) `MethodChannel` (`getEnginePaths` / `ensureExecutable`), and standalone GPLv3 Stockfish `sf_17.1` bundling (`arm64-v8a` & `x86_64`) in [`.github/workflows/ci.yml`](file:///H:/chessmasterystudio/.github/workflows/ci.yml).
- Added [`engine_platform_paths.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_platform_paths.dart), `EngineDiscoveryReportDto`, `EngineDiagnosticsProvider`, `EngineController.refreshDiagnostics()`, exe-relative library fallback in [`engine_service_native.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_service_native.dart), and fixed timed Play clock drain when Stockfish is offline via `ChessClockController.pause()` + `PlayModeController` pause/auto-resume ([`chess_clock.dart`](file:///H:/chessmasterystudio/app/lib/src/play/chess_clock.dart), [`play_mode_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_mode_controller.dart)).
- Verified `78` active Rust tests + `76/76` Flutter tests + `flutter build web --release`, with dual independent `PASS / APPROVED` sign-offs from `qa-reviewer` and `security-licensing-auditor`.



### Stage 1 → Phase 1.2 (Subphase 1.2.2 — Stage 1 Complete): Engine Manager UI, Strength/UCI Diagnostics & Genuine AI Gameplay Verification (2026-12-03)
- Hardened [`engine_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_controller.dart) (`_disposed` / `_safeNotify()` guard, `loadSavedConfig()`, `updateConfig()`, `repairBinaryPermissions()`, genuine timed `runUciProbe()` search verification), extended [`engine_models.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_models.dart) (`EngineConfigDto`, `EngineProbeResultDto`), and persisted Engine Manager configuration in [`studio_database.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/studio_database.dart).
- Built [`engine_manager_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_manager_panel.dart) and integrated launchers across [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) AppBar/Controls, [`analysis_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/analysis/analysis_panel_widget.dart), and [`play_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_panel_widget.dart), surfacing platform/ABI/SHA-256 diagnostics, iOS `ADR-0002` `Platform Guard`, Threads/Hash/Multi-PV/`UCI_Elo`/`Skill Level` settings, and explicit `GPL-3.0-only` isolation & source offer details.
- Added standalone GPL-3.0 redistribution compliance artifacts (`STOCKFISH_GPL3_COPYING.txt` & `STOCKFISH_SOURCE_OFFER.txt`) to Android CI packaging in [`.github/workflows/ci.yml`](file:///H:/chessmasterystudio/.github/workflows/ci.yml).
- Added [`engine_manager_test.dart`](file:///H:/chessmasterystudio/app/test/engine_manager_test.dart) (`2` tests), refreshed AppBar golden snapshots (`lesson_player_guided_demo.png`, `variation_tree_time_machine.png`), verified `78` active Rust tests + `cargo deny check` + `cargo audit` (`0` advisories) + `78/78` Flutter & golden tests + `flutter build web --release`, and obtained dual independent sign-offs (`qa-reviewer` `PASS / APPROVED` + `security-licensing-auditor` `PASS / APPROVED`).



### Stage 2 → Phase 2.1 (Subphase 2.1.1): P1 Persistent Resizable/Compact Mobile Board & Independently Scrollable Workspace (2026-12-03)
- Refactored [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) `_buildMobileLayout` so `PlayClockBar`, horizontal `EvalBarWidget`, `ChessBoardView` (`mobile_pinned_board_box`), interactive drag handle (`mobile_board_resize_handle`), and `Compact / Expand` toggle (`mobile_board_compact_toggle`) remain pinned at the top while [`_buildMobileScrollableWorkspace`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart#L1446-L1499) provides a pinned horizontal tab strip (`mobile_pinned_tab_strip`) and independently scrollable feature workspace below (with responsive side-by-side layout on short landscape mobile screens).
- Added `_WorkspaceScrollBox` across Mobile, Tablet, and Desktop layouts in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) to preserve scroll offsets per tab/overlay cleanly without `PageStorage` slot conflicts against child `ExpansionTile` and `TextField` widgets.
- Added [`mobile_workspace_test.dart`](file:///H:/chessmasterystudio/app/test/mobile_workspace_test.dart) (`2` widget tests across `390x844`, `320x568`, `360x800`, and `568x320`), verified `flutter analyze` (`0` issues), `80/80` Flutter & golden tests, `flutter build web --release`, and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 2 → Phase 2.1 (Subphase 2.1.2 — Stage 2 Complete): Desktop/Tablet Adaptive Layout, Fullscreen Board & UX Navigation Polish (2026-12-03)
- Added 3-card grouped **Workspace Hub** (`workspace_hub_card_training`, `workspace_hub_card_openings`, `workspace_hub_card_system`) and AppBar launcher (`open_workspace_hub_appbar_button`, `>=44x44dp`) in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart), enabling `<=2`-tap navigation to all 9 Studio tools while keeping the board live and preserving all `open_*_button` keys.
- Added interactive **Fullscreen Board Mode** (`F` shortcut, `fullscreen_board_toggle`, `exit_fullscreen_board_button`, inner `LayoutBuilder` sizing in `_buildFullscreenBoardLayout`) alongside `Visual Clarity Mode (V)`, preserving live clocks, `EvalBarWidget`, arrows, and session state across portrait/landscape mobile, tablet, and desktop.
- Polished Tablet (`0.48` at `>=720dp`) & Desktop (`410px` panel at `>=1200dp`) adaptive split proportions and added `isExpanded: true` + `TextOverflow.ellipsis` to all 3 `DropdownButtonFormField`s in [`play_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_panel_widget.dart) to eliminate Tablet Play panel overflow.
- Refreshed affected desktop goldens (`lesson_player_guided_demo.png`, `variation_tree_time_machine.png`), expanded [`mobile_workspace_test.dart`](file:///H:/chessmasterystudio/app/test/mobile_workspace_test.dart) (`360x800`, `568x320`, `768x900`, `1366x900` timed & clockless Fullscreen/Clarity/Workspace Hub coverage), verified `flutter analyze` (`0` issues), `81/81` Flutter tests, `flutter build web --release`, and `78` active Rust tests (`1` ignored deep Perft), and obtained independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 3 → Phase 3.1 (Subphase 3.1.1 — Stage 3 Complete): Deep Chess Integrity, Edge-Case Regression & >=95% Workspace Coverage Audit (2026-12-03)
- Audited FIDE chess rule safety (`#![forbid(unsafe_code)]`, zero `.unwrap()` / `.expect()` in non-test crates, zero Dart-side rule leakage) and verified 1:1 `61/61` WASM bridge parity across [`studio_ffi/src/lib.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/lib.rs) and [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), rebuilding release native (`target/release/studio_ffi.dll`) and WASM (`app/assets/wasm/studio_ffi.wasm`) binaries.
- Added C-ABI roundtrip tests in [`studio_ffi/src/lib.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/lib.rs#L819-L927) and SAN/Perft-0/`Square`/`CastlingRights` edge-case coverage in [`pgn_draw_tests.rs`](file:///H:/chessmasterystudio/crates/chess_core/tests/pgn_draw_tests.rs#L530-L576), bringing `chess_core` `cargo llvm-cov` to **97.54% Lines** (`3333/3417`), **97.87% Functions** (`230/235`), and **95.65% Regions** (`5140/5374`).
- Hardened [`game_session_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/state/game_session_controller.dart) with `_disposed` / `_safeNotify()` async notification safety and expanded [`bridge_coordinator_test.dart`](file:///H:/chessmasterystudio/app/test/bridge_coordinator_test.dart#L159-L222) to reach **100.00% LCOV** (`203/203`) on `GameSessionController`.
- Verified `cargo fmt`, `cargo clippy --workspace --all-targets -- -D warnings`, `80` active Rust tests + release Perft (`perft_deep_release_benchmarks`), `flutter analyze` (`0` issues), `82/82` Flutter tests (`86.81%` Dart LCOV), and `flutter build web --release`, with dual independent sign-offs (`pawn-movement-verifier` + `qa-reviewer`: `PASS / APPROVED`).


### Stage 4 → Phase 4.1 (Subphase 4.1.1 — Stage 4 Complete): Transition Delta Rendering, Accessibility Semantics & Visual Golden Audit (2026-12-03)
- Audited [`app/lib/src/board/`](file:///H:/chessmasterystudio/app/lib/src/board/) (`board_animation_state.dart`, `chess_board_widget.dart`, `promotion_picker.dart`, `move_announcement.dart`, `board_theme.dart`), confirming zero Dart-side rule leakage and interruption-safe `_snapAndClearAnimation()` cleanup.
- Expanded [`accessibility_theme_studio_test.dart`](file:///H:/chessmasterystudio/app/test/accessibility_theme_studio_test.dart#L45-L69) to assert WCAG 2.1 AA+ contrast across all `8` built-in themes adapted to both `Brightness.light` and `Brightness.dark` via `adaptSurfaceBrightness` + override serialization roundtrips (`board_theme.dart` LCOV `97.83%`).
- Expanded [`board_interaction_test.dart`](file:///H:/chessmasterystudio/app/test/board_interaction_test.dart#L588-L715) covering mid-flight castling (`CastlingRookMovedDeltaDto`) interruption, flipped capture-promotion (`PromotedDeltaDto` + `FadingCaptureDelta`), `PromotionPickerOverlay` `Escape` / `KeyB` shortcuts (`promotion_picker.dart` `91.38%`), and mid-flight `Undo` (`RestoredDeltaDto`) interrupted cleanly by `Redo` (`board_animation_state.dart` `92.86%`).
- Verified `flutter analyze` (`0` issues), `83/83` Flutter tests (all `6` goldens passing cleanly, total Dart LCOV `87.28%`), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 5 → Phase 5.1 (Subphase 5.1.1): Live Engine Analysis, X-Ray, Coach & GM Workflow End-to-End Verification (2026-12-03)
- Fixed concurrent debounce/cancellation race in [`engine_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_controller.dart#L505-L518) (`scheduleAnalysis`), preventing superseded suspended calls from canceling newer epoch timers or scheduling after `dispose()`.
- Wired `onPreviewLine: _previewEngineLine` in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart#L915-L958) so clicking Multi-PV candidate lines in `AnalysisPanelWidget` opens isolated `GameSessionController.enterPreview` without mutating `GameSession` history.
- Added epoch-churn race, stale evaluation discard, and PV isolated preview test coverage in [`analysis_mode_test.dart`](file:///H:/chessmasterystudio/app/test/analysis_mode_test.dart#L298-L438), verified `flutter analyze` (`0` issues), `84/84` Flutter tests (`87.25%` Dart LCOV), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`).


### Stage 5 → Phase 5.2 (Subphase 5.2.1 — Stage 5 Complete): Full Clock/Pre-Move/Takeback/Resign & Post-Game Review Pipeline Audit (2026-12-03)
- Fixed double-increment bug and non-move increment leaks in [`play_mode_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_mode_controller.dart#L310-L324) so `_clock.onMoveCommitted` triggers strictly once per committed move (`lastTransition.epoch == snap.epoch && lastTransition.uci != 'undo'`) and never on `jumpToNode` or `undo`.
- Hardened `takeback()` (`CannotUndoAtRoot` handling), added `exitPreview()` safety before engine/pre-move execution, added `_disposed` / `_safeNotify()` guards across [`play_mode_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_mode_controller.dart) and [`chess_clock.dart`](file:///H:/chessmasterystudio/app/lib/src/play/chess_clock.dart), and stopped active Play Mode on [`_openPostGameReview`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart#L304-L315).
- Expanded [`play_mode_test.dart`](file:///H:/chessmasterystudio/app/test/play_mode_test.dart#L355-L510) for root takeback, exact `+2000ms` single increments on `3+2`, mid-game takeback, 1-click Play-to-Review transition, resign, and active clock flag termination; verified `flutter analyze` (`0` issues), `84/84` Flutter tests (`87.53%` Dart LCOV), `flutter build web --release`, and `qa-reviewer` `PASS / APPROVED`.


### Stage 6 → Phase 6.1 (Subphase 6.1.1 — Stage 6 Complete): 28-Module Curriculum, Atlas DAG, Blindfold/Memory Labs & FSRS Pipeline Verification (2026-12-03)
- Consolidated `app_settings` JSON helpers (`_readSettingsPayload` / `_writeSettingsPayload`) and added `loadAdaptiveDay` / `saveAdaptiveDay` and `loadCompletedModuleIds` / `saveCompletedModuleIds` in [`studio_database.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/studio_database.dart#L470-L535).
- Wired persistent SQLite storage across [`adaptive_training_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_training_controller.dart), [`lesson_player_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart), and [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart#L395) so FSRS scheduling intervals, Mistake DNA telemetry, simulated day epochs, and completed Concept DAG module unlocks survive restarts cleanly.
- Verified all `28` `assets/curriculum/` JSON files (`27` built-in modules + `manifest.json`) compile via `chess_core`, added a cold-restart `StudioDatabase.openFile` integration test in [`adaptive_fsrs_dna_test.dart`](file:///H:/chessmasterystudio/app/test/adaptive_fsrs_dna_test.dart#L398-L458), passed `flutter analyze` (`0` issues), `85/85` Flutter tests (`87.65%` Dart LCOV), `flutter build web --release`, `12/12` `study_core` tests, and independent `qa-reviewer` sign-off (`PASS / APPROVED`).



### Stage 7 → Phase 7.1 (Subphase 7.1.1 — Phase 7.1 Complete): GM Studio Curated Multi-Era Classics Catalog, Rich Annotations, Concept Filters & SQLite Schema (2026-12-03)
- Added [`master_games_catalog.rs`](file:///H:/chessmasterystudio/crates/study_core/src/master_games_catalog.rs) and extended [`master_games.rs`](file:///H:/chessmasterystudio/crates/study_core/src/master_games.rs) with `18` curated classics spanning `Romantic`, `Classical`, `Hypermodern`, `SovietSchool`, and `ModernComputational` eras, compiling every mainline move and PGN RAV variation via `chess_core::parse_pgn`, validating `MasterGamePredictionPoint` targets/alternatives via `chess_core::parse_san`, and attaching public-domain attribution + `"instructional_illustration"` provenance.
- Extended [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs#L962-L1035), [`master_games_models.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_models.dart), and [`studio_bridge.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart) (`native` + `web`) with `era`, `concept`, `player`, and `opening` filters, and rebuilt `target/release/studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`.
- Added SQLite persistence tables (`gm_game_progress`, `gm_game_bookmarks`, `gm_game_notes`, `gm_offline_packs`), indexes, and parameterized CRUD in [`studio_database.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/studio_database.dart#L148-L890); verified with `80` active Rust tests, `flutter analyze` (`0` issues), `86/86` Flutter tests (including cold-restart `StudioDatabase.openFile` validation in [`master_games_tablebase_test.dart`](file:///H:/chessmasterystudio/app/test/master_games_tablebase_test.dart#L268-L371)), `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`).



### Stage 7 → Phase 7.2 (Subphase 7.2.1): GM Studio Searchable Browser, Concept Filters, Bookmarks, Notes, Offline Packs & Sync Integration (2026-12-03)
- Extended [`storage.rs`](file:///H:/chessmasterystudio/crates/study_core/src/storage.rs), [`storage_models.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/storage_models.dart), [`master_games_models.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_models.dart), and [`studio_database.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/studio_database.dart#L614-L665) so `gm_game_progress`, `gm_game_bookmarks`, `gm_game_notes`, and `gm_offline_packs` serialize into checksum-verified `StudioSyncBundle` payloads with `chess_core::parse_fen` validation and deterministic LWW conflict resolution, and rebuilt `target/release/studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`.
- Upgraded [`master_games_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_controller.dart) and [`master_games_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_panel.dart), wired `database: widget.database` in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart#L357-L361), delivering a searchable Grandmaster Games Studio with era/theme/concept/local study filters, classics browser list, studied completion badges, ply bookmarks, personal study notes, and offline classical era pack toggles.
- Expanded [`curriculum_tests.rs`](file:///H:/chessmasterystudio/crates/study_core/tests/curriculum_tests.rs) and [`master_games_tablebase_test.dart`](file:///H:/chessmasterystudio/app/test/master_games_tablebase_test.dart#L375-L625); verified `cargo fmt --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo check --target wasm32-unknown-unknown`, `80` active Rust tests, `flutter analyze` (`0` issues), `87/87` Flutter tests, `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`).



### Stage 7 → Phase 7.2 (Subphase 7.2.2 — Stage 7 Complete): GM Studio Playback Deltas, Predictions, Hints, Variations, Engine Compare & What-If (2026-12-03)
- Extended [`master_games_models.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_models.dart#L453-L525) and [`master_games_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_controller.dart) with `CommittedTransitionDto` delta-driven mainline/variation stepping, configurable `Auto-Play`, Guess-the-Move challenge evaluation (`targetUci` + `altUcis`, 3 progressive hint tiers, SQLite accuracy tracking), RAV side variation playback, isolated `previewFromFen` What-If exploration (`undoWhatIfMove` / `exitWhatIf` without mutating game record or `GameSessionController`), and honest/verified Stockfish Engine Comparison (`engine_unavailable` offline vs `stockfish_uci_verified` via `EngineController.evaluateFenForReview`).
- Wired live deltas, legal-move interaction, arrows, and close-safe Auto-Play pause into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart#L353-L362) (`_buildBoardInner` at `#L1918-L1943`), and added responsive Study Mode selector, Auto-Play control, Prediction Challenge card, Annotated Side Variations card, What-If banner, and Engine Comparison card in [`master_games_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/master_games_panel.dart).
- Expanded [`master_games_tablebase_test.dart`](file:///H:/chessmasterystudio/app/test/master_games_tablebase_test.dart#L717-L978) and verified `cargo fmt --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo check --target wasm32-unknown-unknown`, `80` active Rust tests, `flutter analyze` (`0` issues), `88/88` Flutter tests, `flutter build web --release`, and independent `qa-reviewer` sign-off (`PASS / APPROVED`).



### Stage 8 → Phase 8.1 (Subphase 8.1.1 — Phase 8.1 Complete): `ADR-0008` & Authoritative Per-Ply Bounded-Memory Vector Frame Renderer (2026-12-03)
- Authored [`ADR-0008-game-to-video-encoding.md`](file:///H:/chessmasterystudio/docs/adr/ADR-0008-game-to-video-encoding.md) (indexed in [`docs/adr/README.md`](file:///H:/chessmasterystudio/docs/adr/README.md)) and updated [`LICENSES.md`](file:///H:/chessmasterystudio/LICENSES.md#L33-L34) mandating GPL-free encoding backends (`MediaCodec`, `AVAssetWriter`, `MediaFoundation`/`OpenH264`, `WebCodecs`, or optional out-of-process external LGPL CLI pipe) and strictly forbidding linked `libx264`/`libx265`.
- Implemented [`video.rs`](file:///H:/chessmasterystudio/crates/study_core/src/video.rs) (`build_video_render_plan`), wired C-ABI/WASM/JS/Dart endpoints (`studio_ffi_build_video_render_plan` / `studio_wasm_build_video_render_plan` in [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs#L865-L875), [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs#L1354-L1486), [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js#L450-L454), and `StudioBridge`), and rebuilt `target/release/studio_ffi.dll` and `app/assets/wasm/studio_ffi.wasm`.
- Implemented [`video_models.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_models.dart) and [`video_frame_rasterizer.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_frame_rasterizer.dart) reusing [`BoardSquaresPainter`](file:///H:/chessmasterystudio/app/lib/src/board/chess_board_widget.dart#L959), `VectorPiecePainter`, and `BoardArrowOverlayPainter` offscreen with a single reusable RGBA frame buffer (`O(width * height)` peak heap); verified with `81` active Rust tests, `cargo deny check`, `cargo audit` (`0` vulnerabilities), `flutter analyze` (`0` issues), `90/90` Flutter tests (`video_frame_rasterizer_test.dart`), `flutter build web --release`, and dual `security-licensing-auditor` + `qa-reviewer` sign-offs (`PASS / APPROVED`).



### Stage 8 → Phase 8.2 (Subphase 8.2.1): Streaming MP4 Encoder, Audio/Captions Sync, Preview & Cancellation (2026-12-03)
- Resolved Subphase `8.1.1` `square1x1` headroom advisory in [`video_frame_rasterizer.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_frame_rasterizer.dart) and implemented move-synchronized little-endian 16-bit PCM audio + SRT/WebVTT caption generation in [`video_audio_track.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_audio_track.dart).
- Implemented cross-platform atomic `.part` file sinks and bounded `O(moov)` atom walker in [`video_file_sink_native.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_file_sink_native.dart) and [`video_file_sink_stub.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_file_sink_stub.dart), plus clean-room GPL-free ISO-BMFF Baseline `avc1` (`I_PCM` + `nal_ref_idc = 2` `P_SKIP`) and `'sowt'` streaming muxer + `Mp4Inspector` in [`video_mp4_writer.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_mp4_writer.dart).
- Built [`video_encoder.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_encoder.dart) (`VideoEncoderCapabilityProbe`, `StreamingVideoEncoder`) and [`video_export_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_export_controller.dart) (`VideoExportController` preview playback, epoch-guarded planning, cancel `.part` cleanup, and honest provenance); added [`video_encoder_test.dart`](file:///H:/chessmasterystudio/app/test/video_encoder_test.dart) (`6` tests), verified `flutter analyze` (`0` issues), `96/96` Flutter tests, `flutter build web --release`, `81` Rust tests + `cargo deny check` clean, and obtained dual `security-licensing-auditor` (`5e43cd3b`) + `qa-reviewer` (`5a9188bd`) sign-offs (`PASS / APPROVED`).



### Stage 8 → Phase 8.2 (Subphase 8.2.2 — Stage 8 Complete): Game-to-Video Studio UI, Batch Conversion & Export/Share (2026-12-03)
- Extended [`video_file_sink_native.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_file_sink_native.dart), [`video_file_sink_stub.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_file_sink_stub.dart), and [`video_export_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_export_controller.dart) with bounded `4 MiB` `.pgn` disk loading, Web `dart:js_interop` `Blob` download & native save/share helpers, active board PGN serialization (`buildPgnFromSession`), sanitized multi-game batch queueing (`enqueueRawPgnCollection`, `runBatchQueue`, `cancelBatch`), and stale-settings plan recompile tracking (`isPlanStale`).
- Built [`game_to_video_studio_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/video/game_to_video_studio_panel.dart) and wired it into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) (`Workspace Hub -> Game-to-Video Studio`, live preview rendering on `ChessBoardView` via `isPreviewMode: true`, and full disposal lifecycle), while updating [`USER_GUIDE.md`](file:///H:/chessmasterystudio/USER_GUIDE.md) for Stages 7–8.
- Added [`video_studio_ui_test.dart`](file:///H:/chessmasterystudio/app/test/video_studio_ui_test.dart); verified `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `81` active Rust tests (`1` ignored deep Perft), `cargo deny check`, `flutter analyze` (`0` issues), `98/98` Flutter & golden tests, `flutter build web --release`, and dual `security-licensing-auditor` (`5e43cd3b`) + `qa-reviewer` (`5a9188bd`) sign-offs (`PASS / APPROVED`).



### Stage 9 → Phase 9.1 (Subphase 9.1.1 — Stage 9 Complete): Interactive First-Run Onboarding, Unified Prep → Repertoire → FSRS Pipeline & Blunder Drills (2026-12-03)
- Implemented persistent 3-step onboarding ([`onboarding_models.dart`](file:///H:/chessmasterystudio/app/lib/src/onboarding/onboarding_models.dart), [`onboarding_wizard_card.dart`](file:///H:/chessmasterystudio/app/lib/src/onboarding/onboarding_wizard_card.dart)) backed by [`studio_database.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/studio_database.dart) (`loadOnboardingState`/`saveOnboardingState`), auto-showing cleanly inline on first run (`database != null && !completed`) and re-openable via `Workspace Hub -> Setup & Onboarding Wizard` in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- Connected [`prep_notebook_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/openings/prep_notebook_panel.dart), [`adaptive_training_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_training_controller.dart), and [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) with `→ Repertoire`, `→ FSRS Drill`, `Export All Openings -> FSRS Drills`, SQLite-persisted custom card catalogs (`upsertCustomDrillCard` via `bridge.validatePositionFen`), and automatic `review:ply_*` post-game blunder FSRS cards inside `ingestPostGameReview`, while resolving both Stage `8.2.2` non-blocking QA observations.
- Added E2E verification in [`onboarding_prep_fsrs_test.dart`](file:///H:/chessmasterystudio/app/test/onboarding_prep_fsrs_test.dart); verified `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `81` active Rust tests (`1` ignored deep Perft), `cargo deny check`, `flutter analyze` (`0` issues), `100/100` Flutter & golden tests, `flutter build web --release`, and independent `qa-reviewer` (`5a9188bd`) sign-off (`PASS / APPROVED`).


## [Stage 10.1.1] - Cross-Platform SQLite Migration (`v1→v2`), Conflict-Safe Sync & Performance Optimization
### Added / Changed
- **`crates/study_core/src/storage.rs` & `crates/study_core/tests/curriculum_tests.rs`:** Added serde-default backward-compatible `onboarding_completed`, `onboarding_skill_level`, and `video_defaults_json` fields to `StudioSettingsSnapshot` alongside `normalize_onboarding_skill_level` and canonical LWW merge verification; rebuilt `target/release/studio_ffi.dll` (`4,100,096` bytes) and `app/assets/wasm/studio_ffi.wasm` (`2,401,501` bytes).
- **`app/lib/src/storage/storage_models.dart` & `app/lib/src/storage/studio_database.dart`:** Added `VideoSettingsSnapshotDto` (clamped `fps`, `msPerPly`, `introMs`, `outroMs`), upgraded `StudioDatabase` to `schemaVersion => 2` with idempotent `_migrateV1ToV2()` (`_hasTableColumn` + `IF NOT EXISTS`), added `loadVideoSettings`/`saveVideoSettings`, and computed effective settings LWW timestamp `max(base, onboarding, video)` in `loadFullPayload()`.
- **`app/test/storage_sync_test.dart` & `app/test/performance_frame_budget_test.dart`:** Added raw SQLite `v1` (`PRAGMA user_version = 1`) -> `v2` upgrade test preserving legacy rows, multi-device LWW conflict test, and warm FFI (`avgCoreTxMicros < 1000.0`, `p95 < 2000us`) + single-buffer video frame rasterization (`totalBufferAllocations == 1`) stress profile.

### Verified & Approved
- Rust: `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo clippy -p studio_ffi -p study_core --target wasm32-unknown-unknown -- -D warnings`, `cargo test --workspace` (`81` active passed, `1` ignored deep Perft), `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), and `cargo audit` (`0` vulnerabilities across 16 crates).
- Flutter: `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`102/102` passed), `flutter build web --release` (`√ Built build\web`).
- Dual specialist approvals: `security-licensing-auditor` (`APPROVED`) and `qa-reviewer` (`PASS / APPROVED`). Stopped at the Stage `10.1.1 → 11.1.1` gate.


## [Stage 11.1.1] - Security, Adversarial Fuzzing, Dependency/GPL Audit & ≥95% Coverage Certification
### Added / Changed
- **`crates/studio_ffi/src/lib.rs`:** Added `ffi_exports_stage6_to_10_c_abi_roundtrips_and_adversarial_fuzz` verifying `usize::MAX` length guards, null-pointer guards, GM Classics, Opponent Prep, Video timeline validation/clamping (`fps=120` rejection, `ms_per_ply`/`outro_ms` clamping), Stage 10 sync LWW roundtrips, and 300 deterministic adversarial mutated payloads across PGN/FEN/Prep/Video C-ABI exports.
- **`docs/audit/SUBPHASE_11_1_AUDIT_REPORT.md`:** Published final Stage 1–10 certification report covering coverage gates, adversarial boundaries, GPL/secret hygiene, and specialist sign-offs.

### Verified & Approved
- **Rust:** `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo clippy -p studio_ffi -p study_core --target wasm32-unknown-unknown -- -D warnings`, `cargo test --workspace` (`82` active passed, `1` ignored), release deep Perft (`33.81s`), `cargo llvm-cov -p chess_core --summary-only` (`97.54%` lines, `97.87%` functions, `95.65%` regions; workspace `81.78%` lines), `cargo deny check` (`ok`), `cargo audit` (`1,597` advisories, `0` CVEs across `16` crates, `59` Dart packages, zero GPL/secret leaks).
- **Flutter:** `flutter analyze` (`0` issues), `flutter test -j 1 --coverage --reporter compact` (`102/102` passed; LCOV `14,453 / 16,434` = `87.95%`), and `flutter build web --release` (`√ Built build\web`).
- **Tri-Specialist Approvals:** `security-licensing-auditor` (`APPROVED`), `pawn-movement-verifier` (`PASS / APPROVED`), and `qa-reviewer` (`PASS / APPROVED`). Stopped at the Stage `11.1.1 → 11.2.1` gate.


## [Stage 11.2.1] - 6-Platform CI/CD Verification, Real Artifact Testing, Provenance & Final Documentation (`v0.1.0`)
### Added / Changed
- **Release Artifacts & Checksums:** Rebuilt `target/release/studio_ffi.dll` (`4,100,096` B), `target/release/libstudio_ffi.a` (`30,753,954` B), `app/assets/wasm/studio_ffi.wasm` (`2,401,501` B), and `app/build/web/` (`36` release files) with clean `app/build/web/SHA256SUMS.txt`.
- **Documentation & Provenance Sync:** Updated [`docs/release/RELEASE_PROVENANCE_v0.1.0.md`](file:///H:/chessmasterystudio/docs/release/RELEASE_PROVENANCE_v0.1.0.md), [`BUILD_AND_RELEASE.md`](file:///H:/chessmasterystudio/BUILD_AND_RELEASE.md), [`USER_GUIDE.md`](file:///H:/chessmasterystudio/USER_GUIDE.md), [`CODEBASE_MAP.md`](file:///H:/chessmasterystudio/CODEBASE_MAP.md), [`docs/PROJECT_WALKTHROUGH.md`](file:///H:/chessmasterystudio/docs/PROJECT_WALKTHROUGH.md), [`README.md`](file:///H:/chessmasterystudio/README.md), [`ROADMAP.md`](file:///H:/chessmasterystudio/ROADMAP.md), and [`STATUS_REGISTER.md`](file:///H:/chessmasterystudio/STATUS_REGISTER.md) to reflect final Stages `0–11`.

### Verified & Approved
- **Real Artifact Smoke Checks:** Served `app/build/web/` over HTTP verifying `200 OK` across HTML/JS/JSON/manifest/`studio_ffi.wasm` (`00 61 73 6D` magic) + `36/36` SHA-256 verification; instantiated packaged `app/build/web/assets/assets/wasm/studio_ffi.wasm` in Node (`123` exports) executing `create_session`, `1. e4`, `build_video_render_plan` (`7` plies / `282` frames), and `destroy_session`; verified `target/release/studio_ffi.dll` across `102/102` Flutter tests.
- **Full Post-Build Quality Gate:** `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`82` active passed, `1` ignored deep Perft), `cargo deny check` (`ok`), `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`102/102` passed), and final `qa-reviewer` (`5a9188bd`) sign-off (`PASS / APPROVED`).


## [Stage 12.1.1] - Web Persistence Resilience, GM Studio Recovery & Built-In Offline Computer Sparring
### Added / Changed
- **Web SQLite Resilience & GM Classics Recovery:** Added pure-Dart browser `localStorage` fallback store ([web_store_backend.dart](file:///H:/chessmasterystudio/app/lib/src/storage/web_store_backend.dart), [storage_web_kv_web.dart](file:///H:/chessmasterystudio/app/lib/src/storage/storage_web_kv_web.dart), [storage_executor_web.dart](file:///H:/chessmasterystudio/app/lib/src/storage/storage_executor_web.dart), [studio_database.dart](file:///H:/chessmasterystudio/app/lib/src/storage/studio_database.dart)) when `sql.js` is absent, and guarded `MasterGamesController.reloadPersistedState()` so all `18` Classics load reliably on Web and error paths.
- **Built-In Offline Computer Sparring (`ADR-0002` / `ADR-0004`):** Implemented deterministic Rust minimax+quiescence move selector [`crates/analysis_core/src/sparring.rs`](file:///H:/chessmasterystudio/crates/analysis_core/src/sparring.rs) routed strictly through `chess_core`, exposed via C-ABI/WASM (`studio_ffi_select_sparring_move` / `studio_wasm_select_sparring_move`), JS bridge ([wasm_bridge.js](file:///H:/chessmasterystudio/app/web/wasm_bridge.js)), and Flutter Play Mode (`PlayOpponentMode`: `Auto`, `Built-In Tactician`, `Stockfish UCI Only`), tagged explicitly `"Built-In Tactician (Offline — Not Stockfish)"`.
- **Board Overlay Cleanup:** Simplified offline `EvalBarWidget` tooltip ([eval_bar_widget.dart](file:///H:/chessmasterystudio/app/lib/src/analysis/eval_bar_widget.dart)) to concise status text instead of floating verbose setup strings across the chessboard.

### Verified & Approved
- **Rust & Licensing:** `cargo fmt --all -- --check`, native & `wasm32` `cargo clippy -- -D warnings`, `cargo test --workspace` (`84` active passed, `1` ignored release Perft), `cargo deny check` (`ok`), and `cargo audit` (`0` advisories).
- **Flutter & Web Artifacts:** `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`104/104` passed including `WebStoreBackend` + GM resilience + Built-In Tactician `1. d4` tests), rebuilt `target/release/studio_ffi.dll`, `app/assets/wasm/studio_ffi.wasm`, and `app/build/web/`.
- **Approvals:** `security-licensing-auditor` (`5e43cd3b`) and `qa-reviewer` (`5a9188bd`) — both **`APPROVED`**.


## [Stage 12.1.2] - Decodable H.264 CAVLC MP4 Encoder, Web Rasterizer Fix & Video Playback Controls
### Fixed & Added
- **Universal Clean-Room H.264 Baseline CAVLC Encoder:** Added [video_h264_cavlc.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_h264_cavlc.dart) and updated [video_mp4_writer.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_mp4_writer.dart) with `Intra_16x16` + Chroma `8x8` CAVLC encoding, H.264 §7.3.1 `0x03` emulation prevention, §8.3.4.1 subblock Chroma DC prediction, `dart2js`-safe non-negative integer arithmetic (eliminating crimson/unsigned `>>` wrap), `MaxFrameNum = 256` with IDR GOP splitting, BT.601 VUI colorimetry, and `disable_deblocking_filter_idc = 1`.
- **Cross-Platform Pure-Dart CPU RGBA Rasterizer:** Added [video_cpu_rasterizer.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_cpu_rasterizer.dart) and wired it into [video_frame_rasterizer.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_frame_rasterizer.dart) (`kIsWeb`, `forceCpuRasterizer`, and automatic uniform-contrast GPU fallback) so Web CanvasKit and desktop/mobile exports render crisp boards, pieces, arrows, highlights, and mixed-case move annotations inside one reusable `O(W*H*4)` RGBA buffer.
- **Storyboard Playback Controls, Speed & Annotations:** Added Rewind, Prev Step, Play/Pause, Next Step, Jump to End, Loop, Playback Speed (`0.25x`–`2.0x`), Export Move Pace (`0.8s..3.5s/move`, default `1.8s`), Move Annotation Card, and clickable Move Timeline Chips in [video_export_controller.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_export_controller.dart) and [game_to_video_studio_panel.dart](file:///H:/chessmasterystudio/app/lib/src/video/game_to_video_studio_panel.dart).

### Verified & Approved
- **Real Decoder Verification:** Decoded exported CAVLC MP4 with `vlc.exe --video-filter=scene` (`1.02 MB`, `1280x720`) and visually confirmed crisp chessboard, pieces, arrows, and commentary frames.
- **Quality & Audits:** `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`107/107` passed after final edit), `flutter build web --release` (`Built build\web`), and independent `security-licensing-auditor` + `qa-reviewer` (`APPROVED`).



## [Stage 12.2.1] - 36 WCAG-Audited Board Themes, 4 Vector Piece Styles & Quick Theme Picker
### Added / Changed
- **36 Categorized WCAG 2.1 AA+ Board Themes:** Expanded [`BoardThemeRegistry`](file:///H:/chessmasterystudio/app/lib/src/board/board_theme.dart) from `8` to `36` presets organized across `Tournament` (`8`), `Stone & Wood` (`7`), `Dark & Neon` (`8`), `Editorial & Pastel` (`7`), and `Accessibility` (`6`), with automatic WCAG foreground contrast verification and live query/category search (`byCategory`, `search`).
- **Two Additional Pure-Flutter Vector Piece Sets (`4` Total):** Implemented clean-room `modernNeo` and `tournamentClub` vector piece styles in [`vector_piece_painter.dart`](file:///H:/chessmasterystudio/app/lib/src/board/vector_piece_painter.dart) alongside `classicStaunton` and `minimalGeometric` (zero external SVGs, fonts, or GPL assets).
- **1-Click Swatch Theme Picker:** Built [`board_theme_picker.dart`](file:///H:/chessmasterystudio/app/lib/src/board/board_theme_picker.dart) featuring live search, wrapped category filter chips, miniature `2x2` board swatches, and piece-style chips; wired a 1-click palette button (`quick_theme_picker_button`) in the [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) top `AppBar` and Board Controls drawer.

### Verified & Approved
- **Quality & Build:** `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`108/108` passed including 36-preset WCAG Light/Dark audit, `48`-variant piece gallery render, Quick Theme Picker widget test, and refreshed AppBar goldens), and `flutter build web --release` (`√ Built build\web`).
- **Licensing & Approvals:** `cargo deny check licenses` (`licenses ok`), `cargo audit` (`0` vulnerabilities), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) — both **`APPROVED`**.


## [Stage 12.3.1] - Structured Beginner-to-GM Academy, Visual Coach & Low-Click UX Overhaul
### Added / Changed
- **5-Stage Beginner-to-GM Learning Path:** Created [`learning_path_models.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/learning_path_models.dart) and added `academy_learning_path_card` inside [`lesson_player_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart), grouping all 27 Rust-compiled curriculum modules into Stages `1–5` (`Beginner` through `Grandmaster`) with completion progress, stage filters, `Continue` CTA, and 1-click links to matching Historic GM Classics, FSRS Drills, and Play Simulations.
- **Visual Coach Arrows & Study Plan Recommendations:** Extended [`coach_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart) to emit `BoardArrowSpec` arrows into [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart), added 1-tap `coach_quick_candidates_row` candidate chips, and added `coach_recommendations_card` combining FSRS due queues/Mistake DNA with 1-click Lesson, Puzzle, GM Game, and Simulation actions (preserving strict structural vs Stockfish UCI provenance).
- **Guided Practice Simulations & 1-Click Quick Launch Bar:** Added 4 FIDE-valid simulation scenarios in [`play_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/play/play_panel_widget.dart) (`Italian Opening`, `Pawn Opposition`, `Lucena Rook Endgame`, `Checkmate Conversion`) routed strictly through Rust `chess_core`, plus a pinned 1-click `quick_launch_bar` (`Play AI`, `Academy`, `AI Coach`, `GM Classics`, `Puzzles & DNA`, `Video`, `Themes`) across mobile, tablet, and desktop layouts in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).

### Verified & Approved
- **Verification Suite:** Added [`academy_ux_overhaul_test.dart`](file:///H:/chessmasterystudio/app/test/academy_ux_overhaul_test.dart), refreshed affected shell layout goldens, and verified `flutter analyze` (`0` issues), `flutter test -j 1 --reporter compact` (`110/110` passed), and `flutter build web --release` (`√ Built build\web`).
- **Licensing & Reviews:** `cargo deny check licenses` (`licenses ok`), `cargo deny check advisories bans sources` (`ok`), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) — both **`APPROVED`**.


## [Stage 13.1.1] - Desktop Layout & Navigation Consolidation
### Changed & Fixed
- **Balanced Wide-Desktop Composition:** Replaced the `410px` right-pinned side column in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) with a centered `ConstrainedBox(maxWidth: 1680)` composition pairing the chessboard cleanly (`24px` gutter) alongside a proportional `420–640px` `desktop_inspector_container`, eliminating dead center-right space on `1280px–1920px+` screens.
- **Consolidated Primary Navigation Tier:** Replaced separate `quick_launch_bar` + duplicate workspace tab rows (`Play AI`/`Play`, `Academy`/`Learn`, `AI Coach`/`Coach`) with `_buildUnifiedPrimaryNavItems` (`primary_nav_bar`), wrapping `Board`, `Analysis`, `Play AI`, `Academy`, `Coach`, `X-Ray`, `Tree`, `GM Classics`, `Puzzles & DNA`, `Video`, and `Edit` cleanly with zero label clipping (`GM Clas...` fixed).
- **AppBar Right-Edge Clip Fix:** Added `titleSpacing: 12`, `MaterialTapTargetSize.shrinkWrap`, and an `8px` trailing gutter after `flip_board_button` so all 6 AppBar actions remain unclipped across `360x800` mobile through `1920x1080` desktop.

### Verified & Approved
- Added multi-breakpoint geometry & zero-clipping tests (`1280x720`, `1920x1080`, `768x1024`, `360x800`) in [`academy_ux_overhaul_test.dart`](file:///H:/chessmasterystudio/app/test/academy_ux_overhaul_test.dart) and refreshed affected full-shell goldens.
- `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`114/114` passed), `flutter build web --release` (`√ Built build\web`), and `qa-reviewer` (`bea63454`) **`APPROVED`**.


## [Stage 13.1.2] - Academy & Coach Visual Declutter
### Changed & Fixed
- **Clean Academy Headers & Wrap-Safe Module Pills:** Removed developer `schema v...` metadata from [`lesson_player_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart) and replaced single-line truncating `ChoiceChip`s with multi-line wrapping `_buildModuleSelectorPill` cards so long Tier 7–9 module titles never clip mid-word (`...Fortresse`, `...Conver`).
- **Prominent Coach Hero CTA & Collapsed Settings Drawer:** Refactored [`coach_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart) to show `_buildSegmentedCoachModeBar`, full-width `Explain Position` hero button (`coach_explain_button`), and compact `_buildSegmentedFocusStrip` up top, collapsing secondary provider/LLM configuration into `_buildProviderSettingsDrawer` below Study Recommendations.

### Verified & Approved
- Added metadata & Coach visual-hierarchy assertions in [`academy_ux_overhaul_test.dart`](file:///H:/chessmasterystudio/app/test/academy_ux_overhaul_test.dart) and refreshed [`lesson_player_guided_demo.png`](file:///H:/chessmasterystudio/app/test/goldens/lesson_player_guided_demo.png).
- `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`114/114` passed), `flutter build web --release` (`√ Built build\web`), and `qa-reviewer` (`bea63454`) **`APPROVED`**.


## [Stage 13.2.1] - SAN Candidate Ranking & Auto-Clear Overlays
### Changed & Fixed
- **Authoritative FIDE SAN & Ranked Candidates:** Populated canonical `san` on `LegalMoveDto` via `chess_core::format_san` ([dto.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/dto.rs), [service.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/service.rs), [curriculum_service.rs](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs)), implemented `rank_candidate_moves` in [`coach.rs`](file:///H:/chessmasterystudio/crates/analysis_core/src/coach.rs) prioritizing genuine UCI Multi-PV lines and chess heuristics, exposed `studio_ffi_rank_candidate_moves` / `studio_wasm_rank_candidate_moves`, and updated [`coach_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart) to render clean SAN (`e4`, `Nf3`, `b8=Q+`) instead of `P:a2->a3` / `PAWN a2 -> a3`.
- **Promotion Wire Normalization & Segmented Bar A11y:** Emitted canonical piece names (`queen`/`rook`/`bishop`/`knight`) from `rank_candidate_moves`, accepted both full names and short promo codes in `PieceKindDto.fromWire` ([bridge_models.dart](file:///H:/chessmasterystudio/app/lib/src/bridge/bridge_models.dart)), and wrapped `_buildSegmentedCoachModeBar` items in `Semantics(button: true, selected: ...)` + `InkWell`.
- **Auto-Clear Coach Overlays:** Tracked board FEN and epoch inside [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) (`_onControllerChanged` and `_refreshXrayForSnapshot`) so `_coachArrows` clears automatically whenever the active position changes.
- **Supply Chain Fix:** Updated `serde_json` (`1.0.154 -> 1.0.157`) in `Cargo.lock` to resolve `RUSTSEC-2026-0649`, `RUSTSEC-2026-0650`, and `RUSTSEC-2026-0659`.

### Verified & Approved
- `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`88` active passed, `0` failed, `1` ignored deep Perft benchmark), `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), and rebuilt `studio_ffi` release `.dll` + `studio_ffi.wasm`.
- `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`116/116` passed), `flutter build web --release` (`√ Built build\web`), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.


## [Stage 13.2.2] - Multi-Monitor & Resizable Split-Pane Support
### Added & Changed
- **Resizable Split-Pane Divider (Desktop & Tablet):** Replaced static split gaps in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) with `_buildVerticalSplitDivider`, providing column-resize cursor affordance, semantic slider labeling, smooth clamped drag ratios (`[0.28, 0.58]` desktop, `[0.32, 0.56]` tablet), and double-tap reset to default proportions.
- **Detachable Floating Workspace & Multi-Monitor Companion Windows:** Added `detach_workspace_button` and `workspace_layout_menu_button` on wide shells (`shellConstraints.maxWidth >= 600px` via `LayoutBuilder`, preserving zero-overflow `320x568`/`360x800` mobile bars), `_buildDetachedWorkspaceLayout` (draggable titlebar, corner resize grip, minimize/expand, 1-click Dock), `StudioWindowRole.boardOnly` / `inspectorOnly` layouts, and cross-window `BroadcastChannel('chess_mastery_studio_sync')` live FEN synchronization ([workspace_window_helper.dart](file:///H:/chessmasterystudio/app/lib/src/ui/workspace_window_helper.dart), [workspace_window_web.dart](file:///H:/chessmasterystudio/app/lib/src/ui/workspace_window_web.dart), [wasm_bridge.js](file:///H:/chessmasterystudio/app/web/wasm_bridge.js)).
- **Keyboard Escape & Fullscreen Focus Continuity:** Preserved keyboard focus inside [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) on fullscreen/clarity transitions and updated [`chess_board_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/board/chess_board_widget.dart) so `Escape` bubbles up when no board piece selection, promotion modal, or keyboard cursor is active.

### Verified & Approved
- Added [`split_pane_multimonitor_test.dart`](file:///H:/chessmasterystudio/app/test/split_pane_multimonitor_test.dart) (`5` tests) and refreshed the two affected shell goldens ([`lesson_player_guided_demo.png`](file:///H:/chessmasterystudio/app/test/goldens/lesson_player_guided_demo.png), [`variation_tree_time_machine.png`](file:///H:/chessmasterystudio/app/test/goldens/variation_tree_time_machine.png)).
- `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`121/121` passed), `flutter build web --release` (`√ Built build\web`), Rust `cargo fmt --all -- --check` / `cargo clippy --workspace --all-targets -- -D warnings` / `cargo deny check` clean, and independent `qa-reviewer` (`bea63454`) **`APPROVED`**.


## [Stage 14.1.1] - Zero-Config Stockfish WASM for Web
### Added & Changed
- **Isolated Stockfish 19 Lite WASM Bundle:** Shipped `stockfish@19.0.2` multi-thread (`stockfish-19-lite.{js,wasm}`) and single-thread fallback (`stockfish-19-lite-single.{js,wasm}`) alongside verbatim GPL-3.0 [`Copying.txt`](file:///H:/chessmasterystudio/app/web/stockfish/Copying.txt) and SHA-256 [`NOTICE.txt`](file:///H:/chessmasterystudio/app/web/stockfish/NOTICE.txt) under `app/web/stockfish/` (strictly isolated in a WebWorker per `ADR-0002` and [`LICENSES.md`](file:///H:/chessmasterystudio/LICENSES.md)).
- **`COOP`/`COEP` Multi-Thread Detection & Single-Thread Fallback:** Added `window.chessStudioWebEngine.detectCapabilities()` in [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js), pure-Dart [`web_engine_capabilities.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/web_engine_capabilities.dart), upgraded [`stockfish_worker.js`](file:///H:/chessmasterystudio/app/web/stockfish_worker.js), and enhanced [`engine_service_web.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_service_web.dart) to auto-select multi-thread NNUE when cross-origin isolated, fall back to single-thread WASM automatically when headers are absent or pthread spawning fails, support both plain-UCI strings and worker envelopes, and expose live runtime diagnostics.
- **Zero-Config Web Auto-Connect:** Added `_autoConnectWebEngine()` and a `750ms` Web search budget in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) (keeping offline `N/A` / `Engine Unavailable` honest when blocked or disconnected) and updated [`engine_manager_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/engine/engine_manager_panel.dart).

### Verified & Approved
- Added Stockfish 19 WASM UCI parsing test in [`uci_protocol_tests.rs`](file:///H:/chessmasterystudio/crates/engine_uci/tests/uci_protocol_tests.rs) and `WebEngineWorkerPlan` unit tests in [`engine_manager_test.dart`](file:///H:/chessmasterystudio/app/test/engine_manager_test.dart).
- `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`89` active passed, `0` failed, `1` ignored deep Perft benchmark), `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`).
- `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`122/122` passed), `flutter build web --release` (`√ Built build\web`), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.



## [Stage 14.2.1] - 4-Persona AI Coach System
### Added & Changed
- **Rust Persona & Visual Arrow Engine (`analysis_core` + `studio_ffi`):** Added `CoachPersona` (`Beginner`, `Tactical`, `Strategic`, `Grandmaster`), `CoachVisualArrow`, `explain_position_with_persona`, and `build_llm_coach_prompt_for_persona` in [`coach.rs`](file:///H:/chessmasterystudio/crates/analysis_core/src/coach.rs), re-exported in [`lib.rs`](file:///H:/chessmasterystudio/crates/analysis_core/src/lib.rs), and wired through [`engine_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/engine_service.rs). Offline explanations emit only `"instructional"`, `"threat"`, and `"defense"` arrow layers and never fabricate Stockfish evaluations or `"best"`/`"candidate"`/`"alternative"` PV layers without genuine UCI lines.
- **Flutter Persona Selector & Board Visuals:** Added `CoachPersonaDto` and `CoachVisualArrowDto` in [`coach_models.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_models.dart), propagated `persona` across [`studio_bridge.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), [`studio_bridge_native.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge_native.dart), [`studio_bridge_web.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge_web.dart), [`coach_adapter.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_adapter.dart), and [`llm_coach_adapter.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/llm_coach_adapter.dart), and added the 4-persona selector (`coach_persona_selector`), `coach_persona_badge`, arrow chips, and automatic `onArrowsChanged` emission in [`coach_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart).

### Verified & Approved
- Added Rust test `four_personas_produce_distinct_grounded_advice_and_visual_arrows` in [`coach.rs`](file:///H:/chessmasterystudio/crates/analysis_core/src/coach.rs) and Flutter widget test `Subphase 14.2.1 switches across 4 Coach Personas with distinct advice and visual board arrows` in [`coach_panel_test.dart`](file:///H:/chessmasterystudio/app/test/coach_panel_test.dart).
- `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`90` active passed, `0` failed, `1` ignored deep Perft benchmark), `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), and rebuilt native `studio_ffi.dll` + `studio_ffi.wasm`.
- `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`123/123` passed), `flutter build web --release` (`√ Built build\web`), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.



## [Stage 14.2.2] - Deep-Linked Study Plans & Weakness Routing (Stage 14 Complete)
### Added & Changed
- **Single-Source Motif-to-Module Routing:** Added `LessonRecommendationTarget` and `AcademyStage.resolveForMotif` in [`learning_path_models.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/learning_path_models.dart) (`AcademyStage.forTopicTag` now delegates cleanly) mapping tactical alerts, structural observations, and Mistake DNA weaknesses directly onto built-in curriculum `moduleId`s (`t4_pins_01`, `t4_forks_and_skewers_01`, `t6_opposition_endgames_01`, etc.).
- **Coach-to-Academy Deep-Linking & Fresh-Mount Fix:** Updated `CoachPanelWidget` ([`coach_panel_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/coach/coach_panel_widget.dart)) to emit target `moduleId` via `onOpenRecommendedLesson: ValueChanged<String>?`, surface `Mistake DNA Plan` / `Study: <Title>` labels, and qualify `coach_arrow_chip_*` keys with `${arrow.layer}`; wired `_openAcademyTab(moduleId: moduleId)` in [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart) and honored `widget.requestedModuleId` during `initState()` in [`lesson_player_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart).

### Verified & Approved
- Added 3 regression and E2E routing tests (`Pin -> t4_pins_01`, `Mistake DNA endgame_opposition -> t6_opposition_endgames_01`, and catalog verification against `listBuiltinCurriculum()`) in [`academy_ux_overhaul_test.dart`](file:///H:/chessmasterystudio/app/test/academy_ux_overhaul_test.dart).
- `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`126/126` passed), `flutter build web --release` (`√ Built build\web`), `cargo fmt --all -- --check` & `cargo deny check` clean, and independent `qa-reviewer` (`bea63454`) **`APPROVED`**.



## [Stage 15.1.1] - Mastery Certification Engine
### Added & Changed
- **Rust 6-Tier Certification Core (`study_core` + `studio_ffi`):** Added [`certification.rs`](file:///H:/chessmasterystudio/crates/study_core/src/certification.rs) (`#![forbid(unsafe_code)]`) defining `Beginner`, `Intermediate`, `Advanced`, `Expert`, `Master`, and `Grandmaster` certifications (`75%..90%` accuracy thresholds, `3..0` hint caps) backed directly by `chess_core`-compiled challenges in `builtin_curriculum_modules()`, deterministic FNV-1a64 integrity digests, and sanitized SVG/Markdown certificate synthesis; exposed C-ABI & WASM endpoints in [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), and [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js).
- **Flutter Certification Console, Persistence & Export:** Extended [`curriculum_models.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/curriculum_models.dart), [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), [`studio_database.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/studio_database.dart), and [`web_store_backend.dart`](file:///H:/chessmasterystudio/app/lib/src/storage/web_store_backend.dart); created [`certification_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/certification_panel.dart) and [`certificate_exporter.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/certificate_exporter.dart) (`.svg` & print-ready `.html` downloads/saves) integrated under the `Certificates` sub-mode in [`lesson_player_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart).

### Verified & Approved
- Added 2 Rust certification tests in [`certification.rs`](file:///H:/chessmasterystudio/crates/study_core/src/certification.rs) and 3 Flutter E2E/persistence/export tests in [`certification_engine_test.dart`](file:///H:/chessmasterystudio/app/test/certification_engine_test.dart).
- `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`92` active passed, `0` failed, `1` ignored deep Perft benchmark), `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), and rebuilt native `studio_ffi.dll` + `studio_ffi.wasm`.
- `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`129/129` passed), `flutter build web --release` (`√ Built build\web`), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.



## [Stage 15.1.2] - Timed Tactical Modes (Puzzle Rush / Survival -> FSRS & Mistake DNA)
### Added & Changed
- **Rust Timed Tactical Ladder & Telemetry Ingestion (`study_core` + `studio_ffi`):** Added [`tactics_rush.rs`](file:///H:/chessmasterystudio/crates/study_core/src/tactics_rush.rs) (`#![forbid(unsafe_code)]`) implementing `Rush3m` (`180s`), `Rush5m` (`300s`), and `Survival` (`3` strikes), compiling sorted difficulty ladders from `builtin_curriculum_modules()`, grading runs, scheduling FSRS v4.5 cards, emitting `StudyTelemetryEvent` records, and recomputing Mistake DNA profiles & review queues; exposed C-ABI & WASM endpoints in [`curriculum_service.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/curriculum_service.rs), [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs), and [`wasm_bridge.js`](file:///H:/chessmasterystudio/app/web/wasm_bridge.js).
- **Flutter Timed Tactical Console & Board Integration:** Extended [`adaptive_models.dart`](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_models.dart), [`studio_bridge*.dart`](file:///H:/chessmasterystudio/app/lib/src/bridge/studio_bridge.dart), and [`adaptive_training_controller.dart`](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_training_controller.dart); created [`timed_tactical_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/adaptive/timed_tactical_panel.dart) and wired the `Puzzle Rush / Survival` sub-tab (`adaptive_tab_timed_tactics`) and live `_adaptivePresentation` chessboard routing into [`adaptive_analytics_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/adaptive/adaptive_analytics_panel.dart) and [`studio_shell.dart`](file:///H:/chessmasterystudio/app/lib/src/ui/studio_shell.dart).
- **15.1.1 Certification Polish:** Added full HTML entity escaping via `_escapeHtml` in [`certificate_exporter.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/certificate_exporter.dart), cleared active board presentation on `CertificationPanel._cancelExam()` in [`certification_panel.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/certification_panel.dart), and disposed idle practice `ExerciseSession`s when leaving `Practice & Checkpoint` in [`lesson_player_widget.dart`](file:///H:/chessmasterystudio/app/lib/src/curriculum/lesson_player_widget.dart).

### Verified & Approved
- Added 2 Rust tactical ladder/ingestion tests in [`tactics_rush.rs`](file:///H:/chessmasterystudio/crates/study_core/src/tactics_rush.rs) and 3 Flutter E2E/FSRS integration tests in [`timed_tactical_modes_test.dart`](file:///H:/chessmasterystudio/app/test/timed_tactical_modes_test.dart).
- `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace` (`94` active passed, `0` failed, `1` ignored deep Perft benchmark), `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), and rebuilt native `studio_ffi.dll` + `studio_ffi.wasm`.
- `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`132/132` passed), `flutter build web --release` (`√ Built build\web`), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.


## [Stage 15 / Subphase 15.2.1] — Video Studio & Theme Debt Closure (Complete)
### Added & Changed
- **Video CPU Rasterizer 4-Style Parity ([video_cpu_rasterizer.dart](file:///H:/chessmasterystudio/app/lib/src/video/video_cpu_rasterizer.dart)):** Replaced the `minimalGeometric: bool` fork in `_drawPiece` with an exhaustive `switch (pieceStyle)` over all 4 `VectorPieceStyle` variants, factored `_drawClassicStauntonPiece`, implemented `_drawModernNeoPiece` chamfered geometric silhouettes, and added `_drawTournamentClubAccents` weighted pedestal rings and crest medallions matching [vector_piece_painter.dart](file:///H:/chessmasterystudio/app/lib/src/board/vector_piece_painter.dart).
- **Lossless Theme Override Serialization ([board_theme.dart](file:///H:/chessmasterystudio/app/lib/src/board/board_theme.dart)):** Updated `BoardThemeRegistry.toOverrideMap` and `fromOverrideMap` to explicitly serialize and restore `'texture'` (`BoardSurfaceTexture`) and `'is_high_contrast'` (`bool`) with safe `base` defaults.

### Verified & Approved
- Added lossless `texture`/`isHighContrast` round-trip test in [theme_persistence_test.dart](file:///H:/chessmasterystudio/app/test/theme_persistence_test.dart) and 4-style pixel parity test in [video_frame_rasterizer_test.dart](file:///H:/chessmasterystudio/app/test/video_frame_rasterizer_test.dart).
- `cargo fmt --all -- --check` (exit `0`), `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`134/134` passed), `flutter build web --release` (`√ Built build\web`), and independent `qa-reviewer` (`bea63454`) **`APPROVED`**.

## [Stage 16 / Subphase 16.1.1] — Antigravity IDE Multi-Agent Workspace Setup (Complete)
### Added & Changed
- **Multi-Agent Workspace Manifest & Contract ([workspace.json](file:///H:/chessmasterystudio/.antigravity/workspace.json), [engineering-contract.md](file:///H:/chessmasterystudio/.antigravity/contracts/engineering-contract.md)):** Defined the 11 specialist studio roles (`product-architect`, `chess-engine`, `learning-experience`, `ux-ui`, `frontend`, `backend`, `devops`, `qa`, `security`, `performance`, `release-management`), owned directories, legacy `.agents/agents/` aliases, and review pairings.
- **Specialist Profiles, Skills & Workflows:** Added 11 agent specifications in `.antigravity/agents/`, 4 domain skills in `.antigravity/skills/` registered natively via [skills.json](file:///H:/chessmasterystudio/.agents/skills.json), 3 orchestration workflows in `.antigravity/workflows/`, and cross-references in [AGENTS.md](file:///H:/chessmasterystudio/AGENTS.md) and [AGENT_GUIDELINES.md](file:///H:/chessmasterystudio/AGENT_GUIDELINES.md).

### Verified & Approved
- Added schema and on-disk path validation test in [antigravity_workspace_config_test.dart](file:///H:/chessmasterystudio/app/test/antigravity_workspace_config_test.dart).
- `cargo fmt --all -- --check` (exit `0`), `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`135/135` passed), `flutter build web --release` (`√ Built build\web`), and independent `qa-reviewer` (`bea63454`) **`APPROVED`**.

## [Stage 17 / Subphase 17.1.1] — GitHub Actions Manual Platform Matrix (Complete)
### Added & Changed
- **Manual Multi-Platform Dispatch & Metadata ([ci.yml](file:///H:/chessmasterystudio/.github/workflows/ci.yml), [release.yml](file:///H:/chessmasterystudio/.github/workflows/release.yml)):** Enabled `workflow_dispatch` builds for `all` or any single target (`windows`, `linux`, `macos`, `android`, `ios`, `web`) with `build_mode`, `arch`, `version_override`, and `generate_changelog`; added `prepare-release-metadata` emitting `BUILD_VERSION.json` and `CHANGELOG_GENERATED.md`, wired `--build-name`/`--build-number` across all targets, separated Web release archives from `chess-mastery-studio-web-site-*`, and enforced `permissions: contents: read` + `env:` script-injection hardening.
- **Windows Installer & Docs ([chess_mastery_studio.iss](file:///H:/chessmasterystudio/packaging/windows/chess_mastery_studio.iss), [BUILD_AND_RELEASE.md](file:///H:/chessmasterystudio/BUILD_AND_RELEASE.md)):** Added checked-in Inno Setup installer definition alongside portable Windows ZIP + SHA-256 outputs and synchronized CI/release documentation.

### Verified & Approved
- Added YAML/matrix/permissions validation test in [github_workflows_validation_test.dart](file:///H:/chessmasterystudio/app/test/github_workflows_validation_test.dart).
- `cargo fmt --all -- --check` (exit `0`), `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`136/136` passed), `flutter build web --release` (`√ Built build\web`), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.

## [v0.2.0 / Stage 17 / Subphase 17.1.2] — `v0.2.0` Release Provenance & Full Sign-Off (Complete)
### Added & Changed
- **Version Synchronization & Build Guide ([Cargo.toml](file:///H:/chessmasterystudio/Cargo.toml), [lib.rs](file:///H:/chessmasterystudio/crates/chess_core/src/lib.rs), [pubspec.yaml](file:///H:/chessmasterystudio/app/pubspec.yaml), [BUILD_AND_RELEASE.md](file:///H:/chessmasterystudio/BUILD_AND_RELEASE.md)):** Updated studio manifests and contract metadata cleanly to `0.2.0` (`0.2.0+2`, `0.2.0-stage17`).
- **Cryptographic Provenance & Checksums ([SHA256SUMS.txt](file:///H:/chessmasterystudio/SHA256SUMS.txt), [RELEASE_PROVENANCE_v0.2.0.md](file:///H:/chessmasterystudio/docs/release/RELEASE_PROVENANCE_v0.2.0.md)):** Rebuilt fresh native DLL/staticlib, `wasm32` `studio_ffi.wasm`, and `v0.2.0+2` Web/PWA distribution bundle (`42` files), generating verified SHA-256 checksum manifests (`SHA256_MISMATCHES=0`) and honest six-platform provenance documentation.

### Verified & Signed Off
- **Rust & Perft:** `cargo fmt --all -- --check` (exit `0`), `cargo clippy --workspace --all-targets -- -D warnings` (exit `0`), `cargo test --workspace` (`94` active passed, `0` failed, `1` ignored Perft), and `cargo test -p chess_core --release -- --ignored perft` (`ok` in `33.71s`).
- **Security & Licensing:** `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), `cargo audit` (`0` vulnerabilities across `16` crate dependencies), `0` GPL/AGPL dependencies in binaries, Stockfish strictly isolated per `ADR-0002`.
- **Flutter E2E, Accessibility, Performance & Web Runtime:** `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (`136/136` passed), `flutter build web --release --build-name=0.2.0 --build-number=2`, HTTP `200` serving verified on `http://127.0.0.1:8765`, Node WASM `studio_ffi.wasm` execution verified (`134` exports / `68` `studio_wasm_*`), and independent `security-licensing-auditor` (`5a5f4b9c`) + `qa-reviewer` (`bea63454`) **`APPROVED`**.

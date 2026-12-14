# Stage 11 → Subphase `11.1.1` Security, Fuzzing, GPL & Coverage Certification Report

**Scope:** Final Stage 1–10 Adversarial Fuzzing, Dependency/GPL Audit & ≥95% Coverage Certification  
**Date:** 2026-12-03  
**Verdicts:** **`PASS / APPROVED`** (`security-licensing-auditor` `APPROVED`, `pawn-movement-verifier` `PASS / APPROVED`, `qa-reviewer` `PASS / APPROVED`)

---

## 1. Authoritative Chess Core (`crates/chess_core`) ≥95% Coverage & Perft Gate

### Clean Single-Crate `cargo llvm-cov -p chess_core --summary-only`
| Metric | Total | Missed | Coverage | Gate (≥95%) |
|--------|------:|-------:|---------:|:-----------:|
| **Lines** | 3,417 | 84 | **97.54%** | **PASS** |
| **Functions** | 235 | 5 | **97.87%** | **PASS** |
| **Regions** | 5,374 | 234 | **95.65%** | **PASS** |

*(Independently cross-verified by `pawn-movement-verifier` at `97.66%` Lines, `98.30%` Functions, `95.78%` Regions.)*

### Release Perft & Workspace Suite
- **Deep Perft (`cargo test -p chess_core --release -- --ignored perft`):** `perft_deep_release_benchmarks ... ok` (`33.81s` clean run; `64.12s` independent `pawn-movement-verifier` re-verification).
- **Formatting & Clippy:** `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo clippy -p studio_ffi -p study_core --target wasm32-unknown-unknown -- -D warnings`, and `cargo check --workspace --target wasm32-unknown-unknown` all exited `0` with **0** warnings.
- **Rust Workspace Tests (`cargo test --workspace`):** **82 active tests passed**, `0` failed, `1` ignored deep Perft benchmark (`analysis_core` `9`, `chess_core` `45` active + `1` deep Perft, `engine_uci` `9`, `studio_ffi` `6`, `study_core` `13`).
- **Workspace Coverage (`cargo llvm-cov --workspace --summary-only`):** `81.78%` Lines (`14,275` total, `2,601` missed), `80.23%` Regions (`20,590` total, `4,070` missed), including `study_core/src/video.rs` at `95.63%` lines / `96.09%` regions and `study_core/src/master_games_catalog.rs` at `100.00%`. *(WASM linear-memory shims `studio_wasm_*` inside `crates/studio_ffi/src/ffi_exports.rs` are excluded from native host instrumentation.)*

---

## 2. Adversarial Security & Stage 6–10 C-ABI Fuzz Verification

Added [`ffi_exports_stage6_to_10_c_abi_roundtrips_and_adversarial_fuzz`](file:///H:/chessmasterystudio/crates/studio_ffi/src/lib.rs#L962-L1150) alongside existing `chess_core` and `engine_uci` fuzz suites:

| Trust Boundary | Test / Control | Verified Result |
|----------------|----------------|-----------------|
| **Untrusted PGN / FEN** | [`untrusted_pgn_and_fen_adversarial_corpus_fuzz_never_panics`](file:///H:/chessmasterystudio/crates/chess_core/tests/pgn_draw_tests.rs#L452-L528) | Enforces 2 MB PGN limit, 32 RAV nesting cap, 2,000 branch plies, stray-`}` guard, and 0 panics across 2,000 mutated PGNs + 500 FENs. |
| **Stage 6–10 C-ABI & Fuzz** | [`ffi_exports_stage6_to_10_c_abi_roundtrips_and_adversarial_fuzz`](file:///H:/chessmasterystudio/crates/studio_ffi/src/lib.rs#L962-L1150) | Enforces `usize::MAX` length guards (`InvalidUtf8`), null-pointer bounds (`InvalidUtf8`), Video FPS rejection (`fps=120`) + duration clamping (`ms_per_ply`/`outro_ms`), Opponent Prep & GM Classics filtering, Stage 10 `onboarding_*`/`video_defaults_json` sync LWW roundtrips, and 300 deterministic mutated inputs across `studio_ffi_parse_pgn`, `studio_ffi_build_video_render_plan`, `studio_ffi_analyze_opponent_pgn`, and `studio_ffi_validate_position`. |
| **UCI Process / Stockfish** | [`adversarial_uci_lines_and_invalid_binary_paths_fail_safely`](file:///H:/chessmasterystudio/crates/engine_uci/tests/uci_protocol_tests.rs) & [`process.rs`](file:///H:/chessmasterystudio/crates/engine_uci/src/process.rs#L455-L485) | Spawns Stockfish strictly out-of-process via `Command::new` (`iOS` blocked), enforces 256 MiB SHA-256 binary cap, rejects `\r`/`\n` FEN injection, and uses [stockfish_worker.js](file:///H:/chessmasterystudio/app/web/stockfish_worker.js) on Web. |
| **FFI `unsafe` Isolation & Panic Hygiene** | Crate-wide scan | `#![forbid(unsafe_code)]` enforced on `chess_core`, `analysis_core`, `engine_uci`, `study_core`, and `studio_ffi` safe modules (`unsafe` confined solely to [`ffi_exports.rs`](file:///H:/chessmasterystudio/crates/studio_ffi/src/ffi_exports.rs)); **0** `.unwrap()` / `.expect()` calls in non-test production Rust code. |
| **Secret & Keystore Hygiene** | `git ls-files` + `git grep` | **0** `.jks`, `.keystore`, `.p12`, `.pem`, `.key`, or `.env` files tracked; **0** API key or private key literals in repository history/HEAD. |

---

## 3. Supply Chain & Full GPL/AGPL Contagion Audit

- **Policy ([deny.toml](file:///H:/chessmasterystudio/deny.toml), [LICENSES.md](file:///H:/chessmasterystudio/LICENSES.md)):**
  - `cargo deny check`: `advisories ok, bans ok, licenses ok, sources ok`.
  - `cargo audit`: `1,597` RustSec advisories loaded across `16` crates in [`Cargo.lock`](file:///H:/chessmasterystudio/Cargo.lock) → **0 vulnerabilities**.
  - Manifest & lockfile scan across [`Cargo.toml`](file:///H:/chessmasterystudio/Cargo.toml), [`Cargo.lock`](file:///H:/chessmasterystudio/Cargo.lock), [`app/pubspec.yaml`](file:///H:/chessmasterystudio/app/pubspec.yaml), [`app/pubspec.lock`](file:///H:/chessmasterystudio/app/pubspec.lock), and `crates/*/Cargo.toml`: **0** matches for `shakmaty`, `chessground`, `python-chess`, `dartchess`, `libx264`, `x264`, `x265`, or `ffmpeg`.
  - **Flutter / Dart (`59` configured packages in `app/.dart_tool/package_config.json`):** Zero GPL/AGPL dependencies.
  - **Video Studio Isolation (`ADR-0008`):** [`video_encoder.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_encoder.dart) + [`video_mp4_writer.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_mp4_writer.dart) + [`video_file_sink_native.dart`](file:///H:/chessmasterystudio/app/lib/src/video/video_file_sink_native.dart) contain zero GPL codec links and zero `Process.run`/`Process.start` calls.

---

## 4. Flutter Static Analysis, Test Suite, LCOV & Honesty Checks

- **`flutter analyze`:** `No issues found!`
- **`flutter test -j 1 --coverage --reporter compact`:** **102/102 tests passed** (`All tests passed!`).
- **Flutter LCOV (`app/coverage/lcov.info`):** **14,453 / 16,434 lines hit (`87.95%`) across `84` files** (including `game_session_controller.dart` `100.00%`, `video_mp4_writer.dart` `98.95%`, `video_frame_rasterizer.dart` `98.63%`, `adaptive_training_controller.dart` `95.14%`, `chess_board_widget.dart` `93.09%`, `video_encoder.dart` `91.23%`, and `studio_database.dart` `89.00%`).
- **`flutter build web --release`:** `√ Built build\web`.
- **Correctness & Honesty:** Zero FIDE rule duplication in `app/lib/`, explicit `"instructional_illustration"` tagging on heuristic study overlays, and honest `"Engine Unavailable"` / `"encoder_unavailable"` reporting when runtime backends are absent.

---

## 5. Independent Specialist Sign-Offs

- **`security-licensing-auditor` (`5e43cd3b`):** **APPROVED**
- **`pawn-movement-verifier` (`ee1c3768`):** **PASS / APPROVED**
- **`qa-reviewer` (`5a9188bd`):** **PASS / APPROVED**

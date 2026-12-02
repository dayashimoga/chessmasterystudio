# Stage 12 → Subphase 12.2 Security, Fuzzing & Dependency/GPL License Audit Report

**Date:** 2026-12-02  
**Verdict:** **PASS / APPROVED** (`security-licensing-auditor` + `qa-reviewer`)

---

## 1. Critical Finding Uncovered & Fixed During Adversarial PGN Fuzzing

- **Finding:** While running a new 2,000-case deterministic untrusted PGN fuzzer (`untrusted_pgn_and_fen_adversarial_corpus_fuzz_never_panics`), an unmatched closing brace (`"}"`) triggered an infinite `Word("")` tokenization loop in `crates/chess_core/src/pgn.rs::tokenize_movetext`, allocating up to 12 GB and crashing with OOM (`0xc0000409`).
- **Fix Applied (`crates/chess_core/src/pgn.rs`):**
  1. Added explicit handling of `b'}'` outside `{...}` comments returning `Err(StudioError::InvalidPgn { message: "unexpected '}' outside comment in PGN movetext", ... })`.
  2. Added an unconditional loop-progress invariant guard (`if i == start { return Err(...); }`) immediately after the word-scanning loop so no delimiter can stall index advancement.
- **Post-Fix Regression & Coverage Proof:**
  - `cargo test -p chess_core --test pgn_draw_tests`: all `6` tests pass in `< 1s`, including stray brace cases (`"}"`, `"1. e4 } e5"`, `"1. e4 {ok} }"`) and 2,000 mutated PGNs + 500 FEN fuzz inputs.
  - `cargo llvm-cov clean --workspace; cargo llvm-cov -p chess_core --summary-only`: **97.22% Lines** (`3,421`, `95` missed), **97.02% Functions** (`235`, `7` missed), **95.35% Regions** (`5,371`, `250` missed); `pgn.rs` at **98.18% lines / 100.00% functions / 96.40% regions**.
  - `cargo test -p chess_core --release -- --ignored perft`: passed cleanly (`29.13s`).
  - Rebuilt both native `target/release/studio_ffi.dll` and WASM `app/assets/wasm/studio_ffi.wasm` cleanly after the fix.

---

## 2. Adversarial Security Suites Across Trust Boundaries

| Boundary | Test / Control | Verified Behavior |
|----------|----------------|-------------------|
| **Untrusted PGN / FEN** | `untrusted_pgn_and_fen_adversarial_corpus_fuzz_never_panics` | Enforces 2 MB PGN limit, 32 RAV nesting cap, 2,000 branch plies, and zero-panic handling across 2,000 mutated PGNs & 500 FENs. |
| **UCI Process / Stockfish** | `adversarial_uci_lines_and_invalid_binary_paths_fail_safely` | `validate_binary_path` rejects empty/missing/directory paths; rejects `\r`/`\n` FEN command injection; spawns via `Command::new` directly (zero `sh -c`/`cmd /c`); excludes subprocess execution on iOS (`UnsupportedPlatform`). |
| **C-ABI & Sync Engine** | `ffi_exports_reject_null_invalid_utf8_tampered_sync_and_http_sync_urls` | Null pointers with non-zero length and invalid UTF-8 slices return `InvalidUtf8`; `studio_ffi_free_cstring(null)` is a safe no-op; plain remote `http://` sync URLs and tampered FNV-1a bundle checksums are rejected. |
| **Secret / Keystore Hygiene** | Repo `git ls-files` + regex scan | Zero `.env`/`.jks`/`.keystore`/`.pem`/`.p12`/`.key` secrets and zero API key/private-key literals tracked in Git. |

---

## 3. Supply Chain & Full GPL/AGPL Dependency Audit

- **Policy Configuration ([deny.toml](file:///H:/chessmasterystudio/deny.toml)):** Enforces RustSec advisory checks, SPDX allowlist (`MIT`, `Apache-2.0`, `BSD-2-Clause`, `BSD-3-Clause`, `ISC`, `Unlicense`, `Zlib`, `Unicode-3.0`), wildcard crates.io version bans, explicit `shakmaty` ban, and crates.io-only sources; all 5 workspace crate manifests enforce `publish = false`.
- **Rust (`Cargo.lock` — 16 crates):** `cargo deny check` -> `advisories ok, bans ok, licenses ok, sources ok`; `cargo audit` -> `1,596` advisories checked, **0 vulnerabilities** (`MIT OR Apache-2.0`, `MIT`, `Unlicense OR MIT` [`memchr`], `(MIT OR Apache-2.0) AND Unicode-3.0` [`unicode-ident`]).
- **Flutter / Dart (`app/.dart_tool/package_config.json` — 58 packages):** Zero GPL/AGPL pub package dependencies; all direct/transitive pub packages are MIT / BSD-3-Clause / Apache-2.0 (`flutter`/`sky_engine` carries Flutter SDK's standard Google notices directory). Stockfish (GPL-3.0) remains isolated behind external OS subprocess / WebWorker boundaries and excluded from iOS builds.
- **CI Integration ([ci.yml](file:///H:/chessmasterystudio/.github/workflows/ci.yml)):** Added `security-license-audit` job running `cargo-deny-action@v2`, `rustsec/audit-check@v2`, and manifest/lockfile grep blocking `shakmaty|chessground|python-chess|dartchess`.

---

## 4. Independent Sign-Offs

- **Security & Licensing Auditor (`security-licensing-auditor`):** `PASS / APPROVED`
- **Independent QA Reviewer (`qa-reviewer`):** `PASS / APPROVED`

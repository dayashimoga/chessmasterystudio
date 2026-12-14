# Release Provenance & Checksum Manifest (`v0.2.0`)

**Generated:** 2026-12-14  
**Version:** `0.2.0+2` (`Cargo.toml` `0.2.0`, `app/pubspec.yaml` `0.2.0+2`, `crates/chess_core` contract `0.2.0-stage17`)  
**Project Status:** Stages `0–17` Complete (`Subphase 17.1.2` Final Sign-Off)

---

## 1. Locally Built & Verified Release Artifacts (Windows Host)

| Artifact | Path | Bytes | SHA-256 |
|----------|------|------:|---------|
| **Native Rust Core DLL** | `target/release/studio_ffi.dll` | 4,490,240 | `ec61943a392ab37f065dcee88dda229a0730410e13188d2ce36fe1385656f0f3` |
| **Native Rust Staticlib** | `target/release/libstudio_ffi.a` | 31,866,834 | `b044329a1a4501c026b4f9be744f2cfae6fb176e01b56fd5290408d64043ff19` |
| **Rust WASM Core** | [`app/assets/wasm/studio_ffi.wasm`](../../app/assets/wasm/studio_ffi.wasm) | 2,672,551 | `017030e9470f68cb5b42c8842c701fb6da9973e55627cab75b7788b29b0ac9b4` |
| **Stockfish 19 Lite Single WASM** | [`app/web/stockfish/stockfish-19-lite-single.wasm`](../../app/web/stockfish/stockfish-19-lite-single.wasm) | 1,845,971 | `ee4f115bdb2d32cadf96cada104a05b5ec257d7ad6f57582190b49bc71f096de` |
| **Stockfish 19 Lite Multi WASM** | [`app/web/stockfish/stockfish-19-lite.wasm`](../../app/web/stockfish/stockfish-19-lite.wasm) | — | `ddf06cdaf0b8e35c11b40530e44db96c2a99c9029c8d621dd9fca97e4872770c` |
| **Repository Manifest Digest** | [`SHA256SUMS.txt`](../../SHA256SUMS.txt) (`9` tracked assets) | — | `0` mismatches verified locally |
| **Flutter Web/PWA Bundle** | `app/build/web/` (`42` release files + `app/build/web/SHA256SUMS.txt`) | — | `42/42` matched, `0` mismatches |

### Local Real-Artifact Smoke Checks
- **Packaged Web/PWA HTTP Bundle & Checksums (`http://127.0.0.1:8765`):**
  - Verified `/`, `/flutter_bootstrap.js` (`9,740` B), `/main.dart.js` (`3,475,725` B), `/wasm_bridge.js` (`17,430` B), `/stockfish_worker.js` (`2,938` B), `/manifest.json` (`971` B), `/stockfish/Copying.txt` (`35,821` B), `/stockfish/NOTICE.txt` (`1,258` B), `/stockfish/stockfish-19-lite-single.wasm` (`1,845,971` B), and `/assets/assets/wasm/studio_ffi.wasm` (`2,672,551` B) all return HTTP `200`, plus `42/42` `app/build/web/SHA256SUMS.txt` and `9/9` root `SHA256SUMS.txt` entries matched (`SHA256_MISMATCHES=0`).
- **Direct Packaged WASM Binary Execution (`node` v25.8.2 against `app/build/web/assets/assets/wasm/studio_ffi.wasm`):**
  - Loaded `134` exported WASM functions (`68` `studio_wasm_*` C-FFI entrypoints) cleanly and verified `studio_wasm_create_session` (`20` initial legal moves), `studio_wasm_apply_move` (`1. e4`, `san: "e4"`), `studio_wasm_get_certification_overview` (`6` mastery tiers, `27` curriculum modules), `studio_wasm_get_timed_tactical_ladder` (`47` rush challenges), and `studio_wasm_destroy_session` (`ok: true`).
- **Native Rust DLL Verification (`target/release/studio_ffi.dll`):**
  - Exercised directly via `flutter test -j 1 --reporter compact` (`136/136` passed) spanning C-ABI transactions, desktop/tablet/mobile layout & split-pane ergonomics, accessibility/WCAG theme contrast & persistence, 4-persona AI coach & motif routing, certification & timed tactical modes, frame-budget profiling, 4-style MP4 rasterization parity, `.antigravity/` config integrity, and GitHub Actions workflow validation.
- **Honest Host Build Boundaries:**
  - This Windows host compiles and verifies Rust native (`studio_ffi.dll`, `libstudio_ffi.a`), `wasm32` (`studio_ffi.wasm`), and `flutter build web --release` locally. Android SDK NDK, Linux GTK toolchain, and Apple macOS/iOS toolchains run via GitHub-hosted runners defined in [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml) and [`.github/workflows/release.yml`](../../.github/workflows/release.yml).
  - Unsigned macOS/iOS artifacts (when Apple Developer signing secrets are absent) are explicitly labeled `UNSIGNED` and exclude GPLv3 Stockfish subprocesses per `ADR-0002`.

---

## 2. Six-Platform CI/CD & Provenance Matrix Status

1. **Web / PWA (`ubuntu-latest`):** Locally built (`flutter build web --release --build-name=0.2.0 --build-number=2`), HTTP/SHA-256 verified (`42/42` files, `0` mismatches), WASM binary runtime smoke-tested (`134` exports / `68` `studio_wasm_*`), and automated in `ci.yml` (`build-web` + `chess-mastery-studio-web-site-*`).
2. **Windows x64 (`windows-latest`):** Rust `studio_ffi.dll` (`4,490,240` B) built and FFI-verified locally; automated portable `.zip`, [`packaging/windows/chess_mastery_studio.iss`](../../packaging/windows/chess_mastery_studio.iss) Inno Setup installer (when `ISCC.exe` is present), and `SHA256SUMS.txt` in `ci.yml` (`build-windows`).
3. **Android (`ubuntu-latest`):** Automated `cargo-ndk` JNI builds (`arm64-v8a`, `armeabi-v7a`, `x86_64` filtered by `inputs.arch`), out-of-process Stockfish `sf_17.1` + GPL `STOCKFISH_GPL3_COPYING.txt` / `STOCKFISH_SOURCE_OFFER.txt`, versioned `.apk`/`.aab`, and `SHA256SUMS.txt` in `ci.yml` (`build-android`).
4. **Linux x64 (`ubuntu-latest`):** Automated `libstudio_ffi.so` bundling, `.tar.gz`, and `SHA256SUMS.txt` in `ci.yml` (`build-linux`).
5. **macOS (`macos-latest`):** Architecture-aware (`auto`, `x64`, `arm64`) `libstudio_ffi.dylib` bundling into `Contents/Frameworks/`, `.app.zip`, and `SHA256SUMS.txt` in `ci.yml` (`build-macos`).
6. **iOS Unsigned (`macos-latest`):** `aarch64-apple-ios` staticlib (`no Stockfish subprocess per ADR-0002`), `--no-codesign`, explicitly labeled `UNSIGNED` `.app.zip`, and `SHA256SUMS.txt` in `ci.yml` (`build-ios-unsigned`).
7. **GitHub Tag Release & SLSA Provenance:** Automated via `release.yml` (`v*.*.*` tags or manual dispatch -> `ci.yml` gate + `RELEASE_NOTES.md` + consolidated `SHA256SUMS.txt` + `actions/attest-build-provenance@v2` + Draft Release).

---

## 3. Full E2E, Accessibility, Performance & Security Sign-Off Summary (`v0.2.0`)

- **Rust Workspace (`cargo fmt`, `clippy -D warnings`, `cargo test --workspace`, Perft):**
  - `94` active unit/integration tests passed (`analysis_core`: `16`, `chess_core`: `45`, `engine_uci`: `10`, `studio_ffi`: `6`, `study_core`: `17`), `0` failed, `0` Clippy warnings (`#![forbid(unsafe_code)]` in core crates).
  - Release Perft benchmark (`cargo test -p chess_core --release -- --ignored perft`): **`perft_deep_release_benchmarks ... ok`** in `33.71s`.
- **Flutter E2E, Accessibility, Performance & Regression Suite (`flutter analyze` + `flutter test -j 1 --reporter compact`):**
  - Static analysis: **`No issues found!`**
  - Full test suite: **`136/136` passed** (`0` failed), explicitly covering:
    - E2E gameplay, coach personas, deep-linked study routing, certifications, timed tactics, Master Games, Opening Repertoire, Post-Game Review, Blindfold/Memory Labs, and Video Studio CPU/FFI pipelines.
    - Accessibility & visual clarity: `accessibility_theme_studio_test.dart`, `theme_persistence_test.dart`, `academy_ux_overhaul_test.dart` (`1280x720`, `1920x1080`, `768x1024`, `360x800`), `split_pane_multimonitor_test.dart`, `mobile_workspace_test.dart`.
    - Performance budgets: `performance_frame_budget_test.dart`, `video_frame_rasterizer_test.dart`.
    - Config & CI governance: `antigravity_workspace_config_test.dart`, `github_workflows_validation_test.dart`.
- **Security & GPL Compliance (`cargo deny check`, `cargo audit`, Stockfish Boundary):**
  - `cargo deny check`: **`advisories ok, bans ok, licenses ok, sources ok`** (`3` pre-existing allowed `yanked` warnings on `serde`/`serde_core`/`serde_derive` `1.0.229`).
  - `cargo audit`: **`0` vulnerabilities** across `16` crate dependencies (`3` allowed `yanked` warnings on `serde*` `1.0.229`).
  - Zero GPL/AGPL crates or Dart packages in `Cargo.lock` or `app/pubspec.yaml` (`ADR-0002`); Stockfish (`GPL-3.0`) strictly isolated out-of-process / in WebWorker (`app/web/stockfish/` with `Copying.txt` + `NOTICE.txt`) and omitted from iOS.

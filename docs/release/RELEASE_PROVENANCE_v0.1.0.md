# Release Provenance & Checksum Manifest (`v0.1.0`)

**Generated:** 2026-12-03  
**Project Status:** All Stages 0–11 Complete (`Subphase 11.2.1`)

---

## 1. Locally Built & Verified Release Artifacts (Windows Host)

| Artifact | Path | Bytes | SHA-256 |
|----------|------|------:|---------|
| **Native Rust Core DLL** | `target/release/studio_ffi.dll` | 4,100,096 | `25fab116be65905b1e0569824e76cb72e26c08d8e6af4c0515844ab8ef04698f` |
| **Native Rust Staticlib** | `target/release/libstudio_ffi.a` | 30,753,954 | `b099dd676e14687a83bb1ffc4c4baea7c4fe6732ffeb6e292b4ebaf4468c6b6e` |
| **Rust WASM Core** | `app/assets/wasm/studio_ffi.wasm` | 2,401,501 | `e424a5b0ff6aa2e55d77abc5cacd579608903060085203b39bccca4dede8f09d` |
| **Flutter Web/PWA Bundle** | `app/build/web/` (`36` release files + `SHA256SUMS.txt`) | — | See `app/build/web/SHA256SUMS.txt` (`36` matched, `0` mismatches) |

### Local Real-Artifact Smoke Checks
- **Packaged Web/PWA HTTP Bundle & SHA-256 Verification (`http://127.0.0.1:8765`):** Verified `/`, `/flutter_bootstrap.js` (`9,740` B), `/main.dart.js` (`3,282,849` B), `/wasm_bridge.js` (`13,360` B), `/stockfish_worker.js` (`1,829` B), `/manifest.json` (`971` B), and `/assets/assets/wasm/studio_ffi.wasm` (`2,401,501` B, `application/wasm`, magic `00 61 73 6D`) all return HTTP `200`, plus `36/36` files verified against `app/build/web/SHA256SUMS.txt`.
- **Direct Packaged WASM Binary Execution (`node` against `app/build/web/assets/assets/wasm/studio_ffi.wasm`):** Loaded all `123` WASM exports cleanly and executed `studio_wasm_create_session` (`epoch: 0`, `20` legal moves), `studio_wasm_apply_move` (`1. e4`, `epoch: 1`), `studio_wasm_build_video_render_plan` (`7` plies, `282` frames), and `studio_wasm_destroy_session` (`ok: true`).
- **Native Rust DLL Verification (`target/release/studio_ffi.dll`):** Exercised directly via `flutter test -j 1` (`102/102` tests) across C-ABI FFI session transactions, X-Ray analysis, GM Studio, Video frame planning, FSRS scheduling, SQLite `v1→v2` sync, and warm FFI latency profiling.
- **Honest Host Limitations:** Chrome `DevToolsActivePort` remote debugging was not active in the user's browser profile during this session (preventing Chrome DevTools MCP UI attachment against `:8765`), and `flutter doctor -v` shows Visual Studio C++ workload and Android SDK `cmdline-tools`/NDK are not installed on this Windows host. Therefore Windows `.exe`, Android `.apk`/`.aab`, Linux, macOS, and iOS `UNSIGNED` artifact compilation/smoke packaging remain automated via GitHub-hosted CI runners in [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml) and [`.github/workflows/release.yml`](../../.github/workflows/release.yml).

---

## 2. Six-Platform CI/CD & Provenance Matrix Status

1. **Web / PWA (`ubuntu-latest`):** Locally built (`flutter build web --release`), HTTP/SHA-256 verified (`36/36` files), WASM binary runtime smoke-tested (`123` exports), and automated in `.github/workflows/ci.yml` (`build-web`).
2. **Windows x64 (`windows-latest`):** Rust release `studio_ffi.dll` (`4,100,096` B) built and FFI-verified locally; full Flutter desktop runner `.exe` + bundled `studio_ffi.dll` + `windows-sha256.txt` configured in `.github/workflows/ci.yml` (`build-windows`).
3. **Android (`ubuntu-latest`):** Automated `cargo-ndk` (`arm64-v8a`, `armeabi-v7a`, `x86_64`) `libstudio_ffi.so` + standalone GPLv3 `libstockfish.so` + copying/source notices + `flutter build apk --release` + `flutter build appbundle --release` + `SHA256SUMS.txt` configured in `.github/workflows/ci.yml` (`build-android`).
4. **Linux x64 (`ubuntu-latest`):** Automated `libstudio_ffi.so` bundling + `flutter build linux --release` + `.tar.gz` + `SHA256SUMS.txt` in `.github/workflows/ci.yml` (`build-linux`).
5. **macOS (`macos-latest`):** Automated `libstudio_ffi.dylib` bundling into `Contents/Frameworks/` + `flutter build macos --release` + `.app.zip` + `SHA256SUMS.txt` in `.github/workflows/ci.yml` (`build-macos`).
6. **iOS Unsigned (`macos-latest`):** Automated `aarch64-apple-ios` staticlib + `flutter build ios --release --no-codesign` explicitly labeled `UNSIGNED` (`NO Stockfish subprocess` per `ADR-0002`) in `.github/workflows/ci.yml` (`build-ios-unsigned`).
7. **GitHub Tag Release & SLSA Provenance:** Automated via `.github/workflows/release.yml` (`v*.*.*` tags → `ci.yml` gate + consolidated `SHA256SUMS.txt` + `actions/attest-build-provenance@v2` + Draft Release).

---

## 3. Quality, Coverage & Security Gate Summary (`Subphase 11.1.1`)

- **Rust Workspace:** `82` active tests passed, `0` failed, `1` deep Perft benchmark (`cargo test -p chess_core --release -- --ignored perft` passed in `33.81s`), `0` Clippy warnings (native & `wasm32`).
- **`chess_core` Coverage (`cargo llvm-cov -p chess_core --summary-only`):** **97.54% Lines** (`3,417`, `84` missed), **97.87% Functions** (`235`, `5` missed), **95.65% Regions** (`5,374`, `234` missed); workspace **81.78% Lines** (`14,275`, `2,601` missed).
- **Supply Chain & GPL Compliance:** `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), `cargo audit` (`0` advisories across `16` crates), `59` configured Dart packages with `0` GPL/AGPL dependencies, `0` tracked secrets/keystores.
- **Flutter Static Analysis, Test Suite & LCOV:** `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter compact` (**102/102 passed**, including golden snapshots, Video Studio UI/encoder, Onboarding Wizard, and SQLite `v1→v2` migration/LWW sync), Flutter LCOV **87.95%** (`14,453 / 16,434` lines).

# Release Provenance & Checksum Manifest (`v0.1.0`)

**Generated:** 2026-12-02  
**Project Status:** All Stages 0–12 Complete (`Subphase 12.3`)

---

## 1. Locally Verified Release Artifacts (Windows Host)

| Artifact | Path | Bytes | SHA-256 |
|----------|------|------:|---------|
| **Native Rust Core DLL** | `target/release/studio_ffi.dll` | 3,616,768 | `9fa8f682cde3669af18ce818b9c199483cb63230b5b6d33b53cd24ab68fcc1df` |
| **Native Rust Staticlib** | `target/release/libstudio_ffi.a` | 29,415,146 | `73e92086a8f872d77cc04732422741ef23a452533f09009de12ea09476d4c93c` |
| **Rust WASM Core** | `app/assets/wasm/studio_ffi.wasm` | 2,116,720 | `3eb49ab186fb752156b69edffdd85b29604c44020e887450d9e2800c06ae0466` |
| **Flutter Web/PWA Bundle** | `app/build/web/` (36 files) | — | See `app/build/web/SHA256SUMS.txt` |

---

## 2. Six-Platform CI/CD & Provenance Matrix Status

1. **Web / PWA (`ubuntu-latest`):** Locally verified (`flutter build web --release` + `app/assets/wasm/studio_ffi.wasm` + `app/build/web/SHA256SUMS.txt`) and automated in `.github/workflows/ci.yml` (`build-web`).
2. **Windows x64 (`windows-latest`):** Rust release `studio_ffi.dll` verified locally (`SHA-256` above); full Flutter desktop runner `.exe` + bundled `studio_ffi.dll` + `windows-sha256.txt` configured in `.github/workflows/ci.yml` (`build-windows`; local host lacks Visual Studio C++ workload per `flutter doctor`).
3. **Android (`ubuntu-latest`):** Automated `cargo-ndk` (`arm64-v8a`, `armeabi-v7a`, `x86_64`) `libstudio_ffi.so` + `flutter build apk --release` + `flutter build appbundle --release` + `SHA256SUMS.txt` configured in `.github/workflows/ci.yml` (`build-android`; local host lacks Android `cmdline-tools` / NDK).
4. **Linux x64 (`ubuntu-latest`):** Automated `libstudio_ffi.so` bundling + `flutter build linux --release` + `.tar.gz` + `SHA256SUMS.txt` in `.github/workflows/ci.yml` (`build-linux`).
5. **macOS (`macos-latest`):** Automated `libstudio_ffi.dylib` bundling into `Contents/Frameworks/` + `flutter build macos --release` + `.app.zip` + `SHA256SUMS.txt` in `.github/workflows/ci.yml` (`build-macos`).
6. **iOS Unsigned (`macos-latest`):** Automated `aarch64-apple-ios` staticlib + `flutter build ios --release --no-codesign` explicitly labeled `UNSIGNED` (`NO Stockfish subprocess` per `ADR-0002`) in `.github/workflows/ci.yml` (`build-ios-unsigned`).
7. **GitHub Tag Release & SLSA Provenance:** Automated via `.github/workflows/release.yml` (`v*.*.*` tags -> `ci.yml` gate + consolidated `SHA256SUMS.txt` + `actions/attest-build-provenance@v2` + Draft Release).

---

## 3. Quality, Coverage & Security Gate Summary

- **Rust Workspace:** `77` active tests passed, `0` failed, `1` deep Perft benchmark (`cargo test -p chess_core --release -- --ignored perft` passed in `29.13s`).
- **`chess_core` Coverage (`cargo llvm-cov`):** **97.22% Lines** (`3,421`, `95` missed), **97.02% Functions** (`235`, `7` missed), **95.35% Regions** (`5,371`, `250` missed).
- **Supply Chain & GPL Compliance:** `cargo deny check` (`advisories ok, bans ok, licenses ok, sources ok`), `cargo audit` (`0` advisories across `16` crates), `0` GPL pub/Cargo dependencies.
- **Flutter Static Analysis & Test Suite:** `flutter analyze` (`No issues found!`), `flutter test -j 1 --reporter expanded` (**73/73 passed**, including all visual golden PNG snapshots).

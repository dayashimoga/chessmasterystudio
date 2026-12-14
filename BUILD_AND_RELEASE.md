# Build, Signing & Release Guide (`BUILD_AND_RELEASE.md`)

**Document Status:** Release `v0.1.0` (Stages `0–11` Complete)  

---

## 1. Supported Platforms, Runners & Output Artifacts

| Platform | GitHub Runner | Target Architectures | Build Modes | Standalone Artifact Outputs | Signing / Distribution Status |
|----------|---------------|----------------------|-------------|-----------------------------|-------------------------------|
| **Android** | `ubuntu-latest` | `arm64-v8a`, `armeabi-v7a`, `x86_64` | `debug`, `release` | `.apk`, `.aab` (release) + `.sha256` | Signed when `ANDROID_KEYSTORE_BASE64` & key secrets are set; otherwise debug/unsigned release clearly labeled |
| **Windows** | `windows-latest` | `x86_64` | `debug`, `release` | Standalone portable directory + Inno Setup/ZIP installer (`.exe` / `.msix` when configured) + `.sha256` | Unsigned unless `WINDOWS_CERT_PFX` secret is configured; SmartScreen warning expected on unsigned builds |
| **Linux** | `ubuntu-latest` | `x86_64` | `debug`, `release` | Portable bundle + `.deb` / `.AppImage` (when AppImage tooling configured) + `.sha256` | Unsigned binary + SHA-256 checksum |
| **macOS** | `macos-latest` | `arm64` / `universal` | `debug`, `release` | `.app` bundle / `.dmg` + `.sha256` | Unsigned unless Apple Developer ID & notarization secrets are configured |
| **iOS** | `macos-latest` | `arm64` (device) / simulator | `debug`, `release` | **Explicitly labeled** `unsigned-ios-app` / simulator build unless Apple provisioning secrets exist | **Never claim unsigned/simulator iOS builds are App Store installable.** Note `ADR-0002`: GPLv3 Stockfish subprocess is excluded from App Store iOS binaries |
| **Web / PWA** | `ubuntu-latest` | `wasm32` / JS | `debug`, `release` | Static `build/web` deployable bundle + `.sha256` | Deployable to any HTTPS static host (set COOP/COEP headers if multi-threaded WASM is enabled) |

---

## 2. GitHub Actions CI/CD Architecture

Workflows live in [`.github/workflows/`](./.github/workflows/):
1. **`ci.yml`** (Push/PR + `workflow_dispatch`):
   - **Mandatory Test & Security-Before-Build Gate:**
     - `test-rust`: `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, `cargo test --workspace`, `cargo check --workspace --target wasm32-unknown-unknown`.
     - `test-flutter`: builds `studio_ffi`, runs `flutter analyze`, `flutter test --coverage`, and uploads `lcov.info`.
     - `security-license-audit`: runs `cargo-deny-action@v2` (`deny.toml`), `rustsec/audit-check@v2`, and manifest/lockfile GPL contagion guards.
   - **Parallel Platform Build Matrix (`fail-fast: false`):** Runs only after `test-rust`, `test-flutter`, and `security-license-audit` succeed, bundling compiled `studio_ffi` native/WASM artifacts (`cargo-ndk` `jniLibs` for Android; `studio_ffi.dll` for Windows; `libstudio_ffi.so` for Linux; `libstudio_ffi.dylib` in `Contents/Frameworks/` for macOS; `aarch64-apple-ios` staticlib without Stockfish subprocess for iOS per `ADR-0002`; `studio_ffi.wasm` for Web). Supports manual `workflow_dispatch` inputs:
     - `platform`: `all | android | windows | linux | macos | ios | web`
     - `build_mode`: `debug | release`
     - `arch`: `auto | x64 | arm64`
   - **Standalone Artifacts & Checksums:** Each platform uploads its own independent artifact and SHA-256 checksums without unnecessary nested archives.
2. **`release.yml`** (`v*.*.*` git tags or manual tag dispatch):
   - Runs full test + security gate + release builds across all 6 platforms.
   - Generates consolidated `SHA256SUMS.txt` and build provenance attestation (`actions/attest-build-provenance@v2`).
   - Creates a Draft GitHub Release with attached standalone platform artifacts.
   - Verified local Windows/WASM release artifact checksums are documented in [`docs/release/RELEASE_PROVENANCE_v0.1.0.md`](./docs/release/RELEASE_PROVENANCE_v0.1.0.md).

---

## 3. Required Repository Secrets for Signed Production Releases

*(Optional until production signing is enabled; workflows skip signing cleanly and label unsigned artifacts transparently when secrets are absent.)*

- **Android:** `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`
- **Apple (macOS/iOS):** `APPLE_CERTIFICATE_BASE64`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_PROVISIONING_PROFILE_BASE64`, `APPLE_NOTARY_KEY_ID`, `APPLE_NOTARY_ISSUER_ID`, `APPLE_NOTARY_PRIVATE_KEY`
- **Windows:** `WINDOWS_CERT_PFX_BASE64`, `WINDOWS_CERT_PASSWORD`

---

## 4. Local Build Commands

```powershell
# Rust core tests & lints
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test --workspace
cargo check --target wasm32-unknown-unknown

# Flutter tests & Web release build
cd app
flutter pub get
flutter analyze
flutter test
flutter build web --release
```

*(Note: On Windows hosts without Visual Studio C++ or Android SDK `cmdline-tools`, local `flutter build windows` and `flutter build apk` require installing those SDKs or running via GitHub-hosted CI runners.)*

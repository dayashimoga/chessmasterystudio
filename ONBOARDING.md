# Developer Onboarding (`ONBOARDING.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.4)  

---

## 1. Prerequisites

- **Git** (`2.40+`)
- **Rust Toolchain** (`rustup` stable with `cargo`, `rustfmt`, `clippy`, and `wasm32-unknown-unknown` target)
- **Flutter SDK** (`3.38+` stable with Dart `3.10+`)
- **Optional Platform Toolchains (for local native builds):**
  - Windows desktop: Visual Studio 2022+ with *Desktop development with C++*
  - Android: Android Studio / `cmdline-tools` + NDK
  - macOS / iOS: Xcode (on macOS only)
  - Linux desktop: `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`
- **Stockfish Engine (Stage 3+):** Standalone Stockfish binary on `PATH` or configured in app settings (never compiled inside app binaries).

---

## 2. First-Time Workspace Setup

```powershell
# 1. Verify Rust & Web target
rustc --version
cargo --version
rustup target add wasm32-unknown-unknown

# 2. Run Rust workspace checks
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test --workspace

# 3. Verify Flutter & run tests
flutter doctor
cd app
flutter pub get
flutter analyze
flutter test
```

---

## 3. Essential Reading Order

1. [`README.md`](./README.md) & [`REQUIREMENTS.md`](./REQUIREMENTS.md)
2. [`ARCHITECTURE.md`](./ARCHITECTURE.md) & [`docs/adr/README.md`](./docs/adr/README.md)
3. [`CHESS_RULES.md`](./CHESS_RULES.md) & [`ENGINE_INTEGRATION.md`](./ENGINE_INTEGRATION.md)
4. [`ENGINEERING_CONTRACT.md`](./ENGINEERING_CONTRACT.md) & [`AGENT_GUIDELINES.md`](./AGENT_GUIDELINES.md)
5. [`ROADMAP.md`](./ROADMAP.md) & [`TODO.md`](./TODO.md)

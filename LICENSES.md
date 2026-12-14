# Dependency & License Inventory (`LICENSES.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.3)  
**Policy:** Audit all dependency licenses—especially GPL/AGPL obligations—before adding crates/packages or distributing/commercializing builds.  

---

## 1. Project Licensing Architecture

- **Chess Mastery Studio Application & Core Workspace (`app/`, `crates/*`):** Internal permissive licensing (**Apache-2.0 / MIT** dual-compatible structure, final public/commercial license selected by project owner before public release).
- **Strict GPLv3 Containment (`ADR-0002`):** No GPL-3.0 libraries may be statically or dynamically linked into the Flutter/Rust application binary.

---

## 2. Evaluated & Audited Components

| Component / Candidate | License | Decision | Compliance Notes |
|-----------------------|---------|----------|------------------|
| **Flutter SDK** | BSD-3-Clause | **Approved** | Permissive; retain copyright notice in Third-Party Notices. |
| **`cupertino_icons`** (Dart) | MIT | **Approved** | Permissive icon font package in `app/pubspec.yaml`. |
| **`flutter_lints`** (Dart dev) | BSD-3-Clause | **Approved** | Permissive dev-only lint rules in `app/pubspec.yaml`. |
| **Rust `std` & Core Tooling** | MIT / Apache-2.0 | **Approved** | Permissive. |
| **`flutter_rust_bridge` (v2)** | MIT | **Superseded (`ADR-0006`)** | Replaced by lean C-ABI + WASM bridge (`ADR-0006`) to avoid codegen/toolchain bloat. |
| **`serde` / `serde_json`** (Rust) | MIT OR Apache-2.0 | **Approved** | Permissive typed DTO serialization inside `crates/studio_ffi` and `crates/engine_uci` (`ADR-0006`). |
| **`drift` / `sqlite3` (Dart)** | MIT | **Approved** | Permissive local-first persistence (`app/pubspec.yaml`: `drift`, `sqlite3`). |
| **`path_provider` / `path` (Dart)** | BSD-3-Clause | **Approved** | Permissive cross-platform filesystem & SQLite database path helpers (`app/pubspec.yaml`). |
| **Custom `crates/chess_core`** | Apache-2.0 / MIT (Internal) | **Approved** | Written in-house specifically to avoid GPL contagion. |
| **Custom Flutter Vector Board** | Project License | **Approved** | Written in-house (`CustomPainter` + vector piece paths). |
| **Stockfish** | **GPL-3.0** | **Approved ONLY via Process/Worker Isolation** | Communicates strictly over standard UCI `stdin`/`stdout` (Desktop/Android) or isolated WebWorker (`app/web/stockfish/stockfish-19-lite*.{js,wasm}`, `stockfish_worker.js`). Web & native bundles ship `Copying.txt` (GPL-3.0) + `NOTICE.txt` with upstream source URLs (`nmrugg/stockfish.js` & `official-stockfish/Stockfish`). **Excluded from iOS App Store binary** due to Apple DRM/subprocess incompatibility. |
| **`chessground` (Lichess Dart/TS)** | **GPL-3.0** | **REJECTED** | Direct UI dependency would apply GPL-3.0 to the Flutter application. |
| **`shakmaty` (Rust)** | **GPL-3.0+** | **REJECTED** | Direct Rust dependency would apply GPL-3.0 to `chess_core` and the linked app. |
| **`python-chess` (Python)** | **GPL-3.0+** | **REJECTED (App) / Dev-Only Warning** | Must not enter production runtime; if ever referenced offline for test-vector generation, keep strictly outside repo dependencies. |
| **Platform Media Codecs (`MediaCodec`, `AVAssetWriter`, `MediaFoundation`, `WebCodecs`) / `OpenH264`** | OS Platform / **BSD-2-Clause** | **Approved (`ADR-0008`)** | Used in Game-to-Video Studio via OS APIs or optional BSD-2-Clause/MIT muxing with zero GPL contagion. |
| **Static/Linked GPL `libx264` / `libx265` / GPL FFmpeg** | **GPL-2.0+/GPL-3.0** | **REJECTED** | Never statically or dynamically linked into app/Rust binaries (`ADR-0002`, `ADR-0008`); only external user-supplied CLI pipe fallback allowed out-of-process. |

---

## 3. Ongoing Audit Gate

Before introducing any new Cargo crate (`Cargo.toml`) or Dart package (`pubspec.yaml`), the `security-licensing-auditor` checks its SPDX license:
- **Permitted automatically:** `MIT`, `Apache-2.0`, `BSD-2-Clause`, `BSD-3-Clause`, `ISC`, `Unlicense`, `Zlib`, `Unicode-3-0`.
- **Requires explicit ADR & user approval:** `MPL-2.0`, `LGPL-*`, `GPL-*`, `AGPL-*`, or proprietary/unlicensed packages.
- Automated license & advisory verification (`cargo deny check` via [`deny.toml`](file:///H:/chessmasterystudio/deny.toml), `cargo audit`, and manifest/lockfile GPL guards) is enforced in [`.github/workflows/ci.yml`](file:///H:/chessmasterystudio/.github/workflows/ci.yml) (`security-license-audit`).

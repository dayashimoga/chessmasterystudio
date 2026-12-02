# ADR-0006: Lean Typed C-ABI & WASM Linear-Memory Bridge (Amending ADR-0001)

- **Status:** Accepted (User-Approved Amendment to `ADR-0001`)
- **Date:** 2026-12-02
- **Stage / Subphase:** Stage 2 / Subphase 2.1

## Context
`ADR-0001` initially selected `flutter_rust_bridge` v2 for the Rust (`crates/studio_ffi`) ↔ Flutter (`app/`) boundary. During Subphase 2.1 environment validation:
- `flutter_rust_bridge_codegen`, `wasm-pack`, and Visual Studio MSVC (assumed by `cargokit` Windows hooks) were not installed on the local development host.
- `x86_64-pc-windows-gnullvm` (`studio_ffi.dll`) and `wasm32-unknown-unknown` (`studio_ffi.wasm`) compile natively out-of-the-box via `cargo`, and `dart:ffi` + `dart:js_interop` are built into the Flutter/Dart SDK.

## Decision
Replace `flutter_rust_bridge` v2 with a **lean typed C-ABI + WASM linear-memory JSON DTO bridge** implemented in `crates/studio_ffi` (using `serde` + `serde_json`, `MIT OR Apache-2.0`) and `app/lib/src/bridge/` (using `dart:ffi` on native platforms and `dart:js_interop` + `WebAssembly` on Web).

### Boundary Rules Preserved
1. **Zero Chess Rules in Dart:** Dart holds only immutable DTOs and transport glue; all move legality, transactions, epochs, and preview calculations execute in Rust `chess_core`.
2. **Strict `unsafe` Containment:** Only `crates/studio_ffi/src/ffi_exports.rs` uses minimal `// SAFETY:`-documented pointer conversions for C-ABI / WASM linear-memory marshaling; `chess_core`, `analysis_core`, `study_core`, and `engine_uci` retain `#![forbid(unsafe_code)]`.
3. **Minimal Dependency Footprint:** Adds only `serde` and `serde_json` (`MIT OR Apache-2.0`) to `crates/studio_ffi` instead of ~75+ transitive codegen/async crates.

## Consequences
- **Positive:** Zero external codegen CLI dependencies (`flutter_rust_bridge_codegen`, `wasm-pack`); `studio_ffi.dll` and `studio_ffi.wasm` build directly with `cargo`; live Rust FFI runs directly inside `flutter test` on Windows/Linux/macOS.
- **Negative / Mitigations:** Dart DTO `fromJson`/`toJson` mappings must match Rust `serde` structs; mitigated by cross-boundary integration tests exercising every DTO and variant directly against the compiled Rust shared library.

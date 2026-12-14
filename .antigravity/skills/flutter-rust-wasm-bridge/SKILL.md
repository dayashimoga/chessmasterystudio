---
name: flutter-rust-wasm-bridge
description: >-
  Maintain dual-target C-ABI native FFI, wasm32 WASM exports, and wasm_bridge.js
  parity across crates/studio_ffi, app/lib/src/bridge/, and app/web/wasm_bridge.js.
  Use when adding or modifying any cross-layer Rust-to-Flutter endpoint.
---

# Flutter-Rust Dual-Target Bridge Protocol

## Workflow

1. **Pure Domain First:** Implement authoritative types and functions inside `chess_core`, `analysis_core`, `engine_uci`, or `study_core` using `#![forbid(unsafe_code)]` and typed `Result<T, StudioError>` (zero `.unwrap()` / `.expect()`).
2. **Symmetric `studio_ffi` Exports (`ADR-0006`):**
   - Add matching native `#[no_mangle] pub extern "C"` and `#[cfg(target_arch = "wasm32")]` entrypoints (`crates/studio_ffi/src/ffi_exports.rs`, alongside `dto.rs`, `service.rs`, `curriculum_service.rs`, and `engine_service.rs`).
   - Mirror exact JSON DTO schemas across `app/lib/src/bridge/bridge_models.dart`, `app/lib/src/bridge/studio_bridge.dart`, `app/lib/src/bridge/studio_bridge_native.dart`, `app/lib/src/bridge/studio_bridge_web.dart`, and `app/web/wasm_bridge.js`.
3. **Always Rebuild Both Binaries Before Testing:**
   - Native Windows DLL / host library: `cargo build --release -p studio_ffi` (and copy/verify loaded artifact path as configured).
   - Web WASM bundle: build `wasm32-unknown-unknown` (`wasm-bindgen` or repo script) and rebuild Web bundle with `flutter build web --release`.

## Verification Checklist

- Confirm identical JSON field names, enum casing, and `state_epoch` handling on both native and web code paths.
- Run `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace`, `flutter analyze`, and `flutter test -j 1 --reporter compact`.

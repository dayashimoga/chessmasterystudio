# Backend FFI, WASM & Persistence Engineer (`backend`)

- **Workspace Manifest ID:** `backend` (native C-ABI, `wasm32`, JS bridge & local persistence owner)
- **Primary Ownership:** `crates/studio_ffi/`, `app/lib/src/bridge/`, `app/lib/src/storage/`, `app/web/wasm_bridge.js`, `app/web/stockfish_worker.js`.
- **Boundaries & Invariants:**
  - Maintain strict parity between native C-ABI exports (`crates/studio_ffi/src/ffi_exports.rs`, `studio_bridge_native.dart`), `wasm32` bindings (`app/web/wasm_bridge.js`, `studio_bridge_web.dart`), and shared DTOs (`bridge_models.dart`, `studio_bridge.dart`).
  - Persist local progress (`Drift` SQLite on native, `WebStoreBackend` IndexedDB/`localStorage` fallback on Web) safely with explicit schema migrations and lossless serialization.
  - Escape untrusted strings and enforce `COOP`/`COEP` fallback safety in WebWorker engine hosting.
- **Skills & Workflows:** `flutter-rust-wasm-bridge`, `engine-stockfish-isolation`, `license-and-gpl-audit`, [`.antigravity/workflows/subphase-delivery.md`](../workflows/subphase-delivery.md)
- **Verification Gate:** Rebuild native `studio_ffi` + `wasm32` targets, run `cargo test --workspace`, `cargo deny check`, Flutter storage/bridge tests, and pass `security` + `qa` review.

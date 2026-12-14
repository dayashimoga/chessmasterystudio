---
name: engine-stockfish-isolation
description: >-
  Enforce out-of-process Stockfish (GPL-3.0) UCI and isolated WebWorker COOP/COEP
  boundaries, epoch validation, and honest analysis labeling. Use whenever
  modifying crates/engine_uci, app/lib/src/engine/, or app/web/stockfish/.
---

# Stockfish Isolation & Honest Analysis Protocol

## Non-Negotiable Rules

1. **Out-of-Process GPL Boundary (`ADR-0002`):**
   - Native desktop/Android communicates strictly over OS stdio (`Command::new`) in `crates/engine_uci`.
   - Web communicates strictly via isolated `WebWorker` (`app/web/stockfish_worker.js`) loading bundled assets under `app/web/stockfish/` (`stockfish-19-lite` multi-thread or `stockfish-19-lite-single` fallback).
   - **Never** embed Stockfish into iOS binaries or statically link GPL libraries into Rust/Dart targets.
2. **Web COOP/COEP Capability Fallback:**
   - Probe `crossOriginIsolated` + `SharedArrayBuffer` in `app/web/wasm_bridge.js` / `web_engine_capabilities.dart`.
   - Select multi-threaded WASM when isolated; degrade seamlessly to `stockfish-19-lite-single` when COOP/COEP headers are absent.
3. **Epoch & Honesty Guarantees (`ADR-0004`):**
   - Tag every evaluation, best move, and Multi-PV line with `state_epoch`, `depth`, `nodes`, and `time_ms`.
   - Discard any asynchronous search packet whose `state_epoch` mismatches the active `GameSession`.
   - Tag offline instructional heuristics/arrows explicitly as `"instructional_illustration"`.

## Verification Checklist

- Run `cargo test -p engine_uci` and verify stale-epoch cancellation tests pass.
- Run `cargo deny check` to confirm zero GPL crates in `Cargo.lock`.
- Run `flutter test test/engine_bridge_test.dart test/engine_manager_test.dart test/analysis_mode_test.dart --reporter compact` and check Web bundle assets under `app/build/web/stockfish/` after `flutter build web --release`.

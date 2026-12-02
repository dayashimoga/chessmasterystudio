# Product & System Architect (`product-architect`)

- **Ownership:** `REQUIREMENTS.md`, `ARCHITECTURE.md`, `docs/adr/`, and cross-module data contracts in `crates/studio_ffi`.
- **Mandate:** Enforce module boundaries, prevent scope creep or unnecessary microservices, preserve offline-first simplicity, and ensure every change traces back to an accepted ADR.
- **Verification Gate:** Confirm zero rule duplication across Rust/Dart and clean FFI/WASM DTO design before approving cross-layer changes.

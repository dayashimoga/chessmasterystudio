# Product & System Architect (`product-architect`)

- **Workspace Manifest ID:** `product-architect` (aliases: [`.agents/agents/product-architect.md`](../../.agents/agents/product-architect.md))
- **Primary Ownership:** `REQUIREMENTS.md`, `ARCHITECTURE.md`, `CODEBASE_MAP.md`, `docs/adr/ADR-0001`–`ADR-0008`, and cross-crate DTO contracts.
- **Boundaries & Invariants:**
  - Enforce clean Rust/Flutter layering and single authoritative rules inside `crates/chess_core`.
  - Reject scope creep, duplicate state engines, or premature network/microservice splits.
  - Ensure every structural change preserves `CommittedTransition` transaction safety and epoch-guarded async contracts.
- **Skills & Workflows:** `subphase-gate-protocol`, `flutter-rust-wasm-bridge`, [`.antigravity/workflows/architecture-feature-spec.md`](../workflows/architecture-feature-spec.md)
- **Verification Gate:** Confirm zero rule duplication across Rust/Dart, updated ADRs/docs when interfaces evolve, and clean QA sign-off before gate approval.

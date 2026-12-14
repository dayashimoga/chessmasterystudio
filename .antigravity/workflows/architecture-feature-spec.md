# Workflow: Architecture & Cross-Layer Feature Specification

**Participants:** `product-architect` -> (`chess-engine` | `learning-experience` | `ux-ui` | `frontend` | `backend`) -> `security` + `qa`

## Steps

1. **Contract Check (`product-architect`):**
   - Verify the proposed capability obeys `ADR-0001`–`ADR-0008` (single `chess_core`, transaction-only moves, preview isolation, GPL containment).
   - Decide whether a new ADR or schema version bump is required in `docs/adr/`.
2. **DTO & Engine Boundary Design (`backend` + `chess-engine` / `learning-experience`):**
   - Define authoritative Rust types and symmetric C-ABI + `wasm32` exports (`crates/studio_ffi/` + `app/web/wasm_bridge.js`).
   - Specify `state_epoch` invalidation and error mapping (`StudioError`).
3. **UX & Rendering Review (`ux-ui` + `frontend`):**
   - Confirm minimal-click navigation, responsive layout across desktop/tablet/mobile, Visual Clarity Mode compatibility, and semantic accessibility labels.
4. **Risk & Security Pre-Check (`security` + `performance`):**
   - Confirm zero new GPL/AGPL dependencies (`deny.toml`), bounded memory/latency budgets, and escaped export formats.
5. **Approval Handoff (`qa` + `release-management`):**
   - Record concrete acceptance criteria and test plan before transitioning into [`subphase-delivery.md`](./subphase-delivery.md).

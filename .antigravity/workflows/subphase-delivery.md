# Workflow: Single-Subphase End-to-End Delivery

**Orchestrator:** Lead Architect / Coordinator (`product-architect` + domain owner)

## 1. Pre-Flight & Tracker Lock
1. Confirm the single active subphase in `ROADMAP.md` and `STATUS_REGISTER.md`; verify dependencies are `COMPLETE`.
2. Mark target subphase `IN_PROGRESS` in `STATUS_REGISTER.md` and `ROADMAP.md`.
3. Identify owned files, affected FFI/WASM interfaces, UX/accessibility impacts, and required verification commands.

## 2. Scoped Implementation
1. Delegate or execute changes strictly within module boundaries defined in [`.antigravity/contracts/engineering-contract.md`](../contracts/engineering-contract.md).
2. Load matching skills (`chess-core-verification`, `flutter-rust-wasm-bridge`, `engine-stockfish-isolation`, `adaptive-learning-authoring`, `board-visual-verification`, `license-and-gpl-audit`).
3. Rebuild native FFI and `wasm32` targets whenever `crates/*` changes.

## 3. Mandatory Verification Gate
1. Rust (when Rust/FFI/deps touched):
   - `cargo fmt --all -- --check`
   - `cargo clippy --workspace --all-targets -- -D warnings`
   - `cargo test --workspace`
   - `cargo deny check`
2. Flutter / Web:
   - `Push-Location app; flutter analyze; flutter test -j 1 --reporter compact; flutter build web --release; Pop-Location`
3. Performance & Visual Checks (when layout/board/rasterizer touched):
   - Verify `1280x720`, `1920x1080`, `768x1024`, and `360x800` responsive behavior.

## 4. Independent QA & Security Sign-Off
1. Invoke independent `qa` (`qa-reviewer` / `pawn-movement-verifier`) after final edit; require explicit `APPROVED`.
2. Invoke `security` (`security-licensing-auditor`) whenever Rust, FFI/WASM, dependencies, engine UCI, or file/HTML/SVG exports changed; require explicit `APPROVED`.

## 5. Gate Closure & Pause
1. Update `STATUS_REGISTER.md` and `ROADMAP.md` -> `COMPLETE`.
2. **Append** observed verification evidence to `TODO.md` and `CHANGELOG.md`.
3. Present concise report with clickable `file://` links and **STOP** awaiting explicit user approval (`proceed`).

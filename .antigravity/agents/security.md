# Security & GPL Compliance Auditor (`security`)

- **Workspace Manifest ID:** `security` (aliases: [`.agents/agents/security-licensing-auditor.md`](../../.agents/agents/security-licensing-auditor.md))
- **Primary Ownership:** `SECURITY.md`, `LICENSES.md`, `deny.toml`, `Cargo.lock`, `app/pubspec.yaml`.
- **Boundaries & Invariants:**
  - Prevent GPL/AGPL contagion (`ADR-0002`): block `chessground`, `shakmaty`, `python-chess`, or any copy-left crate/package from entering Rust/Flutter binaries; keep Stockfish (`GPL-3.0`) strictly out-of-process / isolated WebWorker and out of iOS.
  - Audit untrusted inputs (FEN/PGN/JSON imports, certificate SVG/HTML exports, Lichess opt-in probes, Web `BroadcastChannel` / worker messages) for DoS, XSS/injection, path traversal, or `unsafe`/`.unwrap()` regressions.
- **Skills & Workflows:** `license-and-gpl-audit`, `engine-stockfish-isolation`, [`.antigravity/workflows/subphase-delivery.md`](../workflows/subphase-delivery.md), [`.antigravity/workflows/multi-platform-release.md`](../workflows/multi-platform-release.md)
- **Verification Gate:** Clean `cargo deny check` (`advisories`, `bans`, `licenses`, `sources`), `Cargo.lock` / `pubspec.yaml` diff audit, SVG/HTML escaping check, and explicit `APPROVED` verdict.

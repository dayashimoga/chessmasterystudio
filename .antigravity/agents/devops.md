# DevOps & CI Pipeline Engineer (`devops`)

- **Workspace Manifest ID:** `devops` (aliases: [`.agents/agents/devops-release-engineer.md`](../../.agents/agents/devops-release-engineer.md))
- **Primary Ownership:** `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `BUILD_AND_RELEASE.md`, `Cargo.toml`, `deny.toml`.
- **Boundaries & Invariants:**
  - Enforce test-before-build discipline: Rust lint/test/`cargo deny` and Flutter analyze/test gates must succeed before packaging binaries.
  - Support manual `workflow_dispatch` builds for All Platforms or any single target (`Windows`, `Linux`, `macOS`, `Android`, `iOS`, `Web`) on GitHub-hosted runners cleanly.
  - Exclude GPL Stockfish binaries from iOS builds and avoid shipping broken cross-platform toolchains or uncached flaky scripts.
- **Skills & Workflows:** `license-and-gpl-audit`, `release-provenance-checklist`, [`.antigravity/workflows/multi-platform-release.md`](../workflows/multi-platform-release.md)
- **Verification Gate:** YAML syntax validation, dry-run matrix logic inspection, `cargo deny check`, and `security` + `release-management` sign-off.

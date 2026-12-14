# Chess Mastery Studio

A minimal, visually rich, AI-assisted, cross-platform chess education platform taking learners from absolute beginner to grandmaster-level study and tournament preparation.

> **Current Status:** **Stages 0–11 Complete (`v0.1.0` — All Phases Certified & Release Provenance Published)** — Subphase `11.2.1` completed and signed off by `qa-reviewer` (`5a9188bd`, `PASS / APPROVED`). Rebuilt & verified locally: `target/release/studio_ffi.dll` (`4,100,096` B), `studio_ffi.wasm` (`2,401,501` B), and `app/build/web/` (`36/36` `SHA256SUMS.txt` verified, live HTTP + Node WASM smoke-tested across `123` exports); 6-platform CI/CD & SLSA provenance configured in [`.github/workflows/`](./.github/workflows/). Verified post-build: `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `82` active Rust tests + release deep Perft (`33.81s`), `chess_core` `cargo llvm-cov` (`97.54%` lines / `97.87%` fns / `95.65%` regions), `cargo deny check` & `cargo audit` (`0` CVEs across `16` crates, `59` Dart pkgs), `flutter analyze` (`0` issues), `102/102` Flutter & golden tests (`87.95%` LCOV), [`SUBPHASE_11_1_AUDIT_REPORT.md`](./docs/audit/SUBPHASE_11_1_AUDIT_REPORT.md), and [`RELEASE_PROVENANCE_v0.1.0.md`](./docs/release/RELEASE_PROVENANCE_v0.1.0.md). See [`STATUS_REGISTER.md`](./STATUS_REGISTER.md).

---

## Core Architecture

- **Authoritative Chess Core (Rust):** Single source of truth for FIDE rules, bitboard move generation, dedicated pawn mechanics, transaction-based state transitions (`MoveTransition`), Perft verification, FEN/PGN/SAN, positional/tactical structural detectors, and spaced repetition math.
- **Cross-Platform UI & Vector Renderer (Flutter):** Pure-Flutter vector Canvas board renderer with exact transition-driven animations, three integrated experiences (**Learning**, **Analysis**, **Playing**), Visual Clarity Mode, themes, and full accessibility across Android, iOS, Windows, Linux, macOS, and Web/PWA.
- **Genuine Engine Integration (Stockfish / UCI):** Epoch-guarded UCI search, Multi-PV candidate moves, threats, and configurable opponents isolated behind an arm's-length UCI boundary for strict GPLv3 compliance.
- **Local-First Persistence (SQLite via `drift`):** Offline-first curriculum progress, Mistake DNA, opening repertoires, study notebooks, and optional self-hostable sync.

---

## Documentation Index

| Document | Purpose | Status |
|----------|---------|--------|
| [REQUIREMENTS.md](./REQUIREMENTS.md) | Product, chess correctness, functional & NFR specifications | Baseline v0.1 |
| [ARCHITECTURE.md](./ARCHITECTURE.md) | System architecture, module boundaries & move transaction pipeline | Baseline v0.1 |
| [docs/adr/README.md](./docs/adr/README.md) | Architecture Decision Records (`ADR-0001`–`ADR-0007`) | Release v0.1.0 |
| [ROADMAP.md](./ROADMAP.md) | Complete Stage 0–12 subphase plan, criteria & timeboxes | Baseline v0.1 |
| [TODO.md](./TODO.md) | Append-only subphase execution & verification log | Active |
| [CHANGELOG.md](./CHANGELOG.md) | Append-only release & milestone history | Active |
| [CHESS_RULES.md](./CHESS_RULES.md) | FIDE rules, transaction contracts, pawn/EP rules & Perft suite | Baseline v0.1 |
| [ENGINE_INTEGRATION.md](./ENGINE_INTEGRATION.md) | Stockfish UCI state machine, epoch guard & analysis honesty | Baseline v0.1 |
| [CURRICULUM.md](./CURRICULUM.md) | 10-tier curriculum, versioned schema & Mistake DNA taxonomy | Baseline v0.1 |
| [UI_UX_GUIDELINES.md](./UI_UX_GUIDELINES.md) | Board-first UX, Visual Clarity Mode, themes & accessibility | Baseline v0.1 |
| [ENGINEERING_CONTRACT.md](./ENGINEERING_CONTRACT.md) | Code ownership, invariants, Rust/Dart standards & course correction | Baseline v0.1 |
| [AGENT_GUIDELINES.md](./AGENT_GUIDELINES.md) | Specialist agent roster, independent QA & handoff rules | Baseline v0.1 |
| [SECURITY.md](./SECURITY.md) | Threat model, PGN/FEN DoS bounds, UCI safety & CVE policy | Baseline v0.1 |
| [TESTING.md](./TESTING.md) | 95% coverage target, Perft/fuzz/UI gates & honest reporting | Baseline v0.1 |
| [LICENSES.md](./LICENSES.md) | Dependency license inventory & GPLv3 isolation audit | Audited v0.1.0 |
| [AGENTS.md](./AGENTS.md) | Active repository-wide Antigravity engineering rules | Active |
| [BUILD_AND_RELEASE.md](./BUILD_AND_RELEASE.md) | Platform build matrix, signing, artifacts & checksums | Release v0.1.0 |
| [CONTRIBUTING.md](./CONTRIBUTING.md) | Contribution standards, independent QA & GitHub remote setup | Baseline v0.1 |
| [CODEBASE_MAP.md](./CODEBASE_MAP.md) | Repository directory, crate & Flutter module map | Release v0.1.0 |
| [ONBOARDING.md](./ONBOARDING.md) | Developer environment setup & reading order | Baseline v0.1 |
| [USER_GUIDE.md](./USER_GUIDE.md) | User guide aligned with current implemented capabilities | Release v0.1.0 |
| [docs/release/RELEASE_PROVENANCE_v0.1.0.md](./docs/release/RELEASE_PROVENANCE_v0.1.0.md) | Locally verified SHA-256 checksums, platform build & gate provenance | Release v0.1.0 |
| [docs/PROJECT_WALKTHROUGH.md](./docs/PROJECT_WALKTHROUGH.md) | Complete end-to-end architecture, Rust crate, Flutter UI & CI walkthrough | Release v0.1.0 |

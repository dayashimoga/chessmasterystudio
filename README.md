# Chess Mastery Studio

A minimal, visually rich, AI-assisted, cross-platform chess education platform taking learners from absolute beginner to grandmaster-level study and tournament preparation.

> **Current Status:** **Stages 0–12 Complete (`Release v0.1.0`)** — Subphase 12.3 closed: hardened 6-platform CI/Release matrix ([`.github/workflows/ci.yml`](./.github/workflows/ci.yml), [`release.yml`](./.github/workflows/release.yml)) with `security-license-audit`, native `studio_ffi` bundling across desktop/mobile & `DynamicLibrary` exe-dir resolution, locally verified Web/PWA (`36` files in `app/build/web/SHA256SUMS.txt`), `studio_ffi.dll`, `libstudio_ffi.a`, & `studio_ffi.wasm` SHA-256 provenance manifest ([`docs/release/RELEASE_PROVENANCE_v0.1.0.md`](./docs/release/RELEASE_PROVENANCE_v0.1.0.md)), synchronized final docs (`USER_GUIDE.md`, `CODEBASE_MAP.md`, `BUILD_AND_RELEASE.md`), `77` active Rust tests (+ deep Perft `29.13s`), `chess_core` `97.22%` lines / `97.02%` fns / `95.35%` regions, `cargo deny check` & `cargo audit` (`0` advisories), `flutter analyze` (`0` issues), `73/73` Flutter & golden tests, and dual `PASS / APPROVED` from `security-licensing-auditor` + `qa-reviewer`.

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

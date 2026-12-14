# Chess Mastery Studio — Repository Engineering Rules (`AGENTS.md`)

All agents operating in `H:\chessmasterystudio` MUST follow these rules alongside `ENGINEERING_CONTRACT.md`, `AGENT_GUIDELINES.md`, and `ROADMAP.md`.

## 1. Non-Negotiable Chess Correctness
- **One Authoritative Chess Core:** All FIDE rules, move legality, draws, FEN, SAN, and PGN parsing live exclusively in `crates/chess_core`. Never duplicate chess rules in Flutter/Dart, AI coach prompts, or curriculum loaders.
- **Transaction-Only State Mutation:** Every move executes through `chess_core::apply_move(session, MoveIntent) -> CommittedTransition`. The Flutter board renderer must animate *only* the exact `deltas` in `CommittedTransition`.
- **Preview Isolation:** Hypothetical What-If exploration, hints, and demos must use read-only/ephemeral preview state and never mutate `GameSession`.
- **Analysis Honesty:** Engine evaluations, threats, and candidate lines must come from genuine Stockfish UCI search (with depth/nodes/time) or be explicitly tagged `"instructional_illustration"`. Never fabricate evaluations or engine strength.

## 2. Licensing & Dependency Hygiene
- Never add `chessground`, `shakmaty`, `python-chess`, or any GPL/AGPL dependency to the Rust or Flutter application binaries (`ADR-0002`, `LICENSES.md`).
- Stockfish (GPL-3.0) runs strictly behind an arm's-length UCI process/WebWorker boundary.

## 3. Execution & Tracking Discipline
- Execute strictly **one subphase at a time** and **stop for explicit user approval** before advancing (`ROADMAP.md`).
- `TODO.md` and `CHANGELOG.md` are **append-only**: never overwrite or delete historical entries.
- Independent QA (`qa-reviewer` / `pawn-movement-verifier` / `security-licensing-auditor`) must verify chess core, pawn rules, engine honesty, and rendering changes—implementers must never be their own sole reviewer.
- Never claim a test, build, or visual check passed without directly running it and observing output after the final edit.

## 4. Workspace Skills, Multi-Agent Config & Specialist Definitions
- Authoritative Antigravity multi-agent suite lives under `.antigravity/` (`workspace.json`, `contracts/engineering-contract.md`, `agents/*.md`, `skills/*/SKILL.md`, `workflows/*.md`) and declares the 11 studio specialist profiles (`product-architect`, `chess-engine`, `learning-experience`, `ux-ui`, `frontend`, `backend`, `devops`, `qa`, `security`, `performance`, `release-management`).
- Antigravity automatic skill/agent discovery also reads `.agents/` (`skills/*/SKILL.md`, `.agents/skills.json` registering `.antigravity/skills`, and legacy aliases under `.agents/agents/*.md`).

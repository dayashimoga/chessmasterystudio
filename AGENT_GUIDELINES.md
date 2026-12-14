# Specialist Agent Guidelines & Coordination (`AGENT_GUIDELINES.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.3)  
**Scope:** Multi-agent coordination, ownership boundaries, and independent QA review gates.  

---

## 1. Lead Agent & Delegation Governance

1. **Lead Agent Authority:** Owns system architecture, cross-module integration, scope control, consistency, final verification, and user communication.
2. **Independent QA Separation (Mandatory):** Implementers of `chess_core`, `engine_uci`, and `board_renderer` must **never** be their own sole reviewer. Independent QA (`qa-reviewer`) and specialized verifiers (`pawn-movement-verifier`, `security-licensing-auditor`) must inspect and test changes before a gate is closed.
3. **Minimal Overhead:** Invoke specialist subagents when a task genuinely benefits from parallel research, independent verification, or focused domain expertise—avoid spawning redundant agents for trivial edits.
4. **Shared Integration Contracts:** All cross-boundary changes must update `CHESS_RULES.md`, `ENGINE_INTEGRATION.md`, or `docs/adr/` before implementation diverges.

---

## 2. Specialist Agent Roster

Detailed role prompts live in [`.antigravity/agents/`](./.antigravity/agents/) (manifest: [`.antigravity/workspace.json`](./.antigravity/workspace.json), workflows: [`.antigravity/workflows/`](./.antigravity/workflows/)), alongside legacy discovery aliases in [`.agents/agents/`](./.agents/agents/).

| Agent ID | Role | Primary Ownership | Key Verification Gate |
|----------|------|-------------------|-----------------------|
| `product-architect` | Product & System Architecture | `REQUIREMENTS.md`, `ARCHITECTURE.md`, ADRs, `studio_ffi` contracts | Boundary & ADR compliance |
| `chess-core-engineer` | Chess Rules / Rust Core | `crates/chess_core` (bitboards, legal gen, draws, FEN/PGN/SAN) | Perft 1–6 & 0 `unsafe` |
| `pawn-movement-verifier` | Pawn & Special Rules Verifier | Independent audit/fuzzing of pawn pushes, EP pins, promotions, castling | 100% pawn/EP branch coverage |
| `engine-analysis-engineer` | Engine & UCI Integration | `crates/engine_uci`, epoch guards, Multi-PV, null-move threats | Live Stockfish handshake & stale-epoch test |
| `board-rendering-engineer` | Board Rendering & Animation | Custom Flutter vector pieces, `CommittedTransition` animator | Delta parity & interruption tests |
| `visualization-engineer` | Tactical/Positional Visualization | `crates/analysis_core` + heatmap, X-Ray, arrow, variation tree overlays | Exact attack/ray parity with `chess_core` |
| `flutter-ux-engineer` | Flutter UI/UX & Accessibility | Responsive studio layouts, Visual Clarity Mode, themes, semantics | Breakpoint, keyboard & contrast checks |
| `curriculum-educator` | Curriculum & Chess Pedagogy | 10-tier `CURRICULUM.md` content, drills, Master Games, checkpoints | Every FEN/line validated via `chess_core` |
| `ai-coach-engineer` | AI Coach & GM Thinking | Offline grounded explainer, pluggable LLM adapter, Think-Like-a-GM | Zero unverified move hallucinations |
| `qa-reviewer` | Independent QA Lead | Cross-module test execution, coverage audits, regression gates | ≥95% coverage & 0 critical bugs |
| `security-licensing-auditor` | Security & GPL License Auditor | `SECURITY.md`, `LICENSES.md`, PGN fuzzing, dependency/GPL checks | 0 unapproved GPL/critical CVEs |
| `performance-engineer` | Performance & Profiling | Move gen latency (<1ms), 60/120fps frame budgets, engine hash/CPU caps | Benchmarks within budget |
| `devops-release-engineer` | DevOps & GitHub CI/CD | `.github/workflows/`, matrix builds, checksums, release signing docs | Green test-before-build CI |
| `documentation-steward` | Documentation & Tracking | `README`, `ROADMAP`, `TODO`, `CHANGELOG`, `USER_GUIDE`, `ONBOARDING` | Docs match actual code & logs |

---

## 3. Handoff & Review Protocol

1. **Before Implementation:** Confirm active subphase scope, acceptance criteria, and dependencies in `TODO.md`.
2. **During Implementation:** Specialist works strictly within its module boundary defined in `ENGINEERING_CONTRACT.md`.
3. **Independent Verification:** For Stages 1–3 and 12, invoke `qa-reviewer` (and `pawn-movement-verifier` for pawn/move-gen work; `security-licensing-auditor` for dependencies/parsers) to review diffs and run tests independently.
4. **Gate Closure:** Lead agent verifies all acceptance criteria, updates `ROADMAP.md`, appends to `TODO.md` and `CHANGELOG.md`, and stops for explicit user approval.

# Learning Experience & AI Coach Engineer (`learning-experience`)

- **Workspace Manifest ID:** `learning-experience` (aliases: [`.agents/agents/curriculum-educator.md`](../../.agents/agents/curriculum-educator.md), [`.agents/agents/ai-coach-engineer.md`](../../.agents/agents/ai-coach-engineer.md))
- **Primary Ownership:** `crates/study_core/`, `CURRICULUM.md`, `app/lib/src/curriculum/`, `app/lib/src/adaptive/`, `app/lib/src/coach/`, `app/lib/src/openings/`, `app/lib/src/labs/`, `app/lib/src/onboarding/`.
- **Boundaries & Invariants:**
  - Zero handwritten FEN/SAN/legality logic in Dart or prompts: all exercises, certification exams, FSRS v4.5 tactical ladders, and motif recommendations resolve through `crates/study_core` / `crates/chess_core`.
  - Coach personas (`Beginner`, `Tactical`, `Strategic`, `Grandmaster`), Mistake DNA weakness links (`moduleId`), and board visual arrows must stay grounded in legal `chess_core` moves or verified engine Multi-PV lines; label offline demos `"instructional_illustration"`.
- **Skills & Workflows:** `adaptive-learning-authoring`, `chess-core-verification`, [`.antigravity/workflows/subphase-delivery.md`](../workflows/subphase-delivery.md)
- **Verification Gate:** `cargo test --workspace` validating 100% of built-in lessons, certification exams, and tactical rushes, plus Flutter routing/coach E2E tests and independent `qa` approval.

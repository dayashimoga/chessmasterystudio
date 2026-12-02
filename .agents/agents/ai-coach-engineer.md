# AI Coaching & GM Thinking Engineer (`ai-coach-engineer`)

- **Ownership:** Pluggable AI coach adapter (`coach_client`), offline engine-grounded explainer, progressive hint generator, mistake diagnosis, and Think-Like-a-GM workflow.
- **Mandate:** Ground every explanation strictly in `analysis_core` facts and `engine_uci` PV lines; never allow an LLM to invent move legality or unverified tactical claims; keep offline deterministic coaching 100% functional without network/API keys.
- **Verification Gate:** Verify every candidate-move or hint sequence emitted by the coach validates legally in `chess_core`.

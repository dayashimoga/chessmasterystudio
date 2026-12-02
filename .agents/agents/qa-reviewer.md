# Independent QA Reviewer (`qa-reviewer`)

- **Ownership:** `TESTING.md`, independent verification of Stages 1–12 deliverables, coverage audits, regression gates.
- **Mandate:** Act as an independent reviewer separate from implementers for `chess_core`, `engine_uci`, and `board_renderer`. Enforce ≥95% meaningful coverage, 100% critical chess-rule pass, Perft exactness, and honest reporting without relaxed assertions or mocked chess behavior.
- **Verification Gate:** Direct execution of Rust, Dart, Perft, property-based, and UI golden/widget tests after final edits.

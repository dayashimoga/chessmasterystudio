# Visualization & Positional Analysis Engineer (`visualization-engineer`)

- **Ownership:** `crates/analysis_core` and board overlay layers (arrows, attack/defense maps, influence/mobility/vulnerability heatmaps, X-Ray, tactical motif highlights, variation tree explorer, time machine).
- **Mandate:** Derive all structural/tactical overlays directly from `chess_core` bitboards and genuine `engine_uci` output; never overlap or blur visual distinctions between Stockfish lines, threats, and instructional illustrations.
- **Verification Gate:** Verify exact attack/pin/X-Ray parity against `chess_core` on reference test suites.

# Codebase Map (`CODEBASE_MAP.md`)

**Document Status:** Release `v0.1.0` (Stages `0–11` Complete)  

---

## Top-Level Layout

```text
chessmasterystudio/
├── .agents/                        # Antigravity specialist agent definitions & workspace skills
│   ├── agents/                     # 14 specialist role prompts
│   └── skills/                     # 4 project workflow skills (SKILL.md)
├── .github/workflows/              # GitHub Actions CI/CD (ci.yml, release.yml)
├── app/                            # Flutter cross-platform application (Dart 3.10 / Flutter 3.38)
│   ├── assets/wasm/                # Compiled studio_ffi.wasm offline Web/PWA core
│   ├── lib/
│   │   ├── main.dart               # App entrypoint & native/Web bridge bootstrap
│   │   └── src/
│   │       ├── adaptive/           # FSRS analytics dashboard, SQLite custom drills & Mistake DNA
│   │       ├── analysis/           # EvalBar, Analysis/X-Ray panels, Variation Tree & Pos Editor
│   │       ├── audio/              # Tactile move/capture/check/castle/illegal sound cues
│   │       ├── board/              # Pure vector board canvas, pieces, themes, WCAG audit & 2.5D
│   │       ├── bridge/             # Native C-ABI FFI & Web WASM StudioBridge + DTOs
│   │       ├── coach/              # Grounded CoachAdapter, LLM prompt/adapter & GM workflow UI
│   │       ├── curriculum/         # Guided Lesson Player, Exercise Engine & Knowledge Explorer
│   │       ├── engine/             # EngineService (native/WASM), Engine Manager & epoch controller
│   │       ├── labs/               # Visualization, Blindfold, Knight Hop & Memory Reconstruction
│   │       ├── onboarding/         # Dismissible 3-step interactive Onboarding Wizard & state DTOs
│   │       ├── openings/           # Opening Repertoire, 18-game GM Studio & Prep->Repertoire/FSRS
│   │       ├── performance/        # FrameBudgetMonitor (NFR-01) & Performance/2.5D Evaluation panel
│   │       ├── play/               # Calibrated Stockfish play controller, clocks & UI
│   │       ├── review/             # Post-Game review, blunder deck export & critical walkthroughs
│   │       ├── state/              # Session lifecycle & variation tree controller
│   │       ├── storage/            # SQLite schema v2 DB, v1->v2 migration & LWW checksum sync
│   │       ├── ui/                 # Responsive StudioShell + Mobile Workspace Hub
│   │       └── video/              # Clean-room Video rasterizer, PCM/SRT, ISO-BMFF MP4 & batch UI
│   ├── test/                       # 27 *_test.dart suites + flutter_test_config.dart (102 tests)
│   └── pubspec.yaml
├── crates/                         # Rust authoritative core workspace (publish = false)
│   ├── chess_core/                 # FIDE rules, bitboards, transactions, FEN/PGN/SAN, Perft
│   ├── analysis_core/              # Attack/defense maps, SEE, X-Ray, motif & structure detectors
│   ├── study_core/                 # Curriculum, adaptive FSRS/DNA, GM catalog, prep, video & sync
│   ├── engine_uci/                 # Stockfish UCI state machine, epoch guard & Multi-PV
│   └── studio_ffi/                 # C-ABI native & WASM linear-memory FFI boundary (ADR-0006)
├── docs/
│   ├── adr/                        # Architecture Decision Records (ADR-0001..ADR-0008)
│   ├── audit/                      # Coverage/honesty, security/fuzz & Stage 11.1 certification audits
│   └── release/                    # Release provenance & SHA-256 checksum manifests
├── deny.toml                       # Automated Rust cargo-deny advisory, ban & license policy
├── AGENTS.md                       # Active repository rules for Antigravity
├── Cargo.toml                      # Rust workspace manifest & strict lint configuration
└── *.md                            # Specs, governance, roadmap, status register & guides
```

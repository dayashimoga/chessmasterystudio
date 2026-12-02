# ADR-0002: Licensing Strategy and GPLv3 Containment

- **Status:** Accepted
- **Date:** 2026-12-02
- **Stage / Subphase:** Stage 0 / Subphase 0.1

## Context
The prompt explicitly requires auditing dependency licenses—particularly GPL obligations—before distribution or commercialization, while evaluating Chessground, Stockfish, python-chess, and related libraries.

### Key License Findings
- **Stockfish:** Licensed under **GPL-3.0**. Linking Stockfish directly as a static/dynamic library inside the app process makes the combined work subject to GPL-3.0 source-disclosure obligations and creates Apple App Store distribution conflicts (App Store DRM/terms are incompatible with GPLv3).
- **Chessground (Lichess TS/Dart):** Licensed under **GPL-3.0**. Using `chessground` directly places GPL-3.0 obligations on the Flutter UI.
- **`shakmaty` (Rust):** Licensed under **GPL-3.0+**.
- **`python-chess` (Python):** Licensed under **GPL-3.0+**.
- **Flutter SDK:** BSD-3-Clause; **`flutter_rust_bridge`:** MIT; **`drift`:** MIT.

## Decision
1. **Do NOT depend on `chessground`, `shakmaty`, or `python-chess`** in the shipped application binary.
2. **Author `chess_core` in Rust** under permissive internal licensing (Apache-2.0 / MIT), giving 100% control over `MoveTransition` deltas, pawn/FIDE verification, and zero GPL contagion.
3. **Author a Custom Pure-Flutter Vector Board Renderer** (`CustomPainter` + animation controller) under our permissive project license, avoiding GPLv3 UI contamination and gaining native support for X-Ray, influence maps, and transaction-synced animations.
4. **Isolate Stockfish (GPL-3.0)** behind an arm's-length **standard UCI process/worker boundary**:
   - Desktop (Windows/Linux/macOS) & Android: separate Stockfish executable/process communicating strictly via stdin/stdout UCI text protocol (distributed separately or with full GPLv3 source/notice compliance for the Stockfish binary itself).
   - Web/PWA: Stockfish WASM running inside an isolated WebWorker communicating via UCI `postMessage`.
   - **iOS Platform Constraint:** iOS forbids spawning arbitrary external child processes (`fork`/`exec`) in App Store apps, and static linking of GPLv3 Stockfish conflicts with App Store terms. Therefore, iOS builds must either support user-configured remote/self-hosted UCI analysis servers, Apple-compliant non-GPL engines where appropriate, or documented sideload/enterprise options. This restriction will be explicitly documented in `BUILD_AND_RELEASE.md` and `LICENSES.md`—never hidden or misrepresented.

## Consequences
- **Positive:** Clean license boundary; app and curriculum IP remain unencumbered by GPLv3; full Stockfish strength available on Desktop, Android, and Web.
- **Negative / Risks:** Custom `chess_core` and custom Flutter board renderer require disciplined engineering and exhaustive Perft + visual regression testing. Mitigated by dedicated QA gates in Stages 1 and 2.

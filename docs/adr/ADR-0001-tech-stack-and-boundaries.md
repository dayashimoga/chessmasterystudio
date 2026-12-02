# ADR-0001: Tech Stack Selection and Module Boundaries

- **Status:** Accepted
- **Date:** 2026-12-02
- **Stage / Subphase:** Stage 0 / Subphase 0.1

## Context
Chess Mastery Studio requires a cross-platform UI (Android, iOS, Windows, Linux, macOS, Web/PWA), a zero-defect authoritative chess core with sub-millisecond legal move generation and Perft verification, genuine Stockfish analysis, offline-first persistence, and rich vector visualizations.

## Evaluated Alternatives
1. **Pure Dart/Flutter (no Rust):** Single language, but slower Perft/bitboard throughput and harder to share high-performance positional/tactical analysis without UI thread overhead.
2. **Tauri / Web Frontend + Rust:** Strong desktop story, weaker mobile ecosystem compared to Flutter.
3. **Flutter UI + Rust Core via `flutter_rust_bridge` v2:** Single UI codebase across all 6 targets, paired with high-performance Rust crates (`chess_core`, `analysis_core`, `study_core`, `engine_uci`) compiled natively for mobile/desktop and to WASM for Web.

## Decision
Adopt **Flutter (Dart)** for cross-platform UI and vector board rendering, paired with a **Rust workspace** (`chess_core`, `analysis_core`, `study_core`, `engine_uci`, `studio_ffi`) connected through `flutter_rust_bridge` v2.

## Consequences
- **Positive:** One authoritative chess implementation across all platforms; crisp 60/120fps Canvas rendering; strong type safety across the FFI/WASM boundary; local Rust unit/property/Perft testing without UI overhead.
- **Negative / Risks:** Requires managing cross-compilation toolchains (Android NDK, Xcode/macOS, Windows MSVC, Linux GCC/Clang, `wasm32-unknown-unknown`) in CI/CD. Mitigated via OS-specific GitHub-hosted runners and automated CI workflows.

# ADR-0008: GPL-Free Game-to-Video Encoding & Bounded-Memory Offscreen Rendering

**Status:** Accepted (Stage 8, Subphase 8.1.1)  
**Date:** 2026-12-03  

---

## Context

`REQUIREMENTS.md` (§FR-08 / Stage 8) requires converting any curated or user chess game PGN into shareable MP4 videos (720p/1080p, `16:9` / `9:16` / `1:1`) with accurate frame-per-ply board state, move highlights, tactical arrows, notation overlays, player banners, theme consistency, and audio/caption synchronization.

However:
1. Popular desktop/mobile FFmpeg builds linked with **`libx264`** or **`libx265`** are licensed under **GPL-2.0+/GPL-3.0**, which would violate [`ADR-0002`](./ADR-0002-licensing-and-gpl-isolation.md) and [`LICENSES.md`](../../LICENSES.md) if statically or dynamically linked into the Rust/Flutter application binaries, and would conflict with App Store redistribution terms.
2. Naively storing uncompressed 1080p RGBA frames in RAM for a 120-ply game at 30 fps (`120 s * 30 * 1920 * 1080 * 4 B` ≈ `29.8 GB`) would immediately crash mobile/browser runtimes.

---

## Decision

1. **Zero In-Process GPL Codecs (`ADR-0002` Compliance):**
   - **Never** statically or dynamically link `libx264`, `libx265`, or GPL FFmpeg libraries into `crates/*` or `app/` native/WASM binaries.
   - Adopt a **Platform-Native + Permissive Muxer + Optional Out-of-Process LGPL/External CLI** encoding strategy:
     - **Android:** OS-provided `MediaCodec` (`H.264/AVC`) + `MediaMuxer` (or `AAC` audio track) via platform channel.
     - **iOS / macOS:** OS-provided `AVAssetWriter` / `VideoToolbox` (`H.264` + `AAC`).
     - **Windows / Linux:** OS-provided hardware encoder (`MediaFoundation` `IMFSinkWriter` on Windows / VA-API or `OpenH264` **BSD-2-Clause**) OR an optional user-installed/external **LGPL** CLI encoder binary (`ffmpeg`) invoked strictly **out-of-process over an arm's-length raw-RGBA `stdin` pipe** (matching Stockfish process isolation under `ADR-0002`).
     - **Web / PWA:** Browser `WebCodecs` `VideoEncoder` + permissive MIT/Apache MP4 muxer fallback (`webm`/ISOBMFF `ftyp`/`moov`).
   - Whenever no supported hardware codec or external pipe encoder is present on a host, the Video Studio MUST report an honest, actionable `encoder_unavailable` capability status rather than hanging or synthesizing corrupt files.

2. **Authoritative Rust Timeline (`study_core::video`):**
   - Every PGN is parsed and validated exclusively by `chess_core::parse_pgn` inside `crates/study_core/src/video.rs`.
   - `build_video_render_plan` replays mainline moves step-by-step through `chess_core::GameSession::apply_move` so initial root + **100% of White and Black plies** emit exact `BoardSnapshot`, `PieceDelta`, `san`, `uci`, `checking_squares`, annotations, and public-domain/source attribution.
   - Output metadata sums strictly satisfy `total_frames == sum(frame.frame_count)` and `frames.len() == 1 + mainline_ply_count`.

3. **Bounded-Memory Single-Frame Rasterizer (`dart:ui` Offscreen Vector Pipeline):**
   - Render each distinct ply offscreen using the app's exact `BoardSquaresPainter`, `VectorPiecePainter`, and `BoardArrowOverlayPainter` inside a `ui.PictureRecorder`.
   - Rasterize into one reusable single-frame `Uint8List` RGBA buffer (`width * height * 4` bytes <= `~8.3 MB` at `1080p`), calling `picture.dispose()` and `image.dispose()` immediately after extracting bytes so peak heap usage stays **`O(width * height)`** regardless of game length (`N` plies).

---

## Consequences

- **Strict GPL Containment:** Zero GPL dependencies in Rust `Cargo.toml`/`Cargo.lock` or Flutter `pubspec.yaml`.
- **Pixel-Faithful Determinism:** Exported video frames match interactive board themes, piece styles, coordinates, highlights, and arrows pixel-for-pixel.
- **Constant Memory Footprint:** 150-move classical epics encode with identical RAM ceiling as 10-move miniatures.

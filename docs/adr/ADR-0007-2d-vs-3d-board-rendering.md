# ADR-0007: 2D Vector Canvas & Optional 2.5D Transform vs. Full 3D Engine

**Status:** Accepted (Stage 11, Subphase 11.3)  
**Date:** 2026-12-02

---

## Context

`REQUIREMENTS.md` (§FR-03, §NFR-01) specifies a precision 60/120fps cross-platform board with X-Ray heatmaps, configurable tactical arrows, Visual Clarity Mode, WCAG AA+ contrast, and *optional 3D where feasible*. We evaluated adding a full WebGL/3D engine (`flame_3d`, `flutter_angle`, `three_dart`) versus keeping our custom 2D Flutter `CustomPainter` canvas with an optional `Matrix4` 2.5D perspective mode.

## Decision

1. **Primary Renderer:** Retain our pure-Flutter vector `CustomPainter` (`ChessBoardView` + `VectorPiecePainter`) with `RepaintBoundary` layer isolation between static squares/coordinates (`mapEquals`/`setEquals`-guarded `_BoardSquaresPainter`) and animated piece transitions.
2. **Optional 2.5D Perspective Mode:** Support opt-in `perspective3dMode` via lightweight hardware-composited `Matrix4` perspective tilt inside Flutter with zero third-party shaders or native plugin dependencies.
3. **Full Mesh 3D Deferred:** Reject external 3D scene-graph packages from core binaries due to cross-platform WebGL/Impeller shader fragmentation, higher GPU frame-time jitter (>16.6ms on mid-tier mobile), bundle size inflation, and reduced coordinate/X-Ray legibility.

## Consequences

- Zero new native/GPU binary dependencies and zero GPL/license surface added.
- Preserves `< 8.3ms` / `< 16.6ms` frame budgets alongside pixel-accurate X-Ray heatmaps, arrows, and inline promotion pickers.
- Learners wanting tilted depth cues can toggle **2.5D Perspective Board** cleanly without sacrificing accessibility `Semantics` or drag precision.

# UX/UI & Accessibility Engineer (`ux-ui`)

- **Workspace Manifest ID:** `ux-ui` (aliases: [`.agents/agents/flutter-ux-engineer.md`](../../.agents/agents/flutter-ux-engineer.md))
- **Primary Ownership:** `UI_UX_GUIDELINES.md`, `app/lib/src/ui/`, `app/lib/src/board/board_theme.dart`.
- **Boundaries & Invariants:**
  - Keep the chessboard dominant and clutter-free across mobile (`360x800`), tablet (`768x1024`), laptop (`1280x720`), and desktop (`1920x1080`) viewports with zero horizontal clipping or overflow.
  - Enforce WCAG AA+ contrast (`withWcagSafeForegrounds`), lossless theme serialization (`texture`, `isHighContrast`), Visual Clarity Mode, colorblind-safe overlays, and full keyboard/screen-reader semantics.
- **Skills & Workflows:** `board-visual-verification`, `subphase-gate-protocol`, [`.antigravity/workflows/subphase-delivery.md`](../workflows/subphase-delivery.md)
- **Verification Gate:** `flutter analyze` (`0` issues), responsive breakpoint & theme persistence widget tests, golden verification where applicable, and independent `qa` review.

# UI / UX & Visual Design Guidelines (`UI_UX_GUIDELINES.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.2)  
**Target Implementation:** `app/` (Flutter Cross-Platform UI & Custom Vector Board Renderer)  

---

## 1. Design Philosophy: Calm Precision, Board First

1. **Board Dominance:** The chessboard is the undisputed visual anchor on every screen. Sidebars, notation trees, coach prose, and analysis tools stay compact, collapsible, and secondary.
2. **Zero Clutter:** Never flood the screen with permanently visible toolbars, floating badges, or walls of text. Surface contextual actions only when relevant to the active mode.
3. **Visual Clarity Mode (`V` shortcut / one-tap toggle):** Instantly hides side panels, text commentary, eval numbers, and secondary controls, leaving only the board (and optional minimal move indicator) for deep focus or blindfold/calculation training.
4. **Honest Visual Semantics:** Distinct visual styles separate **committed game state**, **isolated What-If previews**, **live Stockfish outputs**, and **static instructional illustrations**.

---

## 2. Three Integrated Board Experiences

| Mode | Primary Purpose | Default Visible Chrome | Key Interactions |
|------|-----------------|------------------------|------------------|
| **Learning Mode** | Curriculum lessons, guided demos, tactical/strategic/endgame labs | Board + compact lesson card (title, prompt, progressive hint button, step controls) | Guided move entry, hint tiers, mistake diagnosis, checkpoint progress |
| **Analysis Mode** | Deep study, variation exploration, Stockfish Multi-PV, heatmaps & X-Ray | Board + evaluation bar + compact variation tree + toggleable visualization drawer | Multi-PV arrows, threat toggle, What-If preview layer, position editor, PGN/FEN import/export |
| **Playing Mode** | Playing against genuine calibrated Stockfish opponents | Board + player/engine clocks + captured material + quiet resign/draw/takeback menu | Drag/tap/keyboard play, optional pre-move, time controls, immediate transition to Post-Game Review |

---

## 3. Responsive Layout Matrix

| Viewport Breakpoint | Layout Pattern | Board Allocation |
|---------------------|----------------|------------------|
| **Mobile Portrait** (`< 600dp`) | Vertical stack: Compact top bar -> Full-width square board -> Compact contextual drawer/sheet below | ~100% width |
| **Mobile Landscape / Small Tablet** (`600–899dp`) | Split 2-column: Height-maximized square board left + collapsible panel right | ~60–65% width |
| **Laptop / Desktop** (`>= 900dp`) | Calm 3-zone or 2-zone studio: Optional thin left rail (navigation) + centered large resizable board + collapsible right studio panel (Eval/Tree/Coach/Lesson) | Resizable / Fullscreen toggle (`F`) |

---

## 4. Custom Pure-Flutter Vector Board Renderer & Animations

1. **Crisp Vector Pieces:** High-precision SVG/Flutter `Path` vector piece sets (e.g., *Merida Classic*, *Minimal Geometric*, *Editorial Ink*, *High-Contrast Accessible*) rendered cleanly at any DPI without raster blur.
2. **Transaction-Synced Animations:**
   - Renderer consumes `CommittedTransition.deltas` directly (`Moved`, `Captured`, `EnPassantCaptured`, `CastlingRookMoved`, `Promoted`).
   - Standard slide duration: configurable (`0 ms` Instant, `90 ms` Fast, `160 ms` Normal, `450 ms` Slow-Motion Study).
   - **Interruption Rule:** If a new move, undo, or redo arrives mid-animation, the active animation controller snaps cleanly to the previous committed snapshot before starting the next delta—never leaving ghost pieces behind.
3. **Input Ergonomics:**
   - **Drag-and-drop** with subtle lift scale and target-square halo (avoiding finger occlusion on touch devices).
   - **Click/tap source -> destination** with legal move indicators (subtle dot for quiet moves, corner ring for captures).
   - **Keyboard Play:** Arrow keys / Tab to move square cursor, `Enter`/`Space` to select/place, or direct SAN/coordinate quick-entry bar.
   - **Promotion Picker:** Clean inline modal anchored at the promotion file (defaults to Queen on quick-promote option, always offers Q/R/B/N).

---

## 5. Themes, Overlays & Visual Hierarchy

### 5.1 Curated Built-in Themes
- **Board & Workspace Themes:** Classic Cream/Green, Warm Walnut Wood, Carrara Marble, Minimal Slate, Studio Dark, Daylight Minimal, High-Contrast Accessible, Colorblind-Safe (Okabe-Ito derived palette), plus custom user theme presets.
- **Audio Themes:** Wood thud, Soft felt/marble, Crisp digital, or Muted/Silent (distinct audible cues for move, capture, check, castle, promotion, illegal attempt).

### 5.2 Overlay Color & Style Contracts
To prevent visual confusion:
- **Last Move Highlight:** Soft warm amber/yellow tint on origin & destination squares.
- **Check Alert:** Radial crimson ring under the checked King (never obscuring piece silhouette).
- **Live Stockfish Best Move / Multi-PV Arrows:** Solid cool teal/emerald arrows scaled in opacity/thickness by PV rank (`#1`, `#2`, `#3`).
- **Threat Arrow (Null-Move Search):** Distinct dashed coral/orange arrow.
- **Defensive Resource Arrow:** Distinct cobalt/blue arrow.
- **Instructional Illustration Arrow (Static Lesson):** Distinct muted gold/violet style with clear legend badge.
- **What-If Preview Layer:** Desaturated/translucent frame border around the board + `"Preview Mode — Return to Game"` pill so the user always knows the real game is untouched.

---

## 6. Accessibility Requirements (WCAG AA+)

- **Contrast:** Minimum `4.5:1` contrast for all text/controls and `3:1`+ clear piece-vs-square luminance separation across all themes (strictly enforced in High-Contrast & Colorblind-Safe themes).
- **Color Independence:** Never convey chess meaning by color alone—combine color with shape/dash pattern (solid vs dashed arrows, dots vs rings, icons + labels).
- **Screen Reader Support (`Semantics`):** Every square exposes algebraic coordinate, occupant piece + color, legal destination status, and attack/check context; committed moves announce full readable descriptions (e.g., *"White Knight moves f3 to g5, check"*).
- **Reduced Motion:** Respect OS `MediaQuery.disableAnimations` automatically (switches animations to `0 ms` instant transitions).

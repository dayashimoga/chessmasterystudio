---
name: board-visual-verification
description: >-
  Verify Flutter vector board rendering, CommittedTransition delta animation
  parity, rapid-input interruption safety, isolated preview layer separation,
  Visual Clarity Mode, and accessibility semantics. Use when modifying app/lib/src/board/.
---

# Board Visual & Animation Verification

## Steps

1. Confirm the Flutter board layer contains zero move-legality or FEN/PGN rule logic.
2. Run `flutter analyze` and `flutter test` covering normal moves, captures, en passant, castling, promotion, and mid-animation interruption.
3. Verify golden/widget tests across responsive breakpoints (mobile, tablet, desktop) and accessible themes (High-Contrast, Colorblind-Safe).
4. Verify Visual Clarity Mode hides secondary panels/text cleanly and that Preview Mode shows a clear non-mutating indicator.
5. Request independent review via `qa-reviewer` before declaring rendering subphases complete.

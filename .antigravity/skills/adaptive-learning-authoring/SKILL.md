---
name: adaptive-learning-authoring
description: >-
  Author and validate Beginner-to-Grandmaster lessons, 4-persona coach outputs,
  FSRS v4.5 tactical ladders, Mistake DNA routing, and mastery certifications via
  crates/study_core and crates/chess_core. Use for curriculum or coach work.
---

# Adaptive Learning & Curriculum Authoring Protocol

## Rules

1. **Zero Handwritten Rules in Content or UI:**
   - Every lesson FEN, move line, exercise validation, certification pool question, and timed tactical rush item MUST parse and execute through `crates/chess_core` / `crates/study_core`.
2. **Motif & Weakness Routing Consistency:**
   - Resolve `LessonRecommendationTarget` via canonical `AcademyStage.resolveForMotif` (`app/lib/src/curriculum/learning_path_models.dart`) so Mistake DNA tags map directly to existing built-in `moduleId`s.
3. **4-Persona Coach Integrity:**
   - Support `Beginner`, `Tactical`, `Strategic`, and `Grandmaster` personas (`crates/analysis_core/src/coach.rs`), emitting grounded visual arrows anchored to legal moves and clearing overlays on FEN/epoch change.
4. **Sanitized Exports:**
   - Vector SVG and printable HTML certificates generated from mastery tiers must escape all dynamic strings and avoid unverified external script/style URLs.

## Verification Checklist

- Run `cargo test -p study_core -p analysis_core` verifying 100% of built-in lessons, certification exams, and tactical rushes compile cleanly.
- Run Flutter tests covering Academy routing, Coach persona/SAN candidates, Certification exports, and Timed Tactical modes (`academy_ux_overhaul_test.dart`, `coach_panel_test.dart`, `certification_engine_test.dart`, `timed_tactical_modes_test.dart`).

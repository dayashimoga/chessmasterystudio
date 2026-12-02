# Structured Curriculum Specification (`CURRICULUM.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.2)  
**Target Implementation:** `assets/curriculum/` (versioned content bundles) + `crates/study_core` + Curriculum Player UI  

---

## 1. Pedagogical Philosophy

Chess Mastery Studio is built as a **complete guided mastery environment**, not a disconnected puzzle feed. Every concept connects into a **Concept Dependency Graph (DAG)**:
- **Learn -> Visualize -> Practice -> Diagnose -> Retain:**
  1. **Interactive Demonstration:** Step-by-step guided board animations with explicit `"Instructional Illustration"` arrows/highlights.
  2. **Guided Verification:** Learner executes key moves on the authoritative board with progressive hints.
  3. **Targeted Drills & Laboratories:** Pattern, calculation, quiet-move, pawn-break, defensive-resource, and endgame drills.
  4. **Mastery Checkpoint:** Timed or accuracy-gated assessment unlocking dependent modules (with optional diagnostic placement skip for experienced players!).
  5. **Spaced Repetition & Mistake DNA:** Concepts re-surface automatically when real games or drills show weakness.

---

## 2. Ten-Tier Mastery Progression

| Tier | Domain | Core Topics & Competencies | Typical Rating Band |
|------|--------|----------------------------|---------------------|
| **Tier 1** | **Board & Movement** | Ranks/files/diagonals, coordinate fluency, piece values, Rook, Bishop, Queen, Knight, King, Pawn advances & captures | Absolute Beginner (0–400) |
| **Tier 2** | **Rules & Checkmates** | Check, legal responses (capture/block/move), checkmate patterns (back-rank, ladder, K+Q, K+R), stalemate, castling, en passant, promotion, draws | Novice (400–700) |
| **Tier 3** | **Opening Principles** | Center control, rapid minor-piece development, king safety/castling, avoiding early queen traps, common beginner blunders | Beginner (700–1000) |
| **Tier 4** | **Tactical Vision** | Hanging pieces, forks, pins (absolute/relative), skewers, discovered attacks/checks, double attacks, deflection, decoy, removal of defender | Early Intermediate (1000–1300) |
| **Tier 5** | **Calculation & Visualization** | Checks-captures-threats scan, 2–4 ply tree calculation, blunder check, intermediate moves (*zwischenzug*), counting attackers/defenders | Intermediate (1300–1600) |
| **Tier 6** | **Positional & Strategic Play** | Pawn structures (isolated, doubled, backward, chains), outposts, good vs bad bishop, open files, 7th-rank rooks, piece coordination, prophylactic thinking | Club / Strong Intermediate (1600–1850) |
| **Tier 7** | **Essential & Advanced Endgames** | Opposition, key squares, Lucena & Philidor, Rook + pawn endgames, Bishop vs Knight imbalances, same/opposite-colored bishops, fortress & zugzwang | Advanced (1850–2100) |
| **Tier 8** | **Opening Theory & Repertoires** | Pawn-structure-driven openings (1.e4, 1.d4, 1.c4/Nf3, defenses), critical lines, transposition awareness, repertoire building & deviation handling | Expert (2100–2300) |
| **Tier 9** | **Master Games & Defense** | Annotated classical & modern master games, exchanging into winning endgames, active defense, perpetual check, stubborn fortress resources | Master Candidate (2300–2450) |
| **Tier 10** | **Grandmaster Study & Prep** | Deep blindfold calculation, dynamic vs static imbalances, Think-Like-a-GM decision protocol, opponent PGN prep, tournament psychology & time management | Grandmaster Study (2450+) |

---

## 3. Versioned Curriculum Data Schema

All curriculum packages are versioned (`schema_version: "1.0.0"`) JSON bundles validated at build/test time against `chess_core` (every FEN must be legal; every solution move sequence must be 100% legal and match exact SAN/UCI!).

```json
{
  "schema_version": "1.0.0",
  "content_version": "2026.12.01",
  "module_id": "t4_pins_01",
  "tier": 4,
  "title": "Absolute vs. Relative Pins",
  "prerequisites": ["t2_check_01", "t3_dev_02"],
  "concepts": ["pin", "absolute_pin", "attacker_stacking"],
  "estimated_minutes": 12,
  "items": [
    {
      "id": "t4_pins_01_demo_1",
      "kind": "guided_demo",
      "fen": "...",
      "steps": [
        {
          "explanation": "...",
          "annotation_source": "instructional_illustration",
          "highlights": ["c4", "f7", "g8"],
          "arrows": [{ "from": "c4", "to": "g8", "style": "instructional" }],
          "auto_play_uci": "b3c4"
        }
      ]
    },
    {
      "id": "t4_pins_01_ex_1",
      "kind": "tactical_exercise",
      "fen": "...",
      "goal": "win_material",
      "solution_lines": [["f1e1", "e8d7", "e1e7"]],
      "acceptable_alternatives": [],
      "hints": [
        { "level": 1, "text": "Look at the pinned piece on the e-file." },
        { "level": 2, "text": "Can you add another attacker to the pinned defender?" },
        { "level": 3, "highlights": ["f1", "e7"], "text": "Bring your rook into the open e-file." }
      ],
      "mistake_diagnoses": {
        "d1d7": "Moving the rook to d7 misses the pin on the e-file and allows the king to escape."
      }
    }
  ],
  "checkpoint": {
    "min_accuracy_pct": 80,
    "max_hints_allowed": 2,
    "item_ids": ["..."]
  }
}
```

### Supported Interactive Item Types
1. `guided_demo` — Step-by-step narrated board walkthrough with strict `"instructional_illustration"` tagging.
2. `interactive_exercise` — Standard move-by-move solve validated by `chess_core`; supports multiple winning continuations via engine or curated lines.
3. `candidate_move_drill` — Learner must select 2–4 candidate moves before calculating variations (Think-Like-a-GM).
4. `quiet_move_drill` — Non-forcing quiet winning moves hidden among tempting checks/captures.
5. `pawn_break_trainer` — Identifying correct structural pawn breaks vs premature pushes.
6. `defensive_resource_trainer` — Saving lost/difficult positions via stalemate, fortress, perpetual, or counterattack.
7. `forced_move_drill` — Finding the *only* saving/winning move (`exclam` / single-result positions).
8. `blindfold_memory_drill` — Reconstructing positions or visualizing moves without pieces visible.

---

## 4. Adaptive Learning, Mistake DNA & SRS Taxonomy

Every mistake during lessons, drills, or post-game review is tagged with structured **Mistake DNA** dimensions:
- **Phase:** `opening`, `middlegame`, `endgame`
- **Failure Category:** `hanging_piece_oversight`, `missed_tactic`, `failed_defense`, `premature_pawn_break`, `king_safety_neglect`, `calculation_horizon`, `endgame_technique`, `time_trouble`
- **Tactical/Strategic Tag:** `fork`, `pin`, `skewer`, `discovered_attack`, `back_rank`, `zwischenzug`, `outpost`, `opposition`, `zugzwang`, etc.

`crates/study_core` schedules spaced-repetition reviews (FSRS-inspired stability/difficulty intervals) and surfaces targeted corrective drills in the learner's daily queue.

---
name: subphase-gate-protocol
description: >-
  Enforce single-subphase execution, complexity timeboxing, append-only TODO.md
  and CHANGELOG.md updates, ROADMAP.md sync, and mandatory user-approval stops.
  Use at the start and end of every subphase.
---

# Subphase Execution & Approval Gate Protocol

## Steps

1. Confirm the single active subphase in `ROADMAP.md`, its dependencies, acceptance criteria, and complexity timebox.
2. Execute only that subphase's scope; if scope or estimate changes materially, stop and propose the adjustment rather than silently expanding scope.
3. Run all relevant automated tests, linters, and visual checks after the final edit.
4. Update `ROADMAP.md` status (`Completed — Pending Approval`), **append** (never overwrite) the subphase entry to `TODO.md` with test evidence and time spent vs estimate, and **append** the milestone entry to `CHANGELOG.md`.
5. Present the structured completion report and **STOP** for explicit user approval before starting the next subphase.

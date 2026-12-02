# ADR-0005: Local-First SQLite Persistence & Optional Sync

- **Status:** Accepted
- **Date:** 2026-12-02
- **Stage / Subphase:** Stage 0 / Subphase 0.1

## Context
Chess Mastery Studio must work seamlessly offline on all supported platforms while supporting optional cross-device synchronization without forcing cloud accounts or unnecessary backend microservices.

## Decision
1. **Local-First Persistence via `drift` (`sqlite3`):** All user profiles, curriculum progress, Mistake DNA, SRS schedules, opening repertoires, PGN libraries, study notebooks, and theme/engine preferences are stored locally in SQLite (native `sqlite3` on mobile/desktop; WASM SQLite/IndexedDB on Web).
2. **Deterministic Schema Migrations:** Versioned SQLite migrations with automated migration tests.
3. **Optional Self-Hostable Sync:** Synchronization is implemented as an optional, decoupled adapter using append-only/CRDT-friendly or last-write-wins + content-addressed PGN/study sync bundles (export/import file or user-configured self-hosted HTTP sync endpoint).

## Consequences
- **Positive:** 100% offline capability, zero mandatory server cost, full user data ownership, clean Web WASM compatibility.
- **Negative / Risks:** Conflict resolution for multi-device edits requires clear merge rules per entity (append-only study logs merge cleanly; settings use timestamped LWW). Will be designed and tested explicitly in Stage 11.

# Contributing Guide (`CONTRIBUTING.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.4)  

---

## 1. Core Contribution Rules

1. **Follow `ENGINEERING_CONTRACT.md` & `AGENTS.md`:** Never duplicate chess rules in Flutter/Dart; never bypass `chess_core::apply_move` transactions; never add GPL/AGPL dependencies (`chessground`, `shakmaty`, `python-chess`) to application binaries.
2. **One Subphase at a Time:** Work follows `ROADMAP.md`. Each subphase requires completed code, tests, docs, and explicit approval before advancing.
3. **Append-Only Tracking:** Never overwrite or delete prior entries in `TODO.md` or `CHANGELOG.md`.
4. **Independent QA:** Changes to `crates/chess_core`, `crates/engine_uci`, and `app/lib/src/board/` require independent review (`qa-reviewer`, `pawn-movement-verifier`, `security-licensing-auditor`) separate from the implementer.

---

## 2. Local Verification Checklist Before Any Commit/PR

```powershell
cargo fmt --check
cargo clippy --all-targets -- -D warnings
cargo test --workspace
cd app && flutter analyze && flutter test
```

---

## 3. GitHub Repository Remote Setup (When Pushing From Local)

If creating the remote GitHub repository manually from a clean local workspace:
1. Create an empty GitHub repository named `chessmasterystudio` (without auto-generated README/license).
2. Connect and push `main`:
   ```powershell
   git remote add origin https://github.com/<your-org-or-user>/chessmasterystudio.git
   git push -u origin main
   ```

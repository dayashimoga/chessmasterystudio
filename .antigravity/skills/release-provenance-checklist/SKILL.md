---
name: release-provenance-checklist
description: >-
  Verify security/license compliance, generate SHA256SUMS.txt, synchronize
  RELEASE_PROVENANCE docs, and validate CI platform matrix deliverables before
  any release tag or final sign-off. Use for DevOps & Release Management tasks.
---

# Release Provenance & Distribution Checklist

## Mandatory Steps

1. **License & Security Gate:**
   - Run `cargo deny check` (`advisories`, `bans`, `licenses`, `sources`).
   - Confirm zero GPL/AGPL crates/packages in `Cargo.lock` and `app/pubspec.yaml` (`LICENSES.md`, `ADR-0002`).
   - Confirm Stockfish (`GPL-3.0`) `Copying.txt` and `NOTICE.txt` hashes remain valid and excluded from iOS packaging.
2. **Test-Before-Build Gate:**
   - Verify `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace`, `flutter analyze`, `flutter test -j 1 --reporter compact`, and `flutter build web --release`.
3. **Artifacts, Provenance & Honest Labeling:**
   - Generate exact cryptographic hashes in `SHA256SUMS.txt` using actual release build artifacts (never fabricate digests).
   - Explicitly document unsigned status for macOS/iOS simulator or ad-hoc packages when signing certificates are absent.
   - Update `CHANGELOG.md` (append-only), `STATUS_REGISTER.md`, and `ROADMAP.md`.

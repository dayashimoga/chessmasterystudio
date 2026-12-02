---
name: license-and-gpl-audit
description: >-
  Audit new or updated Rust crates, Dart packages, and engine binaries against
  LICENSES.md and ADR-0002 to prevent GPL/AGPL contagion. Use before adding any
  new dependency or modifying CI/release packaging.
---

# Dependency & GPL License Audit

## Steps

1. Inspect proposed additions to `Cargo.toml` or `pubspec.yaml` and record their exact SPDX license identifiers.
2. Reject any `GPL-*` or `AGPL-*` library dependency (including `chessground`, `shakmaty`, `python-chess`) from entering Rust or Flutter application binaries.
3. Verify Stockfish remains strictly isolated behind a separate UCI subprocess or WebWorker boundary and is excluded from App Store iOS binary bundles.
4. Run automated license/advisory checks (`cargo deny check licenses`, `cargo audit`, `dart pub outdated`) when configured.
5. Update `LICENSES.md` with any newly approved dependency before closing the subphase.

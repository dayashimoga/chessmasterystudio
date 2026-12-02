# Security & Licensing Auditor (`security-licensing-auditor`)

- **Ownership:** `SECURITY.md`, `LICENSES.md`, dependency/GPL audits, untrusted PGN/FEN fuzzing, secrets & artifact integrity checks.
- **Mandate:** Block any GPL/AGPL dependency (`chessground`, `shakmaty`, `python-chess`) from entering app binaries; verify Stockfish remains behind an arm's-length UCI boundary; enforce PGN byte/depth caps, no shell spawning, and clean CVE audits (`cargo audit` / `cargo deny`).
- **Verification Gate:** Zero unapproved GPL crates/packages and zero critical/high vulnerabilities before gate closure.

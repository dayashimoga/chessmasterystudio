# Security & Safety Policy (`SECURITY.md`)

**Document Status:** Baseline v0.1 (Stage 0, Phase 0.1, Subphase 0.3)  

---

## 1. Threat Model & Trust Boundaries

Chess Mastery Studio processes potentially untrusted inputs and interacts with local/optional external resources:
1. **Untrusted PGN / FEN Files & Clipboard Inputs:** Malformed or adversarial PGNs (deeply nested RAV variations, giant files, invalid UTF-8, crafted comments) and invalid FEN strings.
2. **Stockfish Engine Process / Worker Boundary:** External executable execution (Desktop/Android) or WASM WebWorker (Web).
3. **Optional LLM Coach & Self-Hosted Sync Endpoints:** User-supplied API keys and HTTPS endpoints.
4. **Local SQLite Database & Export Bundles:** User study notebooks, progress, and PGN collections.

---

## 2. Mandatory Security Controls

| Area | Control | Enforcement |
|------|---------|-------------|
| **PGN / FEN Parsing** | Hard limits: max 2 MB per single game, max 32 RAV nesting depth, max 2,000 plies/branch, iterative or depth-bounded parsing, zero panics. | Automated fuzzing & oversized-input unit tests in `chess_core`. |
| **Memory Safety** | `#![forbid(unsafe_code)]` in `chess_core`, `analysis_core`, `study_core`. | Enforced by Rust compiler attributes & CI. |
| **UCI Process Safety** | Spawn Stockfish with explicit binary path validation / checksum verification (for bundled binaries), **never** invoking via shell (`sh -c` / `cmd /c`). Sanitize FEN/moves via `chess_core` before passing to UCI `position`. | Static inspection & `engine_uci` tests. |
| **Secrets & Credentials** | Never commit API keys, signing keystores, certificates, or tokens to Git. Optional LLM keys stored in OS secure storage (`flutter_secure_storage` / platform keychain), never plaintext logs. | `.gitignore` rules + CI secret scanning. |
| **Network & Sync** | TLS (`https://`) required for remote coach/sync endpoints; explicit user opt-in; no silent telemetry or tracking. | Code review & network manifest audit. |
| **Supply Chain & CVEs** | Pin lockfiles (`Cargo.lock`, `pubspec.lock`), run `cargo audit` / `cargo deny` and `dart pub` advisory checks in CI. | Automated CI security job. |
| **Release Integrity** | SHA-256 checksums for all artifacts; signed builds where authorized; SLSA/GitHub build provenance attestation where supported. | CI release workflow & `BUILD_AND_RELEASE.md`. |

---

## 3. Reporting Security Issues
Security vulnerabilities discovered during development or post-release must be logged immediately in `TODO.md` (without exposing live secrets) and prioritized as release-blocking defects.

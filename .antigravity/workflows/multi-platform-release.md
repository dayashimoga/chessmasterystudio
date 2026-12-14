# Workflow: Multi-Platform CI Matrix & Release Provenance

**Participants:** `devops` + `security` + `qa` + `release-management`

## Steps

1. **CI Pipeline Verification (`devops`):**
   - Validate `.github/workflows/ci.yml` and `release.yml` support `workflow_dispatch` for All Platforms or single targets (`Windows`, `Linux`, `macOS`, `Android`, `iOS`, `Web`).
   - Verify test-before-build ordering (`cargo fmt`, `clippy`, `cargo test`, `cargo deny check`, `flutter analyze`, `flutter test -j 1`) gates every artifact job.
2. **Platform Packaging & Constraints (`devops` + `security`):**
   - Bundle isolated Stockfish (`GPL-3.0`) workers/binaries strictly per `LICENSES.md` (`Copying.txt` + `NOTICE.txt`); exclude Stockfish binaries from iOS bundles.
   - Label unsigned macOS/iOS builds transparently when signing identities are absent.
3. **Provenance & Checksums (`release-management` + `qa`):**
   - Generate `RELEASE_PROVENANCE_v<version>.md` and `SHA256SUMS.txt` strictly from verified build outputs.
   - Verify clean E2E test results, accessibility/contrast compliance, and complete append-only `CHANGELOG.md` & `STATUS_REGISTER.md` records.
4. **Release Sign-Off Gate:**
   - Obtain independent `security` and `qa` approvals before final release presentation to the user.

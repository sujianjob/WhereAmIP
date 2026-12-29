# AGENTS.md

Instructions for contributors and coding agents working on `sujianjob/WhereAmIP`.

## Project Overview

- **Platform**: macOS 13.0+ (Swift 6.0 SwiftPM package defined in `Package.swift`).
- **Targets**:
  - `WhereAmIP` (`Sources/WhereAmIP/`): macOS menu bar executable linking Apple frameworks (`AppKit`, `Network`, `SystemConfiguration`, `IOKit`, `UserNotifications`, `ServiceManagement`).
  - `WhereAmIPTests` (`Tests/WhereAmIPTests/`): headless `XCTest` unit test suite (including `LaunchAtLoginManagerTests`).
- **Packaging**: `scripts/build_app.sh` builds a Universal Binary (`arm64` + `x86_64`), assembles `dist/WhereAmIP.app`, ad-hoc signs it (`CODESIGN_IDENTITY="-"`), creates `dist/WhereAmIP-v<version>.dmg`, and generates `dist/SHA256SUMS`.
- **Signing policy**: The project intentionally uses ad-hoc signing (`codesign --force --deep --sign -`). Paid Apple Developer ID signing and notarization are not used.

## Local Build, Test, and Packaging Commands

Run these commands from the repository root on macOS 13.0+ with Swift 6.0+:

1. **Build** (matches CI):
   ```bash
   swift build
   ```

2. **Run unit tests** (matches CI):
   ```bash
   swift test
   ```

3. **CLI self-check (`--check`)** (local only):
   ```bash
   swift run WhereAmIP --check
   ```
   > Note: `--check` queries external IP lookup services over the network, so it is intentionally not executed in CI.

4. **Release build** (matches CI):
   ```bash
   swift build -c release
   ```

5. **Package `.app`, `.dmg`, and `SHA256SUMS`**:
   `scripts/build_app.sh` requires an explicit semver `VERSION` unless `HEAD` is checked out at an exact semver git tag (e.g., `v1.1.0`).
   ```bash
   VERSION=<semver> ./scripts/build_app.sh
   ```
   Example:
   ```bash
   VERSION=1.1.0 ./scripts/build_app.sh
   ```

6. **Verify SHA-256 checksums**:
   ```bash
   cd dist && shasum -a 256 -c SHA256SUMS
   ```

## CI and Release Workflows

- **`.github/workflows/ci.yml`**: Runs on `macos-15` for pull requests targeting `main` and pushes to `main`. Uses read-only permissions (`contents: read`), cancels superseded pull request runs via `concurrency`, caches `.build` with `actions/cache@v4`, runs `swift build`, `swift test`, `swift build -c release`, and executes a dry-run packaging + checksum check (`VERSION=0.0.0-ci`).
- **`.github/workflows/release.yml`**: Runs on semver tag pushes (`v*.*.*`) and manual `workflow_dispatch`. Builds `WhereAmIP-v<version>.dmg` and `SHA256SUMS` on `macos-15`, generates a GitHub build provenance attestation with `actions/attest-build-provenance`, and publishes both assets to GitHub Releases.
- **User verification of published releases**:
  ```bash
  shasum -a 256 -c SHA256SUMS
  gh attestation verify WhereAmIP-v<version>.dmg --repo sujianjob/WhereAmIP
  ```

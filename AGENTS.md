# AGENTS.md

Instructions for contributors and coding agents working on `sujianjob/WhereAmIP`.

## Project Overview

- **Platform**: macOS 13.0+ (Swift 6.0 SwiftPM package defined in `Package.swift`).
- **Targets**:
  - `WhereAmIP` (`Sources/WhereAmIP/`): macOS menu bar executable linking Apple frameworks (`AppKit`, `Network`, `SystemConfiguration`, `IOKit`, `UserNotifications`, `ServiceManagement`).
  - `WhereAmIPTests` (`Tests/WhereAmIPTests/`): headless `XCTest` unit test suite (including `LaunchAtLoginManagerTests`).

## Local Build and Verification Commands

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

## CI Workflow

- **`.github/workflows/ci.yml`**: Runs on `macos-15` for pull requests targeting `main` and pushes to `main`. Uses read-only permissions (`contents: read`), cancels superseded pull request runs via `concurrency`, caches `.build` with `actions/cache@v4`, and runs `swift build` followed by `swift test`.

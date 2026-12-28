# AGENTS.md

Guidelines and commands for contributors and coding agents working on **WhereAmIP** (a Swift 6.0 / macOS 13+ menu bar app).

## Requirements

- macOS 13.0+
- Swift 6.0+ / Xcode Command Line Tools

## Common Commands

### 1. Local CLI Self-Check

Run a one-shot IP detection check in the terminal without launching the menu bar UI:

```bash
swift run WhereAmIP --check
```

### 2. Build `.app`, `.dmg`, and `SHA256SUMS`

`scripts/build_app.sh` requires an explicit semantic version (without a leading `v`), passed via the `VERSION` environment variable or as the first positional argument. Running without `VERSION` or with a malformed version exits non-zero.

```bash
VERSION=<semver> ./scripts/build_app.sh
# Example:
VERSION=1.1.0 ./scripts/build_app.sh
# Equivalent positional form:
./scripts/build_app.sh 1.1.0
```

Outputs created under `dist/`:
- `dist/WhereAmIP.app` — Universal Binary (`arm64` + `x86_64`, with fallback to host arch) ad-hoc signed app bundle
- `dist/WhereAmIP-v<semver>.dmg` — Drag-to-Applications DMG installer
- `dist/SHA256SUMS` — SHA-256 checksum for `WhereAmIP-v<semver>.dmg` (recorded without a `dist/` path prefix)

### 3. Verify Checksums

Verify the generated or downloaded `.dmg` against `SHA256SUMS` from the directory containing both files:

```bash
cd dist
shasum -a 256 -c SHA256SUMS
```

## Releases

Pushing a semver tag matching `v*.*.*` (for example `v1.1.0`) triggers `.github/workflows/release.yml` on `macos-15`, which validates the tag, runs `VERSION="$VERSION" ./scripts/build_app.sh`, verifies `dist/SHA256SUMS`, and publishes both `WhereAmIP-v<semver>.dmg` and `SHA256SUMS` to GitHub Releases.

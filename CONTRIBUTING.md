# Contributing to App Witness

Thanks for helping make macOS software more transparent.

## Before you start

- Search existing issues before opening a new one.
- Use an issue for significant behavior or architecture changes.
- Keep changes focused and avoid unrelated formatting.
- Never include real filesystem reports containing personal paths or data.

## Development setup

Requirements:

- macOS 15+
- Xcode 26+
- XcodeGen

```bash
git clone https://github.com/umutkonmus/AppWitness.git
cd AppWitness
xcodegen generate
open AppWitness.xcodeproj
```

## Pull requests

1. Create a branch from `main`.
2. Add or update tests for behavior changes.
3. Run the test suite.
4. Explain the user impact and validation in the pull request.
5. Keep generated `AppWitness.xcodeproj` changes synchronized with `project.yml`.

```bash
xcodebuild \
  -project AppWitness.xcodeproj \
  -scheme AppWitness \
  -destination 'platform=macOS' \
  CODE_SIGNING_ALLOWED=NO \
  test
```

## Design principles

- Local-first and offline by default
- Read-only observation of the system
- Clear explanations over raw event streams
- Graceful behavior when permissions are missing
- Bounded storage and predictable cleanup
- Public Apple APIs only

## Reporting security issues

Do not open a public issue for a vulnerability. Follow the private reporting
instructions in [SECURITY.md](SECURITY.md).


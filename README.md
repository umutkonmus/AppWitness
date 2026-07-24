<p align="center">
  <img src="AppWitness/Assets.xcassets/AppIcon.appiconset/AppIcon-256.png" width="128" alt="App Witness icon">
</p>

<h1 align="center">App Witness</h1>

<p align="center">
  <strong>See exactly what an app changes on your Mac.</strong>
</p>

<p align="center">
  A native, privacy-first macOS utility that records an installation session,
  compares the system before and after, and turns the changes into a readable report.
</p>

<p align="center">
  <a href="https://github.com/umutkonmus/AppWitness/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/umutkonmus/AppWitness?style=flat-square"></a>
  <a href="https://github.com/umutkonmus/AppWitness/actions/workflows/ci.yml"><img alt="Build" src="https://img.shields.io/github/actions/workflow/status/umutkonmus/AppWitness/ci.yml?branch=main&style=flat-square&label=build"></a>
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-111827?style=flat-square&logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/github/license/umutkonmus/AppWitness?style=flat-square"></a>
</p>

## Why App Witness?

Most uninstall tools guess which files belong to an application after the fact.
App Witness observes a deliberate installation session instead:

1. Create a lightweight baseline.
2. Install and launch the application normally.
3. Finish the session.
4. Review every detected change by type, path, and confidence.

It is built for developers, power users, security researchers, reviewers, and
anyone who wants to understand software before trusting it.

## Highlights

- Native SwiftUI and AppKit experience for macOS 15+
- Created, modified, deleted, and best-effort moved-file detection
- SHA-256 comparison for relevant files
- Automatic categorization of preferences, LaunchAgents, shell files, logs,
  caches, databases, configuration, and application support
- Menu bar controls with live baseline, watching, and comparison status
- Search and category filters across saved reports
- Markdown and JSON export
- SwiftData-backed local history
- Universal binary for Apple Silicon and Intel
- Fully offline: no telemetry, analytics, accounts, or cloud dependency

## Install

Download the notarized DMG from the
[latest GitHub Release](https://github.com/umutkonmus/AppWitness/releases/latest),
open it, and drag **App Witness** into **Applications**.

App Witness may request Full Disk Access to inspect protected locations. You can
review or revoke this permission at any time in **System Settings → Privacy &
Security → Full Disk Access**.

## How it works

```mermaid
flowchart LR
    A["Start session"] --> B["Temporary baseline"]
    B --> C["Install and launch app"]
    C --> D["Finish session"]
    D --> E["Second snapshot"]
    E --> F["Diff and categorize"]
    F --> G["Local report"]
    F --> H["Delete full baseline"]
```

App Witness stores metadata, not copies of your files. The full baseline exists
only in the user cache while a session is active. After comparison, it is
deleted; SwiftData retains only detected changes and compact scan metadata.
Abandoned snapshots older than 24 hours are removed on the next launch.

## What is scanned

The default scope focuses on installation-relevant locations:

- `/Applications` and `~/Applications`
- Application Support and Preferences
- LaunchAgents and LaunchDaemons
- Logs and Saved Application State
- `.zprofile`, `.zshrc`, `.profile`, `.bashrc`, and `.bash_profile`

Known high-noise locations such as caches, Trash, `node_modules`, `.git`, and
DerivedData are excluded by default.

## Privacy and security

- All processing happens locally.
- No network client is included.
- No file contents are uploaded.
- No analytics or telemetry is collected.
- Reports remain on your Mac unless you explicitly export them.
- Release builds are Developer ID signed, hardened, notarized by Apple, and
  distributed with a stapled notarization ticket.

See [SECURITY.md](SECURITY.md) for responsible disclosure.

## Build from source

Requirements:

- macOS 15+
- Xcode 26+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)

```bash
git clone https://github.com/umutkonmus/AppWitness.git
cd AppWitness
xcodegen generate
open AppWitness.xcodeproj
```

Select the **AppWitness** scheme and run. To execute the test suite:

```bash
xcodebuild \
  -project AppWitness.xcodeproj \
  -scheme AppWitness \
  -destination 'platform=macOS' \
  CODE_SIGNING_ALLOWED=NO \
  test
```

## Current limitations

- Files changed by unrelated background processes during a session may appear
  in the report.
- Move detection is best effort and depends on matching hashes and sizes.
- Some protected folders remain unavailable without Full Disk Access.
- App Witness observes changes; it does not block, roll back, or automatically
  remove them.

## Roadmap

- [ ] Improved confidence scoring and false-positive suppression
- [ ] More efficient on-disk snapshot indexing
- [ ] Package manager context for Homebrew and PKG installations
- [ ] Richer report summaries and comparison views
- [ ] Accessibility and localization improvements

Rollback, antivirus behavior, network inspection, and automatic deletion remain
out of scope.

## Contributing

Issues and pull requests are welcome. Please read
[CONTRIBUTING.md](CONTRIBUTING.md) before starting.

## License

App Witness is available under the [MIT License](LICENSE).

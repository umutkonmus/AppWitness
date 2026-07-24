# App Witness

App Witness is a native macOS 15+ utility that records a before/after filesystem snapshot around an app installation, explains the changes, and exports a local report.

## Run

1. Generate the Xcode project: `xcodegen generate`
2. Open `AppWitness.xcodeproj`
3. Select the **AppWitness** scheme and run.

The app is deliberately not sandboxed because its core feature is inspecting user-selected system locations. Protected folders may still require Full Disk Access. It never uploads data and contains no network client or analytics.

## Install

Download the latest DMG from [GitHub Releases](https://github.com/umutkonmus/AppWitness/releases),
drag App Witness to Applications, then launch it. Protected locations may require
Full Disk Access in System Settings → Privacy & Security.

Full baseline snapshots exist only in the user cache while a session is active.
After comparison, the baseline is deleted and SwiftData retains only the detected
changes and compact scan metadata. Abandoned snapshot files older than 24 hours
are removed automatically on the next launch.

## Current MVP

- Installation sessions with baseline and completion snapshots
- SHA-256 hashing (files up to 64 MB by default)
- Created, modified, deleted, and best-effort moved detection
- Categorization and confidence hints
- SwiftData-backed local session history
- Temporary baseline lifecycle with automatic cleanup
- Menu bar controls with live baseline, watching, and comparison status
- Cross-report search
- Markdown and JSON export
- Configurable privacy-minded defaults

## License

MIT

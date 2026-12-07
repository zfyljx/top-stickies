# Contributing to TopStickies

Thanks for taking the time to contribute. This is a native macOS app built with Swift and AppKit, without third-party runtime dependencies.

## Requirements

- macOS 13 or later (development is tested on macOS 14 / Apple Silicon)
- Xcode Command Line Tools (a full Xcode installation is not required)
- Python 3 + Pillow only if you want to regenerate the app icon

## Build and run

```bash
./build.sh debug
open dist/TopStickies.app
```

Release build:

```bash
./build.sh release
```

To avoid touching your real notes while developing, point the app at a temporary data directory:

```bash
TOPSTICKIES_DATA_DIR=/tmp/topstickies-dev .build/debug/TopStickies
```

To skip the first-run welcome note:

```bash
TOPSTICKIES_DATA_DIR=/tmp/topstickies-dev TOPSTICKIES_NO_WELCOME=1 .build/debug/TopStickies
```

## Tests

There is no XCTest target yet. The debug build contains a headless self-test covering legacy note decoding, drawing undo/redo, and todo ordering:

```bash
./build.sh debug
.build/debug/TopStickies --self-test
```

Please run it before opening a pull request.

## Pull requests

- Keep existing `notes.json` data readable. New fields must be optional and default to the old behavior; add a self-test when changing the data format.
- Avoid new third-party dependencies unless there is a strong reason and it has been discussed first.
- For UI changes, include a before/after screenshot or a short screen recording.
- Do not commit `dist/`, `.build/`, `.cache/`, signing certificates, provisioning profiles, or real note data.
- Update `README.md` (and the changelog section) when behavior or user-facing text changes.
- When preparing a release, bump both `CFBundleShortVersionString` and `CFBundleVersion` in `Info.plist`, and update the version in the README.
- By submitting a pull request, you agree that your contribution is licensed under the project's MIT license.

## Code style

- Swift 5.9, 4-space indentation, LF line endings.
- Prefer small AppKit views/controllers over large view controllers.
- Keep the app dependency-free and fully local: no analytics, telemetry, or network calls.
- Use `NSImage(systemSymbolName:)` for icons instead of bundling SF Symbols.
- Keep comments useful and in English for code, Chinese is fine for user-facing text.

## Bugs and security

Open a GitHub issue for reproducible bugs. For security-sensitive reports, please follow [SECURITY.md](SECURITY.md) instead of posting exploit details publicly.

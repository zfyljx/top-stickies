# TopStickies

[中文](README.md) · [MIT licensed](LICENSE)

A native macOS sticky-note app that can float above other apps' full-screen Spaces. It combines rich text, a todo checklist, and freehand drawing in one note.

![TopStickies preview](docs/preview.png)

## Features

- One note, three modes: **text / todo / drawing**, switched with three footer icons
- Rich text formatting: bold, italic, underline, strikethrough, size, alignment, color
- Todo list with progress, completion, drag-to-reorder, and clear-completed
- Drawing with three brush sizes, colors, eraser, undo/redo, and clear
- Per-note window level: normal, on top, or **above full-screen Spaces**
- Non-activating panels: click a note and type without switching apps
- Seven sticky-note colors, opacity control, locking, search, and recent-closed notes
- English and Chinese UI: switch in **Settings → General → Language**, applied immediately
- Fully local: no account, no telemetry, no network requests
- Menu-bar app with customizable global shortcuts

## Requirements

- macOS 13 or later
- To build: Xcode Command Line Tools (`xcode-select --install`)

## Install

Download the latest `.zip` or `.dmg` from [GitHub Releases](../../releases/latest) and drag `TopStickies.app` into **Applications**.

The build is ad-hoc signed and **not notarized by Apple**. If Gatekeeper blocks it:

1. Right-click `TopStickies.app` in Finder → **Open** → **Open**.
2. Or go to **System Settings → Privacy & Security** and click **Open Anyway**.

If macOS says the app is "damaged", run:

```bash
xattr -dr com.apple.quarantine /Applications/TopStickies.app
```

and open it again. You can also build from source.

## Build

```bash
./build.sh              # release bundle in dist/TopStickies.app
./build.sh debug        # debug build
open dist/TopStickies.app
```

Run the headless self-test:

```bash
.build/debug/TopStickies --self-test
```

Create a DMG (or a zip fallback where disk images are unavailable):

```bash
./make_dmg.sh
```

## Privacy

All notes are stored locally in `~/Library/Application Support/TopStickies/`. The app does not upload data or make network requests.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). For security reports, see [SECURITY.md](SECURITY.md).

## License

MIT License. See [LICENSE](LICENSE).

TopStickies is not affiliated with Apple Inc.

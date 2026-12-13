# Discographee for macOS

AppKit front end with SwiftUI views, built with Xcode.

## Requirements

- macOS 14 or later
- Xcode 16 or later

## Run

From the repository root:

```sh
make run
```

The `run` recipe detects the operating system, so on macOS it builds the app
into `macos/output/` and launches it, and it fails with an error on unsupported
systems. Pass a folder to open it directly:

```sh
make run ARGS="$HOME/Music/Album"
```

## Frameworks

- The app shell stays AppKit: `NSApplication` lifecycle, windows, split view,
  toolbar, and menus.
- Window content is SwiftUI, and SwiftUI components are preferred whenever a
  replacement exists (`fileImporter` over `NSOpenPanel`, `dropDestination`
  over `onDrop` with `NSItemProvider`, `AsyncImage` over `NSImage(contentsOf:)`).
- AppKit remains only where SwiftUI has no equivalent: the sidebar's
  behind-window vibrancy (`NSVisualEffectView`, since SwiftUI materials only
  blend within the window), the `NSSearchField` that matches the Settings
  sidebar, and the standard About panel.

## Sandbox

The app is sandboxed with user-selected file access and outgoing network
access for MusicBrainz and Cover Art Archive requests.

## Structure

- `Discographee/` — Swift sources and asset catalog
- `Config/` — app sandbox entitlements
- `AppIcon.svg` — source artwork rendered into the app icon asset

## Shared core

The macOS app will call the C core library in `../shared/src` for tag
reading and writing, stream information, sidecar lyrics, and MusicBrainz
requests. The library is not linked yet.

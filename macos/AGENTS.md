# Discographee for macOS

AppKit front end with SwiftUI views, built with Xcode.

## Requirements

- macOS 14 or later
- Xcode 16 or later

## Run

From the repository root:

```sh
make run-macos
```

The recipe builds the app into `macos/output/` and launches it. Pass a folder
to open it directly:

```sh
make run-macos ARGS="$HOME/Music/Album"
```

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

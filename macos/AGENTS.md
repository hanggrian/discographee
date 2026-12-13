# Discographee for macOS

AppKit front end with SwiftUI views, built with Xcode.

## Requirements

- macOS 14 or later
- Xcode 16 or later
- Homebrew packages for the build: `brew install meson ninja cmake`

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
  over `onDrop` with `NSItemProvider`, `AsyncImage` over
  `NSImage(contentsOf:)`).
- AppKit remains only where SwiftUI has no equivalent: the sidebar's
  behind-window vibrancy (`NSVisualEffectView`, since SwiftUI materials only
  blend within the window), the row hover tracking area (SwiftUI hover does
  not fire inside the hosted list), the `NSSearchField` that matches the
  Settings sidebar, and the standard About panel.

## Sandbox

The app is sandboxed with user-selected file access and outgoing network
access for MusicBrainz and Cover Art Archive requests.

## Structure

- `Discographee/` — Swift sources and asset catalog
- `Config/` — app sandbox entitlements
- `AppIcon.svg` — source artwork rendered into the app icon asset
- `build-deps.sh` — builds static TagLib and jansson for the app target

## Shared core

The app links the C core library in `../shared/` for tag reading and writing,
saving and renaming, stream information, sidecar lyrics, and MusicBrainz
requests, mirroring the GTK front end. `make build` compiles it as a static
library into `shared/output-macos/` before `xcodebuild` runs, and the Swift app
reaches it through `Discographee/Discographee-Bridging-Header.h` and the `Core`
bridge. TagLib and jansson are built from pinned sources by
`macos/build-deps.sh` into `macos/output/deps/` (static, deployment target
14.0) instead of linking Homebrew dylibs; libcurl comes from the system. The
first build needs network access to download the tarballs.

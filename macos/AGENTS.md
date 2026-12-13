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

## Test

From the repository root:

```sh
make test
```

Like the GTK suite in `gtk/tests/`, the target runs unit tests per custom
widget without showing the app. XCTest lives in `DiscographeeTests/` as a
standalone bundle: it compiles the app sources directly (minus
`DiscographeeApp.swift`), so no app is launched and it reports through
`xcodebuild test -scheme DiscographeeTests`. The bundle links the same shared
core library as the app, which `make test` builds first.

SwiftUI views are not introspectable, so the tests combine three techniques:

- `fittingSize` assertions for widget geometry (for example the 196 pt empty
  artwork versus the sidebar-width cover)
- the AppKit views behind `NSViewRepresentable` wrappers (`NSSearchField`,
  `HoverArea.HoverView`, `NSVisualEffectView`), found through the hosting
  view's subview tree
- rendering widgets into bitmaps (`NSHostingView.cacheDisplay`) and comparing
  pixels to prove state changes such as the modified indicator, hover
  highlights, and layout swaps

Every custom widget has a matching `*Tests.swift` file, next to model tests
for `Library`, `TrackFile`, `Artwork`, `FileInfo`, and `Settings`, and app
level tests for the menus, main window chrome, and the Settings window.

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

[![GitHub Actions](https://shields.io/github/actions/workflow/status/hanggrian/discographee/code-analysis.yaml)](https://github.com/hanggrian/discographee/actions/workflows/code-analysis.yaml)
[![Renovate](https://shields.io/badge/renovate-enabled-brightgreen)](https://developer.mend.io/github/hanggrian/discographee/)
[![GitHub Release](https://shields.io/github/release/hanggrian/discographee)](https://github.com/hanggrian/discographee/releases/)

# Discographee

![GTK preview](gtk/data/icons/hicolor/scalable/apps/com.hanggrian.Discographee.svg)

Desktop application to retrieve audio files metadata of an album folder.

- Sync music library and download cover art with MusicBrainz API.
- Edit audio file metadata and lyrics.
- Native Linux and macOS applications.

## Linux app

![GTK preview](https://github.com/hanggrian/discographee/raw/assets/preview_gtk.png)

Heavily inspired by [Ear Tag](https://apps.gnome.org/EarTag/), the Linux
application is built with GTK and Python.

## macOS app

![macOS preview](https://github.com/hanggrian/discographee/raw/assets/preview_macos.png)

The port for macOS is built with AppKit and SwiftUI.

`make build` defaults to a debug build; pass `BUILD_TYPE=release` for an
optimized build. `make run` always builds debug, while `make package` currently
builds release packages. On Linux, install [nFPM](https://nfpm.goreleaser.com/)
to create DEB, RPM, and Arch Linux packages in `dist/`. On macOS, `make package`
creates `dist/Discographee-0.1.0.dmg`.

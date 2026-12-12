# Discographee for GTK

GTK 4 / libadwaita front-end for Discographee, built with Python and Blueprint.

## Requirements

- Python 3 with PyGObject
- GTK 4 and libadwaita
- Meson, Ninja, and blueprint-compiler
- mutagen (optional; reads channel count, duration, and bitrate for the file info bar)

## Run

```sh
./run
```

The script installs the app into `/tmp/discographee` and registers the desktop
entry, icons, and D-Bus service in `~/.local/share` so that the app icon shows
up in the app grid, in the dock, and in the About dialog. The app itself is
launched with `XDG_DATA_DIRS` pointing at the install prefix.

## Build and install

```sh
meson setup --prefix=/usr build
meson compile -C build
sudo meson install -C build
```

Pass `-Ddevel=true` to install under the `com.hanggrian.Discographee.Devel`
application ID.

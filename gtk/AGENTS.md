# Discographee for GTK

GTK 4 / libadwaita front-end for Discographee, built with Python and Blueprint.

## Requirements

- Python 3 with PyGObject
- GTK 4 and libadwaita
- Meson, Ninja, and blueprint-compiler
- mutagen (reads tags and stream info)

## Development environment

Dependencies are managed with [uv](https://docs.astral.sh/uv/) (`pyproject.toml`
and `uv.lock`). The virtual environment is created against the system Python
with access to system packages so that PyGObject (`gi`) is available:

```sh
uv venv --python /usr/bin/python3 --system-site-packages
uv sync
```

Current Python dependencies: `aiohttp` and `aiohttp-retry` (MusicBrainz sync)
and `mutagen` (tag and stream info reading). PyGObject (`gi`) is intentionally
not a Python dependency; it comes from the system.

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

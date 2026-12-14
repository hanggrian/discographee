# Discographee for GTK

GTK 4 / libadwaita front-end for Discographee, built with Python and Blueprint.

## Requirements

- Python 3 with PyGObject
- GTK 4 and libadwaita
- Meson, Ninja, and blueprint-compiler
- Shared core library (`lib/src/`): C/C++ compiler, TagLib, libcurl, jansson

## Shared core

OS-independent functionality (tag reading/writing, file saving and renaming,
stream information, sidecar lyrics, MusicBrainz and cover art) lives in the C
core project under `../lib`. Build and install it before running the app:

```sh
meson setup --prefix=/usr build ../lib
meson compile -C build
sudo meson install -C build
```

The Python bindings load `libdiscographee-core` through ctypes; set
`DISCOGRAPHEE_CORE_LIB` to an explicit path when it is not installed in the
default search path. The `make run` recipe in the repository root builds both
projects into `/tmp/discographee`.

## Development environment

The Python virtual environment is managed with [uv](https://docs.astral.sh/uv/)
against the system Python so that PyGObject (`gi`) is available:

```sh
uv venv --python /usr/bin/python3 --system-site-packages
uv sync
```

There are currently no third-party Python dependencies; PyGObject comes from
the system and the rest of the shared logic lives in the C core.

## Run

From the repository root:

```sh
make run
```

The `run` recipe detects the operating system and, on Linux, installs the app
into `/tmp/discographee` and registers the desktop entry, icons, and D-Bus
service in `~/.local/share` so that the app icon shows up in the app grid, in
the dock, and in the About dialog. The app itself is launched with
`XDG_DATA_DIRS` pointing at the install prefix.

## Test

From the repository root:

```sh
make test
```

The merged `test` recipe detects the operating system and, on Linux, builds
the core and the GTK app before running the tests in `tests/` with pytest.
Every custom widget in `src/` has its own module and Blueprint template with a
matching `test_*.py` — the empty state, artwork view, sidebar, track details
form, file list and rows, number entry, preferences dialog, and window — next
to model tests for `DiscographeeFile`, `FileInfo`, artwork lookup, and
settings. The tests construct widgets directly without showing them; on a
display-less machine wrap the command with `xvfb-run`.

## Build and install

```sh
meson setup --prefix=/usr build
meson compile -C build
sudo meson install -C build
```

Pass `-Ddevel=true` to install under the `com.hanggrian.Discographee.Devel`
application ID.

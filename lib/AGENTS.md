# Discographee library

Shared C library, providing OS-independent functionality for GTK and macOS front
ends.

## Tests

Run the shared core library unit tests with:

```sh
make test-core
```

The suite uses GLib's testing framework and is skipped automatically when GLib
is unavailable.

Run the GTK widget tests with:

```sh
make test-gtk
```

On headless systems, wrap the command with `xvfb-run -a`.

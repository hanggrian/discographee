# SPDX-License-Identifier: MIT

import os

PRIORITY_NAMES = ('cover.png', 'cover.jpg', 'folder.png', 'folder.jpg')


def find_artwork(folder):
    """Find the artwork image for a folder, preferring well-known file names."""
    try:
        entries = sorted(os.listdir(folder))
    except OSError:
        return None

    by_lower_name = {}
    for entry in entries:
        by_lower_name.setdefault(entry.lower(), entry)

    for candidate in PRIORITY_NAMES:
        entry = by_lower_name.get(candidate)
        if entry is not None:
            path = os.path.join(folder, entry)
            if os.path.isfile(path):
                return path

    for entry in entries:
        lower = entry.lower()
        if lower.endswith('.png') or lower.endswith('.jpg'):
            path = os.path.join(folder, entry)
            if os.path.isfile(path):
                return path
    return None

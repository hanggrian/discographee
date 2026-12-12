# SPDX-License-Identifier: MIT

from .core import read_lyrics as _read_lyrics
from .core import read_tags as _read_tags
from .core import save_file as _save_file


def read_tags(path):
    """Read common tags from a file, keyed by canonical tag names."""
    return _read_tags(path)


def read_lyrics(path):
    """Read the sidecar lyrics file for an audio file, as-is."""
    data = _read_lyrics(path)
    if not data:
        return None
    return data.get('lyrics')


def save_file(path, changes):
    """Apply filename, tag and sidecar lyrics changes to an audio file."""
    return _save_file(path, changes)

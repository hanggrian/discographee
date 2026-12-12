# SPDX-License-Identifier: MIT

from .core import download_cover, lookup_recording, lookup_release, search_releases


def run_release_search(artist, album):
    """Search MusicBrainz for releases matching the given album and artist."""
    result = search_releases(artist, album)
    if not result:
        return []
    return result.get('releases', [])


def run_lookup(entity, mbid):
    """Look up a MusicBrainz entity by its ID."""
    if entity == 'release':
        return lookup_release(mbid)
    if entity == 'recording':
        return lookup_recording(mbid)
    return None


def run_cover_download(entity, mbid, size, folder):
    """Download front cover art next to the audio files, if MusicBrainz has it."""
    return download_cover(entity, mbid, size, folder)

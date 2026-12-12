# SPDX-License-Identifier: MIT

from os.path import isfile, splitext

from mutagen import File as mutagen_file

TAG_KEYS = (
    'title',
    'artist',
    'album',
    'albumartist',
    'genre',
    'date',
    'tracknumber',
    'tracktotal',
    'discnumber',
    'musicbrainz_albumid',
    'musicbrainz_albumartistid',
    'musicbrainz_artistid',
    'musicbrainz_trackid',
    'musicbrainz_releasetrackid',
    'musicbrainz_releasegroupid',
)


def _stringify(values):
    if isinstance(values, (list, tuple)):
        return '; '.join(str(value) for value in values)
    return str(values)


def _split_number(value):
    number, _slash, total = value.partition('/')
    return number.strip(), total.strip()


def read_tags(path):
    """Read common tags from a file, keyed by canonical tag names."""
    try:
        audio = mutagen_file(path, easy=True)
    except Exception:
        return {}
    if audio is None or audio.tags is None:
        return {}

    tags = {}
    for key in TAG_KEYS:
        values = audio.tags.get(key)
        if values:
            tags[key] = _stringify(values)

    track = tags.get('tracknumber')
    if track and '/' in track:
        number, total = _split_number(track)
        tags['tracknumber'] = number
        if total and 'tracktotal' not in tags:
            tags['tracktotal'] = total

    disc = tags.get('discnumber')
    if disc and '/' in disc:
        tags['discnumber'] = _split_number(disc)[0]

    return tags


def find_lyrics_path(path):
    """Return a sidecar lyrics file matching the audio file name, if any."""
    stem, _extension = splitext(path)
    for candidate in (stem + '.lrc', stem + '.LRC'):
        if isfile(candidate):
            return candidate
    return None


def read_lyrics(path):
    """Read the sidecar LRC file for an audio file as-is."""
    lyrics_path = find_lyrics_path(path)
    if lyrics_path is None:
        return None
    try:
        with open(lyrics_path, encoding='utf-8', errors='replace') as lyrics:
            return lyrics.read()
    except OSError:
        return None

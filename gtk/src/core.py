# SPDX-License-Identifier: MIT

from ctypes import CDLL, c_char_p, c_int, c_void_p, string_at
from ctypes.util import find_library
from json import dumps, loads
from os import environ


def _load_library():
    candidates = []
    configured = environ.get('DISCOGRAPHEE_CORE_LIB')
    if configured:
        candidates.append(configured)
    found = find_library('discographee-core')
    if found:
        candidates.append(found)
    candidates.extend(('libdiscographee-core.so', 'libdiscographee-core.dylib'))

    last_error = None
    for candidate in candidates:
        try:
            return CDLL(candidate)
        except OSError as error:
            last_error = error
    raise OSError('Could not load the Discographee core library') from last_error


_lib = _load_library()

_lib.dc_free.argtypes = [c_void_p]
_lib.dc_free.restype = None
_lib.dc_last_error.argtypes = []
_lib.dc_last_error.restype = c_char_p

for _name in ('dc_read_tags_json', 'dc_read_file_info_json', 'dc_read_lyrics_json'):
    _function = getattr(_lib, _name)
    _function.argtypes = [c_char_p]
    _function.restype = c_void_p

_lib.dc_write_tags_json.argtypes = [c_char_p, c_char_p]
_lib.dc_write_tags_json.restype = c_int

_lib.dc_write_lyrics.argtypes = [c_char_p, c_char_p]
_lib.dc_write_lyrics.restype = c_int

_lib.dc_remove_lyrics.argtypes = [c_char_p]
_lib.dc_remove_lyrics.restype = c_int

_lib.dc_move_lyrics.argtypes = [c_char_p, c_char_p]
_lib.dc_move_lyrics.restype = c_int

_lib.dc_save_file_json.argtypes = [c_char_p, c_char_p]
_lib.dc_save_file_json.restype = c_void_p

_lib.dc_mb_search_release_json.argtypes = [c_char_p, c_char_p]
_lib.dc_mb_search_release_json.restype = c_void_p

for _name in ('dc_mb_lookup_release_json', 'dc_mb_lookup_recording_json'):
    _function = getattr(_lib, _name)
    _function.argtypes = [c_char_p]
    _function.restype = c_void_p

_lib.dc_mb_download_cover_json.argtypes = [c_char_p, c_char_p, c_char_p, c_char_p]
_lib.dc_mb_download_cover_json.restype = c_void_p

_lib.dc_mb_download_cover_search_json.argtypes = [c_char_p] * 6
_lib.dc_mb_download_cover_search_json.restype = c_void_p


def _text(value):
    return value.encode('utf-8')


def _parse(pointer):
    if not pointer:
        return None
    try:
        return loads(string_at(pointer).decode('utf-8'))
    finally:
        _lib.dc_free(pointer)

def _payload(obj):
    return dumps(obj).encode('utf-8')


def last_error():
    return (_lib.dc_last_error() or b'').decode('utf-8', 'replace')


def read_tags(path):
    return _parse(_lib.dc_read_tags_json(_text(path))) or {}


def write_tags(path, tags):
    return _lib.dc_write_tags_json(_text(path), _payload(tags)) == 0


def read_file_info(path):
    return _parse(_lib.dc_read_file_info_json(_text(path)))


def read_lyrics(path):
    return _parse(_lib.dc_read_lyrics_json(_text(path)))


def write_lyrics(path, lyrics):
    return _lib.dc_write_lyrics(_text(path), _text(lyrics)) == 0


def remove_lyrics(path):
    return _lib.dc_remove_lyrics(_text(path)) == 1


def move_lyrics(old_path, new_path):
    return _lib.dc_move_lyrics(_text(old_path), _text(new_path)) >= 0


def save_file(path, changes):
    return _parse(_lib.dc_save_file_json(_text(path), _payload(changes)))


def search_releases(artist, album):
    return _parse(_lib.dc_mb_search_release_json(_text(artist), _text(album)))


def lookup_release(mbid):
    return _parse(_lib.dc_mb_lookup_release_json(_text(mbid)))


def lookup_recording(mbid):
    return _parse(_lib.dc_mb_lookup_recording_json(_text(mbid)))


def download_cover(entity, mbid, size, folder):
    return _parse(
        _lib.dc_mb_download_cover_json(
            _text(entity),
            _text(mbid),
            _text(size),
            _text(folder),
        ),
    )


def download_cover_search(release_id, release_group_id, artist, album, size, folder):
    return _parse(
        _lib.dc_mb_download_cover_search_json(
            _text(release_id or ''),
            _text(release_group_id or ''),
            _text(artist or ''),
            _text(album or ''),
            _text(size),
            _text(folder),
        ),
    )

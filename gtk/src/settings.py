# SPDX-License-Identifier: MIT

from gi.repository import Gio

SETTINGS_ID = 'com.hanggrian.Discographee'
COVER_ART_SIZES = ('250', '500', '1200')
DEFAULT_COVER_ART_SIZE = '1200'


def get_settings():
    return Gio.Settings.new(SETTINGS_ID)


def cover_art_size_index(size):
    if size in COVER_ART_SIZES:
        return COVER_ART_SIZES.index(size)
    return COVER_ART_SIZES.index(DEFAULT_COVER_ART_SIZE)

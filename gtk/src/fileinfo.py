# SPDX-License-Identifier: MIT

from enum import Enum
from gettext import gettext

from .core import read_file_info


class AudioQuality(Enum):
    LOW = 'low'
    HIGH = 'high'
    MAX = 'max'


def format_duration(seconds):
    if seconds is None:
        return None
    hours, remainder = divmod(int(round(seconds)), 3600)
    minutes, secs = divmod(remainder, 60)
    if hours:
        return f'{hours}:{minutes:02d}:{secs:02d}'
    return f'{minutes}:{secs:02d}'


class FileInfo:
    """Basic stream information read from an audio file's header."""

    def __init__(self, path):
        data = read_file_info(path) or {}
        self.format = data.get('format') or ''
        self.has_stream_info = bool(data.get('stream'))
        self.channels = data.get('channels')
        self.length = data.get('length')
        self.sample_rate = data.get('sample_rate')
        self.bits_per_sample = data.get('bits_per_sample')
        self.bitrate = data.get('bitrate')
        self.stream_label = data.get('stream_label')

        quality = data.get('quality')
        self.quality = AudioQuality(quality) if quality else None

    @property
    def channel_label(self):
        if self.channels == 1:
            return gettext('Mono')
        if self.channels == 2:
            return gettext('Stereo')
        if self.channels:
            return gettext('%d channels') % self.channels
        return None

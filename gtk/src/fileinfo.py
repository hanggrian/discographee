# SPDX-License-Identifier: MIT

from enum import Enum
from gettext import gettext

from .core import read_file_info


class AudioQuality(Enum):
    LOW = 'low'
    HIGH = 'high'
    MAX = 'max'


def format_sample_rate(rate):
    if not rate:
        return None
    khz = rate / 1000
    if khz == int(khz):
        return f'{int(khz)} kHz'
    return f'{khz:.1f} kHz'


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

        quality = data.get('quality')
        self.quality = AudioQuality(quality) if quality else None

    @property
    def stream_label(self):
        """Human-readable stream description, e.g. "44.1 kHz / 16 bit FLAC"."""
        parts = []
        sample_rate = format_sample_rate(self.sample_rate)
        if sample_rate:
            parts.append(sample_rate)
        if self.bits_per_sample:
            parts.append(gettext('%d bit') % self.bits_per_sample)
        if self.format == 'MP3' and self.bitrate:
            parts.append(gettext('%d kbps') % self.bitrate)

        description = ' / '.join(parts)
        if self.format:
            return f'{description} {self.format}' if description else self.format
        return description or None

    @property
    def channel_label(self):
        if self.channels == 1:
            return gettext('Mono')
        if self.channels == 2:
            return gettext('Stereo')
        if self.channels:
            return gettext('%d channels') % self.channels
        return None

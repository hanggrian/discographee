# SPDX-License-Identifier: MIT

import os
from enum import Enum
from gettext import gettext as _

try:
    import mutagen
except ImportError:
    mutagen = None

LOSSLESS_FORMATS = frozenset({'AIFF', 'APE', 'FLAC', 'WAV', 'WV'})

# TIDAL-style tiers: HiFi is up to 16-bit / 44.1 kHz lossless,
# Max is hi-res lossless up to 24-bit / 192 kHz.
HIFI_BITS = 16
HIFI_SAMPLE_RATE = 44100
MAX_BITS = 24
MAX_SAMPLE_RATE = 192000


class AudioQuality(Enum):
    LOW = 'low'
    HIGH = 'high'
    MAX = 'max'


def get_file_format(path):
    name = os.path.basename(path)
    _stem, _dot, extension = name.rpartition('.')
    return extension.upper() if extension else ''


def get_quality(bits_per_sample, sample_rate, file_format):
    if file_format not in LOSSLESS_FORMATS:
        return AudioQuality.LOW
    if not bits_per_sample or not sample_rate:
        return AudioQuality.LOW
    if bits_per_sample <= HIFI_BITS and sample_rate <= HIFI_SAMPLE_RATE:
        return AudioQuality.HIGH
    if bits_per_sample <= MAX_BITS and sample_rate <= MAX_SAMPLE_RATE:
        return AudioQuality.MAX
    return AudioQuality.LOW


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
        self.format = get_file_format(path)
        self.channels = None
        self.length = None
        self.sample_rate = None
        self.bits_per_sample = None
        self.bitrate = None
        self.has_stream_info = False

        if mutagen is not None:
            try:
                audio = mutagen.File(path)
            except Exception:
                audio = None
            info = getattr(audio, 'info', None)
            if info is not None:
                self.has_stream_info = True
                self.channels = getattr(info, 'channels', None)
                self.length = getattr(info, 'length', None)
                self.sample_rate = getattr(info, 'sample_rate', None)
                self.bits_per_sample = getattr(info, 'bits_per_sample', None)
                bitrate = getattr(info, 'bitrate', None)
                if bitrate:
                    self.bitrate = int(bitrate / 1000)

        if self.has_stream_info:
            self.quality = get_quality(
                self.bits_per_sample, self.sample_rate, self.format
            )
        else:
            self.quality = None

    @property
    def stream_label(self):
        """Human-readable stream description, e.g. "44.1 kHz / 16 bit FLAC"."""
        parts = []
        sample_rate = format_sample_rate(self.sample_rate)
        if sample_rate:
            parts.append(sample_rate)
        if self.bits_per_sample:
            parts.append(_('%d bit') % self.bits_per_sample)
        if self.format == 'MP3' and self.bitrate:
            parts.append(_('%d kbps') % self.bitrate)

        description = ' / '.join(parts)
        if self.format:
            return f'{description} {self.format}' if description else self.format
        return description or None

    @property
    def channel_label(self):
        if self.channels == 1:
            return _('Mono')
        if self.channels == 2:
            return _('Stereo')
        if self.channels:
            return _('%d channels') % self.channels
        return None

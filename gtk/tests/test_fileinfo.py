from discographee.fileinfo import (
    AudioQuality,
    FileInfo,
    format_duration,
)


def _patch_info(monkeypatch, data):
    from discographee import fileinfo  # pylint: disable=import-outside-toplevel

    monkeypatch.setattr(fileinfo, 'read_file_info', lambda path: data)


def test_formats_durations():
    assert format_duration(None) is None
    assert format_duration(0) == '0:00'
    assert format_duration(65.4) == '1:05'
    assert format_duration(252) == '4:12'
    assert format_duration(3661) == '1:01:01'


def test_quality_values_match_core():
    assert AudioQuality('low') is AudioQuality.LOW
    assert AudioQuality('high') is AudioQuality.HIGH
    assert AudioQuality('max') is AudioQuality.MAX


def test_builds_stream_and_channel_labels(monkeypatch):
    _patch_info(
        monkeypatch,
        {
            'format': 'FLAC',
            'stream': True,
            'channels': 2,
            'length': 245.0,
            'sample_rate': 44100,
            'bits_per_sample': 16,
            'quality': 'high',
            'stream_label': '44.1 kHz / 16 bit FLAC',
        },
    )

    info = FileInfo('/tmp/track.flac')

    assert info.stream_label == '44.1 kHz / 16 bit FLAC'
    assert info.channel_label == 'Stereo'
    assert info.length == 245.0
    assert info.quality is AudioQuality.HIGH


def test_mp3_stream_uses_shared_label_without_sample_rate(monkeypatch):
    _patch_info(
        monkeypatch,
        {
            'format': 'MP3',
            'channels': 1,
            'sample_rate': 48000,
            'bitrate': 320,
            'stream_label': '320 kbps MP3',
        },
    )

    info = FileInfo('/tmp/track.mp3')

    assert info.stream_label == '320 kbps MP3'
    assert info.channel_label == 'Mono'


def test_unknown_channel_count(monkeypatch):
    _patch_info(
        monkeypatch,
        {'format': 'FLAC', 'channels': 6, 'stream_label': 'FLAC'},
    )

    info = FileInfo('/tmp/track.flac')

    assert info.channel_label == '6 channels'
    assert info.stream_label == 'FLAC'


def test_missing_file_only_knows_the_extension(monkeypatch):
    _patch_info(monkeypatch, None)

    info = FileInfo('/tmp/missing.mp3')

    assert info.format == ''
    assert info.stream_label is None
    assert info.channel_label is None
    assert info.quality is None
    assert info.length is None

from gi.repository import Gio

from discographee.fileinfo import AudioQuality


class FakeFileInfo:
    def __init__(self, path):
        self.path = path
        self.length = 245.0
        self.channel_label = 'Stereo'
        self.stream_label = '44.1 kHz / 16 bit FLAC'
        self.quality = AudioQuality.HIGH


def _patch(monkeypatch, tags=None, lyrics='First line'):
    import discographee.file as file_module  # pylint: disable=import-outside-toplevel
    from discographee import trackdetails  # pylint: disable=import-outside-toplevel

    monkeypatch.setattr(file_module, 'read_tags', lambda path: dict(tags or {}))
    monkeypatch.setattr(file_module, 'read_lyrics', lambda path: lyrics)
    monkeypatch.setattr(trackdetails, 'FileInfo', FakeFileInfo)


def _make_file(path='/tmp/Test Album/01 - Song.flac'):
    from discographee.file import DiscographeeFile  # pylint: disable=import-outside-toplevel

    return DiscographeeFile(Gio.File.new_for_path(path))


def _lyrics(track_details):
    buffer = track_details.lyrics_view.get_buffer()
    return buffer.get_text(
        buffer.get_start_iter(),
        buffer.get_end_iter(),
        False,
    )


def test_populates_rows_from_file(track_details, monkeypatch):
    _patch(monkeypatch, tags={'title': 'Snow', 'tracknumber': '7'})
    file = _make_file()

    track_details.set_file(file)

    assert track_details.file is file
    assert track_details.tag_rows['title'].get_text() == 'Snow'
    assert track_details.tag_rows['tracknumber'].get_text() == '7'
    assert _lyrics(track_details) == 'First line'


def test_editing_row_updates_draft_and_emits_modified(track_details, monkeypatch):
    _patch(monkeypatch)
    file = _make_file()
    track_details.set_file(file)
    emitted = []
    track_details.connect('modified', lambda *_: emitted.append(True))

    track_details.tag_rows['title'].set_text('Snow (Edited)')

    assert file.tag_value('title') == 'Snow (Edited)'
    assert file.modified is True
    assert emitted == [True]


def test_editing_lyrics_updates_draft(track_details, monkeypatch):
    _patch(monkeypatch)
    file = _make_file()
    track_details.set_file(file)

    track_details.lyrics_view.get_buffer().set_text('Second line')

    assert file.tag_value('__lyrics__') == 'Second line'
    assert file.modified is True


def test_number_rows_use_number_entry(track_details):
    from discographee.numberentry import NumberEntryRow  # pylint: disable=import-outside-toplevel

    for field in ('tracknumber', 'tracktotal', 'discnumber'):
        assert isinstance(track_details.tag_rows[field], NumberEntryRow)


def test_shows_file_info(track_details, monkeypatch):
    _patch(monkeypatch)
    track_details.set_file(_make_file())

    assert track_details.file_info_channels.get_label() == 'Stereo (4:05)'
    assert track_details.file_info_stream.get_label() == '44.1 kHz / 16 bit FLAC'
    assert track_details.file_info_quality.get_visible() is True
    assert track_details.file_info_quality.get_label() == 'HIGH'
    assert track_details.file_info_quality.has_css_class('quality-high')


def test_clearing_file_resets_widget(track_details, monkeypatch):
    _patch(monkeypatch, tags={'title': 'Snow'})
    track_details.set_file(_make_file())

    track_details.set_file(None)

    assert track_details.file is None
    assert track_details.tag_rows['title'].get_text() == ''
    assert track_details.tag_rows['tracknumber'].get_text() == ''
    assert _lyrics(track_details) == ''
    assert track_details.file_info_channels.get_label() == ''
    assert track_details.file_info_stream.get_label() == ''
    assert track_details.file_info_quality.get_visible() is False

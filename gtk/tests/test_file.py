from gi.repository import Gio


def _make_file(path='/tmp/Album/Track One.flac'):
    from discographee.file import DiscographeeFile  # pylint: disable=import-outside-toplevel

    return DiscographeeFile(Gio.File.new_for_path(path))


def _patch_reads(monkeypatch, tags=None, lyrics=None):
    import discographee.file as file_module  # pylint: disable=import-outside-toplevel

    calls = {'tags': 0, 'lyrics': 0}

    def read_tags(_path):
        calls['tags'] += 1
        return dict(tags or {})

    def read_lyrics(_path):
        calls['lyrics'] += 1
        return lyrics

    monkeypatch.setattr(file_module, 'read_tags', read_tags)
    monkeypatch.setattr(file_module, 'read_lyrics', read_lyrics)
    return calls


def _patch_save(monkeypatch, result):
    import discographee.file as file_module  # pylint: disable=import-outside-toplevel

    calls = []

    def save_file(path, changes):
        calls.append((path, changes))
        return result

    monkeypatch.setattr(file_module, 'save_file', save_file)
    return calls


def test_exposes_name_and_path():
    file = _make_file()

    assert file.name == 'Track One.flac'
    assert file.path == '/tmp/Album/Track One.flac'


def test_draft_values_mark_file_modified(monkeypatch):
    _patch_reads(monkeypatch)
    file = _make_file()

    assert file.modified is False
    assert file.tag_value('title') == ''

    file.set_tag_value('title', 'Changed')

    assert file.modified is True
    assert file.tag_value('title') == 'Changed'

    file.set_tag_value('title', '')

    assert file.modified is False


def test_save_trims_text_fields_but_not_lyrics(monkeypatch):
    _patch_reads(monkeypatch)
    calls = _patch_save(monkeypatch, {'path': '/tmp/Album/Track One.flac'})
    file = _make_file()
    file.set_tag_value('title', '  Snow  ')
    file.set_tag_value('tracknumber', '  7  ')
    file.set_tag_value('__filename__', '  Track One.flac  ')
    file.set_tag_value('__lyrics__', '  First line  ')

    assert file.save() is None

    assert calls == [
        (
            '/tmp/Album/Track One.flac',
            {
                'filename': 'Track One.flac',
                'tags': {'title': 'Snow', 'tracknumber': '7'},
                'lyrics': '  First line  ',
            },
        ),
    ]
    assert file.tag_value('title') == 'Snow'
    assert file.tag_value('__lyrics__') == '  First line  '


def test_loads_tags_and_lyrics_once(monkeypatch):
    calls = _patch_reads(
        monkeypatch,
        tags={'title': 'Snow'},
        lyrics='First line',
    )
    file = _make_file()

    file.load_tags()
    file.load_tags()
    file.load_lyrics()
    file.load_lyrics()

    assert calls == {'tags': 1, 'lyrics': 1}
    assert file.original_tags == {'title': 'Snow'}
    assert file.original_lyrics == 'First line'


def test_original_values_fall_back_to_empty_string(monkeypatch):
    _patch_reads(monkeypatch)
    file = _make_file()

    assert file.original_value('__filename__') == 'Track One.flac'
    assert file.original_value('__lyrics__') == ''
    assert file.original_value('title') == ''


def test_saving_unmodified_file_is_noop(monkeypatch):
    _patch_reads(monkeypatch)
    calls = _patch_save(monkeypatch, {'path': '/tmp/Album/Track One.flac'})

    assert _make_file().save() is None
    assert not calls


def test_save_persists_drafts_and_clears_modified_state(monkeypatch):
    _patch_reads(monkeypatch)
    calls = _patch_save(monkeypatch, {'path': '/tmp/Album/Track One.flac'})
    file = _make_file()
    file.set_tag_value('title', 'Changed')
    file.set_tag_value('__lyrics__', 'First line')

    assert file.save() is None
    assert calls == [
        (
            '/tmp/Album/Track One.flac',
            {'tags': {'title': 'Changed'}, 'lyrics': 'First line'},
        ),
    ]
    assert file.modified is False
    assert file.tag_value('title') == 'Changed'
    assert file.tag_value('__lyrics__') == 'First line'


def test_save_applies_renamed_file(monkeypatch):
    _patch_reads(monkeypatch)
    _patch_save(monkeypatch, {'path': '/tmp/Album/New Name.flac'})
    file = _make_file()
    file.set_tag_value('__filename__', 'New Name.flac')

    assert file.save() is None
    assert file.path == '/tmp/Album/New Name.flac'
    assert file.name == 'New Name.flac'
    assert file.modified is False


def test_save_reports_core_error_and_keeps_drafts(monkeypatch):
    _patch_reads(monkeypatch)
    _patch_save(monkeypatch, {'error': 'Could not write tags'})
    file = _make_file()
    file.set_tag_value('title', 'Changed')

    assert file.save() == 'Could not write tags'
    assert file.modified is True
    assert file.draft_tags == {'title': 'Changed'}


def test_save_reports_missing_result(monkeypatch):
    _patch_reads(monkeypatch)
    _patch_save(monkeypatch, None)
    file = _make_file()
    file.set_tag_value('title', 'Changed')

    assert file.save() == 'Could not save the file'
    assert file.modified is True

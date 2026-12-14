from gi.repository import Gio


def test_composes_artwork_and_file_list(sidebar):
    from discographee.artworkview import DiscographeeArtworkView  # pylint: disable=import-outside-toplevel
    from discographee.filelist import DiscographeeFileList  # pylint: disable=import-outside-toplevel

    assert isinstance(sidebar.album_art, DiscographeeArtworkView)
    assert isinstance(sidebar.file_list, DiscographeeFileList)
    assert sidebar.file_list.files.get_n_items() == 0
    assert sidebar.get_search_mode() is False


def test_search_filters_files(sidebar):
    sidebar.file_list.add_file(Gio.File.new_for_path('/tmp/Alpha Song.mp3'))
    sidebar.file_list.add_file(Gio.File.new_for_path('/tmp/beta.flac'))

    sidebar.search_entry.set_text('ALPHA')
    sidebar.on_search_changed(sidebar.search_entry)

    assert sidebar.file_list.filter_model.get_n_items() == 1
    assert sidebar.file_list.filter_model.get_item(0).name == 'Alpha Song.mp3'


def test_search_mode_emits_changes(sidebar):
    events = []
    sidebar.connect('search-mode-changed', lambda _, enabled: events.append(enabled))

    sidebar.set_search_mode(True)

    assert sidebar.get_search_mode() is True
    assert events == [True]

    sidebar.set_search_mode(False)

    assert sidebar.get_search_mode() is False
    assert events == [True, False]


def test_closing_search_clears_query(sidebar):
    sidebar.set_search_mode(True)
    sidebar.search_entry.set_text('track')

    sidebar.set_search_mode(False)

    assert sidebar.search_entry.get_text() == ''

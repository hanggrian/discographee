from gi.repository import Gio, Gtk


def test_factory_creates_custom_list_item(file_list):
    from discographee.filelistitem import DiscographeeFileListItem  # pylint: disable=import-outside-toplevel

    list_item = Gtk.ListItem()
    file_list.on_setup(None, list_item)

    assert isinstance(list_item.get_child(), DiscographeeFileListItem)


def test_filters_filenames_case_insensitively(file_list):
    file_list.add_file(Gio.File.new_for_path('/tmp/Alpha Song.mp3'))
    file_list.add_file(Gio.File.new_for_path('/tmp/beta.flac'))

    assert file_list.filter_model.get_n_items() == 2

    file_list.set_search_text('ALPHA')
    assert file_list.filter_model.get_n_items() == 1
    assert file_list.filter_model.get_item(0).name == 'Alpha Song.mp3'

    file_list.set_search_text('missing')
    assert file_list.filter_model.get_n_items() == 0


def test_search_text_is_trimmed_and_cleared(file_list):
    file_list.add_file(Gio.File.new_for_path('/tmp/track.flac'))

    file_list.set_search_text('  TRACK  ')
    assert file_list.filter_model.get_n_items() == 1

    file_list.set_search_text('')
    assert file_list.filter_model.get_n_items() == 1


def test_rejects_duplicate_uris(file_list):
    file = Gio.File.new_for_path('/tmp/duplicate.mp3')

    assert file_list.add_file(file) is True
    assert file_list.add_file(file) is False
    assert file_list.files.get_n_items() == 1


def test_remove_file_updates_model(file_list):
    file = Gio.File.new_for_path('/tmp/remove.mp3')
    file_list.add_file(file)
    item = file_list.files.get_item(0)

    file_list.remove_file(item)

    assert file_list.files.get_n_items() == 0
    assert file_list.filter_model.get_n_items() == 0

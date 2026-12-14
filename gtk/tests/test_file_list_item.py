from gi.repository import Gio


def test_binds_file_name_and_tooltip(file_list_item):
    from discographee.file import DiscographeeFile  # pylint: disable=import-outside-toplevel

    file = DiscographeeFile(Gio.File.new_for_path('/tmp/Track One.flac'))
    file_list_item.bind_to_file(file, lambda removed: None)

    assert file_list_item.name_label.get_label() == 'Track One'
    assert file_list_item.get_tooltip_text() == 'Track One.flac'
    assert file_list_item.modified_icon.get_visible() is False

    file.modified = True
    assert file_list_item.modified_icon.get_visible() is True


def test_displays_name_without_extension(file_list_item):
    assert file_list_item.display_name(None, 'no-extension') == 'no-extension'


def test_hover_and_remove_button(file_list_item):
    from discographee.file import DiscographeeFile  # pylint: disable=import-outside-toplevel

    file = DiscographeeFile(Gio.File.new_for_path('/tmp/Track.mp3'))
    removed = []
    file_list_item.bind_to_file(file, removed.append)

    file_list_item.on_hover_enter()
    assert file_list_item.remove_button.get_visible() is True

    file_list_item.on_hover_leave()
    assert file_list_item.remove_button.get_visible() is False

    file_list_item.on_hover_enter()
    file_list_item.remove()
    assert removed == [file]


def test_rebinding_replaces_previous_file(file_list_item):
    from discographee.file import DiscographeeFile  # pylint: disable=import-outside-toplevel

    first = DiscographeeFile(Gio.File.new_for_path('/tmp/first.flac'))
    second = DiscographeeFile(Gio.File.new_for_path('/tmp/second.mp3'))
    file_list_item.bind_to_file(first, lambda removed: None)
    file_list_item.bind_to_file(second, lambda removed: None)

    second.modified = True

    assert file_list_item.name_label.get_label() == 'second'
    assert file_list_item.get_tooltip_text() == 'second.mp3'
    assert file_list_item.modified_icon.get_visible() is True

# SPDX-License-Identifier: MIT

from gi.repository import Gdk, Gio, Gtk


class FakeFileInfo:
    def __init__(self, path):
        self.path = path
        self.length = 0
        self.channel_label = 'Stereo'
        self.stream_label = 'FLAC'
        self.quality = None


def _patch_core(monkeypatch):
    import discographee.filelist as filelist
    import discographee.window as window

    monkeypatch.setattr(filelist, 'read_tags', lambda path: {})
    monkeypatch.setattr(filelist, 'read_lyrics', lambda path: '')
    monkeypatch.setattr(window, 'FileInfo', FakeFileInfo)


def test_starts_with_empty_state(window):
    assert window.container_stack.get_visible_child() is window.no_file
    assert window.window_title.get_title() == 'Discographee'
    assert window.window_title.get_subtitle() == ''
    assert window.save_button.get_sensitive() is False


def test_search_button_toggles_search_bar(window):
    search_bar = window.search_entry.get_ancestor(Gtk.SearchBar)

    assert search_bar.get_search_mode() is False

    window.search_button.set_active(True)
    assert search_bar.get_search_mode() is True

    window.search_button.set_active(False)
    assert search_bar.get_search_mode() is False


def test_adding_file_switches_to_split_view(window, monkeypatch):
    _patch_core(monkeypatch)

    assert window.file_list.add_file(
        Gio.File.new_for_path('/tmp/Test Album/Track 1.mp3'),
    )

    assert window.container_stack.get_visible_child() is window.split_view
    assert window.window_title.get_title() == 'Test Album'
    assert window.window_title.get_subtitle() == '1 audio file'
    assert window.save_button.get_sensitive() is False


def test_search_filters_window_file_list(window, monkeypatch):
    _patch_core(monkeypatch)
    window.file_list.add_file(
        Gio.File.new_for_path('/tmp/Test Album/Track 1.mp3'),
    )
    window.file_list.add_file(
        Gio.File.new_for_path('/tmp/Test Album/Track 2.flac'),
    )

    window.search_entry.set_text('track 2')
    window.on_search_changed(window.search_entry)

    assert window.file_list.filter_model.get_n_items() == 1
    assert window.file_list.filter_model.get_item(0).name == 'Track 2.flac'


def test_disabling_search_clears_query(window):
    window.search_entry.set_text('query')
    window.search_button.set_active(True)
    window.search_button.set_active(False)

    assert window.search_entry.get_text() == ''


def test_show_and_hide_sidebar(window):
    window.hide_sidebar()
    assert window.split_view.get_show_sidebar() is False

    window.show_sidebar()
    assert window.split_view.get_show_sidebar() is True


def test_drop_highlight(window):
    assert window.on_drop_enter(None, 0, 0) == Gdk.DragAction.COPY
    assert window.drop_highlight_revealer.get_reveal_child() is True

    window.on_drop_leave(None)
    assert window.drop_highlight_revealer.get_reveal_child() is False

from gi.repository import Gdk, Gio


class FakeFileInfo:
    def __init__(self, path):
        self.path = path
        self.length = 0
        self.channel_label = 'Stereo'
        self.stream_label = 'FLAC'
        self.quality = None


def _patch_core(monkeypatch):
    import discographee.file as file_module  # pylint: disable=import-outside-toplevel
    from discographee import trackdetails  # pylint: disable=import-outside-toplevel

    monkeypatch.setattr(file_module, 'read_tags', lambda path: {})
    monkeypatch.setattr(file_module, 'read_lyrics', lambda path: '')
    monkeypatch.setattr(trackdetails, 'FileInfo', FakeFileInfo)


def test_starts_with_empty_state(window):
    assert window.container_stack.get_visible_child() is window.no_file
    assert window.window_title.get_title() == 'Discographee'
    assert window.window_title.get_subtitle() == ''
    assert window.save_button.get_sensitive() is False


def test_empty_state_button_opens_folder(window, monkeypatch):
    opened = []
    monkeypatch.setattr(window, 'show_file_chooser', lambda: opened.append(True))

    window.no_file_status.open_folder_button.emit('clicked')

    assert opened == [True]


def test_search_button_toggles_search_bar(window):
    search_bar = window.sidebar.search_bar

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


def test_adding_file_populates_track_details(window, monkeypatch):
    _patch_core(monkeypatch)

    window.file_list.add_file(
        Gio.File.new_for_path('/tmp/Test Album/Track 1.mp3'),
    )

    assert window.track_details.file is window.current_file()


def test_search_filters_window_file_list(window, monkeypatch):
    _patch_core(monkeypatch)
    window.file_list.add_file(
        Gio.File.new_for_path('/tmp/Test Album/Track 1.mp3'),
    )
    window.file_list.add_file(
        Gio.File.new_for_path('/tmp/Test Album/Track 2.flac'),
    )

    window.sidebar.search_entry.set_text('track 2')
    window.sidebar.on_search_changed(window.sidebar.search_entry)

    assert window.file_list.filter_model.get_n_items() == 1
    assert window.file_list.filter_model.get_item(0).name == 'Track 2.flac'


def test_folder_scan_includes_subfolders_when_setting_enabled(
    window,
    monkeypatch,
    tmp_path,
    request,
):
    import discographee.window as window_module  # pylint: disable=import-outside-toplevel
    from discographee.settings import get_settings  # pylint: disable=import-outside-toplevel

    class SynchronousThread:
        def __init__(self, target, args, daemon):
            self.target = target
            self.args = args
            self.daemon = daemon

        def start(self):
            self.target(*self.args)

    _patch_core(monkeypatch)
    monkeypatch.setattr(window_module, 'Thread', SynchronousThread)
    monkeypatch.setattr(
        window_module.GLib,
        'idle_add',
        lambda callback, *args: callback(*args),
    )
    (tmp_path / 'Disc 2').mkdir()
    (tmp_path / '01 - Snow.mp3').touch()
    (tmp_path / 'Disc 2' / '02 - Oakwood.mp3').touch()

    settings = get_settings()
    settings.set_boolean('include-subfolders', False)
    request.addfinalizer(lambda: settings.set_boolean('include-subfolders', False))

    window.start_folder_scan([str(tmp_path)], replace=True)
    assert window.file_list.files.get_n_items() == 1

    settings.set_boolean('include-subfolders', True)
    window.start_folder_scan([str(tmp_path)], replace=True)
    count = window.file_list.files.get_n_items()
    names = set()
    for index in range(count):
        names.add(window.file_list.files.get_item(index).name)
    assert count == 2
    assert names == {'01 - Snow.mp3', '02 - Oakwood.mp3'}


def test_disabling_search_clears_query(window):
    window.sidebar.search_entry.set_text('query')
    window.search_button.set_active(True)
    window.search_button.set_active(False)

    assert window.sidebar.search_entry.get_text() == ''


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

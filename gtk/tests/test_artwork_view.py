from gi import require_version

require_version('Gdk', '4.0')

# Pylint does not account for the required GI version check before imports
# pylint: disable=wrong-import-position
from gi.repository import Gdk, GLib
# pylint: enable=wrong-import-position


def _texture():
    return Gdk.MemoryTexture.new(
        1,
        1,
        Gdk.MemoryFormat.R8G8B8A8,
        GLib.Bytes.new(bytes((255, 0, 0, 255))),
        4,
    )


def test_starts_with_download_placeholder(artwork_view):
    assert artwork_view.stack.get_visible_child() is artwork_view.placeholder_button
    assert artwork_view.picture.get_paintable() is None
    assert artwork_view.has_artwork() is False


def test_shows_picture_when_artwork_is_set(artwork_view):
    texture = _texture()

    artwork_view.set_artwork(texture)

    assert artwork_view.stack.get_visible_child() is artwork_view.picture
    assert artwork_view.picture.get_paintable() is texture
    assert artwork_view.has_artwork() is True


def test_clearing_artwork_restores_placeholder(artwork_view):
    artwork_view.set_artwork(_texture())

    artwork_view.set_artwork(None)

    assert artwork_view.stack.get_visible_child() is artwork_view.placeholder_button
    assert artwork_view.picture.get_paintable() is None
    assert artwork_view.has_artwork() is False


def test_downloading_swaps_icon_for_spinner(artwork_view):
    artwork_view.set_downloading(True)

    assert artwork_view.is_downloading is True
    assert artwork_view.placeholder_stack.get_visible_child() is artwork_view.spinner
    assert artwork_view.placeholder_button.get_sensitive() is False

    artwork_view.set_downloading(False)

    assert artwork_view.is_downloading is False
    assert artwork_view.placeholder_stack.get_visible_child() is artwork_view.download_icon
    assert artwork_view.placeholder_button.get_sensitive() is True


def test_click_emits_download(artwork_view):
    emitted = []
    artwork_view.connect('download', lambda *_: emitted.append(True))

    artwork_view.placeholder_button.emit('clicked')

    assert emitted == [True]


def test_downloading_click_is_ignored(artwork_view):
    emitted = []
    artwork_view.connect('download', lambda *_: emitted.append(True))
    artwork_view.set_downloading(True)

    artwork_view.on_download_clicked()

    assert not emitted

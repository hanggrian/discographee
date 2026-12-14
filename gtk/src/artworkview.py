from gi import require_version

require_version('Gtk', '4.0')
require_version('Adw', '1')

# Pylint does not account for the required GI version checks before imports
# pylint: disable=wrong-import-position
from gi.repository import Adw, GObject, Gtk

from . import APP_GRESOURCE_PATH
# pylint: enable=wrong-import-position


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/artworkview.ui')
class DiscographeeArtworkView(Adw.Bin):
    __gtype_name__ = 'DiscographeeArtworkView'
    __gsignals__ = {
        'download': (GObject.SignalFlags.RUN_FIRST, None, ()),
    }

    stack = Gtk.Template.Child()
    placeholder_button = Gtk.Template.Child()
    placeholder_stack = Gtk.Template.Child()
    download_icon = Gtk.Template.Child()
    spinner = Gtk.Template.Child()
    picture = Gtk.Template.Child()

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self._downloading = False
        self.set_downloading(False)

    @property
    def is_downloading(self):
        return self._downloading

    def has_artwork(self):
        return self.stack.get_visible_child() is self.picture

    def set_artwork(self, texture):
        if texture is None:
            self.picture.set_paintable(None)
            self.stack.set_visible_child(self.placeholder_button)
            return
        self.picture.set_paintable(texture)
        self.stack.set_visible_child(self.picture)

    def set_downloading(self, downloading):
        self._downloading = downloading
        self.placeholder_button.set_sensitive(not downloading)
        if downloading:
            self.placeholder_stack.set_visible_child(self.spinner)
        else:
            self.placeholder_stack.set_visible_child(self.download_icon)

    @Gtk.Template.Callback()
    def on_download_clicked(self, *args):
        if not self._downloading:
            self.emit('download')

from gi import require_version

require_version('Gtk', '4.0')

# Pylint does not account for the required GI version check before imports
# pylint: disable=wrong-import-position
from gi.repository import GObject, Gtk

from . import APP_GRESOURCE_PATH

# Register the custom widget GTypes used by the sidebar template
from .artworkview import DiscographeeArtworkView  # pylint: disable=unused-import
from .filelist import DiscographeeFileList  # pylint: disable=unused-import
# pylint: enable=wrong-import-position


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/sidebar.ui')
class DiscographeeSidebar(Gtk.Box):
    __gtype_name__ = 'DiscographeeSidebar'
    __gsignals__ = {
        'search-mode-changed': (
            GObject.SignalFlags.RUN_FIRST,
            None,
            (bool,),  # pylint: disable=trailing-comma-single
        ),
    }

    search_bar = Gtk.Template.Child()
    search_entry = Gtk.Template.Child()
    album_art = Gtk.Template.Child()
    file_list = Gtk.Template.Child()

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.search_bar.connect(
            'notify::search-mode-enabled',
            self.on_search_mode_changed,
        )
        self.search_entry.connect('search-changed', self.on_search_changed)

    def get_search_mode(self):
        return self.search_bar.get_search_mode()

    def set_search_mode(self, enabled):
        self.search_bar.set_search_mode(enabled)

    def on_search_mode_changed(self, search_bar, _pspec):
        enabled = search_bar.get_search_mode()
        if not enabled:
            self.search_entry.set_text('')
        self.emit('search-mode-changed', enabled)

    def on_search_changed(self, entry):
        self.file_list.set_search_text(entry.get_text())

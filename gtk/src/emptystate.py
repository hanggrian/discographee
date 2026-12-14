from gi import require_version

require_version('Gtk', '4.0')
require_version('Adw', '1')

# Pylint does not account for the required GI version checks before imports
# pylint: disable=wrong-import-position
from gi.repository import Adw, GObject, Gtk

from . import APP_GRESOURCE_PATH
# pylint: enable=wrong-import-position


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/emptystate.ui')
class DiscographeeEmptyState(Adw.Bin):
    __gtype_name__ = 'DiscographeeEmptyState'
    __gsignals__ = {
        'open-folder': (GObject.SignalFlags.RUN_FIRST, None, ()),
    }

    status_page = Gtk.Template.Child()
    open_folder_button = Gtk.Template.Child()

    def set_icon_name(self, icon_name):
        self.status_page.set_icon_name(icon_name)

    @Gtk.Template.Callback()
    def on_open_folder_clicked(self, *args):
        self.emit('open-folder')

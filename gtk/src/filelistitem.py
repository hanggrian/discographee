from os.path import splitext

from gi import require_version

require_version('Gtk', '4.0')
require_version('Adw', '1')

# Pylint does not account for the required GI version checks before imports
# pylint: disable=wrong-import-position
from gi.repository import GObject, Gtk

from . import APP_GRESOURCE_PATH
# pylint: enable=wrong-import-position


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/filelistitem.ui')
class DiscographeeFileListItem(Gtk.Box):
    __gtype_name__ = 'DiscographeeFileListItem'

    modified_icon = Gtk.Template.Child()
    name_label = Gtk.Template.Child()
    remove_button = Gtk.Template.Child()

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.file = None
        self._on_remove = None
        self._bindings = []

        motion = Gtk.EventControllerMotion()
        motion.connect('enter', self.on_hover_enter)
        motion.connect('leave', self.on_hover_leave)
        self.add_controller(motion)

    def bind_to_file(self, file, on_remove):
        for binding in self._bindings:
            binding.unbind()
        self._bindings = [
            file.bind_property(
                'modified',
                self.modified_icon,
                'visible',
                GObject.BindingFlags.SYNC_CREATE,
            ),
            file.bind_property(
                'name',
                self.name_label,
                'label',
                GObject.BindingFlags.SYNC_CREATE,
                self.display_name,
            ),
            file.bind_property(
                'name',
                self,
                'tooltip-text',
                GObject.BindingFlags.SYNC_CREATE,
            ),
        ]

        self.file = file
        self._on_remove = on_remove
        self.remove_button.set_visible(False)

    def display_name(self, _binding, name):
        display_name, _extension = splitext(name)
        return display_name or name

    def on_hover_enter(self, *args):
        self.remove_button.set_visible(True)

    def on_hover_leave(self, *args):
        self.remove_button.set_visible(False)

    @Gtk.Template.Callback()
    def remove(self, *_args):
        if self._on_remove and self.file:
            self._on_remove(self.file)

# SPDX-License-Identifier: MIT

import gi

gi.require_version('Gtk', '4.0')

from gi.repository import Gio, GObject, Gtk  # noqa: E402

from . import APP_GRESOURCE_PATH  # noqa: E402


class DiscographeeFile(GObject.Object):
    __gtype_name__ = 'DiscographeeFile'

    def __init__(self, file):
        super().__init__()
        self.file = file

    @GObject.Property(type=str)
    def name(self):
        return self.file.get_basename()

    @GObject.Property(type=str)
    def path(self):
        return self.file.get_path()


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/filelistitem.ui')
class DiscographeeFileListItem(Gtk.Box):
    __gtype_name__ = 'DiscographeeFileListItem'

    name_label = Gtk.Template.Child()
    remove_button = Gtk.Template.Child()

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.file = None
        self._on_remove = None

        motion = Gtk.EventControllerMotion()
        motion.connect('enter', self.on_hover_enter)
        motion.connect('leave', self.on_hover_leave)
        self.add_controller(motion)

    def bind_to_file(self, file, on_remove):
        self.file = file
        self._on_remove = on_remove
        self.remove_button.set_visible(False)
        self.name_label.set_label(file.name)
        self.set_tooltip_text(file.name)

    def on_hover_enter(self, *args):
        self.remove_button.set_visible(True)

    def on_hover_leave(self, *args):
        self.remove_button.set_visible(False)

    @Gtk.Template.Callback()
    def remove(self, *args):
        if self._on_remove and self.file:
            self._on_remove(self.file)


class DiscographeeFileList(Gtk.ListView):
    __gtype_name__ = 'DiscographeeFileList'

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.files = Gio.ListStore(item_type=DiscographeeFile)
        self._search_text = ''

        self.filter = Gtk.CustomFilter.new(self.match_file, None)
        self.filter_model = Gtk.FilterListModel.new(self.files, self.filter)

        selection = Gtk.SingleSelection(model=self.filter_model)
        selection.set_autoselect(False)
        selection.set_can_unselect(True)
        self.set_model(selection)

        factory = Gtk.SignalListItemFactory()
        factory.connect('setup', self.on_setup)
        factory.connect('bind', self.on_bind)
        self.set_factory(factory)

        self._added_uris = set()

    def match_file(self, file, user_data):
        return self._search_text in file.name.lower()

    def set_search_text(self, text):
        self._search_text = text.strip().lower()
        self.filter.changed(Gtk.FilterChange.DIFFERENT)

    def clear(self):
        self.files.remove_all()
        self._added_uris.clear()

    def on_setup(self, factory, list_item):
        list_item.set_child(DiscographeeFileListItem())

    def on_bind(self, factory, list_item):
        list_item.get_child().bind_to_file(list_item.get_item(), self.remove_file)

    def add_file(self, file):
        uri = file.get_uri()
        if uri in self._added_uris:
            return False
        self._added_uris.add(uri)
        self.files.append(DiscographeeFile(file))
        return True

    def remove_file(self, file):
        found, index = self.files.find(file)
        if found:
            self._added_uris.discard(file.file.get_uri())
            self.files.remove(index)

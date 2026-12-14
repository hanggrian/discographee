from gi import require_version

require_version('Gtk', '4.0')

# Pylint does not account for the required GI version check before imports
# pylint: disable=wrong-import-position
from gi.repository import Gio, Gtk

from .file import DiscographeeFile
from .filelistitem import DiscographeeFileListItem
# pylint: enable=wrong-import-position


class DiscographeeFileList(Gtk.ListView):
    __gtype_name__ = 'DiscographeeFileList'

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.files = Gio.ListStore(item_type=DiscographeeFile)
        self._search_text = ''

        self.filter = Gtk.CustomFilter.new(self.match_file, None)
        self.filter_model = Gtk.FilterListModel.new(self.files, self.filter)

        selection = Gtk.SingleSelection(model=self.filter_model)
        selection.set_autoselect(True)
        selection.set_can_unselect(False)
        self.set_model(selection)

        factory = Gtk.SignalListItemFactory()
        factory.connect('setup', self.on_setup)
        factory.connect('bind', self.on_bind)
        self.set_factory(factory)

        self._opened_uris = set()

    def match_file(self, file, _user_data):
        return self._search_text in file.name.lower()

    def set_search_text(self, text):
        self._search_text = text.strip().lower()
        self.filter.changed(Gtk.FilterChange.DIFFERENT)

    def clear(self):
        self.files.remove_all()
        self._opened_uris.clear()

    def on_setup(self, factory, list_item):
        list_item.set_child(DiscographeeFileListItem())

    def on_bind(self, factory, list_item):
        list_item.get_child().bind_to_file(list_item.get_item(), self.remove_file)

    def add_file(self, file):
        uri = file.get_uri()
        if uri in self._opened_uris:
            return False
        self._opened_uris.add(uri)
        self.files.append(DiscographeeFile(file))
        return True

    def save_file(self, file):
        old_uri = file.file.get_uri()
        error = file.save()
        new_uri = file.file.get_uri()
        if new_uri != old_uri:
            self._opened_uris.discard(old_uri)
            self._opened_uris.add(new_uri)
        return error

    def remove_file(self, file):
        found, index = self.files.find(file)
        if not found:
            return
        self._opened_uris.discard(file.file.get_uri())
        self.files.remove(index)

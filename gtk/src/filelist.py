# SPDX-License-Identifier: MIT

from gettext import gettext
from os.path import splitext

from gi import require_version

require_version('Gtk', '4.0')

from gi.repository import Gio, GObject, Gtk  # noqa: E402

from . import APP_GRESOURCE_PATH  # noqa: E402
from .tags import read_lyrics, read_tags, save_file  # noqa: E402

FILENAME_FIELD = '__filename__'
LYRICS_FIELD = '__lyrics__'
SAVE_FIELDS = (FILENAME_FIELD, LYRICS_FIELD)


class DiscographeeFile(GObject.Object):
    __gtype_name__ = 'DiscographeeFile'

    def __init__(self, file):
        super().__init__()
        self.file = file
        self._modified = False
        self._tags_loaded = False
        self._lyrics_loaded = False
        self.original_tags = {}
        self.original_lyrics = ''
        self.draft_tags = {}

    @GObject.Property(type=str)
    def name(self):
        return self.file.get_basename()

    @GObject.Property(type=str)
    def path(self):
        return self.file.get_path()

    @GObject.Property(type=bool, default=False)
    def modified(self):
        return self._modified

    @modified.setter
    def modified(self, value):
        self._modified = value

    def load_tags(self):
        if not self._tags_loaded:
            self.original_tags = read_tags(self.file.get_path())
            self._tags_loaded = True

    def load_lyrics(self):
        if not self._lyrics_loaded:
            self.original_lyrics = read_lyrics(self.file.get_path()) or ''
            self._lyrics_loaded = True

    def original_value(self, field):
        if field == FILENAME_FIELD:
            return self.name
        if field == LYRICS_FIELD:
            self.load_lyrics()
            return self.original_lyrics
        return self.original_tags.get(field, '')

    def tag_value(self, field):
        if field in self.draft_tags:
            return self.draft_tags[field]
        return self.original_value(field)

    def set_tag_value(self, field, value):
        self.load_tags()
        if value == self.original_value(field):
            self.draft_tags.pop(field, None)
        else:
            self.draft_tags[field] = value
        self.modified = bool(self.draft_tags)

    def save(self):
        """Persist the drafts to disk, returning an error message or None."""
        changes = {}
        filename = self.draft_tags.get(FILENAME_FIELD)
        if filename is not None:
            changes['filename'] = filename
        tags = {
            field: value
            for field, value in self.draft_tags.items()
            if field not in SAVE_FIELDS
        }
        if tags:
            changes['tags'] = tags
        if LYRICS_FIELD in self.draft_tags:
            changes['lyrics'] = self.draft_tags[LYRICS_FIELD]
        if not changes:
            return None

        old_path = self.file.get_path()
        result = save_file(old_path, changes)
        if result is None:
            return gettext('Could not save the file')

        new_path = result.get('path')
        if new_path and new_path != old_path:
            self.file = Gio.File.new_for_path(new_path)
            self.draft_tags.pop(FILENAME_FIELD, None)
            self.notify('name')
            self.notify('path')

        error = result.get('error')
        if error:
            return error

        if tags:
            self.original_tags.update(tags)
        if LYRICS_FIELD in changes:
            self.original_lyrics = changes['lyrics']
        self.draft_tags.clear()
        self.modified = False
        return None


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
        selection.set_autoselect(True)
        selection.set_can_unselect(False)
        self.set_model(selection)

        factory = Gtk.SignalListItemFactory()
        factory.connect('setup', self.on_setup)
        factory.connect('bind', self.on_bind)
        self.set_factory(factory)

        self._opened_uris = set()

    def match_file(self, file, user_data):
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

from gettext import gettext

from gi.repository import Gio, GObject

from .tags import read_lyrics, read_tags, save_file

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
        if self._tags_loaded:
            return
        self.original_tags = read_tags(self.file.get_path())
        self._tags_loaded = True

    def load_lyrics(self):
        if self._lyrics_loaded:
            return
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
            changes['filename'] = filename.strip()
        # A dict comprehension cannot take a trailing comma.
        # pylint: disable=trailing-comma-multi
        tags = {
            field: value.strip()
            for field, value in self.draft_tags.items()
            if field not in SAVE_FIELDS
        }
        # pylint: enable=trailing-comma-multi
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
        if 'lyrics' in changes:
            self.original_lyrics = changes['lyrics']
        self.draft_tags.clear()
        self.modified = False
        return None

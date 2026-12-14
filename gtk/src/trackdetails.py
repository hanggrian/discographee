from gettext import gettext

from gi import require_version

require_version('Gtk', '4.0')
require_version('Adw', '1')

# Pylint does not account for the required GI version checks before imports
# pylint: disable=wrong-import-position
from gi.repository import Adw, GObject, Gtk

from . import APP_GRESOURCE_PATH
from .file import FILENAME_FIELD, LYRICS_FIELD
from .fileinfo import FileInfo, format_duration
from .numberentry import NumberEntryRow
# pylint: enable=wrong-import-position

METADATA_TAGS = (
    (gettext('Title'), 'title'),
    (gettext('Artist'), 'artist'),
    (gettext('Album'), 'album'),
    (gettext('Album artist'), 'albumartist'),
    (gettext('Genre'), 'genre'),
    (gettext('Release date'), 'date'),
)

NUMBER_TAGS = (
    (gettext('Number'), 'tracknumber'),
    (gettext('Total'), 'tracktotal'),
    (gettext('Disc'), 'discnumber'),
)

QUALITY_VALUES = ('low', 'high', 'max')


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/trackdetails.ui')
class DiscographeeTrackDetails(Gtk.ScrolledWindow):
    __gtype_name__ = 'DiscographeeTrackDetails'
    __gsignals__ = {
        'modified': (GObject.SignalFlags.RUN_FIRST, None, ()),
    }

    file_info_channels = Gtk.Template.Child()
    file_info_stream = Gtk.Template.Child()
    file_info_quality = Gtk.Template.Child()
    filename_list = Gtk.Template.Child()
    metadata_list = Gtk.Template.Child()
    track_number_list = Gtk.Template.Child()
    total_tracks_list = Gtk.Template.Child()
    disc_number_list = Gtk.Template.Child()
    lyrics_view = Gtk.Template.Child()

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self._file = None
        self._updating = False

        filename_row = Adw.EntryRow()
        filename_row.set_title(gettext('Filename'))
        self.filename_list.append(filename_row)

        self.tag_rows = {FILENAME_FIELD: filename_row}
        for label, field in METADATA_TAGS:
            self.tag_rows[field] = self._add_metadata_row(label)

        for listbox, (label, field) in zip(
            (self.track_number_list, self.total_tracks_list, self.disc_number_list),
            NUMBER_TAGS,
        ):
            row = NumberEntryRow()
            row.set_title(label)
            listbox.append(row)
            self.tag_rows[field] = row

        for field, row in self.tag_rows.items():
            row.connect('notify::text', self.on_tag_changed, field)
        self.lyrics_view.get_buffer().connect('changed', self.on_lyrics_changed)
        self.set_file(None)

    @property
    def file(self):
        return self._file

    def _add_metadata_row(self, title):
        row = Adw.EntryRow()
        row.set_title(title)
        self.metadata_list.append(row)
        return row

    def set_file(self, file):
        self._file = file
        if file is None:
            self._set_row_texts({})
            self.update_file_info()
            return

        file.load_tags()
        values = {field: file.tag_value(field) for field in self.tag_rows}
        values[LYRICS_FIELD] = file.tag_value(LYRICS_FIELD)
        self._set_row_texts(values)
        self.update_file_info()

    def _set_row_texts(self, values):
        self._updating = True
        try:
            for field, row in self.tag_rows.items():
                row.set_text(values.get(field, ''))
            self.lyrics_view.get_buffer().set_text(values.get(LYRICS_FIELD, ''))
        finally:
            self._updating = False

    def update_file_info(self):
        if self._file is None:
            self.file_info_channels.set_label('')
            self.file_info_stream.set_label('')
            self.file_info_quality.set_visible(False)
            return

        info = FileInfo(self._file.path)
        duration = format_duration(info.length)
        if info.channel_label and duration:
            self.file_info_channels.set_label(f'{info.channel_label} ({duration})')
        else:
            self.file_info_channels.set_label(info.channel_label or '')
        self.file_info_stream.set_label(info.stream_label or '')

        for quality in QUALITY_VALUES:
            self.file_info_quality.remove_css_class(f'quality-{quality}')
        if info.quality is None:
            self.file_info_quality.set_visible(False)
            return
        self.file_info_quality.set_label(info.quality.value.upper())
        self.file_info_quality.add_css_class(f'quality-{info.quality.value}')
        self.file_info_quality.set_visible(True)

    def on_tag_changed(self, row, _pspec, field):
        if self._updating or self._file is None:
            return
        self._file.set_tag_value(field, row.get_text())
        self.emit('modified')

    def on_lyrics_changed(self, buffer):
        if self._updating or self._file is None:
            return
        text = buffer.get_text(buffer.get_start_iter(), buffer.get_end_iter(), False)
        self._file.set_tag_value(LYRICS_FIELD, text)
        self.emit('modified')

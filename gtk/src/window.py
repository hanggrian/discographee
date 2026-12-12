# SPDX-License-Identifier: MIT

import os
import threading
from gettext import gettext as _
from gettext import ngettext

import gi

gi.require_version('Gtk', '4.0')
gi.require_version('Adw', '1')

from gi.repository import Adw, Gdk, Gio, GLib, Gtk  # noqa: E402

from . import APP_GRESOURCE_PATH  # noqa: E402
from .artwork import find_artwork  # noqa: E402
from .fileinfo import FileInfo, format_duration  # noqa: E402
from .filelist import DiscographeeFileList  # noqa: F401
from .filelist import FILENAME_FIELD, LYRICS_FIELD

AUDIO_MIMES = (
    'application/ogg',
    'application/x-ogg',
    'audio/aac',
    'audio/flac',
    'audio/mp3',
    'audio/mp4',
    'audio/mpeg',
    'audio/ogg',
    'audio/wav',
    'audio/x-flac',
    'audio/x-m4a',
    'audio/x-mp3',
    'audio/x-mpeg',
    'audio/x-ms-wma',
    'audio/x-vorbis+ogg',
    'audio/x-wav',
    'video/mp4',
    'video/x-ms-asf',
    'video/x-wmv',
)


METADATA_TAGS = (
    (_('Title'), 'title'),
    (_('Artist'), 'artist'),
    (_('Album'), 'album'),
    (_('Album artist'), 'albumartist'),
    (_('Genre'), 'genre'),
    (_('Release date'), 'date'),
)

NUMBER_TAGS = (
    (_('Number'), 'tracknumber'),
    (_('Total'), 'tracktotal'),
    (_('Disc'), 'discnumber'),
)


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/window.ui')
class DiscographeeWindow(Adw.ApplicationWindow):
    __gtype_name__ = 'DiscographeeWindow'

    container_stack = Gtk.Template.Child()
    no_file = Gtk.Template.Child()
    no_file_status = Gtk.Template.Child()
    open_folder_button = Gtk.Template.Child()
    split_view = Gtk.Template.Child()
    file_list = Gtk.Template.Child()
    toast_overlay = Gtk.Template.Child()
    search_button = Gtk.Template.Child()
    search_entry = Gtk.Template.Child()
    delete_button = Gtk.Template.Child()
    sync_button = Gtk.Template.Child()
    save_button = Gtk.Template.Child()
    drop_highlight_revealer = Gtk.Template.Child()
    filename_list = Gtk.Template.Child()
    metadata_list = Gtk.Template.Child()
    track_number_list = Gtk.Template.Child()
    total_tracks_list = Gtk.Template.Child()
    disc_number_list = Gtk.Template.Child()
    lyrics_card = Gtk.Template.Child()
    lyrics_view = Gtk.Template.Child()
    file_info_channels = Gtk.Template.Child()
    file_info_stream = Gtk.Template.Child()
    file_info_quality = Gtk.Template.Child()
    window_title = Gtk.Template.Child()
    album_art_stack = Gtk.Template.Child()
    album_art_placeholder = Gtk.Template.Child()
    album_art_picture = Gtk.Template.Child()

    def __init__(self, application, **kwargs):
        super().__init__(application=application, **kwargs)
        self.set_icon_name(application.get_application_id())
        self.no_file_status.set_icon_name(application.get_application_id())

        self.file_chooser = Gtk.FileDialog(modal=True)
        self.file_chooser.props.title = _('Open Folder')
        self.file_chooser.set_filters(None)
        self._updating_metadata = False

        self.search_button.connect('notify::active', self.on_search_toggled)
        self.search_entry.connect('search-changed', self.on_search_changed)
        self.filename_row = Adw.EntryRow()
        self.filename_row.set_title(_('Filename'))
        self.filename_list.append(self.filename_row)

        self._tag_rows = {FILENAME_FIELD: self.filename_row}
        for label, field in METADATA_TAGS:
            self._tag_rows[field] = self._add_metadata_row(self.metadata_list, label)

        for listbox, (label, field) in zip(
            (self.track_number_list, self.total_tracks_list, self.disc_number_list),
            NUMBER_TAGS,
        ):
            row = self._add_metadata_row(listbox, label)
            row.set_input_purpose(Gtk.InputPurpose.NUMBER)
            self._tag_rows[field] = row

        for field, row in self._tag_rows.items():
            row.connect('notify::text', self.on_tag_changed, field)
        self.lyrics_view.get_buffer().connect('changed', self.on_lyrics_changed)

        self._file_selection = self.file_list.get_model()
        self._file_selection.connect('notify::selected-item', self.update_file_info)
        self.file_list.files.connect('items-changed', self.update_file_info)
        self.file_list.files.connect('items-changed', self.update_container)
        self.file_list.files.connect('items-changed', self.update_save_action)

        self._scan_token = 0
        self.connect('destroy', self.on_destroy)
        self.update_container()
        self.update_save_action()
        self.update_file_info()

        css = Gtk.CssProvider()
        css.load_from_resource(f'{APP_GRESOURCE_PATH}/style.css')
        Gtk.StyleContext.add_provider_for_display(
            self.get_display(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        drop_target = Gtk.DropTarget.new(Gdk.FileList, Gdk.DragAction.COPY)
        drop_target.connect('enter', self.on_drop_enter)
        drop_target.connect('leave', self.on_drop_leave)
        drop_target.connect('drop', self.on_drop)
        self.add_controller(drop_target)

    def _add_metadata_row(self, listbox, title):
        row = Adw.EntryRow()
        row.set_title(title)
        listbox.append(row)
        return row

    @Gtk.Template.Callback()
    def open_folder_from_empty_state(self, *args):
        self.show_file_chooser()

    @Gtk.Template.Callback()
    def add_file(self, *args):
        self.show_file_chooser()

    def show_file_chooser(self):
        self.file_chooser.select_folder(self, None, self.on_file_chooser_opened)

    def on_file_chooser_opened(self, dialog, result):
        try:
            folder = dialog.select_folder_finish(result)
        except GLib.Error:
            return

        path = folder.get_path()
        self.load_paths([path] if path else [])

    def load_paths(self, paths):
        self.file_list.clear()
        self.search_button.set_active(False)

        roots = [path for path in paths if os.path.isdir(path)]
        if roots:
            self.start_folder_scan(roots)

    def start_folder_scan(self, roots):
        token = self._scan_token
        threading.Thread(target=self.scan_folders, args=(roots, token), daemon=True).start()

    def scan_folders(self, roots, token):
        paths = []
        for root in roots:
            try:
                filenames = sorted(os.listdir(root))
            except OSError:
                continue
            for filename in filenames:
                if filename.startswith('.'):
                    continue
                path = os.path.join(root, filename)
                if not os.path.isfile(path):
                    continue
                content_type, _uncertain = Gio.content_type_guess(path, None)
                if content_type in AUDIO_MIMES:
                    paths.append(path)
        GLib.idle_add(self.on_folders_scanned, paths, token)

    def on_folders_scanned(self, paths, token):
        if token != self._scan_token:
            return GLib.SOURCE_REMOVE
        for path in paths:
            self.file_list.add_file(Gio.File.new_for_path(path))

        if paths:
            title = ngettext('Opened %d file', 'Opened %d files', len(paths)) % len(paths)
        else:
            title = _('No audio files found')
        self.toast_overlay.add_toast(Adw.Toast(title=title))
        return GLib.SOURCE_REMOVE

    def update_file_info(self, *args):
        file = self.current_file()

        if file is None:
            self._album_art_folder = None
            self.album_art_stack.set_visible_child(self.album_art_placeholder)
            self.album_art_picture.set_paintable(None)
            self.window_title.set_subtitle('')
            self.window_title.set_tooltip_text(None)
            self._updating_metadata = True
            try:
                for row in self._tag_rows.values():
                    row.set_text('')
                self.lyrics_view.get_buffer().set_text('')
            finally:
                self._updating_metadata = False
            self.file_info_channels.set_label('')
            self.file_info_stream.set_label('')
            self.file_info_quality.set_visible(False)
            self.update_save_action()
            return

        file.load_tags()
        self._updating_metadata = True
        try:
            for field, row in self._tag_rows.items():
                row.set_text(file.tag_value(field))
            self.lyrics_view.get_buffer().set_text(file.tag_value(LYRICS_FIELD))
        finally:
            self._updating_metadata = False

        self.update_album_art(file)
        self.update_folder_subtitle(file)

        info = FileInfo(file.path)
        duration = format_duration(info.length)
        if info.channel_label and duration:
            self.file_info_channels.set_label(f'{info.channel_label} ({duration})')
        else:
            self.file_info_channels.set_label(info.channel_label or '')

        self.file_info_stream.set_label(info.stream_label or '')

        for quality in ('low', 'high', 'max'):
            self.file_info_quality.remove_css_class(f'quality-{quality}')
        if info.quality is None:
            self.file_info_quality.set_visible(False)
        else:
            self.file_info_quality.set_label(info.quality.value.upper())
            self.file_info_quality.add_css_class(f'quality-{info.quality.value}')
            self.file_info_quality.set_visible(True)

        self.update_save_action()

    def update_container(self, *args):
        has_files = self.file_list.files.get_n_items() > 0
        self.container_stack.set_visible_child(self.split_view if has_files else self.no_file)

    def current_file(self):
        file = self._file_selection.get_selected_item()
        if file is None and self.file_list.files.get_n_items() > 0:
            file = self.file_list.files.get_item(0)
        return file

    def on_tag_changed(self, row, _pspec, field):
        if self._updating_metadata:
            return
        file = self.current_file()
        if file is None:
            return
        file.set_tag_value(field, row.get_text())
        self.update_save_action()

    def on_lyrics_changed(self, buffer):
        if self._updating_metadata:
            return
        file = self.current_file()
        if file is None:
            return
        text = buffer.get_text(buffer.get_start_iter(), buffer.get_end_iter(), False)
        file.set_tag_value(LYRICS_FIELD, text)
        self.update_save_action()

    def has_unsaved_changes(self):
        return any(
            self.file_list.files.get_item(index).modified
            for index in range(self.file_list.files.get_n_items())
        )

    def update_folder_subtitle(self, file):
        folder = os.path.dirname(file.path)
        home = os.path.expanduser('~')
        display = '~' + folder[len(home):] if folder.startswith(home + os.sep) else folder
        self.window_title.set_subtitle(display)
        self.window_title.set_tooltip_text(folder)

    def update_album_art(self, file):
        folder = os.path.dirname(file.path)
        if folder == self._album_art_folder:
            return
        self._album_art_folder = folder

        artwork_path = find_artwork(folder)
        texture = None
        if artwork_path is not None:
            try:
                texture = Gdk.Texture.new_from_filename(artwork_path)
            except GLib.Error:
                texture = None

        if texture is None:
            self.album_art_picture.set_paintable(None)
            self.album_art_stack.set_visible_child(self.album_art_placeholder)
        else:
            self.album_art_picture.set_paintable(texture)
            self.album_art_stack.set_visible_child(self.album_art_picture)

    def update_save_action(self, *args):
        has_unsaved_changes = self.has_unsaved_changes()
        self.save_button.set_sensitive(has_unsaved_changes)

        application = self.get_application()
        if application is not None:
            action = application.lookup_action('save_metadata')
            if action is not None:
                action.set_enabled(has_unsaved_changes)

    def on_destroy(self, *args):
        self._scan_token += 1

    def on_drop_enter(self, target, x, y):
        self.drop_highlight_revealer.set_reveal_child(True)
        return Gdk.DragAction.COPY

    def on_drop_leave(self, target):
        self.drop_highlight_revealer.set_reveal_child(False)

    def on_drop(self, target, value, x, y):
        self.drop_highlight_revealer.set_reveal_child(False)

        paths = [file.get_path() for file in value.get_files() if file.get_path()]
        if len(paths) != 1 or not os.path.isdir(paths[0]):
            self.toast_overlay.add_toast(
                Adw.Toast(title=_('Drop a single folder'))
            )
            return False

        self.load_paths(paths)
        return True

    @Gtk.Template.Callback()
    def remove_files(self, *args):
        if not self.has_unsaved_changes():
            self.clear_files()
            return

        dialog = Adw.AlertDialog()
        dialog.set_heading(_('Save Changes?'))
        dialog.set_body(
            _("If you don't save your changes, they will be permanently lost.")
        )
        dialog.add_response('cancel', _('Cancel'))
        dialog.add_response('discard', _('Discard and Clear'))
        dialog.add_response('save', _('Save and Clear'))
        dialog.set_response_appearance('discard', Adw.ResponseAppearance.DESTRUCTIVE)
        dialog.set_default_response('save')
        dialog.set_close_response('cancel')
        dialog.connect('response', self.on_remove_files_response)
        self._remove_files_dialog = dialog
        dialog.present(self)

    def on_remove_files_response(self, dialog, response):
        if response == 'discard':
            self.clear_files()
        elif response == 'save':
            self.save_metadata()
            self.clear_files()

    def clear_files(self):
        self.file_list.clear()
        self.search_button.set_active(False)

    @Gtk.Template.Callback()
    def sync_metadata(self, *args):
        toast = Adw.Toast(title=_('Metadata sync is not available yet'))
        self.toast_overlay.add_toast(toast)

    @Gtk.Template.Callback()
    def save_metadata(self, *args):
        toast = Adw.Toast(title=_('Metadata saving is not available yet'))
        self.toast_overlay.add_toast(toast)

    def on_search_toggled(self, button, *args):
        if not button.get_active():
            self.search_entry.set_text('')

    def on_search_changed(self, entry):
        self.file_list.set_search_text(entry.get_text())

    @Gtk.Template.Callback()
    def show_sidebar(self, *args):
        self.split_view.set_show_sidebar(True)

    @Gtk.Template.Callback()
    def hide_sidebar(self, *args):
        self.split_view.set_show_sidebar(False)

# SPDX-License-Identifier: MIT

import os
import threading
from enum import Flag
from gettext import gettext as _
from gettext import ngettext

import gi

gi.require_version('Gtk', '4.0')
gi.require_version('Adw', '1')

from gi.repository import Adw, Gdk, Gio, GLib, Gtk  # noqa: E402

from . import APP_GRESOURCE_PATH  # noqa: E402
from .filelist import DiscographeeFileList  # noqa: F401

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


class FileDialogType(Flag):
    """Types of file opening dialogs."""

    TYPE_FILE = 1
    TYPE_FOLDER = 2
    MODE_OVERWRITE = 4
    MODE_INSERT = 8


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/window.ui')
class DiscographeeWindow(Adw.ApplicationWindow):
    __gtype_name__ = 'DiscographeeWindow'

    split_view = Gtk.Template.Child()
    file_list = Gtk.Template.Child()
    toast_overlay = Gtk.Template.Child()
    search_button = Gtk.Template.Child()
    search_entry = Gtk.Template.Child()
    delete_button = Gtk.Template.Child()
    sync_button = Gtk.Template.Child()
    save_button = Gtk.Template.Child()
    drop_highlight_revealer = Gtk.Template.Child()

    def __init__(self, application, **kwargs):
        super().__init__(application=application, **kwargs)
        self.set_icon_name(application.get_application_id())

        self.file_chooser = Gtk.FileDialog(modal=True)

        self.audio_file_filter = Gtk.FileFilter()
        for mime in AUDIO_MIMES:
            self.audio_file_filter.add_mime_type(mime)
        self.audio_file_filter.set_name(_('All supported audio files'))

        self._file_chooser_type = None

        self.search_button.connect('notify::active', self.on_search_toggled)
        self.search_entry.connect('search-changed', self.on_search_changed)
        self.file_list.files.connect('items-changed', self.update_list_actions)

        self._scan_token = 0
        self.connect('destroy', self.on_destroy)
        self.update_list_actions()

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

    @Gtk.Template.Callback()
    def add_file(self, *args):
        self.show_file_chooser(FileDialogType.TYPE_FILE | FileDialogType.MODE_INSERT)

    def configure_file_chooser(self, chooser):
        if chooser & FileDialogType.TYPE_FILE:
            if chooser & FileDialogType.MODE_OVERWRITE:
                self.file_chooser.props.title = _('Open File')
            elif chooser & FileDialogType.MODE_INSERT:
                self.file_chooser.props.title = _('Add File')
            else:
                raise ValueError
        elif chooser & FileDialogType.TYPE_FOLDER:
            if chooser & FileDialogType.MODE_OVERWRITE:
                self.file_chooser.props.title = _('Open Folder')
            else:
                raise ValueError
        else:
            raise ValueError

        if chooser & FileDialogType.TYPE_FILE:
            filters = Gio.ListStore.new(Gtk.FileFilter)
            filters.append(self.audio_file_filter)
            self.file_chooser.set_filters(filters)
        else:
            self.file_chooser.set_filters(None)

    def show_file_chooser(self, chooser):
        self.configure_file_chooser(chooser)
        self._file_chooser_type = chooser
        if chooser & FileDialogType.TYPE_FOLDER:
            self.file_chooser.select_multiple_folders(self, None, self.on_file_chooser_opened)
        else:
            self.file_chooser.open_multiple(self, None, self.on_file_chooser_opened)

    def on_file_chooser_opened(self, dialog, result):
        chooser = self._file_chooser_type
        try:
            if chooser & FileDialogType.TYPE_FOLDER:
                files = dialog.select_multiple_folders_finish(result)
            else:
                files = dialog.open_multiple_finish(result)
        except GLib.Error:
            return

        paths = []
        for i in range(files.get_n_items()):
            path = files.get_item(i).get_path()
            if path:
                paths.append(path)
        self.load_paths(chooser, paths)

    def load_paths(self, chooser, paths):
        if chooser & FileDialogType.MODE_OVERWRITE:
            self.file_list.clear()
            self.search_button.set_active(False)

        if chooser & FileDialogType.TYPE_FOLDER:
            roots = [path for path in paths if os.path.isdir(path)]
            if roots:
                self.start_folder_scan(roots)
            return

        for path in paths:
            self.file_list.add_file(Gio.File.new_for_path(path))

    def start_folder_scan(self, roots):
        self.toast_overlay.add_toast(Adw.Toast(title=_('Searching for audio files…')))
        token = self._scan_token
        threading.Thread(target=self.scan_folders, args=(roots, token), daemon=True).start()

    def scan_folders(self, roots, token):
        paths = []
        for root in roots:
            for dirpath, dirnames, filenames in os.walk(root):
                dirnames[:] = sorted(d for d in dirnames if not d.startswith('.'))
                for filename in sorted(filenames):
                    if filename.startswith('.'):
                        continue
                    path = os.path.join(dirpath, filename)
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
            title = ngettext('Added %d file', 'Added %d files', len(paths)) % len(paths)
        else:
            title = _('No audio files found')
        self.toast_overlay.add_toast(Adw.Toast(title=title))
        return GLib.SOURCE_REMOVE

    def update_list_actions(self, *args):
        has_files = self.file_list.files.get_n_items() > 0
        self.delete_button.set_sensitive(has_files)
        self.sync_button.set_sensitive(has_files)
        self.save_button.set_sensitive(has_files)

        application = self.get_application()
        if application is not None:
            for name in ('clear_files', 'sync_metadata', 'save_metadata'):
                action = application.lookup_action(name)
                if action is not None:
                    action.set_enabled(has_files)

    def on_destroy(self, *args):
        self._scan_token += 1

    def on_drop_enter(self, target, x, y):
        self.drop_highlight_revealer.set_reveal_child(True)
        return Gdk.DragAction.COPY

    def on_drop_leave(self, target):
        self.drop_highlight_revealer.set_reveal_child(False)

    def on_drop(self, target, value, x, y):
        self.drop_highlight_revealer.set_reveal_child(False)

        added = 0
        roots = []
        for file in value.get_files():
            path = file.get_path()
            if not path:
                continue
            if os.path.isdir(path):
                roots.append(path)
                continue
            content_type, _uncertain = Gio.content_type_guess(path, None)
            if content_type in AUDIO_MIMES and self.file_list.add_file(file):
                added += 1

        if roots:
            self.start_folder_scan(roots)
        elif added:
            self.toast_overlay.add_toast(
                Adw.Toast(title=ngettext('Added %d file', 'Added %d files', added) % added)
            )
        else:
            self.toast_overlay.add_toast(Adw.Toast(title=_('No audio files found')))
        return True

    @Gtk.Template.Callback()
    def remove_files(self, *args):
        dialog = Adw.AlertDialog()
        dialog.set_heading(_('Remove all files?'))
        dialog.set_body(
            _('All files will be removed from the list. This does not delete the files from disk.')
        )
        dialog.add_response('cancel', _('Cancel'))
        dialog.add_response('remove', _('Remove All'))
        dialog.set_response_appearance('remove', Adw.ResponseAppearance.DESTRUCTIVE)
        dialog.set_default_response('cancel')
        dialog.set_close_response('cancel')
        dialog.connect('response', self.on_remove_files_response)
        self._remove_files_dialog = dialog
        dialog.present(self)

    def on_remove_files_response(self, dialog, response):
        if response == 'remove':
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

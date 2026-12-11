# SPDX-License-Identifier: MIT

import sys
from gettext import gettext as _

import gi

gi.require_version('Gtk', '4.0')
gi.require_version('Adw', '1')

from gi.repository import Adw, Gio, Gtk  # noqa: E402

from . import APP_ID  # noqa: E402
from .window import DiscographeeWindow, FileDialogType  # noqa: E402


class Application(Adw.Application):
    def __init__(self, version='dev', devel=False):
        super().__init__(
            application_id=APP_ID,
            flags=Gio.ApplicationFlags.DEFAULT_FLAGS,
        )
        self.version = version
        self.devel = devel

    def do_startup(self):
        Adw.Application.do_startup(self)
        self._create_action('open_files', self.on_open_files_action, '<Ctrl>o')
        self._create_action('open_folders', self.on_open_folders_action, '<Ctrl>d')
        self.sync_metadata_action = self._create_action(
            'sync_metadata', self.on_sync_metadata_action
        )
        self.sync_metadata_action.set_enabled(False)
        self.save_metadata_action = self._create_action(
            'save_metadata', self.on_save_metadata_action
        )
        self.save_metadata_action.set_enabled(False)
        self.clear_files_action = self._create_action(
            'clear_files', self.on_clear_files_action
        )
        self.clear_files_action.set_enabled(False)
        self._create_action('about', self.on_about_action)
        self._create_action('quit', self.on_quit_action, '<Ctrl>q')

    def do_activate(self):
        win = self.props.active_window
        if not win:
            win = DiscographeeWindow(application=self)
        win.present()

    def _create_action(self, name, callback, accel=None):
        action = Gio.SimpleAction.new(name, None)
        action.connect('activate', callback)
        self.add_action(action)
        if accel:
            self.set_accels_for_action(f'app.{name}', (accel, None))
        return action

    def on_open_files_action(self, *args):
        self.props.active_window.show_file_chooser(
            FileDialogType.TYPE_FILE | FileDialogType.MODE_OVERWRITE
        )

    def on_open_folders_action(self, *args):
        self.props.active_window.show_file_chooser(
            FileDialogType.TYPE_FOLDER | FileDialogType.MODE_OVERWRITE
        )

    def on_sync_metadata_action(self, *args):
        self.props.active_window.sync_metadata()

    def on_save_metadata_action(self, *args):
        self.props.active_window.save_metadata()

    def on_clear_files_action(self, *args):
        self.props.active_window.remove_files()

    def on_about_action(self, *args):
        version = self.version + (' (dev)' if self.devel else '')
        about = Adw.AboutDialog(
            application_name=_('Discographee'),
            application_icon=APP_ID,
            developer_name='Hendra Anggrian',
            developers=['Hendra Anggrian https://github.com/hanggrian'],
            license_type=Gtk.License.MIT_X11,
            issue_url='https://github.com/hanggrian/discographee/issues',
            version=version,
            website='https://github.com/hanggrian/discographee',
        )
        about.present(self.props.active_window)

    def on_quit_action(self, *args):
        self.quit()


def main(version, devel):
    app = Application(version, devel)
    return app.run(sys.argv)

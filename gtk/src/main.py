from gettext import gettext
from sys import argv

from gi import require_version

require_version('Gtk', '4.0')
require_version('Adw', '1')

# Pylint does not account for the required GI version checks before imports
# pylint: disable=wrong-import-position
from gi.repository import Adw, Gio, Gtk

from . import APP_ID
from .window import DiscographeeWindow
# pylint: enable=wrong-import-position


class Application(Adw.Application):
    def __init__(self, version='dev', devel=False):
        super().__init__(application_id=APP_ID, flags=Gio.ApplicationFlags.DEFAULT_FLAGS)
        self.version = version
        self.devel = devel

    def do_startup(self):
        Adw.Application.do_startup(self)
        self._create_action('open_folders', self.on_open_folders_action, '<Ctrl>d')
        self._create_action('sync_metadata', self.on_sync_metadata_action)
        self.save_metadata_action = \
            self._create_action(
                'save_metadata',
                self.on_save_metadata_action,
                '<Ctrl>s',
            )
        self.save_metadata_action.set_enabled(False)
        self._create_action('clear_files', self.on_clear_files_action)
        self._create_action('preferences', self.on_preferences_action)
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

    def on_open_folders_action(self, *args):
        self.props.active_window.show_file_chooser()

    def on_sync_metadata_action(self, *args):
        self.props.active_window.sync_metadata()

    def on_save_metadata_action(self, *args):
        self.props.active_window.save_metadata()

    def on_clear_files_action(self, *args):
        self.props.active_window.remove_files()

    def on_preferences_action(self, *args):
        self.props.active_window.show_preferences_dialog()

    def on_about_action(self, *args):
        Adw \
            .AboutDialog(
            application_name=gettext('Discographee'),
            application_icon=APP_ID,
            developer_name='Hendra Anggrian',
            developers=['Hendra Anggrian https://github.com/hanggrian'],
            license_type=Gtk.License.APACHE_2_0,
            issue_url='https://github.com/hanggrian/discographee/issues/',
            version=self.version + (' (dev)' if self.devel else ''),
            website='https://hanggrian.github.io/discographee/',
        ).present(self.props.active_window)

    def on_quit_action(self, *args):
        self.quit()


def main(version, devel):
    return Application(version, devel).run(argv)

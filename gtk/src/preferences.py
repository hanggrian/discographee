from gi import require_version

require_version('Gtk', '4.0')
require_version('Adw', '1')

# Pylint does not account for the required GI version checks before imports
# pylint: disable=wrong-import-position
from gi.repository import Adw, Gio, Gtk

from . import APP_GRESOURCE_PATH
from .settings import COVER_ART_SIZES, cover_art_size_index, get_settings
# pylint: enable=wrong-import-position


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/preferences.ui')
class DiscographeePreferencesDialog(Adw.PreferencesDialog):
    __gtype_name__ = 'DiscographeePreferencesDialog'

    include_subfolders_check = Gtk.Template.Child()
    short_release_date_check = Gtk.Template.Child()
    cover_size_combo = Gtk.Template.Child()

    def __init__(self):
        super().__init__()
        self.settings = get_settings()
        self.settings.bind(
            'include-subfolders',
            self.include_subfolders_check,
            'active',
            Gio.SettingsBindFlags.DEFAULT,
        )
        self.settings.bind(
            'short-release-date',
            self.short_release_date_check,
            'active',
            Gio.SettingsBindFlags.DEFAULT,
        )
        self.cover_size_combo.set_selected(
            cover_art_size_index(self.settings.get_string('cover-art-size')),
        )
        self.cover_size_combo.connect('notify::selected', self.on_cover_size_changed)
        self.settings.connect(
            'changed::cover-art-size',
            self.on_cover_size_setting_changed,
        )

    def on_cover_size_changed(self, combo, _pspec):
        index = combo.get_selected()
        if 0 <= index < len(COVER_ART_SIZES):
            self.settings.set_string('cover-art-size', COVER_ART_SIZES[index])

    def on_cover_size_setting_changed(self, settings, key):
        index = cover_art_size_index(settings.get_string(key))
        if self.cover_size_combo.get_selected() != index:
            self.cover_size_combo.set_selected(index)

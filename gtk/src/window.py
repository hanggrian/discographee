# SPDX-License-Identifier: MIT

from gettext import gettext, ngettext
from os import listdir
from os.path import basename, dirname, isdir, isfile, join
from threading import Thread

from gi import require_version

require_version('Gtk', '4.0')
require_version('Adw', '1')

from gi.repository import Adw, Gdk, Gio, GLib, Gtk  # noqa: E402

from . import APP_GRESOURCE_PATH  # noqa: E402
from .artwork import find_artwork  # noqa: E402
from .fileinfo import FileInfo, format_duration  # noqa: E402
from .filelist import DiscographeeFileList  # noqa: F401
from .filelist import FILENAME_FIELD, LYRICS_FIELD
from .musicbrainz import run_cover_download, run_lookup, run_release_search  # noqa: E402
from .settings import COVER_ART_SIZES, cover_art_size_index, get_settings  # noqa: E402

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
    artwork_placeholder_stack = Gtk.Template.Child()
    album_art_download_icon = Gtk.Template.Child()
    album_art_spinner = Gtk.Template.Child()
    album_art_picture = Gtk.Template.Child()

    def __init__(self, application, **kwargs):
        super().__init__(application=application, **kwargs)
        self.set_icon_name(application.get_application_id())
        self.no_file_status.set_icon_name(application.get_application_id())

        self.file_chooser = Gtk.FileDialog(modal=True)
        self.file_chooser.props.title = gettext('Open Folder')
        self.file_chooser.set_filters(None)
        self._updating_metadata = False

        self.search_button.connect('notify::active', self.on_search_toggled)
        self.search_entry.connect('search-changed', self.on_search_changed)
        self.filename_row = Adw.EntryRow()
        self.filename_row.set_title(gettext('Filename'))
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
        self._sync_token = 0
        self._cover_token = 0
        self._downloading_cover = False
        self.set_artwork_downloading(False)
        self.connect('destroy', self.on_destroy)
        self.update_container()
        self.update_save_action()
        self.update_file_info()

        css = Gtk.CssProvider()
        css.load_from_resource(f'{APP_GRESOURCE_PATH}/style.css')
        Gtk.StyleContext.add_provider_for_display(
            self.get_display(),
            css,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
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
        roots = [path for path in paths if isdir(path)]
        if not roots:
            return

        if self.has_unsaved_changes():
            self.show_save_changes_dialog(
                lambda: self.start_folder_scan(roots, replace=True)
            )
        else:
            self.start_folder_scan(roots, replace=True)

    def start_folder_scan(self, roots, replace=False):
        token = self._scan_token
        Thread(target=self.scan_folders, args=(roots, token, replace), daemon=True).start()

    def scan_folders(self, roots, token, replace=False):
        paths = []
        for root in roots:
            try:
                filenames = sorted(listdir(root))
            except OSError:
                continue
            for filename in filenames:
                if filename.startswith('.'):
                    continue
                path = join(root, filename)
                if not isfile(path):
                    continue
                content_type, _uncertain = Gio.content_type_guess(path, None)
                if content_type in AUDIO_MIMES:
                    paths.append(path)
        GLib.idle_add(self.on_folders_scanned, paths, token, replace)

    def on_folders_scanned(self, paths, token, replace=False):
        if token != self._scan_token:
            return GLib.SOURCE_REMOVE

        # Only replace existing entries if the folder actually contains audio.
        if paths and replace:
            self.file_list.clear()
            self.search_button.set_active(False)

        for path in paths:
            self.file_list.add_file(Gio.File.new_for_path(path))

        if paths:
            title = ngettext('Opened %d file', 'Opened %d files', len(paths)) % len(paths)
        else:
            title = gettext('No audio files found')
        self.toast_overlay.add_toast(Adw.Toast(title=title))
        return GLib.SOURCE_REMOVE

    def update_file_info(self, *args):
        file = self.current_file()

        if file is None:
            self._album_art_folder = None
            self.album_art_stack.set_visible_child(self.album_art_placeholder)
            self.album_art_picture.set_paintable(None)
            self.window_title.set_title(gettext('Discographee'))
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
        self.update_window_title(file)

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

    def update_window_title(self, file):
        count = self.file_list.files.get_n_items()
        if file is None or count == 0:
            self.window_title.set_title(gettext('Discographee'))
            self.window_title.set_subtitle('')
            self.window_title.set_tooltip_text(None)
            return

        folder = dirname(file.path)
        self.window_title.set_title(basename(folder) or folder)
        self.window_title.set_subtitle(
            ngettext('%d audio file', '%d audio files', count) % count,
        )
        self.window_title.set_tooltip_text(folder)

    def update_album_art(self, file):
        folder = dirname(file.path)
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

    def set_artwork_downloading(self, downloading):
        self._downloading_cover = downloading
        self.album_art_placeholder.set_sensitive(not downloading)
        if downloading:
            self.artwork_placeholder_stack.set_visible_child(self.album_art_spinner)
        else:
            self.artwork_placeholder_stack.set_visible_child(self.album_art_download_icon)

    @Gtk.Template.Callback()
    def download_artwork(self, *args):
        if self._downloading_cover or self.current_file() is None:
            return
        if self.album_art_stack.get_visible_child() is not self.album_art_placeholder:
            return

        file = self.current_file()
        file.load_tags()
        size = get_settings().get_string('cover-art-size')
        release_id = file.tag_value('musicbrainz_albumid').strip()
        if release_id:
            self.start_cover_download('release', release_id, size)
            return
        group_id = file.tag_value('musicbrainz_releasegroupid').strip()
        if group_id:
            self.start_cover_download('release-group', group_id, size)
            return

        artist, album = self.cover_search_terms(file)
        if artist and album:
            self.start_cover_search(artist, album, size)
        else:
            self.show_musicbrainz_warning()

    def cover_search_terms(self, file):
        album = file.tag_value('album').strip()
        artist = (file.tag_value('albumartist') or file.tag_value('artist')).strip()
        if album and artist:
            return artist, album
        return self.musicbrainz_search_terms()

    def start_cover_download(self, entity, mbid, size):
        file = self.current_file()
        if file is None:
            return
        self.start_cover_task(dirname(file.path), entity, mbid, size)

    def start_cover_search(self, artist, album, size):
        file = self.current_file()
        if file is None:
            return
        self.start_cover_task(dirname(file.path), 'release', None, size, artist, album)

    def start_cover_task(self, folder, entity, mbid, size, artist=None, album=None):
        self.set_artwork_downloading(True)
        token = self._cover_token
        Thread(
            target=self.download_cover,
            args=(folder, entity, mbid, size, artist, album, token),
            daemon=True,
        ).start()

    def download_cover(self, folder, entity, mbid, size, artist, album, token):
        if mbid is None:
            try:
                results = run_release_search(artist, album)
            except Exception:
                results = []
            if results:
                mbid = results[0]['id']
        artwork = None
        if mbid is not None:
            try:
                artwork = run_cover_download(entity, mbid, size, folder)
            except Exception:
                artwork = None
        GLib.idle_add(self.on_cover_downloaded, artwork, token)

    def on_cover_downloaded(self, artwork, token):
        if token != self._cover_token:
            return GLib.SOURCE_REMOVE
        self.set_artwork_downloading(False)
        if artwork is None:
            title = gettext('Could not download the artwork')
            self.toast_overlay.add_toast(Adw.Toast(title=title))
            return GLib.SOURCE_REMOVE

        self._album_art_folder = None
        if self.current_file() is not None:
            self.update_album_art(self.current_file())
        self.toast_overlay.add_toast(Adw.Toast(title=gettext('Artwork downloaded')))
        return GLib.SOURCE_REMOVE

    def update_save_action(self, *args):
        has_unsaved_changes = self.has_unsaved_changes()
        self.save_button.set_sensitive(has_unsaved_changes)

        application = self.get_application()
        if application is None:
            return
        action = application.lookup_action('save_metadata')
        if action is not None:
            action.set_enabled(has_unsaved_changes)

    def on_destroy(self, *args):
        self._scan_token += 1
        self._sync_token += 1
        self._cover_token += 1

    def on_drop_enter(self, target, x, y):
        self.drop_highlight_revealer.set_reveal_child(True)
        return Gdk.DragAction.COPY

    def on_drop_leave(self, target):
        self.drop_highlight_revealer.set_reveal_child(False)

    def on_drop(self, target, value, x, y):
        self.drop_highlight_revealer.set_reveal_child(False)

        paths = [file.get_path() for file in value.get_files() if file.get_path()]
        if len(paths) != 1 or not isdir(paths[0]):
            self.toast_overlay.add_toast(Adw.Toast(title=gettext('Drop a single folder')))
            return False

        self.load_paths(paths)
        return True

    @Gtk.Template.Callback()
    def remove_files(self, *args):
        if not self.has_unsaved_changes():
            self.clear_files()
            return

        self.show_save_changes_dialog(self.clear_files)

    def show_save_changes_dialog(self, on_proceed):
        dialog = Adw.AlertDialog()
        dialog.set_heading(gettext('Save Changes?'))
        dialog.set_body(gettext("If you don't save your changes, they will be permanently lost."))
        dialog.add_response('cancel', gettext('Cancel'))
        dialog.add_response('discard', gettext('Discard and Clear'))
        dialog.add_response('save', gettext('Save and Clear'))
        dialog.set_response_appearance('discard', Adw.ResponseAppearance.DESTRUCTIVE)
        dialog.set_default_response('save')
        dialog.set_close_response('cancel')
        dialog.connect('response', self.on_save_changes_response)
        self._pending_action = on_proceed
        self._save_changes_dialog = dialog
        dialog.present(self)

    def on_save_changes_response(self, dialog, response):
        action = self._pending_action
        self._pending_action = None
        if action is None:
            return
        if response == 'discard':
            action()
        elif response == 'save':
            if self.save_metadata():
                action()

    def clear_files(self):
        self.file_list.clear()
        self.search_button.set_active(False)

    def show_preferences_dialog(self, *args):
        self.preferences_dialog = DiscographeePreferencesDialog()
        self.preferences_dialog.present(self)

    @Gtk.Template.Callback()
    def sync_metadata(self, *args):
        album_ids = []
        track_ids = []
        files_with_ids = 0
        for index in range(self.file_list.files.get_n_items()):
            file = self.file_list.files.get_item(index)
            file.load_tags()

            album_id = file.tag_value('musicbrainz_albumid').strip()
            track_id = file.tag_value('musicbrainz_trackid').strip()
            if album_id and album_id not in album_ids:
                album_ids.append(album_id)
            if track_id and track_id not in track_ids:
                track_ids.append(track_id)
            if album_id or track_id:
                files_with_ids += 1

        if album_ids or track_ids:
            # Album-focused: one lookup, preferring the album ID over track IDs.
            if album_ids:
                self.start_musicbrainz_lookup('release', album_ids[0])
            else:
                self.start_musicbrainz_lookup('recording', track_ids[0])
            return

        # No IDs in the file metadata: discover one from the existing tags.
        artist, album = self.musicbrainz_search_terms()
        if artist and album:
            self.start_musicbrainz_search(artist, album)
        else:
            self.show_musicbrainz_warning()

    def start_musicbrainz_lookup(self, entity, mbid):
        self.sync_button.set_sensitive(False)
        token = self._sync_token
        Thread(
            target=self.lookup_musicbrainz,
            args=(entity, mbid, token),
            daemon=True,
        ).start()

    def musicbrainz_search_terms(self):
        for index in range(self.file_list.files.get_n_items()):
            file = self.file_list.files.get_item(index)
            file.load_tags()
            album = file.tag_value('album').strip()
            artist = (file.tag_value('albumartist') or file.tag_value('artist')).strip()
            if album and artist:
                return artist, album
        return None, None

    def start_musicbrainz_search(self, artist, album):
        self.sync_button.set_sensitive(False)
        token = self._sync_token
        Thread(
            target=self.search_musicbrainz,
            args=(artist, album, token),
            daemon=True,
        ).start()

    def search_musicbrainz(self, artist, album, token):
        try:
            results = run_release_search(artist, album)
        except Exception:
            results = []
        GLib.idle_add(self.on_musicbrainz_search, results, token)

    def on_musicbrainz_search(self, results, token):
        if token != self._sync_token:
            return GLib.SOURCE_REMOVE

        if not results:
            self.sync_button.set_sensitive(True)
            self.show_musicbrainz_warning()
            return GLib.SOURCE_REMOVE

        # Reuse the normal lookup path with the discovered ID.
        self.start_musicbrainz_lookup('release', results[0]['id'])
        return GLib.SOURCE_REMOVE

    def lookup_musicbrainz(self, entity, mbid, token):
        try:
            data = run_lookup(entity, mbid)
        except Exception:
            data = None
        GLib.idle_add(self.on_musicbrainz_lookup, entity, data, token)

    def on_musicbrainz_lookup(self, entity, data, token):
        if token != self._sync_token:
            return GLib.SOURCE_REMOVE

        self.sync_button.set_sensitive(True)
        if data is None:
            self.show_musicbrainz_failure()
            return GLib.SOURCE_REMOVE

        self._musicbrainz_data = data
        if entity == 'release':
            count = self.apply_musicbrainz_release(data)
        else:
            count = self.apply_musicbrainz_recording(data)

        self.update_file_info()
        self.update_save_action()
        title = ngettext(
            'Applied MusicBrainz metadata to %d file',
            'Applied MusicBrainz metadata to %d files',
            count,
        ) % count
        self.toast_overlay.add_toast(Adw.Toast(title=title))
        return GLib.SOURCE_REMOVE

    def apply_musicbrainz_release(self, data):
        files = self.musicbrainz_targets()
        remaining = list(data.get('tracks', []))
        artist = ', '.join(data.get('artists', []))
        genre = '; '.join(data.get('genres', []))
        track_total = data.get('track_total', 0)
        date = data.get('date', '')
        if date and get_settings().get_boolean('short-release-date'):
            date = date[:4]

        assigned = {}
        for file in files:
            number = file.tag_value('tracknumber').strip()
            if not number:
                continue
            for index, track in enumerate(remaining):
                if str(track['number']).strip() == number:
                    assigned[id(file)] = remaining.pop(index)
                    break

        for file in files:
            if id(file) in assigned:
                continue
            title = file.tag_value('title').strip().casefold()
            if not title:
                continue
            for index, track in enumerate(remaining):
                if track['title'].casefold() == title:
                    assigned[id(file)] = remaining.pop(index)
                    break

        for file in files:
            if id(file) not in assigned and remaining:
                assigned[id(file)] = remaining.pop(0)

        for file in files:
            track = assigned.get(id(file))
            file.set_tag_value('album', data.get('title', ''))
            if artist:
                file.set_tag_value('albumartist', artist)
            if genre:
                file.set_tag_value('genre', genre)
            if date:
                file.set_tag_value('date', date)
            if track_total:
                file.set_tag_value('tracktotal', str(track_total))
            if track is not None:
                file.set_tag_value('tracknumber', str(track['number']))
                file.set_tag_value('discnumber', str(track['disc']))
                if track['title']:
                    file.set_tag_value('title', track['title'])
                track_artist = ', '.join(track.get('artists', []))
                if track_artist:
                    file.set_tag_value('artist', track_artist)
        return len(files)

    def apply_musicbrainz_recording(self, data):
        files = self.musicbrainz_targets()
        artist = ', '.join(data.get('artists', []))
        for file in files:
            if data.get('title'):
                file.set_tag_value('title', data['title'])
            if artist:
                file.set_tag_value('artist', artist)
        return len(files)

    def musicbrainz_targets(self):
        files = [
            self.file_list.files.get_item(index)
            for index in range(self.file_list.files.get_n_items())
        ]
        for file in files:
            file.load_tags()
        return files

    def show_musicbrainz_warning(self):
        self.show_musicbrainz_dialog(
            gettext('No MusicBrainz ID found'),
            gettext('Discographee could not find a MusicBrainz ID for these files.'),
        )

    def show_musicbrainz_failure(self):
        self.show_musicbrainz_dialog(
            gettext('MusicBrainz lookup failed'),
            gettext('Discographee could not load metadata from MusicBrainz.'),
        )

    def show_musicbrainz_dialog(self, heading, body):
        dialog = Adw.AlertDialog()
        dialog.set_heading(heading)
        dialog.set_body(body)
        dialog.add_response('close', gettext('OK'))
        dialog.set_close_response('close')
        self._musicbrainz_warning = dialog
        dialog.present(self)

    @Gtk.Template.Callback()
    def save_metadata(self, *args):
        saved = 0
        failed = 0
        for index in range(self.file_list.files.get_n_items()):
            file = self.file_list.files.get_item(index)
            if not file.modified:
                continue
            if self.file_list.save_file(file) is None:
                saved += 1
            else:
                failed += 1

        self.update_file_info()
        self.update_save_action()

        if failed:
            title = ngettext(
                'Could not save %d file',
                'Could not save %d files',
                failed,
            ) % failed
            self.toast_overlay.add_toast(Adw.Toast(title=title))
            return False
        if saved:
            title = ngettext('Saved %d file', 'Saved %d files', saved) % saved
            self.toast_overlay.add_toast(Adw.Toast(title=title))
        return True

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


@Gtk.Template(resource_path=f'{APP_GRESOURCE_PATH}/ui/preferences.ui')
class DiscographeePreferencesDialog(Adw.PreferencesDialog):
    __gtype_name__ = 'DiscographeePreferencesDialog'

    short_release_date_check = Gtk.Template.Child()
    cover_size_combo = Gtk.Template.Child()

    def __init__(self):
        super().__init__()
        self.settings = get_settings()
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

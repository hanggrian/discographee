/*
 * Discographee core library.
 *
 * Shared, OS-independent functionality used by the GTK and macOS front ends:
 * audio file metadata, file saving and renaming, stream information, sidecar
 * lyrics, MusicBrainz and cover art.
 *
 * All JSON-returning functions return a newly allocated UTF-8 JSON string
 * that must be released with dc_free(). On failure they return NULL and
 * dc_last_error() describes the problem.
 */

#ifndef DISCOGRAPHEE_CORE_H
#define DISCOGRAPHEE_CORE_H

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Reads the tags of an audio file.
 *
 * Returns a JSON object with any of these keys:
 *   title, artist, album, albumartist, genre, date, tracknumber,
 *   tracktotal, discnumber, musicbrainz_albumid,
 *   musicbrainz_albumartistid, musicbrainz_artistid,
 *   musicbrainz_trackid, musicbrainz_releasetrackid,
 *   musicbrainz_releasegroupid
 * Missing tags are omitted; a file without tags yields "{}".
 */
char *dc_read_tags_json(const char *path);

/*
 * Writes the given JSON tag object to an audio file.
 *
 * Only the keys listed for dc_read_tags_json are considered. An empty string
 * removes the tag; omitted keys are left untouched.
 *
 * Returns 0 on success and -1 on failure.
 */
int dc_write_tags_json(const char *path, const char *json);

/*
 * Reads stream information of an audio file.
 *
 * Returns a JSON object with:
 *   format          uppercase file extension, e.g. "FLAC"
 *   stream          true when stream information could be read
 *   channels        integer or null
 *   length          seconds (double) or null
 *   sample_rate     Hz (integer) or null
 *   bits_per_sample integer or null
 *   bitrate         kbps (integer) or null
 *   quality         "low", "high", "max" or null (TIDAL-style tiers)
 *   stream_label    human-readable stream description, e.g.
 *                   "44.1 kHz / 16 bit FLAC" or "320 kbps MP3"; MP3 omits
 *                   the sample rate and the key is omitted for files without
 *                   a known extension
 */
char *dc_read_file_info_json(const char *path);

/*
 * Reads the sidecar LRC lyrics of an audio file ("<name>.lrc" or
 * "<name>.LRC", case-insensitive extension).
 *
 * Returns {"lyrics": "<raw file contents>"} or "{}" when absent.
 */
char *dc_read_lyrics_json(const char *path);

/*
 * Writes the sidecar LRC lyrics of an audio file next to it.
 *
 * The file is saved as "<name>.lrc", keeping the extension case of an
 * existing sidecar. Empty lyrics remove the sidecar instead.
 *
 * Returns 0 on success and -1 on failure.
 */
int dc_write_lyrics(const char *path, const char *lyrics);

/*
 * Removes the sidecar LRC lyrics of an audio file ("<name>.lrc" or
 * "<name>.LRC"), if present.
 *
 * Returns 1 when a file was removed, 0 when there was nothing to remove and
 * -1 on failure.
 */
int dc_remove_lyrics(const char *path);

/*
 * Moves the sidecar LRC lyrics of a renamed audio file.
 *
 * Looks for "<old_name>.lrc" or "<old_name>.LRC" and renames it to
 * "<new_name>" with the same extension case.
 *
 * Returns 1 when a sidecar was moved, 0 when there was none and -1 on
 * failure.
 */
int dc_move_lyrics(const char *old_path, const char *new_path);

/*
 * Saves pending changes to an audio file in a single call.
 *
 * Input JSON may contain:
 *   filename  new base name; the file is renamed when it differs
 *   tags      object of tag values; empty strings remove tags
 *   lyrics    sidecar lyrics contents; empty string removes the sidecar
 * A rename also moves the LRC sidecar to the new name.
 *
 * Returns a JSON object with:
 *   path   current path of the file, updated when it was renamed
 *   error  message when saving failed; earlier steps may already be applied
 *
 * Returns NULL for invalid arguments or malformed JSON.
 */
char *dc_save_file_json(const char *path, const char *json);

/*
 * Searches MusicBrainz releases by album and artist.
 *
 * Returns {"releases": [{"id", "title", "score"}, ...]}.
 */
char *dc_mb_search_release_json(const char *artist, const char *album);

/*
 * Looks up a MusicBrainz release.
 *
 * Returns a JSON object with:
 *   id, title, date, country, status, release_group
 *   release_group_id  MusicBrainz ID of the release group
 *   artists        array of credited artist names
 *   artist_ids     array of credited artist IDs, aligned with artists
 *   genres         array of genre names
 *   track_total    number of tracks across all media
 *   tracks         array of {disc, number, title, length, id, recording_id,
 *                  artists, artist_ids}; id is the release track ID
 */
char *dc_mb_lookup_release_json(const char *mbid);

/*
 * Looks up a MusicBrainz recording.
 *
 * Returns {"id", "title", "length", "artists", "artist_ids"}.
 */
char *dc_mb_lookup_recording_json(const char *mbid);

/*
 * Downloads the front cover art of a MusicBrainz release or release group.
 *
 * entity is "release" or "release-group"; size is "250", "500" or "1200"
 * (NULL or an empty string uses 500). The image is saved into the folder as
 * "cover.jpg" or "cover.png", depending on the downloaded format.
 *
 * Returns {"path": "<saved file>"}.
 */
char *dc_mb_download_cover_json(
    const char *entity,
    const char *mbid,
    const char *size,
    const char *folder
);

/*
 * Downloads the front cover art for a release, falling back to its release
 * group and then to a MusicBrainz release search.
 *
 * release_id and release_group_id may be NULL or empty when unknown. artist
 * and album may be NULL or empty to skip the search fallback. Candidates are
 * tried in order until one has cover art: the release, its release group,
 * then up to five search results. The image is saved like
 * dc_mb_download_cover_json().
 *
 * Returns {"path": "<saved file>"} or NULL with dc_last_error() set.
 */
char *dc_mb_download_cover_search_json(
    const char *release_id,
    const char *release_group_id,
    const char *artist,
    const char *album,
    const char *size,
    const char *folder
);

/* Returns the error message of the last failed call in this thread. */
const char *dc_last_error(void);

/* Releases memory owned by the library. */
void dc_free(char *ptr);

#ifdef __cplusplus
}
#endif

#endif

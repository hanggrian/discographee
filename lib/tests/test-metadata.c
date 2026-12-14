#include <string.h>

#include <glib.h>
#include <jansson.h>

#include "discographee/core.h"

#include "test-helpers.h"

static void test_rejects_null_arguments(void) {
    g_assert_null(dc_read_tags_json(NULL));
    g_assert_cmpstr(dc_last_error(), ==, "No file path given");

    g_assert_cmpint(dc_write_tags_json(NULL, "{}"), ==, -1);
    g_assert_cmpstr(dc_last_error(), ==, "No file path given");

    g_assert_cmpint(dc_write_tags_json("/nonexistent", NULL), ==, -1);
    g_assert_cmpstr(dc_last_error(), ==, "No tags given");

    g_assert_null(dc_read_file_info_json(NULL));
    g_assert_cmpstr(dc_last_error(), ==, "No file path given");

    g_assert_null(dc_read_lyrics_json(NULL));
    g_assert_cmpstr(dc_last_error(), ==, "No file path given");

    g_assert_cmpint(dc_write_lyrics(NULL, "lyrics"), ==, -1);
    g_assert_cmpstr(dc_last_error(), ==, "No file path given");

    g_assert_cmpint(dc_remove_lyrics(NULL), ==, -1);
    g_assert_cmpstr(dc_last_error(), ==, "No file path given");

    g_assert_cmpint(dc_move_lyrics(NULL, "/nonexistent"), ==, -1);
    g_assert_cmpstr(dc_last_error(), ==, "No file path given");

    g_assert_null(dc_save_file_json(NULL, "{}"));
    g_assert_cmpstr(dc_last_error(), ==, "No file path given");

    g_assert_null(dc_save_file_json("/nonexistent", NULL));
    g_assert_cmpstr(dc_last_error(), ==, "No changes given");
}

static void test_rejects_invalid_json(void) {
    g_assert_cmpint(dc_write_tags_json("/nonexistent", "not json"), ==, -1);
    g_assert_nonnull(strstr(dc_last_error(), "Invalid tags JSON"));

    g_assert_cmpint(dc_write_tags_json("/nonexistent", "[]"), ==, -1);
    g_assert_cmpstr(dc_last_error(), ==, "Tags JSON must be an object");

    g_assert_null(dc_save_file_json("/nonexistent", "not json"));
    g_assert_nonnull(strstr(dc_last_error(), "Invalid changes JSON"));

    g_assert_null(dc_save_file_json("/nonexistent", "[]"));
    g_assert_cmpstr(dc_last_error(), ==, "Changes JSON must be an object");
}

static void test_file_info_missing_file(void) {
    json_t *root = test_parse_json(
        dc_read_file_info_json("/nonexistent/Discographee Test.FLAC")
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "format")),
        ==,
        "FLAC"
    );
    g_assert_true(json_is_false(json_object_get(root, "stream")));
    g_assert_true(json_is_null(json_object_get(root, "channels")));
    g_assert_true(json_is_null(json_object_get(root, "sample_rate")));
    g_assert_true(json_is_null(json_object_get(root, "quality")));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "stream_label")),
        ==,
        "FLAC"
    );
    json_decref(root);

    root = test_parse_json(
        dc_read_file_info_json("/nonexistent/Discographee Test")
    );
    g_assert_null(json_object_get(root, "format"));
    g_assert_true(json_is_false(json_object_get(root, "stream")));
    g_assert_null(json_object_get(root, "stream_label"));
    json_decref(root);
}

static void test_file_info_valid_wav(void) {
    char *dir = test_make_temp_dir();
    char *track = test_temp_file(dir, "track.wav");
    char *hires = test_temp_file(dir, "hires.wav");
    test_write_wav(track, 2, 44100, 16, 4410);
    test_write_wav(hires, 1, 192000, 24, 19200);

    json_t *root = test_parse_json(dc_read_file_info_json(track));
    g_assert_cmpstr(json_string_value(json_object_get(root, "format")), ==, "WAV");
    g_assert_true(json_is_true(json_object_get(root, "stream")));
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "channels")),
        ==,
        2
    );
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "sample_rate")),
        ==,
        44100
    );
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "bits_per_sample")),
        ==,
        16
    );
    g_assert_cmpfloat_with_epsilon(
        json_real_value(json_object_get(root, "length")),
        0.1,
        0.01
    );
    g_assert_cmpstr(json_string_value(json_object_get(root, "quality")), ==, "high");
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "stream_label")),
        ==,
        "44.1 kHz / 16 bit WAV"
    );
    json_decref(root);

    root = test_parse_json(dc_read_file_info_json(hires));
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "sample_rate")),
        ==,
        192000
    );
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "bits_per_sample")),
        ==,
        24
    );
    g_assert_cmpstr(json_string_value(json_object_get(root, "quality")), ==, "max");
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "stream_label")),
        ==,
        "192 kHz / 24 bit WAV"
    );
    json_decref(root);

    test_remove_tree(dir);
    g_free(dir);
    g_free(track);
    g_free(hires);
}

static void test_file_info_mp3_label(void) {
    char *dir = test_make_temp_dir();
    char *track = test_temp_file(dir, "track.mp3");
    test_write_mp3(track);

    json_t *root = test_parse_json(dc_read_file_info_json(track));
    g_assert_cmpstr(json_string_value(json_object_get(root, "format")), ==, "MP3");
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "sample_rate")),
        ==,
        44100
    );
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "bitrate")),
        ==,
        128
    );
    const char *label = json_string_value(json_object_get(root, "stream_label"));
    g_assert_cmpstr(label, ==, "128 kbps MP3");
    g_assert_null(strstr(label, "kHz"));
    json_decref(root);

    test_remove_tree(dir);
    g_free(dir);
    g_free(track);
}

static void test_tags_roundtrip(void) {
    char *dir = test_make_temp_dir();
    char *track = test_temp_file(dir, "track.wav");
    test_write_wav(track, 2, 44100, 16, 4410);

    const char *tags =
        "{\"title\":\"Track Title\",\"artist\":\"Artist\","
        "\"album\":\"Album\",\"tracknumber\":\"4/11\","
        "\"discnumber\":\"1/2\",\"musicbrainz_albumid\":\"release-id\"}";
    g_assert_cmpint(dc_write_tags_json(track, tags), ==, 0);

    json_t *root = test_parse_json(dc_read_tags_json(track));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "title")),
        ==,
        "Track Title"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "artist")),
        ==,
        "Artist"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "album")),
        ==,
        "Album"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "tracknumber")),
        ==,
        "4"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "tracktotal")),
        ==,
        "11"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "discnumber")),
        ==,
        "1"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "musicbrainz_albumid")),
        ==,
        "release-id"
    );
    json_decref(root);

    g_assert_cmpint(dc_write_tags_json(track, "{\"title\":\"\"}"), ==, 0);
    root = test_parse_json(dc_read_tags_json(track));
    g_assert_null(json_object_get(root, "title"));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "artist")),
        ==,
        "Artist"
    );
    json_decref(root);

    test_remove_tree(dir);
    g_free(dir);
    g_free(track);
}

static void test_tags_reject_unsupported_file(void) {
    char *dir = test_make_temp_dir();
    char *track = test_temp_file(dir, "empty.txt");
    test_write_file(track, "");

    g_assert_null(dc_read_tags_json(track));
    g_assert_nonnull(strstr(dc_last_error(), "Unsupported or unreadable file"));

    g_assert_cmpint(dc_write_tags_json(track, "{\"title\":\"Title\"}"), ==, -1);
    g_assert_nonnull(strstr(dc_last_error(), "Unsupported or unreadable file"));

    test_remove_tree(dir);
    g_free(dir);
    g_free(track);
}

static void test_file_info_empty_file(void) {
    char *dir = test_make_temp_dir();
    char *track = test_temp_file(dir, "empty.mp3");
    char *unsupported = test_temp_file(dir, "empty.txt");
    test_write_file(track, "");
    test_write_file(unsupported, "");

    json_t *root = test_parse_json(dc_read_file_info_json(track));
    g_assert_cmpstr(json_string_value(json_object_get(root, "format")), ==, "MP3");
    g_assert_true(json_is_true(json_object_get(root, "stream")));
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "channels")),
        ==,
        0
    );
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "sample_rate")),
        ==,
        0
    );
    g_assert_cmpstr(json_string_value(json_object_get(root, "quality")), ==, "low");
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "stream_label")),
        ==,
        "MP3"
    );
    json_decref(root);

    root = test_parse_json(dc_read_file_info_json(unsupported));
    g_assert_cmpstr(json_string_value(json_object_get(root, "format")), ==, "TXT");
    g_assert_true(json_is_false(json_object_get(root, "stream")));
    g_assert_true(json_is_null(json_object_get(root, "channels")));
    g_assert_true(json_is_null(json_object_get(root, "quality")));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "stream_label")),
        ==,
        "TXT"
    );
    json_decref(root);

    test_remove_tree(dir);
    g_free(dir);
    g_free(track);
    g_free(unsupported);
}

static void test_lyrics_sidecar(void) {
    char *dir = test_make_temp_dir();
    gboolean case_sensitive = test_filesystem_is_case_sensitive(dir);
    char *track = test_temp_file(dir, "track.mp3");
    char *lower = test_temp_file(dir, "track.lrc");
    char *upper = test_temp_file(dir, "track.LRC");
    char *renamed = test_temp_file(dir, "renamed.mp3");
    char *renamed_upper = test_temp_file(dir, "renamed.LRC");
    test_write_file(track, "");

    json_t *root = test_parse_json(dc_read_lyrics_json(track));
    g_assert_null(json_object_get(root, "lyrics"));
    json_decref(root);

    g_assert_cmpint(dc_write_lyrics(track, "line one\nline two"), ==, 0);
    g_assert_true(g_file_test(lower, G_FILE_TEST_IS_REGULAR));
    root = test_parse_json(dc_read_lyrics_json(track));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "lyrics")),
        ==,
        "line one\nline two"
    );
    json_decref(root);

    g_assert_cmpint(dc_remove_lyrics(track), ==, 1);
    g_assert_false(g_file_test(lower, G_FILE_TEST_EXISTS));
    g_assert_cmpint(dc_remove_lyrics(track), ==, 0);

    test_write_file(upper, "uppercase");
    g_assert_cmpint(dc_write_lyrics(track, "updated"), ==, 0);
    g_assert_true(g_file_test(upper, G_FILE_TEST_IS_REGULAR));
    if (case_sensitive) {
        // Both names resolve to one file on case-insensitive filesystems
        g_assert_false(g_file_test(lower, G_FILE_TEST_EXISTS));
    }

    g_assert_cmpint(dc_write_lyrics(track, ""), ==, 0);
    g_assert_false(g_file_test(upper, G_FILE_TEST_EXISTS));

    test_write_file(upper, "uppercase again");
    g_assert_cmpint(dc_move_lyrics(track, renamed), ==, 1);
    g_assert_true(g_file_test(renamed_upper, G_FILE_TEST_IS_REGULAR));
    g_assert_false(g_file_test(upper, G_FILE_TEST_EXISTS));

    test_remove_tree(dir);
    g_free(dir);
    g_free(track);
    g_free(lower);
    g_free(upper);
    g_free(renamed);
    g_free(renamed_upper);
}

static void test_save_rename_moves_lyrics(void) {
    char *dir = test_make_temp_dir();
    char *old_path = test_temp_file(dir, "old.mp3");
    char *old_lyrics = test_temp_file(dir, "old.lrc");
    char *new_path = test_temp_file(dir, "new.mp3");
    char *new_lyrics = test_temp_file(dir, "new.lrc");
    test_write_file(old_path, "");
    test_write_file(old_lyrics, "sidecar lyrics");

    json_t *root = test_parse_json(
        dc_save_file_json(old_path, "{\"filename\":\"new.mp3\"}")
    );
    g_assert_null(json_object_get(root, "error"));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "path")),
        ==,
        new_path
    );
    json_decref(root);

    g_assert_false(g_file_test(old_path, G_FILE_TEST_EXISTS));
    g_assert_true(g_file_test(new_path, G_FILE_TEST_IS_REGULAR));
    g_assert_true(g_file_test(new_lyrics, G_FILE_TEST_IS_REGULAR));
    g_assert_false(g_file_test(old_lyrics, G_FILE_TEST_EXISTS));

    test_remove_tree(dir);
    g_free(dir);
    g_free(old_path);
    g_free(old_lyrics);
    g_free(new_path);
    g_free(new_lyrics);
}

static void test_save_rejects_invalid_rename(void) {
    char *dir = test_make_temp_dir();
    char *track = test_temp_file(dir, "track.mp3");
    char *taken = test_temp_file(dir, "taken.mp3");
    test_write_file(track, "");
    test_write_file(taken, "");

    json_t *root = test_parse_json(
        dc_save_file_json(track, "{\"filename\":\"taken.mp3\"}")
    );
    const char *error = json_string_value(json_object_get(root, "error"));
    g_assert_nonnull(error);
    g_assert_nonnull(strstr(error, "already exists"));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "path")),
        ==,
        track
    );
    json_decref(root);

    root = test_parse_json(
        dc_save_file_json(track, "{\"filename\":\"../escape.mp3\"}")
    );
    error = json_string_value(json_object_get(root, "error"));
    g_assert_nonnull(error);
    g_assert_nonnull(strstr(error, "Invalid file name"));
    json_decref(root);

    test_remove_tree(dir);
    g_free(dir);
    g_free(track);
    g_free(taken);
}

static void test_save_writes_lyrics(void) {
    char *dir = test_make_temp_dir();
    char *track = test_temp_file(dir, "track.mp3");
    char *lyrics = test_temp_file(dir, "track.lrc");
    test_write_file(track, "");

    json_t *root = test_parse_json(
        dc_save_file_json(track, "{\"lyrics\":\"saved lyrics\"}")
    );
    g_assert_null(json_object_get(root, "error"));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "path")),
        ==,
        track
    );
    json_decref(root);

    g_assert_true(g_file_test(lyrics, G_FILE_TEST_IS_REGULAR));
    root = test_parse_json(dc_read_lyrics_json(track));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "lyrics")),
        ==,
        "saved lyrics"
    );
    json_decref(root);

    test_remove_tree(dir);
    g_free(dir);
    g_free(track);
    g_free(lyrics);
}

static void test_save_together(void) {
    char *dir = test_make_temp_dir();
    char *old_path = test_temp_file(dir, "old.wav");
    char *old_lyrics = test_temp_file(dir, "old.lrc");
    char *new_path = test_temp_file(dir, "new.wav");
    char *new_lyrics = test_temp_file(dir, "new.lrc");
    test_write_wav(old_path, 2, 44100, 16, 4410);
    test_write_file(old_lyrics, "old lyrics");

    const char *changes =
        "{\"filename\":\"new.wav\",\"tags\":{\"title\":\"Saved Title\"},"
        "\"lyrics\":\"new lyrics\"}";
    json_t *root = test_parse_json(dc_save_file_json(old_path, changes));
    g_assert_null(json_object_get(root, "error"));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "path")),
        ==,
        new_path
    );
    json_decref(root);

    g_assert_false(g_file_test(old_path, G_FILE_TEST_EXISTS));
    g_assert_true(g_file_test(new_path, G_FILE_TEST_IS_REGULAR));
    g_assert_false(g_file_test(old_lyrics, G_FILE_TEST_EXISTS));
    g_assert_true(g_file_test(new_lyrics, G_FILE_TEST_IS_REGULAR));

    root = test_parse_json(dc_read_tags_json(new_path));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "title")),
        ==,
        "Saved Title"
    );
    json_decref(root);

    root = test_parse_json(dc_read_lyrics_json(new_path));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "lyrics")),
        ==,
        "new lyrics"
    );
    json_decref(root);

    test_remove_tree(dir);
    g_free(dir);
    g_free(old_path);
    g_free(old_lyrics);
    g_free(new_path);
    g_free(new_lyrics);
}

static void test_save_rejects_invalid_types(void) {
    char *dir = test_make_temp_dir();
    char *track = test_temp_file(dir, "track.wav");
    test_write_wav(track, 2, 44100, 16, 4410);

    json_t *root = test_parse_json(
        dc_save_file_json(track, "{\"tags\":[]}")
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "error")),
        ==,
        "Tags must be an object"
    );
    json_decref(root);

    root = test_parse_json(
        dc_save_file_json(track, "{\"lyrics\":5}")
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "error")),
        ==,
        "Lyrics must be a string"
    );
    json_decref(root);

    root = test_parse_json(
        dc_save_file_json(track, "{\"filename\":5}")
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "error")),
        ==,
        "File name must be a string"
    );
    json_decref(root);

    test_remove_tree(dir);
    g_free(dir);
    g_free(track);
}

void register_metadata_tests(void) {
    g_test_add_func(
        "/metadata/arguments/null",
        test_rejects_null_arguments
    );
    g_test_add_func(
        "/metadata/arguments/invalid-json",
        test_rejects_invalid_json
    );
    g_test_add_func(
        "/metadata/file-info/missing-file",
        test_file_info_missing_file
    );
    g_test_add_func(
        "/metadata/file-info/empty-file",
        test_file_info_empty_file
    );
    g_test_add_func(
        "/metadata/file-info/valid-wav",
        test_file_info_valid_wav
    );
    g_test_add_func(
        "/metadata/file-info/mp3-label",
        test_file_info_mp3_label
    );
    g_test_add_func("/metadata/tags/roundtrip", test_tags_roundtrip);
    g_test_add_func(
        "/metadata/tags/unsupported-file",
        test_tags_reject_unsupported_file
    );
    g_test_add_func("/metadata/lyrics/sidecar", test_lyrics_sidecar);
    g_test_add_func(
        "/metadata/save/rename-moves-lyrics",
        test_save_rename_moves_lyrics
    );
    g_test_add_func(
        "/metadata/save/rejects-invalid-rename",
        test_save_rejects_invalid_rename
    );
    g_test_add_func("/metadata/save/writes-lyrics", test_save_writes_lyrics);
    g_test_add_func("/metadata/save/together", test_save_together);
    g_test_add_func(
        "/metadata/save/rejects-invalid-types",
        test_save_rejects_invalid_types
    );
}

#ifndef DISCOGRAPHEE_TEST_HELPERS_H
#define DISCOGRAPHEE_TEST_HELPERS_H

#include <string.h>

#include <glib.h>
#include <glib/gstdio.h>
#include <jansson.h>

#include "discographee/core.h"

static inline char *test_make_temp_dir(void) {
    char *path = g_dir_make_tmp("discographee-test-XXXXXX", NULL);
    g_assert_nonnull(path);
    return path;
}

static inline char *test_temp_file(const char *dir, const char *name) {
    return g_build_filename(dir, name, NULL);
}

static inline void test_write_file(const char *path, const char *contents) {
    GError *error = NULL;
    g_assert_true(g_file_set_contents(path, contents, -1, &error));
    g_assert_no_error(error);
}

/// Whether the filesystem distinguishes letter case, so tests can skip
/// assertions that only hold on case-sensitive filesystems
static inline gboolean test_filesystem_is_case_sensitive(const char *dir) {
    char *lower = test_temp_file(dir, "case-probe.txt");
    char *upper = test_temp_file(dir, "CASE-PROBE.TXT");
    test_write_file(lower, "");
    gboolean sensitive = !g_file_test(upper, G_FILE_TEST_EXISTS);
    g_unlink(lower);
    g_free(lower);
    g_free(upper);
    return sensitive;
}

static inline void test_write_bytes(
    const char *path,
    const guint8 *contents,
    gsize length
) {
    GError *error = NULL;
    g_assert_true(
        g_file_set_contents(path, (const gchar *) contents, (gssize) length, &error)
    );
    g_assert_no_error(error);
}

static inline void test_append_u16(GByteArray *data, guint16 value) {
    guint8 bytes[] = {
        (guint8) (value & 0xFF),
        (guint8) ((value >> 8) & 0xFF),
    };
    g_byte_array_append(data, bytes, sizeof bytes);
}

static inline void test_append_u32(GByteArray *data, guint32 value) {
    guint8 bytes[] = {
        (guint8) (value & 0xFF),
        (guint8) ((value >> 8) & 0xFF),
        (guint8) ((value >> 16) & 0xFF),
        (guint8) ((value >> 24) & 0xFF),
    };
    g_byte_array_append(data, bytes, sizeof bytes);
}

static inline void test_write_wav(
    const char *path,
    guint16 channels,
    guint32 sample_rate,
    guint16 bits_per_sample,
    guint32 frames
) {
    guint16 block_align = (guint16) (channels * bits_per_sample / 8);
    guint32 data_size = frames * block_align;
    guint32 byte_rate = sample_rate * block_align;

    GByteArray *data = g_byte_array_new();
    g_byte_array_append(data, (const guint8 *) "RIFF", 4);
    test_append_u32(data, 36 + data_size);
    g_byte_array_append(data, (const guint8 *) "WAVEfmt ", 8);
    test_append_u32(data, 16);
    test_append_u16(data, 1);
    test_append_u16(data, channels);
    test_append_u32(data, sample_rate);
    test_append_u32(data, byte_rate);
    test_append_u16(data, block_align);
    test_append_u16(data, bits_per_sample);
    g_byte_array_append(data, (const guint8 *) "data", 4);
    test_append_u32(data, data_size);
    guint offset = data->len;
    g_byte_array_set_size(data, data->len + data_size);
    memset(data->data + offset, 0, data_size);

    test_write_bytes(path, data->data, data->len);
    g_byte_array_unref(data);
}

/// Writes a short MPEG-1 Layer III stream (stereo, 44.1 kHz, 128 kbps)
static inline void test_write_mp3(const char *path) {
    const guint32 frame_length = 144 * 128000 / 44100;
    const guint32 frame_count = 3;
    GByteArray *data = g_byte_array_new();
    for (guint32 frame = 0; frame < frame_count; frame++) {
        guint8 header[] = {0xFF, 0xFB, 0x90, 0x00};
        g_byte_array_append(data, header, sizeof header);
        guint offset = data->len;
        g_byte_array_set_size(data, data->len + frame_length - 4);
        memset(data->data + offset, 0, frame_length - 4);
    }
    test_write_bytes(path, data->data, data->len);
    g_byte_array_unref(data);
}

static inline json_t *test_parse_json(char *text) {
    g_assert_nonnull(text);
    json_t *root = json_loads(text, 0, NULL);
    g_assert_nonnull(root);
    dc_free(text);
    return root;
}

static inline void test_remove_tree(const char *path) {
    GDir *dir = g_dir_open(path, 0, NULL);
    if (dir != NULL) {
        const char *name;
        while ((name = g_dir_read_name(dir)) != NULL) {
            char *child = g_build_filename(path, name, NULL);
            if (g_file_test(child, G_FILE_TEST_IS_DIR)) {
                test_remove_tree(child);
            } else {
                g_remove(child);
            }
            g_free(child);
        }
        g_dir_close(dir);
    }
    g_rmdir(path);
}

#endif

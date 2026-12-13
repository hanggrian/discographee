#include <stdlib.h>
#include <string.h>

#include <glib.h>

#include "discographee/core.h"

static gpointer thread_sets_error(gpointer data) {
    (void) data;
    g_assert_null(dc_read_tags_json(NULL));
    g_assert_cmpstr(dc_last_error(), ==, "No file path given");
    return NULL;
}

static void test_error_is_thread_local(void) {
    g_assert_null(dc_mb_search_release_json(NULL, "Album"));
    g_assert_cmpstr(dc_last_error(), ==, "Artist and album are required");

    GThread *thread = g_thread_new("error", thread_sets_error, NULL);
    g_thread_join(thread);

    g_assert_cmpstr(dc_last_error(), ==, "Artist and album are required");
}

static void test_free_accepts_null_and_allocated_memory(void) {
    dc_free(NULL);

    char *value = malloc(6);
    g_assert_nonnull(value);
    memcpy(value, "value", 6);
    dc_free(value);
}

void register_common_tests(void) {
    g_test_add_func("/common/error/thread-local", test_error_is_thread_local);
    g_test_add_func("/common/free", test_free_accepts_null_and_allocated_memory);
}

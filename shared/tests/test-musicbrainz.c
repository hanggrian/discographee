#include <arpa/inet.h>
#include <netinet/in.h>
#include <pthread.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

#include <glib.h>
#include <glib/gstdio.h>
#include <jansson.h>

#include "discographee/core.h"

#include "test-helpers.h"

static const char SEARCH_RESPONSE[] =
    "{\"releases\":["
    "{\"id\":\"release-1\",\"title\":\"Fixture Release\",\"score\":99},"
    "{\"id\":\"release-2\",\"title\":\"Another Release\",\"score\":75}"
    "]}";

static const char RELEASE_RESPONSE[] =
    "{"
    "\"id\":\"release-1\","
    "\"title\":\"Fixture Release\","
    "\"date\":\"2024-01-02\","
    "\"country\":\"US\","
    "\"status\":\"Official\","
    "\"release-group\":{"
    "\"id\":\"group-1\","
    "\"title\":\"Fixture Group\","
    "\"genres\":[{\"name\":\"Rock\"},{\"name\":\"Pop\"}]"
    "},"
    "\"artist-credit\":[{\"name\":\"Fixture Artist\","
    "\"artist\":{\"id\":\"artist-1\"}}],"
    "\"media\":[{\"position\":1,\"tracks\":["
    "{"
    "\"id\":\"track-1\","
    "\"number\":\"1\","
    "\"title\":\"First Track\","
    "\"length\":123000,"
    "\"recording\":{\"id\":\"recording-1\"},"
    "\"artist-credit\":[{\"name\":\"Featured Artist\","
    "\"artist\":{\"id\":\"artist-2\"}}]"
    "},"
    "{"
    "\"id\":\"track-2\","
    "\"number\":\"2\","
    "\"title\":\"Second Track\","
    "\"length\":null,"
    "\"recording\":{\"id\":\"recording-2\"}"
    "}"
    "]}]"
    "}";

static const char RECORDING_RESPONSE[] =
    "{"
    "\"id\":\"recording-1\","
    "\"title\":\"First Track\","
    "\"length\":123000,"
    "\"artist-credit\":[{\"name\":\"Fixture Artist\","
    "\"artist\":{\"id\":\"artist-1\"}}]"
    "}";

static const guint8 PNG_DATA[] = {
    0x89, 'P', 'N', 'G', '\r', '\n', 0x1A, '\n',
    0x00, 0x00, 0x00, 0x0D,
};

struct test_server {
    int listen_fd;
    guint16 port;
    pthread_t thread;
};

static gboolean write_all(int fd, const void *data, gsize length) {
    const char *bytes = data;
    while (length > 0) {
        ssize_t written = send(fd, bytes, length, 0);
        if (written <= 0) {
            return FALSE;
        }
        bytes += written;
        length -= (gsize) written;
    }
    return TRUE;
}

static void send_response(
    int fd,
    guint status,
    const char *content_type,
    const void *body,
    gsize length
) {
    const char *reason = status == 200 ? "OK" : "Not Found";
    char headers[256];
    int header_length = snprintf(
        headers,
        sizeof headers,
        "HTTP/1.0 %u %s\r\n"
        "Content-Type: %s\r\n"
        "Content-Length: %" G_GSIZE_FORMAT "\r\n"
        "Connection: close\r\n"
        "\r\n",
        status,
        reason,
        content_type,
        length
    );
    write_all(fd, headers, (gsize) header_length);
    if (length > 0) {
        write_all(fd, body, length);
    }
}

static void handle_connection(int fd) {
    char request[4096];
    gsize used = 0;
    while (used < sizeof request - 1) {
        ssize_t read = recv(fd, request + used, sizeof request - 1 - used, 0);
        if (read <= 0) {
            break;
        }
        used += (gsize) read;
        request[used] = '\0';
        if (strstr(request, "\r\n\r\n") != NULL) {
            break;
        }
    }

    char path[512] = "";
    if (sscanf(request, "%*s %511s", path) != 1) {
        return;
    }

    if (strstr(path, "/front-") != NULL) {
        if (strstr(path, "missing") != NULL ||
            strstr(path, "release-1") != NULL) {
            send_response(fd, 404, "text/plain", "no cover", 8);
        } else {
            send_response(fd, 200, "image/png", PNG_DATA, sizeof PNG_DATA);
        }
    } else if (strstr(path, "/release/release-") != NULL) {
        send_response(
            fd,
            200,
            "application/json",
            RELEASE_RESPONSE,
            strlen(RELEASE_RESPONSE)
        );
    } else if (strstr(path, "/recording/recording-") != NULL) {
        send_response(
            fd,
            200,
            "application/json",
            RECORDING_RESPONSE,
            strlen(RECORDING_RESPONSE)
        );
    } else if (strstr(path, "/release?") != NULL) {
        send_response(
            fd,
            200,
            "application/json",
            SEARCH_RESPONSE,
            strlen(SEARCH_RESPONSE)
        );
    } else {
        send_response(fd, 404, "text/plain", "not found", 9);
    }
}

static gpointer server_thread(gpointer data) {
    struct test_server *server = data;
    while (TRUE) {
        int fd = accept(server->listen_fd, NULL, NULL);
        if (fd < 0) {
            break;
        }
        handle_connection(fd);
        close(fd);
    }
    return NULL;
}

static struct test_server *test_server_start(void) {
    struct test_server *server = g_new0(struct test_server, 1);
    server->listen_fd = socket(AF_INET, SOCK_STREAM, 0);
    g_assert_cmpint(server->listen_fd, >=, 0);

    struct sockaddr_in address = {0};
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    address.sin_port = 0;

    g_assert_cmpint(
        bind(
            server->listen_fd,
            (struct sockaddr *) &address,
            sizeof address
        ),
        ==,
        0
    );
    g_assert_cmpint(listen(server->listen_fd, 16), ==, 0);

    socklen_t address_length = sizeof address;
    g_assert_cmpint(
        getsockname(
            server->listen_fd,
            (struct sockaddr *) &address,
            &address_length
        ),
        ==,
        0
    );
    server->port = ntohs(address.sin_port);
    g_assert_cmpuint(server->port, >, 0);

    char *base_url = g_strdup_printf("http://127.0.0.1:%u", server->port);
    g_setenv("DISCOGRAPHEE_API_URL", base_url, TRUE);
    g_setenv("DISCOGRAPHEE_COVER_ART_URL", base_url, TRUE);
    g_setenv("DISCOGRAPHEE_MB_RATE_LIMIT_MS", "0", TRUE);
    g_free(base_url);

    g_assert_cmpint(
        pthread_create(&server->thread, NULL, server_thread, server),
        ==,
        0
    );
    return server;
}

static void test_server_stop(struct test_server *server) {
    shutdown(server->listen_fd, SHUT_RDWR);
    close(server->listen_fd);
    pthread_join(server->thread, NULL);
    g_free(server);
}

static struct test_server *server;

void musicbrainz_tests_setup(void) {
    server = test_server_start();
}

void musicbrainz_tests_teardown(void) {
}

static void test_search_requires_terms(void) {
    g_assert_null(dc_mb_search_release_json(NULL, "Album"));
    g_assert_cmpstr(dc_last_error(), ==, "Artist and album are required");

    g_assert_null(dc_mb_search_release_json("Artist", NULL));
    g_assert_cmpstr(dc_last_error(), ==, "Artist and album are required");
}

static void test_lookup_requires_mbid(void) {
    g_assert_null(dc_mb_lookup_release_json(NULL));
    g_assert_cmpstr(dc_last_error(), ==, "No MusicBrainz ID given");

    g_assert_null(dc_mb_lookup_recording_json(NULL));
    g_assert_cmpstr(dc_last_error(), ==, "No MusicBrainz ID given");
}

static void test_cover_validation(void) {
    g_assert_null(
        dc_mb_download_cover_json("release", "mbid", "500", NULL)
    );
    g_assert_cmpstr(
        dc_last_error(),
        ==,
        "Cover art entity, MusicBrainz ID and folder are required"
    );

    g_assert_null(
        dc_mb_download_cover_json("artist", "mbid", "500", "/tmp")
    );
    g_assert_cmpstr(
        dc_last_error(),
        ==,
        "Unsupported cover art entity: artist"
    );

    g_assert_null(
        dc_mb_download_cover_json("release", "bad/id", "500", "/tmp")
    );
    g_assert_cmpstr(dc_last_error(), ==, "Invalid MusicBrainz ID");

    g_assert_null(
        dc_mb_download_cover_json("release", "mbid", "999", "/tmp")
    );
    g_assert_cmpstr(
        dc_last_error(),
        ==,
        "Unsupported cover art size: 999"
    );
}

static void test_search_response(void) {

    json_t *root = test_parse_json(
        dc_mb_search_release_json("Fixture Artist", "Fixture Release")
    );
    json_t *releases = json_object_get(root, "releases");
    g_assert_true(json_is_array(releases));
    g_assert_cmpuint(json_array_size(releases), ==, 2);

    json_t *first = json_array_get(releases, 0);
    g_assert_cmpstr(
        json_string_value(json_object_get(first, "id")),
        ==,
        "release-1"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(first, "title")),
        ==,
        "Fixture Release"
    );
    g_assert_cmpint(
        json_integer_value(json_object_get(first, "score")),
        ==,
        99
    );
    json_decref(root);

}

static void test_lookup_release_response(void) {

    json_t *root = test_parse_json(dc_mb_lookup_release_json("release-1"));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "id")),
        ==,
        "release-1"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "title")),
        ==,
        "Fixture Release"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "date")),
        ==,
        "2024-01-02"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "country")),
        ==,
        "US"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "status")),
        ==,
        "Official"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "release_group")),
        ==,
        "Fixture Group"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "release_group_id")),
        ==,
        "group-1"
    );

    json_t *artists = json_object_get(root, "artists");
    g_assert_cmpuint(json_array_size(artists), ==, 1);
    g_assert_cmpstr(
        json_string_value(json_array_get(artists, 0)),
        ==,
        "Fixture Artist"
    );
    json_t *artist_ids = json_object_get(root, "artist_ids");
    g_assert_cmpuint(json_array_size(artist_ids), ==, 1);
    g_assert_cmpstr(
        json_string_value(json_array_get(artist_ids, 0)),
        ==,
        "artist-1"
    );

    json_t *genres = json_object_get(root, "genres");
    g_assert_cmpuint(json_array_size(genres), ==, 2);
    g_assert_cmpstr(json_string_value(json_array_get(genres, 0)), ==, "Rock");

    g_assert_cmpint(
        json_integer_value(json_object_get(root, "track_total")),
        ==,
        2
    );
    json_t *tracks = json_object_get(root, "tracks");
    g_assert_cmpuint(json_array_size(tracks), ==, 2);
    json_t *first = json_array_get(tracks, 0);
    g_assert_cmpint(json_integer_value(json_object_get(first, "disc")), ==, 1);
    g_assert_cmpstr(
        json_string_value(json_object_get(first, "number")),
        ==,
        "1"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(first, "title")),
        ==,
        "First Track"
    );
    g_assert_cmpint(
        json_integer_value(json_object_get(first, "length")),
        ==,
        123000
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(first, "id")),
        ==,
        "track-1"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(first, "recording_id")),
        ==,
        "recording-1"
    );
    json_t *track_artists = json_object_get(first, "artists");
    g_assert_cmpuint(json_array_size(track_artists), ==, 1);
    g_assert_cmpstr(
        json_string_value(json_array_get(track_artists, 0)),
        ==,
        "Featured Artist"
    );
    json_t *track_artist_ids = json_object_get(first, "artist_ids");
    g_assert_cmpuint(json_array_size(track_artist_ids), ==, 1);
    g_assert_cmpstr(
        json_string_value(json_array_get(track_artist_ids, 0)),
        ==,
        "artist-2"
    );
    g_assert_true(
        json_is_null(json_object_get(json_array_get(tracks, 1), "length"))
    );
    json_decref(root);

}

static void test_lookup_recording_response(void) {

    json_t *root = test_parse_json(dc_mb_lookup_recording_json("recording-1"));
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "id")),
        ==,
        "recording-1"
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "title")),
        ==,
        "First Track"
    );
    g_assert_cmpint(
        json_integer_value(json_object_get(root, "length")),
        ==,
        123000
    );
    json_t *artists = json_object_get(root, "artists");
    g_assert_cmpuint(json_array_size(artists), ==, 1);
    g_assert_cmpstr(
        json_string_value(json_array_get(artists, 0)),
        ==,
        "Fixture Artist"
    );
    json_t *artist_ids = json_object_get(root, "artist_ids");
    g_assert_cmpuint(json_array_size(artist_ids), ==, 1);
    g_assert_cmpstr(
        json_string_value(json_array_get(artist_ids, 0)),
        ==,
        "artist-1"
    );
    json_decref(root);

}

static void test_download_cover_response(void) {
    char *dir = test_make_temp_dir();

    json_t *root = test_parse_json(
        dc_mb_download_cover_json("release", "release-2", "250", dir)
    );
    char *cover_path = test_temp_file(dir, "cover.png");
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "path")),
        ==,
        cover_path
    );
    json_decref(root);

    gchar *contents = NULL;
    gsize length = 0;
    GError *error = NULL;
    g_assert_true(g_file_get_contents(cover_path, &contents, &length, &error));
    g_assert_no_error(error);
    g_assert_cmpuint(length, ==, sizeof PNG_DATA);
    g_assert_cmpmem(contents, length, PNG_DATA, sizeof PNG_DATA);
    g_free(contents);

    g_assert_null(
        dc_mb_download_cover_json("release", "missing-release", "500", dir)
    );
    g_assert_cmpstr(dc_last_error(), ==, "No cover art found");

    test_remove_tree(dir);
    g_free(dir);
    g_free(cover_path);

}

static void test_download_cover_search_response(void) {
    char *dir = test_make_temp_dir();
    char *cover_path = test_temp_file(dir, "cover.png");

    /* A release without art falls back to the search, skipping art-less hits. */
    json_t *root = test_parse_json(
        dc_mb_download_cover_search_json(
            "release-1",
            NULL,
            "Fixture Artist",
            "Fixture Release",
            "500",
            dir
        )
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "path")),
        ==,
        cover_path
    );
    json_decref(root);
    g_assert_true(g_file_test(cover_path, G_FILE_TEST_EXISTS));
    g_assert_cmpint(remove(cover_path), ==, 0);

    /* The release group is tried before the search. */
    root = test_parse_json(
        dc_mb_download_cover_search_json(
            NULL,
            "group-art",
            "Fixture Artist",
            "Fixture Release",
            "500",
            dir
        )
    );
    g_assert_cmpstr(
        json_string_value(json_object_get(root, "path")),
        ==,
        cover_path
    );
    json_decref(root);
    g_assert_cmpint(remove(cover_path), ==, 0);

    /* Known IDs without art and no search terms report the cover error. */
    g_assert_null(
        dc_mb_download_cover_search_json(
            "release-1",
            "missing-group",
            NULL,
            NULL,
            "500",
            dir
        )
    );
    g_assert_cmpstr(dc_last_error(), ==, "No cover art found");

    g_assert_null(
        dc_mb_download_cover_search_json(NULL, NULL, NULL, NULL, "500", dir)
    );
    g_assert_cmpstr(
        dc_last_error(),
        ==,
        "MusicBrainz ID or artist and album are required"
    );

    g_assert_null(
        dc_mb_download_cover_search_json(
            "release-2",
            NULL,
            NULL,
            NULL,
            "500",
            NULL
        )
    );
    g_assert_cmpstr(dc_last_error(), ==, "Cover art folder is required");

    test_remove_tree(dir);
    g_free(dir);
    g_free(cover_path);

}

void register_musicbrainz_tests(void) {
    g_test_add_func(
        "/musicbrainz/search/requires-terms",
        test_search_requires_terms
    );
    g_test_add_func(
        "/musicbrainz/search/response",
        test_search_response
    );
    g_test_add_func(
        "/musicbrainz/lookup/requires-mbid",
        test_lookup_requires_mbid
    );
    g_test_add_func(
        "/musicbrainz/lookup/release",
        test_lookup_release_response
    );
    g_test_add_func(
        "/musicbrainz/lookup/recording",
        test_lookup_recording_response
    );
    g_test_add_func(
        "/musicbrainz/cover/validation",
        test_cover_validation
    );
    g_test_add_func(
        "/musicbrainz/cover/download",
        test_download_cover_response
    );
    g_test_add_func(
        "/musicbrainz/cover/search",
        test_download_cover_search_response
    );
}

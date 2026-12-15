#define _POSIX_C_SOURCE 200809L

#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include <curl/curl.h>
#include <jansson.h>

#include "discographee/core.h"

#include "common.h"

#define USER_AGENT "Discographee/0.1.0 ( https://github.com/hanggrian/discographee/ )"
#define API_URL "https://musicbrainz.org/ws/2"
#define REQUEST_TIMEOUT_SECONDS 15L
#define MAX_ATTEMPTS 5
#define MIN_REQUEST_INTERVAL_MS 1000
#define MAX_TRACKS 1000
#define MAX_COVER_BYTES (16 * 1024 * 1024)
#define COVER_ART_URL "https://coverartarchive.org"

struct memory_buffer {
    char *data;
    size_t size;
    size_t limit;
};

static pthread_mutex_t rate_lock = PTHREAD_MUTEX_INITIALIZER;
static long long last_request_ns = 0;

/* Environment overrides let the test suite point requests at a local server. */
static const char *configured_url(const char *key, const char *fallback) {
    const char *value = getenv(key);
    return value != NULL && *value != '\0' ? value : fallback;
}

static const char *api_url(void) {
    return configured_url("DISCOGRAPHEE_API_URL", API_URL);
}

static const char *cover_art_url(void) {
    return configured_url("DISCOGRAPHEE_COVER_ART_URL", COVER_ART_URL);
}

static long long request_interval_ns(void) {
    const char *value = getenv("DISCOGRAPHEE_MB_RATE_LIMIT_MS");
    if (value != NULL && *value != '\0') {
        char *end = NULL;
        long milliseconds = strtol(value, &end, 10);
        if (end != value && *end == '\0' && milliseconds >= 0) {
            return (long long) milliseconds * 1000000LL;
        }
    }
    return (long long) MIN_REQUEST_INTERVAL_MS * 1000000LL;
}

static long long monotonic_ns(void) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return (long long) now.tv_sec * 1000000000LL + (long long) now.tv_nsec;
}

static void respect_rate_limit(void) {
    pthread_mutex_lock(&rate_lock);
    long long wait = last_request_ns + request_interval_ns() - monotonic_ns();
    if (wait > 0) {
        struct timespec delay = {
            (time_t) (wait / 1000000000LL),
            (long) (wait % 1000000000LL),
        };
        nanosleep(&delay, NULL);
    }
    last_request_ns = monotonic_ns();
    pthread_mutex_unlock(&rate_lock);
}

static size_t write_callback(char *data, size_t size, size_t count, void *userdata) {
    struct memory_buffer *buffer = userdata;
    size_t total = size * count;
    if (buffer->limit != 0 && buffer->size + total > buffer->limit) {
        return 0;
    }
    char *grown = realloc(buffer->data, buffer->size + total + 1);
    if (grown == NULL) {
        return 0;
    }
    buffer->data = grown;
    memcpy(buffer->data + buffer->size, data, total);
    buffer->size += total;
    buffer->data[buffer->size] = '\0';
    return total;
}

static char *http_get(const char *url, const char *accept, size_t limit,
                      long *out_status, size_t *out_size) {
    CURL *curl = curl_easy_init();
    if (curl == NULL) {
        dc_set_error("Could not initialize the HTTP client");
        return NULL;
    }

    struct memory_buffer buffer = {NULL, 0, limit};
    struct curl_slist *headers = NULL;
    if (accept != NULL) {
        headers = curl_slist_append(headers, accept);
    }

    curl_easy_setopt(curl, CURLOPT_URL, url);
    curl_easy_setopt(curl, CURLOPT_USERAGENT, USER_AGENT);
    curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers);
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, write_callback);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &buffer);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, REQUEST_TIMEOUT_SECONDS);
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);

    CURLcode result = curl_easy_perform(curl);
    long status = 0;
    curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status);

    curl_slist_free_all(headers);
    curl_easy_cleanup(curl);

    *out_status = status;
    if (out_size != NULL) {
        *out_size = buffer.size;
    }
    if (result != CURLE_OK) {
        free(buffer.data);
        dc_set_error("MusicBrainz request failed: %s", curl_easy_strerror(result));
        return NULL;
    }
    if (buffer.data == NULL) {
        buffer.data = strdup("");
        if (buffer.data == NULL) {
            dc_set_error("Out of memory");
        }
    }
    return buffer.data;
}

static char *http_get_retry(const char *url) {
    for (int attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
        long status = 0;
        respect_rate_limit();
        char *body = http_get(url, "Accept: application/json", 0, &status, NULL);
        if (body != NULL && status == 200) {
            return body;
        }
        free(body);
        if (status == 0 || status == 429 || status == 503) {
            sleep((unsigned) attempt);
            continue;
        }
        dc_set_error("MusicBrainz request failed (HTTP %ld)", status);
        return NULL;
    }
    dc_set_error("MusicBrainz is busy; try again later");
    return NULL;
}

static char *http_get_cover_retry(const char *url, size_t *out_size) {
    for (int attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
        long status = 0;
        *out_size = 0;
        respect_rate_limit();
        char *body = http_get(url, "Accept: image/*", MAX_COVER_BYTES, &status, out_size);
        if (body != NULL && status == 200) {
            return body;
        }
        free(body);
        if (status == 400 || status == 404) {
            dc_set_error("No cover art found");
            return NULL;
        }
        if (status == 0 || status == 429 || status == 503) {
            sleep((unsigned) attempt);
            continue;
        }
        dc_set_error("Cover art request failed (HTTP %ld)", status);
        return NULL;
    }
    dc_set_error("Cover Art Archive is busy; try again later");
    return NULL;
}

static char *escape(CURL *curl, const char *value) {
    return curl_easy_escape(curl, value, 0);
}

static char *escape_lucene(const char *value) {
    size_t length = strlen(value);
    char *escaped = malloc(length * 2 + 1);
    if (escaped == NULL) {
        return NULL;
    }
    size_t position = 0;
    for (size_t index = 0; index < length; index++) {
        if (value[index] == '"') {
            escaped[position++] = '\\';
        }
        escaped[position++] = value[index];
    }
    escaped[position] = '\0';
    return escaped;
}

static char *build_url(const char *path, const char *query, const char *includes) {
    CURL *curl = curl_easy_init();
    if (curl == NULL) {
        dc_set_error("Could not initialize the HTTP client");
        return NULL;
    }

    char *encoded_query = query != NULL ? escape(curl, query) : NULL;
    const char *base_url = api_url();
    size_t length = strlen(base_url) + strlen(path) + 128;
    if (encoded_query != NULL) {
        length += strlen(encoded_query);
    }
    if (includes != NULL) {
        length += strlen(includes);
    }

    char *url = malloc(length);
    if (url != NULL) {
        if (includes != NULL) {
            snprintf(url, length, "%s/%s?inc=%s&fmt=json", base_url, path, includes);
        } else {
            snprintf(
                url,
                length,
                "%s/%s?query=%s&fmt=json&limit=10", base_url, path,
                encoded_query != NULL ? encoded_query : ""
            );
        }
    } else {
        dc_set_error("Out of memory");
    }

    if (encoded_query != NULL) {
        curl_free(encoded_query);
    }
    curl_easy_cleanup(curl);
    return url;
}

static json_t *load_json(char *body) {
    json_error_t error;
    if (body == NULL) {
        return NULL;
    }
    json_t *root = json_loads(body, 0, &error);
    if (root == NULL) {
        dc_set_error("Invalid MusicBrainz response: %s", error.text);
    }
    free(body);
    return root;
}

static json_t *artist_names(json_t *credits) {
    json_t *names = json_array();
    if (!json_is_array(credits)) {
        return names;
    }
    size_t index;
    json_t *credit;
    json_array_foreach(credits, index, credit) {
        json_t *name = json_object_get(credit, "name");
        if (json_is_string(name)) {
            json_array_append_new(names, json_string(json_string_value(name)));
        }
    }
    return names;
}

static json_t *artist_ids(json_t *credits) {
    json_t *ids = json_array();
    if (!json_is_array(credits)) {
        return ids;
    }
    size_t index;
    json_t *credit;
    json_array_foreach(credits, index, credit) {
        json_t *artist = json_object_get(credit, "artist");
        json_t *id = json_object_get(artist, "id");
        if (json_is_string(id)) {
            json_array_append_new(ids, json_string(json_string_value(id)));
        }
    }
    return ids;
}

static char *dump_json(json_t *root) {
    char *text = json_dumps(root, JSON_COMPACT | JSON_ENSURE_ASCII);
    json_decref(root);
    if (text == NULL) {
        dc_set_error("Could not encode JSON");
    }
    return text;
}

static json_t *search_release_results(const char *artist, const char *album) {
    if (artist == NULL || album == NULL) {
        dc_set_error("Artist and album are required");
        return NULL;
    }

    char *escaped_artist = escape_lucene(artist);
    char *escaped_album = escape_lucene(album);
    if (escaped_artist == NULL || escaped_album == NULL) {
        free(escaped_artist);
        free(escaped_album);
        dc_set_error("Out of memory");
        return NULL;
    }

    size_t query_length = strlen(escaped_artist) + strlen(escaped_album) + 48;
    char *query = malloc(query_length);
    if (query == NULL) {
        free(escaped_artist);
        free(escaped_album);
        dc_set_error("Out of memory");
        return NULL;
    }
    snprintf(query, query_length, "release:\"%s\" AND artist:\"%s\"", escaped_album,
             escaped_artist);
    free(escaped_artist);
    free(escaped_album);

    char *url = build_url("release", query, NULL);
    free(query);
    if (url == NULL) {
        return NULL;
    }

    char *body = http_get_retry(url);
    free(url);
    json_t *payload = load_json(body);
    if (payload == NULL) {
        return NULL;
    }

    json_t *releases = json_array();
    json_t *response = json_object_get(payload, "releases");
    size_t index;
    json_t *release;
    json_array_foreach(response, index, release) {
        json_t *id = json_object_get(release, "id");
        if (!json_is_string(id)) {
            continue;
        }
        json_t *item = json_object();
        json_object_set_new(item, "id", json_string(json_string_value(id)));
        json_t *title = json_object_get(release, "title");
        json_object_set_new(
            item,
            "title",
            json_string(json_is_string(title) ? json_string_value(title) : "")
        );
        json_t *score = json_object_get(release, "score");
        json_object_set_new(
            item,
            "score",
            json_integer(json_is_integer(score) ? json_integer_value(score) : 0)
        );
        json_array_append_new(releases, item);
    }
    json_decref(payload);

    json_t *root = json_object();
    json_object_set_new(root, "releases", releases);
    return root;
}

char *dc_mb_search_release_json(const char *artist, const char *album) {
    json_t *root = search_release_results(artist, album);
    if (root == NULL) {
        return NULL;
    }
    return dump_json(root);
}

char *dc_mb_lookup_release_json(const char *mbid) {
    if (mbid == NULL) {
        dc_set_error("No MusicBrainz ID given");
        return NULL;
    }

    char path[64];
    snprintf(path, sizeof path, "release/%s", mbid);
    char *url = build_url(
        path, NULL, "recordings+artist-credits+labels+release-groups+genres");
    if (url == NULL) {
        return NULL;
    }

    char *body = http_get_retry(url);
    free(url);
    json_t *payload = load_json(body);
    if (payload == NULL) {
        return NULL;
    }

    json_t *id = json_object_get(payload, "id");
    if (!json_is_string(id)) {
        json_decref(payload);
        dc_set_error("MusicBrainz release has no ID");
        return NULL;
    }

    json_t *root = json_object();
    json_object_set_new(root, "id", json_string(json_string_value(id)));

    const char *text_keys[][2] = {
        {"title", "title"},
        {"date", "date"},
        {"country", "country"},
        {"status", "status"},
    };
    for (size_t index = 0; index < sizeof text_keys / sizeof text_keys[0]; index++) {
        json_t *value = json_object_get(payload, text_keys[index][0]);
        json_object_set_new(
            root,
            text_keys[index][1],
            json_string(json_is_string(value) ? json_string_value(value) : "")
        );
    }

    json_t *release_group = json_object_get(payload, "release-group");
    json_t *group_title = json_object_get(release_group, "title");
    json_object_set_new(
        root,
        "release_group",
        json_string(json_is_string(group_title) ? json_string_value(group_title) : "")
    );
    json_t *group_id = json_object_get(release_group, "id");
    json_object_set_new(
        root,
        "release_group_id",
        json_string(json_is_string(group_id) ? json_string_value(group_id) : "")
    );

    json_t *release_credits = json_object_get(payload, "artist-credit");
    json_object_set_new(root, "artists", artist_names(release_credits));
    json_object_set_new(root, "artist_ids", artist_ids(release_credits));

    json_t *genres = json_array();
    json_t *group_genres = json_object_get(release_group, "genres");
    size_t index;
    json_t *genre;
    json_array_foreach(group_genres, index, genre) {
        json_t *name = json_object_get(genre, "name");
        if (json_is_string(name)) {
            json_array_append_new(genres, json_string(json_string_value(name)));
        }
    }
    json_object_set_new(root, "genres", genres);

    json_t *tracks = json_array();
    int track_total = 0;
    json_t *media = json_object_get(payload, "media");
    json_t *medium;
    json_array_foreach(media, index, medium) {
        json_t *position = json_object_get(medium, "position");
        int disc = json_is_integer(position) ? (int) json_integer_value(position) : 1;
        json_t *medium_tracks = json_object_get(medium, "tracks");
        json_t *track;
        size_t track_index;
        json_array_foreach(medium_tracks, track_index, track) {
            json_t *item = json_object();
            json_object_set_new(item, "disc", json_integer(disc));

            json_t *number = json_object_get(track, "number");
            json_object_set_new(
                item,
                "number",
                json_string(json_is_string(number) ? json_string_value(number) : "")
            );
            json_t *title = json_object_get(track, "title");
            json_object_set_new(
                item,
                "title",
                json_string(json_is_string(title) ? json_string_value(title) : "")
            );

            json_t *length = json_object_get(track, "length");
            json_object_set_new(
                item,
                "length",
                json_is_integer(length) ? json_integer(json_integer_value(length)) : json_null()
            );

            json_t *track_id = json_object_get(track, "id");
            json_object_set_new(
                item,
                "id",
                json_string(json_is_string(track_id) ? json_string_value(track_id) : "")
            );

            json_t *recording = json_object_get(track, "recording");
            json_t *recording_id = json_object_get(recording, "id");
            json_object_set_new(
                item,
                "recording_id",
                json_string(json_is_string(recording_id) ? json_string_value(recording_id) : "")
            );

            json_t *track_credits = json_object_get(track, "artist-credit");
            json_object_set_new(item, "artists", artist_names(track_credits));
            json_object_set_new(item, "artist_ids", artist_ids(track_credits));

            json_array_append_new(tracks, item);
            track_total++;
            if (track_total >= MAX_TRACKS) {
                break;
            }
        }
    }
    json_object_set_new(root, "tracks", tracks);
    json_object_set_new(root, "track_total", json_integer(track_total));

    json_decref(payload);
    return dump_json(root);
}

char *dc_mb_lookup_recording_json(const char *mbid) {
    if (mbid == NULL) {
        dc_set_error("No MusicBrainz ID given");
        return NULL;
    }

    char path[64];
    snprintf(path, sizeof path, "recording/%s", mbid);
    char *url = build_url(path, NULL, "artist-credits");
    if (url == NULL) {
        return NULL;
    }

    char *body = http_get_retry(url);
    free(url);
    json_t *payload = load_json(body);
    if (payload == NULL) {
        return NULL;
    }

    json_t *id = json_object_get(payload, "id");
    if (!json_is_string(id)) {
        json_decref(payload);
        dc_set_error("MusicBrainz recording has no ID");
        return NULL;
    }

    json_t *root = json_object();
    json_object_set_new(root, "id", json_string(json_string_value(id)));
    json_t *title = json_object_get(payload, "title");
    json_object_set_new(
        root,
        "title",
        json_string(json_is_string(title) ? json_string_value(title) : "")
    );
    json_t *length = json_object_get(payload, "length");
    json_object_set_new(
        root,
        "length",
        json_is_integer(length) ? json_integer(json_integer_value(length)) : json_null()
    );
    json_t *credits = json_object_get(payload, "artist-credit");
    json_object_set_new(root, "artists", artist_names(credits));
    json_object_set_new(root, "artist_ids", artist_ids(credits));

    json_decref(payload);
    return dump_json(root);
}

static const char *image_extension(const char *data, size_t size) {
    if (size >= 8 && memcmp(data, "\x89PNG\r\n\x1a\n", 8) == 0) {
        return "png";
    }
    if (size >= 3 && (unsigned char) data[0] == 0xFF &&
        (unsigned char) data[1] == 0xD8 && (unsigned char) data[2] == 0xFF) {
        return "jpg";
    }
    return NULL;
}

static const char *cover_size_value(const char *size) {
    if (size == NULL || *size == '\0') {
        return "500";
    }
    if (strcmp(size, "250") != 0 && strcmp(size, "500") != 0 &&
        strcmp(size, "1200") != 0) {
        dc_set_error("Unsupported cover art size: %s", size);
        return NULL;
    }
    return size;
}

static const char *cover_required_id(const char *mbid) {
    if (mbid == NULL || *mbid == '\0' || strchr(mbid, '/') != NULL) {
        dc_set_error("Invalid MusicBrainz ID");
        return NULL;
    }
    return mbid;
}

static char *download_cover(const char *entity, const char *mbid,
                            const char *cover_size, const char *folder) {
    const char *base_url = cover_art_url();
    size_t url_length = strlen(base_url) + strlen(entity) + strlen(mbid) +
                        strlen(cover_size) + 16;
    char *url = malloc(url_length);
    if (url == NULL) {
        dc_set_error("Out of memory");
        return NULL;
    }
    snprintf(
        url,
        url_length,
        "%s/%s/%s/front-%s",
        base_url,
        entity,
        mbid,
        cover_size
    );

    size_t image_size = 0;
    char *data = http_get_cover_retry(url, &image_size);
    free(url);
    if (data == NULL) {
        return NULL;
    }

    const char *extension = image_extension(data, image_size);
    if (extension == NULL) {
        free(data);
        dc_set_error("Unexpected cover art format");
        return NULL;
    }

    size_t folder_length = strlen(folder);
    const char *separator =
            folder_length > 0 && folder[folder_length - 1] == '/' ? "" : "/";
    size_t path_length = folder_length + strlen(separator) + 11;
    char *path = malloc(path_length);
    if (path == NULL) {
        free(data);
        dc_set_error("Out of memory");
        return NULL;
    }
    snprintf(path, path_length, "%s%scover.%s", folder, separator, extension);

    FILE *file = fopen(path, "wb");
    if (file == NULL) {
        dc_set_error("Could not write cover art to %s", path);
        free(path);
        free(data);
        return NULL;
    }
    int written = fwrite(data, 1, image_size, file) == image_size;
    if (fclose(file) != 0) {
        written = 0;
    }
    free(data);
    if (!written) {
        dc_set_error("Could not write cover art to %s", path);
        free(path);
        return NULL;
    }

    json_t *root = json_object();
    json_object_set_new(root, "path", json_string(path));
    free(path);
    return dump_json(root);
}

char *dc_mb_download_cover_json(const char *entity, const char *mbid,
                                const char *size, const char *folder) {
    if (entity == NULL || mbid == NULL || folder == NULL) {
        dc_set_error("Cover art entity, MusicBrainz ID and folder are required");
        return NULL;
    }
    if (strcmp(entity, "release") != 0 && strcmp(entity, "release-group") != 0) {
        dc_set_error("Unsupported cover art entity: %s", entity);
        return NULL;
    }
    if (cover_required_id(mbid) == NULL) {
        return NULL;
    }
    const char *cover_size = cover_size_value(size);
    if (cover_size == NULL) {
        return NULL;
    }
    return download_cover(entity, mbid, cover_size, folder);
}

#define MAX_COVER_SEARCH_CANDIDATES 5
#define ERROR_BUFFER_SIZE 512

static int is_missing_cover_error(void) {
    return strcmp(dc_last_error(), "No cover art found") == 0;
}

static void remember_error(char *buffer) {
    snprintf(buffer, ERROR_BUFFER_SIZE, "%s", dc_last_error());
}

char *dc_mb_download_cover_search_json(const char *release_id,
                                       const char *release_group_id,
                                       const char *artist, const char *album,
                                       const char *size, const char *folder) {
    if (folder == NULL) {
        dc_set_error("Cover art folder is required");
        return NULL;
    }
    const char *cover_size = cover_size_value(size);
    if (cover_size == NULL) {
        return NULL;
    }
    if (release_id != NULL && *release_id != '\0' &&
        cover_required_id(release_id) == NULL) {
        return NULL;
    }
    if (release_group_id != NULL && *release_group_id != '\0' &&
        cover_required_id(release_group_id) == NULL) {
        return NULL;
    }

    int has_terms = artist != NULL && *artist != '\0' &&
                         album != NULL && *album != '\0';
    if (!has_terms && (release_id == NULL || *release_id == '\0') &&
        (release_group_id == NULL || *release_group_id == '\0')) {
        dc_set_error("MusicBrainz ID or artist and album are required");
        return NULL;
    }

    char last_error[ERROR_BUFFER_SIZE] = "";

    if (release_id != NULL && *release_id != '\0') {
        char *result = download_cover("release", release_id, cover_size, folder);
        if (result != NULL) {
            return result;
        }
        remember_error(last_error);
        if (!is_missing_cover_error()) {
            return NULL;
        }
    }
    if (release_group_id != NULL && *release_group_id != '\0') {
        char *result =
                download_cover("release-group", release_group_id, cover_size, folder);
        if (result != NULL) {
            return result;
        }
        remember_error(last_error);
        if (!is_missing_cover_error()) {
            return NULL;
        }
    }

    if (!has_terms) {
        dc_set_error("%s", last_error);
        return NULL;
    }

    /* Walk the search results until one release has cover art. */
    json_t *search = search_release_results(artist, album);
    if (search == NULL) {
        return NULL;
    }
    json_t *releases = json_object_get(search, "releases");
    size_t index;
    json_t *release;
    int tried = 0;
    json_array_foreach(releases, index, release) {
        if (tried >= MAX_COVER_SEARCH_CANDIDATES) {
            break;
        }
        json_t *id = json_object_get(release, "id");
        if (!json_is_string(id) || *json_string_value(id) == '\0' ||
            strchr(json_string_value(id), '/') != NULL) {
            continue;
        }
        tried++;
        char *result = download_cover(
            "release", json_string_value(id), cover_size, folder
        );
        if (result != NULL) {
            json_decref(search);
            return result;
        }
        remember_error(last_error);
        if (!is_missing_cover_error()) {
            json_decref(search);
            return NULL;
        }
    }
    json_decref(search);

    if (tried == 0) {
        dc_set_error("No releases found");
        return NULL;
    }
    dc_set_error("%s", last_error);
    return NULL;
}

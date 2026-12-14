#include <errno.h>
#include <stdio.h>

#include <filesystem>
#include <string>
#include <vector>

#include <jansson.h>

#include <audioproperties.h>
#include <fileref.h>
#include <flacproperties.h>
#include <mp4properties.h>
#include <tfile.h>
#include <tpropertymap.h>
#include <tstring.h>
#include <tstringlist.h>
#include <wavproperties.h>

#include "discographee/core.h"

#include "common.h"

namespace {
    struct TagKey {
        const char *json_key;
        const char *tag_key;
    };

    const TagKey TAG_KEYS[] = {
        {"title", "TITLE"},
        {"artist", "ARTIST"},
        {"album", "ALBUM"},
        {"albumartist", "ALBUMARTIST"},
        {"genre", "GENRE"},
        {"date", "DATE"},
        {"tracknumber", "TRACKNUMBER"},
        {"tracktotal", "TRACKTOTAL"},
        {"discnumber", "DISCNUMBER"},
        {"musicbrainz_albumid", "MUSICBRAINZ_ALBUMID"},
        {"musicbrainz_albumartistid", "MUSICBRAINZ_ALBUMARTISTID"},
        {"musicbrainz_artistid", "MUSICBRAINZ_ARTISTID"},
        {"musicbrainz_trackid", "MUSICBRAINZ_TRACKID"},
        {"musicbrainz_releasetrackid", "MUSICBRAINZ_RELEASETRACKID"},
        {"musicbrainz_releasegroupid", "MUSICBRAINZ_RELEASEGROUPID"},
    };

    TagLib::String tag_string(const char *value) {
        return TagLib::String(value, TagLib::String::UTF8);
    }

    std::string join_values(const TagLib::StringList &values) {
        if (values.isEmpty()) {
            return std::string();
        }
        return values.toString(tag_string("; ")).to8Bit(true);
    }

    std::string format_from_path(const char *path) {
        std::string name(path);
        std::size_t dot = name.find_last_of('.');
        std::size_t slash = name.find_last_of('/');
        if (dot == std::string::npos || (slash != std::string::npos && dot < slash)) {
            return std::string();
        }
        std::string extension = name.substr(dot + 1);
        for (char &character: extension) {
            if (character >= 'a' && character <= 'z') {
                character = static_cast<char>(character - 'a' + 'A');
            }
        }
        return extension;
    }

    bool is_lossless(const std::string &format) {
        return format == "AIFF" || format == "APE" || format == "FLAC" ||
               format == "WAV" || format == "WV";
    }

    const char *quality_for(const std::string &format, int bits, int rate) {
        if (!is_lossless(format)) {
            return "low";
        }
        if (bits <= 0 || rate <= 0) {
            return "low";
        }
        if (bits <= 16 && rate <= 44100) {
            return "high";
        }
        if (bits <= 24 && rate <= 192000) {
            return "max";
        }
        return "low";
    }

    int property_bits(const TagLib::AudioProperties *properties) {
        if (properties == nullptr) {
            return 0;
        }
        if (const auto *flac = dynamic_cast<const TagLib::FLAC::Properties *>(properties)) {
            return flac->bitsPerSample();
        }
        if (const auto *mp4 = dynamic_cast<const TagLib::MP4::Properties *>(properties)) {
            return mp4->bitsPerSample();
        }
        if (const auto *wav = dynamic_cast<const TagLib::RIFF::WAV::Properties *>(properties)) {
            return wav->bitsPerSample();
        }
        return 0;
    }

    std::string format_sample_rate(int rate) {
        if (rate <= 0) {
            return std::string();
        }
        if (rate % 1000 == 0) {
            return std::to_string(rate / 1000) + " kHz";
        }
        char text[32];
        snprintf(text, sizeof text, "%.1f kHz", rate / 1000.0);
        return text;
    }

    // Human-readable stream description shared by the front ends, e.g.
    // "44.1 kHz / 16 bit FLAC". MP3 leaves out the sample rate because its
    // constant 44.1 kHz says less than the bitrate.
    std::string stream_label_for(
        const std::string &format,
        int bits,
        int rate,
        int bitrate
    ) {
        std::vector<std::string> parts;
        if (format != "MP3") {
            std::string sample_rate = format_sample_rate(rate);
            if (!sample_rate.empty()) {
                parts.push_back(sample_rate);
            }
        }
        if (bits > 0) {
            parts.push_back(std::to_string(bits) + " bit");
        }
        if (format == "MP3" && bitrate > 0) {
            parts.push_back(std::to_string(bitrate) + " kbps");
        }

        std::string description;
        for (const std::string &part: parts) {
            if (!description.empty()) {
                description += " / ";
            }
            description += part;
        }
        if (description.empty()) {
            return format;
        }
        if (format.empty()) {
            return description;
        }
        return description + " " + format;
    }

    void set_json_string(json_t *object, const char *key, const std::string &value) {
        if (value.empty()) {
            return;
        }
        json_object_set_new(object, key, json_string(value.c_str()));
    }

    void split_number(std::string &number, std::string &total) {
        std::size_t slash = number.find('/');
        if (slash == std::string::npos) {
            return;
        }
        total = number.substr(slash + 1);
        number = number.substr(0, slash);
    }

    char *dump_json(json_t *root) {
        char *text = json_dumps(root, JSON_COMPACT | JSON_ENSURE_ASCII);
        json_decref(root);
        if (text == nullptr) {
            dc_set_error("Could not encode JSON");
        }
        return text;
    }

    std::string lyrics_stem(const char *path) {
        std::string stem(path);
        std::size_t dot = stem.find_last_of('.');
        std::size_t slash = stem.find_last_of('/');
        if (dot != std::string::npos && (slash == std::string::npos || dot > slash)) {
            stem = stem.substr(0, dot);
        }
        return stem;
    }

    const char *const LYRICS_EXTENSIONS[] = {".lrc", ".LRC"};

    std::string trim(const std::string &value) {
        std::size_t first = value.find_first_not_of(" \t\n\r\f\v");
        if (first == std::string::npos) {
            return std::string();
        }
        std::size_t last = value.find_last_not_of(" \t\n\r\f\v");
        return value.substr(first, last - first + 1);
    }

    bool is_valid_file_name(const std::string &name) {
        return !name.empty() && name != "." && name != ".." &&
               name.find('/') == std::string::npos;
    }

    int apply_tags(const char *path, json_t *tags) {
        TagLib::FileRef ref(path);
        TagLib::File *file = ref.file();
        if (file == nullptr) {
            dc_set_error("Unsupported or unreadable file: %s", path);
            return -1;
        }

        TagLib::PropertyMap map = file->properties();
        for (const TagKey &key: TAG_KEYS) {
            json_t *value = json_object_get(tags, key.json_key);
            if (value == nullptr) {
                continue;
            }
            const char *text = json_is_string(value) ? json_string_value(value) : nullptr;
            if (text == nullptr || *text == '\0') {
                map.erase(tag_string(key.tag_key));
                continue;
            }
            TagLib::StringList values;
            values.append(tag_string(text));
            map.replace(tag_string(key.tag_key), values);
        }

        file->setProperties(map);
        if (!file->save()) {
            dc_set_error("Could not save tags to %s", path);
            return -1;
        }
        return 0;
    }

    int remove_lyrics_impl(const char *path) {
        std::string stem = lyrics_stem(path);
        int removed = 0;
        for (const char *extension: LYRICS_EXTENSIONS) {
            std::string sidecar = stem + extension;
            if (::remove(sidecar.c_str()) == 0) {
                removed = 1;
            } else if (errno != ENOENT) {
                dc_set_error("Could not remove lyrics %s", sidecar.c_str());
                return -1;
            }
        }
        return removed;
    }

    int write_lyrics_impl(const char *path, const char *lyrics) {
        if (lyrics == nullptr || *lyrics == '\0') {
            return remove_lyrics_impl(path) < 0 ? -1 : 0;
        }

        std::string stem = lyrics_stem(path);
        std::string target = stem + LYRICS_EXTENSIONS[0];
        for (const char *extension: LYRICS_EXTENSIONS) {
            FILE *existing = fopen((stem + extension).c_str(), "rb");
            if (existing != nullptr) {
                fclose(existing);
                target = stem + extension;
                break;
            }
        }

        FILE *file = fopen(target.c_str(), "wb");
        if (file == nullptr) {
            dc_set_error("Could not write lyrics to %s", target.c_str());
            return -1;
        }
        std::size_t length = std::string(lyrics).size();
        bool written = fwrite(lyrics, 1, length, file) == length;
        if (fclose(file) != 0) {
            written = false;
        }
        if (!written) {
            dc_set_error("Could not write lyrics to %s", target.c_str());
            return -1;
        }
        return 0;
    }

    int move_lyrics_impl(const char *old_path, const char *new_path) {
        std::string old_stem = lyrics_stem(old_path);
        std::string new_stem = lyrics_stem(new_path);
        for (const char *extension: LYRICS_EXTENSIONS) {
            std::string source = old_stem + extension;
            FILE *existing = fopen(source.c_str(), "rb");
            if (existing == nullptr) {
                continue;
            }
            fclose(existing);

            std::string target = new_stem + extension;
            if (::rename(source.c_str(), target.c_str()) != 0) {
                dc_set_error("Could not move lyrics %s", source.c_str());
                return -1;
            }
            return 1;
        }
        return 0;
    }
} // namespace

extern "C" char *dc_read_tags_json(const char *path) {
    if (path == nullptr) {
        dc_set_error("No file path given");
        return nullptr;
    }

    TagLib::FileRef ref(path, true, TagLib::AudioProperties::Fast);
    if (ref.isNull() || ref.file() == nullptr) {
        dc_set_error("Unsupported or unreadable file: %s", path);
        return nullptr;
    }

    TagLib::PropertyMap map = ref.file()->properties();
    auto value = [&map](const char *key) -> std::string {
        TagLib::PropertyMap::ConstIterator iterator = map.find(tag_string(key));
        if (iterator == map.end()) {
            return std::string();
        }
        return join_values(iterator->second);
    };

    json_t *root = json_object();
    for (const TagKey &key: TAG_KEYS) {
        set_json_string(root, key.json_key, value(key.tag_key));
    }

    // Some formats keep the total inside the track/disc number ("4/11")
    json_t *track = json_object_get(root, "tracknumber");
    if (track != nullptr && json_object_get(root, "tracktotal") == nullptr) {
        std::string number = json_string_value(track);
        std::string total;
        split_number(number, total);
        if (!total.empty()) {
            json_object_set_new(root, "tracknumber", json_string(number.c_str()));
            json_object_set_new(root, "tracktotal", json_string(total.c_str()));
        }
    }
    json_t *disc = json_object_get(root, "discnumber");
    if (disc != nullptr) {
        std::string number = json_string_value(disc);
        std::string total;
        split_number(number, total);
        if (!total.empty()) {
            json_object_set_new(root, "discnumber", json_string(number.c_str()));
        }
    }

    return dump_json(root);
}

extern "C" int dc_write_tags_json(const char *path, const char *json) {
    if (path == nullptr) {
        dc_set_error("No file path given");
        return -1;
    }
    if (json == nullptr) {
        dc_set_error("No tags given");
        return -1;
    }

    json_error_t error;
    json_t *root = json_loads(json, 0, &error);
    if (root == nullptr) {
        dc_set_error("Invalid tags JSON: %s", error.text);
        return -1;
    }
    if (!json_is_object(root)) {
        json_decref(root);
        dc_set_error("Tags JSON must be an object");
        return -1;
    }

    int result = apply_tags(path, root);
    json_decref(root);
    return result;
}

extern "C" char *dc_read_file_info_json(const char *path) {
    if (path == nullptr) {
        dc_set_error("No file path given");
        return nullptr;
    }

    std::string format_name = format_from_path(path);
    TagLib::FileRef ref(path, true, TagLib::AudioProperties::Fast);
    const TagLib::AudioProperties *properties =
            ref.isNull() ? nullptr : ref.audioProperties();

    json_t *root = json_object();
    set_json_string(root, "format", format_name);

    if (properties == nullptr) {
        json_object_set_new(root, "stream", json_false());
        json_object_set_new(root, "channels", json_null());
        json_object_set_new(root, "length", json_null());
        json_object_set_new(root, "sample_rate", json_null());
        json_object_set_new(root, "bits_per_sample", json_null());
        json_object_set_new(root, "bitrate", json_null());
        json_object_set_new(root, "quality", json_null());
        set_json_string(root, "stream_label", stream_label_for(format_name, 0, 0, 0));
        return dump_json(root);
    }

    int bits = property_bits(properties);
    int rate = properties->sampleRate();
    json_object_set_new(root, "stream", json_true());
    json_object_set_new(root, "channels", json_integer(properties->channels()));
    json_object_set_new(
        root,
        "length",
        json_real(properties->lengthInMilliseconds() / 1000.0)
    );
    json_object_set_new(root, "sample_rate", json_integer(rate));
    json_object_set_new(
        root,
        "bits_per_sample",
        bits > 0 ? json_integer(bits) : json_null()
    );
    json_object_set_new(
        root,
        "bitrate",
        properties->bitrate() > 0 ? json_integer(properties->bitrate()) : json_null()
    );
    json_object_set_new(
        root,
        "quality",
        json_string(quality_for(format_name, bits, rate))
    );
    set_json_string(
        root,
        "stream_label",
        stream_label_for(format_name, bits, rate, properties->bitrate())
    );

    return dump_json(root);
}

extern "C" char *dc_read_lyrics_json(const char *path) {
    if (path == nullptr) {
        dc_set_error("No file path given");
        return nullptr;
    }

    std::string stem = lyrics_stem(path);
    FILE *file = nullptr;
    for (const char *extension: LYRICS_EXTENSIONS) {
        file = fopen((stem + extension).c_str(), "rb");
        if (file != nullptr) {
            break;
        }
    }

    json_t *root = json_object();
    if (file == nullptr) {
        return dump_json(root);
    }

    std::string contents;
    char chunk[4096];
    std::size_t read = 0;
    while ((read = fread(chunk, 1, sizeof chunk, file)) > 0) {
        contents.append(chunk, read);
    }
    fclose(file);

    json_object_set_new(root, "lyrics", json_string(contents.c_str()));
    return dump_json(root);
}

extern "C" int dc_write_lyrics(const char *path, const char *lyrics) {
    if (path == nullptr) {
        dc_set_error("No file path given");
        return -1;
    }
    return write_lyrics_impl(path, lyrics);
}

extern "C" int dc_remove_lyrics(const char *path) {
    if (path == nullptr) {
        dc_set_error("No file path given");
        return -1;
    }
    return remove_lyrics_impl(path);
}

extern "C" int dc_move_lyrics(const char *old_path, const char *new_path) {
    if (old_path == nullptr || new_path == nullptr) {
        dc_set_error("No file path given");
        return -1;
    }
    return move_lyrics_impl(old_path, new_path);
}

extern "C" char *dc_save_file_json(const char *path, const char *json) {
    if (path == nullptr) {
        dc_set_error("No file path given");
        return nullptr;
    }
    if (json == nullptr) {
        dc_set_error("No changes given");
        return nullptr;
    }

    json_error_t error;
    json_t *changes = json_loads(json, 0, &error);
    if (changes == nullptr) {
        dc_set_error("Invalid changes JSON: %s", error.text);
        return nullptr;
    }
    if (!json_is_object(changes)) {
        json_decref(changes);
        dc_set_error("Changes JSON must be an object");
        return nullptr;
    }

    std::string current_path(path);
    bool failed = false;

    json_t *filename = json_object_get(changes, "filename");
    if (filename != nullptr) {
        if (!json_is_string(filename)) {
            dc_set_error("File name must be a string");
            failed = true;
        } else {
            std::string new_name = trim(json_string_value(filename));
            if (!is_valid_file_name(new_name)) {
                dc_set_error("Invalid file name: %s", new_name.c_str());
                failed = true;
            } else {
                std::filesystem::path old_file(current_path);
                if (new_name != old_file.filename().string()) {
                    std::filesystem::path new_file = old_file.parent_path() / new_name;
                    std::error_code file_error;
                    if (std::filesystem::exists(new_file, file_error)) {
                        dc_set_error(
                            "A file with that name already exists: %s",
                            new_name.c_str()
                        );
                        failed = true;
                    } else if (file_error) {
                        dc_set_error("Could not access %s", new_file.string().c_str());
                        failed = true;
                    } else {
                        std::filesystem::rename(old_file, new_file, file_error);
                        if (file_error) {
                            dc_set_error("Could not rename %s", current_path.c_str());
                            failed = true;
                        } else {
                            std::string old_path = current_path;
                            current_path = new_file.string();
                            if (move_lyrics_impl(old_path.c_str(), current_path.c_str()) < 0) {
                                failed = true;
                            }
                        }
                    }
                }
            }
        }
    }

    json_t *tags = failed ? nullptr : json_object_get(changes, "tags");
    if (tags != nullptr) {
        if (!json_is_object(tags)) {
            dc_set_error("Tags must be an object");
            failed = true;
        } else if (apply_tags(current_path.c_str(), tags) < 0) {
            failed = true;
        }
    }

    json_t *lyrics = failed ? nullptr : json_object_get(changes, "lyrics");
    if (lyrics != nullptr) {
        if (!json_is_string(lyrics)) {
            dc_set_error("Lyrics must be a string");
            failed = true;
        } else if (write_lyrics_impl(
            current_path.c_str(),
            json_string_value(lyrics)
        ) < 0) {
            failed = true;
        }
    }

    json_t *result = json_object();
    json_object_set_new(result, "path", json_string(current_path.c_str()));
    if (failed) {
        json_object_set_new(result, "error", json_string(dc_last_error()));
    }
    json_decref(changes);
    return dump_json(result);
}

from discographee.settings import (
    COVER_ART_SIZES,
    DEFAULT_COVER_ART_SIZE,
    SETTINGS_ID,
    cover_art_size_index,
    get_settings,
)


def test_cover_art_sizes_match_schema():
    assert COVER_ART_SIZES == ('250', '500', '1200')
    assert DEFAULT_COVER_ART_SIZE == '1200'


def test_cover_art_size_index():
    assert cover_art_size_index('250') == 0
    assert cover_art_size_index('500') == 1
    assert cover_art_size_index('1200') == 2
    assert cover_art_size_index('unknown') == 2


def test_get_settings_uses_application_schema():
    settings = get_settings()
    schema = settings.props.settings_schema

    assert schema.get_id() == SETTINGS_ID
    assert 'include-subfolders' in schema.list_keys()
    assert 'short-release-date' in schema.list_keys()
    assert 'cover-art-size' in schema.list_keys()
    assert settings.get_boolean('include-subfolders') is False

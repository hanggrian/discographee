# SPDX-License-Identifier: MIT

from os.path import basename

from discographee.artwork import find_artwork


def _touch(folder, *names):
    for name in names:
        (folder / name).write_text('')


def test_returns_none_without_images(tmp_path):
    _touch(tmp_path, '01 - Snow.mp3', 'notes.txt')

    assert find_artwork(tmp_path) is None


def test_prefers_png_over_jpeg(tmp_path):
    _touch(tmp_path, 'folder.jpg', 'cover.jpg', 'cover.png')

    assert basename(find_artwork(tmp_path)) == 'cover.png'


def test_prefers_well_known_names(tmp_path):
    _touch(tmp_path, 'artwork.jpg', 'folder.jpg')

    assert basename(find_artwork(tmp_path)) == 'folder.jpg'


def test_matches_names_case_insensitively(tmp_path):
    _touch(tmp_path, 'COVER.JPG')

    assert basename(find_artwork(tmp_path)) == 'COVER.JPG'


def test_falls_back_to_any_image(tmp_path):
    _touch(tmp_path, 'front.jpg', '01 - Snow.mp3')

    assert basename(find_artwork(tmp_path)) == 'front.jpg'


def test_ignores_directories_named_like_images(tmp_path):
    (tmp_path / 'cover.jpg').mkdir()
    _touch(tmp_path, 'front.png')

    assert basename(find_artwork(tmp_path)) == 'front.png'


def test_returns_none_for_missing_folder(tmp_path):
    assert find_artwork(tmp_path / 'missing') is None

# SPDX-License-Identifier: MIT


def test_renders_title_and_description(empty_state):
    status_page = empty_state.status_page

    assert status_page.get_title() == 'Discographee'
    assert status_page.get_description() == (
        'Open or drag in an album folder to edit its metadata.'
    )
    assert status_page.has_css_class('nofiles')
    assert empty_state.open_folder_button.get_label() == 'Open Folder'


def test_button_emits_open_folder(empty_state):
    emitted = []
    empty_state.connect('open-folder', lambda *_: emitted.append(True))

    empty_state.open_folder_button.emit('clicked')

    assert emitted == [True]


def test_sets_icon_on_status_page(empty_state):
    empty_state.set_icon_name('com.hanggrian.Discographee')

    assert empty_state.status_page.get_icon_name() == 'com.hanggrian.Discographee'

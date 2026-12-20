def test_cover_size_default_and_selection():
    from discographee.preferences import DiscographeePreferencesDialog  # pylint: disable=import-outside-toplevel

    dialog = DiscographeePreferencesDialog()
    try:
        model = dialog.cover_size_combo.get_model()
        assert model.get_n_items() == 3
        assert dialog.cover_size_combo.get_selected() == 2

        dialog.cover_size_combo.set_selected(0)
        assert dialog.settings.get_string('cover-art-size') == '250'
    finally:
        dialog.close()


def test_include_subfolders_check_binds_setting():
    from discographee.preferences import DiscographeePreferencesDialog  # pylint: disable=import-outside-toplevel
    from discographee.settings import get_settings  # pylint: disable=import-outside-toplevel

    settings = get_settings()
    settings.set_boolean('include-subfolders', False)
    dialog = DiscographeePreferencesDialog()
    try:
        assert dialog.include_subfolders_check.get_active() is False

        settings.set_boolean('include-subfolders', True)
        assert dialog.include_subfolders_check.get_active() is True

        dialog.include_subfolders_check.set_active(False)
        assert settings.get_boolean('include-subfolders') is False
    finally:
        settings.set_boolean('include-subfolders', False)
        dialog.close()

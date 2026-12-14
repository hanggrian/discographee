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

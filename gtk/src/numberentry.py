# SPDX-License-Identifier: MIT

from gi.repository import Adw, Gtk


class NumberEntryRow(Adw.EntryRow):
    """Entry row that only keeps digits, used for the number, total and disc
    fields."""

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.set_input_purpose(Gtk.InputPurpose.NUMBER)
        self.connect('notify::text', self.on_text_changed)

    @staticmethod
    def filter_text(text):
        return ''.join(char for char in text if '0' <= char <= '9')

    def on_text_changed(self, *_):
        text = self.get_text()
        filtered = self.filter_text(text)
        if filtered != text:
            self.set_text(filtered)

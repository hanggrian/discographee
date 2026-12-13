# SPDX-License-Identifier: MIT

from gi.repository import Gtk


def test_filter_keeps_only_digits():
    from discographee.numberentry import NumberEntryRow

    assert NumberEntryRow.filter_text('12a3') == '123'
    assert NumberEntryRow.filter_text('1.5') == '15'
    assert NumberEntryRow.filter_text('-7') == '7'
    assert NumberEntryRow.filter_text('007') == '007'
    assert NumberEntryRow.filter_text('abc') == ''
    assert NumberEntryRow.filter_text('') == ''
    assert NumberEntryRow.filter_text('١٢') == ''


def test_entry_drops_typed_non_digits(number_entry):
    number_entry.set_text('4x2')
    assert number_entry.get_text() == '42'

    number_entry.set_text('abc')
    assert number_entry.get_text() == ''


def test_entry_keeps_valid_number(number_entry):
    number_entry.set_text('12')
    assert number_entry.get_text() == '12'


def test_entry_requests_number_input(number_entry):
    assert number_entry.get_input_purpose() == Gtk.InputPurpose.NUMBER


def test_window_number_rows_use_number_entry(window):
    from discographee.numberentry import NumberEntryRow

    for field in ('tracknumber', 'tracktotal', 'discnumber'):
        assert isinstance(window._tag_rows[field], NumberEntryRow)

import importlib.util
import os
import sys
from pathlib import Path

import gi
import pytest

gi.require_version('Gtk', '4.0')
gi.require_version('Adw', '1')

# Pylint does not account for the required GI version checks before imports
# pylint: disable=wrong-import-position
from gi.repository import Adw, Gio, GLib, Gtk
# pylint: enable=wrong-import-position

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / 'gtk' / 'src'
BUILD_DIR = Path(
    os.environ.get('DISCOGRAPHEE_GTK_BUILD_DIR', ROOT / 'gtk' / 'output'),
)
RESOURCE_PATH = Path(
    os.environ.get(
        'DISCOGRAPHEE_GRESOURCE',
        BUILD_DIR / 'src' / 'discographee.gresource',
    ),
)
SCHEMA_DIR = Path(
    os.environ.get('GSETTINGS_SCHEMA_DIR', BUILD_DIR / 'src'),
)


def _find_core_library():
    configured = os.environ.get('DISCOGRAPHEE_CORE_LIB')
    if configured:
        return Path(configured)

    names = (
        'libdiscographee-core.so',
        'libdiscographee-core.dylib',
    )
    for name in names:
        for directory in (
            ROOT / 'lib' / 'output' / 'src',
            ROOT / 'lib' / 'src' / 'output',
        ):
            path = directory / name
            if path.is_file():
                return path
    return None


def _load_package():
    spec = importlib.util.spec_from_file_location(
        'discographee',
        SOURCE_DIR / '__init__.py',
        submodule_search_locations=[str(SOURCE_DIR)],
    )
    assert spec is not None
    assert spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    sys.modules['discographee'] = module
    spec.loader.exec_module(module)
    return module


def _resource_prefix():
    for prefix in (
        '/com/hanggrian/Discographee',
        '/com/hanggrian/Discographee/Devel',
    ):
        try:
            Gio.resources_get_info(
                f'{prefix}/ui/window.ui',
                Gio.ResourceLookupFlags.NONE,
            )
        except GLib.Error:
            continue
        return prefix
    raise pytest.UsageError(f'No Discographee UI found in {RESOURCE_PATH}')


if not RESOURCE_PATH.is_file():
    raise pytest.UsageError(
        f'GTK resource not found at {RESOURCE_PATH}; '
        'run "meson compile -C gtk/output" first',
    )
if not SCHEMA_DIR.is_dir():
    raise pytest.UsageError(
        f'GSettings schema directory not found at {SCHEMA_DIR}; '
        'run "meson compile -C gtk/output" first',
    )
core_library = _find_core_library()
if core_library is None:
    raise pytest.UsageError(
        'discographee-core library not found; '
        'run "meson compile -C lib/output" or set DISCOGRAPHEE_CORE_LIB',
    )

os.environ['DISCOGRAPHEE_CORE_LIB'] = str(core_library)
os.environ['GSETTINGS_SCHEMA_DIR'] = str(SCHEMA_DIR)
os.environ['GSETTINGS_BACKEND'] = 'memory'

if not Gtk.init_check():
    raise pytest.UsageError(
        'GTK could not be initialized; run under a display or use xvfb-run',
    )
Adw.init()

resource = Gio.Resource.load(str(RESOURCE_PATH))
Gio.resources_register(resource)

package = _load_package()
package.APP_GRESOURCE_PATH = _resource_prefix()


@pytest.fixture(scope='session', name='application')
def application_fixture():
    app = Adw.Application(
        application_id='com.hanggrian.Discographee.WidgetTests',
    )
    app.register(None)
    yield app


# The application package is installed under its runtime alias by _load_package().
# pylint: disable=import-outside-toplevel
@pytest.fixture
def window(application):
    from discographee.window import DiscographeeWindow

    widget = DiscographeeWindow(application=application)
    yield widget
    widget.destroy()


@pytest.fixture
def file_list():
    from discographee.filelist import DiscographeeFileList

    widget = DiscographeeFileList()
    yield widget
    widget.unparent()


@pytest.fixture
def file_list_item():
    from discographee.filelistitem import DiscographeeFileListItem

    widget = DiscographeeFileListItem()
    yield widget
    widget.unparent()


@pytest.fixture
def number_entry():
    from discographee.numberentry import NumberEntryRow

    widget = NumberEntryRow()
    yield widget
    widget.unparent()


@pytest.fixture
def empty_state():
    from discographee.emptystate import DiscographeeEmptyState

    widget = DiscographeeEmptyState()
    yield widget
    widget.unparent()


@pytest.fixture
def artwork_view():
    from discographee.artworkview import DiscographeeArtworkView

    widget = DiscographeeArtworkView()
    yield widget
    widget.unparent()


@pytest.fixture
def sidebar():
    from discographee.sidebar import DiscographeeSidebar

    widget = DiscographeeSidebar()
    yield widget
    widget.unparent()


@pytest.fixture
def track_details():
    from discographee.trackdetails import DiscographeeTrackDetails

    widget = DiscographeeTrackDetails()
    yield widget
    widget.unparent()
# pylint: enable=import-outside-toplevel

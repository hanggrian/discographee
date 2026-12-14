pkgdatadir = join_paths(get_option('prefix'), get_option('datadir'), meson.project_name())
moduledir = join_paths(pkgdatadir, 'discographee')
gnome = import('gnome')
python = import('python')

conf = configuration_data()
conf.set('PYTHON', python.find_installation('python3').full_path())
conf.set('VERSION', meson.project_version())
conf.set('APP_ID', app_id)
conf.set('APP_GRESOURCE_PATH', '/' + app_id.replace('.', '/'))
if get_option('devel')
  conf.set('DEVEL', 'True')
else
  conf.set('DEVEL', 'False')
endif
conf.set('pkgdatadir', pkgdatadir)
conf.set('localedir', join_paths(get_option('prefix'), get_option('localedir')))

blueprints = custom_target('blueprints',
  input: files(
    'ui/artworkview.blp',
    'ui/emptystate.blp',
    'ui/filelistitem.blp',
    'ui/preferences.blp',
    'ui/sidebar.blp',
    'ui/trackdetails.blp',
    'ui/window.blp',
  ),
  output: '.',
  command: [
    find_program('blueprint-compiler'),
    'batch-compile',
    '@OUTPUT@',
    '@CURRENT_SOURCE_DIR@',
    '@INPUT@',
  ],
)

glib_compile_schemas = find_program('glib-compile-schemas')
custom_target(
  'gschemas',
  input: 'com.hanggrian.Discographee.gschema.xml',
  output: 'gschemas.compiled',
  command: [
    glib_compile_schemas,
    '--targetdir', meson.current_build_dir(),
    meson.current_source_dir(),
  ],
  install: true,
  install_dir: join_paths(get_option('datadir'), 'glib-2.0', 'schemas'),
  build_by_default: true,
)

install_data(
  'com.hanggrian.Discographee.gschema.xml',
  install_dir: join_paths(get_option('datadir'), 'glib-2.0', 'schemas'),
)

gnome.compile_resources('discographee',
  configure_file(
    input: files('discographee.gresource.xml.in'),
    output: 'discographee.gresource.xml',
    configuration: conf,
  ),
  gresource_bundle: true,
  install: true,
  install_dir: pkgdatadir,
  dependencies: [blueprints, files('style.css')],
)

configure_file(
  input: 'discographee.in',
  output: bin_name,
  configuration: conf,
  install: true,
  install_dir: get_option('bindir'),
  install_mode: 'rwxr-xr-x',
)

discographee_sources = [
  '__init__.py',
  'artwork.py',
  'artworkview.py',
  'core.py',
  'emptystate.py',
  'file.py',
  'fileinfo.py',
  'filelist.py',
  'filelistitem.py',
  'main.py',
  'musicbrainz.py',
  'numberentry.py',
  'preferences.py',
  'settings.py',
  'sidebar.py',
  'tags.py',
  'trackdetails.py',
  'window.py',
]

install_data(discographee_sources, install_dir: moduledir)

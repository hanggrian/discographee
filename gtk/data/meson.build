data_conf = configuration_data()
data_conf.set('APP_ID', app_id)
data_conf.set('APP_BIN_NAME', bin_name)
data_conf.set('BINDIR', join_paths(get_option('prefix'), get_option('bindir')))
data_conf.set('VERSION', meson.project_version())

desktop_file = configure_file(
  input: 'com.hanggrian.Discographee.desktop.in',
  output: app_id + '.desktop',
  configuration: data_conf,
  install: true,
  install_dir: join_paths(get_option('datadir'), 'applications'),
)

desktop_utils = find_program('desktop-file-validate', required: false)
if desktop_utils.found()
  test(
    'Validate desktop file',
    desktop_utils,
    args: [desktop_file],
  )
endif

appstream_file = configure_file(
  input: 'com.hanggrian.Discographee.metainfo.xml.in',
  output: app_id + '.metainfo.xml',
  configuration: data_conf,
  install: true,
  install_dir: join_paths(get_option('datadir'), 'metainfo'),
)

appstreamcli = find_program('appstreamcli', required: false)
if appstreamcli.found()
  test('Validate appstream file',
    appstreamcli,
    args: ['validate', '--no-net', '--explain', appstream_file],
    workdir: meson.current_build_dir(),
  )
endif

configure_file(
  input: 'com.hanggrian.Discographee.service.in',
  output: app_id + '.service',
  configuration: data_conf,
  install: true,
  install_dir: join_paths(get_option('datadir'), 'dbus-1', 'services'),
)

subdir('icons')

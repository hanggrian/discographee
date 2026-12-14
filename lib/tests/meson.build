test_core = executable(
  'test-core',
  files(
    'test-common.c',
    'test-core.c',
    'test-metadata.c',
    'test-musicbrainz.c',
  ),
  include_directories: core_inc,
  dependencies: [glib, jansson, threads],
  link_with: core,
  build_by_default: false,
)

test(
  'core-common',
  test_core,
  args: ['--run-prefix', '/common'],
  timeout: 60,
)
test(
  'core-metadata',
  test_core,
  args: ['--run-prefix', '/metadata'],
  timeout: 60,
)
test(
  'core-musicbrainz',
  test_core,
  args: ['--run-prefix', '/musicbrainz'],
  timeout: 60,
)

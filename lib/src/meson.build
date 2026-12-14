core_inc = include_directories('include')

core = library('discographee-core',
  files(
    'common.c',
    'metadata.cpp',
    'musicbrainz.c',
  ),
  include_directories: core_inc,
  dependencies: [taglib, libcurl, jansson, threads],
  install: true,
)

install_headers('include/discographee/core.h', subdir: 'discographee')

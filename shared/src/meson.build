project('discographee-core',
        ['c', 'cpp'],
          version: '0.1.0',
    meson_version: '>= 0.60.0',
  default_options: [ 'warning_level=2',
                     'c_std=c11',
                     'cpp_std=c++17',
                   ],
)

taglib = dependency('taglib')
libcurl = dependency('libcurl')
jansson = dependency('jansson')
threads = dependency('threads')

core = library('discographee-core',
  files(
    'common.c',
    'metadata.cpp',
    'musicbrainz.c',
  ),
  include_directories: include_directories('include'),
  dependencies: [taglib, libcurl, jansson, threads],
  install: true,
)

install_headers('include/discographee/core.h', subdir: 'discographee')

pkg = import('pkgconfig')
pkg.generate(
  core,
  name: 'discographee-core',
  description: 'Shared core library for Discographee',
  subdirs: 'discographee',
)

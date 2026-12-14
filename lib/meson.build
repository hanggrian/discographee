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

subdir('src')

tests = get_option('tests')
if not tests.disabled()
  glib = dependency('glib-2.0', required: tests.enabled())
  if glib.found()
    subdir('tests')
  endif
endif

pkg = import('pkgconfig')
pkg.generate(
  core,
  name: 'discographee-core',
  description: 'Shared core library for Discographee',
  subdirs: 'discographee',
)

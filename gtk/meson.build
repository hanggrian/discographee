project('discographee',
          version: '0.1.0',
    meson_version: '>= 0.59.0',
  default_options: [ 'warning_level=2',
                   ],
)

if get_option('devel')
  app_id = 'com.hanggrian.Discographee.Devel'
  bin_name = 'discographee-devel'
else
  app_id = 'com.hanggrian.Discographee'
  bin_name = 'discographee'
endif

subdir('data')
subdir('src')

meson.add_install_script('build-aux/meson/postinstall.py')

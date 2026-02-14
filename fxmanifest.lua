description 'Prop Placer (Mejorado) - Compatible con VORP Core y RSG Core'
author 'LekedogTV & Manus'

version '1.0.4'

fx_version "adamant"
games {"rdr3"}
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'

dependencies {
    'oxmysql'
}

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'client/cl_main.lua'
}

server_scripts {
    'server/sv_main.lua',
    'server/versionchecker.lua'
}

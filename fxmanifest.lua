fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rppanel_link'
author 'RP Panel'
description 'Liaison FiveM <-> RP Panel Core (site, panel admin, API) — 65 fonctionnalités'
version '1.2.0'

shared_scripts {
    'config.lua',
    'shared/features.lua',
}

server_scripts {
    'config.server.lua',
    'server/api.lua',
    'server/framework.lua',
    'server/main.lua',
    'server/rewards.lua',
    'server/connect.lua',
    'server/perf.lua',
    'server/sync.lua',
    'server/actions.lua',
    'server/logs.lua',
    'server/commands.lua',
    'server/admin.lua',
}

client_scripts {
    'client/main.lua',
    'client/admin.lua',
}

ui_page 'html/admin.html'

files {
    'html/admin.html',
    'html/admin.css',
    'html/admin.js',
}

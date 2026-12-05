fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rppanel_link'
author 'RP Panel'
description 'Liaison FiveM <-> RP Panel Core (site, panel admin, API) — 63 fonctionnalités'
version '1.1.0'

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
}

client_scripts {
    'client/main.lua',
}

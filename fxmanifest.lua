fx_version 'cerulean'
games { 'gta5', 'gta5enhanced' }
lua54 'yes'

name 'dps_gangwars'
author 'DPS'
description 'Gang presence: standing crews at fixed spots, spawned by the server so every player sees the same people.'
version '3.5.0'
license 'MIT'

shared_scripts {
    '@ox_lib/init.lua',
    '@dps_npc/shared/util.lua',
    '@dps_npc/shared/gangs.lua',
    'config.lua',
    'shared/lines.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    'server/fight.lua',
    'server/main.lua',
}

dependencies {
    '/onesync',
    'ox_lib',
    'dps_npc',
}

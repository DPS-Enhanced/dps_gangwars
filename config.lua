Config = {
    -- Ranges in metres, times in seconds
    SpawnRange = 120.0,
    DespawnRange = 200.0,
    DespawnAfter = 60,
    RespawnAfter = 600,

    Crews = {
        mob_little_italy = {
            gang = 'mob',
            label = 'Little Italy',
            centre = vector3(723.0, -737.0, 26.5),
            members = {
                -- Pizza shop tables
                { contact = true, name = 'Sal', role = 'Pizza shop owner', model = 's_m_y_chef_01', scenario = 'WORLD_HUMAN_STAND_IMPATIENT', coords = vector4(735.92, -695.80, 27.8, 180.0) },
                { contact = true, name = 'Frankie Numbers', role = 'Bookie', model = 'a_m_m_business_01', scenario = 'WORLD_HUMAN_STAND_MOBILE', coords = vector4(737.25, -696.77, 27.8, 108.0) },
                { contact = true, name = 'Paulie', role = 'Capo', model = 'u_m_m_vince', scenario = 'WORLD_HUMAN_SMOKING', coords = vector4(736.74, -698.33, 27.8, 36.0) },
                { role = 'soldier', model = 'u_m_y_proldriver_01', scenario = 'WORLD_HUMAN_HANG_OUT_STREET', weapon = 'WEAPON_PISTOL', coords = vector4(735.10, -698.33, 27.8, 324.0) },
                { role = 'soldier', model = 'u_m_y_abner', scenario = 'WORLD_HUMAN_GUARD_STAND', weapon = 'WEAPON_PISTOL', coords = vector4(734.59, -696.77, 27.8, 252.0) },

                -- Night club
                { contact = true, name = 'Vinnie', role = 'Club manager', model = 'u_m_m_aldinapoli', scenario = 'WORLD_HUMAN_STAND_IMPATIENT', coords = vector4(710.39, -693.34, 27.35, 180.0) },
                { role = 'doorman', model = 'u_m_y_babyd', scenario = 'WORLD_HUMAN_GUARD_STAND', weapon = 'WEAPON_PISTOL', coords = vector4(711.89, -693.34, 27.35, 180.0) },

                -- Point 1
                { role = 'soldier', model = 'u_m_y_caleb', scenario = 'WORLD_HUMAN_SMOKING', weapon = 'WEAPON_PISTOL', coords = vector4(698.38, -762.14, 25.5, 270.0) },
                { role = 'soldier', model = 'u_m_y_proldriver_01', scenario = 'WORLD_HUMAN_HANG_OUT_STREET', weapon = 'WEAPON_PISTOL', coords = vector4(699.58, -762.14, 25.5, 90.0) },

                -- Point 2
                { role = 'soldier', model = 'u_m_y_abner', scenario = 'WORLD_HUMAN_GUARD_STAND', weapon = 'WEAPON_PISTOL', coords = vector4(760.05, -752.71, 26.06, 270.0) },
                { role = 'soldier', model = 'u_m_y_babyd', scenario = 'WORLD_HUMAN_SMOKING', weapon = 'WEAPON_PISTOL', coords = vector4(761.25, -752.71, 26.06, 90.0) },

                -- Point 3
                { role = 'soldier', model = 'u_m_y_caleb', scenario = 'WORLD_HUMAN_STAND_MOBILE', weapon = 'WEAPON_PISTOL', coords = vector4(730.29, -780.94, 25.44, 0.0) },
            },
        },
    },
}

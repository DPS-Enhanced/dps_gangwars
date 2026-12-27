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
                { contact = true, name = 'Sal', role = 'Pizza shop owner', model = 's_m_y_chef_01', scenario = 'WORLD_HUMAN_STAND_IMPATIENT', coords = vector4(736.00, -696.65, 27.8, 270.0) },
                { contact = true, name = 'Frankie Numbers', role = 'Bookie', model = 'a_m_m_business_01', scenario = 'WORLD_HUMAN_STAND_MOBILE', coords = vector4(737.30, -696.65, 27.8, 90.0) },
                { contact = true, name = 'Paulie', role = 'Capo', model = 'u_m_m_vince', scenario = 'WORLD_HUMAN_SMOKING', coords = vector4(738.60, -696.60, 27.8, 90.0) },
                { role = 'soldier', model = 'g_m_m_armboss_01', scenario = 'WORLD_HUMAN_HANG_OUT_STREET', weapon = 'WEAPON_PISTOL', coords = vector4(734.40, -696.65, 27.8, 90.0) },
                { role = 'soldier', model = 'g_m_m_armgoon_01', scenario = 'WORLD_HUMAN_GUARD_STAND', weapon = 'WEAPON_PISTOL', coords = vector4(732.90, -696.65, 27.8, 270.0) },

                -- Night club
                { contact = true, name = 'Vinnie', role = 'Club manager', model = 'u_m_m_aldinapoli', scenario = 'WORLD_HUMAN_STAND_IMPATIENT', coords = vector4(710.39, -693.34, 27.35, 180.0) },
                { role = 'doorman', model = 's_m_y_doorman_01', scenario = 'WORLD_HUMAN_GUARD_STAND', weapon = 'WEAPON_PISTOL', coords = vector4(711.89, -693.34, 27.35, 180.0) },

                -- Point 1
                { role = 'soldier', model = 's_m_m_highsec_01', scenario = 'WORLD_HUMAN_SMOKING', weapon = 'WEAPON_PISTOL', coords = vector4(698.38, -762.14, 25.5, 270.0) },
                { role = 'soldier', model = 'u_m_y_proldriver_01', scenario = 'WORLD_HUMAN_HANG_OUT_STREET', weapon = 'WEAPON_PISTOL', coords = vector4(699.58, -762.14, 25.5, 90.0) },

                -- Point 2
                { role = 'soldier', model = 'ig_thornton', scenario = 'WORLD_HUMAN_GUARD_STAND', weapon = 'WEAPON_PISTOL', coords = vector4(760.05, -752.71, 26.06, 270.0) },
                { role = 'soldier', model = 'ig_tomcasino', scenario = 'WORLD_HUMAN_SMOKING', weapon = 'WEAPON_PISTOL', coords = vector4(761.25, -752.71, 26.06, 90.0) },

                -- Point 3
                { role = 'soldier', model = 's_m_m_highsec_02', scenario = 'WORLD_HUMAN_STAND_MOBILE', weapon = 'WEAPON_PISTOL', coords = vector4(730.29, -780.94, 25.44, 0.0) },
            },
        },
    },
}

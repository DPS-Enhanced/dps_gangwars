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
                { contact = true, person = 'sal', name = 'Sal', role = 'Pizza shop owner', model = 's_m_y_chef_01', does = 'mob', coords = vector4(740.00, -696.60, 27.77, 90.0), beat = { { vector4(740.00, -694.20, 27.66, 20.0), 9000 }, { vector4(735.00, -694.10, 27.65, 180.0), 22000 } }, stay = 40000 },
                { contact = true, person = 'frankie', name = 'Frankie Numbers', role = 'Bookie', model = 'a_m_m_business_01', does = 'talker', talk = 1, side = 1, coords = vector4(737.30, -696.65, 27.8, 270.0) },
                { contact = true, person = 'paulie', name = 'Paulie', role = 'Capo', model = 'u_m_m_vince', does = 'talker', talk = 1, side = 2, coords = vector4(738.60, -696.60, 27.8, 90.0) },
                { contact = true, person = 'aldo', name = 'Aldo', role = 'Boss', boss = true, model = 'g_m_m_armboss_01', does = 'talker', talk = 2, side = 1, coords = vector4(734.40, -696.65, 27.8, 90.0) },
                { person = 'rocco', name = 'Rocco', role = 'Capo', model = 'g_m_m_armgoon_01', does = 'talker', talk = 2, side = 2, weapon = 'WEAPON_PISTOL', coords = vector4(732.90, -696.65, 27.8, 270.0) },

                -- Night club
                { contact = true, person = 'vinnie', name = 'Vinnie', role = 'Club manager', model = 'u_m_m_aldinapoli', does = 'mob', coords = vector4(710.39, -693.34, 27.35, 0.0), beat = { { vector4(710.00, -691.60, 27.22, 0.0), 12000 }, { vector4(713.20, -691.40, 27.35, 180.0), 20000 } }, stay = 45000 },
                { role = 'doorman', model = 's_m_y_doorman_01', does = 'guard', weapon = 'WEAPON_PISTOL', coords = vector4(711.89, -693.34, 27.35, 0.0) },

                -- Lenny, in sight of the pizza shop but never at the tables
                { contact = true, person = 'lenny', name = 'Lenny', role = 'Fixer', model = 'g_m_m_armlieut_01', does = 'mob', coords = vector4(714.38, -730.88, 26.85, 0.0), beat = { { vector4(710.12, -730.88, 26.84, 0.0), 25000 } }, stay = 40000 },

                -- Point 1
                { role = 'soldier', model = 's_m_m_highsec_01', does = 'talker', talk = 3, side = 1, weapon = 'WEAPON_PISTOL', coords = vector4(698.38, -762.14, 25.5, 270.0) },
                { role = 'soldier', model = 'u_m_y_proldriver_01', does = 'talker', talk = 3, side = 2, weapon = 'WEAPON_PISTOL', coords = vector4(699.58, -762.14, 25.5, 90.0) },

                -- Point 2
                { role = 'soldier', model = 'ig_thornton', does = 'mob', weapon = 'WEAPON_PISTOL', coords = vector4(760.05, -752.71, 26.06, 270.0) },
                { role = 'soldier', model = 'ig_tomcasino', does = 'mob', weapon = 'WEAPON_PISTOL', coords = vector4(761.25, -752.71, 26.06, 270.0), beat = { { vector4(761.25, -745.50, 26.41, 270.0), 25000 } }, stay = 30000 },

                -- Point 3
                { role = 'soldier', model = 's_m_m_highsec_02', does = 'mob', weapon = 'WEAPON_PISTOL', coords = vector4(730.29, -780.94, 25.44, 180.0), beat = { { vector4(742.00, -781.50, 25.48, 180.0), 15000 }, { vector4(752.00, -781.50, 25.48, 90.0), 25000 } }, stay = 30000 },
            },
        },
    },
}

-- dps_gangwars, on a player's game: what a crew ped does.
--
-- The server spawns and removes every crew ped. Tasks only work on the game that controls a ped, so
-- that game puts it on its post, lets it live (dps_npc) and walks it along its beat. Where somebody
-- is on a beat follows from the server's clock, so it carries on when another game takes over.
-- The one thing sent to the server is that a soldier was hit. The server answers with who fights whom
-- (server/fight.lua).
--
-- The state value on a ped only says which config member it is. A player's game can write
-- state values on a ped it controls, so everything else is read from this game's own config,
-- and a ped whose model does not match that member is ignored.

---The state value the server puts on a crew ped: { crew, index }.
local STATE <const> = 'dps_gang'
---How often the crew peds this game controls are checked, in milliseconds.
local SWEEP <const> = 3000
---Further than this from every crew centre, in metres, there is nothing to check.
local REACH <const> = 500.0
---A ped further than this from its post, in metres, walks back.
local POST_RADIUS <const> = 1.5
---How long a ped gets to walk back before it is sent again, in milliseconds.
local WALK_TIME <const> = 20000
local WALK <const> = `SCRIPT_TASK_GO_STRAIGHT_TO_COORD`
---How fast a beat is walked, in metres a second, to plan with.
local PACE <const> = 1.25
---A soldier this close to a drawn gun, in metres, steps forward.
local ALERT <const> = 60.0
---The script task status of a task that is not running.
local NOT_RUNNING <const> = 7
local PLAYER <const> = `PLAYER`
local UNARMED <const> = `WEAPON_UNARMED`
---Relationship levels: a crew leaves players alone and stands with its own.
local NEUTRAL <const>, ALLY <const> = 3, 1
---Health of somebody with a name. It fills up again, so they can be hit but not killed.
local NAMED_HEALTH <const> = 2000

---@class GangPost
---@field gang string
---@field model integer
---@field does string a role from dps_npc
---@field talk integer? the pair this one talks with
---@field side integer?
---@field stops { at: vector4, from: integer, walk: integer }[]? the beat
---@field cycle integer? how long the whole beat takes, in milliseconds
---@field contact boolean never fights
---@field person string? somebody with a back story: can be hit, but not killed
---@field weapon integer?
---@field x number
---@field y number
---@field z number
---@field heading number

---@type table<string, integer> gang id -> relationship group
local groups = {}
---@type table<string, table<integer, GangPost|false>> crew key -> member index -> post, false when the member is unusable
local posts = {}
---The state value with a crew's fight: { on = { { index, player, mode, warning } } }
local FIGHT <const> = 'gangFight:'
---How often a fight is looked at, and how long a soldier gets before he is sent in again, in milliseconds.
local FIGHT_LOOK <const>, AGAIN <const> = 500, 3000

---@type table<integer, { at: any, living: boolean?, forward: boolean?, standing: boolean?, fight: string?, sentAt: integer? }> ped -> what this game has it doing
local applied = {}

---@param gang string
---@return integer group neutral to players both ways, so a crew only reacts when attacked
local function groupOf(gang)
    local group = groups[gang]
    if group then return group end

    local name = ('DPS_%s'):format(gang:upper())
    group = joaat(name)

    AddRelationshipGroup(name)
    SetRelationshipBetweenGroups(NEUTRAL, group, PLAYER)
    SetRelationshipBetweenGroups(NEUTRAL, PLAYER, group)
    SetRelationshipBetweenGroups(ALLY, group, group)

    groups[gang] = group
    return group
end

---@param crew table a crew from the config
---@param member any a member from the config
---@return GangPost|false
local function buildPost(crew, member)
    local gang = DpsNpc.GangId(crew.gang)
    if not gang or type(member) ~= 'table' or type(member.coords) ~= 'vector4' then return false end
    if type(member.model) ~= 'string' or type(member.does) ~= 'string' then return false end

    local stops, cycle
    if type(member.beat) == 'table' then
        -- out along the beat and back the same way
        local list = { { member.coords, member.stay } }
        for i = 1, #member.beat do list[#list + 1] = member.beat[i] end
        for i = #member.beat - 1, 1, -1 do list[#list + 1] = member.beat[i] end

        stops, cycle = {}, 0
        for i, stop in ipairs(list) do
            local before = list[i == 1 and #list or i - 1][1]
            local walk = math.floor(#(stop[1].xy - before.xy) / PACE * 1000) + 1500
            stops[i] = { at = stop[1], from = cycle, walk = walk }
            cycle += walk + stop[2]
        end
    end

    return {
        gang = gang,
        model = joaat(member.model),
        does = member.does,
        talk = member.talk,
        side = member.side,
        stops = stops,
        cycle = cycle,
        contact = member.contact == true,
        person = member.person,
        weapon = type(member.weapon) == 'string' and joaat(member.weapon) or nil,
        x = member.coords.x,
        y = member.coords.y,
        z = member.coords.z,
        heading = member.coords.w,
    }
end

---The post of a crew ped, from this game's config. The state value only picks the member.
---@param ped integer
---@param data any the state value
---@return GangPost? post nil when the ped is not that member
local function postOf(ped, data)
    if type(data) ~= 'table' or type(data.crew) ~= 'string' or math.type(data.index) ~= 'integer' then return nil end

    local crew = Config.Crews[data.crew]
    if not crew or type(crew.members) ~= 'table' or not crew.members[data.index] then return nil end

    local byIndex = posts[data.crew]
    if not byIndex then
        byIndex = {}
        posts[data.crew] = byIndex
    end

    local post = byIndex[data.index]
    if post == nil then
        post = buildPost(crew, crew.members[data.index])
        byIndex[data.index] = post
    end

    if not post or IsPedAPlayer(ped) or GetEntityModel(ped) ~= post.model then return nil end
    return post
end

---Once per ped, each time this game takes control of it.
---@param ped integer
---@param post GangPost
local function setUp(ped, post)
    SetPedRelationshipGroupHash(ped, groupOf(post.gang))
    SetPedFleeAttributes(ped, 0, false)
    SetPedDropsWeaponsWhenDead(ped, false)
    SetPedCanRagdollFromPlayerImpact(ped, false)

    if post.person then
        SetEntityMaxHealth(ped, NAMED_HEALTH)
        SetEntityHealth(ped, NAMED_HEALTH)
        SetPedSuffersCriticalHits(ped, false)
    end
    if post.contact then
        SetPedCanRagdoll(ped, false)
        SetBlockingOfNonTemporaryEvents(ped, true)
        return
    end

    SetPedCombatAttributes(ped, 46, true)
    -- Without a gun on him he can only use his fists. He gets it when it is time for one.
    RemoveAllPedWeapons(ped, true)
end

---@param ped integer
---@return boolean busy true while the ped must be left alone
local function busy(ped)
    return IsPedInCombat(ped, 0) or IsPedInMeleeCombat(ped) or IsPedFleeing(ped)
        or IsPedRagdoll(ped) or IsPedGettingUp(ped)
end

---Where a crew ped should be now.
---@param post GangPost
---@return vector4
local function placeOf(post)
    if not post.stops then return vec4(post.x, post.y, post.z, post.heading) end

    local into = GetNetworkTimeAccurate() % post.cycle
    local place = post.stops[1].at
    for _, stop in ipairs(post.stops) do
        if into >= stop.from then place = stop.at end
    end
    return place
end

---@param ped integer
---@param post GangPost
local function drawGun(ped, post)
    if post.weapon then GiveWeaponToPed(ped, post.weapon, 60, false, true) end
end

---Is a gun out close to this ped?
---@param ped integer
---@return table? alarm where
local function gunNear(ped)
    local alarm = GlobalState['streetAlarm:little_italy']
    return alarm and #(vec2(alarm.x, alarm.y) - GetEntityCoords(ped).xy) <= ALERT and alarm or nil
end

---A gun is out nearby: a soldier turns to it, takes a few steps forward and has a hand on the gun.
---Nobody shoots unless the crew is attacked.
---@param ped integer
---@param post GangPost
---@param how table
---@return boolean alert
local function stepForward(ped, post, how)
    local alarm = gunNear(ped)
    local at = GetEntityCoords(ped)

    if not alarm or post.contact then
        if how.forward then how.forward, how.living, how.at = nil, nil, nil end
        return false
    end

    if how.forward then return true end
    how.forward = true
    exports.dps_npc:Rest(ped)

    local way = vec2(alarm.x, alarm.y) - at.xy
    local far = #way
    way = far > 0.1 and way / far or vec2(0.0, 1.0)
    local heading = GetHeadingFromVector_2d(way.x, way.y)
    local to = at.xy + way * math.min(2.5, math.max(0.0, far - 4.0))
    local ray = StartExpensiveSynchronousShapeTestLosProbe(at.x, at.y, at.z - 0.4, to.x, to.y, at.z - 0.4, 1 + 16, ped, 7)
    local _, hit = GetShapeTestResult(ray)

    ClearPedTasks(ped)
    drawGun(ped, post)
    if hit == true or hit == 1 then
        TaskAchieveHeading(ped, heading, 2000)
    else
        TaskGoStraightToCoord(ped, to.x, to.y, at.z, 1.0, 6000, heading, 0.2)
    end
    return true
end

---Sets a ped on the floor and lets go of it. Until the floor there has loaded it is held still, so
---nobody sinks or falls.
---@param ped integer
---@param post GangPost
---@return boolean standing
local function stand(ped, post)
    local place, at = placeOf(post), GetEntityCoords(ped)
    local lost = at.z < place.z + 0.5 or at.z > place.z + 2.5
    local x, y = lost and place.x or at.x, lost and place.y or at.y
    local ray = StartExpensiveSynchronousShapeTestLosProbe(x, y, place.z + 1.2, x, y, place.z - 1.2, 1, ped, 7)
    local _, hit, floor = GetShapeTestResult(ray)

    if hit ~= true and hit ~= 1 then
        FreezeEntityPosition(ped, true)
        if lost then SetEntityCoordsNoOffset(ped, x, y, place.z + 1.0, false, false, false) end
        return false
    end
    if lost or math.abs(at.z - floor.z - 1.0) > 0.15 then
        SetEntityCoordsNoOffset(ped, x, y, floor.z + 1.0, false, false, false)
    end
    FreezeEntityPosition(ped, false)
    return true
end

---Puts a crew ped this game controls where it should be, and lets it live there.
---@param ped integer
---@param data any the state value
local function tend(ped, data)
    local post = postOf(ped, data)
    if not post or IsEntityDead(ped) then return end

    if not applied[ped] then
        setUp(ped, post)
        applied[ped] = {}
    end
    local how = applied[ped]

    -- fell through after all: set right again
    if how.standing and GetEntityCoords(ped).z < placeOf(post).z - 1.5 then how.standing, how.living = nil, nil end
    if not how.standing then
        how.standing = stand(ped, post)
        if not how.standing then return end
    end

    if post.person and GetEntityHealth(ped) < NAMED_HEALTH then
        SetEntityHealth(ped, NAMED_HEALTH)
        ClearPedBloodDamage(ped)
    end
    if how.fight then return end
    if busy(ped) then
        how.living = nil
        if not post.contact and GetSelectedPedWeapon(ped) == UNARMED and gunNear(ped) then drawGun(ped, post) end
        return
    end
    if stepForward(ped, post, how) then return end

    if not post.contact and GetSelectedPedWeapon(ped) ~= UNARMED then RemoveAllPedWeapons(ped, true) end

    local walking = GetScriptTaskStatus(ped, WALK) ~= NOT_RUNNING
    local at = GetEntityCoords(ped)

    local place = placeOf(post)

    if #(at.xy - place.xy) > POST_RADIUS then
        if not walking or how.at ~= place then
            if how.living then exports.dps_npc:Rest(ped) end
            how.at, how.living = place, nil
            ClearPedTasks(ped)
            TaskGoStraightToCoord(ped, place.x, place.y, place.z, 1.0, WALK_TIME, place.w, 0.25)
        end
        return
    end

    if walking or how.living then return end

    how.at = place
    if math.abs((GetEntityHeading(ped) - place.w + 180.0) % 360.0 - 180.0) > 20.0 and not how.turned then
        how.turned = true
        TaskAchieveHeading(ped, place.w, 1500)
        return
    end
    how.turned = nil
    how.living = exports.dps_npc:Live(ped, {
        role = post.does,
        seed = post.talk and 5000 + post.talk or (joaat(post.does) ~ post.model) & 0x7FFFFFFF,
        side = post.side,
    })
end

---This game no longer controls the ped: its new owner goes on with it.
---@param ped integer
local function letGo(ped)
    if applied[ped] and applied[ped].living then exports.dps_npc:Rest(ped) end
    applied[ped] = nil
end

---@return boolean near true when this player is close enough to a crew for its peds to be here
local function nearCrew()
    local me = GetEntityCoords(cache.ped)

    for _, crew in pairs(Config.Crews) do
        if #(me - crew.centre) <= REACH then return true end
    end

    return false
end

---Checks every crew ped in this game. Only a ped that carries the state value is looked at.
local function sweep()
    local peds = GetGamePool('CPed')

    for i = 1, #peds do
        local ped = peds[i]

        if NetworkGetEntityIsNetworked(ped) and not IsPedAPlayer(ped) then
            local data = Entity(ped).state[STATE]

            if data and NetworkHasControlOfEntity(ped) then
                tend(ped, data)
            elseif data then
                letGo(ped)
            end

            -- Every player near can talk to them, not only the one whose game moves the ped.
            local post = data and GetResourceState('dps_ainpcs') == 'started' and postOf(ped, data)
            if post and post.person then exports.dps_ainpcs:AttachExternalNPC(post.person, ped) end
        end
    end

    for ped in pairs(applied) do
        if not DoesEntityExist(ped) then applied[ped] = nil end
    end
end

---Sends a soldier at a player: with his fists, with his gun on them, or shooting.
---@param ped integer
---@param post GangPost
---@param how table
---@param who integer the player's server id
---@param mode string
local function goAt(ped, post, how, who, mode)
    local player = GetPlayerFromServerId(who)
    local target = player ~= -1 and GetPlayerPed(player) or 0
    if target == 0 then return end

    local now, mark = GetGameTimer(), ('%d:%s'):format(who, mode)
    if how.fight == mark and (mode == 'warn' or IsPedInCombat(ped, target) or now - how.sentAt < AGAIN) then return end

    if how.fight ~= mark then
        if how.living then exports.dps_npc:Rest(ped) end
        how.living, how.forward, how.at = nil, nil, nil
        FreezeEntityPosition(ped, false)
        -- while he warns them nothing else may set him off
        SetBlockingOfNonTemporaryEvents(ped, mode == 'warn')
        if mode == 'fists' then RemoveAllPedWeapons(ped, true) else drawGun(ped, post) end
        if mode == 'warn' then ClearPedTasks(ped) end
    end
    how.fight, how.sentAt = mark, now
    if mode == 'warn' then
        TaskAimGunAtEntity(ped, target, 9000, false)
    else
        TaskCombatPed(ped, target, 0, 16)
    end
end

---It is over: he lets go, puts the gun away and walks back. For a moment nothing sets him off again.
---@param ped integer
---@param how table
local function letItGo(ped, how)
    how.fight, how.living, how.at = nil, nil, nil
    SetBlockingOfNonTemporaryEvents(ped, true)
    ClearPedTasks(ped)
    RemoveAllPedWeapons(ped, true)
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    SetTimeout(5000, function()
        if not how.fight and applied[ped] == how and DoesEntityExist(ped) then SetBlockingOfNonTemporaryEvents(ped, false) end
    end)
end

---@type table<string, boolean> warnings this game has shown in the fight that is on
local shown = {}

---A soldier says the warning, over his head and out loud. The voice comes from the server. Every game near shows the same one.
---@param key string crew key
---@param on table[]
local function showWarning(key, on)
    for _, entry in ipairs(on) do
        local index, who, mode, line = entry[1], entry[2], entry[3], entry[4]
        local mark = ('%s:%d:%d'):format(key, who, line)
        if mode == 'warn' and WarningLines[line] and not shown[mark] then
            for _, ped in ipairs(GetGamePool('CPed')) do
                local data = NetworkGetEntityIsNetworked(ped) and not IsPedAPlayer(ped) and Entity(ped).state[STATE]
                if data and data.crew == key and data.index == index and postOf(ped, data) and not IsEntityDead(ped) then
                    shown[mark] = true
                    if GetResourceState('dps-voice') ~= 'started' then
                        PlayPedAmbientSpeechNative(ped, 'CHALLENGE_THREATEN', 'SPEECH_PARAMS_FORCE_SHOUTED')
                    end
                    if GetResourceState('dps_chat') == 'started' then
                        pcall(function()
                            exports.dps_chat:ShowBubble(ped, WarningLines[line].text, { tag = 'Soldier', kind = 'npc', duration = 5000 })
                        end)
                    end
                    break
                end
            end
        end
    end
end

---@param key string crew key
local function fightOn(key)
    local fight = GlobalState[FIGHT .. key]
    local on = {}
    for _, entry in ipairs(fight and fight.on or {}) do on[entry[1]] = entry end
    if fight then showWarning(key, fight.on) else shown = {} end

    for ped, how in pairs(applied) do
        local data = DoesEntityExist(ped) and not IsEntityDead(ped) and NetworkHasControlOfEntity(ped) and Entity(ped).state[STATE]
        local post = data and data.crew == key and postOf(ped, data)
        if post and not post.contact then
            if on[data.index] then
                goAt(ped, post, how, on[data.index][2], on[data.index][3])
            elseif how.fight or not fight and IsPedInCombat(ped, 0) then
                letItGo(ped, how)
            end
        end
    end
    return fight ~= nil
end

---@type table<string, boolean> crews this game is watching the fight of
local watching = {}

for key in pairs(Config.Crews) do
    AddStateBagChangeHandler(FIGHT .. key, 'global', function(_, _, value)
        if not value or watching[key] then return end
        watching[key] = true
        CreateThread(function()
            repeat Wait(FIGHT_LOOK) until not fightOn(key)
            watching[key] = nil
        end)
    end)
end

-- A soldier this game moves was hit by a player: the server hears it, and decides.
AddEventHandler('gameEventTriggered', function(event, data)
    if event ~= 'CEventNetworkEntityDamage' then return end
    local ped, foe = data[1], data[2]
    if not applied[ped] or not foe or foe < 1 or not IsEntityAPed(foe) or not IsPedAPlayer(foe) then return end
    local member = Entity(ped).state[STATE]
    if member and NetworkHasControlOfEntity(ped) then
        TriggerServerEvent('dps_gangwars:hit', member.crew, member.index, GetPlayerServerId(NetworkGetPlayerIndexFromPed(foe)))
    end
end)

AddStateBagChangeHandler(STATE, nil, function(bagName, _, value)
    local ped = GetEntityFromStateBagName(bagName)
    -- A ped that is not here yet is picked up by the sweep.
    if not ped or ped == 0 then return end

    letGo(ped)
    if value and NetworkHasControlOfEntity(ped) then tend(ped, value) end
end)

CreateThread(function()
    while true do
        if nearCrew() then
            sweep()
        elseif next(applied) then
            applied = {}
        end

        Wait(SWEEP)
    end
end)

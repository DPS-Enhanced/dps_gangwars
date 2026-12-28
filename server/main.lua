-- dps_gangwars, server side: the crews.
--
-- The server owns every crew ped. It spawns a crew when a player comes near, replaces a member
-- who died, and removes the crew when everyone has left. A player's game is never believed: the
-- state value on a ped is never read back, and the one net event is checked (server/fight.lua).

local RESOURCE <const> = GetCurrentResourceName()
---How often the crews are checked, in milliseconds.
local TICK <const> = 2000
---A ped at or under this health counts as dead.
local DEAD_HEALTH <const> = 101
---How long to wait for a new ped to exist: this many checks, this many milliseconds apart.
local CREATE_TRIES <const>, CREATE_WAIT <const> = 100, 50
---How long after giving up on a ped it is looked for once more and deleted, in milliseconds.
local LATE_CLEANUP <const> = 15000
---The state value that tells a player's game which config member a crew ped is.
local STATE <const> = 'dps_gang'
---Orphan mode: the ped stays until this resource deletes it.
local KEEP_ENTITY <const> = 2

---@class GangSlot
---@field ped integer?
---@field netId integer?
---@field goneAt integer? when the member was first found dead or missing, as os.time()
---@field seenAlive boolean? true once the ped has been read alive

---@class GangCrew
---@field gang string
---@field label string
---@field spawned boolean
---@field ticket integer? the budget ticket from dps_npc
---@field granted integer how many members the budget allowed
---@field lastSeen integer when a player was last within Config.DespawnRange, as os.time()
---@field refused boolean? true while the budget has no room, so it is said once
---@field slots table<integer, GangSlot> by member index

---@type table<string, GangCrew>
local crews = {}

---@param text string
local function say(text)
    print(('[%s] %s'):format(RESOURCE, text))
end

---@param member any
---@return boolean
local function memberOk(member)
    return type(member) == 'table' and type(member.coords) == 'vector4'
        and type(member.model) == 'string' and type(member.does) == 'string'
end

---@param config table
---@return string? reason why the crew cannot be used
local function crewFault(config)
    if not DpsNpc.GangId(config.gang) then return 'gang is not a known gang' end
    if type(config.centre) ~= 'vector3' then return 'centre must be a vector3' end
    if type(config.members) ~= 'table' or #config.members == 0 then return 'members is empty' end

    for index = 1, #config.members do
        if not memberOk(config.members[index]) then
            return ('member %d needs coords as a vector4, a model and what it does'):format(index)
        end
    end
end

---@return vector3[] coords where every player is
local function playerCoords()
    local list = {}

    for _, src in ipairs(GetPlayers()) do
        local ped = GetPlayerPed(src)
        if ped and ped ~= 0 then list[#list + 1] = GetEntityCoords(ped) end
    end

    return list
end

---@param centre vector3
---@param players vector3[]
---@return number distance to the closest player, math.huge with nobody on
local function nearest(centre, players)
    local best = math.huge

    for i = 1, #players do
        local distance = #(players[i] - centre)
        if distance < best then best = distance end
    end

    return best
end

---Is the handle still the ped this slot made? The game can hand a freed handle to another entity.
---@param slot GangSlot?
---@return boolean
local function isOurs(slot)
    if not slot or not slot.ped or not slot.netId then return false end
    if not DoesEntityExist(slot.ped) or GetEntityType(slot.ped) ~= 1 then return false end
    if IsPedAPlayer(slot.ped) then return false end
    if slot.model and GetEntityModel(slot.ped) & 0xFFFFFFFF ~= slot.model then return false end
    return NetworkGetEntityFromNetworkId(slot.netId) == slot.ped
end

---@param slot GangSlot?
---@return boolean down true when the member is dead or its ped is gone
local function down(slot)
    if not isOurs(slot) then return true end

    if GetEntityHealth(slot.ped) > DEAD_HEALTH then
        slot.seenAlive = true
        return false
    end

    -- A ped no game has taken yet can read as no health. It is dead only once it was seen alive.
    return slot.seenAlive == true
end

---Takes a member's ped off the registry and out of the game.
---@param slot GangSlot?
local function clear(slot)
    if not isOurs(slot) then return end

    pcall(function() exports.dps_npc:Remove(slot.netId) end)
    DeleteEntity(slot.ped)
    slot.ped, slot.netId = nil, nil
end

---@param member table
---@return integer? ped nil when it never came into existence
local function createPed(member)
    local at = member.coords
    -- `coords` is the floor; a ped is placed by the middle of its body, one metre up. It is held there
    -- until the game that controls it has the floor (client/main.lua).
    local ped = CreatePed(4, joaat(member.model), at.x, at.y, at.z + 1.0, at.w, true, true)
    if not ped or ped == 0 then return nil end

    for _ = 1, CREATE_TRIES do
        if DoesEntityExist(ped) then return ped end
        Wait(CREATE_WAIT)
    end

    if DoesEntityExist(ped) then return ped end

    -- A ped that turns up after all must not be left behind.
    SetTimeout(LATE_CLEANUP, function()
        if DoesEntityExist(ped) then DeleteEntity(ped) end
    end)

    return nil
end

---@param key string
---@param index integer
---@param why string
---@return GangSlot slot an empty one, tried again after Config.RespawnAfter
local function skipped(key, index, why)
    say(('%s: member %d skipped, %s'):format(key, index, why))
    return { goneAt = os.time() }
end

---Hands a member with a back story to dps_ainpcs, so players can talk to them.
---@param member table
---@param members table everybody in the same crew
local function giveVoice(member, members)
    if not member.person or GetResourceState('dps_ainpcs') ~= 'started' then return end
    -- the one they stand talking with, when that is somebody without a story: may say a line in between
    local buddy
    for _, other in ipairs(members) do
        if member.talk and other.talk == member.talk and other ~= member and not other.person then
            buddy = { model = other.model, coords = other.coords }
        end
    end
    if not exports.dps_ainpcs:RegisterExternalNPC({ id = member.person, homeLocation = member.coords, standsWith = buddy }) then
        say(('%s can not talk: dps_ainpcs refused'):format(member.person))
    end
end

---@param key string
---@param crew GangCrew
---@param index integer
---@return GangSlot
local function spawnMember(key, crew, index)
    local member = Config.Crews[key].members[index]
    local contact = member.contact == true

    local ped = createPed(member)
    if not ped then return skipped(key, index, ('the ped %s never came into existence'):format(member.model)) end

    FreezeEntityPosition(ped, true)
    if SetEntityOrphanMode then SetEntityOrphanMode(ped, KEEP_ENTITY) end

    -- Only a reference. A player's game reads the rest from its own config.
    Entity(ped).state:set(STATE, { crew = key, index = index }, true)

    local netId = NetworkGetNetworkIdFromEntity(ped)
    local called, ok, reason = pcall(function()
        return exports.dps_npc:Register(netId, {
            type = contact and 'contact' or 'gang_member',
            gang = crew.gang,
            lootable = not contact,
            friskable = not contact,
        })
    end)

    if not called or not ok then
        if DoesEntityExist(ped) then DeleteEntity(ped) end
        return skipped(key, index, ('dps_npc refused it: %s'):format(tostring(called and reason or ok)))
    end

    giveVoice(member, Config.Crews[key].members)

    local model = GetEntityModel(ped) & 0xFFFFFFFF
    return { ped = ped, netId = netId, model = model ~= 0 and model or nil }
end

---@param key string
---@param crew GangCrew
local function spawn(key, crew)
    local config = Config.Crews[key]
    local grant, reason = exports.dps_npc:BudgetRequest(key, config.centre, #config.members)

    if not grant or grant.granted < 1 then
        if not crew.refused then say(('%s: no ped budget, %s'):format(key, tostring(reason))) end
        crew.refused = true
        return
    end

    crew.refused = nil
    crew.spawned = true
    crew.ticket = grant.ticket
    crew.granted = grant.granted

    for index = 1, crew.granted do
        crew.slots[index] = spawnMember(key, crew, index)
    end

    lib.print.info(('%s: spawned, budget %d of %d'):format(key, crew.granted, #config.members))
end

---@param key string
---@param crew GangCrew
local function despawn(key, crew)
    if not crew.spawned then return end

    for _, slot in pairs(crew.slots) do clear(slot) end
    pcall(function() exports.dps_npc:BudgetRelease(crew.ticket) end)

    crew.spawned = false
    crew.ticket = nil
    crew.granted = 0
    crew.slots = {}

    lib.print.info(('%s: removed'):format(key))
end

---Replaces a member who has been dead or missing for Config.RespawnAfter.
---@param key string
---@param crew GangCrew
---@param now integer
local function tendMembers(key, crew, now)
    for index = 1, crew.granted do
        local slot = crew.slots[index] or {}
        crew.slots[index] = slot

        if not down(slot) then
            slot.goneAt = nil
        else
            slot.goneAt = slot.goneAt or now

            if now - slot.goneAt >= Config.RespawnAfter then
                clear(slot)
                crew.slots[index] = spawnMember(key, crew, index)
            end
        end
    end
end

local function tick()
    local players = playerCoords()
    local now = os.time()

    for key, crew in pairs(crews) do
        local distance = nearest(Config.Crews[key].centre, players)
        if distance <= Config.DespawnRange then crew.lastSeen = now end

        if not crew.spawned then
            if distance <= Config.SpawnRange then spawn(key, crew) end
        elseif now - crew.lastSeen >= Config.DespawnAfter then
            despawn(key, crew)
        elseif distance <= Config.DespawnRange then
            tendMembers(key, crew, now)
        end
    end
end

---@param key string
---@param crew GangCrew
---@return string line one crew, for staff
local function statusLine(key, crew)
    if not crew.spawned then return ('%s: not spawned'):format(crew.label) end

    local alive = 0
    for index = 1, crew.granted do
        if not down(crew.slots[index]) then alive += 1 end
    end

    return ('%s: spawned, %d of %d alive, budget %d of %d'):format(
        crew.label, alive, crew.granted, crew.granted, #Config.Crews[key].members)
end

lib.addCommand('gangstatus', {
    help = 'Shows each gang crew: whether it is spawned, how many are alive and the ped budget granted',
    restricted = 'group.admin',
}, function(source)
    local lines = {}
    for key, crew in pairs(crews) do lines[#lines + 1] = statusLine(key, crew) end
    if #lines == 0 then lines[1] = 'No crews' end

    for i = 1, #lines do say(lines[i]) end

    if not source or source == 0 then return end
    lib.notify(source, { title = 'Gang status', description = table.concat(lines, '\n'), type = 'inform' })
end)

AddEventHandler('entityRemoved', function(entity)
    for _, crew in pairs(crews) do
        for _, slot in pairs(crew.slots or {}) do
            if slot.ped == entity then
                slot.ped, slot.netId, slot.model = nil, nil, nil
                return
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= RESOURCE then return end

    for key, crew in pairs(crews) do despawn(key, crew) end
end)

CreateThread(function()
    FightsFor(crews, isOurs, down)
    local count, members = 0, 0

    for key, config in pairs(Config.Crews) do
        local fault = crewFault(config)

        if fault then
            say(('%s: left out, %s'):format(key, fault))
        else
            crews[key] = {
                gang = DpsNpc.GangId(config.gang),
                label = config.label or key,
                spawned = false,
                granted = 0,
                lastSeen = 0,
                slots = {},
            }
            count += 1
            members += #config.members
        end
    end

    say(('v%s ready: %d crews, %d members'):format(GetResourceMetadata(RESOURCE, 'version', 0), count, members))

    while true do
        local ok, err = pcall(tick)
        if not ok then lib.print.error(err) end

        Wait(TICK)
    end
end)

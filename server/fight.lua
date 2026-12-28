-- dps_gangwars, server side: fists first, then a warning, then guns.
--
-- A game that sees a soldier get hit says so. Everything about it is checked here, and the server
-- decides who fights whom and whether guns come out, so every player sees the same fight.

---The state value every game reads: GlobalState['gangFight:<crew>'] = { on = { { index, player, 'fists' | 'warn' | 'shoot', warning } } }
local STATE <const> = 'gangFight:'
local UNARMED <const> = joaat('WEAPON_UNARMED')
---A fist reaches this far, in metres. From further away it has to be a gun.
local FIST_REACH <const>, GUN_REACH <const> = 6.0, 150.0
---How many soldiers beat up one player, and from how far they come, in metres.
local FISTS <const>, FISTS_FROM <const> = 3, 25.0
---Hit the boss and everybody this close comes, in metres.
local BOSS_FROM <const> = 90.0
---When they shoot, everybody this close takes part.
local GUNS_FROM <const> = 60.0
---Got away: this far from every soldier who is after them.
local AWAY <const> = 80.0
---No hit for this long and it is over, in milliseconds.
local CALM <const> = 40000
---A soldier who lost this much health in one fight is losing it.
local LOSING <const> = 60
local LOOK <const> = 700

---How a crew deals with one player.
local FISTS_ONLY <const>, WARN <const>, SHOOT <const> = 'fists', 'warn', 'shoot'
---A warning lasts this long. A hit in the first moment of it was already on its way, in milliseconds.
local WARNING <const>, GRACE <const> = 6000, 1200
---Further back than this, in metres, the player took the warning.
local BACKED_OFF <const> = 15.0
---Whose voice in dps-voice says the warning, and how far it carries, in metres.
local VOICE <const>, HEARD <const> = 'Rocco Santoro', 20.0

---@class GangFoe
---@field last integer when they last hit somebody
---@field mode string
---@field boss boolean? they hit the boss: everybody comes, and nobody warns
---@field warnedAt integer?
---@field line integer? which warning they got
---@field said boolean? the warning was spoken

---@class GangFight
---@field foes table<integer, GangFoe> by player
---@field on table<integer, integer> member index -> the player they are after
---@field health table<integer, integer> member index -> health when they joined
---@field said string? what the games were told last

---@type table<string, GangFight>
local fights = {}
---@type table<integer, integer> player -> when their game last said something
local lastCall = {}

local crews, isOurs, down

---@param src integer
---@return integer? ped
local function pedOf(src)
    local ped = GetPlayerPed(src)
    return ped and ped ~= 0 and DoesEntityExist(ped) and ped or nil
end

---@param ped integer
---@return boolean
local function armed(ped)
    local weapon = GetSelectedPedWeapon(ped) & 0xFFFFFFFF
    return weapon ~= 0 and weapon ~= UNARMED & 0xFFFFFFFF
end

---@param src integer
---@return boolean
local function isDown(src)
    return Player(src).state.isDead == true
end

---@param key string
---@param fight GangFight?
local function tell(key, fight)
    if not fight then
        GlobalState[STATE .. key] = nil
        return
    end

    local on = {}
    for index, who in pairs(fight.on) do on[#on + 1] = { index, who, fight.foes[who].mode, fight.foes[who].line or 0 } end
    table.sort(on, function(a, b) return a[1] < b[1] end)
    local said = json.encode(on)
    if fight.said == said then return end
    fight.said = said
    GlobalState[STATE .. key] = { on = on }
end

---Gives every player in the fight their soldiers: the closest ones who are free.
---@param key string
---@param fight GangFight
local function pick(key, fight)
    local crew, members = crews[key], Config.Crews[key].members

    for who, foe in pairs(fight.foes) do
        local at, count, free = GetEntityCoords(pedOf(who)), 0, {}
        for index = 1, crew.granted do
            local slot = crew.slots[index]
            if fight.on[index] == who then
                count += 1
            elseif not fight.on[index] and not members[index].contact and not down(slot) then
                local far = #(GetEntityCoords(slot.ped) - at)
                if far <= (foe.boss and BOSS_FROM or foe.mode == SHOOT and GUNS_FROM or FISTS_FROM) then free[#free + 1] = { index, far } end
            end
        end
        table.sort(free, function(a, b) return a[2] < b[2] end)
        for i = 1, (foe.boss or foe.mode == SHOOT) and #free or math.min(#free, FISTS - count) do
            local index = free[i][1]
            fight.on[index] = who
            fight.health[index] = GetEntityHealth(crew.slots[index].ped)
        end
    end
end

---@param foe GangFoe
local function warn(foe)
    if foe.mode ~= FISTS_ONLY then return end
    if foe.boss then
        foe.mode = SHOOT
        return
    end
    foe.mode, foe.warnedAt, foe.line = WARN, GetGameTimer(), math.random(#WarningLines)
end

---Is it over with this player? A warning ends here too, one way or the other.
---@param crew GangCrew
---@param fight GangFight
---@param who integer
---@param foe GangFoe
---@return boolean over
local function over(crew, fight, who, foe)
    local ped, now = pedOf(who), GetGameTimer()
    if not ped or isDown(who) or now - foe.last > CALM then return true end

    local closest = math.huge
    for index, other in pairs(fight.on) do
        local slot = crew.slots[index]
        if other == who and isOurs(slot) then
            closest = math.min(closest, #(GetEntityCoords(slot.ped) - GetEntityCoords(ped)))
        end
    end
    -- nobody is after them yet
    if closest == math.huge then return false end
    if closest > AWAY then return true end

    if foe.mode == FISTS_ONLY then
        if armed(ped) then warn(foe) end
    elseif foe.mode == WARN then
        if closest > BACKED_OFF and not armed(ped) then return true end
        if now - foe.warnedAt >= WARNING then
            if not armed(ped) or closest > BACKED_OFF then return true end
            foe.mode = SHOOT
        end
    end
    return false
end

---@param key string
---@param fight GangFight
---@return boolean going false when it is over
local function look(key, fight)
    local crew = crews[key]
    if not crew.spawned then return false end

    for who, foe in pairs(fight.foes) do
        if over(crew, fight, who, foe) then fight.foes[who] = nil end
    end

    for index, who in pairs(fight.on) do
        local slot, foe = crew.slots[index], fight.foes[who]
        local gone = down(slot)
        if foe and (gone or fight.health[index] - GetEntityHealth(slot.ped) >= LOSING) then warn(foe) end
        if gone or not foe then fight.on[index] = nil end
    end

    if not next(fight.foes) then return false end
    pick(key, fight)
    return next(fight.on) ~= nil
end

---Says each new warning out loud, by the first soldier who is on that player: the same one who gets the words.
---@param key string
---@param fight GangFight
local function speak(key, fight)
    if GetResourceState('dps-voice') ~= 'started' then return end
    for index = 1, crews[key].granted do
        local who = fight.on[index]
        local foe = who and fight.foes[who]
        if foe and foe.mode == WARN and not foe.said then
            foe.said = true
            local slot = crews[key].slots[index]
            exports['dps-voice']:Say({
                npc = VOICE, text = WarningLines[foe.line].text, how = WarningLines[foe.line].how, keep = true, topic = 'warning', mood = 'angry',
                coords = GetEntityCoords(slot.ped), range = HEARD,
                ped = { model = GetEntityModel(slot.ped), look = who },
            })
        end
    end
end

---@param key string
local function run(key)
    CreateThread(function()
        while fights[key] do
            local fight = fights[key]
            local ok, going = pcall(look, key, fight)
            if not ok then lib.print.error(going) end
            if not ok or not going then
                fights[key] = nil
                tell(key, nil)
                return
            end
            tell(key, fight)
            speak(key, fight)
            Wait(LOOK)
        end
    end)
end

-- A game says a soldier it moves was hit by a player. The place, the soldier and the reach are checked.
RegisterNetEvent('dps_gangwars:hit', function(key, index, who)
    local src = source
    local crew = type(key) == 'string' and crews and crews[key]
    if not crew or not crew.spawned or math.type(index) ~= 'integer' or math.type(who) ~= 'integer' then return end

    local now = GetGameTimer()
    if lastCall[src] and now - lastCall[src] < 200 then return end
    lastCall[src] = now

    local slot, member = crew.slots[index], Config.Crews[key].members[index]
    if not member or not isOurs(slot) then return end

    local foe, teller = pedOf(who), pedOf(src)
    if not foe or not teller or isDown(who) then return end
    local at = GetEntityCoords(slot.ped)
    if #(GetEntityCoords(teller) - at) > 500.0 then return end
    if #(GetEntityCoords(foe) - at) > (armed(foe) and GUN_REACH or FIST_REACH) then return end

    local fight = fights[key]
    local known = fight and fight.foes[who]
    if not known then
        known = { mode = FISTS_ONLY }
        if fight then
            fight.foes[who] = known
        else
            fights[key] = { foes = { [who] = known }, on = {}, health = {} }
        end
    end
    known.last = now
    known.boss = known.boss or member.boss == true
    -- With a weapon there is no talking, and neither is there after a warning. A punch alone never gets here.
    if armed(foe) or known.mode == WARN and (known.boss or now - known.warnedAt > GRACE) then known.mode = SHOOT end
    if not fight then run(key) end
end)

AddEventHandler('playerDropped', function() lastCall[source] = nil end)

---@param list table<string, GangCrew>
---@param ours fun(slot: GangSlot?): boolean
---@param isGone fun(slot: GangSlot?): boolean
function FightsFor(list, ours, isGone)
    crews, isOurs, down = list, ours, isGone
    for key in pairs(Config.Crews) do GlobalState[STATE .. key] = nil end

    -- the warnings are recorded ahead, once
    SetTimeout(45000, function()
        if GetResourceState('dps-voice') ~= 'started' then return end
        local lines = {}
        for _, l in ipairs(WarningLines) do lines[#lines + 1] = { npc = VOICE, text = l.text, how = l.how, topic = 'warning', mood = 'angry' } end
        exports['dps-voice']:LibraryRecord(lines)
    end)
end

-- dps_gangwars, on a player's game: what a crew ped does.
--
-- The server spawns and removes every crew ped. Scenario and combat natives only work on the
-- game that controls a ped, so that game puts it on its post and keeps it there. Nothing here
-- is sent to the server.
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
---The script task status of a task that is not running.
local NOT_RUNNING <const> = 7
local PLAYER <const> = `PLAYER`
local UNARMED <const> = `WEAPON_UNARMED`
---Relationship levels: a crew leaves players alone and stands with its own.
local NEUTRAL <const>, ALLY <const> = 3, 1

---@class GangPost
---@field gang string
---@field model integer
---@field scenario string
---@field contact boolean
---@field weapon integer?
---@field x number
---@field y number
---@field z number
---@field heading number

---@type table<string, integer> gang id -> relationship group
local groups = {}
---@type table<string, table<integer, GangPost|false>> crew key -> member index -> post, false when the member is unusable
local posts = {}
---@type table<integer, boolean> ped -> set up on this game since it took control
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
    if type(member.model) ~= 'string' or type(member.scenario) ~= 'string' then return false end

    return {
        gang = gang,
        model = joaat(member.model),
        scenario = member.scenario,
        contact = member.contact == true,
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

    if post.contact then
        SetEntityInvincible(ped, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        return
    end

    SetPedCombatAttributes(ped, 46, true)

    if post.weapon then
        GiveWeaponToPed(ped, post.weapon, 60, true, false)
    end
end

---@param ped integer
---@return boolean busy true while the ped must be left alone
local function busy(ped)
    return IsPedInCombat(ped, 0) or IsPedInMeleeCombat(ped) or IsPedFleeing(ped)
        or IsPedRagdoll(ped) or IsPedGettingUp(ped)
end

---Puts a crew ped this game controls on its post: walks it back, then starts its scenario.
---@param ped integer
---@param data any the state value
local function tend(ped, data)
    local post = postOf(ped, data)
    if not post or IsEntityDead(ped) then return end

    if not applied[ped] then
        setUp(ped, post)
        applied[ped] = true
    end

    if busy(ped) then return end

    if GetSelectedPedWeapon(ped) ~= UNARMED then
        SetCurrentPedWeapon(ped, UNARMED, true)
    end

    local walking = GetScriptTaskStatus(ped, WALK) ~= NOT_RUNNING
    local at = GetEntityCoords(ped)

    if #(vec2(at.x, at.y) - vec2(post.x, post.y)) > POST_RADIUS then
        if not walking then
            TaskGoStraightToCoord(ped, post.x, post.y, post.z, 1.0, WALK_TIME, post.heading, 0.25)
        end
        return
    end

    if walking or IsPedUsingScenario(ped, post.scenario) then return end

    SetEntityHeading(ped, post.heading)
    TaskStartScenarioInPlace(ped, post.scenario, 0, true)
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
                applied[ped] = nil
            end
        end
    end

    for ped in pairs(applied) do
        if not DoesEntityExist(ped) then applied[ped] = nil end
    end
end

AddStateBagChangeHandler(STATE, nil, function(bagName, _, value)
    local ped = GetEntityFromStateBagName(bagName)
    -- A ped that is not here yet is picked up by the sweep.
    if not ped or ped == 0 then return end

    applied[ped] = nil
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

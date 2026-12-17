--[[
LimbusTarget - fixes bad auto-target picks in Limbus (Temenos / Apollyon).
Built for multiboxing; each character runs it on its own.

How it works
  The game's auto-target is done by the server: when your target dies and
  auto-target is on, the server sends packet 0x058 with the new target.
  This addon watches for that packet right after your target dies (so a
  manual /assist is never touched). If the new target is
    * a pet, or
    * 4 yalms or more away (setting: //lt range <n>),
  it switches to the nearest valid monster instead: alive, not a pet, and
  aggroed on your party - claimed by your party/alliance, or unclaimed but
  already fighting you (e.g. slept). Idle mobs are never pulled.
  If the pick was a pet and there is no valid monster to switch to, it
  disengages. A far non-pet pick with nothing better is left alone.
  Pets are never kept: whenever you're engaged on a pet (however it was
  selected) it moves you to another aggroed monster, or disengages.

Commands  (//lt or //limbustarget)
  //lt on | off      enable / disable (per character)
  //lt range <n>     distance that counts as "far" (default 4)
  //lt quiet         toggle the chat line shown when it switches
  //lt status        show settings and whether auto-target was seen
Settings are per character: data/<name>.xml
]]

_addon.name     = 'LimbusTarget'
_addon.author   = 'Draylo'
_addon.version  = '1.0.1'
_addon.commands = {'lt', 'limbustarget'}
require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)

local packets = require('packets')
local config  = require('config')
local res     = require('resources')

local defaults = {enabled = true, range = 4, quiet = false}
local settings = nil

local LIMBUS = {Temenos = true, Apollyon = true}

local engaged_target = nil      -- {id, index} of the mob we're fighting
local died_at = nil             -- os.clock() when that mob died
local autotarget_seen = false   -- server auto-target observed this session
local busy_until = 0

local function msg(t) if not (settings and settings.quiet) then windower.add_to_chat(207, '[LimbusTarget] ' .. t) end end

local function in_limbus()
    local info = windower.ffxi.get_info()
    local z = info and res.zones[info.zone]
    if not z then return false end
    for name in pairs(LIMBUS) do if z.en:find(name) then return true end end
    return false
end

local function yalms(mob) return mob and mob.distance and math.sqrt(mob.distance) or 999 end

-- every mob index that is somebody's pet
local function pet_indexes()
    local pets = {}
    for _, m in pairs(windower.ffxi.get_mob_array()) do
        if m.pet_index and m.pet_index ~= 0 then pets[m.pet_index] = true end
    end
    return pets
end

local function party_ids()
    local ids = {}
    for _, m in pairs(windower.ffxi.get_party() or {}) do
        if type(m) == 'table' and m.mob and m.mob.id then ids[m.mob.id] = true end
    end
    return ids
end

-- Monster pets aren't always linked to their owner, so also go by name:
-- "<Owner>'s Elemental", "...'s Wyvern", "...'s Avatar", etc.
local PET_WORDS = {'Elemental', 'Avatar', 'Wyvern', 'Automaton', 'Familiar', 'Luopan'}
local function pet_name(name)
    if not name then return false end
    if name:find("'s ") then return true end
    for _, w in ipairs(PET_WORDS) do
        if name:find(w .. '$') and name:find("'") then return true end
    end
    return false
end

local function is_pet(mob, pets)
    return mob and ((pets[mob.index] or false) or pet_name(mob.name))
end

-- monsters that have fought your party this zone (by id). Covers mobs that
-- are slept and so no longer show a claim.
local aggro = {}

local function valid_monster(m, pets, ids)
    if not (m and m.spawn_type == 16 and m.valid_target and (m.hpp or 0) > 0) then return false end
    if is_pet(m, pets) then return false end
    local claim = m.claim_id or 0
    if claim ~= 0 then return ids[claim] or false end     -- claimed: only if by your party
    -- unclaimed (e.g. slept): only if it is aggroed on your party
    return aggro[m.id] or m.status == 1
end

local function best_target(exclude_id, pets, ids)
    local best, best_d = nil, 999
    for _, m in pairs(windower.ffxi.get_mob_array()) do
        if m.id ~= exclude_id and valid_monster(m, pets, ids) then
            local d = yalms(m)
            if d < best_d and d < 30 then best, best_d = m, d end
        end
    end
    return best, best_d
end

local function send_action(mob, category)
    local p = packets.new('outgoing', 0x01A, {
        ['Target'] = mob.id, ['Target Index'] = mob.index, ['Category'] = category, ['Param'] = 0,
    })
    packets.inject(p)
end

local function disengage()
    local me = windower.ffxi.get_mob_by_target('me')
    local t = windower.ffxi.get_mob_by_target('t') or me
    if not t then return end
    send_action(t, 0x04)
end

-- the server picked a new target for us
local function check_pick(new_id, pet_only)
    if not (settings and settings.enabled) or not in_limbus() then return end
    local player = windower.ffxi.get_player()
    if not player or player.status ~= 1 then return end          -- only while engaged
    local pick = windower.ffxi.get_mob_by_id(new_id)
    if not pick then return end
    local pets, ids = pet_indexes(), party_ids()
    local pick_is_pet = is_pet(pick, pets)
    local far = (not pet_only) and yalms(pick) >= settings.range
    if not pick_is_pet and not far then return end                -- good pick, leave it

    local alt, d = best_target(pick.id, pets, ids)
    if alt and (pick_is_pet or d < yalms(pick)) then
        busy_until = os.clock() + 1.5
        send_action(alt, 0x0F)                                      -- switch target
        msg(('%s %s -> switched to %s (%.1f y)'):format(pick.name,
            pick_is_pet and '(pet)' or ('(%.1f y)'):format(yalms(pick)), alt.name, d))
    elseif pick_is_pet then
        busy_until = os.clock() + 1.5
        disengage()
        msg(pick.name .. ' is a pet and nothing else to fight -> disengaged')
    end
end

---------------------------------------------------------------- events
windower.register_event('incoming chunk', function(id, data)
    if id ~= 0x058 then return end
    local p = packets.parse('incoming', data)
    local me = windower.ffxi.get_player()
    if not (p and me) or p['Player'] ~= me.id then return end
    -- the death may not have been noticed yet: check the old target now
    if not died_at and engaged_target then
        local m = windower.ffxi.get_mob_by_id(engaged_target)
        if not m or (m.hpp or 0) == 0 or m.status == 2 or m.status == 3 then
            died_at = os.clock(); engaged_target = nil
        end
    end
    -- only right after our target died (so /assist is left alone)
    if died_at and os.clock() - died_at < 4 and os.clock() > busy_until then
        autotarget_seen = true
        died_at = nil
        local target = p['Target']
        coroutine.schedule(function() check_pick(target) end, 0.3)
    end
end)

-- note every monster that attacks or is attacked by your party/alliance
windower.register_event('action', function(act)
    if not in_limbus() then return end
    local ids = party_ids()
    local function monster(id)
        local m = windower.ffxi.get_mob_by_id(id)
        return m and m.spawn_type == 16
    end
    if ids[act.actor_id] then
        for _, t in pairs(act.targets or {}) do
            if t.id ~= act.actor_id and monster(t.id) then aggro[t.id] = true end
        end
    elseif monster(act.actor_id) then
        for _, t in pairs(act.targets or {}) do
            if ids[t.id] then aggro[act.actor_id] = true; break end
        end
    end
end)

windower.register_event('zone change', function() aggro = {}; engaged_target = nil; died_at = nil end)

-- remember what we're fighting and notice when it dies
local last_check = 0
local last_pet_check = 0
windower.register_event('prerender', function()
    local now = os.clock()
    if now - last_check < 0.1 then return end
    last_check = now
    if not (settings and settings.enabled) then return end
    local player = windower.ffxi.get_player()
    if not player or player.status ~= 1 then engaged_target = nil; return end
    local t = windower.ffxi.get_mob_by_target('t')
    if engaged_target then
        local m = windower.ffxi.get_mob_by_id(engaged_target)
        if not m or (m.hpp or 0) == 0 or m.status == 2 or m.status == 3 then
            died_at = now
            engaged_target = nil
        end
    end
    if t and t.spawn_type == 16 and (t.hpp or 0) > 0 then engaged_target = t.id end
    -- never stay on a pet: however it got selected, move off it (or disengage)
    if t and now - last_pet_check > 0.5 and now > busy_until and in_limbus() then
        last_pet_check = now
        if is_pet(t, pet_indexes()) then check_pick(t.id, true) end
    end
end)

---------------------------------------------------------------- per-character settings
local function init()
    local p = windower.ffxi.get_player()
    if not p then return end
    settings = config.load('data/' .. p.name:lower() .. '.xml', defaults)
end

windower.register_event('load', function() if windower.ffxi.get_info().logged_in then init() end end)
windower.register_event('login', function() coroutine.schedule(init, 2) end)

windower.register_event('addon command', function(cmd, arg)
    if require('updatecheck').command(cmd, arg) then return end
    if not settings then return end
    cmd = (cmd or 'status'):lower()
    if cmd == 'on' or cmd == 'off' then
        settings.enabled = (cmd == 'on')
    elseif cmd == 'range' and tonumber(arg) then
        settings.range = math.max(1, math.min(30, tonumber(arg)))
    elseif cmd == 'quiet' then
        settings.quiet = not settings.quiet
    elseif cmd ~= 'status' then
        windower.add_to_chat(207, '[LimbusTarget] //lt on | off | range <n> | quiet | status')
        return
    end
    config.save(settings)
    windower.add_to_chat(207, ('[LimbusTarget] %s, far = %s+ yalms, messages %s, in Limbus: %s, auto-target seen: %s'):format(
        settings.enabled and 'ON' or 'OFF', settings.range, settings.quiet and 'off' or 'on',
        in_limbus() and 'yes' or 'no', autotarget_seen and 'yes' or 'not yet'))
end)

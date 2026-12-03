--[[
LimbusTarget 2.0 - fast, smart auto-targeting for Limbus (Temenos / Apollyon).
Built for multiboxing; each character runs it on its own.

How it works
  It keeps its own list of every monster that has fought your party or
  alliance this zone (including ones that are slept or unclaimed). The
  instant your target's death message arrives it picks the next one from
  that list and switches you straight away - your target arrow moves
  immediately, without waiting for the game's auto-target. Pets
  (elementals, wyverns, "X's ..." etc.) and monsters claimed by other
  parties are never picked, and idle monsters are never pulled.
  If nothing valid is left it lets the game's auto-target try; if that
  picks a pet or something far away it corrects it (switch, or disengage
  when only pets remain). A manual /assist or target change is never touched.

Commands  (//lt or //limbustarget)
  //lt on | off        enable / disable (per character)
  //lt fast on | off   off = only correct the game's bad picks (the 1.0 behaviour)
  //lt prefer <near | lowhp | highhp | same>
                       how to choose: nearest (default), lowest or highest HP,
                       or same monster name as the one that died first
  //lt maxdist <n>     ignore monsters further than n yalms (default 20)
  //lt range <n>       a game auto-target pick this far counts as "far" (default 4)
  //lt anywhere        also work outside Limbus (toggle, default off)
  //lt quiet           toggle the chat line shown when it switches
  //lt status          settings, and how fast the last switch was
Settings are per character: data/<name>.xml

Faster switching (acting on the death message, injecting the target-lock
packet) is based on the approach of AutoTargetAssist by Toast (BSD 3-Clause).
]]

_addon.name     = 'LimbusTarget'
_addon.author   = 'Draylo'
_addon.version  = '2.0'
_addon.commands = {'lt', 'limbustarget'}

local packets = require('packets')
local config  = require('config')
local res     = require('resources')

local defaults = {enabled = true, range = 4, quiet = false, prefer = 'near', maxdist = 20, anywhere = false, fast = true}
local settings = nil

local LIMBUS = {Temenos = true, Apollyon = true}

local engaged_target = nil      -- {id, index} of the mob we're fighting
local died_at = nil             -- os.clock() when that mob died
local autotarget_seen = false   -- server auto-target observed this session
local busy_until = 0

local function msg(t) if not (settings and settings.quiet) then windower.add_to_chat(207, '[LimbusTarget] ' .. t) end end

local function in_limbus()
    if settings and settings.anywhere then return true end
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

local function best_target(exclude_id, pets, ids, dead_name)
    local maxd = settings and settings.maxdist or 20
    local prefer = settings and settings.prefer or 'near'
    local best, best_d, best_score = nil, 999, nil
    for _, m in pairs(windower.ffxi.get_mob_array()) do
        if m.id ~= exclude_id and valid_monster(m, pets, ids) then
            local d = yalms(m)
            if d <= maxd then
                -- lower score wins; distance breaks ties
                local score = d
                if prefer == 'lowhp' then score = m.hpp * 100 + d
                elseif prefer == 'highhp' then score = (100 - m.hpp) * 100 + d
                elseif prefer == 'same' and dead_name then score = (m.name == dead_name and 0 or 10000) + d end
                if not best_score or score < best_score then best, best_d, best_score = m, d, score end
            end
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

local chosen_id, chosen_at = nil, 0      -- what we just switched to (fast path)
local reasserted = false                  -- moved back once already for this kill
local warned_autotarget = false
local HOLD = 4                            -- seconds we hold our pick against the game's
local last_switch_ms = nil

local function switch_to(mob)
    local me = windower.ffxi.get_player()
    send_action(mob, 0x0F)                                          -- tell the server
    if me then                                                       -- move the arrow now
        packets.inject(packets.new('incoming', 0x058, {
            ['Player'] = me.id, ['Target'] = mob.id, ['Player Index'] = me.index,
        }))
    end
    chosen_id, chosen_at, reasserted = mob.id, os.clock(), false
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
        switch_to(alt)                                              -- switch target
        msg(('%s %s -> switched to %s (%.1f y)'):format(pick.name,
            pick_is_pet and '(pet)' or ('(%.1f y)'):format(yalms(pick)), alt.name, d))
    elseif pick_is_pet then
        busy_until = os.clock() + 1.5
        disengage()
        msg(pick.name .. ' is a pet and nothing else to fight -> disengaged')
    end
end

---------------------------------------------------------------- events
-- FAST PATH: our target's death message -> pick and switch immediately
local function on_target_died(dead)
    aggro[dead.id] = nil
    if not (settings and settings.enabled and settings.fast) or not in_limbus() then return false end
    local player = windower.ffxi.get_player()
    if not player or player.status ~= 1 then return false end
    local t0 = os.clock()
    local pets, ids = pet_indexes(), party_ids()
    local alt, d = best_target(dead.id, pets, ids, dead.name)
    if not alt then return false end                  -- nothing known: let auto-target try
    busy_until = os.clock() + 1.5
    switch_to(alt)
    last_switch_ms = math.floor((os.clock() - t0) * 1000 + 0.5)
    msg(('%s down -> %s (%.1f y)'):format(dead.name or 'Target', alt.name, d))
    return true
end

windower.register_event('incoming chunk', function(id, data, modified, injected)
    if id == 0x029 then
        local p = packets.parse('incoming', data)
        -- 6 = "defeats", 20 = "falls to the ground"
        if p and (p['Message'] == 6 or p['Message'] == 20) then
            if engaged_target and p['Target'] == engaged_target then
                local dead = windower.ffxi.get_mob_by_id(engaged_target) or {id = engaged_target}
                engaged_target = nil
                if on_target_died(dead) then died_at = nil else died_at = os.clock() end
            else
                aggro[p['Target']] = nil
            end
        end
        return
    end
    if id ~= 0x058 or injected then return end
    local p = packets.parse('incoming', data)
    local me = windower.ffxi.get_player()
    if not (p and me) or p['Player'] ~= me.id then return end
    -- We already switched. If the game's auto-target now picks something else,
    -- hide that from the client and move the server back to our pick - ONCE,
    -- so the two can never ping-pong (and Silmaril followers don't flicker).
    if chosen_id and os.clock() - chosen_at < HOLD then
        if p['Target'] == chosen_id then return end            -- our switch confirmed
        local ours = windower.ffxi.get_mob_by_id(chosen_id)
        if not reasserted and ours and (ours.hpp or 0) > 0 and ours.valid_target then
            reasserted = true
            send_action(ours, 0x0F)
            if not warned_autotarget then
                warned_autotarget = true
                windower.add_to_chat(207, '[LimbusTarget] Tip: the game\'s auto-target is also on. ' ..
                    'For the smoothest switching turn it off in-game, or use //lt fast off.')
            end
            return true
        end
        chosen_id = nil                                          -- give up holding; accept it
        return
    end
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

windower.register_event('zone change', function() aggro = {}; engaged_target = nil; died_at = nil; chosen_id = nil end)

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
    if not settings then return end
    cmd = (cmd or 'status'):lower()
    if cmd == 'on' or cmd == 'off' then
        settings.enabled = (cmd == 'on')
    elseif cmd == 'prefer' and arg and ({near=1, lowhp=1, highhp=1, same=1})[arg:lower()] then
        settings.prefer = arg:lower()
    elseif cmd == 'maxdist' and tonumber(arg) then
        settings.maxdist = math.max(3, math.min(50, tonumber(arg)))
    elseif cmd == 'fast' then
        if arg == 'on' then settings.fast = true elseif arg == 'off' then settings.fast = false
        else settings.fast = not settings.fast end
    elseif cmd == 'anywhere' then
        settings.anywhere = not settings.anywhere
    elseif cmd == 'range' and tonumber(arg) then
        settings.range = math.max(1, math.min(30, tonumber(arg)))
    elseif cmd == 'quiet' then
        settings.quiet = not settings.quiet
    elseif cmd ~= 'status' then
        windower.add_to_chat(207, '[LimbusTarget] //lt on | off | fast on|off | prefer <near|lowhp|highhp|same> | maxdist <n> | range <n> | anywhere | quiet | status')
        return
    end
    config.save(settings)
    windower.add_to_chat(207, ('[LimbusTarget] %s | fast %s | prefer %s | max %sy | far %s+y | %s | messages %s'):format(
        settings.enabled and 'ON' or 'OFF', settings.fast and 'on' or 'off (fix bad picks only)', settings.prefer, settings.maxdist, settings.range,
        settings.anywhere and 'works everywhere' or ('Limbus only' .. (in_limbus() and ' (here)' or '')),
        settings.quiet and 'off' or 'on'))
    windower.add_to_chat(207, ('[LimbusTarget] tracking %d monsters | last fast switch: %s'):format(
        (function() local n = 0; for _ in pairs(aggro) do n = n + 1 end; return n end)(),
        last_switch_ms and (last_switch_ms .. ' ms after the death message') or 'none yet'))
end)

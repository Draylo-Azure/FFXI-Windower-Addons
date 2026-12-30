-- AutoTargetPlus: Copyright (c) 2026, Draylo. All rights reserved.
-- Fast switching based on Auto Target Assist (ATA): Copyright (c) 2023, Toast. BSD 3-Clause too.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
--[[
AutoTargetPlus 3.7.3 - quick, sensible auto-targeting. Works everywhere.
It started out as LimbusTarget, so //lt still works.
Built for multiboxing; each character runs it on its own.

It works in one of two ways, and never mixes them:

  FAST  (//atp fast on, and the game's auto-target OFF: /autotarget off)
    The moment your target dies it switches you to the next monster that is
    fighting your party. Nothing else is choosing, so your target moves once.

  SMOOTH  (3.7, //atp fast on, the game's auto-target ON, and //atp smooth: off by default)
    The game keeps you fighting after a kill, because its auto-target is on; when
    your target dies this addon picks the next one, as FAST does. If the game picks
    a different one, your screen shows this addon's pick instead and the server is
    told the same, so you never drop out and your target moves once.
    Outside programs can get in its way: a multibox tool that makes your other
    characters assist may send them to the game's own pick instead of yours. If
    they wander off, leave SMOOTH off and use FAST.

  FIX   (any other time)
    The game's auto-target chooses. If it picked a pet, or something far away
    when a closer monster is fighting you, that one pick is corrected.

The game tells the client whether auto-target is on (packet 0x0B4, sent on
every zone and whenever you change it), so the addon knows which way to work.

Also (3.3), in both ways:
  RELOCK  If you were locked on and the lock drops right after a gear change or
          your character is redrawn (a weapon swap, GearSwap, a blink), it locks
          back on to the same monster.
  FIND    If you're engaged with no target (or the fight dropped because the
          target went away), it picks the next monster fighting your party.
          With the game's auto-target on it gives the game a moment first.
          After you disengage yourself it leaves you alone. Any /attack off
          (yours, or LimbusScout's //ls disengage) holds FIND back for 8 seconds.
          (3.4) If you drop out of the fight right after FAST switches, it puts
          you back in after 0.3 seconds, and asks once more if that got lost.
  LOG     (3.4) One line per FAST switch in data/switches_<name>.log: what the
          game answered, any drop, and when each party member engaged and swung.

  SPREAD  (3.5, //atp spread on) Everyone fights a different monster: each character
          skips the ones another party member is already on. If everything close is
          taken it joins the least crowded one. Turning it on or off in one window
          does it in all of them, and it is always off after a reload. It works
          with the game's auto-target on or off. It picks targets; it doesn't walk
          your characters over to them.
  HELPER  (3.5) The characters that follow the main one. While spread is off they do
          nothing at all, so they can assist without this addon interfering.
          Set by itself on the other characters the first time you use spread
          (never on one with fast on).

  ZONES   (3.6) Kinds of monster picked first in a zone, before nearest, lowest HP
          and so on. Odyssey (Sheol) starts with Agon first. If the game's
          auto-target picks something else while one is fighting you, that is
          corrected too. It never pulls anything new or leaves a fight halfway.
  WINDOW  (3.6) //atp opens the settings window (like Libra's): drag it anywhere,
          Ctrl + mouse wheel sizes it, Esc closes it.

  AVOID   (3.7.2) A monster you switch away from yourself is left alone for a minute,
          and one that uses Invincible or Perfect Dodge for 30 seconds: it is only
          picked if nothing else is fighting you.

Never picked: pets, monsters claimed by others, and monsters that aren't
fighting your party. Manual target changes and /assist are left alone, except
that in Limbus it never lets you stay on a pet.

Commands  (//atp or //autotargetplus)
  //atp                 the settings window
  //atp status          show the settings and which way it is working in chat
  //atp first <names>   pick these kinds first in this zone: //atp first Agon, Nostos
  //atp first clear     no zone rule here
  //atp theme <name> | next | prev    the window's theme (AddonManager's too)
  //atp on | off        enable / disable
  //atp fast on | off   FAST for this character (default off). Use it on one
                       character only: the one the others follow
  //atp smooth          SMOOTH with the game's auto-target on (toggle, default off)
  //atp at on | off         the game's own auto-target, this character
  //atp at all on | off     the same for every open character (uses the Send addon;
                       the others don't need AutoTargetPlus loaded)
  //atp at mules on | off   the same for everyone except this character
  //atp spread on | off   everyone on a different monster (all windows at once)
  //atp spreaddist <n>  how far to go for a free monster (default 8)
  //atp helper on | off   this character only acts while spread is on
  //atp prefer <near | lowhp | highhp | same>   how it chooses (default near)
  //atp maxdist <n>     ignore monsters further than n yalms (default 20)
  //atp range <n>       FIX: a pick this many yalms away is "far" (default 4)
  //atp anywhere        everywhere, or only in Limbus (toggle, default everywhere)
  //atp quiet           hide / show the chat line when it switches
  //atp relock          lock back on after a gear change (toggle, default on)
  //atp find            find a target when you have none (toggle, default on)
  //atp log             write the switch log (toggle, default off)
  //atp sync            copy prefer, maxdist, range, anywhere, quiet, relock, find,
                       zone rules, theme and sounds to your other characters
                       (not on/off, fast, log, helper or spreaddist)
Distances are to the edge of the monster, not its middle.
Settings are per character: data/<name>.xml

Switching on the death message is based on the approach of Auto Target Assist
(ATA) by Toast, BSD 3-Clause: https://github.com/toast-ffxi/FFXIAddons
]]

_addon.name     = 'AutoTargetPlus'
_addon.author   = 'Draylo (fast switching based on ATA by Toast)'
_addon.version  = '3.7.5'
_addon.commands = {'atp', 'autotargetplus', 'lt'}

pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off autotargetplus: Windower draws them)
LIFT = (function() local E = package.loaded.easel; return type(E) == 'table' and E.lift and E.lift() or nil end)()      -- (lifts a pop-up over the page, so it covers what's under it; nil when Windower draws)
local packets = require('packets')
local config  = require('config')
require('updatecheck')                          -- says when a newer version is out (//atp updates off: don't)
require('retire').setup({'LimbusTarget'})       -- offers to rename the LimbusTarget folder this replaces (//atp retire)
local res     = require('resources')

local defaults = {enabled = true, fast = false, range = 4, quiet = false, prefer = 'near', maxdist = 20, anywhere = true, relock = true, find = true, log = false, helper = false, spreaddist = 8,
    zones = '298=Agon', sound = true, smooth = false, win = {x = -1, y = -1, scale = 1, theme = 'vanadiel'}}
local PREFER = {near = true, lowhp = true, highhp = true, same = true}
local settings

local ASSIST, ENGAGE, SWITCH, DISENGAGE = 0x0C, 0x02, 0x0F, 0x04     -- action categories
local FORGET = 90                -- seconds an idle, unclaimed monster still counts as ours

local here = false               -- in a zone where the addon works
local limbus = false             -- in Temenos or Apollyon
local game_auto                  -- the game's auto-target: true, false, or nil (not known yet)
local stood_down = false         -- the game picked while FAST was on
local tipped = false
local engaged_target             -- id of the monster we're fighting
local died_at                    -- when it died, while waiting for the game's pick
local busy_until = 0
local ours                       -- FAST's latest switch: {id, at, name}
local own_sent = {}              -- (3.4.1) our own actions, until the game shows them to us: {category, id, at}
local other_request = -99        -- last time you (or another addon) changed target
local last_ms
local geared_at = -99            -- (3.3) last gear change or redraw of your character
local was_locked, locked_on      -- locked on last check, and to which monster
local relock_at = -99
local engaged_at = -99           -- last time you were engaged
local let_go_at = -99            -- last time you (or another addon, e.g. LimbusScout) disengaged
local HOLD = 8                   -- seconds FIND stays quiet after a disengage
local empty_since                -- engaged with no target since
local dropped_at                 -- (3.4) not engaged since, right after a FAST switch
local rescue                     -- (3.4) putting you back in: {id, at, tries}
local DROP_WAIT, RETRY = 0.3, 1.3

local spread = false             -- (3.5) everyone on a different monster; never saved, so a reload can't leave it on
local claims = {}                -- player id -> {target, since, at}: what the other windows say they're on
local hits = {}                  -- player id -> {target, at}: who we've seen swinging at what (players without the addon)
local my_pick                    -- our newest choice, until the game's arrow has caught up: {id, at}
local told, told_at = nil, -99   -- what we last told the other windows
local TURN = 0.12                -- seconds between characters choosing at the same moment

local function say(t) windower.add_to_chat(207, '[AutoTargetPlus] ' .. t) end
local function msg(t) if not (settings and settings.quiet) then say(t) end end

local rules, zone_id = {}, nil   -- (3.6) zone id -> kinds of monster picked first, in order
local function check_zone(id)
    id = id or (windower.ffxi.get_info() or {}).zone
    zone_id = id
    local z = id and res.zones[id]
    limbus = z and (z.en:find('Temenos') or z.en:find('Apollyon')) and true or false
    here = limbus or (settings and settings.anywhere) or false
end

local function active() return settings and settings.enabled and (spread or not settings.helper) end
local function fast_ready() return (settings.fast or spread) and game_auto == false and not stood_down end
-- (3.7) the game's auto-target is on (so you stay engaged), and its pick is replaced by ours
local function smooth_ready() return settings.fast and settings.smooth == true and game_auto == true and not spread end

---------------------------------------------------------------- monsters
local function yalms(m)
    if not (m and m.distance) then return 999 end
    return math.max(0, math.sqrt(m.distance) - (m.model_size or 0))
end

-- The defeat message can arrive before the monster's HP shows 0, so remember it.
local fallen_ids = {}
local function dead(m) return not m or (m.hpp or 0) == 0 or m.status == 2 or m.status == 3 or (fallen_ids[m.id] and os.clock() - fallen_ids[m.id] < 15) or false end

local party, players, party_at = {}, {}, -99       -- everyone; and only the real players (no trusts)
local function party_ids()
    local now = os.clock()
    if now - party_at < 1 then return party end
    party, players, party_at = {}, {}, now
    for _, m in pairs(windower.ffxi.get_party() or {}) do
        if type(m) == 'table' and m.mob and m.mob.id then
            party[m.mob.id] = true
            if not m.mob.is_npc then players[m.mob.id] = true end
        end
    end
    return party
end

-- Monster pets aren't always linked to their owner, so also go by name
-- ("<Owner>'s Elemental", "...'s Wyvern").
local function pet_name(name) return name and (name:find("'s ") or name:find('Luopan')) and true or false end

local function pet_indexes(mobs)
    local pets = {}
    for _, m in pairs(mobs) do
        if m.pet_index and m.pet_index ~= 0 then pets[m.pet_index] = true end
    end
    return pets
end

local function is_pet(m, pets) return pets[m.index] or pet_name(m.name) end

local aggro = {}                 -- monster id -> last time it fought your party
local avoid = {}                 -- (3.7.2) monster id -> until when it comes last: you left it, or it can't be hurt
local AVOID_LEFT, AVOID_TWOHOUR = 60, 30
local UNHITTABLE = {['Invincible'] = true, ['Perfect Dodge'] = true}

local function fighting_us(m, ids, now)
    local claim = m.claim_id or 0
    if claim ~= 0 then return ids[claim] end
    local seen = aggro[m.id]     -- unclaimed, e.g. slept
    return seen and (m.status == 1 or now - seen < FORGET)
end

---------------------------------------------------------------- spread (3.5)
-- how many other players are on this monster
local function crowd(id, now)
    local me, n = (windower.ffxi.get_player() or {}).id, 0
    party_ids()
    for pid in pairs(players) do
        if pid ~= me then
            local c, h = claims[pid], hits[pid]
            local on
            if c and now - c.at < 3 then on = c.target elseif h and now - h.at < 6 then on = h.target end
            if on == id then n = n + 1 end
        end
    end
    return n
end

-- Characters losing their target together choose one after the other, so each sees
-- what the last one took. Returns the seconds to wait (0 if nobody is ahead of us).
local function my_turn(now)
    if not spread then return 0 end
    local me, n = (windower.ffxi.get_player() or {}).id or 0, 0
    party_ids()
    for pid, c in pairs(claims) do
        if pid < me and players[pid] and now - c.at < 3 then
            local m = c.target ~= 0 and windower.ffxi.get_mob_by_id(c.target)
            if now - c.since < 1 or (m and dead(m)) then n = n + 1 end
        end
    end
    return n * TURN
end

local function tell(id, now)
    if not spread or (told == id and now - told_at < 1) then return end
    local me = windower.ffxi.get_player()
    if not me then return end
    told, told_at = id, now
    windower.send_ipc_message(('atpspread|on|%d|%d'):format(me.id, id))
end

local function picked(m)
    if not spread then return end
    my_pick = {id = m.id, at = os.clock()}
    tell(m.id, my_pick.at)
end

local function set_spread(on)
    spread, claims, hits, my_pick, told, told_at = on, {}, {}, nil, nil, -99
end

---------------------------------------------------------------- zone rules (3.6)
-- Saved as text, "298=Agon;37=Pixie,Orc", and read as text only: nothing in it can run.
local ZONE_LABEL = {[298] = 'Odyssey (Sheol)', [279] = 'Odyssey (Gaol)'}
local function clean_name(s)
    s = tostring(s or ''):gsub('[;,=|%c]', ''):match('^%s*(.-)%s*$')
    return s:sub(1, 24)
end
local function read_rules(s)
    rules = {}
    for piece in tostring(s or ''):gmatch('[^;]+') do
        local id, names = piece:match('^%s*(%d+)%s*=(.*)$')
        if id then
            local t = {}
            for n in names:gmatch('[^,]+') do n = clean_name(n); if n ~= '' and #t < 8 then t[#t + 1] = n end end
            if #t > 0 then rules[tonumber(id)] = t end
        end
    end
end
local function write_rules()
    local ids, out = {}, {}
    for id, t in pairs(rules) do if #t > 0 then ids[#ids + 1] = id end end
    table.sort(ids)
    for _, id in ipairs(ids) do out[#out + 1] = id .. '=' .. table.concat(rules[id], ',') end
    settings.zones = table.concat(out, ';')
end
local function zone_label(id)
    return id and (ZONE_LABEL[id] or res.zones[id] and res.zones[id].en) or 'Unknown'
end
-- 0 for the first kind in this zone's rule, 1 for the second..., and the number of kinds for the rest
local function rank(m)
    local r = rules[zone_id]
    if not r or not m or not m.name then return 0 end
    local n = m.name:lower()
    for i, k in ipairs(r) do if n:find(k:lower(), 1, true) then return i - 1 end end
    return #r
end

local function best_target(exclude_id, dead_name)
    local mobs, ids, now = windower.ffxi.get_mob_array(), party_ids(), os.clock()
    local pets = pet_indexes(mobs)
    local best, best_d, best_score
    for _, m in pairs(mobs) do
        if m.id ~= exclude_id and m.spawn_type == 16 and m.valid_target and not dead(m)
           and fighting_us(m, ids, now) and not is_pet(m, pets) then
            local d = yalms(m)
            if d <= settings.maxdist then
                local score = d                                  -- lowest wins, distance breaks ties
                if avoid[m.id] and avoid[m.id] > now then score = score + 1e8 end     -- (3.7.2) last resort
                if settings.prefer == 'lowhp' then score = m.hpp * 100 + d
                elseif settings.prefer == 'highhp' then score = (100 - m.hpp) * 100 + d
                elseif settings.prefer == 'same' and m.name ~= dead_name then score = 10000 + d end
                score = score + rank(m) * 1e5                    -- (3.6) the zone's rule first
                if spread then                                   -- free and close first, then the least crowded close one
                    score = score + (d <= settings.spreaddist and crowd(m.id, now) * 1e6 or 1e7)
                end
                if not best_score or score < best_score then best, best_d, best_score = m, d, score end
            end
        end
    end
    return best, best_d
end

---------------------------------------------------------------- acting
local function send_action(m, category)
    own_sent[#own_sent + 1] = {category, m.id, os.clock()}
    packets.inject(packets.new('outgoing', 0x01A, {
        ['Target'] = m.id, ['Target Index'] = m.index, ['Category'] = category, ['Param'] = 0,
    }))
end

-- Windower shows us our own injected action a frame or more later, so a flag set
-- while injecting can't recognise it (up to 3.4.0 it was taken for your choice).
local function is_own(category, id)
    local now, found = os.clock(), false
    for i = #own_sent, 1, -1 do
        local o = own_sent[i]
        if now - o[3] > 3 then table.remove(own_sent, i)
        elseif not found and o[1] == category and o[2] == id then table.remove(own_sent, i); found = true end
    end
    return found
end

local function engaged()
    local p = windower.ffxi.get_player()
    return p and p.status == 1 and p
end

-- FAST: our target just died
local trace, trace_start, mark    -- (3.4) the switch log, further down
local function pick_next(id, how, asked)
    if not (here and active() and (fast_ready() or smooth_ready())) then return end
    local me = engaged()
    if not me or os.clock() - other_request < 0.5 or other_request > asked then return end    -- you've just picked one yourself
    local t0 = os.clock()
    local old = windower.ffxi.get_mob_by_id(id)
    local m, d = best_target(id, old and old.name)
    if not m then return end
    send_action(m, SWITCH)                                           -- tell the server
    picked(m)                                                        -- and the other windows
    packets.inject(packets.new('incoming', 0x058, {                  -- move the arrow now
        ['Player'] = me.id, ['Target'] = m.id, ['Player Index'] = me.index,
    }))
    last_ms = (os.clock() - t0) * 1000
    local mine = {id = m.id, at = t0, name = m.name}
    ours, died_at, busy_until = mine, nil, t0 + 1.5
    dropped_at, rescue = nil, nil
    msg(('%s down -> %s (%.1f y)'):format(old and old.name or 'Target', m.name, d))
    trace_start(('%s -> %s [%d] (%.1f y, noticed by %s)'):format(old and old.name or 'Target', m.name, m.index or 0, d, how or '?'), m.id)
    if trace then trace.old_id = id end
end

local function on_death(id, how)
    aggro[id] = nil
    engaged_target, died_at = nil, os.clock()
    local wait, now = my_turn(died_at), died_at
    if wait > 0 and here and active() and (fast_ready() or smooth_ready()) then
        busy_until = now + wait + 0.05                               -- FIND waits for it too
        coroutine.schedule(function() if settings then pick_next(id, how, now) end end, wait)
    else
        pick_next(id, how, now)
    end
end

-- FIX: the game picked this one for us (or we ended up on a pet)
local function check_pick(id, pet_only)
    if not (here and active() and engaged()) then return end
    local pick = windower.ffxi.get_mob_by_id(id)
    if dead(pick) then return end
    local pet = is_pet(pick, pet_indexes(windower.ffxi.get_mob_array()))
    local far = yalms(pick)
    local now = os.clock()
    local others = spread and not pet_only and crowd(pick.id, now) or 0
    if not pet and not pet_only and others == 0 then                -- (3.6) the zone's rule: one of its kinds is fighting you
        local was = rank(pick)
        if was > 0 then
            local m, d = best_target(pick.id)
            if m and rank(m) < was then
                busy_until = now + 1.5
                send_action(m, SWITCH); picked(m)
                msg(('%s -> %s (%s first, %.1f y)'):format(pick.name, m.name, rules[zone_id][rank(m) + 1] or '?', d))
                return
            end
        end
    end
    if not pet and others == 0 and (pet_only or far < settings.range) then return end     -- good pick
    local m, d = best_target(pick.id)
    if m and not pet and others > 0 and d <= settings.spreaddist and crowd(m.id, now) < others then
        busy_until = now + 1.5
        send_action(m, SWITCH); picked(m)
        msg(('%s is taken -> %s (%.1f y)'):format(pick.name, m.name, d))
    elseif not pet and far < settings.range then return              -- everything close is taken: stay
    elseif m and (pet or d < far) then
        busy_until = os.clock() + 1.5
        send_action(m, SWITCH); picked(m)
        msg(('%s %s -> %s (%.1f y)'):format(pick.name, pet and '(pet)' or ('(%.1f y)'):format(far), m.name, d))
    elseif pet then
        busy_until = os.clock() + 1.5
        send_action(pick, DISENGAGE)
        msg(pick.name .. ' is a pet and nothing else is fighting you -> disengaged')
    end
end

---------------------------------------------------------------- the switch log (3.4)
-- Only watches and writes; it never acts. One line per switch, written when the
-- next switch starts or after 15 seconds.
local LOG_MAX = 300 * 1024       -- bytes; then it starts again (the last one is kept as .old)

local function log_path()
    local p = windower.ffxi.get_player()
    return p and windower.addon_path .. 'data/switches_' .. p.name:lower() .. '.log'
end

function mark(what)
    if trace and #trace.marks < 40 then trace.marks[#trace.marks + 1] = ('%s +%.2f'):format(what, os.clock() - trace.at) end
end

local function trace_end()
    local t = trace
    trace = nil
    if not t then return end
    local path = log_path()
    if not path then return end
    local out = {}
    for _, m in ipairs(t.mates) do
        out[#out + 1] = ('%s %s%s, swing %s'):format(m.name, m.start and 'engaged at switch' or 'idle at switch',
            m.changes, (m.swing and ('+%.1f'):format(m.swing) or 'NONE') .. (m.other and (', swing elsewhere +%.1f [%s]'):format(m.other, tostring(m.other_index)) or ''))
    end
    local old = io.open(path, 'r')
    if old then
        local size = old:seek('end'); old:close()
        if size and size > LOG_MAX then os.remove(path .. '.old'); os.rename(path, path .. '.old') end
    end
    local f = io.open(path, 'a')
    if not f then return end
    f:write(('%s %s | %s | lasted %.1f | %s\n'):format(t.clock, t.what, #t.marks > 0 and table.concat(t.marks, ', ') or '-',
        os.clock() - t.at, table.concat(out, ' | ')))
    f:close()
end

function trace_start(what, id)
    trace_end()
    if not settings.log then return end
    trace = {at = os.clock(), clock = os.date('%Y-%m-%d %H:%M:%S'), what = what, id = id, marks = {}, mates = {}, by_id = {}, status = 1}
    local party_now = windower.ffxi.get_party() or {}
    for i = 0, 5 do
        local m = party_now['p' .. i]
        if type(m) == 'table' and m.mob and m.mob.id then
            local e = {name = m.name, id = m.mob.id, start = m.mob.status == 1, status = m.mob.status, changes = ''}
            trace.mates[#trace.mates + 1], trace.by_id[e.id] = e, e
        end
    end
end

local function trace_tick(now)
    if not trace then return end
    if now - trace.at > 15 then trace_end(); return end
    local p = windower.ffxi.get_player()
    if p and p.status ~= trace.status then trace.status = p.status; mark(p.status == 1 and 'ENGAGED' or 'DROPPED (status ' .. tostring(p.status) .. ')') end
    local t = windower.ffxi.get_mob_by_target('t')
    local ti = t and t.index or 0
    if ti ~= trace.target then trace.target = ti; mark(ti == 0 and 'no target' or ('target [%d]'):format(ti)) end
    local bi = p and p.target_index or 0                              -- (3.7.3) what the assisting addons read
    if bi ~= trace.battle then trace.battle = bi; mark(('battle target [%d]'):format(bi)) end
    for _, e in ipairs(trace.mates) do
        local m = windower.ffxi.get_mob_by_id(e.id)
        if m and m.status ~= e.status then
            if #e.changes < 120 and (m.status == 1 or e.status == 1) then
                e.changes = e.changes .. (m.status == 1 and ', in +%.1f' or ', out +%.1f'):format(now - trace.at)
            end
            e.status = m.status
        end
    end
end

---------------------------------------------------------------- what the game tells us
local function read_config(data)
    if not data or #data < 6 then return end
    local was = game_auto
    game_auto = math.floor(data:byte(6) / 64) % 2 == 0               -- the bit means "auto-target is off"
    if was ~= game_auto then stood_down, tipped = false, false end
end

local function tip()
    if tipped or not (here and active() and settings.fast and game_auto) or smooth_ready() then return end
    tipped = true
    say("The game's auto-target is on, so I'm only fixing its bad picks. For fast switching type /autotarget off")
end

-- (3.7) SMOOTH: show our pick in place of the game's, and tell the server once more
-- (3.7.1) the game sends its pick again a moment later: that is replaced too, so it never shows, but the server is only told twice
local function replace_pick(p, m, again, quiet)
    p['Target'] = m.id
    if p['Target Index'] ~= nil then p['Target Index'] = m.index end
    mark(again and 'game picked another again, replaced' or 'game picked another, replaced')
    if not quiet and (not again or again < 2) then send_action(m, SWITCH) end      -- (the message alone needs no new request)
    return packets.build(p)
end

-- p: the game's target packet (0x058), or (3.7.3, msg_only) its "Auto-targeting the ..." message, which sets your
-- battle target too: other addons (the one making the others assist) read that one, so it must name our pick as well
local function target_message(p, msg_only)
    local me = windower.ffxi.get_player()
    if not me or (p['Player'] or p['Actor']) ~= me.id then return end
    local now, target = os.clock(), p['Target']
    if ours and now - ours.at < 3 and other_request < ours.at then
        if target ~= ours.id and smooth_ready() and now - ours.at < 2.5 then
            local m = windower.ffxi.get_mob_by_id(ours.id)
            if m and not dead(m) then
                local again = ours.replaced
                if not msg_only then ours.replaced = (ours.replaced or 0) + 1 end
                return replace_pick(p, m, again, msg_only)
            end
        end
        mark(target == ours.id and 'server agreed' or 'server moved the target to ' .. tostring(target))
        return
    end
    -- SMOOTH: the game's pick came before we saw the death: choose now, and show ours instead
    if smooth_ready() and engaged() and engaged_target and target ~= engaged_target and other_request < now - 3 then
        local old = windower.ffxi.get_mob_by_id(engaged_target)
        if dead(old) then                                            -- (only once it has really died: a target you changed yourself stays yours)
            local m, d = best_target(engaged_target, old and old.name)
            if m then
                fallen_ids[engaged_target] = fallen_ids[engaged_target] or now
                aggro[engaged_target], engaged_target, died_at = nil, m.id, nil
                ours, busy_until, dropped_at, rescue = {id = m.id, at = now, name = m.name, replaced = m.id ~= target and 1 or nil}, now + 1.5, nil, nil
                picked(m)
                msg(('%s down -> %s (%.1f y)'):format(old and old.name or 'Target', m.name, d))
                trace_start(('%s -> %s [%d] (%.1f y, noticed by game pick)'):format(old and old.name or 'Target', m.name, m.index or 0, d), m.id)
                if trace then trace.old_id = old and old.id end
                if m.id ~= target then return replace_pick(p, m) end
                mark('game picked the same')
                return
            end
        end
    end
    if msg_only then return end
    -- FIX: only right after our target died, and only if you didn't ask for it
    if not died_at and engaged_target and dead(windower.ffxi.get_mob_by_id(engaged_target)) then
        died_at, engaged_target = now, nil
    end
    if died_at and now - died_at < 4 and other_request < died_at and now > busy_until then
        died_at = nil
        coroutine.schedule(function() check_pick(target) end, 
            spread and 0.25 + my_turn(now) or windower.ffxi.get_mob_by_id(target) and 0.05 or 0.3)
    end
end

windower.register_event('incoming chunk', function(id, data, modified, injected)
    if id == 0x0B4 then read_config(data); tip(); return end
    if id == 0x050 or id == 0x051 then geared_at = os.clock(); return end           -- gear went on, you were redrawn (also by DressUpPlus)
    if injected or not (here and settings) then return end
    if id == 0x029 then
        local p = packets.parse('incoming', data)
        if p['Message'] == 6 or p['Message'] == 20 then              -- "defeats", "falls to the ground"
            fallen_ids[p['Target']] = os.clock()
            if p['Target'] == engaged_target then on_death(engaged_target, 'message') else aggro[p['Target']] = nil end
            if trace and p['Target'] == trace.old_id then mark('defeat message') end
        elseif p['Message'] == 234 and settings.fast and game_auto then   -- (3.7.3) "Auto-targeting the ..."
            mark('game auto-target message [' .. tostring(p['Target Index']) .. ']')
            return target_message(p, true)
        end
    elseif id == 0x058 then
        return target_message(packets.parse('incoming', data))
    end
end)

windower.register_event('outgoing chunk', function(id, data)
    if id == 0x050 or id == 0x051 then geared_at = os.clock(); return end          -- equip, equip set
    if id ~= 0x01A or not here then return end
    local p = packets.parse('outgoing', data)
    local c = p['Category']
    if is_own(c, p['Target']) then return end
    if c == SWITCH or c == ASSIST or c == ENGAGE then
        other_request = os.clock()
        -- (3.7.2) you moved off the monster you were fighting: leave it alone for a while
        if c == SWITCH and engaged_target and p['Target'] ~= engaged_target and not dead(windower.ffxi.get_mob_by_id(engaged_target)) then
            avoid[engaged_target] = os.clock() + AVOID_LEFT
        end
    end
    if c == DISENGAGE then let_go_at = os.clock(); mark('disengage sent') end
    if c == SWITCH or c == ASSIST or c == ENGAGE then mark('other target request ' .. tostring(c)) end
end)

-- note every monster that attacks, or is attacked by, your party or alliance
windower.register_event('action', function(act)
    if not here then return end
    local ids, now = party_ids(), os.clock()
    if act.category == 11 or act.category == 6 then                  -- (3.7.2) a monster's Invincible or Perfect Dodge
        local r = act.category == 11 and res.monster_abilities[act.param] or res.job_abilities[act.param]
        if r and UNHITTABLE[r.en] and not ids[act.actor_id] then
            local m = windower.ffxi.get_mob_by_id(act.actor_id)
            if m and m.spawn_type == 16 then avoid[act.actor_id] = now + AVOID_TWOHOUR end
        end
    end
    local function note(id)
        if not aggro[id] then
            local m = windower.ffxi.get_mob_by_id(id)
            if not m or m.spawn_type ~= 16 then return end
        end
        aggro[id] = now
    end
    local mate = trace and act.category == 1 and trace.by_id[act.actor_id]        -- first melee swing at the new target
    if mate and not mate.swing and act.targets and act.targets[1] and act.targets[1].id == trace.id then mate.swing = now - trace.at
    elseif mate and not mate.other and act.targets and act.targets[1] and act.targets[1].id ~= trace.id and act.targets[1].id ~= trace.old_id then
        mate.other, mate.other_index = now - trace.at, (windower.ffxi.get_mob_by_id(act.targets[1].id) or {}).index
    end
    if spread and act.category == 1 and players[act.actor_id] and act.targets and act.targets[1] then
        hits[act.actor_id] = {target = act.targets[1].id, at = now}
    end
    if ids[act.actor_id] then
        for _, t in pairs(act.targets or {}) do if not ids[t.id] then note(t.id) end end
    else
        for _, t in pairs(act.targets or {}) do if ids[t.id] then note(act.actor_id); break end end
    end
end)

local last_check, last_slow = 0, 0
windower.register_event('prerender', function()
    local now = os.clock()
    if not here or now - last_check < 0.1 then return end
    last_check = now
    trace_tick(now)
    if not active() then return end
    if spread then                                                   -- tell the other windows what we're on
        local t = engaged() and windower.ffxi.get_mob_by_target('t')
        if my_pick and (now - my_pick.at > 1 or dead(windower.ffxi.get_mob_by_id(my_pick.id))) then my_pick = nil end
        tell(my_pick and my_pick.id or t and t.spawn_type == 16 and not dead(t) and t.id or 0, now)
    end
    if now - last_slow > 0.5 then                                    -- forget the dead, so a respawn isn't "ours"
        last_slow = now
        for id in pairs(aggro) do
            local m = windower.ffxi.get_mob_by_id(id)
            if m and dead(m) then aggro[id] = nil end
        end
        local t = limbus and engaged() and now > busy_until and windower.ffxi.get_mob_by_target('t')
        if t and t.spawn_type == 16 and not dead(t) and (pet_name(t.name) or is_pet(t, pet_indexes(windower.ffxi.get_mob_array()))) then
            check_pick(t.id, true)                                   -- never stay on a pet
        end
    end
    local me = engaged()
    -- (3.7.3) SMOOTH: the game set your battle target to its own pick after all: set ours again (up to 3 times)
    if me and ours and smooth_ready() and now - ours.at > 0.3 and now - ours.at < 3 and other_request < ours.at and (ours.fixes or 0) < 3 then
        local m = windower.ffxi.get_mob_by_id(ours.id)
        if m and not dead(m) and me.target_index ~= m.index then
            ours.fixes = (ours.fixes or 0) + 1
            mark(('battle target was [%s], set again'):format(tostring(me.target_index)))
            packets.inject(packets.new('incoming', 0x058, {['Player'] = me.id, ['Target'] = m.id, ['Player Index'] = me.index}))
        end
    end
    if not me then
        engaged_target, was_locked, empty_since = nil, nil, nil
        -- (3.4) dropped out right after a FAST switch: straight back in, not after the usual wait
        if settings.find and (rescue or (ours and now - ours.at < 1.5)) then
            local p = windower.ffxi.get_player()
            if not p or p.status ~= 0 or now - let_go_at < HOLD or other_request > (rescue and rescue.first or ours.at) then
                dropped_at, rescue = nil, nil                         -- dead, resting, or you decided otherwise
            else
                dropped_at = dropped_at or now
                if not rescue and now - dropped_at >= DROP_WAIT or rescue and now - rescue.at >= RETRY then
                    local tries = rescue and rescue.tries or 0
                    local m = windower.ffxi.get_mob_by_id(rescue and rescue.id or ours.id)
                    if dead(m) or yalms(m) > settings.maxdist or not fighting_us(m, party_ids(), now) then m = best_target() end
                    if m and tries < 2 then
                        rescue = {id = m.id, at = now, first = rescue and rescue.first or now, tries = tries + 1}
                        engaged_at, busy_until = -99, now + 1.5
                        mark(('engage sent [%d]'):format(m.index or 0))
                        send_action(m, ENGAGE); picked(m)
                        msg((tries == 0 and 'Dropped out -> back on ' or 'Still out -> trying again: ') .. m.name)
                    else
                        rescue, ours, dropped_at = nil, nil, nil
                    end
                end
                return
            end
        end
        -- FIND: the fight dropped by itself (the target went away), not because you disengaged
        if settings.find and now - engaged_at < 3 and now - let_go_at > HOLD and now > busy_until and now - other_request > 1
           and now - engaged_at >= my_turn(now) then
            local p = windower.ffxi.get_player()
            local m = p and p.status == 0 and best_target()
            if m then
                engaged_at, busy_until = -99, now + 1.5
                send_action(m, ENGAGE); picked(m)
                msg('Lost the fight -> ' .. m.name)
            end
        end
        return
    end
    engaged_at, dropped_at, rescue = now, nil, nil
    if engaged_target and dead(windower.ffxi.get_mob_by_id(engaged_target)) then on_death(engaged_target, 'HP 0') end
    local t = windower.ffxi.get_mob_by_target('t')
    if t and t.spawn_type == 16 and not dead(t) then engaged_target = t.id end
    -- RELOCK: the lock dropped just after a gear change, still on the same living monster
    -- (3.5.2: monsters only - never a party member or other player you had locked)
    local locked = me.target_locked and true or false
    if settings.relock and was_locked and not locked and t and t.spawn_type == 16 and t.id == locked_on and not dead(t)
       and now - geared_at < 2.5 and now - relock_at > 1.5 then
        relock_at = now
        windower.send_command('input /lockon')
        msg('Locked back on: ' .. t.name)
        locked = true                            -- (so it isn't sent twice)
    end
    was_locked, locked_on = locked, locked and t and t.spawn_type == 16 and t.id or nil
    -- FIND: engaged, but nothing (alive) targeted
    if settings.find and (not t or dead(t)) and now - let_go_at > HOLD and now > busy_until and now - other_request > 1 then
        empty_since = empty_since or now
        if now - empty_since > ((game_auto ~= false) and 1.2 or 0.4) + my_turn(now) then         -- (the game's auto-target first, if it's on)
            local m, d = best_target(t and t.id)
            if m then
                empty_since, busy_until = nil, now + 1.5
                send_action(m, SWITCH); picked(m)
                msg(('No target -> %s (%.1f y)'):format(m.name, d))
            end
        end
    else
        empty_since = nil
    end
end)

---------------------------------------------------------------- settings and commands
local function reset() aggro = {}; avoid = {}; fallen_ids = {}; engaged_target, died_at, ours = nil, nil, nil; party_at = -99; was_locked, empty_since, engaged_at = nil, nil, -99; dropped_at, rescue = nil, nil; claims, hits, my_pick, told = {}, {}, nil, nil; trace_end() end

local function init()
    local p = windower.ffxi.get_player()
    if not p then return end
    settings = config.load('data/' .. p.name:lower() .. '.xml', defaults)
    if not PREFER[settings.prefer] then settings.prefer = 'near' end
    if type(settings.win) ~= 'table' then settings.win = {x = -1, y = -1, scale = 1, theme = 'vanadiel'} end
    settings.win.scale = math.max(0.6, math.min(2, tonumber(settings.win.scale) or 1))
    read_rules(settings.zones)
    spread = false
    reset(); check_zone()
    if windower.packets and windower.packets.last_incoming then read_config(windower.packets.last_incoming(0x0B4)) end
    tip()
end

windower.register_event('load', function() if windower.ffxi.get_info().logged_in then init() end end)
windower.register_event('login', function() coroutine.schedule(init, 2) end)
windower.register_event('logout', function() reset(); settings, here, game_auto = nil, false, nil end)
windower.register_event('unload', function() trace_end() end)
windower.register_event('zone change', function(new) reset(); check_zone(new) end)

-- (3.5) spread, from another window: "on" with who and what, or the switch itself
local function spread_message(m)
    local pid, target = m:match('^atpspread|on|(%d+)|(%d+)$')
    if pid then
        if not spread then return end
        pid, target = tonumber(pid), tonumber(target)
        local now, c = os.clock(), claims[pid]
        if c and c.target == target then c.at = now else claims[pid] = {target = target, since = now, at = now} end
        return
    end
    local on = m:match('^atpspread|set|(%a+)$')
    if on ~= 'on' and on ~= 'off' then return end
    if not settings.fast and not settings.helper then settings.helper = true; config.save(settings) end
    set_spread(on == 'on')
    if not settings.enabled then say('Spread is ' .. on .. ', but AutoTargetPlus is off here (//atp on).')
    else say(spread and 'Spread is on: I pick my own monsters.' or settings.helper and 'Spread is off: standing by.' or 'Spread is off.') end
end

windower.register_event('ipc message', function(m)
    if settings and m:sub(1, 10) == 'atpspread|' then spread_message(m); return end
    local range, maxdist, prefer, anywhere, quiet, tail = m:match('^autotargetplus|([%d%.]+)|([%d%.]+)|(%a+)|(%a+)|(%a+)(.*)$')
    if not (range and settings and PREFER[prefer]) then return end
    settings.range, settings.maxdist, settings.prefer = tonumber(range), tonumber(maxdist), prefer
    settings.anywhere, settings.quiet = anywhere == 'true', quiet == 'true'
    local relock, find, rest = tail:match('^|(%a+)|(%a+)(.*)$')          -- (3.3; an older copy sends without them)
    if relock then settings.relock, settings.find = relock == 'true', find == 'true' end
    local theme, sound, zones = (rest or ''):match('^|T:(%a*)|S:(%a+)|Z:(.*)$')   -- (3.6) read as text only
    if theme then
        if ATP_THEME_OK and ATP_THEME_OK(theme) then settings.win.theme = theme end
        settings.sound = sound == 'true'
        read_rules(zones); write_rules()
    end
    config.save(settings); check_zone()
    if ATP_REDRAW then ATP_REDRAW() end
end)

local function status()
    local how
    if not settings.enabled then how = 'OFF'
    elseif not active() then how = 'STANDING BY: a helper only acts while spread is on (//atp helper off to change that)'
    elseif fast_ready() then how = 'FAST: switches the moment your target dies'
    elseif smooth_ready() then how = "SMOOTH: the game keeps you fighting, and its pick is replaced by mine the moment your target dies"
    elseif not settings.fast and not spread then how = "FIX: corrects the game's bad picks (fast is off for this character)"
    elseif stood_down then how = 'FIX: fast stood down because the game was choosing too. /autotarget off, then //atp fast on'
    elseif spread and game_auto then how = "FIX: the game picks, and I move this character if that monster is taken or a bad pick"
    elseif game_auto == nil then how = 'FIX: fast starts once I know your auto-target setting (zone once)'
    else how = "FIX: fast is waiting for /autotarget off" end
    local n = 0; for _ in pairs(aggro) do n = n + 1 end
    say(how)
    say(("game's auto-target: %s | prefer %s | max %sy | far %s+y | %s | messages %s"):format(
        game_auto == nil and 'not known yet' or game_auto and 'on' or 'off', settings.prefer, settings.maxdist, settings.range,
        settings.anywhere and 'works everywhere' or 'Limbus only', settings.quiet and 'off' or 'on'))
    say(('tracking %d monsters | last fast switch: %s'):format(n, last_ms and ('%.1f ms to choose'):format(last_ms) or 'none yet'))
    say(('lock back on after gear changes: %s | find a target when you have none: %s'):format(settings.relock and 'on' or 'off', settings.find and 'on' or 'off'))
    say(('spread: %s (free monsters within %sy) | helper: %s'):format(spread and 'ON' or 'off', settings.spreaddist, settings.helper and 'yes' or 'no'))
    say(('switch log: %s'):format(settings.log and 'on (data/switches_<name>.log)' or 'off'))
end

---------------------------------------------------------------- the settings window (3.6, //atp)
-- The same window as Libra's (view.lua, from SynergyPlus): Windower texts only, so it sits above other addons' words.
-- Drag it anywhere, Ctrl + mouse wheel sizes it, Esc closes it. ontop.lua keeps its clicks from going through.
local W = require('view')
local ontop = require('ontop')
W.WIDTH, W.HEIGHT, W.MINI = 640, 466, 200
W.roomy, W.tab, W.TITLE = true, 'targeting', 31
W.newer = function(t) return ontop.newer(t) end
local save_at
local function save_later() save_at = os.clock() + 2 end
W.on_measured = save_later
local function snd(off)
    if settings and settings.sound == false then return end
    local f = windower.addon_path .. 'sounds/' .. (off and 'remove.wav' or 'click.wav')
    if windower.file_exists(f) then windower.play_sound(f) end
end
local function win_use()
    if not settings then return end
    local w = settings.win
    if not W.themes[w.theme] then w.theme = 'vanadiel' end
    w.font = 'Segoe UI'
    if W.sm then w.sm = W.sm end
    W.settings(w)
end
local function win_open()
    if not settings then return end
    win_use()
    W.drop = nil
    W.show()
    ontop.focus()
end
do local park = W.close
    function W.close() W.drop = nil; park() end
end
local function set_theme(name)
    if not W.themes[name] then return false end
    settings.win.theme = name
    config.save(settings); win_use(); W.dirty = true
    return true
end

do
    local C, V = W.C, W.U
    local function changed() config.save(settings); check_zone(); win_use(); W.dirty = true end
    local function card(p, x, y, w, h, title)
        p.fill(x, y, w, h, p.edge); p.fill(x, y, w, h, V.mix(p.bg, p.bcol, 0.05), 1)
        if title then p.lab(x + 12, y + 13, title, 9.5, C.GOLD) end
    end
    local function switch(p, x, y, w, name, label, on, act, tip)
        if p.hover == name then p.fill(x + 4, y, w - 8, 21, p.hov) end
        p.lab(x + 12, y + 10.5, label, 9, on and C.WHITE or C.GREY)
        p.fill(x + w - 44, y + 4, 32, 13, on and {60, 160, 80} or p.edge)
        p.fill(on and x + w - 25 or x + w - 43, y + 5, 12, 11, on and C.WHITE or C.GREY)
        p.hit(x + 4, y, w - 8, 21, name, act, tip)
    end
    local function stepper(p, x, y, w, name, value, less, more, tip)
        p.button(x, y, 22, 20, name .. '-', '-', less, false, nil, tip, 9)
        p.fill(x + 22, y, w - 44, 20, p.edge); p.fill(x + 22, y + 1, w - 44, 18, p.bg)
        p.lab(x + w / 2, y + 10, value, 9, C.WHITE, 'c')
        p.button(x + w - 22, y, 22, 20, name .. '+', '+', more, false, nil, tip, 9)
    end
    local function drop(p, x, y, w, name, list, cur, pick, tip, cols)
        local words = cur == nil and 'Pick One...' or '?'
        for _, q in ipairs(list) do if q[1] == cur then words = q[2] end end
        local open = W.drop and W.drop.name == name
        local hot = open or p.hover == name
        p.fill(x, y, w, 20, hot and p.bcol or p.edge); p.fill(x, y, w, 20, hot and p.hov or p.tile, 1)
        p.lab(x + 8, y + 10, V.cut(words, 8.5, w - 28), 8.5, C.WHITE)
        p.lab(x + w - 11, y + 9.5, 'v', 8, hot and C.GOLD or C.GREY, 'c')
        p.hit(x, y, w, 20, name, function() W.drop = not open and {name = name} or nil end, tip)
        if open then W.drop = {name = name, x = x, y = y, w = w, list = list, cur = cur, pick = pick, cols = cols or 1} end
    end
    local function drop_list(p)                      -- drawn last, over the rest, so nothing shows through it
        local d = W.drop
        if not d or not d.list then return end
        local each = math.max(d.w, d.cols > 1 and 96 or 0)
        local lines = math.ceil(#d.list / d.cols)
        local w, h = each * d.cols + 8, lines * 20 + 8
        local x = V.clamp(d.x, 6, p.w - w - 6)
        local y = d.y + 22
        if y + h > W.HEIGHT - 6 then y = math.max(34, d.y - h - 2) end
        p.cover(x - 2, y - 2, w + 4, h + 4)
        p.fill(x, y, w, h, p.bcol); p.fill(x, y, w, h, V.mix(p.bg, {0, 0, 0}, 0.25), 1)
        p.hit(x, y, w, h, 'drop_back')
        for i, q in ipairs(d.list) do
            local cx, cy = x + 4 + math.floor((i - 1) / lines) * each, y + 4 + (i - 1) % lines * 20
            local name, on = 'drop_' .. i, q[1] == d.cur
            if p.hover == name then
                p.fill(cx, cy, each, 20, V.mix(p.bcol, {255, 255, 255}, 0.55)); p.fill(cx, cy, each, 20, p.hov, 1)
            elseif on then p.fill(cx, cy, each, 20, p.edge) end
            p.lab(cx + 8, cy + 10, V.cut(q[2], 8.5, each - 12), 8.5, (p.hover == name or on) and C.GOLD or C.WHITE)
            p.hit(cx, cy, each, 20, name, function() W.drop = nil; snd(false); d.pick(q[1]) end, q[3])
        end
    end
    -- a framed part: {'s', table, key, words, tip, [after]}, {'d', words, list, now, pick, tip, cols},
    -- {'n', words, text, less, more, tip}, {'b', words, button words, act, tip}, {'t', words, value words, colour}
    local LINE = 23
    local function part(p, x, y, w, title, lines)
        card(p, x, y, w, 30 + #lines * LINE + 4, title)
        for i, q in ipairs(lines) do
            local yy, name = y + 27 + (i - 1) * LINE, title .. i
            if q[1] == 's' then
                local on = q[2][q[3]] and true or false
                switch(p, x, yy, w, name, q[4], on, function()
                    if q[6] then q[6](not on) else q[2][q[3]] = not on end
                    snd(on); changed()
                end, q[5])
            else
                p.lab(x + 12, yy + 10, q[2], 9, p.soft)
                if q[1] == 'd' then drop(p, x + w - 162, yy, 150, name, q[3], q[4], function(v) q[5](v); changed() end, q[6], q[7])
                elseif q[1] == 'n' then stepper(p, x + w - 122, yy, 110, name, q[3], function() q[4](); snd(false); changed() end, function() q[5](); snd(false); changed() end, q[6])
                elseif q[1] == 'b' then p.button(x + w - 162, yy, 150, 20, name, q[3], function() snd(false); q[4](); W.dirty = true end, false, C.GOLD, q[5], 8.5)
                elseif q[1] == 't' then p.lab(x + w - 14, yy + 10, q[3], 9, q[4] or C.WHITE, 'r') end
            end
        end
        return y + 30 + #lines * LINE + 12
    end
    local function step(k, d, lo, hi) return function() settings[k] = V.clamp((tonumber(settings[k]) or lo) + d, lo, hi) end end
    local L1, L2, WD, Y0 = 12, 324, 304, 70

    local function targeting_page(p)
        local y = part(p, L1, Y0, WD, 'How It Works', {
            {'s', settings, 'enabled', 'AutoTargetPlus On', 'Off: it does nothing on this character'},
            {'s', settings, 'fast', 'Fast Switching', 'The moment your target dies, straight to the next one. Only on the character the others follow'},
            {'s', {on = settings.smooth == true}, 'on', 'Smooth: Never Drop Out', 'With the game\'s auto-target on: you stay fighting, and its pick is swapped for this addon\'s before you see it. Outside programs, like a multibox tool making your other characters assist, may still send them to the game\'s own pick: if they wander off, leave this off and turn the game\'s auto-target off for fast switching', function(v) settings.smooth = v end},
            {'s', settings, 'find', 'Find A Target When I Have None', 'Engaged with nothing targeted: it picks the next monster fighting your party, and puts you back in if you drop out'},
            {'s', settings, 'relock', 'Lock Back On After Gear Swaps', 'Monsters only. A weapon swap or blink that drops your lock locks it back on'},
            {'s', settings, 'anywhere', 'Works Everywhere', 'Off: only in Temenos and Apollyon'},
        })
        part(p, L1, y, WD, 'Messages', {
            {'s', {on = not settings.quiet}, 'on', 'Chat Line On Each Switch', nil, function(v) settings.quiet = not v end},
            {'s', settings, 'log', 'Switch Log', 'One line per switch in data/switches_<name>.log, for checking a run afterwards', function(v) settings.log = v; if not v then trace_end() end end},
        })
        y = part(p, L2, Y0, WD, 'How It Chooses', {
            {'d', 'Pick', {{'near', 'Nearest', 'The closest monster fighting your party'}, {'lowhp', 'Lowest HP', 'The one closest to dying'},
                {'highhp', 'Highest HP', 'The freshest one'}, {'same', 'Same Kind', 'Another of the kind that just died, if there is one'}},
                settings.prefer, function(v) settings.prefer = v end, 'Zone rules on the next page come before this'},
            {'n', 'Furthest Away', ('%d Yalms'):format(settings.maxdist), step('maxdist', -1, 3, 50), step('maxdist', 1, 3, 50), 'Monsters further than this are never picked'},
            {'n', 'A Far Pick Is', ('%d Yalms'):format(settings.range), step('range', -1, 1, 30), step('range', 1, 1, 30), 'With the game\'s auto-target on: a pick this far away is swapped for a closer one'},
        })
        local auto = game_auto == nil and 'Not Known Yet' or game_auto and 'On' or 'Off'
        part(p, L2, y, WD, 'The Game\'s Auto-Target', {
            {'t', 'Here', auto, game_auto == false and C.GREEN or game_auto and C.ORANGE or C.GREY},
            {'b', 'This Character', game_auto and 'Turn It Off' or 'Turn It On', function() windower.send_command('atp at ' .. (game_auto and 'off' or 'on')) end, 'Smooth uses it on. Plain fast switching needs it off'},
            {'b', 'The Others', 'Turn It Off For Them', function() windower.send_command('atp at mules off') end, 'Every other open character (uses the Send addon)'},
        })
    end

    -- the zone you're in: its rule, and kinds of monster seen here to add with a click
    local function kinds_here()
        local seen, list = {}, {}
        local r = rules[zone_id] or {}
        for _, k in ipairs(r) do seen[k:lower()] = true end
        local t = windower.ffxi.get_mob_by_target('t')
        local function add(name, tip)
            local k = name and clean_name(name:match('^(%S+)') or '')
            if k and #k >= 3 and not seen[k:lower()] then seen[k:lower()] = true; list[#list + 1] = {k, k, tip} end
        end
        if t and t.spawn_type == 16 then add(t.name, 'Your target\'s kind') end
        for _, m in pairs(windower.ffxi.get_mob_array()) do
            if #list >= 20 then break end
            if m.spawn_type == 16 and m.valid_target and not pet_name(m.name) then add(m.name, 'Seen close by') end
        end
        table.sort(list, function(a, b) return a[1] < b[1] end)
        return list
    end
    local function zones_page(p)
        local r = rules[zone_id] or {}
        card(p, L1, Y0, 616, 150, 'This Zone: ' .. zone_label(zone_id))
        p.lab(L1 + 12, Y0 + 36, #r > 0 and 'Picked first, in this order (before nearest, lowest HP...):' or 'No rule here: it just picks by How It Chooses.', 8.5, p.soft)
        local x, yy = L1 + 12, Y0 + 52
        for i, k in ipairs(r) do
            local w = math.max(70, V.width(k, 9) + 46)
            if x + w > L1 + 604 then x, yy = L1 + 12, yy + 28 end
            local name = 'chip' .. i
            local hot = p.hover == name
            p.fill(x, yy, w, 24, hot and C.RED or C.GOLD); p.fill(x, yy, w, 24, hot and {90, 30, 34} or p.tile, 1)
            p.lab(x + 10, yy + 12, ('%d. %s'):format(i, k), 9, C.WHITE)
            p.lab(x + w - 12, yy + 11.5, 'x', 9, hot and C.WHITE or C.GREY, 'c')
            p.hit(x, yy, w, 24, name, function() table.remove(r, i); if #r == 0 then rules[zone_id] = nil end; snd(true); write_rules(); changed() end, 'Take ' .. k .. ' off this zone\'s rule')
            x = x + w + 6
        end
        local by = Y0 + 112
        p.lab(L1 + 12, by + 10, 'Add A Kind', 9, p.soft)
        local list = kinds_here()
        if #list > 0 then
            drop(p, L1 + 100, by, 200, 'addkind', list, nil, function(v)
                rules[zone_id] = rules[zone_id] or {}
                local t = rules[zone_id]
                if #t < 8 then t[#t + 1] = v; write_rules(); changed() end
            end, 'Monsters here, by the first word of their name (Agon, Nostos...). Your target\'s kind is in the list too', 2)
        else
            p.lab(L1 + 100, by + 10, 'No monsters close by to pick from. //atp first <name> works too', 8.5, C.GREY)
        end
        if #r > 1 then p.button(L1 + 316, by, 140, 20, 'firstlast', 'Move First To Last', function() table.insert(r, table.remove(r, 1)); snd(false); write_rules(); changed() end, false, nil, 'Changes the order', 8.5) end
        p.button(L1 + 464, by, 140, 20, 'clearzone', 'Clear This Zone', function() rules[zone_id] = nil; snd(true); write_rules(); changed() end, false, C.RED, nil, 8.5)
        -- every zone with a rule
        local ids = {}
        for id in pairs(rules) do ids[#ids + 1] = id end
        table.sort(ids)
        local y = Y0 + 162
        card(p, L1, y, 616, math.max(60, 34 + math.min(#ids, 6) * 24), 'All Zone Rules')
        if #ids == 0 then p.lab(L1 + 12, y + 38, 'None yet.', 8.5, C.GREY) end
        for i, id in ipairs(ids) do
            local ry = y + 28 + (i - 1) * 24
            if i > 5 then p.lab(L1 + 12, ry + 4, ('+ %d More (//atp first in that zone)'):format(#ids - 5), 8.5, C.GREY); break end
            p.lab(L1 + 12, ry + 10, zone_label(id), 9, id == zone_id and C.GOLD or C.WHITE)
            p.lab(L1 + 200, ry + 10, V.cut(table.concat(rules[id], ' > '), 9, 300), 9, p.soft)
            p.button(L1 + 520, ry, 84, 20, 'rm' .. id, 'Remove', function() rules[id] = nil; snd(true); write_rules(); changed() end, false, C.RED, nil, 8.5)
        end
    end

    local function more_page(p)
        local y = part(p, L1, Y0, WD, 'Spread', {
            {'s', {on = spread}, 'on', 'Spread Out (All Windows)', 'Each character with AutoTargetPlus takes a different monster. Not while a multibox tool makes your characters assist: the two would pull them different ways. Always off after a reload',
                function(v) windower.send_command('atp spread ' .. (v and 'on' or 'off')) end},
            {'n', 'Go Up To', ('%d Yalms'):format(settings.spreaddist), step('spreaddist', -1, 3, 30), step('spreaddist', 1, 3, 30), 'How far a character goes for a free monster'},
            {'s', settings, 'helper', 'Helper Only', 'This character does nothing unless spread is on, so it can assist without AutoTargetPlus interfering'},
        })
        part(p, L1, y, WD, 'Right Now', {
            {'t', 'Working', not settings.enabled and 'Off' or not active() and 'Standing By' or fast_ready() and 'Fast' or smooth_ready() and 'Smooth' or 'Fixing Bad Picks', (fast_ready() or smooth_ready()) and C.GREEN or C.GOLD},
            {'t', 'Zone', zone_label(zone_id)},
            {'t', 'Last Fast Choice', last_ms and ('%.1f Ms'):format(last_ms) or 'None Yet'},
        })
        local names = {}
        for _, n in ipairs(W.theme_names) do names[#names + 1] = {n, (n:gsub('^%l', string.upper))} end
        part(p, L2, Y0, WD, 'Look', {
            {'d', 'Theme', names, settings.win.theme, function(v) settings.win.theme = v end, '//atp theme <name> too, or AddonManager\'s theme for all your addons', 4},
            {'n', 'Size', ('%d%%'):format(settings.win.scale * 100 + 0.5), function() settings.win.scale = V.clamp(settings.win.scale - 0.05, 0.6, 2) end,
                function() settings.win.scale = V.clamp(settings.win.scale + 0.05, 0.6, 2) end, 'Ctrl + mouse wheel over the window does the same'},
            {'s', settings, 'sound', 'Click Sounds'},
        })
    end

    function W.content(p)
        local w = p.w
        p.lab(14, 16, 'AutoTargetPlus', 12, C.GOLD)
        p.lab(132, 17.5, _addon.version, 8.5, C.GREY)
        local hot = p.hover == 'x'
        p.fill(w - 34, 5, 28, 22, hot and C.RED or p.edge); p.fill(w - 34, 5, 28, 22, hot and {120, 30, 34} or p.tile, 1)
        p.lab(w - 20, 15, 'x', 11, C.WHITE, 'c'); p.hit(w - 40, 1, 39, 30, 'x', function() W.close() end, 'Close (Esc does it too)')
        for i, t in ipairs({{'targeting', 'Targeting'}, {'zones', 'Zone Rules'}, {'more', 'Spread + Look'}}) do
            local on = W.tab == t[1]
            p.button(12 + (i - 1) * 124, 38, 120, 24, 'tab_' .. t[1], t[2], function() W.tab, W.drop = t[1], nil; snd(false) end, on, on and C.GOLD or nil, nil, 8.5)
        end
        ;(({targeting = targeting_page, zones = zones_page, more = more_page})[W.tab] or targeting_page)(p)
        local y = W.HEIGHT - 66
        p.button(12, y, 290, 24, 'sync', 'Copy To My Other Characters', function() snd(false); windower.send_command('atp sync') end, false, nil,
            'How it chooses, zone rules, messages and look. Not on/off, fast, spread or helper')
        p.button(308, y, 156, 24, 'status', 'Status In Chat', function() snd(false); windower.send_command('atp status') end, false, nil, 'The same as //atp status')
        W.foot = 'Drag to move.  Ctrl + mouse wheel: size.  Esc: close.'
        drop_list(p)
        return W.HEIGHT
    end
end

-- mouse: the window first, so nothing under it gets its clicks or wheel; drag anywhere that isn't a button
local wm = {ctrl = false}
windower.register_event('mouse', ontop.wrap(function(t, x, y, delta, blocked)
    if not (settings and W.open and W.geo) then return end
    if W.drag then
        if t == 0 then
            if not W.ghosting and (math.abs(x - W.drag.x0) > 3 or math.abs(y - W.drag.y0) > 3) then W.ghost_on() end
            if W.ghosting then W.ghost_move(x - W.drag.dx, y - W.drag.dy) end
        elseif t == 2 then
            local moved = W.ghosting
            W.drag = nil
            if moved then W.ghost_off(); config.save(settings) end
        end
        return true
    end
    if t == 2 and W.press then
        local was, h = W.press, W.hit(x, y)
        W.press = nil
        if h and h.name == was and h.act then W.dirty = true; h.act() end
        return true
    end
    if not W.U.inside(W.geo, x, y) then
        if t == 0 and W.hover then W.hover = nil; W.dirty = true end
        return
    end
    local h = W.hit(x, y)
    if t == 0 then
        local name = h and h.name or 'window'
        if name ~= W.hover then W.hover = name; W.dirty = true end
    elseif t == 1 or t == 3 then
        ontop.focus()
        if W.drop and not (h and h.name:find('^drop_')) and not (h and h.name == W.drop.name) then W.drop = nil; W.dirty = true
        elseif h and h.act then W.press = h.name
        elseif not (h and h.name == 'drop_back') then W.drag = {dx = x - W.geo.x, dy = y - W.geo.y, x0 = x, y0 = y} end
    elseif t == 10 and wm.ctrl then
        local w = settings.win
        local n = W.U.clamp(W.U.round((w.scale + (delta > 0 and 0.05 or -0.05)) * 100) / 100, 0.6, 2)
        if n ~= w.scale then w.x, w.y, w.scale = W.geo.x, W.geo.y, n; save_later(); W.dirty = true end
    elseif t == 4 then
        if W.drop then W.drop = nil; W.dirty = true else W.close() end
    end
    return true
end, {
    windows = function() return settings and W.open and W.geo and W.revealed and {W.geo} or nil end,
    panel = function() return false end,
    busy = function() return W.drag or W.press end,
    first = function(x, y) return settings and W.open and W.geo and W.revealed and y < W.geo.y + W.TITLE * (W.k or 1) and W.U.inside(W.geo, x, y) end,
    raise = function() W.raise() end,
}))
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then wm.ctrl = down end
    if W.open and dik == 1 and down then
        if W.drop then W.drop = nil; W.dirty = true else W.close() end
        return true
    end
end)
windower.register_event('postrender', function() if settings and W.open then W.after_draw(os.clock(), function() end) end end)
windower.register_event('prerender', function()
    local now = os.clock()
    if save_at and now > save_at and settings then save_at = nil; config.save(settings) end
    if not (W.open and settings) then return end
    W.waited = (W.posts or 0) > 0 and 0 or (W.waited or 0) + 1
    if W.waited > 30 then W.posts = 0; W.after_draw(now, function() end); W.posts = 0 end
    if W.objs then
        W.align(now)
        if W.dirty and not W.drag and now - (W.drawn_at or 0) >= 0.05 then W.drawn_at = now; W.layout() end
        if now - (W.live_at or 0) > 1 then W.live_at = now; if W.tab ~= 'zones' or not W.drop then W.dirty = true end end      -- the live bits (auto-target, monsters here)
    end
end)
windower.register_event('logout', function() W.close() end)
windower.register_event('unload', function() W.close(); W.destroy() end)

ATP_THEME_OK = function(n) return W.themes[n] ~= nil end
ATP_REDRAW = function() if W.open then win_use(); W.dirty = true end end

windower.register_event('addon command', function(cmd, a1, a2, ...)
    if not settings then say('Log in first.'); return end
    if require('updatecheck').command(cmd, a1, a2, ...) then return end
    if require('retire').command(cmd, a1, a2, ...) then return end
    local arg, arg2 = a1, a2                                        -- (named apart from the ..., which plain Lua 5.1 would turn into a table called arg)
    if not cmd or cmd:lower() == 'setup' or cmd:lower() == 'settings' then if W.open then W.close() else win_open() end return end
    local words = {arg, arg2, ...}
    cmd, arg, arg2 = cmd:lower(), arg and arg:lower(), arg2 and arg2:lower()
    local n = tonumber(arg)
    if cmd == 'theme' then                                           -- (3.6) AddonManager's //adm theme uses this too
        local name = arg == 'next' and W.step_theme(1) or arg == 'prev' and W.step_theme(-1) or arg
        if not (name and set_theme(name)) then say('Themes: ' .. table.concat(W.theme_names, ', ')) else say('Theme: ' .. name) end
        return
    elseif cmd == 'first' then                                       -- (3.6) this zone's rule
        if arg == 'clear' then rules[zone_id] = nil
        elseif arg then
            local t = {}
            for k in table.concat(words, ' '):gmatch('[^,]+') do
                for one in k:gmatch('%S+') do one = clean_name(one); if one ~= '' and #t < 8 then t[#t + 1] = one end end
            end
            rules[zone_id] = #t > 0 and t or nil
        end
        write_rules(); config.save(settings); W.dirty = true
        local r = rules[zone_id]
        say(('%s: %s'):format(zone_label(zone_id), r and ('picks ' .. table.concat(r, ' > ') .. ' first') or 'no zone rule (//atp first <names>)'))
        return
    elseif cmd == 'on' or cmd == 'off' then settings.enabled = cmd == 'on'
    elseif cmd == 'fast' and (arg == 'on' or arg == 'off') then settings.fast, stood_down = arg == 'on', false
    elseif cmd == 'smooth' then settings.smooth = settings.smooth ~= true
    elseif cmd == 'at' then                                          -- (3.5.1) the game's own auto-target
        local who, on = arg, arg2
        if arg == 'on' or arg == 'off' then who, on = arg2 or 'me', arg end      -- "at off all" works too
        if who == 'others' then who = 'mules' end
        if (on ~= 'on' and on ~= 'off') or not (who == 'me' or who == 'all' or who == 'mules') then
            say(("The game's auto-target is %s here. //atp at on|off, //atp at all on|off, //atp at mules on|off"):format(
                game_auto == nil and 'not known yet' or game_auto and 'on' or 'off'))
            return
        end
        if who ~= 'mules' then windower.send_command('input /autotarget ' .. on) end
        if who ~= 'me' then windower.send_command('send @others input /autotarget ' .. on) end
        say(("Turning the game's auto-target %s for %s."):format(on,
            who == 'me' and 'this character' or who == 'all' and 'everyone' or 'everyone except this character'))
        return
    elseif cmd == 'spread' and (arg == 'on' or arg == 'off') then
        windower.send_ipc_message('atpspread|set|' .. arg)
        set_spread(arg == 'on')
        say(spread and 'Spread is on for every open character with AutoTargetPlus loaded: each one takes a different monster.'
            or 'Spread is off for everyone. Helpers stand by.')
        if not active() then say(settings.enabled and 'This character is a helper, so it stands by too.' or 'AutoTargetPlus is off on this character (//atp on).') end
        return
    elseif cmd == 'spreaddist' and n then settings.spreaddist = math.max(3, math.min(30, n))
    elseif cmd == 'helper' and (arg == 'on' or arg == 'off') then settings.helper = arg == 'on'
    elseif cmd == 'prefer' and PREFER[arg] then settings.prefer = arg
    elseif cmd == 'maxdist' and n then settings.maxdist = math.max(3, math.min(50, n))
    elseif cmd == 'range' and n then settings.range = math.max(1, math.min(30, n))
    elseif cmd == 'anywhere' then settings.anywhere = not settings.anywhere; check_zone()
    elseif cmd == 'quiet' then settings.quiet = not settings.quiet
    elseif cmd == 'relock' then settings.relock = not settings.relock
    elseif cmd == 'find' then settings.find = not settings.find
    elseif cmd == 'log' then settings.log = not settings.log; if not settings.log then trace_end() end
    elseif cmd == 'sync' then
        windower.send_ipc_message(('autotargetplus|%s|%s|%s|%s|%s|%s|%s|T:%s|S:%s|Z:%s'):format(settings.range, settings.maxdist, settings.prefer,
            tostring(settings.anywhere), tostring(settings.quiet), tostring(settings.relock), tostring(settings.find),
            settings.win.theme, tostring(settings.sound ~= false), settings.zones or ''))
        say('Copied to your other open characters that have AutoTargetPlus loaded.'); return
    elseif cmd ~= 'status' then
        say('//atp (window) | status | smooth | first <names>|clear | theme <name> | on | off | fast on|off | at [all|mules] on|off | spread on|off | spreaddist <n> | helper on|off | prefer <near|lowhp|highhp|same> | maxdist <n> | range <n> | anywhere | quiet | relock | find | log | sync'); return
    end
    if cmd ~= 'status' then config.save(settings); W.dirty = true end
    status()
end)

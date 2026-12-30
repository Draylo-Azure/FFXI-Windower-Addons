-- Vanish: Copyright (c) 2026, Draylo. All rights reserved.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
_addon.name     = 'Vanish'
_addon.author   = 'Draylo'
_addon.version  = '1.6.2'
_addon.commands = {'vanish', 'van'}

--[[
  Hides players, NPCs, trusts, pets and monsters on your own screen, by command or from a small window.

  How: the game gets a message when someone walks out of range, and then removes them until they come back. This addon
  gives it that message for whoever is to be hidden, holds back their updates meanwhile and remembers what those said, so
  showing someone again is the same as them walking back into range, right where they are now.
  (The marks in the updates for "hidden" looked simpler, but the game keeps drawing players who have it.)

  Never hidden: you, your party and alliance, your other characters, your party's pets and trusts, your target,
  monsters your alliance has claimed, doors/lifts/ships, and anyone on your keep list.

  //van help lists the commands. Settings: data/<character>.lua, one file each.
]]

pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off vanish: Windower draws them)
local bit   = require('bit')
require('pack')
local ontop = require('ontop')                   -- clicks stay with the window in use, not whatever is under it
require('updatecheck')                          -- says when a newer version is out (//van updates off: don't)

local DATA = windower.addon_path .. 'data/'
local band, bor = bit.band, bit.bor

----------------------------------------------------------------------------- what can be hidden
local CATS = {
    {'players', 'Players',             'Everyone outside your party and alliance'},
    {'npcs',    'NPCs',                'Town NPCs. Home Points, Moogles, ??? etc. stay'},
    {'trusts',  'Other people\'s trusts', 'Trusts that aren\'t in your party'},
    {'pets',    'Other people\'s pets',   'Wyverns, avatars, luopans... not yours'},
    {'dead',    'Dead monsters',       'Gone the moment they die'},
    {'claimed', 'Others\' monsters',   'Monsters claimed outside your alliance'},
    {'mobs',    'Idle monsters',       'Not yours and not fighting. They still aggro!'},
    {'auras',   'Geomancer circles',   'The circles around everyone but you'},
    {'effects', 'Others\' attacks',    'Spell and attack effects that don\'t involve you'},
}
local CAT = {}
for _, c in ipairs(CATS) do CAT[c[1]] = c end
local ALIAS = {player = 'players', pc = 'players', pcs = 'players', people = 'players', npc = 'npcs', trust = 'trusts',
    pet = 'pets', corpse = 'dead', corpses = 'dead', bodies = 'dead', claim = 'claimed', monster = 'mobs',
    monsters = 'mobs', mob = 'mobs', idle = 'mobs', aura = 'auras', geo = 'auras', indi = 'auras', circles = 'auras',
    effect = 'effects', attacks = 'effects', animations = 'effects'}
local ALL = {'players', 'npcs', 'trusts', 'pets'}     -- what "all" means
-- NPCs you'd want to click even with the rest gone (* = anything)
local USEFUL = {'home point*', 'survival guide*', '*waypoint*', '???', '*moogle*', 'cavernous maw*', 'ethereal ingress*',
    'geomagnetic fount*', '*pyxis*', 'treasure c*', 'veridical conflux*', 'dimensional portal*', 'undulating confluence*',
    'planar rift*', 'spatial displacement*', '*diaphanous*', 'mining point', 'logging point', 'harvesting point',
    'excavation point', 'field manual*', 'grounds tome*', 'runic portal*', 'runic seal*', 'imperial portal*', 'shimmering circle',
    'burning circle', 'throne room*', 'synergy furnace*', '*synergy engineer*'}

-- entrances, exits and warps: "near" switches come on close to one of these, and they always stay
local ENTRY = {'home point*', 'survival guide*', '*waypoint*', 'geomagnetic fount*', '*conflux*', 'cavernous maw*',
    'transcendental radiance*', 'undulating confluence*', 'dimensional portal*', 'etched rock*', 'eschan portal*', 'ethereal ingress*',
    'swirling vortex*', 'radiant aureole*', 'matter diffusion module*', 'exit', 'otherworldly vortex*', 'translocator*',
    'diaphanous bitzer*', 'diaphanous device*', 'diaphanous gadget*', 'rusted transmitter*', 'runic portal*', 'runic seal*',
    'rune of transfer*', 'imperial portal*', 'ornate door*', 'shattered telepoint*', 'planar rift*', 'spatial displacement*', 'somnial threshold*',
    'trail markings*', 'hieroglyphics*', 'burning circle*', 'shimmering circle*', 'entry gate*', 'entrance*', 'mog dinghy*',
    'augural conveyor*', 'echo disseminator*'}

local themes = {
    classic    = {{12, 16, 28}},                     slate     = {{16, 18, 24}, {150, 160, 180}},
    vanadiel   = {{10, 20, 60}, {170, 190, 255}},    azure     = {{4, 22, 40}, {60, 180, 230}},
    gold       = {{20, 14, 4}, {220, 180, 90}},      crimson   = {{30, 6, 8}, {200, 70, 70}},
    glass      = {{62, 69, 75}, {255, 255, 255}},    sandoria  = {{40, 8, 12}, {200, 200, 215}},
    bastok     = {{18, 26, 36}, {80, 150, 230}},     windurst  = {{8, 28, 14}, {220, 190, 80}},
    jeuno      = {{30, 12, 34}, {225, 185, 90}},     ahturhgan = {{4, 32, 34}, {215, 180, 110}},
    adoulin    = {{34, 40, 44}, {225, 240, 225}},    ffwindow  = {{8, 16, 96}, {225, 230, 240}},
    promathia  = {{8, 6, 12}, {190, 170, 230}},      abyssea   = {{24, 6, 30}, {220, 60, 200}},
    dynamis    = {{16, 2, 4}, {170, 20, 30}},        moghouse  = {{40, 26, 16}, {235, 220, 180}},
    crystal    = {{47, 63, 72}, {235, 250, 255}},    fire      = {{36, 8, 4}, {240, 90, 40}},
    ice        = {{10, 26, 40}, {170, 230, 255}},    wind      = {{6, 30, 16}, {90, 220, 120}},
    earth      = {{34, 24, 6}, {220, 160, 50}},      lightning = {{24, 8, 40}, {190, 120, 255}},
    water      = {{4, 12, 40}, {50, 120, 240}},      light     = {{40, 36, 24}, {255, 245, 200}},
    dark       = {{8, 4, 14}, {120, 70, 170}},       moogle    = {{40, 34, 40}, {230, 50, 70}},
    chocobo    = {{44, 36, 6}, {250, 210, 60}},      mythril   = {{28, 32, 38}, {200, 210, 225}},
    tonberry   = {{14, 30, 20}, {255, 150, 40}},
}
local theme_names = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok',
    'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse',
    'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo',
    'mythril', 'tonberry'}

----------------------------------------------------------------------------- settings (one file per character)
local defaults = {sm = {}, x = 300, y = 200, scale = 1, theme = 'vanadiel', open = false, on = true, range = 15,
    modes = {}, keep = {}, hide = {},            -- modes: category -> 'on' | 'fight' | 'near'; keep/hide: lower-case names
    party = true, mine = true, useful = true,    -- who stays, whatever is hidden
    skip = {},                                   -- characters left out when this one's setup is copied
    entries = {}}                                -- your own entrances, by name
local st, me = nil, nil
local S, E, W = {}, {}, require('gui')           -- settings, entities, window

local function msg(s) windower.add_to_chat(207, '[Vanish] ' .. s) end
local function ser(v, ind)
    if type(v) ~= 'table' then return type(v) == 'string' and ('%q'):format(v) or tostring(v) end
    local keys, out = {}, {'{\n'}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do out[#out + 1] = ('%s    [%q] = %s,\n'):format(ind, k, ser(v[k], ind .. '    ')) end
    out[#out + 1] = ind .. '}'
    return table.concat(out)
end
function S.save()
    S.due = nil
    if not st or not me then return end
    local f = io.open(DATA .. me .. '.lua', 'w')
    if not f then return end
    f:write('return ' .. ser(st, '') .. '\n'); f:close()
end
function S.later() S.due = os.clock() + 1 end
function S.load()
    st = {}
    local fn = loadfile(DATA .. me .. '.lua')
    local ok, t = false, nil
    if fn then setfenv(fn, {}); ok, t = pcall(fn) end
    t = ok and type(t) == 'table' and t or {}
    for k, v in pairs(defaults) do
        if type(t[k]) == type(v) then st[k] = t[k] elseif type(v) == 'table' then st[k] = {} else st[k] = v end
    end
    for k, v in pairs(st.modes) do if not CAT[k] or (v ~= 'on' and v ~= 'fight' and v ~= 'near') then st.modes[k] = nil end end
    if not themes[st.theme] then st.theme = defaults.theme end
end

-- names with * in them, ready to match
local function pattern(s) return '^' .. s:gsub('[%^%$%(%)%%%.%[%]%+%-%?]', '%%%0'):gsub('%*', '.*') .. '$' end
local pats = {}
local function in_list(list, name)
    if list[name] then return true end
    for k in pairs(list) do
        if k:find('*', 1, true) then
            pats[k] = pats[k] or pattern(k)
            if name:find(pats[k]) then return true end
        end
    end
    return false
end
local useful = {}                                -- name -> is it one of the NPCs that stay
local useful_list = {}
for _, n in ipairs(USEFUL) do useful_list[n] = true end
local entry, entry_list = {}, {}                 -- the same for entrances
for _, n in ipairs(ENTRY) do useful_list[n], entry_list[n] = true, true end
local function is_entry(name)
    if entry[name] == nil then entry[name] = in_list(entry_list, name) end
    return entry[name] or in_list(st.entries, name)
end
local function is_useful(name)
    if useful[name] == nil then useful[name] = in_list(useful_list, name) end
    return useful[name]
end

----------------------------------------------------------------------------- who is around
-- E.by[index] = {id, index, kind, full, have, hid, aura, status, claim, hpp, name, born}
--   full: everything the server said about it so far, as one update;  have: which parts of that came (players) or
--   the parts of the biggest update (others; nil until one good enough to bring it back);  hid: gone from the screen now
E.by, E.id = {}, {}
E.ours, E.our_names, E.our_pets = {}, {}, {}     -- party and alliance: ids, names, target indexes of their pets
E.mates = {}                                     -- your other characters on this PC (lower-case names)
E.known = {}                                     -- id -> {name, kind hint}: NPCs keep theirs between visits
E.count, E.total = {}, 0
E.peek = 0

local function u16(d, at) local a, b = d:byte(at, at + 1); return a + b * 256 end
local function u32(d, at) local a, b, c, e = d:byte(at, at + 3); return a + b * 256 + c * 65536 + e * 16777216 end

local function active(cat)                       -- is this category hiding right now
    local m = st.modes[cat]
    return m == 'on' or (m == 'fight' and E.fighting) or (m == 'near' and E.near ~= nil) or false
end

local function decide(r, now)                    -- hide this one? returns category or nil
    if not st.on or now < E.peek or r.kind == 'fixed' or (E.ours[r.id] and st.party and (st.mine or not r.name or not E.mates[r.name])) or E.our_pets[r.index] then return nil end
    local n = r.name
    if n and ((st.party and E.our_names[n] and not E.mates[n]) or (st.mine and E.mates[n]) or in_list(st.keep, n)) then return nil end
    local dead = r.kind == 'monster' and r.hpp == 0 and (r.status == 2 or r.status == 3)
    if dead and active('dead') then return 'dead' end
    if r.index == E.target then return nil end
    if r.kind == 'monster' and E.ours[r.claim] then return nil end
    if r.kind == 'monster' and E.only then           -- //van only: every monster but the ones on that list
        if E.only.ids[r.id] or (n and E.only.names[n]) then return nil end    -- shown even if someone else claims it
        if r.status == 1 and r.claim == 0 then return nil end                 -- fighting, unclaimed: could be after you
        return 'only'
    end
    if n and in_list(st.hide, n) then return 'names' end
    if E.ids[r.id] then return 'names' end           -- that one monster (or NPC), by //van <t>, until you zone
    if r.kind == 'player' then return active('players') and 'players' or nil end
    if r.kind == 'trust' or r.kind == 'pet' then
        if now - r.born < 2 then return nil end  -- just called: wait until we know whose it is
        local c = r.kind .. 's'
        return active(c) and c or nil
    end
    if r.kind == 'npc' then
        if not n or E.event or not active('npcs') or (st.useful and is_useful(n)) or is_entry(n) then return nil end
        return 'npcs'
    end
    if dead then return nil end
    if r.claim ~= 0 then return (active('claimed') and 'claimed') or (active('mobs') and 'mobs') or nil end
    if r.status == 1 then return nil end         -- fighting someone and unclaimed: could be after you
    return active('mobs') and 'mobs' or nil
end

-- name and type from the game, for what the updates don't say
local function learn(r)
    local k = E.known[r.id]
    if not k then
        local m = windower.ffxi.get_mob_by_index(r.index)
        if not m or m.id ~= r.id or not m.name then return end
        k = {m.name:lower(), m.spawn_type == 34 and 'fixed' or m.spawn_type == 14 and 'trust' or nil}
        if r.index < 1024 and k[1] ~= '' then E.known[r.id] = k end
    end
    r.name = k[1]
    if k[2] then r.kind = k[2] elseif r.kind == 'npc' and k[1] == '' then r.kind = 'fixed' end
end

local function swap(d, at, c) return d:sub(1, at - 1) .. c .. d:sub(at + #c) end
local function no_aura(d) return #d >= 67 and swap(d, 67, string.char(band(d:byte(67), 0x80))) or d end   -- (the top bit isn't the circle)

local PARTS = {{1, 12, 30}, {2, 45, 48}, {4, 31, 44}, {4, 49, 72}, {8, 91, 106}, {16, 73, 90}}     -- where, claim, looks, name, gear
local function pad(d) return #d < 108 and d .. ('\0'):rep(108 - #d) or d end
local function merge(r, d, mask)
    if not r.pc then                             -- a full one has place, claim, looks (and gear, name) in it; a small one is put on top
        local sub = band(d:byte(49) or 0, 7)
        local need = bor((sub == 1 or sub == 7) and 0x17 or 7, r.index >= 1792 and 8 or 0, r.have or 0)
        if band(mask, need) == need then r.full, r.have = d, band(mask, 0xDF)
        elseif r.full then
            for i = 1, 3 do local q = PARTS[i]; if band(mask, q[1]) ~= 0 then r.full = swap(r.full, q[2], d:sub(q[2], q[3])) end end
            if band(mask, 7) ~= 0 then r.full = swap(r.full, 33, d:sub(33, 36)) end
        end
        return
    end
    d = pad(d)
    if not r.full then r.full, r.have = d, band(mask, 0x1F); return end
    for _, q in ipairs(PARTS) do if band(mask, q[1]) ~= 0 then r.full = swap(r.full, q[2], d:sub(q[2], q[3])) end end
    r.have = bor(r.have, band(mask, 0x1F))
end
local function n16(v) return string.char(v % 256, math.floor(v / 256) % 256) end
local function whole(d, mask) return n16(0x00D + math.floor(#d / 4) * 512) .. '\0\0' .. d:sub(5, 10) .. string.char(mask) .. d:sub(12) end
local function guess(m)                          -- a full update from what Windower knows, for parts the server hasn't sent
    local size = math.max(0, math.min(255, math.floor((m.model_size or 0) * 10 + 0.5)))
    local ok, at = pcall(function() return ('fff'):pack(m.x, m.z, m.y) end)
    local gear = {}
    for i = 1, 9 do gear[i] = n16(m.models and tonumber(m.models[i]) or 0) end
    if m.models and m.race and (m.models[1] or 0) < 256 then gear[1] = string.char((m.models[1] or 0) % 256, m.race % 256) end
    local turn = math.floor((m.heading or 0) / (2 * math.pi) * 256 + 0.5) % 256
    return '\13\54\0\0' .. n16(m.id % 65536) .. n16(math.floor(m.id / 65536)) .. n16(m.index) .. '\31' .. string.char(turn)
        .. (ok and #at == 12 and at or ('\0'):rep(12)) .. ('\0'):rep(4) .. '\50\50'
        .. string.char(math.min(100, m.hpp or 100), (m.status or 0) % 256) .. '\0\2\0\0' .. ('\0'):rep(24)
        .. n16(m.pet_index or 0) .. ('\0'):rep(5) .. string.char(size) .. ('\0'):rep(4)
        .. table.concat(gear) .. (m.name or ''):sub(1, 15) .. ('\0'):rep(18 - math.min(15, #(m.name or '')))
end
local function known(r) return r and (r.pc and r.have == 0x1F or not r.pc and r.have ~= nil) end     -- can be brought back
local function leave(r)                          -- take someone off the screen
    r.left = os.clock()
    if not r.pc then
        r.hid, r.twice, r.back, r.tries = true, 2, nil, nil
        local d = r.full or '\14\26\0\0' .. n16(r.id % 65536) .. n16(math.floor(r.id / 65536)) .. n16(r.index) .. ('\0'):rep(42)
        windower.packets.inject_incoming(0x00E, swap(d, 11, '\32'))
        return
    end
    if (r.have or 0) ~= 0x1F then                -- some of it never came: keep what Windower knows before they're gone
        local m = windower.ffxi.get_mob_by_index(r.index)
        if m and m.id == r.id and m.x then
            local d, have = r.full, r.have or 0
            r.full, r.have = pad(guess(m)), 0
            if d then merge(r, d, have) end
            r.safe = true                        -- whole enough to bring back, even if the server never answers
        end
    end
    r.hid, r.aura, r.back, r.tries, r.twice = true, false, nil, nil, 2
    windower.packets.inject_incoming(0x00D, whole(r.full or pad('\13\54\0\0' .. n16(r.id % 65536) .. n16(math.floor(r.id / 65536)) .. n16(r.index) .. '\0'), 0x20))
end
local function come_back(r, aura)
    r.hid, r.aura, r.back, r.tries = false, r.pc and aura or false, nil, nil
    if not r.pc then return windower.packets.inject_incoming(0x00E, swap(r.full, 11, string.char(r.have))) end
    windower.packets.inject_incoming(0x00D, whole(aura and no_aura(r.full) or r.full, 0x1F))
end

-- a character update from the server: remember it, and hold it back if they're hidden
function E.update(id, d)
    if #d < 48 then return end
    local uid, index, mask = u32(d, 5), u16(d, 9), d:byte(11)
    if band(mask, 0x20) ~= 0 then                -- it's leaving
        local r = E.by[index]
        if r then E.id[r.id] = nil; E.by[index] = nil end
        return
    end
    if index == E.me_index or uid == E.me_id then return end
    local now, pc = os.clock(), id == 0x00D
    local r = E.by[index]
    local new = not r or r.id ~= uid
    if new then
        if r then E.id[r.id] = nil end
        r = {id = uid, index = index, pc = pc, kind = pc and 'player' or 'npc', status = 0, claim = 0, hpp = 100, born = now}
        E.by[index], E.id[uid] = r, r
    end
    if band(mask, 2) ~= 0 then r.claim = u32(d, 45) end
    merge(r, d, mask)
    if band(mask, 4) ~= 0 then
        r.hpp, r.status = d:byte(31), d:byte(32)
        if pc then
            if #d >= 62 then r.pet = u16(d, 61) end
        else
            local f3, sub = d:byte(41), #d >= 49 and band(d:byte(49), 7) or 0
            if sub >= 2 and sub <= 4 then r.kind = 'fixed'            -- doors, lifts, ships
            elseif band(f3, 1) ~= 0 then r.kind = 'trust'
            elseif band(d:byte(33), 1) ~= 0 then r.kind = 'monster'
            elseif band(f3, 0x40) ~= 0 then r.kind = 'pet'
            elseif r.kind == 'monster' then r.kind = 'npc' end
        end
    end
    if pc and band(mask, 8) ~= 0 and #d >= 92 then r.name = d:sub(91, 106):match('^[^%z]*'):lower() end
    if not r.name then learn(r) end
    local full = band(mask, pc and 0x1F or 7) == (pc and 0x1F or 7) and known(r)
    if decide(r, now) then
        if r.hid then                            -- already gone: hold it back (the first two repeat the goodbye, to be sure)
            if (r.twice or 0) > 0 then r.twice = r.twice - 1; return swap(d, 11, '\32') end
            return true
        end
        if new and full and not E.partial then r.hid = true; return true end     -- just arriving: never gets drawn
        S.now = true                             -- on screen: gone with the next look, this frame
        return
    end
    if r.hid then
        if not full and (r.tries or 0) < 5 then S.now = true; return true end     -- due back, but this isn't all of it: come_back does it
        r.hid, r.back, r.tries = false, nil, nil
    end
    if not pc then return end
    r.aura = st.on and now >= E.peek and active('auras') or false
    return r.aura and band(mask, 4) ~= 0 and no_aura(d) or nil
end

-- Are you next to an entrance, exit or warp? E.near is its name. Zone exits, home points and guides come from entries.lua;
-- everything else is looked up by name among the NPCs that are loaded.
E.places = nil                                   -- the list by zone, read when a "near" switch is first used
function E.uses_near() for _, m in pairs(st.modes) do if m == 'near' then return true end end return false end
function E.entrance(mine)
    local was = E.near
    E.near = nil
    if mine and E.uses_near() then
        if not E.places then
            local fn = loadfile(windower.addon_path .. 'entries.lua')
            E.places = fn and fn() or {}
        end
        local best = (st.range + (was and 3 or 0)) ^ 2          -- a little further to leave than to enter, so it doesn't flicker
        for _, p in ipairs(E.places[windower.ffxi.get_info().zone] or {}) do
            local d = (p[1] - mine.x) ^ 2 + (p[2] - mine.y) ^ 2
            if d < best then best, E.near = d, p[3] end
        end
        local now = os.clock()
        if not E.gates or now - E.gates.at > 10 then
            E.gates = {at = now}
            for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
                if m.is_npc ~= false and m.spawn_type ~= 16 and m.index < 1024 and m.name and is_entry(m.name:lower()) then E.gates[#E.gates + 1] = m.index end
            end
        end
        for _, i in ipairs(E.gates) do
            local m = windower.ffxi.get_mob_by_index(i)
            if m and m.valid_target and m.distance and m.distance < best then best, E.near = m.distance, m.name end
        end
    end
    if was ~= E.near then W.dirty = true; if not was or not E.near then E.look_at = 0 end end
end

function E.party()
    local p = windower.ffxi.get_player()
    if not p then return end
    E.me_id, E.me_index = p.id, p.index
    if E.fighting ~= (p.status == 1) then E.look_at = 0 end
    E.fighting, E.event = p.status == 1, p.status == 4
    local ids, names, pets = {[p.id] = true}, {}, {}
    if p.pet_index and p.pet_index > 0 then pets[p.pet_index] = true end
    for _, m in pairs(windower.ffxi.get_party() or {}) do
        if type(m) == 'table' and m.name then
            names[m.name:lower()] = true
            if m.mob then
                ids[m.mob.id] = true
                if m.mob.pet_index and m.mob.pet_index > 0 then pets[m.mob.pet_index] = true end
            end
        end
    end
    local mine = windower.ffxi.get_mob_by_index(p.index)
    if mine and mine.pet_index and mine.pet_index > 0 then pets[mine.pet_index] = true end
    for _, r in pairs(E.by) do
        if r.pc and r.pet and r.pet > 0 and r.name and (ids[r.id] or names[r.name] or E.mates[r.name]) then pets[r.pet] = true end
    end
    E.ours, E.our_names, E.our_pets = ids, names, pets
    E.entrance(mine)
    local t = windower.ffxi.get_mob_by_target('t')
    E.target = t and t.index or nil
end

function E.sweep(now)                            -- anyone whose place on the lists changed since their last update
    E.party()
    local looked, sent, asked, count, total, wait = 0, 0, 0, {}, 0, false
    local aura = st.on and now >= E.peek and active('auras') or false
    for _, r in pairs(E.by) do
        if not r.name and looked < 60 then looked = looked + 1; learn(r) end
        local cat = decide(r, now)
        if sent < 80 then
            if cat and not r.hid then
                sent = sent + 1; leave(r)
            elseif not cat and r.hid then
                if known(r) or (r.tries or 0) >= 2 and now >= r.back and r.safe then sent = sent + 1; come_back(r, aura)
                else                             -- some of it never came: ask the server, 1.5 seconds each time
                    wait = true
                    if now >= (r.back or 0) and asked < 12 then
                        asked = asked + 1
                        r.back, r.tries = now + 1.5, (r.tries or 0) + 1
                        E.request(r.index)
                    end
                end
            elseif r.pc and not cat and aura ~= (r.aura or false) and band(r.have or 0, 4) ~= 0 then
                sent, r.aura = sent + 1, aura
                windower.packets.inject_incoming(0x00D, whole(aura and no_aura(r.full) or r.full, 4))
            end
        end
        if r.hid and cat then count[cat] = (count[cat] or 0) + 1; total = total + 1 end
    end
    E.more, E.wait = sent >= 80, wait           -- wait: someone is still to come back
    if total ~= E.total then W.dirty = true end
    for _, c in ipairs(CATS) do if count[c[1]] ~= E.count[c[1]] then W.dirty = true end end
    E.count, E.total = count, total
end

-- Loaded in the middle of a zone: the full updates of whoever was already there went by before we were listening, and
-- someone standing still may not send another for a long time. So: ask the server for them, one at a time, with the
-- request the game itself uses. Players don't have to wait for the answer to be hidden, only to come back.
E.asked = {}                                     -- index -> how often the server was asked
function E.ask(now)
    if not st.on or now < E.peek then return end
    if now >= (E.look_at or 0) then
        E.look_at, E.queue = now + 5, {}
        local any = E.busy()
        for _, m in pairs(any and windower.ffxi.get_mob_array() or {}) do
            local r = E.by[m.index]
            if m.valid_target and r and r.id == m.id and r.hid and now - (r.left or 0) > 3 then r.hid = false; S.now = true end     -- should be gone, but isn't: again
            if m.valid_target and m.id ~= E.me_id and not (r and r.id == m.id and known(r)) then
                local s = m.spawn_type
                local kind = m.index >= 1024 and m.index < 1792 and 'player' or s == 14 and 'trust' or s == 16 and 'monster' or s == 34 and 'fixed' or 'npc'
                local try = {id = m.id, index = m.index, pc = kind == 'player', kind = kind, name = (m.name or ''):lower(),
                    status = m.status or 0, claim = m.claim_id or 0, hpp = m.hpp or 100, pet = m.pet_index, born = 0}
                if decide(try, now) then
                    if (E.asked[m.index] or 0) < 2 then E.queue[#E.queue + 1] = m.index end
                    if not (r and r.id == m.id) then
                        E.by[m.index], E.id[m.id] = try, try
                        S.now = true
                    end
                end
            end
        end
        return
    end
    if not E.queue or #E.queue == 0 or now < (E.ask_at or 0) then return end
    E.ask_at = now + 0.2
    E.request(table.remove(E.queue))
end
function E.request(i)
    if known(E.by[i]) then return end
    E.asked[i] = (E.asked[i] or 0) + 1
    windower.packets.inject_outgoing(0x016, ('IHH'):pack(0x416, i, 0))
end

-- E.ids: id -> name of single monsters/NPCs hidden with //van <t>. Their ids only mean something in this zone, so the
-- list goes when you zone (a monster that pops again in the same spot keeps its id, so it stays hidden until then)
E.ids = {}
E.only = nil                                     -- {ids = {id = name}, names = {name = true}}: //van only, until you zone
function E.clear() E.by, E.id, E.count, E.total, E.queue, E.partial = {}, {}, {}, 0, nil, false; E.gates, E.near, E.asked, E.ids = nil, nil, {}, {}
    if E.only then E.only = nil; msg('Only: off (you changed zone).') end
    W.dirty = true end
function E.busy() return next(st.modes) or next(st.hide) or next(E.ids) or E.only end     -- anything to hide at all
function E.show_all()                            -- put everyone back (unloading)
    for _, r in pairs(E.by) do if r.hid and r.full and (known(r) or r.safe) then come_back(r, false) end end
end

-- an attack or spell by a stranger that doesn't touch your alliance
function E.stranger(d)
    if #d < 12 then return false end
    local r = E.id[u32(d, 6)]
    if not r or (r.kind ~= 'player' and r.kind ~= 'trust' and r.kind ~= 'pet') then return false end
    if E.ours[r.id] or E.our_pets[r.index] or r.index == E.target then return false end
    if r.name and (E.our_names[r.name] or E.mates[r.name] or in_list(st.keep, r.name)) then return false end
    local ok, act = pcall(windower.packets.parse_action, d)
    if not ok or type(act) ~= 'table' then return false end
    for _, t in pairs(act.targets or {}) do
        local tr = E.id[t.id]
        if E.ours[t.id] or (tr and (tr.index == E.target or E.our_pets[tr.index] or E.ours[tr.claim])) then return false end
    end
    return true
end
-- an attack or spell by someone hidden by name (//van <name>): their effects go too, even with "Others' attacks" on Show
function E.by_name(d)
    if #d < 12 then return false end
    local r = E.id[u32(d, 6)]
    return r and r.hid and r.name and in_list(st.hide, r.name) or false
end

windower.register_event('incoming chunk', function(id, original, modified, injected, blocked)
    if not st or injected then return end
    if id == 0x00D or id == 0x00E then
        if not blocked then return E.update(id, modified) end
    elseif id == 0x028 then
        if not blocked and st.on and os.clock() >= E.peek and (active('effects') or E.by_name(original)) and E.stranger(original) then return true end
    elseif id == 0x00A or id == 0x00B then E.clear() end
end)

----------------------------------------------------------------------------- your other characters
local function say(...) windower.send_ipc_message(table.concat({'vanish', ...}, '|')) end
local function join(t) local o = {}; for k, v in pairs(t) do o[#o + 1] = v == true and k or (k .. '=' .. v) end; table.sort(o); return table.concat(o, ';') end
local function split(s) local o = {}; for n in (s or ''):gmatch('[^;]+') do local k, v = n:match('^([^=]+)=(.+)$'); o[k or n] = v or true end; return o end
local function nice(n) return (n:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)) end
function S.sync(skip, all)                       -- also what AddonManager's //adm sync runs; skip: more names to leave out
    local sk = {}                                -- all: even the ones chosen to be left out
    if not all then for n in pairs(st.skip) do sk[#sk + 1] = n end table.sort(sk) end
    for n in (skip or ''):gmatch('[^%s,]+') do if all or not st.skip[n:lower()] then sk[#sk + 1] = n:lower() end end
    say('look', st.x, st.y, 10, st.theme, st.on and 1 or 0, join(st.modes), join(st.keep), join(st.hide), st.range, join(st.entries),
        table.concat(sk, ','), st.scale, st.party and 1 or 0, st.mine and 1 or 0, st.useful and 1 or 0)
    msg('Sent this window\'s place, size, theme, switches and name lists to your other characters'
        .. (#sk > 0 and (' (not ' .. table.concat(sk, ', '):gsub('%a+', nice) .. ')') or '') .. '.')
end
local run, changed                               -- the commands, below
windower.register_event('ipc message', function(m)
    if not st or m:sub(1, 7) ~= 'vanish|' then return end
    local f = {}
    for p in (m .. '|'):gmatch('([^|]*)|') do f[#f + 1] = p end
    if f[2] == 'hello' or f[2] == 'here' then
        if f[3] then E.mates[f[3]] = true end
        if f[2] == 'hello' then say('here', me:lower()) end
    elseif f[2] == 'bye' then E.mates[f[3] or ''] = nil
    elseif f[2] == 'do' then run(f[3])
    elseif f[2] == 'look' then
        for n in (f[13] or ''):gmatch('[^,]+') do if me and n == me:lower() then return end end   -- left out of this sync
        st.x, st.y = tonumber(f[3]) or st.x, tonumber(f[4]) or st.y
        if f[17] then st.scale, st.party, st.mine, st.useful = tonumber(f[14]) or st.scale, f[15] == '1', f[16] == '1', f[17] == '1' end
        st.theme, st.on = themes[f[6]] and f[6] or st.theme, f[7] == '1'
        st.modes, st.keep, st.hide = split(f[8]), split(f[9]), split(f[10])
        st.range, st.entries = tonumber(f[11]) or st.range, split(f[12]); E.gates = nil
        S.save(); S.load(); W.dirty = true; S.now = true
    end
end)

----------------------------------------------------------------------------- the window (gui.lua draws it)
local C = {GREEN = {130, 235, 130}, RED = {255, 95, 95}, GOLD = {255, 218, 110}, BLUE = {130, 205, 255}, GREY = {165, 165, 170},
    WHITE = {240, 240, 240}, DIM = {125, 125, 135}}
local DEMO = {players = 42, npcs = 18, trusts = 9, pets = 6, dead = 3, claimed = 5}
local DEMO_MODES = {players = 'on', npcs = 'on', trusts = 'on', pets = 'near', dead = 'on', claimed = 'fight', auras = 'on'}
local DEMO_NAMES = {{'kupo stall*', 'hide'}, {'moguta', 'hide'}, {'tarumaru', 'keep'}, {'odd old door', 'entries'}}
local CHOICE = {{nil, 'Show', C.WHITE, 'Always shown'}, {'on', 'Hide', C.GREEN, 'Always hidden'}, {'fight', 'Fights', C.GOLD, 'Hidden only while you fight'},
    {'near', 'Near', C.BLUE, 'Hidden only near an entrance, exit, conflux or warp'}}
local U = W.U
local DEMO_MATES, DEMO_SKIP = {'alpaca', 'bomkin', 'cactua', 'dhalia', 'moguta'}, {bomkin = true}
function W.mates()                               -- your other characters: the ones that answered, and any left out before
    if W.demo then return DEMO_MATES end
    local t, l = {}, {}
    for n in pairs(E.mates) do t[n] = true end
    for n in pairs(st.skip) do t[n] = true end
    t[me:lower()] = nil
    for n in pairs(t) do l[#l + 1] = n end
    table.sort(l)
    return l
end
local WIDE, HIGH = 400, 396
W.tab, W.scroll = 'hide', 0

function W.names()
    if W.demo then return DEMO_NAMES end
    local l = {}
    for _, k in ipairs({'hide', 'keep', 'entries'}) do
        local t = {}
        for n in pairs(st[k]) do t[#t + 1] = n end
        table.sort(t)
        for _, n in ipairs(t) do l[#l + 1] = {n, k} end
    end
    local t = {}
    for id, n in pairs(E.ids) do t[#t + 1] = {nice(n) .. ' #' .. id, 'ids', id} end
    table.sort(t, function(a, b) return a[1] < b[1] end)
    for _, q in ipairs(t) do l[#l + 1] = q end
    if E.only then
        t = {}
        for id, n in pairs(E.only.ids) do t[#t + 1] = {nice(n) .. ' #' .. id, 'only', id} end
        for n in pairs(E.only.names) do t[#t + 1] = {nice(n), 'only', n} end
        table.sort(t, function(a, b) return a[1] < b[1] end)
        for _, q in ipairs(t) do l[#l + 1] = q end
    end
    return l
end
function W.draw(d)
    local ws = windower.get_windower_settings()
    local th = themes[st.theme]
    local bg, bcol = th[1], th[2] or {150, 160, 180}
    local tile, edge = U.mix(bg, bcol, 0.13), U.mix(bg, bcol, 0.34)
    local hov, soft = U.mix(bg, bcol, 0.27), U.mix(bcol, {255, 255, 255}, 0.35)
    local deep = U.mix(bg, {0, 0, 0}, 0.35)
    local modes, count = W.demo and DEMO_MODES or st.modes, W.demo and DEMO or E.count
    local on, now = W.demo or st.on, os.clock()
    local function button(x, y, w, h, name, s, act, lit, col, tip)
        local hot = d.over(name)
        d.fill(x, y, w, h, (hot or lit) and bcol or edge)
        d.fill(x, y, w, h, (hot or lit) and hov or tile, 1)
        d.lab(x + w / 2, y + h / 2, s, 9, col or C.WHITE, 'c')
        d.hit(x, y, w, h, name, act, tip)
    end
    local function live(f) return function() if not W.demo then f(); changed() end end end

    ---- title
    d.lab(14, 16, 'Vanish', 12, C.GOLD)
    d.lab(84, 17, (W.demo and 83 or E.total) .. ' hidden now', 9, soft)
    button(WIDE - 112, 5, 62, 22, 'power', on and 'ON' or 'OFF', function() run('toggle') end, on, on and C.GREEN or C.RED, 'Everything on or off. Your choices are kept')
    button(WIDE - 36, 5, 26, 22, 'close', 'x', function() W.shut() end, false, d.over('close') and C.RED or C.WHITE, 'Close')

    ---- tabs: the open one joins the page under it
    local y0 = 64
    d.fill(8, y0, WIDE - 16, 266, edge)
    d.fill(8, y0, WIDE - 16, 266, deep, 1)
    for i, t in ipairs({{'hide', 'Who to hide'}, {'names', 'Names'}, {'options', 'Options'}}) do
        local x, open = 14 + (i - 1) * 112, W.tab == t[1] or (W.tab == 'copy' and t[1] == 'options')
        d.fill(x, open and 38 or 41, 108, open and 27 or 24, edge)
        d.fill(x + 1, open and 39 or 42, 106, open and 27 or 21, open and deep or d.over('tab' .. t[1]) and hov or tile)
        d.lab(x + 54, 53, t[2], 9, open and C.GOLD or soft, 'c')
        d.hit(x, 38, 108, 26, 'tab' .. t[1], function() W.tab, W.scroll, W.dirty = t[1], 0, true end)
    end

    if W.tab == 'hide' then
        for i, c in ipairs(CATS) do
            local y, key, m = y0 + 8 + (i - 1) * 28, c[1], modes[c[1]]
            d.fill(14, y, WIDE - 28, 25, (d.over('row' .. key) or (W.hover or ''):sub(1, #key + 1) == key .. '/') and hov or tile)
            d.hit(14, y, WIDE - 28, 25, 'row' .. key, nil, c[3])
            d.lab(22, y + 12.5, c[2], 9, m and C.WHITE or C.GREY)
            if (count[key] or 0) > 0 then d.lab(188, y + 12.5, tostring(count[key]), 9, C.GREEN, 'r') end
            d.fill(196, y + 2, 186, 21, edge)
            d.fill(196, y + 2, 186, 21, deep, 1)
            for j, q in ipairs(CHOICE) do
                local x, is, name = 197 + (j - 1) * 46, m == q[1], key .. '/' .. j
                if is or d.over(name) then d.fill(x, y + 3, 46, 19, is and (on and U.mix(bg, q[3], 0.36) or edge) or hov) end
                d.lab(x + 23, y + 12.5, q[2], 8, is and (on and q[3] or C.GREY) or C.DIM, 'c')
                d.hit(x, y + 2, 46, 21, name, live(function() st.modes[key] = q[1] end), c[2] .. ': ' .. q[4]:sub(1, 1):lower() .. q[4]:sub(2))
            end
        end
        button(8, 338, 124, 25, 'all', 'Hide everyone', live(function() for _, c in ipairs(ALL) do st.modes[c] = 'on' end; st.on = true end), false, nil,
            'Players, NPCs, trusts and pets. Options says who stays')
        button(138, 338, 124, 25, 'none', 'Show everyone', live(function() st.modes = {} end), false, nil, 'Every line back to Show')
        local peek = now < E.peek
        button(268, 338, 124, 25, 'peek', peek and ('Back in %d'):format(math.ceil(E.peek - now)) or 'Peek 10 seconds', function() run('peek') end, peek,
            peek and C.GOLD or nil, 'Everyone back for a moment')
    elseif W.tab == 'names' then
        local l, show = W.names(), 9
        W.scroll = U.clamp(W.scroll, 0, math.max(0, #l - show))
        local what = {hide = {'always hidden', C.GREEN}, keep = {'never hidden', C.GOLD}, entries = {'an entrance', C.BLUE},
            ids = {'this one, this zone', C.GREEN}, only = {'only monster shown', C.BLUE}}
        for i = 1, show do
            local q = l[i + W.scroll]
            if q then
                local y = y0 + 8 + (i - 1) * 28
                d.fill(14, y, WIDE - 28, 25, tile)
                d.lab(22, y + 12.5, U.cut(q[1], 9, 190), 9, C.WHITE)
                d.lab(WIDE - 56, y + 12.5, what[q[2]][1], 8, what[q[2]][2], 'r')
                button(WIDE - 44, y + 2, 26, 21, 'del' .. q[2] .. q[1], 'x', live(function()
                        if q[2] == 'ids' then E.ids[q[3]] = nil
                        elseif q[2] == 'only' then E.only_drop(q[3]) else st[q[2]][q[1]] = nil; E.gates = nil end
                    end), false,
                    d.over('del' .. q[2] .. q[1]) and C.RED or C.WHITE, 'Take it off the list')
            end
        end
        if #l == 0 then
            d.lab(WIDE / 2, y0 + 110, 'No names yet.', 10, C.GREY, 'c')
            d.lab(WIDE / 2, y0 + 134, 'Target someone and use the buttons below,', 9, C.DIM, 'c')
            d.lab(WIDE / 2, y0 + 152, 'or type //van name <name>. * means anything.', 9, C.DIM, 'c')
        end
        button(8, 338, 124, 25, 'nhide', 'Hide my target', live(function() run('<t>') end), false, nil,
            'Players by name; a monster just that one, until you zone')
        button(138, 338, 124, 25, 'nkeep', 'Keep my target', live(function() run('keep') end), false, nil, 'Never hide the one you have targeted')
        button(268, 338, 124, 25, 'nentry', 'It\'s an entrance', live(function() run('entry add') end), false, nil, '"Near" starts at your target too')
    elseif W.tab == 'copy' then
        local l, show, skip = W.mates(), 8, W.demo and DEMO_SKIP or st.skip
        W.scroll = U.clamp(W.scroll, 0, math.max(0, #l - show))
        d.lab(22, y0 + 18, 'Copy this window\'s setup to:', 9, soft)
        for i = 1, show do
            local n = l[i + W.scroll]
            if n then
                local y = y0 + 34 + (i - 1) * 28
                d.fill(14, y, WIDE - 28, 25, tile)
                d.lab(22, y + 12.5, nice(n), 9, skip[n] and C.GREY or C.WHITE)
                if not W.demo and not E.mates[n] then d.lab(200, y + 12.5, 'not on now', 8, C.DIM, 'r') end
                for j, v in ipairs({{false, 'Copy', C.GREEN}, {true, 'Leave out', C.GOLD}}) do
                    local x, is, name = 210 + (j - 1) * 86, (skip[n] or false) == v[1], 'who' .. n .. j
                    d.fill(x, y + 2, 86, 21, edge)
                    d.fill(x, y + 2, 86, 21, is and U.mix(bg, v[3], 0.36) or d.over(name) and hov or deep, 1)
                    d.lab(x + 43, y + 12.5, v[2], 8, is and v[3] or C.DIM, 'c')
                    d.hit(x, y + 2, 86, 21, name, function() if not W.demo then st.skip[n] = v[1] or nil; S.later() end end,
                        nice(n) .. (v[1] and ' keeps its own setup' or ' gets this window\'s setup'))
                end
            end
        end
        if #l == 0 then
            d.lab(WIDE / 2, y0 + 110, 'No other characters yet.', 10, C.GREY, 'c')
            d.lab(WIDE / 2, y0 + 134, 'They show up here once Vanish is loaded on them.', 9, C.DIM, 'c')
        end
        button(8, 338, 188, 25, 'copynow', 'Copy now', function() if not W.demo then S.sync() end; W.tab = 'options' end, false, C.GREEN, 'Your choice is remembered for next time')
        button(204, 338, 188, 25, 'copyback', 'Back', function() W.tab = 'options' end, false, nil, 'Back to the options, without copying')
    else
        local y = y0 + 8
        local function line(s, tip)
            d.fill(14, y, WIDE - 28, 28, tile)
            d.lab(22, y + 14, s, 9, C.WHITE)
            d.hit(14, y, WIDE - 28, 28, 'line' .. s, nil, tip)
        end
        for _, q in ipairs({{'party', 'Party and alliance', 'Hidden ones can\'t be cured or followed!'},
            {'mine', 'My other characters', 'Your characters in other windows'},
            {'useful', 'Useful NPCs', 'Moogles, ???, field manuals... Entrances always stay'}}) do
            line(q[2], q[3])
            for j, v in ipairs({{true, 'Always show', C.GREEN}, {false, 'Hide too', C.GOLD}}) do
                local x, is, name = 210 + (j - 1) * 86, st[q[1]] == v[1], q[1] .. '=' .. j
                d.fill(x, y + 3, 86, 22, edge)
                d.fill(x, y + 3, 86, 22, is and U.mix(bg, v[3], 0.36) or d.over(name) and hov or deep, 1)
                d.lab(x + 43, y + 14, v[2], 8, is and v[3] or C.DIM, 'c')
                d.hit(x, y + 3, 86, 22, name, live(function() st[q[1]] = v[1] end), q[3])
            end
            y = y + 33
        end
        local function step(s, tip, value, less, more, l, r)
            line(s, tip)
            button(210, y + 3, 28, 22, s .. '-', l or '-', less, false, nil, tip)
            d.lab(296, y + 14, value, 9, soft, 'c')
            button(354, y + 3, 28, 22, s .. '+', r or '+', more, false, nil, tip)
            y = y + 33
        end
        step('Entrance distance', 'How close "Near" means', st.range .. ' yalms', function() st.range = math.max(5, st.range - 1); changed() end,
            function() st.range = math.min(50, st.range + 1); changed() end)
        step('Window size', 'Or Ctrl + wheel over the window', U.round(st.scale * 100) .. '%', function() W.size(-0.05) end, function() W.size(0.05) end)
        step('Colours', '//adm theme changes all your addons at once', st.theme, function() run('theme prev') end, function() run('theme next') end, '<', '>')
        local out = {}
        for n in pairs(W.demo and {} or st.skip) do out[#out + 1] = nice(n) end
        button(8, 338, 188, 25, 'sync', #out == 0 and 'Copy to my other characters' or #out == 1 and 'Copy to all but ' .. out[1] or ('Copy to all but %d'):format(#out),
            function() if not W.demo then S.sync() end end, false, nil, 'Right-click: choose who gets it and who doesn\'t')
        button(204, 338, 188, 25, 'center', 'Middle of the screen', function() run('center') end, false, nil, 'Put the window back in the middle')
    end

    ---- the line at the bottom
    local tip = W.tip()
    local say = tip or W.demo and 'Demo: nothing here is real.' or E.only and 'Only showing: ' .. E.only_text() or E.near and 'Near: ' .. E.near or 'Drag to move. Ctrl + wheel: size. Esc: close.'
    d.lab(14, 380, U.cut(say, 9, WIDE - 28), 9, tip and soft or C.DIM)
    local k = math.min(st.scale, (ws.ui_y_res - 4) / HIGH, (ws.ui_x_res - 4) / WIDE)
    return {w = WIDE, h = HIGH, x = st.x, y = st.y, k = k, bg = bg, bcol = bcol, bar = U.mix({0, 0, 0}, bcol, 0.26), bw = th[2] and math.max(1, U.round(2 * k)) or 1, top = 32}
end
function W.moved(x, y) st.x, st.y = x, y end
W.newer = ontop.newer
function W.size(by)
    local n = U.clamp(U.round((st.scale + by) * 100) / 100, 0.6, 2)
    if n == st.scale then return end
    if W.geo then st.x, st.y = U.round(W.geo.x + (W.geo.w - WIDE * n) / 2), W.geo.y end       -- grows around its middle
    st.scale = n; S.later(); W.dirty = true
end
function W.open_up()
    if not st.open then st.open = true; S.later() end
    W.show(); ontop.focus()
end
function W.shut(keep)
    W.close(); ontop.release()
    if st and not keep then st.open = false; S.later() end
end

local ctrl, esc = false, false
windower.register_event('keyboard', function(dik, down, flags, blocked)
    if dik == 29 or dik == 157 then ctrl = down end
    if dik ~= 1 then return end                  -- Esc closes the window if it's the last thing you opened or clicked; the game doesn't see it
    if not down then local mine = esc; esc = false; return mine or nil end
    if esc then return true end                  -- (held down)
    if blocked or not st or not W.open or not W.revealed or not ontop.focused() or windower.ffxi.get_info().chat_open then return end
    esc = true
    W.shut()
    return true
end)
windower.register_event('mouse', ontop.wrap(function(t, x, y, delta, blocked)
    if not st or not W.open or not W.geo then return end
    if t == 3 then t = 1 end                     -- the second press of a double-click
    if W.drag then
        if t == 0 then
            if not W.ghosting and (math.abs(x - W.drag.x0) > 3 or math.abs(y - W.drag.y0) > 3) then W.ghost_on() end
            if W.ghosting then W.ghost_move(x - W.drag.dx, y - W.drag.dy) end
        elseif t == 2 then
            local moved = W.ghosting
            W.drag = nil
            if moved then W.ghost_off(); S.later() end
        end
        return true
    end
    if blocked then return end
    if t == 2 and W.press then                   -- a click counts where it was pressed and let go
        local was, h = W.press, W.hit(x, y)
        W.press = nil
        if h and h.name == was and h.act then h.act(); W.dirty = true end
        return true
    end
    if not U.inside(W.geo, x, y) then
        if t == 0 and W.hover then W.hover = nil; W.dirty = true end
        return
    end
    local h = W.hit(x, y)
    if t == 0 then
        local name = h and h.name or 'window'
        if name ~= W.hover then W.hover = name; W.dirty = true end
        return                                   -- (the game still sees the move, so its cursor keeps up)
    elseif t == 1 then
        if h and h.act then W.press = h.name
        else W.drag = {dx = x - W.geo.x, dy = y - W.geo.y, x0 = x, y0 = y} end      -- anywhere else: move the window
    elseif t == 4 then                           -- right-click: who gets a copy; on that page, back
        if h and h.name == 'sync' then W.tab, W.scroll, W.dirty = 'copy', 0, true; say('hello', me:lower())
        elseif W.tab == 'copy' then W.tab, W.dirty = 'options', true end
    elseif t == 10 then
        if ctrl then W.size(delta > 0 and 0.05 or -0.05)
        elseif W.tab == 'names' or W.tab == 'copy' then W.scroll = math.max(0, W.scroll + (delta > 0 and -1 or 1)); W.dirty = true
        else return end                          -- a plain wheel still zooms the camera
    end
    return true
end, {
    windows = function() return st and W.open and W.geo and W.revealed and {W.geo} or nil end,
    busy = function() return W.drag or W.press end,
    raise = function() W.raise() end,
}))

----------------------------------------------------------------------------- every frame
local last = {sweep = 0, draw = 0}
windower.register_event('prerender', function()
    if not st then return end
    local now = os.clock()
    if S.due and now >= S.due then S.save() end
    if E.peek > 0 and now >= E.peek then E.peek = 0; S.now = true; W.dirty = true end
    -- 4 looks a second in the window you're playing, 1 in the others; right away after a change
    local gap = (not windower.has_focus or windower.has_focus()) and 0.25 or 1
    if S.now or (E.more and now - last.sweep > 0.05) or now - last.sweep >= gap then
        S.now, last.sweep = nil, now
        if E.busy() or E.total > 0 or E.more or E.wait then E.sweep(now) elseif not E.me_id then E.party() end
    end
    E.ask(now)
    if E.peek > 0 and now - last.draw > 0.5 then last.draw, W.dirty = now, true end
    W.tick(now)
end)
-- (leaving a fight or a target shouldn't wait for the next look)
windower.register_event('status change', function() S.now = true end)

----------------------------------------------------------------------------- start / stop
local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    S.load(); E.clear(); E.me_id = nil
    if not W.sm and (tonumber(st.sm.cw) or 0) > 0.1 and st.sm.lh and st.sm.step then      -- how big a background's characters are, measured another time
        W.sm = {}; for k, v in pairs(st.sm) do W.sm[k] = v end
    end
    W.on_measured = function() if st then st.sm = {}; for k, v in pairs(W.sm) do st.sm[k] = v end; S.later() end end
    E.partial, E.look_at = not name, 0
    E.mates = {}
    say('hello', me:lower())
    S.now = true
    if st.open then W.open_up() end
end
local function stop()
    if not st then return end
    say('bye', me:lower()); S.save()
    W.demo = false; W.shut(true); E.clear()
    st, me = nil, nil
end
windower.register_event('load', function() if windower.ffxi.get_info().logged_in then start() end end)
windower.register_event('login', function(name) coroutine.schedule(function() if not st then start(name) end end, 2) end)
windower.register_event('logout', stop)
windower.register_event('unload', function() if st then E.show_all() end; stop(); W.destroy() end)

----------------------------------------------------------------------------- commands
local HELP = {
    '//van                          open or close the window',
    '//van on | off | toggle        everything on or off (your choices are kept)',
    '//van hide players             also: npcs, trusts, pets, dead, claimed, mobs, auras, effects, all',
    '//van hide players fight       only while you\'re fighting',
    '//van hide players near        only when you\'re close to an entrance, exit, conflux or warp',
    '//van show players             bring them back (show all = hide nothing)',
    '//van players                  switch one between hide and show',
    '//van only <t>|<ID>|<name>     hide every monster but these, until you zone. Add more, e.g. a placeholder\'s ID',
    '                               and the NM\'s name. //van only off  //van only list',
    '//van focus                    in fights, only your alliance and its monsters (again to undo)',
    '//van entry                    players, trusts and pets near entrances (again to undo)',
    '//van entry range <yalms>      how close (15)     //van entry add|remove <name>  (no name: your target)',
    '//van peek [seconds]           show everyone for a moment (10)',
    '//van <name>                   hide someone near you (again to show them). The start of the name is enough',
    '//van <t>                      hide your target: players by name; a monster just that one, until you zone',
    '                               (gone once you target something else; //van <name> brings them back)',
    '//van name <name>              hide one by name, * = anything (no name: your target)',
    '//van keep <name>              never hide that name (no name: your target)',
    '//van forget <name>            take a name off both lists     //van list   see them',
    '//van party|mine|useful show|hide   your party, your other characters, Moogles and such: always show, or hide too',
    '//van check                    what it sees right now, if someone isn\'t hiding',
    '//van everyone <command>       run it on all your characters, e.g. //van everyone hide players',
    '//van theme <name>|next|prev   //van size <60-200>   //van center   //van sync [except <names> | all]   //van demo',
}
function changed() S.later(); S.now = true; W.dirty = true; E.look_at = 0 end
local function cat_of(w) w = (w or ''):lower(); return CAT[w] and w or ALIAS[w] end
local MODE = {on = 'on', hide = 'on', fight = 'fight', fights = 'fight', combat = 'fight', off = false, show = false,
    near = 'near', entry = 'near', entrance = 'near', entrances = 'near', warp = 'near', warps = 'near'}
local function set(c, mode)
    st.modes[c] = mode or nil
    msg(('%s: %s'):format(CAT[c][2], mode == 'on' and 'hidden' or mode == 'fight' and 'hidden while you fight' or mode == 'near' and ('hidden within ' .. st.range .. ' yalms of an entrance or warp') or 'shown')
        .. ((mode and not st.on) and '  (Vanish is off: //van on)' or ''))
    if c == 'mobs' and mode then msg('Careful: hidden monsters are still there and still aggro.') end
    changed()
end
-- <t> (or t / target) means your target. Windower may hand it over already turned into the target's id number, so a
-- number that is someone's id counts too
local TARGET = {['<t>'] = true, t = true, target = true, ['<target>'] = true}
local function target_name()
    local t = windower.ffxi.get_mob_by_target('t')
    return t and t.name and t.name ~= '' and t.name:lower() or nil, t
end
local function as_target(word)                   -- the name, if this word means a target; false if it doesn't
    word = (word or ''):lower()
    if TARGET[word] then return target_name() or nil end
    local id = word:match('^%d+$') and tonumber(word)
    if id and id > 0 then
        local m = windower.ffxi.get_mob_by_id(id)
        if m and m.name and m.name ~= '' then return m.name:lower() end
        return nil
    end
    return false
end
local function named(rest)
    if rest == '' then return (target_name()) end
    local n = as_target(rest)
    if n ~= false then return n end
    return (rest:lower():gsub('[|;=]', ''))
end
-- //van only: the list of monsters still shown
function E.only_text()
    local o = {}
    for id, n in pairs(E.only.ids) do o[#o + 1] = nice(n) .. ' #' .. id end
    for n in pairs(E.only.names) do o[#o + 1] = nice(n) end
    table.sort(o)
    return table.concat(o, ', ')
end
function E.only_drop(key)                        -- an id or a name off the list; empty list: Only is off
    if not E.only then return end
    E.only.ids[key], E.only.names[key] = nil, nil
    if not next(E.only.ids) and not next(E.only.names) then E.only = nil; msg('Only: off. Every monster is back.') end
end
-- someone around you called this, or whose name starts with it (3 letters or more, and only one such name):
-- players, trusts, pets and NPCs, not monsters or doors
local function nearby(word)
    word = (word or ''):lower()
    if word == '' then return nil, 0, nil end
    local exact, starts, many, mob = nil, {}, 0, {}
    for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
        if m.name and m.name ~= '' and m.id ~= E.me_id and m.spawn_type ~= 16 and m.spawn_type ~= 34 then
            local n = m.name:lower()
            if n == word then exact = n; mob[n] = m
            elseif #word >= 3 and n:sub(1, #word) == word and not starts[n] then starts[n] = true; many = many + 1; mob[n] = m end
        end
    end
    if exact then return exact, 1, mob[exact] end
    if many == 1 then local n = next(starts); return n, 1, mob[n] end
    return nil, many, nil
end
-- why a name on the hide list is still on screen, if it is
local function still_shown(n)
    local _, _, m = nearby(n)
    if not m or m.name:lower() ~= n then return end
    if (E.ours[m.id] or E.our_names[n]) and st.party then msg(nice(n) .. ' is in your party or alliance, so stays. (//van party hide changes that)')
    elseif E.mates[n] and st.mine then msg(nice(n) .. ' is one of your characters, so stays. (//van mine hide changes that)')
    elseif m.index == E.target or select(2, target_name()) and select(2, target_name()).index == m.index then
        msg(nice(n) .. ' vanishes once you target something else.') end
end
function run(line)
    line = (line or ''):gsub('^%s+', ''):gsub('%s+$', '')
    local cmd, rest = line:match('^(%S*)%s*(.*)$')
    cmd = cmd:lower()
    local a1, a2 = rest:match('^(%S*)%s*(%S*)')
    a1, a2 = a1:lower(), a2:lower()
    local tn = cmd ~= '' and as_target(cmd)
    if (cmd == 'name' or cmd == 'hide') and a1 ~= '' and as_target(a1) ~= false then tn = as_target(a1) end    -- //van hide <t> too
    if tn ~= false and tn ~= nil and tn ~= '' then     -- //van <t>: hide your target (they go once you target something else)
        local word = (cmd == 'name' or cmd == 'hide') and a1 or cmd
        local m = TARGET[word] and select(2, target_name()) or windower.ffxi.get_mob_by_id(tonumber(word) or 0)
        -- monsters, and NPCs that share their name with another one here: just this one, by its id
        local single = m and m.name and m.name:lower() == tn and (m.spawn_type == 16 or m.is_npc and not (function()
            for _, o in pairs(windower.ffxi.get_mob_array() or {}) do
                if o.id ~= m.id and o.spawn_type ~= 16 and o.name == m.name then return false end
            end
            return true
        end)())
        if not single then return run('name ' .. tn) end
        E.ids[m.id] = tn
        msg(nice(tn) .. ' (just this one) is hidden until you leave the zone. It vanishes once you target something else.')
        if not st.on then msg('(Vanish is off: //van on)') end
        changed()
        return
    elseif tn == nil then return msg('Target someone first, then //van <t>.') end
    if cmd == '' or cmd == 'gui' or cmd == 'window' then if W.open then W.shut() else W.open_up() end
    elseif cmd == 'on' or cmd == 'off' or cmd == 'toggle' then
        if cmd == 'toggle' then st.on = not st.on else st.on = cmd == 'on' end
        E.peek = 0
        msg(st.on and 'On.' or 'Off: everyone is shown.'); changed()
    elseif cmd == 'hide' or cmd == 'show' then
        if a1 == 'all' or a1 == '' then
            if cmd == 'show' then st.modes = {}; msg('Nothing is hidden now' .. (next(st.hide) and ', except your name list (//van list).' or '.')); changed()
            elseif a1 == '' then msg('Hide what? players, npcs, trusts, pets, dead, claimed, mobs, auras, effects or all.')
            else for _, c in ipairs(ALL) do set(c, MODE[a2] or 'on') end end
        elseif cat_of(a1) then set(cat_of(a1), cmd == 'hide' and (MODE[a2] or 'on'))
        elseif cmd == 'hide' then run('name ' .. rest) else run('forget ' .. rest) end
    elseif cat_of(cmd) then
        local c, m = cat_of(cmd), MODE[a1]
        if a1 ~= '' and m == nil then return msg('//van ' .. cmd .. ' on, off, fight or near') end
        if a1 == '' then m = not st.modes[c] and 'on' end
        set(c, m)
    elseif cmd == 'only' then                    -- every monster hidden but these: for lottery NMs and placeholders
        if a1 == 'off' or a1 == 'clear' or (rest == '' and E.only) then
            if E.only then E.only = nil; msg('Only: off. Every monster is back.'); changed() else msg('Only is already off.') end
            return
        end
        if a1 == 'list' then return msg(E.only and ('Only showing: ' .. E.only_text()) or 'Only is off. //van only <t>, an ID or a name.') end
        local word = rest == '' and '<t>' or rest:lower()
        local t = as_target(word)
        local m = TARGET[word] and select(2, target_name()) or (word:match('^%d+$') and windower.ffxi.get_mob_by_id(tonumber(word)))
        local id, name
        if m and m.id and m.name and m.name ~= '' then
            if m.spawn_type ~= 16 then return msg('That isn\'t a monster. Only works on monsters.') end
            id, name = m.id, m.name:lower()
        elseif word:match('^%d+$') then id, name = tonumber(word), 'monster'     -- not around yet: shown once it is
        elseif t == nil then return msg('Target the monster first, or give its ID or name.')
        else name = (word:gsub('[|;=]', '')) end
        E.only = E.only or {ids = {}, names = {}}
        if id then E.only.ids[id] = name else E.only.names[name] = true end
        msg('Only showing: ' .. E.only_text() .. '. Every other monster is hidden until you zone (//van only off).')
        if not st.on then msg('(Vanish is off: //van on)') end
        changed()
    elseif cmd == 'focus' then
        local l, all = {'players', 'trusts', 'pets', 'claimed', 'mobs'}, true
        for _, c in ipairs(l) do if not st.modes[c] then all = false end end
        for _, c in ipairs(l) do if all then st.modes[c] = nil elseif not st.modes[c] then st.modes[c] = 'fight' end end
        msg(all and 'Focus off.' or 'Focus: in fights you only see your alliance, its monsters and anything already attacking.')
        changed()
    elseif cmd == 'entry' or cmd == 'entrance' or cmd == 'near' then
        if a1 == 'range' or tonumber(a1) then
            local n = tonumber(a1) or tonumber(a2)
            if not n then return msg('Entrances count within ' .. st.range .. ' yalms. //van entry range <5-50>') end
            st.range = math.max(5, math.min(50, math.floor(n))); msg('Entrances count within ' .. st.range .. ' yalms.'); changed()
        elseif a1 == 'add' or a1 == 'remove' then
            local n = named((rest:gsub('^%S+%s*', '')))
            if not n or n:gsub('%*', '') == '' then return msg('Give a name, or target the entrance first.') end
            st.entries[n] = a1 == 'add' or nil; E.gates = nil
            msg(('"%s" %s'):format(n, a1 == 'add' and 'counts as an entrance.' or 'is off your entrances.')); changed()
        elseif a1 == '' then
            local l, all = {'players', 'trusts', 'pets'}, true
            for _, c in ipairs(l) do if st.modes[c] ~= 'near' then all = false end end
            for _, c in ipairs(l) do st.modes[c] = not all and 'near' or nil end
            msg(all and 'Entrances: off.' or ('Entrances: players, trusts and pets vanish within %d yalms of an entrance, exit, conflux or warp.'):format(st.range)
                .. (not st.on and ' (Vanish is off: //van on)' or ''))
            changed()
        else msg('//van entry, //van entry range <yalms>, //van entry add|remove <name>') end
    elseif cmd == 'peek' then
        local now = os.clock()
        E.peek = now < E.peek and a1 == '' and now or now + math.max(1, math.min(600, tonumber(a1) or 10))
        S.now, W.dirty = true, true
    elseif cmd == 'name' or cmd == 'keep' then
        local n = named(rest)
        if not n or n:gsub('%*', '') == '' then return msg('Give a name, or target someone first.') end
        local to, from = st[cmd == 'name' and 'hide' or 'keep'], st[cmd == 'name' and 'keep' or 'hide']
        to[n], from[n] = true, nil
        msg(('"%s" is %s'):format(n, cmd == 'name' and 'hidden from now on.' or 'never hidden.')); changed()
        if cmd == 'name' then
            if not st.on then msg('(Vanish is off: //van on)') end
            still_shown(n)
        end
    elseif cmd == 'forget' or cmd == 'remove' then
        local n = named(rest)
        local ones = 0                           -- single ones hidden by //van <t> with that name come back too
        for id, v in pairs(E.ids) do if v == n then E.ids[id] = nil; ones = ones + 1 end end
        if n and (st.keep[n] or st.hide[n]) then st.keep[n], st.hide[n] = nil, nil; msg('"' .. n .. '" is off your lists.'); changed()
        elseif ones > 0 then msg(nice(n) .. (ones > 1 and (' (' .. ones .. ' of them)') or '') .. ' is shown again.'); changed()
        else msg('That name isn\'t on your lists. //van list shows them.') end
    elseif cmd == 'list' or cmd == 'status' then
        local l = {}
        for _, c in ipairs(CATS) do local m = st.modes[c[1]]; if m then l[#l + 1] = c[2] .. (m == 'fight' and ' (in fights)' or m == 'near' and ' (near entrances)' or '') end end
        msg((st.on and 'On' or 'OFF') .. '. Hiding: ' .. (#l > 0 and table.concat(l, ', ') or 'nothing') .. '. ' .. E.total .. ' hidden now.')
        msg('Hidden names: ' .. (next(st.hide) and join(st.hide):gsub(';', ', ') or 'none'))
        if next(E.ids) then
            local o = {}
            for id, v in pairs(E.ids) do o[#o + 1] = nice(v) .. ' #' .. id end
            table.sort(o)
            msg('Hidden in this zone only: ' .. table.concat(o, ', '))
        end
        if next(st.entries) then msg('Your entrances: ' .. join(st.entries):gsub(';', ', ')) end
        msg('Kept names: ' .. (next(st.keep) and join(st.keep):gsub(';', ', ') or 'none'))
    elseif cmd == 'party' or cmd == 'mine' or cmd == 'useful' then
        local v = ({show = true, on = true, keep = true, hide = false, off = false})[a1]
        if v == nil then v = not st[cmd] end
        st[cmd] = v
        msg(({party = 'Party and alliance', mine = 'Your other characters', useful = 'Useful NPCs'})[cmd] .. (v and ' always stay.' or ' are hidden like everyone else.'))
        if cmd == 'party' and not v then msg('Careful: someone hidden can\'t be cured, targeted or followed from this window.') end
        changed()
    elseif cmd == 'check' then                   -- for finding out why someone isn't hidden
        local around, full, made, hid, asked = 0, 0, 0, 0, 0
        for _, m in pairs(windower.ffxi.get_mob_array() or {}) do if not m.is_npc and m.id ~= E.me_id and m.valid_target then around = around + 1 end end
        for _, q in pairs(E.by) do if q.pc then
            if q.have == 0x1F then full = full + 1 else made = made + 1 end
            if q.hid then hid = hid + 1 end
        end end
        for _ in pairs(E.asked) do asked = asked + 1 end
        msg(('%s %s. Near: %s. Players still on screen: %d, known: %d (+ %d in part), hidden: %d. Asked the server about %d.'):format(
            _addon.version, st.on and 'on' or 'OFF', E.near or 'nothing', around, full, made, hid, asked))
        local l = {}
        for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
            if m.valid_target and m.id ~= E.me_id and m.spawn_type ~= 16 and m.spawn_type ~= 34 and m.name and m.name ~= '' then
                local n, q = m.name:lower(), E.by[m.index]
                local why = E.ours[m.id] and 'party' or E.mates[n] and 'yours' or m.index == E.target and 'target' or in_list(st.keep, n) and 'kept'
                    or is_entry(n) and 'entrance' or (m.is_npc and st.useful and is_useful(n)) and 'useful' or E.our_pets[m.index] and 'party pet'
                    or not m.is_npc and not active('players') and (st.modes.players and 'players: only ' .. (st.modes.players == 'fight' and 'in fights' or 'near entrances') or 'players: show')
                    or q and q.hid and 'hidden?!' or q and q.kind or 'not seen yet'
                if #l < 12 then l[#l + 1] = m.name .. ' (' .. why .. ')' end
            end
        end
        if #l > 0 then msg('On screen: ' .. table.concat(l, ', ')) end
    elseif cmd == 'everyone' then
        if rest == '' or a1 == 'everyone' then return msg('//van everyone <command>, e.g. //van everyone hide players') end
        say('do', (rest:gsub('|', ''))); run(rest)
    elseif cmd == 'theme' or cmd == 'themes' then
        local at = 1
        for i, n in ipairs(theme_names) do if n == st.theme then at = i end end
        if a1 == 'next' then a1 = theme_names[at % #theme_names + 1] elseif a1 == 'prev' then a1 = theme_names[(at - 2) % #theme_names + 1] end
        if not themes[a1] then return msg('Themes: ' .. table.concat(theme_names, ', ')) end
        st.theme = a1; S.later(); msg('Theme: ' .. a1)
        W.dirty = true
    elseif cmd == 'size' then
        local n = tonumber(a1)
        if not n then return msg('//van size <60-200>, in percent') end
        st.scale = math.max(0.6, math.min(2, n / 100)); S.later(); W.dirty = true
    elseif cmd == 'center' or cmd == 'centre' or cmd == 'resetpos' then
        local ws = windower.get_windower_settings()
        st.x, st.y = math.floor((ws.ui_x_res - 400 * st.scale) / 2), math.floor((ws.ui_y_res - 396 * st.scale) / 2); S.later()
        if W.open then W.dirty = true else W.open_up() end
    elseif cmd == 'sync' then
        -- //van sync except <name> [name...]: every other character but those
        local skip = rest:gsub('^%s*[Ee][Xx][Cc][Ee][Pp][Tt]%s*', ''):gsub('^%s*[Nn][Oo][Tt]%s+', ''):gsub('^%s*[Bb][Uu][Tt]%s+', '')
        if skip:lower():match('^all%s*$') then S.sync('', true) else S.sync(skip) end
    elseif cmd == 'demo' then
        W.demo = not W.demo
        W.dirty = true
        if W.demo and not W.open then W.open_up() end
        msg(W.demo and 'Demo: made-up numbers in the window, nothing changes in game. //van demo again to stop.' or 'Demo off.')
    elseif cmd == 'help' then for _, l in ipairs(HELP) do windower.add_to_chat(207, l) end
    else                                         -- //van <name>: hide someone next to you, or bring them back
        for _, v in pairs(E.ids) do if v == cmd then return run('forget ' .. cmd) end end      -- single ones by //van <t>: back
        local n, many = nearby(cmd)
        if not n and st.hide[cmd] then n = cmd end    -- already hidden (so not on screen): typing it again shows them
        if n then
            if st.hide[n] then st.hide[n] = nil; msg(nice(n) .. ' is shown again.'); changed()
            else run('name ' .. n) end
        elseif many > 1 then msg('More than one name around starts with "' .. cmd .. '". Type more of it.')
        else msg('Nobody called "' .. cmd .. '" is near you, and it isn\'t a command. //van name ' .. cmd .. ' hides that name anyway; //van help lists the commands.') end
    end
end
windower.register_event('addon command', function(...)
    if require('updatecheck').command(...) then return end
    if not st then return msg('Log in first.') end
    run(table.concat({...}, ' '))
end)

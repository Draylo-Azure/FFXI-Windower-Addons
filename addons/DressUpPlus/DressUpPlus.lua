_addon.name     = 'DressUpPlus'
_addon.author   = 'Draylo'
_addon.version  = '0.86.0'
_addon.commands = {'dressupplus', 'dup'}

--[[
  Look like any monster, NPC or gear in the game, on your own screen: //dup opens the window.

  How: the server tells the game what everyone looks like (messages 0x051, 0x00A and 0x00D). Those are changed on the way in, so
  only this screen shows it, and the server isn't told.
    * gear, race, face  - other numbers in the same places, as DressUp does
    * monsters and NPCs - the number for the ranged weapon becomes 0xFFFF and the one for race and face becomes the monster's.
                          It's how the game itself shows players in Monstrosity. //dup way costume is a second way: the
                          "costume" number the game uses for costumes (0x037, and 0x00D for others)
  Which model a number stands for, and whether there is one at all, is read from the game's files first (libs/_DressLook14.dll),
  so an empty number is never put on. If the game closes right after a new model, that model is left off from then on.

  With Anon: this addon decides what someone with a look here wears, whichever was loaded first; Anon keeps the names.
  Both know it by the two letters 'DU' at the end of 0x051, and Anon (1.5.3) leaves a message alone that was changed before it.
  Settings: data/<character>.lua, one file each. //dup help lists the commands.
  From DressUp by Cairthenn (BSD 3-Clause, see THIRD_PARTY_NOTICES.txt); gear and window from Anon (Draylo).

  Copyright (c) 2026 Draylo. Free software under the GNU General Public License, version 3, without any warranty: see LICENSE.
]]

pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off dressupplus: Windower draws them)
local bit   = require('bit')
local ontop = require('ontop')
require('updatecheck')                          -- says when a newer version is out (//dup updates off: don't)
require('retire').setup({'DressUp'})            -- offers to rename the old DressUp folder (//dup retire)
local DATA  = windower.addon_path .. 'data/'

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
----------------------------------------------------------------------------- settings (one file per character)
-- (how everyone starts)
local defaults = {x = 378, y = 53, scale = 1.35, theme = 'water', open = false, on = true,
    sizes = {},                                  -- (0.70.82) a player's name or '#NPC name' -> size in percent, on your screen
    looks = {},                                  -- who -> look; '*' is everyone who has none of their own; '*hume', '*party', '*npc' ...: see E.CROWD
    each = {}, when = {},                        -- the same groups -> 'monster:5' | 'gear:5': a different one for each of them;   'town' | 'peace': when it counts
    sets = {},                                   -- your saved looks, by name
    locked = {},                                 -- who -> the pieces that were filled in by locking
    swaps = {},                                  -- slot -> {number = number}: one piece shown as another, on everyone
    opt = {                                      -- the switches on the options page that aren't as they come (see OPT)
        poses = {['786'] = {['end'] = {all = 'random'}}},      -- Ark Angel MR: a random one of her poses at the end of a cast
        teach = {[71] = 3076},                   -- President Karst learns from Qultada 2 (a gun)
        own_cast = {[3039] = true, [70] = true}, -- the Star Sybil and Cornelia cast as they did before they were taught
    },
    blink = {['others.always'] = true, ['party.always'] = true},      -- 'self.combat' -> true: no redrawing when they change gear
    way = 'look', gear = '', mount = 'run', body = 100, fit = 'off', own = {}, v = 0, share = true, job = true,
    known = {},                                  -- names of pets you had: 'ifrit' -> true
    learned = {},      -- 'hands:composer\'s mitts' -> '411:27143': what looks.lua had wrong or not at all (look, item), see E.learn
    plain = {},                                  -- trusts and pets that stay as they are when all the others have a look
    pdice = '',                                  -- the same as dice, for pets ('@~name' or '@~')
    small = {}, dice = '', gesture = 'random', comes = 'own', leaves = 'own', arrive = 'own', depart = 'off', sounds = {},                       -- trusts: '@Name' or '@' -> size in percent; 'monster' | 'all': new ones get a random look (and size)
    blue_try = '', blue_bad = {}, blue_ok = {[281] = true, [404] = true, [676] = true, [784] = true, [785] = true, [786] = true, [787] = true, [788] = true, [1158] = true, [1307] = true, [1434] = true, [1829] = true, [1414] = true, [2233] = true, [2510] = true, [2600] = true, [2662] = true, [2736] = true, [2868] = true, [3019] = true, [3039] = true, [3115] = true, [3118] = true},  -- the body that just got blue magic of its own; those that were fine; those the game closed with
    pool = {}, never = {},                       -- (0.75) what random monsters are picked from, and who never comes: see E.SORTS
    favs = {},                                   -- (0.71) your favorites: a monster's number -> true
    zones = {}, at_zone = {},                    -- a zone's number or 'town' -> a look, 'fav' (one of the favorites) or 'me'; and the one that counts now: {key, look, base = what you were before}
    daily = 'off', daily_last = '',              -- 'any' | 'fav': something new on the first login of a day; and that day
    trying = '', bad = {}}                       -- the model that was just put on; models the game closed with, and how often
local st, me = nil, nil
local S, E = {}, {}
local W
do                                               -- a few commands are for development only (probe, snap, scan, hover, fight trace, fight routines): with a file data/dev.txt
    local f = io.open(DATA .. 'dev.txt', 'r')
    E.dev = f ~= nil
    if f then f:close() end
end
local function say(...) windower.send_ipc_message(table.concat({'dup', ...}, '|')) end      -- to your other game windows
local function msg(s)
    if E.hush then E.hush[#E.hush + 1] = s; return end                   -- (a click on the help page: the answer goes there)
    windower.add_to_chat(207, '[DressUpPlus] ' .. s)
end
local function ser(v, ind)
    if type(v) ~= 'table' then return type(v) == 'string' and ('%q'):format(v) or tostring(v) end
    local keys, out = {}, {'{\n'}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do out[#out + 1] = ('%s    [%s] = %s,\n'):format(ind, type(k) == 'number' and k or ('%q'):format(k), ser(v[k], ind .. '    ')) end
    out[#out + 1] = ind .. '}'
    return table.concat(out)
end
-- Monsters at a size that fits in the picture: {a tiny one at least this tall, a big one no taller than this}, in yalms. A person is 1 to 2.3
E.FIT = {off = {}, small = {0.8, 2.2}, medium = {1, 3.2}, large = {1.5, 5}}
E.bulks = {}
function E.bulk(n)                               -- how tall it is, and how far it reaches, at its normal size. nil: not known
    local b = E.bulks[n]
    if b == nil then
        local dll = E.dll()
        if not dll or not dll.measure then return nil end
        local t, w = dll.measure(tostring(n)):match('^(%d+) (%d+)$')
        t, w = (tonumber(t) or 0) / 100, (tonumber(w) or 0) / 100
        b = t > 0.05 and {t, w} or false
        E.bulks[n] = b
    end
    return b or nil
end
function E.fitted(look, plain)                   -- the size for a look, in percent. plain: not the one you chose for it yourself
    local n = E.beast(look)
    if not n then return nil end
    if not plain and st.own[tostring(n)] then return st.own[tostring(n)] end
    if st.fit == 'off' then return 100 end       -- (0.70.99: every monster at its own size, unless you chose another for it)
    local b = E.bulk(n)
    if not b then return 100 end
    local f = E.FIT[st.fit] or {math.min(1, tonumber(st.fit)), tonumber(st.fit)}
    local size = 1
    if b[1] > f[2] or b[2] > f[2] * 1.5 then size = math.min(f[2] / b[1], f[2] * 1.5 / b[2])      -- (a long one: not all over the place, either)
    elseif b[1] < f[1] then size = math.max(1, math.min(f[1] / b[1], f[2] * 1.5 / math.max(b[2], 0.01), 4)) end
    if size > 0.92 and size < 1.08 then size = 1 end
    return math.max(10, math.min(1000, math.floor(size * 100 + 0.5)))
end
function E.refit_me() local to = st.on and E.fitted(st.looks[me]); if to and to ~= st.body then st.body = to; S.later(); if W then W.dirty = true end end end
function S.save()
    S.due = nil
    if not st or not me then return end
    local f = io.open(DATA .. me .. '.lua', 'w')
    if not f then return end
    f:write('return ' .. ser(st, '') .. '\n'); f:close()
end
function S.later() S.due = S.due or os.clock() + 1 end
function S.load()
    st = {}
    local fn = loadfile(DATA .. me .. '.lua')
    local ok, t = false, nil
    if fn then setfenv(fn, {}); ok, t = pcall(fn) end
    t = ok and type(t) == 'table' and t or {}
    local function copy(v) if type(v) ~= 'table' then return v end local c = {} for a, b in pairs(v) do c[a] = copy(b) end return c end
    for k, v in pairs(defaults) do      -- (0.70.74: a list that's filled in among the defaults starts filled in, as a copy)
        if type(t[k]) == type(v) then st[k] = t[k] else st[k] = copy(v) end
    end
    if not themes[st.theme] then st.theme = defaults.theme end
    -- data/defaults.lua: how the options start out on this PC, for every character, e.g. return {party = true}. It's only read, never
    -- written, and not part of the addon: without it they start as in OPT
    local own = loadfile(DATA .. 'defaults.lua')
    if own then setfenv(own, {}); local fine, o = pcall(own); for k, v in pairs(fine and type(o) == 'table' and o or {}) do if type(E.OPT[k]) == type(v) then E.OPT[k] = v end end end
    if not (st.scale >= 0.6 and st.scale <= 2) then st.scale = 1 end      -- (0.10.0 wrote 100 there: the window's size and yours had the same name)
    st.body = math.max(10, math.min(1000, st.body))
    if st.v < 1 then if st.mount == 'real' then st.mount = 'run' end end
    if not E.FIT[st.fit] and not (tonumber(st.fit) and tonumber(st.fit) >= 1 and tonumber(st.fit) <= 30) then st.fit = 'off' end
    if st.leaves == 'portal' then st.leaves = 'own' end           -- (0.47: each in its own way; the portal for all is 'ring' now)
    if st.v < 2 then st.gesture = 'random' end                 -- (0.22: another look each time is the usual way)
    if st.v < 3 then st.v = 3; E.refit = st.body == 100 end
    if st.v < 4 then                             -- (0.70.99: everything at its own size to begin with; and four looks and three shields that were learned wrong)
        st.v, st.fit, st.own, st.body, st.small, st.sizes = 4, 'off', {}, 100, {}, {}
        for k, v in pairs({['main:burtgang'] = '756:18997', ['main:malignance pole'] = '867:22087', ['main:nirvana'] = '867:22063', ['sub:ammurapi shield'] = '31:26419'}) do
            if st.learned[k] == v then st.learned[k] = nil end
        end
        for k, v in pairs({['sub:ammurapi shield'] = '659:26419', ['sub:archduke\'s shield'] = '659:26417', ['sub:genmei shield'] = '659:27645'}) do
            if st.learned[k] == v then st.learned[k] = nil end
        end
    end
    if st.opt and st.opt.old_way then st.opt.old_way = nil end      -- (a test from 0.70.9)              -- (0.28: the size that fits the camera, unless you had one)
end

-- What still shows while a look is locked or kept from blinking, and what happens when an attack takes gear off.
local OPT = {weapon = true, armor = true, follow = false, idle = false, style = true, newjob = true,
    sound = true, party = false, windows = true, any = false, ws = true, finish = true, wait = true, ja = true, blue = true, glow = true, early = true, native = true, entrance = true, voice = true, camera = true, turn = true, anysize = false, hollow = false, names = true, modelsize = true, headfix = true, noglow = false}
E.OPT = OPT
function E.opt(k)
    if k == 'wait' and st.opt.finish == false then return false end      -- (a move that waits, with nothing to hold the end of the fight for it, came too late: no move at a killing blow)
    local v = st.opt[k]; if v == nil then return OPT[k] end return v
end

----------------------------------------------------------------------------- looks
-- A look is a text. 'm268': monster or NPC number 268.
-- 'g' and 13 numbers: race, face + 1, head, body, hands, legs, feet, then kind and number for main, sub and ranged. 0 = as it really is.
-- (kind: the weapon's skill number, 99 shield, 97 not in the list, 98 nothing in that hand)
math.randomseed(os.time() + math.floor(os.clock() * 1000)); math.random()
local SLOTS = {'head', 'body', 'hands', 'legs', 'feet'}
local ARMS = {'main', 'sub', 'ranged'}
local PLACE = {race = 1, face = 2, head = 3, body = 4, hands = 5, legs = 6, feet = 7, main = 8, sub = 10, ranged = 12}
local TWO = {[4] = true, [6] = true, [7] = true, [8] = true, [10] = true, [12] = true}      -- kinds that need both hands
local BARE = 'g0.0.0.0.0.0.0.0.0.0.0.0.0'
E.RACES = {'Hume, male', 'Hume, female', 'Elvaan, male', 'Elvaan, female', 'Tarutaru, male', 'Tarutaru, female', 'Mithra', 'Galka'}
E.PLACE = PLACE
function E.beast(look) return look and tonumber(look:match('^m(%d+)$')) or nil end
function E.parts(look)
    local t = {}
    if look and look:sub(1, 1) == 'g' then for n in look:gmatch('%d+') do t[#t + 1] = tonumber(n) end end
    for i = 1, 13 do t[i] = t[i] or 0 end
    return t
end
function E.gear(t)                               -- back to a text; nil when nothing in it is changed
    for i = 1, 13 do if t[i] > 0 then return 'g' .. table.concat(t, '.', 1, 13) end end
    return nil
end
local function sound(look) return type(look) == 'string' and (E.beast(look) ~= nil or look:find('^g%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+$') ~= nil) end
-- looks.lua comes from public tables, and some of their numbers are wrong (Composer's Mitts had the look of Runeist Mitons). When you
-- change a piece and that place looks different right after, the two belong together. With a lockstyle on the look doesn't change, so
-- nothing is learned then. It has to be seen twice before it counts, and only where the list says something else
E.learned_ids, E.unsure = {}, {}
function E.learned_one(key, v)
    local slot, name = key:match('^(%l+):(.+)$')
    local n, id = tostring(v):match('^(%d+):(%d+)$')
    if not n or not E.data or not E.data[slot] then return end
    E.data[slot][name], E.learned_ids[slot .. ':' .. name] = tonumber(n), tonumber(id)
end
function E.learned_all() for k, v in pairs(st and st.learned or {}) do if type(k) == 'string' then E.learned_one(k, v) end end end
function E.learn(now)
    if now < (E.learn_at or 0) then return end
    E.learn_at = now + 0.7
    local w, p = E.worn[me], windower.ffxi.get_player()
    if not w or #w < 18 or not p then E.learn_was = nil return end
    local ok, eq = pcall(windower.ffxi.get_items, 'equipment')
    if not ok or type(eq) ~= 'table' then return end
    local s, key = {}, {w}
    for i, slot in ipairs({'head', 'body', 'hands', 'legs', 'feet', 'main', 'sub', 'ranged'}) do
        local q = slot == 'ranged' and 'range' or slot
        s[i] = {slot, eq[q] or 0, eq[q .. '_bag'] or 0}
        key[#key + 1] = s[i][2] .. '.' .. s[i][3]
    end
    key = table.concat(key, '|')
    if key ~= E.learn_key then E.learn_key, E.learn_n = key, 0 return end      -- (still changing)
    E.learn_n = (E.learn_n or 0) + 1
    if E.learn_n ~= 2 then return end
    for i, q in ipairs(s) do                     -- nothing has changed for more than a second
        local fine, item = pcall(windower.ffxi.get_items, q[3], q[2])
        q.id = q[2] > 0 and fine and type(item) == 'table' and item.id or 0
        q.n = (w:byte(i * 2 + 1) + w:byte(i * 2 + 2) * 256) % 4096
    end
    local was = E.learn_was
    E.learn_was = s
    for i, q in ipairs(was and s or {}) do
        local o = was[i]
        if q.id > 0 and q.n > 0 and q.id ~= o.id and q.n ~= o.n then
            local got, res = pcall(require, 'resources')
            local r = got and res.items and res.items[q.id]
            local name = r and (r.en or r.english)
            local t = name and E.items()[q[1]]
            name = name and name:lower()
            if t and t[name] ~= q.n then
                local k = q[1] .. ':' .. name
                local v = q.n .. ':' .. q.id
                E.unsure[k .. v] = (E.unsure[k .. v] or 0) + 1
                if E.unsure[k .. v] >= 2 then st.learned[k] = v; E.learned_one(k, v); S.later(); W.relist() end
            end
        end
    end
end
function E.items()                               -- which piece has which number (looks.lua; only read when it's needed)
    if not E.data then local ok, t = pcall(require, 'looks'); E.data = ok and type(t) == 'table' and t or {sets = {}, types = {}}; E.learned_all() end
    return E.data
end
function E.monsters()
    if not E.zoo then
        local ok, t = pcall(require, 'monsters'); E.zoo = ok and type(t) == 'table' and t or {list = {}, people = {}}
        local l, by = {}, {}
        for _, e in ipairs(E.zoo.list) do l[#l + 1] = e; if not by[e[2]] or #e[1] < #by[e[2]] then by[e[2]] = e[1] end end
        for _, e in ipairs(E.zoo.people) do l[#l + 1] = e end
        table.sort(l, function(a, b) return E.order(a[1]) < E.order(b[1]) end)
        E.zoo.all, E.zoo.by = l, by
    end
    return E.zoo
end
local ordered = {}
function E.order(s)                              -- 'Orc 2' before 'Orc 10'
    local k = ordered[s]
    if not k then k = s:lower():gsub('%d+', function(d) return ('%05d'):format(tonumber(d)) end); ordered[s] = k end
    return k
end
function E.kind_of(slot, n) return n > 0 and (E.items().types[slot] or {})[n] or 0 end

-- libs/_DressLook14.dll: the picture, and what is in a model file
function E.dll()
    if E.helper == nil then
        local ok, m = pcall(function()
            package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
            local ok15, m15 = pcall(require, '_DressLook15')      -- (15: Tarutaru women in their own gear)
            if ok15 and m15 then return m15 end
            local ok, m = pcall(require, '_DressLook14')      -- (14: it knows about the overlay with the NPCs that were taught to fight)
            return ok and m or require('_DressLook13')
        end)
        E.helper = ok and type(m) == 'table' and m or false
        if not E.helper then E.why = 'libs/_DressLook14.dll could not be loaded'
        else E.why = E.helper.open(((windower.ffxi_path or ''):gsub('[/\\]+$', ''))); if E.why then E.helper = false end end
    end
    return E.helper
end
E.files = {}                                     -- model number -> 'm idl wlk ...' | 'd 1 9 165 ...' | ''
function E.what(n)
    local s = E.files[n]
    if not s then
        local m = E.dll()
        if m then s = m.what(tostring(n)) or '' else s = E.monsters().by[n] and 'm ?' or '' end      -- (without it: only models that are in the list)
        E.files[n] = s
    end
    return s
end
function E.from_numbers(t)                       -- race, face, head ... ranged, as plain numbers -> a look
    local g = {t[1], t[2] + 1, t[3], t[4], t[5], t[6], t[7]}
    for i = 3, 7 do if g[i] == 0 then g[i] = 4096 end end                  -- (bare: that has to be said, 0 means "as it is")
    for k, slot in ipairs(ARMS) do
        local n = t[7 + k] or 0
        local q = E.kind_of(slot, n)
        g[6 + k * 2], g[7 + k * 2] = n == 0 and 98 or q > 0 and q or 97, n
    end
    return E.gear(g)
end
function E.unmade(n) local F = E.F; return F and (F.FLOATS and F.FLOATS[n] or F.DRESSED and F.DRESSED[n]) and not F.has_pivot() or false end      -- (one that's made on your PC, and can't be: what the game has under that number is somebody else)
function E.banned(n) return (tonumber(st.bad[n]) or 0) >= 2 or E.unmade(n) end
-- a number, or an entry of monsters.lua -> the look for it, or nil and why not
function E.resolve(n)
    if type(n) == 'string' then
        local t = {}
        for v in n:gmatch('%d+') do t[#t + 1] = tonumber(v) end
        return E.from_numbers(t)
    end
    if E.unmade(n) then return nil, (E.monsters().by[n] or 'This one') .. ' needs the XIPivot addon: the game has no model like that, so one is made on your PC. Get it at github.com/HealsCodes/XIPivot' end
    if E.banned(n) then return nil, 'The game closed twice right after showing model ' .. n .. ', so I leave it alone. //dup bad clear forgets that.' end
    local s = E.what(n)
    if s:sub(1, 1) == 'd' then                   -- someone made of gear: shown that way, with every player's moves
        local t = {}
        for v in s:gmatch('%d+') do t[#t + 1] = tonumber(v) end
        return E.from_numbers(t)
    elseif s == '' then return nil, 'There\'s no model with number ' .. n .. ' in the game\'s files.' end
    return 'm' .. n
end
function E.moves(n)                              -- what a model can do, in words
    local s = E.what(n) .. ' '
    if s:find('?', 1, true) then return nil end
    local can, cannot = {}, {}
    for _, q in ipairs({{'walk', 'wlk'}, {'run', 'run'}, {'stand ready', 'btl'}, {'attack', 'at%d'}, {'die', 'ded'}}) do
        local l = s:find(' ' .. q[2] .. ' ') and can or cannot
        l[#l + 1] = q[1]
    end
    return can, cannot, s:sub(1, 1) == 'e'
end

----------------------------------------------------------------------------- who wears what
E.worn, E.who, E.mates, E.riding, E.ask, E.thaw = {}, {}, {}, {}, {}, {}
E.mate_size, E.sized = {}, {}                  -- your other characters' sizes, in percent; whose size is changed here: {what it was, now, when}
E.gone, E.maybe, E.asked, E.lost_by, E.calm_till = {}, {}, {}, {}, 0
local MODELS = {[0x051] = 6, [0x00A] = 0x46, [0x00D] = 0x4A}                    -- where the head's number is
local MARK = 'DU'
local function u16(d, at) local a, b = d:byte(at, at + 1); return a + b * 256 end
local function u32(d, at) local a, b, c, e = d:byte(at, at + 3); return a + b * 256 + c * 65536 + e * 16777216 end
local function two(n) return string.char(n % 256, math.floor(n / 256) % 256) end
local function valid(n) return type(n) == 'string' and #n >= 3 and #n <= 15 and n:find('^%u%l+$') ~= nil end
local function titled(n) return (n or ''):sub(1, 1):upper() .. (n or ''):sub(2):lower() end
-- Everyone else, by what they are. Who has a look of their own keeps it; then whoever is in your party, your alliance, your linkshell,
-- then men or women of a race, the race, and everyone. The second half are no players: townspeople, and what belongs to other people
E.CROWD = {{'*party', 'My Party', kind = 'party'}, {'*alliance', 'My Alliance', kind = 'alliance'}, {'*shell', 'My Linkshell', kind = 'shell'},
    {'*hume', 'Every Hume', 1, 2}, {'*humem', 'Hume Men', 1}, {'*humef', 'Hume Women', 2}, {'*elvaan', 'Every Elvaan', 3, 4}, {'*elvaanm', 'Elvaan Men', 3}, {'*elvaanf', 'Elvaan Women', 4},
    {'*tarutaru', 'Every Tarutaru', 5, 6}, {'*tarutarum', 'Tarutaru Men', 5}, {'*tarutaruf', 'Tarutaru Women', 6}, {'*mithra', 'Every Mithra', 7}, {'*galka', 'Every Galka', 8},
    {'*npc', 'Every NPC', npc = true}, {'*moogle', 'Moogles', npc = true}, {'*towns', 'Townspeople', npc = true}, {'*beastmen', 'Town Beastmen', npc = true},
    {'*pet', 'Others\' Pets', npc = true}, {'*trust', 'Others\' Trusts', npc = true}}
E.crowd_of = {}
for _, q in ipairs(E.CROWD) do E.crowd_of[q[1]] = q end
local KIN = {{'*humem', '*hume'}, {'*humef', '*hume'}, {'*elvaanm', '*elvaan'}, {'*elvaanf', '*elvaan'}, {'*tarutarum', '*tarutaru'}, {'*tarutaruf', '*tarutaru'}, {'*mithra'}, {'*galka'}}
E.mate_gear = {}                                -- what your other characters really wear, as their own windows say
E.grouped, E.shell = {}, {}                      -- name -> 'party' | 'alliance';   name -> the color of their linkshell
function E.race_of(name)                         -- what they really are
    local w = E.worn[name] or E.mate_gear[name]
    if w then return w:byte(2) end
    local m = windower.ffxi.get_mob_by_name(name)
    return m and m.race
end
-- When a group's look counts: always, only in towns, or not while you fight
E.TOWNS = {}
for _, r in ipairs({{26, 26}, {48, 48}, {50, 50}, {53, 53}, {80, 80}, {87, 87}, {94, 94}, {230, 250}, {252, 252}, {256, 257}, {280, 281}, {284, 285}}) do for k = r[1], r[2] do E.TOWNS[k] = true end end
E.WHEN = {{'always', 'Always'}, {'town', 'Only In Towns'}, {'peace', 'Not While Fighting'}}
function E.counts(key)
    local w = st.when[key]
    if w == 'town' then return E.TOWNS[windower.ffxi.get_info().zone] == true elseif w == 'peace' then return not E.in_fight end
    return true
end
function E.has(key) return (st.looks[key] or st.each[key]) and E.counts(key) end
-- A different one for each: picked by their name, so somebody is the same one whenever you meet them. The number after it: another draw
function E.given(key, name)
    local how, seed = (st.each[key] or ''):match('^(%a+):(%d+)$')
    if not how then return st.looks[key] end
    E.gave = E.gave or {}
    local id = key .. st.each[key] .. name
    if E.gave[id] then return E.gave[id] end
    local h, l = tonumber(seed) + 7, nil
    for i = 1, #name do h = (h * 131 + name:byte(i)) % 2147483647 end
    if how == 'gear' then
        math.randomseed(h); math.random()
        l = E.random_gear()
        math.randomseed(os.time() + math.floor(os.clock() * 100000)); math.random()
    else
        local all = E.monsters().list
        for i = 0, 400 do
            local n = all[(h + i * 7919) % #all + 1][2]
            local s = E.what(n)
            if s:find('^m') and not E.banned(n) and (s:find('?', 1, true) or E.brief(n) == 'fights') then l = 'm' .. n; break end
        end
    end
    E.gave[id] = l
    return l
end
function E.crowd_look(name)
    if not E.mates[name] then                    -- (your own characters are no part of these)
        local g = E.grouped[name]
        if g == 'party' and E.has('*party') then return E.given('*party', name) end
        if g and E.has('*alliance') then return E.given('*alliance', name) end
        if E.my_shell and E.shell[name] == E.my_shell and E.has('*shell') then return E.given('*shell', name) end
    end
    for _, q in ipairs(E.CROWD) do
        if q[3] and (st.looks[q[1]] or st.each[q[1]]) then
            for _, k in ipairs(KIN[E.race_of(name) or 0] or {}) do if E.has(k) then return E.given(k, name) end end
            break
        end
    end
    return E.has('*') and E.given('*', name) or nil
end
function E.is_in(key, name)                      -- is that player one of those?
    local q = E.crowd_of[key]
    if not q then return true end
    if q[3] then local r = E.race_of(name); return r == q[3] or r == q[4] end
    if q.kind == 'shell' then return E.my_shell ~= nil and E.shell[name] == E.my_shell end
    return E.grouped[name] ~= nil
end
function E.set_each(key, how)                    -- how: 'monster' | 'gear'
    E.wear(key, nil)
    st.each[key] = how .. ':' .. math.random(1, 99999)
    S.later(); E.show(key)
    if W then W.dirty = true end
end
function E.set_when(key, w)
    st.when[key] = w ~= 'always' and w or nil
    S.later(); E.show(key)
    if W then W.dirty = true end
end
function E.crowds(f) local l = {}; for k in pairs(st.looks) do if k:sub(1, 1) == '*' then l[k] = true end end; for k in pairs(st.each) do l[k] = true end; for k in pairs(l) do f(k) end end
function E.crowd_tick(now)
    if now < (E.who_at or 0) then return end
    E.who_at = now + 0.3
    local p = windower.ffxi.get_player()
    if not p then return end
    local was = E.in_fight
    if p.status == 1 or p.in_combat then E.in_fight, E.calm_at = true, now + 4 elseif now > (E.calm_at or 0) then E.in_fight = false end      -- (not back and forth between two fights)
    if (was or false) ~= E.in_fight then E.crowds(function(k) if st.when[k] == 'peace' then E.show(k) end end) end
    local l = {}
    for k, q in pairs(windower.ffxi.get_party() or {}) do
        if type(q) == 'table' and type(k) == 'string' and q.name and q.name ~= me then
            if k:find('^p%d$') then l[q.name] = 'party' elseif k:find('^a%d%d$') then l[q.name] = 'alliance' end
        end
    end
    local old = E.grouped
    E.grouped = l
    if st.looks['*party'] or st.each['*party'] or st.looks['*alliance'] or st.each['*alliance'] then
        for n, v in pairs(l) do if old[n] ~= v then E.again(n) end end
        for n in pairs(old) do if not l[n] then E.again(n) end end
    end
end
function E.crowd_named(a, i)                     -- 'hume', 'hume men', 'others pets' ... -> its key, and how many words that was
    local w, x = (a[i] or ''):lower(), (a[i + 1] or ''):lower()
    if w == 'others' then
        if x == 'pet' or x == 'pets' then return '*pet', 2 elseif x == 'trust' or x == 'trusts' then return '*trust', 2 end
        return nil
    end
    if w == 'pet' or w == 'trust' then return nil end
    w = ({humes = 'hume', elvaans = 'elvaan', elf = 'elvaan', taru = 'tarutaru', tarus = 'tarutaru', tarutarus = 'tarutaru', mithras = 'mithra', galkas = 'galka', npcs = 'npc', linkshell = 'shell', ls = 'shell',
        moogles = 'moogle', townspeople = 'towns', guards = 'towns', town = 'towns', beastman = 'beastmen'})[w] or w
    if not E.crowd_of['*' .. w] then return nil end
    local s = ({men = 'm', man = 'm', male = 'm', males = 'm', women = 'f', woman = 'f', female = 'f', females = 'f'})[x]
    if s and E.crowd_of['*' .. w .. s] then return '*' .. w .. s, 2 end
    return '*' .. w, 1
end
function E.plural(who) return who:find('^%*%l+[mf]$') or who == '*moogle' or who == '*towns' or who == '*beastmen' or who == '*pet' or who == '*trust' end
E.bare = {}                                     -- your other characters, as they really are for a moment (see E.anew)
function E.look_of(name)                         -- nil: as they are
    if not st.on or not name or E.bare[name] then return nil end
    local l = st.looks[name]
    if not l and name ~= me then l = st.share and E.mates[name] or ''; if l == '' then l = E.crowd_look(name) end end
    return l
end
local function mounted(s) return s == 5 or s == 85 end
-- Riding as a monster ('run'): the game is told you're on foot, so no mount is drawn. The server sends half the speed to someone
-- riding and the game doubles it when it sees the mount, so without one it's doubled here: as fast as any mount, not faster.
local function ridden(s, at, big)                -- at: where the speed is, counted from 1; big: it's 12 bits, not 8
    local v = s:byte(at) + (big and s:byte(at + 1) % 16 * 256 or 0)
    v = math.min(v * 2, big and 4095 or 255)
    if not big then return s:sub(1, at - 1) .. string.char(v) .. s:sub(at + 1) end
    return s:sub(1, at - 1) .. string.char(v % 256, s:byte(at + 1) - s:byte(at + 1) % 16 + math.floor(v / 256)) .. s:sub(at + 2)
end
-- With each message about another player the game makes them a player again, and a monster only if the message holds their look, too.
-- The short ones about where they are don't, so after the first step a monster's motions were looked for among a player's: it glided
-- along, standing. So those get the look as well (the 0x10 in the flags, and the 18 bytes it stands for); nothing else comes with it
local beast_now
E.sent = {}                                      -- who was shown as which monster, with a whole message
-- (0.70.45) Bodies that are always shown the costume way, whatever the setting: the Ark Angels. Shown the first way (look), the game
-- took some of their bones over when a player shown as one had a target (heads swelled, Ark Angel GK's sword left his hand); as a
-- costume, the way the game's own Ark items show them, it doesn't. //dup way ark off: as the setting says, like any other body
E.COSTUME_BODY = {}
-- (0.70.46) not Ark Angel MR (786, 1434, 1471, 3115): she was fine the first way, and her twirl went wrong as a costume
for _, n in ipairs({784, 785, 787, 788, 1430, 1431, 1432, 1433, 1467, 1468, 1469, 1470, 3113, 3114, 3116, 3117}) do E.COSTUME_BODY[n] = true end
function E.way_of(name)                           -- 'look' | 'costume': how this one's monster is shown
    local n = beast_now(name)
    if not n then return st.way end
    local own = st.opt.way_body and st.opt.way_body[tostring(n)]      -- //dup way this costume | look
    if own == 'look' or own == 'costume' then return own end
    -- (0.70.52) only when turned on (//dup way ark on): in a costume the game won't let you change gear
    if E.COSTUME_BODY[n] and st.opt.ark_costume == 'on' then return 'costume' end
    return st.way
end
function E.still_beast(name, d)
    local n = beast_now(name)
    if not n or E.sent[name] ~= n or E.way_of(name) ~= 'look' or #d < 0x5A then return d end
    return d:sub(1, 0x0A) .. string.char(d:byte(0x0B) + 0x10) .. d:sub(0x0C, 0x48) .. two(n) .. ('\0'):rep(14) .. '\255\255' .. d:sub(0x5B)
end
local function on_foot(name) return st.mount == 'run' and beast_now(name) ~= nil end
-- (0.83.7) Knocked out as a monster: monsters fade away when they die, and after a Raise nothing brought the body back (Odin 2 stayed
-- unseen for almost a minute, Dec 27 2026). And with the monster put on while you were already down (a login), no Raise came up. So the
-- moment you fall you're in your own body, nothing is put on while you lie there, and the monster is back once you're on your feet.
-- E.down = {body, up, shown}
E.RISE = 5                                       -- seconds: for you to get up
function E.down_note(status)                     -- what you're doing now, as the server says (before the game hears it)
    if status == 2 or status == 3 then
        if E.down then E.down.up = nil; return end
        local n = beast_now(me)
        E.down = {body = true, shown = os.clock(), n = n}
        if n and E.monster_drawn() then
            E.legs_note(('%s  knocked out as model %d: your own body until you\'re up'):format(os.date('%H:%M:%S'), n))
            if not pcall(E.show, me) then E.redo = true end
        end
    elseif E.down and not E.down.up then E.down.up = os.clock() + E.RISE end
end
function E.down_tick(now)
    if E.doing == nil and not E.down then        -- (loaded again while you're down: the server hasn't said anything yet)
        local p = windower.ffxi.get_player()
        if p and (p.status == 2 or p.status == 3) then E.down_note(p.status) end
    end
    local q = E.down
    if not q or not q.up or now < q.up then return end
    E.down = nil
    if beast_now(me) then E.legs_note(('%s  up again: the monster is back'):format(os.date('%H:%M:%S'))); E.redo = true end
end
function beast_now(name)                   -- the monster's number, if they should be one at this moment
    if name == me and E.down and E.down.body then return nil end
    local n = E.beast(E.look_of(name))
    if not n or E.banned(n) or st.mount == 'real' and E.riding[name] or not E.what(n):find('^[me]') then return nil end
    return n
end
local function mob_of(name)
    if name == me then local p = windower.ffxi.get_player(); return p and windower.ffxi.get_mob_by_index(p.index or -1) end
    return windower.ffxi.get_mob_by_name(name)
end
local function from_memory(m)                    -- face, race, then eight numbers, as in the messages
    if not m or not m.models or not m.models[9] or not m.race or m.race < 1 or m.race > 8 or m.models[9] % 0x1000 == 0xFFF then return nil end      -- (0xFFF: a monster at this moment)
    if m.models[1] > 255 then return nil end     -- (no face has such a number: it's a monster's)
    if E.beast(st and st.on and (st.looks[m.name] or m.name ~= me and E.mates[m.name]) or nil) then      -- (shown as a monster: all its pieces are 0)
        local any = false
        for i = 2, 8 do any = any or m.models[i] % 0x1000 ~= 0 end
        if not any then return nil end
    end
    local s = string.char(m.models[1] % 256, m.race)
    for i = 2, 9 do s = s .. two(m.models[i] % 0x1000 + (i - 1) * 0x1000) end
    return s
end
-- the name of what you have on there, if that's what looks like this number (a lockstyle shows something else)
function E.equipped_as(slot, n)
    local ok, name = pcall(function()
        local q = windower.ffxi.get_items('equipment')
        local at = slot == 'ranged' and 'range' or slot
        if not q or (q[at] or 0) == 0 then return nil end
        local i = windower.ffxi.get_items(q[at .. '_bag'], q[at])
        local r = i and require('resources').items[i.id]
        return r and r.en and r.en:lower() or nil
    end)
    return ok and name and (E.items()[slot] or {})[name] == n and name or nil
end
function E.real(name)                            -- what they really wear, as far as we know
    if name ~= me and E.mate_gear[name] then return E.mate_gear[name] end      -- (that's certain, and known wherever they are)
    if E.worn[name] then return E.worn[name] end
    if name:sub(1, 1) == '*' or E.look_of(name) then return nil end
    return from_memory(mob_of(name))
end
-- Who you have targeted, as a look: what you see them as (a look of yours for them), else their race and gear, else their model
function E.target_look()
    local t = windower.ffxi.get_mob_by_target('t')
    if not t or not t.name then return nil, 'Target someone first.' end
    if t.name == me then return nil, 'That\'s you.' end
    local l = st.on and (st.looks[t.name] or (E.mates[t.name] or '') ~= '' and E.mates[t.name]) or nil
    if l then return l, t.name end
    local w = from_memory(t)
    if w and E.worn[t.name] and E.dim(t.name, E.worn[t.name]):sub(13) == w:sub(13) then w = w:sub(1, 12) .. E.worn[t.name]:sub(13) end      -- (0.84: with the glow, if it's only hidden)
    if w then
        local p = {w:byte(2), w:byte(1) + 1}
        for i = 1, 5 do local n = u16(w, i * 2 + 1) % 4096; p[#p + 1] = n > 0 and n or 4096 end
        for i = 6, 8 do
            local n = u16(w, i * 2 + 1) % 4096
            if n > 0 then local q = E.kind_of(ARMS[i - 5], n); p[#p + 1] = q > 0 and q or 97; p[#p + 1] = n else p[#p + 1] = 98; p[#p + 1] = 0 end
        end
        return 'g' .. table.concat(p, '.'), t.name
    end
    -- (0.70.75) an NPC made of a race and gear, as a player is (Luthiaque): its first number is a face, not a model. It was taken
    -- for one (a face of 3: an elemental). Its gear is read as a player's is, when its race is known; else nothing is guessed
    local mo = t.models or {}
    local geared = false
    for i = 2, math.min(#mo, 9) do if (mo[i] or 0) % 0x1000 > 0 then geared = true end end      -- (0.70.76: an NPC's come without the slot in them)
    E.legs_note(('%s  [target] %s: race %s, face %s, %d numbers: %s'):format(os.date('%H:%M:%S'), t.name, tostring(t.race), tostring(t.face), #mo, table.concat(mo, ' ')))
    if geared then
        local race = tonumber(t.race)
        if race and race >= 1 and race <= 8 and (mo[1] or 256) < 256 then
            local q = {}
            for i = 1, 9 do q[i] = mo[i] or (i == 1 and 0 or (i - 1) * 0x1000) end
            local w = from_memory({models = q, race = race, name = t.name})
            if w then
                local p = {w:byte(2), w:byte(1) + 1}
                for i = 1, 5 do local k2 = u16(w, i * 2 + 1) % 4096; p[#p + 1] = k2 > 0 and k2 or 4096 end
                for i = 6, 8 do
                    local k2 = u16(w, i * 2 + 1) % 4096
                    if k2 > 0 then local kq = E.kind_of(ARMS[i - 5], k2); p[#p + 1] = kq > 0 and kq or 97; p[#p + 1] = k2 else p[#p + 1] = 98; p[#p + 1] = 0 end
                end
                return 'g' .. table.concat(p, '.'), t.name
            end
        end
        return nil, t.name .. ' is dressed in gear, and I can\'t read which race yet.'
    end
    local n = mo[1]
    if n and n > 0 then
        local m, why = E.resolve(n)
        if m then return m, t.name .. ((E.monsters().by[n] and E.monsters().by[n] ~= t.name) and ' (' .. E.monsters().by[n] .. ')' or '') end
        return nil, why
    end
    return nil, 'I can\'t tell what ' .. t.name .. ' looks like.'
end
function E.mix(w, look)                          -- 18 bytes (face, race, eight numbers) with a gear look over them
    local p = E.parts(look)
    local o = {string.char(p[2] > 0 and p[2] - 1 or w:byte(1), p[1] > 0 and p[1] or w:byte(2))}
    for i = 1, 8 do
        local n = p[i + 2] or 0
        local on = n > 0
        if i > 5 then
            local k = p[i * 2 - 4]                   -- 8, 9 | 10, 11 | 12, 13
            n, on = p[i * 2 - 3], k > 0
            if i == 7 and not on and p[8] > 0 then   -- another main weapon, and nothing said about the other hand
                if p[8] == 1 then n, on = p[9], true     -- hand-to-hand: one on each
                elseif TWO[p[8]] or E.kind_of('main', u16(w, 13) % 0x1000) == 1 then n, on = 0, true end
            end
        end
        o[i + 1] = on and two(n % 4096 + i * 4096) or w:sub(i * 2 + 1, i * 2 + 2)
    end
    return table.concat(o)
end
-- DressUp's one-for-one swaps, for every piece no look says something about
local function swapped(w)
    if not next(st.swaps) then return w end
    local function to(slot, n) local t = st.swaps[slot]; return t and t[n] or n end
    local o = {string.char(to('face', w:byte(1)) % 256, to('race', w:byte(2)) % 256)}
    for i = 1, 8 do o[i + 1] = two(to(SLOTS[i] or ARMS[i - 5], u16(w, i * 2 + 1) % 4096) % 4096 + i * 4096) end
    return table.concat(o)
end
function E.group(name, m) return name == me and 'self' or m and (m.in_party or m.in_alliance) and 'party' or 'others' end
-- What still shows, for each of those three: as on the options page, unless it was set otherwise for them. Kept as 'party.yesidle' or
-- 'party.noidle' with the rest of st.blink, so it's copied along with it
function E.shows(group, k)
    if group and st.blink[group .. '.yes' .. k] then return true, true elseif group and st.blink[group .. '.no' .. k] then return false, true end
    return E.opt(k), false
end
function E.set_shows(group, k, on)               -- on: true | false | nil: as on the options page
    st.blink[group .. '.yes' .. k], st.blink[group .. '.no' .. k] = on == true or nil, on == false or nil
end
local function no_blink(name, m)                 -- DressUp's "blink me not": keep what's drawn now
    if not next(st.blink) then return false end
    local p = windower.ffxi.get_player()
    if not p then return false end
    -- (whoever you follow is still in your party: until 0.52 only 'follow' counted for them, and they blinked)
    for _, k in ipairs({'all', E.group(name, m), m and name ~= me and p.follow_index == m.index and 'follow' or nil}) do
        if st.blink[k .. '.always'] or st.blink[k .. '.combat'] and p.in_combat or st.blink[k .. '.target'] and m and p.target_index == m.index then return true end
    end
    return false
end
-- Which of the eight numbers (head .. ranged) show as they really are at this moment, locked or not.
-- true: whatever was chosen; 'lock': only if it was filled in by the lock
local GEAR = {[0] = 6, [1] = 7, [2] = 8, [4] = 1, [5] = 2, [6] = 3, [7] = 4, [8] = 5}      -- equipment slot -> its place here
local function open_now(name, w, group)         -- group: they're kept from blinking (no lock), and may have settings of their own
    local t, any = {}, false
    local function opt(k) return (E.shows(group, k)) end
    if name == me then
        for slot in pairs(E.gone) do
            local i = GEAR[slot]
            if i and opt(i > 5 and 'weapon' or 'armor') then t[i], any = true, true end
        end
    elseif opt('weapon') and u16(w, 13) % 4096 == 0 then t[6], any = true, true end
    if opt('follow') then for i = 6, 8 do t[i] = t[i] or 'lock' end; any = true end
    if opt('idle') then
        local m = name == me and windower.ffxi.get_player() or mob_of(name)
        if m and m.status ~= 1 then for i = 1, 8 do t[i] = t[i] or 'lock' end; any = true end
    end
    return any and t or nil
end
local function opened(look, name, t)             -- the look without those
    local p, f, k = E.parts(look), {}, 0
    for v in (st.locked[name] or ''):gmatch('%d+') do k = k + 1; f[k] = tonumber(v) end
    for i, how in pairs(t) do
        local at = i <= 5 and i + 2 or i * 2 - 4
        if how == true or (f[at] or 0) ~= 0 and p[at] == f[at] and (i <= 5 or p[at + 1] == f[at + 1]) then
            p[at] = 0
            if i > 5 then p[at + 1] = 0 end
        end
    end
    return E.gear(p) or 'g0.0.0.0.0.0.0.0.0.0.0.0.0'
end
-- A taught NPC can have a second body for a fight (it casts and carries its name as its teacher does in one, see fighters.lua):
-- that one is shown while your weapon is drawn. Only for yourself; //dup fight twin turns it off
E.STAY = 4.5
function E.fight_body(name, n)
    if name ~= me or st.opt.one_body or (E.doing ~= 1 and not E.stay) then return n end
    local t = E.F and E.F.twin and E.F.twin[n]
    return t or n
end
-- (0.70.100) //dup play out of a fight: shows the body for a fight for as long as the move takes, when it only fits that one. -> how many
-- seconds until that body is there (0: it's there already, or not needed)
E.TO_FIGHT = 1.5
function E.fight_for(n, a, long)
    if E.doing == 1 or st.opt.one_body or not (E.F and E.F.twin and E.F.twin[n]) or E.riding[me] then return 0 end
    local now = os.clock()
    if not E.stay and E.KEEP_MOVES[n] and E.KEEP_MOVES[n][a] then return 0 end      -- (one of its own: that has a file for this body, too)
    local wait = E.stay and math.max(0, (E.stay_from or 0) - now) or E.TO_FIGHT
    if not E.stay then E.redo, E.stay_from = true, now + E.TO_FIGHT end
    E.stay = math.max(E.stay or 0, now + wait + long + 0.6)
    return wait
end
function E.dress(id, original, d, name, injected)
    local at = MODELS[id]
    if #d < at + 16 or #original < at + 16 then return d end
    if id == 0x051 and d:sub(0x17, 0x18) == MARK then return d end          -- our own, coming past again
    if u16(original, at + 15) == 0xFFFF then return d end                    -- someone really playing a monster
    local w = original:sub(at - 1, at + 16)
    if not injected and id == 0x051 and E.settling and E.worn[name] ~= w then E.settling.at = os.clock() + 1.5 end      -- (still dressing)
    if not injected then E.worn[name] = w elseif E.worn[name] then w = E.worn[name] end
    local look, n = E.look_of(name), beast_now(name)
    local new
    -- no blinking: what's drawn now stays, except when this comes because something was changed here
    local thaw = injected or id == 0x00A or E.thaw[name]
    if id == 0x00D then E.thaw[name] = nil; local q = E.bare[name]; if q and not q.seen then q.seen = os.clock() end end
    local m = not thaw and not n and mob_of(name) or nil
    local drawn = m and no_blink(name, m) and from_memory(m) or nil
    local open = (drawn or st.locked[name]) and not n and open_now(name, w, drawn and not st.locked[name] and E.group(name, m) or nil)
    if open then
        if drawn then
            local o = {drawn:sub(1, 2)}
            for i = 1, 8 do o[i + 1] = (open[i] and w or drawn):sub(i * 2 + 1, i * 2 + 2) end
            drawn = table.concat(o)
        end
        if st.locked[name] and look then look = opened(look, name, open) end
    end
    if n then
        -- while a zone loads the game gets your real body: in Monstrosity a monster there comes with other things switched on too
        if E.way_of(name) == 'look' and id ~= 0x00A then new = two(E.fight_body(name, n)) .. w:sub(3, 16) .. '\255\255' else new = w end
    elseif look and not E.beast(look) then
        w = drawn or w
        new = swapped(E.mix(w, look))
        if new ~= E.mix(w, look) then            -- (a piece you chose isn't swapped)
            local a, b, p = E.mix(w, look), new, E.parts(look)
            local o = {p[2] > 0 and a:sub(1, 1) or b:sub(1, 1), p[1] > 0 and a:sub(2, 2) or b:sub(2, 2)}
            for i = 1, 8 do o[i + 2] = (p[i <= 5 and i + 2 or i * 2 - 4] > 0 and a or b):sub(i * 2 + 1, i * 2 + 2) end
            new = table.concat(o)
        end
    elseif look then new = w                     -- (a monster, but not at this moment)
    else
        local now = d:sub(at - 1, at + 16)
        new = E.dim(name, drawn or swapped(now))
        if new == now then return d end
    end
    if look and name ~= me then new = E.dim(name, new) end      -- (0.84: no glow on other players' weapons, see afterglow.lua)
    d = d:sub(1, at - 2) .. new .. d:sub(at + 17)
    if id == 0x051 then d = d:sub(1, 0x16) .. MARK .. d:sub(0x19) end
    return d
end
windower.register_event('incoming chunk', function(id, original, d, injected, blocked)
    if not st then return end
    if id == 0x028 then E.cast_seen(original, injected, blocked) elseif id == 0x029 then E.cast_refused(original) end
    if blocked then return end
    if id == 0x050 then if not injected then E.equipped(original) end return end
    if (id == 0x028 or id == 0x029) and not injected then E.name_heard(id, original) end
    if id == 0x028 then
        if not injected and E.keep(original) then return true end
        if not injected then
            E.blue_comes(original); E.may_call(original)
            E.pet_acts(original)
        end
        return E.own_move(d, injected)
    end
    if id == 0x038 and not injected and #original >= 16 then      -- (the server has somebody play a part: kesu, sdep ...)
        local who, part = u32(original, 5), original:sub(13, 16)
        local t = E.trusts[who] or E.went[who]
        if t and t.pet then
            E.hear(who, '38:' .. part:gsub('[^%w]', '?'))
            if part == 'sdep' or part == 'kesu' then E.goes(t, part) end
        end
        return
    end
    if id == 0x067 or id == 0x068 then
        if not injected then for _, t in pairs(E.trusts) do if t.pet then E.hear(t.id, ('%02x:'):format(id) .. original:sub(5, 16):gsub('.', function(c) return ('%02x'):format(c:byte()) end)) end end end
        return
    end
    if id == 0x00E then
        if injected or #original < 0x32 then return end
        local left = E.still_leaving(original)
        if left then return left end
        local new = E.trust_hold(original, E.trust_chunk(original, d))
        if new ~= d then return new end
        return
    end
    if id ~= 0x051 and id ~= 0x00D and id ~= 0x00A and id ~= 0x037 then return end
    local was = d
    if id == 0x051 and not injected and original ~= d then E.rival(original, d) end
    if id == 0x00D then
        if #d < 0x20 then return end
        local uid, flags = u32(original, 5), original:byte(0x0B)
        if bit.band(flags, 0x20) ~= 0 then if E.who[uid] then E.sent[E.who[uid]] = nil end; E.swings_of[uid], E.fights_of[uid] = nil, nil; E.who[uid], E.said[uid] = nil, nil; return end      -- gone
        local n = bit.band(flags, 8) ~= 0 and #original > 0x5A and original:match('^%a+', 0x5B)
        if n and not injected then E.who[uid] = n end
        n = E.who[uid]
        if not n then
            local m = windower.ffxi.get_mob_by_index(u16(original, 9))
            n = m and m.id == uid and m.name or nil
            if not n then return end
            E.who[uid] = n
        end
        if bit.band(flags, 4) ~= 0 and n ~= me and not injected and #original >= 0x27 then      -- (the color of their linkshell)
            local c = original:sub(0x25, 0x27)
            if c == '\0\0\0' then c = nil end
            if c ~= E.shell[n] then
                E.shell[n] = c
                if (st.looks['*shell'] or st.each['*shell']) and bit.band(flags, 0x10) == 0 then E.again(n) end
            end
        end
        if bit.band(flags, 4) ~= 0 and n ~= me then
            local r = mounted(original:byte(0x20)) or nil
            if r ~= E.riding[n] then E.riding[n] = r; if st.mount == 'real' and E.beast(E.look_of(n)) then E.again(n) end end
            if r and on_foot(n) then d = d:sub(1, 0x1F) .. '\0' .. d:sub(0x21) end
        end
        if E.riding[n] and on_foot(n) then       -- (place and speed come without the rest, too)
            if bit.band(flags, 1) ~= 0 then d = ridden(d, 0x1D) end
            if n == me and mounted(d:byte(0x20)) then d = d:sub(1, 0x1F) .. '\0' .. d:sub(0x21) end
        end
        if bit.band(flags, 0x10) ~= 0 then
            if not injected then E.said[uid] = original end
            d = E.dress(id, original, d, n, injected)
            E.sent[n] = E.way_of(n) == 'look' and beast_now(n) or nil
        elseif n ~= me and not injected then d = E.still_beast(n, d) end
        if n ~= me and not injected then d = E.swing_hold(uid, original, d) end
        if E.hover then E.hover_packet(n, original, d) end
        if E.way_of(n) == 'costume' and #d >= 0x32 then local b = beast_now(n); if b then d = d:sub(1, 0x30) .. two(b) .. d:sub(0x33) end end
    elseif id == 0x037 then                      -- yourself: buffs, speed, and the costume
        if #d < 0x46 then return end
        if not injected then
            E.mine = original
            local c = original:sub(0x32, 0x34)
            if c == '\0\0\0' then c = nil end
            if c ~= E.my_shell then
                E.my_shell = c
                if st.looks['*shell'] or st.each['*shell'] then for n in pairs(E.shell) do E.again(n) end end
            end
            if E.zoned and not E.zoned[2] then   -- the first word about you in the new zone: the monster goes on at once, while the screen is still loading
                E.zoned[2], E.redo = os.clock(), true
            end
            local now = original:byte(0x31)
            if now ~= E.doing then E.down_note(now) end
            if now == 0 and E.doing == 1 then E.ended = os.clock() end
            -- (0.70.27) Out of a fight the game lets go of the lock-on by itself, but shown as a monster it stayed locked on the mob.
            -- So if it's still on a moment later, it's let go here, the same as toggling it yourself. Written to data/moves_<name>.txt
            if now == 0 and E.doing == 1 and beast_now(me) then
                local p0 = windower.ffxi.get_player()
                E.legs_note(('%s  fight over: lock-on %s'):format(os.date('%H:%M:%S'), tostring(p0 and p0.target_locked)))
                coroutine.schedule(function()
                    local p1 = windower.ffxi.get_player()
                    if st and not E.trace and p1 and p1.status == 0 and p1.target_locked then      -- (not during a trace: it shows what the game does)
                        E.legs_note(('%s  still locked on after the fight: let go'):format(os.date('%H:%M:%S')))
                        windower.send_command('input /lockon')
                    end
                end, 0.01)      -- (0.70.30: at the next frame, as quick as the game does it for a player: 0.6 s, then 0.15 s felt slow)
            end
            if now ~= E.fighting then E.fight_note(now) end
            if now ~= E.doing then local p = windower.ffxi.get_player(); if p then E.seen(p.id, 'status ' .. now) end end
            if (now == 1) ~= (E.doing == 1) and not st.opt.one_body then      -- (weapon drawn or put away: the other body of a taught NPC)
                local b = beast_now(me)
                if b and E.F and E.F.twin and E.F.twin[b] then
                    -- (drawn: at once. Put away: a few seconds later, or the move that ended the fight would be cut off)
                    if now == 1 then if E.stay then E.stay = nil else E.redo = true end else E.stay = os.clock() + E.STAY end
                end
            end
            if now ~= 0 and E.move and (now ~= 1 or E.move.waits) then if E.move.waits then E.held_at = os.clock() end; E.move = nil end      -- (knocked out, or already in the next fight)
            E.doing = now
            local r = mounted(original:byte(0x31)) or nil
            if r ~= E.riding[me] then
                E.riding[me] = r
                if E.beast(E.look_of(me)) then
                    if st.mount == 'real' then E.redo = true      -- (at the next frame: yourself on it, or the monster again)
                    elseif r and on_foot(me) and not E.told then E.told = true; msg('You\'re riding, only without the mount. To get off: /dismount or //dup dismount') end
                end
            end
        end
        d = E.yourself(d)
        if not injected then d = E.hold(d, 0x31) end
    else
        if id == 0x00A and mounted(original:byte(0x20)) and on_foot(me) then d = ridden(d, 0x1D); d = d:sub(1, 0x1F) .. '\0' .. d:sub(0x21) end
        d = E.dress(id, original, d, me, injected)
    end
    if d ~= was then return d end
end)

function E.yourself(s)                           -- message 0x037 as it should reach the game
    local b = beast_now(me)
    local c = b and E.way_of(me) == 'costume'
    if c then s = s:sub(1, 0x44) .. two(E.fight_body(me, b)) .. s:sub(0x47) end
    -- (0.70.49) a costume going while a look is on (Ark Angel HM, a costume, to MR, a look): the look had come before the costume went,
    -- so the game showed your own body. So the look once more, after this
    if E.sent_costume and not c and b then
        E.legs_note(('%s  [switch] costume off under look %d: look again at 0.1 and 0.5 s'):format(os.date('%H:%M:%S'), b))
        for _, t in ipairs({0.1, 0.5}) do coroutine.schedule(function() if st and beast_now(me) and not E.sent_costume then E.look_again() end end, t) end
    end
    E.sent_costume = c or nil
    if mounted(s:byte(0x31)) and on_foot(me) then s = ridden(s, 0x2D, true); s = s:sub(1, 0x30) .. '\0' .. s:sub(0x32) end
    return s
end
-- What you really wear when memory doesn't tell, because you're drawn as a monster right now (the addon was loaded again): the
-- server's last message about it, or what was written down when the addon closed
local BODY = string.char(0, 1, 0, 16, 0, 32, 0, 48, 0, 64, 0, 80, 0, 96, 0, 112, 0, 128)
function E.last_gear()
    local d = windower.packets.last_incoming and windower.packets.last_incoming(0x051)
    if type(d) == 'string' and #d >= 22 and d:sub(0x17, 0x18) ~= MARK and u16(d, 21) ~= 0xFFFF and (d:byte(6) or 0) >= 1 and d:byte(6) <= 8 then return d:sub(5, 22) end
    if #st.gear == 36 then return (st.gear:gsub('%x%x', function(q) return string.char(tonumber(q, 16)) end)) end
end
function E.monster_drawn() local m = mob_of(me); return m and from_memory(m) == nil or false end      -- is it a monster that's on your screen?
-- show it now, not at their next change of gear
function E.again(name)
    if name:sub(1, 1) == '@' then return elseif name:sub(1, 1) == '#' or E.crowd_of[name] and E.crowd_of[name].npc then E.folk_at = 0; return end
    E.ask[name], E.thaw[name] = true, true
end
function E.look_again()                         -- (0.70.49) your look to the game once more, nothing else
    E.legs_note(('%s  [switch] look again: now %s, costume %s'):format(os.date('%H:%M:%S'), tostring(beast_now(me)), tostring(E.sent_costume)))
    local w = E.worn[me] or E.last_gear() or BODY
    local raw = '\81\12\0\0' .. w .. '\0\0'
    -- (0.70.51) sent alone the look didn't take (log: sent twice, still your own body). So first your own gear (marked: passes
    -- untouched), then the look: a change, as when a look is put on from your own body, which works
    local real = E.worn[me] or E.last_gear()
    if real then windower.packets.inject_incoming(0x051, '\81\12\0\0' .. real .. MARK) end
    windower.packets.inject_incoming(0x051, E.dress(0x051, raw, raw, me, true))
end
function E.show(name)
    if name:sub(1, 1) == '@' then E.trust_at = 0; return end      -- (a moment later, see trust_tick)
    if name ~= me then return E.again(name) end
    if E.my_legs then E.my_legs() end
    E.legs_note(('%s  [switch] show %s, way %s, costumed %s, sent costume %s'):format(os.date('%H:%M:%S'), tostring(beast_now(me)), E.way_of(me), tostring(E.costumed), tostring(E.sent_costume)))
    local w = E.worn[me] or not E.back[me] and from_memory(mob_of(me)) or E.last_gear()      -- (a monster a moment ago: that's what is in memory)
    if w then E.worn[me] = w
    elseif beast_now(me) then w = BODY           -- (a monster doesn't need to know your gear)
    else return false end
    local raw = '\81\12\0\0' .. w .. '\0\0'
    windower.packets.inject_incoming(0x051, E.dress(0x051, raw, raw, me, true))
    if E.way_of(me) == 'costume' or E.costumed or E.riding[me] then
        E.legs_note(('%s  [switch] show: costume message, way %s, costumed %s'):format(os.date('%H:%M:%S'), E.way_of(me), tostring(E.costumed)))
        local s = E.mine or windower.packets.last_incoming and windower.packets.last_incoming(0x037)
        if s and #s >= 0x46 then
            local b = E.way_of(me) == 'costume' and beast_now(me)
            E.costumed = b and true or nil
            windower.packets.inject_incoming(0x037, E.yourself(s))
        end
    end
    return true
end
-- others: the game is told again what the server last said about them, with only their look in it. Nothing goes out for that. Only when the
-- server hasn't said anything about them since the addon was loaded, it's asked once, as the game does when it meets them (0x016)
E.said = {}                                      -- id -> the server's last whole message about that player
function E.say_again(m)
    local s = E.said[m.id]
    if not s or u16(s, 9) ~= m.index then return false end
    local d = s:sub(1, 0x0A) .. '\16' .. s:sub(0x0C)
    windower.packets.inject_incoming(0x00D, st.on and E.dress(0x00D, d, d, m.name, true) or d)
    return true
end
function E.asking(now)
    if not next(E.ask) or now < (E.ask_at or 0) then return end
    E.ask_at = now + 0.15
    local name = next(E.ask)
    E.ask[name] = nil
    if name:sub(1, 1) == '*' then
        for i = 0x400, 0x6FF do
            local m = windower.ffxi.get_mob_by_index(i)
            if m and m.name and m.name ~= me and m.name ~= '' and not st.looks[m.name] then
                if E.is_in(name, m.name) then E.again(m.name) end
            end
        end
        return
    end
    local m = windower.ffxi.get_mob_by_name(name)
    if m and m.index and m.index >= 0x400 and m.index < 0x700 and not E.say_again(m) then windower.packets.inject_outgoing(0x016, '\22\4\0\0' .. two(m.index) .. '\0\0') end
end

----------------------------------------------------------------------------- a monster's own moves
-- A weapon skill is played with a move made for your race, which a monster doesn't have. So the message about it (0x028) says
-- "monster move" instead, with one its family really uses. What it did, to whom, and its name in the log stay as they were.
local function bits(d, at, n)                    -- at: counted from the message's first bit
    local v, k = 0, 1
    for i = at, at + n - 1 do
        local b = d:byte(math.floor(i / 8) + 1) or 0
        if math.floor(b / 2 ^ (i % 8)) % 2 == 1 then v = v + k end
        k = k * 2
    end
    return v
end
local function with_bits(d, at, n, v)
    local t = {d:byte(1, -1)}
    for i = at, at + n - 1 do
        local j, p = math.floor(i / 8) + 1, 2 ^ (i % 8)
        local was = math.floor(t[j] / p) % 2
        local now = v % 2
        t[j] = t[j] + (now - was) * p
        v = math.floor(v / 2)
    end
    local o = {}
    for i = 1, #t do o[i] = string.char(t[i]) end
    return table.concat(o)
end
-- Only moves this very body can do: a newer model of the same kind can have other bones, or lack a motion. Then the effects would
-- play while it stands still. The lists in monsters.lua don't know every monster, so the game's files are searched too: a move's
-- motions are made for one skeleton, and start the way that monster stands. -> its moves, or nil when there are none for it
E.can_do, E.indexed = {}, false
function E.taught_move(n, a)                     -- is that one of its teacher's moves?
    local zoo, d = E.monsters(), E.kin(n)
    if d == n then return false end
    for _, x in ipairs(zoo.moves and zoo.move_of and zoo.moves[zoo.move_of[d]] or {}) do if x == a then return true end end
    return false
end
local ANY = {44}                                 -- a plain blow as a special move, done with the body's own motions: for one with no moves
E.NOT_ITS = {}
for _, n in ipairs({26, 1829, 1830, 2436}) do E.NOT_ITS[n] = setmetatable({}, {__index = function(_, a) for _, x in ipairs(E.float_list(1414)) do if x == a then return true end end end}) end      -- (those made for Odin on foot)
for _, n in ipairs({788, 1430, 1467, 3117}) do E.NOT_ITS[n] = {[1429] = true} end      -- (Ark Angel GK: no Typhonic Arrow)
-- (0.70.58) bodies that keep the moves they had before they were taught, besides their teacher's: found the way they were for the
-- body on its own (what fits its own model, and what was found for it since), not a list written here (the Star Sybil)
E.OWN_TOO = {[3039] = true}                         -- (true: all of them; a number: only that one of its list. The Star Sybil had one, 2340: her 5th after Shantotto II's 4)
-- (0.70.62) and its motions made again for the bones of each of its bodies (fighters.lua): in the move's own file for the body for a
-- fight, and under a stand-in number for the body out of one (696, an Exoplate's Phase Shift, never seen with these). The game
-- plays a move's motions on whatever body it's shown on, and hers were made for her own bones: she bent, and her staff lay on the floor
E.KEEP_MOVES = {[3039] = {[2340] = 696}}
function E.keep_moves(n)
    local l, root = {}, ((windower.ffxi_path or ''):gsub('[/\\]+$', '')) .. '/'
    for a, alt in pairs(E.KEEP_MOVES[n] or {}) do
        local src, other = E.file_no(E.move_file(a)), E.file_no(E.move_file(alt))
        if src and other then l[#l + 1] = {a = a, src = src, rel = '/' .. src:sub(#root + 1), alt = '/' .. other:sub(#root + 1)} end
    end
    return l
end
function E.as_shown(id, a)                       -- the number the game is told for a move: the stand-in, on the body out of a fight
    local p = windower.ffxi.get_player()
    if not p or p.id ~= id then return a end
    local n = beast_now(me)
    local alt = n and E.KEEP_MOVES[n] and E.KEEP_MOVES[n][a]
    if not alt or not (E.F and E.F.twin and E.F.twin[n]) or E.fight_body(me, n) ~= n then return a end
    local f = io.open(E.F.root() .. '/' .. E.file_no(E.move_file(alt)):sub(#((windower.ffxi_path or ''):gsub('[/\\]+$', '')) + 2), 'rb')
    if not f then return a end
    f:close()
    return alt
end
function E.own_before(n)
    local zoo, m, l, has = E.monsters(), E.dll(), {}, {}
    if m and E.indexed then
        -- (0.70.60) asked of its original file in the game's folder: the overlay holds the body it was rebuilt into, which has other bones
        local over = m.overlay and E.F and E.F.root and E.F.root()
        if over then m.overlay('') end
        local ok, found = pcall(m.find, tostring(n))
        if over then m.overlay(over) end
        for a, deg in (ok and found or ''):gmatch('(%d+):([%d%.]+)') do
            a = tonumber(a)
            if tonumber(deg) < 5 and not has[a] then l[#l + 1] = a; has[a] = true end
        end
    end
    for _, g in ipairs(zoo.more or {}) do
        for _, x in ipairs(g[1]) do if x == n then for _, a in ipairs(g[2]) do if not has[a] then l[#l + 1] = a; has[a] = true end end end end
    end
    -- (0.70.63) the moves it keeps, made again for its bodies, whatever the lookup says: their files in the overlay have the new bodies'
    -- bones now, so the lookup no longer knows them as this body's
    local kept = {}
    for a in pairs(E.KEEP_MOVES[n] or {}) do kept[#kept + 1] = a end
    table.sort(kept)
    for _, a in ipairs(kept) do if not has[a] then l[#l + 1] = a; has[a] = true end end
    local names = zoo.names or {}
    local said = {}
    for _, a in ipairs(l) do said[#said + 1] = a .. ' ' .. (names[a] or '?') end
    E.legs_note(('%s  [moves] %d before it was taught: %s'):format(os.date('%H:%M:%S'), n, #said > 0 and table.concat(said, ', ') or 'none found' .. (E.indexed and '' or ' (the list of moves isn\'t read yet)')))
    return l
end
-- (0.72) Odin on foot. The game takes a special move's motions from the move's own file, and those have him sitting on Sleipnir. So his
-- moves are made again (fighters.lua), under numbers nobody has a move for: the game keeps rows of them with only a placeholder behind.
-- Which ones is looked up in the game's own files, always in the same order, so every window comes to the same
E.FLOAT_MOVES = {[1414] = {1441, 1442, 1443, 1444, 1445, 1447, 'Gungnir', 'Grimnir', 'Arrival'}}
E.arrive_by = {}                                 -- monster -> the number that is its entrance, for yourself: not one of its moves in a fight
E.MOVE_ROOM = {3190, 3315, 4096}                     -- (first, last, and how many bytes such a file has at most)
function E.float_list(n)
    E.floats = E.floats or {}
    local t = E.floats[n]
    if not t then
        t = {}
        local zoo, want, seen, big = E.monsters(), E.FLOAT_MOVES[n] or {}, {}, 0
        local root = ((windower.ffxi_path or ''):gsub('[/\\]+$', '')) .. '/'
        for a = E.MOVE_ROOM[1], E.MOVE_ROOM[2] do
            if #t >= #want then break end
            local path = not (zoo.names or {})[a] and E.file_no(E.move_file(a))
            if path and not seen[path] then
                seen[path] = true
                local f = io.open(path, 'rb')
                local long = f and f:seek('end')
                if f then f:close() end
                if long and long <= E.MOVE_ROOM[3] then
                    t[#t + 1] = a
                    local his = want[#t]
                    local great = type(his) == 'string' and his          -- (made from the scene and his first move)
                    if great then his = 1441 end
                    E.F.FLOATS[n].moves[a] = {src = E.file_no(E.move_file(his)), rel = '/' .. path:sub(#root + 1), charge = his == 1444 and E.file_no(E.move_file(1447)) or nil, great = great or nil, zan = great == 'Grimnir' and E.file_no(E.move_file(1447)) or nil, lance = not great and his > 1441 and his < 1444 or nil}
                    if his == 1444 then E.move_kind(0); E.kinds.buff[a] = true; if zoo.names then zoo.names[a] = 'Gathering Power' end end      -- (he gathers power in his sword: for himself, not an attack)
                    if zoo.names and zoo.names[his] then zoo.names[a] = zoo.names[his] end
                    if great and zoo.names then zoo.names[a] = great end
                    if great == 'Arrival' then E.arrive_by[n] = a; E.move_kind(0); E.kinds.buff[a] = true end
                    if great then E.long[a] = E.F.GREAT[great].long / 60 + 0.1 end      -- (its motions have names the reading of a move's length doesn't know)
                    -- (0.77.14) the others last as long as those they're made from. Read from their own number they were all 4.1 s, and your next
                    -- swing cut the end off a weapon skill
                    if not great then E.long[a] = E.lasts(E.F.FLOATS[n].of, his) end
                elseif long then big = big + 1 end
            end
        end
        E.floats[n] = t
        E.legs_note(('%s  [on foot] %d: moves %s (%d numbers passed over, their files are real)'):format(os.date('%H:%M:%S'), n, #t > 0 and table.concat(t, ' ') or 'none, no free number', big))
    end
    return t
end
E.AVATAR_LISTS = {}                               -- the lists in monsters.lua (moves) that are an avatar's
for _, k in ipairs({34, 141, 142, 143, 144, 145, 146, 148, 149, 150}) do E.AVATAR_LISTS[k] = true end
function E.fitting(n)
    local t = E.can_do[n]
    if t == nil and E.F.FLOATS[n] then               -- (Odin on foot: his own moves, made again for him)
        local l = E.F.built[n] and E.float_list(n) or {}
        t = {}
        for _, a in ipairs(l) do if a ~= E.arrive_by[n] then t[#t + 1] = a end end
        if #t == 0 then t = false end
        E.can_do[n] = t
    end
    if t == nil and E.F.DRESSED and E.F.DRESSED[n] then      -- (0.80: one in a costume, the same bones: it does what the monster does)
        local l = E.fitting(E.F.DRESSED[n].of)
        if not l then return nil end
        t = {unpack(l)}; t.still = l.still
        if E.indexed then E.can_do[n] = t end
        return t
    end
    if t == nil then
        local zoo, m = E.monsters(), E.dll()
        local l = zoo.moves and zoo.move_of and zoo.moves[zoo.move_of[E.kin(n)]] or {}
        -- (taught by somebody with other bones: only the teacher's moves whose motions were made again for this body, and are in its file)
        local other = E.kin(n) ~= n and not E.F.same_bones(n)
        -- (one that was put on its teacher's bones does what its teacher does: every question about what fits is asked of the teacher)
        local body = E.F.way[n] == 'onto' and E.kin(n) or n
        local got = other and st and st.opt.teacher_moves and E.F.moves[n] or {}
        local full, some, have = {}, {}, {}
        for _, a in ipairs(l) do
            local f = other and (got[a] and 2 or 0) or m and tonumber(m.fits(tostring(body), tostring(a))) or 2
            -- (0.83.9) an avatar's plain magic (Blizzard IV ...) brings no motion: it starts the avatar's own casting (shbk), so it fits, too
            if f == 0 and not other and E.AVATAR_LISTS[zoo.move_of[E.kin(n)]] then
                E.move_kind(0)
                if (E.kinds.magic or {})[a] and E.routines(n).shbk then f = 2 end
            end
            if f == 2 then full[#full + 1] = a; have[a] = true elseif f == 1 then some[#some + 1] = a end
        end
        -- (one that was taught does its teacher's own moves, where the teacher has a list of them: not everything else that
        -- would fit a body of that build, like an archer's shot for somebody taught by Maat)
        local taught = body ~= n and #full > 0
        if m and E.indexed and not taught then
            for a, deg in m.find(tostring(body)):gmatch('(%d+):([%d%.]+)') do
                a = tonumber(a)
                if tonumber(deg) < 5 and not have[a] then full[#full + 1] = a end
            end
        end
        t = #full > 0 and full or #some > 0 and some or false
        if not zoo.extra then                    -- model number -> the moves found for it since
            zoo.extra = {}
            for _, g in ipairs(zoo.more or {}) do for _, x in ipairs(g[1]) do zoo.extra[x] = g[2] end end
        end
        if zoo.extra[body] and not taught then
            t = t and t ~= some and t or {}
            local has = {}
            for _, a in ipairs(t) do has[a] = true end
            for _, a in ipairs(zoo.extra[body]) do if not has[a] then t[#t + 1] = a end end
        end
        if zoo.shows and zoo.shows[body] then t = {unpack(zoo.shows[body])}; t.still = true end     -- (the effects alone: the body has no motions)
        -- (0.70.41) moves found for a body only because its motions would fit, that it never uses (Ark Angel GK and Typhonic Arrow)
        if t and E.NOT_ITS[n] then local u = {}; for _, a in ipairs(t) do if not E.NOT_ITS[n][a] then u[#u + 1] = a end end; u.still = t.still; t = #u > 0 and u or false end
        local keep = st and st.opt.keep and st.opt.keep[n]      -- (a taught NPC: of its own moves only the one you chose)
        -- (One taught by somebody with other bones: the game plays a special move with the motions in the move's own file, made for
        -- the bones of the monster it belongs to, and this body is bent out of shape by them. What was found for it by likeness
        -- (a Mandragora's Head Butt for Tiana) is no better. So it has a plain blow, with its teacher's swing, and the one you chose)
        if other and t and not t.still and not E.listing_own then
            local u = {}
            for _, a in ipairs(t) do if keep == 'all' or a == keep or got[a] then u[#u + 1] = a end end
            t = #u > 0 and u or false
        elseif keep and keep ~= 'all' and t and E.kin(n) ~= n and not other then
            local u = {}
            for _, a in ipairs(t) do if a == keep or E.taught_move(n, a) then u[#u + 1] = a end end
            if #u > 0 then t = u end
        end
        -- (0.70.57-58) moves of its own a body keeps besides its teacher's, at the end of its list (the Star Sybil)
        if E.OWN_TOO[n] and E.kin(n) ~= n then
            t = t or {}
            local has = {}
            for _, a in ipairs(t) do has[a] = true end
            local own = E.own_before(n)
            if type(E.OWN_TOO[n]) == 'number' then own = {own[E.OWN_TOO[n]]} end
            for _, a in ipairs(own) do if not has[a] then t[#t + 1] = a end end
            if not E.indexed then t = #t > 0 and t or false; return t or nil end      -- (asked again once the moves are read)
        end
        E.can_do[n] = t
    end
    return t or nil
end
function E.index_tick()                          -- reads what moves there are: a few each frame, once, when there's a monster to know it for
    if E.indexed or not (beast_now(me) or W.open and W.beast_seen) then return end
    local m = E.dll()
    if not m then return end
    local stop = os.clock() + 0.002
    repeat if m.index('2') == 'done' then E.indexed, E.can_do, W.dirty = true, {}, true; return end until os.clock() >= stop
end
-- //dup scan: all the game's moves and monsters in one file, to find out which belong together (libs/_DressScan.dll). One window is enough
function E.scan_start()
    if E.scan then return msg('The scan is running already: ' .. (E.scan.at or '0') .. '%.') end
    local ok, m = pcall(function() E.dll(); return require('_DressScan') end)
    if not ok or type(m) ~= 'table' then return msg('libs/_DressScan.dll could not be loaded.') end
    local why = m.start(((windower.ffxi_path or ''):gsub('[/\\]+$', '')), DATA .. 'scan_' .. me .. '.txt')
    if why then return msg('The scan can\'t start: ' .. why) end
    E.scan = {m = m, told = 0}
    msg('Scanning the game\'s moves and monsters. It takes a minute or two, you can go on playing.')
end
function E.scan_tick()
    local q = E.scan
    if not q then return end
    q.at = q.m.step('5')
    if q.at == 'done' then E.scan = nil; msg('The scan is done: data/scan_' .. me .. '.txt')
    elseif q.at == 'failed' then E.scan = nil; msg('The scan failed.')
    elseif tonumber(q.at) >= q.told + 25 then q.told = q.told + 25; msg('Scan: ' .. q.at .. '%') end
end
function E.swings(n)                             -- its normal attacks: numbers, and how long one takes
    E.swung = E.swung or {}
    local t, now = E.swung[n], E.F and E.F.built and E.F.built[n] or nil
    if not t or t.of ~= now then                  -- (its file was made anew meanwhile: they may be quicker)
        t = {long = 0, of = now}
        local s, m = E.what(n) .. ' ', E.dll()
        for i = 0, 9 do
            if s:find(' at' .. i .. ' ', 1, true) then
                local st_ = m and m.steps(tostring(n), tostring(-1 - i)) or ''
                if st_ ~= '' then t[#t + 1] = i; t.long = math.max(t.long, tonumber(st_:match(':(%d+):')) / 100) end
            end
        end
        if E.F and E.F.FLOATS and (E.F.FLOATS[n] or E.F.quick and E.F.quick[n] and E.F.told) and t.long > 2.5 then t.long = t.long / (E.F.SWING_FAST or 1) end      -- (0.77.11: what was read are the times of the Odin he's made from)
        E.swung[n] = t
    end
    return t
end
function E.brief(n)                              -- in a word: 'fights', 'walks' or 'stands' (E.others also says 'only moves': no normal attacks, but special ones)
    local s = E.what(n) .. ' '
    if s:sub(1, 1) == 'd' then return 'person' elseif s == ' ' or s:find('?', 1, true) then return '' end
    return s:find(' at%d ') and 'fights' or (s:find(' wlk ') or s:find(' run ')) and 'walks' or 'stands'
end
local function bare(s) return (s:gsub('%b()', ''):gsub('%s+%d+%s*$', ''):gsub(' Prime', ''):gsub(' Image', ''):gsub('%s+$', '')) end
function E.others(n)                             -- the other models of that kind: {name, number, what it does}, fighters first
    local zoo, names, l, seen = E.monsters(), {}, {}, {[n] = true}
    for _, e in ipairs(zoo.list) do if e[2] == n then names[bare(e[1]):lower()] = true end end
    for _, e in ipairs(zoo.all) do
        if type(e[2]) == 'number' and not seen[e[2]] and names[bare(e[1]):lower()] then
            local b = E.brief(e[2])
            if (b == 'walks' or b == 'stands') and E.fitting(e[2]) then b = 'only moves' end
            if b ~= '' and b ~= 'person' then seen[e[2]] = true; l[#l + 1] = {e[1], e[2], b, b == 'fights' and #E.swings(e[2]) or 0} end
        end
    end
    local RANK = {fights = 1, ['only moves'] = 2, walks = 3, stands = 4}
    table.sort(l, function(a, b) if a[3] ~= b[3] then return RANK[a[3]] < RANK[b[3]] end if a[4] ~= b[4] then return a[4] > b[4] end return E.order(a[1]) < E.order(b[1]) end)
    return l
end
-- Job abilities are played with motions of players, which twist a monster's body. Instead, as monsters have it: a short gesture of its
-- own with a little light (505, their command to a pet), their Provoke (1219), the coloured flash of a 2-hour ability (432 to 439), or
-- a blow for what hits somebody
-- What most abilities look like, to choose from (//dup ja). All but the rabbits' dust use only motions every monster has
E.GESTURES = {gesture = 505, dust = 2, sand = 464, whirl = 170, cloud = 463, flash = 435, howl = 354, shine = 1696, guard = 85, cocoon = 90}
function E.gesture(n)                            -- the one to show on monster n: what was chosen, or any, never the same twice in a row
    if st.gesture ~= 'random' then return E.GESTURES[st.gesture] or 505 end
    local l, m = {}, E.dll()
    for k, a in pairs(E.GESTURES) do
        if a ~= E.last_gesture and (k ~= 'dust' or m and m.fits(tostring(n), '2') == '2') then l[#l + 1] = a end      -- (dust: only for who can jump like a rabbit)
    end
    E.last_gesture = l[math.random(#l)]
    return E.last_gesture
end
E.SWINGS = {435, 1696, 463, 170, 464}             -- flash, shine, cloud, whirl, sand: effects without a motion of the body's
function E.play_move(a) local p = windower.ffxi.get_player(); if p then E.P.act(p.id, 11, 1, 2, a) end end      -- on yourself, only here
-- Which moves heal and which strengthen, so that what helps somebody looks like it, and what hits looks like an attack (kinds.lua)
E.PLAIN = {buff = {5, 354}, heal = {354}}         -- for a monster without one of its own: a glowing cloud, or light that rises (no movement in them)
E.HEALS = {[7] = 1, [24] = 1, [25] = 1, [102] = 1, [103] = 1, [122] = 1, [224] = 1, [238] = 1, [263] = 1, [276] = 1, [306] = 1, [318] = 1, [357] = 1, [367] = 1, [373] = 1}      -- messages: so many HP (MP) are recovered
function E.move_kind(a)                            -- 'heal' | 'buff' | nil: an attack
    if E.kinds == nil then local ok, k = pcall(require, 'kinds'); E.kinds = ok and type(k) == 'table' and k or {heal = {}, buff = {}} end
    return E.kinds.heal[a] and 'heal' or E.kinds.buff[a] and 'buff' or nil
end
function E.support(n, how)
    local l = {heal = {}, buff = {}}
    for _, a in ipairs(E.fitting(n) or {}) do local k = E.move_kind(a); if k then table.insert(l[k], a) end end
    local q = #l[how] > 0 and l[how] or how == 'heal' and l.buff or {}
    if not q[1] then q = E.PLAIN[how] end
    return q[math.random(#q)]
end
function E.attacks(l)                            -- the list without those, unless there's nothing else
    local q = {still = l.still}
    for _, a in ipairs(l) do if not E.move_kind(a) then q[#q + 1] = a end end
    return q[1] and q or l
end
-- A pet has time for its long moves: all of its attacks come, in turn and mixed, none twice until each was there. For a Blood Pact that is
-- magic (or half of it, or a breath) it's one of those that are magic, a Megaflare for a Meteor Strike
E.PACTS = {}
for n in ('searing light/holy mist/meteorite/howling moon/lunar bay/impact/inferno/fire ii/fire iv/meteor strike/conflag strike/flaming crush/burning strike/'
    .. 'earthen fury/stone ii/stone iv/geocrush/tidal wave/water ii/water iv/grand fall/aerial blast/aero ii/aero iv/wind blade/diamond dust/blizzard ii/blizzard iv/'
    .. 'heavenly strike/judgment bolt/thunder ii/thunder iv/thunderstorm/thunderspark/ruinous omen/nether blast/night terror/clarsach call/tornado ii/sonic buffet/zantetsuken/level ? holy'):gmatch('[^/]+') do E.PACTS[n] = true end
E.turns = {}
function E.is_magic(d, id)
    local ok, res = pcall(require, 'resources')
    local r = ok and res.job_abilities and res.job_abilities[id or bits(d, 86, 16)] or {}
    local name = (r.en or r.english or ''):lower()
    return E.PACTS[name] or name:find('breath', 1, true) ~= nil
end
function E.pet_move(n, l, magic)
    E.move_kind(0)
    local known, q = E.kinds.magic or {}, {}
    if magic then for _, a in ipairs(l) do if known[a] then q[#q + 1] = a end end end
    if not q[1] then q = l end
    local used = E.turns[n] or {}
    E.turns[n] = used
    local left, last = {}, used.last
    for _, a in ipairs(q) do if not used[a] then left[#left + 1] = a end end
    if not left[1] then
        for _, a in ipairs(q) do used[a] = nil; if a ~= last or #q == 1 then left[#left + 1] = a end end
    end
    local a = left[math.random(#left)]
    used[a], used.last = true, a
    return a
end
function E.helps(d, id)                          -- what that action does for its first target: 'heal' | 'buff' | nil
    if E.HEALS[bits(d, 230, 10)] then return 'heal' end
    local to = bits(d, 150, 32)
    if to == id or E.ours[to] or E.trusts[to] then return 'buff' end
    local w = windower.ffxi.get_mob_by_id(to)
    if w and (w.in_party or w.in_alliance or not w.is_npc and (w.index or 0) >= 0x400 and (w.index or 0) < 0x700) then return 'buff' end
end
function E.ability_move(id, n, helps)
    local ok, res = pcall(require, 'resources')
    local r = ok and res.job_abilities and res.job_abilities[id] or {}
    local name, kind = r.en or r.english or '', r.type or ''
    if name == 'Provoke' then return 1219 end
    if r.recast_id == 0 or r.recast_id == 254 then return 432 + id % 8 end
    if kind == 'Step' or kind:find('^Flourish') or name:find('Jump$') then
        local m = E.dll()
        if m and m.fits(tostring(n), '44') == '2' then return 44 end
    end
    if helps and st.gesture == 'random' then
        return E.support(n, (helps == 'heal' or name:find('Waltz') or name:find('Heal') or name == 'Chakra' or name == 'Vivacious Pulse' or name == 'Benediction') and 'heal' or 'buff')
    end
    return E.gesture(n)
end
-- Casting: a monster's body knows how to cast white and black magic, songs, ninjutsu and how to summon (cawh, cabk, caso, canj, casm: also
-- what the messages say). It doesn't know the three newer ways and stands still: calling a trust looks like summoning then, start and
-- end. Blue magic and geomancy have no such start: their end (shbl, shge) is in each spell's own file and a monster has none, so a start
-- of another kind would never end, and you'd glide around in the casting pose. So geomancy stays as it is. Blue magic's is put together from
-- what every monster can use (see E.pose)
local function four(t) return t:byte(1) + t:byte(2) * 256 + t:byte(3) * 65536 + t:byte(4) * 16777216 end
local CASTS = {[four('cafa')] = four('casm'), [four('spfa')] = four('spsm')}
-- The next swing ends a move that's still going on, and with a lot of haste it comes soon. So it's remembered how long you (and each
-- trust) had after the last few weapon skills, and a move is chosen that's done by then: any of those, or of the two or three shortest
E.LONGEST, E.long, E.room, E.watching, E.last_swing, E.last_hits = 9, {}, {}, {}, {}, {}
local function lasts(n, a)                       -- seconds (the game's file is read once)
    if E.long[a] then return E.long[a] end
    local m, last = E.dll(), 0
    for from, long in (m and m.steps(tostring(n), tostring(a)) or ''):gmatch('(%d+):(%d+):') do last = math.max(last, (from + long) / 100) end
    E.long[a] = math.min((last == 0 and 4 or last) + 0.1, E.LONGEST)
    return E.long[a]
end
E.lasts = lasts
function E.blue_spell(d) return bits(d, 82, 4) == 4 and E.opt('blue') and E.blue_named(bits(d, 86, 16)) or nil end
function E.blue_named(no)
    if E.blue == nil then local ok, t = pcall(require, 'blue'); E.blue = ok and type(t) == 'table' and t or {} end
    return E.blue[no]
end
-- A few monsters are blue mages in the game: a Mamool Ja, an Ahriman and Chaos have the start (cabl) and the end (shbl) in their own file.
-- They cast it their own way, start to end. The names in the file of a model are read once, when it's first needed
function E.file_of(n) return E.file_no(n < 1500 and 1300 + n or n < 3000 and 50295 + n or n < 3500 and 96907 + n or 98239 + n) end
-- A special move's file can bring motions of its own, made for the bones of the monster it belongs to. A body with other bones
-- (an NPC that was taught to fight by somebody built differently) would be bent the wrong way by them
E.brought = {}
function E.brings_motions(a)
    if E.brought[a] ~= nil then return E.brought[a] end
    local got = false
    pcall(function()
        local i = E.move_file(a)
        local f = i and io.open(E.file_no(i) or '', 'rb')
        if not f then return end
        local at = 0
        for _ = 1, 5000 do
            f:seek('set', at)
            local h = f:read(8)
            if not h or #h < 8 then break end
            local w = u32(h, 5)
            local long = math.floor(w / 128) % 524288 * 16
            if long < 16 then break end
            if w % 128 == 0x2b and long > 32 then got = true; break end
            at = at + long
        end
        f:close()
    end)
    E.brought[a] = got
    return got
end
function E.file_no(i)
    local root = (windower.ffxi_path or ''):gsub('[/\\]+$', '') .. '/'
    for k = 1, 9 do
        local dir, no = k == 1 and '' or 'ROM' .. k .. '/', k == 1 and '' or k
        local v = io.open(root .. dir .. 'VTABLE' .. no .. '.DAT', 'rb')
        local is = v and v:seek('set', i) and v:read(1)
        if v then v:close() end
        if is and is:byte() == k then
            local f = io.open(root .. dir .. 'FTABLE' .. no .. '.DAT', 'rb')
            local q = f and f:seek('set', i * 2) and f:read(2)
            if f then f:close() end
            if not q or #q < 2 then return nil end
            q = u16(q, 1)
            return ('%sROM%s/%d/%d.DAT'):format(root, no, math.floor(q / 128), q % 128)
        end
    end
end
E.blue_body = {}
function E.routines(n)                           -- what a body can do, by name: cast, shot, cabl ...
    if E.blue_body[n] then return E.blue_body[n] end
    local has = {}
    pcall(function()
        local path = E.file_of(E.kin(n))         -- (one that was taught has its teacher's ways in its file)
        local f = path and io.open(path, 'rb')
        if not f then return end
        local at = 0
        for _ = 1, 5000 do                       -- (one part after the other: its name, its kind and how long it is)
            f:seek('set', at)
            local h = f:read(8)
            if not h or #h < 8 then break end
            local w = u32(h, 5)
            local long = math.floor(w / 128) % 524288 * 16
            if long < 16 then break end
            if w % 128 == 7 then has[h:sub(1, 4)] = true end
            at = at + long
        end
        f:close()
    end)
    E.blue_body[n] = has
    return has
end
function E.casts_blue(n)
    local has = E.routines(n)
    if has.cabl and has.shbl then return true end
    has = E.F and E.F.names_in and E.F.names_in(n) or {}      -- (0.71.5: or a player's, put into the file made for it)
    return has.cabl and has.shbl or false
end
-- Everybody else gets the same thing put together. cabl is only: the blue glow (neao) and the body's casting pose (cast). shbl is: the
-- glow ends (stbl), the blue flash (shao), the body lets go (shot), the weapon is back (wash). Glow and flash are in the game's common
-- file, pose and release in each monster's own. (option glow off: the pose of black magic, as before 0.31)
-- option native: a blue spell begins with "shbl of whoever casts it, and wait for that", and times everything after it. So the body gets a cabl
-- and an shbl of its own, in this game's memory (libs/_DressCast15.dll): those for ninjutsu are made the same way, only names differ. Then
-- nothing has to be sent or changed here at all. A body loaded again is as it was in the file, so it's looked at before every blue spell
E.native = {}                                    -- id -> {its place in the list, the monster's number, what came of it, what it was last told}
function E.cast_dll()
    if E.castdll == nil then
        local ok, m = pcall(function() E.mem(); return require('_DressCast15') end)
        E.castdll = ok and type(m) == 'table' and m or false
    end
    return E.castdll
end
function E.native_for(id, index, n)              -- true: this body casts blue magic by itself
    if not E.opt('native') or not index or E.casts_blue(n) or st.blue_bad[n] or E.CAST_AS_BLACK[n] then return false end
    local m = E.cast_dll()
    if not m then return false end
    if not st.blue_ok[n] and st.blue_try ~= tostring(n) then st.blue_try = tostring(n); S.save() end      -- (should the game close now, the next start knows with which)
    local got, why = m.blue(index, id, 1)
    if got == 'done' then E.blue_sure = os.clock() + 20 elseif not E.blue_sure and st.blue_try ~= '' then st.blue_try = ''; S.later() end
    local was = E.native[id]
    if got == 'done' or why and not (was and was[3] == why and was[2] == n) then
        E.legs_note(('%s  model %d: %s'):format(os.date('%H:%M:%S'), n, got and 'has blue magic of its own now' or 'no blue magic of its own, ' .. why))
    end
    E.native[id] = {index, n, got or why, got ~= nil}
    return got ~= nil
end
function E.native_tick(now)
    if not E.blue_sure or now < E.blue_sure then return end
    E.blue_sure = nil
    local n = tonumber(st.blue_try)
    if n then st.blue_ok[n], st.blue_try = true, ''; S.later() end
end
function E.native_back()                         -- ninjutsu is ninjutsu again
    for id, q in pairs(E.native) do if q[4] and E.castdll then pcall(E.castdll.blue, q[1], id, 0) end end
    E.native = {}
end
E.posed = {}                                     -- id -> {when they began to cast blue magic, with the blue glow}
local function part(id, name) E.P.act(id, 8, four(name), 0, 0) end
-- (0.70.60) bodies whose blue magic is cast with their black magic's start and end, as all their other magic: the Star Sybil (her
-- casting is Shantotto's, and the blue glow's pose doesn't fit it)
E.CAST_AS_BLACK = {[3039] = true}
function E.pose(id, n)                           -- returns what the game is told instead of cabl, which this body doesn't know
    local glow = E.opt('glow') and not E.CAST_AS_BLACK[n]
    E.posed[id] = {os.clock(), glow}
    if not glow then return 'cabk' end
    part(id, 'neao')
    if not E.routines(n).cast then return 'neao' end
    part(id, 'cast')                             -- (on themselves, whoever the spell is for)
    return 'cast'
end
-- With fast cast a spell is out after half a second, and a big monster needs longer than that to rise. So your own pose begins when you
-- cast, not when the server answers. E.posed[id].early: the server hasn't said yet that it begins; if it never does, the pose ends
function E.cast_asked(no)
    if not st.on or not E.opt('blue') or not E.opt('early') or not E.blue_named(no) then return end
    local p, n = windower.ffxi.get_player(), beast_now(me)
    if not p or not n or E.posed[p.id] or E.casts_blue(n) or not E.routines(n).cast then return end
    if E.native_for(p.id, p.index, n) then return end
    if E.pose(p.id, n) == 'cabk' then part(p.id, 'cabk') end
    E.posed[p.id].early = os.clock()
    E.blue_cast_pose(p.id, n)
end
function E.unpose(id) local q = E.posed[id]; E.posed[id] = nil; part(id, q and q[2] and 'spbl' or 'spbk') end
function E.let_fly(id, n)                        -- the spell goes off
    local q, has = E.posed[id], E.routines(n)
    if not (q and q[2] and has.cast and has.shot) then return E.unpose(id) end
    E.posed[id] = nil
    for _, name in ipairs({'stbl', 'shao', 'shot', 'wash'}) do part(id, name) end
end
-- The spell itself is never touched or held back: the game shows its effect and its line in the log. (Until 0.31 it became a move of the
-- monster; that came twice in the log and looked like an attack.)
function E.blue_comes(d)                         -- the spell comes out: the body lets go
    if #d < 28 or bits(d, 82, 4) ~= 4 then return end
    local id = bits(d, 40, 32)
    if not E.posed[id] then
        local q = E.native[id]
        if q and q[4] and E.opt('native') and E.blue_spell(d) then E.legs_note(('%s  %s as model %d, by itself'):format(os.date('%H:%M:%S'), E.blue_spell(d)[1], q[2])) end
        return
    end
    local p = windower.ffxi.get_player()
    local n = beast_now(p and p.id == id and me or E.who[id])
    local s, q, has = E.blue_spell(d), E.posed[id], E.routines(n or 0)
    E.legs_note(('%s  %s  %s as model %s, cast for %.1f s, on %s  |  %s, %s%s'):format(os.date('%H:%M:%S'), p and p.id == id and me or E.who[id] or '?', s and s[1] or 'spell ' .. bits(d, 86, 16), tostring(n), os.clock() - E.posed[id][1], bits(d, 150, 32) == id and 'themselves' or 'another',
        E.doing == 1 and 'fighting' or 'not fighting', has.cast and has.shot and 'has the pose' or 'NO POSE FOUND', q.asked and (', began %.2f s before the server'):format(q[1] - q.asked) or ''))
    if n then E.let_fly(id, n) else E.unpose(id) end
end
function E.blue_tick(now)
    for id, q in pairs(E.posed) do if now - q[1] > (q.early and 1.5 or 15) then E.unpose(id); break end end      -- (its end never came)
end
function E.room_for(id)
    local best
    for _, g in ipairs(E.room[id] or {}) do best = math.min(best or g, g) end
    return best or 2.6
end
-- (0.77.7) Odin 2's two great moves go on for 13 seconds, and hits wait for a move's end: he stood there without a swing until the next
-- weapon skill. So in a fight one of them comes every few minutes at most (//dup fight big rare | often | never)
E.BIG, E.big_at = 180, {}
function E.without_big(id, n, l)
    local moves = E.F and E.F.FLOATS[n] and E.F.FLOATS[n].moves
    local how = st.opt.big or 'rare'
    if not moves or how == 'often' or how == 'rare' and os.clock() - (E.big_at[id] or -E.BIG) >= E.BIG then return l end
    local q = {still = l.still}
    for _, a in ipairs(l) do if not (moves[a] and moves[a].great) then q[#q + 1] = a end end
    return q[1] and q or l
end
function E.note_big(id, n, a)
    local moves = E.F and E.F.FLOATS[n] and E.F.FLOATS[n].moves
    if moves and moves[a] and moves[a].great then E.big_at[id] = os.clock() end
end
function E.choose(id, n, l)
    l = E.without_big(id, n, l)
    -- (0.83.9) you as an avatar: all of its moves in turn, the great ones too, none twice until each was there
    local zoo = E.opt('wait') and E.monsters()
    if zoo and zoo.move_of and E.AVATAR_LISTS[zoo.move_of[E.kin(n)]] then return E.pet_move(n, l, false) end
    if not E.opt('finish') or E.opt('wait') or #l < 2 then return l[math.random(#l)] end
    local q, room = {}, E.room_for(id) + 0.2
    for i, a in ipairs(l) do q[i] = a end
    table.sort(q, function(a, b) local x, y = lasts(n, a), lasts(n, b); if x ~= y then return x < y end return a < b end)
    local k = q[3] and lasts(n, q[3]) <= room + 1 and 3 or 2      -- (always a choice of two, even when nothing fits)
    while q[k + 1] and lasts(n, q[k + 1]) <= room do k = k + 1 end
    return q[math.random(k)]
end
function E.learn_tick(now)                       -- how long the moves are that may come, one at a time: no hitch at the first weapon skill
    if now < (E.learn_at or 0) then return end
    E.learn_at = now + 0.05
    if not st.on or not E.opt('ws') or not E.opt('finish') then return end
    local function next_of(n)
        for _, a in ipairs(n and E.fitting(n) or {}) do if not E.long[a] then lasts(n, a); return true end end
    end
    if next_of(beast_now(me)) then return end
    for _, t in pairs(E.trusts) do if next_of(E.trust_look(t)) then return end end
    E.learn_at = now + 1
end
-- Or every move to its end (option wait). The server sends a round of swings in one message, and the game plays all its hits whatever
-- comes after it. So a round is taken apart and the game gets one hit at a time: then the hits can stop for a move, and go on after it.
-- Abilities and the next weapon skill wait for their turn, too. Spells don't: they show the waiting ones first
E.kept = {}
function E.is_swing(d, id, kind) return kind == 1 or kind == 11 and E.trusts[id] ~= nil and not E.trusts[id].pet and bits(d, 189, 2) == 3 end
function E.split(d)                              -- a message with several hits on one enemy -> one for each
    local n = bits(d, 182, 4)
    if bits(d, 72, 10) ~= 1 or n < 2 then return {d} end
    local l, at, last = {}, 186, #d * 8
    for k = 1, n do
        local from = at
        at = at + 85                             -- (what every hit has; then, if there are: an added effect, and what came back)
        if at + 1 > last then return {d} end
        at = at + (bits(d, at, 1) == 1 and 38 or 1)
        if at + 1 > last then return {d} end
        at = at + (bits(d, at, 1) == 1 and 35 or 1)
        if at > last then return {d} end
        local size = math.ceil((186 + at - from) / 32) * 4
        local q = d:sub(1, 22) .. string.char(d:byte(23) % 64) .. ('\0'):rep(size - 23)      -- (up to bit 181)
        q = with_bits(q, 182, 4, 1)
        for o = from, at - 1, 16 do local m = math.min(16, at - o); q = with_bits(q, 186 + o - from, m, bits(d, o, m)) end
        local most = math.ceil((186 + at - from) / 8)
        l[k] = q:sub(1, 1) .. string.char(d:byte(2) % 2 + size / 2) .. q:sub(3, 4) .. string.char(most) .. q:sub(6)
    end
    return l
end
-- The game needs more than a second for each swing, and the ones it has no time for run on into the next move. With a lot of haste there
-- are more hits than that: those that wait become one swing with all their damage
E.SWING, E.SWUNG = 1.5, 1.8                      -- seconds until the next swing; until a move. For swings of 2.3 seconds; slower ones take longer
local function pace(id)
    local t = E.trusts[id]
    local n = t and E.trust_look(t) or not t and beast_now(me) or nil
    local long = n and E.swings(n).long or 0
    return long > 0 and math.max(0.7, math.min(2, long / 2.35)) or 1
end
local HITS, MISSES = {[1] = true, [67] = true}, {[15] = true, [63] = true, [282] = true}      -- what the message says: hit, critical; missed, dodged
function E.merge(a, b)                           -- two hits as one, or nil
    if bits(a, 150, 32) ~= bits(b, 150, 32) or bits(a, 82, 4) ~= bits(b, 82, 4) then return nil end
    local x, y, m, n = bits(a, 213, 17), bits(b, 213, 17), bits(a, 230, 10), bits(b, 230, 10)
    if not (HITS[m] or MISSES[m]) or not (HITS[n] or MISSES[n]) then return nil end
    if not HITS[n] then return a elseif not HITS[m] then return b end
    if x + y > 131071 then return nil end
    return with_bits(x >= y and a or b, 213, 17, x + y)
end
local function t_(id) return E.trusts[id] end
local function show_next(id, q, now)
    local e = table.remove(q.l, 1)
    if not e then return end
    q.till = now + (e.hit and E.SWING * pace(id) or 1)
    if e.came and not t_(id) then E.waited = {now - e.came, e.was, E.doing, q.hit_at and now - q.hit_at} end
    if e.hit then q.hit_at = now; E.seen(id, e.n and 'hit (' .. e.n .. ' in one)' or 'hit') end
    windower.packets.inject_incoming(0x028, e.d)                -- (a weapon skill sets its own time, see own_move)
end
function E.keep(d)                               -- true: this one waits, or comes in pieces
    if #d < 28 or not st.on or not E.opt('wait') or not E.opt('ws') then return false end
    local id, kind, now = bits(d, 40, 32), bits(d, 82, 4), os.clock()
    local p, t = windower.ffxi.get_player(), E.trusts[id]
    if not (p and p.id == id and beast_now(me) or t and E.trust_look(t)) then return false end
    local q, swing = E.kept[id], E.is_swing(d, id, kind)
    local skill = not swing and (kind == 3 or t and (kind == 11 or kind == 13))
    if not (swing or skill or kind == 6 or kind == 14 or kind == 15) then
        if q and kind ~= 7 then E.show_kept(id) end
        return false
    end
    -- A weapon skill never waits (until 0.32 it did, for the swing before it): when it kills, the enemy is dead at once, and the game shows no
    -- move against the dead. The hits that are still waiting go on after it
    if skill then
        if q then q.moving, q.hit_at = nil, nil end
        return false
    end
    local l = swing and E.split(d)
    if not q or #q.l == 0 and now >= q.till then -- nothing is going on: it may go right through
        if not swing then E.kept[id] = nil; return false end
        q = {till = 0, l = {}}; E.kept[id] = q
        if #l == 1 then q.till, q.hit_at = now + E.SWING * pace(id), now; E.seen(id, 'round of 1', true); return false end
    end
    if swing then
        for k, h in ipairs(l) do
            local last = q.l[#q.l]
            local one = last and last.hit and not (k == 2 and #q.l == 1 and now >= q.till) and E.merge(last.d, h)      -- (the first one comes at once)
            if one then last.d, last.n = one, (last.n or 1) + 1 else q.l[#q.l + 1] = {d = h, kind = kind, hit = true} end
        end
        E.last_swing[id], E.last_hits[id] = now, #l
        E.seen(id, 'round of ' .. #l, true)
    else
        q.l[#q.l + 1] = {d = d, kind = kind, came = now, was = E.doing}
    end
    if #q.l > 30 then E.show_kept(id)            -- (too far behind)
    elseif now >= q.till then show_next(id, q, now) end
    return true
end
function E.show_kept(id)                         -- all of them, now
    local q = E.kept[id]
    E.kept[id] = nil
    for _, e in ipairs(q and q.l or {}) do windower.packets.inject_incoming(0x028, e.d) end
end
E.twin = {}
function E.kept_tick(now)
    for id, q in pairs(E.twin) do
        if now >= q[1] then E.twin[id] = nil; E.P.act(id, 11, 1, 2, q[2]); E.seen(id, '(the enemy is dead: shown on its own, too)') end
    end
    for id, q in pairs(E.kept) do
        if not st.on or not E.opt('wait') then E.show_kept(id); return end
        if now >= q.till then
            q.moving = nil
            if #q.l == 0 then E.kept[id] = nil else show_next(id, q, now) end
            return
        end
    end
end
-- what happened during a move, written down (data/moves_<name>.txt, the last 60 since the addon was loaded), to see what ends one
function E.watch(id, name, n, a)
    E.unwatch(id)
    E.watching[id] = {at = os.clock(), long = lasts(n, a), text = ('%s  model %d  move %d  %.1f s long, room %.1f, last swing %s  |'):format(name, n, a, lasts(n, a), E.room_for(id), E.last_swing[id] and ('%.1f s before (%d hits)'):format(os.clock() - E.last_swing[id], E.last_hits[id]) or '-')}
    if E.waited and not E.trusts[id] then
        local w = E.waited
        E.seen(id, ('(waited %.2f, fight %s then %s, last shown swing %s)'):format(w[1], tostring(w[2]), tostring(w[3]), w[4] and ('%.2f before'):format(w[4]) or '-'))
        E.waited = nil
    end
end
function E.jot(text)                             -- one more word about your move in there
    local p = windower.ffxi.get_player()
    if p then E.seen(p.id, text) end
end
function E.unwatch(id)
    local q = E.watching[id]
    E.watching[id] = nil
    if not q then return end
    E.watched = E.watched or {}
    E.watched[#E.watched + 1] = q.text
    if #E.watched > 60 then table.remove(E.watched, 1) end
    E.watch_due = true
end
function E.seen(id, what, swing)
    local q = E.watching[id]
    if not q then return end
    local t = os.clock() - q.at
    if #q.text < 1500 then q.text = q.text .. ('  %.2f %s'):format(t, what) end
    if swing and not q.swung then
        q.swung = true
        local l = E.room[id] or {}
        E.room[id] = l
        if t > 0.2 and t < 8 then l[#l + 1] = t; if #l > 4 then table.remove(l, 1) end end
    end
end
function E.watch_body(id)                        -- the motions the game has for you at this moment (memory), when they change
    local q, m = E.watching[id], E.mem()
    local i, mine = windower.ffxi.get_player(), nil
    if not q or not m or not i or i.id ~= id then return end
    mine = m.look(i.index, id)
    mine = mine and mine:match('^%S+ %S+ (.*)$')
    if mine and mine ~= q.body then q.body = mine; E.seen(id, '{' .. mine .. '}') end
end
function E.watch_tick(now)
    for id in pairs(E.watching) do E.watch_body(id) end
    for id, q in pairs(E.watching) do if now - q.at > 14 then E.unwatch(id) end end
    if E.watch_due and now > (E.watch_at or 0) then
        E.watch_due, E.watch_at = nil, now + 5
        local f = io.open(DATA .. 'moves_' .. me .. '.txt', 'w')
        if f then f:write('version ', _addon.version, '\n', table.concat(E.watched, '\n'), '\n'); f:close() end
    end
end
local KINDS = {[1] = 'swing', [2] = 'shot', [3] = 'weapon skill', [4] = 'spell done', [5] = 'item', [6] = 'ability', [7] = 'readies', [8] = 'cast', [11] = 'move', [13] = 'pet', [14] = 'step', [15] = 'rune'}
-- (0.70.34-36) Cast poses: after a cast, a body may finish with a pose: a motion from a move it has (or one of a body with the same or a
-- like skeleton), alone. Each pose is a move file of its own (no effects, no sound, nothing on a target), made by E.make_pose and put in the overlay
-- under the number of a move never seen with these bodies (the Exoplates' Phase Shifts), and played as a move on yourself.
--   702: Ark Angel MR's Havoc Spiral, from just before her spin to the end (the twirl)
--   698: Ark Angel MR's Cloudsplitter, its ending: the axe swung forward, and back to her stance
E.POSE_FILE = {[702] = '/ROM/128/45.DAT', [698] = '/ROM/128/41.DAT', [694] = '/ROM/128/37.DAT', [695] = '/ROM/128/38.DAT'}
--   695: Ark Angel HM's Cross Reaver, its second half: the strike forward with both swords, and back to his stance
--   694: Ark Angel HM's Cross Reaver, his swords raised (its rise, then the raised hold, 3.6 s): while he casts blue magic
-- (0.70.43) Every pose is an option for every kind of magic, at the start of the cast, at its end, or both, on every body whose
-- skeleton it was made for. Settings per look: st.opt.poses[model][start|end][kind] = a pose's number, 'random' or 'off'
E.POSE_NAMES = {[702] = 'Twirl (Havoc Spiral)', [698] = 'Axe Swing (Cloudsplitter)', [694] = 'Swords Raised (Cross Reaver)', [695] = 'Swords Strike (Cross Reaver)'}
E.POSE_SKEL = {[702] = 'mr', [698] = 'mr', [694] = 'hm', [695] = 'hm'}      -- (whose bones each pose's motion was made for)
E.BODY_SKEL = {}
for _, n in ipairs({786, 1434, 1471, 3115}) do E.BODY_SKEL[n] = 'mr' end      -- Ark Angel MR, monsters and trust
for _, n in ipairs({784, 1432, 1469, 3113}) do E.BODY_SKEL[n] = 'hm' end      -- Ark Angel HM
E.POSE_DEFAULT = {mr = {['end'] = {all = 'random'}}, hm = {start = {bl = 694}, ['end'] = {bl = 695}}}      -- (HM: swords up while casting, then the strike)
E.MAGIC = {wh = 'White Magic', bk = 'Black Magic', bl = 'Blue Magic', so = 'Songs', nj = 'Ninjutsu', sm = 'Summoning'}
E.MAGIC_WORD = {white = 'wh', wh = 'wh', black = 'bk', bk = 'bk', blue = 'bl', bl = 'bl', song = 'so', songs = 'so', so = 'so',
    ninjutsu = 'nj', nin = 'nj', nj = 'nj', summon = 'sm', summoning = 'sm', smn = 'sm', sm = 'sm', all = 'all'}
function E.poses_for(n)                           -- the poses that fit this body, in order
    local g, l = E.BODY_SKEL[n], {}
    if g then for a, sg in pairs(E.POSE_SKEL) do if sg == g then l[#l + 1] = a end end end
    table.sort(l, function(x, y) return x > y end)
    return l
end
E.POSES = setmetatable({}, {__index = function(_, n) local l = E.poses_for(n); return #l > 0 and l or nil end})
E.TWIRL = setmetatable({}, {__index = function(_, n) return E.POSES[n] and true or nil end})
local function pose_setting(n, when, t)           -- what's set for this kind of magic: its own, else 'all'; yours, else the default
    local mine = st and st.opt.poses and st.opt.poses[tostring(n)] and st.opt.poses[tostring(n)][when]
    local def = (E.POSE_DEFAULT[E.BODY_SKEL[n] or ''] or {})[when]
    if mine and mine[t] then return mine[t] end
    if mine and mine.all then return mine.all end
    return def and (def[t] or def.all) or nil
end
E.pose_was = {}
function E.pose_for(n, when, t)                   -- the pose to play now | nil
    local c = pose_setting(n, when, t)
    if not c or c == 'off' then return nil end
    if type(c) == 'number' then return E.POSE_SKEL[c] == E.BODY_SKEL[n] and c or nil end
    local all, l = E.poses_for(n), {}
    for _, a in ipairs(all) do if a ~= E.pose_was[when] or #all == 1 then l[#l + 1] = a end end
    if #l == 0 then return nil end
    E.pose_was[when] = l[math.random(#l)]
    return E.pose_was[when]
end
function E.start_pose(id, n, t)                   -- at the start of a cast, on yourself
    local p = windower.ffxi.get_player()
    if not p or p.id ~= id or not n then return end
    if E.start_pose_at and os.clock() - E.start_pose_at < 1.5 then return end      -- (once per cast: asked early, and again when the server says it)
    local a = E.pose_for(n, 'start', t)
    if not a then return end
    E.start_pose_at = os.clock()
    E.legs_note(('%s  model %d ca%s: start pose %d'):format(os.date('%H:%M:%S'), n, t, a))
    coroutine.schedule(function() if st and beast_now(me) == n then E.play_move(a) end end, 0.05)
end
function E.blue_cast_pose(id, n) return E.start_pose(id, n, 'bl') end
function E.pose_cmd(rest)                         -- //dup pose [start | end] [white | black | blue ... | all] [1 | 2 ... | random | off]
    local n = beast_now(me)
    local all = n and E.poses_for(n) or {}
    if #all == 0 then return msg('This look has no cast poses yet.') end
    local w = {}
    for x in (rest or ''):lower():gmatch('%S+') do w[#w + 1] = x end
    -- (the earlier commands: //dup pose 1 | random | off = the end of every cast; //dup pose blue on | off)
    if w[1] and (tonumber(w[1]) or w[1] == 'random' or w[1] == 'off') and not w[2] then w = {'end', 'all', w[1]} end
    if w[1] == 'blue' and (w[2] == 'on' or w[2] == 'off') then w = {'start', 'bl', w[2] == 'off' and 'off' or 'default'} end
    local k = tostring(n)
    st.opt.poses = st.opt.poses or {}
    if w[1] == 'start' or w[1] == 'end' then
        local t, v = E.MAGIC_WORD[w[2] or ''], w[3]
        if not t or not v then return msg('//dup pose start | end  all | white | black | blue | song | ninjutsu | summon  1-' .. #all .. ' | random | off | default') end
        local val = tonumber(v) and all[tonumber(v)] or (v == 'random' or v == 'off') and v or v == 'default' and 'default'
        if not val then return msg('Pose 1-' .. #all .. ', random, off or default.') end
        st.opt.poses[k] = st.opt.poses[k] or {}
        st.opt.poses[k][w[1]] = st.opt.poses[k][w[1]] or {}
        if val == 'default' then val = nil end
        st.opt.poses[k][w[1]][t] = val
        S.later()
    elseif w[1] then
        return msg('//dup pose start | end  all | white | black | blue | song | ninjutsu | summon  1-' .. #all .. ' | random | off | default')
    end
    local l = {}
    for i, a in ipairs(all) do l[#l + 1] = i .. ' ' .. (E.POSE_NAMES[a] or a) end
    msg('Poses: ' .. table.concat(l, ', ') .. '.')
    local function say(c) return c == nil and '-' or c == 'off' and 'off' or c == 'random' and 'random' or (E.POSE_NAMES[c] or tostring(c)) end
    for _, when in ipairs({'start', 'end'}) do
        local parts = {}
        for _, t in ipairs({'wh', 'bk', 'bl', 'so', 'nj', 'sm'}) do parts[#parts + 1] = E.MAGIC[t] .. ': ' .. say(pose_setting(n, when, t)) end
        msg((when == 'start' and 'Start of a cast  ' or 'End of a cast    ') .. table.concat(parts, ',  '))
    end
    msg('//dup pose start | end  all | white | black | blue | song | ninjutsu | summon  1-' .. #all .. ' | random | off | default')
end
function E.pick_pose(n, t) return E.pose_for(n, 'end', t or 'all') end
-- (0.79.0) The poses are cut from your own copy of the game (they came with DressUpPlus before): a stretch of a weapon skill's motion, frame by
-- frame, in the file of Havoc Spiral without its lights, its sound and what it does to a target.
--   from: {the move, its motion, the first frame, the last}, one after the other;   whole: bones the motion leaves alone are written out at rest
E.POSE_CUT = {
    [702] = {from = {{634, 'wz10', 14, 58}}, keep = true},
    [698] = {from = {{2282, 'wb40', 38, 82}}},
    [695] = {from = {{633, 'wz60', 17, 62}}, whole = true},
    [694] = {from = {{633, 'wz60', 0, 16}, {633, 'wz50', 0, 14}, {633, 'wz50', 0, 14}, {633, 'wz50', 0, 14}, {633, 'wz50', 0, 14}, {633, 'wz50', 0, 14}, {633, 'wz50', 0, 14}}, whole = true}}
function E.make_pose(a, read)                    -- read(move): what's in a move's file. The pose's file | nil, why
    local cut = E.POSE_CUT[a]
    local function num(s, i) local b1, b2, b3, b4 = s:byte(i, i + 3); return b4 and b1 + b2 * 256 + b3 * 65536 + b4 * 16777216 or 0 end
    local function put(v) return string.char(v % 256, math.floor(v / 256) % 256, math.floor(v / 65536) % 256, math.floor(v / 16777216) % 256) end
    local function real(s)
        local v = num(s, 1)
        local e = math.floor(v / 8388608) % 256
        return e == 0 and 0 or (v >= 0x80000000 and -1 or 1) * (1 + v % 8388608 / 8388608) * 2 ^ (e - 127)
    end
    local function parts(d)
        local l, at = {}, 1
        while at + 15 <= #d do
            local v = num(d, at + 4)
            local long = math.floor(v / 128) % 0x80000 * 16
            if long < 16 or at + long - 1 > #d then return nil end
            l[#l + 1] = {name = d:sub(at, at + 3), kind = v % 128, body = d:sub(at + 16, at + long - 1)}
            at = at + long
        end
        return at == #d + 1 and l or nil
    end
    local function part(name, kind, body) return name .. put(kind + (#body + 16) / 16 * 128) .. ('\0'):rep(8) .. body end
    local got = {}
    local function of(move)
        if got[move] == nil then local d = read(move); got[move] = d and parts(d) or false end
        return got[move]
    end
    -- the motion: for every bone 10 numbers (a turn 4, a place 3, a size 3), each the same all the time or one for every frame
    local l, bones, frames = {}, nil, 0
    for _, q in ipairs(cut.from) do
        local m
        for _, c in ipairs(of(q[1]) or {}) do if c.kind == 0x2b and c.name == q[2] then m = c.body end end
        local n, fr = m and #m > 10 and m:byte(3) + m:byte(4) * 256, m and #m > 10 and m:byte(5) + m:byte(6) * 256
        if not n or q[4] >= fr or bones and n ~= bones or #m < 10 + n * 84 then return nil, 'move ' .. q[1] .. ' isn\'t as expected' end
        bones, frames = n, frames + q[4] - q[3] + 1
        l[#l + 1] = {m, q[3], q[4]}
    end
    local heads, data, at = {}, {}, 21 * bones
    for b = 0, bones - 1 do
        local first = l[1][1]
        local o, c = 11 + b * 84, {}
        local out = {first:sub(o, o + 3)}
        for _, g in ipairs({{4, 4, 20}, {36, 3, 48}, {60, 3, 72}}) do      -- (where the numbers' places are, how many, and where they are when they don't change)
            local ix, still = {}, {}
            for k = 0, g[2] - 1 do
                local vals, moves, skip = {}, false, false
                for _, q in ipairs(l) do
                    local w = num(q[1], o + g[1] + k * 4)
                    skip = skip or w >= 0x80000000
                    if w > 0 and w < 0x80000000 then moves = true end
                    for f = q[2], q[3] do
                        local p = w > 0 and w < 0x80000000 and 11 + (w + f) * 4 or o + g[3] + k * 4
                        local v = q[1]:sub(p, p + 3)
                        if #v < 4 then return nil, 'a motion ends too soon' end
                        vals[#vals + 1] = v
                    end
                end
                if cut.whole then
                    moves = false
                    for f = 2, #vals do if vals[f] ~= vals[1] and real(vals[f]) ~= real(vals[1]) then moves = true; break end end
                end
                if skip and not cut.whole then ix[#ix + 1], still[#still + 1] = put(0x80000000), vals[1]
                elseif moves then
                    ix[#ix + 1], still[#still + 1] = put(at), first:sub(o + g[3] + k * 4, o + g[3] + k * 4 + 3)
                    at = at + frames
                    data[#data + 1] = table.concat(vals)
                else ix[#ix + 1], still[#still + 1] = put(0), vals[1] end
            end
            out[#out + 1] = table.concat(ix) .. table.concat(still)
        end
        heads[#heads + 1] = table.concat(out)
    end
    local motion = '\0\0' .. string.char(bones % 256, math.floor(bones / 256), frames % 256, math.floor(frames / 256)) .. '\0\0\128\63' .. table.concat(heads) .. table.concat(data)
    motion = motion .. ('\0'):rep((16 - #motion % 16) % 16)
    local long, base, out = string.char(frames * 2 % 256, math.floor(frames * 2 / 256)), of(634), {}
    if not base then return nil, 'move 634 couldn\'t be read' end
    for _, c in ipairs(base) do
        local body = c.body
        if c.name == 'cst0' and c.kind == 7 then      -- (what's played: only the motion)
            body = ('\0'):rep(16) .. '\64\0\0\0\80\0\0\0\144\0\0\0' .. long .. ('\0'):rep(18) .. '\0\1' .. ('\0'):rep(14)
                .. '\1\2\0\0\0\0\0\0\5\10\0\0\0\0' .. long .. 'tw00' .. '\0\0\0\0\0\0\128\63\0\0\128\63\0\0\0\0\0\0\1\0\0\0\0\0\0\0\0\0'
                .. '\0\2' .. ('\0'):rep(14) .. '\0\1' .. ('\0'):rep(14)
        elseif (c.name == 'ft00' or c.name == 'ft10') and c.kind == 7 then      -- (without its sounds, and without what a target sees)
            local i = body:find('\10\8\0\0', 65, true)
            if not i or body:sub(i + 96, i + 99) ~= '\3\4\0\0' then return nil, 'move 634 isn\'t as expected' end
            body = body:sub(1, 24) .. put(num(body, 25) - 96) .. body:sub(29, i - 1) .. body:sub(i + 96)
        end
        if c.name:sub(1, 3) == 'end' and c.kind == 0 then out[#out + 1] = part('tw00', 0x2b, motion) end
        if not (c.kind == 0x2b and not cut.keep) then out[#out + 1] = part(c.name, c.kind, body) end
    end
    return table.concat(out)
end
function E.install_poses()                       -- the pose files into the overlay, when they're not there: made once, from the game's own files
    local F = E.F
    if not F or not F.has_pivot() then return end
    local changed = false
    for a, rel in pairs(E.POSE_FILE) do
        local g = io.open(F.root() .. rel, 'rb')
        local have = g and g:seek('end') or 0
        if g then g:close() end
        if have < 1000 then
            local ok, d = pcall(E.make_pose, a, function(move)
                local p = E.file_no(E.move_file(move))
                local f = p and io.open(p, 'rb')
                if not f then return nil end
                local t = f:read('*a'); f:close()
                return t
            end)
            if ok and d then
                local dir = F.root()
                for _, up in ipairs({F.pivot() .. 'data', F.pivot() .. 'data/DATs', dir}) do pcall(windower.create_dir, up) end
                for part in rel:match('^(.*)/[^/]+$'):gmatch('[^/]+') do dir = dir .. '/' .. part; pcall(windower.create_dir, dir) end
                local h = io.open(F.root() .. rel, 'wb')
                if h then h:write(d); h:close(); changed = true end
            end
        end
    end
    if changed then F.refresh() end
end
-- bodies whose casting end the game doesn't play by itself, though their file has it (the Ark Angels: they stood in the pose)
E.END_CAST = {}
-- (not Ark Angel EV: 785, 1431, 1468, 3114, nor TT: 787, 1433, 1470, 3116. They cast by themselves, end and all)
for _, n in ipairs({784, 786, 788, 1430, 1432, 1434, 1467, 1469, 1471, 3113, 3115, 3117}) do E.END_CAST[n] = true end
local CALLED, SUMMONED = 939, 288                -- the end of it: a trust's, and a summoner's
function E.skills_of(n)                          -- its own moves, or what any body can do
    local l = E.fitting(n)
    if not l then
        l = {}
        for _, a in ipairs(ANY) do        -- (one that was taught has its teacher's swing for it, even without a casting motion)
            local m = E.dll()
            local f = m and m.fits(tostring(n), tostring(a))
            if f == '2' or f == '1' and E.kin(n) ~= n then l[#l + 1] = a end
        end
    end
    return l
end
-- (0.77.11) The normal attack of huge bosses (Odin, Bahamut, Fafnir, Shinryu ...) picks its swing by where the enemy stands (they have atnn, atss
-- ...), and on a player or a trust it never comes to one. So the message names the swing itself. nil: this body is like everybody else
function E.swing_name(n, k)
    if not n or E.F and E.F.FLOATS and E.F.FLOATS[n] or not E.routines(n).atnn then return nil end      -- (Odin 2's file was changed for it)
    local l = E.swings(n)
    if #l == 0 then return nil end
    for _, i in ipairs(l) do if i == k then return four('ati' .. k) end end
    return four('ati' .. l[1])
end
-- An enemy you gave a look (//dup <t> alexander) hits and does its special moves the way that body can: its own were made for other bones.
-- What it does, to whom and how hard stays as the server says; the log has the real name of the move
function E.foe_move(d, id, n, kind)
    if kind == 11 and E.is_swing(d, id, kind) then
        return with_bits(with_bits(with_bits(with_bits(d, 82, 4, 1), 86, 32, E.swing_name(n, 0) or four('atk0')), 189, 2, 1), 191, 12, 0)
    end
    if kind == 1 then
        if E.F and E.F.FLOATS and E.F.FLOATS[n] then local l = E.swings(n); return #l > 0 and with_bits(d, 191, 12, l[math.random(#l)]) or nil end
        local q = bits(d, 86, 32) == four('atk0') and E.swing_name(n, bits(d, 191, 12))
        return q and with_bits(d, 86, 32, q) or nil
    end
    if kind ~= 11 or not E.opt('ws') then return nil end
    local l = E.skills_of(n)
    if #l == 0 then return nil end
    return with_bits(d, 191, 12, E.as_shown(id, E.choose(id, n, E.attacks(l))))
end
function E.own_move(d, injected)
    if #d < 28 or bits(d, 72, 10) < 1 or bits(d, 118, 32) == E.P.MARK then return end
    local kind, id = bits(d, 82, 4), bits(d, 40, 32)
    local t = E.trusts[id]
    if not injected and E.is_swing(d, id, kind) then E.last_swing[id], E.last_hits[id] = os.clock(), bits(d, 182, 4) end
    if not injected and kind == 1 and not t and st.opt.noswing ~= true then      -- you hit as a body that has no attacks: it stands, with a little light now and then
        local p, n = windower.ffxi.get_player(), beast_now(me)
        if n and p and p.id == id and #E.swings(n) == 0 and os.clock() >= (E.swing_at or 0) then
            E.swing_at = os.clock() + 3
            local l = {}
            for _, a in ipairs(E.SWINGS) do if a ~= E.swing_was then l[#l + 1] = a end end
            E.swing_was = l[math.random(#l)]
            E.play_move(E.swing_was)
        end
    end
    if next(E.watching) and not injected then
        local swing = E.is_swing(d, id, kind)
        if E.watching[id] then E.seen(id, swing and 'swing' or KINDS[kind] or 'kind ' .. kind, swing)
        else local to = bits(d, 150, 32); if E.watching[to] then E.seen(to, 'hit by ' .. (KINDS[kind] or kind)) end end
    end
    local p = windower.ffxi.get_player()
    local n, worn
    if t and not injected and (t.pop_at or t.hold or t.roar) then t.pop_at, t.hold, t.roar = nil, nil, nil end      -- (it has something to do already)
    if t and not injected then t.land = nil end
    if t then worn = E.trust_wears(t); n = E.beast(worn) else n = beast_now(p and p.id == id and me or E.who[id]) end
    if not n and not worn then
        if kind == 3 and not injected and E.B then local b = E.B.ws(d, id, bits(d, 191, 12)); if b then return b end end      -- (0.85: your weapon skill, with effects it borrowed)
        local q = not injected and E.folk[id]    -- (0.79.0) an enemy you gave a look
        local m = q and q.foe and E.beast(q.shown)
        return m and E.foe_move(d, id, m, kind) or nil
    end
    if kind == 11 and E.is_swing(d, id, kind) then                    -- a trust's normal attack, sent as a move of its own: a swing
        return with_bits(with_bits(with_bits(with_bits(d, 82, 4, 1), 86, 32, E.swing_name(n, 0) or four('atk0')), 189, 2, 1), 191, 12, 0)
    end
    if kind == 1 and n and E.F and E.F.FLOATS and E.F.FLOATS[n] then      -- (0.78) Odin on foot: any of his swings, not just the one for each hand
        local l, q = E.swings(n), nil
        if #l < 3 then return nil end
        repeat q = l[math.random(#l)] until q ~= E.swung_last
        E.swung_last = q
        return with_bits(d, 191, 12, q)
    end
    if kind == 1 and n and bits(d, 86, 32) == four('atk0') then
        local q = E.swing_name(n, bits(d, 191, 12))
        return q and with_bits(d, 86, 32, q) or nil
    end
    if not n then                                -- a trust in gear
        if (kind == 3 or kind == 11 or kind == 13) and E.opt('ws') then return with_bits(with_bits(with_bits(d, 82, 4, 3), 189, 2, 3), 191, 12, E.trust_skill(worn)) end
        return
    end
    if kind == 8 then
        local how = bits(d, 86, 32)
        if not injected then                     -- (which kind of casting began: its end is looked for when the spell goes off)
            local nm = string.char(how % 256, math.floor(how / 256) % 256, math.floor(how / 65536) % 256, math.floor(how / 16777216) % 256)
            E.casting = E.casting or {}
            if nm:sub(1, 2) == 'ca' then E.casting[id] = nm:sub(3, 4) elseif nm:sub(1, 2) == 'sp' then E.casting[id] = nil end
        end
        local early = E.posed[id] and E.posed[id].early
        if not injected and n then                -- (0.70.43) a start pose, for any kind of magic that has one set
            local nm = string.char(how % 256, math.floor(how / 256) % 256, math.floor(how / 65536) % 256, math.floor(how / 16777216) % 256)
            if nm:sub(1, 2) == 'ca' then E.start_pose(id, n, nm:sub(3, 4)) end
        end
        if early and how == four('cabl') and not injected then      -- (the pose is there already)
            E.posed[id] = {os.clock(), E.posed[id][2], asked = early}
            return
        end
        if n and E.opt('blue') and how == four('cabl') and not injected then
            local w = windower.ffxi.get_mob_by_id(id)
            if E.native_for(id, w and w.index, n) then return end
        end
        if n and E.opt('blue') and how == four('cabl') and not E.casts_blue(n) and not injected then return with_bits(d, 86, 32, four(E.pose(id, n))) end
        if E.posed[id] and not injected then      -- (interrupted)
            local glow = E.posed[id][2]
            E.posed[id] = nil
            if how == four('spbl') and not glow then return with_bits(d, 86, 32, four('spbk')) end
        end
        local to = CASTS[how]
        return to and with_bits(d, 86, 32, to) or nil
    elseif kind == 4 then
        -- A body with a casting pose but no end for it (Ark Angel MR: cawh, no shwh) would stand in the pose after the spell:
        -- so then the pose is ended, as when a spell is cut off
        local t = not injected and E.casting and E.casting[id]
        if t then
            E.casting[id] = nil
            local has = E.routines(n)
            if E.END_CAST[n] then                -- (0.70.26: every kind of magic, blue too: it kept the old locked pose)
                local stop = has['sp' .. t] and ('sp' .. t) or 'spbk'
                E.legs_note(('%s  model %d cast ca%s: ended with %s, then st%s, then wash'):format(os.date('%H:%M:%S'), n, t, stop, t))
                local pl0 = windower.ffxi.get_player()
                local tw = pl0 and pl0.id == id and E.pose_for(n, 'end', t) or nil      -- (0.70.43: chosen per kind of magic)
                local soon = tw and 0.1 or 1.2      -- (0.70.35: with an end pose it all comes right after the cast, not 1.2 s later)
                coroutine.schedule(function() if st then part(id, stop) end end, soon)
                -- (0.70.38) a cast's own end gives the weapon back to the hand (wash); stopped this way it didn't, so it's sent after the stop
                -- (Ark Angel GK's sword stayed out of his hand)
                -- (0.70.39: 0.4 s after the stop, not 0.05: sent right after it, the stop still playing sometimes overrode it)
                -- (0.70.40) the cast's own end also first clears what the cast put up (stwh for white magic, stbk for black ...: its
                -- st<kind>, then the rest). Stopped this way that stayed (something at Ark Angel GK's hand), so it's sent too, before wash
                coroutine.schedule(function() if st then part(id, 'st' .. t) end end, soon + 0.05)
                coroutine.schedule(function() if st then part(id, 'wash') end end, soon + 0.4)
                -- (0.70.32) and then the twirl from the end of her Havoc Spiral: a part added to her file (twil, playing motion tw00)
                -- (0.70.34: as a part it wasn't played: so it's a move of its own, number 702, whose file (in the overlay) only holds the twirl)
                if tw then E.legs_note(('%s  pose %d'):format(os.date('%H:%M:%S'), tw)); coroutine.schedule(function() if st and beast_now(me) == n then E.play_move(tw) end end, soon + 0.1) end
            elseif has['ca' .. t] and not has['sh' .. t] then
                local stop = has['sp' .. t] and ('sp' .. t) or 'spbk'
                E.legs_note(('%s  model %d cast ca%s with no sh%s: ended with %s'):format(os.date('%H:%M:%S'), n, t, t, stop))
                coroutine.schedule(function() if st then part(id, stop) end end, 0.3)
            -- (0.70.18-25 tried here: playing her own end (no movement, a second sound), a light (like Warcry), all of Havoc Spiral)
            else
                E.legs_note(('%s  model %d cast ca%s: has ca%s %s, sh%s %s (left alone)'):format(os.date('%H:%M:%S'), n, t, t, tostring(has['ca' .. t] == true), t, tostring(has['sh' .. t] == true)))
            end
        end
        if bits(d, 191, 12) == CALLED then return with_bits(d, 191, 12, SUMMONED) end
        return
    elseif kind == 6 or kind == 14 or kind == 15 then
        if E.opt('ja') then
            local a = E.ability_move(bits(d, 86, 16), n, E.helps(d, id))
            E.tell_libra(id, n, a)
            return with_bits(with_bits(with_bits(d, 82, 4, 11), 189, 2, 2), 191, 12, a)
        end
        return
    elseif kind == 7 and t and t.pet and not injected and E.opt('ws') then      -- it gets ready: its move is chosen now, so Libra can say it from the start
        t.plan = nil
        if bits(d, 86, 16) == 28787 then return end      -- (stopped)
        local l, to = E.skills_of(n), bits(d, 150, 32)
        local w = windower.ffxi.get_mob_by_id(to)
        local helps = (to == id or E.ours[to] or E.trusts[to] or w and (w.in_party or w.in_alliance)) and 'buff' or nil
        if #l == 0 and not helps then return end
        local a = helps and E.support(n, helps) or E.pet_move(n, E.attacks(l), E.is_magic(d, bits(d, 213, 17)))
        t.plan = {a = a, helps = helps, till = os.clock() + 8}
        E.tell_libra(id, n, a)
        return
    elseif not E.opt('ws') or kind ~= 3 and not (t and (kind == 11 or kind == 13)) then return end      -- (3: a weapon skill lands. 11: a move of a trust's own, 13: of a pet)
    -- One that was taught by somebody with other bones can't do its teacher's special moves (see E.fitting). Unless you chose one
    -- of its own, your weapon skill stays as the game shows it, lights and sound, and the body swings the way its teacher does
    if kind == 3 and not t and p and p.id == id and E.kin(n) ~= n and not E.F.same_bones(n) and not E.fitting(n) and E.routines(E.kin(n)).atk0 then
        return
    end
    local l = E.skills_of(n)
    local helps = E.helps(d, id)
    if #l == 0 and not helps then return end
    local plan = kind == 13 and t and t.plan
    if plan then t.plan = nil; if plan.helps ~= helps or os.clock() > plan.till then plan = nil end end
    local a = plan and plan.a or helps and E.support(n, helps) or t and t.pet and E.pet_move(n, E.attacks(l), E.is_magic(d)) or E.choose(id, n, E.attacks(l))
    E.note_big(id, n, a)
    E.tell_libra(id, n, a)
    if t or p and p.id == id then E.watch(id, t and t.name or me, n, a) end
    if t then E.trust_move(t, n, a) elseif p and p.id == id then E.move_on(n, a, bits(d, 150, 32)) end
    -- it had to wait and the enemy is dead by now: the game doesn't always show a move against that. So it comes once more, aimed at
    -- nobody but themselves, as //dup play does
    if injected and (t and t.doing == 0 or not t and p and p.id == id and E.doing == 0) then E.twin[id] = {os.clock() + 0.05, a} end
    if E.opt('wait') and (t or p and p.id == id) then E.kept[id] = E.kept[id] or {l = {}}; E.kept[id].till, E.kept[id].moving = os.clock() + lasts(n, a), true end
    if t and t.pet then d = with_bits(d, 189, 2, 2) end      -- (a Blood Pact, Ready, a breath: for a body of its own otherwise)
    return with_bits(with_bits(d, 82, 4, 11), 191, 12, E.as_shown(id, a))
end
-- When the blow kills, the server says at once that your fight is over (0x037), the game lets you stand at ease, and the rest of the
-- move is gone. So that news waits until the move is done. It never waits when you walk off, pick another target, attack or put your
-- weapon away yourself, and only for this window: the server isn't told anything
function E.move_on(n, a, target)
    if not E.opt('finish') then return end
    local w, p = mob_of(me), windower.ffxi.get_player()
    local late = E.ended and os.clock() - E.ended < 0.3 and E.doing == 0      -- (the news came just before the blow)
    local held = E.move and E.move.waits
    if not late and not held and E.doing ~= 1 and (not p or p.status ~= 1) then return end
    E.move = {till = os.clock() + lasts(n, a), target = target, x = w and w.x, y = w and w.y, waits = held}
    if late and E.mine then windower.packets.inject_incoming(0x037, E.hold(E.yourself(E.mine), 0x31)) end
end
-- (0.85.7) The same for a weapon skill of your own that borrowed effects: the swing of your own body. Here another target (auto-targeting picks
-- the next one the moment the first falls) doesn't end it: the next fight begins meanwhile, and the swing goes on
function E.swing_on(long, target)
    if not E.opt('finish') then return end
    local w, p, now = mob_of(me), windower.ffxi.get_player(), os.clock()
    local late = E.ended and now - E.ended < 0.6 and E.doing == 0
    local held = E.move and E.move.waits
    if not late and not held and E.doing ~= 1 and (not p or p.status ~= 1) then return 'not fighting' end
    E.move = {till = now + long, target = target, x = w and w.x, y = w and w.y, waits = held, own = true}
    if late and E.mine then windower.packets.inject_incoming(0x037, E.hold(E.yourself(E.mine), 0x31)) end
    return late and ('the end of the fight came %.2f s before it'):format(now - E.ended) or nil
end
-- (0.86) And for the others': when one of your characters lands such a weapon skill, the other windows see its end too. They hear about them in
-- 0x00D. What's held is told again as soon as the swing is over, without the place, or they'd jump back to where they were
E.swings_of = {}                                 -- id -> {till, x, y, said}
E.fights_of = {}                                 -- id -> {what they do, when their fight ended, that message}
local function tell_status(s, n, what)
    local d = s:sub(1, 0x0A) .. '\4' .. s:sub(0x0C, 0x1F) .. string.char(what) .. s:sub(0x21)
    windower.packets.inject_incoming(0x00D, st.on and E.dress(0x00D, d, d, n, true) or d)
end
function E.swing_of(id, long)
    if not E.opt('finish') then return end
    local f, now, w = E.fights_of[id], os.clock(), windower.ffxi.get_mob_by_id(id)
    local late = f and f[1] == 0 and f[2] and now - f[2] < 0.6
    if not w or not late and not E.swings_of[id] and (f and f[1] or w.status) ~= 1 then return end
    E.swings_of[id] = {till = now + long, x = w.x, y = w.y, name = w.name, said = late and f[3] or nil}
    if late then tell_status(f[3], w.name, 1) end
end
function E.swing_hold(id, original, d)           -- a message about somebody else
    if bit.band(original:byte(0x0B), 4) == 0 or #original < 0x20 then return d end
    local now, f = original:byte(0x20), E.fights_of[id]
    if not f then f = {}; E.fights_of[id] = f end
    if now == 0 and f[1] == 1 then f[2], f[3] = os.clock(), original end
    f[1] = now
    local q = E.swings_of[id]
    if not q then return d end
    if now ~= 0 then if now ~= 1 or q.said then E.swings_of[id] = nil end return d end
    if os.clock() >= q.till then return d end
    q.said = original
    return d:sub(1, 0x1F) .. '\1' .. d:sub(0x21)
end
function E.swings_tick(now, all)
    for id, q in pairs(E.swings_of) do
        local w = windower.ffxi.get_mob_by_id(id)
        if all or now >= q.till or not w or q.x and w.x and (w.x - q.x) ^ 2 + (w.y - q.y) ^ 2 > 0.5 then
            E.swings_of[id] = nil
            if q.said and w then tell_status(q.said, q.name, 0) end
        end
    end
end
function E.hold(s, at)                           -- a message about yourself, with what you're doing at that place: still fighting, for a moment
    local q = E.move
    if not q or s:byte(at) ~= 0 or os.clock() >= q.till or not E.opt('finish') or not q.own and not beast_now(me) then return s end
    if E.stopped_at and os.clock() - E.stopped_at < 3 then E.move = nil; return s end      -- (0.70.26: you disengaged: the game knows at once)
    if q.own and not q.waits and E.B then E.B.wrote(('   the end of the fight waits, %.1f s'):format(q.till - os.clock())) end
    q.waits, E.held_at = true, os.clock()
    return s:sub(1, at - 1) .. '\1' .. s:sub(at + 1)
end
function E.let_go()                              -- now the game may know
    local q = E.move
    E.move = nil
    if q and q.waits then E.let_at, E.held_at = os.clock(), os.clock() end
    if not q or not q.waits or not E.mine then return end
    local p = windower.ffxi.get_player()
    if p then E.show_kept(p.id) end              -- (the last swings belong before the end)
    windower.packets.inject_incoming(0x037, E.yourself(E.mine))
end
function E.move_tick(now)
    local q = E.move
    if E.sure_at and now >= E.sure_at then       -- (that next fight never began: then the window has to know after all)
        E.sure_at = nil
        if not q and E.doing == 0 and E.mine then windower.packets.inject_incoming(0x037, E.yourself(E.mine)) end
    end
    if not q then return end
    if now >= q.till then if q.waits then E.jot('done') end return E.let_go() end
    if not q.waits then return end
    E.held_at = now
    local w, t = mob_of(me), windower.ffxi.get_mob_by_target('t')
    local walks = w and q.x and w.x and (w.x - q.x) ^ 2 + (w.y - q.y) ^ 2 > 0.5
    local other = w and t and t.id ~= q.target and t.id ~= w.id
    if q.own then
        if not w or walks then if E.B then E.B.wrote('   you walked off: it waits no longer') end; E.let_go() end
        return
    end
    if not w or not beast_now(me) or walks or other then E.jot(walks and 'you walk off' or other and 'another target' or 'no monster'); E.let_go() end
end

----------------------------------------------------------------------------- gear that something took off
-- The server says it when a slot gets empty (0x050). It counts when you (or GearSwap) didn't ask for it and it's still empty a moment later.
local KIN = {[0] = {1}, [1] = {}, [2] = {3}, [3] = {2}}   -- changing one can take the other off: a weapon for both hands, arrows for another bow
for i = 4, 8 do KIN[i] = {}; for j = 4, 8 do if i ~= j then KIN[i][#KIN[i] + 1] = j end end end      -- (cloaks and suits)
local SLOT = {[0] = 'main weapon', 'off-hand', 'ranged weapon', nil, 'head', 'body', 'hands', 'legs', 'feet', 'neck', 'waist', 'ear', 'ear', 'ring', 'ring', 'back'}
local KEY = {[0] = 'main', 'sub', 'range', 'ammo', 'head', 'body', 'hands', 'legs', 'feet', 'neck', 'waist', 'left_ear', 'right_ear', 'left_ring', 'right_ring', 'back'}
function E.wanted_off(slot, index)               -- you asked for something in that slot
    local now = os.clock()
    E.asked[slot] = {now, index}
    for _, k in ipairs(KIN[slot] or {}) do if not E.asked[k] or now - E.asked[k][1] > 1 then E.asked[k] = {now, 0} end end
end
-- Why a fight ended while the enemy still lives: what was asked for last, and by whom. Written to data/moves_<name>.txt
E.asks = {}
function E.ask_note(text) E.asks[#E.asks + 1] = {os.clock(), text}; if #E.asks > 6 then table.remove(E.asks, 1) end end
function E.fight_note(now)                       -- now: what the server says you're doing
    if E.fighting == 1 and now == 0 then
        local t, l, c = windower.ffxi.get_mob_by_target('t'), {}, os.clock()
        for _, q in ipairs(E.asks) do if c - q[1] < 6 then l[#l + 1] = ('%.2f s before: %s'):format(c - q[1], q[2]) end end
        E.legs_note(('%s  %s stopped fighting, %s%s%s  |  %s'):format(me, os.date('%H:%M:%S'), t and ('target ' .. (t.name or '?') .. ' ' .. tostring(t.hpp) .. '%') or 'no target',
            E.move and (E.move.waits and ', held' or ', in a move') or '', c - (E.let_at or -99) < 3 and (', let go %.2f s before'):format(c - E.let_at) or '', #l > 0 and table.concat(l, ', ') or 'nobody asked'))
    end
    E.fighting = now
end
windower.register_event('outgoing chunk', function(id, original, modified, injected, blocked)
    if not st then return end
    if id == 0x01A and #original >= 14 and original:byte(11) == 3 then
        local no = original:byte(13) + original:byte(14) * 256
        E.cast_at = os.clock()
        E.mount_hint()
        E.cast_note(('asked for spell %d (%s)%s%s'):format(no, E.cast_state(no), injected and ' (an addon)' or '', blocked and ' (stopped by an addon)' or ''))
    end
    if id == 0x01A and not blocked then
        local what = original:byte(11)
        if what == 0 then                        -- talking to somebody: they're themselves meanwhile, a scene may need motions only their own body has
            local q = E.folk[u32(original, 5)]
            if q and q.shown then E.talking = {q.id, os.clock() + 3}; q.shown = nil; E.npc_show(q, nil, q) end
        end
        if what == 9 and #original >= 14 then for _, t in pairs(E.trusts) do if t.pet then E.hear(t.id, ('asked %d%s'):format(original:byte(13) + original:byte(14) * 256, injected and ' (an addon)' or '')) end end end
        if what == 9 and #original >= 14 and E.farewell(original:byte(13) + original:byte(14) * 256) then
            local p = windower.ffxi.get_player()
            E.frees(p and p.id); if p and st.share then say('parts', p.id) end
        end
        if what == 3 and #original >= 14 then E.cast_asked(original:byte(13) + original:byte(14) * 256) end
        if what == 2 or what == 4 or what == 15 then E.ask_note((what == 2 and 'attack' or what == 4 and 'stop' or 'another target') .. (injected and ' (an addon)' or ' (the game)')) end
        -- An addon may stop the attack when the server says the fight is over and this window still shows it. That's only the move being played
        -- to its end, and by the time its stop comes the next fight may be on: so an addon's stop doesn't go out then
        -- (0.70.26: a stop is never held back any more, whoever sends it: it held the target lock after disengaging)
        if what == 4 then E.stopped_at = os.clock() end
        -- The server has ended that fight already, only this window doesn't know yet. So a stop of your own isn't needed any more, and for
        -- another target a new fight has to begin
        if E.move and what == 2 then             -- (the next fight: the window may go on showing one)
            local p = windower.ffxi.get_player()
            if E.move.waits then E.held_at = os.clock(); E.sure_at = os.clock() + 2 end
            E.move = nil
            if p then E.show_kept(p.id) end
        elseif E.move and E.move.own and what == 15 then      -- (your own swing goes on: see E.swing_on)
            if E.move.waits then
                E.held_at, E.sure_at, E.move = os.clock(), os.clock() + 2, nil
                modified = modified or original; return modified:sub(1, 10) .. '\2' .. modified:sub(12)
            end
        elseif E.move and (what == 4 or what == 15) then
            local waits = E.move.waits
            E.let_go()
            if waits and what == 15 then modified = modified or original; return modified:sub(1, 10) .. '\2' .. modified:sub(12) end
        end
    end
    if id == 0x050 then E.wanted_off(original:byte(6) or 99, original:byte(5) or 0)
    elseif id == 0x051 then
        for i = 0, math.min(15, (original:byte(5) or 0) - 1) do
            local at = 9 + i * 4
            if original:byte(at + 1) then E.wanted_off(original:byte(at + 1), original:byte(at)) end
        end
    elseif id == 0x100 then E.quiet(); E.new_job()
    elseif id == 0x053 and original:byte(6) ~= 1 and E.opt('style') then E.relock_at = os.clock() + 3      -- a lockstyle put on or taken off
    end
end)
function E.quiet() E.calm_till = os.clock() + 10; E.maybe, E.gone = {}, {} end      -- (a new zone or job: everything is put on again)
function E.equipped(d)
    local index, slot, now = d:byte(5), d:byte(6), os.clock()
    if not slot or not SLOT[slot] then return end
    if index > 0 then
        E.maybe[slot] = nil
        if E.gone[slot] then
            E.gone[slot], E.redo = nil, true
            if slot < 3 and not (E.gone[0] or E.gone[1] or E.gone[2]) then msg('Your weapon is back on.') end
        end
        return
    end
    if now < E.calm_till or E.gone[slot] then return end
    local a = E.asked[slot]
    if a and now - a[1] < 4 then
        if a[2] == 0 then return end             -- that was you
        E.maybe[slot] = now + 2.5                -- you're changing it: the next one may still be on its way
    else E.maybe[slot] = now + 0.7 end
end
function E.look_for_gone(now)
    local lost
    for slot, t in pairs(E.maybe) do
        if now >= t then
            E.maybe[slot] = nil
            local ok, eq = pcall(windower.ffxi.get_items, 'equipment')
            if not (ok and type(eq) == 'table' and (tonumber(eq[KEY[slot]]) or 0) > 0) then
                E.gone[slot], E.redo = true, true
                if slot < 3 or E.opt('any') then lost = lost or {}; lost[#lost + 1] = slot end
            end
            break                                -- (the table changed: the rest at the next frame)
        end
    end
    if lost then
        E.losing = E.losing or {at = now + 0.3, l = {}}
        for _, s in ipairs(lost) do E.losing.l[#E.losing.l + 1] = s end
    end
    if E.losing and now >= E.losing.at then
        local l = E.losing.l
        E.losing = nil
        table.sort(l)
        E.lost(l)
    end
    if E.alert_at and now >= E.alert_at then E.alert_at = nil; E.alert() end
end
function E.lost(l)
    local w = {}
    for _, s in ipairs(l) do w[#w + 1] = SLOT[s] end
    local text = table.concat(w, ', ')
    local stuck = false
    for _, b in pairs((windower.ffxi.get_player() or {}).buffs or {}) do if b == 177 or b == 259 then stuck = true end end      -- encumbrance
    if stuck then text = text .. ' (can\'t put it back on yet)' end
    windower.add_to_chat(167, '[DressUpPlus] Your gear was taken off: ' .. text .. '!')
    local q = {text, E.opt('party') and '1' or '0', E.opt('sound') and '1' or '0'}
    E.lost_by[me] = q
    say('lost', me, q[1], q[2], q[3])
    E.alert_at = os.clock() + 0.8                -- others may have been hit by the same attack: one sound and one line for all
end
function E.alert()
    local function first(i)                      -- of all the characters hit, the first by name does it
        local l = {}
        for n, q in pairs(E.lost_by) do if q[i] == '1' then l[#l + 1] = n end end
        table.sort(l)
        return l
    end
    local l = first(3)
    if l[1] == me then windower.play_sound(windower.addon_path .. 'sounds/alert.wav') end
    l = first(2)
    if l[1] == me and ((windower.ffxi.get_party() or {}).party1_count or 1) > 1 then
        local t = {}
        for _, n in ipairs(l) do t[#t + 1] = (#l > 1 and n .. ': ' or '') .. E.lost_by[n][1] end
        windower.send_command('input /p Gear knocked off! ' .. table.concat(t, ' / '):sub(1, 90))
    end
    E.lost_by = {}
end

----------------------------------------------------------------------------- putting it on
-- A model that closes the game must not do it again at every login: its number is written down before it's shown, and
-- struck out when nothing happened for a while.
function E.guard(n)
    st.trying = tostring(n); S.save()
    E.guard_until = os.clock() + 12
end
function E.tell_gear() local w = E.worn[me] or E.real(me) or E.last_gear(); if w and #w == 18 then E.told_gear = w; say('gear', me, (w:gsub('.', function(c) return ('%02x'):format(c:byte()) end))) end end
function E.tell() E.tell_gear(); if E.B then E.B.tell() end; say('look', me, st.on and st.looks[me] or '', st.on and st.body or 100); E.tell_trusts() end
function E.tell_trusts()                         -- your other windows show them alike
    E.told_look = E.told_look or {}
    for _, t in pairs(E.trusts) do
        local all = t.pet and '@~' or '@'
        local n = st.on and (st.looks[t.who] or not st.plain[t.who] and st.looks[all]) or ''
        local size = st.small[t.who] or st.small[all] or E.fitted(n) or 100
        local any = n ~= '' or size ~= 100
        if any or E.told_look[t.who] then say('look', t.who, n, size) end      -- (a window where nobody chose anything has nothing to say)
        E.told_look[t.who] = any or nil
    end
end
-- Back from a monster: is the body really there? If not, it's asked for again, a few times (and written down)
E.back = {}
function E.back_tick(now)
    for name, q in pairs(E.back) do
        if beast_now(name) or not st.on then E.back[name] = nil
        elseif now >= q.at then
            local m = mob_of(name)
            local l = m and m.models or {}
            local still = l[1] and (l[1] > 31 or l[9] and l[9] % 0x1000 == 0xFFF)
            if still then
                E.legs_note(('%s (seen by %s)  still the monster %s, try %d: models %s, gear %s'):format(name, me, tostring(q.was), q.n, table.concat(l, '.'), (E.worn[name] or '-'):gsub('.', function(c) return ('%02x'):format(c:byte()) end)))
                if name == me and q.n == 2 then E.worn[me] = E.last_gear() or E.worn[me] end
                if q.n == 3 and m then E.said[m.id] = nil end      -- (that didn't help: the server's own word, once)
                E.show(name)
            end
            q.n = q.n + 1; q.at = now + 1.5
            if q.n > 5 or m and l[1] and not still and q.n > 2 then E.back[name] = nil end
            return
        end
    end
end
function E.wear(who, look)                       -- nil: as they really are
    local n = E.beast(look)
    if who == me and not n and E.departs(function() E.wear(who, look) end) then return true end
    if who == me and E.going ~= 'now' then E.going = nil end      -- (something else was asked for meanwhile: that counts)
    if n then
        if not E.what(n):find('^[me]') or E.unmade(n) then return false end
        local how = E.F.prepare(n)               -- (one that can't fight learns it now, if a model with the same body can)
        if how == 'built' then
            E.legs_note(('%s  [switch] %d built now (learns to fight): worn again in 1.5 s'):format(os.date('%H:%M:%S'), n))
            E.files[n], E.can_do[n], E.blue_body[n] = nil, nil, nil
            if E.swung then E.swung[n] = nil end
            if E.F.FLOATS[n] or E.F.DRESSED[n] or E.F.QUICK[n] then msg((E.monsters().by[n] or 'This one') .. ' is being made. One moment...')
            else msg((E.monsters().by[n] or 'This one') .. ' learns to fight from ' .. (E.monsters().by[E.F.built[n]] or 'another') .. '. One moment... (If you were it before in this zone, the game shows the change after the next zone.)') end
            -- (0.70.54) what came of the body for out of a fight, made from somebody else (the Star Sybil from Shantotto herself)
            if E.F.peace_log then E.legs_note(('%s  [build] %d out of a fight: %s'):format(os.date('%H:%M:%S'), n, tostring(E.F.peace_log))); msg('Out of a fight: ' .. tostring(E.F.peace_log)); E.F.peace_log = nil end
            coroutine.schedule(function() if st then E.wear(who, look) end end, 1.5)
            return true
        elseif not how and not E.F.db and not E.fight_hint and E.F.has_pivot() and E.brief(n) ~= 'fights' and E.brief(n) ~= 'person' then
            E.fight_hint = true
            msg('This one can\'t fight. It may be able to learn it: //dup fight scan (once, about half a minute).')
        end
        if st.on then E.guard(n) end
    end
    if who == me then E.real(me); E.worn[me] = E.worn[me] or from_memory(mob_of(me)) end
    if who == me then
        local to = E.fitted(look)
        if to or E.beast(st.looks[me]) then st.body = to or 100; E.no_size, E.size_miss = nil, nil end
    end
    if not n and beast_now(who) then E.back[who] = {at = os.clock() + 1, n = 1, was = beast_now(who)} end
    st.looks[who], st.each[who] = look, nil
    if not look or n then st.locked[who] = nil end
    S.later()
    if W then W.dirty = true end
    if st.on then
        if E.show(who) == false and who == me then msg('I don\'t know your real gear yet: change any one piece and it shows.') end
        if who == me then E.tell() end
    end
    return true
end
-- Locked: every piece that's really theirs is written into the look as it is now, so nothing they change can be seen.
-- Unlocking takes those out again and leaves the pieces you chose.
function E.locked(who) if who == '*' then return st.blink['others.always'] end return st.locked[who] ~= nil end
function E.lock(who, on, quiet)
    local msg = quiet and function() end or msg
    if who:sub(1, 1) == '@' then return msg('Trusts and pets don\'t change gear, there\'s nothing to lock.') end
    if who:sub(1, 1) == '*' and who ~= '*' then return msg('That\'s for one person, or for everyone else at once: //dup blink others always on') end
    if who == '*' then return E.run('blink others always ' .. (on and 'on' or 'off')) end
    local whose = who == me and 'You' or who
    local look = st.looks[who]
    if E.beast(look) then return msg('A monster is locked already: gear changes don\'t show on it.') end
    if on == E.locked(who) then return msg(on and 'That\'s locked already.' or 'That isn\'t locked.') end
    if on then
        if who ~= me and not E.worn[who] then E.worn[who] = E.real(who) end
        local t = E.worn[who] or E.real(who)
        t = t and E.numbers(who, look)
        local full = t and E.from_numbers(t)
        if not full then return msg('I haven\'t seen that gear yet. Change a piece of gear, then try again.') end
        local a, b = E.parts(look), E.parts(full)
        for i = 1, 13 do
            local k = i > 7 and i - i % 2 or i   -- (a weapon's kind and number belong together)
            if a[k] ~= 0 then b[i] = 0 end
        end
        E.wear(who, full); st.locked[who] = table.concat(b, '.')
        msg(whose .. (who == me and ' stay' or ' stays') .. ' like this now, whatever gear is changed.' .. (st.on and '' or ' (It\'s off: //dup on)'))
    else
        local a, b = E.parts(look), {}
        for v in st.locked[who]:gmatch('%d+') do b[#b + 1] = tonumber(v) end
        for k = 1, 13 do
            local q = k > 7 and k - k % 2 or k
            local same = a[q] == b[q] and (k <= 7 or a[q + 1] == b[q + 1])
            b[k + 13] = same and b[q] ~= 0 and 0 or a[k]
        end
        for k = 1, 13 do a[k] = b[k + 13] end
        st.locked[who] = nil
        E.wear(who, E.gear(a))
        msg('Unlocked: gear changes show again.')
    end
    W.dirty = true
end
-- Once, in spite of the lock and of not blinking: what they really wear now. From then on that's what is kept
function E.fresh(who)
    if st.locked[who] then E.lock(who, false, true); E.lock(who, true, true) end
    return E.show(who)
end
-- After a job change the new gear shows by itself: once everything is on (no change for a second and a half), and again if more
-- comes in the first seconds, as GearSwap's set or a lockstyle does. Then it's kept as before
function E.new_job()
    if E.opt('newjob') then local now = os.clock(); E.settling = {at = now + 3, till = now + 15, n = 0} end
end
function E.settle(now)
    local q = E.settling
    if not q then return end
    if q.at and now >= q.at then
        q.at, q.n = nil, q.n + 1
        if st.on and not beast_now(me) and (st.locked[me] or next(st.blink)) then E.fresh(me) end
        if st.on and not beast_now(me) then say('fresh', me) end
    end
    if not q.at and now > q.till or q.n >= 3 then E.settling = nil end
end
-- Drawn anew: a moment without gear, then the look again, so you see it happen (sending what's drawn already changes nothing to see)
function E.redraw()
    local w = E.worn[me]
    if not w or #w ~= 18 or beast_now(me) then return E.fresh(me) end
    local o = {w:sub(1, 2)}
    for i = 1, 8 do o[i + 1] = two(i * 4096) end
    windower.packets.inject_incoming(0x051, '\81\12\0\0' .. table.concat(o) .. MARK)      -- (marked: passes untouched)
    coroutine.schedule(function() if st then E.fresh(me) end end, 0.3)
    return true
end
function E.fresh_cmd(a, asked)                   -- asked: by another window of yours (//dup refresh all)
    if not st.on then return asked or msg('It\'s off, so everybody looks as they really do. //dup on') end
    if a ~= '' and a ~= 'all' then return msg('//dup refresh     you, drawn anew as you are now     //dup refresh all   everybody around too, in all your windows') end
    if E.redraw() == false then return asked or msg('I don\'t know your real gear yet: change any one piece and it shows.') end
    if not asked then say(a == 'all' and 'freshall' or 'fresh', me) end      -- (your other windows may hold your old look, too)
    if asked then a = 'all' end
    if a == 'all' then
        E.again('*')
        for n in pairs(st.looks) do if n ~= me and n:sub(1, 1) ~= '@' then E.fresh(n) end end
    end
    if asked then return end
    msg((a == 'all' and 'Refreshed everybody, in all your windows.' or 'Refreshed.') .. (beast_now(me) and ' (You\'re a monster: your gear shows when you\'re yourself again.)' or ''))
end
function E.power(on, quiet)
    if on == st.on then return end
    if not on and not quiet and E.departs(function() E.power(on, quiet) end) then return end
    local l = {}
    for n in pairs(st.looks) do l[n] = true end
    for n in pairs(st.each) do l[n] = true end
    for n, v in pairs(E.mates) do if v ~= '' then l[n] = true end end
    if on then E.worn[me] = E.worn[me] or from_memory(mob_of(me)); local n = E.beast(st.looks[me]); if n then E.guard(n) end end
    st.on = on; S.later()
    l[me] = true
    for n in pairs(l) do E.show(n) end
    if E.opt('noglow') then E.glow_again() end
    E.tell()
    if W then W.dirty = true end
    if not quiet then msg(on and 'On.' or 'Off: everyone looks as they really do.') end
end
function E.name_of(look)                         -- what to call it
    if not look then return 'what you really are' end
    for k, v in pairs(st.sets) do if v == look then return k end end
    local n = E.beast(look)
    if n then return E.monsters().by[n] or 'model ' .. n end
    return 'gear'
end
-- What a move is called on that monster: as its own family calls it, or else as any does (the same number is another move on another
-- body: 80 is a bee's Final Sting, and Moonlight for somebody else). nil: nobody knows
function E.move_name(n, a)
    local zoo = E.monsters()
    local own = zoo.own and zoo.move_of and n and zoo.own[zoo.move_of[E.kin(n)]]
    local s = own and own[a] or (zoo.names or {})[a]
    if not s or s == '' or s == 'None' or s == 'Noname' then return nil end
    return (s:gsub('%f[%w]%a+%f[%W]', function(w) return ({Ii = 'II', Iii = 'III', Iv = 'IV', Vi = 'VI', Hp = 'HP', Mp = 'MP', Tp = 'TP'})[w] end))
end
-- Libra shows what somebody did by its real name. This is the move they were seen doing instead
function E.tell_libra(id, n, a)
    local s = E.move_name(n, a)
    s = s and s:gsub('[^%w \'%-%.:!&]', '')
    if E.libra == nil then E.libra = windower.dir_exists(windower.addon_path .. '../Libra') and true or false end      -- (nobody else is told)
    if E.libra and s and s ~= '' then windower.send_command(('libra dupmove %d %s'):format(id, s)) end
end
-- What to know about one, said when it's chosen
E.NOTES = {
    [1413] = 'A Leafkin with the game\'s own Dream Hat and a candy cane. The game has no model of him: he\'s made on your PC from its own Leafkin (needs the XIPivot addon), and moves and fights like one. He casts like a Poroggo, with the candy cane for a staff.',
    [1416] = 'Cait Sith in the game\'s own Dream Hat, made for her head: between her ears, with a longer tail and a bobble that swings as she moves. The game has no model of her like that: she\'s made on your PC from its own Cait Sith (needs the XIPivot addon), and moves, fights and casts like her.',
    [1415] = 'Rosulatia dressed for Christmas: glowing lights around her buns, glowing blue crystal earrings, a red bow and two garlands. The game has no model of her like that: she\'s made on your PC from its own Rosulatia (needs the XIPivot addon), and moves, fights and casts like her.',
    [1414] = 'Odin without Sleipnir, floating, as in the cutscene, with the curved sword. The game has no model of him like that: it\'s made on your PC from Odin\'s own files (needs the XIPivot addon).',
    [1829] = 'This is Odin with his long lance. Odin 3 has the curved sword, but no movements for normal attacks.',
    [1830] = 'Odin 3 is the same body with the curved sword instead of the long lance. It has no movements for normal attacks and doesn\'t rear when it leaves; its special moves are the same. Odin has all of them.',
}
E.UNDO_TIP = 'Tip: //dup reset all puts everyone you changed back to normal, you too. //dup reset others: all but you.'
function E.remark(l)
    local n = E.beast(l)
    if not n then return msg(E.UNDO_TIP) end      -- (0.70.83) gear looks too
    if E.NOTES[n] then msg(E.NOTES[n]) end
    -- (0.70.31) a monster's or NPC's head isn't where a player's is: Libra's HP bar over it can be moved to fit
    if E.has_libra == nil then local f = io.open(windower.addon_path .. '../Libra/Libra.lua', 'r'); E.has_libra = f ~= nil; if f then f:close() end end
    -- (0.70.37) what else it can do
    local ok, own = pcall(E.fitting, n)
    if ok and type(own) == 'table' and #own > 0 then msg('Tip: //dup play 1-' .. #own .. ' shows each of its own weapon skills, so you can see them before a fight.') end
    if E.POSES[n] then msg('Tip: it has poses for its casts. //dup pose shows them and what plays at the start and end of each kind of magic.') end
    if E.has_libra then msg('Tip: with Libra, //libra overhead setup lets you drag the HP bar over your head to fit this look.') end
    msg(E.UNDO_TIP)
end
-- (0.75) What a random monster is picked from: sorts and expansions (types.lua), only your favorites, and some never again.
-- st.pool: the letters and numbers that count (none of a kind: all of them), 'fav', 'anyone'. st.never: model number -> true
E.SORTS = {{'a', 'Beasts', 'beast animal animals lizard lizards'}, {'b', 'Birds', 'bird bat bats'}, {'c', 'Bugs', 'bug insect insects vermin'},
    {'d', 'Sea Life', 'sea aquan aquans fish crab crabs'}, {'e', 'Plants', 'plant plantoid plantoids mandragora mandragoras'}, {'f', 'Slimes And Worms', 'slime slimes worm worms amorph amorphs leech leeches'},
    {'g', 'Undead', 'skeleton skeletons ghost ghosts'}, {'h', 'Dragons', 'dragon wyvern wyverns wyrm wyrms'}, {'i', 'Demons', 'demon imp imps'},
    {'j', 'Beastmen', 'beastman goblin goblins orc orcs yagudo quadav tonberry tonberries'}, {'k', 'Arcana', 'golem golems doll dolls automaton automatons machine machines'}, {'l', 'Elementals', 'elemental spirit spirits'},
    {'m', 'Promyvion And Al\'Taieu', 'promyvion altaieu empty lumorian lumorians sea2'}, {'n', 'Avatars', 'avatar summon summons'}, {'o', 'Bosses', 'boss nm nms'},
    {'p', 'Story Characters', 'story hero heroes character characters trust trusts npc npcs'}, {'q', 'Townsfolk', 'people person citizen citizens town'}, {'r', 'Moogles', 'moogle'}, {'s', 'Chocobos And Mounts', 'chocobo chocobos mount mounts'}}
E.ERAS = {{'1', 'Original', 'base vanilla classic'}, {'2', 'Zilart', 'rotz rise'}, {'3', 'Promathia', 'cop chains'}, {'4', 'Aht Urhgan', 'toau aht urhgan treasures'},
    {'5', 'Goddess', 'wotg wings'}, {'6', 'Abyssea +', 'abyssea addon addons acp asa'}, {'7', 'Adoulin', 'soa seekers'}, {'8', 'Later', 'late rov new newest latest odyssey'}}
E.pool_by = {fav = 'fav', favs = 'fav', favorite = 'fav', favorites = 'fav', favourite = 'fav', favourites = 'fav', anyone = 'anyone'}
for _, l in ipairs({E.SORTS, E.ERAS}) do for _, q in ipairs(l) do for w in (q[2]:lower() .. ' ' .. q[3]):gmatch('%w+') do if w ~= 'and' and w ~= 'al' then E.pool_by[w] = E.pool_by[w] or q[1] end end end end
function E.sort_of(n)                            -- 'jo1': letters and a number; '' for one nobody sorted
    if not E.sorted then
        E.sorted = {}
        local ok, t = pcall(require, 'types')
        for k, l in pairs(ok and type(t) == 'table' and t or {}) do if type(k) == 'string' and type(l) == 'table' then for _, i in ipairs(l) do E.sorted[i] = k end end end
    end
    return E.sorted[n] or ''
end
function E.pool_fits(n, pool)
    if st.never[n] or pool.fav and not st.favs[n] then return false end
    local s, sort, era, has_sort, has_era = E.sort_of(n), false, false, false, false
    for k in pairs(pool) do
        if #k == 1 then
            local got = s:find(k, 1, true) ~= nil
            if k:find('%d') then has_era = true; era = era or got else has_sort = true; sort = sort or got end
        end
    end
    return (sort or not has_sort) and (era or not has_era)
end
function E.pool_list(pool)                       -- {{name, numbers}, ...}: by what they are called, without the number behind; and how many models
    local by, l, seen, count = {}, {}, {}, 0
    for _, e in ipairs(E.monsters().list) do
        local n = e[2]
        if not seen[n] and E.pool_fits(n, pool) and not E.banned(n) then
            seen[n] = true; count = count + 1
            local name = bare(E.monsters().by[n] or e[1]):lower()
            if not by[name] then by[name] = {name, {}}; l[#l + 1] = by[name] end
            table.insert(by[name][2], n)
        end
    end
    return l, count
end
function E.pool_name(pool)                       -- 'Dragons, Demons from Adoulin'
    local a, b = {}, {}
    for _, q in ipairs(E.SORTS) do if pool[q[1]] then a[#a + 1] = q[2] end end
    for _, q in ipairs(E.ERAS) do if pool[q[1]] then b[#b + 1] = q[2] end end
    return (pool.fav and 'Your Favorites' or '') .. (pool.fav and #a > 0 and ': ' or '') .. (#a > 0 and table.concat(a, ', ') or not pool.fav and 'Every Sort' or '') .. (#b > 0 and ' from ' .. table.concat(b, ', ') or '')
end
E.drawn = {}                                     -- the last ones, so the same doesn't come again at once
-- One that can fight, if there is one among them. First what it is, then which one of those: else every fourth would be a beastman
function E.random_monster(pool)
    pool = pool or st.pool
    local l, count = E.pool_list(pool)
    if count == 0 then
        if os.clock() - (E.pool_said or -9) > 2 then msg('No monster fits that: ' .. E.pool_name(pool) .. '. From all of them, then. (//dup pool)') end
        E.pool_said = os.clock()
        pool = {}; l, count = E.pool_list(pool)
        if count == 0 then return st.looks[me] end
    end
    local now, spare = E.beast(st.looks[me]), nil
    local keep = math.min(#E.drawn, 12, math.floor(count / 3))
    local late = {}
    for i = #E.drawn - keep + 1, #E.drawn do late[E.drawn[i]] = true end
    local function take(n)
        E.drawn[#E.drawn + 1] = n
        if #E.drawn > 12 then table.remove(E.drawn, 1) end
        return 'm' .. n
    end
    for i = 1, 120 do
        local q = l[math.random(#l)][2]
        local n = q[math.random(#q)]
        local s = E.what(n)
        if s:find('^m') and (n ~= now or count == 1) and (not late[n] or i > 80) then
            if pool.anyone or s:find('?', 1, true) or E.brief(n) == 'fights' then return take(n) end
            spare = spare or n
        end
    end
    return spare and take(spare) or st.looks[me] or 'm268'
end
-- What stands after "random": sorts, expansions, fav, anyone, any (from all of them); a size, all (any size), size (only that), gear.
-- -> {pool, size = percent or 'any', keep = only the size, gear}   or nil and what to say
function E.random_words(text)
    local q, sized, some = {}, false, false
    for w in text:lower():gsub('[,+&]', ' '):gmatch('%S+') do
        local x = w:match('^x(%d*%.?%d+)$') or w:match('^(%d*%.?%d+)x$')
        local v = x and tonumber(x) and tonumber(x) * 100 or tonumber((w:gsub('%%$', '')))
        local k = E.pool_by[w:gsub('[^%w]', '')]
        if v then
            v = math.floor(v + 0.5)
            if v < 10 or v > 1000 then return nil, 'Sizes go from 10 to 1000 percent: random 150' end
            q.size = v
        elseif w == 'gear' then q.gear = true
        elseif w == 'all' then q.size = q.size or 'any'
        elseif w == 'size' or w == 'scale' then sized = true
        elseif w == 'any' or w == 'everything' then q.pool = q.pool or {}; some = true
        elseif w == 'and' or w == 'from' or w == 'monster' or w == 'monsters' or w == 'the' or w == 'of' then      -- (just words)
        elseif k then q.pool = q.pool or {}; q.pool[k] = true; some = true
        else return nil, 'random what? "' .. w .. '" isn\'t one I know. random | random 150 | random all (any size) | random size | random gear | or what: ' .. E.pool_words() end
    end
    if sized and not q.size then q.size = 'any'; if not some then q.keep = true end end
    return q
end
function E.pool_words()
    local l = {}
    for _, t in ipairs({E.SORTS, E.ERAS}) do for _, q in ipairs(t) do l[#l + 1] = q[2]:lower():match('^%w+') end end
    return table.concat(l, ', ') .. ', fav, anyone'
end
function E.pool_set(k, on)                       -- on: nil: the other way round
    if on == nil then on = not st.pool[k] end
    st.pool[k] = on or nil
    S.later(); if W then W.dirty = true end
    return on
end
function E.never(n)                              -- that one doesn't come again
    st.never[n] = true; S.later(); if W then W.dirty = true end
end
function E.pool_cmd(a)
    local w = (a[2] or ''):lower()
    if w == 'never' then
        local how, n = (a[3] or ''):lower(), E.beast(st.looks[me])
        if how == 'clear' or how == 'reset' or how == 'none' then st.never = {}; S.later(); W.dirty = true; return msg('Nobody is left out any more.') end
        if how == 'list' then
            local l = {}
            for i in pairs(st.never) do l[#l + 1] = E.monsters().by[i] or 'Model ' .. i end
            table.sort(l)
            return msg(#l > 0 and 'Never: ' .. table.concat(l, ', ') .. '.   //dup pool never clear' or 'Nobody is left out.')
        end
        if how ~= '' then
            local l, name = E.find_monster(table.concat(a, ' ', 3))
            if not l then return msg(name) end
            n = E.beast(l)
        end
        if not n then return msg('//dup pool never leaves out the monster you are now. //dup pool never <name> | list | clear') end
        E.never(n)
        return msg((E.monsters().by[n] or 'That one') .. ' won\'t come at random any more.')
    elseif w == 'all' or w == 'reset' or w == 'everything' or w == 'any' then st.pool = {}; S.later(); W.dirty = true
    elseif w ~= '' then
        local l = {}
        for i = 2, #a do
            local k = E.pool_by[a[i]:lower():gsub('[^%w]', '')]
            if not k then return msg('I don\'t know "' .. a[i] .. '". //dup pool ' .. E.pool_words() .. '     all: everything again. never: not this one any more') end
            l[#l + 1] = k
        end
        for _, k in ipairs(l) do E.pool_set(k) end
    end
    local _, count = E.pool_list(st.pool)
    local out = 0
    for _ in pairs(st.never) do out = out + 1 end
    msg('Random picks from: ' .. E.pool_name(st.pool) .. ', ' .. count .. ' models' .. (st.pool.anyone and ', also who can\'t fight' or '') .. (out > 0 and '. Never: ' .. out or '') .. '.')
    if w == '' then msg('//dup pool ' .. E.pool_words() .. ': on, or off again. all: everything. never: not this one any more. Just once: //dup random adoulin beastmen') end
end
-- (0.71) Favorites: monsters and NPCs you like, on a line of their own in the window
function E.fav(n, on)                            -- on: true | false | nil: the other way round
    if on == nil then on = not st.favs[n] end
    st.favs[n] = on or nil
    S.later(); if W then W.dirty = true end
    return on
end
function E.fav_list()                            -- {name, number}, by name
    local l, by = {}, E.monsters().by
    for n in pairs(st.favs) do if type(n) == 'number' then l[#l + 1] = {by[n] or 'Model ' .. n, n} end end
    table.sort(l, function(a, b) local x, y = E.order(a[1]), E.order(b[1]); if x ~= y then return x < y end return a[2] < b[2] end)
    return l
end
function E.random_fav()                          -- one of them, another than now if there is one
    local l, now = {}, E.beast(st.looks[me])
    for n in pairs(st.favs) do if type(n) == 'number' and not E.banned(n) and E.what(n):find('^[me]') then l[#l + 1] = n end end
    if #l > 1 then for i = #l, 1, -1 do if l[i] == now then table.remove(l, i) end end end
    return #l > 0 and 'm' .. l[math.random(#l)] or nil
end
-- (0.71) A look for a zone, or for every town: it goes on when you come there, and what you were before comes back when you leave,
-- unless you changed it yourself meanwhile. And something new on the first login of a day
function E.zone_name(k)
    if k == 'town' then return 'Every Town' end
    local ok, r = pcall(function() return require('resources').zones[k].en end)
    return ok and r or 'Zone ' .. tostring(k)
end
function E.zone_says(v)                          -- what a zone's look is called
    return v == 'fav' and 'A Random Favorite' or v == 'me' and 'Yourself' or v and (E.beast(v) and E.name_of(v) or E.name_of(v) ~= 'gear' and E.name_of(v) or 'Your Gear Look') or 'Nothing Special'
end
function E.zone_key()                            -- what counts where you are: this zone's own, else that for towns
    local z = windower.ffxi.get_info().zone
    return st.zones[z] and z or E.TOWNS[z] and st.zones.town and 'town' or nil
end
local function zone_look(v)                      -- -> the look (nil: yourself), and whether there is one
    if v == 'me' then return nil, true elseif v == 'fav' then local l = E.random_fav(); return l, l ~= nil end
    local n = E.beast(v)
    return v, not (n and E.banned(n))
end
function E.zone_apply()                          -- you came to a zone, or its look was changed
    local key, on, cur = E.zone_key(), st.at_zone, st.looks[me]
    if on.key ~= nil and on.key == key then return end
    local to = cur
    if on.key ~= nil and (on.look or '') == (cur or '') then to = on.base ~= '' and on.base or nil end      -- (still what it had put on)
    st.at_zone = {}
    if key then
        local l, fine = zone_look(st.zones[key])
        if fine then st.at_zone = {key = key, look = l or '', base = to or ''}; to = l end
    end
    S.later()
    if to ~= cur then E.wear(me, to) end
end
function E.zone_set(key, v)                      -- key: a zone's number or 'town'. v: a look, 'fav', 'me' or nil: nothing special
    local on = st.at_zone
    st.zones[key] = v
    if on.key == key then                        -- (it's changed where it counts right now: as if you came here once more)
        if v == nil then st.at_zone = {} else on.key = false; E.zone_apply() end
    elseif E.zone_key() == key then
        if E.came_as ~= nil and on.key == nil then on.key, on.look, on.base = false, st.looks[me] or '', E.came_as end      -- (you go back to what you were when you came)
        E.zone_apply()
    end
    S.later(); if W then W.dirty = true end
end
function E.auto_tick(now)                        -- once you're really there
    if not E.auto_at or now < E.auto_at or not st.on or E.probing or E.test then return end
    if E.back_at or not mob_of(me) then E.auto_at = now + 0.5; return end
    E.auto_at = nil
    local day = os.date('%Y-%m-%d')
    if E.auto_login then
        E.auto_login = nil
        if st.daily ~= 'off' and st.daily_last ~= day then
            local l = st.daily == 'fav' and E.random_fav() or st.daily == 'any' and E.random_monster() or nil
            if l then
                st.daily_last = day; S.later()
                if st.at_zone.key ~= nil and (st.at_zone.look or '') == (st.looks[me] or '') then st.at_zone.base = l      -- (this zone has its own: it's for afterwards)
                else E.wear(me, l) end
                msg('Today you\'re ' .. E.name_of(l) .. '. //dup normal: yourself again. //dup daily off: no more surprises.')
            end
        end
    end
    local was = st.looks[me]
    if st.at_zone.key == nil then E.came_as = was or '' else E.came_as = st.at_zone.base end
    E.zone_apply()
    if st.looks[me] ~= was and st.at_zone.key then msg(E.zone_name(st.at_zone.key) .. ': ' .. E.zone_says(st.looks[me] or 'me') .. '.') end
end
function E.auto_cmd(cmd, a1, rest)               -- //dup fav | zone | town | daily
    local now = st.looks[me]
    if cmd == 'daily' then
        local to = ({off = 'off', any = 'any', random = 'any', monster = 'any', on = 'any', fav = 'fav', favorite = 'fav', favorites = 'fav'})[a1]
        if not to then return msg('//dup daily any | favorite | off     (now: ' .. st.daily .. ')') end
        st.daily = to; S.later(); W.dirty = true
        return msg(to == 'off' and 'No more surprises.' or 'On your first login each day: ' .. (to == 'fav' and 'one of your favorites.' or 'a random monster.'))
    elseif cmd == 'zone' or cmd == 'town' then
        local key = cmd == 'town' and 'town' or windower.ffxi.get_info().zone
        if a1 == 'list' then
            local l = {}
            for k, v in pairs(st.zones) do l[#l + 1] = E.zone_name(k) .. ': ' .. E.zone_says(v) end
            table.sort(l)
            return msg(#l > 0 and table.concat(l, ',  ') .. '.' or 'No zone has a look of its own.')
        end
        local v
        if a1 == 'this' then if not now then return msg('You look like yourself. //dup ' .. cmd .. ' me: always yourself there.') end v = now
        elseif a1 == 'fav' or a1 == 'favorite' or a1 == 'random' then if not next(st.favs) then return msg('You have no favorites yet: //dup fav adds the monster you are.') end v = 'fav'
        elseif a1 == 'me' or a1 == 'normal' then v = 'me'
        elseif a1 ~= 'off' then return msg('//dup ' .. cmd .. ' this | favorite | me | off | list     ' .. E.zone_name(key) .. ': ' .. E.zone_says(st.zones[key]) .. '.') end
        E.zone_set(key, v)
        return msg(E.zone_name(key) .. ': ' .. E.zone_says(v) .. '.')
    end
    if a1 == 'list' then
        local l = {}
        for i, q in ipairs(E.fav_list()) do l[i] = q[1] end
        return msg(#l > 0 and 'Favorites: ' .. table.concat(l, ', ') .. '.' or 'No favorites yet: //dup fav adds the monster you are.')
    elseif a1 == 'random' then
        local l = E.random_fav()
        if not l then return msg('No favorites yet: //dup fav adds the monster you are.') end
        E.wear(me, l); return msg('You look like ' .. E.name_of(l) .. '.')
    end
    local n = E.beast(now)
    if rest ~= '' then local l = E.find_monster(rest); n = E.beast(l); if not n then return msg('I don\'t know a monster called that.') end end
    if not n then return msg('Be a monster or NPC first, or name one: //dup fav <name>     //dup fav list | random') end
    local on = E.fav(n)
    msg((E.monsters().by[n] or 'Model ' .. n) .. (on and ' is a favorite now.' or ' is no favorite any more.'))
end
function E.random_size()                         -- small or big, as often; never the size you are, never just normal
    local l = {}
    for _, n in ipairs({20, 25, 30, 40, 50, 60, 150, 175, 200, 250, 300, 400}) do if n ~= st.body then l[#l + 1] = n end end
    return l[math.random(#l)]
end
function E.random_gear()
    local s = E.items().sets
    if #s == 0 then return nil end
    local n = s[math.random(#s)]
    local t = {0, 0, n, n, n, n, n, 0, 0, 0, 0, 0, 0}
    local function any(slot, ok)
        local l = {}
        for m, q in pairs(E.items().types[slot] or {}) do if not ok or ok(q) then l[#l + 1] = m end end
        table.sort(l)
        return l[math.random(#l)]
    end
    local m = any('main')
    t[8], t[9] = E.kind_of('main', m), m
    if t[8] ~= 1 and not TWO[t[8]] then
        local o = any('sub', function(q) return q == 99 or q == t[8] end)
        if o then t[10], t[11] = E.kind_of('sub', o), o end
    end
    return E.gear(t)
end
-- face and gear as numbers, for the picture: {race, face, head ... ranged}, or {model = n}
function E.numbers(who, look, demo)
    local n = E.beast(look)
    if n then return {model = n} end
    if who and who:sub(1, 1) == '@' and look and not demo then
        local w = E.trust_body(look)
        local t = {w:byte(2), w:byte(1)}
        for i = 1, 8 do t[i + 2] = u16(w, 1 + i * 2) % 0x1000 end
        return t
    elseif who and who:sub(1, 1) == '@' and not demo then
        for _, t in pairs(E.trusts) do if t.who == who then local q = E.npc[t.id]; q = q and q.model or t.real; return q and {model = q} or nil end end
        return nil
    end
    local crowd = who and who:sub(1, 1) == '*'
    local w = not demo and not crowd and E.real(who) or nil
    if not w then
        if not demo and not crowd and not (look and E.parts(look)[1] > 0) then return nil end
        w = string.char(2, crowd and E.crowd_of[who] and E.crowd_of[who][3] or 2, 0, 16, 0, 32, 0, 48, 0, 64, 0, 80, 0, 96, 0, 112, 0, 128)
    end
    if look then w = E.mix(w, look) end
    local t = {w:byte(2), w:byte(1)}
    if t[1] < 1 or t[1] > 8 then return nil end
    for i = 1, 8 do t[i + 2] = u16(w, 1 + i * 2) % 0x1000 end
    return t
end
function E.freeze(who)                           -- what they wear now, as a look of its own
    local w = E.real(who)
    if not w then return nil end
    local t = {w:byte(2), w:byte(1)}
    for i = 1, 8 do t[i + 2] = u16(w, 1 + i * 2) % 0x1000 end
    return E.from_numbers(t)
end

----------------------------------------------------------------------------- the window (dresswin.lua, drawn by gui.lua)
-- NPCs that can't fight learn it from a model with the same body: see fighters.lua
function E.kin(n) local d = n and E.F and E.F.built and E.F.built[n]; return d or n end      -- (an NPC that was taught has its teacher's moves)
E.F = assert(loadfile(windower.addon_path .. 'fighters.lua'))()({dll = function() return E.dll() end, msg = msg, name = function(n) return E.monsters().by[n] end,
    off = function() return not st or st.opt.nofight == true end, who = function() return me end,
    teacher = function(n) return st and st.opt.teach and st.opt.teach[n] end, keep_out = function() return st and st.opt.weapon_out == true end, no_skirt = function() return st and st.opt.no_skirt == true end, all_lights = function() return st and st.opt.all_lights == true end, old_way = function() return st and st.opt.old_way == true end, keep_moves = function(n) return E.keep_moves(n) end, own_cast = function(n) return st and st.opt.own_cast and st.opt.own_cast[n] == true end, one_body = function() return false end,
    file = function(i) return E.file_no(i) end,
    float_moves = function(q) for n in pairs(E.F.FLOATS) do if E.F.FLOATS[n].moves == q then E.float_list(n) end end; local l = {}; for _, v in pairs(q) do if v.src then l[#l + 1] = v end end; return l end,
    moves = function(d)                          -- the files of a fighter's special moves
        local zoo, l = E.monsters(), {}
        if not (st and st.opt.teacher_moves) then return l end
        for _, a in ipairs(zoo.moves and zoo.move_of and zoo.moves[zoo.move_of[d]] or {}) do
            local i = E.move_file(a)
            local path = i and E.file_no(i)
            if path then l[#l + 1] = {a = a, path = path} end
        end
        return l
    end})
function E.fight_cmd(a1, rest)
    local F = E.F
    if not F.has_pivot() then return msg('This needs the XIPivot addon (it loads changed model files from its own folder, the game\'s stay as they are).') end
    if a1 == 'scan' then
        if F.scan() then msg('Looking through the game\'s models, about a minute. Keep playing.') else msg('libs/_DressLook14.dll isn\'t loaded: //lua r dressupplus') end
    elseif a1 == 'on' or a1 == 'off' then
        st.opt.nofight = a1 == 'off' or nil; S.later()
        if a1 == 'off' then F.forget_all() else F.refresh() end
        msg(a1 == 'off' and 'NPCs are as the game made them again (the next time they\'re loaded).' or 'NPCs that can\'t fight learn it when you become one.')
    elseif a1 == 'as' then                           -- who the body you're wearing learns from
        local n = beast_now(me)
        if not n or not F.db then return msg('Become the NPC first, then: //dup fight as <a fighter\'s name>   (//dup fight as nearest: the nearest body; //dup fight as usual: back to the one that suits it)') end
        if F.can_fight(n) then return msg((E.monsters().by[n] or 'This one') .. ' fights by itself.') end
        st.opt.teach = st.opt.teach or {}
        rest = (rest or ''):lower()
        if rest == 'usual' or rest == '' then st.opt.teach[n] = nil
        elseif rest == 'nearest' then st.opt.teach[n] = 0
        else
            local look, name = E.find_monster(rest)
            local d = look and tonumber(tostring(look):match('^m(%d+)$'))
            if not d then return msg('I don\'t know a fighter called "' .. rest .. '".') end
            if not F.can_fight(d) then return msg(name .. ' can\'t fight either.') end
            if not F.fit(d, n) then return msg(name .. '\'s body is too unlike this one to teach it.') end
            st.opt.teach[n] = d
        end
        S.later()
        local d = F.donor(n)
        msg((E.monsters().by[n] or 'This one') .. (d and (' learns from ' .. (E.monsters().by[d] or '?') .. ' from now on. Change to it again; if it was on screen already, it shows after the next zone.') or ' has nobody to learn from.'))
    elseif a1 == 'lights' then                       -- the Star Sybil: one blue light, or all six of Shantotto II's
        st.opt.all_lights = not st.opt.all_lights or nil; S.later()
        F.built, F.files = {}, {}
        msg(st.opt.all_lights and 'The Star Sybil has all six of Shantotto II\'s lights. Become her again (and zone, if she was on screen).' or 'The Star Sybil has one light, the blue one. Become her again (and zone, if she was on screen).')
    elseif a1 == 'moves' then                        -- (a try that the game didn't go along with: it bends them out of shape. Off unless asked for)
        st.opt.teacher_moves = not st.opt.teacher_moves or nil; S.later()
        E.can_do = {}
        F.built, F.files = {}, {}
        msg(st.opt.teacher_moves and 'Taught NPCs try their teacher\'s special moves (the game bends most of them out of shape). Become it again.' or 'Taught NPCs use a plain blow as their special move, or the one of their own you chose (//dup fight keep).')
    elseif a1 == 'twin' then                         -- a second body while the weapon is drawn, or one body for everything
        st.opt.one_body = not st.opt.one_body or nil; S.later()
        E.redo = true
        msg(st.opt.one_body and 'Taught NPCs have one body: they cast standing on the ground, weapon and lights away, also in a fight.' or 'Taught NPCs change to their body for a fight while your weapon is drawn: they cast as their teacher does.')
    elseif a1 == 'way' then                          -- on its teacher's bones (the teacher's special moves fit it), or the way before 0.69
        st.opt.old_way = not st.opt.old_way or nil; S.later()
        E.can_do = {}
        F.built, F.files, F.way = {}, {}, {}
        msg(st.opt.old_way and 'Taught NPCs keep their own bones, as before 0.69 (their teacher\'s special moves don\'t fit them). Become it again.' or 'Taught NPCs are put on their teacher\'s bones, so its special moves fit them. Become it again.')
    elseif a1 == 'skirt' then                        -- a skirt or robe goes with the legs in the fighter's motions, or hangs still
        st.opt.no_skirt = not st.opt.no_skirt or nil; S.later()
        F.built, F.files = {}, {}
        msg(st.opt.no_skirt and 'Skirts and robes hang still in a fight. Become it again (and zone, if it was on screen).' or 'Skirts and robes are pushed by the legs in a fight. Become it again (and zone, if it was on screen).')
    elseif E.dev and a1 == 'trace' then                        -- (for development, a test) what happens around a fight's end, to data/trace_<name>.txt
        E.trace = not E.trace or nil
        if E.trace then
            local f = io.open(windower.addon_path .. 'data/trace_' .. me .. '.txt', 'a')
            if f then f:write(('\n==== trace on %s, version %s, looks like %s\n'):format(os.date('%H:%M:%S'), _addon.version, tostring(st.looks[me]))); f:close() end
            E.trace_n = 0
        end
        msg(E.trace and 'Trace on: fight and disengage, as a monster and as yourself (//dup real), then //dup fight trace again.' or 'Trace off. Written to data/trace_' .. me .. '.txt.')
    elseif E.dev and a1 == 'routines' then                     -- (for development) what the body you wear can play by name, written to data/routines_<model>.txt
        local n = beast_now(me)
        if not n then return msg('Become a monster or NPC first, then: //dup fight routines') end
        E.blue_body[n] = nil
        local l = {}
        for k in pairs(E.routines(n)) do l[#l + 1] = k end
        table.sort(l)
        local f = io.open(windower.addon_path .. 'data/routines_' .. n .. '.txt', 'w')
        if f then f:write(table.concat(l, ' '), '\n', tostring(E.file_of(E.kin(n))), '\n', tostring(windower.ffxi_path), '\n', 'havoc spiral 634: ', tostring(E.file_no(E.move_file(634))), ' / ', tostring(E.move_file(634)), '\n'); f:close() end
        msg(#l .. ' routines of model ' .. n .. ' written to data/routines_' .. n .. '.txt.')
    elseif a1 == 'keep' then                         -- which of its own moves a taught NPC keeps, next to its teacher's
        local n = beast_now(me)
        if not n or not F.built[n] then return msg('Become a taught NPC first, then: //dup fight keep <one of its own moves>   (//dup fight keep all: every one of its own)') end
        st.opt.keep = st.opt.keep or {}
        rest = E.plain(rest or '')
        if rest == 'all' then st.opt.keep[n] = 'all'; E.can_do[n] = nil; S.later(); return msg('It uses all of its own moves.') end
        if rest == 'none' then st.opt.keep[n] = nil; E.can_do[n] = nil; S.later(); return msg('It uses a plain blow.') end
        local was = st.opt.keep[n]
        st.opt.keep[n] = nil; E.can_do[n] = nil
        local found, names, own = nil, E.monsters().names or {}, {}
        E.listing_own = true
        local all = E.fitting(n) or {}
        E.listing_own, E.can_do[n] = nil, nil
        for _, a in ipairs(all) do
            if not E.taught_move(n, a) then
                own[#own + 1] = (names[a] or ('move ' .. a))
                if E.plain(names[a] or '') == rest or tostring(a) == rest then found = a end
            end
        end
        if not found then st.opt.keep[n] = was; E.can_do[n] = nil; return msg(#own > 0 and ('Its own moves: ' .. table.concat(own, ', ') .. '.') or 'It has no moves of its own (the list of moves may still be read: try again in a moment).') end
        st.opt.keep[n] = found; E.can_do[n] = nil; S.later()
        msg('Of its own moves it keeps ' .. (names[found] or found) .. '; the rest are its teacher\'s.')
    elseif a1 == 'cast' then                         -- (0.70.60) a taught NPC that casts like somebody else out of a fight (the Star Sybil, like Shantotto): or as it did before
        local n = beast_now(me)
        if not n or not F.built[n] or not F.PEACE then return msg('Become a taught NPC first, then: //dup fight cast own | taught') end
        rest = (rest or ''):lower()
        if rest ~= 'own' and rest ~= 'taught' then return msg('//dup fight cast own: out of a fight it casts the way it did before.   //dup fight cast taught: the way it was taught (the Star Sybil: like Shantotto).') end
        st.opt.own_cast = st.opt.own_cast or {}
        st.opt.own_cast[n] = rest == 'own' or nil; S.later()
        F.built, F.files = {}, {}
        msg((rest == 'own' and 'Out of a fight it casts the way it did before.' or 'Out of a fight it casts the way it was taught.') .. ' Become it again, then zone.')
    elseif a1 == 'weapon' then                       -- what a taught NPC holds: put away outside a fight, or out all the time like the fighter
        st.opt.weapon_out = not st.opt.weapon_out or nil; S.later()
        F.built, F.files = {}, {}
        msg(st.opt.weapon_out and 'What a taught NPC holds stays out all the time, as on the fighter it learned from. Become it again (and zone, if it was on screen).' or 'What a taught NPC holds is put away while it isn\'t fighting. Become it again (and zone, if it was on screen).')
    elseif a1 == 'big' then                          -- how often Odin 2's long moves come in a fight
        rest = (rest or ''):lower()
        if rest ~= 'rare' and rest ~= 'often' and rest ~= 'never' then return msg('Gungnir and Grimnir in a fight: ' .. (st.opt.big or 'rare') .. '.   //dup fight big rare (one every 3 minutes at most) | often (as any other move) | never (only with //dup play)') end
        st.opt.big = rest ~= 'rare' and rest or nil; S.later()
        msg(rest == 'rare' and 'Gungnir and Grimnir come once every 3 minutes at most.' or rest == 'often' and 'Gungnir and Grimnir come as often as his other moves. He doesn\'t swing while one goes on.' or 'Gungnir and Grimnir only come with //dup play 7 and //dup play 8.')
    elseif a1 == 'effects' then
        st.opt.noswing = not st.opt.noswing or nil; S.later()
        msg(st.opt.noswing and 'Bodies without attacks just stand when you hit.' or 'Bodies without attacks get a little effect when you hit, every few seconds.')
    elseif a1 == 'list' then
        if not F.db then return msg('First: //dup fight scan') end
        if not F.list(function(n) msg(n .. ' models that can\'t fight, and who each could learn from: data/fighters_list.txt') end) then msg('Comparing the bodies nobody shares a skeleton with, a moment...') end
    else
        if not F.db then return msg('NPCs that can\'t fight can learn it from a model with the same body. Once: //dup fight scan') end
        local can, teach, alone = F.count()
        local n = 0
        for _ in pairs(F.built) do n = n + 1 end
        msg(('%s. %d models fight by themselves, %d can be taught (%d so far), %d have nobody to learn from.     //dup fight scan | on | off | list | effects | weapon | cast | skirt | lights | way | big | keep <move> | as <name>'):format(st.opt.nofight and 'Off' or 'On', can, teach, n, alone))
    end
end
assert(loadfile(windower.addon_path .. 'afterglow.lua'))()(E, {st = function() return st end, me = function() return me end, from_memory = from_memory})      -- (0.84)
assert(loadfile(windower.addon_path .. 'play.lua'))()(E, {st = function() return st end, me = function() return me end, msg = msg, say = say, with_bits = with_bits, four = four, beast_now = beast_now})
assert(loadfile(windower.addon_path .. 'emotes.lua'))()(E, {st = function() return st end, me = function() return me end, msg = msg, say = say, with_bits = with_bits, four = four, beast_now = beast_now})      -- (0.82) //dup emote: what people do in the cutscenes
assert(loadfile(windower.addon_path .. 'borrow.lua'))()(E, {st = function() return st end, me = function() return me end, msg = msg, say = say, with_bits = with_bits, bits = bits, beast_now = beast_now, S = S})      -- (0.85) the effects of any move, lent to one of yours
W = assert(loadfile(windower.addon_path .. 'dresswin.lua'))()({E = E, S = S, themes = themes, msg = msg,
    beast = function() return beast_now(me) end,
    st = function() return st end, me = function() return me end, run = function(l) E.run(l) end, closed = function() ontop.release() end})
W.newer = ontop.newer                            -- (the window is only made again when another addon's came up since)
local U = W.U
function E.W_dirty() W.dirty = true end
function E.open_page(p) W.open_up(me); W.page = p; W.dirty = true end
local ctrl, esc = false, false
require('keylock').watch(function() return st and W.open and (W.pick or W.page == 'help' and W.ask) end)        -- keys typed into a box stay out of the game
windower.register_event('keyboard', function(dik, down, flags, blocked)
    if dik == 29 or dik == 157 then ctrl = down end
    if st and not (down and (blocked or windower.ffxi.get_info().chat_open)) and W.key(dik, down) then return true end      -- typing in a list
    if dik ~= 1 then return end                  -- Esc closes the window if it's the last thing you opened or clicked
    if not down then local mine = esc; esc = false; return mine or nil end
    if esc then return true end
    if blocked or not st or not W.open or W.mini or not W.revealed or not ontop.focused() or windower.ffxi.get_info().chat_open then return end
    esc = true
    W.shut()
    return true
end)
local function pointer(w, t, x, y, delta)
    if w.pull then                               -- turning the picture
        if t == 0 and w.right and (math.abs(x - w.right[1]) > 3 or math.abs(y - w.right[2]) > 3) then w.right = nil end
        if t == 0 then w.pull.pull(x - w.pull_x, y - w.pull_y, w.pull_up == 5); w.pull_x, w.pull_y = x, y 
        elseif t == w.pull_up then
            w.pull = nil
            if t == 5 and w.right then w.back() end
            w.right = nil
        end
        return true
    end
    if w.drag then
        if t == 0 then
            if not w.ghosting and (math.abs(x - w.drag.x0) > 3 or math.abs(y - w.drag.y0) > 3) then w.ghost_on() end
            if w.ghosting then w.ghost_move(x - w.drag.dx, y - w.drag.dy) end
        elseif t == 2 then
            local moved = w.ghosting
            w.drag = nil
            if moved then w.ghost_off(); S.later() end
        end
        return true
    end
    local h = w.hit(x, y)
    if t == 2 and w.press then
        local was = w.press
        w.press = nil
        if h and h.name == was and h.act then h.act(); w.dirty = true end
        return true
    end
    if t == 0 then
        local name = h and h.name or 'window'
        if name ~= w.hover then w.hover = name; w.dirty = true end
        return
    elseif t == 4 then                           -- the right button: tilts the picture, and a click with it goes back
        w.right = {x, y}
        if h and h.pull then w.pull, w.pull_x, w.pull_y, w.pull_up = h, x, y, 5 end
    elseif t == 1 then
        if h and h.pull then w.pull, w.pull_x, w.pull_y, w.pull_up = h, x, y, 2
        elseif h and h.act then w.press = h.name
        else w.drag = {dx = x - w.geo.x, dy = y - w.geo.y, x0 = x, y0 = y} end
    elseif t == 5 then
        if w.right then w.back() end
        w.right = nil
    elseif t == 10 then
        if ctrl then w.size(delta > 0 and 0.05 or -0.05) else w.wheel(delta > 0) end
    end
    return true
end
windower.register_event('mouse', ontop.wrap(function(t, x, y, delta, blocked)
    if not st then return end
    if t == 3 then t = 1 end
    local on = W.drag or W.pull or W.press and t == 2 or not blocked and W.open and W.geo and U.inside(W.geo, x, y)
    if not on and W.hover and t == 0 then W.hover = nil; W.dirty = true end
    if not on or not W.geo then return end
    return pointer(W, t, x, y, delta)
end, {
    windows = function() return st and W.open and W.geo and W.revealed and {W.geo} or nil end,
    busy = function() return W.drag or W.press or W.pull end,
    raise = function() W.raise() end,
    clips = true,
}))
-- what another addon's window in front of this one covers isn't drawn (a text would show through it)
function E.covered()
    local g, l, key = W.geo, {}, ''
    if W.open and g then
        for _, c in ipairs(ontop.covers()) do
            if c.x < g.x + g.w and c.x + c.w > g.x and c.y < g.y + g.h and c.y + c.h > g.y then
                l[#l + 1] = c; key = key .. ('%d,%d,%d,%d;'):format(c.x, c.y, c.w, c.h)
            end
        end
    end
    if key ~= (E.cover_key or '') then E.cover_key = key; W.cover = #l > 0 and l or nil; W.dirty = true end
end
function E.open_window(who) W.open_up(who); ontop.focus() end

----------------------------------------------------------------------------- your party's trusts
-- The server describes them like any NPC (0x00E, with a model number), so that number is changed on the way in, as with players. Their
-- names in here start with '@' ('@' alone: all of them), so a player called the same is somebody else.
-- Pets (avatars, spirits, wyverns, jug pets, charmed monsters, automatons, luopans) are the same thing: yours, and those of your other
-- characters. Their names start with '@~' and are small letters only ('@~' alone: all pets), so each avatar can have a look of its own.
E.trusts, E.npc = {}, {}                         -- id -> {name, index, id, who, real, pet}: in your party now;   id -> {number, kind, message}
local HUMAN = string.char(0, 1, 0, 16, 0, 32, 0, 48, 0, 64, 0, 80, 0, 96, 0, 112, 0, 128)
function E.trust_body(l) return l and E.mix(HUMAN, l) or nil end      -- face, race, eight numbers: a trust has no gear of its own to keep
function E.trust_wears(t)                        -- their look, whoever chose it; nil: as they are
    if not st.on or not t or t.free then return nil end
    local l = st.looks[t.who]
    if not l and st.share and (E.mates[t.who] or '') ~= '' then l = E.mates[t.who] end
    l = l or not st.plain[t.who] and st.looks[t.pet and '@~' or '@'] or nil
    local n = E.beast(l)
    if n and (E.banned(n) or not E.what(n):find('^[me]')) then return nil end
    return l
end
function E.trust_look(t) return E.beast(E.trust_wears(t)) end         -- the monster's number, if it's one
-- An NPC is either a model (kind 0: the number is in every message, and the game looks at it every time) or somebody in a player's
-- gear (kind 1: nine numbers, only looked at with the model flag). Its name comes right after the model, where the gear would be.
local TRUST_AT = 0x31                            -- the kind of NPC (three bits), then the model's number
function E.trust_chunk(original, d)              -- 0x00E as it should reach the game
    local id, index, flags = u32(original, 5), u16(original, 9), original:byte(0x0B)
    local t = E.trusts[id]
    if index < 0x700 and not t then return E.folk_chunk(original, d, id, index, flags) end
    if bit.band(flags, 0x20) ~= 0 then
        E.folk[id] = nil
        local was = t and t.pet and not t.trial and t or E.went[id] and os.clock() - E.went[id].gone_at < 9 and E.went[id] or nil
        E.npc[id], E.went[id] = nil, nil
        if was then E.goes(was, 'gone') end
        E.heard[id] = nil
        if t then t.shown = nil end
        return d
    end
    if not t then                                -- somebody new: a pet just called?
        local known, now = E.npc[id], os.clock()
        if not known then E.trust_at, E.trust_rush = 0, now + 1 end
        if not known or known.at >= (E.call_from or now) then t = E.first_sight(original, id, index, flags)      -- (its first word may be without its name)
        elseif now < (E.call_until or 0) then    -- (one that left, and something was still said about it: called again, it's new)
            local w = windower.ffxi.get_mob_by_index(index)
            if not w or w.id ~= id or w.valid_target == false then t = E.first_sight(original, id, index, flags) end
        end
        if t then E.legs_note(('%s  %s came, known at once'):format(os.date('%H:%M:%S'), t.name)) end
    end
    if t and t.pet and not t.trial then          -- (what's said about a pet of yours; no life left, or it's to vanish)
        local state, life = original:byte(0x20) or 0, original:byte(0x1F) or 100
        E.hear(id, ('0E:%02x state %d life %d %s'):format(flags, state, life, original:sub(0x21, 0x30):gsub('.', function(c) return ('%02x'):format(c:byte()) end)))
        if not t.left and bit.band(flags, 4) ~= 0 and (state == 2 or state == 3) then E.goes(t, 'state ' .. state) end
    end
    local q = E.npc[id] or {at = os.clock()}
    E.npc[id] = q
    if bit.band(flags, 4) ~= 0 then q.said = original end
    local kind = original:byte(TRUST_AT) % 8
    if #d < 0x34 or kind >= 2 and kind <= 4 then return d end          -- (doors, lifts, ships)
    local named = bit.band(flags, kind == 0 and 8 or 0x48) ~= 0
    if kind == 0 or kind == 5 or kind == 6 then q.real = original:sub(TRUST_AT, TRUST_AT + 3) .. ('\0'):rep(8)
    elseif bit.band(flags, 0x10) ~= 0 and #original >= TRUST_AT + 19 then q.real = original:sub(TRUST_AT, TRUST_AT + 19) end
    if kind ~= 1 and kind ~= 7 then q.model = u16(original, TRUST_AT + 2) end
    local l = E.trust_wears(t)
    if not t then return E.folk_chunk(original, d, id, index, flags) end      -- (somebody else's)
    if not l then t.shown = nil; return d end
    local n = E.beast(l)
    if n and (kind == 0 or not named) then
        t.shown = l
        return d:sub(1, TRUST_AT - 1) .. two(0) .. two(n) .. d:sub(TRUST_AT + 4)
    end
    if named or t.shown ~= l then                -- their name is in it, or they aren't dressed yet: that comes right after
        t.shown = nil; E.trust_at = 0
        return d
    end
    return d:sub(1, 0x0A) .. string.char(flags - bit.band(flags, 0x10)) .. d:sub(0x0C, TRUST_AT - 1) .. two(1) .. d:sub(TRUST_AT + 2)
end
-- and the end of a trust's killing blow, as with yours: the news that the fight is over (0x00E) waits until the move is done, or until
-- they walk off, fight the next one or aren't a monster any more
local function trust_says(t, s, status)          -- tells the game what they're doing, and nothing else about them
    local l = E.trust_wears(t)
    local n = E.beast(l)
    s = s:sub(3, 0x0A) .. '\4' .. s:sub(0x0C, 0x1F) .. string.char(status) .. s:sub(0x21, TRUST_AT - 1)
        .. (n and two(0) .. two(n) or l and two(1) .. s:sub(TRUST_AT + 2, TRUST_AT + 3) or s:sub(TRUST_AT, TRUST_AT + 3)) .. s:sub(TRUST_AT + 4)
    windower.packets.inject_incoming(0x00E, '\14' .. string.char((#s + 2) / 2) .. s)
end
function E.trust_move(t, n, a)
    if not E.opt('finish') then return end
    local w, now, q = windower.ffxi.get_mob_by_index(t.index), os.clock(), E.npc[t.id]
    local late = t.doing == 0 and t.ended and now - t.ended < 0.3
    local held = t.move and t.move.waits
    if not late and not held and t.doing ~= 1 and (t.doing or not w or w.status ~= 1) then return end
    t.move = {till = now + lasts(n, a), x = w and w.x, y = w and w.y, waits = late or held}
    if late and q and q.said and #q.said >= 0x34 then trust_says(t, q.said, 1) end
end
function E.trust_hold(original, d)
    local t, flags = E.trusts[u32(original, 5)], original:byte(0x0B)
    if not t then return d end
    if bit.band(flags, 0x20) ~= 0 then t.move, t.doing = nil, nil; return d end
    if bit.band(flags, 4) == 0 then return d end
    local now = original:byte(0x20)
    if now == 0 and t.doing == 1 then t.ended = os.clock() end
    if now ~= t.doing then E.seen(t.id, 'status ' .. now) end
    t.doing = now
    local q = t.move
    if not q then return d end
    if now ~= 0 then if now ~= 1 or q.waits then t.move = nil end return d end
    if #original < 0x34 or os.clock() >= q.till or not E.opt('finish') or not st.on or not E.trust_look(t) then return d end
    q.waits = true
    return d:sub(1, 0x1F) .. '\1' .. d:sub(0x21)
end
function E.trust_moves(now, all)
    for id, t in pairs(E.trusts) do
        local q = t.move
        if q and (all or now >= q.till or q.waits) then
            local w = windower.ffxi.get_mob_by_index(t.index)
            local here = w and w.id == id
            if all or now >= q.till or not here or not st.on or not E.trust_look(t) or q.x and w.x and (w.x - q.x) ^ 2 + (w.y - q.y) ^ 2 > 0.5 then
                t.move = nil
                local s = E.npc[id] and E.npc[id].said
                if q.waits then E.show_kept(id) end
                if q.waits and here and s and #s >= 0x34 then trust_says(t, s, s:byte(0x20)) end
            end
        end
    end
end
function E.trust_show(t) E.npc_show(t, E.trust_wears(t), E.npc[t.id] or {}) end
function E.npc_show(t, l, q)                     -- tells the game how they look again, and nothing else about them
    local n = E.beast(l)
    t.shown = l
    if not l and not q.real and not t.real then windower.packets.inject_outgoing(0x016, '\22\4\0\0' .. two(t.index) .. '\0\0') return end
    local s = q.said and #q.said >= 0x34 and q.said or '\14\0\0\0' .. two(t.id % 65536) .. two(math.floor(t.id / 65536)) .. two(t.index) .. ('\0'):rep(0x32)
    s = s:sub(3, 0x0A) .. '\16' .. s:sub(0x0C, 0x28) .. string.char(s:byte(0x29) - s:byte(0x29) % 8 + s:byte(0x29) % 4) .. s:sub(0x2A, TRUST_AT - 1)
    if l and not n then s = s .. two(1) .. E.trust_body(l)
    else s = s .. (n and two(0) .. two(n) .. ('\0'):rep(8) or q.real or two(0) .. two(t.real) .. ('\0'):rep(8)) end
    windower.packets.inject_incoming(0x00E, '\14' .. string.char((#s + 2) / 2) .. s)
end
-- Every NPC: the townspeople, guards and shopkeepers. Not the things (doors, crystals, the ???), and not what you fight
E.folk = {}                                      -- id -> {id, index, said, real, kind, model, shown}
local BEASTS = {Goblin = 1, Moblin = 1, Bugbear = 1, Orc = 1, Orcish = 1, Quadav = 1, Yagudo = 1, Antican = 1, Sahagin = 1, Tonberry = 1, Gigas = 1, Mamool = 1, Lamia = 1, Merrow = 1, Troll = 1, Qiqirn = 1, Poroggo = 1, Velkk = 1, Demon = 1, Imp = 1}
function E.folk_crowd() for _, q in ipairs(E.CROWD) do if q.npc and st.on and (st.looks[q[1]] or st.each[q[1]]) then return true end end return false end
-- (0.70.80) one NPC by its name: '#Name' (//dup <t> bomb, //dup Star Sybil bomb). Everyone of that name looks so
function E.folk_one() if st.on then for k in pairs(st.looks) do if k:sub(1, 1) == '#' then return true end end end return false end
function E.folk_any() return E.folk_crowd() or E.folk_one() end
function E.folk_sort(q, w)                       -- which of them it is; nil: a thing, or one to leave alone
    if q.real == nil or (w.name or '') == '' then return nil end
    if q.index >= 0x700 then return w.spawn_type == 14 and '*trust' or '*pet' end
    if w.spawn_type ~= 2 then return nil end
    if not q.model then return '*towns' end
    local name = E.monsters().by[q.model] or ''
    if name:find('Moogle') or w.name:find('Moogle') and q.model > 0 then return '*moogle' end
    if q.model == 0 or not (' ' .. E.what(q.model) .. ' '):find(' wlk ', 1, true) then return nil end
    return BEASTS[name:match('^%a+') or ''] and '*beastmen' or '*towns'
end
function E.folk_wears(q)
    local own = st.on and q.npc and q.real ~= nil and q.name and st.looks['#' .. q.name] or nil
    if not st.on or not q.sort and not own or E.went[q.id] or E.talking and E.talking[1] == q.id then return nil end
    if q.index >= 0x700 and os.clock() - q.at < 1.5 then return nil end      -- (first it has to be clear that it isn't yours)
    local k = not own and (E.has(q.sort) and q.sort or q.index < 0x400 and E.has('*npc') and '*npc')
    local l = own or k and E.given(k, q.name or '') or nil
    local n = E.beast(l)
    if n and (E.banned(n) or not E.what(n):find('^[me]')) then return nil end
    if l and not q.shown then                    -- (in the middle of a scene nobody changes)
        local p = windower.ffxi.get_player()
        if p and p.status == 4 then return nil end
    end
    return l
end
function E.folk_chunk(original, d, id, index, flags)
    if index >= 0x400 and index < 0x700 then return d end
    if bit.band(flags, 0x20) ~= 0 then E.folk[id] = nil; return d end
    local kind = #original >= 0x34 and original:byte(TRUST_AT) % 8
    if not kind or kind >= 2 and kind <= 4 then return d end
    local q = E.folk[id] or {id = id, index = index, at = os.clock()}
    E.folk[id] = q
    if bit.band(flags, 4) ~= 0 then q.said = original end
    local gear = kind == 1 or kind == 7
    local named = bit.band(flags, gear and 0x48 or 8) ~= 0
    if not gear then q.real, q.model = original:sub(TRUST_AT, TRUST_AT + 3) .. ('\0'):rep(8), u16(original, TRUST_AT + 2)
    elseif bit.band(flags, 0x10) ~= 0 and #original >= TRUST_AT + 19 then q.real, q.model = original:sub(TRUST_AT, TRUST_AT + 19), nil end
    local l = E.folk_wears(q)
    if not l then                                -- (0.81.3: it still looks changed. A message about where it walks doesn't put it right: folk_tick does)
        if q.shown then E.folk_on, E.folk_at = true, 0 end
        return d
    end
    local n = E.beast(l)
    if n and (not gear or not named) then
        q.shown = l
        return d:sub(1, TRUST_AT - 1) .. two(0) .. two(n) .. d:sub(TRUST_AT + 4)
    end
    if named or q.shown ~= l then q.shown = nil; E.folk_at = 0; return d end
    return d:sub(1, 0x0A) .. string.char(flags - bit.band(flags, 0x10)) .. d:sub(0x0C, TRUST_AT - 1) .. two(1) .. d:sub(TRUST_AT + 2)
end
function E.folk_tick(now)
    if now < (E.folk_at or 0) then return end
    E.folk_at = now + 0.1
    local p, k = windower.ffxi.get_player(), E.talking
    if k and now > k[2] and (not p or p.status ~= 4) then E.talking = nil end
    local on, n = E.folk_any(), 0
    if not on and not E.folk_on then return end
    E.folk_on = on
    local left = false                           -- (0.81.3: somebody who can't be put right just now: later, not never)
    for id, q in pairs(E.folk) do
        if E.trusts[id] then                     -- (yours after all)
            if q.shown then E.trusts[id].shown = E.trusts[id].shown or q.shown end
            E.folk[id] = nil
        elseif on or q.shown then
            local w = windower.ffxi.get_mob_by_index(q.index)
            if w and w.id == id and w.valid_target ~= false then
                q.sort, q.name, q.npc, q.foe = E.folk_sort(q, w), w.name, w.spawn_type == 2 or w.spawn_type == 16, w.spawn_type == 16
                local l = E.folk_wears(q)
                if l ~= q.shown then
                    q.shown = l
                    E.npc_show(q, l, q); n = n + 1
                    if n >= 3 then E.folk_on = E.folk_on or true; return end      -- (a few at a time: a whole town at once would be felt)
                end
            elseif not on then if w and w.id == id then left = true else q.shown = nil end      -- (gone altogether: the game makes it anew)
            end
        end
    end
    if left then E.folk_on = true end
    if not on or not E.folk_crowd() then return end      -- (one NPC by name is asked about when it's given its look)
    for _ = 1, 48 do                             -- those who stood here before the addon was loaded: the server is asked about them, one at a time
        E.folk_i = (E.folk_i or 0) % 0x5FF + 1
        local w = windower.ffxi.get_mob_by_index(E.folk_i < 0x400 and E.folk_i or E.folk_i + 0x300)
        if w and w.id and (w.spawn_type == 2 or w.spawn_type == 14) and not E.trusts[w.id] and w.valid_target ~= false and (w.name or '') ~= '' and not E.folk[w.id] and not E.folk_asked[w.id] then
            E.folk_asked[w.id] = true
            windower.packets.inject_outgoing(0x016, '\22\4\0\0' .. two(w.index) .. '\0\0')
            return
        end
    end
end
function E.folk_back() for _, q in pairs(E.folk) do if q.shown then q.shown = nil; E.npc_show(q, nil, q) end end end
-- in gear: a weapon skill of players, one for the weapon they hold (numbers of animations, from LandSandBoat's table)
local SKILLS = {{16, 30}, {31, 45}, {1, 15}, {106, 119}, {46, 59}, {91, 104}, {61, 74}, {121, 134}, {151, 164}, {166, 179}, {76, 90}, {136, 150}}
function E.trust_skills(l) local q = SKILLS[E.parts(l)[8]] or SKILLS[E.kind_of('main', E.parts(l)[9])] or SKILLS[1]; return q[1], q[2] end
function E.trust_skill(l) return math.random(E.trust_skills(l)) end
function E.my_skills()                           -- of the weapon you're seen with
    local l, w = st.on and st.looks[me], E.worn[me] or from_memory(mob_of(me))
    if l and not E.beast(l) and (E.parts(l)[9] or 0) > 0 then return E.trust_skills(l) end
    local q = SKILLS[w and #w >= 16 and E.kind_of('main', u16(w, 13) % 0x1000) or 1] or SKILLS[1]
    return q[1], q[2]
end
-- The avatars and spirits by name, so one can get a look before it's called
E.PETS = {}
for n in ('Carbuncle Fenrir Ifrit Titan Leviathan Garuda Shiva Ramuh Diabolos Odin Alexander Atomos Siren CaitSith Luopan FireSpirit IceSpirit '
    .. 'AirSpirit EarthSpirit ThunderSpirit WaterSpirit LightSpirit DarkSpirit'):gmatch('%a+') do E.PETS[n:lower()] = n:gsub('(%l)(%u)', '%1 %2') end
function E.title(who)                            -- what to call them
    if E.crowd_of[who] then return E.crowd_of[who][2] end
    if who == '@' then return 'Your trusts' elseif who == '@~' then return 'Your pets' end
    local k = who:match('^@~(.+)')
    if not k then return (who:gsub('^[@#]', '')) end
    for _, t in pairs(E.trusts) do if t.who == who then return t.name end end
    return E.PETS[k] or k:sub(1, 1):upper() .. k:sub(2)
end
function E.pet_named(words, exact)               -- '@~name' of a pet that's here, or of an avatar
    local k, best = E.squash(words), nil
    if #k == 0 then return nil end
    for _, t in pairs(E.trusts) do
        local n = t.pet and t.who:sub(3)
        if n == k then return t.who elseif n and not exact and #k >= 3 and n:find(k, 1, true) == 1 then best = t.who end
    end
    return best or E.PETS[k] and '@~' .. k or nil
end
-- A pet should be the monster from its first moment, so the game plays how that one appears. But whose it is, is only known a bit later.
-- So when one of you has just cast or used something and somebody with the name of a pet turns up, it's taken for yours. If it isn't (a
-- summoner next to you, at the same time), it gets its own look back after a moment
E.ours = {}
E.CALLS = {['Call Beast'] = true, ['Bestial Loyalty'] = true, ['Call Wyvern'] = true, ['Activate'] = true, ['Deus Ex Automata'] = true}
function E.may_call(d)
    if #d < 28 then return end
    local kind = bits(d, 82, 4)
    if kind == 6 and E.farewell(bits(d, 86, 16)) then return end      -- (letting one go calls nobody: until 0.46.2 that undid what was ready for it)
    -- (only what can bring a pet or a trust: summoning and calling a trust as they begin and end, and the abilities that call one.
    -- Until 0.68.1 every spell and ability got the arrival ready, and the lights a trust arrives in showed on you at a Cure or a Sentinel)
    if kind == 8 then
        local how = bits(d, 86, 32)
        if how ~= four('casm') and how ~= four('cafa') then return end
    elseif kind == 4 then
        if not E.staged and os.clock() > (E.call_until or 0) then return end
    elseif kind == 6 then
        if not E.call_ids then
            E.call_ids = {}
            local ok, res = pcall(require, 'resources')
            for i, q in pairs(ok and res.job_abilities or {}) do if type(q) == 'table' and E.CALLS[q.en or q.english or ''] then E.call_ids[i] = true end end
        end
        if not E.call_ids[bits(d, 86, 16)] then return end
    end
    if st.on and (kind == 8 or kind == 4 or kind == 6) and E.ours[bits(d, 40, 32)] then
        if kind == 8 or os.clock() > (E.call_until or 0) then E.call_from = os.clock() end
        E.call_until = math.max(E.call_until or 0, os.clock() + (kind == 8 and 12 or 4))
        E.caller = bits(d, 40, 32)
        E.stage(true)
    end
end
function E.roll(key, pet)                        -- everyone new gets a random look
    local dice = pet and st.pdice or st.dice
    if dice == '' or st.looks[key] then return end
    st.looks[key] = E.random_monster(); S.later()
    if dice == 'all' then st.small[key] = E.random_size() end
end
function E.first_sight(d, id, index, flags)
    local now = os.clock()
    if not st.on or now > (E.call_until or 0) or #d < TRUST_AT + 5 or bit.band(flags, 8) == 0 or d:byte(TRUST_AT) % 8 == 1 then return nil end
    local name = d:match('^[%w \'%-]+', TRUST_AT + 4) or ''
    local k = E.squash(name)
    if k == '' or not (E.PETS[k] or st.known[k]) then return nil end
    E.roll('@~' .. k, true)
    local t = {id = id, index = index, name = name, who = '@~' .. k, real = u16(d, TRUST_AT + 2), pet = true, trial = now + 3}
    E.trusts[id] = t
    E.name_tick(now, true)
    E.arrives(t, now)
    return t
end
-- Many have a way of their own to appear and to leave. Some are scenes of the game (files): these by name, if the body has the bones they
-- were made for. And some are movements in the monster's own file: one that begins under the ground or up in the air and ends where it
-- stands is how it comes, the other way round is how it goes
E.OWN_SCENES = {{'ark angel', 50310, 50286}, {'ajido', 50322, 50321}, {"eald'narche", 50337, 50336}, {'gessho', 50949, 50948},
    {'alexander', 3423, 3424}, {'razfahd', 3423, 3424}, {'atomos', 3427, 3428, 38}, {'cait', 3425, 3426, 96}, {'siren', 3420, 3429, 103}}
E.HOLDS = {[3424] = true, [3426] = true, [3428] = true, [3429] = true}      -- (scenes that keep the body until they're over)
E.LANDS = {656, 1139}                            -- Touchdown of the wyrms and of Bahamut: shown as the move it is
E.OWN_MOVES = {[2367] = {'sp0', 'sp1'}}      -- Shinryu dives through the ground and loops
E.ways = {}
local function float(s, at)
    local a, b, c, e = s:byte(at, at + 3)
    if not e then return 0 end
    local x, m = e % 128 * 2 + math.floor(c / 128), (c % 128 * 65536 + b * 256 + a) / 8388608
    local v = x == 0 and 0 or (1 + m) * 2 ^ (x - 127)
    return e >= 128 and -v or v
end
function E.movements(n)                          -- name -> {frames, speed, bones, how high the body is in the first and the last frame (down is +)}
    local l = {}
    pcall(function()
        local path = E.file_of(n)
        local f = path and io.open(path, 'rb')
        if not f then return end
        local at = 0
        for _ = 1, 5000 do
            f:seek('set', at)
            local h = f:read(8)
            if not h or #h < 8 then break end
            local w = u32(h, 5)
            local long = math.floor(w / 128) % 524288 * 16
            if long < 16 then break end
            if w % 128 == 0x2b then
                f:seek('set', at + 16)
                local d = f:read(10 + 84 * 3) or ''
                if #d == 10 + 84 * 3 then
                    local bones, frames = u16(d, 3), u16(d, 5)
                    local function high(i)
                        local y = 0
                        for k = 0, 2 do
                            local key = u32(d, 11 + k * 84 + 40)
                            if key > 0 and key < 2 ^ 24 then
                                f:seek('set', at + 16 + 10 + (key + i) * 4)
                                y = y + float(f:read(4) or '', 1)
                            else y = y + float(d, 11 + k * 84 + 52) end
                        end
                        return y
                    end
                    l[h:sub(1, 4)] = {frames, float(d, 7), bones, high(0), high(math.max(0, frames - 1))}
                end
            end
            at = at + long
        end
        f:close()
    end)
    return l
end
function E.way(n)                                -- {come = {file, act, move, ticks, bare, jump}, go = the same}
    if E.ways[n] then return E.ways[n] end
    local w = {come = {}, go = {}}
    E.ways[n] = w
    local name, l, bones = E.name_of('m' .. n):lower(), E.movements(n), 0
    for _, q in pairs(l) do bones = math.max(bones, q[3]) end
    local function moves(k)                      -- 'sp0' -> as the game wants it, and how long it lasts
        local q = l[k .. '0'] or l[k .. '1']
        if q then return {move = k .. '?', ticks = math.floor(math.min(320, (q[1] - 1) / math.max(0.1, q[2]) * 2) + 0.5)} end
    end
    local idle = l.idl0 or l.idl1 or l.btl0
    local rest = idle and idle[4] or 0
    for k, q in pairs(l) do
        local kind = k:sub(1, 3)
        if q[1] > 8 and not kind:find('^at') and not kind:find('^d') and kind ~= 'cor' and kind ~= 'idl' and kind ~= 'btl' then
            local a, b = q[4] - rest, q[5] - rest
            if math.abs(a) > 1.5 and math.abs(b) < 0.6 and not w.come.move then w.come = moves(kind) or {}; w.come.bare = a < 0
            elseif math.abs(b) > 1.5 and math.abs(a) < 0.6 and not w.go.move then w.go = moves(kind) or {}; w.go.bare = b < 0 end
        end
    end
    local m = E.dll()
    local zoo, can = E.monsters(), {}
    for _, a in ipairs(zoo.moves and zoo.move_of and zoo.moves[zoo.move_of[E.kin(n)]] or {}) do can[a] = true end
    for _, q in ipairs({'wyrm', 'fafnir', 'nidhogg', 'tiamat', 'jormungand', 'vrtra', 'ouryu', 'cynoprosopi'}) do if name:find(q, 1, true) then can[656] = true end end
    for _, a in ipairs(E.LANDS) do if can[a] and m and m.fits(tostring(n), tostring(a)) == '2' then w.come = {act = a, bare = true} end end
    if name:find('^phoenix') then w.come = {act = 2564, bare = true} end      -- Rise From Ashes
    for _, q in ipairs(E.OWN_SCENES) do
        if name:find(q[1], 1, true) and (not q[4] or q[4] == bones) then
            if q[2] then w.come = {file = q[2]} end
            if q[3] then w.go = {file = q[3], bare = true} end
        end
    end
    local own = E.OWN_MOVES[n]
    if own and own[1] then w.come = moves(own[1]) or w.come end
    if own and own[2] then w.go = moves(own[2]) or w.go end
    if E.F.FLOATS[n] then                        -- (on foot: he unfolds, as in his scene, and folds up again when he goes)
        w.come, w.go = l.od00 and {move = 'od0?', ticks = 320} or {}, l.ded0 and {move = 'ded?', ticks = 140} or {}
    elseif name:find('^odin') and bones == 119 then  -- he leaps out of it on Sleipnir, as in the cutscenes, and Sleipnir rears when they go, as the avatar's does
        w.come = {jump = true}
        if l.ded0 then w.go = {move = 'ded?', ticks = 170} end
    end
    return w
end
E.JUMP = 56758 - 2800
-- How it arrives. The game has a scene for each avatar; the number is its animation as a spell. Those with a second number (how long)
-- also move the avatar's own body, which would twist another one: meanwhile that one is told to take its own casting pose
E.SCENES = {portal = {53956}, rift = {627}, shadow = {618}, beast = {616}, odin = {621, 4.6}, alexander = {623, 4.4}, carbuncle = {600, 3.6}, fenrir = {601, 3.6}, ifrit = {602, 4.2},
    titan = {603, 3.6}, leviathan = {604, 3}, garuda = {605, 3}, shiva = {606, 3.2}, ramuh = {607, 4}, siren = {620, 3}, cait = {625, 5}}
function E.arrival()                             -- name, scene
    if not E.opt('entrance') then return 'off' end
    local k = st.comes
    if k == 'own' then k = 'portal' end           -- (everybody has the portal at least, see E.arrives)
    if k == 'random' then k = ({'portal', 'rift', 'shadow'})[math.random(3)] end
    return k, E.SCENES[k]
end
function E.stage(on, which)                             -- the game plays it by itself, at the right moment
    if not on then
        if E.staged then E.staged = nil; local m = E.cast_dll(); if m and m.arrive then m.arrive(0) end end
        return
    end
    if E.staged then return end
    E.part_over()
    local k, s = E.arrival()
    if which then s = which end
    if not s then return end
    local m = E.cast_dll()
    if m and m.jump then m.jump(0) end
    local got, why
    if m and m.arrive then got, why = m.arrive(s[1]) else why = 'libs/_DressCast15.dll could not be loaded' end
    E.staged = {k, s, got ~= nil}
    if not got and not E.stage_said then E.stage_said = true; E.legs_note('arrival: ' .. tostring(why)) end
end
E.portal = E.SCENES.portal                       -- the one in the ground from Odin's cutscenes. The body rises out of it when it has opened
function E.play_scene(t, s, now)                 -- for one that's there already
    if s == E.portal then
        if not E.staged then E.call_until = math.max(E.call_until or 0, now + 1.5); E.stage(true, s) end
        if E.staged and E.staged[2] == s and E.staged[3] then
            E.arrives(t, now, true)
            return part(t.id, 'spop')
        end
        s = E.SCENES.rift
    end
    E.P.act(t.id, 4, 298, 0, s[1])
    if s[2] then t.hold = {now + 0.7, now + 1.2, over = now + s[2]} end
end
-- Bahamut roars when he has come: he spreads his wings as in the cutscenes (his body has that as 'shot'), with the voice of Absolute
-- Terror (picked by ear), or the one that was chosen (//dup pet x sound n). Without a .wav of it, a move of his does, as the game can play that one
function E.roars(n)
    if n and E.name_of('m' .. n):lower():find('^bahamut') and E.routines(n).shot then return true end
end
function E.roar(t, now)
    local w, n = windower.ffxi.get_mob_by_index(t.index), E.trust_look(t)
    if not w or w.id ~= t.id or (w.status or 0) ~= 0 or not n then return end
    local v = E.sound_of(E.trust_wears(t) or t.who)
    if v and E.wav(v) then part(t.id, 'shot'); t.voice = now + 0.2      -- (its own breath first, the roar a second later, as he opens his wings)
    elseif v then local m = E.dll(); if m and m.fits(tostring(n), '1143') == '2' then E.P.act(t.id, 11, 1, 2, 1143) end end
end
function E.arrives(t, now, again)                       -- just called
    if E.leaving[t.id] then E.leaving[t.id], E.sized['@' .. t.id] = nil, nil end
    local q = E.staged
    t.pop, t.pop_at = nil, nil
    local n = E.trust_look(t)
    local own = not again and n and E.routines(n).spop         -- (the body of an avatar you can summon: the game plays its own scene, sound and all)
    if not E.roars(n) then E.call_sound(t, own or st.comes == 'own' and n and (E.way(n).come.file or E.way(n).come.act) or q and q[2]) end
    t.roar = E.opt('voice') and E.roars(n) and now + 4 or nil      -- (after his landing it's later, see entrance)
    if own then return end
    if q and q[3] then t.show = q[2] == E.portal and {now + 1.6, now + 3, now + 7} or {now + 7} end
    if not E.trust_look(t) then return end
    if not q then
        if E.arrival() == 'grow' then t.pop, t.pop_at = true, now + 1.2 end
    elseif not q[3] then t.scene = now + 0.5
    elseif q[2] == E.portal then
        local w, m = st.comes == 'own' and E.way(E.trust_look(t)).come or {}, E.cast_dll()
        if w.file then                           -- a scene of its own, instead
            m.arrive(w.file - 2800)
            t.show = {now + 0.3, now + 0.9, now + 2, now + 7}
        else
            q.args = {1, w.bare and 0 or 1, w.move or '', w.ticks or 0, w.jump and E.JUMP or 0, w.jump and 1 or 0}
            m.trim(unpack(q.args))
            t.jump, t.act = w.jump, w.act and {w.act} or nil
            if w.act then t.show = {now + 2, now + 7} elseif not w.move and not w.jump then t.rise = true end
        end
    elseif q[2][2] then t.hold = {now + 0.7, now + 1.2, over = now + q[2][2]} end
end
-- Let go (Release, Dismiss, Leave): the portal opens under it and swallows it. The game plays 'sdep' on a pet that leaves, and a monster
-- has none, so as with the arrival it gets the one for all, with another scene. It has to be ready before the server lets the pet go
E.FAREWELL = {Release = true, Dismiss = true, Leave = true}
E.leaving = {}
function E.farewell(no)                          -- the number of an ability: is it one of those?
    if not E.leave_ids then
        E.leave_ids = {}
        local ok, res = pcall(require, 'resources')
        for i, q in pairs(ok and res.job_abilities or {}) do if type(q) == 'table' and E.FAREWELL[q.en or q.english or ''] then E.leave_ids[i] = true end end
    end
    return E.leave_ids[no]
end
function E.part_over()
    if not E.parting then return end
    E.parting = nil
    local m = E.cast_dll()
    if m and m.arrive then m.arrive(0, 2) end
end
E.went = {}                                      -- pets that aren't anybody's any more, for a moment
-- It leaves: whichever message says so first. The game plays its leaving right after that one, and the server only takes it away seconds later
E.heard = {}                                     -- pet -> what was said about it lately, to see what makes it leave
function E.hear(id, what)
    local l = E.heard[id] or {}
    E.heard[id] = l
    if #l >= 14 then table.remove(l, 1) end
    l[#l + 1] = {os.clock(), what}
end
function E.recent(id)                              -- as text
    local l, now = {}, os.clock()
    for _, q in ipairs(E.heard[id] or {}) do if now - q[1] < 8 then l[#l + 1] = ('%.2f %s'):format(q[1] - now, q[2]) end end
    return table.concat(l, '  ')
end
function E.lets_go(owner, how)                   -- one of you lets a pet go, says the server
    local o = windower.ffxi.get_mob_by_id(owner)
    local mine, some
    for _, t in pairs(E.trusts) do if t.pet and not t.trial and not t.left then some = some or t; if o and o.pet_index == t.index then mine = t end end end
    if not mine and not some then for _, t in pairs(E.went) do if os.clock() - t.gone_at < 2 and not t.left then some = t end end end
    if mine or some then E.goes(mine or some, how) end
end
function E.pet_acts(d)                           -- what one of you did while a pet is there
    if #d < 28 then return end
    local who, kind = bits(d, 40, 32), bits(d, 82, 4)
    if not E.ours[who] or kind == 1 then return end
    for _, t in pairs(E.trusts) do if t.pet then E.hear(t.id, ('28:%d arg %d'):format(kind, bits(d, 86, 32))) end end
    if (kind == 6 or kind == 14 or kind == 15) and E.farewell(bits(d, 86, 16)) then E.lets_go(who, 'ability') end
end
-- What the server says about a pet that was let go: half a second later that it's leaving (state 3), which is when the game plays its leaving;
-- now and then something else; and five seconds later that it's gone. All of it with the body it really has, and the game would make that
-- body at once, the portal gone with the old one. So the first one is told with the body it's seen with, what's between isn't told, and
-- that it's gone is told when the portal has closed. (The next pet has another id)
E.EXIT = 7.5                                     -- seconds from the beginning of its leaving
E.late = {}
function E.still_leaving(d)                      -- true: not told; a text: told like this
    local id, flags, now = u32(d, 5), d:byte(0x0B), os.clock()
    local t = E.trusts[id] or E.went[id]
    if not t or not t.left or not t.kept or now - t.left > 9 then return false end
    local state, gone = d:byte(0x20) or 0, bit.band(flags, 0x20) ~= 0
    local function hear(what) E.hear(id, ('0E:%02x state %d life %d %s'):format(flags, state, d:byte(0x1F) or 0, what)) end
    if gone then
        if not t.began then return false end     -- (it never said that it's leaving: the game does it now)
        hear('told later')
        E.legs_note(('%s  %s is gone, %.1f s later  |  %s'):format(os.date('%H:%M:%S'), t.name, now - t.left, E.recent(id)))
        E.late[#E.late + 1] = {t.began + (t.exit or E.EXIT), d}
        E.npc[id], E.heard[id], E.went[id] = nil, nil, nil
        t.shown = nil
        return true
    end
    local n = E.trust_look(t)
    if not t.began and bit.band(flags, 4) ~= 0 and (state == 2 or state == 3) and n and #d >= TRUST_AT + 3 then
        t.began = now
        if E.parting and E.parting.sinks then E.leaving[id] = {index = t.index, gone = now} end
        hear('told with its look')
        return d:sub(1, TRUST_AT - 1) .. two(0) .. two(n) .. d:sub(TRUST_AT + 4)
    end
    hear('not told')
    return true
end
function E.late_tick(now, all)
    for i = #E.late, 1, -1 do
        if all or now >= E.late[i][1] then windower.packets.inject_incoming(0x00E, table.remove(E.late, i)[2]) end
    end
end
function E.goes(t, how)
    if t.left then                               -- (it's on its way already; somebody else may be coming by now)
        if how == 'gone' then E.legs_note(('%s  %s is gone, %.1f s later  |  %s'):format(os.date('%H:%M:%S'), t.name, os.clock() - t.left, E.recent(t.id))) end
        return
    end
    if not E.trust_look(t) then return end
    t.left = os.clock()
    E.legs_note('   said by: ' .. how .. '  |  ' .. E.recent(t.id))
    local now, asked = os.clock(), E.parting ~= nil
    if not asked then E.frees(nil, t) end
    local q = E.parting
    if q and not q.ready then
        q.asked, q.quiet = true, now
        local got, why = E.cast_dll().trim(unpack(q.args))
        q.ready = got and true or nil
        if not got and why ~= 'not loaded' then E.part_over() end
        E.legs_note(('%s  %s left: %s, portal %s'):format(os.date('%H:%M:%S'), t.name, asked and 'it was known before' or 'not known before', got or why))
    else E.legs_note(('%s  %s left: %s, %s'):format(os.date('%H:%M:%S'), t.name, asked and 'it was known before' or 'not known before', q and (q.move and (q.move > 0 and 'with its move ' .. q.move or 'the usual way') or 'portal ready') or 'its own way')) end
    if q then q.leaver, q.till, t.kept, t.exit = t.id, now + 8, true, q.exit end
    if q and t.gone_at and not asked then E.swallowed(t, now) end
end
function E.swallowed(t, now)
    if E.parting.move then return end            -- (those have their own sound)
    if E.parting.sinks and not t.began then E.leaving[t.id] = {index = t.index, gone = now + 1} end      -- (its leaving hasn't begun yet, see still_leaving)
    if not (windower.has_focus and windower.has_focus() == false) and E.opt('voice') then local f = E.wav(32002); if f then windower.play_sound(f) end end
end
-- The others leave with a move of their own, one that's about themselves if they have it, and fade while it goes on. The game's files for
-- those are numbered like this. Only Odin (and who has been given it) goes through the portal
E.LAST_WORDS = {'self%-destruct', 'self destruct', 'warp', 'vanish', 'escape', 'teleport', 'roar', 'howl', 'scream', 'shriek', ' cry', 'wail'}
function E.move_file(a) return a < 1 and nil or a < 512 and 3900 + a or a < 1511 and 49647 + a or a < 1536 and nil or a < 2047 and 59193 + a or a >= 2048 and 84743 + a or nil end
function E.exit_move(n)
    E.exits = E.exits or {}
    if E.exits[n] ~= nil then return E.exits[n] or nil end
    local l, names, found = E.fitting(n) or {}, E.monsters().names or {}, nil
    E.move_kind(0)
    if E.name_of('m' .. n):lower():find('^bahamut') then for _, a in ipairs(l) do if a == 1144 then found = a end end end      -- Call of the Wyrmking
    for _, p in ipairs(E.LAST_WORDS) do for _, a in ipairs(l) do if not found and (names[a] or ''):lower():find(p) then found = a end end end
    for _, k in ipairs({'buff', 'heal', 'magic'}) do for _, a in ipairs(l) do if not found and (E.kinds[k] or {})[a] then found = a end end end
    if found and not E.move_file(found) then found = nil end
    E.exits[n] = found or false
    return found
end
function E.frees(id, this)                       -- one of you is about to let a pet go
    if not st.on or st.leaves == 'off' or not E.opt('entrance') then return end
    local some, o = nil, id and windower.ffxi.get_mob_by_id(id)
    for _, t in pairs(E.trusts) do if t.pet and E.trust_look(t) and (not some or o and o.pet_index == t.index) then some = t end end
    some = this or some
    if not some then return end
    local n = E.trust_look(some)
    if E.routines(n).sdep then return end        -- (it knows how to leave)
    local w = st.leaves == 'own' and E.way(n).go or {}
    if E.parting then E.parting.till = os.clock() + 6; return end
    local m = E.cast_dll()
    if not m or not m.trim then return end
    E.stage(false)
    if st.leaves == 'own' and not next(w) then
        local a = E.exit_move(n)
        local fade = a and math.floor(math.min(200, math.max(70, lasts(n, a) * 33)))      -- (a bit after its middle, in 1/60 s)
        if a and m.arrive(E.move_file(a) - 2800, 2, fade) then
            E.parting = {till = os.clock() + 8, id = id, ready = true, alone = true, move = a, exit = (fade + 60) / 60 + 1, args = {}}
        else
            m.arrive(0, 2)
            E.parting = {till = os.clock() + 8, id = id, ready = true, alone = true, move = 0, exit = 2.6, args = {}}      -- (the usual way, with its look)
        end
        return
    end
    local alone = w.file and E.HOLDS[w.file]
    if m.arrive(alone and w.file - 2800 or E.portal[1], 2) then
        E.parting = {till = os.clock() + 6, id = id, ready = alone, alone = alone, sinks = not w.file and not w.bare and true or nil, args = {2, w.bare and 0 or 1, w.move or '', w.ticks or 0, w.file and w.file - 2800 or 0}}
    end
end
function E.part_tick(now)
    if E.late[1] then E.late_tick(now) end
    local q = E.parting
    if q then
        if now > q.till or not st.on then E.part_over()
        elseif not q.ready then
            local m, got, why = E.cast_dll()
            if q.asked and now < (q.quiet or now + 1) then
                if not q.quiet then got, why = m.trim(3); if got then q.quiet = now + 0.2; m.arrive(0) end
                else why = 'not loaded' end
                if got then got, why = nil, 'not loaded' end
            else got, why = m.trim(unpack(q.args)) end
            if got then q.ready = true
            elseif why ~= 'not loaded' then E.part_over(); E.legs_note('portal: ' .. tostring(why))
            elseif not q.asked then                    -- (the game loads it for the one who asked, as if something came; which shows nothing)
                q.asked = true
                if q.id and m.arrive(E.portal[1]) then part(q.id, 'spop') end
            end
        elseif not q.alone then                        -- the game may have thrown that file away and read it again: then it's put right again
            local m = E.cast_dll()
            local got, why = m.trim(0)
            if not got and why == 'not yet' then
                got = m.trim(unpack(q.args))
                E.legs_note('   the portal was read again' .. (q.leaver and ', so it opens once more' or ''))
                if got and q.leaver then part(q.leaver, 'sdep') end
            end
        end
    end
    for id, t in pairs(E.leaving) do             -- it sinks
        local key = '@' .. id
        if now > t.gone + 7 then E.leaving[id], E.sized[key] = nil, nil
        elseif now > t.gone + 1.15 and not E.no_size then
            local m = E.mem()
            local z = m and not E.sized[key] and tonumber((m.look(t.index, id) or ''):match('^%S+'))
            if not t.told then t.told = true; E.hear(id, (z or E.sized[key]) and 'it sinks' or 'its body isn\'t found: it can\'t sink') end
            if z then E.sized[key] = {z, z} end
            if E.sized[key] then E.size_one(key, t.index, id, 0.02) end
        end
    end
end
-- A sound for who appears, remembered for that monster: a number of the game's own sounds, or a .wav in the sounds folder. The avatars have
-- theirs already. The game keeps its sounds in a format of its own, so the first time one is written as a .wav to data/sounds
E.VOICES = {odin = 32196, alexander = 32197, atomos = 32204, ['cait sith'] = 32202, carbuncle = 32073, fenrir = 8331, ifrit = 32001, titan = 32004,
    leviathan = 32086, garuda = 32119, shiva = 32066, ramuh = 32097, siren = 32119, bahamut = 32145, diabolos = 35100, zantetsuken = 32173, beast = 7088}
function E.sound_dll()
    if E.sounder == nil then
        local ok, m = pcall(function() package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'; return require('_DressSound') end)
        E.sounder = ok and type(m) == 'table' and m.wav and m or false
    end
    return E.sounder
end
function E.wav(v)                                -- the file to play | nil, why
    local n = tonumber(v)
    if not n then
        local f = windower.addon_path .. 'sounds/' .. v
        if windower.file_exists(f) then return f end
        return nil, 'there\'s no ' .. v .. ' in the sounds folder of DressUpPlus'
    end
    local f = DATA .. 'sounds/' .. n .. '.wav'
    if windower.file_exists(f) then return f end
    local m = E.sound_dll()
    if not m then return nil, 'libs/_DressSound.dll could not be loaded' end
    if not windower.dir_exists(DATA .. 'sounds') then windower.create_dir(DATA .. 'sounds') end
    local why
    for _, w in ipairs({'sound', 'sound2', 'sound3', 'sound4', 'sound5', 'sound6', 'sound9'}) do
        local from = ((windower.ffxi_path or ''):gsub('[/\\]+$', '')) .. ('/%s/win/se/se%03d/se%06d.spw'):format(w, math.floor(n / 1000), n)
        local new = f .. '.' .. me                -- (a file of its own until it's done: another window may want the same)
        local got, no = m.wav(from, new)
        if got then os.rename(new, f); os.remove(new); if windower.file_exists(f) then return f end return nil, 'it couldn\'t be written' end
        if why == nil or no ~= 'there\'s no such sound' then why = no end
    end
    return nil, why
end
function E.sound_of(look, own)                   -- what was chosen for it, or what the game has for it
    local v = look and st.sounds[look]
    if v ~= nil then return v ~= 'off' and v or nil end
    if own then return nil end
    local name = look and E.beast(look) and E.name_of(look):lower() or ''
    for k, n in pairs(E.VOICES) do if name:find(k, 1, true) == 1 then return n end end
end
function E.call_sound(t, scene)                  -- only in the window you're playing, or you'd hear it six times
    if not st.on or not E.opt('voice') or windower.has_focus and windower.has_focus() == false then return end
    local v = E.sound_of(E.trust_wears(t) or t.who, scene and scene ~= E.portal)      -- (an avatar's own scene has its sound in it)
    local f = v and E.wav(v)
    if f then windower.play_sound(f) end
end
-- (0.74) How you come and go yourself. A few of the game's own scenes and lights, or for who has one (Odin on foot) his entrance from the
-- story: played once the new body is there. Going back to yourself, it's played first and you change in the middle of it
E.PASS = {rift = {4, 627}, shadow = {4, 618}, beast = {4, 616}, cloud = {11, 463}, whirl = {11, 170}, flash = {11, 435}, sand = {11, 464}, shine = {11, 1696}}
E.PASS_NAMES = {'rift', 'shadow', 'beast', 'cloud', 'whirl', 'flash', 'sand', 'shine'}
function E.pass_pick(how, n)                     -- its name, what to play (kind, animation)
    if how == 'off' then return nil end
    if how == 'own' or how == 'random' then
        local a = n and E.fitting(n) and E.arrive_by[n]
        if a then return 'own', {11, a} end
        if how == 'own' then return nil end
        local k
        repeat k = E.PASS_NAMES[math.random(#E.PASS_NAMES)] until k ~= E.last_pass
        E.last_pass = k
        how = k
    end
    return how, E.PASS[how]
end
function E.pass(q) if q[1] == 4 then E.P.mine(4, 298, 0, q[2]) else E.P.mine(11, 1, 2, q[2]) end end
function E.calm() local p = windower.ffxi.get_player(); return p and p.status == 0 end
function E.departs(after)                        -- true: it's played now, and what was asked for is done a moment later
    if E.going or not st or not st.on or st.depart == 'off' or not beast_now(me) or not E.calm() then return false end
    local _, q = E.pass_pick(st.depart == 'own' and 'random' or st.depart)
    if not q then return false end
    E.pass(q)
    local mark = {}
    E.going = mark
    coroutine.schedule(function()
        if not st or E.going ~= mark then return end
        E.going = 'now'
        local ok, why = pcall(after)
        E.going = nil
        if not ok then msg('That didn\'t work: ' .. tostring(why)) end
    end, 0.9)
    return true
end
function E.arrive_tick(now)
    local q = E.coming
    local n = st.on and beast_now(me) or nil
    if E.was_beast == nil then E.was_beast = n or false end      -- (after a login or a reload you're there already)
    if n ~= (E.was_beast or nil) then
        E.was_beast = n or false
        E.coming, q = nil, nil
        if n and st.arrive ~= 'off' and E.calm() then
            local name, what = E.pass_pick(st.arrive, n)
            if what then E.coming = {n = n, name = name, what = what, at = now + 0.6, till = now + 8, tries = 0} end
        end
        return
    end
    if not q or now < q.at then return end
    local w = mob_of(me)
    if not w or not E.calm() or now > q.till and q.tries == 0 then E.coming = nil; return end
    if q.tries == 0 then                         -- (the body is loaded after the change: before that the game forgets what it's told)
        local m = E.mem()
        if m and m.ready and w.index and w.id and m.ready(w.index, w.id) == 'no' then q.at = now + 0.1; return end
        q.tries, q.at = 1, now + 1.2
        E.pass(q.what)
        if q.name ~= 'own' then E.coming = nil end
        return
    end
    -- his own: the first time, its file comes from the disk, and then the game can leave it out
    local m = E.cast_dll()
    local got, why
    if m and m.plays then got, why = m.plays(E.move_file(q.what[2])) else got = '1' end
    local on = got and ((tonumber(got:match('%d+$')) or 0) > 0 or (tonumber(got:match('^%d+')) or 0) > 0)
    E.legs_note(('%s  [entrance] %d: %s, try %d'):format(os.date('%H:%M:%S'), q.what[2], on and 'plays' or 'does not play (' .. tostring(got or why) .. ')', q.tries))
    if on or q.tries >= 3 then E.coming = nil else q.tries, q.at = q.tries + 1, now + 1.2; E.pass(q.what) end
end
function E.pass_cmd(cmd, how)
    local key = cmd == 'entrance' and 'arrive' or 'depart'
    local names = (key == 'arrive' and 'own | ' or '') .. 'random | ' .. table.concat(E.PASS_NAMES, ' | ') .. ' | off'
    if how == '' then
        local n = st.on and beast_now(me)
        local _, q = E.pass_pick(st[key] == 'off' and 'random' or st[key], n or nil)
        if n and q then E.pass(q) end
        return msg('//dup ' .. cmd .. ' ' .. names .. '     (now: ' .. st[key] .. ')')
    end
    if how == 'on' then how = 'random' end
    if how ~= 'off' and how ~= 'random' and not (how == 'own' and key == 'arrive') and not E.PASS[how] then return msg('I don\'t know that one. //dup ' .. cmd .. ' ' .. names) end
    st[key] = how; S.later()
    if key == 'arrive' then return msg(how == 'off' and 'You just change, without an entrance.' or how == 'own' and 'Only who has an entrance from the story makes one (Odin 2).' or how == 'random' and 'Another entrance each time you become a monster. Who has one from the story makes that one.' or 'You arrive like this now: ' .. how .. '.') end
    msg(how == 'off' and 'You just change back.' or how == 'random' and 'Another exit each time you become yourself again.' or 'You leave like this now: ' .. how .. '.')
end
-- Or it grows from tiny to its size, and shows one of its shorter moves (arrival grow)
-- Whether it really lands: the first time its body and the landing come from the disk, and the game can drop a move without a word then. So
-- it's looked at whether the game plays that file, and if not, it's told again (also when it stopped almost at once)
function E.landing(t, now)
    local l, m = t.land, E.cast_dll()
    local n, w = E.trust_look(t), windower.ffxi.get_mob_by_index(t.index)
    if not n or not m or not m.plays or not w or w.id ~= t.id or (w.status or 0) ~= 0 or t.left then t.land = nil return end
    local got, why = m.plays(E.move_file(l.act))
    local on = got and (tonumber(got:match('%d+$')) or 0) > 0 or l.on and got and (tonumber(got:match('^%d+')) or 0) > 0      -- (its beginning may be over before the rest)
    if on then
        if not l.on then l.on = now; E.legs_note(('   it lands (%s), %.2f s after it was told, try %d'):format(got, now - l.at, l.tries)) end
        if now - l.on > 1 then t.land = nil end
        return
    end
    -- not yet: the file may still be on its way. Once it's there it begins within a moment
    if got and not l.there then l.there = now end
    if l.on or l.there and now - l.there > 0.15 and now - l.at > 0.15 or now - l.at > 2 then
        E.legs_note(('   it %s (%s), try %d'):format(l.on and 'stopped' or 'does not land', tostring(got or why), l.tries))
        if l.tries >= 4 or now - l.first > 5 then t.land = nil return end
        l.at, l.on, l.there, l.tries = now, nil, nil, l.tries + 1
        part(t.id, 'deru'); E.P.act(t.id, 11, 1, 2, l.act)
        if t.roar then t.roar = now + 3.3 end
    end
end
-- A fighter like Shantotto II has lights of its own that belong to a fight ('efon' puts them on, 'efkl' out). On you the game leaves
-- them on all the time, so one that was taught by such a fighter is told: on when you draw your weapon, out when you put it away,
-- and out again after a new zone or a change of look (a few times: the body may still be loading)
E.lit = {}
function E.lights_tick(now)
    if not st or not st.on then return end
    local p, info = windower.ffxi.get_player(), windower.ffxi.get_info()
    local n = p and beast_now(me)
    if not n or E.kin(n) == n then E.lit = {}; return end
    local has = E.routines(E.kin(n))
    if not (has.efon and has.efkl) then return end
    local want, zone, q = p.status == 1, info and info.zone, E.lit
    if q.n ~= n or q.want ~= want or q.zone ~= zone then q.n, q.want, q.zone, q.left, q.at = n, want, zone, want and 1 or 4, now + (q.n == n and q.zone == zone and 0.1 or 1.5) end
    if q.left and q.left > 0 and now >= q.at then
        part(p.id, want and 'efon' or 'efkl')
        q.left, q.at = q.left - 1, now + 2
    end
end
function E.entrance(now)
    if E.staged and (not st.on or now > (E.call_until or 0) + 2) then E.stage(false) end
    if E.staged and E.staged[2] == E.portal and E.staged[3] and not E.staged.short then      -- (put right as soon as it's loaded)
        local m, q = E.cast_dll(), E.staged
        local got, why = m.trim(0)
        -- it was loaded for the one who casts: that one shows nothing (until 0.45.2 the portal could open under you, and then no pet came)
        if not got and why == 'not yet' and q.asked and not q.args and now < (q.quiet or now + 1) then
            if not q.quiet then got, why = m.trim(3); q.quiet = now + 0.4 end
            got = got or 'quiet'
        elseif not got and why == 'not yet' then got, why = m.trim(unpack(E.staged.args or {1, 1, '', 0, 0})) end
        if got == 'done' then
            for id, t in pairs(E.trusts) do if t.rise then part(id, 'spop') end end      -- (it was there before its portal)
        elseif not got and why ~= 'not loaded' then E.staged.short = true; E.legs_note('portal: ' .. tostring(why))
        elseif not got and not E.staged.asked and E.caller then      -- the game loads it when somebody needs it, which shows nothing yet
            E.staged.asked = true
            -- (a trust's body has an 'spop' of its own, the lights a trust arrives in: worn by you, it showed them at your first
            -- spell or ability. Such a body isn't asked; the portal is then loaded when the pet is there)
            local who = E.who[E.caller]
            local n = who and beast_now(who)
            local own = n and (E.routines(n).spop or E.routines(E.kin(n)).spop)
            if E.ours[E.caller] and not own then part(E.caller, 'spop') end
        end
    end
    for id, t in pairs(E.trusts) do
        if t.roar and now >= t.roar and not t.act then
            t.roar = nil
            E.roar(t, now)
        end
        if t.voice and now >= t.voice then t.voice = nil; E.call_sound(t) end
        if t.scene and now >= t.scene then t.scene = nil; if E.staged then E.play_scene(t, E.staged[2], now) end end
        if t.act then                            -- it lands: as soon as it's there
            local m, n = E.mem(), E.trust_look(t)
            local there = m and m.look(t.index, id) and true
            -- (until 0.48.2 it was told as soon as the game knew them. But the body is loaded after that, and the game forgets a move for one that isn't: no landing)
            if there and m.ready then local got = m.ready(t.index, id); there = got ~= 'no' end
            if not n or now > (t.act[2] or now) + 8 then
                if n then E.legs_note('the landing: its body didn\'t come') end
                t.act = nil
            elseif there then
                E.legs_note(('the landing: %.2f s after it was first looked for'):format(now - (t.act[2] or now)))
                part(id, 'deru'); E.P.act(id, 11, 1, 2, t.act[1])
                t.land = {act = t.act[1], at = now, first = now, tries = 1}; t.act = nil
                if t.roar then t.roar = now + 3.3 end      -- (he's down after 2.6 seconds)
            else t.act[2] = t.act[2] or now end
        end
        if t.land then E.landing(t, now) end
        if t.jump then                           -- Odin's leap: the game has asked for its file by now, and will once more when the portal is open
            local m = E.mem()
            if t.jump == true then if m and m.look(t.index, id) then t.jump = now + 0.25 end
            elseif now > t.jump + 3 then t.jump = nil
            elseif now > t.jump then
                local got, why = E.cast_dll().jump(1)
                if got or why ~= 'not loaded' then t.jump = nil; if got ~= 'done' and got ~= 'there' then E.legs_note('leap: ' .. tostring(got or why)) end end
            end
        end
        if t.show and now >= t.show[1] then      -- (the game makes somebody who was called see-through, and leaves it to the scene to end that)
            table.remove(t.show, 1); if not t.show[1] then t.show = nil end
            part(id, 'deru')
        end
        local h = t.hold
        if h then
            local n = E.trust_look(t)
            if not n or not E.routines(n).cast then t.hold = nil
            elseif h[1] and now >= h[1] then table.remove(h, 1); part(id, 'cast')
            elseif now >= h.over then t.hold = nil; E.reset(id) end
        end
        if t.pop_at and now >= t.pop_at then
            t.pop_at = nil
            local w, n = windower.ffxi.get_mob_by_index(t.index), E.trust_look(t)
            if n and w and w.id == id and (w.status or 0) == 0 and not t.trial and E.opt('entrance') then
                local l, best, short = E.skills_of(n), {}, nil
                for _, a in ipairs(l) do local s = lasts(n, a); if s <= 3.5 then best[#best + 1] = a end; if not short or s < short[2] then short = {a, s} end end
                local a = best[1] and best[math.random(#best)] or short and short[1] or E.gesture(n)
                if a then E.P.act(id, 11, 1, 2, a) end
            end
        end
    end
end
function E.trust_tick(now)                       -- who is there: a trust is in the party and isn't a player. A pet belongs to one of you
    if now < (E.trust_at or 0) then return end
    E.trust_at = now + (E.trust_rush and now < E.trust_rush and 0.05 or 0.4)
    local seen, new = {}, false
    local function here(m, pet)
        seen[m.id] = true
        local old = E.trusts[m.id]
        if old and (old.pet or false) == pet then if old.trial then old.trial = nil; new = true; if not st.known[old.who:sub(3)] then st.known[old.who:sub(3)] = true; S.later() end end return end
        local real = m.models and tonumber(m.models[1])
        local key = pet and '@~' .. E.squash(m.name) or '@' .. m.name
        E.trusts[m.id] = {id = m.id, index = m.index, name = m.name, who = key, real = old and old.real or real and real > 0 and real or nil, pet = pet, shown = old and old.shown}
        new = true
        if pet then
            if not st.known[key:sub(3)] then st.known[key:sub(3)] = true; S.later() end
        end
        E.roll(key, pet)
        if pet and now < (E.call_until or 0) then
            local q, t = E.npc[m.id], E.trusts[m.id]
            E.legs_note(('%s  %s came, noticed late (heard of %s)'):format(os.date('%H:%M:%S'), m.name, q and q.at and ('%.2f s after the call'):format(q.at - (E.call_from or 0)) or 'never'))
            -- the game has made its body already and began nothing for it, so it's played on it as soon as it's dressed
            if E.staged and E.trust_look(t) then t.scene = now + 0.25 else E.arrives(t, now) end
        end
    end
    for k, p in pairs(windower.ffxi.get_party() or {}) do
        local m = type(p) == 'table' and type(k) == 'string' and k:find('^p%d$') and p.mob
        if m and m.id and (k == 'p0' or E.mates[m.name]) then E.ours[m.id] = true end
        if m and m.id and m.index and m.index >= 0x700 and (m.name or '') ~= '' then here(m, false)
        elseif m and m.pet_index and m.pet_index > 0 and (k == 'p0' or E.mates[m.name]) then
            local w = windower.ffxi.get_mob_by_index(m.pet_index)
            if w and w.id and w.id > 0 and w.index and (w.name or '') ~= '' then here(w, true) end
        end
    end
    for id, t in pairs(E.trusts) do
        if not seen[id] and not (t.trial and now < t.trial) then
            local w = t.pet and t.shown and (t.trial or t.index < 0x700) and windower.ffxi.get_mob_by_index(t.index)
            if t.pet and not t.trial and E.parting and E.trust_look(t) then      -- (swallowed by the portal)
                E.swallowed(t, now)
            end
            if w and w.id == id then t.free = true; E.trust_show(t) end      -- (a charmed monster that left: it looks like itself again)
            if w and w.id == id and E.sized['@' .. id] and not E.no_size then E.sized['@' .. id][2] = 1; E.size_one('@' .. id, t.index, id, 1) end
            if t.pet and not t.trial then t.gone_at = now; E.went[id] = t end
            E.trusts[id] = nil; new = true
            if not E.leaving[id] then E.sized['@' .. id] = nil end
        end
    end
    for _, t in pairs(E.trusts) do
        if E.trust_wears(t) ~= t.shown then E.trust_show(t) end
    end
    if new then E.tell(); if W then W.dirty = true end end
end
-- A pet that's shown as a monster is called that, too: over its head (libs/_DressName.dll, only where the game draws it) and in the log.
-- What the game knows it as stays, in its memory and in the server's messages, so GearSwap (pet.name) and AvatarHUD see the avatar.
-- The name is a saved look's, or the monster's shortest one in monsters.lua. Libra finds it the same way, from data/<character>.lua
E.named = {}                                     -- id -> {its real name, what it's called now}
E.called = {}                                    -- id -> name, of anybody the server said something about
E.spoke = {}                                     -- name -> {was it yours, when}: the last one called that
function E.pet_name(t)
    local l = t.pet and E.trust_wears(t)
    local n = l and E.name_of(l)
    if not n or n == 'gear' or n:find('^model %d+$') and E.beast(l) and not E.monsters().by[E.beast(l)] then return nil end
    n = n:gsub('[^\32-\126]', ''):gsub('|', ' ')
    return n ~= '' and n or nil
end
function E.name_dll()
    if E.namer == nil then
        local ok, m = pcall(function()
            package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
            return require('_DressName')
        end)
        E.namer = ok and type(m) == 'table' and m or false
        if not E.namer then msg('libs/_DressName.dll could not be loaded: your pets keep their own names over their heads (in the log they have the other one).') end
    end
    return E.namer
end
function E.name_tick(now, soon)                  -- now = nil: over
    if now and not soon and now < (E.name_at or 0) then return end
    E.name_at = (now or 0) + 0.1
    local l, named = {}, {}
    local function one(id, t)
        local n = not named[id] and E.pet_name(t)
        if n then named[id] = {t.name, n}; l[#l + 1] = ('%d:%s'):format(id, n) end
    end
    if now and E.opt('names') then
        for id, t in pairs(E.trusts) do one(id, t) end
        for id, t in pairs(E.went or {}) do if t.gone_at and now - t.gone_at < 10 then one(id, t) end end      -- (still on its way out)
    end
    E.named = named
    table.sort(l)
    local s = table.concat(l, '|')
    if s == (E.name_told or '') then return end
    E.name_told = s
    local m = (s ~= '' or E.namer) and E.name_dll()
    if not m then return end
    local got, why = m.names(s)
    if not got and not E.name_why then E.name_why = why; msg('The names over your pets\' heads can\'t be changed: ' .. tostring(why) .. '.') end
end
-- Somebody else's Ifrit has the same name in the log. Whose a line is about: whoever the server said something about last
function E.name_heard(id, d)
    if not next(E.named) then return end
    local a, b
    if id == 0x028 and #d >= 23 then a, b = bits(d, 40, 32), bits(d, 150, 32) elseif id == 0x029 and #d >= 12 then a, b = u32(d, 5), u32(d, 9) else return end
    local now = os.clock()
    for _, who in ipairs({b, a}) do
        local mine, name = E.named[who], nil
        if mine then name = mine[1]
        else
            name = E.called[who]
            if not name then local w = windower.ffxi.get_mob_by_id(who); name = w and w.name or nil; if name and name ~= '' then E.called[who] = name end end
        end
        if name then
            for _, q in pairs(E.named) do if q[1] == name then E.spoke[name] = {mine ~= nil, now}; break end end
        end
    end
end
-- what people (and addons) say is left alone: say, shout, yell, tell, party, linkshells, emotes, unity, assist, NPCs, 206 to 208
E.TALK = {}
for _, r in ipairs({{1, 7}, {9, 15}, {142, 152}, {190, 190}, {200, 200}, {205, 222}}) do for k = r[1], r[2] do E.TALK[k] = true end end
function E.log_line(s)
    local swap, some = {}, false
    for _, q in pairs(E.named) do
        local at = E.spoke[q[1]]
        local theirs = at and not at[1] and os.clock() - at[2] < 6
        if q[1] ~= '' and q[1] ~= q[2] and not theirs and not swap[q[1]] and s:find(q[1], 1, true) then swap[q[1]] = q[2]; some = true end
    end
    if not some then return nil end
    local out, i = {}, 1
    while i <= #s do
        local best
        if i == 1 or not s:sub(i - 1, i - 1):find('%w') or s:sub(i - 2, i - 2):find('[\30\31]') then      -- (30 and 31 set a color, with the byte after them)
            for name in pairs(swap) do
                if s:sub(i, i + #name - 1) == name and not s:sub(i + #name, i + #name):find('%w') and (not best or #name > #best) then best = name end
            end
        end
        if best then
            local before, after = s:sub(1, i - 1):gsub('[\30\31].', ''), s:sub(i + #best):gsub('[\30\31].', '')
            local word = before:match('(%a+) +$') or ''
            -- the spell (casts Ifrit), what an avatar gives (Ifrit's Favor), another one (Ifrit Prime) and things (an Ifrit's blade) keep their name.
            -- And right after somebody's name it's the spell as well, in battlemod's short lines
            if word:find('^[Cc]ast') or word == 'a' or word == 'an' or word == 'An' or word:find('^%u%l') and word ~= 'The' or after:find('^\'s Favor') or after:find('^ Prime') then out[#out + 1] = best
            else out[#out + 1] = swap[best] end
            i = i + #best
        else out[#out + 1] = s:sub(i, i); i = i + 1 end
    end
    local new = table.concat(out)
    return new ~= s and new or nil
end
windower.register_event('incoming text', function(original, modified, mode, modified_mode, blocked)
    if blocked or not st or not st.on or not next(E.named) or E.TALK[(tonumber(mode) or 0) % 256] then return end
    return E.log_line(modified)
end)
function E.trust_size(t) return st.small[t.who] or st.share and E.mate_size[t.who] or st.small[t.pet and '@~' or '@'] or E.fitted(E.trust_wears(t)) or 100 end
function E.trust_shown(who) for _, t in pairs(E.trusts) do if t.who == who then return E.trust_look(t) end end end
function E.trust_named(s)                        -- '@Name', of one that's here
    s = E.squash(s)
    local best
    for _, t in pairs(E.trusts) do
        local n = t.pet and '' or E.squash(t.name)
        if n == s then return t.who elseif #s >= 3 and n:find(s, 1, true) == 1 then best = t.who end
    end
    return best
end
function E.trust_list(pets)                      -- your trusts; pets: those instead; 'all': both
    local l = {}
    for _, t in pairs(E.trusts) do if pets == 'all' or (pets or false) == (t.pet or false) then l[#l + 1] = t end end
    table.sort(l, function(a, b) return a.name < b.name end)
    return l
end
function E.no_sizes(pets) for k in pairs(st.small) do if (k:sub(1, 2) == '@~') == pets then st.small[k] = nil end end end
function E.trust_back(pets)                      -- as they really are, all of them
    pets = pets or false
    for k in pairs(st.looks) do if k:sub(1, 1) == '@' and (k:sub(1, 2) == '@~') == pets then st.looks[k] = nil end end
    E.no_sizes(pets)
    for k in pairs(st.plain) do if (k:sub(1, 2) == '@~') == pets then st.plain[k] = nil end end
    if pets then st.pdice = '' else st.dice = '' end
    S.later()
end
function E.trust_cmd(a, i, who)                  -- //dup trusts ...   or, for one of them, //dup for <trust> ...
    local cmd, rest = (a[i] or ''):lower(), (a[i + 1] or ''):lower()
    local all, pets = who == '@' or who == '@~', who:sub(1, 2) == '@~'
    local whose, word = E.title(who), pets and 'pet' or 'trusts'
    if who == '@~' and a[i + 1] and cmd ~= 'random' and cmd ~= 'scale' and cmd ~= 'size' and cmd ~= 'play' and cmd ~= 'set' and cmd ~= 'next' and cmd ~= 'monster' and cmd ~= 'entrance' and cmd ~= 'sound' and cmd ~= 'release' then      -- //dup pet ifrit mantid
        local one = E.pet_named(a[i])
        local known = ({random = 1, giant = 1, tiny = 1, grow = 1, shrink = 1, bigger = 1, smaller = 1, scale = 1, size = 1, normal = 1, real = 1, reset = 1, play = 1, set = 1, next = 1, monster = 1, entrance = 1, sound = 1, release = 1})[a[i + 1]:lower()] or PLACE[a[i + 1]:lower()] or tonumber((a[i + 1]:gsub('%%', ''))) and a[i + 2] == nil
        -- (//dup pet odin 2: the second Odin, not Odin at 2 percent; sizes begin at 10)
        local v = tonumber(a[i + 1])
        if v and v < 10 and a[i + 2] == nil then for _, e in ipairs(E.monsters().list) do if e[1]:lower() == (a[i] .. ' ' .. a[i + 1]):lower() then known = nil; break end end end
        if one and known then return E.trust_cmd(a, i + 1, one) end
        if one and not st.sets[table.concat(a, ' ', i):lower()] and not E.find_monster(table.concat(a, ' ', i)) then return E.trust_cmd(a, i + 1, one) end
    end
    local off = st.on and '' or ' (It\'s off: //dup on)'
    local function now() E.trust_at = 0; E.tell(); S.later(); W.dirty = true end
    if PLACE[cmd] or cmd == 'set' or cmd == 'next' or cmd == 'random' and rest == 'gear' then E.dress_cmd(who, a, i, true); return now() end
    if cmd == '' then
        local l = {}
        for _, t in ipairs(E.trust_list(pets)) do
            local n, s = E.trust_wears(t), E.trust_size(t)
            l[#l + 1] = t.name .. ': ' .. (n and E.name_of(n) or 'as they are') .. (s ~= 100 and ', ' .. s .. '%' or '')
            local m = s ~= 100 and E.mem()
            local there, why = m and m.look(t.index, t.id)
            if m and not there then l[#l] = l[#l] .. ' (size: ' .. tostring(why) .. ')' elseif m then l[#l] = l[#l] .. (' (shown at %d%%)'):format((tonumber(there:match('^%S+')) or 0) * 100 + 0.5) end
        end
        msg(#l > 0 and table.concat(l, '  ') or pets and 'None of you has a pet out now.' or 'No trusts in your party now.')
        return msg('//dup ' .. word .. ' <monster> | random | random all | grow | shrink | giant | tiny | <10-1000> (size in percent) | normal' .. (pets and ' | entrance | sound | release' or '') .. '     One of them: ' .. (pets and '//dup pet <its name> ...' or '//dup for <trust> ...'))
    elseif cmd == 'play' then return E.P.command(a, i + 1, who)
    elseif cmd == 'release' and pets then
        if rest == 'portal' then rest = 'ring' elseif rest == 'on' then rest = 'own' end
        if rest ~= 'own' and rest ~= 'ring' and rest ~= 'off' then return msg('//dup pet release own | ring | off     (now: ' .. st.leaves .. ')') end
        st.leaves = rest; E.part_over(); S.later()
        return msg(rest == 'off' and 'Pets leave the usual way.' or rest == 'ring' and 'Odin\'s portal swallows all your pets when you release them.' or 'Each pet leaves in its own way when you release it: Odin through his portal, most others with a move of their own.')
    elseif cmd == 'sound' and pets then
        local what, keys, seen = table.concat(a, ' ', i + 1):lower(), {}, {}
        for _, t in ipairs(E.trust_list(true)) do
            local k = (all or t.who == who) and (E.trust_wears(t) or t.who)
            if k and not seen[k] then seen[k] = true; keys[#keys + 1] = k end
        end
        if #keys == 0 then keys[1] = st.looks[who] or not all and st.looks['@~'] or not all and who or nil end
        local function called(k) return k:sub(1, 1) == '@' and E.title(k) or E.name_of(k) end
        if what == '' or #keys == 0 then
            local l, now_ = {}, {}
            for k in pairs(E.VOICES) do l[#l + 1] = k end; table.sort(l)
            for _, k in ipairs(keys) do now_[#now_ + 1] = called(k) .. ': ' .. tostring(E.sound_of(k) or 'none') end
            return msg((#now_ > 0 and table.concat(now_, '  ') .. '.  ' or 'Give a pet a look first, then its sound.  ') .. '//dup pet sound ' .. table.concat(l, ' | ') .. ' | <number> (FFXI Sound Browser) | <file>.wav (in the sounds folder) | off | reset')
        end
        local v = E.VOICES[what] or tonumber(what) or what
        if what == 'reset' then v = nil
        elseif what ~= 'off' then
            if type(v) == 'string' and not v:find('^[%w%._%- ]+%.wav$') then return msg('I don\'t know that sound. //dup pet sound lists them.') end
            local f, why = E.wav(v)
            if not f then return msg('That sound can\'t be played: ' .. tostring(why) .. '.') end
            windower.play_sound(f)
        end
        local l = {}
        for _, k in ipairs(keys) do st.sounds[k] = v; l[#l + 1] = called(k) end
        S.later()
        return msg((what == 'reset' and '%s: the usual sound again.' or what == 'off' and '%s: no sound.' or '%s: that\'s the sound when they appear, from now on.'):format(table.concat(l, ', ')))
    elseif cmd == 'entrance' and pets then
        if rest == '' then
            local l = {}; for k in pairs(E.SCENES) do l[#l + 1] = k end; table.sort(l)
            return msg('//dup pet entrance ' .. 'own | ' .. table.concat(l, ' | ') .. ' | grow | random | off     (now: ' .. (E.opt('entrance') and st.comes or 'off') .. ')')
        end
        if rest == 'off' then st.opt.entrance = false; E.stage(false); S.later(); return msg('Pets appear the usual way.') end
        if not E.SCENES[rest] and rest ~= 'own' and rest ~= 'grow' and rest ~= 'random' and rest ~= 'on' then return msg('I don\'t know that one. //dup pet entrance lists them.') end
        st.opt.entrance = nil
        if rest ~= 'on' then st.comes = rest end
        E.stage(false); S.later()
        local s, seen = select(2, E.arrival()), false
        for _, t in ipairs(E.trust_list(true)) do if s and E.trust_look(t) then E.play_scene(t, s, os.clock()); seen = true end end
        return msg((st.comes == 'own' and 'Your pets arrive in their own way from now on, or through the portal.' or 'Your pets arrive like this from now on: ' .. st.comes .. '.') .. (seen and '' or ' You\'ll see it when you call one.') .. off)
    elseif cmd == 'normal' or cmd == 'real' or cmd == 'reset' then
        if all then E.trust_back(pets) else
            local rest_of = pets and '@~' or '@'
            st.looks[who], st.small[who] = nil, st.small[rest_of] and 100 or nil
            st.plain[who] = st.looks[rest_of] and true or nil
        end
        now(); return msg(whose .. ': as they are again.')
    elseif cmd == 'random' then
        local q, why = E.random_words(table.concat(a, ' ', i + 1))
        if not q then return msg(why) end
        local l = {}
        if all then
            if not q.keep then E.trust_back(pets); st[pets and 'pdice' or 'dice'] = q.size == 'any' and 'all' or 'monster' end
            if tonumber(q.size) then E.no_sizes(pets); st.small[who] = q.size; E.no_size = nil end
            for _, t in ipairs(E.trust_list(pets)) do l[#l + 1] = t.who end
        else l[1] = who end
        local s = {}
        for _, w in ipairs(l) do
            if not q.keep then st.looks[w] = E.random_monster(q.pool) end
            local size = q.size == 'any' and E.random_size() or q.size
            if size then st.small[w] = size end
            s[#s + 1] = E.title(w) .. ': ' .. (not q.keep and E.name_of(st.looks[w]) or '') .. (size and ' ' .. size .. '%' or '')
        end
        now()
        return msg((#s > 0 and table.concat(s, '  ') or (pets and 'Each pet you call will be a random monster' or 'Each trust you call will be a random monster')) .. '.' .. off)
    end
    if cmd == 'grow' or cmd == 'shrink' or cmd == 'bigger' or cmd == 'smaller' then      -- a step from what they are now
        local l = {}
        local function step(n)
            local to = n
            if cmd == 'grow' or cmd == 'bigger' then for _, q in ipairs(E.SIZES) do if q > n then to = q; break end end
            else for _, q in ipairs(E.SIZES) do if q < n then to = q end end end
            return to
        end
        local now_ = {}
        for _, t in ipairs(E.trust_list(pets)) do if all or t.who == who then now_[t.who] = E.trust_size(t) end end
        if all then if st.small[who] then st.small[who] = step(st.small[who]) end
        elseif not now_[who] then now_[who] = st.small[who] or E.fitted(st.looks[who]) or 100 end
        for k, n in pairs(now_) do st.small[k] = step(n); l[#l + 1] = E.title(k) .. ': ' .. st.small[k] .. '%' end
        if #l == 0 then return msg(pets and 'None of you has a pet out now.' or 'No trusts in your party now.') end
        table.sort(l); E.no_size = nil; now()
        return msg(table.concat(l, '  ') .. '.' .. off)
    end
    local plain = rest == '' and tonumber((cmd:gsub('%%', ''))) or nil      -- //dup pet ifrit 150: a size (a monster's number: m150)
    if plain and plain > 1000 then plain = nil end
    local size = plain or ({giant = 500, tiny = 25})[cmd] or (cmd == 'scale' or cmd == 'size') and (tonumber((rest:gsub('%%', ''))) or rest == 'reset' and 100) or nil
    if not size and (cmd == 'scale' or cmd == 'size') then return msg('//dup ' .. word .. ' scale <10-1000>, in percent') end
    if size then
        if all then E.no_sizes(pets) end
        size = U.clamp(U.round(size), 10, 1000)
        st.small[who] = size; E.no_size = nil; now()
        return msg(whose .. ': ' .. size .. '%.' .. ((cmd == 'giant' or cmd == 'tiny') and (' Another size: //dup %s scale %d'):format(all and word or (pets and 'pet ' or 'for ') .. E.squash(whose), cmd == 'giant' and 300 or 50) or '') .. off)
    end
    local text = table.concat(a, ' ', cmd == 'monster' and i + 1 or i)
    if text:find('^[mM]%d+$') then text = text:sub(2) end
    local l, name = st.sets[text:lower()], text
    if not l then l, name = E.find_monster(text) end
    if not l then return msg(name) end
    if all then
        local small = {}
        if st[pets and 'pdice' or 'dice'] ~= 'all' then for k, v in pairs(st.small) do small[k] = v end end
        E.trust_back(pets)
        for k, v in pairs(small) do st.small[k] = v end
    end
    if not E.wear(who, l) then return msg('That model can\'t be shown.') end
    now(); msg(whose .. (all and ' look' or ' looks') .. ' like ' .. name .. (off == '' and '.' or '.' .. off)); E.remark(l)
end

----------------------------------------------------------------------------- your other characters
windower.register_event('ipc message', function(m)
    if not st or m:sub(1, 4) ~= 'dup|' then return end
    local f = {}
    for p in (m .. '|'):gmatch('([^|]*)|') do f[#f + 1] = p end
    if f[2] == 'act' then E.P.told(f)
    elseif f[2] == 'lend' then E.B.from(f)
    elseif f[2] == 'lendset' then E.B.take(f)
    elseif f[2] == 'lendnone' then E.B.none()
    elseif f[2] == 'emote' or f[2] == 'emoteall' then if st.share then E.EM.heard(f) end
    elseif f[2] == 'parts' then if st.share then E.frees(tonumber(f[3])) end
    elseif f[2] == 'actnow' then if st.on and st.share then local to = tonumber(f[3]); E.P.surprise(to and windower.ffxi.get_mob_by_id(to) and to or nil) end
    elseif (f[2] == 'who' or f[2] == 'here') and valid(f[3]) and f[3] ~= me then      -- another window of yours: asks who's there, or answers
        if E.mates[f[3]] == nil then
            E.mates[f[3]], W.dirty = '', true
            if st.on and E.opt('noglow') and not E.my_files()[f[3]] then E.again(f[3]) end      -- (yours: their weapons glow)
            E.tell()                             -- (it hasn't heard from here either, most likely)
        end
        if f[2] == 'who' then E.tell_gear(); say('here', me) end
    elseif f[2] == 'gear' and valid(f[3]) and f[3] ~= me and #(f[4] or '') == 36 and not f[4]:find('%X') then
        E.mate_gear[f[3]] = f[4]:gsub('%x%x', function(q) return string.char(tonumber(q, 16)) end)
    elseif f[2] == 'hello' and valid(f[3]) then
        E.mates[f[3]] = E.mates[f[3]] or ''; E.tell()
    elseif f[2] == 'look' and (f[3] or ''):sub(1, 1) == '@' and #f[3] > 1 then
        E.mates[f[3]], E.mate_size[f[3]] = sound(f[4]) and f[4] or '', U.clamp(tonumber(f[5]) or 100, 10, 1000)
        E.trust_at = 0
    elseif f[2] == 'look' and valid(f[3]) and f[3] ~= me then
        local new = sound(f[4]) and f[4] or ''
        E.mate_size[f[3]] = U.clamp(tonumber(f[5]) or 100, 10, 1000)
        local n = E.beast(new)
        if n and not E.what(n):find('^[me]') then new = '' end
        if E.mates[f[3]] ~= new then
            if E.beast(E.mates[f[3]]) and not E.beast(new) then E.back[f[3]] = {at = os.clock() + 1.5, n = 1, was = E.beast(E.mates[f[3]])} end
            E.mates[f[3]] = new
            if st.on and st.share and not st.looks[f[3]] then E.mate_legs(f[3]); E.again(f[3]) end      -- (the walk is put right before the new body comes)
            W.dirty = true
        end
    elseif f[2] == 'realask' and f[3] == me and valid(f[4]) and sound(f[5]) then E.real_back = f[4]; windower.send_command('jc model ask ' .. f[5])
    elseif f[2] == 'realgo' and f[3] == me and valid(f[4]) and sound(f[5]) then E.real_for = f[4]; windower.send_command('jc model go ' .. f[5] .. ' ' .. (f[6] or ''):gsub('[^%w ]', ''))
    elseif f[2] == 'realplan' and f[3] == me and E.real_at.who == f[4] then E.real_plan(f[5] or '', f[6] or '')
    elseif f[2] == 'realdone' and f[3] == me then E.real_done(f[4], f[5] or '')
    elseif f[2] == 'be' and f[3] == me and valid(f[4]) and (f[5] == '-' or f[5] == '=' or sound(f[5])) then      -- (0.73) //dup party ..., //dup all ... in another window of yours
        local size = tonumber(f[6])
        E.become(f[5], size and U.clamp(size, 10, 1000) or nil)
    elseif f[2] == 'fresh' and valid(f[3]) and f[3] ~= me then if st.on then E.fresh(f[3]) end
    elseif f[2] == 'freshall' and valid(f[3]) and f[3] ~= me then E.fresh(f[3]); E.fresh_cmd('all', true)
    elseif f[2] == 'lost' and valid(f[3]) and f[3] ~= me then
        E.lost_by[f[3]] = {f[4] or '?', f[5], f[6]}
        E.alert_at = E.alert_at or os.clock() + 0.8
        if E.opt('windows') then windower.add_to_chat(167, '[DressUpPlus] ' .. f[3] .. ' had gear taken off: ' .. (f[4] or '?') .. '!') end
    elseif f[2] == 'favs' then for n in (f[3] or ''):gmatch('%d+') do n = tonumber(n); if n and n < 5000 then st.favs[n] = true end end; S.later(); W.dirty = true      -- (added to those it has)
    elseif f[2] == 'pool' then                   -- //dup sync: what random picks from
        st.pool, st.never = {}, {}
        for k in (f[3] or ''):gmatch('%w+') do if k == 'fav' or k == 'anyone' or k:find('^[a-s1-8]$') then st.pool[k] = true end end
        for n in (f[4] or ''):gmatch('%d+') do n = tonumber(n); if n and n < 6000 then st.never[n] = true end end
        S.later(); W.dirty = true
    elseif f[2] == 'place' then                  -- //dup sync
        st.x, st.y, st.scale = tonumber(f[3]) or st.x, tonumber(f[4]) or st.y, U.clamp(tonumber(f[5]) or st.scale, 0.6, 2)
        st.theme = themes[f[6]] and f[6] or st.theme
        if f[7] == 'look' or f[7] == 'costume' then st.way = f[7] end
        if f[8] == 'run' or f[8] == 'real' or f[8] == 'keep' then st.mount = f[8] end
        st.share, st.job = f[9] == '1', f[10] == '1'
        for k, v in (f[11] or ''):gmatch('(%w+)=([%w%.]+)') do if sound(v) then st.sets[k] = v end end
        for k, v in (f[12] or ''):gmatch('(%w+)=(%d)') do if OPT[k] ~= nil then v = v == '1'; if v == OPT[k] then st.opt[k] = nil else st.opt[k] = v end end end
        E.glow_again()
        if f[13] then
            st.blink = {}
            for k in f[13]:gmatch('%a+%.%a+') do st.blink[k] = true end
            st.swaps = {}
            for slot, a, b in (f[14] or ''):gmatch('(%a+):(%d+):(%d+)') do if PLACE[slot] then st.swaps[slot] = st.swaps[slot] or {}; st.swaps[slot][tonumber(a)] = tonumber(b) end end
        end
        if E.FIT[f[17]] or tonumber(f[17]) then st.fit = f[17]; E.refit_me() end
        local look = f[15] or ''
        if look == '-' then E.wear(me, nil) elseif sound(look) then E.wear(me, look) elseif next(st.swaps) then E.show(me) end
        S.later(); W.dirty = true
        msg('Copied the settings' .. ((look == '-' or sound(look)) and ' and the look' or '') .. ' from ' .. (valid(f[16]) and f[16] or 'your other character') .. '.')
        say('took', me, f[16] or '')
    elseif f[2] == 'took' and f[4] == me and valid(f[3]) then E.took = E.took or {}; E.took[#E.took + 1] = f[3]
    end
end)
function S.sync(look)                            -- look: what you look like too.   Also what AddonManager's //adm sync runs
    local l = {}
    for k, v in pairs(st.sets) do l[#l + 1] = k .. '=' .. v end
    local o = {}
    for k in pairs(OPT) do o[#o + 1] = k .. '=' .. (E.opt(k) and 1 or 0) end
    local b, w = {}, {}
    for k in pairs(st.blink) do b[#b + 1] = k end
    for slot, t in pairs(st.swaps) do for x, y in pairs(t) do w[#w + 1] = slot .. ':' .. x .. ':' .. y end end
    local fl = {}
    for n in pairs(st.favs) do fl[#fl + 1] = n end
    say('favs', table.concat(fl, ';'))
    E.B.sync()
    local pl, nl = {}, {}
    for k in pairs(st.pool) do pl[#pl + 1] = k end
    for n in pairs(st.never) do nl[#nl + 1] = n end
    say('pool', table.concat(pl, ';'), table.concat(nl, ';'))
    say('place', st.x, st.y, st.scale, st.theme, st.way, st.mount, st.share and 1 or 0, st.job and 1 or 0, table.concat(l, ';'), table.concat(o, ';'), table.concat(b, ';'), table.concat(w, ';'), look and (st.looks[me] or '-') or '', me, st.fit)
    E.took = {}
    coroutine.schedule(function()                -- who answered
        if not st or not E.took then return end
        local t = E.took
        E.took = nil
        table.sort(t)
        if #t == 0 then return msg('Nobody took the copy. Is DressUpPlus loaded in your other game windows? (//adm l dup there)') end
        msg((look and 'Settings and look' or 'Settings') .. ' copied to ' .. #t .. ': ' .. table.concat(t, ', ') .. '.' .. (look and '' or ' What each one looks like stays their own; //dup sync look copies that too.'))
    end, 1.5)
end

----------------------------------------------------------------------------- every frame, zones, riding, jobs
windower.register_event('prerender', function()
    if not st then return end
    local now = os.clock()
    if E.guard_until and now > E.guard_until then E.guard_until, st.trying = nil, ''; S.later() end
    if S.due and now >= S.due then S.save() end
    E.down_tick(now)
    if E.back_at and now >= E.back_at then       -- after a zone: the monster goes on again once you're there
        local m = mob_of(me)
        local n = m and beast_now(me)
        if n then
            E.guard(n); E.back_at = E.show(me) == false and now + 1 or nil
            local z = E.zoned
            if z and not E.back_at then
                E.legs_note(('%s  zone: the first word after %s, the second time after %.1f s'):format(me, z[2] and ('%.1f s'):format(z[2] - z[1]) or '-', now - z[1]))
                E.zoned = nil
            end
        elseif m then E.back_at = nil else E.back_at = now + 1 end
    end
    E.look_for_gone(now)
    E.auto_tick(now)
    E.settle(now)
    E.back_tick(now)
    if E.relock_at and now >= E.relock_at then
        E.relock_at = nil
        if st.locked[me] then E.lock(me, false, true); E.lock(me, true, true) elseif next(st.blink) then E.show(me) end
    end
    if E.stay and os.clock() >= E.stay then E.stay, E.redo = nil, true end
    if E.redo then E.redo = nil; E.show(me) end
    -- after a zone: for a while, check you really are the monster (what the game draws for you); when the new zone's own
    -- messages put your real body back, the monster goes on again (0.57)
    local zw = E.zone_watch
    if zw and now >= zw.next then
        zw.next = now + 1.5
        local n, m = beast_now(me), mob_of(me)
        if now > zw['until'] or zw.tries >= 8 or not n then E.zone_watch = nil
        elseif m and from_memory(m) ~= nil then zw.tries = zw.tries + 1; E.guard(n); E.show(me) end
    end
    E.learn(now)
    E.move_tick(now)
    if next(E.swings_of) then E.swings_tick(now) end
    E.trust_moves(now)
    E.learn_tick(now)
    E.kept_tick(now)
    E.blue_tick(now)
    E.native_tick(now)
    E.P.tick(now)
    E.watch_tick(now)
    E.trust_tick(now)
    E.F.tick()
    E.crowd_tick(now)
    E.folk_tick(now)
    if now >= (E.gear_at or 0) then E.gear_at = now + 2; if E.worn[me] and E.worn[me] ~= E.told_gear then E.tell_gear() end end
    E.name_tick(now)
    E.entrance(now)
    E.arrive_tick(now)
    E.part_tick(now)
    E.sizing(); E.head_tick()
    E.trust_sizing()
    E.crowd_sizing(now)
    E.hover_tick(now)
    E.legs_tick(now)
    E.camera()
    if E.probing then E.probe_step(now) end
    E.asking(now)
    E.index_tick()
    E.scan_tick()
    E.covered()
    W.tick(now); W.step(now)
end)
windower.register_event('zone change', function()
    if not st then return end
    E.called = {}
    E.auto_at, E.came_as = os.clock() + 2.2, nil
    local mine = E.worn[me]
    E.quiet()
    E.worn, E.who, E.riding, E.ask, E.thaw = {[me] = mine}, {}, {[me] = E.riding[me]}, {}, {}
    E.sent, E.said, E.shell = {}, {}, {}
    E.late, E.went, E.heard, E.leaving = {}, {}, {}, {}
    for id in pairs(E.trusts) do E.sized['@' .. id] = nil end
    E.twin, E.posed = {}, {}
    E.folk, E.folk_asked, E.talking, E.crowd, E.unsize = {}, {}, nil, {}, {}
    E.trusts, E.npc, E.kept, E.move, E.doing, E.ended, E.down = {}, {}, {}, nil, nil, nil, nil
    E.swings_of, E.fights_of = {}, {}
    local n = E.beast(E.look_of(me))
    if n then E.guard(n); E.back_at, E.zoned = os.clock() + 2, {os.clock()} end
    E.zone_watch = n and {next = os.clock() + 3, ['until'] = os.clock() + 25, tries = 0} or nil
end)
windower.register_event('status change', function()
    if st and (E.opt('idle') or E.shows('self', 'idle')) and (st.locked[me] or next(st.blink)) and not beast_now(me) then E.redo = true end
end)
function E.dismount()
    local p = windower.ffxi.get_player()
    if not p or not E.riding[me] then return false end
    windower.packets.inject_outgoing(0x01A, '\26\14\0\0' .. two(p.id) .. two(math.floor(p.id / 65536)) .. two(p.index) .. '\18\0' .. ('\0'):rep(16))
    return true
end
windower.register_event('outgoing text', function(original, modified, blocked)      -- the game thinks you're on foot and wouldn't ask
    local low = modified:lower()
    if st and not blocked and (low:find('^/attack%f[%s%z]') or low:find('^/a%f[%s%z]')) then
        E.ask_note('typed ' .. modified)
        if low:find('%soff%s*$') then            -- (0.70.26: disengaging always reaches the game, right away)
            E.stopped_at = os.clock(); E.again_at = nil
            if E.move then E.let_go() end
            return
        end
        if E.again_at and os.clock() < E.again_at then return true end      -- (a second one right after it would stop the fight again)
        if E.move and E.move.waits and not E.move.own then      -- (your own swing goes on: the change of target the game asks for becomes an attack, see above)
            E.let_go()                           -- (the game has to know first, or it asks for a change of target)
            E.again_at = os.clock() + 0.4
            coroutine.schedule(function()
                E.again_at = nil
                local p = windower.ffxi.get_player()
                if p and p.status == 0 and E.doing == 0 then windower.send_command('input ' .. modified) end      -- (unless the next fight is on already)
                E.again_at = os.clock() + 0.3
            end, 0.1)
            return true
        end
    end
    if st and not blocked and modified:lower():find('^/dismount') and on_foot(me) then E.dismount() end
end)
windower.register_event('job change', function(main)
    if st and not E.settling then E.new_job() end -- (changed by the game or another addon)
    -- as DressUp's profiles: a saved look called after the job (blu), or your name and the job (drayloblu)
    if not st or not st.job then return end
    local ok, res = pcall(require, 'resources')
    local j = ok and res.jobs[main]
    local s = j and (j.ens or j.english_short or ''):lower() or ''
    local k = st.sets[me:lower() .. s] and me:lower() .. s or s
    if s ~= '' and st.sets[k] and st.sets[k] ~= st.looks[me] then if E.wear(me, st.sets[k]) then msg('Saved look for this job: ' .. k .. '.') end end
end)

----------------------------------------------------------------------------- the game's memory (libs/_DressMem5.dll): your model's size, and a look around
function E.mem()
    if E.memory == nil then
        local ok, m = pcall(function()
            package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
            return require('_DressMem5')
        end)
        E.memory = ok and type(m) == 'table' and m or false
    end
    return E.memory
end
local function myself() local p = windower.ffxi.get_player(); if p then return p.index, p.id end end
local function size_one(name, i, id, goal)       -- goal: 1 is as it was
    local z = E.sized[name]
    if goal == 1 and not z or not i then return end
    local m = E.mem()
    if not m then return end
    local s, why = m.look(i, id)
    local now = s and tonumber(s:match('^%S+'))
    if not now then                              -- (not there: a zone is loading, or they're far away)
        if name == me then
            E.size_miss = (E.size_miss or 0) + 1
            if E.size_miss == 600 and not z then E.no_size = true; msg('The size can\'t be changed: ' .. (why or 'not found') .. '.') end
        end
        return
    end
    if name == me then E.size_miss = nil end
    if not z then
        if name == me then
            local w = windower.ffxi.get_mob_by_index(i)
            E.size_said = ('size in memory %.2f, Windower says %s'):format(now, tostring(w and w.model_scale))      -- (for //dup check)
        end
        z = {now, now > 0 and now or 1}
        E.sized[name] = z
    end
    local t = os.clock()
    local by = math.min(1, math.max(0, t - (z[3] or t)) * 7)
    z[3] = t
    local body = name == me and beast_now(me) or nil
    if not st.on or name == me and z.body ~= body and st.fit ~= 'off' then z[2] = goal else z[2] = z[2] * (goal / z[2]) ^ by end      -- (growing there, not jumping; another body has its size at once)
    z.body = body
    if math.abs(z[2] / goal - 1) < 0.004 then z[2] = goal end
    if goal == 1 and z[2] == 1 then
        m.size(i, id, z[1]); E.sized[name] = nil
    elseif math.abs(now - z[2]) > 0.0005 then
        why = m.size(i, id, z[2])
        if why then E.no_size = true; msg('The size can\'t be changed: ' .. why .. '.') end
    end
end
function E.fit_cmd(a)                             -- //dup fit small | medium | large | <yalms> | off | again
    a = (a or ''):lower()
    local k = ({s = 'small', m = 'medium', l = 'large', on = 'medium', none = 'off'})[a] or a
    local n = tonumber(k)
    local now = beast_now(me)
    if k == 'again' or k == 'auto' then
        if now then st.own[tostring(now)] = nil end
        if st.fit == 'off' then st.fit = 'medium' end
    elseif k == 'all' then st.own = {}
    elseif E.FIT[k] then st.fit = k; if now then st.own[tostring(now)] = nil end
    elseif n and n >= 1 and n <= 30 then st.fit = tostring(n); if now then st.own[tostring(now)] = nil end
    elseif k ~= '' then return msg('//dup fit small | medium | large | <1-30 yalms> | off     or: again (this monster), all (forget every size you chose)') end
    if k ~= '' then
        if st.fit == 'off' then if now then st.body = 100 end else E.refit_me() end
        E.no_size, E.size_miss = nil, nil; E.tell(); S.later(); W.dirty = true
    end
    local f, b = E.FIT[st.fit], now and E.bulk(now)
    msg((st.fit == 'off' and 'Monsters have their normal size.' or ('Monsters fit the camera: %s, no taller than %.1f yalms.'):format(f and st.fit or 'your own', f and f[2] or tonumber(st.fit)))
        .. (now and (' %s: %d%%%s.'):format(E.name_of(st.looks[me]), st.body, b and (', %.1f yalms tall (%.1f at its normal size)'):format(b[1] * st.body / 100, b[1]) or '') or ''))
end
function E.xicam_own()                          -- XICamera's distance for you (its settings file), or nil
    local t = os.clock()
    if E.xo and t - E.xo[1] < 10 then return E.xo[2] end
    local v
    local f = io.open(windower.addon_path .. '../XICamera/data/settings_' .. tostring(me or ''):lower() .. '.xml', 'r')
    if f then v = tonumber((f:read('*a') or ''):match('<cameraDistance>%s*([%d%.]+)%s*</cameraDistance>')); f:close() end
    E.xo = {t, v}
    return v
end
function E.camera(gone)                          -- XICamera's distances go with your size (not all the way, or a giant is only legs), and where it looks
    local n = not gone and st.on and not E.no_size and E.opt('camera') and st.body or 100
    local b = not gone and st.on and E.opt('camera') and beast_now(me)     -- (and XICamera remembers a distance for each monster)
    local far, tall = 100 * (n / 100) ^ 0.7, ''
    local k = b and E.bulk(b)
    if k then                                    -- it's known how big it looks: your own distance for everything between a child and an ogre
        local h = math.max(k[1], k[2] * 0.6) * n / 100
        far = 100 * (h > 3.5 and h / 3.5 or h < 0.8 and math.max(0.5, (h / 0.8) ^ 0.5) or 1)      -- (0.70.87) a giant: as far back as it is tall, so all of it shows
        -- (that's for XICamera's usual 6 yalms. Further out already, the camera only goes as far as a big one needs, outside a
        -- fight: times your own distance, Bahamut was 28 yalms away and in the hills. In a fight it stays as far as a big one needs)
        local own = E.xicam_own()
        local p = windower.ffxi.get_player()
        local fighting = p and p.status == 1
        if far > 100 and own and own > 6 and not fighting then far = math.max(100, far * 6 / own) end
        tall = (' %d'):format(k[1] * 100)
    end
    local to = n == 100 and not b and '100 100 0' or ('%d %d %d%s'):format(math.min(1000, far + 0.5), n, b or 0, tall)
    if to == (E.cam or '100 100 0') then return end
    E.cam = to
    windower.send_command('xicam zoom ' .. to)
end
E.size_one = size_one
-- (0.70.93; //dup option modelsize off: the old way) only the model is drawn at your size. The game has three numbers for that in the actor
-- (+0x758, +0x75C, +0x760; -1: none), used while the character's own size (+0x204) is left as it was (-1). So the circle of an area
-- spell, which goes by the own size, keeps its real size. v: nil gives the game's own numbers back
E.DRAW = {0x758, 0x75C, 0x760}
function E.model_size(i, id, v)
    if E.wmem == nil then local ok, m = pcall(function() E.mem(); package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'; return require('_WindowerMemory') end); E.wmem = ok and type(m) == 'table' and m or false end
    local m = E.wmem
    if not m or not i then return false end
    if E.ent_list == nil then
        local at = m.find('FFXiMain.dll', 0, '8B560C8B042A8B0485', 0, 0)
        E.ent_list = at and at ~= 0 and m.read_uint32(at + 9) or false
        -- (the game's code has to use those numbers the way it did, or they're left alone: own size below 0, then +0x758)
        local how = m.find('FFXiMain.dll', 0, 'D98658070000D81D????????DFE0F6C405', 0, 0)
        if not how or how == 0 then E.ent_list = false end
    end
    if not E.ent_list then return false end
    local e = m.read_uint32(E.ent_list + i * 4)
    if not e or e == 0 or m.read_uint32(e + 0x78) ~= id then return false end
    local a = m.read_uint32(e + 0xA0)
    if not a or a == 0 then return false end
    local usual, now = m.read_float(a + 0x754), {}
    if not (usual > 0 and usual < 50) then return false end      -- (they have to look like sizes)
    for k, o in ipairs(E.DRAW) do
        now[k] = m.read_float(a + o)
        if not (now[k] == -1 or now[k] >= 0 and now[k] < 50) then return false end
    end
    local q = E.drawn
    if not q or q.actor ~= a then                -- (another body: its own numbers are kept, to be given back)
        if not v then E.drawn = nil; return true end
        q = {actor = a, own = now, n = 0, back = 0, first = os.clock(), size = v}; E.drawn = q
    end
    if not v then
        for k, o in ipairs(E.DRAW) do m.write_float(a + o, q.own[k]) end
        E.drawn = nil
        return true
    end
    local t = os.clock()
    q.size = q.size * (v / q.size) ^ math.min(1, math.max(0, t - (q.t or t)) * 7)      -- (growing there, not jumping)
    if math.abs(q.size / v - 1) < 0.004 then q.size = v end
    q.t = t
    if q.last and math.abs(now[1] - q.last) > 0.005 then q.back = q.back + 1 end
    for _, o in ipairs(E.DRAW) do m.write_float(a + o, q.size) end
    q.n, q.last = q.n + 1, q.size
    return true
end
-- (0.70.95; //dup option headfix off: as the game does it) heads that swell with a target. To turn a head to your target, the game reads the head bone's
-- rotation from its matrix with a function that's only right for a body of normal size (a matrix with a size in it gives a rotation
-- with a size in it, and the head gets it twice). In two places that function is called for this. There, a small piece of code first
-- takes the size out of the copy it's given. Only if the game's code is byte for byte what it was; taken out again when turned off
-- or when the addon goes
E.HEAD_STUB = 'd9442404d8c8d9442408d8c8dec1d944240cd8c8dec1d9e4dfe0f6c4417560d9fad9e8def1d9442404d8c9d95c2404d9442408d8c9d95c2408d944240cd8c9d95c240cd9442414d8c9d95c2414d9442418d8c9d95c2418d944241cd8c9d95c241cd9442424d8c9d95c2424d9442428d8c9d95c2428d944242cd8c9d95c242cddd8'
E.HEAD_FN = 'D944242CD8442418D8442404D815????????DFE0250041000075'
E.HEAD_CALLS = {{'83EC4003F2B9100000008BFCF3A58D8C249C000000E8', 21}, {'83EC4003F0B9100000008BFCF3A58D4C2464E8', 18}}
function E.head_fix()                            -- nil: it's in; else why not
    if E.head then return end
    local ok, m = pcall(function() E.mem(); package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'; return require('_WindowerMemory') end)
    if not ok or type(m) ~= 'table' then return 'libs/_WindowerMemory.dll could not be loaded' end
    local function find(p) local a = m.find('FFXiMain.dll', 0, p, 0, 0); return a and a ~= 0 and a or nil end
    local fn = find(E.HEAD_FN)
    if not fn then return 'the game\'s code isn\'t the one this is for' end
    local sites = {}
    for k, c in ipairs(E.HEAD_CALLS) do
        local a = find(c[1])
        a = a and a + c[2]
        if not a or m.read_uint8(a) ~= 0xE8 then return 'the game\'s code isn\'t the one this is for' end
        local to = (a + 5 + m.read_uint32(a + 1)) % 4294967296
        -- (or it leads to such a piece already: left by a DressUpPlus that didn't end properly)
        if to ~= fn and not (m.read_uint32(to) == 0x042444D9 and m.read_uint32(to + 4) == 0x44D9C8D8) then return 'something else has changed that code' end
        sites[k] = a
    end
    if not sites[1] or not sites[2] or sites[1] == sites[2] then return 'the game\'s code isn\'t the one this is for' end
    local n = #E.HEAD_STUB / 2
    local at = m.alloc(n + 16)
    if not at or at == 0 then return 'no memory for it' end
    for i = 0, n - 1 do m.write_uint8(at + i, tonumber(E.HEAD_STUB:sub(i * 2 + 1, i * 2 + 2), 16)) end
    m.write_uint8(at + n, 0xE9)
    m.write_uint32(at + n + 1, (fn - (at + n + 5)) % 4294967296)
    for i = 0, n - 1 do if m.read_uint8(at + i) ~= tonumber(E.HEAD_STUB:sub(i * 2 + 1, i * 2 + 2), 16) then return 'it couldn\'t be written' end end
    if (at + n + 5 + m.read_uint32(at + n + 1)) % 4294967296 ~= fn then return 'it couldn\'t be written' end
    for _, a in ipairs(sites) do m.write_uint32(a + 1, (at - (a + 5)) % 4294967296) end
    E.head = {m = m, fn = fn, sites = sites, at = at}
end
function E.head_unfix()
    local q = E.head
    if not q then return end
    E.head = nil
    for _, a in ipairs(q.sites) do
        if (a + 5 + q.m.read_uint32(a + 1)) % 4294967296 == q.at then q.m.write_uint32(a + 1, (q.fn - (a + 5)) % 4294967296) end
    end
end
function E.head_tick()
    local want = st.on and E.opt('headfix') and true or false
    if want == E.head_was then return end
    E.head_was = want
    if want then
        local why = E.head_fix()
        if why then msg('The head fix can\'t be put in: ' .. why .. '.') end
    else E.head_unfix() end
end
windower.register_event('unload', function() E.head_unfix() end)
function E.sizing()                              -- the game puts its own size back when a model is made again, so it's looked at every frame
    if E.no_size then return end
    local i, id = myself()
    local only = E.opt('modelsize') and st.on and st.body ~= 100
    if only and E.model_size(i, id, st.body / 100) then size_one(me, i, id, 1)
    else
        if E.drawn and not only then E.model_size(i, id, nil); E.drawn_told = nil end
        size_one(me, i, id, st.on and st.body / 100 or 1)
    end
    for n, p in pairs(E.mate_size) do            -- and your other characters, as big as in their own windows
        local goal = st.on and st.share and p / 100 or 1
        if n ~= me and n:sub(1, 1) ~= '@' and not E.crowd[n] and (goal ~= 1 or E.sized[n]) then
            local w = windower.ffxi.get_mob_by_name(n)
            if w and w.index and w.index >= 0x400 and w.index < 0x700 then size_one(n, w.index, w.id, goal) end
        end
    end
end
-- Everybody else you made a monster, at the size that fits the camera as well
E.unsize = {}                                    -- the same: those on their way back to their own size
E.crowd = {}                                     -- name or '@id' -> {index, id, size}
function E.crowd_sizing(now)
    if E.no_size then return end
    if now >= (E.crowd_at or 0) then
        E.crowd_at = now + 0.5
        local l = {}
        local any = st.on and (next(st.each) ~= nil or next(st.sizes or {}) ~= nil)
        for k in pairs(st.on and st.looks or {}) do if k ~= me and k:sub(1, 1) ~= '@' and k:sub(1, 1) ~= '#' and E.beast(st.looks[k]) then any = true; break end end
        if any then
            local sizes = st.sizes or {}
            for i = 0x400, 0x6FF do
                local m = windower.ffxi.get_mob_by_index(i)
                if m and m.id and (m.name or '') ~= '' and m.name ~= me and sizes[m.name] then      -- (a size you gave them)
                    if sizes[m.name] ~= 100 then l[m.name] = {i, m.id, sizes[m.name] / 100} end
                elseif m and m.id and (m.name or '') ~= '' and m.name ~= me and (st.looks[m.name] or not st.share or (E.mates[m.name] or '') == '') and beast_now(m.name) then
                    local size = E.fitted(E.look_of(m.name)) or 100
                    if size ~= 100 then l[m.name] = {i, m.id, size / 100} end
                end
            end
            for id, q in pairs(E.folk) do
                local size = E.fitted(q.shown) or 100
                if size ~= 100 then l['@' .. id] = {q.index, id, size / 100} end
            end
            local npcs = false
            for k in pairs(sizes) do if k:sub(1, 1) == '#' then npcs = true; break end end
            if npcs then                         -- NPCs you gave a size, by their name
                for i = 1, 0x3FF do
                    local m = windower.ffxi.get_mob_by_index(i)
                    local size = m and m.id and (m.spawn_type == 2 or m.spawn_type == 16) and m.name and sizes['#' .. m.name]
                    if size then l['@' .. m.id] = size ~= 100 and {i, m.id, size / 100} or nil end
                end
            end
        end
        for n, q in pairs(E.crowd) do            -- (no monster any more: their own size again)
            if not l[n] and not E.mate_size[n] and E.sized[n] then E.unsize[n] = q end
        end
        E.crowd = l
    end
    for n, q in pairs(E.unsize) do               -- (0.81.3: all the way back, however many frames that takes. Before, it was forgotten after the first)
        local w = windower.ffxi.get_mob_by_index(q[1])
        if E.crowd[n] or E.mate_size[n] or not E.sized[n] then E.unsize[n] = nil
        elseif not w or w.id ~= q[2] then E.sized[n], E.unsize[n] = nil, nil
        else E.size_one(n, q[1], q[2], 1) end
    end
    for n, q in pairs(E.crowd) do E.size_one(n, q[1], q[2], q[3]) end
end
function E.trust_sizing()
    if E.no_size then return end
    for id, t in pairs(E.trusts) do
        local key, goal = '@' .. id, st.on and E.trust_size(t) / 100 or 1
        if t.pop then                            -- (just called: from tiny)
            local m = E.trust_look(t) and E.opt('entrance') and not E.sized[key] and E.mem()
            local z = m and tonumber((m.look(t.index, id) or ''):match('^%S+'))
            if z then E.sized[key] = {z, goal * 0.08}; t.pop = nil elseif not m then t.pop = nil end
        end
        if t.rise then                           -- out of the portal: it's hardly there until that has opened
            local m, now = E.trust_look(t) and E.opt('entrance') and E.mem(), os.clock()
            if t.rise == true then
                local z = m and tonumber((m.look(t.index, id) or ''):match('^%S+'))
                if z then E.sized[key] = {E.sized[key] and E.sized[key][1] or z, goal * 0.02}; t.rise = now + 1.25 elseif not m then t.rise = nil end
            elseif not m or now >= t.rise then t.rise = nil; if t.show then part(id, 'deru') end end
            if t.rise then goal = goal * 0.02 end
        end
        if goal ~= 1 or E.sized[key] then size_one(key, t.index, id, goal) end
    end
end
-- Back to the stance, whatever pose somebody is stuck in: a move of the game's own without anything to see, that stops them all
E.RESET = 1649
function E.reset(id) E.P.act(id, 11, 1, 2, E.RESET) end
-- Some bodies have a walk, a run and a stance of their own for when the weapon is put away (Iroha: 1lk, 1un). The game writes those down
-- for the character and leaves them there when it looks like something else. A body without them slides along then: it gets the usual ones
local USUAL = {dl = 'idl', lk = 'wlk', un = 'run'}
-- The game looks for the motions when it loads a body, so that happens once more after a repair: yourself for a moment, then the monster
local function legs(i, id, n)                    -- n: the monster's number, or nil: a person. true: something was put right
    local m, done = E.mem(), false
    local s = m and m.motion and i and m.look(i, id)
    if not s or not s:find(' %d%l%l') then return end
    local own = n and E.what(n) .. ' ' or ' '
    if own:find('?', 1, true) then return end
    local k = -1
    for w in (s:match('^%S+ %S+ %S+ %S+(.*)$') or ''):gmatch('%S+') do
        k = k + 1
        local to = w:match('^[1-9]%l%l') and USUAL[w:sub(2, 3)]
        if to and not own:find(' ' .. w:sub(1, 3) .. ' ', 1, true) and (not n or own:find(' ' .. to .. ' ', 1, true)) then
            local why = m.motion(i, id, k, w:sub(1, 3), to)
            done = done or not why
            E.legs_said = why and 'no: ' .. why or to .. ' instead of ' .. w:sub(1, 3)
        end
    end
    return done
end
function E.legs_note(text)
    E.watched = E.watched or {}
    E.watched[#E.watched + 1] = text
    if #E.watched > 60 then table.remove(E.watched, 1) end
    E.watch_due = true
end
-- (0.83.1) "She doesn't let me cast": every step of your own casts as a monster, in data/moves_<name>.txt: asked for, begun, out, or refused
function E.cast_note(text)
    if not st then return end
    local n = st.on and beast_now(me) or 0       -- (0.83.2: 0, yourself: to compare)
    local i, id = myself()
    local m = i and E.mem()
    local ok, is = pcall(function() return m and m.look(i, id) end)
    E.legs_note(('%s  [cast] model %d: %s  {%s}'):format(os.date('%H:%M:%S'), n, text, ok and tostring(is):sub(1, 140) or '?'))
end
function E.cast_state(no)                         -- what could keep a spell from being cast
    local p = windower.ffxi.get_player() or {}
    local ok, rc = pcall(windower.ffxi.get_spell_recasts)
    return ('%s/%s, %s MP, status %s, recast %s, buffs %s'):format(tostring(p.main_job), tostring(p.sub_job), tostring(p.vitals and p.vitals.mp), tostring(p.status),
        ok and type(rc) == 'table' and tostring(rc[no]) or '?', table.concat(p.buffs or {}, ' '))
end
-- (0.83.3) The mount can't be seen while the monster is shown on foot, and the game says nothing when you cast on it
function E.mount_hint(now)
    now = now or os.clock()
    local p = windower.ffxi.get_player()
    if not p or not (E.riding[me] or mounted(p.status)) or not on_foot(me) or now - (E.hinted or -99) < 5 then return end
    E.hinted = now
    msg('You\'re on a mount, so you can\'t cast. (It\'s hidden while you look like a monster.)')
end
function E.cast_refused(d)                       -- 0x029: a line about you from the server
    if #d < 26 then return end
    local p = windower.ffxi.get_player()
    if not p or u32(d, 5) ~= p.id and u32(d, 9) ~= p.id or os.clock() - (E.cast_at or -99) > 6 then return end
    E.cast_note(('message %d (%d, %d)'):format(u16(d, 25) % 32768, u32(d, 13), u32(d, 17)))
end
function E.cast_seen(d, injected, blocked)       -- what the server says about them
    if #d < 28 or bits(d, 118, 32) == E.P.MARK then return end
    local kind = bits(d, 82, 4)
    if kind ~= 8 and kind ~= 4 then return end
    local p = windower.ffxi.get_player()
    if not p or bits(d, 40, 32) ~= p.id then return end
    local by = (injected and ' (sent by an addon)' or '') .. (blocked and ' (stopped by an addon)' or '')
    if kind == 4 then return E.cast_note('spell ' .. bits(d, 86, 16) .. ' is out' .. by) end
    local how, l = bits(d, 86, 32), {}
    for k = 0, 3 do l[k + 1] = string.char(math.floor(how / 256 ^ k) % 256) end
    E.cast_note('the server says ' .. table.concat(l):gsub('[^%w]', '?') .. by)
end
windower.register_event('outgoing text', function(original)
    local low = original:lower()
    if st and (low:find('^/ma[gic]*%s') or low:find('^/nin[jutsu]*%s') or low:find('^/so[ng]*%s')) then E.mount_hint() end
    if low:find('^/ma[gic]*%s') then E.cast_note('typed ' .. original:sub(1, 60)) end
end)
windower.register_event('incoming text', function(original)
    local t = original:lower()
    if (t:find('cast', 1, true) or t:find('spell', 1, true)) and (t:find('unable', 1, true) or t:find('cannot', 1, true) or t:find('interrupted', 1, true)) then
        E.cast_note('the game says ' .. original:gsub('[^%w%p ]', ''):sub(1, 80))
    end
end)
function E.my_legs()
    local i, id = myself()
    local m = E.mem()
    if not i or not m then return false end
    local was, n = m.look(i, id), beast_now(me)
    E.legs_said = nil
    local done = legs(i, id, n)
    if E.legs_said and (done or E.legs_last ~= E.legs_said) then
        E.legs_last = E.legs_said
        E.legs_note(('%s  model %s  legs: %s  {%s} -> {%s}'):format(me, tostring(n), E.legs_said, was or '?', m.look(i, id) or '?'))
    end
    return done
end
-- One of your other characters in this window. A walk put right only counts once their body is loaded again: they're themselves
-- for a moment, then the monster, as it goes for you
function E.mate_legs(name)
    local w, m = windower.ffxi.get_mob_by_name(name), E.mem()
    if not m or not w or not w.index or w.index < 0x400 or w.index >= 0x700 then return end
    local n, was = beast_now(name), m.look(w.index, w.id)
    local done = legs(w.index, w.id, n)
    local s = n and was and was:match('^%S+ %S+ %S+ %S+ (.*)$')
    if s then                                    -- (written down, each kind once)
        E.mate_saw = E.mate_saw or {}
        local key = name .. n .. s
        if not E.mate_saw[key] then E.mate_saw[key] = true; E.legs_note(('%s (seen by %s)  model %d  status %s  {%s}%s'):format(name, me, n, tostring(w.status), was, done and ' put right' or '')) end
    end
    return done and n ~= nil, w
end
function E.anew(name)
    if E.bare[name] or not beast_now(name) then return end
    E.bare[name] = {at = os.clock()}
    E.again(name)
end
E.anew_due, E.anew_at = {}, {}
function E.anew_tick(now)
    for name, q in pairs(E.bare) do
        if q.seen and now >= q.seen + 0.5 or now >= q.at + 5 then
            E.mate_legs(name)
            E.bare[name] = nil
            E.mate_legs(name); E.again(name)
            return
        end
    end
end
-- //dup hover: ten seconds of how everybody here moves, for finding out why somebody slides: what the server says, what the game
-- made of it. To data/hover_<name>*.txt
function E.hover_start()
    local m = E.mem()
    if not m then return msg('libs/_DressMem5.dll could not be loaded.') end
    E.hover = {at = os.clock(), next = 0, l = {'version ' .. _addon.version}, pos = {}, dumps = {}, packets = 0, others = 0}
    msg('Looking for 10 seconds: run around now, with the others following.')
end
function E.hover_packet(name, original, d)
    local q = E.hover
    if not q or q.packets >= 150 or name == me or not E.mates[name] then return end
    q.packets = q.packets + 1
    local function hex(s) return (s:sub(1, 0x5A):gsub('.', function(c) return ('%02X'):format(c:byte()) end)) end
    q.l[#q.l + 1] = ('%.2f < %s %s%s'):format(os.clock() - q.at, name, hex(original), d ~= original and '\n      > ' .. hex(d) or '')
end
function E.hover_tick(now)
    local q = E.hover
    if not q or now < q.next then return end
    q.next = now + 0.25
    local m = E.mem()
    for i = 0x400, 0x6FF do
        local w = windower.ffxi.get_mob_by_index(i)
        if w and w.name and w.name ~= '' and w.x and w.y then
            local mine, was = w.name == me or (E.mates[w.name] or '') ~= '', q.pos[i]
            local far = was and math.sqrt((w.x - was[1]) ^ 2 + (w.y - was[2]) ^ 2) or 0
            q.pos[i] = {w.x, w.y}
            local n = beast_now(w.name)
            if mine then
                q.l[#q.l + 1] = ('%.2f %s %s moved %.2f z %.2f status %s speed %s/%s riding %s | %s'):format(now - q.at, w.name, tostring(n), far, w.z or 0, tostring(w.status), tostring(w.movement_speed), tostring(w.movement_speed_base), tostring(E.riding[w.name]), m.look(i, w.id) or '-')
            end
            local k = mine and w.name or 'other'
            if far > 0.4 and (q.dumps[k] or 0) < 2 and (mine or q.others < 2) then      -- (two of each while they move, and of somebody else)
                q.dumps[k] = (q.dumps[k] or 0) + 1
                if not mine then q.others = q.others + 1 end
                m.dump(i, w.id, DATA .. 'hover_' .. me .. '_' .. k .. '_' .. q.dumps[k] .. '.txt', 1)
                return
            end
        end
    end
    if now > q.at + 10 then
        E.hover = nil
        local f = io.open(DATA .. 'hover_' .. me .. '.txt', 'w')
        if f then f:write(table.concat(q.l, '\n'), '\n'); f:close() end
        msg('Done: written to the data folder.')
    end
end
function E.legs_tick(now)
    if now < (E.legs_at or 0) then return end
    E.legs_at = now + 0.2
    E.anew_tick(now)
    local i, id = myself()
    if not i or not E.mem() then return end
    if E.flip then                               -- (yourself, for a moment)
        if now >= E.flip then E.flip = nil; E.show(me) end
    else
        if E.my_legs() and beast_now(me) then E.flip_due = true end      -- (in a fight: after it)
    end
    if not E.flip and E.flip_due and beast_now(me) and (windower.ffxi.get_player() or {}).status == 0 then
        E.flip, E.flip_due = now + 0.4, nil
        local w = E.worn[me] or from_memory(mob_of(me)) or E.last_gear()
        if w then windower.packets.inject_incoming(0x051, '\81\12\0\0' .. w .. MARK) end      -- (MARK: it stays as it is)
    end
    for n in pairs(E.mates) do
        if n ~= me and n:sub(1, 1) ~= '@' and not E.bare[n] then
            local done, w = E.mate_legs(n)
            if done then E.anew_due[n] = true end
            if E.anew_due[n] and w and w.status == 0 and now > (E.anew_at[n] or 0) then E.anew_due[n], E.anew_at[n] = nil, now + 15; E.anew(n) end      -- (not in the middle of a fight)
        end
    end
    for _, t in pairs(E.trusts) do
        local n = E.trust_look(t) or not E.trust_wears(t) and E.npc[t.id] and E.npc[t.id].model
        if n then legs(t.index, t.id, n) end
    end
end
E.SIZES = {10, 15, 20, 25, 30, 40, 50, 60, 70, 80, 90, 100, 125, 150, 175, 200, 250, 300, 400, 500, 600, 800, 1000}
function E.resize(n, chance)                           -- n: percent, or 'up' | 'down': one step
    if not E.mem() then return msg('libs/_DressMem5.dll could not be loaded.') end
    if n == 'up' or n == 'down' then
        local to = st.body
        if n == 'up' then for _, q in ipairs(E.SIZES) do if q > st.body then to = q; break end end
        else for _, q in ipairs(E.SIZES) do if q < st.body then to = q end end end
        n = to
    end
    st.body = U.clamp(U.round(n), 10, 1000); E.no_size, E.size_miss = nil, nil; S.later(); W.dirty = true
    local b = beast_now(me)
    if b and not chance then st.own[tostring(b)] = st.body ~= E.fitted(st.looks[me], true) and st.body or nil end      -- (chosen by hand: remembered for this one)
    E.tell()
end
-- //dup probe: about 25 seconds. Writes down what your character looks like in memory as yourself, as a rabbit and as a wyrm, then tries sizes
local PROBE = {
    {1, function() st.body = 100; E.wear(me, nil) end}, {4, 'self'},
    {4.2, function() E.wear(me, 'm268') end}, {8, 'rabbit'},
    {8.2, function() E.wear(me, 'm783') end}, {12, 'wyrm'},
    {12.2, function() msg('Now at half the size...'); st.body = 50 end}, {16, 'wyrm_half'},
    {16.2, function() msg('...and half again as big.'); st.body = 150 end}, {20, 'wyrm_big'},
}
function E.probe()
    if E.probing then return end
    if not E.mem() then return msg('libs/_DressMem5.dll could not be loaded.') end
    if E.riding[me] then return msg('Get off your mount first.') end
    local i, id = myself()
    local s, why = E.mem().look(i, id)
    if not s then return msg('Your character isn\'t where it used to be in the game\'s memory: ' .. why .. '.') end
    if not st.on then E.power(true, true) end
    E.no_size = nil
    E.probing = {at = os.clock(), n = 1, look = st.looks[me], body = st.body}
    msg('Stand still for 20 seconds and watch your character. First: ' .. s)
end
function E.probe_step(now)
    local p = E.probing
    local q = PROBE[p.n]
    if not q then
        st.body = p.body; E.probing = nil
        E.wear(me, p.look); S.later()
        E.size_asked = true
        return msg('Done. Did the wyrm get smaller and then bigger?  //dup yes  or  //dup no')
    end
    if now - p.at < q[1] then return end
    p.n = p.n + 1
    if type(q[2]) == 'function' then return q[2]() end
    local i, id = myself()
    if not i then return end
    local why = E.mem().dump(i, id, DATA .. 'probe_' .. me .. '_' .. q[2] .. '.txt')
    E.note('probe ' .. q[2] .. ': ' .. (why or E.mem().look(i, id) or '?'))
end

----------------------------------------------------------------------------- start / stop
-- DressUp changes the same thing. It can't be asked whether it's loaded, but what it does to your look shows here: once is enough to say so
-- A look for real, with JobChangePlus's help (1.15 or newer): it knows what's in the bags and on the Storage Slips, walks to the Porter
-- Moogle and puts it on with the game's lockstyle, so everybody sees it. For another of your characters its own window does all that
E.real_at = {}                                   -- what the page about it shows: {who, look, name, asked, plan, place, said}
function E.has_jc()
    if E.jc == nil then
        local f = io.open(windower.addon_path .. '../JobChangePlus/JobChangePlus.lua', 'r')
        local s = f and f:read(4096) or ''
        if f then f:close() end
        local a, b = s:match("_addon%.version%s*=%s*'(%d+)%.(%d+)")
        E.jc = a ~= nil and (tonumber(a) > 1 or tonumber(b) >= 15)
    end
    return E.jc
end
function E.gear_of(who)                          -- the pieces of a look, without race and face; nil: there are none
    local l = st.looks[who]
    if not l or E.beast(l) then return nil end
    local p, some = E.parts(l), false
    p[1], p[2] = 0, 0
    for i = 3, 13 do some = some or p[i] > 0 end
    return some and 'g' .. table.concat(p, '.') or nil
end
function E.real_ask(who)
    local l = E.gear_of(who)
    if not l then E.real_at = {}; return false end
    local name = E.name_of(st.looks[who])
    E.real_at = {who = who, look = l, name = st.sets[name] and name or '', asked = os.clock()}
    if who == me then windower.send_command('jc model ask ' .. l) else say('realask', who, me, l) end
    return true
end
function E.real_go()
    local q = E.real_at
    if not q.look then return end
    q.said, q.went = 'JobChangePlus is on it...', true
    if q.who == me then windower.send_command('jc model go ' .. q.look .. ' ' .. q.name) else say('realgo', q.who, me, q.look, q.name) end
    if W then W.dirty = true end
end
function E.real_plan(place, l)                   -- the answer. l: 'place,how,piece,where,why' for each piece
    local q = E.real_at
    if not q.who then return end
    q.asked, q.place, q.plan = nil, place, {}
    for j, how, id, at, why in l:gmatch('(%d+),(%l+),(%d+),(%-?%d+),(%l+)') do q.plan[#q.plan + 1] = {j = tonumber(j), how = how, id = tonumber(id), at = tonumber(at), why = why} end
    table.sort(q.plan, function(a, b) return a.j < b.j end)
    if W then W.dirty = true end
end
function E.real_done(who, how)
    local text = ({ok = 'Done: everyone sees it now', late = 'On, with what was there. The rest follows at the next Porter Moogle', full = 'JobChangePlus has no room for another look', no = 'JobChangePlus found nothing to put on'})[how] or 'Done'
    if E.real_at.who == who then E.real_at.said, E.real_at.went = text, nil end
    if who ~= me and (how == 'ok' or how == 'late') and st.looks[who] then      -- (their own window shows the rest, and this one hears of it)
        local p = E.parts(st.looks[who])
        if p[1] == 0 and p[2] == 0 then E.wear(who, nil) end
    end
    if W then W.dirty = true end
    if not (W and W.open and W.page == 'real') or how == 'full' or how == 'no' then msg((who == me and '' or who .. ': ') .. text .. '.') end
end
function E.has_dressup()
    if E.du_dir == nil then E.du_dir = windower.dir_exists(windower.addon_path .. '../DressUp') and true or false end
    return E.du_dir
end
function E.rival(original, d)
    if E.rival_said or #d < 0x16 or original:sub(5, 0x16) == d:sub(5, 0x16) or d:sub(-2) == 'DU' or not E.has_dressup() then return end
    E.rival_said = true
    msg('Another addon is changing how you look, too. If that\'s DressUp, unload it, they get in each other\'s way: //lua u dressup')
end
function E.welcome()
    msg('Hello! Type //dup to open the window, or try //dup tonberry. //dup normal is yourself again, //dup help shows everything. Only you see it.')
    if E.has_dressup() then msg('You have DressUp, too. Don\'t use both at once: //lua u dressup, or //dup retire puts it away for good.') end
end
-- Your other windows are asked for a few times: all six may be loading at once, and a word said while an addon loads can get lost
-- (until 0.53 it was said only then, and they didn't find each other)
function E.call_out() if st and me then say('who', me) end end
function E.my_files()                            -- characters of yours that have used this addon on this PC
    if not E.files_mine then
        E.files_mine = {}
        for _, n in pairs(windower.get_dir(DATA) or {}) do local c = type(n) == 'string' and n:match('^(%u%l+)%.lua$'); if c and valid(c) then E.files_mine[c] = true end end
    end
    return E.files_mine
end
local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    local seed = os.time() + math.floor(os.clock() * 1000)
    for i = 1, #me do seed = (seed * 31 + me:byte(i)) % 2147483647 end
    math.randomseed(seed); math.random()         -- (six windows at once: not the same monster in each)
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    local new = not windower.file_exists(DATA .. me .. '.lua')
    E.worn, E.who, E.mates, E.riding, E.ask, E.mine, E.costumed, E.back_at, E.guard_until = {}, {}, {}, {}, {}, nil, nil, nil, nil
    E.sent_costume = nil
    S.load()
    E.B.load(E.F.told)
    if E.refit then E.refit = nil; E.refit_me() end
    st.opt.step = nil                            -- (a try of 0.26, gone again)
    for k, v in pairs(st.looks) do if not sound(v) then st.looks[k] = nil end end
    for k, v in pairs(st.sets) do if not sound(v) then st.sets[k] = nil end end
    for k, v in pairs(st.each) do if type(v) ~= 'string' or not v:find('^%l+:%d+$') or k ~= '*' and not E.crowd_of[k] then st.each[k] = nil end end
    E.grouped, E.shell, E.my_shell, E.in_fight, E.calm_at, E.gave = {}, {}, nil, false, nil, nil
    for k, v in pairs(st.locked) do if type(v) ~= 'string' or not st.looks[k] then st.locked[k] = nil end end
    local b = tonumber(st.blue_try)
    if b then                                    -- the game closed while that body had just got blue magic of its own
        st.blue_bad[b], st.blue_try = true, ''
        msg('The game closed soon after ' .. (E.monsters().by[b] or 'model') .. ' (number ' .. b .. ') got blue magic of its own. It casts the old way from now on (//dup bad clear: try again).')
        S.later()
    end
    local n = tonumber(st.trying)
    if n then                                    -- the game closed while that model was new
        st.bad[n] = (tonumber(st.bad[n]) or 0) + 1
        for k, v in pairs(st.looks) do if v == 'm' .. n then st.looks[k] = nil end end
        msg('The game closed within seconds of showing ' .. (E.monsters().by[n] or 'model') .. ' (number ' .. n .. '), so I took it off. ' .. (E.banned(n) and 'That\'s the second time: I won\'t show it again (//dup bad clear forgets that).' or 'If it happens with it again, I\'ll leave it alone.'))
    end
    st.trying = ''
    S.save()
    E.asked, E.lost_by, E.losing, E.alert_at, E.relock_at, E.settling = {}, {}, nil, nil, nil, nil
    E.sent, E.back = {}, {}
    E.bare, E.anew_due, E.flip, E.flip_due = {}, {}, nil, nil
    E.quiet()
    E.mate_size, E.sized = {}, {}
    E.folk, E.folk_asked, E.talking, E.folk_on, E.crowd, E.mate_gear, E.told_gear = {}, {}, nil, nil, {}, {}, nil
    E.trusts, E.npc, E.trust_at, E.trust_rush, E.told_look = {}, {}, nil, nil, nil
    E.stage(false); E.part_over(); E.leaving = {}
    E.late, E.went, E.heard = {}, {}, {}
    E.call_until, E.ours = nil, {}
    E.size_miss, E.no_size, E.probing, E.size_asked, E.redo, E.told = nil, nil, nil, nil, nil, nil
    E.down = nil
    E.riding[me] = p and mounted(p.status) or nil
    say('hello', me)
    E.auto_at, E.auto_login, E.came_as = os.clock() + 4, true, nil
    E.dll(); pcall(E.F.load)
    if st.opt.nofight == true and E.F.told and not (E.F.FLOATS or {})[E.beast(st.looks[me]) or 0] and not (E.F.DRESSED or {})[E.beast(st.looks[me]) or 0] then E.F.told = nil; E.F.forget_all() end      -- (//dup fight off)
    pcall(E.install_poses)
    if st.opt then st.opt.grip, st.opt.grip_down = nil, nil end      -- (clears the 0.70.13-14 grip test settings)
    E.files_mine = nil
    for _, s in ipairs({2, 6, 15}) do coroutine.schedule(E.call_out, s) end
    if st.on then
        local b = E.beast(st.looks[me])
        if b then E.back_at = os.clock() + 2 elseif st.looks[me] then E.show(me) end
        -- (a taught NPC worn when this loads, whose body isn't in the current built list: wear it again so it's rebuilt;
        -- else the game keeps showing the files from an older version)
        local F2 = E.F
        if b and F2 and F2.has_pivot() and not F2.built[b] and ((F2.FLOATS or {})[b] or (F2.DRESSED or {})[b] or F2.db and not F2.can_fight(b) and F2.donor(b)) then
            local look = st.looks[me]
            coroutine.schedule(function() if st and st.on and st.looks[me] == look then E.wear(me, look) end end, 2.5)
        end
        for k in pairs(st.looks) do if k ~= me then E.again(k) end end
        for k in pairs(st.each) do E.again(k) end
        if E.opt('noglow') then E.glow_again() end
        E.tell()
    end
    if st.open then W.open_up() end
    if new then E.welcome() end
end
-- (0.70.84) written when the addon closes: what it knew of your gear, so a lost lockstyle can be traced (data/unload_<you>.txt)
function E.unload_note(mine)
    local hex = function(w) return w and (w:gsub('.', function(c) return ('%02x'):format(c:byte()) end)) or '-' end
    local d = windower.packets.last_incoming and windower.packets.last_incoming(0x051)
    local f = io.open(DATA .. 'unload_' .. me .. '.txt', 'w')
    if not f then return end
    f:write(('%s  version %s\nredrawn: %s\nlook: %s\nkept gear: %s\nin memory: %s\nlast 0x051: %s\n'):format(os.date('%Y-%m-%d %H:%M:%S'), _addon.version,
        tostring(mine and true or false), tostring(st.looks[me]), hex(E.worn[me]), hex(from_memory(mob_of(me))), hex(type(d) == 'string' and d:sub(5, 22) or nil)))
    f:close()
end
local function stop(gone)
    if not st then return end
    st.trying, E.guard_until = '', nil
    st.blue_try, E.blue_sure = '', nil
    if E.probing then st.looks[me], st.body = E.probing.look, E.probing.body; E.probing = nil end
    E.camera(true)
    E.name_tick(nil)
    if gone then E.native = {} else E.native_back() end
    if gone then E.posed = {} else for id in pairs(E.posed) do E.unpose(id) end end
    if not gone then E.late_tick(0, true) end
    if gone then E.swings_of = {} else E.swings_tick(os.clock(), true) end
    if gone then E.move, E.kept = nil, {} else for id in pairs(E.kept) do E.show_kept(id) end; E.let_go(); E.trust_moves(os.clock(), true) end
    if E.worn[me] then st.gear = E.worn[me]:gsub('.', function(q) return ('%02x'):format(q:byte()) end) end
    S.save()
    if not gone and st.on then
        local keep = st.looks
        st.on = false                            -- everyone as they really are again
        E.sizing(); E.trust_sizing(); E.crowd_at = 0; E.crowd_sizing(os.clock()); E.folk_back(); E.P.stop(true)
        for _, t in pairs(E.trusts) do if t.shown then E.trust_show(t) end end
        -- (0.70.84) you're redrawn only if something of yours was changed here. Shown as yourself, nothing is sent to the game about
        -- you: until now your gear as the server last sent it was drawn again on every reload, and a lockstyle went away on screen
        local mine = keep[me] or st.locked[me] or st.body ~= 100 or beast_now(me) or E.costumed or E.riding[me]
        for k in pairs(st.blink or {}) do if k:find('^self') then mine = true end end
        E.unload_note(mine)
        if mine then E.show(me) end
        local crowd = next(st.each) ~= nil
        for k in pairs(keep) do if k:sub(1, 1) == '*' then crowd = true end end
        if crowd or next(keep) or next(E.mates) then
            for i = 0x400, 0x6FF do
                local m = windower.ffxi.get_mob_by_index(i)
                local l = m and m.name and m.name ~= me and (keep[m.name] or st.share and E.mates[m.name] ~= '' and E.mates[m.name] or crowd)
                if l and not E.say_again(m) then windower.packets.inject_outgoing(0x016, '\22\4\0\0' .. two(i) .. '\0\0') end
            end
        end
        say('look', me, '')
    end
    W.shut(true); W.picture_off()
    st, me = nil, nil
end
-- (0.75.1) XIPivot forgets our folder when the game closes, and takes its own list anew when a character logs in. Until now it was told only
-- when somebody was put on, so a look you had when you logged in came from the game's own file (Odin 2: a Dawn Maiden). Now it's told
-- first, each time, and only then does anybody get a look. true: it needs a moment
function E.files_on()
    local F = E.F
    if not F or not F.has_pivot() then return false end
    pcall(F.load)
    if not next(F.built) and not next(F.quick or {}) then return false end
    F.told = true
    return (pcall(F.refresh, true))
end
-- (0.77.10) Telling XIPivot takes our folder and the mods after it (an HD pack) off for 0.3 s and puts them back. A model file the game is
-- reading just then changes under it, and the game can crash: it did on a reload, which draws you again at the same moment. So what
-- XIPivot was told is written down (data/told_<name>.txt: when this game was started, and the list of bodies made), and a reload in
-- the same game with the same bodies tells it nothing. Only compared as text, never run
function E.told_now()
    local p = windower.ffxi.get_player()
    local f = p and p.name and E.F and io.open(E.F.root() .. '/built90.txt', 'rb')
    if not f then return nil end
    local s = f:read('*a'); f:close()
    return DATA .. 'told_' .. p.name .. '.txt', os.time() - os.clock(), s
end
function E.told_write(off)
    local path, born, s = E.told_now()
    local f = path and io.open(path, 'wb')
    if f then f:write(off and 'off' or ('%d\n%s'):format(born, s)); f:close() end
end
function E.told_same()
    local path, born, s = E.told_now()
    local f = path and io.open(path, 'rb')
    if not f then return false end
    local was = f:read('*a'); f:close()
    local b, l = was:match('^(%d+)\n(.*)$')
    return b ~= nil and math.abs(tonumber(b) - born) <= 5 and l == s
end
if E.F then
    local refresh, forget = E.F.refresh, E.F.forget_all
    E.F.refresh = function(...) refresh(...); pcall(E.told_write) end
    E.F.forget_all = function(...) forget(...); pcall(E.told_write, true) end
end
windower.register_event('load', function()
    if not windower.ffxi.get_info().logged_in then return end
    local ok, same = pcall(E.told_same)
    if ok and same then                              -- (a reload: XIPivot has our folder already)
        pcall(E.F.load)
        E.F.told = true
        return start()
    end
    -- (else once what the last copy of the addon had drawn again is there, not while it's being read)
    coroutine.schedule(function()
        if st or not windower.ffxi.get_info().logged_in then return end
        if E.files_on() then coroutine.schedule(function() if not st and windower.ffxi.get_info().logged_in then start() end end, 1) else start() end
    end, 3)
end)
windower.register_event('login', function(name)
    coroutine.schedule(function() if not st then E.files_on() end end, 1)
    coroutine.schedule(function() if not st then start(name) end end, 2.2)
end)
windower.register_event('logout', function() stop(true) end)
windower.register_event('unload', function() pcall(E.EM.close); stop(); W.destroy() end)

----------------------------------------------------------------------------- the test (//dup test): does it work in this game, and what doesn't
-- (the models come from each block of numbers: the first, the third and the fourth. The second is like the first)
local TEST = {
    {'m268', 'You should be a rabbit now. Are you? //dup yes  or  //dup no'},
    {nil, 'Walk and run around. Does the rabbit move its legs?  (yes / no)'},
    {nil, 'Fight something easy. Does it take a stance and attack?  (yes / no)'},
    {nil, 'Use a weapon skill. Does the rabbit do a move of its own, and can you act again after it?  (yes / no)'},
    {nil, 'Cast a spell and use an ability. Normal too?  (yes / no)'},
    {nil, 'Change gear (or let GearSwap do it). Still a rabbit?  (yes / no)'},
    {nil, 'Get on a mount. Are you still a rabbit, with no mount, running at the mount\'s speed? Then get off with //dup dismount.  (yes / no)'},
    {nil, 'Go to another zone. Are you a rabbit again a few seconds after you arrive?  (yes / no)'},
    {'m783', 'A wyrm: something big. Is it there, and is the camera all right?  (yes / no)'},
    {'m3000', 'Shantotto, as an alter ego. Is it her?  (yes / no)'},
    {'m3603', 'Awoken Freke, one of the newest models: a grey Cerberus. Is it?  (yes / no)'},
    {'#1393', 'Raubahn, who is made of gear. Is it him?  (yes / no)'},
    {'real', 'Yourself again. Right gear, right face?  (yes / no)'},
}
function E.note(s)
    local f = io.open(DATA .. 'test_' .. me .. '.txt', 'a')
    if f then f:write(os.date('%Y-%m-%d %H:%M  ') .. s .. '\n'); f:close() end
end
local function test_step()
    local q = TEST[E.test]
    if not q then E.test = nil; return msg('That\'s all, thank you. The answers are in data/test_' .. me .. '.txt') end
    if q[1] == 'real' then E.wear(me, nil) elseif q[1] then E.wear(me, q[1]:sub(1, 1) == '#' and E.resolve(tonumber(q[1]:sub(2))) or q[1]) end
    msg(('Test %d of %d: %s'):format(E.test, #TEST, q[2]))
end
function E.answer(yes, rest)
    if E.size_asked and not E.test then
        E.size_asked = nil
        E.note('size: ' .. (yes and 'YES' or 'NO') .. '  ' .. rest)
        return msg(yes and 'It works, then: //dup scale 50 makes you half as big (10 to 1000).' or 'Not that one, then. The files in data/ (probe_...) are what\'s needed to find it.')
    end
    if not E.test then return msg('//dup test starts the test.') end
    E.note(('%d %s (%s): %s%s'):format(E.test, TEST[E.test][2]:match('^[^%(/]+'), st.way, yes and 'YES' or 'NO', rest ~= '' and '  ' .. rest or ''))
    if E.test == 1 and not yes then
        if st.way == 'look' then
            E.wear(me, nil); st.way = 'costume'; S.later()
            coroutine.schedule(function() if st and E.test == 1 then E.wear(me, 'm268'); msg('Trying the second way (costume). Are you a rabbit now?  //dup yes  or  //dup no') end end, 1.5)
        else
            st.way, E.test = 'look', nil; S.later(); E.wear(me, nil)
            msg('Neither way works, then. Gear, race and faces still do. Please report it: both ways failed.')
        end
        return
    end
    E.test = E.test + 1
    test_step()
end

----------------------------------------------------------------------------- commands
function E.click(line)                           -- from the help page: does it, and says there what came of it
    if line:sub(1, 2) == '//' then windower.send_command(line:sub(3)); return 'Sent: ' .. line end
    E.hush = {}
    local ok, why = pcall(E.run, line)
    local l = E.hush
    E.hush = nil
    if not ok then return 'That went wrong: ' .. tostring(why) end
    return #l > 0 and table.concat(l, '  ') or 'Done.'
end
local HELP = {
    '//dup                          the window     //dup mini   the window as a small bar with the monster\'s moves, and back',
    '//dup <name>                   a monster, an NPC or a saved look, e.g. //dup tonberry     //dup monster <name or number>',
    '//dup normal                   yourself again     //dup on | off   everything, for a moment',
    '//dup random                   any monster     //dup random all   any monster at any size     //dup random size | gear     //dup random 150',
    '//dup party random             everybody in your party another monster     //dup all random   you as well     //dup all random 150   at that size',
    '//dup <t> random               whoever you have targeted     //dup <who> random   somebody by name     //dup trusts random     //dup pet random',
    '//dup <slot> <piece>           head body hands legs feet main sub ranged, e.g. //dup body ares     (real: your own, none: nothing)',
    '//dup set <body piece>         a whole matching set     //dup race <race> [m | f]     //dup face <1a-8b | fomor | mannequin>',
    '//dup fav [<name>]             a favorite, or not any more     //dup fav list | random     //dup daily any | favorite | off   something new each day',
    '//dup zone this | favorite | me | off | list     what you look like in this zone     //dup town ...   the same for every town',
    '//dup lock | unlock            stay exactly as you look now, whatever gear is changed     (//dup for <player> lock)',
    '//dup re                       show your gear as it is now, once, though you\'re locked or don\'t blink     //dup re all   everybody around, too',
    '//dup for <player> ...         the same for someone else: a name, target, or others (everyone who has no look of their own)',
    '//dup for hume | hume men | galka | party | alliance | linkshell ...    everyone of that kind (hume, elvaan, tarutaru, mithra, galka)',
    '//dup for npc | moogles | townspeople | beastmen | others pets | others trusts ...    the same for those who aren\'t players',
    '//dup for <group> random each | random gear each     a different one for each of them        //dup for <group> when always | town | peace',
    '//dup trusts <monster> | random | random all | giant | tiny | scale <n> | normal     your trusts as monsters, each its own with random. One: //dup for <trust> ...',
    '//dup save <name> | delete <name> | list | next        your saved looks. One called blu goes on by itself when you change to BLU (//dup job on | off)',
    '//dup swap <slot> <piece> with <piece>     one piece always shown as another, on everybody     //dup swap list | clear',
    '//dup blink <self|others|party|follow|all> <target|combat|always> <on|off>     no blinking when gear changes     //dup blink list',
    '//dup option                   the switches on the options page, e.g. //dup option party on     //dup alert   tries the alarm',
    '//dup play                     the next move of the monster you are     play <name> | all | loop | stop | random | list | attack | cast | trusts | party',
    '//dup emote kneel              what people do in the cutscenes, done by you     //dup emote   lists them     random | stop | all <name>  (all your characters)',
    '//dup target (or <t>)          you look like whoever you have targeted: a monster, an NPC, or a player\'s race and gear      //dup for <name> target   them',
    '//dup reset all                everybody you changed as they really are, you too      //dup reset others   all but you',
    '//dup <t> bomb                 whoever you have targeted looks like a bomb: a player, trust, pet or NPC      //dup <t> normal   back',
    '//dup <t> scale 200            a size for whoever you have targeted (x2 = 200 percent), also giant, tiny, grow, shrink, scale reset',
    '//dup Shantotto bomb           a trust, player, pet that\'s out or NPC near you, by name      //dup Shantotto normal   back',
    '//dup fight scan | on | off | list     NPCs that can\'t fight learn it from a model with the same body (needs XIPivot; the game\'s files stay as they are)',
    '//dup ja <gesture>             what job abilities look like as a monster, shown at once     //dup ja   lists them     //dup ja off',
    '//dup monster                  what the monster you are can do: its attacks and moves, shown in the picture, and others of its kind that fight',
    '//dup reload                   loads the addon again (shorter than //lua r dressupplus)',
    '//dup mount run | real | keep  riding as a monster: run without the mount, be yourself on it, or stay a monster on it     //dup dismount',
    '//dup scale <10-1000>          how big you are, in percent     //dup grow | shrink | giant | tiny     //dup scale reset',
    '//dup way look | costume   how monsters are shown',
    '//dup share on | off           show your other characters as they look in their own windows',
    '//dup test     //dup check     //dup bad [clear]   models the game closed with',
    '//dup theme <name>|next|prev     //dup size <60-200>     //dup center     //dup sync [look]     //dup demo',
}
local function find_item(slot, text)             -- exact name; else one starting with it, then one with it inside; the shortest
    local t, best, score = E.items()[slot] or {}, nil, nil
    if t[text] then return t[text], text end
    for n in pairs(t) do
        local at = n:find(text, 1, true)
        if at then
            local sc = (at == 1 and 0 or n:sub(at - 1, at - 1):find('%A') and 100 or 200) + #n
            if not best or sc < score or sc == score and n < best then best, score = n, sc end
        end
    end
    return best and t[best], best
end
function E.plain(s) return (s:lower():gsub('[\'`]', ''):gsub('[^%w%s]', ' '):gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')) end
function E.squash(s) return (s:lower():gsub('[^%w]', '')) end
local function wrong(a, b, most)                 -- how many letters are wrong, missing, too many or swapped (above most: most + 1)
    if math.abs(#a - #b) > most then return most + 1 end
    local old, row = nil, {}
    for j = 0, #b do row[j] = j end
    for i = 1, #a do
        local new, low = {[0] = i}, i
        for j = 1, #b do
            local same = a:byte(i) == b:byte(j)
            local v = math.min(row[j] + 1, new[j - 1] + 1, row[j - 1] + (same and 0 or 1))
            if old and j > 1 and a:byte(i) == b:byte(j - 1) and a:byte(i - 1) == b:byte(j) then v = math.min(v, old[j - 2] + 1) end
            new[j] = v; low = math.min(low, v)
        end
        if low > most then return most + 1 end
        old, row = row, new
    end
    return row[#b]
end
function E.close_to(text, list)                  -- the entries of a list {name, ...} whose names are written nearly like that: {entry, how far}
    local s = E.squash(text)
    if #s < 4 then return {} end
    local most, out = #s < 6 and 1 or #s < 10 and 2 or 3, {}
    for _, e in ipairs(list) do
        e.near = e.near or {E.squash((e[1]:gsub('%b()', ''):gsub('%s+%d+%s*$', ''))), E.plain(e[1]):gsub('%d+', '')}
        local d = wrong(s, e.near[1], most)
        if d > 0 then for w in e.near[2]:gmatch('%a%a%a%a+') do d = math.min(d, wrong(s, w, most) + 0.5) end end      -- (or one word of it)
        if d <= most then out[#out + 1] = {e, d} end
    end
    table.sort(out, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return E.order(a[1][1]) < E.order(b[1][1]) end)
    return out
end
E.CALLED = {{'old man', 'hume senior m'}, {'old woman', 'hume senior f'}, {'old lady', 'hume senior f'}, {'old elvaan man', 'elvaan senior m'}, {'old elvaan woman', 'elvaan senior f'},
    {'taru kid', 'tarutaru kid'}, {'taru boy', 'tarutaru boy'}, {'taru girl', 'tarutaru girl'}, {'taru child', 'tarutaru kid'}}
for _, a in ipairs({'ev', 'gk', 'hm', 'mr', 'tt'}) do      -- (AAMR etc., the trusts' names, mean the Ark Angel monsters; "AAMR trust" still finds the trust)
    table.insert(E.CALLED, {'aa' .. a .. '$', 'ark angel ' .. a}); table.insert(E.CALLED, {'aa' .. a .. ' (%d+)$', 'ark angel ' .. a .. ' %1'})
end
function E.find_monster(text)                    -- look, name | nil, why
    text = E.plain(text:gsub('^#', ''))
    for _, q in ipairs(E.CALLED) do text = text:gsub('^' .. q[1], q[2]) end      -- (what people call them -> what the list calls them)
    local num = tonumber(text:match('^#?(%d+)$'))
    if num then local l, why = E.resolve(num); return l, l and (E.monsters().by[num] or 'model ' .. num) or why end
    local hits = {}
    for _, e in ipairs(E.monsters().all) do
        e.plain = e.plain or E.plain(e[1])
        local low, sc = e.plain, nil
        if low == text then sc = 0
        elseif low:gsub(' %d+$', '') == text then sc = 1
        else
            local all = true
            for w in text:gmatch('%S+') do if not low:find(w, 1, true) then all = false end end
            if all and text ~= '' then sc = (low:find(text, 1, true) == 1 and 10 or 100) + #low
            elseif #text >= 4 and (low:gsub(' ', '')):find((text:gsub(' ', '')), 1, true) then sc = 200 + #low end
        end
        if sc and e[1]:find('Trust)', 1, true) then sc = sc + 0.5 end      -- (the trust's body comes after the monster of that name)
        if sc then hits[#hits + 1] = {sc, E.order(e[1]), e} end
    end
    if #hits == 0 then                           -- nothing like that: the nearest spelling
        local l = E.close_to(text, E.monsters().all)
        for _, q in ipairs(l) do if q[2] == l[1][2] then hits[#hits + 1] = {300, E.order(q[1][1]), q[1]} end end
    end
    table.sort(hits, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
    if not text:find('%d') and hits[1] and hits[1][1] > 0 and type(hits[1][3][2]) == 'number' and E.dll() then      -- several of that name: rather one that fights
        local kind, best, most = bare(hits[1][3][1]):lower(), nil, 0
        if hits[1][1] > 1 or E.brief(hits[1][3][2]) ~= 'fights' then
            for i = 1, math.min(#hits, 60) do
                local e = hits[i][3]
                if bare(e[1]):lower() == kind and not e[1]:find('Trust)', 1, true) and type(e[2]) == 'number' and E.brief(e[2]) == 'fights' and not E.banned(e[2]) and #E.swings(e[2]) > most then best, most = i, #E.swings(e[2]) end
            end
            for i = 1, best and 0 or math.min(#hits, 60) do         -- none has attacks: then one with moves of its own, and that can do the most besides
                local e = hits[i][3]
                if bare(e[1]):lower() == kind and not e[1]:find('Trust)', 1, true) and type(e[2]) == 'number' and not E.banned(e[2]) and E.fitting(e[2]) and #E.what(e[2]) > most then best, most = i, #E.what(e[2]) end
            end
            if best then table.insert(hits, 1, table.remove(hits, best)) end
        end
    end
    if hits[1] and hits[1][1] < 1.5 and type(hits[1][3][2]) == 'number' and E.unmade(hits[1][3][2]) then return E.resolve(hits[1][3][2]) end      -- (Odin 2 without XIPivot: said, not another one in his place)
    local first
    for _, h in ipairs(hits) do local l, why = E.resolve(h[3][2]); if l then return l, h[3][1] end; first = first or why end
    return nil, first or 'I don\'t know a monster or NPC like that.'
end
local RACE = {hume = 1, h = 1, elvaan = 3, elv = 3, e = 3, tarutaru = 5, taru = 5, t = 5, mithra = 7, m = 7, galka = 8, g = 8}
local function race_of(a, b)
    local n = tonumber(a)
    if n then return n >= 1 and n <= 8 and n or nil end
    n = RACE[(a or ''):lower()]
    if n and n < 7 then
        b = (b or ''):sub(1, 1):lower()
        if b ~= 'm' and b ~= 'f' then return nil end
        if b == 'f' then n = n + 1 end
    end
    return n
end
local function face_of(a)                        -- '3b', a number, fomor, mannequin
    a = (a or ''):lower()
    local n, l = a:match('^([1-8])([ab])$')
    if n then return (n - 1) * 2 + (l == 'b' and 1 or 0) end
    if a == 'fomor' then return 29 elseif a == 'mannequin' then return 30 end
    n = tonumber(a)
    return n and n >= 0 and n <= 30 and math.floor(n) or nil
end
local function saved()
    local l = {}
    for n in pairs(st.sets) do l[#l + 1] = n end
    table.sort(l)
    return l
end
local WORDS = {}
for w in ('on off normal real reset random monster save delete remove list next set race face head body hands legs feet main sub ranged for swap replace lock unlock blink mount dismount scale giant tiny grow shrink probe option options alert reload moves way share test yes no check bad theme themes size center centre sync demo help menu window job'):gmatch('%a+') do WORDS[w] = true end
WORDS.hover = true
WORDS.emote, WORDS.emotes = true, true
WORDS.mini, WORDS.minimize = true, true
for w in ('fav favs favorite favorites favourite favourites zone town daily pool entrance exit'):gmatch('%a+') do WORDS[w] = true end
WORDS.refresh, WORDS.re = true, true
WORDS.pet, WORDS.pets = true, true
WORDS.pieces, WORDS.trusts, WORDS.trust, WORDS.scan, WORDS.ja, WORDS.play, WORDS.unstick = true, true, true, true, true, true
E.WORDS = WORDS
local function words(line) local a = {}; for w in (line or ''):gmatch('%S+') do a[#a + 1] = w end return a end

local function dress_cmd(who, a, i, plain)              -- what can be done to anybody. true: it was one of these
    local cmd, rest = (a[i] or ''):lower(), table.concat(a, ' ', i + 1):lower()
    if who:sub(1, 1) == '@' and not plain then E.trust_cmd(a, i, who); return true end
    local whose = who == me and 'You' or who == '*' and 'Everyone else' or who == '@' and 'Each of your trusts' or who == '@~' and 'Each of your pets' or E.title(who)
    local function put(look, text)
        if not E.wear(who, look) then return msg('That model can\'t be shown.') end
        W.dirty = true
        msg(whose .. ((whose == 'You' or E.plural(who)) and ' look like ' or ' looks like ') .. text .. (st.on and '.' or '. (It\'s off: //dup on)'))
        E.remark(look)
    end
    local function base() local l = st.looks[who]; return E.parts(E.beast(l) and BARE or l) end
    if (cmd == 'target' or cmd == '<t>' or cmd == 't') and rest == '' then      -- as the one you have targeted
        local l, name = E.target_look()
        if not l then msg(name) else put(l, name) end
        return true
    end
    if cmd == 'normal' or cmd == 'real' or cmd == 'reset' then
        E.wear(who, nil); if who == me and st.body ~= 100 then E.resize(100) end
        local foes = who == me and E.foes_back() or {}      -- (0.80.1) and the enemies you changed with //dup <t>
         msg(who == me and 'You are yourself again.' .. (#foes > 0 and ' So is what you fight: ' .. table.concat(foes, ', ') .. '.' or '') or whose .. ': normal again.')
    elseif cmd == 'lock' then E.lock(who, rest ~= 'off')
    elseif cmd == 'unlock' then E.lock(who, false)
    elseif who:sub(1, 1) == '*' and cmd == 'random' and (rest == 'each' or rest == 'gear each') then
        E.set_each(who, rest == 'each' and 'monster' or 'gear')
        msg(whose .. (rest == 'each' and ': a different monster for each.' or ': different gear for each.') .. (st.on and '' or ' (It\'s off: //dup on)'))
    elseif who:sub(1, 1) == '*' and cmd == 'when' then
        local ok
        for _, q in ipairs(E.WHEN) do if q[1] == rest then ok = q[2] end end
        if not ok then return true, msg('//dup for <group> when always | town | peace     (peace: not while you\'re fighting)') end
        E.set_when(who, rest); msg(whose .. ': ' .. ok:lower() .. '.')
    elseif cmd == 'random' and rest == 'never' and who == me then      -- (not this one any more, and another)
        E.pool_cmd({'pool', 'never'})
        local l = E.random_monster(); put(l, E.name_of(l))
    elseif cmd == 'random' then
        local q, why = E.random_words(rest)
        if not q then return true, msg(why) end
        if q.gear then put(E.random_gear(), 'a random set')
        elseif who == me and q.size then         -- the monster and its size, or only the size
            if not q.keep then E.wear(me, E.random_monster(q.pool)) end
            E.resize(q.size == 'any' and E.random_size() or q.size, true); W.dirty = true
            msg((not q.keep and 'You look like ' .. E.name_of(st.looks[me]) .. ', ' or 'Your size: ') .. st.body .. '%' .. (st.on and '.' or '. (It\'s off: //dup on)'))
        else
            if not q.keep then local l = E.random_monster(q.pool); put(l, E.name_of(l)) end
            if q.size and who:sub(1, 1) ~= '@' then E.size_cmd(who, {'scale', tostring(q.size == 'any' and E.random_size() or q.size)}) end
        end
    elseif (cmd == 'monster' or cmd == 'moves') and rest == '' and who == me then      -- the page about what you are now
        if W.mini then W.minimize(false); W.page = nil end
        if W.open and W.page == 'monster' then W.page = nil else if not W.open then E.open_window() end; W.who, W.page, W.pick = me, 'monster', nil end
        W.dirty = true
    elseif cmd == 'monster' or cmd == 'npc' then
        local l, name = E.find_monster(rest)
        if not l then return true, msg(name) end
        put(l, name)
    elseif cmd == 'next' then
        local l, at = saved(), 0
        if #l == 0 then return true, msg('No saved looks yet. //dup save <name>') end
        for k, n in ipairs(l) do if st.sets[n] == st.looks[who] then at = k end end
        local n = l[at % #l + 1]
        put(st.sets[n], n)
    elseif cmd == 'save' then
        if not rest:find('^%w+$') or #rest > 20 or WORDS[rest] then return true, msg('//dup save <name>: one word, letters and numbers.') end
        local l = st.looks[who] or E.freeze(who)
        if not l then return true, msg('I haven\'t seen that gear yet. Change a piece of gear, then try again.') end
        st.sets[rest] = l; S.later(); W.dirty = true
        msg('Saved. //dup ' .. rest .. ' puts it on.')
    elseif cmd == 'set' and rest ~= '' then
        local n, name = find_item('body', rest)
        if not n then return true, msg('I don\'t know a body piece like that.') end
        local t = base()
        for k, slot in ipairs(SLOTS) do t[k + 2] = 0; for _, m in pairs(E.items()[slot] or {}) do if m == n then t[k + 2] = n; break end end end
        put(E.gear(t), name)
    elseif cmd == 'race' then
        local n = rest == 'real' and 0 or race_of(a[i + 1], a[i + 2])
        if not n then return true, msg('//dup race hume | elvaan | tarutaru m | f, mithra, galka, or real') end
        local t = base(); t[1] = n
        put(E.gear(t), n == 0 and 'your own race' or E.RACES[n])
    elseif cmd == 'face' then
        local n = rest == 'real' and -1 or face_of(a[i + 1])
        if not n then return true, msg('//dup face 1a to 8b, fomor, mannequin, or real') end
        local t = base(); t[2] = n + 1
        put(E.gear(t), n < 0 and 'your own face' or 'face ' .. a[i + 1])
    elseif PLACE[cmd] and rest ~= '' then
        local t, at = base(), PLACE[cmd]
        if rest == 'real' then
            t[at] = 0; if at >= 8 then t[at + 1] = 0 end
            put(E.gear(t), 'before: the real ' .. cmd)
        elseif rest == 'none' then
            if at >= 8 then t[at], t[at + 1] = 98, 0 else t[at] = 4096 end
            put(E.gear(t), 'that, with nothing in ' .. cmd)
        else
            local n, name = find_item(cmd, rest)
            if not n and tonumber(rest) and tonumber(rest) < 4096 then n, name = tonumber(rest), 'model ' .. rest end
            if not n then return true, msg('I don\'t know a piece like that.') end
            if at >= 8 then local q = E.kind_of(cmd, n); t[at], t[at + 1] = q > 0 and q or 97, n else t[at] = n > 0 and n or 4096 end
            put(E.gear(t), name)
        end
    else return false end
    return true
end
local function swap_cmd(a)
    local sub = (a[2] or 'list'):lower()
    if sub == 'list' then
        local any
        for slot, t in pairs(st.swaps) do for k, v in pairs(t) do any = true; windower.add_to_chat(207, ('  %s: %d is shown as %d'):format(slot, k, v)) end end
        return msg(any and '//dup swap clear [slot] removes them.' or 'No swaps. //dup swap body <piece> with <piece>')
    elseif sub == 'clear' then
        if a[3] then st.swaps[a[3]:lower()] = nil else st.swaps = {} end
        S.later(); E.show(me); E.again('*'); return msg('Cleared.')
    end
    local x, y = table.concat(a, ' ', 3):lower():match('^(.-)%s+with%s+(.+)$')
    if not PLACE[sub] or not x then return msg('//dup swap <slot> <piece> with <piece>') end
    local function num(s)
        if sub == 'race' then local w = words(s); return race_of(w[1], w[2]) elseif sub == 'face' then return face_of(s) end
        return (find_item(sub, s)) or tonumber(s)
    end
    local m, n = num(x), num(y)
    if not m or not n or n > 4095 then return msg('I don\'t know ' .. (m and y or x) .. '.') end
    st.swaps[sub] = st.swaps[sub] or {}
    st.swaps[sub][m] = n; S.later(); E.show(me); E.again('*')
    msg('Everyone wearing the first shows the second.')
end
local function blink_cmd(a)
    local who, when, on = (a[2] or 'list'):lower(), (a[3] or ''):lower(), (a[4] or ''):lower()
    if who == 'list' then
        local l = {}
        for k in pairs(st.blink) do
            local g, yes, what = k:match('^(%a+)%.(yes)(%a+)$')
            if not g then g, yes, what = k:match('^(%a+)%.(no)(%a+)$') end
            l[#l + 1] = g and g .. ' show ' .. (what == 'follow' and 'change' or what) .. (yes == 'yes' and ' on' or ' off') or (k:gsub('%.', ' '))
        end
        table.sort(l)
        return msg(#l > 0 and 'No blinking for: ' .. table.concat(l, ', ') or 'Nobody is kept from blinking. //dup blink self combat on')
    end
    if when == 'show' and (who == 'self' or who == 'party' or who == 'others') then      -- //dup blink party show idle on|off|reset
        local k, v = ({weapon = 'weapon', armor = 'armor', change = 'follow', idle = 'idle'})[on], (a[5] or ''):lower()
        if not k or k == 'armor' and who ~= 'self' or v ~= 'on' and v ~= 'off' and v ~= 'reset' then return msg('//dup blink <self|party|others> show <weapon|armor|change|idle> <on|off|reset>     (armor: only self)') end
        if v == 'reset' then E.set_shows(who, k) else E.set_shows(who, k, v == 'on') end
        E.redo = true; S.later(); W.dirty = true
        return msg(('%s, not blinking: %s %s.'):format(who, ({weapon = 'a weapon that was taken off', armor = 'armor that was taken off', follow = 'changes of weapon', idle = 'real gear out of a fight'})[k], E.shows(who, k) and 'still shows' or 'doesn\'t show'))
    end
    if not (who == 'self' or who == 'others' or who == 'party' or who == 'follow' or who == 'all') or not (when == 'target' or when == 'combat' or when == 'always') then
        return msg('//dup blink <self|others|party|follow|all> <target|combat|always> <on|off>     or <self|party|others> show <weapon|armor|change|idle> <on|off|reset>')
    end
    local k = who .. '.' .. when
    if on == 'on' then st.blink[k] = true elseif on == 'off' then st.blink[k] = nil else st.blink[k] = not st.blink[k] or nil end
    S.later(); W.dirty = true; msg(who .. ', ' .. when .. ': ' .. (st.blink[k] and 'no blinking.' or 'as usual.'))
end
local theme_names = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok',
    'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse',
    'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo',
    'mythril', 'tonberry'}
E.dress_cmd = dress_cmd
E.theme_names = theme_names
-- (0.70.80) //dup <t> bomb, //dup Shantotto bomb, //dup Kupo bomb, //dup Star Sybil bomb: somebody, then what they look like.
-- who: a player's name, '@...' for a trust or pet, '#Name' for an NPC; nil, why: not somebody
local function npc_here(name, seen)              -- an NPC near you of that name (not what you fight). seen: the names, looked up once
    if seen then
        if not seen.all then
            seen.all = {}
            for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
                if (m.spawn_type == 2 or m.spawn_type == 16 and st.looks['#' .. (m.name or '')]) and m.valid_target ~= false and m.name and m.name ~= '' then seen.all[m.name:lower()] = seen.all[m.name:lower()] or m end
            end
        end
        return seen.all[name:lower()]
    end
    local low = name:lower()
    for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
        if (m.spawn_type == 2 or m.spawn_type == 16 and st.looks['#' .. (m.name or '')]) and m.valid_target ~= false and (m.name or ''):lower() == low then return m end
    end
end
function E.who_of_mob(m)
    if not m or not m.name or m.name == '' then return nil, 'Target someone first.' end
    if m.name == me then return me end
    if E.trusts[m.id] then return E.trusts[m.id].who end
    if not m.is_npc and valid(m.name) then return m.name end
    if m.spawn_type == 2 then return '#' .. m.name, m end
    if m.spawn_type == 14 then return nil, m.name .. ' is somebody else\'s trust. //dup for others trusts ...' end
    if m.spawn_type == 16 then return '#' .. m.name, m end      -- (0.79.0) what you fight, too
    return nil, m.name .. ' can\'t be changed.'
end
function E.someone(a)                            -- who, how many words that was, the NPC | nil
    local first = (a[1] or ''):lower()
    if #a < 2 or WORDS[first] then return nil end
    if first == '<t>' or first == 't' or first == 'target' then
        local who, m = E.who_of_mob(windower.ffxi.get_mob_by_target('t'))
        if not who then return nil, 1, m end
        return who, 1, m
    end
    -- (what names a model on its own stays yours: //dup ark angel mr is you, as before)
    local whole = E.plain(table.concat(a, ' '))
    for _, e in ipairs(E.monsters().all) do
        e.plain = e.plain or E.plain(e[1])
        e.plain_n = e.plain_n or (e.plain:gsub(' %d+$', ''))
        if e.plain == whole or e.plain_n == whole then return nil end
    end
    local seen = {}                              -- (0.70.86) the NPCs around are looked up once, not once for each word count
    for k = math.min(4, #a - 1), 1, -1 do
        local s = table.concat(a, ' ', 1, k)
        local q = E.squash(s)
        for _, t in pairs(E.trusts) do
            if (t.pet and t.who:sub(3) or E.squash(t.name)) == q then return t.who, k end
        end
        local m = npc_here(s, seen)
        if m then return '#' .. m.name, k, m end
        local n = titled(s)
        if k == 1 and valid(n) and n ~= me then
            local p = windower.ffxi.get_mob_by_name(n)
            if p and not p.is_npc or st.looks[n] then return n, 1 end
            for _, pm in pairs(windower.ffxi.get_party() or {}) do if type(pm) == 'table' and pm.name == n then return n, 1 end end
        end
    end
end
-- (0.70.81) //dup reset all: everybody you changed as they really are: players, groups, NPCs, trusts, pets and you.
-- keep_me: //dup reset others, all but you
function E.foes_back()                           -- (0.80.1) the enemies you gave a look or size (//dup <t> alexander) as they really are; NPCs, players and trusts keep theirs
    local foe, l = {}, {}
    for _, q in pairs(E.folk) do if q.foe and q.name then foe['#' .. q.name] = true end end
    for _, m in pairs(windower.ffxi.get_mob_array() or {}) do if m.spawn_type == 16 and m.name then foe['#' .. m.name] = true end end
    for k in pairs(st.opt.foes or {}) do foe[k] = true end      -- (one from another zone)
    for k in pairs(foe) do
        if st.looks[k] or st.sizes and st.sizes[k] then
            E.wear(k, nil)
            if st.sizes then st.sizes[k] = nil end
            l[#l + 1] = k:sub(2)
        end
    end
    st.opt.foes = nil
    if #l > 0 then E.folk_at, E.crowd_at = 0, 0; S.later() end
    table.sort(l)
    return l
end
function E.reset_all(keep_me, told)              -- told: your other characters were told as well
    st.opt.foes = nil
    local keys, n, t = {}, 0, 0
    for k in pairs(st.looks) do keys[k] = true end
    for k in pairs(st.each) do keys[k] = true end
    for k in pairs(keys) do
        if k:sub(1, 1) == '@' then t = t + 1
        elseif k ~= me or not keep_me then
            E.wear(k, nil); st.each[k], st.locked[k] = nil, nil
            n = n + 1
        end
    end
    for k in pairs(st.small) do if k:sub(1, 1) == '@' then t = t + 1 end end
    for _ in pairs(st.sizes or {}) do n = n + 1 end
    st.sizes = {}; E.crowd_at = 0
    E.trust_back(false); E.trust_back(true)
    if not keep_me and st.body ~= 100 then E.resize(100) end
    E.trust_at, E.folk_at = 0, 0
    E.tell(); S.later(); W.dirty = true
    if n + t == 0 then return msg('Nobody was changed.' .. (keep_me and '' or ' You are yourself.')) end
    msg((keep_me and 'Everyone else' or 'Everyone, you too,') .. ' looks as they really do again.' .. (st.share and not told and ' (Your other characters still show the looks they chose in their own windows: //dup share off)' or ''))
end
-- (0.70.82) a size for a player or an NPC, on your screen: scale <10-1000> | up | down | reset, giant, tiny, grow, shrink
E.SIZE_WORDS = {scale = 1, size = 1, giant = 1, tiny = 1, grow = 1, shrink = 1, bigger = 1, smaller = 1}
function E.size_cmd(who, a)
    local cmd, rest = (a[1] or ''):lower(), (a[2] or ''):lower():gsub('%%', '')
    st.sizes = st.sizes or {}
    local now = st.sizes[who] or 100
    local to
    if cmd == 'giant' then to = 500 elseif cmd == 'tiny' then to = 25
    elseif cmd == 'grow' or cmd == 'bigger' or (cmd == 'scale' or cmd == 'size') and rest == 'up' then
        to = now; for _, q in ipairs(E.SIZES) do if q > now then to = q; break end end
    elseif cmd == 'shrink' or cmd == 'smaller' or (cmd == 'scale' or cmd == 'size') and rest == 'down' then
        to = now; for _, q in ipairs(E.SIZES) do if q < now then to = q end end
    elseif rest == 'reset' or rest == 'normal' then to = 100
    else to = tonumber(rest) end
    if not to then return msg('//dup ' .. E.title(who):lower() .. ' scale <10-1000>, in percent, or x2, up, down, reset') end
    to = math.max(10, math.min(1000, math.floor(to + 0.5)))
    st.sizes[who] = to ~= 100 and to or nil
    E.crowd_at, E.no_size = 0, nil
    S.later(); W.dirty = true
    msg(E.title(who) .. ': ' .. to .. '%' .. (who:sub(1, 1) == '#' and ' (everyone called that)' or '') .. (st.on and '.' or '. (It\'s off: //dup on)'))
end
function E.dress_someone(who, a, m)              -- a: what they look like, its words
    if who == me then return E.run(table.concat(a, ' ')) end
    if who:sub(1, 1) == '@' then return E.trust_cmd(a, 1, who) end
    local first = (a[1] or ''):lower()
    if m and m.spawn_type == 16 and first ~= 'normal' and first ~= 'real' and first ~= 'reset' then st.opt.foes = st.opt.foes or {}; st.opt.foes[who] = true end
    if E.SIZE_WORDS[first] and not a[3] then return E.size_cmd(who, a) end
    if (first == 'normal' or first == 'real' or first == 'reset') and st.sizes then st.sizes[who] = nil; E.crowd_at = 0 end
    if not dress_cmd(who, a, 1) then
        local l, name = st.sets[table.concat(a, ' '):lower()], table.concat(a, ' ')
        if not l then l, name = E.find_monster(name) end
        if not l then return msg(name) end
        if not E.wear(who, l) then return msg('That model can\'t be shown.') end
        W.dirty = true
        msg(E.title(who) .. ' looks like ' .. name .. (st.on and '.' or '. (It\'s off: //dup on)') .. (who:sub(1, 1) == '#' and ' (Everyone called that, on your screen. //dup ' .. E.title(who) .. ' normal: back.)' or ''))
        E.remark(l)
    end
    if who:sub(1, 1) == '#' then                 -- that NPC: the game is asked about it, so it changes now
        E.folk_at = 0
        if m and m.index and not E.folk[m.id] then windower.packets.inject_outgoing(0x016, '\22\4\0\0' .. two(m.index) .. '\0\0') end
    end
end

-- (0.73) //dup party <...>: everybody in your party but you.   //dup all <...>: you as well.   random | random all (and a size) | random size |
-- random gear | normal | a monster, NPC or saved look. Your own characters are told what to be, so they are it in every window of yours;
-- other people and trusts change on this screen
function E.troop(a)
    local kind, cmd, rest = a[1]:lower(), (a[2] or ''):lower(), (a[3] or ''):lower()
    if cmd == 'random' and (rest == 'each' or rest == 'gear' and (a[4] or ''):lower() == 'each') or cmd == 'when' then return false end      -- (what groups had already)
    if cmd == '' then return msg('//dup ' .. kind .. ' random | random <size> | random all (sizes too) | random gear | normal | <monster>     ' .. (kind == 'party' and 'Everybody in your party but you. With you: //dup all ...' or 'You and everybody in your party. Without you: //dup party ...')) or true end
    local back = cmd == 'normal' or cmd == 'reset' or cmd == 'real'
    if back and kind == 'all' then               -- (0.80.1) the same as //dup reset all: what you fight and NPCs too, not just your party
        for n in pairs(E.mates) do if valid(n) and n ~= me then say('be', n, me, '-', 100) end end
        E.reset_all(false, true)
        return true
    end
    local dice = cmd == 'random'
    local q                                      -- (0.75) what they are picked from and how big: see E.random_words
    if dice then
        local why
        q, why = E.random_words(table.concat(a, ' ', 3))
        if not q then return msg(why) or true end
    end
    local one, name
    if not back and not dice then
        local text = table.concat(a, ' ', 2)
        one, name = st.sets[text:lower()], text
        if not one then one, name = E.find_monster(text) end
        if not one then return msg(name) or true end
    end
    local used = {}
    local function pick()                        -- what one of them gets: look ('-' as they are, '=' stays), size
        if back then return '-', 100 end
        if one then return one, nil end
        local look = '='
        if q.gear then look = E.random_gear()
        elseif not q.keep then
            for _ = 1, 20 do look = E.random_monster(q.pool); if not used[look] then break end end
            used[look] = true
        end
        return look, q.size == 'any' and E.random_size() or q.size
    end
    local told, seen = {}, {}
    local function note(who, look, size) told[#told + 1] = who .. (dice and ': ' .. (look == '=' and '' or E.beast(look) and E.name_of(look) or 'other gear') .. (size and ' ' .. size .. '%' or '') or '') end
    if kind == 'all' then local look, size = pick(); E.become(look, size); note('You', look, size) end
    local names = {}
    for k, q in pairs(windower.ffxi.get_party() or {}) do
        if type(q) == 'table' and type(k) == 'string' and k:find('^p[1-5]$') and valid(q.name) and q.name ~= me then names[#names + 1] = q.name; seen[q.name] = true end
    end
    if kind == 'all' then for n in pairs(E.mates) do if valid(n) and n ~= me and not seen[n] then names[#names + 1] = n end end end
    table.sort(names)
    for _, n in ipairs(names) do
        local trust = E.trust_named(n)
        if not (trust and not E.mates[n]) then
            local look, size = pick()
            if E.mates[n] then                   -- one of yours: its own window does it
                if st.looks[n] then E.wear(n, nil) end
                say('be', n, me, look, size or '')
            else
                if look ~= '=' then E.wear(n, look ~= '-' and look or nil) end
                if size then E.size_cmd(n, {'scale', back and 'reset' or tostring(size)}) end
            end
            note(n, look, size)
        end
    end
    local trusts = E.trust_list(false)
    if #trusts > 0 then
        local b = {}
        for i = 2, #a do b[#b + 1] = a[i] end
        E.trust_cmd(b, 1, '@')                   -- (says itself what they are)
    end
    W.dirty = true
    if #told == 0 and #trusts == 0 then return msg('There\'s nobody in your party.') or true end
    if #told > 0 then msg(table.concat(told, dice and '   ' or ', ') .. (back and ': as they really are again.' or one and ': ' .. name .. '.' or '') .. (st.on and '' or ' (It\'s off: //dup on)')) end
    return true
end
function E.become(look, size)                    -- you, told by this window or by another of yours
    if look == '-' then E.wear(me, nil) elseif look ~= '=' then E.wear(me, look) end
    if size and (size ~= st.body) then E.resize(size, true) end
    W.dirty = true
end

function E.run(line)
    local a = words(line)
    if a[1] and (a[1]:lower() == 'party' or a[1]:lower() == 'all' or a[1]:lower() == 'everyone' and a[2]) then
        if a[1]:lower() == 'everyone' then a[1] = 'all' end
        if E.troop(a) ~= false then return end
        a = words('for ' .. line)
    end
    for i = 2, #a do                             -- (0.70.82) scale x2, scale 1.5x: times as big
        local w = (a[i - 1] or ''):lower()
        local x = (w == 'scale' or w == 'size') and (a[i]:lower():match('^x(%d*%.?%d+)$') or a[i]:lower():match('^(%d*%.?%d+)x$'))
        if x and tonumber(x) then a[i] = tostring(math.floor(tonumber(x) * 100 + 0.5)) end
    end
    do
        local who, k, m = E.someone(a)
        if who then
            local b = {}
            for i = k + 1, #a do b[#b + 1] = a[i] end
            return E.dress_someone(who, b, m)
        end
        if k and m then return msg(m) end
    end
    local cmd, a1 = (a[1] or ''):lower(), (a[2] or ''):lower()
    if (cmd == 'reset' or cmd == 'normal' or cmd == 'resetall') and (a1 == 'all' or a1 == 'everyone' or a1 == 'everybody' or cmd == 'resetall') then return E.reset_all(false) end
    if (cmd == 'reset' or cmd == 'normal') and a1 == 'others' and not a[3] then return E.reset_all(true) end
    local function option(key, yes, no, text)
        if a1 ~= yes and a1 ~= no then return msg('//dup ' .. cmd .. ' ' .. yes .. ' | ' .. no) end
        if type(defaults[key]) == 'boolean' then st[key] = a1 == yes else st[key] = a1 end
        S.later(); W.dirty = true; msg(text .. ': ' .. a1 .. '.')
        return true
    end
    if cmd == '' or cmd == 'menu' or cmd == 'window' then if W.open and W.mini then W.minimize(false) elseif W.open then W.shut() else E.open_window() end
    elseif cmd == 'mini' or cmd == 'minimize' then if not W.open then E.open_window() end; W.minimize()
    elseif cmd == 'on' or cmd == 'off' then if (cmd == 'on') == st.on then msg('It\'s ' .. cmd .. ' already.') else E.power(cmd == 'on') end
    elseif cmd == 'for' then
        local who = (a[2] or ''):lower()
        if who == 'target' or who == '<t>' then
            local m = windower.ffxi.get_mob_by_target('t')
            local w, why = E.who_of_mob(m)
            if not w then return msg(why) end
            if w:sub(1, 1) == '@' or w:sub(1, 1) == '#' then
                if not a[3] then return msg('//dup <t> <monster or NPC>') end
                local b = {}
                for i = 3, #a do b[#b + 1] = a[i] end
                return E.dress_someone(w, b, why)
            end
            who = w
        elseif (who == 'others' or who == 'all') and not E.crowd_named(a, 2) then who = '*' elseif who == 'me' then who = me
        elseif who == 'trusts' or who == 'trust' then return E.trust_cmd(a, 3, '@')
        elseif who == 'pets' or who == 'pet' then return E.trust_cmd(a, 3, '@~')
        elseif E.crowd_named(a, 2) then
            local n; who, n = E.crowd_named(a, 2)
            if n == 2 then table.remove(a, 3) end
        elseif E.trust_named(who) then who = E.trust_named(who); if a[3] then return E.trust_cmd(a, 3, who) end return E.open_window(who)
        elseif E.pet_named(who) then who = E.pet_named(who); if a[3] then return E.trust_cmd(a, 3, who) end return E.open_window(who)
        else who = titled(who) end
        if who:sub(1, 1) ~= '*' and not valid(who) then return msg('//dup for <player | target | others | party | hume | npc ...> ...') end
        if not a[3] then return E.open_window(who) end
        if not dress_cmd(who, a, 3) then
            local l, name = st.sets[a[3]:lower()], a[3]
            if not l then l, name = E.find_monster(table.concat(a, ' ', 3)) end
            if not l then return msg(name) end
            E.wear(who, l); msg((who == '*' and 'Everyone else' or E.title(who)) .. (E.plural(who) and ' look like ' or ' looks like ') .. name .. '.'); E.remark(l)
        end
    elseif cmd == 'list' then local l = saved(); msg(#l > 0 and 'Saved looks: ' .. table.concat(l, ', ') or 'No saved looks yet. //dup save <name>')
    elseif cmd == 'delete' or cmd == 'remove' then
        if not st.sets[a1] then return msg('There\'s no saved look called that. //dup list') end
        st.sets[a1] = nil; S.later(); W.dirty = true; msg('Deleted.')
    elseif cmd == 'swap' or cmd == 'replace' then swap_cmd(a)
    elseif cmd == 'blink' then blink_cmd(a)
    elseif cmd == 'mount' then
        if a1 ~= 'run' and a1 ~= 'real' and a1 ~= 'keep' then return msg('//dup mount run | real | keep     (now: ' .. st.mount .. ')') end
        st.mount = a1; S.later()
        if E.riding[me] then E.show(me) end
        msg('Riding as a monster: ' .. ({run = 'you run, without the mount', real = 'you\'re yourself on the mount', keep = 'the monster stays, mount and all'})[a1] .. '.')
    elseif cmd == 'dismount' then if not E.dismount() then msg('You\'re not riding.') end
    elseif cmd == 'fit' then E.fit_cmd(a1)
    elseif cmd == 'scale' and (a1 == 'auto' or a1 == 'fit') then E.fit_cmd('again')
    elseif cmd == 'scale' then
        local n = tonumber((a1:gsub('%%', ''))) or ({up = 'up', down = 'down', reset = 100, normal = 100})[a1]
        if not n then return msg('//dup scale <10-1000>, in percent, or up | down | reset     (now: ' .. st.body .. ')') end
        E.resize(n)
        msg('Your size: ' .. st.body .. '%.' .. (st.on and '' or ' (It\'s off: //dup on)'))
    elseif a1 == '' and ({giant = 1, tiny = 1, grow = 1, shrink = 1})[cmd] then
        E.resize(({giant = 500, tiny = 25, grow = 'up', shrink = 'down'})[cmd])
        msg('Your size: ' .. st.body .. '%.' .. (st.on and '' or ' (It\'s off: //dup on)') .. ({giant = ' Too big? //dup shrink makes you a step smaller.', tiny = ' Too small? //dup grow makes you a step bigger.',
            grow = ' Again for more, //dup shrink to go back.', shrink = ' Again for more, //dup grow to go back.'})[cmd] .. ' Normal: //dup scale 100')
    elseif cmd == 'play' and (a[2] or ''):lower() == 'dead' and not a[3] then E.EM.command({'emote', 'playdead'}, 2)      -- (not Undead Mold, which has "dead" in it)
    elseif cmd == 'play' then E.P.command(a, 2)
    elseif cmd == 'ws' or cmd == 'weaponskill' then E.B.ws_command(table.concat(a, ' ', 2))
    elseif cmd == 'borrow' or cmd == 'effects' or cmd == 'lend' then E.B.command(table.concat(a, ' ', 2))
    elseif cmd == 'emote' or cmd == 'emotes' then E.EM.command(a, 2)
    elseif cmd == 'entrance' or cmd == 'exit' then E.pass_cmd(cmd, a1)
    elseif cmd == 'pool' then E.pool_cmd(a)
    elseif cmd == 'pose' then E.pose_cmd(table.concat(a, ' ', 2))
    elseif cmd == 'refresh' or cmd == 're' then E.fresh_cmd(a1)
    elseif E.dev and cmd == 'hover' then E.hover_start()
    elseif cmd == 'unstick' then                 -- stuck in a pose
        E.P.stop(true)
        local p = windower.ffxi.get_player()
        if p then E.reset(p.id) end
        for id in pairs(E.trusts) do E.reset(id) end
        for n in pairs(E.mates) do
            local w = n ~= me and n:sub(1, 1) ~= '@' and windower.ffxi.get_mob_by_name(n)
            if w and w.id then E.reset(w.id); E.mate_legs(n); E.anew(n) end
        end
        msg('You, your trusts and your other characters here stand normally again.')
    elseif cmd == 'castcheck' then               -- what your body can cast, as the game has it in memory: only read, written in a file
        local ok, m = pcall(function() E.mem(); return require('_DressCast15') end)
        if not ok or type(m) ~= 'table' then return msg('libs/_DressCast15.dll could not be loaded.') end
        local p = windower.ffxi.get_player()
        if not p then return end
        local why = m.check(p.index, p.id, DATA .. 'cast_' .. me .. '.txt')
        msg(why and 'That didn\'t work: ' .. why or 'Written: data/cast_' .. me .. '.txt. You\'re shown as ' .. E.name_of(st.looks[me]) .. '. Nothing was changed.')
    elseif cmd == 'ja' then                      -- what job abilities look like as a monster
        if a1 == 'on' or a1 == 'off' then return E.run('option ja ' .. a1) end
        local n = E.GESTURES[a1]
        if a1 == 'flashes' then n = 432 elseif a1 == 'provoke' then n = 1219
        elseif n or a1 == 'random' then st.gesture = a1; st.opt.ja = nil; S.later()
        else
            local l = {}
            for k in pairs(E.GESTURES) do l[#l + 1] = k end
            table.sort(l)
            return msg('//dup ja random | ' .. table.concat(l, ' | ') .. '     (now: ' .. (E.opt('ja') and st.gesture or 'off') .. ')')
        end
        if not beast_now(me) then return msg('Job abilities as a monster: ' .. a1 .. '. You see it when you\'re a monster.') end
        E.play_move(n or E.gesture(beast_now(me)))
        msg(st.gesture == a1 and (a1 == 'random' and 'Each job ability looks different from now on.' or 'Like this, then: ' .. a1 .. '. Your job abilities look so from now on.') or 'That\'s how it looks.')
    elseif cmd == 'trusts' or cmd == 'trust' then E.trust_cmd(a, 2, '@')
    elseif cmd == 'pet' or cmd == 'pets' then E.trust_cmd(a, 2, '@~')
    elseif cmd == 'pieces' then                  -- from another addon (JobChangePlus's looks): the gear to show, as a look's text; 0 and '-': as it really is. Race and face stay
        local new = a1 == '-' and BARE or a1
        local ok = sound(new) and not E.beast(new)
        if not ok then return msg('//dup pieces is for other addons: //dup body ares picks a piece.') end
        if E.beast(st.looks[me]) then return windower.send_command('jc dressed monster') end
        local was = st.locked[me]
        if was then E.lock(me, false, true) end
        local t, p = E.parts(st.looks[me]), E.parts(new)
        for k = 3, 13 do t[k] = p[k] end
        E.wear(me, E.gear(t))
        if was then E.lock(me, true, true); E.relock_at = os.clock() + 3 end
        windower.send_command('jc dressed ' .. (st.on and 'ok' or 'off'))
    elseif cmd == 'jcreal' then                  -- JobChangePlus's answers
        local to = E.real_back
        if a1 == 'plan' then
            local place, l = (a[3] or ''):lower(), table.concat(a, ' ', 4)
            E.real_back = nil
            if to then say('realplan', to, me, place, l) else E.real_plan(place, l) end
        elseif a1 == 'done' then
            to, E.real_for = E.real_for, nil
            if to then say('realdone', to, me, (a[3] or ''):lower()) else E.real_done(me, (a[3] or ''):lower()) end
        end
    elseif cmd == 'fight' or cmd == 'fighters' then E.fight_cmd(a1, table.concat(a, ' ', 3))
    elseif E.dev and cmd == 'probe' then E.probe()
    elseif cmd == 'camera' and a1 == 'again' then  -- (0.70.88) XICamera was loaded again: it's told your size and look once more
        E.cam = nil; E.camera()
    elseif E.dev and cmd == 'snap' then                    -- (0.70.79) //dup snap <name>: your character and its actor in memory, to data/snap_<you>_<name>.txt
        local i, id = myself()
        local m = E.mem()
        if not i or not m then return msg('Can\'t read your character right now.') end
        local name = (a1 ~= '' and a1 or os.date('%H%M%S')):gsub('[^%w_]', '')
        local why = m.dump(i, id, DATA .. 'snap_' .. me .. '_' .. name .. '.txt')
        msg(why and ('Snap ' .. name .. ' failed: ' .. why .. '.') or ('Snap ' .. name .. ' saved.'))
    elseif E.dev and cmd == 'scan' then E.scan_start()
    elseif cmd == 'option' or cmd == 'options' then
        if a1 == '' then
            local l = {}
            for k in pairs(OPT) do l[#l + 1] = k .. ' ' .. (E.opt(k) and 'on' or 'off') end
            table.sort(l)
            return msg('Options: ' .. table.concat(l, ', '))
        end
        if OPT[a1] == nil then return msg('There\'s no option called that. //dup option lists them.') end
        local v = (a[3] or ''):lower()
        if v == 'on' then v = true elseif v == 'off' then v = false else v = not E.opt(a1) end
        if v == OPT[a1] then st.opt[a1] = nil else st.opt[a1] = v end
        S.later(); W.dirty = true
        if a1 == 'native' and not v then E.native_back() end
        if a1 == 'noglow' then
            E.glow_again()
            return msg(v and 'Other players\' weapons don\'t glow any more. Yours and your own characters\' still do.' or 'Everybody\'s weapons glow again.')
        end
        if a1 == 'weapon' or a1 == 'armor' or a1 == 'follow' or a1 == 'idle' then E.redo = true end
        msg('Option ' .. a1 .. ': ' .. (v and 'on' or 'off') .. '.')
    elseif cmd == 'glow' or cmd == 'afterglow' then      -- (0.84) the glow of other players' weapons
        if a1 ~= '' and a1 ~= 'on' and a1 ~= 'off' then return msg('//dup glow off: other players\' weapons don\'t glow. //dup glow on: they do.') end
        E.run('option noglow ' .. (a1 == 'on' and 'off' or a1 == 'off' and 'on' or ''))
    elseif cmd == 'alert' then
        windower.play_sound(windower.addon_path .. 'sounds/alert.wav')
        windower.add_to_chat(167, '[DressUpPlus] Your gear was taken off: main weapon! (only a try-out, nothing was said in party chat)')
    elseif cmd == 'reload' then windower.send_command('lua reload dressupplus')
    elseif cmd == 'way' then
        local v = (a[3] or ''):lower(); if v == '' then v = nil end
        local function again() S.later(); E.show(me); for n in pairs(st.looks) do if n ~= me then E.again(n) end end end
        if a1 == 'ark' then                      -- (0.70.45) the Ark Angels always as a costume, or as the setting says
            if v == 'on' then st.opt.ark_costume = 'on' elseif v == 'off' then st.opt.ark_costume = nil end
            again()
            return msg('Ark Angels: ' .. (st.opt.ark_costume == 'on' and 'always shown as a costume (no gear changes in one)' or 'shown the way the setting says (' .. st.way .. ')') .. '.   //dup way ark on | off')
        end
        if a1 == 'this' then                     -- (0.70.45) the way for the body you're shown as now, remembered for that body
            local n = beast_now(me)
            if not n then return msg('Put a look on first, then //dup way this costume | look | default.') end
            st.opt.way_body = st.opt.way_body or {}
            if v == 'look' or v == 'costume' then st.opt.way_body[tostring(n)] = v
            elseif v == 'default' or v == 'off' then st.opt.way_body[tostring(n)] = nil
            elseif v then return msg('//dup way this costume | look | default') end
            if v then again() end
            local own = st.opt.way_body[tostring(n)]
            return msg('This body (' .. n .. ') is shown as: ' .. E.way_of(me) .. (own and ' (its own setting)' or ' (the default)') .. '.   //dup way this costume | look | default')
        end
        if a1 == 'list' then
            local l = {}
            for k, w in pairs(st.opt.way_body or {}) do l[#l + 1] = k .. ' ' .. w end
            table.sort(l)
            return msg('Shown the second way (costume) whatever the setting: the Ark Angels' .. (st.opt.ark_costume == 'on' and '' or ' (turned off)') .. '. Bodies with their own way: ' .. (#l > 0 and table.concat(l, ', ') or 'none') .. '.')
        end
        if a1 ~= 'look' and a1 ~= 'costume' then return msg('//dup way look | costume     (now: ' .. st.way .. ')    //dup way this costume | look | default    //dup way ark on | off    //dup way list') end
        st.way = a1; S.later(); E.show(me); for n in pairs(st.looks) do if n ~= me then E.again(n) end end
        msg('Monsters are shown the ' .. (a1 == 'look' and 'first way (look).' or 'second way (costume).'))
    elseif cmd == 'share' then if option('share', 'on', 'off', 'Your other characters as in their own windows') then for n, l in pairs(E.mates) do if l ~= '' then E.again(n) end end end
    elseif cmd == 'job' then option('job', 'on', 'off', 'A saved look by job')
    elseif cmd == 'test' then E.test = 1; if not st.on then E.power(true, true) end; E.note('test started, version ' .. _addon.version); test_step()
    elseif cmd == 'yes' or cmd == 'no' then E.answer(cmd == 'yes', table.concat(a, ' ', 2))
    elseif cmd == 'bad' then
        if a1 == 'clear' then st.bad, st.blue_bad = {}, {}; S.later(); return msg('Forgotten.') end
        local l = {}
        for n in pairs(st.bad) do l[#l + 1] = (E.monsters().by[n] or '?') .. ' (' .. n .. ')' end
        for n in pairs(st.blue_bad) do l[#l + 1] = (E.monsters().by[n] or '?') .. ' (' .. n .. ', its own blue magic)' end
        msg(#l > 0 and 'The game closed with: ' .. table.concat(l, ', ') or 'No model has closed the game.')
    elseif cmd == 'check' then
        msg(('Version %s, %s. You: %s.'):format(_addon.version, st.on and 'on' or 'off', E.name_of(st.looks[me])))
        msg('Model files: ' .. (E.dll() and 'found' or E.why or '?') .. '. Monsters by way of: ' .. st.way .. '. Riding: ' .. st.mount .. '. Size: ' .. st.body .. '%' .. (E.size_said and ' (' .. E.size_said .. ')' or '') .. '.')
        local n = E.beast(st.looks[me])
        if n then local can, cannot = E.moves(n); if can then msg('It can: ' .. table.concat(can, ', ') .. (#cannot > 0 and '. No moves for: ' .. table.concat(cannot, ', ') or '') .. '.') end end
    elseif cmd == 'theme' or cmd == 'themes' then
        local at = 1
        for i, n in ipairs(theme_names) do if n == st.theme then at = i end end
        if a1 == 'next' then a1 = theme_names[at % #theme_names + 1] elseif a1 == 'prev' then a1 = theme_names[(at - 2) % #theme_names + 1] end
        if not themes[a1] then return msg('Themes: ' .. table.concat(theme_names, ', ')) end
        st.theme = a1; S.later(); W.dirty = true
    elseif cmd == 'size' then                    -- (the window; yours is scale)
        local n = tonumber(a1)
        if not n then return msg('//dup size <60-200>: this addon\'s window, in percent. How big you are yourself: //dup scale <10-1000>') end
        st.scale = U.clamp(n / 100, 0.6, 2); S.later(); W.dirty = true
        msg(('That\'s this addon\'s window: %d%%. How big you are yourself: //dup scale %s'):format(st.scale * 100 + 0.5, a1))
    elseif cmd == 'center' or cmd == 'centre' then
        local ws = windower.get_windower_settings()
        st.x, st.y = math.max(0, math.floor((ws.ui_x_res - W.WIDE * st.scale) / 2)), math.max(0, math.floor((ws.ui_y_res - W.HIGH * st.scale) / 2)); S.later()
        if W.open then W.dirty = true else E.open_window() end
    elseif cmd == 'fav' or cmd == 'favs' or cmd == 'favorite' or cmd == 'favorites' or cmd == 'favourite' or cmd == 'favourites' or cmd == 'zone' or cmd == 'town' or cmd == 'daily' then E.auto_cmd(cmd, a1 or '', rest or '')
    elseif cmd == 'sync' then S.sync(a1 == 'look')
    elseif cmd == 'demo' then
        W.demo = not W.demo
        if W.open then W.open_up() else E.open_window() end
        W.dirty = true
        msg(W.demo and 'Demo: a made-up character in the window, nothing changes in game. //dup demo again to stop.' or 'Demo off.')
    elseif cmd == 'help' and a1 ~= 'chat' then   -- a page with all of it
        if W.mini then W.minimize(false); W.page = nil end
        if W.open and W.page == 'help' then W.page, W.ask = nil, nil
        else if not W.open then E.open_window() end; W.page, W.pick, W.ask, W.said = 'help', nil, nil, nil end
        W.dirty = true
    elseif cmd == 'help' then for _, l in ipairs(HELP) do windower.add_to_chat(207, l) end
    elseif not dress_cmd(me, a, 1) then
        if PLACE[cmd] or cmd == 'set' then return msg('Add a name, e.g. //dup ' .. cmd .. ' ' .. (cmd == 'race' and 'mithra' or cmd == 'face' and '3b' or 'ares')) end
        local text = table.concat(a, ' ')
        local l, name = st.sets[text:lower()], text
        if not l then l, name = E.find_monster(text) end
        if not l then return msg(name .. ' //dup help lists the commands.') end
        if not E.wear(me, l) then return msg('That model can\'t be shown.') end
        msg('You look like ' .. name .. (st.on and '.' or '. (It\'s off: //dup on)')); E.remark(l)
        local n = E.beast(l)
        local can, cannot = nil, nil
        if n then can, cannot = E.moves(n) end
        local fighter
        if n and E.brief(n) ~= 'fights' then for _, q in ipairs(E.others(n)) do if q[3] == 'fights' then fighter = q[1]; break end end end
        if n and E.brief(n) ~= 'fights' and can then msg((E.fitting(n) or {}).still and 'Its body has no attacks, but you\'ll see effects for each weapon skill (//dup monster).' or E.fitting(n) and 'This one has no normal attacks, only its own moves: you\'ll see one for each weapon skill (//dup monster shows them).' .. (fighter and ' One with attacks: //dup ' .. fighter:lower() or '') or fighter and 'This one can\'t attack. One that can: //dup ' .. fighter:lower() or 'This one can\'t attack, and I know no other of its kind that does.')
        elseif can and #cannot > 0 then msg('It has no moves for: ' .. table.concat(cannot, ', ') .. '. It will slide or stand still there.') end
    end
end
windower.register_event('addon command', function(...)
    if require('updatecheck').command(...) then return end
    if require('retire').command(...) then return end
    if not st then return msg('Log in first.') end
    local t0, line = os.clock(), table.concat({...}, ' ')
    E.run(line)
    local dt = os.clock() - t0
    if dt > 0.1 then                             -- (0.70.86) a command that took long is written down: data/slow_<you>.txt
        local f = io.open(DATA .. 'slow_' .. me .. '.txt', 'a')
        if f then f:write(('%s  %.2fs  //dup %s\n'):format(os.date('%Y-%m-%d %H:%M:%S'), dt, line)); f:close() end
    end
end)

-- (0.70.29, a test: //dup fight trace) what reaches the game about you around a fight's end, and when the lock-on changes
function E.trace_line(text)
    if not E.trace then return end
    E.trace_n = (E.trace_n or 0) + 1
    if E.trace_n > 1500 then E.trace = nil; msg('Trace stopped: it was long enough.'); return end
    local f = io.open(windower.addon_path .. 'data/trace_' .. me .. '.txt', 'a')
    if f then f:write(('%.3f  %s\n'):format(os.clock(), text)); f:close() end
end
local function diff_at(a, b)
    if a == b then return 'same' end
    local l = {}
    for i = 1, math.max(#a, #b) do if a:byte(i) ~= b:byte(i) then l[#l + 1] = ('0x%02X:%s>%s'):format(i - 1, tostring(a:byte(i)), tostring(b:byte(i))); if #l >= 12 then break end end end
    return 'changed ' .. table.concat(l, ' ')
end
windower.register_event('incoming chunk', function(id, original, modified, injected, blocked)
    if not E.trace or not st then return end
    local p = windower.ffxi.get_player()
    if not p then return end
    if id == 0x037 then
        E.trace_line(('in 0x037%s status %s->%s  %s'):format(injected and ' (injected)' or '', tostring(original:byte(0x31)), tostring(modified:byte(0x31)), diff_at(original, modified)))
    elseif id == 0x00D and #original >= 8 and u32(original, 5) == p.id then
        E.trace_line(('in 0x00D you%s  %s'):format(injected and ' (injected)' or '', diff_at(original, modified)))
    elseif id == 0x028 and #original >= 10 and u32(original, 6) == p.id then
        E.trace_line(('in 0x028 your action, kind %d%s'):format(math.floor(original:byte(11) / 4) % 16, injected and ' (injected)' or ''))
    elseif id == 0x058 or id == 0x05C or id == 0x065 then
        E.trace_line(('in 0x%03X%s'):format(id, injected and ' (injected)' or ''))
    end
end)
windower.register_event('outgoing chunk', function(id, original, modified, injected, blocked)
    if not E.trace or not st then return end
    if id == 0x01A then E.trace_line(('out 0x01A what %s%s%s'):format(tostring(original:byte(11)), injected and ' (injected)' or '', blocked and ' BLOCKED' or ''))
    elseif id == 0x015 then return
    end
end)
windower.register_event('prerender', function()
    if not E.trace or not st then return end
    local p = windower.ffxi.get_player()
    if not p then return end
    local now = (p.target_locked and 'on' or 'off') .. ' status ' .. tostring(p.status)
    if now ~= E.trace_was then E.trace_was = now; E.trace_line('game: lock-on ' .. now .. ', shown as ' .. tostring(beast_now(me) or 'yourself')) end
end)

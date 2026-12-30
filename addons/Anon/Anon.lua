-- Anon: Copyright (c) 2026, Draylo. All rights reserved.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
_addon.name     = 'Anon'
_addon.author   = 'Draylo'
_addon.version  = '1.6.26'
_addon.commands = {'anon'}

--[[
  Other names for everyone, on your own screen: //anon turns it on and off. For streams, videos and screenshots.

  Only what's drawn changes; nothing is sent, and the game and the addons keep working with the real names:
    * chat log          - every line is changed as it's printed
    * other addons      - libs/anon_names.lua (loaded by libs/texts.lua and functions.lua) changes names as they're drawn
    * the game's own    - libs/_AnonNames9.dll keeps the names over heads, in the target bar and in the party list changed;
                          addons that ask the game for a name are still given the real one
    * window title      - libs/_AnonTitle2.dll puts the shown name in place of yours in this game window's title and taskbar
    * linkshells        - made-up names ("AzureTigers") in your bags, /check and linkshell messages, the message of the day hidden
                          (idea and words from Lili's WitnessProtection)
    * members list      - libs/_AnonList6.dll: the linkshell members list, while it's open
    * your gear         - //anon look: what the server says you're wearing is changed on the way in, as DressUp does
  //anon help lists the commands. Settings: data/<character>.lua, one file each.
  The idea of renaming everyone, and which messages carry names, come from Lili's WitnessProtection.
]]

pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off anon: Windower draws them)
local bit   = require('bit')
require('updatecheck')                          -- says when a newer version is out (//anon updates off: don't)
local names = require('anon_names')              -- the shared part: how a text is changed, and the list other addons read
local ontop = require('ontop')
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
local theme_names = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok',
    'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse',
    'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo',
    'mythril', 'tonberry'}

----------------------------------------------------------------------------- settings (one file per character)
local defaults = {x = 300, y = 200, scale = 1, theme = 'vanadiel', open = false, on = false,
    others = true,                               -- people who aren't in your party too
    titled = {},                                 -- (1.6.17) names this window's title has had, to take them out again
    stamp = 0,                                   -- (1.6.12) when the names last changed: the newest set wins between windows
    game = 'hold', v = 1,                        -- names the game draws: 'hold' | 'frame' (real ones can flash) | 'off'
    lx = 360, ly = 160, lscale = 1,              -- the look window
    hollow = false,                              -- its picture: helmets with nobody in them
    looks = {}, sets = {},                       -- character -> the armour that's shown; your saved looks, by name
    seed = 0,                                    -- the random names come from this and the real name, the same in every window
    names = {}, roll = {},                       -- chosen names; how often a random one was drawn again
    mine = {},                                   -- your characters, as they were seen
    ids = {},                                    -- your party and characters: their ids, so the party list gets real names back even after a reload
    party = {},                                  -- the server's last party message about each of them (hex), to put a real name back with
    lsitems = {},                                -- your linkshells and pearls in your bags: the server's message about each (hex)
    members = 'all'}                             -- the linkshell members list: 'all' | 'mine' (you and your characters) | 'off'
local st, me = nil, nil
local S, E, W = {}, {}, require('gui')           -- settings, names, window
local U = W.U

local function msg(s) windower.add_to_chat(207, '[Anon] ' .. s) end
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
local TAKEN = {}                                 -- words that mean something in commands: nobody can be called that
for w in ('on off here all me real random new menu list help check fix clear look game others theme size center sync demo toggle updates members watch raw invitetest'):gmatch('%a+') do TAKEN[w] = true end
function S.load()
    st = {}
    local fn = loadfile(DATA .. me .. '.lua')
    local ok, t = false, nil
    if fn then setfenv(fn, {}); ok, t = pcall(fn) end
    t = ok and type(t) == 'table' and t or {}
    for k, v in pairs(defaults) do
        if type(t[k]) == type(v) then st[k] = t[k] elseif type(v) == 'table' then st[k] = {} else st[k] = v end
    end
    if not themes[st.theme] then st.theme = defaults.theme end
    if st.game ~= 'frame' and st.game ~= 'off' or st.v < 2 and st.game == 'frame' then st.game = 'hold' end
    st.v = 2
    if st.seed == 0 then st.seed = E.new_seed() end
    for k, v in pairs(st.names) do if TAKEN[v:lower()] or TAKEN[k:lower()] then st.names[k] = nil end end
    st.mine[me] = true
    -- your other characters: the ones with a settings file in an addon of yours, even if they're not on now
    for _, a in ipairs({'Vanish', 'Libra', 'TimersPlus', 'InvSpacePlus', 'MiniMap'}) do
        pcall(function()
            for _, f in pairs(windower.get_dir(windower.windower_path .. 'addons/' .. a .. '/data/') or {}) do
                local n = tostring(f):match('^(%u%l+)%.lua$')
                if n and #n >= 3 and #n <= 15 then st.mine[n] = true end
            end
        end)
    end
end

----------------------------------------------------------------------------- making names
math.randomseed(os.time() + math.floor(os.clock() * 1000)); math.random()
function E.new_seed() return math.random(1, 2 ^ 30) end
local FIRST = {'Al', 'Ar', 'Bel', 'Bran', 'Cal', 'Cor', 'Dar', 'Del', 'El', 'Er', 'Fal', 'Fen', 'Gal', 'Gar', 'Hal', 'Hol', 'Il', 'Jar',
    'Jor', 'Kal', 'Ker', 'Lor', 'Lum', 'Mar', 'Mir', 'Nal', 'Nor', 'Ol', 'Or', 'Per', 'Pol', 'Ren', 'Ros', 'Sal', 'Sel', 'Tal', 'Tor',
    'Ul', 'Val', 'Ver', 'Wen', 'Wil', 'Yor', 'Zan', 'Zel'}
local MID = {'a', 'e', 'i', 'o', 'u', 'ia', 'ea'}
local ROOT = {'b', 'd', 'f', 'g', 'k', 'l', 'm', 'n', 'r', 's', 't', 'v', 'w', 'z', 'th', 'br', 'dr', 'st', 'nd', 'lm'}
local LAST = {'a', 'an', 'ar', 'el', 'en', 'eth', 'ia', 'in', 'ion', 'is', 'o', 'on', 'or', 'us', 'y'}
local BAD = {'anal', 'anus', 'arse', 'ass', 'coc', 'cum', 'dic', 'dik', 'fag', 'fuk', 'kik', 'naz', 'nig', 'penis', 'pis', 'poo', 'porn', 'rap', 'sex', 'shit', 'slut', 'tit', 'wank', 'whor', 'vag'}

-- Words that mean something in the game or in a sentence. Someone can be called Cure or Light, and those can't be swapped
-- wherever they stand.
local COMMON = [[the and you your for are not but all any can was his her its our out who how why what when where with this that
    from have has had will just like need want come here there they them then than very good nice thanks thank please sorry hello hey
    yes yeah okay lol inv invite party alliance raid pop pull heal tank healer support dps main sub job jobs level master merit
    points point help back wait stop ready start attack attacks casts uses hits misses gains loses readies defeats takes target
    mob mobs name names time day hour min sec total left right top bottom open close show hide save load reload reset next prev
    north south east west red blue green yellow black white gold silver light dark fire ice wind earth water thunder lightning
    moon sun star rain snow none off set sets list lists map maps zone home moogle auto manual follow following mirroring new old
    damage defense accuracy evasion magic spell spells ability abilities item items weapon skill armor empty full max low high
    mon tue wed thu fri sat sun chaos hope love king queen angel devil demon dragon wolf cat dog bear lion tiger bird]]
local words
local function is_word(n)
    if not words then
        words = {}
        for w in COMMON:gmatch('%a+') do words[w] = true end
        local ok, res = pcall(require, 'resources')
        if ok then
            for _, r in ipairs({'spells', 'job_abilities', 'weapon_skills', 'buffs', 'jobs', 'zones', 'skills', 'elements', 'days', 'weather'}) do
                pcall(function()
                    for _, e in pairs(res[r]) do
                        for w in tostring(e.en or e.english or ''):gmatch('%a%a%a+') do words[w:lower()] = true end
                    end
                end)
            end
        end
    end
    return words[n:lower()] or false
end

local function maker(text)                       -- the same numbers every time for the same text
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 2147483647 end
    return function(n) h = (h * 16807) % 2147483647; return math.floor(h / 2147483647 * n) + 1 end
end
local function make(real, try)                   -- about as long as the real one, so it fits where that did
    local r = maker(st.seed .. '/' .. real .. '/' .. (st.roll[real] or 0) .. '/' .. try)
    r(2); r(2)
    local want = math.max(try > 60 and 6 or 4, math.min(9, #real))
    local s = FIRST[r(#FIRST)]
    while #s < want - 2 do s = s .. MID[r(#MID)] .. ROOT[r(#ROOT)] end
    if #s < want then s = s .. (s:find('[aeiou]$') and ROOT[r(14)] or LAST[r(#LAST)]) end
    return s:sub(1, want)
end
local function fits(s, real)
    if s == real or names.map[s] or E.seen[s] or (names.back[s] and names.back[s] ~= real) or is_word(s) then return false end
    local l = s:lower()
    for _, b in ipairs(BAD) do if l:find(b, 1, true) then return false end end
    for k, v in pairs(st.names) do if v == s and k ~= real then return false end end
    return not s:find('[^aeiouy][^aeiouy][^aeiouy][^aeiouy]')
end

----------------------------------------------------------------------------- who is called what
E.seen, E.kind, E.count = {}, {}, 0              -- every real name we know; o = your character, p = party, n = anyone
E.mates, E.ids = {}, {}
local function valid(n) return type(n) == 'string' and #n >= 3 and #n <= 15 and n:find('^%u%l+$') ~= nil end
local function titled(n) return (n or ''):sub(1, 1):upper() .. (n or ''):sub(2):lower() end

function E.write(all)                            -- the list other addons read
    local p = names.path(me)
    if not p or not E.live then return end
    local head = ('%08d %010d %d %d\n'):format(E.epoch % 100000000, os.time(), (E.dll or not E.why) and st.game ~= 'off' and 1 or 0, st.on and 1 or 0)
    E.up = E.up or os.clock()
    E.wrote = os.clock()
    local function each(path)
        local f = not all and io.open(path, 'r+b')
        if f then
            f:write(head); f:seek('end', 0); f:write(table.concat(E.add))
        else
            f = io.open(path, 'wb')
            if not f then return end
            f:write(head); f:write(table.concat(E.lines))
        end
        f:close()
    end
    each(p)
    if st.game ~= 'off' and names.map[me] then each(names.path(names.map[me][1])) end     -- (an addon loaded now may read that as your name)
    E.add = {}
end
function E.unwrite()
    for _, n in ipairs({me, names.map[me] and names.map[me][1]}) do
        local p = names.path(n)
        if p then os.remove(p) end
    end
end
-- (1.6.15) The real name for an id, as the server or your own characters said it: one id is one character. A name read from
-- the game's memory with that id but another name (old shown names left in the party list) is not a person of its own.
function E.real_of(id, n)
    if not id then return nil end
    for r, v in pairs(st.ids) do if v == id and r ~= n and (st.mine[r] or st.party[r]) then return r end end
end
function E.tidy_ids()                            -- old shown names kept as people before 1.6.15: gone
    for n, id in pairs(st.ids) do
        if not st.mine[n] and not st.party[n] and E.real_of(id, n) then st.ids[n] = nil; S.later() end
    end
end
-- (1.6.15) whose chosen name this is: known even when that character isn't on the list now (away, in another zone)
function E.chosen_of(n)
    n = titled(n)
    for r, v in pairs(st.names) do if v == n then return r end end
end
function E.learn(n, kind, id)
    if not st or not (st.on or E.standing) or not valid(n) then return end
    E.given[n] = nil                                                      -- (someone is really called that)
    if id and id > 0 and id < 0x1000000 and not st.mine[n] and not st.party[n] then n = E.real_of(id, n) or n end
    if names.back[n] and st.names[names.back[n]] == n then return end     -- a name you chose: it's yours, whoever else has it
    if E.chosen_of(n) and not st.mine[n] and not st.party[n] then return end   -- (also when its owner isn't on the list now)
    if kind == 'n' and st.mine[n] then kind = 'o' end
    if id and id > 0 and id < 0x1000000 then
        E.ids[n] = id
        if kind ~= 'n' and st.ids[n] ~= id then st.ids[n] = id; S.later() end
    end
    local had = E.kind[n]
    if had and (had == kind or had == 'o' or (had == 'p' and kind == 'n')) and (E.sent[n] or 0) == (E.ids[n] or 0) then return end
    if kind == 'n' and not st.others and not st.names[n] then return end
    if not had then
        E.seen[n], E.count = true, E.count + 1
        local clash = not names.wide[n] and names.back[n] or nil              -- someone really has a name we gave away: that one gets another
        if clash then st.roll[clash] = (st.roll[clash] or 0) + 1; S.later(); E.rebuild = true end
    end
    E.kind[n] = had == 'o' and 'o' or had == 'p' and kind == 'n' and 'p' or kind
    local shown = st.names[n] or names.map[n] and names.map[n][1]
    if not shown then
        for try = 1, 200 do
            shown = make(n, try)
            if fits(shown, n) then break end
        end
    end
    local mark = E.kind[n] == 'o' and 'o' or is_word(n) and 'w' or 'n'
    if not names.map[n] or names.map[n][2] ~= mark or names.map[n][1] ~= shown then
        if names.map[n] then E.rebuild = true else names.add(n, shown, mark) end
        E.given[shown] = n
        if #shown > #n then E.given[shown:sub(1, #n)] = n end
        local line = n .. ' ' .. shown .. ' ' .. mark .. '\n'
        E.lines[#E.lines + 1] = line; E.add[#E.add + 1] = line
        if kind ~= 'n' then E.hurry = true end
    end
    if st.mine[n] and E.ids[n] and E.told[n] ~= E.ids[n] then     -- (1.6.23) the other addons know your characters' ids
        local line = '@' .. E.ids[n] .. ' ' .. n .. '\n'
        E.told[n] = E.ids[n]; E.lines[#E.lines + 1] = line; E.add[#E.add + 1] = line
    end
    E.sent[n] = E.ids[n] or 0
    if E.dll then E.dll.set(n, shown, E.kind[n] ~= 'n' and E.ids[n] or 0) end
    W.dirty = true
end
-- (1.6.15) A name read from the game's memory, not said by the server. It can be one we gave: an older one, or a chosen one the
-- game cut to the real name's length ("Pris" for a four-letter name shown as Prishe). That's still them, not a new person who
-- gets a name of their own. Someone the server says is really called that is learned from its messages as always.
E.given, E.told = {}, {}
function E.typed_back(n) return not names.wide[n] and names.back[n] or nil end     -- (a name you type: only a whole one, or a stranger could be meant)
function E.owner_of(n, id)
    if E.kind[n] or st.mine[n] or st.party[n] then return n end
    if names.wide[n] then return id and id == E.ids[names.back[n]] and names.back[n] or n end
    if names.back[n] then return names.back[n] end
    for r, v in pairs(st.names) do if v == n or #v > #r and v:sub(1, #r) == n then return r end end
    return E.given[n] or n
end
function E.learn_seen(n, kind, id, mob) if valid(n) then n = E.owner_of(n, id or mob); local g = E.given[n]; E.learn(n, kind, id); E.given[n] = g end end
-- (1.6.23) Off, and still a shown name (whole or cut short) on someone in your party or on one of your characters: the game copied it
-- after everything had been put right. Looked at every 2 seconds; the id says whose it is, and then the names are put right once more.
function E.leftover()
    if st.on or st.game == 'off' or not E.live then return false end
    local who = {}
    for r, id in pairs(E.ids) do if st.mine[r] or st.party[r] then who[id] = r end end
    local function wrong(n, id)
        local r = id and who[id]
        return r and n and n ~= r and names.back[n] == r
    end
    for _, q in pairs(windower.ffxi.get_party() or {}) do
        if type(q) == 'table' and q.name and (wrong(q.name, q.mob and q.mob.id) or q.mob and wrong(q.mob.name, q.mob.id)) then return true end
    end
    for r in pairs(st.mine) do
        local m = E.ids[r] and windower.ffxi.get_mob_by_id(E.ids[r])
        if m and wrong(m.name, m.id) then return true end
    end
    return false
end
function E.watch_left(now)
    if now < (E.left_at or 0) then return end
    E.left_at = now + 2
    if not E.leftover() then E.left_tries = 0; return end
    E.left_tries = (E.left_tries or 0) + 1
    if E.left_tries <= 5 then E.mends = 0; E.mend() end    -- (it takes a moment, so not over and over if it can't be helped)
end
-- (1.6.16) A name chosen by typing someone's shown name could be kept for that shown name, as if it were a real one. The random
-- names can be worked out again from the seed, so it's known whose it was: the chosen name goes to them.
function E.tidy_names()
    local wrong
    for k in pairs(st.names) do if not st.mine[k] and not st.party[k] and not st.ids[k] then wrong = true end end
    if not wrong then return end
    local mine = {}
    for r in pairs(st.mine) do mine[#mine + 1] = r end
    table.sort(mine)
    for _, r in ipairs(mine) do
        local roll = st.roll[r]
        for i = 0, math.min(roll or 0, 200) do
            st.roll[r] = i
            for try = 1, 5 do
                local k = make(r, try)
                local new = st.names[k]
                if new and not st.mine[k] and not st.party[k] and not st.ids[k] then
                    st.names[k] = nil; S.later()
                    if not st.names[r] then st.names[r] = new end
                end
            end
        end
        st.roll[r] = roll
    end
end
function E.start_list()                          -- from the top: everyone gets their name again
    local old = E.kind
    names.clear()
    E.kind, E.sent, E.lines, E.add, E.count, E.rebuild, E.told = {}, {}, {}, {}, 0, nil, {}
    E.epoch = ((E.epoch or os.time()) + 1) % 100000000
    if E.dll then E.dll.clear() end
    -- your characters first and in order, so every window gives them the same names
    local l = {}
    for n in pairs(st.mine) do l[#l + 1] = {1, n, 'o'} end
    for n in pairs(st.names) do l[#l + 1] = {2, n, 'n'} end
    for n, k in pairs(old) do l[#l + 1] = {k == 'p' and 3 or 4, n, k} end
    table.sort(l, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
    for _, q in ipairs(l) do E.learn(q[2], q[3]) end
    E.rebuild, E.whole = nil, true
    if E.dll then E.dll.apply() end              -- (no frame in between with the real ones)
end
local function u32(d, at) local a, b, c, e = d:byte(at, at + 3); return a + b * 256 + c * 65536 + e * 16777216 end
local function truth(n) return names.back[n] or n end      -- (what the game says now can be a name we gave; only the server's word is final)
function E.around()                              -- your party, and who you're looking at
    for _, m in pairs(windower.ffxi.get_party() or {}) do
        if type(m) == 'table' and m.name then
            local id = m.mob and m.mob.id
            if not (m.mob and (m.mob.is_npc or id and id >= 0x1000000)) then E.learn_seen(m.name, 'p', id) end     -- (not trusts)
        end
    end
    local t = windower.ffxi.get_mob_by_target('t')
    if t and t.id < 0x1000000 then E.learn_seen(t.name, 'n', nil, t.id); E.hurry = true end
end
function E.everyone()                            -- all players in sight (once, when it's turned on)
    for i = 0x400, 0x6FF do
        local m = windower.ffxi.get_mob_by_index(i)
        if m and m.name then E.learn_seen(m.name, 'n', nil, m.id) end
    end
end

-- messages from the server with someone's name in them: where it is
local AT = {[0x017] = {0x08}, [0x027] = {0x20, 0x40}, [0x070] = {0x1E}, [0x078] = {0x0E}, [0x079] = {0x1D}, [0x0CA] = {0x80}, [0x0CC] = {0x8C},
    [0x0D3] = {0x16, 0x26}, [0x0DC] = {0x0C}, [0x106] = {0x08}, [0x107] = {0x04}, [0x108] = {0x10}, [0x109] = {0x10}, [0x10A] = {0x0A}, [0x009] = {0x15}}
local function put_name(d, at, n)                -- the name at the end of a message, with the length in its header put right
    d = d:sub(1, at) .. n .. '\0'
    d = d .. ('\0'):rep(-#d % 4)
    return d:sub(1, 1) .. string.char(math.floor(#d / 4) * 2 % 256) .. d:sub(3)
end
----------------------------------------------------------------------------- linkshells
-- (1.6.5) Linkshell names give you away as much as your own name: while it's on, a linkshell is shown with a made-up name like
-- "AzureTigers" in your bags, in /check and in linkshell messages, and its message of the day is hidden. The idea and the
-- colour and animal words are from Lili's WitnessProtection. The name is worked out from the real one, the same in every window.
local LS_A = {'Yellow', 'Green', 'Purple', 'Rose', 'Azure', 'Red', 'Violet', 'Blue', 'Alabaster', 'Amber', 'Black', 'Bronze', 'Carmine',
    'Charcoal', 'Copper', 'Crimson', 'Desert', 'Emerald', 'Iron', 'Heliotrope', 'Honeydew', 'Iceberg', 'Indigo', 'Ivory', 'Lemon',
    'Liberty', 'Lilac', 'Mauve', 'Mint', 'Peachy', 'Platinum', 'Saffron', 'Shamrock', 'Snow', 'Teal', 'Tomato', 'Vanilla', 'Xanthic',
    'PolkaDot', 'Rainbow', 'Lime', 'Golden', 'Cerise', 'Pink', 'Bicolor', 'Scarlet', 'Blonde', 'Evergreen'}
local LS_B = {'Rats', 'Oxen', 'Tigers', 'Rabbits', 'Dragons', 'Snakes', 'Horses', 'Goats', 'Monkeys', 'Roosters', 'Dogs', 'Pigs',
    'Antelopes', 'Deer', 'Salmons', 'Cats', 'Spiders', 'Bats', 'Bugbears'}
local LS_CHARS = '`abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'      -- 6 bits a letter: 0 = `, 1-26 = a-z, 27-52 = A-Z
function E.ls_read(b)                            -- packed bytes -> the name
    local bits = {}
    for i = 1, #b do local c = b:byte(i); for k = 7, 0, -1 do bits[#bits + 1] = math.floor(c / 2 ^ k) % 2 end end
    local out = {}
    for i = 1, #bits - 5, 6 do
        local v = 0
        for k = 0, 5 do v = v * 2 + bits[i + k] end
        if v == 0 or v > 52 then break end
        out[#out + 1] = LS_CHARS:sub(v + 1, v + 1)
    end
    return table.concat(out)
end
function E.ls_pack(name, size)                   -- the name -> exactly size bytes, as the game packs it
    local bits = {}
    local function put(v) for k = 5, 0, -1 do bits[#bits + 1] = math.floor(v / 2 ^ k) % 2 end end
    for i = 1, #name do put(LS_CHARS:find(name:sub(i, i), 1, true) - 1) end
    put(#name % 4 == 2 and 60 or 63)
    local out = {}
    for i = 1, #bits, 8 do
        local v = 0
        for k = 0, 7 do v = v * 2 + (bits[i + k] or 0) end
        out[#out + 1] = string.char(v)
    end
    local s = table.concat(out)
    return (s .. ('\0'):rep(size)):sub(1, size)
end
function E.ls_name(real)                         -- a made-up name for a linkshell, the same every time for the same one
    if real == '' then return nil end
    for try = 0, 20 do
        local m = maker(st.seed .. '/ls/' .. real .. '/' .. try)
        local n = LS_A[m(#LS_A)] .. LS_B[m(#LS_B)]
        if #n <= 19 and n ~= real then return n end
    end
end
function E.ls_swap(d, at, size)                  -- the packed name at 'at' (counted from 1) in a message, given a made-up one
    if #d < at + size - 1 then return d end
    local real = E.ls_read(d:sub(at, at + size - 1))
    if not real:find('^%a%a%a') then return d end
    local fake = E.ls_name(real)
    if not fake then return d end
    return d:sub(1, at - 1) .. E.ls_pack(fake, size) .. d:sub(at + size)
end
local LS_HIDDEN = '(Linkshell message hidden by Anon)'
function E.linkshells(id, d)
    if id == 0x0CC and #d >= 0xAB then           -- a linkshell's message of the day: hidden, and its name made up
        d = d:sub(1, 8) .. (LS_HIDDEN .. ('\0'):rep(128)):sub(1, 128) .. d:sub(0x89)
        return E.ls_swap(d, 0x9D, 15)
    elseif id == 0x0C9 and #d >= 0x20 and d:byte(0x0B) == 0x01 then return E.ls_swap(d, 0x11, 16)     -- /check: their linkshell
    elseif id == 0x020 and #d >= 0x29 then       -- a linkshell, pearlsack or linkpearl in your bags
        local item = d:byte(0x0D) + d:byte(0x0E) * 256
        if item >= 513 and item <= 528 and d:byte(0x12 + 8) ~= 0 then return E.ls_swap(d, 0x12 + 9, 15) end
    end
    return d
end
local function hex(s) return (s:gsub('.', function(c) return ('%02X'):format(c:byte()) end)) end
local function unhex(h) return type(h) == 'string' and #h % 2 == 0 and h:find('^%x+$') and (h:gsub('%x%x', function(x) return string.char(tonumber(x, 16)) end)) or nil end
-- shown again when it's turned on or off (kept in the settings file, so also after a reload), but only if that slot still holds
-- that same linkshell or pearl: never a picture of something that's no longer there
function E.ls_again()
    for key, h in pairs(st.lsitems) do
        local d = unhex(h)
        local bag, slot = key:match('^(%d+)/(%d+)$')
        local it = d and #d >= 0x29 and bag and windower.ffxi.get_items(tonumber(bag), tonumber(slot))
        if it and it.id == d:byte(0x0D) + d:byte(0x0E) * 256 and it.id >= 513 and it.id <= 528 then
            windower.packets.inject_incoming(0x020, d)
        else st.lsitems[key] = nil; S.later() end
    end
end
windower.register_event('incoming chunk', function(id, original, d, injected, blocked)
    if st and id == 0x020 and not injected and #original >= 0x29 then
        local item = original:byte(0x0D) + original:byte(0x0E) * 256
        local key = original:byte(0x0F) .. '/' .. original:byte(0x10)
        local was = st.lsitems[key]
        if item >= 513 and item <= 528 then st.lsitems[key] = hex(original) else st.lsitems[key] = nil end
        if was ~= st.lsitems[key] then S.later() end
    end
    -- (1.6.21) everyone's HP, MP and TP as the server said them last (0x0DD, 0x0DF), for party_names
    if not injected and (id == 0x0DD and #original >= 0x20 or id == 0x0DF and #original >= 0x18) then
        local at = id == 0x0DD and 0x1E or 0x17
        E.vitals[u32(original, 5)] = {original:sub(9, 20), original:sub(at, at + 1)}
    end
    if st and id == 0x0DD and not injected and #original > 0x2A then          -- party ids, also while off (for putting real names back)
        local who, n = u32(original, 5), original:match('^%u%l+', 0x29)
        if n and who > 0 and who < 0x1000000 then
            if st.ids[n] ~= who then st.ids[n] = who; S.later() end
            for k, v in pairs(st.ids) do if v == who and k ~= n and not st.mine[k] then st.ids[k] = nil; st.party[k] = nil; S.later() end end
            if not st.party[n] then S.later() end
            st.party[n] = (original:gsub('.', function(c) return ('%02X'):format(c:byte()) end))
        end
    end
    if not st or not st.on or blocked then return end
    local was = d
    if id == 0x0CC or id == 0x0C9 or id == 0x020 then d = E.linkshells(id, d) end
    if id == 0x00D then
        local n = #d > 0x5C and bit.band(d:byte(0x0B), 8) ~= 0 and d:match('^%a+', 0x5B)
        if n then
            n = names.back[n] and injected and names.back[n] or n
            if u32(d, 5) < 0x1000000 then E.learn(n, 'n') end
        end
        d = E.dress(id, d, injected, n, original)
        if n and E.held() and names.map[n] then d = put_name(d, 0x5A, names.map[n][1]) end
    elseif id == 0x0DD then
        local who, n = u32(d, 5), d:match('^%a+', 0x29)
        if who > 0 and who < 0x1000000 and n then
            E.learn(n, 'p', who)
            if E.held() and names.map[n] then d = put_name(d, 0x28, names.map[n][1]) end
        end
    elseif id == 0x051 or id == 0x00A then d = E.dress(id, d, injected, me, original)
    elseif AT[id] then
        for _, at in ipairs(AT[id]) do
            local n = d:match('^%a+', at + 1)
            if n and (id ~= 0x009 or d:find('^%a+%f[%z]', at + 1)) then E.learn(n:sub(1, 15), 'n') end
        end
    end
    if d ~= was then return d end
end)
windower.register_event('outgoing chunk', function(id, original, d, injected, blocked)
    if not st or not st.on or blocked then return end
    if id == 0x0B6 then E.learn((d:match('^%a+', 7) or ''):sub(1, 15), 'n')      -- a tell you send
    elseif id == 0x071 or id == 0x077 then       -- kick, or pass the lead: the party menu takes the name it shows
        local at = id == 0x071 and 0x0C or 0x04
        local n = names.back[d:match('^%a+', at + 1) or '']
        if n then return d:sub(1, at) .. n .. ('\0'):rep(16 - #n) .. d:sub(at + 17) end
    end
end)

----------------------------------------------------------------------------- gear: what you seem to wear
-- A look is five model numbers, 'head.body.hands.legs.feet' (0 = leave that one as it is). The server's messages about
-- your (or your other characters') gear get those numbers. Six more can follow: kind and number for main, sub and ranged
-- (kind 0 = leave it as it is, 97 = not in the list, 98 = empty). Any weapon can be shown; how you swing depends on the real one.
local SLOTS = {'head', 'body', 'hands', 'legs', 'feet'}
local ARMS = {'main', 'sub', 'ranged'}
local TWO = {[4] = true, [6] = true, [7] = true, [8] = true, [10] = true, [12] = true}      -- kinds that need both hands
local function items()                           -- which piece has which number (looks.lua; only read when it's needed)
    if not E.data then local ok, t = pcall(require, 'looks'); E.data = ok and type(t) == 'table' and t or {sets = {}, types = {}} end
    return E.data
end
local function kind(slot, n) return n > 0 and (items().types[slot] or {})[n] or 0 end
local MODELS = {[0x051] = 6, [0x00A] = 0x46, [0x00D] = 0x4A}                    -- where the head's number is
E.worn = {}                                      -- the real numbers, as last heard
local function u16(d, at) local a, b = d:byte(at, at + 1); return a + b * 256 end
local function parts(look) local t = {}; for n in (look or ''):gmatch('%d+') do t[#t + 1] = tonumber(n) end return t end
function E.dress(id, d, injected, name, original)
    local at = MODELS[id]
    if #d < at + 16 or id == 0x00D and bit.band(d:byte(0x0B), 0x10) == 0 then return d end
    if id == 0x00D and not name then             -- gear without a name: whose is it?
        local m = windower.ffxi.get_mob_by_index(u16(d, 9))
        name = m and m.id == u32(d, 5) and truth(m.name) or nil
    end
    if not name or u16(d, at + 15) == 0xFFFF then return d end                  -- (0xFFFF: someone playing a monster)
    local was = original and #original >= at + 16 and original:sub(at - 1, at + 16) or d:sub(at - 1, at + 16)      -- face, race, then eight numbers
    if not injected and st.mine[name] then E.worn[name] = was end
    -- DressUpPlus (or another addon like it) dressed this one already: its look stays, the name is still ours
    if d:sub(at - 1, at + 16) ~= was or id == 0x051 and d:sub(0x17, 0x18) == 'DU' then return d end
    local look = st.looks[name]
    if not look then return d end
    return E.mix(d, at, look)
end
function E.mix(d, at, look)                      -- the numbers from a look, over the real ones
    local o, p = {}, parts(look)
    for i = 1, 8 do
        local n = p[i] or 0
        local on = n > 0
        if i > 5 then
            local k = p[i * 2 - 6] or 0          -- 6, 7 | 8, 9 | 10, 11
            n, on = p[i * 2 - 5] or 0, k > 0
            if i == 7 and not on and (p[6] or 0) > 0 then      -- another main weapon, and nothing said about the other hand
                if p[6] == 1 then n, on = p[7], true           -- hand-to-hand: one on each
                elseif TWO[p[6]] or kind('main', u16(d, at + 11) % 0x1000) == 1 then n, on = 0, true end
            end
        end
        o[i] = on and string.char(n % 256, math.floor(n / 256) + i * 16) or d:sub(at + i * 2 - 1, at + i * 2)
    end
    local new = table.concat(o)
    return d:sub(1, at) .. new .. d:sub(at + #new + 1)
end
local function wearing()                         -- your real numbers now
    if E.worn[me] then return E.worn[me] end
    local p = windower.ffxi.get_player()
    local m = p and windower.ffxi.get_mob_by_index(p.index or -1)
    if not m or not m.models or not m.models[9] or not m.race then return nil end
    local s = string.char(m.models[1] % 256, m.race % 256)
    for i = 2, 9 do local v = m.models[i] % 0x1000 + (i - 1) * 0x1000; s = s .. string.char(v % 256, math.floor(v / 256)) end
    return s
end
-- face and gear as they'd look, for the picture: {race, face, head, body, hands, legs, feet, main, other hand, ranged}. look nil: the real gear
function E.numbers(who, look, demo)
    local w = demo and string.char(2, 2, 0, 16, 0, 32, 0, 48, 0, 64, 0, 80, 0, 96, 0, 112, 0, 128) or who == me and wearing() or E.worn[who]
    if not w or #w < 18 then return nil end
    if look then w = E.mix(w, 2, look) end
    local t = {w:byte(2), w:byte(1)}
    if t[1] < 1 or t[1] > 8 then return nil end
    for i = 1, 8 do t[i + 2] = u16(w, 1 + i * 2) % 0x1000 end
    return t
end
function E.redress(others)                       -- show it now, not at the next change of gear
    if not E.worn[me] then E.worn[me] = wearing() end
    local w = E.worn[me]
    if w then windower.packets.inject_incoming(0x051, E.dress(0x051, '\81\12\0\0' .. w .. '\0\0', true, me)) end
    if not others then return end
    -- your other characters near you: ask the server for them again, as the game does when it meets someone
    for i = 0x400, 0x6FF do
        local m = windower.ffxi.get_mob_by_index(i)
        local n = m and m.name and truth(m.name)
        if n and n ~= me and st.mine[n] and st.looks[n] ~= (E.was_dressed or {})[n] then
            windower.packets.inject_outgoing(0x016, '\22\4\0\0' .. string.char(i % 256, math.floor(i / 256)) .. '\0\0')
        end
    end
    E.was_dressed = {}
    for n, l in pairs(st.looks) do E.was_dressed[n] = l end
end
function E.held() return E.dll and E.deep and st.game == 'hold' end

----------------------------------------------------------------------------- the chat log, and what you type
windower.register_event('incoming text', function(original, modified, mode, modified_mode, blocked)
    if blocked or not st or not st.on then return end
    if E.watch and (original:find('[Anon] typed:', 1, true) or original:find('[Anon]   ', 1, true)) then return end     -- (//anon watch shows the real names it sends)
    local s = names.change(modified, true)
    if s ~= modified then return s end
end)
-- A name you read on screen works in commands: //anon doesn't get in the way of /tell, /check, /ma ... <name>.
-- Only the place where the name goes is looked at, never the words you say.
-- The name as the game knows it right now: the shown one while it's held in the game's memory near you or in your party,
-- else the real one (a word that isn't anyone's name stays as it is).
function E.as_game(typed)
    local n = titled(typed)
    local r = E.chosen_of(n) or E.typed_back(n) or n
    local m = names.map[r]
    local shown = m and m[1] ~= r and m[2] ~= 'w' and m[1] or nil
    if not shown or not E.held() then return r ~= n and r or names.back[n] and r or typed end
    local function here(x)
        local mob = windower.ffxi.get_mob_by_name(x)
        if mob and not mob.is_npc then return true end
        for _, p in pairs(windower.ffxi.get_party() or {}) do if type(p) == 'table' and p.name == x then return true end end
    end
    -- (1.6.15) the real name, whatever else: it goes back into the game's memory while the game reads this command, everywhere the
    -- helper holds the shown one (the game also looks people up in tables kept by id, where the shown name is held too)
    local function real_now()
        if E.dll and E.dll.release then E.dll.release(r, 0); E.watch_note = ' (real name put back for this command)' end
        if r:lower() == typed:lower() then return typed end      -- (only the capitals differ: the line goes on as typed)
        return r
    end
    if here(r) then return real_now() end
    if here(shown) then
        -- a shown name longer than the real one: the game keeps it cut to the real length where it looks people up, and
        -- finds them by neither name (tested in game). So the real name goes back into the game's memory just while it reads
        -- this command, and is hidden again before the next picture is drawn.
        if #shown > #r and E.dll then
            E.watch_note = ' (real name put back for this command)'
            if E.dll.release then E.dll.release(r, 0)  -- (back before the next frame is drawn, by the helper itself)
            else E.dll.set(r, r, 0); E.unhide = E.unhide or {}; E.unhide[r] = true end
            return r
        end
        return shown
    end
    return real_now()
end
local SECOND = {tell = true, t = true, invite = true, pcmd = true, partycmd = true, acmd = true, alliancecmd = true, lcmd = true}
local LASTW = {ma = true, magic = true, ja = true, jobability = true, ws = true, weaponskill = true, ra = true, range = true, shoot = true,
    item = true, pet = true, so = true, song = true, nin = true, ninjutsu = true, ta = true, target = true, targetnpc = true, assist = true, as = true,
    follow = true, check = true, c = true, attack = true, a = true, blockhelp = true, trade = true, bazaar = true}
-- (1.6.22) Spells and abilities on someone near you go by their id: the game (and GearSwap) take that as a target, and then it
-- doesn't matter which name the game has for them at that moment. A raise by name could find nobody.
local BYID = {ma = true, magic = true, ja = true, jobability = true, so = true, song = true, nin = true, ninjutsu = true}
function E.near_id(typed)
    local n = titled(typed)
    local r = E.chosen_of(n) or E.typed_back(n) or n
    local m = names.map[r]
    if not m or m[1] == r then return nil end
    local id = E.ids[r]
    local mob = id and windower.ffxi.get_mob_by_id(id) or windower.ffxi.get_mob_by_name(m[1]) or windower.ffxi.get_mob_by_name(r)
    if mob and mob.id and mob.id > 0 and mob.id < 0x1000000 and not mob.is_npc and mob.valid_target then return mob.id end
end
-- (1.6.15) An invite to someone who isn't near: the game first asks for them by name and compares the answer, and only then
-- sends the invite, 0.7 to 1 second later (measured with //anon invitetest). While it waits, the name is in its memory, and
-- hiding it there made it never send. So that one real name is left alone until the invite has gone, 6 seconds at most.
-- Not over heads or in the members list: those stay changed (tested in game: the invite goes out all the same).
function E.invite_open(r)
    if not (E.dll and E.dll.release) then return end
    if E.opened and E.opened.name ~= r then E.invite_close() end
    E.dll.release(r, 600)
    E.opened = {name = r, till = os.clock() + 6}
end
function E.invite_close()
    local o = E.opened
    E.opened = nil
    if o and E.dll and E.dll.release then E.dll.release(o.name, 1) end         -- (one frame more, then it's hidden again)
end
windower.register_event('outgoing chunk', function(id) if id == 0x06E and E.opened then E.opened.till = 0 end end)
windower.register_event('prerender', function()
    local o = E.opened
    if not o then return end
    if os.clock() >= o.till then E.invite_close() end
end)
function E.out_text(original, modified, blocked)
    if blocked or not st or modified:sub(1, 1) ~= '/' then return end
    local cmd = (modified:match('^/(%a+)') or ''):lower()
    if not st.on then
        -- (1.6.15) off: the game has the real names again, but a name you chose still works in /tell, /invite, /pcmd...
        if not SECOND[cmd] then return end
        local chosen = E.chosen_of
        local s = modified:gsub('^(/%a+%s+)(%a+)', function(a, n) local r = chosen(n); if r then return a .. r end end)
        if cmd ~= 't' and cmd ~= 'tell' then s = s:gsub('^(/%a+%s+%a+%s+)(%a+)%s*$', function(a, n) local r = chosen(n); if r then return a .. r end end) end
        if s ~= modified then return s end
        return
    end
    local function real(n) return E.chosen_of(n) or E.typed_back(titled(n)) end
    local s = modified
    if SECOND[cmd] then
        if cmd == 't' or cmd == 'tell' or cmd == 'lcmd' then   -- (the server finds the person: the real name)
            s = s:gsub('^(/%a+%s+)(%a+)', function(a, n) if real(n) then return a .. real(n) end end)
        else
            -- /pcmd kick, leader...: the game looks for the person near you and in your
            -- party itself, and while names are held it only knows the shown one there. So: the name the game has now.
            local n = cmd == 'invite' and modified:match('^/%a+%s+(%a+)%s*$') or modified:match('^/%a+%s+[Aa][Dd][Dd]%s+(%a+)%s*$')
            if n then                                -- an invite: always the real name, near or away (see invite_open)
                local r = real(n) or titled(n)
                E.invite_open(r)
                return r:lower() ~= n:lower() and (modified:gsub('%a+%s*$', r)) or nil
            end
            local function ask(n) local w = E.as_game(n); return w ~= n and w or nil end
            s = s:gsub('^(/%a+%s+)(%a+)', function(a, n) local w = ask(n); if w then return a .. w end end)
            s = s:gsub('^(/%a+%s+%a+%s+)(%a+)%s*$', function(a, n) local w = ask(n); if w then return a .. w end end)
        end
    elseif LASTW[cmd] then
        s = s:gsub('(%s)(%a+)(%s*)$', function(a, n, z)
            -- (held: the game itself only knows the other name)
            local id = E.held() and BYID[cmd] and E.near_id(n)
            if id then E.watch_note = ' (by id)'; return a .. id .. z end
            if E.held() then local w = E.as_game(n); return w ~= n and a .. w .. z or nil end
            if real(n) then return a .. real(n) .. z end
        end)
    end
    if s ~= modified then return s end
end
-- //anon watch: what becomes of an invite, on both sides, also while Anon is off. It only looks, and changes nothing.
function E.trace_say(t) local x = E.traced; if E.test then E.test_log(t) elseif x and x.to == me then msg(t) elseif x then windower.send_ipc_message('anon|trace|' .. x.to .. '|' .. t) end end
function E.trace_state()
    local n, pool = 0, 0
    local p, i = windower.ffxi.get_party() or {}, windower.ffxi.get_items() or {}
    for k = 0, 5 do if p['p' .. k] then n = n + 1 end end
    for _ in pairs(i.treasure or {}) do pool = pool + 1 end
    return ('  %s: Anon %s, zone %s, party of %d%s, %d in the treasure pool'):format(me, st.on and 'on' or 'off', tostring((windower.ffxi.get_info() or {}).zone), n,
        p.party1_leader and (p.party1_leader == (windower.ffxi.get_player() or {}).id and ' (leader)' or ' (not the leader)') or '', pool)
end
function E.trace_start(line)
    local c, w = line:match('^/(%a+)'), line:match('(%a+)%s*$')
    if not (E.watch and st and c and w) then return end
    c = c:lower()
    if not (c == 'invite' or (c == 'pcmd' or c == 'partycmd' or c == 'acmd') and line:lower():find('^/%a+%s+add%s')) then return end
    if E.traced and E.traced.at and os.clock() - E.traced.at < 1 then return end      -- (the same line, sent again)
    w = E.chosen_of(w) or E.typed_back(titled(w)) or titled(w)
    E.traced = {to = me, at = os.clock(), till = os.clock() + 8}
    msg(E.trace_state()); windower.send_ipc_message('anon|trace?|' .. me .. '|' .. w)
end
windower.register_event('outgoing chunk', function(id, d)
    local x = E.traced
    if not x or not st or os.clock() > x.till or id == 0x015 then return end
    if id == 0x06E and #d >= 12 then
        E.trace_say(('  %s: INVITE SENT to id %d (index %d)'):format(me, d:byte(5) + d:byte(6) * 256 + d:byte(7) * 65536 + d:byte(8) * 16777216, d:byte(9) + d:byte(10) * 256))
    elseif id == 0x074 then E.trace_say('  ' .. me .. ': answered the invite')
    elseif x.at then E.trace_say(('  %s: sent message 0x%03X'):format(me, id)) end
end)
windower.register_event('incoming chunk', function(id, d)
    local x = E.traced
    if not x or not st or os.clock() > x.till then return end
    if id == 0x0DC then E.trace_say('  ' .. me .. ': INVITE ARRIVED')
    elseif x.at and (id == 0x009 or id == 0x053) then
        E.trace_say(('  %s: the server answered 0x%03X %s'):format(me, id, (d:sub(5, 20):gsub('.', function(ch) return ('%02X '):format(ch:byte()) end))))
    end
end)
windower.register_event('outgoing text', function(original, modified, blocked)
    if E.watch and not blocked then E.trace_start(modified) end
    if E.resend and modified == E.resend then E.resend = nil; return end      -- (//anon raw: exactly as written)
    local r = E.out_text(original, modified, blocked)
    if E.watch then msg('typed: ' .. tostring(modified) .. (blocked and ' (blocked by another addon)' or '') .. ' -> ' .. tostring(r or 'unchanged') .. (E.watch_note or '')) end
    E.watch_note = nil
    return r
end)

----------------------------------------------------------------------------- the linkshell members list
-- (1.6.6) They come from the game's search server, which addons never see, so libs/_AnonList5.dll finds the open list in the
-- game's memory and writes the shown names over the real ones (and puts the real ones back when it's turned off). Anon tells it
-- which: everyone ('all'), or only you, your characters and the names you chose ('mine').
E.list_sent = {}
function E.list_lib()
    if E.al == nil then
        local ok, m = pcall(function()
            if not package.cpath:find('Anon[/\\]libs') then package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll' end
            -- (1.6.18) _AnonList6 never touches the game's memory directly (_AnonList5 could close the game when memory it was
            -- reading was let go at that moment); newest first, since the game keeps a loaded one locked
            for _, n in ipairs({'_AnonList6', '_AnonList5'}) do
                local ok2, lib = pcall(require, n)
                if ok2 and type(lib) == 'table' then return lib end
            end
        end)
        E.al = ok and type(m) == 'table' and m.start and m or false
    end
    return E.al or nil
end
function E.list_off()
    if E.list_on and E.al then pcall(E.al.restore); pcall(E.al.clear) end
    E.list_on, E.list_sent = nil, {}
end
function E.members(now)
    if now < (E.list_at or 0) then return end
    E.list_at = now + 0.25
    local want_on = st.on and st.members ~= 'off' and st.game ~= 'off'
    if not want_on then if E.list_on then E.list_off() end return end
    local m = E.list_lib()
    if not m then return end
    if not E.list_on then pcall(m.start); E.list_on = true end
    pcall(m.focus, (not windower.has_focus or windower.has_focus()) and '1' or '0')
    local ok, found = pcall(m.found)
    if not ok or type(found) ~= 'string' then return end
    for n in found:gmatch('[^\n]+') do
        if valid(n) then
            local wanted = st.members == 'all' or n == me or st.mine[n] or st.names[n]
            if wanted and not names.map[n] then E.learn_seen(n, 'n') end
            local q = wanted and names.map[n]
            local shown = q and q[1] ~= n and q[1] or nil
            if E.list_sent[n] ~= shown then
                if shown then pcall(m.set, n, shown) end
                E.list_sent[n] = shown
                if not shown then pcall(m.clear); E.list_sent = {} end     -- (one to drop: all are told again next time)
            end
        end
    end
end
----------------------------------------------------------------------------- the game window's title (and taskbar)
-- libs/_AnonTitle2.dll: your name in this game window's title becomes the shown one while it's on. Looked at every 2 seconds, so a
-- title the game or Windower writes again is changed again. Off, or unloaded: the title it had goes back.
function E.title_lib()
    if E.tl == nil then
        local ok, m = pcall(function()
            if not package.cpath:find('Anon[/\\]libs') then package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll' end
            return require('_AnonTitle2')
        end)
        E.tl = ok and type(m) == 'table' and m.swap and m.mend and m or false
    end
    return E.tl or nil
end
function E.title_names(but)                      -- the names this window's title can have had: kept, chosen, or random ones
    if E.title_me ~= me then E.title_me, E.title_random = me, {}
        local roll = st.roll[me]
        for i = 0, math.min(roll or 0, 100) do st.roll[me] = i; for try = 1, 5 do E.title_random[make(me, try)] = true end end
        st.roll[me] = roll
    end
    local o, l = {}, {}
    for n in pairs(E.title_random) do o[n] = true end
    for n in pairs(st.titled) do o[n] = true end
    if st.names[me] then o[st.names[me]] = true end
    for n in pairs(o) do if valid(n) and n ~= me and n ~= but then l[#l + 1] = n end end
    return table.concat(l, ' ')
end
function E.title(now)
    if now and now < (E.title_at or 0) then return end
    E.title_at = (now or os.clock()) + 2
    local t = E.title_lib()
    if not t then return end
    if not st or not me then return end
    local q = st.on and names.map[me]
    q = q and q[1] ~= me and q[1] or nil
    -- (1.6.17) off, loaded, or another name now: every name the title had comes out, looked at again until it's right (a busy
    -- window doesn't take it the first time, and what was put there before a reload was forgotten)
    if E.titled ~= (q or false) then
        if E.title_for ~= (q or false) then E.title_for, E.title_ok = q or false, 0 end
        local ok, n = pcall(t.mend, me, E.title_names(q))
        E.title_ok = ok and n == 0 and E.title_ok + 1 or 0
        if E.title_ok >= (q and 1 or 3) then E.titled = q or false end
    end
    if q then
        if not st.titled[q] then st.titled[q] = true; S.later() end
        pcall(t.swap, me, q)
    end
end
----------------------------------------------------------------------------- the names the game draws
function E.load_dll()
    if E.dll or E.tried then return E.dll end
    E.tried = true
    local ok, m = pcall(function()
        package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
        for _, v in ipairs({'_AnonNames9', '_AnonNames8', '_AnonNames7', '_AnonNames6', '_AnonNames5', '_AnonNames4'}) do
            local okv, mv = pcall(require, v)
            if okv and type(mv) == 'table' then return mv end
        end
        return require('_AnonNames3')
    end)
    if not ok or type(m) ~= 'table' then
        E.why = 'libs/_AnonNames9.dll could not be loaded'
        return nil
    end
    E.helper = m
    return m
end
-- Off for real: the game makes copies of the names it shows, so what's left of them is looked for and put right.
-- Also when Anon is loaded while it's off: a name can be stuck from before.
function E.my_id() local p = windower.ffxi.get_player(); return p and p.id or 0 end
-- the id of one of your other characters, from its own window: the party list gets its real name back even when it's in
-- another zone and the server hasn't said who it is since Anon was loaded
function E.got_id(n, id)
    if not id or id <= 0 or id >= 0x1000000 or n == me then return end
    if not E.ids[n] then E.ids[n] = id end
    if st.ids[n] ~= id then st.ids[n] = id; S.later() end
    if not st.on then E.mends = 0; E.mend_at = os.clock() + 1 end        -- (names left from before: put right now)
end
function E.mend()
    if st.game == 'off' then return end
    local m = E.helper or E.load_dll()
    local p = windower.ffxi.get_player()
    if not m or not m.mend then return end
    if not p or not p.index or truth(m.peek(p.index)) ~= me then      -- not in the world yet: again in a moment
        E.mends = (E.mends or 0) + 1
        E.mend_at = E.mends < 60 and os.clock() + 1 or nil
        return
    end
    E.mends, E.mend_at = 0, nil
    E.ids[me] = p.id
    for n, id in pairs(st.ids) do if not E.ids[n] then E.ids[n] = id end end
    for _, q in pairs(windower.ffxi.get_party() or {}) do      -- (also those in another zone: not in the list below)
        if type(q) == 'table' and q.name then
            local r, id = truth(q.name), tonumber(q.id) or q.mob and q.mob.id
            if id and id > 0 and id < 0x1000000 and not E.ids[r] then E.ids[r] = id end
        end
    end
    for i = 0x400, 0x6FF do
        local b = windower.ffxi.get_mob_by_index(i)
        local r = b and b.name and E.typed_back(b.name)
        if r and st.mine[r] and not E.ids[r] then E.ids[r] = b.id end
    end
    -- party members met before (their ids are kept): their shown names are worked out again, the same as when it was on, so any
    -- left in the game's memory are known and put right (off, or just loaded, nobody else is on the list)
    local was = E.standing; E.standing = true
    for n, id in pairs(st.ids) do if not names.map[n] and valid(n) then pcall(E.learn, n, 'p', id) end end
    E.standing = was
    m.mode(0); m.clear()
    for n, q in pairs(names.map) do m.set(n, q[1], E.ids[n] or 0) end
    m.mend(); m.clear()
    E.party_names()
end
-- The party list can be left with a shown name, or only the start of one ("Pero" for "Peromet"), for someone in another zone:
-- nothing in it says whose it is. The server's own last message about them (kept as it came, real name and all) is given
-- to the game again, so it writes the real name back. Only to this game: nothing is sent to the server.
-- (1.6.21) ... but with the HP, MP and TP of now. As it came it also brought back old HP: someone knocked out was alive again on
-- your screen, and in their own window a raise didn't take. Nothing known about them now: the message isn't given.
E.vitals = {}
local function le(n, size)
    n = math.max(0, math.floor(tonumber(n) or 0))
    local s = ''
    for _ = 1, size do s = s .. string.char(n % 256); n = math.floor(n / 256) end
    return s
end
function E.fresh(d, q)
    local v = E.vitals[u32(d, 5)]
    if not v and tonumber(q.hp) and tonumber(q.hpp) then v = {le(q.hp, 4) .. le(q.mp, 4) .. le(q.tp, 4), le(q.hpp, 1) .. le(q.mpp, 1)} end
    return v and d:sub(1, 8) .. v[1] .. d:sub(21, 0x1D) .. v[2] .. d:sub(0x20) or nil
end
function E.party_names()
    local byid = {}
    for r, id in pairs(st.ids) do if type(id) == 'number' and (st.mine[r] or st.party[r] or not byid[id]) then byid[id] = r end end
    for _, q in pairs(windower.ffxi.get_party() or {}) do
        local n = type(q) == 'table' and q.name
        if n and valid(n) and n ~= me and not st.ids[n] and not st.mine[n] and not (q.mob and q.mob.is_npc) then
            -- (1.6.15) first by the id the game keeps beside the name: that also finds old shown names (from another set of
            -- names, as after a crash), which no shown name of now matches
            local id = tonumber(q.id) or q.mob and q.mob.id
            local whose = id and byid[id] ~= n and st.party[byid[id] or ''] and byid[id] or nil
            if not whose then for real, m in pairs(names.map) do
                if real ~= n and st.party[real] and (m[1] == n or #n >= 3 and m[1]:sub(1, #n) == n) then
                    if whose and whose ~= real then whose = false; break end         -- (could be either: leave it)
                    whose = real
                end
            end end
            local hex = whose and st.party[whose]
            if hex and #hex % 2 == 0 and #hex >= 0x50 and hex:find('^%x+$') then
                local d = hex:gsub('%x%x', function(h) return string.char(tonumber(h, 16)) end)
                if d:byte(1) == 0xDD and d:match('^%u%l+', 0x29) == whose then
                    d = E.fresh(d, q)
                    if d then windower.packets.inject_incoming(0x0DD, d) end
                end
            end
        end
    end
end
function E.game_names()                          -- turn that part on or off, as it should be now
    if not st.on or st.game == 'off' then
        if E.dll then E.dll.mode(0); E.dll = nil end
        E.deep, E.deep_at = nil, nil
        return
    end
    local m = E.helper or E.load_dll()
    if not m then return end
    local p = windower.ffxi.get_player()
    if not E.checked then                        -- is the name where we think it is? Otherwise leave the game's memory alone
        local at = p and p.index
        if not at then return end
        E.look = (E.look or 0) + 1
        local seen = m.peek(at)
        if truth(seen) ~= me then
            if seen ~= '' or E.look > 60 then
                E.why, E.helper = 'your name isn\'t where it used to be in the game\'s memory (game update?)', nil
                msg('The names the game draws itself can\'t be changed: ' .. E.why .. '.')
            end
            return
        end
        E.checked = true
    end
    -- names are held from the first moment, unless Anon was loaded just now: the other addons have to read the list first
    if st.game == 'hold' and not E.deep then
        local at = (E.up or os.clock()) + 3
        if os.clock() >= at then E.deep = true else E.deep_at = at end
    end
    local how = m.mode(st.game == 'hold' and E.deep and 2 or 1)
    if how ~= 'running' then
        E.why, E.helper = how, nil
        return msg('The names the game draws itself can\'t be changed: ' .. how .. '.')
    end
    E.dll, E.why = m, nil
    m.clear()
    if m.self then m.self(me) end                -- (your own name: held everywhere it's found, so the party list doesn't flicker)
    for n in pairs(E.kind) do m.set(n, names.map[n][1], E.kind[n] ~= 'n' and E.ids[n] or 0) end
    m.apply()
end

----------------------------------------------------------------------------- on and off
local LIBS = {{'texts', '\nreturn texts', 0}, {'functions', '\n_libs = _libs or {}', 1}}      -- files that load the shared part, and where
local function patched(name)                     -- do they? (a Windower update puts the old ones back)
    for _, l in ipairs(LIBS) do
        if not name or name == l[1] then
            local f = io.open(windower.windower_path .. 'addons/libs/' .. l[1] .. '.lua', 'rb')
            local s = f and f:read('*a')
            if f then f:close() end
            if name then return s and s:find('anon_names', 1, true) ~= nil, s end
            if not s or not s:find('anon_names', 1, true) then return false end
        end
    end
    return true
end
-- Off: the list stays, with just your characters and the names you chose, so the other addons are ready for the next time.
function E.stand_by()
    E.kind, E.seen, E.standing, E.live = {}, {}, true, true
    E.start_list(); E.standing = nil
    E.write(true); E.whole = nil
end
local function turn(on, quiet)
    st.on = on; S.later()
    if on then
        E.tried, E.look, E.live = E.helper ~= nil, 0, true
        E.kind, E.seen = {}, {}
        E.start_list()
        E.around(); E.everyone()
        E.game_names()
        E.write(true); E.whole = nil
        if next(st.looks) then E.redress(true) end
        E.ls_again()
        E.party_names()                          -- (1.6.15) old names left in the party list: the server's own message again
        if not patched() then msg('Other addons still show real names: a Windower update replaced files in addons/libs. //anon fix puts it right.') end
    else
        E.game_names(); E.mend(); E.ls_again()
        if next(st.looks) then local l = st.looks; st.looks = {}; E.was_dressed = l; E.redress(true); st.looks = l end
        E.stand_by()
    end
    E.title()
    if not quiet then msg(on and 'On: everyone has another name.' or 'Off: real names again.') end
    W.dirty = true
end
local function again()                           -- names were chosen or drawn again
    S.later(); W.dirty = true
    if st.on then E.start_list(); E.write(true); E.whole = nil elseif E.live then E.stand_by() end
end

----------------------------------------------------------------------------- your other characters
local function say(...) windower.send_ipc_message(table.concat({'anon', ...}, '|')) end
local function join(t) local o = {}; for k, v in pairs(t) do o[#o + 1] = v == true and k or (k .. '=' .. v) end; table.sort(o); return table.concat(o, ';') end
local function split(s, num)
    local o = {}
    for n in (s or ''):gmatch('[^;]+') do
        local k, v = n:match('^([^=]+)=(.+)$')
        if k then o[k] = num and tonumber(v) or not num and v or nil else o[n] = true end
    end
    return o
end
function E.ask_worn(who) say('worn?', who) end    -- what another of your characters wears, for the picture
-- keep: the names didn't change here (on/off only, or an answer to a window that just started), so don't make this set the newest
function S.share(on, keep)
    if not keep then st.stamp = math.max(os.time(), (st.stamp or 0) + 1); S.later() end
    say('names', keep == 'r' and 'r' or on == nil and '-' or on and '1' or '0', st.seed, join(st.names), join(st.roll), join(st.mine), st.others and 1 or 0, join(st.looks), join(st.sets), st.stamp)
end
function S.sync()                                -- also what AddonManager's //adm sync runs
    S.share()
    say('look', st.x, st.y, st.scale, st.theme, st.game, st.lx, st.ly, st.lscale, st.hollow and 1 or 0)
    msg('Sent the names and this window\'s place, size, colours and options to your other characters.')
end
windower.register_event('ipc message', function(m)
    if not st or m:sub(1, 5) ~= 'anon|' then return end
    local f = {}
    for p in (m .. '|'):gmatch('([^|]*)|') do f[#f + 1] = p end
    if f[2] == 'hello' or f[2] == 'here' then
        if valid(f[3]) then
            E.mates[f[3]] = true
            if not st.mine[f[3]] then st.mine[f[3]] = true; again() end
            E.got_id(f[3], tonumber(f[4]))
        end
        -- (1.6.12) a window that just started (or came back after a crash) has the names from its own file, maybe old ones:
        -- tell it ours, and it keeps whichever set is newest
        if f[2] == 'hello' then say('here', me, E.my_id()); S.share(nil, 'r') end
    elseif f[2] == 'names' and tonumber(f[4]) then
        local when = tonumber(f[11]) or 0
        -- an older set than ours (a window that started with an old file): keep ours and send it back, only on/off counts
        if when < (st.stamp or 0) or f[3] == 'r' and when == (st.stamp or 0) then
            if f[3] == '0' or f[3] == '1' then if (f[3] == '1') ~= st.on then turn(f[3] == '1', true) end end
            if when < (st.stamp or 0) then S.share(nil, 'r') end
            return
        end
        st.stamp = when
        st.seed, st.names, st.roll = tonumber(f[4]), split(f[5]), split(f[6], true)
        for n in pairs(split(f[7])) do st.mine[n] = true end
        st.others = f[8] ~= '0'
        local looks = join(st.looks)
        st.looks, st.sets = split(f[9]), split(f[10])
        if f[3] == '-' or f[3] == 'r' then again()
        elseif f[3] == '1' and st.on then again()
        elseif f[3] ~= '-' and (f[3] == '1') ~= st.on then turn(f[3] == '1', true); looks = join(st.looks) end
        if st.on and looks ~= join(st.looks) then E.redress(true) end
        S.later()
    elseif f[2] == 'worn?' then
        if f[3] == me then local w = wearing(); if w then say('worn', me, (w:gsub('.', function(x) return ('%02x'):format(x:byte()) end))) end end
    elseif f[2] == 'worn' then
        if st.mine[f[3]] and #(f[4] or '') == 36 and f[4]:find('^%x+$') then E.worn[f[3]] = f[4]:gsub('%x%x', function(x) return string.char(tonumber(x, 16)) end) end
    elseif f[2] == 'trace?' then                 -- (//anon watch in another window is inviting: only the invited one answers)
        if f[4] == me then E.traced = {to = f[3], till = os.clock() + 8}; E.trace_say(E.trace_state()) end
    elseif f[2] == 'trace' then if f[3] == me then if E.test then E.test_log(f[4] or '') elseif E.watch then msg(f[4] or '') end end
    elseif f[2] == 'test' then if f[3] == me and (f[4] == '1') ~= st.on then turn(f[4] == '1', true) end      -- (//anon invitetest: only on or off)
    elseif f[2] == 'wipe' then E.wipe = {}
    elseif f[2] == 'look' then
        st.x, st.y, st.scale = tonumber(f[3]) or st.x, tonumber(f[4]) or st.y, tonumber(f[5]) or st.scale
        st.theme = themes[f[6]] and f[6] or st.theme
        if f[7] ~= st.game and (f[7] == 'frame' or f[7] == 'hold' or f[7] == 'off') then st.game = f[7]; E.tried = E.helper ~= nil; E.game_names(); if st.on then again() end end
        st.lx, st.ly, st.lscale = tonumber(f[8]) or st.lx, tonumber(f[9]) or st.ly, tonumber(f[10]) or st.lscale
        if f[11] then st.hollow = f[11] == '1' end
        S.later(); W.dirty = true; E.win.dirty = true
    end
end)

----------------------------------------------------------------------------- the window (gui.lua draws it)
local C = {GREEN = {130, 235, 130}, RED = {255, 95, 95}, GOLD = {255, 218, 110}, BLUE = {130, 205, 255}, GREY = {165, 165, 170},
    WHITE = {240, 240, 240}, DIM = {125, 125, 135}}
local DEMO = {{'Alpaca', 'Corwin', 'o', true}, {'Bomkin', 'Marelda', 'o'}, {'Cactua', 'Torvin', 'o'}, {'Dhalia', 'Selene', 'p', true}, {'Moguta', 'Yoreth', 'p'}}
local GAME = {{'hold', 'Normal', C.GREEN, 'Always changed; your addons still get the real names'},
    {'frame', 'Light', C.GOLD, 'Only while the game draws. Real names can flash for a moment!'},
    {'off', 'Off', C.GREY, 'Names over heads and in the game\'s own windows stay real'}}
local WIDE, HIGH = 400, 401
W.scroll, W.most = 0, 220
local function hidden(n) return n:sub(1, 1) .. ('*'):rep(#n - 1) end
function W.rows()
    if W.demo then return DEMO end
    local l, have = {}, {}
    local function add(n, k)
        if have[n] then return end
        have[n] = true
        l[#l + 1] = {n, st.names[n] or names.map[n] and names.map[n][1] or '', k, st.names[n] ~= nil}
    end
    local t = {}
    for n in pairs(st.mine) do t[#t + 1] = {1, n, 'o'} end
    for n, k in pairs(E.kind) do if k == 'p' then t[#t + 1] = {2, n, 'p'} end end
    for n in pairs(st.names) do t[#t + 1] = {3, n, 'n'} end
    table.sort(t, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
    for _, q in ipairs(t) do add(q[2], q[3]) end
    return l
end
local run
function W.draw(d)
    local ws = windower.get_windower_settings()
    local th = themes[st.theme]
    local bg, bcol = th[1], th[2] or {150, 160, 180}
    local tile, edge = U.mix(bg, bcol, 0.13), U.mix(bg, bcol, 0.34)
    local hov, soft = U.mix(bg, bcol, 0.27), U.mix(bcol, {255, 255, 255}, 0.35)
    local deep = U.mix(bg, {0, 0, 0}, 0.35)
    local on = W.demo or st.on
    local function button(x, y, w, h, name, s, act, lit, col, tip)
        local hot = d.over(name)
        d.fill(x, y, w, h, (hot or lit) and bcol or edge)
        d.fill(x, y, w, h, (hot or lit) and hov or tile, 1)
        d.lab(x + w / 2, y + h / 2, s, 9, col or C.WHITE, 'c')
        d.hit(x, y, w, h, name, act, tip)
    end
    local function live(f) return function() if not W.demo then f() end end end

    ---- title
    d.lab(14, 16, 'Anon', 12, C.GOLD)
    d.lab(70, 17, on and (W.demo and 27 or E.count) .. ' names changed' or 'real names are showing', 9, soft)
    button(WIDE - 112, 5, 62, 22, 'power', on and 'ON' or 'OFF', live(function() run('') end), on, on and C.GREEN or C.RED, 'On or off, in all your game windows')
    button(WIDE - 36, 5, 26, 22, 'close', 'x', function() W.shut() end, false, d.over('close') and C.RED or C.WHITE, 'Close')

    ---- your characters and your party
    local y0, show, l = 40, 7, W.rows()
    W.scroll = U.clamp(W.scroll, 0, math.max(0, #l - show))
    d.fill(8, y0, WIDE - 16, 30 + show * 26, edge)
    d.fill(8, y0, WIDE - 16, 30 + show * 26, deep, 1)
    d.lab(22, y0 + 14, 'Who', 9, soft); d.lab(150, y0 + 14, 'Shown as', 9, soft)
    if #l > show then d.lab(WIDE - 22, y0 + 14, ('%d more: wheel'):format(#l - show), 8, C.DIM, 'r') end
    for i = 1, show do
        local q = l[i + W.scroll]
        if q then
            local y, key = y0 + 26 + (i - 1) * 26, 'row' .. q[1]
            local hot = d.over(key)
            d.fill(14, y, WIDE - 28, 24, hot and hov or tile)
            d.hit(14, y, 246, 24, key, nil, (q[3] == 'o' and 'Your character' or q[3] == 'p' and 'In your party' or 'A name you chose') .. '. To choose: //anon <real name> <new name>')
            d.lab(22, y + 12, (hot or not on) and q[1] or hidden(q[1]), 9, q[3] == 'o' and C.WHITE or C.GREY)      -- the real one only under the mouse
            d.lab(150, y + 12, q[2] == '' and '(when it\'s on)' or q[2], 9, q[2] == '' and C.DIM or q[4] and C.GOLD or C.GREEN)
            button(264, y + 2, 116, 20, 'new' .. q[1], q[4] and 'Random instead' or 'Another name', live(function() E.another(q[1]) end), false, nil,
                q[4] and 'Drop the name you chose' or 'Draw a different random name')
        end
    end

    ---- options
    local y = y0 + 30 + show * 26 + 8
    local function line(s, tip, act)
        d.fill(8, y, WIDE - 16, 26, act and d.over('line' .. s) and hov or tile)
        d.lab(18, y + 13, s, 9, C.WHITE)
        d.hit(8, y, WIDE - 16, 26, 'line' .. s, act, tip)
    end
    local function choice(list, now, set, w)
        for j, v in ipairs(list) do
            local x, is, name = WIDE - 12 - (#list - j + 1) * w, v[1] == now, v[2] .. y
            d.fill(x, y + 2, w, 22, edge)
            d.fill(x, y + 2, w, 22, is and U.mix(bg, v[3], 0.36) or d.over(name) and hov or deep, 1)
            d.lab(x + w / 2, y + 13, v[2], 8, is and v[3] or C.DIM, 'c')
            d.hit(x, y + 2, w, 22, name, live(function() set(v[1]) end), v[4])
        end
        y = y + 29
    end
    line('Names the game draws', E.why and 'Not working: ' .. E.why or 'Over heads, target bar, party list')
    choice(GAME, st.game, function(v) run('game ' .. v) end, 60)
    line('Everyone else', 'People outside your party')
    choice({{true, 'Change too', C.GREEN, 'Strangers get other names as well'}, {false, 'Leave', C.GOLD, 'Only you and your party'}}, st.others, function(v) run(v and 'others on' or 'others off') end, 90)
    local shown, text = E.look_name(me), 'What you really wear'
    if W.demo then shown, text = 'random', 'Ares\' Cuirass' elseif st.looks[me] then text = U.cut(E.look_text(me), 9, 120) end
    line('Your gear: ' .. text, 'Click: choose each piece in the look window', function() E.win.open_up(me) end)
    choice({{'real', 'Real', C.GREY, 'What you really wear'}, {'random', 'Random', C.GREEN, 'A random matching set. Click again for another'},
        {'saved', 'Saved', C.GOLD, next(st.sets) and 'Your saved looks, one after the other' or 'None yet: //anon look save <name> keeps what you wear now'}}, shown,
        function(v) run('look ' .. (v == 'saved' and 'next' or v)) end, 56)
    button(8, y + 2, 92, 25, 'all', 'New names', live(function() run('new') end), false, nil, 'For everyone. The ones you chose stay')
    button(105, y + 2, 92, 25, 'wipe', 'Clear chat', live(function() run('clear') end), false, nil, 'Wipes both chat logs')
    button(203, y + 2, 92, 25, 'theme', U.cut(st.theme, 9, 84), function() run('theme next') end, false, nil, 'Next colours. //adm theme does all your addons')
    button(300, y + 2, 92, 25, 'sync', 'Copy to others', live(function() S.sync() end), false, nil, 'Place, size, colours and options, to your other characters')

    local tip = W.tip()
    local say = tip or W.demo and 'Demo: nothing here is real.' or 'Drag to move. Ctrl + wheel: size. Esc: close.'
    d.lab(14, HIGH - 14, U.cut(say, 9, WIDE - 28), 9, tip and soft or C.DIM)
    local k = math.min(st.scale, (ws.ui_y_res - 4) / HIGH, (ws.ui_x_res - 4) / WIDE)
    return {w = WIDE, h = HIGH, x = st.x, y = st.y, k = k, bg = bg, bcol = bcol, bar = U.mix({0, 0, 0}, bcol, 0.26), bw = th[2] and math.max(1, U.round(2 * k)) or 1, top = 32}
end
function E.look_name(n) local l = st.looks[n]; if not l then return 'real' end for _, v in pairs(st.sets) do if v == l then return 'saved' end end return 'random' end
function E.look_text(n)                          -- what to call a look
    local l = st.looks[n]
    for k, v in pairs(st.sets) do if v == l then return k end end
    if E.called and E.called[1] == l then return E.called[2] end
    local p, best = parts(l), nil
    for name, m in pairs(items().body or {}) do if m == p[2] and (not best or #name < #best or #name == #best and name < best) then best = name end end
    E.called = {l, best and E.win.title(best) or 'custom'}
    return E.called[2]
end
function W.moved(x, y) st.x, st.y = x, y end
function W.size(by)
    local n = U.clamp(U.round((st.scale + by) * 100) / 100, 0.6, 2)
    if n == st.scale then return end
    if W.geo then st.x, st.y = U.round(W.geo.x + (W.geo.w - WIDE * n) / 2), W.geo.y end
    st.scale = n; S.later(); W.dirty = true
end
function W.open_up()
    if not st.open then st.open = true; S.later() end
    W.show(); E.front = W; ontop.focus()
end
function W.shut(keep)
    W.close(); if E.win.open then E.front = E.win else ontop.release() end
    if st and not keep then st.open = false; S.later() end
end

E.items, E.kind_of, E.parts = items, kind, parts
E.win = assert(loadfile(windower.addon_path .. 'lookwin.lua'))()({E = E, S = S, themes = themes, names = names, hidden = hidden, main = W,
    st = function() return st end, me = function() return me end, run = function(l) run(l) end,
    closed = function() if W.open then E.front = W else ontop.release() end end})
E.front = W                                      -- the window that was clicked last
W.newer, E.win.newer = ontop.newer, ontop.newer
function W.other() return E.win.open and E.win.made_at or nil end
E.win.other = function() return W.open and W.made_at or nil end

local ctrl, esc = false, false
require('keylock').watch(function() return st and E.win.open and E.win.pick end)        -- keys typed into a box stay out of the game
windower.register_event('keyboard', function(dik, down, flags, blocked)
    if dik == 29 or dik == 157 then ctrl = down end
    if st and not (down and (blocked or windower.ffxi.get_info().chat_open)) and E.win.key(dik, down) then return true end      -- typing in a list
    if dik ~= 1 then return end                  -- Esc closes the window if it's the last thing you opened or clicked
    if not down then local mine = esc; esc = false; return mine or nil end
    if esc then return true end
    local w = E.front
    if blocked or not st or not w.open or not w.revealed or not ontop.focused() or windower.ffxi.get_info().chat_open then return end
    esc = true
    w.shut()
    return true
end)
local function pointer(w, t, x, y, delta)        -- the mouse, for one window
    if w.pull then                               -- turning the picture
        if t == 0 then w.pull.pull(x - w.pull_x); w.pull_x = x elseif t == 2 then w.pull = nil end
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
    elseif t == 1 then
        if h and h.pull then w.pull, w.pull_x = h, x
        elseif h and h.act then w.press = h.name
        else w.drag = {dx = x - w.geo.x, dy = y - w.geo.y, x0 = x, y0 = y} end
    elseif t == 10 then
        if ctrl then w.size(delta > 0 and 0.05 or -0.05) else w.wheel(delta > 0) end
    end
    return true
end
function W.wheel(up) W.scroll = math.max(0, W.scroll + (up and -1 or 1)); W.dirty = true end
windower.register_event('mouse', ontop.wrap(function(t, x, y, delta, blocked)
    if not st then return end
    if t == 3 then t = 1 end
    local two = {E.front, E.front == W and E.win or W}
    local at
    for _, w in ipairs(two) do if w.drag or w.pull or w.press and t == 2 then at = w end end
    if not at and not blocked then for _, w in ipairs(two) do if not at and w.open and w.geo and U.inside(w.geo, x, y) then at = w end end end
    for _, w in ipairs(two) do if w ~= at and w.hover and t == 0 then w.hover = nil; w.dirty = true end end
    if not at or not at.geo then return end
    if t == 1 and at ~= E.front then E.front = at; at.raise() end
    return pointer(at, t, x, y, delta)
end, {
    windows = function()
        local l = {}
        for _, w in ipairs({E.front, E.front == W and E.win or W}) do if st and w.open and w.geo and w.revealed then l[#l + 1] = w.geo end end
        return #l > 0 and l or nil
    end,
    busy = function() return W.drag or W.press or E.win.drag or E.win.press or E.win.pull end,
    raise = function() E.front.raise() end,
}))

----------------------------------------------------------------------------- every frame
local last = {around = 0, try = 0}
windower.register_event('prerender', function()
    if E.dll then E.dll.out() end                -- first: the game has drawn, the real names go back
    if E.unhide then                             -- (a long name shown for a command: hidden again)
        for r in pairs(E.unhide) do
            local m = names.map[r]
            if E.dll and m and st and st.on then E.dll.set(r, m[1], E.kind[r] and E.kind[r] ~= 'n' and E.ids[r] or 0) end
        end
        E.unhide = nil
    end
    if not st then return end
    local now = os.clock()
    if S.due and now >= S.due then S.save() end
    if W.dirty then E.win.dirty = true; if not W.open then W.dirty = false end end       -- (names, theme, on and off show there too)
    if E.wipe then E.wiping() end
    E.title(now)
    E.members(now)
    E.watch_left(now)
    if E.mend_at and now >= E.mend_at then E.mend_at = nil; if not st.on then E.mend() end end
    if st.on then
        if E.deep_at and now >= E.deep_at and E.dll then E.deep, E.deep_at = true, nil; E.game_names() end
        if E.dll then
            local l = E.dll.unknown()
            if l ~= '' then for n in l:gmatch('%a+') do E.learn_seen(n, 'n') end end
            if not st.others and l ~= '' then for n in l:gmatch('%a+') do if not E.kind[n] then E.dll.set(n, n, 0) end end end
        elseif E.helper ~= nil and st.game ~= 'off' and not E.checked and now - last.try > 1 then last.try = now; E.game_names() end
        if now - last.around > 0.5 then last.around = now; E.around() end
    end
    if E.live then
        if E.rebuild and st.on then E.start_list() end
        if E.whole then E.whole, E.hurry = nil, nil; E.write(true)
        elseif #E.add > 0 and (E.hurry or now - E.wrote > 2) or now - E.wrote > 10 then E.hurry = nil; E.write() end
    end
    W.tick(now); E.win.tick(now); E.win.step(now)
    -- the look window in front of this one: nothing of this one where its pictures are (words are drawn over pictures)
    local c = E.front == E.win and W.open and E.win.open and E.win.revealed and not E.win.ghosting and E.win.geo and E.win.holes or nil
    local key = ''
    for _, q in ipairs(c or {}) do key = key .. q.x .. ',' .. q.y .. ',' .. q.w .. ',' .. q.h .. ';' end
    if key ~= (W.cover_key or '') then W.cover, W.cover_key, W.dirty = c, key, true end
end)
-- The game has no way to empty a chat log, but each one only keeps so many lines: enough blank ones and everything above is
-- gone, scrolled back or not. Which log a line goes to depends on its kind, so it takes several kinds to fill both.
local FILL = {207, 5, 207, 5, 6, 121}
function E.wiping()
    local w = E.wipe
    for _ = 1, 48 do
        w.n = (w.n or 0) + 1
        windower.add_to_chat(FILL[w.n % #FILL + 1], ' ')
    end
    if w.n >= 1800 then E.wipe = nil end         -- (and no word about it: the logs stay empty)
end
windower.register_event('zone change', function()
    if st and st.on and E.count > 600 then       -- don't carry half the server around
        for n, k in pairs(E.kind) do if k == 'n' then E.kind[n], E.seen[n] = nil, nil end end
        E.rebuild = true
    end
end)

----------------------------------------------------------------------------- start / stop
local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    E.kind, E.seen, E.mates, E.sent, E.lines, E.add, E.count, E.wrote = {}, {}, {}, {}, {}, {}, 0, 0
    E.ids, E.checked, E.worn, E.deep, E.deep_at, E.was_dressed = {}, nil, {}, nil, nil, nil
    S.load(); E.tidy_ids(); E.tidy_names(); S.save()
    for n, id in pairs(st.ids) do if type(id) == 'number' then E.ids[n] = id end end
    if not patched() then msg('Once, to change names in your other addons too: //anon fix, then restart your game windows.') end
    say('hello', me, E.my_id())
    E.up, E.live = nil, nil
    if st.on then turn(true, true); msg('On, as you left it. //anon turns it off.') else E.stand_by(); E.mends = 0; E.mend() end
    if st.open then W.open_up() end
end
local function stop(gone)
    if not st then return end
    if E.dll then E.dll.mode(0); E.dll = nil; if not gone then pcall(E.mend) end end
    E.deep, E.deep_at, E.mend_at = nil, nil, nil
    E.unwrite(); E.live = nil
    if st.on then
        if not gone and next(st.looks) then local l = st.looks; st.looks = {}; E.was_dressed = l; E.redress(true); st.looks = l end
    end
    if E.tl then pcall(E.tl.mend, me, E.title_names()) end
    E.titled, E.title_for = nil, nil
    E.list_off()
    S.save()
    W.demo = false; E.win.shut(); E.win.who = nil; E.win.picture_off(); W.shut(true); names.clear()
    st, me = nil, nil
end
windower.register_event('load', function() if windower.ffxi.get_info().logged_in then start() end end)
windower.register_event('login', function(name) coroutine.schedule(function() if not st then start(name) end end, 2) end)
windower.register_event('logout', function() stop(true) end)
-- //anon invitetest <name>: invites one of your characters with each part of Anon on or off in turn, and writes what happened
-- to data/invitetest.txt. Everything is put back as it was afterwards.
E.TESTS = {                                      -- here, the invited one, names in the game's memory, members list, typed with the shown name
    {'off everywhere', false, false, 'hold', 'all'}, {'on, real name typed', true, true, 'hold', 'all'},
    {'on, shown name typed', true, true, 'hold', 'all', true}, {'on, light, shown name typed', true, true, 'frame', 'all', true},
}
function E.test_log(t) local x = E.test; x.out[#x.out + 1] = ('%6.1f %s'):format(os.clock() - x.t0, t) end
function E.test_set(here, there, game, members)
    local x = E.test
    if st.on then turn(false, true) end
    st.game, st.members = game, members
    E.tried, E.look, E.why = E.helper ~= nil, 0, nil
    if E.list_on then E.list_off() end
    if here then turn(true, true) end
    say('test', x.who, there and '1' or '0')
end
function E.test_party()                          -- how many, and is the invited one there (asked while it's off: real names)
    local n, there = 0, false
    for _, m in pairs(windower.ffxi.get_party() or {}) do if type(m) == 'table' and m.name then n = n + 1; there = there or m.name == E.test.who end end
    return n, there
end
function E.test_send(line) E.resend = line; windower.send_command('@input ' .. line) end
function E.test_end(why)
    local x = E.test
    E.test_set(x.was[1], x.was[1], x.was[2], x.was[3])
    E.test_log(why)
    local f = io.open(DATA .. 'invitetest.txt', 'w')
    if f then f:write('Anon ', _addon.version, ' invite test\n', table.concat(x.sum, '\n'), '\n\n', table.concat(x.out, '\n'), '\n'); f:close() end
    E.test, E.traced = nil, nil; S.later()
    msg('Invite test: ' .. why); for _, l in ipairs(x.sum) do msg(l) end
end
function E.test_run(now)
    local x = E.test
    if not x or now < x.at then return end
    if x.step == 'clean' then                    -- off, and the invited one out of the party
        E.traced = nil; E.test_set(false, false, 'hold', 'all'); x.step, x.at = 'kick', now + 2
    elseif x.step == 'kick' then
        local _, there = E.test_party()
        if not there then x.n = x.n + 1; x.step, x.tries = 'set', 0; return end
        if x.tries >= 3 then return E.test_end('stopped, that character could not be taken out of the party (are you the leader?).') end
        x.tries = x.tries + 1; E.test_send('/pcmd kick ' .. x.who); x.at = now + 3
    elseif x.step == 'set' then
        local c = E.TESTS[x.n]
        if not c then return E.test_end('done.') end
        E.test_log('== ' .. x.n .. '. ' .. c[1]); msg('Invite test ' .. x.n .. ' of ' .. #E.TESTS .. ': ' .. c[1])
        E.test_set(c[2], c[3], c[4], c[5]); x.step, x.at = 'invite', now + 4
    elseif x.step == 'invite' then
        x.count, x.from, x.till = E.test_party(), #x.out + 1, now + 9
        E.traced = {to = me, at = now, till = now + 9}
        E.test_log(E.trace_state()); say('trace?', me, x.who); x.step = 'look'
        local c = E.TESTS[x.n]
        windower.send_command('@input /pcmd add ' .. (c[6] and names.map[x.who] and names.map[x.who][1] or x.who))     -- (as typed: Anon changes it)
    elseif x.step == 'look' then
        local joined = E.test_party() > x.count
        if not joined and now < x.till then return end
        local all = table.concat(x.out, '\n', x.from)
        local function yes(t) return all:find(t, 1, true) and 'yes' or 'NO' end
        x.sum[#x.sum + 1] = ('%d. %s: sent %s, arrived %s, answered %s, joined %s'):format(x.n, E.TESTS[x.n][1], yes('INVITE SENT'), yes('INVITE ARRIVED'), yes('answered the invite'), joined and 'yes' or 'NO')
        E.test_log(x.sum[#x.sum]); x.step, x.at = 'clean', now + (joined and 2 or 0)
    end
end
function E.test_start(w)
    if E.test then return E.test_end('stopped.') end
    w = w and (E.chosen_of(w) or E.typed_back(titled(w)) or titled(w))
    if not w or w == me or not st.mine[w] then return msg('//anon invitetest <one of your characters>, from the party leader. It takes about a minute.') end
    E.watch = nil
    E.test = {who = w, t0 = os.clock(), at = 0, step = 'clean', n = 0, tries = 0, out = {}, sum = {}, was = {st.on, st.game, st.members}}
    msg('Invite test: about a minute. Names go on and off by themselves; don\'t type anything until it says done.')
end
windower.register_event('prerender', function() if E.test and st then E.test_run(os.clock()) end end)
windower.register_event('unload', function() if E.test then E.test_end('stopped, Anon was unloaded.') end end)
windower.register_event('unload', function() stop(); W.destroy(); E.win.destroy() end)

----------------------------------------------------------------------------- commands
local HELP = {
    '//anon                         on or off, in all your game windows',
    '//anon on | off                the same, or only this window: //anon on here',
    '//anon <name>                  be called that yourself, e.g. //anon Corwin',
    '//anon <real name> <name>      someone else, e.g. one of your characters',
    '//anon <real name> random      back to a random one (me = yourself)',
    '//anon <t> <name>              whoever you\'re targeting, e.g. //anon <t> Corwin   (<t> random gives a random one back)',
    '//anon new [real name]         other random names, for everyone or for one',
    '//anon menu                    the window     //anon list   who is called what',
    '//anon others on | off         people outside your party too, or only your party',
    '//anon members all|mine|off    the linkshell members list: everyone, only your characters, or real',
    '//anon game normal|light|off   the names the game draws itself (over heads, target bar, party list)',
    '//anon look                    the look window: choose every piece from a list',
    '//anon look random | real      gear you seem to wear: a random matching set, or what you really wear',
    '//anon look save <name>        keep what you wear now as a look; //anon look <name> shows it',
    '//anon look help               more about looks',
    '//anon clear                   wipe both chat logs (clear all: in all your game windows)',
    '//anon check                   what works right now     //anon fix   after a Windower update',
    '//anon theme <name>|next|prev   //anon size <60-200>   //anon center   //anon sync   //anon demo',
}
function E.another(n)
    if st.names[n] then st.names[n] = nil else st.roll[n] = (st.roll[n] or 0) + 1 end
    again(); S.share()
end
local function choose(real, new)
    new = titled(new)
    if not valid(new) then return msg('A name is 3 to 15 letters, nothing else.') end
    if TAKEN[new:lower()] or TAKEN[real:lower()] then return msg('I don\'t know that command. //anon help lists them.') end
    if new == real then return msg('That is the real name.') end
    if st.mine[new] or E.kind[new] then return msg('Someone really has that name. Choose another.') end
    for k, v in pairs(st.names) do if v == new and k ~= real then return msg(hidden(k) .. ' is called that already. //anon ' .. v:lower() .. ' random takes it away from them.') end end
    st.names[real] = new
    if st.on then again(); S.share() else turn(true, true); S.share(true) end
    msg((real == me and 'You show' or hidden(real) .. ' shows') .. ' as ' .. new .. ' now.')
    if #new > #real then msg('(It\'s longer than the real name: in a few places, like the party list of someone in another zone, the game may only show its first ' .. #real .. ' letters.)') end
end
local function known(w)                          -- a real name, or 'me'
    if w:lower() == 'me' then return me end
    w = titled(w)
    if st.mine[w] then return w end
    -- (1.6.16) the one they go by now comes first: while names are held the game's own party list has that one too, and it was
    -- taken for a real name there (a new name was then given to nobody)
    if names.back[w] then return names.back[w] end
    if st.names[w] or E.kind[w] then return w end
    local o = E.chosen_of(w)                     -- (also while it's off; not names someone had before)
    if o then return o end
    for _, m in pairs(windower.ffxi.get_party() or {}) do if type(m) == 'table' and m.name == w then return w end end
end
local LOOK_HELP = {
    '//anon look random                  a random matching set (again for another)     //anon look real   what you really wear',
    '//anon look save <name>             keep what you wear right now (your lockstyle counts) as a look of your own',
    '//anon look <name> | next           show a saved look, or the next one     //anon look list   //anon look delete <name>',
    '//anon look set <body armour>       a whole set by its body, e.g. //anon look set ares',
    '//anon look <slot> <piece>          one piece: head, body, hands, legs, feet, main, sub or ranged, e.g. //anon look main excalibur',
    '                                    <slot> real gives that piece back, <slot> none shows nothing there (weapons)',
    '//anon look for <character> ...     the same for another of yours, e.g. //anon look for <name> random',
}
local function find_item(slot, text)             -- exact name; else one starting with it, then one with it inside; the shortest
    local t, best, score = items()[slot] or {}, nil, nil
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
function E.random_look(who)
    local s = items().sets
    if #s == 0 then return nil end
    local n, t = s[math.random(#s)], {}
    for k = 1, 5 do t[k] = n end
    local w = who == me and wearing() or E.worn[who]
    local function any(slot, ok)             -- and any weapons: one each, or one for both hands
        local l = {}
        for m, q in pairs(items().types[slot] or {}) do if not ok or ok(q) then l[#l + 1] = m end end
        table.sort(l)
        return l[math.random(#l)]
    end
    local m = any('main')
    t[6], t[7] = kind('main', m), m
    t[8], t[9] = 0, 0                        -- (nothing, or the other fist)
    if t[6] ~= 1 and not TWO[t[6]] then
        local o = any('sub', function(q) return q == 99 or q == t[6] end)
        t[8], t[9] = kind('sub', o), o
    end
    t[10], t[11] = 0, 0
    if w and u16(w, 17) % 0x1000 > 0 then t[11] = any('ranged'); t[10] = kind('ranged', t[11]) end
    return table.concat(t, '.')
end
function E.wear(who, look)                       -- put a look on (nil: the real gear)
    if look == st.looks[who] and st.on then return end
    st.looks[who] = look; S.later(); W.dirty = true
    if st.on then E.redress(true); S.share() else turn(true, true); S.share(true) end
end
function E.look_cmd(a)
    local who, i = me, 2
    if (a[2] or ''):lower() == 'for' then
        who = known(a[3] or '')
        if not who or not st.mine[who] then return msg('//anon look for <one of your characters> ...') end
        i = 4
    end
    if not a[i] then                             -- just //anon look: the window
        if E.win.open and E.win.who == who then E.win.shut() else E.win.open_up(who); E.front = E.win; ontop.focus() end
        return
    end
    local sub, rest = a[i]:lower(), table.concat(a, ' ', i + 1):lower()
    local whose = who == me and 'You' or hidden(who)
    local function wear(look, text)
        E.wear(who, look); E.win.dirty = true
        msg((look and (whose == 'You' and 'You seem to wear: ' or whose .. ' seems to wear: ') or (whose == 'You' and 'You look' or whose .. ' looks') .. ' ') .. text .. '.')
    end
    local saved = {}
    for n in pairs(st.sets) do saved[#saved + 1] = n end
    table.sort(saved)
    if sub == 'help' then for _, l in ipairs(LOOK_HELP) do windower.add_to_chat(207, l) end
    elseif sub == 'real' or sub == 'off' then
        if not st.looks[who] then return msg('That\'s what is showing already.') end
        wear(nil, 'real again')
    elseif sub == 'random' then
        local l = E.random_look(who)
        if not l then return msg('looks.lua is missing.') end
        wear(l, 'a random set'); msg('It\'s ' .. E.look_text(who) .. '.')
    elseif sub == 'list' then msg(#saved > 0 and 'Saved looks: ' .. table.concat(saved, ', ') or 'No saved looks yet. //anon look save <name> keeps what you wear now.')
    elseif sub == 'next' then
        if #saved == 0 then return msg('No saved looks yet. //anon look save <name> keeps what you wear now.') end
        local at = 0
        for k, n in ipairs(saved) do if st.sets[n] == st.looks[who] then at = k end end
        local n = saved[at % #saved + 1]
        wear(st.sets[n], n)
    elseif sub == 'save' then
        if not rest:find('^%w+$') or rest == 'help' or rest == 'random' or rest == 'real' or rest == 'list' or rest == 'next' then return msg('//anon look save <name>: one word, letters and numbers.') end
        local look = st.looks[who]               -- a look that's showing is saved as it is; otherwise what you wear
        if not look then
            local w = who == me and wearing() or E.worn[who]
            if not w then return msg('I haven\'t seen your gear yet. Change a piece of gear, then try again.') end
            local t = {}
            for k = 1, 5 do t[k] = u16(w, 1 + k * 2) % 0x1000 end
            for k, slot in ipairs(ARMS) do
                local m = u16(w, 11 + k * 2) % 0x1000
                local q = kind(slot, m)
                t[4 + k * 2], t[5 + k * 2] = m == 0 and 98 or q > 0 and q or 97, m
            end
            look = table.concat(t, '.')
        end
        st.sets[rest] = look; S.later(); S.share(); W.dirty = true
        msg('Saved. //anon look ' .. rest .. ' shows it, whatever you wear.')
    elseif sub == 'delete' or sub == 'remove' then
        if not st.sets[rest] then return msg('There\'s no look called that. //anon look list') end
        st.sets[rest] = nil; S.later(); S.share(); W.dirty = true; msg('Deleted.')
    elseif sub == 'set' and rest ~= '' then
        local n, name = find_item('body', rest)
        if not n then return msg('I don\'t know a body piece like that. Wear it and use //anon look save.') end
        local have = {}
        for k, slot in ipairs(SLOTS) do have[k] = 0; for _, m in pairs(items()[slot]) do if m == n then have[k] = n; break end end end
        for k, v in ipairs(parts(st.looks[who])) do if k > 5 then have[k] = v end end
        wear(table.concat(have, '.'), name)
    elseif (sub == 'head' or sub == 'body' or sub == 'hands' or sub == 'legs' or sub == 'feet') and rest ~= '' then
        local n, name = find_item(sub, rest)
        if rest == 'real' then n, name = 0, 'your own ' .. sub end
        if not n then return msg('I don\'t know a piece like that.') end
        local t = parts(st.looks[who] or '0.0.0.0.0')
        for k, slot in ipairs(SLOTS) do if slot == sub then t[k] = n end end
        wear(table.concat(t, '.'), name)
    elseif (sub == 'main' or sub == 'sub' or sub == 'ranged') and rest ~= '' then
        local n, name = find_item(sub, rest)
        if rest == 'real' then n, name = 0, 'your own ' .. sub .. ' weapon' elseif rest == 'none' then n, name = 0, 'nothing in ' .. sub end
        if not n then return msg('I don\'t know a ' .. sub .. ' weapon like that.') end
        local t, q = parts(st.looks[who] or '0.0.0.0.0'), rest == 'none' and 98 or kind(sub, n)
        for k = 6, 11 do t[k] = t[k] or 0 end
        for k, slot in ipairs(ARMS) do if slot == sub then t[4 + k * 2], t[5 + k * 2] = q, n end end
        wear(table.concat(t, '.'), name)
    elseif st.sets[sub] then wear(st.sets[sub], sub)
    else msg('There\'s no look called that. //anon look help') end
end
local TARGETS = {['<t>'] = 't', ['<st>'] = 'st', ['<bt>'] = 'bt', ['<lastst>'] = 'lastst'}
function run(line)
    line = (line or ''):gsub('^%s+', ''):gsub('%s+$', '')
    local a = {}
    for w in line:gmatch('%S+') do a[#a + 1] = w end
    -- <t>, <st>, <bt>, <lastst>: the one you're targeting, by their real name (also when Windower already put the name in)
    for i, w in ipairs(a) do
        local k = TARGETS[w:lower()]
        if k then
            local m = windower.ffxi.get_mob_by_target(k)
            if not m or not m.name or m.name == '' then return msg('Nobody is targeted.') end
            if m.is_npc or (m.id or 0) >= 0x1000000 then return msg('Only players get other names, not NPCs, trusts or monsters.') end
            a[i] = truth(m.name)
            if #a == 1 then return msg('Add the name after it, e.g. //anon <t> Corwin, or //anon <t> random.') end
        end
    end
    local cmd, a1 = (a[1] or ''):lower(), (a[2] or ''):lower()
    if cmd == '' or cmd == 'on' or cmd == 'off' or cmd == 'toggle' then
        local on = not st.on
        if cmd == 'on' then on = true elseif cmd == 'off' then on = false end
        if on ~= st.on then turn(on) else msg(on and 'It\'s on already.' or 'It\'s off already.') end
        if a1 ~= 'here' then S.share(on, true) end
    elseif cmd == 'raw' then                     -- (a command sent exactly as written, Anon changes nothing in it: for finding out what the game takes)
        local line = table.concat(a, ' ', 2)
        if line:sub(1, 1) ~= '/' or line:find('[;\n\r]') then return msg('//anon raw /command ... sends a game command exactly as written, e.g. //anon raw /pcmd add Name') end
        E.resend = line
        windower.send_command('@input ' .. line)
    elseif cmd == 'invitetest' then E.test_start(a[2])
    elseif cmd == 'watch' then                   -- (what Anon does with each command you type, to find out why one didn't work)
        E.watch = not E.watch; msg(E.watch and 'Showing what Anon does with each command you type. //anon watch again to stop.' or 'Stopped showing typed commands.')
    elseif cmd == 'menu' or cmd == 'window' then
        if W.open then W.shut() else W.open_up() end
    elseif cmd == 'list' then
        if not st.on then return msg('It\'s off: everyone has their real name.') end
        for _, q in ipairs(W.rows()) do windower.add_to_chat(207, ('  %s  %s%s'):format(hidden(q[1]), q[2], q[4] and '  (chosen)' or '')) end
        msg(('%d names changed in all. //anon menu shows the real ones under the mouse.'):format(E.count))
    elseif cmd == 'new' then
        if a1 ~= '' then
            local n = known(a[2])
            if not n then return msg('I don\'t know anyone called that.') end
            E.another(n); return msg('Another name for ' .. hidden(n) .. '.')
        end
        st.seed, st.roll = E.new_seed(), {}
        again(); S.share(); msg('Everyone has a new random name. The ones you chose stay.')
    elseif cmd == 'others' then
        if a1 ~= 'on' and a1 ~= 'off' then return msg('//anon others on | off') end
        st.others = a1 == 'on'
        E.kind = {}; E.seen = {}
        if st.on then again(); E.around(); if st.others then E.everyone() end end
        S.later(); S.share(); W.dirty = true
        msg(st.others and 'Everyone gets another name.' or 'Only you and your party get other names.')
    elseif cmd == 'game' then
        local to = ({normal = 'hold', hold = 'hold', strong = 'hold', light = 'frame', frame = 'frame', off = 'off'})[a1]
        if not to then return msg('//anon game normal | light | off') end
        st.game = to; E.tried, E.look, E.why = E.helper ~= nil, 0, nil
        if E.dll then E.dll.mode(0); E.dll = nil end
        E.deep, E.deep_at = nil, nil
        E.game_names(); if st.on then E.whole = true end
        S.later(); W.dirty = true
        msg('Names the game draws: ' .. ({hold = 'normal', frame = 'light (real ones can flash for a moment)', off = 'real'})[to] .. '.')
    elseif cmd == 'members' then
        if a1 ~= 'all' and a1 ~= 'mine' and a1 ~= 'off' then
            return msg('//anon members all | mine | off: the linkshell members list (now: ' .. st.members .. ')')
        end
        st.members = a1; S.later(); E.list_off()
        msg(({all = 'Linkshell members list: everyone gets their shown name.', mine = 'Linkshell members list: only you and your characters.', off = 'Linkshell members list: real names.'})[a1])
    elseif cmd == 'look' or cmd == 'looks' or cmd == 'gear' then E.look_cmd(a)
    elseif cmd == 'clear' or cmd == 'wipe' or cmd == 'scramble' then
        E.wipe = {}
        if a1 == 'all' then say('wipe') end
    elseif cmd == 'check' then
        msg('Version ' .. _addon.version .. ', ' .. (st.on and 'on' or 'off') .. ', ' .. E.count .. ' names changed.')
        msg('Other addons: ' .. (patched() and 'ready (those loaded before Anon was installed need a reload).' or 'addons/libs needs //anon fix.'))
        msg('Names the game draws (' .. st.game .. '): ' .. (E.helper and E.helper.status() or E.why or 'starts with //anon') .. '.')
        local al = E.list_lib()
        msg('Members list (' .. st.members .. '): ' .. (not al and 'libs/_AnonList6.dll could not be loaded' or al.status and al.status() or 'loaded') .. '.')
    elseif cmd == 'fix' then
        if patched() then return msg('Nothing to fix: addons/libs is ready.') end
        local path = windower.windower_path .. 'addons/libs/'
        for _, l in ipairs(LIBS) do
            local ok, s = patched(l[1])
            if not ok then
                local eol = s and s:find('\r\n', 1, true) and '\r\n' or '\n'
                local a, b = (s or ''):find(l[2], 1, true)
                if not a then return msg('libs/' .. l[1] .. '.lua isn\'t the file I know. I left it alone.') end
                local f = io.open(path .. l[1] .. '_before_anon.lua.txt', 'wb')
                if not f then return msg('I can\'t write in addons/libs.') end
                f:write(s); f:close()
                local at = l[3] == 0 and a or b + #eol   -- before that line, or after it
                f = io.open(path .. l[1] .. '.lua', 'wb')
                f:write(s:sub(1, at) .. 'pcall(require, \'anon_names\')                     -- (Anon, by Draylo: other names while //anon is on)' .. eol .. s:sub(at + 1)); f:close()
            end
        end
        msg('Done. Restart your game windows so every addon picks it up.')
    elseif cmd == 'theme' or cmd == 'themes' then
        local at = 1
        for i, n in ipairs(theme_names) do if n == st.theme then at = i end end
        if a1 == 'next' then a1 = theme_names[at % #theme_names + 1] elseif a1 == 'prev' then a1 = theme_names[(at - 2) % #theme_names + 1] end
        if not themes[a1] then return msg('Themes: ' .. table.concat(theme_names, ', ')) end
        st.theme = a1; S.later(); W.dirty = true
    elseif cmd == 'size' then
        local n = tonumber(a1)
        if not n then return msg('//anon size <60-200>, in percent') end
        st.scale = U.clamp(n / 100, 0.6, 2); S.later(); W.dirty = true
    elseif cmd == 'center' or cmd == 'centre' then
        local ws = windower.get_windower_settings()
        st.x, st.y = math.floor((ws.ui_x_res - WIDE * st.scale) / 2), math.floor((ws.ui_y_res - HIGH * st.scale) / 2); S.later()
        if W.open then W.dirty = true else W.open_up() end
    elseif cmd == 'sync' then S.sync()
    elseif cmd == 'demo' then
        W.demo = not W.demo; W.dirty = true
        if E.win.open then E.win.open_up() end
        if W.demo and not W.open then W.open_up() end
        msg(W.demo and 'Demo: made-up names in the window, nothing changes in game. //anon demo again to stop.' or 'Demo off.')
    elseif cmd == 'help' then for _, l in ipairs(HELP) do windower.add_to_chat(207, l) end
    elseif #a == 1 then
        if known(cmd) and cmd ~= 'me' then return msg('That\'s someone you know. Add their new name after it, or "random".') end
        if not cmd:find('^%a+$') then return msg('I don\'t know that. //anon help lists the commands.') end
        choose(me, cmd)
    elseif #a == 2 then
        local n = known(a[1]) or (a[1]:find('^%a+$') and titled(a[1]))
        if not n or not valid(n) then return msg('I don\'t know that. //anon help lists the commands.') end
        if a1 == 'random' then
            st.names[n] = nil; again(); S.share(); msg((n == me and 'You have' or hidden(n) .. ' has') .. ' a random name.')
        else choose(n, a[2]) end
    else msg('I don\'t know that. //anon help lists the commands.') end
end
windower.register_event('addon command', function(...)
    if require('updatecheck').command(...) then return end
    if not st then return msg('Log in first.') end
    run(table.concat({...}, ' '))
end)

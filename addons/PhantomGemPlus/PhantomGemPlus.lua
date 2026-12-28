_addon.name     = 'PhantomGemPlus'
_addon.author   = 'Draylo, from PhantomGem by Wiener and DTR'
_addon.version  = '2.3.2'
_addon.commands = {'phantomgemplus', 'pg'}

--[[
  Buys phantom gems (the key items for the high-tier mission battlefields) with merit points, on this character or on all of
  them at once: //pg <gem>, //pg all <gem> <gem> ... Stand by Trisvain, Raving Opossum or Mimble-Pimble.

  Every game window buys only for its own character, all at the same time. The window you typed in gets one summary.
  What a gem costs, whether you have the merits and whether that character has unlocked it is read from the NPC's own menu
  before anything is bought; a gem counts as bought when the key item is there.

  During a Phantom Gem Campaign a Phantom Gems Box beside the NPC hands out one free gem a day. How its menu is answered isn't
  known ahead: take a gem from it by hand once, with this loaded, and the addon does it the same way for everyone after that.

  Files are per character. Nothing another program sends is ever run as code: messages between the windows are split at | and
  read as words and numbers.

  Rewritten from PhantomGem (Copyright (c) 2026, DTR, Wiener. All rights reserved; BSD licence, see LICENSE.txt).
]]

pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off phantomgemplus: Windower draws them)
require('pack')
local packets = require('packets')
require('updatecheck')                           -- says when a newer version is out (//pg updates off: don't)
require('retire').setup({'PhantomGem'})          -- offers to rename the old PhantomGem folder (//pg retire)
local ontop   = require('ontop')                 -- clicks stay with the window in use, not whatever is under it
local G       = require('gems')
local W       = require('gui')
local anim    = require('anim')
local monthly = require('monthly')
local MINE    = windower.file_exists(windower.addon_path .. 'mine.lua') and require('mine') or nil

local PATH = windower.addon_path
local DATA = PATH .. 'data/'
local LEAVE = 14                                 -- the window closes when you're this many yalms from the NPC
local REACH, STAND, WALK = 5.6, 3.6, 30          -- the game answers within 6 yalms; from this far off they walk up by themselves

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
-- pay: 'merits' or 'box' (the campaign's free gem); who: 'all' or 'me', for the window's Buy button
-- box: how the Phantom Gems Box is answered, by zone; opt: a gem whose answer turned out different, learned by hand
local defaults = {sm = {}, x = 260, y = 160, scale = 1, theme = 'jeuno', open = false, auto = true, walk = true, hold = true, sound = true, scenes = true, models = false,
    who = 'all', pay = 'merits', chosen = {}, picks = {}, last = {}, box = {}, opt = {}, free_day = 0}
local st, me = nil, nil
local S = {}
local online, debugging = {}, false              -- online: your other characters: name -> what they last said
local Q, R = nil, nil                            -- Q: what this character is buying; R: a round this window asked for, and what came of it
local MONTH = nil                                -- this month's objective: {id, name, text, count, gems, label}
local N = {zoned = 0}                            -- what the game says about this character

local function msg(s) windower.add_to_chat(207, '[PhantomGem] ' .. s) end
local function dbg(s) if debugging then windower.add_to_chat(8, '[PhantomGem] ' .. s) end end
local function clean(s) return (tostring(s or ''):gsub('[|\r\n]', ' ')) end
local function ser(v, ind)
    if type(v) ~= 'table' then return type(v) == 'string' and ('%q'):format(v) or tostring(v) end
    local keys, out = {}, {'{\n'}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do out[#out + 1] = ('%s    [%s] = %s,\n'):format(ind, type(k) == 'number' and tostring(k) or ('%q'):format(k), ser(v[k], ind .. '    ')) end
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
    local fn = loadfile(DATA .. me .. '.lua')    -- (this addon's own file, read with nothing to call)
    local ok, t = false, nil
    if fn then setfenv(fn, {}); ok, t = pcall(fn) end
    t = ok and type(t) == 'table' and t or {}
    for k, v in pairs(defaults) do
        if type(t[k]) == type(v) then st[k] = t[k] elseif type(v) == 'table' then st[k] = {} else st[k] = v end
    end
    if not themes[st.theme] then st.theme = defaults.theme end
    if st.who ~= 'me' and st.who ~= 'some' then st.who = 'all' end
    if st.pay ~= 'box' then st.pay = 'merits' end
end
local function sound(n)                          -- AutoWS's: the junction click to choose, the removal sound to untick or take away
    if st and st.sound and windower.play_sound then pcall(windower.play_sound, PATH .. 'sounds/' .. n .. '.wav') end
end
local function focused() return not windower.has_focus or windower.has_focus() end
local function say(...)
    local t = {'phantomgem', ...}
    for i, v in ipairs(t) do t[i] = clean(v) end
    windower.send_ipc_message(table.concat(t, '|'))
end
local function nums(s)                           -- "3,7,19" -> gem numbers, only real ones
    local t = {}
    for k in tostring(s or ''):gmatch('%d+') do local v = tonumber(k); if G.LIST[v] then t[#t + 1] = v end end
    return t
end

----------------------------------------------------------------------------- what the game says about this character
local function u16(d, at) local a, b = d:byte(at, at + 1); return (a or 0) + (b or 0) * 256 end
local function u32(d, at) return u16(d, at) + u16(d, at + 2) * 65536 end
local function has_bit(mask, i) return math.floor(mask / 2 ^ i) % 2 == 1 end
local function zone() local i = windower.ffxi.get_info(); return i and i.logged_in and i.zone or 0 end
local function jst_day() return math.floor((os.time() + 9 * 3600) / 86400) end      -- the campaign's day turns at midnight in Japan
local BIT = {}                                   -- key item id -> gem number
for i = 0, G.LAST do BIT[G.LIST[i][1]] = i end
function N.look()                                -- which gems you hold, as bits; nil while the key items are still loading
    local l = windower.ffxi.get_key_items()
    if not l or not next(l) then return end
    local m = 0
    for _, k in pairs(l) do if BIT[k] then m = m + 2 ^ BIT[k] end end
    local old = N.held
    N.held = m
    if old ~= m then
        if old then N.gained(old, m) end
        W.dirty = true; N.changed = true
    end
end
function N.npc()                                 -- the one who sells gems here: {name, menu ...}, the mob, how far
    local n = G.NPCS[zone()]
    if not n then return nil end
    local m = windower.ffxi.get_mob_by_name(n.name)
    return n, m and m.x and m or nil, m and m.distance and math.sqrt(m.distance) or nil
end
function N.box()                                 -- the campaign's box, if it stands here
    if not G.NPCS[zone()] then return nil end
    for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
        if m.name and m.name:lower() == G.BOX and m.x then return m, m.distance and math.sqrt(m.distance) or nil end
    end
end
local function ask_merits()                      -- what the game asks for when you open the status menu; the answer has your merit points
    N.asked = os.clock()
    packets.inject(packets.new('outgoing', 0x061, {}))
end

----------------------------------------------------------------------------- telling the others
local function mine()
    return {name = me, zone = zone(), far = N.far, merits = N.merits, max = N.merits_max, held = N.held, free = st.free_day == jst_day(), text = N.text or '', tone = N.tone, t = os.clock()}
end
local function tell()
    if not st or not me then return end
    N.told, N.changed = os.clock(), false
    say('st', me, zone(), N.far and math.floor(N.far + 0.5) or '', N.merits or '', N.merits_max or '', N.held or '', st.free_day == jst_day() and 1 or 0, N.text or '', N.tone or '')
end
local function text(s, tone) if N.text ~= s or N.tone ~= tone then N.text, N.tone = s, tone; W.dirty = true; tell() end end
local function everyone()                        -- you first, then the others by name; only those heard from lately
    local l, names = {mine()}, {}
    for n, q in pairs(online) do if os.clock() - q.t < 30 then names[#names + 1] = n end end
    table.sort(names)
    for _, n in ipairs(names) do l[#l + 1] = online[n] end
    return l
end

----------------------------------------------------------------------------- the summary of a round
local HOW = {                                    -- what came of a gem -> what it's called, its colour, a line for the summary
    got    = {'Bought',               'good', 'bought'},
    free   = {'Free Gem',             'good', 'free from the box'},
    has    = {'Already Has It',       'calm', 'already have it'},
    poor   = {'Not Enough Merits',    'bad',  'not enough merits'},
    locked = {'Not Unlocked',         'bad',  'not unlocked (the original battlefield isn\'t cleared)'},
    far    = {'Too Far Away',         'bad',  'too far from the NPC'},
    place  = {'Not At A Gem NPC',     'bad',  'not in a town that sells them'},
    menu   = {'Unknown Menu',         'bad',  'the NPC opened a menu I don\'t know'},
    teach  = {'Show Me The Box First', 'bad', 'the box: take a gem by hand once, so I learn its menu'},
    nobox  = {'No Box Here',          'bad',  'no Phantom Gems Box here (only during a campaign)'},
    used   = {'Free Gem Used Today',  'bad',  'free gem already taken today'},
    no     = {'Refused',              'bad',  'refused'},
    quiet  = {'No Answer',            'bad',  'the NPC didn\'t answer'},
    stuck  = {'Couldn\'t Start',      'bad',  'couldn\'t start (busy, or a menu was open)'},
    stop   = {'Stopped',              'calm', 'stopped'},
}
local ORDER = {'got', 'free', 'has', 'poor', 'locked', 'used', 'far', 'place', 'nobox', 'teach', 'menu', 'no', 'quiet', 'stuck', 'stop'}
local function names_of(l) local t = {}; for i, g in ipairs(l) do t[i] = G.LIST[g][3] end return table.concat(t, ', ') end
local function finish_round()
    local r = R
    R = nil
    if not r then return end
    W.dirty = true
    local alone = #r.who == 1
    for _, g in ipairs(r.gems) do
        local by, line = {}, {}
        for _, n in ipairs(r.who) do
            local c = r.got[n] and r.got[n][g] or 'silent'
            by[c] = by[c] or {}; by[c][#by[c] + 1] = n
        end
        for _, c in ipairs(ORDER) do
            if by[c] then
                line[#line + 1] = alone and HOW[c][3] or #by[c] == #r.who and 'everyone: ' .. HOW[c][3] or ('%s: %s'):format(HOW[c][3], table.concat(by[c], ', '))
            end
        end
        if by.silent then line[#line + 1] = 'no answer: ' .. table.concat(by.silent, ', ') end
        msg(('%s (%s): %s.'):format(G.LIST[g][3], G.LIST[g][4], table.concat(line, '; ')))
    end
    if r.bought then sound('click') end
end
local function result(id, name, list)            -- one character is through: {gem = code}
    if not R or R.id ~= id then return end
    local ok = false
    for _, n in ipairs(R.who) do if n == name then ok = true end end
    if not ok then return end
    if not R.got[name] then R.got[name] = list; R.left = R.left - 1 end
    for _, c in pairs(list) do if c == 'got' or c == 'free' then R.bought = true end end
    if R.left <= 0 then finish_round() end
end

----------------------------------------------------------------------------- talking to the NPC: every character by itself, all at the same time
local T, H = nil, nil                                      -- T: our conversation; H: one you're having yourself, for learning
local function reply(opt, more, stay)
    T.open = stay
    packets.inject(packets.new('outgoing', 0x05B, {['Target'] = T.id, ['Target Index'] = T.index, ['Option Index'] = opt, ['_unknown1'] = more,
        ['Automated Message'] = stay, ['_unknown2'] = 0, ['Zone'] = T.zone, ['Menu ID'] = T.menu}))
    dbg(('answered %d/%d%s'):format(opt, more, stay and '' or ', closed'))
    if not stay then                             -- what the game itself asks for after a menu
        local p = windower.ffxi.get_player()
        if p and p.index then packets.inject(packets.new('outgoing', 0x016, {['Target Index'] = p.index})) end
    end
end
local function hush()                            -- done talking, whatever came of it; never leave a menu open behind us
    if not T then return end
    if T.open and zone() == T.zone then reply(0, 16384, false) end
    T = nil
end
local function walk_off()
    if N.running then windower.ffxi.run(false); N.running = nil end
    if N.sm then N.sm = nil; windower.send_command(MINE.off) end
end
local function done()                            -- this character is through with its list
    local q = Q
    walk_off(); hush()
    Q = nil
    local list, last = {}, nil
    for _, g in ipairs(q.gems) do q.got[g] = q.got[g] or 'stop'; last = q.got[g]; list[#list + 1] = g .. ':' .. last end
    local good = 0
    for _, c in pairs(q.got) do if c == 'got' or c == 'free' then good = good + 1 end end
    if #q.gems > 1 then text(('%d Of %d Bought'):format(good, #q.gems), good == #q.gems and 'good' or 'calm') else text(HOW[last][1], HOW[last][2]) end
    N.text_till = os.clock() + 20
    if q.from == me then result(q.id, me, q.got) else say('res', q.from, q.id, me, table.concat(list, ',')) end
    tell()
end
local function next_gem(code)                    -- what came of the gem at hand; on to the next
    hush()
    Q.got[Q.gems[Q.i]] = code
    dbg(('%s: %s'):format(G.LIST[Q.gems[Q.i]][3], code))
    if code == 'far' or code == 'place' or code == 'nobox' or code == 'teach' or code == 'menu' or code == 'stuck' or code == 'used' or code == 'quiet' or code == 'free' then
        for i = Q.i + 1, #Q.gems do Q.got[Q.gems[i]] = code == 'free' and 'used' or code end         -- the rest would go the same way
        return done()
    end
    Q.i = Q.i + 1
    if Q.i > #Q.gems then return done() end
    Q.t, Q.wait = os.clock(), os.clock() + 0.2
end
local function box_way(g)                        -- the box's answers for this gem, from how you did it once
    local b = st.box[tostring(zone())]
    if type(b) ~= 'table' or type(b.list) ~= 'table' or #b.list == 0 then return nil end
    if not b.base and b.gem ~= g then return nil end
    local t = {}
    for i, a in ipairs(b.list) do t[i] = {i == b.step and b.base and g * 256 + b.base or a[1], a[2], a[3], a[4]} end
    return t, b.menu
end
local function talking(now)
    if zone() ~= T.zone then T.open = false; return next_gem('place') end
    if T.phase == 'ask' then
        if now - T.t > 9 then return next_gem('quiet') end           -- no menu came
        if now - T.sent > 2 then T.sent = now; T.talk() end          -- (asked again: the last talk may not have been over yet)
    elseif T.phase == 'say' then
        local a = T.list[T.n + 1]
        if a and now - T.sent >= (a[4] or 0.4) then
            T.n, T.sent = T.n + 1, now
            reply(a[1], a[2], a[3])
            if T.n == #T.list then T.phase, T.t = 'after', now end
        end
    elseif T.phase == 'after' then
        if T.code then if now - T.t > 0.2 then return next_gem(T.code) end return end        -- (said no: just the menu closing)
        if now - (T.checked or 0) > 0.05 then T.checked = now; N.look() end
        if N.held and has_bit(N.held, T.gem) then
            if T.free then st.free_day = jst_day(); S.later() elseif N.merits then N.merits = math.max(0, N.merits - T.cost) end
            return next_gem(T.free and 'free' or 'got')
        end
        if now - T.t > 6 then return next_gem('no') end
    end
end
local function heard(id, data)                   -- a menu came in. true: we answer it, and the game doesn't draw it
    if not T or T.phase ~= 'ask' or u32(data, 5) ~= T.id then return end
    local full = id == 0x034
    local menu = full and u16(data, 45) or u16(data, 13)
    local mask, merits = full and u32(data, 13) or 0, full and u32(data, 17) or 0
    dbg(('%s: menu %d, on offer %08X, merits %d'):format(T.name, menu, mask, merits))
    local g = T.gem
    local list
    if T.free then
        local way, known = box_way(g)
        if way and menu == known then list = way end
    elseif full and menu == T.expect then
        T.menu = menu
        if merits <= 127 then N.merits = merits; W.dirty = true end
        local opt = tonumber(st.opt[tostring(g)])
        if merits < T.cost then T.code = 'poor'
        elseif not opt and not has_bit(mask, g) then T.code = 'locked'; N.said_no = N.said_no or {}; N.said_no[g] = true end
        list = T.code and {{0, 16384, false, 0.2}} or {{opt or g * 256 + 2, 0, false, 0.3}}
    end
    if not list then                             -- something else than expected: it stays open, yours to read
        T.open = false
        T.phase = 'odd'
        return
    end
    T.menu, T.list, T.n, T.phase, T.sent, T.open = menu, list, 0, 'say', os.clock(), true
    if not T.free then                           -- the NPC's menu takes one answer: given at once
        T.n, T.phase, T.t = 1, 'after', T.sent
        reply(list[1][1], list[1][2], false)
    end
    return true
end
local function work(now)
    if not Q then return end
    if T then
        if T.phase == 'odd' then T.open = false; return next_gem('menu') end
        return talking(now)
    end
    if now < (Q.wait or 0) then return end
    local g = Q.gems[Q.i]
    if not N.held then N.look(); if now - Q.t > 10 then return next_gem('stuck') end return end
    if has_bit(N.held, g) then return next_gem('has') end
    local n, m, far = N.npc()
    if not n then return next_gem('place') end
    if Q.free then
        if st.free_day == jst_day() then return next_gem('used') end
        m, far = N.box()
        if not m then return next_gem('nobox') end
        if not box_way(g) then return next_gem('teach') end
    end
    if not m or not far or far > WALK then return next_gem('far') end
    if now - Q.t > 60 then return next_gem('stuck') end
    local p, self = windower.ffxi.get_player(), windower.ffxi.get_mob_by_target('me')
    if not p or not self or not self.x then return end
    if far > (N.running and STAND + Q.place * 0.2 or REACH) then      -- walk up
        if not st.walk then return next_gem('far') end
        if p.status == 4 or windower.ffxi.get_info().menu_open then text('Close The Open Menu', 'bad'); return end
        if p.status ~= 0 and p.status ~= 5 and p.status ~= 85 then return end
        if MINE and st.hold and not N.sm then N.sm = true; windower.send_command(MINE.on) end
        if not N.running then N.running = {x = self.x, y = self.y, t = now}; pcall(windower.ffxi.follow, -1) end
        local r = N.running
        if (self.x - r.x) ^ 2 + (self.y - r.y) ^ 2 > 0.4 then r.x, r.y, r.t = self.x, self.y, now
        elseif now - r.t > 2.5 then walk_off(); return next_gem('far') end        -- something is in the way
        windower.ffxi.run(math.atan2(-(m.y - self.y), m.x - self.x))
        text('Walking Up', 'busy')
        return
    end
    if N.running then walk_off(); Q.wait = now + 0.4; return end
    if p.status == 5 or p.status == 85 then windower.send_command('input /dismount'); Q.wait = now + 2; return end
    if p.status == 4 or windower.ffxi.get_info().menu_open then text('Close The Open Menu', 'bad'); return end
    if p.status == 33 then windower.send_command('input /heal off'); Q.wait = now + 2; return end
    if p.status ~= 0 then return end
    T = {id = m.id, index = m.index, name = m.name, gem = g, cost = G.LIST[g][2], expect = n.menu, free = Q.free, phase = 'ask', t = now, sent = now, zone = zone(), n = 0}
    local id, index = m.id, m.index
    function T.talk() packets.inject(packets.new('outgoing', 0x01A, {['Target'] = id, ['Target Index'] = index, ['Category'] = 0, ['Param'] = 0})) end
    text('Buying ' .. G.LIST[g][3], 'busy')
    T.talk()
end

----------------------------------------------------------------------------- starting and stopping
local function take(t)                           -- a list to buy, from this window or another
    if Q then done() end
    Q = t
    Q.i, Q.got, Q.t, Q.wait = 1, {}, os.clock(), 0
    for i, n in ipairs(Q.who) do if n == me then Q.place = i - 1 end end
    Q.place = Q.place or 0
    N.text_till = nil
    W.dirty = true
end
local function stop_all()
    say('stop')
    if Q then done() end
    if R then R.till = os.clock() + 0.6 end       -- (the others say how far they got first)
end
-- who: 'me', 'all', 'others', 'some' (the ones chosen in the window), or names: {[name in small letters] = true}
local function buy(gems, who, free)
    if #gems == 0 then return end
    if R or Q then return msg('Still busy with the last one. //pg stop ends it.') end
    local l = {}
    for _, q in ipairs(everyone()) do
        if who == 'all' or who == 'me' and q.name == me or who == 'others' and q.name ~= me or who == 'some' and st.chosen[q.name] or type(who) == 'table' and who[q.name:lower()] then l[#l + 1] = q.name end
    end
    if who == 'some' and #l == 0 then return msg('None of the characters you chose is here. Right-click Just Me to choose again.') end
    if #l == 0 then return msg('None of your other characters has PhantomGemPlus loaded.') end
    if free and #gems > 1 then msg('The box gives one gem a day: only the first one, ' .. G.LIST[gems[1]][3] .. '.'); gems = {gems[1]} end
    local cost = 0
    for _, g in ipairs(gems) do cost = cost + G.LIST[g][2] end
    R = {id = os.time() % 1000000 + math.floor(os.clock() * 1000) % 1000, gems = gems, who = l, left = #l, got = {}, t = os.clock()}
    st.last = {gems = table.concat(gems, ','), free = free and true or false}; S.later()
    msg(('%s for %s%s.'):format(names_of(gems), #l <= 3 and table.concat(l, ', ') or #l .. ' characters', free and ' (free, from the box)' or (' (%d merits%s)'):format(cost, #l > 1 and ' each' or '')))
    local mine_too = false
    for _, n in ipairs(l) do if n == me then mine_too = true end end
    if #l > 1 or not mine_too then say('buy', me, R.id, table.concat(gems, ','), free and 1 or 0, table.concat(l, ',')) end
    if mine_too then take({id = R.id, from = me, gems = gems, who = l, free = free}) end
end

----------------------------------------------------------------------------- setting this month's objective
-- Every character sets it for itself, with the request the game's own Records of Eminence menu sends. Nothing is ever removed
-- to make room, and one that's set or done already is left alone.
local ROE = {}
local SAID = {{'set', 'set for'}, {'on', 'on the list already'}, {'done', 'done this month already'}, {'full', 'the list is full (30), remove one first'}, {'no', 'the game didn\'t take it'}, {'silent', 'no answer'}}
function ROE.mine(from, id)                      -- from: who asked, to be told what came of it
    local function answer(c) if from == me then ROE.result(me, id, c) else say('roeres', from, me, id, c) end; W.dirty = true end
    if not MONTH or MONTH.id ~= id then return answer('no') end      -- (only ever this month's, as this window read it itself)
    local s = monthly.state(id)
    if s == 'on' or s == 'done' or s == 'full' then return answer(s) end
    packets.inject(packets.new('outgoing', 0x10C, {['RoE Quest'] = id}))
    coroutine.schedule(function()
        for _ = 1, 16 do                         -- the game sends the new list
            coroutine.sleep(0.25)
            if not st then return end
            if monthly.state(id) == 'on' then return answer('set') end
        end
        answer('no')
    end, 0)
end
function ROE.result(name, id, code)
    local r = ROE.ask
    if not r or r.id ~= id or r.got[name] or not r.want[name] then return end
    r.got[name] = code; r.left = r.left - 1
    if r.left <= 0 then ROE.finish(r) end
end
function ROE.finish(r)
    if ROE.ask ~= r then return end
    ROE.ask = nil
    local t = {}
    for _, c in ipairs(SAID) do
        local l = {}
        for _, n in ipairs(r.who) do if (r.got[n] or 'silent') == c[1] then l[#l + 1] = n end end
        if #l > 0 then t[#t + 1] = #r.who == 1 and (c[1] == 'set' and 'set' or c[2]) or c[2] .. (c[1] == 'set' and ' ' or ': ') .. (#l == #r.who and 'everyone' or table.concat(l, ', ')) end
    end
    msg(('This month\'s objective (%s): %s.'):format(MONTH and MONTH.label or 'High-Tier Mission Battlefields', table.concat(t, '; ')))
    W.dirty = true
end
function ROE.set(who)                            -- who: as in buy()
    if not MONTH then return end
    local l, want = {}, {}
    for _, q in ipairs(everyone()) do
        if who == 'all' or who == 'me' and q.name == me or who == 'others' and q.name ~= me or who == 'some' and st.chosen[q.name] or type(who) == 'table' and who[q.name:lower()] then l[#l + 1] = q.name; want[q.name] = true end
    end
    if #l == 0 then return msg('None of those characters has PhantomGemPlus loaded.') end
    local r = {id = MONTH.id, who = l, want = want, got = {}, left = #l}
    ROE.ask = r
    if #l > 1 or not want[me] then say('roe', me, MONTH.id, table.concat(l, ',')) end
    if want[me] then ROE.mine(me, MONTH.id) end
    coroutine.schedule(function() ROE.finish(r) end, 6)
end

----------------------------------------------------------------------------- learning from what you do by hand
local function learn_box(z, b, from)             -- b: {menu, list, step, base, gem}
    st.box[tostring(z)] = b; S.later(); W.dirty = true
    if not from then
        local t = {}
        for i, a in ipairs(b.list) do t[i] = ('%d:%d:%d:%s'):format(a[1], a[2], a[3] and 1 or 0, a[4]) end
        say('box', z, b.menu, b.step, b.base or '', b.gem, table.concat(t, ','))
    end
end
function N.gained(old, new)                      -- gems that weren't there a moment ago: did you just pick them yourself?
    local h = H
    if T or not h or os.clock() - h.t > 12 or #h.list == 0 or h.list[#h.list][3] then return end
    local g
    for i = 0, G.LAST do if has_bit(new, i) and not has_bit(old, i) then if g then return end g = i end end
    if not g then return end
    H = nil
    if h.box then
        local step, base
        for i, a in ipairs(h.list) do            -- the answer that carries the gem's number, if it's built like the NPC's
            if g > 0 and math.floor(a[1] / 256) == g then step, base = i, a[1] % 256 end
        end
        st.free_day = jst_day()
        learn_box(h.zone, {menu = h.menu, list = h.list, step = step or 0, base = base, gem = g})
        msg(base and 'Noted how the Phantom Gems Box works. From now on: //pg all free <gem>, or Pay With: Free Box.'
            or ('Noted how you took %s from the Phantom Gems Box. That gem works with //pg all free %s now.'):format(G.LIST[g][3], G.LIST[g][3]:lower()))
    else
        local opt = h.list[#h.list][1]
        if #h.list == 1 and (opt ~= g * 256 + 2 or N.said_no and N.said_no[g]) then
            st.opt[tostring(g)] = opt; S.later()
            say('opt', g, opt)
            msg(('Noted how %s is bought.'):format(G.LIST[g][3]))
        else dbg(('%s: bought by hand with %d'):format(G.LIST[g][3], opt)) end
    end
end
windower.register_event('outgoing chunk', function(id, data, modified, injected)
    if not st or id ~= 0x05B or injected or T then return end
    local z = zone()
    local n = G.NPCS[z]
    if not n then return end
    local m = windower.ffxi.get_mob_by_index(u16(data, 13))
    if not m or not m.name then return end
    local box = m.name:lower() == G.BOX
    if not box and m.name ~= n.name then return end
    local now, menu = os.clock(), u16(data, 19)
    if not H or H.menu ~= menu or H.box ~= box or H.over then H = {menu = menu, box = box, zone = z, list = {}, t = now} end
    H.list[#H.list + 1] = {u16(data, 9), u16(data, 11), data:byte(15) ~= 0, math.min(2, math.max(0.3, math.floor((now - H.t) * 10) / 10))}
    H.t, H.over = now, data:byte(15) == 0
    dbg(('by hand: %s, menu %d, %d/%d%s'):format(m.name, menu, u16(data, 9), u16(data, 11), H.over and ', closed' or ''))
end)

----------------------------------------------------------------------------- packets
windower.register_event('incoming chunk', function(id, data, modified, injected)
    if not st or injected then return end
    if id == 0x034 or id == 0x032 then return heard(id, data)
    elseif id == 0x111 or id == 0x112 then monthly.heard(id, data); W.dirty = true
    elseif id == 0x055 then N.look_at = os.clock() + 0.4                     -- key items changed
    elseif id == 0x063 and data:byte(5) == 2 then
        local m, x = data:byte(11) % 128, data:byte(13)
        if N.merits ~= m or N.merits_max ~= x then N.merits, N.merits_max, N.changed, W.dirty = m, x, true, true end
    end
end)
windower.register_event('zone change', function()
    if not st then return end
    if T then T.open = false end
    walk_off()
    N.zoned, N.far, N.running, N.shut, N.look_at, N.has_box, H = os.clock(), nil, nil, nil, os.clock() + 4, nil, nil
    if Q then next_gem('place') end
    W.dirty = true
end)

----------------------------------------------------------------------------- messages between your windows
local function ipc(m)
    if not st or m:sub(1, 11) ~= 'phantomgem|' then return end
    local f = {}
    for p in (m .. '|'):gmatch('([^|]*)|') do f[#f + 1] = p end
    local what, n = f[2], f[3]
    if what == 'hello' then tell()
    elseif what == 'st' and n and n:match('^%a+$') and n ~= me then
        online[n] = {name = n, zone = tonumber(f[4]) or 0, far = tonumber(f[5]), merits = tonumber(f[6]), max = tonumber(f[7]), held = tonumber(f[8]), free = f[9] == '1', text = f[10] or '', tone = f[11], t = os.clock()}
        W.dirty = true
    elseif what == 'bye' and n then online[n] = nil; W.dirty = true
    elseif what == 'buy' and n and n:match('^%a+$') then
        local who, on = {}, false
        for w in (f[7] or ''):gmatch('%a+') do who[#who + 1] = w; if w == me then on = true end end
        local id, gems = tonumber(f[4]), nums(f[5])
        if on and id and #gems > 0 then take({id = id, from = n, gems = gems, who = who, free = f[6] == '1'}) end
    elseif what == 'res' and n == me then
        local list = {}
        for g, c in (f[6] or ''):gmatch('(%d+):(%a+)') do if HOW[c] and G.LIST[tonumber(g)] then list[tonumber(g)] = c end end
        result(tonumber(f[4]), f[5], list)
    elseif what == 'stop' then if Q then done() end; if R then R.till = os.clock() + 0.6 end
    elseif what == 'box' then
        local z, menu, list = tonumber(n), tonumber(f[4]), {}
        for a, b, c, d in (f[8] or ''):gmatch('(%d+):(%d+):(%d):([%d%.]+)') do list[#list + 1] = {tonumber(a), tonumber(b), c == '1', tonumber(d) or 0.5} end
        local g = tonumber(f[7])
        if z and G.NPCS[z] and menu and #list > 0 and G.LIST[g] then learn_box(z, {menu = menu, list = list, step = tonumber(f[5]) or 0, base = tonumber(f[6]), gem = g}, true) end
    elseif what == 'roe' and n and n:match('^%a+$') then
        for w in (f[5] or ''):gmatch('%a+') do if w == me and tonumber(f[4]) then ROE.mine(n, tonumber(f[4])) end end
    elseif what == 'roeres' and n == me then ROE.result(f[4], tonumber(f[5]), f[6])
    elseif what == 'opt' then
        local g, o = tonumber(n), tonumber(f[4])
        if g and G.LIST[g] and o and o < 65536 then st.opt[tostring(g)] = o; S.later() end
    elseif what == 'look' then
        st.x, st.y, st.scale = tonumber(f[3]) or st.x, tonumber(f[4]) or st.y, math.max(0.6, math.min(2, tonumber(f[5]) or st.scale))
        if themes[f[6] or ''] then st.theme = f[6] end
        st.auto, st.walk, st.hold, st.sound = f[7] == '1', f[8] == '1', f[9] == '1', f[10] == '1'
        if f[11] then st.scenes, st.models = f[11] == '1', f[12] == '1' end
        S.save(); W.dirty = true
    end
end
windower.register_event('ipc message', ipc)
function S.sync()                                -- also what AddonManager's //adm sync runs
    local function b(v) return v and 1 or 0 end
    say('look', st.x, st.y, st.scale, st.theme, b(st.auto), b(st.walk), b(st.hold), b(st.sound), b(st.scenes), b(st.models))
    for z, w in pairs(st.box) do if type(w) == 'table' and w.list then learn_box(tonumber(z), w) end end
    for g, o in pairs(st.opt) do say('opt', g, o) end
    msg('Sent this window\'s place, size, theme and choices to your other characters.')
end
function S.unstick()
    if Q then done() end
    local p = windower.ffxi.get_player()
    local n, m, far = N.npc()
    if n and m and far and far < 6 then          -- tell the NPC we're done, in case it still waits for an answer
        packets.inject(packets.new('outgoing', 0x05B, {['Target'] = m.id, ['Target Index'] = m.index, ['Option Index'] = 0, ['_unknown1'] = 16384,
            ['Automated Message'] = false, ['_unknown2'] = 0, ['Zone'] = zone(), ['Menu ID'] = n.menu}))
    end
    if p and p.status == 4 then
        windower.packets.inject_incoming(0x052, string.char(0, 0, 0, 0, 0, 0, 0, 0))
        windower.packets.inject_incoming(0x052, string.char(0, 0, 0, 0, 1, 0, 0, 0))
    end
end

----------------------------------------------------------------------------- the window (gui.lua draws it)
local C = {good = {130, 235, 130}, bad = {255, 105, 105}, GOLD = {255, 218, 110}, busy = {255, 218, 110}, BLUE = {130, 205, 255}, calm = {175, 175, 182},
    WHITE = {240, 240, 240}, DIM = {135, 135, 145}}
local U = W.U
local WIDE = 956
W.page = 'main'
local DEMO = {{'Alpaca', 3, 74, {0, 19}, 'Bought', 'good'}, {'Bomkin', 4, 61, {0, 19, 26}, 'Bought', 'good'}, {'Cactua', 4, 38, {0}, 'Buying Dawn', 'busy'},
    {'Dhalia', 5, 75, {20}, 'Buying Dawn', 'busy'}, {'Moguta', 3, 8, {0, 24}, 'Not Enough Merits', 'bad'}, {'Tarumaru', 5, 52, {0}, 'Buying Dawn', 'busy'}}
local function demo_rows()
    local l = {}
    for i, d in ipairs(DEMO) do
        local m = 0
        for _, g in ipairs(d[4]) do m = m + 2 ^ g end
        l[i] = {name = d[1], zone = 231, far = d[2], merits = d[3], max = 75, held = m, text = d[5], tone = d[6], t = os.clock()}
    end
    return l
end
local pics = {}
local function pic(g)                            -- the boss's picture
    if pics[g] == nil then
        local f = PATH .. 'pics/' .. g .. '.png'
        pics[g] = windower.file_exists(f) and f or false
    end
    return pics[g] or nil
end
local scenes = {}
local function scene(g)                          -- where it's fought, behind the boss
    if scenes[g] == nil then
        local f = PATH .. 'bg/' .. g .. '.png'
        scenes[g] = windower.file_exists(f) and f or false
    end
    return scenes[g] or nil
end
local spots = {}                                 -- where each boss stands, in the window's own units
local demo_chosen = {}
local function chosen() return W.demo and demo_chosen or st.chosen end
local function chosen_of(rows)                   -- the chosen ones that are here
    local l = {}
    for _, q in ipairs(rows) do if chosen()[q.name] then l[#l + 1] = q.name end end
    return l
end
local function live(f) return function() if W.demo then sound('click') else f() end end end
local function set(k, v) st[k] = v; S.later(); W.dirty = true end
local function picked() local l = {}; for i = 0, G.LAST do if st.picks[tostring(i)] then l[#l + 1] = i end end return l end
local function title(s) return (s:gsub('^%l', string.upper)) end
local function status(q)                         -- what to say about a character that isn't doing anything
    if q.text ~= '' then return q.text, C[q.tone or 'calm'] or C.calm end
    local n = G.NPCS[q.zone]
    if not n then return 'Not At A Gem NPC', C.DIM end
    if not q.far then return 'NPC Not In Sight', C.DIM end
    if q.far <= REACH then return 'Ready', C.good end
    return ('%d Yalms From %s'):format(q.far, n.name:match('^[^%s%-]+')), q.far <= WALK and C.GOLD or C.DIM
end
function W.draw(d)
    local ws = windower.get_windower_settings()
    local th = themes[st.theme]
    local bg, bcol = th[1], th[2] or {150, 160, 180}
    local tile, edge = U.mix(bg, bcol, 0.13), U.mix(bg, bcol, 0.34)
    local hov, soft = U.mix(bg, bcol, 0.27), U.mix(bcol, {255, 255, 255}, 0.35)
    local white = PATH .. 'icons/white.png'
    local function button(x, y, w, h, name, s, act, lit, col, tip, size, alt)
        local hot = d.over(name)
        d.fill(x, y, w, h, (hot or lit) and bcol or edge)
        d.fill(x, y, w, h, (hot or lit) and hov or tile, 1)
        d.lab(x + w / 2, y + h / 2, U.cut(s, size or 9, w - 8), size or 9, col or C.WHITE, 'c')
        d.hit(x, y, w, h, name, act, tip, alt)
    end
    local rows = W.demo and demo_rows() or everyone()
    spots = {}
    local busy = W.demo or R ~= nil or Q ~= nil
    -- the bar
    d.lab(14, 16, 'Phantom Gems', 12, C.GOLD)
    local n = W.demo and G.NPCS[231] or G.NPCS[zone()]
    d.lab(136, 17, U.cut(W.demo and 'Demo: Nothing Here Is Real' or n and ('%s, %s (%s)'):format(n.name, n.town, n.at) or 'Trisvain, Raving Opossum Or Mimble-Pimble Sell Them', 9, 390), 9, soft)
    if MONTH and #MONTH.gems > 0 then             -- this month's objective
        local on = false
        for _, g in ipairs(MONTH.gems) do if st.picks[tostring(g)] then on = true end end
        button(WIDE - 402, 5, 254, 22, 'month', 'Monthly: ' .. MONTH.label, function()
            sound('click')
            local some = chosen_of(rows)
            if W.page ~= 'monthly' then live(function() ROE.set(st.who == 'some' and #some == 0 and 'me' or st.who) end)() end      -- on their lists, too
            if #MONTH.gems == 1 then W.page = 'main'; W.choosing = false; live(function() st.picks[tostring(MONTH.gems[1])] = true; S.later() end)()
            else W.page, W.choosing = W.page == 'monthly' and 'main' or 'monthly', false end
        end, W.page == 'monthly' or on, C.GOLD, 'This month\'s Records of Eminence battlefield. Click to set the objective and pick its gem')
    end
    button(WIDE - 142, 5, 96, 22, 'opts', W.page == 'main' and 'Options' or 'Back', function() W.choosing = false; W.page = (W.page == 'main' or W.page == 'themes') and 'options' or 'main'; sound('click') end, W.page ~= 'main', W.page == 'main' and C.WHITE or C.GOLD, W.page == 'main' and 'Colours, walking up, opening by itself' or W.page == 'themes' and 'Back to the options' or 'Back to the gems')
    button(WIDE - 36, 5, 26, 22, 'close', 'x', function() W.shut() end, false, d.over('close') and C.bad or C.WHITE, 'Close')
    local y = 40

    if W.page == 'main' then
        local TW, TH, PH = 104, 110, 92           -- a tile, and the picture part of it
        for r = 0, 2 do                          -- the gems, nine to a row
            d.hole(10, y, TW * 9 - 1, PH)
            d.pic('row' .. r, white, 7, y - 2, TW * 9 + 5, PH + 4, tile)       -- (a little under the edges, so nothing shows through there)
            for c = 0, 8 do
                local g = r * 9 + c
                local x, key = 10 + c * TW, 'gem' .. g
                local on, hot = st.picks[tostring(g)] or W.demo and (g == 0 or g == 19), d.over(key)
                local have = 0
                for _, q in ipairs(rows) do if q.held and has_bit(q.held, g) then have = have + 1 end end
                d.pic('back' .. g, white, x, y, TW - 1, PH, on and C.GOLD or hot and bcol or tile)
                if c > 0 then d.pic('line' .. g, white, x - 1, y, 1, PH, bg) end
                local f = pic(g)
                local b = scene(g)
                local e = (on or hot) and 2 or 0             -- (a frame of the tile's colour around the one you picked)
                local dim = (on or hot) and 255 or 205
                if b then d.pic('scene' .. g, st.scenes and b or nil, x + e, y + e, TW - 1 - e * 2, PH - e, {dim, dim, dim}) end
                if st.models and anim.has then spots[g] = {on = on, x = x, y = y, w = TW - 1, h = PH, e = e, dim = st.scenes and b and dim, colour = on and C.GOLD or hot and bcol or tile} end
                if f then d.pic('gem' .. g, not (st.models and anim.moving()) and f or nil, x, y + 1, TW - 1, PH - 1) end
                local name = G.LIST[g][3]
                d.fill(x, y + PH, TW - 1, TH - PH, on and U.mix(bg, bcol, 0.58) or hot and hov or edge)
                d.lab(x + (TW - 1) / 2, y + PH + 9, U.cut(name, 8, TW + 2), 8, (on or hot) and C.GOLD or C.WHITE, 'c')
                if G.LIST[g][2] ~= 10 then d.lab(x + 3, y + 8, tostring(G.LIST[g][2]), 8, C.GOLD) end
                if have > 0 then d.lab(x + TW - 4, y + 8, ('%d/%d'):format(have, #rows), 8, have == #rows and C.good or C.BLUE, 'r') end
                local pick = live(function()
                    local k = tostring(g)
                    if st.picks[k] then st.picks[k] = nil; sound('remove') else st.picks[k] = true; sound('click') end
                    S.later()
                end)
                d.hit(x, y, TW - 1, TH, key, function() pick(); if W.demo and st.models then anim.act(g) end end, ('%s: %s, %s. %d merits%s'):format(G.LIST[g][4], G.LIST[g][5], G.LIST[g][6], G.LIST[g][2], g == G.NEWEST and '. The newest one' or ''))
            end
            y = y + TH + 3
        end
        y = y + 5
        -- the characters: merits, the gems they hold, what they're doing
        for r, q in ipairs(rows) do
            if r > 6 then break end
            local pick = W.choosing
            local on, hot = pick and chosen()[q.name], pick and d.over('who' .. r)
            local tile = on and U.mix(bg, bcol, 0.42) or hot and hov or tile
            d.fill(10, y, 150, 26, tile)
            d.lab(85, y + 13, U.cut(q.name, 10, 136), 10, on and C.good or C.WHITE, 'c')
            d.fill(162, y, 78, 26, tile)
            d.lab(201, y + 13, q.merits and ('%d Merits'):format(q.merits) or '-', 9, not q.merits and C.DIM or q.merits < 10 and C.bad or q.merits < 30 and C.GOLD or C.BLUE, 'c')
            if not pick then d.hit(162, y, 78, 26, 'mer' .. r, nil, q.merits and ('%d%s merit points left'):format(q.merits, q.max and ' of ' .. q.max or '') or 'Not known yet') end
            local held = {}
            for g = 0, G.LAST do if q.held and has_bit(q.held, g) then held[#held + 1] = g end end
            local X = 242
            local step = math.min(26.5, 412 / math.max(1, #held - 1))       -- closer together when somebody has a lot
            if #held > 0 then
                d.hole(X, y, 444, 26); d.pic('strip' .. r, white, X - 3, y - 2, 450, 30, tile)
                for i, g in ipairs(held) do
                    local f = pic(g)
                    if f then d.pic('held' .. r .. '_' .. g, f, X + 4 + (i - 1) * step, y + 1, 27, 24) end
                    if not pick then d.hit(X + 4 + (i - 1) * step, y, step, 26, 'held' .. r .. '_' .. g, nil, q.name .. ' has ' .. G.LIST[g][3] .. ' (' .. G.LIST[g][4] .. ')') end
                end
            else
                d.fill(X, y, 444, 26, tile); d.lab(X + 222, y + 13, q.held and 'No Gems' or '-', 9, C.DIM, 'c')
            end
            d.fill(688, y, WIDE - 698, 26, tile)
            local s, col = status(q)
            if pick then s, col = on and 'Chosen' or 'Not Chosen', on and C.good or C.DIM end
            d.lab(688 + (WIDE - 698) / 2, y + 13, U.cut(s, 9, WIDE - 716), 9, col, 'c')
            if pick then
                d.hit(10, y, WIDE - 20, 26, 'who' .. r, function()
                    local c = chosen()
                    if c[q.name] then c[q.name] = nil; sound('remove') else c[q.name] = true; sound('click') end
                    S.later()
                end, on and 'Click to leave ' .. q.name .. ' out' or 'Click to choose ' .. q.name)
            end
            y = y + 28
        end
        y = y + 6
        -- buying
        local l = W.demo and {0, 19} or picked()
        local cost = 0
        for _, g in ipairs(l) do cost = cost + G.LIST[g][2] end
        local some = chosen_of(rows)
        local all = st.who == 'all'
        local many = all or st.who == 'some' and #some > 1
        local function pair(x, a, b)             -- two choices side by side
            for i, o in ipairs({a, b}) do button(x + (i - 1) * 92, y, 90, 28, o[1], o[2], function() set(o[3], o[4]); sound('click') end, o[5], o[5] and C.good or C.WHITE, o[6], nil, o[7]) end
        end
        if W.choosing then                       -- the rows above are being clicked
            local function every(on) for _, q in ipairs(rows) do chosen()[q.name] = (on == true or on == q.name) or nil end S.later(); sound('click') end
            button(10, y, 90, 28, 'wall', 'Everyone', function() every(true) end, #some == #rows, #some == #rows and C.good or C.WHITE, 'Choose all of them')
            button(102, y, 90, 28, 'wme', 'Just Me', function() every(rows[1].name) end, false, C.WHITE, 'Choose this character only')
            button(204, y, WIDE - 214, 28, 'done', #some == 0 and 'Click The Characters Above' or ('Done: %s'):format(#some > 3 and #some .. ' Characters' or table.concat(some, ', ')), function()
                W.choosing = false
                if #some == 0 or #some == 1 and some[1] == rows[1].name then st.who = 'me' else st.who = 'some' end
                S.later(); sound('click')
            end, #some > 0, #some > 0 and C.good or C.GOLD, 'Back to the gems', 10)
        else
        local mine = st.who == 'some' and #some > 0 and (#some == 1 and some[1] or #some .. ' Chosen') or 'Just Me'
        pair(10, {'wall', 'Everyone', 'who', 'all', all, 'Buy for all your characters'},
            {'wme', mine, 'who', next(chosen()) and #some > 0 and not (#some == 1 and some[1] == rows[1].name) and 'some' or 'me', not all,
            (st.who == 'some' and #some > 0 and 'Buy for ' .. table.concat(some, ', ') or 'Buy for this character only') .. '  (Right-Click To Choose Which Characters)', function()
                W.choosing = true
                if #some == 0 then chosen()[rows[1].name] = true end
                sound('click')
            end})
        pair(204, {'pmer', 'Merits', 'pay', 'merits', st.pay == 'merits', 'Pay with merit points'},
            {'pbox', 'Free Box', 'pay', 'box', st.pay == 'box', 'The campaign\'s Phantom Gems Box: one free gem a day. ' .. (next(st.box) and '' or 'Take one by hand once, so I learn its menu')})
        local s = busy and 'Stop' or #l == 0 and 'Pick Some Gems' or st.pay == 'box' and ('Get %s Free'):format(G.LIST[l[1]][3]) or ('Buy %d Gem%s (%d Merits%s)'):format(#l, #l == 1 and '' or 's', cost, many and ' Each' or '')
        button(398, y, 444, 28, 'buy', s, live(function()
            if busy then sound('remove'); stop_all()
            elseif #l > 0 then sound('click'); buy(l, st.who == 'some' and #some == 0 and 'me' or st.who, st.pay == 'box') end
        end), busy or #l > 0, busy and C.bad or #l > 0 and C.good or C.DIM, busy and 'Everyone stops' or #l > 0 and names_of(l) or 'Click the gems you want', 10)
        button(846, y, WIDE - 856, 28, 'clear', 'Clear', live(function() st.picks = {}; S.later(); sound('remove') end), false, #l > 0 and C.WHITE or C.DIM, 'Unpick everything')
        end
        y = y + 42
    elseif W.page == 'monthly' and MONTH then    -- several battles count: pick one
        local l = MONTH.gems
        local w, h = 170, 151
        d.lab(WIDE / 2, y + 10, 'Any One Of These Counts For This Month. Click The One You Want', 10, C.GOLD, 'c')
        local a = W.demo and 'on' or monthly.state(MONTH.id)
        d.lab(WIDE / 2, y + 30, ({on = 'The Objective Is On This Character\'s List', done = 'This Character Has Done It This Month', full = 'This Character\'s Objective List Is Full: Remove One First', off = ROE.ask and 'Setting The Objective...' or 'Not On This Character\'s List Yet'})[a or ''] or MONTH.name, 9, a == 'full' and C.bad or a == 'off' and C.GOLD or a and C.good or soft, 'c')
        y = y + 48
        local x0 = (WIDE - #l * (w + 8) + 8) / 2
        for i, g in ipairs(l) do
            local x, key = x0 + (i - 1) * (w + 8), 'mon' .. g
            local on, hot = st.picks[tostring(g)], d.over(key)
            d.hole(x, y, w, h)
            d.pic('monback' .. g, white, x - 2, y - 2, w + 4, h + 4, on and C.GOLD or hot and bcol or tile)
            local e = (on or hot) and 2 or 0
            local b, f = scene(g), pic(g)
            if b then d.pic('monscene' .. g, st.scenes and b or nil, x + e, y + e, w - e * 2, h - e) end
            if f then d.pic('monpic' .. g, f, x, y + 1, w, h - 1) end
            d.fill(x, y + h, w, 26, on and U.mix(bg, bcol, 0.58) or hot and hov or edge)
            d.lab(x + w / 2, y + h + 13, G.LIST[g][3], 10, (on or hot) and C.GOLD or C.WHITE, 'c')
            d.hit(x, y, w, h + 26, key, live(function()
                for _, o in ipairs(l) do if o ~= g then st.picks[tostring(o)] = nil end end
                st.picks[tostring(g)] = true
                S.later(); sound('click'); W.page = 'main'
            end), ('%s, %s. %d merits'):format(G.LIST[g][4], G.LIST[g][5], G.LIST[g][2]))
        end
        y = y + h + 38
    elseif W.page == 'themes' then
        for i, name in ipairs(theme_names) do
            local t = themes[name]
            local x, yy = 10 + ((i - 1) % 5) * 188, y + math.floor((i - 1) / 5) * 34
            local on, hot = st.theme == name, d.over('th' .. i)
            d.fill(x, yy, 184, 30, (on or hot) and C.WHITE or t[2] or {150, 160, 180}); d.fill(x, yy, 184, 30, t[1], on and 2 or 1)
            d.lab(x + 92, yy + 15, title(name), 9, on and C.GOLD or t[2] or C.WHITE, 'c')
            d.hit(x, yy, 184, 30, 'th' .. i, function() set('theme', name); sound('click') end, 'Use these colours')
        end
        y = y + math.ceil(#theme_names / 5) * 34 + 8
    else                                         -- options
        local l = {}
        local function add(...) l[#l + 1] = {...} end
        local function tick(k, s, tip)
            add(k, s .. ': ' .. (st[k] and 'On' or 'Off'), function() set(k, not st[k]); sound(st[k] and 'click' or 'remove') end, st[k], st[k] and C.good or C.bad, tip)
        end
        tick('auto', 'Open At The NPC', 'Opens by itself when you walk up to the NPC, in the window you\'re playing')
        tick('walk', 'Walk Up', 'Characters within ' .. WALK .. ' yalms walk up to the NPC by themselves')
        if MINE then tick('hold', MINE.label, MINE.tip) end
        tick('sound', 'Sounds', 'Click sounds')
        tick('scenes', 'Backgrounds', 'Where each boss is fought, behind its picture')
        tick('models', 'Moving Models', 'The bosses stand on their tiles, and the ones you pick keep attacking. Takes a moment to load')
        add('themes', 'Theme: ' .. title(st.theme), function() W.page = 'themes'; sound('click') end, false, C.WHITE, 'Pick the colours')
        add('sync', 'Copy To Everyone', live(function() S.sync(); sound('click') end), false, C.BLUE, 'This window\'s place, size, colours and choices, on all your characters')
        add('demo', W.demo and 'Demo: On' or 'Demo: Off', function() W.demo = not W.demo; sound(W.demo and 'click' or 'remove') end, W.demo, W.demo and C.good or C.WHITE, 'Made-up characters, for a look or a picture')
        add('unstick', 'Unstick', live(function() S.unstick(); sound('click') end), false, C.WHITE, 'If this character can\'t move or act after a menu')
        for i, b in ipairs(l) do                 -- four to a row, a shorter last row in the middle
            local r = math.floor((i - 1) / 4)
            local n = math.min(4, #l - r * 4)
            button((WIDE - n * 235 + 4) / 2 + (i - 1) % 4 * 235, y + r * 34, 231, 28, b[1], b[2], b[3], b[4], b[5], b[6])
        end
        y = y + (math.ceil(#l / 4) - 1) * 34
        y = y + 42
    end
    local tip = W.tip()
    d.lab(WIDE / 2, y, U.cut(tip or 'Drag to move. Ctrl + wheel: size. Esc: close.', 9, WIDE - 28), 9, tip and soft or C.DIM, 'c')
    local high = y + 14
    W.high_now = high
    local k = math.min(st.scale, (ws.ui_y_res - 4) / high, (ws.ui_x_res - 4) / WIDE)
    W.scale_now = k
    return {w = WIDE, h = high, x = st.x, y = st.y, k = k, bg = bg, bcol = bcol, bar = U.mix({0, 0, 0}, bcol, 0.26), bw = th[2] and math.max(1, U.round(2 * k)) or 1, top = 32}
end
function W.moved(x, y) st.x, st.y = x, y end
W.newer = ontop.newer
function W.size(by)
    local n = U.clamp(U.round((st.scale + by) * 100) / 100, 0.6, 2)
    if n == st.scale then return end
    if W.geo then st.x, st.y = U.round(W.geo.x + (W.geo.w - WIDE * n) / 2), W.geo.y end       -- grows around its middle
    st.scale = n; S.later(); W.dirty = true
end
function W.open_up(by_itself)
    W.itself = by_itself
    N.near = nil                                 -- (opened far from the NPC, it stays until you've been there)
    if not st.open and not by_itself then st.open = true; S.later() end
    if not N.merits and (not N.asked or os.clock() - N.asked > 20) then ask_merits() end
    say('hello')
    W.page, W.choosing = 'main', false
    W.show(); ontop.focus()
end
function W.shut(keep)
    W.close(); ontop.release()
    if keep then return end
    N.shut = true                                -- not again by itself until you've been away from the NPC
    if st and st.open then st.open = false; S.later() end
end
-- each frame: the moving bosses, where the window has room for them
local under
function W.first()                               -- the tiles' pictures, before the models that stand on them are made
    if not under then
        under = {}
        for r = 0, 2 do
            under[#under + 1] = 'row' .. r
            for g = r * 9, r * 9 + 8 do for _, k in ipairs({'back', 'line', 'scene', 'gem'}) do under[#under + 1] = k .. g end end
        end
    end
    W.reserve(under)
end
local shown, sx, sy, k = {}, 0, 0, 1
function W.bosses(now)
    if W.geo and not W.staged then shown, sx, sy, k = spots, W.geo.x, W.geo.y, W.scale_now end       -- (another page getting ready: this one is still up)
    if not (W.open and W.revealed and W.geo and st.models and next(shown)) or W.ghosting then return anim.rest(now) end
    local function px(x, y, w, h, c)
        local a, b = sx + U.round(x * k), sy + U.round(y * k)
        return {x = a, y = b, w = sx + U.round((x + w) * k) - a, h = sy + U.round((y + h) * k) - b, colour = c}
    end
    local rows, place = {}, {}
    for r = 0, 2 do local s = shown[r * 9]; rows[r + 1] = px(s.x, s.y + 1, s.w * 9 + 8, s.h - 1) end
    for g, s in pairs(shown) do
        place[g] = px(s.x, s.y, s.w, s.h, s.colour)
        place[g].on = s.on
        place[g].boss = px(s.x, s.y + 1, s.w, s.h - 1)
        if s.dim then place[g].scene = px(s.x + s.e, s.y + s.e, s.w - s.e * 2, s.h - s.e, {s.dim, s.dim, s.dim}) end
    end
    if anim.tick(now, rows, place, tonumber((W.hover or ''):match('^gem(%d+)$'))) then W.dirty = true end
end

local ctrl, esc = false, false
windower.register_event('keyboard', function(dik, down, flags, blocked)
    if dik == 29 or dik == 157 then ctrl = down end
    if dik ~= 1 then return end                  -- Esc closes the window if it's the last thing you opened or clicked; the game doesn't see it
    if not down then local mine = esc; esc = false; return mine or nil end
    if esc then return true end                  -- (held down)
    if blocked or not st or not W.open or not W.revealed or not ontop.focused() or windower.ffxi.get_info().chat_open then return end
    esc = true
    if W.choosing then W.choosing = false; W.dirty = true else W.shut() end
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
    if t == 5 and W.press_alt then               -- the same for a right click
        local was, h = W.press_alt, W.hit(x, y)
        W.press_alt = nil
        if h and h.name == was and h.alt then h.alt(); W.dirty = true end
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
    elseif t == 4 then W.press_alt = h and h.alt and h.name or nil
    elseif t == 10 then
        if ctrl then W.size(delta > 0 and 0.05 or -0.05)
        else return end                          -- a plain wheel still zooms the camera
    end
    return true
end, {
    windows = function() return st and W.open and W.geo and W.revealed and {W.geo} or nil end,
    busy = function() return W.drag or W.press or W.press_alt end,
    raise = function() W.raise() end,
}))

----------------------------------------------------------------------------- every frame
local last = {work = 0, look = 0}
windower.register_event('prerender', function()
    if not st then return end
    local now = os.clock()
    if S.due and now >= S.due then S.save() end
    if N.look_at and now >= N.look_at then N.look_at = nil; N.look() end
    if R and R.till and now > R.till then finish_round() end
    if Q and now - last.work > 0.03 then last.work = now; work(now) end
    if now - last.look > 1 then                  -- once a second: where the NPC is, who's still there, what's new
        last.look = now
        local _, _, far = N.npc()
        far = far and math.floor(far + 0.5) or nil
        if far ~= N.far then N.far = far; if W.open then W.dirty = true end; if not far or not N.told or now - N.told > 2 then N.changed = true end end
        if not N.held and now - N.zoned > 5 then N.look() end
        if N.text and N.text_till and now > N.text_till and not Q then N.text_till = nil; text(nil) end
        if N.changed or now - (N.told or -99) > 10 then tell() end
        for n, q in pairs(online) do if now - q.t > 30 then online[n] = nil; W.dirty = true end end
        if R and now - R.t > 25 + 10 * #R.gems * #R.who then finish_round() end
        if far and far <= 8 then
            if st.auto and not W.open and not N.shut and focused() then W.open_up(true) end
            if W.open then N.near = true end
        elseif not far or far > LEAVE then       -- walked off: it closes, and opens again when you come back
            N.shut = nil
            if W.open and (N.near or W.itself) and not R and not Q and not W.demo then
                N.near = nil
                W.shut(); N.shut = nil
            end
        end
        N.warm = st.models and anim.has and far and far <= 30 and focused()      -- the moving models, ready before the window is
    end
    W.tick(now)
    W.bosses(now)
    if N.warm and not W.open then W.first(); anim.warm(now) end
end)

----------------------------------------------------------------------------- start / stop
local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    anim.who = me; anim.tidy()
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    S.load(); online = {}
    if not W.sm and (tonumber(st.sm.cw) or 0) > 0.1 and st.sm.lh and st.sm.step then      -- how big a background's characters are, measured another time
        W.sm = {}; for k, v in pairs(st.sm) do W.sm[k] = v end
    end
    W.on_measured = function() if st then st.sm = {}; for k, v in pairs(W.sm) do st.sm[k] = v end; S.later() end end
    N = {zoned = name and os.clock() or os.clock() - 5, npc = N.npc, box = N.box, look = N.look, gained = N.gained}
    if not name then N.look(); ask_merits() end
    monthly.forget()
    if not name then for _, id in ipairs({0x111, 0x112}) do monthly.heard(id, windower.packets.last_incoming(id)) end end
    say('hello'); tell()
    if st.open then W.open_up() end
    coroutine.schedule(function()                -- this month's objective, once
        if N.month ~= nil or not windower.ffxi_path then return end
        N.month = false
        local t, why = monthly.read(windower.ffxi_path, function() coroutine.sleep(0.02) end)      -- (not in a pcall: it couldn't pause)
        if t then
            t.gems, t.label = monthly.gems(t.text, G.LIST, G.LAST)
            MONTH = t
        else MONTH = nil; N.no_month = why == 'none' and 'none' or 'files' end
        W.dirty = true
    end, 1)
end
local function stop()
    if not st then return end
    if Q then done() end
    R = nil
    say('bye', me); S.save()
    W.demo = false; W.shut(true)
    st, me, H = nil, nil, nil
end
windower.register_event('load', function() if windower.ffxi.get_info().logged_in then start() end end)
windower.register_event('login', function(name) coroutine.schedule(function() if not st then start(name) end end, 2) end)
windower.register_event('logout', stop)
windower.register_event('unload', function() stop(); anim.destroy(); W.destroy(); W.pics_gone() end)

----------------------------------------------------------------------------- commands
local HELP = {
    '//pg                          open or close the window',
    '//pg <gem> ...                buy for this character, one gem or several: //pg shadow lord dawn',
    '//pg all <gem> ...            buy for all your characters          //pg others <gem>   everyone but this one',
    '//pg <character> <gem> ...    buy for one of your characters, or several: //pg <character> <character> <gem>',
    '//pg [all] free <gem>         the campaign\'s free gem of the day, from the Phantom Gems Box',
    '//pg monthly                  this month\'s Records of Eminence battlefield, and its gem      //pg all monthly   buy it for everyone',
    '//pg monthly set              put it on this character\'s list    //pg all monthly set   on everyone\'s',
    '//pg again                    the last purchase once more          //pg stop   everyone stops',
    '//pg list                     every gem, its number and names      //pg who    everyone\'s merits and gems',
    '//pg unstick                  if this character can\'t move or act after a menu',
    '//pg auto | walk | sound      switch: open at the NPC, walk up, sounds      //pg forget   forget what was learned by hand',
    '//pg backgrounds | models     switch: the places behind the bosses, the bosses moving (the ones picked attack)',
    '//pg theme <name>|next|prev   //pg size <60-200>   //pg center   //pg sync   //pg demo   //pg debug',
    '//pg updates                  is there a newer version?       //pg updates off   don\'t tell me      //pg retire   put the old PhantomGem away',
}
local FLIP = {auto = {'auto', 'Open at the NPC'}, walk = {'walk', 'Walk up to the NPC'}, sound = {'sound', 'Sounds'}, sounds = {'sound', 'Sounds'},
    hold = MINE and {'hold', MINE.label} or nil,
    backgrounds = {'scenes', 'Backgrounds'}, background = {'scenes', 'Backgrounds'}, models = {'models', 'Moving models'}}
local function monthly_says()                    -- //pg monthly
    if not MONTH then return msg(N.no_month == 'none' and 'This month\'s Records of Eminence have no high-tier battlefield objective.' or N.no_month and 'Couldn\'t read this month\'s objective from the game\'s files.' or 'Still reading this month\'s objective. Try again in a moment.') end
    msg(('This month: %s'):format(MONTH.text:gsub('^%(Monthly%)%s*', '')))
    if #MONTH.gems == 0 then return msg('I don\'t know which gem that is. //pg list shows them all.') end
    msg(('Gem%s: %s%s'):format(#MONTH.gems > 1 and 's' or '', names_of(MONTH.gems), #MONTH.gems > 1 and ' (any one of them counts)' or ''))
    local s = monthly.state(MONTH.id)
    if s then msg(({on = 'It\'s on this character\'s list.', done = 'This character has done it this month.', full = 'It isn\'t on this character\'s list, and the list is full (30).', off = 'It isn\'t on this character\'s list yet.'})[s]) end
    msg('Set it: //pg monthly set, or //pg all monthly set')
    msg('Get it: //pg me monthly, or //pg all monthly' .. (#MONTH.gems > 1 and (' (that takes %s; name another one if you like)'):format(G.LIST[MONTH.gems[1]][3]) or ''))
end
local function shop(line)                        -- [all | others | me | <character> <character> ...] [free] <gems>
    local who, free = 'me', false
    while true do
        local w, rest = line:match('^(%S+)%s*(.*)$')
        if not w then break end
        local l = w:lower()
        if l == 'all' or l == 'others' or l == 'me' then who = l
        elseif l == 'free' or l == 'box' then free = true
        elseif l == 'buy' then                   -- (just a word)
        else
            local known = l == me:lower()
            for n, q in pairs(online) do if n:lower() == l and os.clock() - q.t < 30 then known = true end end
            if not known then break end
            if type(who) ~= 'table' then who = {} end          -- one after the other: all of them
            who[l] = true
        end
        line = rest
    end
    local word = line:lower():match('^monthly%s+set$') or line:lower():match('^set%s+monthly$')
    if word then if MONTH then return ROE.set(who) end return monthly_says() end
    if line == '' then return msg('Which gem? //pg all shadow lord, or //pg list for all of them.') end
    if line:lower() == 'again' then
        local l = nums(st.last.gems)
        if #l == 0 then return msg('Nothing bought yet.') end
        return buy(l, who, free or st.last.free == true)
    end
    if (' ' .. line:lower() .. ' '):find('%smonthly%s') then       -- this month's gem, among others or alone
        if not MONTH or #MONTH.gems == 0 then return monthly_says() end
        local g = MONTH.gems[1]
        for _, i in ipairs(MONTH.gems) do if st.picks[tostring(i)] then g = i; break end end       -- (the one picked in the window, if it's one of them)
        line = (' ' .. line .. ' '):gsub('%s[Mm][Oo][Nn][Tt][Hh][Ll][Yy]%s', ' ' .. g .. ' ')
    end
    local l, bad, like = G.find(line)
    if not l then
        return msg(#like > 1 and ('"%s" could be %s. Type a bit more.'):format(bad, names_of(like)) or ('I don\'t know a gem called "%s". //pg list shows them all.'):format(bad))
    end
    if #l == 0 then return msg('Which gem? //pg list shows them all.') end
    buy(l, who, free)
end
windower.register_event('addon command', function(...)
    if require('updatecheck').command(...) then return end
    if require('retire').command(...) then return end
    if not st then return msg('Log in first.') end
    local line = table.concat({...}, ' '):gsub('^%s+', ''):gsub('%s+$', '')
    local cmd, rest = line:match('^(%S*)%s*(.*)$')
    cmd = cmd:lower()
    local a1 = rest:match('^(%S*)'):lower()
    if cmd == '' or cmd == 'gui' or cmd == 'window' then if W.open then W.shut() else W.open_up() end
    elseif cmd == 'stop' then stop_all(); msg('Stopped.')
    elseif cmd == 'list' then
        for i = 0, G.LAST do local g = G.LIST[i]; windower.add_to_chat(207, ('%2d  %s (%s), %d merits: %s'):format(i, g[3], g[4], g[2], (g[7]:gsub(' ', ', ')))) end
    elseif cmd == 'who' or cmd == 'status' or cmd == 'merits' then
        for _, q in ipairs(everyone()) do
            local l = {}
            for g = 0, G.LAST do if q.held and has_bit(q.held, g) then l[#l + 1] = g end end
            msg(('%s: %s merits, %s'):format(q.name, q.merits or '?', #l > 0 and names_of(l) or 'no gems'))
        end
    elseif (cmd == 'monthly' or cmd == 'month' or cmd == 'roe') and rest == '' then monthly_says()
    elseif cmd == 'unstick' or cmd == 'unstuck' or cmd == 'reset' then S.unstick(); msg('Let go of whatever menu was open.')
    elseif cmd == 'forget' then st.box, st.opt = {}, {}; S.later(); W.dirty = true; msg('Forgot the box and the gems learned by hand.')
    elseif FLIP[cmd] and rest == '' or FLIP[cmd] and (a1 == 'on' or a1 == 'off') then
        local k = FLIP[cmd]
        if a1 == '' then st[k[1]] = not st[k[1]] else st[k[1]] = a1 == 'on' end
        S.later(); W.dirty = true; msg(k[2] .. ': ' .. (st[k[1]] and 'on' or 'off'))
    elseif cmd == 'theme' or cmd == 'themes' then
        local at = 1
        for i, n in ipairs(theme_names) do if n == st.theme then at = i end end
        if a1 == 'next' then a1 = theme_names[at % #theme_names + 1] elseif a1 == 'prev' then a1 = theme_names[(at - 2) % #theme_names + 1] end
        if not themes[a1] then return msg('Themes: ' .. table.concat(theme_names, ', ')) end
        st.theme = a1; S.later(); W.dirty = true; msg('Theme: ' .. a1)
    elseif cmd == 'size' then
        local n = tonumber(a1)
        if not n then return msg('//pg size <60-200>, in percent') end
        st.scale = math.max(0.6, math.min(2, n / 100)); S.later(); W.dirty = true
    elseif cmd == 'center' or cmd == 'centre' or cmd == 'resetpos' then
        local ws = windower.get_windower_settings()
        st.x, st.y = math.floor((ws.ui_x_res - WIDE * st.scale) / 2), math.floor((ws.ui_y_res - (W.high_now or 480) * st.scale) / 2); S.later()
        if W.open then W.dirty = true else W.open_up() end
    elseif cmd == 'sync' then S.sync()
    elseif cmd == 'demo' then
        W.demo = not W.demo; W.page = 'main'; W.dirty = true
        if W.demo and not W.open then W.open_up() end
        msg(W.demo and 'Demo: made-up characters in the window. //pg demo again to stop.' or 'Demo off.')
    elseif cmd == 'debug' then debugging = not debugging; msg('Debug ' .. (debugging and 'on: menus and answers are shown in chat.' or 'off.'))
    elseif cmd == 'help' then for _, h in ipairs(HELP) do windower.add_to_chat(207, h) end
    else shop(line) end
end)

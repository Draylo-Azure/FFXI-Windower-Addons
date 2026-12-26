-- Segments: Copyright (c) 2026, Draylo. All rights reserved.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
--[[
  segphone.lua - part of Segments (Draylo). Was the Moglophone addon (1.1.2), moved in with Segments 5.0.

  Gets the Moglophone key item (Odyssey, Sheol A-C) from the ??? in Rabao for every character you have on, whenever it's
  off its 20 hour cooldown. Off until you turn it on (//seg phone on): then Segments has to be loaded on each character
  that should get one; it does this even in windows that only tally.

  Each game window looks after its own character: standing close to the ???, it asks the moogle. If it's too early he says how
  long is left; that's noted and he's asked again when it's over. If it's ready, the key item is taken. The menu is
  answered without being drawn. From a little further away the character walks up to him first, when there's something to ask.
  The windows take turns, never two at once.

  How the moogle's menu is answered (menu 2001; the numbers were worked out by OdyPro, github.com/staticvoid0/OdyPro):
    touch the ???          0x01A out -> 0x034 in, its first parameter byte 0 if he has nothing else to say first
    "Moglophone, please"   0x05B out, option 1 -> 0x05C in: 2, how many, unit (0 hours, 1 minutes, 2 seconds) if it's too early
    take it                0x05B out, option 4, ends the menu        or leave: option 0 / 16384

  //seg phone help lists the commands. Settings: data/phone_<character>.lua, one file each (the look - place, size,
  theme - is copied to your other characters by AddonManager's //adm sync, like the rest of Segments).
]]

require('pack')
local packets = require('packets')
local ontop   = require('ontop')
local P = {}                                     -- what segments.lua sees                 -- clicks stay with the window in use, not whatever is under it

local DATA = windower.addon_path .. 'data/'
local OLD_DIRS = {'Moglophone', 'MoglophoneOLD'}  -- where the old addon kept each character's times: read once, if there's no file here yet
local KI, RABAO, INDEX, MENU = 3212, 247, 151, 2001
local COOLDOWN, REACH = 20 * 3600, 5.8
local WALK, STOP = 25, 4                        -- walks to the ??? from this many yalms away, and stops this close
local SETTLE, PAUSE = 5, 5                      -- seconds after zoning before anything is done; pause after you take over a walk
-- keys that move you: W A S D, the arrows, the number pad's 1-4 and 6-9
local MOVE_KEYS = {[17] = true, [30] = true, [31] = true, [32] = true, [200] = true, [203] = true, [205] = true, [208] = true,
    [71] = true, [72] = true, [73] = true, [75] = true, [77] = true, [79] = true, [80] = true, [81] = true}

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
-- at: when the next one is ready (PC clock, 0 = not known); mates: name -> {at, has, on}, as last heard
local defaults = {sm = {}, x = 300, y = 200, scale = 1, theme = 'moogle', open = false, on = false, walk = true, at = 0, told = 0, mates = {}}
local st, me = nil, nil
local S, M, W = {}, {}, require('segphone_gui')           -- settings, the moogle, window
local online, debugging = {}, false              -- online: your characters that are on now: name -> what they're doing
local run

local function msg(s) windower.add_to_chat(207, '[Segments] ' .. s) end
local function dbg(s) if debugging then windower.add_to_chat(8, '[Segments] Moglophone: ' .. s) end end
local function nice(n) return n:sub(1, 1):upper() .. n:sub(2) end
local RESERVED = {}
for w in ('and break do else elseif end false for function if in local nil not or repeat return then true until while'):gmatch('%a+') do RESERVED[w] = true end
local function ser(v, ind)
    if type(v) ~= 'table' then return type(v) == 'string' and ('%q'):format(v) or tostring(v) end
    local keys, out = {}, {'{\n'}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local key = (type(k) == 'string' and k:match('^[%a_][%w_]*$') and not RESERVED[k]) and k or ('[%q]'):format(k)
        out[#out + 1] = ('%s    %s = %s,\n'):format(ind, key, ser(v[k], ind .. '    '))
    end
    out[#out + 1] = ind .. '}'
    return table.concat(out)
end
function S.save()
    S.due = nil
    if not st or not me then return end
    local f = io.open(DATA .. 'phone_' .. me:lower() .. '.lua', 'w')
    if not f then return end
    f:write('return ' .. ser(st, '') .. '\n'); f:close()
end
function S.later() S.due = os.clock() + 1 end
function S.load()
    st = {}
    -- data only: read in an empty environment, a table and nothing else
    local fn = loadfile(DATA .. 'phone_' .. me:lower() .. '.lua')
    local moved = false
    for _, d in ipairs(OLD_DIRS) do
        if fn then break end
        fn = loadfile(windower.windower_path .. 'addons/' .. d .. '/data/' .. me .. '.lua'); moved = fn ~= nil
    end
    local ok, t = false, nil
    if fn then setfenv(fn, {}); ok, t = pcall(fn) end
    t = ok and type(t) == 'table' and t or {}
    for k, v in pairs(defaults) do
        if type(t[k]) == type(v) then st[k] = t[k] elseif type(v) == 'table' then st[k] = {} else st[k] = v end
    end
    for n, v in pairs(st.mates) do if type(v) ~= 'table' or type(v.at) ~= 'number' then st.mates[n] = nil end end
    if not themes[st.theme] then st.theme = defaults.theme end
    if moved then S.save() end                   -- the old Moglophone's times and settings, kept here from now on
end

local function span(s)                           -- 3h 12m
    s = math.max(0, math.ceil(s))
    if s >= 3600 then return ('%dh %02dm'):format(math.floor(s / 3600), math.floor(s % 3600 / 60)) end
    if s >= 60 then return ('%dm %02ds'):format(math.floor(s / 60), s % 60) end
    return s .. 's'
end

----------------------------------------------------------------------------- your other characters
local function say(...) windower.send_ipc_message(table.concat({'segphone', ...}, '|')) end
local function focused() return not windower.has_focus or windower.has_focus() end
local function tell()                            -- this character's line, to the other windows
    if st then say('st', me:lower(), st.at, M.has and 1 or 0, st.on and 1 or 0, M.doing or '') end
end
local function doing(s) if M.doing ~= s then M.doing = s; W.dirty = true; tell() end end
local function news(s) msg(s); say('news', s) end                -- here, and in the window you're playing
local function rank()                            -- this character's place in the line: alphabetical
    local n = 0
    for k in pairs(online) do if k < me:lower() then n = n + 1 end end
    return n
end

----------------------------------------------------------------------------- the moogle
M.run, M.fails, M.next, M.zoned, M.touched, M.moved = nil, 0, 0, 0, -99, 0
local function u16(d, at) local a, b = d:byte(at, at + 1); return (a or 0) + (b or 0) * 256 end
local function u32(d, at) return u16(d, at) + u16(d, at + 2) * 65536 end

function M.look()                                -- do we carry one? nil: the key items aren't loaded yet
    local l = windower.ffxi.get_key_items()
    if not l or not next(l) then return nil end
    -- After logging in the game sends the list in parts of 512. Until the part the Moglophone is in has come, "no" means nothing
    -- (someone with nothing at all in that part: 30 seconds is plenty).
    local part = false
    for _, k in pairs(l) do
        if k == KI then return true end
        if type(k) == 'number' and k >= KI - KI % 512 and k < KI - KI % 512 + 512 then part = true end
    end
    if not part and os.clock() - M.zoned < 30 then return nil end
    return false
end
local function marks(m) return m.name and m.name:gsub('%s', ''):match('^%?+$') ~= nil end
function M.find()                                -- the ???, and how far it is
    local m = windower.ffxi.get_mob_by_index(INDEX)
    if not (m and m.id and (not m.name or m.name == '' or marks(m) or m.name:find('Moogle'))) then
        m = nil                                  -- a game update moved it: the ??? next to the Veridical Conflux
        local all, flux = windower.ffxi.get_mob_array() or {}, nil
        for _, q in pairs(all) do if q.name == 'Veridical Conflux' then flux = q end end
        local best = 20 ^ 2
        for _, q in pairs(all) do
            if flux and q.x and flux.x and marks(q) then
                local d = (q.x - flux.x) ^ 2 + (q.y - flux.y) ^ 2
                if d < best then best, m = d, q end
            end
        end
    end
    if not m then return nil, 999 end
    return m, math.sqrt(m.distance or 1e6)
end
local function send(opt, unk, more)
    local r = M.run
    packets.inject(packets.new('outgoing', 0x05B, {['Target'] = r.id, ['Target Index'] = r.index, ['Option Index'] = opt,
        ['_unknown1'] = unk, ['Automated Message'] = more, ['_unknown2'] = 0, ['Zone'] = RABAO, ['Menu ID'] = MENU}))
    r.open = more
    dbg(('answered %d%s'):format(opt, more and '' or ' (menu closed)'))
end
local function refresh_me()                      -- what the game itself asks for after a menu
    local p = windower.ffxi.get_player()
    if p and p.index then packets.inject(packets.new('outgoing', 0x016, {['Target Index'] = p.index})) end
end
function M.over()                                -- done talking, whatever came of it
    local r = M.run
    if not r then return end
    if r.phase == 'walk' then windower.ffxi.run(false) end
    if r.open then send(0, 16384, false); refresh_me() end       -- never leave his menu open behind us
    M.run = nil
    say('free')
    W.dirty = true
end
local WAITS = {20, 60, 180, 600, 900}
function M.failed(why, stop)
    M.over()
    M.fails = M.fails + 1
    if stop or M.fails > #WAITS then
        M.held = why
        news(('%s: %s. I\'ll leave it until you zone, or type //seg phone now.'):format(me, why))
    else
        M.next = os.clock() + WAITS[M.fails]
        if M.fails == 1 then msg(('%s. Trying again in %s.'):format(why:gsub('^%l', string.upper), span(WAITS[1]))) end
    end
    dbg('failed: ' .. why)
end
function M.got()                                 -- the key item came in
    local mine = M.run ~= nil
    M.has, M.fails, M.held, M.asap = true, 0, nil, false
    st.at = os.time() + COOLDOWN; S.save()
    if mine then M.over() end
    news(('%s got a Moglophone. The next one is ready at %s.'):format(me, os.date('%H:%M', st.at)))
    tell(); W.dirty = true
end
function M.early(n, unit)                        -- "not for another n hours"
    local size = unit == 0 and 3600 or unit == 1 and 60 or 1
    local now = os.time()
    -- He rounds down. So he's asked again after n hours, then says minutes, and then seconds. If we already know the time better, it stays.
    if not (st.at >= now + n * size and st.at <= now + (n + 1) * size) then st.at = now + n * size + 3; S.save() end
    M.fails, M.held = 0, nil
    W.dirty = true; tell()
    dbg(('too early: %d %s'):format(n, unit == 0 and 'hours' or unit == 1 and 'minutes' or 'seconds'))
end
function M.begin(m, d)
    M.run = {id = m.id, index = m.index, phase = 'ask', t = os.clock(), asked = M.asap}
    M.asap = false                               -- once per request
    if d > REACH then
        local r = M.run
        r.phase, r.best, r.best_t = 'walk', d, r.t
        pcall(windower.ffxi.follow, -1)          -- let go of /follow, or it pulls back
        say('busy'); doing('Walking')
        return
    end
    M.touch()
end
function M.touch()
    local m = M.run
    say('busy')
    dbg('touching the ???')
    packets.inject(packets.new('outgoing', 0x01A, {['Target'] = m.id, ['Target Index'] = m.index, ['Category'] = 0, ['Param'] = 0}))
    doing('Asking')
end

windower.register_event('incoming chunk', function(id, data, modified, injected, blocked)
    if not st or injected or (id ~= 0x034 and id ~= 0x032 and id ~= 0x05C) then return end
    if windower.ffxi.get_info().zone ~= RABAO then return end
    local r = M.run
    if id == 0x05C then                          -- also read when you talk to him yourself
        if not M.menu then return end
        local kind, n, unit = u32(data, 5), u32(data, 9), u32(data, 13)
        dbg(('he said %d, %d, %d'):format(kind, n, unit))
        local early = n > 0 and n <= 60 and (unit == 1 or kind == 2 and (unit == 2 or unit == 0 and n <= 20))
        if r and r.phase == 'listen' then
            if early then r.early = {n, unit} end
            r.heard = r.heard or os.clock()
        elseif not r and early then M.early(n, unit) end
        return
    end
    local npc, index = u32(data, 5), id == 0x034 and u16(data, 41) or u16(data, 9)
    local menu = id == 0x034 and u16(data, 45) or u16(data, 13)
    M.menu = index == (r and r.index or INDEX) and id == 0x034 and menu == MENU
    if M.menu then M.spoke = os.clock() end
    if not r or r.phase ~= 'ask' or npc ~= r.id then return end
    if not M.menu or data:byte(9) ~= 0 then     -- something to say first (a reward, unfinished business): that's yours to read
        dbg(('menu %d, first byte %d'):format(menu, data:byte(9) or -1))
        return M.failed('the moogle has something else to say, have a look', true)
    end
    r.phase, r.t, r.open = 'pick', os.clock(), true
    return true                                  -- not drawn: it's being answered
end)
windower.register_event('outgoing chunk', function(id, data, modified, injected)
    if (id == 0x01A or id == 0x05B or id == 0x036) and not M.run then M.touched = os.clock() end      -- you (or another addon) are busy with something
    if id == 0x05B and not M.run and not injected and data:byte(15) == 0 then M.menu = nil end        -- you closed a menu
end)

function M.talk(now)                             -- one step of the conversation
    local r = M.run
    local age = now - r.t
    if windower.ffxi.get_info().zone ~= RABAO then r.open = false; return M.over() end
    if r.phase == 'walk' then
        local m, d = M.find()
        local a, p = windower.ffxi.get_mob_by_target('me'), windower.ffxi.get_player()
        if not m or not a then return M.failed('the ??? went out of sight') end
        if p.status ~= 0 then M.next = now + 5; return M.over() end      -- attacked, or something came up
        if d < r.best - 0.5 then r.best, r.best_t = d, now end
        if d <= STOP then windower.ffxi.run(false); r.phase, r.t = 'arrive', now
        elseif now - r.best_t > 2.5 or age > 12 then M.failed('couldn\'t walk to the ???, something is in the way')
        else windower.ffxi.run(math.atan2(-(m.y - a.y), m.x - a.x)) end
    elseif r.phase == 'arrive' then              -- stand still a moment first
        if age > 1 then
            local _, d = M.find()
            if d > REACH then return M.failed('got pulled away from the ???') end
            r.phase, r.t = 'ask', now; M.touch()
        end
    elseif r.phase == 'ask' then
        if age > 6 then M.failed('the ??? didn\'t answer') end
    elseif r.phase == 'pick' then
        if age > 1 then send(1, 0, true); r.phase, r.t = 'listen', now end
    elseif r.phase == 'listen' then
        if r.early and now - r.heard > 1 then
            local e = r.early
            M.over(); M.early(e[1], e[2])
            if r.asked then msg(('%s: too early, %s left.'):format(me, span(st.at - os.time()))) end
        elseif not r.early and (r.heard and now - r.heard > 1.5 or age > 4) then
            send(4, 0, false); refresh_me(); r.phase, r.t = 'wait', now
        end
    elseif r.phase == 'wait' then                -- (M.tick sees the key item arrive)
        if age > 8 then M.failed('the Moglophone didn\'t come') end
    end
end

function M.tick(now)
    local info, p = windower.ffxi.get_info(), windower.ffxi.get_player()
    if not info.logged_in or not p then return end
    local here = info.zone == RABAO
    if now - M.zoned > SETTLE - 1 and now - (M.looked or -99) > ((M.run or here) and 1 or 10) then
        M.looked = now
        local has = M.look()
        if has ~= nil and has ~= M.has then
            local was = M.has
            M.has = has
            -- A new one only if the moogle was just spoken to, by the addon or by you. Otherwise it was there all along and the list
            -- was late: calling that a new one started a 20 hour wait that wasn't real (Dec 23 2026, four characters missed theirs).
            if has and here and (M.run or was == false and now - (M.spoke or -999) < 120) then M.got() else tell(); W.dirty = true end
        end
    end
    if M.run then return M.talk(now) end

    local left = st.at - os.time()
    if st.at > 0 and left <= 0 and M.has == false and st.told ~= st.at then
        st.told = st.at; S.later()
        if not here and st.on then news(('%s\'s next Moglophone is ready: stand by the ??? in Rabao.'):format(me)) end
    end
    if M.has == nil then return doing('Loading') end
    if M.has then M.asap = false; return doing(here and 'In Rabao' or 'Away') end
    if not here then M.asap = false; return doing('Away') end
    if now - M.zoned < SETTLE then return doing('In Rabao') end

    local me_mob = windower.ffxi.get_mob_by_target('me')
    if me_mob and me_mob.x then                  -- standing still?
        if not M.spot or math.abs(M.spot[1] - me_mob.x) + math.abs(M.spot[2] - me_mob.y) > 0.1 then M.moved = now end
        M.spot = {me_mob.x, me_mob.y}
    end
    local m, d = M.find()
    if not m then return doing('No ??? in sight') end
    if d > (st.walk and WALK or REACH) then
        if M.asap then msg(('%s is too far from the ??? (%d yalms).'):format(me, math.floor(d + 0.5))); M.asap = false end
        return doing(('Too far: %d yalms'):format(math.floor(d + 0.5)))
    end
    if M.held and not M.asap then return doing('Stopped: check chat') end
    if not M.asap and (left > 0 or not st.on) then M.since = nil; return doing(d > REACH and 'Near the ???' or 'By the ???') end
    if now < M.next and not M.asap then return doing('Trying again') end
    -- ready to ask: when this character is free, and it's their turn
    if p.status ~= 0 or info.menu_open or now - M.moved < 1.5 or now - M.touched < 4 then M.since = nil; return doing('Busy') end
    M.since = M.since or now
    if M.other and now - M.other < 14 or now < M.since + 0.5 + rank() * 1.2 then return doing('Waiting a turn') end
    M.begin(m, d)
end
function M.now() M.asap, M.held, M.fails, M.next, M.since = true, nil, 0, 0, nil end
function M.everyone() M.now(); say('now') end

windower.register_event('zone change', function()
    M.zoned, M.menu, M.held, M.fails, M.next, M.asap, M.spot = os.clock(), nil, nil, 0, 0, false, nil
    if M.run then M.run.open = false; M.over() end
end)

windower.register_event('ipc message', function(m)
    if not st or m:sub(1, 9) ~= 'segphone|' then return end
    local f = {}
    for p in (m .. '|'):gmatch('([^|]*)|') do f[#f + 1] = p end
    local what, n = f[2], f[3]
    if what == 'hello' then tell()
    elseif what == 'st' then
        online[n] = f[7] or ''
        local q = {at = tonumber(f[4]) or 0, has = f[5] == '1', on = f[6] == '1'}
        local o = st.mates[n]
        if not o or o.at ~= q.at or o.has ~= q.has or o.on ~= q.on then st.mates[n] = q; S.later() end
        W.dirty = true
    elseif what == 'bye' then online[n] = nil; W.dirty = true
    elseif what == 'busy' then M.other = os.clock()
    elseif what == 'free' then M.other = nil; if M.since then M.since = os.clock() end      -- the line moves up
    elseif what == 'news' then if focused() then msg(n) end
    elseif what == 'now' then M.now()
    elseif what == 'set' then if n == me:lower() or n == '*' then st.on = f[4] == '1'; S.later(); tell(); W.dirty = true end
    elseif what == 'walk' then st.walk = n == '1'; S.later(); W.dirty = true
    elseif what == 'do' then run(n)
    elseif what == 'look' then
        st.x, st.y, st.scale = tonumber(f[3]) or st.x, tonumber(f[4]) or st.y, tonumber(f[5]) or st.scale
        if themes[f[6]] then st.theme = f[6] end
        if f[7] then st.walk = f[7] == '1' end
        S.save(); W.dirty = true
    end
end)
function S.sync()                                -- also what AddonManager's //adm sync runs
    say('look', st.x, st.y, st.scale, st.theme, st.walk and 1 or 0)
    msg('Sent this window\'s place, size, theme and walking to your other characters.')
end
local function set_on(name, v)                   -- name: one character, or * for all
    if name == me:lower() or name == '*' then st.on = v; M.held = nil; S.later(); tell() end
    if name ~= me:lower() then say('set', name, v and 1 or 0) end
    for n, q in pairs(st.mates) do if online[n] and (n == name or name == '*') then q.on = v end end
    W.dirty = true
end

local function set_walk(v)                       -- every character
    st.walk = v; S.later(); say('walk', v and 1 or 0); W.dirty = true
end

----------------------------------------------------------------------------- the window (gui.lua draws it)
local C = {GREEN = {130, 235, 130}, RED = {255, 95, 95}, GOLD = {255, 218, 110}, BLUE = {130, 205, 255}, GREY = {165, 165, 170},
    WHITE = {240, 240, 240}, DIM = {125, 125, 135}}
local U = W.U
local WIDE = 440
local DEMO = {{'Alpaca', 70200, true, true, 'In Rabao'}, {'Bomkin', 0, false, true, 'Asking'}, {'Cactua', 11520, false, true, 'By the ???'},
    {'Dhalia', 2460, false, true, 'By the ???'}, {'Moguta', 0, true, true, 'Away'}, {'Tarumaru', 30300, false, false, 'Away'}}
local function rows()                            -- name, seconds left (nil: not known), has one, automatic, what it's doing (nil: not on)
    local l = {}
    if W.demo then return DEMO end
    local now = os.time()
    local function left(at) return at > 0 and math.max(0, at - now) or nil end
    local names = {}
    for n in pairs(st.mates) do if n ~= me:lower() then names[#names + 1] = n end end
    table.sort(names)
    l[1] = {me, left(st.at), M.has, st.on, M.doing or ''}
    for _, n in ipairs(names) do local q = st.mates[n]; l[#l + 1] = {nice(n), left(q.at), q.has, q.on, online[n]} end
    return l
end
function W.draw(d)
    local ws = windower.get_windower_settings()
    local th = themes[st.theme]
    local bg, bcol = th[1], th[2] or {150, 160, 180}
    local tile, edge = U.mix(bg, bcol, 0.13), U.mix(bg, bcol, 0.34)
    local hov, soft = U.mix(bg, bcol, 0.27), U.mix(bcol, {255, 255, 255}, 0.35)
    local l = rows()
    local function button(x, y, w, h, name, s, act, lit, col, tip)
        local hot = d.over(name)
        d.fill(x, y, w, h, (hot or lit) and bcol or edge)
        d.fill(x, y, w, h, (hot or lit) and hov or tile, 1)
        d.lab(x + w / 2, y + h / 2, s, 9, col or C.WHITE, 'c')
        d.hit(x, y, w, h, name, act, tip)
    end
    local function live(f) return function() if not W.demo then f() end end end
    local any, have = false, 0
    for _, r in ipairs(l) do any = any or r[4] and r[5] ~= nil; if r[3] then have = have + 1 end end

    d.lab(14, 16, 'Moglophone', 12, C.GOLD)
    d.lab(128, 17, ('%d of %d have one'):format(have, #l), 9, soft)
    button(WIDE - 112, 5, 62, 22, 'power', any and 'ON' or 'OFF', live(function() set_on('*', not any) end), any, any and C.GREEN or C.RED,
        'Get it automatically, for every character')
    button(WIDE - 36, 5, 26, 22, 'close', 'x', function() W.shut() end, false, d.over('close') and C.RED or C.WHITE, 'Close')

    d.lab(22, 48, 'Character', 8, C.DIM); d.lab(156, 48, 'Has One', 8, C.DIM, 'c'); d.lab(236, 48, 'Next One', 8, C.DIM, 'c')
    d.lab(296, 48, 'Now', 8, C.DIM)
    local y = 60
    for i, r in ipairs(l) do
        local name, left, has, on, now = r[1], r[2], r[3], r[4], r[5]
        local key = 'row' .. i
        d.fill(10, y, WIDE - 20, 26, d.over(key) and hov or tile)
        d.hit(10, y, WIDE - 20, 26, key, now and live(function() set_on(name:lower(), not on) end) or nil,
            not now and name .. ' isn\'t on. Times are as last heard' or on and 'Click: stop getting it automatically for ' .. name or 'Click: get it automatically for ' .. name)
        d.lab(22, y + 13, U.cut(name, 10, 100), 10, now and (on and C.WHITE or C.GREY) or C.DIM)
        d.lab(156, y + 13, has and 'Yes' or '-', 10, has and C.GREEN or C.DIM, 'c')
        local s, col = '?', C.DIM
        if left then
            if left > 0 then s, col = span(left), C.BLUE elseif has then s, col = 'After this one', C.GOLD else s, col = 'READY', C.GREEN end
        end
        d.lab(236, y + 13, s, 10, col, 'c')
        local what = not now and 'Not on' or not on and 'Off' or now
        d.lab(296, y + 13, U.cut(what, 9, 130), 9, not now and C.DIM or not on and C.RED or now == 'Asking' and C.GOLD or {205, 205, 210})
        y = y + 29
    end
    y = y + 5
    button(10, y, 160, 26, 'now', 'Ask The Moogle Now', live(M.everyone), false, C.GREEN, 'Everyone near the ??? asks, one after the other')
    button(178, y, 144, 26, 'walk', 'Walk To Him: ' .. (st.walk and 'ON' or 'OFF'), live(function() set_walk(not st.walk) end), st.walk, st.walk and C.GREEN or C.RED,
        'From up to ' .. WALK .. ' yalms away. A movement key stops it')
    button(330, y, 100, 26, 'unstuck', 'Unstick', live(function() say('do', 'unstuck'); run('unstuck') end), false, nil,
        'If a character can\'t move or act after the moogle')
    y = y + 40
    local tip = W.tip()
    d.lab(14, y, U.cut(tip or W.demo and 'Demo: nothing here is real.' or 'Drag to move. Ctrl + wheel: size. Esc: close.', 9, WIDE - 28), 9, tip and soft or C.DIM)
    local high = y + 14
    W.high_now = high
    local k = math.min(st.scale, (ws.ui_y_res - 4) / high, (ws.ui_x_res - 4) / WIDE)
    return {w = WIDE, h = high, x = st.x, y = st.y, k = k, bg = bg, bcol = bcol, bar = U.mix({0, 0, 0}, bcol, 0.26), bw = th[2] and math.max(1, U.round(2 * k)) or 1, top = 32}
end
function W.moved(x, y) st.x, st.y = x, y end
W.newer = ontop.newer or function() return true end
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

windower.register_event('keyboard', function(dik, down)      -- a movement key while walking: you're taking over
    if down and MOVE_KEYS[dik] and st and M.run and M.run.phase == 'walk' and not windower.ffxi.get_info().chat_open then
        M.over(); M.next = os.clock() + PAUSE
        msg(('Stopped walking, you moved. Trying again in %ds.'):format(PAUSE))
    end
end)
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
function P.mouse(t, x, y, delta, blocked)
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
    elseif t == 10 then
        if ctrl then W.size(delta > 0 and 0.05 or -0.05)
        else return end                          -- a plain wheel still zooms the camera
    end
    return true
end
function P.rect() return st and W.open and W.revealed and W.geo or nil end      -- for ontop.lua, through segments.lua
function P.busy() return st and (W.drag or W.press) and true or false end
function P.raise() if st and W.open then W.raise() end end

----------------------------------------------------------------------------- every frame
local last = {look = 0, draw = 0, tell = 0}
windower.register_event('prerender', function()
    if not st then return end
    local now = os.clock()
    if S.due and now >= S.due then S.save() end
    if now - last.look > (M.run and 0.2 or 0.5) then last.look = now; M.tick(now) end
    if now - last.tell > 60 then last.tell = now; tell() end
    if W.open and now - last.draw > 1 then last.draw, W.dirty = now, true end
    W.tick(now)
end)

----------------------------------------------------------------------------- start / stop
local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    S.load(); online = {}
    if not W.sm and (tonumber(st.sm.cw) or 0) > 0.1 and st.sm.lh and st.sm.step then      -- how big a background's characters are, measured another time
        W.sm = {}; for k, v in pairs(st.sm) do W.sm[k] = v end
    end
    W.on_measured = function() if st then st.sm = {}; for k, v in pairs(W.sm) do st.sm[k] = v end; S.later() end end
    M.has, M.doing, M.looked, M.spoke, M.zoned = nil, nil, nil, nil, name and os.clock() or os.clock() - 5
    say('hello'); tell()
    if st.open then W.open_up() end
end
local function stop()
    if not st then return end
    M.over()
    say('bye', me:lower()); S.save()
    W.demo = false; W.shut(true)
    st, me = nil, nil
end
windower.register_event('load', function() if windower.ffxi.get_info().logged_in then start() end end)
windower.register_event('login', function(name) coroutine.schedule(function() if not st then start(name) end end, 2) end)
windower.register_event('logout', stop)
windower.register_event('unload', function() stop(); W.destroy() end)

----------------------------------------------------------------------------- commands
local HELP = {
    '//seg phone                    open or close the Moglophone window',
    '//seg phone on | off           get it automatically, every character (click a name in the window for just one)',
    '//seg phone now                ask the moogle now, this character     //seg phone all   every character',
    '//seg phone walk on | off      walk up to the ??? from up to 25 yalms away, every character',
    '//seg phone status             who has one, and when the next is ready',
    '//seg phone unstuck            if this character can\'t move or act after the moogle',
    '//seg phone reset              forget the noted time: he\'ll be asked again',
    '//seg phone forget <name>      take a character off the list',
    '//seg phone everyone <command> run it on all your characters',
    '//seg phone theme <name>|next|prev   size <60-200>   center   sync   demo   debug',
}
function run(line)
    line = (line or ''):gsub('^%s+', ''):gsub('%s+$', '')
    local cmd, rest = line:match('^(%S*)%s*(.*)$')
    cmd = cmd:lower()
    local a1 = rest:match('^(%S*)'):lower()
    if cmd == '' or cmd == 'gui' or cmd == 'window' then if W.open then W.shut() else W.open_up() end
    elseif cmd == 'on' or cmd == 'off' then
        set_on('*', cmd == 'on')
        msg(cmd == 'on' and 'On: every character by the ??? in Rabao gets one as soon as it\'s ready.' or 'Off for every character. The times are still kept.')
    elseif cmd == 'now' or cmd == 'get' then
        if M.has then msg(me .. ' already has one.')
        elseif windower.ffxi.get_info().zone ~= RABAO then msg(me .. ' isn\'t in Rabao.')
        else M.now() end
    elseif cmd == 'all' then M.everyone(); msg('Everyone by the ??? asks the moogle, one after the other.')
    elseif cmd == 'walk' then
        local v = a1 == 'on' or a1 ~= 'off' and not st.walk
        set_walk(v); msg(v and 'Characters within ' .. WALK .. ' yalms walk up to the ??? when there\'s something to ask.' or 'Nobody walks: stand within 5 yalms of the ???.')
    elseif cmd == 'status' or cmd == 'list' then
        for _, r in ipairs(rows()) do
            msg(('%s: %s, next %s%s'):format(r[1], r[3] and 'has one' or 'has none', not r[2] and 'not known yet' or r[2] > 0 and 'in ' .. span(r[2]) or 'ready',
                not r[5] and ' (not on)' or not r[4] and ' (off)' or r[5] ~= '' and ' (' .. r[5] .. ')' or ''))
        end
    elseif cmd == 'unstuck' or cmd == 'unstick' then
        local info = windower.ffxi.get_info()
        local r = M.run
        if info.zone == RABAO and (r or M.menu or windower.ffxi.get_player().status == 4) then
            local m = not r and M.find()
            M.run = r or m and {id = m.id, index = m.index} or nil
            if M.run then M.run.open = true; M.over() end
            windower.packets.inject_incoming(0x052, string.char(0, 0, 0, 0, 0, 0, 0, 0))
            windower.packets.inject_incoming(0x052, ('ICHC'):pack(0, 2, MENU, 0))
            windower.packets.inject_incoming(0x052, string.char(0, 0, 0, 0, 1, 0, 0, 0))
            M.menu, M.next = nil, os.clock() + 20
            msg('Closed the moogle\'s menu.')
        else dbg('nothing to close') end
    elseif cmd == 'reset' then st.at, M.held, M.fails, M.next = 0, nil, 0, 0; S.later(); tell(); W.dirty = true; msg('Forgot the time. The moogle will be asked when you\'re by the ???.')
    elseif cmd == 'forget' then
        if st.mates[a1] and not online[a1] then st.mates[a1] = nil; S.later(); W.dirty = true; msg(nice(a1) .. ' is off the list.')
        else msg(online[a1] and nice(a1) .. ' is on right now, so stays on the list.' or 'That name isn\'t on the list.') end
    elseif cmd == 'everyone' then
        if rest == '' or a1 == 'everyone' then return msg('//seg phone everyone <command>, e.g. //seg phone everyone reset') end
        say('do', (rest:gsub('|', ''))); run(rest)
    elseif cmd == 'theme' or cmd == 'themes' then
        local at = 1
        for i, n in ipairs(theme_names) do if n == st.theme then at = i end end
        if a1 == 'next' then a1 = theme_names[at % #theme_names + 1] elseif a1 == 'prev' then a1 = theme_names[(at - 2) % #theme_names + 1] end
        if not themes[a1] then return msg('Themes: ' .. table.concat(theme_names, ', ')) end
        st.theme = a1; S.later(); W.dirty = true; msg('Theme: ' .. a1)
    elseif cmd == 'size' then
        local n = tonumber(a1)
        if not n then return msg('//seg phone size <60-200>, in percent') end
        st.scale = math.max(0.6, math.min(2, n / 100)); S.later(); W.dirty = true
    elseif cmd == 'center' or cmd == 'centre' or cmd == 'resetpos' then
        local ws = windower.get_windower_settings()
        st.x, st.y = math.floor((ws.ui_x_res - WIDE * st.scale) / 2), math.floor((ws.ui_y_res - (W.high_now or 300) * st.scale) / 2); S.later()
        if W.open then W.dirty = true else W.open_up() end
    elseif cmd == 'sync' then S.sync()
    elseif cmd == 'demo' then
        W.demo = not W.demo
        W.dirty = true
        if W.demo and not W.open then W.open_up() end
        msg(W.demo and 'Demo: made-up characters in the window. //seg phone demo again to stop.' or 'Demo off.')
    elseif cmd == 'debug' then debugging = not debugging; msg('Debug ' .. (debugging and 'on: what the moogle says is shown in chat.' or 'off.'))
    elseif cmd == 'help' then for _, l in ipairs(HELP) do windower.add_to_chat(207, l) end
    else msg('I don\'t know "' .. cmd .. '". //seg phone help lists the commands.') end
end
function P.command(line)
    if not st then return msg('Log in first.') end
    run(line)
end

return P

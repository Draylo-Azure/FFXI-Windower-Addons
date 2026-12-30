--[[
    holo - holograms round you and what you fight, for the rings (ground.lua). Part of Libra.
      1 burst   a monster a skillchain has just closed on, in the elements you can magic burst: a dome, runes, a seal or pillars, less and less as the time goes
      2 zone    how far the move or spell a monster is getting ready reaches: red while you're in it, green when you're not
      (3 was a shell for Stoneskin and shadows: shields.lua has those now, and many more)
      4 tp      your TP rises in your ring: blue to 1000, gold to 2000, red to 3000
      5 chant   Cardinal Chant as four walls round a Geomancer's target (ground.lua says how good each side is)
      6 low     somebody in your party is low on HP
      7 scan    a new target is scanned, and what it's weak to comes up
      8 level   a level up
    They only show what the game has told your client. movereach.txt, moveinfo.txt, spellreach.txt and mobweak.txt are only read as words.
]]
local I, X, G = ...                                      -- G: rgb, who, radius(m), sash_up()
local U, D = I.U, I.D
local HERE = windower.addon_path:gsub('\\', '/')
local PICS, res = HERE .. 'rings/field/', require('resources')
local M = {}
local ON = {'burst', 'zone', 'shell', 'tp', 'chant', 'low', 'scan', 'level'}
-- {key, name, what it is, a short name, what it can have besides: w words, z sizes don't change it}
M.LIST = {{'burst', 'Magic Burst', 'A skillchain closes: its target glows in the elements you can burst, less and less as the time goes', 'Burst', 'w'},
    {'zone', 'Danger Zone', 'How far what a monster is readying reaches. Red: you\'re in it. Green: you\'re not', 'Zone', 'wz'},
    {'tp', 'TP Charge', 'Your TP rises in your ring: blue to 1000, gold to 2000, red to 3000', 'TP', ''},
    {'chant', 'Cardinal Chant Walls', 'As a Geomancer: four walls round your target, the best side lit. Off: flat arcs', 'Chant', ''},
    {'low', 'Low HP Alarm', 'A red pulse and a beam on anyone in your party who\'s low', 'Low HP', 'w'},
    {'scan', 'Target Scan', 'A new target is scanned, and what it\'s weak to comes up when that\'s known', 'Scan', 'w'},
    {'level', 'Level Up Burst', 'You or somebody near you gains a level', 'Level', 'w'}}
local EACH, VIEW, tint = {}, {}, nil
for _, q in ipairs(M.LIST) do EACH[q[1]] = q end
M.BURST_LOOKS = {{'dome', 'Dome And Runes', 'A dome of hexagons that drains from the top down. Runes circle it, and ride down with its edge'}, {'plain', 'Dome Alone', 'Only the dome, without the runes'}, {'runes', 'Flying Runes', 'Runes fly round it and go out one by one'}, {'seal', 'Magic Seal', 'A seal under it and one over it, closing in on each other'}, {'pillars', 'Pillars Of Light', 'They stand round it and go out one by one'},
    {'any', 'Another Each Time', 'One of them, picked for you'}}
local BURST_KIND = {dome = 1, plain = 101, runes = 9, seal = 10, pillars = 11}
local ANY = {1, 9, 10, 11}
function M.set(o)
    if type(o.holo) ~= 'table' then o.holo = {} end
    local h = o.holo
    for _, k in ipairs(ON) do if h[k] == nil then h[k] = true end end
    if h.burst_as ~= 'any' and not BURST_KIND[h.burst_as] then h.burst_as = 'dome' end
    if h.words == nil then h.words = true end
    if h.zone_for ~= 'target' then h.zone_for = 'ours' end
    if h.note ~= 'both' and h.note ~= 'off' then h.note = 'danger' end
    if h.tp_when ~= 'always' then h.tp_when = 'fight' end
    h.low_at = U.clamp(tonumber(h.low_at) or 35, 10, 75)
    h.power = U.clamp(tonumber(h.power) or 100, 20, 100)
    h.size = U.clamp(tonumber(h.size) or 100, 50, 200)
    if type(h.each) ~= 'table' then h.each = {} end      -- (what all of them had together, once: where each begins)
    for k in pairs(EACH) do
        local e = h.each[k]
        if type(e) ~= 'table' then e = {size = h.size, power = h.power, words = h.words}; h.each[k] = e end
        e.size, e.power = U.clamp(tonumber(e.size) or 100, 50, 200), U.clamp(tonumber(e.power) or 100, 20, 100)
        if type(e.words) ~= 'boolean' then e.words = true end
        if type(e.color) ~= 'string' then e.color = 'own' end
        if type(e.safe) ~= 'string' then e.safe = 'own' end
    end
    for k in pairs(h.each) do if not EACH[k] then h.each[k] = nil end end
    return h
end
local function colors(k)                                 -- a color by its name, as the shields have them; nil: its own
    if not k or k == 'own' or not X.shields or not X.shields.COLORS then return nil end
    for _, q in ipairs(X.shields.COLORS) do if q[1] == k and k ~= 'elem' then local l = {}; for i = 3, #q do l[#l + 1] = q[i] end return l end end
end
M.colors = colors
local str, now = 1, 0
local function own(h, k)                                 -- the settings, as this one has them: its size, its words, how bright, its color
    local e, v = h.each[k], VIEW[k]
    if not v or getmetatable(v).__index ~= h then v = setmetatable({}, {__index = h}); VIEW[k] = v end
    v.size, v.words, v.color, v.safe = e.size, e.words, colors(e.color), colors(e.safe)
    str, tint = e.power / 100, v.color
    return v
end
function M.chant_look(h) local e = h.each.chant; return e.size / 100, e.power / 100, colors(e.color) end
function M.any(o) local h = M.set(o); for _, k in ipairs(ON) do if h[k] and k ~= 'chant' and k ~= 'shell' then return true end end return false end
---- what's in the lists
local function numbers(file)                             -- 'c15|1,5-9' -> {[1] = {'c', 15} ...}
    local l, f = {}, io.open(HERE .. file, 'r')
    if not f then return l end
    for s in f:lines() do
        local k, n, ids = s:match('^([ctfr])([%d.]+)|([%d,%-]+)')
        n = tonumber(n)
        if n and n > 0 and n <= 50 then local q = {k, n}; for a, b in ids:gmatch('(%d+)%-?(%d*)') do for i = tonumber(a), math.min(tonumber(b) or tonumber(a), 9999) do l[i] = q end end end
    end
    f:close()
    return l
end
local moves, spells, weak
local function reach(a)
    moves, spells = moves or numbers('movereach.txt'), spells or numbers('spellreach.txt')
    if a.verb == 'readies' then return a.mid and moves[a.mid] end
    if a.verb == 'casting' then return a.sid and spells[a.sid] end
end
-- what a move does: '3|6,4,11' -> what it hurts with, and what it leaves you with
local info
local function does(id)
    if not info then
        info = {}
        local f = io.open(HERE .. 'moveinfo.txt', 'r')
        if f then
            for s in f:lines() do
                local k, l, ids = s:match('^([%dPSBxd]*)|([%d,]*)|([%d,%-]+)')
                if k then
                    local q = {k, {}}
                    for n in l:gmatch('%d+') do q[2][#q[2] + 1] = tonumber(n) end
                    for a, b in ids:gmatch('(%d+)%-?(%d*)') do for i = tonumber(a), math.min(tonumber(b) or tonumber(a), 9999) do info[i] = q end end
                end
            end
            f:close()
        end
    end
    return info[id]
end
function M.weak(name)                                    -- -> '6P' ...: 0-7 elements, P S B
    if not weak then
        weak = {}
        local f = io.open(HERE .. 'mobweak.txt', 'r')
        if f then for s in f:lines() do local k, l = s:match('^([0-7PSB]+)|(.+)$'); if k then for n in l:gmatch('[^;]+') do weak[n] = k end end end f:close() end
    end
    return weak[(name or ''):lower()]
end
---- drawing
local ELEMENT = {[0] = {255, 95, 45}, {120, 225, 255}, {95, 255, 130}, {235, 190, 70}, {215, 120, 255}, {70, 135, 255}, {255, 250, 215}, {140, 80, 235}}
local BURSTS = {Light = '0426', Darkness = '1537', Radiance = '0426', Umbra = '1537', Fusion = '06', Fragmentation = '42', Distortion = '15', Gravitation = '37', Liquefaction = '0', Scission = '3', Reverberation = '5',
    Detonation = '2', Induration = '1', Impaction = '4', Transfixion = '6', Compression = '7'}
local ASPECT = {levelup = 4.156, burst = 3.031, weak = 2.719, danger = 3.5, safe = 2.5, P = 3.719, S = 4.125, B = 3.0, np = 1.031}
local RED, GREEN, WHITE = {255, 60, 45}, {70, 245, 120}, {225, 240, 255}
local function holo(m, kind, r, tall, up, age, part, k, cols, from, sweep, extra, extra2)
    local c = {}
    for i, q in ipairs(tint or cols) do if i <= 4 then c[i] = G.rgb(q, 255) end end
    X.dll.holo(m.index, kind, r, tall, up, math.max(0, age), U.clamp(part, 0, 1), U.clamp(k * str, 0, 1), from or 0, sweep or 360, extra or 0, extra2 or 0, PICS, unpack(c))
end
local function sign(m, pic, tall, out, side, up, k, age, col, own) X.dll.sign(m.index, pic, tall, out, side, up, U.clamp(k * str, 0, 1), math.max(0, age), G.rgb(col or WHITE, 255), own and 1 or 0) end
local function word(m, w, tall, out, side, up, k, age, col) sign(m, PICS .. w .. '.png', tall, out, side, up, k, age, col) end
local function digits(m, n, tall, out, side, up, k, age, col, tail)      -- a number, in its middle
    local s = tostring(n)
    local step = tall * 0.70
    local wide = #s * step + (tail and tall * 0.95 or 0)
    for i = 1, #s do word(m, 'n' .. s:sub(i, i), tall, out, side - wide / 2 + (i - 0.5) * step, up, k, age, col) end
    if tail then word(m, 'n' .. tail, tall, out, side + wide / 2 - tall * 0.47, up, k, age, col) end
end
local function row(m, codes, tall, out, up, k, age)      -- elements as their icons, the rest as words
    local wide, gap = 0, tall * 0.18
    local function w(c) return c:match('%d') and tall or tall * 0.8 * (ASPECT[c] or 3) end
    for c in codes:gmatch('.') do wide = wide + w(c) + gap end
    local x, i = -(wide - gap) / 2, 0
    for c in codes:gmatch('.') do
        local late = age - i * 0.09
        if late > 0 then
            if c:match('%d') then sign(m, HERE .. 'img/elements/' .. c .. '.png', tall, out, x + tall / 2, up, k, late, WHITE, true)
            else word(m, c, tall * 0.8, out, x + w(c) / 2, up, k, late, {255, 225, 140}) end
        end
        x, i = x + w(c) + gap, i + 1
    end
end
local function spring(q) local k = math.min(1, q) - 1; return 1 + 2.4 * k * k * k + 1.4 * k * k end      -- 0 -> 1, a little over on the way
local function rise(s, on, inn, out)                     -- s: {up}: goes up when it's on, down when it isn't
    if on then
        if not s.on then s.on, s.from, s.at, s.born = true, s.up or 0, now, now end
        s.up = s.from + (1 - s.from) * spring((now - s.at) / inn)
    elseif (s.up or 0) > 0 then
        if s.on then s.on, s.from, s.at = false, s.up, now end
        s.up = s.from * math.max(0, 1 - (now - s.at) / out)
    end
    return s.up or 0
end
---- 1: a skillchain has closed: the elements you can burst
local LASTS = 8
M.sc = {}
function M.skillchain(id, name) if BURSTS[name or ''] then M.sc[id] = {name, os.clock(), ANY[math.random(4)]} end end
local function dome(m, name, t, h, kind)
    kind = kind or BURST_KIND[h.burst_as] or 1            -- (101: the dome without its runes)
    local codes, cols = BURSTS[name], {}
    for c in codes:gmatch('.') do cols[#cols + 1] = ELEMENT[tonumber(c)] end
    local r = G.radius(m) * h.size / 100
    r = r * 1.35 + 0.55
    local tall = U.clamp(r * 1.12, 1.6, 9)
    local out = math.max(0, (t - LASTS) / 0.35)
    if out >= 1 then return false end
    holo(m, kind == 101 and 1 or kind, r, tall, spring(t / 0.5) * (1 - out), t, 1 - t / LASTS, 1 - out, cols, 0, 360, kind == 1 and 1 or 0)
    if h.words and t > 0.3 then
        local k, s = 1 - out, U.clamp(r * 0.24, 0.42, 1.5)
        word(m, 'burst', s, r * 0.95, 0, tall * 0.62, k, t - 0.3, cols[1])
        row(m, codes, s * 0.95, r * 1.02, tall * 0.62 - s * 1.08, k, t - 0.45)
    end
    return true
end
---- 2: how far what it's doing reaches
local zones = {}
-- what it is, under the word: its icon and name, what it does to you, and who's doing it
local KIND = {['0'] = 'Fire', ['1'] = 'Ice', ['2'] = 'Wind', ['3'] = 'Earth', ['4'] = 'Lightning', ['5'] = 'Water', ['6'] = 'Light', ['7'] = 'Dark', P = 'Piercing', S = 'Slashing', B = 'Blunt'}
local FILES = {}
local function there(f)                                  -- a picture, if it's there
    if not f then return nil end
    if FILES[f] == nil then FILES[f] = windower.file_exists(f) and true or false end
    return FILES[f] and f or nil
end
local function plain(s, most)                            -- (the letters it has)
    s = tostring(s or ''):gsub('[^\32-\126]', '')
    return #s > most and s:sub(1, most - 2) .. '..' or s
end
local function named(id)
    local b = res.buffs and res.buffs[id]
    return b and plain((b.en or b.english or ''):gsub('%f[%a]%l', string.upper), 20) or ''
end
local function what(a)                                   -- {name, its icon, {{icon, words} ...}}
    if a.note then return a.note end
    local q = {plain(a.text, 26), nil, {}}
    local kind, list, l = '', {}, q[3]
    if a.verb == 'casting' then
        local sp = a.sid and res.spells and res.spells[a.sid]
        q[2] = I.spell_icon and a.sid and there(I.spell_icon(a.sid)) or nil
        if sp then
            if sp.status and sp.status > 0 then list = {sp.status} end
            if sp.element and sp.element >= 0 and sp.element <= 7 then kind = tostring(sp.element) end
        end
    else local d = does(a.mid); if d then kind, list = d[1], d[2] end end
    local hurt = kind:match('[%dPSB]')
    local el = hurt and hurt:match('%d') and there(HERE .. 'img/elements/' .. hurt .. '.png') or nil
    q[2] = q[2] or el or there(HERE .. 'img/menu/misc_ws.png') or there(HERE .. 'img/elements/tp.png')
    for _, s in ipairs(list) do l[#l + 1] = {there(I.icon(s)), named(s)} end
    if kind:find('x', 1, true) then l[#l + 1] = {there(HERE .. 'img/menu/black_dispel.png'), 'Removes Buffs'} end
    if kind:find('d', 1, true) and #l == 0 then l[#l + 1] = {there(HERE .. 'img/drain.png'), 'Drains'} end
    if #l == 0 and hurt then l[1] = {nil, KIND[hurt] .. ' Damage'} end
    a.note = q
    return q
end
local WIDE = {}
local function wide(s)
    if not WIDE[s] then WIDE[s] = X.dll.wide and tonumber(X.dll.wide(s)) or #s * 0.7 end
    return WIDE[s]
end
-- a line of icons and words, its middle in the middle. l: {{icon, words} ...}
local JOBS = {'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN'}
local jobs = {}                                         -- who in your party has which job on
local function line(m, l, tall, out, up, k, age, col, most)
    local gap, all = tall * 0.35, 0
    for i, q in ipairs(l) do all = all + (q[1] and tall * 1.35 or 0) + (q[1] and q[2] and tall * 0.2 or 0) + (q[2] and wide(q[2]) * tall or 0) + (i > 1 and gap * (q[2] and 1.6 or 0.6) or 0) end
    local by = all > most and most / all or 1             -- (a long one: smaller, so it fits)
    tall, gap = tall * by, gap * by
    local x = -all * by / 2
    for i, q in ipairs(l) do
        if i > 1 then x = x + gap * (q[2] and 1.6 or 0.6) end
        if q[1] then sign(m, q[1], tall * 1.35, out, x + tall * 0.675, up, k, age, WHITE, true); x = x + tall * 1.35 + (q[2] and tall * 0.2 or 0) end
        if q[2] then X.dll.words(m.index, PICS .. 'letters.png', q[2], tall, out, x, up, U.clamp(k * str, 0, 1), math.max(0, age), G.rgb(q[3] or col, 255), 1); x = x + wide(q[2]) * tall end
    end
end
-- who it's aimed at: {icon, words, colour}
local function aimed(me, at, from)
    if not at or at == 0 then return nil end
    local job = at == me.id and X.job or jobs[at]
    local pic = job and there(HERE .. 'rings/jobs/' .. job .. '.png')
    if at == me.id then return {pic, 'On You', {255, 120, 95}} end
    if at == from then return {nil, 'Around Itself', {200, 215, 235}} end
    local m = windower.ffxi.get_mob_by_id(at)
    if not m or not m.name or m.name == '' then return nil end
    return {pic, 'On ' .. plain(D.shown(D.anon(m.name, at) or m.name), 20), {150, 225, 255}}
end
local function note(me, r, q, who, left, k, age, hit, at)
    if not X.dll.words then return end
    local out, l = r * 1.05, q[3]
    line(me, {{q[2], q[1]}}, 0.145, out, 0.71, k, age, hit and {255, 205, 185} or {205, 255, 215}, 2.3)
    local up = 0.53
    if #l > 0 then
        local t = l
        if #l > 2 then t = {}; for i, e in ipairs(l) do if i <= 7 then t[#t + 1] = {e[1], not e[1] and e[2] or nil} end end end      -- (many: only their icons)
        line(me, t, #l > 2 and 0.125 or 0.11, out, up, k, age - 0.12, {255, 225, 140}, 2.1)
        up = 0.365
    end
    if at then line(me, {at}, 0.105, out, up, k, age - 0.18, at[3], 2.1); up = up - 0.155 end
    if who ~= '' then line(me, {{nil, plain(who, 24) .. (left and left >= 1 and '  ' .. math.ceil(left) .. 's' or '')}}, 0.08, out, up, k * 0.9, age - 0.24, {200, 215, 235}, 1.9) end
end
local function inside(q, at, m, me)                      -- are you in it
    local dx, dy = (me.x or 0) - (at.x or 0), (me.y or 0) - (at.y or 0)
    if dx * dx + dy * dy > (q[2] + 0.4) ^ 2 then return false end
    if q[1] == 'c' or q[1] == 't' then return true end
    local off = math.deg(math.atan2(dx, dy)) - (90 + math.deg(m.facing or 0) + (q[1] == 'r' and 180 or 0))
    return math.abs((off + 180) % 360 - 180) <= 47
end
local function zone(m, a, h, me)
    local z = zones[m.id]
    local q = a and not a.done and now - (a.start or now) < 20 and reach(a)
    if q then
        if not z or z.start ~= a.start then z = {start = a.start, q = q, up = 0}; zones[m.id] = z end
        z.on_who = m
        if q[1] == 't' and a.tid then z.on_who = windower.ffxi.get_mob_by_id(a.tid) or m end
        local est = a.est or a.cast or a.base or 1
        z.part = est > 0.05 and math.min(1, (now - a.start) / est) or 1
        z.face = 90 + math.deg(m.facing or 0) + (q[1] == 'r' and 180 or 0)
        z.ends, z.a, z.who, z.id = (a.start or now) + est, a, m.name or '', m.id
    end
    if not z then return end
    local up = rise(z, q ~= nil and q ~= false, 0.3, a and a.fail and 0.15 or 0.4)
    if up <= 0.01 and not z.on then zones[m.id] = nil; return end
    q = z.q
    local hit = inside(q, z.on_who, m, me)
    local col = hit and (h.color or {RED})[1] or not hit and (h.safe or {GREEN})[1]
    tint = nil
    local all = q[1] == 'c' or q[1] == 't'
    holo(z.on_who, 2, q[2], U.clamp(q[2] * 0.09, 0.7, 1.6), up, now - z.born, z.part or 1, 0.95 * (z.on and 1 or up), {col}, all and 0 or z.face - 45, all and 360 or 90)
    return z, hit, col
end
---- 4: TP
local THIRDS = {{85, 170, 255}, {255, 205, 70}, {255, 75, 60}}
local tp = {show = 0}
local function charge(p, h, r, sample, hide)
    local v = sample or p.vitals and p.vitals.tp or 0
    local on = not hide and (sample or h.tp_when == 'always' or p.status == 1) and v > 0
    local up = rise(tp, on and true or false, 0.4, 0.3)
    if tp.was and math.floor(math.min(v, 3000) / 1000) > math.floor(math.min(tp.was, 3000) / 1000) then tp.hit = now end
    tp.was = v
    local dt = math.min(0.2, now - (tp.t or now)); tp.t = now
    tp.show = tp.show + (math.min(v, 3000) - tp.show) * math.min(1, dt * (v < tp.show and 14 or 7))      -- (it flows up, and drains fast)
    if up <= 0.01 then return end
    holo(p.me, 4, r * 1.18, r * 1.45, up, 9, tp.show / 3000, 0.62 * (tp.on and 1 or up), THIRDS, 0, 360, tp.hit and math.max(0, 1 - (now - tp.hit) / 0.6) or 0)
end
---- 6: low on HP
local lows = {}
local KEYS = {'p0', 'p1', 'p2', 'p3', 'p4', 'p5'}
local function alarm(m, hpp, on, h)
    local s = lows[m.id] or {}
    lows[m.id] = s
    local up = rise(s, on, 0.3, 0.4)
    if up <= 0.01 and not s.on then lows[m.id] = nil; return end
    if hpp > 0 then s.hpp = hpp end
    local r = U.clamp(G.radius(m), 0.5, 1.4) * h.size / 100
    holo(m, 6, r * 1.1, r * 1.7, up, now - s.born, 1, s.on and 1 or up, {{255, 45, 40}})
    if h.words and s.hpp then digits(m, s.hpp, 0.34, r * 1.0, 0, r * 1.35, s.on and 0.9 + 0.1 * math.sin(now * 8) or up, now - s.born - 0.15, {255, 120, 100}, 'p') end
end
---- 7: a new target
local scan = {}
local function look(m, h, t)
    if t > 4.6 then return end
    local r = G.radius(m) * h.size / 100
    r = r * 1.05 + 0.15
    local tall = U.clamp(r * 1.5, 1.7, 8)
    if t < 1.35 then holo(m, 7, r, tall, t / 1.35, t, 1, 1, {{95, 215, 255}}) end
    local w = h.words and M.weak(m.name)
    if w and t > 0.75 then
        local k, s = math.min(1, (4.6 - t) / 0.6), U.clamp(r * 0.24, 0.36, 1.3)
        word(m, 'weak', s, r, 0, tall * 0.55 + s * 0.55, k, t - 0.75, {255, 205, 110})
        row(m, w, s * 1.05, r * 1.03, tall * 0.55 - s * 0.62, k, t - 0.95)
    end
end
---- 8: a level up
local ups, was = {}, nil
local function level(m, n, t, h)
    if t > 3.3 then return false end
    local r = U.clamp(G.radius(m), 0.5, 1.5) * h.size / 100
    holo(m, 8, r * 1.15, r * 4.2, 1, t, 1, 1, {{255, 225, 110}, {120, 200, 255}, {255, 150, 235}})
    if h.words and t > 0.25 then
        local k = math.min(1, (3.3 - t) / 0.7)
        local y = r * (1.7 + 0.5 * (1 - math.exp(-t * 2)))
        word(m, 'levelup', 0.42, r * 0.9, 0, y + 0.62, k, t - 0.25, {255, 235, 150})
        if n then digits(m, n, 0.72, r * 0.95, 0, y, k, t - 0.4, {255, 245, 200}) end
    end
    return true
end
function M.packet(id, data)
    if id == 0x00A or id == 0x00B then M.sc, zones, lows, ups, scan, tp = {}, {}, {}, {}, {}, {show = 0}; return end
    if (id == 0x0DD or id == 0x0DF) and #data >= 0x24 then      -- the party's jobs
        local a, b, c, d = data:byte(5, 8)
        local j = JOBS[data:byte(id == 0x0DD and 0x23 or 0x21) or 0]
        if j then jobs[a + b * 256 + c * 65536 + d * 16777216] = j end
        return
    end
    if id ~= 0x029 or #data < 0x1A then return end
    local function n(o, k) local v = 0; for i = k, 1, -1 do v = v * 256 + data:byte(o + i) end return v end
    if n(0x18, 2) % 32768 ~= 9 then return end           -- "attains level N"
    local who, lv = n(0x08, 4), n(0x0C, 4)
    if lv >= 1 and lv <= 99 then ups[who] = {os.clock(), lv} end
end
local function party(p)                                  -- everyone in your party who's near, you too: id -> {monster entry, HP%}
    local l, q = {}, windower.ffxi.get_party() or {}
    for _, k in ipairs(KEYS) do
        local m = q[k]
        if m and m.mob and (m.mob.index or 0) > 0 and (m.mob.distance or 1e9) < 2500 and (m.mob.id == p.id or m.mob.valid_target ~= false) then l[m.mob.id] = {m.mob, m.hpp or m.mob.hpp or 100} end
    end
    if p.me and not l[p.id] then l[p.id] = {p.me, p.vitals and p.vitals.hpp or 100} end
    return l
end
---- each frame, after the rings
function M.sample()
    local W = I.W()
    if not (W and W.open and W.tab == 'rings' and X.view == 'holo') then return nil end
    local over = (W.hover or ''):match('^holo_tile_(%l+)$')
    M.burst_peek = nil
    if W.drop and W.drop.name == 'Hologram7' then          -- (a look in the list, before it's picked)
        local v = (W.drop.list or {})[tonumber((W.hover or ''):match('^drop_(%d+)$') or 0)]
        if v then M.burst_peek = BURST_KIND[v[1]]; return 'burst' .. (M.burst_peek or '') end
    end
    return over or M.pick or 'burst'
end
function M.frame(p, o, at, t, me_r)
    now = at
    local h = M.set(o)
    str, tint = 1, nil
    p.me = windower.ffxi.get_mob_by_index(p.index or 0)
    if not p.me or p.me.id ~= p.id then return end
    local r = me_r or math.max(0.3, G.radius(p.me) * o.ring_size / 100)
    local r0 = r
    -- (the settings are open: the one under the mouse plays, on your target or on you)
    local s = M.sample()
    if s ~= M.s then M.s, M.s_t = s, now end
    local q = s and now - M.s_t
    local on = t and t.spawn_type == 16 and t or p.me
    if h.level or s == 'level' then
        local all = h
        local h = own(all, 'level')
        local lv = p.main_job_level
        if was and was[1] == p.main_job and lv and lv == was[2] + 1 and (not ups[p.id] or now - ups[p.id][1] > 5) then ups[p.id] = {now, lv} end      -- (when the game's own word of it didn't come)
        was = {p.main_job, lv}
        for id, u in pairs(ups) do
            local m = windower.ffxi.get_mob_by_id(id)
            if not m or now < u[1] or not level(m, u[2], now - u[1], h) then ups[id] = nil end
        end
        if s == 'level' then level(p.me, 99, q % 4, h) end
    else ups = {} end
    local hb = own(h, 'burst')
    if h.burst then
        for id, c in pairs(M.sc) do
            local m = windower.ffxi.get_mob_by_id(id)
            if not m or (m.hpp or 0) <= 0 or now < c[2] or (m.distance or 1e9) > 2500 or not dome(m, c[1], now - c[2], hb, h.burst_as == 'any' and c[3] or nil) then M.sc[id] = nil end
        end
    else M.sc = {} end
    if s and s:sub(1, 5) == 'burst' then dome(on, ({'Light', 'Darkness', 'Fusion', 'Distortion'})[math.floor(q / 8.6) % 4 + 1], q % 8.6, hb, M.burst_peek or h.burst_as == 'any' and ANY[math.floor(q / 8.6) % 4 + 1] or nil) end
    local hz = own(h, 'zone')
    r = r0 * hz.size / 100
    if h.zone then
        local said
        local function one(m) if m and m.spawn_type == 16 and (m.hpp or 0) > 0 then local z, hit = zone(m, D.acts[m.id], hz, p.me); if z and z.on and (not said or hit and (not said[2] or (z.ends or 0) < (said[1].ends or 0))) then said = {z, hit} end end end      -- (in more than one: whichever comes first)
        local seen = {}
        if t then one(t); seen[t.id] = true end
        if h.zone_for == 'ours' then
            local n = 0
            for id, a in pairs(D.acts) do                -- (anybody's doing: only the monsters you or your party are fighting)
                if not seen[id] and n < 6 and (zones[id] or not a.done and (a.verb == 'readies' or a.verb == 'casting')) then
                    local m = windower.ffxi.get_mob_by_id(id)
                    if m and m.spawn_type == 16 and (m.distance or 1e9) < 2500 and I.O.is_ours(m, now) then seen[id] = true; n = n + 1; one(m) end
                end
            end
        end
        for id in pairs(zones) do if not seen[id] then zones[id] = nil end end
        if said and hz.words then
            local z, hit = said[1], said[2]
            local told = z.a and (h.note == 'both' or h.note == 'danger' and hit) and X.dll.words
            word(p.me, hit and 'danger' or 'safe', told and 0.26 or 0.3, r * 1.05, 0, told and 0.95 or r * 0.35, hit and 0.8 + 0.2 * math.sin(now * 12) or 0.8, now - z.born - 0.1, hit and (hz.color or {{255, 90, 70}})[1] or (hz.safe or {GREEN})[1])
            if told then
                if M.told ~= z.a then M.told, M.told_t = z.a, now end      -- (another one: it comes up again)
                note(p.me, r, what(z.a), z.who, z.ends - now, 1, now - M.told_t - 0.15, hit, aimed(p.me, z.a.tid, z.id))
            else M.told = nil end
        else M.told = nil end
    end
    if s == 'chant' then
        own(h, 'chant')
        local far, best = (G.radius(on) * 1.35 + 0.4) * h.each.chant.size / 100, math.floor(q / 1.6) % 4 + 1
        for i, c in ipairs({{70, 145, 255}, {255, 75, 65}, {75, 255, 120}, {255, 225, 70}}) do local k = i == best and 1 or 0.05; holo(on, 5, far, U.clamp(far * 0.72, 1.1, 4) * (0.45 + 0.55 * k), 1, q, k, 1, {c}, i * 90 + 50, 80) end
    end
    if s == 'zone' then
        own(h, 'zone'); tint = nil
        local c = q % 6
        holo(on, 2, 6, 0.8, spring(c / 0.3), c, math.min(1, c / 4.5), 0.95, {q % 12 < 6 and (hz.color or {RED})[1] or q % 12 >= 6 and (hz.safe or {GREEN})[1]}, q % 12 < 6 and 0 or -45, q % 12 < 6 and 360 or 90)
        local hit = q % 12 < 6
        if hz.words and h.note ~= 'off' and X.dll.words and (hit or h.note == 'both') then
            word(p.me, hit and 'danger' or 'safe', 0.26, r * 1.05, 0, 0.95, 0.9, c - 0.1, hit and (hz.color or {{255, 90, 70}})[1] or (hz.safe or {GREEN})[1])
            if not M.example then M.example = {text = 'Bad Breath', verb = 'readies'}; for i, v in pairs(res.monster_abilities or {}) do if v.en == 'Bad Breath' and does(i) then M.example.mid = i; break end end end
            note(p.me, r, what(M.example), 'Morbol', 4.5 - c, 1, c - 0.25, hit, aimed(p.me, p.me.id))
        elseif hz.words then word(p.me, hit and 'danger' or 'safe', 0.3, r * 1.05, 0, r * 0.35, 0.9, c - 0.1, hit and (hz.color or {{255, 90, 70}})[1] or (hz.safe or {GREEN})[1]) end
    end
    if h.tp or s == 'tp' then local ht = own(h, 'tp'); charge(p, ht, r0 * ht.size / 100, s == 'tp' and (q * 620) % 3700 or nil, G.sash_up()) end
    local hl = own(h, 'low')
    if h.low then
        for id, l in pairs(party(p)) do local low = l[2] > 0 and l[2] <= h.low_at and l[1].status ~= 2 and l[1].status ~= 3; if (low or lows[id]) and not (s == 'low' and id == p.id) then alarm(l[1], l[2], low, hl) end end
        for id in pairs(lows) do if not windower.ffxi.get_mob_by_id(id) then lows[id] = nil end end
    end
    if s == 'low' then alarm(p.me, 24, true, hl) elseif M.was_low then M.was_low = nil end
    local hs = own(h, 'scan')
    if h.scan then
        if t and t.spawn_type == 16 then
            if scan.id ~= t.id then scan.id, scan.t = t.id, now end
            if s ~= 'scan' then look(t, hs, now - scan.t) end
        else scan.id = nil end
    end
    if s == 'scan' then look(on, hs, q % 5) end
    tint = nil
end
return M

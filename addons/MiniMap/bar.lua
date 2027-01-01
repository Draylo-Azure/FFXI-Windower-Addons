-- bar.lua - the compass bar: what's in front of you and to your sides, along the top of the screen. Part of MiniMap.
-- Ahead is where your character looks: the game tells an addon that, not where the camera points.
return function(V, q)
local set, kit = q.set, q.kit
local floor, max, min, abs, pi = math.floor, math.max, math.min, math.abs, math.pi
local IMG = windower.addon_path .. 'img/'
local ui                                           -- its pictures and words, only while it's on
local drag
local DIR = {{'E', 0}, {'SE', pi / 4}, {'S', pi / 2}, {'SW', pi * 3 / 4}, {'W', pi}, {'NW', -pi * 3 / 4}, {'N', -pi / 2}, {'NE', -pi / 4}}
local COL = {mob = {240, 95, 80}, aggro = {255, 60, 50}, nm = {255, 205, 70}, npc = {150, 220, 150}, player = {200, 200, 205}, pet = {130, 235, 225}, avatar = {130, 235, 225}, party = {95, 165, 255},
    alliance = {110, 210, 130}, trust = {195, 145, 250}, mine = {95, 165, 255}}
local DOTS, TICKS = 44, 23
local function wrap(a) return (a + pi) % (2 * pi) - pi end
local function close()
    if not ui then return end
    for _, l in pairs(ui) do for _, o in ipairs(l) do if o.text then windower.text.delete(o.n) else windower.prim.delete(o.n) end end end
    ui = nil
end
local function make()
    ui = {bg = {}, tick = {}, dot = {}, word = {}, mid = {}, name = {}}
    for i = 1, 5 do ui.bg[i] = kit.pic() end       -- the ground and its four edges
    for i = 1, TICKS do ui.tick[i] = kit.pic() end
    for i = 1, DOTS do ui.dot[i] = kit.pic(IMG .. 'dot.png') end
    ui.mid[1] = kit.pic()
    for i = 1, #DIR do ui.word[i] = kit.text(true) end
    ui.name[1] = kit.text(true)
end
local function box()
    local sw = windower.get_windower_settings()
    local w = max(240, min(1200, set.barw)); local h = floor(w * 0.052 + 12)
    local x = set.barx < 0 and (sw.ui_x_res - w) / 2 or min(sw.ui_x_res - w, set.barx)
    return floor(max(0, x)), floor(max(0, min(sw.ui_y_res - h, set.bary))), floor(w), h
end
function V.bar_box() if ui then local x, y, w, h = box(); return {x = x, y = y, w = w, h = h} end end
local function shown()
    return set.bar and not q.demo() and (q.who() and q.me()) and true or false
end
local function mid(o, guess)                       -- half as wide as its words are on the screen
    local w = o.on and windower.text.get_extents(o.n)
    return (type(w) == 'number' and w > 2 and w or guess) / 2
end
local function draw()
    local me = q.me()
    if not me then return end
    local x, y, w, h = box()
    local T = q.THEMES.list[set.theme] or q.THEMES.list.slate
    local edge, t = T.border or {150, 150, 150, 120, 1}, 2
    local B = ui.bg
    kit.tint(B[1], min(235, max(150, T.bg[4])), T.bg[1], T.bg[2], T.bg[3]); kit.put(B[1], x, y, w, h)
    for i, r in ipairs({{x, y, w, t}, {x, y + h - t, w, t}, {x, y, t, h}, {x + w - t, y, t, h}}) do kit.tint(B[i + 1], 255, edge[1], edge[2], edge[3]); kit.put(B[i + 1], unpack(r)) end
    local cx, half = x + w / 2, set.barspan / 360 * pi      -- half of what it shows, as an angle
    local face = me.facing or 0
    local function at(a)                           -- where that direction is on it, or nil
        local d = wrap(a - face)
        if abs(d) < half then return cx + d / half * (w / 2 - 8), d end
    end
    local n = 0
    for i = 0, TICKS do                            -- a mark every 15 degrees
        local px = at(i * pi / 12)
        if px and n < TICKS then n = n + 1; kit.tint(ui.tick[n], i % 3 == 0 and 210 or 110, edge[1], edge[2], edge[3]); kit.put(ui.tick[n], px, y + h - (i % 3 == 0 and 7 or 5), 1, i % 3 == 0 and 5 or 3) end
    end
    for i = n + 1, TICKS do kit.off(ui.tick[i]) end
    local fs = max(7, floor(h * 0.27))
    for i, d in ipairs(DIR) do
        local px = at(d[2])
        if px and px > x + 14 and px < x + w - 14 then
            local main = #d[1] == 1
            kit.write(ui.word[i], d[1], px - mid(ui.word[i], #d[1] * fs * 0.95), y + 2, main and fs + 1 or fs - 1, main and 255 or 190, main and 235 or 190, main and 190 or 190)
            if not ui.word[i].on then ui.word[i].on = true; windower.text.set_visibility(ui.word[i].n, true) end
        else kit.off(ui.word[i]) end
    end
    -- everyone, the far ones first so the near ones lie over them
    local l, aim = {}, windower.ffxi.get_mob_by_target('t')
    local function add(e, kind, name)
        local dx, dy = e.x - me.x, e.y - me.y
        local d = (dx * dx + dy * dy) ^ 0.5
        if d > 0.5 and d < 50 or kind == 'party' and d >= 0.5 then l[#l + 1] = {a = -math.atan2(dy, dx), d = d, kind = kind, name = name, aim = aim and e.i and aim.index == e.i} end
    end
    local seen = {}
    for _, p in ipairs(V.bar_people and V.bar_people(me) or {}) do
        seen[p.name or ''] = true
        if p.kind ~= 'you' and (set.bar_party and p.kind ~= 'pet' or set.bar_pet and p.kind == 'pet') then add({x = p.x, y = p.y, i = p.mob_i or p.i}, p.kind, p.name) end
    end
    for _, a in ipairs(q.around() or {}) do
        local c = a.kind or a.cat
        local is = COL[c] and c or (a.cat and COL[a.cat] and a.cat) or 'mob'
        local want = is == 'player' and set.bar_player or is == 'npc' and set.bar_npc or (is == 'pet' or is == 'avatar') and set.bar_pet or (is == 'mob' or is == 'aggro' or is == 'nm') and set.bar_mob
        if want and not a.gone and not seen[a.name or ''] then add(a, is, a.name) end
    end
    table.sort(l, function(a, b) return a.d > b.d end)
    local first, m = max(1, #l - DOTS + 1), 0
    local near
    local my = y + h * 0.62
    for i = first, #l do
        local e = l[i]
        local px, off = at(e.a)
        if px then
            m = m + 1
            local s = max(6, h * (e.aim and 0.5 or 0.42) * (1.15 - min(1, e.d / 50) * 0.6))
            local c = COL[e.kind] or COL.mob
            local o = ui.dot[m]
            kit.skin(o, IMG .. (e.kind == 'nm' and 'i_star.png' or 'dot.png'))
            kit.tint(o, floor(255 - min(1, e.d / 50) * 90), c[1], c[2], c[3]); kit.put(o, px - s / 2, my - s / 2, s, s)
            if e.aim or abs(off) < 0.07 and (not near or not near.aim and e.d < near.d) then near = {name = e.name, d = e.d, aim = e.aim, x = px} end
        end
    end
    for i = m + 1, DOTS do kit.off(ui.dot[i]) end
    kit.tint(ui.mid[1], 230, 255, 240, 200); kit.put(ui.mid[1], cx - 1, y + 2, 2, 5)
    local N = ui.name[1]
    if near and near.name then                     -- your target, or who's straight ahead: under the bar
        local s = ('%s  %.0f'):format(near.name, near.d)
        kit.write(N, s, max(2, near.x - (N.s == s and mid(N, 0) or #s * fs * 0.33)), y + h + 2, fs, 255, 240, 205)
        if not N.on then N.on = true; windower.text.set_visibility(N.n, true) end
    else kit.off(N) end
end
local t0 = 0
windower.register_event('prerender', function()
    local now = os.clock()
    local want = shown() and not (V.bar_hide and V.bar_hide())
    if not want then if ui then close() end return end
    if now - t0 < (V.in_focus and V.in_focus() and 0 or 0.3) then return end
    t0 = now
    if not ui then make() end
    draw()
end)
windower.register_event('unload', close)
function V.bar_redo() close() end
local function menu(x, y)
    local function flip(k) return function() set[k] = not set[k]; q.save(); pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set[k] and 'click.wav' or 'remove.wav')); menu(x, y) end end
    local it = {}
    for _, e in ipairs({{'bar_mob', 'Monsters'}, {'bar_party', 'Party'}, {'bar_pet', 'Your Pet'}, {'bar_player', 'Other Players'}, {'bar_npc', 'NPCs'}}) do it[#it + 1] = {(set[e[1]] and '* ' or '  ') .. e[2], flip(e[1]), set[e[1]]} end
    for _, s in ipairs({120, 180, 360}) do it[#it + 1] = {(set.barspan == s and '* ' or '  ') .. (s == 360 and 'All Around You' or 'Shows ' .. s .. ' Degrees'), function() set.barspan = s; q.save(); menu(x, y) end, set.barspan == s} end
    it[#it + 1] = {'  Back To The Middle', function() set.barx, set.bary = -1, 6; q.save() end}
    it[#it + 1] = {'  Hide The Compass Bar', function() set.bar = false; q.save(); q.chat('Compass bar off. //mmp bar shows it again.') end}
    V.menu_here = true; V.menu_show(it, x, y); V.menu_here = nil
end
function V.bar_mouse(t, x, y, delta, ctrl)         -- true: it was for the bar
    if not ui then drag = nil; return false end
    if drag then
        if t == 0 then set.barx, set.bary = max(0, drag.bx + x - drag.x), max(0, drag.by + y - drag.y); return true
        elseif t == 2 then drag = nil; q.save(); return true end
    end
    local bx, by, w, h = box()
    if x < bx or x >= bx + w or y < by or y >= by + h then return false end
    if t == 1 then drag = {x = x, y = y, bx = bx, by = by}; return true
    elseif t == 4 then return true
    elseif t == 5 then menu(x, y + 12); return true
    elseif t == 10 and ctrl then
        local c = bx + w / 2
        set.barw = max(240, min(1200, set.barw + (delta > 0 and 20 or -20)))
        if set.barx >= 0 then set.barx = max(0, floor(c - set.barw / 2)) end
        q.save(); return true
    end
    return false
end
end

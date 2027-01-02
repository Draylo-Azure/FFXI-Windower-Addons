--[[
    setwin - MiniMap's settings window: //mmp settings, or right-click the map > Settings.
    Copyright (c) 2026, Draylo. Drawn by view.lua, as in Libra. Another file can add a page of its own with V.win_pages.
]]
return function(V, q)
local set = q.set
local floor, max, min = math.floor, math.max, math.min
local IMG = windower.addon_path .. 'img/'
local SHAPES, THEMES = q.SHAPES, q.THEMES
local W                                            -- (view.lua: only read the first time the window opens, it makes nothing before)
local st = {x = -1, y = -1, scale = 1, theme = 'slate', font = 'Segoe UI', sm = nil}
V.win_pages = {}                                   -- more pages: {id, name, function(p, K) end}
local C, U
local page, drop_, sure, press, drag, ctrl_ = 'look', nil, nil, nil, nil, false
local wide, L1, L2, WD, Y0 = 616, 12, 324, 304, 70
local function sound(on) pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (on == false and 'remove.wav' or 'click.wav')) end

local function sm_read(s)                          -- how big the background's characters are on this screen: numbers, as text
    local t, n = {}, 0
    for k, v in tostring(s):gmatch('(%a+):([%-%d%.]+)') do t[k] = tonumber(v); n = n + 1 end
    if n < 4 or not (t.cw and t.lead and t.lh and t.step) or t.cw <= 0.1 or t.lh <= 0 or t.step <= 0 then return nil end
    t.pads = t.pads == 1
    return t
end
local function sm_write(m)
    local s = {}
    for _, k in ipairs({'cw', 'lead', 'lh', 'step', 'most', 'words'}) do if tonumber(m[k]) then s[#s + 1] = ('%s:%.4f'):format(k, m[k]) end end
    s[#s + 1] = 'pads:' .. (m.pads and 1 or 0)
    return table.concat(s, ',')
end
local function use()
    st.x, st.y, st.scale, st.theme = set.wx, set.wy, set.wscale, THEMES.list[set.theme] and set.theme or 'slate'
    st.sm = st.sm or sm_read(set.wsm)
    W.settings(st)
end
local function keep() set.wx, set.wy, set.wscale = floor(st.x), floor(st.y), st.scale; q.save() end
local function changed() q.save(); q.redraw(); if W then use(); W.dirty = true end end

---------------------------------------------------------------- the pieces a page is made of
local K = {changed = changed, sound = sound}
function K.card(p, x, y, w, h, title)
    p.fill(x, y, w, h, p.edge); p.fill(x, y, w, h, U.mix(p.bg, p.bcol, 0.05), 1)
    if title then p.lab(x + 12, y + 13, title, 9.5, C.GOLD) end
end
local function switch(p, x, y, w, name, label, on, act, tip)
    if p.hover == name then p.fill(x + 4, y, w - 8, 21, p.hov) end
    p.lab(x + 12, y + 10.5, U.cut(label, 9, w - 62), 9, on and C.WHITE or C.GREY)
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
local function drop(p, x, y, w, name, list, cur, pick, tip, cols, quiet)
    local words = '?'
    for _, o in ipairs(list) do if o[1] == cur then words = o[2] end end
    local open = drop_ and drop_.name == name
    local hot = open or p.hover == name
    p.fill(x, y, w, 20, hot and p.bcol or p.edge); p.fill(x, y, w, 20, hot and p.hov or p.tile, 1)
    p.lab(x + 8, y + 10, U.cut(words, 8.5, w - 28), 8.5, C.WHITE)
    p.lab(x + w - 11, y + 9.5, 'v', 8, hot and C.GOLD or C.GREY, 'c')
    p.hit(x, y, w, 20, name, function() drop_ = not open and {name = name} or nil end, tip)
    if open then drop_ = {name = name, x = x, y = y, w = w, list = list, cur = cur, pick = pick, cols = cols or 1, quiet = quiet} end
end
local function drop_list(p)                        -- drawn last, over the page
    local d = drop_
    if not d or not d.list then return end
    local each = max(d.w, d.cols > 1 and 96 or 0)
    local lines = math.ceil(#d.list / d.cols)
    local w, h = each * d.cols + 8, lines * 20 + 8
    local x, y = U.clamp(d.x, 6, p.w - w - 6), d.y + 22
    if y + h > W.HEIGHT - 6 then y = max(34, d.y - h - 2) end
    p.cover(x - 2, y - 2, w + 4, h + 4)
    p.fill(x, y, w, h, p.bcol); p.fill(x, y, w, h, U.mix(p.bg, {0, 0, 0}, 0.25), 1)
    p.hit(x, y, w, h, 'drop_back')
    for i, o in ipairs(d.list) do
        local cx, cy = x + 4 + floor((i - 1) / lines) * each, y + 4 + (i - 1) % lines * 20
        local name, on = 'drop_' .. i, o[1] == d.cur
        if p.hover == name then p.fill(cx, cy, each, 20, U.mix(p.bcol, {255, 255, 255}, 0.55)); p.fill(cx, cy, each, 20, p.hov, 1)
        elseif on then p.fill(cx, cy, each, 20, p.edge) end
        p.lab(cx + 8, cy + 10, U.cut(o[2], 8.5, each - 12), 8.5, (p.hover == name or on) and C.GOLD or C.WHITE)
        p.hit(cx, cy, each, 20, name, function() drop_ = nil; if not d.quiet then sound() end; d.pick(o[1]) end, o[3])
    end
end
-- a framed part: a title and its lines. {'s', words, on, function(on) end, tip}, {'d', words, list, now, pick, tip, cols}, {'n', words, text, less, more, tip}
function K.part(p, x, y, w, title, lines)
    K.card(p, x, y, w, 34 + #lines * 23, title)
    for i, l in ipairs(lines) do
        local yy, name = y + 27 + (i - 1) * 23, title .. i
        if l[1] == 's' then switch(p, x, yy, w, name, l[2], l[3], function() if not l.quiet then sound(not l[3]) end; l[4](not l[3]); changed() end, l[5])
        else
            p.lab(x + 12, yy + 10, l[2], 9, p.soft)
            if l[1] == 'd' then drop(p, x + w - 162, yy, 150, name, l[3], l[4], function(v) l[5](v); changed() end, l[6], l[7], l.quiet)
            else stepper(p, x + w - 122, yy, 110, name, l[3], function() sound(false); l[4](); changed() end, function() sound(); l[5](); changed() end, l[6]) end
        end
    end
    return y + 34 + #lines * 23 + 8
end
function K.on(key, words, tip)                     -- a line for one of the on/off settings; nil if this copy hasn't got it
    if q.DEFAULT[key] == nil then return nil end
    return {'s', words, set[key] and true or false, function(on) set[key] = on; V.toggled(key) end, tip or V.TOGGLE[key]}
end
function K.pick(key, words, list, tip, cols) return {'d', words, list, set[key], function(v) set[key] = v end, tip, cols} end
function K.num(key, words, by, lo, hi, unit, tip)
    return {'n', words, set[key] .. (unit or ''), function() set[key] = max(lo, set[key] - by) end, function() set[key] = min(hi, set[key] + by) end, tip}
end
local function some(...)                           -- the lines there are, without the gaps
    local t = {}
    for i = 1, select('#', ...) do local l = select(i, ...); if l then t[#t + 1] = l end end
    return t
end
K.some = some

---------------------------------------------------------------- the pages
local function shape_name(n) return SHAPES.title[n] or q.cap(n) end
local function maps_of(here)                       -- the versions this map comes in
    local t = {here and {'same', 'As Everywhere'} or {'auto', 'The Sharpest'}}
    local had = {}
    for _, s in ipairs(V.src or {}) do
        if (here or not s.painted) and not s.own then t[#t + 1] = {s.name, s.name == 'Game' and 'The Game\'s Own' or V.pack_title(s.name)}; had[s.name] = true end
    end
    if not here and set.pack ~= 'auto' and not had[set.pack] then t[#t + 1] = {set.pack, V.pack_title(set.pack)} end
    return t
end
local function look_page(p)
    local rows = math.ceil(#SHAPES.names / 9)
    K.card(p, L1, Y0, wide, 30 + rows * 68 + 4, 'Shape')
    p.lab(L1 + wide - 12, Y0 + 13, 'The Small Map\'s. The Big Map Stays Square', 8, C.DIM, 'r')
    for i, n in ipairs(SHAPES.names) do
        local cx, y = L1 + 8 + ((i - 1) % 9 + 0.5) * (wide - 16) / 9, Y0 + 28 + floor((i - 1) / 9) * 68
        local name, on = 'shape_' .. n, set.shape == n
        local hot = p.hover == name
        local around = U.mix(p.bg, p.bcol, 0.05)
        local back = on and U.mix(p.bg, C.GOLD, 0.25) or hot and p.hov or p.tile
        p.icon(cx - 21, y + 3, 42, IMG .. 'sh_' .. n .. '.png', back, false, {50, 48, on and C.GOLD or hot and p.bcol or p.edge, around, cx - 25, y})
        p.lab(cx, y + 56, U.cut(shape_name(n), 7.5, 66), 7.5, on and C.GOLD or hot and C.WHITE or C.GREY, 'c')
        p.hit(cx - 32, y, 64, 65, name, function() if set.shape ~= n then sound(); q.shape_to(n); changed() end end, shape_name(n))
    end
    local y = Y0 + 30 + rows * 68 + 12
    K.card(p, L1, y, wide, 84, 'Colour Theme')
    p.lab(L1 + wide - 12, y + 13, q.cap(set.theme), 9, C.WHITE, 'r')
    for i, n in ipairs(THEMES.names) do
        local T = THEMES.list[n]
        local x, yy = L1 + 11 + (i - 1) % 16 * 37.2, y + 28 + floor((i - 1) / 16) * 26
        local name, on = 'theme_' .. n, set.theme == n
        local b, g = T.border or {110, 110, 120}, T.bg
        if n == 'classic' then g = {12, 16, 28} elseif n == 'glass' or n == 'crystal' then g = U.mix(g, {20, 28, 36}, 0.6) end
        if on or p.hover == name then p.fill(x - 2, yy - 2, 37, 24, on and C.GOLD or C.WHITE) end
        p.fill(x, yy, 33, 20, b); p.fill(x, yy, 33, 20, g, 2)
        p.hit(x, yy, 33, 20, name, function() if not on then sound(); set.theme = n; changed() end end, q.cap(n))
    end
    y = y + 92
    K.part(p, L1, y, WD, 'Size And Movement', {
        {'n', 'Small Map', tostring(set.size), function() q.size_to(set.size - 20) end, function() q.size_to(set.size + 20) end, 'Ctrl + mouse wheel over the map does the same'},
        {'n', 'Monsters On It', set.models .. '%', function() set.models = max(50, set.models - 10) end, function() set.models = min(300, set.models + 10) end, 'How big monsters, avatars and things are on the small map. Shift + mouse wheel over it does the same'},
        {'n', 'On The Big Map', set.bigmodels .. '%', function() set.bigmodels = max(50, set.bigmodels - 10) end, function() set.bigmodels = min(300, set.bigmodels + 10) end, 'The same for the big map'},
        K.num('ridesize', 'People On Mounts', 10, 60, 200, '%', 'How big a mount with its rider is on the map'),
        K.num('dots', 'Dots And Arrows', 10, 50, 250, '%'),
        K.num('questsize', 'Quest Markers', 10, 50, 300, '%'),
        K.on('pan', 'Moves Smoothly', 'You stay in the middle and the map glides by under you, and everyone on it glides too. Off: the map moves in steps, as it used to'),
        K.on('mid', 'Always In The Middle', 'At the edge of a map too: the small map shows dark ground past the end instead of stopping there'),
    })
    K.part(p, L2, y, WD, 'Border And Map', some(
        K.pick('edgecol', 'Border Colour', {{'theme', 'From The Theme'}, {'gold', 'Gold'}, {'silver', 'Silver'}, {'white', 'White'}, {'black', 'Black'}, {'none', 'No Border'}}, 'The line round the small map'),
        K.num('fade', 'Map See-Through', 10, 30, 100, '%', '100% is solid. Lower lets the game show through the small map'),
        {'s', 'Zoom For Each Zone', set.zone_zoom, function() V.zz_toggle() end, 'Each zone keeps the zoom you gave it. Off: one zoom everywhere', quiet = true},
        windower.dir_exists(windower.addon_path .. 'painted') and {'d', 'Map Style', {{true, 'Painted'}, {false, 'Original'}}, set.painted, function(v) V.paint(v) end, 'Painted: the redrawn maps, in the zones that have one', quiet = true} or nil,
        {'d', 'Maps In Every Zone', maps_of(false), set.pack, function(v) V.pack_everywhere(v) end, 'Which version of the maps: Remapster is the sharpest, Map Pack has the NMs, chests and hunting areas written on it. Picking one here clears the zones picked by themselves'},
        V.zone and {'d', 'Maps In This Zone', maps_of(true), V.pack_of() or (V.src and V.src[1] and V.src[1].painted and (set.paintin or ''):find('|' .. V.zone .. '=', 1, true) and (V.paint_on() and 'Painted' or V.S and V.S.name)) or 'same', function(v) V.pack_here(v) end, 'The version for the zone you\'re in. Remembered'}))
end

local PRESETS = {                                  -- name, what it sets, and how it looks: {banner at, plate at}
    {'Classic', {banner = true, bannerat = 'top', plate = 'always', plateat = 'bottom'}, 'Banner on top, where you are at the bottom'},
    {'Caption', {banner = true, bannerat = 'bottom', plate = 'always', plateat = 'bottom'}, 'Everything under the map'},
    {'Flipped', {banner = true, bannerat = 'bottom', plate = 'always', plateat = 'top'}, 'Where you are on top, the banner under the map'},
    {'Crown', {banner = true, bannerat = 'top', plate = 'always', plateat = 'top'}, 'Everything on top'},
    {'Simple', {banner = false, plate = 'always', plateat = 'bottom'}, 'No banner: the zone\'s name in plain words'},
    {'Banner Only', {banner = true, bannerat = 'top', plate = 'hover', plateat = 'bottom'}, 'Where you are only shows while the mouse is on the map'},
    {'Bare Map', {banner = false, plate = 'hover', plateat = 'bottom'}, 'Next to nothing round it until the mouse is on it'},
}
local function layout_page(p)
    K.card(p, L1, Y0, wide, 150, 'Layout')
    local tw = (wide - 16) / #PRESETS
    for i, r in ipairs(PRESETS) do
        local s, x, y = r[2], L1 + 8 + (i - 1) * tw + 3, Y0 + 28
        local on = true
        for k, v in pairs(s) do if set[k] ~= v then on = false end end
        local name = 'preset' .. i
        local hot = p.hover == name
        p.fill(x, y, tw - 6, 112, on and C.GOLD or hot and p.bcol or p.edge); p.fill(x, y, tw - 6, 112, on and U.mix(p.bg, C.GOLD, 0.14) or hot and p.hov or p.tile, on and 2 or 1)
        local cx, w = x + (tw - 6) / 2, 46
        local top = y + (s.banner and s.bannerat == 'top' and 24 or 16)
        local function bar(yy, ww, hh, c) p.fill(cx - ww / 2, yy, ww, hh, p.bcol); p.fill(cx - ww / 2, yy, ww, hh, c, 1) end
        p.fill(cx - w / 2, top, w, w, p.bcol); p.fill(cx - w / 2, top, w, w, {196, 166, 114}, 2)
        p.fill(cx - 2, top + w / 2 - 2, 5, 5, C.WHITE)
        local below = top + w + 3
        if s.plate == 'always' then
            if s.plateat == 'bottom' then bar(top + w - 4, 22, 10, p.bg); below = top + w + 9 else bar(s.bannerat == 'bottom' and top - 6 or top + 3, 22, 10, p.bg) end
        end
        if s.banner then bar(s.bannerat == 'top' and top - 13 or below, 46, 11, {92, 126, 150}) end
        p.lab(cx, y + 100, r[1], 8, on and C.GOLD or C.WHITE, 'c')
        p.hit(x, y, tw - 6, 112, name, function() sound(); for k, v in pairs(s) do set[k] = v end; changed() end, r[3])
    end
    local y = Y0 + 158
    local when = {{'always', 'Always'}, {'hover', 'With The Mouse On It'}, {'off', 'Never'}}
    local a = K.part(p, L1, y, WD, 'Zone Banner', some(
        K.on('banner', 'Show It', 'The zone\'s name over a strip of its scenery'),
        K.pick('bannerat', 'Where', {{'top', 'On Top'}, {'bottom', 'Under The Map'}}),
        K.on('figure', 'Its Character', 'The character or monster in the banner')))
    K.part(p, L1, a, WD, 'Menus', {K.on('shortmenu', 'Short Right-Click Menu', 'Only things to do right now, and Settings. Off: every switch in the menu too, as before'),
        K.pick('menubox', 'Settings Box', when, 'A small box that opens this window. A right-click on the map, then Settings, always does')})
    K.part(p, L2, y, WD, 'Where You Are', some(
        K.pick('plate', 'Show It', when, 'The little plate with your map square and which way you face'),
        K.pick('plateat', 'Where', {{'bottom', 'At The Bottom'}, {'top', 'At The Top'}}),
        K.on('zzbtn', 'Zoom Button Beside It', 'The round button that keeps a zoom for each zone')))
end

local function shows_page(p)
    local a = K.part(p, L1, Y0, WD, 'Everyone', some(
        K.on('mobs', 'Monsters'), K.on('npcs', 'NPCs'), K.on('players', 'Other Players'), K.on('party', 'Party'), K.on('mine', 'My Other Characters'),
        K.on('pets', 'Pets'), K.on('trusts', 'Trusts As Themselves'), K.on('names', 'Party Names'), K.on('wear', 'Party In Lockstyle')))
    K.part(p, L1, a, WD, 'Monsters', some(
        K.on('moving', 'They Move'), K.on('tidy', 'Tidy Crowds'), K.on('pulse', 'Red Pulse When Attacked'), K.on('seen', 'NMs Where Last Seen'),
        K.on('nmspots', 'NMs Where They Usually Are', 'Every NM where it usually is, and the ??? spots, until the real one is in sight. Not on Map Pack\'s maps: those have them written on'), K.on('scan', 'Wide Scan Results'), K.on('line', 'Line To Your Target')))
    local b = K.part(p, L2, Y0, WD, 'Places', some(
        K.on('places', 'Home Points, Exits And More'), K.on('doors', 'Doors, Levers, Elevators'), K.on('zonelines', 'Lines To Other Zones', 'The line you cross to the next zone, where it really is and as wide as it is'), K.on('fishspots', 'Fishing Spots', 'The waters the zone\'s own file marks for fishing'), K.on('shops', 'Shops, Guilds, Stables'), K.on('gather', 'Gathering Points'),
        K.on('special', 'Special NPCs As Themselves'), K.on('edges', 'Markers At The Edge'), K.on('links', 'Links To The Next Map'), K.on('paths', 'Clearer Paths')))
    b = K.part(p, L2, b, WD, 'Quests And Events', some(
        K.on('quests', 'Quests'), K.on('missions', 'Missions'), K.on('questclick', 'Click Opens Chronicle')))
    K.part(p, L2, b, WD, 'The Big Map\'s List', some(K.on('legend', 'Show The List'), K.on('loot', 'With What They Drop'), K.on('chips', 'Hide Buttons Beside The Map')))
end

local PIC = {pointer = 'arr_00', face = 'i_face', skull = 'i_skull', crown = 'i_crown', star = 'i_star', paw = 'i_paw', person = 'i_person', dot = 'dot', square = 'sq', diamond = 'dia'}
local function icons_page(p)
    K.card(p, L1, Y0, wide, 40 + 23 * 5, 'Icons')
    for i, k in ipairs(q.KINDS) do
        local key = 'i_' .. k[1]
        local names = {}
        if k[1] == 'places' then names = {'itself', 'game', 'badge'}
        else
            if k[1] == 'avatar' or k[1] == 'pet' or q.MONSTER[k[1]] then names[1] = 'itself' end
            for _, n in ipairs(q.ICONS) do names[#names + 1] = n end
            if q.mine(k[1]) then names[#names + 1] = 'mine' end
        end
        local list = {}
        for j, n in ipairs(names) do list[j] = {n, n == 'itself' and 'As Themselves' or n == 'badge' and 'Simple Badge' or n == 'game' and 'The Game\'s Own' or q.cap(n)} end
        local x, y = i % 2 == 1 and L1 or L2, Y0 + 28 + floor((i - 1) / 2) * 23
        p.lab(x + 12, y + 10, k[2], 9, p.soft)
        if PIC[set[key]] then p.icon(x + WD - 184, y + 1, 18, IMG .. PIC[set[key]] .. '.png', U.mix(p.bg, p.bcol, 0.05)) end
        drop(p, x + WD - 162, y, 150, 'icon_' .. k[1], list, set[key], function(v) set[key] = v; changed() end, 'How they show on the map')
    end
    p.lab(L1 + 12, Y0 + 40 + 23 * 5 + 16, 'Your own pictures: data/icons/<who>.png, then pick My Picture here.', 8.5, C.DIM)
    local cols = {}
    for _, c in ipairs({'grey', 'white', 'gold', 'red', 'orange', 'green', 'blue', 'purple', 'pink', 'black'}) do cols[#cols + 1] = {c, q.cap(c)} end
    for side = 0, 1 do                             -- up to four circles around you
        local lines = {}
        for i = side * 2 + 1, side * 2 + 2 do
            local k = V.RINGS[i]
            lines[#lines + 1] = K.num(k[1], 'Circle ' .. i, 1, 0, 50, set[k[1]] == 0 and '  (Off)' or ' Yalms', 'A circle this far around you. 0: none')
            local list = cols
            if tostring(set[k[2]]):find(',') then list = {{set[k[2]], 'Your Own'}}; for _, c in ipairs(cols) do list[#list + 1] = c end end
            lines[#lines + 1] = K.pick(k[2], 'Its Colour', list, 'Any other: //mmp range 21 255 80 60')
        end
        K.part(p, side == 0 and L1 or L2, Y0 + 40 + 23 * 5 + 40, WD, side == 0 and 'Circles Around You' or 'More Circles', lines)
    end
end

local function events_page(p)
    K.part(p, L1, Y0, WD, 'Under The Map', some(
        K.on('kiline', 'Key Items (Rabao, Mhaura)', 'Rabao: when your next Moglophone is ready. Mhaura: which Ambuscade primers you have'),
        K.pick('primers', 'Ambuscade Primers', {{'both', 'Both Volumes'}, {'1', 'Vol. 1 Only'}, {'2', 'Vol. 2 Only'}}),
        K.pick('abystyle', 'Abyssea Timer', {{'duo', 'Boss And Caturae'}, {'plate', 'Plate'}, {'stone', 'Traverser Stone'}, {'plain', 'Plain'}})))
    K.part(p, L2, Y0, WD, 'Sortie', some(
        {'d', 'Map', {{'both', V.SORTIE.names.both}, {'floor', V.SORTIE.names.floor}, {'game', V.SORTIE.names.game}}, set.sortie, function(v) if set.sortie ~= v then V.sortie_view(v) end end, quiet = true},
        {'s', 'Sector Colours', not set.sortieplain, function(on) V.sortie_colours(on) end, 'Every sector in its own colour', quiet = true},
        K.on('rooms', 'What Is In Each Room')))
end

local function more_page(p)
    local c = K.part(p, L1, Y0, WD, 'Compass Bar', {
        K.on('bar', 'Show It', 'A bar along the top: who is in front of you and to your sides. Drag it anywhere, Ctrl + Mouse Wheel makes it bigger or smaller'),
        K.on('bar_mob', 'Monsters'), K.on('bar_party', 'Party'), K.on('bar_pet', 'Your Pet'), K.on('bar_player', 'Other Players'), K.on('bar_npc', 'NPCs'),
        K.pick('barspan', 'How Much It Shows', {{120, '120 Degrees'}, {180, '180 Degrees'}, {360, 'All Around You'}}, 'How far to your sides'),
        K.num('barw', 'Width', 20, 240, 1200, ''),
    })
    local a = K.part(p, L2, Y0, WD, 'Pins', {
        K.on('pins', 'Show Your Pins', 'Right-click the map: Add A Pin Here. Right-click a pin to change its name, symbol or colour'),
        K.on('pinshare', 'Same On All Your Characters', 'A pin you add, change or take away does the same on your other characters that are online'),
    })
    a = K.part(p, L2, a, WD, 'Crystals, Books And Places', {K.on('printed', 'The Ones Printed On The Map', 'Remapster\'s new maps have their own crystals and books printed on them. Off: MiniMap\'s moving ones in their place'), K.num('placesize', 'Their Size', 10, 50, 200, '%', 'Home points, survival guides, exits, moogles and so on')})
    if V.mount_menu then K.part(p, L1, c, WD, 'Mount Button', {K.on('mountbtn', 'Show It', 'Right of the zoom button: click to get on or off. Right-click to pick which mount'), K.on('mountall', 'Everyone Gets On', 'Your other characters in the zone get on and off with you'), K.num('mountsize', 'Size', 10, 60, 200, '%')}) end
    K.part(p, L2, a, WD, 'The Map', {K.on('moves', 'Gates, Lifts And Ships', 'Gates near you open or shut, lifts going up or down, ships at the dock, and gas in the way, as they are right now'), K.on('crisp', 'Map As Sharp As The Screen', 'Cuts the map for your real screen size when Windower\'s UI is scaled up. Off: quicker to load, softer')})
end
local PAGES = {{'look', 'Shape And Look', look_page}, {'layout', 'Layout', layout_page}, {'shows', 'What Shows', shows_page}, {'more', 'More', more_page}, {'icons', 'Icons', icons_page}, {'events', 'Events', events_page}}
local function content(p)
    local w = p.w
    p.lab(14, 16, 'MiniMap', 12, C.GOLD)
    p.lab(88, 17.5, _addon.version, 8.5, C.GREY)
    p.lab(w / 2 + 20, 17, q.demo() and 'Demo: made-up characters' or q.name() or '', 8.5, q.demo() and C.TEAL or C.DIM, 'c')
    local hot = p.hover == 'x'
    p.fill(w - 34, 5, 28, 22, hot and C.RED or p.edge); p.fill(w - 34, 5, 28, 22, hot and {120, 30, 34} or p.tile, 1)
    p.lab(w - 20, 15, 'x', 11, C.WHITE, 'c'); p.hit(w - 40, 1, 39, 30, 'x', function() V.win_hide() end, 'Close (Esc does it too)')
    local tabs = {}
    for _, t in ipairs(PAGES) do tabs[#tabs + 1] = t end
    for _, t in ipairs(V.win_pages) do tabs[#tabs + 1] = t end
    local tw, now = floor(wide / #tabs), tabs[1]
    for i, t in ipairs(tabs) do
        local on = page == t[1]
        if on then now = t end
        p.button(12 + (i - 1) * tw, 38, tw - 3, 24, 'tab_' .. t[1], t[2], function() if page ~= t[1] then sound() end; page, drop_ = t[1], nil; q.redraw() end, on, on and C.GOLD or nil, nil, #tabs > 6 and 7.8 or 8.5)
    end
    now[3](p, K)
    local y = W.HEIGHT - 58
    p.button(12, y, 130, 24, 'demo', q.demo() and 'Demo: On' or 'Demo', function() sound(not q.demo()); windower.send_command('minimap demo') end, q.demo(), nil, 'Made-up characters in East Ronfaure, to try things out or for pictures')
    p.button(148, y, 290, 24, 'sync', 'Copy To My Other Characters', function() sound(); windower.send_command('minimap sync') end, false, nil, 'Everything here, with the map\'s place and size')
    local again = sure and os.clock() - sure < 4
    p.button(444, y, 184, 24, 'reset', again and 'Sure? Click Again' or 'Reset Place And Size', function()
        if sure and os.clock() - sure < 4 then sure = nil; sound(false); windower.send_command('minimap reset') else sure = os.clock() end
    end, again, C.RED, 'The map back to where it started on screen')
    W.foot = 'Drag to move.  Ctrl + mouse wheel: size.'
    drop_list(p)
    return W.HEIGHT
end

---------------------------------------------------------------- opening, closing, the mouse
local function load_()
    if W then return true end
    local ok, w = pcall(require, 'view')
    if not ok then q.chat('The settings window needs its view.lua: unzip MiniMap again.'); return false end
    W = w; C, U = W.C, W.U
    W.WIDTH, W.HEIGHT, W.MINI, W.roomy, W.content = 640, 600, 200, true, content
    W.on_measured = function() if st.sm or W.sm then set.wsm = sm_write(W.sm or st.sm); q.save() end end
    W.newer = function(t)                          -- something was drawn since that would lie over the window: the map made again, or another addon's window
        if (V.built or 0) > t then return true end
        for _, c in ipairs(require('ontop').others()) do if c.at > t and c.at < 1e6 then return true end end
        return false
    end
    return true
end
function V.win_open(id) return W and W.open and (not id or page == id) or false end
function V.win_show(id)
    if not q.who() or not load_() then return end
    if id then page = id end
    use(); drop_, sure, press, drag = nil, nil, nil, nil
    if not W.open then sound() end
    W.show(); require('ontop').focus(); q.redraw()
end
function V.win_hide() if W and W.open then drop_, press, drag = nil, nil, nil; W.close(); q.redraw() end end
function V.win_toggle() if W and W.open then sound(false); V.win_hide() else V.win_show() end end
function V.win_box() return W and W.open and W.revealed and W.geo or nil end
function V.win_busy() return W and W.open and drag ~= nil or false end
function V.win_raise() if W and W.open then W.raise() end end
function V.win_esc()
    if not (W and W.open) then return false end
    if drop_ then drop_ = nil; W.dirty = true else V.win_hide() end
    return true
end
local function let_go() local g = W.ghosting; drag = nil; if g then W.ghost_off(); keep() end end
function V.win_mouse(t, x, y, delta, ctrl)
    if not (W and W.open and W.geo) then return false end
    if drag then
        if t == 0 then
            if not W.ghosting and (math.abs(x - drag.x0) > 3 or math.abs(y - drag.y0) > 3) then W.ghost_on() end
            if W.ghosting then W.ghost_move(x - drag.dx, y - drag.dy) end
        elseif t == 2 then let_go() end
        return true
    end
    if t == 2 and press then
        local was, h = press, W.hit(x, y)
        press = nil
        if h and h.name == was and h.act then W.dirty = true; h.act() end
        return true
    end
    if not U.inside(W.geo, x, y) then
        if t == 0 and W.hover then W.hover = nil; W.dirty = true end
        return false
    end
    local h = W.hit(x, y)
    if t == 0 then
        local name = h and h.name or 'window'
        if name ~= W.hover then W.hover = name; W.dirty = true end
    elseif t == 1 then
        if drop_ and not (h and h.name:find('^drop_')) and not (h and h.name == drop_.name) then drop_ = nil; W.dirty = true      -- a click beside an open list closes it
        elseif h and h.act then press = h.name
        elseif not (h and h.name == 'drop_back') then drag = {dx = x - W.geo.x, dy = y - W.geo.y, x0 = x, y0 = y} end
    elseif t == 10 and ctrl then
        local n = U.clamp(floor((st.scale + (delta > 0 and 0.05 or -0.05)) * 100 + 0.5) / 100, 0.6, 2)
        if n ~= st.scale then st.x, st.y, st.scale = W.geo.x, W.geo.y, n; keep(); W.dirty = true end
    elseif t == 4 then
        if drop_ then drop_ = nil; W.dirty = true end
    end
    return true
end
windower.register_event('postrender', function() if W and W.open then W.after_draw(os.clock(), function() end) end end)
local seen, drawn = nil, 0
windower.register_event('prerender', function()
    if not (W and W.open) then return end
    local now = os.clock()
    if not q.who() then V.win_hide(); return end
    W.waited = (W.posts or 0) > 0 and 0 or (W.waited or 0) + 1
    if W.waited > 30 then W.posts = 0; W.after_draw(now, function() end); W.posts = 0 end      -- (Windower never says the screen is drawn: here then)
    if not W.objs then return end
    W.align(now)
    if (V.built or 0) > (W.made_at or 0) and seen ~= V.built and W.revealed and not drag and not press and not W.new and not W.staged then seen = V.built; W.raise() end
    if sure and now - sure >= 4 then sure = nil; W.dirty = true end
    if W.shown_zone ~= q.name() or W.shown_demo ~= q.demo() then W.shown_zone, W.shown_demo = q.name(), q.demo(); W.dirty = true end
    if W.dirty and not drag and now - drawn >= 0.05 then drawn = now; st.theme = THEMES.list[set.theme] and set.theme or 'slate'; W.layout() end
end)
windower.register_event('logout', function() if W and W.open then W.close() end; if W then W.destroy() end; st.sm = nil end)
windower.register_event('unload', function() if W then W.destroy() end end)
end

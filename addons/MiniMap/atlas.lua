-- atlas.lua - a click on a zone's exit shows the map behind it, and pins of your own. Part of MiniMap.
return function(V, q)
local set, kit, TABLE = q.set, q.kit, q.TABLE
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local IMG = windower.addon_path .. 'img/'
local res = require('resources')
local function sound(n) pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. n .. '.wav') end
---------------------------------------------------------------- the map behind an exit
local ids                                          -- a zone's name, only its letters -> its number
local function plain(s) return (s:lower():gsub('[^%w]', '')) end
local function zone_of(name)
    if not ids then
        ids = {}
        for id, z in pairs(res.zones) do if type(id) == 'number' and z.en and TABLE[id] then ids[plain(z.en)] = ids[plain(z.en)] or id end end
    end
    return ids[plain(name or '')]
end
local function zname(z) local e = res.zones[z]; return e and e.en or ('Zone ' .. tostring(z)) end
V.zone_of = zone_of
local exits = {}
function V.exit_seen(p, x, y, s)                   -- (drawn just now: MiniMap.lua)
    local z = p.label ~= 'Exit' and zone_of(p.label)
    if z and z ~= V.zone then exits[#exits + 1] = {x = x, y = y, r = max(9, s * 0.6), zone = z}; return true end
end
local function close_look() V.browse = nil; if V.peek then V.peek = nil; V.zone = nil; V.floor = nil end end
local function look(z, from, trail)                -- that zone's map, with the way back to `from` in the middle
    if not TABLE[z] then return end
    sound('click')
    if z == q.zone_id() then close_look(); return end
    local has = q.DAT.sources(TABLE[z][1][2]); local n = #has; q.DAT.close(has)
    if n == 0 then q.chat('No picture of that map was found.'); return end
    V.browse = {zone = z, from = from, trail = trail}
    V.peek, V.zone, V.floor, V.manual = z, nil, true, false
end
local link_before = V.link_at
function V.link_at(x, y)
    local l = link_before and link_before(x, y)
    if l then return l end
    for _, e in ipairs(exits) do if (x - e.x) ^ 2 + (y - e.y) ^ 2 <= e.r ^ 2 then return e end end
end
local mouse_before = V.link_mouse
function V.link_mouse(t, x, y)
    local p = V.link_down
    if not p.e.zone then return mouse_before(t, x, y) end
    if (x - p.x) ^ 2 + (y - p.y) ^ 2 > 36 then V.link_down = nil; return end
    if t ~= 2 then return end
    V.link_down = nil
    local trail = {}
    for i, z in ipairs(V.browse and V.browse.trail or {}) do trail[i] = z end
    trail[#trail + 1] = V.zone
    look(p.e.zone, V.zone, trail)
end
local function back()
    local b = V.browse
    if not b then return false end
    local t = b.trail or {}
    local z = table.remove(t)
    if not z or z == q.zone_id() or #t == 0 then sound('remove'); close_look() else look(z, b.zone, t) end
    return true
end
local esc_before = V.goto_esc
function V.goto_esc() if V.browse then return back() end return esc_before and esc_before() or false end
local function arrive()                            -- the new zone's map is up: show where you'd come in
    local b = V.browse
    if not b or b.ready or V.zone ~= b.zone or not V.rec then return end
    b.ready = true
    local want = b.from and plain(zname(b.from))
    for _, p in ipairs(V.places_now and V.places_now() or {}) do
        if p.kind == 'exit' and p.label and plain(p.label) == want then
            b.at = {p.x, p.y}
            local r = p.rec or V.rec
            if p.rec and p.rec ~= V.rec then V.show_map(p.rec, p.x, p.y) else V.cx, V.cy = q.to_px(r, p.x, p.y); q.redraw() end
            return
        end
    end
end
---------------------------------------------------------------- pins
local COL = {{'red', {235, 70, 60}}, {'orange', {245, 145, 45}}, {'gold', {245, 205, 70}}, {'green', {80, 200, 100}}, {'blue', {80, 150, 250}}, {'purple', {175, 105, 240}}, {'white', {245, 245, 245}}}
local SYM = {{'pin', 'zz_pin.png'}, {'star', 'i_star.png'}, {'skull', 'i_skull.png'}, {'paw', 'i_paw.png'}, {'chest', 'chest.png'}, {'shop', 'm_shop.png'}, {'question', 'qm.png'}, {'person', 'i_person.png'}}
local function of(l, n) for _, e in ipairs(l) do if e[1] == n then return e[2] end end return l[1][2] end
local pins, loaded = {}, nil                       -- {zone, map, x, y, sym, col, name}
local function clean(s) return (tostring(s or ''):gsub('[%c|]', ' '):gsub('^%s+', ''):sub(1, 40)) end
local function line(p) return ('%d|%d|%.1f|%.1f|%s|%s|%s'):format(p.zone, p.map, p.x, p.y, p.sym, p.col, clean(p.name)) end
local function unline(s)                           -- only ever read as words and numbers
    local z, m, x, y, sy, c, n = s:match('^(%d+)|(%-?%d+)|(%-?[%d%.]+)|(%-?[%d%.]+)|(%l+)|(%l+)|(.*)$')
    z, m, x, y = tonumber(z), tonumber(m), tonumber(x), tonumber(y)
    if z and m and x and y then return {zone = z, map = m, x = x, y = y, sym = sy, col = c, name = clean(n)} end
end
local function id(p) return ('%d|%d|%.1f|%.1f'):format(p.zone, p.map, p.x, p.y) end
local function file() local w = q.who(); return w and windower.addon_path .. 'data/pins_' .. w .. '.txt' end
local function load_pins()
    local f = file()
    if not f or loaded == f then return end
    loaded, pins = f, {}
    local h = io.open(f, 'r')
    if not h then return end
    for l in h:lines() do local p = unline((l:gsub('\r$', ''))); if p then pins[#pins + 1] = p end end
    h:close()
end
local function keep()
    local f = file()
    if not f then return end
    local h = io.open(f, 'w')
    if not h then q.chat('Could not save your pins.'); return end
    for _, p in ipairs(pins) do h:write(line(p), '\n') end
    h:close()
end
local function put_pin(p, quiet)                   -- new, or the same spot with another name or look
    for i, o in ipairs(pins) do if id(o) == id(p) then pins[i] = p; keep(); if not quiet and set.pinshare then windower.send_ipc_message('mmp|pin|+|' .. line(p)) end return end end
    pins[#pins + 1] = p; keep()
    if not quiet and set.pinshare then windower.send_ipc_message('mmp|pin|+|' .. line(p)) end
end
local function drop_pin(k, quiet)
    for i = #pins, 1, -1 do if id(pins[i]) == k then table.remove(pins, i) end end
    keep()
    if not quiet and set.pinshare then windower.send_ipc_message('mmp|pin|-|' .. k) end
end
windower.register_event('ipc message', function(msg)
    local how, rest = msg:match('^mmp|pin|([%+%-])|(.+)$')
    if not how or not set.pinshare then return end
    load_pins()
    if not loaded then return end
    if how == '+' then local p = unline(rest); if p then put_pin(p, true) end else drop_pin(rest, true) end
end)
local spots = {}
local function pin_at(x, y)
    for i = #spots, 1, -1 do local s = spots[i]; if (x - s.x) ^ 2 + (y - s.y) ^ 2 <= s.r ^ 2 then return s.p end end
end
V.pin_at = pin_at
local function new_pin(x, y, name)
    local n = 1
    for _, p in ipairs(pins) do if p.zone == V.zone then n = n + 1 end end
    local p = {zone = V.zone, map = V.rec[1] or 0, x = floor(x * 10 + 0.5) / 10, y = floor(y * 10 + 0.5) / 10, sym = set.pinsym, col = set.pincol, name = clean(name) ~= '' and clean(name) or 'Pin ' .. n}
    put_pin(p); sound('click')
    return p
end
---------------------------------------------------------------- typing a name
local KEYS = {[57] = ' ', [12] = '-', [51] = ',', [52] = '.', [40] = "'", [2] = '1', [3] = '2', [4] = '3', [5] = '4', [6] = '5', [7] = '6', [8] = '7', [9] = '8', [10] = '9', [11] = '0'}
for i, row in ipairs({{16, 'qwertyuiop'}, {30, 'asdfghjkl'}, {44, 'zxcvbnm'}}) do for k = 1, #row[2] do KEYS[row[1] + k - 1] = row[2]:sub(k, k) end end
local box
local function show_typing()
    local geo = q.geo()
    if not (V.typing and geo) then if box then windower.text.delete(box.n); box = nil end return end
    if not box then
        box = kit.text(true)
        local T = q.THEMES.list[set.theme] or q.THEMES.list.slate
        windower.text.set_bg_color(box.n, 245, T.bg[1], T.bg[2], T.bg[3]); windower.text.set_bg_border_size(box.n, 6); windower.text.set_bg_visibility(box.n, true)
    end
    local s = ' Name: ' .. V.typing.s .. (os.clock() % 1 < 0.5 and '_' or ' ') .. '   Enter: Done   Esc: Leave It '
    kit.write(box, s, max(4, geo.mx + geo.ms / 2 - #s * 3.6), geo.my + geo.ms * 0.45, 12, 255, 240, 200)
end
local function end_typing(good)
    local t = V.typing
    V.typing = nil
    if t and good and clean(t.s) ~= '' then t.p.name = clean(t.s); put_pin(t.p); sound('click') end
    show_typing()
end
function V.type_key(key, down)                     -- true: the game doesn't get it
    if not V.typing then return false end
    if not down then return true end
    if key == 28 or key == 156 then end_typing(true)
    elseif key == 1 then end_typing(false)
    elseif key == 14 then V.typing.s = V.typing.s:sub(1, -2)
    elseif KEYS[key] and #V.typing.s < 40 then V.typing.s = V.typing.s .. (V.shift and KEYS[key]:upper() or KEYS[key]) end
    return true
end
local modal_before = V.modal
function V.modal(t, x, y, delta)
    if V.typing and (t == 1 or t == 4) then end_typing(true); return true end
    return modal_before and modal_before(t, x, y, delta) or false
end
---------------------------------------------------------------- the menu
table.insert(V.menu_more, function(items, best, list, reopen)
    local m = V.menu_xy
    if not m or not V.rec or q.demo() then return end
    local p = pin_at(m[1], m[2])
    if p then
        local l = {{p.name, function() end, nil, nil, {255, 225, 150}}, {'Rename This Pin', function() V.typing = {p = p, s = p.name} end}}
        l[#l + 1] = {(list == 'pinsym' and 'v ' or '> ') .. 'Symbol', function() reopen(list ~= 'pinsym' and 'pinsym' or false) end}
        for _, e in ipairs(list == 'pinsym' and SYM or {}) do
            l[#l + 1] = {(p.sym == e[1] and '  * ' or '    ') .. e[1]:sub(1, 1):upper() .. e[1]:sub(2), function() p.sym = e[1]; set.pinsym = e[1]; q.save(); put_pin(p); sound('click'); reopen(list) end, p.sym == e[1], IMG .. e[2]}
        end
        l[#l + 1] = {(list == 'pincol' and 'v ' or '> ') .. 'Colour', function() reopen(list ~= 'pincol' and 'pincol' or false) end}
        for _, e in ipairs(list == 'pincol' and COL or {}) do
            l[#l + 1] = {(p.col == e[1] and '  * ' or '    ') .. e[1]:sub(1, 1):upper() .. e[1]:sub(2), function() p.col = e[1]; set.pincol = e[1]; q.save(); put_pin(p); sound('click'); reopen(list) end, p.col == e[1], nil, e[2]}
        end
        l[#l + 1] = {'Take This Pin Away', function() drop_pin(id(p)); sound('remove') end}
        for i = #l, 1, -1 do table.insert(items, 1, l[i]) end
    elseif q.on_shape(m[1], m[2]) then
        table.insert(items, 1, {'Add A Pin Here', function()
            local geo, r = q.geo(), V.rec
            if not (geo and r) then return end
            load_pins()
            local s = geo.ms / (V.n * V.U)
            local ux, uy = V.tx * V.U + (m[1] - geo.mx) / s, V.ty * V.U + (m[2] - geo.my) / s
            local n = new_pin((ux + r[4]) * 5 / r[3], -(uy + r[5]) * 5 / r[3])
            V.typing = {p = n, s = ''}
        end})
    end
end)
---------------------------------------------------------------- drawing
local links_before = V.draw_links
function V.draw_links(pic, hit, label, k)
    if links_before then links_before(pic, hit, label, k) end
    spots = {}
    local big = q.big()
    local b = V.browse
    if b and b.at and V.zone == b.zone then
        local x, y, on = q.screen(q.to_px(V.rec, b.at[1], b.at[2]))
        if on then V.who = 'at_in'; pic('poi', IMG .. 'ring.png', x, y, (30 + 6 * math.sin(os.clock() * 4)) * k, {255, 215, 90}); hit(x, y, 'The way in from ' .. zname(b.from)) end
    end
    if set.pins and not q.demo() and V.rec then
        load_pins()
        local s = (big and 21 or 16) * max(0.9, k)
        for n, p in ipairs(pins) do
            if p.zone == V.zone and p.map == (V.rec[1] or 0) then
                local x, y, on = q.screen(q.to_px(V.rec, p.x, p.y))
                if on then
                    V.who = 'pn' .. n
                    pic('poi', IMG .. 'dot.png', x, y, s * 1.25, of(COL, p.col))
                    V.who = 'ps' .. n
                    pic('poi', IMG .. of(SYM, p.sym), x, y, s * 0.85)
                    hit(x, y, p.name .. '\nRight-Click: Change It')
                    spots[#spots + 1] = {x = x, y = y, r = s * 0.7, p = p}
                    if big then label(p.name, x + s * 0.75, y - s * 0.35, of(COL, p.col), 8 * max(1, k)) end
                end
            end
        end
    end
    V.who = nil
end
local extra_before = V.draw_extra
function V.draw_extra(pic, hit, k, now, big)
    if not V.browse then if extra_before then extra_before(pic, hit, k, now, big) end return end
    V.travel_buttons = {}                          -- (only the way back while you look around)
    local geo = q.geo()
    if not (big and geo and V.peek) then return end
    local w, h = max(110, 128 * k), max(28, 32 * k)
    local cy = geo.my + geo.ms - h / 2 - 10
    for i, b in ipairs({{'b_back.png', 'Back to the map before', back}, {'b_mymap.png', 'Back to where you are', function() sound('remove'); close_look() end}}) do
        local cx = geo.mx + geo.ms / 2 + (i * 2 - 3) * (w / 2 + 6)
        V.who = 'at_b' .. i
        pic('goal', IMG .. b[1], cx, cy, w, nil, 255, h)
        hit(cx, cy, b[2])
        V.travel_buttons[#V.travel_buttons + 1] = {x0 = cx - w / 2, y0 = cy - h / 2, x1 = cx + w / 2, y1 = cy + h / 2, fn = b[3]}
    end
    V.who = nil
end
function V.exits_clear() exits = {} end
windower.register_event('prerender', function()
    if V.browse then
        if not q.big() or not V.peek then close_look() else arrive() end
    end
    if V.typing or box then show_typing() end
end)
windower.register_event('zone change', function() if V.browse then close_look() end end_typing(false) end)
---------------------------------------------------------------- //mmp pin <name>: where you stand
function V.pin_cmd(a, rest)
    load_pins()
    local me = q.me()
    if a == 'list' then
        local n = 0
        for _, p in ipairs(pins) do if p.zone == V.zone then n = n + 1; q.chat(p.name) end end
        q.chat(n == 0 and 'No pins in this zone.' or n .. ' here, ' .. #pins .. ' in all.'); return
    end
    if V.peek or not (me and V.rec) then q.chat('No map to put a pin on here.'); return end
    local p = new_pin(me.x, me.y, rest)
    q.chat('Pin: ' .. p.name .. '. Right-click it on the map to change it.')
end
end

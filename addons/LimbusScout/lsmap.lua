-- lsmap.lua - the floor map for LimbusScout (//ls map).
-- Maps: Remapster, BG Wiki (bg-wiki.com), used with credit. lsmapdata.lua says which picture
-- each floor uses and where its teleports (teal pads) and arrival markers are.
--
-- The map follows the floor you are on (the game names it in the Limbus display), shows the
-- teleports as pulsing gold rings, and - once the floor is lined up - you and your party.
-- Lining up: click "Set my spot", then click where you are standing. The first floor of each
-- kind needs that twice (two spots 20+ yalms apart, to learn the scale); after that one click
-- per floor. Line-ups and any teleports you add yourself are kept in data/map_cal.lua, written
-- only when you set something, so all your windows share them.
--
-- Mouse: drag the panel anywhere, scroll over the map to zoom in/out, hold the right button
-- on a zoomed map to move around it, Ctrl + scroll to resize the panel.

local images = require('images')
local texts = require('texts')
local M = {}
local ctx, DIR, DATA

local GRID, TPX = 6, 64                 -- each picture: 6x6 tiles of 64 px = 384 px across
local ZOOM = {6, 5, 4, 3, 2}         -- tiles across at each zoom step (scroll to change)
local is_open, key, manual_key, demo = false, nil, nil, false
local cal = {s = {}, at = {}, pads = {}, learn = {}}
local setting, pending, marking = false, nil, false
local ui, geo = nil, nil
local view = {cx = 192, cy = 192, manual = false}
local drag, pan, hover_inside = nil, nil, false
local told = {}

---------------------------------------------------------------- shared line-ups (data/map_cal.lua)
local function cal_path() return windower.addon_path .. 'data/map_cal.lua' end

local function read_table(path)
    local f = loadfile(path)
    local ok, t = pcall(function() return f and f() end)
    return ok and type(t) == 'table' and t or nil
end

-- your own line-ups (data/map_cal.lua), with the ones that come with the addon (lsmapcal.lua)
-- filling in any floor you haven't lined up yourself
local function load_cal()
    local t = read_table(cal_path()) or {}
    t.s, t.at, t.pads, t.learn = t.s or {}, t.at or {}, t.pads or {}, t.learn or {}
    local def = read_table(windower.addon_path .. 'lsmapcal.lua')
    if def then
        for _, part in ipairs({'s', 'at', 'pads', 'learn'}) do
            for k, v in pairs(def[part] or {}) do if t[part][k] == nil then t[part][k] = v end end
        end
    end
    cal = t
end

local function ser(v, ind)
    if type(v) == 'number' then return ('%.3f'):format(v):gsub('%.?0+$', '') end
    if type(v) == 'string' then return ('%q'):format(v) end
    if type(v) == 'boolean' then return tostring(v) end
    if type(v) ~= 'table' then return 'nil' end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out = {}
    for _, k in ipairs(keys) do
        local ks = type(k) == 'number' and ('[' .. k .. ']') or ('[' .. ('%q'):format(k) .. ']')
        out[#out + 1] = ind .. '    ' .. ks .. ' = ' .. ser(v[k], ind .. '    ')
    end
    return '{\n' .. table.concat(out, ',\n') .. '\n' .. ind .. '}'
end

-- change(fn): read the newest copy (another window may have written it), change it, write it, tell the others
local function change(fn)
    load_cal()
    fn(cal)
    if not windower.dir_exists(windower.addon_path .. 'data') then windower.create_dir(windower.addon_path .. 'data') end
    local f = io.open(cal_path(), 'w')
    if f then
        f:write('-- LimbusScout map line-ups (written by //ls map; shared by all your windows)\nreturn ' .. ser(cal, '') .. '\n')
        f:close()
    end
    windower.send_ipc_message('ls|mapcal')
end

---------------------------------------------------------------- which floor
local function zone_name()
    if demo then return 'Temenos' end
    local i = windower.ffxi.get_info()
    local z = i and i.zone
    return z == 38 and 'Apollyon' or z == 37 and 'Temenos' or nil
end

-- the game's floor name (e.g. "Center_Tower_F1") -> map key, or nil if it isn't one we know
local function key_from_name(name, zone)
    if not name or name == '' then return nil end
    if cal.learn[name] and DATA[cal.learn[name]] then return cal.learn[name] end
    local n = name:lower()
    local f = n:match('f(%d)') or n:match('floor_?(%d)') or n:match('(%d)$')
    local k
    if zone == 'Apollyon' or n:find('apol') then
        if n:find('entr') or n:find('lobby') then k = 'AENT1'
        elseif n:find('north_?west') or n:find('%f[%a]nw%f[%A]') then k = 'ANW'
        elseif n:find('south_?west') or n:find('%f[%a]sw%f[%A]') then k = 'ASW'
        elseif n:find('north_?east') or n:find('%f[%a]ne%f[%A]') then k = 'ANE'
        elseif n:find('south_?east') or n:find('%f[%a]se%f[%A]') then k = 'ASE' end
    else
        if n:find('entr') or n:find('lobby') then k = 'TENT'
        elseif n:find('cent') then k = (n:find('b%d') or n:find('base')) and 'TCB1' or (f and 'TC' .. f)
        elseif n:find('north') then k = f and 'TN' .. f
        elseif n:find('west') then k = f and 'TW' .. f
        elseif n:find('east') then k = f and 'TE' .. f end
    end
    return k and DATA[k] and k or nil
end

-- Where you stand also tells the floor: every lined-up floor sits somewhere else in the zone, and
-- lsmapmask.lua says where each map's floor is drawn. The game only names the floor during the
-- Limbus display, so in the lobby (or right after a teleport) this is what finds it.
local MASK = {}
local group                 -- which kind of floor a map is (defined further down)
local function on_floor(k, gx, gy)
    local a = cal.at[k]
    local info = DATA[k]
    local rows = MASK[k]
    if not (a and info and rows) then return false end
    local s = cal.s[group(k)] or (a.borrowed and cal.s.T)
    if not s then return false end
    local mx, my = a.ox + s * gx, a.oy - s * gy
    local c = info.crop
    local cx, cy = (mx - c[1]) * 384 / c[3], (my - c[2]) * 384 / c[3]
    local col, row = math.floor(cx / 8), math.floor(cy / 8)
    if col < 0 or row < 0 or col > 47 or row > 47 then return false end
    local hex = rows[row + 1]
    local nib = tonumber(hex:sub(math.floor(col / 4) + 1, math.floor(col / 4) + 1), 16)
    return math.floor(nib / 2 ^ (3 - col % 4)) % 2 == 1
end

local function auto_key()
    local z = zone_name()
    if demo then return 'TN2' end
    local named = key_from_name(ctx.floor_name(), z)
    if z ~= 'Temenos' then return named end
    local me = windower.ffxi.get_mob_by_target('me')
    if not me then return named end
    local hits = {}
    for _, k in ipairs(DATA.order[z]) do
        if on_floor(k, me.x, me.y) then
            if k == named then return named end            -- the game's name agrees with where you stand
            hits[#hits + 1] = k
        end
    end
    if #hits == 1 then return hits[1] end
    return named or hits[1]
end

local function d() return ctx.data() end
local function size() return math.max(160, math.min(800, tonumber(d().size) or 300)) end
local function zoom_n() return ZOOM[math.max(1, math.min(#ZOOM, tonumber(d().zoom) or 1))] end

group = function(k)
    if k == 'TENT' then return 'TENT' end
    if k:find('^TC') then return 'TC' end
    if k:find('^T') then return 'T' end
    if k:find('^AENT') then return 'AE' end
    return 'A'
end

---------------------------------------------------------------- coordinates
-- map px = the 512x512 BG Wiki map; crop px = 0..384 across the part shown
local function to_crop(mx, my)
    local c = DATA[key].crop
    local k = GRID * TPX / c[3]
    return (mx - c[1]) * k, (my - c[2]) * k
end
local function from_crop(cx, cy)
    local c = DATA[key].crop
    local k = c[3] / (GRID * TPX)
    return c[1] + cx * k, c[2] + cy * k
end
local function crop_to_screen(cx, cy)
    local s = geo.ms / (geo.n * TPX)
    return geo.mx + (cx - geo.tx * TPX) * s, geo.my + (cy - geo.ty * TPX) * s
end
local function screen_to_crop(sx, sy)
    local s = geo.ms / (geo.n * TPX)
    return (sx - geo.mx) / s + geo.tx * TPX, (sy - geo.my) / s + geo.ty * TPX
end
-- a game position -> crop px, if this floor is lined up
local function game_to_crop(x, y)
    local a, s = cal.at[key], cal.s[group(key)]
    if a and a.borrowed and not s then s = cal.s.T end
    if not (a and s) then return nil end
    return to_crop(a.ox + s * x, a.oy - s * y)
end

---------------------------------------------------------------- pictures
local function rect()
    local o = images.new({color = {alpha = 255, red = 0, green = 0, blue = 0}, draggable = false})
    return o
end
local function pic(path)
    local o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false}, draggable = false})
    if path then o:path(path) end
    return o
end
local function txt(fs, bold)
    return texts.new('', {pos = {x = 0, y = 0}, text = {font = 'Arial', size = fs, stroke = {width = 1, alpha = 200}},
        flags = {draggable = false, bold = bold or false}, bg = {visible = false}})
end

local function destroy()
    if not ui then return end
    for _, list in pairs(ui) do
        if type(list) == 'table' then
            for _, o in pairs(list) do if type(o) == 'table' and o.destroy then o:destroy() end end
        end
    end
    ui = nil
end

local function build()
    destroy()
    ui = {frame = {}, tiles = {}, glows = {}, rings = {}, arr = {}, dots = {}, labels = {}, btn = {}, misc = {}}
    ui.frame.bg = rect()
    for i = 1, 4 do ui.frame['b' .. i] = rect() end
    ui.frame.mapbg = rect()
    for r = 0, GRID - 1 do for c = 0, GRID - 1 do ui.tiles[r * GRID + c] = pic() end end
    ui.misc.title = txt(10, true)
    ui.misc.hint = txt(8)
    ui.misc.credit = txt(7)
end

local BTN = {{'prev', '[<]'}, {'next', '[>]'}, {'set', '[Set my spot]'}, {'mark', '[+ Teleport]'}}
local TOP = {{'zout', '[-]'}, {'zin', '[+]'}, {'close', '[x]'}}   -- right end of the title row

-- a text's width on screen: the real one once Windower has drawn it, a guess before that
local function width(o, chars, fs)
    local w = o:extents()
    if type(w) == 'number' and w > 0 then return w end
    return chars * fs * 0.78
end

-- view: which tiles show (zoomed in, it follows you unless you moved it by hand)
local function place_view()
    local n = zoom_n()
    if n >= GRID then geo.tx, geo.ty = 0, 0
    else
        local cx, cy = view.cx, view.cy
        geo.tx = math.max(0, math.min(GRID - n, math.floor(cx / TPX - n / 2 + 0.5)))
        geo.ty = math.max(0, math.min(GRID - n, math.floor(cy / TPX - n / 2 + 0.5)))
    end
    geo.n = n
    local ts = geo.ms / n
    local img = DATA[key].img
    for r = 0, GRID - 1 do
        for c = 0, GRID - 1 do
            local o = ui.tiles[r * GRID + c]
            local rr, cc = r - geo.ty, c - geo.tx
            if rr >= 0 and cc >= 0 and rr < n and cc < n then
                o:path(DIR .. img .. '/' .. r .. '_' .. c .. '.png')
                o:pos(math.floor(geo.mx + cc * ts + 0.5), math.floor(geo.my + rr * ts + 0.5))
                o:size(math.ceil(ts), math.ceil(ts))
                o:show()
            else
                o:hide()
            end
        end
    end
end

function M.layout(again)
    if not is_open then return end
    if not again then M.remeasure = 2 end
    if not ui then build() end
    local T = ctx.theme()
    local ms = size()
    local fs = math.max(8, math.floor(ms / 32 + 0.5))
    local pad = math.max(4, math.floor(fs * 0.6))
    local sw = windower.get_windower_settings()
    local dd = d()
    local w = ms + pad * 2
    local th = math.floor(fs * 1.9)
    local h = th + ms + math.floor(fs * 1.7) * 3 + pad
    local x, y = tonumber(dd.x) or -1, tonumber(dd.y) or -1
    if x < 0 or y < 0 then x, y = math.floor(sw.ui_x_res / 2 - w / 2), math.floor(sw.ui_y_res / 2 - h / 2) end
    x = math.max(0, math.min(sw.ui_x_res - 40, x)); y = math.max(0, math.min(sw.ui_y_res - 40, y))
    geo = geo or {}
    geo.x, geo.y, geo.w, geo.h, geo.pad, geo.fs = x, y, w, h, pad, fs
    geo.mx, geo.my, geo.ms = x + pad, y + th, ms

    local bg = T.bg or {16, 18, 24, 200}
    local F = ui.frame
    F.bg:color(bg[1], bg[2], bg[3]); F.bg:alpha(math.max(200, bg[4] or 200)); F.bg:pos(x, y); F.bg:size(w, h); F.bg:show()
    local bd = T.border or {150, 160, 180, 255, 2}
    local bw = bd[5] or 2
    local sides = {{x, y, w, bw}, {x, y + h - bw, w, bw}, {x, y, bw, h}, {x + w - bw, y, bw, h}}
    for i = 1, 4 do
        local b, s = F['b' .. i], sides[i]
        b:color(bd[1], bd[2], bd[3]); b:alpha(bd[4] or 255); b:pos(s[1], s[2]); b:size(s[3], s[4]); b:show()
    end
    F.mapbg:color(40, 34, 24); F.mapbg:alpha(255); F.mapbg:pos(geo.mx, geo.my); F.mapbg:size(ms, ms); F.mapbg:show()

    local info = DATA[key]
    local title = ui.misc.title
    title:size(fs + 1)
    local line = info.zone .. ': ' .. info.name
    title:text(line)
    local ty = y + math.floor(pad * 0.6)
    title:pos(x + pad, ty); title:show()
    geo.btn = {}
    local function button(id, label, bx, by, right)
        local o = ui.btn[id]
        if not o then o = txt(fs, true); ui.btn[id] = o end
        o:size(fs)
        local on = (id == 'set' and setting) or (id == 'mark' and marking)
        o:color(on and 255 or 230, on and 210 or 230, on and 90 or 230)
        if id == 'set' then ui.setbtn = o end
        o:text(label)
        local bw2 = math.floor(width(o, #label, fs) + 0.5)
        if right then bx = bx - bw2 end
        o:pos(bx, by); o:show()
        geo.btn[#geo.btn + 1] = {id = id, x = bx - 2, y = by - 2, w = bw2 + 4, h = math.floor(fs * 1.6) + 4}
        return bx + bw2 + math.floor(fs * 0.6)
    end
    -- [-] [+] [x] at the right of the title row
    local rx = x + w - pad
    for i = #TOP, 1, -1 do
        local b = TOP[i]
        rx = button(b[1], b[2], rx, ty, true)
        rx = geo.btn[#geo.btn].x + 2 - math.floor(fs * 0.6)
    end

    place_view()

    -- buttons
    local by = geo.my + ms + math.floor(pad * 0.5)
    local bx = x + pad
    for _, b in ipairs(BTN) do bx = button(b[1], b[2], bx, by) end
    local hint = ui.misc.hint
    hint:size(math.max(7, fs - 2))
    hint:pos(x + pad, by + math.floor(fs * 1.7))
    hint:show()
    local cr = ui.misc.credit
    cr:size(math.max(7, fs - 3)); cr:color(200, 190, 160); cr:text('map: Remapster / BG Wiki')
    cr:pos(x + pad, by + math.floor(fs * 3.2)); cr:show()
    M.hint()
end

function M.hint()
    if not ui then return end
    local h
    if demo then
        h = 'Demo: made-up party. Scroll over the map to zoom.'
    elseif setting then
        h = pending and 'Now walk 20+ yalms away, and click where you are.' or 'Click the spot on the map where you are standing.'
    elseif marking then
        h = 'Click the map to add a teleport there (click one of yours again to remove it).'
    elseif not demo and not (cal.at[key] and cal.s[group(key)]) then
        h = pending and 'Walk 20+ yalms away, click Set my spot, click where you are.'
            or 'Not lined up: click Set my spot, then where you stand.'
    elseif (tonumber(d().zoom) or 1) == 1 then
        h = #DATA[key].arr > 0 and 'Gold = teleport, grey = where you arrived (used). Scroll to zoom.' or 'Gold = teleport. Scroll over the map to zoom.'
    else
        h = 'Scroll = zoom, hold right button = move around.'
    end
    ui.misc.hint:text(h)
end

---------------------------------------------------------------- marks (teleports, you, party)
local function pool(list, i, make)
    local o = list[i]
    if not o then o = make(); list[i] = o end
    return o
end

local function shown(cx, cy)
    return cx >= geo.tx * TPX and cy >= geo.ty * TPX and cx <= (geo.tx + geo.n) * TPX and cy <= (geo.ty + geo.n) * TPX
end

local function demo_party()
    local t = os.clock()
    return {
        {name = 'Adventurer', cx = 205 + math.sin(t * 0.7) * 18, cy = 300 - (t * 9) % 60, me = true},
        {name = 'Arcturus', cx = 190, cy = 318},
        {name = 'Beryl', cx = 222, cy = 330},
        {name = 'Corvina', cx = 176, cy = 262},
    }
end

function M.draw_marks(now)
    if not (is_open and ui and geo) then return end
    -- this floor isn't lined up yet: Set my spot pulses gold until it is
    if ui.setbtn and not setting then
        if not demo and not (cal.at[key] and cal.s[group(key)]) then
            local p = 0.5 + 0.5 * math.sin(now * 4)
            ui.setbtn:color(255, 190 + math.floor(50 * p), 60 + math.floor(120 * (1 - p)))
        else
            ui.setbtn:color(230, 230, 230)
        end
    end
    local info = DATA[key]
    local scale = geo.ms / (geo.n * TPX)
    local pulse = 0.5 + 0.5 * math.sin(now * 5)
    -- teleports: the map's own, plus any you added
    local list = {}
    for _, p in ipairs(info.tp) do list[#list + 1] = {p[1], p[2]} end
    for _, p in ipairs(cal.pads[key] or {}) do list[#list + 1] = {p[1], p[2], mine = true} end
    local ri = 0
    for _, p in ipairs(list) do
        local cx, cy = to_crop(p[1], p[2])
        if shown(cx, cy) then
            ri = ri + 1
            local sx, sy = crop_to_screen(cx, cy)
            local g = pool(ui.glows, ri, function() return pic(DIR .. 'glow.png') end)
            local gr = math.max(14, 11 * scale) * (1 + 0.25 * pulse)
            g:pos(math.floor(sx - gr), math.floor(sy - gr)); g:size(math.floor(gr * 2), math.floor(gr * 2))
            g:color(255, 200, 60); g:alpha(90 + math.floor(110 * pulse)); g:show()
            local o = pool(ui.rings, ri, function() return pic(DIR .. 'ring.png') end)
            local r = math.max(10, 8 * scale) * (1 + 0.3 * pulse)
            o:pos(math.floor(sx - r), math.floor(sy - r)); o:size(math.floor(r * 2), math.floor(r * 2))
            o:color(255, 205 + math.floor(40 * pulse), 60); o:alpha(200 + math.floor(55 * pulse)); o:show()
        end
    end
    for i = ri + 1, #ui.rings do ui.rings[i]:hide(); ui.glows[i]:hide() end
    local ai = 0
    for _, p in ipairs(info.arr) do
        local cx, cy = to_crop(p[1], p[2])
        if shown(cx, cy) then
            ai = ai + 1
            local o = pool(ui.arr, ai, function() return pic(DIR .. 'ring.png') end)
            local r = math.max(6, 4 * scale)
            local sx, sy = crop_to_screen(cx, cy)
            o:pos(math.floor(sx - r), math.floor(sy - r)); o:size(math.floor(r * 2), math.floor(r * 2))
            o:color(150, 160, 175); o:alpha(200); o:show()
        end
    end
    for i = ai + 1, #ui.arr do ui.arr[i]:hide() end

    -- you and your party
    local people = {}
    if demo then people = demo_party()
    else
        local party = windower.ffxi.get_party() or {}
        for _, slot in ipairs({'p0', 'p1', 'p2', 'p3', 'p4', 'p5'}) do
            local m = party[slot]
            if m and m.mob and m.mob.x then
                local cx, cy = game_to_crop(m.mob.x, m.mob.y)
                if cx then people[#people + 1] = {name = m.name, cx = cx, cy = cy, me = slot == 'p0'} end
            end
        end
    end
    -- zoomed in and not moved by hand: keep you in view
    local me
    for _, p in ipairs(people) do if p.me then me = p end end
    if me and geo.n < GRID and not view.manual then
        local ox, oy = geo.tx, geo.ty
        view.cx, view.cy = me.cx, me.cy
        local n = geo.n
        local tx = math.max(0, math.min(GRID - n, math.floor(me.cx / TPX - n / 2 + 0.5)))
        local ty = math.max(0, math.min(GRID - n, math.floor(me.cy / TPX - n / 2 + 0.5)))
        if tx ~= ox or ty ~= oy then place_view() end
    end
    local di = 0
    local fsl = math.max(7, geo.fs - 2)
    for _, p in ipairs(people) do
        if shown(p.cx, p.cy) then
            di = di + 1
            local o = pool(ui.dots, di, function() return pic(DIR .. 'dot.png') end)
            local r = p.me and math.max(6, geo.fs * 0.6) or math.max(5, geo.fs * 0.45)
            local sx, sy = crop_to_screen(p.cx, p.cy)
            o:pos(math.floor(sx - r), math.floor(sy - r)); o:size(math.floor(r * 2), math.floor(r * 2))
            if p.me then o:color(255, 255, 255) else o:color(90, 170, 255) end
            o:show()
            local l = pool(ui.labels, di, function() return txt(fsl, true) end)
            l:size(fsl); l:text(p.name or ''); l:pos(math.floor(sx + r + 1), math.floor(sy - r - 2))
            if p.me then l:color(255, 255, 255) else l:color(190, 225, 255) end
            l:show()
        end
    end
    for i = di + 1, #ui.dots do ui.dots[i]:hide(); ui.labels[i]:hide() end
end

---------------------------------------------------------------- open / close / floors
local function pick_key()
    local z = zone_name() or 'Temenos'
    local k = (not manual_key) and auto_key() or nil
    if k then return k end
    if manual_key and DATA[manual_key] and DATA[manual_key].zone == z then return manual_key end
    local dd = d()
    local last = z == 'Apollyon' and dd.last_a or dd.last_t
    if last and DATA[last] and DATA[last].zone == z then return last end
    return DATA.order[z][1]
end

local function tell_unknown()
    local fname = ctx.floor_name()
    if demo or not fname or fname == '' or auto_key() or told[fname] then return end
    told[fname] = true
    ctx.msg(('Map: the game calls this floor "%s", which the map does not know yet. Pick it with [<] [>] and it will be remembered.'):format(fname))
end

function M.open(dm)
    demo = dm or false
    is_open = true
    if demo then manual_key = nil end
    key = pick_key()
    view.manual = false
    M.layout()
    M.draw_marks(os.clock())
    tell_unknown()
end

function M.close()
    is_open, setting, marking, pending, drag, pan = false, false, false, nil, nil, nil
    demo = false
    destroy()
    geo = nil
end

function M.toggle(dm)
    if is_open and (demo == (dm or false)) then M.close() else M.open(dm) end
end

function M.is_open() return is_open end

-- the floor you're on (map key, e.g. 'TN2' or 'TENT'), from the game's floor name or where you stand
function M.where() return auto_key() end

local function step(dir)
    local z = DATA[key].zone
    local order = DATA.order[z]
    local at = 1
    for i, k in ipairs(order) do if k == key then at = i end end
    key = order[(at - 1 + dir) % #order + 1]
    manual_key = key
    local dd = d()
    if z == 'Apollyon' then dd.last_a = key else dd.last_t = key end
    ctx.save()
    -- standing on a floor the map didn't recognise: remember this choice for it
    local fname = ctx.floor_name()
    if not demo and fname and fname ~= '' and zone_name() == z and (cal.learn[fname] or not key_from_name(fname, z)) then
        change(function(c) c.learn[fname] = key end)
    end
    view.manual = false
    M.layout(); M.draw_marks(os.clock())
end

---------------------------------------------------------------- lining up by itself
-- Each tower floor has one teleport pad (where you leave) and one arrival marker (where you
-- appear). So when you teleport, where you stood just before is the old floor's pad, and where
-- you land is the new floor's arrival marker. Two such points on a floor give its scale and
-- position; once a kind of floor has its scale, one point is enough. Only one window does this
-- (your //ls main, or the first of your characters by name), so they don't all write at once.
local AUTO = {last = nil, arrive = nil, pts = {}}

local function add_point(k, mx, my, gx, gy)
    if demo or not k or not DATA[k] or not ctx.writer() then return end
    local g = group(k)
    local list = AUTO.pts[k] or {}
    AUTO.pts[k] = list
    for _, p in ipairs(list) do if math.abs(p.gx - gx) < 3 and math.abs(p.gy - gy) < 3 then return end end
    list[#list + 1] = {mx = mx, my = my, gx = gx, gy = gy}
    local s = cal.s[g]
    local measured = false
    -- two points on one floor: its scale (map pixels per yalm), if it makes sense
    if #list >= 2 then
        local a, b = list[1], list[#list]
        local dg = math.sqrt((a.gx - b.gx) ^ 2 + (a.gy - b.gy) ^ 2)
        local dp = math.sqrt((a.mx - b.mx) ^ 2 + (a.my - b.my) ^ 2)
        if dg > 15 and dp / dg > 0.2 and dp / dg < 8 and (not s or cal.borrowed and cal.borrowed[g]) then
            s, measured = dp / dg, true
        end
    end
    -- no scale for this kind yet: borrow the towers' (the maps are drawn alike) for Central and the entrance
    local borrowed = false
    if not s and (g == 'TC' or g == 'TENT') and cal.s.T then s, borrowed = cal.s.T, true end
    if not s then return end
    if cal.at[k] and cal.s[g] and not cal.at[k].auto then return end   -- you lined it up yourself: keep yours
    local ox, oy = 0, 0
    for _, p in ipairs(list) do ox = ox + (p.mx - s * p.gx); oy = oy + (p.my + s * p.gy) end
    ox, oy = ox / #list, oy / #list
    change(function(c)
        if measured or (not c.s[g] and not borrowed) then
            c.s[g] = s
            if c.borrowed then c.borrowed[g] = nil end
        end
        c.at[k] = {ox = ox, oy = oy, auto = true, borrowed = borrowed or nil}
    end)
    AUTO.told = AUTO.told or {}
    if not AUTO.told[k] then
        AUTO.told[k] = true
        if borrowed then ctx.msg(DATA[k].name .. ' lined up by itself (scale borrowed from the towers - Set my spot if it looks off).')
        else ctx.msg(DATA[k].name .. ' lined up by itself.') end
    end
    if is_open then M.layout(); M.draw_marks(os.clock()) end
end

local function watch(now)
    if demo then return end
    local me = windower.ffxi.get_mob_by_target('me')
    local zone = zone_name()
    if not zone then AUTO.last, AUTO.arrive = nil, nil; return end
    if not me then return end                -- loading after a teleport: keep where you were
    local k = auto_key()
    local last = AUTO.last
    if last and last.zone == zone and now - last.t < 10 then
        local jump = math.sqrt((me.x - last.x) ^ 2 + (me.y - last.y) ^ 2)
        if jump > 25 then
            -- teleported: where you stood is the old floor's pad
            local info = last.key and DATA[last.key]
            local tp = info and (#info.tp > 0 and info.tp or cal.pads[last.key]) or {}
            if #tp == 1 then add_point(last.key, tp[1][1], tp[1][2], last.x, last.y) end
            AUTO.arrive = {x = me.x, y = me.y, t = now, from = last.key}
        end
    end
    -- and where you landed is the new floor's arrival marker, once the game says which floor this is
    local ar = AUTO.arrive
    if ar then
        if now - ar.t > 180 then AUTO.arrive = nil
        elseif k and k ~= ar.from then
            -- going up you land on the new floor's arrival spot (the teleport you can't use again);
            -- going down we don't know where you land, so that one isn't used
            local info = DATA[k]
            local nf = tonumber(k:match('(%d)$'))
            local of = ar.from and tonumber(ar.from:match('(%d)$'))
            local down = nf and of and ar.from:sub(1, 2) == k:sub(1, 2) and nf < of
            if #info.arr == 1 and not down then add_point(k, info.arr[1][1], info.arr[1][2], ar.x, ar.y) end
            AUTO.arrive = nil
        end
    end
    AUTO.last = {x = me.x, y = me.y, t = now, zone = zone, key = k}
end

---------------------------------------------------------------- the mini map (left of LimbusScout's full grid)
-- A zoomed-in view of your floor: 3x3 of the map's 6x6 pieces around you (or around the
-- teleport if the floor isn't lined up yet), the teleports, you and your party.
local MINI = {on = false, tiles = {}, rings = {}, dots = {}, key = nil}
local MINI_N = 3

function M.mini(x, y, size, gen)
    -- the bar made new pieces (drawn after, so on top of ours): make ours again so they're on top
    if gen and gen ~= MINI.gen then
        MINI.gen = gen
        for _, list in ipairs({MINI.tiles, MINI.rings, MINI.dots}) do
            for k, o in pairs(list) do o:destroy(); list[k] = nil end
        end
        if MINI.back then MINI.back:destroy(); MINI.back = nil end
        if MINI.label then MINI.label:destroy(); MINI.label = nil end
    end
    MINI.on, MINI.x, MINI.y, MINI.s = true, math.floor(x), math.floor(y), math.floor(size)
    MINI.key, MINI.tx = nil, nil                          -- place everything again on the next frame
end

function M.mini_off()
    if not MINI.on then return end
    MINI.on = false
    for _, list in ipairs({MINI.tiles, MINI.rings, MINI.dots}) do for _, o in pairs(list) do o:hide() end end
    if MINI.label then MINI.label:hide() end
    if MINI.back then MINI.back:hide() end
end

local function mini_key()
    local z = zone_name() or 'Temenos'
    if demo or (ctx.demo and ctx.demo()) then return 'TN2' end
    return auto_key() or (DATA.order[z] and pick_key())
end

local function draw_mini(now)
    if not MINI.on then return end
    local k = mini_key()
    if not k or not DATA[k] then return M.mini_off() end
    local info = DATA[k]
    local old = key; key = k                              -- the helpers below work on 'key'
    local n, S = MINI_N, MINI.s
    -- the people on this floor
    local people = {}
    local dm = demo or (ctx.demo and ctx.demo())
    if dm then people = demo_party()
    else
        local party = windower.ffxi.get_party() or {}
        for _, slot in ipairs({'p0', 'p1', 'p2', 'p3', 'p4', 'p5'}) do
            local m = party[slot]
            if m and m.mob and m.mob.x then
                local cx, cy = game_to_crop(m.mob.x, m.mob.y)
                if cx then people[#people + 1] = {name = m.name, cx = cx, cy = cy, me = slot == 'p0'} end
            end
        end
    end
    local me
    for _, p in ipairs(people) do if p.me then me = p end end
    local fx, fy
    if me then fx, fy = me.cx, me.cy
    elseif info.tp[1] then fx, fy = to_crop(info.tp[1][1], info.tp[1][2])
    else fx, fy = GRID * TPX / 2, GRID * TPX / 2 end
    local tx = math.max(0, math.min(GRID - n, math.floor(fx / TPX - n / 2 + 0.5)))
    local ty = math.max(0, math.min(GRID - n, math.floor(fy / TPX - n / 2 + 0.5)))
    local ts = S / n
    if not MINI.back then
        MINI.back = images.new({color = {alpha = 255, red = 40, green = 34, blue = 24}, draggable = false})
    end
    MINI.back:pos(MINI.x, MINI.y); MINI.back:size(S, S); MINI.back:show()
    if MINI.key ~= k or MINI.tx ~= tx or MINI.ty ~= ty then
        MINI.key, MINI.tx, MINI.ty = k, tx, ty
        local i = 0
        for r = ty, ty + n - 1 do
            for c = tx, tx + n - 1 do
                i = i + 1
                local o = MINI.tiles[i]
                if not o then o = pic(); MINI.tiles[i] = o end
                o:path(DIR .. info.img .. '/' .. r .. '_' .. c .. '.png')
                o:pos(math.floor(MINI.x + (c - tx) * ts + 0.5), math.floor(MINI.y + (r - ty) * ts + 0.5))
                o:size(math.ceil(ts), math.ceil(ts)); o:show()
            end
        end
    end
    local sc = S / (n * TPX)                               -- screen pixels per map piece pixel
    local function at(cx, cy)
        if cx < tx * TPX or cy < ty * TPX or cx > (tx + n) * TPX or cy > (ty + n) * TPX then return nil end
        return MINI.x + (cx - tx * TPX) * sc, MINI.y + (cy - ty * TPX) * sc
    end
    local pulse = 0.5 + 0.5 * math.sin(now * 5)
    local list = {}
    for _, p in ipairs(info.tp) do list[#list + 1] = p end
    for _, p in ipairs(cal.pads[k] or {}) do list[#list + 1] = p end
    local ri = 0
    for _, p in ipairs(list) do
        local sx, sy = at(to_crop(p[1], p[2]))
        if sx then
            ri = ri + 1
            local o = MINI.rings[ri]
            if not o then o = pic(DIR .. 'ring.png'); MINI.rings[ri] = o end
            local r = math.max(6, S / 22) * (1 + 0.3 * pulse)
            o:pos(math.floor(sx - r), math.floor(sy - r)); o:size(math.floor(r * 2), math.floor(r * 2))
            o:color(255, 205 + math.floor(40 * pulse), 60); o:alpha(200 + math.floor(55 * pulse)); o:show()
        end
    end
    for i = ri + 1, #MINI.rings do MINI.rings[i]:hide() end
    local di = 0
    for _, p in ipairs(people) do
        local sx, sy = at(p.cx, p.cy)
        if sx then
            di = di + 1
            local o = MINI.dots[di]
            if not o then o = pic(DIR .. 'dot.png'); MINI.dots[di] = o end
            local r = p.me and math.max(4, S / 28) or math.max(3, S / 36)
            o:pos(math.floor(sx - r), math.floor(sy - r)); o:size(math.floor(r * 2), math.floor(r * 2))
            if p.me then o:color(255, 255, 255) else o:color(90, 170, 255) end
            o:show()
        end
    end
    for i = di + 1, #MINI.dots do MINI.dots[i]:hide() end
    -- the floor's name along the bottom
    if not MINI.label then
        MINI.label = texts.new('', {pos = {x = 0, y = 0}, text = {font = 'Arial', size = 8, stroke = {width = 1, alpha = 220}},
            flags = {draggable = false, bold = true}, bg = {visible = false}})
    end
    local lf = math.max(7, math.floor(S / 20))
    MINI.label:size(lf)
    MINI.label:text(info.name .. ((not me and not dm) and ' (not lined up)' or ''))
    MINI.label:pos(MINI.x + 3, MINI.y + S - math.floor(lf * 1.7))
    MINI.label:show()
    key = old
end

local last_fname
function M.tick(now)
    watch(now)
    draw_mini(now)
    if not is_open then return end
    local fname = ctx.floor_name()
    if fname ~= last_fname then
        last_fname = fname
        manual_key = nil               -- new floor: follow it again
        tell_unknown()
    end
    local k = pick_key()
    if k ~= key then key = k; view.manual = false; M.layout() end
    if M.remeasure then
        M.remeasure = M.remeasure - 1
        if M.remeasure <= 0 then M.remeasure = nil; M.layout(true) end
    end
    M.draw_marks(now)
end

---------------------------------------------------------------- set my spot / add a teleport
local function set_here(sx, sy)
    local me = windower.ffxi.get_mob_by_target('me')
    if not me then return end
    local cx, cy = screen_to_crop(sx, sy)
    local mx, my = from_crop(cx, cy)
    -- clicked on (or right next to) a teleport or arrival marker: use the marker's exact spot,
    -- so standing on a pad and clicking it lines the floor up as closely as the map allows
    local best, bd = nil, 14 * 14
    local scale = geo.ms / (geo.n * TPX)
    for _, list in ipairs({DATA[key].tp, DATA[key].arr, cal.pads[key] or {}}) do
        for _, p in ipairs(list) do
            local px, py = crop_to_screen(to_crop(p[1], p[2]))
            local d2 = (px - sx) ^ 2 + (py - sy) ^ 2
            if d2 < bd then best, bd = p, d2 end
        end
    end
    if best then mx, my = best[1], best[2] end
    local g = group(key)
    local s = cal.s[g]
    if s then
        change(function(c) c.at[key] = {ox = mx - s * me.x, oy = my + s * me.y} end)
        setting = false
        ctx.msg(DATA[key].name .. ' lined up.')
    elseif not pending or pending.key ~= key then
        pending = {key = key, mx = mx, my = my, x = me.x, y = me.y}
        ctx.msg('Got it. Now walk 20+ yalms away on this floor, click Set my spot again and click where you are.')
        setting = false
    else
        local dg = math.sqrt((me.x - pending.x) ^ 2 + (me.y - pending.y) ^ 2)
        local dp = math.sqrt((mx - pending.mx) ^ 2 + (my - pending.my) ^ 2)
        if dg < 15 then
            ctx.msg('Too close to the first spot - walk further away and try again.')
        else
            local ns = dp / dg
            change(function(c) c.s[g] = ns; c.at[key] = {ox = mx - ns * me.x, oy = my + ns * me.y} end)
            pending = nil
            ctx.msg(('%s lined up. Floors of the same kind need one click each now.'):format(DATA[key].name))
        end
        setting = false
    end
    M.layout(); M.draw_marks(os.clock())
end

local function mark_here(sx, sy)
    local cx, cy = screen_to_crop(sx, sy)
    local mx, my = from_crop(cx, cy)
    local scale = geo.ms / (geo.n * TPX)
    change(function(c)
        local list = c.pads[key] or {}
        for i, p in ipairs(list) do
            local px, py = to_crop(p[1], p[2])
            if math.abs(px - cx) * scale < 12 and math.abs(py - cy) * scale < 12 then
                table.remove(list, i); c.pads[key] = #list > 0 and list or nil
                return
            end
        end
        list[#list + 1] = {math.floor(mx + 0.5), math.floor(my + 0.5)}
        c.pads[key] = list
    end)
    M.draw_marks(os.clock())
end

local function zoom_by(dz, sx, sy)
    local dd = d()
    local z = math.max(1, math.min(#ZOOM, (tonumber(dd.zoom) or 1) + dz))
    if z == (tonumber(dd.zoom) or 1) then return end
    if sx then view.cx, view.cy = screen_to_crop(sx, sy); view.manual = true
    else view.cx, view.cy = (geo.tx + geo.n / 2) * TPX, (geo.ty + geo.n / 2) * TPX end
    if z == 1 then view.manual = false end
    dd.zoom = z
    ctx.save()
    M.layout(); M.draw_marks(os.clock())
end

---------------------------------------------------------------- mouse
function M.mouse(t, x, y, delta, blocked)
    if not (is_open and geo) then return false end
    if drag then
        if t == 0 then
            local dd = d()
            dd.x, dd.y = x - drag.dx, y - drag.dy
            M.layout(); M.draw_marks(os.clock())
            return true
        elseif t == (drag.up or 2) then drag = nil; ctx.save(); return true end
    end
    if pan then
        if t == 0 then
            local s = geo.ms / (geo.n * TPX)
            view.cx = math.max(0, math.min(GRID * TPX, pan.cx - (x - pan.x) / s))
            view.cy = math.max(0, math.min(GRID * TPX, pan.cy - (y - pan.y) / s))
            view.manual = true
            place_view(); M.draw_marks(os.clock())
            return true
        elseif t == pan.up then pan = nil; return true end
    end
    local inside = x >= geo.x and y >= geo.y and x <= geo.x + geo.w and y <= geo.y + geo.h
    hover_inside = inside
    if t == 1 or t == 4 then M.focused = inside end
    if not inside or blocked then return false end
    local on_map = x >= geo.mx and y >= geo.my and x <= geo.mx + geo.ms and y <= geo.my + geo.ms
    if t == 1 then
        for _, b in ipairs(geo.btn) do
            if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
                if b.id == 'prev' then step(-1)
                elseif b.id == 'next' then step(1)
                elseif b.id == 'zin' then zoom_by(1)
                elseif b.id == 'zout' then zoom_by(-1)
                elseif b.id == 'close' then M.close()
                elseif b.id == 'set' then
                    if demo then ctx.msg('Not in demo mode.') else setting = not setting; marking = false; M.layout() end
                elseif b.id == 'mark' then marking = not marking; setting = false; M.layout() end
                return true
            end
        end
        if on_map and setting then set_here(x, y); return true end
        if on_map and marking then mark_here(x, y); return true end
        if on_map and geo.n < GRID then
            pan = {x = x, y = y, cx = (geo.tx + geo.n / 2) * TPX, cy = (geo.ty + geo.n / 2) * TPX, up = 2}
        else
            drag = {dx = x - geo.x, dy = y - geo.y}
        end
        return true
    elseif t == 2 then return true
    elseif t == 4 then
        -- hold the right button to move around the map (zooms in a step first if it shows all of it)
        if on_map then
            if geo.n >= GRID then zoom_by(2, x, y) end
            pan = {x = x, y = y, cx = (geo.tx + geo.n / 2) * TPX, cy = (geo.ty + geo.n / 2) * TPX, up = 5}
        end
        return true                    -- the game doesn't get right-clicks on the map
    elseif t == 5 then return true
    elseif t == 10 then
        if ctx.ctrl() then
            local dd = d()
            dd.size = math.max(160, math.min(800, size() + (delta > 0 and 20 or -20)))
            ctx.save(); M.layout(); M.draw_marks(os.clock())
            return true
        elseif on_map then
            zoom_by(delta > 0 and 1 or -1, x, y)
            return true
        end
    end
    return false
end

-- Esc closes the map while it has focus (you clicked on it last, or the mouse is over it)
function M.key(dik, down)
    if dik ~= 1 or not is_open then return false end
    if not (M.focused or hover_inside) then return false end
    if down then M.close(); M.focused = false end
    return true
end

-- //ls map here: same as clicking Set my spot
function M.set_mode()
    if not is_open then M.open() end
    if demo then return ctx.msg('Not in demo mode.') end
    setting = true; marking = false
    M.layout()
    ctx.msg('Now click the spot on the map where you are standing.')
end

-- //ls map reset [all]: forget this floor's line-up (or all of them)
function M.forget(all)
    change(function(c)
        if all then c.s, c.at = {}, {} elseif key then c.at[key] = nil end
    end)
    pending = nil
    if is_open then M.layout() end
end

function M.ipc(msg)
    if msg == 'ls|mapcal' then load_cal(); if is_open then M.layout(); M.draw_marks(os.clock()) end; return true end
    return false
end

function M.init(c)
    ctx = c
    DIR = windower.addon_path .. 'images/maps/'
    DATA = dofile(windower.addon_path .. 'lsmapdata.lua')
    local ok, m = pcall(dofile, windower.addon_path .. 'lsmapmask.lua')
    MASK = ok and type(m) == 'table' and m or {}
    load_cal()
end

return M

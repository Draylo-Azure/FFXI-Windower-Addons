-- moving.lua - gates open or shut, lifts going up or down, ships at the dock and gas in the way, as they are in the game right now. Part of MiniMap.
-- libs/_MiniMove1.dll only reads (see its source, minimove.cpp, in the same folder). Without it, or when the game has changed and it can't
-- find them, doors still come from what Windower tells of them, and lifts and ships are left as they were.
-- The ships' pictures are from Remapster (Copyright 2020-2027 Akaden and the Remapster project, Apache License 2.0).
return function(V, q)
local set = q.set
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local IMG = windower.addon_path .. 'img/'
local OPEN, SHUT = 8, 9
-- where ships come and go, the picture, and how many yalms one side of it is
local SHIPS = {[232] = 'a', [236] = 'a', [240] = 'a', [246] = 'a', [250] = 'a', [248] = 'f', [249] = 'f', [50] = 'f', [53] = 'f', [4] = 'm'}
local LONG, NAME = {a = 64, f = 62, m = 48}, {a = 'Airship', f = 'Ferry', m = 'Manaclipper'}
local GAS = {[7] = 'Gas', [215] = 'Dark Miasma', [8] = 'Dark Miasma'}
local BRIDGE = '_6ke'                              -- Port Bastok's drawbridge
local dll, why
local function open()
    if dll == nil then
        package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
        local ok, m = pcall(require, '_MiniMove1')
        dll = ok and type(m) == 'table' and m or false
        if dll then local good, can, _, _, no = pcall(dll.has); if not good or not can then dll, why = false, no end else why = tostring(m):match('[^\n]*') end
    end
    return dll
end
local zone, now_, things, t_look, t_all = nil, 0, {}, 0, 0
local function needed(z)
    if SHIPS[z] or GAS[z] then return true end
    for _, p in ipairs(V.marks or {}) do if p.kind == 'door' or p.kind == 'lift' then return true end end
    return false
end
local function from_windower()                     -- doors only: Windower has their status too
    local l = {}
    for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
        if type(m) == 'table' and m.x and m.spawn_type == 34 and (m.status == OPEN or m.status == SHUT) then l[#l + 1] = {i = m.index, made = 3, status = m.status, x = m.x, y = m.y, h = -(m.z or 0), door = ''} end
    end
    return l
end
local function look()
    now_ = os.clock()
    local z = q.zone_id()
    if z ~= zone then zone, things, t_all = z, {}, now_ + 1.5; t_look = now_ + 1.5 end       -- (the game fills its table first)
    if now_ < t_look or not z or not needed(z) then return end
    if open() then
        t_look = now_ + 0.1
        local all = now_ >= t_all
        if all then t_all = now_ + 1 end
        local ok, l = pcall(dll.look, all)
        things = ok and type(l) == 'table' and l or {}
    else t_look = now_ + 0.5; things = from_windower() end
    for _, p in ipairs(V.marks or {}) do           -- which of them each door and lift on the map is
        if p.kind == 'door' or p.kind == 'lift' then
            local best, bd = nil, 16
            for _, t in ipairs(things) do
                if t.made == (p.kind == 'door' and 3 or 4) and (t.made == 4 or abs(t.h + (p.z or 0)) < 5) then
                    local d = (t.x - p.x) ^ 2 + (t.y - p.y) ^ 2
                    if t.made == 4 then d = d + abs(t.h + (p.z or 0)) * 0.001 end
                    if d < bd then best, bd = t, d end
                end
            end
            p.now = best
        end
    end
end
-- the ships, facing 36 ways, are in ships.bin: one is written out the first time it's needed
local where, made = nil, {}
local function ship_pic(n)
    if made[n] ~= nil then return made[n] end
    made[n] = false
    local f = io.open(windower.addon_path .. 'ships.bin', 'rb')
    if not f then return false end
    local len = tonumber((f:read(12) or ''):match('^MMSH(%d+)$')) or 0
    if not where then
        where = {}
        local at = 12 + len
        for k, l in (len > 0 and f:read(len) or ''):gmatch('(%w+)=(%d+);') do where[k] = {at, tonumber(l)}; at = at + tonumber(l) end
    end
    local w = where[n]
    if w then
        local dir = windower.addon_path .. 'data/ships/'
        local path = dir .. n .. '_' .. w[2] .. '.png'
        local have = io.open(path, 'rb')
        if have then have:close(); made[n] = path
        else
            for _, d in ipairs({windower.addon_path .. 'data/', dir}) do if not windower.dir_exists(d) then windower.create_dir(d) end end
            f:seek('set', w[1])
            local s, mine = f:read(w[2]), path .. '.' .. (q.who() or 'x') .. '.tmp'
            local o = io.open(mine, 'wb')
            if o then o:write(s); o:close(); if not os.rename(mine, path) then os.remove(mine) end; made[n] = path end
        end
    end
    f:close()
    return made[n]
end
-- part of a ship over the map's edge: cut into squares, turned to the very way it faces, and only the ones on the map shown
local raw, tiles, todo = {}, {}, {}
local function ship_raw(c)
    if raw[c] ~= nil then return raw[c] end
    raw[c] = false
    if not where then ship_pic('a00') end
    local w = where and where['r' .. c]
    local f = w and io.open(windower.addon_path .. 'ships.bin', 'rb')
    if not f then return false end
    f:seek('set', w[1])
    local pal, px, P = f:read(256) or '', f:read(65536) or '', {}
    f:close()
    if #px ~= 65536 then return false end
    for i = 0, 63 do local r, g, b, a = pal:byte(i * 4 + 1, i * 4 + 4); P[i] = string.char(b, g, r, a) end
    raw[c] = {P = P, px = px}
    return raw[c]
end
local function make(job)                           -- one square: n x n of the 256 x 256 picture, from (i, j)
    local R = ship_raw(job.c)
    if not R then return end
    local cs, sn, rows, clear = math.cos(job.ang), math.sin(job.ang), {}, true
    local byte, none = string.byte, '\0\0\0\0'
    for y = 0, job.n - 1 do
        local row, dy = {}, job.j * job.n + y - 127.5
        for x = 0, job.n - 1 do
            local dx = job.i * job.n + x - 127.5
            local sx, sy = floor(dx * cs + dy * sn + 128), floor(dy * cs - dx * sn + 128)
            local p = sx >= 0 and sx < 256 and sy >= 0 and sy < 256 and R.P[byte(R.px, sy * 256 + sx + 1)] or none
            if clear and byte(p, 4) > 8 then clear = false end
            row[x + 1] = p
        end
        rows[job.n - y] = table.concat(row)            -- (bottom one first)
    end
    if clear then return 0 end                     -- nothing of it there
    for _, d in ipairs({'data/', 'data/ships/'}) do local p = windower.addon_path .. d; if not windower.dir_exists(p) then windower.create_dir(p) end end
    local path = windower.addon_path .. 'data/ships/' .. job.key .. '.tmp'
    local mine = path .. '.' .. (q.who() or 'x')
    local o = io.open(mine, 'wb')
    if not o then return end
    o:write(q.DAT.bmp(job.n, rows)); o:close()
    if not os.rename(mine, path) then os.remove(mine) end
    return path
end
local function square(c, deg, n, i, j)             -- its picture; 0: nothing there; nil: still being made
    local key = ('p%s%03d_%d_%d_%d'):format(c, deg, n, i, j)
    if tiles[key] == nil then
        local f = io.open(windower.addon_path .. 'data/ships/' .. key .. '.tmp', 'rb')
        if f then f:close(); tiles[key] = windower.addon_path .. 'data/ships/' .. key .. '.tmp'
        else tiles[key] = false; todo[#todo + 1] = {c = c, ang = math.rad(deg), n = n, i = i, j = j, key = key} end
    end
    return tiles[key] or nil
end
windower.register_event('prerender', function()    -- two a frame, so nothing has to wait
    for _ = 1, 2 do local job = table.remove(todo, 1); if not job then break end; tiles[job.key] = make(job) or 0 end
end)
local function part(pic, c, turn, x, y, s, geo)    -- the ship, s pixels long, with its middle at x, y
    local deg = floor(math.deg(turn) / 4 + 0.5) * 4 % 360
    local function inside(a, b, e, f)
        return a >= geo.mx and b >= geo.my and e <= geo.mx + geo.ms and f <= geo.my + geo.ms and q.on_shape(a, b) and q.on_shape(e, b) and q.on_shape(a, f) and q.on_shape(e, f)
    end
    local shown = false
    local function put(n, i, j)
        local z = s * n / 256
        local a, b = floor(x - s / 2 + i * z + 0.5), floor(y - s / 2 + j * z + 0.5)
        local e, f = floor(x - s / 2 + (i + 1) * z + 0.5), floor(y - s / 2 + (j + 1) * z + 0.5)
        if e < geo.mx or a > geo.mx + geo.ms or f < geo.my or b > geo.my + geo.ms then return end
        if inside(a, b, e, f) then
            local p = square(c, deg, n, i, j)
            if p and p ~= 0 then pic('ship', p, (a + e) / 2, (b + f) / 2, e - a, nil, 255, f - b); shown = true end
        elseif n > 8 and z > 6 then for dj = 0, 1 do for di = 0, 1 do put(n / 2, i * 2 + di, j * 2 + dj) end end end
    end
    for j = 0, 7 do for i = 0, 7 do put(32, i, j) end end
    return shown
end
local function lift_way(t)                         -- 1 up, -1 down, nil: it stands still
    local to = t.status == 10 and t.a or t.status == 11 and t.b
    local far = to and to - t.h
    return far and abs(far) > 0.05 and (far > 0 and 1 or -1) or nil
end
function V.moving_mark(p, x, y, s, pic)            -- true: drawn here, as it is now
    local t = set.moves and not V.peek and p.now
    if not t then return false end
    if t.made == 3 and (t.status == OPEN or t.status == SHUT) then
        pic('poi', IMG .. (t.status == OPEN and 'm_door_open.png' or 'm_door_shut.png'), x, y, floor(s * 1.3 + 0.5)); return true
    elseif t.made == 4 then
        local w = lift_way(t)
        pic('poi', IMG .. (w == 1 and 'm_lift_up.png' or w == -1 and 'm_lift_down.png' or 'm_lift.png'), x, y, floor(s * 1.25 + 0.5)); return true
    end
    return false
end
function V.moving_tip(p)
    if not set.moves or V.peek or p.kind ~= 'door' and p.kind ~= 'lift' then return '' end
    local t, me = p.now, q.me()
    if not t then return p.kind == 'lift' and dll == false and '' or '\nToo far away to tell' end
    if t.made == 3 then return t.status == OPEN and '\nOpen' or t.status == SHUT and '\nShut' or '' end
    local w, off = lift_way(t), me and t.h + (me.z or 0) or 0
    return (w == 1 and '\nGoing up' or w == -1 and '\nGoing down' or '\nStanding still') .. (abs(off) < 2.5 and ', at your height' or off > 0 and ', above you' or ', below you')
end
function V.draw_moving(pic, hit, k)
    if not set.moves or V.peek or not V.rec or q.demo() then return end
    look()
    local geo = q.geo()
    local u = geo.ms / (V.n * V.U)                 -- screen pixels for one of the map's own
    local yalm = u * V.rec[3] / 5                  -- and for a yalm
    for _, t in ipairs(things) do
        local kind = t.made == 5 and SHIPS[zone]
        local gas = t.made == 3 and GAS[zone] and t.status == SHUT
        if gas then for _, p in ipairs(V.marks or {}) do if p.now == t then gas = false end end end
        local bridge = t.made == 3 and t.door == BRIDGE and zone == 236 and (t.status == OPEN or t.status == SHUT)
        if kind then                               -- as large as it really is: whole, or the part of it that's on the map
            local x, y = q.screen(q.to_px(V.rec, t.x, t.y))
            local s, turn = LONG[kind] * yalm, (t.turn or 0) + math.pi / 2
            V.who = 'mv' .. t.i
            local room = 2 * min(x - geo.mx, geo.mx + geo.ms - x, y - geo.my, geo.my + geo.ms - y)
            local whole = q.on_shape(x, y) and room >= s
            if whole and not q.big() then
                local h = s * 0.36
                for _, e in ipairs({{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}) do if not q.on_shape(x + e[1] * h, y + e[2] * h) then whole = false end end
            end
            if whole or s < 24 and q.on_shape(x, y) then
                local art = ship_pic(('%s%02d'):format(kind, floor(math.deg(turn) / 10 + 0.5) % 36))
                if art then pic('goal', art, x, y, floor(max(s, 16 * k) + 0.5)); hit(x, y, NAME[kind]) end
            elseif part(pic, kind, turn, x, y, s, geo) then
                hit(max(geo.mx + 8, min(geo.mx + geo.ms - 8, x)), max(geo.my + 8, min(geo.my + geo.ms - 8, y)), NAME[kind])
            end
        elseif gas or bridge then
            local x, y, on = q.screen(q.to_px(V.rec, t.x, t.y))
            if on and q.on_shape(x, y) then
                V.who = 'mv' .. t.i
                if gas then
                    pic('goal', IMG .. 'glow.png', x, y, floor(max(20 * k, 14 * yalm)), {170, 90, 220}, 210)
                    hit(x, y, GAS[zone] .. ': in the way now')
                else
                    pic('poi', IMG .. (t.status == OPEN and 'm_door_open.png' or 'm_door_shut.png'), x, y, floor(17 * k))
                    hit(x, y, t.status == OPEN and 'Drawbridge\nDown: you can cross' or 'Drawbridge\nUp')
                end
            end
        end
    end
    V.who = nil
end
function V.moving_say()                            -- //mmp gates: what it sees, to check
    open(); look(); t_look, t_all = 0, 0; look()
    local n = {0, 0, 0, 0, 0}
    for _, t in ipairs(things) do n[t.made] = n[t.made] + 1 end
    q.chat(('Near you: %d doors, %d lifts, %d ships.'):format(n[3], n[4], n[5]))
    if dll then
        local r = {pcall(dll.has)}                 -- (true from pcall, then: the table, lifts, ships)
        q.chat(('The game can be read: yes. Lifts: %s. Ships: %s.'):format(r[3] and 'yes' or 'no', r[4] and 'yes' or 'no'))
    else q.chat('Lifts and ships can\'t be read: ' .. tostring(why) .. '. Doors still can.') end
    table.sort(things, function(a, b) local m = q.me(); return m and (a.x - m.x) ^ 2 + (a.y - m.y) ^ 2 < (b.x - m.x) ^ 2 + (b.y - m.y) ^ 2 end)
    for i = 1, min(5, #things) do local t = things[i]; q.chat(('%s %s: status %d at %.0f, %.0f, height %.1f%s'):format(({nil, nil, 'Door', 'Lift', 'Ship'})[t.made], t.door, t.status, t.x, t.y, t.h, t.a and (' (between %.1f and %.1f)'):format(t.a, t.b) or '')) end
end
end

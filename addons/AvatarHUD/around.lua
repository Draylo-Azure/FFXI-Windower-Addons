--[[
    around - the line round another addon's window, for AvatarHUD's row of icons. Copyright (c) 2026, Draylo.
    Windower doesn't tell an addon where the others' windows are, so this reads the settings MiniMap and EquipViewerPlus save for this
    character (it only reads them). For anything else there's a frame you draw yourself.
]]
local A = {COLS = {grid = 4, wide = 8, row = 16, column = 1}}
local max, min, floor, abs, pi = math.max, math.min, math.floor, math.abs, math.pi

local function settings(addon, me)                      -- nil: no such addon, or never used with this character
    local fn = loadfile(windower.addon_path .. '../' .. addon .. '/data/' .. me .. '.lua')
    if not fn then return nil end
    setfenv(fn, {})                                     -- only data: nothing in it can run anything
    local ok, t = pcall(fn)
    return ok and type(t) == 'table' and t or nil
end
local function box(x, y, w, h) return {{x, y}, {x + w, y}, {x + w, y + h}, {x, y + h}} end

A.hosts = {}
function A.hosts.map(me, W, H)                          -- MiniMap: the map in its shape, the zone's picture over it, the words under it
    local t = settings('MiniMap', me)
    if not t or not tonumber(t.size) then return nil end
    if A.shapes == nil then
        local fn = loadfile(windower.addon_path .. '../MiniMap/shapes.lua')
        local ok, m = false, nil
        if fn then ok, m = pcall(fn) end
        A.shapes = ok and type(m) == 'table' and m or false
    end
    local sh = A.shapes and A.shapes.half and A.shapes.half[t.shape]
    local ms = floor(max(140, min(900, t.size)) * (A.shapes and A.shapes.grow and A.shapes.grow[sh and t.shape or 'square'] or 1) + 0.5)
    local fs = max(7, min(11, floor(ms / 34 + 0.5)))
    local bw, bh, th = min(floor(ms * (sh and 0.9 or 0.94)), 435), 0, floor(fs * 2) + 2
    if t.banner ~= false then bh = floor(bw / 4.35); th = bh + (sh and 5 or 9) end
    if sh then th = th + 4 end
    local ph, w = floor(fs * 2.6) + 4, ms + 8
    local h = th + ms + ph + 4 + (sh and 4 or 0)
    local x, y = tonumber(t.x) or -1, tonumber(t.y) or -1
    if x < 0 or y < 0 then x, y = W - w - 20, 60 end
    x, y = max(0, min(W - 60, x)), max(0, min(H - 30, y))
    if not sh then return box(x, y, w, h) end
    local l, cx, cy = {}, x + w / 2, y + th + ms / 2
    for i = -16, 16 do
        local r = sh(i / 16) * ms / 2 * 1.03            -- (with its border)
        l[#l + 1] = {cx - r, cy + i / 16 * ms / 2}
        l[#l + 1] = {cx + r, cy + i / 16 * ms / 2}
    end
    for _, p in ipairs(box(cx - (bh > 0 and bw or ms * 0.6) / 2, y, bh > 0 and bw or ms * 0.6, th)) do l[#l + 1] = p end
    for _, p in ipairs(box(cx - ms * 0.3, y + th + ms, ms * 0.6, ph)) do l[#l + 1] = p end
    return l
end
function A.hosts.gear(me, W, H)                         -- EquipViewerPlus
    local t = settings('EquipViewerPlus', me)
    local size = t and tonumber(t.size)
    if not size then return nil end
    local border = type(t.border) == 'table' and t.border or {on = true, width = 2}
    local k, cols = size / 32, A.COLS[t.layout] or 4
    local edge = (border.on ~= false and max(1, floor((border.width or 2) * k + 0.5)) or 0) + floor((t.pad or 4) * k + 0.5)
    local gap = floor((t.gap or 2) * k + 0.5)
    local w, h = edge * 2 + cols * (size + gap) - gap, edge * 2 + 16 / cols * (size + gap) - gap
    return box(max(0, min(tonumber(t.x) or 500, W - w)), max(0, min(tonumber(t.y) or 500, H - h)), w, h)
end
function A.hosts.frame(me, W, H, drawn)                 -- the frame you drew: x,y,w,h
    local x, y, w, h = (drawn or ''):match('^(%-?%d+),(%-?%d+),(%d+),(%d+)$')
    return x and box(tonumber(x), tonumber(y), tonumber(w), tonumber(h)) or nil
end

local function hull(p)                                  -- the tightest line round all of them, clockwise
    table.sort(p, function(a, b) return a[1] < b[1] or a[1] == b[1] and a[2] < b[2] end)
    local function cross(o, a, b) return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1]) end
    local l = {}
    local function half(from, to, step)
        local base = #l
        for i = from, to, step do
            while #l >= base + 2 and cross(l[#l - 1], l[#l], p[i]) <= 0.01 do l[#l] = nil end
            l[#l + 1] = p[i]
        end
        l[#l] = nil
    end
    half(1, #p, 1); half(#p, 1, -1)
    return l
end
-- the line the icons' middles stand on, d away from the outline: points 3 pixels apart, as {x, y, angle seen from the middle (0 top, 0.25 right...)}
local function line(p, d)
    p = hull(p)
    local out, n = {}, #p
    for i = 1, n do
        local a, b, c = p[i], p[i % n + 1], p[(i + 1) % n + 1]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local long = math.sqrt(dx * dx + dy * dy)
        local n1 = math.atan2(-dx, dy)                  -- the way out
        local n2 = math.atan2(-(c[1] - b[1]), c[2] - b[2])
        for s = 0, long, 3 do out[#out + 1] = {a[1] + dx * s / long + math.cos(n1) * d, a[2] + dy * s / long + math.sin(n1) * d} end
        local turn = (n2 - n1) % (2 * pi)
        for s = 0, turn * d, 3 do out[#out + 1] = {b[1] + math.cos(n1 + s / d) * d, b[2] + math.sin(n1 + s / d) * d} end
    end
    return out
end
-- n places round it. o = {host, me, frame, W, H, size, u (from one to the next), at (0 to 1: where the middle one is), round (spread out all the way), now}
function A.places(o)
    if o.now > (A.read_at or 0) or A.key ~= o.host .. o.frame .. o.me then          -- (it may have been moved: looks again every 2 seconds)
        A.read_at, A.key = o.now + 2, o.host .. o.frame .. o.me
        A.outline = A.hosts[o.host] and A.hosts[o.host](o.me, o.W, o.H, o.frame) or nil
        A.stamp = ''
        for _, p in ipairs(A.outline or {}) do A.stamp = ('%s%.0f,%.0f;'):format(A.stamp, p[1], p[2]) end
    end
    if not A.outline then return nil end
    local key = table.concat({A.stamp, o.n, o.size, o.u, o.at, tostring(o.round), tostring(o.way), o.W, o.H}, '|')
    if key == A.made then return A.out end
    A.made = key
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, p in ipairs(A.outline) do x0, y0, x1, y1 = min(x0, p[1]), min(y0, p[2]), max(x1, p[1]), max(y1, p[2]) end
    local cx, cy, half = (x0 + x1) / 2, (y0 + y1) / 2, o.size / 2
    local path, run, most
    for lane = 0, 24 do                                 -- too many icons for it: a bit further out
        local l, out = line({unpack(A.outline)}, half + 5 + lane * o.size * 0.35), {}
        local from, hidden = 1, false
        for i, p in ipairs(l) do
            p.ok = p[1] >= half and p[1] <= o.W - half and p[2] >= half and p[2] <= o.H - half
            if not p.ok then hidden, from = true, i end
        end
        path = {}
        local best
        for i = 1, #l do                                -- the longest part that is on the screen
            local p = l[(from - 1 + i - 1) % #l + 1]
            if p.ok then out[#out + 1] = p elseif #out > 0 then if not best or #out > #best then best = out end; out = {} end
        end
        if not best or #out > #best then best = out end
        path, run = best, (#best - 1) * 3
        path.closed = not hidden
        if run >= (o.n - (path.closed and 0 or 1)) * o.u + (o.more or 0) then most = nil; break end
        if not most or run > most.run then most = {path = path, run = run} end
    end
    if most then path, run = most.path, most.run end     -- there isn't room for all anywhere: where there's the most, and smaller
    if #path < 2 then A.out = nil; return nil end
    local u = min(o.u, run / max(1, o.n - (path.closed and 0 or 1)))
    if o.round then u = path.closed and run / o.n or run / max(1, o.n - 1) end
    local mid, near = 1, math.huge
    for i, p in ipairs(path) do
        local a = (math.atan2(p[1] - cx, -(p[2] - cy)) / (2 * pi)) % 1
        local away = abs((a - o.at + 0.5) % 1 - 0.5)
        if away < near then mid, near = i, away end
    end
    local way = o.way or ((o.at > 0.875 or o.at < 0.375 or o.round) and 1 or -1)      -- reads from left to right, or downwards
    local s, off = (mid - 1) * 3, {}
    local l = {cx = cx, cy = cy, off = off, way = way, path = path}
    local function spot(at)
        if path.closed then at = at % run end
        local f = max(0, min(#path - 1.001, at / 3))
        local a, b = path[floor(f) + 1], path[floor(f) + 2]
        f = f - floor(f)
        return {a[1] + (b[1] - a[1]) * f - half, a[2] + (b[2] - a[2]) * f - half}
    end
    local span = 0
    for try = 1, 12 do
        local c = (o.n + 1) / 2
        local at = {s, s}
        local last = {spot(s), nil}
        last[2] = last[1]
        if o.n % 2 == 1 then l[c], off[c] = last[1], 0 end        -- (an odd number: one stands in the very middle)
        for j = 0.5, o.n / 2 do                         -- from the middle to both ends
            for side = 1, 2 do
                local i, dir = side == 1 and c - j or c + j, (side == 1 and -1 or 1) * way
                if o.n % 2 == 1 then i = side == 1 and c - (j + 0.5) or c + (j + 0.5) end
                if i >= 1 and i <= o.n then
                    local half_step = o.n % 2 == 0 and j == 0.5
                    at[side] = at[side] + (half_step and u / 2 or u) * dir
                    local p = spot(at[side])
                    if not half_step and not o.round and u >= o.u then      -- round a corner the way is longer than it is wide: a bit more, or they'd touch
                        local more = 0
                        while more < u * 0.45 and max(abs(p[1] - last[side][1]), abs(p[2] - last[side][2])) < u * 0.93 do
                            more, at[side] = more + 1.5, at[side] + 1.5 * dir
                            p = spot(at[side])
                        end
                    end
                    l[i], off[i], last[side] = p, at[side] - s, p
                end
            end
        end
        local lo, hi = min(at[1], at[2]), max(at[1], at[2])
        span = hi - lo + (path.closed and u or 0)
        if path.closed or lo >= 0 and hi <= run then break end
        s = s + (lo < 0 and hi > run and (run - lo - hi) / 2 or lo < 0 and -lo or run - hi)
    end
    if not o.round and span > run + 1 and (o.more or 0) < o.n * o.u then            -- the corners took too much of it: a bit further out
        o.more, A.made = (o.more or 0) + o.size * 0.5, nil
        l = A.places(o)
        o.more, A.made = nil, key
        return l
    end
    local small = u / o.u
    if small < 0.999 and not o.round then
        for i = 1, o.n do l[i] = {l[i][1] + half * (1 - small), l[i][2] + half * (1 - small), small} end
    end
    A.out = l
    return l
end
function A.angle(x, y, i, n)                            -- dragged icon i to x, y: where is the middle one then
    local l = A.out
    if not l then return nil end
    local best, near = 1, math.huge
    for j, p in ipairs(l.path) do local d = (p[1] - x) ^ 2 + (p[2] - y) ^ 2; if d < near then best, near = j, d end end
    local j = best - floor((l.off[i] or 0) / 3 + 0.5)
    j = l.path.closed and (j - 1) % #l.path + 1 or max(1, min(#l.path, j))
    local p = l.path[j]
    return (math.atan2(p[1] - l.cx, -(p[2] - l.cy)) / (2 * pi)) % 1
end
function A.there(host, me) return host == 'frame' or A.hosts[host](me, 1920, 1080) ~= nil end
return A

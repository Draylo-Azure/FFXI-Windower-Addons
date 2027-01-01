--[[
    shapes - the outlines MiniMap can give the map.
    Each is one function: at height v (-1 top, 1 bottom) how far the shape reaches from the middle (0 to 1).
    The pieces of map along the edge are saved with everything outside cut away, so the game shows through there.
]]
local sqrt, abs, min, max, floor = math.sqrt, math.abs, math.min, math.max, math.floor
local M = {names = {'square', 'rounded', 'soft', 'circle', 'octagon', 'bevel', 'hexagon', 'diamond', 'gem', 'crystal', 'shield', 'arch', 'plaque', 'stepped', 'scallop', 'wide', 'tall', 'temple'}}
-- what each is called in the menus, where that isn't just its name
M.title = {soft = 'Soft Square', bevel = 'Cut Corners', gem = 'Cut Gem', temple = 'Gable'}
local function round_box(v, w, h, r)               -- a rounded box, w and h from the middle
    v = abs(v)
    if v >= h then return 0 end
    return v <= h - r and w or w - r + sqrt(max(0, r * r - (v - h + r) ^ 2))
end
local SCALLOP = {}                                 -- eight round petals: worked out once, a hundred rows
do
    local n = 200
    for i = 0, n do SCALLOP[i] = 0 end
    for a = 0, 3600 do
        local t = (a / 3600 - 0.5) * math.pi
        local r = 0.945 + 0.055 * math.cos(8 * t)
        local i = floor((r * math.sin(t) + 1) * n / 2 + 0.5)
        SCALLOP[i] = max(SCALLOP[i] or 0, r * math.cos(t))
    end
end
M.half = {
    rounded = function(v) return round_box(v, 1, 1, 0.3) end,
    soft = function(v) return max(0, 1 - v ^ 4) ^ 0.25 end,
    circle = function(v) return sqrt(max(0, 1 - v * v)) end,
    octagon = function(v) return min(1, 1.41421 - abs(v)) end,
    bevel = function(v) return min(1, 1.76 - abs(v)) end,
    hexagon = function(v) return max(0, min(0.92, (1 - abs(v)) * 1.84)) end,
    diamond = function(v) return max(0, 1 - abs(v)) end,
    gem = function(v) return v < -0.4 and 1 - (-0.4 - v) * 0.75 or max(0, min(1, (1 - v) / 1.4)) end,      -- (flat on top, down to a point)
    crystal = function(v) return max(0, min(0.72, (1 - abs(v)) * 1.5)) end,
    shield = function(v) return v < 0.1 and 0.92 or 0.92 * sqrt(max(0, 1 - ((v - 0.1) / 0.9) ^ 2)) ^ 1.25 end,
    arch = function(v) return v < -0.05 and 0.95 * sqrt(max(0, 1 - ((v + 0.05) / 0.95) ^ 2)) or 0.95 end,
    plaque = function(v) local r, d = 0.26, 1 - abs(v); return d >= r and 1 or 1 - sqrt(max(0, r * r - d * d)) end,      -- (corners scooped out)
    stepped = function(v) v = abs(v); return v > 0.9 and 0.8 or v > 0.8 and 0.9 or 1 end,
    scallop = function(v) local q = max(0, min(200, (v + 1) * 100)); local i = floor(q); return SCALLOP[i] + ((SCALLOP[i + 1] or 0) - SCALLOP[i]) * (q - i) end,
    wide = function(v) return round_box(v, 1, 0.68, 0.24) end,
    tall = function(v) return round_box(v, 0.72, 1, 0.24) end,
    temple = function(v) return v < -0.45 and max(0, (1 + v) / 0.55 * 0.95) or 0.95 end,
}
-- how far up and down each reaches (-1 to 1): most all the way, a wide one not
M.ends = {square = {-1, 1}}
for n, f in pairs(M.half) do
    local a, b
    for i = 0, 400 do local v = i / 200 - 1; if f(max(-0.998, min(0.998, v))) > 0.02 then a = a or v; b = v end end
    M.ends[n] = {a, b}
end
-- How much bigger or smaller a shape is drawn, so they all show the same amount of map (the circle is the measure)
M.grow = {}
do
    local area = {square = 1}
    for n, f in pairs(M.half) do
        local t = 0
        for i = 0, 499 do t = t + min(1, f((i + 0.5) / 250 - 1)) end
        area[n] = t / 500
    end
    for n, a in pairs(area) do M.grow[n] = sqrt(area.circle / a) end
end
function M.inside(name, u, v, room)            -- u, v from the middle (-1 to 1); room: how much to stay clear of the edge
    local f = M.half[name]
    room = 1 - (room or 0)
    u, v = abs(u) / room, v / room
    if u > 1 or abs(v) > 1 then return false end
    return not f or u <= f(v)
end

-- one square cell of an n x n view, px pixels wide: nil if all inside, false if all outside, else which pixels to
-- keep on each row ({first, last}, counted from 0, top row first)
local known = {}
function M.cell(name, n, col, row, px)
    local f = M.half[name]
    if not f then return nil end
    local key = name .. n .. '_' .. col .. '_' .. row .. '_' .. px
    local k = known[key]
    if k == 'all' then return nil elseif k ~= nil then return k or nil, k == false end
    local rows, all, none = {}, true, true
    local total = n * px
    for y = 0, px - 1 do
        local h = f((row * px + y + 0.5) / total * 2 - 1) * total / 2
        local a = max(0, min(px, floor(total / 2 - h + 0.5) - col * px))
        local b = max(0, min(px, floor(total / 2 + h + 0.5) - col * px))
        rows[y] = {a, b}
        if a > 0 or b < px then all = false end
        if b > a then none = false end
    end
    if none then known[key] = false; return nil, true end
    if all then known[key] = 'all'; return nil end
    known[key] = {key = ('%s%d_%d_%d_'):format(name:sub(1, 3), n, col, row), rows = rows}
    return known[key]
end

-- a line round the outside of a shape, `gap` pixels off it (corners rounded, dents skipped), up its left side: points {x, y}
-- from the middle, lowest first. Small buttons beside the map sit along it. `r`: half the map's width; box: {left, top, right, bottom} instead
local tracks = {}
local function hull_of(name)
    local f, P = M.half[name], {}
    for i = 0, 96 do
        local v = max(-0.999, min(0.999, i / 48 - 1))
        local h = f and f(v) or 1
        if not f or h > 0.02 then P[#P + 1] = {-h, i / 48 - 1}; P[#P + 1] = {h, i / 48 - 1} end
    end
    table.sort(P, function(a, b) return a[1] < b[1] or a[1] == b[1] and a[2] < b[2] end)
    local H = {}
    local function turn(a, b, c) return (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1]) end
    for _, p in ipairs(P) do while #H >= 2 and turn(H[#H - 1], H[#H], p) <= 1e-9 do H[#H] = nil end; H[#H + 1] = p end
    local low = #H + 1
    for i = #P - 1, 1, -1 do while #H >= low and turn(H[#H - 1], H[#H], P[i]) <= 1e-9 do H[#H] = nil end; H[#H + 1] = P[i] end
    H[#H] = nil
    return H
end
function M.track(name, r, gap, box)
    local key = ('%s %.1f %.1f %s'):format(name, r, gap, box and table.concat(box, ',') or '')
    if tracks.key ~= key then
        local H = {}
        if box then H = {{box[1], box[2]}, {box[3], box[2]}, {box[3], box[4]}, {box[1], box[4]}}
        else for i, p in ipairs(hull_of(name)) do H[i] = {p[1] * r, p[2] * r} end end
        local function dist(x, y)
            local best = 1e18
            for i = 1, #H do
                local a, b = H[i], H[i % #H + 1]
                local dx, dy = b[1] - a[1], b[2] - a[2]
                local t = max(0, min(1, ((x - a[1]) * dx + (y - a[2]) * dy) / max(1e-9, dx * dx + dy * dy)))
                best = min(best, (x - a[1] - dx * t) ^ 2 + (y - a[2] - dy * t) ^ 2)
            end
            return sqrt(best)
        end
        local function inside_(x, y)
            for i = 1, #H do
                local a, b = H[i], H[i % #H + 1]
                if (b[1] - a[1]) * (y - a[2]) - (b[2] - a[2]) * (x - a[1]) < 0 then return false end
            end
            return true
        end
        local pts, far = {}, 0
        for _, p in ipairs(H) do far = max(far, sqrt(p[1] ^ 2 + p[2] ^ 2)) end
        for i = 0, 180 do
            local a = i / 180 * math.pi
            local dx, dy = -math.sin(a), math.cos(a)
            local lo, hi = 0, far + gap + 2
            for _ = 1, 12 do
                local m = (lo + hi) / 2
                if inside_(dx * m, dy * m) or dist(dx * m, dy * m) < gap then lo = m else hi = m end
            end
            pts[#pts + 1] = {dx * hi, dy * hi}
        end
        tracks = {key = key, pts = pts, dist = function(x, y) return inside_(x, y) and 0 or dist(x, y) end}
    end
    return tracks.pts, tracks.dist
end
-- (5.48) for buttons side by side along the outline, from the middle of the bottom outward. Each point is where a button's middle goes:
-- level with the plate (low below the map's edge) where the bottom is flat, just outside the frame (out from it) where the outline climbs
local walks = {}
function M.edge(name, r, low, out)
    local key = ('%s %.1f %.1f %.1f'):format(name, r, low, out)
    if walks[key] then return walks[key] end
    local H, P = hull_of(name), {}
    local n = #H
    local function normal(i)
        local a, b = H[i], H[i % n + 1]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local l = max(1e-9, sqrt(dx * dx + dy * dy))
        return dy / l, -dx / l
    end
    for i = 1, n do
        local a, b, c = H[i], H[i % n + 1], i % n + 1
        local nx, ny = normal(i)
        local mx, my = normal(c)
        local l = sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) * r
        for k = 0, math.ceil(l) do local f = min(1, k / max(1, l)); P[#P + 1] = {a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, nx, ny} end
        for k = 1, 11 do                            -- round the corner
            local x, y = nx + (mx - nx) * k / 12, ny + (my - ny) * k / 12
            local q = max(1e-9, sqrt(x * x + y * y)); P[#P + 1] = {b[1], b[2], x / q, y / q}
        end
    end
    local bottom = -9
    for _, p in ipairs(P) do bottom = max(bottom, p[2]) end
    local t = {}
    for _, p in ipairs(P) do
        if p[1] <= 0.001 and p[2] > -0.95 then       -- one half; the other is its mirror image
            local flat = max(0, 1 - (bottom - p[2]) / 0.12) * max(0, 1 - (1 - p[4]) / 0.28)
            local d = out + (low - out) * flat
            t[#t + 1] = {p[1] * r + p[3] * d, p[2] * r + p[4] * d, math.atan2(-p[1], p[2])}
        end
    end
    table.sort(t, function(a, b) return a[3] < b[3] end)
    walks = {[key] = t}
    return t
end
return M

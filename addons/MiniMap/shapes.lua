--[[
    shapes - the outlines MiniMap can give the map.
    Each is one function: at height v (-1 top, 1 bottom) how far the shape reaches from the middle (0 to 1).
    The pieces of map along the edge are saved with everything outside cut away, so the game shows through there.
]]
local sqrt, abs, min, max, floor = math.sqrt, math.abs, math.min, math.max, math.floor
local M = {names = {'square', 'rounded', 'circle', 'octagon', 'hexagon', 'diamond'}}
M.half = {
    rounded = function(v) v = abs(v); local r = 0.3; return v <= 1 - r and 1 or 1 - r + sqrt(max(0, r * r - (v - 1 + r) ^ 2)) end,
    circle = function(v) return sqrt(max(0, 1 - v * v)) end,
    octagon = function(v) return min(1, 1.41421 - abs(v)) end,
    hexagon = function(v) return max(0, min(0.92, (1 - abs(v)) * 1.84)) end,
    diamond = function(v) return max(0, 1 - abs(v)) end,
}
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
    u, v = abs(u) / room, abs(v) / room
    if u > 1 or v > 1 then return false end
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
return M

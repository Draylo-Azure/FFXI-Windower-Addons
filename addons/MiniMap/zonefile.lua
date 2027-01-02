-- zonefile.lua - what a zone's own file in the game's folder says of it: where the lines you cross to another zone run and how wide
-- they are, doors the list (marks.lua) doesn't have, how far each lift goes, and the waters it marks for fishing. Part of MiniMap.
-- Read by libs/_MiniRide2.dll when you get there (a few thousandths of a second). Without it: as before.
return function(V, q)
local set = q.set
local floor, abs, max, min, sin, cos, sqrt = math.floor, math.abs, math.max, math.min, math.sin, math.cos, math.sqrt
local IMG = windower.addon_path .. 'img/'
for k, v in pairs({zonelines = true, fishspots = true}) do q.DEFAULT[k] = v; if set[k] == nil then set[k] = v end end
V.TOGGLE.zonelines, V.TOGGLE.fishspots = 'The line you cross to the next zone', 'Fishing spots'
V.MARK.fish, V.MARK.cross = {'fishspots', 17}, {'zonelines_', 0}      -- (the lines are drawn here, not as icons)
local DRESSED = require('dressed')
local function near(list, x, y, d, kinds)
    for _, p in ipairs(list) do if kinds[p.kind] and abs(p.x - x) < d and abs(p.y - y) < d then return p end end
end
local GATES, LIFT = {door = true, lift = true, lever = true, lock = true, gadget = true}, {lift = true}
local function read(zone)
    local m = DRESSED.ride and DRESSED.ride()
    if not (m and m.lines) then return {} end
    local ok, s = pcall(m.lines, tostring(zone))
    local out, seen = {}, {}
    for a, to, x, y, z, w, h, d, t, lo, hi in (ok and s or ''):gmatch('(%S+) (%S+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+);') do
        out[#out + 1] = {name = a, to = to, x = x / 100, y = y / 100, z = z / 100, w = w / 100, h = h / 100, d = d / 100, turn = t / 1000, lo = lo / 100, hi = hi / 100}
        seen[a] = (seen[a] or 0) + 1
    end
    for _, e in ipairs(out) do e.many = seen[e.name] > 1 end
    return out
end
local load_marks = V.load_marks
function V.load_marks(zone)
    load_marks(zone)
    local ok, why = pcall(function()
        local rs = q.TABLE[zone] or {}
        local function add(p)
            p.rec, p.ask = #rs == 1 and rs[1] or nil, #rs > 1 and 0 or nil
            p.name = p.name or p.label
            V.marks[#V.marks + 1] = p
            V.mark_names[p.name] = V.mark_names[p.name] or {}
            table.insert(V.mark_names[p.name], p)
        end
        for _, e in ipairs(read(zone)) do
            local k = e.name:sub(1, 1)
            if k == 'z' then add({kind = 'cross', x = e.x, y = e.y, z = e.z, label = 'Zone Line', wide = max(e.w, e.d), along = e.w > e.d and {cos(e.turn), -sin(e.turn)} or {sin(e.turn), cos(e.turn)}})
            elseif k == '@' then
                local p = near(V.marks, e.x, e.y, 8, LIFT)
                local go = floor(abs(e.hi - e.lo) + 0.5)
                if not p then p = {kind = 'lift', x = e.x, y = e.y, z = e.z, label = 'Elevator'}; add(p) end
                if go > 1 and not p.label:find('\n') then p.label = ('%s\nGoes %d Yalms Up And Down'):format(p.label, go) end
            elseif k == '_' then                    -- (as tall and wide as a door, one of a kind, and not on the list)
                if e.h >= 2 and max(e.w, e.d) >= 2 and not e.many and not near(V.marks, e.x, e.y, 8, GATES) then add({kind = 'door', x = e.x, y = e.y, z = e.z, label = 'Door'}) end
            elseif k == 'f' then add({kind = 'fish', x = e.x, y = e.y, z = e.z, label = 'Fishing Spot', item = 17386}) end
        end
    end)
    V.zonefile_why = not ok and why or nil
end
-- the lines: a row of small lights across the way out, each as far apart as they are big; they swell a little, one after the other
function V.draw_cross(pic, hit, k, now)
    if not set.zonelines then return end
    for n, p in ipairs(V.marks) do
        if p.kind == 'cross' and p.rec and p.rec == V.rec then
            local hx, hy = p.along[1] * p.wide / 2, p.along[2] * p.wide / 2
            local ax, ay = q.screen(q.to_px(V.rec, p.x - hx, p.y - hy))
            local bx, by = q.screen(q.to_px(V.rec, p.x + hx, p.y + hy))
            local long = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
            local big = q.big()
            local s = (big and 7 or 6) * k
            local many = max(2, min(12, floor(long / (s * 0.75)) + 1))
            V.who = 'zl' .. n
            for i = 0, many - 1 do
                local t = i / (many - 1)
                local x, y = ax + (bx - ax) * t, ay + (by - ay) * t
                if q.on_shape(x, y, s / 2) then pic('dots', IMG .. 'dot.png', x, y, s * (0.85 + 0.25 * sin(now * 3 + i * 0.7)), {255, 150, 70}, 235) end
            end
            local x, y = (ax + bx) / 2, (ay + by) / 2
            if q.on_shape(x, y, 0) then
                if p.to == nil then                -- (where to: the exit on the list that's nearest)
                    local best, bd = false, 60 ^ 2
                    for _, o in ipairs(V.places_now()) do
                        local d = (o.x - p.x) ^ 2 + (o.y - p.y) ^ 2
                        if o.kind == 'exit' and d < bd then best, bd = o.label ~= 'Exit' and o.label or false, d end
                    end
                    p.to = best
                end
                hit(x, y, p.to and 'To ' .. p.to or 'Zone Line')
            end
        end
    end
    V.who = nil
end
end

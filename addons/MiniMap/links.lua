-- links.lua - zones with more than one map: where each goes on into the next. A click on one shows that map. Part of MiniMap.
-- Worked out from the zone's walking map (nav/) and what Windower says about which map a spot is on, a little each frame, the first
-- time you open the big map there; nothing is asked of the game's server. {rec, rec, x, y, z} each.
return function(V, q)
local set = q.set
local floor, sqrt, abs = math.floor, math.sqrt, math.abs
local IMG = windower.addon_path .. 'img/'
q.DEFAULT.links = true
if set.links == nil then set.links = true end
V.TOGGLE.links = 'Where a map goes on into the next one'
local STEP, KEEP = 5, {}                           -- a look every 5 yalms; KEEP[zone] = the links, once found
local J = nil                                      -- the one being worked out
local function key(i, j) return i * 4096 + j end
local function start(zone)
    local rs = q.TABLE[zone]
    J = {zone = zone, rs = rs, cells = {}, boxes = {}, b = 1, edge = {}}
    for _, r in ipairs(rs) do                      -- the ground each map covers, in steps
        local x0, x1 = r[4] * 5 / r[3], (512 + r[4]) * 5 / r[3]
        local y0, y1 = -(512 + r[5]) * 5 / r[3], -r[5] * 5 / r[3]
        J.boxes[#J.boxes + 1] = {floor(x0 / STEP), floor(x1 / STEP), floor(y0 / STEP), floor(y1 / STEP)}
    end
    J.i, J.j = J.boxes[1][1], J.boxes[1][3]
end
local function join(edge)                          -- spots of one border next to each other are one link
    local out = {}
    for n, e in ipairs(edge) do
        if not e.of then
            local all, at = {e}, 1
            e.of = true
            while all[at] do
                local a = all[at]
                for m = n + 1, #edge do
                    local b = edge[m]
                    if not b.of and b[1] == e[1] and b[2] == e[2] and (a[3] - b[3]) ^ 2 + (a[4] - b[4]) ^ 2 < 90 and abs(a[5] - b[5]) < 6 then b.of = true; all[#all + 1] = b end
                end
                at = at + 1
            end
            local x, y = 0, 0
            for _, a in ipairs(all) do x, y = x + a[3] / #all, y + a[4] / #all end
            local best, bd
            for _, a in ipairs(all) do local d = (a[3] - x) ^ 2 + (a[4] - y) ^ 2; if not bd or d < bd then best, bd = a, d end end
            out[#out + 1] = {best[1], best[2], best[3], best[4], best[5], n = #all}
        end
    end
    table.sort(out, function(a, b) return a.n > b.n end)
    local few = {}                                 -- a ragged border gives several close together: the widest of them
    for _, l in ipairs(out) do
        local near = false
        for _, o in ipairs(few) do if o[1] == l[1] and o[2] == l[2] and (o[3] - l[3]) ^ 2 + (o[4] - l[4]) ^ 2 < 900 then near = true; break end end
        if not near then few[#few + 1] = l end
    end
    return few
end
local function work()                              -- one spot
    local zone, c = J.zone, J.cells
    if J.i then
        local k = key(J.i + 2048, J.j + 2048)
        if not c[k] then
            local l = {}
            for _, p in ipairs(V.ground_spots(zone, J.i * STEP, J.j * STEP) or {}) do
                local r = q.rec_at(zone, p[1], p[2], p[3])
                if r then l[#l + 1] = {p[3], r, p[1], p[2]} end
            end
            c[k] = l
            for _, o in ipairs({{-1, 0}, {0, -1}, {1, 0}, {0, 1}}) do      -- against the ones next to it, already looked at
                for _, b in ipairs(c[key(J.i + o[1] + 2048, J.j + o[2] + 2048)] or {}) do for _, a in ipairs(l) do
                    if a[2] ~= b[2] and abs(a[1] - b[1]) < 3 then
                        local one, two = a[2], b[2]
                        for _, r in ipairs(J.rs) do if r == b[2] then one, two = b[2], a[2]; break elseif r == a[2] then break end end
                        J.edge[#J.edge + 1] = {one, two, (a[3] + b[3]) / 2, (a[4] + b[4]) / 2, (a[1] + b[1]) / 2}
                    end
                end end
            end
        end
        local B = J.boxes[J.b]
        J.j = J.j + 1
        if J.j > B[4] then J.j = B[3]; J.i = J.i + 1 end
        if J.i > B[2] then
            J.b = J.b + 1
            B = J.boxes[J.b]
            if B then J.i, J.j = B[1], B[3] else J.i = nil end
        end
        return
    end
    KEEP[zone] = join(J.edge)
    J = nil
end
windower.register_event('prerender', function()
    local zone = V.zone
    if J and (J.zone ~= zone or not q.big()) then if J.zone ~= zone then J = nil end return end
    if not J then
        if not (set.links and q.big() and zone and not KEEP[zone] and zone == q.zone_id() and not V.peek and not q.demo()) then return end
        local rs = q.TABLE[zone]
        if not rs or #rs < 2 or rs[1].where or not windower.ffxi.get_map_data or not V.ground_spots(zone, 0, 0) then KEEP[zone] = {}; return end
        start(zone)
    end
    local t = os.clock()
    for _ = 1, 400 do
        for _ = 1, 8 do if J then work() end end
        if not J or os.clock() - t > 0.0025 then break end
    end
end)
function V.links_of(zone) return KEEP[zone] end
local hits = {}
local function number(r) for i, e in ipairs(q.TABLE[V.zone] or {}) do if e == r then return i end end return 1 end
function V.draw_links(pic, hit, label, k)
    hits = {}
    if not (set.links and q.big() and V.rec) or V.peek or q.demo() then return end
    local s = 22 * k
    for n, l in ipairs(KEEP[V.zone] or {}) do
        local to = l[1] == V.rec and l[2] or l[2] == V.rec and l[1] or nil
        if to then
            local x, y, on = q.screen(q.to_px(V.rec, l[3], l[4]))
            if on then
                V.who = 'lk' .. n
                pic('poi', IMG .. 'm_lift.png', x, y, s)
                local b = V.route_button           -- (no words behind the route's buttons and what they say)
                if not b or x + s * 2.6 < b.x0 - s or x > b.x1 + s or y < b.y0 - s or y > b.y1 + s * 4 then
                    label('Map ' .. number(to), x + s * 0.55, y - s * 0.3, {255, 225, 190}, 8 * math.max(1, k))
                end
                hit(x, y, 'On To Map ' .. number(to) .. '\nClick: Show That Map')
                hits[#hits + 1] = {x = x, y = y, r = s * 0.6, to = to, l = l}
            end
        end
    end
    V.who = nil
end
function V.link_at(x, y)
    for _, h in ipairs(hits) do if abs(x - h.x) <= h.r and abs(y - h.y) <= h.r then return h end end
end
function V.link_mouse(t, x, y)                     -- let go of one without dragging: its map
    local p = V.link_down
    if (x - p.x) ^ 2 + (y - p.y) ^ 2 > 36 then V.link_down = nil; return end
    if t ~= 2 then return end
    V.link_down = nil
    pcall(windower.play_sound, windower.addon_path .. 'sounds/click.wav')
    V.show_map(p.e.to, p.e.l[3], p.e.l[4])
end
end

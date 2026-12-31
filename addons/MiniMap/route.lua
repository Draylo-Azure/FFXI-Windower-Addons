-- route.lua - the way there: double-click a spot on the big map and MiniMap shows the shortest walk to it. Part of MiniMap.
-- The ground of each zone (nav/<zone>.nav) comes from the LandSandBoat project's navmeshes (github.com/LandSandBoat/xiNavmeshes),
-- made smaller for this; libs/_MiniPath.dll finds the walk on it. Nothing here asks the game or its server for anything.
return function(V, q)
local floor, sqrt, max, min, abs = math.floor, math.sqrt, math.max, math.min, math.abs
local IMG = windower.addon_path .. 'img/'
local NAV = windower.addon_path .. 'nav/'
local R = nil                                      -- the way you're on: {zone, goal = {x, y, z}, pts = {{x, y, z, map}...}, t, at = {x, y}, len, name}
local lib, lib_why, open_zone, open_why = nil, nil, nil, nil
local GOLD = {255, 214, 90}

local function dll()
    if lib or lib_why then return lib end
    if not package.cpath:find('addons[/\\]MiniMap[/\\]libs', 1) and not package.cpath:find(windower.addon_path .. 'libs/', 1, true) then
        package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
    end
    local ok, m = pcall(require, '_MiniPath4')
    if not (ok and type(m) == 'table') then ok, m = pcall(require, '_MiniPath3') end
    if not (ok and type(m) == 'table') then ok, m = pcall(require, '_MiniPath2') end
    if not (ok and type(m) == 'table') then ok, m = pcall(require, '_MiniPath') end
    if ok and type(m) == 'table' then lib = m else lib_why = 'libs/_MiniPath4.dll could not be loaded' end
    return lib
end
-- the zone's ground, read once per zone
local function ground(zone)
    if not dll() then return nil, lib_why end
    if open_zone ~= zone then
        open_zone = zone
        local f = NAV .. zone .. '.nav'
        local h = io.open(f, 'rb')
        if h then h:close() end
        open_why = not h and 'there\'s no walking map for this zone' or lib.open(f)
        -- (Sortie) the basement's gates that never open: no way through there
        if not open_why and lib.avoid and V.SORTIE and V.SORTIE.zones[zone] then for _, p in ipairs(V.SORTIE.sealed) do lib.avoid(p[1], p[2], p[3], 8) end end
    end
    if open_why then return nil, open_why end
    return lib
end
local function parse(s)
    local t = {}
    for x, y, z in (s or ''):gmatch('(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+)') do t[#t + 1] = {tonumber(x), tonumber(y), tonumber(z)} end
    return t
end
function V.ground_spots(zone, x, y)                 -- the ground right at a spot, one per floor; nil: no walking map (links.lua)
    local g = ground(zone)
    if not g then return nil end
    local l = {}
    for _, p in ipairs(parse(g.spots(x, y))) do if abs(p[1] - x) < 0.1 and abs(p[2] - y) < 0.1 then l[#l + 1] = p end end
    return l
end
local function many_maps(zone) local rs = q.TABLE[zone]; return rs and #rs > 1 end
-- which of the zone's maps each corner is on (and the middle of each stretch, for stairs between maps)
local function which_maps(zone, pts)
    if not many_maps(zone) or q.demo() then return end
    for _, p in ipairs(pts) do local r = q.rec_at(zone, p[1], p[2], p[3]); p[4] = r and r[1] or nil end
end
local function length(pts, from, gap)
    local d = 0
    for i = from or 2, #pts do
        if i - 1 ~= gap then local a, b = pts[i - 1], pts[i]; d = d + sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
    end
    return d
end
local okw, WARPS = pcall(require, 'warps')
if not okw or type(WARPS) ~= 'table' then WARPS = {} end
local WARP_COST, WARP_SAVE = 45, 40                -- a warp takes about as long as walking 45 yalms; worth it when it saves 40 more
local bad_warp = {}                                -- zone .. '|' .. key: didn't work this time (not unlocked, no cruor): left out

local function find_way(me, goal)
    local g, why = ground(R and R.zone or q.zone_id())
    if not g then return nil, why end
    local s, w = g.route(me.x, me.y, me.z or 0, goal[1], goal[2], goal[3])
    local pts = parse(s)
    if #pts < 2 then return nil, (w and w ~= '' and w or 'no way to walk there from here') end
    return pts
end

-- the best way: walking, or walking to a warp (a conflux, portal, waypoint), warping, and walking on.
-- pts (with the warp between pts[gap] and pts[gap + 1]), gap, warp = {cmd, name, from, to, leg2}
local function plan(me, goal, zone)
    local direct, why = find_way(me, goal)
    local best = direct and length(direct) - WARP_SAVE or 1e9
    local W = WARPS[zone]
    if not W or q.demo() then return direct, nil, nil, why end
    local pick
    local into, outof = {}, {}
    for i, w in ipairs(W) do
        if not bad_warp[zone .. '|' .. w[1]] then
            local p = find_way(me, {w[2], w[3], w[4]})
            if p then into[i] = {p, length(p)} end
            local o = find_way({x = w[2], y = w[3], z = w[4]}, goal)
            if o then outof[i] = {o, length(o)} end
        end
    end
    for i, a in pairs(into) do
        for j, b in pairs(outof) do
            if i ~= j and a[2] + WARP_COST + b[2] < best then best, pick = a[2] + WARP_COST + b[2], {i, j} end
        end
    end
    if not pick then return direct, nil, nil, why end
    local a, b = into[pick[1]][1], outof[pick[2]][1]
    local pts = {}
    for _, p in ipairs(a) do pts[#pts + 1] = p end
    local gap = #pts
    for _, p in ipairs(b) do pts[#pts + 1] = p end
    local from, to = W[pick[1]], W[pick[2]]
    return pts, gap, {cmd = W.cmd, name = W.name, from = from[1], to = to[1], at = {from[2], from[3], from[4]}, out = {to[2], to[3], to[4]}, leg2 = b,
        saves = direct and floor(length(direct) - length(pts, 2, gap) + 0.5) or nil}
end

-- start a route to a spot of the zone (height: which floor; nil = the shown map's, or the nearest to you)
function V.route_to(x, y, z, name, quiet)
    local zone, me = q.zone_id(), q.me()
    if not (zone and me and me.x) then return end
    local g, why = ground(zone)
    if not g then if not quiet then q.chat('No route: ' .. why .. '.') end; return nil, why end
    local tries = {}
    if z then tries[1] = {x, y, z}
    else
        local shown = V.rec and V.rec[1]
        for _, p in ipairs(parse(g.spots(x, y))) do
            local r = many_maps(zone) and not q.demo() and q.rec_at(zone, p[1], p[2], p[3])
            p.mine = not r or r[1] == shown
            tries[#tries + 1] = p
        end
        -- the floor of the map you're looking at first, then whichever is nearest your height
        table.sort(tries, function(a, b) if a.mine ~= b.mine then return a.mine end return abs(a[3] - (me.z or 0)) < abs(b[3] - (me.z or 0)) end)
    end
    if #tries == 0 then if not quiet then q.chat('No route: there\'s no ground there that anyone can walk on.') end; return nil, 'no ground there' end
    local last
    for _, goal in ipairs(tries) do
        local pts, gap, warp, w = plan(me, goal, zone)
        if pts then
            which_maps(zone, pts)
            R = {zone = zone, goal = {goal[1], goal[2], goal[3]}, pts = pts, gap = gap, warp = warp, t = os.clock(), at = {me.x, me.y}, name = name, quiet = quiet}
            R.len = length(pts, 2, gap)
            local via = warp and (', by %s #%s to #%s'):format(warp.name, warp.from, warp.to) .. (warp.saves and (' (%d yalms less)'):format(warp.saves) or '') or ''
            if not quiet then q.chat(('Route%s: %d yalms%s. Double-click the flag (or //mmp route clear) to drop it.'):format(name and ' to ' .. name or '', floor(R.len + 0.5), via)) end
            return true
        end
        last = w
    end
    if not quiet then q.chat('No route: ' .. (last or 'no way to walk there from here') .. '.') end
    return nil, last or 'no way to walk there from here'
end
-- how far the walk is from you to a spot of this zone (false: no way there; nil: can't tell, no walking map). For Go To's planning
function V.walk_len(x, y, z, slack)
    local me, zone = q.me(), q.zone_id()
    if not (me and me.x and zone) then return nil end
    local g = ground(zone)
    if not g then return nil end
    local pts = parse(g.route(me.x, me.y, me.z or 0, x, y, z or me.z or 0))
    if #pts < 2 then return false end
    local e = pts[#pts]
    local gap = sqrt((e[1] - x) ^ 2 + (e[2] - y) ^ 2)
    if gap > (slack or 8) then return false end      -- (ends somewhere else: no way there. A zone line can be a little off the ground)
    return length(pts) + gap
end
-- a spot on the big map, as the screen has it
function V.route_at(sx, sy)
    local geo = q.geo()
    if not (geo and V.rec) then return end
    if R and R.sx and abs(sx - R.sx) + abs(sy - R.sy) < 16 then V.route_clear(true); return end      -- the flag: drop the route
    local s = geo.ms / (V.n * V.U)
    local ux, uy = V.tx * V.U + (sx - geo.mx) / s, V.ty * V.U + (sy - geo.my) / s
    local r = V.rec
    V.route_to((ux + r[4]) * 5 / r[3], -(uy + r[5]) * 5 / r[3])
end
function V.route_clear(say) if R and say then q.chat('Route dropped.') end; R = nil end
function V.route_on() return R ~= nil end
function V.route_state() return R end
-- the way again from where you are now (after getting stuck: with the stuck spot avoided)
function V.route_refresh()
    local me = q.me()
    if not (R and me and me.x) then return end
    local pts, gap = V.route_leg(me)
    if pts then which_maps(R.zone, pts); R.pts, R.gap, R.t, R.at = pts, gap, os.clock(), {me.x, me.y}; R.len = length(pts, 2, gap) end
    return pts ~= nil
end
-- the way from where you are: to the warp (and on from where it lands), or straight there
function V.route_leg(me)
    if R.warp then
        local a = find_way(me, R.warp.at)
        if not a then return nil end
        local pts = {}
        for _, p in ipairs(a) do pts[#pts + 1] = p end
        local gap = #pts
        for _, p in ipairs(R.warp.leg2) do pts[#pts + 1] = p end
        return pts, gap
    end
    return find_way(me, R.goal), nil
end
-- the warp worked (you're where it lands): walk on from here
function V.route_warped()
    if not R then return end
    R.warp, R.gap = nil, nil
    V.route_refresh()
end
-- it didn't (not unlocked yet, not enough cruor): leave that one out and find the way again
function V.route_warp_failed()
    if not (R and R.warp) then return end
    bad_warp[R.zone .. '|' .. R.warp.to] = true
    bad_warp[R.zone .. '|' .. R.warp.from] = true
    local me = q.me()
    local pts, gap, warp = plan(me, R.goal, R.zone)
    if pts then which_maps(R.zone, pts); R.pts, R.gap, R.warp, R.t, R.at = pts, gap, warp, os.clock(), {me.x, me.y}; R.len = length(pts, 2, gap) end
    return pts ~= nil
end
function V.route_avoid(x, y, z, r)
    local g = ground(q.zone_id())
    return g and g.avoid and tonumber(g.avoid(x, y, z, r or 3)) or 0
end              -- (mine.lua's walker reads it)

-- every so often, from wherever you are now
local function follow(me, now)
    if not R then return end
    if R.zone ~= q.zone_id() then R = nil; return end
    local gx, gy, gz = R.goal[1], R.goal[2], R.goal[3]
    if (me.x - gx) ^ 2 + (me.y - gy) ^ 2 < 9 and abs((me.z or 0) - gz) < 5 then
        if not R.quiet then q.chat('You\'re there.' .. (R.name and ' (' .. R.name .. ')' or '')) end; R = nil; return
    end
    local moved = (me.x - R.at[1]) ^ 2 + (me.y - R.at[2]) ^ 2
    if now - R.t > 0.8 and moved > 1 or now - R.t > 6 then
        R.t, R.at = now, {me.x, me.y}
        -- a warp you've just come out of (yours or someone else's doing): walk on from here
        if R.warp and (me.x - R.warp.out[1]) ^ 2 + (me.y - R.warp.out[2]) ^ 2 < 144 then R.warp, R.gap = nil, nil end
        local pts, gap = V.route_leg(me)
        if pts then which_maps(R.zone, pts); R.pts, R.gap = pts, gap; R.len = length(pts, 2, gap) end
    end
end

-- drawn under everyone: gold dots running toward a flag
function V.draw_route(pic, hit, me, k, now)
    if not R or not me or not me.x then V.route_button = nil; return end
    follow(me, now)
    if not R then return end
    local geo = q.geo()
    local shown = V.rec and V.rec[1]
    local pts = R.pts
    -- where you are now stands in for the first corner
    local xs, ys, ok = {}, {}, {}
    for i, p in ipairs(pts) do
        local px, py = q.to_px(V.rec, i == 1 and me.x or p[1], i == 1 and me.y or p[2])
        local x, y = q.screen(px, py)
        xs[i], ys[i] = x, y
        ok[i] = p[4] == nil or p[4] == shown
    end
    local legs, total = {}, 0
    for i = 2, #pts do
        if ok[i - 1] and ok[i] and i - 1 ~= R.gap then
            local l = sqrt((xs[i] - xs[i - 1]) ^ 2 + (ys[i] - ys[i - 1]) ^ 2)
            legs[#legs + 1] = {i, l}; total = total + l
        end
    end
    local gap = max(7 * k, total / 230)
    local ph = (now * 1.4) % 1
    local run = 0
    for _, leg in ipairs(legs) do
        local i, l = leg[1], leg[2]
        local d = (gap - (run % gap)) % gap + ph * gap
        while d < l do
            local f = d / l
            local x, y = xs[i - 1] + (xs[i] - xs[i - 1]) * f, ys[i - 1] + (ys[i] - ys[i - 1]) * f
            if q.on_shape(x, y, 2) then pic('rshade', IMG .. 'dot.png', x, y, 9 * k, {40, 25, 0}, 150); pic('route', IMG .. 'dot.png', x, y, 6 * k, GOLD, 255) end
            d = d + gap
        end
        run = run + l
    end
    -- the warp: where you take it, and where it lets you out
    if R.gap and R.warp then
        for e = 0, 1 do
            local p = pts[R.gap + e]
            local x, y, on = q.screen(q.to_px(V.rec, p[1], p[2]))
            if on and ok[R.gap + e] then
                V.who = 'warp' .. e
                pic('goal', IMG .. 'warp.png', x, y, max(22, 30 * k), GOLD, 255)
                hit(x, y, e == 0 and ('%s #%s: warp to #%s'):format(R.warp.name, R.warp.from, R.warp.to) .. '\n(SuperWarp: //sw ' .. R.warp.cmd .. ' ' .. R.warp.to .. ')'
                    or ('%s #%s: the warp lets you out here'):format(R.warp.name, R.warp.to))
            end
        end
    end
    -- where the way goes on to another map (stairs, a slope): a marker
    for i = 2, #pts do
        if ok[i - 1] ~= ok[i] then
            local j = ok[i - 1] and i - 1 or i
            local x, y, on = q.screen(q.to_px(V.rec, pts[j][1], pts[j][2]))
            if on then
                pic('route', IMG .. 'dia.png', x, y, 13 * k, GOLD, 255)
                hit(x, y, ok[i - 1] and 'Route: on to another map from here' or 'Route: back on this map here')
            end
        end
    end
    local g = pts[#pts]
    R.sx, V.route_button = nil, nil
    if ok[#pts] then
        local x, y, on = q.screen(q.to_px(V.rec, g[1], g[2]))
        if on then
            local size = 26 * k
            pic('goal', IMG .. 'glow.png', x, y, size * (0.9 + 0.15 * math.sin(now * 4)), GOLD, 150)
            pic('goal', IMG .. 'goal.png', x + size * 0.19, y - size * 0.41, size, GOLD, 255)
            R.sx, R.sy = x, y
            -- a button beside the flag (mine.lua: Walk There)
            V.route_button = nil
            local b = V.flag_button and V.flag_button()
            if b then
                local w, h = max(88, 104 * k), max(22, 26 * k)
                local bx, by = x + size * 0.45 + w / 2, y - size * 0.55
                pic('goal', b.img, bx, by, w, nil, 255, h)
                hit(bx, by, b.tip)
                V.route_button = {x0 = bx - w / 2, y0 = by - h / 2, x1 = bx + w / 2, y1 = by + h / 2, fn = b.fn}
            end
            local left = length({{me.x, me.y, me.z or 0}, unpack(pts, 2)}, 2, R.gap)
            hit(x, y, ('Route%s\n%d yalms to go\nDouble-click the flag to drop it'):format(R.name and ' to ' .. R.name or '', floor(left + 0.5)))
        end
    end
end

-- right-click: a route to whoever you clicked, or to the spot; and dropping it
table.insert(V.menu_more, function(items, best)
    if best and best.i then
        local m = not q.demo() and windower.ffxi.get_mob_by_index(best.i)
        if m and m.x then items[#items + 1] = {'Route To ' .. best.name, function() V.route_to(m.x, m.y, m.z, best.name) end} end
    elseif q.big() and V.menu_xy then
        local x, y = V.menu_xy[1], V.menu_xy[2]
        items[#items + 1] = {'Route Here', function() V.route_at(x, y) end}
    end
    if R then items[#items + 1] = {'Drop The Route', function() V.route_clear(true) end} end
end)

windower.register_event('zone change', function() R = nil end)
end

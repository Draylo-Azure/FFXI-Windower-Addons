-- pan.lua - the map moves smoothly behind you. Part of MiniMap.
-- The map is made of square pieces. Before this it only ever moved a whole piece at a time: you walked across it, and then it jumped.
-- Here it goes along pixel by pixel. What sticks out over the map's outline is cut off while drawing: a picture can be shown from any
-- one of its corners, so a piece on the edge is drawn as a few strips from its corners that together fill just what's inside.
-- That takes the drawing engine that comes with MiniMap (Easel); drawn by Windower, or with //mmp pan off, it moves in steps as before.
return function(V, q)
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local DAT, SHAPES, prim = q.DAT, q.SHAPES, windower.prim
local PIECES, CUTS = 239, 520                      -- how many pictures there are for it
local WAIT = 0.12                                  -- a picture's time to load
local M = {}
local state = setmetatable({}, {__mode = 'k'})     -- per set of pictures (a new one when the map's made again)
function M.make(new_pic, ui)                           -- (with the map's other pictures: they lie under everything else)
    if not q.easel() then return end
    local P = {pieces = {}, cuts = {}, at = {}, n = 0}
    ui.panp, ui.panc = P.pieces, P.cuts
    for i = 0, PIECES do P.pieces[i] = new_pic() end
    for i = 1, CUTS do P.cuts[i] = new_pic() end
    state[ui] = P
end
---------------------------------------------------------------- the outline
local rows = {}                                    -- per shape and size: from where to where each row of pixels is inside
local function outline(sh, ms)
    local k = sh .. ms
    if rows[k] then return rows[k] end
    local f, R = SHAPES.half[sh], {}
    for j = 0, ms - 1 do
        local h = f and f((j + 0.5) / ms * 2 - 1) * ms / 2 or ms / 2
        R[j] = {max(0, floor(ms / 2 - h + 0.5)), min(ms, floor(ms / 2 + h + 0.5))}
    end
    rows[k] = R
    return R
end
-- What of a box at X, Y (from the map's corner), w by h, is inside: true all of it, false nothing, or {{right?, low?, w, h}, ...}, each a part
-- that begins in a corner. Second answer: true if that doesn't fill it well enough (a tip in the middle of it), so it wants smaller pieces
local L, R, pre, suf = {}, {}, {}, {}
local function family(E, h, right, out)            -- E: how far in from that side each row reaches
    local bad = 0
    local m = 1e9
    for j = 0, h - 1 do m = min(m, E[j]); pre[j] = m end
    m = 1e9
    for j = h - 1, 0, -1 do m = min(m, E[j]); suf[j] = m end
    for j = 0, h - 1 do local d = E[j] - max(pre[j], suf[j]); if d > 2 then bad = bad + 1 end end
    -- from the top corner down, then from the low one up: wide and short first, then ever narrower and longer
    local last, all = nil, pre[h - 1]
    for j = 0, h - 1 do
        local w = pre[j]
        if w <= 0 then break end
        if (j == h - 1 or pre[j + 1] < w) and (not last or last - w >= 2 or j == h - 1 or pre[j + 1] <= 0) then out[#out + 1] = {right, false, w, j + 1}; last = w end
    end
    last = nil
    for j = h - 1, 0, -1 do
        local w = suf[j]
        if w <= 0 or w <= all then break end       -- (as wide as what goes all the way down already)
        if (j == 0 or suf[j - 1] < w) and (not last or last - w >= 2 or j == 0 or suf[j - 1] <= 0) then out[#out + 1] = {right, true, w, h - j}; last = w end
    end
    return bad
end
function M.inside(sh, ms, X, Y, w, h)
    local O = outline(sh, ms)
    local all, none, mid, wl, wr = true, true, 0, false, false
    for j = 0, h - 1 do
        local o = O[Y + j]
        local a, b = w, w
        if o then a, b = max(0, o[1] - X), min(w, o[2] - X) end
        if b <= a then L[j], R[j], all = 0, 0, false
        else
            none = false
            L[j] = a == 0 and b or 0
            R[j] = b == w and w - a or 0           -- (a whole row counts for both sides)
            if a > 0 and b == w then wr = true elseif a == 0 and b < w then wl = true end
            if a > 0 or b < w then all = false end
            if a > 0 and b < w then mid = mid + 1 end
        end
    end
    if all then return true elseif none then return false end
    local out = {}
    local bad = 0
    if wl or not wr then bad = bad + family(L, h, false, out) end
    if wr then bad = bad + family(R, h, true, out) end
    return out, mid > 2 or bad > 2
end
---------------------------------------------------------------- putting it up
function M.can()
    if q.set.pan == false or not q.easel() then return false end
    local ui = q.ui()
    return ui and state[ui] and (q.shape() == 'square' or q.big() or q.set.fade >= 100) and true or false      -- (the strips lie over each other: see-through, that would show)
end
local function hold(P, p, now)                     -- the picture of a piece, loading or loaded: {o, loaded}
    local o = P.at[p]
    if not o then
        local free
        for i = 0, PIECES do local c = P.pieces[i]; if not c.hold then free = c; break elseif c.used ~= P.turn and (not free or c.used < free.used) then free = c end end
        if not free then return nil end
        if free.hold then P.at[free.hold] = nil; q.off(free) end
        o = free; o.hold, o.since = p, now
        P.at[p] = o
        q.skin(o, p)
    end
    o.used = P.turn
    return o, now - o.since >= WAIT
end
local function crop(o, tex, right, low, x, y, w, h, W, H)    -- part w by h of a picture shown W by H, from one of its corners; x, y: that corner
    q.skin(o, tex)
    local ru, rv = w / W, h / H
    if right then ru, w = -ru, -w end
    if low then rv, h = -rv, -h end
    if o.ru ~= ru or o.rv ~= rv then o.ru, o.rv = ru, rv; prim.set_repeat(o.n, ru, rv) end
    q.tint(o, 255, 255, 255, 255); q.put(o, x, y, w, h)
end
local cuts, n_cuts = {}, 0                          -- (worked out once for each place a piece can have)
local function inside(sh, ms, X, Y, w, h)
    local k = ((X + 600) * 4096 + Y + 600) * 256 + w
    local C = cuts[sh .. ms]
    if not C then C = {}; cuts[sh .. ms] = C end
    local c = C[k]
    if c == nil or c.h ~= h then
        if n_cuts > 6000 then cuts, n_cuts = {[sh .. ms] = {}}, 0; C = cuts[sh .. ms] end
        local a, small = M.inside(sh, ms, X, Y, w, h)
        c = {a = a, small = small, h = h}
        C[k] = c; n_cuts = n_cuts + 1
    end
    return c.a, c.small
end
local function path(C, U, px, py)                  -- a piece's file, once it's there
    local k = U * 1048576 + py * 1024 + px
    local p = C.paths[k]
    if not p then p = DAT.piece(C.S, C.r, U, px, py); C.paths[k] = p end
    return p
end
function M.config(ui, geo, U, n)                   -- a view: this map, that fine, that far in
    return {S = V.S, U = U, n = n, sh = q.shape(), ms = floor(geo.ms), r = q.detail(V.S, U), paths = {}}
end
local function same(a, b) return a and a.S == b.S and a.U == b.U and a.n == b.n and a.sh == b.sh and a.ms == b.ms and a.r == b.r end
local function spot(C)                             -- where the view begins, in whole pixels
    local ts, all = C.ms / C.n, 512 / C.U
    local s, most = ts / C.U, max(0, floor(all * ts + 0.5) - C.ms)
    local ox, oy = floor(V.cx * s - C.ms / 2 + 0.5), floor(V.cy * s - C.ms / 2 + 0.5)
    local x, y = max(0, min(most, ox)), max(0, min(most, oy))
    return x, y, ts, all, x == ox, y == oy
end
local function edge(ts, i) return floor(i * ts + 0.5) end
local function each(C, ox, oy, ts, all, room, fn)
    local x0, y0 = floor(ox / ts), floor(oy / ts)
    local x1, y1 = math.ceil((ox + C.ms) / ts) - 1, math.ceil((oy + C.ms) / ts) - 1
    -- (a piece begins at a whole pixel, so the last one may leave a line for the next)
    if edge(ts, x0) > ox then x0 = x0 - 1 end
    if edge(ts, y0) > oy then y0 = y0 - 1 end
    if edge(ts, x1 + 1) < ox + C.ms then x1 = x1 + 1 end
    if edge(ts, y1 + 1) < oy + C.ms then y1 = y1 + 1 end
    for py = max(0, y0 - room), min(all - 1, y1 + room) do
        for px = max(0, x0 - room), min(all - 1, x1 + room) do fn(px, py) end
    end
end
function M.place(how)                              -- true: done here
    local ui, geo = q.ui(), q.geo()
    if not M.can() or not V.S then
        if ui then M.clear(ui) end
        return false
    end
    local P, now = state[ui], os.clock()
    if not P.on then                               -- from the old way: its pieces go when these are up
        P.on = true
        P.old = true
    end
    P.turn = (P.turn or 0) + 1
    local z = q.zoom()
    local C = M.config(ui, geo, z[1], z[2])
    if same(P.view, C) then C = P.view else
        -- another zoom, shape or size: the view there is stays (and goes on moving) until the new one is all there
        if same(P.next, C) then C = P.next else P.next = C end
        local ox, oy, ts, all = spot(C)
        local want, ready = {}, true
        each(C, ox, oy, ts, all, 0, function(px, py)
            local a = inside(C.sh, C.ms, edge(ts, px) - ox, edge(ts, py) - oy, edge(ts, px + 1) - edge(ts, px), edge(ts, py + 1) - edge(ts, py))
            if a then
                local p = path(C, C.U, px, py)
                if p then local _, up = hold(P, p, now); if not up then ready = false end
                else ready = false; want[#want + 1] = {C.S, C.r, C.U, px, py, d = (px * ts - ox - C.ms / 2) ^ 2 + (py * ts - oy - C.ms / 2) ^ 2} end
            end
        end)
        if ready or not P.view or P.view.S ~= C.S or P.view.ms ~= C.ms then P.view, P.next = C, nil
        else
            V.missing, V.loading, V.redo = #want, 1, true
            table.sort(want, function(a, b) return a.d < b.d end)
            if #want > 0 then DAT.want(want) end
            C = P.view
        end
    end
    local ox, oy, ts, all, fx, fy = spot(C)
    V.U, V.n, V.tx, V.ty, V.placed, V.later = C.U, C.n, ox / ts, oy / ts, true, nil
    P.midx, P.midy = fx, fy
    if P.x == ox and P.y == oy and P.shown == C and not P.short and P.mx == geo.mx and P.my == geo.my and P.fade == q.set.fade and not (how == 'move' or how == 'fill') then return true end
    P.x, P.y, P.shown, P.mx, P.my, P.fade, P.short = ox, oy, C, geo.mx, geo.my, q.set.fade, false
    DAT.used(C.S)
    local want, late, nc, whole = {}, 0, 0, {}
    local fade = floor(255 * (q.big() and 100 or q.set.fade) / 100)
    local function one(U, ts, px, py, deep)
        local x, y = edge(ts, px) - ox, edge(ts, py) - oy
        local w, h = edge(ts, px + 1) - edge(ts, px), edge(ts, py + 1) - edge(ts, py)
        local a, small = inside(C.sh, C.ms, x, y, w, h)
        if not a then return end
        if small and deep < 2 and U > 1 and w > 10 then     -- a tip in the middle of it: four smaller ones
            local there = true                     -- (until they're all there, this one does: a few pixels short at the tip)
            for j = 0, 1 do for i = 0, 1 do
                local X, Y = edge(ts / 2, px * 2 + i) - ox, edge(ts / 2, py * 2 + j) - oy
                local W, H = edge(ts / 2, px * 2 + i + 1) - ox - X, edge(ts / 2, py * 2 + j + 1) - oy - Y
                if inside(C.sh, C.ms, X, Y, W, H) then
                    local p = path(C, U / 2, px * 2 + i, py * 2 + j)
                    if p then local _, up = hold(P, p, now); there = there and up or false; if not up then late = late + 1 end
                    else there = false; want[#want + 1] = {C.S, C.r, U / 2, px * 2 + i, py * 2 + j, d = 0} end
                end
            end end
            if there then
                for j = 0, 1 do for i = 0, 1 do one(U / 2, ts / 2, px * 2 + i, py * 2 + j, deep + 1) end end
                return
            end
        end
        local p = path(C, U, px, py)
        if not p then want[#want + 1] = {C.S, C.r, U, px, py, d = (x + w / 2 - C.ms / 2) ^ 2 + (y + h / 2 - C.ms / 2) ^ 2}; return end
        local o, up = hold(P, p, now)
        if not (o and up) then late = late + 1; if not o then return end end
        if a == true then
            whole[o] = true
            if o.ru ~= 1 or o.rv ~= 1 then o.ru, o.rv = 1, 1; prim.set_repeat(o.n, 1, 1) end
            q.tint(o, fade, 255, 255, 255); q.put(o, geo.mx + x, geo.my + y, w, h)
        elseif up then
            for _, c in ipairs(a) do
                if nc >= CUTS then break end
                nc = nc + 1
                local e = P.cuts[nc]
                crop(e, p, c[1], c[2], geo.mx + (c[1] and x + w or x), geo.my + (c[2] and y + h or y), c[3], c[4], w, h)
                if fade < 255 then q.tint(e, fade, 255, 255, 255) end
            end
        end
    end
    each(C, ox, oy, ts, all, 0, function(px, py) one(C.U, ts, px, py, 0) end)
    for i = 0, PIECES do local o = P.pieces[i]; if o.on and not whole[o] then q.off(o) end end
    for i = nc + 1, P.nc or 0 do q.off(P.cuts[i]) end
    P.nc = nc
    V.missing, V.loading = #want, late
    if #want > 0 or late > 0 then P.short, V.redo = true, true elseif P.old then P.old = nil; M.old_off(ui) end
    if P.next then V.missing, V.redo = max(1, V.missing), true; if #want == 0 then return true end end      -- (the new view's pieces are being cut)
    -- the ones just outside: cut and loaded by the time you get there
    if q.in_focus() then
        each(C, ox, oy, ts, all, V.panning and 2 or 1, function(px, py)
            local x, y = edge(ts, px) - ox, edge(ts, py) - oy
            if edge(ts, px + 1) <= ox or edge(ts, py + 1) <= oy or x >= C.ms or y >= C.ms then
                local p = path(C, C.U, px, py)
                if p then hold(P, p, now) else want[#want + 1] = {C.S, C.r, C.U, px, py, d = 1000000 + x * x + y * y} end
            end
        end)
        q.next_zooms(want, 'square')
    end
    table.sort(want, function(a, b) return a.d < b.d end)
    DAT.want(want)
    return true
end
function M.old_off(ui) for i = 0, 161 do q.off(ui.tiles[i]); ui.tiles[i].pre = nil end V.front = {} end
function M.clear(ui)                               -- back to steps, or no map here
    local P = state[ui]
    if not (P and P.on) then return end
    for i = 0, PIECES do q.off(P.pieces[i]) end
    for i = 1, P.nc or 0 do q.off(P.cuts[i]) end
    P.nc, P.on, P.old, P.view, P.next, P.shown, P.x = 0, nil, nil, nil, nil, nil, nil
    V.placed = nil
end
function M.middle()                                -- are you in the very middle, across and down? (not where the map ends)
    local ui = q.ui()
    local P = ui and state[ui]
    if not (P and P.on) or V.manual or V.floor or V.free then return false, false end
    return P.midx, P.midy
end
---------------------------------------------------------------- everyone else
-- Where the game has somebody comes in small jumps, forward and at times back again (it corrects itself when the server says where they really
-- are). On the map they glide after it instead: a quarter of a second behind, never past it. Somebody new, or far from where they were, just appears there
local at = {}
function M.glide(key, x, y, now, slow)
    if q.set.pan == false then return x, y end
    local e = at[key]
    if not e or now - e.t > 1 or (x - e.x) ^ 2 + (y - e.y) ^ 2 > 400 then at[key] = {x = x, y = y, vx = 0, vy = 0, t = now}; return x, y end
    local dt = now - e.t
    if dt <= 0 then return e.x, e.y end
    e.t = now
    if e.x == x and e.y == y and e.vx == 0 and e.vy == 0 then return x, y end
    local w = 2 / (slow or 0.22)
    local k = w * dt
    local d = 1 / (1 + k + 0.48 * k * k + 0.235 * k * k * k)
    local cx, cy = e.x - x, e.y - y
    local ax, ay = (e.vx + w * cx) * dt, (e.vy + w * cy) * dt
    e.vx, e.vy = (e.vx - w * ax) * d, (e.vy - w * ay) * d
    e.x, e.y = x + (cx + ax) * d, y + (cy + ay) * d
    if abs(e.x - x) + abs(e.y - y) < 0.02 and abs(e.vx) + abs(e.vy) < 0.05 then e.x, e.y, e.vx, e.vy = x, y, 0, 0 end
    return e.x, e.y
end
function M.where(key) local e = at[key]; if e then return e.x, e.y end end
function M.forget() at = {} end
return M
end

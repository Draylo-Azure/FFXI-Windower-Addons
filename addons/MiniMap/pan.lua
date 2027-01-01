-- pan.lua - the map moves smoothly behind you. Part of MiniMap.
-- The map is made of square pieces. Before this it only ever moved a whole piece at a time: you walked across it, and then it jumped.
-- Here it goes along pixel by pixel. What sticks out over the map's outline is cut off while drawing: a picture can be shown from any
-- one of its corners, so a piece on the edge is drawn as a few strips from its corners that together fill just what's inside.
-- That takes the drawing engine that comes with MiniMap (Easel); drawn by Windower, or with //mmp pan off, it moves in steps as before.
return function(V, q)
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local DAT, SHAPES, prim = q.DAT, q.SHAPES, windower.prim
local PIECES, CUTS, SLABS = 239, 520, 700                      -- how many pictures there are for it
local WAIT = 0.12                                  -- a picture's time to load
local M = {}
local state = setmetatable({}, {__mode = 'k'})     -- per set of pictures (a new one when the map's made again)
function M.make(new_pic, ui)                           -- (with the map's other pictures: they lie under everything else)
    if not q.easel() then return end
    local P = {pieces = {}, cuts = {}, at = {}, n = 0}
    ui.panp, ui.panc = P.pieces, P.cuts
    for i = 0, PIECES do P.pieces[i] = new_pic() end
    for i = 1, CUTS do P.cuts[i] = new_pic() end
    if q.see() then                                -- see-through, and not square: the edge in slices (below), two pictures for each
        P.bands, P.slab, P.free, ui.pans = {}, {}, {}, {}
        for i = 1, SLABS do
            P.bands[i] = {a = new_pic(), b = new_pic()}
            P.free[i] = P.bands[i]
            ui.pans[i * 2 - 1], ui.pans[i * 2] = P.bands[i].a, P.bands[i].b
        end
    end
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
    local P = ui and state[ui]
    if not P then return false end
    if q.see() and not P.bands then V.remake = true; return false end      -- (it was solid, or square, when the pictures were made)
    return true
end
---------------------------------------------------------------- see-through, along the edge of a map that isn't square
-- The strips above lie over each other: fine when solid, but see-through each layer would show. So there a piece on the edge is
-- shown in slices that lie beside each other. A slice is a picture of its own, a few rows of the piece; from its top corner and from
-- its bottom corner it shows two bands, each as wide as the outline lets it be. They're made while you walk, a few at a time, in a folder
-- of this character's, and taken away when there are a great many.
local dir, serial, todo, bin, files = nil, 0, {}, {}, 0
local slabs = {}                                   -- per piece: {files = {}, used =}
local function le(n) return string.char(n % 256, floor(n / 256) % 256, floor(n / 65536) % 256, floor(n / 16777216) % 256) end
local function folder()
    if dir then return dir end
    dir = windower.addon_path .. 'data/maps/see_' .. (q.who() or 'x') .. '/'
    if windower.dir_exists(dir) then
        for _, n in ipairs(windower.get_dir and windower.get_dir(dir) or {}) do if n:find('%.tmp$') then bin[#bin + 1] = dir .. n end end      -- (left from last time)
    else windower.create_dir(dir) end
    serial = floor(os.time() % 1000000) * 1000     -- (never a name it had last time)
    return dir
end
local function slabs_of(p, turn)                   -- its slices, once they're all there
    local e = slabs[p]
    if not e then e = {p = p, files = {}, n = 0}; slabs[p] = e; todo[#todo + 1] = e end
    e.used = turn
    return e.done and e or nil
end
local function slice(e)                            -- makes the next one; true when it was the last
    if not e.data then
        local f = io.open(e.p, 'rb')
        local d = f and f:read('*a')
        if f then f:close() end
        local size = d and #d - 122 or 0
        local n = floor(math.sqrt(size / 4) + 0.5)
        if size <= 0 or n * n * 4 ~= size or n < 4 then e.bad = true; return true end
        e.data, e.w, e.rows, e.of = d, n, max(2, floor(n / 8)), floor(n / max(2, floor(n / 8)))
    end
    local n, m, k = e.w, e.rows, e.n
    local size = n * m * 4
    local head = e.data:sub(1, 122)
    head = 'BM' .. le(122 + size) .. head:sub(7, 18) .. le(n) .. le(m) .. head:sub(27, 34) .. le(size) .. head:sub(39)
    local at = 122 + (n - (k + 1) * m) * n * 4     -- (its rows are stored from the bottom up)
    serial = serial + 1
    local name = folder() .. serial .. '.tmp'
    local f = io.open(name, 'wb')
    if not f then e.bad = true; return true end
    f:write(head, e.data:sub(at + 1, at + size)); f:close()
    files = files + 1
    e.n = k + 1; e.files[e.n] = name
    if e.n >= e.of then e.done, e.data = true, nil; return true end
end
function M.work()                                  -- every frame, a little
    if #bin > 0 then for _ = 1, 2 do local n = table.remove(bin); if n then os.remove(n) end end end
    if #todo == 0 then return end
    if not DAT.may_save() then return end
    local stop = os.clock() + (M.hurry and 0.003 or 0.0008)
    repeat
        local e = todo[#todo]
        local t0 = os.clock()
        if e and slice(e) then table.remove(todo) end
        DAT.saved(os.clock() - t0, M.hurry)
    until #todo == 0 or os.clock() >= stop or not DAT.may_save()
    if files > 2400 then                           -- the ones not seen for longest go
        local l = {}
        for p, e in pairs(slabs) do if e.done then l[#l + 1] = e end end
        table.sort(l, function(a, b) return a.used < b.used end)
        for i = 1, floor(#l / 3) do
            slabs[l[i].p] = nil
            for _, n in ipairs(l[i].files) do bin[#bin + 1] = n end
            files = files - #l[i].files
        end
    end
end
local function hold_slabs(P, e, now)               -- all of a piece's slices in pictures: the pictures, and whether they're loaded
    local h = P.slab[e.p]
    if h and h.e ~= e then                         -- (its slices were made anew)
        for _, b in ipairs(h) do q.off(b.a); q.off(b.b); P.free[#P.free + 1] = b end
        P.slab[e.p], h = nil, nil
    end
    if not h then
        while #P.free < e.of do                    -- none left: the piece not used for longest gives up its own
            local best, key
            for k, o in pairs(P.slab) do if o.used ~= P.turn and (not best or o.used < best.used) then best, key = o, k end end
            if not best then return nil end
            P.slab[key] = nil
            for _, b in ipairs(best) do q.off(b.a); q.off(b.b); P.free[#P.free + 1] = b end
        end
        h = {e = e, since = now}
        for i = 1, e.of do
            local b = table.remove(P.free)
            h[i] = b
            q.skin(b.a, e.files[i]); q.skin(b.b, e.files[i])
        end
        P.slab[e.p] = h
    end
    h.used = P.turn
    return h, now - h.since >= WAIT
end
local function band(o, right, low, x, y, w, h, W, fade, H)   -- half a slice: from its top corner or its bottom one
    if w <= 0 or h <= 0 then q.off(o); return end
    local ru, rv = w / W, 0.5 * h / H
    if right then ru, w = -ru, -w end
    if low then rv, h = -rv, -h end
    if o.ru ~= ru or o.rv ~= rv then o.ru, o.rv = ru, rv; prim.set_repeat(o.n, ru, rv) end
    q.tint(o, fade, 255, 255, 255); q.put(o, x, y, w, h)
end
local BLANK = windower.addon_path .. 'img/blank.png'
local function hold(P, p, now, tex)                     -- the picture of a piece, loading or loaded: {o, loaded}
    local o = P.at[p]
    if not o then
        local free
        for i = 0, PIECES do local c = P.pieces[i]; if not c.hold then free = c; break elseif c.used ~= P.turn and (not free or c.used < free.used) then free = c end end
        if not free then return nil end
        if free.hold then P.at[free.hold] = nil; q.off(free) end
        o = free; o.hold, o.since = p, now
        P.at[p] = o
        q.skin(o, tex or p)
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
    if px < 0 or py < 0 or px * U >= 512 or py * U >= 512 then return '#' .. px .. ',' .. py, BLANK end      -- (past the map's end)
    local k = U * 1048576 + py * 1024 + px
    local p = C.paths[k]
    if not p then p = DAT.piece(C.S, C.r, U, px, py); C.paths[k] = p end
    return p
end
function M.config(ui, geo, U, wide)                -- a view: this map, that fine, so many map units across
    return {S = V.S, U = U, n = wide / U, all = 512 / U, sh = q.shape(), ms = floor(geo.ms), r = q.detail(V.S, U), paths = {}}
end
local function same(a, b) return a and a.S == b.S and a.U == b.U and a.sh == b.sh and a.ms == b.ms and a.r == b.r end
local function spot(C)                             -- where the view begins, in whole pixels
    local ts, all = C.ms / C.n, 512 / C.U
    local s, most = ts / C.U, max(0, floor(all * ts + 0.5) - C.ms)
    local ox, oy = floor(V.cx * s - C.ms / 2 + 0.5), floor(V.cy * s - C.ms / 2 + 0.5)
    if q.set.mid and not q.big() and not V.manual and most > 0 then return ox, oy, ts, all, true, true end      -- (always in the middle)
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
    -- (past the map's end only for what shows)
    for py = max(min(0, y0), y0 - room), min(max(all - 1, y1), y1 + room) do
        for px = max(min(0, x0), x0 - room), min(max(all - 1, x1), x1 + room) do fn(px, py) end
    end
end
local ends = {}
local function tips(sh, ms)                        -- where an outline reaches furthest left, right, up and down
    local k = sh .. ms
    if ends[k] then return ends[k] end
    local O, T, l, r = outline(sh, ms), {}, 0, 0
    for j = 0, ms - 1 do if O[j][1] < O[l][1] then l = j end; if O[j][2] > O[r][2] then r = j end end
    if O[l][1] < O[max(0, l - 8)][1] then T[#T + 1] = {O[l][1], l} end          -- (a flat side has none)
    if O[r][2] > O[max(0, r - 8)][2] then T[#T + 1] = {O[r][2] - 1, r} end
    for _, j in ipairs({0, ms - 1}) do if O[j][2] - O[j][1] < 24 then T[#T + 1] = {(O[j][1] + O[j][2]) / 2, j} end end
    ends[k] = T
    return T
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
    local U, wide = q.zoom()
    if q.shape() == 'square' or q.big() then while wide / U >= 2 do U = U * 2 end end      -- fewer and bigger pieces: that's fewer files to make and to read
    local C = M.config(ui, geo, U, wide)
    if same(P.view, C) then C = P.view; P.next = nil else
        -- another zoom, shape or size: the view there is stays (and goes on moving) until the new one is all there
        if same(P.next, C) then C = P.next else P.next = C end
        C.n = wide / C.U
        local ox, oy, ts, all = spot(C)
        local want, ready = {}, true
        each(C, ox, oy, ts, all, 0, function(px, py)
            local a = inside(C.sh, C.ms, edge(ts, px) - ox, edge(ts, py) - oy, edge(ts, px + 1) - edge(ts, px), edge(ts, py + 1) - edge(ts, py))
            if a then
                local p, tex = path(C, C.U, px, py)
                if p then local _, up = hold(P, p, now, tex); if not up then ready = false end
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
    C.n = max(C.sh == 'square' and 1 or 0, min(11, wide / C.U))                      -- (zooming out, until the bigger pieces are there: no more of the small ones than there are pictures)
    local ox, oy, ts, all, fx, fy = spot(C)
    V.U, V.n, V.tx, V.ty, V.placed, V.later = C.U, C.n, ox / ts, oy / ts, true, nil
    P.midx, P.midy = fx, fy
    if P.x == ox and P.y == oy and P.shown == C and P.sn == C.n and not P.short and P.mx == geo.mx and P.my == geo.my and P.fade == q.set.fade and not (how == 'move' or how == 'fill') then return true end
    P.sn = C.n
    P.x, P.y, P.shown, P.mx, P.my, P.fade, P.short = ox, oy, C, geo.mx, geo.my, q.set.fade, false
    DAT.used(C.S)
    local want, late, nc, whole = {}, 0, 0, {}
    local fade = floor(255 * (q.big() and 100 or q.set.fade) / 100)
    local see = P.bands and fade < 255 and C.sh ~= 'square'
    local function sliced(p, x, y, w, h)           -- (see-through) a piece on the edge, in slices. False: not there yet
        local e = slabs_of(p, P.turn)
        if not e then return false end
        local H, up = hold_slabs(P, e, now)
        if not up then return false end
        local O = outline(C.sh, C.ms)
        for i = 1, e.of do
            for half = 0, 1 do
                local k = (i - 1) * 2 + half
                local y0, y1 = floor(k * h / (e.of * 2) + 0.5), floor((k + 1) * h / (e.of * 2) + 0.5)
                local whole = y1 - y0
                if half == 0 then y1 = min(y1, C.ms - y) else y0 = max(y0, -y) end      -- (over the top or the bottom of the map)
                local o = O[y + floor((y0 + y1) / 2)]
                local a, b = 0, 0
                if o and y + y0 >= 0 and y + y1 <= C.ms and y1 > y0 then a, b = max(0, o[1] - x), min(w, o[2] - x) end
                local right = a > 0 and b >= w
                if a > 0 and b < w then b = 0 end  -- (both sides at once, at a tip: leave that sliver out)
                local pic = half == 0 and H[i].a or H[i].b
                local wd = right and w - a or b
                if b <= a then wd = 0 end
                band(pic, right, half == 1, geo.mx + (right and x + w or x), geo.my + y + (half == 1 and y1 or y0), wd, y1 - y0, w, fade, whole)
            end
        end
        H.shown = P.turn
        return true
    end
    local function one(U, ts, px, py, deep)
        local x, y = edge(ts, px) - ox, edge(ts, py) - oy
        local w, h = edge(ts, px + 1) - edge(ts, px), edge(ts, py + 1) - edge(ts, py)
        local a, small = inside(C.sh, C.ms, x, y, w, h)
        if not a then return end
        if small and deep < 2 and U > 1 and w > 10 and px >= 0 and py >= 0 and px * U < 512 and py * U < 512 then     -- a tip in the middle of it: four smaller ones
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
        if see and a ~= true then
            local p = path(C, U, px, py)
            if p and tostring(p):sub(1, 1) ~= '#' then
                if sliced(p, x, y, w, h) then return end
                if not slabs[p].bad then late = late + 1 end
            end
        end
        local p, tex = path(C, U, px, py)
        if not p then want[#want + 1] = {C.S, C.r, U, px, py, d = (x + w / 2 - C.ms / 2) ^ 2 + (y + h / 2 - C.ms / 2) ^ 2}; return end
        local o, up = hold(P, p, now, tex)
        if not (o and up) then late = late + 1; if not o then return end end
        if a == true then
            whole[o] = true
            if o.ru ~= 1 or o.rv ~= 1 then o.ru, o.rv = 1, 1; prim.set_repeat(o.n, 1, 1) end
            q.tint(o, fade, 255, 255, 255); q.put(o, geo.mx + x, geo.my + y, w, h)
        elseif up then
            if see then                            -- until the slices are there: the biggest part that's in one piece
                local best
                for _, c in ipairs(a) do if not best or c[3] * c[4] > best[3] * best[4] then best = c end end
                a = {best}
            end
            for _, c in ipairs(a) do
                if nc >= CUTS then break end
                nc = nc + 1
                local e = P.cuts[nc]
                crop(e, tex or p, c[1], c[2], geo.mx + (c[1] and x + w or x), geo.my + (c[2] and y + h or y), c[3], c[4], w, h)
                if fade < 255 then q.tint(e, fade, 255, 255, 255) end
            end
        end
    end
    each(C, ox, oy, ts, all, 0, function(px, py) one(C.U, ts, px, py, 0) end)
    for i = 0, PIECES do local o = P.pieces[i]; if o.on and not whole[o] then q.off(o) end end
    for i = nc + 1, P.nc or 0 do q.off(P.cuts[i]) end
    P.nc = nc
    M.hurry = see and late > 0
    for _, H in pairs(P.slab or {}) do             -- slices of what isn't on the edge any more
        if H.shown and H.shown ~= P.turn then H.shown = nil; for _, b in ipairs(H) do q.off(b.a); q.off(b.b) end end
    end
    V.missing, V.loading = #want, late
    if #want > 0 or late > 0 then P.short, V.redo = true, true elseif P.old then P.old = nil; M.old_off(ui) end
    if P.next then V.missing, V.redo = max(1, V.missing), true; if #want == 0 then return true end end      -- (the new view's pieces are being cut)
    -- the ones just outside: cut and loaded by the time you get there
    if q.in_focus() then
        each(C, ox, oy, ts, all, V.panning and 2 or 1, function(px, py)
            local x, y = edge(ts, px) - ox, edge(ts, py) - oy
            local near = V.panning and 130 or 45          -- (pixels: a few seconds' walk)
            if (edge(ts, px + 1) <= ox or edge(ts, py + 1) <= oy or x >= C.ms or y >= C.ms)
                and edge(ts, px + 1) > ox - near and edge(ts, py + 1) > oy - near and x < C.ms + near and y < C.ms + near then
                local p, tex = path(C, C.U, px, py)
                if p then
                    hold(P, p, now, tex)
                    if see and not tex then local e = slabs_of(p, P.turn); if e then hold_slabs(P, e, now) end end
                else want[#want + 1] = {C.S, C.r, C.U, px, py, d = 1000000 + x * x + y * y} end
            end
        end)
        -- and the smaller ones a tip needs, before one gets there (its outermost points, and a little round them)
        if C.sh ~= 'square' and C.U > 1 and ts > 10 then
            local seen = {}
            for _, t in ipairs(tips(C.sh, C.ms)) do
                for dy = -10, 10, 20 do for dx = -10, 10, 20 do
                    local px, py = floor((t[1] + dx + ox) / ts), floor((t[2] + dy + oy) / ts)
                    if not seen[py * 1024 + px] and px >= 0 and py >= 0 and px < all and py < all then
                        seen[py * 1024 + px] = true
                        for j = 0, 1 do for i = 0, 1 do
                            local p = path(C, C.U / 2, px * 2 + i, py * 2 + j)
                            if p then hold(P, p, now) else want[#want + 1] = {C.S, C.r, C.U / 2, px * 2 + i, py * 2 + j, d = 500000} end
                        end end
                    end
                end end
            end
        end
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
    for _, H in pairs(P.slab or {}) do H.shown = nil; for _, b in ipairs(H) do q.off(b.a); q.off(b.b) end end
    P.nc, P.on, P.old, P.view, P.next, P.shown, P.x = 0, nil, nil, nil, nil, nil, nil
    V.placed = nil
end
function M.middle()                                -- are you in the very middle, across and down? (not where the map ends)
    local ui = q.ui()
    local P = ui and state[ui]
    if not (P and P.on) or V.manual or V.floor or V.free then return false, false end
    return P.midx, P.midy
end
function M.at()                                    -- where the view begins, in pixels; nil when the map isn't moving this way
    local ui = q.ui()
    local P = ui and state[ui]
    if P and P.on then return P.x, P.y end
end
---------------------------------------------------------------- everyone else
-- Where the game has somebody comes in small jumps, forward and at times back again (it corrects itself when the server says where they really
-- are). On the map they glide after it instead: a quarter of a second behind, never past it. Somebody new, or far from where they were, just appears there
local at = {}
function M.glide(key, x, y, now, slow)
    if q.set.pan == false then return x, y end
    local e = at[key]
    if not e or now - e.t > 1 or (x - e.x) ^ 2 + (y - e.y) ^ 2 > 400 then at[key] = {x = x, y = y, tx = x, ty = y, vx = 0, vy = 0, t = now}; return x, y end
    e.tx, e.ty, e.slow = x, y, slow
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
function M.follow(key, now) local e = at[key]; if e then return M.glide(key, e.tx, e.ty, now, e.slow) end end      -- on towards where they were last seen
function M.where(key) local e = at[key]; if e then return e.x, e.y end end
function M.forget() at = {} end
return M
end

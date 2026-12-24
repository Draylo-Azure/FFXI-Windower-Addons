-- gui.lua - the window's drawing: boxes, borders and words, and which of them the mouse is on. Part of DressUpPlus,
-- taken from Anon and RoePlus (Draylo). The addon describes the window in layout units; this draws it at any size.
-- A window with pictures (from JobChangePlus) sets W.pictures and W.strips: how many pictures and plain faces it needs.
--
-- What Windower does with new things on the screen (found from recordings, frame by frame, with SynergyPlus), and what this does about it:
--   * a new text can be nonsense the first time it's drawn   -> made far off the screen, first empty, then a dot, then with its background
--   * words need a few frames before they show               -> the whole window is drawn off the screen first and then moved, finished
--   * a picture is a white box until its file has been read  -> it's given the file first and only shown some frames later
--   * changes to pictures show one frame before texts        -> pictures are always changed a frame after the texts
--   * a measured size can be an old one (a game window in the background) -> one that can't be right is never used (DressUpPlus 0.13.2)
--   * commands and keys can come in the middle of a frame    -> opening and closing only happen at the start of a frame (W.tick)
--   gui.draw = function(d) ... end   d.fill, d.lab, d.hit, d.button; returns {w, h, x, y, k, bg, bcol, bw, top}
local texts = require('texts')
local U, W = {}, {}
function U.clamp(v, a, b) return math.max(a, math.min(b, v)) end
function U.round(v) return math.floor(v + 0.5) end
function U.mix(a, b, t)
    return {U.round(a[1] + (b[1] - a[1]) * t), U.round(a[2] + (b[2] - a[2]) * t), U.round(a[3] + (b[3] - a[3]) * t)}
end
function U.inside(g, x, y) return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
local CW = {26,29,47,65,57,90,75,27,34,34,54,57,29,32,29,41,57,57,57,57,57,57,57,57,57,57,29,29,57,57,57,48,90,69,67,64,74,56,55,72,77,33,33,66,56,94,81,80,63,80,66,55,58,76,65,97,67,62,58,33,41,33,57,41,36,60,63,51,63,59,39,56,66,31,31,62,31,98,66,62,63,63,45,50,43,66,57,86,58,57,49,39,55,39,57}
function U.width(s, size)
    local n = 0
    for i = 1, #s do n = n + (CW[s:byte(i) - 31] or 57) end
    return n / 100 * size * 4 / 3 * 1.06
end
function U.cut(s, size, w)                       -- shortened to fit
    if U.width(s, size) <= w then return s end
    while #s > 1 and U.width(s .. '..', size) > w do s = s:sub(1, -2) end
    return (s:gsub('[%s,.]+$', '')) .. '..'
end

-- Every change to a Windower text costs something, even when it changes nothing, so each object remembers
-- what it was last told and skips a call that would change nothing.
local FAST = {'text', 'size', 'font', 'pos', 'path', 'alpha', 'color', 'pad', 'bg_color', 'bg_alpha', 'stroke_alpha'}
local function fast(o)
    for _, n in ipairs(FAST) do
        local orig = o[n]
        if orig then
            local key = '_c_' .. n
            rawset(o, n, function(self, a, b, c)
                if a == nil then return orig(self) end
                local k = c ~= nil and (tostring(a) .. ',' .. tostring(b) .. ',' .. tostring(c))
                    or (b ~= nil and (tostring(a) .. ',' .. tostring(b)) or a)
                if rawget(self, key) == k then return end
                rawset(self, key, k)
                return orig(self, a, b, c)
            end)
        end
    end
    local show, hide = o.show, o.hide
    rawset(o, 'show', function(self) if rawget(self, '_c_vis') ~= true then rawset(self, '_c_vis', true); show(self) end end)
    rawset(o, 'hide', function(self) if rawget(self, '_c_vis') ~= false then rawset(self, '_c_vis', false); hide(self) end end)
    o:hide()
    return o
end
local FAR = 6000                                 -- how far off the screen things are measured
local function label()
    return fast(texts.new('', {pos = {x = -FAR, y = 0},
        text = {font = 'Segoe UI', size = 10, alpha = 255, red = 240, green = 240, blue = 240,
            stroke = {width = 1, alpha = 170, red = 0, green = 0, blue = 0}},
        bg = {visible = false, alpha = 0}, flags = {draggable = false, bold = true}, padding = 0}))
end
local SLABS, LABELS = 150, 90                    -- (a window that needs more sets W.most)
-- Text is drawn above every picture, so a window's background has holes where its pictures are, with a plain face behind them.
local images
local function pic()
    images = images or require('images')
    return fast(images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false}))
end
-- a picture's file: shown only once it has been read
local function give(o, path)
    if rawget(o, 'file') == path then return end
    o:hide(); rawset(o, 'file', path); rawset(o, 'from', W.frame + 4)
    o:path(path)
end
local function read(o) return W.frame >= (rawget(o, 'from') or 0) end
local function minus(r, holes)                   -- a rectangle minus the holes in it, as a few rectangles
    local ys, hs = {r.y, r.y + r.h}, {}
    for _, h in ipairs(holes) do
        if h.x < r.x + r.w and h.x + h.w > r.x and h.y < r.y + r.h and h.y + h.h > r.y then
            hs[#hs + 1] = h
            ys[#ys + 1] = math.max(r.y, h.y); ys[#ys + 1] = math.min(r.y + r.h, h.y + h.h)
        end
    end
    if #hs == 0 then return {r} end
    table.sort(ys)
    local out = {}
    for i = 1, #ys - 1 do
        local y0, y1 = ys[i], ys[i + 1]
        if y1 > y0 then
            local cuts = {}
            for _, h in ipairs(hs) do if h.y < y1 and h.y + h.h > y0 then cuts[#cuts + 1] = h end end
            table.sort(cuts, function(a, b) return a.x < b.x end)
            local x = r.x
            for _, h in ipairs(cuts) do
                if h.x > x then out[#out + 1] = {x = x, y = y0, w = h.x - x, h = y1 - y0} end
                x = math.max(x, h.x + h.w)
            end
            if x < r.x + r.w then out[#out + 1] = {x = x, y = y0, w = r.x + r.w - x, h = y1 - y0} end
        end
    end
    return out
end-- Windower draws text above pictures, and newer text above older text. So the window's background is made
-- of text objects ("slabs": invisible characters on a coloured background), made when it opens, which puts
-- it above other addons' text.
local function slab()
    return fast(texts.new('', {pos = {x = -FAR, y = 0},
        text = {font = 'Consolas', size = 1, alpha = 0, red = 0, green = 0, blue = 0,
            stroke = {width = 0, alpha = 0, red = 0, green = 0, blue = 0}},
        bg = {visible = false, alpha = 255, red = 0, green = 0, blue = 0}, flags = {draggable = false}, padding = 0}))
end
local fresh = {}
local function settle(o, what)                   -- what: 'words', 'slab' or 'probe'
    fresh[#fresh + 1] = {o = o, n = 0, what = what}
    return o
end
local function fresh_tick()                      -- each frame. True while some aren't ready
    local left = {}
    for _, d in ipairs(fresh) do
        if not rawget(d.o, 'gone') then
            d.n = d.n + 1
            if d.n == 2 then d.o:show() elseif d.n == 6 then d.o:text('.') end
            if d.n >= 10 then
                if d.what ~= 'words' then d.o:bg_visible(true) end
                if d.what == 'probe' then rawset(d.o, 'ready', true) else d.o:hide() end
            else left[#left + 1] = d end
        end
    end
    fresh = left
    return #fresh > 0
end
local function kill(o) if not rawget(o, 'gone') then rawset(o, 'gone', true); o:destroy() end end
-- A slab's size comes from invisible characters, and how wide the game really draws them isn't known ahead.
-- So each size is drawn by a guess, measured, and corrected by a character or two until it's exact; the answer
-- is kept (FIT), so it's worked out once per size.
local FIT = {}
local function fit(w, h)
    local key = w .. ',' .. h
    local f = FIT[key]
    if f then return f, key end
    local m = W.sm or {cw = 1, lh = 2, step = 2}
    local pad, lines = math.max(0, math.ceil((h - m.lh) / 2)), 1
    local most = math.max(0, math.min(math.floor((h - m.lh) / 2), math.floor((w - (w >= 12 and 8 or 4)) / 2)))
    for p = most, math.max(0, most - 8), -1 do   -- the widest padding that leaves whole lines of characters
        local rest = h - m.lh - 2 * p
        if rest >= 0 and rest % m.step == 0 then pad, lines = p, rest / m.step + 1; break end
    end
    f = {w = w, h = h, pad = pad, lines = lines, n = math.max(1, math.floor((w - pad * 2) / m.cw + 0.5)), v = 0, tries = 0, at = W.frame or 0}
    if W.sm then FIT[key] = f end
    return f, key
end
-- heights come in steps (usually every second pixel): the nearest one that can be drawn, not taller than asked
local function fit_h(h)
    local m = W.sm
    if not m or h < m.lh then return h end
    for d = 0, 3 do
        for p = 0, 3 do local r = h - d - m.lh - 2 * p; if r >= 0 and r % m.step == 0 then return h - d end end
    end
    return h
end
local function slab_put(o, x, y, w, h, c, a)
    x, y, w, h = U.round(x), U.round(y), U.round(w), U.round(h)
    if w < 1 or h < 1 then rawset(o, 'fit', nil); o:hide(); return end
    local f, key = fit(w, h)
    rawset(o, 'fit', f)
    if rawget(o, 'key') ~= key .. ':' .. f.v then
        rawset(o, 'key', key .. ':' .. f.v)
        local line = f.n >= 2 and ('.' .. (' '):rep(f.n - 2) .. '.') or '.'
        local t = {}
        for i = 1, f.lines do t[i] = line end
        o:pad(f.pad); o:text(table.concat(t, '\n'))
    end
    o:bg_color(c[1], c[2], c[3]); o:bg_alpha(a); o:pos(x, y); o:show()
end
-- measure what was drawn and correct it; true while something is still being worked out
local function fit_check(list)
    local busy, changed, seen = false, false, {}
    for _, o in ipairs(list) do
        local f = rawget(o, 'fit')
        if f and not f.ok and rawget(o, '_c_vis') and not seen[f] then
            seen[f], busy = true, true
            if W.frame - f.at >= (W.late_sizes and 9 or 2) then
                local got = o:extents()
                if got and got > 0 and not W.sm.pads then got = got + f.pad * 2 end
                local guess = f.n * W.sm.cw + f.pad * 2
                if got and got > 0 and math.abs(got - guess) > math.max(5, guess * 0.06) then
                    -- that's the size of something this object was before, not of this: ask again later, and take more time from now on
                    W.late_sizes = true
                    if W.frame - f.at > 60 then f.ok = true end      -- (the guess is at most a pixel or two off)
                elseif got and got > 0 then
                    local off = f.w - got
                    if not f.best or math.abs(off) < math.abs(f.best[1]) then f.best = {off, f.n} end
                    f.tries = f.tries + 1
                    if math.abs(off) < 0.5 or f.tries >= 5 then
                        f.ok = true
                        if f.n ~= f.best[2] then f.n, f.v, changed = f.best[2], f.v + 1, true end
                    else
                        local by = off / W.sm.cw
                        by = by > 0 and math.max(1, math.floor(by + 0.5)) or math.min(-1, -math.floor(-by + 0.5))
                        f.n, f.v, f.at, changed = math.max(1, f.n + by), f.v + 1, W.frame, true
                    end
                end
            end
        end
    end
    if changed then W.dirty = true end
    return busy
end

W.open, W.widths, W.high, W.frame, W.settled = false, {}, {}, 0, 0
-- Everything a window is made of is one set. A set is made a few pieces a frame, off the screen (W.new), drawn there (W.staged), and
-- then takes the place of the one on the screen, which goes a few frames later (retired).
local retired = {}
local function adopt(q)
    W.objs, W.slabs, W.labels, W.faces, W.big, W.small, W.ghost = q.objs, q.slabs, q.labels, q.faces, q.big, q.small, q.ghost
    W.spin = nil
end
local function texts_off() for _, l in ipairs({W.slabs or {}, W.labels or {}, {W.ghost}}) do for _, o in ipairs(l) do o:hide() end end end
local function spin_off()
    if not W.spin then return end
    for _, o in ipairs(W.spin.all) do o:hide() end
    W.spin.wait, W.spin.on, W.spin.off, W.spin.stop = {}, nil, nil, nil
end
local function pics_off() spin_off(); for _, l in ipairs({W.faces or {}, W.big or {}, W.small or {}}) do for _, o in ipairs(l) do o:hide() end end end
local function drop(objs) for _, o in ipairs(objs or {}) do kill(o) end end
local function retire(all)
    for i = #retired, 1, -1 do
        local q = retired[i]
        q.left = q.left - 1
        if all or q.left <= 0 then drop(q.objs); table.remove(retired, i)
        elseif q.left == 3 then for _, o in ipairs(q.objs) do o:hide() end end
    end
end
function W.destroy()                             -- all of it, now (the addon is going)
    retire(true)
    if W.new then drop(W.new.objs) end
    if W.staged then drop(W.old.objs) end
    drop(W.objs); drop(W.probes)
    adopt({})
    W.new, W.staged, W.old, W.probes, W.parked, W.closing = nil, nil, nil, nil, nil, nil
    W.hits, W.geo, W.stage, W.later, W.pending, W.late = nil, nil, nil, nil, nil, nil
    W.revealed, W.drag, W.press, W.pull, W.hover, W.ghosting = false, nil, nil, nil, nil, false
end
local function begin()
    W.new = {objs = {}, slabs = {}, labels = {}, left = {}}
    local q = W.new
    local function keep(o) q.objs[#q.objs + 1] = o; return o end
    local function add(l, n, f) for _ = 1, n do q.left[#q.left + 1] = {l, f} end end
    if W.pictures then                           -- in this order: faces, then the big one (two: the new one covers the old), then the small ones
        q.faces, q.big, q.small = {}, {}, {}
        add(q.faces, W.strips, function() return keep(pic()) end)
        add(q.big, 2, function() return keep(pic()) end)
        add(q.small, W.pictures, function() return keep(pic()) end)
    end
    add(q, 1, function() return keep(settle(slab(), 'slab')) end)
    add(q.slabs, W.most or SLABS, function() return keep(settle(slab(), 'slab')) end)
    add(q.labels, LABELS, function() return keep(settle(label(), 'words')) end)
    q.at = 0
    if not W.sm and not W.probes then            -- how big a slab's characters are: measured once
        W.probes = {settle(slab(), 'probe'), settle(slab(), 'probe'), settle(slab(), 'probe')}
    end
end
local function make_some()
    local q = W.new
    for _ = 1, 60 do
        local m = q.left[q.at + 1]
        if not m then break end
        q.at = q.at + 1
        if m[1] == q then q.ghost = m[2]() else m[1][#m[1] + 1] = m[2]() end
    end
    if q.at < #q.left or #fresh > 0 then return end        -- (all made, and all ready)
    W.new = nil
    if W.revealed and W.objs then
        W.old = {objs = W.objs}
        W.staged = true
    else drop(W.objs) end
    adopt(q)
    W.made_at = os.clock()
    if W.pending then W.shown, W.pending = W.pending, nil end
    W.late, W.later, W.settled, W.placed, W.swap_by = nil, nil, 0, nil, W.frame + 90
    W.layout()
end
-- Making the window's pieces again puts it above every other text, but a new text can make the screen flash. So that's only
-- done when another window has come up since they were made, or after a while (another addon may have been loaded).
function W.newer() return true end               -- (set by DressUpPlus.lua: another addon's window came up since then)
function W.other() return nil end                -- (and when the other window of this addon was made, while it's open)
function W.stale()
    local t = W.made_at
    return not t or os.clock() - t > 900 or (W.other() or t) > t or W.newer(t)
end
-- to the front: the same again, as the newest text on the screen
function W.raise()
    if not W.open or not W.objs or not W.revealed or W.ghosting or W.staged or W.new or not W.stale() then return end
    begin()
end
function W.swap()                                -- it's ready
    if not W.staged then return end
    local old = W.old
    W.old, W.staged = nil, nil
    W.layout()
    old.left = 6
    retired[#retired + 1] = old
end
function W.show()
    if W.open then W.raise(); return end
    W.open, W.hover, W.born, W.placed, W.settled, W.dirty, W.revealed = true, nil, os.clock(), nil, 0, true, false
    W.closing = nil
end
-- closed: the pieces stay for a while, so opening it again is quick
function W.close()
    if not W.open then return end
    W.open, W.closing, W.revealed, W.ghosting = false, 0, false, false
    W.drag, W.press, W.pull, W.hover, W.geo, W.hits, W.holes = nil, nil, nil, nil, nil, nil, nil
end
local function closing(now)
    W.closing = W.closing + 1
    if W.closing == 1 then
        if W.new then drop(W.new.objs); W.new = nil end
        if W.staged then drop(W.objs); W.objs = nil; local o = W.old.objs; for _, x in ipairs(o) do x:hide() end; retired[#retired + 1] = {objs = o, left = 3}; adopt({}); W.old, W.staged = nil, nil end
        W.later, W.late, W.pending = nil, nil, nil
        texts_off()
    else
        pics_off(); retire(true)
        W.closing, W.parked = nil, now
    end
end

function W.layout()
    if not W.open or not W.objs or not W.slabs or W.ghosting then return end
    W.dirty = false
    local fills, labs, hits, faces, small, big = {}, {}, {}, {}, {}, nil
    local d, part = {}, 2
    -- what's drawn from here on: 2 = there on every page, 3 = the page. Each has pieces of its own, so going to another page leaves the
    -- rest of the window alone (until 0.52.1 everything moved up by some pieces and was drawn again, and the game stood still for it)
    function d.part(n) part = n end
    function d.fill(x, y, w, h, c, inset) fills[#fills + 1] = {x = x, y = y, w = w, h = h, c = c, inset = inset, part = part} end
    function d.lab(x, y, s, size, col, how) if s ~= '' then labs[#labs + 1] = {x = x, y = y, s = s, size = size, col = col, how = how or 'l', part = part} end end
    function d.hit(x, y, w, h, name, act, tip, pull) hits[#hits + 1] = {x = x, y = y, w = w, h = h, name = name, act = act, tip = tip, pull = pull} end
    function d.face(x, y, w, h, c, hole) faces[#faces + 1] = {x = x, y = y, w = w, h = h, c = c, hole = hole} end     -- a plain picture; hole: the background opens there
    function d.pic(x, y, z, path, alpha) small[#small + 1] = {x = x, y = y, w = z, h = z, path = path, alpha = alpha or 255} end
    function d.big(x, y, w, h) big = {x = x, y = y, w = w, h = h} end
    function d.over(name) return W.hover == name end
    local f = W.draw(d)
    local w, h, k, bg, bcol, bw = f.w, f.h, f.k, f.bg, f.bcol, f.bw
    local ws = windower.get_windower_settings()
    local function px(v) return U.round(v * k) end
    local X0 = U.round(U.clamp(f.x, 0, math.max(0, ws.ui_x_res - w * k)))
    local Y0 = U.round(U.clamp(f.y, 0, math.max(0, ws.ui_y_res - h * k)))
    W.geo = {x = X0, y = Y0, w = px(w), h = fit_h(px(h))}
    W.bcol = bcol
    local away = not W.revealed or W.staged       -- getting ready, off the screen
    local hide = away and FAR or 0
    local n, now_part, parts = 0, 1, {{}, {}, {}}
    local holes = {}
    for _, q in ipairs(W.cover or {}) do holes[#holes + 1] = q end
    local function block(r, c)
        local function one(y, hh) n = n + 1; local l = parts[now_part]; l[#l + 1] = {r.x - hide, y, r.w, hh, c} end
        local short = fit_h(r.h)
        if short == r.h or not W.sm then one(r.y, r.h)
        elseif short < 1 or r.h < W.sm.lh then one(r.y, W.sm.lh)
        else one(r.y, short); one(r.y + r.h - short, short) end       -- not a height that can be drawn: two that overlap
    end
    local function rect(r) local x, y = X0 + px(r.x), Y0 + px(r.y); return {x = x, y = y, w = math.max(1, X0 + px(r.x + r.w) - x), h = math.max(1, Y0 + px(r.y + r.h) - y)} end
    W.holes = {}
    for _, q in ipairs(faces) do if q.hole then local r = rect(q); holes[#holes + 1], W.holes[#W.holes + 1] = r, r end end
    local function put(r, c)
        if #holes == 0 then return block(r, c) end
        for _, q in ipairs(minus(r, holes)) do block(q, c) end
    end
    local top = px(f.top)
    if #holes > 0 then                           -- only the rim of it: nothing of the border's colour near the holes
        local m = bw + 4
        holes[#holes + 1] = {x = X0 + m, y = Y0 + m, w = W.geo.w - m * 2, h = W.geo.h - m * 2}
        put({x = X0, y = Y0, w = W.geo.w, h = W.geo.h}, bcol)
        holes[#holes] = nil
    else put({x = X0, y = Y0, w = W.geo.w, h = W.geo.h}, bcol) end
    put({x = X0 + bw, y = Y0 + bw, w = W.geo.w - bw * 2, h = W.geo.h - bw * 2}, bg)
    put({x = X0 + bw, y = Y0 + bw, w = W.geo.w - bw * 2, h = top - bw}, f.bar)
    for _, f in ipairs(fills) do
        local r = rect(f)
        if f.inset then local b = math.max(1, px(f.inset)); r = {x = r.x + b, y = r.y + b, w = r.w - b * 2, h = r.h - b * 2} end
        now_part = f.part
        put(r, f.c)
    end
    W.used = {n, #labs, #faces, #small}
    -- where the pieces of each part begin: with some to spare, so they stay where they are. Not enough pieces for that: one after another
    local function places(sizes, most, keep, spare)
        keep[1] = 0
        for i = 2, #sizes do keep[i] = math.max(keep[i] or 0, keep[i - 1] + sizes[i - 1] + ((keep[i] or 0) < keep[i - 1] + sizes[i - 1] and spare or 0)) end
        if keep[#sizes] + sizes[#sizes] <= most then return keep end
        local tight = {0}
        for i = 2, #sizes do keep[i] = nil; tight[i] = tight[i - 1] + sizes[i - 1] end
        return tight
    end
    W.slab_at, W.lab_at = W.slab_at or {}, W.lab_at or {}
    local from, used = places({#parts[1], #parts[2], #parts[3]}, #W.slabs, W.slab_at, 10), {}
    for i, l in ipairs(parts) do
        for k, q in ipairs(l) do local o = W.slabs[from[i] + k]; if o then used[from[i] + k] = true; slab_put(o, q[1], q[2], q[3], q[4], q[5], 255) end end
    end
    for i, o in ipairs(W.slabs) do if not used[i] then o:hide() end end
    W.stage = big and rect(big)
    local function pictures()                    -- (a hole's face goes on a little under the background, so no gap can show)
        if not W.faces then return end
        for i, o in ipairs(W.faces) do
            local q = faces[i]
            if q and not away then local r, m = rect(q), q.hole and 2 or 0; o:color(q.c[1], q.c[2], q.c[3]); o:pos(r.x - m, r.y - m); o:size(r.w + m * 2, r.h + m * 2); o:show() else o:hide() end
        end
        local used, who = {}, {}                 -- one that already has the file, if there is one
        for i, q in ipairs(small) do for _, o in ipairs(W.small) do if not used[o] and rawget(o, 'file') == q.path then used[o], who[i] = true, o; break end end end
        for i, q in ipairs(small) do
            if not who[i] then
                local best
                for _, o in ipairs(W.small) do if not used[o] and (not best or (rawget(o, 'at') or 0) < (rawget(best, 'at') or 0)) then best = o end end
                if best then used[best], who[i] = true, best; give(best, q.path) end
            end
        end
        W.reading = nil
        for i, q in ipairs(small) do
            local o = who[i]
            if o then
                rawset(o, 'at', W.frame)
                local r, ok = rect(q), read(o)
                o:alpha(q.alpha); o:pos(r.x, r.y); o:size(r.w, r.h)
                if ok and not away then o:show() else o:hide() end
                if not ok then W.reading = math.max(W.reading or 0, rawget(o, 'from')) end
            end
        end
        for _, o in ipairs(W.small) do if not used[o] then o:hide() end end
        if W.shown then give(W.big[1], W.shown) end
        if W.stage and not away and W.shown and read(W.big[1]) then W.big[1]:pos(W.stage.x, W.stage.y); W.big[1]:size(W.stage.w, W.stage.h); W.big[1]:show()
        else W.big[1]:hide() end
        if W.shown and not read(W.big[1]) then W.reading = math.max(W.reading or 0, rawget(W.big[1], 'from')) end
        if not W.pending then W.big[2]:hide() end
        W.late = nil
    end
    if away then W.later = nil; pictures() else W.later = pictures end
    -- words: placed by their measured size; one not measured yet is placed by a guess for a frame
    W.placed = {}
    local words = {{}, {}}
    for _, l in ipairs(labs) do local q = words[l.part - 1]; q[#q + 1] = l end
    from = places({#words[1], #words[2]}, #W.labels, W.lab_at, 3)
    labs = {}
    for i, l in ipairs(words) do for k, q in ipairs(l) do labs[from[i] + k] = q end end
    for i, o in ipairs(W.labels) do
        local l = labs[i]
        if l then
            local fs = math.max(6, U.round(l.size * k))
            o:size(fs); o:text(l.s); o:color(l.col[1], l.col[2], l.col[3])
            local key = fs .. '|' .. l.s
            local m = W.widths[key]
            local lw = m and m[1] or U.width(l.s:match('^[^\n]*'), fs)
            local lh = m and m[2] or W.high[fs] or fs * 1.7
            local x, y = X0 + l.x * k, Y0 + l.y * k
            local function under(a, b)           -- a word right where the window in front has a picture
                for _, q in ipairs(W.cover or {}) do if a < q.x + q.w and a + lw > q.x and b < q.y + q.h and b + lh > q.y then return true end end
            end
            local function at(a, b)
                return U.round(l.how == 'c' and x - a / 2 or l.how == 'r' and x - a or x), U.round(l.how == 't' and y or y - b / 2)
            end
            local ax, ay = at(lw, lh)
            local seen = not away and (m or l.how == 'l' or l.how == 't' or rawget(o, 'was'))
            o:pos(ax - (seen and not (W.cover and under(ax, ay)) and 0 or FAR), ay)
            o:show()
            if i == 1 then W.head = {ax - X0, ay - Y0} end
            if m then rawset(o, 'was', true) else W.placed[#W.placed + 1] = {o = o, key = key, fs = fs, at = at, one = not l.s:find('\n'), guess = U.width(l.s:match('^[^\n]*'), fs) / 1.06} end
        else o:hide(); rawset(o, 'was', nil) end
    end
    W.measure_in = 2
    for _, q in ipairs(hits) do local r = rect(q); q.x, q.y, q.w, q.h = r.x, r.y, r.w, r.h end
    W.hits = hits
end
function W.tip() for _, q in ipairs(W.hits or {}) do if q.name == W.hover then return q.tip end end end
function W.align(now)                            -- each frame: measure what's new, show the window once it can be drawn properly
    local fitting = W.sm and fit_check(W.slabs) or false
    if fitting then W.settled = 0 end
    if not W.sm and W.probes and rawget(W.probes[3], 'ready') then
        local a, b, c = W.probes[1], W.probes[2], W.probes[3]
        if not W.probing then W.probing = W.frame; c:pad(10); c:text(('.'):rep(100)); a:text(('.'):rep(100)); b:text(('.\n'):rep(10) .. '.') end
        local wa, ha = a:extents()
        local _, hb = b:extents()
        local wc = c:extents()
        if W.frame - W.probing >= 3 and wa and wa > 25 and ha and ha > 0 and hb and hb > ha * 3 and wc and wc > 25 then
            W.sm = {cw = wa / 100, lh = ha, step = (hb - ha) / 10, pads = wc > wa + 5}      -- pads: whether a measured size includes its padding
            drop(W.probes); W.probes = nil
            for _, o in ipairs(W.slabs) do rawset(o, 'key', nil) end
            W.dirty = true
        end
    end
    if W.placed and #W.placed > 0 then
        W.measure_in = W.measure_in - 1
        if W.measure_in <= 0 then
            local left = {}
            for _, p in ipairs(W.placed) do
                local w, h = p.o:extents()
                local odd = w and w > 0 and math.abs(w - p.guess) > 8 + p.guess * 0.25      -- (an old size? Another name from Anon is all right: it's taken after a moment)
                if odd and p.one then p.waited = (p.waited or 0) + 1 end
                if w and w > 0 and not (odd and p.one and p.waited < 14) then
                    W.widths[p.key] = {w, h}
                    if p.one then W.high[p.fs] = h end
                    if W.revealed and not W.ghosting and not W.staged then if W.cover then W.dirty = true else p.o:pos(p.at(w, h)) end end
                    rawset(p.o, 'was', true)
                else left[#left + 1] = p end
            end
            W.placed = left
            W.known = (W.known or 0) + 1
            if W.known > 400 then W.widths, W.known = {}, 0 end
        end
    end
    W.settled = W.settled + 1
    if W.reading and W.frame >= W.reading then W.reading, W.dirty = nil, true end
    local ready = W.sm and W.placed and #W.placed == 0 and not fitting and W.settled >= 6 and not W.reading and not W.dirty
    if W.staged then
        if ready or W.frame > W.swap_by then W.swap() end
    elseif not W.revealed and W.placed and (ready and (not W.wait or W.wait()) or now - W.born > 4) then
        W.revealed, W.dirty = true, true
        W.front = W.parked and W.frame + 5 or nil        -- (opened with the pieces from before: made new once it's there)
        W.parked = nil
    end
end
-- dragging: one box and the title follow the mouse, the rest is drawn again where you let go
function W.ghost_on()
    if W.staged then W.swap() end
    if W.new then drop(W.new.objs); W.new = nil end
    retire(true)
    if W.pending then W.shown, W.pending = W.pending, nil end
    W.ghosting, W.late = true, nil
    W.later = pics_off
    for _, l in ipairs({W.slabs, W.labels}) do for _, o in ipairs(l) do if o ~= W.labels[1] then o:hide() end end end
end
function W.ghost_move(x, y)
    local g, ws = W.geo, windower.get_windower_settings()
    x = U.round(U.clamp(x, 0, math.max(0, ws.ui_x_res - g.w)))
    y = U.round(U.clamp(y, 0, math.max(0, ws.ui_y_res - g.h)))
    W.moved(x, y)
    slab_put(W.ghost, x, y, g.w, g.h, U.mix({0, 0, 0}, W.bcol, 0.25), 200)
    if W.head then W.labels[1]:pos(x + W.head[1], y + W.head[2]); W.labels[1]:show() end
end
function W.ghost_off() W.ghosting = false; W.ghost:hide(); W.layout() end
function W.picture(path)                         -- another big picture: the old one stays until the new one has been read and drawn
    if not path or not W.big or not W.revealed or W.staged or not W.shown then
        W.shown, W.pending, W.dirty = path, nil, true
        return
    end
    W.pending = path
    give(W.big[2], path)
end
-- Turning the picture: one picture a frame, so they're read side by side in a few objects, and the newest that's ready shows.
function W.spin_free()                           -- an object for the next one, or nil when they're all busy
    if not W.big or not W.stage or W.staged or not W.revealed or W.ghosting then return nil end
    W.spin = W.spin or {all = {}, wait = {}}
    local s = W.spin
    for _, o in ipairs(s.all) do
        local busy = o == s.on or o == s.off
        for _, q in ipairs(s.wait) do busy = busy or q == o end
        if not busy then return o end
    end
    if #s.all < 9 then
        local o = pic()
        s.all[#s.all + 1] = o; W.objs[#W.objs + 1] = o
        return o
    end
end
function W.spin_pic(o, path) give(o, path); W.spin.stop = nil; W.spin.wait[#W.spin.wait + 1] = o end
local function spin_tick()
    local s = W.spin
    if not s then return end
    if s.off and W.frame >= s.off_at then s.off:hide(); s.off = nil end
    if s.stop and W.frame >= s.stop then return spin_off() end
    if s.off or not W.stage then return end
    local n = 0
    for i, o in ipairs(s.wait) do if read(o) then n = i end end
    if n == 0 then return end
    local o = s.wait[n]
    for _ = 1, n do table.remove(s.wait, 1) end
    o:pos(W.stage.x, W.stage.y); o:size(W.stage.w, W.stage.h); o:show()
    s.off, s.off_at, s.on = s.on, W.frame + 1, o
end
local function big_tick()
    if W.late then W.late = W.late - 1; if W.late <= 0 then W.late = nil; W.big[2]:hide() end end
    if W.pending and W.big and not W.ghosting and not W.later and W.stage and read(W.big[2]) then
        W.big[1], W.big[2] = W.big[2], W.big[1]
        W.shown, W.pending, W.late = W.pending, nil, 2
        if W.spin and not W.pull then W.spin.stop = W.frame + 2 end      -- (it's under the turning ones: those go once it's there)
        W.big[1]:pos(W.stage.x, W.stage.y); W.big[1]:size(W.stage.w, W.stage.h); W.big[1]:show()
        -- (of the two the second one made is on top, so the old one goes only once this one shows)
    end
end
function W.hit(x, y)
    for i = #(W.hits or {}), 1, -1 do if U.inside(W.hits[i], x, y) then return W.hits[i] end end
    return nil
end
function W.tick(now)                             -- every frame, at its start
    W.frame = W.frame + 1
    retire()
    if W.closing then closing(now) return end
    local getting = fresh_tick()
    if not W.open then
        if W.parked and now - W.parked > 900 then W.parked = nil; W.destroy() end
        return
    end
    if W.later then local f = W.later; W.later = nil; f() end
    if not W.objs and not W.new then W.parked = nil; begin() end
    if W.new then make_some() end
    if not W.objs or not W.slabs then return end
    if getting and not W.revealed then W.settled = 0 end
    W.align(now)
    big_tick(); spin_tick()
    if W.front and W.frame >= W.front then W.front = nil; W.raise() end
    if W.dirty and not W.drag then W.layout() end
end
W.U = U
return W

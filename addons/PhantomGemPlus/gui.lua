-- gui.lua - the window's drawing: boxes, borders and words, and which of them the mouse is on. Part of PhantomGemPlus,
-- the same as AssaultBook's (Draylo). The addon describes the window in layout units; this draws it at any size.
--   gui.draw = function(d) ... end   d.fill, d.lab, d.hit, d.button; returns {w, h, x, y, k, bg, bcol, bw, top}
local texts = require('texts')
local images = require('images')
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
local FAST = {'text', 'size', 'font', 'pos', 'alpha', 'color', 'pad', 'bg_color', 'bg_alpha', 'stroke_alpha'}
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
    return fast(texts.new('', {pos = {x = -FAR, y = -FAR},
        text = {font = 'Segoe UI', size = 10, alpha = 255, red = 240, green = 240, blue = 240,
            stroke = {width = 1, alpha = 170, red = 0, green = 0, blue = 0}},
        bg = {visible = false, alpha = 0}, flags = {draggable = false, bold = true}, padding = 0}))
end
-- Windower draws text above pictures, and newer text above older text. So the window's background is made
-- of text objects ("slabs": invisible characters on a coloured background), made when it opens, which puts
-- it above other addons' text.
local function slab()
    return fast(texts.new('', {pos = {x = -FAR, y = -FAR},
        text = {font = 'Consolas', size = 1, alpha = 0, red = 0, green = 0, blue = 0,
            stroke = {width = 0, alpha = 0, red = 0, green = 0, blue = 0}},
        bg = {visible = true, alpha = 255, red = 0, green = 0, blue = 0}, flags = {draggable = false}, padding = 0}))
end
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
            if W.frame - f.at >= 2 then
                local got = o:extents()
                if got and got > 0 and not W.sm.pads then got = got + f.pad * 2 end
                -- (for a moment a text can still give the size it had before: something far from what it should be waits)
                local guess = f.n * W.sm.cw + f.pad * 2
                if got and got > 0 and (math.abs(got - guess) <= math.max(4, guess * 0.03) or W.frame - f.at > 25) then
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

W.open, W.widths, W.high = false, {}, {}
-- Pictures. Windower draws words over pictures, so the background (made of words) leaves a hole wherever one goes.
-- Every picture has a name of its own and keeps its own object and file for good: giving an object another file makes
-- Windower load it again, and until it has, it's a white square. A new one waits off the screen until it has loaded.
local pool, seq = {}, 0
local LOAD = 0.5
local function pic_put(q, away)
    local p = pool[q.key]
    if not p then
        p = {o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
            pos = {x = -FAR, y = -FAR}, size = {width = 1, height = 1}, draggable = false})}
        p.o:hide(); pool[q.key] = p
    end
    if not q.path then return end                -- (only made, so it's under the pictures made after it)
    if p.path ~= q.path then p.path = q.path; p.o:path(q.path); p.ready = os.clock() + LOAD end
    if os.clock() < p.ready then away = true; W.loading = math.max(W.loading or 0, p.ready) end
    local x, y = away and -FAR or q.x, away and -FAR or q.y
    if p.x ~= x or p.y ~= y then p.x, p.y = x, y; p.o:pos(x, y) end
    if p.w ~= q.w or p.h ~= q.h then p.w, p.h = q.w, q.h; p.o:size(q.w, q.h) end
    local c = q.c or {255, 255, 255}
    local k = c[1] .. ',' .. c[2] .. ',' .. c[3]
    if p.c ~= k then p.c = k; p.o:color(c[1], c[2], c[3]) end
    if p.a ~= (q.a or 255) then p.a = q.a or 255; p.o:alpha(p.a) end
    if not p.on then p.on = true; p.o:show() end
    p.seq = seq
end
-- pictures lie over the ones made before them: makes these first, hidden, before something else that belongs over them is made
function W.reserve(keys) for _, k in ipairs(keys) do if not pool[k] then pic_put({key = k}, true) end end end
local function pics_off(but) for _, p in pairs(pool) do if p.on and p.seq ~= but then p.on = false; p.o:hide() end end end
function W.pics_gone() for _, p in pairs(pool) do p.o:destroy() end pool = {} end
function W.destroy()
    pics_off()
    for _, l in ipairs({W.objs or {}, W.old or {}, W.parts or {}, W.other and W.other.objs or {}}) do for _, o in ipairs(l) do o:destroy() end end
    W.old, W.staged, W.parts, W.pa, W.pb, W.pc = nil, nil, nil, nil, nil, nil
    W.keep, W.other, W.laid = nil, nil, nil
    W.objs, W.slabs, W.labels, W.hits, W.geo = nil, nil, nil, nil, nil
    W.revealed, W.drag, W.press, W.hover, W.ghosting = false, nil, nil, nil, false
end
-- Windower flashes stray coloured shapes when a lot of text is made or drawn at once. So only as many background pieces
-- and words are made as a page needs (more when a fuller one opens), and nothing is drawn by a guessed size.
W.want_s, W.want_l = 0, 0                        -- (none yet: the first layout counts what the page needs)
function W.on_measured() end
-- made a few at a time, off the screen, every time it opens (so it's the newest text, above the other addons'): the
-- background slabs first, then the words
function W.build(now)
    if not W.parts then
        W.parts = {}
        if not W.sm then                         -- how big a slab's characters are: measured once
            W.pa, W.pb, W.pc = slab(), slab(), slab()
            W.pc:pad(10); W.pc:text(('.'):rep(100))
            W.pa:text(('.'):rep(100)); W.pb:text(('.\n'):rep(10) .. '.')
            for _, o in ipairs({W.pa, W.pb, W.pc}) do o:pos(-FAR, 0); o:show(); W.parts[#W.parts + 1] = o end
        end
        W.ghost = slab(); W.parts[#W.parts + 1] = W.ghost
        W.new_slabs, W.new_labels = {}, {}
    end
    for _ = 1, math.min(16, W.want_s + W.want_l - #W.new_slabs - #W.new_labels) do
        local l = #W.new_slabs < W.want_s and W.new_slabs or W.new_labels
        local o = l == W.new_slabs and slab() or label()
        l[#l + 1] = o; W.parts[#W.parts + 1] = o
        if #W.new_labels >= W.want_l then break end
    end
    if #W.new_labels >= W.want_l then
        W.objs, W.slabs, W.labels, W.parts, W.new_slabs, W.new_labels = W.parts, W.new_slabs, W.new_labels, nil, nil, nil
        W.born, W.dirty, W.placed, W.fresh, W.made_at = now, true, nil, true, now
    end
end
-- to the front: the background and the words are made again, so they're the newest text on screen. Windower needs a few
-- frames to draw new text properly, so they get ready off the screen, and then take the old ones' place all at once.
local function fresh()
    W.objs, W.slabs, W.labels, W.pa, W.pb, W.pc = {}, {}, {}, nil, nil, nil
    W.ghost = slab(); W.objs[1] = W.ghost
    for i = 1, W.want_s do W.slabs[i] = slab(); W.objs[#W.objs + 1] = W.slabs[i] end
    for i = 1, W.want_l do W.labels[i] = label(); W.objs[#W.objs + 1] = W.labels[i] end
    W.made_at = os.clock()
end
-- Making the window's pieces again puts it above every other text, but a new text can make the screen flash. So that's only
-- done when another addon's window has come up since they were made, or after a while (another addon may have been loaded).
function W.stale()
    local t = W.made_at
    return not t or os.clock() - t > 900 or W.newer(t)
end
function W.newer() return true end               -- (set by PhantomGemPlus.lua)
function W.raise(more)
    if not W.open or not W.objs or not W.revealed or W.ghosting or W.staged or not more and not W.stale() then return end
    if W.used and not more then W.want_s, W.want_l = math.max(45, W.used[1] + 20), math.max(18, W.used[2] + 8) end      -- no more than this page needs
    W.old, W.staged = W.objs, 4
    fresh()
    W.layout()
end
-- a fuller page than there are pieces for: made again with enough
local function more(n, l)
    W.want_s, W.want_l = math.max(W.want_s, n + 20), math.max(W.want_l, l + 8)
    if W.revealed and not W.staged then return W.raise(true) end
    local old = W.objs                           -- (these weren't on the screen yet)
    fresh()
    if W.staged then W.staged = 4 end
    W.layout()
    for _, o in ipairs(old) do o:destroy() end
end
function W.swap()                                -- they're ready
    if not W.staged then return end
    local old, keep = W.old, W.keep
    W.old, W.staged, W.keep = nil, nil, nil
    W.layout()
    if keep then                                 -- another page's: hidden, and used again
        for _, o in ipairs(old) do o:hide() end
        for _, o in ipairs(keep.labels) do rawset(o, 'was', nil) end
        if W.other then for _, o in ipairs(W.other.objs) do o:destroy() end end
        W.other = keep
    else for _, o in ipairs(old) do o:destroy() end end
end
-- another page. Windower draws a changed text a frame or two after a changed picture, so for a moment the old page's words
-- would lie over the new one's pictures. So the new page gets ready off the screen, in pieces of its own (kept for the next
-- time), while the old one stays up; then they change places at once.
function W.flip()
    local was = {objs = W.objs, slabs = W.slabs, labels = W.labels, ghost = W.ghost, made = W.made_at}
    local set = W.other
    W.other = nil
    if set and (not set.made or os.clock() - set.made > 900 or W.newer(set.made)) then
        for _, o in ipairs(set.objs) do o:destroy() end
        set = nil
    end
    if set then W.objs, W.slabs, W.labels, W.ghost, W.made_at = set.objs, set.slabs, set.labels, set.ghost, set.made
    else
        local s, l = W.want_s, W.want_l
        W.want_s, W.want_l = 60, 24              -- (more are made if that's too few)
        fresh()
        W.want_s, W.want_l = s, l
    end
    W.old, W.keep, W.staged = was.objs, was, 4
    W.layout()
end
function W.show()
    if W.open then W.raise(); return end
    if W.objs and W.stale() then W.destroy() end
    W.open, W.hover, W.born, W.placed, W.dirty = true, nil, os.clock(), nil, true
end
function W.close()                               -- everything is hidden and kept for next time
    W.open = false
    pics_off()
    if not W.objs or not W.revealed or W.staged then return W.destroy() end
    for _, o in ipairs(W.objs) do o:hide() end
    for _, o in ipairs(W.labels) do rawset(o, 'was', nil) end
    W.hits, W.geo, W.placed, W.ready = nil, nil, nil, nil
    W.revealed, W.drag, W.press, W.hover, W.ghosting = false, nil, nil, nil, false
end

function W.layout()
    if not W.open or not W.objs or W.ghosting or not W.sm then return end
    W.dirty = false
    W.laid = W.page
    local fills, labs, hits, holes, pics = {}, {}, {}, {}, {}
    local d = {}
    function d.fill(x, y, w, h, c, inset) fills[#fills + 1] = {x = x, y = y, w = w, h = h, c = c, inset = inset} end
    function d.lab(x, y, s, size, col, how) if s ~= '' then labs[#labs + 1] = {x = x, y = y, s = s, size = size, col = col, how = how or 'l'} end end
    function d.hit(x, y, w, h, name, act, tip, alt) hits[#hits + 1] = {x = x, y = y, w = w, h = h, name = name, act = act, tip = tip, alt = alt} end      -- alt: right click
    function d.hole(x, y, w, h) holes[#holes + 1] = {x = x, y = y, w = w, h = h} end
    function d.pic(key, path, x, y, w, h, c, a) pics[#pics + 1] = {key = key, path = path, x = x, y = y, w = w, h = h, c = c, a = a} end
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
    local n, pieces = 0, {}
    local put
    put = function(r, c)
        local function one(y, hh) n = n + 1; pieces[n] = {r.x - hide, y, r.w, hh, c, 255} end
        local short = fit_h(r.h)
        if short == r.h or not W.sm then one(r.y, r.h)
        elseif short < 1 or r.h < W.sm.lh then one(r.y, W.sm.lh)
        else one(r.y, short); one(r.y + r.h - short, short) end       -- not a height that can be drawn: two that overlap
    end
    local function rect(r) local x, y = X0 + px(r.x), Y0 + px(r.y); return {x = x, y = y, w = math.max(1, X0 + px(r.x + r.w) - x), h = math.max(1, Y0 + px(r.y + r.h) - y)} end
    for i, q in ipairs(holes) do holes[i] = rect(q) end
    local whole = put
    put = function(r, c, from)                   -- a background piece, cut around the holes
        for i = from or 1, #holes do
            local o = holes[i]
            local x1, y1, x2, y2 = math.max(r.x, o.x), math.max(r.y, o.y), math.min(r.x + r.w, o.x + o.w), math.min(r.y + r.h, o.y + o.h)
            if x1 < x2 and y1 < y2 then
                if y1 > r.y then put({x = r.x, y = r.y, w = r.w, h = y1 - r.y}, c, i + 1) end
                if y2 < r.y + r.h then put({x = r.x, y = y2, w = r.w, h = r.y + r.h - y2}, c, i + 1) end
                if x1 > r.x then put({x = r.x, y = y1, w = x1 - r.x, h = y2 - y1}, c, i + 1) end
                if x2 < r.x + r.w then put({x = x2, y = y1, w = r.x + r.w - x2, h = y2 - y1}, c, i + 1) end
                return
            end
        end
        whole(r, c)
    end
    local top = px(f.top)
    put({x = X0, y = Y0, w = W.geo.w, h = W.geo.h}, bcol)
    put({x = X0 + bw, y = Y0 + bw, w = W.geo.w - bw * 2, h = W.geo.h - bw * 2}, bg)
    put({x = X0 + bw, y = Y0 + bw, w = W.geo.w - bw * 2, h = top - bw}, f.bar)
    for _, f in ipairs(fills) do
        local r = rect(f)
        if f.inset then local b = math.max(1, px(f.inset)); r = {x = r.x + b, y = r.y + b, w = r.w - b * 2, h = r.h - b * 2} end
        put(r, f.c)
    end
    W.used = {n, #labs}
    if n > #W.slabs or #labs > #W.labels then
        if #W.slabs == 0 and #W.labels == 0 then -- now it's known how many there have to be: W.build makes them, a few a frame
            W.want_s, W.want_l = n + 20, #labs + 8
            W.parts, W.new_slabs, W.new_labels, W.objs, W.slabs, W.labels = W.objs, {}, {}, nil, nil, nil
            W.geo = nil
            return
        end
        return more(n, #labs)
    end
    for i, q in ipairs(pieces) do slab_put(W.slabs[i], q[1], q[2], q[3], q[4], q[5], q[6]) end
    for i = n + 1, #W.slabs do W.slabs[i]:hide() end
    -- words: placed by their measured size; one not measured yet is placed by a guess for a frame
    W.placed, W.again, W.again_in = {}, {}, 12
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
            local function at(a, b)
                return U.round(l.how == 'c' and x - a / 2 or l.how == 'r' and x - a or x), U.round(l.how == 't' and y or y - b / 2)
            end
            local ax, ay = at(lw, lh)
            local seen = not away and (m or l.how == 'l' or l.how == 't' or rawget(o, 'was'))
            o:pos(ax - (seen and 0 or FAR), ay)
            o:show()
            if i == 1 then W.head = {ax - X0, ay - Y0} end
            local p = {o = o, key = key, fs = fs, at = at, one = not l.s:find('\n'), like = U.width(l.s, fs)}
            W.again[#W.again + 1] = p
            if m then rawset(o, 'was', true) else W.placed[#W.placed + 1] = p end
        else o:hide(); rawset(o, 'was', nil) end
    end
    seq = seq + 1
    for _, q in ipairs(pics) do
        local r = rect(q)
        q.x, q.y, q.w, q.h = r.x, r.y, r.w, r.h
        local p = pool[q.key]
        if not W.staged then pic_put(q, not W.revealed)      -- (they load while the window is getting ready)
        elseif not p or not p.on or p.x == -FAR then pic_put(q, true) end     -- (what's on the screen stays until the change)
    end
    if not W.staged then pics_off(seq) end
    W.measure_in = 2
    for _, q in ipairs(hits) do local r = rect(q); q.x, q.y, q.w, q.h = r.x, r.y, r.w, r.h end
    W.hits = hits
end
function W.tip() for _, q in ipairs(W.hits or {}) do if q.name == W.hover then return q.tip end end end
function W.align(now)                            -- each frame: measure what's new, show the window once it can be drawn properly
    W.frame = (W.frame or 0) + 1
    if not W.sm and now - (W.born or now) > 4 then W.sm, W.dirty = {cw = 1, lh = 2, step = 2}, true end      -- (it can't be measured: a guess)
    local fitting = W.sm and fit_check(W.slabs) or false
    if not W.sm and W.pa then
        local wa, ha = W.pa:extents()
        local _, hb = W.pb:extents()
        local wc = W.pc:extents()
        if wa and wa > 0 and ha and ha > 0 and hb and hb > ha and wc and wc > 0 then
            W.sm = {cw = wa / 100, lh = ha, step = (hb - ha) / 10, pads = wc > wa + 5}      -- pads: whether a measured size includes its padding
            W.pa:hide(); W.pb:hide(); W.pc:hide()
            for _, o in ipairs(W.slabs) do rawset(o, 'key', nil) end
            W.dirty = true
            W.on_measured()
        end
    end
    if W.placed and #W.placed > 0 then
        W.measure_in = W.measure_in - 1
        if W.measure_in <= 0 then
            local left = {}
            for _, p in ipairs(W.placed) do
                local w, h = p.o:extents()
                p.tries = (p.tries or 0) + 1     -- (for a moment a text can still give the size of the words it showed before)
                if w and w > 0 and (not p.one or p.tries > 20 or w > p.like * 0.7 - 4 and w < p.like * 1.25 + 4) then
                    W.widths[p.key] = {w, h}
                    if p.one then W.high[p.fs] = h end
                    if W.revealed and not W.ghosting and not W.staged then p.o:pos(p.at(w, h)) end
                    rawset(p.o, 'was', true)
                else left[#left + 1] = p end
            end
            W.placed = left
            W.known = (W.known or 0) + 1
            if W.known > 400 then W.widths, W.known = {}, 0 end
        end
    end
    if W.again and W.revealed and not W.ghosting and not W.staged and #(W.placed or {}) == 0 then      -- once more a little later: what's centred stays centred
        W.again_in = W.again_in - 1
        if W.again_in <= 0 then
            for _, p in ipairs(W.again) do
                local w, h = p.o:extents()
                local m = W.widths[p.key]
                if w and w > 0 and (not m or math.abs(m[1] - w) > 1) then W.widths[p.key] = {w, h}; p.o:pos(p.at(w, h)) end
            end
            W.again = nil
            local seen = {}                      -- and the background's pieces: one that isn't the width it should be is worked out again
            for _, o in ipairs(W.slabs) do
                local f = rawget(o, 'fit')
                if f and f.ok and rawget(o, '_c_vis') and not seen[f] and (f.again or 0) < 3 then
                    seen[f] = true
                    local got = o:extents()
                    if got and got > 0 and math.abs(f.w - got - (W.sm.pads and 0 or f.pad * 2)) > math.max(1.5, W.sm.cw) then
                        f.ok, f.best, f.tries, f.at, f.again = nil, nil, 0, W.frame, (f.again or 0) + 1
                        W.again, W.again_in = {}, 30
                    end
                end
            end
        end
    end
    if W.staged then
        W.staged = W.staged - 1
        if W.staged <= 0 and #W.placed == 0 and not fitting or W.staged < -20 then W.swap() end
    end
    if not W.revealed and W.placed and ((W.sm and #W.placed == 0 and not fitting) or now - W.born > 6) then
        W.ready = (W.ready or 0) + 1             -- (a few frames more, so the last change has been drawn too)
        if W.ready >= 3 then W.ready, W.revealed, W.dirty = nil, true, true end
    end
end
-- dragging: one box and the title follow the mouse, the rest is drawn again where you let go
function W.ghost_on()
    W.swap()
    pics_off()
    W.ghosting = true
    for _, o in ipairs(W.objs) do if o ~= W.ghost and o ~= W.labels[1] then o:hide() end end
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
function W.hit(x, y)
    for i = #(W.hits or {}), 1, -1 do if U.inside(W.hits[i], x, y) then return W.hits[i] end end
    return nil
end
function W.tick(now)
    if not W.open then return end
    if not W.objs then W.build(now); return end
    W.align(now)
    if W.loading and now >= W.loading then W.loading, W.dirty = nil, true end
    if W.dirty and not W.drag then
        local other = W.laid and W.laid ~= W.page and W.revealed and not W.ghosting
        if other and not W.staged then W.flip() else if other then W.staged = 4 end; W.layout() end
    end
end
W.U = U
return W

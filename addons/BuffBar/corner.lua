--[[
    corner - drag the lower right corner of a window to size it, for Windower 4 addons.
    Copyright (c) 2026, Draylo. Free to copy into any addon, with this notice.

    The addon already gets bigger and smaller with Ctrl + mouse wheel; this turns a drag of the corner into those same steps, so its own
    limits, saving and drawing stay as they are. The corner lights up and shows an arrow when the mouse is on it. A plain click there still goes to the
    addon (a button in the corner keeps working).

    With ontop.lua beside it there's nothing to do: ontop loads it and tells it where the windows and panels are.
    Without: local corner = require('corner') before the texts and images libraries, then
             corner.panel(function() return x, y, w, h end)       -- where the panel is now, or nil when it isn't shown
             corner.panel(fn, 'a name', true)     -- several of them, each with its name; true: its handler takes many steps at once (delta)
]]
pcall(require, 'mousecalm')                      -- (libs/mousecalm.lua, if it's there: the mouse's moves once a frame)
local M = {held = nil}
local byid = {}
local ours = {}                                  -- the handlers ontop looks after: they pass the drag on
local keys, mice = {}, {}                        -- this addon's own keyboard and mouse handlers
do
    local reg = windower.register_event
    windower.register_event = function(...)
        local a = {...}
        for i = 1, #a - 1 do
            if a[i] == 'keyboard' then keys[#keys + 1] = a[#a] elseif a[i] == 'mouse' then mice[#mice + 1] = a[#a] end
        end
        local kind, f = a[1], a[#a]
        if kind == 'mouse' and #a == 2 and f ~= M.own then          -- (the texts library drags a panel by itself: not while its corner is held)
            a[2] = function(...)
                if not M.sending and (M.held and not ours[f] or M.gone) then return end
                M.calling = f
                return f(...)
            end
        end
        local ids = {reg(unpack(a))}
        if (kind == 'keyboard' or kind == 'mouse') and ids[1] then byid[ids[1]] = {kind == 'mouse' and mice or keys, f} end
        return unpack(ids)
    end
    local unreg = windower.unregister_event
    if unreg then windower.unregister_event = function(...)
        for _, id in ipairs({...}) do                -- (put away again: not ours to call any more)
            local e = byid[id]
            if e then byid[id] = nil; for i = #e[1], 1, -1 do if e[1][i] == e[2] then table.remove(e[1], i) break end end end
        end
        return unreg(...)
    end end
end
local REACH, LEAST_W, LEAST_H = 13, 90, 24       -- how near the corner, and what's too small to be a window
local real = false                               -- is Ctrl really held?
windower.register_event('keyboard', function(dik, down) if dik == 29 or dik == 157 then real = down and true or false end end)
local mine = keys[#keys]

local function ctrl(on) for _, f in ipairs(keys) do if f ~= mine then pcall(f, 29, on, 0, false) end end end
-- one step bigger or smaller, the way Ctrl + wheel at x, y does it
local function notch(x, y, dir)
    M.sending = true
    ctrl(true)
    local h = M.held and M.held.handler
    local took = false
    if h then M.did = h; local ok, r = pcall(h, 10, x, y, dir, false); took = ok and r and true or false end      -- (the one ontop looks after)
    if not took then for _, f in ipairs(mice) do
        if f ~= M.own then
            local ok, r = pcall(f, 10, x, y, dir, false)
            if ok and r then break end
        end
    end end
    M.did = nil
    ctrl(real)
    M.sending = false
end

---------------------------------------------------------------- where things are
-- a panel only says whether a point is on it: walk outwards from there
local function edge(on, x, y, dx, dy)
    local far, step = 0, 64
    while step >= 1 do
        while far < 3000 and on(x + dx * (far + step), y + dy * (far + step)) do far = far + step end
        step = step / 4
    end
    return far
end
local function measure(on, x, y)
    if not on(x, y) then return nil end
    local l, r, t, b = edge(on, x, y, -1, 0), edge(on, x, y, 1, 0), edge(on, x, y, 0, -1), edge(on, x, y, 0, 1)
    return {x = x - l, y = y - t, w = l + r + 1, h = t + b + 1}
end
local function inside(r, x, y) return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h end
-- what's being sized, as it is now
local function now_at(h)
    if h.fn then local ok, x, y, w, hh = pcall(h.fn); return ok and x and {x = x, y = y, w = w, h = hh} or nil end
    if h.on then
        local x, y = h.ax, h.ay
        local q = h.at or h.r
        if not h.on(x, y) then                   -- it moved while growing: somewhere else in it
            for _, k in ipairs({{0.5, 0.5}, {0.5, 0.9}, {0.5, 0.1}, {0.8, 0.5}, {0.2, 0.5}, {0.9, 0.9}, {0.1, 0.1}}) do
                local a, b = math.floor(q.x + q.w * k[1]), math.floor(q.y + q.h * k[2])
                if h.on(a, b) then x, y = a, b; break end
            end
        end
        local r = measure(h.on, x, y)
        if r then h.at, h.ax, h.ay = r, x, y end
        return r
    end
    local best, near = nil, 1e9                  -- a window: the one that began where ours did
    local ok, all = pcall(h.o.windows)
    for _, r in ipairs(ok and all or {}) do
        local d = math.abs(r.x - h.r.x) + math.abs(r.y - h.r.y) + math.abs(r.w - h.w)
        if d < near then best, near = r, d end
    end
    return best
end

---------------------------------------------------------------- the light in the corner
local lit = nil
local NAME = 'corner_' .. (_addon and _addon.name or 'addon') .. '_'
local made = false
-- the arrow: a small picture, kept here so that one file is all an addon needs
local ARROW = '89504e470d0a1a0a0000000d4948445200000016000000160806000000c4b46c3b0000032e4944415478dab595cb6b145914c6bf7bea95d89dd8e918639753b3098220680b8af8880926691f0882bb4107dc18b2b095880f981124466508ccc29d1b51f01f70a13388a85151101771861106446268a79374cc8368aabbababee7151d5b1edd87432e8d914f772eb77bff3b8e700dfc944d99a823d51e13c03f0fe0f182400412598e28701c94b574c0064a8deea9a9bcdf700ce8caf4cfe074002fc0e00ab35e1376e6ef449f01f57030b5fa960d29a5efe74a065c3da7511d8d3794c4ce5e1ba8cf44416864a78f43c0327ef6db4edf4cba2984a60b5e83411e03a2eefdabac23bd2bbc1c34c8ea004baea7579e9ec0bfd8f07efd2ab9af58c6d5757ac0607086009f0642a9d55e44c0e4e26ab9022c086c2bf5ffe4b39373034120e6b7b52a954ba9ada626c4bcd733d0629002902aa468064beff745c003cf6e1c395d7151854094cec3b961ecd64018075436102a451a3d0ed9b3be5ee766b8b103d0fce9fdfbf2c504b25ca65798595df248510409dc1fd57fe119d8707296bbbb236acd3ad1bad6ea2edc79d7d7dcfee94c0a56559a6a699f120a40bca57250280c8c0c17d9bb8ff7427038dd3407428d11e677b38e972a697b36f9385445b9c81e82073b7160ec77690d6fc7e79c4622314eb0a584a295801002314eb5a1eb198b4e6f7e1706c0773b7064407136d71cebe4d1638d3cbf670d24db4c719880e018dd3fda73bf9e0be4d0c44067c71f395f6e563d134336e599659dcf4dd8e3e9c874f9c647b38e975b4aee70ba73a98f957a7fbf076061aae2915c0e54f7c3edb01fcd1eef638dbc3c73c1eef651e39ee71ea84e4d95385a387b631d070bd144c5f6932e5d9a6bebedb36f3d55d770753cff7fffc98f2394f4a809cbc270088d8ca5a0030852f4b7e0d8c12e017565777620d2056756c6f6690106e41427a0ce901aa2216244d5d449362cbb2ccb171e7fec5331bcd5f7edbec60d62108cd6fa0911a6999b5004463705c02108b01cbc9496f6528a49b2ffe9ec2deae3f75b3a916aa2ad01435b0acc1c0bfaf66a0eaaa9085cf79128b6cadacd6c45adddcc7167f2d7ef0c348abfd10e89150bd71756e3675af981fb19471434193156535c472e110580a58a932b2b85ac7fb26f609023b4a2c82cc74840000000049454e44ae426082'
local function arrow()
    local dir = windower.addon_path .. 'data/'
    local path = dir .. 'corner_arrow.png'
    if windower.file_exists(path) then return path end
    if windower.dir_exists and not windower.dir_exists(dir) then windower.create_dir(dir) end
    local p = windower.ffxi.get_player()
    local tmp = path .. '.' .. (p and p.name or 'x') .. '.tmp'      -- (several game windows may want it at once: each makes its own, the first one stays)
    local f = io.open(tmp, 'wb')
    if not f then return nil end
    f:write((ARROW:gsub('%x%x', function(h) return string.char(tonumber(h, 16)) end))); f:close()
    if not windower.file_exists(path) then os.rename(tmp, path) end
    os.remove(tmp)
    return windower.file_exists(path) and path or nil
end
local pointer = false
local function light(r)
    local P = windower.prim
    if not r then
        if lit then lit = nil; P.set_visibility(NAME .. 1, false); P.set_visibility(NAME .. 2, false); if pointer then P.set_visibility(NAME .. 3, false) end end
        return
    end
    if not made then
        made = true
        local E = package.loaded.easel
        local front = type(E) == 'table' and E.on and E.layer and E.layer() or function(f, ...) return f(...) end
        for i = 1, 2 do front(P.create, NAME .. i); P.set_color(NAME .. i, 240, 255, 225, 110) end
        local ok, path = pcall(arrow)
        if ok and path then
            pointer = true
            front(P.create, NAME .. 3); P.set_color(NAME .. 3, 255, 255, 255, 255); P.set_texture(NAME .. 3, path); P.set_fit_to_texture(NAME .. 3, false); P.set_size(NAME .. 3, 22, 22)
        end
    end
    local long = math.max(10, math.min(24, math.floor(math.min(r.w, r.h) / 2)))
    local k = ('%d %d'):format(r.x + r.w, r.y + r.h)
    if lit == k then return end
    P.set_position(NAME .. 1, r.x + r.w - long, r.y + r.h - 3); P.set_size(NAME .. 1, long, 3)
    P.set_position(NAME .. 2, r.x + r.w - 3, r.y + r.h - long); P.set_size(NAME .. 2, 3, long)
    if pointer then P.set_position(NAME .. 3, r.x + r.w - 27, r.y + r.h - 27) end
    if not lit then P.set_visibility(NAME .. 1, true); P.set_visibility(NAME .. 2, true); if pointer then P.set_visibility(NAME .. 3, true) end end
    lit = k
end
function M.off() if not M.held then light(nil) end end

-- is x, y on a corner? over: the window there (ontop's), o: the addon's functions
local function corner_at(x, y, over, o)
    if over then
        if over.w >= LEAST_W and over.h >= LEAST_H and inside(over, x, y) and x >= over.x + over.w - REACH and y >= over.y + over.h - REACH then
            local ok, all = pcall(o.windows)     -- a list that hangs from a window isn't one to size: only what isn't inside, or beside the first
            local first = ok and all and all[1]
            if first and first ~= over and (first.x ~= over.x or first.y ~= over.y) and inside(first, over.x + 1, over.y + 1) then return nil end
            return {o = o, r = {x = over.x, y = over.y, w = over.w, h = over.h}, w = over.w}
        end
        return nil
    end
    local on = o and not o.sized and o.panel      -- (sized: the addon's panel has corners of its own)
    if not on then return nil end
    local function at(px, py) local ok, r = pcall(on, px, py); return ok and r and true or false end
    if not at(x, y) or at(x + REACH, y) or at(x, y + REACH) or at(x + 45, y) or at(x, y + 45) or at(x + REACH, y + REACH) then return nil end
    local r = measure(at, x - 3, y - 3) or measure(at, x, y)
    if not r or r.w < 40 or r.h < LEAST_H then return nil end
    return {o = o, on = at, r = r, w = r.w, ax = math.floor(r.x + r.w * 0.25), ay = math.floor(r.y + r.h * 0.25)}
end

---------------------------------------------------------------- the drag
local mx, my, looked = 0, 0, 0
local function grab(c, x, y, handler)
    c.big = math.sqrt(c.r.w * c.r.h)             -- (its size as one number: a bar as wide as the screen can only grow downwards)
    c.sx, c.sy, c.last, c.step, c.t, c.handler = x, y, c.big, 8, 0, handler
    if c.on and not c.on(c.ax, c.ay) then c.ax, c.ay = x - 3, y - 3 end
    M.held = c
end
-- the mouse while the corner is held. true: ours
function M.move(t, x, y)
    local h = M.held
    if not h then return nil end
    mx, my = x, y
    if t == 0 then if math.abs(x - h.sx) + math.abs(y - h.sy) >= 4 then h.moving = true end return true end
    if t == 2 then
        M.held = nil
        if not h.moving and h.handler then       -- only a click: that's for whatever is there
            pcall(h.handler, 1, h.sx, h.sy, 0, false); pcall(h.handler, 2, x, y, 0, false)
        elseif not h.moving and h.fn then
            M.sending = true
            for _, k in ipairs({1, 2}) do for _, f in ipairs({unpack(mice)}) do if f ~= M.own then local ok, r = pcall(f, k, h.sx, h.sy, 0, false); if ok and r then break end end end end
            M.sending = false
        end
        if h.moving then light(nil) end
        return true
    end
    return true
end
-- asked by ontop for what is this addon's to decide. true: ours
function M.look(t, x, y, over, o, handler, blocked)
    if M.sending or M.held then return nil end
    if M.calling then ours[M.calling] = true end
    if t == 0 then
        local now = os.clock()
        if now - looked < 0.04 then return nil end
        looked = now
        if real then light(nil) return nil end
        local c = corner_at(x, y, over, o)
        light(c and c.r or nil)
        return nil
    end
    if t ~= 1 or real then return nil end
    if blocked and not over then return nil end
    local c = corner_at(x, y, over, o)
    if not c then return nil end
    light(c.r)
    grab(c, x, y, handler)
    M.sending = true                             -- the texts library may have begun to drag the panel with this very press: let go of it
    for _, f in ipairs({unpack(mice)}) do if f ~= M.own and not ours[f] then pcall(f, 2, x, y, 0, false) end end
    M.sending = false
    return true
end
windower.register_event('prerender', function()
    local h = M.held
    if not h or not h.moving then return end
    local now = os.clock()
    if now - h.t < 0.03 then return end
    h.t = now
    local r = now_at(h)
    if not r then                                -- (out of sight for a moment while it draws itself again)
        h.gone = h.gone or now
        if now - h.gone > 1 then M.held = nil; light(nil) end
        return
    end
    h.gone = nil
    light(r)
    local size = math.sqrt(r.w * r.h)
    if math.abs(size - h.last) > 0.4 then                        -- it did something: that's how much a step is
        if h.sent then h.step = math.max(h.many and 0.5 or 2, math.abs(size - h.last) / (h.n or 1)) end
        h.last, h.sent, h.stuck, h.tries = size, nil, nil, 0
    elseif h.sent then
        if now - h.sent < 0.3 then return end    -- (some draw themselves again a little later)
        h.sent = nil; h.tries = (h.tries or 0) + 1
        if h.tries >= 2 then h.stuck, h.tries = h.dir, 0 end      -- as small or big as it gets
    end
    local want = h.big * math.max(0.2, 1 + ((mx - h.sx) / math.max(60, h.w) + (my - h.sy) / math.max(60, h.r.h)) / 2)      -- (a bar only one line high isn't doubled by a few pixels)
    local off = want - size
    local dir = off > 0 and 1 or -1
    if math.abs(off) < h.step * 0.6 or h.stuck == dir then return end
    h.dir, h.sent = dir, now
    h.n = h.many and h.last ~= h.big and math.max(1, math.min(20, math.floor(math.abs(off) / h.step))) or 1
    dir = dir * h.n
    if h.on then notch(h.ax, h.ay, dir) else notch(math.floor(r.x + r.w / 2), math.floor(r.y + r.h / 2), dir) end      -- (in the middle: a round one has nothing in its corner)
end)
windower.register_event('unload', function() if made then for i = 1, pointer and 3 or 2 do pcall(windower.prim.delete, NAME .. i) end end end)

-- for an addon without ontop: its panels
local fns = {}
function M.panel(fn, name, many)
    name = name or 1
    for i, p in ipairs(fns) do if p.name == name then p.fn, p.many = fn, many; return end end
    fns[#fns + 1] = {fn = fn, name = name, many = many}
end
M.own = function(t, x, y, delta, blocked)
    if M.sending or #fns == 0 then return end
    M.gone = nil
    if M.held then if M.held.fn then local r = M.move(t, x, y); if t == 2 then M.gone = true end if t ~= 0 then return r end end return end
    if t ~= 0 and t ~= 1 then return end
    if t == 0 then local now = os.clock(); if now - looked < 0.04 then return end looked = now end
    if not real and not blocked then
        for _, p in ipairs(fns) do
            local ok, px, py, w, h = pcall(p.fn)
            if ok and px and w >= 40 and h >= LEAST_H and x < px + w and y < py + h and x >= px + w - REACH and y >= py + h - REACH then
                local r = {x = px, y = py, w = w, h = h}
                light(r)
                if t == 1 then grab({fn = p.fn, many = p.many, r = r, w = w}, x, y, nil); return true end
                return
            end
        end
    end
    light(nil)
end
windower.register_event('mouse', M.own)
return M

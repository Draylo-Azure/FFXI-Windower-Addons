-- anim.lua - the bosses moving on their tiles: they stand and breathe, and the ones picked keep attacking. Part of PhantomGemPlus (Draylo).
-- Made from the game's own models. Standing is one picture for a whole row of bosses (the models folder), so only a few have to
-- be loaded; an attack is that boss's own frames, over its tile. They're kept in one file (anim.pack; anims.lua says where each
-- one is) and taken out into the anim folder the first time they're wanted. Every frame keeps its file for good and stays hidden
-- until it has loaded: Windower draws a white box for a picture that hasn't.
local images = require('images')
local FRAMES = require('anims')
local PATH = windower.addon_path
local N, ROWS, FPS, KEEP, MOST = 16, 3, 6.4, 3, 12         -- frames of standing, rows, frames a second, how many bosses' attacks stay loaded, and how many go on at once
local M, stand, acts, frame = {}, nil, {}, 0
local PATIENCE = 4                               -- seconds before the still pictures step in for models that don't load
M.has = windower.file_exists(PATH .. 'models/0_1.png') and windower.file_exists(PATH .. 'anim.pack')

local function picture(path)
    local o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false, visible = false})
    o:hide(); o:path(path)
    return {o = o, at = os.clock(), n = frame}
end
local function loaded(q) return frame - q.n >= 4 and os.clock() - q.at > 0.4 end
local function put(q, x, y, w, h, c)
    if q.x ~= x or q.y ~= y then q.x, q.y = x, y; q.o:pos(x, y) end
    if q.w ~= w or q.h ~= h then q.w, q.h = w, h; q.o:size(w, h) end
    if c then
        local k = c[1] .. ',' .. c[2] .. ',' .. c[3]
        if q.c ~= k then q.c = k; q.o:color(c[1], c[2], c[3]) end
    end
    if not q.on then q.on = true; q.o:show() end
end
local function off(q) if q and q.on then q.on = false; q.o:hide() end end
local function each(a, f) for _, q in ipairs(a.list) do f(q) end; if a.back then f(a.back) end; if a.scene then f(a.scene) end end
local function gone(q) q.o:destroy() end

local function png(d) return d and d:sub(1, 8) == '\137PNG\r\n\26\n' and d:sub(-8, -5) == 'IEND' end
local function good(file, len)                   -- a frame taken out before, and whole
    local f = io.open(file, 'rb')
    if not f then return false end
    local d = f:read('*a')
    f:close()
    return #d == len and png(d)
end
local function unpack_one(g)                     -- one frame of an attack out of the pack; false when they're all there
    local f, a = FRAMES[g], acts[g]
    local i = #a.files + 1
    if i > #f / 2 then return false end
    local at, len = f[i * 2 - 1], f[i * 2]
    local to = ('%sanim/%d_act%d_%d.png'):format(PATH, g, i, len)
    if not good(to, len) then
        os.remove(to)
        if not windower.dir_exists(PATH .. 'anim') then windower.create_dir(PATH .. 'anim') end
        local src = io.open(PATH .. 'anim.pack', 'rb')
        if not src then a.bad = true; return false end
        src:seek('set', at)
        local data = src:read(len)
        src:close()
        local tmp = ('%sanim/%s_%d.tmp'):format(PATH, M.who or 'x', i)     -- (each game window writes a file of its own, then renames it)
        local out = data and #data == len and png(data) and io.open(tmp, 'wb')
        if not out then a.bad = true; return false end
        out:write(data); out:close()
        if not os.rename(tmp, to) then os.remove(tmp) end                  -- another window was first: the same picture
        a.fresh = os.clock()
    end
    a.files[i] = to
    return true
end
local function load_act(g, now)                  -- a little more of an attack; true if there was something to do
    local a = acts[g]
    if not a then a = {files = {}, list = {}}; acts[g] = a end
    a.used = now
    if a.bad or a.ok then return false end
    if unpack_one(g) then return true end
    if a.bad or a.fresh and now - a.fresh < 0.3 then return false end
    if not a.back then                           -- what covers the standing boss, made first so it's under the frames
        a.back = picture(PATH .. 'icons/white.png')
        local s = PATH .. 'bg/' .. g .. '.png'
        if windower.file_exists(s) then a.scene = picture(s) end
        return true
    end
    if #a.list < #a.files then a.list[#a.list + 1] = picture(a.files[#a.list + 1]); return true end
    if loaded(a.list[#a.list]) then a.ok = true end
    return false
end
local once = {}                                  -- those that attack only once
local acting = {}                                -- a boss's attack: when it began (false: as soon as it has loaded)
local hot_was, hot_at
function M.moving() return M.ready or M.has and not M.slow end      -- whether the still pictures should make room (while the models load, too)
function M.act(g) if M.has then acting[g], once[g] = false, true end end
local function hide_act(a) if a.at then each(a, off); a.at = nil end end
function M.stop()
    if stand then for _, q in ipairs(stand) do off(q) end end
    for _, a in pairs(acts) do hide_act(a) end
    M.on, acting, once = false, {}, {}
end
function M.destroy()
    if stand then for _, q in ipairs(stand) do gone(q) end end
    for _, a in pairs(acts) do each(a, gone) end
    stand, acts, acting, M.on, M.ready, M.slow, M.since = nil, {}, {}, false, nil, nil, nil
end
-- loads the standing ones, three a frame; true once they can be shown. Called before the window opens too, near the NPC
function M.warm(now)
    frame = frame + 1
    M.seen = now
    if M.ready then return true end
    stand, M.since = stand or {}, M.since or now
    for _ = 1, ROWS do
        local i = #stand                         -- row 0, 1, 2 of the first, then of the next
        if i >= N * ROWS then break end
        stand[i + 1] = picture(('%smodels/%d_%d.png'):format(PATH, i % ROWS, math.floor(i / ROWS) + 1))
    end
    if #stand >= N * ROWS and loaded(stand[#stand]) then M.ready, M.slow = true, nil end
    return M.ready or false
end
-- every frame while the window shows them. rows: where each row is; place: gem -> its tile {x, y, w, h, colour, scene = its background's
-- {x, y, w, h, colour} or nil, boss = {x, y, w, h}}; hot: the gem under the mouse. True when the still pictures should come or go
function M.tick(now, rows, place, hot)
    if not M.warm(now) then
        if now - M.since > PATIENCE and not M.slow then M.slow = true; return true end
        return false
    end
    local i = math.floor(now * FPS) % N
    for k, q in ipairs(stand) do
        if math.floor((k - 1) / ROWS) == i then local r = rows[(k - 1) % ROWS + 1]; put(q, r.x, r.y, r.w, r.h) end
    end
    for k, q in ipairs(stand) do if math.floor((k - 1) / ROWS) ~= i then off(q) end end
    -- attacks: the ones clicked, and the one under the mouse once it has been there a moment
    if hot ~= hot_was then hot_was, hot_at = hot, now end
    local going = 0
    for g = 0, 26 do
        local p = place[g]
        if p and p.on and going < MOST then going = going + 1; if acting[g] == nil then acting[g] = false end
        elseif acting[g] ~= nil and not once[g] then acting[g] = nil end      -- not picked any more: it just stands again
    end
    local todo = 2
    for g in pairs(acting) do while todo > 0 and load_act(g, now) do todo = todo - 1 end end
    if todo == 2 and hot and place[hot] and now - hot_at > 0.15 then load_act(hot, now) end
    for g, a in pairs(acts) do
        if a.bad then acting[g], once[g] = nil, nil end
        if acting[g] == false and a.ok then acting[g] = now end
        local p, n = place[g], acting[g] and math.floor((now - acting[g]) * FRAMES[g].fps) + 1
        if n and n > #a.list and p and p.on then acting[g], n = now, 1 end       -- picked: again and again
        if p and n and n <= #a.list then
            put(a.back, p.x, p.y, p.w, p.h, p.colour)
            if a.scene then if p.scene then put(a.scene, p.scene.x, p.scene.y, p.scene.w, p.scene.h, p.scene.colour) else off(a.scene) end end
            put(a.list[n], p.boss.x, p.boss.y, p.boss.w, p.boss.h)
            for k, q in ipairs(a.list) do if k ~= n then off(q) end end
            a.at = n
        elseif acting[g] then acting[g], once[g] = nil, nil; hide_act(a)
        else hide_act(a) end
    end
    local n, old = 0, nil
    for g, a in pairs(acts) do if acting[g] == nil and g ~= hot then n = n + 1; if not old or a.used < acts[old].used then old = g end end end
    if n > KEEP then each(acts[old], gone); acts[old] = nil end
    local first = M.told ~= stand
    M.on, M.told = true, stand
    return first
end
-- the window is shut, or shows something else: hidden, and after a while let go
function M.rest(now)
    if not stand then return end
    if M.on or next(acting) then M.stop() end
    if M.seen and now - M.seen > 60 then M.destroy() end
end
-- frames an earlier version took out into the anim folder and this one doesn't use
function M.tidy()
    if not windower.get_dir or not windower.dir_exists(PATH .. 'anim') then return end
    local ours = {}
    for g, f in pairs(FRAMES) do for i = 1, #f / 2 do ours[('%d_act%d_%d.png'):format(g, i, f[i * 2])] = true end end
    for _, f in ipairs(windower.get_dir(PATH .. 'anim') or {}) do
        if f:match('^%d+_%a+%d+_%d+%.png$') and not ours[f] then os.remove(PATH .. 'anim/' .. f) end
    end
end
return M

-- seginfo.lua - what your target in Sheol is weak to (//seg info), for Segments.
-- How much it takes from slashing, piercing and blunt, its best element, and a skull when Cruel Joke works on it. Only for
-- the monster you're targeting, in one of two places:
--   head   just above the monster's name, following it. Lua can't see the camera, so a small helper
--          (libs/SegEyes2-_AzureEyes.dll, source in src/) says where that is on screen. It draws and changes nothing.
--   box    a small box with every element. Also used when the helper can't start.
-- The numbers are SheolHelper's (Marian Arlt / Deridjian, BSD 3-Clause; see THIRD_PARTY_NOTICES.txt), Sheol B and C's
-- penalties included. They were gathered by players, so some may be off.
-- Only reads your target; nothing is sent to the game. Only the window you play shows it.

local texts = require('texts')
local images = require('images')
local TYPES, RES = require('odyssey_types'), require('odyssey_resistances')
local M = {}
local ctx
local DIR = windower.addon_path .. 'images/info/'
local NUM = dofile(DIR .. 'sizes.lua')           -- (ships with the addon: the width of each number picture)
local WEAPON = {{'Slashing', 'slash'}, {'Piercing', 'pierce'}, {'Blunt', 'blunt'}}
local ELEMENT = {'fire', 'ice', 'wind', 'earth', 'thunder', 'water', 'light', 'dark'}      -- the data's columns 5 to 12
local GOOD, BAD, SAME = {110, 240, 120}, {255, 105, 95}, {255, 255, 255}
local DEMO = {name = 'Nostos Skeleton', sheol = 'A'}

---------------------------------------------------------------- the numbers
local function has(list, v) for i = 2, #list do if list[i] == v then return true end end return false end
local memo = {}
function M.lookup(name, letter)
    local key = tostring(letter) .. ':' .. tostring(name)
    if memo[key] ~= nil then return memo[key] or nil end
    memo[key] = false
    local sheol = ({A = 1, B = 2, C = 3})[letter]
    if not sheol or not name or name:find('Halo', 1, true) then return nil end
    local agon = name:sub(1, 5) == 'Agon '
    local kind = (name:gsub('^Nostos ', '')):gsub('^Agon ', '')
    local family
    for f, list in pairs(TYPES) do if has(list, kind) then family = f; break end end
    if kind == 'Cleric' then family = sheol == 1 and 'Quadav' or sheol == 3 and 'Mamool' or family end      -- (listed twice)
    local tbl = RES[sheol]
    local row = family and tbl and tbl[agon and family or kind]
    if not row then return nil end
    -- what Sheol B and C take off (as SheolHelper has it)
    local phys, magic, second, second_type = 0, 0, 0, nil
    if agon then
        if sheol == 2 then phys = 0.375
        elseif sheol == 3 then
            phys, magic, second = 0.625, 0.125, 0.125
            second_type = family == 'Mamool' and 'Slashing' or family == 'Troll' and 'Piercing' or nil
        end
    elseif sheol == 2 then phys, magic = 0.25, 0.25
    elseif sheol == 3 then phys, magic = 0.5, 0.5 end
    local strong = TYPES[family][1]
    local function pct(v) return math.max(0, math.floor(v * 100 + 0.5)) end
    local r = {name = name, family = family, weapon = {}, element = {}, joke = (row[4] or 0) > 0, best = {}}
    for i = 1, 3 do
        local w = WEAPON[i][1]
        r.weapon[i] = pct(row[i] - (w == strong and phys or w == second_type and second or 0))
    end
    local off = (strong == 'Magic' or agon and sheol == 3) and magic or 0
    local top = -1
    for i = 1, 8 do r.element[i] = pct(row[i + 4] - off); top = math.max(top, r.element[i]) end
    for i = 1, 8 do if r.element[i] == top then r.best[#r.best + 1] = i end end
    r.top = top
    memo[key] = r
    return r
end
local function shade(p) return p > 100 and GOOD or p < 100 and BAD or SAME end

---------------------------------------------------------------- pictures: made once, moved and reused
local function pool()
    local P = {o = {}, n = 0}
    function P.start() P.n = 0 end
    function P.put(file, x, y, w, h, c, a)
        P.n = P.n + 1
        local e = P.o[P.n]
        if not e then
            e = {i = images.new({pos = {x = -6000, y = -6000}, size = {width = 1, height = 1}, color = {alpha = 0, red = 255, green = 255, blue = 255},
                texture = {fit = false}, draggable = false})}
            P.o[P.n] = e
        end
        c, a = c or SAME, a or 255
        x, y, w, h = math.floor(x + 0.5), math.floor(y + 0.5), math.max(1, math.floor(w + 0.5)), math.max(1, math.floor(h + 0.5))
        if e.file ~= file then e.i:path(DIR .. file .. '.png'); e.file = file end
        if e.c ~= c then e.i:color(c[1], c[2], c[3]); e.c = c end
        if e.w ~= w or e.h ~= h then e.i:size(w, h); e.w, e.h = w, h end
        if e.x ~= x or e.y ~= y then e.i:pos(x, y); e.x, e.y = x, y end
        if e.a ~= a then e.i:alpha(a); e.a = a end
        if not e.on then e.i:show(); e.on = true end
    end
    function P.finish(n)                         -- whatever wasn't used this time goes
        for k = (n or P.n) + 1, #P.o do local e = P.o[k]; if e.on then e.i:hide(); e.on = false end end
    end
    function P.hide() P.finish(0) end
    return P
end
-- a row of {picture, number}: how wide it is, and drawing it, in the pictures' own size times k
local IC, WIC, GAP, NH, STEP = 32, 42, 12, 32, 39         -- (the weapons are drawn a little bigger, being the game's own models)
local function row_width(r)
    local w = 0
    for i, it in ipairs(r) do w = w + (i > 1 and (it.tight and 2 or GAP) or 0) + (it.icon and (it.big and WIC or IC) or 0) + (it.n and NUM[it.n] or 0) end
    return w
end
local function draw_row(P, r, x, y, k, a)
    for i, it in ipairs(r) do
        if i > 1 then x = x + (it.tight and 2 or GAP) * k end
        if it.icon then
            local s = (it.big and WIC or IC) * k
            P.put(it.icon, x, y + (NH * k - s) / 2, s, s, nil, a); x = x + s
        end
        if it.n and NUM[it.n] then P.put('n' .. it.n, x, y, NUM[it.n] * k, NH * k, shade(it.n), a); x = x + NUM[it.n] * k end
    end
end
local function rows_of(r)
    if r.rows then return r.rows end
    local one, two = {}, {}
    for i = 1, 3 do one[i] = {icon = WEAPON[i][2], n = r.weapon[i], big = true} end
    for i, e in ipairs(r.best) do two[i] = {icon = ELEMENT[e], tight = i > 1} end
    two[#two + 1] = {n = r.top, tight = true}
    if r.joke then two[#two + 1] = {icon = 'joke'} end
    r.rows = {one, two}
    return r.rows
end

---------------------------------------------------------------- the helper
local E = {}
function M.eyes()
    if not E.tried then
        E.tried = true
        package.cpath = package.cpath .. ';' .. windower.addon_path:gsub('\\', '/') .. 'libs/?.dll'
        -- (Lua leaves out what's before the hyphen when it looks for the start of the helper: our own copy, AzureEyes inside)
        local ok, m = pcall(require, 'SegEyes2-_AzureEyes')
        if not ok and package.loadlib then       -- the same by hand, in case this Lua doesn't know that rule
            local f = package.loadlib(windower.addon_path .. 'libs/SegEyes2-_AzureEyes.dll', 'luaopen__AzureEyes')
            if f then ok, m = pcall(f) end
        end
        if ok and type(m) == 'table' and m.start and m.get and m.watch and m.clear then E.m = m else E.why = tostring(m) end
    end
    if E.m and not E.on and os.clock() - (E.t or -10) > 2 then
        E.t = os.clock()
        local ok, st = pcall(E.m.start)
        E.on = ok and tostring(st):sub(1, 7) == 'running'
        E.why = tostring(st)
    end
    return E.on and E.m or nil
end
local function eyes_off()
    if E.m then pcall(E.m.clear); if E.on then pcall(E.m.stop) end end
    E.on = false
end
-- how far above its feet the tag goes. The game makes a monster's outline taller while it fights but its name stays put, so
-- the height it had while idle is the one kept, by name.
local tall = {}
local function height(m, now)
    if E.hid == m.id and now - E.ht < 1 then return E.h end
    local ok, g = pcall(E.m.height or function() end, m.index)
    g = ok and type(g) == 'number' and g or nil
    local n = (m.name or ''):lower()
    if g and m.status == 0 then tall[n] = g end
    local sz = tonumber(m.model_size) or 0
    local h = tall[n] or (E.hid == m.id and E.raw) or g or (sz > 0 and math.max(1.6, math.min(12, sz * 1.7))) or 2.4
    E.raw = h
    if n:find('worm', 1, true) then h = 3.3                                   -- sinks into the ground while idle
    elseif n:find('bat', 1, true) then h = h - 0.8                            -- wings far above the name
    elseif n:find('bird', 1, true) or n:find('colibri', 1, true) then h = h - 0.6 end
    E.hid, E.ht, E.h = m.id, now, h + 0.6                                     -- clear of the name and the game's arrow
    return E.h
end

---------------------------------------------------------------- over the monster's head
local head = {P = pool()}
local function head_hide() head.P.hide(); head.geo, head.born = nil, nil end
local function covered(x, y, w, h)               -- under an open window (ours or another addon's): the tag gives way
    local function over(a, b, c, d) return x < c and x + w > a and y < d and y + h > b end
    for _, r in ipairs(ctx.windows()) do if over(r.x, r.y, r.x + r.w, r.y + r.h) then return true end end
    for _, r in ipairs(require('ontop').others()) do if over(r.x1, r.y1, r.x2, r.y2) then return true end end
    return false
end
local scr = {t = -9, x = 1920, y = 1080}
local function head_step(m, r, now)
    local e = E.m
    local up = height(m, now)
    if E.watching ~= m.index or math.abs((E.up or 0) - up) > 0.02 then
        pcall(e.clear); pcall(e.watch, m.index, up)
        E.watching, E.up = m.index, up
    end
    if now - scr.t > 1 then
        scr.t = now
        local ws = windower.get_windower_settings() or {}
        scr.x, scr.y = ws.ui_x_res or 1920, ws.ui_y_res or 1080
    end
    local ok, sx, sy, depth, vw, vh = pcall(e.get, m.index)
    if not (ok and sx and vw and vw > 0 and vh and vh > 0) then return head_hide() end
    local d = ctx.data()
    local k = scr.y / 1080 * 0.7 * (d.info_hsize or 100) / 100 * math.max(0.6, math.min(1.1, 11 / math.max(depth or 11, 1)))
    local rows = rows_of(r)
    local w1, w2 = row_width(rows[1]), row_width(rows[2])
    local w, h = math.max(w1, w2) * k, (NH + STEP) * k
    local cx = sx * scr.x / vw + (d.info_hx or 0) * k
    local x, y = cx - w / 2, sy * scr.y / vh + (d.info_hy or 0) * k - h
    if covered(x, y, w, h) then return head_hide() end
    if head.id ~= m.id then head.id, head.born = m.id, nil end
    head.born = head.born or now
    local a = math.floor(255 * math.max(0, math.min(1, (now - head.born) / 0.25)))
    head.geo = {x = x, y = y, w = w, h = h, k = k}
    head.P.start()
    draw_row(head.P, rows[1], cx - w1 / 2 * k, y, k, a)
    draw_row(head.P, rows[2], cx - w2 / 2 * k, y + STEP * k, k, a)
    head.P.finish()
end

---------------------------------------------------------------- the box
local box = {P = pool()}
local function solid(r, g, b, a)
    return images.new({color = {alpha = a, red = r, green = g, blue = b}, texture = {fit = false}, size = {width = 10, height = 10}, draggable = false})
end
local function box_make()
    if box.bg then return end
    box.bg, box.top, box.line = solid(10, 13, 26, 225), solid(46, 30, 78, 240), solid(255, 196, 70, 255)
    local function t(bold)
        return texts.new('', {pos = {x = -6000, y = -6000}, text = {font = 'Consolas', size = 10, stroke = {width = 1, alpha = 220, red = 0, green = 0, blue = 0}},
            bg = {visible = false}, flags = {draggable = false, bold = bold}})
    end
    box.t = {t(true), t(false), t(false)}
end
local function box_hide()
    if not box.vis then return end
    box.vis, box.geo, box.key = false, nil, nil
    for _, o in ipairs({box.bg, box.top, box.line}) do o:hide() end
    for _, t in ipairs(box.t) do t:hide() end
    box.P.hide()
end
local function box_layout(r)
    box_make()
    local d = ctx.data()
    local s = d.info_size or 10
    local x, y = d.info_x or 60, d.info_y or 300
    local k = s * 1.7 / NH
    local pad, rh = math.floor(s * 0.9), math.floor(NH * k + s * 0.35)
    local cell = math.floor((IC + 76) * k + s * 0.6)                          -- room for 125% in every place
    local W = pad * 2 + cell * 4
    local th = math.floor(s * 2.2)
    local ty = y + th + 2 + pad
    local more = math.floor(5 * k)                                            -- the weapons' row is taller
    local H = th + 2 + pad + rh * 3 + more * 2 + math.floor(s * 2.0) + pad
    local function rect(o, a, b, c, e) o:pos(a, b); o:size(c, e); o:show() end
    rect(box.bg, x, y, W, H); rect(box.top, x, y, W, th); rect(box.line, x, y + th, W, 2)
    box.P.start()
    local function cellp(cx, cy, icon, n, big)
        local w = ((big and WIC or IC) + (NUM[n] or 0)) * k
        draw_row(box.P, {{icon = icon, n = n, big = big}}, cx - w / 2, cy, k, 255)
    end
    for i = 1, 3 do cellp(x + W * (2 * i - 1) / 6, ty + more, WEAPON[i][2], r.weapon[i], true) end
    for i = 1, 8 do cellp(x + pad + cell * ((i - 1) % 4 + 0.5), ty + more * 2 + rh * (1 + math.floor((i - 1) / 4)), ELEMENT[i], r.element[i]) end
    box.P.finish()
    local by = ty + more * 2 + rh * 3 + math.floor(s * 0.15)
    local said = {{r.name, 255, 240, 190}, {r.family, 190, 165, 235}, {'Cruel Joke: ' .. (r.joke and 'Works' or 'No'), r.joke and 110 or 150, r.joke and 240 or 150, r.joke and 120 or 170}}
    for i, t in ipairs(box.t) do
        local q = said[i]
        t:font('Consolas'); t:size(s); t:text(q[1]); t:color(q[2], q[3], q[4]); t:show()
    end
    box.geo = {x = x, y = y, w = W, h = H, th = th, by = by, s = s, pad = pad}
    box.vis, box.settle = true, 12                -- (a text's real width is only known some frames after it changed)
end
local function box_words()                       -- the words, by their real widths: the family on the right, Cruel Joke in the middle
    local g = box.geo
    local ty = g.y + math.floor((g.th - g.s * 1.6) / 2)
    local function wide(t, str) local w = t:extents(); return w and w > 0 and w or #str * g.s * 0.8 end
    box.t[1]:pos(g.x + g.pad, ty)
    box.t[2]:pos(math.floor(g.x + g.w - g.pad - wide(box.t[2], box.t[2]:text())), ty)
    box.t[3]:pos(math.floor(g.x + (g.w - wide(box.t[3], box.t[3]:text())) / 2), g.by)
end
local function box_step(r)
    local d = ctx.data()
    local key = ('%s|%s|%s|%s|%s'):format(r.name, tostring(r.top), tostring(d.info_x), tostring(d.info_y), tostring(d.info_size)) .. table.concat(r.weapon, ',')
    if box.key ~= key then box_layout(r); box.key = key end
    if box.settle > 0 then box.settle = box.settle - 1; box_words() end
end

---------------------------------------------------------------- every frame
local demo, now_id, info = false, nil, nil
function M.hide() head_hide(); box_hide(); if E.watching then pcall(E.m.clear); E.watching = nil end end
function M.where()                               -- 'head' or 'box', as things are now
    return ctx.data().info_mode ~= 'box' and M.eyes() and 'head' or 'box'
end
local cut_t, cut = -9, false
function M.step(now)
    local on = demo or ctx.data().info ~= false and ctx.active()
    if not on then
        if E.on or head.geo or box.vis then M.hide(); eyes_off(); E.t = nil end
        return
    end
    if now - cut_t > 0.5 then
        cut_t = now
        local p = windower.ffxi.get_player()
        cut = not p or p.status == 4             -- a cutscene
    end
    local m = not cut and windower.ffxi.get_mob_by_target('t') or nil
    local r
    if demo then
        r = M.lookup(DEMO.name, DEMO.sheol)
        m = m or not cut and windower.ffxi.get_mob_by_target('me') or nil
    elseif m and m.spawn_type == 16 and (m.hpp or 0) > 0 then
        r = M.lookup(m.name, ctx.sheol())
    end
    if not m or not r then return M.hide() end
    if M.where() == 'head' then box_hide(); head_step(m, r, now)
    else
        head_hide()
        if E.on then eyes_off(); E.watching, E.t = nil, nil end      -- not needed for the box
        box_step(r)
    end
end

---------------------------------------------------------------- mouse: drag it any time, Ctrl + wheel resizes it
local drag
local function inside(g, x, y) return g and x >= g.x and y >= g.y and x <= g.x + g.w and y <= g.y + g.h end
function M.at(x, y) return inside(head.geo, x, y) or inside(box.vis and box.geo, x, y) or false end
function M.busy() return drag ~= nil end
function M.mouse(type, x, y, delta, ctrl)
    local d = ctx.data()
    if type == 0 and drag then
        if drag.k then d.info_hx, d.info_hy = drag.hx + (x - drag.x) / drag.k, drag.hy + (y - drag.y) / drag.k
        else d.info_x, d.info_y = drag.hx + x - drag.x, drag.hy + y - drag.y end
        return true
    elseif type == 2 and drag then
        drag = nil
        for _, k in ipairs({'info_hx', 'info_hy', 'info_x', 'info_y'}) do if d[k] then d[k] = math.floor(d[k] + 0.5) end end
        ctx.save()
        return true
    elseif type == 1 and inside(head.geo, x, y) then
        drag = {x = x, y = y, k = head.geo.k, hx = d.info_hx or 0, hy = d.info_hy or 0}
        return true
    elseif type == 1 and box.vis and inside(box.geo, x, y) then
        drag = {x = x, y = y, hx = box.geo.x, hy = box.geo.y}
        return true
    elseif type == 10 and ctrl and M.at(x, y) then
        M.size(delta > 0 and 1 or -1, head.geo ~= nil)
        return true
    end
    return false
end
function M.size(step, over)
    local d = ctx.data()
    if over then d.info_hsize = math.max(50, math.min(200, (d.info_hsize or 100) + step * 10))
    else d.info_size = math.max(6, math.min(20, (d.info_size or 10) + step)) end
    ctx.save()
end

---------------------------------------------------------------- //seg info
function M.command(arg)
    local d = ctx.data()
    arg = (arg or ''):lower()
    if arg == 'demo' then
        demo = not demo
        ctx.msg(demo and 'Mob info demo: made-up numbers over your target, or over you with no target. //seg info demo again to stop.' or 'Mob info demo off.')
        return
    elseif arg == 'reset' then
        d.info_hx, d.info_hy, d.info_hsize, d.info_x, d.info_y, d.info_size = nil, nil, nil, nil, nil, nil
        ctx.save(); ctx.msg('Mob info: place and size back to normal.')
        return
    elseif arg == 'head' or arg == 'box' then d.info, d.info_mode = true, arg
    elseif arg == 'on' then d.info = true
    elseif arg == 'off' then d.info = false
    elseif arg == '' then d.info = d.info == false
    else ctx.msg('//seg info on | off | head | box | demo | reset'); return end
    ctx.save()
    if d.info == false then ctx.msg('Mob info off.'); return end
    local want = d.info_mode ~= 'box'
    local fail = want and (not windower.file_exists(windower.addon_path .. 'libs/SegEyes2-_AzureEyes.dll') or E.tried and not E.m)
    ctx.msg('Mob info on: ' .. (fail and 'in a box, since the helper for over the head (libs/SegEyes2-_AzureEyes.dll) is missing or was blocked.'
        or want and "above your target's head in Sheol. //seg info box puts it in a box." or 'in a box, for your target in Sheol. //seg info head puts it above the monster.'))
end
function M.init(c) ctx = c end
function M.unload() M.hide(); eyes_off() end
return M

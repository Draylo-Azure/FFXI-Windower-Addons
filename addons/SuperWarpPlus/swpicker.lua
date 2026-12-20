--[[
    SuperWarpPlus picker window (//sw menu) - Draylo.

    The destinations of the warp NPC you're standing at, with an icon per row: click one to warp; right-click it to make
    it a favorite (or not). Me / Party / All picks who goes. Last and Back are one click. Theme opens a list of the
    themes. Drag the title bar to move it, mouse wheel scrolls, Ctrl + wheel resizes, Esc or X closes.

    Windower draws all text over all pictures, so a window made of pictures would let other addons' words show through.
    The window's backgrounds are "slabs" instead (text whose background is the colour wanted, as AutoWS does it), made
    fresh each time it opens so they're the newest text on screen. Only the icon column on the left is pictures.
]]
local texts = require('texts')
local images = require('images')

return function(SW, P)
    local K = {open = false, want = false, level = 'zones', zone = nil, top = 0, items = {}, hover = nil, objs = nil}
    local st = SW.st
    local maps = SW.maps
    local ICONS = windower.addon_path .. 'icons/'
    local ROWS = 12
    local function round(n) return math.floor(n + 0.5) end

    ---------------------------------------------------------------- slabs (AutoWS's, by Draylo)
    local slab_m = nil
    local probe1 = texts.new(('.'):rep(100), {pos = {x = -6000, y = -6000}, text = {font = 'Consolas', size = 1, alpha = 0, stroke = {width = 0, alpha = 0}},
        bg = {visible = false, alpha = 0}, flags = {draggable = false}, padding = 0})
    local probe2 = texts.new(('.\n'):rep(10) .. '.', {pos = {x = -6000, y = -6000}, text = {font = 'Consolas', size = 1, alpha = 0, stroke = {width = 0, alpha = 0}},
        bg = {visible = false, alpha = 0}, flags = {draggable = false}, padding = 0})
    probe1:show(); probe2:show()
    local function slab_render(o)
        if not o.vis or o.w < 1 or o.h < 1 or not slab_m then o.t:hide(); return end
        local cw, lh, step = slab_m.cw, slab_m.lh, slab_m.step or slab_m.lh
        local pad = math.max(0, math.floor((o.h - lh) / 2))
        local lines = 1
        if o.w - pad * 2 < cw then
            pad = math.max(0, math.floor((o.w - cw) / 2))
            lines = math.max(1, math.floor((o.h - pad * 2 - lh) / step + 1 + 0.5))
        end
        local n = math.max(1, math.floor((o.w - pad * 2) / cw + 0.5))
        local line, t = ('.'):rep(n), {}
        for i = 1, lines do t[i] = line end
        o.t:pad(pad); o.t:text(table.concat(t, '\n'))
        o.t:bg_color(o.c[1], o.c[2], o.c[3]); o.t:bg_alpha(o.a)
        o.t:pos(o.x, o.y); o.t:show()
    end
    local Slab = {}
    Slab.__index = Slab
    function Slab:put(x, y, w, h) self.x, self.y, self.w, self.h = round(x), round(y), round(w), round(h); slab_render(self) end
    function Slab:show() self.vis = true; slab_render(self) end
    function Slab:hide() self.vis = false; self.t:hide() end
    function Slab:color(c, a) self.c = {c[1], c[2], c[3]}; if a then self.a = a end; self.t:bg_color(c[1], c[2], c[3]); self.t:bg_alpha(self.a) end
    function Slab:destroy() self.t:destroy() end
    local function slab(c, a)
        local o = setmetatable({x = 0, y = 0, w = 0, h = 0, a = a or 255, c = {c[1], c[2], c[3]}, vis = false,
            t = texts.new('', {pos = {x = -6000, y = -6000}, text = {font = 'Consolas', size = 1, alpha = 0, stroke = {width = 0, alpha = 0}},
                bg = {visible = true, alpha = a or 255, red = c[1], green = c[2], blue = c[3]}, flags = {draggable = false}, padding = 0})}, Slab)
        o.t:hide()
        return o
    end

    ---------------------------------------------------------------- measuring the row font
    local FM = {}                                   -- [size] = {cw, lh}
    local fm_probe = nil
    local function want_measure(fs)
        if FM[fs] or (fm_probe and fm_probe.fs == fs) then return end
        if fm_probe then fm_probe.t:destroy() end
        fm_probe = {fs = fs, t = texts.new(('M'):rep(20), {pos = {x = -6000, y = -6000}, text = {font = 'Consolas', size = fs, alpha = 0,
            stroke = {width = 0, alpha = 0}}, bg = {visible = false}, flags = {draggable = false}, padding = 0})}
        fm_probe.t:show()
    end

    ---------------------------------------------------------------- what's listed
    local function natural(a, b)
        local na, nb = tonumber(a), tonumber(b)
        if na and nb then return na < nb end
        if na then return true end
        if nb then return false end
        return tostring(a) < tostring(b)
    end
    local function who_word() local w = st().picker.who; return w == 'all' and 'a' or w == 'party' and 'p' or nil end
    local function real_subs(zd)
        local subs, alias = {}, {}
        for sname, sd in pairs(zd) do
            if type(sd) == 'table' then
                if sd.shortcut then alias[sd.shortcut] = alias[sd.shortcut] and (alias[sd.shortcut] .. ', ' .. sname) or sname
                elseif sd.index then subs[#subs + 1] = sname end
            end
        end
        table.sort(subs, natural)
        return subs, alias
    end
    local function zone_names(map)
        local l = {}
        for zname, zd in pairs(map.warpdata) do
            if type(zd) == 'table' and not zd.shortcut then l[#l + 1] = zname end
        end
        table.sort(l)
        return l
    end

    local DEMO_FAVS = {{name = 'home', map = 'homepoints', zone = 'Port Jeuno', sub = '2'}, {name = 'ahturhgan', map = 'homepoints', zone = 'Aht Urhgan Whitegate', sub = '2'}}
    local function build_items()
        local items = {}
        local map_key = K.map_key
        local map = map_key and maps[map_key]
        local zone_id = (windower.ffxi.get_info() or {}).zone
        if K.level == 'theme' then
            items[#items + 1] = {label = '< Back', icon = 'back', act = 'level', to = K.prev_level or 'zones'}
            for _, t in ipairs(P.THEMES) do
                local on = st().theme == t[1]
                items[#items + 1] = {label = (on and '> ' or '  ') .. P.cap(t[1]), icon = map_key or 'homepoints', act = 'theme', name = t[1], on = on}
            end
            return items
        end
        local favs = K.demo and DEMO_FAVS or P.data().favs
        if not map then
            for _, fv in ipairs(favs) do
                if maps[fv.map] then
                    items[#items + 1] = {label = fv.name, info = P.SYSTEM_NAME[fv.map] or fv.map, icon = 'star_on', act = 'go', map = fv.map, zone = fv.zone, sub = fv.sub, fav = true}
                end
            end
            items[#items + 1] = {label = 'Stand At A Warp NPC For Its Full List', icon = nil, act = 'none', dim = true}
            return items
        end
        if K.level == 'subs' and K.zone and map.warpdata[K.zone] then
            items[#items + 1] = {label = '< ' .. K.zone, icon = 'back', act = 'level', to = 'zones'}
            local subs, alias = real_subs(map.warpdata[K.zone])
            for _, sname in ipairs(subs) do
                local fv = P.fav_of(map_key, K.zone, sname)
                local un = P.unlocked(map_key, K.zone, sname)
                local label = (tostring(sname):match('^%d+$') and ('#' .. sname) or sname) .. (alias[sname] and ('  ' .. alias[sname]) or '')
                items[#items + 1] = {label = label, info = un == false and 'Locked' or (fv and 'Favorite' or ''), icon = un == false and 'lock' or (fv and 'star_on' or map_key),
                    act = 'go', map = map_key, zone = K.zone, sub = sname, dim = un == false}
            end
            return items
        end
        -- sub commands (Enter, Exit, Set...)
        if map.sub_commands then
            local cmds = {}
            for c in pairs(map.sub_commands) do
                -- only actions the NPC you're at can do (no "Enter" at a town's Abyssea warp NPC)
                local ok, npc, dist = pcall(function()
                    if not map.zone_npc_list then return true, 0 end
                    return SW.find_npc(map.zone_npc_list(c))
                end)
                local shown = true
                if map.action_shown then shown = map.action_shown(c, zone_id) end
                if K.demo or (shown and ok and npc and (dist or 0) <= 20 ^ 2) then cmds[#cmds + 1] = c end
            end
            table.sort(cmds)
            for _, c in ipairs(cmds) do
                local label = (map_key == 'homepoints' and c == 'set') and 'Set As Home Point' or P.cap(c)
                items[#items + 1] = {label = label, info = 'Action', icon = map_key, act = 'sub', map = map_key, cmd = c}
            end
        end
        for _, fv in ipairs(favs) do
            if fv.map == map_key then
                items[#items + 1] = {label = P.dest_label(fv.zone, fv.sub), info = fv.name, icon = 'star_on', act = 'go', map = map_key, zone = fv.zone, sub = fv.sub, fav = true}
            end
        end
        -- Abyssea from a town NPC: each zone goes straight to its Cavernous Maw (other maps' defaults would hide choices)
        local auto_sub = nil
        if map_key == 'abyssea' and map.auto_select_sub_zone and zone_id then
            local ok, r = pcall(map.auto_select_sub_zone, zone_id, {zone = '', legacy = true})
            auto_sub = ok and r or nil
        end
        for _, zname in ipairs(zone_names(map)) do
            local zd = map.warpdata[zname]
            if zd.index then
                local un = P.unlocked(map_key, zname)
                items[#items + 1] = {label = zname, info = un == false and 'Locked' or '', icon = un == false and 'lock' or map_key, act = 'go', map = map_key, zone = zname, dim = un == false}
            else
                local subs = real_subs(zd)
                if auto_sub and zd[auto_sub] then
                    local un = P.unlocked(map_key, zname, auto_sub)
                    items[#items + 1] = {label = zname, info = un == false and 'Locked' or '', icon = un == false and 'lock' or map_key, act = 'go', map = map_key, zone = zname, sub = auto_sub, dim = un == false}
                elseif #subs == 1 then
                    local un = P.unlocked(map_key, zname, subs[1])
                    items[#items + 1] = {label = zname, info = un == false and 'Locked' or '', icon = un == false and 'lock' or map_key, act = 'go', map = map_key, zone = zname, sub = subs[1], dim = un == false}
                elseif #subs > 1 then
                    local locked = 0
                    for _, sn in ipairs(subs) do if P.unlocked(map_key, zname, sn) == false then locked = locked + 1 end end
                    items[#items + 1] = {label = zname, info = #subs .. ' >', icon = locked == #subs and 'lock' or map_key, act = 'zone', zone = zname, dim = locked == #subs}
                end
            end
        end
        return items
    end

    ---------------------------------------------------------------- building the window
    local function destroy()
        if not K.objs then return end
        for _, o in ipairs(K.objs.all) do pcall(function() o:hide(); o:destroy() end) end
        K.objs = nil
    end
    local function new_text(o, s, size, font, bold, col)
        local t = texts.new(s or '', {pos = {x = -6000, y = -6000}, text = {font = font or 'Consolas', size = size, red = col and col[1] or 235,
            green = col and col[2] or 235, blue = col and col[3] or 235, stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}},
            bg = {visible = false}, flags = {bold = bold or false, draggable = false}, padding = 0})
        t:hide()
        o.all[#o.all + 1] = t
        return t
    end
    local function new_img(o, w, h, c, a, path)
        local im = images.new({color = {alpha = a or 255, red = c and c[1] or 255, green = c and c[2] or 255, blue = c and c[3] or 255},
            texture = path and {path = path, fit = false} or {fit = false}, pos = {x = -6000, y = -6000}, size = {width = w, height = h}, draggable = false})
        im:hide()
        o.all[#o.all + 1] = im
        return im
    end
    local function new_slab(o, c, a) local s = slab(c, a); o.all[#o.all + 1] = s; return s end

    local function mix(c, k, add) add = add or 0; return {math.min(255, math.floor(c[1] * k + add)), math.min(255, math.floor(c[2] * k + add)), math.min(255, math.floor(c[3] * k + add))} end
    local fill

    local function build()
        destroy()
        local th = P.theme()
        local k = math.max(0.6, math.min(2, tonumber(st().picker.size) or 1))
        local fs = math.max(7, round(10 * k))
        local m = FM[fs]
        local cw, lh = m.cw, m.lh
        local pad, LS, ic = round(6 * k), round(32 * k), round(22 * k)
        local rh = lh + round(8 * k)
        local sbw = math.max(3, round(5 * k))
        local cols = 38
        local W = LS + pad + cols * cw + pad + sbw + 2
        local hh = round(rh * 1.2)
        local has_quick = (P.data().last ~= nil or P.data().back ~= nil)
        local y_who = hh
        local y_quick = y_who + rh
        local y_list = y_quick + (has_quick and rh or 0)
        local y_foot = y_list + ROWS * rh
        local H = y_foot + round(lh * 1.3) + pad
        local sw = windower.get_windower_settings().ui_x_res or 1920
        local sh = windower.get_windower_settings().ui_y_res or 1080
        local x0, y0 = tonumber(st().picker.x) or -1, tonumber(st().picker.y) or 140
        if x0 < 0 then x0 = round((sw - W) / 2) end
        x0 = math.max(0, math.min(sw - W, x0)); y0 = math.max(0, math.min(sh - H, y0))
        local bgc = th.bg[4] >= 120 and th.bg or mix(th.btn, 0.45)
        local o = {all = {}, k = k, fs = fs, cw = cw, lh = lh, pad = pad, LS = LS, ic = ic, rh = rh, sbw = sbw, cols = cols, W = W, H = H,
            hh = hh, y_who = y_who, y_quick = y_quick, y_list = y_list, y_foot = y_foot, has_quick = has_quick, x = x0, y = y0, th = th}
        K.objs = o
        K.geo = {x = x0, y = y0, w = W, h = H}

        -- pictures first (under everything): the icon column and the edge
        o.strip = new_img(o, LS, H, mix(bgc, 0.7), 240)
        local bc = th.border or {150, 160, 180, 255, 1}
        local bw = math.max(1, bc[5] or 1)
        o.edges = {new_img(o, W, bw, bc, bc[4] or 255), new_img(o, W, bw, bc, bc[4] or 255), new_img(o, bw, H, bc, bc[4] or 255), new_img(o, bw, H, bc, bc[4] or 255)}
        o.hicon = new_img(o, ic, ic, nil, 255)
        o.wicon = new_img(o, ic, ic, nil, 255)
        o.qicon = new_img(o, ic, ic, nil, 255)
        o.ricons = {}
        for i = 1, ROWS do o.ricons[i] = new_img(o, round(ic * 0.86), round(ic * 0.86), nil, 255) end

        -- slabs (text backgrounds), oldest first
        o.body = new_slab(o, bgc, 238)
        o.head = new_slab(o, th.btn, 255)
        o.close_bg = new_slab(o, mix(th.btn, 1.3, 10), 255)
        o.theme_bg = new_slab(o, mix(th.btn, 1.3, 10), 255)
        o.who_bg = {new_slab(o, th.btn, 255), new_slab(o, th.btn, 255), new_slab(o, th.btn, 255)}
        o.q_bg = {new_slab(o, th.btn, 255), new_slab(o, th.btn, 255)}
        o.hl = new_slab(o, th.btn_on, 210)
        o.track = new_slab(o, mix(bgc, 0.5), 255)
        o.thumb = new_slab(o, th.btn_on, 255)

        -- words, last (on top)
        o.title = new_text(o, '', round(11 * k), 'Arial', true, {255, 225, 140})
        o.close = new_text(o, ' X ', fs, 'Consolas', true, {255, 255, 255})
        o.theme_t = new_text(o, ' Theme ', fs, 'Consolas', false, {240, 240, 245})
        o.who_t = {new_text(o, 'Me', fs), new_text(o, 'Party', fs), new_text(o, 'All', fs)}
        o.q_t = {new_text(o, '', fs), new_text(o, 'Back', fs)}
        o.rows = {}
        for i = 1, ROWS do o.rows[i] = new_text(o, '', fs) end
        o.foot = new_text(o, 'Right-Click: Favorite    Ctrl+Wheel: Size', math.max(6, round(8 * k)), 'Arial', false, {180, 182, 195})
        P.picker_place()
        fill()
        for _, ob in ipairs(o.all) do
            local mt = getmetatable(ob)
            if mt == Slab then if ob.vis_wanted ~= false then ob:show() end else end
        end
        -- shown only once everything is in place (nothing flashes at the top left)
        for _, ob in ipairs(o.all) do if getmetatable(ob) ~= Slab and not ob.__keep_hidden then ob:show() end end
        P.picker_place()
        pcall(function() require('ontop').focus() end)
    end

    -- everything's place on screen (also while dragging)
    function P.picker_place()
        local o = K.objs
        if not o then return end
        local x, y, W, H, LS, pad, rh, ic = o.x, o.y, o.W, o.H, o.LS, o.pad, o.rh, o.ic
        local bw = (o.th.border and o.th.border[5]) or 1
        o.strip:pos(x, y)
        o.edges[1]:pos(x, y); o.edges[2]:pos(x, y + H - bw); o.edges[3]:pos(x, y); o.edges[4]:pos(x + W - bw, y)
        local icx = x + round((LS - ic) / 2)
        o.hicon:pos(icx, y + round((o.hh - ic) / 2))
        o.wicon:pos(icx, y + o.y_who + round((rh - ic) / 2))
        o.qicon:pos(icx, y + o.y_quick + round((rh - ic) / 2))
        local ric = round(ic * 0.86)
        for i = 1, ROWS do o.ricons[i]:pos(x + round((LS - ric) / 2), y + o.y_list + (i - 1) * rh + round((rh - ric) / 2)) end
        -- the backgrounds sit inside the edge, so the edge (a picture) shows all the way round
        o.body:put(x + LS, y + bw, W - LS - bw, H - bw * 2)
        o.head:put(x + LS, y + bw, W - LS - bw, o.hh - bw)
        local bwid = round(o.cw * 3 + 2)
        o.close_r = {x = W - pad - bwid, y = round((o.hh - rh) / 2) + 1, w = bwid, h = rh - 2}
        o.close_bg:put(x + o.close_r.x, y + o.close_r.y, o.close_r.w, o.close_r.h)
        local twid = round(o.cw * 7 + 2)
        o.theme_r = {x = o.close_r.x - pad - twid, y = o.close_r.y, w = twid, h = o.close_r.h}
        o.theme_bg:put(x + o.theme_r.x, y + o.theme_r.y, o.theme_r.w, o.theme_r.h)
        local cx, cwid = LS + pad, W - LS - pad * 2
        o.who_r = {}
        local seg = (cwid - pad * 2) / 3
        for i = 1, 3 do
            o.who_r[i] = {x = round(cx + (i - 1) * (seg + pad)), y = o.y_who + 2, w = round(seg), h = rh - 4}
            o.who_bg[i]:put(x + o.who_r[i].x, y + o.who_r[i].y, o.who_r[i].w, o.who_r[i].h)
        end
        o.q_r = {}
        if o.has_quick then
            local q1 = round(cwid * 0.68)
            o.q_r[1] = {x = cx, y = o.y_quick + 2, w = q1, h = rh - 4}
            o.q_r[2] = {x = cx + q1 + pad, y = o.y_quick + 2, w = cwid - q1 - pad, h = rh - 4}
            for i = 1, 2 do o.q_bg[i]:put(x + o.q_r[i].x, y + o.q_r[i].y, o.q_r[i].w, o.q_r[i].h) end
        else
            for i = 1, 2 do o.q_bg[i]:hide() end
        end
        o.list_r = {x = LS, y = o.y_list, w = W - LS - o.sbw - 2, h = ROWS * rh}
        o.track:put(x + W - o.sbw - 2, y + o.y_list, o.sbw, ROWS * rh)
        -- words
        local ty = function(r, size_lh) return round(r.y + (r.h - size_lh) / 2) end
        o.title:pos(x + LS + pad, y + round((o.hh - o.lh * 1.1) / 2))
        o.close:pos(x + o.close_r.x + 1, y + ty(o.close_r, o.lh))
        o.theme_t:pos(x + o.theme_r.x + 1, y + ty(o.theme_r, o.lh))
        for i = 1, 3 do
            local r = o.who_r[i]
            local word = ({'Me', 'Party', 'All'})[i]
            o.who_t[i]:pos(x + r.x + round((r.w - #word * o.cw) / 2), y + ty(r, o.lh))
        end
        if o.has_quick then
            o.q_t[1]:pos(x + o.q_r[1].x + pad, y + ty(o.q_r[1], o.lh))
            o.q_t[2]:pos(x + o.q_r[2].x + round((o.q_r[2].w - 4 * o.cw) / 2), y + ty(o.q_r[2], o.lh))
        end
        for i = 1, ROWS do o.rows[i]:pos(x + LS + pad, y + o.y_list + (i - 1) * rh + round((rh - o.lh) / 2)) end
        o.foot:pos(x + LS + pad, y + o.y_foot + round(o.lh * 0.25))
        K.geo = {x = x, y = y, w = W, h = H}
        P.picker_hl()
        P.picker_scrollbar()
    end

    local function icon(im, name)
        if not name then im.__keep_hidden = true; im:hide(); return end
        local p = ICONS .. name .. '.png'
        if not windower.file_exists(p) then im.__keep_hidden = true; im:hide(); return end
        if im.__path ~= p then im.__path = p; im:path(p) end
        im.__keep_hidden = nil
        if K.shown then im:show() end
    end

    function P.picker_scrollbar()
        local o = K.objs
        if not o then return end
        local n = #K.items
        if n <= ROWS then o.thumb:hide(); return end
        local th_h = math.max(round(o.rh * 0.8), round(ROWS * o.rh * ROWS / n))
        local frac = K.top / math.max(1, n - ROWS)
        o.thumb:put(o.x + o.W - o.sbw - 2, o.y + o.y_list + round((ROWS * o.rh - th_h) * frac), o.sbw, th_h)
        if K.shown then o.thumb:show() end
    end
    function P.picker_hl()
        local o = K.objs
        if not o or not o.who_r then return end
        local h = K.hover
        local th = o.th
        -- buttons lit under the mouse / when picked
        local who = st().picker.who or 'me'
        for i, w in ipairs({'me', 'party', 'all'}) do
            local on = who == w
            local lit = h and h.kind == 'who' and h.v == w
            o.who_bg[i]:color(on and th.btn_on or (lit and mix(th.btn, 1.35, 12) or th.btn), 255)
            o.who_t[i]:color(on and 255 or 225, on and 255 or 225, on and 255 or 230)
        end
        for i, kind in ipairs({'last', 'back'}) do
            if o.has_quick then o.q_bg[i]:color((h and h.kind == kind) and th.btn_on or th.btn, 255) end
        end
        o.close_bg:color((h and h.kind == 'close') and {190, 60, 60} or mix(th.btn, 1.3, 10), 255)
        o.theme_bg:color((h and h.kind == 'theme' or K.level == 'theme') and th.btn_on or mix(th.btn, 1.3, 10), 255)
        local row = h and h.kind == 'row' and h.i
        local it = row and K.items[K.top + row]
        if it and it.act ~= 'none' then
            o.hl:put(o.x + o.LS + 1, o.y + o.y_list + (row - 1) * o.rh + 1, o.list_r.w - 2, o.rh - 2)
            if K.shown then o.hl:show() end
        else
            o.hl:hide()
        end
    end

    -- the rows' words and icons (after scrolling or opening another list)
    fill = function()
        local o = K.objs
        if not o or not o.who_r then return end
        local map = K.map_key and maps[K.map_key]
        local title = K.demo and 'Home Points (Demo)' or map and (P.SYSTEM_NAME[K.map_key] or P.cap(map.long_name))
            or 'No Warp NPC Nearby'
        if K.level == 'subs' and K.zone then title = title .. ' - ' .. K.zone end
        if K.level == 'theme' then title = 'Theme' end
        o.title:text(title)
        icon(o.hicon, K.map_key or 'star_on')
        local who = st().picker.who or 'me'
        icon(o.wicon, who)
        if o.has_quick then
            local last = P.data().last
            local lbl = last and ('Last: ' .. P.dest_label(last.zone, last.sub)) or 'Last: -'
            local maxc = math.floor(o.q_r[1].w / o.cw) - 2
            if #lbl > maxc then lbl = lbl:sub(1, maxc - 2) .. '..' end
            o.q_t[1]:text(lbl)
            icon(o.qicon, 'last')
        else
            icon(o.qicon, nil); o.q_t[1]:text(''); o.q_t[2]:text('')
        end
        local n = #K.items
        K.top = math.max(0, math.min(K.top, math.max(0, n - ROWS)))
        local infow = 10
        local labw = o.cols - infow - 1
        for i = 1, ROWS do
            local it = K.items[K.top + i]
            local t = o.rows[i]
            if it then
                local lab = it.label
                if #lab > labw then lab = lab:sub(1, labw - 2) .. '..' end
                local info = it.info or ''
                if #info > infow then info = info:sub(1, infow - 1) .. '.' end
                t:text(('%-' .. labw .. 's %' .. infow .. 's'):format(lab, info))
                if it.on then t:color(255, 225, 140)
                elseif it.dim then t:color(140, 140, 150)
                elseif it.fav then t:color(255, 235, 170)
                else t:color(235, 235, 240) end
                icon(o.ricons[i], it.icon)
            else
                t:text('')
                icon(o.ricons[i], nil)
            end
        end
        P.picker_hl()
        P.picker_scrollbar()
    end

    ---------------------------------------------------------------- open / close
    local function choose_map()
        if K.demo then return 'homepoints' end
        local ok, best = pcall(SW.magic_map)
        if ok and best and best.map_name and best.distance and best.distance <= 20 ^ 2 then
            -- the Abyssea gate in Cavernous Maw's town is filed under Campaign: same as the smart command
            if best.map_name == 'campaign' and best.interaction == 'port' and maps.abyssea.target_ids and best.npc
                and maps.abyssea.target_ids:contains(best.npc.id) then return 'abyssea' end
            return best.map_name
        end
        return nil
    end
    local function start_level()
        local map = K.map_key and maps[K.map_key]
        local zone_id = (windower.ffxi.get_info() or {}).zone
        K.level, K.zone, K.top = 'zones', nil, 0
        -- inside Abyssea or Escha: this zone's own warp points straight away
        if map and map.auto_select_zone and zone_id then
            local ok, z = pcall(map.auto_select_zone, zone_id)
            if not ok then z = nil end
            if z and map.warpdata[z] and not map.warpdata[z].index then K.level, K.zone = 'subs', z end
        end
    end
    function K.refresh()
        K.items = build_items()
        if K.objs then fill() end
    end
    function K.open_now(level)
        K.map_key = choose_map()
        start_level()
        if level == 'theme' then K.prev_level, K.level = K.level, 'theme' end
        K.items = build_items()
        K.open, K.want = true, true
        local fs = math.max(7, round(10 * math.max(0.6, math.min(2, tonumber(st().picker.size) or 1))))
        want_measure(fs)
        K.shown = false
    end
    local api = {}
    function api.open(demo, level) K.demo = demo or false; K.open_now(level) end
    function api.close()
        destroy()
        K.open, K.want, K.shown, K.drag, K.hover, K.demo = false, false, false, nil, nil, false
        K.geo = nil
        pcall(function() require('ontop').release() end)
    end
    function api.toggle() if K.open then api.close() else api.open(false) end end
    function api.is_open() return K.open end
    function api.geo() return K.open and K.shown and K.geo or nil end
    function api.dragging() return K.drag ~= nil end
    function api.restyle() if K.open and K.shown then K.items = build_items(); build(); K.shown = true end end
    function api.raise() if K.open and K.shown then build(); K.shown = true end end

    -- every frame: measurements, then the window once they're known
    function api.tick()
        if not slab_m then
            local w, h = probe1:extents()
            local _, h2 = probe2:extents()
            if w and w > 0 and h and h > 0 and h2 and h2 > h then
                slab_m = {cw = w / 100, lh = h, step = (h2 - h) / 10}
                probe1:hide(); probe2:hide()
            end
        end
        if fm_probe and not FM[fm_probe.fs] then
            local w, h = fm_probe.t:extents()
            if w and w > 0 and h and h > 0 then
                FM[fm_probe.fs] = {cw = w / 20, lh = h}
                fm_probe.t:destroy(); fm_probe = nil
            end
        end
        if K.open and not K.shown and slab_m then
            local fs = math.max(7, round(10 * math.max(0.6, math.min(2, tonumber(st().picker.size) or 1))))
            if FM[fs] then K.shown = true; build()
            else want_measure(fs) end
        end
    end

    ---------------------------------------------------------------- the mouse
    local function at(x, y)
        local o, g = K.objs, K.geo
        if not (o and g and K.shown and o.who_r and o.list_r) or x < g.x or x >= g.x + g.w or y < g.y or y >= g.y + g.h then return nil end
        local rx, ry = x - g.x, y - g.y
        local function inr(r) return r and rx >= r.x and rx < r.x + r.w and ry >= r.y and ry < r.y + r.h end
        if inr(o.close_r) then return {kind = 'close'} end
        if inr(o.theme_r) then return {kind = 'theme'} end
        if ry < o.hh then return {kind = 'header'} end
        for i, w in ipairs({'me', 'party', 'all'}) do if inr(o.who_r[i]) then return {kind = 'who', v = w} end end
        if o.has_quick then
            if inr(o.q_r[1]) then return {kind = 'last'} end
            if inr(o.q_r[2]) then return {kind = 'back'} end
        end
        if inr(o.list_r) then return {kind = 'row', i = math.floor((ry - o.y_list) / o.rh) + 1, list = true} end
        if ry >= o.y_list and ry < o.y_list + ROWS * o.rh then return {kind = 'list'} end
        return {kind = 'inside'}
    end
    local function same(a, b) return a and b and a.kind == b.kind and a.v == b.v and a.i == b.i end

    local function do_item(it)
        if not it then return end
        if it.act == 'level' then
            K.level, K.top = it.to, 0
            if it.to == 'zones' then K.zone = nil end
            K.refresh()
        elseif it.act == 'zone' then
            K.level, K.zone, K.top = 'subs', it.zone, 0
            K.refresh()
        elseif it.act == 'theme' then
            P.sound(true)
            P.set_theme(it.name, true)
        elseif it.act == 'go' then
            P.sound(true)
            if K.demo then P.msg('Demo: would warp to ' .. P.dest_label(it.zone, it.sub) .. '.'); return end
            local who = who_word()
            api.close()
            P.go_send(who, it.map, it.zone, it.sub)
        elseif it.act == 'sub' then
            P.sound(true)
            if K.demo then P.msg('Demo: would use ' .. it.cmd .. '.'); return end
            local who = who_word()
            api.close()
            local a = T{}
            if who then a:append(who) end
            a:append(it.cmd)
            if warp_listener then warp_listener() end
            SW.received_warp_command(P.short_of(it.map), a)
        end
    end

    function api.mouse(t, x, y, delta, ctrl)
        if not K.open then return false end
        if K.drag then
            if t == 0 then
                local o = K.objs
                o.x, o.y = x - K.drag.dx, y - K.drag.dy
                P.picker_place()
                return true
            elseif t == 2 then
                K.drag = nil
                st().picker.x, st().picker.y = K.objs.x, K.objs.y
                save_settings()
                return true
            end
        end
        local h = at(x, y)
        if t == 0 then
            if not same(h, K.hover) then K.hover = h; P.picker_hl() end
            return h ~= nil
        end
        if not h then
            if t == 2 and K.down then K.down = nil end
            return false
        end
        if t == 1 then
            K.down = h
            if h.kind == 'header' then K.drag = {dx = x - K.objs.x, dy = y - K.objs.y} end
            return true
        elseif t == 2 then
            local d = K.down
            K.down = nil
            if not same(d, h) then return true end
            if h.kind == 'close' then api.close()
            elseif h.kind == 'theme' then
                if K.level == 'theme' then K.level = K.prev_level or 'zones' else K.prev_level, K.level = K.level, 'theme' end
                K.top = 0
                K.refresh()
            elseif h.kind == 'who' then
                if st().picker.who ~= h.v then st().picker.who = h.v; save_settings(); P.sound(true) end
                fill()
            elseif h.kind == 'last' then
                local l = P.data().last
                if l then
                    P.sound(true)
                    local who = who_word()
                    api.close()
                    P.go_send(who, l.map, l.zone, l.sub)
                end
            elseif h.kind == 'back' then
                local m, z, sb = P.back_target()
                if m then
                    P.sound(true)
                    local who = who_word()
                    api.close()
                    P.go_send(who, m, z, sb)
                else P.msg('Nowhere to go back to yet.') end
            elseif h.kind == 'row' then
                do_item(K.items[K.top + h.i])
            end
            return true
        elseif t == 4 then
            return true
        elseif t == 5 then
            if h.kind == 'row' then
                local it = K.items[K.top + h.i]
                if it and it.act == 'go' and not K.demo then
                    P.fav_toggle(it.map, it.zone, it.sub)
                    K.refresh()
                end
            end
            return true
        elseif t == 10 then
            if ctrl then
                st().picker.size = math.max(0.6, math.min(2, (tonumber(st().picker.size) or 1) + (delta > 0 and 0.05 or -0.05)))
                save_settings()
                local keep = {level = K.level, zone = K.zone, top = K.top, prev = K.prev_level}
                destroy(); K.shown = false
                K.level, K.zone, K.top, K.prev_level = keep.level, keep.zone, keep.top, keep.prev
            elseif h.list or h.kind == 'list' then
                K.top = K.top + (delta > 0 and -2 or 2)
                fill()
            end
            return true
        end
        return true
    end

    windower.register_event('zone change', function() if K.open then api.close() end end)
    windower.register_event('logout', function() if K.open then api.close() end end)
    windower.register_event('unload', function() destroy() end)
    return api
end

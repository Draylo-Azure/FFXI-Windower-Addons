-- lookwin.lua - //anon look: the window with everything you seem to wear. Part of Anon (Draylo).
-- Click a line and type: the list under it follows, and a click, Enter or the last one left puts that piece on.
-- On the right: you, wearing it (libs/_AnonLook3.dll draws that from the game's own model files; src/lookdraw.h).
-- Draws with gui.lua, as a second window beside the main one.
return function(c)                               -- c: st(), me(), E, S, themes, names, hidden, main (the other window)
    local L = loadfile(windower.addon_path .. 'gui.lua')()
    local U, E = L.U, c.E
    local WIDE, HIGH, SHOW = 712, 443, 8
    local PX, PY, PW, PH = 442, 40, 258, 343     -- the picture's place
    L.pictures, L.strips, L.most = 30, 56, 300
    local C = {GREEN = {130, 235, 130}, RED = {255, 95, 95}, GOLD = {255, 218, 110}, GREY = {165, 165, 170}, WHITE = {240, 240, 240}, DIM = {125, 125, 135}}
    local ROWS = {{'saved', 'Saved look'}, {'set', 'Whole set'}, {'head', 'Head'}, {'body', 'Body'}, {'hands', 'Hands'}, {'legs', 'Legs'}, {'feet', 'Feet'},
        {'main', 'Main weapon'}, {'sub', 'Other hand'}, {'ranged', 'Ranged'}}
    local GROUPS = {{1, 2, 40}, {3, 7, 115}, {8, 10, 283}}      -- lines that belong together: first, last, where their box starts
    local YS = {}
    for _, g in ipairs(GROUPS) do for i = g[1], g[2] do YS[i] = g[3] + 5 + (i - g[1]) * 31 end end
    local show = SHOW                            -- lines in the open list
    local AT = {head = 1, body = 2, hands = 3, legs = 4, feet = 5, main = 6, sub = 8, ranged = 10}
    local REAL = {set = 4, head = 3, body = 4, hands = 5, legs = 6, feet = 7, main = 8, sub = 9, ranged = 10}      -- in what E.numbers gives
    local function arm(slot) return slot == 'main' or slot == 'sub' or slot == 'ranged' end
    L.who, L.picked = nil, {}

    ---- names and numbers
    local lists = {}
    function L.title(s) return (s:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)) end
    local function list_of(slot)                 -- every piece for a slot, once: {name, number}; and number -> name
        if lists[slot] then return lists[slot] end
        local t, l, by = E.items()[slot == 'set' and 'body' or slot] or {}, {}, {}
        local full, ok = {}, nil
        if slot == 'set' then ok = {}; for _, n in ipairs(E.items().sets) do ok[n] = true end end
        for name, n in pairs(t) do if not name:find('.', 1, true) then full[n] = true end end
        for name, n in pairs(t) do
            local base = name:match('^(.-) [%+%-]%d$')
            if (not ok or ok[n]) and not (base and t[base] == n) and not (full[n] and name:find('.', 1, true)) then
                l[#l + 1] = {name, n}
                if not by[n] or #name < #by[n] or #name == #by[n] and name < by[n] then by[n] = name end
            end
        end
        table.sort(l, function(a, b) return a[1] < b[1] end)
        lists[slot] = {l = l, by = by}
        return lists[slot]
    end
    ---- item pictures: from the game's files, once, kept in icons/<number>.bmp
    local have, queue, queued, icons = {}, {}, {}, nil
    local DIR = windower.addon_path .. 'icons/'
    local function icon(id)
        if not id then return nil end
        if have[id] ~= nil then return have[id] or nil end
        local p = DIR .. id .. '.bmp'
        if windower.file_exists(p) then have[id] = p; return p end
        if not queued[id] then queued[id] = true; queue[#queue + 1] = id end
    end
    local function icon_of(slot, name)           -- for a piece's name
        if icons == nil then local f = loadfile(windower.addon_path .. 'icons.lua'); icons = f and f() or false end
        local t = icons and icons[slot == 'set' and 'body' or slot]
        return t and name and icon(t[name:lower()])
    end
    local function extract()                     -- one a frame
        local id = table.remove(queue, 1)
        if not id then return end
        if L.ex == nil then local ok, m = pcall(require, 'icon_extractor'); L.ex = ok and m or false end
        if not windower.dir_exists(DIR) then windower.create_dir(DIR) end
        local p = DIR .. id .. '.bmp'
        if L.ex and not windower.file_exists(p) then      -- each game window writes its own file, then moves it into place
            local tmp = p .. '.' .. (c.me() or 'x') .. '.tmp'
            pcall(L.ex.item_by_id, id, tmp)
            if windower.file_exists(p) then os.remove(tmp) elseif windower.file_exists(tmp) then os.rename(tmp, p) end
        end
        have[id] = windower.file_exists(p) and p or false
        if have[id] then L.dirty = true end
    end

    local function look() return L.demo_look or c.st().looks[L.who] end
    local function piece(slot)                   -- what a line says: text, is it changed; and the name of the piece
        local s, p = look(), E.parts(look())
        local worn = E.numbers(L.who, nil, L.demo_look)
        if slot == 'saved' then
            for n, v in pairs(c.st().sets) do if v == s then return n, true end end
            return s and 'not saved' or 'what you really wear', false
        elseif slot == 'set' then
            for i = 2, 5 do if p[i] ~= p[1] then return s and 'mixed' or 'real', false end end
            if (p[1] or 0) == 0 then return 'real', false end
        end
        local at = AT[slot] or 2
        local function real()                    -- 'real', with the piece that looks like it
            local n = worn and worn[REAL[slot]] or 0
            return 'real', false, n > 0 and list_of(slot).by[n] or nil
        end
        local n = p[arm(slot) and at + 1 or at] or 0
        if arm(slot) then
            if (p[at] or 0) == 0 then return real() elseif n == 0 then return 'nothing', true end
        elseif n == 0 then return real() end
        local name = L.picked[slot .. n] or list_of(slot).by[n]
        return L.title(name or 'model ' .. n), true, name
    end
    local function matches()                     -- the list under the line, for what's typed
        local k, q = L.pick, {}
        if k.hits then return k.hits end
        local text = k.text:lower():gsub('^%s+', ''):gsub('%s+$', '')
        local out = {}
        if k.slot == 'saved' then
            local same
            for n, v in pairs(c.st().sets) do
                if n:find(text, 1, true) then out[#out + 1] = {n, v} end
                same = same or n == text
            end
            table.sort(out, function(a, b) return a[1] < b[1] end)
            if text:find('^%w+$') and not same and look() ~= nil then out[#out + 1] = {text, nil, 'save'} end
        else
            for w in text:gmatch('%S+') do q[#q + 1] = w end
            for _, e in ipairs(list_of(k.slot).l) do
                local score = 0
                for _, w in ipairs(q) do
                    local at = e[1]:find(w, 1, true)
                    if not at then score = nil; break end
                    score = score + (at == 1 and 0 or e[1]:sub(at - 1, at - 1):find('%A') and 1 or 2)
                end
                if score then out[#out + 1] = {e[1], e[2], nil, score} end
            end
            if #q > 0 then table.sort(out, function(a, b) if a[4] ~= b[4] then return a[4] < b[4] end return a[1] < b[1] end)
            else
                if arm(k.slot) then table.insert(out, 1, {'nothing', 0, 'none'}) end
                table.insert(out, 1, {'what you really wear', 0, 'real'})
            end
        end
        k.hits = out
        return out
    end

    ---- changing it
    local function put(s)
        if L.demo_look then L.demo_look = s or '0.0.0.0.0' else E.wear(L.who, s) end
        L.dirty = true
    end
    local function with(slot, n, how)            -- the look with that piece in it. how: 'real' | 'none' | nil (n = the number)
        local p = E.parts(look() or '0.0.0.0.0')
        for i = 1, 11 do p[i] = p[i] or 0 end
        if slot == 'set' then for i = 1, 5 do p[i] = how and 0 or n end
        elseif arm(slot) then p[AT[slot]], p[AT[slot] + 1] = how == 'real' and 0 or how == 'none' and 98 or (E.kind_of(slot, n) > 0 and E.kind_of(slot, n) or 97), how and 0 or n
        else p[AT[slot]] = how and 0 or n end
        local any = false
        for _, v in ipairs(p) do any = any or v > 0 end
        return any and table.concat(p, '.') or nil
    end
    local function set(slot, n, how) put(with(slot, n, how)) end
    local function choose(e)
        local k = L.pick
        if not e then return end
        L.pick, L.dirty = nil, true
        if k.slot == 'saved' then
            if L.demo_look then return end
            if e[3] == 'save' then c.st().sets[e[1]] = look(); c.S.later(); c.S.share() else put(e[2]) end
        else
            if not e[3] then
                L.picked[k.slot .. e[2]] = e[1]
                if k.slot == 'set' then L.picked['body' .. e[2]] = e[1] end
            end
            set(k.slot, e[2], e[3])
        end
    end
    local function clear(slot)
        L.pick = nil
        if slot == 'saved' then
            if L.demo_look then return end
            local s = look()
            for n, v in pairs(c.st().sets) do if v == s then c.st().sets[n] = nil; c.S.later(); c.S.share(); break end end
        else set(slot, 0, 'real') end
        L.dirty = true
    end
    local function open(slot) L.after = nil; L.pick = {slot = slot, text = '', top = 0, at = 1}; L.dirty = true end

    ---- the picture of you
    local P = {turn = 0, fight = false, n = 0, at = 0}
    L.P = P
    local PICS = windower.addon_path .. 'pics/'  -- one file at a time for each character, gone when the window closes
    local trash = {}
    local function sweep()
        for i = #trash, 1, -1 do os.remove(trash[i]); if not windower.file_exists(trash[i]) then table.remove(trash, i) end end
    end
    local function drawer()
        if P.dll == nil then
            local ok, m = pcall(function()
                package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
                return require('_AnonLook3')
            end)
            P.dll = ok and type(m) == 'table' and m or false
            if not P.dll then P.why = 'libs/_AnonLook3.dll could not be loaded'
            else P.why = P.dll.open((windower.ffxi_path or ''):gsub('[/\\]+$', '') .. ''); if P.why then P.dll = false end end
        end
        return P.dll
    end
    local function wanted()                      -- what the picture should show: the look, with the piece you're pointing at in the list
        local s, k = look() or false, L.pick
        if k and k.hits then
            local e = k.hits[L.over or k.at]
            if e and (L.over or k.text ~= '' or k.moved) then
                if k.slot == 'saved' then s = e[2] or s else s = with(k.slot, e[2], e[3]) or false end
            end
        end
        local t = E.numbers(L.who, s, L.demo_look)
        if not t then return nil end
        local ranged = k and k.slot == 'ranged'  -- (only seen while you choose it: it's put away otherwise)
        L.was_stage = L.stage or L.was_stage      -- (no place for it while there's no picture)
        local z = L.was_stage
        local st = c.st()
        local th = c.themes[st.theme]
        local bg, bcol = th[1], th[2] or {150, 160, 180}
        local function hex(q) return math.max(1, q[1] * 65536 + q[2] * 256 + q[3]) end
        local f = {t[1], t[2] + (st.hollow and 100 or 0), t[3], t[4], t[5], t[6], t[7], ranged and 0 or t[8], E.kind_of('main', t[8]), ranged and 0 or t[9], E.kind_of('sub', t[9]),
            ranged and t[10] or 0, (P.fight or ranged) and 1 or 0, U.round(P.turn * 100), math.min(1024, z.w), math.min(1024, z.h), hex(U.mix(bg, {0, 0, 0}, 0.15)), hex(U.mix(bcol, {255, 255, 255}, 0.1))}
        return table.concat(f, ' ')
    end
    function L.picture_tick(now)
        if L.pending or L.staged or not L.objs or not (L.stage or L.was_stage) or L.drag or L.ghosting or now < P.at then return end
        local s = wanted()
        if not s then
            if P.s then P.s = nil; L.picture(nil) end
            if P.none ~= true then P.none, L.dirty = true, true end
            return
        end
        if E.worn[L.who] ~= P.worn then P.worn, L.dirty = E.worn[L.who], true end
        if P.s == s then P.at = now + 0.05; return end
        if P.next ~= s and not L.pull then P.next, P.at = s, now + (P.s and L.pick and 0.12 or 0); if P.at > now then return end end      -- (passing over a list: wait until the mouse rests)
        local m = drawer()
        P.s, P.next, P.at = s, nil, now + 0.07
        if not m then if not P.none then P.none, L.dirty = true, true end return end
        if P.n == 0 then
            P.n = os.time() % 1000000 * 10
            if not windower.dir_exists(PICS) then windower.create_dir(PICS) end
            for _, n in ipairs(windower.get_dir(PICS) or {}) do if n:find('^' .. (c.me() or 'x') .. '_%d+%.png$') then trash[#trash + 1] = PICS .. n end end      -- left over from a crash
        end
        P.n = P.n + 1
        local path = PICS .. (c.me() or 'x') .. '_' .. P.n .. '.png'
        P.why = m.draw(path, s)
        if (P.why ~= nil) ~= (P.none or false) then P.none, L.dirty = P.why ~= nil, true end
        if P.old then trash[#trash + 1] = P.old end
        sweep()
        P.old, P.file = P.file, path
        L.picture(not P.why and path or nil)
    end
    -- the window opens once the icons and the picture are there
    function L.wait() return #queue == 0 and (P.s ~= nil or P.none or false) end
    local function picture_off()
        L.shown = nil
        for _, f in ipairs({P.old or false, P.file or false}) do if f then trash[#trash + 1] = f end end
        sweep()
        P.old, P.file, P.s, P.next, P.none = nil, nil, nil, nil, nil
        if P.dll then P.dll.forget() end
    end
    L.picture_off = picture_off

    ---- drawing
    function L.draw(d)
        local st, ws = c.st(), windower.get_windower_settings()
        local th = c.themes[st.theme]
        local bg, bcol = th[1], th[2] or {150, 160, 180}
        local tile, edge = U.mix(bg, bcol, 0.13), U.mix(bg, bcol, 0.34)
        local hov, soft, deep = U.mix(bg, bcol, 0.27), U.mix(bcol, {255, 255, 255}, 0.35), U.mix(bg, {0, 0, 0}, 0.35)
        local demo = L.demo_look
        local function button(x, y, w, h, name, s, act, lit, col, tip)
            local hot = d.over(name)
            d.fill(x, y, w, h, (hot or lit) and bcol or edge)
            d.fill(x, y, w, h, (hot or lit) and hov or tile, 1)
            d.lab(x + w / 2, y + h / 2, s, 9, col or C.WHITE, 'c')
            d.hit(x, y, w, h, name, act, tip)
        end
        d.lab(14, 16, 'Look', 12, C.GOLD)
        local known = c.names.map[L.who]
        button(WIDE / 2 - 110, 5, 220, 22, 'who', demo and 'Corwin' or known and known[1] or c.hidden(L.who), function() L.next_one() end, false, nil, 'Click: the next one of your characters')
        local on = demo or st.on
        button(WIDE - 112, 5, 62, 22, 'power', on and 'ON' or 'OFF', function() if not demo then c.run('') end end, on, on and C.GREEN or C.RED, 'The look only shows while Anon is on')
        button(WIDE - 36, 5, 26, 22, 'close', 'x', function() L.shut() end, false, d.over('close') and C.RED or C.WHITE, 'Close')

        local card = U.mix(bg, bcol, 0.06)
        local function frame(x, y, z, path, lit, dim)       -- an item's picture in its frame
            d.face(x, y, z, z, lit and U.mix(bcol, {255, 255, 255}, 0.15) or edge); d.face(x + 1, y + 1, z - 2, z - 2, deep)
            if path then d.pic(x + 2, y + 2, z - 4, path, dim and 140 or 255) end
        end

        local k, y0, y1 = L.pick, 9999, 0        -- the lines the open list covers (y0 to y1) aren't drawn
        local hits = k and matches()
        if k then
            local ry
            for i, r in ipairs(ROWS) do if r[1] == k.slot then ry = YS[i] end end
            local below, above = 383 - (ry + 30), ry - 2 - 40
            local down = below >= above or below >= SHOW * 24 + 6
            show = math.min(SHOW, math.floor(((down and below or above) - 6) / 24))
            local high = show * 24 + 6
            y0 = down and ry + 30 or ry - 2 - high
            y1 = y0 + high
        end
        local function free(i) return YS[i] >= y1 or YS[i] + 28 <= y0 end
        for _, g in ipairs(GROUPS) do
            d.fill(10, g[3], 422, (g[2] - g[1]) * 31 + 38, card)
            local a                              -- the strip behind the pictures, where they can be seen
            for i = math.max(2, g[1]), g[2] + 1 do
                if i <= g[2] and free(i) then a = a or i
                elseif a then d.face(106, YS[a], 28, YS[i - 1] + 28 - YS[a], card, true); a = nil end
            end
        end
        for i, r in ipairs(ROWS) do
            if free(i) then
                local y, slot = YS[i], r[1]
                local mine = k and k.slot == slot
                local text, changed, name = piece(slot)
                d.lab(20, y + 14, r[2], 9, changed and C.WHITE or soft)
                local hot = d.over('row' .. slot)
                local x = i > 1 and 138 or 106   -- the item's picture stands before its name
                d.fill(x, y, 394 - x, 28, (hot or mine) and bcol or edge)
                d.fill(x, y, 394 - x, 28, mine and deep or hot and hov or tile, 1)
                d.hit(106, y, 288, 28, 'row' .. slot, function() if mine then L.pick = nil else open(slot) end end,
                    slot == 'saved' and 'Click: show a saved look, or type a name to save this one' or 'Click, then type part of the name')
                if mine then
                    d.lab(x + 9, y + 14, U.cut(k.text .. '|', 10, 374 - x - 12), 10, C.WHITE)
                    if k.text == '' then d.lab(x + 19, y + 14, slot == 'saved' and 'type a name' or 'type part of a name', 9, C.DIM) end
                else d.lab(x + 9, y + 14, U.cut(text, 9.5, 374 - x - 12), 9.5, changed and C.GREEN or C.GREY) end
                d.lab(381, y + 14, mine and '-' or '+', 10, soft, 'c')
                if i > 1 then frame(106, y, 28, name and icon_of(slot, name), changed or hot or mine, not changed) end
                if changed then button(398, y + 1, 26, 26, 'x' .. slot, 'x', function() clear(slot) end, false, d.over('x' .. slot) and C.RED or C.WHITE,
                    slot == 'saved' and 'Delete this saved look' or 'What you really wear') end
            end
        end
        if k then
            k.at = U.clamp(k.at, 1, math.max(1, #hits))
            k.top = U.clamp(k.top, 0, math.max(0, #hits - show))
            local y, high = y0, y1 - y0
            local pics = k.slot ~= 'saved' and #hits > 0
            local lx = pics and 138 or 109
            if pics then                         -- the left part, with the items' pictures, is a picture itself
                d.face(106, y, 30, high, bcol, true); d.face(107, y + 1, 29, high - 2, deep)
                d.fill(136, y, 290, high, bcol); d.fill(136, y + 1, 289, high - 2, deep)
            else d.fill(106, y, 320, high, bcol); d.fill(106, y, 320, high, deep, 1) end
            if #hits == 0 then d.lab(266, y + high / 2, k.slot == 'saved' and (look() and 'Nothing saved yet. Type a name.' or 'Put something on first.') or 'Nothing with that name', 9, C.GREY, 'c') end
            L.over = nil
            for i = 1, show do
                local e = hits[i + k.top]
                if e then
                    local ry, name = y + 3 + (i - 1) * 24, 'pick' .. (i + k.top)
                    if d.over(name) then L.over = i + k.top end
                    local lit = d.over(name) or k.at == i + k.top
                    if lit then d.fill(lx, ry + 1, 412 - lx, 22, d.over(name) and hov or tile) end
                    if pics and not e[3] then frame(110, ry + 1, 22, icon_of(k.slot, e[1]), lit) end
                    d.lab(lx + 8, ry + 12, U.cut(e[3] == 'save' and 'Save this look as "' .. e[1] .. '"' or k.slot == 'saved' and e[1] or L.title(e[1]), 9.5, 404 - lx), 9.5, e[3] and C.GOLD or C.WHITE)
                    d.hit(109, ry, 303, 24, name, function() choose(e) end, 'Click: put it on')
                end
            end
            if #hits > show then                 -- how far down the list is
                local h = math.max(12, (high - 6) * show / #hits)
                d.fill(416, y + 3, 6, high - 6, tile)
                d.fill(416, y + 3 + (high - 6 - h) * k.top / (#hits - show), 6, h, bcol)
            end
        end
        if not k then L.over = nil end
        -- you, in a frame with brighter corners
        local back = U.mix(bg, {0, 0, 0}, 0.15)
        if P.none then
            d.fill(PX, PY, PW, PH, edge); d.fill(PX, PY, PW, PH, back, 1)
            d.lab(PX + PW / 2, PY + PH / 2 - 10, P.why and 'No picture' or 'No picture yet', 10, C.GREY, 'c')
            d.lab(PX + PW / 2, PY + PH / 2 + 10, U.cut(P.why or L.who == c.me() and 'Change a piece of gear once' or 'Open that character\'s game window', 8.5, PW - 16), 8.5, C.DIM, 'c')
        else
            d.face(PX, PY, PW, PH, edge, true); d.face(PX + 1, PY + 1, PW - 2, PH - 2, back)
            for _, q in ipairs({{0, 0}, {1, 0}, {0, 1}, {1, 1}}) do
                d.face(PX + q[1] * (PW - 22), PY + q[2] * (PH - 3), 22, 3, bcol); d.face(PX + q[1] * (PW - 3), PY + q[2] * (PH - 22), 3, 22, bcol)
            end
            d.big(PX + 3, PY + 3, PW - 6, PH - 6)
        end
        d.hit(PX, PY, PW, PH, 'you', nil, 'Drag left or right: turn around', function(by) P.turn = (P.turn + by / (90 * st.lscale)) % (2 * math.pi) end)
        local y = 391
        local w1, w2 = math.floor(PW * 0.39), math.floor(PW * 0.25)
        button(PX, y, w1, 26, 'fight', P.fight and 'Weapons out' or 'Weapons away', function() P.fight = not P.fight end, P.fight, nil, 'How you stand in the picture')
        button(PX + w1 + w2 + 8, y, PW - w1 - w2 - 8, 26, 'hollow', 'Empty helm', function() st.hollow = not st.hollow; c.S.later() end, st.hollow, nil, st.hollow and 'Helmets are shown with nobody in them. Click for your face' or 'Shows helmets and hoods with nobody in them, only in this picture')
        button(PX + w1 + 4, y, w2, 26, 'front', 'Face me', function() P.turn = 0 end, false, nil, 'Turn the picture to the front again')
        button(10, y, 136, 26, 'random', 'Random', function() L.pick = nil; if demo then L.demo_look = E.random_look(L.who) else put(E.random_look(L.who)) end end, false, nil, 'A matching set and any weapons. Click again for another')
        button(153, y, 136, 26, 'real', 'All real', function() L.pick = nil; put(nil) end, false, nil, 'Everything you really wear')
        button(296, y, 136, 26, 'names', 'Names', function() if c.main.open then c.main.shut() else c.main.open_up() end end, false, nil, 'The other window: names and options')
        local tip = L.tip()
        local say = tip or k and (#hits .. (k.slot == 'saved' and ' saved' or ' pieces') .. '. Type, wheel or arrows; Enter puts it on.') or demo and 'Demo: nothing here is real.' or 'Drag to move. Ctrl + wheel: size. Esc: close.'
        d.lab(14, HIGH - 13, U.cut(say, 9, WIDE - 28), 9, tip and soft or C.DIM)
        local s = math.min(st.lscale, (ws.ui_y_res - 4) / HIGH, (ws.ui_x_res - 4) / WIDE)
        return {w = WIDE, h = HIGH, x = st.lx, y = st.ly, k = s, bg = bg, bcol = bcol, bar = U.mix({0, 0, 0}, bcol, 0.26), bw = th[2] and math.max(1, U.round(2 * s)) or 1, top = 32}
    end
    function L.step(now)                         -- every frame
        if not L.open or not c.st() then return end
        if #queue > 0 then extract() end
        L.picture_tick(now)
    end
    function L.moved(x, y) c.st().lx, c.st().ly = x, y end
    function L.size(by)
        local st = c.st()
        local n = U.clamp(U.round((st.lscale + by) * 100) / 100, 0.6, 2)
        if n == st.lscale then return end
        if L.geo then st.lx, st.ly = U.round(L.geo.x + (L.geo.w - WIDE * n) / 2), L.geo.y end
        st.lscale = n; c.S.later(); L.dirty = true
    end
    function L.wheel(up)
        if L.pick then L.pick.top = math.max(0, L.pick.top + (up and -3 or 3)); L.dirty = true end
        return L.pick ~= nil
    end
    function L.next_one()
        if L.demo_look then return end
        local l, at = {}, 0
        for n in pairs(c.st().mine) do l[#l + 1] = n end
        table.sort(l)
        for i, n in ipairs(l) do if n == L.who then at = i end end
        L.who, L.pick, L.dirty = l[at % #l + 1], nil, true
        if L.who ~= c.me() then E.ask_worn(L.who) end
    end
    function L.open_up(who)
        L.who = who or L.who or c.me()
        if L.who ~= c.me() then E.ask_worn(L.who) end
        L.demo_look = c.main.demo and '182.182.182.458.470.3.320.99.676.0.0' or nil
        L.pick = nil
        L.show()
    end
    function L.shut() L.pick = nil; L.close(); picture_off(); c.closed(L) end

    ---- typing: while a list is open the keys are for it, not for the game
    local KEYS = {[2] = '1', [3] = '2', [4] = '3', [5] = '4', [6] = '5', [7] = '6', [8] = '7', [9] = '8', [10] = '9', [11] = '0', [12] = '-', [13] = '+',
        [16] = 'q', [17] = 'w', [18] = 'e', [19] = 'r', [20] = 't', [21] = 'y', [22] = 'u', [23] = 'i', [24] = 'o', [25] = 'p', [30] = 'a', [31] = 's',
        [32] = 'd', [33] = 'f', [34] = 'g', [35] = 'h', [36] = 'j', [37] = 'k', [38] = 'l', [40] = "'", [44] = 'z', [45] = 'x', [46] = 'c', [47] = 'v',
        [48] = 'b', [49] = 'n', [50] = 'm', [52] = '.', [57] = ' ', [78] = '+', [74] = '-'}
    local PASS = {[29] = true, [157] = true, [42] = true, [54] = true, [56] = true, [184] = true, [15] = true, [219] = true, [220] = true}
    local held = {}                              -- keys that went down here also come up here
    function L.key(dik, down)                    -- true: the key was for the list
        local k = L.open and L.pick
        if not down then local was = held[dik]; held[dik] = nil; return was end
        if PASS[dik] then return nil end
        if not k then                            -- put on by itself while you were still typing: the rest isn't for the game either
            if not L.open or not L.after or os.clock() > L.after then return nil end
            L.after = os.clock() + 0.8; held[dik] = true
            return true
        end
        held[dik] = true
        local hits = matches()
        if dik == 1 then if k.text ~= '' then k.text, k.hits, k.top, k.at = '', nil, 0, 1 else L.pick = nil end
        elseif dik == 28 or dik == 156 then choose(hits[k.at])
        elseif dik == 200 or dik == 208 or dik == 201 or dik == 209 then
            k.at = U.clamp(k.at + (dik == 200 and -1 or dik == 208 and 1 or dik == 201 and -show or show), 1, math.max(1, #hits))
            k.top = U.clamp(k.top, k.at - show, k.at - 1); k.moved = true
            if L.hover and L.hover:sub(1, 4) == 'pick' then L.hover = nil end      -- the arrows count now, not where the mouse was left
        else
            local ch = KEYS[dik]
            local was = k.text
            if dik == 14 then k.text = k.text:sub(1, -2) elseif ch and #k.text < 30 then k.text = k.text .. ch end
            if k.text ~= was then
                k.hits, k.top, k.at = nil, 0, 1
                local now = matches()
                if #k.text > #was and #now == 1 and k.slot ~= 'saved' then choose(now[1]); L.after = os.clock() + 0.8 end      -- only one left: that's it
            end
        end
        L.dirty = true
        return true
    end
    return L
end

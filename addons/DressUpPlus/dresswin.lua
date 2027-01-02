-- dresswin.lua - the window of DressUpPlus (Draylo): everything someone seems to be, line by line, and a picture of it.
-- Click a line and type: the list under it follows, and a click, Enter or the last one left puts it on.
-- The picture shows what you point at before you take it (libs/_DressLook13.dll draws it from the game's own model files).
-- From Anon's look window; drawn with gui.lua.
return function(c)                               -- c: st(), me(), E, S, themes, msg, run, closed
    local L = loadfile(windower.addon_path .. 'gui.lua')()
    local U, E = L.U, c.E
    local WIDE, HIGH, SHOW, MINI = 712, 588, 11, 338
    L.WIDE, L.HIGH = WIDE, HIGH
    local PX, PY, PW, PH = 442, 40, 258, 343     -- the picture's place
    L.pictures, L.strips, L.most = 32, 90, 380
    local C = {GREEN = {130, 235, 130}, RED = {255, 95, 95}, GOLD = {255, 218, 110}, TEAL = {130, 215, 240}, GREY = {165, 165, 170}, WHITE = {240, 240, 240}, DIM = {125, 125, 135}}
    local ROWS = {{'saved', 'Saved Look'}, {'monster', 'Monster, NPC'}, {'fav', 'Favorites'}, {'race', 'Race'}, {'face', 'Face'}, {'set', 'Whole Set'}, {'head', 'Head'}, {'body', 'Body'},
        {'hands', 'Hands'}, {'legs', 'Legs'}, {'feet', 'Feet'}, {'main', 'Main Weapon'}, {'sub', 'Other Hand'}, {'ranged', 'Ranged'}}
    local ICON = 6                               -- from this line on there are item pictures
    local GROUPS = {{1, 3, 40}, {4, 11, 131}, {12, 14, 357}}    -- lines that belong together: first, last, where their box starts
    local YS = {}
    for _, g in ipairs(GROUPS) do for i = g[1], g[2] do YS[i] = g[3] + 4 + (i - g[1]) * 27 end end
    local show = SHOW                            -- lines in the open list
    local AT = E.PLACE
    local REAL = {race = 1, face = 2, set = 4, head = 3, body = 4, hands = 5, legs = 6, feet = 7, main = 8, sub = 9, ranged = 10}      -- in what E.numbers gives
    local function arm(slot) return slot == 'main' or slot == 'sub' or slot == 'ranged' end
    local BARE = 'g0.0.0.0.0.0.0.0.0.0.0.0.0'
    L.who, L.picked = nil, {}
    local BW = assert(loadfile(windower.addon_path .. 'borrowpage.lua'))()({beast = c.beast, undo = function() L.dirty = true end}, L, U, E)      -- (0.85) the Effects page

    ---- names and numbers
    local lists = {}
    function L.relist() lists = {}; if L.pick then L.pick.hits = nil end; L.dirty = true end      -- (a look was learned)
    local THEME = {ffwindow = 'FF Window', sandoria = 'San d\'Oria', ahturhgan = 'Aht Urhgan', moghouse = 'Mog House'}
    function L.title(s) return (s:gsub("%f[%w'](%a)([%w']*)", function(a, b) return a:upper() .. b end)) end
    local function face_name(n) return n == 29 and 'Fomor' or n == 30 and 'Mannequin' or n < 16 and (math.floor(n / 2) + 1) .. (n % 2 == 0 and 'A' or 'B') or 'face ' .. n end
    local function list_of(slot)                 -- everything for a line, once: {name, number}; and number -> name
        if lists[slot] then return lists[slot] end
        local l, by = {}, {}
        if slot == 'race' then for i, n in ipairs(E.RACES) do l[i], by[i] = {n, i}, n end
        elseif slot == 'face' then
            for _, i in ipairs({0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 29, 30}) do l[#l + 1] = {face_name(i), i + 1}; by[i + 1] = face_name(i) end
        elseif slot == 'monster' then l, by = E.monsters().all, E.monsters().by
        else
            local t = E.items()[slot == 'set' and 'body' or slot] or {}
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
        end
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
        return name and (t and icon(t[name:lower()]) or icon(E.learned_ids[slot .. ':' .. name:lower()])) or nil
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
    ---- which numbers have a model at all: looked up a few each frame while the window is open, and the empty ones leave the list
    local scan = {at = 0}
    local function look_up()
        if scan.done or not E.dll() then return end
        local l, stop = E.monsters().list, os.clock() + 0.002
        repeat
            scan.at = scan.at + 1
            local e = l[scan.at]
            if not e then
                scan.done = true
                if L.pick then L.pick.hits = nil end
                L.dirty = true
                return
            end
            E.what(e[2])
        until os.clock() >= stop
    end

    local function look()
        if L.demo_look ~= nil then return L.demo_look or nil end
        return c.st().looks[L.who]
    end
    local function each() return L.demo_look == nil and c.st().each[L.who] end      -- 'monster:5' | 'gear:5': a different one for each of that group
    local function piece(slot)                   -- what a line says: text, is it changed; and the name of the piece
        local s = look()
        local beast = E.beast(s)
        local all = each()
        if all and slot ~= 'fav' and (slot == 'saved' or (slot == 'monster') == (all:sub(1, 1) == 'm')) then
            if slot == 'saved' then return 'everyone gets their own', true elseif slot == 'monster' then return 'a different one for each', true elseif slot ~= 'race' and slot ~= 'face' then return 'different for each', true end
        elseif all and slot ~= 'monster' and slot ~= 'fav' then return '', false end
        if slot == 'saved' then
            for n, v in pairs(c.st().sets) do if v == s and L.demo_look == nil then return n, true end end
            return s and 'not saved' or L.who:sub(1, 1) == '*' and 'nobody is changed' or 'nothing is changed', false
        elseif slot == 'monster' then
            if beast then return L.picked['monster' .. beast] or list_of('monster').by[beast] or 'model ' .. beast, true end
            return 'no', false
        elseif slot == 'fav' then
            if beast and c.st().favs[beast] and L.demo_look == nil then return list_of('monster').by[beast] or 'Model ' .. beast, true end
            local n = #E.fav_list()
            return n == 0 and 'none yet' or n == 1 and '1 to pick from' or n .. ' to pick from', false
        end
        if beast then return '', false end
        local own = L.who:sub(1, 1) == '*' and L.demo_look == nil and 'their own' or 'real'      -- (for a whole crowd: each keeps what they have)
        local p = E.parts(s)
        local worn = L.who:sub(1, 1) ~= '*' and L.who:sub(1, 1) ~= '@' and E.numbers(L.who, nil, L.demo_look ~= nil)
        if slot == 'set' then
            for i = 4, 7 do if p[i] ~= p[3] then return s and 'mixed' or own, false end end
            if p[3] == 0 then return own, false end
        end
        local at = slot == 'set' and 4 or AT[slot]
        local function real()                    -- 'real', with the piece that looks like it
            local n = worn and worn[REAL[slot]] or 0
            if slot == 'race' then return worn and 'real: ' .. (E.RACES[n] or '?') or own, false
            elseif slot == 'face' then return worn and 'real: ' .. face_name(n) or own, false end
            if slot == 'set' or not worn then return own, false end
            if n == 0 then return 'real: nothing', false end
            local name = L.who == c.me() and E.equipped_as(slot, n) or list_of(slot).by[n]      -- (several pieces can look the same: yours, if it's one of them)
            return 'real: ' .. (name or 'model ' .. n), false, name
        end
        local n = p[arm(slot) and at + 1 or at]
        if arm(slot) then
            if p[at] == 0 then return real() elseif n == 0 then return 'nothing', true end
        elseif n == 0 then return real() elseif n == 4096 then return 'nothing', true end
        local name = L.picked[slot .. n] or list_of(slot).by[n]
        if slot == 'race' or slot == 'face' then return name or tostring(n), true end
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
            if text:find('^%w+$') and not same and not E.WORDS[text] and look() ~= nil then out[#out + 1] = {text, nil, 'save'} end
        elseif k.slot == 'fav' then
            local n, l = E.beast(look()), E.fav_list()
            if text == '' and L.demo_look == nil then
                if n and not c.st().favs[n] then out[1] = {'Add ' .. (list_of('monster').by[n] or 'Model ' .. n), n, 'add'} end
                if #l > 1 then out[#out + 1] = {'A Random One', 0, 'dice'} end
            end
            text = E.plain(text)
            for _, e in ipairs(l) do if E.plain(e[1]):find(text, 1, true) then out[#out + 1] = {e[1], e[2]} end end
        else
            local zoo = k.slot == 'monster'
            for w in (zoo and E.plain(text) or text):gmatch('%S+') do q[#q + 1] = w end
            for _, e in ipairs(list_of(k.slot).l) do
                local score, low = 0, zoo and (e.low or E.plain(e[1])) or e[1]:lower()
                if zoo then e.low = low end
                for _, w in ipairs(q) do
                    local at = low:find(w, 1, true)
                    if not at then score = nil; break end
                    score = score + (at == 1 and 0 or low:sub(at - 1, at - 1):find('%A') and 1 or 2)
                end
                if score and not (zoo and E.files[e[2]] == '') then out[#out + 1] = {e[1], e[2], nil, score, zoo and E.order(e[1]) or k.slot == 'face' and ('%03d'):format(e[2]) or low} end
            end
            if zoo and #q > 0 and #out == 0 then  -- nothing like that: the nearest spellings
                for n, g in ipairs(E.close_to(text, list_of(k.slot).l)) do if E.files[g[1][2]] ~= '' then out[#out + 1] = {g[1][1], g[1][2], nil, n, ''} end end
            end
            if #q > 0 then
                table.sort(out, function(a, b) if a[4] ~= b[4] then return a[4] < b[4] end return a[5] < b[5] end)
                local n = zoo and tonumber(text)
                if n and n < 4466 and E.what(n) ~= '' then table.insert(out, 1, {'Model ' .. n, n}) end
            else
                if arm(k.slot) or k.slot == 'head' then table.insert(out, 1, {'Nothing', 0, 'none'}) end
                table.insert(out, 1, {zoo and (L.who:sub(1, 1) == '*' and 'No Monster: Themselves' or 'No Monster: Yourself') or L.who:sub(1, 1) == '*' and 'Their Own' or 'As It Really Is', 0, 'real'})
            end
        end
        k.hits = out
        return out
    end

    ---- changing it
    local function put(s)
        if L.demo_look ~= nil then L.demo_look = s or false
        elseif L.who == '@' and not s then c.run('trusts normal')
        elseif L.who == '@~' and not s then c.run('pet normal')
        elseif not E.wear(L.who, s) then L.oops = {'That model can\'t be shown.', os.clock() + 4} end
        L.dirty = true
    end
    local function with(slot, n, how)            -- the look with that in it. how: 'real' | 'none' | nil (n = the number)
        local s = look()
        if slot == 'fav' then if how then return s end return E.resolve(n) end
        if slot == 'monster' then if how then return nil end return E.resolve(n) end
        local p = E.parts(E.beast(s) and BARE or s)
        if slot == 'set' then for i = 3, 7 do p[i] = how and 0 or n end
        elseif arm(slot) then p[AT[slot]], p[AT[slot] + 1] = how == 'real' and 0 or how == 'none' and 98 or (E.kind_of(slot, n) > 0 and E.kind_of(slot, n) or 97), how and 0 or n
        else p[AT[slot]] = how == 'none' and 4096 or how and 0 or n end
        return E.gear(p)
    end
    local function set(slot, n, how)
        local s, why = with(slot, n, how)
        if not s and why then L.oops = {why, os.clock() + 5}; L.dirty = true; return end
        put(s)
    end
    local function choose(e)
        local k = L.pick
        if not e then return end
        L.pick, L.dirty = nil, true
        if k.slot == 'saved' then
            if L.demo_look ~= nil then return end
            if e[3] == 'save' then c.st().sets[e[1]] = look(); c.S.later() else put(e[2]) end
        elseif k.slot == 'fav' then
            if e[3] == 'add' then E.fav(e[2], true) elseif e[3] == 'dice' then put(E.random_fav() or look()) else L.picked['monster' .. e[2]] = nil; set('monster', e[2]) end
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
            if L.demo_look ~= nil then return end
            local s = look()
            for n, v in pairs(c.st().sets) do if v == s then c.st().sets[n] = nil; c.S.later(); break end end
        elseif slot == 'fav' then local n = E.beast(look()); if n and L.demo_look == nil then E.fav(n, false) end
        else set(slot, 0, 'real') end
        L.dirty = true
    end
    local function open(slot) L.after = nil; L.pick = {slot = slot, text = '', top = 0, at = 1}; L.dirty = true end

    ---- the picture
    local P = {turn = 0, tilt = 0, fight = false, n = 0, at = 0}
    L.P = P
    local PICS = windower.addon_path .. 'pics/'  -- one file at a time for each character, gone when the window closes
    local trash = {}
    local function sweep()
        for i = #trash, 1, -1 do os.remove(trash[i]); if not windower.file_exists(trash[i]) then table.remove(trash, i) end end
    end
    local function pointed()                     -- the look in the picture: with what you're pointing at in the list
        local s, k = look(), L.pick
        if k and k.hits then
            local e = k.hits[L.over or k.at]
            if e and (L.over or k.text ~= '' or k.moved) then
                if k.slot == 'saved' then s = e[2] or s else s = with(k.slot, e[2], e[3]) end
            end
        end
        return s
    end
    local function wanted(part)                  -- part: how much of the full size, in pixels
        local s, k = pointed(), L.pick
        if not s and each() then s = E.given(L.who, 'Example') end
        L.shown_look = s
        local t = E.numbers(L.who, s, L.demo_look ~= nil)
        if not t then return nil end
        local ranged = k and k.slot == 'ranged'  -- (only seen while you choose it: it's put away otherwise)
        L.was_stage = L.stage or L.was_stage      -- (no place for it while there's no picture)
        local z, th = L.was_stage, c.themes[c.st().theme]
        local bg, bcol = th[1], th[2] or {150, 160, 180}
        local function hex(q) return math.max(1, q[1] * 65536 + q[2] * 256 + q[3]) end
        local m = t.model
        if m then t = {1, 0, 0, 0, 0, 0, 0, 0, 0, 0}; ranged = false end
        local f = {t[1], t[2] + (not m and E.opt('hollow') and 100 or 0), t[3], t[4], t[5], t[6], t[7], ranged and 0 or t[8], E.kind_of('main', t[8]), ranged and 0 or t[9], E.kind_of('sub', t[9]),
            ranged and t[10] or 0, (P.fight or ranged) and 1 or 0, U.round(P.turn * 100), math.min(1024, math.floor(z.w * (part or 1))), math.min(1024, math.floor(z.h * (part or 1))), hex(U.mix(bg, {0, 0, 0}, 0.15)), hex(U.mix(bcol, {255, 255, 255}, 0.1)),
            m and m + 1 or 0, U.round(P.tilt * 100)}
        local q = P.play
        if q and m == q.model then f[21], f[22] = q.move, math.max(0, U.round((q.at + (os.clock() - q.from) % (q.long + 0.6)) * 1000)) end
        return table.concat(f, ' ')
    end
    local ring = {}                              -- pictures made while turning
    local function turning(now)                  -- as many as the game's frames allow
        local s = wanted(P.part or 1)
        if not s or s == P.spun or now < P.at then return end
        local m, o = E.dll(), L.spin_free()
        if not m or not o then return end
        P.n, P.spun = P.n + 1, s
        local path = PICS .. (c.me() or 'x') .. '_' .. P.n .. '.png'
        local began = os.clock()
        local why = m.draw(path, s)
        local took = os.clock() - began
        P.at = now + math.max(0.015, took * 1.3)                 -- (the game needs its time, too)
        if took > 0.045 then P.part = 0.7 end                    -- (a slow PC: smaller ones after all)
        if why then return end
        L.spin_pic(o, path)
        ring[#ring + 1] = path
        if #ring > 14 then trash[#trash + 1] = table.remove(ring, 1); sweep() end
        P.s = nil                                -- (a full one when you let go)
    end
    function L.picture_tick(now)
        local q = P.play                         -- a move: three times over, then it stands again
        if q and (now > q.from + 3 * (q.long + 0.6) or E.beast(L.shown_look) ~= q.model and L.shown_look ~= nil or L.pick) then P.play, P.s, L.dirty = nil, nil, true end
        if (L.pull or P.play) and P.file and not P.none then return turning(now) end
        if #ring > 0 and not (L.spin and L.spin.on) then for _, f in ipairs(ring) do trash[#trash + 1] = f end; ring = {}; sweep() end
        if L.pending or L.staged or not L.objs or not (L.stage or L.was_stage) or L.drag or L.ghosting or now < P.at then return end
        local was = L.shown_look
        local s = wanted()
        if L.shown_look ~= was then L.dirty = true end
        if not s then
            if P.s then P.s = nil; L.picture(nil) end
            if P.none ~= true then P.none, L.dirty = true, true end
            return
        end
        local w = L.who ~= c.me() and E.mate_gear[L.who] or E.worn[L.who]
        if w ~= P.worn then P.worn, L.dirty = w, true end
        if P.s == s then P.at = now + 0.05; return end
        if P.next ~= s and not L.pull then P.next, P.at = s, now + (P.s and L.pick and 0.12 or 0); if P.at > now then return end end      -- (passing over a list: wait until the mouse rests)
        local m = E.dll()
        P.s, P.next, P.at = s, nil, now + 0.07
        if not m then P.why = E.why; if not P.none then P.none, L.dirty = true, true end return end
        if P.n == 0 then
            P.n = os.time() % 1000000 * 10
            if not windower.dir_exists(PICS) then windower.create_dir(PICS) end
            for _, n in ipairs(windower.get_dir(PICS) or {}) do if n:find('^' .. (c.me() or 'x') .. '_%d+%.png$') then trash[#trash + 1] = PICS .. n end end      -- left over from a crash
        end
        P.n = P.n + 1
        local path = PICS .. (c.me() or 'x') .. '_' .. P.n .. '.png'
        P.why = m.draw(path, s)
        local helm = not P.why and m.helm() == '1' or false
        if helm ~= P.helm then P.helm, L.dirty = helm, true end
        if (P.why ~= nil) ~= (P.none or false) then P.none, L.dirty = P.why ~= nil, true end
        if P.old then trash[#trash + 1] = P.old end
        sweep()
        P.old, P.file = P.file, path
        L.picture(not P.why and path or nil)
    end
    -- the window opens once the icons and the picture are there
    function L.wait() return #queue == 0 and (L.mini or P.s ~= nil or P.none or false) end
    local function picture_off()
        L.shown = nil
        for _, f in ipairs({P.old or false, P.file or false}) do if f then trash[#trash + 1] = f end end
        for _, f in ipairs(ring) do trash[#trash + 1] = f end
        ring, P.spun = {}, nil
        sweep()
        P.old, P.file, P.s, P.next, P.none = nil, nil, nil, nil, nil
        if E.helper then E.helper.forget() end
    end
    L.picture_off = picture_off

    ---- what a monster can do, and doing it in the game
    function L.moves_of(beast)                   -- its swings and moves {name, number (below 0: a swing), how //dup play knows it}; and how to say who does it, if they're that monster now
        local all, st = {}, c.st()
        for k, i in ipairs(E.swings(beast)) do all[k] = {'Attack ' .. k, -1 - i, 'attack ' .. k} end
        for k, a in ipairs(E.fitting(beast) or {}) do all[#all + 1] = {E.move_name(beast, a) or 'Move ' .. a, a, tostring(k)} end
        local trust = L.who:sub(1, 1) == '@' and L.who ~= '@' and L.who ~= '@~'
        local there = L.demo_look == nil and st.on and (L.who == c.me() and E.beast(E.look_of(c.me())) == beast and 'play ' or trust and E.trust_shown(L.who) == beast and (L.who:sub(2, 2) == '~' and 'pet ' .. L.who:sub(3) or 'for ' .. L.who:sub(2)) .. ' play ') or nil
        return all, there
    end
    function L.do_move(there, q)
        L.said = E.click(there .. q[3])
        L.did = (E.beast(look()) or 0) .. ':' .. q[2]; L.dirty = true
    end
    function L.minimize(on)                      -- nil: the other way round
        if on == nil then on = not L.mini end
        if on == (L.mini or false) then return end
        L.mini = on or nil
        L.pick, L.ask, L.pull, P.play = nil, nil, nil, nil
        if L.spin and L.spin.on then L.spin.stop = L.frame + 2 end
        if on then L.card_top = 0 else P.s, P.at = nil, 0 end
        L.hover, L.dirty = nil, true
    end
    ---- drawing
    function L.draw(d)
        local st, ws = c.st(), windower.get_windower_settings()
        local th = c.themes[st.theme]
        local bg, bcol = th[1], th[2] or {150, 160, 180}
        local tile, edge = U.mix(bg, bcol, 0.13), U.mix(bg, bcol, 0.34)
        local hov, soft, deep = U.mix(bg, bcol, 0.27), U.mix(bcol, {255, 255, 255}, 0.35), U.mix(bg, {0, 0, 0}, 0.35)
        local demo = L.demo_look ~= nil
        local function button(x, y, w, h, name, s, act, lit, col, tip)
            local hot = d.over(name)
            d.fill(x, y, w, h, (hot or lit) and bcol or edge)
            d.fill(x, y, w, h, (hot or lit) and hov or tile, 1)
            d.lab(x + w / 2, y + h / 2, s, 9, col or C.WHITE, 'c')
            d.hit(x, y, w, h, name, act, tip)
        end
        if L.mini then                           -- only a bar, with what the monster can do under it
            local n, all, there = E.beast(look()), {}, nil
            if n then all, there = L.moves_of(n) end
            d.lab(12, 16, 'DressUpPlus', 11, C.GOLD)
            button(MINI - 64, 5, 26, 22, 'full', '+', function() L.minimize(false) end, false, nil, nil)
            button(MINI - 34, 5, 26, 22, 'close', 'x', function() L.shut() end, false, d.over('close') and C.RED or C.WHITE, nil)
            d.part(3)
            local rows = math.min(6, math.ceil(#all / 2))
            L.card_rows = math.ceil(#all / 2); L.card_top = U.clamp(L.card_top or 0, 0, math.max(0, L.card_rows - 6))
            d.lab(MINI / 2, 47, U.cut(n and (list_of('monster').by[n] or 'Model ' .. n) or 'No Monster', 9.5, MINI - 20), 9.5, n and C.GOLD or C.GREY, 'c')
            if n and rows == 0 then d.lab(MINI / 2, 68, 'It has no moves', 9, C.GREY, 'c'); rows = 1 end
            for k = 1, rows * 2 do
                local q = all[L.card_top * 2 + k]
                if q then
                    local did = L.did == n .. ':' .. q[2]
                    button(8 + (k - 1) % 2 * 163, 60 + math.floor((k - 1) / 2) * 26, 159, 23, 'move' .. q[2], U.cut(q[1], 9, 148), function() if there then L.do_move(there, q) end end, did,
                        not there and C.DIM or did and C.GREEN or q[2] < 0 and soft or C.WHITE, nil)
                end
            end
            if L.card_rows > 6 then d.lab(MINI / 2, 60 + rows * 26 + 6, 'Wheel For More', 8, soft, 'c') end
            local s = math.min(st.scale, (ws.ui_y_res - 4) / HIGH, (ws.ui_x_res - 4) / WIDE)
            L.k = s
            return {w = MINI, h = 62 + rows * 26 + (L.card_rows > 6 and 14 or 2), x = st.x, y = st.y, k = s, bg = bg, bcol = bcol, bar = U.mix({0, 0, 0}, bcol, 0.26), bw = th[2] and math.max(1, U.round(2 * s)) or 1, top = 32}
        end
        d.lab(14, 16, 'DressUpPlus', 12, C.GOLD)
        button(WIDE / 2 - 110, 5, 220, 22, 'who', U.cut(demo and 'Corwin' or L.who_name(L.who), 9, 190), function() L.pick, L.ask, P.play, L.who_top = nil, nil, nil, 0; L.page = L.page ~= 'who' and 'who' or nil; if L.page then E.call_out() end end, L.page == 'who', nil,
            'Click: pick who this window is for (your target, your characters, your trusts and pets, everyone else)')
        button(140, 5, 84, 22, 'borrow', 'Swap Effects', function() L.pick, L.ask, P.play, BW.typing, BW.choosing = nil, nil, nil, nil, nil; L.page = L.page ~= 'borrow' and 'borrow' or nil end, L.page == 'borrow', L.page == 'borrow' and C.GOLD or nil,
            'Lights and sounds of any weapon skill, spell or monster\'s move for a move of yours. //dup ws savage blade flare')
        local on = demo or st.on
        button(WIDE - 172, 5, 28, 22, 'help', '?', function() L.pick, L.ask, L.said, P.play = nil, nil, nil, nil; L.page = L.page ~= 'help' and 'help' or nil end, L.page == 'help', nil, 'All commands, to click. //dup help')
        button(WIDE - 138, 5, 62, 22, 'power', on and 'ON' or 'OFF', function() if not demo then E.power(not st.on) end end, on, on and C.GREEN or C.RED, 'Off: everyone as they really are, for a moment')
        button(WIDE - 66, 5, 26, 22, 'mini', '_', function() L.minimize(true) end, false, nil, 'Small: only a bar, with the monster\'s moves to click. //dup mini')
        button(WIDE - 36, 5, 26, 22, 'close', 'x', function() L.shut() end, false, d.over('close') and C.RED or C.WHITE, 'Close')

        local card, rim = U.mix(bg, bcol, 0.06), U.mix(bg, bcol, 0.6)
        local function box(x, y, w, h)           -- things that belong together
            d.fill(x, y, w, h, rim); d.fill(x, y, w, h, card, 1)
        end
        local function frame(x, y, z, path, lit, dim)       -- an item's picture in its frame
            d.face(x, y, z, z, lit and U.mix(bcol, {255, 255, 255}, 0.15) or edge); d.face(x + 1, y + 1, z - 2, z - 2, deep)
            if path then d.pic(x + 2, y + 2, z - 4, path, dim and 140 or 255) end
        end
        local beast = E.beast(look())

        d.part(3)                                -- the page: everything on the left
        L.beast_seen = beast or L.page == 'monster' or nil
        if L.page == 'monster' then              -- what the monster can do
            local function head(x, y, h, s, right)
                box(x, y, 422, h); d.fill(x + 1, y + 1, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(x + 1, y + 23, 420, 1, rim)
                d.lab(x + 211, y + 12, right and s .. '  (' .. right .. ')' or s, 9, C.GOLD, 'c')
            end
            if not beast then
                head(10, 40, 110, 'What It Can Do')
                d.lab(221, 90, L.who == c.me() and 'You\'re no monster at the moment.' or 'That\'s no monster at the moment.', 10, C.WHITE, 'c')
                d.lab(221, 114, 'Choose one: //dup odin, or the line "Monster, NPC".', 9, soft, 'c')
            else
                local swings, moves, what = E.swings(beast), E.fitting(beast) or {}, E.what(beast) .. ' '
                local light = what:sub(1, 1) == 'e'
                head(10, 40, 98, U.cut(list_of('monster').by[beast] or 'Model ' .. beast, 9, 300), 'Model ' .. beast)
                local function says(y, a, b, col) d.lab(221, y, U.cut(L.title(a) .. ':  ' .. b:sub(1, 1):upper() .. b:sub(2), 9, 404), 9, col, 'c') end
                says(76, 'Attacks', #swings > 0 and ('yes: %d swing%s, up to %.1f s each'):format(#swings, #swings > 1 and 's' or '', swings.long) or moves.still and 'no: only effects, with its weapon skills' or #moves > 0 and 'no normal ones, only its moves below' or 'no: it stands still while you fight', #swings > 0 and C.GREEN or #moves > 0 and C.GOLD or C.RED)
                says(95, 'Weapon skills', moves.still and ('%d, effects only: its body has no moves'):format(#moves) or #moves > 0 and ('%d of its own, one at random each time'):format(#moves) or not E.indexed and E.dll() and 'looking through the game\'s files...' or #swings > 0 and 'none known: it shows a plain blow' or 'none, and nothing to show instead',
                    #moves > 0 and C.GREEN or C.GOLD)
                local l = {}
                for _, q in ipairs({{'run', 'runs'}, {'wlk', 'walks'}, {'ma%d', 'casts'}, {'ded', 'falls over when you die'}}) do if what:find(' ' .. q[1] .. ' ') then l[#l + 1] = q[2] end end
                says(114, 'Also', #l > 0 and table.concat(l, ', ') or 'nothing: it slides along', #l > 0 and C.WHITE or C.GREY)
                -- its moves: a click does it in the game, and the window makes itself small so it can be seen
                local all, there = L.moves_of(beast)
                L.card_top = U.clamp(L.card_top or 0, 0, math.max(0, math.ceil(#all / 2) - 6)); L.card_rows = math.ceil(#all / 2)
                head(10, 146, 188, L.card_rows > 6 and ('Its Moves: %d, Wheel For More'):format(#all) or 'Its Moves')
                if #all == 0 then d.lab(221, 250, light and 'Made of light: only the game can show it' or 'It has no moves', 9, C.GREY, 'c') end
                for k = 1, 12 do
                    local q = all[L.card_top * 2 + k]
                    if q then
                        button(17 + (k - 1) % 2 * 207, 174 + math.floor((k - 1) / 2) * 26, 201, 23, 'move' .. q[2], U.cut(q[1], 9, 190), function() if there then L.minimize(true); L.do_move(there, q) end end, false,
                            not there and C.DIM or q[2] < 0 and soft or C.WHITE, there and 'Click: does it in the game. This window makes itself small, so you can see it' or 'Be this monster first (and DressUpPlus on): then it does it in the game')
                    end
                end
                -- others like it
                local o = E.others(beast)
                head(10, 342, 104, 'Others Of Its Kind', #o > 6 and ('%d, the first 6'):format(#o) or nil)
                if #o == 0 then d.lab(221, 406, 'It\'s the only one', 9, C.GREY, 'c') end
                for k = 1, 6 do
                    local q = o[k]
                    if q then
                        local f = q[3] == 'fights'
                        button(17 + (k - 1) % 2 * 207, 369 + math.floor((k - 1) / 2) * 25, 201, 22, 'kin' .. q[2], U.cut(q[1], 8.5, 140) .. (f and ' - Fights' or ' - ' .. L.title(q[3])), function()
                            L.picked['monster' .. q[2]] = q[1]; P.play = nil; L.card_top = 0; set('monster', q[2]) end, false, f and C.GREEN or q[3] == 'only moves' and C.GOLD or C.GREY, f and 'It has attacks. Click: be this one' or q[3] == 'only moves' and 'No normal attacks, but moves of its own. Click: be this one' or 'It can\'t attack. Click: be this one')
                    end
                end
            end
        elseif L.page == 'borrow' then
            BW.draw(d, {button = button, box = box, frame = frame, icon = icon, C = C, bg = bg, bcol = bcol, rim = rim, soft = soft, deep = deep, edge = edge})
        elseif L.page == 'help' then             -- every command, a click does it
            L.help = L.help or assert(loadfile(windower.addon_path .. 'helppage.lua'))()
            L.tab = U.clamp(L.tab or 1, 1, #L.help)
            -- (0.77.13) two rows: they had become too many for one, and too narrow to read
            local half = math.ceil(#L.help / 2)
            local all, x = {0, 0}, 10
            for i, g in ipairs(L.help) do local r = i <= half and 1 or 2; all[r] = all[r] + #g[1] + 3 end
            for i, g in ipairs(L.help) do
                local r = i <= half and 1 or 2
                if i == half + 1 then x = 10 end
                local wide = 422 * (#g[1] + 3) / all[r]
                x = x + wide
                button(math.floor(x - wide), r == 1 and 36 or 58, math.floor(wide) - 3, 20, 'tab' .. i, g[1], function() L.tab = i end, i == L.tab, i == L.tab and C.GOLD or C.WHITE)
            end
            box(10, 82, 422, 306)
            local function run(s)
                if demo then return end
                L.said = E.click(s); L.dirty = true
            end
            L.run_line = run
            local high = math.min(31, math.floor(301 / #L.help[L.tab][2]))
            for i, e in ipairs(L.help[L.tab][2]) do
                local y, name = 86 + (i - 1) * high, 'cmd' .. i
                if d.over(name) then d.fill(11, y, 420, high - 1, hov) end
                d.lab(20, y + 9, U.cut((e[1]:sub(1, 2) == '//' and '' or '//dup ') .. e[1], 9.5, 340), 9.5, C.GOLD)
                d.lab(20, y + math.floor(high * 0.72), U.cut(e[2], 8.5, 400), 8.5, soft)
                d.lab(422, y + 9, e[3] == 'type' and 'Type' or 'Click', 8, d.over(name) and C.WHITE or C.DIM, 'r')
                d.hit(11, y, 420, high, name, function()
                    if e[3] == 'type' then L.ask, L.said = e[4], nil
                    else
                        L.ask = nil
                        local s = e[1]
                        if type(e[3]) == 'function' then s = e[3](E, st, L) end
                        if s then run(s) end
                    end
                end, e[3] == 'type' and 'Click, then type the rest and press Enter' or 'Click: does it')
            end
            box(10, 394, 422, 52)                -- the line to type on, and what came of it
            if L.ask then
                d.fill(16, 399, 410, 22, bcol); d.fill(16, 399, 410, 22, deep, 1)
                d.lab(23, 410, U.cut((L.ask:sub(1, 2) == '//' and '' or '//dup ') .. L.ask .. '|', 10, 396), 10, C.WHITE)
                d.lab(20, 434, 'Enter does it, Esc doesn\'t', 8.5, C.DIM)
            else
                local words, line, y = L.said or 'Click a command. What comes of it is said here, not in the chat log.', '', 403
                for w in (words .. ' '):gmatch('(%S+)%s') do
                    local more = line == '' and w or line .. ' ' .. w
                    if line ~= '' and U.cut(more, 8.5, 402) ~= more and y < 431 then d.lab(20, y, line, 8.5, L.said and C.WHITE or soft); line = w; y = y + 14 else line = more end
                end
                d.lab(20, y, U.cut(line, 8.5, 402), 8.5, L.said and C.WHITE or soft)
            end
        elseif L.page == 'who' then              -- who the window is for
            local rows = L.people()
            L.who_top = U.clamp(L.who_top or 0, 0, math.max(0, #rows - 12))
            box(10, 40, 422, 406); d.fill(11, 41, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(11, 63, 420, 1, rim)
            d.lab(20, 52, 'Dress Up', 9, C.GOLD)
            if #rows > 12 then d.lab(422, 52, 'Wheel For More', 8.5, soft, 'r') end
            for r = 1, 12 do
                local row = rows[L.who_top + r] or {}
                local w = row.n == 3 and 134 or 202
                for k, q in ipairs(row) do
                    local x, y, n = row.n == 1 and 120 or 17 + (k - 1) * (w + (row.n == 3 and 3 or 4)), 69 + (r - 1) * 31, q[1]
                    local is = demo and n == 'Corwin' or n == L.who
                    local crowd, has = n:sub(1, 1) == '*', not demo and (st.looks[n] or st.each[n]) ~= nil      -- (those have their name in the middle)
                    local col = is and C.GREEN or has and C.GOLD or C.WHITE
                    button(x, y, w, 28, 'person' .. n, crowd and L.who_name(n) or '', function() if not demo then L.who = n end L.page = nil end, is, (is or has) and col or nil,
                        is and 'The one you have now' or (has and 'Changed already. ' or '') .. (E.crowd_of[n] and E.crowd_of[n].npc and (n == '*pet' or n == '*trust') and 'Click: those of other people. Yours are further up' or E.crowd_of[n] and E.crowd_of[n].npc and 'Click: in the towns. Not doors and crystals, and not what you fight' or crowd and n ~= '*' and 'Click: all of them who have no look of their own' or 'Click: this window is for them'))
                    if not crowd then d.lab(x + 9, y + 14, U.cut(L.who_name(n), 9, q[2] ~= '' and 104 or 182), 9, col) end
                    if q[2] ~= '' then d.lab(x + 194, y + 14, q[2], 8, C.DIM, 'r') end
                end
            end
        elseif L.page == 'real' then             -- for real, with JobChangePlus
            local q = E.real_at
            box(10, 40, 422, 406); d.fill(11, 41, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(11, 63, 420, 1, rim)
            d.lab(20, 52, 'Wear It For Real: ' .. L.who_name(L.who), 9, C.GOLD)
            local late = q.asked and os.clock() - q.asked > 4
            if q.who ~= L.who or not q.plan then
                d.lab(221, 200, late and 'JobChangePlus Didn\'t Answer' or 'Looking Through The Bags...', 10, C.WHITE, 'c')
                if late then d.lab(221, 222, 'It has to be loaded' .. (L.who ~= c.me() and ' in their window' or '') .. ', version 1.15 or newer.', 8.5, C.DIM, 'c') end
            else
                local n = {have = 0, slip = 0, dress = 0}
                for i, r in ipairs(q.plan) do
                    local y, kind = 70 + (i - 1) * 31, r.why == 'kind' and r.how ~= 'dress'
                    n[r.how] = (n[r.how] or 0) + 1
                    d.fill(17, y, 408, 28, edge); d.fill(17, y, 408, 28, tile, 1)
                    d.lab(26, y + 14, ({[1] = 'Main Weapon', [2] = 'Other Hand', [3] = 'Ranged', [5] = 'Head', [6] = 'Body', [7] = 'Hands', [8] = 'Legs', [9] = 'Feet'})[r.j] or '', 8.5, soft)
                    d.lab(112, y + 14, U.cut(L.item(r.id), 9, 150), 9, C.WHITE)
                    d.lab(417, y + 14, kind and 'Only Over That Type Of Weapon' or r.how == 'have' and (L.BAGS[r.at] or 'In Your Bags') or r.how == 'slip' and ('On Storage Slip %02d'):format(r.at) or r.why == 'job' and 'No Job Of Yours Can Wear It' or 'Not Yours', 8.5,
                        kind and C.GOLD or r.how == 'have' and C.GREEN or r.how == 'slip' and C.TEAL or C.DIM, 'r')
                end
                local y = 322
                local s = n.slip == 0 and '' or q.place == 'walk' and 'Walks to the Porter Moogle for what\'s on the slips first.' or q.place == 'here' and 'The Porter Moogle is right here for what\'s on the slips.'
                    or 'What\'s on the slips follows when you next walk up to a Porter Moogle.'
                if #q.plan == 0 then d.lab(221, 200, 'No Piece Looks Like That', 10, C.WHITE, 'c') end
                d.lab(221, y + 8, s, 8.5, soft, 'c')
                d.lab(221, y + 24, n.dress > 0 and 'What isn\'t yours stays on your own screens only.' or '', 8.5, soft, 'c')
                d.lab(221, y + 40, 'It\'s a lockstyle: everyone sees it, the real gear stays on.', 8.5, soft, 'c')
                local can = n.have + n.slip > 0 and q.place ~= 'demo' and not q.went
                button(17, 374, 408, 32, 'realgo', q.went and 'Working...' or q.place == 'walk' and n.slip > 0 and 'Walk To The Porter Moogle And Put It On' or q.place == 'wait' and n.slip > 0 and 'Put On What\'s In The Bags' or 'Put It On',
                    function() if can then E.real_go() end end, can, not can and C.DIM or nil, q.went and 'JobChangePlus is on it' or q.place == 'demo' and 'JobChangePlus is in its demo' or q.place == 'busy' and 'JobChangePlus is busy: this comes next' or can and 'JobChangePlus does it, and keeps the look for your jobs' or 'There\'s nothing of yours to put on')
                d.lab(221, 426, U.cut(q.said or '', 9, 400), 9, C.GREEN, 'c')
            end
        elseif L.page == 'when' then             -- when a group's look counts
            box(10, 40, 422, 24 + 3 * 33 + 6); d.fill(11, 41, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(11, 63, 420, 1, rim)
            d.lab(20, 52, 'When: ' .. L.who_name(L.who), 9, C.GOLD)
            local tip = {always = 'Wherever you are', town = 'Everywhere else they look as they really do', peace = 'They look as they really do from the start of a fight until a few seconds after it'}
            for i, q in ipairs(E.WHEN) do
                local is = (st.when[L.who] or 'always') == q[1]
                button(17, 70 + (i - 1) * 33, 408, 28, 'when' .. q[1], q[2], function() E.set_when(L.who, q[1]); L.page = nil end, is, is and C.GREEN, tip[q[1]])
            end
        elseif L.page == 'auto' then             -- (0.71) a look for a zone, for towns, and a new one each day
            local function head(y, h, s)
                box(10, y, 422, h); d.fill(11, y + 1, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(11, y + 23, 420, 1, rim)
                d.lab(221, y + 12, U.cut(s, 9, 404), 9, C.GOLD, 'c')
            end
            local key, now = not demo and windower.ffxi.get_info().zone or 239, not demo and st.looks[c.me()] or nil
            local zones = demo and {} or st.zones
            local function rule(y, k, id)
                local v = zones[k]
                head(y, 90, E.zone_name(k) .. ':  ' .. E.zone_says(v))
                local own = v and v ~= 'fav' and v ~= 'me'
                local some = next(st.favs) ~= nil
                for i, q in ipairs({
                    {own and v == now and 'Always ' .. E.zone_says(v) or now and 'Always ' .. E.zone_says(now) or 'Always A Look', now, own and v == now, now ~= nil, now and 'What you look like now, whenever you\'re there' or 'Put on a look first'},
                    {'A Random Favorite', 'fav', v == 'fav', some, some and 'One of your favorites each time you come there' or 'You have no favorites yet'},
                    {'Always Yourself', 'me', v == 'me', true, 'No look there, whatever you wear elsewhere'},
                    {'Nothing Special', nil, v == nil, true, 'You stay as you are'}}) do
                    button(17 + (i - 1) % 2 * 207, y + 28 + math.floor((i - 1) / 2) * 30, 201, 26, id .. i, U.cut(q[1], 9, 190), function() if not demo and q[4] then E.zone_set(k, q[2]) end end, q[3], q[3] and C.GREEN or not q[4] and C.DIM or nil, q[5] .. '. When you leave, you\'re what you were before')
                end
            end
            rule(40, key, 'here'); rule(133, 'town', 'town')
            local l = {}
            for k, v in pairs(zones) do l[#l + 1] = {E.zone_name(k), E.zone_says(v), k} end
            table.sort(l, function(a, b) return a[1] < b[1] end)
            L.zone_rows = #l; L.zone_top = U.clamp(L.zone_top or 0, 0, math.max(0, #l - 4))
            head(226, 128, #l > 4 and 'Places With A Look: ' .. #l .. ', Wheel For More' or 'Places With A Look')
            if #l == 0 then d.lab(221, 302, 'None Yet', 9, C.GREY, 'c') end
            for i = 1, 4 do
                local q = l[L.zone_top + i]
                if q then
                    local y = 253 + (i - 1) * 25
                    d.fill(17, y, 379, 22, edge); d.fill(17, y, 379, 22, tile, 1)
                    d.lab(206, y + 11, U.cut(q[1] .. ':  ' .. q[2], 9, 364), 9, C.WHITE, 'c')
                    button(399, y, 25, 22, 'unzone' .. i, 'x', function() E.zone_set(q[3], nil) end, false, d.over('unzone' .. i) and C.RED or C.WHITE, 'Nothing special there any more')
                end
            end
            head(357, 60, 'Surprise Me On My First Login Each Day')
            for i, q in ipairs({{'off', 'Off', 'You stay as you are'}, {'any', 'Any Monster', 'Another monster every day'}, {'fav', 'A Favorite', next(st.favs) and 'One of your favorites every day' or 'You have no favorites yet'}}) do
                local is, can = (demo and 'off' or st.daily) == q[1], q[1] ~= 'fav' or next(st.favs) ~= nil
                button(17 + (i - 1) * 137, 385, 133, 26, 'daily' .. q[1], q[2], function() if not demo and can then st.daily = q[1]; c.S.later() end end, is, is and C.GREEN or not can and C.DIM or nil, q[3])
            end
            if L.who ~= c.me() and not demo then d.lab(221, 432, 'All of this is for ' .. c.me() .. ' only', 8.5, soft, 'c') end
        elseif L.page == 'pool' then             -- (0.75) what random monsters are picked from
            local pool = demo and {} or st.pool
            local function head(y, h, s)
                box(10, y, 422, h); d.fill(11, y + 1, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(11, y + 23, 420, 1, rim)
                d.lab(221, y + 12, U.cut(s, 9, 404), 9, C.GOLD, 'c')
            end
            local function pick(k, on) if not demo then E.pool_set(k, on); L.pool_n = nil end end
            local key = {}
            for k in pairs(pool) do key[#key + 1] = k end
            table.sort(key); key = table.concat(key) .. #E.fav_list() .. (next(st.never) and 'n' or '')
            if not L.pool_n or L.pool_key ~= key then local _, n = E.pool_list(pool); L.pool_n, L.pool_key = n, key end
            local function cells(y, l, cols, w)
                for i, q in ipairs(l) do
                    local is = pool[q[1]] or false
                    button(17 + (i - 1) % cols * (w + 4), y + math.floor((i - 1) / cols) * 27, w, 24, 'pool' .. q[1], U.cut(q[2], 9, w - 8), function() pick(q[1]) end, is, is and C.GREEN,
                        is and 'Click: not only these any more' or q[4] or 'Click: random monsters are ' .. (q[1]:find('%d') and 'from ' .. q[2] or q[2]) .. '. More than one can be on')
                end
            end
            head(40, 24 + 7 * 27 + 8, 'Random Picks From: ' .. (L.pool_n == 0 and 'Nothing Fits, So From All' or L.pool_n .. ' Models') .. (next(pool) and '' or ', Everything'))
            cells(69, E.SORTS, 3, 133)
            head(264, 24 + 2 * 27 + 8, 'From These Expansions')
            cells(293, E.ERAS, 4, 99)
            head(353, 24 + 2 * 27 + 8, 'Also')
            local some, n, out = next(st.favs) ~= nil, not demo and E.beast(st.looks[c.me()]) or nil, 0
            for _ in pairs(st.never) do out = out + 1 end
            button(17, 382, 201, 24, 'poolfav', 'Only My Favorites', function() if some or pool.fav then pick('fav') end end, pool.fav or false, pool.fav and C.GREEN or not some and C.DIM or nil, some and 'Only the monsters you added to your favorites' or 'You have no favorites yet')
            button(222, 382, 201, 24, 'poolany', 'Also Who Can\'t Fight', function() pick('anyone') end, pool.anyone or false, pool.anyone and C.GREEN, 'Townsfolk and others without movements for a fight come, too')
            button(17, 409, 133, 24, 'poolnever', 'Never This One', function() if n and not demo then E.never(n); L.pool_n = nil end end, n and st.never[n] or false, not n and C.DIM or st.never[n] and C.RED or nil, n and 'The monster you are now doesn\'t come at random any more' or 'Be a monster first')
            button(154, 409, 133, 24, 'poolback', out > 0 and 'Let ' .. out .. ' Come Again' or 'Nobody Left Out', function() if not demo then st.never = {}; L.pool_n = nil; c.S.later() end end, false, out == 0 and C.DIM or nil, 'Nobody is left out any more')
            button(291, 409, 132, 24, 'poolall', 'Everything Again', function() if not demo then st.pool = {}; L.pool_n = nil; c.S.later() end end, false, not next(pool) and C.DIM or nil, 'All sorts from all expansions')
        elseif L.page == 'size' then             -- how big you are in the game
            local function grid(y, title, l, now, pick)
                box(10, y, 422, 24 + math.ceil(#l / 4) * 33 + 6); d.fill(11, y + 1, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(11, y + 23, 420, 1, rim)
                d.lab(20, y + 12, title, 9, C.GOLD)
                for i, q in ipairs(l) do
                    local is = q[1] == now
                    button(17 + (i - 1) % 4 * 103, y + 30 + math.floor((i - 1) / 4) * 33, 99, 28, 'big' .. q[1], q[2], function() if not demo then pick(q[1]) end end, is, is and C.GREEN, q[3])
                end
            end
            local y = 40
            if beast then
                grid(y, 'Fit The Camera', {{'small', 'Small', 'Every monster at a size that fits the camera, small'}, {'medium', 'Medium', 'Every monster at a size that fits the camera'}, {'large', 'Large', 'Every monster at a size that fits the camera, large'},
                    {'off', 'Real Size', 'Every monster at its own size'}}, demo and 'off' or st.fit, function(v) E.fit_cmd(v) end)
                y = y + 69
            end
            local l = {}
            for _, n in ipairs({25, 50, 75, 100, 125, 150, 200, 300, 400, 500, 750, 1000}) do l[#l + 1] = {n, n .. '%', n == 100 and 'Normal size' or beast and 'Just for this monster, and remembered for it' or n .. '% of your size'} end
            grid(y, beast and 'Or Just This Monster' or 'Your Size In The Game', l, demo and 100 or st.body, function(v) E.resize(v) end)
        elseif L.page == 'theme' then            -- all the colours, to pick from
            box(10, 40, 422, 406); d.fill(11, 41, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(11, 63, 420, 1, rim)
            d.lab(20, 52, 'Theme', 9, C.GOLD)
            -- the colours are pictures, side by side in three openings of the background: a menu made of text pieces took the game a while
            for col = 0, 2 do d.face(23 + col * 137, 70, 26, 372, card, true) end
            for i, n in ipairs(E.theme_names) do
                local t, is = c.themes[n], n == st.theme
                local x, y = 17 + (i - 1) % 3 * 137, 69 + math.floor((i - 1) / 3) * 34
                local name = 'theme' .. n
                if is or d.over(name) then d.fill(x + 34, y, 100, 30, bcol); d.fill(x + 34, y, 100, 30, hov, 1) end
                d.face(x + 6, y + 5, 26, 20, t[2] or {150, 160, 180}); d.face(x + 9, y + 8, 20, 14, t[1])      -- its border and its background
                d.lab(x + 42, y + 15, THEME[n] or L.title(n), 9, is and C.GREEN or C.WHITE)
                d.hit(x, y, 134, 30, name, function() c.run('theme ' .. n) end, is and 'The one you have' or 'Click: these colours')
            end
        elseif L.page then                       -- the options instead of the lines
            local y, last = L.page == 'blink' and 40 or 39, false
            local function head(s, n)            -- a box with its title on a bar of its own, and n lines
                box(10, y, 422, 24 + n * 17 + 2)
                d.fill(11, y + 1, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(11, y + 23, 420, 1, rim)
                d.lab(20, y + 12, L.title(s), 9, C.GOLD)
                y = y + 24; last = n
            end
            local function line(name, s, text, is, act, tip)
                local hot = d.over('opt' .. name)
                if hot then d.fill(13, y, 416, 16, hov) end
                d.lab(22, y + 9, U.cut(L.title(s), 9, 318), 9, is and C.WHITE or soft)
                d.fill(376, y + 1, 48, 15, is and bcol or edge); d.fill(376, y + 1, 48, 15, is and U.mix(bg, C.GREEN, 0.25) or deep, 1)
                d.lab(400, y + 9, L.title(text), 8.5, is and C.GREEN or C.DIM, 'c')
                d.hit(13, y, 416, 17, 'opt' .. name, function() if not demo then act() end end, tip)
                y, last = y + 17, last - 1
                if last > 0 then d.fill(18, y - 1, 406, 1, edge) else y = y + 5 end       -- (a thin line between two; then the next box)
            end
            local function choice(name, s, l, now, act)      -- more than on and off: all of them side by side, the one you have is lit
                d.lab(22, y + 9, U.cut(L.title(s), 9, 250), 9, C.WHITE)
                for i, q in ipairs(l) do
                    local x, is, hit = 424 - (#l - i + 1) * 50 + 2, q[1] == now, 'opt' .. name .. q[1]
                    d.fill(x, y + 1, 48, 15, (is or d.over(hit)) and bcol or edge); d.fill(x, y + 1, 48, 15, is and U.mix(bg, C.GREEN, 0.25) or d.over(hit) and hov or deep, 1)
                    d.lab(x + 24, y + 9, q[2], 8.5, is and C.GREEN or d.over(hit) and C.WHITE or C.DIM, 'c')
                    d.hit(x, y, 48, 17, hit, function() if not demo then act(q[1]) end end, q[3])
                end
                y, last = y + 17, last - 1
                if last > 0 then d.fill(18, y - 1, 406, 1, edge) else y = y + 5 end
            end
            local function opt(k, s, tip) local is = E.opt(k); line(k, s, is and 'on' or 'off', is, function() c.run('option ' .. k .. ' ' .. (is and 'off' or 'on')) end, tip) end
            if L.page == 'blink' then            -- a right click on Me, Party or Others
                local g = L.group
                local who = ({self = 'Me', party = 'Party', others = 'Others'})[g]
                local function set(k, v) st.blink[k] = v or nil; if not v then E.redo = true end c.S.later() end
                y = 72
                for i, q in ipairs({{'self', 'Me'}, {'party', 'Party'}, {'others', 'Others'}}) do
                    button(10 + (i - 1) * 141, 40, 140, 26, 'group' .. q[1], q[2], function() L.group = q[1] end, q[1] == g, q[1] == g and C.GOLD)
                end
                local function when(k, name, tip)
                    local is = st.blink[k]
                    line(k, name, is and 'on' or 'off', is, function() set(k, not is) end, tip)
                end
                head('No Blinking: ' .. who, g == 'self' and 2 or 3)
                when(g .. '.always', 'Always', 'Whatever is going on. A left click on the button below does the same')
                when(g .. '.combat', 'While I\'m Fighting', 'Only as long as you\'re in combat. Not needed with Always')
                if g ~= 'self' then when(g .. '.target', 'While They\'re My Target', 'Only the one you have targeted. Not needed with Always') end
                if g ~= 'self' then
                    head('Special Case', 1)
                    when('follow.always', 'Whoever I\'m Following', 'They never blink, in your party or not')
                end
                local l = {{'weapon', 'A Weapon That Was Taken Off', g == 'self' and 'An attack that strips you: you see bare hands at once' or 'You see it when they have no weapon any more'},
                    {'follow', 'Every Change Of Weapon', 'Only armor stays as it was'}, {'idle', g == 'self' and 'My Real Gear When I\'m Not Fighting' or 'Their Real Gear When They\'re Not Fighting', 'Gear changes only stay hidden in a fight'}}
                if g == 'self' then table.insert(l, 2, {'armor', 'Armor That Was Taken Off', 'The same for head, body, hands, legs and feet'}) end
                head('But Still Show:', #l + (g == 'self' and 1 or 0))
                local own_one = false
                for _, q in ipairs(l) do
                    local is, own = E.shows(g, q[1])
                    own_one = own_one or own
                    line(g .. q[1], q[2], is and 'on' or 'off', is, function() E.set_shows(g, q[1], not is); E.redo = true; c.S.later() end, q[3] .. (own and '. Set just for ' .. who or '. As on the Options page'))
                end
                if g == 'self' then opt('newjob', 'The gear of a new job', 'After a job change your new gear shows by itself, once. The same switch as on the Options page') end
                if own_one then button(10, y + 4, 200, 26, 'sameopt', 'Same As The Options Page', function() for _, q in ipairs(l) do E.set_shows(g, q[1]) end; E.redo = true; c.S.later() end, false, nil, 'Forgets what was set just for ' .. who .. ' under But Still Show') end
            else
            head('Locked or not blinking, but still show:', 6)
            opt('weapon', 'A weapon that was taken off', 'An attack that strips you: you see bare hands at once')
            opt('armor', 'Armor that was taken off', 'The same for head, body, hands, legs and feet')
            opt('follow', 'Every change of weapon', 'Only armor stays locked')
            opt('idle', 'My real gear when I\'m not fighting', 'The lock only counts while you\'re engaged')
            opt('style', 'A new lockstyle', 'Put on /lockstyle: it shows, and is locked from then on')
            opt('newjob', 'The gear of a new job', 'After a job change your new gear shows by itself, once, and is kept from then on')
            head('When an attack takes my weapon off:', 4)
            opt('sound', 'Play a sound', 'sounds/alert.wav: put another one there if you like. //dup alert tries it')
            opt('party', 'Say it in party chat', 'Everyone in your party reads it. One line, even if several of yours are hit')
            opt('windows', 'Tell me about my other characters', 'A red line here when it happens to one of them')
            opt('any', 'Also for armor and accessories', 'Not only weapons')
            head('Monsters and others:', 9)
            opt('ws', 'Monsters use their own weapon skills', 'A random move of that monster instead of your weapon skill\'s')
            local fin = not E.opt('finish') and 'off' or E.opt('wait') and 'full' or 'fit'
            choice('finish', 'Monsters finish their moves', {{'fit', 'Fit', 'Moves that are done before your next swing'}, {'full', 'Full', 'Any move, to its end: your swings and their damage show after it'}, {'off', 'Off', 'Any move, and the next swing cuts it'}}, fin, function(v)
                c.run('option finish ' .. (v == 'off' and 'off' or 'on')); c.run('option wait ' .. (v == 'full' and 'on' or 'off'))
            end)
            opt('ja', 'And gestures of their own for job abilities', 'A short one with a little light, instead of a player\'s that twists their body')
            opt('blue', 'And cast blue magic', 'The blue glow, their casting pose and the flash. The spell itself stays as the game shows it')
            opt('camera', 'The camera goes with my size', 'Closer when you\'re tiny, further back when you\'re a giant. Needs XICamera 0.9.5; your own camera settings stay as they are')
            opt('names', 'Pets are called what they look like', 'Over their head and in the log, only on your screen. GearSwap and the others still see the real name')
            choice('mount', 'Riding as a monster', {{'run', 'Run', 'It runs at the mount\'s speed, no mount to be seen'}, {'real', 'Me', 'You\'re yourself on the mount'}, {'keep', 'Keep', 'The monster stays, mount and all'}}, st.mount, function(v) c.run('mount ' .. v) end)
            opt('noglow', 'Hide the glow of other players\' weapons', 'Relic, mythic, empyrean and prime weapons are shown without it. Yours and your own characters\' keep it')
            line('share', 'Show my other characters as they look', st.share and 'on' or 'off', st.share, function() c.run('share ' .. (st.share and 'off' or 'on')) end, 'As in their own windows')
            end
        end
        local k, y0, y1 = L.pick, 9999, 0        -- the lines the open list covers (y0 to y1) aren't drawn
        local hits = k and matches()
        if k then
            local ry
            for i, r in ipairs(ROWS) do if r[1] == k.slot then ry = YS[i] end end
            local below, above = 446 - (ry + 28), ry - 2 - 40
            local down = below >= above or below >= SHOW * 24 + 6
            show = math.min(SHOW, math.floor(((down and below or above) - 6) / 24))
            if #hits > 0 then show = math.min(show, #hits) else show = 2 end
            local high = show * 24 + 6
            y0 = down and ry + 28 or ry - 2 - high
            y1 = y0 + high
        end
        local function free(i) return not L.page and (YS[i] >= y1 or YS[i] + 26 <= y0) end
        for _, g in ipairs(L.page and {} or GROUPS) do
            box(10, g[3], 422, (g[2] - g[1]) * 27 + 33)
            local a                              -- the strip behind the pictures, where they can be seen
            if g[2] >= ICON then
                for i = math.max(ICON, g[1]), g[2] + 1 do
                    if i <= g[2] and free(i) then a = a or i
                    elseif a then d.face(116, YS[a], 26, YS[i - 1] + 26 - YS[a], card, true); a = nil end
                end
            end
        end
        for i, r in ipairs(ROWS) do
            if free(i) then
                local y, slot = YS[i], r[1]
                local mine = k and k.slot == slot
                local text, changed, name = piece(slot)
                local off = beast and i > 3 and not mine       -- (a monster has no gear)
                d.lab(20, y + 13, r[2], 9, off and C.DIM or changed and C.WHITE or soft)
                local hot = d.over('row' .. slot)
                local x = i >= ICON and 146 or 116   -- the item's picture stands before its name
                d.fill(x, y, 394 - x, 25, (hot or mine) and bcol or edge)
                d.fill(x, y, 394 - x, 25, mine and deep or hot and hov or tile, 1)
                d.hit(116, y, 278, 25, 'row' .. slot, function() if mine then L.pick = nil else open(slot) end end,
                    slot == 'saved' and 'Click: show a saved look, or type a name to save this one' or slot == 'monster' and 'Click, then type part of a name, or a model number'
                    or slot == 'fav' and 'Click: pick one of your favorites, or add the monster you are now'
                    or off and 'A monster has no gear. Choosing some makes it a person again' or 'Click, then type part of the name')
                if mine then
                    d.lab(x + 9, y + 13, U.cut(k.text .. '|', 10, 374 - x - 12), 10, C.WHITE)
                    if k.text == '' then d.lab(x + 19, y + 13, slot == 'saved' and 'Type A Name' or 'Type Part Of A Name', 9, C.DIM) end
                else d.lab(x + 9, y + 13, U.cut((slot == 'monster' or slot == 'saved' or slot == 'fav') and changed and text or L.title(text), 9.5, 374 - x - 12), 9.5, changed and C.GREEN or C.GREY) end
                d.lab(381, y + 13, mine and '-' or '+', 10, soft, 'c')
                if i >= ICON and (name or mine) then frame(116, y, 25, name and icon_of(slot, name), changed or hot or mine, not changed) end
                if changed then button(398, y, 26, 25, 'x' .. slot, 'x', function() clear(slot) end, false, d.over('x' .. slot) and C.RED or C.WHITE,
                    slot == 'saved' and 'Delete this saved look' or slot == 'fav' and 'No favorite any more' or 'As it really is') end
            end
        end
        if k then
            k.at = U.clamp(k.at, 1, math.max(1, #hits))
            k.top = U.clamp(k.top, 0, math.max(0, #hits - show))
            local y, high = y0, y1 - y0
            local pics = (k.slot == 'set' or AT[k.slot] and AT[k.slot] > 2) and #hits > 0
            local lx = pics and 146 or 119
            if pics then                         -- the left part, with the items' pictures, is a picture itself
                d.face(116, y, 28, high, bcol, true); d.face(117, y + 1, 27, high - 2, deep)
                d.fill(144, y, 282, high, bcol); d.fill(144, y + 1, 281, high - 2, deep)
            else d.fill(116, y, 310, high, bcol); d.fill(116, y, 310, high, deep, 1) end
            if #hits == 0 then d.lab(271, y + high / 2, k.slot == 'saved' and (look() and 'Nothing saved yet. Type a name.' or 'Put something on first.') or k.slot == 'fav' and k.text == '' and 'None yet. Be a monster first, then add it here.' or 'Nothing with that name', 9, C.GREY, 'c') end
            L.over = nil
            for i = 1, show do
                local e = hits[i + k.top]
                if e then
                    local ry, name = y + 3 + (i - 1) * 24, 'pick' .. (i + k.top)
                    if d.over(name) then L.over = i + k.top end
                    local lit = d.over(name) or k.at == i + k.top
                    if lit then d.fill(lx, ry + 1, 412 - lx, 22, d.over(name) and hov or tile) end
                    if pics and not e[3] then frame(119, ry + 1, 22, icon_of(k.slot, e[1]), lit) end
                    d.lab(lx + 8, ry + 12, U.cut(e[3] == 'save' and 'Save This Look As "' .. e[1] .. '"' or pics and not e[3] and L.title(e[1]) or e[1], 9.5, (k.slot == 'monster' and 362 or k.slot == 'fav' and 388 or 404) - lx), 9.5, e[3] and C.GOLD or C.WHITE)
                    if k.slot == 'fav' and not e[3] then d.lab(402, ry + 12, 'x', 9, d.over('unfav' .. e[2]) and C.RED or C.DIM, 'c') end
                    if k.slot == 'monster' and not e[3] and E.files[e[2]] then      -- who can fight
                        local b = E.brief(e[2])
                        if b ~= '' then d.lab(408, ry + 12, L.title(b), 8, b == 'fights' and C.GREEN or b == 'person' and soft or C.DIM, 'r') end
                    end
                    d.hit(119, ry, 293, 24, name, function() choose(e) end, e[3] == 'add' and 'Click: a favorite from now on' or e[3] == 'dice' and 'Click: any of them' or 'Click: that\'s it')
                    if k.slot == 'fav' and not e[3] then d.hit(390, ry, 22, 24, 'unfav' .. e[2], function() E.fav(e[2], false); k.hits = nil end, 'No favorite any more') end
                end
            end
            if #hits > show then                 -- how far down the list is
                local h = math.max(12, (high - 6) * show / #hits)
                d.fill(416, y + 3, 6, high - 6, tile)
                d.fill(416, y + 3 + (high - 6 - h) * k.top / (#hits - show), 6, h, bcol)
                -- (0.70.75) the bar can be pulled: it held nothing before, so a pull there moved the whole window
                local most, room = #hits - show, high - 6 - h
                d.hit(412, y + 3, 14, high - 6, 'listbar', function() end, 'Pull to go up and down the list', function(_, dy, right)
                    if right or room <= 0 then return end
                    if not k.drag or math.floor(k.drag + 0.5) ~= k.top then k.drag = k.top end      -- (the wheel or the arrows moved it since)
                    k.drag = k.drag + dy / (L.k or 1) * most / room
                    local top = U.clamp(math.floor(k.drag + 0.5), 0, most)
                    if top ~= k.top then k.top = top; L.dirty = true end
                    if k.drag < 0 then k.drag = 0 elseif k.drag > most then k.drag = most end
                end)
            end
        end
        if not k then L.over = nil end
        d.part(2)
        -- the picture, in a frame with brighter corners
        local back = U.mix(bg, {0, 0, 0}, 0.15)
        local seen = E.beast(L.shown_look)
        if P.none then
            d.fill(PX, PY, PW, PH, edge); d.fill(PX, PY, PW, PH, back, 1)
            d.lab(PX + PW / 2, PY + PH / 2 - 10, P.why and 'No Picture' or 'No Picture Yet', 10, C.GREY, 'c')
            d.lab(PX + PW / 2, PY + PH / 2 + 10, U.cut(P.why or L.who == c.me() and 'Change a piece of gear once' or 'Not seen yet', 8.5, PW - 16), 8.5, C.DIM, 'c')
        else
            d.face(PX, PY, PW, PH, edge, true); d.face(PX + 1, PY + 1, PW - 2, PH - 2, back)
            for _, q in ipairs({{0, 0}, {1, 0}, {0, 1}, {1, 1}}) do
                d.face(PX + q[1] * (PW - 22), PY + q[2] * (PH - 3), 22, 3, bcol); d.face(PX + q[1] * (PW - 3), PY + q[2] * (PH - 22), 3, 22, bcol)
            end
            d.big(PX + 3, PY + 3, PW - 6, PH - 6)
        end
        d.hit(PX, PY, PW, PH, 'you', nil, 'Drag: turn around. Hold the right button: up and down too. Wheel: your size in the game', function(by, down, right)
            P.turn = (P.turn + by * 2 * math.pi / (PW * (L.k or 1))) % (2 * math.pi)
            if right then P.tilt = U.clamp(P.tilt + down * math.pi / (PH * (L.k or 1)), -1.4, 1.4) end      -- (down: you see it from above)
        end)
        if L.who:sub(1, 1) == '*' and L.demo_look == nil and L.page ~= 'who' then      -- (nobody in particular: the picture is only somebody to show it on)
            d.lab(PX + PW / 2, PY + PH - 28, 'Example Only. This Is For', 8, soft, 'c')
            d.lab(PX + PW / 2, PY + PH - 13, U.cut(E.crowd_of[L.who] and E.crowd_of[L.who].npc and (L.who == '*npc' and 'Every NPC In Town' or L.who_name(L.who)) or (L.who == '*' and 'Every Player' or L.who_name(L.who)) .. ' Without Their Own Look', 8.5, PW - 12), 8.5, C.GOLD, 'c')
        end
        -- what a monster can do, under it
        if seen then
            local can, cannot, light = E.moves(seen)
            local a = can and (#can > 0 and 'It can ' .. table.concat(can, ', ') or 'It never moves') or ''
            local b = cannot and #cannot > 0 and 'No moves to ' .. table.concat(cannot, ', ') or ''
            if light then d.lab(PX + PW / 2, PY + PH / 2, 'Made of light: only the game can show it', 8.5, C.GREY, 'c') end
            d.lab(PX + PW / 2, 394, U.cut(a, 8, PW - 4), 8, soft, 'c'); d.lab(PX + PW / 2, 409, U.cut(b ~= '' and b or 'Model ' .. seen, 8, PW - 4), 8, b ~= '' and C.GOLD or C.DIM, 'c')
        else
            d.lab(PX + 2, 400, 'Only You See This', 8, soft)
            local is = E.opt('hollow')
            -- (only with a hood or an open helmet on: nothing else can be empty)
            if P.helm then button(PX + PW - 92, 389, 92, 24, 'hollow', 'Empty Helm', function() c.run('option hollow ' .. (is and 'off' or 'on')) end, is, nil, is and 'Helmets are shown with nobody in them. Click for the face' or 'Shows helmets and hoods with nobody in them, only in this picture') end
        end
        button(PX, 420, 74, 26, 'fight', P.fight and 'Fighting' or 'Standing', function() P.fight = not P.fight end, P.fight, nil, 'The pose in the picture')
        button(PX + 79, 420, 62, 26, 'front', 'Face Me', function() P.turn, P.tilt = 0, 0 end, false, nil, 'Turn the picture to the front again')
        if demo or L.who == c.me() then          -- how big you are in the game
            local big = demo and 100 or st.body
            button(PX + 150, 420, 24, 26, 'smaller', '-', function() if not demo then E.resize('down') end end, false, nil, 'Smaller in the game. The wheel over the picture does it too')
            button(PX + 177, 420, 54, 26, 'size', big .. '%', function() L.pick, L.ask, P.play = nil, nil, nil; L.page = L.page ~= 'size' and 'size' or nil end, big ~= 100 or L.page == 'size', big ~= 100 and C.GREEN,
                'How big you are in the game (the picture always fits). Click: pick a size')
            button(PX + 234, 420, 24, 26, 'bigger', '+', function() if not demo then E.resize('up') end end, false, nil, 'Bigger in the game, up to ten times. The wheel over the picture does it too')
        end
        if not demo and L.who:sub(1, 1) == '*' then      -- when a group's look counts
            local w, s = st.when[L.who] or 'always', 'Always'
            for _, q in ipairs(E.WHEN) do if q[1] == w then s = q[2] end end
            button(PX + 146, 420, 112, 26, 'when', w == 'peace' and 'Not Fighting' or s, function() L.pick, L.ask, P.play = nil, nil, nil; L.page = L.page ~= 'when' and 'when' or nil end, w ~= 'always' or L.page == 'when', w ~= 'always' and C.GREEN,
                'When they look like this. Click: pick')
        end
        -- gear changes: nothing of them to be seen, or at least no blinking
        local locked = not demo and E.locked(L.who)
        local function titled(x, w, s)           -- a small box with its title on a bar
            box(x, 452, w, 60); d.fill(x + 1, 453, w - 2, 20, U.mix(bg, bcol, 0.2)); d.fill(x + 1, 473, w - 2, 1, rim)
            d.lab(x + w / 2, 463, s, 9, C.GOLD, 'c')
        end
        titled(10, 150, 'Lock'); titled(166, 266, 'No Blinking')
        button(16, 480, 138, 26, 'lock', beast and 'Locked (Monster)' or locked and 'Locked' or 'Lock This Look', function() if not demo then L.pick = nil; E.lock(L.who, not locked) end end,
            locked or beast, (locked or beast) and C.GREEN, beast and 'A monster stays as it is, whatever gear is changed' or locked and 'Click: gear changes show again' or 'Stay exactly like this, whatever gear is changed')
        for i, q in ipairs({{'self', 'Me', 'You don\'t blink when you change gear'}, {'party', 'Party', 'Your party doesn\'t blink when they change gear'}, {'others', 'Others', 'Nobody else blinks when they change gear'}}) do
            local is = st.blink[q[1] .. '.always']
            local some = not is and (st.blink[q[1] .. '.combat'] or st.blink[q[1] .. '.target'])
            button(172 + (i - 1) * 86, 480, 82, 26, 'blink' .. q[1], q[2], function() if not demo then c.run('blink ' .. q[1] .. ' always ' .. (is and 'off' or 'on')) end end, is, is and C.GREEN or some and C.GOLD,
                (some and 'Only at certain moments' or q[3]) .. '. Right click for more options')
        end
        box(10, 518, 422, 38); box(PX, 452, PW, 104)
        local op = L.page and L.page ~= 'monster'
        local half = beast and (PW - 18) / 2 or PW - 12
        button(PX + 6, 458, half, 26, 'options', op and 'Back To The Look' or 'Options', function() L.pick, P.play = nil, nil; L.ask = nil; L.page = not op or nil end, op, nil, op and 'The gear and monsters again. A right click anywhere does it too' or 'What still shows while locked, the alarm for lost weapons, and more')
        if beast then
            local card = L.page == 'monster'
            button(PX + 12 + half, 458, half, 26, 'card', card and 'Back To The Look' or 'What It Can Do', function() L.pick, P.play = nil, nil; L.card_top = 0; L.page = not card and 'monster' or nil end, card, nil, card and 'The gear and monsters again' or 'Its attacks and moves, to look at one by one, and others of its kind. //dup monster')
        end
        local y = 524
        -- two pairs: a random monster, with the size as it fits or any; random gear, and the way back
        local mine = demo or L.who == c.me()
        local any = mine and not demo and E.opt('anysize')
        local crowd = not demo and L.who:sub(1, 1) == '*'
        local mix = crowd and st.opt.mixed
        local few = not demo and next(st.pool) ~= nil
        button(107, y, 26, 26, 'rpool', '...', function() L.pick, L.ask, P.play = nil, nil, nil; L.page = L.page ~= 'pool' and 'pool' or nil end, L.page == 'pool', few and C.GREEN or nil, 'What Random Monster picks from: ' .. (demo and 'Every Sort' or E.pool_name(st.pool)) .. '. Click to choose')
        button(16, y, 92, 26, 'rmonster', 'Random Monster', function() L.pick = nil; if mix then E.set_each(L.who, 'monster') elseif any then c.run('random all') else put(E.random_monster()) end end, false, nil, any and 'Any monster, at any size. Click again for another' or 'Click again for another')
        if crowd then button(133, y, 72, 26, 'rall', 'Each Own', function() st.opt.mixed = not mix or nil; c.S.later() end, mix, mix and C.GREEN, mix and 'Random gives each of them a different one, and they keep it. Click: the same for all' or 'Click: Random Monster and Random Gear give each of them a different one')
        else button(133, y, 72, 26, 'rall', 'Any Size', function() if not demo and mine then st.opt.anysize = not any or nil; c.S.later() end end, any, any and C.GREEN or not mine and C.DIM,
            not mine and 'Sizes are only for yourself' or any and 'Random monsters come at any size. Click: at a size that fits' or 'Click: random monsters come at any size, too') end
        button(221, y, 98, 26, 'rgear', 'Random Gear', function() L.pick = nil; if mix then E.set_each(L.who, 'gear') else put(E.random_gear()) end end, false, nil, 'A matching set and any weapons')
        button(318, y, 108, 26, 'real', 'Back To Normal', function() L.pick = nil; put(nil); if not demo and L.who == c.me() and st.body ~= 100 then E.resize(100) end end, false, nil, 'Nothing changed at all')
        local own = demo or L.who == c.me() or E.mates[L.who] ~= nil
        local real = own and (demo or E.has_jc())
        local tw = real and (PW - 18) / 2 or PW - 12
        if real then
            local ok = not demo and E.gear_of(L.who) ~= nil
            button(PX + 12 + tw, 491, tw, 26, 'realb', 'Wear It For Real', function() if ok then L.pick, L.ask, P.play = nil, nil, nil; if L.page == 'real' then L.page = nil elseif E.real_ask(L.who) then L.page = 'real' end end end, L.page == 'real', not ok and not demo and C.DIM or nil,
                ok and 'JobChangePlus can put it on for real, if you own the pieces (in the bags or on the slips)' or beast and 'A monster can\'t be worn for real: pick gear' or 'Pick some gear first, then JobChangePlus can put it on for real if you own the pieces')
        end
        button(PX + 6, 491, tw, 26, 'theme', 'Theme: ' .. (THEME[st.theme] or L.title(st.theme)), function() L.pick, L.ask, P.play = nil, nil, nil; L.page = L.page ~= 'theme' and 'theme' or nil end, L.page == 'theme', nil, 'Click: pick from all the colours. //adm theme does all your addons')
        button(PX + 6, y, (PW - 18) / 2, 26, 'auto', 'Zones And Daily', function() L.pick, L.ask, P.play, L.zone_top = nil, nil, nil, 0; L.page = L.page ~= 'auto' and 'auto' or nil end, L.page == 'auto', nil, 'Another look in some zones or in towns, and something new each day')
        button(PX + 12 + (PW - 18) / 2, y, (PW - 18) / 2, 26, 'sync', 'Copy To Others', function() if not demo then c.S.sync() end end, false, nil, 'To your other characters: window, options, favorites, no blinking, swaps and saved looks. //dup sync look copies what you look like too')
        local tip = L.tip()
        local oops = L.oops and L.oops[2] > os.clock() and L.oops[1]
        local say = oops or tip or k and (#hits .. (k.slot == 'saved' and ' saved' or k.slot == 'fav' and ' to pick from' or ' found') .. '. Type, wheel or arrows; Enter takes it. Right click: back.') or L.page and 'Right click: back to the look.' or demo and 'Demo: nothing here is real.' or 'Drag to move. Ctrl + wheel: size. Esc: close.'
        d.lab(14, HIGH - 14, U.cut(say, 9, WIDE - 28), 9, oops and C.RED or tip and soft or C.DIM)
        local s = math.min(st.scale, (ws.ui_y_res - 4) / HIGH, (ws.ui_x_res - 4) / WIDE)
        L.k = s                                  -- (as it's really drawn: it never gets bigger than the screen)
        return {w = WIDE, h = HIGH, x = st.x, y = st.y, k = s, bg = bg, bcol = bcol, bar = U.mix({0, 0, 0}, bcol, 0.26), bw = th[2] and math.max(1, U.round(2 * s)) or 1, top = 32}
    end
    function L.step(now)                         -- every frame
        if not L.open or not c.st() then return end
        if #queue > 0 then extract() end
        if L.oops and L.oops[2] < now then L.oops, L.dirty = nil, true end
        if L.revealed then look_up() end
        if L.page == 'real' and E.real_at.asked and now - E.real_at.asked > 4 and not E.real_at.late then E.real_at.late, L.dirty = true, true end
        if L.page == 'who' and now > (L.who_at or 0) then       -- somebody came, or you target another
            L.who_at = now + 0.5
            local t = {}
            for _, r in ipairs(L.people()) do for _, q in ipairs(r) do t[#t + 1] = q[1] .. q[2] end end
            t = table.concat(t, '|')
            if t ~= L.who_key then L.who_key, L.dirty = t, true end
        end
        if L.mini then return end
        L.picture_tick(now)
    end
    function L.moved(x, y) c.st().x, c.st().y = x, y end
    function L.size(by)
        local st = c.st()
        local n = U.clamp(U.round((st.scale + by) * 100) / 100, 0.6, 2)
        if n == st.scale then return end
        if L.geo then st.x, st.y = U.round(L.geo.x + (L.geo.w - (L.mini and MINI or WIDE) * n) / 2), L.geo.y end
        st.scale = n; c.S.later(); L.dirty = true
    end
    function L.back()                            -- a right click: out of the list, or out of the options
        if L.mini then return L.minimize(false) end
        local g = (L.hover or ''):match('^blink(%a+)$')
        if g and not (L.page == 'blink' and L.group == g) then
            L.pick, L.ask, P.play = nil, nil, nil; L.page, L.group = 'blink', g; L.dirty = true
            return
        end
        if L.ask then L.ask = nil elseif L.pick then L.pick = nil elseif L.page then L.page, P.play = nil, nil end
        L.dirty = true
    end
    function L.wheel(up)
        if not L.pick and L.hover == 'you' and L.demo_look == nil and L.who == c.me() then return E.resize(up and 'up' or 'down') end
        if L.pick then L.pick.top = math.max(0, L.pick.top + (up and -3 or 3)); L.dirty = true
        elseif L.page == 'borrow' and not L.mini then BW.wheel(up)
        elseif L.page == 'who' then L.who_top = math.max(0, (L.who_top or 0) + (up and -1 or 1)); L.dirty = true
        elseif L.page == 'auto' and (L.zone_rows or 0) > 4 then L.zone_top = math.max(0, (L.zone_top or 0) + (up and -1 or 1)); L.dirty = true
        elseif (L.page == 'monster' or L.mini) and (L.card_rows or 0) > 6 then L.card_top = math.max(0, (L.card_top or 0) + (up and -1 or 1)); L.dirty = true end
    end
    L.BAGS = {[0] = 'Inventory', [1] = 'Mog Safe', [2] = 'Storage', [4] = 'Mog Locker', [5] = 'Mog Satchel', [6] = 'Mog Sack', [7] = 'Mog Case', [8] = 'Wardrobe', [9] = 'Mog Safe 2', [10] = 'Wardrobe 2', [11] = 'Wardrobe 3', [12] = 'Wardrobe 4', [13] = 'Wardrobe 5', [14] = 'Wardrobe 6', [15] = 'Wardrobe 7', [16] = 'Wardrobe 8'}
    function L.item(id)
        local ok, r = pcall(function() return require('resources').items[id].en end)
        return ok and r or 'Item ' .. id
    end
    function L.who_name(n)
        if E.crowd_of[n] then return E.crowd_of[n][2] elseif n == '*' then return 'Everyone Else' elseif n == '@' then return 'All Your Trusts' elseif n == '@~' then return 'All Your Pets' end
        return n:sub(1, 1) == '@' and E.title(n) .. (n:sub(2, 2) == '~' and ' (Pet)' or ' (Trust)') or n
    end
    function L.people()                          -- who the window can be for, in rows (n: how many have place in it) of {who, what they are to you}
        local rows, have = {}, {}
        local function row(n) if not rows[#rows] or #rows[#rows] > 0 then rows[#rows + 1] = {} end; rows[#rows].n = n end
        local function add(n, what)
            if not n or have[n] then return end
            have[n] = true
            if #rows[#rows] >= rows[#rows].n then row(rows[#rows].n) end
            rows[#rows][#rows[#rows] + 1] = {n, what or ''}
        end
        local function crowd()
            row(1); add('*')
            for _, q in ipairs(E.CROWD) do
                if q[1] == '*mithra' then row(2) elseif q[1] == '*party' or q[1] == '*hume' or q[1] == '*npc' then row(3) end
                add(q[1])
            end
            return rows
        end
        row(2)
        if L.demo_look ~= nil then add('Corwin', 'You'); add('Elspeth', 'Target'); add('Bramble', 'Your Character'); return crowd() end
        add(c.me(), 'You')
        local t = windower.ffxi.get_mob_by_target('t')
        if t and not t.is_npc and t.name and t.name:find('^%u%l+$') then add(t.name, 'Target') end
        local function sorted(from, what)
            local o = {}
            for n in pairs(from) do if not n:find('^[@*]') then o[#o + 1] = n end end
            table.sort(o)
            for _, n in ipairs(o) do add(n, what) end
        end
        sorted(E.mates, 'Your Character')
        local near = {}                          -- (one whose window hasn't answered, but who stands here)
        for n in pairs(E.my_files()) do if windower.ffxi.get_mob_by_name(n) then near[n] = true end end
        sorted(near, 'Your Character'); sorted(c.st().looks, 'Has A Look')
        if L.who and not L.who:find('^[@*]') then add(L.who) end
        for _, pets in ipairs({false, true}) do
            local l = E.trust_list(pets)
            if #l > 0 then row(2); add(pets and '@~' or '@') end
            for _, q in ipairs(l) do add(q.who) end
        end
        if L.who and L.who:sub(1, 1) == '@' then add(L.who) end
        return crowd()
    end
    function L.open_up(who)
        if who and who ~= L.who and (L.page == 'real' or L.page == 'when' or L.page == 'size' or L.page == 'who') then L.page = nil end
        L.who = who or L.who or c.me()
        if L.mini then L.minimize(false) end
        L.demo_look = nil
        if L.demo then L.demo_look = 'm1177' end
        L.pick = nil
        if not c.st().open then c.st().open = true; c.S.later() end
        L.show()
    end
    function L.shut(keep)
        L.pick, L.page, L.ask, L.said, P.play, L.mini, L.did = nil, nil, nil, nil, nil, nil, nil; L.close(); picture_off(); c.closed()
        L.demo, L.demo_look = nil, nil
        if c.st() and not keep then c.st().open = false; c.S.later() end
        if keep then L.who = nil end
    end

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
        if L.open and not L.mini and L.page == 'borrow' and BW.typing then held[dik] = true; BW.key_in(dik, KEYS[dik]); return true end
        if L.open and L.page == 'help' and L.ask then      -- typing the rest of a command
            held[dik] = true
            local ch = KEYS[dik]
            if dik == 1 then L.ask = nil
            elseif dik == 28 or dik == 156 then local s = L.ask:gsub('%s+$', ''); L.ask = nil; if s ~= '' then L.run_line(s) end
            elseif dik == 14 then L.ask = L.ask:sub(1, -2)
            elseif ch and #L.ask < 60 then L.ask = L.ask .. ch end
            L.dirty = true
            return true
        end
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
                if #k.text > #was and #now == 1 and k.slot ~= 'saved' and not tonumber(k.text) then choose(now[1]); L.after = os.clock() + 0.8 end      -- only one left: that's it
            end
        end
        L.dirty = true
        return true
    end
    return L
end

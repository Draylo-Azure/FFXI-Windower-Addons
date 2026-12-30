--[[
    questcard - point at a !! over an NPC: which quest it is, what it asks for and what you get. Part of Libra (overname.lua).
    The client and the summary are the game's own words, read from its files as they're shown (questmarks.lua); what to bring and the
    rewards come from quests.txt. It's drawn as Libra's window is (view.lua), so it sits over other addons' words.
]]
local I = ...
local V = loadfile(windower.addon_path .. 'view.lua')()       -- (a window of its own, apart from the settings)
local U, C = V.U, V.C
local res = require('resources')
local RED = {255, 125, 110}
local GREEN, BLUE, GIL = {140, 235, 140}, {130, 180, 255}, 65535
local WIDE, PAD, ICON = 336, 14, 20
local M = {}
-- (Dec 27) a double click opens the quest in Chronicle (Jintawk's addon): its places, by the log's number. The quests' numbers are the game's in both
local AREAS = {[0] = 'sandoria', 'bastok', 'windurst', 'jeuno', 'other', 'outlands', 'toau', 'wotg', 'abyssea', 'adoulin', 'coalition'}
local STORIES = {[0] = 'sandoria', 'bastok', 'windurst', 'zilart', 'toau', 'wotg', 'cop', [9] = 'acp', [10] = 'mkd', [11] = 'asa', [12] = 'adoulin', [13] = 'rov'}
local TWICE = 0.35
local set = {x = 0, y = 0, scale = 1, theme = 'classic', font = 'Segoe UI'}
V.WIDTH, V.SPARE, V.foot = WIDE, 4, ''
V.newer = function(t) return require('ontop').newer(t) end
V.settings(set)
-- items' pictures, taken from the game's files once each. In a folder of their own: icons/ holds the buffs', and the numbers would clash
local ITEMS = windower.addon_path .. 'icons/items/'
local have, asked, queue, extractor = {}, {}, {}, nil
function V.item_icon(id)
    if have[id] or asked[id] then return have[id] end
    local p = ITEMS .. id .. '.bmp'
    if windower.file_exists(p) then have[id] = p; return p end
    asked[id] = true
    queue[#queue + 1] = id
end
function V.extract_next(who)
    local id = table.remove(queue, 1)
    if not id then return end
    if extractor == nil then local ok, m = pcall(require, 'icon_extractor'); extractor = ok and m or false end
    if not extractor then return end
    if not windower.dir_exists(windower.addon_path .. 'icons/') then windower.create_dir(windower.addon_path .. 'icons/') end
    if not windower.dir_exists(ITEMS) then windower.create_dir(ITEMS) end
    local p = ITEMS .. id .. '.bmp'
    local tmp = p .. '.' .. (who or 'x') .. '.tmp'      -- each game window writes its own file, then moves it into place
    pcall(extractor.item_by_id, id, tmp)
    if windower.file_exists(p) then os.remove(tmp) elseif windower.file_exists(tmp) then os.rename(tmp, p) end
    if windower.file_exists(p) then have[id] = p; V.dirty = true end
end
local function comma(n) local s = tostring(n); repeat local c; s, c = s:gsub('^(%d+)(%d%d%d)', '%1,%2') until c == 0; return s end
local function owned()                                       -- what's in your inventory, counted when the card opens
    local have, ok, bag = {}, pcall(windower.ffxi.get_items, 0)
    for _, it in ipairs(ok and type(bag) == 'table' and bag or {}) do if type(it) == 'table' and (it.id or 0) > 0 then have[it.id] = (have[it.id] or 0) + (it.count or 1) end end
    local ok2, gil = pcall(function() return windower.ffxi.get_items('gil') end)
    have[GIL] = ok2 and tonumber(gil) or 0
    return have
end
local function name_of(id) local r = res.items[id]; return r and (r.en or r.name) or 'Item ' .. id end
local function title_of(q) local d = I.text(q); local t = d and d.title and d.title:gsub('^[%+_%s]+', ''):gsub('%s+$', '') or ''; return t ~= '' and t or q.title end
-- the card's lines, and how tall it is
local function lines_of(quests)
    local out, y, have = {}, 44, owned()
    local many = #quests > 1
    M.tops = {0}
    local function text(s, size, col, x, how) out[#out + 1] = {'t', x or PAD, y, s, size, col, how} end
    local function item(id, words, col, note)
        out[#out + 1] = {'i', PAD, y - 2, id}
        out[#out + 1] = {'t', PAD + ICON + 8, y + 8, words, 9.5, col}
        if note then out[#out + 1] = {'t', WIDE - PAD, y + 8, note[1], 8.5, note[2], 'r'} end
        y = y + ICON + 4
    end
    for k = 1, math.min(#quests, 3) do
        local e = quests[k]
        local q, d = e.q, I.text(e.q) or {}
        if k > 1 then
            out[#out + 1] = {'l', PAD, y}; M.tops[k] = y; y = y + 14
            text(U.cut(title_of(q), 10, WIDE - 2 * PAD - 80), 10, C.GOLD); text(e.mission and 'Mission' or e.on and 'Under Way' or 'Can Start', 8.5, e.mission and RED or e.on and BLUE or GREEN, WIDE - PAD, 'r'); y = y + 17
        end
        if d.client and not many then text(U.cut(d.client, 8.5, WIDE - 2 * PAD), 8.5, C.GREY); y = y + 17 end
        for _, l in ipairs(d.summary and U.wrap(d.summary, 9, WIDE - 2 * PAD - 6, many and 2 or 6) or {}) do text(l, 9, C.WHITE); y = y + 15 end
        if q.need ~= '' then
            y = y + 6; text('Bring', 9, C.GOLD); y = y + 13
            for group in q.need:gmatch('[^;]+') do
                local first = true
                for way in group:gmatch('[^/]+') do
                    for one in way:gmatch('[^+]+') do
                        local id, n = one:match('^(%d+)%*(%d+)!?$')
                        local given = one:sub(-1) == '!'
                        local gil = one:match('^g(%d+)$')
                        if gil then id, n = GIL, gil end
                        id, n = tonumber(id), tonumber(n)
                        if id then
                            local h = have[id] or 0
                            item(id, (first and '' or 'Or ') .. comma(n) .. ' ' .. name_of(id), C.WHITE, not gil and {h >= n and 'You Have ' .. h or h > 0 and 'You Have ' .. h or given and 'Given In The Quest' or 'None In Your Bag', h >= n and GREEN or C.GREY} or nil)
                        end
                    end
                    first = false
                end
            end
        end
        local some = e.mission
        if not e.mission then y = y + 6; text('Reward', 9, C.GOLD); y = y + 13 end
        for one in q.reward:gmatch('[^;]+') do
            local what, v = one:sub(1, 1), one:sub(2)
            some = true
            if what == 'i' then
                local id, n = v:match('^(%d+)%*(%d+)$')
                id, n = tonumber(id), tonumber(n)
                if id then item(id, (n > 1 and n .. ' ' or '') .. name_of(id), C.WHITE) end
            elseif what == 'g' then item(GIL, comma(v) .. ' Gil', C.WHITE)
            else
                local r = what == 'k' and res.key_items[tonumber(v)]
                local s = what == 'k' and 'Key Item: ' .. (r and (r.en or r.name) or v) or what == 'x' and comma(v) .. ' Experience Points' or what == 'b' and comma(v) .. ' Bayld' or 'A Title'
                y = y + 2; text(s, 9, C.WHITE); y = y + 15
            end
        end
        if not some then text('Not Listed', 9, C.GREY); y = y + 16 end
        local wants = {}
        if not e.on and q.fame > 1 then wants[#wants + 1] = 'Fame ' .. q.fame end
        if not e.on and q.level > 1 then wants[#wants + 1] = 'Level ' .. q.level end
        if #wants > 0 then y = y + 3; text('Needs ' .. table.concat(wants, ', '), 8.5, {255, 180, 80}); y = y + 15 end
    end
    if #quests > 3 then text('And ' .. #quests - 3 .. ' More', 8.5, C.GREY); y = y + 15 end
    y = y + 4; text('Double-Click: Open In Chronicle', 8.5, C.GREY, WIDE / 2, 'c'); y = y + 15
    return out, y + 2
end
function V.content(p)
    local e = M.quests and M.quests[1]
    if not e then return V.HEIGHT end
    p.lab(PAD, 15, U.cut(title_of(e.q), 10.5, WIDE - 2 * PAD - 84), 10.5, C.GOLD)
    p.lab(WIDE - PAD, 15, e.mission and 'Mission' or e.on and 'Under Way' or 'Can Start', 8.5, e.mission and RED or e.on and BLUE or GREEN, 'r')
    for _, l in ipairs(M.lines) do
        if l[1] == 't' then p.lab(l[2], l[3], l[4], l[5], l[6], l[7])
        elseif l[1] == 'i' then p.icon(l[2], l[3], ICON, l[4])
        else p.fill(l[2], l[3], WIDE - 2 * PAD, 2, p.edge) end
    end
    return V.HEIGHT
end
-- is the mouse on the card?
function M.on(x, y) local g = V.open and V.revealed and V.geo; return g and x and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h or false end
-- how long it stays, where it is, once its !! isn't under the mouse any more: they walk off, so longer when it's them that moved and not the mouse
-- (stay: your setting, in seconds; 0: until you click it, wherever the mouse goes)
local LEFT = 1.2
-- each frame. spot: {id, x, y, z, quests}, the mark under the mouse (nil: none), in the screen's own units; mx, my: the mouse
function M.frame(now, spot, st, who, mx, my, stay)
    local on = M.id and M.on(mx, my)
    if on then spot = nil; M.over = nil; M.last, M.at = now, {mx, my} end      -- (on the card: it stays, and a !! behind it waits)
    if spot and spot.id == M.shut then spot = nil elseif not spot then M.shut = nil end
    if spot and spot.id ~= M.id then
        if M.over ~= spot.id then M.over, M.since = spot.id, now end
        if now - M.since >= 0.12 then
            local ws = windower.get_windower_settings()
            M.id, M.quests, M.last, M.at = spot.id, spot.quests, now, {mx, my}
            if V.open then V.close() end
            if not set.sm and st.win and st.win.sm then set.sm = {} for k, v in pairs(st.win.sm) do set.sm[k] = v end set.sm.most, set.sm.words = 60, 14 end      -- (few pieces: it's small)
            set.theme, set.scale = st.theme or 'classic', U.clamp(tonumber(st.win and st.win.scale) or 1, 0.8, 1.6)
            M.lines, V.HEIGHT = lines_of(spot.quests)
            local k = math.min(set.scale, (ws.ui_y_res - 4) / V.HEIGHT, (ws.ui_x_res - 4) / WIDE)
            -- beside the mark, on the side with room
            set.x = math.max(0, spot.x + spot.z + 8 + WIDE * k <= ws.ui_x_res and spot.x + spot.z + 8 or spot.x - 8 - WIDE * k)
            set.y = U.clamp(spot.y, 0, math.max(0, ws.ui_y_res - V.HEIGHT * k))
            V.show()
        end
    elseif spot then M.last, M.at, M.over = now, {mx, my}, nil
    else
        M.over = nil
        local still = M.at and M.at[1] and mx and math.abs(mx - M.at[1]) < 6 and math.abs(my - M.at[2]) < 6
        if M.id and stay ~= 0 and now - (M.last or 0) > (still and (stay or 4) or LEFT) then M.id = nil; V.close() end
    end
    if M.one and now - M.one.t > TWICE then M.shut, M.one = M.id, nil; M.off() end       -- (only one click: it closes)
    if M.ask then                                            -- no word from Chronicle: it isn't loaded. It's loaded, and asked again once
        if M.here and M.here >= M.ask.t then M.ask = nil
        elseif not M.ask.again and now - M.ask.t > 0.8 then M.ask.again = now; windower.send_command('lua l chronicle')
        elseif M.ask.again and now - M.ask.again > 4 then windower.send_command(M.ask.cmd); M.ask = nil end
    end
    if not V.open then return end
    M.last = M.last or now
    V.waited = (V.posts or 0) > 0 and 0 or (V.waited or 0) + 1
    if V.waited > 30 then V.posts = 0; V.after_draw(now, function() end); V.posts = 0 end
    if V.objs then
        if now - (M.icon_t or 0) > 0.05 then M.icon_t = now; V.extract_next(who) end
        V.align(now)
        if V.dirty and now - (V.drawn_at or 0) >= 0.03 then V.drawn_at = now; V.layout() end
    end
end
function M.drawn(now) if V.open then V.after_draw(now, function() end) end end
function M.open(q)
    if not q then return end
    local area = q.mission and STORIES[q.story] or not q.mission and AREAS[q.log]
    if not area then return end
    if I.snd then I.snd(false) end
    local cmd = ('chronicle open %s %s %d libra'):format(q.mission and 'mission' or 'quest', area, q.n)
    M.ask = {t = os.clock(), cmd = cmd}
    windower.send_command(cmd)
end
function M.heard() M.here = os.clock() end                  -- Chronicle's answer: the last word of what it was asked is who to tell (its own since 2.3.6)
-- where it is, for ontop.lua: other addons take their words away under it (they'd show through the holes for its icons)
function M.where() return V.open and V.geo or nil end
-- one click on it (and no second one): it closes, and the click goes no further. It doesn't come back until the mouse has left that !!
function M.click(t, x, y)
    if t == 1 and M.on(x, y) then
        M.took = true
        if M.one and os.clock() - M.one.t <= TWICE then
            local g, e = V.geo, nil
            local down = (M.one.y - g.y) / g.h * V.HEIGHT           -- which of the quests on it
            for k, top in ipairs(M.tops or {}) do if down >= top then e = M.quests[k] end end
            M.shut, M.one = M.id, nil
            M.open(e and e.q)
            M.off()
        else M.one = {t = os.clock(), y = y} end
        return true
    end
    if t == 2 and M.took then M.took = nil; return true end
    return false
end
-- an item's picture for the settings window's examples: taken from the game's files the first time it's asked for
function M.icon(id) V.extract_next((windower.ffxi.get_player() or {}).name); return V.item_icon(id) end
function M.off() if V.open then V.close() end M.id, M.over, M.one = nil, nil, nil end
function M.destroy() M.off(); V.destroy() end
return M

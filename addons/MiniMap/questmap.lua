--[[ questmap.lua - MiniMap: the game's !! on the map, over NPCs with a quest or mission for you. Green: a quest you can start. Blue: somebody
     with a part in one you're on. Red: somebody with a part in your mission. Hover one for its name, what to bring and what you get.
     Which ones: questmarks.lua, from the quest log the game sends each time you change areas. Nothing is sent. ]]
return function(V, api)
    local set, IMG = api.set, windower.addon_path .. 'img/'
    local f = loadfile(windower.addon_path .. 'questmarks.lua')
    local ok, QM = pcall(f or function() end)
    if not ok or type(QM) ~= 'table' then V.draw_quests = function() end return end
    V.quests = QM
    local RANK = {mission = 1, available = 2, underway = 3}
    local items, keys
    local function named(list, id) local r = list and list[id]; return r and (r.en or r.name) or nil end
    local function things(s, sep)                            -- '852*3+4448*1' in words
        items = items or require('resources').items or {}
        local out = {}
        for one in s:gmatch('[^' .. sep .. ']+') do
            local id, n = one:match('^i?(%d+)%*(%d+)')
            local kind, v = one:match('^(%l)(%d+)$')
            if id then out[#out + 1] = (tonumber(n) > 1 and n .. ' ' or '') .. (named(items, tonumber(id)) or 'an item')
            elseif kind == 'g' then out[#out + 1] = v .. ' gil' elseif kind == 'x' then out[#out + 1] = v .. ' EXP' elseif kind == 'b' then out[#out + 1] = v .. ' bayld'
            elseif kind == 'k' then keys = keys or require('resources').key_items or {}; out[#out + 1] = (named(keys, tonumber(v)) or 'a key item'):gsub('^%l', string.upper):gsub(' %l', string.upper) end
        end
        return table.concat(out, ', ')
    end
    -- Chronicle (by Jintawk), if you have a copy that opens a page when asked ('chronicle open'): looked up once, only read as words
    local opens
    function V.chron_opens()
        if opens == nil then
            local h = io.open(windower.addon_path .. '../chronicle/chronicle.lua', 'r')
            opens = h and (h:read('*a') or ''):find("cmd == 'open'", 1, true) and true or false
            if h then h:close() end
        end
        return opens
    end
    local tips = {}
    local function tip(name, q)                              -- its lines when you point at it
        local key = name .. tostring(set.questclick) .. q[1] .. #q[3] .. tostring(q[3][1] and q[3][1].q.title)
        if tips[key] then return tips[key] end
        local l, more, n, had = {name}, 0, 0, {}
        for _, e in ipairs(q[3]) do
            if not had[e.q.title] then n = n + 1 end
            if had[e.q.title] then                          -- (another part of the same one)
            elseif n > 3 then more = more + 1; had[e.q.title] = true else
                had[e.q.title] = true
                l[#l + 1] = (e.mission and 'Mission: ' or e.on and 'On: ' or 'Quest: ') .. e.q.title:gsub('^[_+]+', '') .. (not e.on and e.q.fame > 1 and ' (Fame ' .. e.q.fame .. ')' or '')
                local bring, get = things(e.q.need:gsub('%d+%*%d+!', ''), ';/+'), things(e.q.reward, ';')
                if bring ~= '' then l[#l + 1] = '  Bring: ' .. bring end
                if get ~= '' then l[#l + 1] = '  Reward: ' .. get end
            end
        end
        if more > 0 then l[#l + 1] = 'And ' .. more .. ' more' end
        if set.questclick and V.chron_opens() then l[#l + 1] = 'Click: Open In Chronicle' end
        tips[key] = table.concat(l, '\n')
        return tips[key]
    end
    -- who here has one, and where they stand: looked up once a second
    local list, t_list = {}, -1e9
    local function gather(now)
        t_list = now
        list = {}
        local me = windower.ffxi.get_player()
        if api.demo() then
            for i, s in ipairs({'available', 'underway', 'mission'}) do
                local m = api.me()
                if m then list[i] = {name = ({'Demo Baker', 'Demo Guard', 'Demo Captain'})[i], x = m.x + (i - 2) * 45, y = m.y + 30, h = m.z, q = {s, {}, {{q = {title = ({'A Loaf For Two', 'The Lost Helm', 'The Long Road'})[i], fame = 0, need = i == 1 and '4448*2' or '', reward = i < 3 and 'g500' or ''}, on = i > 1, mission = i == 3}}}} end
            end
            return
        end
        if not me or not me.name then return end
        if QM.name ~= me.name then QM.name = me.name; QM.start(me.name) end
        QM.tick(now)
        local here = QM.here(V.zone, me.main_job_level or 0, not set.missions)
        if not next(here) then return end
        local near = {}
        for _, a in ipairs(api.around()) do if a.name and here[a.name] then near[a.name] = near[a.name] or a end end
        local had = {}
        for _, p in ipairs(QM.places(V.zone)) do
            local q = here[p.name]
            if q then
                local a = near[p.name]                       -- in sight: where it really is (some walk about)
                if a then p = {name = p.name, x = a.x, y = a.y, h = a.z or p.h} end
                if not (a and had[p.name]) then list[#list + 1] = {name = p.name, x = p.x, y = p.y, h = p.h, q = q} end
                had[p.name] = true
            end
        end
        for name, a in pairs(near) do if not had[name] then list[#list + 1] = {name = name, x = a.x, y = a.y, h = a.z, q = here[name]} end end
        for _, e in ipairs(list) do e.rec = e.h and api.rec_at(V.zone, e.x, e.y, e.h) or nil end
        table.sort(list, function(a, b) return RANK[a.q[1]] > RANK[b.q[1]] end)      -- (red last, so it's on top)
    end
    local marks = {}                                         -- where each !! is on the screen, as last drawn
    function V.draw_quests(pic, hit, k, now)
        marks = {}
        if not (set.quests or set.missions) or not V.rec then return end
        if now - t_list > 1 or t_list > now then gather(now) end
        local many = #(api.TABLE[V.zone] or {}) > 1
        local s = math.floor((api.big() and 24 or 20) * k * (set.questsize or 100) / 100 + 0.5)
        for i, e in ipairs(list) do
            local kind = e.q[1]
            if (kind == 'mission' and set.missions or kind ~= 'mission' and set.quests and (kind == 'available' or not set.queststart))
                and (not many or not e.rec or e.rec == V.rec) then
                local x, y, on = api.screen(api.to_px(V.rec, e.x, e.y))
                if on then
                    V.who = 'qst' .. e.name .. i
                    pic('crown', IMG .. 'q_' .. kind .. '.png', x, y - s * 0.55, s)
                    hit(x, y - s * 0.55, tip(e.name, e.q))
                    marks[#marks + 1] = {x = x, y = y - s * 0.55, r = s * 0.6, e = e}
                end
            end
        end
        V.who = nil
    end
    function V.quest_reset() t_list = -1e9 end
    ---------------------------------------------------------------- a click on one: its page in Chronicle (Jintawk's addon)
    -- By the quest log's own number, which Chronicle uses too. Only from the window you clicked in.
    local AREAS = {[0] = 'sandoria', 'bastok', 'windurst', 'jeuno', 'other', 'outlands', 'toau', 'wotg', 'abyssea', 'adoulin', 'coalition'}
    local STORIES = {[0] = 'sandoria', 'bastok', 'windurst', 'zilart', 'toau', 'wotg', 'cop', [9] = 'acp', [10] = 'mkd', [11] = 'asa', [12] = 'adoulin', [13] = 'rov'}
    local COLOUR = {available = {140, 235, 140}, underway = {140, 190, 255}, mission = {255, 130, 120}}
    local ask                                                -- Chronicle was asked for a page: when, and what
    local function sound() pcall(windower.play_sound, windower.addon_path .. 'sounds/click.wav') end
    local function open(q)
        sound()
        if api.demo() then api.chat('Not in demo mode.'); return end
        local area = q.mission and STORIES[q.story] or not q.mission and AREAS[q.log]
        if not area then return end
        local cmd = ('chronicle open %s %s %d mmp'):format(q.mission and 'mission' or 'quest', area, q.n)
        ask = {t = os.clock(), cmd = cmd}
        windower.send_command(cmd)
    end
    function V.chron_heard() ask = nil end
    windower.register_event('prerender', function()          -- no word from it: it isn't loaded. It's loaded, and asked once more
        if not ask then return end
        local now = os.clock()
        if not ask.again and now - ask.t > 0.8 then ask.again = now; windower.send_command('lua l chronicle')
        elseif ask.again and now - ask.again > 4 then windower.send_command(ask.cmd); ask = nil end
    end)
    local function each(e)                                   -- its quests and missions, each once
        local l, had = {}, {}
        for _, p in ipairs(e.q[3]) do
            local key = tostring(p.q.log) .. ':' .. tostring(p.q.n) .. p.q.title
            if not had[key] then had[key] = true; l[#l + 1] = {q = p.q, title = p.q.title:gsub('^[_+]+', ''), kind = p.mission and 'mission' or p.on and 'underway' or 'available'} end
        end
        return l
    end
    function V.quest_at(x, y)
        local best, bd
        for _, m in ipairs(marks) do
            local d = (m.x - x) ^ 2 + (m.y - y) ^ 2
            if d <= m.r * m.r and (not bd or d <= bd) then best, bd = m.e, d end
        end
        return best
    end
    function V.quest_click(x, y) return set.questclick and V.chron_opens() and V.quest_at(x, y) or nil end
    function V.quest_mouse(t, x, y)
        local p = V.quest_down
        if (x - p.x) ^ 2 + (y - p.y) ^ 2 > 36 then V.quest_down = nil; return end       -- dragged off it: not a click
        if t ~= 2 then return end
        V.quest_down = nil
        local l = each(p.e)
        if #l == 1 then open(l[1].q); return end
        local items = {{p.e.name, nil, nil, nil, {255, 215, 110}, head = true}}         -- more than one: which?
        for i = 1, math.min(#l, 12) do
            local o = l[i]
            items[#items + 1] = {o.title, function() open(o.q) end, nil, IMG .. 'q_' .. o.kind .. '.png', COLOUR[o.kind]}
        end
        if #l > 1 then sound(); V.menu_show(items, x, y) end
    end
    if V.menu_more then table.insert(V.menu_more, 1, function(items)                    -- a right-click on one
        local xy = V.menu_xy
        local e = xy and V.quest_at(xy[1], xy[2])
        if not e then return end
        local n = 0                                          -- at the top, above everything else
        local function add(it) n = n + 1; table.insert(items, n, it) end
        for i, o in ipairs(V.chron_opens() and each(e) or {}) do if i <= 3 then add({'Open ' .. o.title:sub(1, 30) .. ' In Chronicle', function() open(o.q) end}) end end
        add({'Route To ' .. e.name, function() if V.route_to then V.route_to(e.x, e.y, e.h, e.name) end end})
        if V.chron_opens() and not set.shortmenu then add({set.questclick and 'Stop Opening !! With A Click' or 'Open !! With A Click', function()
            set.questclick = not set.questclick; api.save()
            pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set.questclick and 'click.wav' or 'remove.wav'))
            api.chat(set.questclick and 'A click on a !! opens it in Chronicle.' or 'A click on a !! does nothing now; the right-click menu still opens it.')
        end}) end
    end) end
    windower.register_event('incoming chunk', function(id, d) if id == 0x056 then QM.packet(d); t_list = -1e9 end end)
end

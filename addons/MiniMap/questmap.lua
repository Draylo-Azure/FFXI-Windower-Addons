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
    local tips = {}
    local function tip(name, q)                              -- its lines when you point at it
        local key = name .. q[1] .. #q[3] .. tostring(q[3][1] and q[3][1].q.title)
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
    function V.draw_quests(pic, hit, k, now)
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
                end
            end
        end
        V.who = nil
    end
    function V.quest_reset() t_list = -1e9 end
    windower.register_event('incoming chunk', function(id, d) if id == 0x056 then QM.packet(d); t_list = -1e9 end end)
end

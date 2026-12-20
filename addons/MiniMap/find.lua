-- find.lua - finding a monster by name, and where each one was last seen. Part of MiniMap.
-- Nothing here asks the game's server for anything: the names come from the game's own files, the usual spots from spawns.lua, and the
-- sightings are what your own window was already showing.
return function(V, q)
local floor, sqrt, max, abs, pi = math.floor, math.sqrt, math.max, math.abs, math.pi
local IMG = windower.addon_path .. 'img/'
local DIR = windower.addon_path .. 'data/seen/'
local S = {}                                       -- zone -> index -> {i, name, x, y, z, hp, t (os.time), nm, died, by, gone}
local changed, saved_at, loaded = false, 0, nil
V.live = {}                                        -- what's in sight right now: index -> true

function V.sightings(zone) if not zone then return {} end S[zone] = S[zone] or {}; return S[zone] end
function V.ago(t)
    local s = max(0, os.time() - t)
    if s < 20 then return 'just now' elseif s < 90 then return s .. ' seconds ago' elseif s < 5400 then return floor(s / 60 + 0.5) .. ' min ago' elseif s < 129600 then return floor(s / 3600 + 0.5) .. ' h ago' end
    return floor(s / 86400 + 0.5) .. ' days ago'
end
local kinds = {}
local function is_nm(zone, name)
    local z = q.MONSTERS[zone]
    if not z then return false end
    local k = zone .. name
    if kinds[k] == nil then kinds[k] = z.n:find('|' .. name:lower():gsub('[^%l%d]', '') .. '|', 1, true) and true or false end
    return kinds[k]
end
V.is_nm = is_nm

-- the game's own list of who's who in a zone: 32 bytes each, a name and an ID (the end of the ID is its number in the zone)
local lists = {}
function V.zone_names(zone)
    if lists.zone == zone then return lists.at end
    lists = {zone = zone, at = {}}
    local p = q.DAT.path(zone < 256 and 6720 + zone or 86235 + zone)
    local f = p and io.open(windower.ffxi_path .. p, 'rb')
    local d = f and f:read('*a') or ''
    if f then f:close() end
    for a = 33, #d - 31, 32 do
        local b1, b2, b3, b4 = d:byte(a + 28, a + 31)
        local id = b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
        local name = d:sub(a, a + 27):gsub('%z.*', '')
        if name ~= '' and floor(id / 4096) % 4096 == zone then lists.at[id % 4096] = name end
    end
    return lists.at
end

---------------------------------------------------------------- last seen
local function keep(zone, i, e)
    local z = V.sightings(zone)
    local o = z[i]
    if o and o.name == e.name and o.died and e.hp == 0 then return end
    e.i, e.nm = i, is_nm(zone, e.name)
    if e.hp == 0 then e.died = e.t; if e.nm then saved_at = -99 end end
    z[i] = e
    if e.nm then changed = true end
end
V.keep = keep
function V.see_all(arr, me, zone)
    local z, t, live = V.sightings(zone), os.time(), {}
    for _, m in pairs(arr) do
        local i = m.index
        if i and i < 1024 and m.is_npc and m.valid_target ~= false and (m.name or '') ~= '' and (m.x - me.x) ^ 2 + (m.y - me.y) ^ 2 < 4900 then
            if m.spawn_type ~= 16 then live[i] = true
            elseif (m.hpp or 0) > 0 then
                live[i] = true
                local o = z[i]
                if o and o.name == m.name and not o.died then o.x, o.y, o.z, o.hp, o.t, o.by, o.gone = m.x, m.y, m.z, m.hpp, t, nil, nil; if o.nm then changed = true end
                else keep(zone, i, {name = m.name, x = m.x, y = m.y, z = m.z, hp = m.hpp, t = t}) end
                if z[i].nm then z[i].look = q.PICS.look(m.name, m.models) or z[i].look end      -- (the model it really has)
            elseif z[i] and z[i].name == m.name and not z[i].died and t - z[i].t < 10 then       -- it was up a moment ago
                keep(zone, i, {name = m.name, x = m.x, y = m.y, z = m.z, hp = 0, t = t, look = z[i].look})
            end
        end
    end
    for i, o in pairs(z) do                        -- you're back where it was, and it isn't
        if not live[i] and not o.died and not o.gone and not o.by and t - o.t > 3 and (o.x - me.x) ^ 2 + (o.y - me.y) ^ 2 < 900 then o.gone = true end
    end
    V.live = live
end
-- NMs are remembered between sessions, for each character by itself
function V.seen_save(now)
    if not changed or not loaded or now - saved_at < 30 then return end
    changed, saved_at = false, now
    if not windower.dir_exists(windower.addon_path .. 'data') then windower.create_dir(windower.addon_path .. 'data') end
    if not windower.dir_exists(DIR) then windower.create_dir(DIR) end
    local f = io.open(DIR .. loaded .. '.txt', 'w')
    if not f then return end
    for zone, z in pairs(S) do
        for i, e in pairs(z) do
            if e.nm and os.time() - e.t < 604800 then f:write(('%d|%d|%s|%.1f|%.1f|%.1f|%d|%d|%d|%s\n'):format(zone, i, e.name, e.x, e.y, e.z, e.hp or 0, e.t, e.died or 0, e.look or '')) end
        end
    end
    f:close()
end
function V.seen_load(who)
    if loaded == who then return end
    loaded = who; S = {}; changed = false
    local f = io.open(DIR .. who .. '.txt', 'r')
    if not f then return end
    for l in f:lines() do
        local zone, i, name, x, y, z, hp, t, died, look = l:match('^(%d+)|(%d+)|([^|]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|(%d+)|(%d+)|(%d+)|?([%w_]*)')
        t = tonumber(t)
        if t and os.time() - t < 604800 then
            died = tonumber(died)
            V.sightings(tonumber(zone))[tonumber(i)] = {i = tonumber(i), name = name, x = tonumber(x), y = tonumber(y), z = tonumber(z), hp = tonumber(hp), t = t, died = died > 0 and died or nil, nm = true, look = look ~= '' and look or nil}
        end
    end
    f:close()
end

-- which of the zone's maps a spot is on; asking the game takes a moment, so only so many at a time
local budget = 0
local function on_map(e)
    local rs = q.TABLE[V.zone] or {}
    if #rs < 2 then return true end
    local key = floor(e.x / 3) .. ',' .. floor(e.y / 3) .. ',' .. floor(e.z / 3)
    if e.key ~= key then
        if budget <= 0 then return false end
        budget = budget - 1
        e.key, e.rec = key, false
        for _, d in ipairs({{0, 0}, {4, 0}, {-4, 0}, {0, 4}, {0, -4}}) do
            local r = q.rec_at(V.zone, e.x + d[1], e.y + d[2], e.z)
            if r then e.rec = r; break end
        end
    end
    return e.rec == V.rec, e.rec and true or false
end
function V.grid(x, y)                              -- "H-8", on the map that's up
    if not V.rec then return '' end
    local ux, uy = q.to_px(V.rec, x, y)
    local gx, gy = floor((ux - 16) / 32), floor((uy - 16) / 32) + 1
    return gx >= 0 and gx < 16 and gy >= 1 and gy < 16 and ('%s-%d'):format(string.char(65 + gx), gy) or ''
end

---------------------------------------------------------------- find by name
local function plain(s) return (s:lower():gsub('[^%l%d]', '')) end
-- where one is, as far as anyone knows: in sight, where it was seen, or its usual spot
local function whereabouts(f)
    if V.live[f.i] then
        local m = windower.ffxi.get_mob_by_index(f.i)
        if m and (m.hpp or 0) > 0 then f.at = f.at or {}; f.at.x, f.at.y, f.at.z = m.x, m.y, m.z; return f.at, 'here' end
    end
    local s = V.sightings(V.zone)[f.i]
    if s and s.name == f.name and not s.gone then return s, s.died and 'died' or 'seen' end
    if f.spot then return f.spot, 'spot' end
end
function V.find(words)
    words = plain(words or '')
    if words == '' then
        if V.found then q.chat('No longer looking for ' .. V.found.title .. '.'); V.found = nil else q.chat('//mmp find <name>   shows where it is, was last seen, or usually is. Part of a name will do.') end
        return
    end
    if not V.zone then return end
    local all = {}
    for i, n in pairs(V.zone_names(V.zone)) do all[i] = n end
    for i, n in pairs(V.spawn_names()) do all[i] = all[i] or n end
    for i in pairs(V.live) do local m = windower.ffxi.get_mob_by_index(i); if m and (m.name or '') ~= '' then all[i] = m.name end end
    local exact, part = {}, {}
    for i, n in pairs(all) do
        local p = plain(n)
        if p == words then exact[#exact + 1] = {i = i, name = n} elseif p:find(words, 1, true) then part[#part + 1] = {i = i, name = n} end
    end
    local list = #exact > 0 and exact or part
    if #list == 0 then q.chat('Nothing called that in this zone.'); V.found = nil; return end
    table.sort(list, function(a, b) return a.i < b.i end)
    local names, n_names, title = {}, 0, nil
    local here, seen, spot, lost, other = 0, 0, 0, 0, 0
    budget = 400
    for _, f in ipairs(list) do
        if not names[f.name] then names[f.name] = true; n_names = n_names + 1; title = title and title .. ', ' .. f.name or f.name end
        local _, home = V.spawn_of(f.i, f.name)
        if home and home.z then f.spot = {x = home.x, y = home.y, z = home.z} end
        local e, how = whereabouts(f)
        if how == 'here' then here = here + 1 elseif how == 'spot' then spot = spot + 1 elseif how then seen = seen + 1 else lost = lost + 1 end
        if e then local yes, known = on_map(e); if not yes and known then other = other + 1 end end
    end
    if n_names > 4 then title = n_names .. ' kinds' end
    V.found = {title = title, list = list, zone = V.zone}
    local t = {}
    if here > 0 then t[#t + 1] = here .. ' in sight' end
    if seen > 0 then t[#t + 1] = seen .. ' seen earlier' end
    if spot > 0 then t[#t + 1] = spot .. ' by usual spot' end
    if lost > 0 then t[#t + 1] = lost .. ' with no known spot' end
    q.chat(('%s: %d. %s.%s'):format(title, #list, table.concat(t, ', '), other > 0 and (' %d on other maps of this zone.'):format(other) or ''))
    if #list <= 3 then
        for _, f in ipairs(list) do
            local e, how = whereabouts(f)
            if e then q.chat(('  %s (%03X): %s%s'):format(f.name, f.i, how == 'here' and 'in sight' or how == 'died' and 'died ' .. V.ago(e.died) or how == 'seen' and 'seen ' .. V.ago(e.t) or 'usual spot', on_map(e) and ', ' .. V.grid(e.x, e.y) or '')) end
        end
    end
end
function V.find_one(i, name)                       -- just this one
    local _, home = V.spawn_of(i, name)
    V.found = {title = name, zone = V.zone, list = {{i = i, name = name, spot = home and home.z and {x = home.x, y = home.y, z = home.z} or nil}}}
end
function V.list_nms()
    local t = {}
    for _, e in pairs(V.zone and V.sightings(V.zone) or {}) do if e.nm then t[#t + 1] = e end end
    table.sort(t, function(a, b) return a.t > b.t end)
    if #t == 0 then q.chat('No NMs seen in this zone yet.'); return end
    for i = 1, math.min(12, #t) do
        local e = t[i]
        q.chat(('%s (%03X): %s%s%s'):format(e.name, e.i, V.live[e.i] and 'in sight' or e.died and 'died ' .. V.ago(e.died) or 'seen ' .. V.ago(e.t), on_map(e) and ', ' .. V.grid(e.x, e.y) or '', e.by and ' (' .. e.by .. ')' or ''))
    end
end

---------------------------------------------------------------- on the map
V.drawers = {}                                     -- more of these, from other files
local function words_of(e, how)
    return how == 'died' and 'died ' .. V.ago(e.died) or how == 'seen' and 'seen ' .. V.ago(e.t) .. (e.by and ' by ' .. e.by or '') or 'usual spot'
end
function V.draw_seen(now, k, pic, hit, still, me)
    budget = 6
    local geo, z = q.geo(), V.sightings(V.zone)
    if q.demo() then
        z = {[401] = {i = 401, name = 'Fungus Beetle', x = 215, y = -128, z = -20, nm = true, t = os.time() - 250}, [402] = {i = 402, name = 'Bigmouth Billy', x = 290, y = -178, z = -20, nm = true, t = os.time() - 720, died = os.time() - 720}}
    end
    local function id(i) return ('%d (%03X)  '):format(16777216 + V.zone * 4096 + i, i) end
    local drawn = {}
    -- one that isn't in sight: an NM as itself, standing (or lying, where it died) under a silver crown; anything else as a faint picture
    local function ghost(e, how, a)
        local x, y, on = q.screen(q.to_px(V.rec, e.x, e.y))
        if not on then return end
        V.who = 'f' .. e.i
        drawn[e.i] = true
        local nm = e.nm or is_nm(V.zone, e.name)
        local look = nm and e.look or q.PICS.look(e.name)
        local size = floor(V.want({cat = nm and 'nm' or 'mob', look = look}) * (nm and 0.85 * (V.tight or 1) or 0.8) + 0.5)
        local body = look and nm and (how == 'died' and q.PICS.fallen(look) or q.PICS.thing(look, 2)) or nil
        if look and still('g' .. e.i, look, x, y, size, nm and 255 or a or 130, now, body) then
            if nm then V.crown(look, how == 'died' and q.PICS.fallen(look) and 'd2' or 'i2', x, y, size, true) end
        elseif nm then pic('crown', IMG .. 'm_crown2.png', x, y, 18 * k)
        else pic('poi', IMG .. 'ring.png', x, y, 13 * k, {255, 225, 120}, a or 160) end
        hit(x, y, e.name .. '\n' .. id(e.i) .. words_of(e, how), e.i, e.name)
        return true
    end
    V.ghost = ghost
    local found = V.found and V.found.zone == V.zone and V.found or nil
    if q.set.seen then
        for i, e in pairs(z) do
            if e.nm and not V.live[i] and not e.gone and os.time() - e.t < (e.died and 259200 or 86400) and on_map(e) then ghost(e, e.died and 'died' or 'seen') end
        end
    end
    for _, f in ipairs(V.drawers) do f(now, k, pic, hit, drawn, on_map, ghost) end
    if found then
        local best, bd, shown = nil, 1e9, false
        for _, f in ipairs(found.list) do
            local e, how = whereabouts(f)
            if e and on_map(e) then
                local x, y, on = q.screen(q.to_px(V.rec, e.x, e.y))
                if on then
                    shown = true
                    V.who = 'F' .. f.i
                    if (how == 'died' or how == 'seen') and not drawn[f.i] then ghost(e, how, 170); V.who = 'F' .. f.i end
                    pic('ring', IMG .. 'hi.png', x, y, (how == 'spot' and 22 or 32 + 4 * math.sin(now * 5)) * k, how == 'spot' and {40, 150, 255} or {60, 255, 130}, 245)
                    if how == 'spot' and is_nm(V.zone, f.name) then ghost({i = f.i, name = f.name, x = e.x, y = e.y, nm = true, look = (z[f.i] or {}).look}, 'spot')
                    elseif how == 'spot' then pic('poi', IMG .. 'dot.png', x, y, 8 * k, {40, 150, 255}); hit(x, y, f.name .. '\n' .. id(f.i) .. 'usual spot', f.i, f.name) end
                elseif me then
                    local d = (e.x - me.x) ^ 2 + (e.y - me.y) ^ 2 + (how == 'spot' and 1e6 or 0)
                    if d < bd then best, bd = {x = x, y = y, e = e, f = f, how = how}, d end
                end
            end
        end
        if best and not shown and not V.manual and not V.floor then        -- none on this view: which way the nearest is
            V.who = 'Fe'
            local cx, cy, r = geo.mx + geo.ms / 2, geo.my + geo.ms / 2, geo.ms / 2 - 12 * k
            local dx, dy = best.x - cx, best.y - cy
            local p = r / max(abs(dx), abs(dy), 0.01)
            if q.shape() ~= 'square' then for _ = 1, 40 do if q.on_shape(cx + dx * p, cy + dy * p, 12 * k) then break end p = p * 0.97 end end
            local ex, ey, c = cx + dx * p, cy + dy * p, {120, 255, 170}
            pic('edge', IMG .. ('arr_%02d.png'):format(floor(math.atan2(dy, dx) / (2 * pi) * 36 + 0.5) % 36), ex, ey, 34 * k, c)
            local look = q.PICS.look(best.f.name)
            local s = look and q.PICS.still(look, 20)
            pic('edge', s or IMG .. 'dot.png', ex, ey, s and 20 or 12 * k, not s and c or nil)
            hit(ex, ey, best.f.name .. '\n' .. id(best.f.i) .. ('%.0fy that way, '):format(sqrt((best.e.x - me.x) ^ 2 + (best.e.y - me.y) ^ 2)) .. (best.how == 'here' and 'in sight' or words_of(best.e, best.how)), best.f.i, best.f.name)
        end
    end
    V.who = nil
end

---------------------------------------------------------------- in the right-click menu
V.menu_more = {function(items, best, list, reopen)
    if V.found then items[#items + 1] = {'Stop Finding ' .. V.found.title:sub(1, 28), function() V.find('') end} end
    local open = list == 'find'
    items[#items + 1] = {(open and 'v ' or '> ') .. 'Find a Monster', function() V.find_page = 1; reopen(not open and 'find' or false) end}
    if not open then return end
    local nms, rest, had = {}, {}, {}
    local game = V.zone_names(V.zone)              -- (spelled the game's way)
    for i, n in pairs(V.spawn_names()) do
        n = game[i] or n
        if not had[n] then had[n] = true; local t = is_nm(V.zone, n) and nms or rest; t[#t + 1] = n end
    end
    table.sort(nms); table.sort(rest)
    local n_nm = #nms
    for _, n in ipairs(rest) do nms[#nms + 1] = n end
    local per = 14
    local pages = max(1, math.ceil(#nms / per))
    V.find_page = ((V.find_page or 1) - 1) % pages + 1
    for i = (V.find_page - 1) * per + 1, math.min(#nms, V.find_page * per) do
        items[#items + 1] = {'    ' .. nms[i] .. (i <= n_nm and '  (NM)' or ''), function() V.find(nms[i]) end}
    end
    if #nms == 0 then items[#items + 1] = {'    (no list for this zone)', function() end} end
    if pages > 1 then items[#items + 1] = {('    More...  (%d of %d)'):format(V.find_page, pages), function() V.find_page = V.find_page + 1; reopen('find') end} end
end}
end

-- ownmap.lua - a map for zones the game has none for (Mog Garden): drawn from the ground that's been walked on.
-- Every window notes where its character walks and where things stand (data/ground_<zone>_<name>.txt, one file per character),
-- and draws the ground from all of them into a picture the map shows like any other (data/own/<zone>_<name>_<n>.dat).
-- It starts with a walk once round the whole garden, and fills in as you go about it.
local floor, max, min, char, concat = math.floor, math.max, math.min, string.char, table.concat

local ZONES = {
    [280] = {scale = 20, ox = -248, oy = -236, seed = {-11,10.8, -10.2,9.8, -9,9.2, -6.9,7.5, -4.1,3.9, -5.2,3, -5.9,1.8, -6.8,0.8, -7.9,0.1, -9.3,-0.3, -10.6,-0.6, -11.8,-0.7, -11,0.4, -10,1.4, -8.9,2.3, -8.6,3.7, -8.2,5, -7.6,6.3, -6.9,7.5, -6.1,8.6, -5.2,9.3, -4.9,8.3, -3.6,6.6, -3.6,5, -3,4.1, -2.1,3, -1.1,1.7, -2.1,3.5, -2.5,4.9, -2.1,6.2, -2.1,7.5, 0.2,8.1, 1.2,8.4, 2.2,9.4, 3.5,10.5, 2.4,9.6, 5.3,12.2, 6.3,13.4, 6.8,14.4, 7.8,15.3, 8.6,16.4, 9.6,14.8, 9.8,13.4, 9.5,12.2, 9.4,10.8, 9.1,9.5, 8.2,8.4, 7,7.7, 5.7,7.1, 4.9,6.1, 4.2,4.8, 4.3,3.5, 4.5,1.9, 3.5,0.8, 3.5,-0.6, 4.3,-1.2, 1.8,-1, 0.8,-1.3, -0.3,-2.8, -1.4,-2, -2.2,-0.6, -2.9,0.3, -3.7,1.4, -5.1,2.2, -3.8,1.8, -2.8,1.3}},       -- Mog Garden: 4 pixels a yalm
}
local N = 1024                                        -- pixels across (the map is 512 units: 2 pixels a unit)
local Q = N / 512
local DIR = windower.addon_path .. 'data/'
local BLOB, LEVEL = 8, 0.6                            -- yalms each spot reaches; how much ground makes it ground

return function(V, q)
    local O = {cells = {}, fresh = 0, n = 0, pending = {}}
    V.own = O
    local function le32(n) return char(n % 256, floor(n / 256) % 256, floor(n / 65536) % 256, floor(n / 16777216) % 256) end
    local function le16(n) return char(n % 256, floor(n / 256) % 256) end
    local function key(x, y) return floor(x + 0.5) .. ' ' .. floor(y + 0.5) end

    -- the colours: 0 nothing (the map's torn-edge colour shows), 1-31 the soft edge, 32-47 the ground
    local PAL = {}
    do
        local dark, light = {92, 66, 38}, {232, 206, 150}
        for i = 0, 255 do
            local r, g, b, a = 0, 0, 0, 0
            if i >= 1 and i <= 31 then
                local t = i / 31
                local u = max(0, (t - 0.45) / 0.55)
                r, g, b = dark[1] + (light[1] - dark[1]) * u, dark[2] + (light[2] - dark[2]) * u, dark[3] + (light[3] - dark[3]) * u
                a = min(128, t * 2.2 * 128)
            elseif i >= 32 and i <= 47 then
                local k = (i - 39.5) * 1.6
                r, g, b, a = light[1] + k, light[2] + k, light[3] + k * 0.8, 128
            end
            PAL[#PAL + 1] = char(floor(b), floor(g), floor(r), floor(a))
        end
        PAL = concat(PAL)
    end
    local SX, SY = {}, {}                             -- a gentle wash of light and shade over the ground
    for i = 0, N - 1 do SX[i] = 2.2 * math.sin(i / 37) + 1.3 * math.sin(i / 11.3); SY[i] = 2.2 * math.sin(i / 29 + 1) + 1.3 * math.sin(i / 13.7) end
    local CH = {}
    for i = 0, 255 do CH[i] = char(i) end
    local function add(x, y, k)                       -- true if it's new
        local c = key(x, y)
        local was = O.cells[c]
        if was == 'w' or was == k then return false end
        O.cells[c] = k
        return true
    end
    local function file_of(z) return DIR .. 'ground_' .. z .. '_' .. (q.who() or 'x') .. '.txt' end
    local function load(z)
        O.cells, O.zone, O.fresh, O.pending = {}, z, 0, {}
        local Z = ZONES[z]
        for i = 1, #Z.seed, 2 do add(Z.seed[i], Z.seed[i + 1], 'w') end
        local names = windower.get_dir and windower.get_dir(windower.addon_path .. 'data') or {}
        for _, n in ipairs(names) do
            if n:match('^ground_' .. z .. '_.+%.txt$') then
                local f = io.open(DIR .. n, 'r')
                for l in (f and f:read('*a') or ''):gmatch('[^\n]+') do
                    local x, y, k = l:match('^(-?%d+) (-?%d+) (%a)$')
                    if x then add(tonumber(x), tonumber(y), k) end
                end
                if f then f:close() end
            end
        end
    end
    local function save()
        if #O.pending == 0 or not q.who() then return end
        if not windower.dir_exists(windower.addon_path .. 'data') then windower.create_dir(windower.addon_path .. 'data') end
        local f = io.open(file_of(O.zone), 'a')
        if f then f:write(concat(O.pending, '\n') .. '\n'); f:close() end
        O.pending = {}
    end
    local function note(x, y, k)
        if not x or not y or (x == 0 and y == 0) then return end
        if add(x, y, k) then
            O.fresh = O.fresh + 1
            O.pending[#O.pending + 1] = floor(x + 0.5) .. ' ' .. floor(y + 0.5) .. ' ' .. k
        end
    end

    -- drawing the picture, a little each frame
    local function draw(z)
        local Z = ZONES[z]
        local s = Z.scale / 5                         -- map units a yalm
        local G = floor(512 / s)                      -- the ground worked out a yalm at a time, then smoothed up to pixels
        local u0, v0 = -Z.ox / s, -Z.oy / s
        local F = {}
        for i = 0, G * G - 1 do F[i] = 0 end
        local R = BLOB
        local done = 0
        for c, k in pairs(O.cells) do                 -- every spot adds a soft round hill: close ones run together
            local x, y = c:match('^(-?%d+) (-?%d+)$')
            local cu, cv = floor(tonumber(x) + u0 + 0.5), floor(-tonumber(y) + v0 + 0.5)
            local w = k == 'w' and 1 or 0.7
            for dv = -R, R do
                local gv = cv + dv
                if gv >= 0 and gv < G then
                    for du = -R, R do
                        local gu = cu + du
                        local d2 = (du * du + dv * dv) / (R * R)
                        if d2 < 1 and gu >= 0 and gu < G then local i = gv * G + gu; local t = 1 - d2; F[i] = F[i] + w * t * t end
                    end
                end
            end
            done = done + 1
            if done % 40 == 0 then coroutine.yield() end
        end
        local LO = LEVEL - 0.15
        local rows = {}
        for y = N - 1, 0, -1 do                       -- the bottom row first
            local row = {}
            local fv = (y + 0.5) / (s * Q) - 0.5
            local v = floor(fv); local bv = fv - v
            if v < 0 then v, bv = 0, 0 elseif v >= G - 1 then v, bv = G - 2, 1 end
            local r1, r2 = v * G, (v + 1) * G
            local sy = SY[y]
            for x = 0, N - 1 do
                local fu = (x + 0.5) / (s * Q) - 0.5
                local u = floor(fu); local bu = fu - u
                if u < 0 then u, bu = 0, 0 elseif u >= G - 1 then u, bu = G - 2, 1 end
                local a = F[r1 + u] * (1 - bu) + F[r1 + u + 1] * bu
                local b = F[r2 + u] * (1 - bu) + F[r2 + u + 1] * bu
                local f = a + (b - a) * bv
                if f <= LO then row[x + 1] = '\0'
                elseif f >= LEVEL then row[x + 1] = CH[32 + floor(7.5 + SX[x] + sy)]
                else row[x + 1] = CH[1 + floor((f - LO) / 0.15 * 30)] end
            end
            rows[#rows + 1] = concat(row)
            if y % 12 == 0 then coroutine.yield() end
        end
        local pixels = concat(rows)
        local body = 57 + 1024 + #pixels
        local size = floor((16 + body + 15) / 16) * 16
        local head = 'ownm' .. le32(0x20 + size / 16 * 128) .. ('\0'):rep(8)
        local info = '\145' .. ('\0'):rep(20) .. le32(N) .. le32(N) .. '\0\0' .. le16(8) .. ('\0'):rep(57 - 33)
        O.n = O.n + 1
        local name = ('own/%d_%s_%d%02d.dat'):format(z, q.who() or 'x', os.time() % 100000000, O.n % 100)     -- a new name each time: the pieces cut from an old one are never reused
        if not windower.dir_exists(DIR .. 'own') then windower.create_dir(DIR .. 'own') end
        local f = io.open(DIR .. name, 'wb')
        if not f then return nil end
        f:write(head, info, PAL, pixels, ('\0'):rep(size - 16 - body)); f:close()
        return name
    end

    local function swap(z, name)                      -- show the new picture, and clear away the old ones
        local rs = q.TABLE[z]
        local r = rs and rs[1]
        if not r then
            local Z = ZONES[z]
            r = {0, name, Z.scale, Z.ox, Z.oy}
            q.TABLE[z] = {r}
        else r[2] = name end
        if V.rec == r then q.set_rec(nil); q.set_rec(r) end
        local names = windower.get_dir and windower.get_dir(DIR .. 'own') or {}
        for _, n in ipairs(names) do
            if n:match('^' .. z .. '_' .. (q.who() or 'x') .. '_%d+%.dat$') and 'own/' .. n ~= name then os.remove(DIR .. 'own/' .. n) end
        end
    end

    function O.has(z) return ZONES[z] ~= nil end
    function O.tick(now, z)
        if not ZONES[z] or q.demo() or not q.who() then
            if O.zone and O.zone ~= z then save(); O.zone, O.job = nil, nil end
            return
        end
        if O.zone ~= z then save(); load(z); O.job, O.drawn = nil, nil end
        if now - (O.t or 0) > 0.4 then                -- where everyone walks
            O.t = now
            local me = q.me()
            if me then note(me.x, me.y, 'w') end
            if now - (O.t2 or 0) > 2 then             -- and where things stand
                O.t2 = now
                for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
                    if m.x and m.name and m.name ~= '' then note(m.x, m.y, (m.spawn_type == 1 or m.spawn_type == 13 or m.spawn_type == 14) and 'w' or 't') end
                end
            end
        end
        if now - (O.ts or 0) > 10 then O.ts = now; save() end
        if not O.job and (not O.drawn or O.fresh >= 6 and now - O.drawn > 15) then
            O.fresh = 0
            O.job = coroutine.create(function() return draw(z) end)
        end
        if O.job then
            local ok, name = coroutine.resume(O.job)
            if not ok then O.job, O.drawn = nil, now; V.own_error = name; return end
            if coroutine.status(O.job) == 'dead' then
                O.job, O.drawn = nil, now
                if name then swap(z, name) end
            end
        end
    end
    windower.register_event('unload', save)
    windower.register_event('logout', save)
end

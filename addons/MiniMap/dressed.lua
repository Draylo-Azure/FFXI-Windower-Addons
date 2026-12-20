--[[ dressed.lua - MiniMap: pictures it has none of, drawn from the game's own model files when they're needed (libs/_MiniLook.dll).
     For a pet or trust that DressUpPlus shows as a monster, and for the few big ones whose ready-made picture was wrong. A look drawn
     here is called 'x' and the monster's number: 'x1307'. Nothing of the running game is touched, and nothing of DressUpPlus's is written. ]]
local D = {dll = nil, EVERY = 0.04, SIZE = 96}
local DIR = windower.addon_path .. 'data/mobs/'
local can, info, sets, done = {}, {}, {}, {}

function D.open()
    if D.dll == nil then
        package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
        local notes, root = {}, ((windower.ffxi_path or ''):gsub('[/\\]+$', ''))
        D.dll = false
        for _, v in ipairs({8, 7, 6, 5, 4, 3, 2, 1}) do  -- the newest that loads and opens the game's files (8: sat high up on the ones you sit on; 7: ridden the way each mount is (astride, standing, sitting), facing forward; 6: the rider sat astride; 5: a mount and its rider drawn together; 4: every mount as itself; 3: sitting on one)
            local name = v == 1 and '_MiniLook' or '_MiniLook' .. v
            local ok, m = pcall(require, name)
            if ok and type(m) == 'table' then
                local ok2, why = pcall(m.open, root)
                if ok2 and not why then D.dll, D.rides, D.mounts, D.together, D.which = m, v >= 3, v >= 4, v >= 5, name; notes[#notes + 1] = name .. ': in use'; break end
                notes[#notes + 1] = name .. ': opened but ' .. tostring(why)
            else notes[#notes + 1] = name .. ': ' .. tostring(m) end
        end
        D.why = not D.dll and 'libs/_MiniLook.dll could not be loaded' or nil
        D.notes = table.concat(notes, '\n')
        local p = windower.ffxi.get_player()          -- (what happened, for a look later: one file per character)
        local f = io.open(windower.addon_path .. 'data/looks_' .. (p and p.name or 'x') .. '.txt', 'w')
        if f then f:write(os.date() .. '\n' .. D.notes .. '\n'); f:close() end
    end
    return D.dll
end
-- the numbers the game has for the summoned ones; an avatar with another number is shown as something else
local OWN = {carbuncle = 16, fenrir = 17, ifrit = 18, titan = 19, leviathan = 20, garuda = 21, shiva = 22, ramuh = 23, diabolos = 25, odin = 26, alexander = 27,
    caitsith = 28, atomos = 29, siren = 30}
local function drawable(n)
    if can[n] == nil then
        local m = D.open()
        can[n] = m and (m.what(tostring(n)) or ''):sub(1, 1) == 'm' or false
    end
    return can[n]
end
function D.look(models)                            -- the look for what the game is showing, or nil
    local n = type(models) == 'table' and tonumber(models[1])
    if not n or n < 1 or n > 4465 or (tonumber(models[2]) or 0) > 0 or not drawable(n) then return nil end
    return 'x' .. n, n
end
function D.avatar(name, models)                    -- an avatar that isn't shown as itself
    local n = type(models) == 'table' and tonumber(models[1])
    local own = OWN[(name:lower():gsub('[^%l]', ''))]
    if not n or n < 16 or n == own or n <= 30 and not own then return nil end
    return D.look(models)
end
function D.number(look) return tonumber((tostring(look):match('^x(%d+)$') or tostring(look):match('^r(%d+)_p'))) end      -- (r: a mount with its rider, 'r<mount>_<rider>')
function D.with_rider(mount, rider) return D.together and D.number(mount) and rider and ('r%d_%s'):format(D.number(mount), rider) or nil end
function D.mine(look) return D.number(look) or tostring(look):find('^p%d') ~= nil end      -- drawn here: a monster, or a person

-- which loops it has, how long they take, how big it is
local LOOP = {i = 1, b = 2, w = 3}
function D.secs(look, kind)
    local n, what = D.number(look), kind == 'f' and 'i' or kind:sub(1, 1)
    if not n then                                  -- a person: only running moves (how long one stride takes is the race's)
        local race = tonumber(tostring(look):match('^p(%d+)'))
        if not race then return 0 end
        local key = 'p' .. race
        info[key] = info[key] or {}
        if info[key][what] == nil then
            info[key][what] = what == 'w' and D.open() and D.dll.ploop and (tonumber(D.dll.ploop(tostring(race), '3')) or 0) / 100 or 0
        end
        return info[key][what]
    end
    info[n] = info[n] or {}
    if info[n][what] == nil then
        info[n][what] = LOOP[what] and D.open() and (tonumber(D.dll.loop(tostring(n), tostring(LOOP[what]))) or 0) / 100 or 0
    end
    return info[n][what]
end
function D.has(look, kind)
    if kind:sub(1, 1) == 'd' or sets[look .. kind] == false then return false end
    return kind == 'f' or kind:sub(1, 1) == 'i' or D.secs(look, kind) > 0.1
end
function D.grow(look)                              -- the giants a little bigger than the rest
    local n = D.number(look)
    info[n] = info[n] or {}
    if not info[n].grow then
        local tall = D.open() and tonumber((D.dll.measure(tostring(n)) or ''):match('^(%d+)')) or 0
        info[n].grow = tall > 900 and 1.35 or tall > 450 and 1.2 or 1
    end
    return info[n].grow
end

-- People as the game shows them (their lockstyle): race, face and gear, 'p' and the numbers ('p1_9_165_...'). Standing or ready to fight,
-- facing one of eight ways; the drawing can't make them walk
local KINDS
local function kinds()
    if KINDS == nil then local ok, t = pcall(require, 'kinds'); KINDS = ok and type(t) == 'table' and t or {} end
    return KINDS
end
function D.person(m)                               -- what someone looks like now, or nil
    if type(m) ~= 'table' or type(m.models) ~= 'table' or not m.models[9] or not m.race or m.race < 1 or m.race > 8 then return nil end
    local t = {m.race, m.models[1] % 256}
    for i = 2, 9 do t[#t + 1] = (tonumber(m.models[i]) or 0) % 0x1000 end
    return 'p' .. table.concat(t, '_')
end
local function person_numbers(look, turn, fight, play, when)
    local n = {}
    for v in look:sub(2):gmatch('%d+') do n[#n + 1] = tonumber(v) end
    local K = kinds()
    --              race face head body hands legs feet  main kind  sub kind  ranged (put away)  fighting turn size  no background, no monster, from a little above
    return ('%d %d %d %d %d %d %d %d %d %d %d 0 %d %d %d %d 0 0 0 35 %d %d'):format(n[1], n[2], n[3], n[4], n[5], n[6], n[7],
        n[8], (K.main or {})[n[8]] or 0, n[9], (K.sub or {})[n[9]] or 0, fight and 1 or 0, turn, D.SIZE, D.SIZE, play or 0, when or 0)
end

-- a mount's rider ('r<mount>_<rider>'): race face head body hands legs feet main kind sub kind, after the mount's numbers
local function rider_numbers(look)
    local p = tostring(look):match('^r%d+_(p.+)$')
    if not p then return '' end
    local n = {}
    for v in p:sub(2):gmatch('%d+') do n[#n + 1] = tonumber(v) end
    if #n < 9 then return '' end
    local K = kinds()
    return (' %d %d %d %d %d %d %d %d %d %d %d'):format(n[1], n[2], n[3], n[4], n[5], n[6], n[7], n[8], (K.main or {})[n[8]] or 0, n[9], (K.sub or {})[n[9]] or 0)
end
-- which kind of file: va standing (turned the right way at last), v8 moving, ve a mount with its rider
local function prefix(look, what)
    if tostring(look):find('^r%d') then return 've' end
    return (what == 'r' or what == 'w') and 'v8' or 'va'
end
-- One picture. Drawn ones stay in data/mobs, so each is only drawn once; several game windows may want the same one at once: each
-- writes its own file, and the first one there wins
local function one(look, kind, j, count)
    local what, dir = kind:sub(1, 1), tonumber(kind:sub(2)) or 2
    if kind == 'f' then what, dir = 'i', 2 end
    local path = ('%s%s_%s_%s%d_%d.png'):format(DIR, prefix(look, what), look, what, dir, j)
    if done[path] then return path end
    local have = io.open(path, 'rb')
    if have then
        local whole = have:seek('end') == D.bytes
        have:close()
        if whole then done[path] = true; return path end
    end
    if not D.open() then return nil end
    for _, d in ipairs({windower.addon_path .. 'data/', DIR}) do if not windower.dir_exists(d) then windower.create_dir(d) end end
    local p = windower.ffxi.get_player()
    local mine = path .. '.' .. (p and p.name or tostring(os.clock())):lower() .. '.tmp'
    local turn = math.floor((2 - dir) % 8 * math.pi / 4 * 100 + 0.5)      -- (0 = facing you; 157 = facing the east side of the map. The same for every move)
    local why
    if look:sub(1, 1) == 'p' then
        local s = what == 'w' and D.secs(look, kind) or 0
        local play = what == 'r' and 1000004 or s > 0.1 and 1000003 or 0      -- (1000004: sitting on a mount)
        why = D.dll.draw(mine, person_numbers(look, turn, what == 'b', play, math.floor(j / count * s * 1000)))
    else
        local s = D.secs(look, kind)
        --              a person's race, face, gear: none   turn  size               no background  the monster    from a little above, move, when
        why = D.dll.draw(mine, ('1 0 0 0 0 0 0 0 0 0 0 0 0 %d %d %d 0 0 %d 35 %d %d%s'):format(turn, D.SIZE, D.SIZE,
            D.number(look) + 1, s > 0.1 and 1000000 + LOOP[what] or 0, math.floor(j / count * s * 1000), rider_numbers(look)))
    end
    if why then D.why = why; os.remove(mine); return nil, why end
    if have then os.remove(path) end
    os.rename(mine, path); os.remove(mine)
    done[path] = true
    return path, nil, true
end
do                                                 -- how long such a file is: they aren't packed, so always the same
    local raw = D.SIZE * (D.SIZE * 4 + 1)
    D.bytes = 8 + 25 + 12 + 2 + raw + 5 * math.ceil(raw / 65535) + 4 + 12
end
local COUNT = 10
function D.still(look)
    local p, why = one(look, 'i2', 0, COUNT)
    if why then can[D.number(look)] = false end
    return p
end
function D.frames(look, kind)                      -- all ten, or nil while they're still being drawn: one at a time, so the game doesn't stutter
    local key = look .. kind
    if sets[key] ~= nil then return sets[key] or nil end
    local now = os.clock()
    local out = {}
    for j = 0, COUNT - 1 do
        if now < (D.next_at or 0) then return nil end
        local p, why, drawn = one(look, kind, j, COUNT)
        if not p then sets[key] = false; return nil end
        out[j + 1] = p
        if drawn then D.next_at = now + D.EVERY; if j < COUNT - 1 then return nil end end
    end
    sets[key] = out
    return out
end

-- someone's picture facing that way (0 to 7), standing or ready to fight. While it's being drawn: one of theirs already drawn, or nil.
-- One picture at a time, a little apart, so the game doesn't stutter
local last, failed = {}, {}
function D.person_pic(look, dir, fight)
    if failed[look] then return nil end
    fight = fight and tonumber((look:match('^p%d+_%d+_%d+_%d+_%d+_%d+_%d+_(%d+)'))) or 0
    local kind = (fight > 0 and 'b' or 'i') .. dir
    local path = ('%sva_%s_%s_0.png'):format(DIR, look, kind)
    if done[path] then last[look] = path; return path end
    local now = os.clock()
    if now >= (D.next_at or 0) then
        local p, why, drawn = one(look, kind, 0, 1)
        if drawn then D.next_at = now + 0.12 end
        if p then last[look] = p; return p end
        if why then failed[look] = true end
    end
    return last[look]
end
-- a monster or mount facing that way (0 to 7), standing: one picture, quick to draw, to show the right way at once while all its
-- moving pictures are still being drawn. nil until it's drawn
function D.turned(look, dir)
    local path = ('%s%s_%s_i%d_0.png'):format(DIR, prefix(look, 'i'), look, dir)
    if done[path] then return path end
    local p, _, drawn = one(look, 'i' .. dir, 0, COUNT)      -- (first in line: the way it faces now matters more than the rest)
    if drawn then D.next_at = os.clock() + D.EVERY end
    return p
end
-- someone sitting on a mount, facing that way (0 to 7), or nil while it's being drawn (or when libs/_MiniLook3 isn't there)
local rlast, rnote = {}, {}
function D.note(line)                              -- (a line in data/looks_<name>.txt, to check what happened)
    local p = windower.ffxi.get_player()
    local f = io.open(windower.addon_path .. 'data/looks_' .. (p and p.name or 'x') .. '.txt', 'a')
    if f then f:write(os.date('%H:%M:%S ') .. line .. '\n'); f:close() end
end
function D.rider_pic(look, dir)
    if failed[look] or not D.open() or not D.rides then return nil end
    local path = ('%sv8_%s_r%d_0.png'):format(DIR, look, dir)
    if done[path] then rlast[look] = path; return path end
    local p, why, drawn = one(look, 'r' .. dir, 0, 1)      -- (first in line, like the mount's way: you on it matter more than its other ways)
    if drawn then D.next_at = os.clock() + D.EVERY end
    if not rnote[look .. dir] then rnote[look .. dir] = true; D.note(('rider %s way %d: %s'):format(look, dir, p and 'drawn' or tostring(why))) end
    if p then rlast[look] = p; return p end
    if why then return nil end
    return rlast[look]
end
function D.rider_ready(look, dir)                 -- that riding picture's file, once it's drawn
    local path = ('%sv8_%s_r%d_0.png'):format(DIR, look, dir)
    return done[path] and path or nil
end
-- the rest of someone's pictures, a little at a time while you play: standing and running, all eight ways, so turning shows at
-- once (and a new way isn't drawn just as you turn into it). true when they're all there
local warm = {}
function D.warm(look)
    if warm[look] or failed[look] then return true end      -- (warm[look]: the list of them all)
    local now = os.clock()
    for dir = 0, 7 do
        local path = ('%sva_%s_i%d_0.png'):format(DIR, look, dir)
        if not done[path] then
            if now < (D.next_at or 0) then return false end
            local p, why, drawn = one(look, 'i' .. dir, 0, 1)
            if drawn then D.next_at = now + 0.12 end
            if why then failed[look] = true end
            if not p or drawn then return false end
        end
    end
    local all = {}
    for dir = 0, 7 do all[#all + 1] = ('%sva_%s_i%d_0.png'):format(DIR, look, dir) end
    if D.secs(look, 'w0') > 0.1 then
        for dir = 0, 7 do
            local f = D.frames(look, 'w' .. dir)
            if not f then return false end
            for _, p in ipairs(f) do all[#all + 1] = p end
        end
    end
    warm[look] = all
    return true
end
function D.warmed(look) return type(warm[look]) == 'table' and warm[look] or nil end      -- all of someone's pictures, once drawn
do                                                 -- lockstyles come and go: past a hundred or so, the pictures of people go, and are drawn again when needed
    local n, list = 0, windower.get_dir and windower.get_dir(DIR) or {}
    for _, f in ipairs(list) do if f:find('^v[8a]_p') then n = n + 1 end; if f:find('^v[679cd]_') or f:find('^v[8a]_r%d') then os.remove(DIR .. f) end end      -- (v6, v7 and v9: drawn facing the wrong side; v8/va/vc mounts with riders: kneeling beside them, or facing back)
    if n > 1600 then for _, f in ipairs(list) do if f:find('^v[8a]_p') then os.remove(DIR .. f) end end end
end

-- what DressUpPlus calls it: your saved look's name if it has one, else the shortest name in its list
local names, saved, saved_at
function D.name(look, who)
    local n = D.number(look)
    if not n then return nil end
    if who and (not saved_at or os.clock() - saved_at > 5) then
        saved_at, saved = os.clock(), {}
        local f = loadfile(windower.addon_path .. '../DressUpPlus/data/' .. who .. '.lua')
        if f then setfenv(f, {}) end
        local ok, t = pcall(f or function() end)
        for k, v in pairs(ok and type(t) == 'table' and type(t.sets) == 'table' and t.sets or {}) do if type(v) == 'string' then saved[v] = tostring(k) end end
    end
    if not names then
        names = {}
        local f = loadfile(windower.addon_path .. '../DressUpPlus/monsters.lua')
        if f then setfenv(f, {}) end
        local ok, t = pcall(f or function() end)
        for _, e in ipairs(ok and type(t) == 'table' and t.list or {}) do if not names[e[2]] or #e[1] < #names[e[2]] then names[e[2]] = e[1] end end
    end
    return saved and saved['m' .. n] or names[n]
end
return D

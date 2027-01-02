--[[ dressed.lua - MiniMap: pictures it has none of, drawn from the game's own model files when they're needed (libs/_MiniLook.dll).
     For a pet or trust that DressUpPlus shows as a monster, and for the few big ones whose ready-made picture was wrong. A look drawn
     here is called 'x' and the monster's number: 'x1307'. Nothing of the running game is touched, and nothing of DressUpPlus's is written. ]]
local D = {dll = nil, EVERY = 0.04, SIZE = 96}
local DIR = windower.addon_path .. 'data/pics/'
-- spread over 64 folders by name: a folder with thousands of files is slow on Linux (see mapdat.lua)
local function home(key) local n = 0; for i = 1, #key do n = (n * 31 + key:byte(i)) % 64 end return ('%s%02d/'):format(DIR, n) end
local can, info, sets, done = {}, {}, {}, {}

-- Bodies DressUpPlus makes that the game has no model of (Odin without his horse): in its list these are their own teacher, "1414|1414|file".
-- The number is another model's in the game's files. So a little game folder is made with nothing in it but that body, and the drawing is
-- told to look there for it. One folder per character: several game windows never write the same file
local MADE, made_at = {}, nil
local PIVOT = windower.addon_path:gsub('[/\\]+$', ''):gsub('[^/\\]+$', '') .. 'XIPivot/data/DATs/DressUpPlus'
local function index_of(n) return n < 1500 and 1300 + n or n < 3000 and 50295 + n or n < 3500 and 96907 + n or 98239 + n end
local function make(n, rel)
    local f = io.open(PIVOT .. rel, 'rb')
    local body = f and f:read('*a')
    if f then f:close() end
    if not body or #body < 1000 then return nil end
    -- (a second weapon is one the game keeps out of sight until it's needed: Odin's lance. Left out of the picture)
    if body:find('wep3', 1, true) and body:find('wep4', 1, true) then
        local parts, at = {}, 1
        while at + 15 <= #body do
            local b1, b2, b3, b4 = body:byte(at + 4, at + 7)
            local long = math.floor((b1 + b2 * 256 + b3 * 65536 + b4 * 16777216) / 128) % 524288 * 16
            if long < 16 or at + long - 1 > #body then parts = nil; break end
            if not (b1 % 128 == 0x2a and body:sub(at, at + 3) == 'wep4') then parts[#parts + 1] = body:sub(at, at + long - 1) end
            at = at + long
        end
        if parts then body = table.concat(parts) end
    end
    local sum = #body
    for i = 1, #body, 61 do sum = (sum * 31 + body:byte(i)) % 2147483647 end
    local p = windower.ffxi.get_player()
    local root = windower.addon_path .. 'data'
    for _, part in ipairs({'', '/made', '/' .. (p and p.name or 'x'), '/' .. n, '/ROM', '/0'}) do
        root = root .. part
        if not windower.dir_exists(root .. '/') then windower.create_dir(root .. '/') end
    end
    local file = root .. '/1.DAT'
    root = root:gsub('/ROM/0$', '')
    local at = index_of(n)
    for path, what in pairs({[file] = body, [root .. '/VTABLE.DAT'] = ('\0'):rep(at) .. '\1', [root .. '/FTABLE.DAT'] = ('\0'):rep(at * 2) .. '\1\0'}) do      -- (the body is ROM/0/1.DAT)
        local o = io.open(path, 'wb')
        if not o then return nil end
        o:write(what); o:close()
    end
    return {root = root, mark = ('%x'):format(sum)}
end
local function made(n)
    local now = os.clock()
    if not made_at or now > made_at + 5 then         -- (its list is short; asked again now and then: a body may be made while this runs)
        made_at = now
        local f, on = io.open(PIVOT .. '/built90.txt', 'r'), {}
        if f then
            for l in f:lines() do local a, b, rel = l:match('^(%d+)|(%d+)|(/[%w/]+%.DAT)|'); if a and a == b then on[tonumber(a)] = rel end end
            f:close()
        end
        for k in pairs(MADE) do if not on[k] then MADE[k] = nil end end
        for k, rel in pairs(on) do
            if MADE[k] == nil then
                MADE[k] = make(k, rel) or false
                can[k], info[k] = nil, nil
                for key in pairs(sets) do if key:find('^x' .. k .. '%a') then sets[key] = nil end end
            end
        end
    end
    return MADE[n] or nil
end
local function ask(n, what, ...)                     -- something of the drawing about that number, from the folder it's in
    local q = n and made(n)
    if not q then return D.dll[what](...) end
    local ok, why = pcall(D.dll.open, q.root)
    local a
    if ok and not why then ok, a = pcall(D.dll[what], ...) else ok = false end
    D.dll.forget()
    D.dll.open(D.root)
    if not ok then MADE[n] = false; return D.dll[what](...) end
    return a
end

D.home = home
function D.open()
    if D.dll == nil then
        package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
        local notes, root = {}, ((windower.ffxi_path or ''):gsub('[/\\]+$', ''))
        D.dll, D.root = false, root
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
        can[n] = m and (ask(n, 'what', tostring(n)) or ''):sub(1, 1) == 'm' or false
    end
    return can[n]
end
function D.look(models)                            -- the look for what the game is showing, or nil
    local n = type(models) == 'table' and tonumber(models[1])
    if n and (n < 1 or n > 4465) then n = nil end
    if n and D.dll then made(n) end                -- (a body made since is noticed here)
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
-- Riding, as the game does it (libs/_MiniRide2.dll): every mount keeps its own seat, riding pose and turn for each race, and every race
-- its own riding moves, all in the game's files. Without that file: drawn the older way
function D.ride()
    if D.rdll == nil then
        D.open()
        local ok, m = pcall(require, '_MiniRide2')
        if ok and type(m) == 'table' then
            local ok2, why = pcall(m.open, D.root)
            D.rdll = ok2 and not why and m or false
            if not D.rdll then D.ride_why = tostring(why) end
        else D.rdll, D.ride_why = false, tostring(m) end
        D.note('_MiniRide2: ' .. (D.rdll and 'in use' or D.ride_why))
    end
    return D.rdll
end
local function rides(look)                         -- the mount's own number and its rider's race, face and gear, of an 'r' look
    local n, who = tostring(look):match('^r(%d+)_p(%d+_%d+_%d+_%d+_%d+_%d+_%d+)')
    n = tonumber(n)
    if not n or n ~= 86 and n < 10000 or not D.ride() then return nil end
    return n == 86 and 1000 or n >= 20000 and n - 20000 or n - 10000, (who:gsub('_', ' '))      -- (20000 and more: a chocobo of some colour, a chair, a rod; ridedraw.h has the numbers)
end
function D.scene(n, rider) return n and D.ride() and rider and D.with_rider('x' .. (20000 + n), rider) or nil end
local rooms = {}
function D.room(look, dir)                         -- {how many yalms its picture is across, where the spot under the mount is in it: right and down from the middle, as a part of its width}
    local n, who = rides(look)
    if not n then return nil end
    local q = rooms[look]
    if q == nil then
        local a, x, z, m = (D.rdll.room(tostring(n), who) or ''):match('^(%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+)$')
        q = a and {a / 100, x / 100, z / 100, m / 100} or false
        rooms[look] = q
    end
    if not q then return nil end
    local t = (2 - dir) % 8 * math.pi / 4 - math.pi / 2
    local ca, sa = math.cos(t), math.sin(t)
    local X, Z = -ca * q[2] - sa * q[3], sa * q[2] - ca * q[3]
    return q[1], X / q[1], (-math.cos(0.35) * q[4] + math.sin(0.35) * Z) / q[1]
end
D.TALL = {1.78, 1.65, 2.07, 1.95, 0.98, 1.00, 1.68, 2.31}      -- how tall the races are (someone on foot is drawn to fill their picture)
function D.with_rider(mount, rider)
    if not (mount and rider and D.number(mount) and (D.together or D.ride())) then return nil end
    if D.ride() then rider = rider:match('^p%d+_%d+_%d+_%d+_%d+_%d+_%d+') or rider end      -- (weapons are put away: changing them draws nothing anew)
    return ('r%d_%s'):format(D.number(mount), rider)
end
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
    local ridden = rides(look)
    if ridden then
        local key = 'r' .. ridden
        info[key] = info[key] or {}
        if info[key][what] == nil then info[key][what] = (tonumber(D.rdll.loop(tostring(ridden), (what == 'w' and '3 ' or '1 ') .. (tostring(look):match('_p(%d+)') or '1'))) or 0) / 100 end
        return what ~= 'b' and not (what == 'w' and ridden >= 2000) and info[key][what] or 0
    end
    info[n] = info[n] or {}
    if info[n][what] == nil then
        info[n][what] = LOOP[what] and D.open() and (tonumber(ask(n, 'loop', tostring(n), tostring(LOOP[what]))) or 0) / 100 or 0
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
        local tall = D.open() and tonumber((ask(n, 'measure', tostring(n)) or ''):match('^(%d+)')) or 0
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
-- Tarutaru women have some gear of their own, which the older drawing files don't know: these numbers get them there
local function hers(n)
    if n[1] == 6 then for i = 3, 7 do local m = n[i] or 0; if m >= 304 and m < 312 then n[i] = m + 8 elseif m >= 576 and m < 608 then n[i] = m + 16 end end end
    return n
end
local function person_numbers(look, turn, fight, play, when)
    local n = {}
    for v in look:sub(2):gmatch('%d+') do n[#n + 1] = tonumber(v) end
    hers(n)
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
    hers(n)
    local K = kinds()
    return (' %d %d %d %d %d %d %d %d %d %d %d'):format(n[1], n[2], n[3], n[4], n[5], n[6], n[7], n[8], (K.main or {})[n[8]] or 0, n[9], (K.sub or {})[n[9]] or 0)
end
-- which kind of file: va standing (turned the right way at last), v8 moving, ve a mount with its rider
local function prefix(look, what)
    if tostring(look):find('^r%d') then return rides(look) and 'vg' or 've' end      -- (vg: ridden as the game does it, everyone at their own size)
    return (what == 'r' or what == 'w') and 'v8' or 'va'
end
-- One picture. Drawn ones stay in data/mobs, so each is only drawn once; several game windows may want the same one at once: each
-- writes its own file, and the first one there wins
local function one(look, kind, j, count)
    local what, dir = kind:sub(1, 1), tonumber(kind:sub(2)) or 2
    if kind == 'f' then what, dir = 'i', 2 end
    local q = tostring(look):find('^x') and made(D.number(look))
    local path = ('%s%s_%s%s_%s%d_%d.png'):format(home(look), prefix(look, what), look, q and 'm' .. q.mark or '', what, dir, j)
    if done[path] then return path end
    local have = io.open(path, 'rb')
    if have then
        local whole = have:seek('end') == (rides(look) and D.ride_bytes or D.bytes)
        have:close()
        if whole then done[path] = true; return path end
    end
    if not D.open() then return nil end
    for _, d in ipairs({windower.addon_path .. 'data/', DIR, home(look)}) do if not windower.dir_exists(d) then windower.create_dir(d) end end
    local p = windower.ffxi.get_player()
    local mine = path .. '.' .. (p and p.name or tostring(os.clock())):lower() .. '.tmp'
    local turn = math.floor((2 - dir) % 8 * math.pi / 4 * 100 + 0.5)      -- (0 = facing you; 157 = facing the east side of the map. The same for every move)
    local why
    local ridden, who = rides(look)
    if ridden then
        why = D.rdll.draw(mine, ('%d %s %d %d %d 35 %d'):format(ridden, who, what == 'w' and 1 or 0, math.floor(j / count * 1000), turn, D.RIDE))
        os.remove(('%svf_%s_%s%d_%d.png'):format(home(look), look, what, dir, j))      -- (the older drawing of it, if there is one)
    elseif look:sub(1, 1) == 'p' then
        local s = what == 'w' and D.secs(look, kind) or 0
        local play = what == 'r' and 1000004 or s > 0.1 and 1000003 or 0      -- (1000004: sitting on a mount)
        why = D.dll.draw(mine, person_numbers(look, turn, what == 'b', play, math.floor(j / count * s * 1000)))
    else
        local s = D.secs(look, kind)
        --              a person's race, face, gear: none   turn  size               no background  the monster    from a little above, move, when
        why = ask(D.number(look), 'draw', mine, ('1 0 0 0 0 0 0 0 0 0 0 0 0 %d %d %d 0 0 %d 35 %d %d%s'):format(turn, D.SIZE, D.SIZE,
            D.number(look) + 1, s > 0.1 and 1000000 + LOOP[what] or 0, math.floor(j / count * s * 1000), rider_numbers(look)))
    end
    if why then D.why = why; os.remove(mine); return nil, why end
    if have then os.remove(path) end
    os.rename(mine, path); os.remove(mine)
    done[path] = true
    return path, nil, true
end
do                                                 -- how long such a file is: they aren't packed, so always the same
    D.RIDE = 144                                   -- (a mount and its rider: bigger, there's more to see)
    local function long(n) local raw = n * (n * 4 + 1); return 8 + 25 + 12 + 2 + raw + 5 * math.ceil(raw / 65535) + 4 + 12 end
    D.bytes, D.ride_bytes = long(D.SIZE), long(D.RIDE)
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
    local path = ('%sva_%s_%s_0.png'):format(home(look), look, kind)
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
    local path = ('%s%s_%s_i%d_0.png'):format(home(look), prefix(look, 'i'), look, dir)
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
    local path = ('%sv8_%s_r%d_0.png'):format(home(look), look, dir)
    if done[path] then rlast[look] = path; return path end
    local p, why, drawn = one(look, 'r' .. dir, 0, 1)      -- (first in line, like the mount's way: you on it matter more than its other ways)
    if drawn then D.next_at = os.clock() + D.EVERY end
    if not rnote[look .. dir] then rnote[look .. dir] = true; D.note(('rider %s way %d: %s'):format(look, dir, p and 'drawn' or tostring(why))) end
    if p then rlast[look] = p; return p end
    if why then return nil end
    return rlast[look]
end
function D.rider_ready(look, dir)                 -- that riding picture's file, once it's drawn
    local path = ('%sv8_%s_r%d_0.png'):format(home(look), look, dir)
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

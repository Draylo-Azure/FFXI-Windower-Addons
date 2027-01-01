--[[ mobpics.lua - MiniMap: the picture of every kind of monster (some 410 looks, drawn from the game's own models).
     They sit together in mobpics.bin and mobpics2.bin: for each look ten frames of its idle movement (64 x 64) and one still picture in six
     sizes (avatars and things like chests are in mobmore.bin); mobwalk1 to 5.bin hold them standing, walking and fighting, from all sides, and mobdead.bin falling when they die. mobtrust.bin has the trusts. One is written to data/mobs/ the first time it's needed, so nothing is loaded for monsters you never meet. ]]
local P = {SIZES = {20, 24, 28, 32, 40, 48}, FRAMES = 10}
local BINS, DIR = {windower.addon_path .. 'mobpics.bin', windower.addon_path .. 'mobpics2.bin',
    windower.addon_path .. 'mobwalk1.bin', windower.addon_path .. 'mobwalk2.bin', windower.addon_path .. 'mobwalk3.bin', windower.addon_path .. 'mobwalk4.bin',
    windower.addon_path .. 'mobwalk5.bin', windower.addon_path .. 'mobmore.bin', windower.addon_path .. 'mobdead.bin', windower.addon_path .. 'mobtrust.bin'}, windower.addon_path .. 'data/pics/'
local DRESSED = require('dressed')               -- draws what isn't in these files
local NAMES, index, known = nil, nil, {}
local size_of, ready, blobs, done = {}, {}, {}, {}

local function load_all()
    index, NAMES = {}, {names = {}, words = {}, models = {}, secs = {}, walk = {}, die = {}, grow = {}}
    local all = true
    for _, bin in ipairs(BINS) do
        local f = io.open(bin, 'rb')
        local n = f and tonumber((f:read(12) or ''):match('^MMPX(%d+)$'))
        local s = n and f:read(n) or ''
        if f then size_of[bin] = f:seek('end'); f:close() end
        all = all and n
        for k, o, l in s:gmatch('([^=;]+)=(%d+):(%d+);') do index[k] = {12 + n + tonumber(o), tonumber(l), bin} end
    end
    -- pictures written by older versions: not used any more
    local old = windower.get_dir and windower.dir_exists(DIR) and windower.get_dir(DIR)
    for _, n in pairs(old or {}) do if type(n) == 'string' and (n:match('^[fswxr]%d[%d_]+%.png$') or n:match('^[fs]el_[%l%d_]+%.png$') or n:match('^n1_[%w_]+%.tmp$') or n:match('^v[23]_[iwbd]%d_[%w_]+%.tmp')) then os.remove(DIR .. n) end end
    local ok, t = pcall(require, 'mobnames')
    if ok and type(t) == 'table' and all then NAMES = t end
end

-- The picture file that holds this one, and where in it. If the file was replaced while this was running (an update), its list is read again first
local function open_at(key)
    for _ = 1, 2 do
        local e = index and index[key]
        local f = e and io.open(e[3], 'rb')
        if not f then return nil end
        if f:seek('end') == size_of[e[3]] then return f, e end
        f:close()
        for _, t in ipairs({ready, blobs, done}) do for k in pairs(t) do t[k] = nil end end
        load_all()
    end
end

local CARBUNCLE = '1_97_86'
local AVATARS = {fenrir = '1_97_67', ifrit = '1_97_68', titan = '1_97_69', leviathan = '1_97_70', garuda = '1_97_71', shiva = '1_97_72', ramuh = '1_97_73',
    diabolos = '1_159_51', odin = '1_238_46', alexander = '1_238_47', caitsith = '1_313_64', atomos = '1_317_121', siren = '1_363_22', bahamut = 'x1307'}
local function by_name(name)
    if known[name] ~= nil then return known[name] end
    local low, hit = name:lower(), false
    local k = '|' .. low:gsub('[^%l%d]', '') .. '|'
    if k ~= '||' then
        for pic, list in pairs(NAMES.names) do if list:find(k, 1, true) then hit = pic; break end end
        if not hit then                            -- a word that gives it away, the last one first
            local words = {}
            for w in low:gmatch('%a+') do table.insert(words, 1, w) end
            for _, w in ipairs(words) do if not hit and #w > 2 then hit = NAMES.words[w] or false end end
        end
    end
    -- the big avatars had all been given Carbuncle's picture: the one that's right, or none
    if hit == CARBUNCLE and not low:find('carbuncle', 1, true) then
        hit = false
        for who, pic in pairs(AVATARS) do if k:sub(2, #who + 1) == who and (pic:sub(1, 1) ~= 'x' or DRESSED.open()) then hit = pic end end
    end
    known[name] = hit
    return hit
end

-- which look: by the model the game is showing (so it's the right colour too), else by the name. nil = no picture
function P.look(name, models)
    if not NAMES then load_all() end
    if type(models) == 'table' and models[1] and (models[2] or 0) == 0 then       -- (more than one part: somebody in armour)
        if DRESSED.open() and DRESSED.mounts then        -- the game's own model for it, from your game files: exactly what the game shows (its kind, its colours)
            local own = DRESSED.look(models)
            if own then if name and name ~= '' then known[name] = own end; return own end      -- (and by its name from now on: the NM list, spots seen before)
        end
        local m = NAMES.models[models[1]]
        if m == CARBUNCLE and models[1] ~= 791 then m = DRESSED.look(models); if m and name ~= '' then known[name] = m end end
        if m then return m end
    end
    return by_name(name) or nil
end

-- Writing a picture out is slow on some PCs (see mapdat.lua): then there's a wait between them, and one that isn't there yet comes
-- a moment later. The addon puts the real ones in here.
function P.may_save() return true end
function P.saved(took) end
local there = {}                                   -- the pictures already there: each folder is looked at once, not one file at a time
local function in_folder(dir, name)
    local t = there[dir]
    if not t then
        t = {}; there[dir] = t
        local ok, l = pcall(windower.get_dir, dir)
        for _, n in ipairs(ok and type(l) == 'table' and l or {}) do t[n] = true; P.listed = true end
    end
    if t[name] == nil and not P.listed then        -- (no list to be had: look for this one)
        local f = io.open(dir .. name, 'rb')
        if f then f:close() end
        t[name] = f and true or false
    end
    return t[name]
end
local checked = 0                                  -- pictures looked up on the disk so far
local function file(key)
    if ready[key] ~= nil then return ready[key] end
    local e = index and index[key]
    if not e then ready[key] = false; return false end
    if not in_folder(DRESSED.home(key), 'v2_' .. key .. '.png') and not P.may_save() then return false end      -- (asked again next time)
    checked = checked + 1
    ready[key] = false
    local dir = DRESSED.home(key)
    local path = dir .. 'v2_' .. key .. '.png'
    local have = io.open(path, 'rb')
    local same = have and have:seek('end') == e[2]
    if have then have:close() end
    if not same then
        for _, d in ipairs({windower.addon_path .. 'data/', DIR, dir}) do if not windower.dir_exists(d) then windower.create_dir(d) end end
        local f
        f, e = open_at(key)
        if not f then return false end
        f:seek('set', e[1])
        local s = f:read(e[2])
        f:close()
        -- several game windows may want the same one at once: each writes its own file, and the first one there wins
        local p = windower.ffxi.get_player()
        local tmp = path .. '.' .. (p and p.name or tostring(os.clock())):lower() .. '.tmp'
        local o = s and io.open(tmp, 'wb')
        if not o then return false end
        local t0 = os.clock()
        o:write(s); o:close()
        if have then os.remove(path) end
        if not os.rename(tmp, path) then os.remove(tmp) end
        P.saved(os.clock() - t0)
    end
    ready[key] = path
    return path
end

-- a still picture, the one nearest to the size asked for
function P.still(look, want)
    if DRESSED.number(look) then return DRESSED.still(look) end
    if want > 54 then return file('f' .. look .. '_0') or nil end
    local best = P.SIZES[1]
    for _, s in ipairs(P.SIZES) do if math.abs(s - want) < math.abs(best - want) then best = s end end
    return file('s' .. look .. '_' .. best) or nil
end
-- some fill little of their picture (long tails, wide wings): how much bigger to show them, so they don't look tiny
function P.grow(look) return DRESSED.number(look) and DRESSED.grow(look) or NAMES and NAMES.grow and NAMES.grow[look] or 1 end
function P.first(look) return DRESSED.number(look) and DRESSED.still(look) or file('f' .. look .. '_0') or nil end      -- how the list's moving picture starts
-- kinds of moving picture: f = the list's (64 x 64, ten frames), or what it's doing and the way it faces: i = standing, w = walking,
-- b = fighting, d = dying (the last one is how it lies there), then 0 to 7: right, down-right, down (towards you), down-left, left, up-left, up (its back), up-right.
-- Those sit in mobwalk1 to 5.bin as 64 x 64 pictures in up to 255 colours, drawn from five sides; the other three are those
-- turned round. They're written out as ordinary pictures the first time they're needed.
local SIDE = {[2] = 0, [3] = 1, [4] = 2, [5] = 3, [6] = 4, [1] = 1, [0] = 2, [7] = 3}
local function blob(look, set)
    set = set or 'a'
    local b = blobs[set .. look]
    if b == nil then
        b = false
        local f, e = open_at(set .. look)
        if f then
            f:seek('set', e[1])
            local s = f:read(e[2])
            f:close()
            if s and #s == e[2] then
                local n, walks = s:byte(1, 2)
                b = {s = s, len = #s, walks = walks == 1, one = walks == 2 or walks == 4, count = walks == 4 and 10 or 8, flat = walks == 3, pal = {['\0'] = ('\0'):rep(4)}, at = {}}
                for c = 1, n do b.pal[string.char(c)] = s:sub(c * 4 - 1, c * 4 + 2) end
                local frames = set == 'd' and 40 or walks == 1 and 120 or walks == 2 and 8 or walks == 4 and 10 or walks == 3 and 5 or 80     -- (2 and 4: one side, moving; 3: five sides, still)
                local o = 3 + n * 4
                local from = o + frames * 2
                for k = 0, frames - 1 do
                    local lo, hi = s:byte(o + k * 2, o + k * 2 + 1)
                    b.at[k] = from; from = from + lo + hi * 256
                end
            end
        end
        blobs[set .. look] = b
    end
    return b
end
local CLEAR = ('\0'):rep(4)
local function le32(n) return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256) end
local HEAD = 'BM' .. le32(122 + 16384) .. CLEAR .. le32(122) .. le32(108) .. le32(64) .. le32(64) .. '\1\0\32\0' .. le32(3) .. le32(16384)
    .. CLEAR:rep(4) .. '\0\0\255\0' .. '\0\255\0\0' .. '\255\0\0\0' .. '\0\0\0\255' .. 'sRGB' .. ('\0'):rep(48)
local function bmp(b, k, turned)                   -- one frame as a 32-bit picture
    local s, p, out = b.s, b.at[k], {HEAD}
    for _ = 1, 64 do
        local runs = s:byte(p); p = p + 1
        local row, w = {}, 0
        for _ = 1, runs do
            local skip, n = s:byte(p, p + 1)
            local d = s:sub(p + 2, p + 1 + n); p = p + 2 + n
            row[#row + 1] = CLEAR:rep(skip)
            row[#row + 1] = ((turned and d:reverse() or d):gsub('.', b.pal))
            w = w + skip + n
        end
        row[#row + 1] = CLEAR:rep(64 - w)
        if turned then for i = 1, math.floor(#row / 2) do row[i], row[#row + 1 - i] = row[#row + 1 - i], row[i] end end
        out[#out + 1] = table.concat(row)
    end
    return table.concat(out)
end
local part = {}
local function turned_frames(look, kind)
    local key = kind .. '_' .. look
    if done[key] ~= nil then return done[key] or nil end
    local what, dir = kind:sub(1, 1), tonumber(kind:sub(2))
    local b = blob(look, what == 'd' and 'd' or 'a')
    if not b then done[key] = false; return nil end
    local first = (((what == 'i' or what == 'd') and 0 or what == 'w' and 1 or b.walks and 2 or 1) * 5 + SIDE[dir]) * 8
    if b.one then first = 0 elseif b.flat then first = SIDE[dir] end
    local out = part[key] or {}                    -- one new picture each time it's asked, or the game would stop for all eight
    part[key] = out
    for j = #out, b.flat and 0 or b.one and b.count - 1 or 7 do
        local path = DRESSED.home(key) .. 'v4_' .. key .. '_' .. b.len .. '_' .. j .. '.tmp'       -- (the length: a redrawn one gets new files)
        if not in_folder(DRESSED.home(key), path:sub(#DRESSED.home(key) + 1)) then
            if not P.may_save() then return nil end
            for _, d in ipairs({windower.addon_path .. 'data/', DIR, DRESSED.home(key)}) do if not windower.dir_exists(d) then windower.create_dir(d) end end
            local good, pic = pcall(bmp, b, first + j, not b.one and (dir == 0 or dir == 1 or dir == 7))
            if not good or #pic ~= 16506 then done[key] = false; return nil end
            local p = windower.ffxi.get_player()
            local mine = path .. '.' .. (p and p.name or tostring(os.clock())):lower()
            local t0 = os.clock()
            local o = io.open(mine, 'wb')
            if not o then done[key] = false; return nil end
            o:write(pic); o:close()
            if not os.rename(mine, path) then os.remove(mine) end      -- (another window made it first)
            P.saved(os.clock() - t0)
            there[DRESSED.home(key)][path:sub(#DRESSED.home(key) + 1)] = true
            out[j + 1] = path
            if j < (b.flat and 0 or b.one and b.count - 1 or 7) then return nil end
        end
        out[j + 1] = path
    end
    done[key], part[key] = out, nil
    return out
end
function P.has(look, kind)
    if DRESSED.mine(look) then return DRESSED.has(look, kind) end
    if kind == 'f' then return index and index['f' .. look .. '_0'] ~= nil end
    if kind:sub(1, 1) == 'd' then return index and index['d' .. look] ~= nil end
    if not (index and index['a' .. look]) then return false end
    return kind:sub(1, 1) ~= 'w' or (blob(look) or {}).walks or false
end
function P.secs(look, kind)
    if DRESSED.mine(look) then return math.max(0.3, DRESSED.secs(look, kind)) end
    local k = kind and kind:sub(1, 1)
    if k == 'b' then return 2.6 end
    if k == 'd' then return NAMES and NAMES.die and NAMES.die[look] or 2 end
    return NAMES and (k == 'w' and NAMES.walk or NAMES.secs)[look] or 2
end
function P.frames(look, kind)
    if DRESSED.mine(look) then return DRESSED.frames(look, kind) end
    if kind ~= 'f' then return turned_frames(look, kind) end
    local out = {}
    local before = checked
    for i = 1, P.FRAMES do
        if checked > before then return nil end      -- (one new one at a time)
        out[i] = file('f' .. look .. '_' .. (i - 1))
        if not out[i] then return nil end
    end
    return out
end
-- where the top of its head is in its picture: how far from the middle, across and up (-), as a part of the picture's size
local tops = {}
function P.top(look, kind)
    local key = look .. kind
    if tops[key] then return tops[key][1], tops[key][2] end
    local what, dir = kind:sub(1, 1), tonumber(kind:sub(2)) or 2
    local b, x, y = not DRESSED.number(look) and blob(look, what == 'd' and 'd' or 'a'), 0, -0.4
    if b then
        local first = (((what == 'w') and 1 or what == 'b' and (b.walks and 2 or 1) or 0) * 5 + SIDE[dir]) * 8
        if b.one then first = 0 elseif b.flat then first = SIDE[dir] end
        local s, high = b.s, 0
        for j = what == 'd' and 7 or 0, (b.one or b.flat) and 0 or 7, 2 do
            local at = b.at[first + j]
            local rows, top = {}, 0
            for row = 1, at and 64 or 0 do         -- (the bottom one first)
                local runs, w, wide, sum = s:byte(at), 0, 0, 0
                at = at + 1
                for _ = 1, runs do
                    local skip, n = s:byte(at, at + 1)
                    at = at + 2 + n
                    sum = sum + (w + skip + n / 2) * n; wide = wide + n; w = w + skip + n
                end
                rows[row] = {wide, sum}
                if wide >= 4 then top = row end    -- (thinner: a horn, a feather)
            end
            if top > high then
                high = top
                local n, at_x = 0, 0
                for row = math.max(1, top - 7), top do n = n + rows[row][1]; at_x = at_x + rows[row][2] end
                x, y = (at_x / n - 32) / 64, (32 - top) / 64
            end
        end
        if not b.one and (dir == 0 or dir == 1 or dir == 7) then x = -x end
    end
    tops[key] = {x, y}
    return x, y
end
-- how it lies there once it's dead
function P.fallen(look)
    if not NAMES then load_all() end
    local l = P.has(look, 'd2') and turned_frames(look, 'd2')
    return l and l[#l] or nil
end
-- a thing (chest, book, moogle): one picture of it, facing that way
function P.thing(look, dir)
    if DRESSED.number(look) then return DRESSED.still(look) end
    if not NAMES then load_all() end
    local l = P.has(look, 'i' .. dir) and (turned_frames(look, 'i' .. dir) or part['i' .. dir .. '_' .. look])
    return l and l[1] or nil
end
return P

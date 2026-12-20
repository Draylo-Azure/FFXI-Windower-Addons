--[[ zonepic.lua - MiniMap: a strip of scenery for the zone you're in, cut from the loading pictures of Bryenne's Tourist addon
     (addons/tourist, by Bryenne of Sylph). None of them are in this addon: with Tourist in its folder (it needn't be loaded) they're read
     from there, a little each frame, and the strip is kept in data/zones. Without it there's a plain banner. ]]
local Z = {W = 435, H = 100, figures = true}
local X0, Y0 = 18, 88                              -- where the strip is in the 512 x 300 picture
local SRC, DIR = windower.windower_path .. 'addons/tourist/data/small/', windower.addon_path .. 'data/zones/'
local floor, char, byte, concat = math.floor, string.char, string.byte, table.concat
local state, job = {}, nil
local FIGS, FX = require('figures'), 262              -- the character in each picture: its outline, counted from here

local LBASE = {3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258}
local LBITS = {0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0}
local DBASE = {1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577}
local DBITS = {0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13}
local ORDER = {16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}
local P2 = {[0] = 1}; for i = 1, 40 do P2[i] = P2[i - 1] * 2 end

local function tree(lens, n)                       -- code lengths (0 to n - 1) -> quick table for codes of up to 9 bits, and one per length for the rest
    local count, nxt, fast, slow = {}, {}, {}, {}
    for i = 0, 15 do count[i] = 0 end
    for i = 0, n - 1 do count[lens[i] or 0] = count[lens[i] or 0] + 1 end
    count[0] = 0
    local code = 0
    for b = 1, 15 do code = (code + count[b - 1]) * 2; nxt[b] = code; slow[b] = {} end
    for s = 0, n - 1 do
        local l = lens[s] or 0
        if l > 0 then
            local c, r = nxt[l], 0
            nxt[l] = c + 1
            for _ = 1, l do r = r * 2 + c % 2; c = floor(c / 2) end        -- (they're stored back to front)
            if l <= 9 then for k = r, 511, P2[l] do fast[k] = s * 16 + l end else slow[l][r] = s end
        end
    end
    return fast, slow
end

-- unpacks (zlib) until there are `need` bytes; pause() now and then
local function inflate(s, need, pause)
    local pos, buf, cnt, out, n = 3, 0, 0, {}, 0
    local function bits(k)
        while cnt < k do buf = buf + (byte(s, pos) or 0) * P2[cnt]; pos = pos + 1; cnt = cnt + 8 end
        local v = buf % P2[k]
        buf = (buf - v) / P2[k]; cnt = cnt - k
        return v
    end
    local function symbol(fast, slow)
        while cnt < 16 do buf = buf + (byte(s, pos) or 0) * P2[cnt]; pos = pos + 1; cnt = cnt + 8 end
        local e = fast[buf % 512]
        if e then
            local l = e % 16
            buf = floor(buf / P2[l]); cnt = cnt - l
            return (e - l) / 16
        end
        for l = 10, 15 do
            local v = slow[l][buf % P2[l]]
            if v then buf = floor(buf / P2[l]); cnt = cnt - l; return v end
        end
        error('bad picture')
    end
    local fl, fs, fd, fds
    local tick = 0
    repeat
        local last, kind = bits(1), bits(2)
        if kind == 0 then
            bits(cnt % 8)
            local len = bits(16); bits(16)
            for _ = 1, len do n = n + 1; out[n] = bits(8) end
            pause()
        else
            local lt, ls, dt, ds
            if kind == 1 then
                if not fl then
                    local l, d = {}, {}
                    for i = 0, 287 do l[i] = i < 144 and 8 or i < 256 and 9 or i < 280 and 7 or 8 end
                    for i = 0, 29 do d[i] = 5 end
                    fl, fs = tree(l, 288); fd, fds = tree(d, 30)
                end
                lt, ls, dt, ds = fl, fs, fd, fds
            else
                local nl, nd, nc = bits(5) + 257, bits(5) + 1, bits(4) + 4
                local cl = {}
                for i = 1, nc do cl[ORDER[i]] = bits(3) end
                local ct, cs = tree(cl, 19)
                local all, i = {}, 0
                while i < nl + nd do
                    local v = symbol(ct, cs)
                    if v < 16 then all[i] = v; i = i + 1
                    else
                        local w, rep = 0, 0
                        if v == 16 then w, rep = all[i - 1], 3 + bits(2) elseif v == 17 then rep = 3 + bits(3) else rep = 11 + bits(7) end
                        for _ = 1, rep do all[i] = w; i = i + 1 end
                    end
                end
                lt, ls = tree(all, nl)
                local d = {}
                for k = 0, nd - 1 do d[k] = all[nl + k] end
                dt, ds = tree(d, nd)
            end
            while true do
                local v = symbol(lt, ls)
                if v < 256 then n = n + 1; out[n] = v
                elseif v == 256 then break
                else
                    v = v - 256
                    local len = LBASE[v] + (LBITS[v] > 0 and bits(LBITS[v]) or 0)
                    local d = symbol(dt, ds) + 1
                    local from = n - (DBASE[d] + (DBITS[d] > 0 and bits(DBITS[d]) or 0))
                    for i = 1, len do out[n + i] = out[from + i] end
                    n = n + len
                    if n >= need then return out end
                end
                tick = tick + 1
                if tick >= 400 then tick = 0; pause() end
            end
        end
    until last == 1 or n >= need
    return out
end

local function le32(n) return char(n % 256, floor(n / 256) % 256, floor(n / 65536) % 256, floor(n / 16777216) % 256) end
-- how far each spot of the strip is from the character (0: on it, -1: on it, at its edge)
local function outline(fig, pause)
    local W, H, far, runs = Z.W, Z.H, {}, fig[5]
    if type(runs) == 'number' then runs = FIGS[runs][5] end
    local y = 0
    for line in runs:gmatch('([^.]*)%.') do
        local row = {}
        for x = 0, W - 1 do row[x] = 99 end
        for a, w in line:gmatch('(%x%x)(%x%x)') do
            a = tonumber(a, 16) + fig[2]
            for x = math.max(0, a), math.min(W - 1, a + tonumber(w, 16) - 1) do row[x] = 0 end
        end
        far[y] = row; y = y + 1
    end
    local from = math.max(1, fig[3] - 60)
    for y = 0, H - 1 do                            -- there and back: each spot looks at the ones before it
        local row, up = far[y], far[y - 1]
        for x = from, W - 1 do
            local d = row[x]
            if d > 0 then
                if row[x - 1] + 1 < d then d = row[x - 1] + 1 end
                if up then if up[x] + 1 < d then d = up[x] + 1 end; if up[x - 1] + 1.4 < d then d = up[x - 1] + 1.4 end end
                row[x] = d
            end
        end
        if y % 10 == 0 then pause() end
    end
    for y = H - 1, 0, -1 do
        local row, dn = far[y], far[y + 1]
        for x = W - 2, from, -1 do
            local d = row[x]
            if d > 0 then
                if row[x + 1] + 1 < d then d = row[x + 1] + 1 end
                if dn then if dn[x] + 1 < d then d = dn[x] + 1 end; if dn[x + 1] + 1.4 < d then d = dn[x + 1] + 1.4 end end
                row[x] = d
            end
        end
        if y % 10 == 0 then pause() end
    end
    return far
end

local function cut(src, path, pause, fig)
    local f = assert(io.open(src, 'rb'))
    local s = f:read('*a'); f:close()
    local function be(i) local a, b, c, d = byte(s, i, i + 3); return ((a * 256 + b) * 256 + c) * 256 + d end
    assert(s:sub(2, 4) == 'PNG' and be(17) == 512 and be(21) == 300 and byte(s, 25) == 8 and byte(s, 29) == 0)
    local ch = ({[2] = 3, [6] = 4})[byte(s, 26)] or error('kind')
    local parts, i = {}, 9
    while i < #s do
        local len, what = be(i), s:sub(i + 4, i + 7)
        if what == 'IDAT' then parts[#parts + 1] = s:sub(i + 8, i + 7 + len) end
        i = i + 12 + len
    end
    local stride, rows = 512 * ch, math.min(300, math.max(Y0, fig and fig[1] or 0) + Z.H)
    local o = inflate(concat(parts), rows * (stride + 1), pause)
    for y = 0, rows - 1 do                         -- PNG stores each line as the difference from its neighbours
        local at = y * (stride + 1) + 1
        local t, up = o[at], at - stride - 1
        if t == 1 then for x = at + 1 + ch, at + stride do o[x] = (o[x] + o[x - ch]) % 256 end
        elseif t == 2 then if y > 0 then for x = at + 1, at + stride do o[x] = (o[x] + o[x - stride - 1]) % 256 end end
        elseif t == 3 then
            for x = at + 1, at + stride do o[x] = (o[x] + floor(((x > at + ch and o[x - ch] or 0) + (y > 0 and o[x - stride - 1] or 0)) / 2)) % 256 end
        elseif t == 4 then
            for x = at + 1, at + stride do
                local a, b, c = x > at + ch and o[x - ch] or 0, y > 0 and o[x - stride - 1] or 0, x > at + ch and y > 0 and o[x - stride - 1 - ch] or 0
                local pa, pb, pc = b - c, a - c, a + b - c - c
                if pa < 0 then pa = -pa end; if pb < 0 then pb = -pb end; if pc < 0 then pc = -pc end
                o[x] = (o[x] + (pa <= pb and pa <= pc and a or pb <= pc and b or c)) % 256
            end
        end
        if y % 3 == 0 then pause() end
    end
    local W, H, CUT = Z.W, Z.H, 14
    local far, ends = fig and outline(fig, pause), fig and fig[4] or Z.W
    local size = W * H * 4
    local out = {'BM' .. le32(122 + size) .. le32(0) .. le32(122) .. le32(108) .. le32(W) .. le32(H) .. '\1\0\32\0' .. le32(3) .. le32(size) .. ('\0'):rep(16)
        .. '\0\0\255\0' .. '\0\255\0\0' .. '\255\0\0\0' .. '\0\0\0\255' .. 'sRGB' .. ('\0'):rep(48)}
    for y = H - 1, 0, -1 do
        local line, at = {}, (Y0 + y) * (stride + 1) + 1 + X0 * ch
        local m = 1 - 0.42 * math.exp(-((y - H * 0.5) / (H * 0.27)) ^ 2)          -- darker across the middle, where the name goes
        local e = math.min(y, H - 1 - y)
        local near, fat = far and far[y], fig and fig[1] + y < 300 and (fig[1] + y) * (stride + 1) + 1 + (FX - fig[2]) * ch
        for x = 0, W - 1 do
            local k = at + (x < ends and x or 2 * ends - 1 - x) * ch            -- (the character is in the scenery too, further down: the scenery turned round covers that)
            local side = math.min(x, W - 1 - x)
            local a = side + e < CUT and 0 or 255  -- the corners are cut off
            line[x + 1] = a == 0 and '\0\0\0\0' or nil
            if not line[x + 1] then
                local m, d = m, near and near[x] or 99
                if d < 7 and d > 0 then m = m * (0.45 + 0.55 * d / 7) end                -- a shadow round it
                local r, g, b = o[k + 1] * m, o[k + 2] * m, o[k + 3] * m
                if d == 0 and fat then
                    local q = fat + x * ch
                    local up, dn = far[y - 1], far[y + 1]
                    local e = (near[x - 1] ~= 0 or near[x + 1] ~= 0 or up and up[x] ~= 0 or dn and dn[x] ~= 0) and 0.65 or 1          -- (softer at its edge)
                    r, g, b = r + (o[q + 1] - r) * e, g + (o[q + 2] - g) * e, b + (o[q + 3] - b) * e
                end
                line[x + 1] = char(floor(b), floor(g), floor(r), 255)
            end
        end
        out[#out + 1] = concat(line)
        if y % 4 == 0 then pause() end
    end
    -- several game windows may want the same one at once: each writes its own file, and the first one there wins
    for _, d in ipairs({windower.addon_path .. 'data/', DIR}) do if not windower.dir_exists(d) then windower.create_dir(d) end end
    local p = windower.ffxi.get_player()
    local mine = path .. '.' .. (p and p.name or tostring(os.clock())):lower() .. '.tmp'
    f = assert(io.open(mine, 'wb'))
    f:write(concat(out)); f:close()
    os.rename(mine, path); os.remove(mine)
end

function Z.forget() state = {} end              -- (the character was turned on or off)
-- how much of the strip is free for the name (0 to 1)
function Z.room(zone) return Z.figures and state[zone] and FIGS[zone] and math.max(0.45, (FIGS[zone][3] - 4) / Z.W) or 1 end
-- the strip for a zone: its path, or nil (none, or still being cut)
function Z.path(zone)
    if not zone then return nil end
    local st = state[zone]
    if st ~= nil then return st or nil end
    state[zone] = false
    local src = SRC .. zone .. '.png'
    local f = io.open(src, 'rb')
    if not f then return nil end
    local path = DIR .. (Z.figures and FIGS[zone] and 'b2_' or 'b1_') .. zone .. '_' .. f:seek('end') .. '.bmp'
    f:close()
    f = io.open(path, 'rb')
    local whole = f and f:seek('end') == 122 + Z.W * Z.H * 4
    if f then f:close() end
    if whole then state[zone] = path; return path end
    job = {zone = zone, path = path, co = coroutine.create(function(pause) cut(src, path, pause, Z.figures and FIGS[zone]) end)}
    return nil
end
-- works on it for about this many seconds; true when one just got done
function Z.work(secs)
    if not job then return false end
    local till = os.clock() + secs
    local ok
    if not job.going then
        job.going = true; job.till = till
        local j = job
        ok = coroutine.resume(job.co, function() if os.clock() >= j.till then coroutine.yield() end end)
    else job.till = till; ok = coroutine.resume(job.co) end
    if coroutine.status(job.co) ~= 'dead' then return false end
    local j = job; job = nil
    if ok then state[j.zone] = j.path end
    return ok
end
return Z

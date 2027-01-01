--[[
    mapdat - the map pictures for MiniMap.
    Reads the same map files the game does: your XIPivot map packs first, then the game's own, and cuts the
    part being looked at into small pictures Windower can show. Nothing in the game or the packs is changed.

    The pieces go in this addon's data/maps folder and are
    shared by all your windows: a piece is written under this window's own name first and then renamed, so two
    windows can never spoil each other's. The 40 maps used last are kept.
]]
local M = {}
local floor, min, max = math.floor, math.min, math.max
local sub, byte, char, concat = string.sub, string.byte, string.char, table.concat

local GAME = (windower.ffxi_path or ''):gsub('\\', '/'):gsub('/*$', '/')
local PIVOT = (windower.windower_path or windower.addon_path .. '../../'):gsub('\\', '/'):gsub('/*$', '/') .. 'addons/XIPivot/data/'
-- In the addon's own data/maps folder: Windower doesn't show pictures from the PC's temp folder (they come out white).
-- Everything in there is named .tmp, which Windower shows just the same and OneDrive leaves alone.
-- Each map has a folder of its own: on Linux (Wine) a new file in a folder with thousands of others is slow to make, as Wine goes through
-- every name there first. (data/maps, where they all were before, is emptied a little at a time: sweep.lua.)
local CACHE = windower.addon_path .. 'data/pieces/'
local TEMP = (os.getenv('TEMP') or os.getenv('TMP') or ''):gsub('/', '\\'):gsub('\\*$', '') .. '\\mmp_'
local OLD = {TEMP, windower.addon_path .. 'data/maps/mmp_'}         -- where versions 1.2 to 1.4 put them, to clear up
local KEEP = 40
local BACK = {26, 22, 16}                 -- shows through the map's torn edges
function M.step(_, fn, ...) return fn(...) end    -- the addon puts its log in here
M.who = 'x'                               -- this window's name, for the temporary files

local function u16(s, i) local a, b = byte(s, i, i + 1); return a + b * 256 end
local function u32(s, i) local a, b, c, d = byte(s, i, i + 3); return a + b * 256 + c * 65536 + d * 16777216 end
local function le32(n) return char(n % 256, floor(n / 256) % 256, floor(n / 65536) % 256, floor(n / 16777216) % 256) end

---------------------------------------------------------------- which file
local vtable, ftable
local function rom_path(id)
    if not vtable then
        local f = io.open(GAME .. 'VTABLE.DAT', 'rb'); vtable = f and f:read('*a') or ''; if f then f:close() end
        f = io.open(GAME .. 'FTABLE.DAT', 'rb'); ftable = f and f:read('*a') or ''; if f then f:close() end
    end
    local v = byte(vtable, id + 1)
    if not v or v == 0 or #ftable < id * 2 + 2 then return nil end
    local n = u16(ftable, id * 2 + 1)
    return ('ROM%s/%d/%d.DAT'):format(v == 1 and '' or v, floor(n / 128), n % 128)
end

M.NEW = 'remapster-maps'
function M.packs()                        -- the overlays XIPivot is set to use, in its order
    if M.pack_list then return M.pack_list end
    local out = {}
    local f = io.open(PIVOT .. 'settings.xml', 'r')
    local t = f and f:read('*a') or ''
    if f then f:close() end
    for name in (t:match('<overlays>(.-)</overlays>') or ''):gmatch('[^,]+') do
        name = name:gsub('^%s+', ''):gsub('%s+$', '')
        if name ~= '' then out[#out + 1] = name end
    end
    -- Remapster's new maps (January 2027, github.com/Remapster/Remapster) are there as soon as their folder is, also when XIPivot isn't set to
    -- show them in the game's own map window
    local new = false
    for _, n in ipairs(out) do if n:lower() == M.NEW then new = true end end
    if not new and windower.dir_exists(PIVOT .. 'DATs/' .. M.NEW) then out[#out + 1] = M.NEW; new = true end
    M.has_new = new
    M.pack_list = out
    return out
end

-- the picture inside a map file: its size and kind, or nil if it isn't one this can read
local function open_map(path, name, from)            -- from: where in the file the picture starts
    local f = io.open(path, 'rb')
    if not f then return nil end
    local o = from or 0
    for _ = 1, 40 do
        f:seek('set', o)
        local h = f:read(80)
        if not h or #h < 16 then break end
        local v = u32(h, 5)
        local size = (floor(v / 128) % 524288) * 16
        if v % 128 == 0x20 and #h >= 73 then
            local flag = byte(h, 17)
            local w, ht, bpp = u32(h, 38), u32(h, 42), u16(h, 48)
            local S = {f = f, name = name, w = w, h = ht, path = path}
            if w ~= ht or w < 256 or w > 4096 then break end
            if flag == 0xA1 then
                local kind = sub(h, 74, 77)
                S.kind = kind == '3TXD' and 'dxt' or kind == '5TXD' and 'dxt' or kind == '1TXD' and 'dxt1' or nil
                S.at = o + 16 + 57 + 12
            elseif (flag == 0xB1 or flag == 0x91 or flag == 0x01 or flag == 0x81) and bpp == 8 then
                S.kind = 'pal'
                S.at = o + 16 + 57 + (flag == 0xB1 and 4 or 0)
            end
            if S.kind then
                f:seek('end'); S.bytes = f:seek()
                return S
            end
            break
        end
        if size == 0 then break end
        o = o + size
    end
    f:close()
    return nil
end

-- a number from bytes all through a picture: a new picture the same size isn't mistaken for the old one
local function signature(path, bytes)
    local sig, f = 0, io.open(path, 'rb')
    if f then
        for k = 0, 255 do
            f:seek('set', (16 + floor((bytes - 16) * k / 256) + k * 1237 % 8000) % (bytes - 64))      -- (stepped across, or it would only ever see the map's left edge)
            for c in (f:read(64) or ''):gmatch('.') do sig = (sig * 31 + c:byte()) % 1000003 end
        end
        f:close()
    end
    return sig
end
-- every version of a map there is (packs, then the game's), the sharpest first
function M.sources(id)
    if type(id) == 'string' then                  -- a map MiniMap drew itself (ownmap.lua)
        local file, from = id:match('^(.+)#(%d+)$')      -- (one of several pictures kept in one file: navmaps.lua)
        file, from = windower.addon_path .. (id:find('^own/') and 'data/' or '') .. (file or id), tonumber(from) or 0
        local s = open_map(file, 'Own', from)     -- (drawn as you go in data/, the ones that come with MiniMap in maps/)
        if not s then return {} end
        s.order, s.rel, s.own = 1, id, true
        -- (a few bytes from all through the picture in the name too: a new picture the same size isn't mistaken for the old one)
        local sig, f = 0, io.open(file, 'rb')
        local long = file:find('%.bin$') and 263248 or s.bytes
        if f then
            for k = 0, 63 do
                f:seek('set', from + 16 + floor((long - 16) * k / 64))
                for c in (f:read(64) or ''):gmatch('.') do sig = (sig * 31 + c:byte()) % 1000003 end
            end
            f:close()
        end
        s.dir = CACHE .. ('Own_' .. id .. '_' .. s.bytes .. '_' .. sig):gsub('%.dat', ''):gsub('[^%w]', '_') .. '/'
        return {s}
    end
    local rel = rom_path(id)
    if not rel then return {} end
    local out = {}
    for i, p in ipairs(M.packs()) do
        local s = open_map(PIVOT .. 'DATs/' .. p .. '/' .. rel, p)
        if s then s.order = i; out[#out + 1] = s end
    end
    local g = open_map(GAME .. rel, 'Game')
    if g then g.order = 99; out[#out + 1] = g end
    table.sort(out, function(a, b) if a.w ~= b.w then return a.w > b.w end return a.order < b.order end)
    for _, s in ipairs(out) do
        s.rel, s.id = rel, id
        s.dir = CACHE .. (s.name .. '_' .. rel .. '_' .. s.bytes):gsub('%.DAT', ''):gsub('[^%w]', '_') .. '/'
    end
    -- a map painted for MiniMap (painted/<map file>.dat), first in the list. No id: Clearer Paths leaves it alone
    local file = 'painted/' .. id .. '.dat'
    local p = open_map(windower.addon_path .. file, 'Painted')
    if p then
        p.rel, p.painted, p.order = file, true, 0
        p.dir = CACHE .. ('Painted_' .. id .. '_' .. p.bytes .. '_' .. signature(p.path, p.bytes)):gsub('[^%w]', '_') .. '/'
        table.insert(out, 1, p)
    end
    return out
end
function M.close(list) for _, s in ipairs(list or {}) do if s.f then s.f:close(); s.f = nil end end end

---------------------------------------------------------------- reading colours
local function prepare(S)
    if S.ready then return end
    S.ready = true
    if S.kind == 'pal' then
        S.f:seek('set', S.at)
        local p = S.f:read(1024) or ''
        S.R, S.G, S.B, S.three = {}, {}, {}, {}
        for i = 0, 255 do
            local b, g, r, a = byte(p, i * 4 + 1, i * 4 + 4)
            b, g, r, a = b or 0, g or 0, r or 0, min(1, (a or 128) / 128)      -- 128 is solid in this game
            r, g, b = floor(r * a + BACK[1] * (1 - a)), floor(g * a + BACK[2] * (1 - a)), floor(b * a + BACK[3] * (1 - a))
            S.R[i], S.G[i], S.B[i] = r, g, b
            S.three[char(i)] = char(b, g, r, 255)
        end
        S.at = S.at + 1024
    else
        S.col, S.alpha = {}, {}
    end
end

local function alpha_of(S, s)             -- how solid a 4 x 4 block is (0 to 1)
    local a = S.alpha[s]
    if not a then
        if S.kind == 'dxt1' then a = 1
        else
            local t = 0
            for i = 1, 8 do local b = byte(s, i); t = t + b % 16 + floor(b / 16) end
            a = min(1, t / 16 * 17 / 128)
        end
        S.alpha[s] = a
    end
    return a
end

-- the four colours of a block, worked out once per different block heading
local function colours(S, head, a)
    local key = a >= 1 and head or head .. floor(a * 16)
    local c = S.col[key]
    if c then return c end
    local c0, c1 = u16(head, 1), u16(head, 3)
    local r0, g0, b0 = floor(c0 / 2048) * 255 / 31, floor(c0 / 32) % 64 * 255 / 63, c0 % 32 * 255 / 31
    local r1, g1, b1 = floor(c1 / 2048) * 255 / 31, floor(c1 / 32) % 64 * 255 / 63, c1 % 32 * 255 / 31
    c = {}
    for i = 0, 3 do
        local t = i == 0 and 0 or i == 1 and 1 or (i - 1) / 3
        local r, g, b = r0 + (r1 - r0) * t, g0 + (g1 - g0) * t, b0 + (b1 - b0) * t
        r, g, b = r * a + BACK[1] * (1 - a), g * a + BACK[2] * (1 - a), b * a + BACK[3] * (1 - a)
        c[i] = {r, g, b, char(floor(b + 0.5), floor(g + 0.5), floor(r + 0.5), 255)}
    end
    S.ncol = (S.ncol or 0) + 1
    if S.ncol > 30000 then S.col, S.ncol = {}, 0 end
    S.col[key] = c
    return c
end

-- 32-bit, with the same heading as the icon pictures the other addons make (known to show in Windower)
local function bmp(n, rows)               -- rows: bottom one first, 4 bytes a pixel
    local size, none = n * n * 4, ('\0'):rep(4)
    return 'BM' .. le32(122 + size) .. none .. le32(122) .. le32(108) .. le32(n) .. le32(n) .. '\1\0\32\0' .. le32(3) .. le32(size)
        .. none .. none .. none .. none .. '\0\0\255\0' .. '\0\255\0\0' .. '\255\0\0\0' .. '\0\0\0\255'
        .. 'sRGB' .. ('\0'):rep(48) .. concat(rows)
end

-- The map's own colour around a spot (map units, in a ring rx by ry): the middle one of a dozen looks, so a wall or a letter doesn't count
function M.tone(S, ux, uy, rx, ry)
    local ok, c = pcall(function()
        prepare(S)
        local q, l = S.w / 512, {}
        for k = 0, 11 do
            local x = floor((ux + rx * math.cos(k * 0.5236)) * q); local y = floor((uy + ry * math.sin(k * 0.5236)) * q)
            if x >= 0 and y >= 0 and x < S.w and y < S.h then
                local r, g, b
                if S.kind == 'pal' then
                    S.f:seek('set', S.at + (S.h - 1 - y) * S.w + x)
                    local p = byte(S.f:read(1)); r, g, b = S.R[p], S.G[p], S.B[p]
                else
                    local bs = S.kind == 'dxt1' and 8 or 16
                    S.f:seek('set', S.at + (floor(y / 4) * S.w / 4 + floor(x / 4)) * bs + bs - 8)
                    local a = colours(S, S.f:read(4), 1)
                    r, g, b = (a[0][1] + a[1][1]) / 2, (a[0][2] + a[1][2]) / 2, (a[0][3] + a[1][3]) / 2
                end
                l[#l + 1] = {floor(r), floor(g), floor(b)}
            end
        end
        table.sort(l, function(a, b) return a[1] + a[2] + a[3] > b[1] + b[2] + b[3] end)
        return l[floor(#l * 0.4) + 1]
    end)
    return ok and c or {236, 208, 148}
end
-- One square piece: U map units wide at column tx, row ty, with r pixels per map unit.
-- pause() is called now and then so a long job never holds up the game.
-- (5.48) Remapster's new maps have home points, guides and so on printed on them. Where MiniMap shows its own, which move, the printed ones are
-- painted over with your map's own paper, as the pieces are cut (newprint.lua says where). Your map files stay as they are.
M.plain = false
local GONE
function M.gone(S, U, tx, ty)                      -- the bits that fall in this piece, or nil
    if not M.plain or S.name:lower() ~= M.NEW or S.w ~= 2048 then return nil end
    if GONE == nil then local ok, t = pcall(require, 'newprint'); GONE = ok and type(t) == 'table' and t.gone or {} end
    local l = GONE[S.rel]
    if type(l) == 'string' then
        local t = {}
        for x, y, w, h, o in l:gmatch('(%d+):(%d+):(%d+):(%d+):(%d+)') do t[#t + 1] = {x = tonumber(x), y = tonumber(y), w = tonumber(w), h = tonumber(h), at = tonumber(o)} end
        GONE[S.rel] = t; l = t
    end
    local out
    for _, b in ipairs(l or {}) do
        if b.x < (tx + 1) * U and b.x + b.w > tx * U and b.y < (ty + 1) * U and b.y + b.h > ty * U then out = out or {}; out[#out + 1] = b end
    end
    return out
end
-- painted over with the paper's own colour, taken from your map round about, with a little grain
local function paint_over(S, rows, n, r, U, tx, ty, list, pause)
    for _, b in ipairs(list) do
        local cx, cy, rx, ry = b.x + b.w / 2, b.y + b.h / 2, b.w / 2 - 0.9, b.h / 2 - 0.9
        if not b.tones then
            local all = M.tone(S, cx, cy, rx + 1.5, ry + 1.5)
            b.tones = {}
            for i, p in ipairs({{-rx - 2, 0, 1.2, ry * 0.5}, {rx + 2, 0, 1.2, ry * 0.5}, {0, -ry - 2, rx * 0.5, 1.2}, {0, ry + 2, rx * 0.5, 1.2}}) do
                local c = M.tone(S, cx + p[1], cy + p[2], p[3], p[4])
                b.tones[i] = math.abs(c[1] - all[1]) + math.abs(c[2] - all[2]) + math.abs(c[3] - all[3]) < 60 and c or all      -- (not another icon's, or a sign's)
            end
        end
        local T = b.tones
        local x0, x1 = max(0, b.x * r - tx * n), min(n, (b.x + b.w) * r - tx * n)
        for y = max(0, b.y * r - ty * n), min(n, (b.y + b.h) * r - ty * n) - 1 do
            local i, out = n - y, {}
            local row = rows[i]
            local v = ((y + 0.5 + ty * n) / r - cy) / ry
            for x = x0, x1 - 1 do
                local u = ((x + 0.5 + tx * n) / r - cx) / rx
                local d = math.abs(u) ^ 2.4 + math.abs(v) ^ 2.4
                if d >= 1 then out[#out + 1] = sub(row, x * 4 + 1, x * 4 + 4)
                else
                    local w1, w2, w3, w4 = 1 / (1.15 + u) ^ 2, 1 / (1.15 - u) ^ 2, 1 / (1.15 + v) ^ 2, 1 / (1.15 - v) ^ 2
                    local w = w1 + w2 + w3 + w4
                    local X, Y = x + tx * n, y + ty * n
                    local g = ((X * 7919 + Y * 104729 + X * Y * 31) % 17 - 8) * 0.6 + 4 * math.sin(X * 0.21 / r * 4 + 1.3 * math.sin(Y * 0.17 / r * 4))
                    local cr, cg, cb = (T[1][1] * w1 + T[2][1] * w2 + T[3][1] * w3 + T[4][1] * w4) / w + g, (T[1][2] * w1 + T[2][2] * w2 + T[3][2] * w3 + T[4][2] * w4) / w + g,
                        (T[1][3] * w1 + T[2][3] * w2 + T[3][3] * w3 + T[4][3] * w4) / w + g
                    if d > 0.72 then               -- its edge, blended into the map
                        local k = (1 - d) / 0.28
                        local pb, pg, pr = byte(row, x * 4 + 1, x * 4 + 3)
                        cr, cg, cb = pr + (cr - pr) * k, pg + (cg - pg) * k, pb + (cb - pb) * k
                    end
                    out[#out + 1] = char(max(0, min(255, floor(cb))), max(0, min(255, floor(cg))), max(0, min(255, floor(cr))), 255)
                end
            end
            rows[i] = sub(row, 1, x0 * 4) .. concat(out) .. sub(row, x1 * 4 + 1)
            if y % 8 == 0 then pause() end
        end
    end
end
local function cut(S, r, U, tx, ty, pause, mask, gone)
    prepare(S)
    local q = S.w / 512
    local grow, wanted = 1, r                 -- a picture of MiniMap's own drawn bigger than it is, so a piece is never tiny
    if r > q then grow, r = r / q, q end
    local st = floor(q / r + 0.5)             -- picture pixels that go into one of ours
    local n = U * r                           -- ours, across
    local x0, y0, span = tx * U * q, ty * U * q, U * q
    local rows = {}
    local f = S.f
    if S.kind == 'pal' then                   -- stored bottom row first, as a BMP is
        local R, G, B = S.R, S.G, S.B
        for oy = n - 1, 0, -1 do
            local lines = {}
            for k = 0, st - 1 do
                f:seek('set', S.at + (S.h - 1 - (y0 + oy * st + k)) * S.w + x0)
                lines[k] = f:read(span) or ''
            end
            if st == 1 then rows[#rows + 1] = (lines[0]:gsub('.', S.three))
            else
                local out, d = {}, 1 / (st * 4 / 2)
                -- 4 across by every other line is plenty to keep thin lines, and half the work
                local step = st == 4 and 2 or 1
                d = 1 / (st * (st / step))
                for ox = 0, n - 1 do
                    local rr, gg, bb = 0, 0, 0
                    for k = 0, st - 1, step do
                        local a = ox * st + 1
                        if st == 2 then
                            local p1, p2 = byte(lines[k], a, a + 1); p1, p2 = p1 or 0, p2 or 0
                            rr, gg, bb = rr + R[p1] + R[p2], gg + G[p1] + G[p2], bb + B[p1] + B[p2]
                        else
                            local p1, p2, p3, p4 = byte(lines[k + (ox % 2)], a, a + 3); p1, p2, p3, p4 = p1 or 0, p2 or 0, p3 or 0, p4 or 0
                            rr = rr + R[p1] + R[p2] + R[p3] + R[p4]
                            gg = gg + G[p1] + G[p2] + G[p3] + G[p4]
                            bb = bb + B[p1] + B[p2] + B[p3] + B[p4]
                        end
                    end
                    out[ox + 1] = char(floor(bb * d), floor(gg * d), floor(rr * d), 255)
                end
                rows[#rows + 1] = concat(out)
            end
            if oy % 4 == 0 then pause() end
        end
    else
        local bs = S.kind == 'dxt1' and 8 or 16
        local bw = S.w / 4
        local per = 4 / st                    -- our pixels across one 4 x 4 block (4, 2 or 1)
        local nb = n / per
        for by = nb - 1, 0, -1 do
            f:seek('set', S.at + ((y0 / 4 + by) * bw + x0 / 4) * bs)
            local line = f:read(nb * bs) or ''
            if #line < nb * bs then line = line .. ('\0'):rep(nb * bs - #line) end
            local out = {}
            for i = 1, per do out[i] = {} end
            for bx = 0, nb - 1 do
                local p = bx * bs + 1
                local a = bs == 8 and 1 or alpha_of(S, sub(line, p, p + 7))
                if bs == 16 then p = p + 8 end
                local c = colours(S, sub(line, p, p + 3), a)
                local i1, i2, i3, i4 = byte(line, p + 4, p + 7)
                if per == 4 then
                    local s0 = {[0] = c[0][4], c[1][4], c[2][4], c[3][4]}
                    local k = 4 * bx
                    local o1, o2, o3, o4 = out[1], out[2], out[3], out[4]
                    for j = 1, 4 do
                        o1[k + j] = s0[i1 % 4]; i1 = floor(i1 / 4)
                        o2[k + j] = s0[i2 % 4]; i2 = floor(i2 / 4)
                        o3[k + j] = s0[i3 % 4]; i3 = floor(i3 / 4)
                        o4[k + j] = s0[i4 % 4]; i4 = floor(i4 / 4)
                    end
                elseif per == 2 then
                    for half = 1, 2 do
                        local u, v = half == 1 and i1 or i3, half == 1 and i2 or i4
                        for j = 1, 2 do
                            local A, B2, C, D = c[u % 4], c[floor(u / 4) % 4], c[v % 4], c[floor(v / 4) % 4]
                            u, v = floor(u / 16), floor(v / 16)
                            out[half][2 * bx + j] = char(floor((A[3] + B2[3] + C[3] + D[3]) / 4), floor((A[2] + B2[2] + C[2] + D[2]) / 4), floor((A[1] + B2[1] + C[1] + D[1]) / 4), 255)
                        end
                    end
                else
                    local cnt = {[0] = 0, 0, 0, 0}
                    for _, v in ipairs({i1, i2, i3, i4}) do
                        for _ = 1, 4 do cnt[v % 4] = cnt[v % 4] + 1; v = floor(v / 4) end
                    end
                    local rr, gg, bb = 0, 0, 0
                    for j = 0, 3 do local m, cc = cnt[j], c[j]; rr, gg, bb = rr + cc[1] * m, gg + cc[2] * m, bb + cc[3] * m end
                    out[1][bx + 1] = char(floor(bb / 16), floor(gg / 16), floor(rr / 16), 255)
                end
            end
            for i = per, 1, -1 do rows[#rows + 1] = concat(out[i]) end
            if by % 2 == 0 then pause() end
        end
    end
    if grow > 1 then
        local big, k = {}, grow
        for _, row in ipairs(rows) do
            local wide = row:gsub('....', function(p) return p:rep(k) end)
            for _ = 1, k do big[#big + 1] = wide end
        end
        rows, r, n = big, wanted, U * wanted
    end
    if gone and (r == 4 or r == 2 or r == 1) then paint_over(S, rows, n, r, U, tx, ty, gone, pause) end
    local W = M.walk(S)
    if W then                                 -- rows[1] is the bottom one
        local k = W.res / 512
        for i = 1, n do
            local oy = n - i                      -- our row, from the top
            rows[i] = M.walk_row(W, W.rows[floor((ty * U + (oy + 0.5) / r) * k)], rows[i], n, tx * U, r)
        end
    end
    if mask then                              -- along the edge of a round (or other) map: clear what's outside
        for i = 1, n do
            local k = mask.rows[n - i]
            local a, b = k[1], k[2]
            rows[i] = b <= a and ('\0'):rep(n * 4) or ('\0'):rep(a * 4) .. sub(rows[i], a * 4 + 1, b * 4) .. ('\0'):rep((n - b) * 4)
        end
    end
    return bmp(n, rows)
end
M.cut = cut
M.bmp = bmp

---------------------------------------------------------------- pieces on disk
local made, noted = {}, {}                -- pieces known to be there, maps already noted as used
local absent = {}                        -- pieces that weren't there when last looked: the disk isn't asked again for 2 seconds
local listed = {}                        -- maps whose list has been read: what's not on it isn't there, and the disk isn't asked
local function exists(p, now, dir)
    if made[p] then return true end
    if not now and dir and listed[dir] then return false end
    if not now and absent[p] and os.clock() - absent[p] < 2 then return false end
    local f = io.open(p, 'rb')
    if f then f:close(); made[p] = true; absent[p] = nil; return true end
    absent[p] = os.clock()
    return false
end
-- what there is: mm_maps.tmp has a line for each time a map was used, and each map has a list of its pieces
local function add_line(p, l) local f = io.open(p, 'a'); if f then f:write(l .. '\n'); f:close() end end
local function wipe(dir, ext)
    if M.write_lists then M.write_lists() end
    ext = ext or 'tmp'                    -- only ever the pieces named in our own list
    local f = io.open(dir .. 'list.' .. ext, 'r')
    if not f then return end
    local names = f:read('*a'); f:close()
    for n in names:gmatch('[%w_]+%.%a+') do os.remove(dir .. n) end
    os.remove(dir .. 'list.' .. ext)
end
local function maps_kept(base, ext)
    local last, all = {}, {}
    local f = io.open((base or CACHE) .. 'maps.' .. (ext or 'tmp'), 'r')
    for l in (f and f:read('*a') or ''):gmatch('[^\n]+') do
        local t, d = l:match('^(%d+) ([%w_]+)$')
        if t then last[d] = max(last[d] or 0, tonumber(t)) end
    end
    if f then f:close() end
    for d, t in pairs(last) do all[#all + 1] = {d = d, t = t} end
    table.sort(all, function(a, b) return a.t > b.t end)
    return all
end
local function tidy()
    for _, base in ipairs(OLD) do
        local old = maps_kept(base, 'txt')
        for _, m in ipairs(old) do wipe(base .. m.d, 'txt') end
        if #old > 0 then os.remove(base .. 'maps.txt') end
        for _, n in ipairs({'test.bmp', 'test.tmp', 'test2.bmp'}) do os.remove(base .. n) end
    end
    local all = maps_kept()
    if #all <= KEEP then return end
    for i = KEEP + 1, #all do wipe(CACHE .. all[i].d .. '/') end
    local f = io.open(CACHE .. 'maps.tmp', 'w')
    if f then for i = 1, KEEP do f:write(all[i].t .. ' ' .. all[i].d .. '\n') end f:close() end
end
function M.clear()
    for _, m in ipairs(maps_kept()) do wipe(CACHE .. m.d .. '/') end
    os.remove(CACHE .. 'maps.tmp')
    made, noted, absent, listed = {}, {}, {}, {}
end
-- Looking for each piece by opening it is slow on some PCs (a virus scanner looks at every file that's opened), and there are a hundred of them
local function read_list(S)
    if listed[S.dir] then return end
    listed[S.dir] = true
    local f = io.open(S.dir .. 'list.tmp', 'r')
    if not f then return end
    local t = f:read('*a'); f:close()
    local first
    for n in t:gmatch('[%w_]+%.%a+') do first = first or n; made[S.dir .. n] = true end
    if first then                         -- (the folder was emptied by hand: start again)
        local q = io.open(S.dir .. first, 'rb')
        if q then q:close() else
            for n in t:gmatch('[%w_]+%.%a+') do made[S.dir .. n] = nil end
            os.remove(S.dir .. 'list.tmp')
        end
    end
end
function M.used(S)                        -- this map is being looked at now
    if noted[S.dir] then return end
    noted[S.dir] = true
    read_list(S)
    M.step('folder', function()
        for _, d in ipairs({windower.addon_path .. 'data', windower.addon_path .. 'data/maps/', CACHE, S.dir}) do
            if not windower.dir_exists(d) then windower.create_dir(d) end
        end
    end)
    add_line(CACHE .. 'maps.tmp', os.time() .. ' ' .. S.dir:sub(#CACHE + 1, -2))
    if not M.tidied then M.tidied = true; M.step('tidy', tidy) end
end

-- The finest detail worth cutting for this many screen pixels per map unit
function M.detail(S, ppu)
    local q = floor(S.w / 512)
    if S.own then q = 4 end                   -- (MiniMap's own pictures are drawn bigger when zoomed in)
    local r = 1
    while r < q and r < ppu * 0.8 do r = r * 2 end
    return min(r, max(1, q))
end

---------------------------------------------------------------- clearer paths
-- For a few maps where it's hard to tell the ground you can walk on (Abyssea - Attohwa): walk/<map file>.wlk says, for 4 x 4
-- pixels a map unit, what's ground (left as it is), the edge just off it (darkened most) and the rest (darkened).
-- Made from the zone's walking map (nav), see src/walkmask.py.
M.walk_on = true
local walks = {}
local DARK1, DARK2 = {}, {}
for i = 0, 255 do DARK1[char(i)] = char(i == 255 and 255 or floor(i * 0.55)); DARK2[char(i)] = char(i == 255 and 255 or floor(i * 0.3)) end
function M.has_walk(S)
    local f = S and S.id and io.open(windower.addon_path .. 'walk/' .. S.id .. '.wlk', 'rb')
    if f then f:close() end
    return f and true or false
end
function M.walk(S)
    if not M.walk_on or not S.id then return nil end
    local w = walks[S.id]
    if w == nil then
        w = false
        local f = io.open(windower.addon_path .. 'walk/' .. S.id .. '.wlk', 'rb')
        local d = f and f:read('*a') or ''
        if f then f:close() end
        if sub(d, 1, 4) == 'MMW1' then
            local res, at, rows = u16(d, 5), 7, {}
            for y = 0, res - 1 do
                local n = u16(d, at); at = at + 2
                local row = {}
                for i = 1, n do row[i * 2 - 1], row[i * 2] = byte(d, at), u16(d, at + 1); at = at + 3 end
                rows[y] = row
            end
            if at - 1 == #d then w = {res = res, rows = rows, key = 'w' .. (#d % 99991) .. '_'} end      -- (a new file: pieces cut again)
        end
        walks[S.id] = w
    end
    return w or nil
end
-- one row of a piece (n pixels from map unit ux, r pixels a unit), darkened off the ground
function M.walk_row(W, row, line, n, ux, r)
    if not row then return line end
    local k = W.res / 512                     -- mask pixels a map unit
    local x0 = ux * k                         -- where the piece starts, in mask pixels
    local out, at, done = {}, 0, 0            -- at: mask pixel where this run starts; done: pixels of ours written
    for i = 1, #row, 2 do
        local c, len = row[i], row[i + 1]
        local stop = floor((at + len - x0) * r / k + 0.5)       -- our pixel where this run ends
        if stop > n then stop = n end
        if stop > done then
            local seg = sub(line, done * 4 + 1, stop * 4)
            out[#out + 1] = c == 0 and seg or seg:gsub('.', c == 1 and DARK2 or DARK1)
            done = stop
        end
        at = at + len
        if done >= n then break end
    end
    if done < n then out[#out + 1] = sub(line, done * 4 + 1) end
    return concat(out)
end

-- the file for a piece, or nil while it still has to be cut (M.want lists those, M.work makes them)
function M.piece(S, r, U, tx, ty, mask)
    local p = ('%s%s%s%sb%d_%d_%d_%d.tmp'):format(S.dir, M.gone(S, U, tx, ty) and 'e' or '', M.walk(S) and M.walk(S).key or '', mask and mask.key or '', r, U, ty, tx)
    read_list(S)
    return exists(p, false, S.dir) and p or nil, p
end

local queue = {}
function M.want(list) queue = list end    -- {{S, r, U, tx, ty}, ...}, nearest first; replaces what was waiting
local lines = {}                          -- for each map's list, written a batch at a time
local function write_lists()
    for d, l in pairs(lines) do add_line(d .. 'list.tmp', concat(l, '\n')) end
    lines = {}
end
M.write_lists = write_lists
-- A piece is made a little at a time, so no frame has to wait for one: cut in slices of a millisecond or two, and saved in a later frame.
-- Saving can't be split, and on some PCs it's slow (a slow disk, a virus scanner looking at every new file). So it's timed: the
-- slower it is, the longer until the next one.
local job, stop_at = nil, 0               -- what's being made now
M.slow, M.next_save = 0, 0                -- how long a save takes here (seconds), and when there may be another
function M.saved(took, urgent)
    M.slow = M.slow == 0 and took or M.slow * 0.8 + took * 0.2
    local t = max(took, M.slow)
    M.next_save = os.clock() + (t > 0.0025 and min(0.6, t * (urgent and 6 or 14)) or 0)
end
function M.may_save() return os.clock() >= M.next_save end
local function pause() if os.clock() >= stop_at then coroutine.yield() end end
local function start(w)                   -- nil: nothing to do for this one
    local S = w[1]
    local _, p = M.piece(S, w[2], w[3], w[4], w[5], w[6])
    if made[p] or not S.f then return nil end
    local gone = M.gone(S, w[3], w[4], w[5])
    return {S = S, p = p, w = w, urgent = (w.d or 0) < 400000, co = coroutine.create(function() return cut(S, w[2], w[3], w[4], w[5], pause, w[6], gone) end)}
end
local function save(j)
    local t0, ok = os.clock(), false
    local t1, t2 = t0, t0
    if exists(j.p, true) then ok = true   -- another window made it meanwhile
    else
        t1 = os.clock()
        local t = j.p .. '.' .. M.who .. '.tmp'
        local f = io.open(t, 'wb')
        if not f then M.error = 'could not write ' .. t; queue = {}; return false end
        f:write(j.data); f:close()
        t2 = os.clock()
        if os.rename(t, j.p) then made[j.p], ok = true, true
        else os.remove(t); ok = exists(j.p, true) end
    end
    if ok then lines[j.S.dir] = lines[j.S.dir] or {}; lines[j.S.dir][#lines[j.S.dir] + 1] = j.p:sub(#j.S.dir + 1) end
    M.parts = t2 > t1 and {(t1 - t0) * 1000, (t2 - t1) * 1000, (os.clock() - t2) * 1000} or M.parts      -- (//mmp disk)
    M.saved(os.clock() - t0, j.urgent)
    return ok
end
function M.work(ms)                       -- works for about this many milliseconds; true if a piece got ready
    local done = false
    stop_at = os.clock() + (ms or 0) / 1000
    repeat
        if not job then
            local w = table.remove(queue, 1)
            if not w then break end
            M.used(w[1])
            job = start(w)
        elseif job.data then
            if not M.may_save() then break end
            done = save(job) or done
            job = nil
        else
            local fine, data = coroutine.resume(job.co)
            if not fine or not job.S.f and not data then job = nil            -- (the map was closed meanwhile)
            elseif data then job.data = data end
        end
    until os.clock() >= stop_at
    if #queue == 0 and not job then write_lists() end
    return done
end
function M.busy() return #queue > 0 or job ~= nil end
function M.drop() queue, job = {}, nil; write_lists() end

M.path = rom_path
return M

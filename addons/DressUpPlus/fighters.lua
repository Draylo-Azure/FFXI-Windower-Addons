-- fighters.lua - teaches NPCs that can't fight how to. Part of DressUpPlus (Draylo), GPL-3.0.
-- Many NPCs' model files hold only standing, walking and a gesture or two. Another model with the very same skeleton often has it all:
-- the stance, attacks, casting, being hit, dying, and the lists ("schedulers") that play them with their sounds. So a new file is put
-- together from the game's own two: everything the fighter has, with the NPC's look (textures, skeleton, meshes) and the NPC's own
-- motions and gestures in place of the fighter's. It goes into an XIPivot overlay (addons/XIPivot/data/DATs/DressUpPlus): the game's
-- folder is never written to, and with the overlay off everything is as it was. Nothing here is sent to the server.
-- Where no model has the very same skeleton, one built the same underneath will do (the Star Sybil is a Tarutaru under her robe): the
-- fighter's motions are rewritten for the bones the two share, and what only the NPC has (robe, hat) keeps still meanwhile.
-- Made on your PC from your game: no file of the game's comes with the addon.
return function(e)
    local F = {db = nil, built = {}, files = {}, by = {}, near = {}, like = {}, sk = {}, bad = {}}
    local NAME, NO_LOOK = 'DressUpPlus', 'the fighter\'s file has no look to replace'
    local function u32(s, i) local a, b, c, d = s:byte(i, i + 3); return a + b * 256 + c * 65536 + d * 16777216 end
    local function head(v) return v % 128, math.floor(v / 128) % 0x80000 * 16 end      -- a part's kind, and how long it is with its 16 bytes of heading
    local function hash(s)                           -- enough to tell skeletons apart
        local a, b = 1, #s
        for i = 1, #s do a = (a * 31 + s:byte(i)) % 16777213; b = (b * 131 + s:byte(i) * 7 + i) % 16777199 end
        return ('%06x%06x'):format(a, b)
    end
    local LOOK = {[0x20] = true, [0x29] = true, [0x2a] = true}      -- texture, skeleton, mesh
    local function slash(p) return (p:gsub('\\', '/')) end
    function F.pivot() return (slash(windower.addon_path):gsub('/+$', ''):gsub('[^/]+$', '')) .. 'XIPivot/' end      -- (no ".." in it: folders aren't made through one)
    function F.root() return F.pivot() .. 'data/DATs/' .. NAME end
    function F.game() return (slash(windower.ffxi_path or ''):gsub('/+$', '')) end
    function F.has_pivot()
        if F.pivot_ok == nil then local f = io.open(F.pivot() .. 'XIPivot.lua', 'r'); F.pivot_ok = f ~= nil; if f then f:close() end end
        return F.pivot_ok
    end
    function F.path(n) local m = e.dll(); return m and m.path and m.path(tostring(n)) or '' end
    -- models only ever seen in one scene (the eight Dawn Maidens of the end of Chains of Promathia): their files hold the bodies
    -- taught NPCs have in a fight
    F.SPARE = {1407, 1408, 1409, 1410, 1411, 1412}      -- (1413 is the Santa Leafkin's and 1415 the Christmas Rosulatia's, F.DRESSED)
    F.twin = {}

    ---------------------------------------------------------------- what a file holds, from its list of parts only
    function F.peek(path)
        local f = io.open(path, 'rb')
        if not f then return nil end
        local r, size, at = {mo = {}, sch = 0}, f:seek('end'), 0
        while at + 16 <= size do
            f:seek('set', at)
            local h = f:read(8)
            if not h or #h < 8 then break end
            local kind, len = head(u32(h, 5))
            if len < 16 then break end
            local name = h:sub(1, 4)
            if kind == 0x29 and not r.sig then
                f:seek('set', at + 16)
                local d = f:read(math.min(len - 16, 16384)) or ''
                local n = #d >= 4 and d:byte(3) + d:byte(4) * 256 or 0
                if n > 0 and #d >= 4 + n * 30 then
                    local par = {}
                    for k = 0, n - 1 do par[#par + 1] = d:sub(5 + k * 30, 5 + k * 30) end
                    r.bones, r.skel, r.sig, r.close = n, name:gsub('%z', ''), hash(d:sub(1, 4 + n * 30)), n .. hash(table.concat(par))
                end
            elseif kind == 0x2b then r.mo[#r.mo + 1] = name:sub(1, 3)
            elseif kind == 0x07 and (name == 'ati0' or name == 'atk0') then r.sch = r.sch + 1 end
            at = at + len
        end
        f:close()
        r.whole = at == size
        return r
    end
    local function f32(s, i)
        local a, b, c, d = s:byte(i, i + 3)
        local ex, man = d % 128 * 2 + math.floor(c / 128), c % 128 * 65536 + b * 256 + a
        if ex == 0 or ex == 255 then return 0 end
        return (d >= 128 and -1 or 1) * (1 + man / 8388608) * 2 ^ (ex - 127)
    end
    function F.bones(path)                           -- a file's skeleton: for each bone (from 0) its parent, and how it sits on it (4 numbers of turn, 3 of place)
        local f = io.open(path, 'rb')
        if not f then return nil end
        local size, at, l = f:seek('end'), 0, nil
        while at + 16 <= size do
            f:seek('set', at)
            local h = f:read(8)
            if not h or #h < 8 then break end
            local kind, len = head(u32(h, 5))
            if len < 16 then break end
            if kind == 0x29 then
                f:seek('set', at + 16)
                local d = f:read(math.min(len - 16, 16384)) or ''
                local n = #d >= 4 and d:byte(3) + d:byte(4) * 256 or 0
                if n > 0 and #d >= 4 + n * 30 then
                    l = {n = n}
                    for k = 0, n - 1 do
                        local o = 5 + k * 30
                        local b = {d:byte(o), flag = d:byte(o + 1)}
                        for j = 0, 6 do b[2 + j] = f32(d, o + 2 + j * 4) end
                        l[k] = b
                    end
                    -- after the bones: 128 places on the body that effects and weapons go by (the head, each hand, the feet,
                    -- where a spell gathers ...): a bone, three numbers we leave be, and how far from the bone
                    local o = 5 + n * 30
                    l.ref = {}
                    if #d >= o + 3 + 128 * 26 and d:byte(o) + d:byte(o + 1) * 256 == 128 then
                        l.ref_at = o + 4
                        for k = 0, 127 do
                            local q = o + 4 + k * 26
                            local rec = {d:byte(q) + d:byte(q + 1) * 256}
                            for j = 0, 5 do rec[2 + j] = f32(d, q + 2 + j * 4) end
                            rec.zero, rec.head = d:sub(q, q + 25) == ('\0'):rep(26), d:sub(q + 2, q + 13)
                            l.ref[k] = rec
                        end
                    end
                end
                break
            end
            at = at + len
        end
        f:close()
        return l
    end
    local function alike(a, b)                       -- two bones sit on their parents the same way
        for j = 6, 8 do if math.abs(a[j] - b[j]) > 0.004 then return false end end
        local same, turned = true, true
        for j = 2, 5 do
            if math.abs(a[j] - b[j]) > 0.02 then same = false end
            if math.abs(a[j] + b[j]) > 0.02 then turned = false end
        end
        return same or turned
    end
    -- Which of a fighter's bones (D) are which of another body's (N): the same place on the same parent, from the root out.
    -- A robe, a hat or a tail has no partner and is left alone. -> {the fighter's bone = the other's}, how many
    function F.match(D, N)
        local m, used, kids, k = {[0] = 0}, {[0] = true}, {}, 1
        for j = 1, N.n - 1 do local p = N[j][1]; kids[p] = kids[p] or {}; table.insert(kids[p], j) end
        for i = 1, D.n - 1 do
            local p = D[i][1]
            local to = p ~= i and m[p]
            if to then
                for _, j in ipairs(kids[to] or {}) do
                    if not used[j] and alike(D[i], N[j]) then m[i] = j; used[j] = true; k = k + 1; break end
                end
            end
        end
        return m, k
    end
    local function qmul(ax, ay, az, aw, bx, by, bz, bw)
        return aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz
    end
    local function qrot(x, y, z, w, vx, vy, vz)
        local a, b, c, d = qmul(x, y, z, w, vx, vy, vz, 0)
        a, b, c = qmul(a, b, c, d, -x, -y, -z, w)
        return a, b, c
    end
    local function p32(x)                            -- a number as the game writes it (4 bytes)
        if x == 0 or x ~= x then return '\0\0\0\0' end
        local sign = x < 0 and 128 or 0
        local m, ex = math.frexp(math.abs(x))
        ex = ex + 126
        if ex <= 0 then return '\0\0\0\0' end
        if ex >= 255 then ex, m = 254, 0.99999994 end
        local man = math.floor((m * 2 - 1) * 8388608 + 0.5)
        if man >= 8388608 then man, ex = 0, ex + 1 end
        return string.char(man % 256, math.floor(man / 256) % 256, math.floor(man / 65536) + ex % 2 * 128, math.floor(ex / 2) + sign)
    end
    -- Where each bone is when the body just stands (W: its turn and place in the world), and what hangs on it: how many bones, where
    -- their middle is, how far down and up they reach. Sizes are in body lengths, so a child and a grown-up compare.
    function F.shape(B)
        local n = B.n
        local W, P, real, size, cen, lo, hi, up = {}, {}, {}, {}, {}, {}, {}, {}
        for i = 0, n - 1 do
            local b = B[i]
            local l = math.sqrt(b[2] ^ 2 + b[3] ^ 2 + b[4] ^ 2 + b[5] ^ 2); if l < 1e-9 then l = 1 end
            local x, y, z, w = b[2] / l, b[3] / l, b[4] / l, b[5] / l
            local p = b[1]
            if i == 0 or p >= i then W[i] = {x, y, z, w, b[6], b[7], b[8]}; up[i] = -1
            else
                local q = W[p]
                local a, bb, c, d = qmul(q[1], q[2], q[3], q[4], x, y, z, w)
                local tx, ty, tz = qrot(q[1], q[2], q[3], q[4], b[6], b[7], b[8])
                W[i] = {a, bb, c, d, q[5] + tx, q[6] + ty, q[7] + tz}; up[i] = p
            end
            P[i] = {W[i][5], W[i][6], W[i][7]}
            real[i] = i == 0 or P[i][1] ^ 2 + P[i][2] ^ 2 + P[i][3] ^ 2 > 1e-8      -- (many bodies keep spare bones at the feet)
        end
        local a, b = {1e9, 1e9, 1e9}, {-1e9, -1e9, -1e9}
        for i = 0, n - 1 do if real[i] then for k = 1, 3 do a[k] = math.min(a[k], P[i][k]); b[k] = math.max(b[k], P[i][k]) end end end
        local S = math.max(1e-6, math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2))
        for i = 0, n - 1 do
            for k = 1, 3 do P[i][k] = P[i][k] / S end
            size[i] = real[i] and 1 or 0
            cen[i] = real[i] and {P[i][1], P[i][2], P[i][3]} or {0, 0, 0}
            lo[i], hi[i] = {P[i][1], P[i][2], P[i][3]}, {P[i][1], P[i][2], P[i][3]}
        end
        for i = n - 1, 1, -1 do
            local p = up[i]
            if p >= 0 then
                size[p] = size[p] + size[i]
                for k = 1, 3 do
                    cen[p][k] = cen[p][k] + cen[i][k]
                    if real[i] then lo[p][k] = math.min(lo[p][k], lo[i][k]); hi[p][k] = math.max(hi[p][k], hi[i][k]) end
                end
            end
        end
        for i = 0, n - 1 do
            local s = math.max(size[i], 1)
            for k = 1, 3 do cen[i][k] = cen[i][k] / s; lo[i][k] = lo[i][k] - P[i][k]; hi[i][k] = hi[i][k] - P[i][k] end
        end
        return {n = n, W = W, P = P, S = S, real = real, size = size, cen = cen, lo = lo, hi = hi, up = up, ref = B.ref or {}, ref_at = B.ref_at}
    end
    -- Which bone is which between two bodies that aren't built alike but are the same kind of thing (a child and a grown-up, an NPC in
    -- a coat and a fighter): from the root out, the pair that fits best is taken, again and again. A bone fits another when it leaves
    -- the bone above it the same way and carries the same (legs reach down, a spine reaches up). One bone may be skipped on the way.
    -- a, b: F.shape of the fighter and of the other. -> {the fighter's bone = the other's}, how many
    function F.match_shape(a, b, T)
        T = T or 0.22
        local m, inv, k, sum = {[0] = 0}, {[0] = 0}, 1, 0
        -- Both bodies say themselves which bone is the head, each hand, each foot (the places effects go by). Mostly the same
        -- bone is meant, so such a pair counts for more, and one of them with another bone for less
        local said, said_by = {}, {}
        for slot = 0, 127 do
            local u, v = a.ref[slot], b.ref[slot]
            if u and v and u[1] > 0 and v[1] > 0 and u[1] < a.n and v[1] < b.n and said[u[1]] == nil and said_by[v[1]] == nil then said[u[1]], said_by[v[1]] = v[1], u[1] end
        end
        local function near(s, mm, i)
            local p, steps = s.up[i], 1
            while p >= 0 and mm[p] == nil do
                if steps == 2 then return nil end
                p, steps = s.up[p], steps + 1
            end
            if p < 0 then return nil end
            return p, steps
        end
        local function d3(u, v, uo, vo)
            local x, y, z = (u[1] - uo[1]) - (v[1] - vo[1]), (u[2] - uo[2]) - (v[2] - vo[2]), (u[3] - uo[3]) - (v[3] - vo[3])
            return math.sqrt(x * x + y * y + z * z)
        end
        local Z = {0, 0, 0}
        -- (0.71.1) An arm or a leg has to have its partner to the end. A merchant's file says his right hand is his forearm, so the forearm
        -- found no partner here, nor the hand after it: that arm stood stiffly out in a fight, away from the sword. So when nothing more is
        -- found, the bones on the way to the hands and feet are looked at once more, less strictly and without what the files say
        local limb, loose = {}, false
        for slot = 8, 11 do
            local u = a.ref[slot]
            local x = u and not u.zero and u[1] or 0
            while x > 0 and x < a.n and not limb[x] do limb[x] = true; x = a.up[x] end
        end
        while true do
            local best, bx, by = loose and T * 1.6 or T, nil, nil
            local ny = {}
            for y = 1, b.n - 1 do if b.real[y] and inv[y] == nil then local p, st = near(b, inv, y); if p then ny[#ny + 1] = {y, p, st} end end end
            for x = 1, a.n - 1 do
                if a.real[x] and m[x] == nil and (not loose or limb[x]) then
                    local xa, kx = near(a, m, x)
                    if xa then
                        local ya = m[xa]
                        for _, q in ipairs(ny) do
                            if q[2] == ya then
                                local y = q[1]
                                local lox, hix = d3(a.lo[x], b.lo[y], Z, Z), d3(a.hi[x], b.hi[y], Z, Z)
                                local c = d3(a.P[x], b.P[y], a.P[xa], b.P[ya]) + 0.5 * d3(a.cen[x], b.cen[y], a.P[xa], b.P[ya]) + 0.25 * math.sqrt(lox * lox + hix * hix)
                                    + 0.02 * math.abs(math.log(a.size[x] / b.size[y])) + 0.02 * (kx + q[3] - 2)
                                if said[x] == y then c = c - 0.08 elseif not loose and (said[x] or said_by[y]) then c = c + 0.08 end
                                if c < best then best, bx, by = c, x, y end
                            end
                        end
                    end
                end
            end
            if bx then m[bx], inv[by], k, sum, loose = by, bx, k + 1, sum + best, false
            elseif loose then break
            else loose = true end
        end
        return m, k, sum / math.max(1, k - 1)
    end
    -- For each of the fighter's bones that has a partner: how to turn what its motions say (they're told from the bone above, and the
    -- two bodies' bones needn't point the same way), and how much smaller or bigger a step is. Nothing where it's the same anyway
    function F.scale(a, b, m)                        -- how big the other body is, by the bones the two share
        local function span(s, has)
            local l, h = {1e9, 1e9, 1e9}, {-1e9, -1e9, -1e9}
            for i = 0, s.n - 1 do if has[i] and s.real[i] then for k = 1, 3 do l[k] = math.min(l[k], s.P[i][k]); h[k] = math.max(h[k], s.P[i][k]) end end end
            return math.sqrt((h[1] - l[1]) ^ 2 + (h[2] - l[2]) ^ 2 + (h[3] - l[3]) ^ 2) * s.S
        end
        local inv = {}
        for x, y in pairs(m) do inv[y] = x end
        return span(b, inv) / math.max(1e-6, span(a, m))
    end
    function F.turns(a, b, m, scale)
        scale = scale or F.scale(a, b, m)
        local t = {}
        for x, y in pairs(m) do
            if x > 0 and y > 0 and a.up[x] >= 0 and b.up[y] >= 0 then
                local d, n = a.W[a.up[x]], b.W[b.up[y]]
                local cx, cy, cz, cw = qmul(-n[1], -n[2], -n[3], n[4], d[1], d[2], d[3], d[4])
                if cw < 0 then cx, cy, cz, cw = -cx, -cy, -cz, -cw end
                if math.abs(cx) > 1e-3 or math.abs(cy) > 1e-3 or math.abs(cz) > 1e-3 or math.abs(scale - 1) > 1e-3 then t[x] = {cx, cy, cz, cw, scale} end
            end
        end
        return t
    end
    -- The places effects go by that the fighter has and the other body never needed (where a spell gathers, where a weapon is
    -- held): put on the partner of the fighter's bone, or of the nearest one above it that has a partner, as far off as on the fighter
    -- for this body's size. Without them such an effect shows at the feet. -> {place = its 26 bytes}
    function F.points(a, b, m, scale)
        scale = scale or F.scale(a, b, m)
        local out = {}
        if not b.ref_at then return out end
        for slot = 0, 127 do
            local u, v = a.ref[slot], b.ref[slot]
            if u and v and v.zero and not u.zero and u[1] < a.n then
                local x = u[1]
                local xa = x
                while xa > 0 and m[xa] == nil do xa = a.up[xa] end
                if xa < 0 then xa = 0 end
                local y = m[xa] or 0
                local wx, wa, wy = a.W[x], a.W[xa], b.W[y]
                local ox, oy, oz = qrot(wx[1], wx[2], wx[3], wx[4], u[5], u[6], u[7])
                local vx, vy, vz = (wx[5] + ox - wa[5]) * scale, (wx[6] + oy - wa[6]) * scale, (wx[7] + oz - wa[7]) * scale
                local lx, ly, lz = qrot(-wy[1], -wy[2], -wy[3], wy[4], vx, vy, vz)
                out[slot] = string.char(y % 256, math.floor(y / 256)) .. u.head .. p32(lx) .. p32(ly) .. p32(lz)
            end
        end
        return out
    end
    -- The fighter's bones that effects hang on and the other body has no partner for (the lights that circle Shantotto II, the
    -- places a Tarutaru's spell gathers): added behind the body's own bones, each where it is on the fighter for this body's size.
    -- The fighter's motions move them as they do on the fighter. N: the body's bones, a/b: F.shape of fighter and body, m: the pairs
    -- (the new ones are added to it). -> the bones with the new ones (as F.bones), the new ones' bytes
    -- What a mesh hangs on: {bone = true}, and whether it names its bones in a list of its own (else each corner names one)
    local function mesh_bones(part)
        local d = part:sub(17)
        if #d < 40 then return nil end
        local function u16(i) return d:byte(i) + d:byte(i + 1) * 256 end
        local set, listed = {}, math.floor(u16(3) / 128) % 2 == 1
        if listed then
            local at, n = u32(d, 13) * 2, u16(17)
            if at + n * 2 > #d then return nil end
            for i = 0, n - 1 do set[u16(at + 1 + i * 2)] = true end
        else
            local s2, s3 = u32(d, 19) * 2, u32(d, 25) * 2
            if s2 + 4 > #d then return nil end
            local n = u16(s2 + 1) + u16(s2 + 3)
            if n > 20000 or s3 + n * 4 > #d then return nil end
            for i = 0, n - 1 do
                for h = 0, 1 do local v = u16(s3 + 1 + i * 4 + h * 2); set[v % 128] = true; set[math.floor(v / 128) % 128] = true end
            end
        end
        return set, listed
    end
    local function remesh(part, m)                   -- the same mesh for other bone numbers | nil
        local d = part:sub(17)
        local function u16(i) return d:byte(i) + d:byte(i + 1) * 256 end
        local function w16(v) return string.char(v % 256, math.floor(v / 256)) end
        local set, listed = mesh_bones(part)
        if not set then return nil end
        for x in pairs(set) do if m[x] == nil or m[x] > 127 then return nil end end
        local t = {}
        if listed then
            local at, n = u32(d, 13) * 2, u16(17)
            t[1] = d:sub(1, at)
            for i = 0, n - 1 do t[#t + 1] = w16(m[u16(at + 1 + i * 2)]) end
            t[#t + 1] = d:sub(at + n * 2 + 1)
        else
            local s2, s3 = u32(d, 19) * 2, u32(d, 25) * 2
            local n = u16(s2 + 1) + u16(s2 + 3)
            t[1] = d:sub(1, s3)
            for i = 0, n * 2 - 1 do
                local v = u16(s3 + 1 + i * 2)
                t[#t + 1] = w16(m[v % 128] + m[math.floor(v / 128) % 128] * 128 + math.floor(v / 16384) * 16384)
            end
            t[#t + 1] = d:sub(s3 + n * 4 + 1)
        end
        return part:sub(1, 16) .. table.concat(t)
    end
    -- What the fighter holds: a sword, a staff, a horn are meshes of their own, each on a bone the other body has no partner for.
    -- -> those meshes, their textures (ones the body hasn't got by that name), the bones they need
    -- (0.70.77) parts of a teacher that aren't held things, though they're on bones the body hasn't: Moogle Henchman 2's sunglasses (hh_g),
    -- hidden until his moves show them, so every moogle taught by him sprouted them in its weapon skills
    F.NOT_HELD = {['hh_g'] = true}
    function F.held(mine, theirs, m)
        local A, B = F.parts(mine), F.parts(theirs)
        local res = {mesh = {}, tex = {}, bones = {}, on = {}}
        if not A or not B then return res end
        local names, depth = {}, 0
        for _, c in ipairs(A) do if c.kind == 0x20 then names[mine:sub(c.from + 17, c.from + 32)] = true end end
        local picked = {}
        for _, c in ipairs(B) do
            if c.kind == 1 then depth = depth + 1 elseif c.kind == 0 then depth = depth - 1
            elseif depth > 1 and c.kind == 0x2a then     -- (in a folder of its own: it stays there, and needs its bones)
                for x in pairs(mesh_bones(theirs:sub(c.from, c.to)) or {}) do if m[x] == nil then res.bones[x] = true end end
            elseif depth == 1 and c.kind == 0x2a and not F.NOT_HELD[theirs:sub(c.from, c.from + 3)] then
                local part = theirs:sub(c.from, c.to)
                local set = mesh_bones(part)
                local n, free = 0, true
                for x in pairs(set or {}) do n = n + 1; if m[x] ~= nil then free = false end end
                -- (also a mesh of nothing, three corners on six bones: the game only moves bones some mesh is on, and that is how
                -- Shantotto II's circling lights are kept alive)
                if set and free and n >= 1 and n <= 16 then
                    res.mesh[#res.mesh + 1] = part
                    for x in pairs(set) do res.bones[x] = true; res.on[x] = true end
                    picked[#picked + 1] = part
                end
            end
        end
        depth = 0
        for _, c in ipairs(B) do
            if c.kind == 1 then depth = depth + 1 elseif c.kind == 0 then depth = depth - 1
            elseif depth == 1 and c.kind == 0x20 then
                local name = theirs:sub(c.from + 17, c.from + 32)
                if not names[name] then
                    for _, part in ipairs(picked) do
                        if part:find(name, 17, true) then res.tex[#res.tex + 1] = theirs:sub(c.from, c.to); names[name] = true; break end
                    end
                end
            end
        end
        return res
    end
    function F.more_bones(D, N, a, b, m, scale, also, hands)
        local need = {}
        for x in pairs(also or {}) do
            while x > 0 and m[x] == nil and not need[x] do need[x] = true; x = a.up[x] end
        end
        for slot = 0, 127 do
            local u, v = D.ref[slot], N.ref[slot]
            if u and v and v.zero and not u.zero and u[1] < D.n then
                local x = u[1]
                while x > 0 and m[x] == nil and not need[x] do need[x] = true; x = a.up[x] end
            end
        end
        local order = {}
        for x = 1, D.n - 1 do if need[x] then order[#order + 1] = x end end
        if #order == 0 or N.n + #order > 127 then return N, '' end      -- (a body has room for 127)
        local N2, bytes = {n = N.n + #order, ref = N.ref, ref_at = N.ref_at and N.ref_at + #order * 30}, {}
        for i = 0, N.n - 1 do N2[i] = N[i] end
        local was = {}
        for x, y in pairs(m) do was[x] = y end
        for i, x in ipairs(order) do
            local at, p = N.n + i - 1, a.up[x]
            local rec
            if hands and hands[x] then               -- what's held: on the hand's partner, where the hand is (its motions say the rest)
                rec = {was[hands[x]], 0, 0, 0, 1, 0, 0, 0}
            elseif was[p] ~= nil then                    -- on one of the body's own bones: the same place and turn in the world
                local wy, wd, wp = b.W[was[p]], a.W[x], a.W[p]
                local qx, qy, qz, qw = qmul(-wy[1], -wy[2], -wy[3], wy[4], wd[1], wd[2], wd[3], wd[4])
                local tx, ty, tz = qrot(-wy[1], -wy[2], -wy[3], wy[4], (wd[5] - wp[5]) * scale, (wd[6] - wp[6]) * scale, (wd[7] - wp[7]) * scale)
                rec = {was[p], qx, qy, qz, qw, tx, ty, tz}
            else                                     -- on another of the new ones: as on the fighter
                local d = D[x]
                rec = {m[p], d[2], d[3], d[4], d[5], d[6] * scale, d[7] * scale, d[8] * scale}
            end
            rec.flag = D[x].flag
            N2[at], m[x] = rec, at
            local t = {string.char(rec[1], rec.flag or 0)}
            for k = 2, 8 do t[#t + 1] = p32(rec[k]) end
            bytes[#bytes + 1] = table.concat(t)
        end
        return N2, table.concat(bytes)
    end
    local function le32(v) return string.char(v % 256, math.floor(v / 256) % 256, math.floor(v / 65536) % 256, math.floor(v / 16777216) % 256) end
    -- A motion (the whole part, with its 16 bytes of heading) for other bones: map = {its bone = the new body's}. What moves a bone the
    -- new body lacks is left out. Each line of a motion is 84 bytes: the bone, then where its numbers are, counted in fours from byte 10
    -- (so with lines gone, they're 21 nearer for each). -> the new part | nil (nothing in it is for this body)
    function F.retarget(part, map, turn, force)
        local d = part:sub(17)
        if #d < 10 then return part end
        local el, fr = d:byte(3) + d:byte(4) * 256, d:byte(5) + d:byte(6) * 256
        if #d < 10 + el * 84 then return part end
        local keep = {}
        for i = 0, el - 1 do
            local from = u32(d, 11 + i * 84)
            local to = map[from]
            if to then keep[#keep + 1] = {i, to, turn and turn[from]} end
        end
        if #keep == 0 then return nil end
        local cut = (el - #keep) * 21
        local tail = d:sub(11 + el * 84)
        tail = tail .. ('\0'):rep((4 - #tail % 4) % 4)
        local more, at = {}, #keep * 21 + #tail / 4      -- new rows of numbers go after the old ones
        local out = {d:sub(1, 2), string.char(#keep % 256, math.floor(#keep / 256)), d:sub(5, 10)}
        for _, q in ipairs(keep) do
            local o, c = 11 + q[1] * 84, q[3]
            local w = {}
            for k = 1, 20 do w[k] = d:sub(o + k * 4, o + k * 4 + 3) end
            local ix = {}
            for k = 1, 20 do ix[k] = u32(d, o + k * 4) end
            local function val(k, base, f) return ix[k] > 0 and f32(d, 11 + (ix[k] + f) * 4) or f32(d, o + base * 4) end
            if c and ix[1] < 0x80000000 and fr > 0 then      -- the same turn, seen from this body's parent bone
                local moving = ix[1] > 0 or ix[2] > 0 or ix[3] > 0 or ix[4] > 0
                local rows = {{}, {}, {}, {}}
                for f = 0, moving and fr - 1 or 0 do
                    local x, y, z, ww = qmul(c[1], c[2], c[3], c[4], val(1, 5, f), val(2, 6, f), val(3, 7, f), val(4, 8, f))
                    x, y, z, ww = qmul(x, y, z, ww, -c[1], -c[2], -c[3], c[4])
                    rows[1][f + 1], rows[2][f + 1], rows[3][f + 1], rows[4][f + 1] = p32(x), p32(y), p32(z), p32(ww)
                end
                for k = 1, 4 do
                    if moving then w[k] = le32(at); more[#more + 1] = table.concat(rows[k]); at = at + fr else w[k], w[4 + k] = le32(0), rows[k][1] end
                end
                moving = ix[9] > 0 or ix[10] > 0 or ix[11] > 0
                rows = {{}, {}, {}}
                for f = 0, moving and fr - 1 or 0 do
                    local x, y, z = qrot(c[1], c[2], c[3], c[4], val(9, 12, f), val(10, 13, f), val(11, 14, f))
                    rows[1][f + 1], rows[2][f + 1], rows[3][f + 1] = p32(x * c[5] + (c[6] or 0)), p32(y * c[5] + (c[7] or 0)), p32(z * c[5] + (c[8] or 0))
                end
                for k = 1, 3 do
                    if moving then w[8 + k] = le32(at); more[#more + 1] = table.concat(rows[k]); at = at + fr else w[8 + k], w[11 + k] = le32(0), rows[k][1] end
                end
                for k = 15, 17 do if ix[k] > 0 and ix[k] < 0x80000000 then w[k] = le32(ix[k] - cut) end end
            elseif c and force and c[6] and ix[1] >= 0x80000000 then      -- (a bone this motion leaves alone, that has to be told where it is)
                w = {le32(0), le32(0), le32(0), le32(0), p32(0), p32(0), p32(0), p32(1), le32(0), le32(0), le32(0), p32(c[6]), p32(c[7]), p32(c[8]),
                    le32(0), le32(0), le32(0), p32(1), p32(1), p32(1)}
            else
                for k = 1, 17 do
                    if (k <= 4 or k >= 9 and k <= 11 or k >= 15) and ix[k] > 0 and ix[k] < 0x80000000 then w[k] = le32(ix[k] - cut) end
                end
            end
            out[#out + 1] = le32(q[2]) .. table.concat(w)
        end
        out[#out + 1] = tail
        out[#out + 1] = table.concat(more)
        local body = table.concat(out)
        body = body .. ('\0'):rep((16 - (#body + 16) % 16) % 16)
        local v = u32(part, 5)
        local _, was = head(v)
        return part:sub(1, 4) .. le32(v - was / 16 * 128 + (#body + 16) / 16 * 128) .. part:sub(9, 16) .. body
    end
    -- What a motion (a part of one) does with each bone: {frames, bones = {bone = {10 rows: 4 of turn, 3 of place, 3 of size; a row
    -- is one number that holds throughout, or a list with one for each frame}}}
    function F.tracks(part)
        local d = part:sub(17)
        local res = {fr = 1, bones = {}}
        if #d < 10 then return res end
        local el, fr = d:byte(3) + d:byte(4) * 256, d:byte(5) + d:byte(6) * 256
        if #d < 10 + el * 84 then return res end
        res.fr = math.max(fr, 1)
        local AT, BASE = {1, 2, 3, 4, 9, 10, 11, 15, 16, 17}, {5, 6, 7, 8, 12, 13, 14, 18, 19, 20}
        for i = 0, el - 1 do
            local o = 11 + i * 84
            if u32(d, o + 4) < 0x80000000 then
                local rows = {}
                for k = 1, 10 do
                    local ix = u32(d, o + AT[k] * 4)
                    if ix > 0 and ix < 0x80000000 and 10 + (ix + res.fr) * 4 <= #d then
                        local l = {}
                        for f = 0, res.fr - 1 do l[f + 1] = f32(d, 11 + (ix + f) * 4) end
                        rows[k] = l
                    else rows[k] = f32(d, o + BASE[k] * 4) end
                end
                res.bones[u32(d, o)] = rows
            end
        end
        return res
    end
    -- The fighter's motions by kind ("btl", "at0" ...), all parts of one together: {fr, bones = {bone = rows}, part = {bone = which part}}
    function F.kinds(theirs, anywhere)
        local B, depth, G = F.parts(theirs), 0, {}
        for _, c in ipairs(B or {}) do
            if c.kind == 1 then depth = depth + 1 elseif c.kind == 0 then depth = depth - 1
            elseif (depth == 1 or anywhere) and c.kind == 0x2b then
                local t = F.tracks(theirs:sub(c.from, c.to))
                local g = G[c.name:sub(1, 3)]
                if not g then g = {fr = t.fr, bones = {}, part = {}}; G[c.name:sub(1, 3)] = g end
                if t.fr == g.fr then for bone, rows in pairs(t.bones) do if not g.bones[bone] then g.bones[bone], g.part[bone] = rows, c.name end end end
            end
        end
        return G
    end
    local function row(rows, k, f) local v = rows[k]; if type(v) == 'table' then return v[f + 1] or v[#v] end return v end
    function F.posed(D, g, f)                        -- where every bone of the fighter is at one moment of a motion: {turn x4, place x3}
        local W = {}
        for i = 0, D.n - 1 do
            local b, rows = D[i], g.bones[i]
            local x, y, z, w, tx, ty, tz = b[2], b[3], b[4], b[5], b[6], b[7], b[8]
            if rows then
                x, y, z, w = qmul(row(rows, 1, f), row(rows, 2, f), row(rows, 3, f), row(rows, 4, f), x, y, z, w)
                tx, ty, tz = tx + row(rows, 5, f), ty + row(rows, 6, f), tz + row(rows, 7, f)
            end
            local l = math.sqrt(x * x + y * y + z * z + w * w); if l < 1e-9 then l = 1 end
            x, y, z, w = x / l, y / l, z / l, w / l
            local p = b[1]
            if i == 0 or p >= i then W[i] = {x, y, z, w, tx, ty, tz}
            else
                local q = W[p]
                local a, bb, c, d = qmul(q[1], q[2], q[3], q[4], x, y, z, w)
                local ox, oy, oz = qrot(q[1], q[2], q[3], q[4], tx, ty, tz)
                W[i] = {a, bb, c, d, q[5] + ox, q[6] + oy, q[7] + oz}
            end
        end
        return W
    end
    -- What a fighter holds isn't fixed to its hand: the bone it's on hangs on the middle of the body, and every motion says where
    -- that is, so that it lies in the hand. On a body of other proportions the hand is elsewhere. So: which bone is the hand (the
    -- one the held thing lies on in the fighting stance), and for every motion where the thing is as seen from that hand.
    -- on: the bones held things are on; m: the pairs so far. -> hands {held bone = hand}, grips {kind = {fr, bones = {held bone = rows}}}
    function F.grips(D, a, b, m, G, on, scale)
        local hands, grips = {}, {}
        local g0 = G.btl or G.idl
        if not g0 then return hands, grips end
        local W = F.posed(D, g0, 0)
        for x in pairs(on) do
            if m[x] == nil and g0.bones[x] then
                local best, d2 = nil, (0.06 * a.S) ^ 2
                for i = 1, D.n - 1 do
                    if m[i] ~= nil and a.real[i] then
                        local d = (W[i][5] - W[x][5]) ^ 2 + (W[i][6] - W[x][6]) ^ 2 + (W[i][7] - W[x][7]) ^ 2
                        if d < d2 then best, d2 = i, d end
                    end
                end
                hands[x] = best
            end
        end
        if not next(hands) then return hands, grips end
        for kind, g in pairs(G) do
            local out = {fr = g.fr, bones = {}, part = {}}
            local any = false
            for x, hand in pairs(hands) do
                if g.bones[x] then
                    local wn, wd = b.W[m[hand]], a.W[hand]
                    local cx, cy, cz, cw = qmul(-wn[1], -wn[2], -wn[3], wn[4], wd[1], wd[2], wd[3], wd[4])      -- the fighter's hand as the body's hand lies
                    local rows = {{}, {}, {}, {}, {}, {}, {}, g.bones[x][8], g.bones[x][9], g.bones[x][10]}
                    for f = 0, g.fr - 1 do
                        local P = F.posed(D, g, f)
                        local h, s = P[hand], P[x]
                        local rx, ry, rz, rw = qmul(-h[1], -h[2], -h[3], h[4], s[1], s[2], s[3], s[4])
                        local px, py, pz = qrot(-h[1], -h[2], -h[3], h[4], s[5] - h[5], s[6] - h[6], s[7] - h[7])
                        local qx, qy, qz, qw = qmul(cx, cy, cz, cw, rx, ry, rz, rw)
                        local tx, ty, tz = qrot(cx, cy, cz, cw, px, py, pz)
                        rows[1][f + 1], rows[2][f + 1], rows[3][f + 1], rows[4][f + 1] = qx, qy, qz, qw
                        rows[5][f + 1], rows[6][f + 1], rows[7][f + 1] = tx * scale, ty * scale, tz * scale
                    end
                    out.bones[x], out.part[x], any = rows, g.part[x], true
                end
            end
            if any then grips[kind] = out end
        end
        return hands, grips
    end
    -- A skirt or robe has bones of its own, and a fighter in trousers has no motion for them: the legs would swing through the
    -- cloth. So each bone the cloth hangs from at the hips is turned along with a leg that pushes its way: the same turn the thigh
    -- makes, most of it, and only outward (cloth is pushed, it doesn't pull in). Which bones are hips, thighs and knees is read from
    -- the places both bodies name themselves (8 and 9 are the feet).
    -- -> {kind = {fr, bones = {the body's bone = rows}, part = {bone = which part of the fighter's motion}}}
    function F.skirt(D, N, a, b, m, G)
        local out = {}
        local f1, f2 = D.ref[8] and D.ref[8][1], D.ref[9] and D.ref[9][1]
        if not f1 or not f2 or f1 == 0 or f2 == 0 or f1 == f2 or f1 >= D.n or f2 >= D.n then return out end
        local function path(x) local t = {} while x >= 0 do table.insert(t, 1, x); x = a.up[x] end return t end
        local p1, p2 = path(f1), path(f2)
        local k = 0
        while p1[k + 1] and p1[k + 1] == p2[k + 1] do k = k + 1 end
        local hip = p1[k]
        if not hip or m[hip] == nil then return out end
        local function leg(p)                        -- the bone that is the thigh (joints often come as several bones in one place), and the knee
            local i = k + 1
            local function at(x) return a.W[x] end
            while p[i + 1] and (at(p[i + 1])[5] - at(p[k + 1])[5]) ^ 2 + (at(p[i + 1])[6] - at(p[k + 1])[6]) ^ 2 + (at(p[i + 1])[7] - at(p[k + 1])[7]) ^ 2 < 1e-6 do i = i + 1 end
            return p[i], p[i + 1]
        end
        local legs = {}
        for _, p in ipairs({p1, p2}) do local th, knee = leg(p); if th and knee then legs[#legs + 1] = {thigh = th, knee = knee} end end
        if #legs < 2 then return out end
        local pn, inv = m[hip], {}
        for x, y in pairs(m) do inv[y] = x end
        local height = 0
        for i = 0, N.n - 1 do if b.real[i] then height = math.max(height, -b.W[i][6]) end end
        if height <= 0 then return out end
        -- the cloth's bones: its own (no partner), on the hips, reaching well down
        -- (a body like the fighter's has them, too, and the fighter's motions keep them still when he wears trousers: those count)
        local function still(x)
            for _, g in pairs(G) do
                local rows = g.bones[x]
                if rows then
                    for k2 = 1, 4 do
                        if type(rows[k2]) == 'table' then
                            local lo, hi = math.huge, -math.huge
                            for _, v in ipairs(rows[k2]) do lo = math.min(lo, v); hi = math.max(hi, v) end
                            if hi - lo > 0.03 then return false end
                        end
                    end
                end
            end
            return true
        end
        local on_leg = {}
        for _, p in ipairs({p1, p2}) do for _, x in ipairs(p) do if m[x] then on_leg[m[x]] = true end end end
        local cloth, skip = {}, {}
        local hw = b.W[pn]
        for y = 1, N.n - 1 do
            if (inv[y] == nil or still(inv[y])) and not on_leg[y] and b.real[y] and b.up[y] == pn then
                local low = (b.P[y][2] + b.hi[y][2]) * b.S       -- (down is toward 0)
                if low - hw[6] > 0.15 * height then
                    local dx, dz = b.W[y][5] - hw[5], b.W[y][7] - hw[7]
                    local reach = {(b.P[y][1] + (b.hi[y][1] + b.lo[y][1]) / 2) * b.S - hw[5], (b.P[y][3] + (b.hi[y][3] + b.lo[y][3]) / 2) * b.S - hw[7]}
                    dx, dz = dx + reach[1], dz + reach[2]
                    local l = math.sqrt(dx * dx + dz * dz)
                    if l > 1e-4 then cloth[#cloth + 1] = {y = y, dx = dx / l, dz = dz / l}; if inv[y] then skip[inv[y]] = true end end
                end
            end
        end
        if #cloth == 0 then return out end
        local wd, wn = a.W[hip], b.W[pn]
        local cx, cy, cz, cw = qmul(-wn[1], -wn[2], -wn[3], wn[4], wd[1], wd[2], wd[3], wd[4])      -- the fighter's hips as the body's lie
        local dheight = 0
        for i = 0, D.n - 1 do if a.real[i] then dheight = math.max(dheight, -a.W[i][6]) end end
        if dheight <= 0 then return out end
        local size = height / dheight
        local function here(x, y, z) return qrot(-wn[1], -wn[2], -wn[3], wn[4], x, y, z) end      -- (as the body's hips see it)
        local ux, uy, uz = here(0, 1, 0)             -- down
        -- every strip of cloth, as the hips see it standing: where it hangs from, how far out and down it ends, which way out is
        for _, c in ipairs(cloth) do
            local tip = c.y
            for i = c.y + 1, N.n - 1 do
                local x = i
                while x > c.y and x >= 0 do x = b.up[x] end
                if x == c.y and b.real[i] and b.W[i][6] > b.W[tip][6] then tip = i end
            end
            local px, py, pz = here(b.W[c.y][5] - hw[5], b.W[c.y][6] - hw[6], b.W[c.y][7] - hw[7])
            local tx, ty, tz = here(b.W[tip][5] - hw[5], b.W[tip][6] - hw[6], b.W[tip][7] - hw[7])
            local h0, h1 = px * ux + py * uy + pz * uz, tx * ux + ty * uy + tz * uz
            local ox, oy, oz = tx - h1 * ux, ty - h1 * uy, tz - h1 * uz
            local l = math.sqrt(ox * ox + oy * oy + oz * oz)
            if tip ~= c.y and l > 1e-4 and h1 - h0 > 0.05 * height then
                ox, oy, oz = ox / l, oy / l, oz / l
                c.out = {ox, oy, oz}
                c.h0, c.r0 = h0, px * ox + py * oy + pz * oz
                c.len = math.sqrt((l - c.r0) ^ 2 + (h1 - h0) ^ 2)
                c.hang = math.atan2(l - c.r0, h1 - h0)
                c.axis = {uy * oz - uz * oy, uz * ox - ux * oz, ux * oy - uy * ox}      -- (turning about it lifts the strip outward)
            end
        end
        local function rel(W, x)                     -- where a bone of the fighter is, as his hips see it
            local h, s2 = W[hip], W[x]
            return qrot(-h[1], -h[2], -h[3], h[4], s2[5] - h[5], s2[6] - h[6], s2[7] - h[7])
        end
        local feet = {f1, f2}
        local gap, most = 0.025 * height, math.rad(80)
        for kind, g in pairs(G) do
            if g.bones[legs[1].thigh] or g.bones[legs[2].thigh] then
                local t = {fr = g.fr, bones = {}, part = {}, skip = skip}
                local lift = {}
                for n2 in ipairs(cloth) do lift[n2] = {} end
                for f = 0, g.fr - 1 do
                    local W = F.posed(D, g, f)
                    local pts = {}
                    for i, l in ipairs(legs) do      -- along each leg: half down the thigh, the knee, two on the shin, the ankle
                        local t1, t2, t3 = rel(W, l.thigh)
                        local k1, k2, k3 = rel(W, l.knee)
                        local a1, a2, a3 = rel(W, feet[i])
                        for _, q in ipairs({{(t1 + k1) / 2, (t2 + k2) / 2, (t3 + k3) / 2}, {k1, k2, k3}, {k1 + (a1 - k1) / 3, k2 + (a2 - k2) / 3, k3 + (a3 - k3) / 3},
                            {k1 + (a1 - k1) * 2 / 3, k2 + (a2 - k2) * 2 / 3, k3 + (a3 - k3) * 2 / 3}, {a1, a2, a3}}) do
                            local x, y, z = qrot(cx, cy, cz, cw, q[1], q[2], q[3])
                            pts[#pts + 1] = {x * size, y * size, z * size}
                        end
                    end
                    for n2, c in ipairs(cloth) do
                        local need = 0
                        if c.out then
                            for _, q in ipairs(pts) do
                                local h = q[1] * ux + q[2] * uy + q[3] * uz
                                local sx, sy, sz = q[1] - h * ux, q[2] - h * uy, q[3] - h * uz
                                local far = math.sqrt(sx * sx + sy * sy + sz * sz)
                                if far > 1e-4 then
                                    local r = sx * c.out[1] + sy * c.out[2] + sz * c.out[3]
                                    local near = math.max(0, math.min(1, (r / far - 0.25) / 0.6))      -- (a leg lifts the cloth that lies its way)
                                    local deep = h - c.h0
                                    if near > 0 and math.sqrt((r - c.r0) ^ 2 + deep * deep) < c.len * 1.15 then
                                        local want = math.atan2(r + gap - c.r0, math.max(deep, 1e-4)) - c.hang
                                        need = math.max(need, math.min(most, want) * near)
                                    end
                                end
                            end
                        end
                        lift[n2][f + 1] = need
                    end
                end
                for n2, c in ipairs(cloth) do
                    local rows = {{}, {}, {}, {}, 0, 0, 0, 1, 1, 1}
                    for f = 1, g.fr do                -- (evened out a little from one moment to the next: cloth doesn't jump)
                        local v = lift[n2]
                        local half = (v[f] * 0.5 + (v[f - 1] or v[f]) * 0.25 + (v[f + 1] or v[f]) * 0.25) / 2
                        local sn = c.axis and math.sin(half) or 0
                        rows[1][f], rows[2][f], rows[3][f], rows[4][f] = (c.axis and c.axis[1] or 0) * sn, (c.axis and c.axis[2] or 0) * sn, (c.axis and c.axis[3] or 0) * sn, math.cos(c.axis and half or 0)
                    end
                    t.bones[c.y] = rows
                end
                local name = g.part[legs[1].thigh] or g.part[legs[2].thigh]
                for _, c in ipairs(cloth) do t.part[c.y] = name end
                out[kind] = t
            end
        end
        return out
    end
    -- One of the body's own motions with more bones moving in it: the ones that were added (lights that circle, what it holds).
    -- The game plays a body's own way of standing or walking as it is, so what the added bones do has to be inside it; they are
    -- told there what the fighter's motion of that kind tells them, stretched to this motion's length.
    -- more: {fr, bones} as F.tracks gives
    function F.graft(part, more)
        local d = part:sub(17)
        if #d < 10 then return part end
        local el, fr = d:byte(3) + d:byte(4) * 256, math.max(d:byte(5) + d:byte(6) * 256, 1)
        if #d < 10 + el * 84 then return part end
        local has, list = {}, {}
        for i = 0, el - 1 do has[u32(d, 11 + i * 84)] = true end
        for bone in pairs(more.bones) do if not has[bone] then list[#list + 1] = bone end end
        if #list == 0 then return part end
        table.sort(list)
        local up, to = #list * 21, el + #list
        local tail = d:sub(11 + el * 84)
        tail = tail .. ('\0'):rep((4 - #tail % 4) % 4)
        local at, rows_out = to * 21 + #tail / 4, {}
        local out = {d:sub(1, 2), string.char(to % 256, math.floor(to / 256)), d:sub(5, 10)}
        for i = 0, el - 1 do
            local o = 11 + i * 84
            local w = {d:sub(o, o + 3)}
            for k = 1, 20 do
                local v = u32(d, o + k * 4)
                w[#w + 1] = ((k <= 4 or k >= 9 and k <= 11 or k >= 15 and k <= 17) and v > 0 and v < 0x80000000) and le32(v + up) or d:sub(o + k * 4, o + k * 4 + 3)
            end
            out[#out + 1] = table.concat(w)
        end
        local function at_frame(row, f)                -- (the fighter's motion, at the same point of this one's length)
            if type(row) ~= 'table' then return row end
            if fr <= 1 or more.fr <= 1 then return row[1] end
            local x = f / (fr - 1) * (more.fr - 1)
            local a = math.floor(x)
            local b = math.min(a + 1, more.fr - 1)
            return row[a + 1] + (row[b + 1] - row[a + 1]) * (x - a)
        end
        for _, bone in ipairs(list) do
            local rows = more.bones[bone]
            -- (a turn is four numbers that belong together: between two frames they're taken the short way round, and kept a turn)
            if fr > 1 and more.fr > 1 and (type(rows[1]) == 'table' or type(rows[2]) == 'table' or type(rows[3]) == 'table' or type(rows[4]) == 'table') then
                local function q(f) local t = {} for k = 1, 4 do t[k] = type(rows[k]) == 'table' and rows[k][f + 1] or rows[k] end return t end
                local l = {{}, {}, {}, {}}
                for f = 0, fr - 1 do
                    local x = f / (fr - 1) * (more.fr - 1)
                    local a = math.floor(x)
                    local u, v = q(a), q(math.min(a + 1, more.fr - 1))
                    local sign = (u[1] * v[1] + u[2] * v[2] + u[3] * v[3] + u[4] * v[4]) < 0 and -1 or 1
                    local t, len = {}, 0
                    for k = 1, 4 do t[k] = u[k] + (v[k] * sign - u[k]) * (x - a); len = len + t[k] * t[k] end
                    len = math.sqrt(len); if len < 1e-9 then len = 1 end
                    for k = 1, 4 do l[k][f + 1] = t[k] / len end
                end
                rows = {l[1], l[2], l[3], l[4], rows[5], rows[6], rows[7], rows[8], rows[9], rows[10]}
                rows.done = true
            end
            local ix, base = {}, {}
            for k = 1, 10 do
                if type(rows[k]) == 'table' and fr > 1 then
                    local l = {}
                    for f = 0, fr - 1 do l[f + 1] = p32((rows.done and k <= 4) and rows[k][f + 1] or at_frame(rows[k], f)) end
                    ix[k], base[k] = le32(at), p32(k == 4 and 1 or (k >= 8 and 1 or 0))
                    rows_out[#rows_out + 1] = table.concat(l); at = at + fr
                else ix[k], base[k] = le32(0), p32(at_frame(rows[k], 0)) end
            end
            out[#out + 1] = le32(bone) .. ix[1] .. ix[2] .. ix[3] .. ix[4] .. base[1] .. base[2] .. base[3] .. base[4]
                .. ix[5] .. ix[6] .. ix[7] .. base[5] .. base[6] .. base[7] .. ix[8] .. ix[9] .. ix[10] .. base[8] .. base[9] .. base[10]
        end
        out[#out + 1] = tail
        out[#out + 1] = table.concat(rows_out)
        local body = table.concat(out)
        body = body .. ('\0'):rep((16 - (#body + 16) % 16) % 16)
        local v = u32(part, 5)
        local _, was = head(v)
        return part:sub(1, 4) .. le32(v - was / 16 * 128 + (#body + 16) / 16 * 128) .. part:sub(9, 16) .. body
    end
    local function fights(r) return r.sch > 0 and r.at and r.btl end
    local function note(r)                           -- (which of its motions matter)
        for _, m in ipairs(r.mo) do if m:find('^at%d$') then r.at = true elseif m == 'btl' then r.btl = true end end
        return r
    end

    ---------------------------------------------------------------- every model once: kept in data/fighters.txt
    local function file() return windower.addon_path .. 'data/fighters.txt' end
    local function index()
        F.by, F.near = {}, {}
        for n, r in pairs(F.db or {}) do
            if r.sig and fights(r) then
                F.by[r.sig] = F.by[r.sig] or {}; table.insert(F.by[r.sig], n)
                F.near[r.close] = F.near[r.close] or {}; table.insert(F.near[r.close], n)
            end
        end
    end
    local function like_file() return windower.addon_path .. 'data/fighters_like2.txt' end
    local function skeleton(n)                       -- (one read for each kind of skeleton)
        local r = F.db[n]
        if F.sk[r.sig] == nil then local p = F.path(n); F.sk[r.sig] = p ~= '' and F.bones(F.game() .. p) or false end
        return F.sk[r.sig]
    end
    local function shape(n)
        local r = F.db[n]
        F.sh = F.sh or {}
        if F.sh[r.sig] == nil then local B = skeleton(n); F.sh[r.sig] = B and F.shape(B) or false end
        return F.sh[r.sig]
    end
    local function save_like()                       -- (six windows may write it: each its own first; what's in it is the same in all)
        local n = 0
        for _ in pairs(F.db) do n = n + 1 end
        local tmp = like_file() .. '.' .. (e.who() or 'x') .. '.tmp'
        local f = io.open(tmp, 'w')
        if not f then return end
        f:write('#', n, '\n')
        for sig, q in pairs(F.like) do f:write(sig, '|', q.k, '|', q.how or '', '|', table.concat(q, ','), '\n') end
        f:close()
        os.remove(like_file())
        if not os.rename(tmp, like_file()) then os.remove(tmp) end
    end
    local function alone(n)                          -- nobody has its skeleton, and it has enough bones to be somebody
        local r = F.db[n]
        return r.sig and not fights(r) and (r.bones or 0) >= 24 and not F.by[r.sig] and not F.near[r.close]
    end
    -- A body nobody has the skeleton of: is a fighter built the same where it matters? First the very same bones under a robe or a
    -- hat of its own ('same'); then the same kind of body in another size or cut ('like'). Kept in data/fighters_like.txt
    function F.seek(n)
        local r = F.db[n]
        if F.like[r.sig] then return F.like[r.sig] end
        local q = {k = 0}
        local N = skeleton(n)
        if N then
            local reps = {}
            for sig, l in pairs(F.by) do if F.db[l[1]].bones >= 24 then reps[#reps + 1] = sig end end
            table.sort(reps)
            for _, sig in ipairs(reps) do
                local D = skeleton(F.by[sig][1])
                if D then
                    local _, k = F.match(D, N)
                    if k >= 24 and k >= N.n * 0.3 then
                        if k > q.k then q = {k = k, how = 'same', sig} elseif k == q.k then q[#q + 1] = sig end
                    end
                end
            end
            if q.k == 0 then
                local b = shape(n)
                local real, found = 0, {}
                for i = 0, b.n - 1 do if b.real[i] then real = real + 1 end end
                for _, sig in ipairs(reps) do
                    local a = shape(F.by[sig][1])
                    if a then
                        local _, k, cost = F.match_shape(a, b)
                        if k >= 24 and k >= real * 0.4 then found[#found + 1] = {sig, k, cost} end
                    end
                end
                -- (grown-ups of every race are near enough to a child or a merchant: the nearest first, the rest for their names)
                table.sort(found, function(u, v) if u[2] - u[3] * 100 ~= v[2] - v[3] * 100 then return u[2] - u[3] * 100 > v[2] - v[3] * 100 end return u[1] < v[1] end)
                if found[1] then
                    q = {k = found[1][2], how = 'like'}
                    for i = 1, math.min(#found, 12) do if found[i][2] >= found[1][2] * 0.7 then q[#q + 1] = found[i][1] end end
                end
            end
        end
        F.like[r.sig] = q
        return q
    end
    function F.look_alike(after)                     -- all of them, one each frame
        if F.path(0) == '' and F.path(82) == '' then return end
        local todo, seen = {}, {}
        for n, r in pairs(F.db) do
            if alone(n) and not seen[r.sig] and not F.like[r.sig] then seen[r.sig] = true; todo[#todo + 1] = n end
        end
        table.sort(todo)
        F.job2 = {todo = todo, i = 1, after = after}
    end
    local function look_tick()
        local j = F.job2
        local n = j.todo[j.i]
        if not n then
            F.job2, F.sk, F.sh = nil, {}, {}
            save_like()
            if j.after then j.after() end
            return
        end
        F.seek(n)
        j.i = j.i + 1
    end
    function F.load()
        F.db = nil
        local f = io.open(file(), 'r')
        if f then
            local db = {}
            for l in f:lines() do
                local n, sig, close, bones, skel, sch, mo = l:match('^(%d+)|(%x*)|(%w*)|(%d+)|([^|]*)|(%d+)|(.*)$')
                if n then
                    local r = {sig = sig ~= '' and sig or nil, close = close, bones = tonumber(bones), skel = skel, sch = tonumber(sch), mo = {}}
                    for m in mo:gmatch('%S+') do r.mo[#r.mo + 1] = m end
                    db[tonumber(n)] = note(r)
                end
            end
            f:close()
            if next(db) then F.db = db end
        end
        index()
        F.dress_db()
        F.like, F.sk, F.sh, F.job2 = {}, {}, {}, nil
        if F.db then
            local n = 0
            for _ in pairs(F.db) do n = n + 1 end
            f = io.open(like_file(), 'r')
            local head_ok = false
            if f then
                for l in f:lines() do
                    if l == '#' .. n then head_ok = true end
                    local sig, k, how, ds = l:match('^(%x+)|(%d+)|(%a*)|([%x,]*)$')
                    if sig and head_ok then F.like[sig] = {k = tonumber(k), how = how ~= '' and how or nil}; for d in ds:gmatch('%x+') do table.insert(F.like[sig], d) end end
                end
                f:close()
            end
        end
        F.built, F.files, F.moves, F.way, F.twin, F.quick = {}, {}, {}, {}, {}, {}
        f = io.open(F.root() .. '/built90.txt', 'r')
        if f then
            for l in f:lines() do
                local n, d, p, _, mv, way, tw = l:match('^(%d+)|(%d+)|([^|]*)|?([^|]*)|?([%d,]*)|?(%a*)|?(%d*)')
                if n and F.QUICK[tonumber(n)] then F.quick[tonumber(n)], F.files[tonumber(n)] = true, p      -- (only its swings are other ones)
                elseif n then
                    n = tonumber(n)
                    F.twin[n] = tonumber(tw)
                    F.built[n], F.files[n], F.moves[n] = tonumber(d), p, {}
                    F.way[n] = way == 'onto' and 'onto' or nil
                    for x in (mv or ''):gmatch('%d+') do F.moves[n][tonumber(x)] = true end
                end
            end
            f:close()
        end
        for n, q in pairs(F.DRESSED) do if F.built[n] and not (F.moves[n] or {})[q.ver] then F.built[n] = nil end end      -- (its costume changed: made anew)
        local m = e.dll()
        if m and m.overlay then m.overlay(F.root()) end
    end
    function F.scan()                                -- started here; F.tick does it, a few files at a time
        if F.path(0) == '' and F.path(82) == '' then return false end
        F.job = {n = 0, db = {}, seen = 0}
        return true
    end
    function F.tick()
        if F.job2 and not F.job then look_tick() end
        local j = F.job
        if not j then return end
        local game = F.game()
        for _ = 1, 8 do
            if j.n > 4465 then
                F.job = nil
                local f = io.open(file() .. '.tmp', 'w')
                if f then
                    for n, r in pairs(j.db) do f:write(('%d|%s|%s|%d|%s|%d|%s\n'):format(n, r.sig or '', r.close or '', r.bones or 0, r.skel or '', r.sch, table.concat(r.mo, ' '))) end
                    f:close()
                    os.remove(file()); os.rename(file() .. '.tmp', file())
                end
                os.remove(like_file())
                F.load()
                local seen = j.seen
                F.look_alike(function() F.report(seen) end)
                if not F.job2 then F.report(seen) end
                return
            end
            local p = F.path(j.n)
            if p ~= '' then
                local r = F.peek(game .. p)
                if r and r.sig then j.db[j.n] = note(r); j.seen = j.seen + 1 end
            end
            j.n = j.n + 1
        end
    end
    function F.report(seen)
        local can, teach, alone = F.count()
        e.msg(('Looked at %d models: %d fight already, %d can be taught by one with the same body or one built like it, %d have nobody to learn from.'):format(seen, can, teach, alone))
    end
    function F.count()
        local can, teach, alone = 0, 0, 0
        for n, r in pairs(F.db or {}) do if fights(r) then can = can + 1 elseif F.donor(n) then teach = teach + 1 else alone = alone + 1 end end
        return can, teach, alone
    end

    ---------------------------------------------------------------- who to learn from
    local function first_word(n) return ((e.name(n) or ''):match('^%a+') or ''):lower() end
    -- Some bodies have a teacher that suits them better than the nearest: the Star Sybil floats and casts like Shantotto II
    local PREFER = {miko = 'shan'}
    function F.fit(d, n)                             -- can d teach n? -> how many bones pair, how ('same' places | 'like' bodies)
        F.fits = F.fits or {}
        local key = d .. '>' .. n
        if F.fits[key] == nil then
            local res = false
            local D, N = skeleton(d), skeleton(n)
            if D and N then
                local _, k = F.match(D, N)
                if k >= 24 and k >= N.n * 0.3 then res = {k, 'same'}
                else
                    local _, k2 = F.match_shape(shape(d), shape(n))
                    if k2 >= 24 then res = {k2, 'like'} end
                end
            end
            F.fits[key] = res
        end
        if F.fits[key] then return F.fits[key][1], F.fits[key][2] end
    end
    function F.wanted(n)                             -- the teacher you chose for it, or the one that suits it | nil
        local r = F.db[n]
        local d = e.teacher and e.teacher(n)
        if d == 0 then return nil end                -- (you said: the nearest one)
        if d and d ~= n and F.can_fight(d) and F.fit(d, n) then return d end
        local skel = PREFER[(r.skel or ''):gsub('%s+$', '')]
        if skel then
            local best
            for x, q in pairs(F.db) do
                if (q.skel or ''):gsub('%s+$', '') == skel and fights(q) and not F.bad[x] and (not best or #q.mo > #F.db[best].mo) then best = x end
            end
            if best and F.fit(best, n) then return best end
        end
    end
    function F.donor(n)                              -- a model number, and whether its body is the very same (else: the same bones, other proportions)
        if F.FLOATS[n] or F.DRESSED[n] then return nil end
        local r = F.db and F.db[n]
        if not r or not r.sig or fights(r) then return nil end
        local w = F.force and F.force[n] or F.wanted(n)
        if w then local k, how = F.fit(w, n); return w, false, k, how end
        local best, score, same = nil, -1, false
        local function try(list, exact)
            for _, d in ipairs(list or {}) do
                local q = F.db[d]
                local s = #q.mo + (first_word(d) ~= '' and first_word(d) == first_word(n) and 100 or 0) - d / 100000
                if d ~= n and not F.bad[d] and s > score then best, score, same = d, s, exact end
            end
        end
        try(F.by[r.sig], true)
        if not best then try(F.near[r.close], false) end
        if not best and F.like[r.sig] then
            local mine = first_word(n)
            for rank, d in ipairs(F.like[r.sig]) do      -- one of its own name first (Cid from Cid), else the nearest body
                for _, x in ipairs(F.by[d] or {}) do
                    if not F.bad[x] then
                        local sc = #F.db[x].mo - rank * 3 + (mine ~= '' and first_word(x) == mine and 10000 or 0) - x / 100000      -- (one that has every attack and spell, before a nearer one with a single swing)
                        if not best or sc > score then best, score = x, sc end
                    end
                end
            end
            if best then return best, false, F.like[r.sig].k, F.like[r.sig].how end
        end
        return best, same
    end
    function F.can_fight(n) local r = F.db and F.db[n]; return r ~= nil and fights(r) end

    ---------------------------------------------------------------- the new file
    local parts
    function F.parts(data) return parts(data) end
    function parts(data)
        local t, i, n = {}, 1, #data
        while i + 15 <= n do
            local kind, len = head(u32(data, i + 4))
            if len < 16 or i + len - 1 > n then return nil end
            t[#t + 1] = {name = data:sub(i, i + 3), kind = kind, from = i, to = i + len - 1}
            i = i + len
        end
        return i == n + 1 and t or nil
    end
    local function read(path) local f = io.open(path, 'rb'); if not f then return nil end local d = f:read('*a'); f:close(); return d end
    ---------------------------------------------------------------- the body's look on its teacher's bones
    -- A teacher's special moves bring motions of their own, made for the teacher's bones: its numbers, and the way each one lies.
    -- The game plays those and nothing else, so a body with other bones is bent out of shape by them. So the body gets the teacher's
    -- skeleton instead: every bone with the teacher's number and lie, moved to where the body's own bone is, and every corner of the
    -- body's skin is told where it is as its new bone sees it. Standing still it looks exactly as it did; the teacher's motions,
    -- whichever file they are in, move it as they move the teacher. Bones only the body has (hair, sleeves) go behind the teacher's.
    -- -> what F.merge needs for it | nil, why (more than 128 bones, a skin it can't read)
    local function chunk_with(part, body)             -- the same part with other contents
        body = body .. ('\0'):rep((16 - #body % 16) % 16)
        local v = u32(part, 5)
        local _, was = head(v)
        return part:sub(1, 4) .. le32(v - was / 16 * 128 + (#body + 16) / 16 * 128) .. part:sub(9, 16) .. body
    end
    local function reskin(part, nm, C, st, grow)            -- a mesh for the new bones: their numbers, and each corner as its new bone sees it
        local d = part:sub(17)
        if #d < 64 then return nil end
        local function u16(i) return d:byte(i) + d:byte(i + 1) * 256 end
        local function w16(v) return string.char(v % 256, math.floor(v / 256)) end
        local flag = u16(3)
        local listed, cloth, mirror = math.floor(flag / 128) % 2 == 1, flag % 128 == 1, u16(5) ~= 0
        local s0, c0, s1, c1, s2, s3, s4 = u32(d, 7) * 2, u16(11), u32(d, 13) * 2, u16(17), u32(d, 19) * 2, u32(d, 25) * 2, u32(d, 31) * 2
        if s0 ~= 64 or s1 ~= s0 + c0 * 2 or s2 ~= s1 + c1 * 2 or s3 ~= s2 + 4 or s2 + 4 > #d then return nil end      -- (laid out as every one seen so far)
        local w1, w2 = u16(s2 + 1), u16(s2 + 3)
        local n = w1 + w2
        local one, two = cloth and 12 or 24, cloth and 32 or 56
        local vend = s4 + w1 * one + w2 * two
        if n > 20000 or s4 ~= s3 + n * 4 or vend > #d then return nil end
        local function bone(k) if listed then if k >= c1 then return nil end return u16(s1 + 1 + k * 2) end return k end
        grow = grow or 1
        local function turn(y, x, yy, z) local c = y and C[y]; if not c then return x, yy, z end return qrot(c[1], c[2], c[3], c[4], x, yy, z) end
        local function place(x, y, z) return x * grow, y * grow, z * grow end      -- (where a corner is: for the bigger body)
        local function flip(ax, x, y, z) if ax == 1 then return -x, y, z elseif ax == 2 then return x, -y, z elseif ax == 3 then return x, y, -z end return x, y, z end
        -- A mesh can be half a body, drawn a second time mirrored on the bones of the other side. Seen from the new bones the two
        -- sides needn't mirror each other any more, so such a mesh is written out whole: every corner twice, each for its own bone
        local refs, single, double = {{}, {}}, {{}, {}}, {{}, {}}
        local p = s4
        for i = 0, n - 1 do
            local r0, r1 = u16(s3 + 1 + i * 4), u16(s3 + 3 + i * 4)
            for half = 1, mirror and 2 or 1 do
                local k0, k1, a0, a1 = r0 % 128, r1 % 128, 0, 0
                if half == 2 then k0, k1, a0, a1 = math.floor(r0 / 128) % 128, math.floor(r1 / 128) % 128, math.floor(r0 / 16384), math.floor(r1 / 16384) end
                local y0, y1 = bone(k0), bone(k1)
                local v0, v1 = k0, k1
                if not listed then v0, v1 = nm[k0] or 0, nm[k1] or 0 end
                if mirror then refs[half][#refs[half] + 1] = w16(v0 + v0 * 128) .. w16(v1 + v1 * 128)
                else refs[1][#refs[1] + 1] = w16(v0 + (listed and math.floor(r0 / 128) % 128 or nm[math.floor(r0 / 128) % 128] or 0) * 128 + math.floor(r0 / 16384) * 16384)
                    .. w16(v1 + (listed and math.floor(r1 / 128) % 128 or nm[math.floor(r1 / 128) % 128] or 0) * 128 + math.floor(r1 / 16384) * 16384) end
                if i < w1 then
                    local x, y, z = place(turn(y0, flip(a0, f32(d, p + 1), f32(d, p + 5), f32(d, p + 9))))
                    local t = p32(x) .. p32(y) .. p32(z)
                    if not cloth then x, y, z = turn(y0, flip(a0, f32(d, p + 13), f32(d, p + 17), f32(d, p + 21))); t = t .. p32(x) .. p32(y) .. p32(z) end
                    single[half][#single[half] + 1] = t
                else
                    local ax, ay, az = place(turn(y0, flip(a0, f32(d, p + 1), f32(d, p + 9), f32(d, p + 17))))
                    local bx, by, bz = place(turn(y1, flip(a1, f32(d, p + 5), f32(d, p + 13), f32(d, p + 21))))
                    local t = p32(ax) .. p32(bx) .. p32(ay) .. p32(by) .. p32(az) .. p32(bz) .. d:sub(p + 25, p + 32)
                    if not cloth then
                        ax, ay, az = turn(y0, flip(a0, f32(d, p + 33), f32(d, p + 41), f32(d, p + 49)))
                        bx, by, bz = turn(y1, flip(a1, f32(d, p + 37), f32(d, p + 45), f32(d, p + 53)))
                        t = t .. p32(ax) .. p32(bx) .. p32(ay) .. p32(by) .. p32(az) .. p32(bz)
                    end
                    double[half][#double[half] + 1] = t
                end
            end
            p = p + (i < w1 and one or two)
        end
        local table_ = {}
        for i = 0, c1 - 1 do local y = u16(s1 + 1 + i * 2); table_[#table_ + 1] = w16(listed and (nm[y] or 0) or y) end
        -- the triangles: as they are, or each one again for the other side (the other way round, as a mirror shows it)
        local polys
        if not mirror then polys = d:sub(s0 + 1, s1)
        else
            local function O(i) if i < w1 then return i end return 2 * w1 + (i - w1) end
            local function M(i) if i < w1 then return w1 + i end return 2 * w1 + w2 + (i - w1) end
            local P, q, stop = {}, s0, s1
            while q + 2 <= stop do
                local cmd = u16(q + 1)
                local hi = bit.band(cmd, 0x80f0)
                if hi == 0x8010 then P[#P + 1] = d:sub(q + 1, q + 46); q = q + 46
                elseif hi == 0x8000 then P[#P + 1] = d:sub(q + 1, q + 18); q = q + 18
                elseif cmd == 0x54 or cmd == 0x43 then
                    local k, sz = u16(q + 3), cmd == 0x54 and 30 or 10
                    if q + 4 + k * sz > stop or k * 2 > 65535 then return nil end
                    P[#P + 1] = w16(cmd) .. w16(k * 2)
                    for i = 0, k - 1 do
                        local o = q + 4 + i * sz
                        local a_, b_, e_ = u16(o + 1), u16(o + 3), u16(o + 5)
                        if a_ >= n or b_ >= n or e_ >= n then return nil end
                        P[#P + 1] = w16(O(a_)) .. w16(O(b_)) .. w16(O(e_)) .. d:sub(o + 7, o + sz)
                        if cmd == 0x54 then P[#P + 1] = w16(M(a_)) .. w16(M(e_)) .. w16(M(b_)) .. d:sub(o + 7, o + 14) .. d:sub(o + 23, o + 30) .. d:sub(o + 15, o + 22)
                        else P[#P + 1] = w16(M(a_)) .. w16(M(e_)) .. w16(M(b_)) .. d:sub(o + 7, o + 10) end
                    end
                    q = q + 4 + k * sz
                elseif cmd == 0x5453 or cmd == 0x4353 then      -- a strip: as single triangles
                    local k, has = u16(q + 3), cmd == 0x5453
                    local o = q + 4
                    local long = 6 + (has and 24 or 4) + (k - 1) * (has and 10 or 2)
                    if k < 1 or o + long > stop or k * 2 > 65535 then return nil end
                    local a_, b_, e_ = u16(o + 1), u16(o + 3), u16(o + 5)
                    local A, B2, E2, rest4
                    if has then A, B2, E2 = d:sub(o + 7, o + 14), d:sub(o + 15, o + 22), d:sub(o + 23, o + 30) else rest4 = d:sub(o + 7, o + 10) end
                    P[#P + 1] = w16(has and 0x54 or 0x43) .. w16(k * 2)
                    local function tri(x, y, z, ux, uy, uz)
                        if x >= n or y >= n or z >= n then return false end
                        if has then
                            P[#P + 1] = w16(O(x)) .. w16(O(y)) .. w16(O(z)) .. ux .. uy .. uz
                            P[#P + 1] = w16(M(x)) .. w16(M(z)) .. w16(M(y)) .. ux .. uz .. uy
                        else
                            P[#P + 1] = w16(O(x)) .. w16(O(y)) .. w16(O(z)) .. rest4
                            P[#P + 1] = w16(M(x)) .. w16(M(z)) .. w16(M(y)) .. rest4
                        end
                        return true
                    end
                    if not tri(a_, b_, e_, A, B2, E2) then return nil end
                    local at = o + 6 + (has and 24 or 4)
                    for i = 0, k - 2 do
                        local z = u16(at + 1)
                        local U = has and d:sub(at + 3, at + 10) or nil
                        at = at + (has and 10 or 2)
                        a_, b_, e_ = b_, e_, z
                        if has then A, B2, E2 = B2, E2, U end
                        local ok
                        if i % 2 == 0 then ok = tri(b_, a_, e_, B2, A, E2) else ok = tri(a_, b_, e_, A, B2, E2) end
                        if not ok then return nil end
                    end
                    q = o + long
                else P[#P + 1] = d:sub(q + 1, stop); q = stop end
            end
            polys = table.concat(P)
            if #polys % 2 == 1 then return nil end
        end
        local w1n, w2n = mirror and w1 * 2 or w1, mirror and w2 * 2 or w2
        local verts = table.concat(single[1]) .. table.concat(single[2]) .. table.concat(double[1]) .. table.concat(double[2])
        local rf
        if mirror then
            -- (corners in the order the game wants them: those on one bone first)
            local a1, b1, a2, b2 = {}, {}, {}, {}
            for i = 1, n do if i <= w1 then a1[#a1 + 1] = refs[1][i]; a2[#a2 + 1] = refs[2][i] else b1[#b1 + 1] = refs[1][i]; b2[#b2 + 1] = refs[2][i] end end
            rf = table.concat(a1) .. table.concat(a2) .. table.concat(b1) .. table.concat(b2)
        else rf = table.concat(refs[1]) end
        local n2 = w1n + w2n
        local t1 = 64 + #polys
        local t2 = t1 + c1 * 2
        local t3 = t2 + 4
        local t4 = t3 + n2 * 4
        local tend = t4 + #verts
        local headb = d:sub(1, 4) .. (mirror and w16(0) or d:sub(5, 6))
            .. le32(32) .. w16(#polys / 2) .. le32(t1 / 2) .. w16(c1) .. le32(t2 / 2) .. d:sub(23, 24) .. le32(t3 / 2) .. w16(n2 * 2) .. le32(t4 / 2) .. w16(#verts / 2)
        local more = d:sub(37, 64)
        local was = vend / 2
        for _, at in ipairs({1, 11}) do
            if u32(more, at) == was then more = more:sub(1, at - 1) .. le32(tend / 2) .. more:sub(at + 4) end
        end
        if #verts % 2 == 1 or n2 * 2 > 65535 or #polys / 2 > 65535 or #verts / 2 > 65535 then return nil end
        local body = headb .. more .. polys .. table.concat(table_) .. w16(w1n) .. w16(w2n) .. rf .. verts
        if st and mirror then st.whole = (st.whole or 0) + 1 end
        return chunk_with(part, body)
    end
    local function turned(rows, c)                   -- a bone's turns in a motion, as another parent sees them
        local out = {{}, {}, {}, {}, rows[5], rows[6], rows[7], rows[8], rows[9], rows[10]}
        local n = 1
        for k = 1, 4 do if type(rows[k]) == 'table' then n = math.max(n, #rows[k]) end end
        local function v(k, f) local r = rows[k]; if type(r) == 'table' then return r[f] or r[#r] end return r end
        for f = 1, n do
            local x, y, z, w = qmul(c[1], c[2], c[3], c[4], v(1, f), v(2, f), v(3, f), v(4, f))
            x, y, z, w = qmul(x, y, z, w, -c[1], -c[2], -c[3], c[4])
            out[1][f], out[2][f], out[3][f], out[4][f] = x, y, z, w
        end
        return out
    end
    function F.onto(mine, theirs, D, N, a, b, m, scale, o)
        o = o or {}
        -- The body is made as big as its teacher, and the file says "show it this much smaller" (every model's file has its
        -- sizes in percent). So everything the teacher's motions say in the teacher's measure, in whatever file they are, comes
        -- out right for this body: how far it leaps, where the sword and the horn are, how high it rises
        local shrink = scale
        local grow = 1 / math.max(scale, 0.05)
        scale = 1
        if m[0] ~= 0 then return nil, 'the two bodies don\'t start alike' end
        local A, B = parts(mine), parts(theirs)
        if not A or not B then return nil, 'a file isn\'t laid out as expected' end
        local skD, skN
        for _, c in ipairs(B) do if c.kind == 0x29 then skD = theirs:sub(c.from, c.to); break end end
        for _, c in ipairs(A) do if c.kind == 0x29 then skN = mine:sub(c.from, c.to); break end end
        if not skD or not skN or not D.ref_at then return nil, 'no skeleton' end
        local inv = {}
        for x, y in pairs(m) do if inv[y] ~= nil or x >= D.n or y >= N.n then return nil, 'the pairs of bones aren\'t one to one' end inv[y] = x end
        for x = 1, D.n - 1 do if a.up[x] >= x then return nil, 'the fighter\'s bones aren\'t in order' end end
        -- its own bones that stay: the ones its skin is on and the fighter has no partner for, and what they hang from
        local need = {}
        for _, c in ipairs(A) do
            if c.kind == 0x2a then
                local set = mesh_bones(mine:sub(c.from, c.to))
                if not set then return nil, 'a mesh couldn\'t be read' end
                for y in pairs(set) do if y < N.n then need[y] = true end end
            end
        end
        local keep = {}
        for y in pairs(need) do
            local z = y
            while z >= 0 and inv[z] == nil and not keep[z] do keep[z] = true; z = b.up[z] end
        end
        local app = {}
        for y = 0, N.n - 1 do if keep[y] then app[#app + 1] = y end end
        local total = D.n + #app
        if total > 128 then return nil, 'too many bones (' .. total .. ')' end
        local nm = {}
        for y, x in pairs(inv) do nm[y] = x end
        for i, y in ipairs(app) do nm[y] = D.n + i - 1 end
        -- Some bones lie at the feet in the fighter's skeleton and are put in their place by every motion (the hips of some
        -- bodies). So where a bone really is, is read from the fighter's stance: what its motions add is taken off the skeleton
        local stance = o.G and (o.G.btl or o.G.idl)
        local adds
        adds = function(x)
            local rows = stance and stance.bones[x]
            if not rows then return 0, 0, 0 end
            local function v(k) local q = rows[k]; if type(q) == 'table' then return q[1] or 0 end return q or 0 end
            return v(5), v(6), v(7)
        end
        local JD = {}                                -- where the fighter's bones are, standing in its stance (turned as in the skeleton)
        for x = 0, D.n - 1 do
            local px, ax, ay, az = a.up[x], adds(x)
            local tx, ty, tz = D[x][6] + ax, D[x][7] + ay, D[x][8] + az
            if px >= 0 then local wp = a.W[px]; local X, Y, Z = qrot(wp[1], wp[2], wp[3], wp[4], tx, ty, tz); JD[x] = {JD[px][1] + X, JD[px][2] + Y, JD[px][3] + Z}
            else JD[x] = {tx, ty, tz} end
        end
        -- A fighter that hovers in its stance (Shantotto II, a Moogle) does so through one bone between the ground and its head,
        -- lifted by every one of its fighting motions. That lift stays: the body hovers with it in a fight, and stands on the
        -- ground in its own motions. What the casting motions say of that bone is left out, so a spell is cast at the height
        -- the body is at: up there in a fight, on the ground otherwise
        local lift, hover = 0, nil
        do
            local hx = (a.ref[5] and not a.ref[5].zero and a.ref[5][1]) or (a.ref[22] and not a.ref[22].zero and a.ref[22][1])
            if hx and hx > 0 and hx < D.n then
                lift = JD[hx][2] - a.W[hx][6]
                local x, most = hx, 0.3
                while x and x > 0 do
                    local ax, ay, az = adds(x)
                    local l = math.sqrt(ax * ax + ay * ay + az * az)
                    if l > most and m[x] ~= nil then most, hover = l, x end
                    x = a.up[x]
                end
            end
            if math.abs(lift) < 0.3 or o.grounded then lift, hover = math.abs(lift) < 0.3 and 0 or lift, nil end
        end
        local stance_adds = adds
        adds = function(x) if x == hover then return 0, 0, 0 end return stance_adds(x) end
        -- where each bone is and how it lies, standing: the fighter's lie, the body's place
        local W, up = {}, {}
        for x = 0, D.n - 1 do
            local wd, px = a.W[x], a.up[x]
            local X, Y, Z
            if m[x] ~= nil then local wn = b.W[m[x]]; X, Y, Z = wn[5] * grow, wn[6] * grow, wn[7] * grow
            elseif px >= 0 then local wp = W[px]; X, Y, Z = wp[5] + (JD[x][1] - JD[px][1]) * scale, wp[6] + (JD[x][2] - JD[px][2]) * scale, wp[7] + (JD[x][3] - JD[px][3]) * scale
            else X, Y, Z = JD[x][1] * scale, JD[x][2] * scale, JD[x][3] * scale end
            W[x], up[x] = {wd[1], wd[2], wd[3], wd[4], X, Y, Z}, px
        end
        local recs, lies, sits = {}, {}, {}             -- (sits: how each new bone sits on its parent, standing)
        for x = 0, D.n - 1 do
            local r, px = skD:sub(21 + x * 30, 50 + x * 30), up[x]
            local tx, ty, tz = W[x][5], W[x][6], W[x][7]
            if px >= 0 then local wp = W[px]; tx, ty, tz = qrot(-wp[1], -wp[2], -wp[3], wp[4], tx - wp[5], ty - wp[6], tz - wp[7]) end
            local ax, ay, az = adds(x)
            tx, ty, tz = tx - ax * scale, ty - ay * scale, tz - az * scale
            lies[x] = {tx, ty, tz}
            do
                local q1, q2, q3, q4 = D[x][2], D[x][3], D[x][4], D[x][5]
                local l = math.sqrt(q1 * q1 + q2 * q2 + q3 * q3 + q4 * q4); if l < 1e-9 then l = 1 end
                sits[x] = {q1 / l, q2 / l, q3 / l, q4 / l, tx, ty, tz}
            end
            recs[#recs + 1] = r:sub(1, 18) .. p32(tx) .. p32(ty) .. p32(tz)
        end
        -- The body's legs aren't as long for its size as its teacher's, so in the teacher's stance its feet would hang a little
        -- over the ground or stand in it. The whole body is set down by as much (not one that hovers: that's meant to)
        if not hover and stance and math.abs(lift) < 0.3 then
            local f1, f2 = D.ref[8] and D.ref[8][1], D.ref[9] and D.ref[9][1]
            if f1 and f2 and f1 > 0 and f2 > 0 and f1 ~= f2 and f1 < D.n and f2 < D.n and m[f1] ~= nil and m[f2] ~= nil then
                local function v(rows, k2, base) local q = rows and rows[k2]; if type(q) == 'table' then return q[1] or base end return q or base end
                local P = {}
                for x = 0, D.n - 1 do
                    local sit, rows, px = sits[x], stance.bones[x], up[x]
                    local qx, qy, qz, qw = qmul(v(rows, 1, 0), v(rows, 2, 0), v(rows, 3, 0), v(rows, 4, 1), sit[1], sit[2], sit[3], sit[4])
                    local tx, ty, tz = sit[5] + v(rows, 5, 0), sit[6] + v(rows, 6, 0), sit[7] + v(rows, 7, 0)
                    if px >= 0 then
                        local wp = P[px]
                        local X, Y, Z = qrot(wp[1], wp[2], wp[3], wp[4], tx, ty, tz)
                        qx, qy, qz, qw = qmul(wp[1], wp[2], wp[3], wp[4], qx, qy, qz, qw)
                        P[x] = {qx, qy, qz, qw, wp[5] + X, wp[6] + Y, wp[7] + Z}
                    else P[x] = {qx, qy, qz, qw, tx, ty, tz} end
                end
                local off = math.max(P[f1][6] - W[f1][6], P[f2][6] - W[f2][6])      -- (the lower foot: up is toward less)
                local function path(x) local t = {} while x >= 0 do table.insert(t, 1, x); x = up[x] end return t end
                local p1, p2, k = path(f1), path(f2), 0
                while p1[k + 1] and p1[k + 1] == p2[k + 1] do k = k + 1 end
                local hip = p1[k]
                if hip and hip > 0 and math.abs(off) > 0.015 and math.abs(off) < 0.35 then
                    local px = up[hip]
                    local dx, dy, dz = 0, -off, 0
                    if px >= 0 then local wp = P[px]; dx, dy, dz = qrot(-wp[1], -wp[2], -wp[3], wp[4], 0, -off, 0) end
                    local sit = sits[hip]
                    sit[5], sit[6], sit[7] = sit[5] + dx, sit[6] + dy, sit[7] + dz
                    lies[hip] = {sit[5], sit[6], sit[7]}
                    recs[hip + 1] = recs[hip + 1]:sub(1, 18) .. p32(sit[5]) .. p32(sit[6]) .. p32(sit[7])
                end
            end
        end
        for i, y in ipairs(app) do
            local wn, py, idx = b.W[y], b.up[y], D.n + i - 1
            local np = py >= 0 and nm[py] or nil
            local r = skN:sub(21 + y * 30, 50 + y * 30)
            local qx, qy, qz, qw, tx, ty, tz = wn[1], wn[2], wn[3], wn[4], wn[5] * grow, wn[6] * grow, wn[7] * grow
            if np then
                local wp = W[np]
                qx, qy, qz, qw = qmul(-wp[1], -wp[2], -wp[3], wp[4], qx, qy, qz, qw)
                tx, ty, tz = qrot(-wp[1], -wp[2], -wp[3], wp[4], tx - wp[5], ty - wp[6], tz - wp[7])
            end
            W[idx], up[idx] = {wn[1], wn[2], wn[3], wn[4], wn[5] * grow, wn[6] * grow, wn[7] * grow}, np or -1
            sits[idx] = {qx, qy, qz, qw, tx, ty, tz}
            recs[#recs + 1] = string.char(np or idx, r:byte(2)) .. p32(qx) .. p32(qy) .. p32(qz) .. p32(qw) .. p32(tx) .. p32(ty) .. p32(tz)
        end
        -- the places effects go by are the fighter's, as far from their bones as suits this body's size
        local rest = skD:sub(21 + D.n * 30)
        local at0 = D.ref_at - (4 + D.n * 30) - 1        -- (where the 128 places begin in what comes after the bones)
        if at0 >= 0 and at0 + 128 * 26 <= #rest then
            local t = {rest:sub(1, at0)}
            local sink = {}
            for _, s in ipairs(o.sink or {}) do sink[s] = true end
            -- (Places that aren't on the body but stand at a fixed spot over the ground, like where the name goes, are the body's
            -- own: Shantotto II hovers, and hers are a body's height higher. One the body hasn't got is the fighter's, as much
            -- lower as the fighter's stance lifts it)
            -- (they stay where they are when it hovers in a fight: the game places the name from the root alone, whatever bone
            -- the spot is said to be on, so hung on the bone that lifts the body it stood lower, not higher)
            for s = 0, 127 do
                local r = rest:sub(at0 + 1 + s * 26, at0 + 26 + s * 26)
                local own = b.ref and b.ref[s]
                if sink[s] then r = '\0\0' .. ('\0'):rep(12) .. p32(0) .. p32(200) .. p32(0)
                elseif (s == 26 or s == 27) and own and not own.zero and own[1] > 0 and nm[own[1]] and b.W[own[1]] and W[nm[own[1]]] then
                    -- (0.70.78) the eyes: where the game turns the head to look at your target. The fighter's may be on another bone
                    -- (Moogle Henchman's are on his pompom's), so the body's own, on its head's new bone, at the same spot
                    local y, x = own[1], nm[own[1]]
                    local wn, wx = b.W[y], W[x]
                    local ox, oy, oz = qrot(wn[1], wn[2], wn[3], wn[4], own[5], own[6], own[7])
                    local lx, ly, lz = qrot(-wx[1], -wx[2], -wx[3], wx[4], (wn[5] + ox) * grow - wx[5], (wn[6] + oy) * grow - wx[6], (wn[7] + oz) * grow - wx[7])
                    r = string.char(x % 256, math.floor(x / 256)) .. own.head .. p32(lx) .. p32(ly) .. p32(lz)
                elseif own and not own.zero and own[1] == 0 then
                    -- (the body for a fight hovers all the while it is shown: its name and the spots around it are that much higher)
                    local up2 = (o.fight and hover and not o.floats and math.abs(own[6]) > 0.3 * shrink) and lift or 0
                    r = '\0\0' .. own.head .. p32(own[5] * grow) .. p32(own[6] * grow + up2) .. p32(own[7] * grow)
                elseif lift ~= 0 and not (o.fight and hover and not o.floats) and r:byte(1) == 0 and r:byte(2) == 0 and r ~= ('\0'):rep(26) and math.abs(f32(r, 19)) > 0.3 then
                    r = r:sub(1, 18) .. p32(f32(r, 19) - lift) .. r:sub(23)
                elseif math.abs(scale - 1) > 1e-3 then r = r:sub(1, 14) .. p32(f32(r, 15) * scale) .. p32(f32(r, 19) * scale) .. p32(f32(r, 23) * scale) end
                t[#t + 1] = r
            end
            t[#t + 1] = rest:sub(at0 + 1 + 128 * 26)
            rest = table.concat(t)
        end
        -- (after the places: how big the body is, for the name over its head and the ring under a target. Those are the body's
        -- own, not the fighter's: Shantotto II hovers, and her name would stand a body's height over the Star Sybil's head)
        if N.ref_at then
            local restN = skN:sub(21 + N.n * 30)
            local atN, atD = N.ref_at - (4 + N.n * 30) - 1 + 128 * 26, at0 + 128 * 26
            if atN >= 0 and atD >= 0 and #restN >= atN + 108 and #rest >= atD + 108 then
                local box = restN:sub(atN + 1, atN + 108)
                local t = {}
                for k = 0, 17 do t[#t + 1] = p32(f32(box, 1 + k * 4) * grow) end      -- (three boxes; the game makes them smaller with the body)
                rest = rest:sub(1, atD) .. table.concat(t) .. box:sub(73) .. rest:sub(atD + 109)
            end
        end
        local re = {st = {mirror = 0, bones = total, own = #app}, shrink = shrink}
        re.nm, re.grow = nm, grow
        re.skel = chunk_with(skD, skD:sub(17, 18) .. string.char(total % 256, math.floor(total / 256)) .. table.concat(recs) .. rest)
        -- each corner of the skin, as its new bone sees it
        local C = {}
        for y, x in pairs(inv) do
            local wx, wn = W[x], b.W[y]
            local cx, cy, cz, cw = qmul(-wx[1], -wx[2], -wx[3], wx[4], wn[1], wn[2], wn[3], wn[4])
            if cw < 0 then cx, cy, cz, cw = -cx, -cy, -cz, -cw end
            if math.abs(cx) > 1e-5 or math.abs(cy) > 1e-5 or math.abs(cz) > 1e-5 then C[y] = {cx, cy, cz, cw} end
        end
        function re.mesh(part) local ok, r = pcall(reskin, part, nm, C, re.st, grow); return ok and r or nil end      -- (0.70.72: a mesh it can't make: the older way, not an error)
        -- its own motions, for the new bones: the same turns as the new parent sees them
        -- (and each bone as far from its parent as it was: what the new skeleton lacks of that, the motion adds)
        local mine_turn, fill = {}, {}
        for y, i in pairs(nm) do
            local py, np = b.up[y], up[i]
            local cx, cy, cz, cw = 0, 0, 0, 1
            if y > 0 and py >= 0 and np and np >= 0 then
                local wp, wn = W[np], b.W[py]
                cx, cy, cz, cw = qmul(-wp[1], -wp[2], -wp[3], wp[4], wn[1], wn[2], wn[3], wn[4])
                if cw < 0 then cx, cy, cz, cw = -cx, -cy, -cz, -cw end
            end
            local ox, oy, oz = 0, 0, 0
            if i < D.n then ox, oy, oz = adds(i); ox, oy, oz = ox * scale, oy * scale, oz * scale end      -- (what the fighter's motions would have added)
            local far = math.abs(ox) > 1e-4 or math.abs(oy) > 1e-4 or math.abs(oz) > 1e-4
            if math.abs(cx) > 1e-4 or math.abs(cy) > 1e-4 or math.abs(cz) > 1e-4 or far or math.abs(grow - 1) > 1e-3 then mine_turn[y] = {cx, cy, cz, cw, grow, ox, oy, oz} end
            if far then fill[i] = {0, 0, 0, 1, ox, oy, oz, 1, 1, 1} end
        end
        -- in its own motions (standing about, walking) what the fighter holds is put away, and the lights that belong to a fight
        -- are far under the ground: nothing has to be told to the game for that
        local quiet = {}
        if not o.keep_out then for x in pairs(o.held and o.held.on or {}) do if m[x] == nil and x < D.n then quiet[x] = {0, 0, 0, 1, 0, 0, 0, 0.001, 0.001, 0.001} end end end
        for _, c in ipairs(B) do
            if c.kind == 0x05 and c.to - c.from + 1 >= 18 then
                local slot = math.floor((theirs:byte(c.from + 16) + theirs:byte(c.from + 17) * 256) / 16)
                local u = a.ref[slot]
                local x = u and not u.zero and u[1]
                if x and x > 0 and x < D.n and m[x] == nil and not (quiet[x] and quiet[x][8] == 1) then
                    local wp = W[up[x] >= 0 and up[x] or 0]
                    local tx, ty, tz = qrot(-wp[1], -wp[2], -wp[3], wp[4], 0, 200, 0)
                    quiet[x] = {0, 0, 0, 1, tx, ty, tz, 1, 1, 1}
                end
            end
        end
        -- Its ways of standing and walking are worked out anew, moment by moment: where every one of its bones is in the motion,
        -- and what the new bones have to do to be there. That is exact, however differently the two skeletons hang together.
        -- (What plays on top of those, a blink or a moving mouth, only speaks of a few bones: those are turned as they are.)
        -- (0.70.99) What the fighter has in its hands (its 'wep' meshes) often doesn't hang on a hand, only every motion of the fighter puts
        -- it there. The body's own motions (standing, walking, running) don't, so a great katana hung in the air at a merchant's shoulder.
        -- Where it would be away from the hands it had been in, it isn't shown: it comes out for the fight
        local weps, hands = {}, {}
        for _, c in ipairs(B) do
            if c.kind == 0x2a and c.name:sub(1, 3) == 'wep' then for x in pairs(mesh_bones(theirs:sub(c.from, c.to)) or {}) do weps[x] = true end end
        end
        for _, c in ipairs(B) do
            if c.kind == 0x2a and c.name:sub(1, 3) ~= 'wep' then for x in pairs(mesh_bones(theirs:sub(c.from, c.to)) or {}) do weps[x] = nil end end
        end
        for x in pairs(weps) do if x >= D.n or m[x] ~= nil and need[m[x]] then weps[x] = nil end end
        for _, s in ipairs({10, 11}) do local q = D.ref[s]; if q and not q.zero and q[1] > 0 and q[1] < D.n then hands[#hands + 1] = q[1] end end
        -- (0.71.5) Not every weapon goes by "wep" (Excenmille's sword is "hf_2", so Tiana held hers in front of her fists). What else is the
        -- fighter's alone and lies in a hand of his in the stance is held, too
        local fits = {}
        for x in pairs(weps) do fits[x] = true end
        -- (a mesh of three corners, there to keep a light going, is no weapon)
        for _, c in ipairs(B) do
            if c.kind == 0x2a and c.to - c.from > 1500 then
                for x in pairs(mesh_bones(theirs:sub(c.from, c.to)) or {}) do if o.held and o.held.on and o.held.on[x] and x < D.n and m[x] == nil and not fits[x] then fits[x] = 'maybe' end end
            end
        end
        local at_btl = next(fits) and #hands > 0 and stance and F.posed(D, stance, 0) or nil      -- the fighter itself, in its stance
        for x, how in pairs(fits) do
            if how == 'maybe' then
                local near
                for _, h in ipairs(at_btl and hands or {}) do
                    local n, X, Y, Z = 0, 0, 0, 0
                    for i = h + 1, D.n - 1 do if a.up[i] == h then local q = at_btl[i]; n, X, Y, Z = n + 1, X + q[5], Y + q[6], Z + q[7] end end
                    if n == 0 then local q = at_btl[h]; n, X, Y, Z = 1, q[5], q[6], q[7] end
                    local q = at_btl[x]
                    if math.sqrt((X / n - q[5]) ^ 2 + (Y / n - q[6]) ^ 2 + (Z / n - q[7]) ^ 2) < 0.18 then near = true end
                end
                fits[x] = near or nil
            end
        end
        local function from_hands(p, x, i)       -- how far a bone is from the nearer hand. i: where a place begins in p's entries
            local best
            for _, h in ipairs(hands) do
                local u, v = p[x], p[h]
                local d = u and v and math.sqrt((u[i] - v[i]) ^ 2 + (u[i + 1] - v[i + 1]) ^ 2 + (u[i + 2] - v[i + 2]) ^ 2)
                if d and (not best or d < best) then best = d end
            end
            return best
        end
        function re.mine(part, c)
            if c.name:sub(4, 4) ~= '0' then return F.retarget(part, nm, mine_turn, false) end
            local g = F.tracks(part)
            local fr, rows, last = g.fr, {}, {}
            for y, i in pairs(nm) do
                local src = g.bones[y]
                rows[i] = {{}, {}, {}, {}, {}, {}, {}, src and src[8] or 1, src and src[9] or 1, src and src[10] or 1}
            end
            for f = 0, fr - 1 do
                local Wn, P = F.posed(N, g, f), {}
                for i = 0, total - 1 do
                    local y
                    if i < D.n then y = m[i] else y = app[i - D.n + 1] end
                    local np = up[i]
                    if f == 0 and i == 0 then rows.first = P end
                    local wp = np >= 0 and P[np] or nil
                    local sit = sits[i]
                    if y ~= nil then
                        local wn = Wn[y]
                        local rx, ry, rz, rw = wn[1], wn[2], wn[3], wn[4]
                        if i < D.n then              -- (the new bone lies as the fighter's does: turned from the body's by as much as it was standing)
                            local bn, bd = b.W[y], a.W[i]
                            rx, ry, rz, rw = qmul(rx, ry, rz, rw, -bn[1], -bn[2], -bn[3], bn[4])
                            rx, ry, rz, rw = qmul(rx, ry, rz, rw, bd[1], bd[2], bd[3], bd[4])
                        end
                        P[i] = {rx, ry, rz, rw, wn[5] * grow, wn[6] * grow, wn[7] * grow}
                        local lx, ly, lz, lw, tx, ty, tz = rx, ry, rz, rw, wn[5] * grow, wn[6] * grow, wn[7] * grow
                        if wp then
                            lx, ly, lz, lw = qmul(-wp[1], -wp[2], -wp[3], wp[4], rx, ry, rz, rw)
                            tx, ty, tz = qrot(-wp[1], -wp[2], -wp[3], wp[4], tx - wp[5], ty - wp[6], tz - wp[7])
                        end
                        lx, ly, lz, lw = qmul(lx, ly, lz, lw, -sit[1], -sit[2], -sit[3], sit[4])
                        local was = last[i]
                        if was and was[1] * lx + was[2] * ly + was[3] * lz + was[4] * lw < 0 then lx, ly, lz, lw = -lx, -ly, -lz, -lw
                        elseif not was and lw < 0 then lx, ly, lz, lw = -lx, -ly, -lz, -lw end
                        last[i] = {lx, ly, lz, lw}
                        local q = rows[i]
                        q[1][f + 1], q[2][f + 1], q[3][f + 1], q[4][f + 1] = lx, ly, lz, lw
                        q[5][f + 1], q[6][f + 1], q[7][f + 1] = tx - sit[5], ty - sit[6], tz - sit[7]
                    else                             -- one of the fighter's the body has no partner for: it stays as it stands in the fighter's stance
                        local ax, ay, az = adds(i)
                        local tx, ty, tz = sit[5] + ax * scale, sit[6] + ay * scale, sit[7] + az * scale
                        if wp then
                            local qx, qy, qz, qw = qmul(wp[1], wp[2], wp[3], wp[4], sit[1], sit[2], sit[3], sit[4])
                            local X, Y, Z = qrot(wp[1], wp[2], wp[3], wp[4], tx, ty, tz)
                            P[i] = {qx, qy, qz, qw, wp[5] + X, wp[6] + Y, wp[7] + Z}
                        else P[i] = {sit[1], sit[2], sit[3], sit[4], tx, ty, tz} end
                    end
                end
            end
            for x = 0, D.n - 1 do
                if m[x] == nil then
                    local ax, ay, az = adds(x)
                    if quiet[x] then rows[x] = quiet[x]
                    elseif math.abs(ax) > 1e-5 or math.abs(ay) > 1e-5 or math.abs(az) > 1e-5 then rows[x] = {0, 0, 0, 1, ax * scale, ay * scale, az * scale, 1, 1, 1} end
                end
            end
            local first = rows.first
            rows.first = nil
            for x in pairs(weps) do
                local was, now = at_btl and from_hands(at_btl, x, 5), first and from_hands(first, x, 5)
                if was and now and was < 0.45 and now > was + 0.2 then
                    rows[x] = rows[x] or {0, 0, 0, 1, 0, 0, 0, 1, 1, 1}
                    rows[x][8], rows[x][9], rows[x][10] = 0.001, 0.001, 0.001
                    re.hid = (re.hid or 0) + 1
                end
            end
            local empty = chunk_with(part, part:sub(17, 18) .. '\0\0' .. part:sub(21, 26))
            return F.graft(empty, {fr = fr, bones = rows})
        end
        -- (0.70.66) The other way round: a motion of this new body (its teacher's bones) as a motion of the body's own bones. Where each
        -- of its bones is at every moment, from where the new bone partnered with it is (as re.mine puts it there). With re.mine of
        -- another such body, a motion goes from one teacher's bones to another's through the body's own, exactly
        local NS
        function re.unmine(part)
            if not NS then
                NS = {n = total}
                for i = 0, total - 1 do local st2 = sits[i]; NS[i] = {up[i] >= 0 and up[i] or i, st2[1], st2[2], st2[3], st2[4], st2[5], st2[6], st2[7]} end
            end
            local g = F.tracks(part)
            local fr, rows, last = g.fr, {}, {}
            for y = 0, N.n - 1 do rows[y] = {{}, {}, {}, {}, {}, {}, {}, 1, 1, 1} end
            for f = 0, fr - 1 do
                local W, Wy = F.posed(NS, g, f), {}
                for y, i in pairs(nm) do
                    local P = W[i]
                    local rx, ry, rz, rw = P[1], P[2], P[3], P[4]
                    if i < D.n then
                        local bd, bn = a.W[i], b.W[y]
                        rx, ry, rz, rw = qmul(rx, ry, rz, rw, -bd[1], -bd[2], -bd[3], bd[4])
                        rx, ry, rz, rw = qmul(rx, ry, rz, rw, bn[1], bn[2], bn[3], bn[4])
                    end
                    Wy[y] = {rx, ry, rz, rw, P[5] / grow, P[6] / grow, P[7] / grow}
                end
                for y = 0, N.n - 1 do
                    local r = N[y]
                    local py = r[1]
                    local wp = (y > 0 and py < y) and Wy[py] or nil
                    if not Wy[y] then          -- (a bone of its own nothing hangs on: as it stands)
                        if wp then
                            local qx, qy, qz, qw = qmul(wp[1], wp[2], wp[3], wp[4], r[2], r[3], r[4], r[5])
                            local X, Y, Z = qrot(wp[1], wp[2], wp[3], wp[4], r[6], r[7], r[8])
                            Wy[y] = {qx, qy, qz, qw, wp[5] + X, wp[6] + Y, wp[7] + Z}
                        else Wy[y] = {r[2], r[3], r[4], r[5], r[6], r[7], r[8]} end
                    end
                    local w = Wy[y]
                    local lx, ly, lz, lw, tx, ty, tz = w[1], w[2], w[3], w[4], w[5], w[6], w[7]
                    if wp then
                        lx, ly, lz, lw = qmul(-wp[1], -wp[2], -wp[3], wp[4], lx, ly, lz, lw)
                        tx, ty, tz = qrot(-wp[1], -wp[2], -wp[3], wp[4], tx - wp[5], ty - wp[6], tz - wp[7])
                    end
                    lx, ly, lz, lw = qmul(lx, ly, lz, lw, -r[2], -r[3], -r[4], r[5])
                    local was = last[y]
                    if was and was[1] * lx + was[2] * ly + was[3] * lz + was[4] * lw < 0 then lx, ly, lz, lw = -lx, -ly, -lz, -lw
                    elseif not was and lw < 0 then lx, ly, lz, lw = -lx, -ly, -lz, -lw end
                    last[y] = {lx, ly, lz, lw}
                    local q = rows[y]
                    q[1][f + 1], q[2][f + 1], q[3][f + 1], q[4][f + 1] = lx, ly, lz, lw
                    q[5][f + 1], q[6][f + 1], q[7][f + 1] = tx - r[6], ty - r[7], tz - r[8]
                end
            end
            local empty = chunk_with(part, part:sub(17, 18) .. '\0\0' .. part:sub(21, 26))
            return F.graft(empty, {fr = fr, bones = rows})
        end
        -- the fighter's motions stay as they are: only how far things move is for this body's size, and a skirt goes with the legs
        local same, sized = {}, nil
        for x = 0, D.n - 1 do same[x] = x end
        if math.abs(scale - 1) > 1e-3 then sized = {}; for x = 1, D.n - 1 do sized[x] = {0, 0, 0, 1, scale} end end
        local cloth = {}
        for kind, t in pairs(o.skirt or {}) do
            local g = {fr = t.fr, bones = {}, part = {}, skip = t.skip}
            for y, rows in pairs(t.bones) do
                local i, py = nm[y], b.up[y]
                local np = i and up[i]
                if i and py >= 0 and np and np >= 0 then
                    local wp, wn = W[np], b.W[py]
                    local cx, cy, cz, cw = qmul(-wp[1], -wp[2], -wp[3], wp[4], wn[1], wn[2], wn[3], wn[4])
                    g.bones[i], g.part[i] = turned(rows, {cx, cy, cz, cw}), t.part[y]
                end
            end
            cloth[kind] = g
        end
        -- Out of a fight a body that stands on the ground casts with its arms and its head only: a knight's lunge, sword out, is
        -- its teacher's way in a fight and looks wrong on a child standing about. Everything from the chest down stays as the
        -- body stands in its own way (said outright in the casting motions: the game doesn't keep what a motion leaves out)
        local calm
        if not o.fight and hover == nil and not o.full_cast then      -- (full_cast: one made only to stand about and cast as its teacher does, legs too)
            local hx = (a.ref[5] and not a.ref[5].zero and a.ref[5][1]) or (a.ref[22] and not a.ref[22].zero and a.ref[22][1])
            local kids = {}
            for x = 1, D.n - 1 do kids[a.up[x]] = (kids[a.up[x]] or 0) + 1 end
            local chest = hx and hx > 0 and hx < D.n and a.up[hx] or nil
            while chest and chest > 0 and (kids[chest] or 0) < 3 do chest = a.up[chest] end
            if chest and chest > 0 then
                local under = {}
                for x = 1, D.n - 1 do under[x] = a.up[x] == chest or under[a.up[x]] or false end      -- (parents come first)
                calm = {}
                for x = 0, D.n - 1 do if not under[x] then calm[x] = true end end
            end
        end
        local stood
        local function stands()                      -- how those bones are in the first moment of the body's own way of standing
            if stood ~= nil then return stood or nil end
            stood = false
            for _, c in ipairs(A) do
                if c.kind == 0x2b and c.name == 'idl0' then
                    local made = re.mine(mine:sub(c.from, c.to), c)
                    local g = made and F.tracks(made)
                    if g then
                        stood = {}
                        for x in pairs(calm) do
                            local rows = g.bones[x]
                            if rows then
                                local t = {}
                                for k = 1, 10 do t[k] = row(rows, k, 0) end
                                stood[x] = t
                            else stood[x] = {0, 0, 0, 1, 0, 0, 0, 1, 1, 1} end
                        end
                    end
                    break
                end
            end
            return stood or nil
        end
        function re.theirs(part, c)
            local g = cloth[c.name:sub(1, 3)]
            local map = same
            -- (a spell is cast in a fight and out of one with the same motions. So there are two bodies: this one for standing
            -- about, which casts on the ground with what the fighter holds and its lights away, and one for a fight (o.fight),
            -- which casts as its teacher does: up there if it hovers, weapon in hand, lights on)
            local casts = not o.fight and not o.lent and c.name:find('^m[awbns]%d') ~= nil and (hover ~= nil or next(quiet) ~= nil or calm ~= nil)
            if g and g.skip and next(g.skip) or casts then
                map = {}
                for x = 0, D.n - 1 do if not (g and g.skip and g.skip[x]) and not (casts and ((x == hover and not o.floats) or quiet[x] or calm and calm[x])) then map[x] = x end end
            end
            if sized or map ~= same then part = F.retarget(part, map, sized) end
            -- (the game doesn't leave a bone a casting motion says nothing of where it was: it goes back to where it stands at
            -- rest, so a weapon hung in the air and a light lay at the feet. They're said to be away, as in the body's own motions)
            if part and casts and next(quiet) then
                local d = part:sub(17)
                part = F.graft(part, {fr = math.max(d:byte(5) + d:byte(6) * 256, 1), bones = quiet})
            end
            if part and casts and calm then
                local st0 = stands()
                if st0 then
                    local d = part:sub(17)
                    part = F.graft(part, {fr = math.max(d:byte(5) + d:byte(6) * 256, 1), bones = st0})
                end
            end
            if part and g then
                local here = {fr = g.fr, bones = {}}
                for i, rows in pairs(g.bones) do if g.part[i] == c.name then here.bones[i] = rows end end
                if next(here.bones) then part = F.graft(part, here) end
            end
            if part and not casts and not (o.lent and c.name:find('^m[awbns]%d')) then part = re.in_hand(part, c) end
            return part
        end
        -- (0.71) A body whose arms aren't its teacher's has its hands elsewhere, and what's held went where the teacher's hands would be: a
        -- great katana stood between a fat merchant's fists. So in every motion of the teacher the weapon is moved to this body's hands:
        -- with two on it, the grip lies along the line from one to the other; with one, it goes where that one is
        -- (0.71.2) And on a player the game itself hangs what is drawn from the right hand's grip (the bone its place 127 names), whatever the motion
        -- says of the bone the weapon hangs from; a monster's it leaves alone. So that bone is put where the grip is in every motion, and the
        -- weapon's own bone does the rest: it comes out in the same spot either way
        -- (0.71.3) Where a hand closes: the middle of its fingers' skin in the stance, as the hand sees it. The fighter's sword goes through
        -- that point of both fists; the middle of the finger bones is a few centimetres beside it on a hand of another make
        local function closes(data, list, conv, P, ups, h)
            local lo, hi, n = {1e9, 1e9, 1e9}, {-1e9, -1e9, -1e9}, 0
            local H, all = P[h], {}
            for _, c in ipairs(list) do
                local part = c.kind == 0x2a and c.name:sub(1, 3) ~= 'wep' and data:sub(c.from, c.to) or nil
                if part and conv then part = conv(part) end
                local d = part and part:sub(17) or ''
                if #d >= 64 then
                    local function u16(i) return d:byte(i) + d:byte(i + 1) * 256 end
                    local flag = u16(3)
                    local listed, cloth, mirror = math.floor(flag / 128) % 2 == 1, flag % 128 == 1, u16(5) ~= 0
                    local s1, c1, s2, s3, s4 = u32(d, 13) * 2, u16(17), u32(d, 19) * 2, u32(d, 25) * 2, u32(d, 31) * 2
                    local w1, w2 = u16(s2 + 1), u16(s2 + 3)
                    local one, two = cloth and 12 or 24, cloth and 32 or 56
                    if s3 + (w1 + w2) * 4 > #d or s4 + w1 * one + w2 * two > #d then return nil end
                    for i = 0, w1 + w2 - 1 do
                        local o = s4 + (i < w1 and i * one or w1 * one + (i - w1) * two)
                        for half = 1, mirror and 2 or 1 do
                            local at, most, X, Y, Z = nil, -1, 0, 0, 0
                            for j = 0, i < w1 and 0 or 1 do
                                local r = u16(s3 + 1 + i * 4 + j * 2)
                                local k = half == 2 and math.floor(r / 128) % 128 or r % 128
                                if listed then k = k < c1 and u16(s1 + 1 + k * 2) or 0 end
                                local x, y, z, w
                                if i < w1 then x, y, z, w = f32(d, o + 1), f32(d, o + 5), f32(d, o + 9), 1
                                else x, y, z, w = f32(d, o + 1 + j * 4), f32(d, o + 9 + j * 4), f32(d, o + 17 + j * 4), f32(d, o + 25 + j * 4) end
                                local ax = half == 2 and math.floor(r / 16384) or 0
                                if ax == 1 then x = -x elseif ax == 2 then y = -y elseif ax == 3 then z = -z end
                                local q = P[k]
                                if q then
                                    x, y, z = qrot(q[1], q[2], q[3], q[4], x, y, z)
                                    X, Y, Z = X + x + q[5] * w, Y + y + q[6] * w, Z + z + q[7] * w
                                    if w > most then at, most = k, w end
                                end
                            end
                            if at and at ~= h and ups[at] == h then
                                local v = {qrot(-H[1], -H[2], -H[3], H[4], X - H[5], Y - H[6], Z - H[7])}
                                n = n + 1; all[n] = v
                                for k = 1, 3 do lo[k], hi[k] = math.min(lo[k], v[k]), math.max(hi[k], v[k]) end
                            end
                        end
                    end
                end
            end
            if n < 8 then return nil end
            -- (and which way the fingers lie next to each other, along what they hold: the way its corners spread the most)
            local mid, S = {0, 0, 0}, {{0, 0, 0}, {0, 0, 0}, {0, 0, 0}}
            for _, v in ipairs(all) do for k = 1, 3 do mid[k] = mid[k] + v[k] / n end end
            for _, v in ipairs(all) do for i = 1, 3 do for j = 1, 3 do S[i][j] = S[i][j] + (v[i] - mid[i]) * (v[j] - mid[j]) end end end
            local function most(M)
                local v, l = {0.3, 0.9, 0.2}, 0
                for _ = 1, 80 do
                    local t = {}
                    for i = 1, 3 do t[i] = M[i][1] * v[1] + M[i][2] * v[2] + M[i][3] * v[3] end
                    l = math.sqrt(t[1] ^ 2 + t[2] ^ 2 + t[3] ^ 2); if l < 1e-12 then return v, 0 end
                    v = {t[1] / l, t[2] / l, t[3] / l}
                end
                return v, l
            end
            local v, l = most(S)
            for i = 1, 3 do for j = 1, 3 do S[i][j] = S[i][j] - l * v[i] * v[j] end end
            local _, l2 = most(S)
            return {(lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2, along = l > l2 * 1.15 and v or nil}
        end
        local function arc(u, v, most)               -- the shortest turn from one direction to another (no more than so much)
            local c = math.max(-1, math.min(1, u[1] * v[1] + u[2] * v[2] + u[3] * v[3]))
            local x, y, z = u[2] * v[3] - u[3] * v[2], u[3] * v[1] - u[1] * v[3], u[1] * v[2] - u[2] * v[1]
            local n, w = math.sqrt(x * x + y * y + z * z), math.acos(c)
            if n < 1e-6 then return 0, 0, 0, 1 end
            w = math.min(w, most or w) / 2
            local k = math.sin(w) / n
            return x * k, y * k, z * k, math.cos(w)
        end
        local fist                                   -- hand -> {the fighter's, this body's}
        local NG
        local function grip_of(x)
            local u, p = D.ref and D.ref[127], up[x]
            local h = u and not u.zero and u[1] or 0
            if h <= 0 or h >= D.n or not p or p <= 0 or p == h then return end
            for i = 1, total - 1 do if i ~= x and up[i] == p then return end end      -- (something else hangs there)
            local y = h
            while y > 0 do if y == p then return end; y = up[y] end
            return h, p
        end
        function re.in_hand(part, c)
            local k3 = c.name:sub(1, 3)
            local g = o.G and o.G[k3]
            if not g or not at_btl or not next(fits) then return part end
            local here = {fr = g.fr, bones = {}}
            for x in pairs(fits) do
                local rows, hung, y = g.bones[x], false, x
                while y > 0 do y = up[y]; for _, h in ipairs(hands) do if y == h then hung = true end end end
                if rows and not hung and up[x] >= 0 and (not g.part or g.part[x] == c.name) then
                    if not NG then
                        NG = {n = total}
                        for i = 0, total - 1 do local q = sits[i]; NG[i] = {up[i] >= 0 and up[i] or i, q[1], q[2], q[3], q[4], q[5], q[6], q[7]} end
                    end
                    if not fist then
                        fist = {}
                        local P = stance and F.posed(NG, stance, 0)
                        for _, h in ipairs(hands) do
                            local ok, u, v = pcall(function() return closes(theirs, B, nil, at_btl, a.up, h), closes(mine, A, re.mesh, P, up, h) end)
                            if ok and u and v then fist[h] = {u, v} end
                        end
                    end
                    -- a hand's middle: where it closes, else that of its finger bones
                    local function palm(P, h, own)
                        local c = fist[h] and fist[h][own and 2 or 1]
                        if c then
                            local q = P[h]
                            local x1, y1, z1 = qrot(q[1], q[2], q[3], q[4], c[1], c[2], c[3])
                            return {q[5] + x1, q[6] + y1, q[7] + z1}
                        end
                        local n, X, Y, Z = 0, 0, 0, 0
                        for i = h + 1, D.n - 1 do if a.up[i] == h then local q = P[i]; n, X, Y, Z = n + 1, X + q[5], Y + q[6], Z + q[7] end end
                        if n == 0 then local q = P[h]; return {q[5], q[6], q[7]} end
                        return {X / n, Y / n, Z / n}
                    end
                    local function far(P, q) return math.sqrt((P[x][5] - q[1]) ^ 2 + (P[x][6] - q[2]) ^ 2 + (P[x][7] - q[3]) ^ 2) end
                    local function seen(P, q) local w = P[x]; return {qrot(-w[1], -w[2], -w[3], w[4], q[1] - w[5], q[2] - w[6], q[3] - w[7])} end
                    local on = {}                -- the hands that are on it in the stance, the nearest first
                    for _, h in ipairs(hands) do local d = far(at_btl, palm(at_btl, h)); if d < 0.45 then on[#on + 1] = {d, h} end end
                    table.sort(on, function(u, v) return u[1] < v[1] end)
                    if on[1] then
                        local out, last = {{}, {}, {}, {}, {}, {}, {}, rows[8], rows[9], rows[10]}, nil
                        local grip, hook = grip_of(x)
                        local hang, last2 = {{}, {}, {}, {}, {}, {}, {}, 1, 1, 1}, nil
                        -- (which way the held thing goes from the first hand to the second, as it sees it, and what has to be known of the hands)
                        local near, arm = false, nil
                        if on[2] then
                            local u, v = palm(at_btl, on[1][2]), palm(at_btl, on[2][2])
                            near = math.sqrt((u[1] - v[1]) ^ 2 + (u[2] - v[2]) ^ 2 + (u[3] - v[3]) ^ 2) < 0.18
                        end
                        local turns
                        if on[2] and fist[on[1][2]] and fist[on[2][2]] then
                            local u, v = seen(at_btl, palm(at_btl, on[1][2])), seen(at_btl, palm(at_btl, on[2][2]))
                            local dx, dy, dz = v[1] - u[1], v[2] - u[2], v[3] - u[3]
                            local l = math.sqrt(dx * dx + dy * dy + dz * dz)
                            if l > 0.08 then
                                turns = {l = {}, way = {dx / l, dy / l, dz / l}}
                                for i = 1, 2 do
                                    local h = on[i][2]
                                    local s1, s2 = fist[h][1].along, fist[h][2].along
                                    local r9 = g.bones[h]
                                    if s1 and s2 and up[h] < h and (r9 and (not g.part or g.part[h] == c.name)) then
                                        if s1[1] * s2[1] + s1[2] * s2[2] + s1[3] * s2[3] < 0 then s2 = {-s2[1], -s2[2], -s2[3]} end
                                        turns.l[#turns.l + 1] = h
                                        -- (a hand that closes where the fighter's does is held the same way round: nothing to turn for that)
                                        local w1, w2 = fist[h][1], fist[h][2]
                                        if near and math.sqrt((w1[1] - w2[1]) ^ 2 + (w1[2] - w2[2]) ^ 2 + (w1[3] - w2[3]) ^ 2) < 0.015 then s2 = s1 end
                                        turns[h] = {map = {arc(s1, s2)}, rows = {{}, {}, {}, {}, r9[5], r9[6], r9[7], r9[8], r9[9], r9[10]}}
                                    end
                                end
                                if #turns.l < 2 then turns = nil end
                            end
                        end
                        -- (0.71.5) Two fists right next to each other say little about which way the weapon points: a centimetre is many degrees.
                        -- Then it points as the fighter's does, in the first hand, and the other arm is brought to it
                        if near then
                            local h = on[2][2]
                            local y, n = up[h], 0
                            while y > 0 and n < 4 do
                                local q, r9 = at_btl[y], g.bones[y]
                                local p2 = palm(at_btl, h)
                                if q and r9 and (not g.part or g.part[y] == c.name) and math.sqrt((q[5] - p2[1]) ^ 2 + (q[6] - p2[2]) ^ 2 + (q[7] - p2[3]) ^ 2) > 0.32 then
                                    arm = {s = y, rows = {{}, {}, {}, {}, r9[5], r9[6], r9[7], r9[8], r9[9], r9[10]}, line = {}}
                                    local z = h
                                    while z ~= y do arm.line[#arm.line + 1] = z; z = up[z] end
                                    arm.line[#arm.line + 1] = y
                                    break
                                end
                                y = up[y]; n = n + 1
                            end
                        end
                        for f = 0, g.fr - 1 do
                            local T, P = F.posed(D, g, f), F.posed(NG, g, f)
                            local function lie()     -- how the weapon lies in the hands: its turn and place, and how much each hand is on it
                            local both = 0
                            local a1, b1 = palm(T, on[1][2]), palm(P, on[1][2], true)
                            local held = math.max(0, math.min(1, (0.6 - far(T, a1)) / 0.25))      -- (0: it isn't in the hand at this moment)
                            local r = {0, 0, 0, 1}
                            if on[2] then
                                local a2, b2 = palm(T, on[2][2]), palm(P, on[2][2], true)
                                -- (the second hand is on it while the fighter's is where it is in the stance, as the weapon sees it. When it lets go,
                                -- the first one has it alone)
                                local now, was = seen(T, a2), seen(at_btl, palm(at_btl, on[2][2]))
                                local off = math.sqrt((now[1] - was[1]) ^ 2 + (now[2] - was[2]) ^ 2 + (now[3] - was[3]) ^ 2)
                                both = math.max(0, math.min(1, (0.16 - off) / 0.1))
                                local ux, uy, uz, vx, vy, vz = a2[1] - a1[1], a2[2] - a1[2], a2[3] - a1[3], b2[1] - b1[1], b2[2] - b1[2], b2[3] - b1[3]
                                local lu, lv = math.sqrt(ux * ux + uy * uy + uz * uz), math.sqrt(vx * vx + vy * vy + vz * vz)
                                if both > 0 and lu > 0.05 and lv > 0.05 and not near then
                                    -- the shortest turn from one line to the other, as much of it as the second hand is on it
                                    local w = 1 + (ux * vx + uy * vy + uz * vz) / (lu * lv)
                                    if w > 0.3 then
                                        local x1, y1, z1 = (uy * vz - uz * vy) / (lu * lv), (uz * vx - ux * vz) / (lu * lv), (ux * vy - uy * vx) / (lu * lv)
                                        x1, y1, z1, w = x1 * both, y1 * both, z1 * both, w * both + (1 - both) * 2
                                        local l = math.sqrt(x1 * x1 + y1 * y1 + z1 * z1 + w * w)
                                        r = {x1 / l, y1 / l, z1 / l, w / l}
                                    end
                                    for i = 1, 3 do a1[i], b1[i] = a1[i] + (a2[i] - a1[i]) * both / 2, b1[i] + (b2[i] - b1[i]) * both / 2 end
                                end
                            end
                            local X, Y, Z = qrot(r[1], r[2], r[3], r[4], T[x][5] - a1[1], T[x][6] - a1[2], T[x][7] - a1[3])
                            local q1, q2, q3, q4 = qmul(r[1], r[2], r[3], r[4], T[x][1], T[x][2], T[x][3], T[x][4])
                            local n = P[x]
                            local sign = q1 * n[1] + q2 * n[2] + q3 * n[3] + q4 * n[4] < 0 and -1 or 1
                            local function mix(u, v) return u + (v - u) * held end
                            q1, q2, q3, q4 = mix(n[1], q1 * sign), mix(n[2], q2 * sign), mix(n[3], q3 * sign), mix(n[4], q4 * sign)
                            local l = math.sqrt(q1 * q1 + q2 * q2 + q3 * q3 + q4 * q4)
                            q1, q2, q3, q4 = q1 / l, q2 / l, q3 / l, q4 / l
                            X, Y, Z = mix(n[5], b1[1] + X), mix(n[6], b1[2] + Y), mix(n[7], b1[3] + Z)
                            return q1, q2, q3, q4, X, Y, Z, held, both
                            end
                            if turns then
                                -- (0.71.4) The wrists: a hand of another make holds its fingers another way round, and shorter arms come from another
                                -- side. So each hand is turned until what it holds lies in its fingers as in the fighter's
                                for _, h in ipairs(turns.l) do turns[h].was = P[h] end
                                local base = arm and palm(P, on[2][2], true)
                                for round = 1, arm and 5 or 1 do
                                for _, h in ipairs(turns.l) do P[h] = turns[h].was end
                                for _ = 1, 8 do
                                    local q1, q2, q3, q4, _, _, _, held, both = lie()
                                    local wd = {qrot(q1, q2, q3, q4, turns.way[1], turns.way[2], turns.way[3])}
                                    for i, h in ipairs(turns.l) do
                                        local t, H, HT = turns[h], P[h], T[h]
                                        local e = {qrot(T[x][1], T[x][2], T[x][3], T[x][4], turns.way[1], turns.way[2], turns.way[3])}
                                        e = {qrot(-HT[1], -HT[2], -HT[3], HT[4], e[1], e[2], e[3])}
                                        e = {qrot(t.map[1], t.map[2], t.map[3], t.map[4], e[1], e[2], e[3])}
                                        e = {qrot(H[1], H[2], H[3], H[4], e[1], e[2], e[3])}
                                        local a, bb, cc, dd = arc(e, wd)
                                        local n1, n2, n3, n4 = qmul(a, bb, cc, dd, H[1], H[2], H[3], H[4])
                                        t.goal = {n1, n2, n3, n4, H[5], H[6], H[7], much = i == 1 and held or both}
                                    end
                                    for _, h in ipairs(turns.l) do
                                        local t, w = turns[h], turns[h].was
                                        local n, k = t.goal, t.goal.much
                                        local sg = n[1] * w[1] + n[2] * w[2] + n[3] * w[3] + n[4] * w[4] < 0 and -1 or 1
                                        local v, l = {}, 0
                                        for c2 = 1, 4 do v[c2] = w[c2] + (n[c2] * sg - w[c2]) * k; l = l + v[c2] ^ 2 end
                                        l = math.sqrt(l)
                                        P[h] = {v[1] / l, v[2] / l, v[3] / l, v[4] / l, w[5], w[6], w[7]}
                                    end
                                end
                                if arm and round < 5 then      -- (where the other fist has to be, and the arm turned at the shoulder till it's there)
                                    local h = on[2][2]
                                    local q1, q2, q3, q4, X, Y, Z, _, both = lie()
                                    local at = seen(T, palm(T, h))
                                    local gx, gy, gz = qrot(q1, q2, q3, q4, at[1], at[2], at[3])
                                    gx, gy, gz = base[1] + (X + gx - base[1]) * both, base[2] + (Y + gy - base[2]) * both, base[3] + (Z + gz - base[3]) * both
                                    local now, o3 = palm(P, h, true), P[arm.s]
                                    local ux, uy, uz, vx, vy, vz = now[1] - o3[5], now[2] - o3[6], now[3] - o3[7], gx - o3[5], gy - o3[6], gz - o3[7]
                                    local lu, lv = math.sqrt(ux * ux + uy * uy + uz * uz), math.sqrt(vx * vx + vy * vy + vz * vz)
                                    local a1, a2, a3, a4 = arc({ux / lu, uy / lu, uz / lu}, {vx / lv, vy / lv, vz / lv}, 0.4)
                                    local ox, oy, oz = o3[5], o3[6], o3[7]
                                    local function swung(q)
                                        local r1, r2, r3, r4 = qmul(a1, a2, a3, a4, q[1], q[2], q[3], q[4])
                                        local x1, y1, z1 = qrot(a1, a2, a3, a4, q[5] - ox, q[6] - oy, q[7] - oz)
                                        return {r1, r2, r3, r4, ox + x1, oy + y1, oz + z1}
                                    end
                                    for _, z in ipairs(arm.line) do
                                        if turns[z] then turns[z].was = swung(turns[z].was) else P[z] = swung(P[z]) end
                                    end
                                end
                                end
                                if arm then
                                    local H, wp, st = P[arm.s], P[up[arm.s]], sits[arm.s]
                                    local hx, hy, hz, hw = qmul(-wp[1], -wp[2], -wp[3], wp[4], H[1], H[2], H[3], H[4])
                                    hx, hy, hz, hw = qmul(hx, hy, hz, hw, -st[1], -st[2], -st[3], st[4])
                                    local o3 = arm.last
                                    if o3 and o3[1] * hx + o3[2] * hy + o3[3] * hz + o3[4] * hw < 0 or not o3 and hw < 0 then hx, hy, hz, hw = -hx, -hy, -hz, -hw end
                                    arm.last = {hx, hy, hz, hw}
                                    for c2 = 1, 4 do arm.rows[c2][f + 1] = arm.last[c2] end
                                end
                                for _, h in ipairs(turns.l) do
                                    local t, H, w = turns[h], P[h], turns[h].was
                                    local wp, st = P[up[h]], sits[h]
                                    local hx, hy, hz, hw = qmul(-wp[1], -wp[2], -wp[3], wp[4], H[1], H[2], H[3], H[4])
                                    hx, hy, hz, hw = qmul(hx, hy, hz, hw, -st[1], -st[2], -st[3], st[4])
                                    local o = t.last
                                    if o and o[1] * hx + o[2] * hy + o[3] * hz + o[4] * hw < 0 or not o and hw < 0 then hx, hy, hz, hw = -hx, -hy, -hz, -hw end
                                    t.last = {hx, hy, hz, hw}
                                    for c2 = 1, 4 do t.rows[c2][f + 1] = t.last[c2] end
                                    if grip and up[grip] == h then      -- (the grip goes with it)
                                        local g1 = P[grip]
                                        local ax, ay, az = qrot(-w[1], -w[2], -w[3], w[4], g1[5] - w[5], g1[6] - w[6], g1[7] - w[7])
                                        local b1, b2, b3, b4 = qmul(-w[1], -w[2], -w[3], w[4], g1[1], g1[2], g1[3], g1[4])
                                        ax, ay, az = qrot(H[1], H[2], H[3], H[4], ax, ay, az)
                                        b1, b2, b3, b4 = qmul(H[1], H[2], H[3], H[4], b1, b2, b3, b4)
                                        P[grip] = {b1, b2, b3, b4, H[5] + ax, H[6] + ay, H[7] + az}
                                    end
                                end
                            end
                            local q1, q2, q3, q4, X, Y, Z = lie()
                            if grip then         -- (the bone it hangs from, at the grip)
                                local g1, w0, st7 = P[grip], P[up[hook]], sits[hook]
                                local hx, hy, hz, hw = qmul(-w0[1], -w0[2], -w0[3], w0[4], g1[1], g1[2], g1[3], g1[4])
                                hx, hy, hz, hw = qmul(hx, hy, hz, hw, -st7[1], -st7[2], -st7[3], st7[4])
                                if last2 and last2[1] * hx + last2[2] * hy + last2[3] * hz + last2[4] * hw < 0 or not last2 and hw < 0 then hx, hy, hz, hw = -hx, -hy, -hz, -hw end
                                last2 = {hx, hy, hz, hw}
                                hang[1][f + 1], hang[2][f + 1], hang[3][f + 1], hang[4][f + 1] = hx, hy, hz, hw
                                local ax, ay, az = qrot(-w0[1], -w0[2], -w0[3], w0[4], g1[5] - w0[5], g1[6] - w0[6], g1[7] - w0[7])
                                hang[5][f + 1], hang[6][f + 1], hang[7][f + 1] = ax - st7[5], ay - st7[6], az - st7[7]
                            end
                            local wp, sit = P[grip or up[x]], sits[x]
                            local lx, ly, lz, lw = qmul(-wp[1], -wp[2], -wp[3], wp[4], q1, q2, q3, q4)
                            lx, ly, lz, lw = qmul(lx, ly, lz, lw, -sit[1], -sit[2], -sit[3], sit[4])
                            local tx, ty, tz = qrot(-wp[1], -wp[2], -wp[3], wp[4], X - wp[5], Y - wp[6], Z - wp[7])
                            if last and last[1] * lx + last[2] * ly + last[3] * lz + last[4] * lw < 0 or not last and lw < 0 then lx, ly, lz, lw = -lx, -ly, -lz, -lw end
                            last = {lx, ly, lz, lw}
                            out[1][f + 1], out[2][f + 1], out[3][f + 1], out[4][f + 1] = lx, ly, lz, lw
                            out[5][f + 1], out[6][f + 1], out[7][f + 1] = tx - sit[5], ty - sit[6], tz - sit[7]
                        end
                        here.bones[x] = out
                        if grip then here.bones[hook] = hang end
                        if turns then for _, h in ipairs(turns.l) do here.bones[h] = turns[h].rows end end
                        if arm and turns then here.bones[arm.s] = arm.rows end
                    end
                end
            end
            if not next(here.bones) then return part end
            local rest = {}                      -- (its old way out, the new one in)
            for i = 0, 127 do if not here.bones[i] then rest[i] = i end end
            local less = F.retarget(part, rest)
            return less and F.graft(less, here) or part
        end
        re.nm, re.W, re.up = nm, W, up
        local spells = false
        for k in pairs(o.G or {}) do if k:find('^m[awbns]%d') and not o.lent then spells = true end end
        re.two = (hover ~= nil and not o.floats) or next(quiet) ~= nil or (calm ~= nil and spells)      -- (a fight changes how it casts or where its name is)
        return re
    end
    function F.merge(mine, theirs, map, turn, points, ref_at, more, held, own_n, skirt, extra, tint, re)              -- two files' bytes (and, for another skeleton, which bone is which) -> the new one's | nil, why
        local A, B = parts(mine), parts(theirs)
        if not A or not B or not A[1] or not B[1] then return nil, 'a file isn\'t laid out as expected' end
        local own, order, whole = {}, {}, {}          -- the NPC's parts, out of their folders
        for _, c in ipairs(A) do
            -- (for another skeleton the fighter's stance is taken: the NPC's own is how it stands about)
            if c.kind > 1 and not (map and c.kind == 0x2b and c.name:sub(1, 3) == 'btl') then
                local k = c.name .. c.kind
                if not own[k] then own[k] = c; order[#order + 1] = c end
                if c.kind == 0x2b then whole[c.name:sub(1, 3)] = true end
            end
        end
        -- (its look is every texture and mesh it has: several can go by one name, like the five parts of a Moogle. One skeleton)
        local looks, boned = {}, false
        for _, c in ipairs(A) do
            if c.kind == 0x20 or c.kind == 0x2a or c.kind == 0x29 and not boned then looks[#looks + 1] = c; boned = boned or c.kind == 0x29 end
        end
        -- A model's "info" says how it is shown: among other things whether what it holds is out all the time or only in a fight
        -- (the fighter's way is taken, or a borrowed sword never goes away), and how big each part of the body is (the NPC's own)
        local sizes
        for _, c in ipairs(A) do if c.kind == 0x45 and c.to - c.from + 1 >= 32 then sizes = mine:sub(c.from + 26, c.from + 29); break end end
        local out, have, used, depth, placed = {}, {}, {}, 0, false
        local grafts
        local function put(data, c)
            local part = data:sub(c.from, c.to)
            if tint and data == theirs and c.kind == 0x05 and tint[c.name] then      -- (a light in another colour: three bytes of it)
                local t = tint[c.name]
                if #part >= 16 + t[1] + 3 then part = part:sub(1, 16 + t[1]) .. string.char(t[2], t[3], t[4]) .. part:sub(16 + t[1] + 4) end
            end
            if re then                               -- (the body on its teacher's bones: see F.onto)
                if c.kind == 0x2b then if data == theirs then part = re.theirs(part, c) else part = re.mine(part, c) end
                elseif c.kind == 0x29 and data == mine then part = re.skel
                elseif c.kind == 0x2a and data == mine then part = re.mesh(part); if not part then re.failed = true end end
                if part then out[#out + 1] = part end
                return
            end
            if map and c.kind == 0x2b and data == theirs then      -- the fighter's motions, for this body's bones
                local grip = held and held.grips and held.grips[c.name:sub(1, 3)]
                local m2 = map
                local cloth = skirt and skirt[c.name:sub(1, 3)]
                local skip = cloth and cloth.skip
                if held and held.hand and next(held.hand) or skip and next(skip) then
                    m2 = {}
                    for x, y in pairs(map) do if not (held and held.hand and held.hand[x]) and not (skip and skip[x]) then m2[x] = y end end
                end
                part = F.retarget(part, m2, turn)
                for _, also in ipairs({grip or false, skirt and skirt[c.name:sub(1, 3)] or false}) do
                    if part and also then            -- (what's held: where it is as seen from this body's hand; and the cloth the legs push)
                        local mine_here = {fr = also.fr, bones = {}}
                        for y, rows in pairs(also.bones) do if also.part[y] == c.name then mine_here.bones[y] = rows end end
                        if next(mine_here.bones) then part = F.graft(part, mine_here) end
                    end
                end
            end
            if grafts and c.kind == 0x2b and data == mine and c.name:sub(4, 4) == '0' then      -- (not a blink or a moving mouth: those play on top)
                local more = grafts[c.name:sub(1, 3)] or grafts.idl or grafts.any
                if more then part = F.graft(part, more) end
            end
            if points and ref_at and c.kind == 0x29 and data == mine then
                if more and more ~= '' then           -- the new bones go behind its own, and it says how many there are now
                    local n = part:byte(19) + part:byte(20) * 256
                    local to = n + #more / 30
                    local body = part:sub(17, 18) .. string.char(to % 256, math.floor(to / 256)) .. part:sub(21, 20 + n * 30) .. more .. part:sub(21 + n * 30)
                    body = body .. ('\0'):rep((16 - (#body + 16) % 16) % 16)
                    local v = u32(part, 5)
                    local _, was = head(v)
                    part = part:sub(1, 4) .. le32(v - was / 16 * 128 + (#body + 16) / 16 * 128) .. part:sub(9, 16) .. body
                end
                for slot, rec in pairs(points) do
                    local at = 16 + ref_at + slot * 26
                    if at + 25 <= #part then part = part:sub(1, at - 1) .. rec .. part:sub(at + 26) end
                end
            end
            out[#out + 1] = part
        end
        -- What the added bones (lights that circle, what it holds) do in each kind of the fighter's motions: for the body's own
        -- motions of that kind. What it holds is put away in those (so small it can't be seen), unless that's been turned off
        if map and own_n then
            local only, away, any = {}, {}, false
            for _, y in ipairs(held and held.small or {}) do away[y] = true end
            for x, y in pairs(map) do if y >= own_n then only[x] = y; any = true end end
            if any then
                grafts = {}
                local dd = 0
                for _, c in ipairs(B) do
                    if c.kind == 1 then dd = dd + 1 elseif c.kind == 0 then dd = dd - 1
                    elseif dd == 1 and c.kind == 0x2b then
                        local part = F.retarget(theirs:sub(c.from, c.to), only, turn)
                        if part then
                            local t = F.tracks(part)
                            local g = grafts[c.name:sub(1, 3)]
                            if not g then g = {fr = t.fr, bones = {}}; grafts[c.name:sub(1, 3)] = g end
                            if t.fr == g.fr then for bone, rows in pairs(t.bones) do if not g.bones[bone] then g.bones[bone] = rows end end end
                        end
                    end
                end
                grafts.any = grafts.idl or grafts.btl or {fr = 1, bones = {}}
                local grips = held and held.grips or {}
                for name, g in pairs(grafts) do
                    -- (what's held stays in the hand through the body's own motions: as in the fighter's of that kind, else its stance)
                    local grip = grips[name] or grips.btl
                    if grip then
                        for y, rows in pairs(grip.bones) do
                            if grip.fr == g.fr then g.bones[y] = rows
                            else local t = {} for k = 1, 10 do t[k] = type(rows[k]) == 'table' and rows[k][1] or rows[k] end g.bones[y] = t end
                        end
                    end
                    for y in pairs(away) do
                        local rows = g.bones[y] or {0, 0, 0, 1, 0, 0, 0, 1, 1, 1}
                        g.bones[y] = {rows[1], rows[2], rows[3], rows[4], rows[5], rows[6], rows[7], 0.001, 0.001, 0.001}
                    end
                end
            end
        end
        -- (0.70.70) A fighter's file that keeps each part of its body in a folder of its own (head, body, hands, legs, feet, as a
        -- player's gear: Qultada) has its weapons in folders too. Only the folders with a weapon come along: the others are the
        -- fighter's own body, which drawn over the NPC's made a monster of the two (Cornelia taught by Qultada)
        local skipB = {}
        do
            local d2, from, has_mesh, has_wep = 0, nil, false, false
            for bi, c in ipairs(B) do
                if c.kind == 1 then
                    d2 = d2 + 1
                    if d2 == 2 then from, has_mesh, has_wep = bi, false, false end
                elseif c.kind == 0 then
                    if d2 == 2 and from and has_mesh and not has_wep then for j = from, bi do skipB[j] = true end end
                    d2 = d2 - 1
                elseif d2 >= 2 and c.kind == 0x2a then
                    has_mesh = true
                    if c.name:find('^wep') then has_wep = true end
                end
            end
        end
        for bi, c in ipairs(B) do
            local k = c.name .. c.kind
            if skipB[bi] then
            elseif c.kind == 1 then depth = depth + 1; put(theirs, c)
            elseif c.kind == 0 then
                if depth == 1 then                   -- the end of it all: what only the NPC has (its gestures, their sounds ...)
                    for _, o in ipairs(order) do
                        local ko = o.name .. o.kind
                        if not LOOK[o.kind] and o.kind ~= 0x45 and not used[ko] and not have[ko] then have[ko] = true; put(mine, o) end
                    end
                    for _, x in ipairs(extra or {}) do      -- (the motions of its teacher's special moves, for this body's bones)
                        local ko = x.name .. 0x2b
                        if not have[ko] then have[ko] = true; out[#out + 1] = x.part end
                    end
                end
                depth = depth - 1; put(theirs, c)
            elseif depth > 1 and map and not re and c.kind == 0x2a then       -- (a weapon kept in a folder of its own: for this body's bone numbers)
                local part = remesh(theirs:sub(c.from, c.to), map)
                if part then out[#out + 1] = part end
            elseif depth > 1 then put(theirs, c)       -- (folders inside stay as they are: footsteps and such)
            elseif LOOK[c.kind] then
                if not placed then
                    placed = true
                    for _, kind in ipairs({0x20, 0x29, 0x2a}) do
                        for _, o in ipairs(looks) do if o.kind == kind then put(mine, o) end end
                        -- (what the fighter holds, after the body's own)
                        if held and kind == 0x20 then for _, part in ipairs(held.tex) do out[#out + 1] = part end end
                        if held and kind == 0x2a then for _, part in ipairs(held.mesh) do out[#out + 1] = part end end
                    end
                end
            else
                local o = own[k]                     -- its own way to stand, walk and appear stays
                -- (what plays one of its own motions is its own, too: its gestures stay just as they were)
                if c.kind == 0x45 then
                    local part = theirs:sub(c.from, c.to)
                    if sizes and #part >= 32 then
                        local sz = sizes
                        if re and re.shrink then       -- (see F.onto: it was made as big as its teacher)
                            local t = {}
                            for k = 1, 4 do local v = sz:byte(k); t[k] = string.char(math.max(1, math.min(255, math.floor(v * re.shrink + 0.5)))) end
                            sz = table.concat(t)
                        end
                        part = part:sub(1, 26) .. sz .. part:sub(31)
                    end
                    out[#out + 1] = part
                elseif o and (c.kind == 0x2b or c.kind == 0x07 and (c.name == 'init' or c.name == 'pop0' or whole[c.name:sub(1, 3)])) then
                    used[k] = true; put(mine, o)
                elseif c.kind == 0x2b and whole[c.name:sub(1, 3)] then      -- a motion often comes in parts (legs, body, tail): none of the fighter's goes with the NPC's own
                else put(theirs, c) end
                have[k] = true
            end
        end
        if not placed or depth ~= 0 then return nil, NO_LOOK end
        if re and re.failed then return nil, 'a mesh couldn\'t be made for the new bones' end
        return table.concat(out)
    end
    local function overlays()                        -- XIPivot's other mods, first to last: the first that has a file is the one the game gets
        local f = io.open(F.pivot() .. 'data/settings.xml', 'r')
        local s = f and f:read('*a') or ''
        if f then f:close() end
        local l = {}
        for o in (s:match('<overlays>(.-)</overlays>') or ''):gmatch('[^,]+') do
            o = o:gsub('^%s+', ''):gsub('%s+$', '')
            if o ~= NAME and o ~= '' then l[#l + 1] = o end
        end
        return l
    end
    local function has(o, p) local g = io.open(F.pivot() .. 'data/DATs/' .. o .. p, 'rb'); if g then g:close(); return true end return false end
    local function source(p)                         -- a model's file as the game shows it now: another mod's (HD textures), else the game's own
        for _, o in ipairs(overlays()) do if has(o, p) then return F.pivot() .. 'data/DATs/' .. o .. p end end
        return F.game() .. p
    end
    -- XIPivot is told to look at our folder again. Where another mod has one of our models too, ours has to come before it (it was
    -- made from that mod's file, so its look is kept): that mod and those after it are taken off and put back behind ours, in their order
    -- Is a taught NPC built just like its teacher, bone for bone? Then the teacher's special moves, which bring motions made for
    -- the teacher's bones, move it right. Otherwise such a move would turn the wrong bones
    F.moves, F.way, F.MIRROR = F.moves or {}, F.way or {}, 12
    function F.same_bones(n)
        if F.way[n] == 'onto' then return true end
        local d = F.built[n]
        local a, b = F.db and F.db[n], d and F.db and F.db[d]
        return a and b and a.sig ~= nil and a.sig == b.sig or false
    end
    -- (0.85.3) One of your game windows at a time: each writes XIPivot's settings file, and one that read it while another had some of the mods
    -- taken off for a moment lost them. data/pivot_turn.txt says whose turn it is, for two seconds
    local TURN, queued = windower.addon_path .. 'data/pivot_turn.txt', nil
    local function others_turn()
        local f = io.open(TURN, 'r')
        local s = f and f:read('*a') or ''
        if f then f:close() end
        local id, at = s:match('^(%d+) (%d+)')
        local p = windower.ffxi.get_player() or {}
        return id and tonumber(id) ~= (p.id or 0) and math.abs(os.time() - tonumber(at)) < 3
    end
    function F.wait() return queued and 3.5 or 0 end
    function F.refresh(quiet)
        if others_turn() then
            if not queued then queued = true; coroutine.schedule(function() queued = nil; F.refresh(quiet) end, 2.2 + math.random() * 1.5) end
            return
        end
        do
            local f = io.open(TURN, 'w')
            if f then f:write(((windower.ffxi.get_player() or {}).id or 0) .. ' ' .. os.time()); f:close() end
        end
        local l, first = overlays(), nil
        local clash = {}
        for i, o in ipairs(l) do
            for _, p in pairs(F.files) do if has(o, p) then first = first or i; clash[#clash + 1] = o; break end end
        end
        -- (0.70.75) another mod (an HD pack) with its own copy of a model DressUpPlus made again: told once, as DressUpPlus goes ahead of it
        -- for those files, and the body is made from the other mod's copy, so its look stays. Put behind it, DressUpPlus's bodies wouldn't be seen at all
        if #clash > 0 and not quiet and not F.told_clash then
            F.told_clash = true
            e.msg(('%s also %s its own copy of a model DressUpPlus taught to fight. DressUpPlus was made from that copy (its look stays) and goes ahead of it in XIPivot\'s list. If a taught one ever looks untaught, put DressUpPlus first there.'):format(table.concat(clash, ', '), #clash > 1 and 'have' or 'has'))
        end
        local c = {'pivot r ' .. NAME}
        if first then for i = first, #l do c[#c + 1] = 'pivot r "' .. l[i] .. '"' end end
        c[#c + 1] = 'wait 0.3'
        c[#c + 1] = 'pivot a ' .. NAME
        if first then for i = first, #l do c[#c + 1] = 'pivot a "' .. l[i] .. '"' end end
        windower.send_command(table.concat(c, '; '))
    end
    -- (0.71.4) Some fighters (a samurai, a guard) have everything a spell needs but the poses: their "cast" is nobody moving. Somebody else on the
    -- very same bones often has them, the ones players cast with. Then the fighter's file is read as if they were its own: the poses, how
    -- black and white magic play them, and "cast" and "shot", which all other magic (blue, songs, ninjutsu) goes by, with the black ones
    F.CASTS = {'mb0', 'mb1', 'mb2', 'mw0', 'mw1', 'mw2'}
    function F.caster(d)                             -- who can lend them | nil
        local r = F.db and F.db[d]
        if not r or not r.close then return nil end
        for _, m in ipairs(r.mo) do if m:find('^m[awbns]%d') then return nil end end
        local best
        for n, q in pairs(F.db) do
            if n ~= d and q.close == r.close and q.bones == r.bones then
                local has, all = {}, true
                for _, m in ipairs(q.mo) do has[m] = true end
                for _, m in ipairs(F.CASTS) do if not has[m] then all = false end end
                -- (the trusts first: their files are whole)
                if all and (not best or (n >= 3000) ~= (best >= 3000) and n >= 3000 or (n >= 3000) == (best >= 3000) and n < best) then best = n end
            end
        end
        return best
    end
    -- (0.71.5) Players on the same bones have more: a pose of its own for blue magic, and drawing a weapon and putting it away. Which way of
    -- holding a weapon (the number the game has for it: 2 is a great sword or a great katana) isn't in a fighter's file, so it's told here
    F.WIELDS = {[2184] = 2}
    -- (0.71.8) On a player the game leaves the left wrist of Excenmille's skeleton at rest, whatever a motion says of it: Tiana's hand stood
    -- open over the handle. So in the body for a fight that wrist rests the way it is in the stance (and the motions say what's left)
    F.STIFF = {[2181] = 71}
    function F.set_rest(data, x)                     -- the file with that bone at rest as in the first moment of the stance | nil
        local P = parts(data)
        local sk, st
        for _, c in ipairs(P or {}) do
            if c.kind == 0x29 and not sk then sk = c elseif c.kind == 0x2b and c.name == 'btl0' then st = c end
        end
        if not sk or not st then return nil end
        local o = sk.from + 16 + 4 + x * 30 + 2      -- (each bone: its parent, a flag, how it's turned, where it is)
        local function f(i) return f32(data, i) end
        local a, b, c, d = f(o), f(o + 4), f(o + 8), f(o + 12)
        local g = F.tracks(data:sub(st.from, st.to)).bones[x]
        if not g then return nil end
        local n1, n2, n3, n4 = qmul(row(g, 1, 0), row(g, 2, 0), row(g, 3, 0), row(g, 4, 0), a, b, c, d)
        local l = math.sqrt(n1 * n1 + n2 * n2 + n3 * n3 + n4 * n4)
        n1, n2, n3, n4 = n1 / l, n2 / l, n3 / l, n4 / l
        local k1, k2, k3, k4 = qmul(a, b, c, d, -n1, -n2, -n3, n4)
        local out = {}
        for _, q in ipairs(P) do
            local part = data:sub(q.from, q.to)
            if q == sk then
                local i = o - sk.from + 1
                part = part:sub(1, i - 1) .. p32(n1) .. p32(n2) .. p32(n3) .. p32(n4) .. part:sub(i + 16)
            elseif q.kind == 0x2b then
                local t = F.tracks(part)
                local r = t and t.bones[x]
                if r then
                    local w = {{}, {}, {}, {}, r[5], r[6], r[7], r[8], r[9], r[10]}
                    for m = 0, t.fr - 1 do w[1][m + 1], w[2][m + 1], w[3][m + 1], w[4][m + 1] = qmul(row(r, 1, m), row(r, 2, m), row(r, 3, m), row(r, 4, m), k1, k2, k3, k4) end
                    local rest = {}
                    for i = 0, 127 do if i ~= x then rest[i] = i end end
                    local less = F.retarget(part, rest)
                    part = less and F.graft(less, {fr = t.fr, bones = {[x] = w}}) or part
                end
            end
            out[#out + 1] = part
        end
        return table.concat(out)
    end
    F.RACES = {7112, 10288, 13464, 16640, 19816, 23216, 26392}
    function F.player(q)                             -- the first number of the race whose bones these are | nil
        local D = e.file and F.bones(q)
        if not D then return nil end
        for _, h in ipairs(F.RACES) do
            local p = e.file(h - 40)
            local N = p and F.bones(p)
            if N and N.n == D.n then
                local same = true
                for i = 1, D.n - 1 do
                    local x, y = D[i], N[i]
                    if x[1] ~= y[1] then same = false; break end
                    for k = 6, 8 do if math.abs(x[k] - y[k]) > 0.003 then same = false end end
                end
                if same then return h, D end
            end
        end
    end
    function F.names_in(n)                           -- what the file made for it can do, by name (looked at once)
        local p = F.built[n] and F.files[n]
        if not p then return {} end
        F.can = F.can or {}
        if not F.can[n] then
            local has = {}
            local data = read(F.root() .. p)
            for _, c in ipairs(data and parts(data) or {}) do if c.kind == 7 then has[c.name] = true end end
            F.can[n] = has
        end
        return F.can[n]
    end
    -- those of a player, for this fighter: -> parts to add | nil. one(): a motion's layers made one, the held thing put away
    function F.player_ways(theirs, d, q, weps, one)
        local h, D = F.player(q)
        if not h then return nil end
        local data = read(e.file(h - 40) or '')
        local P = data and parts(data)
        if not P then return nil end
        local out, blue, ma = {}, {}, {}
        for _, c in ipairs(P) do
            if c.kind == 7 and (c.name == 'cabl' or c.name == 'shbl' or c.name == 'ssb1') and not blue[c.name] then blue[c.name] = data:sub(c.from, c.to)
            elseif c.kind == 0x2b and c.name:find('^ma[012]%d$') then
                local k3 = c.name:sub(1, 3)
                ma[k3] = ma[k3] or {}; table.insert(ma[k3], {name = c.name, part = data:sub(c.from, c.to)})
            end
        end
        if blue.cabl and blue.shbl and blue.ssb1 and ma.ma0 and ma.ma1 and ma.ma2 then
            local a0, a1, a2 = one('ma0', ma.ma0), one('ma1', ma.ma1), one('ma2', ma.ma2)
            if a0 and a1 and a2 then for _, x in ipairs({blue.cabl, blue.shbl, blue.ssb1, a0, a1, a2}) do out[#out + 1] = x end end
        end
        -- drawing it and putting it away
        local w = F.WIELDS[d]
        local wdata = w and read(e.file(h + 2560 + w) or '')
        local W = wdata and parts(wdata)
        local wep, more
        for x in pairs(weps) do more = wep ~= nil; wep = x end
        local g1 = D.ref and D.ref[127]
        local grip = g1 and not g1.zero and g1[1] or 0
        local hook = wep and D[wep][1]
        local stance
        for _, c in ipairs(parts(theirs)) do if c.kind == 0x2b and c.name == 'btl0' then stance = F.tracks(theirs:sub(c.from, c.to)) end end
        if W and wep and not more and grip > 0 and hook and hook > 0 and hook ~= grip and stance then
            local S = F.posed(D, stance, 0)
            local function rel(u, v)                 -- v as u sees it
                local a, b, c, e2 = qmul(-u[1], -u[2], -u[3], u[4], v[1], v[2], v[3], v[4])
                local x, y, z = qrot(-u[1], -u[2], -u[3], u[4], v[5] - u[5], v[6] - u[6], v[7] - u[7])
                return {a, b, c, e2, x, y, z}
            end
            local hold = rel(S[grip], S[wep])        -- how it lies in his hand when he stands ready
            for _, way in ipairs({{'in 0', 'dra0', 'sinr', true}, {'out0', 'shd0', 'sotr', false}}) do
                local play
                for _, c in ipairs(W) do if c.kind == 7 and c.name == way[1] then play = wdata:sub(c.from, c.to); break end end
                local at = play and play:find('\5\10..........?', 81)
                local k3 = at and play:sub(at + 8, at + 10)
                local list = {}
                for _, c in ipairs(W) do if c.kind == 0x2b and k3 and c.name:sub(1, 3) == k3 then list[#list + 1] = {name = c.name, part = wdata:sub(c.from, c.to)} end end
                local fr = list[1] and F.tracks(list[1].part).fr
                if fr and fr > 4 then
                    local g = {fr = fr, bones = {}}
                    for _, x in ipairs(list) do for y, rows in pairs(F.tracks(x.part).bones) do if not g.bones[y] then g.bones[y] = rows end end end
                    local hk, wp = {{}, {}, {}, {}, {}, {}, {}, 1, 1, 1}, {{}, {}, {}, {}, {}, {}, {}, {}, {}, {}}
                    local rk, rw = D[hook], D[wep]
                    for f = 0, fr - 1 do
                        local T = F.posed(D, g, f)
                        local r = rel(T[D[hook][1]], T[grip])      -- (the bone it hangs from goes where the grip is)
                        local a, b, c2, d2 = qmul(r[1], r[2], r[3], r[4], -rk[2], -rk[3], -rk[4], rk[5])
                        hk[1][f + 1], hk[2][f + 1], hk[3][f + 1], hk[4][f + 1] = a, b, c2, d2
                        hk[5][f + 1], hk[6][f + 1], hk[7][f + 1] = r[5] - rk[6], r[6] - rk[7], r[7] - rk[8]
                        a, b, c2, d2 = qmul(hold[1], hold[2], hold[3], hold[4], -rw[2], -rw[3], -rw[4], rw[5])
                        wp[1][f + 1], wp[2][f + 1], wp[3][f + 1], wp[4][f + 1] = a, b, c2, d2
                        wp[5][f + 1], wp[6][f + 1], wp[7][f + 1] = hold[5] - rw[6], hold[6] - rw[7], hold[7] - rw[8]
                        -- (halfway his hand is at the sheath: from there on it's seen, or till there)
                        local out_ = way[4] and f >= fr / 2 or not way[4] and f < fr / 2
                        for k = 8, 10 do wp[k][f + 1] = out_ and 1 or 0.001 end
                    end
                    local made = one(k3, list, {[hook] = hk, [wep] = wp})
                    if made then
                        out[#out + 1] = made
                        -- (0.71.8) When a fight begins or ends, the game itself plays what is called "in 0" or "out0" (the number is what the weapon
                        -- says of itself) from the body that is shown, whoever wears it. With the player's own lists in the file the drawing starts by
                        -- itself, together with the stance, and the game waits till it's done. (Started from outside it came 0.4 s late)
                        for k = 0, 4 do out[#out + 1] = way[1]:sub(1, 3) .. k .. play:sub(5) end
                    end
                end
            end
        end
        return #out > 0 and out or nil
    end
    function F.lend(theirs, d, q)                    -- the fighter's file with them in it | nil: as it is
        local who = F.caster(d)
        local p = who and F.path(who) or ''
        local lent = p ~= '' and read(F.game() .. p)
        local A, B = parts(theirs), lent and parts(lent)
        if not A or not B then return nil end
        local has, lists, poses, weps, others = {}, {}, {}, {}, {}
        for _, c in ipairs(A) do
            if c.kind == 7 then has[c.name] = true end
            if c.kind == 0x2b and c.name:find('^m[awbns]%d') then return nil end
            if c.kind == 0x2a then for x in pairs(mesh_bones(theirs:sub(c.from, c.to)) or {}) do (c.name:sub(1, 3) == 'wep' and weps or others)[x] = true end end
        end
        if not has.cast or not has.shot then return nil end
        -- (one whose "cast" or "shot" plays a motion it has, whatever that is called, casts its own way: that stays)
        for _, c in ipairs(A) do
            if c.kind == 7 and (c.name == 'cast' or c.name == 'shot') then
                local d2, o = theirs:sub(c.from + 16, c.to), 64
                while o + 12 <= #d2 and d2:byte(o + 2) > 0 and (o == 64 or d2:byte(o + 1) > 0) do
                    local k3 = d2:sub(o + 9, o + 11)
                    if d2:byte(o + 1) == 5 then for _, m in ipairs(A) do if m.kind == 0x2b and m.name:sub(1, 3) == k3 then return nil end end end
                    o = o + d2:byte(o + 2) * 4
                end
            end
        end
        for x in pairs(others) do weps[x] = nil end
        local want, seen_, groups = {}, {}, {}
        for _, m in ipairs(F.CASTS) do want[m] = true end
        local start
        for _, c in ipairs(B) do
            local part = lent:sub(c.from, c.to)
            if c.kind == 7 and (c.name == 'cabk' or c.name == 'cawh' or c.name == 'shbk' or c.name == 'shwh' or c.name == 'ssbk' or c.name == 'sswh') and not lists[c.name] then lists[c.name] = part
            elseif c.kind == 0x2b and want[c.name:sub(1, 3)] and not seen_[c.name] then
                seen_[c.name] = true
                local k3 = c.name:sub(1, 3)
                if not groups[k3] then groups[k3] = {}; poses[#poses + 1] = k3 end
                table.insert(groups[k3], {name = c.name, part = part})
            end
        end
        if #poses < 6 or not (lists.cabk and lists.cawh and lists.shbk and lists.shwh and lists.ssbk and lists.sswh) then return nil end
        -- Such a pose comes in three layers (legs, body, face) or in one. The fighter's stance is in one: with a layer of the pose still on top
        -- of it his arms could stay as they were in the spell. So each is made one, too; and what he holds is put away in it (so small it can't be seen)
        local function one(k3, list, put)
            table.sort(list, function(u, v) return u.name < v.name end)
            local base = list[1].part
            local g = {fr = F.tracks(base).fr, bones = {}}
            for _, x in ipairs(list) do
                local t = F.tracks(x.part)
                if t.fr ~= g.fr then return nil end
                for y, rows in pairs(t.bones) do if not g.bones[y] then g.bones[y] = rows end end
            end
            -- (a bone the pose says nothing of is at rest in it. Said outright, the game eases it there)
            for x = 1, (F.db[d].bones or 1) - 1 do if not g.bones[x] then g.bones[x] = {0, 0, 0, 1, 0, 0, 0, 1, 1, 1} end end
            for x in pairs(weps) do g.bones[x] = {0, 0, 0, 1, 0, 0, 0, 0.001, 0.001, 0.001} end
            for x, rows in pairs(put or {}) do g.bones[x] = rows end
            return k3 .. '0' .. F.graft(chunk_with(base, base:sub(17, 18) .. '\0\0' .. base:sub(21, 26)), g):sub(5)
        end
        for i, k3 in ipairs(poses) do
            poses[i] = one(k3, groups[k3])
            if not poses[i] then return nil end
        end
        do
            local ok, r = pcall(F.player_ways, theirs, d, q, weps, one)
            if ok then
                for _, x in ipairs(r or {}) do poses[#poses + 1] = x end
            else F.lend_why = tostring(r) end
        end
        start = lists.cabk:find('mb0?', 1, true)
        if not start then return nil end
        local pose = lists.cabk:sub(start - 8, start + 31)      -- (the entry that plays the pose, over and over while it lasts)
        local function u(v) return le32(v) end
        lists.cast = 'cast' .. u(7 + 160 / 16 * 128) .. lists.cabk:sub(9, 16)
            .. ('\0'):rep(16) .. u(0x40) .. u(0x50) .. u(0x90) .. u(0x21) .. ('\0'):rep(16) .. u(1) .. ('\0'):rep(12)
            .. '\1\2\0\0\0\0\0\0' .. pose:sub(1, 4) .. '\33\0\33\0' .. pose:sub(9) .. '\0\2' .. ('\0'):rep(14) .. '\0\1' .. ('\0'):rep(14)
        lists.shot = 'shot' .. lists.ssbk:sub(5)
        local last, depth = nil, 0
        for i, c in ipairs(A) do
            if c.kind == 1 then depth = depth + 1 elseif c.kind == 0 then depth = depth - 1 elseif c.kind == 0x2b and depth == 1 then last = i end
        end
        if not last then return nil end
        local out = {}
        depth = 0
        for i, c in ipairs(A) do
            if c.kind == 1 then depth = depth + 1 elseif c.kind == 0 then depth = depth - 1 end
            if c.kind == 7 and depth == 1 and lists[c.name] then out[#out + 1] = lists[c.name] else out[#out + 1] = theirs:sub(c.from, c.to) end
            if i == last then
                for _, x in ipairs({'ssbk', 'sswh'}) do if not has[x] then out[#out + 1] = lists[x] end end
                for _, x in ipairs(poses) do out[#out + 1] = x end
            end
        end
        F.lent = who
        return table.concat(out)
    end
    function F.build(n)                              -- true | nil, why
        local d, _, like, how = F.donor(n)
        if not d then return nil, 'no model with the same body can fight' end
        local p, q = F.path(n), F.path(d)
        if p == '' or q == '' then return nil, 'the file wasn\'t found' end
        local mine, theirs = read(source(p)), read(source(q))
        if not mine or not theirs then return nil, 'the file couldn\'t be read' end
        local lent = false
        F.lent = nil
        do
            local casts = false
            for _, c in ipairs(parts(mine) or {}) do if c.kind == 0x2b and c.name:find('^m[awbns]%d') then casts = true end end
            if not casts then
                local ok, r = pcall(F.lend, theirs, d, source(q))
                if ok and r then theirs, lent = r, true elseif not ok then F.lend_why = tostring(r) end
            end
        end
        local map, turn, points, ref_at, more, held, own_n, skirt, extra, taught, tint, onto, onto_why, onto_with
        if like then
            local D, N = F.bones(source(q)), F.bones(source(p))
            local k
            if not D or not N then return nil, 'the file couldn\'t be read' end
            local a, b = F.shape(D), F.shape(N)
            if how == 'like' then map, k = F.match_shape(a, b) else map, k = F.match(D, N) end
            if not map or k < 24 then return nil, 'its bones aren\'t enough like the fighter\'s' end
            -- First the better way: the body on its teacher's bones, which the teacher's special moves fit (F.onto). Where that
            -- can't be done (too many bones together), the older way below. For the better way every pair of bones counts, since
            -- a bone without a partner has to be kept besides the teacher's: so pairs found by likeness are added to the exact ones
            local sk = function(x) return ((F.db and F.db[x] and F.db[x].skel or ''):gsub('%s+$', '')) end
            local one = sk(n) == 'miko' and sk(d) == 'shan' and not e.all_lights()
            local tries = {map}
            if how ~= 'like' then
                local m2 = F.match_shape(a, b)
                if m2 then
                    local mm, taken = {}, {}
                    for x, y in pairs(map) do mm[x] = y; taken[y] = true end
                    for x, y in pairs(m2) do if mm[x] == nil and not taken[y] then mm[x] = y; taken[y] = true end end
                    tries = {mm, map}
                end
            end
            local scale, N2, G
            for _, cand in ipairs(tries) do
                map = cand
                scale = F.scale(a, b, map)
                held = F.held(mine, theirs, map)
                G = F.kinds(theirs)
                -- (a body that floats in its own way of standing, like a Moogle, isn't one that stands on the ground out of a fight
                -- and hovers in one: it is always up there, as its teacher is, and casts up there too)
                local floats = false
                do
                    local own = F.kinds(mine, true).idl
                    for x = 0, 5 do
                        local rows = own and own.bones[x]
                        local ty = rows and rows[6]
                        if type(ty) == 'table' then ty = ty[1] end
                        if ty and math.abs(ty) > 0.3 then floats = true end
                    end
                end
                skirt = nil
                if not e.no_skirt() then skirt = F.skirt(D, N, a, b, map, G) end
                if not (e.old_way and e.old_way()) and not (F.no_onto and F.no_onto[n]) then
                    local with = {skirt = skirt, held = held, G = G, keep_out = e.keep_out(), floats = floats, lent = lent, full_cast = F.peace_pass or nil, sink = one and {28, 29, 30, 31, 33} or nil}
                    onto, onto_why = F.onto(mine, theirs, D, N, a, b, map, scale, with)
                    onto_with = onto and {with = with, scale = scale, D = D, N = N, a = a, b = b} or nil
                    if onto and one then
                        tint = {g1m1 = {252, 8, 14, 96}, t1m1 = {236, 44, 56, 150}}
                        -- (the five lights that are sent under the ground are made black too, which is nothing for a light: when
                        -- the game changes between her two bodies one of them was left burning where she stood)
                        for l in ('fwtis'):gmatch('.') do tint['g1' .. l .. '1'], tint['t1' .. l .. '1'] = {252, 0, 0, 0}, {236, 0, 0, 0} end
                    end
                end
                if onto then break end
            end
            F.said = onto_why
            if onto_why then F.log = F.log or {}; F.log[n] = onto_why end
            if not onto then
            local hands, grips = F.grips(D, a, b, map, G, held.on, scale)
            -- The teacher's special moves bring their own motions, made for the teacher's bones. They're made again for this body's
            -- and put in its file under the same names. Two moves can use one name for different motions: the first one has it
            local moves, names = {}, {}
            for _, mv in ipairs(e.moves and e.moves(d) or {}) do
                local data = read(mv.path)
                local C = data and parts(data)
                if C then
                    local G2, all, mine_all = F.kinds(data, true), {}, true
                    for _, c in ipairs(C) do
                        if c.kind == 0x2b then
                            all[#all + 1] = c
                            if names[c.name] and names[c.name] ~= mv.a then
                                local was = names[c.name .. '!']
                                if was ~= data:sub(c.from, c.to) then mine_all = false end
                            end
                        end
                    end
                    if #all > 0 and mine_all then
                        for _, c in ipairs(all) do names[c.name] = names[c.name] or mv.a; names[c.name .. '!'] = data:sub(c.from, c.to) end
                        G2.btl, G2.idl = G2.btl or G.btl, G2.idl or G.idl
                        local _, g2 = F.grips(D, a, b, map, G2, held.on, scale)
                        g2.btl, g2.idl = nil, nil
                        moves[#moves + 1] = {a = mv.a, data = data, parts = all, grips = g2, skirt = not e.no_skirt() and F.skirt(D, N, a, b, map, G2) or {}}
                    end
                end
            end
            N2, more = F.more_bones(D, N, a, b, map, scale, held.bones, hands)
            for i, part in ipairs(held.mesh) do
                held.mesh[i] = remesh(part, map)
                if not held.mesh[i] then held = nil; break end      -- (no room for its bones: without what it holds)
            end
            if held then                                 -- (what's held, in the body's own bone numbers)
                held.grips, held.hand = {}, {}
                for x in pairs(hands) do if map[x] then held.hand[x] = map[x] end end
                for kind, g in pairs(grips) do
                    local t = {fr = g.fr, bones = {}, part = {}}
                    for x, rows in pairs(g.bones) do if map[x] then t.bones[map[x]], t.part[map[x]] = rows, g.part[x] end end
                    held.grips[kind] = t
                end
            end
            if held and not e.keep_out() then            -- what it holds is put away while it isn't fighting
                held.small = {}
                for x in pairs(hands) do if map[x] and map[x] >= N.n then held.small[#held.small + 1] = map[x] end end      -- (what lies in a hand)
                table.sort(held.small)
            end
            own_n = N.n
            local b2 = F.shape(N2)
            turn = F.turns(a, b2, map, scale)
            extra, taught = {}, {}
            local put = {}
            for _, mv in ipairs(moves) do
                local ok, made = true, {}
                for _, c in ipairs(mv.parts) do
                    if not put[c.name] then
                        local k3 = c.name:sub(1, 3)
                        local cloth, grip = mv.skirt[k3], held and mv.grips[k3]
                        local m2 = {}
                        for x, y in pairs(map) do if not (held and held.hand and held.hand[x]) and not (cloth and cloth.skip and cloth.skip[x]) then m2[x] = y end end
                        local part = F.retarget(mv.data:sub(c.from, c.to), m2, turn)
                        if not part then ok = false; break end
                        if grip then                 -- (what's held, as seen from this body's hand)
                            local t = {fr = grip.fr, bones = {}}
                            for x, rows in pairs(grip.bones) do if map[x] and grip.part[x] == c.name then t.bones[map[x]] = rows end end
                            if next(t.bones) then part = F.graft(part, t) end
                        end
                        if cloth then
                            local t = {fr = cloth.fr, bones = {}}
                            for y, rows in pairs(cloth.bones) do if cloth.part[y] == c.name then t.bones[y] = rows end end
                            if next(t.bones) then part = F.graft(part, t) end
                        end
                        made[#made + 1] = {name = c.name, part = part}
                    end
                end
                if ok then
                    for _, x in ipairs(made) do put[x.name] = true; extra[#extra + 1] = x end
                    taught[#taught + 1] = mv.a
                end
            end
            points, ref_at = F.points(a, b2, map, scale), N2.ref_at
            -- The Star Sybil with Shantotto II's lights: one is enough for her, the blue one (water, 'm' in the file's names, the 5th of the six: the 2nd is wind, green), like the
            -- jewel she wears. The other five are sent far underground: nothing of the file's make-up changes for that
            local skel = function(x) return ((F.db and F.db[x] and F.db[x].skel or ''):gsub('%s+$', '')) end
            if skel(n) == 'miko' and skel(d) == 'shan' and not e.all_lights() then
                for _, slot in ipairs({28, 29, 30, 31, 33}) do
                    if points[slot] then points[slot] = '\0\0' .. ('\0'):rep(12) .. p32(0) .. p32(200) .. p32(0) end
                end
                tint = {g1m1 = {252, 8, 14, 96}, t1m1 = {236, 44, 56, 150}}      -- a dark blue, like the pearl (water's own is a light blue-green)
            end
            end
        end
        -- (0.70.96) A body made for scenes only (Darrcuiln 1) has the very same bones as its teacher, but none of the places on it filled
        -- in: its name goes by place 2, which is at its feet, so it stood in the floor. Then the ones it hasn't got are its teacher's
        if not like then
            local D, N = F.bones(source(q)), F.bones(source(p))
            local skD, skN
            for _, c in ipairs(parts(theirs) or {}) do if c.kind == 0x29 then skD = theirs:sub(c.from, c.to); break end end
            for _, c in ipairs(parts(mine) or {}) do if c.kind == 0x29 then skN = mine:sub(c.from, c.to); break end end
            if D and N and skD and skN and D.n == N.n and D.ref_at and N.ref_at then
                local none = ('\0'):rep(26)
                local function rec(sk, at0, s) return sk:sub(16 + at0 + s * 26, 41 + at0 + s * 26) end
                if rec(skN, N.ref_at, 2) == none and rec(skD, D.ref_at, 2) ~= none and #rec(skD, D.ref_at, 127) == 26 then
                    points, ref_at = {}, N.ref_at
                    for s = 0, 127 do
                        local theirs_is = rec(skD, D.ref_at, s)
                        if rec(skN, N.ref_at, s) == none and theirs_is ~= none then points[s] = theirs_is end
                    end
                end
            end
        end
        local new, why
        if onto then
            new, why = F.merge(mine, theirs, map, nil, nil, nil, nil, held, nil, nil, nil, tint, onto)
            -- (halves that no longer mirror would show as a torn skin: then the older way)
            if new and onto.st.mirror > F.MIRROR then new, why = nil, nil; F.said = ('its halves would be %.0f degrees apart'):format(onto.st.mirror) end
            F.log = F.log or {}; F.log[n] = tostring(F.said or why or onto.st.mirror)
            if not new and why ~= NO_LOOK then
                F.no_onto = F.no_onto or {}
                if not F.no_onto[n] then F.no_onto[n] = true; local ok, r1, r2 = pcall(F.build, n); F.no_onto[n] = nil; if ok then return r1, r2 end return nil, r1 end
            end
        else
            new, why = F.merge(mine, theirs, map, turn, points, ref_at, more, held, own_n, skirt, extra, tint)
        end
        if not new and why == NO_LOOK then      -- (a fighter made of a race and gear has motions but no body of its own: the next one)
            F.bad[d] = true
            if F.donor(n) then return F.build(n) end
        end
        if not new then return nil, why end
        -- (0.70.68) The body out of a fight taught to cast by somebody else (the Star Sybil, casting like Shantotto) is the NPC's own
        -- file, as the game made it: a body on a race's bones (Shantotto's, a Tarutaru's) walks, runs and casts the race's way, whatever
        -- its file says, and hers is her own. Into it: the teacher's casting motions (white and black magic, their parts put together)
        -- made motions of her own bones (exact), the lists that play them, and from the first body the section with its teacher's
        -- lights (her orb) and what the game runs when the weapon is drawn, with the six places those lights hang on (28-33)
        if F.peace_pass and onto and onto.unmine then
            local old = F.files[n] and read(F.root() .. F.files[n])
            local PO = old and parts(old)
            -- (0.70.69) where the casting comes from: this new body (taught: Shantotto's), or the first one (its cast from before, made
            -- on its fighting teacher's bones), whichever //dup fight cast says
            local src, src_re = new, onto
            if e.own_cast and e.own_cast(n) and old and F.last_onto and F.last_onto.unmine then src, src_re = old, F.last_onto end
            local PM, PN = parts(mine), parts(src)
            if PM and PN then
                local function casting(c)
                    if c.kind == 0x2b then return c.name:find('^m[awb]%d%d$') ~= nil end
                    if c.kind == 7 and c.name == 'cast' then return true end      -- (0.70.71: what plays the start of every spell)
                    if c.kind == 7 then local a2, k = c.name:match('^(%a%a)(%a%a)$'); return (a2 == 'ca' or a2 == 'sh' or a2 == 'ss' or a2 == 'st') and (k == 'wh' or k == 'bk' or k == 'so' or k == 'nj' or k == 'sm') end
                    return false
                end
                local groups, order2, lists = {}, {}, {}
                -- (0.70.71) and from the first body what the game runs when the weapon is drawn and put away, which starts and stops
                -- the lights (her orb): her own file has none of these
                do
                    local mine_has = {}
                    for _, c in ipairs(PM) do if c.kind == 7 then mine_has[c.name] = true end end
                    for _, c in ipairs(PO or {}) do
                        if c.kind == 7 and not mine_has[c.name] and (c.name == 'mse0' or c.name == 'mse1' or c.name == 'ids0' or c.name == 'ids1' or c.name == 'ini1') then
                            mine_has[c.name] = true; lists[#lists + 1] = old:sub(c.from, c.to)
                        end
                    end
                end
                for _, c in ipairs(PN) do
                    if c.kind == 0x2b and casting(c) then
                        local k = c.name:sub(1, 3)
                        if not groups[k] then groups[k] = {}; order2[#order2 + 1] = k end
                        table.insert(groups[k], {name = c.name, part = src:sub(c.from, c.to)})
                    elseif c.kind == 7 and casting(c) then lists[#lists + 1] = src:sub(c.from, c.to) end
                end
                local made, bad = {}, nil
                for _, k in ipairs(order2) do
                    local base, g = nil, nil
                    for _, x in ipairs(groups[k]) do if x.name:sub(4, 4) == '0' then base = x.part end end
                    base = base or groups[k][1].part
                    for _, x in ipairs(groups[k]) do
                        local t = F.tracks(x.part)
                        g = g or {fr = t.fr, bones = {}}
                        if t.fr == g.fr then for y, rows in pairs(t.bones) do if not g.bones[y] then g.bones[y] = rows end end end
                    end
                    local whole = F.graft(chunk_with(base, base:sub(17, 18) .. '\0\0' .. base:sub(21, 26)), g)
                    local ok1, her = pcall(src_re.unmine, whole)
                    if ok1 and her then made[#made + 1] = her else bad = tostring(her) break end
                end
                -- the lights' section of the first body (the one after the body's own)
                local tail = ''
                for i, c in ipairs(PO or {}) do
                    if c.kind == 0 and i < #PO then
                        local depth, j = 0, i + 1
                        while j <= #PO do
                            local k = PO[j].kind
                            if k == 1 then depth = depth + 1 elseif k == 0 then depth = depth - 1 end
                            if depth <= 0 then break end
                            j = j + 1
                        end
                        if PO[i + 1].kind == 1 and j <= #PO and old:sub(PO[i + 1].from, PO[j].to):find('efon', 1, true) then tail = old:sub(PO[i + 1].from, PO[j].to) end
                        break
                    end
                end
                if not bad and #made > 0 and #lists > 0 then
                    local out, depth, put = {}, 0, false
                    for _, c in ipairs(PM) do
                        if c.kind == 1 then depth = depth + 1 elseif c.kind == 0 then depth = depth - 1 end
                        if c.kind == 0 and depth == 0 and not put then
                            for _, x in ipairs(made) do out[#out + 1] = x end
                            for _, x in ipairs(lists) do out[#out + 1] = x end
                            put = true
                        end
                        if not casting(c) or depth > 1 then out[#out + 1] = mine:sub(c.from, c.to) end
                    end
                    if put then
                        local body = table.concat(out)
                        if tail ~= '' then
                            local function places(data, P)
                                for _, c in ipairs(P) do
                                    if c.kind == 0x29 then return c.from + 16 + 8 + (data:byte(c.from + 18) + data:byte(c.from + 19) * 256) * 30 end      -- (0.70.73: after the bones, a count and two bytes, then the places)
                                end
                            end
                            local PB = parts(body)
                            local ao, an = places(old, PO), PB and places(body, PB)
                            if ao and an and an + 128 * 26 - 1 <= #body then
                                local at = an + 28 * 26
                                body = body:sub(1, at - 1) .. old:sub(ao + 28 * 26, ao + 34 * 26 - 1) .. body:sub(at + 6 * 26)
                            end
                            body = body .. tail
                        end
                        new = body
                        F.cast_swap = ('her own file, %d casting motions, %d lists%s'):format(#made, #lists, tail ~= '' and ', the lights' or '')
                        F.plain_peace = F.plain_peace or {}
                        F.plain_peace[n] = true
                    end
                else F.cast_swap = 'not done: ' .. tostring(bad or 'nothing to take') end
            end
        end
        local function back(d) return (d:gsub('/', '\\')) end
        local dir = F.root()
        pcall(windower.create_dir, back(dir))
        for part in p:match('^(.*)/[^/]+$'):gmatch('[^/]+') do dir = dir .. '/' .. part; pcall(windower.create_dir, back(dir)) end
        local f = io.open(F.root() .. p, 'wb')
        if not f then                                -- (Windower wouldn't make the folders: Windows will)
            os.execute('mkdir "' .. back(dir) .. '"')
            f = io.open(F.root() .. p, 'wb')
        end
        if not f then return nil, 'the new file couldn\'t be written to ' .. back(dir) end
        f:write(new); f:close()
        -- The body for a fight, in the file of a model that is only ever seen in a scene (F.SPARE): DressUpPlus shows that one
        -- while the weapon is drawn. Only when a fight changes something for this body, and one of those models is free
        local twin, p2, fight_re
        F.twin = F.twin or {}
        if not F.peace_pass then F.twin[n] = nil end
        if onto and onto.two and onto_with and not F.peace_pass and not (e.one_body and e.one_body()) then
            local used = {}
            for k, v in pairs(F.twin) do if k ~= n then used[v] = true end end
            for _, x in ipairs(F.SPARE) do
                local px = F.path(x)
                if not used[x] and x ~= n and x ~= d and px ~= '' and px ~= p then twin, p2 = x, px; break end
            end
            if twin then
                local ok, f2 = pcall(function()
                    local o2 = {}
                    for k, v in pairs(onto_with.with) do o2[k] = v end
                    o2.fight = true
                    local re2 = F.onto(mine, theirs, onto_with.D, onto_with.N, onto_with.a, onto_with.b, map, onto_with.scale, o2)
                    fight_re = re2
                    return re2 and F.merge(mine, theirs, map, nil, nil, nil, nil, held, nil, nil, nil, tint, re2) or nil
                end)
                if ok and f2 and F.STIFF[d] then local ok3, f3 = pcall(F.set_rest, f2, F.STIFF[d]); if ok3 and f3 then f2 = f3 else F.twin_why = tostring(f3) end end
                if ok and f2 then
                    local dir2 = F.root()
                    for part in p2:match('^(.*)/[^/]+$'):gmatch('[^/]+') do dir2 = dir2 .. '/' .. part; pcall(windower.create_dir, back(dir2)) end
                    local g = io.open(F.root() .. p2, 'wb')
                    if not g then os.execute('mkdir "' .. back(dir2) .. '"'); g = io.open(F.root() .. p2, 'wb') end
                    if g then g:write(f2); g:close(); F.twin[n] = twin else twin = nil end
                else F.twin_why = tostring(f2); twin = nil end
            end
        end
        -- (0.70.62) a move of the body's own that it keeps besides its teacher's (the Star Sybil's orb, 2340) brings motions made for
        -- its own bones. Those are made again for each new body, the way its standing and walking are: in the move's own file for
        -- the body for a fight, and under a stand-in number (a move these bodies never have) for the body out of one
        if onto and onto.mine and e.keep_moves then
            local function convert(re, rel, src, as_is)
                local P = parts(src)
                if not P or not as_is and (not re or not re.mine) then return end
                local out = {}
                for _, c in ipairs(P) do
                    local part = src:sub(c.from, c.to)
                    if c.kind == 0x2b and not as_is then local ok, r = pcall(re.mine, part, c); if ok and r then part = r end end
                    out[#out + 1] = part
                end
                local dir3 = F.root()
                for q in rel:match('^(.*)/[^/]+$'):gmatch('[^/]+') do dir3 = dir3 .. '/' .. q; pcall(windower.create_dir, back(dir3)) end
                local h = io.open(F.root() .. rel, 'wb')
                if not h then os.execute('mkdir "' .. back(dir3) .. '"'); h = io.open(F.root() .. rel, 'wb') end
                if h then h:write(table.concat(out)); h:close(); F.moves_made = (F.moves_made or 0) + 1 end
            end
            for _, mv in ipairs(e.keep_moves(n) or {}) do
                local src = read(mv.src)
                if src then
                    if twin and fight_re then convert(fight_re, mv.rel, src) end
                    if F.peace_pass and F.plain_peace and F.plain_peace[n] then convert(nil, mv.alt, src, true)      -- (her own file: her own bones)
                    else convert(onto, (twin or F.peace_pass) and mv.alt or mv.rel, src) end
                end
            end
        end
        F.built[n], F.files[n] = d, p
        if F.can then F.can[n] = nil end
        F.moves[n] = {}
        F.way[n] = onto and 'onto' or nil
        F.stats = onto and onto.st or nil
        F.last_onto = onto
        for _, x in ipairs(taught or {}) do F.moves[n][x] = true end
        f = not F.peace_pass and io.open(F.root() .. '/built90.txt', 'a')
        if f then f:write(n, '|', d, '|', p, '|', ((e.name(n) or ''):gsub('|', '')), ' <- ', ((e.name(d) or ''):gsub('|', '')), '|', table.concat(taught or {}, ','), '|', onto and 'onto' or '', '|', F.twin[n] or '', '\n'); f:close() end
        -- A body that stands on the ground and hovers only in a fight (the Star Sybil, from Shantotto II) learns how to stand
        -- about and cast from somebody else, who casts standing on the ground (Shantotto herself, laughing): its own file is
        -- made again from that one, and the body for a fight stays its fighting teacher's
        local function sk(x) return ((F.db and F.db[x] and F.db[x].skel or ''):gsub('%s+$', '')) end
        if not F.peace_pass then F.peace_log = nil; if F.plain_peace then F.plain_peace[n] = nil end end
    local peace = not F.peace_pass and F.twin[n] and F.PEACE[sk(n) .. '>' .. sk(d)]
        if peace and F.path(peace) ~= '' and F.db and F.db[peace] then
            local keep = {F.built[n], F.files[n], F.moves[n], F.way[n], F.twin[n], F.stats, F.last_onto}
            F.force = F.force or {}
            F.force[n], F.peace_pass = peace, true
            local ok, r1, r2 = pcall(F.build, n)
            F.force[n], F.peace_pass = nil, nil
            F.built[n], F.files[n], F.moves[n], F.way[n], F.twin[n], F.stats, F.last_onto = keep[1], keep[2], keep[3], keep[4], keep[5], keep[6], keep[7]
            F.peace_log = ok and r1 and ((e.own_cast and e.own_cast(n)) and 'its own run, and its cast from before' or ('its own run, and casts as ' .. tostring(e.name(peace)))) or ('kept as it was: ' .. tostring(ok and r2 or r1))
        end
        local m = e.dll()
        if m and m.forget then m.forget() end
        return true
    end
    ---------------------------------------------------------------- Odin without Sleipnir (0.72)
    -- The game has him like that only in a scene: a file with eight motions for Odin's own bones, floating, in which the horse is made too
    -- small to see. There's no model for it, so one is made here, in the place of one that is only ever seen in a scene (1414, as F.SPARE).
    -- It is Odin's file without the horse, with Odin 2's curved sword where the lance was. Standing, moving, attacks and casting keep his
    -- arms as they are on horseback, and take hips and legs from the scene. The horse stays too small to see in every one of them.
    -- moves: his special moves made again the same way, under numbers the game has no use for: {stand-in = his}
    F.FLOATS = {[1414] = {of = 1829, scene = 56742, moves = {}}}
    F.LEGS, F.HORSE, F.ARM = 24, 55, {44, 45, 46, 47, 48}      -- (bones: legs are those before 24, the horse is 55 and what hangs on it, the hand with the sword)
    function F.write_motion(name, fr, speed, bones, n)
        local head_, data, base = {}, {}, 21 * n
        local at = 0
        for i = 0, n - 1 do
            local r = bones[i]
            local ix, first = {}, {}
            for k = 1, 10 do
                local v = r[k]
                local same = type(v) ~= 'table'
                if not same then
                    same = true
                    for f = 2, fr do if math.abs(v[f] - v[1]) > 1e-6 then same = false; break end end
                    first[k] = v[1]
                else first[k] = v end
                if same then ix[k] = 0
                else
                    ix[k] = base + at; at = at + fr
                    for f = 1, fr do data[#data + 1] = p32(v[f]) end
                end
            end
            local o = {le32(i)}
            for _, g in ipairs({{1, 4}, {5, 7}, {8, 10}}) do
                for k = g[1], g[2] do o[#o + 1] = le32(ix[k]) end
                for k = g[1], g[2] do o[#o + 1] = p32(first[k]) end
            end
            head_[#head_ + 1] = table.concat(o)
        end
        local body = '\0\0' .. string.char(n % 256, math.floor(n / 256), fr % 256, math.floor(fr / 256)) .. p32(speed) .. table.concat(head_) .. table.concat(data)
        body = body .. ('\0'):rep((16 - #body % 16) % 16)
        return name .. le32(0x2b + (#body + 16) / 16 * 128) .. ('\0'):rep(8) .. body
    end
    -- u: a motion of his on horseback (nil: the scene's own arms), l: a motion of the scene, leg(f): which moment of it, lean: forward
    -- arm: the sword arm on its own, from a motion on horseback, for when all else is the scene's. calm: where his left hand holds the
    -- reins, as seen from his chest. (0.72.1) On foot there are none: the nearer the hand is to that place, the more the arm hangs the
    -- way it does in the scene, and at both ends of a motion so does his upper body
    function F.reins(D, g, f)
        local W = F.posed(D, g, f)
        local a, b = W[F.LEGS], W[31]
        return qrot(-a[1], -a[2], -a[3], a[4], b[5] - a[5], b[6] - a[6], b[7] - a[7])
    end
    function F.afoot(D, u, l, fr, leg, lean, grip, arm, calm, level, sway)
        local out = {}
        for i = 0, D.n - 1 do out[i] = {{}, {}, {}, {}, {}, {}, {}, {}, {}, {}} end
        local function chain(g, f, to)               -- how a bone is turned in the world (1, 2 and 24 hang on each other)
            local x, y, z, w = 0, 0, 0, 1
            local way, i = {}, to
            while true do table.insert(way, 1, i); if i == 0 then break end i = D[i][1] end
            for _, b in ipairs(way) do
                local r, d = g.bones[b], D[b]
                local a1, a2, a3, a4 = d[2], d[3], d[4], d[5]
                if r then a1, a2, a3, a4 = qmul(row(r, 1, f), row(r, 2, f), row(r, 3, f), row(r, 4, f), a1, a2, a3, a4) end
                x, y, z, w = qmul(x, y, z, w, a1, a2, a3, a4)
            end
            local k = math.sqrt(x * x + y * y + z * z + w * w)
            return x / k, y / k, z / k, w / k
        end
        local function put(i, f, x, y, z, w)         -- bone i turned so, as seen from the one it hangs on
            local d = D[i]
            local a, b, c, e2 = qmul(x, y, z, w, -d[2], -d[3], -d[4], d[5])
            local o = out[i]; o[1][f + 1], o[2][f + 1], o[3][f + 1], o[4][f + 1] = a, b, c, e2
        end
        local T = F.LEGS
        for f = 0, fr - 1 do
            local lf = leg(f)
            for i = 0, D.n - 1 do
                local low = not u or i < T or i >= F.HORSE
                local src = (low and l or u).bones[i]
                for k = 1, 10 do out[i][k][f + 1] = src and row(src, k, low and lf or f) or (k == 4 or k > 7) and 1 or 0 end
            end
            local px, py, pz, pw = chain(l, lf, D[T][1])
            if u then
                local x, y, z, w = chain(u, f, T)
                put(T, f, qmul(-px, -py, -pz, pw, x, y, z, w))
            end
            if lean and lean ~= 0 then
                local hip = D[T][1]
                local ax, ay, az, aw = chain(l, lf, D[hip][1])
                local x, y, z, w = qmul(0, 0, math.sin(lean / 2), math.cos(lean / 2), px, py, pz, pw)
                put(hip, f, qmul(-ax, -ay, -az, aw, x, y, z, w))
            end
            if grip then
                for _, i in ipairs(F.ARM) do for k = 1, 10 do out[i][k][f + 1] = row(grip.bones[i], k, 0) end end
            end
            if arm then
                for i = 40, 48 do for k = 1, 10 do out[i][k][f + 1] = row(arm.bones[i], k, f % (arm.fr - 1)) end end
            end
            if u and calm then
                local hx, hy, hz = F.reins(D, u, f)
                local far = math.sqrt((hx - calm[1]) ^ 2 + (hy - calm[2]) ^ 2 + (hz - calm[3]) ^ 2)
                local function soft(x) x = math.max(0, math.min(1, x)); return x * x * (3 - 2 * x) end
                local hand, trunk = soft((far - 0.1) / 0.7), soft(math.min(f / 12, (fr - 1 - f) / 20))
                for i = T, 39 do
                    local w = i >= 28 and i <= 37 and hand or trunk
                    if w < 1 then
                        local o, s = out[i], l.bones[i]
                        local q = {}
                        for k = 1, 10 do q[k] = row(s, k, lf) end
                        local side = o[1][f + 1] * q[1] + o[2][f + 1] * q[2] + o[3][f + 1] * q[3] + o[4][f + 1] * q[4] < 0 and -1 or 1
                        for k = 1, 10 do o[k][f + 1] = o[k][f + 1] * w + q[k] * (k < 5 and side or 1) * (1 - w) end
                        local n = math.sqrt(o[1][f + 1] ^ 2 + o[2][f + 1] ^ 2 + o[3][f + 1] ^ 2 + o[4][f + 1] ^ 2)
                        for k = 1, 4 do o[k][f + 1] = o[k][f + 1] / n end
                    end
                end
            end
            if arm or u and calm or level then       -- (0.72.3) in the scene he's high up and looks down, chest and all: head and neck as on horseback, the chest most of the way
                for _, h in ipairs({{25, 0.65}, {26, 1}, {27, 1}}) do
                    local i, w = h[1], h[2]
                    local g, m = arm or level or u, (arm and f % (arm.fr - 1)) or (level and 0) or f
                    local x, y, z, v = chain(g, m, i)
                    if w < 1 then
                        local b1, b2, b3, b4 = chain({bones = out}, f, i)
                        local side = x * b1 + y * b2 + z * b3 + v * b4 < 0 and -1 or 1
                        x, y, z, v = x * w + b1 * side * (1 - w), y * w + b2 * side * (1 - w), z * w + b3 * side * (1 - w), v * w + b4 * side * (1 - w)
                        local n = math.sqrt(x * x + y * y + z * z + v * v)
                        x, y, z, v = x / n, y / n, z / n, v / n
                    end
                    local a1, a2, a3, a4 = chain({bones = out}, f, D[i][1])
                    put(i, f, qmul(-a1, -a2, -a3, a4, x, y, z, v))
                end
            end
            if arm or u and calm then                -- (the sword arm keeps its own angle, whatever the chest does: else the tip is in the ground)
                local x, y, z, w
                if arm then x, y, z, w = chain(arm, f % (arm.fr - 1), 40) else x, y, z, w = chain(u, f, 40) end
                if lean and lean ~= 0 then x, y, z, w = qmul(0, 0, math.sin(lean / 2), math.cos(lean / 2), x, y, z, w) end
                local a1, a2, a3, a4 = chain({bones = out}, f, D[40][1])
                put(40, f, qmul(-a1, -a2, -a3, a4, x, y, z, w))
            end
            if sway then
                local all = {bones = out}
                local h1, h2, h3, h4 = chain(all, f, 26)
                local up, list, on = sway(f)
                out[1][6][f + 1] = out[1][6][f + 1] + up
                if on then out[1][5][f + 1] = out[1][5][f + 1] + on end
                for _, s in ipairs(list) do          -- {bone, to the side, round, forward}, in the world
                    local i = s[1]
                    local x, y, z, w = chain(all, f, i)
                    x, y, z, w = qmul(math.sin(s[2] / 2), 0, 0, math.cos(s[2] / 2), x, y, z, w)
                    x, y, z, w = qmul(0, math.sin(s[3] / 2), 0, math.cos(s[3] / 2), x, y, z, w)
                    x, y, z, w = qmul(0, 0, math.sin(s[4] / 2), math.cos(s[4] / 2), x, y, z, w)
                    local a1, a2, a3, a4 = chain(all, f, D[i][1])
                    put(i, f, qmul(-a1, -a2, -a3, a4, x, y, z, w))
                end
                local a1, a2, a3, a4 = chain(all, f, D[26][1])
                put(26, f, qmul(-a1, -a2, -a3, a4, h1, h2, h3, h4))      -- (his eyes stay where they were)
            end
            for k = 8, 10 do out[F.HORSE][k][f + 1] = 0 end
        end
        return out
    end
    -- (0.72.8) Moving, he was as still as a statue being pushed. Now he rises and sinks as he goes, hips and chest turn against each other, the
    -- arms and legs follow a moment later. long: frames until it begins again, much: how much of it
    function F.drift(long, much)
        return function(f)
            local function s(late, twice) return much * math.sin(2 * math.pi * (f / long - late) * (twice and 2 or 1)) end
            return 0.13 * s(0, true), {
                {2, 0.05 * s(0), 0.08 * s(0), 0.03 * s(0, true)},
                {25, -0.09 * s(0.06), -0.17 * s(0.06), 0.07 * s(0.05, true)},
                {29, 0.05 * s(0.15), 0, 0.2 * s(0.15)}, {30, 0, 0, 0.14 * s(0.24)},
                {41, 0, 0, -0.08 * s(0.15)},
                {5, 0, 0, 0.13 * s(0.1)}, {6, 0, 0, 0.13 * s(0.2)}, {8, 0, 0, 0.1 * s(0.28)},
                {15, 0, 0, -0.13 * s(0.1)}, {16, 0, 0, -0.13 * s(0.2)}, {18, 0, 0, -0.1 * s(0.28)}}
        end
    end
    -- (0.78) His swings were made for a rider: hips and legs sat still, and each went another way, as enemies stand all around a horse (the third
    -- to the right, the fourth to the left, the last three behind him). On foot the one he fights is in front of him. So: the ones for
    -- the sides are turned to the front, the ones for behind are front ones again (from), and all of him goes with the blade: he draws
    -- back and turns away, goes in as it comes down, legs and the free arm follow, and he drifts back.
    -- turn: how far the cut is beside the front (radians), wind: how far he turns away first, through: and past it then (past: a good deal further), lift: the sword arm higher
    F.STRIKES = {
        [0] = {from = 'at0', turn = 0.42, wind = 0.55, through = 0.30, lift = 0.22, on = 1.5},
        [1] = {from = 'at1', turn = 0.2, wind = 0.50, through = 0.55, lift = 0, on = 1.1},
        [2] = {from = 'at2', turn = -0.48, wind = 0.45, through = 0.35, lift = 0.25, on = 1.5},
        [3] = {from = 'at3', turn = 0.38, wind = 0.50, through = -0.35, lift = 0.22, on = 1.4},
        -- (0.78.1) his own fifth held the blade straight up by his shoulder as it hit, the handle towards the enemy: a wide sweep instead, right to left
        [4] = {from = 'at2', turn = -0.45, wind = 0.70, through = 0.35, lift = 0.70, on = 1.2, past = 0.9},
        [5] = {from = 'at3', turn = 0.08, wind = 0.75, through = -0.55, lift = 0.30, on = 1.0},
        [6] = {from = 'at1', turn = 0.45, wind = 0.80, through = 0.35, lift = 0, on = 1.6}}
    function F.strike(q, long)                       -- long: moments in the motion; the blow is at the 30th
        local function soft(x) x = math.max(0, math.min(1, x)); return x * x * (3 - 2 * x) end
        local function hill(f, a, b, c, d) return soft((f - a) / (b - a)) * (1 - soft((f - c) / (d - c))) end
        local e = long - 6
        return function(f)
            local w, h = hill(f, 0, 17, 21, 30), hill(f, 21, 31, 46, e)      -- (drawing back, going in)
            local late, legs = hill(f, 23, 34, 48, e), hill(f, 19, 29, 44, e - 4)
            local aim = hill(f, 4, 22, 50, e) * q.turn
            local yaw = aim + (w * q.wind - h * q.through) - (q.past or 0) * hill(f, 29, 38, 42, e + 2)      -- (past: on through the enemy to his other side)
            return -0.30 * w + 0.22 * h, {
                {2, 0, yaw, -0.10 * w + 0.13 * h},
                {25, 0, 0.35 * (w * q.wind - late * q.through), -0.08 * w + 0.14 * h},
                {40, 0, 0, -(q.lift + 0.24) * h},
                {29, 0.10 * w, 0, -0.55 * w + 0.65 * late}, {30, 0, 0, -0.30 * w + 0.25 * late},
                {15, 0, 0, 0.22 * w - 0.72 * legs}, {16, 0, 0, 0.25 * w + 0.62 * legs}, {18, 0, 0, 0.12 * w - 0.10 * legs},
                {5, 0, 0, -0.38 * w + 0.52 * legs}, {6, 0, 0, 0.48 * w + 0.30 * legs}, {8, 0, 0, 0.15 * w + 0.25 * legs}},
                -0.45 * w + q.on * h
        end
    end
    -- Whoever sits on Sleipnir is heard as Sleipnir: Odin's own file has only its neighing for a voice (when he strikes, when he's hit) and its
    -- hooves. The game has one more set under his name, of his floating emblem (Odin Image): short, deep, from far away. So he has that
    -- voice, and nothing is heard of hooves, as he floats
    F.VOICE = {from = 1831, names = {atk1 = 1, atk2 = 1, atk3 = 1, atk4 = 1, dam1 = 1, dam2 = 1, dam3 = 1, dam4 = 1}}
    function F.voices()                              -- name -> the part that has it, from the Image's file
        local p, l = F.path(F.VOICE.from), {}
        local d = p ~= '' and read(source(p))
        for _, c in ipairs(d and parts(d) or {}) do if c.kind == 0x3d and F.VOICE.names[c.name] and not l[c.name] then l[c.name] = d:sub(c.from, c.to) end end
        return l
    end
    -- (0.72.5) How far the game may turn a head towards your target is in the body's skeleton, after its places: to the side, up and down, at
    -- 0.5 away; first the neck, then the chest. Odin has nothing but zeros there, so his never moves. A player has 0.24 0.16 and 0.16 0.06.
    -- He's tall and most of what he fights is below him: more for the neck, less for the chest, as both arms hang on it
    F.TURNS = {0.4, 0.4, 0.5, 0.1, 0.05, 0.5}
    function F.lookable(part)                        -- the skeleton with those, or as it is if it isn't what's expected
        local bones = part:byte(19) + part:byte(20) * 256
        local at = 16 + 4 + 30 * bones
        if #part < at + 4 then return part end
        -- (0.75.2) One bone more, on his weapon: where his power gathers, on the middle of the blade (F.charge). A place's own distance from its bone
        -- stays the same when he's shown smaller, so at 60% it all hung in the air beside the blade; a bone's grows and shrinks with him.
        -- No motion says anything of that bone, so it stays where it is
        if bones == 119 then
            part = part:sub(1, 18) .. '\120\0' .. part:sub(21, at) .. '\48\1' .. ('\0'):rep(12) .. p32(1) .. p32(0) .. p32(0.28) .. p32(-2.9) .. part:sub(at + 1)
            part = part .. ('\0'):rep((16 - #part % 16) % 16)
            part = part:sub(1, 4) .. le32(u32(part, 5) % 128 + #part / 16 * 128) .. part:sub(9)
            bones, at = 120, at + 30
        end
        local places = part:byte(at + 1) + part:byte(at + 2) * 256
        at = at + 4 + 26 * places + 72
        if #part < at + 24 or part:sub(at + 1, at + 8) ~= ('\0'):rep(8) or f32(part, at + 9) ~= 0.5 or part:sub(at + 13, at + 20) ~= ('\0'):rep(8) or f32(part, at + 21) ~= 0.5 then return part end
        local o = {}
        for i, v in ipairs(F.TURNS) do o[i] = p32(v) end
        part = part:sub(1, at) .. table.concat(o) .. part:sub(at + 25)
        -- (0.72.6) Place 22 is where the sprout of Dream Flower and the like stands. It grows along the first direction of the place, and on a player's
        -- head bone that's up. On Odin's it's forward: it came out inside his head. So his place is turned by a quarter, and put a bit under his
        -- crown (the sprout begins 0.1 above the place)
        local p = 16 + 4 + 30 * bones + 4 + 26 * 22
        if part:byte(p + 1) == 27 and part:sub(p + 3, p + 26) == ('\0'):rep(24) then
            part = part:sub(1, p + 2) .. p32(0) .. p32(0) .. p32(math.pi / 2) .. p32(0.09) .. p32(0.16) .. p32(0) .. part:sub(p + 27)
        end
        -- (0.72.7) and a place on the middle of the blade, 45, which nothing uses: where his power gathers (see F.charge)
        p = 16 + 4 + 30 * bones + 4 + 26 * 45
        if part:sub(p + 1, p + 26) == ('\0'):rep(26) then
            part = part:sub(1, p) .. string.char(bones == 120 and 119 or 48) .. '\0' .. ('\0'):rep(16) .. p32(bones == 120 and 0 or 0.28) .. p32(bones == 120 and 0 or -2.9) .. part:sub(p + 27)
        end
        -- (0.72.8) His size, and the place in front of him where a spell goes off (23), were still those of horse and rider: the swirl at the end of
        -- a blue spell came out 6 away from him, on the monster. Now as big as he is himself, and as near as it is on a player of that height
        p = 16 + 4 + 30 * bones + 4 + 26 * 23
        if part:byte(p + 1) == 0 and f32(part, p + 23) == -6 then part = part:sub(1, p + 14) .. p32(0) .. p32(-3.9) .. p32(-1.8) .. part:sub(p + 27) end
        p = 16 + 4 + 30 * bones + 4 + 26 * places
        if #part >= p + 48 and f32(part, p + 1) == -7.5 and f32(part, p + 9) == 3.5 then
            local b = {}
            for i, v in ipairs({-6.2, 0, 2.2, -2.2, 2.2, -2.2, -6.6, 0, 2.6, -2.6, 2.8, -2.6}) do b[i] = p32(v) end
            part = part:sub(1, p) .. table.concat(b) .. part:sub(p + 49)
        end
        return part
    end
    -- (0.72.7) One of his moves was Sleipnir rearing up, and looked wrong without him. In its place: he gathers power in his sword, as in the
    -- scene. There he lifts his hand and lightning winds round it; here the sword is in that hand, and all of it is on the blade.
    -- two: the scene's file, S: its parts, sound: the file of Zantetsuken, for the sound it begins with
    F.CHARGE = 320                                   -- (how long, in 1/60 s)
    function F.charge(D, two, S, od, was, sound)
        local all = F.afoot(D, nil, od.od6, od.od6.fr, function(f) return f end, 0, was.btl, nil, nil, was.idl)
        local n, last = F.CHARGE / 2 + 1, od.od6.fr - 1
        local function at(f)                         -- up in a second, held while it gathers, and down again
            local function soft(x) x = math.max(0, math.min(1, x)); return x * x * (3 - 2 * x) end
            if f <= 32 then return 46 * soft(f / 32) elseif f <= 112 then return 46 + 40 * (f - 32) / 80 end
            return 86 * (1 - soft((f - 112) / (n - 1 - 112)))
        end
        local out = {}
        for i = 0, D.n - 1 do
            local o, a = {{}, {}, {}, {}, {}, {}, {}, {}, {}, {}}, all[i]
            for f = 0, n - 1 do
                local x = math.min(last, at(f)); local lo = math.min(last - 1, math.floor(x)); local w = x - lo
                local side = a[1][lo + 1] * a[1][lo + 2] + a[2][lo + 1] * a[2][lo + 2] + a[3][lo + 1] * a[3][lo + 2] + a[4][lo + 1] * a[4][lo + 2] < 0 and -1 or 1
                for k = 1, 10 do o[k][f + 1] = a[k][lo + 1] * (1 - w) + a[k][lo + 2] * w * (k < 5 and side or 1) end
                local long = math.sqrt(o[1][f + 1] ^ 2 + o[2][f + 1] ^ 2 + o[3][f + 1] ^ 2 + o[4][f + 1] ^ 2)
                for k = 1, 4 do o[k][f + 1] = o[k][f + 1] / long end
            end
            out[i] = o
        end
        local function two16(v) return string.char(v % 256, math.floor(v / 256)) end
        local long = two16(F.CHARGE)
        -- the scene's own list for it, from the first whirl to the flash
        local min2
        for _, c in ipairs(S) do if c.kind == 7 and c.name == 'min2' then min2 = two:sub(c.from, c.to) end end
        local a = min2 and min2:find('uz01', 1, true)
        local b = min2 and min2:find('odm3', 1, true)
        if not a or not b or b < a then return nil end
        local gather = min2:sub(a - 8, b + 7)
        local SP = parts(sound)
        local noise
        for _, c in ipairs(SP or {}) do if c.kind == 0x3d and c.name == '2173' then noise = sound:sub(c.from, c.to) end end
        local list = '\1\2' .. ('\0'):rep(6)
            .. (noise and '\10\8\0\0\0\0\0\0' .. '2173' .. ('\0'):rep(8) .. '\252\255\111\66' .. ('\0'):rep(8) or '')
            .. '\3\4\0\0\0\0\0\0stnm\0\0\0\0'
            .. '\47\2\0\0\0\0' .. long .. '\46\2\0\0\0\0' .. long .. '\31\3\0\0\0\0' .. long .. '\0\0\0\0' .. '\89\2\0\0\0\0' .. long
            .. '\5\10\0\0' .. two16(44) .. long .. 'wz10\0\0\0\0' .. p32(1) .. p32(1) .. '\10\0\0\0\0\0\1\0\0\0\0\0' .. ('\0'):rep(4)
            .. gather
            .. '\49\2\0\0\1\0\0\0' .. '\50\2\0\0\28\0\0\0' .. '\0\2' .. ('\0'):rep(6)
        list = list .. ('\0'):rep((16 - #list % 16) % 16)
        local size = 80 + #list + 16
        local main = 'main' .. le32(7 + size / 16 * 128) .. ('\0'):rep(24) .. le32(0x40) .. le32(0x50) .. le32(size - 16) .. le32(F.CHARGE) .. ('\0'):rep(16) .. le32(1) .. ('\0'):rep(12) .. list .. '\0\1' .. ('\0'):rep(14)
        local res, done = {}, false
        for _, c in ipairs(S) do
            local part = two:sub(c.from, c.to)
            if c.kind == 0x2b or c.kind == 7 then
                part = not done and F.write_motion('wz10', n, 1, out, D.n) .. (noise or '') .. main or nil
                done = true
            elseif c.kind == 5 then                  -- (what's tied to his hand or his waist: to the blade)
                local w = u32(part, 17)
                local mode, ref = w % 16, math.floor(w / 16) % 64
                if mode == 1 and (ref == 32 or part:sub(1, 4) == 'flas') then part = part:sub(1, 16) .. le32(w + (45 - ref) * 16) .. part:sub(21) end
            end
            if part then res[#res + 1] = part end
        end
        return table.concat(res)
    end
    -- (0.72.9) Gungnir, as in the scene. Its script (Alzadaal) says what it is made of: his motions b300 and b301, the effects so01 and so02 made
    -- for them, and the sounds. He begins with empty hands, light throbs round him, he gathers it in his hand, the lance comes out of it, he winds
    -- it up behind him and hurls it. The lance is the one he has on horseback, in his second hand's slot, which the game can show and hide (163).
    -- What the target gets is what hits Alexander there, and the end of the first of his own moves (its damage number and so on)
    F.SCENE = {fx = 56813, up = 57500, throw = 57501, hit = 56818, sound = 56965}
    F.HEARD = {{15, '2297'}, {125, '5117'}, {205, '3005'}, {255, '2173'}, {460, '2169'}, {460, '5117'}, {655, '2168'}, {658, '2191'}, {658, '2177'}, {672, '2167'}}
    F.THROW = {long = 770, second = 440, hit = 668, home = 720}      -- (1/60 s)
    -- (0.74) and Grimnir, the other great one of that fight: b302 and b303 with so00 to so02 of the next effect file. He gathers darkness in his
    -- palm, his sword comes out of it, he swings it and holds it before him, and a storm gathers there. (The scene waits one second longer
    -- before the storm.) Times count from the start of the move
    F.GREAT = {
        Gungnir = {long = 770, hit = 668, home = 720, scene = F.SCENE, heard = F.HEARD, last = 'odi0',
            motions = {{'up', 'odg0', 0, 400}, {'up', 'odh0', 400, 440}, {'throw', 'odi0', 440, 720}},
            calls = {{1, 'so01'}, {440, 'so02'}, {760, 'klal'}, {760, 'kil1'}}, show = {{70, 3, false}, {70, 4, true}, {724, 4, false}, {724, 3, true}}},
        -- (0.77.5) There Alexander stops him: the storm goes off in his own hands (so02 from 235 on). Here he gets it off: he winds up as he does for
        -- Zantetsuken and cuts (0.77.6), all of it leaves his blade, and it ends as Gungnir ends (that one's so02, timed to the cut) with
        -- Zantetsuken's own lights round him and on the target. swing: the frame of the cut in that motion; ends: where the storm's own list stops
        Grimnir = {long = 834, hit = 691, home = 784, zan = true, cut = 60, scene = {fx = 56820, fx2 = 56813, up = 57502, throw = 57501, hit = 56818, sound = 56965}, last = 'wz80', keep = true, swing = 38, ends = 230, out = {684, 'ghp3', 'ghp0', 'ghp1', 'fls3', 'mar3', 'thd0', 'elc2', 'pou8', 'rng1', 'rng2'},
            motions = {{'up', 'odk0', 0, 130}, {'up', 'odl0', 130, 442}, {'up', 'odm0', 442, 608, true}, {'zan', 'wz70', 608, 724}, {'zan', 'wz80', 724, 784}},
            calls = {{1, 'so00'}, {60, 'so01'}, {450, 'so02'}, {463, 'so02', 'fx2'}, {685, 'klal'}, {684, 'cst0', 'fx3'}, {693, 'tgt0', 'fx3'}, {824, 'klal', 'fx2'}, {824, 'kil1', 'fx2'}}, show = {},
            plays = {{672, 'tub1', 32}, {682, 'kam0', 20}, {756, 'tub1', 20}, {756, 'zan1', 24}},      -- (0.75.2: with the sword. The shadow that trails his swing has its shape)
            heard = {{120, '5168'}, {120, '5117'}, {180, '2173'}, {180, '2062'}, {310, '1048'}, {483, '2169'}, {483, '5117'}, {678, '2168'}, {672, '2174'}, {681, '2191'}, {681, '2177'}, {691, '2175'}, {695, '2167'}, {695, '1005'}, {695, '9098'}}},
        -- How he comes, for yourself: the portal opens in front of him, he leaps out of it on Sleipnir, lands where you stand, turns round and
        -- rears, and Sleipnir goes in the lightning of his hooves. In the scene (Nyzul Isle) the picture cuts between the leap and the landing; both
        -- are at the same height there, so here the leap is made shorter and set before the landing (far: how far off the portal is)
        Arrival = {long = 640, home = 590, alone = true, shrink = true, last = 'oda0', cut = 440, far = 14, near = 0.45,
            scene = {fx = 56758, fx2 = 56759, up = 57381, sound = 56959},
            motions = {{'fx', 'wy00', 0, 70, true}, {'fx', 'wx00', 70, 146}, {'up', 'oda0', 146, 590}},
            calls = {{1, 's000'}, {147, 'main', 'fx2'}}, show = {{1, 3, false}, {1, 4, true}, {602, 4, false}, {602, 3, true}},
            heard = {{1, '1027'}, {1, '6121'}, {62, '5117'}, {68, '7214'}, {78, '5047'}, {120, '3037'}, {148, '5168'}, {256, '9224'}, {256, '2161'}, {321, '2165'}, {396, '2156'}, {408, '2167'}, {466, '5014'}, {173, '1010'}, {183, '1005'}, {210, '1005'}, {243, '1005'}, {578, '4007'}, {588, '1005'}, {578, '4022'}}}}
    local function entries(part)                     -- the lines of one of the game's lists
        local l, at = {}, 81
        while at + 3 <= #part and part:byte(at) ~= 0 and part:byte(at + 1) > 0 do
            local long = part:byte(at + 1) * 4
            l[#l + 1] = part:sub(at, at + long - 1); at = at + long
        end
        return l
    end
    local function list_of(name, l, long)
        local body = table.concat(l) .. '\0\2' .. ('\0'):rep(6)
        body = body .. ('\0'):rep((16 - #body % 16) % 16)
        local size = 80 + #body + 16
        return name .. le32(7 + size / 16 * 128) .. ('\0'):rep(24) .. le32(0x40) .. le32(0x50) .. le32(size - 16) .. le32(long) .. ('\0'):rep(16) .. le32(1) .. ('\0'):rep(12) .. body .. '\0\1' .. ('\0'):rep(14)
    end
    -- (0.75.2) His second and third move are for the lance. He takes Gungnir for them and has his sword again at the end: what's in his hand
    -- gets small, is changed (163: a weapon's slot shown or hidden), and grows. data: a move's file, made for him | nil, why
    function F.handover(data, bones)
        local P, t, list, plan = parts(data), 0, nil, nil
        for _, c in ipairs(P or {}) do
            if c.kind == 7 and (not plan or c.name == 'main') then
                local at, now, l = c.from + 80, 0, {}
                while at + 3 <= c.to and data:byte(at) ~= 0 and data:byte(at + 1) > 0 do
                    if data:byte(at) == 5 then l[#l + 1] = {data:sub(at + 8, at + 10), now, data:byte(at + 6) + data:byte(at + 7) * 256} end
                    if data:byte(at) ~= 1 then now = now + data:byte(at + 4) + data:byte(at + 5) * 256 end
                    at = at + data:byte(at + 1) * 4
                end
                if #l > 0 then plan, list = l, c end
            end
        end
        if not plan or data:byte(list.from + 80) ~= 1 or data:byte(list.from + 81) ~= 2 then return nil, 'its list isn\'t as expected' end
        local first, last = plan[1], plan[#plan]
        local long = last[2] + last[3]
        local on, off = 10, long - 16
        local function big(x)                        -- how big the weapon is at that time
            if x <= on then return 1 - math.max(0, x) / on elseif x < on + 14 then return (x - on) / 14 end
            if x >= off then return math.min(1, (x - off) / 14) elseif x > off - 10 then return (off - x) / 10 end
            return 1
        end
        local out = {}
        for _, c in ipairs(P) do
            local part = data:sub(c.from, c.to)
            local q = c.kind == 0x2b and (c.name:sub(1, 3) == first[1] and first or c.name:sub(1, 3) == last[1] and last) or nil
            if q then
                local u, speed, all = F.tracks(part), f32(part, 23), {}
                for i = 0, bones - 1 do
                    local o = {{}, {}, {}, {}, {}, {}, {}, {}, {}, {}}
                    for f = 0, u.fr - 1 do
                        local x = i == 48 and big(q[2] + f * 2 / speed) or 1
                        for k = 1, 10 do o[k][f + 1] = row(u.bones[i], k, f) * (k > 7 and x or 1) end
                    end
                    all[i] = o
                end
                part = F.write_motion(c.name, u.fr, speed, all, bones)
            elseif c == list then
                local function show(slot, yes, wait) return '\163\4\0\0' .. string.char(wait % 256, math.floor(wait / 256)) .. '\0\0' .. (yes and '\0' or '\1') .. '\0\0\0' .. string.char(slot) .. '\0\0\0' end
                part = list_of('wswp', {'\1\2' .. ('\0'):rep(6), show(3, true, on), show(3, false, 0), show(4, true, off - on), show(4, false, 0), show(3, true, 0)}, long)
                    .. part:sub(1, 4) .. le32(u32(part, 5) + 128) .. part:sub(9, 40) .. le32(u32(part, 41) + 16) .. part:sub(45, 88) .. '\3\4\0\0\0\0\0\0wswp\0\0\0\0' .. part:sub(89)
            end
            out[#out + 1] = part
        end
        return table.concat(out)
    end
    local function shifted(part, far)               -- an effect that stands so much further ahead: in the second part of what it's told, line 1 says where
        local p = u32(part, 0x85) + 1
        while p + 32 <= #part and part:byte(p) ~= 0 do
            local long = part:byte(p + 1) % 32 * 4
            if long == 0 then break end
            if part:byte(p) == 1 then return part:sub(1, p + 19) .. p32(f32(part, p + 20) + far) .. part:sub(p + 24) end
            p = p + long
        end
        return part
    end
    function F.great(name, D, two, S, od, was, blast, zan)
        local T = F.GREAT[name]
        local raw, P = {blast = blast, fx3 = T.zan and zan or nil}, {}
        for k, i in pairs(T.scene) do raw[k] = read(e.file and e.file(i) or '') end
        for _, k in ipairs({'fx', 'fx2', 'fx3', 'up', 'throw', 'hit', 'sound', 'blast'}) do P[k] = raw[k] and parts(raw[k]); if (T.scene[k] or k == 'blast' or k == 'fx3' and T.zan) and not P[k] then error('a file of the scene is missing (' .. k .. ')', 0) end end
        local function two16(v) return string.char(v % 256, math.floor(v / 256)) end
        local function find(k, kind, name) for _, c in ipairs(P[k]) do if c.kind == kind and c.name == name then return raw[k]:sub(c.from, c.to) end end error('the scene has changed (' .. name .. ')', 0) end
        -- names used by two of the files: the later one gets others, in its parts and wherever it calls them
        local used, res, fresh, called = {}, {fx = {}, fx2 = {}, fx3 = {}, hit = {}, blast = {}}, 0, {}
        for _, k in ipairs(T.alone and {'fx', 'fx2'} or T.zan and {'fx', 'fx2', 'hit', 'blast', 'fx3'} or {'fx', 'hit', 'blast'}) do
            local other, own = {}, {}
            called[k] = other
            for _, c in ipairs(P[k]) do own[c.name] = true end
            for name in pairs(own) do
                if used[name] or name == 'main' then
                    local to
                    repeat fresh = fresh + 1; to = ('X%03d'):format(fresh) until not used[to] and not own[to]
                    other[name] = to; used[to] = true
                else used[name] = true end
            end
            for _, c in ipairs(P[k]) do
                if c.kind > 1 and c.kind ~= 0x2b and c.kind ~= 0x3d and not (k == 'blast' and c.kind == 7 and c.name ~= 'tgt0') then
                    local part = raw[k]:sub(c.from, c.to)
                    if c.kind == 5 or c.kind == 7 then
                        for name, to in pairs(other) do part = part:sub(1, 20) .. part:sub(21):gsub((name:gsub('%W', '%%%0')), to) end
                    end
                    part = (other[c.name] or c.name) .. part:sub(5)
                    if c.kind == 7 then              -- (without what only a scene should do: tint the whole picture, or play on until it's told to stop)
                        local l, at = {}, 0
                        for _, x in ipairs(entries(part)) do
                            local op = x:byte(1)
                            local due = at
                            if op ~= 1 then at = at + x:byte(5) + x:byte(6) * 256 end
                            if T.alone and (op == 5 or op == 41 or k == 'fx2' and due > T.cut and op == 2) then x = '\1\2\0\0' .. x:sub(5, 6) .. '\0\0' end      -- (his motions come from the move's own list; nothing at his hooves when they're gone)
                            if k == 'fx3' and c.name == 'tgt0' and op ~= 1 and op ~= 30 and (op ~= 2 or x:sub(9, 12) == (other.vib2 or 'vib2')) then
                                local q, w = #l, x:byte(5) + x:byte(6) * 256
                                while q > 1 and l[q] == '' do q = q - 1 end
                                local p = l[q]
                                if p and w > 0 then l[q] = p:sub(1, 4) .. two16(p:byte(5) + p:byte(6) * 256 + w) .. p:sub(7) end      -- (what comes after it keeps its moment)
                                x = ''
                            end                      -- (only what's seen: the number and so on come from the move itself)
                            if T.ends and k == 'fx' and c.name == 'so02' and due >= T.ends then x = '' end
                            if c.name == 'kil2' and op == 3 then x = '' end        -- (it goes out: without his darkness beginning again)
                            if op == 115 then x = '\3\4\0\0' .. x:sub(5, 6) .. '\0\0' .. x:sub(9, 12) .. '\0\0\0\0' elseif op == 95 or op == 114 or op == 4 then x = '' end
                            l[#l + 1] = x
                        end
                        part = list_of(part:sub(1, 4), l, u32(part, 45))
                    elseif c.kind == 5 then
                        local w = u32(part, 17)
                        if k == 'fx' and T.far and (math.floor(w / 16) % 64 == 0 or math.floor(w / 16) % 64 == 43) then part = shifted(part, T.far) end
                        if T.swing and k == 'fx2' and math.floor(w / 16) % 64 == 33 then part = part:sub(1, 16) .. le32(w + (45 - 33) * 16) .. part:sub(21) end      -- (what was round the lance: round the blade, and what flew with it, flies)
                        if k == 'hit' and w % 16 == 1 then      -- (there it was on Alexander himself: here on the target, as big as that is)
                            w = w + 1 + (8 - math.floor(w / 1048576) % 16) * 1048576 + (8 - math.floor(w / 16777216) % 16) * 16777216
                            part = part:sub(1, 16) .. le32(w) .. part:sub(21)
                        end
                    end
                    table.insert(res[k], part)
                end
            end
            if k == 'hit' then used.struck = other.main end
        end
        -- his motions, and one that brings him back to how he stands
        local his, throw = {}, nil
        if T.near then
            local leap, land = F.tracks(find('fx', 0x2b, 'od80')), F.tracks(find('up', 0x2b, 'oda0'))
            local bones, under = {}, {}
            for i = 0, D.n - 1 do
                local o, a, b = {{}, {}, {}, {}, {}, {}, {}, {}, {}, {}}, leap.bones[i] or {0, 0, 0, 1, 0, 0, 0, 1, 1, 1}, land.bones[i] or (i == 2 or i == 55) and false or {0}
                if not a or not b then error('the scene has changed', 0) end
                local far = (i == 2 or i == 55) and row(b, 7, 0) - row(a, 7, leap.fr - 1) * T.near      -- (he and the horse: they carry the way)
                for f = 0, leap.fr - 1 do for k = 1, 10 do o[k][f + 1] = row(a, k, f) end; if far then o[7][f + 1] = o[7][f + 1] * T.near + far end end
                bones[i] = o; under[i] = {}
                for k = 1, 10 do under[i][k] = {o[k][1], o[k][1]} end
            end
            his[-1], his[0] = F.write_motion('wy00', 2, 1, under, D.n), F.write_motion('wx00', leap.fr, 1, bones, D.n)
        end
        if T.swing then
            -- (the cut and what follows it, from Zantetsuken's own file, on foot as there. The bone on his blade goes, from the cut on, where the
            -- lance went in his throw: what was gathered on the blade flies the same way)
            local g, cut, after = F.tracks(find('throw', 0x2b, 'odi0')), F.tracks(find('fx3', 0x2b, 'wz70')), F.tracks(find('fx3', 0x2b, 'wz80'))
            if g.fr < 135 or not g.bones[48] or not cut.bones[118] or not after.bones[118] then error('the scene has changed', 0) end
            local calm, long = {F.reins(D, was.btl, 0)}, od.od5.fr - 1
            local function round(f) return f % long end
            local a = F.afoot(D, cut, od.od5, cut.fr, round, 0, nil, nil, calm)
            local fly, as = {{}, {}, {}, {}, {}, {}, {}, 1, 1, 1}, {bones = a}
            for f = 0, cut.fr - 1 do
                local x, y, z, w, tx, ty, tz = 0, 0, 0, 1, 0, 0, 0
                if f >= T.swing then
                    local A, B = F.posed(D, g, math.min(g.fr - 1, 110 + f - T.swing))[48], F.posed(D, as, f)[48]
                    x, y, z, w = qmul(-B[1], -B[2], -B[3], B[4], A[1], A[2], A[3], A[4])
                    tx, ty, tz = qrot(-B[1], -B[2], -B[3], B[4], A[5] - B[5], A[6] - B[6], A[7] - B[7])
                    ty, tz = ty - 0.28, tz + 2.9     -- (from where the bone is by itself)
                end
                for k, v in ipairs({x, y, z, w, tx, ty, tz}) do fly[k][f + 1] = v end
            end
            a[D.n] = fly
            his[-2] = F.write_motion('wz70', cut.fr, 1, a, D.n + 1)
            his[-3] = F.write_motion('wz80', after.fr, 1, F.afoot(D, after, od.od5, after.fr, round, 0, nil, nil, calm), D.n)
        end
        for i, q in ipairs(T.motions) do his[i] = q[1] == 'zan' and (q[2] == 'wz70' and his[-2] or his[-3]) or q[2] == 'wy00' and his[-1] or q[2] == 'wx00' and his[0] or find(q[1], 0x2b, q[2]); if q[2] == T.last then throw = his[i] end end
        local last, stand = F.tracks(throw), F.afoot(D, nil, od.od5, 1, function() return 0 end, 0, nil, was.idl)
        if not last.bones[118] then error('the scene has changed', 0) end
        local back, n = {}, 26
        for i = 0, D.n - 1 do
            local o, a, b = {{}, {}, {}, {}, {}, {}, {}, {}, {}, {}}, last.bones[i] or {0, 0, 0, 1, 0, 0, 0, 1, 1, 1}, stand[i]
            local p = {}
            for k = 1, 10 do p[k] = row(a, k, T.cut and math.min(last.fr - 1, math.floor(T.cut / 2)) or last.fr - 1) end
            local side = p[1] * b[1][1] + p[2] * b[2][1] + p[3] * b[3][1] + p[4] * b[4][1] < 0 and -1 or 1
            for f = 0, n - 1 do
                local x = f / (n - 1); local w = x * x * (3 - 2 * x)
                if i == 48 and not T.keep then w = T.shrink and f < 6 and 0 or 1 end
                for k = 1, 10 do o[k][f + 1] = p[k] * (1 - w) + b[k][1] * w * (k < 5 and side or 1) end
                local long = math.sqrt(o[1][f + 1] ^ 2 + o[2][f + 1] ^ 2 + o[3][f + 1] ^ 2 + o[4][f + 1] ^ 2)
                for k = 1, 4 do o[k][f + 1] = o[k][f + 1] / long end
                if i == 48 and not T.keep then for k = 8, 10 do o[k][f + 1] = T.shrink and f < 6 and p[k] * (1 - f / 5) or math.max(0, math.min(1, (f - 9) / 14)) end end
            end
            back[i] = o
        end
        -- the list: everything with its time, then in order
        local all = {}
        local function put(t, x) all[#all + 1] = {t, #all, x} end
        local function play(t, name, long) put(t, '\2\4\0\0\0\0' .. two16(long) .. name .. '\0\0\0\0') end
        local function call(t, name) put(t, '\3\4\0\0\0\0\0\0' .. name .. '\0\0\0\0') end
        local function show(t, slot, yes) put(t, '\163\4\0\0\0\0\0\0' .. (yes and '\0' or '\1') .. '\0\0\0' .. string.char(slot) .. '\0\0\0') end
        local function move(t, name, long, on) put(t, '\5\10\0\0\0\0' .. two16(long) .. name .. '\0\0\0\0' .. p32(1) .. p32(1) .. '\30\0\0\0\0\0' .. (on and '\0' or '\1') .. '\0\0\0\0\0' .. ('\0'):rep(4)) end
        -- (each once: without that 1 it's played for ever, and he went on getting up again and again)
        for _, q in ipairs(T.motions) do move(q[3], q[2], q[4] - q[3], q[5]) end
        move(T.home, 'wz30', T.long - T.home)
        for _, q in ipairs(T.calls) do call(q[1], q[3] and called[q[3]][q[2]] or q[2]) end
        for _, q in ipairs(T.plays or {}) do play(q[1], called.fx3[q[2]] or q[2], q[3]) end
        for _, q in ipairs(T.show) do show(q[1], q[2], q[3]) end
        for i = 2, #(T.out or {}) do put(T.out[1], '\45\4\0\0\0\0\0\0' .. T.out[i] .. '\0\0\0\0') end      -- (the ball has left his hand)
        if not T.alone then play(T.hit - 7, 'bm00', 14) end
        for _, h in ipairs(T.heard) do put(h[1], '\10\8\0\0\0\0\0\0' .. h[2] .. ('\0'):rep(8) .. '\252\255\111\66' .. ('\0'):rep(8)) end
        if not T.alone then call(T.hit, used.struck) end
        local t, on = T.hit, T.alone or false
        for _, x in ipairs(T.alone and {} or entries(find('blast', 7, 'main'))) do      -- (the end of his first move: from its last sound on)
            on = on or x:byte(1) == 83
            if on then
                put(t, x:sub(1, 4) .. '\0\0' .. x:sub(7))
                t = t + x:byte(5) + x:byte(6) * 256
            end
        end
        if not on then error('the first move has changed', 0) end
        table.sort(all, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
        local long = two16(T.long)
        local l = {'\1\2' .. ('\0'):rep(6), '\3\4\0\0\0\0\0\0stnm\0\0\0\0', '\47\2\0\0\0\0' .. long, '\46\2\0\0\0\0' .. long, '\31\3\0\0\0\0' .. long .. '\0\0\0\0', '\89\2\0\0\0\0' .. long}
        for i, x in ipairs(all) do l[#l + 1] = x[3]:sub(1, 4) .. two16((all[i + 1] or x)[1] - x[1]) .. x[3]:sub(7) end
        -- the sounds. (0.72.10) Not the scene's hum (4049): on him it kept every other sound from being heard until it stopped
        local noise, had = {}, {}
        for _, h in ipairs(T.heard) do if not had[h[2]] then had[h[2]] = true; local ok, s = pcall(find, 'sound', 0x3d, h[2]); noise[#noise + 1] = ok and s or find(T.zan and 'fx3' or 'sound', 0x3d, h[2]) end end
        for _, name in ipairs(T.alone and {} or {'2158', '2159', '2160'}) do for _, c in ipairs(P.blast) do if c.kind == 0x3d and c.name == name then noise[#noise + 1] = blast:sub(c.from, c.to) end end end
        for i, part in ipairs(res.blast) do         -- (the beam leaves the hand that throws)
            if part:sub(1, 4) == 'bm00' then local w = u32(part, 17); if math.floor(w / 16) % 64 == 28 then res.blast[i] = part:sub(1, 16) .. le32(w + 4 * 16) .. part:sub(21) end end
        end
        return 'odn_' .. raw.fx:sub(5, P.fx[1].to) .. table.concat(his) .. F.write_motion('wz30', n, 1, back, D.n) .. table.concat(noise)
            .. table.concat(res.fx) .. table.concat(res.fx2) .. table.concat(res.fx3) .. table.concat(res.hit) .. table.concat(res.blast) .. list_of('main', l, T.long) .. raw.fx:sub(P.fx[#P.fx].from, P.fx[#P.fx].to)
    end
    -- (0.77.9) His swings took over 3 seconds each, a boss's pace: your hits come about every 2, so most found him still in the one before. All of
    -- a swing goes faster by this much: motion, sound, blow. The next one may begin a second after it began (LOCK, in 1/60 s)
    F.SWING_FAST, F.SWING_LOCK = 2, 62
    -- (0.77.16) A motion of a swing with every other moment left out, so it's over in half the time at the speed it has. Told to run at double
    -- speed the game showed no swing at all: none of its own attacks goes faster than 1
    function F.halve(part)
        local d = part:sub(17)
        local function u16(i) return d:byte(i) + d:byte(i + 1) * 256 end
        local el, fr = u16(3), u16(5)
        if fr < 3 then return part end
        local new, rows, data, base, at = math.floor((fr - 1) / 2) + 1, {}, {}, 21 * el, 0
        for i = 0, el - 1 do
            local o = 11 + i * 84
            local row = {}
            for k = 0, 20 do row[k] = d:sub(o + k * 4, o + k * 4 + 3) end
            if u32(d, o + 4) < 0x80000000 then       -- (a bone this motion moves)
                for _, k in ipairs({1, 2, 3, 4, 9, 10, 11, 15, 16, 17}) do
                    local ix = u32(row[k], 1)
                    if ix > 0 and ix < 0x80000000 and 10 + (ix + fr) * 4 <= #d then
                        row[k] = le32(base + at); at = at + new
                        for f = 0, new - 1 do local q = 11 + (ix + f * 2) * 4; data[#data + 1] = d:sub(q, q + 3) end
                    end
                end
            end
            rows[#rows + 1] = table.concat(row, '', 0, 20)
        end
        local body = d:sub(1, 4) .. string.char(new % 256, math.floor(new / 256)) .. d:sub(7, 10) .. table.concat(rows) .. table.concat(data)
        body = body .. ('\0'):rep((16 - #body % 16) % 16)
        return part:sub(1, 4) .. le32(0x2b + (#body + 16) / 16 * 128 + math.floor(u32(part, 5) / 67108864) * 67108864) .. part:sub(9, 16) .. body
    end
    function F.quicker(part)
        local function n16(at) return part:byte(at) + part:byte(at + 1) * 256 end
        local function put(at, v) v = math.floor(v + 0.5); part = part:sub(1, at - 1) .. string.char(v % 256, math.floor(v / 256)) .. part:sub(at + 2) end
        local by, at = F.SWING_FAST, 81
        put(45, n16(45) / by)                        -- (how long all of it is)
        while at + 7 <= #part and part:byte(at) ~= 0 and part:byte(at + 1) % 32 > 0 do
            local op = part:byte(at)
            put(at + 4, n16(at + 4) / by)
            local long = n16(at + 6) / by
            put(at + 6, (op == 47 or op == 89) and math.min(long, F.SWING_LOCK) or long)
            if op == 5 then put(at + 24, n16(at + 24) / by); put(at + 28, n16(at + 28) / by) end      -- (from the motion before, and into the next)
            at = at + part:byte(at + 1) % 32 * 4
        end
        return part
    end
    function F.build_floats(n)                       -- true | nil, why
        local q = F.FLOATS[n]
        local p, po = F.path(n), F.path(q.of)
        local scene = e.file and e.file(q.scene)
        if p == '' or po == '' or not scene then return nil, 'the file wasn\'t found' end
        local mine, two = read(source(po)), read(scene)
        local D = F.bones(source(po))
        local P, S = mine and parts(mine), two and parts(two)
        if not D or not P or not S or D.n ~= 119 then return nil, 'the file couldn\'t be read' end
        local od, was, sword, lance = {}, {}, nil, nil
        for _, c in ipairs(S) do if c.kind == 0x2b then od[c.name:sub(1, 3)] = F.tracks(two:sub(c.from, c.to)) end end
        for _, c in ipairs(P) do
            if c.kind == 0x2b then was[c.name:sub(1, 3)] = F.tracks(mine:sub(c.from, c.to))
            elseif c.kind == 0x2a and c.name == 'wep4' then sword = mine:sub(c.from, c.to)
            elseif c.kind == 0x2a and c.name == 'wep3' then lance = mine:sub(c.from, c.to) end
        end
        for k = 0, 7 do if not od['od' .. k] or not od['od' .. k].bones[118] then return nil, 'the scene isn\'t the one it was' end end
        if not sword or not was.btl or not was.btl.bones[118] then return nil, 'Odin\'s file isn\'t what it was' end
        local grip = was.btl
        local calm = {F.reins(D, was.btl, 0)}
        local function round(l) local long = l.fr - 1; return function(f) return f % long end end
        local out, voice = {}, F.voices()
        for _, c in ipairs(P) do
            local part = mine:sub(c.from, c.to)
            local k3 = c.name:sub(1, 3)
            local blow = c.kind == 0x2b and F.STRIKES[tonumber(k3:match('^at(%d)$') or -1)] or nil
            if c.kind == 0x2a and c.name == 'wep3' then part = 'wep3' .. sword:sub(5)
            elseif c.kind == 0x2a and c.name == 'wep4' and lance then part = 'wep4' .. lance:sub(5)      -- (Gungnir, out of sight until he makes it: see F.gungnir)
            elseif c.kind == 0x29 then part = F.lookable(part)
            elseif c.kind == 7 and c.name == 'atk0' then      -- (0.77.8) Odin's normal attack is the kind huge bosses have (Fafnir, Bahamut): the game picks a swing by where
                -- the enemy stands, and on a player it never came to one. Everybody else's plays the swing the message names: so does his now
                local a = part:find('\93\2\0\0\1\0\0\0', 81, true)
                if a then part = part:sub(1, a - 1) .. '\36' .. part:sub(a + 1) end
            elseif c.kind == 7 and c.name:match('^ati%d') then part = F.quicker(part)
            elseif c.kind == 0x3d and F.VOICE.names[c.name] then part = voice[c.name]      -- (none there: he says nothing)
            elseif c.kind == 0x3d and c.name:match('^0%wz1$') then part = nil      -- (hooves, on ten kinds of ground)
            elseif c.kind == 0x45 then part = part:sub(1, 16) .. '\3' .. part:sub(18)      -- (it flies: no steps, and its way of moving isn't fitted to the ground)
            elseif c.kind == 0x2b then
                local u = blow and was[blow.from] or was[k3]
                local speed = f32(part, 23)
                if k3 == 'ded' or k3 == 'cor' then   -- he folds up, the way the scene begins, backwards
                    local l, long = od.od0, k3 == 'ded' and 36 or 2
                    part = F.write_motion(c.name, long, 0.5, F.afoot(D, nil, l, long, k3 == 'ded' and function(f) return 35 - f end or function() return 0 end, 0, grip), D.n)
                else
                    local still = k3 == 'idl' or k3 == '1dl' or k3 == 'run' or k3 == 'wlk'
                    local l = still and od.od1 or od.od5
                    local free = still or k3 == 'btl' or k3 == 'ato'      -- (nothing but floating: the scene's body, and the sword arm)
                    local lean = k3 == 'run' and 0.4 or k3 == 'wlk' and 0.2 or 0
                    local long = u.fr
                    local sway
                    if blow then sway = F.strike(blow, long) end
                    if k3 == 'run' or k3 == 'wlk' then u, long, speed, sway = was.idl, 41, k3 == 'run' and 0.7 or 0.5, F.drift(40, k3 == 'run' and 1 or 0.7) end
                    part = F.write_motion(c.name, long, speed, F.afoot(D, not free and u or nil, l, long, round(l), lean, nil, free and was.idl or nil, not free and calm or nil, nil, sway), D.n)
                    if k3:match('^at%d') then part = F.halve(part) end
                end
            end
            if c.kind == 0x2b and k3 == 'idl' then   -- (and how he comes: the scene's beginning)
                part = part .. F.write_motion('od00', od.od0.fr, 0.5, F.afoot(D, nil, od.od0, od.od0.fr, function(f) return f end, 0, grip), D.n)
            end
            if part then out[#out + 1] = part end
        end
        local function save(rel, data)
            local dir = F.root()
            local function back(d) return (d:gsub('/', '\\')) end
            pcall(windower.create_dir, back(dir))
            for part in rel:match('^(.*)/[^/]+$'):gmatch('[^/]+') do dir = dir .. '/' .. part; pcall(windower.create_dir, back(dir)) end
            local f = io.open(F.root() .. rel, 'wb')
            if not f then os.execute('mkdir "' .. back(dir) .. '"'); f = io.open(F.root() .. rel, 'wb') end
            if not f then return false end
            f:write(data); f:close()
            return true
        end
        if not save(p, table.concat(out)) then return nil, 'the new file couldn\'t be written' end
        for _, mv in ipairs(e.float_moves and e.float_moves(q.moves) or {}) do
            local src = read(mv.src)
            local M = src and parts(src)
            local made
            if mv.charge then
                local ok, r = pcall(F.charge, D, two, S, od, was, read(mv.charge) or '')
                made = ok and r or nil
                if not made then F.float_why = tostring(r) end
            elseif mv.great then
                local ok, r = pcall(F.great, mv.great, D, two, S, od, was, src or '', mv.zan and read(mv.zan))
                made = ok and r or nil
                if not made then F.float_why = tostring(r) end
                M = {}
            end
            local o2 = {}
            if made then o2[1] = made; M = {} end
            for _, c in ipairs(M or {}) do
                local part = src:sub(c.from, c.to)
                if c.kind == 0x2b then
                    local u = F.tracks(part)
                    if u.bones[118] then part = F.write_motion(c.name, u.fr, f32(part, 23), F.afoot(D, u, od.od5, u.fr, round(od.od5), 0, nil, nil, calm), D.n) end
                elseif c.kind == 7 then              -- (0.72.9) Zantetsuken changes the lance for the sword and back again. He has the sword all along: it stays, and the lance out of sight
                    local at = 81
                    while at + 3 <= #part and part:byte(at) ~= 0 and part:byte(at + 1) > 0 do
                        if part:byte(at) == 163 then part = part:sub(1, at + 7) .. (part:byte(at + 12) == 4 and '\1' or '\0') .. part:sub(at + 9) end
                        at = at + part:byte(at + 1) * 4
                    end
                end
                o2[#o2 + 1] = part
            end
            local all = table.concat(o2)
            if mv.lance and #o2 > 0 then
                local ok, r, why = pcall(F.handover, all, D.n)
                if ok and r then all = r else F.float_why = tostring(ok and why or r) end
            end
            if #o2 > 0 then save(mv.rel, all) end
        end
        F.built[n], F.files[n], F.moves[n], F.way[n], F.twin[n] = n, p, {}, nil, nil
        if F.can then F.can[n] = nil end
        local f = io.open(F.root() .. '/built90.txt', 'a')
        if f then f:write(n, '|', n, '|', p, '|', ((e.name(n) or ''):gsub('|', '')), '|||\n'); f:close() end
        local m = e.dll()
        if m and m.forget then m.forget() end
        return true
    end
    ---------------------------------------------------------------- a monster in a costume (0.76)
    -- The game's own monster with something put on it, as a monster of its own in the file of a model only ever seen in a scene (as F.SPARE).
    -- costumes/<name>.bin holds what is new (made for DressUpPlus: a texture and a mesh in the game's own form, each corner told which bone
    -- it goes with), and which corners of the monster's own mesh are folded away under it. The rest is read from the game, or from an HD
    -- pack: motions, attacks, sounds and special moves stay the monster's own. Data only: numbers and pictures, nothing in it is run.
    -- of: the monster, parts: the file, ver: goes up when the parts change, so it's made anew
    -- wears: a piece of gear from the game, read from its own file: which one, the bone it sits on here, and how it's turned, sized and
    -- moved for that (3 rows: 3 numbers of turn and size, 1 of place, from the wearer's bone to this one)
    -- casts: how somebody else casts (0.77), his motions made again for this body's bones: a Poroggo stirs with his staff, leaps and sings.
    -- turn: this body's bone = {his, how much of it}. Bones that aren't named keep standing as they do.
    -- arms: shoulder, elbow, hand; his shoulder's chest and hand; how much of the way it goes (forward, up, sideways), and how much further
    -- out it's held. more: a motion made bigger (0.77.1: the stirring): how much more the body sways, what's held turns, the hands go; hold: where
    -- it's held besides, from which moment on, and how far it tips forward (0.77.2: he points it when the spell goes off); free: the same for the other hand. ball: the body the hands stay outside of (its middle, how wide, and how far off for each arm)
    F.AS_POROGGO = {file = '/ROM4/12/109.DAT', bones = {80, 98}, on = 2530, names = {ma0 = 0, ma1 = 0, ma2 = 10}, lists = {cast = true, shot = true, cate = true},
        turn = {[2] = {36, .40}, [3] = {36, .45}, [4] = {36, .50}, [5] = {36, .55}, [6] = {39, .68}, [29] = {97, 1},
            [62] = {6, .3}, [63] = {7, .3}, [64] = {11, .2}, [66] = {20, .3}, [67] = {21, .3}, [68] = {25, .2}},
        arms = {{27, 28, 29, 36, 80, {.51, .595, .187}, {.03, .01, .02}, 1.12, own = true}, {21, 22, 23, 36, 58, {.45, .525, .45}, {.02, 0, 0}, 1.03}},
        chest = 4, ball = {{0, -.42, 0}, {.275, .30, .29}}, more = {ma0 = {sway = 1.6, held = 1.2, reach = {2.6, 2.2, 6}, hold = {{0, .08, .09, .02, 0}}},
            ma1 = {sway = 1, held = 1, reach = {1, 1, 1}, hold = {{0, .08, .09, .02, 0}, {8, 0, 0, 0, 0}, {13, 0, 0, 0, 0}, {18, .22, .02, .0, .45}}, free = {{0, 0, 0, 0}, {13, 0, 0, 0}, {19, -.12, 0, -.06}}},
            ma2 = {sway = 1, held = 1, reach = {1, 1, 1}, hold = {{0, .22, .02, .0, .45}}, free = {{0, -.12, 0, -.06}}}},
        root = {2, 1, .62}, feet = {{65, 69}, {15, 18, 29, 32}, 1.5}}
    F.DRESSED = {[1413] = {of = 2530, parts = 'santa_leafkin.bin', ver = 10, swing = true, wears = {file = '/ROM/149/112.DAT', bone = 6, by = {1.114927, 0.265533, -0.150986, -0.150009, -0.064331, 0.762713, 0.866313, 0.059067, 0.298606, -0.827121, 0.750381, -0.054688}}, casts = F.AS_POROGGO},
        -- (0.81: her lights shine. The glow is the one a monster of the game has in its eyes, the sparkle the Jeunoan Tree's: both from your own game)
        [1415] = {of = 2615, parts = 'rosulatia_christmas.bin', ver = 5, swing = true, name = 1.75, glow = {{'/ROM/250/71.DAT', {[0x1f] = 'gl01', [0x20] = 'gl01'}}, {'/ROM/75/31.DAT', {[0x20] = 'hos3', [0x21] = 'hos3'}}}},      -- (a Tarutaru's Dream Hat)
        -- (0.83: Cait Sith in the same hat, between her ears. Nothing new is worn besides: her little crown is folded away under it)
        [1416] = {of = 28, parts = 'cait_sith_christmas.bin', ver = 4, swing = true, release = 2.4, wears = {file = '/ROM/149/112.DAT', bone = 30, by = {0.400537, 0.113421, 0.055733, 0.128583, -0.047138, -0.037771, 0.415634, 0.025117, 0.117254, -0.402628, -0.023291, -0.015842}}}}
    function F.wear_piece(gear, q, hang)                   -- a piece of gear's file -> its texture and its mesh for this bone | nil, why
        local tex, mesh, why = nil, nil, 'the piece it wears isn\'t what it was'
        for _, c in ipairs(gear and parts(gear) or {}) do
            if c.kind == 0x20 then tex = (tex or '') .. gear:sub(c.from, c.to) elseif c.kind == 0x2a then if mesh then return nil, why end mesh = gear:sub(c.from, c.to) end
        end
        if not tex or not mesh or #mesh < 80 then return nil, why end
        local d = mesh:sub(17)
        local function u16(i) return d:byte(i) + d:byte(i + 1) * 256 end
        local s1, c1, s2, s4 = u32(d, 13) * 2, u16(17), u32(d, 19) * 2, u32(d, 31) * 2
        -- (hangs on one bone of the wearer, each corner on that alone, and isn't drawn a second time mirrored)
        if u16(5) ~= 0 or math.floor(u16(3) / 128) % 2 ~= 1 or c1 ~= 1 or s2 + 4 > #d or u16(s2 + 3) ~= 0 then return nil, why end
        local n, b = u16(s2 + 1), q.by
        if n == 0 or s4 + n * 24 > #d then return nil, why end
        local size = math.sqrt(b[1] ^ 2 + b[5] ^ 2 + b[9] ^ 2)
        local o = {d:sub(1, 2), '\128\0', d:sub(5, s1), string.char(q.bone, 0), d:sub(s1 + 3, s4)}
        for i = 0, n - 1 do
            local p = s4 + i * 24 + 1
            local x, y, z, nx, ny, nz = f32(d, p), f32(d, p + 4), f32(d, p + 8), f32(d, p + 12), f32(d, p + 16), f32(d, p + 20)
            local m = hang and hang.move and hang.move[i]      -- (0.83: made longer, bent: how far this corner goes from there, and its normal)
            for r = 0, 8, 4 do o[#o + 1] = p32(b[r + 1] * x + b[r + 2] * y + b[r + 3] * z + b[r + 4] + (m and m[r / 4 + 1] or 0)) end
            for r = 0, 8, 4 do o[#o + 1] = p32((b[r + 1] * nx + b[r + 2] * ny + b[r + 3] * nz) / size + (m and m[r / 4 + 4] or 0)) end
        end
        o[#o + 1] = d:sub(s4 + n * 24 + 1)
        local new = table.concat(o)
        if #new ~= #d then return nil, why end
        if hang then                                 -- (0.81: part of it swings: each corner between two bones. The numbers of the bones: hang.at)
            if #hang ~= n then return nil, why end
            local s3, c3, s5, c5 = u32(d, 25) * 2, u16(29), u32(d, 31) * 2, u16(35)
            if c3 ~= n * 2 or s5 ~= s4 or c5 ~= n * 12 or s3 ~= s2 + 4 or s4 ~= s3 + n * 4 then return nil, why end
            local first = 0
            while first < n and hang[first + 1][3] >= 255 do first = first + 1 end
            if first < 1 then return nil, why end
            local ones, refs, rest = {}, {}, {}
            local function word(x) return string.char(x % 256, math.floor(x / 256) % 256) end
            local at = {[0] = q.bone, hang.at, hang.at + 1}
            for i = 0, n - 1 do
                local h, p = hang[i + 1], s4 + i * 24 + 1
                if not at[h[1]] or not at[h[2]] then return nil, why end
                local v = {}
                for k = 1, 6 do v[k] = f32(new, p + 4 * (k - 1)) end
                local function on(b) if b == 0 then return v end local z = hang.bones[b](v); return z end
                if i < first then
                    local z = on(h[1])
                    refs[#refs + 1] = word(at[h[1]]) .. '\0\0'
                    for k = 1, 6 do ones[#ones + 1] = p32(z[k]) end
                else
                    local w = h[3] / 255
                    local x, y, u = on(h[1]), on(h[2]), 1 - w
                    refs[#refs + 1] = word(at[h[1]]) .. word(at[h[2]])
                    for k = 1, 3 do rest[#rest + 1] = p32(x[k] * w); rest[#rest + 1] = p32(y[k] * u) end
                    rest[#rest + 1] = p32(w); rest[#rest + 1] = p32(u)
                    for k = 4, 6 do rest[#rest + 1] = p32(x[k] * w); rest[#rest + 1] = p32(y[k] * u) end
                end
            end
            local data = table.concat(ones) .. table.concat(rest)
            -- (bones by their own numbers: no flag 0x80. The list of the mesh's bones has to name them all even so, or the game leaves
            -- those that aren't in it where they were when it was put on: 0.81.4)
            local list = word(q.bone) .. word(hang.at) .. word(hang.at + 1)
            local function p4(x) return word(x % 65536) .. word(math.floor(x / 65536)) end
            local t2 = s1 + #list; local t3 = t2 + 4; local t4 = t3 + n * 4; local t5 = t4 + #data
            new = new:sub(1, 2) .. '\0\0' .. new:sub(5, 16) .. word(#list / 2) .. p4(t2 / 2) .. word(2) .. p4(t3 / 2) .. word(n * 2) .. p4(t4 / 2) .. word(#data / 2) .. p4(t5 / 2) .. new:sub(41, 46) .. p4(t5 / 2)
                .. new:sub(51, s1) .. list .. word(first) .. word(n - first) .. table.concat(refs) .. data
            new = new .. ('\0'):rep((16 - #new % 16) % 16)
            local long = (16 + #new) * 8 + 0x2a
            return tex, 'worn' .. p4(long) .. mesh:sub(9, 16) .. new
        end
        return tex, 'worn' .. mesh:sub(5, 16) .. new
    end
    function F.dress_db() if F.db then for n, q in pairs(F.DRESSED) do F.db[n] = F.db[q.of] end end end      -- (it can what the monster can)
    function F.dress(mine, add, tex2, mesh2)         -- the monster's file, the parts, a piece of gear's -> the new file | nil, why
        if #add < 28 or add:sub(1, 8) ~= 'DUPPART1' then return nil, 'its costume couldn\'t be read' end
        local tl, ml = u32(add, 9), u32(add, 13)
        local at = 17 + tl + ml
        if at + 11 > #add then return nil, 'its costume couldn\'t be read' end
        local tex, mesh, name, long, count = add:sub(17, 16 + tl), add:sub(17 + tl, 16 + tl + ml), add:sub(at, at + 3), u32(add, at + 4), u32(add, at + 8)
        local folds = {}
        at = at + 12
        for i = 1, count do                          -- where in the mesh, what's there now, what goes there
            if at + 9 > #add then return nil, 'its costume couldn\'t be read' end
            local n = add:byte(at + 4) + add:byte(at + 5) * 256
            folds[i] = {u32(add, at), add:sub(at + 6, at + 9), add:sub(at + 10, at + 9 + n)}
            at = at + 10 + n
        end
        local P, last_mesh, last_tex = parts(mine), nil, nil
        if not P then return nil, 'the monster\'s file couldn\'t be read' end
        for i, c in ipairs(P) do if c.kind == 0x2a then last_mesh = i elseif c.kind == 0x20 then last_tex = i end end
        local out, done = {}, false
        for i, c in ipairs(P) do
            local part = mine:sub(c.from, c.to)
            if c.kind == 0x2a and part:sub(1, 4) == name and not done then
                if #part ~= long then return nil, 'the monster isn\'t what it was (a game update?)' end
                local o, from = {}, 1
                for _, q in ipairs(folds) do
                    if part:sub(17 + q[1], 20 + q[1]) ~= q[2] then return nil, 'the monster isn\'t what it was (a game update?)' end
                    o[#o + 1] = part:sub(from, 16 + q[1]); o[#o + 1] = q[3]; from = 17 + q[1] + #q[3]
                end
                o[#o + 1] = part:sub(from)
                part, done = table.concat(o), true
            end
            out[#out + 1] = part
            if i == last_tex then out[#out + 1] = tex; out[#out + 1] = tex2 end
            if i == last_mesh then out[#out + 1] = mesh; out[#out + 1] = mesh2 end
        end
        if not done or not last_tex then return nil, 'the monster isn\'t what it was (a game update?)' end
        local new = table.concat(out)
        local Q = parts(new)                         -- (read back: every part there was, and the new ones, or it isn't used)
        if not Q or #Q < #P + (tl > 0 and 1 or 0) + (ml > 0 and 1 or 0) + (mesh2 and 2 or 0) or #new ~= #mine + tl + ml + #(tex2 or '') + #(mesh2 or '') then return nil, 'the new file didn\'t come out right' end
        return new
    end
    local function conj(q) return {-q[1], -q[2], -q[3], q[4]} end
    local function mul(a, b) local x, y, z, w = qmul(a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4]); return {x, y, z, w} end
    local function unit(q) local l = math.sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2 + q[4] ^ 2); if l < 1e-9 then return {0, 0, 0, 1} end return {q[1] / l, q[2] / l, q[3] / l, q[4] / l} end
    local function turned(q, v) local x, y, z = qrot(q[1], q[2], q[3], q[4], v[1], v[2], v[3]); return {x, y, z} end
    local function minus(a, b) return {a[1] - b[1], a[2] - b[2], a[3] - b[3]} end
    local function plus(a, b, k) k = k or 1; return {a[1] + b[1] * k, a[2] + b[2] * k, a[3] + b[3] * k} end
    local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
    local function size(a) return math.sqrt(dot(a, a)) end
    local function at_of(w) return {w[5], w[6], w[7]} end
    local function some(q, k)                        -- a turn, only so far
        q = unit(q); if q[4] < 0 then q = {-q[1], -q[2], -q[3], -q[4]} end
        local s = math.sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2)
        if s < 1e-8 then return {0, 0, 0, 1} end
        local a = math.acos(math.min(1, q[4])) * k
        return {q[1] / s * math.sin(a), q[2] / s * math.sin(a), q[3] / s * math.sin(a), math.cos(a)}
    end
    local function toward(p, q, base)                -- base, turned the shortest way that brings direction p to q
        p, q = plus({0, 0, 0}, p, 1 / math.max(size(p), 1e-9)), plus({0, 0, 0}, q, 1 / math.max(size(q), 1e-9))
        return unit(mul(unit({p[2] * q[3] - p[3] * q[2], p[3] * q[1] - p[1] * q[3], p[1] * q[2] - p[2] * q[1], 1 + dot(p, q)}), base))
    end
    -- One motion of another body (P, his: standing and this one), for this one's bones (L, mine: standing). Each named bone turns away from how
    -- it stands as his does; the hands reach for where his are, as seen from the chest, but stay outside this one's round body and never
    -- further than its own arms reach; the feet are as high over the ground as his. from: which moment of standing it begins with
    local function moment(l, f)                      -- what a list of {moment, numbers ...} says at one moment, softly from one to the next
        local a, b = l[1], l[1]
        for _, e in ipairs(l) do if e[1] <= f then a, b = e, e elseif b == a then b = e end end
        local t, r = b[1] > a[1] and (f - a[1]) / (b[1] - a[1]) or 0, {}
        t = t * t * (3 - 2 * t)
        for k = 2, #a do r[k - 1] = a[k] + (b[k] - a[k]) * t end
        return r
    end
    function F.borrow(L, mine, P, stand, g, q, from, more)
        more = more or {sway = 1, held = 1, reach = {1, 1, 1}, hold = {{0, 0, 0, 0, 0}}}
        local L0, P0, long = F.posed(L, mine, 0), F.posed(P, stand, 0), math.max(mine.fr - 1, 1)
        local out = {}
        for i = 0, L.n - 1 do out[i] = {{}, {}, {}, {}, {}, {}, {}, 1, 1, 1} end
        local function low(W, l) local y = -9; for _, b in ipairs(l) do y = math.max(y, W[b][6]) end return y end
        local C0, PC0 = L0[q.chest], nil
        local mid, wide = q.ball[1], q.ball[2]
        local function went(r, Q)                    -- how far his hand is from where it is when he stands, as seen from the chest
            local PC, pc0 = Q[r[4]], P0[r[4]]
            return turned(pc0, minus(turned(conj(PC), minus(at_of(Q[r[5]]), at_of(PC))), turned(conj(pc0), minus(at_of(P0[r[5]]), at_of(pc0)))))
        end
        local mean = {}                              -- (bigger around the middle of what the hand does, not away from standing)
        for _, r in ipairs(q.arms) do
            mean[r] = {0, 0, 0}
            for f = 0, g.fr - 1 do mean[r] = plus(mean[r], went(r, F.posed(P, g, f)), 1 / g.fr) end
        end
        for f = 0, g.fr - 1 do
            local Q, W, own, move = F.posed(P, g, f), {}, {}, {}
            for i = 0, L.n - 1 do
                local b, rows = L[i], mine.bones[i]
                local rest, t = unit({b[2], b[3], b[4], b[5]}), {b[6], b[7], b[8]}
                local a, m = rest, {0, 0, 0}
                if rows then
                    local k = (f + from) % long
                    a = unit(mul({row(rows, 1, k), row(rows, 2, k), row(rows, 3, k), row(rows, 4, k)}, rest))
                    m = {row(rows, 5, k), row(rows, 6, k), row(rows, 7, k)}
                end
                local up = i > 0 and W[b[1]] or {0, 0, 0, 1, 0, 0, 0}
                local s = q.turn[i]
                if s then a = unit(mul(conj(up), mul(some(mul(Q[s[1]], conj(P0[s[1]])), s[2] * (s[2] == 1 and more.held or more.sway)), L0[i]))) end
                if i == q.root[1] then m = plus(m, turned(conj(up), minus(at_of(Q[q.root[2]]), at_of(P0[q.root[2]]))), q.root[3]) end
                own[i], move[i] = a, m
                local w, p = mul(up, a), turned(up, plus(t, m))
                W[i] = {w[1], w[2], w[3], w[4], up[5] + p[1], up[6] + p[2], up[7] + p[3]}
            end
            for _, r in ipairs(q.arms) do
                local s, e2, h = r[1], r[2], r[3]
                local C = W[q.chest]
                local d, at = went(r, Q), r.own and moment(more.hold, f) or more.free and moment(more.free, f)
                local to = minus(at_of(L0[h]), at_of(C0))
                for k = 1, 3 do to[k] = to[k] + (mean[r][k] + (d[k] - mean[r][k]) * more.reach[k]) * r[6][k] + r[7][k] + (at and at[k] or 0) end
                local x = {}
                for k = 1, 3 do x[k] = (to[k] + C0[4 + k] - mid[k]) / wide[k] end
                local far = size(x)
                if far < r[8] then for k = 1, 3 do to[k] = x[k] / far * r[8] * wide[k] + mid[k] - C0[4 + k] end end
                local qc = mul(C, conj(C0))
                local goal, sh = plus(at_of(C), turned(qc, to)), at_of(W[s])
                local up1, up2 = minus(at_of(L0[e2]), at_of(L0[s])), minus(at_of(L0[h]), at_of(L0[e2]))
                local l1, l2, v = size(up1), size(up2), minus(goal, sh)
                local dist = size(v)
                local u = plus({0, 0, 0}, v, 1 / math.max(dist, 1e-9))
                local dd = math.min(math.max(dist, math.abs(l1 - l2) + 0.02), (l1 + l2) * 0.985)
                local pole = turned(qc, minus(at_of(L0[e2]), plus({0, 0, 0}, plus(at_of(L0[s]), at_of(L0[h])), 0.5)))
                pole = plus(pole, u, -dot(pole, u)); pole = plus({0, 0, 0}, pole, 1 / (size(pole) + 1e-9))
                local along = (l1 * l1 - l2 * l2 + dd * dd) / (2 * dd)
                local elbow = plus(plus(sh, u, along), pole, math.sqrt(math.max(0, l1 * l1 - along * along)))
                local wa = toward(turned(qc, up1), minus(elbow, sh), mul(qc, L0[s]))
                local wb = toward(turned(qc, up2), minus(plus(sh, u, dd), elbow), mul(qc, L0[e2]))
                local wh = r.own and mul(mul(qc, mul({0, 0, math.sin(at[4] / 2), math.cos(at[4] / 2)}, conj(qc))), W[h]) or mul(wb, mul(conj(L0[e2]), L0[h]))
                own[s], own[e2], own[h] = unit(mul(conj(W[L[s][1]]), wa)), unit(mul(conj(wa), wb)), unit(mul(conj(wb), wh))
            end
            local lift = low(L0, q.feet[1]) + (low(Q, q.feet[2]) - low(P0, q.feet[2])) * q.feet[3] - low(W, q.feet[1])
            local root = q.root[1]
            move[root] = plus(move[root], turned(conj(W[L[root][1]]), {0, lift, 0}))
            for i = 0, L.n - 1 do
                local b, o = L[i], out[i]
                local m = mul(own[i], conj(unit({b[2], b[3], b[4], b[5]})))
                if f > 0 and m[1] * o[1][f] + m[2] * o[2][f] + m[3] * o[3][f] + m[4] * o[4][f] < 0 then m = {-m[1], -m[2], -m[3], -m[4]} end      -- (never the long way round between two moments)
                for k = 1, 4 do o[k][f + 1] = m[k] end
                for k = 1, 3 do o[4 + k][f + 1] = move[i][k] end
            end
        end
        return out
    end
    function F.cast_like(mine, q)                    -- the monster's file with the casting of another | nil, why
        local his = read(source(q.file))
        local A, B = parts(mine), his and parts(his)
        local L, P = F.bones(source(F.path(q.on))), F.bones(source(q.file))
        if not A or not B or not L or not P or L.n ~= q.bones[1] or P.n ~= q.bones[2] then return nil, 'whose casting it borrows isn\'t what it was' end
        local stand, G, lists = nil, {}, {}
        for _, c in ipairs(A) do if c.kind == 0x2b and c.name:sub(1, 3) == 'idl' and not stand then stand = F.tracks(mine:sub(c.from, c.to)) end end
        for _, c in ipairs(B) do
            local k = c.name:sub(1, 3)
            if c.kind == 0x2b and (q.names[k] or k == 'idl') and not G[k] then G[k] = F.tracks(his:sub(c.from, c.to)); G[k].speed = f32(his, c.from + 22)
            elseif c.kind == 7 and q.lists[c.name] then lists[c.name] = his:sub(c.from, c.to) end
        end
        if not stand or not G.idl then return nil, 'whose casting it borrows isn\'t what it was' end
        for k in pairs(q.names) do if not G[k] then return nil, 'whose casting it borrows isn\'t what it was' end end
        for k in pairs(q.lists) do if not lists[k] then return nil, 'whose casting it borrows isn\'t what it was' end end
        local out, done = {}, {}
        for _, c in ipairs(A) do
            local part, k = mine:sub(c.from, c.to), c.name:sub(1, 3)
            if c.kind == 0x2b and q.names[k] then
                part = not done[k] and F.write_motion(mine:sub(c.from, c.from + 3), G[k].fr, G[k].speed, F.borrow(L, stand, P, G.idl, G[k], q, q.names[k], q.more[k]), L.n) or ''
                done[k] = true
            elseif c.kind == 7 and lists[c.name] then part = lists[c.name] end
            out[#out + 1] = part
        end
        return table.concat(out)
    end
    -- (0.81) What shines on a costume. The parts have a second half for it: which of the skeleton's free places go to which bones, and the
    -- lights that hang on them. The pictures of the lights are taken from the game's files (files: {path, {kind = name}}).
    -- -> the new file | nil, why (it's worn without them then)
    function F.shine(new, add, files)
        local at = add:find('DUPGLOW1', 1, true)
        if not at then return nil, 'no lights in its costume' end
        local places, n = {}, u32(add, at + 8)
        if n > 64 or at + 15 + 2 * n > #add then return nil, 'its lights couldn\'t be read' end
        for i = 1, n do places[i] = {add:byte(at + 10 + 2 * i), add:byte(at + 11 + 2 * i)} end
        local long = u32(add, at + 12 + 2 * n)
        local lights = add:sub(at + 16 + 2 * n, at + 15 + 2 * n + long)
        if #lights ~= long or not parts(lights) then return nil, 'its lights couldn\'t be read' end
        local some = {}
        for _, q in ipairs(files) do
            local d = read(source(q[1]))
            local P, left = d and parts(d), {}
            if not P then return nil, 'the game\'s glow wasn\'t found' end
            for k, name in pairs(q[2]) do left[k] = name end
            for _, c in ipairs(P) do if left[c.kind] == c.name then some[#some + 1] = d:sub(c.from, c.to); left[c.kind] = nil end end
            if next(left) then return nil, 'the game\'s glow wasn\'t found' end
        end
        local group = 'xfx \1\1' .. ('\0'):rep(26) .. lights .. table.concat(some) .. 'end\0\128' .. ('\0'):rep(11)
        local P, out, put, boned = parts(new), {}, false, false
        if not P then return nil, 'the monster\'s file couldn\'t be read' end
        for i, c in ipairs(P) do
            local part = new:sub(c.from, c.to)
            if c.kind == 0x29 and not boned then
                local bones = part:byte(19) + part:byte(20) * 256
                local from = 17 + 4 + 30 * bones + 4      -- (its 128 places: a bone, a turn, where)
                if #part < from + 128 * 26 - 1 then return nil, 'its skeleton isn\'t what it was' end
                for _, q in ipairs(places) do
                    local x = from + 26 * q[1]
                    if q[1] > 127 or q[2] >= bones or part:sub(x, x + 25) ~= ('\0'):rep(26) then return nil, 'a place for its lights isn\'t free' end
                    part = part:sub(1, x - 1) .. string.char(q[2], 0) .. part:sub(x + 2)
                end
                boned = true
            end
            if not put and (c.kind == 0x45 or i == #P) then out[#out + 1] = group; put = true end
            out[#out + 1] = part
        end
        if not boned or not put then return nil, 'its skeleton wasn\'t found' end
        local r = table.concat(out)
        local Q = parts(r)
        if not Q or #r ~= #new + #group or #Q <= #P + 2 then return nil, 'the lights didn\'t come out right' end
        return r
    end
    -- (0.81) What swings on a costume (a bow, the tail of a hat): bones of its own at the end of the skeleton, and how they move in each of
    -- the body's motions, worked out beforehand. A motion that isn't as long as it was then goes without
    local function moves_of(add)                     -- -> {of = how many bones the body has, bones = {30 bytes each}, clips = {name = {frames, numbers}}}
        local at = add:find('DUPSWNG1', 1, true)
        if not at then return nil end
        local long = u32(add, at + 8)
        local d = add:sub(at + 12, at + 11 + long)
        if #d ~= long or long < 4 then return nil end
        local r, n = {of = d:byte(2), bones = {}, clips = {}}, d:byte(1)
        local p = 3
        for i = 1, n do r.bones[i] = d:sub(p, p + 29); if #r.bones[i] ~= 30 then return nil end p = p + 30 end
        local many = d:byte(p) + d:byte(p + 1) * 256; p = p + 2
        for _ = 1, many do
            if p + 5 > #d then return nil end
            local name, fr = d:sub(p, p + 2), d:byte(p + 4) + d:byte(p + 5) * 256
            local size = fr * n * 16
            r.clips[name] = {fr, d:sub(p + 6, p + 5 + size)}
            if #r.clips[name][2] ~= size then return nil end
            p = p + 6 + size
        end
        return r
    end
    function F.hangs(add)                            -- which corners of a worn piece hang on those bones, and where they are, seen from there
        local s, at = moves_of(add), add:find('DUPHANG1', 1, true)
        if not s or not at then return nil end
        local n = u32(add, at + 8)
        if at + 11 + n * 3 > #add then return nil end
        local h = {at = s.of, bones = {}}
        for i = 1, n do local p = at + 9 + i * 3; h[i] = {add:byte(p), add:byte(p + 1), add:byte(p + 2)} end
        local mv = add:find('DUPMOVE1', at + 12 + n * 3, true)
        if mv and mv + 11 <= #add then               -- (corner, then 6 numbers)
            h.move = {}
            for k = 0, u32(add, mv + 8) - 1 do
                local p = mv + 12 + k * 25
                if p + 24 > #add then return nil end
                local v = {}
                for j = 1, 6 do v[j] = f32(add, p + 1 + (j - 1) * 4) end
                h.move[add:byte(p)] = v
            end
        end
        local inner = {}
        for i, b in ipairs(s.bones) do
            local q, t = {f32(b, 3), f32(b, 7), f32(b, 11), f32(b, 15)}, {f32(b, 19), f32(b, 23), f32(b, 27)}
            local up = b:byte(1) - s.of              -- (one that hangs on another of them, or on the body: then 'seen from the head')
            h.bones[i] = function(v)
                if up >= 0 then v = h.bones[up + 1](v) end
                local x, y, z = qrot(-q[1], -q[2], -q[3], q[4], v[1] - t[1], v[2] - t[2], v[3] - t[3])
                local a, c, e = qrot(-q[1], -q[2], -q[3], q[4], v[4], v[5], v[6])
                return {x, y, z, a, c, e}
            end
        end
        return h
    end
    function F.swing(new, add)                       -- -> the new file | nil, why
        local s = moves_of(add)
        if not s then return nil, 'its costume couldn\'t be read' end
        local n = #s.bones
        local P, out, boned, done, some = parts(new), {}, false, {}, 0
        if not P then return nil, 'the monster\'s file couldn\'t be read' end
        local function close(head, body)             -- a part again, as long as it is now
            body = body .. ('\0'):rep((16 - #body % 16) % 16)
            local w = u32(head, 5) % 128 + (#body + 16) * 8
            local top = math.floor(u32(head, 5) / 67108864) * 67108864
            return head:sub(1, 4) .. le32(w + top) .. head:sub(9, 16) .. body
        end
        for _, c in ipairs(P) do
            local part = new:sub(c.from, c.to)
            if c.kind == 0x29 and not boned then
                local bones = part:byte(19) + part:byte(20) * 256
                if bones ~= s.of or bones + n > 120 then return nil, 'its skeleton isn\'t what it was (a game update?)' end
                local cut = 20 + 30 * bones
                part = close(part:sub(1, 16), part:sub(17, 18) .. string.char(bones + n, 0) .. part:sub(21, cut) .. table.concat(s.bones) .. part:sub(cut + 1))
                boned = true
            elseif c.kind == 0x2b and c.name:sub(4, 4) == '0' and s.clips[c.name:sub(1, 3)] and not done[c.name] then
                local q, b = s.clips[c.name:sub(1, 3)], part:sub(17)
                local many, fr = b:byte(3) + b:byte(4) * 256, b:byte(5) + b:byte(6) * 256
                if fr == q[1] and #b >= 10 + many * 84 and many + n <= 120 then
                    local plus, o = 21 * n, {b:sub(1, 2), string.char(many + n, 0), b:sub(5, 10)}
                    for i = 0, many - 1 do
                        local e = b:sub(11 + i * 84, 94 + i * 84)
                        local function moved(at_, k) local r = {}; for j = 0, k - 1 do local x = u32(e, at_ + j * 4); r[#r + 1] = le32(x > 0 and x < 2147483648 and x + plus or x) end return table.concat(r) end
                        o[#o + 1] = e:sub(1, 4) .. moved(5, 4) .. e:sub(21, 36) .. moved(37, 3) .. e:sub(49, 60) .. moved(61, 3) .. e:sub(73, 84)
                    end
                    local data = b:sub(11 + many * 84)
                    data = data .. ('\0'):rep((4 - #data % 4) % 4)
                    local from = (many + n) * 21 + #data / 4
                    local one, none = p32(1), p32(0)
                    for i = 0, n - 1 do
                        local x = from + i * fr * 4
                        o[#o + 1] = le32(s.of + i) .. le32(x) .. le32(x + fr) .. le32(x + 2 * fr) .. le32(x + 3 * fr) .. none:rep(3) .. one .. le32(0):rep(3) .. none:rep(3) .. le32(0):rep(3) .. one:rep(3)
                    end
                    o[#o + 1] = data; o[#o + 1] = q[2]
                    part = close(part:sub(1, 16), table.concat(o)); done[c.name] = true; some = some + 1
                end
            end
            out[#out + 1] = part
        end
        if not boned or some == 0 then return nil, 'its skeleton isn\'t what it was (a game update?)' end
        local r = table.concat(out)
        local Q = parts(r)
        if not Q or #Q ~= #P then return nil, 'the new file didn\'t come out right' end
        return r
    end
    -- (0.83.1) Cait Sith's release of a spell goes on for 4 seconds before the next thing can be done (others: 1 to 2). The same, by times as quick
    function F.release(d, by)                        -- the new file | nil, why
        local P, out, some = parts(d), {}, 0
        for _, c in ipairs(P or {}) do
            local part = d:sub(c.from, c.to)
            if c.kind == 0x2b and c.name:sub(1, 3) == 'ma1' then
                local fr = part:byte(21) + part:byte(22) * 256
                local long = (fr - 1) / f32(part, 23)
                part = F.halve(part)
                local new = part:byte(21) + part:byte(22) * 256
                part = part:sub(1, 22) .. p32((new - 1) / (long / by)) .. part:sub(27)
                some = some + 1
            elseif c.kind == 7 and c.name == 'shot' then
                local at, less = 81, 0
                local function n16(i) return part:byte(i) + part:byte(i + 1) * 256 end
                local function put(i, v) part = part:sub(1, i - 1) .. string.char(v % 256, math.floor(v / 256)) .. part:sub(i + 2) end
                while at + 11 <= #part and part:byte(at) ~= 0 and part:byte(at + 1) % 32 > 0 do
                    local name = part:sub(at + 8, at + 11)
                    if name == 'ma2?' then break end
                    if part:byte(at) == 5 or part:byte(at) == 3 then
                        local w, l = n16(at + 4), n16(at + 6)
                        less = less + w - math.floor(w / by + 0.5)
                        put(at + 4, math.floor(w / by + 0.5)); put(at + 6, math.floor(l / by + 0.5))
                    end
                    at = at + part:byte(at + 1) % 32 * 4
                end
                put(45, n16(45) - less)
                some = some + 1
            end
            out[#out + 1] = part
        end
        local new = table.concat(out)
        local Q = some >= 2 and parts(new)
        if not Q or #Q ~= #P then return nil, 'its casting isn\'t what it was' end
        return new
    end
    -- (0.83.5) How high the name stands: the third of the points after the bones, straight over the feet. The Rosulatia's is far above her head
    function F.name_at(d, high)                      -- the new file | nil, why
        for _, c in ipairs(parts(d) or {}) do
            if c.kind == 0x29 then
                local at = c.from + 16 + 8 + (d:byte(c.from + 18) + d:byte(c.from + 19) * 256) * 30 + 2 * 26
                local x, y, z = f32(d, at + 14), f32(d, at + 18), f32(d, at + 22)
                if at + 25 > c.to or d:byte(at) ~= 0 or d:byte(at + 1) ~= 0 or x ~= 0 or z ~= 0 or not (y < -0.5 and y > -10) then break end
                return d:sub(1, at + 17) .. p32(-high) .. d:sub(at + 22)
            end
        end
        return nil, 'its place wasn\'t found'
    end
    function F.build_dressed(n)                      -- true | nil, why
        local q = F.DRESSED[n]
        local p, po = F.path(n), F.path(q.of)
        if p == '' or po == '' then return nil, 'the file wasn\'t found' end
        local mine, add = read(source(po)), read(windower.addon_path .. 'costumes/' .. q.parts)
        if not mine then return nil, 'the monster\'s file wasn\'t found' end
        if not add then return nil, 'costumes/' .. q.parts .. ' is missing' end
        local tex2, mesh2
        if q.wears then
            tex2, mesh2 = F.wear_piece(read(source(q.wears.file)), q.wears, q.swing and F.hangs(add) or nil)
            if not tex2 then return nil, mesh2 end
        end
        local new, why = F.dress(mine, add, tex2, mesh2)
        if not new then return nil, why end
        if q.casts then                              -- (if that doesn't come out, it casts as it always did)
            local ok, r, no = pcall(F.cast_like, new, q.casts)
            if ok and r then new = r else e.msg((e.name(n) or 'It') .. ' casts in its own way: ' .. tostring(not ok and r or no) .. '.') end
        end
        if q.swing then
            local r, no = F.swing(new, add)
            if not r then return nil, no end
            new = r
        end
        if q.release then                            -- (if that doesn't come out, as slowly as before)
            local ok, r, no = pcall(F.release, new, q.release)
            if ok and r then new = r else e.msg((e.name(n) or 'It') .. ' casts as slowly as the game has it: ' .. tostring(not ok and r or no) .. '.') end
        end
        if q.name then
            local ok, r, no = pcall(F.name_at, new, q.name)
            if ok and r then new = r else e.msg((e.name(n) or 'It') .. ' keeps its name where the game has it: ' .. tostring(not ok and r or no) .. '.') end
        end
        if q.glow then                               -- (without them, if they don't come out)
            local ok, r, no = pcall(F.shine, new, add, q.glow)
            if ok and r then new = r else e.msg((e.name(n) or 'It') .. ' is made without its lights: ' .. tostring(not ok and r or no) .. '.') end
        end
        if read(F.root() .. p) ~= new then           -- (another of your game windows may have made it already: then it's left alone)
            local dir = F.root()
            local function back(d) return (d:gsub('/', '\\')) end
            pcall(windower.create_dir, back(dir))
            for part in p:match('^(.*)/[^/]+$'):gmatch('[^/]+') do dir = dir .. '/' .. part; pcall(windower.create_dir, back(dir)) end
            local f = io.open(F.root() .. p, 'wb')
            if not f then return nil, 'the new file couldn\'t be written' end
            f:write(new); f:close()
        end
        F.built[n], F.files[n], F.moves[n], F.way[n], F.twin[n] = n, p, {[q.ver] = true}, nil, nil
        F.dress_db()
        if F.can then F.can[n] = nil end
        local f = io.open(F.root() .. '/built90.txt', 'a')
        if f then f:write(n, '|', n, '|', p, '|', ((e.name(n) or ''):gsub('|', '')), '|', q.ver, '||\n'); f:close() end
        local m = e.dll()
        if m and m.forget then m.forget() end
        return true
    end
    F.PEACE = {['miko>shan'] = 3000}                 -- (Shantotto 5: Shantotto as she is, a trust)
    -- Before a model is shown. 'ready': it fights (by itself, or it was taught before). 'built': taught just now, and XIPivot is told to
    -- look again, which takes a moment. nil: it can't, or this is off
    -- (0.77.15) The Odin the game has, on Sleipnir, swings as slowly as the one on foot did: over 3 seconds each. His file again, with nothing
    -- changed but the swings (as F.quicker does it), in our folder in the place of the game's
    F.QUICK, F.quick = {[1829] = true}, F.quick or {}
    function F.quicken(d)                            -- a monster's file -> the same with quicker swings | nil
        local P, out, some = parts(d), {}, 0
        if not P then return nil end
        for _, c in ipairs(P) do
            local part = d:sub(c.from, c.to)
            if c.kind == 7 and c.name:match('^ati%d') then part = F.quicker(part); some = some + 1
            elseif c.kind == 0x2b and c.name:match('^at%d') then part = F.halve(part); some = some + 1 end
            out[#out + 1] = part
        end
        local new = table.concat(out)
        local Q = some > 1 and parts(new)
        return Q and #Q == #P and new or nil
    end
    function F.build_quick(n)                        -- true | nil, why
        local p = F.path(n)
        local d = p ~= '' and read(source(p))
        local new = d and F.quicken(d)
        if not new then return nil, 'the file couldn\'t be read' end
        local dir = F.root()
        local function back(x) return (x:gsub('/', '\\')) end
        for part in p:match('^(.*)/[^/]+$'):gmatch('[^/]+') do dir = dir .. '/' .. part; pcall(windower.create_dir, back(dir)) end
        local f = io.open(F.root() .. p, 'wb')
        if not f then return nil, 'the file couldn\'t be written' end
        f:write(new); f:close()
        F.quick[n], F.files[n] = true, p
        f = io.open(F.root() .. '/built90.txt', 'a')
        if f then f:write(n, '|', n, '|', p, '|', ((e.name(n) or ''):gsub('|', '')), '|||\n'); f:close() end
        local m = e.dll()
        if m and m.forget then m.forget() end
        return true
    end
    function F.prepare(n)
        local dressed = F.DRESSED[n]
        if F.QUICK[n] and not e.off() and F.has_pivot() and not (F.quick[n] and F.told) then
            local okb, ok = true, true
            if not F.quick[n] then okb, ok = pcall(F.build_quick, n) end
            if okb and ok then F.told = true; F.refresh(); return 'built' end      -- (else he swings as the game has it)
        end
        if F.FLOATS[n] or dressed then
            if not F.has_pivot() then
                if not F.no_pivot then F.no_pivot = true; e.msg((e.name(n) or 'This one') .. ' needs the XIPivot addon: the game has no model of him, so one is made.') end
                return nil
            end
            if F.built[n] == n and (not dressed or (F.moves[n] or {})[dressed.ver]) then
                if F.told then return 'ready' end
                F.told = true; F.refresh()
                return 'built'
            end
            local okb, ok, why = pcall(dressed and F.build_dressed or F.build_floats, n)
            if not okb then ok, why = nil, tostring(ok) end
            if not ok then e.msg((e.name(n) or 'It') .. ' can\'t be made: ' .. tostring(why) .. '.'); return nil end
            F.told = true; F.refresh()
            return 'built'
        end
        if not F.db or e.off() then return nil end
        if F.can_fight(n) then return 'ready' end
        if not F.donor(n) and alone(n) and not F.like[F.db[n].sig] then F.seek(n); save_like() end      -- (held against every kind of fighter, once)
        if F.built[n] and F.has_pivot() then local d = F.donor(n); if d and d ~= F.built[n] then F.built[n] = nil end end      -- (another teacher now)
        if F.built[n] then                           -- (each game window has its own XIPivot: it's told of our folder the first time one is worn here)
            if F.told or not F.has_pivot() then return 'ready' end
            F.told = true; F.refresh()
            return 'built'
        end
        if not F.has_pivot() then return nil end
        if not F.donor(n) then return nil end
        local okb, ok, why = pcall(F.build, n)      -- (0.70.72: anything that goes wrong in a build only means this one can't be taught)
        if not okb then ok, why = nil, 'something in its file couldn\'t be read (' .. tostring(ok):gsub('^.-:%d+: ', '') .. ')' end
        if not ok then
            F.said = F.said or {}
            if F.said[n] ~= why then F.said[n] = why; e.msg((e.name(n) or 'It') .. ' can\'t be taught to fight: ' .. why .. '.') end
            return nil
        end
        F.told = true; F.refresh()
        return 'built'
    end
    function F.forget_all()                          -- the overlay off; the files stay until they're made again
        windower.send_command('pivot r ' .. NAME)
    end
    function F.list(done)                            -- (every body is compared first, if that's still to do)
        F.look_alike(function() done(F.write_list()) end)
        if F.job2 and F.job2.todo[1] then return false end
        F.job2 = nil
        done(F.write_list())
        return true
    end
    function F.write_list()                          -- who can learn from whom: data/fighters_list.txt
        local l = {}
        for n, r in pairs(F.db or {}) do
            if not fights(r) then
                local d, same, like, how = F.donor(n)
                l[#l + 1] = {e.name(n) or ('model ' .. n), n, d, same, r, like, how}
            end
        end
        table.sort(l, function(a, b) if (a[3] ~= nil) ~= (b[3] ~= nil) then return a[3] ~= nil end return a[1] < b[1] end)
        local f = io.open(windower.addon_path .. 'data/fighters_list.txt', 'w')
        if not f then return 0 end
        for _, q in ipairs(l) do
            f:write(('%s (%d): %s   [%s, %d bones: %s]\n'):format(q[1], q[2], q[3] and ((q[4] and 'learns from ' or q[6] and ((q[7] == 'like' and 'learns from the same kind of body (' or 'learns from a body built like it (') .. q[6] .. ' bones alike), ') or 'learns from a similar body, ') .. (e.name(q[3]) or '?') .. ' (' .. q[3] .. ')') or 'nobody to learn from',
                q[5].skel or '?', q[5].bones or 0, table.concat(q[5].mo, ' ')))
        end
        f:close()
        return #l
    end
    return F
end

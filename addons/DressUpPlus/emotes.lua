-- //dup emote: what people do in the game's cutscenes, done by you. The motions are read from your own game's scene files; for a race the
-- game never made one for, it's worked out from another race's: each part of the body turns the way theirs does. Where the new motions go
-- (addons/XIPivot/data/DATs/DressUpPlus) the game's own files aren't touched. Only a message to your own windows' games, as the server
-- would send it: nothing goes to the server, other players don't see it
return function(E, c)
    local M = {VER = 1, last = nil}
    E.EM = M
    local msg = c.msg
    E.F32 = E.F32 or function(b) local a, b2, c2, d = b:byte(1, 4); local ex, man = d % 128 * 2 + math.floor(c2 / 128), c2 % 128 * 65536 + b2 * 256 + a; if ex == 0 then return 0 end return (d >= 128 and -1 or 1) * (1 + man / 8388608) * 2 ^ (ex - 127) end
    -- each race: its skeleton's file (its standing motion is in that and the next two), hips, belly, chest, neck, head, the two legs (thigh,
    -- knee, shin, foot, toe) and arms (collar, upper, lower, hand), and which bones the game moves in the first and the third part of a motion
    local function span(a, b, t) t = t or {}; for i = a, b do t[#t + 1] = i end return t end
    M.RACES = {
        HM = {file = 7072, n = 94, body = {25, 49, 50, 51, 52}, legs = {{27, 28, 29, 30, 31}, {33, 34, 35, 36, 37}}, arms = {{60, 64, 65, 66}, {74, 78, 79, 80}}, low = span(25, 37, {0, 1, 2}), hang = span(38, 47)},
        HF = {file = 10248, n = 97, body = {3, 27, 28, 29, 30}, legs = {{7, 8, 9, 10, 11}, {13, 14, 15, 16, 17}}, arms = {{56, 60, 61, 62}, {41, 45, 46, 47}}, low = span(6, 17, {0, 1, 2, 3}), hang = span(18, 25, {4, 5})},
        EM = {file = 13424, n = 99, body = {3, 27, 28, 29, 30}, legs = {{5, 6, 7, 8, 9}, {11, 12, 13, 14, 15}}, arms = {{43, 45, 46, 47}, {57, 59, 60, 61}}, low = span(0, 15), hang = span(16, 25)},
        EF = {file = 16600, n = 99, body = {3, 54, 55, 56, 57}, legs = {{11, 12, 13, 14, 15}, {5, 6, 7, 8, 9}}, arms = {{70, 72, 73, 74}, {84, 86, 87, 88}}, low = span(0, 15), hang = span(16, 25)},
        TT = {file = 19776, n = 93, body = {72, 4, 5, 6, 7}, legs = {{74, 75, 75, 76, 77}, {79, 80, 80, 81, 82}}, arms = {{32, 34, 35, 36}, {18, 20, 21, 22}}, low = span(72, 82, {0, 1, 2}), hang = span(83, 92)},
        MI = {file = 23176, n = 108, body = {3, 37, 38, 39, 40}, legs = {{11, 12, 13, 14, 15}, {5, 6, 7, 8, 9}}, arms = {{67, 71, 72, 73}, {52, 56, 57, 58}}, low = span(28, 35, span(0, 15)), hang = span(16, 27)},
        GA = {file = 26352, n = 107, body = {3, 37, 38, 39, 40}, legs = {{6, 7, 8, 9, 10}, {13, 14, 15, 16, 17}}, arms = {{49, 51, 52, 53}, {62, 64, 65, 66}}, low = span(0, 23), hang = span(24, 35)},
    }
    M.OF = {'HM', 'HF', 'EM', 'EF', 'TT', 'TT', 'MI', 'GA'}
    -- each: name, {race, file, how it begins, what goes on, how often, how it ends}, and others who do it their own way
    M.LIST = {}
    local function add(name, ...) M.LIST[#M.LIST + 1] = {name = name, key = name:lower():gsub('%W', ''), by = {...}} end
    add('Think', {'HM', 57438, 'th0', 'th1', 5, 'th2'}, {'TT', 99907, 'thk', 'th1', 6})
    add('Explain', {'HF', 57421, 'td0', 'td1', 3, 'td2'}, {'HM', 57438, 'tl0', 'tl1', 4, 'tl2'})
    add('Present', {'HF', 57421, 'te0', 'te1', 3, 'te2'})
    add('Show The Way', {'HM', 57391, 'ro4', 'ro5', 3})
    add('Kneel', {'HM', 57438, 'sm0', 'sm1', 6, 'sm2'})
    add('Sit', {'HM', 57512, nil, 'yg0', 8})
    add('Sit And Talk', {'HM', 57512, 'yg1', 'yg2', 4, 'yg3'})
    add('Sit Formally', {'EM', 57465, nil, 'sz0', 8})
    add('Salute', {'EM', 57465, 'gcg', 'gch', 3, 'gce'})
    add('Laugh', {'EM', 57464, 'gs0', 'gs7', 1, 'gsa'}, {'GA', 57489, nil, 'zg7', 3})
    add('Belly Laugh', {'GA', 57489, nil, 'zg7', 3})
    add('Whisper', {'HF', 57422, 'hz0', 'hz1', 3, 'hz2'})
    add('Sing', {'HF', 57422, nil, 'uta', 5})
    add('Worry', {'HF', 57420, 'roc', 'rod', 4})
    add('Sadness', {'HF', 57420, 'roe', 'rof', 4, 'rog'})
    add('Despair', {'HF', 57466, 'njm', 'njn', 5})
    add('Beg', {'HM', 57429, 'zzv', 'zzw', 6})
    add('Cover Face', {'HM', 57429, 'zzz', 'zzy', 8, 'zzx'})
    add('Outburst', {'HM', 57426, 'abb', 'abc', 3})
    add('Grief', {'EM', 57511, 'vs8', 'vs9', 3})
    add('Vow', {'EM', 57510, 'vs4', 'vs5', 4})
    add('Fold Hands', {'HF', 57479, 'tk6', 'tk7', 4, 'tk8'})
    add('Hand On Heart', {'HF', 57479, 'tk9', 'tka', 4, 'tkb'})
    add('Look Up', {'HM', 57394, 'll0', 'll1', 4, 'll2'})
    add('Get Up', {'HF', 57478, nil, 'ml3', 3, 'ml4'})
    add('Pounce', {'MI', 57506, 'inc', 'btl', 4, 'otc'})
    add('Out Of Breath', {'MI', 57509, 'aa1', 'aa0', 3})
    add('Protest', {'TT', 99907, nil, 'dis', 3})
    add('Plead', {'HM', 57516, 'gr1', 'gr2', 4})
    -- what every body has motions of its own for, a monster too: played from its own file
    M.OWN = {{name = 'Play Dead', key = 'playdead', own = {{'ded', 1}, {'cor', 0, 420}}}}
    M.NUMBER = {}
    for i, e in ipairs(M.LIST) do e.no = i; M.NUMBER[e.key] = e end
    for i, e in ipairs(M.OWN) do e.no = 60 + i; M.NUMBER[e.key] = e end

    ------------------------------------------------------------------------ numbers and turns
    local function le(v, n) local s = {}; for i = 1, n do s[i] = string.char(v % 256); v = math.floor(v / 256) end return table.concat(s) end
    local function p32(v)
        if v ~= v or math.abs(v) < 1e-30 then return '\0\0\0\0' end
        local m, x = math.frexp(math.abs(v))
        local k = math.floor((m * 2 - 1) * 8388608 + 0.5)
        if k >= 8388608 then k, x = 0, x + 1 end
        x = x + 126
        return string.char(k % 256, math.floor(k / 256) % 256, math.floor(k / 65536) + x % 2 * 128, math.floor(x / 2) + (v < 0 and 128 or 0))
    end
    local function mul(a, b)
        local x1, y1, z1, w1, x2, y2, z2, w2 = a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4]
        return {w1 * x2 + x1 * w2 + y1 * z2 - z1 * y2, w1 * y2 - x1 * z2 + y1 * w2 + z1 * x2, w1 * z2 + x1 * y2 - y1 * x2 + z1 * w2, w1 * w2 - x1 * x2 - y1 * y2 - z1 * z2}
    end
    local function conj(q) return {-q[1], -q[2], -q[3], q[4]} end
    local function unit(q) local l = math.sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2 + q[4] ^ 2); if l < 1e-9 then return {0, 0, 0, 1} end return {q[1] / l, q[2] / l, q[3] / l, q[4] / l} end
    local function turned(q, v) local r = mul(mul(q, {v[1], v[2], v[3], 0}), conj(q)); return {r[1], r[2], r[3]} end
    local function toward(p, q)                      -- the shortest turn that brings direction p to q
        local a, b = math.sqrt(p[1] ^ 2 + p[2] ^ 2 + p[3] ^ 2), math.sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2)
        if a < 1e-6 or b < 1e-6 then return {0, 0, 0, 1} end
        local k = 1 / (a * b)
        return unit({(p[2] * q[3] - p[3] * q[2]) * k, (p[3] * q[1] - p[1] * q[3]) * k, (p[1] * q[2] - p[2] * q[1]) * k, 1 + (p[1] * q[1] + p[2] * q[2] + p[3] * q[3]) * k})
    end

    ------------------------------------------------------------------------ reading what the game has
    local kept = {}
    local function file(i)                           -- a file of the game's, by its number
        if kept[i] == nil then
            local p = E.file_no(i)
            local f = p and io.open(p, 'rb')
            kept[i] = f and f:read('*a') or false
            if f then f:close() end
        end
        return kept[i] or nil
    end
    local function clips(i)                          -- its motions: {first three letters = {the fourth = the part of the file}}
        local d = file(i)
        local P, G = d and E.F.parts(d), {}
        for _, q in ipairs(P or {}) do
            if q.kind == 0x2b then local k = q.name:sub(1, 3); G[k] = G[k] or {}; G[k][q.name:sub(4, 4)] = d:sub(q.from, q.to) end
        end
        return G
    end
    local function motion(parts)                     -- all parts of one together: {fr, speed, bones}
        local t = {fr = 1, bones = {}}
        for _, l in ipairs({'2', '1', '0'}) do
            if parts[l] then
                local m = E.F.tracks(parts[l])
                t.fr = math.max(t.fr, m.fr); t.speed = parts[l]:sub(23, 26)
                for b, r in pairs(m.bones) do t.bones[b] = r end
            end
        end
        return t
    end
    local bodies = {}
    local function body(r)                           -- a race: its bones, and how it stands
        if bodies[r] then return bodies[r] end
        local R = M.RACES[r]
        local p = E.file_no(R.file)
        local D = p and E.F.bones(p)
        if not D or D.n ~= R.n then return nil end
        local stand = {fr = 1, bones = {}}
        for i = R.file, R.file + 2 do
            local g = clips(i).idl
            if g then for b, rows in pairs(motion(g).bones) do stand.bones[b] = stand.bones[b] or rows end end
        end
        if not next(stand.bones) then return nil end
        bodies[r] = {D = D, stand = stand, W = E.F.posed(D, stand, 0)}
        return bodies[r]
    end

    ------------------------------------------------------------------------ one race's motion for another
    local function at(w) return {w[5], w[6], w[7]} end
    local function off(a, b) return {a[1] - b[1], a[2] - b[2], a[3] - b[3]} end
    local function row(rows, k, f) local v = rows[k]; if type(v) == 'table' then return v[f + 1] or v[#v] end return v end
    local function pairs_of(a, b)                    -- {this body's bone, theirs, the next bones along the limb}
        local l = {}
        for k = 1, 5 do l[#l + 1] = {a.body[k], b.body[k]} end
        for s = 1, 2 do
            local x, y = a.legs[s], b.legs[s]
            for k = 1, 5 do l[#l + 1] = {x[k], y[k], k == 1 and {x[2], y[2]} or (k == 2 or k == 3) and {x[4], y[4]} or k == 4 and {x[5], y[5]} or nil} end
            x, y = a.arms[s], b.arms[s]
            for k = 1, 4 do l[#l + 1] = {x[k], y[k], (k == 2 or k == 3) and {x[k + 1], y[k + 1]} or nil, k == 4 and x[3] or nil} end
        end
        return l
    end
    -- mine, his: two races; g: his motion; home: where he stood when it all began. -> {fr, bones} for mine
    local function onto(mine, his, g, home)
        local A, B, L, P = M.RACES[mine], M.RACES[his], body(mine), body(his)
        local D, W0, V0 = L.D, L.W, P.W
        local link, swing, goal = pairs_of(A, B), {}, {}
        for _, q in ipairs(link) do                  -- how this one would stand, held like him
            local s = q[3] and toward(off(at(W0[q[3][1]]), at(W0[q[1]])), off(at(V0[q[3][2]]), at(V0[q[2]]))) or q[4] and swing[q[4]] or {0, 0, 0, 1}
            swing[q[1]] = s
            goal[q[1]] = {q[2], mul(conj(V0[q[2]]), mul(s, W0[q[1]]))}
        end
        local hip, his_hip = A.body[1], B.body[1]
        local function low(W, X) local y = -9; for s = 1, 2 do for k = 2, 5 do y = math.max(y, W[X.legs[s][k]][6]) end end return y end
        local g0, h0 = low(W0, A), low(V0, B)
        local big = (g0 - W0[hip][6]) / (h0 - V0[his_hip][6])
        local out, moves = {}, {[hip] = his_hip, [A.body[2]] = B.body[2]}
        for i = 0, D.n - 1 do out[i] = {{}, {}, {}, {}, {}, {}, {}, 1, 1, 1} end
        local rest = {}
        for i = 0, D.n - 1 do local b = D[i]; rest[i] = unit({b[2], b[3], b[4], b[5]}) end
        for f = 0, g.fr - 1 do
            local V, W, own, push = E.F.posed(P.D, g, f), {}, {}, {}
            for i = 0, D.n - 1 do
                local b, r = D[i], L.stand.bones[i]
                local a, m = rest[i], {0, 0, 0}
                if r then a, m = unit(mul({row(r, 1, 0), row(r, 2, 0), row(r, 3, 0), row(r, 4, 0)}, a)), {row(r, 5, 0), row(r, 6, 0), row(r, 7, 0)} end
                local up = i > 0 and W[b[1]] or {0, 0, 0, 1, 0, 0, 0}
                local q = goal[i]
                if q then a = unit(mul(conj(up), mul(V[q[1]], q[2]))) end
                local s = moves[i]
                if s then
                    local d = off(at(V[s]), at(V0[s]))
                    local to = {W0[i][5] + (d[1] - home[1]) * big, W0[i][6] + d[2] * big, W0[i][7] + (d[3] - home[3]) * big}
                    local v = turned(conj(up), off(to, at(up)))
                    m = {v[1] - b[6], v[2] - b[7], v[3] - b[8]}
                end
                own[i], push[i] = a, m
                local w, p = mul(up, a), turned(up, {b[6] + m[1], b[7] + m[2], b[8] + m[3]})
                W[i] = {w[1], w[2], w[3], w[4], up[5] + p[1], up[6] + p[2], up[7] + p[3]}
            end
            local lift = g0 + (low(V, B) - h0) * big - low(W, A)      -- (his feet and knees are on the ground: so are these)
            for i in pairs(moves) do local v = turned(conj(W[D[i][1]]), {0, lift, 0}); for k = 1, 3 do push[i][k] = push[i][k] + v[k] end end
            for i = 0, D.n - 1 do
                local o, m = out[i], mul(own[i], conj(rest[i]))
                if f > 0 and m[1] * o[1][f] + m[2] * o[2][f] + m[3] * o[3][f] + m[4] * o[4][f] < 0 then m = {-m[1], -m[2], -m[3], -m[4]} end
                for k = 1, 4 do o[k][f + 1] = m[k] end
                for k = 1, 3 do o[4 + k][f + 1] = push[i][k] end
            end
        end
        return {fr = g.fr, speed = g.speed, bones = out}
    end
    local function write(name, g, list)              -- a part of a motion, the way the game has it, for these bones
        local head, data, base, n = {}, {}, 21 * #list, 0
        for _, i in ipairs(list) do
            local r, ix, first = g.bones[i], {}, {}
            for k = 1, 10 do
                local v, same = r[k], true
                if type(v) == 'table' then
                    for f = 2, g.fr do if math.abs(v[f] - v[1]) > 1e-5 then same = false; break end end
                    first[k] = v[1]
                else first[k] = v end
                ix[k] = 0
                if not same then ix[k] = base + n; n = n + g.fr; for f = 1, g.fr do data[#data + 1] = p32(v[f]) end end
            end
            head[#head + 1] = le(i, 4)
            for _, s in ipairs({{1, 4}, {5, 7}, {8, 10}}) do
                for k = s[1], s[2] do head[#head + 1] = le(ix[k], 4) end
                for k = s[1], s[2] do head[#head + 1] = p32(first[k]) end
            end
        end
        local d = '\0\0' .. le(#list, 2) .. le(g.fr, 2) .. g.speed .. table.concat(head) .. table.concat(data)
        d = d .. ('\0'):rep((16 - #d % 16) % 16)
        return name .. le(0x2b + (#d + 16) / 16 * 128, 4) .. ('\0'):rep(8) .. d
    end

    ------------------------------------------------------------------------ a move of its own
    -- What the game plays: a list ("main") that names the motions, each with when the next one comes, how long it takes, how softly it
    -- begins and ends, and whether it's done once (1) or until the next one (0). One frame of a motion is 4 ticks, 60 a second
    local function line(name, wait, soft, out, once)
        return '\5\10\0\0' .. le(wait, 2) .. le(wait, 2) .. name .. '?' .. ('\0'):rep(4) .. p32(1) .. p32(1) .. le(soft, 4) .. le(out, 2) .. le(once, 2) .. ('\0'):rep(8)
    end
    local function list_of(l, long, name)
        local d = '\1\2\0\0\0\0\0\0' .. table.concat(l) .. '\0\2' .. ('\0'):rep(6)
        d = d .. ('\0'):rep((16 - #d % 16) % 16)
        local size = 80 + #d + 16
        return (name or 'main') .. le(7 + size / 16 * 128, 4) .. ('\0'):rep(24) .. le(0x40, 4) .. le(0x50, 4) .. le(size - 16, 4) .. le(long, 4) .. ('\0'):rep(16) .. le(1, 4) .. ('\0'):rep(12) .. d .. '\0\1' .. ('\0'):rep(14)
    end
    local HEAD, TAIL = 'mot_' .. le(1 + 2 * 128, 4) .. ('\0'):rep(24), 'end\0' .. le(1 * 128, 4) .. ('\0'):rep(8)
    local DIGIT = '0123456789abcdefghijklmnopqrstuvwxyz'
    function M.code(e, r)                            -- two letters for this emote and race: in the names of its motions
        local at = 1
        for i, k in ipairs({'HM', 'HF', 'EM', 'EF', 'TT', 'MI', 'GA'}) do if k == r then at = i + 1 end end
        local v = (e.no - 1) * 8 + at - 1
        return DIGIT:sub(math.floor(v / 36) + 1, math.floor(v / 36) + 1) .. DIGIT:sub(v % 36 + 1, v % 36 + 1)
    end
    -- (0.82.5) Begins, goes on, ends: in the game he got right up again, the part in between wasn't waited for. So the three are one motion
    -- now, played once, as the game's own /bow is. LONG: about how many moments of it (4 ticks each) at most
    M.LONG = 170
    local function evenly(g)                         -- the same motion with a moment every 4 ticks
        local per = 2 / math.max(E.F32(g.speed), 0.01)
        if math.abs(per - 4) < 0.05 or g.fr < 2 then return g end
        local fr = math.max(2, math.floor((g.fr - 1) * per / 4 + 0.5) + 1)
        local new = {fr = fr, speed = p32(0.5), bones = {}}
        for b, r in pairs(g.bones) do
            local o = {}
            local side = {1}                         -- (a turn can be told with either sign: in between two that differ there'd be none)
            for f = 1, g.fr - 1 do
                local d = 0
                for k = 1, 4 do d = d + row(r, k, f) * row(r, k, f - 1) end
                side[f + 1] = d < 0 and -side[f] or side[f]
            end
            for k = 1, 10 do
                if k < 5 and side then
                    local v = {}
                    for f = 0, g.fr - 1 do v[f + 1] = row(r, k, f) * side[f + 1] end
                    r[k] = v
                end
                if type(r[k]) == 'table' then
                    o[k] = {}
                    for f = 0, fr - 1 do
                        local x = f * (g.fr - 1) / (fr - 1); local a = math.floor(x)
                        local p, q = r[k][a + 1] or r[k][#r[k]], r[k][a + 2] or r[k][#r[k]]
                        o[k][f + 1] = p + (q - p) * (x - a)
                    end
                else o[k] = r[k] end
            end
            new.bones[b] = o
        end
        return new
    end
    local function joined(l, stand, n)               -- motions one after the other -> one
        local out, fr, at = {fr = 0, speed = p32(0.5), bones = {}}, 0, {}
        for k, g in ipairs(l) do at[k] = fr; fr = fr + g.fr - (k < #l and 1 or 0) end
        out.fr = fr
        for i = 0, n - 1 do
            local rows, any = {}, stand[i]
            for _, g in ipairs(l) do any = any or g.bones[i] end
            if any then
                for c2 = 1, 10 do
                    local v, first, same = {}, nil, true
                    for k, g in ipairs(l) do
                        local r = g.bones[i] or stand[i]
                        for f = 0, g.fr - 1 do
                            local x = r and row(r, c2, g.bones[i] and f or 0) or (c2 == 4 or c2 > 7) and 1 or 0
                            v[at[k] + f + 1] = x
                            first = first or x
                            if x ~= first then same = false end
                        end
                    end
                    rows[c2] = same and first or v
                end
                for f = 2, fr do                     -- (never the long way round)
                    local function q(c3, f2) local x = rows[c3]; return type(x) == 'table' and x[f2] or x end
                    if type(rows[1]) == 'table' or type(rows[2]) == 'table' or type(rows[3]) == 'table' or type(rows[4]) == 'table' then
                        if q(1, f) * q(1, f - 1) + q(2, f) * q(2, f - 1) + q(3, f) * q(3, f - 1) + q(4, f) * q(4, f - 1) < 0 then
                            for c3 = 1, 4 do
                                if type(rows[c3]) ~= 'table' then local x = rows[c3]; rows[c3] = {}; for f2 = 1, fr do rows[c3][f2] = x end end
                                rows[c3][f] = -rows[c3][f]
                            end
                        end
                    end
                end
                for k = 2, #l do                     -- (where one ends and the next begins somewhere else: over in half a second, not at once)
                    local last, long = at[k], math.min(8, l[k].fr - 1)
                    local side = 0                   -- (a turn can be told with either sign: the one it goes on with)
                    for c4 = 1, 4 do
                        local w = rows[c4]
                        side = side + (type(w) == 'table' and w[last + 1] or w) * (l[k - 1].bones[i] and row(l[k - 1].bones[i], c4, l[k - 1].fr - 1) or stand[i] and row(stand[i], c4, 0) or c4 == 4 and 1 or 0)
                    end
                    side = side < 0 and -1 or 1
                    for c3 = 1, 10 do
                        local v = rows[c3]
                        if type(v) == 'table' then
                            local by = l[k - 1].bones[i] and row(l[k - 1].bones[i], c3, l[k - 1].fr - 1) or stand[i] and row(stand[i], c3, 0)
                            if by then
                                if c3 < 5 then by = by * side end
                                for f = 0, long - 1 do local t = (f + 1) / (long + 1); t = t * t * (3 - 2 * t); v[last + f + 1] = by + (v[last + f + 1] - by) * t end
                            end
                        end
                    end
                end
                out.bones[i] = rows
            end
        end
        return out
    end
    -- An emote for a race: its file as a move of a monster's | nil, why; how long it takes (seconds); and {list, long, motions, name} for a
    -- player's emote file
    function M.make(e, r)
        if e.own then
            local l, t = {}, 0
            for k, q in ipairs(e.own) do l[k] = line(q[1], q[3] or 120, k == 1 and 10 or 0, k == #e.own and 30 or 0, q[2]); t = t + (q[3] or 120) end
            return HEAD .. list_of(l, t) .. TAIL, t / 60, {list = l, long = t, motions = '', name = e.own[1][1]}
        end
        local by = e.by[1]
        for _, q in ipairs(e.by) do if q[1] == r then by = q; break end end
        local G, R = clips(by[2]), M.RACES[r]
        local me2, P = body(r), by[1] ~= r and body(by[1]) or nil
        if not me2 or by[1] ~= r and not P then return nil, 'the game\'s file of the body isn\'t what it was' end
        local clip, home = {}, nil
        for k = 1, 3 do
            local name = ({by[3] or false, by[4] or false, by[6] or false})[k]
            if name then
                if not G[name] then return nil, 'the scene isn\'t what it was (a game update?)' end
                local g = evenly(motion(G[name]))
                if P then
                    if not home then local w = E.F.posed(P.D, g, 0)[M.RACES[by[1]].body[1]]; local h = P.W[M.RACES[by[1]].body[1]]; home = {w[5] - h[5], 0, w[7] - h[7]} end
                    g = onto(r, by[1], g, home)
                end
                clip[k] = g
            end
        end
        local rest = (clip[1] and clip[1].fr or 0) + (clip[3] and clip[3].fr or 0)
        local times = math.max(1, math.min(by[5], math.floor((M.LONG - rest) / math.max(1, clip[2].fr - 1))))
        local l = {}
        if clip[1] then l[1] = clip[1] end
        for _ = 1, times do l[#l + 1] = clip[2] end
        if clip[3] then l[#l + 1] = clip[3] end
        local g = joined(l, me2.stand.bones, R.n)
        local name = 'z' .. M.code(e, r)
        local low, hang, up, seen = {}, {}, {}, {}
        for _, i in ipairs(R.low) do seen[i] = true; if g.bones[i] then low[#low + 1] = i end end
        for _, i in ipairs(R.hang) do seen[i] = true; if g.bones[i] then hang[#hang + 1] = i end end
        for i = 0, R.n - 1 do if not seen[i] and g.bones[i] then up[#up + 1] = i end end
        local motions = write(name .. '0', g, low) .. write(name .. '1', g, up) .. (#hang > 0 and write(name .. '2', g, hang) or '')
        local ticks = (g.fr - 1) * 4
        local lines = {line(name, ticks, 15, 20, 1)}
        return HEAD .. list_of(lines, ticks) .. motions .. TAIL, ticks / 60, {list = lines, long = ticks, motions = motions, name = name}
    end

    ------------------------------------------------------------------------ where they go, and doing them
    -- The game keeps rows of numbers for moves with only a placeholder behind (48 bytes): the emotes take turns in those. Which ones is looked
    -- up in the game's own files, always in the same order, so all your windows come to the same. The first ones belong to Odin on foot
    M.ROOM = {first = 2100, last = 3315, want = 40, empty = 48}
    local function slash(p) return ((p or ''):gsub('\\', '/'):gsub('/+$', '')) end
    function M.slots()                               -- {{number, path from the game's folder}}
        if M.places then return M.places end
        local root, T, l = slash(windower.ffxi_path) .. '/', {}, {}
        for k = 1, 9 do
            local dir, no = k == 1 and '' or 'ROM' .. k .. '/', k == 1 and '' or k
            local v, f = io.open(root .. dir .. 'VTABLE' .. no .. '.DAT', 'rb'), io.open(root .. dir .. 'FTABLE' .. no .. '.DAT', 'rb')
            if v and f then T[k] = {v:read('*a'), f:read('*a'), dir == '' and 'ROM/' or dir} end
            if v then v:close() end
            if f then f:close() end
        end
        local names, taken, room = E.monsters().names or {}, 0, E.MOVE_ROOM
        local odin = #(E.FLOAT_MOVES[1414] or {})
        local mine = {}
        local function small(a)
            local i = E.move_file(a)
            for k, t in pairs(T) do
                if i and t[1]:byte(i + 1) == k and #t[2] >= i * 2 + 2 then
                    local v = t[2]:byte(i * 2 + 1) + t[2]:byte(i * 2 + 2) * 256
                    local p = t[3] .. math.floor(v / 128) .. '/' .. v % 128 .. '.DAT'
                    local f = io.open(root .. p, 'rb')
                    local size = f and f:seek('end')
                    if f then f:close() end
                    return size, '/' .. p
                end
            end
        end
        for a = room[1], room[2] do                  -- (his: as E.float_list picks them)
            if taken >= odin then break end
            local size = not names[a] and small(a)
            if size and size <= room[3] then mine[a] = true; taken = taken + 1 end
        end
        local seen = {}
        for a = M.ROOM.last, M.ROOM.first, -1 do
            if #l >= M.ROOM.want then break end
            if not names[a] and not mine[a] then
                local size, p = small(a)
                if size == M.ROOM.empty and not seen[p] then seen[p] = true; l[#l + 1] = {a, p} end
            end
        end
        M.places = l
        return l
    end
    local ORDER = {HM = 0, HF = 1, EM = 2, EF = 3, TT = 4, MI = 5, GA = 6}
    function M.slot(e, r) local l = M.slots(); return l[(e.no - 1 + (ORDER[r] or 0) * 11) % #l + 1] end
    local function dirs(rel)
        local dir = E.F.root()
        local function back(d) return (d:gsub('/', '\\')) end
        pcall(windower.create_dir, back(E.F.pivot() .. 'data')); pcall(windower.create_dir, back(E.F.pivot() .. 'data/DATs')); pcall(windower.create_dir, back(dir))
        for part in rel:match('^(.*)/[^/]+$'):gmatch('[^/]+') do dir = dir .. '/' .. part; pcall(windower.create_dir, back(dir)) end
    end
    local function same(path, d) local f = io.open(path, 'rb'); if not f then return false end local s = f:read('*a'); f:close(); return s == d end
    local function save(rel, d)                      -- written beside it first, then put in its place: nobody reads half a file
        local path = E.F.root() .. rel
        if same(path, d) then return true end
        dirs(rel)
        local mine = path .. '.' .. (c.me() or 'x')
        local f = io.open(mine, 'wb')
        if not f then return false end
        f:write(d); f:close()
        os.remove(path)
        if not os.rename(mine, path) then
            os.remove(mine)
            if not same(path, d) then f = io.open(path, 'wb'); if not f then return false end f:write(d); f:close() end
        end
        return true
    end
    -- (0.82.5) Somebody in a player's body doesn't do a monster's move. Players have their emotes in files of their own for each race, eight to
    -- a file. The game reads such a file once and keeps it, so each of ours has a place that stays its own, and no real emote loses its
    -- motion: four of /dance's file, whose motions are the face alone, and what comes after the notes of /bell, which picks its motion by the note
    -- (6 to 30; the first in the 13th file) and has nothing behind them but the empty places in the files of the job emotes
    -- FIRST: where each race's emote files begin, by the number of the race. AT: {emote, note, which file, its place in it}
    M.FIRST = {10056, 13232, 16408, 19584, 22760, 22984, 26160, 29336}
    M.AT = {{31, 0, 4, 1}, {30, 0, 4, 0}, {34, 0, 4, 4}, {35, 0, 4, 5}}
    for em = 1, 7 do M.AT[#M.AT + 1] = {73, 6 + 24 + em, 16, em} end
    for f = 17, 20 do for em = 2, 7 do M.AT[#M.AT + 1] = {73, 6 + (f - 13) * 8 + em, f, em} end end
    M.FILES = {4, 16, 17, 18, 19, 20}
    M.TRY = {73, 6, 13, 0}                           -- (for //dup emote test alone: the place of a real note)
    local ORDER2 = {'kneel', 'think', 'sit', 'laugh', 'salute'}
    do
        local n = 0
        for _, k in ipairs(ORDER2) do n = n + 1; M.NUMBER[k].at = M.AT[n] end
        for _, e in ipairs(M.LIST) do if not e.at then n = n + 1; e.at = M.AT[n] end end
        M.STAND = {name = 'Stand', key = 'stand', no = 70, own = {{'idl', 1, 30}}, at = M.AT[#M.AT]}      -- (the usual stance, once, which ends what they were doing)
    end
    local function inside(p) return p and slash(p):sub(#slash(windower.ffxi_path) + 1) end
    function M.with(d, l)                            -- an emote file with these in it: {{place, what M.make gave}} | nil
        local P, out, new = E.F.parts(d), {}, {}
        if not P or #P < 3 or P[1].kind ~= 1 or P[#P].kind ~= 0 then return nil end
        for _, q in ipairs(l) do new['em0' .. q[1]] = q[2] end
        for i, q in ipairs(P) do
            local x = q.kind == 7 and new[q.name]
            if i == #P then
                for name, y in pairs(new) do out[#out + 1] = list_of(y.list, y.long, name) end      -- (places the file didn't have yet)
                for _, y in ipairs(l) do out[#out + 1] = y[2].motions end
            end
            if x then new[q.name] = nil; out[#out + 1] = list_of(x.list, x.long, q.name) else out[#out + 1] = d:sub(q.from, q.to) end
        end
        return table.concat(out)
    end
    local function emote_message(m, number, note)
        return string.char(0x5A, 28, 0, 0) .. le(m.id, 4) .. le(0, 4) .. le(m.index or 0, 2) .. le(0, 2) .. le(number, 2) .. le(note, 2) .. le(0, 2) .. string.char(2, 0) .. ('\0'):rep(32)
    end
    local good = {}
    function M.file_for(race, f)                     -- the emote file f of a race with all of ours in it, made once and kept | nil, why
        local i = M.FIRST[race] + f
        if good[i] then return good[i] end
        local rel = inside(E.file_no(i))
        if not rel then return nil, 'The game\'s emote file wasn\'t found.' end
        local l, r = {}, M.OF[race]
        for _, e in ipairs(M.LIST) do if e.at[3] == f then l[#l + 1] = e end end
        if M.STAND.at[3] == f then l[#l + 1] = M.STAND end
        if f == M.TRY[3] then l = {M.NUMBER.despair} end
        local h = io.open(E.F.root() .. rel, 'rb')
        local d = h and h:read('*a') or ''
        if h then h:close() end
        local all = #d > 0
        for _, e in ipairs(l) do if not e.own and not d:find('z' .. M.code(e, r) .. '0', 1, true) then all = false end end
        if f == M.STAND.at[3] and not d:find('idl?', 1, true) then all = false end
        if not all then
            local x = {}
            for _, e in ipairs(l) do
                local made, long, y = M.make(e, r)
                if not made then return nil, e.name .. ' can\'t be made: ' .. tostring(long) .. '.' end
                x[#x + 1] = {f == M.TRY[3] and M.TRY[4] or e.at[4], y}
            end
            local was = file(i)
            local new = was and M.with(was, x)
            if not new then return nil, 'The game\'s emote file isn\'t what it was (a game update?).' end
            if not save(rel, new) then return nil, 'A file couldn\'t be written in XIPivot\'s folder.' end
        end
        good[i] = rel
        return rel
    end
    local function note_down(...)                    -- data/emotes_log_<name>.txt: what was done, to find out why nothing was seen
        local f = io.open(windower.addon_path .. 'data/emotes_log_' .. (c.me() or 'x') .. '.txt', 'a')
        if f then f:write(os.date('%H:%M:%S  ') .. string.format(...) .. '\n'); f:close() end
    end
    local function nearest(id)                       -- a monster, NPC or trust close by: some moves of monsters aren't played on oneself
        local from, best, far = windower.ffxi.get_mob_by_id(id), nil, 50 * 50
        for _, m in pairs(from and from.x and windower.ffxi.get_mob_array() or {}) do
            if m.id and m.id ~= id and m.valid_target and m.hpp ~= 0 and m.x and (m.spawn_type == 16 or m.spawn_type == 2 or m.spawn_type == 14) and (m.name or '') ~= '' then
                local d = (m.x - from.x) ^ 2 + (m.y - from.y) ^ 2
                if d < far then best, far = m, d end
            end
        end
        return best
    end
    function M.close() end
    -- XIPivot looks at our folder when it's told to, so there's a file under every number beforehand, and it's told once in each game
    local function begun() return os.time() - os.clock() end
    local function note() return windower.addon_path .. 'data/emotes_' .. (c.me() or 'x') .. '.txt' end
    function M.ready()                               -- 0: go ahead | seconds to wait | nil, why
        if not E.F or not E.F.has_pivot() then return nil, 'Emotes need the XIPivot addon (the motions go in its folder, the game\'s own files stay as they are): github.com/HealsCodes/XIPivot' end
        local l = M.slots()
        if #l < 8 then return nil, 'No room for emotes: the game\'s files aren\'t what they were.' end
        if not M.told then
            local f = io.open(note(), 'rb')
            local s = f and f:read('*a') or ''
            if f then f:close() end
            local b, n = s:match('^(%d+) (%d+)$')
            local ok, count = b and math.abs(tonumber(b) - begun()) <= 5, 0
            local all = {}
            for _, q in ipairs(l) do all[#all + 1] = {q[2]} end
            for race = 1, 8 do
                for _, k in ipairs({4, 13, 16, 17, 18, 19, 20}) do local i = M.FIRST[race] + k; all[#all + 1] = {inside(E.file_no(i)), i} end
                for _, k in ipairs({2, 3}) do        -- (0.82.1 to 0.82.4 borrowed these for a moment: as the game has them)
                    local i = M.FIRST[race] + k
                    local rel = inside(E.file_no(i))
                    local h = rel and io.open(E.F.root() .. rel, 'rb')
                    if h then h:close(); if file(i) then save(rel, file(i)) end end
                end
            end
            ok = ok and tonumber(n) == #all
            count = #all
            for _, q in ipairs(all) do
                local g = q[1] and io.open(E.F.root() .. q[1], 'rb')
                local there = g ~= nil
                if g then g:close() end
                if not there then ok = false end
                if q[1] and not there then if not save(q[1], q[2] and file(q[2]) or HEAD .. list_of({}, 0) .. TAIL) then return nil, 'A file couldn\'t be written in XIPivot\'s folder.' end end
            end
            kept = {}
            M.told = true
            if not ok then
                pcall(E.F.load)
                E.F.told = true; E.F.refresh(true)
                M.wait = os.clock() + 1.5
                f = io.open(note(), 'wb')
                if f then f:write(('%d %d'):format(begun(), count)); f:close() end
            end
        end
        return math.max(0, (M.wait or 0) - os.clock())
    end
    local like = {}
    function M.race_of(n)                            -- a model that is built on a player's bones (many alter egos and people): which race
        if like[n] == nil then
            like[n] = false
            local p = E.F.path(n)
            p = p ~= '' and slash(windower.ffxi_path) .. p or E.file_no(n < 1500 and 1300 + n or n < 3000 and 50295 + n or n < 3500 and 96907 + n or 98239 + n)
            local D = p and E.F.bones(p)
            for r, R in pairs(D and M.RACES or {}) do
                local X = D.n == R.n and body(r)
                if X then
                    local eq = true
                    for i = 1, D.n - 1 do if D[i][1] ~= X.D[i][1] then eq = false; break end end
                    if eq then like[n] = r end
                end
            end
        end
        return like[n] or nil
    end
    function M.who(m)                                -- somebody on the screen -> their race as they look here, nil: a body of its own; and the monster
        local t = E.trusts[m.id]
        local n
        if t then n = E.trust_look(t) else n = c.beast_now(m.name) end
        if not n and not (m.race and M.OF[m.race]) then n = m.models and m.models[1] end
        if n then return n > 0 and M.race_of(n) or nil, n end
        return M.OF[m.race]
    end
    local function shown(m, e, later, place)         -- here, in this window. place: another one than its own (the test)
        local wait, why = M.ready()
        if not wait then return nil, why end
        local r, n = M.who(m)
        if not e.own and not r then return nil, 'This body has no such motions. What every body can do: //dup emote play dead' end
        local id, name = m.id, m.name
        local player = not n and not E.trusts[id] and m.race and M.OF[m.race] and m.race
        local rel, d, long, s, bad
        if player then
            if not e.at then return nil, 'That one is for monsters.' end
            place = place or e.at
            local ok
            ok, rel, bad = pcall(M.file_for, player, place[3])
            if not ok then rel, bad = nil, 'Something in the game\'s files couldn\'t be read (' .. tostring(rel):gsub('^.-:%d+: ', '') .. ').' end
            if not rel then return nil, bad end
            M.took = M.took or {}
            long = M.took[e.key .. r]
            if not long then local _, t = M.make(e, r); long = t or 5; M.took[e.key .. r] = long end
        else
            local ok
            ok, d, long = pcall(M.make, e, r)
            if not ok then d, long = nil, 'something in the game\'s files couldn\'t be read (' .. tostring(d):gsub('^.-:%d+: ', '') .. ')' end
            if not d then return nil, e.name .. ' can\'t be made: ' .. tostring(long) .. '.' end
            s = M.slot(e, e.own and 'HM' or r)
        end
        kept = {}
        wait = wait + (later or 0)
        local function go()
            local now = windower.ffxi.get_mob_by_id(id)
            if not c.st() or not now or now.name ~= name then return note_down('%s: %s is not here', e.name, tostring(name)) end
            local ok = rel and true or save(s[2], d)
            local near = not rel and nearest(id)
            note_down('%s on %s: zone %s, race %s, monster %s, status %s, file %s%s, %s, waited %.1f', e.name, name == c.me() and 'me' or 'another', tostring((windower.ffxi.get_info() or {}).zone), tostring(m.race), tostring(n), tostring(now.status),
                rel or s[2], ok and '' or ' NOT WRITTEN', rel and ('emote %d note %d'):format(place[1], place[2]) or ('move %d at %s'):format(s[1], near and near.id or 'self'), wait)
            if not ok then return end
            if rel then return windower.packets.inject_incoming(0x05A, emote_message(now, place[1], place[2])) end
            E.P.act(id, 11, 1, 2, s[1], near and near.id or nil)
        end
        if wait > 0 then coroutine.schedule(go, wait) else go() end
        return true, long
    end
    function M.find(text)
        local s = (text or ''):lower():gsub('%W', '')
        if s == '' then return nil end
        if M.NUMBER[s] then return M.NUMBER[s] end
        for _, l in ipairs({M.LIST, M.OWN}) do for _, e in ipairs(l) do if e.key:sub(1, #s) == s then return e end end end
        for _, l in ipairs({M.LIST, M.OWN}) do for _, e in ipairs(l) do if e.key:find(s, 1, true) then return e end end end
        return nil
    end
    local function me_now() return windower.ffxi.get_mob_by_target('me') end
    function M.can()                                 -- may you do one now? | nil, why
        local p = windower.ffxi.get_player()
        if not p or not me_now() then return nil, 'Not now.' end
        if p.status == 1 then return nil, 'Not in a fight.' elseif p.status == 2 or p.status == 3 then return nil, 'Not while you\'re down.' elseif p.status ~= 0 then return nil, 'Stand up first.' end
        return true
    end
    function M.random(m)
        local r = M.who(m)
        local l = r and M.LIST or M.OWN
        local k = math.random(#l)
        if #l > 1 and l[k] == M.last then k = k % #l + 1 end
        return l[k]
    end
    function M.play(e, quiet)                        -- you do it, in all your windows
        local ok, why = M.can()
        if not ok then return quiet or msg(why) end
        local m = me_now()
        e = e or M.random(m)
        local done, long = shown(m, e, 0.3)          -- (not while the game is still busy with the line you typed)
        if not done then return quiet or msg(long) end
        M.last = e
        if c.st().share then c.say('emote', m.id, e.key) end
        if not quiet then msg(('%s, about %d seconds. //dup emote stop ends it.'):format(e.name, long + 0.5)) end
    end
    local function halt(m)
        local _, n = M.who(m)
        if n or E.trusts[m.id] or not (m.race and M.OF[m.race]) then return E.reset(m.id) end
        shown(m, M.STAND)
    end
    function M.stop() local m = me_now(); if m then halt(m); if c.st().share then c.say('emote', m.id, 'stop') end end end
    function M.heard(f)                              -- another window of yours: somebody does one | everybody, please
        if f[2] == 'emoteall' then
            if f[3] == 'stop' then return M.stop() end
            return M.play(M.NUMBER[f[3]], true)
        end
        local m = windower.ffxi.get_mob_by_id(tonumber(f[3]) or 0)
        if not m or not m.name or m.name == c.me() then return end
        if f[4] == 'stop' then return halt(m) end
        local e = M.NUMBER[f[4]]
        if e then shown(m, e, 0.15) end
    end
    -- //dup emote test: every way there is, one after the other, each with an emote of its own, so it can be told which ones work
    function M.test()
        local m = me_now()
        local ok, why = M.can()
        if not ok or not m then return msg(why or 'Not now.') end
        local _, n = M.who(m)
        local list
        if n and not M.race_of(n) then list = {{'playdead'}} elseif n then list = {{'kneel'}, {'salute'}}
        else list = {{'kneel'}, {'think'}, {'sit'}, {'laugh'}, {'salute'}, {'whisper'}, {'despair', M.TRY}} end
        note_down('--- test, zone %s', tostring((windower.ffxi.get_info() or {}).zone))
        msg(('Emote test: %d emotes, 14 seconds each. Watch which names you really see on yourself.'):format(#list))
        for k, q in ipairs(list) do
            coroutine.schedule(function()
                local now = me_now()
                local e = M.NUMBER[q[1]]
                if not c.st() or not now or now.id ~= m.id then return end
                msg(('Test %d of %d: %s'):format(k, #list, e.name))
                local done, no = shown(now, e, nil, q[2])
                if not done then note_down('%d: %s', k, tostring(no)); msg(k .. ': ' .. tostring(no)) end
            end, 1 + (k - 1) * 14)
        end
        coroutine.schedule(function() if c.st() then msg('Emote test done. Which names did you see?') end end, 1 + #list * 14)
    end
    function M.command(a, i)
        local cmd = (a[i] or ''):lower()
        local all = cmd == 'all' or cmd == 'everyone' or cmd == 'party'
        if all then i = i + 1; cmd = (a[i] or ''):lower() end
        if cmd == '' and not all or cmd == 'list' then
            local l = {}
            for _, x in ipairs({M.LIST, M.OWN}) do for _, e in ipairs(x) do l[#l + 1] = e.name end end
            msg('Emotes from the cutscenes: ' .. table.concat(l, ', ') .. '.')
            return msg('//dup emote <name> | random | stop | all <name>     (all: every one of your characters)')
        end
        if cmd == 'test' then return M.test() end
        if cmd == 'stop' then M.stop(); if all then c.say('emoteall', 'stop') end return end
        local e
        if cmd ~= '' and cmd ~= 'random' then
            e = M.find(table.concat(a, ' ', i))
            if not e then return msg('No emote is called that. //dup emote names them.') end
        end
        if all then c.say('emoteall', e and e.key or '') end
        M.play(e)
    end
    return M
end

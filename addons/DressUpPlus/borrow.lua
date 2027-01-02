-- borrow.lua - the lights and sounds of any weapon skill, spell, ability or monster's move, lent to a move of your own.
-- The game keeps what such a move shows in a file with a script: which motion, light and sound starts when. That script is read here. Lent out,
-- the motions in it are taken out, the ones of your own move are put in, and both are set so that the blow and the lights meet. It's saved
-- under a number the game has no move for, in the XIPivot overlay (as the poses and Odin 2's moves are): the game's folder is never written to,
-- nothing goes to the server, and only your own windows see it. Made from your own copy of the game, when you ask for it.
return function(E, c)                            -- c: st(), me(), msg, say, with_bits, beast_now
    local B = {lent = {}, body = {}, known = nil, ws_of = {}, KINDS = {'ws', 'spell', 'ja', 'mob'}, ROOM = {3111, 3315}}
    E.B = B
    local st, me, msg = c.st, c.me, c.msg
    local VER, DIR = 1, windower.addon_path .. 'data/borrowed/'
    local char, byte, floor = string.char, string.byte, math.floor
    local function u16(s, i) local a, b = byte(s, i, i + 1); return b and a + b * 256 or 0 end
    local function u32(s, i) local a, b, d, e = byte(s, i, i + 3); return e and a + b * 256 + d * 65536 + e * 16777216 or 0 end
    local function p16(v) v = math.max(0, math.min(65535, floor(v + 0.5))); return char(v % 256, floor(v / 256)) end
    local function p32(v) return char(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216) % 256) end

    ------------------------------------------------------------------ reading
    local WS = {33227, 33995, 34763, 35531, 36299, 36299, 37067, 37835}      -- where the weapon skills of each race begin
    local function slurp(p) local f = p and io.open(p, 'rb'); local d = f and f:read('*a'); if f then f:close() end return d end
    function B.race()                            -- of the body you're seen with (1 to 8), for people
        local ok, t = pcall(E.numbers, me(), (st() and st().on and st().looks[me()]) or nil)
        local r = ok and type(t) == 'table' and tonumber(t[1]) or 0
        return r >= 1 and r <= 8 and r or nil      -- (nil: not known yet, right after logging in)
    end
    function B.file(kind, a, race)               -- the file's place | nil
        local i = kind == 'ws' and WS[race or 1] + a or kind == 'spell' and 2800 + a or kind == 'ja' and 4412 + a or kind == 'mob' and E.move_file(a) or nil
        return i and E.file_no(i) or nil
    end
    function B.parts(d)                          -- {name, kind, from, to} of each part (counted from 1) | nil
        local l, at = {}, 1
        while at + 15 <= #d do
            local v = u32(d, at + 4)
            local long = floor(v / 128) % 524288 * 16
            if long < 16 or at + long - 1 > #d then return nil end
            l[#l + 1] = {name = d:sub(at, at + 3), kind = v % 128, from = at, to = at + long - 1}
            at = at + long
        end
        return #l > 0 and l or nil
    end
    local NAMED = {[2] = true, [3] = true, [5] = true, [9] = true, [0x0A] = true, [0x0B] = true, [0x1E] = true, [0x27] = true, [0x2C] = true, [0x2D] = true, [0x3B] = true, [0x3C] = true, [0x53] = true, [0x57] = true, [0x60] = true, [0x4A] = true}
    function B.steps(d, p)                       -- the lines of one script: {t (1/60 s), long, code, at, words, name}
        local l, at, now = {}, p.from + u32(d, p.from + 36), 0
        while at + 3 <= p.to do
            local code, words = byte(d, at), u16(d, at + 1) % 32
            if words == 0 then break end
            local wait, long = 0, 0
            if words > 1 then wait, long = u16(d, at + 4), u16(d, at + 6) end
            l[#l + 1] = {now, long, code, at, words, NAMED[code] and words > 2 and d:sub(at + 8, at + 11) or nil}
            if code == 0 then break end
            if code ~= 1 then now = now + wait end
            at = at + words * 4
        end
        return l
    end
    function B.scripts(d, P)                     -- name -> its part (the first of that name)
        local s = {}
        for _, p in ipairs(P) do if p.kind == 7 and not s[p.name] then s[p.name] = p end end
        return s
    end
    function B.flat(d, s, name, at, out, deep)   -- everything a script starts, with what the scripts it calls start, in one list
        out, deep = out or {}, deep or 0
        local p = s[name]
        if not p or deep > 8 or #out > 2000 then return out end
        for _, q in ipairs(B.steps(d, p)) do
            local t = at + q[1]
            if (q[3] == 3 or q[3] == 9 or q[3] == 0x3B or q[3] == 0x3C or q[3] == 0x57 or q[3] == 0x0A and q[5] < 8) and q[6] and s[q[6]] and q[6] ~= name then
                out[#out + 1] = {t, q[2], q[3], q[4], q[5], q[6], deep}
                B.flat(d, s, q[6], t, out, deep + 1)
            else                                 -- (a script with an either-or has the same twice, a moment apart: it counts once)
                local k = (q[3] == 5 or q[3] == 2 or q[3] == 0x2C) and q[6] and q[3] .. q[6]
                if not k or not out[k] or math.abs(out[k] - t) > 4 then out[#out + 1] = {t, q[2], q[3], q[4], q[5], q[6], deep}; if k then out[k] = t end end
            end
        end
        return out
    end
    local function contact(l)                    -- when it hits: the target flinches, else the sound at the target, else its damage number
        for _, want in ipairs({{[0x25] = true}, {[0x0B] = true, [0x53] = true}}) do
            local t
            for _, q in ipairs(l) do if want[q[3]] then t = math.min(t or q[1], q[1]) end end
            if t then return t, true end
        end
        for _, q in ipairs(l) do if q[6] == 'mdam' or q[6] == 'dada' then return q[1], false end end
        return nil
    end
    local function ending(l) local t = 0; for _, q in ipairs(l) do t = math.max(t, q[1] + (q[3] == 1 and 0 or q[3] == 5 and q[2] or q[3] == 2 and math.min(q[2], 300) or 0)) end return t end
    function B.look(kind, a, race)               -- what it plays and when, for the window: {long, hit, lanes = {moves, lights, sounds, target}}
        local d = slurp(B.file(kind, a, race))
        local P = d and B.parts(d)
        if not P then return nil end
        local l = B.flat(d, B.scripts(d, P), 'main', 0)
        if #l == 0 then return nil end
        local o = {long = ending(l), hit = contact(l), lanes = {{}, {}, {}, {}}, size = #d, lights = 0}
        for _, q in ipairs(l) do
            local k = q[3] == 5 and 1 or q[3] == 2 and 2 or (q[3] == 0x0A or q[3] == 0x0B or q[3] == 0x53 or q[3] == 0x60 or q[3] == 0x4A) and q[5] >= 8 and 3 or (q[3] == 0x25 or q[3] == 0x2A or q[3] == 0x5E or q[3] == 0xBF or q[3] == 0x23) and 4 or nil
            if k then
                table.insert(o.lanes[k], {q[1], k == 3 and 6 or k == 4 and q[3] ~= 0x2A and 12 or math.max(4, q[2])})
                if k == 2 then o.lights = o.lights + 1 end
            end
        end
        for _, t in ipairs(o.lanes) do table.sort(t, function(x, y) return x[1] < y[1] end); for _, q in ipairs(t) do o.long = math.max(o.long, math.min(q[1] + q[2], o.long + 1)) end end
        o.long = math.max(o.long, 30)
        return o
    end

    ------------------------------------------------------------------ your own move, whose motions it gets
    -- with: 'swing:3' a normal attack of the body | 'mob:1234' one of its special moves | 'ws:42' a weapon skill, for people | 'none'
    local function motion_of(with, n, race)      -- -> {steps = {t, raw line}, hit, long, extra = parts to take along} | nil, why
        local kind, a = with:match('^(%a+):?(%d*)$')
        a = tonumber(a)
        if kind == 'none' then return {steps = {}, hit = 0, long = 0, extra = ''} end
        local d, start
        if kind == 'swing' then
            local p = n and E.file_of(n)
            local over = p and E.F and E.F.files and E.F.files[n] and E.F.root() .. E.F.files[n]      -- (one DressUpPlus made or taught: as it is now)
            d, start = slurp(over) or slurp(p), 'ati' .. a
        elseif kind == 'ws' then d, start = slurp(B.file('ws', a, race)), 'main'
        else
            local p = B.file('mob', a)
            local rel = p and p:sub(#((windower.ffxi_path or ''):gsub('[/\\]+$', '')) + 1)
            d, start = E.F and rel and slurp(E.F.root() .. rel) or slurp(p), 'main'
        end
        local P = d and B.parts(d)
        if not P then return nil, 'its file couldn\'t be read' end
        local s = B.scripts(d, P)
        if kind == 'swing' and not s[start] then start = s['atk' .. a] and 'atk' .. a or s.atk0 and 'atk0' or nil end
        local l = start and B.flat(d, s, start, 0) or {}
        local o, inside = {steps = {}, long = 0}, {}
        for _, q in ipairs(l) do
            if kind == 'ws' then                 -- (how it begins: held in place, in the fight. And each time it hits)
                o.holds, o.hits = o.holds or {}, o.hits or {}
                if q[7] == 0 and (q[3] == 0x20 or q[3] == 0x59 or q[3] == 0x2E or q[3] == 0x2F) then table.insert(o.holds, {q[1], d:sub(q[4], q[4] + q[5] * 4 - 1)}) end
                if q[3] == 0x25 then table.insert(o.hits, q[1]) end
            end
            if q[3] == 5 or q[3] == 0x2C and q[5] == 22 then
                o.steps[#o.steps + 1] = {q[1], d:sub(q[4], q[4] + q[5] * 4 - 1)}
                inside[q[6]:sub(1, 3)] = true
                if q[3] == 5 then o.long = math.max(o.long, q[1] + q[2]) end
            end
        end
        if #o.steps == 0 and kind == 'swing' then    -- (no script of its own: the motion alone)
            o.long = 60
            o.steps[1] = {0, '\5\10\0\0\0\0\60\0at' .. a .. '?\0\0\0\0\0\0\128\63\0\0\128\63\8\0\0\0\8\0\1\0\0\0\0\0\0\0\0\0'}
        end
        if #o.steps == 0 then return nil, 'it has no motion' end
        o.hit = contact(l) or o.long / 2
        local x = {}                             -- (a motion in the move's own file comes along, and the trail its weapon leaves)
        if kind ~= 'swing' then for _, p in ipairs(P) do if (p.kind == 0x2B or p.kind == 0x54) and inside[p.name:sub(1, 3)] then x[#x + 1] = d:sub(p.from, p.to) end end end
        o.extra = table.concat(x)
        if kind == 'ws' then                     -- (the game keeps them in a folder named after the race: so does ours)
            local top, last
            for _, p in ipairs(P) do if p.kind == 1 and not top then top = d:sub(p.from, p.to) elseif p.kind == 0 and not last then last = d:sub(p.from, p.to) end end
            if top and last and #x > 0 then o.extra = top .. o.extra .. last end
            o.skill = true
        end
        return o
    end

    ------------------------------------------------------------------ putting the two together
    -- what is silenced in the borrowed script: its motions and weapon trails, how long you're held still, back to standing, and what
    -- only works with its own weapon (a bow drawn and let go, weapons hidden, another stance, another body)
    local QUIET = {[5] = true, [0x2C] = true, [0x28] = true, [0x59] = true, [7] = true, [0x2E] = true, [0x2F] = true, [0x75] = true, [0x76] = true, [0x77] = true, [0x79] = true, [0x84] = true, [0x89] = true, [0x8C] = true,
        [0x98] = true, [0xA3] = true, [0xA4] = true, [0xA5] = true, [0x6E] = true, [0x7A] = true, [0x0C] = true, [0x0D] = true}
    local function script(name, body, long)
        body = body .. ('\0'):rep((16 - #body % 16) % 16)
        local size = 80 + #body + 16
        return name .. p32(7 + size / 16 * 128) .. ('\0'):rep(24) .. p32(0x40) .. p32(0x50) .. p32(size - 16) .. p32(long) .. ('\0'):rep(16) .. p32(1) .. ('\0'):rep(12) .. body .. '\0\1' .. ('\0'):rep(14)
    end
    -- For a weapon skill a line that has to go is taken out altogether, and the line before it waits as long as it did. Besides the above also what
    -- a spell holds its result with (0x20, 0x56) and the switch for playing it on each of several targets (0x31, 0x32): of the game's own weapon skills
    -- that hold the way ours does (0x20 in the main script), not one has any of these in it. With them the blow's result comes in the middle of the swing
    local OUT = {[0x20] = true, [0x56] = true, [0x31] = true, [0x32] = true}
    local function skill_script(steps, part, from, cast)
        local l, first, last = {}, nil, nil
        for _, q in ipairs(steps) do
            local i = q[4] - from + 1
            local raw = part:sub(i, i + q[5] * 4 - 1)
            first, last = first or i, i + q[5] * 4
            local wait = q[5] > 1 and raw:byte(5) + raw:byte(6) * 256 or 0
            if #l > 0 and q[3] ~= 0 and (QUIET[q[3]] or OUT[q[3]] or cast(q)) then l[#l].wait = l[#l].wait + wait
            else l[#l + 1] = {raw = raw, wait = wait} end
        end
        if not first then return part end
        local t = {}
        for k, q in ipairs(l) do t[k] = #q.raw > 4 and q.raw:sub(1, 4) .. p16(math.min(65535, q.wait)) .. q.raw:sub(7) or q.raw end
        local body = table.concat(t)
        return part:sub(1, first - 1) .. body .. ('\0'):rep(last - first - #body) .. part:sub(last)
    end
    function B.join(d, m)                        -- d: the borrowed file, m: motion_of. The new file, seconds | nil, why
        local P = B.parts(d)
        local s = P and B.scripts(d, P)
        if not s or not s.main then return nil, 'its script couldn\'t be read' end
        local inner = 'bor0'
        for i = 0, 9 do inner = 'bor' .. i; if not s[inner] then break end end
        local l = B.flat(d, s, 'main', 0)
        local hit = contact(l) or 0
        local late, early = math.max(0, m.hit - hit), math.max(0, hit - m.hit)      -- (the lights wait for your blow, or your blow for the lights)
        if #m.steps == 0 then late, early = 0, 0 end
        if m.skill then
            -- The swing begins at once, always: when the blow ends the fight, you're told so the same moment, and a swing that hasn't begun by then
            -- never does (you put your weapon away instead). So it's the lights that fit in: with the first hit they can still be in time for
            late, early = 0, 0
            table.sort(m.hits)
            for _, t in ipairs(#m.hits > 0 and m.hits or {m.hit}) do if t >= hit then late = t - hit; break end end
        end
        local long = math.max(late + ending(l), early + m.long) + 10
        -- the new main: still, the motions, and the borrowed script when it's time for it
        local ev = {{late, '\3\4\0\0\0\0\0\0' .. inner .. '\0\0\0\0', 1}}
        for _, q in ipairs(m.steps) do ev[#ev + 1] = {early + q[1], q[2], 0} end
        if m.long > 0 and not m.skill then
            local held = p16(early + m.long)
            for _, code in ipairs({0x59, 0x2E, 0x2F}) do ev[#ev + 1] = {0, char(code, 2, 0, 0) .. '\0\0' .. held, -1} end
            ev[#ev + 1] = {early + m.long, '\40\3\0\0\0\0\0\0\0\0\128\64', 2}
        end
        if m.skill then                          -- what every weapon skill of the game has: how it begins, its damage shown, and the skillchain it makes
            local hurt
            for _, q in ipairs(l) do if q[6] == 'mdam' then hurt = math.max(hurt or 0, q[1]) end end
            local at = late + (hurt or hit + 15)
            if not hurt then ev[#ev + 1] = {at, '\3\4\0\0\0\0\0\0mdam\0\0\0\0', 3} end
            -- held until the swing is over and the damage shows, as long as the game does or longer: what the blow did (the enemy dead, the fight over) waits for it
            local held
            for _, q in ipairs(m.holds) do held = held or q[2]:byte(1) == 0x20 end
            if not held then table.insert(m.holds, {0, '\32\3' .. ('\0'):rep(10)}) end      -- (one that hits all around holds another way)
            for _, q in ipairs(m.holds) do
                local was = q[2]:byte(7) + q[2]:byte(8) * 256
                ev[#ev + 1] = {q[1], q[2]:sub(1, 6) .. p16(math.max(was, m.long - q[1], q[2]:byte(1) == 0x20 and at - q[1] or 0)) .. q[2]:sub(9), -2}
            end
            ev[#ev + 1] = {at + 15, '\3\4\0\0\0\0\0\0proc\0\0\0\0', 3}
            long = math.max(long, at + 65)
        end
        for i, q in ipairs(ev) do q[4] = i end
        table.sort(ev, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end if a[3] ~= b[3] then return a[3] < b[3] end return a[4] < b[4] end)
        local out = {'\1\2\0\0\0\0\0\0'}
        if ev[1][1] > 0 then out[2] = '\50\2\0\0' .. p16(ev[1][1]) .. '\0\0' end
        for i, q in ipairs(ev) do
            local to = ev[i + 1] and ev[i + 1][1] or long
            out[#out + 1] = q[2]:sub(1, 4) .. p16(to - q[1]) .. q[2]:sub(7)
        end
        out[#out + 1] = '\0\2\0\0\0\0\0\0'
        local main = script('main', table.concat(out), long)
        local r = {}
        for _, p in ipairs(P) do
            local part = p.kind ~= 0x2B and p.kind ~= 0x54 and d:sub(p.from, p.to) or nil
            if p.kind == 7 then
                if m.skill then part = skill_script(B.steps(d, p), part, p.from, function(q) return (q[3] == 3 or q[3] == 0x3B or q[3] == 0x3C) and #m.steps > 0 and q[6] and not s[q[6]] and q[6]:find('^sh') end)
                else
                local cut, at, wide = {}, 1, false
                for _, q in ipairs(B.steps(d, p)) do
                    if q[3] == 0x31 then wide = true elseif q[3] == 0x32 then wide = false end
                    local cast = (q[3] == 3 or q[3] == 0x3B or q[3] == 0x3C) and #m.steps > 0 and q[6] and not s[q[6]] and q[6]:find('^sh')      -- (the end of a cast: a movement of the body)
                    if (QUIET[q[3]] or cast) and q[5] > 1 then      -- (it does nothing now, and the next line comes as late as it did)
                        local i = q[4] - p.from + 1
                        cut[#cut + 1] = part:sub(at, i - 1) .. (wide and '\49' or '\50') .. part:sub(i + 1, i + 5) .. ('\0'):rep(q[5] * 4 - 6)
                        at = i + q[5] * 4
                    end
                end
                part = table.concat(cut) .. part:sub(at)
                end
                if p == s.main then part = m.extra .. main .. inner .. part:sub(5) end
            end
            r[#r + 1] = part
        end
        return table.concat(r), long / 60
    end

    ------------------------------------------------------------------ the numbers they're kept under
    -- data/borrowed/<number>.txt says what's in each, so any of your windows can use what another made, and no two take the same one
    function B.pool()                            -- the numbers nobody has a move for: 22 of them, after those Odin 2 takes
        if B.free then return B.free end
        local l, seen, root = {}, {}, ((windower.ffxi_path or ''):gsub('[/\\]+$', ''))
        local function look(from, to, skip)
            for a = from, to do
                local p = not ((E.monsters().names or {})[a] and not B.mine[a] and not (E.F.FLOATS and E.F.FLOATS[1414] and E.F.FLOATS[1414].moves[a])) and E.file_no(E.move_file(a))
                if p and not seen[p] then
                    seen[p] = true
                    local f = io.open(p, 'rb')
                    local long = f and f:seek('end')
                    if f then f:close() end
                    if long and long <= E.MOVE_ROOM[3] then if skip > 0 then skip = skip - 1 else l[#l + 1] = {a, p:sub(#root + 1)} end end
                end
            end
        end
        look(E.MOVE_ROOM[1], E.MOVE_ROOM[2], #(E.FLOAT_MOVES[1414] or {}))
        look(B.ROOM[1], E.MOVE_ROOM[1] - 1, 0)
        B.free = l
        return l
    end
    B.mine = {}                                  -- number -> {key, name, long, of (the body, 0: people), with}
    local function note(a, q)
        B.mine[a] = q
        local zoo = E.monsters()
        zoo.names = zoo.names or {}
        zoo.names[a] = q.name
        E.long[a] = q.long + 0.1
        E.move_kind(0)
        if E.kinds.buff then E.kinds.buff[a] = nil end
    end
    local function read_note(a)
        local s = slurp(DIR .. a .. '.txt')
        local v, key, name, long, of, with, at, kept = (s or ''):match('^(%d+)|([^|\n]*)|([^|\n]*)|([%d%.]+)|(%d+)|([^|\n]*)|(%d+)|(%a*)')
        if tonumber(v or 0) ~= VER then return nil end
        return {key = key, name = name, long = tonumber(long) or 3, of = tonumber(of), with = with, at = tonumber(at), kept = kept == 'kept'}
    end
    local function write_note(a, q)
        local f = io.open(DIR .. a .. '.txt', 'w')
        if not f then return false end
        f:write(('%d|%s|%s|%.2f|%d|%s|%d|%s\n'):format(VER, q.key, (q.name:gsub('[|\n]', ' ')), q.long, q.of, q.with, q.at, q.kept and 'kept' or '')); f:close()
        return true
    end
    function B.load(same)                        -- what was made before, by any of your windows. same: XIPivot knows our folder from before (a reload)
        B.mine, B.heard, B.free, B.lent, B.body, B.tried = {}, {}, nil, {}, {}, nil
        if E.F and E.F.has_pivot() then pcall(B.tidy) end
        for _, f in ipairs(windower.dir_exists(DIR) and windower.get_dir(DIR) or {}) do
            local a = tonumber(f:match('^(%d+)%.txt$'))
            local q = a and read_note(a)
            if q then note(a, q) end
        end
        if not same then return end
        for _, t in pairs(st().opt.borrow or {}) do for _, a in ipairs(t) do B.heard[a] = true end end
    end
    local function folders(rel)
        local F = E.F
        for _, up in ipairs({F.pivot() .. 'data', F.pivot() .. 'data/DATs', F.root()}) do pcall(windower.create_dir, up) end
        local dir = F.root()
        for p in rel:match('^(.*)/[^/]+$'):gmatch('[^/]+') do dir = dir .. '/' .. p; pcall(windower.create_dir, dir) end
    end
    function B.make(kind, a, name, with, n)      -- a number to play | nil, why;   and whether this window has to be told of the file first
        local F = E.F
        if not F or not F.has_pivot() then return nil, 'This needs the XIPivot addon: the new move is shown through it, and the game\'s own files stay as they are.' end
        local race = not n and B.race() or 0
        if not race or not n and race == 0 then return nil, 'One moment, please.' end
        local key = ('%s:%d+%s@%s'):format(kind, a, with, n or 'r' .. race)
        for no, q in pairs(B.mine) do local now = q.key == key and read_note(no); if now and now.key == key then return no, nil, B.hear(no) end end
        local m, why = motion_of(with, n, race)
        if not m then return nil, 'That can\'t be done with this move: ' .. why .. '.' end
        local d = slurp(B.file(kind, a, kind == 'ws' and (n and 1 or race) or nil))
        if not d then return nil, 'The game has no file for that.' end
        local out, long = B.join(d, m)
        if not out then return nil, name .. ': ' .. long .. '.' end
        local no, rel, old
        for _, q in ipairs(B.pool()) do
            local other = read_note(q[1])        -- (what's there now: another window may have taken it meanwhile)
            if not other then no, rel, old = q[1], q[2], nil; break end
            if other.key == key then note(q[1], other); B.heard[q[1]] = nil; return q[1], nil, B.hear(q[1]) end
            if not other.kept and (not old or other.at < old) then no, rel, old = q[1], q[2], other.at end      -- (all full: the oldest that was only tried goes)
        end
        if not no then return nil, 'All ' .. #B.pool() .. ' places are kept. Forget some first: //dup borrow forget all.' end
        if not windower.dir_exists(DIR) then pcall(windower.create_dir, windower.addon_path .. 'data'); windower.create_dir(DIR) end
        local q = {key = key, name = name, long = long, of = n or 0, with = with, at = os.time(), kept = false}
        if not write_note(no, q) then return nil, 'It couldn\'t be saved.' end
        folders(rel)
        local f = io.open(F.root() .. rel, 'wb')
        if not f then os.remove(DIR .. no .. '.txt'); return nil, 'It couldn\'t be saved for XIPivot.' end
        f:write(out); f:close()
        note(no, q)
        if not old then B.heard[no] = nil end
        return no, nil, B.hear(no)
    end
    B.heard = {}
    function B.hear(a)                           -- the first time in this window: XIPivot is told to look at the folder again. true: give it a moment
        if B.heard[a] then return false end
        for x in pairs(B.mine) do B.heard[x] = true end
        B.heard[a] = true
        E.F.told = true; E.F.refresh(true)
        return true
    end
    function B.told(a)                           -- another window plays this number: -> seconds to wait first
        local q = a >= B.ROOM[1] and a <= B.ROOM[2] and read_note(a)
        if not q then return 0 end
        if not B.mine[a] or B.mine[a].key ~= q.key then note(a, q) end
        return E.F and E.F.has_pivot() and B.hear(a) and 1 or 0
    end

    ------------------------------------------------------------------ for people: weapon skills (0.85.3)
    -- Sent as a monster's move, the lights showed but you didn't swing. With the weapon skill's own file made again (0.85.2) you did, without the
    -- lights: the game keeps a weapon skill it has read, and never looked at the new one. So: a file of its own, under the number of a weapon skill
    -- no player has, and the message stays one of a weapon skill. One that's made anew never gets a number that was played already.
    -- data/borrowed/ws_<race>_<number>.txt says what's in it:  key|name|when|kept      key: spell:204+11#3
    local function same_race(race) return race == 6 and 5 or race end
    local function skill_note(a, race) return DIR .. ('ws_%d_%d.txt'):format(same_race(race), a) end
    local function skill_rel(a, race)
        local p = B.file('ws', a, race)
        return p and p:sub(#((windower.ffxi_path or ''):gsub('[/\\]+$', '')) + 1) or nil
    end
    local function read_skill(a, race)
        local key, name, at, kept = (slurp(skill_note(a, race)) or ''):match('^([^|\n]*)|([^|\n]*)|(%d+)|?(%a*)')
        return key and {key = key, name = name, at = tonumber(at), kept = kept == 'kept'} or nil
    end
    local function write_skill(a, race, q)
        local f = io.open(skill_note(a, race), 'w')
        if f then f:write(('%s|%s|%d|%s\n'):format(q.key, (q.name:gsub('[|\n]', ' ')), q.at, q.kept and 'kept' or '')); f:close() end
    end
    local rooms = {}
    function B.rooms(race)                       -- the numbers no player has a weapon skill for, each with a file of its own
        race = same_race(race)
        if rooms[race] then return rooms[race] end
        local used, many, l = {}, {}, {}
        for _, q in ipairs(require('borrowlist').ws) do used[q[2]] = true end
        for a = 0, 255 do local p = skill_rel(a, race); if p then many[p] = (many[p] or 0) + 1 end end
        for a = 181, 253 do local p = skill_rel(a, race); if p and not used[a] and not E.P.SKILLS[a] and many[p] == 1 then l[#l + 1] = a end end
        rooms[race] = l
        return l
    end
    B.played, B.knows = {}, {}                   -- numbers this window played; those its XIPivot was told of
    local function skill_key(w, src) return src .. '+' .. w .. '#6' end
    function B.room_of(w, src, race)             -- the number it has | nil
        local key = skill_key(w, src)
        for _, a in ipairs(B.rooms(race)) do local q = read_skill(a, race); if q and q.key == key then return a, q end end
    end
    function B.put(w, src, name, keep)           -- -> its number, is it new to this window | nil, why.   src: 'spell:204'
        local F, race = E.F, B.race()
        if not F or not F.has_pivot() then return nil, 'This needs the XIPivot addon: the weapon skill is shown through it, and the game\'s own files stay as they are.' end
        if not race then return nil, 'One moment, please.' end
        local a, q = B.room_of(w, src, race)
        if a then
            if keep and not q.kept then q.kept = true; write_skill(a, race, q) end
            return a, B.hear_skill(a)
        end
        local kind, no = src:match('^(%a+):(%d+)')
        local m, why = motion_of('ws:' .. w, nil, race)
        if not m then return nil, 'That can\'t be done with this weapon skill: ' .. why .. '.' end
        local d = kind and slurp(B.file(kind, tonumber(no), kind == 'ws' and race or nil))
        if not d then return nil, 'The game has no file for that.' end
        local out, long = B.join(d, m)
        if not out then return nil, name .. ': ' .. long .. '.' end
        local best, old
        for _, x in ipairs(B.rooms(race)) do
            local o = read_skill(x, race)
            if not o and not B.played[x] then best = x; break end
            if not (o and o.kept) and not B.played[x] and o and (not old or o.at < old) then best, old = x, o.at end      -- (all taken: the oldest that was only tried)
        end
        if not best then return nil, 'No place is left for it. Forget some (//dup borrow list), and restart the game if you tried many.' end
        local rel = skill_rel(best, race)
        if not windower.dir_exists(DIR) then pcall(windower.create_dir, windower.addon_path .. 'data'); windower.create_dir(DIR) end
        folders(rel)
        local f = io.open(F.root() .. rel, 'wb')
        if not f then return nil, 'It couldn\'t be saved for XIPivot.' end
        f:write(out); f:close()
        write_skill(best, race, {key = skill_key(w, src), name = name, at = os.time(), kept = keep})
        B.knows[best] = nil
        return best, B.hear_skill(best)
    end
    function B.hear_skill(a)                     -- the first time in this window: XIPivot looks at the folder again. true: give it a moment
        if B.knows[a] then return false end
        local race = B.race()
        for _, x in ipairs(race and B.rooms(race) or {}) do if read_skill(x, race) then B.knows[x] = true end end
        B.knows[a] = true
        E.F.told = true; E.F.refresh(true)
        return true
    end
    local function unkept(w, src)                -- its file stays (the game may have it open): only its place is free again
        local race = B.race()
        local a, q = nil, nil
        if race then a, q = B.room_of(w, src, race) end
        if a and q.kept then q.kept = false; write_skill(a, race, q) end
    end
    local function kept_ws(w) local t = st().opt.borrow_ws; return t and t[tostring(w)] or nil end
    local function show_skill(e, w, a, fresh)    -- done once, for show
        local function go()
            if not st() or c.beast_now(me()) then return end
            B.wrote(('tried %s on weapon skill %d, as number %d'):format(e[1], w, a)); B.played[a] = true
            E.P.show_skill(a)
        end
        if fresh then coroutine.schedule(go, E.F.wait and 1.2 + E.F.wait() or 1.2) else go() end
    end
    function B.tidy()                            -- what 0.85.2 made (the weapon skills' own files): away
        for _, f in ipairs(windower.dir_exists(DIR) and windower.get_dir(DIR) or {}) do
            local race, w = f:match('^ws_(%d)_(%d+)%.txt$')
            local q = race and read_skill(tonumber(w), tonumber(race))
            if q and q.key:find('#[345]$') and q.kept then q.kept, q.at = false, os.time(); write_skill(tonumber(w), tonumber(race), q) end
            if race and (slurp(DIR .. f) or ''):find('#2|', 1, true) then
                local rel = skill_rel(tonumber(w), tonumber(race))
                if rel then os.remove(E.F.root() .. rel) end
                os.remove(DIR .. f)
                B.tidied = true
            end
        end
        if B.tidied then B.tidied = nil; E.F.refresh(true) end
    end

    ------------------------------------------------------------------ playing, keeping, forgetting
    local function body() return c.beast_now(me()) end
    function B.withs(n)                          -- your own moves it can be lent to: {with, name}
        local l = {}
        if n then
            for k, i in ipairs(E.swings(n)) do l[#l + 1] = {'swing:' .. i, 'Attack ' .. k} end
            for _, a in ipairs(B.plain_fitting(n) or {}) do if E.brings_motions(a) then l[#l + 1] = {'mob:' .. a, E.move_name(n, a) or 'Move ' .. a} end end
        else
            local a, b = E.my_skills()
            for i = a or 1, b or 0 do local s = E.P.SKILLS[i]; if s then l[#l + 1] = {'ws:' .. i, s} end end
        end
        l[#l + 1] = {'none', 'Standing Still'}
        return l
    end
    function B.play(e, with)                     -- e: {name, kind, animation}. Shows it now, on your target or on the spot -> what to say
        local n = body()
        with = with or B.withs(n)[1][1]
        local w = not n and tonumber(with:match('^ws:(%d+)$'))
        if w then
            local a, why = B.put(w, e[2] .. ':' .. e[3], e[1])
            if not a then return why end
            B.last = {w = w, e = e, with = with}
            show_skill(e, w, a, why)
            return nil
        end
        local a, why, fresh = B.make(e[2], e[3], e[1], with, n)
        if not a then return why end
        B.last = {a = a, e = e, with = with, n = n}
        local function go()
            local p = windower.ffxi.get_player()
            local yes = st() and p and body() == n
            B.wrote(('tried %s on %s: %s'):format(e[1], with, yes and 'move ' .. a .. ' played' or 'not played, you look different now'))
            if yes then E.P.show_move(a, n) end
        end
        if fresh then coroutine.schedule(go, 0.9) else go() end
        return nil
    end
    function B.replay(q)                         -- a kept one, now -> what to say, if it can't
        local a = q.a
        if q.w then
            if body() then return 'That\'s one of your weapon skills: be yourself first.' end
            local kind, no = q.src:match('^(%a+):(%d+)')
            local ok, why = B.put(q.w, kind .. ':' .. no, q.name, true)
            if not ok then return why end
            show_skill({q.name, kind, tonumber(no)}, tonumber(q.w), ok, why)
            return nil
        elseif body() ~= q.n then return 'Be ' .. q.at .. ' first.' end
        if not a then return 'It couldn\'t be made again.' end
        local p = windower.ffxi.get_player()
        if p then if B.hear(a) then coroutine.schedule(function() if st() then E.P.show_move(a, q.n) end end, 0.9) else E.P.show_move(a, q.n) end end
    end
    function B.use(e, with)                      -- a weapon skill of yours, from now on -> what to say
        local w = with:match('^ws:(%d+)$')
        if not w then return 'Pick one of your weapon skills first (Put It On).' end
        local ok, why = B.put(w, e[2] .. ':' .. e[3], e[1], true)
        if not ok then return why end
        local o = st().opt
        local was = kept_ws(w)
        if was and was:match('^[^|]+') ~= e[2] .. ':' .. e[3] then unkept(w, was:match('^[^|]+')) end
        o.borrow_ws = o.borrow_ws or {}
        o.borrow_ws[w] = e[2] .. ':' .. e[3] .. '|' .. e[1]
        B.changed()
        return 'From now on your ' .. (E.P.SKILLS[tonumber(w)] or 'weapon skill') .. ' looks like ' .. e[1] .. ', on your own screens.'
    end
    function B.keep(a)                           -- for this look: it does it in its fights.  For people: that weapon skill looks like this from now on
        local q, o = B.mine[a], st().opt
        if not q then return 'Play one first.' end
        if q.of > 0 then q.kept = true; write_note(a, q) end
        if q.of > 0 then
            o.borrow = o.borrow or {}
            local k = tostring(q.of)
            o.borrow[k] = o.borrow[k] or {}
            for _, x in ipairs(o.borrow[k]) do if x == a then return q.name .. ' is kept already.' end end
            table.insert(o.borrow[k], a)
            B.changed()
            return q.name .. ' is now one of the moves of ' .. (E.monsters().by[q.of] or 'this body') .. ': your weapon skills can look like it, too.'
        end
        return 'Pick one of your weapon skills first (Put It On).'
    end
    function B.kept_list()                       -- {number | nil, name, where it's kept, key}
        local l = {}
        for k, t in pairs(st().opt.borrow or {}) do for _, a in ipairs(t) do if B.mine[a] then l[#l + 1] = {a = a, name = B.mine[a].name, at = E.monsters().by[tonumber(k)] or 'Model ' .. k, n = tonumber(k)} end end end
        for w, s in pairs(st().opt.borrow_ws or {}) do l[#l + 1] = {w = w, name = s:match('|(.*)') or '?', at = E.P.SKILLS[tonumber(w)] or 'Weapon Skill ' .. w, src = s} end
        table.sort(l, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.name < y.name end)
        return l
    end
    function B.drop(q)
        if q.w then st().opt.borrow_ws[q.w] = nil; unkept(q.w, q.src:match('^[^|]+'))
        else local t = st().opt.borrow[tostring(q.n)]; for i = #t, 1, -1 do if t[i] == q.a then table.remove(t, i) end end; if #t == 0 then st().opt.borrow[tostring(q.n)] = nil end end
        B.changed()
    end
    function B.changed() c.S.later(); B.tell(); if E.W_dirty then E.W_dirty() end end
    function B.forget()                          -- every one of them, for all your characters' windows
        local n = 0
        for a in pairs(B.mine) do
            os.remove(DIR .. a .. '.txt'); n = n + 1
            for _, q in ipairs(B.pool()) do if q[1] == a and E.F then os.remove(E.F.root() .. q[2]) end end
            E.monsters().names[a], E.long[a] = nil, nil
        end
        for _, f in ipairs(windower.dir_exists(DIR) and windower.get_dir(DIR) or {}) do
            local race, w = f:match('^ws_(%d)_(%d+)%.txt$')
            if race then os.remove(DIR .. f); n = n + 1 end
        end
        B.mine, B.heard, B.last = {}, {}, nil
        st().opt.borrow, st().opt.borrow_ws = nil, nil
        B.changed(); c.say('lendnone')
        return n
    end
    function B.none() B.mine, B.heard, B.last, B.lent, B.body = {}, {}, nil, {}, {}; st().opt.borrow, st().opt.borrow_ws = nil, nil; c.S.later() end

    -- a body's own moves, and those kept for it (yours, and those your other windows said)
    B.plain_fitting = E.fitting
    function E.fitting(n)
        local t = B.plain_fitting(n)
        if not st() or E.listing_own then return t end
        local x, y = st().opt.borrow and st().opt.borrow[tostring(n)], B.body[n]
        if not x and not y then return t end
        local l, has = {unpack(t or {})}, {}
        if t then l.still = t.still end
        for _, a in ipairs(l) do has[a] = true end
        for _, from in ipairs({x or {}, y or {}}) do for _, a in ipairs(from) do if B.mine[a] and not has[a] then has[a] = true; l[#l + 1] = a end end end
        return #l > 0 and l or t
    end
    -- a weapon skill of yours (or of another of your characters, as they said) lands: shown as the move that was made for it
    -- what came of your weapon skills and of what was tried: data/borrow_<name>.txt, the last forty, for finding out why one doesn't show
    local told = {}
    function B.wrote(s)
        if not me() then return end
        told[#told + 1] = os.date('%H:%M:%S  ') .. s
        if #told > 40 then table.remove(told, 1) end
        local f = io.open(windower.addon_path .. 'data/borrow_' .. me() .. '.txt', 'w')
        if f then f:write(table.concat(told, '\n'), '\n'); f:close() end
    end
    local longs = {}
    local function swing_long(anim, race)        -- seconds
        local k = anim .. ':' .. race
        if not longs[k] then local m = motion_of('ws:' .. anim, nil, race); longs[k] = math.min((m and m.long > 0 and m.long or 120) / 60 + 0.15, 6) end
        return longs[k]
    end
    function B.ws(d, id, anim)                   -- the message, changed | nil
        if not st().on then return nil end
        local p, a = windower.ffxi.get_player(), nil
        if p and p.id == id then
            local s = kept_ws(anim)
            if not s then return nil end
            local race = B.race()
            a = race and B.room_of(anim, s:match('^[^|]+'), race)
            if a and B.hear_skill(a) then a = nil end      -- (not known to this window yet: from the next one on)
            local late = a and E.swing_on and E.swing_on(swing_long(anim, race), c.bits(d, 150, 32))      -- (the blow may end the fight: the swing is played out first)
            B.wrote(('weapon skill %d, kept as %s: %s'):format(anim, s:match('|(.*)') or '?', a and 'shown as number ' .. a .. (late and '. ' .. late or '') or 'not ready yet, shown as itself'))
        else a = B.lent[id] and B.lent[id][anim]; if a and not B.knows[id .. ':' .. a] then a = nil end end
        if a then B.played[a] = true end
        if a and not (p and p.id == id) and E.swing_of then
            local w = windower.ffxi.get_mob_by_id(id)
            E.swing_of(id, swing_long(anim, w and w.race and w.race >= 1 and w.race <= 8 and w.race or 1))
        end
        return a and c.with_bits(d, 191, 12, a) or nil      -- (still a weapon skill: only its number is another one)
    end
    function B.tell()                            -- your other windows: what of yours looks different
        local p = windower.ffxi.get_player()
        if not p or not st() or not st().share then return end
        local w, l = {}, {}
        local race = B.race()
        for anim, s in pairs(race and st().opt.borrow_ws or {}) do
            local a = B.put(anim, s:match('^[^|]+'), s:match('|(.*)') or '?', true)      -- (made when it isn't there: another race than before, say)
            if a then w[#w + 1] = anim .. '=' .. a end
        end
        for k, t in pairs(st().opt.borrow or {}) do l[#l + 1] = k .. '=' .. table.concat(t, ',') end
        local s = table.concat(w, ';') .. '|' .. table.concat(l, ';')
        if s == '|' and not B.said then return end
        B.said = s ~= '|'
        c.say('lend', p.id, s)
    end
    function B.from(f)                           -- (one of them said so)
        local id = tonumber(f[3])
        if not id then return end
        local new = false
        B.lent[id] = {}
        for w, a in (f[4] or ''):gmatch('(%d+)=(%d+)') do w, a = tonumber(w), tonumber(a); B.lent[id][w] = a; B.lent_new = B.lent_new or {}; if not B.knows[id .. ':' .. a] then new = true; B.lent_new[id .. ':' .. a] = true end end
        if new and E.F and E.F.has_pivot() and not B.soon then      -- (a file was made or taken away: this window's XIPivot looks again, once for all of them)
            B.soon = true
            coroutine.schedule(function()
                B.soon = nil
                if not st() then return end
                for a in pairs(B.lent_new or {}) do B.knows[a] = true end
                B.lent_new = nil
                E.F.told = true; E.F.refresh(true)
            end, 2 + math.random() * 4)
        end
        for n, l in (f[5] or ''):gmatch('(%d+)=([%d,]+)') do
            local t = {}
            for a in l:gmatch('%d+') do a = tonumber(a); if not B.mine[a] then B.told(a) end; if B.mine[a] then t[#t + 1] = a end end
            B.body[tonumber(n)] = t
        end
    end
    function B.sync()                            -- with the other settings (//dup sync, //adm sync)
        local w, l = {}, {}
        for anim, s in pairs(st().opt.borrow_ws or {}) do w[#w + 1] = anim .. '=' .. s:gsub('|', '~') end
        for k, t in pairs(st().opt.borrow or {}) do l[#l + 1] = k .. '=' .. table.concat(t, ',') end
        c.say('lendset', table.concat(w, ';'), table.concat(l, ';'))
    end
    function B.take(f)
        local w, l = {}, {}
        for anim, s in (f[3] or ''):gmatch('(%d+)=([^;]+)') do w[anim] = (s:gsub('~', '|')) end
        for n, s in (f[4] or ''):gmatch('(%d+)=([%d,]+)') do l[n] = {}; for a in s:gmatch('%d+') do B.told(tonumber(a)); table.insert(l[n], tonumber(a)) end end
        st().opt.borrow_ws, st().opt.borrow = next(w) and w or nil, next(l) and l or nil
        c.S.later(); B.tell()
    end

    ------------------------------------------------------------------ everything there is to borrow
    local lists = {}
    function B.list(kind)                        -- {name, kind, animation, sort}
        if lists[kind] then return lists[kind] end
        local l, ok, res = {}, pcall(require, 'resources')
        if kind == 'mob' then
            for a, name in pairs(E.monsters().names or {}) do if not B.mine[a] and name ~= '' and name ~= 'None' and name ~= 'Noname' and E.move_file(a) then l[#l + 1] = {E.move_name(nil, a) or name, 'mob', a, 9} end end
        elseif ok then
            local t = require('borrowlist')[kind]
            local r = res[kind == 'ws' and 'weapon_skills' or kind == 'spell' and 'spells' or 'job_abilities']
            local seen = {}
            for _, q in ipairs(t) do
                local e = r[q[1]]
                local name = e and (e.en or e.english)
                if name and name ~= '' and not name:find('^%.') and not seen[name] then seen[name] = true; l[#l + 1] = {name, kind, q[2], q[3]} end
            end
        end
        table.sort(l, function(a, b) return E.order(a[1]) < E.order(b[1]) end)
        if #l > 0 then lists[kind] = l end
        return l
    end
    function B.search(text, kind)                -- the nearest first. kind nil: all
        local s, out = E.squash(text or ''), {}
        for o, k in ipairs(kind and {kind} or B.KINDS) do
            for _, e in ipairs(B.list(k)) do
                e.sq = e.sq or E.squash(e[1])
                local at = e.sq:find(s, 1, true)
                if at then out[#out + 1] = {e, (e.sq == s and 0 or at == 1 and 10 or 20) + o, #e.sq} end
            end
        end
        if s ~= '' then table.sort(out, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end if a[3] ~= b[3] then return a[3] < b[3] end return a[1][1] < b[1][1] end) end
        for i, q in ipairs(out) do out[i] = q[1] end
        if #out == 0 and s ~= '' then for _, k in ipairs(kind and {kind} or B.KINDS) do for _, g in ipairs(E.close_to(text, B.list(k))) do out[#out + 1] = g[1] end end end
        return out
    end
    -- //dup borrow [<name> [with <move>] | keep | again | list | forget <name> | forget all]
    function B.command(text)
        text = (text or ''):gsub('^%s+', ''):gsub('%s+$', '')
        local low = text:lower()
        if low == '' then return E.open_page and E.open_page('borrow') end
        if low == 'keep' then return msg(B.last and (B.last.w and B.use(B.last.e, B.last.with) or B.last.a and B.keep(B.last.a)) or 'Play one first: //dup borrow flare') end
        if low == 'again' then if not B.last then return msg('Nothing yet: //dup borrow flare') end local why = B.play(B.last.e, B.last.with); return why and msg(why) end
        if low == 'list' then
            local t = {}
            for _, q in ipairs(B.kept_list()) do t[#t + 1] = q.at .. ': ' .. q.name end
            return msg(#t > 0 and 'Kept: ' .. table.concat(t, ',  ') .. '.' or 'Nothing is kept yet. //dup ws savage blade flare makes your Savage Blade look like Flare.')
        end
        if low == 'forget all' then return msg(B.forget() .. ' borrowed moves forgotten, for all your characters.') end
        local gone = low:match('^forget%s+(.+)$')
        if gone then
            for _, q in ipairs(B.kept_list()) do if E.squash(q.name):find(E.squash(gone), 1, true) or E.squash(q.at) == E.squash(gone) then B.drop(q); return msg(q.at .. ': ' .. q.name .. ' is gone.') end end
            return msg('Nothing kept is called that. //dup borrow list')
        end
        local what, mine = text:match('^(.-)%s+[Ww][Ii][Tt][Hh]%s+(.+)$')
        local e = B.search(what or text)[1]
        if not e then return msg('No weapon skill, spell, ability or monster\'s move is called that.') end
        local n, with = body(), nil
        if mine then
            local s = E.squash(mine)
            for _, q in ipairs(B.withs(n)) do local x = E.squash(q[2]); if x == s or not with and x:find(s, 1, true) then with = q[1]; if x == s then break end end end
            if not with then local t = {}; for i, q in ipairs(B.withs(n)) do if i <= 14 then t[i] = q[2] end end; return msg('You have no move called that. Yours: ' .. table.concat(t, ', ') .. '.') end
        end
        local why = B.play(e, with)
        if why then return msg(why) end
        local own = '?'
        for _, q in ipairs(B.withs(n)) do if q[1] == B.last.with then own = q[2] end end
        if mine and (n or B.last.with ~= 'none') then        -- (you said which: it looks like that from now on. Without "with" it's only shown)
            local said = n and B.keep(B.last.a) or B.use(B.last.e, B.last.with)
            if not n and not kept_ws(B.last.w) then return msg(said) end
            return msg(n and ('%s is now one of this look\'s moves. To take it away: //dup borrow forget %s'):format(e[1], e[1]:lower()) or ('From now on your %s looks like %s, on your own screens. Back to normal: //dup ws %s off'):format(own, e[1], own:lower()))
        end
        msg(n and ('That was %s, with your %s. To make it one of this look\'s moves: //dup borrow keep'):format(e[1], own)
            or ('That was %s, with your %s, just to show it. To use it on a weapon skill of yours: //dup ws %s %s'):format(e[1], own, own == 'Standing Still' and 'savage blade' or own:lower(), e[1]:lower()))
    end
    -- (0.86) The short way: //dup ws savage blade flare  |  savage blade off  |  savage blade (shows it)  |  list  |  off (all of them)
    -- Both names may be several words, and only the beginning of them: every place to cut the line in two is tried, the closest pair wins
    local function near(s, name)              -- how well a name fits what was typed | nil
        local x = E.squash(name)
        if s == '' then return nil end
        return x == s and 0 or x:sub(1, #s) == s and 10 + (#x - #s) * 0.1 or #s > 3 and x:find(s, 1, true) and 20 + (#x - #s) * 0.1 or nil
    end
    local function mine_called(text, n)          -- -> {with, name}, how well
        local s, best, how = E.squash(text), nil, nil
        local l = n and B.withs(n) or {}
        if not n then for a, name in pairs(E.P.SKILLS) do l[#l + 1] = {'ws:' .. a, name} end end
        for _, q in ipairs(l) do local k = q[1] ~= 'none' and near(s, q[2]); if k and (not how or k < how or k == how and q[1] < best[1]) then best, how = q, k end end
        return best, how
    end
    local function effect_called(text)
        local s = E.squash(text)
        local e = s ~= '' and B.search(text)[1]
        local k = e and near(s, e[1])
        return k and e, k
    end
    function B.ws_command(text)
        text = (text or ''):gsub('^%s+', ''):gsub('%s+$', '')
        local low, n = text:lower(), body()
        if low == '' then return E.open_page and E.open_page('borrow') end
        if low == 'list' then return B.command('list') end
        local function drop(w) for _, q in ipairs(B.kept_list()) do if q.w and (not w or tostring(q.w) == w) then B.drop(q); if w then return q end end end end
        if low == 'off' or low == 'all off' or low == 'off all' then
            local k = 0
            for _, q in ipairs(B.kept_list()) do if q.w then k = k + 1 end end
            drop()
            return msg(k > 0 and 'All your weapon skills look normal again.' or 'They all look normal already.')
        end
        local words = {}
        for w in text:gmatch('%S+') do words[#words + 1] = w end
        local last = words[#words]:lower()
        if #words > 1 and (last == 'off' or last == 'normal' or last == 'reset') then
            local q = mine_called(table.concat(words, ' ', 1, #words - 1), n)
            if not q then return msg('No weapon skill is called that. //dup ws list shows those you changed.') end
            if n then return B.command('forget ' .. table.concat(words, ' ', 1, #words - 1)) end
            return msg(drop(q[1]:match('%d+')) and q[2] .. ' looks normal again.' or q[2] .. ' looks normal already.')
        end
        local own, how = mine_called(text, n)    -- (the name alone: what it looks like)
        local best, e, mv = nil, nil, nil
        for i = 1, #words - 1 do
            local from = i + 1
            local sep = words[from]:lower()
            if from < #words and (sep == 'as' or sep == 'with' or sep == 'to' or sep == '=') then from = from + 1 end
            local x, y = table.concat(words, ' ', 1, i), table.concat(words, ' ', from)
            for turn = 0, 1 do                   -- (the effect first is fine, too)
                local m, k1 = mine_called(turn == 0 and x or y, n)
                if m then
                    local f, k2 = effect_called(turn == 0 and y or x)
                    if f and (not best or k1 + k2 + turn < best) then best, e, mv = k1 + k2 + turn, f, m end
                end
            end
        end
        if own and (not best or how == 0) then
            local w = own[1]:match('%d+')
            for _, q in ipairs(B.kept_list()) do if q.w and not n and tostring(q.w) == w then
                local why = B.replay(q)
                return msg(why or ('Your %s looks like %s. Back to normal: //dup ws %s off'):format(own[2], q.name, own[2]:lower()))
            end end
            return msg(('%s looks normal. Say what it should look like, like this: //dup ws %s flare'):format(own[2], own[2]:lower()))
        end
        if not best then
            if effect_called(text) then return msg(('Say the weapon skill first, then %s: //dup ws savage blade %s'):format(text, low)) end
            return msg('First your weapon skill, then any weapon skill, spell, ability or monster\'s move: //dup ws savage blade flare')
        end
        if n then return B.command(e[1] .. ' with ' .. mv[2]) end
        local said = B.use(e, mv[1])
        local w = mv[1]:match('%d+')
        if not kept_ws(w) then return msg(said) end
        local a, b = E.my_skills()               -- (shown at once, if it's one for the weapon in your hand)
        if tonumber(w) >= (a or 1) and tonumber(w) <= (b or 0) then B.play(e, mv[1]) end
        msg(('Your %s looks like %s from now on. Back to normal: //dup ws %s off'):format(mv[2], e[1], mv[2]:lower()))
    end
    return B
end

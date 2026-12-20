--[[
    The aggro list for Libra: every monster fighting you, your party or your alliance, and who it's on.
    Who it's on comes from what each monster did last, so it's marked ? until the monster has acted on someone,
    or when it hasn't for a while. The game also says which way each monster faces (a number in its updates, and
    Windower's target_index): every time a monster hits someone Libra checks both against who it hit, and once one
    of them has proven right it's used instead: no more ?, and a monster running at you is listed before it hits. The idea is from Bars (Key).
]]
local CW = {26,29,47,65,57,90,75,27,34,34,54,57,29,32,29,41,57,57,57,57,57,57,57,57,57,57,29,29,57,57,57,48,90,69,67,64,74,56,55,72,77,33,33,66,56,94,81,80,63,80,66,55,58,76,65,97,67,62,58,33,41,33,57,41,36,60,63,51,63,59,39,56,66,31,31,62,31,98,66,62,63,63,45,50,43,66,57,86,58,57,49,39,55,39,57}
-- width of a text in Arial (bold letters' widths: a little wide for the thin ones, so it never runs over)
local function wide(s, size)
    local n = 0
    for i = 1, #s do n = n + (CW[s:byte(i) - 31] or 57) end
    return n / 100 * size * 4 / 3
end
local function cut(s, size, room)
    if wide(s, size) <= room then return s end
    while #s > 1 and wide(s .. '.', size) > room do s = s:sub(1, -2) end
    return (s:gsub('[%s,.]+$', '')) .. '.'
end
-- a monster's name: the first word gives way first (Regiment Shinobi -> Reg. Shinobi), the rest says more
local function cut_name(s, size, room)
    if wide(s, size) <= room then return s end
    local first, rest = s:match('^(%S+)( .+)$')
    if first and #first > 4 then
        for n = #first - 2, 3, -1 do
            local t = first:sub(1, n) .. '.' .. rest
            if wide(t, size) <= room then return t end
        end
        s = first:sub(1, 1) .. '.' .. rest
    end
    return cut(s, size, room)
end

-- L: what it uses from Libra.lua (its settings, tracking and drawing helpers)
return function(L)
local A = {wide = wide, cut_name = cut_name, on = {}, seq = 0, who = {}, kind = {}, rows = {}, box = {key = 'aggro'}}
local D, U = L.D, L.U
local GOLD, BLUE, WHITE, GREY = {255, 215, 120}, {160, 215, 255}, {240, 240, 240}, {150, 150, 155}
local STALE = 15                -- seconds without an action before who it's on gets a ?

---- keeping track
local function ours(id)         -- you, your party or alliance, or a pet of theirs (remembered a moment: this is asked a lot)
    if not id or id == 0 then return false end
    local c, now = A.who[id], os.clock()
    if c and now - c.t < 2 then return c.v end
    local k = D.friendly(id)
    c = {v = k == 'me' or k == 'party', t = now}
    A.who[id] = c
    return c.v
end
local function monster(id)
    if not id or id < 0x01000000 then return false end
    local c, now = A.kind[id], os.clock()
    if c and now - c.t < 2 then return c.v end
    local m = windower.ffxi.get_mob_by_id(id)
    c = {v = m and m.spawn_type == 16 or false, t = now}
    A.kind[id] = c
    return c.v
end
local function put(id, tid, guess)
    local e, now = A.on[id], os.clock()
    if not e then A.seq = A.seq + 1; e = {n = A.seq}; A.on[id] = e end
    local m = windower.ffxi.get_mob_by_id(tid)
    if e.tid ~= tid or m then e.name = m and m.name or nil end
    e.tid, e.guess, e.t, e.seen = tid, guess or nil, now, now
end
-- who it faces, by the two places the game might say so: 'packet' (its updates) and 'table' (Windower's target_index)
A.face = {}
function A.on_update(data)      -- packet 0x00E: the index at 0x08; with bit 0 of the mask at 0x0A its position, whose last 15 bits (0x1A) are who it faces
    if #data < 0x1C or data:byte(0x0B) % 2 == 0 then return end
    A.face[data:byte(0x09) + data:byte(0x0A) * 256] = math.floor((data:byte(0x1B) + data:byte(0x1C) * 256) / 2)
end
local function faces(m, how)
    local i
    if how == 'packet' then i = A.face[m.index] else i = m.target_index end
    return i and i > 0 and i or nil
end
local HOW, NEED, RIGHT = {'packet', 'table'}, 15, 0.9
local function check(actor, tid)                -- a plain hit: does either place name who it hit?
    local m, t = windower.ffxi.get_mob_by_id(actor), windower.ffxi.get_mob_by_id(tid)
    if not m or not t or not t.index then return end
    local f = L.st().aggro.face
    for _, how in ipairs(HOW) do
        local n, ok = (f[how .. '_n'] or 0) + 1, (f[how .. '_ok'] or 0) + (faces(m, how) == t.index and 1 or 0)
        if n > 200 then n, ok = n / 2, ok / 2 end         -- (the latest ones count most)
        f[how .. '_n'], f[how .. '_ok'] = n, ok
    end
    if (f.packet_n or 0) % 20 < 1 then L.later() end
end
function A.source()                             -- the one that has proven right, if any
    local f, best, rate = L.st().aggro.face, nil, RIGHT
    for _, how in ipairs(HOW) do
        local n = f[how .. '_n'] or 0
        if n >= NEED and f[how .. '_ok'] / n >= rate then best, rate = how, f[how .. '_ok'] / n + 0.0001 end
    end
    return best
end
function A.report()
    local f, out = L.st().aggro.face, {}
    for _, how in ipairs(HOW) do
        local n = f[how .. '_n'] or 0
        out[#out + 1] = ('%s: %s'):format(how == 'packet' and 'the game\'s updates' or 'Windower\'s target_index', n < 1 and 'not checked yet' or ('%d%% right of %d hits'):format(f[how .. '_ok'] / n * 100 + 0.5, n))
    end
    local src = A.source()
    return table.concat(out, ', '), src and 'sure (from who it faces)' or (f.packet_n or 0) < NEED and 'a guess, still checking' or 'a guess (neither place has proven right)'
end
function A.clear() A.on, A.who, A.kind, A.face = {}, {}, {}, {} end
function A.gone(id) A.on[id] = nil end
function A.on_action(act)
    local st = L.st()
    if not st or not st.aggro.show or D.zoning then return end
    local actor, cat = act.actor_id, act.category
    local t1 = act.targets and act.targets[1]
    if not t1 then return end
    if monster(actor) then
        if cat == 1 and not monster(t1.id) and t1.id ~= actor then check(actor, t1.id) end
        if ours(t1.id) then put(actor, t1.id)
        elseif A.on[actor] and t1.id ~= actor and not monster(t1.id) then put(actor, t1.id) end      -- (someone outside the alliance has it now)
    elseif cat ~= 7 and cat ~= 8 and cat ~= 9 and cat ~= 12 and ours(actor) then    -- something of ours landed on it: it's likely on them until it says otherwise
        for _, t in ipairs(act.targets) do
            if monster(t.id) and not A.on[t.id] then put(t.id, actor, true) end
        end
    end
end
-- once a second: ones claimed by us that haven't done anything yet
function A.scan(now)
    if A.scanned and now - A.scanned < 1 then return end
    A.scanned = now
    local src = A.source()
    for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
        if m.spawn_type == 16 and m.status == 1 and m.valid_target and (m.hpp or 0) > 0 and not A.on[m.id]
            then
            local i = src and faces(m, src)
            local t = i and windower.ffxi.get_mob_by_index(i)
            if t and ours(t.id) then put(m.id, t.id)
            elseif (m.claim_id or 0) ~= 0 and ours(m.claim_id) then put(m.id, m.claim_id, true) end
        end
    end
end
local DEMO = {{'Squadron Berserker', 87, 'You'}, {'Regiment Shinobi', 100, 'Aldric', 43}, {'Volte Sniper', 64, 'Pyrra'},
    {'Minstrel Commander', 18, 'You'}, {'Squadron Fistfighter', 100, 'Aldric', 12}, {'Goblin Smith', 41, 'Pyrra', nil, true}}
function A.list(now, demo)
    local out = {}
    if demo then
        for i, d in ipairs(DEMO) do
            out[i] = {name = d[1], hpp = d[2], who = d[3], me = d[3] == 'You', sleep = d[4] and d[4] - math.floor(now) % 10, ask = d[5], picked = i == 1}
        end
        return out
    end
    A.scan(now)
    local src = A.source()
    local tg, sb = windower.ffxi.get_mob_by_target('t'), windower.ffxi.get_mob_by_target('st')
    for id, e in pairs(A.on) do
        local m = windower.ffxi.get_mob_by_id(id)
        local here = m and m.valid_target
        if here then e.seen = now end
        local claim = m and m.claim_id or 0
        local i = here and src and faces(m, src)            -- sure of who it's on
        local ft = i and windower.ffxi.get_mob_by_index(i)
        if ft and (ours(ft.id) or ft.spawn_type == 1 or ft.spawn_type == 13) then
            e.tid, e.name, e.guess = ft.id, ft.name, nil
            if ours(ft.id) then e.t = now end
        end
        if m and (m.hpp or 0) <= 0 then A.on[id] = nil                                      -- dead
        elseif not here then if now - e.seen > 3 then A.on[id] = nil end                    -- out of sight
        elseif now - e.t > 6 and m.status ~= 1 then A.on[id] = nil                          -- gave up
        elseif now - e.t > 10 and claim ~= 0 and not ours(claim) then A.on[id] = nil        -- someone else's now
        else
            local db = D.mobs[id]
            local z = db and (db[2] or db[19] or db[193])
            out[#out + 1] = {id = id, n = e.n, name = m.name or '?', hpp = m.hpp or 0, who = e.name and D.anon(e.name, e.tid), me = e.tid == D.me_id,
                sleep = z and (z.end_c and z.end_c - now or 0), ask = not z and (e.guess or now - e.t > STALE),
                picked = tg and tg.id == id or sb and sb.id == id}
        end
    end
    table.sort(out, function(a, b) return a.n < b.n end)          -- in the order they came, so lines don't jump around
    return out
end

---- drawing
local function make()
    A.ui = {bg = L.rect(), edge = {L.rect(), L.rect(), L.rect(), L.rect()}, title = L.label(false, true), count = L.label(true, true)}
end
local function row(i)
    local r = A.rows[i]
    if not r then
        r = {lit = L.rect(), back = L.rect(), bar = L.rect(), name = L.label(false, true), hp = L.label(true, true), zz = L.label(true, true)}
        A.rows[i] = r
    end
    return r
end
local function hide_row(r) for _, o in pairs(r) do o:hide() end end
function A.hide()
    A.box.geo = nil
    if not A.ui then return end
    A.ui.bg:hide(); A.ui.title:hide(); A.ui.count:hide()
    for i = 1, 4 do A.ui.edge[i]:hide() end
    for _, r in pairs(A.rows) do hide_row(r) end
end
function A.destroy()
    if A.ui then
        A.ui.bg:destroy(); A.ui.title:destroy(); A.ui.count:destroy()
        for i = 1, 4 do A.ui.edge[i]:destroy() end
    end
    for _, r in pairs(A.rows) do for _, o in pairs(r) do o:destroy() end end
    A.ui, A.rows, A.box.geo = nil, {}, nil
end
local function say(o, s, size, x, y, c)
    local st = L.st()
    o:font(st.font); o:size(size); o:color(c[1], c[2], c[3])
    o:stroke_color(0, 0, 0); o:stroke_width(1); o:stroke_alpha(255)
    o:text(s); o:pos(x, y); o:show()
end
function A.draw(now, demo)
    local st = L.st()
    local s = st.aggro
    local list = s.show and A.list(now, demo) or {}
    if #list == 0 then A.hide(); return end
    if not A.ui then make() end
    local k = s.scale
    local w, pad = U.round(s.width * k), U.round(6 * k)
    local fs, rh, th = math.max(6, U.round(11 * k)), U.round(24 * k), U.round(18 * k)
    local ts = math.max(6, U.round(9 * k))
    local n = math.min(#list, s.max)
    local more = #list - n
    local h = pad * 2 + th + n * rh + (more > 0 and U.round(15 * k) or 0)
    local xres, yres = L.screen()
    A.box.up = s.grow == 'up' and h or 0                      -- growing up: y is its bottom edge
    local x = U.clamp(s.x, 0, math.max(0, xres - w))
    local y = U.clamp(s.y - A.box.up, 0, math.max(0, yres - h))
    A.box.geo = {x = x, y = y, w = w, h = h}
    local u = A.ui
    local bd = s.bg and st.border or nil
    local bw = bd and bd[5] or 0
    if s.bg then L.box_at(u.bg, x + bw, y + bw, w - bw * 2, h - bw * 2, st.bg) else u.bg:hide() end
    if bd then
        L.box_at(u.edge[1], x, y, w, bw, bd); L.box_at(u.edge[2], x, y + h - bw, w, bw, bd)
        L.box_at(u.edge[3], x, y + bw, bw, h - bw * 2, bd); L.box_at(u.edge[4], x + w - bw, y + bw, bw, h - bw * 2, bd)
    else for i = 1, 4 do u.edge[i]:hide() end end
    local left, right = x + pad + bw, x + w - pad - bw
    say(u.title, 'Aggro', ts, left, y + pad, GOLD)
    say(u.count, tostring(#list), ts, -(xres - right), y + pad, GREY)
    local ry = y + pad + th
    for i = 1, n do
        local e, r = list[i], row(i)
        if e.picked then L.box_at(r.lit, x + bw, ry, w - bw * 2, rh - 1, {255, 255, 255}, 34) else r.lit:hide() end
        local col = e.sleep and {130, 160, 235} or e.hpp <= 25 and {255, 95, 85} or {255, 189, 193}
        local hp = e.hpp .. '%'
        say(r.hp, hp, fs, -(xres - right), ry + U.round(1 * k), col)
        local room = right - left - wide('100%', fs) - U.round(8 * k)
        if e.sleep then
            local z = e.sleep > 0 and 'zz ' .. L.fmt_left(e.sleep) or 'zz'
            say(r.zz, z, ts, -(xres - (right - wide('100%', fs) - U.round(8 * k))), ry + U.round(3 * k), e.sleep > 0 and e.sleep < 10 and {255, 170, 60} or {160, 185, 255})
            room = room - wide(z, ts) - U.round(8 * k)
        else r.zz:hide() end
        -- name, job, (who it's on): the name gives way first, then the job
        local job, nm = nil, false
        if s.jobs then job, nm = L.job_of(e.name, demo) end
        local who = e.who and cut(e.who, fs, room * 0.4) or nil
        local tail = who and ' (' .. who .. (e.ask and '?' or '') .. ')' or ''
        local jt = job and ' ' .. job or ''
        if wide(cut(e.name, fs, 1e9):sub(1, 6) .. jt .. tail, fs) > room then jt = '' end
        local name = cut_name(e.name, fs, room - wide(jt .. tail, fs))
        local function c(t, a) return ('\\cs(%d,%d,%d)%s\\cr'):format(a[1], a[2], a[3], t) end
        say(r.name, c(name, e.picked and WHITE or col) .. (jt ~= '' and c(jt, nm and L.NM or L.JOB) or '') .. (who and c(tail, e.me and GOLD or BLUE) or ''),
            fs, left, ry + U.round(1 * k), WHITE)
        local by, bh = ry + rh - U.round(5 * k), math.max(2, U.round(2 * k))
        L.box_at(r.back, left, by, right - left, bh, {30, 30, 36}, 200)
        local fw = U.round((right - left) * U.clamp(e.hpp, 0, 100) / 100)
        if fw > 0 then L.box_at(r.bar, left, by, fw, bh, col, 255) else r.bar:hide() end
        ry = ry + rh
    end
    for i = n + 1, #A.rows do hide_row(A.rows[i]) end
    if more > 0 then                                          -- the line under the last: on a spare row's words
        local r = row(n + 1)
        say(r.name, ('+%d more'):format(more), ts, left, ry, GREY)
    end
end
return A
end

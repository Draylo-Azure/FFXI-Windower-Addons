--[[
    sets - everything as it is now, or parts of it, kept under a name and changed between when you like, by hand or by itself.
    data/sets/<name>.lua: {what = 'all', 'fx' or 'parts', parts = {...}, made = when, by = who, st = {...}}. They're there for all of
    your characters; one is only written when you save it, first beside it and then in its place, so two windows can't spoil it.
    They're read as data and nothing else.
    What each character has learned (buff times, cast times, how tall monsters are) is never in one.
    The ready-made ones are in tryouts.lua. What you had before you tried one is kept in data/sets/back/<character>.lua
]]
local I = ...
local U = I.U
local HERE = windower.addon_path:gsub('\\', '/')
local DIR = HERE .. 'data/sets/'
local PICK = HERE .. 'rings/shield/pick/'
local M = {side = 'ready', tab = 'now', play = true}
local NEVER = {learned = true, learn = true, dur = true, lhist = true, ctime = true, synced = true, win = true, lite = true, visible = true, set_on = true, set_places = true, set_sum = true, set_auto = true, set_rest = true, hello = true}
local LEARNED = {grow = true, idle_h = true}             -- (in over: how tall each monster is, found out as you play)
local PLACES = {'x', 'y'}
local BOXES = {'self', 'sub', 'aggro', 'focus', 'act_box', 'tact'}
M.NAMES = {'Everyday', 'Fighting', 'Boss Fights', 'Party', 'Solo', 'Quiet', 'Show Off', 'Screenshots', 'Set 1', 'Set 2', 'Set 3', 'Set 4'}
M.PARTS = {{'bars', 'Bars And Theme', 'The target, sub target, focus and your own bar, the font, the theme, the aggro list'}, {'heads', 'Names And HP Bars', 'Names over heads, the bars and icons with them, the arrow, quest marks'},
    {'hits', 'Hit Effects And Moments', 'How HP comes off, numbers over heads, what lands and wears off'}, {'rings', 'Rings And Shadows'}, {'shields', 'Shields', 'And their sounds'}, {'kills', 'Kills And The Fallen', 'And their sounds'}, {'holo', 'Holograms'}}
local HITS = {chunk_fx = true, anim_size = true, deb_fx = true, moments = true, move_clips = true, target_arrows = true, heal_fx = true, match = true}
local OVER_HITS = {fx = true, fx_self = true, fx_y = true, points = true}
local KILLS = {kills = true, allkills = true, odin = true, seize = true}
local BOTH = {sounds = true, volume = true}
function M.clean(n)                                      -- a name that can be a file's too
    n = tostring(n or ''):gsub('[^%w %-_]', ''):gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' '):sub(1, 24)
    return n ~= '' and n:gsub('%f[%w]%l', string.upper) or nil
end
local function over_part(k)
    if k:sub(1, 4) == 'ring' or k:sub(1, 5) == 'shade' then return 'rings' end
    return k == 'holo' and 'holo' or OVER_HITS[k] and 'hits' or 'heads'
end
local function top_part(k) return (k == 'own_name' or k == 'show_over') and 'heads' or HITS[k] and 'hits' or 'bars' end
local function parts_of(t)                               -- which parts a set has
    if t.what == 'fx' then return {rings = true, holo = true, shields = true, kills = true} end
    local l = {}
    for _, q in ipairs(M.PARTS) do if t.what == 'all' or type(t.parts) == 'table' and t.parts[q[1]] == true then l[q[1]] = true end end
    return l
end
-- those parts of `from` laid over `to`, and the rest of `to` left as it is
local function blend(to, from, parts)
    for k in pairs(to) do if type(k) == 'string' and k ~= 'over' and not NEVER[k] and parts[top_part(k)] then to[k] = nil end end
    for k, v in pairs(from) do if type(k) == 'string' and k ~= 'over' and not NEVER[k] and parts[top_part(k)] then to[k] = v end end
    local a, b = type(to.over) == 'table' and to.over or {}, type(from.over) == 'table' and from.over or {}
    to.over = a
    for k in pairs(a) do if type(k) == 'string' and k ~= 'shields' and not LEARNED[k] and parts[over_part(k)] then a[k] = nil end end
    for k, v in pairs(b) do if type(k) == 'string' and k ~= 'shields' and not LEARNED[k] and parts[over_part(k)] then a[k] = v end end
    if parts.shields or parts.kills then
        local s, q = type(a.shields) == 'table' and a.shields or {}, type(b.shields) == 'table' and b.shields or {}
        if q.kills == nil then q.kills = q.on end         -- (kept from when one switch was for both)
        a.shields = s
        local function mine(k) return BOTH[k] or KILLS[k] and parts.kills or not KILLS[k] and parts.shields end
        for k in pairs(s) do if k ~= 'by' and mine(k) and (not BOTH[k] or q[k] ~= nil) then s[k] = nil end end
        for k, v in pairs(q) do if k ~= 'by' and mine(k) then s[k] = v end end
        if type(s.by) ~= 'table' then s.by = {} end
        local function its(k) k = tostring(k):sub(1, 2); return (k == 'x_' or k == 'k_') and parts.kills or k ~= 'x_' and k ~= 'k_' and parts.shields end
        for k in pairs(s.by) do if its(k) then s.by[k] = nil end end
        for k, v in pairs(type(q.by) == 'table' and q.by or {}) do if its(k) then s.by[k] = v end end
    end
    return to
end
local ALL = {}; for _, q in ipairs(M.PARTS) do ALL[q[1]] = true end
local function ours(parts) return blend({}, U.copy(I.st()), parts or ALL) end      -- what goes into one
---- the ready-made ones
local ready, by_name = {}, {}
do
    local start = I.start and I.start()
    local S = I.shields and I.shields()
    local f = start and loadfile(HERE .. 'tryouts.lua')
    function M.ready()
        if #ready == 0 and f then
            S = S or I.shields and I.shields()
            if not S then return ready end
            local ok, l = pcall(f, start, U, S, I.pictures)
            if ok and type(l) == 'table' then ready = l; for _, q in ipairs(l) do by_name[q.name] = q end else f = nil; I.msg('The ready-made sets couldn\'t be read: ' .. tostring(l)) end
        end
        return ready
    end
end
function M.is_ready(n) M.ready(); return by_name[n or ''] ~= nil end
---- yours
local function file(n) return DIR .. n .. '.lua' end
local kept, list, list_t = {}, nil, 0
local function read(n)
    if by_name[n] then
        if kept[n] == nil then local ok, t = pcall(by_name[n].get); kept[n] = ok and t or false; if not ok then I.msg(n .. ': ' .. tostring(t)) end end
    elseif kept[n] == nil then
        local t = I.read_table(file(n))
        kept[n] = type(t) == 'table' and type(t.st) == 'table' and (t.what == 'all' or t.what == 'fx' or t.what == 'parts' and type(t.parts) == 'table') and t or false
    end
    return kept[n] or nil
end
function M.list(again)
    if again or not list or os.clock() - list_t > 5 or os.clock() < list_t then
        list, list_t = {}, os.clock()
        local ok, l = pcall(windower.get_dir, DIR)
        for _, f in ipairs(ok and type(l) == 'table' and l or {}) do
            local n = f:match('^([%w %-_]+)%.lua$')
            if n and M.clean(n) == n and not by_name[n] then list[#list + 1] = n end
        end
        table.sort(list, function(a, b) return a:lower() < b:lower() end)
    end
    return list
end
local function find(n, yours)                            -- however it's written: yours first, then the ready-made ones
    n = M.clean(n)
    if not n then return nil end
    if not yours and (n == 'Off' or n == 'Default') then n = 'Normal' end
    for _, k in ipairs(M.list(true)) do if k:lower() == n:lower() then return k end end
    if yours then return nil end
    for _, q in ipairs(M.ready()) do if q.name:lower() == n:lower() then return q.name end end
    for _, q in ipairs(M.ready()) do if #n > 3 and q.name:lower():find(n:lower(), 1, true) then return q.name end end      -- (part of it will do)
end
local function folders(d) for _, k in ipairs({HERE .. 'data', HERE .. 'data/sets', d}) do if k and not windower.dir_exists(k) then windower.create_dir(k) end end end
local function write(path, t)                            -- beside it first, then in its place
    local p = windower.ffxi.get_player() or {}
    local tmp = path:gsub('%.lua$', '') .. '_' .. tostring(p.name or 'x') .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then return false end
    f:write('return ' .. U.ser(t, '') .. '\n')
    f:close()
    os.remove(path)
    if not os.rename(tmp, path) then os.remove(tmp); return false end
    return true
end
-- has anything been changed since it was put on? (a number for what's in it, without what's learned and where things are)
local function sum()
    local t = read(I.st().set_on or '')
    if not t then return 0 end
    local c = ours(parts_of(t))
    for _, k in ipairs(PLACES) do c[k] = nil end
    for _, b in ipairs(BOXES) do if type(c[b]) == 'table' then c[b].x, c[b].y, c[b].face, c[b].placed = nil, nil, nil, nil end end
    local s, a, b = U.ser(c, ''), 1, 0
    for i = 1, #s, 64 do
        local l = {s:byte(i, math.min(i + 63, #s))}
        for j = 1, #l do a = (a + l[j]) % 65521; b = (b + a) % 65521 end
    end
    return b * 65536 + a
end
function M.changed()
    local st, now = I.st(), os.clock()
    if not st.set_on then return false end
    if M.settle or not st.set_sum then return false end
    if not M.diff_t or now - M.diff_t > 1 or now < M.diff_t then M.diff_t = now; M.diff = sum() ~= st.set_sum end
    return M.diff
end
local function worn(n) I.st().set_on = n; I.st().set_sum = nil; M.settle = n and os.clock() + 1 or nil; M.diff, M.diff_t = false, nil end
function M.save(n, what, parts)
    n = find(n, true) or M.clean(n)
    if not n then return false, 'That name can\'t be used' end
    if M.is_ready(n) or n == 'Off' or n == 'Default' then return false, 'That one is ready-made: use another name' end
    local all = true
    if what == 'all' or what == 'fx' then parts = parts_of({what = what}) elseif not parts then parts = parts_of({what = 'all'}) end
    if not next(parts) then return false, 'Tick at least one part' end
    for k in pairs(ALL) do if not parts[k] then all = false end end
    what = all and 'all' or what == 'fx' and 'fx' or 'parts'
    folders()
    local p = windower.ffxi.get_player() or {}
    if not write(file(n), {what = what, parts = what == 'parts' and parts or nil, made = os.time(), by = p.name or '', st = ours(parts)}) then return false, 'It couldn\'t be written' end
    kept[n] = nil
    worn(n)
    I.save()
    M.list(true)
    return n
end
function M.drop(n)
    n = find(n, true)
    if not n then return false end
    os.remove(file(n)); kept[n] = nil
    local st = I.st()
    if st.set_on == n then worn(nil) end
    if st.set_rest == n then st.set_rest = nil end
    for _, t in ipairs({M.auto(), M.auto().job}) do for k, v in pairs(t) do if v == n then t[k] = nil end end end
    I.save(); M.list(true)
    return n
end
function M.rename(new)                                   -- the one that's on, by another name
    local st, old = I.st(), I.st().set_on
    local t = old and not M.is_ready(old) and read(old)
    new = M.clean(new)
    if not t then return false, 'Change to the one you want to rename first' end
    if not new or M.is_ready(new) or find(new, true) and new:lower() ~= old:lower() then return false, 'That name can\'t be used, or is there already' end
    if new == old then return new end
    if new:lower() == old:lower() then os.remove(file(old)) end
    if not write(file(new), t) then return false, 'It couldn\'t be written' end
    if new:lower() ~= old:lower() then os.remove(file(old)) end
    kept[old], kept[new] = nil, nil
    st.set_on = new
    if st.set_rest == old then st.set_rest = new end
    for _, l in ipairs({M.auto(), M.auto().job}) do for k, v in pairs(l) do if v == old then l[k] = new end end end
    I.save(); M.list(true)
    return new
end
-- put it on. places: the bars go where the set has them too
local function wear(t, parts, places)
    local st = I.st()
    if not (parts.bars or parts.heads or parts.hits) then      -- (only effects: nothing has to be built again)
        blend(st, U.copy(t), parts)
        I.fresh(nil)
        return
    end
    local new, keep, boxes = blend(U.copy(st), U.copy(t), parts), {}, {}
    for k in pairs(NEVER) do keep[k] = st[k]; new[k] = nil end
    if not places then
        for _, k in ipairs(PLACES) do keep[k] = st[k] end
        for _, b in ipairs(BOXES) do if type(st[b]) == 'table' then boxes[b] = {x = st[b].x, y = st[b].y, placed = st[b].placed} end end
    end
    I.fresh(new, function(q)
        for k, v in pairs(keep) do q[k] = v end
        for b, w in pairs(boxes) do if type(q[b]) == 'table' then q[b].x, q[b].y, q[b].placed = w.x, w.y, w.placed end end
    end)
end
local function back_file() local p = windower.ffxi.get_player(); return p and p.name and HERE .. 'data/sets/back/' .. p.name .. '.lua' or nil end
local function remember()                                -- what you have, before something else goes on: here, and in a file, so it's there after a reload too
    if M.is_ready(I.st().set_on) then return end         -- (trying one after another: your own is what there is to go back to)
    M.before = {st = ours(), on = I.st().set_on}
    local f = back_file()
    if f then folders(HERE .. 'data/sets/back'); write(f, M.before) end
end
function M.has_back() if M.before then return true end local f = back_file(); return f and windower.file_exists(f) or false end
function M.use(n)
    n = find(n)
    if n and not by_name[n] then kept[n] = nil end
    local t = n and read(n)
    if not t then return false end
    remember()
    wear(t.st, parts_of(t), I.st().set_places ~= false and not t.made_here)
    worn(n)
    I.save()
    return n
end
function M.back()                                        -- as it was before the last change
    local f = back_file()
    local b = M.before or f and windower.file_exists(f) and I.read_table(f)
    if type(b) ~= 'table' or type(b.st) ~= 'table' then return false end
    M.before = b
    remember()
    wear(b.st, ALL, true)
    worn(type(b.on) == 'string' and b.on or nil)
    I.save()
    return true
end
function M.step(d, ready_too)                            -- the next one, or the one before
    local l, at = {}, nil
    for _, n in ipairs(M.list(true)) do l[#l + 1] = n end
    if ready_too or #l == 0 or M.is_ready(I.st().set_on) then l = {}; for _, q in ipairs(M.ready()) do l[#l + 1] = q.name end end
    for i, n in ipairs(l) do if n == I.st().set_on then at = i end end
    if #l == 0 then return false end
    return M.use(l[at and (at - 1 + d) % #l + 1 or d > 0 and 1 or #l])
end
function M.everyone(n) windower.send_ipc_message('libra set ' .. n) end
function M.heard(m)                                      -- another of your windows changed for all of them
    local n = m:match('^libra set ([%w %-_]+)$')
    if not n or M.clean(n) ~= n or not (M.is_ready(n) or find(n, true) == n) then return false end
    return M.use(n) or false
end
---- by itself: fighting a notorious monster, in town, by your job, and one for the rest of the time
local TOWN = {}
for z in ('26 48 50 53 80 87 94 230 231 232 233 234 235 236 237 238 239 240 241 242 243 244 245 246 247 248 249 250 252 256 257 280 284'):gmatch('%d+') do TOWN[tonumber(z)] = true end
function M.auto()
    local st = I.st()
    if type(st.set_auto) ~= 'table' then st.set_auto = {} end
    if type(st.set_auto.job) ~= 'table' then st.set_auto.job = {} end
    return st.set_auto
end
local function any_auto() local a = M.auto(); return a.nm or a.town or next(a.job) and true or false end
function M.wanted(now)                                   -- which one it should be now; nil: none in particular
    local a, st, p = M.auto(), I.st(), windower.ffxi.get_player()
    if not p then return nil end
    if a.nm then
        local t = p.status == 1 and windower.ffxi.get_mob_by_target('t')
        if t and t.spawn_type == 16 and (t.hpp or 0) > 0 and I.notorious and I.notorious(t.name) then M.nm_t = now end
        if M.nm_t and now - M.nm_t < 8 and now >= M.nm_t then return a.nm end
    end
    if a.town and TOWN[windower.ffxi.get_info().zone or 0] then return a.town end
    return a.job[p.main_job or ''] or st.set_rest
end
function M.set_auto(k, v, job)                           -- choose one. What you have now is kept first, for the rest of the time
    local a, st = M.auto(), I.st()
    if v and not st.set_rest and k ~= 'rest' then
        if st.set_on and not M.is_ready(st.set_on) and not M.changed() then st.set_rest = st.set_on
        else
            local p = windower.ffxi.get_player() or {}
            local on = st.set_on
            local n = M.save((p.name or 'My') .. ' Own')
            if not n then return false, 'What you have now couldn\'t be kept first' end
            st.set_rest = n; M.say = 'What you had is kept as ' .. n
        end
    end
    if k == 'rest' then st.set_rest = v elseif job then a.job[job] = v else a[k] = v end
    if not any_auto() then st.set_rest = nil end
    M.was, M.auto_t = nil, nil
    I.save()
    return true
end
windower.register_event('prerender', function()
    local now, st = os.clock(), I.st()
    if st and M.settle and (now >= M.settle or now < M.settle - 5) then M.settle = nil; if st.set_on then st.set_sum = sum(); I.save() end M.diff, M.diff_t = false, now end      -- (put on a moment ago: everything has had its say)
    if not st or M.auto_t and now - M.auto_t < 1 and now >= M.auto_t then return end
    M.auto_t = now
    if type(st.set_auto) ~= 'table' or not any_auto() then M.was = nil; return end
    local W = I.W()
    if W and W.open or I.zoning and I.zoning() then return end      -- (not while you're at the settings)
    local n = M.wanted(now)
    if n == M.was then return end
    M.was = n
    if n and n ~= st.set_on and find(n) == n then M.use(n) end
end)
---- //libra set ...
function M.command(a)
    local w = (a[1] or ''):lower()
    local rest = table.concat(a, ' ', 2)
    local function on(n) return 'Set: ' .. n .. (M.is_ready(n) and '. What you had: //libra set back' or '.') end
    if w == '' or w == 'list' then
        local l, r = M.list(true), {}
        for _, q in ipairs(M.ready()) do r[#r + 1] = q.name end
        I.msg('Ready-made sets to try: ' .. table.concat(r, ', ') .. '.')
        I.msg((#l == 0 and 'Yours: none yet (//libra set save <name>)' or 'Yours: ' .. table.concat(l, ', ')) .. '. Now: ' .. (I.st().set_on or 'none') .. '. //libra set <name> | normal | back | next')
    elseif w == 'save' then
        local n, why = M.save(rest ~= '' and rest or I.st().set_on and not M.is_ready(I.st().set_on) and I.st().set_on or 'Set 1', M.what, M.parts); I.msg(n and 'Kept as "' .. n .. '".' or why .. '.')
    elseif w == 'delete' then local n = M.drop(rest); I.msg(n and 'Deleted "' .. n .. '".' or 'No set of yours called that.')
    elseif (w == 'rename' or w == 'name') and rest ~= '' then local n, why = M.rename(rest); I.msg(n and 'It\'s called "' .. n .. '" now.' or why .. '.')
    elseif w == 'back' then I.msg(M.back() and 'As it was before.' or 'Nothing to go back to.')
    elseif w == 'next' or w == 'prev' then local n = M.step(w == 'next' and 1 or -1); I.msg(n and on(n) or 'No sets yet. //libra set save <name>')
    elseif w == 'all' and rest ~= '' then local n = M.use(rest); if n then M.everyone(n) end I.msg(n and 'Set, on all your characters: ' .. n .. '.' or 'No set called that.')
    else local n = M.use(table.concat(a, ' ')); I.msg(n and on(n) or 'No set called that. //libra set list') end
    local W = I.W()
    if W and W.open then W.dirty = true end
end
---- its page
local function faces(n, t)                               -- a few pictures of what's in it: how things die, a shield, the fallen
    if by_name[n] then return by_name[n].pics end
    local l, X, parts = {}, I.ground and I.ground(), parts_of(t)
    local sh = type(t.st.over) == 'table' and type(t.st.over.shields) == 'table' and t.st.over.shields or {}
    local by = type(sh.by) == 'table' and sh.by or {}
    if parts.kills then
        local ok, pic = pcall(function() return X.shields.death_pic(by.x_mob or X.shields.look(t.st.over, 'x_mob')) end)
        l[#l + 1] = ok and pic or 'orbs'
        local ko = by.k_me
        l[#l + 1] = type(ko) == 'table' and (ko.shape == 'guard' and 'a_' .. tostring(ko.guard) or tostring(ko.shape)) or 'skull'
    end
    if parts.shields then for _, k in ipairs({'haste', 'stoneskin', 'shadows'}) do local u = by[k]; if #l < 3 and type(u) == 'table' and u.on then l[#l + 1] = tostring(u.shape) end end end
    if parts.holo and #l < 3 then l[#l + 1] = 'h_burst' end
    return l
end
local function words(n, t)
    if by_name[n] then return by_name[n].words end
    if t.what == 'all' then return 'All Of Libra' end
    local l, p = {}, parts_of(t)
    for _, q in ipairs(M.PARTS) do if p[q[1]] then l[#l + 1] = q[2]:match('^(%S+)') end end
    return table.concat(l, ', ')
end
function M.tile(p, A, n, x, y, w, h, id, gold)           -- a small one, for the Basics page: picture and name
    local on, hot, q = I.st().set_on == n, p.hover == id, by_name[n]
    p.fill(x, y, w, h, on and gold or hot and p.bcol or p.edge); p.fill(x, y, w, h, hot and p.hov or p.tile, 1)
    local pic = PICK .. q.pics[1] .. '.png'
    if windower.file_exists(pic) then p.icon(x + w / 2 - 18, y + 7, 36, pic, hot and p.hov or p.tile, false) end
    local l = I.wrap(n, 7.5, w - 6, 2)
    for i, s in ipairs(l) do p.lab(x + w / 2, y + (#l == 1 and 58 or 46 + i * 12), s, 7.5, on and gold or {240, 240, 245}, 'c') end
    p.hit(x, y, w, h, id, function() I.snd(false); M.use(n); A.changed() end, q.words .. '. What you had: Go Back, on the Sets page')
end
local function put_on(n) M.sure = nil; local ok = M.use(n); M.say = ok and 'Now: ' .. n or n .. ' couldn\'t be read'; if ok and M.all then M.everyone(n) end if ok then M.play = M.play ~= false end end
function M.page(p, A, y0, q)
    local st, WD, L1, L2, H = I.st(), A.WD, A.L1, A.L2, q.h or 488
    local GOLD, SND, W = q.gold, q.snd, I.W()
    local WHITE = {240, 240, 245}
    M.ready()
    local mine = M.list()
    ---- left: which ones there are
    A.card(p, L1, y0, WD, H, 'Sets')
    A.choices(p, L1 + 60, y0 + 5, WD - 70, 'set_side_', {{'ready', 'Ready-Made', 'Looks to try on. What you have now is kept, and Go Back brings it back'}, {'mine', 'Yours (' .. #mine .. ')', 'The ones you keep yourself'}}, M.side, function(v) SND(false); M.side = v; A.changed() end)
    local l = {}
    if M.side == 'ready' then for _, k in ipairs(ready) do l[#l + 1] = k.name end else l = mine end
    local each = 8
    local pages = math.max(1, math.ceil(#l / each))
    M.ats = M.ats or {}
    local pg = U.clamp(M.ats[M.side] or 1, 1, pages)
    for i = 1, each do
        local n = l[(pg - 1) * each + i]
        if not n then break end
        local t, y, on = read(n), y0 + 31 + (i - 1) * 56, st.set_on == n
        local hot, own = p.hover == 'set_use_' .. i, M.side == 'mine'
        p.fill(L1 + 8, y, WD - 16, 52, on and GOLD or hot and p.bcol or p.edge); p.fill(L1 + 9, y + 1, WD - 18, 50, hot and p.hov or p.tile)
        if t then
            local ok, f = pcall(faces, n, t)
            for j, k in ipairs(ok and f or {}) do local pic = PICK .. k .. '.png'; if k == 'plain' then pic = HERE .. 'rings/plain.png' end if windower.file_exists(pic) then p.icon(L1 + 13 + (j - 1) * 31, y + 12, 28, pic, hot and p.hov or p.tile, false) end end
            local room = own and 108 or 174
            p.lab(L1 + 112, y + 15, A.cut(n, 10, room), 10, on and GOLD or WHITE)
            for j, s in ipairs(I.wrap(words(n, t), 7.5, room, 2)) do p.lab(L1 + 112, y + 20 + j * 11, s, 7.5, p.soft) end
            p.hit(L1 + 8, y, WD - 16, 52, 'set_use_' .. i, function() SND(false); put_on(n); A.changed() end, 'Click: change to it' .. (M.all and ', on all your characters' or '') .. (own and '' or '. What you have now is kept: Go Back'))
        else p.lab(L1 + 20, y + 26, A.cut(n, 10, 180) .. ': can\'t be read', 9, p.soft) end
        if own then
            p.button(L1 + WD - 76, y + 5, 62, 19, 'set_over_' .. i, 'Save Over', function() SND(false); M.sure = nil; local ok, why = M.save(n, t and t.what, t and t.what == 'parts' and parts_of(t) or nil); M.say = ok and n .. ': kept as it is now' or why; A.changed() end, false, nil, 'It becomes what you have now', 7.5)
            p.button(L1 + WD - 76, y + 28, 62, 19, 'set_del_' .. i, M.sure == n and 'Really?' or 'Delete', function() SND(true); if M.sure == n then M.drop(n); M.sure, M.say = nil, n .. ': deleted' else M.sure = n end A.changed() end, M.sure == n, nil, 'Click twice', 7.5)
        end
    end
    if #l == 0 then
        p.lab(L1 + WD / 2, y0 + 190, 'None Yet', 11, WHITE, 'c')
        p.lab(L1 + WD / 2, y0 + 212, 'Make everything as you like it,', 9, p.soft, 'c'); p.lab(L1 + WD / 2, y0 + 228, 'then Keep on the right', 9, p.soft, 'c')
    end
    if pages > 1 then A.pager(p, L1 + 8, y0 + H - 26, WD - 16, 'set_page', pg, pages, function(n) M.ats[M.side] = n end) end
    ---- right
    A.card(p, L2, y0, WD, H, nil)
    A.choices(p, L2 + 10, y0 + 5, WD - 20, 'set_tab_', {{'now', 'Now', 'What\'s on, and what happens when you change'}, {'keep', 'Keep', 'Keep what you have now under a name'}, {'auto', 'By Itself', 'Changes with your job, in town, or in a big fight'}, {'type', 'Commands'}}, M.tab, function(v) SND(false); M.tab = v; A.changed() end)
    local y = y0 + 36
    if M.tab == 'now' then
        local dif = M.changed()
        p.fill(L2 + 10, y, WD - 20, 58, p.edge); p.fill(L2 + 10, y, WD - 20, 58, p.tile, 1)
        p.lab(L2 + WD / 2, y + 21, st.set_on or 'None Of Them', 13, GOLD, 'c')
        p.lab(L2 + WD / 2, y + 43, not st.set_on and 'Your settings, in no set yet' or dif and 'Changed since you put it on' or 'Just as it was kept', 8.5, dif and {255, 190, 90} or p.soft, 'c')
        y = y + 68
        p.button(L2 + 12, y, 136, 26, 'set_prev', '< The One Before', function() SND(false); local n = M.step(-1, M.side == 'ready'); if n and M.all then M.everyone(n) end M.say = n and 'Now: ' .. n; A.changed() end, false, nil, nil, 8.5)
        p.button(L2 + 156, y, 136, 26, 'set_next', 'The Next One >', function() SND(false); local n = M.step(1, M.side == 'ready'); if n and M.all then M.everyone(n) end M.say = n and 'Now: ' .. n; A.changed() end, false, nil, nil, 8.5)
        y = y + 34
        p.button(L2 + 12, y, WD - 24, 26, 'set_back', 'Go Back To What I Had', function() SND(true); M.say = M.back() and 'As it was before' or 'Nothing to go back to'; A.changed() end, false, M.has_back() and GOLD or nil, 'What you had before the last change, or before you began trying the ready-made ones. It\'s there after a reload too', 9.5)
        y = y + 34
        p.button(L2 + 12, y, WD - 24, 26, 'set_normal', 'Back To Normal', function() SND(true); put_on('Normal'); A.changed() end, false, nil, 'All of Libra as it starts for somebody new. Your places stay. //libra set normal', 9.5)
        y = y + 40
        local me = setmetatable({}, {__index = function(_, k) if k == 'places' then return st.set_places ~= false end return M[k] or false end, __newindex = function(_, k, v) if k == 'places' then st.set_places = v else M[k] = v end end})
        A.line(p, L2, y, WD, {'s', me, 'play', 'Play It On Me', 'While this page is open: what\'s in it, one after another, on you or your target'}, 'Set5')
        A.line(p, L2, y + 23, WD, {'s', me, 'places', 'Places Too', 'With one of yours the bars go where they were in it. Off: they stay where they are'}, 'Set3')
        A.line(p, L2, y + 46, WD, {'s', me, 'all', 'On All My Characters', 'Your other game windows change to it too'}, 'Set4')
        y = y + 82
        if M.play then p.lab(L2 + WD / 2, y, M.playing and 'Playing: ' .. M.playing or 'Nothing in it to play', 9.5, WHITE, 'c') end
        p.lab(L2 + WD / 2, y + 26, M.say or '', 9.5, GOLD, 'c')
    elseif M.tab == 'keep' then
        local names = {}
        for _, n in ipairs(M.NAMES) do names[#names + 1] = {n, n} end
        M.name = M.name or 'Everyday'
        local have = false
        for _, n in ipairs(names) do if n[1] == M.name then have = true end end
        for _, n in ipairs(mine) do local is = false; for _, k in ipairs(names) do if k[1] == n then is = true end end if not is then names[#names + 1] = {n, n, 'One of yours'} end end
        A.line(p, L2, y, WD, {'d', 'Its Name', names, M.name, function(v) M.name = v end, 'Any name of your own: //libra set save <name>', #names > 14 and 2 or 1}, 'Set1')
        y = y + 32
        p.lab(L2 + 12, y + 6, 'What Goes In', 9.5, GOLD)
        y = y + 18
        if not M.parts then M.parts = {}; for k in pairs(ALL) do M.parts[k] = true end end
        for i, k in ipairs(M.PARTS) do
            A.line(p, L2, y, WD, {'s', M.parts, k[1], k[2], (k[3] and k[3] .. '. ' or '') .. 'Off: it stays as it is when you change to this set', nil, function(v) M.parts[k[1]] = v or nil; M.what = nil end}, 'SetPart' .. i)
            y = y + 23
        end
        y = y + 10
        p.button(L2 + 12, y, 136, 22, 'set_part_all', 'All Of It', function() SND(false); for k in pairs(ALL) do M.parts[k] = true end M.what = nil; A.changed() end, false, nil, nil, 8.5)
        p.button(L2 + 156, y, 136, 22, 'set_part_fx', 'Only Effects', function() SND(false); M.parts = parts_of({what = 'fx'}); M.what = nil; A.changed() end, false, nil, 'Rings, shields, kills and holograms', 8.5)
        y = y + 34
        local there = find(M.name, true)
        p.button(L2 + 12, y, WD - 24, 30, 'set_save', there and 'Save Over ' .. there or 'Save As ' .. M.name, function() SND(false); local n, why = M.save(M.name, M.what, M.parts); M.say = n and n .. ': kept' or why; if n then M.side = 'mine' end A.changed() end, false, GOLD, nil, 10.5)
        y = y + 44
        p.lab(L2 + WD / 2, y, M.say or '', 9.5, GOLD, 'c')
        p.lab(L2 + WD / 2, y + 26, 'Any name of your own:', 8.5, p.soft, 'c'); p.lab(L2 + WD / 2, y + 42, '//libra set save <name>', 9, WHITE, 'c')
    elseif M.tab == 'auto' then
        local a, job = M.auto(), (windower.ffxi.get_player() or {}).main_job or ''
        local none, any = {{'', 'No Change'}}, {}
        for _, n in ipairs(mine) do none[#none + 1] = {n, n, 'One of yours'} end
        for _, k in ipairs(ready) do none[#none + 1] = {k.name, k.name, k.words} end
        for i = 2, #none do any[#any + 1] = none[i] end
        local function pick(k, j) return function(v) local ok, why = M.set_auto(k, v ~= '' and v or nil, j); if not ok then M.say = why end end end
        local cols = #none > 14 and 2 or 1
        A.line(p, L2, y, WD, {'d', 'Big Fights', none, a.nm or '', pick('nm'), 'While you fight a notorious monster, and for 8 seconds after', cols}, 'Set6'); y = y + 25
        A.line(p, L2, y, WD, {'d', 'In Town', none, a.town or '', pick('town'), 'The cities, Jeuno, Adoulin, Whitegate, your Mog Garden ...', cols}, 'Set7'); y = y + 25
        A.line(p, L2, y, WD, {'d', 'As ' .. (job ~= '' and job or 'This Job'), none, a.job[job] or '', pick('job', job), 'On the job you\'re on now. Change jobs, and choose one for that too', cols}, 'Set8'); y = y + 25
        if any_auto() then A.line(p, L2, y, WD, {'d', 'Otherwise', any, st.set_rest or '', pick('rest'), 'The rest of the time', cols}, 'Set9'); y = y + 25 end
        y = y + 8
        local jobs = {}
        for k, v in pairs(a.job) do if k ~= job then jobs[#jobs + 1] = k .. ': ' .. v end end
        table.sort(jobs)
        if #jobs > 0 then p.lab(L2 + 12, y + 8, 'Your Other Jobs', 9.5, GOLD); y = y + 24; for i = 1, math.min(8, #jobs) do p.lab(L2 + 12, y + 4, jobs[i], 8.5, WHITE); y = y + 16 end if #jobs > 8 then p.lab(L2 + 12, y + 4, 'And ' .. #jobs - 8 .. ' more', 8.5, p.soft); y = y + 16 end y = y + 10 end
        if any_auto() then
            p.button(L2 + 12, y, WD - 24, 24, 'set_auto_off', 'Stop Changing By Itself', function() SND(true); st.set_auto, st.set_rest = nil, nil; M.was = nil; I.save(); A.changed() end, false, nil, 'What\'s on now stays on', 9)
            y = y + 38
        end
        if M.say then p.lab(L2 + WD / 2, y, M.say, 9, GOLD, 'c'); y = y + 22 end
        for _, s in ipairs(I.wrap('A big fight comes first, then town, then your job. It never changes while this window is open. Changes you made to a set are gone when another goes on: keep them with Save Over.', 8.5, WD - 28, 5)) do p.lab(L2 + 14, y + 6, s, 8.5, p.soft); y = y + 15 end
    else
        for _, w in ipairs({{'//libra set diamond dust', 'Change To It. Part Of The Name Will Do'}, {'//libra set normal', 'How Libra Starts (Off Does The Same)'}, {'//libra set back', 'What You Had'}, {'//libra set next', 'The Next One'}, {'//libra set all quiet', 'On All Your Characters'},
            {'//libra set save my own name', 'Keep What You Have'}, {'//libra set rename new name', 'Rename The One That\'s On'}, {'//libra set delete quiet', 'Delete One Of Yours'}, {'//libra set list', 'All Their Names'}}) do
            p.lab(L2 + 14, y + 6, w[1], 9.5, GOLD); p.lab(L2 + 14, y + 23, w[2], 8.5, WHITE)
            y = y + 46
        end
    end
end
return M

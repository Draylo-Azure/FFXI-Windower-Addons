local raise = raise or error      -- (see InvSpacePlus.lua: the logger library's error() only prints)
--[[
    porter - Storage Slips and the Porter Moogle, for JobChangePlus and InvSpacePlus (the same file in both:
    a change to one goes in the other).
    Copyright (c) 2026, Draylo. BSD-style: keep this notice and the one below.

    How the Porter Moogle's two menus are answered comes from PorterPacker by Ivaar; which bit of a slip is which
    piece comes from Windower's slips library. New here: slips may stay in the Satchel, Sack or Case (each one is taken
    out, used and put back), gear can come from and go to the wardrobes, and every step is checked before the next.

    Everything that waits runs inside one coroutine which the addon resumes each frame (P.tick).
]]
local res = require('resources')
local P = {st = 0, SLIPBAGS = {0, 5, 6, 7}, HOUSE = {1, 9, 4, 2}, WARD = {8, 10, 11, 12, 13, 14, 15, 16}}
-- st: 0 nothing, 1 traded, 2 the moogle's menu is open, 3 closing it

-- the menu that gives gear back, per area (the one that takes it is the number before)
P.MENU = {[26] = 621, [50] = 959, [53] = 330, [80] = 661, [87] = 603, [94] = 525, [231] = 874, [235] = 547, [240] = 870,
    [245] = 10106, [247] = 138, [248] = 1139, [249] = 338, [250] = 309, [252] = 246, [256] = 43, [280] = 802, [279] = 13, [298] = 13}

---------------------------------------------------------------- which piece goes on which slip
P.slips, P.at, P.name, P.ids, P.slots = {}, {}, {}, {}, {}
function P.load(path)
    local fn = loadfile(path .. 'gearnames.lua')
    local known = fn and fn() or {}
    for n, s in pairs(res.slips) do
        if type(n) == 'number' then
            P.slips[n] = {id = s.item_id, items = s.items}
            for i, id in ipairs(s.items) do
                if id ~= 0 then
                    P.at[id] = {n, i - 1}
                    local k = known[id]
                    if not k then local it = res.items[id]; k = it and {it.en, it.enl, it.slots and type(it.slots) == 'number' and it.slots or 0} end
                    if k then
                        P.name[id], P.slots[id] = k[1], k[3]
                        for _, s2 in ipairs({k[1]:lower(), k[2]:lower()}) do
                            local l = P.ids[s2] or {}
                            P.ids[s2] = l
                            local had
                            for _, x in ipairs(l) do had = had or x == id end
                            if not had then l[#l + 1] = id end
                        end
                    end
                end
            end
        end
    end
    P.slip_no = {}
    for n, s in pairs(P.slips) do P.slip_no[s.id] = n end
end
function P.canon(s) local l = P.ids[s:lower()]; return l and P.name[l[1]] or nil end

---------------------------------------------------------------- bags
function P.space(bag) local i = windower.ffxi.get_bag_info(bag); return i and i.enabled and i.max - i.count or 0 end
local function bag(b) return windower.ffxi.get_items(b) or {} end
function P.find(id, bags, idle)
    for _, b in ipairs(bags) do
        for slot, it in ipairs(bag(b)) do
            if it.id == id and (not idle or it.status == 0) then return b, it.slot or slot, it end
        end
    end
end
local function on(ext, bit0) return math.floor((ext:byte(math.floor(bit0 / 8) + 1) or 0) / 2 ^ (bit0 % 8)) % 2 == 1 end
-- (augmented pieces can't be stored, except the kinds the moogle takes)
function P.fits(it, n)
    local e = it.extdata or ''
    return n ~= 13 and e:byte(1) ~= 2 or (e:byte(2) or 0) % 128 >= 64 and (e:byte(12) or 0) >= 128
end
function P.scan()                                -- held[id] = {bag, slot, status}, slips[n] = {bag, slot, extdata}, any[id] = bag
    local r = {held = {}, slips = {}, any = {}}
    local order = {0, 8, 10, 11, 12, 13, 14, 15, 16, 5, 6, 7, 1, 9, 4, 2}
    for _, b in ipairs(order) do
        for slot, it in ipairs(bag(b)) do
            if it.id and it.id > 0 then
                r.any[it.id] = r.any[it.id] or b
                local n = P.slip_no[it.id]
                if n then r.slips[n] = r.slips[n] or {b, it.slot or slot, it.extdata or ''}
                elseif P.at[it.id] and not r.held[it.id] then r.held[it.id] = {b, it.slot or slot, it.status} end
            end
        end
    end
    return r
end
function P.stored(scan, id)                      -- the slip it's on, if any
    local a = P.at[id]
    local s = a and scan.slips[a[1]]
    return s and on(s[3], a[2]) and a[1] or nil
end

---------------------------------------------------------------- waiting
local clock = os.clock
function P.check() if P.halt then local h = P.halt; P.halt = nil; raise({say = h}, 0) end end
function P.wait(cond, secs)
    local till = clock() + secs
    while true do
        P.check()
        local v = cond()
        if v then return v end
        if clock() > till then return nil end
        coroutine.yield()
    end
end
function P.pause(secs) local till = clock() + secs; repeat coroutine.yield(); P.check() until clock() >= till end
-- the short rests between the slip steps themselves: half what they were (each step still waits for the game's
-- answer first). The addons' own waits (GearSwap loading, turns between characters) use P.pause and stay as they are.
P.pace = 0.5
P.say = nil                                      -- a function(text) told each step as it starts (InvSpacePlus's box); nil: quiet
local function say(t) if P.say then pcall(P.say, t) end end
local function bagname(b) local r = res.bags[b]; return r and r.en or 'bag' end
function P.step(secs) P.pause(secs * (P.pace or 1)) end
local function stop(s) raise({say = s}, 0) end

---------------------------------------------------------------- the moogle
function P.npc()
    local zone = windower.ffxi.get_info().zone
    if not P.MENU[zone] then return nil end
    local m = windower.ffxi.get_mob_by_name('Porter Moogle')
    if m and m.valid_target and m.is_npc and math.sqrt(m.distance) < 6 then return m, zone end
end
local function le(v, n) local t = {}; for i = 1, n do t[i] = string.char(v % 256); v = math.floor(v / 256) end; return table.concat(t) end
local function num(s, at, n) local v = 0; for i = n, 1, -1 do v = v * 256 + (s:byte(at + i) or 0) end; return v end     -- at: counted from 0
P.num = num
local function trade(list)                       -- list: {slot, count}
    local npc, zone = P.npc()
    if not npc then stop('The Porter Moogle is too far away.') end
    local s = le(0, 4) .. le(npc.id, 4)
    for i = 1, 8 do s = s .. le(list[i] and list[i][2] or 0, 4) end
    s = s .. le(0, 8)
    for i = 1, 8 do s = s .. le(list[i] and list[i][1] or 0, 1) end
    s = s .. le(0, 2) .. le(npc.index, 2) .. le(#list, 4)
    P.ev = {npc = npc.id, index = npc.index, zone = zone, menu = P.MENU[zone]}
    P.st = 1
    windower.packets.inject_outgoing(0x36, s)
end
local function option(v, auto)
    local e = P.ev
    windower.packets.inject_outgoing(0x5B, le(0, 4) .. le(e.npc, 4) .. le(v, 4) .. le(e.index, 2) .. le(auto, 2) .. le(e.zone, 2) .. le(e.mid, 2))
end
local function leave()                           -- closes the menu that gives gear back
    option(0x40000000, 0)
    P.st = 3
    if not P.wait(function() return P.st == 0 end, 8) then P.st = 0; stop('The Porter Moogle\'s menu didn\'t close. Wait a moment and try again.') end
    P.step(0.5)
end
function P.incoming(id, data)                    -- true: keep it from the game. A string: what the game gets instead
    if id == 0x034 and P.st == 1 then
        local e, menu = P.ev, num(data, 0x2C, 2)
        if num(data, 0x04, 4) ~= e.npc or num(data, 0x2A, 2) ~= e.zone then return end
        if menu == e.menu - 1 then               -- it takes the gear: the game answers this one by itself
            e.mid, e.mode, P.st = menu, 'store', 2
            if data:byte(0x0D) == 0 then return data:sub(1, 8) .. string.char(1, 0, 0, 0, 1) .. data:sub(0x0E) end
        elseif menu == e.menu then
            e.mid, e.mode, P.st = menu, 'get', 2
            e.bits, e.slip = data:sub(0x09, 0x20), num(data, 0x24, 4) + 1
            return true
        end
    elseif id == 0x05C and P.st == 2 and P.ev.mode == 'get' then P.ev.bits = data:sub(0x05, 0x1C)
    elseif id == 0x052 and P.st ~= 0 then
        if P.st == 3 then P.st = 0
        elseif P.st == 2 and data:byte(5) == 2 then option(0x40000000, 0); P.st = 0 end
    end
end
function P.outgoing(id, injected) if id == 0x05B and not injected and P.st == 2 and P.ev.mode == 'store' then P.st = 3 end end

---------------------------------------------------------------- moving gear
P.bad = {}                                       -- pieces the moogle wouldn't take or give this time
local function carried(set, n, most)             -- pieces of slip n lying in the inventory
    local out, had = {}, {}
    for slot, it in ipairs(bag(0)) do
        if set[it.id] and it.status == 0 and P.at[it.id][1] == n and not P.bad[it.id] and not had[it.id] and P.fits(it, n) then
            had[it.id] = true
            out[#out + 1] = {it.slot or slot, 1, it.id}
            if #out >= most then break end
        end
    end
    return out
end
-- store, get: sets of item ids. What's to do, per slip
function P.plan(store, get, o)
    local scan, by, why = P.scan(), {}, {}
    local function slot(n) by[n] = by[n] or {n = n, store = {}, get = {}, ns = 0, ng = 0}; return by[n] end
    local from = {0}
    if o.wardrobes then for _, b in ipairs(P.WARD) do from[#from + 1] = b end end
    for _, b in ipairs(from) do
        for _, it in ipairs(bag(b)) do
            if store[it.id] and not get[it.id] and P.at[it.id] then
                local n = P.at[it.id][1]
                if not P.bad[it.id] and P.fits(it, n) and not P.stored(scan, it.id) then
                    if it.status ~= 0 then why.worn = (why.worn or 0) + 1
                    elseif not slot(n).store[it.id] then by[n].store[it.id] = true; by[n].ns = by[n].ns + 1 end
                end
            end
        end
    end
    for id in pairs(get) do
        local n = not scan.held[id] and not P.bad[id] and P.stored(scan, id)
        if n then slot(n).get[id] = true; by[n].ng = by[n].ng + 1 end
    end
    local list = {}
    for n, s in pairs(by) do
        local q = scan.slips[n]
        if not q then why.slip = why.slip or {}; why.slip[n] = 'not found'
        elseif q[1] ~= 0 and q[1] ~= 5 and q[1] ~= 6 and q[1] ~= 7 then why.slip = why.slip or {}; why.slip[n] = 'in the ' .. res.bags[q[1]].en
        else s.bag = q[1]; list[#list + 1] = s end
    end
    table.sort(list, function(a, b) if a.ns - a.ng ~= b.ns - b.ng then return a.ns - a.ng > b.ns - b.ng end; return a.n < b.n end)
    return list, why
end
local function slip_home()                       -- the slip goes back to its bag (or another one with room)
    local h = P.held
    if not h then return end
    P.held = nil
    if h.home == 0 then return end
    local b, slot = P.find(h.id, {0}, true)
    if not b then return end
    local to
    for _, t in ipairs({h.home, 5, 6, 7}) do if not to and P.space(t) > 0 then to = t end end
    if not to then return end
    say(('Putting Slip %02d back in the %s'):format(P.slip_no[h.id] or 0, bagname(to)))
    windower.ffxi.put_item(to, slot, 1)
    P.wait(function() return not P.find(h.id, {0}) end, 5)
    P.step(0.35)
end
local function one_slip(s, o, note)
    local id = P.slips[s.n].id
    local b, slot = P.find(id, P.SLIPBAGS, true)
    if not b then return end
    if b ~= 0 then
        if P.space(0) < 1 then stop('Your inventory is full: one free slot is needed to take a slip out.') end
        P.held = {id = id, home = o.home or b}
        say(('Taking Slip %02d out of the %s'):format(s.n, bagname(b)))
        windower.ffxi.get_item(b, slot, 1)
        if not P.wait(function() return P.find(id, {0}) end, 5) then P.held = nil; stop(('Slip %02d didn\'t come out of its bag.'):format(s.n)) end
        P.step(0.4)
    else P.held = {id = id, home = o.home or 0} end
    local function slip() local _, at = P.find(id, {0}, true); if not at then stop(('Slip %02d is gone from the inventory.'):format(s.n)) end; return {at, 1} end
    -- what's put away, seven at a time
    while true do
        local batch = carried(s.store, s.n, 7)
        if #batch < 7 and o.wardrobes then       -- more of it in the wardrobes
            say('Bringing pieces from the wardrobes')
            local room, came = math.min(7 - #batch, P.space(0)), 0
            for _, w in ipairs(P.WARD) do
                for at, it in ipairs(bag(w)) do
                    if came < room and s.store[it.id] and it.status == 0 and not P.bad[it.id] and P.fits(it, s.n) and not P.find(it.id, {0}) then
                        windower.ffxi.get_item(w, it.slot or at, 1)
                        came = came + 1
                        if not P.wait(function() return P.find(it.id, {0}) end, 4) then P.bad[it.id] = true end
                        P.step(0.25)
                    end
                end
            end
            if came > 0 then batch = carried(s.store, s.n, 7) end
        end
        if #batch == 0 then break end
        say(('Trading %d to the Porter Moogle (Slip %02d)'):format(#batch, s.n))
        local list = {slip()}
        for _, q in ipairs(batch) do list[#list + 1] = q end
        trade(list)
        if not P.wait(function() return P.st == 0 end, 12) then P.st = 0; stop('The Porter Moogle didn\'t answer.') end
        P.wait(function() for _, q in ipairs(batch) do if P.find(q[3], {0}) then return false end end; return true end, 3)
        for _, q in ipairs(batch) do
            if P.find(q[3], {0}) then P.bad[q[3]] = true else P.done_store = P.done_store + 1; note('store', P.name[q[3]], nil, q[3]) end
        end
        P.step(0.4)
    end
    -- what's taken out
    local left = {}
    for q in pairs(s.get) do left[q] = true end
    local to = o.to and o.to ~= 0 and o.to or nil
    local keep = math.max(0, o.keep - (P.held.home ~= 0 and 1 or 0))          -- (the slip itself makes room again when it goes)
    while next(left) and P.space(0) > keep do
        trade({slip()})
        if not P.wait(function() return P.st ~= 1 end, 8) then P.st = 0; stop('The Porter Moogle didn\'t answer.') end
        if P.st ~= 2 or P.ev.mode ~= 'get' then P.st = 0; stop('The Porter Moogle said something else than expected.') end
        local room, got, items = P.space(0) - keep, {}, P.slips[s.n].items
        if P.ev.slip ~= s.n then leave(); stop('The Porter Moogle showed another slip than expected.') end
        P.step(0.3)
        while room > 0 do
            local at, pick, bit0 = 0, nil, nil
            for i = 0, 191 do
                if on(P.ev.bits, i) then
                    local q = items[i + 1]
                    if q and left[q] then pick, bit0 = q, i; break end
                    at = at + 1
                end
            end
            if not pick then break end
            option(at, 1)
            left[pick] = nil
            if P.wait(function() return P.st ~= 2 or not on(P.ev.bits, bit0) end, 5) and P.st == 2 then
                room = room - 1; got[#got + 1] = pick
                P.done_get = P.done_get + 1; note('get', P.name[pick], nil, pick)
            else P.bad[pick] = true end
            if P.st ~= 2 then break end
            P.step(0.15)
        end
        if P.st == 2 then leave() end
        if #got == 0 then break end
        P.wait(function() for _, q in ipairs(got) do if not P.find(q, {0}) then return false end end; return true end, 3)
        if to then                               -- on to the wardrobe picked for it
            for _, q in ipairs(got) do
                local f, at = P.find(q, {0}, true)
                if f and P.space(to) > 0 then
                    windower.ffxi.put_item(to, at, 1)
                    P.wait(function() return not P.find(q, {0}) end, 4)
                    P.step(0.25)
                end
            end
        end
    end
    slip_home()
end
-- the whole thing. o = {wardrobes, home, to, keep}. Returns how many were put away and taken out, and why some weren't
function P.work(store, get, o, note)
    P.bad, P.done_store, P.done_get = {}, 0, 0
    local why
    for _ = 1, 4 do
        local list
        list, why = P.plan(store, get, o)
        if #list == 0 then break end
        local before = P.done_store + P.done_get
        local all = 0
        for _, s in ipairs(list) do all = all + s.ns + s.ng end
        note('plan', nil, all + before)
        for _, s in ipairs(list) do note('slip', s.n); one_slip(s, o, note) end
        if P.done_store + P.done_get == before then
            if next(get) and P.space(0) <= o.keep then why.full = true end
            break
        end
    end
    for id in pairs(P.bad) do why.refused = why.refused or {}; why.refused[#why.refused + 1] = P.name[id] end
    return P.done_store, P.done_get, why
end
function P.tidy()                                -- after a stop or an error: menu closed, slip back in its bag
    P.halt = nil
    if P.st == 2 and P.ev.mode == 'get' then option(0x40000000, 0); P.st = 3 end
    P.wait(function() return P.st == 0 end, 8)
    P.st = 0
    P.step(0.5)
    slip_home()
end
return P

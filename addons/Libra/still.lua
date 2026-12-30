--[[ still.lua: a petrified monster stands completely still, as a terrorized one does.
     The game has a mark of its own for that, in what the server tells it about a monster (0x00E, byte 0x28, 0x10: its motions stop). It isn't always set for petrify: here it is, for as long
     as Libra knows the monster is petrified. Only what this game itself is told is changed; nothing goes to the server.
     The files that come in are only read as bytes. ]]
local I = ...
local D = I.D
local M = {}
local STONE, STOP = 7, 16
local last = {}                                          -- a monster's index -> {id, the last update that said how it is, as the server sent it}
local held = {}                                          -- index -> {id, since, x, y}: those who stand still because of this
local freed = {}                                         -- id -> which petrify it moved in all the same: that one's over, whatever was said
local doze = {}                                          -- index -> {id, when it's to stop, stopped}: tried out by hand (//libra shield doze)
local statue = {}                                        -- index -> {id, until when, how it stood, when it's to stop}: killed, and it stays standing for the cut. With a 4th: it begins to die first, and stops then
local noted, fresh = {}, false                           -- what became of the last ones, for data/still_<name>.txt
local function note(id, index, what)
    local m = windower.ffxi.get_mob_by_index(index)
    noted[#noted + 1] = ('%s  %s (%d)  %s  %s'):format(os.date('%H:%M:%S'), m and m.name or '?', index, type(m and m.models) == 'table' and tostring(m.models[1]) or '-', what)
    while #noted > 120 do table.remove(noted, 1) end
    fresh = true
end
local mine = false                                       -- (its own words coming by)
local function now_() return os.clock() end
local function on() return I.st and I.st() and true or false end
local function has(b, f) return math.floor(b / f) % 2 == 1 end
local function u16(d, at) return d:byte(at + 1) + d:byte(at + 2) * 256 end
local function u32(d, at) return u16(d, at) + u16(d, at + 2) * 65536 end
local SLEEP = {2, 19, 193}
local function set(k) local st = I.st and I.st(); local s = st and type(st.over) == 'table' and st.over.shields; return st and not (type(s) == 'table' and s[k] == false) end
local function stone(id)                                 -- the petrify on it, or its sleep, if there is one and it's to show
    local l = D.mobs and D.mobs[id]
    if not l then return nil end
    local e = set('still') and l[STONE]
    if not e and set('slump') then for _, k in ipairs(SLEEP) do e = e or l[k] end end
    if type(e) ~= 'table' or freed[id] and freed[id] == (e.start or 0) then return nil end
    return e
end
function M.dozes() local t = {}; for _, z in pairs(doze) do if z[4] then t[z[1]] = true end end return t end
function M.asleep(id) for _, z in pairs(doze) do if z[4] and z[1] == id then return true end end if not set('slump') then return false end local l = D.mobs and D.mobs[id]; if l and not l[STONE] then for _, k in ipairs(SLEEP) do local e = l[k]; if type(e) == 'table' and freed[id] ~= (e.start or 0) then return true end end end return false end
local function stopped(d) local b = d:byte(0x29); return has(b, STOP) and d or d:sub(1, 0x28) .. string.char(b + STOP) .. d:sub(0x2A) end
local function tell(index, stop)                         -- the game hears again how that monster is: the same words, with the mark or as they were
    local q = last[index]
    if not q or q[2]:byte(0x1F) == 0 then return false end
    local m = windower.ffxi.get_mob_by_index(index)
    if not m or m.id ~= q[1] or not m.valid_target or (m.hpp or 0) <= 0 then return false end
    local d = q[2]
    d = d:sub(1, 2) .. '\0\0' .. d:sub(5, 0x0A) .. string.char(4) .. d:sub(0x0C)      -- (4: only how it is. Not where, whose, or what it looks like)
    mine = true
    local ok = pcall(windower.packets.inject_incoming, 0x00E, stop and stopped(d) or d)
    mine = false
    return ok
end
-- the blow has fallen: it stops as it is, and the game isn't told yet that it's dead (its body only: its HP is 0 at once). After `secs` it hears it all the same
local function truth(index)
    local q = last[index]; statue[index] = nil
    if not q then return end
    local d = q[2]; mine = true
    pcall(windower.packets.inject_incoming, 0x00E, d:sub(1, 2) .. '\0\0' .. d:sub(5, 0x0A) .. string.char(4) .. d:sub(0x0C)); mine = false
end
local function u32s(n) local t = {}; for i = 1, 4 do t[i] = string.char(n % 256); n = math.floor(n / 256) end return table.concat(t) end
local function plays(m, what)                            -- one of its model's own animations, by name: 'dead' its collapse, 'corp' lying down
    local at = string.char(m.index % 256, math.floor(m.index / 256))
    mine = true
    local ok = pcall(windower.packets.inject_incoming, 0x038, '\56\10\0\0' .. u32s(m.id) .. u32s(m.id) .. what .. at .. at)
    mine = false
    return ok
end
function M.statue(m, secs, after)                        -- after: it begins to fall, and stops so many seconds into it
    if not m or not m.index or m.status == 2 or m.status == 3 then return false end      -- (it's falling already)
    local q = last[m.index]
    if not q or q[1] ~= m.id then return false end
    local how = q[2]:byte(0x20)
    statue[m.index] = {m.id, os.clock() + secs, (how == 2 or how == 3) and 1 or how, after and os.clock() + after or nil}
    if after then plays(m, 'dead') else tell(m.index, true) end
    return true
end
local function halt(index, z)                            -- (it's dead by now, but the game hasn't been told: how it stood, with the mark)
    local q = last[index]; z[4] = nil
    if not q or q[1] ~= z[1] then return end
    local d = q[2]; d = d:sub(1, 2) .. '\0\0' .. d:sub(5, 0x0A) .. string.char(4) .. d:sub(0x0C, 0x1F) .. string.char(z[3]) .. d:sub(0x21)
    mine = true; pcall(windower.packets.inject_incoming, 0x00E, stopped(d)); mine = false
end
function M.stands(id) for _, z in pairs(statue) do if z[1] == id then return true end end return false end
local function let_go(index, say) if held[index] then held[index] = nil; if say then tell(index, false) end end end
function M.clear() last, held, freed, doze, statue = {}, {}, {}, {}, {} end
function M.held(index) return held[index] ~= nil end
function M.chunk(id, data, modified, injected)
    if mine then return end
    if id == 0x00A or id == 0x00B then M.clear() return end
    if id == 0x028 and #data >= 13 and next(held) then   -- it does something: it isn't stone any more
        local who, b10, b12 = u32(data, 5), data:byte(11), data:byte(13)
        local cat, param = math.floor(b10 / 4) % 16, math.floor(b10 / 64) + data:byte(12) * 4 + b12 % 64 * 1024
        for i, h in pairs(held) do
            if h[1] == who then
                local e = stone(who)
                -- (but what it was at as it turned to stone is broken off, and the game says that the same way: a caster's spell)
                if e and param == 28787 then held[i] = nil; note(who, i, 'its cast was broken off: held again')
                elseif e and now_() - (e.start or 0) < 0.6 then note(who, i, 'something it had begun before')
                else freed[who] = e and (e.start or 0) or nil; note(who, i, 'let go: it acts (' .. cat .. ', ' .. param .. ')'); let_go(i, true) end
                break
            end
        end
        return
    end
    if id ~= 0x00E or #data < 0x2C or injected then return end
    local who, index, what = u32(data, 4), u16(data, 8), data:byte(0x0B)
    if has(what, 32) then last[index], held[index] = nil, nil return end      -- (gone)
    local m = has(what, 4)
    if m then last[index] = {who, data}
    elseif last[index] and last[index][1] == who and (has(what, 1) or has(what, 2)) then      -- (part of how it is comes with the others too: kept up with)
        local d = last[index][2]; last[index][2] = d:sub(1, 0x20) .. data:sub(0x21, 0x24) .. d:sub(0x25)
    end
    local z = statue[index]
    if m and z and z[1] == who then
        if data:byte(0x1F) > 0 and data:byte(0x20) ~= 2 and data:byte(0x20) ~= 3 and os.clock() > z[2] - 3 then statue[index] = nil      -- (it's alive after all)
        else local out = type(modified) == 'string' and #modified == #data and modified or data; out = out:sub(1, 0x1F) .. string.char(z[3]) .. out:sub(0x21); return z[4] and out or stopped(out) end
    end
    if m and data:byte(0x1F) > 0 and doze[index] and doze[index][1] == who and doze[index][3] then return stopped(type(modified) == 'string' and #modified == #data and modified or data) end
    if m and data:byte(0x1F) > 0 and D.is_enemy(who) and stone(who) and on() then
        local out = type(modified) == 'string' and #modified == #data and modified or data
        if not held[index] then held[index] = {who, os.clock()} end
        return stopped(out)
    elseif m then held[index] = nil end
end
-- to try out: the target slumps, and stays as it is `secs` later. Only this game sees it. what: 'dead' its collapse, 'corp' lying down
function M.doze(what, secs)
    local m = windower.ffxi.get_mob_by_target('t')
    if not m or m.spawn_type ~= 16 or (m.hpp or 0) <= 0 or not m.index then return 'Target a living monster first.' end
    if what == 'off' then
        if not doze[m.index] then return 'That one is not dozing.' end
        doze[m.index] = nil; tell(m.index, false); return m.name .. ' wakes.'
    end
    if not last[m.index] or last[m.index][1] ~= m.id then return 'The game has said nothing about ' .. m.name .. ' yet: hit it once, or wait a moment, and try again.' end
    if doze[m.index] then tell(m.index, false) end
    if what == 'eyes' then doze[m.index] = {m.id, os.clock(), false, true}; return m.name .. ' dozes off. Only you see it. //libra shield doze off wakes it.' end      -- (as a monster put to sleep looks)
    local ok = plays(m, what)
    doze[m.index] = {m.id, os.clock() + secs, false}
    return ok and (m.name .. (what == 'corp' and ' lies down.' or (' slumps, and stops after %.1f seconds.'):format(secs))) or 'That did not work.'
end
local looked = 0
-- those it has just come over. Petrify: at once, so it stops in the middle of whatever it was doing. Sleep: once it has slumped
local function take(now)
    for id, mb in pairs(D.mobs or {}) do
        local e = type(mb) == 'table' and (mb[STONE] or mb[2] or mb[19] or mb[193]) and stone(id)
        if e and (e == mb[STONE] or not e.start or now - e.start > 0.35) and now >= (e.tried or 0) then
            local m = windower.ffxi.get_mob_by_id(id)
            if m and m.index and not held[m.index] and D.is_enemy(id) then
                if tell(m.index, true) then held[m.index] = {id, now}; note(id, m.index, 'held' .. (e.start and (' after %.2f'):format(now - e.start) or ''))
                else
                    e.tried = now + 0.1
                    if not last[m.index] and not e.unsaid then e.unsaid = true; note(id, m.index, 'the game has said nothing about it yet') end
                end
            end
        end
    end
end
function M.step(now)
    for index, z in pairs(statue) do if z[4] and (now >= z[4] or now < z[4] - 5) then halt(index, z) end end
    if next(D.mobs or {}) and on() then take(now) end    -- (every frame)
    if now >= looked and now - looked < 0.1 then return end
    looked = now
    for index, z in pairs(doze) do
        local m = windower.ffxi.get_mob_by_index(index)
        if not m or m.id ~= z[1] or (m.hpp or 0) <= 0 then doze[index] = nil elseif not z[3] and now >= z[2] then z[3] = tell(index, true) end
    end
    for index, z in pairs(statue) do if now >= z[2] or now < z[2] - 30 then truth(index) end end
    if not next(D.mobs or {}) and not next(held) then return end
    local ok = on()
    for index, h in pairs(held) do
        local m = windower.ffxi.get_mob_by_index(index)
        if not m or m.id ~= h[1] then held[index] = nil
        elseif not ok or not stone(h[1]) then let_go(index, true)
        else
            -- (hit on the run, it slides on to where the server has it: where it stands counts from when that's over. The mark once more by then too)
            if now - h[2] < 2.5 or not h[3] then h[3], h[4] = m.x or 0, m.y or 0 end
            if not h[5] and now - h[2] > 1 then h[5] = true; tell(index, true) end
            if now - h[2] > 2.5 and (math.abs((m.x or 0) - h[3]) + math.abs((m.y or 0) - h[4])) > 2 then freed[h[1]] = stone(h[1]).start or 0; note(h[1], index, 'let go: it walks'); let_go(index, true) end      -- (no stone does)
        end
    end
    for id in pairs(freed) do local l = D.mobs[id]; if not (l and (l[STONE] or l[2] or l[19] or l[193])) then freed[id] = nil end end
end
windower.register_event('incoming chunk', function(id, data, modified, injected)
    if id ~= 0x00E and id ~= 0x028 and id ~= 0x00A and id ~= 0x00B then return end
    local ok, out = pcall(M.chunk, id, data, modified, injected)
    if ok and out then return out end
end)
local wrote = 0
local function write(now)                                -- (a small file, five seconds after the last of it)
    if not fresh or now - wrote < 5 and now >= wrote then return end
    fresh, wrote = false, now
    local p = windower.ffxi.get_player()
    local f = p and io.open(windower.addon_path .. 'data/still_' .. p.name .. '.txt', 'w')
    if f then f:write(table.concat(noted, '\n'), '\n'); f:close() end
end
windower.register_event('prerender', function() local now = os.clock(); pcall(M.step, now); pcall(write, now) end)
windower.register_event('unload', function() for index in pairs(statue) do pcall(truth, index) end for index in pairs(doze) do pcall(tell, index, false) end for index in pairs(held) do pcall(let_go, index, true) end end)
return M

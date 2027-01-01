-- sneak.lua - two buttons beside the small map, Sneak and Invisible. Part of MiniMap.
-- A click puts it on you with the best thing you have (tiptoe.lua). In the events ticked in the settings (Sortie and Sheol to begin with)
-- it's for the whole party instead, if one of your own characters on this PC is a Scholar (main or sub job) with Accession: Light Arts if
-- they're not up, Accession, then the spell on itself. The number beside the buttons is how many stratagems that character has left.
-- A right-click asks for whom. Your windows tell each other over Windower's own messages between windows (this PC only).
return function(V, q)
local set, kit = q.set, q.kit
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil
q.DEFAULT.sneakbtn, q.DEFAULT.sneaker = true, ''
if set.sneakbtn == nil then set.sneakbtn = true end
set.sneaker = type(set.sneaker) == 'string' and set.sneaker or ''
V.TOGGLE.sneakbtn = 'Sneak and Invisible buttons beside the small map'
-- sn_in: where they're for the party, by Accession (events, or single zones as z<number>). sn_show: always there, or only there. How they're laid out, and how they look
for k, v in pairs({sn_in = '|sortie|sheol|', sn_place = 'edgel', sn_look = 'plain', sn_size = 100, sn_sneak = true, sn_invis = true, sn_book = true, sn_show = 'always', sn_click = 'me', sn_own = true}) do
    q.DEFAULT[k] = v
    if type(set[k]) ~= type(v) then set[k] = v end
end
local IMG = windower.addon_path .. 'img/'
local tt = loadfile(windower.addon_path .. 'tiptoe.lua')
if tt then tt()(V, q) end
local WHAT = {sneak = {id = 137, name = 'Sneak', mp = 12, img = 'sn_sneak.png'}, invis = {id = 136, name = 'Invisible', mp = 15, img = 'sn_invis.png'}}
local LIGHT, WHITE, ACCESSION = 358, 401, 366
local STUCK = {[2] = 'asleep', [7] = 'petrified', [10] = 'stunned', [14] = 'charmed', [17] = 'charmed', [19] = 'asleep', [28] = 'terrorized', [6] = 'silenced', [29] = 'muted', [16] = 'under Amnesia', [261] = 'impaired'}
local function me_() return windower.ffxi.get_player() end
local function sound(f) pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. f) end
local function has(b) for _, v in ipairs((me_() or {}).buffs or {}) do if v == b then return true end end return false end
local function send(...) windower.send_ipc_message('mmpx|' .. table.concat({...}, '|')) end

---------------------------------------------------------------- this character's stratagems (nil: no Accession here)
local function charges()
    local p = me_()
    local lv = p and (p.main_job == 'SCH' and p.main_job_level or p.sub_job == 'SCH' and p.sub_job_level) or 0
    if (lv or 0) < 40 then return nil end          -- (Accession: Scholar 40)
    if p.main_job_level and p.main_job_level < 25 then return nil end
    local most, unit = 2, 120
    if lv >= 90 then most, unit = 5, 48 elseif lv >= 70 then most, unit = 4, 60 elseif lv >= 50 then most, unit = 3, 80 end
    if p.main_job == 'SCH' and lv >= 99 and p.job_points and p.job_points.sch and (p.job_points.sch.jp_spent or 0) >= 550 then unit = 33 end
    local v = (windower.ffxi.get_ability_recasts() or {})[231] or 0
    if v <= 0 then return most, most, 0 end
    if v > most * unit + 2 then unit = v / most end
    local used = min(most, max(1, ceil(v / unit - 0.02)))
    return most - used, most, ceil(v - (used - 1) * unit)
end
V.stratagems = charges                             -- (for tests)

---------------------------------------------------------------- who can do it: told by each window, once a change and every 5 seconds
local HEARD, last, t_told, t_look = {}, '', 0, 0      -- name -> {left, most, next, t, zone, job}
local function tell(now)
    local left, most, nxt = charges()
    local n = q.who()
    if not n then return end
    if not left then
        if HEARD[n] then HEARD[n] = nil; send('sk', n, 'no') end
        last = ''
        return
    end
    local p = me_()
    HEARD[n] = {left = left, most = most, next = nxt, t = now, zone = q.zone_id() or 0, white = p.main_job == 'WHM', own = true}
    local key = left .. '/' .. most .. '/' .. (q.zone_id() or 0)
    if key ~= last or now - t_told > 5 then
        last, t_told = key, now
        send('sk', n, left, most, nxt, q.zone_id() or 0, p.main_job == 'WHM' and 1 or 0)
    end
end
local function caster()                            -- the one you chose, else in your zone, a White Mage first, else the most stratagems
    local best, name, now = nil, nil, os.clock()
    for n, h in pairs(HEARD) do
        if now - h.t < 14 then
            local s = (n:lower() == set.sneaker:lower() and 1000 or 0) + (h.zone == q.zone_id() and 100 or 0) + (h.white and 10 or 0) + h.left
            if not best or s > best or s == best and n < name then best, name = s, n end
        end
    end
    return name, name and HEARD[name]
end
V.sneak_caster = caster

---------------------------------------------------------------- doing it (in that character's own window)
local begin
local J, queue = nil, {}                           -- J = {what, step, t, tries, from}
local function answer(from, text)
    if from == q.who() then q.chat(text) else send('sr', from, (text:gsub('|', '/'))) end
end
local function finish(text)
    local j = J
    J = nil
    if text and j then answer(j.from, text) end
    last = ''                                      -- (tell the others the new number at once)
end
local function far()                               -- party members here that Accession won't reach (10 yalms)
    local me, out = q.me(), {}
    for _, k in ipairs({'p1', 'p2', 'p3', 'p4', 'p5'}) do
        local m = (windower.ffxi.get_party() or {})[k]
        if type(m) == 'table' and m.name and m.zone == q.zone_id() and me and me.x then
            local b = m.mob
            if not b or not b.x or (b.x - me.x) ^ 2 + (b.y - me.y) ^ 2 > 100 then out[#out + 1] = m.name end
        end
    end
    return out
end
local function why_not(w)
    local p, n = me_(), q.who() or 'It'
    if not p then return 'Not logged in.' end
    if (p.vitals and p.vitals.hp or 1) <= 0 or p.status == 2 or p.status == 3 then return n .. ' is down.' end
    for b, s in pairs(STUCK) do if has(b) then return n .. ' is ' .. s .. '.' end end
    if p.status == 5 or p.status == 85 or has(252) then return n .. ' is on a mount.' end
    if not (windower.ffxi.get_spells() or {})[w.id] then return n .. ' does not have ' .. w.name .. '.' end
    local left, _, nxt = charges()
    if not left then return n .. ' is not a Scholar with Accession now.' end
    if left < 1 and not has(ACCESSION) then return ('%s has no stratagems left. The next one is back in %d seconds.'):format(n, nxt) end
    if (p.vitals and p.vitals.mp or 0) < w.mp * 2 then return n .. ' is out of MP.' end      -- (Accession doubles what the spell takes)
    if not has(LIGHT) and not has(WHITE) and not has(ACCESSION) and ((windower.ffxi.get_ability_recasts() or {})[228] or 0) > 0 then return n .. "'s Light Arts is not ready yet." end
end
function begin(what, from, now)
    local w = WHAT[what]
    if not w then return end
    if J and J.what == what then return end
    if J then
        for _, e in ipairs(queue) do if e[1] == what then return end end
        queue[#queue + 1] = {what, from}
        return
    end
    local no = why_not(w)
    if no then answer(from, no); return end
    J = {what = what, w = w, from = from, tries = 0, step = 'arts', t = 0, start = now}
end
local function step(now)
    if not J then
        if #queue > 0 then local e = table.remove(queue, 1); begin(e[1], e[2], now) end
        return
    end
    if now - J.start > 25 then return finish(q.who() .. ' could not get ' .. J.w.name .. ' off.') end
    if now < J.t then return end
    local function use(cmd, wait)
        if J.tries >= 3 then return finish(q.who() .. ' could not get ' .. J.w.name .. ' off.') end
        J.tries = J.tries + 1; J.t = now + wait
        windower.ffxi.run(false)
        windower.send_command('input ' .. cmd)
    end
    if J.step == 'arts' then
        if has(LIGHT) or has(WHITE) or has(ACCESSION) then J.step, J.tries, J.t = 'acc', 0, now + (J.tries > 0 and 1 or 0); return end
        return use('/ja "Light Arts" <me>', 1.6)
    elseif J.step == 'acc' then
        if has(ACCESSION) then J.step, J.tries, J.t = 'cast', 0, now + (J.tries > 0 and 0.9 or 0); return end
        if (charges() or 0) < 1 then return finish(q.who() .. ' has no stratagems left.') end
        return use('/ja "Accession" <me>', 1.6)
    elseif J.step == 'cast' then
        if ((windower.ffxi.get_spell_recasts() or {})[J.w.id] or 0) > 0 then J.t = now + 0.3; return end      -- (still on its recast: a moment)
        J.far = far()
        return use(('/ma "%s" <me>'):format(J.w.name), 6)
    end
end
windower.register_event('action', function(a)
    if not J or J.step ~= 'cast' then return end
    local p = me_()
    if not p or a.actor_id ~= p.id then return end
    if a.category == 4 and a.param == J.w.id then
        local n = #(J.far or {})
        finish(('%s: Accession, %s.'):format(q.who(), J.w.name) .. (n > 0 and '  Too far away: ' .. table.concat(J.far, ', ') .. '.' or ''))
    elseif a.category == 8 and a.param == 28787 then J.t = os.clock() + 2.6 end      -- (interrupted: once more)
end)
windower.register_event('ipc message', function(msg)
    if msg:sub(1, 6) ~= 'mmpx|s' then return end
    local n, left, most, nxt, zone, white = msg:match('^mmpx|sk|(%a+)|(%d+)|(%d+)|(%d+)|(%d+)|([01])$')
    if n then
        if n ~= q.who() then HEARD[n] = {left = tonumber(left), most = tonumber(most), next = tonumber(nxt), t = os.clock(), zone = tonumber(zone), white = white == '1'} end
        return
    end
    n = msg:match('^mmpx|sk|(%a+)|no$')
    if n then HEARD[n] = nil; return end
    local to, what, from = msg:match('^mmpx|sc|(%a+)|(%a+)|(%a+)$')
    if to then if to == q.who() and WHAT[what] then begin(what, from, os.clock()) end; return end
    local back, text = msg:match('^mmpx|sr|(%a+)|(.+)$')
    if back and back == q.who() then V.sneak_wait = nil; q.chat(text) end
end)
windower.register_event('prerender', function()
    if q.demo() then return end
    local now = os.clock()
    step(now)
    if now - t_look >= 1 then t_look = now; tell(now) end
end)
windower.register_event('zone change', 'logout', function() J, queue, last = nil, {}, '' end)


---------------------------------------------------------------- where they're for the party
local EVENTS = {{'sortie', 'Sortie', {133, 189, 275}}, {'sheol', 'Odyssey: Sheol A To C', {279, 298}}, {'gaol', 'Odyssey: Sheol Gaol', {279, 298}}, {'omen', 'Omen', {292}},
    {'dynad', 'Dynamis Divergence', {294, 295, 296, 297}}, {'dynamis', 'Dynamis', {39, 40, 41, 42, 134, 135, 185, 186, 187, 188}}, {'limbus', 'Limbus', {37, 38}},
    {'abyssea', 'Abyssea', {15, 45, 132, 215, 216, 217, 218, 253, 254, 255}}, {'escha', 'Escha And Reisenjima', {288, 289, 291}}, {'nyzul', 'Nyzul Isle', {77}},
    {'salvage', 'Salvage', {73, 74, 75, 76}}, {'assault', 'Assault', {55, 56, 63, 66, 69}}, {'einherjar', 'Einherjar', {78}}}
local IN = {}
for _, e in ipairs(EVENTS) do for _, z in ipairs(e[3]) do IN[z] = IN[z] or {}; IN[z][e[1]] = true end end
-- Sheol A to C and the Gaol are the same two zones: the instance in a monster's or NPC's id tells them apart (as Segments does)
local sheol, t_sheol = nil, -9
local function which_echo(now)
    if sheol == nil and now - t_sheol > 2 then
        t_sheol = now
        local other
        for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
            local id = type(m) == 'table' and m.is_npc and tonumber(m.id) or 0
            if floor(id / 16777216) == 1 and (m.index or 0) < 0x700 then      -- (not pets and trusts)
                local n = floor(id / 4096) % 4096
                if n >= 1019 and n <= 1024 then sheol = true; return end
                other = true
            end
        end
        if other then sheol = false end
    end
end
windower.register_event('zone change', function() sheol, t_sheol = nil, os.clock() + 6 end)
local function ticked(k) return set.sn_in:find('|' .. k .. '|', 1, true) ~= nil end
local function tick(k, on)
    local s = set.sn_in:gsub('|' .. k .. '|', '|')
    set.sn_in = on and s .. k .. '|' or s
end
local function party_here(now)
    local z = q.zone_id() or 0
    if ticked('all') or ticked('z' .. z) then return true end
    for e in pairs(IN[z] or {}) do
        if ticked(e) then
            if e ~= 'sheol' and e ~= 'gaol' then return true end
            which_echo(now)
            if (e == 'sheol') == (sheol ~= false) then return true end      -- (not known yet: taken for Sheol A to C)
        end
    end
    return false
end
V.sneak_here = party_here

---------------------------------------------------------------- the click
-- true: by Accession. Not where it isn't ticked; nor, if you like, when there's no Scholar with you
local function by_party(now)
    if not party_here(now) then return false end
    local n, h = caster()
    return not (set.sn_own and V.tip_start and not (n and h.zone == q.zone_id()))
end
local everyone
local function ask(what)
    if q.demo() then return end
    if not by_party(os.clock()) then if set.sn_click == 'all' then everyone(what); return end if V.tip_start then V.tip_start(what) end; return end
    local n, h = caster()
    if not n then sound('remove.wav'); q.chat('None of your characters is a Scholar with Accession (level 40) right now.'); return end
    if h.zone ~= q.zone_id() then sound('remove.wav'); q.chat(n .. ' is in another zone.'); return end
    sound('click.wav')
    V.sneak_wait = {what = what, t = os.clock()}
    if n == q.who() then begin(what, n, os.clock()) else send('sc', n, what, q.who()) end
end
V.sneak_ask = ask
-- every one of your characters in this zone, each on itself with its best option (tiptoe.lua). They don't all start in the same instant
local order = nil
function everyone(what)
    sound('click.wav')
    if not V.tip_ask then return end
    send('sa', q.who() or '?', q.zone_id() or 0, what)
    V.tip_ask(what)
end
V.sneak_everyone = everyone
windower.register_event('ipc message', function(msg)
    local by, z, what = tostring(msg):match('^mmpx|sa|(%a+)|(%d+)|(%a+)$')
    if not by or by == q.who() or not (WHAT[what] or what == 'both') or tonumber(z) ~= q.zone_id() or not V.tip_ask then return end
    local n = 0
    for c in (q.who() or ''):gmatch('.') do n = n + c:byte() end
    order = {by = by, what = what, t = os.clock() + n % 6 * 0.25}
end)
windower.register_event('prerender', function()
    if order and os.clock() >= order.t then local o = order; order = nil; V.tip_ask(o.what, o.by) end
end)
windower.register_event('zone change', 'logout', function() order = nil end)
-- a right-click on Sneak or Invisible: for whom
local function choose(what, x, y)
    if q.demo() or not V.menu_show then return end
    local w, now = WHAT[what], os.clock()
    local both = what == 'sneak' and 'invis' or 'sneak'
    local items = {{w.name, nil, nil, nil, {255, 215, 110}, head = true},
        {w.name .. ': Everyone', function() everyone(what) end, nil, IMG .. w.img},
        {'Sneak And Invisible: Everyone', function() everyone('both') end, nil, IMG .. WHAT[both].img},
        {w.name .. ': Just Me', function() if V.tip_ask then V.tip_ask(what) end end, nil, IMG .. w.img}}
    local n, h = caster()
    if n and h.zone == q.zone_id() then            -- (your Scholar's here: one stratagem for the party around him)
        items[#items + 1] = {('%s: Accession By %s (%d Left)'):format(w.name, n, h.left), function()
            sound('click.wav')
            V.sneak_wait = {what = what, t = os.clock()}
            if n == q.who() then begin(what, n, os.clock()) else send('sc', n, what, q.who()) end
        end, nil, IMG .. 'sn_book.png'}
    end
    V.menu_show(items, x, y)
end

---------------------------------------------------------------- the buttons: Invisible, Sneak, then the book with the number, outwards from the plate
local PLACES = {{'edgel', 'Up The Left Edge', 'From the bottom, following the map\'s shape'}, {'edger', 'Up The Right Edge', 'From the bottom, following the map\'s shape'},
    {'topl', 'Down The Left Edge', 'From the top, following the map\'s shape'}, {'topr', 'Down The Right Edge', 'From the top, following the map\'s shape'},
    {'coll', 'Column On The Left'}, {'colr', 'Column On The Right'}, {'row', 'Beside The Plate', 'In a row, left of where you are'}, {'below', 'Row Under The Map'}}
local LOOKS = {{'plain', 'Plain Icons'}, {'glow', 'Glow', 'A soft light in the theme\'s colour'}, {'tile', 'Tiles', 'A little framed tile in the theme\'s colours'},
    {'shape', 'Like The Map', 'Each in the map\'s own shape, in the theme\'s colours'}}
local PICK = {}
for _, l in ipairs({PLACES, LOOKS}) do for _, o in ipairs(l) do PICK[o[1]] = true end end
local ORDER = {{'invis', 2, 'sn_invis'}, {'sneak', 1, 'sn_sneak'}, {'book', 3, 'sn_book'}}
local function build(new_pic)
    local t = {}
    for i = 1, 3 do t[i + 3], t[i + 6] = new_pic(), new_pic() end      -- (their frames first, so they're under the icons)
    t[1], t[2], t[3] = new_pic(IMG .. WHAT.sneak.img), new_pic(IMG .. WHAT.invis.img), new_pic(IMG .. 'sn_book.png')      -- (the game's own icons)
    return t
end
function V.side_off(ui) for _, o in pairs(ui.side or {}) do kit.off(o) end; if ui.texts.side then kit.off(ui.texts.side) end; V.side_btns, V.side_lit = nil, nil end
-- (5.48) the next button along the map's edge after one at x, y (reaching r1): as close to it as they fit, on the left (-1) or the right (1)
function V.edge_next(side, x, y, r1, R, a)
    local geo = q.geo()
    local h = geo.ms / 2
    local cx, cy = geo.mx + h, geo.my + h
    local need = r1 + R + 2
    if not geo.plain then return {x + side * need, a.cy} end      -- (a square map: in a row)
    local pts = q.SHAPES.edge(q.shape(), h, a.cy - (geo.low or geo.my + geo.ms), geo.ms * 0.018 + R)
    local px, py = (x - cx) * -side, y - cy         -- (as on the left half)
    local from, best = 1, 1e18
    for i, p in ipairs(pts) do local d = (p[1] - px) ^ 2 + (p[2] - py) ^ 2; if d < best then from, best = i, d end end
    for i = from, #pts do
        local p = pts[i]
        if (p[1] - px) ^ 2 + (p[2] - py) ^ 2 >= need * need then return {cx - side * p[1], cy + p[2]} end
    end
end
-- the middle of each of n buttons, first one nearest the plate. a: what V.plate_draw knows; R: how far one reaches with its frame
-- the edge ones start right beside the plate: the first is where the zoom button is, on the other side (force: the mount button asks for a side)
local function spots(n, a, R, up, force)
    local geo, out, how = q.geo(), {}, force or PICK[set.sn_place] and set.sn_place or 'edgel'
    local gap, step = 3, R * 2 + 4
    local cx, half = geo.mx + geo.ms / 2, geo.ms / 2
    local cy = geo.my + half
    local screen = windower.get_windower_settings().ui_x_res
    if set.sn_look == 'tile' and (how:find('^edge') or how:find('^top')) then step = floor(step * 1.12) end      -- (square ones, corner to corner on a slope)
    if how == 'row' then
        for i = 1, n do out[i] = {a.left - R - gap - (i - 1) * step, a.cy} end
        return out, how
    elseif how == 'below' then
        local y = geo.under + up + R
        for i = 1, n do out[i] = {cx + ((n + 1) / 2 - i) * step, y} end
        geo.under = floor(y + R + 4)
        return out, how
    end
    local plain = geo.plain
    local rim = plain and geo.ms * 0.03 or 0
    local function along(side)
        local t = {}
        if how == 'coll' or how == 'colr' then
            local x = plain and (cx + side * (half + rim + gap + R)) or (side < 0 and geo.x - gap - R or geo.x + geo.w + gap + R)
            for i = 1, n do t[i] = {x, cy + ((n + 1) / 2 - i) * step} end
            return t
        end
        local box = not plain and {geo.x - cx, geo.y - cy, geo.x + geo.w - cx, geo.y + geo.h - cy} or nil
        local pts, dist = q.SHAPES.track(q.shape(), half, rim + gap + R, box)
        local down = how == 'topl' or how == 'topr'
        local ylow, ytop = box and box[4] or geo.low - cy, box and box[2] or geo.top - cy
        local clear = {a.plate or false, a.zz and {a.zz.x - a.zz.r, a.zz.y - a.zz.r, a.zz.x + a.zz.r, a.zz.y + a.zz.r} or false,
            a.box and {a.box.x, a.box.y, a.box.x + a.box.w, a.box.y + a.box.h} or false, geo.band and {cx - geo.bw / 2, geo.band[1], cx + geo.bw / 2, geo.band[2]} or false}
        local last
        local by_plate = a.plate and (how == 'edgel' or how == 'edger') and set.plateat ~= 'top'
        if by_plate then                           -- beside the plate, as far from it as the zoom button is
            local d = a.pw / 2 + R + 3 + (side > 0 and a.zz and not force and a.zz.r * 2 + 2 or 0)
            if not plain then                      -- (a square map: all in a row along its bottom edge)
                for i = 1, n do t[i] = {cx + side * (d + (i - 1) * step), a.cy} end
                return t
            end
            t[1] = {cx + side * d, a.cy}
            for i = 2, n do t[i] = V.edge_next(side, t[i - 1][1], t[i - 1][2], R, R, a) end
            return t
        end
        for k = 1, #pts do
            local pt = pts[down and #pts + 1 - k or k]
            local x, y = side < 0 and pt[1] or -pt[1], pt[2]
            local ok = last or (down and y > ytop - (rim + gap + R) * 0.7) or (not down and y < ylow + (rim + gap + R) * 0.7)      -- (where it starts to climb)
            if by_plate and y > last[2] + 1 then ok = false end
            for _, c in ipairs(ok and clear or {}) do
                if c and cx + x + R > c[1] - 2 and cx + x - R < c[3] + 2 and cy + y + R > c[2] - 2 and cy + y - R < c[4] + 2 then ok = false end
            end
            if ok and (not last or (x - last[1]) ^ 2 + (y - last[2]) ^ 2 >= step * step and (not by_plate or math.abs(x) > math.abs(last[1]) - 1)) then
                last = {x, y}
                t[#t + 1] = {cx + x, cy + y}
                if #t == n then break end
            end
        end
        return t, function(x, y) return dist(side < 0 and x - cx or cx - x, y - cy) end
    end
    local side = (how == 'edgel' or how == 'topl' or how == 'coll') and -1 or 1
    local t, dist = along(side)
    local out_of = #t < n
    for _, p in ipairs(t) do if p[1] - R < 0 or p[1] + R > screen then out_of = true end end
    if out_of then                                 -- off the screen: the other side
        local t2, d2 = along(-side)
        local fine = #t2 == n
        for _, p in ipairs(t2) do if p[1] - R < 0 or p[1] + R > screen then fine = false end end
        if fine then t, dist = t2, d2 end
    end
    return t, how, dist
end
V.side_spots = spots
function V.side_draw(ui, a)                        -- a: from V.plate_draw; answers the tooltip when the mouse is on one
    local demo, now = q.demo(), os.clock()
    local page = V.win_open and V.win_open('sneak')      -- (while their page in the settings is up, all of them, to see what you pick)
    local here_ = demo or party_here(now)
    local party = demo or by_party(now)
    local list = {}
    for _, o in ipairs(ORDER) do if set['sn_' .. o[1]] and (o[1] ~= 'book' or here_ or page) then list[#list + 1] = o end end      -- (the book: only where stratagems count)
    if not set.sneakbtn or #list == 0 or not (here_ or page or set.sn_show == 'always') then if V.side_btns then V.side_off(ui) end; return end
    if not ui.side then ui.side = build(kit.pic); ui.texts.side = kit.text(true) end
    local n, h = caster()
    if demo then n, h = 'Mira', {left = 3, most = 5, next = 21, zone = q.zone_id(), t = now} end
    local here = h and (demo or h.zone == q.zone_id())
    local ready, tip, btns = here and h.left > 0, nil, {}
    local w = V.sneak_wait
    if w and now - w.t > 12 then V.sneak_wait = nil; w = nil end
    local r = max(6, floor(a.r * 0.86 * set.sn_size / 100 + 0.5))
    local look = PICK[set.sn_look] and set.sn_look or 'plain'
    local framed = look == 'tile' or look == 'shape'
    local R = framed and floor(r * 1.32 + 0.5) or r
    local s = max(8, floor(r * 0.8))                -- (the number's size)
    local at, how, dist = spots(#list, a, R, list[#list][1] == 'book' and s * 1.4 or 0)
    local shape = q.shape()
    local wait_ = h and h.left < h.most and (', Next In %ds'):format(max(0, ceil(h.next - (now - h.t)))) or ''
    for i = 1, 9 do ui.side[i].want = nil end
    for i, o in ipairs(list) do
        local k, pic, x, y = o[1], ui.side[o[2]], at[i] and at[i][1], at[i] and at[i][2]
        if x then
            local lit = math.abs(kit.mouse.x - x) <= R + 1 and math.abs(kit.mouse.y - y) <= R + 1
            local own = not party and k ~= 'book'
            local ready = own or ready
            local busy = w and w.what == k or own and V.tip_busy and V.tip_busy(k)
            local al = busy and floor(170 + 85 * math.sin(now * 7)) or ready and 255 or 105
            local h2 = (lit or busy) and k ~= 'book' and r * 1.12 or r         -- (a little bigger with the mouse on it)
            local back, rim = ui.side[o[2] + 3], ui.side[o[2] + 6]
            if framed then
                local pre = look == 'tile' and {'sn_tile', 'sn_tiler'} or {'sf_' .. shape, 'sr_' .. shape}
                local g = R * 64 / 56               -- (the picture has a little room round it)
                kit.skin(back, IMG .. pre[1] .. '.png'); kit.skin(rim, IMG .. pre[2] .. '.png')
                local bg, bd = a.bg, lit and k ~= 'book' and {255, 236, 170} or a.bd
                kit.tint(back, 235, min(255, bg[1] + 14), min(255, bg[2] + 14), min(255, bg[3] + 14)); kit.put(back, x - g, y - g, g * 2, g * 2)
                kit.tint(rim, 255, bd[1], bd[2], bd[3]); kit.put(rim, x - g, y - g, g * 2, g * 2)
                back.want, rim.want = true, true
            elseif look == 'glow' then
                local g = r * (lit and 2.3 or 1.95)
                kit.skin(back, IMG .. 'glow.png'); kit.tint(back, ready and 170 or 70, a.bd[1], a.bd[2], a.bd[3]); kit.put(back, x - g, y - g, g * 2, g * 2)
                back.want = true
            end
            local small = framed and look == 'shape' and 0.88 or 1
            kit.tint(pic, al, 255, 255, 255); kit.put(pic, x - h2 * small, y - h2 * small, h2 * 2 * small, h2 * 2 * small)
            pic.want = true
            if k == 'book' then                    -- how many stratagems: Addendum: White's book, the number above it
                local text = h and tostring(h.left) or '-'
                local c = ready and {255, 240, 190} or {200, 170, 160}
                local tw, tx, ty = a.wide(ui.texts.side, text, s), x, y - R - s * 1.45
                if dist and how ~= 'topl' and how ~= 'topr' then for _ = 1, 14 do      -- (clear of the map's edge)
                    if dist(tx, ty + s * 0.8) >= (q.geo().plain and q.geo().ms * 0.03 or 0) + s * 0.55 then break end
                    tx = tx + (x < q.geo().mx + q.geo().ms / 2 and -1 or 1)
                end end
                kit.write(ui.texts.side, text, tx - tw / 2, ty, s, c[1], c[2], c[3])
                btns[#btns + 1] = {x = x, y = y, r = R, fn = function() if V.win_show then V.win_show('sneak') end end}
                if lit or math.abs(kit.mouse.x - tx) <= R and kit.mouse.y >= ty and kit.mouse.y <= y + R then
                    tip = not n and 'Stratagems\nNo Scholar With Accession' or ('Stratagems\n%s: %d Of %d%s'):format(n, h.left, h.most, wait_)
                end
            else
                btns[#btns + 1] = {x = x, y = y, r = R + 1, fn = function() ask(k) end, menu = function(mx, my) choose(k, mx, my) end}
                if lit then
                    local nm = WHAT[k].name
                    tip = own and nm .. (set.sn_click == 'all' and ' For Everyone\nYou, ' or ' For You\n') .. (V.tip_words and V.tip_words(k) or '') .. '\nRight-Click: For Whom' or not n and nm .. ' For The Party\nNo Scholar With Accession' or not here and nm .. ' For The Party\n' .. n .. ' Is In Another Zone'
                        or ('%s For The Party\n%s: %d Of %d Stratagems%s\nRight-Click: For Whom'):format(nm, n, h.left, h.most, wait_)
                end
            end
        end
    end
    for i = 1, 9 do if not ui.side[i].want then kit.off(ui.side[i]) end end
    if not ui.side[3].want then kit.off(ui.texts.side) end
    V.side_btns, V.side_lit = btns, tip and R or nil      -- (the tooltip a little higher, clear of the plate)
    return tip
end

---------------------------------------------------------------- their page in the settings window
table.insert(V.win_pages, {'sneak', 'Sneak + Invisible', function(p, K)
    local L1, L2, WD, y = 12, 324, 304, 70
    local names, now = {{'', 'Whoever Can'}}, os.clock()
    for n, h in pairs(HEARD) do if now - h.t < 14 then names[#names + 1] = {n, n} end end
    table.sort(names, function(a, b) return a[1] < b[1] end)
    local known = false
    for _, e in ipairs(names) do if e[1] == set.sneaker then known = true end end
    if not known then names[#names + 1] = {set.sneaker, set.sneaker} end
    local a = K.part(p, L1, y, WD, 'The Buttons', {
        {'s', 'Show Them', set.sneakbtn, function(on) set.sneakbtn = on end, 'Beside the small map'},
        K.pick('sn_show', 'When', {{'always', 'Always'}, {'party', 'Only Where Accession Is Used'}}, 'Always: a click puts it on you with your best option, and on the party in the places ticked on the right'),
        K.pick('sn_click', 'A Click Is For', {{'me', 'Just Me'}, {'all', 'Everyone'}}, 'Where Accession isn\'t used. Everyone: all your characters in the zone, each with its own best option. A right-click asks each time'),
        {'s', 'Sneak', set.sn_sneak, function(on) set.sn_sneak = on end}, {'s', 'Invisible', set.sn_invis, function(on) set.sn_invis = on end},
        {'s', 'Stratagems Left', set.sn_book, function(on) set.sn_book = on end, 'Where Accession is used: the book, with the number above it. A click on it opens this page'},
        {'s', 'Use My Oils And Powders', set.sn_items, function(on) set.sn_items = on end, 'On you: Spectral Jig, else the spells, else ninjutsu, else Silent Oil and Prism Powder. Off: never the items'}})
    a = K.part(p, L1, a, WD, 'By Accession', {
        K.pick('sneaker', 'Who Casts', names, 'Your Scholar with Accession. Whoever Can: the one in your zone with the most stratagems, a White Mage first'),
        {'s', 'On Me If He Isn\'t There', set.sn_own, function(on) set.sn_own = on end, 'In a ticked place with no Scholar in your zone: a click puts it on you instead'}})
    K.part(p, L1, a, WD, 'How They Look', {
        K.pick('sn_place', 'Layout', PLACES, 'The edge ones follow the map\'s own shape'),
        K.pick('sn_look', 'Style', LOOKS, 'Framed ones take the colours of the map\'s theme'),
        K.num('sn_size', 'Size', 10, 60, 220, '%')})
    local z = q.zone_id() or 0
    local lines = {{'s', 'Everywhere', ticked('all'), function(on) tick('all', on) end, 'In every zone: for the party, by your Scholar'},
        {'s', 'This Zone', ticked('z' .. z), function(on) tick('z' .. z, on) end, 'Only the zone you are in now: ' .. (V.zone_words and V.zone_words(z) or 'number ' .. z)}}
    for _, e in ipairs(EVENTS) do lines[#lines + 1] = {'s', e[2], ticked(e[1]), function(on) tick(e[1], on) end} end
    K.part(p, L2, y, WD, 'Use Accession In', lines)
end})
function V.side_click(t, x, y)
    for _, b in ipairs(V.side_btns or {}) do
        if math.abs(x - b.x) <= b.r and math.abs(y - b.y) <= b.r then if t == 1 then b.fn() elseif t == 5 and b.menu then b.menu(x, y) end; return true end
    end
end
table.insert(V.menu_more, function(items)
    if set.shortmenu then return end               -- (in the settings window)
    items[#items + 1] = {'Sneak And Invisible Buttons', function() V.win_show('sneak') end}
    local names, now = {}, os.clock()
    for n, h in pairs(HEARD) do if now - h.t < 14 then names[#names + 1] = n end end
    if set.sneakbtn and #names > 1 then            -- more than one Scholar: pick who does it
        table.sort(names)
        local cur = caster()
        for _, n in ipairs(names) do
            if n ~= cur then items[#items + 1] = {'Sneak And Invisible By ' .. n, function() set.sneaker = n; q.save(); sound('click.wav') end} end
        end
    end
end)
end

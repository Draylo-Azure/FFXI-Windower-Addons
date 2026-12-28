--[[
    popup - the pop-ups for Wild Card and Random Deal, in the look of RoePlus's "Objective Complete!". For TimersPlus.
    Copyright (c) 2026, Draylo.

    Wild Card: its number and what it did. Random Deal: which abilities came back, and whose.
    Every game window keeps track of them; only the one in focus draws them.
    What was reset can only be seen by the character it happened to (its own recasts), so each window works out its own
    and tells the others. Messages between windows are plain text ("tmr pop|...") and are only ever read as text.
]]
local images = require('images')
local texts = require('texts')
local FAR = 20000
local Q = {list = {}, rects = {}}
local E                                         -- what TimersPlus hands over: settings, themes, names, icons
local L = nil                                   -- where the letters go (pop/letters.lua)
local GOLD, WHITE, GREY, GREEN = {255, 218, 110}, {240, 240, 240}, {165, 165, 170}, {130, 235, 130}

local function round(v) return math.floor(v + 0.5) end
local function rgb(c) return ('\\cs(%d,%d,%d)'):format(c[1], c[2], c[3]) end
local function col(c, s) return rgb(c) .. s .. '\\cr' end
local function clamp01(v) return v < 0 and 0 or v > 1 and 1 or v end
local function ease(v) v = clamp01(v); return 1 - (1 - v) * (1 - v) end
local function back(v) v = clamp01(v); local c = 2.2; return 1 + (c + 1) * (v - 1) ^ 3 + c * (v - 1) ^ 2 end     -- overshoots, then settles
local function bounce(v)
    v = clamp01(v)
    if v < 0.55 then return (v / 0.55) ^ 2 end
    if v < 0.85 then local u = (v - 0.7) / 0.15; return 1 - 0.12 * (1 - u * u) end
    local u = (v - 0.925) / 0.075; return 1 - 0.03 * (1 - u * u)
end

Q.STYLES = {'sides', 'drop', 'rise', 'stamp', 'zoom', 'scatter', 'slide', 'type'}
Q.STYLE_NAME = {sides = 'From Both Sides', drop = 'Letters Drop In', rise = 'Wave Up', stamp = 'Stamp', zoom = 'Pop Out',
    scatter = 'Scatter In', slide = 'Slide With Streak', type = 'Letter By Letter', random = 'Random'}
Q.HOLD = 6.3                                    -- seconds before it fades

function Q.setup(env) E = env end
local function cfg() local st = E and E.settings(); return st and st.pop end

----------------------------------------------------------------------------- Wild Card
-- bg-wiki: what each number does for everyone in range
Q.WILD = {
    {'Reset Job Abilities!', 'All But SP Abilities'},
    {'Reset Job Abilities!', 'All But SP Abilities'},
    {'Reset Job Abilities!', 'All But SP Abilities   +1000 TP'},
    {'Reset Job Abilities!', 'All But SP Abilities   +3000 TP'},
    {'Reset Job + First SP Abilities!', 'Level 1 SP Too   +50% MP'},
    {'Reset All Abilities!', 'Both SP Abilities Too   MP Fully Restored'},
}
-- the number: carried by the action (as with Phantom Roll), and checked against the message, which goes in pairs
-- (435/436: 1 or 2, 437/438: 3 or 4, 439/440: 5 or 6). If they don't agree: the picture the game plays, one for each number.
local PAIR = {[435] = 1, [436] = 1, [437] = 3, [438] = 3, [439] = 5, [440] = 5}
function Q.wild_number(act)
    local lo
    for _, t in ipairs(act.targets or {}) do
        for _, a in ipairs(t.actions or {}) do
            local p = PAIR[a.message]
            if p then
                lo = lo or p
                if a.param == p or a.param == p + 1 then return a.param, p end
                local an = (a.animation or 0) - 131
                if an == p or an == p + 1 then return an, p end
            end
        end
    end
    return nil, lo
end
local function wild_words(n, lo, who)
    local d = Q.WILD[n or lo]
    if not d then return nil end
    local num = n and tostring(n) or (lo .. ' Or ' .. (lo + 1))
    local sub = d[2]
    if not n and lo == 3 then sub = 'All But SP Abilities   +1000 Or 3000 TP' elseif not n and lo == 5 then sub = 'SP Abilities Too   MP Restored' end
    return col(GOLD, num) .. col(WHITE, ' - ' .. (not n and lo == 5 and 'Reset Abilities!' or d[1])) .. (who and col(GREY, '   ' .. who) or '')
        .. '\n' .. col(GREEN, sub)
end

----------------------------------------------------------------------------- the list of pop-ups
local function push(q)
    q.born = os.clock()
    table.insert(Q.list, 1, q)
    while #Q.list > 3 do Q.drop(Q.list[#Q.list]); table.remove(Q.list) end
    return q
end
function Q.wild(who, n, lo, test)
    local c = cfg()
    if not c or not (c.wild or test) then return end
    local now = os.clock()
    for _, q in ipairs(Q.list) do if q.kind == 'wild' and q.who == who and not test and now - q.born < 8 then return end end   -- seen by more than one of us
    local words = wild_words(n, lo, who)
    if words then push({kind = 'wild', who = who, words = words, icon = 'Wild Card', test = test}) end
end
-- Random Deal: collects what came back for each of your characters, for a few seconds
Q.deals = {}
local function deal_words(d)
    local got, none = {}, {}
    for who, l in pairs(d.got) do if #l > 0 then got[#got + 1] = who else none[#none + 1] = who end end
    local mine = E.me()
    table.sort(got, function(a, b) if (a == mine) ~= (b == mine) then return a == mine end return a < b end)      -- this character first
    table.sort(none)
    local out = {}
    for _, who in ipairs(got) do out[#out + 1] = col(GOLD, who) .. '   ' .. col(GREEN, table.concat(d.got[who], ', ')) end
    if #got == 0 then out[1] = col(GREY, 'Nothing Was Restored')
    elseif #none > 0 then out[#out + 1] = col(GREY, 'Nothing For ' .. table.concat(none, ', ')) end
    return table.concat(out, '\n'), #got
end
function Q.deal(who)                            -- someone used Random Deal
    local now = os.clock()
    local d = Q.deals[who]
    if not d or now - d.t > 10 then d = {t = now, got = {}}; Q.deals[who] = d end
    return d
end
function Q.got(who, name, list, test)           -- what one character got back (an empty list: nothing)
    local d = Q.deal(who)
    if d.got[name] then return end
    d.got[name] = list
    local c = cfg()
    if not c or not (c.deal or test) then return end
    local words, n = deal_words(d)
    if d.q then
        d.q.words = words
        if d.q.box then d.q.box:text(words) end
    elseif n > 0 then d.q = push({kind = 'deal', who = who, words = words, icon = 'Random Deal', test = test}) end
end
-- this character's ability recasts, noted twice a second, so there's always one from just before
Q.hist = {}
function Q.note(now)
    local r = E.recasts()
    if not r then return end
    local s = {}
    for id, v in pairs(r) do if v and v > 0 then s[id] = v end end
    table.insert(Q.hist, 1, {t = now, r = s})
    Q.hist[7] = nil
end
function Q.came_back(before, now, cur)          -- the ones that should still have been counting, and aren't
    local out = {}
    for id, v in pairs(before.r) do
        local left = v - (now - before.t)
        if left > 3 and (cur[id] or 0) < left - 3 then out[#out + 1] = E.name(id) end
    end
    table.sort(out)
    return out
end
-- from the action packet: act.category is 6 (a job ability)
Q.WILD_ID, Q.DEAL_ID = 96, 133
function Q.on_action(act)
    if act.category ~= 6 or (act.param ~= Q.WILD_ID and act.param ~= Q.DEAL_ID) then return end
    local me_id, mine = E.me_id(), false
    for _, t in ipairs(act.targets or {}) do if t.id == me_id then mine = true end end
    if not mine and act.actor_id ~= me_id then return end               -- someone else's party
    local who = act.actor_id == me_id and E.me() or E.mob_name(act.actor_id)
    if not who or not who:find('^%a+$') then return end
    if act.param == Q.WILD_ID then
        local n, lo = Q.wild_number(act)
        if not lo then return end
        Q.wild(who, n, lo)
        E.send(('tmr pop|wild|%s|%d|%d'):format(who, n or 0, lo))
    else
        local now = os.clock()
        Q.deal(who)
        E.send('tmr pop|deal|' .. who)
        if mine then
            local before
            for _, h in ipairs(Q.hist) do if now - h.t >= 0.4 then before = h; break end end      -- (the recasts can change a moment before the action shows)
            if before then Q.watch = {who = who, t = now, before = before, next = now + 0.3} end
        end
    end
end
function Q.watching(now)
    local w = Q.watch
    if not w or now < w.next then return end
    w.next = now + 0.25
    local list = Q.came_back(w.before, now, E.recasts() or {})
    if #list > 0 and not w.found then w.found = now; return end         -- (a second one can come a moment later)
    if (w.found and now - w.found >= 0.4) or now - w.t > 2.5 then
        Q.watch = nil
        Q.got(w.who, E.me(), list)
        E.send(('tmr pop|got|%s|%s|%s'):format(w.who, E.me(), table.concat(list, ';'):gsub('|', '/')))
    end
end
function Q.ipc(m)                               -- from your other windows; plain text, nothing in it is ever run
    if #m > 400 then return end
    local who, n, lo = m:match('^tmr pop|wild|(%a+)|(%d)|(%d)$')
    if who then
        n, lo = tonumber(n), tonumber(lo)
        if (lo == 1 or lo == 3 or lo == 5) and n <= 6 then Q.wild(who, n > 0 and n or nil, lo) end
        return
    end
    who = m:match('^tmr pop|deal|(%a+)$')
    if who then Q.deal(who); return end
    local name, l
    who, name, l = m:match('^tmr pop|got|(%a+)|(%a+)|([^|]*)$')
    if who then
        local list = {}
        for x in l:gmatch('[^;]+') do if #list < 4 then list[#list + 1] = x:gsub('[\\%c]', ''):sub(1, 40) end end
        Q.got(who, name, list)
    end
end
function Q.test(kind, n)                        -- made-up names, for trying it out and for pictures
    if kind == 'deal' then
        Q.deals.Pyrra = nil
        Q.got('Pyrra', 'Aldric', {'Diffusion'}, true)
        Q.got('Pyrra', 'Mimiru', {'Berserk', 'Warcry'}, true)
        Q.got('Pyrra', 'Kozuki', {'Divine Seal'}, true)
        Q.got('Pyrra', 'Pyrra', {}, true)
        Q.deals.Pyrra = nil
    else
        n = n and n >= 1 and n <= 6 and math.floor(n) or math.random(6)
        Q.wild('Pyrra', n, n - (n - 1) % 2, true)
    end
end

----------------------------------------------------------------------------- drawing
local function pic(file)
    local o = images.new({color = {alpha = 0, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = -FAR, y = -FAR}, size = {width = 1, height = 1}, draggable = false})
    o:path(file)
    return o
end
local function put(o, x, y, w, h, a)
    if a <= 0.01 or w < 1 then o:hide(); return end
    o:pos(round(x), round(y)); o:size(math.max(1, round(w)), math.max(1, round(h))); o:alpha(round(clamp01(a) * 255)); o:show()
end
function Q.pick_style()
    local c = cfg()
    if Q.STYLE_NAME[c.style] and c.style ~= 'random' then return c.style end
    local t = {}
    for _, v in ipairs(Q.STYLES) do if v ~= Q.last then t[#t + 1] = v end end
    Q.last = t[math.random(#t)]
    return Q.last
end
function Q.make(q, k)                           -- made as it first shows, so it's above other addons' words
    L = L or require('pop/letters')
    local dir = E.path .. 'pop/'
    local letters = L[q.kind].letters
    local th = E.theme()
    q.box = texts.new(q.words, {pos = {x = -FAR, y = -FAR},
        text = {font = E.settings().font, size = round(10 * k), alpha = 0, red = 240, green = 240, blue = 240,
            stroke = {width = 1, alpha = 0, red = 0, green = 0, blue = 0}},
        bg = {visible = true, alpha = 0, red = th[1], green = th[2], blue = th[3]}, flags = {draggable = false, bold = true}, padding = round(7 * k)})
    local icon = E.icon(q.icon)
    q.fx = {burst = pic(dir .. 'ring.png'), streak = pic(dir .. 'streak.png'), streak2 = pic(dir .. 'streak.png'), ring = pic(dir .. 'ring.png'),
        icon = icon and pic(icon) or nil, letters = {}, spk = {}}
    for i = 1, #letters do q.fx.letters[i] = pic(('%s%s_%02d.png'):format(dir, q.kind, i - 1)) end
    for i = 1, 6 do q.fx.spk[i] = pic(dir .. 'sparkle.png') end
    q.fx.glint = pic(dir .. 'glint.png')                         -- (made last: it shines over the letters)
    if not q.style then
        q.style = Q.pick_style()
        q.rnd = {}
        local order = {}
        for i = 1, #letters do order[i] = i end
        for i = #order, 2, -1 do local j = math.random(i); order[i], order[j] = order[j], order[i] end
        for i = 1, #letters do q.rnd[i] = {a = math.random() * 2 * math.pi, d = 0.7 + math.random() * 0.6, o = order[i]} end
        for i = 1, 6 do q.rnd[-i] = {math.random() * 2 * math.pi, 0.5 + math.random() * 0.7} end
    end
    q.k = k
end
function Q.drop(q)
    if q.box then q.box:destroy() end
    for _, o in pairs(q.fx or {}) do if o.destroy then o:destroy() else for _, v in ipairs(o) do v:destroy() end end end
    q.box, q.fx = nil, nil
end
function Q.clear()
    for _, q in ipairs(Q.list) do Q.drop(q) end
    Q.list, Q.rects, Q.deals, Q.watch, Q.drag, Q.hover = {}, {}, {}, nil, nil, nil
end
-- where a letter is at time t: shift, size, see-through. n: letters in all, i: this one, mid: letters in the first word
local LAND = {sides = 0.62, drop = 0.85, rise = 0.75, stamp = 0.42, zoom = 0.75, scatter = 0.75, slide = 0.7, type = 0.75}
local function letter(style, t, i, n, mid, word, rnd, k, bw)
    local p, dx, dy, sc, a
    if style == 'sides' then
        local j = word == 0 and (mid - i) or (i - mid - 1)      -- the letters nearest the middle lead
        p = back((t - 0.05 - word * 0.12 - j * 0.02) / 0.35)
        dx, dy, sc = (word == 0 and -1 or 1) * (1 - p) * 150 * k, 0, 1 + (1 - clamp01(p)) * 0.6
        a = clamp01(p * 1.6)
    elseif style == 'drop' then
        p = clamp01((t - 0.08 - (i - 1) * 0.045) / 0.32)
        dx, dy, sc, a = 0, -(1 - bounce(p)) * 70 * k, 1, clamp01(p * 2.5)
    elseif style == 'rise' then
        p = clamp01((t - 0.08 - (i - 1) * 0.035) / 0.3)
        dx, dy, sc, a = 0, (1 - back(p)) * 40 * k, 0.3 + 0.7 * back(p), clamp01(p * 2)
    elseif style == 'stamp' then                                -- (the whole banner grows around its middle: see below)
        p = clamp01((t - 0.1) / 0.3)
        dx, dy, sc, a = 0, 0, 3 - 2 * ease(p), clamp01(p * 1.4)
    elseif style == 'zoom' then
        p = clamp01((t - 0.08 - (rnd.o - 1) * 0.035) / 0.28)
        dx, dy, sc, a = 0, 0, back(p), clamp01(p * 2)
    elseif style == 'scatter' then
        p = clamp01((t - 0.05 - (rnd.o - 1) * 0.02) / 0.45)
        local e = 1 - ease(p)
        dx, dy, sc, a = math.cos(rnd.a) * rnd.d * 200 * k * e, math.sin(rnd.a) * rnd.d * 120 * k * e, 1 + e * 0.8, clamp01(p * 1.8)
    elseif style == 'slide' then
        p = clamp01((t - 0.05) / 0.45)
        dx, dy, sc, a = (1 - ease(p)) * (bw + 120 * k), 0, 1, clamp01(p * 3)
    else                                                        -- type
        p = clamp01((t - 0.1 - (i - 1) * 0.05) / 0.12)
        dx, dy, sc, a = 0, 0, 1.5 - 0.5 * ease(p), clamp01(p * 3)
    end
    return dx, dy, sc, a
end
function Q.place(c)                             -- top left corner of the first one
    local ws = windower.get_windower_settings()
    return c.x >= 0 and c.x or ws.ui_x_res - round(380 * c.scale) - 12, c.y
end
function Q.tick(now)
    if not E or not cfg() then return end
    if now - (Q.noted or 0) >= 0.5 and not Q.watch and not E.demo() then Q.noted = now; Q.note(now) end
    if Q.watch then Q.watching(now) end
    for who, d in pairs(Q.deals) do
        if not d.q and not d.told and now - d.t > 4 then             -- everyone has answered by now, and nothing came back
            d.told = true
            if next(d.got) and cfg().deal then d.q = push({kind = 'deal', who = who, words = (deal_words(d)), icon = 'Random Deal'}) end
        end
        if now - d.t > 20 then Q.deals[who] = nil end
    end
    if #Q.list == 0 then if #Q.rects > 0 then Q.rects = {} end return end
    local over = Q.hover or Q.drag
    for i = #Q.list, 1, -1 do
        local q = Q.list[i]
        if now - q.born > Q.HOLD + 1 and not over then Q.drop(q); table.remove(Q.list, i) end
    end
    if E.away() then                                                 -- not the window in focus (or zoning): kept, not drawn
        for _, q in ipairs(Q.list) do if q.box then Q.drop(q) end end
        Q.rects, Q.hover = {}, nil
        return
    end
    Q.rects = {}
    local c = cfg()
    local k = c.scale
    local x0, y = Q.place(c)
    for _, q in ipairs(Q.list) do
        if not q.box or q.k ~= k then Q.drop(q); Q.make(q, k) end
        local land = LAND[q.style] or 0.8
        if over then q.born = math.max(q.born, now - land - 1) end    -- resting the mouse on it: stays put
        local t = now - q.born
        local fade = 1 - clamp01((t - Q.HOLD) / 0.8)
        local pad = round(7 * k) * 2
        local ew, eh = q.box:extents()
        local bh = round(34 * k)                                     -- the banner's row
        local _, lines = q.words:gsub('\n', '')
        local h = (eh and eh > 0) and eh + pad or round((lines + 1) * 10 * k * 1.8 + 14 * k)
        local b = math.min(h, round(48 * k))                         -- the icon, beside the box
        q.y = q.y and q.y + (y - q.y) * 0.3 or y
        local ty = round(q.y)
        local by = ty + bh + round(3 * k)
        local wide = b + 4 * k + ((ew and ew > 0) and ew + pad or 300 * k)
        ---- the letters
        local fx, S = q.fx, L[q.kind]
        local m = bh * 1.6 / S.h                                     -- picture pixels to screen
        local wx, wy = x0 - 4 * k, ty + bh / 2 - S.h * m / 2
        local bw = S.w * m
        local cx, cy = wx + bw / 2, ty + bh / 2
        local press = 1 + 0.12 * math.sin(clamp01((t - land) / 0.2) * math.pi)       -- they all press down together as they land
        local n, mid = #S.letters, 0
        for _, l in ipairs(S.letters) do if l[5] == 0 then mid = mid + 1 end end
        for i, l in ipairs(S.letters) do
            local dx, dy, sc, a = letter(q.style, t, i, n, mid, l[5], q.rnd[i], k, bw)
            sc = sc * press
            local lx, ly, lw, lh = wx + l[1] * m, wy + l[2] * m, l[3] * m, l[4] * m
            if q.style == 'stamp' then put(fx.letters[i], cx + (lx - cx) * sc, cy + (ly - cy) * sc, lw * sc, lh * sc, a * fade)
            else put(fx.letters[i], lx + lw / 2 - lw * sc / 2 + dx, ly + lh / 2 - lh * sc / 2 + dy, lw * sc, lh * sc, a * fade) end
        end
        ---- the effects
        local sp = q.style == 'slide' and clamp01((t - 0.02) / 0.5) or clamp01((t - 0.1) / 0.55)     -- a light streak along the banner
        if q.style == 'slide' and sp < 1 then put(fx.streak, wx + (1 - ease(sp)) * (bw + 120 * k) - 30 * k, cy - 16 * k, 200 * k, 32 * k, 1 - sp)
        elseif sp > 0 and sp < 1 then put(fx.streak, wx + bw * sp - 70 * k, cy - 14 * k, 170 * k, 28 * k, math.sin(sp * math.pi))
        else fx.streak:hide() end
        local s2 = clamp01((t - land) / 0.4)                         -- a second, thinner one the other way as it lands
        if s2 > 0 and s2 < 1 then put(fx.streak2, wx + bw - bw * s2 - 60 * k, cy + 6 * k, 130 * k, 18 * k, math.sin(s2 * math.pi) * 0.8)
        else fx.streak2:hide() end
        local rb = clamp01((t - land + 0.02) / 0.55)                 -- a ring bursts out behind the banner
        if rb > 0 and rb < 1 then
            local rw, rh = bw * (0.3 + 0.9 * ease(rb)), bh * (0.8 + 2.2 * ease(rb))
            put(fx.burst, cx - rw / 2, cy - rh / 2, rw, rh, (1 - rb) * 0.9)
        else fx.burst:hide() end
        local gp = clamp01((t - land - 0.55) / 0.45)                 -- a glint passes over
        if gp > 0 and gp < 1 then put(fx.glint, wx + bw * gp - 8 * k, cy - bh * 0.65, 16 * k, bh * 1.3, math.sin(gp * math.pi) * fade)
        else fx.glint:hide() end
        for i = 1, 6 do                                              -- sparkles: a burst outwards, then they twinkle
            local o, rr = fx.spk[i], q.rnd[-i]
            local ph = t - land - 0.05 * (i - 1)
            if ph < 0 or ph > 2.6 then o:hide()
            else
                local out = ease(ph / 0.5)
                local pulse = math.abs(math.sin(ph * 4.2 + i)) * (1 - ph / 2.6)
                local sz = (12 + 22 * pulse) * k
                put(o, cx + math.cos(rr[1]) * bw * 0.5 * rr[2] * out - sz / 2, cy + math.sin(rr[1]) * bh * 1.1 * rr[2] * out - sz / 2, sz, sz, pulse * fade)
            end
        end
        ---- the box with what it did, and the ability's own icon popping in beside it
        local tb = t - land + 0.2
        local a = clamp01(tb / 0.3) * fade
        q.box:pos(round(x0 + b + 4 * k + (1 - ease(tb / 0.3)) * 30 * k), by)
        q.box:alpha(round(255 * a)); q.box:stroke_alpha(round(170 * a)); q.box:bg_alpha(round(225 * a))
        q.box:show()
        if fx.icon then local s = b * back((tb - 0.1) / 0.35); put(fx.icon, x0 + b / 2 - s / 2, by + b / 2 - s / 2, s, s, a) end
        local rp = clamp01((tb - 0.45) / 0.5)                        -- a ring spreads from the icon
        if rp > 0 and rp < 1 then local rs = b * (1 + rp * 0.9); put(fx.ring, x0 + b / 2 - rs / 2, by + b / 2 - rs / 2, rs, rs, (1 - rp) * fade)
        else fx.ring:hide() end
        Q.rects[#Q.rects + 1] = {x = round(x0), y = ty, w = math.max(wide, bw), h = by - ty + h, q = q}
        y = by + h + round(8 * k)
    end
    Q.hover = Q.mx ~= nil and Q.at(Q.mx, Q.my) ~= nil                -- (one can move from under a mouse that stays still)
end
function Q.at(x, y)
    for _, r in ipairs(Q.rects) do if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then return r end end
end
-- the mouse on a pop-up: drag it anywhere, Ctrl + wheel to size it, right-click sends it away. true: it was ours
function Q.mouse(t, x, y, delta, ctrl)
    local c = cfg()
    if not c then return false end
    if t == 3 then t = 1 end
    if Q.drag then
        if t == 0 then
            if math.abs(x - Q.drag.x0) > 3 or math.abs(y - Q.drag.y0) > 3 then Q.drag.moved = true end
            if Q.drag.moved then
                c.x, c.y = math.max(0, round(x - Q.drag.dx)), math.max(0, round(y - Q.drag.dy))
                for _, q in ipairs(Q.list) do q.y = nil end
            end
        elseif t == 2 then
            if Q.drag.moved then E.save() end
            Q.drag = nil
        end
        return true
    end
    Q.mx, Q.my = x, y
    local r = Q.at(x, y)
    Q.hover = r ~= nil
    if not r then return false end
    if t == 1 then
        local ox, oy = Q.place(c)
        Q.drag = {dx = x - ox, dy = y - oy, x0 = x, y0 = y}
    elseif t == 4 or t == 6 then r.q.born, Q.hover, Q.mx = os.clock() - Q.HOLD, nil, nil          -- right-click: fades now
    elseif t == 10 then
        if not ctrl then return false end
        c.scale = math.max(0.6, math.min(2, round((c.scale + (delta > 0 and 0.05 or -0.05)) * 100) / 100))
        E.later()
    end
    return t ~= 0
end
return Q

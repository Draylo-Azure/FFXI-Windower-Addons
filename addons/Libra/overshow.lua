--[[ overshow.lua - Libra's settings window, Over Heads and On Target: point at a setting and an example of it plays beside the window.
     Something that's off is shown as it would be on. In an open list, the choice under the mouse is the one that's shown. ]]
local I = ...
local O, G, D, R, U, CLAIM = I.O, I.G, I.D, I.R, I.U, I.CLAIM
local box_at, width_of = I.box_at, I.width_of
local GOLD, WHITE, GREY = {255, 215, 90}, {240, 240, 245}, {165, 170, 185}
local MOB, NPC, PC = {245, 235, 130}, {185, 255, 163}, {150, 215, 255}
local ARROWS = windower.addon_path:gsub('\\', '/') .. 'arrows/small/mark_'
-- which example goes with a box of settings
local SCENE = {['Party Members'] = 'party', ['Other Monsters'] = 'mob', ['Icons'] = 'mob', ["Where Monsters' HP Bars Go"] = 'mob', ['+ And - As Things Land Or Wear Off'] = 'fx',
    ["Your Target's HP Bar"] = 'target', ['Level, Job And ID'] = 'target', ['Casts And Moves On It'] = 'cast', ['Its Look'] = 'far', ['Names And HP Bars In The World'] = 'names', ['Size And Walls'] = 'names', ['Quest Marks'] = 'quests', ['Quest Card'] = 'card'}
-- a list's choice, put where that setting is kept
local PICK = {
    ['Other Monsters/HP Bars'] = function(o, v) o.mob_bars = v ~= 'off'; o.mob_all = v == 'all'; o.mob_ours = v == 'ours' end,
    ['Party Members/HP Bars'] = function(o, v) o.bars = v ~= 'off'; o.always = v == 'always' end,
    ['Party Members/Line Up Under'] = 'pbar_align', ['Party Members/Zoomed Out'] = 'far', ['Party Members/Bar Width'] = 'pbar_w',
    ['Icons/When Time Is Up'] = 'mbuff_end', ['Icons/How Many'] = 'fx_max', ['Icons/Layout'] = 'fx_wrap', ["Where Monsters' HP Bars Go/Their Place"] = '_place',
    ["Your Target's HP Bar/HP %"] = 'tb_pct_at', ["Your Target's HP Bar/Distance"] = 'tb_dist_at', ["Your Target's HP Bar/HP % Fades"] = 'tb_fade', ["Your Target's HP Bar/HP Bar Empties"] = 'tb_from', ["Your Target's HP Bar/HP Bar Color"] = 'tb_col',
    ['Casts And Moves On It/Show Them'] = 'casts', ['Casts And Moves On It/What It Did Stays'] = 'cast_stay', ['Casts And Moves On It/They Go'] = 'casts_on',
    ['Level, Job And ID/What It Says'] = 'tinfo_what', ['Level, Job And ID/Level And ID Go'] = 'tinfo_on',
}
local OWN = {
    ['Names And HP Bars In The World/Players'] = 'players', ['Names And HP Bars In The World/Distance Under Names'] = 'far',
    ['Names And HP Bars In The World/Others Around You'] = function(o, v) o.mobs, o.npcs = v == 'both' or v == 'mobs', v == 'both' or v == 'npcs' end,
    ['Its Look/Color By Distance'] = 'afar',
    ['Size And Walls/Target Behind Walls'] = 'walls', ['Size And Walls/Others Behind Walls'] = 'walls_rest', ['Quest Marks/Quest Marks'] = 'quests',
}
local P = {n = 0, keep = {}, bars = {}}
local X0, Y0, FW, FH, K = 0, 0, 0, 0, 1

-- its pieces, made once; what a frame doesn't use is hidden
local function piece(key, make)
    local o = P.keep[key]
    if not o then o = make(); P.keep[key] = o end
    o._used = P.n
    return o
end
local function box(key, x, y, w, h, c, a) box_at(piece(key, I.rect), U.round(x), U.round(y), U.round(w), U.round(h), c, a or 255) end
-- words: how 'c' centred on x, 'r' ending there, else starting there. Gives back how wide they are
local function say(key, txt, size, c, x, y, how, a)
    local t, s = piece(key, function() return I.label(false, true) end), math.max(7, U.round(size * K))
    t:font(I.st().font or 'Arial'); t:size(s); t:color(c[1], c[2], c[3]); t:alpha(a or 255); t:stroke_color(0, 0, 0); t:stroke_width(2); t:stroke_alpha(math.min(230, a or 230)); t:text(txt)
    local w = width_of(t, s, true)
    t:pos(U.round(how == 'c' and x - w / 2 or how == 'r' and x - w or x), U.round(y)); t:show()
    return w
end
-- an HP bar in the look you've picked. o: w, h, hpp, col, from the middle, words in it, a level at its left
local function bar(n, x, y, o)
    local st = I.st()
    local b = P.bars[n]
    if not b then b = {hs = {}}; P.bars[n] = b end
    b.used = P.n
    local function pc(k, make) return piece('bar' .. n .. k, make) end
    local rect, label = I.rect, function() return I.label(false, true) end
    local p = {lvedge = pc('lvedge', rect), lvbg = pc('lvbg', rect), edge = pc('edge', rect), empty = pc('empty', rect), fill = pc('fill', rect), lv = pc('lv', label), pct = pc('pct', label)}
    local sty, k = st.over.bar_style or 'classic', (o.k or 1.5) * K
    local fs, h, lead = O.bar_words(p, k, k, o.lv, O.LV.COL.EP, o.pct and o.hpp or nil, o.snug)
    h = math.max(2, U.round(h * (o.h or 1)))
    if lead > 0 then lead = lead + O.lead_gap(sty, h, k) end
    local w = U.round(70 * k * (o.w or 1))
    x, y = U.round(x - (w + lead) / 2) + lead, U.round(y + (sty == 'divider' and 8 * k or 0))
    local edge, fill = st.border or {20, 20, 25}, U.round(w * o.hpp / 100)
    local half = o.half and (sty == 'classic' or sty == 'trail' or sty == 'pulse' or sty == 'gold' or sty == 'divider')
    box_at(p.edge, x - 1, y - 1, w + 2, h + 2, edge, 230); box_at(p.empty, x, y, w, h, {25, 25, 30}, 210)
    if fill > 0 then box_at(p.fill, half and x + U.round((w - fill) / 2) or x, y, fill, h, o.col, 255) else p.fill:hide() end
    b.pa = o.pa
    O.bar_words_at(p, b, x, y, w, h, fs, lead, o.pct and o.hpp or nil, edge, sty, k)
    G.style_core(b, b.hs, sty, x, y, w, h, fill, o.hpp, {fill = o.col, edge = edge, empty = {25, 25, 30}, half = half or nil}, os.clock(), k, 0,
        function(all) if all then p.edge:hide(); p.empty:hide(); p.fill:hide() end end, 1, 28)
    return x, y, w, h, k
end
local function far_col(d) return d <= 5 and {130, 235, 140} or d <= 21.8 and {225, 225, 230} or {255, 110, 100} end
local function has(ids, y, cx, up)                      -- debuff icons, in the real layout
    P.ic = P.ic or {}
    P.ic_used = P.n
    O.put_fx_icons(P.ic, ids, cx, y, 1.2 * K, #ids > 6 and I.st().over.fx_wrap ~= 'two' and 0.8 * K or K, 1080, up)
end
local DEBUFFS = {134, 13, 4, 5, 3, 12, 6, 149, 147, 146}

local S = {}
function S.mob(o, now, key)
    local step = math.floor(now) % 6
    local mode = not o.mob_bars and 'off' or o.mob_all and 'all' or o.mob_ours and 'ours' or 'hurt'
    if key ~= 'Other Monsters/HP Bars' and mode == 'off' then mode = 'all' end       -- (its bar is needed to show the rest)
    local hpp = mode == 'all' and step < 2 and 100 or 100 - step * 15
    local place = o._place or O.mbar_place()
    if place == 'moved' then place = 'under' end
    local up = place == 'over'
    local cx, y = X0 + FW / 2, Y0 + (up and 100 or 62) * K
    say('name', 'Young Quadav', 12, MOB, cx, y - 26 * K, 'c')
    local shows = mode ~= 'off' and (mode == 'all' or step > 0)
    if key == 'Other Monsters/Job Over Ones With No Bar Too' then shows = false end
    if not shows then
        if o.jobs_all and (mode ~= 'off' or key ~= 'Other Monsters/HP Bars') then say('job', 'PLD', 9, I.JOB, cx, y, 'c') end
        if mode == 'off' then say('note', 'No Bars', 9, GREY, cx, y + 26 * K, 'c') end
        return
    end
    local bx, by, w, h, k = bar(1, cx, up and y - 46 * K or y, {hpp = hpp, col = O.mob_hp_color(hpp), lv = o.mob_level and 'EP 41-43' or nil, pct = o.mob_pct})
    if o.jobs then say('job', 'PLD', 9, I.JOB, bx + w + 6 * k, by + h / 2 - 8 * K) end
    if (key:find('^Icons/') or up) and o.fx_icons ~= false then
        local own = key == 'Icons/Buffs Monsters Have'          -- (two of each)
        local ids = {mob = true, ends = {}}
        for i = 1, own and 2 or math.min(#DEBUFFS, O.fx_most()) do ids[i] = DEBUFFS[i]; ids.ends[DEBUFFS[i]] = now + 6 + i * 13 - now % 6 end
        ids.nd = #ids
        if key == 'Icons/When Time Is Up' then               -- one that runs out, over and over
            local t, how = now % 7, o.mbuff_end or 'dim'
            ids = {mob = true, ends = {[34] = now + 3 - t}, nd = 0}
            if t < 3 or how ~= 'off' then ids[1] = 34 end
            if t >= 3 and how == 'dim' then ids.old = {[34] = true} end
            say('note', t < 3 and 'Running Out' or 'Time Is Up', 8, GREY, cx, Y0 + FH - 24 * K, 'c')
        end
        if own then for i, b in ipairs({33, 93}) do ids[#ids + 1] = b; ids.ends[b] = now + 60 + i * 47 - now % 6 end end
        has(ids, up and by or by + h - 5 * K, cx, up)
    end
end
function S.party(o, now, key)
    local step = math.floor(now) % 6
    local far = key == 'Party Members/Zoomed Out' or key == 'Party Members/Bar Width'
    local col = {110, 205, 115}
    local hpp = ({100, 72, 45, 45, 88, 100})[step + 1]
    local function one(n, name, cx, y, z, icon)
        local tw = say('pname' .. n, name, 11, PC, cx, y, 'c')
        local iw = 0
        if icon then                                         -- (the game's own linkpearl, standing for the icon in front of a name)
            iw = 20 * K
            local path = O.own and O.own.item_icon and O.own.item_icon(515)
            if path then local ic = piece('pearl', I.picture); ic:pos(U.round(cx - tw / 2 - iw), U.round(y + 1 * K)); ic:size(U.round(18 * K), U.round(18 * K)); G.tex(ic, path, 255) end
        end
        local kind = o.pbar_w or 'shrink'
        local all = (o.pbar_align or 'all') == 'all'
        local want = kind == 'name' and tw or 70 * 1.5 * K * (kind == 'shrink' and z or 1)
        if icon and all then want = want + iw; cx = cx - iw / 2 end
        local over = o.below == false or n == 2 and (o.far or 'above') == 'above'
        if o.bars == false and key == 'Party Members/HP Bars' then return end
        if key == 'Party Members/HP Bars' and not o.always and step > 3 then return end          -- (when HP changes: gone again after a moment)
        local x, by, w = bar(n, cx, over and y - (o.below == false and 20 or 14) * K or y + 24 * K, {hpp = hpp, col = hpp < 50 and {235, 170, 70} or col, w = want / (105 * K), k = 1.5})
        return x, by, w
    end
    if far then
        one(1, 'Adventurer', X0 + 84 * K, Y0 + 62 * K, 1)
        one(2, 'Healer', X0 + 218 * K, Y0 + 62 * K, 0.6)
        say('n1', 'Close', 8, GREY, X0 + 84 * K, Y0 + FH - 24 * K, 'c'); say('n2', 'Zoomed Out', 8, GREY, X0 + 218 * K, Y0 + FH - 24 * K, 'c')
        return
    end
    local you = key == 'Party Members/One Over You Too'
    local x, by, w = one(1, you and 'You' or 'Adventurer', X0 + FW / 2, Y0 + 62 * K, 1, key == 'Party Members/Line Up Under')
    if o.names and x and key == 'Party Members/Names Over The Bars' then say('note', 'The Name Is Libra\'s Own', 8, GREY, X0 + FW / 2, Y0 + FH - 24 * K, 'c') end
    if o.heal_nums ~= false and x and step == 4 then
        local p = now % 1
        say('heal', '+1,234', 11, {120, 235, 130}, x + w * 0.7, by - (12 + 16 * p) * K, 'c', math.floor(255 * (1 - p * p)))
    end
end
function S.points(now)                                    -- what you earned, rising over your head
    local cx, y = X0 + FW / 2, Y0 + 100 * K
    say('name', 'You', 11, PC, cx, y, 'c')
    local all = {{'xp', '+1,482 EXP  #7'}, {'cp', '+1,210 CP  #7'}, {'lp', '+320 LP'}, {'ep', '+1,450 EP'}}
    for i = 0, 1 do
        local t = now + i * 1.2
        local q, one = t % 2.4 / 1.8, all[math.floor(t / 2.4) % 2 * 2 + 1 + i]
        if q < 1 then
            local a, size = math.floor(255 * math.min(1, q * 8) * math.min(1, (1 - q) * 2.2)), U.round(18 * K)
            local iy = y - (24 + 46 * q) * K
            say('pt' .. i, one[2], 11, O.PT_LOOK[one[1]][2], cx - 40 * K, iy, nil, a)
            local ic = piece('pti' .. one[1], I.picture); ic:pos(U.round(cx - 62 * K), U.round(iy)); ic:size(size, size); G.tex(ic, windower.addon_path:gsub('\\', '/') .. 'points/' .. one[1] .. '.png', a)
        end
    end
end
function S.fx(o, now, key)
    if key:find('EXP And Points') then return S.points(now) end
    local who = key:find('Over You') and {'You', PC} or key:find('Over Monsters') and {'Young Quadav', MOB} or {'Adventurer', PC}
    local cx, y = X0 + FW / 2, Y0 + 84 * K
    say('name', who[1], 11, who[2], cx, y, 'c')
    local t = now % 1.6
    local gone = math.floor(now / 1.6) % 2 == 1
    local bad = who[1] == 'Young Quadav'
    if t < 1.3 then
        local p = t / 1.3
        local z = U.clamp(o._scale or 1, 0.5, 2)
        local s, a = U.round(20 * K * z), p < 0.7 and 255 or math.floor(255 * (1 - (p - 0.7) / 0.3))
        local iy = y - (28 + 12 * p) * K - (z - 1) * 16 * K + (o.fx_y or 0) * 0.5 * K
        say('sign', gone and '-' or '+', 13 * z, gone and {170, 170, 178} or bad and {255, 120, 110} or {130, 235, 140}, cx - s / 2 - 2 * K, iy - 1 * K, 'r', a)
        local path = R.icon(bad and 13 or 33, bad)
        if path then local ic = piece('fxicon' .. (bad and 1 or 2), I.picture); ic:pos(U.round(cx - s / 2 + 4 * K), U.round(iy)); ic:size(s, s); G.tex(ic, path, a) end
    end
    say('note', gone and 'Wears Off' or 'Lands', 8, GREY, cx, Y0 + FH - 24 * K, 'c')
end
function S.target(o, now, key)
    local step = math.floor(now) % 6
    local hpp = 100 - step * 15
    local pat, dat, before = O.tb_place(true)
    local cx, y = X0 + FW / 2, Y0 + 66 * K
    local num = (o.tb_num or 100) / 100
    local pa = 255
    if key:find('HP %% Fades') then                          -- a hit every six seconds, and nothing in between
        local t = now % 6
        hpp = 85 - math.floor(now / 6) % 5 * 15
        if (tonumber(o.tb_fade) or 0) > 0 then pa = math.floor(255 * (1 - U.clamp(t - 2.5, 0, 1)) + 0.5) end
        say('note', t < 1 and 'Hit' or 'No Damage', 8, t < 1 and {255, 120, 110} or GREY, cx, Y0 + FH - 24 * K, 'c')
    end
    local col = o.tb_col == 'name' and CLAIM.claimed.fill or O.TB_COLORS[o.tb_col or 'hp'] or O.mob_hp_color(hpp)
    say('name', 'Young Quadav', 13, CLAIM.claimed.fill, cx, y - 28 * K, 'c')
    local short = pat == 'left' or pat == 'right' or dat == 'left' or dat == 'right'
    local x, by, w, h, k = bar(1, cx, y, {hpp = hpp, col = col, half = (o.tb_from or 'mid') == 'mid', pct = pat == 'mid', snug = num, pa = pa, w = math.min((o.tb_w or 100) / 100, short and 1.5 or 2.4), h = (o.tb_h or 100) / 100, k = 1.7})
    local info
    if o.tinfo then
        info = {}
        local what = O.tinfo_says()
        if what:find('l') then info[#info + 1] = '\\cs(130,215,255)Lv 78\\cr' end
        if what:find('j') then info[#info + 1] = '\\cs(150,210,255)PLD\\cr' end
        if what:find('i') then info[#info + 1] = '(1A3)' end
        info = table.concat(info, '  ')
    end
    if (pat == 'mid' or pat == 'off') and (o.tinfo_on == 'pct' and key:find('^Level') or before and key:find('Distance')) then say('note', 'Needs The HP % Outside The Bar', 8, GOLD, cx, Y0 + FH - 24 * K, 'c') end
    -- the numbers round the bar, as they're set out in the world: the HP % nearest it
    local fs = 9.5 * num
    local list = {}
    if pat ~= 'mid' and pat ~= 'off' then list[1] = {'pct2', hpp .. '%', WHITE, pat} end
    if info and o.tinfo_on == 'pct' and list[1] then list[2] = {'info', info, {225, 225, 230}, pat}; info = nil end
    if dat ~= 'off' then table.insert(list, before and pat ~= 'left' and list[1] and 1 or #list + 1, {'dist', '7.3\'', far_col(7.3), dat}) end
    local wide, gap, mid = {}, 6 * K, by + h / 2 - fs * K * 0.84
    local row = 0
    for _, q in ipairs(list) do q[5] = say(q[1], q[2], fs, q[3], -4000, -4000); wide[q[4]] = (wide[q[4]] or -gap) + q[5] + gap; if q[4] == 'under' then row = fs * K * 1.7 end end
    local at = {left = x - gap, right = x + w + gap, under = cx - (wide.under or 0) / 2, over = cx - (wide.over or 0) / 2}
    local ys = {left = mid, right = mid, under = by + h + 2 * K, over = y - 28 * K - fs * K * 1.7}
    for _, q in ipairs(list) do
        local v = q[4]
        if v == 'left' then at.left = at.left - q[5]; say(q[1], q[2], fs, q[3], at.left, mid, nil, q[1] == 'pct2' and pa or 255); at.left = at.left - gap
        else say(q[1], q[2], fs, q[3], at[v], ys[v], nil, q[1] == 'pct2' and pa or 255); at[v] = at[v] + q[5] + gap end
    end
    if info then
        local on = o.tinfo_on or 'bar'
        say('info', info, 9.5, {225, 225, 230}, cx, on == 'name' and y - 46 * K - (wide.over and fs * K * 1.7 or 0) or on == 'body' and by + h + 40 * K or by + h + 3 * K + row, 'c')
    end
end
function S.cast(o, now, key)                                 -- the real row, on a made-up monster
    local cx, y = X0 + FW / 2, Y0 + 62 * K
    if o.casts_on == 'name' then y = Y0 + 96 * K end
    say('name', 'Young Quadav', 12, CLAIM.claimed.fill, cx, y - 26 * K, 'c')
    local x, by, w, h, k = bar(1, cx, y, {hpp = 70, col = O.mob_hp_color(70), pct = O.tb_place(true) == 'mid', half = (o.tb_from or 'mid') == 'mid', snug = 1, k = 1.7})
    local t = now % 8
    local stay = tonumber(o.cast_stay) or 3
    if key:find('What It Did') then t = 2.2 + now % 8 end      -- (mostly what comes after)
    local a = t < 3 + math.max(0.6, math.min(stay, 5)) and (key:find('What It Did') or t < 4) and {text = 'Stone III', el = 3, target = 'Adventurer', start = now - t, done = t > 3, cast = 3, cat = 4, result = t > 3 and {s = '\\cs(255,85,85)245\\cr'} or nil} or not key:find('What It Did') and t >= 4 and {text = 'Head Butt', el = 'tp', target = 'Adventurer', start = now - (t - 4), done = t > 6, fail = t > 6 or nil, why = 'Stunned', why_id = 10, got = 0.66, est = 3} or nil
    if a and a.done then a.start = now - (a.cast and t - 3 or t - 6) end
    if o.casts == 'off' then a = nil; say('note', 'Not Shown', 9, GREY, cx, Y0 + FH - 24 * K, 'c') end
    P.cast = P.cast or {o = {}}
    P.cast_used = P.n
    O.cast_row(P.cast, {id = 0}, true, now, cx, by + h, y - 28 * K, k, K, nil, a or false)
end
function S.far(o, now, key)
    local own = P.own
    for i, q in ipairs({{'31\'', 'Too Far', {255, 65, 55}}, {'24\'', 'Nearly There', {255, 225, 70}}, {'18\'', 'In Range', {105, 160, 255}}}) do
        local x, c = X0 + FW * (i - 0.5) / 3, own.afar == 'off' and {255, 255, 255} or q[3]
        say('f' .. i, 'v', 22, c, x, Y0 + 30 * K, 'c'); say('fn' .. i, q[1], 10, WHITE, x, Y0 + 74 * K, 'c'); say('fw' .. i, q[2], 9, c, x, Y0 + 96 * K, 'c')
    end
end
function S.names(o, now, key)
    local own = P.own
    local fight = key == 'Size And Walls/While You Fight It' and now % 3 > 1.5
    local walls = key:find('Behind Walls')
    if walls then
        local how = key:find('Target') and own.walls or own.walls_rest
        box('wall', X0 + FW * 0.5, Y0 + 28 * K, FW * 0.42, FH - 40 * K, {96, 82, 68}); box('wall2', X0 + FW * 0.5 + 3 * K, Y0 + 31 * K, FW * 0.42 - 6 * K, FH - 46 * K, {118, 102, 84})
        local mob = key:find('Target')
        local name, c = mob and 'Quadav' or 'Adventurer', mob and MOB or PC
        say('w1', name, 11, c, X0 + FW * 0.25, Y0 + 66 * K, 'c'); say('w1n', 'In Sight', 8, GREY, X0 + FW * 0.25, Y0 + FH - 24 * K, 'c')
        if how ~= 'hide' then say('w2', name, 11, c, X0 + FW * 0.71, Y0 + 66 * K, 'c', how == 'fade' and 80 or 255) end
        say('w2n', 'Behind A Wall', 8, WHITE, X0 + FW * 0.71, Y0 + FH - 30 * K, 'c')
        return
    end
    local cx = X0 + FW / 2
    local tz = own.size / 100 * (fight and own.fight / 100 or 1)
    if own.mobs or key:find('Size') or key:find('Fight') then
        say('t1', 'Young Quadav', math.min(24, 12 * tz), MOB, cx, Y0 + (50 - 9 * tz) * K, 'c')
        if key:find('^Size') then say('t1n', fight and 'Fighting' or 'Your Target', 8, GREY, cx, Y0 + (54 + 9 * tz) * K, 'c') end
    end
    local r, y = own.rest / 100, Y0 + 88 * K
    local function one(n, name, c, x, d, yours)
        say('o' .. n, name, 11 * r, c, x, y - 8 * r * K, 'c')
        if own.far == 'all' or own.far == 'target' and yours then say('d' .. n, own.far == 'all' and not yours and ('%d\''):format(d) or ('%.1f\''):format(d), 9 * own.farsize / 100, far_col(d), x, y + 11 * r * K, 'c') end
    end
    if own.npcs or key:find('Size') then one(1, 'Shopkeeper', NPC, X0 + FW * 0.25, 4.2, true) end
    if own.players ~= 'off' then one(2, own.players == 'party' and 'Party Member' or 'Adventurer', PC, X0 + FW * 0.74, own.players == 'party' and 12 or 27) end
    if key:find('Distance') then say('dn', 'Your Target', 8, GREY, X0 + FW * 0.25, Y0 + FH - 20 * K, 'c') end
end
function S.quests(o, now, key)
    local own = P.own
    local list = {}
    if own.quests ~= 'off' then list[#list + 1] = {'available', 'Can Start'} end
    if own.quests == 'on' or own.quests == nil then list[#list + 1] = {'underway', 'Under Way'} end
    if own.qmis ~= false then list[#list + 1] = {'mission', 'Mission'} end
    if key == 'Quest Marks/Mission Marks' then list = {{'mission', 'Mission'}} end
    if #list == 0 then say('note', 'No Marks', 9, GREY, X0 + FW / 2, Y0 + 66 * K, 'c') end
    for i, q in ipairs(list) do
        local x, s = X0 + FW * (i - 0.5) / #list, U.round(math.min(FH * 0.45, 38 * K * own.qsize / 100))
        local y = Y0 + FH - 44 * K
        say('q' .. i, 'Shopkeeper', 10, NPC, x, y, 'c'); say('qn' .. i, q[2], 8, GREY, x, y + 18 * K, 'c')
        local m = piece('mark_' .. q[1], I.picture)
        m:pos(U.round(x - s / 2), U.round(y - s - (own.qfloat ~= false and 3 + 3 * math.sin(now * 3 + i * 2) or 1) * K)); m:size(s, s); G.tex(m, ARROWS .. q[1] .. '.png', 255)
    end
end
function S.card(o, now, key)
    local own = P.own
    local x, y = X0 + 46 * K, Y0 + 58 * K
    local walks = key == 'Quest Card/Quest Card Stays'
    local nx = x + (walks and (now % 4) * 8 * K or 0)
    say('q1', 'Shopkeeper', 9, NPC, nx, y + 34 * K, 'c')
    local m = piece('mark_available', I.picture)
    local s = U.round(32 * K)
    m:pos(U.round(nx - s / 2), U.round(y)); m:size(s, s); G.tex(m, ARROWS .. 'available.png', 255)
    local W = I.W()
    box('ce', X0 + 112 * K, Y0 + 30 * K, 178 * K, 100 * K, W.bcol or {200, 170, 90}); box('cb', X0 + 113 * K, Y0 + 31 * K, 176 * K, 98 * K, {18, 22, 34})
    say('c1', 'A Loaf For Two', 10, GOLD, X0 + 122 * K, Y0 + 35 * K); say('c2', 'Bring', 8, GOLD, X0 + 122 * K, Y0 + 56 * K); say('c3', '2 Rye Flour', 9, WHITE, X0 + 122 * K, Y0 + 69 * K)
    say('c4', 'Reward', 8, GOLD, X0 + 122 * K, Y0 + 90 * K); say('c5', '500 Gil', 9, WHITE, X0 + 122 * K, Y0 + 103 * K)
end

local function over_of(st, own, key, q, pick, title)         -- the settings as they are, with the one pointed at switched on, or the choice under the mouse
    local ov, mine = setmetatable({}, {__index = st.over}), setmetatable({}, {__index = own or {}})
    ov.scale = 1
    if q[1] == 's' then
        if q[2] == st.over then ov[q[3]] = true elseif q[2] == own then mine[q[3]] = true end
    elseif q[1] == 'd' and pick ~= nil then
        local f = PICK[key]
        if type(f) == 'function' then f(ov, pick) elseif f then ov[f] = pick end
        f = OWN[key]
        if type(f) == 'function' then f(mine, pick) elseif f then mine[f] = pick end
    end
    if key:find('Size Of All Of These') then ov._scale = st.over.scale end
    if title == 'Level, Job And ID' then
        ov.tinfo = true
    end
    return ov, mine
end
local function hide_all()
    for _, o in pairs(P.keep) do o:hide() end
    for _, b in pairs(P.bars) do G.style_off(b) end
    if P.ic then O.hide_fx_icons(P.ic) end
    for _, o in pairs(P.cast and P.cast.o or {}) do o:hide() end
    P.on = nil
end
return function(now)
    local W, st = I.W(), I.st()
    local lines = W and W.open and (W.tab == 'heads' or W.tab == 'own') and W.geo and not W.picker and not W.ghosting and not (W.away and W.away()) and W.hover and W.part_lines
    if not lines then P.last = nil; if P.on then hide_all() end return end
    local name, pick, off = W.hover, nil, nil
    if W.drop then                                           -- a list is open: the choice under the mouse
        name = W.drop.name
        local i = tonumber(W.hover:match('^drop_(%d+)$'))
        local l = W.drop.list
        if i and l and l[i] then pick = l[i][1] end
    else
        name = lines[name] and name or name:match('^(.-%d+)[%+%-]$') or name
        if name == 'window' or name == 'drop_back' then name = P.last end          -- (between two lines: the last one goes on)
    end
    local e = name and lines[name]
    local scene = e and S[SCENE[e[3]] or '']
    local q = e and e[1]
    local label = q and (q[1] == 's' and q[4] or q[2])
    if not scene or label == 'How Many At Once' or e[3] == 'Its Look' and label ~= 'Color By Distance' or label == 'Bar Style' and W.drop then P.last = nil; if P.on then hide_all() end return end       -- (Bar Style's list has its own example)
    P.last = name
    if q[1] == 's' then off = q[2][q[3]]; if off == nil then off = q[6] or false end off = not off end
    P.n, P.on = P.n + 1, true
    K = W.k or 1
    FW, FH = U.round((e[3] == 'Icons' and 400 or 300) * K), U.round(140 * K)      -- (a long row of debuffs)
    local sw, sh = I.screen()
    Y0 = U.clamp(W.geo.y + U.round(e[2] * K), 0, math.max(0, sh - FH))
    local left, right = W.geo.x - FW - U.round(8 * K), W.geo.x + W.geo.w + U.round(8 * K)
    local function clear(x)                                  -- on the screen, and none of Libra's own bars under it
        if x < 0 or x + FW > sw then return false end
        for _, b in pairs(I.boxes) do
            local g = b.geo
            if g and x < g.x + g.w and x + FW > g.x and Y0 < g.y + g.h and Y0 + FH > g.y then return false end
        end
        return true
    end
    X0 = (clear(left) or left >= 0 and not clear(right)) and left or right + FW <= sw and right or math.max(0, math.min(left, sw - FW))
    box('frame', X0 - 2, Y0 - 2, FW + 4, FH + 4, W.bcol or {200, 170, 90}); box('bg', X0, Y0, FW, FH, {40, 44, 40})
    local words = label
    if pick ~= nil then for _, v in ipairs(q[3]) do if v[1] == pick then words = label .. ': ' .. v[2] end end end
    say('title', words, 9, GOLD, X0 + 10 * K, Y0 + 6 * K)
    if off then say('off', 'Off Now', 8, GREY, X0 + FW - 10 * K, Y0 + 7 * K, 'r') end
    local own = O.own and O.own.opts and O.own.opts() or nil
    local key = e[3] .. '/' .. label
    local was = st.over
    local ov, mine = over_of(st, own, key, q, pick, e[3])
    P.own = mine
    st.over = ov                                             -- (only while this is drawn: the pieces shared with the real bars read it)
    local ok, why = pcall(scene, ov, now, key)
    st.over = was
    if not ok and P.why ~= why then P.why = why; if LIBRA_SHOW_ERR then LIBRA_SHOW_ERR(why) end end
    for _, o in pairs(P.keep) do if o._used ~= P.n then o:hide() end end
    for _, b in pairs(P.bars) do if b.used ~= P.n then G.style_off(b) end end
    if P.ic and P.ic_used ~= P.n then O.hide_fx_icons(P.ic) end
    if P.cast and P.cast_used ~= P.n then for _, o in pairs(P.cast.o) do o:hide() end end
end

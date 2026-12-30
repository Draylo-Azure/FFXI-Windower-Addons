--[[ basics.lua - the first page of Libra's settings: the eight things most people change, and a few whole looks to try. Everything has more on its own tab. ]]
local I = ...
local O, U, G = I.O, I.U, I.G
local B = {}
local HERE = windower.addon_path:gsub('\\', '/')
local PICK = HERE .. 'rings/shield/pick/'
local GOLD, WHITE = {230, 190, 90}, {240, 240, 245}
local function own() return O.own and O.own.basic and O.own.basic() or nil end
local function step(v, d) return math.floor(v / math.abs(d) + (d > 0 and 1 or -1) * 1 + (d < 0 and 0.999 or 0)) * math.abs(d) end
local function scaled(d)                                 -- the names, the bars and their icons together
    return function()
        local st, o = I.st(), own()
        local now = o and o.size or U.round(st.over.scale * 100)
        local new = U.clamp(step(now, d), 50, 200)
        if o then o.rest = U.clamp(U.round(o.rest + new - now), 50, 200); o.size = new end
        st.over.scale = U.clamp(U.round((st.over.scale + (new - now) / 100) * 100) / 100, 0.4, 2.5)
        st.scale = U.clamp(U.round((st.scale + (new - now) / 100) * 100) / 100, 0.5, 2.5)
    end
end
local SETS = {'Normal', 'Final Fantasy VII', 'Final Fantasy X', 'Diamond Dust', 'Zantetsuken', 'Moogle Party', 'Fight Helper'}
function B.page(p, A)
    local st = I.st()
    local v, o = st.over, own()
    local X = O.ground
    local S = X and X.shields
    local names = not (O.own and O.own.on) and 'game' or o and (o.players == 'off' and not o.mobs and not o.npcs and 'target' or o.players == 'off' and 'mobs' or 'all')
    local function pic(f, x, y, z) if windower.file_exists(f) then p.icon(x, y, z, f, p.bg) end end
    local function bar(x, y, w, h, part, c) p.fill(x, y, w, h, p.edge); p.fill(x + 1, y + 1, w - 2, h - 2, {25, 25, 30}); p.fill(x + 1, y + 1, (w - 2) * part, h - 2, c) end
    local function go(t) return function() I.W().tab, I.W().drop = t, nil; I.W().dirty = true end end
    local cards = {
        {'Names', 'Whose names Libra draws', function(x, y) p.lab(x + 26, y + 14, 'Tiger', 9.5, {245, 235, 130}, 'c'); p.lab(x + 26, y + 32, 'Friend', 9.5, {150, 215, 255}, 'c') end,
            o and function(x, y, w) A.drop(p, x, y, w, 'b_names', {{'all', 'Everyone\'s'}, {'mobs', 'Monsters And NPCs'}, {'target', 'Only Your Target\'s'}, {'game', 'The Game\'s Own', 'Libra draws none, and your target gets the big bar'}}, names, function(n)
                if n == 'game' then O.own.switch(false); st.show_target = true
                else
                    o.players, o.mobs, o.npcs = n == 'all' and 'all' or 'off', n ~= 'target', n ~= 'target'
                    if not O.own.on then O.own.switch(true) end
                end
                G.dirty = true; A.changed()
            end, 'More: the On Target tab') end, 'own'},
        {'HP Bars On Monsters', 'The small bars under their names', function(x, y) bar(x, y + 8, 52, 8, 0.85, {120, 220, 110}); bar(x, y + 20, 52, 8, 0.45, {255, 170, 60}); bar(x, y + 32, 52, 8, 0.15, {255, 80, 70}) end,
            function(x, y, w) A.drop(p, x, y, w, 'b_hp', {{'ours', 'What We\'re Fighting', 'Until they\'re back to full'}, {'hurt', 'Only While Hurt', 'While they take damage, and always at 25% or less'}, {'all', 'Every Monster Near'}, {'off', 'Only Your Target\'s'}},
                not v.mob_bars and 'off' or v.mob_all and 'all' or v.mob_ours and 'ours' or 'hurt', function(n) v.mob_bars, v.mob_all, v.mob_ours = n ~= 'off', n == 'all', n == 'ours'; A.changed() end, 'More: the Over Heads tab') end, 'heads'},
        {'Ring On The Ground', 'Under your target, as wide as it is', function(x, y) if X and v.rings ~= 'off' then local c = X.card(X.set().ring_theme); if c then p.icon(x, y - 2, 52, c, p.bg) end end end,
            X and function(x, y, w)
                local l = {{'off', 'No Ring'}, {'plain', 'Plain'}}
                for _, q in ipairs(X.themes()) do if #l < 45 and q[1] ~= 'plain' then l[#l + 1] = q end end
                local now, there = v.rings == 'off' and 'off' or X.set().ring_theme, false
                for _, q in ipairs(l) do if q[1] == now then there = true end end
                if not there then l[#l + 1] = {now, X.words(now)} end
                A.drop(p, x, y, w, 'b_ring', l, now, function(n) if n == 'off' then v.rings = 'off' else if v.rings == 'off' then v.rings = 'target' end v.ring_theme = n end A.changed() end, 'Hundreds more: the Rings tab', 3)
            end, 'rings'},
        {'Shields', 'Round you and your party, by your buffs', function(x, y) pic(PICK .. 'clocks.png', x, y + 2, 24); pic(PICK .. 'dome.png', x + 28, y + 2, 24); pic(PICK .. 'images.png', x + 14, y + 26, 24) end,
            S and function(x, y, w)
                local now = S.preset_of(v)
                local l = {{'off', 'None'}, {'haste', 'Only Haste', 'Clocks float round whoever is hasted'}, {'some', 'The Usual Ones', 'Stoneskin, shadows, sleep, bind, two-hours and more'}, {'all', 'All Of Them', 'Every buff, ailment and ability that has one'}}
                if now == 'own' then l[#l + 1] = {'own', 'Your Own Choice'} end
                A.drop(p, x, y, w, 'b_shields', l, now, function(n) S.preset(v, n); A.changed() end, 'Each on its own: the Shields tab')
            end, 'shields'},
        {'How Monsters Die', 'What\'s left of one as it falls', function(x, y) local k = S and S.death_pic(S.look(v, 'x_mob')) or 'orbs'; if S and S.kill_of(v) ~= 'off' then pic(PICK .. k .. '.png', x + 4, y + 2, 44) end end,
            S and function(x, y, w)
                local now, l = S.kill_of(v), {{'off', 'As The Game Does'}}
                for _, q in ipairs(S.DEATHS) do l[#l + 1] = {q[1], q[2], q[3]} end
                if now == 'own' then l[#l + 1] = {'own', 'Your Own Choice'} end
                A.drop(p, x, y, w, 'b_kills', l, now, function(n) S.kill_set(v, n); A.changed() end, 'More, and the fallen: the Kills tab', 3)
            end, 'kills'},
        {'Sounds', 'Shields, kills and clicks', function(x, y) pic(PICK .. 'notes.png', x + 6, y + 4, 40) end,
            function(x, y, w)
                local s = S and S.set(v)
                local a, b = s and s.sounds, st.sound_on ~= false
                A.drop(p, x, y, w, 'b_snd', {{'both', 'All Of Them'}, {'fx', 'Only Shields And Kills'}, {'click', 'Only Clicks'}, {'none', 'None'}}, a and b and 'both' or a and 'fx' or b and 'click' or 'none', function(n) if s then s.sounds = n == 'both' or n == 'fx' end st.sound_on = n == 'both' or n == 'click'; A.changed() end, 'How loud: the Kills tab, Sound')
            end, 'kills'},
        {'Size', 'Names, HP bars and icons together', function(x, y) p.lab(x + 6, y + 27, 'A', 10, WHITE); p.lab(x + 22, y + 22, 'A', 19, GOLD) end,
            function(x, y, w) A.stepper(p, x, y, w, 'b_size', (o and o.size or U.round(v.scale * 100)) .. '%', function() scaled(-10)(); A.changed() end, function() scaled(10)(); A.changed() end, 'All of it bigger or smaller. Each has a size of its own too') end, 'own'},
        {'Theme', 'The colors of windows and bars', function(x, y) p.fill(x, y + 6, 52, 34, p.bcol); p.fill(x, y + 6, 52, 34, p.bg, 3); p.lab(x + 26, y + 23, 'Aa', 12, WHITE, 'c') end,
            function(x, y, w) A.drop(p, x, y, w, 'b_theme', I.theme_list(), st.theme, function(n) I.apply_theme(n); A.changed() end, 'More: the Look tab', 4) end, 'bars'},
    }
    local n = 0
    for i, c in ipairs(cards) do
        if c[4] then
            local x, y = A.L1 + n % 2 * 312, 70 + math.floor(n / 2) * 99
            n = n + 1
            A.card(p, x, y, 304, 93)
            c[3](x + 14, y + 22)
            p.lab(x + 82, y + 17, c[1], 10, GOLD); p.lab(x + 82, y + 36, A.cut(c[2], 8, 214), 8, p.soft)
            c[4](x + 82, y + 57, 158)
            local to = c[5] == 'own' and not O.own and 'heads' or c[5]
            p.button(x + 246, y + 57, 46, 20, 'b_more_' .. i, 'More', go(to), false, nil, 'Everything there is about it', 8)
        end
    end
    local y0 = 70 + math.ceil(n / 2) * 99
    if I.sets and #I.sets.ready() > 0 then               -- whole looks, to try on
        A.card(p, A.L1, y0, 616, 118, 'Try A Look')
        p.lab(A.L1 + 604, y0 + 13, I.sets.changed() and 'Changed since' or st.set_on and 'Now: ' .. st.set_on or '//libra set normal goes back to how Libra starts', 8, p.soft, 'r')
        for i, k in ipairs(SETS) do if I.sets.is_ready(k) then I.sets.tile(p, A, k, A.L1 + 8 + (i - 1) * 75.2, y0 + 29, 72, 80, 'b_set_' .. i, GOLD) end end
        local back = I.sets.is_ready(st.set_on) and I.sets.has_back()
        p.button(A.L1 + 8 + 7 * 75.2, y0 + 29, 72, 38, 'b_set_back', 'Go Back', back and function() G.snd(true); I.sets.back(); A.changed() end or nil, false, GOLD, 'What you had before you tried one', 8.5)
        p.button(A.L1 + 8 + 7 * 75.2, y0 + 71, 72, 38, 'b_set_more', 'All Sets', go('sets'), false, nil, 'More to try, and your own', 8.5)
    end
end
return B

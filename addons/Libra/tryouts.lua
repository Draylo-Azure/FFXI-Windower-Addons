--[[ tryouts.lua - the ready-made sets: looks to try on, one click each (//libra setup, Sets, or //libra set <name>).
     They change the rings, shields, kills and holograms. The bars, the names and the theme stay yours; only Normal puts those back too.
     Each: {name, what it is, its pictures, what it makes of the starting look} ]]
local START, U, S, there = ...                           -- the starting look, shields.lua, and whether a ring's moving pictures are here
local function new() return U.copy(START) end
local FX = {rings = true, holo = true, shields = true, kills = true}
local function plain(o)                                  -- nothing on
    o.rings, o.ring_others, o.shade = 'off', 'target', false
    for _, k in ipairs({'burst', 'zone', 'tp', 'level', 'low', 'scan'}) do o.holo[k] = false end
    o.shields.on, o.shields.kills = false, false
    for _, u in pairs(o.shields.by) do u.on = false end
end
local function kill(o, look, more, nm, nmore)            -- how they die: the same for both, unless nm says otherwise
    for _, k in ipairs({'x_mob', 'x_nm'}) do
        local w, m = S.dressed(k, 'x' .. (k == 'x_nm' and nm or look)), k == 'x_nm' and nmore or more
        w.on = true
        for a, b in pairs(m or {}) do w[a] = b end
        o.shields.by[k] = w
    end
end
local function down(o, look, more)                       -- and those who are down
    for _, k in ipairs({'k_me', 'k_party', 'k_near'}) do
        local w = S.dressed(k, look)
        w.on = true
        for a, b in pairs(more or {}) do w[a] = b end
        o.shields.by[k] = w
    end
end
local function on(o, list, more)                         -- these shields, as they come
    for k in list:gmatch('%S+') do
        local w = S.fresh(k)
        w.on = true
        for a, b in pairs(more or {}) do w[a] = b end
        o.shields.by[k] = w
    end
end
local function looks(o, k, more) local w = S.fresh(k); w.on = true; for a, b in pairs(more) do w[a] = b end o.shields.by[k] = w end
local function holo(o, list) for k in list:gmatch('%S+') do o.holo[k] = true end end
-- (Blue Magic rings are made of AzureBook's pictures: without that addon, one of Libra's own)
local INSTEAD = {['mv:mysteriouslight'] = 'sp:Skillchain_Light', ['mv:spectralfloe'] = 'sp:Skillchain_Distortion', ['mv:gatesofhades'] = 'sp:Firaja', ['mv:evryonegrudge'] = 'sp:Skillchain_Darkness', ['mv:dreamflower'] = 'sp:Hastega'}
local function ok(k) if k and INSTEAD[k] and there and not there(k) then return INSTEAD[k] end return k end
local function ring(o, normal, me, party, npc) normal, me, party = ok(normal), ok(me), ok(party); o.ring_theme, o.ring_by.me, o.ring_by.party, o.ring_by.npc = normal, me or normal, party or me or normal, npc or o.ring_by.npc end
local ENFEEBLES = 'sleep bind gravity petrify stun silence paralyze slow blind poison addle terror charm doom curse amnesia'
local TWO_HOUR = 'mightystrikes hundredfists manafont chainspell bloodweapon soulvoice meikyo astralflow spiritsurge azurelore overdrive trance tabularasa soulenslave bolster brazenrush benediction wildcard'
local GUARDS = 'stoneskin shadows migawari magicshield mightyguard asylum fealty sentinel rampart palisade invincible perfectdodge vallation oneforall sforzo'
local L = {
    {'Normal', 'How Libra starts: names, bars, rings, holograms', {'clocks', 'b_red', 'h_burst'}, function() end},
    {'Names And Bars Only', 'No rings, shields, kills or holograms', {'b_none'}, plain},
    {'Final Fantasy VII', 'Bosses shake and fade red. Barriers of glass', {'b_red', 'clocks', 'dome'}, function(o)
        looks(o, 'protect', {shape = 'dome', surface = 'glass', color = 'green', who = 'party'}); looks(o, 'shell', {shape = 'crystal', surface = 'glass', color = 'purple', who = 'party'})
        on(o, 'slow h_raise'); down(o, 'phoenix')
        kill(o, 'boss', {snd = 'my:FF7 Kill.mp3'}, 'crumble', {snd = 'my:FF7 Boss.mp3'})
    end},
    {'Final Fantasy X', 'Pyreflies leave the dead, with their song', {'pyre', 'b_glow', 'orbs'}, function(o)
        ring(o, 'mv:mysteriouslight', 'sp:Curaga_V'); down(o, 'pyre'); kill(o, 'pyre', {snd = 'my:FF10 Pyreflies A.mp3'}, nil, {snd = 'my:FF10 Pyreflies B.mp3'}); on(o, 'reraise haste')
    end},
    {'Diamond Dust', 'Shiva comes for them. Ice all round', {'a_shiva', 'berg', 'crystal'}, function(o)
        ring(o, 'sp:Skillchain_Induration', 'mv:spectralfloe'); kill(o, 'freeze', nil, 'dust'); down(o, 'crystal'); on(o, 'bind stoneskin frost', {surface = 'frost', color = 'cyan'}); looks(o, 'paralyze', {color = 'cyan'})
    end},
    {'Zantetsuken', 'One cut. Odin himself for the notorious ones', {'a_odin', 'swords', 'b_shadow'}, function(o)
        ring(o, 'sp:Skillchain_Darkness', 'sp:Skillchain_Gravitation'); kill(o, 'cut', nil, 'odin'); down(o, 'swords'); on(o, 'meikyo mightystrikes stun')
    end},
    {'Summoner', 'The avatar of the last blow finishes it', {'a_bahamut', 'a_ifrit', 'a_ramuh'}, function(o)
        ring(o, 'random', 'job:auto', 'each'); kill(o, 'avatar', nil, 'mega'); down(o, 'carbuncle'); on(o, 'spikes astralflow astralconduit h_magic'); holo(o, 'burst')
    end},
    {'By The Last Blow', 'Fire burns them, ice freezes them, thunder strikes', {'x_blow', 'b_fire', 'b_ice'}, function(o)
        ring(o, 'each', 'job:auto'); kill(o, 'blow'); down(o, 'halo'); on(o, 'h_magic h_resist')
    end},
    {'Haunted', 'Ghosts, lanterns, and Corse to collect', {'ghost', 'a_corse', 'tonberry'}, function(o)
        ring(o, 'mv:gatesofhades', 'mv:evryonegrudge'); kill(o, 'ghosts', nil, 'reaper'); down(o, 'corse'); on(o, 'doom curse poison blind bloodweapon')
    end},
    {'Moogle Party', 'Moogles, chocobos and flowers, kupo', {'moogle', 'chick', 'petals'}, function(o)
        ring(o, 'mv:dreamflower', 'sp:Curaga_V'); kill(o, 'moogle', nil, 'toss'); down(o, 'moogle'); on(o, 'mazurka charm sleep trance')
    end},
    {'Fight Helper', 'What matters in a fight: ailments, reach, danger', {'zzz', 'h_burst', 'dome'}, function(o)
        o.rings = 'ours'; ring(o, 'each', 'job:auto', 'plain'); o.ring_info.reach, o.ring_info.icon = true, 'edge'
        on(o, ENFEEBLES, {number = true}); on(o, 'asylum fealty sentinel invincible perfectdodge doom'); o.shields.most = 3; holo(o, 'burst zone tp level low'); kill(o, 'fade')
    end},
    {'Everything', 'All of it at once. For showing off', {'dice', 'dragon', 'a_phoenix'}, function(o)
        o.rings, o.ring_others = 'ours', 'party'; ring(o, 'each', 'job:auto', 'each', 'each'); kill(o, 'mix'); down(o, 'phoenix'); on(o, ENFEEBLES .. ' ' .. TWO_HOUR .. ' ' .. GUARDS .. ' haste spikes reraise mazurka h_magic h_move h_resist h_raise')
        o.shields.most = 6; holo(o, 'burst zone tp level low')
    end},
}
local M = {}
for i, q in ipairs(L) do
    M[i] = {name = q[1], words = q[2], pics = q[3], get = function()
        local st = new()
        q[4](st.over)
        local parts = i ~= 1 and FX or nil                -- (Normal: all of it)
        return {what = parts and 'parts' or 'all', parts = parts, st = st, made_here = true}
    end}
end
return M

--[[
    sounds - what the shields, the fallen and the kills sound like. Part of Libra.
      The game's own sounds are read from your game folder as they're played (libs/_LibraSound.dll): none of them come with Libra. Those the game has none for were made for it: sounds/fx.
      Yours: any .wav or .mp3 in sounds/mine can be picked too.
]]
local I, X = ...
local HERE = windower.addon_path:gsub('\\', '/')
local M = {}
-- {key, name, which list, the game's number or a file of Libra's, where it starts, how long at most, its picture in rings/shield/pick}
M.LIST = {
    {'boss', 'Boss', 'kill', 'boss', 0, 0, 'b_red'}, {'crumble', 'Crumbling', 'kill', 'crumble', 0, 0, 'b_stone'}, {'pyre', 'Pyreflies', 'kill', 'pyre', 0, 0, 'pyre'}, {'cut', 'One Cut', 'kill', 'cut', 0, 0, 'swords'}, {'blast', 'Blast Off', 'kill', 'blast', 0, 0, 'shooting'}, {'off', 'Switched Off', 'kill', 'off', 0, 0, 'b_static'},
    {'beam', 'Beamed Up', 'kill', 'beam', 0, 0, 'column'}, {'spin', 'Spinning', 'kill', 'spin', 0, 0, 'planet'}, {'pop', 'Pop', 'kill', 'pop', 0, 0, 'bubble'}, {'mogbomb', 'Mog Bomb', 'kill', 3058, 0, 3, 'toss'}, {'selfd', 'Self-Destruct', 'kill', 10194, 0, 3, 'bomb'}, {'heartx', 'Burst', 'kill', 16045, 0, 2.4, 'hearts'},
    {'vanish', 'Vanishing', 'kill', 14160, 0.6, 2.4, 'ghost'}, {'needles', '1000 Needles', 'kill', 10038, 2.5, 2.2, 'cactuar'}, {'bees', 'Bees', 'kill', 'bees', 0, 0, 'bee'}, {'stampede', 'Stampede', 'kill', 'stampede', 0, 0, 'chick'},
    {'fire', 'Firaga', 'magic', 12124, 0.4, 3, 'b_fire'}, {'ice', 'Blizzaga', 'magic', 12081, 0, 3, 'b_ice'}, {'wind', 'Tornado', 'magic', 12109, 0.7, 3.2, 'tornado'}, {'torn2', 'Tornado II', 'magic', 2110, 0, 0, 'torn2'}, {'quake', 'Quake', 'magic', 12112, 1.0, 3, 's_crack'}, {'thunder', 'Thunder', 'magic', 3009, 0.1, 3, 'b_bolt'}, {'flood', 'Flood', 'magic', 14027, 0.3, 3, 'fountain'},
    {'holy', 'Holy', 'magic', 3026, 1.4, 3, 'b_holy'}, {'drain', 'Drain', 'magic', 12135, 0.2, 2, 'b_blood'}, {'death', 'Death', 'magic', 10137, 0.4, 2.6, 'skull'}, {'meteor', 'Meteor', 'magic', 14164, 0, 2.4, 'spire'}, {'bombt', 'Bomb Toss', 'magic', 13077, 0.7, 2.8, 'bomb'}, {'warp', 'Warp', 'magic', 10174, 0.2, 2.2, 'discs'},
    {'haste', 'Haste', 'magic', 3092, 1.0, 2.6, 'clocks'}, {'protect', 'Protect', 'magic', 3067, 0.5, 2.8, 'shell'}, {'phalanx', 'Phalanx', 'magic', 12069, 1.5, 2.8, 'plates'}, {'skin', 'Stoneskin', 'magic', 12059, 0, 3, 's_stone'}, {'raise', 'Raise', 'magic', 14079, 0.8, 3, 'wings'}, {'raised', 'Raised', 'magic', 3096, 1.8, 3, 'phoenix'},
    {'zan0', 'Odin Rides Up', 'avatar', 32173, 0, 3.2, 'a_odin'}, {'mega0', 'Megaflare, Charging', 'avatar', 32134, 0, 2.6, 'a_bahamut'}, {'mega', 'Megaflare', 'avatar', 32135, 0, 4, 'a_bahamut'}, {'mogb1', 'Mog Bomb, Thrown', 'avatar', 32093, 0, 2.5, 'toss'}, {'mogb2', 'Mog Bomb, Lands', 'avatar', 18228, 0, 1.2, 'toss'}, {'mogb3', 'Mog Bomb, Fuse', 'avatar', 114010, 0, 2, 'toss'}, {'mogb4', 'Mog Bomb Blast', 'avatar', 35123, 0, 3, 'toss'},
    {'zan', 'Zantetsuken', 'avatar', 32174, 0, 3.2, 'a_odin'}, {'zan2', 'Zantetsuken 2', 'avatar', 32175, 0.4, 3, 'a_odin'}, {'ddust', 'Diamond Dust', 'avatar', 32117, 0, 3.6, 'a_shiva'}, {'ddust2', 'Dust Breaks', 'avatar', 32118, 1.6, 3, 'a_shiva'}, {'inferno', 'Inferno', 'avatar', 32044, 0.5, 2.6, 'a_ifrit'}, {'fury', 'Earthen Fury', 'avatar', 32055, 0.2, 3.4, 'a_titan'},
    {'tidal', 'Tidal Wave', 'avatar', 32085, 0.4, 2.2, 'a_leviathan'}, {'aerial', 'Aerial Blast', 'avatar', 32131, 0.2, 2.2, 'a_garuda'}, {'judge', 'Judgment Bolt', 'avatar', 32112, 0.2, 3.2, 'a_ramuh'}, {'searing', 'Searing Light', 'avatar', 32065, 0.4, 2, 'a_carbuncle'}, {'omen', 'Ruinous Omen', 'avatar', 17151, 0, 2.2, 'a_diabolos'}, {'howl', 'Howling Moon', 'avatar', 20036, 0, 2.4, 'a_fenrir'},
    {'glass', 'Ice Shatters', 'break', 'glass', 0, 0, 's_frost'}, {'stone', 'Stone Breaks', 'break', 'stone', 0, 0, 'b_stone'}, {'snap', 'Finger Snap', 'break', 'snap', 0, 0, 'a_shiva'}, {'petri', 'Petrified', 'break', 5020, 0.4, 1.8, 'b_stone'}, {'brk', 'Break', 'break', 14032, 0.8, 3, 's_crack'}, {'telep', 'Telepoint', 'break', 9013, 2.8, 2.6, 'gem'}, {'slash', 'Tachi: Fudo', 'break', 18068, 0, 1.5, 'swords'},
    {'breath', 'Cold Breath', 'soft', 'breath', 0, 0, 's_frost'}, {'level', 'Level Up', 'soft', 7, 1.0, 3.8, 'crown'}, {'bell', 'Bell', 'soft', 6153, 0, 1.2, 'notes'}, {'star', 'Red Star', 'soft', 2182, 3.6, 3, 'orbs'}, {'flash', 'Light', 'soft', 2185, 1.2, 2.4, 'halo'},
}
M.GROUPS = {{'kill', 'Kills', 'Made for the ways monsters go'}, {'magic', 'Magic', 'The game\'s spells'}, {'avatar', 'Avatars', 'Their Astral Flows'}, {'break', 'Breaks', 'Things that shatter, and a snap'}, {'soft', 'Soft', 'Bells and lights'}, {'mine', 'Yours', 'Any .wav or .mp3 in Libra\'s sounds/mine folder'}}
local BY = {}
for _, q in ipairs(M.LIST) do BY[q[1]] = q end
-- what each way to go sounds like by itself: {sound, seconds after it died, how loud} ...
M.OWN = {light = {{'vanish', 0, 0.8}}, burn = {{'fire', 0}}, freeze = {{'ice', 0, 0.8}, {'glass', 1.62}}, stone = {{'brk', 0}}, fade = {{'boss', 0, 0.8}}, portal = {{'death', 0}}, reaper = {{'omen', 1.0}}, odin = {{'zan0', 0.3}, {'zan', 1.86}}, souls = {{'holy', 0, 0.8}}, skull = {{'death', 0}}, code = {{'off', 0.4}}, gold = {{'star', 0.2}},
    stars = {{'heartx', 0.2}, {'heartx', 1.1, 0.7}}, moogle = {{'level', 0}}, blown = {{'wind', 0}}, torn2 = {{'torn2', 0}, {'wind', 0.5, 0.6}}, wash = {{'flood', 0}}, struck = {{'thunder', 0}}, petal = {{'haste', 0, 0.8}}, ghosts = {{'vanish', 0}}, boss = {{'boss', 0}}, crumble = {{'crumble', 0}}, pyre = {{'pyre', 0.2}}, petri = {{'petri', 0}, {'stone', 1.55}}, cut = {{'cut', 0}}, toss = {{'mogb1', 1.4}, {'mogb2', 2.32}, {'mogb3', 3.22}, {'mogb4', 3.63}},
    blast = {{'blast', 0.1}}, tv = {{'off', 0.35}}, into = {{'drain', 0.1}}, flat = {{'fury', 1.5}}, beam = {{'beam', 0.3}}, hole = {{'death', 0.1}}, spin = {{'spin', 0.1}}, pop = {{'pop', 1.52}}, mega = {{'mega0', 0.45}, {'mega', 2.25}}, dust = {{'ice', 0.05, 0.6}, {'glass', 0.72, 0.6}, {'breath', 1.25}, {'ddust', 2.05, 0.7}, {'ice', 3.6, 0.8}, {'snap', 4.94}, {'glass', 5.03}, {'ddust2', 5.03, 0.7}}, dustsnap = {{'breath', 1.55}, {'ddust', 2.35, 0.7}, {'ice', 3.85, 0.8}, {'snap', 5.24}, {'ddust2', 5.27}}, bombs = {{'selfd', 0.4}}, needle = {{'needles', 0.1}}, grudge = {{'omen', 0.6}}, winter = {{'ice', 0.2, 0.7}},
    cards = {{'spin', 0.2}}, heart = {{'heartx', 0.2}}, autumn = {{'wind', 0, 0.6}}, night = {{'pyre', 0.3}}, seal = {{'skin', 0.2}}, bats = {{'vanish', 0}}, rush = {{'stampede', 0}}, fairy = {{'searing', 0.4}}, gem = {{'phalanx', 0}, {'glass', 1.75}}, swarm = {{'bees', 0}}, sheep = {{'stampede', 0}}}
local BY_EL = {[0] = 'inferno', 'ddust', 'aerial', 'fury', 'judge', 'tidal', 'searing', 'omen'}

function M.fine(k)                                       -- is that a sound there could be?
    if type(k) ~= 'string' then return false end
    return k == 'none' or k == 'auto' or k == 'blow' or k == 'any' or BY[k] ~= nil or k:match('^se:%d%d?%d?%d?%d?%d?$') ~= nil or k:match('^my:[^/\\:]+%.%a%w%w$') ~= nil and not k:find('..', 1, true)
end
function M.name(k)
    if k == 'none' then return 'None' elseif k == 'auto' then return 'Its Own' elseif k == 'blow' then return 'By The Blow' elseif k == 'any' then return 'Surprise' end
    return BY[k] and BY[k][2] or k:sub(1, 3) == 'se:' and 'Game Sound ' .. k:sub(4) or k:sub(1, 3) == 'my:' and k:sub(4):gsub('%.%w+$', '') or k
end
function M.pic(k) return BY[k] and BY[k][7] or (k == 'auto' or k == 'any') and 'dice' or k == 'blow' and 'orbs' or 'notes' end
local mine, mine_t
function M.mine(again)                                   -- yours
    if not mine or again or os.clock() - mine_t > 5 then
        mine, mine_t = {}, os.clock()
        local ok, l = pcall(windower.get_dir, HERE .. 'sounds/mine/')
        for _, f in ipairs(ok and type(l) == 'table' and l or {}) do local e = f:lower():match('%.(%w+)$'); if (e == 'wav' or e == 'mp3') and M.fine('my:' .. f) and #f < 80 then mine[#mine + 1] = 'my:' .. f end end
        table.sort(mine, function(a, b) return a:lower() < b:lower() end)
    end
    return mine
end
local paths = {}
local function path(k)                                   -- -> its file, where it starts, how long
    if paths[k] ~= nil then return paths[k] and unpack(paths[k]) end
    local q, n, r = BY[k], nil, nil
    if k:sub(1, 3) == 'my:' then return HERE .. 'sounds/mine/' .. k:sub(4), 0, 12 end
    if q and type(q[4]) == 'string' then r = {HERE .. 'sounds/fx/' .. q[4] .. '.wav', q[5], q[6]}
    else
        n = q and q[4] or tonumber(k:sub(4))
        local root = (windower.ffxi_path or ''):gsub('\\', '/'):gsub('/+$', '')
        for _, w in ipairs({'sound', 'sound2', 'sound3', 'sound4', 'sound5', 'sound6', 'sound9'}) do
            local f = ('%s/%s/win/se/se%03d/se%06d.spw'):format(root, w, math.floor(n / 1000), n)
            local h = io.open(f, 'rb')
            if h then h:close(); r = {f, q and q[5] or 0, q and q[6] or 6}; break end
        end
    end
    paths[k] = r or false
    if r then return unpack(r) end
end
local dll, why
local function helper()
    if dll or why then return dll end
    package.cpath = package.cpath .. ';' .. HERE .. 'libs/?.dll'
    local ok, m = pcall(require, '_LibraSound')
    if ok and type(m) == 'table' and m.play then dll = m else why = true end
    return dll
end
local last, waits = {}, {}
function M.play(k, loud)                                 -- now
    if not M.fine(k) or k == 'none' or k == 'auto' or k == 'blow' or k == 'any' then return false end
    local now, f, from, most = os.clock(), path(k)
    if not f or last[k] and now - last[k] < 0.12 and now >= last[k] or not helper() then return false end
    last[k] = now
    return dll.play(f, math.max(0, math.min(1, loud)), from or 0, most or 0) == 'yes'
end
function M.later(k, at, loud, who) if #waits < 24 then waits[#waits + 1] = {os.clock() + at, k, loud, who} end end
function M.tick()                                        -- each frame: those whose moment has come
    local now, i = os.clock(), 1
    while i <= #waits do
        local q = waits[i]
        if now >= q[1] then table.remove(waits, i); if now - q[1] < 0.5 then M.play(q[2], q[3]) end elseif q[1] - now > 30 then table.remove(waits, i) else i = i + 1 end
    end
end
function M.forget(who) for i = #waits, 1, -1 do if not who or waits[i][4] == who then table.remove(waits, i) end end end
function M.stop() waits = {}; if dll then pcall(dll.stop) end end
-- a kill: its look's own sounds, or the one you picked, or what goes with the last blow, or another each time. pace: how fast it goes. by: the look that goes with the blow. picks: ',boss,cut,'
function M.kill(k, look, el, pace, loud, who, by, picks)
    if k == 'any' then
        local l = {}
        for w in tostring(picks or ''):gmatch('[^,]+') do if M.fine(w) and w ~= 'any' and w ~= 'auto' and w ~= 'blow' and w ~= 'none' then l[#l + 1] = w end end
        if #l == 0 then
            for _, q in ipairs(M.LIST) do if q[3] == 'kill' or q[3] == 'break' or q[3] == 'avatar' then l[#l + 1] = q[1] end end
            for _, w in ipairs(M.mine()) do l[#l + 1] = w end
        end
        return M.later(l[math.random(#l)], 0, loud, who)
    end
    if k == 'blow' then look = by or 'light' elseif k ~= 'auto' then return M.later(k, 0, loud, who) end
    local l = look == 'avatar' and {{BY_EL[el or 6] or 'searing', 1.3}} or M.OWN[look or 'light'] or M.OWN.light
    for _, q in ipairs(l) do M.later(q[1], q[2] * 100 / (pace or 100), loud * (q[3] or 1), who) end
end
windower.register_event('unload', function() M.stop() end)
return M

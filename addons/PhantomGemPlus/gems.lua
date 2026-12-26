-- gems.lua - the phantom gems and who sells them. Part of PhantomGemPlus.
-- In the NPC's own menu order: the number is the gem's place in that menu (its answer is number x 256 + 2).
-- {key item id, merits, name, boss, battlefield, entrance, other names it goes by}
-- Costs checked December 26 2026: Wyrm God and Orb of Radiance went from 30 to 10 merits on July 9 2026.
-- A new battlefield: add the next number here with its key item id (Windower's res/key_items.lua) and cost.
local G = {}
G.LAST = 26
G.NEWEST = 26
G.LIST = {
    [0]  = {2468, 10, 'Shadow Lord',      'Shadow Lord',              'The Shadow Lord',            'Throne Room',                 'shadow lord sl'},
    [1]  = {2470, 10, 'Stellar Fulcrum',  'Kam\'lanaut',              'Return To Delkfutt\'s Tower', 'Stellar Fulcrum',            'stellar fulcrum sf kam kamlan kamlanaut'},
    [2]  = {2469, 10, 'Celestial Nexus',  'Eald\'narche',             'The Celestial Nexus',        'Celestial Nexus',             'celestial nexus cn eald ealdnarche'},
    [3]  = {2471, 15, 'Apathy',           'Ark Angel HM',             'Ark Angels 1',               'Ru\'Aun Gardens (H-4)',       'apathy aahm hm'},
    [4]  = {2472, 15, 'Arrogance',        'Ark Angel EV',             'Ark Angels 4',               'Ru\'Aun Gardens (K-7)',       'arrogance aaev ev'},
    [5]  = {2473, 15, 'Envy',             'Ark Angel MR',             'Ark Angels 3',               'Ru\'Aun Gardens (F-11)',      'envy aamr mr'},
    [6]  = {2474, 15, 'Cowardice',        'Ark Angel TT',             'Ark Angels 2',               'Ru\'Aun Gardens (E-7)',       'cowardice coward aatt tt'},
    [7]  = {2475, 15, 'Rage',             'Ark Angel GK',             'Ark Angels 5',               'Ru\'Aun Gardens (J-11)',      'rage aagk gk'},
    [8]  = {2476, 20, 'Perpetrator',      'All Five Ark Angels',      'Divine Might',               'Ru\'Aun Gardens',             'perpetrator perp pperpetrator pentacide pentacideperpetrator dm divinemight'},
    [9]  = {2545, 10, 'Savage',           'Ouryu',                    'The Savage',                 'Monarch Linn',                'savage savages ouryu'},
    [10] = {2546, 10, 'Warrior\'s Path',  'Tenzen',                   'The Warrior\'s Path',        'Sealion\'s Den',              'warrior warriors war warriorspath tenzen'},
    [11] = {2556, 10, 'Puppet In Peril',  'Lancelord Gaheel Ja',      'Puppet In Peril',            'Jade Sepulcher',              'puppet peril pip gaheel gaheelja lancelord'},
    [12] = {2557, 10, 'Legacy',           'Gessho',                   'Legacy Of The Lost',         'Talacca Cove',                'legacy gessho legacylost'},
    [13] = {2595, 10, 'Head Wind',        'Shikaree X, Y And Z',      'Head Wind',                  'Boneyard Gully',              'headwind head wind shikaree'},
    [14] = {2619, 10, 'Avatar',           'The Six Prime Avatars',    'Trial By Fire, Ice, Wind ...', 'The Cloisters',             'avatar garuda ramuh titan ifrit leviathan levi shiva trial trialbyfire trialbyice trialbywind trialbyearth trialbylightning trialbywater'},
    [15] = {2923, 10, 'Moonlit Path',     'Fenrir Prime',             'The Moonlit Path',           'Full Moon Fountain',          'moonlit moonlitpath path mp fenrir'},
    [16] = {2924, 10, 'Waking Beast',     'Carbuncle Prime',          'Waking The Beast',           'Full Moon Fountain',          'beast wtb wakingbeast carbuncle carby'},
    [17] = {2925, 10, 'Waking Dreams',    'Diabolos',                 'Waking Dreams',              'The Shrouded Maw',            'dream dreams wd wakingdream wakingdreams diabolos'},
    [18] = {2987, 10, 'Feared One',       'Omega And Ultima',         'One To Be Feared',           'Sealion\'s Den',              'fearedone feared fo omega ultima onebefeared'},
    [19] = {2988, 10, 'Dawn',             'Promathia',                'Dawn',                       'Empyreal Paradox',            'dawn promathia prom'},
    [20] = {3185, 10, 'Stygian Pact',     'Odin Prime',               'A Stygian Pact',             'Walk Of Echoes (P)',          'stygian sp stygianpact odin'},
    [21] = {3186, 10, 'Champion',         'Cait Sith',                'Champion Of The Dawn',       'Walk Of Echoes (P)',          'champion championdawn cait caitsith'},
    [22] = {3187, 10, 'Divine',           'Alexander',                'Divine Interference',        'Walk Of Echoes (P)',          'divine alexander alex divineinterference'},
    [23] = {3188, 10, 'Maiden',           'Lady Lilith',              'Maiden Of The Dusk',         'Walk Of Echoes (P)',          'maiden lilith ladylilith maidendusk'},
    [24] = {3261, 10, 'Wyrm God',         'Shinryu',                  'The Wyrm God',               'Abyssea - Empyreal Paradox',  'wyrmgod wyrm wg shinryu shin'},
    [25] = {3356, 10, 'Orb Of Radiance',  'Cloud Of Darkness',        'The Orb\'s Radiance',        'Reisenjima Sanctorium',       'orb orbradiance orbsradiance cloud cloudofdarkness clouddarkness cod radiance'},
    [26] = {3381, 30, 'Ode Of Life',      'Seed Crystal',             'Ode Of Life Bestowing',      'Stellar Fulcrum',             'ode life odelife odelifebestowing bestowing ool seed seedcrystal crystal'},
}
G.NPCS = {                                       -- zone -> who sells them, the menu they open, where they stand
    [231] = {name = 'Trisvain',       menu = 892, town = 'Northern San d\'Oria', at = 'J-7'},
    [236] = {name = 'Raving Opossum', menu = 429, town = 'Port Bastok',          at = 'J-11'},
    [240] = {name = 'Mimble-Pimble',  menu = 895, town = 'Port Windurst',        at = 'L-5'},
}
G.BOX = 'phantom gems box'                       -- stands beside them during a Phantom Gem Campaign: one free gem a day

-- what someone typed -> gem numbers. Several names in a row work, with or without commas: "shadow lord, dawn tenzen"
local DROP = {phantom = true, gem = true, gems = true, of = true, the = true, a = true, ['and'] = true, to = true, ['in'] = true}
local names = {}                                 -- squeezed name -> number
local function squeeze(s) return (s:lower():gsub('[^%w]', '')) end
local function words(s)
    local t = {}
    for w in s:lower():gsub('[,;/]', ' '):gmatch('%S+') do local q = squeeze(w); if q ~= '' and not DROP[q] then t[#t + 1] = q end end
    return t
end
for i = 0, G.LAST do
    local g = G.LIST[i]
    for _, s in ipairs({g[3], g[4], g[5]}) do names[table.concat(words(s))] = names[table.concat(words(s))] or i end
end
for i = 0, G.LAST do for w in G.LIST[i][7]:gmatch('%S+') do names[w] = i end end      -- the short names win
function G.find(s)                               -- list of numbers, or nil and the word nobody knows (and what it could be)
    local w, out, seen, at = words(s), {}, {}, 1
    while at <= #w do
        local got, used
        for n = math.min(6, #w - at + 1), 1, -1 do
            local k = table.concat(w, '', at, at + n - 1)
            local num = n == 1 and k:match('^%d+$') and tonumber(k)
            if names[k] or num and G.LIST[num] then got, used = names[k] or num, n; break end
        end
        if not got then                          -- the start of a name, if only one gem has it
            local hits, l = {}, {}
            if #w[at] >= 3 then for k, i in pairs(names) do if k:sub(1, #w[at]) == w[at] then hits[i] = true end end end
            for i in pairs(hits) do l[#l + 1] = i end
            table.sort(l)
            if #l ~= 1 then return nil, w[at], l end
            got, used = l[1], 1
        end
        if not seen[got] then seen[got] = true; out[#out + 1] = got end
        at = at + used
    end
    return out
end
return G

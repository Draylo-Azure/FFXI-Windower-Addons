-- RandomMountPlus: Copyright (c) 2026, Draylo. All rights reserved.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
--[[
    RandomMountPlus - your mounts in a window, for Windower 4. By Draylo.
    Based on RandomMount by Xurion of Bismarck (random mount from your key items).

      * every mount with its own picture, drawn from the game's own model of that mount
      * //rm: every character on a random mount, each a different one; //rm moogle: everyone on that one; //rm setup: the window
      * favourite areas for each mount (random picks use them there), a block list, how often each was called
      * music of your choice while each mount is out (the game's own mount music otherwise)
      * Collection: which mounts each of your characters has, and which they're missing
      * 31 themes, drag any time, Ctrl + wheel to resize, //rm demo for pictures
      * one file per character (data/<Name>.lua); //rm sync (or //adm sync) copies favourites, blocks, music and the look
      * nothing is sent to the game but the /mount and /dismount you ask for; the music is changed on your screen only

    Window code (text backgrounds, measured sizes, staying on top) as in MagianTrials. Song names: setbgm (Seth VanHeulen).
]]
_addon.name     = 'RandomMountPlus'
_addon.author   = 'Draylo (based on RandomMount by Xurion of Bismarck)'
_addon.version  = '2.3.3'   -- 2.3.3: a mount's own song is set as you call it, so the game's mount music no longer plays for a moment first; 2.3.1: //rm songs <mount> opens the window at that mount's music (MiniMap's mount button); 2.3.0: //rm calls a random mount, //rm setup opens the window; 2.2.3: right-click the Music button to hear the mount's song; 2.2.2: favourite songs, Ride It closes the window, Stop Preview always puts the music back, song info on the bottom line; 2.2.1: songs grouped by BG-Wiki's lists (add-ons, Rhapsodies, TVR, other); 2.2.0: animated mount pictures, centred buttons, song preview always put back; 2.1.0: backgrounds as pictures
_addon.commands = {'rm', 'rmp', 'randommountplus'}

pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off randommountplus: Windower draws them)
LIFT = (function() local E = package.loaded.easel; return type(E) == 'table' and E.lift and E.lift() or nil end)()      -- (lifts a pop-up over the page, so it covers what's under it; nil when Windower draws)
require('pack')
local texts = require('texts')
local images = require('images')
local res = require('resources')
local ontop = require('ontop')
require('updatecheck')                          -- says when a newer version is out (//rm updates off: don't)
require('retire').setup({'RandomMount'})        -- offers to rename the old RandomMount folder (//rm retire)

local PATH = windower.addon_path
local DATA = PATH .. 'data/'
local ART = PATH .. 'art/'
local PICS = PATH .. 'pics/'
local function msg(s) windower.add_to_chat(207, '[rm] ' .. s) end

local MOUNTED_BUFF = 252
local REMOUNT_DELAY = 2.5
local AUTO_DELAY = 7

----------------------------------------------------------------------------- colours and themes
local C = {
    GREEN = {130, 235, 130}, ORANGE = {255, 180, 80}, RED = {255, 95, 95}, GOLD = {255, 218, 110},
    TEAL = {130, 215, 240}, GREY = {165, 165, 170}, WHITE = {240, 240, 240}, DIM = {115, 115, 122},
}
local themes = {
    classic    = {bg = {0, 0, 0, 72}, border = false},
    slate      = {bg = {16, 18, 24, 190}, border = {150, 160, 180, 255, 2}},
    vanadiel   = {bg = {10, 20, 60, 200}, border = {170, 190, 255, 255, 2}},
    azure      = {bg = {4, 22, 40, 200}, border = {60, 180, 230, 255, 2}},
    gold       = {bg = {20, 14, 4, 200}, border = {220, 180, 90, 255, 2}},
    crimson    = {bg = {30, 6, 8, 200}, border = {200, 70, 70, 255, 2}},
    glass      = {bg = {255, 255, 255, 28}, border = {255, 255, 255, 120, 1}},
    sandoria   = {bg = {40, 8, 12, 205}, border = {200, 200, 215, 255, 2}},
    bastok     = {bg = {18, 26, 36, 205}, border = {80, 150, 230, 255, 2}},
    windurst   = {bg = {8, 28, 14, 205}, border = {220, 190, 80, 255, 2}},
    jeuno      = {bg = {30, 12, 34, 205}, border = {225, 185, 90, 255, 2}},
    ahturhgan  = {bg = {4, 32, 34, 205}, border = {215, 180, 110, 255, 2}},
    adoulin    = {bg = {34, 40, 44, 200}, border = {225, 240, 225, 255, 2}},
    ffwindow   = {bg = {8, 16, 96, 215}, border = {225, 230, 240, 255, 2}},
    promathia  = {bg = {8, 6, 12, 215}, border = {190, 170, 230, 255, 2}},
    abyssea    = {bg = {24, 6, 30, 210}, border = {220, 60, 200, 255, 2}},
    dynamis    = {bg = {16, 2, 4, 215}, border = {170, 20, 30, 255, 2}},
    moghouse   = {bg = {40, 26, 16, 210}, border = {235, 220, 180, 255, 2}},
    crystal    = {bg = {170, 220, 235, 60}, border = {235, 250, 255, 200, 1}},
    fire       = {bg = {36, 8, 4, 205}, border = {240, 90, 40, 255, 2}},
    ice        = {bg = {10, 26, 40, 200}, border = {170, 230, 255, 255, 2}},
    wind       = {bg = {6, 30, 16, 200}, border = {90, 220, 120, 255, 2}},
    earth      = {bg = {34, 24, 6, 205}, border = {220, 160, 50, 255, 2}},
    lightning  = {bg = {24, 8, 40, 205}, border = {190, 120, 255, 255, 2}},
    water      = {bg = {4, 12, 40, 205}, border = {50, 120, 240, 255, 2}},
    light      = {bg = {40, 36, 24, 190}, border = {255, 245, 200, 255, 2}},
    dark       = {bg = {8, 4, 14, 220}, border = {120, 70, 170, 255, 2}},
    moogle     = {bg = {40, 34, 40, 200}, border = {230, 50, 70, 255, 2}},
    chocobo    = {bg = {44, 36, 6, 205}, border = {250, 210, 60, 255, 2}},
    mythril    = {bg = {28, 32, 38, 200}, border = {200, 210, 225, 255, 2}},
    tonberry   = {bg = {14, 30, 20, 205}, border = {255, 150, 40, 255, 2}},
}
local theme_names = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok',
    'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse',
    'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo',
    'mythril', 'tonberry'}

----------------------------------------------------------------------------- songs (setbgm's list)
local SONGS = {
    [0] = 'No Music',
    [25]='The Voracious Resurgence', [26]='The Devoured', [27]='Enroaching Perils', [28]='The Destiny Destroyers', [29]="Devils' Delight",  [30]="Sojourner", [31]='Black Stars Rise', [32]='All Smiles',
    [33]='Valhalla', [34]="We Are Vana'diel", [35]='Goddessspeed', [36]='Good Fortune', [37]='All-Consuming Chaos', [38]='Your Choice',
    [40]='Cloister of Time and Souls', [41]='Royal Wanderlust', [42]='Snowdrift Waltz', [43]='Troubled Shadows', [44]='Where Lords Rule Not', [45]='Summers Lost', [46]='Goddess Divine', [47]='Echoes of Creation', [48]='Main Theme', [49]='Luck of the Mog',
    [50]='Feast of the Ladies', [51]='Abyssea - Scarlet Skies, Shadowed Plains', [52]='Melodies Errant', [53]='Shinryu', [54]='Everlasting Bonds', [55]='Provenance Watcher', [56]='Where it All Begins', [57]='Steel Sings, Blades Dance', [58]='A New Direction', [59]='The Pioneers',
    [60]='Into Lands Primeval - Ulbuka', [61]="Water's Umbral Knell", [62]='Keepers of the Wild', [63]='The Sacred City of Adoulin', [64]='Breaking Ground', [65]='Hades', [66]='Arciela', [67]='Mog Resort', [68]='Worlds Away', [69]="Distant Worlds (Nanaa Mihgo's version)",
    [70]='Monstrosity', [71]="The Pioneers (Nanaa Mihgo's version)", [72]='The Serpentine Labyrinth', [73]='The Divine', [74]='Clouds Over Ulbuka', [75]='The Price', [76]='Forever Today', [77]='Distant Worlds (Instrumental)', [78]='Forever Today (Instrumental)', [79]='Iroha',
    [80]='The Boundless Black', [81]='Isle of the Gods', [82]='Wail of the Void', [83]="Rhapsodies of Vana'diel", [84]="Full Speed Ahead!", [85]="Times Grow Tense", [86]="Shadow Lord (Record Keeper Remix)", [87]="For a Friend", [88]="Between Dreams and Reality", [89]="Disjoined One", [90]="Winds of Change",
    [101]='Battle Theme', [102]='Battle in the Dungeon #2', [103]='Battle Theme #2', [104]='A Road Once Traveled', [105]='Mhaura', [106]='Voyager', [107]="The Kingdom of San d'Oria", [108]="Vana'diel March", [109]='Ronfaure',
    [110]='The Grand Duchy of Jeuno', [111]='Blackout', [112]='Selbina', [113]='Sarutabaruta', [114]='Batallia Downs', [115]='Battle in the Dungeon', [116]='Gustaberg', [117]="Ru'Lude Gardens", [118]='Rolanberry Fields', [119]='Awakening',
    [120]="Vana'diel March #2", [121]='Shadow Lord', [122]='One Last Time', [123]='Hopelessness', [124]='Recollection', [125]='Tough Battle', [126]='Mog House', [127]='Anxiety', [128]='Airship', [129]='Hook, Line and Sinker',
    [130]='Tarutaru Female', [131]='Elvaan Female', [132]='Elvaan Male', [133]='Hume Male', [134]='Yuhtunga Jungle', [135]='Kazham', [136]='The Big One', [137]='A Realm of Emptiness', [138]="Mercenaries' Delight", [139]='Delve',
    [140]='Wings of the Goddess', [141]='The Cosmic Wheel', [142]='Fated Strife -Besieged-', [143]='Hellriders', [144]='Rapid Onslaught -Assault-', [145]='Encampment Dreams', [146]='The Colosseum', [147]='Eastward Bound...', [148]='Forbidden Seal', [149]='Jeweled Boughs',
    [150]='Ululations from Beyond', [151]='The Federation of Windurst', [152]='The Republic of Bastok', [153]='Prelude', [154]='Metalworks', [155]='Castle Zvahl', [156]="Chateau d'Oraguille", [157]='Fury', [158]='Sauromugue Champaign', [159]='Sorrow',
    [160]='Repression (Memoro de la Stono)', [161]='Despair (Memoro de la Stono)', [162]='Heavens Tower', [163]='Sometime, Somewhere', [164]='Xarcabard', [165]='Galka', [166]='Mithra', [167]='Tarutaru Male', [168]='Hume Female', [169]='Regeneracy',
    [170]='Buccaneers', [171]='Altepa Desert', [172]='Black Coffin', [173]='Illusions in the Mist', [174]='Whispers of the Gods', [175]="Bandits' Market", [176]='Circuit de Chocobo', [177]='Run Chocobo, Run!', [178]='Bustle of the Capital', [179]="Vana'diel March #4",
    [180]='Thunder of the March', [181]='Dash de Chocobo (Low Quality)', [182]='Stargazing', [183]="A Puppet's Slumber", [184]='Eternal Gravestone', [185]='Ever-Turning Wheels', [186]='Iron Colossus', [187]='Ragnarok', [188]='Choc-a-bye Baby', [189]='An Invisible Crown',
    [190]="The Sanctuary of Zi'Tah", [191]='Battle Theme #3', [192]='Battle in the Dungeon #3', [193]='Tough Battle #2', [194]='Bloody Promises', [195]='Belief', [196]='Fighters of the Crystal', [197]='To the Heavens', [198]="Eald'narche", [199]="Grav'iton",
    [200]='Hidden Truths', [201]='End Theme', [202]='Moongate (Memoro de la Stono)', [203]='Ancient Verse of Uggalepih', [204]="Ancient Verse of Ro'Maeve", [205]='Ancient Verse of Altepa', [206]='Revenant Maiden', [207]="Ve'Lugannon Palace", [208]='Rabao', [209]='Norg',
    [210]="Tu'Lia", [211]="Ro'Maeve", [212]='Dash de Chocobo', [213]='Hall of the Gods', [214]='Eternal Oath', [215]='Clash of Standards', [216]='On this Blade', [217]='Kindred Cry', [218]='Depths of the Soul', [219]='Onslaught',
    [220]='Turmoil', [221]='Moblin Menagerie - Movalpolos', [222]='Faded Memories - Promyvion', [223]='Conflict: March of the Hero', [224]='Dusk and Dawn', [225]="Words Unspoken - Pso'Xja", [226]='Conflict: You Want to Live Forever?', [227]='Sunbreeze Shuffle', [228]="Gates of Paradise - The Garden of Ru'Hmet", [229]='Currents of Time',
    [230]='A New Horizon - Tavnazian Archipelago', [231]='Celestial Thunder', [232]='The Ruler of the Skies', [233]="The Celestial Capital - Al'Taieu", [234]='Happily Ever After', [235]='First Ode: Nocturne of the Gods', [236]='Fourth Ode: Clouded Dawn', [237]='Third Ode: Memoria de la Stona', [238]='A New Morning', [239]='Jeuno -Starlight Celebration-',
    [240]='Second Ode: Distant Promises', [241]='Fifth Ode: A Time for Prayer', [242]='Unity', [243]="Grav'iton", [244]='Revenant Maiden', [245]='The Forgotten City - Tavnazian Safehold', [246]='March of the Allied Forces', [247]='Roar of the Battle Drums', [248]='Young Griffons in Flight', [249]='Run Maggot, Run!',
    [250]='Under a Clouded Moon', [251]='Autumn Footfalls', [252]='Flowers on the Battlefield', [253]='Echoes of a Zypher', [254]='Griffons Never Die',
    [900]='Distant Worlds',
}
local SONG_ORDER = {}                            -- by name, A to Z (No Music first)
for id, n in pairs(SONGS) do if id ~= 0 then SONG_ORDER[#SONG_ORDER + 1] = id end end
table.sort(SONG_ORDER, function(a, b) return SONGS[a]:lower():gsub('^the ', '') < SONGS[b]:lower():gsub('^the ', '') end)


-- which expansion or update each song came with: BG-Wiki's Music page (Dec 2026), with the songs it doesn't list placed by hand
-- (181/203/205 sit in the game's Zilart music folder; 69/71/77/86 are orchestrion and campaign songs)
local GROUPS = {'Original', 'Zilart', 'Promathia', 'Aht Urhgan', 'Goddess', 'Add-Ons', 'Adoulin', 'Rhapsodies', 'Voracious', 'Other'}
local GROUP_NAME = {Original = 'the original game', Zilart = 'Rise of the Zilart', Promathia = 'Chains of Promathia', ['Aht Urhgan'] = 'Treasures of Aht Urhgan',
    Goddess = 'Wings of the Goddess', ['Add-Ons'] = "the add-ons: A Crystalline Prophecy, A Moogle Kupo d'Etat, A Shantotto Ascension, Abyssea, Voidwatch",
    Adoulin = 'Seekers of Adoulin', Rhapsodies = "Rhapsodies of Vana'diel", Voracious = 'The Voracious Resurgence',
    Other = 'other updates: mounts, Monstrosity, Ambuscade, Dynamis Divergence, Omen, Sortie, Odyssey, festivals, orchestrion'}
local SONG_GROUP = {}
for g, ids in pairs({
    Original = {101,102,103,104,105,106,107,108,109,110,111,112,113,114,115,116,117,118,119,120,121,122,123,124,125,126,127,128,130,131,132,133,151,152,153,154,155,156,157,158,159,160,161,162,163,164,165,166,167,168,169,170,214},
    Zilart = {134,135,171,181,190,191,192,193,194,195,196,197,198,199,200,201,202,203,204,205,206,207,208,209,210,211,212,213,227},
    Promathia = {129,136,137,218,219,220,221,222,223,224,225,226,228,229,230,231,232,233,234,235,236,237,238,239,240,241,242,243,244,245,900},
    ['Aht Urhgan'] = {138,139,142,143,144,146,147,148,149,150,172,173,174,175,176,177,178,179,183,184,185,186,187,188,189},
    Goddess = {40,41,42,43,44,45,46,54,140,141,145,180,182,215,216,217,246,247,248,249,250,251,252,253,254},
    ['Add-Ons'] = {47,48,49,50,51,52,53,55,56},
    Adoulin = {57,58,59,60,61,62,63,64,65,66,67,68,72,73,74,75,76,78},
    Rhapsodies = {79,80,81,82,83},
    Voracious = {25,26,27,28,31,32,33,34,37,38},
    Other = {29,30,35,36,69,70,71,77,84,85,86,87,88,89,90},
}) do for _, id in ipairs(ids) do SONG_GROUP[id] = g end end
for id in pairs(SONGS) do if id ~= 0 and not SONG_GROUP[id] then SONG_GROUP[id] = 'Other' end end
local SONG_FROM = {[47] = 'A Crystalline Prophecy', [48] = 'A Crystalline Prophecy and Abyssea', [49] = "A Moogle Kupo d'Etat", [50] = 'A Shantotto Ascension',
    [51] = 'Abyssea', [52] = 'Abyssea', [53] = 'Abyssea', [55] = 'Voidwatch', [56] = 'Provenance', [84] = 'Mounts', [70] = 'Monstrosity', [85] = 'Ambuscade',
    [88] = 'Dynamis - Divergence', [89] = 'Dynamis - Divergence', [87] = 'Omen', [90] = "Heroines' Combat II", [35] = 'Sortie', [36] = 'Sortie',
    [29] = 'Harvest Festival', [30] = 'Odyssey', [86] = 'Record Keeper campaign', [69] = 'Orchestrion', [71] = 'Orchestrion', [77] = 'Orchestrion'}
local function song_from(id)
    local g = SONG_GROUP[id]
    return SONG_FROM[id] or (g == 'Original' and 'The Original Game') or (g and GROUP_NAME[g]:gsub('^the ', 'The ')) or ''
end
local function song_letter(id) local n = (SONGS[id] or ''):gsub('^The ', ''); return n:sub(1, 1):upper() end
local function song_label(id) if id == nil then return 'The Game\'s Own Music' elseif id == 0 then return 'No Music' end return (SONGS[id] or ('Song ' .. id)) .. ' (' .. id .. ')' end

----------------------------------------------------------------------------- helpers
local U = {}
function U.copy(t) local o = {}; for k, v in pairs(t) do o[k] = type(v) == 'table' and U.copy(v) or v end; return o end
function U.ser(v, ind)
    ind = ind or ''
    if type(v) == 'table' then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) if type(a) == type(b) then return a < b end return type(a) == 'number' end)
        local out = {'{\n'}
        for _, k in ipairs(keys) do
            local kk = type(k) == 'number' and ('[' .. k .. ']') or (k:match('^[%a_][%w_]*$') and k or ('[%q]'):format(k))
            out[#out + 1] = ind .. '    ' .. kk .. ' = ' .. U.ser(v[k], ind .. '    ') .. ',\n'
        end
        out[#out + 1] = ind .. '}'
        return table.concat(out)
    elseif type(v) == 'string' then return ('%q'):format(v) end
    return tostring(v)
end
function U.clamp(v, a, b) return math.max(a, math.min(b, v)) end
function U.round(v) return math.floor(v + 0.5) end
function U.mix(a, b, t) return {U.round(a[1] + (b[1] - a[1]) * t), U.round(a[2] + (b[2] - a[2]) * t), U.round(a[3] + (b[3] - a[3]) * t)} end
function U.inside(g, x, y) return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
local CW = {26,29,47,65,57,90,75,27,34,34,54,57,29,32,29,41,57,57,57,57,57,57,57,57,57,57,29,29,57,57,57,48,90,69,67,64,74,56,55,72,77,33,33,66,56,94,81,80,63,80,66,55,58,76,65,97,67,62,58,33,41,33,57,41,36,60,63,51,63,59,39,56,66,31,31,62,31,98,66,62,63,63,45,50,43,66,57,86,58,57,49,39,55,39,57}
function U.width(s, size)
    local n = 0
    for i = 1, #s do n = n + (CW[s:byte(i) - 31] or 57) end
    return n / 100 * size * 4 / 3 * 1.06
end
function U.cut(s, size, w)
    if U.width(s, size) <= w then return s end
    while #s > 1 and U.width(s .. '..', size) > w do s = s:sub(1, -2) end
    return (s:gsub('[%s,.]+$', '')) .. '..'
end
function U.wrap(s, size, w, max)
    local out = {}
    for para in (s .. '\n'):gmatch('(.-)\n') do
        local line = ''
        for word in para:gmatch('%S+') do
            local try = line == '' and word or line .. ' ' .. word
            if line ~= '' and U.width(try, size) > w then out[#out + 1] = line; line = word else line = try end
        end
        out[#out + 1] = line
    end
    while out[#out] == '' do out[#out] = nil end
    if max and #out > max then
        for i = #out, max + 1, -1 do out[i] = nil end
        if max > 0 then out[max] = U.cut(out[max] .. ' ...', size, w) end
    end
    return out
end
local function cap(s) return (s:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)) end
local function norm(s) return (s or ''):lower():gsub('[^%w]', '') end
function U.sound(name) if not st or st.sounds ~= false then windower.play_sound(ART .. name .. '.wav') end end

----------------------------------------------------------------------------- the mounts (worked out once)
local MOUNTS, BY_KEY, KI_MOUNT = {}, {}, {}
for id, m in pairs(res.mounts) do
    if m.en and m.en ~= '' then
        local e = {id = id, name = m.en, key = norm(m.en)}
        e.pic = PICS .. e.key .. '.png'
        MOUNTS[#MOUNTS + 1] = e
        BY_KEY[e.key] = e
    end
end
table.sort(MOUNTS, function(a, b) return a.name < b.name end)
local BY_ID = {}
for _, m in ipairs(MOUNTS) do BY_ID[m.id] = m end
for id, ki in pairs(res.key_items) do
    local n = (ki.en or ''):lower()
    if ki.category == 'Mounts' then
        -- "♪Red crab companion" -> "redcrab" (also "♪Fenrir whistle", "♪Levitus key", "♪Byakko"): an exact match,
        -- so "Crab" never catches "Red Crab" or "Bubble Crab"
        local k = n:gsub('^[^%a]+', '')
        for _, word in ipairs({'companion', 'whistle', 'key'}) do k = k:gsub('%s+' .. word .. '%s*$', '') end
        k = norm(k)
        if BY_KEY[k] then KI_MOUNT[id] = BY_KEY[k] end
    elseif n == 'chocobo license' and BY_KEY.chocobo then
        KI_MOUNT[id] = BY_KEY.chocobo
    end
end

local ALIASES = {
    mog = 'moogle', moog = 'moogle', moogles = 'moogle', kupo = 'moogle',
    pot = 'magic pot', chair = 'spectral chair', ghost = 'spectral chair',
    choco = 'chocobo', bird = 'chocobo', noble = 'noble chocobo',
    goob = 'goobbue', goobue = 'goobbue', turtle = 'adamantoise', tortoise = 'adamantoise', adam = 'adamantoise',
    wolf = 'fenrir', giant = 'iron giant', golem = 'iron giant', war = 'warmachine', machine = 'warmachine',
    cat = 'coeurl', lion = 'coeurl', ram = 'sheep', bug = 'beetle', lizard = 'raptor', dino = 'raptor',
    pig = 'buffalo', boar = 'raaz', tigre = 'tiger', whitetiger = 'byakko', unicorn = 'alicorn', horse = 'ixion',
}
local function find_mount(text)
    local q = norm(text)
    if q == '' then return nil end
    if BY_KEY[q] then return BY_KEY[q] end
    if ALIASES[q] and BY_KEY[norm(ALIASES[q])] then return BY_KEY[norm(ALIASES[q])] end
    local function best(test)
        local hit
        for _, m in ipairs(MOUNTS) do if test(m) and (not hit or #m.key < #hit.key) then hit = m end end
        return hit
    end
    local low = text:lower()
    return best(function(m) return m.key:sub(1, #q) == q end)
        or best(function(m) return (' ' .. m.name:lower()):find(' ' .. low, 1, true) ~= nil end)
        or best(function(m) return m.key:find(q, 1, true) ~= nil end)
        or (#q >= 3 and best(function(m)
            local i = 1
            for c in q:gmatch('.') do i = m.key:find(c, i, true); if not i then return false end; i = i + 1 end
            return m.key:sub(1, 1) == q:sub(1, 1)
        end))
        or nil
end

----------------------------------------------------------------------------- settings (one file per character)
local defaults = {
    x = -1, y = -1, scale = 1, theme = 'chocobo', font = 'Segoe UI', open = false, tab = 'mounts',
    mode = 'mix', auto = false, sounds = true, music_on = true, anim = true, fsongs = {}, msort = 'name',
    blocked = {},                 -- {'crab', ...}
    favs = {},                    -- [zone id] = {'moogle', ...}
    music = {},                   -- [mount key] = song id
    calls = {},                   -- [mount key] = times called (this character)
    owned = {},                   -- {'moogle', ...}: written so your other characters can show your collection
    zones = {},                   -- areas you've been in, newest first (for picking favourite areas)
    sm = {},                      -- how big a background's characters are, once measured
    want = {},
    synced = 0,
}
st, me = nil, nil                -- (global: the sound helper reads st)
local S, P, W, I, Cmd, MU = {}, {}, {}, {}, {}, {}
local DEMO = nil

function S.path(name) return DATA .. name .. '.lua' end
function S.save()
    if not st or not me or DEMO then return end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    local file, tmp = S.path(me), DATA .. me .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then return end
    f:write('return ' .. U.ser(st, '') .. '\n')
    f:close()
    os.remove(file)
    os.rename(tmp, file)
end
function S.later() S.due = S.due or os.clock() + 3 end
local function read_file(p)
    local fn = loadfile(p)
    if not fn then return nil end
    setfenv(fn, {})
    local ok, t = pcall(fn)
    return ok and type(t) == 'table' and t or nil
end
function S.clean(t)
    local s = U.copy(defaults)
    for k, v in pairs(type(t) == 'table' and t or {}) do if type(v) == type(defaults[k]) then s[k] = v end end
    if not themes[s.theme] then s.theme = defaults.theme end
    if s.mode ~= 'same' then s.mode = 'mix' end
    s.scale = U.clamp(tonumber(s.scale) or 1, 0.6, 2)
    local favs = {}
    for z, l in pairs(s.favs) do z = tonumber(z); if z and type(l) == 'table' and #l > 0 then favs[z] = l end end
    s.favs = favs
    return s
end
function S.load() st = S.clean(read_file(S.path(me))) end
function S.step_theme(dir)
    local at = 1
    for i, n in ipairs(theme_names) do if n == st.theme then at = i end end
    return theme_names[(at - 1 + dir) % #theme_names + 1]
end
function S.say(text, col, secs) S.note = {text = text, col = col or C.TEAL, till = os.clock() + (secs or 6)}; W.dirty = true end

---- //rm sync: favourites, blocks, music and the look go to your other characters (counts and collections stay each one's own)
local SYNC_PATH = DATA .. '_sync.lua'
local SYNC_KEYS = {'mode', 'auto', 'sounds', 'music_on', 'blocked', 'favs', 'music', 'theme', 'scale', 'x', 'y', 'font', 'anim', 'fsongs'}
function S.sync()
    if DEMO then return S.say('Not in the demo.', C.ORANGE) end
    st.synced = os.time(); S.save()
    local s = {}
    for _, k in ipairs(SYNC_KEYS) do s[k] = st[k] end
    local f = io.open(SYNC_PATH, 'w')
    if not f then return msg('Could not write data/_sync.lua.') end
    f:write('return ' .. U.ser({from = me, t = st.synced, st = s}, '') .. '\n')
    f:close()
    windower.send_ipc_message('rmp sync')
    S.say('Copied favourites, blocks, music and the look to your other characters.', C.GREEN)
    msg('Copied this character\'s favourites, blocks, music and look to your other characters. Logged-out ones take them on when they next load.')
end
function S.adopt()
    local t = read_file(SYNC_PATH)
    if not t or type(t.st) ~= 'table' or t.from == me or (tonumber(st.synced) or 0) >= (tonumber(t.t) or 0) then return nil end
    for _, k in ipairs(SYNC_KEYS) do if t.st[k] ~= nil then st[k] = U.copy({v = t.st[k]}).v end end
    st.synced = tonumber(t.t)
    st = S.clean(st)
    S.save()
    W.dirty = true
    return t.from
end

----------------------------------------------------------------------------- your mounts, and everyone's (Collection)
local function owned_now()
    local list, have = {}, {}
    for _, id in ipairs(windower.ffxi.get_key_items() or {}) do
        local m = KI_MOUNT[id]
        if m and not have[m.key] then have[m.key] = true; list[#list + 1] = m end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list, have
end
function P.have()                                 -- this character's mounts: [key] = true
    if DEMO then return DEMO.chars[DEMO.me].have end
    local _, have = owned_now()
    return have
end
function P.note_owned()                           -- written in our own file, for the other characters' Collection
    if DEMO or not st then return end
    local list = owned_now()
    if #list == 0 then return end                 -- (key items not loaded yet)
    local keys = {}
    for _, m in ipairs(list) do keys[#keys + 1] = m.key end
    if table.concat(keys, ',') ~= table.concat(st.owned, ',') then st.owned = keys; S.later(); W.dirty = true end
end
-- every character's file (each window only ever writes its own): name, mounts, calls. Read at most every few seconds.
function P.all()
    if DEMO then return DEMO.chars, DEMO.order end
    local now = os.clock()
    if P.cache and now - P.cache_t < 4 then return P.cache, P.order end
    local chars, order = {}, {}
    local ok, files = pcall(windower.get_dir, DATA)
    for _, f in ipairs(ok and type(files) == 'table' and files or {}) do
        local name = f:match('^(%u[%a]+)%.lua$')
        if name then
            local t = name == me and st or read_file(DATA .. f)
            if t then
                local have = {}
                for _, k in ipairs(type(t.owned) == 'table' and t.owned or {}) do have[k] = true end
                chars[name] = {have = have, calls = type(t.calls) == 'table' and t.calls or {}}
                order[#order + 1] = name
            end
        end
    end
    if me and not chars[me] then chars[me] = {have = P.have(), calls = st.calls}; order[#order + 1] = me end
    if me then chars[me].have = P.have() end
    table.sort(order, function(a, b) if a == me then return true elseif b == me then return false end return a < b end)
    P.cache, P.cache_t, P.order = chars, now, order
    return chars, order
end
function P.forget() P.cache = nil end
function P.calls(key, who)                       -- times called: by one character, or (who = nil) by everyone
    local chars = P.all()
    if who then return chars[who] and tonumber(chars[who].calls[key]) or 0 end
    local n = 0
    for _, c in pairs(chars) do n = n + (tonumber(c.calls[key]) or 0) end
    return n
end
function P.owners(key)
    local chars, order = P.all()
    local l = {}
    for _, n in ipairs(order) do if chars[n].have[key] then l[#l + 1] = n end end
    return l, #order
end
function P.me() return DEMO and DEMO.me or me end

----------------------------------------------------------------------------- picking and riding
local function is_mounted()
    if DEMO then return DEMO.mounted end
    local p = windower.ffxi.get_player()
    if not p then return false end
    for _, b in ipairs(p.buffs or {}) do if b == MOUNTED_BUFF then return true end end
    return false
end
local function zone_id() local i = windower.ffxi.get_info(); return i and i.zone or 0 end
local function zone_name(z) local r = res.zones[z]; return r and r.en or ('Area ' .. tostring(z)) end
local function is_blocked(key) for _, k in ipairs(st.blocked) do if k == key then return true end end return false end
local function is_fav(key, z)
    for _, k in ipairs(st.favs[z or zone_id()] or {}) do if k == key then return true end end
    return false
end
local function fav_zones(key)
    local l = {}
    for z, ks in pairs(st.favs) do for _, k in ipairs(ks) do if k == key then l[#l + 1] = z end end end
    table.sort(l, function(a, b) return zone_name(a) < zone_name(b) end)
    return l
end

local R = {last = nil, pending = nil, want = nil}
local function send(cmd)
    if DEMO then return S.say('Demo: ' .. cmd .. ' (nothing is sent)', C.TEAL) end
    windower.send_command(cmd)
end
local function mount(m)
    R.last = m.key
    R.want = {key = m.key, t = os.clock()}       -- counted when the mounted status comes (see 'gain buff')
    MU.ready(m.key)
    send(('input /mount "%s"'):format(m.name))
end
local function get_on(m)
    if R.pending then coroutine.close(R.pending); R.pending = nil end
    if is_mounted() then
        send('input /dismount')
        R.pending = coroutine.schedule(function() R.pending = nil; mount(m) end, REMOUNT_DELAY)
    else
        mount(m)
    end
end
local function get_off()
    if R.pending then coroutine.close(R.pending); R.pending = nil end
    if is_mounted() then send('input /dismount') end
end
local function my_rank()
    local party, names = windower.ffxi.get_party() or {}, {}
    for _, k in ipairs({'p0', 'p1', 'p2', 'p3', 'p4', 'p5'}) do
        local m = party[k]
        if m and m.name then names[#names + 1] = m.name end
    end
    table.sort(names)
    for i, n in ipairs(names) do if n == me then return i - 1 end end
    return 0
end
local function shuffled(seed)                    -- every mount, in an order every window works out the same
    local l = {}
    for i, m in ipairs(MOUNTS) do l[i] = m end
    local x = seed % 2147483647
    if x <= 0 then x = x + 2147483646 end
    for i = #l, 2, -1 do
        x = (x * 16807) % 2147483647
        local j = (x % i) + 1
        l[i], l[j] = l[j], l[i]
    end
    return l
end
local function pick(seed)
    local have = P.have()
    if not next(have) then return nil, 'none' end
    local pool = {}
    for _, k in ipairs(st.favs[zone_id()] or {}) do if have[k] then pool[k] = true end end
    local from_favs = next(pool) ~= nil
    if not from_favs then
        for k in pairs(have) do if not is_blocked(k) then pool[k] = true end end
        if not next(pool) then for k in pairs(have) do pool[k] = true end end
    end
    if seed then                                 -- character N takes the Nth of its choices, in the shared order
        local l = {}
        for _, m in ipairs(shuffled(seed)) do if pool[m.key] then l[#l + 1] = m end end
        if #l > 0 then return l[(my_rank() % #l) + 1], from_favs end
    end
    local count = 0
    for _ in pairs(pool) do count = count + 1 end
    if count > 1 and R.last and pool[R.last] then pool[R.last] = nil end
    local l = {}
    for k in pairs(pool) do l[#l + 1] = BY_KEY[k] end
    table.sort(l, function(a, b) return a.name < b.name end)
    return l[math.random(#l)], from_favs
end
local function go_random(seed)
    local m, why = pick(seed)
    if not m then if why == 'none' then msg('No mounts found yet (key items may still be loading).') end return end
    get_on(m)
end
local function go_named(m, here)
    if P.have()[m.key] then return get_on(m) end
    if here then return msg(('%s doesn\'t have %s.'):format(P.me(), m.name)) end
    msg(('%s doesn\'t have %s: a random mount instead.'):format(P.me(), m.name))
    go_random()
end
local function tell(s) if not DEMO then windower.send_ipc_message('rmp ' .. s) end end
local function new_seed() return (os.time() * 7919 + math.floor((os.clock() * 1000) % 7919)) % 2147483646 + 1 end

---- what can be done for everyone (here = this character only)
local Do = {}
function Do.random(here)
    if here then if is_mounted() then return get_off() end return go_random() end
    if st.mode == 'same' then
        local m = pick()
        if not m then return msg('No mounts found yet (key items may still be loading).') end
        get_on(m); tell('name ' .. m.key)
    else
        local seed = new_seed()
        go_random(seed); tell('mix ' .. seed)
    end
end
function Do.toggle(here)                          -- plain //rm (or //rm random): off if you're on one, else a random one
    if is_mounted() then get_off(); if not here then tell('off') end; return end
    Do.random(here)
end
function Do.ride(m, here) go_named(m, here); if not here then tell('name ' .. m.key) end end
function Do.off(here) get_off(); if not here then tell('off') end end
function Do.fav(action, key, z, here)
    local l = st.favs[z] or {}
    if action == 'add' then
        local has = false
        for _, k in ipairs(l) do if k == key then has = true end end
        if not has then l[#l + 1] = key end
    elseif action == 'remove' then
        for i = #l, 1, -1 do if l[i] == key then table.remove(l, i) end end
    elseif action == 'clear' then l = {} end
    st.favs[z] = #l > 0 and l or nil
    S.later(); W.dirty = true
    if not here then tell(('fav %s %d %s'):format(action, z, key or '-')) end
end
function Do.block(on, key, here)
    for i = #st.blocked, 1, -1 do if st.blocked[i] == key then table.remove(st.blocked, i) end end
    if on then st.blocked[#st.blocked + 1] = key end
    table.sort(st.blocked)
    S.later(); W.dirty = true
    if not here then tell(('block %s %s'):format(on and 'on' or 'off', key)) end
end
function Do.music(key, song, here)
    st.music[key] = song
    S.later(); W.dirty = true
    if MU.out == key then MU.apply(key) end
    if not here then tell(('music %s %s'):format(key, song and tostring(song) or '-')) end
end
function Do.fsong(id, on, here)                    -- a favourite song (for picking quickly)
    st.fsongs[id] = on and true or nil
    S.later(); W.dirty = true
    if not here then tell(('fsong %d %s'):format(id, on and 'on' or 'off')) end
end
function Do.mode(v, here) st.mode = v == 'same' and 'same' or 'mix'; S.later(); W.dirty = true; if not here then tell('set mode ' .. st.mode) end end
function Do.auto(v, here) st.auto = v and true or false; S.later(); W.dirty = true; if not here then tell('set auto ' .. (st.auto and 'on' or 'off')) end end

----------------------------------------------------------------------------- music while a mount is out
-- The game plays its mount music ("Chocobo" music) while you ride. With a song picked for that mount, the game is told
-- (on your screen only: nothing goes to the server) to play that one instead, and put its own back when you get off.
ANIM = {chocobo = {16, 6.19}, raptor = {11, 9.71}, tiger = {16, 8.47}, crab = {16, 9.0}, redcrab = {16, 9.0}, bomb = {16, 9.23}, sheep = {16, 9.6}, morbol = {16, 8.0}, crawler = {16, 5.54}, fenrir = {15, 9.84}, beetle = {9, 9.64}, moogle = {16, 4.68}, magicpot = {16, 2.22}, tulfaire = {11, 9.71}, warmachine = {11, 9.71}, xzomit = {16, 4.8}, hippogryph = {16, 6.86}, spectralchair = {16, 7.74}, spheroid = {16, 4.24}, omega = {16, 5.65}, coeurl = {16, 6.32}, goobbue = {16, 9.0}, raaz = {16, 3.9}, levitus = {16, 7.06}, adamantoise = {16, 9.0}, dhalmel = {16, 6.4}, doll = {16, 9.14}, goldenbomb = {16, 9.23}, buffalo = {16, 6.0}, wivre = {16, 3.87}, redraptor = {11, 9.71}, irongiant = {16, 2.36}, byakko = {16, 8.47}, noblechocobo = {16, 6.19}, ixion = {16, 6.0}, phuabo = {16, 7.74}, craklaw = {16, 3.93}, alicorn = {16, 6.0}, bubblecrab = {16, 9.0}}
MU.server = {}                                   -- the songs the server asked for, by music type (4 = mount)
function MU.apply(key)
    if DEMO then return end
    local song = st.music_on and st.music[key]
    if song then
        MU.on = song
        windower.packets.inject_incoming(0x05F, ('IHH'):pack(0x45F, 4, song))
    elseif MU.on then MU.restore() end
end
-- Set as the mount is called, before you're on it: the server asks for its mount music a moment before the mounted status
-- comes, so waiting for the status let the game's own song be heard first. Not riding after all: put back.
MU.calls = 0
function MU.ready(key)
    if DEMO or is_mounted() then return end
    MU.apply(key)
    if not MU.on then return end
    MU.calls = MU.calls + 1
    local n = MU.calls
    coroutine.schedule(function() if st and n == MU.calls and not MU.out and not is_mounted() then MU.restore() end end, 12)
end
function MU.restore()
    if not MU.on then return end
    MU.on = nil
    if MU.server[4] then windower.packets.inject_incoming(0x05F, ('IHH'):pack(0x45F, 4, MU.server[4])) end
end
local function sane(id) return id and (id == 0 or SONGS[id] ~= nil) end
function MU.learn()                              -- the area's own songs, if missed (loaded after zoning in): from the last zone-in
    if MU.server[0] then return end
    local ok, p = pcall(windower.packets.last_incoming, 0x00A)
    if not ok or type(p) ~= 'string' or #p < 0x60 then return end
    for _, shift in ipairs({0, -4}) do            -- (with its 4-byte header, as the game's packets come; or without)
        local d, n = p:unpack('H', 0x56 + shift + 1), p:unpack('H', 0x58 + shift + 1)
        local mo = p:unpack('H', 0x5E + shift + 1)
        if sane(d) and sane(n) then MU.server[0], MU.server[1], MU.server[4] = d, n, MU.server[4] or (sane(mo) and mo or nil); return end
    end
end
function MU.preview(song)                         -- plays it now (on a mount: as its music; otherwise as this area's music)
    if DEMO then return S.say('Demo: would play ' .. (SONGS[song] or song), C.TEAL) end
    MU.learn()
    local slot = is_mounted() and 4 or 0
    windower.packets.inject_incoming(0x05F, ('IHH'):pack(0x45F, slot, song))
    if slot == 0 then windower.packets.inject_incoming(0x05F, ('IHH'):pack(0x45F, 1, song)) end
    MU.previewing = slot
    S.say('Playing: ' .. (SONGS[song] or ('Song ' .. song)) .. ' (Done or closing the window puts the music back)', C.TEAL)
end
function MU.stop_preview()                        -- the music back as it should be: the area's own, and the mount's (its picked song, or the game's)
    if DEMO then return end
    MU.previewing = nil
    MU.learn()
    local put = function(slot, id) if id then windower.packets.inject_incoming(0x05F, ('IHH'):pack(0x45F, slot, id)) end end
    put(0, MU.server[0]); put(1, MU.server[1])
    put(4, MU.on or MU.server[4])
    if MU.server[0] then
        S.say('Music back to ' .. (is_mounted() and song_label(MU.on or MU.server[4]) or song_label(MU.server[0])) .. '.', C.TEAL)
    else
        S.say('The area\'s music comes back when you next zone (it was missed when the addon loaded).', C.GOLD)
    end
end
----------------------------------------------------------------------------- drawing
-- Why it's drawn this way (Dec 2026): making a Windower *text* can flash the whole screen for a frame (about one in 300 texts,
-- found with SynergyPlus's flash test); pictures never did. Earlier windows built their backgrounds out of texts so they'd sit
-- above other addons' words, which made over a thousand texts on every load. Here the backgrounds and boxes are pictures (plain
-- coloured boxes), made once; texts are only the words (about 140, made a few at a time after loading). Other addons' words don't
-- show through the window: ontop.lua has them take their own words away under it, and words of this window under its own
-- menus are left out while a menu is open.
-- Pictures are drawn in the order they were made, so they're made in layers: window boxes, then the mount pictures, then the
-- menus' boxes. Making them again (no flash) puts the window above another addon's pictures.
local FAR = 6000
local N_BOX, N_PIC_BOX, N_TOP, N_LABEL = 230, 0, 30, 150
local G = {box = {}, top = {}, label = {}, stage = 0}
I.imgs, I.queue, I.n = {}, {}, 0

-- each object remembers what it was last told, and skips a call that would change nothing
local function fast(o, list)
    for _, n in ipairs(list) do
        local orig = o[n]
        if orig then
            local key = '_c_' .. n
            rawset(o, n, function(self, a, b, c)
                if a == nil then return orig(self) end
                local k = c ~= nil and (tostring(a) .. ',' .. tostring(b) .. ',' .. tostring(c)) or (b ~= nil and (tostring(a) .. ',' .. tostring(b)) or a)
                if rawget(self, key) == k then return end
                rawset(self, key, k)
                return orig(self, a, b, c)
            end)
        end
    end
    local show, hide = o.show, o.hide
    rawset(o, 'show', function(self) if rawget(self, '_c_vis') ~= true then rawset(self, '_c_vis', true); show(self) end end)
    rawset(o, 'hide', function(self) if rawget(self, '_c_vis') ~= false then rawset(self, '_c_vis', false); hide(self) end end)
    o:hide()
    return o
end
local function new_box()
    return fast(images.new({color = {alpha = 255, red = 0, green = 0, blue = 0}, pos = {x = -FAR, y = -FAR}, size = {width = 1, height = 1}, draggable = false}),
        {'pos', 'size', 'color', 'alpha'})
end
-- a text is hidden the moment it exists (the library sets a dozen things on it before hiding it)
local make_text, hide_text = windower.text.create, windower.text.set_visibility
windower.text.create = function(name) make_text(name); hide_text(name, false) end
local function new_label()
    return fast(texts.new('', {pos = {x = -FAR, y = -FAR},
        text = {font = st and st.font or 'Segoe UI', size = 10, alpha = 255, red = 240, green = 240, blue = 240, stroke = {width = 1, alpha = 170, red = 0, green = 0, blue = 0}},
        bg = {visible = false, alpha = 0}, flags = {draggable = false, bold = true}, padding = 0}),
        {'text', 'size', 'pos', 'alpha', 'color', 'stroke_alpha'})
end

---- pictures: one image per mount picture, made once (after the window's boxes, so they're drawn over them)
local function new_pic(path)
    local o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false}, pos = {x = -FAR, y = -FAR}, size = {width = 1, height = 1}, draggable = false})
    o:path(path)
    return fast(o, {'pos', 'size', 'alpha'})
end
function I.get(path, slot)
    local key = path .. '#' .. (slot or 1)
    local e = I.imgs[key]
    if not e then e = {o = new_pic(path)}; I.imgs[key], I.n = e, I.n + 1; if G.stage >= 4 then G.retop = true; W.dirty = true end end
    return e
end
-- animated: each mount on screen gets its idle loop (pics/anim/<mount>/<n>.png), one picture per frame, made a few a frame
-- once it's on screen (till then its still picture shows); flipping between them is just show/hide. They're let go when the
-- window closes, so only what was looked at is kept.
-- the frames come in one file (pics/anim.bin) and are unpacked into pics/anim/ the first time, a few a frame. Each game window
-- writes to a file of its own and renames it into place, so six windows unpacking at once can't spoil a picture.
local UNP = {ready = {}}
function UNP.start()
    if UNP.list then return end
    UNP.list, UNP.i = {}, 1
    local f = io.open(PICS .. 'anim.bin', 'rb')
    if not f then UNP.done = true; return end
    local all = f:read('*a'); f:close()
    local head = all:find('\n\n', 1, true)
    if all:sub(1, 6) ~= 'RMPA1\n' or not head then UNP.done = true; return end
    local at = head + 2
    for name, size in all:sub(7, head - 1):gmatch('([^\t\n]+)\t(%d+)') do
        size = tonumber(size)
        UNP.list[#UNP.list + 1] = {name = name, from = at, size = size}
        at = at + size
    end
    UNP.data = all
end
function UNP.step()
    if UNP.done then return end
    UNP.start()
    if UNP.done then return end
    local tag = tostring(windower.ffxi.get_player() and windower.ffxi.get_player().id or math.random(1e6))
    local n = 0
    while UNP.i <= #UNP.list and n < 30 do
        local e = UNP.list[UNP.i]
        local key = e.name:match('^([^/]+)/')
        local path = PICS .. 'anim/' .. e.name
        if not windower.file_exists(path) then
            windower.create_dir(PICS .. 'anim'); windower.create_dir(PICS .. 'anim/' .. key)
            local tmp = path .. '.' .. tag .. '.tmp'
            local f = io.open(tmp, 'wb')
            if f then
                f:write(UNP.data:sub(e.from, e.from + e.size - 1)); f:close()
                if not os.rename(tmp, path) then os.remove(tmp) end
            end
            n = n + 1
        end
        UNP.i = UNP.i + 1
    end
    if UNP.i > #UNP.list then UNP.done, UNP.data = true, nil end
end
local function frames_ready(key)
    if UNP.ready[key] then return true end
    local A = ANIM[key]
    if A and windower.file_exists(PICS .. 'anim/' .. key .. '/' .. A[1] .. '.png') and (UNP.done or windower.file_exists(PICS .. 'anim/' .. key .. '/1.png')) then
        UNP.ready[key] = true
    end
    return UNP.ready[key]
end
I.unpack = UNP.step
I.fr, I.cur, I.want = {}, {}, {}
local function frames_of(key, slot) return I.fr[key .. '#' .. slot] end
local function anim_on() return st and st.anim ~= false end
function I.place(list)
    local seen, on, cur, want = {}, {}, {}, {}
    for _, q in ipairs(list) do
        seen[q.path] = (seen[q.path] or 0) + 1
        local slot = seen[q.path]
        local e = I.get(q.path, slot)
        local key = q.path:match('([%w_]+)%.png$')
        local A = anim_on() and key and ANIM[key] and frames_ready(key) and ANIM[key]
        local f = A and frames_of(key, slot)
        if f and f.done then
            local c = {f = f, n = A[1], fps = A[2], ph = (#key * 7 + slot * 3) % A[1], idx = f.idx}
            for i, o in ipairs(f) do o:alpha(q.a or 255); o:pos(q.x, q.y); o:size(q.w, q.h); on[o] = true end
            if not c.idx then c.idx = 1; f.idx = 1 end
            f[c.idx]:show()
            for i, o in ipairs(f) do if i ~= c.idx then o:hide() end end
            cur[#cur + 1] = c
        else
            on[e] = true
            e.o:alpha(q.a or 255); e.o:pos(q.x, q.y); e.o:size(q.w, q.h); e.o:show()
            if A then want[#want + 1] = {key = key, slot = slot, n = A[1]} end
        end
    end
    for _, e in pairs(I.imgs) do if not on[e] then e.o:hide() end end
    for _, f in pairs(I.fr) do for _, o in ipairs(f) do if not on[o] then o:hide() end end end
    I.cur, I.want = cur, want
end
-- each frame while the window's up: the next picture of each loop, and a few more frames made
function I.tick(now)
    for _, c in ipairs(I.cur) do
        local i = math.floor(now * c.fps + c.ph) % c.n + 1
        if i ~= c.f.idx then
            local old = c.f[c.f.idx]
            c.f[i]:show(); if old then old:hide() end
            c.f.idx = i
        end
    end
    local made = 0
    for _, w in ipairs(I.want) do
        local id = w.key .. '#' .. w.slot
        local f = I.fr[id] or {}
        I.fr[id] = f
        while #f < w.n and made < 12 do
            f[#f + 1] = new_pic(PICS .. 'anim/' .. w.key .. '/' .. (#f + 1) .. '.png')
            made = made + 1
        end
        if #f >= w.n and not f.done then f.done = true; W.dirty = true end
        if made >= 12 then break end
    end
    if made > 0 then G.retop = true; W.dirty = true end
end
function I.hide() for _, e in pairs(I.imgs) do e.o:hide() end for _, f in pairs(I.fr) do for _, o in ipairs(f) do o:hide() end end end
function I.drop_frames() for _, f in pairs(I.fr) do for _, o in ipairs(f) do o:destroy() end end I.fr, I.cur, I.want = {}, {}, {} end
function I.drop() for _, e in pairs(I.imgs) do e.o:destroy() end I.imgs, I.n = {}, 0; I.drop_frames() end
-- frames made after the menus' boxes would be drawn over a menu: the menus' boxes are made again, after them (no flash)
function W.retop()
    if not G.retop then return end
    G.retop = nil
    for _, o in ipairs(G.top) do o:destroy() end
    G.top = {}
    for _ = 1, N_TOP do G.top[#G.top + 1] = new_box() end
end
function I.plan() I.planned = true end

---- making it all, a few a frame, in layers
function W.warm(now)
    if G.stage == 0 then
        for _ = 1, 40 do if #G.box < N_BOX then G.box[#G.box + 1] = new_box() end end
        if #G.box >= N_BOX then G.stage = 1 end
    elseif G.stage == 1 then
        for _ = 1, 6 do                          -- every mount's picture, and a second of each for the Collection's
            local done = true
            for _, m in ipairs(MOUNTS) do
                if not I.imgs[m.pic .. '#1'] then I.get(m.pic, 1); done = false; break end
                if not I.imgs[m.pic .. '#2'] then I.get(m.pic, 2); done = false; break end
            end
            if done then G.stage = 2; break end
        end
    elseif G.stage == 2 then
        for _ = 1, 30 do if #G.top < N_TOP then G.top[#G.top + 1] = new_box() end end
        if #G.top >= N_TOP then G.stage = 3 end
    elseif G.stage == 3 then
        for _ = 1, 6 do if #G.label < N_LABEL then G.label[#G.label + 1] = new_label() end end
        if #G.label >= N_LABEL then G.stage = 4; G.made_at = os.clock(); W.dirty = true end
    end
end
function W.ready() return G.stage >= 4 end
function W.park()                                -- closed: everything hidden, kept for next time
    for _, o in ipairs(G.box) do o:hide() end
    for _, o in ipairs(G.top) do o:hide() end
    for _, o in ipairs(G.label) do o:hide(); rawset(o, 'on', nil) end
    I.hide(); I.drop_frames()
    W.menu, W.tip_on, W.hits, W.geo, W.revealed, W.drag, W.press, W.hover = nil, nil, nil, nil, false, nil, nil, nil
end
function W.destroy()
    for _, l in ipairs({G.box, G.top, G.label}) do for _, o in ipairs(l) do o:destroy() end end
    I.drop()
    G.box, G.top, G.label, G.stage = {}, {}, {}, 0
end
-- another addon's window came up over this one and this one is clicked: its pictures are made again (that never flashes) so
-- they're drawn above the other's; its words stay (they're above every picture anyway)
function W.raise()
    if not W.open or not W.ready() then return end
    if W.geo and ontop.over_since and not ontop.over_since(W.geo, G.made_at or 0) then return end
    for _, l in ipairs({G.box, G.top}) do for _, o in ipairs(l) do o:destroy() end end
    I.drop()
    G.box, G.top = {}, {}
    for _ = 1, N_BOX do G.box[#G.box + 1] = new_box() end
    for _, m in ipairs(MOUNTS) do I.get(m.pic, 1); I.get(m.pic, 2) end
    for _ = 1, N_TOP do G.top[#G.top + 1] = new_box() end
    G.made_at = os.clock()
    W.dirty = true
end
W.open, W.widths, W.scroll = false, {}, {}

function W.remember() if DEMO then return end; st.open = W.open; S.later() end
function W.show()
    if not st then return end
    local was = W.open
    W.open, W.hover = true, nil
    if not was then W.born, W.revealed = os.clock(), false end
    ontop.focus(); if was then W.raise() end
    W.dirty = true
    W.remember()
end
function W.close()
    if not W.open then return end
    W.open = false
    MU.stop_preview()
    ontop.release()
    W.park()
    W.remember()
end
function W.toggle() if W.open then W.close() else W.show() end end
function W.go(tab) if W.mbox then MU.stop_preview() end st.tab, W.menu, W.mbox = tab, nil, nil; W.dirty = true; S.later() end
function W.pick(key) W.sel, W.zscroll = key, 0; W.dirty = true end

----------------------------------------------------------------------------- right-click menus
-- an entry: {text, what it does (true back: the options menu comes back), colour, snd = 'remove'}. cols: entries in columns
function W.ask_menu(title, items, cols) W.menu = {title = title, items = items, cols = cols or 1, x = W.mx or 100, y = W.my or 100}; W.tip_on = nil; W.dirty = true end
local function onoff(b) return b and 'On' or 'Off' end
function W.theme_menu()
    local t = {}
    for _, n in ipairs(theme_names) do t[#t + 1] = {cap(n), function() st.theme = n; S.later(); W.dirty = true end, n == st.theme and C.GOLD or nil, snd = 'click'} end
    W.ask_menu('Colour Theme', t, 3)
end
function W.mode_menu()
    W.ask_menu('Random For Everyone Gives', {
        {'Each Character A Different Mount', function() Do.mode('mix') end, st.mode == 'mix' and C.GOLD or nil, snd = 'click'},
        {'Everyone The Same Mount', function() Do.mode('same') end, st.mode == 'same' and C.GOLD or nil, snd = 'click'},
    })
end
function W.main_menu()
    local back = function() return true end
    W.ask_menu('Options', {
        {'Colour Theme...', W.theme_menu, C.GOLD},
        {'Random For Everyone: ' .. (st.mode == 'mix' and 'Each Different' or 'All The Same') .. '...', W.mode_menu},
        {'Get Back On After Zoning: ' .. onoff(st.auto), function() Do.auto(not st.auto); return back() end, st.auto and C.GREEN or nil, snd = st.auto and 'remove' or 'click'},
        {'Mount Music: ' .. onoff(st.music_on), function() st.music_on = not st.music_on; S.later(); if MU.out then MU.apply(MU.out) end; return back() end, st.music_on and C.GREEN or nil, snd = st.music_on and 'remove' or 'click'},
        {'Moving Pictures: ' .. onoff(st.anim ~= false), function() st.anim = st.anim == false; S.later(); W.dirty = true; return back() end, st.anim ~= false and C.GREEN or nil, snd = st.anim ~= false and 'remove' or 'click'},
        {'Click Sounds: ' .. onoff(st.sounds), function() st.sounds = not st.sounds; S.later(); return back() end, st.sounds and C.GREEN or nil, snd = st.sounds and 'remove' or 'click'},
        {'Stop Song Preview', function() MU.stop_preview() end},
        {'Copy To My Other Characters', S.sync, C.TEAL, snd = 'click'},
        {DEMO and 'Demo: Off' or 'Demo (Made-Up Characters)', function() Cmd.demo() end},
        {'Close The Window', W.close},
    })
end
function W.music_menu(key)                        -- the music box: a page of its own in the window
    W.mbox, W.menu, W.mscroll = key, nil, 0
    W.mgroup, W.mletter = W.mgroup, W.mletter
    W.dirty = true
end
function W.music_list()                          -- the songs shown: by expansion and first letter, A to Z or by number
    local l = {}
    for id in pairs(SONGS) do
        if id ~= 0 and (not W.mgroup or SONG_GROUP[id] == W.mgroup or (W.mgroup == 'Favourites' and st.fsongs[id])) and (not W.mletter or song_letter(id) == W.mletter) then l[#l + 1] = id end
    end
    if st.msort == 'number' then table.sort(l)
    else table.sort(l, function(a, b) return SONGS[a]:lower():gsub('^the ', '') < SONGS[b]:lower():gsub('^the ', '') end) end
    return l
end
function W.song_menu(key, id)                     -- right-click a song
    W.ask_menu(song_label(id), {
        {'Use It For ' .. BY_KEY[key].name, function() Do.music(key, id) end, C.GOLD, snd = 'click'},
        st.fsongs[id] and {'Remove From Favourite Songs', function() Do.fsong(id, false) end, nil, snd = 'remove'}
            or {'Add To Favourite Songs', function() Do.fsong(id, true) end, C.GOLD, snd = 'click'},
        {'Play It Now', function() MU.preview(id) end, C.GREEN},
        {'Stop Song Preview', function() MU.stop_preview() end},
    })
end
function W.zone_menu(key)
    local here = zone_id()
    local t = {}
    local function add(z, prefix)
        local on = is_fav(key, z)
        t[#t + 1] = {prefix .. zone_name(z), function() Do.fav(on and 'remove' or 'add', key, z) end, on and C.GOLD or nil, snd = on and 'remove' or 'click'}
    end
    if here > 0 then add(here, 'This Area: ') end
    for _, z in ipairs(st.zones) do if z ~= here and res.zones[z] and #t < 45 then add(z, '') end end
    W.ask_menu('Favourite Areas For ' .. BY_KEY[key].name .. ' (Gold = Picked)', t, #t > 15 and 3 or 1)
end
function W.mount_menu(key)
    local m = BY_KEY[key]
    local z = zone_id()
    local fav, blk, own = is_fav(key, z), is_blocked(key), P.have()[key]
    W.ask_menu(m.name, {
        {'Ride It', own and function() Do.ride(m, true); W.close() end or function() S.say(P.me() .. ' doesn\'t have ' .. m.name .. '.', C.ORANGE) end, own and C.GOLD or C.DIM},
        {'Everyone Ride It', function() Do.ride(m, false); W.close() end, C.GOLD},
        {(fav and 'Not A Favourite In ' or 'Favourite In ') .. U.cut(zone_name(z), 8, 160), function() Do.fav(fav and 'remove' or 'add', key, z) end, fav and nil or C.GOLD, snd = fav and 'remove' or 'click'},
        {'Favourite Areas...', function() W.zone_menu(key) end},
        {blk and 'Allow In Random Picks' or 'Never Pick At Random', function() Do.block(not blk, key) end, blk and C.GREEN or C.RED, snd = blk and 'click' or 'remove'},
        {'Music While Riding...', function() W.music_menu(key) end, C.TEAL},
    })
end

----------------------------------------------------------------------------- laid out
local FW, FH = 800, 520
local COLS, CARD_W, CARD_H, GAP = 5, 96, 122, 4
local CCOLS, CC_W, CC_H = 8, 92, 104
function W.layout()
    if not W.open or not W.ready() then return end
    W.dirty = false
    local ws = windower.get_windower_settings()
    local w, h = FW, FH
    local k = math.min(st.scale, (ws.ui_y_res - 4) / h, (ws.ui_x_res - 4) / w)
    W.k = k
    local function px(v) return U.round(v * k) end
    local th = themes[st.theme]
    local bcol = th.border or {150, 160, 180}
    local bg = {th.bg[1], th.bg[2], th.bg[3]}
    if st.theme == 'glass' or st.theme == 'crystal' then bg = U.mix(bg, {20, 28, 36}, 0.82) end
    if st.theme == 'classic' then bg = {12, 16, 28} end
    local tile, edge = U.mix(bg, bcol, 0.13), U.mix(bg, bcol, 0.34)
    local bar, hov = U.mix({0, 0, 0}, bcol, 0.26), U.mix(bg, bcol, 0.27)
    local soft = U.mix(bcol, {255, 255, 255}, 0.35)
    local fills, labs, hits, icons = {}, {}, {}, {}
    local function fill(x, y, ww, hh, c, inset) fills[#fills + 1] = {x = x, y = y, w = ww, h = hh, c = c, inset = inset} end
    local function lab(x, y, s, size, col, how) if s and s ~= '' then labs[#labs + 1] = {x = x, y = y, s = s, size = size, col = col or C.WHITE, how = how or 'l'} end end
    local function hit(x, y, ww, hh, name, act, tip) local q = {x = x, y = y, w = ww, h = hh, name = name, act = act, tip = tip}; hits[#hits + 1] = q; return q end
    local function pic(x, y, s, path, a) icons[#icons + 1] = {x = x, y = y, s = s, path = path, a = a} end
    local function button(x, y, ww, hh, name, s, act, on, col, tip)
        local hot = W.hover == name and act
        fill(x, y, ww, hh, on and bcol or edge)
        fill(x, y, ww, hh, (hot or on) and hov or tile, 1)
        lab(x + ww / 2, y + hh / 2, s, 8, act and (col or C.WHITE) or C.DIM, 'c')
        return hit(x, y, ww, hh, name, act, tip)
    end
    local have = P.have()
    W.grid, W.mlist = nil, nil
    local z = zone_id()
    local who_me = P.me()
    local n_have = 0
    for _ in pairs(have) do n_have = n_have + 1 end

    ---- title bar
    lab(w / 2, 15, 'Random Mount', 10, C.GOLD, 'c')
    lab(14, 15, n_have .. ' / ' .. #MOUNTS .. ' Mounts', 8, soft)
    lab(w - 14, 14, 'x', 10, W.hover == 'x' and C.RED or C.WHITE, 'c')
    hit(w - 26, 2, 24, 26, 'x', W.close, 'Close (//rm setup opens it again)')

    ---- tabs, and where you are (not while the music box covers them)
    if not (W.mbox and BY_KEY[W.mbox]) then
        local tabs = {{'mounts', 'My Mounts', 'Your mounts: pick one for its favourite areas, music and more'},
            {'collection', 'Collection', 'Which mounts each of your characters has, and how often each was called'}}
        local tx = 12
        for _, t in ipairs(tabs) do
            local tw = U.width(t[2], 9) + 30
            button(tx, 38, tw, 24, 'tab' .. t[1], t[2], function() W.go(t[1]) end, st.tab == t[1], st.tab == t[1] and C.GOLD or nil, t[3])
            tx = tx + tw + 4
        end
        lab(w - 14, 50, (is_mounted() and 'Riding  -  ' or '') .. U.cut(zone_name(z), 9, 330), 9, soft, 'r')
    end

    local function sorted(list_have)               -- owned first, then the rest, each A to Z
        local a, b = {}, {}
        for _, m in ipairs(MOUNTS) do if list_have[m.key] then a[#a + 1] = m else b[#b + 1] = m end end
        for _, m in ipairs(b) do a[#a + 1] = m end
        return a
    end
    local function scrollbar(x, y, hh, first, shown, total, name)
        if total <= shown then return end
        fill(x, y, 4, hh, U.mix(bg, bcol, 0.2))
        local bh = math.max(16, hh * shown / total)
        local by = y + (hh - bh) * first / math.max(1, total - shown)
        fill(x, by, 4, bh, bcol)
        hit(x - 4, y, 12, hh, name, nil, 'Mouse wheel to scroll')
    end

    if W.mbox and BY_KEY[W.mbox] then
        ---- the music box: which song plays while riding this mount
        local m = BY_KEY[W.mbox]
        local cur = st.music[m.key]
        local BX, BY, BW, BH = 10, 36, w - 20, 420
        fill(BX, BY, BW, BH, bcol); fill(BX, BY, BW, BH, U.mix(bg, {0, 0, 0}, 0.25), 2)
        pic(BX + 12, BY + 8, 44, m.pic, have[m.key] and 255 or 90)
        lab(BX + 66, BY + 20, 'Music While Riding ' .. m.name, 11, C.GOLD)
        lab(BX + 66, BY + 39, 'Now: ' .. song_label(cur), 9, cur ~= nil and C.TEAL or soft)
        local nf = 0; for _ in pairs(st.fsongs) do nf = nf + 1 end
        local fon = W.mgroup == 'Favourites'
        button(BX + BW - 252, BY + 10, 144, 24, 'mgFavourites', 'Favourite Songs (' .. nf .. ')', function() W.mgroup, W.mletter, W.mscroll = (not fon) and 'Favourites' or nil, nil, 0; W.dirty = true end,
            fon, C.GOLD, 'Just your favourite songs (right-click a song to add it). Click again for every song.')
        button(BX + BW - 100, BY + 10, 88, 24, 'mdone', 'Done', function() W.mbox = nil; MU.stop_preview(); W.dirty = true end, false, C.GOLD, 'Back to your mounts')
        local y = BY + 62
        local gx = BX + 12
        local gl = {{nil, 'All'}}
        for _, g in ipairs(GROUPS) do gl[#gl + 1] = {g, g} end
        local natural = 0                         -- the buttons share the row's whole width, so it lines up with the letters below
        for _, g in ipairs(gl) do natural = natural + U.width(g[2], 8) + 16 end
        local extra = math.max(0, (BW - 24 - natural - 4 * (#gl - 1)) / #gl)
        for gi, g in ipairs(gl) do
            local gw = U.round(U.width(g[2], 8) + 16 + extra)
            if gi == #gl then gw = BX + BW - 12 - gx end
            button(gx, y, gw, 22, 'mg' .. (g[1] or '*'), g[2], function() W.mgroup, W.mscroll = g[1], 0; W.dirty = true end, W.mgroup == g[1], W.mgroup == g[1] and C.GOLD or nil,
                g[1] and ('Songs that came with ' .. GROUP_NAME[g[1]]) or 'Every song')
            gx = gx + gw + 4
        end
        y = y + 28
        local lx, LW = BX + 12, 26
        button(lx, y, 34, 20, 'ml*', 'All', function() W.mletter, W.mscroll = nil, 0; W.dirty = true end, W.mletter == nil, W.mletter == nil and C.GOLD or nil, 'Every first letter')
        lx = lx + 38
        local used = {}
        for id in pairs(SONGS) do if id ~= 0 and (not W.mgroup or SONG_GROUP[id] == W.mgroup or (W.mgroup == 'Favourites' and st.fsongs[id])) then used[song_letter(id)] = true end end
        for i = 1, 26 do
            local L = string.char(64 + i)
            button(lx, y, LW, 20, 'ml' .. L, L, used[L] and function() W.mletter, W.mscroll = L, 0; W.dirty = true end or nil, W.mletter == L, W.mletter == L and C.GOLD or nil)
            lx = lx + LW + 2
        end
        y = y + 28
        local list = W.music_list()
        local COLS_M, ROWS_M = 3, 13
        local cw = math.floor((BW - 24 - (COLS_M - 1) * 6) / COLS_M)
        local per = COLS_M * ROWS_M
        local pages = math.max(1, math.ceil(#list / ROWS_M) - ROWS_M * 0)
        local maxs = math.max(0, math.ceil(#list / COLS_M) - ROWS_M)
        W.mscroll = U.clamp(W.mscroll or 0, 0, maxs)
        W.mlist = {x = BX + 12, y = y, w = BW - 24, h = ROWS_M * 19, max = maxs}
        -- read across: row by row (the wheel moves a row)
        for i = W.mscroll * COLS_M + 1, math.min(#list, W.mscroll * COLS_M + per) do
            local id = list[i]
            local j = i - 1 - W.mscroll * COLS_M
            local x0, y0 = BX + 12 + (j % COLS_M) * (cw + 6), y + math.floor(j / COLS_M) * 19
            local on, hot = cur == id, W.hover == 'song' .. id
            if on then fill(x0, y0, cw, 18, U.mix(bg, bcol, 0.45)) elseif hot then fill(x0, y0, cw, 18, hov) end
            local fav = st.fsongs[id]
            local tx = x0 + (fav and 20 or 6)
            if fav then pic(x0 + 4, y0 + 2, 14, PICS .. 'star.png') end
            local name = U.cut(SONGS[id], 8, cw - (tx - x0) - 10 - U.width(' (' .. id .. ')', 8))
            lab(tx, y0 + 9, name .. ' (' .. id .. ')', 8, on and C.GOLD or C.WHITE)
            local q = hit(x0, y0, cw, 18, 'song' .. id, function() Do.music(m.key, id) end)
            if hot then W.hint = SONGS[id] .. ' (' .. id .. ')  -  ' .. song_from(id) .. '.   Click: Use It For ' .. m.name .. '.   Right-Click: Favourite, Play Now.' end
            q.snd = 'click'
            q.menu = function() W.song_menu(m.key, id) end
        end
        if maxs > 0 then scrollbar(BX + BW - 8, y, ROWS_M * 19, W.mscroll, ROWS_M, math.ceil(#list / COLS_M), 'mbar') end
        if #list == 0 then lab(BX + BW / 2, y + 60, 'No songs here: pick another letter or All.', 9, C.DIM, 'c') end
        y = y + ROWS_M * 19 + 6
        lab(BX + 12, y + 11, #list .. (#list == 1 and ' Song' or ' Songs'), 8, soft)
        local bx2 = BX + 92
        local function mb(ww, name, s, act, on, col, tip, snd)
            local q = button(bx2, y, ww, 22, name, s, act, on, col, tip); q.snd = snd; bx2 = bx2 + ww + 5
        end
        mb(152, 'mgame', 'The Game\'s Own Music', function() Do.music(m.key, nil) end, cur == nil, cur == nil and C.GOLD or nil, 'The game\'s own mount music', cur ~= nil and 'remove' or nil)
        mb(102, 'mnone', 'No Music', function() Do.music(m.key, 0) end, cur == 0, cur == 0 and C.GOLD or nil, 'Silence while riding ' .. m.name, cur ~= 0 and 'click' or nil)
        mb(112, 'mplay', 'Play It Now', cur and cur > 0 and function() MU.preview(cur) end or nil, false, C.GREEN, 'Hear the song picked for ' .. m.name)
        mb(112, 'mstop', 'Stop Preview', function() MU.stop_preview() end, false, nil, 'Put the area\'s own music back')
        local srt = st.msort == 'number'
        mb(92, 'msortn', 'A To Z', function() st.msort = 'name'; S.later(); W.dirty = true end, not srt, not srt and C.GOLD or nil, 'Sort the songs by name', srt and 'click' or nil)
        mb(BX + BW - 12 - bx2, 'msort#', 'By Number', function() st.msort = 'number'; S.later(); W.dirty = true end, srt, srt and C.GOLD or nil, 'Sort the songs by their number', not srt and 'click' or nil)
    elseif st.tab ~= 'collection' then
        ---- your mounts, as cards
        local list = sorted(have)
        local rows = math.ceil(#list / COLS)
        local GY, show_rows = 70, 3
        W.scroll.mounts = U.clamp(W.scroll.mounts or 0, 0, math.max(0, rows - show_rows))
        W.grid = {x = 12, y = GY, w = COLS * (CARD_W + GAP), h = show_rows * (CARD_H + GAP), kind = 'mounts', max = math.max(0, rows - show_rows)}
        if not W.sel or not BY_KEY[W.sel] then W.sel = list[1] and list[1].key end
        for i = W.scroll.mounts * COLS + 1, math.min(#list, (W.scroll.mounts + show_rows) * COLS) do
            local m = list[i]
            local j = i - 1 - W.scroll.mounts * COLS
            local cx, cy = 12 + (j % COLS) * (CARD_W + GAP), GY + math.floor(j / COLS) * (CARD_H + GAP)
            local own, fav, blk = have[m.key], is_fav(m.key, z), is_blocked(m.key)
            local sel, hot = W.sel == m.key, W.hover == 'card' .. m.key
            local rim = sel and C.GOLD or fav and U.mix(C.GOLD, bg, 0.35) or blk and U.mix(C.RED, bg, 0.4) or edge
            fill(cx, cy, CARD_W, CARD_H, rim)
            fill(cx, cy, CARD_W, CARD_H, (sel or hot) and hov or tile, sel and 2 or 1)
            pic(cx + 6, cy + 5, 84, m.pic, own and 255 or 70)
            lab(cx + CARD_W / 2, cy + 98, U.cut(m.name, 8, CARD_W - 8), 8, own and (sel and C.GOLD or C.WHITE) or C.DIM, 'c')
            local calls = P.calls(m.key, who_me)
            lab(cx + 6, cy + 112, calls > 0 and ('x' .. calls) or '', 7, soft)
            local tag, tcol = '', soft
            if not own then tag, tcol = 'Not Owned', C.DIM elseif fav then tag, tcol = 'Fav Here', C.GOLD elseif blk then tag, tcol = 'Blocked', C.RED
            elseif st.music[m.key] then tag, tcol = 'Music', C.TEAL end
            lab(cx + CARD_W - 6, cy + 112, tag, 7, tcol, 'r')
            local q = hit(cx, cy, CARD_W, CARD_H, 'card' .. m.key, function() W.pick(m.key) end)
            q.menu = function() W.pick(m.key); W.mount_menu(m.key) end
        end
        scrollbar(12 + COLS * (CARD_W + GAP) + 2, GY, show_rows * (CARD_H + GAP) - GAP, W.scroll.mounts, show_rows, rows, 'gridbar')

        ---- the picked one
        local m = BY_KEY[W.sel or '']
        local DX, DY, DW, DH = 530, 70, FW - 530 - 12, show_rows * (CARD_H + GAP) - GAP
        fill(DX, DY, DW, DH, edge); fill(DX, DY, DW, DH, U.mix(bg, bcol, 0.06), 1)
        if m then
            local own = have[m.key]
            local x, iw = DX + 12, DW - 24
            pic(DX + (DW - 132) / 2, DY + 6, 132, m.pic, own and 255 or 90)
            local y = DY + 146
            lab(DX + DW / 2, y, m.name, 12, C.GOLD, 'c'); y = y + 18
            local mine, all = P.calls(m.key, who_me), P.calls(m.key)
            lab(DX + DW / 2, y, ('Called %d Time%s  -  Everyone %d'):format(mine, mine == 1 and '' or 's', all), 8, soft, 'c'); y = y + 15
            local owners, total = P.owners(m.key)
            lab(DX + DW / 2, y, own and ('Owned By ' .. #owners .. ' Of ' .. total .. ' Characters') or (who_me .. ' Doesn\'t Have It Yet'), 8, own and C.GREEN or C.ORANGE, 'c'); y = y + 14
            local bw = math.floor((iw - 6) / 2)
            button(x, y, bw, 22, 'ride', 'Ride It', own and function() Do.ride(m, true); W.close() end or nil, false, C.GOLD, own and ('Get on ' .. m.name .. ' (this character)') or (who_me .. ' doesn\'t have it'))
            button(x + bw + 6, y, iw - bw - 6, 22, 'rideall', 'Everyone Ride It', function() Do.ride(m, false); W.close() end, false, C.GOLD, 'Every character gets on ' .. m.name .. ' (a random mount for any that don\'t have it)')
            y = y + 26
            local blk = is_blocked(m.key)
            button(x, y, iw, 20, 'block', blk and 'Never Picked At Random' or 'Picked At Random', function() Do.block(not blk, m.key) end, blk, blk and C.RED or C.GREEN,
                blk and 'Click to let random picks use it again' or 'Click so random picks never use it (asking for it by name still works)').snd = blk and 'click' or 'remove'
            y = y + 24
            local song = st.music[m.key]
            local mq = button(x, y, iw, 20, 'music', 'Music: ' .. U.cut(song == 0 and 'None' or song and song_label(song) or 'The Game\'s Own', 8, iw - 60), function() W.music_menu(m.key) end, song ~= nil, C.TEAL,
                'Click: pick the music that plays while you ride ' .. m.name .. '.' .. (song and song > 0 and '  Right-click: hear it now (right-click again to stop).' or ''))
            mq.menu = function()                  -- right-click: hear the mount's song now, or stop it
                if MU.previewing then MU.stop_preview()
                elseif song and song > 0 then MU.preview(song)
                else S.say(m.name .. ' plays the game\'s own mount music' .. (song == 0 and ' (none)' or '') .. ': nothing to hear here.', C.GOLD) end
            end
            y = y + 26
            lab(x, y + 8, 'Favourite Areas', 9, C.GOLD)
            button(x + iw - 84, y, 84, 18, 'addzone', 'Add Area...', function() W.zone_menu(m.key) end, false, C.GOLD, 'Random picks in a favourite area use this mount (or one of that area\'s favourites)')
            y = y + 22
            local zl = fav_zones(m.key)
            local room = math.floor((DY + DH - 6 - y) / 18)
            W.zscroll = U.clamp(W.zscroll or 0, 0, math.max(0, #zl - room))
            W.zmax = math.max(0, #zl - room)
            if #zl == 0 then lab(x, y + 8, 'None yet: Add Area, or right-click a card.', 8, C.DIM) end
            for i = W.zscroll + 1, math.min(#zl, W.zscroll + room) do
                local zz = zl[i]
                local hot = W.hover == 'z' .. zz
                if hot then fill(x - 4, y, iw + 8, 17, hov) end
                lab(x, y + 8, U.cut(zone_name(zz), 8, iw - 30), 8, zz == z and C.GOLD or C.WHITE)
                lab(x + iw - 6, y + 8, 'x', 9, hot and C.RED or C.DIM, 'c')
                local q = hit(x - 4, y, iw + 8, 17, 'z' .. zz, function() Do.fav('remove', m.key, zz) end, 'Click: no longer a favourite in ' .. zone_name(zz))
                q.snd = 'remove'
                y = y + 18
            end
            if #zl > room then hit(DX, y - room * 18, DW, room * 18, 'zones', nil, 'Mouse wheel: more areas') end
        end
    else
        ---- Collection: every character's mounts
        local chars, order = P.all()
        local who = W.who and chars[W.who] and W.who or nil
        local cx = 12
        local chips = {{nil, 'Everyone'}}
        for _, n in ipairs(order) do
            local c = 0
            for _ in pairs(chars[n].have) do c = c + 1 end
            chips[#chips + 1] = {n, n .. '  ' .. c .. '/' .. #MOUNTS}
        end
        for _, c in ipairs(chips) do
            local cw = U.width(c[2], 8) + 22
            if cx + cw > w - 12 then break end
            button(cx, 70, cw, 22, 'chip' .. (c[1] or '*'), c[2], function() W.who = c[1]; W.dirty = true end, who == c[1], who == c[1] and C.GOLD or nil,
                c[1] and ('Show what ' .. c[1] .. ' has and is missing') or 'Show how many of your characters have each mount')
            cx = cx + cw + 4
        end
        local list = MOUNTS
        local rows = math.ceil(#list / CCOLS)
        local GY, show_rows = 100, 3
        W.scroll.coll = U.clamp(W.scroll.coll or 0, 0, math.max(0, rows - show_rows))
        W.grid = {x = 12, y = GY, w = CCOLS * (CC_W + GAP), h = show_rows * (CC_H + GAP), kind = 'coll', max = math.max(0, rows - show_rows)}
        local missing = {}
        for _, m in ipairs(list) do if who and not chars[who].have[m.key] then missing[#missing + 1] = m.name end end
        for i = W.scroll.coll * CCOLS + 1, math.min(#list, (W.scroll.coll + show_rows) * CCOLS) do
            local m = list[i]
            local j = i - 1 - W.scroll.coll * CCOLS
            local x0, y0 = 12 + (j % CCOLS) * (CC_W + GAP), GY + math.floor(j / CCOLS) * (CC_H + GAP)
            local owners, total = P.owners(m.key)
            local got = who and chars[who].have[m.key] or (not who and #owners > 0)
            local full = not who and #owners == total
            local hot = W.hover == 'cc' .. m.key
            fill(x0, y0, CC_W, CC_H, who and (got and U.mix(C.GREEN, bg, 0.45) or U.mix(C.RED, bg, 0.45)) or (full and U.mix(C.GOLD, bg, 0.4) or edge))
            fill(x0, y0, CC_W, CC_H, hot and hov or tile, 1)
            pic(x0 + 14, y0 + 4, 64, m.pic, got and 255 or 60)
            lab(x0 + CC_W / 2, y0 + 78, U.cut(m.name, 8, CC_W - 6), 8, got and C.WHITE or C.DIM, 'c')
            local line, lc
            if who then
                local n = P.calls(m.key, who)
                line, lc = got and ('Owned' .. (n > 0 and ('  x' .. n) or '')) or 'Missing', got and C.GREEN or C.RED
            else
                line, lc = #owners .. ' / ' .. total .. ' Have', full and C.GOLD or #owners == 0 and C.DIM or soft
            end
            lab(x0 + CC_W / 2, y0 + 93, line, 7, lc, 'c')
            local miss = {}
            for _, n in ipairs(order) do if not chars[n].have[m.key] then miss[#miss + 1] = n end end
            local tip = m.name .. ': ' .. (#owners > 0 and ('Owned By ' .. table.concat(owners, ', ')) or 'Nobody Has It Yet') ..
                (#miss > 0 and #owners > 0 and ('.  Missing: ' .. table.concat(miss, ', ')) or '') .. '.  Called ' .. P.calls(m.key) .. ' Times In All.  Click: Open It In My Mounts.'
            local q = hit(x0, y0, CC_W, CC_H, 'cc' .. m.key, function() W.pick(m.key); W.go('mounts') end, tip)
            q.menu = function() W.pick(m.key); W.mount_menu(m.key) end
        end
        scrollbar(12 + CCOLS * (CC_W + GAP) + 2, GY, show_rows * (CC_H + GAP) - GAP, W.scroll.coll, show_rows, rows, 'gridbar')
        local summary
        if who then
            summary = #missing == 0 and (who .. ' Has Every Mount!') or (who .. ' Is Missing ' .. #missing .. ':  ' .. table.concat(missing, ', '))
        else
            local best, bn = nil, 0
            for _, m in ipairs(MOUNTS) do local n = P.calls(m.key); if n > bn then best, bn = m, n end end
            summary = best and ('Most Called: ' .. best.name .. ' (' .. bn .. ' Times, Everyone)') or 'Calls are counted from now on, for each character.'
        end
        lab(14, GY + show_rows * (CC_H + GAP) + 6, U.cut(summary, 8, w - 28), 8, who and #missing > 0 and C.ORANGE or C.GOLD)
    end

    ---- the bottom line
    local note = S.note and os.clock() < S.note.till
    local hint = W.mbox and W.hover and tostring(W.hover):match('^song') and W.hint
    lab(14, FH - 52, U.cut(hint or note and S.note.text or (DEMO and 'Demo: made-up characters. Nothing is sent to the game.' or 'Drag: Move.  Ctrl + Wheel: Size.  Right-Click A Mount Or The Window: More.'), 9, w - 28),
        9, hint and C.WHITE or note and S.note.col or C.DIM)
    local by, bx = FH - 36, 12
    local function bb(ww, name, s, act, col, tip) button(bx, by, ww, 26, name, s, act, false, col, tip); bx = bx + ww + 6 end
    bb(160, 'ball', 'Random: Everyone', function() Do.random(false) end, C.GOLD, st.mode == 'mix' and 'Every character gets on a random mount, each a different one' or 'Every character gets on the same random mount')
    bb(136, 'bme', 'Random: Just Me', function() Do.random(true) end, C.GOLD, 'Only this character (gets off if already riding)')
    bb(146, 'boff', 'Get Off: Everyone', function() Do.off(false) end, nil, 'Every character gets off')
    bb(176, 'bmode', st.mode == 'mix' and 'Everyone: Different' or 'Everyone: The Same', W.mode_menu, C.TEAL, 'What Random: Everyone gives')
    bb(w - 12 - bx, 'bopt', 'Options...', W.main_menu, nil, 'Theme, getting back on after zoning, music, sounds, copying to your other characters')

    ---- on top: a menu, or help for what the mouse is on
    local overlay
    local function over(x, y, ww, hh) fill(x, y, ww, hh, bcol); fill(x, y, ww, hh, U.mix({0, 0, 0}, bg, 0.6), 1) end
    local first_over, first_lab = #fills + 1, #labs + 1
    if W.menu then
        local m = W.menu
        local cols = m.cols or 1
        local per = math.ceil(#m.items / cols)
        local cw = 0
        for _, q in ipairs(m.items) do cw = math.max(cw, U.width(q[1], 9) + 26) end
        local ww = math.max(U.width(m.title, 9) + 24, cw * cols + 6)
        local hh = 30 + per * 21
        local x, y = U.clamp(m.x, 4, math.max(4, w - ww - 4)), U.clamp(m.y, 34, math.max(34, h - hh - 4))
        over(x, y, ww, hh)
        overlay = {x = x, y = y, w = ww, h = hh}
        hit(x, y, ww, hh, 'menu')
        lab(x + 12, y + 14, m.title, 9, C.GOLD)
        for i, q in ipairs(m.items) do
            local col_, row = math.floor((i - 1) / per), (i - 1) % per
            local ix, iy, key = x + 3 + col_ * cw, y + 25 + row * 21, 'mi' .. i
            if W.hover == key then fill(ix, iy, cw, 20, hov) end
            lab(ix + 9, iy + 10, q[1], 9, q[3] or C.WHITE)
            local qh = hit(ix, iy, cw, 20, key, function()
                W.menu = nil
                local stay = q[2]()
                if stay == true then local mx, my = W.mx, W.my; W.mx, W.my = m.x, m.y; W.main_menu(); W.mx, W.my = mx, my end
                W.dirty = true
            end)
            qh.snd = q.snd                        -- (a sound only for an entry that changes a setting)
        end
    elseif W.tip_on and W.hover then
        local tip
        for _, q in ipairs(hits) do if q.name == W.hover then tip = q.tip end end
        if tip then
            local lines = U.wrap(tip, 8, 250, 8)
            local ww = 0
            for _, l in ipairs(lines) do ww = math.max(ww, U.width(l, 8)) end
            ww = ww + 26
            local hh = #lines * 8 * 1.78 + 16
            local x, y = U.clamp((W.mx or 0) + 14, 4, math.max(4, w - ww - 4)), (W.my or 0) + 22
            if y + hh > h - 4 then y = math.max(4, (W.my or 0) - hh - 8) end
            over(x, y, ww, hh)
            overlay = {x = x, y = y, w = ww, h = hh}
            lab(x + 12, y + 8, table.concat(lines, '\n'), 8, C.WHITE, 't')
        end
    end
    for i = first_over, #fills do fills[i].top = true end
    ---- where it sits, and drawing it
    local bw = th.border and math.max(1, px(th.border[5])) or 1
    if st.x == -1 and st.y == -1 then st.x, st.y = math.floor((ws.ui_x_res - w * k) / 2), math.max(0, math.floor((ws.ui_y_res - h * k) / 2)) end
    local X0 = U.round(U.clamp(st.x, 0, math.max(0, ws.ui_x_res - w * k)))
    local Y0 = U.round(U.clamp(st.y, 0, math.max(0, ws.ui_y_res - h * k)))
    W.geo = {x = X0, y = Y0, w = px(w), h = px(h)}
    local function rect(r) local x, y = X0 + px(r.x), Y0 + px(r.y); return {x = x, y = y, w = math.max(1, X0 + px(r.x + r.w) - x), h = math.max(1, Y0 + px(r.y + r.h) - y)} end
    -- shown once its words have been drawn by Windower (a new text takes a few frames): till then nothing shows
    W.frame = W.frame or 0
    local show = W.revealed
    local boxes = {{x = X0, y = Y0, w = W.geo.w, h = W.geo.h, c = bcol}, {x = X0 + bw, y = Y0 + bw, w = W.geo.w - bw * 2, h = W.geo.h - bw * 2, c = bg},
        {x = X0 + bw, y = Y0 + bw, w = W.geo.w - bw * 2, h = px(31) - bw, c = bar}}
    local tops = {}
    for fi, f in ipairs(fills) do
        local r = rect(f)
        if f.inset then local b2 = math.max(1, px(f.inset)); r = {x = r.x + b2, y = r.y + b2, w = r.w - b2 * 2, h = r.h - b2 * 2} end
        r.c = f.c
        if fi >= first_over then tops[#tops + 1] = r else boxes[#boxes + 1] = r end
    end
    local alpha = (th.bg[4] or 200) >= 180 and 255 or 235     -- (see-through themes stay a little see-through)
    local function put(list, pool)
        for i, o in ipairs(pool) do
            local r = list[i]
            if r and show and r.w > 0 and r.h > 0 then o:color(r.c[1], r.c[2], r.c[3]); o:alpha(alpha); o:pos(r.x, r.y); o:size(r.w, r.h); o:show() else o:hide() end
        end
    end
    W.retop()
    put(boxes, G.box); put(tops, G.top)
    local shown = {}
    for _, c in ipairs(icons) do
        local x, y = X0 + px(c.x), Y0 + px(c.y)
        shown[#shown + 1] = {x = x, y = y, w = math.max(1, X0 + px(c.x + c.s) - x), h = math.max(1, Y0 + px(c.y + c.s) - y), path = c.path, a = c.a}
    end
    I.place(show and shown or {})
    ---- the words: a menu's own are drawn; the window's under a menu or help box are left out (a box can't cover words)
    local cover = overlay and rect(overlay)
    local used = 0
    W.young = nil
    local lift = {}
    if LIFT and show then for i = 1, #tops do lift[i] = G.top[i] end end      -- (graphics card: the menu is lifted over the page)
    for i, l in ipairs(labs) do
        local fs = math.max(6, U.round(l.size * k))
        local key = fs .. '|' .. l.s
        local m = W.widths[key]
        local lw = m and m[1] or U.width(l.s:match('^[^\n]*'), fs)
        local lh = m and m[2] or fs * 1.7
        local x, y = X0 + l.x * k, Y0 + l.y * k
        local ax = U.round(l.how == 'c' and x - lw / 2 or l.how == 'r' and x - lw or x)
        local ay = U.round(l.how == 't' and y or y - lh / 2)
        local text = l.s
        local hidden = not LIFT and cover and i < first_lab and ax < cover.x + cover.w and ax + lw > cover.x and ay < cover.y + cover.h and ay + lh > cover.y
        if hidden and (l.how == 'l' or l.how == 't') and not text:find('\n') and cover.x - ax >= fs * 3 then
            text = U.cut(text, fs, cover.x - ax - 6)       -- partly under the menu: the part left of it stays
            if text ~= l.s and U.width(text, fs) <= cover.x - ax - 4 then hidden = false; key = fs .. '|' .. text else text = l.s end
        end
        if not hidden then
            used = used + 1
            local o = G.label[used]
            if not o then o = new_label(); G.label[used] = o end
            if i >= first_lab then lift[#lift + 1] = o end
            if rawget(o, 'txt') ~= key then rawset(o, 'txt', key); rawset(o, 'tf', W.frame) end
            o:size(fs); o:text(text); o:color(l.col[1], l.col[2], l.col[3]); o:pos(ax, ay)
            if not rawget(o, 'on') then rawset(o, 'on', true); rawset(o, 'born', W.frame) end
            local young = W.frame < (rawget(o, 'born') or 0) + 10            -- (new words took about 9 frames to be drawn in game)
            if young then W.young = true end
            if young or not show then o:alpha(1); o:stroke_alpha(1) else o:alpha(255); o:stroke_alpha(170) end
            o:show()
            if not m and l.how ~= 'l' and l.how ~= 't' then W.measure = W.measure or {}; W.measure[#W.measure + 1] = {o = o, key = key} end
        end
    end
    for i = used + 1, #G.label do local o = G.label[i]; o:hide(); rawset(o, 'on', nil) end
    if LIFT then LIFT(lift, 'window') end
    W.last = {fills = fills, labs = labs, icons = icons, hits = hits, w = w, h = h, labels = used, boxes = #boxes, tops = #tops}
    for _, q in ipairs(hits) do local r = rect(q); q.x, q.y, q.w, q.h = r.x, r.y, r.w, r.h end
    if W.grid then local r = rect(W.grid); W.grid.sx, W.grid.sy, W.grid.sw, W.grid.sh = r.x, r.y, r.w, r.h end
    if W.mlist then local r = rect(W.mlist); W.mlist.sx, W.mlist.sy, W.mlist.sw, W.mlist.sh = r.x, r.y, r.w, r.h end
    W.hits = hits
end

-- each frame: words that came on are drawn by now (they turn solid), centred words are measured, the window shows once ready
function W.align(now)
    W.frame = (W.frame or 0) + 1
    if not W.revealed and W.ready() and W.last and not W.young and now - (W.born or now) > 0.05 then W.revealed, W.dirty = true, true end
    if W.young then W.dirty = true end
    if W.measure and #W.measure > 0 then
        local left = {}
        for _, p in ipairs(W.measure) do          -- (a label just given new words still reports the old ones' size for a few frames)
            if rawget(p.o, 'txt') == p.key then
                if W.frame - (rawget(p.o, 'tf') or 0) < 4 then left[#left + 1] = p
                else
                    local ww, hh = p.o:extents()
                    if ww and ww > 0 then
                        local fs, s = p.key:match('^(%d+)|(.*)$')
                        local guess = U.width((s or ''):match('^[^\n]*'), tonumber(fs) or 10)
                        if math.abs(ww - guess) > guess * 0.35 + 8 then ww = guess end
                        W.widths[p.key] = {ww, hh}; W.dirty = true
                    else left[#left + 1] = p end
                end
            end
        end
        W.measure = #left > 0 and left or nil
        W.known = (W.known or 0) + 1
        if W.known > 600 then W.widths, W.known = {}, 0 end
    end
end
function W.hit(x, y)
    for i = #(W.hits or {}), 1, -1 do if U.inside(W.hits[i], x, y) then return W.hits[i] end end
    return nil
end

----------------------------------------------------------------------------- mouse and keyboard
local K = {}
windower.register_event('mouse', ontop.wrap(function(t, x, y, delta, blocked)
    if not st or not W.open or not W.geo then return end
    if t == 3 then t = 1 end
    if W.drag then
        if t == 0 then
            if not W.drag.on and (math.abs(x - W.drag.x0) > 3 or math.abs(y - W.drag.y0) > 3) then W.drag.on = true; W.menu, W.tip_on = nil, nil end
            if W.drag.on then                    -- the whole window follows the mouse (moving pictures and words is cheap)
                local ws = windower.get_windower_settings()
                st.x = U.round(U.clamp(x - W.drag.dx, 0, math.max(0, ws.ui_x_res - W.geo.w)))
                st.y = U.round(U.clamp(y - W.drag.dy, 0, math.max(0, ws.ui_y_res - W.geo.h)))
                W.layout()
            end
        elseif t == 2 then
            local moved = W.drag.on
            W.drag = nil
            if moved then S.save() end
        end
        return true
    end
    if blocked then return end
    if t == 2 and W.press then
        local was = W.press
        W.press = nil
        local h = W.hit(x, y)
        if h and h.name == was and h.act then
            if h.snd then U.sound(h.snd) end
            h.act()
        end
        return true
    end
    if not U.inside(W.geo, x, y) then
        if t == 0 and W.hover then W.hover, W.tip_on = nil, nil; W.dirty = true end
        if t == 1 and W.menu then W.menu = nil; W.dirty = true end
        return
    end
    W.mx, W.my = (x - W.geo.x) / (W.k or 1), (y - W.geo.y) / (W.k or 1)
    if t == 0 then
        local h = W.hit(x, y)
        local name = h and h.name or 'window'
        if name ~= W.hover then W.hover, W.hover_at, W.tip_on = name, os.clock(), nil; W.dirty = true end
        return
    elseif t == 1 then
        local h = W.hit(x, y)
        W.tip_on, W.hover_at = nil, os.clock() + 1
        if W.menu and not (h and (h.name == 'menu' or h.name:find('^mi%d'))) then W.menu = nil; W.dirty = true; W.press = 'nothing'; return true end
        if h and h.act then W.press = h.name
        elseif h and h.name == 'menu' then return true
        else W.drag = {dx = x - W.geo.x, dy = y - W.geo.y, x0 = x, y0 = y} end      -- anywhere else: move it
    elseif t == 4 then                           -- right-click: options for what's under the mouse
        local h = W.hit(x, y)
        if h and h.menu then h.menu() else W.main_menu() end
    elseif t == 10 and K.ctrl then              -- Ctrl + wheel: bigger or smaller, around its middle
        local nsc = U.clamp(U.round((st.scale + (delta > 0 and 0.05 or -0.05)) * 100) / 100, 0.6, 2)
        if nsc ~= st.scale then
            W.menu, W.tip_on = nil, nil
            st.x, st.y = U.round(W.geo.x + W.geo.w / 2 - 800 / 2 * nsc), W.geo.y
            st.scale = nsc
            S.later(); W.dirty = true
        end
    elseif t == 10 then
        W.menu, W.tip_on, W.hover_at = nil, nil, os.clock()
        local h = W.hit(x, y)
        if W.mbox and W.mlist and W.mlist.sx and x >= W.mlist.sx and x < W.mlist.sx + W.mlist.sw + 14 and y >= W.mlist.sy and y < W.mlist.sy + W.mlist.sh then
            W.mscroll = U.clamp((W.mscroll or 0) + (delta > 0 and -1 or 1), 0, W.mlist.max or 0)
        elseif h and h.name == 'zones' or (h and h.name:find('^z%d')) then W.zscroll = U.clamp((W.zscroll or 0) + (delta > 0 and -1 or 1), 0, W.zmax or 0)
        elseif W.grid and W.grid.sx and x >= W.grid.sx and x < W.grid.sx + W.grid.sw + 14 and y >= W.grid.sy and y < W.grid.sy + W.grid.sh then
            local key = W.grid.kind
            W.scroll[key] = U.clamp((W.scroll[key] or 0) + (delta > 0 and -1 or 1), 0, W.grid.max or 0)
        end
        W.dirty = true
    end
    return true
end, {
    windows = function()
        if st and W.open and W.geo and W.revealed then return {W.geo} end
        return nil
    end,
    busy = function() return W.drag or W.press end,
    raise = function() W.raise() end,
}))
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then K.ctrl = down; return end
    if not st or not W.open then return end
    if dik == 1 and W.menu then if down then W.menu = nil; W.dirty = true end; return true end
    if dik == 1 and W.mbox then if down then W.mbox = nil; MU.stop_preview(); W.dirty = true end; return true end
    if dik == 1 and W.hover then if down then W.close() end; return true end      -- Esc, with the mouse on it
end)

----------------------------------------------------------------------------- every frame
local last = {look = 0, drawn = 0, owned = 0}
windower.register_event('prerender', function()
    if not st then return end
    local now = os.clock()
    if S.due and now >= S.due then S.due = nil; S.save() end
    if now - last.owned > 20 then last.owned = now; P.note_owned() end
    if not W.ready() and not W.zoning and now - (last.loaded or now) > 3 then W.warm(now) end
    if W.ready() and not W.zoning then I.unpack() end
    if not W.open or W.zoning or not W.ready() then return end
    if now - last.look >= 1 then                 -- things that change by themselves: a note running out, getting on or off
        last.look = now
        local say = (S.note and now < S.note.till and 'n' or '') .. (is_mounted() and 'm' or '') .. zone_id()
        if say ~= last.say then last.say = say; W.dirty = true end
    end
    W.align(now)
    if W.revealed then I.tick(now) end
    if W.hover and not W.menu and not W.tip_on and W.hover_at and now - W.hover_at > 0.55 then W.tip_on, W.dirty = true, true end
    if W.dirty and not W.drag and now - last.drawn >= 0.02 then last.drawn = now; W.layout() end
end)

----------------------------------------------------------------------------- start / stop
local function note_zone(z)
    if not st or not z or z == 0 then return end
    for i = #st.zones, 1, -1 do if st.zones[i] == z then table.remove(st.zones, i) end end
    table.insert(st.zones, 1, z)
    while #st.zones > 60 do table.remove(st.zones) end
    S.later()
end
local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    S.load()
    S.adopt()
    last.loaded = os.clock()
    P.forget()
    note_zone(zone_id())
    coroutine.schedule(function() if st then P.note_owned() end end, 5)
    if st.open then W.show() end
end
local function stop()
    if DEMO then Cmd.demo() end
    MU.restore()
    if st then S.save() end
    W.open = false
    W.park()
    st, me = nil, nil
end
windower.register_event('load', function()
    local p = windower.ffxi.get_player()
    math.randomseed(os.time() + (p and p.id or 0)); math.random(); math.random()
    if windower.ffxi.get_info().logged_in then start() end
end)
windower.register_event('login', function(name) I.planned = nil; coroutine.schedule(function() start(name) end, 2) end)
windower.register_event('logout', stop)
windower.register_event('unload', function() MU.stop_preview(); stop(); W.destroy(); I.drop() end)

----------------------------------------------------------------------------- the game: getting on, getting off, zoning, music
-- A mount asked for (by //rm, the window, or the game's own menu) is counted when the game says you're riding.
windower.register_event('outgoing chunk', function(id, data)
    if id ~= 0x01A or not st or #data < 14 then return end
    local cat, param = data:unpack('H', 11), data:unpack('H', 13)
    if cat == 0x1A and BY_ID[param] then R.want = {key = BY_ID[param].key, t = os.clock()}; MU.ready(BY_ID[param].key) end
end)
windower.register_event('gain buff', function(buff)
    if buff ~= MOUNTED_BUFF or not st then return end
    local w = R.want
    R.want = nil
    if w and os.clock() - w.t < 12 then
        st.calls[w.key] = (tonumber(st.calls[w.key]) or 0) + 1
        MU.out = w.key
        MU.apply(w.key)
        S.later(); P.forget(); W.dirty = true
    end
end)
windower.register_event('lose buff', function(buff)
    if buff ~= MOUNTED_BUFF or not st then return end
    MU.out = nil
    MU.restore()
    W.dirty = true
end)
local mounted_at_zone = false
windower.register_event('incoming chunk', function(id, original, modified, injected)
    if injected or not st then return end
    if id == 0x05F then                          -- the server changes the music: kept, and the mount's song stays on while riding
        local slot, song = original:unpack('HH', 5)
        MU.server[slot] = song
        if slot == 4 and MU.on and MU.on ~= song then return original:sub(1, 6) .. ('H'):pack(MU.on) .. original:sub(9) end
    elseif id == 0x00A then                      -- a new area: its music
        for slot, off in pairs({[0] = 0x56, [1] = 0x58, [4] = 0x5E}) do MU.server[slot] = original:unpack('H', off + 1) end
        MU.on, MU.out, MU.previewing = nil, nil, nil
    elseif id == 0x00B then                      -- leaving the area: were we riding? (for getting back on)
        mounted_at_zone = is_mounted()
        W.zoning = true
        if W.open then W.park() end
    elseif id == 0x055 then                      -- key items: maybe a new mount
        coroutine.schedule(function() if st then P.note_owned() end end, 2)
    end
end)
windower.register_event('zone change', function(new_zone)
    if R.pending then coroutine.close(R.pending); R.pending = nil end
    note_zone(new_zone)
    coroutine.schedule(function()
        if not st then return end
        W.zoning = false
        W.born, W.revealed, W.dirty = os.clock(), false, true
    end, 3)
    local was = mounted_at_zone
    mounted_at_zone = false
    if not was or not st or not st.auto then return end
    local seed = new_zone * 104729 + math.floor(os.time() / 60)      -- the same in every window: still each a different mount
    R.pending = coroutine.schedule(function()
        R.pending = nil
        local p = windower.ffxi.get_player()
        if p and p.status == 0 and not is_mounted() then go_random(st.mode == 'mix' and seed or nil) end
    end, AUTO_DELAY)
end)

----------------------------------------------------------------------------- what the other windows asked for
windower.register_event('ipc message', function(s)
    local body = s:match('^rmp (.+)$')
    if not body or not st or DEMO then return end
    local cmd, a, b, c = body:match('^(%S+)%s*(%S*)%s*(%S*)%s*(%S*)$')
    if cmd == 'off' then get_off()
    elseif cmd == 'mix' then go_random(tonumber(a))
    elseif cmd == 'name' then local m = BY_KEY[a]; if m then go_named(m, false) end
    elseif cmd == 'set' and a == 'mode' then Do.mode(b, true)
    elseif cmd == 'set' and a == 'auto' then Do.auto(b == 'on', true)
    elseif cmd == 'fav' then local zz = tonumber(b); if zz and (BY_KEY[c] or a == 'clear') then Do.fav(a, BY_KEY[c] and c or nil, zz, true) end
    elseif cmd == 'block' then if BY_KEY[b] then Do.block(a == 'on', b, true) end
    elseif cmd == 'music' then if BY_KEY[a] then Do.music(a, tonumber(b), true) end
    elseif cmd == 'fsong' then if tonumber(a) then Do.fsong(tonumber(a), b == 'on', true) end
    elseif cmd == 'sync' then local who = S.adopt(); if who then msg('Took on ' .. who .. '\'s RandomMountPlus settings.') end
    end
    P.forget()
end)

----------------------------------------------------------------------------- commands
function Cmd.demo()                              -- made-up characters: nothing is sent to the game
    if DEMO then
        DEMO = nil
        msg('Demo off.')
    else
        local function set(skip)
            local h = {}
            for i, m in ipairs(MOUNTS) do if i % skip ~= 0 then h[m.key] = true end end
            return h
        end
        local function calls(seed)
            local t = {}
            for i, m in ipairs(MOUNTS) do t[m.key] = (i * seed) % 23 end
            return t
        end
        DEMO = {me = 'Kupomo', mounted = false, order = {'Kupomo', 'Elvette', 'Galkarr', 'Mithrea', 'Tarubert', 'Mogrik'}, chars = {
            Kupomo = {have = set(999), calls = calls(7)}, Elvette = {have = set(5), calls = calls(3)}, Galkarr = {have = set(3), calls = calls(5)},
            Mithrea = {have = set(9), calls = calls(11)}, Tarubert = {have = set(2), calls = calls(2)}, Mogrik = {have = set(7), calls = calls(13)}}}
        W.show()
        msg('Demo on: made-up characters, nothing is sent to the game. //rm demo again to stop.')
    end
    P.forget(); W.dirty = true
end
local HELP = {
    '//rm                 everyone on a random mount, each a different one (riding: everyone gets off)',
    '//rm setup           open or close the window',
    '//rm <mount>         everyone on that mount (moog, mog, pot, chair, goob... part of the name works)',
    '... here             only this character: //rm here, //rm raptor here, //rm off here',
    '//rm off             everyone gets off          //rm same    everyone on one random mount',
    '//rm fav <mount>     favourite in this area    //rm fav remove <mount>    //rm fav clear    //rm favs',
    '//rm block <mount>   never picked at random    //rm unblock <mount>    //rm blocked',
    '//rm music <mount> <song number>|off    //rm list    //rm auto    //rm mode mix|same',
    '//rm theme <name>|next|prev    //rm size <60-200>    //rm center    //rm sync    //rm demo',
}
windower.register_event('addon command', function(...)
    if require('updatecheck').command(...) then return end
    if require('retire').command(...) then return end
    if not st then return msg('Log in first.') end
    local args = {...}
    local here = false
    for i = #args, 1, -1 do if args[i]:lower() == 'here' then table.remove(args, i); here = true end end
    local cmd = (args[1] or ''):lower()
    local rest = table.concat(args, ' ', 2)
    if cmd == '' then Do.toggle(here)
    elseif cmd == 'random' or cmd == 'r' or cmd == 'go' then Do.toggle(here)
    elseif cmd == 'setup' or cmd == 'window' or cmd == 'show' or cmd == 'w' then W.toggle()
    elseif cmd == 'songs' then
        local m = find_mount(rest)
        if not m then return msg('//rm songs <mount>') end
        if not st then return end
        W.show(); st.tab = 'mounts'; W.pick(m.key); W.music_menu(m.key)
    elseif cmd == 'off' or cmd == 'dismount' then Do.off(here)
    elseif cmd == 'same' then
        local m = pick()
        if not m then return msg('No mounts found yet (key items may still be loading).') end
        Do.ride(m, here)
    elseif cmd == 'mix' then Do.random(here)
    elseif cmd == 'help' or cmd == '?' then for _, l in ipairs(HELP) do msg(l) end
    elseif cmd == 'list' or cmd == 'mounts' then
        local have, o = P.have(), {}
        for _, m in ipairs(MOUNTS) do if have[m.key] then o[#o + 1] = m.name .. (is_fav(m.key) and ' (Fav)' or is_blocked(m.key) and ' (Blocked)' or '') end end
        msg(('%s has %d of %d mounts: %s'):format(P.me(), #o, #MOUNTS, #o > 0 and table.concat(o, ', ') or 'none found yet'))
    elseif cmd == 'mode' then
        local v = (args[2] or ''):lower()
        if v ~= 'mix' and v ~= 'same' then return msg('Mode: ' .. st.mode .. '  (mix = each character a different mount, same = all one mount)') end
        Do.mode(v, here); msg('Random for everyone: ' .. (v == 'mix' and 'each a different mount.' or 'all the same mount.'))
    elseif cmd == 'auto' then
        local v = (args[2] or ''):lower()
        Do.auto((v == 'on') or (v ~= 'off' and not st.auto), here)
        msg('Getting back on after zoning: ' .. (st.auto and 'On' or 'Off'))
    elseif cmd == 'fav' or cmd == 'favorite' or cmd == 'favourite' then
        local z = zone_id()
        local sub = (args[2] or ''):lower()
        local action, what = 'add', rest
        if sub == 'remove' or sub == 'rem' or sub == 'del' then action, what = 'remove', table.concat(args, ' ', 3)
        elseif sub == 'clear' or sub == 'none' then action, what = 'clear', '' end
        local function now_msg()
            local o = {}
            for _, kk in ipairs(st.favs[z] or {}) do o[#o + 1] = BY_KEY[kk] and BY_KEY[kk].name or kk end
            msg(('Favourites in %s: %s'):format(zone_name(z), #o > 0 and table.concat(o, ', ') or 'none'))
        end
        if action ~= 'clear' and what == '' then return now_msg() end
        local m = action ~= 'clear' and find_mount(what)
        if action ~= 'clear' and not m then return msg('No mount called "' .. what .. '".') end
        Do.fav(action, m and m.key or nil, z, here)
        now_msg()
    elseif cmd == 'favs' or cmd == 'favourites' or cmd == 'favorites' then
        local zs = {}
        for zz in pairs(st.favs) do zs[#zs + 1] = zz end
        table.sort(zs, function(a, b) return zone_name(a) < zone_name(b) end)
        if #zs == 0 then return msg('No favourites yet. In an area: //rm fav <mount>, or Add Area in the window.') end
        for _, zz in ipairs(zs) do
            local o = {}
            for _, kk in ipairs(st.favs[zz]) do o[#o + 1] = BY_KEY[kk] and BY_KEY[kk].name or kk end
            msg(zone_name(zz) .. ': ' .. table.concat(o, ', '))
        end
    elseif cmd == 'block' or cmd == 'unblock' or cmd == 'blacklist' then
        if rest == '' then
            local o = {}
            for _, kk in ipairs(st.blocked) do o[#o + 1] = BY_KEY[kk] and BY_KEY[kk].name or kk end
            return msg('Never picked at random: ' .. (#o > 0 and table.concat(o, ', ') or 'none'))
        end
        local m = find_mount(rest)
        if not m then return msg('No mount called "' .. rest .. '".') end
        Do.block(cmd ~= 'unblock', m.key, here)
        msg((cmd ~= 'unblock' and 'Never picked at random: ' or 'Picked at random again: ') .. m.name)
    elseif cmd == 'blocked' then
        local o = {}
        for _, kk in ipairs(st.blocked) do o[#o + 1] = BY_KEY[kk] and BY_KEY[kk].name or kk end
        msg('Never picked at random: ' .. (#o > 0 and table.concat(o, ', ') or 'none'))
    elseif cmd == 'music' then
        local m = find_mount(args[2] or '')
        if not m then return msg('//rm music <mount> <song number>|off  (the window has a list to pick from)') end
        local v = (args[3] or ''):lower()
        if v == 'off' or v == '' then Do.music(m.key, nil, here); msg(m.name .. ': the game\'s own mount music.')
        elseif tonumber(v) then Do.music(m.key, tonumber(v), here); msg(m.name .. ': ' .. (SONGS[tonumber(v)] or ('song ' .. v)))
        else msg('//rm music <mount> <song number>|off') end
    elseif cmd == 'theme' then
        local a1 = (args[2] or ''):lower()
        local name = (a1 == 'next' and S.step_theme(1)) or (a1 == 'prev' and S.step_theme(-1)) or a1
        if not themes[name] then W.show(); W.mx, W.my = 300, 60; W.theme_menu(); return msg('Themes: ' .. table.concat(theme_names, ', ')) end
        st.theme = name; S.save(); W.dirty = true; msg('Theme: ' .. name)
    elseif cmd == 'size' or cmd == 'scale' then
        local v = tonumber(args[2] or '')
        if not v then return msg('Size: ' .. math.floor(st.scale * 100) .. '  (//rm size 60-200)') end
        st.scale = U.clamp(v / 100, 0.6, 2); S.save(); W.dirty = true
    elseif cmd == 'center' or cmd == 'centre' then st.x, st.y = -1, -1; S.save(); W.show(); W.dirty = true
    elseif cmd == 'sync' then S.sync()
    elseif cmd == 'demo' then Cmd.demo()
    else
        local name = table.concat(args, ' ')
        local m = find_mount(name)
        if not m then return msg('No mount called "' .. name .. '". //rm help for the commands.') end
        Do.ride(m, here)
    end
end)

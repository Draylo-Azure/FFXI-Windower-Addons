--[[
Copyright © 2017, Ivaar
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
      notice, this list of conditions and the following disclaimer in the
      documentation and/or other materials provided with the distribution.
    * Neither the name of Skillchains nor the
      names of its contributors may be used to endorse or promote products
      derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL IVAAR BE LIABLE FOR ANY
DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

Skillchains by Ivaar, additional features by Nsane. SkillchainsPlus is the reworked version.
Styled box, property icons, skillchain effects, blue magic tests, profiles and
per-character settings by Draylo.
]]
_addon.author  = 'Ivaar, additional features by Nsane, UI and effects by Draylo'
_addon.command = 'sc'
_addon.name    = 'SkillchainsPlus'
_addon.version = '2026.12.28'
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off skillchainsplus: Windower draws them)
require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)
require('retire').setup({'Skillchains'})        -- offers to rename the old Skillchains this replaces (//sc retire)

-- Dependencies (Windower environment)
require('luau')
require('pack')
require('actions')
local texts  = require('texts')
local images = require('images')   -- skillchain property icons (added)
-- (2026.12.21) every picture remembers what it last sent to Windower and skips repeats: the box re-placed ~50
-- pictures and re-hid ~70 every frame, even with nothing on screen. Windower's pictures swallow new fields, so each
-- one gets a copy of its metatable that stores fields plainly (the same fix as Libra 1.92.25).
do
    local raw_new, mts = images.new, {}
    local CACHED = {'pos', 'size', 'alpha', 'color', 'path'}
    local function cached(o)
        local mt = getmetatable(o)
        local own = mt and mts[mt]
        if mt and not own then own = {}; for k, v in pairs(mt) do own[k] = v end; own.__newindex = rawset; mts[mt] = own end
        if own then setmetatable(o, own) end
        for _, n in ipairs(CACHED) do
            local orig = o[n]
            local seen, ca, cb, cc = false
            o[n] = function(self, a, b, c)
                if a == nil then return orig(self) end
                if seen and ca == a and cb == b and cc == c then return end
                seen, ca, cb, cc = true, a, b, c
                if c ~= nil then return orig(self, a, b, c) elseif b ~= nil then return orig(self, a, b) end
                return orig(self, a)
            end
        end
        local show, hide, vis = o.show, o.hide, nil
        o.show = function(self) if vis ~= true then vis = true; show(self) end end
        o.hide = function(self) if vis ~= false then vis = false; hide(self) end end
        return o
    end
    images = setmetatable({new = function(...) return cached(raw_new(...)) end}, {__index = images})
end
local icon_ok, icon_extractor = pcall(require, 'icon_extractor')   -- game WS menu icons (added)
local wsi_ok, WS_ICONS = pcall(require, 'ws_icons')   -- WS id -> menu icon id (added)
if not wsi_ok then WS_ICONS = {} end
local skills = require('skills')

-- Locals and utilities --------------------------------------------------------
local S, L = S, L
local res = res
local config = config
local windower = windower
local ActionPacket = ActionPacket

-- Constants ------------------------------------------------------------------
local STATIC_JOBS = S{'WAR','MNK','WHM','BLM','RDM','THF','PLD','DRK','BST','BRD','RNG','SAM','NIN','DRG','SMN','BLU','COR','PUP','DNC','SCH','GEO','RUN'}

local default = {}
default.Show = { burst=STATIC_JOBS, pet=S{'BST','SMN'}, props=STATIC_JOBS, spell=S{'SCH','BLU'}, step=STATIC_JOBS, timer=STATIC_JOBS, weapon=STATIC_JOBS }
default.UpdateFrequency = 0.1
default.aeonic = false
default.color = true
default.partyonly = true   -- //sc partyonly: only your party/alliance's weapon skills, on monsters not claimed by others
default.icons = true   -- //sc icons: property icons next to each WS (added)
default.theme = true   -- //sc theme: styled box (gradient, border, skillchain symbol, timer bar)
default.fx = { show = true, width = 1.0, height = 1.0, style = 'elements' }   -- //sc fx: skillchain effect behind the box
default.display = { text={ size=12, font='Consolas' }, pos={ x=0, y=0 }, bg={ visible=true } }

-- Settings: one file per character (data/settings_<name>.xml) so six game windows
-- never read and write the same file at once. The first time a character loads,
-- its values are copied over from the old shared data/settings.xml.
local per_char_settings = false
local function copy_into(dst, src, shape)
    for k, v in pairs(shape) do
        if src[k] ~= nil then
            if type(v) == 'table' and type(src[k]) == 'table' and type(dst[k]) == 'table' and getmetatable(v) == nil then
                copy_into(dst[k], src[k], v)
            else
                dst[k] = src[k]
            end
        end
    end
end
-- Coming from the older Skillchains (Draylo edition)? The first time a character loads SkillchainsPlus, its settings
-- file and the saved profiles are copied from that folder (or from SkillchainsOLD.. once it has been retired).
local function copy_file(from, to)
    local f = io.open(from, 'rb')
    if not f then return false end
    local data = f:read('*a'); f:close()
    local o = io.open(to, 'wb')
    if not o then return false end
    o:write(data); o:close()
    return true
end
local function from_old_skillchains(rel)
    local here = windower.addon_path
    if windower.file_exists(here .. rel) then return end
    local olds = {'Skillchains', 'SkillchainsOLD'}
    for n = 2, 5 do olds[#olds + 1] = 'SkillchainsOLD' .. n end
    for _, old in ipairs(olds) do
        local dir = here .. '../' .. old .. '/'
        if windower.file_exists(dir .. rel) then
            if not windower.dir_exists(here .. 'data') then windower.create_dir(here .. 'data') end
            copy_file(dir .. rel, here .. rel)
            if windower.dir_exists(dir .. 'data/profiles') and not windower.dir_exists(here .. 'data/profiles') then
                windower.create_dir(here .. 'data/profiles')
                for _, f in ipairs(windower.get_dir(dir .. 'data/profiles') or {}) do
                    if f:match('%.lua$') then copy_file(dir .. 'data/profiles/' .. f, here .. 'data/profiles/' .. f) end
                end
            end
            return
        end
    end
end
local function load_settings()
    local p = windower.ffxi.get_player()
    if not (windower.ffxi.get_info().logged_in and p and p.name) then return config.load(default) end
    local rel = ('data/settings_%s.xml'):format(p.name:lower())
    pcall(from_old_skillchains, rel)
    local fresh = not windower.file_exists(windower.addon_path .. rel)
    local s = config.load(rel, default)
    per_char_settings = true
    if fresh and windower.file_exists(windower.addon_path .. 'data/settings.xml') then
        local ok, old = pcall(config.load, 'data/settings.xml', default)
        if ok and type(old) == 'table' then
            copy_into(s, old, default)
            config.save(s)
        end
    end
    return s
end
local settings = load_settings()
local skill_props = texts.new('', settings.display, settings)

local MESSAGE_IDS     = S{110,185,187,317,802}
local SKILLCHAIN_IDS  = S{288,289,290,291,292,293,294,295,296,297,298,299,300,301,385,386,387,388,389,390,391,392,393,394,395,396,397,767,768,769,770}
local BUFF_DUR        = {[163]=40,[164]=30,[470]=60}

local info        = {}
local resonating  = {}
local buffs       = {}

-- invalidate cached display when AM state flips --------------------------------
local function invalidate_disp_info()
    for _, r in pairs(resonating) do
        if type(r) == 'table' then
            r.disp_info = nil
            r.elements  = nil
        end
    end
end

-- Colors ---------------------------------------------------------------------
local colors = {
    Light=		'\\cs(255,255,255)',
    Dark=		'\\cs(135,135,135)',
    Ice=		'\\cs(0, 255, 255)',
    Water=		'\\cs(0, 150, 255)',
    Earth=		'\\cs(255, 255, 28)',
    Wind=		'\\cs(51, 255, 20)',
    Fire=		'\\cs(255, 22, 12)',
    Lightning=	'\\cs(233, 0, 255)',
}
colors.Darkness			= colors.Dark
colors.Umbra			= colors.Dark
colors.Compression		= colors.Dark
colors.Radiance			= colors.Light
colors.Transfixion		= colors.Light
colors.Induration		= colors.Ice
colors.Reverberation	= colors.Water
colors.Scission			= colors.Earth
colors.Detonation		= colors.Wind
colors.Liquefaction		= colors.Fire
colors.Impaction		= colors.Lightning

-- Color helpers ---------------------------------------------------------------
local function PREMA_TIER_COLOR(lv)
    if lv >= 3 then return		'\\cs(255,51,51)'
    elseif lv == 2 then return	'\\cs(255,153,51)'
    else return					'\\cs(255,255,102)'
    end
end

local prop_grad_palette = {
    Gravitation   = {colors.Dark,      colors.Earth},
    Fragmentation = {colors.Lightning, colors.Wind},
    Fusion        = {colors.Light,     colors.Fire},
    Distortion    = {colors.Ice,       colors.Water},
}

local _rgb_cache = {}
local function _parse_cs_rgb(cs)
    local c = _rgb_cache[cs]
    if c then return c[1], c[2], c[3] end
    local r,g,b = cs:match("\\cs%((%d+),%s*(%d+),%s*(%d+)%)")
    r = tonumber(r) or 255
    g = tonumber(g) or 255
    b = tonumber(b) or 255
    _rgb_cache[cs] = {r,g,b}
    return r,g,b
end

local function _cs_from_rgb(r,g,b)
    local clamp = function(v) return math.max(0, math.min(255, v)) end
    return ('\\cs(%d,%d,%d)'):format(clamp(r), clamp(g), clamp(b))
end

local function grad_colorize_word(word, cs_a, cs_b)
    local ar,ag,ab = _parse_cs_rgb(cs_a)
    local br,bg,bb = _parse_cs_rgb(cs_b)
    local idxs = {}
    for i=1,#word do
        local ch = word:sub(i,i)
        if ch:match('[%w]') then idxs[#idxs+1] = i end
    end
    local n = #idxs
    if n == 0 then return word end
    local out = {}
    local function lerp(a,b,t) return a + (b-a)*t end
    for i=1,#word do out[i] = word:sub(i,i) end
    for k=1,n do
        local pos = (k-1)/(n-1)
        local t = pos <= 0.5 and (pos/0.5) or ((1-pos)/0.5)
        local r = math.floor(lerp(ar, br, t) + 0.5)
        local g = math.floor(lerp(ag, bg, t) + 0.5)
        local b = math.floor(lerp(ab, bb, t) + 0.5)
        local i = idxs[k]
        out[i] = ("%s%s\\cr"):format(_cs_from_rgb(r,g,b), out[i])
    end
    return table.concat(out)
end

-- Skillchain data -------------------------------------------------------------
local skillchains = {'Light','Darkness','Gravitation','Fragmentation','Distortion','Fusion','Compression','Liquefaction','Induration','Reverberation','Transfixion','Scission','Detonation','Impaction','Radiance','Umbra'}

local sc_info = {
    Radiance		= {'Fire','Wind','Lightning','Light', lvl=4},
    Umbra			= {'Earth','Ice','Water','Dark', lvl=4},
    Light			= {'Fire','Wind','Lightning','Light', Light={4,'Light','Radiance'}, lvl=3},
    Darkness		= {'Earth','Ice','Water','Dark', Darkness={4,'Darkness','Umbra'}, lvl=3},
    Gravitation		= {'Earth','Dark', Distortion={3,'Darkness'}, Fragmentation={2,'Fragmentation'}, lvl=2},
    Fragmentation	= {'Wind','Lightning', Fusion={3,'Light'}, Distortion={2,'Distortion'}, lvl=2},
    Distortion		= {'Ice','Water', Gravitation={3,'Darkness'}, Fusion={2,'Fusion'}, lvl=2},
    Fusion			= {'Fire','Light', Fragmentation={3,'Light'}, Gravitation={2,'Gravitation'}, lvl=2},
    Compression		= {'Darkness', Transfixion={1,'Transfixion'}, Detonation={1,'Detonation'}, lvl=1},
    Liquefaction	= {'Fire', Impaction={2,'Fusion'}, Scission={1,'Scission'}, lvl=1},
    Induration		= {'Ice', Reverberation={2,'Fragmentation'}, Compression={1,'Compression'}, Impaction={1,'Impaction'}, lvl=1},
    Reverberation	= {'Water', Induration={1,'Induration'}, Impaction={1,'Impaction'}, lvl=1},
    Transfixion		= {'Light', Scission={2,'Distortion'}, Reverberation={1,'Reverberation'}, Compression={1,'Compression'}, lvl=1},
    Scission		= {'Earth', Liquefaction={1,'Liquefaction'}, Reverberation={1,'Reverberation'}, Detonation={1,'Detonation'}, lvl=1},
    Detonation		= {'Wind', Compression={2,'Gravitation'}, Scission={1,'Scission'}, lvl=1},
    Impaction		= {'Lightning', Liquefaction={1,'Liquefaction'}, Detonation={1,'Detonation'}, lvl=1},
}

local chainbound = {}
chainbound[1] = L{'Compression','Detonation','Liquefaction','Induration','Impaction','Reverberation','Scission','Transfixion'}
chainbound[2] = L{'Gravitation','Fragmentation','Distortion','Fusion'} + chainbound[1]
chainbound[3] = L{'Light','Darkness'} + chainbound[2]

-- Weapon indices --------------------------------------------------------------
local prema_weapon = {
    -- Relic Weapons
    ['Spharai']={18264,18265,18637,18651,18665,19746,19839,20480,20481,20509},
    ['Mandau']={18270,18271,18638,18652,18666,19747,19840,20555,20556,20583},
    ['Excalibur']={18276,18277,18639,18653,18667,19748,19841,20645,20646,20685},
    ['Ragnarok']={18282,18283,18640,18654,18668,19749,19842,20745,20746,21683},
    ['Guttler']={18288,18289,18641,18655,18669,19750,19843,20790,20791,21750},
    ['Bravura']={18294,18295,18642,18656,18670,19751,19844,20835,20836,21756},
    ['Apocalypse']={18306,18307,18644,18658,18672,19753,19846,20880,20881,21808},
    ['Gungnir']={18300,18301,18643,18657,18671,19752,19845,20925,20926,21857},
    ['Kikoku']={18312,18313,18645,18659,18673,19754,19847,20970,20971,21906},
    ['Amanomurakumo']={18318,18319,18646,18660,18674,19755,19848,21015,21016,21954},
    ['Mjollnir']={18324,18325,18647,18661,18675,19756,19849,21060,21061,21077},
    ['Claustrum']={18330,18331,18648,18662,18676,19757,19850,21135,21136,22060},
    ['Yoichinoyumi']={18348,18349,18650,18664,18678,19759,19852,21210,21211,22115,22129},
    ['Annihilator']={18336,18337,18649,18663,18677,19758,19851,21260,21261,21267,22140},
    -- Mythic Weapons
    ['Conqueror']={18971,18991,19060,19080,19612,19710,19819,19948,20837,20838,21757},
    ['Glanzfaust']={18972,18992,19061,19081,19613,19711,19820,19949,20482,20483,20510},
    ['Yagrush']={18973,18993,19062,19082,19614,19712,19821,19950,21062,21063,21078},
    ['Laevateinn']={18974,18994,19063,19083,19615,19713,19822,19951,21139,21140,22062},
    ['Murgleis']={18975,18995,19064,19084,19616,19714,19823,19952,20647,20648,20686},
    ['Vajra']={18976,18996,19065,19085,19617,19715,19824,19953,20559,20560,20585},
    ['Burtgang']={18977,18997,19066,19086,19618,19716,19825,19954,20649,20650,20687},
    ['Liberator']={18978,18998,19067,19087,19619,19717,19826,19955,20882,20883,21809},
    ['Aymur']={18979,18999,19068,19088,19620,19718,19827,19956,20792,20793,21751},
    ['Carnwenhan']={18980,19000,19069,19089,19621,19719,19828,19957,20561,20562,20586},
    ['Gastraphetes']={18981,19001,19070,19090,19622,19720,19829,19958,21246,21247,21266,22139},
    ['Kogarasumaru']={18982,19002,19071,19091,19623,19721,19830,19959,21017,21018,21955},
    ['Nagi']={18983,19003,19072,19092,19624,19722,19831,19960,20972,20973,21907},
    ['Ryunohige']={18984,19004,19073,19093,19625,19723,19832,19961,20927,20928,21858},
    ['Nirvana']={18985,19005,19074,19094,19626,19724,19833,19962,21141,21142,22063},
    ['Tizona']={18986,19006,19075,19095,19627,19725,19834,19963,20651,20652,20688},
    ['Death Penalty']={18987,19007,19076,19096,19628,19726,19835,19964,21262,21263,21268,22141},
    ['Kenkonken']={18988,19008,19077,19097,19629,19727,19836,19965,20484,20485,20511},
    ['Terpsichore']={18969,18989,19078,19098,19630,19728,19837,19966,20557,20558,20584},
    ['Tupsimati']={18970,18990,19079,19099,19631,19729,19838,19967,21137,21138,22061},
    ['Idris']={21070,21080},
    ['Epeolatry']={20753,21685},
    -- Empyrean Weapons
    ['Verethragna']={19397,19456,19534,19632,19805,19853,20486,20487,20512},
    ['Twashtar']={19398,19457,19535,19633,19806,19854,20563,20564,20587},
    ['Almace']={19399,19458,19536,19634,19807,19855,20653,20654,20689},
    ['Caladbolg']={19400,19459,19537,19635,19808,19856,20747,20748,21684},
    ['Farsha']={19401,19460,19538,19636,19809,19857,20794,20795,21752},
    ['Ukonvasara']={19402,19461,19539,19637,19810,19858,20839,20840,21758},
    ['Redemption']={19403,19462,19540,19638,19811,19859,20884,20885,21810},
    ['Rhongomiant']={19404,19463,19541,19639,19812,19860,20929,20930,21859},
    ['Kannagi']={19405,19464,19542,19640,19813,19861,20974,20975,21908},
    ['Masamune']={19406,19465,19543,19641,19814,19862,21019,21020,21956},
    ['Gambanteinn']={19407,19466,19544,19642,19815,19863,21064,21065,21079},
    ['Hvergelmir']={19408,19467,19545,19643,19816,19864,21143,21144,22064},
    ['Gandiva']={19409,19468,19546,19644,19817,19865,21212,21213,22116,22130},
    ['Armageddon']={19410,19469,19547,19645,19818,19866,21264,21265,21269,22142},
    -- Pulse Weapons
    ['Karambit']={21519}, ['Tauret']={21565}, ['Naegling']={21621}, ['Nandaka']={21674},
    ['Dolichenus']={21722}, ['Lycurgos']={21779}, ['Drepanum']={21830}, ['Shining One']={21883},
    ['Gokotai']={21922}, ['Hachimonji']={21975}, ['Maxentius']={22031}, ['Xoanon']={22086},
    ['Ullr']={22107},
    -- Aeonic Weapons
    ['Godhands']={20515}, ['Aeneas']={20594}, ['Sequence']={20695}, ['Chango']={20843},
    ['Anguta']={20890}, ['Trishula']={20935}, ['Heishi Shorinken']={20977}, ['Dojikiri Yasutsuna']={21025},
    ['Tishtrya']={21082}, ['Khatvanga']={21147}, ['Fomalhaut']={21485,22143}, ['Lionheart']={21694},
    ['Tri-edge']={21753}, ['Fail-Not']={22117,22131},
    -- Prime Weapons
    ['Varga Purnikawa']={21532,21533,21534,21535}, ['Mpu Gandring']={21587,21588,21589,21590},
    ['Caliburnus']={21643,21644,21645,21646}, ['Helheim']={21649,21651,21652,21653},
    ['Spalirisos']={21727,21728,21729,21730}, ['Laphria']={21782,21783,21784,21785},
    ['Foenaria']={21834,21835,21836,21837}, ['Gae Buide']={21888,21889,21890,21891},
    ['Dokoku']={21929,21930,21931,21932}, ['Kusanagi']={21983,21984,21985,21986},
    ['Lorg Mor']={21998,22000,22001,22002}, ['Opashoro']={22103,22104,22105,22106},
    ['Pinaka']={22156,22157,22158,22163}, ['Earp']={22160,22161,22162,22164},
}

local AEONIC_NAMES = S{
  'Godhands','Aeneas','Sequence','Chango','Anguta','Trishula',
  'Heishi Shorinken','Dojikiri Yasutsuna','Tishtrya','Khatvanga',
  'Fomalhaut','Lionheart','Tri-edge','Fail-Not'
}

local prema_id_set = {}
for name, ids in pairs(prema_weapon) do
    for i=1,#ids do
        prema_id_set[ids[i]] = true
    end
end

local aeonic_id_set = {}
for name, ids in pairs(prema_weapon) do
    if AEONIC_NAMES[name] then
        for i=1,#ids do
            aeonic_id_set[ids[i]] = true
        end
    end
end

local aeonic_index = {}
for name, ids in pairs(prema_weapon) do
    for i = 1, #ids do
        aeonic_index[ids[i]] = name
    end
end

-- UI init --------------------------------------------------------------------
local function initialize(text, settings)
    if not windower.ffxi.get_info().logged_in then return end
    if not info.job then
        local player = windower.ffxi.get_player()
        info.job = player.main_job
        info.player = player.id
    end
    local properties = L{}
    if settings.Show.timer[info.job] then properties:append('${timer}') end
    if settings.Show.step[info.job] then properties:append('Step: ${step} → ${name}') end
    if settings.Show.props[info.job] then
        properties:append('${hpad}[${props}] ${elements}')
    elseif settings.Show.burst[info.job] then
        properties:append('${elements}')
    end
    info.header_lines = #properties   -- lines above the WS list (for the icons)
    properties:append('${disp_info}')
    text:clear()
    text:append(properties:concat('\n'))
end
skill_props:register_event('reload', initialize)

-- Aeonic support --------------------------------------------------------------
local check_weapon

local function update_weapon()
    if not settings.Show.weapon[info.job] then return end

    info.prema_name = nil
    info.has_prema  = false
    info.aeonic_name = nil
    info.has_aeonic  = false

    local main = windower.ffxi.get_items(info.main_bag, info.main_weapon)
    local main_id = main and main.id or 0
    if main_id ~= 0 then
        local name = aeonic_index[main_id]  -- maps all Prema ids to their names
        if prema_id_set[main_id] then
            info.has_prema = true
            info.prema_name = name
        end
        if aeonic_id_set[main_id] then
            info.has_aeonic = true
            info.aeonic_name = name
        end
    end

    if info.range and info.range_bag then
        local r = windower.ffxi.get_items(info.range_bag, info.range)
        local range_id = r and r.id or 0
        if range_id ~= 0 then
            local name = aeonic_index[range_id]
            if not info.has_prema and prema_id_set[range_id] then
                info.has_prema = true
                info.prema_name = name
            end
            if not info.has_aeonic and aeonic_id_set[range_id] then
                info.has_aeonic = true
                info.aeonic_name = name
            end
        end
    end

    if not check_weapon or coroutine.status(check_weapon) ~= 'suspended' then
        check_weapon = coroutine.schedule(update_weapon, 10)
    end
end

local function aeonic_am(step)
    for x=270,272 do
        if buffs[info.player] and buffs[info.player][x] then
            return 272-x < step
        end
    end
    return false
end

local function aeonic_prop(ability, actor)
    if ability.aeonic and info.has_aeonic and ability.weapon == info.aeonic_name and actor == info.player then
        return {ability.skillchain[1], ability.skillchain[2], ability.aeonic}
    end
    return ability.skillchain
end

-- Skillchain mechanics --------------------------------------------------------
local function check_props(old, new)
    for k = 1, #old do
        local first = old[k]
        local combo = sc_info[first]
        for i = 1, #new do
            local second = new[i]
            local result = combo[second]
            if result then
                return unpack(result)
            end
            if #old > 3 and combo.lvl == sc_info[second].lvl then
                break
            end
        end
    end
end

weapon_note = 'no weapon skill list built yet'
local NAME_W = 17
local function add_skills(t, abilities, active, resource, AM, icons)
    local tt = {{},{},{},{}}
    local tp = {{},{},{},{}}
    local gap = settings.icons and '   ' or ''   -- room for the property icon
    for k=1,#abilities do
        local ability_id = abilities[k]
        local skillchain = skills[resource] and skills[resource][ability_id]
        if skillchain then
            local lv, prop, aeonic = check_props(active, aeonic_prop(skillchain, info.player))
            if prop then
                prop = AM and aeonic or prop

                local name_raw   = res[resource][ability_id].name
                -- every name gets the same width, so the arrows and properties line up (17 fits the
                -- longest ones like Thrashing Assault and Jishnu's Radiance; anything longer is cut)
                if #name_raw > NAME_W then name_raw = name_raw:sub(1, NAME_W - 1) .. '.' end
                local name_field = ('%-' .. NAME_W .. 's'):format(name_raw)
				if settings.color and info.has_prema and skillchain.weapon == info.prema_name then
					name_field = ("%s%s\\cr"):format(PREMA_TIER_COLOR(lv), name_field)
				end

                if settings.color then
                    local grad = prop_grad_palette[prop]
                    local prop_str = grad and grad_colorize_word(prop, grad[1], grad[2]) or ("%s%s\\cr"):format(colors[prop] or "", prop)
                    tt[lv][#tt[lv]+1] = ('%s%s → %sLv.%d %s'):format(gap, name_field, gap, lv, prop_str)
                else
                    tt[lv][#tt[lv]+1] = ('%s%s → %sLv.%d %-14s'):format(gap, name_field, gap, lv, prop)
                end
                local r = res[resource] and res[resource][ability_id]
                local ELEMENT_ICON = {[0]='fire','ice','wind','earth','lightning','water','light','dark'}
                local generic
                if resource == 'weapon_skills' then
                    local ws = res.weapon_skills[ability_id]
                    -- the game's weapon-type icon, tinted by the WS element like the WS menu
                    -- (element 6 = light = white for physical WS)
                    local el = ws and ws.element or 6
                    if el ~= 0 and el ~= 1 and el ~= 2 and el ~= 3 and el ~= 4 and el ~= 5 and el ~= 7 then el = 6 end
                    generic = ws and ws.skill and ('game/ws/' .. ws.skill .. '_' .. el) or 'ws_generic'
                elseif resource == 'spells' then generic = 'game/blue_magic'
                elseif resource == 'elements' then generic = 'game/' .. (ELEMENT_ICON[ability_id] or 'fire')
                else generic = 'game/summon' end
                local item_id = nil
                tp[lv][#tt[lv]] = {prop = prop, item_id = item_id, generic = generic}
            end
        end
    end
    for x=4,1,-1 do
        for k=#tt[x],1,-1 do
            t[#t+1] = tt[x][k]
            if icons then icons[#t] = tp[x][k] end
        end
    end
    return t
end

local function colorize(t)
    local out = {}
    if settings.color then
        for k=1,#t do
            local token = t[k]
            local grad = prop_grad_palette[token]
            if grad then
                out[#out+1] = grad_colorize_word(token, grad[1], grad[2])
            else
                out[#out+1] = ("%s%s\\cr"):format(colors[token] or '', token)
            end
        end
    else
        for k=1,#t do out[k] = t[k] end
    end
    return table.concat(out, ',')
end

local function check_results(reson)
    local t = {}
    local icons = {}
    if settings.Show.spell[info.job] and info.job == 'SCH' then
        t = add_skills(t, {0,1,2,3,4,5,6,7}, reson.active, 'elements', nil, icons)
    elseif settings.Show.spell[info.job] and info.job == 'BLU' then
        t = add_skills(t, windower.ffxi.get_mjob_data().spells, reson.active, 'spells', nil, icons)
    elseif settings.Show.pet[info.job] and windower.ffxi.get_mob_by_target('pet') then
        t = add_skills(t, windower.ffxi.get_abilities().job_abilities, reson.active, 'job_abilities', nil, icons)
    end
    if settings.Show.weapon[info.job] then
		t = add_skills(t, windower.ffxi.get_abilities().weapon_skills, reson.active, 'weapon_skills',
               info.has_aeonic and aeonic_am(reson.step), icons)
    end
    reson.icon_props = icons
    return _raw.table.concat(t, '\n')
end

-- Property icons (added) -------------------------------------------------------
-- One icon per weapon skill line, placed in the gap left before "Lv.".
-- Consolas is fixed-width, so a hidden probe text gives the size of one
-- character and one line; the icons follow the box when it is dragged.
local shown_reson = nil
local last_reson = nil
local ICON_DIR = windower.addon_path .. 'icons/'
local icon_pool = {}
local probe = nil
local char_w, line_h = nil, nil

-- Windower draws text (and a text's own background) above images, so when
-- icons are on, the box background is drawn as an image underneath instead.
local bg_img = nil
local icon_err = nil
local measure_tries = 0

local function measure()
    measure_tries = measure_tries + 1
    if not probe then
        probe = texts.new('MMMMMMMMMM\nM', {
            text = {font = settings.display.text.font, size = settings.display.text.size, alpha = 0,
                    stroke = {width = 0}},
            bg = {visible = false}, flags = {draggable = false}, pos = {x = -4000, y = -4000}})
        probe:show()
    end
    local w, h = probe:extents()
    if w and w > 0 and h and h > 0 then char_w, line_h = w / 10, h / 2
    elseif measure_tries > 30 then
        -- fallback estimate for Consolas
        local px = (settings.display.text.size or 12) * 4 / 3
        char_w, line_h = px * 0.55, px * 1.2
    end
end

local function ulen(s) return #(s:gsub('[\128-\191]', '')) end
local function plain(s) return (s:gsub('\\cs%([^)]*%)', ''):gsub('\\cr', '')) end

local function hide_icons(from)
    for i = from or 1, #icon_pool do icon_pool[i]:hide() end
end

-- Weapon icons: next to each weapon skill, the item icon of the weapon you
-- have equipped for it (main hand, or ranged for ranged WS), read from your
-- game files with icon_extractor (Rubenator, BSD) and cached in
-- icons/items/<item id>.bmp. Six windows: own temp file, then rename.
local ITEM_DIR = ICON_DIR .. 'items/'
local item_failed, item_known = {}, {}

local function equipped_id(slot, bag_key)
    local eq = windower.ffxi.get_items('equipment')
    if not eq or not eq[slot] or eq[slot] == 0 then return nil end
    local it = windower.ffxi.get_items(eq[bag_key], eq[slot])
    return it and it.id ~= 0 and it.id or nil
end

function weapon_for_ws(ws_id)
    local ws = res.weapon_skills[ws_id]
    local main, range = equipped_id('main', 'main_bag'), equipped_id('range', 'range_bag')
    weapon_note = ('main=%s range=%s'):format(tostring(main), tostring(range))
    local main_skill = main and res.items[main] and res.items[main].skill
    local range_skill = range and res.items[range] and res.items[range].skill
    if ws and ws.skill then
        if main and ws.skill == main_skill then return main end
        if range and ws.skill == range_skill then return range end
    end
    return main or range
end

function item_icon_path(item_id)
    if item_known[item_id] then return item_known[item_id] end
    local path = ITEM_DIR .. item_id .. '.bmp'
    if windower.file_exists(path) then item_known[item_id] = path; return path end
    if item_failed[item_id] or not (icon_ok and icon_extractor.item_by_id_sync) then return nil end
    if not windower.dir_exists(ITEM_DIR:sub(1, -2)) then windower.create_dir(ITEM_DIR:sub(1, -2)) end
    local me = windower.ffxi.get_player()
    local tmp = ITEM_DIR .. 'tmp_' .. ((me and me.name or 'x'):lower()) .. '_' .. item_id .. '.bmp'
    os.remove(tmp)
    local ok, err = pcall(icon_extractor.item_by_id_sync, item_id, tmp)
    if ok and windower.file_exists(tmp) then
        if not os.rename(tmp, path) then os.remove(tmp) end
    else
        os.remove(tmp)
        icon_err = 'item icon ' .. item_id .. ': ' .. tostring(err)
    end
    if windower.file_exists(path) then item_known[item_id] = path; return path end
    item_failed[item_id] = true
    return nil
end


-- Styled box (//sc theme) -----------------------------------------------------
-- Drawn as images underneath the text: an elemental glow around the box
-- that pulses in the burst elements of what's resonating, dark gradient,
-- header band, divider, thin border with corner marks, and a bar under the
-- timer that runs down.
local UI_DIR = ICON_DIR .. 'ui/'
local ACCENT = {
    Light={235,200,110}, Radiance={255,225,140}, Darkness={150,90,230}, Umbra={120,60,210},
    Fusion={255,140,60}, Fragmentation={120,230,140}, Gravitation={170,110,200}, Distortion={70,170,255},
    Liquefaction={255,90,70}, Detonation={80,220,110}, Impaction={190,120,255}, Transfixion={235,235,235},
    Scission={200,150,90}, Reverberation={60,140,255}, Induration={140,220,255}, Compression={130,100,170},
}
local DEFAULT_ACCENT = 'Darkness'
local GLOW = 18          -- glow size outside the box, px
local PULSE = 1.6        -- seconds per pulse
local GLOW_PARTS = {'t', 'b', 'l', 'r', 'tl', 'tr', 'bl', 'br'}
-- Skillchain animation behind the box, built from the game's own skillchain
-- effect textures (ROM 13/9-22) and pre-rendered into 20-frame loops:
--   normal : a softer loop of whatever skillchain is on the mob now
--   Lv.3   : when most of what's left makes Light/Darkness (or right after one
--            lands), a bigger Light/Darkness loop and a bigger elemental pulse.
-- Only one set of 20 frame images exists; their textures are swapped when the
-- skillchain changes, so six windows don't each hold every effect in memory.
local FX_FRAMES, FX_FPS = 20, 12.5
local FX_KIND = {Light='Light', Radiance='Radiance', Darkness='Darkness', Umbra='Umbra'}
local FX_LV4 = {Radiance=true, Umbra=true}
local FX_ANY = {Liquefaction=true, Scission=true, Reverberation=true, Detonation=true, Induration=true,
    Impaction=true, Transfixion=true, Compression=true, Fusion=true, Fragmentation=true,
    Gravitation=true, Distortion=true, Light=true, Darkness=true, Radiance=true, Umbra=true}
local fx_shown, fx_loaded, fx_alpha = nil, nil, nil

local function lv3_kind(reson)
    if not reson then return nil end
    if reson.closed then return FX_KIND[reson.active and reson.active[1]] end
    local total, hi, count = 0, 0, {}
    for _, e in pairs(reson.icon_props or {}) do
        local p = e.prop
        if p and sc_info[p] then
            total = total + 1
            if sc_info[p].lvl >= 3 and FX_KIND[p] then
                hi = hi + 1
                count[FX_KIND[p]] = (count[FX_KIND[p]] or 0) + 1
            end
        end
    end
    if total == 0 or hi * 2 < total then return nil end
    local best, n = nil, 0
    for _, k in ipairs({'Umbra', 'Radiance', 'Darkness', 'Light'}) do   -- ties go to the stronger chain
        if (count[k] or 0) > n then best, n = k, count[k] end
    end
    return best
end
local deco = nil
local deco_accent = nil
local glow_key = nil

-- burst elements for the properties on offer (e.g. Distortion+Scission -> Ice, Water, Earth)
local function burst_elements(reson)
    local out, seen = {}, {}
    for _, p in ipairs(reson and reson.active or {}) do
        local info_p = sc_info[p]
        if info_p then
            for _, e in ipairs(info_p) do
                if e == 'Darkness' then e = 'Dark' end
                if not seen[e] then seen[e] = true; out[#out + 1] = e end
            end
        end
    end
    while #out > 4 do table.remove(out) end
    return out
end

local function solid(a, r, g, b)
    return images.new({color = {alpha = a, red = r, green = g, blue = b}, draggable = false})
end

local function deco_create()
    -- anything drawn before us would end up underneath: rebuild the icons after
    for _, img in ipairs(icon_pool) do img:destroy() end
    icon_pool = {}
    deco = {}
    deco.fx = {}
    for f = 1, FX_FRAMES do   -- first: drawn behind everything
        deco.fx[f] = images.new({texture = {path = ('%sfx/Darkness_%02d.png'):format(UI_DIR, f - 1), fit = false},
                                 draggable = false})
    end
    fx_loaded, fx_alpha, fx_shown = 'fx/Darkness', nil, nil
    deco.glow = {}
    for i = 1, 4 do      -- up to four elements; created first so they sit behind the box
        deco.glow[i] = {}
        for _, k in ipairs(GLOW_PARTS) do
            deco.glow[i][k] = images.new({texture = {path = UI_DIR .. 'glow/Dark_' .. k .. '.png', fit = false},
                                          color = {alpha = 0, red = 255, green = 255, blue = 255}, draggable = false})
        end
    end
    deco.bg = images.new({texture = {path = UI_DIR .. 'bg.png', fit = false}, draggable = false})
    deco.band = solid(26, 150, 90, 230)
    deco.divider = solid(190, 150, 90, 230)
    deco.track = solid(90, 0, 0, 0)
    deco.bar = solid(200, 0, 255, 0)
    deco.outer, deco.inner, deco.corner = {}, {}, {}
    for i = 1, 4 do deco.outer[i] = solid(255, 0, 0, 0) end
    for i = 1, 4 do deco.inner[i] = solid(120, 150, 90, 230) end
    for i = 1, 8 do deco.corner[i] = solid(255, 150, 90, 230) end
end

local function deco_each(fn)
    if not deco then return end
    for _, img in ipairs(deco.fx) do fn(img) end
    for _, g in ipairs(deco.glow) do for _, k in ipairs(GLOW_PARTS) do fn(g[k]) end end
    for _, k in ipairs({'bg', 'band', 'divider', 'track', 'bar'}) do fn(deco[k]) end
    for _, k in ipairs({'outer', 'inner', 'corner'}) do for _, img in ipairs(deco[k]) do fn(img) end end
end

local function deco_hide() deco_each(function(img) img:hide() end) end

local function rect(img, x, y, w, h)
    img:pos(math.floor(x), math.floor(y))
    img:size(math.max(0, math.floor(w)), math.max(0, math.floor(h)))
    img:show()
end

local function deco_draw(reson)
    if not deco then deco_create() end
    local w, h = skill_props:extents()
    if not w or w <= 0 then return end
    if not char_w then measure() end
    local lh = line_h or 16
    local x0, y0 = skill_props:pos()
    local pad = (settings.display.padding or 0) + 5
    local bx, by, bw, bh = x0 - pad, y0 - pad, w + pad * 2, h + pad * 2

    -- accent follows what's resonating
    local name = reson and reson.active and reson.active[1]
    if not ACCENT[name] then name = DEFAULT_ACCENT end
    if name ~= deco_accent then
        deco_accent = name
        local c = ACCENT[name]
        deco.band:color(c[1], c[2], c[3])
        deco.divider:color(c[1], c[2], c[3])
        for _, img in ipairs(deco.inner) do img:color(c[1], c[2], c[3]) end
        for _, img in ipairs(deco.corner) do img:color(c[1], c[2], c[3]) end
    end

    -- elemental pulse around the box
    local els = burst_elements(reson)
    local key = table.concat(els, ',')
    if key ~= glow_key then
        glow_key = key
        for i, e in ipairs(els) do
            for _, k in ipairs(GLOW_PARTS) do deco.glow[i][k]:path(UI_DIR .. 'glow/' .. e .. '_' .. k .. '.png') end
        end
    end
    local fxs = settings.fx or {}
    local kind = lv3_kind(reson)
    local big = kind ~= nil
    if not big then
        local a1 = reson and reson.active and reson.active[1]
        kind = FX_KIND[a1] or (FX_ANY[a1] and a1) or nil
    end
    local t = os.clock()
    local want = nil
    if kind and fxs.show ~= false then
        -- 'elements' = skillchain loop + element particles (fire, rocks, droplets...)
        -- 'simple'   = just the skillchain loop (Lv.3/Lv.4 look the same in both)
        local dir = (fxs.style == 'simple') and 'fx_simple/' or 'fx/'
        local key = dir .. kind
        if key ~= fx_loaded then
            for f = 1, FX_FRAMES do deco.fx[f]:path(('%s%s%s_%02d.png'):format(UI_DIR, dir, kind, f - 1)) end
            fx_loaded = key
        end
        local a = big and 255 or 190
        if a ~= fx_alpha then for f = 1, FX_FRAMES do deco.fx[f]:alpha(a) end fx_alpha = a end
        want = deco.fx[math.floor(t * FX_FPS) % FX_FRAMES + 1]
    end
    if fx_shown and fx_shown ~= want then fx_shown:hide() end
    if want then
        local fw, fh = bw * (big and 2.3 or 1.9), bh * (big and 3.6 or 3.0)
        if big and FX_LV4[kind] then fw, fh = bw * 2.5, bh * 4.0 end
        fw, fh = fw * (tonumber(fxs.width) or 1), fh * (tonumber(fxs.height) or 1)
        rect(want, bx + (bw - fw) / 2, by + (bh - fh) / 2, fw, fh)
    end
    fx_shown = want
    kind = big and kind or nil

    local G, n = kind and GLOW * 1.7 or GLOW, #els
    for i = 1, 4 do
        local g = deco.glow[i]
        if i <= n then
            local ph = t * 2 * math.pi / PULSE - (i - 1) * 2 * math.pi / n
            local a = math.floor(255 * (0.1 + 0.85 * (0.5 + 0.5 * math.sin(ph)) ^ 1.5))
            rect(g.t, bx, by - G, bw, G);       rect(g.b, bx, by + bh, bw, G)
            rect(g.l, bx - G, by, G, bh);       rect(g.r, bx + bw, by, G, bh)
            rect(g.tl, bx - G, by - G, G, G);   rect(g.tr, bx + bw, by - G, G, G)
            rect(g.bl, bx - G, by + bh, G, G);  rect(g.br, bx + bw, by + bh, G, G)
            for _, k in ipairs(GLOW_PARTS) do g[k]:alpha(a) end
        else
            for _, k in ipairs(GLOW_PARTS) do g[k]:hide() end
        end
    end

    rect(deco.bg, bx, by, bw, bh)

    local hl = info.header_lines or 0
    local has_list = reson and reson.disp_info and reson.disp_info ~= ''
    if hl > 0 and has_list then
        local hy = y0 + hl * lh
        rect(deco.band, bx + 2, by + 2, bw - 4, hy - by - 2)
        rect(deco.divider, bx + 8, hy, bw - 16, 1)
    else
        rect(deco.band, bx + 2, by + 2, bw - 4, bh - 4)
        deco.divider:hide()
    end

    -- timer bar under the first line (the Go!/Wait/Burst timer)
    local now = os.clock()
    local frac, col = nil, nil
    if reson and reson.t0 and settings.Show.timer[info.job] then
        if reson.closed then
            frac = (reson.times - now) / math.max(0.1, reson.times - reson.t0)
            col = ACCENT[name]
        elseif now < reson.delay then
            frac = (reson.delay - now) / math.max(0.1, reson.delay - reson.t0)
            col = {255, 60, 60}
        else
            frac = (reson.times - now) / math.max(0.1, reson.times - reson.delay)
            col = {0, 255, 0}
        end
    end
    if frac then
        frac = math.max(0, math.min(1, frac))
        local bar_w = bw - pad * 2
        rect(deco.track, x0, y0 + lh - 1, bar_w, 2)
        deco.bar:color(col[1], col[2], col[3])
        if frac > 0 then rect(deco.bar, x0, y0 + lh - 1, bar_w * frac, 2) else deco.bar:hide() end
    else
        deco.track:hide(); deco.bar:hide()
    end

    -- border: black outline, thin accent line, brighter corner marks
    rect(deco.outer[1], bx, by, bw, 1);          rect(deco.outer[2], bx, by + bh - 1, bw, 1)
    rect(deco.outer[3], bx, by, 1, bh);          rect(deco.outer[4], bx + bw - 1, by, 1, bh)
    rect(deco.inner[1], bx + 1, by + 1, bw - 2, 1); rect(deco.inner[2], bx + 1, by + bh - 2, bw - 2, 1)
    rect(deco.inner[3], bx + 1, by + 1, 1, bh - 2); rect(deco.inner[4], bx + bw - 2, by + 1, 1, bh - 2)
    local L, t = math.min(14, math.floor(bw / 4), math.floor(bh / 4)), 2
    local c = deco.corner
    rect(c[1], bx + 1, by + 1, L, t);               rect(c[2], bx + 1, by + 1, t, L)
    rect(c[3], bx + bw - 1 - L, by + 1, L, t);      rect(c[4], bx + bw - 1 - t, by + 1, t, L)
    rect(c[5], bx + 1, by + bh - 1 - t, L, t);      rect(c[6], bx + 1, by + bh - 1 - L, t, L)
    rect(c[7], bx + bw - 1 - L, by + bh - 1 - t, L, t); rect(c[8], bx + bw - 1 - t, by + bh - 1 - L, t, L)
end

local bg_vis                                      -- (2026.12.21) the text background's last state, sent only on a change
local function draw_bg()
    local want_bg = settings.display.bg.visible ~= false
    local themed = settings.theme ~= false and want_bg
    if not (settings.icons or themed) or not skill_props:visible() then
        if bg_img then bg_img:hide() end
        deco_hide()
        -- icons off: let the text draw its own background again
        if bg_vis ~= want_bg then bg_vis = want_bg; windower.text.set_bg_visibility(skill_props._name, want_bg) end   -- (only when it changes)
        return
    end
    -- icons on: hide the text's own background (without touching the saved setting)
    if bg_vis ~= false then bg_vis = false; windower.text.set_bg_visibility(skill_props._name, false) end
    if not want_bg then if bg_img then bg_img:hide() end deco_hide() return end
    if themed then
        if bg_img then bg_img:hide() end
        return deco_draw(shown_reson)
    end
    deco_hide()
    if not bg_img then   -- created before any icon, so it is drawn underneath them
        local b = settings.display.bg
        bg_img = images.new({color = {alpha = b.alpha or 255, red = b.red or 0, green = b.green or 0, blue = b.blue or 0},
                             draggable = false})
    end
    local w, h = skill_props:extents()
    if not w or w <= 0 then return end
    local x0, y0 = skill_props:pos()
    local pad = settings.display.padding or 0
    bg_img:pos(x0 - pad, y0 - pad)
    bg_img:size(w + pad * 2, h + pad * 2)
    bg_img:show()
end

local exists_c = {}                                -- (2026.12.21) icon file -> it exists
local function draw_icons()
    local reson = shown_reson
    if not (settings.icons and reson and reson.icon_props and reson.disp_info and reson.disp_info ~= ''
            and skill_props:visible()) then
        return hide_icons()
    end
    if settings.display.bg.visible ~= false and not (bg_img or deco) then return hide_icons() end
    if not char_w then measure() if not char_w then return hide_icons() end end
    local x0, y0 = skill_props:pos()
    local size = math.floor(math.min(line_h, char_w * 3 - 2))
    local n, i = 0, 0
    for line in (reson.disp_info .. '\n'):gmatch('(.-)\n') do
        i = i + 1
        local entry = reson.icon_props[i]
        local prop = entry and entry.prop
        local p = plain(line)
        local at = p:find('→', 1, true)
        if entry and (entry.item_id or entry.generic) then
            local wpath = entry.item_id and item_icon_path(entry.item_id)
            wpath = wpath or (entry.generic and ICON_DIR .. entry.generic .. '.png')
            if wpath and exists_c[wpath] == nil then exists_c[wpath] = windower.file_exists(wpath) end   -- (checked once, not every frame)
            if wpath and not exists_c[wpath] then wpath = ICON_DIR .. 'ws_generic.png' end
            if wpath then
                n = n + 1
                local img = icon_pool[n]
                if not img then
                    img = images.new({draggable = false, texture = {fit = false}})
                    icon_pool[n] = img
                end
                if img:path() ~= wpath then img:path(wpath) end
                img:size(size, size)
                local lead = #p:match('^ *')                       -- the gap before the name
                local x = x0 + (math.max(lead, 3) * char_w - size) / 2
                local y = y0 + ((info.header_lines or 0) + i - 1) * line_h + math.floor((line_h - size) / 2)
                img:pos(math.floor(x), math.floor(y))
                img:show()
            end
        end
        if prop and at then
            n = n + 1
            local img = icon_pool[n]
            if not img then
                img = images.new({draggable = false, texture = {fit = false}})
                icon_pool[n] = img
            end
            local path = ICON_DIR .. prop .. '.png'
            if img:path() ~= path then img:path(path) end
            img:size(size, size)
            local col = ulen(p:sub(1, at - 1)) + 2          -- after "→ "
            local x = x0 + col * char_w + (char_w * 3 - size) / 2   -- centred in the 3-space gap
            local y = y0 + ((info.header_lines or 0) + i - 1) * line_h + math.floor((line_h - size) / 2)
            img:pos(math.floor(x), math.floor(y))
            img:show()
        end
    end
    hide_icons(n + 1)
end

windower.register_event('prerender', function()
    local ok, err = pcall(draw_bg)
    if not ok then icon_err = err end
    ok, err = pcall(draw_icons)
    if not ok then icon_err = err end
end)

-- Party only: you, your party and alliance (trusts included) and their pets. Looked up at most once a second.
local ours_at, ours_ids = -1, {}
local function ours()
    local now = os.clock()
    if now - ours_at < 1 then return ours_ids end
    ours_at, ours_ids = now, {}
    local function add(m)
        if not m then return end
        if m.id then ours_ids[m.id] = true end
        local pet = m.pet_index and m.pet_index > 0 and windower.ffxi.get_mob_by_index(m.pet_index)
        if pet and pet.id then ours_ids[pet.id] = true end
    end
    local p = windower.ffxi.get_player()
    if p then ours_ids[p.id] = true; add(windower.ffxi.get_mob_by_index(p.index)) end
    for _, m in pairs(windower.ffxi.get_party() or {}) do
        if type(m) == 'table' and m.mob then add(m.mob) end
    end
    return ours_ids
end
-- a monster claimed by someone outside your alliance
local function foreign(mob)
    return mob and mob.claim_id and mob.claim_id ~= 0 and not ours()[mob.claim_id] or false
end

-- Render loop ----------------------------------------------------------------
local visible
local next_frame = os.clock()

windower.register_event('prerender', function()
    local now = os.clock()
    if now < next_frame then return end
    next_frame = now + (settings.UpdateFrequency or 0.1)

    for k, v in pairs(resonating) do
        if k ~= 'preview' and (v.times - now + 10) < 0 then resonating[k] = nil end
    end
    if resonating.preview and (resonating.preview.times - now + 10) < 0 then resonating.preview = nil end

    local targ = windower.ffxi.get_mob_by_target('t', 'bt')
    local targ_id = targ and targ.id
    if settings.partyonly and foreign(targ) then targ_id = nil end   -- someone else's monster: nothing to show for it

    if targ and targ.hpp == 0 then
        if resonating[targ.id] then resonating[targ.id] = nil end
        if skill_props:visible() then skill_props:hide() end
        shown_reson = nil
        return
    end

    local reson = (targ_id and resonating[targ_id]) or resonating.preview
    local timer = reson and (reson.times - now) or 0

    if reson and timer > 0 then
        if not reson.closed then
            reson.disp_info = reson.disp_info or check_results(reson)
            local delay = reson.delay
            reson.timer = now < delay and '\\cs(255,0,0)Wait  %.1f\\cr':format(delay - now)
                                       or '\\cs(0,255,0)Go!   %.1f\\cr':format(timer)
        elseif settings.Show.burst[info.job] then
            reson.disp_info = ''
            reson.icon_props = nil
            reson.timer = 'Burst %d':format(timer)
        else
            if targ_id and resonating[targ_id] == reson then
                resonating[targ_id] = nil
            elseif resonating.preview == reson then
                resonating.preview = nil
            end
            return
        end
        if reson.display_name then
            reson.name = reson.display_name
        else
            reson.name = res[reson.res][reson.id].name
        end
        reson.props = reson.props or (not reson.bound and colorize(reson.active)) or ('Chainbound Lv.%d'):format(reson.bound)
        reson.elements = reson.elements or (reson.step > 1 and settings.Show.burst[info.job] and ('(%s)'):format(colorize(sc_info[reson.active[1]])) or '')
        -- the [properties] line sits centred over the list below it
        local lw = 0
        for line in ((reson.disp_info or '') .. '\n'):gmatch('(.-)\n') do
            local n = ulen(plain(line)); if n > lw then lw = n end
        end
        local head = ulen((plain('[' .. tostring(reson.props) .. '] ' .. tostring(reson.elements)):gsub(' +$', '')))
        reson.hpad = string.rep(' ', math.max(0, math.floor((lw - head) / 2)))
        skill_props:update(reson)
        skill_props:show()
        shown_reson = reson
        last_reson = reson
    elseif not visible then
        skill_props:hide()
        shown_reson = nil
    end
end)

-- Buff helpers ----------------------------------------------------------------
local function check_buff(t, i)
    if t[i] == true or t[i] - os.time() > 0 then return true end
    t[i] = nil
end

local function chain_buff(t)
    local i = t[164] and 164 or t[470] and 470
    if i and check_buff(t, i) then t[i] = nil return true end
    return t[163] and check_buff(t, 163)
end

-- Action handling -------------------------------------------------------------
local categories = S{
    'weaponskill_finish','spell_finish','job_ability','mob_tp_finish','avatar_tp_finish','job_ability_unblinkable',
}

local function apply_preview(resource, action_id, properties, delay, step, closed, bound, display_name)
    local clock = os.clock()
    resonating.preview = {
        res=resource, id=action_id, active=properties, delay=clock+delay, times=clock+delay+8-step,
        step=step, closed=closed, bound=bound, display_name=display_name, t0=clock,
    }
    next_frame = clock
end

local function apply_properties(target, resource, action_id, properties, delay, step, closed, bound, display_name)
    local clock = os.clock()
    resonating[target] = {
        res=resource, id=action_id, active=properties, delay=clock+delay, times=clock+delay+8-step,
        step=step, closed=closed, bound=bound, display_name=display_name, t0=clock,
    }
end

local function action_handler(act)
    local actionpacket = ActionPacket.new(act)
    local category = actionpacket:get_category_string()
    if not categories:contains(category) or act.param == 0 then return end

    local actor   = actionpacket:get_id()
    if settings.partyonly and not ours()[actor] then return end    -- someone else's weapon skill or spell
    local target  = actionpacket:get_targets()()
    local action  = target:get_actions()()
    local msg_id  = action:get_message_id()
    local add_eff = action:get_add_effect()
    local param, resource, action_id, interruption, conclusion = action:get_spell()
    local ability = skills[resource] and skills[resource][action_id]

    if add_eff and conclusion and SKILLCHAIN_IDS:contains(add_eff.message_id) then
        local skillchain = add_eff.animation:ucfirst()
        local level = sc_info[skillchain].lvl
        local reson = resonating[target.id]
        local delay = ability and ability.delay or 3
        local step = (reson and reson.step or 1) + 1
        if level == 3 and reson and ability then
            level = select(1, check_props(reson.active, aeonic_prop(ability, actor)))
        end
        local closed = step > 5 or level == 4
        apply_properties(target.id, resource, action_id, {skillchain}, delay, step, closed)

    elseif ability and (MESSAGE_IDS:contains(msg_id) or (msg_id == 2 and buffs[actor] and chain_buff(buffs[actor]))) then
        apply_properties(target.id, resource, action_id, aeonic_prop(ability, actor), ability.delay or 3, 1)

    elseif msg_id == 529 then
        apply_properties(target.id, resource, action_id, chainbound[param], 2, 1, false, param)

    elseif msg_id == 100 and BUFF_DUR[param] then
        buffs[actor] = buffs[actor] or {}
        buffs[actor][param] = BUFF_DUR[param] + os.time()
    end
end
ActionPacket.open_listener(action_handler)

-- Network hooks ---------------------------------------------------------------
windower.register_event('incoming chunk', function(id, data)
    if id == 0x29 and data:unpack('H', 25) == 206 and data:unpack('I', 9) == info.player then
        -- buff loss
        local lost = data:unpack('H', 13)
        if buffs[info.player] then buffs[info.player][lost] = nil end
        if lost >= 270 and lost <= 272 then invalidate_disp_info() end

    elseif id == 0x50 and data:byte(6) == 0 then
        info.main_weapon = data:byte(5)
        info.main_bag = data:byte(7)
        update_weapon()

    elseif id == 0x50 and data:byte(6) == 2 then
        info.range = data:byte(5)
        info.range_bag = data:byte(7)
        update_weapon()

    elseif id == 0x63 and data:byte(5) == 9 then
        local set_buff = {}
        for n=1,32 do
            local buff = data:unpack('H', n*2+7)
            if BUFF_DUR[buff] or (buff > 269 and buff < 273) then set_buff[buff] = true end
        end
        buffs[info.player] = set_buff
        -- AM presence may have changed. Force a redraw.
        invalidate_disp_info()
    end
end)

-- Input parsing helpers -------------------------------------------------------
local function _norm(s) return (s or ''):lower():gsub('[%s%p]+','') end
local function _auto(s) return (s and s ~= '' and windower and windower.convert_auto_trans) and windower.convert_auto_trans(s) or s end
local function _unwrap_token(s)
    if not s then return s end
    s = s:match('^%s*(.-)%s*$') or s
    local first,last = s:sub(1,1), s:sub(-1)
    local pairs = {['\"']='\"', ['{']='}', ['[']=']', ['<']='>'}
    if pairs[first] and last == pairs[first] then return s:sub(2, -2) end
    return s
end
-- Skillchain names can be shortened: frag, grav, trans, dist, lique... Any unique start
-- of at least 3 letters works (dark/light/rad/umbra too). Returns the full name or nil.
local function _find_sc(s)
    if not s or s == '' then return nil end
    local n = _norm(_auto(_unwrap_token(s)))
    if n == '' then return nil end
    local hit, count = nil, 0
    for sc_name in pairs(sc_info) do
        local full = _norm(_auto(sc_name))
        if full == n then return sc_name end
        if #n >= 3 and full:sub(1, #n) == n then hit, count = sc_name, count + 1 end
    end
    return count == 1 and hit or nil
end
local function _is_sc_name(s) return _find_sc(s) ~= nil end
local function _parse_ws_sc_from_string(str)
    if not str or str == '' then return nil, nil end
    local s = _auto(str)
    local segs = {}
    for w in s:gmatch('"([^"]+)"') do segs[#segs+1] = w end
    for w in s:gmatch('{([^}]+)}') do segs[#segs+1] = w end
    if #segs >= 2 then
        if _is_sc_name(segs[1]) and not _is_sc_name(segs[2]) then return segs[2], segs[1]
        elseif _is_sc_name(segs[2]) and not _is_sc_name(segs[1]) then return segs[1], segs[2]
        else return segs[1], segs[2] end
    elseif #segs == 1 then
        return segs[1], nil
    end
    local toks = {}
    for token in s:gmatch('%S+') do toks[#toks+1] = token end
    if #toks == 0 then return nil, nil end
    if #toks == 1 then return _unwrap_token(toks[1]), nil end
    local first = _unwrap_token(toks[1])
    local last  = _unwrap_token(toks[#toks])
    if _is_sc_name(first) and not _is_sc_name(last) then
        return table.concat(toks, ' ', 2), first
    elseif _is_sc_name(last) and not _is_sc_name(first) then
        return table.concat(toks, ' ', 1, #toks-1), last
    else
        return table.concat(toks, ' '), nil
    end
end

-- Simulation (targetless) -----------------------------------------------------
-- Searches weapon skills and blue magic. kind: nil = both, 'ws' or 'spell' = only that.
local function is_blue(id) local r = res.spells[id] return r and r.type == 'BlueMagic' end

local function find_action(q, kind)
    local qn, ql = _norm(q), q:lower()
    local best_score, best_res, best_id = -1, nil, nil
    local function scan(resource, catalog, filter)
        for id, _ in pairs(catalog or {}) do
            local r = res[resource][id]
            if r and r.name and (not filter or filter(id)) then
                local name = _auto(r.name)
                local nl, nn = name:lower(), _norm(name)
                local score = (nl == ql and 3000) or (nn == qn and 2000)
                           or (nl:find(ql, 1, true) and 1000) or (nn:find(qn, 1, true) and 900) or -1
                -- shorter names win among partial matches ("Savage" -> Savage Blade)
                if score >= 0 and score < 2000 then score = score - #name end
                if score > best_score then best_score, best_res, best_id = score, resource, id end
            end
        end
    end
    local idq = tonumber(q)
    if idq then
        if kind ~= 'spell' and skills.weapon_skills[idq] then return 'weapon_skills', idq end
        if kind ~= 'ws' and skills.spells[idq] and is_blue(idq) then return 'spells', idq end
    end
    if kind ~= 'spell' then scan('weapon_skills', skills.weapon_skills) end
    if kind ~= 'ws' then
        local ws_score = best_score
        local prev_res, prev_id = best_res, best_id
        best_score = -1
        scan('spells', skills.spells, is_blue)
        -- on a tie the weapon skill wins unless spells were asked for
        if prev_res and ws_score >= best_score then best_score, best_res, best_id = ws_score, prev_res, prev_id end
    end
    if best_res then return best_res, best_id end
end

local function list_blue_spells()
    local set = windower.ffxi.get_mjob_data() and windower.ffxi.get_mjob_data().spells
    local lines = {}
    if set and info.job == 'BLU' then
        for _, id in pairs(set) do
            local a = skills.spells[id]
            if a and res.spells[id] then
                lines[#lines+1] = ('  %s: %s'):format(res.spells[id].name, table.concat(a.skillchain, ', '))
            end
        end
    end
    table.sort(lines)
    if #lines == 0 then
        windower.add_to_chat(207, ('%s: no set blue magic with skillchain properties (BLU main only). You can still test any spell: //sc test spell "Sinker Drill"'):format(_addon.name))
    else
        windower.add_to_chat(207, ('%s: your set blue magic with skillchain properties:'):format(_addon.name))
        for _, l in ipairs(lines) do windower.add_to_chat(207, l) end
    end
end

local function simulate_ws_on_self(ws_query, prior_sc, kind)
    if not windower.ffxi.get_info().logged_in then return end
    ws_query = _unwrap_token(_auto(ws_query or ''))
    prior_sc = _unwrap_token(_auto(prior_sc or ''))

    if (not prior_sc or prior_sc == '') and (ws_query and ws_query ~= '') and _is_sc_name(ws_query) then
        prior_sc = ws_query ws_query = ''
    end

    local resource, act_id
    if ws_query and ws_query ~= '' then
        resource, act_id = find_action(ws_query:match('^%s*(.-)%s*$'), kind)
        if not resource then
            windower.add_to_chat(207, ('%s: no %s matches "%s".'):format(_addon.name,
                kind == 'spell' and 'blue magic spell' or kind == 'ws' and 'weapon skill' or 'weapon skill or blue magic spell', ws_query))
            return
        end
    elseif not prior_sc or prior_sc == '' then
        if kind == 'spell' then list_blue_spells() return end
        local ids = {}
        for id in pairs(skills.weapon_skills or {}) do ids[#ids+1] = id end
        table.sort(ids)
        resource, act_id = 'weapon_skills', ids[1]
    end

    local ability = resource and skills[resource][act_id]
    local props, step, display_name
    if prior_sc and prior_sc ~= '' then
        local found = _find_sc(prior_sc)
        if not found then
            windower.add_to_chat(207, ('%s: unknown skillchain "%s". Valid examples: %s'):format(_addon.name, prior_sc, table.concat(skillchains, ', ')))
            return
        end
        props = {found}
        step = 2
        if not ability then
            -- skillchain only: label the preview with the skillchain name
            resource, act_id = 'weapon_skills', next(skills.weapon_skills)
            ability = skills.weapon_skills[act_id]
            display_name = ('[Prior SC] %s'):format(found)
        end
    else
        props = aeonic_prop(ability, info.player)
        step = 1
    end

    if resource == 'spells' then
        windower.add_to_chat(207, ('%s: testing blue magic %s (%s)%s'):format(_addon.name, res.spells[act_id].name,
            table.concat(ability.skillchain, ', '), info.job == 'BLU' and '' or ' - follow-up spells only list on BLU main'))
    end
    apply_preview(resource, act_id, props, ability.delay or 3, step, nil, nil, display_name)
end

-- Setting profiles ------------------------------------------------------------
-- //sc profile save <name>         save this character's settings as a profile
-- //sc profile load <name> [all]   load it here, or on every character (box positions are kept)
-- //sc profile list | delete <name>
-- Profiles are plain files in data/profiles/. Each character still writes only its own
-- settings file, so loading on all six at once never touches a shared file.
local PROFILE_DIR = windower.addon_path .. 'data/profiles/'
local SET_MT = getmetatable(S{})
local function prof_name(n) return n and n:lower():gsub('[^%w_%-]', '') or '' end
local function serialize(v, ind, skip)
    ind = ind or ''
    if type(v) == 'table' then
        if getmetatable(v) == SET_MT then
            local items = {}
            for k in pairs(v) do items[#items+1] = ('%q'):format(tostring(k)) end
            table.sort(items)
            return 'S{' .. table.concat(items, ',') .. '}'
        end
        local keys = {}
        for k, x in pairs(v) do
            if type(k) == 'string' and type(x) ~= 'function' and not (skip and skip[k]) then keys[#keys+1] = k end
        end
        table.sort(keys)
        local out = {'{'}
        for _, k in ipairs(keys) do
            out[#out+1] = ('%s    [%q] = %s,'):format(ind, k, serialize(v[k], ind .. '    '))
        end
        out[#out+1] = ind .. '}'
        return table.concat(out, '\n')
    elseif type(v) == 'string' then return ('%q'):format(v)
    else return tostring(v) end
end
local function apply_profile(dst, src)
    for k, x in pairs(src) do
        if type(x) == 'table' and getmetatable(x) ~= SET_MT and type(dst[k]) == 'table' and getmetatable(dst[k]) ~= SET_MT then
            apply_profile(dst[k], x)
        else
            dst[k] = x
        end
    end
end
local function profile_path(name) return PROFILE_DIR .. name .. '.lua' end
local function read_profile(name)
    local f = io.open(profile_path(name), 'r')
    if not f then return nil end
    local body = f:read('*a'); f:close()
    local fn = loadstring(body)
    if not fn then return nil end
    setfenv(fn, {S = S})
    local ok, t = pcall(fn)
    return ok and type(t) == 'table' and t or nil
end
local function profile_save(name)
    if not windower.dir_exists(PROFILE_DIR) then windower.create_dir(PROFILE_DIR) end
    -- the box position stays per character, everything else goes in the profile
    local display = {}
    for k, v in pairs(settings.display or {}) do if k ~= 'pos' then display[k] = v end end
    local snap = {}
    for k, v in pairs(settings) do if k ~= 'display' and type(v) ~= 'function' then snap[k] = v end end
    snap.display = display
    local f = io.open(profile_path(name), 'w')
    if not f then return false end
    f:write('-- Skillchains settings profile\nreturn ' .. serialize(snap) .. '\n'); f:close()
    return true
end
local function profile_load(name, quiet)
    local t = read_profile(name)
    if not t then
        if not quiet then windower.add_to_chat(207, ('%s: no profile named "%s". //sc profile list'):format(_addon.name, name)) end
        return false
    end
    if t.display then t.display.pos = nil end
    apply_profile(settings, t)
    config.save(settings)
    config.reload(settings)
    windower.add_to_chat(207, ('%s: loaded profile "%s".'):format(_addon.name, name))
    return true
end
local function profile_list()
    local names = {}
    for _, f in ipairs(windower.get_dir(PROFILE_DIR) or {}) do
        local n = f:match('^(.+)%.lua$'); if n then names[#names+1] = n end
    end
    table.sort(names)
    windower.add_to_chat(207, ('%s: profiles: %s'):format(_addon.name, #names > 0 and table.concat(names, ', ') or '(none yet - //sc profile save <name>)'))
end
windower.register_event('ipc message', function(msg)
    local name = msg and msg:match('^skillchains:profile:load:(.+)$')
    if name then profile_load(name, true) end
end)

-- Commands -------------------------------------------------------------------
-- text size: the display's font; the icons, background and theme follow it (they're measured from the text)
local function set_text_size(n)
    n = math.max(8, math.min(30, math.floor(n)))
    if n == settings.display.text.size then return n end
    settings.display.text.size = n
    skill_props:size(n)
    if probe then probe:destroy(); probe = nil end
    char_w, line_h, measure_tries = nil, nil, 0
    config.save(settings)
    return n
end

-- Ctrl + mouse wheel over the display resizes it (1 point a notch, same as //sc size); a plain wheel
-- still zooms the camera. Each game window only sees its own mouse and keyboard.
local ctrl_down = false
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then ctrl_down = down end
end)
windower.register_event('mouse', function(type, x, y, delta, blocked)
    if blocked or type ~= 10 or not ctrl_down or not skill_props:visible() or not skill_props:hover(x, y) then return end
    set_text_size(settings.display.text.size + (delta > 0 and 1 or -1))
    return true
end)

windower.register_event('addon command', function(cmd, ...)
    if require('updatecheck').command(cmd, ...) then return end
    if require('retire').command(cmd, ...) then return end
    cmd = cmd and cmd:lower()
    local args = {...}

    if cmd == 'size' then
        local n = tonumber(args[1])
        if n then set_text_size(n) end
        windower.add_to_chat(207, ('%s: text size %d  (//sc size <8-30>, or hold Ctrl and scroll the wheel over the display)'):format(_addon.name, settings.display.text.size))
        return
    end

    if cmd == 'center' or cmd == 'centre' then
        -- puts the box back in the middle of the screen (e.g. after it ended up off screen)
        local ws = windower.get_windower_settings()
        local w, h = skill_props:extents()
        if not w or w < 10 then w, h = 300, 120 end
        local x, y = math.floor((ws.ui_x_res - w) / 2), math.floor((ws.ui_y_res - h) / 2)
        skill_props:pos(x, y)
        settings.display.pos.x, settings.display.pos.y = x, y
        config.save(settings)
        visible = true
        if not skill_props:visible() then
            skill_props:update({disp_info='     --- SkillChains ---\n\n\n\nClick and drag to move display.\n//sc move to hide this.'})
            skill_props:show()
        end
        windower.add_to_chat(207, ('%s: box moved to the middle of the screen (%d, %d). Drag it where you want; //sc move hides the preview.'):format(_addon.name, x, y))
        return
    end

    if cmd == 'move' then
        visible = not visible
        if visible and not skill_props:visible() then
            skill_props:update({disp_info='     --- SkillChains ---\n\n\n\nClick and drag to move display.'})
            skill_props:show()
        elseif not visible then
            skill_props:hide()
        end

    elseif cmd == 'save' then
        local arg = ... and ...:lower() == 'all' and 'all'
        config.save(settings, arg)
        windower.add_to_chat(207, ('%s: settings saved to %s character%s.'):format(_addon.name, arg or 'current', arg and 's' or ''))

    elseif cmd == 'colors' then
        local a = args[1] and args[1]:lower() or ''
        if a == 'on' then settings.color = true
        elseif a == 'off' then settings.color = false
        else settings.color = not settings.color end
        config.save(settings)
        config.reload(settings)
        windower.add_to_chat(207, ('%s: color %s'):format(_addon.name, settings.color and 'on' or 'off'))

    elseif cmd == 'fx' then
        -- //sc fx [on|off] | //sc fx size <n> | //sc fx width <n> | //sc fx height <n> | //sc fx reset
        settings.fx = settings.fx or {show = true, width = 1, height = 1}
        local fx = settings.fx
        local a, n = args[1] and args[1]:lower(), tonumber(args[2])
        local function clamp(v) return math.max(0.2, math.min(4, v)) end
        if a == 'on' or a == 'off' then fx.show = (a == 'on')
        elseif a == 'size' and n then fx.width, fx.height = clamp(n), clamp(n)
        elseif a == 'width' and n then fx.width = clamp(n)
        elseif a == 'height' and n then fx.height = clamp(n)
        elseif a == 'bigger' then fx.width, fx.height = clamp((fx.width or 1) * 1.1), clamp((fx.height or 1) * 1.1)
        elseif a == 'smaller' then fx.width, fx.height = clamp((fx.width or 1) / 1.1), clamp((fx.height or 1) / 1.1)
        elseif a == 'style' and (args[2] == 'simple' or args[2] == 'elements') then fx.style = args[2]
        elseif a == 'simple' or a == 'elements' then fx.style = a
        elseif a == 'reset' then fx.show, fx.width, fx.height, fx.style = true, 1, 1, 'elements'
        elseif a then
            windower.add_to_chat(207, ('%s: //sc fx on|off | style simple|elements | size <n> | width <n> | height <n> | bigger | smaller | reset  (1 = default size)'):format(_addon.name))
            return
        end
        config.save(settings)
        windower.add_to_chat(207, ('%s: effect %s, style %s, width x%.2f, height x%.2f'):format(_addon.name,
            fx.show ~= false and 'on' or 'off', fx.style or 'elements', fx.width or 1, fx.height or 1))

    elseif default.Show[cmd] then
        if not default.Show[cmd][info.job] then return error(('unable to set %s on %s.'):format(cmd, info.job)) end
        local key = settings.Show[cmd][info.job]
        if not key then settings.Show[cmd]:add(info.job) else settings.Show[cmd]:remove(info.job) end
        config.save(settings)
        config.reload(settings)
        windower.add_to_chat(207, ('%s: %s info will no%s be displayed on %s.'):format(_addon.name, cmd, key and ' longer' or 'w', info.job))

    elseif type(default[cmd]) == 'boolean' then
        settings[cmd] = not settings[cmd]
        if cmd == 'partyonly' then
            config.save(settings)
            windower.add_to_chat(207, ('%s: %s'):format(_addon.name, settings.partyonly
                and 'only your party and alliance\'s weapon skills and spells count, and monsters claimed by others show nothing.'
                or 'everyone\'s weapon skills and spells count again, on any monster.'))
            return
        end
        if cmd == 'icons' then invalidate_disp_info(); for _, r in pairs(resonating) do if type(r) == 'table' then r.icon_props = nil end end end
        windower.add_to_chat(207, ('%s: %s %s'):format(_addon.name, cmd, settings[cmd] and 'on' or 'off'))

    elseif cmd == 'icondebug' then
        local r = shown_reson or last_reson
        local ws_n = 0
        if r and r.icon_props then for _, e in pairs(r.icon_props) do if e.item_id then ws_n = ws_n + 1 end end end
        windower.add_to_chat(207, ('%s weapon: %s | last error: %s'):format(_addon.name, tostring(weapon_note), tostring(icon_err)))
        windower.add_to_chat(207, ('%s last list: %s lines, %d with weapon icons, extractor=%s, icon table=%s'):format(_addon.name,
            tostring(r and r.icon_props and #r.icon_props), ws_n, tostring(icon_ok), tostring(wsi_ok)))
        windower.add_to_chat(207, ('%s icons: on=%s shown=%s props=%s char=%s line=%s header=%s err=%s'):format(_addon.name,
            tostring(settings.icons), tostring(shown_reson ~= nil),
            tostring(shown_reson and shown_reson.icon_props and #shown_reson.icon_props),
            tostring(char_w), tostring(line_h), tostring(info.header_lines), tostring(icon_err)))

    elseif cmd == 'profile' or cmd == 'profiles' then
        local a, name = args[1] and args[1]:lower(), prof_name(args[2])
        local everyone = args[3] and args[3]:lower() == 'all'
        if a == 'save' and name ~= '' then
            if profile_save(name) then
                windower.add_to_chat(207, ('%s: saved profile "%s". Load it on every character with //sc profile load %s all'):format(_addon.name, name, name))
                if everyone then windower.send_ipc_message('skillchains:profile:load:' .. name) end
            else
                windower.add_to_chat(207, ('%s: could not write the profile file.'):format(_addon.name))
            end
        elseif a == 'load' and name ~= '' then
            if profile_load(name) and everyone then
                windower.send_ipc_message('skillchains:profile:load:' .. name)
                windower.add_to_chat(207, ('%s: sent "%s" to your other characters.'):format(_addon.name, name))
            end
        elseif a == 'delete' and name ~= '' then
            local ok = os.remove(profile_path(name))
            windower.add_to_chat(207, ('%s: %s profile "%s".'):format(_addon.name, ok and 'deleted' or 'could not find', name))
        elseif a == 'list' or not a then
            profile_list()
        else
            windower.add_to_chat(207, ('%s: //sc profile save <name> [all] | load <name> [all] | list | delete <name>'):format(_addon.name))
        end

    elseif cmd == 'test' or cmd == 'simulate' then
        local kind
        local first = args[1] and args[1]:lower()
        if first == 'spell' or first == 'spells' or first == 'blu' or first == 'blue' then kind = 'spell' table.remove(args, 1)
        elseif first == 'ws' then kind = 'ws' table.remove(args, 1) end
        local raw = table.concat(args, ' ')
        local ws, sc = _parse_ws_sc_from_string(raw or '')
        simulate_ws_on_self(ws, sc, kind)

    else
        windower.add_to_chat(207, ('%s: valid commands [save | move | partyonly | center | test | simulate | burst | weapon | spell | pet | props | step | timer | colors (on|off|toggle) | aeonic | icons | theme | fx]\nUsage:\n  sc test "weaponskill"\n  sc test "skillchain"\n  sc test "weaponskill" "skillchain"\nExamples:\n  sc test "Savage Blade"\n  sc test "Fragmentation"   (or just: sc test frag)\n  sc test {Savage Blade} {Fragmentation}\n  sc test spell "Sinker Drill"\n  sc test spell {Sinker Drill} {Distortion}\n  sc test spell   (lists your set blue magic)'):format(_addon.name))
    end
end)

-- Minor hooks ----------------------------------------------------------------
windower.register_event('incoming text', function(original, modified, mode)
    -- Reserved for users who wire EvaluateText/EvaluateChat. No default behavior.
    -- Leave untouched to avoid unintended triggers in release builds.
end)

windower.register_event('job change', function(job, lvl)
    local j = res.jobs:with('id', job).english_short
    if j ~= info.job then
        info.job = j
        config.reload(settings)
    end
end)

windower.register_event('zone change', function()
    resonating = {}
end)

windower.register_event('load', function()
    if windower.ffxi.get_info().logged_in then
        local equip = windower.ffxi.get_items('equipment')
        info.main_weapon = equip.main
        info.main_bag = equip.main_bag
        info.range = equip.range
        info.range_bag = equip.range_bag
        update_weapon()
        buffs[info.player] = {}
    end
end)

windower.register_event('unload', function()
    if check_weapon then coroutine.close(check_weapon) end
    for _, img in ipairs(icon_pool) do img:destroy() end
    if bg_img then bg_img:destroy() end
    deco_each(function(img) img:destroy() end)
    if probe then probe:destroy() end
end)

-- Loaded before login (e.g. from init at game start): switch to this
-- character's own settings file by reloading once the character is known.
windower.register_event('login', function()
    if not per_char_settings then windower.send_command('wait 2; lua r skillchainsplus') end
end)

windower.register_event('logout', function()
    if check_weapon then coroutine.close(check_weapon) end
    check_weapon = nil
    info = {}
    resonating = {}
    buffs = {}
end)

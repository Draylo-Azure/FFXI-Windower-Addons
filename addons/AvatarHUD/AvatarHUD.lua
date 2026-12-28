--[[
    AvatarHUD - your avatar, its pact timers and your Summoner gear modes, for Windower 4.
    Copyright (c) 2026, Draylo. Pet packet handling and pictures from SMN-HUD, Copyright (c) 2025, Nalfey of Asura
    (BSD 3-Clause; the full notice is in LICENSE.txt).

      * the avatar (or spirit) that is out, doing what your real avatar does, or as a still picture (click it to swap), its HP and TP, and a warning when its HP is low
      * Blood Pact: Rage and Ward timers
      * which pact is running, which one is waiting, and what the 1-hour mode is doing
      * with none out: a small row of icons to summon one with a click, and a spirit at the end for Elemental Siphon
        (right-click it: a column, a circle, a half square... and its size). The one you pick grows over a summoning circle until it's out
      * Avatar's Favor: the button in the upper corner of the picture; point at it for what it gives now
      * a frame of fire, ice, darkness... round the whole panel, in the manner of the avatar that is out
      * a banner round its name: fire for Ifrit, ice for Shiva, a void for Atomos...
      * when DressUpPlus shows it as a monster, that monster is in the picture too, drawn from the game's files as it goes
      * scroll over its picture to zoom in and out, drag it with the right button to move it; remembered for each avatar and monster
      * right-click its picture to release it or change to another one; Odin and Alexander (with your 1HR) and Atomos: click twice
      * Elemental Siphon: the button in the corner of the picture; Release in the upper left corner (click, then click again)
      * a favorite Rage and Ward for each avatar, next to its name: click to use it, right-click to pick another one, its
        target, and whether it waits for the timer or goes off by itself
      * buttons for the gear modes of the SMN gearswap: click one to change it; right-click 1HR to pick the pact Astral Conduit spams
      * drag it anywhere any time; Ctrl + mouse wheel over it resizes it; 31 colour themes
      * settings are kept per character (data/<name>.lua); each game window only acts for its own character

    //avh theme <name>|next|prev     //avh size <0.5-3>    //avh always     (stay on screen without an avatar)
    //avh animated  (moving avatar or still picture; a click on the avatar does the same)
    //avh favorites (show/hide them)  //avh layout a|b (two of each: half-height buttons, or full size and a taller panel)  //avh window right|left|down|up (where the avatar sits)
    //avh row (show/hide the row of icons)  //avh row <layout>, e.g. 2 or 3 for that many rows  (right-click an icon: turn the line there)  //avh favor
    //avh banner (show/hide it)  //avh glow (the glowing frame round the panel)  //avh back (bats, moon, dice or ruby behind some avatars)
    //avh zoom <1-4>|off  (the picture of the one that is out; or scroll over it, without Ctrl: closer to where the mouse is)
    //avh monsters (DressUpPlus's monsters in the picture, or always the avatar)  //avh look (what it sees, for when that goes wrong)
    //avh summon <avatar>  //avh release  //avh siphon
    //avh rage|rage2|ward|ward2 <pact>|none  (the favorites of the avatar that is out)
    //avh buttons  (show/hide them)  //avh warn <0-99>     //avh demo       //avh reset
    //avh updates  (look for a new version now; //avh updates off: don't tell me)
]]
_addon.name = 'AvatarHUD'
_addon.version = '1.26.2'
_addon.author = 'Draylo (parts from SMN-HUD by Nalfey)'
_addon.commands = {'avatarhud', 'avh'}

pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off avatarhud: Windower draws them)
FRONT = (function() local E = package.loaded.easel; return type(E) == 'table' and E.layer and E.layer() or nil end)()      -- (what's made with it lies over the rest; nil when Windower draws)
function OVER(f, ...) if FRONT then return FRONT(f, ...) end return f(...) end
local texts = require('texts')
local images = require('images')
local packets = require('packets')
local themes = require('themes')
require('updatecheck')                          -- says when a newer version is out (//avh updates off: don't)
local FRAMES = require('anims')
local ICONPACK = require('iconpack')                   -- where each avatar picture (no background) sits in icons/a.pack                         -- where each animation frame sits in anim/*.pack
for k, v in pairs(require('banners')) do FRAMES[k] = v end

local PACTS = require('pacts')                          -- every avatar's blood pacts

local DATA = windower.addon_path .. 'data/'
local ART = windower.addon_path .. 'images/'
local ICONS = windower.addon_path .. 'icons/'            -- the game's pact icons, from the XIPivot "Icons" pack
local RAGE, WARD = 173, 174                             -- recast numbers
local CONDUIT = 504                                     -- buff

local defaults = {zoom = '', row_gap = 'normal', row_fade = 1, row_at = 0.5, row_round = false, row_frame = '', x = 400, y = 300, size = 1, theme = 'slate', font = 'Consolas', always = false, buttons = true, warn = 25, animated = true, favorites = true, auto = true, layout = 'b', monsters = true, banner = true, back = true, glow = true, row = true, row_x = -1, row_y = -1, row_size = 1, row_shape = 'row', row_bends = '', row_pulse = true, row_reverse = false, shape = 'right', fen_moon = 'full', pick_x = 300, pick_y = 150, pick_size = 1}
-- the icon pictures each avatar can have, in groups of angles: {code, name, how many}. Portraits A/B/C/H (3 angles), close-ups hA.. (7 angles), or the game's own
local ICONSETS = {Ifrit = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}, Shiva = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}, Garuda = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}, Titan = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}, Ramuh = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}, Leviathan = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}, Fenrir = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"H", "Portrait: Howl", 6}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}, {"hJ", "Close-up: howl", 7}}, Carbuncle = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}, CaitSith = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}, Diabolos = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}, Odin = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: cast start", 7}, {"hF", "Close-up: casting", 7}, {"hG", "Close-up: cast end", 7}}, Alexander = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}}, Atomos = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"C", "Portrait: Casting", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: cast start", 7}, {"hF", "Close-up: casting", 7}, {"hG", "Close-up: cast end", 7}}, Siren = {{"A", "Portrait: Standing", 3}, {"B", "Portrait: Battle", 3}, {"hA", "Close-up: standing", 7}, {"hB", "Close-up: standing 2", 7}, {"hC", "Close-up: battle", 7}, {"hD", "Close-up: battle 2", 7}, {"hE", "Close-up: attack 1", 7}, {"hF", "Close-up: attack 2", 7}, {"hG", "Close-up: attack 3", 7}, {"hH", "Close-up: cast start", 7}, {"hI", "Close-up: casting", 7}}}
for avatar, pick in pairs{Carbuncle = "B1", CaitSith = "B1", Diabolos = "C2", Odin = "A1", Alexander = "A1", Atomos = "B2", Siren = "classic", Ifrit = "C1", Shiva = "B2", Garuda = "C2", Titan = "C1", Ramuh = "A2", Leviathan = "A1", Fenrir = "H5"} do defaults['icon_' .. avatar] = pick; defaults['fit_' .. avatar] = '' end
-- favorite pacts to begin with (Rage, Ward, second Rage, second Ward); each avatar's own are kept as rage_<avatar>, ward2_<avatar>...
for avatar, l in pairs{Carbuncle = {'Holy Mist', 'Healing Ruby II', 'Meteorite', 'Pacifying Ruby'}, Fenrir = {'Eclipse Bite', 'Ecliptic Growl', 'Impact', 'Heavenward Howl'}, Ifrit = {'Flaming Crush', 'Crimson Howl', 'Conflag Strike', 'Inferno Howl'},
    Titan = {'Crag Throw', 'Earthen Armor', 'Mountain Buster', 'Earthen Ward'}, Leviathan = {'Spinning Dive', 'Soothing Current', 'Grand Fall', 'Spring Water'}, Garuda = {'Predator Claws', 'Hastega II', 'Wind Blade', 'Whispering Wind'},
    Shiva = {'Rush', 'Crystal Blessing', 'Heavenly Strike', 'Frost Armor'}, Ramuh = {'Volt Strike', 'Rolling Thunder', 'Thunderstorm', 'Lightning Armor'}, Diabolos = {'Blindside', 'Noctoshield', 'Night Terror', 'Dream Shroud'},
    CaitSith = {'Regal Gash', 'Mewing Lullaby', 'Regal Scratch', 'Raise II'}, Siren = {'Hysteric Assault', 'Katabatic Blades', "Tornado II", "Wind's Blessing"}, Odin = {'Zantetsuken'},
    Alexander = {'Perfect Defense'}, Atomos = {'Deconstruction'}} do
    defaults['spam_' .. avatar] = ''                    -- the pact the 1HR button spams (empty: the gearswap's own)
    for i, kind in ipairs{'rage', 'ward', 'rage2', 'ward2'} do
        local k = '_' .. kind .. '_' .. avatar
        defaults[kind .. '_' .. avatar] = l[i] or 'none'
        defaults['on' .. k], defaults['when' .. k], defaults['tp' .. k], defaults['hp' .. k] = 'auto', 'click', 0, 'any'    -- target, when, and only with this TP / enemy HP
    end
end
local SLOTS = {'rage', 'ward', 'rage2', 'ward2'}          -- the favorite buttons
local function family(kind) return kind:sub(1, 4) end    -- rage2 -> rage
local function kind_name(kind) return (family(kind) == 'rage' and 'Rage' or 'Ward') .. (#kind > 4 and ' 2' or '') end
local st, me = nil, nil                                 -- this character's settings and name
local S = {                                             -- what is going on
    job = false, name = nil, hpp = 0, tp = 0, rage = 0, ward = 0, rage_max = 45, ward_max = 45,
    zoning = false, cutscene = false, gs = nil, conduit_end = nil, demo = false,
}

local function msg(t) windower.add_to_chat(207, '[AvatarHUD] ' .. t) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

----------------------------------------------------------------------------- settings, one file per character
local function save()
    if not st or not me then return end
    local keys, out = {}, {'return {\n'}
    for k in pairs(defaults) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        if st[k] ~= defaults[k] or (not k:find('_') or k:find('^row_')) then
        out[#out + 1] = ('    [%q] = %s,\n'):format(k, type(st[k]) == 'string' and ('%q'):format(st[k]) or tostring(st[k]))
        end
    end
    out[#out + 1] = '}\n'
    local file, tmp = DATA .. me .. '.lua', DATA .. me .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then return end
    f:write(table.concat(out))
    f:close()
    os.remove(file)
    os.rename(tmp, file)
end
local function load_settings()
    st = {}
    local fn = loadfile(DATA .. me .. '.lua')
    local ok, t = false, nil
    if fn then ok, t = pcall(fn) end
    for k, v in pairs(defaults) do
        local got = ok and type(t) == 'table' and t[k]
        st[k] = type(got) == type(v) and got or v
        if type(v) == 'boolean' and ok and type(t) == 'table' and type(t[k]) == 'boolean' then st[k] = t[k] end
    end
    if not themes.list[st.theme] then st.theme = 'slate' end
    st.size = clamp(st.size, 0.5, 3)
    st.row_size = clamp(st.row_size, 0.5, 3)
    if not fn then save() end                           -- so //adm sync has a file to copy into
end

----------------------------------------------------------------------------- drawing
-- Telling Windower something it already knows still costs time, so every piece remembers what it was last told.
local all = {}
local ui, geo = nil, nil                                -- the pieces, and where the panel is
-- A picture needs a moment to load, and until then Windower draws a white box: so it's only shown a few refreshes after it got its file.
local FRESH = {n = 0, list = {}}
function FRESH.tick()
    FRESH.n = FRESH.n + 1
    for i = #FRESH.list, 1, -1 do
        local w = FRESH.list[i]
        if not w.was.vis then w.was.waits = nil; table.remove(FRESH.list, i)
        elseif FRESH.ready(w.was) then w.was.waits = nil; table.remove(FRESH.list, i); pcall(w.o.show, w.o) end        -- (it may be gone by now)
    end
end
function FRESH.ready(was) return not was.since or FRESH.n - was.since >= 3 and os.clock() - was.at >= 0.05 end
local function quick(o, apart)
    local was = {}
    local function wait()
        if not was.waits then was.waits = true; FRESH.list[#FRESH.list + 1] = {o = o, was = was} end
    end
    local function set(name, a, b, c)
        local key = tostring(a) .. ',' .. tostring(b) .. ',' .. tostring(c)
        if was[name] == key then return end
        was[name] = key
        o[name](o, a, b, c)
        return true
    end
    local q = {o = o}
    function q.set(name, a, b, c)
        local new = set(name, a, b, c)
        if new and name == 'path' then
            was.since, was.at = FRESH.n, os.clock()
            if was.vis and not was.waits then o:hide(); wait() end
        end
        return new
    end
    function q.ready() return FRESH.ready(was) end
    function q.show(on)
        if was.vis == on then return end
        was.vis = on
        if on then if FRESH.ready(was) then o:show() else wait() end else o:hide() end
    end
    if not apart then all[#all + 1] = q end
    return q
end
local function rect()
    return quick(images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, pos = {x = 0, y = 0},
        size = {width = 1, height = 1}, draggable = false, visible = false}))
end
local function picture(apart)
    return quick(images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false, visible = false}), apart)
end
----------------------------------------------------------------------------- the moving avatar
-- Frames of the avatar's own model, made from the game's files. 'idle', 'battle', 'run' and 'ready' go round; 'summon', 'hit0-2'
-- and 'p<ability number>' play once, when your real avatar does it. Each frame is one picture that stays loaded and is only shown
-- or hidden. They are loaded a few per screen refresh when first needed; what wasn't used lately is let go.
local BACK = {of = {Diabolos = 'bats', Fenrir = 'moon', ['Cait Sith'] = 'dice', Carbuncle = 'ruby', Ifrit = 'embers', Shiva = 'snow', Garuda = 'wind',
    Titan = 'rocks', Ramuh = 'lightning', Leviathan = 'bubbles', Siren = 'notes', Odin = 'slashes', Alexander = 'rays', Atomos = 'void',
    ['Fire Spirit'] = 'embers', ['Ice Spirit'] = 'snow', ['Air Spirit'] = 'wind', ['Earth Spirit'] = 'rocks', ['Thunder Spirit'] = 'lightning',
    ['Water Spirit'] = 'bubbles', ['Light Spirit'] = 'rays', ['Dark Spirit'] = 'bats'}}      -- what floats behind some of them
local M = {sets = {}, used = {}, trash = {}, files = {}, key = nil, shown = nil, once = nil, since = 0, loop = 'idle', want = 'idle'}
local KEEP = 170                                        -- frames kept loaded

-- The monster DressUpPlus turned it into: drawn from the game's own files by libs/_AvatarLook4.dll (made from DressUpPlus's), a frame at
-- a time when it's needed. Its frames belong to this game window only and are deleted when they aren't shown any more.
local Z = {dll = nil, sets = {}, n = 0, dead = {}, still = {}}
local P                                                 -- the icon chooser, further down
local PIXELS = 160
-- How near each picture is: {zoom, x, y}, with the point in the middle as a part (0 to 1) of the whole picture. Kept in one setting: 'Ifrit=1.5,0.5,0.4;m1307=...'
function Z.view(key)
    if Z.views_of ~= st.zoom then
        Z.views_of, Z.views = st.zoom, {}
        for k, z, x, y in st.zoom:gmatch('([%w]+)=([%d.]+),([%d.]+),([%d.]+)') do
            z, x, y = tonumber(z), tonumber(x), tonumber(y)
            if z and x and y and z >= 1 and z <= 4 and x <= 1 and y <= 1 then Z.views[k] = {z, x, y} end
        end
    end
    return key and Z.views[key] or nil
end
function Z.set_view(key, z, x, y)
    Z.view()
    z = math.floor(clamp(z, 1, 4) * 100 + 0.5) / 100
    if z < 1.04 then z = 1 end
    x, y = clamp(x, 0.1, 0.9), clamp(y, 0.1, 0.9)        -- (never moved out of sight)
    Z.views[key] = (z > 1 or math.abs(x - 0.5) > 0.01 or math.abs(y - 0.5) > 0.01) and {z, x, y} or nil
    local l = {}
    for k, v in pairs(Z.views) do l[#l + 1] = ('%s=%.2f,%.3f,%.3f'):format(k, v[1], v[2], v[3]) end
    table.sort(l)
    st.zoom = table.concat(l, ';')
    Z.views_of = st.zoom
end
function Z.open()
    if Z.dll == nil then
        local ok, m = pcall(function()
            package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
            return require('_AvatarLook4')
        end)
        Z.dll = ok and type(m) == 'table' and m or false
        Z.why = not Z.dll and 'libs/_AvatarLook4.dll could not be loaded' or Z.dll.open(((windower.ffxi_path or ''):gsub('[/\\]+$', '')))
        if Z.why then Z.dll = false end
    end
    return Z.dll
end
-- the numbers the game has for the summoned ones; a pet with another number is something else
local OWN = {Carbuncle = 16, Fenrir = 17, Ifrit = 18, Titan = 19, Leviathan = 20, Garuda = 21, Shiva = 22, Ramuh = 23, Diabolos = 25, Odin = 26, Alexander = 27,
    ['Cait Sith'] = 28, Atomos = 29, Siren = 30}
local function drawable(n)                              -- is there a body with that number
    Z.can = Z.can or {}
    if Z.can[n] == nil then
        local m = Z.open()
        Z.can[n] = m and (m.what(tostring(n)) or ''):sub(1, 1) == 'm' or false
    end
    return Z.can[n]
end
function Z.look(pet)                                    -- the monster's number, or nothing: it looks like itself
    if not st.monsters then return nil end
    local n = pet.models and tonumber(pet.models[1])
    Z.saw = n
    if not n or n < 16 or n > 4465 or n == OWN[pet.name] or n <= 30 and not OWN[pet.name] then return nil end
    if pet.models[2] and (tonumber(pet.models[2]) or 0) >= 0x1000 then return nil end       -- (somebody in a player's gear)
    return drawable(n) and n or nil
end
local function timed(play, seconds, most)               -- a set: every frame is a moment of that move
    local n = math.max(2, math.min(most, math.floor(seconds * 12 + 0.5)))
    local f = {fps = n / seconds}
    for i = 1, n do f[i] = {play = play, at = math.floor((i - 1) / n * seconds * 1000)} end
    return f
end
local function moment(model, play)                      -- how long a move or swing takes
    local last = 0
    for a, b in (Z.dll.steps(tostring(model), tostring(play)) or ''):gmatch('(%d+):(%d+):') do last = math.max(last, (a + b) / 100) end
    return last
end
setmetatable(FRAMES, {__index = function(t, key)        -- 'm1307'
    local model = tonumber(tostring(key):match('^m(%d+)$'))
    if not model or not Z.open() then return nil end
    local sets = setmetatable({model = model}, {__index = function(f, set)
        if type(set) ~= 'string' then return nil end
        local v = false
        local loop = ({idle = 1, battle = 2, run = 3})[set]
        local hit, move = tonumber(set:match('^hit(%d+)$')), tonumber(set:match('^mv(%d+)$'))
        if loop then
            local s = (tonumber(Z.dll.loop(tostring(model), tostring(loop))) or 0) / 100
            if s > 0.1 then v = timed(1000000 + loop, s, 44) elseif loop == 1 then v = timed(0, 1, 2) end
        elseif hit or move then
            local s = moment(model, hit and -1 - hit or move)
            if s > 0.1 then v = timed(hit and -1 - hit or move, math.min(s, 8), 56) end
        end
        rawset(f, set, v)
        return v
    end})
    rawset(t, key, sets)
    return sets
end})
function Z.new_path()
    if Z.n == 0 then
        Z.n = os.time() % 100000 * 10000                -- (never the same name twice)
        local dir = windower.addon_path .. 'frames/'
        if not windower.dir_exists(dir) then windower.create_dir(dir) end
        for _, f in ipairs(windower.get_dir(dir) or {}) do if f:find('^' .. me .. '%-%d+%.png$') then os.remove(dir .. f) end end      -- left over
    end
    Z.n = Z.n + 1
    return windower.addon_path .. 'frames/' .. me .. '-' .. Z.n .. '.png'
end
function Z.tall() return math.floor(PIXELS * Z.shape() / 2 + 0.5) * 2 end              -- (zoomed in it fills all of its patch)
function Z.crop(from, v)                                -- a part of a painted or stored picture -> its file
    if not Z.open() then return nil end
    local path = Z.new_path()
    local why = Z.dll.crop(from, path, ('%d %d %d %d %d'):format(PIXELS, Z.tall(), v[1] * 100 + 0.5, v[2] * 1000 + 0.5, v[3] * 1000 + 0.5))
    if why then Z.why = why return nil end
    return path
end
function Z.draw(model, play, at)                        -- -> the picture's file
    local path, v = Z.new_path(), Z.view('m' .. model)
    --                  a person's race, face, gear and arms: none    turn  size                no background  the monster    tilt, move, when
    local why = Z.dll.draw(path, ('1 0 0 0 0 0 0 0 0 0 0 0 0 0 %d %d 0 0 %d 0 %d %d%s'):format(PIXELS, v and Z.tall() or PIXELS, model + 1, play, at,
        v and (' %d %d %d'):format(v[1] * 100 + 0.5, v[2] * 1000 + 0.5, v[3] * 1000 + 0.5) or ''))
    if why then Z.why = why return nil end
    return path
end
function Z.stamp(key)                                   -- what its pictures were made for
    local v = Z.view(key)
    return v and ('%s %.2f %.3f %.3f %d'):format(key, v[1], v[2], v[3], Z.tall()) or key
end
function Z.delete(path, now) if path then Z.dead[#Z.dead + 1] = {path, now + 3} end end
function Z.sweep(now)
    local d = Z.dead[1]
    if d and now > d[2] then table.remove(Z.dead, 1); os.remove(d[1]) end
end
function Z.picture(key)                                 -- the still one
    local stamp = Z.stamp(key)
    if Z.still.stamp ~= stamp then
        if Z.still.path then Z.delete(Z.still.path, os.clock()) end
        local model, v = key:match('^m%d') and FRAMES[key].model, Z.view(key)
        Z.still = {stamp = stamp, path = model and Z.draw(model, 1000001, 0) or not model and v and Z.crop(ART .. key .. '.png', v) or nil}
    end
    return Z.still.path
end
local function zoo()                                    -- DressUpPlus's list of monsters, with the name it gives each number (the shortest)
    if not Z.list then
        local f = loadfile(windower.addon_path .. '../DressUpPlus/monsters.lua')
        local ok, t = pcall(f or function() return {} end)
        Z.list, Z.names = ok and type(t) == 'table' and t or {}, {}
        for _, e in ipairs(Z.list.list or {}) do if not Z.names[e[2]] or #e[1] < #Z.names[e[2]] then Z.names[e[2]] = e[1] end end
    end
    return Z.list
end
function Z.name(model)                                  -- without the number or the note behind it: 'Ahriman 2', 'Ifrit (Summon)'
    zoo()
    local n = Z.names[model]
    return n and n:gsub('%s*%b()$', ''):gsub('%s+%d+$', '') or 'Monster ' .. model
end
function Z.moves(model)                                 -- what that monster can do, from the same list
    zoo()
    Z.known = Z.known or {}
    local l = Z.known[model]
    if not l then
        l = {}
        for _, a in ipairs((Z.list.moves or {})[(Z.list.move_of or {})[model]] or {}) do if Z.dll.fits(tostring(model), tostring(a)) == '2' then l[#l + 1] = a end end
        Z.known[model] = l
    end
    return l
end
local function monster() return M.key and M.key:match('^m%d') and FRAMES[M.key].model or nil end

function M.file(key, set, i)                            -- takes a frame out of the pack the first time it is needed
    local dir, at = windower.addon_path .. 'frames/', FRAMES[key][set][i]
    if at.play then return Z.draw(FRAMES[key].model, at.play, at.at), true end
    local to = dir .. key .. '_' .. set .. '_' .. i .. '.png'
    if M.files[to] then return to end
    local f = io.open(to, 'rb')
    if f then
        local n = f:seek('end')
        f:close()
        if n == at[2] then M.files[to] = true; return to end
    end
    local src = io.open(windower.addon_path .. 'anim/anim' .. FRAMES[key].pack .. '.pack', 'rb')
    if not src then return nil end
    src:seek('set', at[1])
    local b = src:read(at[2])
    src:close()
    if not b or #b ~= at[2] or b:sub(2, 4) ~= 'PNG' then return nil end
    if not M.dir then M.dir = true; if not windower.dir_exists(dir) then windower.create_dir(dir) end end
    local tmp = to .. '.' .. me .. '.tmp'               -- each game window writes its own, then moves it into place
    local out = io.open(tmp, 'wb')
    if not out then return nil end
    out:write(b)
    out:close()
    if f then os.remove(to) end
    if not os.rename(tmp, to) then os.remove(tmp) end   -- another game window was first: the same picture
    M.files[to] = true
    return to, true
end
-- One picture of a set. Its pieces are made in advance with the panel, so they lie under its buttons, and used again.
function M.make(set, i)
    local path, fresh = M.file(M.key, set, i)
    if not path then return nil end
    local v, own = Z.view(M.key), monster() ~= nil
    if v and not own then
        path = Z.crop(path, v)
        if not path then Z.no_zoom = true; return nil end
        own, fresh = true, true
    end
    local q = table.remove(M.pool or {})
    if not q then q = picture(true); q.pooled = true end
    q.set('path', path)
    q.file, q.wide = own and path or nil, v ~= nil
    return q, fresh
end
function M.put(q) if q then q.show(false); M.trash[#M.trash + 1] = q; Z.delete(q.file, os.clock()); q.file = nil end end
function M.forget(set)                                  -- these go, a few at a time
    for _, q in ipairs(M.sets[set] or {}) do if q == M.shown and M.holding then M.loose = q else M.put(q) end end
    M.sets[set], M.used[set] = nil, nil
end
function M.drop()                                       -- another avatar
    for set in pairs(M.sets) do M.forget(set) end
    M.put(M.loose); M.put(M.next)
    M.loose, M.next, M.stamp, M.quiet = nil, nil, nil, nil
    M.key, M.shown, M.once, M.readying = nil, nil, nil, nil
    M.loop, M.want = 'idle', 'idle'
end
function M.clear()
    M.drop()
    for _, l in ipairs{M.trash, M.pool or {}} do for _, q in ipairs(l) do q.o:destroy() end end
    M.trash, M.pool = {}, nil
    if Z.still.path then Z.delete(Z.still.path, 0); Z.still = {} end
    for _, d in ipairs(Z.dead) do os.remove(d[1]) end
    Z.dead = {}
end
function M.has(set) return M.key and (FRAMES[M.key][set] or nil) ~= nil end
function M.full(set) return M.sets[set] and #M.sets[set] >= #FRAMES[M.key][set] end
function M.play(set)                                    -- once, from its first frame
    if not M.has(set) then return false end
    M.once, M.since = set, nil
    return true
end
function M.load(set, now)                               -- two frames a refresh, one if it still has to be unpacked
    local f = FRAMES[M.key][set]
    M.used[set] = now
    local l = M.sets[set]
    if not l then
        l = {}
        M.sets[set] = l
        local n, total = #f, 0                          -- make room first: the longest unused goes
        for _, o in pairs(M.sets) do total = total + #o end
        while total + n > KEEP do
            local old
            for k in pairs(M.sets) do if k ~= set and k ~= 'idle' and k ~= M.loop and k ~= M.want and (not old or M.used[k] < M.used[old]) then old = k end end
            if not old then break end
            total = total - #M.sets[old]
            M.forget(old)
        end
    end
    for _ = 1, 2 do
        if #l >= #f then return end
        local q, fresh = M.make(set, #l + 1)
        if not q and Z.no_zoom then return end
        if not q and monster() then M.sets[set] = nil; Z.bad = M.key; return end
        if not q and FRAMES[M.key].pack and not windower.file_exists(windower.addon_path .. 'anim/anim' .. FRAMES[M.key].pack .. '.pack') then
            M.missing = M.missing or {}
            M.missing[M.key] = true                     -- that one stands still; the others still move
            if not M.told then M.told = true; msg('Some moving avatars are in a second download, AvatarHUD_part2.zip: unzip it into your addons folder too. Until then they show a still picture.') end
            return
        end
        if not q then M.broken = true; return msg('Animation files missing or damaged (anim folder): showing still pictures.') end
        l[#l + 1] = q
        if fresh then return end
    end
end
function M.tick(now, name, place)                       -- place = where the picture goes, nothing while the HUD is hidden
    for _ = 1, math.min(3, #M.trash) do
        local q = table.remove(M.trash)
        if q.pooled and M.pool then M.pool[#M.pool + 1] = q else q.o:destroy() end
    end
    if Z.no_zoom then                                   -- the library for it isn't there
        Z.no_zoom, st.zoom = nil, ''
        msg("Can't zoom in: " .. tostring(Z.why) .. '.')
    end
    Z.sweep(now)
    local key = st.animated and not M.broken and name and (S.look and 'm' .. S.look or name:gsub(' ', '')) or nil
    if key and (key == Z.bad or M.missing and M.missing[key]) then key = nil end
    if key and not FRAMES[key] then key = nil end       -- spirits have no model to move: still picture
    if name then M.seen = now end                       -- released: kept for a minute, in case it comes back
    if key ~= M.key and (key or name or not st.animated or now - (M.seen or 0) > 60) then M.drop(); M.key = key end
    local q
    local stamp = key and place and Z.stamp(key)
    if stamp and M.stamp ~= stamp and not M.next then   -- nearer, or further away: this one picture at once, the rest when the mouse wheel rests
        if M.stamp and M.shown and M.at then
            local set, i = M.at[1], M.at[2]
            M.put(M.loose ~= M.shown and M.loose or nil)
            M.holding = true
            for s in pairs(M.sets) do M.forget(s) end
            M.holding, M.once = nil, nil
            M.next, M.quiet = M.make(set, i), now + 0.35
        end
        M.stamp = stamp
    end
    if key and S.arrived then                           -- it has just been summoned
        S.arrived = nil
        if place or not geo then M.play('summon') end
    end
    M.blank = key and M.once == 'summon' or false       -- no still picture while the summoning starts
    if key and place and M.next then
        q = M.next.ready() and M.next or M.shown
        if q == M.next then if M.loose then M.put(M.loose) end; M.loose, M.next = q, nil end
    elseif key and place and M.quiet and now < M.quiet then q = M.shown
    elseif key and place then
        local want = M.readying and now < M.readying and M.has('ready') and 'ready' or M.has(S.doing) and S.doing or 'idle'
        M.want = want
        if M.once then                                  -- plays while it loads
            if not M.full(M.once) then M.load(M.once, now) end
        elseif not M.full(want) then M.load(want, now)
        elseif not M.full('idle') then M.load('idle', now) end
        if not key or M.broken then return end
        if M.once then
            local f, l = FRAMES[key][M.once], M.sets[M.once]
            M.since = M.since or now
            local i = math.floor((now - M.since) * f.fps) + 1
            if i > #f then M.once, M.since = nil, now
            else q = l[math.min(i, #l)]; M.used[M.once] = now; M.at = {M.once, math.min(i, #l)} end
        end
        if not M.once then
            if want ~= M.loop and M.full(want) then M.loop, M.since = want, now end
            if not M.full(M.loop) then M.loop = M.full('idle') and 'idle' or want end
            if M.full(M.loop) then
                local f = FRAMES[key][M.loop]
                M.used[M.loop], M.since = now, M.since or now
                local i = math.floor((now - M.since) * f.fps) % #f + 1
                q, M.at = M.sets[M.loop][i], {M.loop, i}
            elseif M.shown then q = M.shown
            elseif monster() then q = (M.sets[M.loop] or M.sets[want] or {})[1] end         -- the next one is nearly there: hold this picture
        end
        if q and M.shown and not q.ready() then q = M.shown end
    end
    if q then
        local at = q.wide and place.all or place
        q.set('size', at.w, at.h)
        q.set('pos', at.x, at.y)
        q.show(true)
    end
    if M.shown and M.shown ~= q then M.shown.show(false) end
    if M.loose and M.loose ~= q and (q or not key) then M.put(M.loose); M.loose = nil end
    local art = q == nil and not M.blank                -- the still picture comes or goes
    if art ~= M.art then M.art, M.changed = art, true end
    M.shown = q
end
-- What your real avatar does, straight from the game's action messages.
windower.register_event('action', function(act)
    if not st or not S.job or S.demo or not M.key or not act then return end
    local pet = windower.ffxi.get_mob_by_target('pet')
    if not pet or act.actor_id ~= pet.id or monster() then return end
    local c = act.category
    if c == 13 then                                     -- a pact goes off
        M.readying = nil
        if not M.play('p' .. act.param) then M.play('hit0') end
    elseif c == 7 then                                  -- gets one ready, or is interrupted
        M.readying = act.param ~= 28787 and os.clock() + 6 or nil
    elseif c == 1 and not (M.once and not M.once:find('^hit')) then    -- an ordinary swing
        local t = act.targets and act.targets[1]
        local a = t and t.actions and t.actions[1]
        M.play('hit' .. (a and tonumber(a.animation) or 0) % 3)
    end
end)

-- The same for a monster, from the message itself: DressUpPlus puts the number of the monster's own move in there (and holds some back,
-- to show them a little later). Where it didn't, one of its moves is picked here.
local function bits(d, from, n)                         -- from: the first bit, counted from 0
    local v, k = 0, 1
    while n > 0 do
        local byte, at = d:byte(math.floor(from / 8) + 1) or 0, from % 8
        local take = math.min(8 - at, n)
        v = v + math.floor(byte / 2 ^ at) % 2 ^ take * k
        k, from, n = k * 2 ^ take, from + take, n - take
    end
    return v
end
windower.register_event('action', function(act)         -- is the summoning you asked for under way, or interrupted?
    local w = S.calling
    if not w or not act or act.category ~= 8 then return end
    local p = windower.ffxi.get_player()
    if p and act.actor_id == p.id then if act.param == 28787 then S.calling = nil else w.began = true end end
end)
windower.register_event('incoming chunk', function(id, original, d, injected, blocked)
    if id ~= 0x028 or blocked or not st or not S.job or S.demo or not S.look or not M.key or not monster() or #d < 28 then return end
    local pet = windower.ffxi.get_mob_by_target('pet')
    if not pet or bits(d, 40, 32) ~= pet.id then return end
    local kind, a = bits(d, 82, 4), bits(d, 191, 12)
    if kind == 11 then                                  -- one of its own moves
        M.later = nil
        if not M.play('mv' .. a) then M.play('hit0') end
    elseif kind == 13 then M.later = os.clock() + 0.8   -- a pact as it is: if nothing comes after it
    elseif kind == 1 and not (M.once and not M.once:find('^hit')) then
        if not M.play('hit' .. a) then M.play('hit0') end
    end
end)
function Z.tick(now)
    if M.later and now > M.later then
        M.later = nil
        local m = monster()
        local l = m and Z.moves(m) or {}
        if m and not (l[1] and M.play('mv' .. l[math.random(#l)])) then M.play('hit0') end
    end
end

local function label()
    return quick(texts.new('', {pos = {x = 0, y = 0}, bg = {visible = false, alpha = 0}, padding = 0,
        flags = {draggable = false, bold = true},
        text = {font = st.font, size = 10, alpha = 255, red = 235, green = 235, blue = 235,
            stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}}}))
end

local fit = {}                                          -- labels placed by their measured width: {label, x, y, how}
local fit_left = 0

local function box(q, x, y, w, h, c, a)
    q.set('pos', x, y)
    q.set('size', math.max(1, w), math.max(1, h))
    q.set('color', c[1], c[2], c[3])
    q.set('alpha', a or c[4] or 255)
    q.show(true)
end
-- how: nil = starts at x, 'mid' = centred on x, 'end' = ends at x. Moved into place once Windower has measured it.
local function write(q, text, size, x, y, c, how)
    local changed = q.set('size', math.max(6, math.floor(size + 0.5)))
    changed = q.set('text', text) or changed
    q.set('color', c[1], c[2], c[3])
    local w = q.w
    if changed or not w then w = #text * size * 0.74; q.measured = false; fit_left = 4 end    -- a good guess until then
    q.at = {x, y, how}
    q.w = w
    q.set('pos', math.floor(how == 'mid' and x - w / 2 or how == 'end' and x - w or x), math.floor(y))
    q.show(true)
end
local function measure()
    fit_left = fit_left - 1
    for _, q in ipairs(ui.labels) do
        if q.at and not q.measured then
            local w = q.o:extents()
            if w and w > 0 then
                q.w, q.measured = w, fit_left <= 1
                local x, y, how = q.at[1], q.at[2], q.at[3]
                q.set('pos', math.floor(how == 'mid' and x - w / 2 or how == 'end' and x - w or x), math.floor(y))
            end
        end
    end
end

local function build()
    ui = {bg = rect(), edge = {rect(), rect(), rect(), rect()}, glow = rect(), back = {}, art = nil, tint = rect(), bars = {}, buttons = {}, labels = {}}
    ui.back = BACK.pictures(function() return picture() end)                    -- (made before the avatar's pictures, so they lie under them)
    ui.art, ui.art2 = picture(), picture()
    M.pool = {}
    for i = KEEP + 30, 1, -1 do local q = picture(true); q.pooled = true; M.pool[i] = q end
    local function text() local t = label(); ui.labels[#ui.labels + 1] = t; return t end
    for _, n in ipairs{'hp', 'tp', 'rage', 'ward'} do ui.bars[n] = {back = rect(), fill = rect(), left = text(), right = text(), mid = text(), cur = 0} end
    ui.marks = {rect(), rect()}
    for i = 1, 6 do ui.buttons[i] = {back = rect(), label = text()} end
    ui.name, ui.name2 = text(), text()
    ui.tiles = {}
    ui.siphon = {edge = rect(), icon = picture(), left = text()}
    ui.favor = {glow = picture(), edge = rect(), icon = picture(), back = rect(), fill = rect(), sure = text()}
    ui.release = {edge = rect(), icon = picture(), sure = text()}
    ui.apogee = {edge = rect(), icon = picture(), left = text()}
    for _, n in ipairs(SLOTS) do ui.tiles[n] = {edge = rect(), back = rect(), fill = rect(), iconbg = picture(), icon = picture(), one = text(), two = text()} end
end
-- The banner round the name. Painted frames, shown in turn; with the still picture it stands still, too.
local THEME = {Ifrit = 'fire', Shiva = 'ice', Garuda = 'wind', Titan = 'earth', Ramuh = 'thunder', Leviathan = 'water', Carbuncle = 'ruby', Alexander = 'holy',
    Fenrir = 'moon2', Diabolos = 'nightmare2', Odin = 'dark2', Atomos = 'void', ['Cait Sith'] = 'star', Siren = 'song', Bahamut = 'void',
    FireSpirit = 'fire', IceSpirit = 'ice', AirSpirit = 'wind', EarthSpirit = 'earth', ThunderSpirit = 'thunder', WaterSpirit = 'water', LightSpirit = 'holy', DarkSpirit = 'dark2'}
local function like(title)                              -- a monster that is an avatar itself ('Odin Prime'): that one
    for name in pairs(THEME) do if title:sub(1, #name) == name and not title:sub(#name + 1, #name + 1):match('%a') then return name end end
end
local B = {l = {}}
local FAVOR                                             -- favor.lua
local R = {icons = {}, behind = {}}                                  -- the row of icons, further down
local G = {l = {}}                                      -- the glowing frame round the panel: played the same way
local function drop(o)
    for _, q in ipairs(o.l) do q.show(false); M.trash[#M.trash + 1] = q end
    o.l, o.key, o.shown = {}, nil, nil
end
local function play(o, g, now)                          -- g: {key, x, y, w, h}, or nothing to show
    if not g then
        if o.shown then o.shown.show(false); o.shown = nil end
        return
    end
    if o.key ~= g.key then drop(o); o.key, o.since = g.key, now end
    local f = FRAMES[g.key].b
    if #o.l < (st.animated and #f or 1) and not o.bad then      -- one a refresh
        local path = M.file(g.key, 'b', #o.l + 1)
        if not path then o.bad = true return end
        local q = quick(images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
            pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false, visible = false}), true)
        q.set('path', path)
        o.l[#o.l + 1] = q
    end
    local n = #o.l
    local q = o.l[st.animated and n >= #f and math.floor((now - o.since) * f.fps) % n + 1 or 1]
    if not q or not q.ready() then return end
    q.set('pos', g.x, g.y)
    q.set('size', g.w, g.h)
    q.show(true)
    if o.shown and o.shown ~= q then o.shown.show(false) end
    o.shown = q
end
function B.tick(now) return play(B, geo and geo.banner or not geo and R.banner or nil, now) end
function BACK.play(o, pics, g, now)                      -- pics: {bats = {...}, moon = ...}, the pictures made for them, filled when first needed
    local l = g and pics and pics[g.key]
    if o.shown and o.l ~= l then o.shown.show(false); o.shown = nil end
    if not l then o.l = nil; return end
    if o.l ~= l then o.l, o.since = l, now end
    local f = FRAMES[g.key].b
    l.have = l.have or 0
    if l.have < (st.animated and #f or 1) and not BACK.bad then                      -- one a refresh
        local path = M.file(g.key, 'b', l.have + 1)
        if path then l.have = l.have + 1; l[l.have].set('path', path) else BACK.bad = true end
    end
    local q = l.have > 0 and l[st.animated and l.have >= #f and math.floor((now - o.since) * f.fps) % #f + 1 or 1]
    if not q or not q.ready() then return end
    q.set('pos', g.x, g.y)
    q.set('size', g.w, g.h)
    q.set('alpha', g.a or 255)
    q.show(true)
    if o.shown and o.shown ~= q then o.shown.show(false) end
    o.shown = q
end
function BACK.pictures(make)
    local t = {}
    for _, name in pairs(BACK.of) do
        local key = 'back_' .. name
        if not t[key] then t[key] = {}
        for i = 1, #FRAMES[key].b do t[key][i] = make() end end      -- (a spirit shares its avatar's)
    end
    return t
end
function BACK.what(name) return name and (BACK.of[name] or BACK.of[(name:gsub('(%l)Spirit', '%1 Spirit'))]) end
function BACK.tick(now) BACK.play(BACK, ui and ui.back, geo and geo.back or nil, now) end
function G.tick(now) return play(G, geo and geo.glow or nil, now) end

local function destroy()
    for _, q in ipairs(all) do q.o:destroy() end
    drop(B)
    drop(G)
    BACK.shown, BACK.l = nil, nil
    M.clear()
    all, ui, geo = {}, nil, nil
end

----------------------------------------------------------------------------- what the panel says
local WHITE, GREY, GOLD, GREEN, RED, BLUE = {235, 235, 235}, {150, 150, 150}, {255, 215, 90}, {120, 230, 120}, {255, 90, 80}, {110, 190, 255}
local ELEMENT = {Ifrit = {255, 120, 70}, Shiva = {150, 220, 255}, Garuda = {130, 235, 140}, Titan = {225, 180, 90}, Ramuh = {200, 150, 255},
    Leviathan = {90, 160, 255}, Carbuncle = {130, 240, 220}, Fenrir = {170, 160, 220}, Diabolos = {200, 90, 100}, ['Cait Sith'] = {240, 220, 200},
    Siren = {190, 230, 130}, Alexander = {255, 240, 180}, Odin = {170, 110, 190}, Atomos = {160, 130, 110}, Bahamut = {170, 170, 255}}

local function mixed(a, b, t) return {math.floor(a[1] + (b[1] - a[1]) * t), math.floor(a[2] + (b[2] - a[2]) * t), math.floor(a[3] + (b[3] - a[3]) * t)} end
local function gs(k) return S.gs and S.gs[k] or '-' end
local function pretty(s) return (s:gsub('_', ' ')) end

local function status_line()                            -- what to say in the middle of the Rage and the Ward bar
    local run, pact, nxt = gs('run'), gs('pact'), gs('next')
    local left = S.conduit_end and math.max(0, S.conduit_end - os.clock())
    if run ~= '-' then return ('1HR %s %s'):format(left and ('%ds'):format(left) or '', pretty(run)), GOLD, 'rage' end
    if pact ~= '-' then
        local on = 'rage'
        for _, p in ipairs(PACTS[S.name or ''] or {}) do if p[2]:gsub("'", '') == pretty(pact) then on = p[4] end end
        return pretty(pact) .. (nxt ~= '-' and ' > ' .. pretty(nxt) or ''), WHITE, on
    end
    if left and left > 0 then return ('Astral Conduit %ds'):format(left), GOLD, 'rage' end
    if not S.gs then return 'SMN_Core is not loaded', GREY, 'ward' end
end

-- label, lit?, command
local function button_list()
    local me_mode = gs('me')
    return {
        {'PET ' .. gs('pet'):upper(), gs('pet') ~= 'Auto', 'gs c pet'},
        {me_mode == 'MeleeDT' and 'MELEE DT' or me_mode == 'Melee' and 'MELEE' or 'CASTER', me_mode ~= 'Perp', 'gs c om'},
        {'MY DT', gs('dt') == '1', 'gs c pdt'},
        {'ACC', gs('acc') == '1', 'gs c acc'},
        {'LOCK', gs('lock') == '1', 'gs c lock'},
        {'1HR', gs('spam') == '1' or gs('run') ~= '-', gs('run') ~= '-' and 'gs c conduit stop' or 'gs c toggle ConduitSpam'},
    }
end
local SPAN = {1.6, 1.45, 1, 0.8, 0.9, 0.8}              -- how wide each button is next to the others

local function shown()
    return st and (S.job or S.demo) and not S.zoning and not S.cutscene and (S.name or st.always)
end

----------------------------------------------------------------------------- favorite pacts
local function pact_called(name)                        -- of the avatar that is out
    for _, p in ipairs(S.name and PACTS[S.name] or {}) do if p[2]:lower() == name:lower() then return p end end
end
local function fav_key(kind, what) return (what and what .. '_' or '') .. kind .. '_' .. (S.name or ''):gsub(' ', '') end
local function favorite(kind)
    local p = st[fav_key(kind)] and pact_called(st[fav_key(kind)])
    return p and p[4] == family(kind) and p or nil
end
local function has_kind(kind)                           -- how many pacts of that kind this avatar has (nil: none)
    local n = 0
    for _, p in ipairs(S.name and PACTS[S.name] or {}) do if p[4] == family(kind) then n = n + 1 end end
    return n > 0 and n or nil
end
local function in_use(kind) return has_kind(kind) and (#kind == 4 or favorite(kind) ~= nil) end      -- a second button is only there once picked
local function option(kind, what) return st[fav_key(kind, what)] end

-- The choices in the menu. Which ones there are depends on the pact.
local TARGETS = {
    foe = {{'auto', 'Target, or battle target'}, {'t', 'My target only'}, {'bt', 'Battle target only'}},
    ally = {{'auto', 'Targeted member, or me'}, {'me', 'Always me'}, {'low', 'Lowest HP in the party'}},
    me = {{'auto', 'Me (only possible one)'}}}
local WHEN = {{'click', 'When I click'}, {'wait', 'I click, it waits for timer'}, {'fight', 'By itself: every time, in fights'},
    {'keep', 'By itself: keeps the buff up'}, {'keepfight', 'By itself: buff up, in fights'}}
local TPS = {0, 1000, 1500, 2000, 3000}
local HPS = {{'any', 'any'}, {'under75', 'under 75%'}, {'under50', 'under 50%'}, {'under25', 'under 25%'}, {'over25', 'over 25%'}, {'over50', 'over 50%'}}
local function choice(list, want) for _, c in ipairs(list) do if c[1] == want then return c end end return list[1] end
-- Favorites that go off by themselves: only where mine.lua is in the addon's folder (Draylo's own copy, not the public one)
local MINE = (function() local f = loadfile(windower.addon_path .. 'mine.lua'); local ok, t = pcall(f or error); return ok and type(t) == 'table' and t or {} end)()
local function when_list(p)                             -- keeping a buff up needs a buff we know
    local l = {}
    for _, w in ipairs(WHEN) do if (MINE.by_itself or w[1] == 'click' or w[1] == 'wait') and (not w[1]:find('^keep') or p[6]) then l[#l + 1] = w end end
    return l
end
local function target_of(kind, p) return choice(TARGETS[p[5]], option(kind, 'on'))[1] end
local function when_of(kind, p) return choice(when_list(p), option(kind, 'when'))[1] end
local function by_itself(w) return w == 'fight' or w == 'keep' or w == 'keepfight' end

local function foe(t)
    local m = windower.ffxi.get_mob_by_target(t)
    return m and (m.hpp or 0) > 0 and m.is_npc and m.spawn_type == 16 and m or nil
end
-- who it goes on: '<t>' and so on, and the enemy; nothing when there is nobody. alone = it goes off by itself: only on a claimed enemy
local function aim(kind, p, alone)
    local on = target_of(kind, p)
    if p[5] == 'foe' then
        for _, t in ipairs(on == 'auto' and {'t', 'bt'} or {on}) do
            local m = foe(t)
            if m and (not alone or (m.claim_id or 0) ~= 0 and (m.distance or 0) < 22 * 22) then return '<' .. t .. '>', m end
        end
        return nil
    elseif p[5] == 'ally' then
        if on == 'low' then
            local best, low = '<me>', 101
            local party = windower.ffxi.get_party() or {}
            for i = 0, 5 do
                local m = party['p' .. i]
                if m and m.mob and (m.hpp or 0) > 0 and m.hpp < low and (m.mob.distance or 0) < 21 * 21 then best, low = i == 0 and '<me>' or '<p' .. i .. '>', m.hpp end
            end
            return best
        elseif on == 'auto' and not alone then
            local m = windower.ffxi.get_mob_by_target('t')
            if m and not m.is_npc and (m.in_party or m.in_alliance) then return '<t>' end
        end
    end
    return '<me>'
end
local function send_favorite(kind, p, to) windower.send_command(('input /pet "%s" %s'):format(p[2], to)) end
local function use_favorite(kind)                       -- clicked
    local p = favorite(kind)
    if not p then return end
    local left = S[family(kind)]
    if when_of(kind, p) == 'wait' and left > 0 and not S.conduit_end then
        if S.armed and S.armed.kind == kind then S.armed = nil; return msg(p[2] .. ': no longer waiting.') end
        S.armed = {kind = kind, avatar = S.name, pact = p}
        return msg(('%s goes off in %d seconds. Click again to stop it.'):format(p[2], left))
    end
    local to = aim(kind, p)
    if not to then return msg(p[2] .. (target_of(kind, p) == 'bt' and ' needs an enemy your party is fighting.' or ' needs an enemy as your target.')) end
    send_favorite(kind, p, to)
end
-- The ones that wait for the timer, and the ones that go off by themselves. Looked at a few times a second.
local ASTRAL_FLOW = 55
local function watch(now, me_now, pet, buffs)
    local a = S.armed
    if a and (a.avatar ~= S.name or favorite(a.kind) ~= a.pact) then S.armed, a = nil, nil end
    if a and S[family(a.kind)] == 0 then
        S.armed = nil
        local to = aim(a.kind, a.pact)
        if to then send_favorite(a.kind, a.pact, to) else msg(a.pact[2] .. ' is ready, but there is no enemy to use it on.') end
        S.tried = now
        return
    end
    if (S.siphon or '-') ~= '-' then return end
    if not st.auto or not st.favorites or not S.name or me_now.status > 1 or S.zoning or S.cutscene or now < (S.quiet or 0) then return end
    if now - (S.tried or 0) < 4 or gs('pact') ~= '-' or gs('run') ~= '-' or now - (S.out or now) < 3 then return end
    if S.missed and S[S.missed[4]] > 0 then S.missed, S.misses = nil, nil end         -- its timer runs: it went off
    for _, kind in ipairs{'ward', 'ward2', 'rage', 'rage2'} do
        local p = favorite(kind)
        local w = p and when_of(kind, p)
        if p and by_itself(w) and S[family(kind)] == 0 and (me_now.vitals and me_now.vitals.mp or 0) >= p[3] and (p[3] > 0 or buffs[ASTRAL_FLOW]) then
            local fight = pet.status == 1 or me_now.status == 1
            local go = (w == 'keep' or fight) and not (w ~= 'fight' and buffs[p[6]]) and S.tp >= option(kind, 'tp')
            local to, m = nil, nil
            if go then to, m = aim(kind, p, true) end
            if to then
                local side, limit = tostring(option(kind, 'hp')):match('^(%a+)(%d+)$')
                if side then
                    m = m or foe('bt') or foe('t')
                    if not m or side == 'under' and m.hpp >= tonumber(limit) or side == 'over' and m.hpp <= tonumber(limit) then to = nil end
                end
            end
            if to then
                S.misses = S.missed == p and (S.misses or 0) + 1 or 1             -- refused every time (too far, silenced...): a longer rest after three
                S.missed, S.tried = p, S.misses % 3 == 0 and now + 16 or now
                return send_favorite(kind, p, to)
            end
        end
    end
end

-- Another avatar, or none: from the menu on its picture. Release first; the summoning follows once it is really gone.
local SUMMONS = {{'Carbuncle', 296, 5}, {'Ifrit', 298, 7}, {'Titan', 299, 7}, {'Leviathan', 300, 7}, {'Garuda', 301, 7}, {'Shiva', 302, 7}, {'Ramuh', 303, 7},
    {'Fenrir', 297, 15}, {'Diabolos', 304, 15}, {'Cait Sith', 307, 5}, {'Siren', 355, 7}}                                -- name, spell, MP
local SPIRITS = {{'Fire Spirit', 288, 10}, {'Ice Spirit', 289, 10}, {'Air Spirit', 290, 10}, {'Earth Spirit', 291, 10}, {'Thunder Spirit', 292, 10},
    {'Water Spirit', 293, 10}, {'Light Spirit', 294, 10}, {'Dark Spirit', 295, 10}}
local ONCE = {{'Odin', 305, 0, flow = true, foe = true}, {'Alexander', 306, 0, flow = true}, {'Atomos', 847, 50, foe = true}}     -- one use, then gone
local function squeezed(name) return (name or ''):gsub(' ', ''):lower() end
-- The 1HR button: which rage pact Astral Conduit spams, for each avatar. The gearswap starts with these (SMN.lua, conduit_pact).
local SPAM = {Ramuh = 'Volt Strike', Ifrit = 'Flaming Crush', Siren = 'Hysteric Assault', Garuda = 'Predator Claws', Shiva = 'Rush',
    Titan = 'Crag Throw', Leviathan = 'Spinning Dive', Fenrir = 'Eclipse Bite', Diabolos = 'Blindside', ['Cait Sith'] = 'Regal Gash', Carbuncle = 'Holy Mist'}
function Z.spam_of(a) local v = st['spam_' .. a:gsub(' ', '')]; return v and v ~= '' and v or SPAM[a] end
function Z.send_spam(a)                                 -- tells the gearswap
    local v = st['spam_' .. a:gsub(' ', '')]
    if S.gs and v then windower.send_command(('gs c conduitpact %s %s'):format(a:gsub(' ', '_'), v ~= '' and v or 'default')) end
end
local function summon_called(name)
    for _, l in ipairs{SUMMONS, SPIRITS, ONCE} do for _, a in ipairs(l) do if squeezed(a[1]) == squeezed(name) then return a end end end
end
-- Avatar's Favor: how far it has built up can't be read from the game, so it's worked out: a tier every 9 seconds the avatar is out, up to
-- what your summoning skill and favor gear allow. (Blood pacts speed it up by an amount nobody has measured.)
FAVOR = require('favor')
local SLOTS_WORN = {'main', 'sub', 'range', 'ammo', 'head', 'neck', 'left_ear', 'right_ear', 'body', 'hands', 'left_ring', 'right_ring', 'back', 'waist', 'legs', 'feet'}
local V = {skill = 0, plus = 0, top = 8, at = 0, aug = {}}
local function augment_skill(it)                        -- 'Summoning magic skill +5' as an augment
    if not it.extdata or #it.extdata < 3 then return 0 end
    local key = it.id .. it.extdata
    if not V.aug[key] then
        local n = 0
        pcall(function()
            for _, a in pairs(require('extdata').decode(it).augments or {}) do local v = tostring(a):lower():match('summoning magic skill ?%+ ?(%d+)'); if v then n = n + tonumber(v) end end
        end)
        V.aug[key] = n
    end
    return V.aug[key]
end
function Z.favor_look(now, p)                           -- your skill and gear, once a second; not in the middle of a pact's gear
    if now < V.at or (gs('pact') ~= '-' and V.skill > 0) or not FAVOR.give[S.name] then return end
    V.at = now + 1
    local e = windower.ffxi.get_items and windower.ffxi.get_items('equipment') or {}
    local same = {}
    for i, s in ipairs(SLOTS_WORN) do same[i] = tostring(e[s]) .. ':' .. tostring(e[s .. '_bag']) end
    same = table.concat(same, ',')
    if same ~= V.same then
        V.same = same
        local skill, plus = 0, 0
        for _, s in ipairs(SLOTS_WORN) do
            local n = e[s]
            local it = n and n > 0 and windower.ffxi.get_items(e[s .. '_bag'], n)
            if type(it) == 'table' and it.id and it.id > 0 then
                local g = FAVOR.gear[it.id]
                if g then skill, plus = skill + g[1], plus + g[2] end
                skill = skill + augment_skill(it)
            end
        end
        V.gskill, V.gplus = skill, plus
    end
    local jp = p.job_points and p.job_points.smn or {}
    V.jp = 0
    for k, v in pairs(jp) do if type(v) == 'number' and tostring(k):find('favor') then V.jp = v end end
    V.plus = (V.gplus or 0) + ((jp.jp_spent or 0) >= 550 and 1 or 0)
    V.skill = (p.skills and p.skills.summoning_magic or 0) + (V.gskill or 0)
    V.top = 8
    for _, q in ipairs(FAVOR.skills) do if V.skill >= q[1] then V.top = q[2] break end end
    V.top = math.min(22, V.top + V.plus)
end
function Z.favor_tier()                                 -- now, the highest, seconds to the next one and to the highest
    if S.demo then return 12, 17, 5, 41 end
    local t = os.clock() - (S.out or os.clock()) + 3 * (V.jp or 0)
    local n = math.min(V.top, math.floor(t / 9))
    return n, V.top, (n + 1) * 9 - t, math.max(0, V.top * 9 - t)
end
local function gives(q, tier)                           -- the number at a tier; the nearest tested one below it
    for i = tier, 8, -1 do if q[i] then return q[i], i == tier end end
end
function Z.favor_text()
    local q = FAVOR.give[S.name] or {'?', ''}
    local n, top, next_, full = Z.favor_tier()
    local l = {}
    local function line(c, t) l[#l + 1] = {c, t} end
    local function worth(tier) local v, exact = gives(q, tier); return v and ('+%d%s%s'):format(v, q[2], exact and '' or ' or more') end
    local best = worth(top)
    if Z.favor_sure() then
        line(RED, "Turn Avatar's Favor off?")
        line(WHITE, 'Double-click again to turn it off. It has to build up again when you use it the next time.')
        return l
    end
    if S.favor then
        local v = worth(n)
        line(GOLD, ("%s's Favor: %s %s"):format(S.name, q[1], v or ''))
        if not best then line(WHITE, 'Nobody has measured how much this one gives at your skill.')
        elseif n >= top then line(WHITE, 'At its highest. Everyone in your party within 10 yalms of it gets this.')
        else line(WHITE, ('%s Up to %s in about %d seconds, sooner with blood pacts.'):format(v and 'Still growing.' or 'Just starting.', best, math.ceil(full))) end
        local a, b = gives(FAVOR.timer, n), gives(FAVOR.timer, top)
        line({130, 200, 255}, ('Your blood pact timers: -%d seconds%s'):format(a or math.floor(n / 2), n < top and (' (up to -%d)'):format(b) or ''))
        line({130, 200, 255}, ('Tier %d of %d'):format(n, top))
    else
        line(GOLD, "Avatar's Favor: off")
        line(WHITE, ('%s would give your party %s%s, and shorten your blood pact timers by up to %d seconds.'):format(S.name, q[1], best and ' ' .. best or '', gives(FAVOR.timer, top)))
    end
    line({150, 150, 150}, ('Worked out from your summoning skill (%d with gear) and favor gear (+%d)%s.'):format(V.skill, V.plus, S.favor and '' or ', as you are dressed now'))
    if not S.favor then line({150, 150, 150}, (S.favor_cd or 0) > 0 and ('Ready in %d seconds.'):format(S.favor_cd) or 'Click: use it.') else line({150, 150, 150}, 'Double-click: turn it off (it asks first).') end
    return l
end
local function release()
    S.swap = nil
    if S.name then windower.send_command('input /pet "Release" <me>') end
end
local FLOW_BUFF = 55
local function has_flow(p) for _, b in pairs(p.buffs or {}) do if b == FLOW_BUFF then return true end end return false end
local function enemy_for()                              -- '<t>' or '<bt>', close enough to summon on
    for _, t in ipairs{'t', 'bt'} do
        local m = foe(t)
        if m and (m.distance or 0) < 20 * 20 then return '<' .. t .. '>' end
    end
end
local function cannot(a)                                -- why this one can't come now; nothing when it can
    local p = windower.ffxi.get_player()
    if not p then return 'Not now.' end
    if p.status > 1 then return 'Stand up first.' end
    if S.swap then return 'Already on its way: ' .. S.swap.to[1] .. '.' end
    if (S.siphon or '-') ~= '-' then return 'Elemental Siphon is still going.' end
    local mp = a.flow and (p.main_job_level or 99) * 2 or a[3]                          -- what Odin and Alexander do needs MP of your level x2
    if (p.vitals and p.vitals.mp or 0) < mp then return ('Not enough MP for %s (%d).'):format(a[1], mp) end
    if a.foe and not enemy_for() then return a[1] .. ' needs an enemy as your target, within 20 yalms.' end
    if a.flow and not has_flow(p) then
        local left = (windower.ffxi.get_ability_recasts() or {})[0] or 0
        if left > 0 then return ('%s needs Astral Flow: your 1HR is ready in %d:%02d.'):format(a[1], math.floor(left / 60), left % 60) end
    end
    if a.flow or a.foe then
        local left = math.ceil(((windower.ffxi.get_spell_recasts() or {})[a[2]] or 0) / 60)         -- (counted in sixtieths)
        if left > 0 then return ('%s: ready in %d seconds.'):format(a[1], left) end
    end
end
local function change_to(a)
    if squeezed(a[1]) == squeezed(S.name) then return msg(a[1] .. ' is already out.') end
    local no = cannot(a)
    if no then return msg(no) end
    S.swap = {to = a, since = os.clock(), gone = not S.name and 0 or nil, had = S.name ~= nil}
    if S.name then windower.send_command('input /pet "Release" <me>') end
end
-- The ones you only get once: the first click asks, the second within five seconds does it.
local function sure_about(a) return S.sure == a[1] and os.clock() < (S.sure_till or 0) end
local function ask_first(a)                             -- true: go ahead
    if not (a.flow or a.foe) or sure_about(a) then S.sure = nil return true end
    local no = cannot(a)
    if no then S.sure = nil; msg(no) return false end
    S.sure, S.sure_till = a[1], os.clock() + 5
    return false
end
local function swap_tick(now, p)                        -- a few times a second, while one is on its way
    local w = S.swap
    local a = w.to
    if S.zoning or p.status == 2 or p.status == 3 or now - w.since > (a.flow and 20 or 12) then
        S.swap = nil
        if not S.zoning then msg(('Could not change to %s.'):format(a[1])) end
        return
    end
    if S.name then w.gone = nil return end              -- still there
    w.gone = w.gone or now
    if now - w.gone < 1 then return end                 -- Release holds you up for a moment
    local left = (windower.ffxi.get_spell_recasts() or {})[a[2]] or 0
    if left > 0 then return end
    local to = a.foe and enemy_for() or '<me>'
    if a.foe and to == '<me>' then
        S.swap = nil
        return msg(a[1] .. ': the enemy is gone.' .. (a.flow and not has_flow(p) and ' Your 1HR was not used.' or ''))
    end
    if a.flow and not has_flow(p) then
        if not w.flow or now - w.flow > 3 then w.flow = now; windower.send_command('input /ja "Astral Flow" <me>') end
        return
    end
    if w.flow and not w.flowed then w.flowed = now end
    if w.flowed and now - w.flowed < 1 then return end  -- using an ability holds you up too
    S.swap, S.calling = nil, {name = a[1], at = now, till = now + 9, had = w.had}
    windower.send_command(('input /ma "%s" %s'):format(a[1], to))
end

-- The menu. Only made of words with a background, made when it opens, so it covers whatever other addons have there:
-- pictures always lie under words, and older words under newer ones.
local L = {rows = nil}
local function close_menu()
    for _, r in ipairs(L.rows or {}) do r.o:destroy() end
    L, S.sure = {rows = nil}, nil
end
local function menu_cells()                             -- two columns: the pacts; target, when and conditions
    if L.kind == 'row' then                             -- right-clicked the row of icons
        local left, right = {{'head', 'Layout'}}, {{'head', 'Size (click)'}}
        local open = L.group or R.shape(st.row_shape)[4]
        for _, g in ipairs(R.GROUPS) do
            left[#left + 1] = {'turn', (g[1] == open and '- ' or '+ ') .. g[2], 'group', g[1]}
            for _, a in ipairs(g[1] == open and R.SHAPES or {}) do
                if a[4] == open and (open ~= 'around' or R.around.there(a[1], me)) then left[#left + 1] = {st.row_shape == a[1] and 'on' or 'off', '  ' .. a[2], 'shape', a[1]} end
            end
        end
        right[2] = {'turn', 'Bigger', 'row_size', 0.1}
        right[3] = {'turn', 'Smaller', 'row_size', -0.1}
        right[4] = {'off', ('Now %d%%, apart from the panel'):format(st.row_size * 100 + 0.5)}
        right[5] = {'turn', 'Space between: ' .. st.row_gap, 'row_gap', pick = {{'tight', 'tight'}, {'normal', 'normal'}, {'wide', 'wide'}}, now = st.row_gap}
        local it = R.list[R.pick or 1]
        if it and R.LINES[st.row_shape] and R.pick < #R.list then
            local name = it.siphon and 'siphon' or it.name
            local d, now_ = R.heading(name), R.bends()[name]
            right[#right + 1] = {'head', 'From ' .. it.name .. ' on'}
            for _, q in ipairs(R.DIRS[d][1] == 0 and {'left', 'right'} or {'up', 'down'}) do
                right[#right + 1] = {now_ == q and 'on' or 'off', 'Part here ' .. ((q == 'left' or q == 'right') and 'to the ' .. q or q .. 'wards'), 'bend', q}
            end
            right[#right + 1] = {now_ and now_ ~= d and 'off' or 'on', 'Straight on', 'bend', 'on'}
            if st.row_bends ~= '' then right[#right + 1] = {'turn', 'Undo all the turns', 'unbend'} end
        end
        right[#right + 1] = {'head', 'Place'}
        if R.shape(st.row_shape)[4] == 'around' then
            right[#right + 1] = {'turn', st.row_round and 'Spread: all the way round' or 'Spread: close together', 'row_round'}
            if st.row_shape == 'frame' then right[#right + 1] = {'turn', 'Draw the frame again', 'row_draw'} end
        else
            right[#right + 1] = {'turn', 'Back to the panel\'s place', 'row_home'}
            right[#right + 1] = {'turn', 'Middle of the screen', 'row_middle'}
        end
        right[#right + 1] = {'turn', 'Order: ' .. (st.row_reverse and 'reversed' or 'normal'), 'row_reverse'}
        right[#right + 1] = {'turn', 'Pulse of light: ' .. (st.row_pulse and 'on' or 'off'), 'row_pulse'}
        local it = R.pick and R.list and R.list[R.pick]
        L.icon_for = it and ICONSETS[(it.name:gsub(' ', ''))] and (it.name:gsub(' ', '')) or nil
        if L.icon_for then
            right[#right + 1] = {'head', it.name}
            right[#right + 1] = {'turn', 'Choose icons...', 'icon_box'}
        end
        right[#right + 1] = {'turn', 'Mouse away: ' .. (st.row_fade < 1 and ('%d%% visible'):format(st.row_fade * 100 + 0.5) or 'stays bright'), 'row_fade', pick = {{1, 'stays bright'}, {0.6, '60% visible'}, {0.3, '30% visible'}}, now = st.row_fade}
        right[#right + 1] = {'turn', 'Hide (//avh row: back again)', 'row_hide'}
        return left, right
    end
    if L.kind == 'spam' then                            -- right-clicked the 1HR button
        local a, left = L.spam_for, {}
        left[1] = {'head', a .. ': Conduit'}
        for _, kind in ipairs{'rage', 'ward'} do
            if kind == 'ward' then left[#left + 1] = {'head', 'Wards'} end
            for _, q in ipairs(PACTS[a] or {}) do
                if q[4] == kind and q[3] > 0 then left[#left + 1] = {Z.spam_of(a) == q[2] and 'on' or 'off', ('%-17s%4s'):format(q[2], q[3]), 'spampact', q[2]} end
            end
        end
        local list = {}
        for _, s_ in ipairs(SUMMONS) do list[#list + 1] = {s_[1], s_[1]} end
        local right = {{'head', 'Astral Conduit'}, {'turn', 'Avatar: ' .. a, 'spamfor', pick = list, now = a}}
        if st['spam_' .. a:gsub(' ', '')] ~= '' then right[#right + 1] = {'turn', 'Back to ' .. SPAM[a], 'spamdefault'} end
        right[#right + 1] = {'turn', 'Spam: ' .. (gs('spam') == '1' and 'on' or 'off') .. ' (left-click 1HR)', 'spamtoggle'}
        return left, right
    end
    if L.kind == 'avatar' then                          -- right-clicked the picture
        local known = windower.ffxi.get_spells() or {}
        local left, right = {{'head', 'Change to'}}, {}
        if S.name then right = {{'head', (S.name:gsub('(%l)Spirit', '%1 Spirit'))}, {'turn', 'Release', 'release'}, {'turn', ('Zoom: %d%%'):format((Z.view(Z.key()) or {1})[1] * 100 + 0.5), 'zoom', pick = {{1, '100% (off)'}, {1.5, '150%'}, {2, '200%'}, {3, '300%'}, {4, '400%'}}, now = (Z.view(Z.key()) or {1})[1]}} end
        right[#right + 1] = {'turn', 'Window layout: ' .. Z.shape_short(st.shape), 'shape', pick = Z.SHAPES, now = st.shape}
        right[#right + 1] = {'turn', 'Choose icons...', 'icon_box'}
        right[#right + 1] = {'turn', 'Glowing frame: ' .. (st.glow and 'on' or 'off'), 'glow'}
        right[#right + 1] = {'turn', 'Behind it: ' .. (st.back and 'on' or 'off'), 'back'}
        right[#right + 1] = {'turn', 'Name banner: ' .. (st.banner and 'on' or 'off'), 'banner'}
        right[#right + 1] = {'head', 'Spirits'}
        for _, l in ipairs{{SUMMONS, left}, {SPIRITS, right}} do
            for _, a in ipairs(l[1]) do
                if known[a[2]] then l[2][#l[2] + 1] = {squeezed(a[1]) == squeezed(S.name) and 'on' or 'off', ('%-17s%4s'):format(a[1], a[3]), 'summon', a[1]} end
            end
        end
        local headed = false
        for _, a in ipairs(ONCE) do
            if known[a[2]] then
                if not headed then headed = true; left[#left + 1] = {'head', 'One use: click twice'} end
                if sure_about(a) then left[#left + 1] = {'sure', a[1] .. ': click again', 'summon', a[1]}
                else left[#left + 1] = {'turn', ('%-17s%4s'):format(a[1], a.flow and '1HR' or a[3]), 'summon', a[1]} end
            end
        end
        return left, right
    end
    local kind, p = L.kind, favorite(L.kind)
    local left, right = {{'head', S.name .. ', ' .. kind_name(kind)}}, {}
    for _, q in ipairs(PACTS[S.name]) do
        if q[4] == family(kind) then left[#left + 1] = {p == q and 'on' or 'off', ('%-17s%4s'):format(q[2], q[3] > 0 and q[3] or 'AF'), 'pact', q[2]} end
    end
    if p then
        right[1] = {'head', 'Goes on'}
        for _, t in ipairs(TARGETS[p[5]]) do right[#right + 1] = {target_of(kind, p) == t[1] and 'on' or 'off', t[2], 'on', t[1]} end
        right[#right + 1] = {'head', 'Used'}
        for _, w in ipairs(when_list(p)) do right[#right + 1] = {when_of(kind, p) == w[1] and 'on' or 'off', w[2], 'when', w[1]} end
        if by_itself(when_of(kind, p)) then
            right[#right + 1] = {'head', 'By itself only if (click)'}
            local tp = option(kind, 'tp')
            right[#right + 1] = {'turn', 'Avatar TP:  ' .. (tp > 0 and tp .. ' or more' or 'any'), 'tp', pick = Z.tp_list(), now = tp}
            right[#right + 1] = {'turn', 'Enemy HP:   ' .. choice(HPS, option(kind, 'hp'))[2], 'hp', pick = HPS, now = option(kind, 'hp')}
            if not st.auto then right[#right + 1] = {'turn', 'ALL PAUSED: click to resume', 'auto'} end
        end
        right[#right + 1] = {'head', 'Buttons (click)'}
        if #kind > 4 then right[#right + 1] = {'turn', 'Remove this button', 'remove'}
        elseif has_kind(kind) > 1 and not favorite(kind .. '2') then right[#right + 1] = {'turn', 'Add a second ' .. kind_name(kind), 'second'} end
        right[#right + 1] = {'turn', 'Layout:     ' .. (st.layout == 'a' and 'A, small' or 'B, full size'), 'layout'}
    end
    return left, right
end
local MENU_LINES = 24                                   -- room for the longest one (made once, so nothing flashes when you choose)
function Z.tp_list() local l = {}; for _, v in ipairs(TPS) do l[#l + 1] = {v, v > 0 and v .. ' or more' or 'any'} end return l end
-- Each avatar's small icon: the avatar's picture over what is behind it (a crystal, Fenrir's full or half moon, Carbuncle's ruby...),
-- two pictures so each can be moved and sized in the icon window. The game's own icons are one picture.
Z.FIT = {Carbuncle = {1.1, -0.12, -0.12, 0.8, 0.1, 0.1}, Odin = {0.9, -0.12, -0.1, 1, 0, 0}, Alexander = {0.7, -0.22, -0.22, 0.9, 0.05, 0.05}}
function Z.fit(key)                                     -- {background size, across, down, avatar size, across, down}, as parts of the icon
    local l = {}
    for n in (st and st['fit_' .. key] or ''):gmatch('[-%d.]+') do l[#l + 1] = tonumber(n) end
    if #l == 6 then return l end
    local d = Z.FIT[key] or {1, 0, 0, 1, 0, 0}
    return {d[1], d[2], d[3], d[4], d[5], d[6]}
end
function Z.set_fit(key, l)
    st['fit_' .. key] = ('%.2f,%.3f,%.3f,%.2f,%.3f,%.3f'):format(l[1], l[2], l[3], l[4], l[5], l[6])
end
function Z.layers(key, code, wait)                      -- -> background or nil, avatar picture (nil while it waits to be unpacked), fit or nil
    local half = key == 'Fenrir' and st and st.fen_moon == 'half'
    if code == 'game' then return nil, ICONS .. 'o/' .. key .. '.png', nil end         -- the very first icons, as the game has them
    if code ~= 'classic' or key == 'Siren' then
        local av = wait and P.later(key .. '_' .. code) or not wait and Z.unpacked(key .. '_' .. code)
        if av then return ICONS .. 'bg/' .. (half and 'Fenrir_Half' or key) .. '.png', av, Z.fit(key) end
        if wait then return nil, nil end
    end
    return nil, ICONS .. (half and 'Fenrir_Half' or key) .. '.png', nil
end
function Z.code_of(key)
    if st and st['icon_' .. key] == 'game' then return 'game' end
    local g, k = Z.icon_group(key)
    return g and g[1] .. k or 'classic'
end
function Z.icon_layers(name) local key = name:gsub(' ', ''); return Z.layers(key, Z.code_of(key)) end
function Z.icon_of(name) local _, a = Z.icon_layers(name); return a end
function Z.place(bq, q, b, a, f, x, y, size, alpha, tidy)       -- both pictures, in a square at x, y (tidy: kept inside it)
    if not a then bq.show(false); q.show(false); return end
    f = f or {1, 0, 0, 1, 0, 0}
    local function put(o, s, dx, dy)
        if tidy then s = math.min(s, 1); local m = (1 - s) / 2; dx, dy = clamp(dx, -m, m), clamp(dy, -m, m) end
        local w = math.max(1, math.floor(size * s + 0.5))
        o.set('size', w, w)
        o.set('pos', x + math.floor(size / 2 + dx * size - w / 2 + 0.5), y + math.floor(size / 2 + dy * size - w / 2 + 0.5))
        o.set('alpha', alpha); o.show(true)
    end
    if b then bq.set('path', b); put(bq, f[1], f[2], f[3]) else bq.show(false) end
    q.set('path', a); put(q, f[4], f[5], f[6])
end
function Z.put_icon(bq, q, name, x, y, size, alpha)
    local b, a, f = Z.icon_layers(name)
    Z.place(bq, q, b, a, f, x, y, size, alpha)
end
Z.icons_out = {}
function Z.unpacked(name)                               -- an avatar picture, taken out of icons/a.pack the first time it is wanted
    local to = ICONS .. 'a/' .. name .. '.png'
    if Z.icons_out[name] then return to end
    if windower.file_exists(to) then Z.icons_out[name] = true; return to end
    local at = ICONPACK[name]
    local src = at and io.open(ICONS .. 'a.pack', 'rb')
    if not src then return nil end
    src:seek('set', at[1]); local b = src:read(at[2]); src:close()
    if not b or #b ~= at[2] or b:sub(2, 4) ~= 'PNG' then return nil end
    if not windower.dir_exists(ICONS .. 'a') then windower.create_dir(ICONS .. 'a') end
    local tmp = to .. '.' .. (windower.ffxi.get_player() or {name = 'x'}).name .. '.tmp'      -- each game window writes its own, then moves it into place
    local out = io.open(tmp, 'wb'); if not out then return nil end
    out:write(b); out:close()
    if not os.rename(tmp, to) then os.remove(tmp) end
    Z.icons_out[name] = true
    return to
end
function Z.icon_group(key)                              -- the chosen group and angle, or nil for the game's icon
    local v = st and st['icon_' .. key] or ''
    for _, g in ipairs(ICONSETS[key] or {}) do
        local k = v:match('^' .. g[1] .. '(%d+)$')
        if k and tonumber(k) >= 1 and tonumber(k) <= g[3] then return g, tonumber(k) end
    end
end
Z.WAYS = {[3] = {'Turned Left', 'Front', 'Turned Right'}, [7] = {'Far Left', 'Left', 'A Little Left', 'Front', 'A Little Right', 'Right', 'Far Right'}}
function Z.way(n, k) return (Z.WAYS[n] or {})[k] or ('View ' .. k) end
function R.put(i, x, y, size, alpha)                    -- one of the row's icons
    local e, it = R.icons[i], R.list and R.list[i]
    if not e then return end
    local g = P and P.open and P.geo
    if not it or alpha <= 0 or g and x < g.x + g.w and x + size > g.x and y < g.y + g.h and y + size > g.y then e.q.show(false); e.b.show(false); return end      -- (never over the icon window)
    if it.icon then return Z.put_icon(e.b, e.q, it.icon, x, y, size, alpha) end
    e.b.show(false); e.q.set('path', it.pic); e.q.set('size', size, size); e.q.set('pos', x, y); e.q.set('alpha', alpha); e.q.show(true)
end
-- How the window is laid out while an avatar is out
Z.SHAPES = {{'right', 'Avatar left'}, {'left', 'Avatar right'}, {'down', 'Downward: avatar on top'}, {'up', 'Upward: avatar below'}}
Z.SHAPE_OF = {}; for _, v in ipairs(Z.SHAPES) do Z.SHAPE_OF[v[1]] = v[2] end
function Z.shape_short(v) return ({right = 'Avatar left', left = 'Avatar right', down = 'Downward', up = 'Upward'})[v] or 'Avatar left' end
-- Every word with a capital letter: 'Glowing Frame: On'
function Z.title(t) return ((' ' .. t):gsub('([%s(])(%l)', function(a, b) return a .. b:upper() end)):sub(2) end
-- A setting with several choices: a click opens them under it, a click on one picks it
function Z.unfold(list)
    local out = {}
    for _, c in ipairs(list) do
        out[#out + 1] = c
        if c.pick then
            c[2] = (L.open == c[3] and '- ' or '+ ') .. c[2]
            if L.open == c[3] then
                for _, o in ipairs(c.pick) do out[#out + 1] = {o[1] == c.now and 'on' or 'off', '   ' .. o[2], 'pick', o[1], of = c[3]} end
            end
        end
    end
    return out
end
local function paint_row(r)
    local c, t = L.bg, {225, 225, 225}
    if r.style == 'head' then c, t = L.on, {255, 255, 255}
    elseif r.what and L.hover == r then c = L.hot end
    if r.style == 'on' then t = {255, 215, 90} elseif r.style == 'turn' then t = {130, 200, 255} elseif r.style == 'sure' then c, t = {170, 40, 40}, {255, 255, 255} end
    r.o:bg_color(c[1], c[2], c[3])
    r.o:color(t[1], t[2], t[3])
end
local function fill_menu()
    local left, right = menu_cells()
    left, right = Z.unfold(left), Z.unfold(right)
    local n = math.max(#left, #right)
    for _, r in ipairs(L.rows) do
        local cell = r.line <= n and ((r.col == 1 and left or right)[r.line] or {'off', ''}) or nil
        r.off = not cell
        if cell then
            local wide = r.col == 1 and 24 or 35
            local words = Z.title(cell[2])
            local text = (' %s %s'):format(cell[1] == 'on' and '>' or cell[1] == 'head' and '' or ' ', words)
            if cell[1] == 'head' then text = ' ' .. words end
            text = text:sub(1, wide)
            r.o:text(text .. (' '):rep(wide - #text))
            r.said = text
            r.style, r.what, r.value, r.of, r.folds = cell[1], cell[3], cell[4], cell.of, cell.pick ~= nil
            paint_row(r)
            if r.x then r.o:show() end
        else
            r.style, r.what, r.value = nil, nil, nil
            r.o:hide()
        end
    end
    if L.rect then
        L.rect.h = n * L.rh
        if L.up then                                    -- it stands on the panel: its lower edge stays where it is
            L.rect.y = math.max(0, L.up - L.rect.h)
            for _, r in ipairs(L.rows) do r.y = L.rect.y + (r.line - 1) * L.rh; r.o:pos(r.x, r.y) end
        end
    end
end
local function open_menu(kind)
    close_menu()
    if kind ~= 'avatar' and kind ~= 'row' and kind ~= 'spam' and (not S.name or not has_kind(kind)) then return end
    L.kind, L.avatar, L.rows, L.born, L.open = kind, S.name, {}, os.clock(), nil
    L.spam_for = SPAM[S.name or ''] and S.name or L.spam_for or 'Ifrit'      -- the one that is out, else the last one
    local th = themes.list[st.theme]
    L.bg, L.on = {th.bg[1], th.bg[2], th.bg[3]}, th.on
    L.hot = {math.min(255, th.btn[1] + 40), math.min(255, th.btn[2] + 40), math.min(255, th.btn[3] + 40)}
    for col = 1, 2 do
        for line = 1, MENU_LINES do
            local o = OVER(texts.new, '', {pos = {x = -4000, y = -4000}, bg = {visible = true, alpha = 255, red = L.bg[1], green = L.bg[2], blue = L.bg[3]}, padding = 0,
                flags = {draggable = false, bold = true}, text = {font = 'Consolas', size = math.max(8, math.floor(9 * st.size + 0.5)), alpha = 255, red = 235, green = 235, blue = 235,
                stroke = {width = 0, alpha = 0, red = 0, green = 0, blue = 0}}})
            o:show()
            L.rows[#L.rows + 1] = {o = o, col = col, line = line}
        end
    end
    fill_menu()
    for _, r in ipairs(L.rows) do if not r.off then r.o:show() end end
end
local function anchor() return L.kind == 'row' and L.rect or geo or R.on and R.box or nil end      -- what the menu and the help belong to
local function place_menu()                             -- under the panel (or above it), as soon as Windower has measured the words
    if not L.rows or os.clock() - L.born < 0.05 then return end
    local geo = anchor()
    local at = L.kind == 'row' and 'row' or geo and geo.x .. ',' .. geo.y .. ',' .. geo.h
    if L.rect and L.at == at then return end            -- placed, and the panel still has the same size
    L.at, L.up = at, nil
    local w, h = {}, nil
    for col = 1, 2 do
        local rw, rh = L.rows[(col - 1) * MENU_LINES + 1].o:extents()
        if not rw or rw <= 0 or not rh or rh <= 0 then return end
        w[col], h = rw, math.max(h or 0, rh)
    end
    if not geo then return close_menu() end
    local n = 0
    for _, r in ipairs(L.rows) do if not r.off then n = math.max(n, r.line) end end
    local ws = windower.get_windower_settings()
    local x = clamp(geo.x + geo.w - w[1] - w[2], 0, math.max(0, ws.ui_x_res - w[1] - w[2]))
    local y = geo.y + geo.h + 2
    if y + MENU_LINES * h > ws.ui_y_res and geo.y > n * h then L.up = geo.y - 2; y = L.up - n * h
    elseif y + n * h > ws.ui_y_res then y = math.max(0, ws.ui_y_res - n * h) end
    local q = L.kind == 'row' and R.spots and R.spots[R.pick]
    if q then                                           -- under the icon and beside it: the line stays in sight while you change it
        x = q[1] + q[3] + 6
        if x + w[1] + w[2] > ws.ui_x_res then x = math.max(0, q[1] - 6 - w[1] - w[2]) end
        y = q[2] + q[3] + 8
        if y + (n + 1) * h > ws.ui_y_res then y = math.max(0, q[2] - 8 - n * h) end
    end
    L.rh, L.rect = h, {x = x, y = y, w = w[1] + w[2], h = n * h}
    for _, r in ipairs(L.rows) do
        r.x, r.y, r.w = x + (r.col == 2 and w[1] or 0), y + (r.line - 1) * h, w[r.col]
        r.o:pos(r.x, r.y)
    end
end
local function row_at(x, y)
    local b = L.rect
    if not b or x < b.x or x >= b.x + b.w or y < b.y or y >= b.y + b.h then return nil end
    for _, r in ipairs(L.rows) do if not r.off and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + L.rh then return r end end
end
local function after(list, want) for i, v in ipairs(list) do if (type(v) == 'table' and v[1] or v) == want then v = list[i % #list + 1]; return type(v) == 'table' and v[1] or v end end return list[1] end
local function choose(r)                                -- a click in the menu; it stays open, so you can set several things
    if not r.what or S.demo then return end
    if r.what == 'icon_box' then
        local it = L.kind == 'row' and R.pick and R.list and R.list[R.pick]
        local n = it and it.name or S.name
        close_menu(); P.show(true)
        if n then for _, o in ipairs(P.ORDER) do if o == n then P.sel = n end end end
        P.dirty = true
        return
    end
    local kind = L.kind
    if r.folds then L.open = L.open ~= r.what and r.what or nil; return fill_menu() end
    if kind == 'spam' and r.what ~= 'pick' then
        local key = 'spam_' .. L.spam_for:gsub(' ', '')
        if r.what == 'spampact' then st[key] = r.value == SPAM[L.spam_for] and '' or r.value
        elseif r.what == 'spamdefault' then st[key] = ''
        elseif r.what == 'spamtoggle' then windower.send_command('gs c toggle ConduitSpam') end
        if r.what ~= 'spamtoggle' then Z.send_spam(L.spam_for); save() end
        return fill_menu()
    end
    if r.what == 'pick' then
        local v = r.value
        if r.of == 'row_gap' then st.row_gap = v
        elseif r.of == 'row_fade' then st.row_fade = v
        elseif r.of == 'fen_moon' then st.fen_moon = v; R.looked = nil
        elseif r.of == 'icon_pick' and L.icon_for then
            if v == 'classic' then st['icon_' .. L.icon_for] = 'classic'
            else
                local _, k = Z.icon_group(L.icon_for)
                for _, x in ipairs(ICONSETS[L.icon_for]) do
                    if x[1] == v then
                        local pk = k and math.floor((k - 1) / math.max(1, (Z.icon_group(L.icon_for) or x)[3] - 1) * (x[3] - 1) + 0.5) + 1 or math.ceil(x[3] / 2)
                        st['icon_' .. L.icon_for] = v .. math.max(1, math.min(x[3], pk))       -- (about the same way round as before)
                    end
                end
            end
            R.looked = nil
        elseif r.of == 'icon_way' and L.icon_for then
            local g = Z.icon_group(L.icon_for)
            if g then st['icon_' .. L.icon_for] = g[1] .. v end
            R.looked = nil
        elseif r.of == 'zoom' then Z.zoom_to(v)
        elseif r.of == 'shape' then st.shape = v
        elseif r.of == 'spamfor' then L.spam_for = v
        elseif r.of == 'tp' or r.of == 'hp' then st[fav_key(kind, r.of)] = v end
        L.open, dirty = nil, true
        save()
        return fill_menu()
    end
    if L.kind == 'row' then
        local ws = windower.get_windower_settings()
        if r.what == 'group' then L.group = r.value; return fill_menu()
        elseif r.what == 'shape' then
            st.row_shape, st.row_bends = r.value, ''
            if r.value == 'frame' and st.row_frame == '' then save(); close_menu(); return R.draw_frame() end
        elseif r.what == 'row_draw' then close_menu(); return R.draw_frame()
        elseif r.what == 'row_round' then st.row_round = not st.row_round
        elseif r.what == 'row_gap' then st.row_gap = after({'normal', 'wide', 'tight'}, st.row_gap)
        elseif r.what == 'row_fade' then st.row_fade = st.row_fade >= 1 and 0.6 or st.row_fade > 0.5 and 0.3 or 1
        elseif r.what == 'bend' then local it = R.list[R.pick]; R.turn(it.siphon and 'siphon' or it.name, r.value ~= 'on' and r.value or nil)
        elseif r.what == 'unbend' then st.row_bends = ''
        elseif r.what == 'row_pulse' then st.row_pulse = not st.row_pulse
        elseif r.what == 'row_reverse' then st.row_reverse = not st.row_reverse; R.look(os.clock()); R.pick = #R.list + 1 - R.pick      -- (still the same one)
        elseif r.what == 'row_size' then st.row_size = clamp(math.floor((st.row_size + r.value) * 100 + 0.5) / 100, 0.5, 3)
        elseif r.what == 'row_home' then st.row_x, st.row_y = -1, -1
        elseif r.what == 'row_middle' then R.middle = true
        elseif r.what == 'row_hide' then st.row = false; save(); return close_menu() end
        save()
        return fill_menu()
    end
    if r.what == 'glow' or r.what == 'banner' or r.what == 'back' then
        st[r.what], B.bad, G.bad, BACK.bad = not st[r.what], nil, nil, nil
        save()
        return fill_menu()
    end
    if r.what == 'zoom' then
        local v = Z.view(Z.key()) or {1, 0.5, 0.5}
        Z.zoom_to(v[1] < 1.45 and 1.5 or v[1] < 1.95 and 2 or v[1] < 2.95 and 3 or 1)
        save()
        return fill_menu()
    end
    if r.what == 'release' then close_menu() return release()
    elseif r.what == 'summon' then
        local a = summon_called(r.value)
        if not ask_first(a) then return fill_menu() end
        close_menu()
        return change_to(a)
    end
    if r.what == 'pact' then st[fav_key(kind)] = r.value
    elseif r.what == 'on' or r.what == 'when' then st[fav_key(kind, r.what)] = r.value
    elseif r.what == 'tp' then st[fav_key(kind, 'tp')] = after(TPS, option(kind, 'tp'))
    elseif r.what == 'hp' then st[fav_key(kind, 'hp')] = after(HPS, option(kind, 'hp'))
    elseif r.what == 'auto' then st.auto = true
    elseif r.what == 'layout' then st.layout = st.layout == 'a' and 'b' or 'a'
    elseif r.what == 'second' then return open_menu(kind .. '2')
    elseif r.what == 'remove' then
        st[fav_key(kind)], S.armed = 'none', nil
        save()
        return close_menu()
    end
    S.armed = nil
    save()
    fill_menu()
end

local press, drag = nil, nil
local hover = nil

-- The box that says what a pact does and how its button is set: while the mouse rests on a favorite or on a pact in the menu.
-- One piece of text with a background, made when it is needed, so it covers what other addons have there.
local TIPS = require('tips')
local tip = {}                                          -- o, key (what it is about), text, since (mouse there), born (text set), placed
local function close_tip() if tip.o then tip.o:destroy() end tip = {} end
local function tinted(c, s) return ('\\cs(%d,%d,%d)%s\\cr'):format(c[1], c[2], c[3], s) end
local HELP = {                                          -- the choices in the menu, explained
    foe_auto = 'The enemy you have targeted. If you have none: the enemy your party is fighting.',
    foe_t = 'Only the enemy you have targeted.',
    foe_bt = 'Always the enemy your party is fighting, whatever you have targeted.',
    ally_auto = 'The party member you have targeted, or you if you have none. When it goes off by itself: always you.',
    ally_me = 'You, whatever you have targeted.',
    ally_low = 'The party member in range with the lowest HP.',
    me_auto = 'The game only lets this pact be used on you. Those near the avatar get it too, if it covers an area.',
    click = 'Goes off when you click the button and the timer is ready.',
    wait = 'Click at any time: it goes off as soon as the timer is ready. Click again to cancel.',
    fight = 'Goes off every time the timer is ready while you or the avatar are fighting.',
    keep = 'Goes off when you do not have its buff, in and out of fights.',
    keepfight = 'Goes off when you do not have its buff, only while you or the avatar are fighting.',
    tp = 'By itself it waits until the avatar has this much TP. Click for the next amount.',
    hp = 'By itself it only goes off while the enemy has this much HP. Click for the next amount.',
    auto = 'Everything that goes off by itself is paused. Click to resume.',
    second = 'Another button for this avatar, with its own pact, target and timing.',
    remove = 'Takes this second button away.',
    layout = 'Two buttons of a kind: A makes them half as high, B keeps them full size and makes the panel taller. Click to switch.'}
local function tip_text(kind, p, full, row)
    local WIDE, lines = 46, {}
    local function add(c, s, hang)                      -- one entry, on as many lines as it needs
        local line = ''
        for w in s:gmatch('%S+') do
            if #line + #w + 1 > WIDE and line ~= '' then
                lines[#lines + 1] = {c, line}
                line = (' '):rep(hang or 0) .. w
            else line = line == '' and w or line .. ' ' .. w end
        end
        lines[#lines + 1] = {c, line}
    end
    if row and row.what == 'pick' then
        add(GOLD, Z.title(row.said:gsub('^[%s>]+', '')))
        add(WHITE, 'Click to pick this one.')
    elseif row and row.folds then
        add(GOLD, Z.title(row.said:gsub('^[%s>+-]+', '')))
        add(WHITE, 'Click to see the choices, and click one to pick it.')
    elseif kind == 'spam' then
        local q
        for _, x in ipairs(PACTS[L.spam_for] or {}) do if row and row.what == 'spampact' and x[2] == row.value then q = x end end
        if q then add(GOLD, ('%s: %d MP'):format(q[2], q[3])); add(WHITE, TIPS[q[1]] or ''); add({130, 200, 255}, 'Click: use this one over and over while Astral Conduit lasts.')
        elseif row and row.what == 'spamdefault' then add(GOLD, 'Back to the default'); add(WHITE, 'The one the gearswap starts with.')
        elseif row and row.what == 'spamtoggle' then add(GOLD, 'Spam by itself'); add(WHITE, 'On: the spam starts whenever Astral Conduit is up. A left-click on 1HR does the same.')
        else add(GOLD, '1HR: Astral Conduit'); add(WHITE, 'Pick the pact your avatar uses over and over while Astral Conduit lasts: a rage, or a ward like Mewing Lullaby. Saved for each avatar.') end
    elseif kind == 'row' then
        local a
        for _, q in ipairs(R.SHAPES) do if q[1] == (row and row.what == 'shape' and row.value or st.row_shape) then a = q end end
        if row and (row.what == 'bend' or row.what == 'unbend') then
            add(GOLD, row.what == 'unbend' and 'Undo all the turns' or row.value == 'on' and 'Straight on' or 'Part here')
            add(WHITE, row.what == 'unbend' and 'One straight line again.' or row.value == 'on' and 'The line goes on as it came.' or 'The line turns at this one: those after it go the new way. You can let it turn at several.')
        elseif row and row.what == 'row_pulse' then add(GOLD, 'Pulse of light'); add(WHITE, 'A light that runs through them, in the colour of each.')
        elseif row and row.what == 'group' then add(GOLD, choice(R.GROUPS, row.value)[2]); add(WHITE, 'Click to see these layouts.')
        elseif row and row.what == 'row_round' then add(GOLD, 'Spread'); add(WHITE, 'Close together at the place you drag them to, or with equal spaces all the way round.')
        elseif row and row.what == 'row_draw' then add(GOLD, 'Draw the frame'); add(WHITE, 'Then press the left button at one corner, drag to the other and let go.')
        elseif row and row.what == 'icon_box' then add(GOLD, 'Choose icons'); add(WHITE, 'Opens a window with every picture each avatar can have, with its background: click one to use it. Also //avh icons.')
        elseif row and (row.what == 'icon_pick' or row.of == 'icon_pick') then add(GOLD, 'Icon'); add(WHITE, 'Which picture this avatar has in the row and on the panel: a portrait or a close-up from its model, in any of its poses, or the game\'s own icon. Pick the angle under it.')
        elseif row and (row.what == 'icon_way' or row.of == 'icon_way') then add(GOLD, 'Angle'); add(WHITE, 'Which way round the avatar is turned in its icon.')
        elseif row and (row.what == 'fen_moon' or row.of == 'fen_moon') then add(GOLD, 'Fenrir moon'); add(WHITE, 'The moon behind Fenrir in his icon: full or half.')
        elseif row and row.what == 'row_fade' then add(GOLD, 'Mouse away'); add(WHITE, 'How well you see the icons while the mouse is somewhere else. They light up when you come near.')
        elseif row and row.what == 'row_reverse' then add(GOLD, 'Order'); add(WHITE, 'Turns the order round, so the last one comes first.')
        elseif row and row.what ~= 'shape' then add(GOLD, 'Only for these icons'); add(WHITE, 'The panel you get with an avatar out keeps its own size and place.')
        else add(GOLD, a[2]); add(WHITE, a[3]) end
        add({150, 150, 150}, 'Drag an icon to move them all. Ctrl + wheel: size.')
    elseif kind == 'favor' then for _, l in ipairs(Z.favor_text()) do add(l[1], l[2], 2) end
    elseif kind == 'apogee' then
        add(GOLD, 'Apogee'); add(WHITE, 'Your next blood pact has no recast, but costs half as much MP again. Lasts a minute or until you use one.')
        if S.apogee then add(GREEN, 'On: use a pact now.')
        elseif (S.apo or 0) > 0 then add({130, 200, 255}, ('Ready in %d:%02d.'):format(math.floor(S.apo / 60), S.apo % 60))
        else add({150, 150, 150}, 'Click: use it.') end
    elseif kind == 'release' then
        add(GOLD, 'Release'); add(WHITE, 'Sends ' .. (S.name or 'your avatar') .. ' away.')
        if Z.release_sure() then add(RED, 'Click again to release it.') else add({150, 150, 150}, 'Click, then click again when it asks "Sure?".') end
    elseif kind == 'siphon' then
        add(GOLD, 'Elemental Siphon')
        add(WHITE, 'Gets MP back from a spirit. Puts your avatar away, summons the spirit that gives the most MP for the day and weather, siphons it, and brings your avatar back.')
        if (S.siphon or '-') ~= '-' then add(GOLD, 'Going, with the ' .. S.siphon:gsub('_', ' ') .. '.')
        elseif (S.siph or 0) > 0 then add({130, 200, 255}, ('Ready in %d:%02d.'):format(math.floor(S.siph / 60), S.siph % 60))
        else add({150, 150, 150}, 'Click: do it (about 12 seconds; stand still).') end
    elseif kind == 'avatar' then
        local a = row and row.what == 'summon' and summon_called(row.value)
        if a and squeezed(a[1]) == squeezed(S.name) then add(GOLD, a[1]); add(WHITE, 'Already out.')
        elseif a and (a.flow or a.foe) then
            add(GOLD, a[1] .. (a.flow and ': uses your 1HR' or ': ' .. a[3] .. ' MP'))
            add(WHITE, a.flow and 'Releases the one that is out, uses Astral Flow if it is not up yet, then summons this one.' or 'Releases the one that is out, then summons this one.')
            for _, q in ipairs(PACTS[a[1]] or {}) do add(WHITE, q[2] .. ': ' .. (TIPS[q[1]] or '')) end
            local no = cannot(a)
            if no then add(RED, no) else add(GOLD, sure_about(a) and 'Click again to do it.' or 'Click it twice.') end
        elseif a then
            add(GOLD, ('%s: %d MP'):format(a[1], a[3]))
            add(WHITE, S.name and 'Releases the one that is out, then summons this one.' or 'Summons it.')
        elseif row and row.what == 'release' then add(GOLD, 'Release'); add(WHITE, 'Sends it away.')
        elseif row and row.what == 'zoom' then add(GOLD, 'Zoom'); add(WHITE, 'Click: 150%, 200%, 300%, and back. Or scroll over the picture: it goes closer to where the mouse is. Hold the right button and drag to move it. Remembered for each one.')
        elseif row and row.what == 'back' then add(GOLD, 'Behind it'); add(WHITE, 'Each one has its own: embers for Ifrit, snow for Shiva, notes for Siren, bats for Diabolos, a moon for Fenrir, dice for Cait Sith...')
        elseif row and (row.what == 'shape' or row.of == 'shape') then add(GOLD, 'Window layout'); add(WHITE, 'Where the avatar sits in the window: left, right, on top (downward), or at the bottom with the buttons on top (upward). Also //avh window left|right|down|up.')
        elseif row and row.what == 'glow' then add(GOLD, 'Glowing frame'); add(WHITE, 'Fire, ice, darkness... round the whole panel, to suit the avatar that is out.')
        elseif row and row.what == 'banner' then add(GOLD, 'Name banner'); add(WHITE, 'The one round its name.')
        else
            add(GOLD, 'Change avatar')
            add(WHITE, 'Pick the one you want, or release the one that is out.')
        end
    elseif row then                                     -- a choice in the menu
        add(GOLD, (row.value and choice(row.what == 'on' and TARGETS[p[5]] or WHEN, row.value)[2] or row.said or ''):gsub('%s+', ' '))
        add(WHITE, HELP[row.what == 'on' and p[5] .. '_' .. row.value or row.value or row.what] or '')
    elseif not p then
        add(GOLD, 'A second ' .. kind_name(family(kind)) .. ' button')
        add(WHITE, 'Pick its pact in the list. Click beside the list to leave it.')
    else
    add(GOLD, ('%s: %s, %s'):format(p[2], kind_name(kind), p[3] > 0 and p[3] .. ' MP' or 'Astral Flow'))
    add(WHITE, TIPS[p[1]] or '')
    if full then
        local blue, w = {130, 200, 255}, when_of(kind, p)
        add(blue, 'Goes on: ' .. choice(TARGETS[p[5]], option(kind, 'on'))[2], 2)
        add(blue, 'Used: ' .. choice(WHEN, w)[2], 2)
        if by_itself(w) then
            local tp, hp = option(kind, 'tp'), choice(HPS, option(kind, 'hp'))
            if tp > 0 then add(blue, 'Only with avatar TP ' .. tp .. ' or more', 2) end
            if hp[1] ~= 'any' then add(blue, 'Only with enemy HP ' .. hp[2], 2) end
            if not st.auto then add(RED, 'PAUSED: //avh auto to resume', 2) end
        end
        if S.armed and S.armed.kind == kind then add(GOLD, 'Waiting for the timer. Click to stop it.') end
        if not L.rows then add({150, 150, 150}, 'Click: use it. Right-click: change it.') end
    end
    end
    local n, out = 0, {}
    for _, l in ipairs(lines) do n = math.max(n, #l[2]) end
    for i, l in ipairs(lines) do out[i] = tinted(l[1], ' ' .. l[2] .. (' '):rep(n - #l[2] + 1)) end
    return table.concat(out, '\n')
end
local function show_tip(now, held)
    local geo = anchor()
    local kind, p, full, row
    if geo and (S.name or L.rows) and not held then
        if L.rows then                                  -- the menu is open: always there, about what the mouse is on
            kind, p, full = L.kind, L.kind ~= 'avatar' and L.kind ~= 'row' and favorite(L.kind) or nil, true
            local r = L.rect and L.hover
            if r and r.what == 'pact' then
                local q = pact_called(r.value)
                p, full = q, q == p
            elseif r and r.what and (p or kind == 'avatar' or kind == 'row' or kind == 'spam') then row = r end
        elseif (hover == 'siphon' or hover == 'favor' or hover == 'release' or hover == 'apogee') and geo.tiles and geo.tiles[hover] then kind = hover
        elseif hover and geo.tiles and geo.tiles[hover] then kind, p, full = hover, favorite(hover), true end
    end
    if not p and kind ~= 'siphon' and kind ~= 'favor' and kind ~= 'release' and kind ~= 'apogee' and not (kind and L.rows) then if tip.key then close_tip() end return end
    local key = kind .. (row and row.what .. tostring(row.value) or (full and ' set ' or ' menu ') .. (p and p[1] or ''))
    if tip.key ~= key then
        local soon = L.rows or tip.o ~= nil                       -- one is showing already: the next comes without the wait
        close_tip()
        tip.key, tip.since = key, soon and now - 1 or now
    end
    if now - tip.since < 0.35 or tip.looked and now - tip.looked < 0.1 and tip.placed then return end
    local at = table.concat({geo.x, geo.y, geo.h, L.rect and L.rect.y or 0, L.rect and L.rect.h or 0}, ',')
    tip.looked = now
    local text = tip_text(kind, p, full, row)
    if not tip.o then
        local bg = themes.list[st.theme].bg
        tip.o = OVER(texts.new, '', {pos = {x = -4000, y = -4000}, bg = {visible = true, alpha = 255, red = bg[1], green = bg[2], blue = bg[3]}, padding = 0,
            flags = {draggable = false, bold = true}, text = {font = 'Consolas', size = math.max(8, math.floor(9 * st.size + 0.5)), alpha = 255, red = 235, green = 235, blue = 235,
            stroke = {width = 0, alpha = 0, red = 0, green = 0, blue = 0}}})
        tip.o:show()
    end
    if text ~= tip.text then
        tip.o:text(text)
        tip.text, tip.born, tip.placed = text, now, nil
    end
    if tip.at ~= at then tip.placed = nil end           -- the panel or the menu changed size
    if tip.placed or now - tip.born < 0.05 or L.rows and not L.rect then return end
    local w, h = tip.o:extents()
    if not w or w <= 0 or not h or h <= 0 then return end
    local ws = windower.get_windower_settings()         -- above the panel (and the menu), or below when there is no room
    local top, bottom = geo.y, geo.y + geo.h
    if L.rect then top, bottom = math.min(top, L.rect.y), math.max(bottom, L.rect.y + L.rect.h) end
    local y = top - h - 4
    if y < 0 or L.kind == 'row' and bottom + 4 + h <= ws.ui_y_res then y = math.min(bottom + 4, math.max(0, ws.ui_y_res - h)) end
    tip.o:pos(clamp(geo.x + geo.w - w, 0, math.max(0, ws.ui_x_res - w)), y)
    tip.placed, tip.at = true, at
end
local function draw(now)
    if not shown() then
        if L.rows and L.kind ~= 'row' then close_menu() end
        if geo then
            geo = nil
            B.tick(now)
            G.tick(now)
            BACK.tick(now)
            for _, q in ipairs(all) do q.show(false) end
        end
        return
    end
    if not ui then build() end
    local k, th = st.size, themes.list[st.theme]
    local function z(v) return math.floor(v * k + 0.5) end
    local bw = th.border and math.max(1, z(th.border[5])) or 0
    local pad, art = z(6) + bw, z(112)
    local right_w = z(268)
    local with_buttons = st.buttons and S.gs
    local shape = Z.SHAPE_OF[st.shape] and st.shape or 'right'
    local tall_ = shape == 'down' or shape == 'up'                                  -- the avatar above or below the rest
    local doubled = st.favorites and (in_use('rage2') or in_use('ward2'))
    local extra = doubled and st.layout ~= 'a' and z(35) or 0                      -- a second row of favorites
    local ah = tall_ and art or art + extra                                         -- how high the avatar's patch is
    local w = tall_ and pad * 2 + right_w or pad * 2 + art + z(8) + right_w
    local h = (tall_ and pad * 2 + art + z(8) + art + extra or pad * 2 + art + extra) + (with_buttons and z(28) or 0)
    local ws = windower.get_windower_settings()
    st.x = clamp(st.x, 0, math.max(0, ws.ui_x_res - w))
    st.y = clamp(st.y, 0, math.max(0, ws.ui_y_res - h))                            -- its upper edge stays put when the height changes
    local x, y = math.floor(st.x), math.floor(st.y)
    geo = {x = x, y = y, w = w, h = h, buttons = {}}

    box(ui.bg, x, y, w, h, th.bg)
    if th.border then
        local c = th.border
        box(ui.edge[1], x, y, w, bw, c); box(ui.edge[2], x, y + h - bw, w, bw, c)
        box(ui.edge[3], x, y, bw, h, c); box(ui.edge[4], x + w - bw, y, bw, h, c)
    else
        for i = 1, 4 do ui.edge[i].show(false) end
    end

    -- the avatar, on a faint patch of its own colour
    local colour = ELEMENT[S.name or ''] or BLUE
    local ax, ay, rx, ry, btn_y                                                       -- where the avatar, the rest and the buttons go
    if shape == 'right' then ax, ay, rx, ry = x + pad, y + pad, x + pad + art + z(8), y + pad; btn_y = y + pad + art + extra + z(7)
    elseif shape == 'left' then rx, ry, ax, ay = x + pad, y + pad, x + pad + right_w + z(8), y + pad; btn_y = y + pad + art + extra + z(7)
    elseif shape == 'down' then ax, ay, rx, ry = x + pad + math.floor((right_w - art) / 2), y + pad, x + pad, y + pad + art + z(8); btn_y = ry + art + extra + z(7)
    else btn_y = y + pad; rx, ry = x + pad, y + pad + (with_buttons and z(28) or 0); ax, ay = x + pad + math.floor((right_w - art) / 2), ry + art + extra + z(8) end
    box(ui.glow, ax, ay, art, ah, colour, gs('pact') ~= '-' and 60 or 26)
    local key = S.name and (S.look and 'm' .. S.look or S.name:gsub(' ', ''))
    local still = (S.look and (not st.animated or Z.bad == key) or S.name and not S.look and Z.view(key) and not M.shown and not M.blank) and Z.picture(key) or nil      -- (moving: its frames are there at once)
    local file = still or not S.look and S.name and ART .. key .. '.png' or nil
    local arty = ay + math.floor((ah - art) / 2)
    geo.frame = {x = ax, y = ay, w = art, h = ah}
    geo.art = {x = ax, y = arty, w = art, h = art, all = geo.frame}
    local about_to = S.arrived and st.animated and S.name and not S.look and FRAMES[key]     -- its summoning starts next
    if not M.shown and not M.blank and not about_to and file and (S.art_name == S.name or still or windower.file_exists(file)) then
        S.art_name = S.name
        if ui.art_file ~= file and ui.art_key == key then ui.art, ui.art2 = ui.art2, ui.art end        -- the same one, nearer: the old picture stays till the new one is there
        ui.art_file, ui.art_key = file, key
        local at = still and Z.view(key) and geo.frame or geo.art
        ui.art.set('path', file)
        ui.art.set('pos', at.x, at.y)
        ui.art.set('size', at.w, at.h)
        ui.art.show(true)
        if ui.art.ready() then ui.art2.show(false) else M.changed = true end
    else
        ui.art.show(false); ui.art2.show(false)
        ui.art_key = nil
    end
    local behind = st.back and not BACK.bad and S.name and BACK.what(S.look and like(Z.name(S.look)) or S.name) or S.name and st.back and BACK.what(S.name)
    if behind then geo.back = {key = 'back_' .. behind, x = ax, y = arty, w = art, h = art} end
    local low = S.name and st.warn > 0 and S.hpp > 0 and S.hpp <= st.warn
    if low then box(ui.tint, ax, ay, art, ah, {255, 0, 0}, math.floor(50 + 50 * math.sin(now * 7))) else ui.tint.show(false) end

    -- the name, and next to it the two favorites
    local name_w = 13 * k * 0.735 * (st.banner and 10.4 or 9)          -- room for the longest name
    local title = S.look and Z.name(S.look) or S.name and S.name:gsub('(%l)Spirit', '%1 Spirit') or 'No avatar'
    local beside = st.favorites and S.name and (has_kind('rage') or has_kind('ward'))      -- favorites next to it: in the middle of the space left of them
    local tw = math.floor((right_w - name_w - z(4) * 2) / 2)
    local space = beside and right_w - tw * 2 - z(4) or right_w
    local tall = z(31) + extra
    local self = S.look and like(title) or S.name                                  -- whose colours
    local theme = st.banner and S.name and not B.bad and (THEME[self] or THEME[S.name:gsub(' ', '')])
    local tc = low and RED or S.name and (ELEMENT[self] or colour) or GREY
    local glow = st.glow and S.name and not G.bad and (THEME[self] or THEME[S.name:gsub(' ', '')])
    if glow then                                        -- (painted for a panel of 404 x 190 with 26 round it)
        local mx, my = math.floor(w * 26 / 404), math.floor(h * 26 / 190)
        geo.glow = {key = 'glow_' .. glow, x = x - mx, y = y - my, w = w + 2 * mx, h = h + 2 * my}
    end
    if theme then tc = low and RED or mixed(tc, {255, 255, 255}, 0.6) end
    local a, b = title, nil
    local room, WIDE = space * (theme and 0.67 or 1) - (theme and 0 or z(8)), 0.78      -- (a letter's width for its size, with a little to spare)
    if theme and not beside then room = math.min(room, z(105)) end
    if #title * (theme and (extra > 0 and 9.5 or 6.5) or 11.5) * WIDE * k > room then      -- too long for one line: the most even two
        local best
        for at in title:gmatch('()%s') do
            local most = math.max(at - 1, #title - at)
            if not best or most < best then best, a, b = most, title:sub(1, at - 1), title:sub(at + 1) end
        end
    end
    local most = math.max(4, math.floor(room / (math.max(6, 6.5 * k) * WIDE)))      -- (no smaller than can be read)
    if #a > most then a = a:sub(1, most - 1) .. '.' end
    if b and #b > most then b = b:sub(1, most - 1) .. '.' end
    local size = math.floor(math.min((b and (theme and (extra > 0 and 10 or 7) or extra > 0 and 12 or 9.5) or theme and 12 or 13) * k, room / (math.max(#a, b and #b or 0) * WIDE)))
    local line = size * 1.55
    if theme then
        local bw_ = beside and space + z(6) or z(150)
        local bh_ = extra > 0 and math.min(tall + z(4), math.floor(bw_ / (b and 1.7 or 2.0))) or z(43)
        local cx, cy = beside and rx - z(4) + math.floor(space / 2) or rx + math.floor(bw_ / 2), ry + math.floor(tall / 2) - (extra > 0 and 0 or z(1))
        geo.banner = {key = 'banner_' .. theme, x = cx - math.floor(bw_ / 2), y = cy - math.floor(bh_ / 2), w = bw_, h = bh_}
    end
    local nx, ny, how = theme and geo.banner.x + math.floor(geo.banner.w / 2) or beside and rx - z(4) + math.floor(space / 2) or rx, ry + math.floor((tall - line * (b and 2 or 1)) / 2), (beside or theme) and 'mid' or nil
    write(ui.name, a, size, nx, ny, tc, how)
    if b then write(ui.name2, b, size, nx, ny + line, tc, how) else ui.name2.show(false) end
    geo.tiles = {}
    local gap = z(4)
    local tw = math.floor((right_w - name_w - gap * 2) / 2)
    for i, n in ipairs(SLOTS) do
        local t = ui.tiles[n]
        if st.favorites and in_use(n) then
            local fam, second = family(n), #n > 4
            local half = st.layout == 'a' and in_use(fam .. '2')                    -- layout A: two in the height of one
            local th_ = half and z(15) or z(31)
            local tx, ty = rx + right_w - (i % 2 == 1 and 2 or 1) * tw - (i % 2 == 1 and gap or 0), ry + (second and (half and z(16) or z(35)) or 0)
            local s, p = S[fam], favorite(n)
            local c, line = fam == 'rage' and {190, 90, 40} or {50, 130, 110}, math.max(1, z(1))
            local auto = p and by_itself(when_of(n, p))
            local edge = S.flash == n and now < S.flash_till and {255, 255, 255} or S.armed and S.armed.kind == n and {255, 255, 255}
                or auto and (st.auto and GOLD or GREY) or mixed(c, {255, 255, 255}, hover == n and 0.5 or 0.12)
            box(t.edge, tx, ty, tw, th_, edge, 255)
            box(t.back, tx + line, ty + line, tw - line * 2, th_ - line * 2, mixed(c, {0, 0, 0}, 0.78), 255)
            local inner = math.floor((tw - line * 2) * (s > 0 and 1 - math.min(1, s / S[fam .. '_max']) or 1))
            if inner > 0 then box(t.fill, tx + line, ty + line, inner, th_ - line * 2, c, (s > 0 and 70 or 125) + (hover == n and 60 or 0)) else t.fill.show(false) end
            local iw = half and z(13) or z(24)
            Z.put_icon(t.iconbg, t.icon, S.name, tx + z(2), ty + math.floor((th_ - iw) / 2), iw, s > 0 and 130 or 255)
            -- the pact's name: on two lines, or on one when it is half as high
            local a, b = p and p[2] or 'Pick one', nil
            if not half then
                local a1, b1 = a:match('^(.-)%s+(%S+)$')
                if b1 == 'II' or b1 == 'IV' then a1, b1 = a:match('^(%S+)%s+(%S+%s+%S+)$') end      -- Healing / Ruby II
                if a1 then a, b = a1, b1 end
            end
            local room = tw - iw - z(half and 5 or 6)
            local fs = math.min(8 * k, room / (math.max(#a, b and #b or 0) * 0.735))
            local tc, mx = p and (s > 0 and {170, 170, 170} or WHITE) or GREY, tx + z(3) + iw + math.floor(room / 2)
            if b then
                write(t.one, a, fs, mx, ty + z(3), tc, 'mid')
                write(t.two, b, fs, mx, ty + z(15), tc, 'mid')
            else
                write(t.one, a, fs, mx, ty + math.floor((th_ - fs * 1.6) / 2), tc, 'mid')
                t.two.show(false)
            end
            geo.tiles[n] = {x = tx, y = ty, w = tw, h = th_}
            if S.flash == n and now < S.flash_till then S.keep = true end
        else
            for _, q in pairs(t) do q.show(false) end
        end
    end

    -- Elemental Siphon, in the corner of the picture (the gearswap does it, so only with that)
    local u = ui.siphon
    if S.gs or S.demo then
        local iw, b, left = z(20), math.max(1, z(1)), S.siph or 0
        local busy = (S.siphon or '-') ~= '-'
        local sx, sy = ax + z(2), ay + ah - iw - z(2)
        box(u.edge, sx, sy, iw, iw, busy and GOLD or hover == 'siphon' and WHITE or {70, 80, 95}, 255)
        u.icon.set('path', ICONS .. 'Siphon.png')
        u.icon.set('pos', sx + b, sy + b)
        u.icon.set('size', iw - b * 2, iw - b * 2)
        u.icon.set('alpha', left > 0 and 70 or 255)
        u.icon.show(true)
        if left > 0 then write(u.left, left >= 100 and ('%d:%02d'):format(math.floor(left / 60), left % 60) or tostring(left), (left >= 100 and 6 or 7.5) * k, sx + math.floor(iw / 2), sy + z(left >= 100 and 5 or 4), WHITE, 'mid') else u.left.show(false) end
        geo.tiles.siphon = {x = sx, y = sy, w = iw, h = iw}
    else
        for _, q in pairs(u) do q.show(false) end
    end

    -- Avatar's Favor, in the opposite corner: lit while it's on, with how far it has built up under it
    local v = ui.favor
    if S.name and FAVOR.give[S.name] then
        local iw, b = z(20), math.max(1, z(1))
        local fx, fy = ax + art - iw - z(2), ay + z(2)
        local now_, top = Z.favor_tier()
        if S.favor then
            local gw = math.floor(iw * 2.1)
            v.glow.set('path', ICONS .. 'Glow.png'); v.glow.set('color', 255, 225, 130); v.glow.set('size', gw, gw)
            v.glow.set('pos', fx + math.floor((iw - gw) / 2), fy + math.floor((iw - gw) / 2)); v.glow.set('alpha', 150); v.glow.show(true)
        else v.glow.show(false) end
        box(v.edge, fx, fy, iw, iw, Z.favor_sure() and RED or hover == 'favor' and WHITE or S.favor and GOLD or {70, 80, 95}, 255)
        v.icon.set('path', ICONS .. 'Favor.png'); v.icon.set('pos', fx + b, fy + b); v.icon.set('size', iw - b * 2, iw - b * 2); v.icon.set('alpha', Z.favor_sure() and 70 or S.favor and 255 or 90); v.icon.show(true)
        if Z.favor_sure() then write(v.sure, 'Sure?', 6 * k, fx + math.floor(iw / 2), fy + z(5), WHITE, 'mid') else v.sure.show(false) end
        if S.favor then
            box(v.back, fx, fy + iw + b, iw, math.max(2, z(3)), {0, 0, 0}, 190)
            box(v.fill, fx, fy + iw + b, math.max(1, math.floor(iw * now_ / top)), math.max(2, z(3)), now_ >= top and GREEN or GOLD, 255)
        else v.back.show(false); v.fill.show(false) end
        geo.tiles.favor = {x = fx, y = fy, w = iw, h = iw}
    else for _, q in pairs(v) do q.show(false) end end

    -- Release, in the upper left corner: a click asks, a second one does it
    local w_ = ui.release
    if S.name then
        local iw, b, sure = z(20), math.max(1, z(1)), Z.release_sure()
        local fx, fy = ax + z(2), ay + z(2)
        box(w_.edge, fx, fy, iw, iw, sure and RED or hover == 'release' and WHITE or {70, 80, 95}, 255)
        w_.icon.set('path', ICONS .. 'Release.png'); w_.icon.set('pos', fx + b, fy + b); w_.icon.set('size', iw - b * 2, iw - b * 2); w_.icon.set('alpha', sure and 70 or 255); w_.icon.show(true)
        if sure then write(w_.sure, 'Sure?', 6 * k, fx + math.floor(iw / 2), fy + z(5), WHITE, 'mid') else w_.sure.show(false) end
        geo.tiles.release = {x = fx, y = fy, w = iw, h = iw}
    else for _, q in pairs(w_) do q.show(false) end end

    -- Apogee, in the lower right corner: one click uses it
    local u_ = ui.apogee
    if S.name and (S.apo_ok or S.demo) and not S.name:find('Spirit') then
        local iw, b, left = z(20), math.max(1, z(1)), S.apo or 0
        local fx, fy = ax + art - iw - z(2), ay + ah - iw - z(2)
        box(u_.edge, fx, fy, iw, iw, S.apogee and GOLD or hover == 'apogee' and WHITE or {70, 80, 95}, 255)
        u_.icon.set('path', ICONS .. 'Apogee.png'); u_.icon.set('pos', fx + b, fy + b); u_.icon.set('size', iw - b * 2, iw - b * 2)
        u_.icon.set('alpha', S.apogee and math.floor(190 + 65 * math.sin(now * 6)) or left > 0 and 70 or 255); u_.icon.show(true)
        if left > 0 and not S.apogee then write(u_.left, left >= 100 and ('%d:%02d'):format(math.floor(left / 60), left % 60) or tostring(left), (left >= 100 and 6 or 7.5) * k, fx + math.floor(iw / 2), fy + z(left >= 100 and 5 or 4), WHITE, 'mid') else u_.left.show(false) end
        if S.apogee then S.moving = true end
        geo.tiles.apogee = {x = fx, y = fy, w = iw, h = iw}
    else for _, q in pairs(u_) do q.show(false) end end

    -- HP, TP and the two timers
    local line, lc, lbar = status_line()
    local bh = z(16)
    local function bar(n, row, frac, c, left, right, rc)
        local b = ui.bars[n]
        local by = ry + extra + z(35) + row * z(20)
        if math.abs(frac - b.cur) > 0.004 then b.cur = b.cur + (frac - b.cur) * 0.35; S.moving = true else b.cur = frac end
        box(b.back, rx, by, right_w, bh, {0, 0, 0}, 130)
        if b.cur > 0.003 then box(b.fill, rx, by, math.floor(right_w * b.cur), bh, c, 215) else b.fill.show(false) end
        write(b.left, left, 9 * k, rx + z(5), by + z(1), WHITE)
        write(b.right, right, 9 * k, rx + right_w - z(5), by + z(1), rc or WHITE, 'end')
        if lbar == n and line then
            write(b.mid, #line > 27 and line:sub(1, 26) .. '.' or line, 8 * k, rx + math.floor(right_w * 0.49), by + z(2), lc, 'mid')
        else b.mid.show(false) end
        return by
    end
    S.moving, S.keep = S.keep or false, nil
    bar('hp', 0, S.name and S.hpp / 100 or 0, low and {200, 50, 50} or S.hpp <= 50 and {200, 130, 50} or {190, 80, 90}, 'HP', S.name and S.hpp .. '%' or '-')
    local ty = bar('tp', 1, math.min(S.tp, 3000) / 3000, S.tp >= 1000 and {60, 140, 215} or {70, 95, 150}, 'TP', S.name and tostring(S.tp) or '-')
    for i = 1, 2 do box(ui.marks[i], rx + math.floor(right_w * i / 3), ty, math.max(1, z(1)), bh, {255, 255, 255}, 90) end
    local function timer(n, row, title, c)
        local s = S[n]
        bar(n, row, s > 0 and 1 - math.min(1, s / S[n .. '_max']) or 1, s > 0 and mixed(c, {30, 30, 30}, 0.55) or c, title, s > 0 and ('%ds'):format(s) or 'READY', s > 0 and GREY or GREEN)
    end
    timer('rage', 2, 'RAGE', {190, 90, 40})
    timer('ward', 3, 'WARD', {50, 130, 110})

    -- buttons
    local list, total = with_buttons and button_list() or {}, 0
    for i = 1, #list do total = total + SPAN[i] end
    local bx, by, space = x + pad, btn_y, z(4)
    local room = w - pad * 2 - space * (#list - 1)
    for i, b in ipairs(ui.buttons) do
        local it = list[i]
        if it then
            local wide = math.floor(room * SPAN[i] / total)
            local c = it[2] and th.on or th.btn
            if hover == i then c = mixed(c, {255, 255, 255}, 0.18) end
            box(b.back, bx, by, wide, z(21), c, 235)
            write(b.label, it[1], 8.5 * k, bx + wide / 2, by + z(3), it[2] and WHITE or {200, 205, 215}, 'mid')
            geo.buttons[i] = {x = bx, y = by, w = wide, h = z(21), cmd = it[3]}
            bx = bx + wide + space
        else
            b.back.show(false); b.label.show(false)
        end
    end
end

----------------------------------------------------------------------------- finding out what is going on
local function poll()
    if S.demo then return end
    local p = windower.ffxi.get_player()
    S.job = p ~= nil and p.main_job == 'SMN'
    S.down = p ~= nil and (p.status == 2 or p.status == 3)
    if S.calling and (S.name or os.clock() > S.calling.till or not S.calling.began and os.clock() > S.calling.at + 4) then S.calling = nil end
    if not S.job then S.name = nil; return end
    local pet = windower.ffxi.get_mob_by_target('pet')
    if pet and pet.name and (pet.hpp or 0) > 0 then
        if S.name ~= pet.name then
            S.name, S.tp, S.px, S.out = pet.name, 0, nil, os.clock()
            S.arrived = os.clock() > (S.quiet or 0)     -- (not one that was already out when you logged in or zoned)
        end
        S.hpp = pet.hpp
        local look = Z.look(pet)
        if look ~= S.look then S.look, S.art_name = look, nil end
        local gone = S.px and pet.x and (pet.x - S.px) ^ 2 + (pet.y - S.py) ^ 2 or 0
        if gone > 0.02 then S.ran = os.clock() end
        S.px, S.py = pet.x, pet.y
        S.doing = os.clock() - (S.ran or 0) < 0.35 and 'run' or pet.status == 1 and 'battle' or 'idle'
    else
        if S.name then S.gone_at = os.clock() end
        S.name, S.tp, S.arrived, S.look = nil, 0, nil, nil
    end
    local r = windower.ffxi.get_ability_recasts() or {}
    S.siph, S.favor_cd, S.apo = math.ceil(r[175] or 0), math.ceil(r[176] or 0), math.ceil(r[108] or 0)
    S.apo_ok = (p.main_job_level or 0) >= 70
    for n, id in pairs{rage = RAGE, ward = WARD} do
        local s = math.ceil(r[id] or 0)
        if s > S[n] then S[n .. '_max'] = math.max(s, 1) end        -- a new timer started: that is its full length
        S[n] = s
    end
    local on = false
    local buffs = {}
    for _, b in pairs(p.buffs or {}) do buffs[b] = true end
    on = buffs[CONDUIT] or false
    S.favor = buffs[431] or false
    S.apogee = buffs[583] or false
    local f = Z.fav
    if f and f.sure and (not S.favor or os.clock() > f.sure) then f.sure, dirty = nil, true end
    if Z.rel and (not S.name or os.clock() > Z.rel) then Z.rel, dirty = nil, true end
    if f and f.check and os.clock() > f.check then
        f.check = nil
        if S.favor then msg("The game didn't take Avatar's Favor off.") end
    end
    if S.name then Z.favor_look(os.clock(), p) end
    if on and not S.conduit_end then S.conduit_end = os.clock() + 30 elseif not on then S.conduit_end = nil end
    if S.swap then swap_tick(os.clock(), p); S.armed = nil
    elseif S.name then watch(os.clock(), p, pet, buffs) else S.armed = nil end
end

windower.register_event('incoming chunk', function(id, data)
    if not st then return end
    if id == 0x00B then S.zoning = true; press, drag = nil, nil
    elseif id == 0x00A then S.zoning, S.quiet = false, os.clock() + 8
    elseif (id == 0x067 or id == 0x068) and S.job and not S.demo then      -- the avatar's HP and TP (as SMN-HUD reads them)
        local pk = packets.parse('incoming', data)
        if not pk or pk['Message Type'] ~= 0x04 then return end
        local pet, owner = pk['Pet Index'], pk['Owner Index']
        if id == 0x067 then pet, owner = owner, pet end
        local p = windower.ffxi.get_player()
        if not p or owner ~= p.index or pet == 0 then return end
        if pk['Current HP%'] then S.hpp = pk['Current HP%'] end
        if pk['Pet TP'] then S.tp = pk['Pet TP'] end
    end
end)
windower.register_event('status change', function(new) S.cutscene = new == 4 end)

----------------------------------------------------------------------------- demo: made-up numbers, nobody's name
local DEMO = {{'Ifrit', 'Flaming_Crush', 550}, {'Ramuh', 'Volt_Strike', 634}, {'Garuda', 'Hastega_II', 602}, {'Siren', 'Hysteric_Assault', 970},
    {'Shiva', 'Rush', 614}, {'Titan', 'Crag_Throw', 570}, {'Leviathan', 'Spinning_Dive', 582}, {'Fenrir', 'Heavenward_Howl', 538},
    {'Diabolos', 'Dream_Shroud', 661}, {'Carbuncle', 'Shining_Ruby', 514}, {'Cait Sith', 'Regal_Gash', 780}, {'Odin', 'Zantetsuken', 670},
    {'Alexander', 'Perfect_Defense', 671}, {'Atomos', 'Deconstruction', 668}}
local function demo_tick(now)                           -- each one: summoned, then a pact, 14 seconds in all
    local t = now - S.demo
    local d = DEMO[math.floor(t / 14) % #DEMO + 1]
    local u = t % 14
    if S.name ~= d[1] then S.name, S.arrived, S.acted, S.look = d[1], true, nil, nil end
    S.hpp, S.tp, S.doing = math.floor(100 - u * 5), math.floor(math.min(3000, u * 260)), 'idle'
    S.rage, S.rage_max, S.ward, S.ward_max = u < 8 and 0 or math.ceil(38 - u), 30, math.ceil(math.max(0, 9 - u)), 30
    local acting = u > 8 and u < 12
    if acting and not S.acted then M.play('p' .. d[3]) end
    S.acted = acting
    S.gs = {me = 'Perp', dt = '0', pet = u > 8 and 'Haste' or 'Auto', acc = '0', lock = '0', favor = 'allout', spam = '0', run = '-',
        pact = acting and d[2] or '-', next = '-'}
end

----------------------------------------------------------------------------- every frame, and the mouse
local last = {poll = 0, draw = 0}
local cmds = {}                                        -- the //avh commands, further down
local dirty, save_at, ctrl = true, nil, false
windower.register_event('prerender', function()
    if not st then return end
    local now = os.clock()
    FRESH.tick()
    if now - last.poll > 0.2 then
        last.poll = now
        poll()
        dirty = true
    end
    if S.demo then demo_tick(now); dirty = true end
    if ui then
        Z.tick(now)
        M.tick(now, S.name, geo and geo.art)
        if M.changed then M.changed, dirty = nil, true end
    end
    if dirty and now - last.draw > 0.03 then
        last.draw = now
        draw(now)
        dirty = S.moving or (geo and st.warn > 0 and S.name and S.hpp <= st.warn) or false
    end
    R.tick(now)
    if ui or B.shown or R.banner then B.tick(now) end
    if ui or G.shown then G.tick(now) end
    if ui then BACK.tick(now) end
    if geo and fit_left > 0 then measure() end
    if L.rows then
        if L.avatar ~= S.name or (L.kind == 'row' and not R.on or L.kind ~= 'row' and not geo) or not st.favorites and L.kind ~= 'avatar' and L.kind ~= 'row' then close_menu() else place_menu() end
        if L.rows and S.sure and now > S.sure_till then S.sure = nil; fill_menu() end
    end
    if P.open then P.tick() end
    show_tip(now, press ~= nil)
    if save_at and now > save_at then save_at = nil; save() end
end)

local function over(x, y, g) g = g or geo; return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
local function button_at(x, y)
    for i, b in pairs(geo and geo.buttons or {}) do if over(x, y, b) then return i, b end end
end
local function tile_at(x, y)
    for n, t in pairs(geo and geo.tiles or {}) do if over(x, y, t) then return n end end
end
local function on_us(x, y) return over(x, y) or tile_at(x, y) ~= nil end
function Z.shape() return geo and geo.frame and geo.frame.h / geo.frame.w or 1 end      -- how tall its patch is
function Z.key() return S.name and (S.look and 'm' .. S.look or S.name:gsub(' ', '')) or nil end
function Z.zoom_to(n)
    local v = Z.view(Z.key()) or {1, 0.5, 0.42}         -- (most heads are above the middle)
    if n <= 1 then v = {1, 0.5, 0.5} end
    Z.set_view(Z.key(), n, v[2], v[3])
end
function Z.wheel(x, y, nearer)                          -- what is under the mouse stays under it
    local key, f = Z.key(), geo.frame
    local v = Z.view(key) or {1, 0.5, 0.5}
    local u, w = (x - f.x) / f.w - 0.5, ((y - f.y) / f.h - 0.5) * Z.shape()
    local z = clamp(v[1] * (nearer and 1.12 or 1 / 1.12), 1, 4)
    if nearer then
        local half = 0.5 / z
        local tall = half * Z.shape()
        local x2, y2 = v[2] + u / v[1] - u / z, v[3] + w / v[1] - w / z
        -- (not past the edge of the picture, unless it was moved there)
        x2 = clamp(x2, math.min(half, v[2]), math.max(1 - half, v[2]))
        y2 = tall < 0.5 and clamp(y2, math.min(tall, v[3]), math.max(1 - tall, v[3])) or v[3]
        Z.set_view(key, z, x2, y2)
    else                                                -- further away: back to the middle bit by bit
        local part = z < 1.04 and 0 or (z - 1) / (v[1] - 1)
        Z.set_view(key, z, 0.5 + (v[2] - 0.5) * part, 0.5 + (v[3] - 0.5) * part)
    end
    dirty, save_at = true, os.clock() + 1
end
function Z.drag(t, x, y)                                -- the right button went down on the picture: dragging moves it, a click opens the menu
    local p = Z.pan
    if t == 0 then
        if not p.going and (math.abs(x - p.x) > 3 or math.abs(y - p.y) > 3) then p.going = true end
        if p.going and p.key and p.key == Z.key() and geo and geo.frame then
            local scale = geo.frame.w * p.v[1]
            Z.set_view(p.key, p.v[1], p.v[2] - (x - p.x) / scale, p.v[3] - (y - p.y) / scale)
            dirty = true
        end
    elseif t == 5 then
        Z.pan = nil
        if p.going then save_at = os.clock() + 0.5
        elseif geo and geo.frame and over(x, y, geo.frame) then open_menu('avatar') end
    elseif t ~= 10 then Z.pan = nil end                 -- (its release got lost)
    return true
end
----------------------------------------------------------------------------- the icon chooser
-- A window with every avatar down the left and every picture it can have on the right: click one to use it.
-- Under the avatars, a big look at the one in use: drag it to move what is behind the avatar (or the avatar), Ctrl + wheel over it to size
-- that. //avh icons, or "Choose Icons" in the right-click menus. Drag it by its title, Ctrl + wheel elsewhere to size the window, Esc or X closes it.
P = {open = false, sel = 'Ifrit', cells = {}, fcells = {}, names = {}, layer = 'bg'}
-- Ready-made places for what is behind the avatar, and the avatar's size: one click, then drag or Ctrl + wheel from there
P.FITS = {{'Centered', {1, 0, 0, 1, 0, 0}}, {'Raised', {1, 0, -0.15, 1, 0, 0}}, {'High', {1, 0, -0.22, 1, 0, 0}}, {'Big And High', {1.15, 0, -0.25, 1, 0, 0}},
    {'Big Behind', {1.3, 0, -0.08, 1, 0, 0}}, {'Bigger, Small Avatar', {1.4, 0, -0.15, 0.9, 0, 0.05}}, {'Biggest, Small Avatar', {1.5, 0, -0.2, 0.85, 0, 0.08}},
    {'Upper Left', {0.9, -0.12, -0.1, 1, 0, 0}}, {'Upper Left, Smaller', {0.8, -0.1, -0.12, 0.95, 0.03, 0.03}}, {'Upper Left, Small', {0.75, -0.15, -0.15, 1, 0.05, 0}},
    {'Corner, Small Avatar', {1.1, -0.12, -0.12, 0.8, 0.1, 0.1}}, {'Corner, Big', {0.9, -0.18, -0.18, 0.85, 0.08, 0.08}}, {'Top Corner', {0.7, -0.22, -0.22, 0.9, 0.05, 0.05}},
    {'Top Corner, Bigger', {0.8, -0.2, -0.2, 0.85, 0.08, 0.08}}, {'Behind, Small Avatar', {1, 0, -0.05, 0.8, 0.1, 0.1}}, {'Raised, Small Avatar', {1, 0, -0.12, 0.9, 0, 0.06}},
    {'Above, Small Avatar', {0.9, 0, -0.12, 0.8, 0, 0.12}}, {'Big, Small Avatar', {1.2, 0, -0.1, 0.75, 0, 0.13}},
    {'Upper Right', {0.9, 0.12, -0.1, 1, 0, 0}}, {'Top Right Corner', {0.7, 0.22, -0.22, 0.9, -0.05, 0.05}}}
P.ORDER = {'Carbuncle', 'Fenrir', 'Ifrit', 'Titan', 'Leviathan', 'Garuda', 'Shiva', 'Ramuh', 'Diabolos', 'Cait Sith', 'Siren', 'Odin', 'Alexander', 'Atomos'}
function P.items(name)                                  -- {code, words} for every choice the avatar has
    local key = name:gsub(' ', '')
    local l = {{'game', "The Game's Original Icon"}, {'classic', "The Game's Icon With Its Background"}}
    for _, g in ipairs(ICONSETS[key] or {}) do
        for k = 1, g[3] do l[#l + 1] = {g[1] .. k, Z.title(g[2] .. ', ' .. Z.way(g[3], k))} end
    end
    return l
end
function P.build()
    if P.ui then return end
    if FRONT and not P.over then P.over = true; FRONT(P.build); P.over = nil; return end
    P.ui = {bg = rect(), edge = {rect(), rect(), rect(), rect()}, bar = rect(), mark = rect(), hover = rect(), mark_in = rect(), hover_in = rect(), fmark = rect(), fmark_in = rect(), mline = rect(), name_on = rect(), moon = {rect(), rect()},
        pv_frame = rect(), pv_back = rect(), pv_bg = picture(), pv_av = picture(), tabs = {rect(), rect(), rect()}}
    P.ui.title, P.ui.close, P.ui.say, P.ui.ftitle, P.ui.ptitle, P.ui.mtitle = label(), label(), label(), label(), label(), label()
    P.ui.moon_t = {label(), label()}
    P.ui.tabs_t = {label(), label(), label()}
    for i = 1, #P.ORDER do P.names[i] = label() end
end
function P.show(on)
    if on then P.build(); P.open, P.dirty = true, true; P.sel = S.name and P.ORDER and (function() for _, n in ipairs(P.ORDER) do if n == S.name then return n end end end)() or P.sel
    else
        P.open, P.move, P.carry = false, nil, nil
        if P.carry_q then P.carry_q[1].show(false); P.carry_q[2].show(false) end
        if not P.ui then return end
        for _, q in pairs(P.ui) do if q.show then q.show(false) else for _, o in pairs(q) do o.show(false) end end end
        for _, q in ipairs(P.names) do q.show(false) end
        for _, c in ipairs(P.cells) do c.pic.show(false); c.bg.show(false) end
        for _, c in ipairs(P.fcells) do c.pic.show(false); c.bg.show(false) end
    end
end
function P.draw()
    P.dirty = false
    local k, th = st.pick_size, themes.list[st.theme]
    local z = function(v) return math.floor(v * k + 0.5) end
    local x, y, pad, cell, gap, cols = st.pick_x, st.pick_y, z(8), z(44), z(4), 10
    local key = P.sel:gsub(' ', '')
    local items = P.items(P.sel)
    local left = z(112)
    local rows = math.ceil(#items / cols)
    local fcols, fcell, fgap = 10, z(36), z(12)
    local ftop = z(24) + (P.sel == 'Fenrir' and z(22) or 0)
    local frows = math.ceil(#P.FITS / fcols)
    local top = ftop + z(16) + frows * (fcell + fgap) + z(18)
    local names_end = z(26) + #P.ORDER * z(19)
    local pv = z(96)
    local w = pad * 2 + left + cols * (cell + gap)
    local h = math.max(names_end + z(24) + pv + z(66), top + rows * (cell + gap)) + z(22) + pad
    local bg = th.bg
    box(P.ui.bg, x, y, w, h, {bg[1], bg[2], bg[3]}, math.max(bg[4] or 200, 225))
    local e = th.border or {150, 160, 180, 255, 1}
    local b = e[5] or 1
    box(P.ui.edge[1], x, y, w, b, e); box(P.ui.edge[2], x, y + h - b, w, b, e); box(P.ui.edge[3], x, y, b, h, e); box(P.ui.edge[4], x + w - b, y, b, h, e)
    box(P.ui.bar, x + b, y + b, w - b * 2, z(20), th.btn)
    write(P.ui.title, 'Avatar Icons: ' .. P.sel, 10 * k, x + pad, y + z(3), GOLD)
    write(P.ui.close, 'X', 10 * k, x + w - pad - z(8), y + z(3), P.hover == 'close' and RED or WHITE)
    P.geo = {x = x, y = y, w = w, h = h, bar = {x = x, y = y, w = w, h = z(20)}, close = {x = x + w - pad - z(14), y = y, w = z(20), h = z(20)}, names = {}, cells = {}, moon = {}, tabs = {}}
    for i, n in ipairs(P.ORDER) do                      -- the avatars
        local ny = y + z(26) + (i - 1) * z(19)
        write(P.names[i], n, 10 * k, x + pad + z(4), ny, n == P.sel and GOLD or P.hover == 'n' .. i and WHITE or {170, 175, 190})
        P.geo.names[i] = {x = x + pad, y = ny - z(1), w = left - z(8), h = z(18)}
        if n == P.sel then box(P.ui.name_on, x + pad, ny - z(1), left - z(8), z(18), th.on, 120) end
    end
    local cur = st['icon_' .. key] or 'classic'
    -- the one in use, big: drag it, Ctrl + wheel over it
    local cw = left - z(8)
    local px, py = x + pad + math.floor((cw - pv) / 2), y + names_end + z(24)
    write(P.ui.mtitle, 'Make Your Own', 9 * k, x + pad + z(2), py - z(16), GOLD)
    box(P.ui.mline, x + pad, py - z(4), cw, math.max(1, z(1)), {90, 95, 115})
    box(P.ui.pv_frame, px - 1, py - 1, pv + 2, pv + 2, P.hover == 'pv' and WHITE or {90, 95, 115})
    box(P.ui.pv_back, px, py, pv, pv, {16, 18, 26}, 255)
    local lb, la, lf = Z.layers(key, cur, true)
    Z.place(P.ui.pv_bg, P.ui.pv_av, lb, la, lf, px, py, pv, 255)
    P.geo.pv = {x = px, y = py, w = pv, h = pv}
    local fits = lf ~= nil
    for i, t in ipairs{{'bg', 'Background'}, {'av', 'Avatar'}, {'reset', 'Reset'}} do
        local tx, ty, ww = x + pad, py + pv + z(6) + (i - 1) * z(20), cw
        local on = P.layer == t[1]
        box(P.ui.tabs[i], tx, ty, ww, z(17), on and th.on or th.btn, fits and 255 or 110)
        write(P.ui.tabs_t[i], t[2], 9 * k, tx + math.floor(ww / 2), ty + z(2), not fits and GREY or P.hover == 't' .. i and GOLD or WHITE, 'mid')
        P.geo.tabs[i] = {x = tx, y = ty, w = ww, h = z(17), v = t[1]}
    end
    if P.sel == 'Fenrir' then                           -- his moon
        for i, m in ipairs{{'full', 'Full Moon'}, {'half', 'Half Moon'}} do
            local mx, my = x + pad + left + (i - 1) * z(96), y + z(26)
            box(P.ui.moon[i], mx, my, z(90), z(18), st.fen_moon == m[1] and th.on or th.btn)
            write(P.ui.moon_t[i], m[2], 9 * k, mx + z(8), my + z(2), WHITE)
            P.geo.moon[i] = {x = mx, y = my, w = z(90), h = z(18), v = m[1]}
        end
    else for i = 1, 2 do P.ui.moon[i].show(false); P.ui.moon_t[i].show(false) end end
    local said, marked
    -- the ready-made places, each shown with the icon in use
    write(P.ui.ftitle, 'Ready-Made Layouts' .. (fits and ': Click One, Or Drag It Into The Frame' or " (Not For The Game's Icons)"), 9 * k, x + pad + left, y + ftop + z(1), GOLD)
    write(P.ui.ptitle, 'Pictures: Click One, Or Drag It Into The Frame', 9 * k, x + pad + left, y + top - z(17), GOLD)
    P.geo.fits = {}
    local now_f = Z.fit(key)
    local function same(a, b) for j = 1, 6 do if math.abs(a[j] - b[j]) > 0.004 then return false end end return true end
    local fmark
    for i = 1, math.max(#P.FITS, #P.fcells) do
        local c = P.fcells[i]
        if not c then local bq = OVER(picture, true); c = {bg = bq, pic = OVER(picture, true)}; P.fcells[i] = c end
        local f = P.FITS[i]
        if f and fits then
            local cx, cy = x + pad + left + fgap / 2 + ((i - 1) % fcols) * (fcell + fgap), y + ftop + z(18) + fgap / 2 + math.floor((i - 1) / fcols) * (fcell + fgap)
            Z.place(c.bg, c.pic, lb, la, f[2], cx, cy, fcell, 255)
            P.geo.fits[i] = {x = cx, y = cy, w = fcell, h = fcell, fit = f}
            if same(f[2], now_f) then fmark = {cx, cy} end
            if P.hover == 'f' .. i then said = f[1] .. ': Click To Use It, Then Fine-Tune With The Big One.' end
        else c.pic.show(false); c.bg.show(false) end
    end
    if fmark then box(P.ui.fmark, fmark[1] - z(2), fmark[2] - z(2), fcell + z(4), fcell + z(4), GOLD, 255); box(P.ui.fmark_in, fmark[1], fmark[2], fcell, fcell, {bg[1], bg[2], bg[3]}, 255)
    else P.ui.fmark.show(false); P.ui.fmark_in.show(false) end
    for i = 1, math.max(#items, #P.cells) do             -- the pictures, each with what is behind it, as it would be
        local c = P.cells[i]
        if not c then local bq = OVER(picture, true); c = {bg = bq, pic = OVER(picture, true)}; P.cells[i] = c end
        local it = items[i]
        if it then
            local cx, cy = x + pad + left + ((i - 1) % cols) * (cell + gap), y + top + math.floor((i - 1) / cols) * (cell + gap)
            local cb, ca, cf = Z.layers(key, it[1], true)
            Z.place(c.bg, c.pic, cb, ca, cf, cx, cy, cell, 255, true)
            P.geo.cells[i] = {x = cx, y = cy, w = cell, h = cell, code = it[1]}
            if it[1] == cur then box(P.ui.mark, cx - z(2), cy - z(2), cell + z(4), cell + z(4), GOLD); box(P.ui.mark_in, cx, cy, cell, cell, {bg[1], bg[2], bg[3]}, 255); marked = true end
            if P.hover == i then box(P.ui.hover, cx - z(2), cy - z(2), cell + z(4), cell + z(4), WHITE); box(P.ui.hover_in, cx, cy, cell, cell, {bg[1], bg[2], bg[3]}, 255); said = it[2] end
        else c.pic.show(false); c.bg.show(false) end
    end
    if P.hover == nil or type(P.hover) ~= 'number' then P.ui.hover.show(false); P.ui.hover_in.show(false) end
    if not marked then P.ui.mark.show(false); P.ui.mark_in.show(false) end
    if P.hover == 'pv' then
        said = fits and ('Drag: Move The ' .. (P.layer == 'av' and 'Avatar' or 'Background') .. '.  Ctrl + Wheel: Make It Bigger Or Smaller.')
            or "The Game's Own Icon Can't Be Moved Or Sized: Pick One Of The Others."
    elseif P.hover == 't3' then said = 'Put This Icon Back As It Was.' end
    local now_it; for _, it in ipairs(items) do if it[1] == cur then now_it = it end end
    write(P.ui.say, said or ('Now: ' .. (now_it and now_it[2] or "The Game's Icon")), 9 * k, x + pad + left, y + h - z(18), said and WHITE or {170, 175, 190})
end
P.queue = {}
function P.later(name)                                  -- pictures come out of the pack a few at a time
    if Z.icons_out[name] or windower.file_exists(ICONS .. 'a/' .. name .. '.png') then return Z.unpacked(name) end
    P.queue[name] = true
    return nil
end
function P.tick()
    local n = 0
    for name in pairs(P.queue) do
        Z.unpacked(name); P.queue[name] = nil; n = n + 1; P.dirty = true
        if n >= 6 then break end
    end
    if P.dirty then P.draw() end
end
local function inside(g, x, y) return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
function P.refit(f)                                     -- a changed fit: shown at once everywhere, saved when it rests
    f[1], f[4] = clamp(f[1], 0.3, 2.5), clamp(f[4], 0.3, 2.5)
    for _, i in ipairs{2, 3, 5, 6} do f[i] = clamp(f[i], -0.75, 0.75) end
    Z.set_fit(P.sel:gsub(' ', ''), f)
    P.dirty, R.looked, dirty = true, nil, true
    save_at = os.clock() + 1
end
function P.start_carry(x, y, b, a, f, apply)
    if not P.carry_q then local bq = OVER(picture, true); P.carry_q = {bq, OVER(picture, true)} end      -- (made last, so it is over the window)
    P.carry = {x = x, y = y, b = b, a = a, f = f, apply = apply}
end
function P.mouse(t, x, y, delta)
    local g = P.geo
    if not g then return nil end
    if P.drag then
        if t == 0 then st.pick_x, st.pick_y = x - P.drag[1], y - P.drag[2]; P.dirty = true; return true end
        if t == 2 then P.drag = nil; save(); return true end
    end
    if P.carry then                                     -- a picture or a layout being dragged to the frame
        local c = P.carry
        if t == 0 then
            if math.abs(x - c.x) + math.abs(y - c.y) > 4 then c.moved = true end
            if c.moved then
                local sz = math.floor(g.pv.w * 0.6)
                Z.place(P.carry_q[1], P.carry_q[2], c.b, c.a, c.f, x - math.floor(sz / 2), y - math.floor(sz / 2), sz, 200)
            end
            local over = inside(g.pv, x, y)
            if over ~= c.over then c.over = over; P.hover = over and 'pv' or nil; P.dirty = true end
            return true
        end
        if t == 2 then
            P.carry = nil; P.carry_q[1].show(false); P.carry_q[2].show(false)
            if not c.moved or inside(g.pv, x, y) then c.apply() end
            P.dirty = true
            return true
        end
    end
    if P.move then                                      -- moving the background or the avatar in the big look
        local m = P.move
        if t == 0 then
            local f = {m.f[1], m.f[2], m.f[3], m.f[4], m.f[5], m.f[6]}
            local i = P.layer == 'av' and 5 or 2
            f[i], f[i + 1] = m.f[i] + (x - m.x) / g.pv.w, m.f[i + 1] + (y - m.y) / g.pv.h
            P.refit(f); return true
        end
        if t == 2 then P.move = nil; return true end
    end
    if not inside(g, x, y) then
        if P.hover then P.hover = nil; P.dirty = true end
        return nil
    end
    local hit
    if inside(g.close, x, y) then hit = 'close' end
    for i, r in ipairs(g.names) do if not hit and inside(r, x, y) then hit = 'n' .. i end end
    for i, r in pairs(g.moon) do if not hit and inside(r, x, y) then hit = 'm' .. i end end
    for i, r in pairs(g.tabs) do if not hit and inside(r, x, y) then hit = 't' .. i end end
    if not hit and inside(g.pv, x, y) then hit = 'pv' end
    for i, r in pairs(g.fits or {}) do if not hit and inside(r, x, y) then hit = 'f' .. i end end
    for i, r in pairs(g.cells) do if not hit and inside(r, x, y) then hit = i end end
    local key = P.sel:gsub(' ', '')
    local fits = select(3, Z.layers(key, st['icon_' .. key] or 'classic', true)) ~= nil
    if t == 0 then
        if hit ~= P.hover then P.hover = hit; P.dirty = true end
    elseif t == 1 then
        if hit == 'close' then P.show(false)
        elseif type(hit) == 'number' then
            local code = g.cells[hit].code
            local b, a, f = Z.layers(key, code, true)
            P.start_carry(x, y, b, a, f, function() st['icon_' .. key] = code; R.looked = nil; dirty = true; save_at = os.clock() + 0.5 end)
        elseif hit == 'pv' then if fits then P.move = {x = x, y = y, f = Z.fit(key)} end
        elseif type(hit) == 'string' and hit:sub(1, 1) == 'f' then
            local f = g.fits[tonumber(hit:sub(2))].fit[2]
            local b, a = Z.layers(key, st['icon_' .. key] or 'classic', true)
            P.start_carry(x, y, b, a, f, function() P.refit({f[1], f[2], f[3], f[4], f[5], f[6]}) end)
        elseif type(hit) == 'string' and hit:sub(1, 1) == 't' then
            local v = g.tabs[tonumber(hit:sub(2))].v
            if v == 'reset' then st['fit_' .. key] = ''; R.looked = nil; dirty = true; save_at = os.clock() + 0.5 else P.layer = v end
        elseif type(hit) == 'string' and hit:sub(1, 1) == 'n' then P.sel = P.ORDER[tonumber(hit:sub(2))]; P.hover = nil
        elseif type(hit) == 'string' and hit:sub(1, 1) == 'm' then st.fen_moon = g.moon[tonumber(hit:sub(2))].v; R.looked = nil; dirty = true; save_at = os.clock() + 0.5
        elseif inside(g.bar, x, y) then P.drag = {x - st.pick_x, y - st.pick_y} end
        P.dirty = true
    elseif t == 10 and ctrl and hit == 'pv' then
        if fits then
            local f, i = Z.fit(key), P.layer == 'av' and 4 or 1
            f[i] = math.floor((f[i] + (delta > 0 and 0.05 or -0.05)) * 100 + 0.5) / 100
            P.refit(f)
        end
    elseif t == 10 and ctrl then
        st.pick_size = math.max(0.6, math.min(2.5, math.floor((st.pick_size + (delta > 0 and 0.05 or -0.05)) * 100 + 0.5) / 100)); P.dirty = true; save_at = os.clock() + 1
    end
    return true
end
function cmds.icons() if P.open then P.show(false) else P.show(true) end end

local function resize(step)
    close_menu()
    st.size = clamp(math.floor((st.size + step) * 100 + 0.5) / 100, 0.5, 3)
    dirty, save_at = true, os.clock() + 1
end

-- A button's press and its release belong together: both are for the HUD, or both for the game. (With only one of the two the game thinks the
-- right button is still down, and the mouse turns the camera.)
local held = {}                                         -- button -> true: its press was ours, false: the game's
local function paired(handler)
    return function(t, ...)
        local down, up = (t == 1 or t == 3) and 1 or t == 4 and 4, t == 2 and 1 or t == 5 and 4
        local ours = handler(t, ...)
        if down then held[down] = ours and true or false
        elseif up then
            local was = held[up]
            held[up] = nil
            if was ~= nil then return was or nil end
        elseif t == 0 and (held[1] or held[4]) then return true end
        return ours
    end
end
windower.register_event('mouse', paired(require('ontop').wrap(function(t, x, y, delta, blocked)
    if not st then return end
    if t == 3 then t = 1 end                            -- a double click is two clicks
    if P.open and not L.rect then local r = P.mouse(t, x, y, delta); if r ~= nil then return r end end
    if R.frame_ then return R.frame_mouse(t, x, y) end
    if Z.pan and (t == 0 or t == 5 or t == 10) then return Z.drag(t, x, y) end
    if R.on and not L.rect and R.mouse(t, x, y, delta, blocked) then return true end
    if L.rect then                                      -- the list is open
        local r = row_at(x, y)
        if t == 0 and not press and r ~= L.hover then
            local was = L.hover
            L.hover = r
            if was then paint_row(was) end
            if r then paint_row(r) end
        elseif t == 1 or t == 4 then
            if r then
                if t == 4 then close_menu() else choose(r); dirty = true end
                press = t == 1 and {x = x, y = y, done = true} or nil
                return true
            end
            close_menu()                                -- clicked beside it: closes, and the click counts for what is there
        elseif r and t ~= 2 then return true end
        if r and t == 0 then return end
    end
    if press and press.done then                        -- the rest of a click on the list
        if t == 2 then press = nil end
        return t ~= 0 or nil
    end
    if t == 0 then
        if press then
            if not drag and (math.abs(x - press.x) > 3 or math.abs(y - press.y) > 3) then drag = {x = press.x - (geo and geo.x or st.x), y = press.y - (geo and geo.y or st.y)} end
            if drag then if L.rows then close_menu() end; st.x, st.y, dirty = x - drag.x, y - drag.y, true end
            return true
        end
        local b = button_at(x, y) or tile_at(x, y)
        if b ~= hover then hover, dirty = b, true end
        return
    end
    if t == 2 and press then                            -- let go: a click on a button, or the end of a drag
        local i, b = button_at(x, y)
        if drag then save_at = os.clock() + 0.5
        elseif press.tile then
            if tile_at(x, y) == 'siphon' and press.tile == 'siphon' then cmds.siphon()
            elseif tile_at(x, y) == 'favor' and press.tile == 'favor' then Z.favor_click()
            elseif tile_at(x, y) == 'release' and press.tile == 'release' then Z.release_click()
            elseif tile_at(x, y) == 'apogee' and press.tile == 'apogee' then Z.apogee_click()
            elseif tile_at(x, y) == press.tile then
                if not favorite(press.tile) then open_menu(press.tile)
                else
                    S.flash, S.flash_till, dirty = press.tile, os.clock() + 0.25, true
                    if not S.demo then use_favorite(press.tile) end
                end
            end
        elseif b and i == press.button then if not S.demo then windower.send_command(b.cmd) end
        elseif press.art and geo and over(x, y, geo.frame) then cmds.animated() end
        press, drag = nil, nil
        return true
    end
    if blocked or not on_us(x, y) then return end
    if t == 4 and S.gs and button_at(x, y) == 6 then open_menu('spam'); return true end
    if t == 4 and tile_at(x, y) and tile_at(x, y) ~= 'siphon' and tile_at(x, y) ~= 'favor' and tile_at(x, y) ~= 'release' and tile_at(x, y) ~= 'apogee' then open_menu(tile_at(x, y)); return true end
    if geo.frame and over(x, y, geo.frame) and (t == 4 or t == 5) then
        if t == 4 then Z.pan = {x = x, y = y, key = Z.key(), v = Z.view(Z.key()) or {1, 0.5, 0.5}} end
        return true
    end
    if t == 4 or t == 5 then return true end            -- the rest of the panel: nothing to open, but not for the game either
    if t == 1 then press = {x = x, y = y, tile = tile_at(x, y), button = button_at(x, y), art = geo.frame and over(x, y, geo.frame)}; return true end
    if t == 10 and ctrl then resize(delta > 0 and 0.05 or -0.05); return true end
    if t == 10 and S.name and geo.frame and over(x, y, geo.frame) then Z.wheel(x, y, delta > 0); return true end
end, {
    windows = function() local l = {}; if L.rect then l[#l + 1] = L.rect end; if P.open and P.geo then l[#l + 1] = P.geo end; return l[1] and l or nil end,        -- the list; the panel itself is always there, so it gives way to windows you open
    panel = function(x, y) return st ~= nil and (on_us(x, y) or R.hit(x, y) ~= nil) end,
    busy = function() return press ~= nil or Z.pan ~= nil or R.press ~= nil or R.frame_ ~= nil or P.drag ~= nil or P.move ~= nil or P.carry ~= nil end,
})))
windower.register_event('keyboard', function(key, down)
    if key == 29 or key == 157 then ctrl = down end
    if key == 1 and not L.rect and P.open then if down then P.show(false) end return true end
    if key == 1 and L.rect then                         -- Esc: closes the menu (and only that)
        if down then close_menu(); dirty = true end
        return true
    end
end)

----------------------------------------------------------------------------- the row of icons, while nothing is out
-- Like the icons of AzureBook, Reraise and JobChangePlus: no box, a little faint, and lit when you point at one. The banner of the one you
-- point at comes up over it. Until you drag it somewhere else it stands where the panel will be.
local WEAK = {Light = 'Dark', Dark = 'Light', Fire = 'Ice', Ice = 'Wind', Wind = 'Earth', Earth = 'Lightning', Lightning = 'Water', Water = 'Fire'}
local DAYS = {[0] = 'Fire', 'Earth', 'Water', 'Wind', 'Ice', 'Lightning', 'Light', 'Dark'}
local WEATHERS = {[4] = 'Fire', [6] = 'Water', [8] = 'Earth', [10] = 'Wind', [12] = 'Ice', [14] = 'Lightning', [16] = 'Light', [18] = 'Dark'}
local STORMS = {[178] = 'Fire', [179] = 'Ice', [180] = 'Wind', [181] = 'Earth', [182] = 'Lightning', [183] = 'Water', [184] = 'Light', [185] = 'Dark'}
local SPIRIT = {Fire = 'Fire Spirit', Ice = 'Ice Spirit', Wind = 'Air Spirit', Earth = 'Earth Spirit', Lightning = 'Thunder Spirit', Water = 'Water Spirit',
    Light = 'Light Spirit', Dark = 'Dark Spirit'}
local function best_spirit(p)                           -- the one the gearswap will siphon (see SMN_Core.lua): day and weather
    local info = windower.ffxi.get_info()
    local day, w = DAYS[info.day or -1], info.weather or 0
    local weather, strong = WEATHERS[w - w % 2], w % 2 == 1
    for _, b in pairs(p.buffs or {}) do
        local s, two = STORMS[b], false
        if not s and STORMS[b - 411] then s, two = STORMS[b - 411], true end
        if s then strong = two or weather == s; weather = s end
    end
    local best, worth
    for _, e in ipairs{day or 'Light', weather or 'Light', 'Light', 'Dark', 'Fire', 'Ice', 'Wind', 'Earth', 'Lightning', 'Water'} do
        local a = summon_called(SPIRIT[e])
        if R.known[a[2]] then
            local n, k = e == day and 10 or day and WEAK[day] == e and -10 or 0, strong and 25 or 10
            if weather then n = n + (e == weather and k or WEAK[weather] == e and -k or 0) end
            if not best or n > worth then best, worth = a[1], n end
        end
    end
    return best
end
function R.wanted(now)
    if not st or not st.row or st.always or not S.job or S.demo or S.name or S.zoning or S.cutscene or S.down then return false end
    if S.swap and S.swap.had or (S.siphon or '-') ~= '-' or S.calling and S.calling.had then return false end      -- (only changing)
    return now > (S.quiet or 0) - 6 and now - (S.gone_at or 0) > 0.15
end
function R.build()
    local function blank() return quick(images.new({color = {alpha = 0, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false, visible = false}), true) end
    R.sig = {have = 0}                                  -- (made first, so the icons lie on it; their pictures come when they're needed)
    for i = 1, #FRAMES.banner_sigil.b do R.sig[i] = blank() end
    R.back = BACK.pictures(blank)
    R.glow = quick(images.new({color = {alpha = 0, red = 255, green = 255, blue = 255}, texture = {path = ICONS .. 'Glow.png', fit = false},
        pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false, visible = false}), true)
    for i = 1, #SUMMONS + #ONCE + 1 do
        R.halo = R.halo or {}
        R.halo[i] = blank()
        R.halo[i].set('path', ICONS .. 'Glow.png')
    end
    for i = 1, #SUMMONS + #ONCE + 1 do
        local function pic() return quick(images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
            pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false, visible = false}), true) end
        local b = pic()                                 -- what is behind the avatar first, so it is under it
        R.icons[i] = {b = b, q = pic()}
    end
    local function words(size) return quick(texts.new('', {pos = {x = 0, y = 0}, bg = {visible = false, alpha = 0}, padding = 0, flags = {draggable = false, bold = true},
        text = {font = st.font, size = size, alpha = 255, red = 235, green = 235, blue = 235, stroke = {width = 2, alpha = 255, red = 0, green = 0, blue = 0}}}), true) end
    R.art = blank()
    R.name, R.note, R.time = words(12), words(9), words(8)
    R.built = true
end
function R.hide()
    if not R.on then return end
    BACK.play(R.behind, R.back, nil, 0)
    R.on, R.at, R.press, R.drag, R.banner, R.box = false, nil, nil, nil, nil, nil
    R.glow.show(false); R.name.show(false); R.note.show(false); R.time.show(false); R.art.show(false)
    R.big = nil
    R.no_circle()
    R.no_pulse()
    R.ring, R.inside, R.spots, R.old, R.last = nil, nil, nil, nil, nil
    for _, e in ipairs(R.icons) do e.q.show(false); e.b.show(false) end
end
function R.drop()
    R.end_frame()
    if not R.built then return end
    R.hide()
    for _, q in ipairs{R.glow, R.name, R.note, R.time, R.art} do q.o:destroy() end
    for _, e in ipairs(R.icons) do e.q.o:destroy(); e.b.o:destroy() end
    for _, q in ipairs(R.sig or {}) do q.o:destroy() end
    for _, q in ipairs(R.halo or {}) do q.o:destroy() end
    for _, l in pairs(R.back or {}) do for _, q in ipairs(l) do q.o:destroy() end end
    R.back, R.behind = nil, {}
    R.icons, R.built, R.sig, R.halo = {}, nil, nil, nil
end
local function centred(q, x, y, text)                   -- by its real width: measured for a moment after the words change
    local now = os.clock()
    if q.said ~= text then q.said, q.till = text, now + 0.3 end
    if now < q.till or not q.w or q.w <= 0 then q.w = q.o:extents() or 0 end
    q.set('pos', math.floor(x - q.w / 2), math.floor(y))
end
function R.look(now)                                    -- which there are and whether they can be had, a few times a second
    R.looked = now + 0.25
    if now > (R.spells_at or 0) then R.spells_at, R.known = now + 10, windower.ffxi.get_spells() or {} end
    local p = windower.ffxi.get_player() or {}
    local mp, cool = p.vitals and p.vitals.mp or 0, windower.ffxi.get_spell_recasts() or {}
    local hour = ((windower.ffxi.get_ability_recasts() or {})[0] or 0) == 0 or has_flow(p)
    local l = {}
    for _, g in ipairs{SUMMONS, ONCE} do
        for _, a in ipairs(g) do
            if R.known[a[2]] then
                l[#l + 1] = {a = a, name = a[1], ok = mp >= (a.flow and (p.main_job_level or 99) * 2 or a[3]) and (cool[a[2]] or 0) == 0 and (hour or not a.flow),
                    icon = a[1]}
            end
        end
    end
    local s = S.gs and best_spirit(p)
    if s then l[#l + 1] = {siphon = s, name = s, ok = (S.siph or 0) == 0 and mp >= 10, pic = ART .. s:gsub(' ', '') .. '.png'} end
    if st.row_reverse then for i = 1, math.floor(#l / 2) do l[i], l[#l + 1 - i] = l[#l + 1 - i], l[i] end end
    R.list = l
end
R.GROUPS = {{'rows', 'Rows and columns'}, {'round', 'Round'}, {'square', 'With corners'}, {'move', 'Moving'}, {'around', 'Around an addon'}}
R.SHAPES = {
    {'row', 'One row', 'Side by side, from left to right.', 'rows'},
    {'left', 'Row, to the left', 'Side by side, growing to the left.', 'rows'},
    {'rows2', 'Two rows', 'Two rows, one under the other.', 'rows'},
    {'rows3', 'Three rows', 'Three rows, one under the other.', 'rows'},
    {'bricks', 'Staggered rows', 'Three rows, the middle one shifted by half an icon, like a wall of bricks.', 'rows'},
    {'zigzag', 'Zigzag', 'A row that goes up and down by turns, so it is half as long.', 'rows'},
    {'down', 'Column, downwards', 'One under the other.', 'rows'},
    {'up', 'Column, upwards', 'One over the other, growing upwards.', 'rows'},
    {'cols2', 'Two columns', 'Two columns, side by side.', 'rows'},
    {'cols3', 'Three columns', 'Three columns, side by side.', 'rows'},
    {'arc', 'Half circle', 'An arch, with the name under it.', 'round'},
    {'bowl', 'Half circle, below', 'An arch upside down, with the name in it.', 'round'},
    {'circle', 'Circle', 'A ring, with the name in the middle.', 'round'},
    {'spiral', 'Spiral', 'From the middle outwards.', 'round'},
    {'heart', 'Heart', 'A heart, with the name in the middle.', 'round'},
    {'corner', 'Half square', 'Down one side, then along the bottom.', 'square'},
    {'open', 'Square, open below', 'Up one side, over the top and down the other.', 'square'},
    {'square', 'Square', 'All the way round, with the name in the middle.', 'square'},
    {'block', 'Block', 'As many rows as columns: the smallest one.', 'square'},
    {'diamond', 'Diamond', 'A square on its point, with the name in the middle.', 'square'},
    {'pyramid', 'Pyramid', 'One at the top, two under it, then three...', 'square'},
    {'vee', 'V', 'Down to the middle and up again, with the name between.', 'square'},
    {'wave', 'Wave', 'A row that floats gently up and down.', 'move'},
    {'magic', 'Summoning circle', 'A ring that turns slowly round a glowing summoning circle, in the colour of the avatar you point at. It stands still while the mouse is on it.', 'move'},
    {'rings', 'Two rings', 'One ring in another, turning opposite ways. They stand still while the mouse is on them.', 'move'},
    {'carousel', 'Carousel', 'They go round as on a merry-go-round: big in front, small at the back. It stands still while the mouse is on it.', 'move'},
    {'map', 'MiniMap', 'Along the edge of your minimap, whatever its shape. Follows it when you move it. Drag an icon to slide them along it.', 'around'},
    {'gear', 'EquipViewerPlus', 'Along the edge of EquipViewerPlus. Follows it when you move it. Drag an icon to slide them along it.', 'around'},
    {'frame', 'A frame you draw', 'For any other addon or game window: draw a frame round it with the mouse, and they stand along it. It stays where you drew it.', 'around'}}
R.around = require('around')
R.TURNING = {magic = 0.16, rings = 0.16, carousel = 0.22}  -- how fast
function R.shape(key) for _, a in ipairs(R.SHAPES) do if a[1] == key then return a end end return R.SHAPES[1] end
-- where each one stands, counted from the first; how the banner goes: 'over' the icon, at its 'side', or in the 'middle' (where, and how wide)
R.DIRS = {right = {1, 0}, left = {-1, 0}, down = {0, 1}, up = {0, -1}}
R.LINES = {row = 'right', wave = 'right', left = 'left', down = 'down', up = 'up'}           -- the layouts that are a line, and which way
function R.bends()                                      -- where the line turns: avatar -> direction
    if R.bent ~= st.row_bends then
        R.bent, R.turns = st.row_bends, {}
        for name, d in st.row_bends:gmatch('([^:;]+):(%a+)') do if R.DIRS[d] then R.turns[name] = d end end
    end
    return R.turns
end
function R.heading(name)                                -- which way the line goes when it gets to that one
    local d, turns = R.LINES[st.row_shape], R.bends()
    for _, it in ipairs(R.list or {}) do
        if it.name == name or it.siphon and name == 'siphon' then return d end
        d = turns[it.siphon and 'siphon' or it.name] or d
    end
    return d
end
function R.turn(name, d)                                -- nil: straight on
    local turns, l = R.bends(), {}
    turns[name] = d
    for k, v in pairs(turns) do l[#l + 1] = k .. ':' .. v end
    table.sort(l)
    st.row_bends = table.concat(l, ';')
end
function R.along(path, n, closed, from)                 -- n places at equal distances along a line of points
    local at, l, j = {0}, {}, 1
    for i = 2, #path do at[i] = at[i - 1] + math.sqrt((path[i][1] - path[i - 1][1]) ^ 2 + (path[i][2] - path[i - 1][2]) ^ 2) end
    local whole = at[#path]
    for i = 1, n do
        local d = closed and (((i - 1) / n + (from or 0)) % 1) * whole or whole * (n > 1 and (i - 1) / (n - 1) or 0)
        if at[j] > d then j = 1 end
        while j < #path - 1 and at[j + 1] < d do j = j + 1 end
        local f = at[j + 1] > at[j] and (d - at[j]) / (at[j + 1] - at[j]) or 0
        l[i] = {path[j][1] + (path[j + 1][1] - path[j][1]) * f, path[j][2] + (path[j + 1][2] - path[j][2]) * f}
    end
    return l, whole
end
local function outline(f, steps) local l = {}; for i = 0, steps do l[i + 1] = {f(i / steps)} end return l end
R.DRAWN = {                                             -- the drawn ones, in any size: the places, where the name goes, the middle, how wide it is there
    spiral = function(n) return R.along(outline(function(t) local a = 1.2 + t * math.sqrt(n) * 3.1; return a * math.cos(a), a * math.sin(a) end, 120), n), 'top' end,
    heart = function(n)
        return R.along(outline(function(t) local a = t * 2 * math.pi
            return 16 * math.sin(a) ^ 3, -(13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)) end, 120), n, true), 'middle', 0, -1.5, 22
    end,
    square = function(n) return R.along({{0, 0}, {1, 0}, {1, 1}, {0, 1}, {0, 0}}, n, true), 'middle', 0.5, 0.5, 0.95 end,
    diamond = function(n) return R.along({{0, -1}, {1.15, 0}, {0, 1}, {-1.15, 0}, {0, -1}}, n, true), 'middle', 0, 0, 1.3 end,
    pyramid = function(n)
        local l, row = {}, 1
        while #l < n do
            local here = math.min(row, n - #l)
            for i = 1, here do l[#l + 1] = {i - (here + 1) / 2, row} end
            row = row + 1
        end
        return l, 'top'
    end,
    vee = function(n)
        local l, half = {}, (n - 1) / 2
        for i = 0, n - 1 do l[i + 1] = {i, (half - math.abs(i - half)) * 0.62} end
        return l, 'middle', half, half * 0.62 * 0.1, half
    end}
function R.drawn(shape, n)                              -- worked out once: made just so big that no two touch
    R.kept = R.kept or {}
    local key = shape .. n
    if not R.kept[key] then
        local l, how, mx, my, wide = R.DRAWN[shape](n)
        local near = math.huge
        for i = 1, n do for j = i + 1, n do
            local dx, dy = math.abs(l[i][1] - l[j][1]), math.abs(l[i][2] - l[j][2])
            near = math.min(near, math.max(dx, dy, math.sqrt(dx * dx + dy * dy) * 0.88))
        end end
        local f, x, y = near < math.huge and near > 0 and 1 / near or 1, l[1][1], l[1][2]
        for _, o in ipairs(l) do o[1], o[2] = (o[1] - x) * f, (o[2] - y) * f end
        R.kept[key] = {l, how, mx and (mx - x) * f, my and (my - y) * f, wide and wide * f}
    end
    return R.kept[key]
end
function R.places(shape, n, u, size, now)               -- u: from one icon to the next
    local l, how, mx, my, wide = {}, 'over', nil, nil, nil
    if R.shape(shape)[4] == 'around' then shape = 'row' end                 -- (that addon isn't there)
    if R.LINES[shape] then
        local d, turns, x, y = R.LINES[shape], R.bends(), 0, 0
        how = {}
        for i = 1, n do
            local came, it = d, R.list[i]
            d = turns[it.siphon and 'siphon' or it.name] or d
            local flat = R.DIRS[came][1] ~= 0 and (R.DIRS[d][1] ~= 0 or d == 'down') or came == 'up' and R.DIRS[d][1] ~= 0     -- is there room over it
            how[i] = flat and 'over' or 'side'
            l[i] = {x, y + (shape == 'wave' and st.animated and R.DIRS[d][1] ~= 0 and math.sin(now * 1.8 - i * 0.55) * size * 0.16 or 0)}
            x, y = x + R.DIRS[d][1] * u, y + R.DIRS[d][2] * u
        end
    elseif shape == 'rows2' or shape == 'rows3' or shape == 'bricks' or shape == 'block' then
        local rows = shape == 'rows2' and 2 or shape == 'block' and math.max(1, math.floor(math.sqrt(n) + 0.5)) or 3
        local long = math.ceil(n / rows)
        for i = 1, n do
            local row = math.floor((i - 1) / long)
            l[i] = {((i - 1) % long + (shape == 'bricks' and row == 1 and 0.5 or 0)) * u, row * u}
        end
        how = 'top'
    elseif shape == 'cols2' or shape == 'cols3' then
        local long = math.ceil(n / (shape == 'cols2' and 2 or 3))
        for i = 1, n do l[i] = {math.floor((i - 1) / long) * u, (i - 1) % long * u} end
        how = 'beside'
    elseif shape == 'zigzag' then
        for i = 1, n do l[i] = {(i - 1) * u * 0.56, (i - 1) % 2 * u} end
        how = 'top'
    elseif R.DRAWN[shape] then
        local d = R.drawn(shape, n)
        for i, o in ipairs(d[1]) do l[i] = {o[1] * u, o[2] * u} end
        return l, d[2], d[3] and d[3] * u + size / 2, d[4] and d[4] * u + size / 2, d[5] and d[5] * u - size
    elseif shape == 'bowl' then
        local r = math.max(u, (n - 1) * u / math.pi)
        for i = 1, n do local a = math.pi * (n > 1 and (i - 1) / (n - 1) or 0.5); l[i] = {r - r * math.cos(a), r * math.sin(a)} end
        how, mx, my, wide = 'middle', r + size / 2, r * 0.22 + size / 2, 2 * r - size * 1.3
    elseif shape == 'rings' then                        -- a third of them inside; the place is the top of the outer ring
        local inner = n > 5 and math.floor(n * 0.34 + 0.5) or 0
        local outer = n - inner
        local r2 = inner > 0 and math.max(u * 0.62, u / (2 * math.sin(math.pi / math.max(inner, 2)))) or 0
        local r = math.max(r2 + u * 1.12, outer > 1 and u / (2 * math.sin(math.pi / outer)) or u)
        for i = 1, n do
            local out = i <= outer
            local a = out and (R.spin or 0) + 2 * math.pi * (i - 1) / outer or -1.6 * (R.spin or 0) + 2 * math.pi * (i - outer - 1) / inner
            local q = out and r or r2
            l[i] = {q * math.sin(a), r - q * math.cos(a)}
        end
        return l, 'top', size / 2, r + size / 2, nil, r
    elseif shape == 'carousel' then                     -- the place is the one in front
        R.oval = R.oval or {}
        if not R.oval.path then R.oval.path = outline(function(t) local a = t * 2 * math.pi; return math.sin(a), 0.4 * math.cos(a) end, 72) end
        local spots, whole = R.along(R.oval.path, n, true, (R.spin or 0) / (2 * math.pi))
        local rx = math.max(u, n * u * 1.06 / whole)
        for i, o in ipairs(spots) do
            local scale = 0.9 + 0.75 * o[2]             -- from 0.6 at the back to 1.2 in front
            l[i] = {o[1] * rx + size * (1 - scale) / 2, (o[2] - 0.4) * rx + size * (1 - scale) / 2, scale}
        end
        return l, 'middle', size / 2, size / 2 - 0.4 * rx, 2 * rx - size * 1.6, nil, {-rx, -0.8 * rx, rx + size, size * 1.15}
    elseif shape == 'corner' then
        local k = math.ceil(n / 2)
        for i = 1, n do l[i] = i <= k and {0, (i - 1) * u} or {(i - k) * u, (k - 1) * u} end
        how, mx, my, wide = 'middle', size / 2 + (n - k + 1) * u / 2, (k - 1) * u / 2, (n - k) * u
    elseif shape == 'open' then
        local k = math.max(1, math.floor(n / 3))        -- a side; the rest goes over the top
        local top = n - 2 * k
        for i = 1, n do l[i] = i <= k and {0, -(i - 1) * u} or i <= k + top and {(i - k) * u, -(k - 1) * u} or {(top + 1) * u, (i - n) * u} end
        how, mx, my, wide = 'middle', (top + 1) * u / 2 + size / 2, -(k - 2) * u / 2 + size / 2, top * u
    elseif shape == 'arc' then
        local r = math.max(u, (n - 1) * u / math.pi)
        for i = 1, n do local a = math.pi * (n > 1 and (i - 1) / (n - 1) or 0.5); l[i] = {r - r * math.cos(a), -r * math.sin(a)} end
        how, mx, my, wide = 'middle', r + size / 2, -r * 0.30 + size / 2, 2 * r - size * 1.3
    elseif shape == 'circle' or shape == 'magic' then
        local r = math.max(u, n * u / (2 * math.pi) * 1.06)
        local turn = shape == 'magic' and (R.spin or 0) or 0
        for i = 1, n do local a = turn + 2 * math.pi * (i - 1) / n; l[i] = {r * math.sin(a), r - r * math.cos(a)} end
        how, mx, my, wide = 'middle', size / 2, r + size / 2, 2 * r - size * 1.25
        return l, how, mx, my, wide, r
    end
    return l, how, mx, my, wide
end
function R.circle(now, cx, cy, d, c, a)                 -- the summoning circle's pictures, one loaded a refresh
    local f = FRAMES.banner_sigil.b
    if R.sig.have < (st.animated and #f or 1) and not R.sig.bad then
        local path = M.file('banner_sigil', 'b', R.sig.have + 1)
        if path then R.sig.have = R.sig.have + 1; R.sig[R.sig.have].set('path', path) else R.sig.bad = true end
    end
    local q = R.sig.have > 0 and R.sig[R.sig.have >= #f and st.animated and math.floor(now * f.fps) % #f + 1 or 1]
    if not q then return end
    q.set('color', c[1], c[2], c[3])
    q.set('size', d, d)
    q.set('pos', math.floor(cx - d / 2), math.floor(cy - d / 2))
    q.set('alpha', a)
    q.show(true)
    if R.sig.on and R.sig.on ~= q then R.sig.on.show(false) end
    R.sig.on = q
end
function R.no_pulse() for _, q in ipairs(R.halo or {}) do q.show(false) end end
-- A pulse of light that runs through them, each in its own colour: how strong it is at number i. It goes round in a ring, along a line
-- it starts again after a breath.
function R.pulse(now, i, n, ring)
    if not st.row_pulse or not st.animated or L.rows then return 0 end
    now = math.floor(now * 20) / 20                     -- (twenty steps a second are plenty)
    local long = ring and n or n + 7
    local at = (now * 7) % long + (ring and 1 or -1)
    local d = at - i
    if ring then d = (d + n / 2) % n - n / 2 end
    return d > 0 and math.exp(-(d / 2.2) ^ 2) or math.exp(-(d / 0.9) ^ 2)      -- (rises fast, trails behind)
end
function R.no_circle()
    if R.sig and R.sig.on then R.sig.on.show(false); R.sig.on = nil end
end
local SPIRIT_OF = {['Fire Spirit'] = 'Ifrit', ['Ice Spirit'] = 'Shiva', ['Air Spirit'] = 'Garuda', ['Earth Spirit'] = 'Titan', ['Thunder Spirit'] = 'Ramuh',
    ['Water Spirit'] = 'Leviathan', ['Light Spirit'] = 'Alexander', ['Dark Spirit'] = 'Odin'}
local function colour_of(name) return ELEMENT[name] or ELEMENT[SPIRIT_OF[name]] or WHITE end
-- The one you picked: the others fade, it grows over a summoning circle in its own colour, and when the avatar is there it bursts and is
-- gone. If nothing comes of it (interrupted, no MP), it shrinks back and the others return.
function R.begin(name, i, now)
    local ws, k, q = windower.get_windower_settings(), st.row_size, R.spots[i]
    local d = 250 * k
    local x, y = q[1] + q[3] / 2, q[2] + q[3] / 2
    local tx, ty = x, y
    if R.ring then tx, ty = R.ring.x, R.ring.y end
    R.big = {name = name, i = i, at = now, x = x, y = y, tx = clamp(tx, d / 2, math.max(d / 2, ws.ui_x_res - d / 2)), ty = clamp(ty, d / 2, math.max(d / 2, ws.ui_y_res - d / 2 - 20 * k)), size = q[3]}
    R.glow.show(false); R.note.show(false); R.time.show(false)
    R.old, R.spots, R.at = R.spots, nil, nil
    R.no_pulse()
end
function R.backdrop(name, x, y, d, a, now)              -- the bats, the moon... behind the one you point at
    local what = st.back and name and BACK.what(name)
    d = math.floor(d)
    BACK.play(R.behind, R.back, what and {key = 'back_' .. what, x = math.floor(x - d / 2), y = math.floor(y - d / 2), w = d, h = d, a = a} or nil, now)
end
function R.perform(now)
    local b, k = R.big, st.row_size
    if S.zoning or S.cutscene or not S.job or S.down then return R.hide() end
    if not b.out and not b.back then
        if S.name then b.out = now
        elseif not S.swap and not (S.calling and now < S.calling.till) then b.back = now end
    end
    local p = math.min(1, (now - b.at) / 0.5)           -- 0: in the row, 1: big
    local fade, burst = 1, 0
    if b.back then p = p * math.max(0, 1 - (now - b.back) / 0.35) end
    if b.out then burst = (now - b.out) / 0.6; fade = math.max(0, 1 - burst) end
    if burst >= 1 or b.back and p <= 0 then
        R.big = nil
        R.art.show(false)
        R.backdrop(nil, 0, 0, 0, 0, now)
        if b.out then R.hide() end
        return
    end
    local e = 1 - (1 - p) ^ 3                           -- (quick, then easing in)
    local x, y = b.x + (b.tx - b.x) * e, b.y + (b.ty - b.y) * e
    local c = colour_of(b.name)
    for i, w in ipairs(R.icons) do                      -- the others
        local q = R.old[i]
        if q and i ~= b.i then
            local a = math.floor(205 * math.max(0, 1 - p * 1.8))
            R.put(i, q[1], q[2], q[3], a)
        end
    end
    local breath = 0.5 + 0.5 * math.sin(now * 4.5)
    R.circle(now, x, y, math.max(2, math.floor(250 * k * (0.25 + 0.75 * e) * (1 + 0.45 * burst))), c, math.floor((200 + 55 * breath) * e * fade))
    local g = math.floor(b.size * 2 + (200 * k - b.size * 2) * e * (0.92 + 0.12 * breath) + 160 * k * burst)
    R.glow.set('color', c[1], c[2], c[3])
    R.glow.set('size', g, g)
    R.glow.set('pos', math.floor(x - g / 2), math.floor(y - g / 2))
    R.glow.set('alpha', math.floor((150 + 90 * breath) * fade))
    R.glow.show(true)
    -- the small icon turns into the avatar itself
    local big = b.size + (118 * k - b.size) * e + 50 * k * burst
    local a = math.max(0, 1 - p * 2)
    do local n = math.floor(big); R.put(b.i, math.floor(x - n / 2), math.floor(y - n / 2), n, math.floor(255 * a)) end
    local n = math.floor(big * (1 + 0.03 * breath))
    R.art.set('path', ART .. b.name:gsub(' ', '') .. '.png')
    R.art.set('size', n, n)
    R.art.set('pos', math.floor(x - n / 2), math.floor(y - n / 2))
    R.art.set('alpha', math.floor(255 * math.min(1, p * 2) * fade))
    R.art.show(true)
    R.backdrop(b.name, x, y, big * 1.5, math.floor(255 * fade), now)
    -- its name under it
    if p > 0.5 and not b.out then
        local bw, bh = math.floor(150 * k), math.floor(65 * k)
        local by = math.floor(y + 62 * k)
        local theme = st.banner and not B.bad and (THEME[b.name:gsub(' ', '')] or THEME[b.name])
        R.banner = theme and {key = 'banner_' .. theme, x = math.floor(x - bw / 2), y = by, w = bw, h = bh} or nil
        local tc = mixed(c, {255, 255, 255}, 0.6)
        R.name.set('text', b.name)
        R.name.set('size', math.max(7, math.floor(12 * k + 0.5)))
        R.name.set('color', tc[1], tc[2], tc[3])
        centred(R.name, x, by + bh / 2 - 9.5 * k, b.name .. 'big' .. k)
        R.name.show(true)
    else R.banner = nil; R.name.show(false) end
end
function R.tick(now)
    if R.big then return R.perform(now) end
    if not R.wanted(now) then return R.hide() end
    if not R.built then R.build() end
    if now > (R.looked or 0) then R.look(now) end
    local k, ws, n = st.row_size, windower.get_windower_settings(), #R.list
    local size, gap = math.floor(30 * k + 0.5), math.floor((st.row_gap == 'tight' and 1 or st.row_gap == 'wide' and 12 or 4) * k + 0.5)
    if n == 0 then return R.hide() end
    -- the summoning circle turns, unless the mouse is on it
    local el = math.min(0.1, now - (R.last or now))
    R.last = now
    local speed = R.TURNING[st.row_shape]
    if speed and st.animated and not R.at and not R.inside and not R.press and not L.rows then R.spin = ((R.spin or 0) + el * speed) % (10 * math.pi) end
    local l, how, mx, my, wide, ring, box
    local round = R.shape(st.row_shape)[4] == 'around' and R.around.places{host = st.row_shape, me = me, frame = st.row_frame, n = n, size = size, u = size + gap, at = st.row_at,
        round = st.row_round, way = R.drag and R.drag.way, W = ws.ui_x_res, H = ws.ui_y_res, now = now} or nil
    if round then
        l, how, box = round, 'out', {math.huge, math.huge, -math.huge, -math.huge}
        for _, o in ipairs(l) do box = {math.min(box[1], o[1]), math.min(box[2], o[2]), math.max(box[3], o[1] + size), math.max(box[4], o[2] + size)} end
    else l, how, mx, my, wide, ring, box = R.places(st.row_shape, n, size + gap, size, now) end
    -- all of it on the screen
    local x0, y0, x1, y1 = 0, 0, size, size
    if box then x0, y0, x1, y1 = box[1], box[2], box[3], box[4]
    elseif ring then x0, x1, y0, y1 = -ring, ring + size, 0, 2 * ring + size
    else for _, o in ipairs(l) do x0, y0, x1, y1 = math.min(x0, o[1]), math.min(y0, o[2]), math.max(x1, o[1] + size), math.max(y1, o[2] + size) end end
    if st.row_shape == 'wave' then y0, y1 = math.floor(y0 / size + 0.5) * size, math.floor(y1 / size + 0.5) * size end
    if R.middle then
        R.middle = nil
        st.row_x, st.row_y = math.max(0, math.floor(ws.ui_x_res / 2 - (x0 + x1) / 2)), math.max(0, math.floor(ws.ui_y_res / 2 - (y0 + y1) / 2))
        save()
    end
    local x = math.floor(math.max(-x0, math.min(ws.ui_x_res - x1, st.row_x >= 0 and st.row_x or st.x)))
    local y = math.floor(math.max(-y0, math.min(ws.ui_y_res - y1, st.row_y >= 0 and st.row_y or st.y)))
    if round then x, y = 0, 0 end
    if not R.on then R.appear = now end                -- (it comes in with a faint glow)
    R.on, R.first, R.box = true, {x = x, y = y}, {x = x + x0, y = y + y0, w = x1 - x0, h = y1 - y0}
    R.turns_in = box and not round and R.box or nil                   -- (it stands still while the mouse is in there)
    if st.row_fade >= 1 then R.near = true end
    R.ring = ring and {x = x + mx, y = y + my, r = ring + size * 0.8} or nil
    local calling = S.calling and now < S.calling.till and S.calling.name or S.swap and S.swap.to[1]
    local lit
    R.spots = {}
    local ap = math.floor(math.min(1, (now - (R.appear or 0)) / 0.45) * 8) / 8        -- coming in: 0 to 1, in steps
    for i, e in ipairs(R.icons) do
        local it = R.list[i]
        if it then
            local ix, iy = math.floor(x + l[i][1]), math.floor(y + l[i][2])
            local size = l[i][3] and math.floor(size * l[i][3] + 0.5) or size
            R.spots[i] = {ix, iy, size}
            local here = R.at == i
            local on = here or calling == it.name
            local w = on and 0 or math.floor(R.pulse(now, i, n, ring) * 16 + 0.5) / 16        -- (in steps: less to tell Windower)
            local big = on and math.floor(size * 1.18) or math.floor(size * (1 + 0.16 * w))
            if ap < 1 and not on then                           -- just come back: a faint glow behind each one, fading
                local c, g = colour_of(it.name), math.floor(size * 1.7)
                R.halo[i].set('color', c[1], c[2], c[3])
                R.halo[i].set('size', g, g)
                R.halo[i].set('pos', ix + math.floor((size - g) / 2), iy + math.floor((size - g) / 2))
                R.halo[i].set('alpha', math.floor(130 * (1 - ap) + 60 * ap * w))
                R.halo[i].show(true)
            elseif w > 0.06 then
                local c, g = colour_of(it.name), math.floor(size * (1.5 + 0.7 * w))
                R.halo[i].set('color', c[1], c[2], c[3])
                R.halo[i].set('size', g, g)
                R.halo[i].set('pos', ix + math.floor((size - g) / 2), iy + math.floor((size - g) / 2))
                R.halo[i].set('alpha', math.floor((it.ok and 235 or 90) * w))
                R.halo[i].show(true)
            else R.halo[i].show(false) end
            do local g = P.open and P.geo; if g and ix < g.x + g.w + size and ix + size * 2 > g.x and iy < g.y + g.h + size and iy + size * 2 > g.y then R.halo[i].show(false) end end
            R.put(i, ix - math.floor((big - size) / 2), iy - math.floor((big - size) / 2), big, calling == it.name and 175 + math.floor(80 * math.sin(now * 9)) or not it.ok and math.floor(80 * ((R.near or L.rows) and 1 or st.row_fade)) or here and 255 or math.floor((205 + math.floor(50 * w)) * ((R.near or L.rows) and 1 or st.row_fade) * (0.3 + 0.7 * ap)))
            if on and not (lit and not here) then lit = i end
        else e.q.show(false); e.b.show(false); R.halo[i].show(false) end
    end
    if calling then
        for i, it in ipairs(R.list) do if it.name == calling and it.a then return R.begin(calling, i, now) end end
    end
    local c = WHITE
    if lit then
        c = colour_of(R.list[lit].name)
    end
    if st.row_shape == 'magic' then R.circle(now, x + mx, y + my, math.floor((ring + size * 0.55) / 0.73 * 2), lit and c or {170, 160, 235}, lit and 255 or math.floor(165 * ((R.near or L.rows) and 1 or st.row_fade))) else R.no_circle() end
    if lit then
        local spot = R.spots[lit]
        local size = spot[3]
        local it, g = R.list[lit], math.floor(size * 2.1)
        local sx, sy = spot[1] + size / 2, spot[2] + size / 2
        R.glow.set('color', c[1], c[2], c[3])
        R.glow.set('size', g, g)
        R.glow.set('pos', math.floor(sx - g / 2), math.floor(sy - g / 2))
        R.glow.set('alpha', 210)
        R.glow.show(true)
        R.backdrop(it.name, sx, sy, size * 2.7, 255, now)
        local bw = math.floor(math.min(150 * k, wide and math.max(wide, 90 * k) or 150 * k))
        local bh = math.floor(bw * 0.433)
        local cx, by, note_y
        if type(how) == 'table' then how = how[lit] end
        if how == 'side' then                           -- to the right of it, or to the left when the line goes on there or there's no room
            local mid = 0
            for _, q in ipairs(R.spots) do mid = mid + (q[1] - spot[1]) / n end
            local right, left = sx + size * 0.75 + bw / 2, sx - size * 0.75 - bw / 2
            cx = (mid > 1 and left - bw / 2 >= 0 or right + bw / 2 > ws.ui_x_res) and left or right
            by = math.floor(sy - bh / 2)
            note_y = by + bh
        elseif how == 'top' then                        -- over all of them, or under them when there's no room
            cx = clamp(sx, bw / 2, ws.ui_x_res - bw / 2)
            by = math.floor(y + y0 - bh - 20 * k)
            if by < 0 then by = math.floor(y + y1 + 6 * k) end
            note_y = by + bh - 1 * k
        elseif how == 'out' then                        -- away from the addon they stand round, or over it when there's no room
            local ox, oy = sx - l.cx, sy - l.cy
            local flat = math.abs(oy) / math.max(1, R.box.h) >= math.abs(ox) / math.max(1, R.box.w)
            if flat then
                local under = oy > 0
                if under and sy + size * 0.75 + bh + 18 * k > ws.ui_y_res then under = false elseif not under and sy - size * 0.75 - bh - 16 * k < 0 then under = true end
                cx = clamp(sx, bw / 2, ws.ui_x_res - bw / 2)
                by = math.floor(under and sy + size * 0.65 or sy - size * 0.65 - bh - 15 * k)
            else
                local right = ox > 0
                if right and sx + size * 0.75 + bw > ws.ui_x_res then right = false elseif not right and sx - size * 0.75 - bw < 0 then right = true end
                cx = right and sx + size * 0.75 + bw / 2 or sx - size * 0.75 - bw / 2
                by = math.floor(clamp(sy - bh / 2, 0, ws.ui_y_res - bh - 16 * k))
            end
            note_y = by + bh - 1 * k
        elseif how == 'beside' then                     -- right of all of them, or left
            cx = x + x1 + 8 * k + bw / 2
            if cx + bw / 2 > ws.ui_x_res then cx = x + x0 - 8 * k - bw / 2 end
            by = math.floor(sy - bh / 2)
            note_y = by + bh
        elseif how == 'middle' then
            cx, by = x + mx, math.floor(y + my - bh / 2)
            note_y = by + bh - 4 * k
        else
            cx = clamp(sx, bw / 2, ws.ui_x_res - bw / 2)
            by = math.floor(sy - size / 2 - bh - 5 * k)
            if by < 0 then by = math.floor(sy + size / 2 + 18 * k) end
            note_y = sy + size / 2 + 3 * k
        end
        local theme = st.banner and not B.bad and (THEME[it.name:gsub(' ', '')] or THEME[it.name])
        R.banner = theme and {key = 'banner_' .. theme, x = math.floor(cx - bw / 2), y = by, w = bw, h = bh} or nil
        local bk = bw / 150                             -- (the words as big as the banner)
        local sure = it.a and sure_about(it.a)
        local text = sure and 'Click again' or it.siphon and 'Siphon' or it.name
        R.name.set('text', text)
        R.name.set('size', math.max(7, math.floor(math.min(12, 100 / (#text * 0.78)) * bk + 0.5)))
        local tc = mixed(c, {255, 255, 255}, 0.6)
        R.name.set('color', tc[1], tc[2], tc[3])
        centred(R.name, cx, by + bh / 2 - 9.5 * bk, text .. bk)
        R.name.show(true)
        -- what it costs, or why not
        local note, bad = it.a and (it.a.flow and '1HR: click twice' or it.a.foe and it.a[3] .. ' MP: click twice' or it.a[3] .. ' MP') or it.name, false
        if it.siphon and (S.siph or 0) > 0 then note, bad = ('ready in %d:%02d'):format(math.floor(S.siph / 60), S.siph % 60), true
        elseif not it.ok then bad = true; note = it.a and (cannot(it.a) or 'not ready yet') or 'not enough MP' end
        if calling == it.name then note, bad = 'summoning...', false end
        R.note.set('text', note)
        R.note.set('size', math.max(7, math.floor(9 * k + 0.5)))
        local nc = bad and RED or {225, 225, 225}
        R.note.set('color', nc[1], nc[2], nc[3])
        local half = (R.note.w or 0) / 2
        if how == 'side' then cx = cx > sx and math.max(cx, sx + size * 0.7 + half) or math.min(cx, sx - size * 0.7 - half) end      -- (clear of the icons)
        centred(R.note, clamp(cx, half, math.max(half, ws.ui_x_res - half)), note_y, note .. k)
        R.note.show(true)
    else R.banner = nil; R.glow.show(false); R.name.show(false); R.note.show(false); R.backdrop(nil, 0, 0, 0, 0, now) end
    -- the siphon's timer on its icon
    local at_ = R.list[n].siphon and n or R.list[1].siphon and 1
    if at_ and (S.siph or 0) > 0 and lit ~= at_ then
        R.time.set('text', S.siph >= 100 and ('%d:%02d'):format(math.floor(S.siph / 60), S.siph % 60) or tostring(S.siph))
        R.time.set('size', math.max(6, math.floor(8 * k + 0.5)))
        R.time.set('color', 255, 255, 255)
        centred(R.time, R.spots[at_][1] + size / 2, R.spots[at_][2] + size / 2 - 6 * k, S.siph .. ',' .. k)
        R.time.show(true)
    else R.time.show(false) end
end
function R.hit(x, y)                                    -- which icon
    if not R.on then return nil end
    for i, q in ipairs(R.spots or {}) do if x >= q[1] - 2 and x < q[1] + q[3] + 2 and y >= q[2] - 2 and y < q[2] + q[3] + 2 then return i end end
end
-- Drawing the frame: the next press, drag and release of the left button are for that; the right button gives up.
function R.draw_frame()
    R.frame_ = {sides = {}}
    for i = 1, 4 do R.frame_.sides[i] = quick(images.new({color = {alpha = 235, red = 255, green = 215, blue = 90}, texture = {fit = false}, pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false, visible = false}), true) end
    msg('Draw the frame: press the left button at one corner, drag to the other and let go. Right-click: leave it.')
end
function R.end_frame()
    for _, q in ipairs(R.frame_ and R.frame_.sides or {}) do q.o:destroy() end
    R.frame_ = nil
end
function R.frame_mouse(t, x, y)
    local f = R.frame_
    if t == 4 then f.off = true
    elseif t == 5 and f.off then R.end_frame(); if st.row_frame == '' then st.row_shape = 'row'; save() end
    elseif t == 1 then f.x, f.y = x, y
    elseif f.x and (t == 0 or t == 2) then
        local x0, y0, w, h = math.min(x, f.x), math.min(y, f.y), math.abs(x - f.x), math.abs(y - f.y)
        for i, b in ipairs{{x0, y0, w, 2}, {x0, y0 + h - 2, w, 2}, {x0, y0, 2, h}, {x0 + w - 2, y0, 2, h}} do
            local q = f.sides[i]
            q.set('pos', b[1], b[2]); q.set('size', math.max(1, b[3]), math.max(1, b[4])); q.show(true)
        end
        if t == 2 then
            if w < 20 or h < 20 then f.x = nil; msg('That frame is too small: drag from one corner to the other.')
            else st.row_frame, st.row_shape = ('%d,%d,%d,%d'):format(x0, y0, w, h), 'frame'; R.end_frame(); save() end
        end
    end
    return true
end
function R.mouse(t, x, y, delta, blocked)               -- true: that was for the row
    local i = R.hit(x, y)
    if t == 0 then
        if R.press then
            if not R.drag and (math.abs(x - R.press.x) > 4 or math.abs(y - R.press.y) > 4) then R.drag = {x = R.press.x - R.first.x, y = R.press.y - R.first.y, i = R.press.i, way = R.around.out and R.around.out.way}; R.at = nil end
            if R.drag and R.shape(st.row_shape)[4] == 'around' and R.around.out then st.row_at = R.around.angle(x, y, R.drag.i, #R.list) or st.row_at; return true end
            if R.drag then st.row_x, st.row_y = math.max(0, x - R.drag.x), math.max(0, y - R.drag.y) end
            return true
        end
        if not blocked then R.at = i end
        R.inside = R.ring and (x - R.ring.x) ^ 2 + (y - R.ring.y) ^ 2 < R.ring.r ^ 2 or false
        local b = R.turns_in
        if b then R.inside = x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h end
        b = R.box
        R.near = b and x >= b.x - 40 and x < b.x + b.w + 40 and y >= b.y - 40 and y < b.y + b.h + 40 or false
        return
    end
    if t == 2 and R.press then
        local p = R.press
        R.press = nil
        if R.drag then R.drag, save_at = nil, os.clock() + 0.5; return true end
        local it = i == p.i and R.list[i]
        if it and it.siphon then cmds.siphon()
        elseif it and not S.swap and not (S.calling and os.clock() < S.calling.till) and not R.big and ask_first(it.a) then change_to(it.a) end
        return true
    end
    if blocked or not i then return end
    if t == 1 then R.press = {x = x, y = y, i = i}; return true end
    if t == 10 and ctrl then st.row_size, save_at = clamp(math.floor((st.row_size + (delta > 0 and 0.05 or -0.05)) * 100 + 0.5) / 100, 0.5, 3), os.clock() + 0.5; return true end
    if t == 4 then R.at, R.pick = nil, i; open_menu('row'); return true end
    if t == 5 then return true end
end

----------------------------------------------------------------------------- start, stop, commands
local function start()
    local p = windower.ffxi.get_player()
    if not p then return end
    me = p.name
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    load_settings()
    S.zoning, S.cutscene, S.quiet = false, p.status == 4, os.clock() + 2
    poll()
    if S.job then windower.send_command('gs c _smn hud') end       -- is the new SMN file running? it answers with its modes
end
local function stop()
    if save_at then save_at = nil; save() end          -- only a change still waiting: never over settings //adm sync just copied in
    close_menu()
    close_tip()
    R.drop()
    if P then P.show(false); for _, c in ipairs(P.cells) do c.pic.o:destroy(); c.bg.o:destroy() end; for _, c in ipairs(P.fcells) do c.pic.o:destroy(); c.bg.o:destroy() end; P.fcells = {}; if P.carry_q then P.carry_q[1].o:destroy(); P.carry_q[2].o:destroy(); P.carry_q = nil end; P.cells, P.ui, P.names, P.geo = {}, nil, {}, nil end
    destroy()
    st, me, S.gs, S.name, S.demo = nil, nil, nil, nil, false
end
windower.register_event('load', function() if windower.ffxi.get_info().logged_in then start() end end)
windower.register_event('login', function() coroutine.schedule(start, 3) end)
windower.register_event('logout', stop)
windower.register_event('unload', stop)

function cmds.gs(words)                                 -- from SMN_Core.lua: me=Perp dt=0 pet=Auto ...
    if S.demo then return end
    local t = {}
    for _, w in ipairs(words) do
        local k, v = w:match('^(%w+)=(.*)$')
        if k then t[k] = v end
    end
    local first = not S.gs
    S.gs, S.siphon, dirty = t, t.siphon, true
    if first then for a in pairs(SPAM) do if st['spam_' .. a:gsub(' ', '')] ~= '' then Z.send_spam(a) end end end      -- (the gearswap forgets them when it reloads)
    local mine = S.name and st['spam_' .. S.name:gsub(' ', '')]                     -- the gearswap has another 1HR pact than you picked: tell it again
    if mine and mine ~= '' and t.cp and t.cp ~= '-' and t.cp:gsub('_', ' ') ~= mine and os.clock() - (Z.spam_told or -9) > 3 then
        Z.spam_told = os.clock(); Z.send_spam(S.name)
    end
end
function cmds.hello() windower.send_command('gs c _smn hud') end    -- the SMN file has just loaded
function cmds.bye() S.gs, S.siphon, dirty = nil, nil, true end
function cmds.theme(words)
    local want, names, at = (words[1] or 'next'):lower(), themes.names, 1
    for i, n in ipairs(names) do if n == st.theme then at = i end end
    if want == 'next' then want = names[at % #names + 1] elseif want == 'prev' then want = names[(at - 2) % #names + 1] end
    if not themes.list[want] then return msg('Themes: ' .. table.concat(names, ', ')) end
    st.theme, dirty = want, true
    save()
    msg('Theme: ' .. want)
end
function cmds.zoom(words)
    local key, n = Z.key(), tonumber(words[1]) or (words[1] or ''):lower() == 'off' and 1
    if not key then return msg('Nothing is out.') end
    if not n then return msg(('Zoom is %d%%. //avh zoom 1.5 (1 to 4) or off; or scroll over the picture.'):format((Z.view(key) or {1})[1] * 100 + 0.5)) end
    Z.zoom_to(n)
    dirty = true
    save()
end
function cmds.size(words)
    local n = tonumber(words[1])
    if not n then return msg(('Size is %.2f. //avh size 1.2, or hold Ctrl and scroll over it.'):format(st.size)) end
    st.size = n
    resize(0)
end
function cmds.always() st.always, dirty = not st.always, true; save(); msg(st.always and 'Stays on screen without an avatar.' or 'Shows only while an avatar is out.') end
function cmds.buttons() st.buttons, dirty = not st.buttons, true; save(); msg('Buttons ' .. (st.buttons and 'shown.' or 'hidden.')) end
function cmds.auto()
    if not MINE.by_itself then return cmds.help() end
    st.auto, dirty = not st.auto, true
    save()
    if L.rows then fill_menu() end
    msg(st.auto and 'Favorites set to go off by themselves do so again.' or 'Paused: nothing goes off by itself. //avh auto to resume.')
end
function cmds.favorites() st.favorites, dirty = not st.favorites, true; save(); msg('Favorite pacts ' .. (st.favorites and 'shown.' or 'hidden.')) end
cmds.favs = cmds.favorites
local function set_favorite(kind, words)
    if not S.name or not has_kind(kind) then return msg('Summon the avatar first.') end
    local want = table.concat(words, ' ')
    local p = pact_called(want)
    if #kind > 4 and want:lower() == 'none' then p = {nil, 'none', nil, family(kind)} end
    if not p or p[4] ~= family(kind) then return msg(('%s has no %s called that. Right-click its button to see the list.'):format(S.name, kind_name(family(kind)))) end
    st[fav_key(kind)], dirty = p[2], true
    save()
    msg(('%s: favorite %s is now %s.'):format(S.name, kind_name(kind), p[2]))
end
for _, kind in ipairs(SLOTS) do cmds[kind] = function(words) set_favorite(kind, words) end end
function Z.apogee_click()
    if S.demo then S.apogee = not S.apogee; dirty = true; return end
    if S.apogee then return msg('Apogee is already on: use a pact.') end
    if (S.apo or 0) > 0 then return msg(('Apogee is ready in %d:%02d.'):format(math.floor(S.apo / 60), S.apo % 60)) end
    windower.send_command('input /ja "Apogee" <me>')
end
function Z.release_sure() return Z.rel and os.clock() < Z.rel or false end
function Z.release_click()
    if S.demo or not S.name then return end
    if Z.release_sure() then Z.rel = nil; release() else Z.rel = os.clock() + 4 end
    dirty = true
end
function Z.favor_off()                                  -- taken off as you would by hand
    Z.fav = {}
    packets.inject(packets.new('outgoing', 0x0F1, {['Buff'] = 431}))
    Z.fav.check = os.clock() + 4
end
function Z.favor_click()                                -- off: a click uses it. On: a double click asks, another one takes it off
    if S.demo then return end
    local now, f = os.clock(), Z.fav or {}
    Z.fav = f
    if not S.favor then
        if now < (f.used or 0) then return end          -- (the second half of a double click)
        f.used, f.sure = now + 1.5, nil
        return cmds.favor()
    end
    if now < (f.used or 0) then return end
    local double = f.last and now - f.last < 0.5
    f.last = not double and now or nil
    dirty = true
    if not double then return end
    if f.sure and now < f.sure then return Z.favor_off() end
    f.sure = now + 5
end
function Z.favor_sure() return S.favor and Z.fav and Z.fav.sure and os.clock() < Z.fav.sure or false end
function cmds.favor(words)
    if S.demo then return end
    if words and (words[1] or ''):lower() == 'off' then
        if S.favor then return Z.favor_off() end
        return msg("Avatar's Favor isn't on.")
    end
    if not S.name or not FAVOR.give[S.name] then return msg("Avatar's Favor needs an avatar out.") end
    if S.favor then return msg("Avatar's Favor is already on. //avh favor off takes it off.") end
    if (S.favor_cd or 0) > 0 then return msg(("Avatar's Favor is ready in %d seconds."):format(S.favor_cd)) end
    windower.send_command('input /pet "Avatar\'s Favor" <me>')
end
function cmds.siphon()
    if S.demo then return end
    if not S.gs then return msg('Elemental Siphon needs the new SMN gearswap (SMN_Core).') end
    if S.swap then return msg('Already changing to ' .. S.swap.to[1] .. '.') end
    S.tried = os.clock()                                -- nothing goes off by itself in between
    windower.send_command('gs c siphon')
end
function cmds.release() if not S.demo then release() end end
function cmds.summon(words)
    local a = summon_called(table.concat(words, ' '))
    if not a then return msg('//avh summon Ifrit') end
    if S.demo then return end
    if ask_first(a) then change_to(a) elseif S.sure then msg(a[1] .. (a.flow and ' (uses your 1HR)' or '') .. ': the same again within 5 seconds to do it.') end
end
function cmds.monsters()
    st.monsters, Z.bad, dirty = not st.monsters, nil, true
    save()
    msg(st.monsters and 'Shows the monster DressUpPlus makes of it.' or 'Always shows the avatar itself.')
end
function cmds.row(words)
    local want = (words[1] or ''):lower()
    want = ({['1'] = 'row', ['2'] = 'rows2', ['3'] = 'rows3'})[want] or want
    if want ~= '' then
        for _, a in ipairs(R.SHAPES) do if a[1] == want or squeezed(a[2]) == squeezed(table.concat(words, '')) then st.row_shape, st.row_bends, st.row = a[1], '', true; save(); if a[1] == 'frame' and st.row_frame == '' then return R.draw_frame() end return msg('Row of avatars: ' .. a[2] .. '.') end end
        local l = {}
        for _, a in ipairs(R.SHAPES) do l[#l + 1] = a[1] end
        return msg('//avh row ' .. table.concat(l, ' | '))
    end
    st.row = not st.row; save(); msg('Row of avatars ' .. (st.row and 'shown while none is out.' or 'hidden.')) end
function cmds.back() st.back, BACK.bad, dirty = not st.back, nil, true; save(); msg('What floats behind some avatars: ' .. (st.back and 'shown.' or 'hidden.')) end
function cmds.window(words)
    local want = (words[1] or ''):lower()
    if not Z.SHAPE_OF[want] then local i = 1; for n, v in ipairs(Z.SHAPES) do if v[1] == st.shape then i = n end end; want = Z.SHAPES[i % #Z.SHAPES + 1][1] end
    st.shape, dirty = want, true; save(); msg('Window layout: ' .. Z.SHAPE_OF[want] .. '.')
end
function cmds.glow() st.glow, G.bad, dirty = not st.glow, nil, true; save(); msg('Glowing frame round the panel ' .. (st.glow and 'shown.' or 'hidden.')) end
function cmds.banner() st.banner, B.bad, dirty = not st.banner, nil, true; save(); msg('Banner round the name ' .. (st.banner and 'shown.' or 'hidden.')) end
function cmds.look()
    local pet = windower.ffxi.get_mob_by_target('pet')
    if not pet then return msg('No avatar out.') end
    local m = {}
    for i = 1, 9 do m[i] = tostring(pet.models and pet.models[i] or '-') end
    Z.open()
    msg(('%s: models %s. Shown as %s.%s%s'):format(pet.name, table.concat(m, ' '), S.look and 'monster ' .. S.look or 'itself', st.monsters and '' or ' (//avh monsters is off)', Z.why and ' Problem: ' .. Z.why or ''))
end
function cmds.layout(words)
    local want = (words[1] or ''):lower()
    st.layout, dirty = (want == 'a' or want == 'b') and want or st.layout == 'a' and 'b' or 'a', true
    save()
    if L.rows then fill_menu() end
    msg(st.layout == 'a' and 'Layout A: two favorites in the height of one.' or 'Layout B: full-size favorites, taller panel.')
end
function cmds.animated()
    st.animated, M.broken, dirty = not st.animated, nil, true
    save()
    msg(st.animated and 'Moving avatar.' or 'Still picture.')
end
cmds.animate, cmds.pictures = cmds.animated, cmds.animated
function cmds.warn(words)
    local n = tonumber(words[1])
    if not n or n < 0 or n > 99 then return msg('//avh warn 25 flashes the picture red at 25% HP or less; 0 turns it off. Now ' .. st.warn .. '.') end
    st.warn, dirty = math.floor(n), true
    save()
    msg(st.warn == 0 and 'Low HP warning off.' or 'Low HP warning at ' .. st.warn .. '%.')
end
function cmds.demo()
    S.demo = not S.demo and os.clock() or false
    S.gs, S.name = nil, nil
    if not S.demo then S.rage, S.ward = 0, 0; windower.send_command('gs c _smn hud') end
    dirty = true
    msg('Demo ' .. (S.demo and 'on: made-up numbers. //avh demo again to end it.' or 'off.'))
end
function cmds.reset() st.x, st.y, st.size, dirty = defaults.x, defaults.y, defaults.size, true; st.row_x, st.row_y, st.row_size, st.row_shape, st.row_bends, st.row_reverse, st.row_gap, st.row_fade, st.row_at, st.row_round, st.row_frame = -1, -1, 1, 'row', '', false, 'normal', 1, 0.5, false, ''; save() end
function cmds.help() msg('//avh theme <name>|next|prev | size <n> | always | animated | siphon | summon <avatar> | release | favorites | layout a|b | window left|right|down|up | icons | monsters | banner | glow | row [layout] | favor | zoom <n> | buttons | warn <n> | demo | reset.  Drag it any time; click the avatar to swap moving/still, right-click it to change or release it; right-click a favorite to change it; Ctrl + wheel resizes it.') end

windower.register_event('addon command', function(cmd, ...)
    if require('updatecheck').command(cmd, ...) then return end
    if not st then return end
    local f = cmds[(cmd or 'help'):lower()] or cmds.help
    f({...})
end)

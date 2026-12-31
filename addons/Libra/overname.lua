-- overname.lua - part of Libra: the game's name over your target is left out, and Libra draws
-- its name, HP bar, info, debuffs, numbers and hit effects there itself, inside the game's 3D scene (so menus and walls cover them all). Libra runs without this file, too.
--   //libra setup, On Target tab    all of it, with a card for each living background
--   //libra name                    on / off
--   //libra name back azure         the living background, by its name on its card (magma, death, maelstrom, xarcabard ...); area: wherever you are; none
--   //libra name size 120           bigger or smaller (50 to 200, 100 is usual)
--   //libra name players all        names over players too: off, party or all;  //libra name npcs on, //libra name monsters on: everyone else's
--   //libra name walls fade         behind walls and people: fade, hide or show
--   //libra name unnamed hide      no HP bar or debuffs over anybody the game shows no name for just then (another wing, too far away); show: flat on the screen, through walls
--   //libra name arrow odin         your target arrow, instead of the game's: odin, dragoon, gungnir ... by its name on its card (Target Arrow); none: the game's
--                                  drag it with the mouse to where you want it, Ctrl + mouse wheel over it: its size
--   //libra name arrow size 150    also speed, bounce, solid (in %) and when always | fight | calm | locked
--   //libra name arrow place 0 -20  the same by typing: how far right and up from its usual place; place reset: back there
--                                  a picture of your own: put a .png in Libra's arrows folder; name_6.png is 6 pictures side by side that play, name_8x4.png 4 rows of 8
--   //libra name quests on        the game's own !! over NPCs with a quest for you: on, start (only those you can start) or off;  //libra name quests: who has one here
--   //libra name check              what's there now
-- Nobody gets a name the game wouldn't show just then: the helper hears from the game whose name it was about to draw.
-- libs/_LibraName2.dll leaves the game's names out (source: src/LibraName2.cpp); libs/_LibraPlate13.dll draws (source: src/LibraPlate.cpp).
-- libs/_LibraArrow2.dll hides the game's own arrow while Libra's is there (source: src/LibraArrow.cpp); its target box goes with it, they're one piece.
-- The game's name only goes once Libra's own has really been drawn, and comes back by itself if the drawing stops.
local msg, I = ...
local O, U = I.O, I.U
local X = {on = false, told = nil, at = -1e9, lag = {}, tab = 'On Target', grow = 1, near = false}
local WALLS = {fade = 0.35, hide = 0, show = 1}
-- the living backgrounds: overbacks.lua has the list (elements, spells, moves, places by region, and the picture for each area)
local B = {elements = {{'none', 'None', 'overbacks.lua is missing', 0, 0, 0, 0, nil, {45, 45, 52, 60, 60, 68, 45, 45, 52}}}, spells = {}, moves = {}, areas = {}, zones = {}}
do
    local f = loadfile(windower.addon_path .. 'overbacks.lua')
    local ok, t = pcall(f or function() end)
    if ok and type(t) == 'table' and t.elements and t.areas and t.zones then B = t end
end
local HERE = {'area', 'Where You Are', 'The place you\'re in, whichever that is, with its weather', 0, 0, 0, 0, nil, {110, 160, 215, 120, 165, 110, 95, 80, 60}}
local ANY = {'any', 'Anything Goes', 'Every monster gets one from all of these pages, always the same one', 0, 0, 0, 0, nil, {255, 120, 60, 80, 200, 255, 200, 90, 230}}
table.insert(B.spells, 1, ANY)
local KEY, ALL, PLACE = {}, {}, {}
local function add(l) for _, q in ipairs(l) do KEY[q[1]] = q; if q[1] ~= 'none' and q[1] ~= 'each' and q[1] ~= 'any' then ALL[#ALL + 1] = q end end end
-- (Blue Magic's and the places' are AzureBook's pictures: without that addon they aren't offered)
local PICTURES = windower.file_exists(windower.addon_path .. '../AzureBook/ui/teach/fx/whitewind/00.png')
add(B.elements); add(B.spells); if PICTURES then add(B.moves) end
for _, ar in ipairs(PICTURES and B.areas or {}) do
    local l = {}
    for i = 2, #ar do l[#l + 1] = ar[i]; PLACE[ar[i][8]] = ar[i] end
    add(l)
end
KEY.area = PICTURES and HERE or nil
local OWN = {}                                           -- the elements page, without None and the two that pick for you
for _, q in ipairs(B.elements) do if q[1] ~= 'none' and q[1] ~= 'each' and q[1] ~= 'any' then OWN[#OWN + 1] = q end end
local AZURE = windower.addon_path:gsub('\\', '/'):gsub('[^/]+/*$', '') .. 'AzureBook/'
local SPELLS = windower.addon_path:gsub('\\', '/') .. 'fx/spl/'
-- where its picture is, and how many there are (looked at once): nil when the files aren't there
local had = {}
local function files(q)
    if not q or (q[7] or 0) == 0 then return nil end
    local h = had[q[1]]
    if h == nil then
        h = false
        if q[7] == 1 then
            local p = AZURE .. 'bg/' .. q[8] .. '.png'
            if windower.file_exists(p) then h = {file = p, n = 0, card = p} end
        else
            local p = (q[1]:sub(1, 3) == 'mv:' and AZURE .. 'ui/teach/fx/' or SPELLS) .. q[8]
            local n = 0
            while n < 60 and windower.file_exists(('%s/%02d.png'):format(p, n)) do n = n + 1 end
            if n > 1 then h = {file = p, n = n, card = ('%s/%02d.png'):format(p, math.floor(n / 2))} end
        end
        had[q[1]] = h
    end
    return h or nil
end
function X.files(key) return files(KEY[key] or (key:sub(1, 3) == 'sp:' or key:sub(1, 3) == 'mv:') and {key, key, '', 0, 0, 0, 2, key:sub(4)} or nil) end           -- (the rings on the ground are made of the same pictures)
-- which one plays on this monster
local function chosen(key, id)
    if key == 'each' then return OWN[1 + id % #OWN] end
    if key == 'any' then return ALL[1 + (id * 7919) % #ALL] end
    if key == 'area' then return PLACE[B.zones[windower.ffxi.get_info().zone] or ''] or KEY.azure end
    return KEY[key]
end
-- the target arrows, all from the game's own models and effects: a sheet of pictures each in arrows/ (6 by 6, or 8 by 4 for the weapons), and a small one for its card.
-- {name, words, what it is, its colour, page, pictures a second, how big next to the usual, across, down}
local WHITE = {255, 255, 255}
local ARROWS = {
    {'none', 'Game\'s Own', 'The arrow as it always was', WHITE},
    {'odin', 'Odin', 'Zantetsuken, pointing down', WHITE, 'creatures', 14, 2.6, 6, 6},
    {'dragoon', 'Dragoon', 'Stardiver, with Gungnir', WHITE, 'creatures', 18, 2.6, 6, 6},
    {'shadowlord', 'Shadow Lord', 'His blade held down', WHITE, 'creatures', 14, 2.6, 6, 6},
    {'kamlanaut', 'Kam\'lanaut', 'His sword held down', WHITE, 'creatures', 14, 2.6, 6, 6},
    {'august', 'August', 'His sword held down', WHITE, 'creatures', 14, 2.6, 6, 6},
    {'ramuh', 'Ramuh', 'With his staff', WHITE, 'creatures', 14, 2.6, 6, 6},
    {'phoenix', 'Phoenix', 'Fire gathers into an arrow under it', WHITE, 'creatures', 15, 3, 6, 6},
    {'carbuncle', 'Carbuncle', 'As in Healing Ruby: its light gathers into an arrow', WHITE, 'creatures', 15, 3, 6, 6},
    {'leviathan', 'Leviathan', 'Water gathers into an arrow under it', WHITE, 'creatures', 15, 3, 6, 6},
    {'wyvern', 'Wyvern', 'A dragoon\'s wyvern, wings spread, diving', WHITE, 'creatures', 18, 2.6, 6, 6},
    {'bahamut', 'Bahamut', 'Diving', WHITE, 'creatures', 14, 2.6, 6, 6},
    {'crystal', 'Ice Crystal', 'The one you use for crafting', WHITE, 'attacks', 12, 1.1, 6, 6},
    {'heavenlystrike', 'Heavenly Strike', 'Shiva\'s, falling on your target', WHITE, 'attacks', 20, 2.6, 6, 6},
    {'judgmentbolt', 'Judgment Bolt', 'Ramuh\'s', WHITE, 'attacks', 20, 2.4, 6, 6},
    {'lightningspear', 'Lightning Spear', 'Ixion\'s', WHITE, 'attacks', 18, 2.4, 6, 6},
    {'lethearrows', 'Lethe Arrows', 'A pixie\'s', WHITE, 'attacks', 18, 2.2, 6, 6},
    {'arrow', 'Arrow', 'The one archers shoot, turning', WHITE, 'attacks', 14, 1.0, 8, 4},
    {'gungnir', 'Gungnir', 'Point down, turning', WHITE, 'weapons', 14, 1, 8, 4},
    {'excalibur', 'Excalibur', 'Point down, turning', WHITE, 'weapons', 14, 1, 8, 4},
    {'ragnarok', 'Ragnarok', 'Point down, turning', WHITE, 'weapons', 14, 1, 8, 4},
    {'kilij', 'Kilij', 'Point down, turning', WHITE, 'weapons', 14, 1.15, 8, 4},
    {'caladbolg', 'Caladbolg', 'Point down, turning', WHITE, 'weapons', 14, 1.15, 8, 4},
    {'almace', 'Almace', 'Point down, turning', WHITE, 'weapons', 14, 1.15, 8, 4},
    {'tizona', 'Tizona', 'Point down, turning', WHITE, 'weapons', 14, 1.15, 8, 4},
    {'mandau', 'Mandau', 'Point down, turning', WHITE, 'weapons', 14, 1.15, 8, 4},
    {'rhongomiant', 'Rhongomiant', 'Point down, turning', WHITE, 'weapons', 14, 1, 8, 4},
    {'ryunohige', 'Ryunohige', 'Point down, turning', WHITE, 'weapons', 14, 1, 8, 4},
    {'amanomurakumo', 'Amanomurakumo', 'Point down, turning', WHITE, 'weapons', 14, 1, 8, 4},
}
local FIRST = #ARROWS                                     -- (your own come after)
-- drawn ones from before, still in the folder: not anybody's own
local GONE = {}
for n in ('chevrons coin crown flame gem gift halo heart moon orbit skull snowflake spike star sword'):gmatch('%a+') do GONE[n] = true end
local ARROW = {}
local ARROWS_AT = windower.addon_path:gsub('\\', '/') .. 'arrows/'
local function arrows_list()                             -- yours too: read when the page opens, and at the start
    for i = #ARROWS, FIRST + 1, -1 do ARROWS[i] = nil end
    ARROW = {}
    for _, a in ipairs(ARROWS) do ARROW[a[1]] = a; a.file, a.cols, a.rows, a.shine, a.fps, a.big, a.card = ARROWS_AT .. a[1] .. '.png', a[8] or 1, a[9] or 1, 0, a[6] or 10, a[7] or 1, ARROWS_AT .. 'small/' .. a[1] .. '.png'; a.n = a.cols * a.rows end
    local l = windower.dir_exists(ARROWS_AT) and windower.get_dir(ARROWS_AT) or {}
    table.sort(l)
    for _, f in ipairs(l) do
        local name = f:match('^(.+)%.[pP][nN][gG]$')
        if name and not ARROW[name:lower()] and not GONE[name:lower()] and #ARROWS < FIRST + 11 then
            local c, r = name:match('_(%d%d?)x(%d%d?)$')
            c, r = tonumber(c or name:match('_(%d%d?)$')) or 1, tonumber(r) or 1
            c, r = U.clamp(c, 1, 32), U.clamp(r, 1, 32)
            local shown = name:gsub('_%d+x?%d*$', ''):gsub('[_%-]', ' '):gsub('(%a)(%w*)', function(a, b) return a:upper() .. b end)
            local a = {name:lower(), shown, 'Your own picture: ' .. f, WHITE, 'own', file = ARROWS_AT .. f, cols = c, rows = r, n = c * r, shine = 0, fps = 10, big = 1, card = c * r == 1 and ARROWS_AT .. f or nil}
            ARROWS[#ARROWS + 1] = a; ARROW[a[1]] = a
        end
    end
end
arrows_list()
local TINTS = {{'own', 'Its Own'}, {'name', 'As The Name', 'The colour of the monster\'s name: yours, claimed, free ...'}, {'hp', 'As Its HP', 'Green to red as it goes down'}, {'white', 'White'}, {'red', 'Red'}, {'orange', 'Orange'},
    {'gold', 'Gold'}, {'green', 'Green'}, {'teal', 'Teal'}, {'blue', 'Blue'}, {'purple', 'Purple'}, {'pink', 'Pink'}, {'rainbow', 'Rainbow'}}
local TINT = {white = {255, 255, 255}, red = {255, 70, 65}, orange = {255, 145, 50}, gold = {255, 210, 85}, green = {110, 240, 110}, teal = {80, 235, 215}, blue = {95, 150, 255}, purple = {185, 110, 255}, pink = {255, 130, 200}}
local MOVES = {{'all', 'Moves And Floats'}, {'turn', 'Moves'}, {'float', 'Floats'}, {'still', 'Stays Still'}}
-- your choices, kept with the rest of Libra's settings
local function set()
    local st = I.st()
    if type(st.own_name) ~= 'table' then st.own_name = {} end
    local o = st.own_name
    if not KEY[o.back] then o.back = 'azure' end
    if not WALLS[o.walls] then o.walls = 'fade' end
    if not WALLS[o.walls_rest] then o.walls_rest = 'hide' end
    if o.unnamed ~= 'show' then o.unnamed = 'hide' end
    if o.quests ~= 'off' and o.quests ~= 'start' then o.quests = 'on' end
    o.qsize = U.clamp(tonumber(o.qsize) or 100, 50, 300)
    if o.qfloat == nil then o.qfloat = true end
    if o.world == nil then o.world = true end            -- (Libra's names, on by themselves)
    if o.qcard == nil then o.qcard = true end
    if o.qmis == nil then o.qmis = true end
    if o.jse == nil then o.jse = true end                -- (your pieces being upgraded, over the NPC who has them: JSEPlus)
    if o.fest == nil then o.fest = true end              -- (the pins over those you marked in Festivals)
    if o.icons == nil then o.icons = true end
    o.gmicon = o.gmicon == true                          -- (off until you want it; only there with gmicon.lua)
    o.iconsize = U.clamp(tonumber(o.iconsize) or 100, 50, 300)
    if o.far ~= 'all' and o.far ~= 'off' then o.far = 'target' end
    o.fallen = U.clamp(tonumber(o.fallen) or 30, 10, 100)
    o.farsize = U.clamp(tonumber(o.farsize) or 100, 50, 250)
    o.qstay = U.clamp(tonumber(o.qstay) or 4, 0, 120)
    o.size = U.clamp(tonumber(o.size) or 100, 50, 200)
    o.power = U.clamp(tonumber(o.power) or 100, 20, 100)
    o.wide = U.clamp(tonumber(o.wide) or 100, 50, 200)
    if o.fight_on == false then o.fight = 100 end
    o.fight_on = nil
    o.fight = U.clamp(tonumber(o.fight) or 130, 100, 200)
    o.flift = U.clamp(tonumber(o.flift) or 0, 0, 300)          -- (Dec 27, first try) a share of the monster's height: tall ones went far too high
    -- higher over the monster while you fight it, in yalms (the same for every monster): 0 = off. One set as a share starts at 1 yalm
    if o.flifty == nil then o.flifty = o.flift > 0 and 1 or 0 end
    o.flifty = U.clamp(tonumber(o.flifty) or 0, 0, 6)
    if o.flift_low == nil then o.flift_low = true end
    o.rest = U.clamp(tonumber(o.rest) or 100, 50, 200)
    if o.players ~= 'off' and o.players ~= 'party' then o.players = 'all' end
    if o.npcs == nil then o.npcs = true end
    if o.mobs == nil then o.mobs = true end
    if not ARROW[o.arrow] then o.arrow = 'none' end
    o.asize = U.clamp(tonumber(o.asize) or 100, 25, 400)
    if type(o.asizes) ~= 'table' then o.asizes = {} end
    o.aseen, o.aspeed, o.abounce = U.clamp(tonumber(o.aseen) or 100, 20, 100), U.clamp(tonumber(o.aspeed) or 100, 25, 300), U.clamp(tonumber(o.abounce) or 100, 25, 400)
    if o.awhen ~= 'fight' and o.awhen ~= 'calm' and o.awhen ~= 'locked' then o.awhen = 'always' end
    o.most = U.clamp(tonumber(o.most) or 60, 5, 60)
    if o.aall == nil then o.aall = true end
    if type(o.apos) ~= 'table' then o.apos = {} end
    if o.acolor ~= 'own' and o.acolor ~= 'name' and o.acolor ~= 'hp' and o.acolor ~= 'rainbow' and not TINT[o.acolor] then o.acolor = 'own' end
    if o.amove ~= 'turn' and o.amove ~= 'float' and o.amove ~= 'still' then o.amove = 'all' end
    if o.ahide == nil then o.ahide = true end
    if o.afar ~= 'st' and o.afar ~= 'off' then o.afar = 'both' end
    return o
end
-- AzureBook's "Teaches:" words stand over the same monster. Each says where it is in a little file of this character's own in the temp folder
-- (numbers only, read as text), so AzureBook puts its words clear of Libra's name, and Libra's background calms down while its move plays.
local function note(name)
    local p, dir = windower.ffxi.get_player(), os.getenv('TEMP') or os.getenv('TMP')
    return p and dir and ('%s/windower_%s_%s.txt'):format(dir, name, p.name) or nil
end
local function tell(id, up, now)                         -- at a change, and every 3 seconds
    if id == X.said and (id == 0 or now - X.said_t < 3 and math.abs((up or 0) - (X.said_up or 0)) < 0.1) then return end
    X.said, X.said_up, X.said_t = id, up, now
    local path = note('overname')
    local f = path and io.open(path, 'w')
    if f then f:write(('%d %d %.2f\n'):format(id, os.time(), up or 0)); f:close() end
end
local function teaching(id, now)                         -- is AzureBook showing its words over this one?
    if now - (X.teach_t or -1e9) > 0.4 then
        X.teach_t, X.teach = now, nil
        local path = note('teach')
        local f = path and io.open(path, 'r')
        if f then
            local i, t = (f:read('*l') or ''):match('^(%d+) (%d+)$'); f:close()
            if i and math.abs(os.time() - tonumber(t)) <= 6 then X.teach = tonumber(i) end
        end
    end
    return X.teach == id
end
local function get(name, has)
    local ok, m = pcall(function()
        package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
        return require(name)
    end)
    if ok and type(m) == 'table' and m[has] then return m end
    X.why = ok and 'libs/' .. name .. '.dll is not what it should be' or 'libs/' .. name .. '.dll could not be loaded (' .. tostring(m):sub(1, 120) .. ')'
end
local function helpers()
    X.dll = X.dll or get('_LibraName2', 'seen')
    X.draw = X.dll and (X.draw or get('_LibraPlate13', 'spot'))
    return X.dll and X.draw
end
local function off(why)
    if X.on then
        if X.dll then pcall(X.dll.hide, '') end
        if X.arrow then pcall(X.arrow.hide, false) end
        if X.draw then pcall(X.draw.stop) end
    end
    if X.on then pcall(tell, 0, 0, os.clock()) end
    X.on, X.t, X.mob, X.plates = false, nil, nil, {}
    if why then msg('The game\'s names are back: ' .. why .. '.') end
end
-- Stand-ins for Windower's pictures and words: Libra makes and moves them just the same, and each frame the ones on show go to the scene.
-- Made in the same order as Windower's would be, and drawn in it: pictures and boxes first, then the words.
local pieces, gone = {}, 0
local P = {_scene = true}
P.__index = P
local function both(name, a, b)
    P[name] = function(o, x, y) if x == nil then return o[a], o[b] end o[a], o[b], o.own = x, y or o[b], I.SCENE.on or o.own end
end
local function one(name, k) P[name] = function(o, v) if v == nil then return o[k] end o[k] = v end end
both('pos', 'x', 'y')
one('pos_x', 'x'); one('pos_y', 'y')
P.alpha = function(o, v) if v == nil then return o.a end o.a, o.own = v, I.SCENE.on or o.own end          -- (hit animations go from one to another: whoever shows it has it)
one('path', 'file'); one('text', 'words'); one('font', 'face')
one('stroke_width', 'sw'); one('stroke_alpha', 'sa'); one('bold', 'thick'); one('visible', 'on')
function P.size(o, w, h)
    if w == nil then if o.kind == 'label' then return o.pt end return o.w, o.h end
    if o.kind == 'label' then o.pt = w else o.w, o.h = w, h or o.h end
end
function P.color(o, r, g, b) if r == nil then return o.r, o.g, o.b end o.r, o.g, o.b = r, g, b end
function P.stroke_color() end
function P.show(o) o.on, o.own = true, I.SCENE.on or o.own end
function P.hide(o) o.on = false end
function P.destroy(o) if not o.dead then o.dead, o.on = true, false; gone = gone + 1 end end
local SCALE = 1                                          -- the game's own pixels to one of Windower's
local wide, wide_n = {}, 0
local function em(pt) return math.max(5, math.floor(pt * 4 / 3 * SCALE + 0.5)) end
local function said(o) return (I.shown(tostring(o.words or '')):gsub('\\cs%([%d, ]+%)', ''):gsub('\\cr', '')) end
function P.extents(o)
    local txt, px = said(o), em(o.pt)
    local key = txt .. '|' .. px .. '|' .. tostring(o.face) .. (o.thick and 'b' or '')
    local w = wide[key]
    if not w then
        if wide_n > 600 then wide, wide_n = {}, 0 end
        w = X.draw.width(txt, o.face or 'Arial', px, o.thick and 1 or 0)
        wide[key], wide_n = w, wide_n + 1
    end
    return w / SCALE, o.pt * 1.5
end
function I.SCENE.new(kind, bold)
    local o = setmetatable({kind = kind, x = 0, y = 0, w = 1, h = 1, r = 255, g = 255, b = 255, a = 255, on = false, thick = bold, pt = 10, sw = 0, sa = 255, own = I.SCENE.on, flies = I.SCENE.fx}, P)
    pieces[#pieces + 1] = o
    return o
end
local function flush(id, person, npc)                     -- id: your target, or nil
    if gone > 60 or gone > 0 and gone == #pieces then
        local l = {}
        for _, o in ipairs(pieces) do if not o.dead then l[#l + 1] = o end end
        pieces, gone = l, 0
    end
    local D = X.draw
    -- your target's bar: Libra's own when it shows one (a monster's, or a party member's), else the helper's plain one; an NPC has none
    local bar = npc or false
    if id and not bar then
        local u = O.mbar and O.mbar[id]
        local function any(t, sty)
            for _, k in ipairs({'fill', 'empty', 'edge'}) do if t[k] and t[k].on then bar = true end end
            for _, o in ipairs(sty or {}) do if o.on then bar = true end end
        end
        if u and u.sc then any(u.o, u.sty) end
        if person then for _, b in pairs(O.ui) do if b.sc == id then any(b, b.sty) end end end
    end
    D.list(bar and 0 or 1)
    local xres, yres = I.screen()
    local at, last = {}, nil
    local n, f = 0, math.floor
    local tops, mid = X.tops, 14 * yres / 1080
    for k in pairs(tops) do tops[k] = nil end
    local function reach(o, q, x, y, w)                  -- how far over its point the target's things go, where the arrow comes down
        if (o.own == X.point0 or o.own == X.point1) and not o.flies and x * q[3] - q[1] < mid and (x + w) * q[3] - q[1] > -mid then
            tops[o.own] = math.max(tops[o.own] or 0, q[2] - y * q[4])
        end
    end
    local function point(o)                              -- where its owner's name is, asked once each
        local q = at[o.own or 0]
        if q == nil then
            local x, _, _, _, _, vw, vh, ax, ay = D.where(o.own or 0)
            q = x and {ax, ay, vw / xres, vh / yres} or false
            at[o.own or 0] = q
        end
        if q and o.own ~= last then last = o.own; D.owner(last) end
        return q
    end
    for _, o in ipairs(pieces) do
        if o.on and o.a > 0 and o.kind ~= 'label' and (o.kind == 'rect' or o.file) then
            local q = point(o)
            if q then
                local x0, y0 = f(o.x * q[3] + 0.5), f(o.y * q[4] + 0.5)
                reach(o, q, o.x, o.y, o.w)
                D.box(o.kind == 'rect' and '' or o.file, x0 - q[1], y0 - q[2], f((o.x + o.w) * q[3] + 0.5) - x0, f((o.y + o.h) * q[4] + 0.5) - y0, o.r, o.g, o.b, o.a)
                n = n + 1
            end
        end
    end
    for _, o in ipairs(pieces) do
        if o.on and o.a > 0 and o.kind == 'label' then
            local txt = said(o)
            local q = txt ~= '' and point(o)
            if q then
                if (o.own == X.point0 or o.own == X.point1) and not o.flies then reach(o, q, o.x, o.y, (P.extents(o))) end
                D.words(txt, o.face or 'Arial', em(o.pt), o.thick and 1 or 0, f(o.x * q[3] + 0.5) - q[1], f(o.y * q[4] + 0.5) - q[2], o.r, o.g, o.b, o.a, o.sa > 0 and o.sw * SCALE or 0)
                n = n + 1
            end
        end
    end
    X.sent = n
end
-- the piece just lost: holds a moment, then drains, as on Libra's other bars
local function lagging(id, hpp, now)
    local l = X.lag
    if l.id ~= id then l.id, l.last, l.v, l.hold, l.t = id, hpp, hpp, 0, now end
    if hpp < l.last then l.hold = now + 0.4 end
    if hpp > l.v then l.v = hpp end
    if now > l.hold and l.v > hpp then l.v = math.max(hpp, l.v - 45 * math.min(0.2, now - l.t)) end
    l.last, l.t = hpp, now
    return l.v
end
-- what somebody is: 'mob', 'party' (you, your alliance, trusts, their pets), 'player' or 'npc'
local PARTY = {t = -1e9, ids = {}}
local function party(now)
    if now - PARTY.t > 0.5 then
        local ids = {}
        for k, m in pairs(windower.ffxi.get_party() or {}) do
            if type(m) == 'table' and m.mob and m.mob.id then
                ids[m.mob.id] = true
                local pet = m.mob.pet_index and m.mob.pet_index > 0 and windower.ffxi.get_mob_by_index(m.mob.pet_index)
                if pet and pet.id then ids[pet.id] = true end
            end
        end
        PARTY.t, PARTY.ids = now, ids
    end
    return PARTY.ids
end
local function kind_of(t, now)
    if I.monster(t) and not (t.spawn_type ~= 16 and party(now)[t.id]) then return 'mob' end      -- (far away the game hasn't said yet: Libra.lua, D.monster)
    if party(now)[t.id] then return 'party' end
    if t.id < 0x01000000 then return 'player' end
    return t.spawn_type == 14 and 'player' or 'npc'      -- (someone else's trust goes with the players)
end
local function gets(o, kind)
    if kind == 'mob' then return o.mobs end
    if kind == 'npc' then return o.npcs end
    return o.players == 'all' or o.players == 'party' and kind == 'party'
end
local COLOR = {party = {150, 220, 255}, player = {236, 244, 250}, npc = {185, 255, 163}}
-- (Dec 27) knocked out: lying on the floor, the name dimmed and down at the body, as the game has it
local function dead(t, kind) return kind ~= 'mob' and (t.status == 2 or t.status == 3) end
local function dim() local o = I.st().own_name; return (type(o) == 'table' and tonumber(o.fallen) or 30) / 100 end      -- (Dec 28: half was lighter than the game's)
local function color_of(t, kind)
    local c = kind == 'mob' and I.name_color(t) or COLOR[kind]
    if c and dead(t, kind) then local k = dim(); return {math.floor(c[1] * k + 0.5), math.floor(c[2] * k + 0.5), math.floor(c[3] * k + 0.5)} end
    return c
end
local function name_of(t, kind)
    local dressed = X.dll.dressed(('%d'):format(t.id))   -- (a pet DressUpPlus gives another name)
    return I.shown(dressed or kind ~= 'mob' and I.person(t.name, t.id) or t.name)
end
-- how high the name goes, and whether its letters stand on that point (people) or hang from it (monsters, as the game has them)
local high = {}
local function height(t, kind, now, every)
    local h = high[t.id]
    local down = dead(t, kind)
    if h and now - h.t < every and h.down == down and h.raw == t.spawn_type then return h.up, h.stands end
    local up, stands
    if down then up, stands = 0.6, 1                     -- (just over the body on the floor)
    elseif kind == 'mob' then up, stands = O.mbar_up(t), 0
    else
        local m = {index = t.index, id = t.id, name = t.name, race = t.race, trust = t.spawn_type == 14 or nil, pet = kind == 'party' and t.id >= 0x01000000 and t.spawn_type ~= 14 or nil}
        local st = I.st()
        if kind == 'npc' then
            up = O.name_up(t) or O.person_up(m)
            if up then stands = 0 else up, stands = (O.game_h(t.index) or 1.9) + 0.1, 1 end
        else
            for _, q in ipairs(O.members()) do if q.id == t.id then m = q end end           -- (the very point Libra hangs their bar from)
            up, stands = O.person_up({index = t.index, name = t.name, race = t.race or m.race or nil, id = t.id}, m.trust or m.pet), 0      -- (the game's own place for it, under their stars)
            if not up then
                up, stands = O.pbar_up(m), 1
                local look = O.dup_look(t.name); if look and O.name_point(tonumber(look:match('%d+')) or 0) then stands = 0 end      -- (the game's own place for it, as for everybody: its stars stand right over it)
                if not st.over.below then up = up - (st.over.lift or 0) end
            end
        end
    end
    up = U.clamp(up or 2, 0.3, 30)
    high[t.id] = {t = now, up = up, stands = stands, down = down, raw = t.spawn_type}
    return up, stands
end
-- (2.0.3) //libra name ride: once a second while you ride, at most 6 times for each mount and 60 in all, only while it's switched on
windower.register_event('prerender', function()
    local r, now = X.riding, os.clock()
    if not r or now - r.t < 1 then return end
    r.t = now
    local me, p = windower.ffxi.get_mob_by_target('me'), windower.ffxi.get_player()
    if not me or not p or me.status ~= 85 and me.status ~= 5 or I.zoning() then return end
    local which = tostring(O.mount_of[me.index] or '?')
    r[which] = (r[which] or 0) + 1
    if r[which] > 6 or r.n >= 60 then return end
    r.n = r.n + 1
    local e = O.eyes
    local ok, txt = pcall(e.probe, me.index)
    local hs = {pcall(e.height, me.index)}
    local f = io.open(('%sdata/ride_%s.txt'):format(windower.addon_path, p.name), 'a')
    if not f then return end
    f:write(('== mount %s status %d race %s stands at %.3f %.3f %.3f facing %.3f tall %s %s %s %s %s\n%s\n'):format(which, me.status, tostring(me.race), me.x, me.y, me.z, me.facing or 0,
        tostring(hs[2]), tostring(hs[3]), tostring(hs[4]), tostring(hs[5]), tostring(hs[6]), ok and tostring(txt) or 'no probe'))
    f:close()
    if r[which] == 1 then msg('Recording this mount...') elseif r[which] == 6 then msg('This mount is done. Next one, or //libra name ride to stop.') end
end)
local function there()                                   -- not in cutscenes or between zones
    local p = windower.ffxi.get_player()
    return p and p.status ~= 4 and not I.zoning() and p or nil
end
-- (Dec 30) talking to somebody (a Home Point, a guide ...) and leaving a zone: the names stay Libra's, or the game's own came through for a
-- moment. Only over those the game is naming itself: in a cutscene that's nobody
local function quiet() local p = windower.ffxi.get_player(); return p and (p.status == 4 or I.zoning()) or false end
local function fine(t) return t and t.valid_target and (t.index or 0) > 0 and t.name and t.name ~= '' and t.id and t.id > 0 end
local seen_at = {}
local function wanted(o, now)
    local t = windower.ffxi.get_mob_by_target('t')
    if not fine(t) or not windower.ffxi.get_player() then return nil end
    if quiet() and not (seen_at[t.id] and now - seen_at[t.id] < 0.3) then return nil end
    local kind = kind_of(t, now)
    if kind == 'mob' then return (t.hpp or 0) > 0 and t or nil, kind end                  -- (monsters: always)
    if not gets(o, kind) then return nil end
    return t, kind
end
-- everyone else: the nearest ones Windower knows of are asked about (their names left out), and those the game was really about to
-- name get Libra's. More than there's room for: the farthest keep the game's own
local ASKED = 180
local crowd, full = {t = -1e9, l = {}}, {}
-- (Dec 30) somebody the game has just been told of: their name is left out from that moment, not from the next look around
local fresh, judged = {}, {}                             -- id -> since when
local function newcomer(id, now)
    if not X.on or not I.st() or judged[id] and now - judged[id] < 5 or fresh[id] or seen_at[id] or X.asks[id] and now - X.asks[id].at < 1 then return end
    fresh[id] = now; X.soon = true
end
windower.register_event('incoming chunk', function(id, d)
    if id == 0x00D or id == 0x00E then
        if not X.on or #d < 8 then return end
        local who, now, o = d:byte(5) + d:byte(6) * 0x100 + d:byte(7) * 0x10000 + d:byte(8) * 0x1000000, os.clock(), set()
        local me = windower.ffxi.get_player()
        if id == 0x00D and (o.players == 'all' or who == (me and me.id) or party(now)[who]) or id == 0x00E and o.mobs and o.npcs then newcomer(who, now) end
    elseif id == 0x00A then                              -- somewhere new
        crowd.t, crowd.l, crowd.asked = -1e9, {}, nil
        X.held, X.came, X.asks, X.plates = nil, os.clock(), {}, {}
        for _, l in ipairs({seen_at, fresh, judged, full}) do for k in pairs(l) do l[k] = nil end end
    end
end)
local function others(o, t, now)
    for id in X.dll.seen():gmatch('%d+') do seen_at[tonumber(id)] = now; X.heard = true end
    if I.zoning() and X.held then return X.held end      -- (on the way out: as it was, till you're somewhere new)
    local in_game = windower.ffxi.get_player()
    if not in_game then crowd.t, crowd.l = -1e9, {} end
    local soon = X.soon and now - crowd.t > (now - (X.came or -1e9) < 10 and 0.1 or 0.25)
    if now - crowd.t > 0.5 or soon then
        if soon then O.marr_t = -1e9 end                 -- (Libra's list of who's about is up to a second old)
        X.soon = nil
        crowd.t, crowd.l, crowd.sent = now, {}, -1e9
        if in_game then
            X.fest_find(o, now)
            X.jse_find(o, now)
            for _, m in pairs(O.mob_array(now)) do
                if fine(m) and (m.distance or 1e9) < 2500 and (m.spawn_type ~= 16 or (m.hpp or 0) > 0) then
                    local kind = kind_of(m, now)
                    if gets(o, kind) or X.fest[m.id] or X.jse[m.id] then crowd.l[#crowd.l + 1] = {id = m.id, index = m.index, kind = kind, d = (X.fest[m.id] or X.jse[m.id]) and -1 or m.distance, name = m.name} end      -- (marked ones first)
                end
            end
            table.sort(crowd.l, function(a, b) return a.d < b.d end)
            for _, m in pairs(O.mob_array(now)) do if fresh[m.id] and fine(m) then fresh[m.id], judged[m.id] = nil, now end end
            for id, at in pairs(fresh) do if now - at > 1.5 then fresh[id], judged[id] = nil, now end end
            for id, at in pairs(judged) do if now - at > 5 then judged[id] = nil end end
        end
        for id, at in pairs(seen_at) do if now - at > 5 then seen_at[id] = nil end end
        for id, q in pairs(X.asks) do if now - q.at > 5 then X.asks[id] = nil end end
        for id, h in pairs(high) do if now - h.t > 20 then high[id] = nil end end
    end
    -- (gone through ten times a second, or at once for a new target: the helper keeps each name over its owner by itself, every frame)
    local tid = t and t.id or 0
    if crowd.asked and in_game and tid == crowd.tid and now - crowd.sent < 0.1 and now >= crowd.sent then return crowd.asked end
    crowd.sent, crowd.tid = now, tid
    local st, D = I.st(), X.draw
    local ask, plates, fresh = {}, {}, 0
    local most = set().most
    -- (Dec 27) the game can leave a frame out: nobody it was about to name, though there just were some. The names already there stay a moment
    if crowd.asked and in_game and not quiet() and (X.many or 0) > 0 then
        local any = false
        for _, c in ipairs(crowd.l) do if (not t or c.id ~= t.id) and seen_at[c.id] and now - seen_at[c.id] < 0.2 then any = true; break end end
        if any then X.none = nil
        else
            X.none = X.none or now
            if now - X.none < 0.25 then X.nobody = (X.nobody or 0) + 1; return crowd.asked end
        end
    else X.none = nil end
    D.others()
    for _, c in ipairs(crowd.l) do
        if #ask >= ASKED then break end
        if (not t or c.id ~= t.id) and not (full[c.id] and now - full[c.id] < ((X.many or 0) >= most and 20 or 3)) then
            local shown = seen_at[c.id] and now - seen_at[c.id] < 0.2
            if shown and #plates >= most then full[c.id] = now
            else
                ask[#ask + 1] = c.id
                local q = X.asks[c.id]
                if not q then q = {since = now}; X.asks[c.id] = q elseif now - q.at > 1 then q.since = now end
                q.at = now
                if shown then
                    local m = windower.ffxi.get_mob_by_index(c.index)
                    if fine(m) and m.id == c.id and (m.spawn_type ~= 16 or (m.hpp or 0) > 0) then
                        local new = not high[m.id] or now - high[m.id].t > 1
                        if new then fresh = fresh + 1 end
                        local up, stands = height(m, c.kind, now, fresh <= 4 and 1 or high[m.id] and 60 or 1)      -- (a few heights a frame)
                        local k = color_of(m, c.kind)
                        plates[#plates + 1] = m.id
                        D.other(m.index, m.id, up, name_of(m, c.kind), st.font or 'Arial', 14 * o.rest / 100, k[1], k[2], k[3], WALLS[o.walls_rest], stands)
                    end
                end
            end
        end
    end
    X.plates = {}
    for _, id in ipairs(plates) do X.plates[id] = true end
    X.many = #plates
    for i, v in ipairs(ask) do ask[i] = ('%d'):format(v) end
    crowd.asked = table.concat(ask, ' ')
    return crowd.asked
end
-- your arrow: over your target, and over the one you're picking when you choose somebody for a spell. The game's own goes only
-- while every arrow it would show has one of Libra's (a door, say, isn't somebody Windower knows: there the game's stays)
X.tops, X.arrow_ok = {}, -1e9
-- the game's own colours for how far somebody is: blue in range, yellow near the edge of it, red too far. The range: of the spell or ability
-- you're picking somebody for, when it was a command or a macro (from the menu: a spell's usual one); of your weapon on what you're fighting
local REACHES = {[2] = 3.1, [3] = 4.47, [4] = 5.76, [5] = 6.89, [6] = 7.8, [7] = 8.05, [8] = 10, [9] = 12.4, [10] = 14.5, [11] = 16, [12] = 20}      -- (the game's range numbers, in yalms)
local LISTS = {ma = 'spells', magic = 'spells', ninjutsu = 'spells', song = 'spells', nin = 'spells', so = 'spells', ja = 'job_abilities', jobability = 'job_abilities', pet = 'job_abilities', ws = 'weapon_skills', weaponskill = 'weapon_skills'}
local picking = {}
windower.register_event('outgoing text', function(_, text)
    local cmd, rest = tostring(text or ''):match('^%s*/(%a+)%s*(.*)$')
    cmd = cmd and cmd:lower()
    if not cmd or not rest:lower():find('<st', 1, true) then return end
    if cmd == 'ra' or cmd == 'range' or cmd == 'throw' or cmd == 'shoot' then picking = {t = os.clock(), reach = 25}; return end
    local list, name = LISTS[cmd], (rest:match('^"([^"]+)"') or rest:match('^(.-)%s*<') or ''):lower()
    picking = {}
    if not list or name == '' then return end
    for _, r in pairs(require('resources')[list] or {}) do
        if type(r) == 'table' and (r.en or r.english or ''):lower() == name then picking = {t = os.clock(), reach = REACHES[r.range]}; return end
    end
end)
function X.range_of(k, t)                                -- 'in', 'near' or 'far'
    local me, p = windower.ffxi.get_mob_by_target('me'), windower.ffxi.get_player()
    local reach = 20
    if k == 1 then reach = picking.t and os.clock() - picking.t < 30 and picking.reach or 20
    elseif p and p.status == 1 and t.spawn_type == 16 then reach = REACHES[2] end
    reach = reach + (t.model_size or 0) + (me and me.model_size or 0)
    local d = math.sqrt(math.max(0, t.distance or 0))
    return d <= reach and 'in' or d <= reach + (reach < 10 and 4 or 5) and 'near' or 'far'
end
local FAR = {near = {255, 225, 70}, far = {255, 65, 55}}
-- (Dec 27) how far Higher While You Fight has gone: 0 (not lifted) to 1 (all the way up)
local function lifted(o) return o.flifty > 0 and U.clamp((X.lift or 0) / o.flifty, 0, 1) or 0 end
local function arrow_at(k, t, o, a, now)
    if not t then X.draw.point(k); return true end
    local kind = kind_of(t, now)
    local up = height(t, kind, now, 0.1)
    if t.id == X.t and (X.lift or 0) > 0.001 then up = U.clamp(up + X.lift, 0.3, 30) end      -- (Dec 27) your target's name is lifted: measured from there, so the arrow goes over the name
    local _, top, _, _, _, _, vh, _, ay = X.draw.where(t.id)
    local rise
    if top then rise = math.max(ay - top, X.tops[t.id] or 0)
    else                                                 -- the game's own name is there: over that
        local _, yres = I.screen()
        rise = 24 * U.clamp(12 / (math.sqrt(math.max(0, t.distance or 0)) + 5), 0.6, 3) * yres / 1080
    end
    local c = o.acolor == 'own' and a[4] or o.acolor == 'name' and color_of(t, kind) or o.acolor == 'hp' and I.hp_color(t.hpp or 100) or TINT[o.acolor]
    if o.acolor == 'rainbow' then
        local h = now * 0.35 % 1 * 6
        local function ch(d) return math.floor(255 * U.clamp(math.abs((h + d) % 6 - 3) - 1, 0.15, 1)) end
        c = {ch(0), ch(4), ch(2)}
    end
    -- (Dec 27) while your target's name is lifted the arrow stays above it, only smaller (see arrows()): under it, it ran into the name
    if k == 1 then c = {105, 160, 255} end               -- (the one you're picking: blue, as in the game)
    if o.afar == 'both' or o.afar == 'st' and k == 1 then c = FAR[X.range_of(k, t)] or c end
    local p = windower.ffxi.get_player()
    return X.draw.point(k, t.index, t.id, up, rise, c[1], c[2], c[3], WALLS[o.walls], k == 0 and p and p.target_locked and 1 or 0) == 1
end
-- where it sits: how far right and up from its usual place, one for all the arrows or each its own
local REACH = 300
local function place(o, make)
    local k = o.aall and 'all' or o.arrow
    local q = o.apos[k]
    if type(q) ~= 'table' then q = {}; if make then o.apos[k] = q end end
    q.x, q.y = U.clamp(tonumber(q.x) or 0, -REACH, REACH), U.clamp(tonumber(q.y) or 0, -REACH, REACH)
    return q
end
-- and how big: one size for all of them, or each its own
local function size_of(o, key) return U.clamp(tonumber(not o.aall and o.asizes[key or o.arrow] or nil) or o.asize, 25, 400) end
local function resize(o, by)
    local v = U.clamp(I.step(size_of(o), by), 25, 400)       -- (on round numbers: the wheel goes by 5, the buttons by 10)
    if o.aall then o.asize = v else o.asizes[o.arrow] = v end
end
-- one arrow by itself starts where they all were
local function own_place(o)
    if not o.aall and type(o.apos[o.arrow]) ~= 'table' then
        local all = o.apos.all
        o.apos[o.arrow] = {x = type(all) == 'table' and all.x or 0, y = type(all) == 'table' and all.y or 0}
    end
end
-- the mouse on it: drag it anywhere, Ctrl + wheel for its size. (its sides are mostly empty, so only its middle takes the mouse)
local function arrow_under(x, y)
    if not X.on or not X.arrowed or not X.draw then return nil end
    local xres, yres = I.screen()
    for k = 0, 1 do
        if X['point' .. k] then
            local l, t, r, b, near, vw, vh = X.draw.spot(k)
            if l and near > 0 then
                local kx, ky, m = xres / vw, yres / vh, (r - l) * 0.22
                if x >= (l + m) * kx and x < (r - m) * kx and y >= t * ky and y < b * ky then return {near = near, kx = kx, ky = ky} end
            end
        end
    end
end
function X.over(x, y) return arrow_under(x, y) ~= nil end
function X.mouse(t, x, y, delta, ctrl)
    local g = X.grab
    if g then
        if t == 0 then
            if g.moved or math.abs(x - g.mx) > 3 or math.abs(y - g.my) > 3 then
                g.moved = true
                local q = place(set(), true)
                q.x = U.clamp(U.round(g.x + (x - g.mx) / g.kx / g.near), -REACH, REACH)
                q.y = U.clamp(U.round(g.y - (y - g.my) / g.ky / g.near), -REACH, REACH)
            end
            return true
        elseif t == 2 then
            X.grab = nil
            if g.moved then I.save() end
            return true
        end
        return t ~= 10
    end
    if t ~= 1 and not (t == 10 and ctrl) then return false end
    g = arrow_under(x, y)
    if not g then return false end
    local o = set()
    if t == 10 then resize(o, delta > 0 and 5 or -5); I.later(); return true end
    own_place(o)
    local q = place(o, true)
    g.mx, g.my, g.x, g.y = x, y, q.x, q.y
    X.grab = g
    return true
end
local function who(k) local t = windower.ffxi.get_mob_by_target(k); return t and (t.index or 0) > 0 and (t.id or 0) > 0 and t or nil end
local function arrows(o, now, going)
    local W = I.W()
    local hov = W and W.open and W.tab == 'own' and (W.hover or ''):match('^own_arrow_(.+)$')
    local a = ARROW[hov or o.arrow] or ARROW.none
    local t, s = nil, nil
    local p = a[1] ~= 'none' and there()
    local shows = p and (hov or o.awhen == 'always' or o.awhen == 'fight' and p.status == 1 or o.awhen == 'calm' and p.status ~= 1 or o.awhen == 'locked' and p.target_locked)
    if p then t, s = shows and who('t') or nil, who('st') end          -- (the one over somebody you're picking always shows)
    if s and t and s.id == t.id then t = nil end
    X.point0, X.point1 = t and t.id, s and s.id
    if a[1] == 'none' then
        if X.arrowed then X.arrowed = nil; X.draw.arrow(''); X.draw.point(0); X.draw.point(1) end
        if X.arrow then X.arrow.hide(false) end          -- (each frame: one hidden when your target went away is shown again on the next)
        return
    end
    X.arrowed = true
    own_place(o)
    local spot = place(o)
    local turns, floats = o.amove == 'all' or o.amove == 'turn', o.amove == 'all' or o.amove == 'float'
    local small = 1 - 0.35 * lifted(o)                   -- (Dec 27) smaller while your target's name is lifted (it stays above the name)
    X.draw.arrow(a.file, a.cols, a.rows, a.n, turns and a.fps * o.aspeed / 100 or 0, 50 * a.big * size_of(o, a[1]) / 100 * small, floats and o.abounce / 100 or 0, a.shine, spot.x, spot.y, o.aseen / 100)
    local one, two = arrow_at(0, t, o, a, now), arrow_at(1, s, o, a, now)
    if one and two and going then X.arrow_ok = now end
    -- somebody new: Libra's takes a frame or two to be there. The game's stays away meanwhile, or it blinks on each new target (if Libra's doesn't come, it's back in 0.3 s)
    local key = (t and t.id or 0) * 2 + (s and s.id or 0)
    if key ~= X.arrow_key then X.arrow_key = key; if t or s then X.arrow_ok = now end end
    if not o.ahide then if X.arrow then X.arrow.hide(false) end return end
    X.arrow = X.arrow or not X.arrow_why and get('_LibraArrow2', 'hide') or nil
    if not X.arrow then
        if not X.arrow_why then X.arrow_why = X.why; msg('The game\'s own arrow stays as well: ' .. tostring(X.why) .. '.') end
        return
    end
    local gone = (t or s) and going and now - X.arrow_ok < 0.3 or false
    if quiet() then gone = X.arrow_was or false else X.arrow_was = gone end      -- (while you talk to somebody Libra's isn't there; nor does the game's come back if it was hidden)
    local got, why = X.arrow.hide(gone)
    if not got and X.arrow_why ~= why then X.arrow_why = why; msg('The game\'s own arrow stays as well: ' .. tostring(why) .. '.') end
end
-- the game's own !! over NPCs with a quest for you: green, one you can start; blue, somebody with a part in one you're on
local QM
do local f = loadfile(windower.addon_path .. 'questmarks.lua'); local ok, m = pcall(f or function() end); QM = ok and type(m) == 'table' and m or nil end
local CARD
do
    local f = loadfile(windower.addon_path .. 'questcard.lua')
    local ok, m = pcall(f or function() end, {text = function(q) return QM and QM.text(q) end, snd = function(out) I.snd(out) end})
    CARD = ok and type(m) == 'table' and m or nil
    if f and not CARD then msg('The quest card: ' .. tostring(m)) end
end
local spots = {}                                         -- where each mark is on the screen, for the mouse
local MARK = windower.addon_path:gsub('\\', '/') .. 'arrows/small/mark_'
-- (Dec 27) where a name was just drawn, for the icons over it. The helper only answers for a name drawn in its last couple of
-- scenes, and on some frames it misses one even though the name is still there; the icon over it then vanished for a frame
-- (the !! blinking). Its last answer is kept for a moment: the icons' places are from the name's own point, so they don't
-- drift, and the helper draws them only with their name, so a name that's really gone takes its icon with it
local kept, kept_n = {}, 0
local function where_of(D, id, now)
    local r = {D.where(id)}
    if r[1] then
        if not kept[id] then kept_n = kept_n + 1 end
        if kept_n > 400 then kept, kept_n = {}, 1 end
        kept[id] = {t = now, r = r}
        return unpack(r)
    end
    local k = kept[id]
    if k and now - k.t < 0.3 then return unpack(k.r) end
end
-- (Dec 27) a mark that was there a moment ago and isn't sent this frame: sent again as it was, up to a quarter of a second (the helper only
-- draws it with its NPC's name), and why goes into data/blinks_<name>.txt
local held = {}
local function quest_marks(o, t, kind, now)
    X.marked, spots = 0, {}
    if not QM or o.quests == 'off' and not o.qmis then return end
    if now - (X.qm_t or -9) > 1 or not X.qm then
        X.qm_t = now
        local p = windower.ffxi.get_player()
        if p and QM.name ~= p.name then QM.name = p.name; QM.start(p.name) end
        X.qm = p and QM.here(windower.ffxi.get_info().zone, p.main_job_level or 0, not o.qmis) or {}
        QM.tick(now)
    end
    if not next(X.qm) and not next(held) then return end
    local D = X.draw
    local function mark(id, name)
        local q = name and X.qm[name]
        if not q or q[1] ~= 'mission' and (o.quests == 'off' or o.quests == 'start' and q[1] ~= 'available') then return end
        local x, top, _, _, _, vw, vh, ax, ay, _, _, _, _, near = where_of(D, id, now)
        if not x then return end
        local z = 62 * o.qsize / 100 * U.clamp(near or 1, 0.55, 2) * vh / 1080
        local y = top - ay - z - (o.qfloat and 3 + 3 * math.sin(now * 3 + id % 7) or 1) * vh / 1080
        D.owner(id)
        local left, down = math.floor(x - ax - z / 2 + 0.5), math.floor(y + 0.5)
        D.box(MARK .. q[1] .. '.png', left, down, z, z, 255, 255, 255, 255)
        held[id] = {t = now, now = now, name = name, file = MARK .. q[1] .. '.png', x = left, y = down, z = z}
        if id == X.point0 then X.tops[id] = math.max(X.tops[id] or 0, -y) end      -- (your arrow goes over it)
        X.marked = X.marked + 1
        if q[3] then local xres, yres = I.screen(); spots[#spots + 1] = {id = id, x = (x - z / 2) * xres / vw, y = (y + ay) * yres / vh, z = z * xres / vw, h = z * yres / vh, quests = q[3], t = now}; held[id].spot = spots[#spots] end
    end
    if t and kind == 'npc' then mark(t.id, t.name) end
    for _, c in ipairs(crowd.l) do if c.kind == 'npc' and X.plates[c.id] then mark(c.id, c.name) end end
    for id, h in pairs(held) do
        if h.now ~= now then
            if now - h.t > 0.25 or now < h.t or o.quests == 'off' then held[id] = nil
            else
                D.owner(id)
                D.box(h.file, h.x, h.y, h.z, h.z, 255, 255, 255, 255)
                if h.spot then spots[#spots + 1] = h.spot end
                local near = false
                for _, c in ipairs(crowd.l) do if c.id == id then near = true end end
                X.why_mark = not X.qm[h.name] and 'no quest for that name' or not (t and t.id == id) and not near and 'not among those near' or not (t and t.id == id) and not X.plates[id] and 'its name was left out' or 'its place was not known'
            end
        end
    end
end
-- (Dec 28) those you marked in Festivals: the event's pin over their heads, above a !! when they have one as well
do
    local f = loadfile(windower.addon_path .. 'festmarks.lua')
    local ok, m = pcall(f or function() end)
    X.fm = ok and type(m) == 'table' and m or nil
end
X.fest = {}                                              -- id -> its mark, as last looked for (twice a second, with the names)
function X.fest_find(o, now)
    X.fest = {}
    if not X.fm or not o.fest then return end
    local p, i = windower.ffxi.get_player(), windower.ffxi.get_info()
    if not p or #X.fm.read(now, p.name) == 0 then return end
    for _, h in ipairs(X.fm.find(i.zone, O.mob_array(now))) do if h.mob then X.fest[h.mob.id] = h.mark end end
end
function X.fest_draw(o, t, kind, now)
    X.pins = 0
    if not next(X.fest) then return end
    local D = X.draw
    local function pin(id, name)
        local m = X.fest[id]
        if not m then return end
        if m.there == nil then m.there = windower.file_exists(m.icon) end
        local x, top, _, _, _, _, vh, ax, ay, _, _, _, _, near = where_of(D, id, now)
        if not x or not m.there then return end
        near = U.clamp(near or 1, 0.55, 2)
        local z = 76 * o.qsize / 100 * near * vh / 1080
        local q = held[id] and held[id].now == now and held[id].z or 0
        local y = top - ay - z - q - (o.qfloat and 4 + 4 * math.sin(now * 3) or 2) * vh / 1080
        D.owner(id)
        D.box(m.icon, math.floor(x - ax - z / 2 + 0.5), math.floor(y + 0.5), z, z, 255, 255, 255, 255)
        if id == X.point0 then X.tops[id] = math.max(X.tops[id] or 0, -y) end      -- (your arrow goes over it)
        X.pins = X.pins + 1
        m.tall = z
    end
    if t then pin(t.id) end
    for _, c in ipairs(crowd.l) do if X.plates[c.id] and not (t and c.id == t.id) then pin(c.id) end end
end
-- (Dec 30) your pieces with an NPC (JSEPlus): the piece over their head, grey with the time left under it, green once it's done
do
    local f = loadfile(windower.addon_path .. 'jsemarks.lua')
    local ok, m = pcall(f or function() end)
    X.jm = ok and type(m) == 'table' and m or nil
end
X.jse, X.jwide = {}, {}                                  -- id -> its pieces, as last looked for (with the names)
function X.jse_find(o, now)
    X.jse = {}
    if not X.jm or not o.jse then return end
    local p, i = windower.ffxi.get_player(), windower.ffxi.get_info()
    if not p or #X.jm.read(now, p.name) == 0 then return end
    X.jse = X.jm.find(i.zone, O.mob_array(now))
end
function X.jse_draw(o, t, kind, now)
    X.jses = 0
    if not next(X.jse) then return end
    local D, face, time = X.draw, I.st().font or 'Arial', os.time()
    local function put(id)
        local l = X.jse[id]
        if not l then return end
        local x, top, _, _, _, _, vh, ax, ay, _, _, _, _, near = where_of(D, id, now)
        if not x then return end
        near = U.clamp(near or 1, 0.55, 2)
        local s = o.qsize / 100 * near * vh / 1080
        local z, px, gap = 72 * s, U.clamp(math.floor(17 * o.qsize / 100 * math.floor(near * 4 + 0.5) / 4 * vh / 1080 + 0.5), 8, 60), 6 * s
        -- over a !! or a pin, when they have one as well
        local up = (held[id] and held[id].now == now and held[id].z or 0) + (X.fest[id] and X.fest[id].tall or 0)
        local base = top - ay - up - 3 * vh / 1080
        D.owner(id)
        local left = x - ax - (#l * z + (#l - 1) * gap) / 2
        local high = 0
        for i, m in ipairs(l) do
            local words = X.jm.left(m, time)
            local file = words and m.wait or m.done
            local at = left + (i - 1) * (z + gap)
            local lift = not words and o.qfloat and (3 + 3 * math.sin(now * 3)) * vh / 1080 or 0
            local txt = words or 'Ready'
            local key = txt .. '|' .. px
            local w = X.jwide[key]
            if not w then
                if (X.jwide_n or 0) > 300 then X.jwide, X.jwide_n = {}, 0 end
                w = D.width(txt, face, px, 1); X.jwide[key], X.jwide_n = w, (X.jwide_n or 0) + 1
            end
            local y = base - px * 1.25
            local c = words and {205, 210, 220} or {110, 245, 135}
            D.words(txt, face, px, 1, math.floor(at + z / 2 - w / 2 + 0.5), math.floor(y + 0.5), c[1], c[2], c[3], 255, 2)
            if m.there ~= true and now - (m.asked or -9) > 1 then m.asked = now; m.there = windower.file_exists(m.wait) and windower.file_exists(m.done) end
            if m.there then D.box(file, math.floor(at + 0.5), math.floor(y - z - lift + 0.5), z, z, 255, 255, 255, 255) end
            high = math.max(high, z + lift - y)
            X.jses = X.jses + 1
        end
        if id == X.point0 then X.tops[id] = math.max(X.tops[id] or 0, high) end      -- (your arrow goes over it)
    end
    if t then put(t.id) end
    for _, c in ipairs(crowd.l) do if X.plates[c.id] and not (t and c.id == t.id) then put(c.id) end end
end
-- (Dec 27) the GM icon on yourself while a tool here has GM mode on for you (gmicon.lua; off until you want it)
do
    local at = windower.addon_path .. 'gmicon.lua'
    local f = windower.file_exists(at) and loadfile(at)
    if f then
        local ok, m = pcall(f, {set = set, msg = msg, keep = function() I.save(); local W = I.W(); if W and W.open then W.dirty = true end end,
            words = function(i, id) X.me = X.me or get('_LibraMe', 'words'); return X.me and X.me.words(i, id) end})
        if ok and type(m) == 'table' then X.gm = m else msg('The GM icon: ' .. tostring(m)) end
    end
end
-- the icon before a player's name, as the game has it: their linkshell's pearl in its colour, away, looking for a party, a bazaar ...
local BADGE = windower.addon_path:gsub('\\', '/') .. 'marks/'
local name_wide, name_n = {}, 0
local GM = {'gm', 255, 255, 255}
local function badges(o, t, kind)
    X.badges, X.badge_at = 0, 0
    if not o.icons then return end
    local D, face = X.draw, I.st().font or 'Arial'
    local me = X.gm and X.gm.on(os.clock()) and (windower.ffxi.get_player() or {}).id or nil
    local function put(m, k, z)
        local b = m.id == me and GM or O.badge[m.id]
        if not b or m.id >= 0x01000000 then return end
        local x, top, _, _, _, _, vh, ax, ay, _, _, _, _, s = where_of(D, m.id, os.clock())
        if not x then return end
        X.badge_at = X.badge_at + 1
        local name = name_of(m, k)
        local key = name .. '|' .. face
        local w = name_wide[key]
        if not w then                                    -- (measured big, once)
            if name_n > 500 then name_wide, name_n = {}, 0 end
            w = D.width(name, face, 48, 1) / 48; name_wide[key], name_n = w, name_n + 1
        end
        local em = z * s * vh / 1080                     -- its letters just now
        local q = em * 1.33 * o.iconsize / 100
        local c = b[1] == 'ls' and b or {0, 255, 255, 255}
        D.owner(m.id)
        D.box(BADGE .. b[1] .. '.png', math.floor(x - ax - w * em / 2 - em * 0.22 - q + 0.5), math.floor(top - ay + em * 0.36 - q / 2 + 0.5), math.floor(q + 0.5), math.floor(q + 0.5), c[2], c[3], c[4], 255)
        X.badges = X.badges + 1
    end
    if t and (kind == 'party' or kind == 'player') then put(t, kind, 15 * X.z) end
    for _, c in ipairs(crowd.l) do if (c.kind == 'party' or c.kind == 'player') and X.plates[c.id] then put(c, c.kind, 14 * o.rest / 100) end end
end
-- a reload: who had which icon is kept a while (the game only says when somebody comes near or changes). In the temp folder, one for each character
local function badge_file() local p = windower.ffxi.get_player(); return p and p.name and p.name:match('^%a+$') and (os.getenv('TEMP') or '.') .. '/libra_icons_' .. p.name .. '.txt' or nil end
windower.register_event('unload', function()
    local at = badge_file()
    local f = at and next(O.badge) and io.open(at, 'w')
    if not f then return end
    f:write(('%d %d\n'):format(os.time(), windower.ffxi.get_info().zone or 0))
    for id, b in pairs(O.badge) do f:write(('%d %s %d %d %d\n'):format(id, b[1], b[2], b[3], b[4])) end
    f:close()
end)
local function badges_back()
    X.badged = true
    local at = badge_file()
    local f = at and io.open(at, 'r')
    if not f then return end
    local when, zone = (f:read('*l') or ''):match('^(%d+) (%d+)$')
    if when and math.abs(os.time() - tonumber(when)) < 1800 and tonumber(zone) == windower.ffxi.get_info().zone then
        for l in f:lines() do
            local id, k, r, g, b = l:match('^(%d+) (%l+) (%d+) (%d+) (%d+)$')
            id = tonumber(id)
            if id and O.badge[id] == nil and #k < 8 then O.badge[id] = {k, U.clamp(tonumber(r), 0, 255), U.clamp(tonumber(g), 0, 255), U.clamp(tonumber(b), 0, 255)}; O.icon[id] = true end
        end
    end
    f:close()
end
windower.register_event('zone change', function() local me = windower.ffxi.get_player(); for id in pairs(O.badge) do if not me or id ~= me.id then O.badge[id] = nil end end end)
-- how far they are, under the names of NPCs and players: your target's, or everybody's (whole yalms then, so the words don't change all the time)
local far_wide, far_n = {}, 0
local function distances(o, t, kind)
    X.fars = 0
    if o.far == 'off' then return end
    local D, face = X.draw, I.st().font or 'Arial'
    local function put(id, d, exact)
        local x, _, bottom, _, _, _, vh, ax, ay, _, _, _, _, near = where_of(D, id, os.clock())
        if not x or not d or d < 0.01 then return end
        d = math.sqrt(d)
        local px = U.clamp(math.floor(12 * o.farsize / 100 * math.floor(U.clamp(near or 1, 0.5, 2) * 4 + 0.5) / 4 * vh / 1080 + 0.5), 7, 60)
        local txt = exact and ('%.1f\''):format(d) or ('%d\''):format(d + 0.5)
        local key = txt .. '|' .. px
        local w = far_wide[key]
        if not w then
            if far_n > 800 then far_wide, far_n = {}, 0 end
            w = D.width(txt, face, px, 1); far_wide[key], far_n = w, far_n + 1
        end
        local c = d <= 5 and {130, 235, 140} or d <= 21.8 and {225, 225, 230} or {255, 110, 100}
        D.owner(id)
        D.words(txt, face, px, 1, math.floor(x - ax - w / 2 + 0.5), math.floor(bottom - ay + 1.5), c[1], c[2], c[3], 255, 2)
        X.fars = X.fars + 1
    end
    if t and kind ~= 'mob' then put(t.id, t.distance, true) end
    if o.far == 'all' then
        for _, c in ipairs(crowd.l) do
            if c.kind ~= 'mob' and X.plates[c.id] then local m = windower.ffxi.get_mob_by_index(c.index); if m and m.id == c.id then put(c.id, m.distance) end end
        end
    end
end
windower.register_event('incoming chunk', function(id, d) if id == 0x056 and QM then QM.packet(d) end end)
-- Windower's luau replaces error() with one that only prints "Libra Error: ..." and carries on, so a stop here used to
-- print every frame instead of turning the names off once. assert() still really stops.
local function fail(why) assert(false, why) end
-- (Dec 27) names or icons blinking: what went wrong with a frame is written to data/blinks_<name>.txt (a line for each kind now and then, 60 lines at most)
local blink = {n = 0, last = {}}
local function blinked(now, k, what)
    if blink.n >= 60 or now - (blink.last[k] or -9) < 2 then return end
    local p = windower.ffxi.get_player()
    if not p or not p.name:match('^%a+$') then return end
    blink.last[k], blink.n = now, blink.n + 1
    local f = io.open(windower.addon_path .. 'data/blinks_' .. p.name .. '.txt', blink.n == 1 and 'w' or 'a')
    if f then f:write(os.date('%H:%M:%S  ') .. what .. '\n'); f:close() end
end
local MISSED = {'the device was not ready', 'the camera was off: the last one was used', 'the camera was off and there was no last one', 'a place could not be read: the last one was used', 'nobody to draw, though somebody just was'}
local function blinks(now, scenes, drew, m)
    for i, v in ipairs(m) do
        if blink.m and v > (blink.m[i] or 0) then blinked(now, i, MISSED[i] .. ' (' .. v .. ' in all)') end
    end
    blink.m = m
    if blink.scenes then
        local s, d = scenes - blink.scenes, drew - blink.drew
        if (X.many or 0) > 0 and s == 0 and blink.was then blinked(now, 'scene', 'no scene came by in a frame') end
        if (X.many or 0) > 0 and s > 0 and d == 0 then blinked(now, 'drew', s .. ' scenes, nothing drawn') end
        blink.was = s > 0
    end
    blink.scenes, blink.drew = scenes, drew
    if X.why_mark then blinked(now, 'mark', 'a !! would have blinked: ' .. X.why_mark); X.why_mark = nil end
    local n = X.badges or 0
    if (blink.badges or 0) > 0 and n == 0 and (X.many or 0) > 0 then
        local have, plates = 0, 0
        for id in pairs(X.plates or {}) do plates = plates + 1; if O.badge[id] then have = have + 1 end end
        blinked(now, 'icons', ('the icons were gone: %d names, %d of them with an icon known, %d told where'):format(plates, have, X.badge_at or 0))
    end
    blink.badges = n
    if (X.nobody or 0) > (blink.nobody or 0) then blinked(now, 'nobody', 'the game was about to name nobody: the names stayed') end
    blink.nobody = X.nobody
end
local function frame()
    local now, st = os.clock(), I.st()
    local how, scenes, drew, m1, m2, m3, m4, m5, _, between = X.draw.state()
    if (between or 0) > (blink.between or 0) then blinked(now, 'between', 'the game drew in the middle of the lists: it had the last whole ones (' .. between .. ' in all)') end
    blink.between = between or 0
    if m5 then blinks(now, scenes, drew, {m1, m2, m3, m4, m5}) end
    if how ~= 'running' then fail(how) end
    if scenes ~= X.scenes then X.scenes, X.seen = scenes, now end
    local going = now - (X.seen or -1e9) < 0.5
    X.fr = (X.fr or 0) + 1
    local o = set()
    local t, kind = wanted(o, now)
    if X.t ~= (t and t.id or nil) then O.mlist_t = -1e9 end          -- (another target: its bar and icons right away)
    X.t = t and t.id or nil
    X.mob, X.kind = t, kind
    if t then
        local hpp = t.hpp or 0
        local c, h, e = color_of(t, kind), I.hp_color(hpp), st.border or {20, 20, 25}
        local s = st.over.scale or 1
        -- bigger while you fight it: grows and shrinks smoothly
        local p = windower.ffxi.get_player()
        local want = kind == 'mob' and p and p.status == 1 and o.fight / 100 or 1
        X.grow = X.grow + (want - X.grow) * math.min(1, (now - (X.grow_t or now)) * 7)
        X.grow_t = now
        local z = o.size / 100 * X.grow
        -- the card under the mouse on the settings page plays on your target, before you pick it
        local W = I.W()
        local hov = W and W.open and W.tab == 'own' and (W.hover or ''):match('^own_back_(.+)$')
        local q = chosen(hov or o.back, t.id) or KEY.none
        local pic = files(q)
        X.draw.back(q[4], o.power / 100 * (o.calm ~= false and not hov and teaching(t.id, now) and 0.35 or 1), o.wide / 100, q[5], q[6], pic and q[7] or 0, pic and pic.file or '', pic and pic.n or 0)
        local stands
        X.up, stands = height(t, kind, now, 0.1)
        -- (Dec 27) Higher While You Fight: lifted by a share of the monster's own height while your weapon is out, so its model
        -- stays in sight. Glides up and back down like the size does
        local lift = kind == 'mob' and p and p.status == 1 and o.flifty or 0
        if o.flift_low then lift = lift * U.clamp((5 - X.up) / 2, 0, 1) end      -- (tall ones: their name is out of the way as it is, and higher it's off the screen. All of it up to 3 yalms, none from 5)
        X.lift = (X.lift or 0) + (lift - (X.lift or 0)) * math.min(1, (now - (X.lift_t or now)) * 5)
        X.lift_t = now
        if X.lift > 0.001 then X.up = U.clamp(X.up + X.lift, 0.3, 30) end
        X.z = z
        X.draw.set(t.index, t.id, X.up, name_of(t, kind), st.font or 'Arial', 15 * z, U.clamp(72 * s, 50, 140) * z, U.clamp(6.5 * s, 5, 12) * z,
            hpp / 100, lagging(t.id, hpp, now) / 100, c[1], c[2], c[3], h[1], h[2], h[3], e[1], e[2], e[3], WALLS[o.walls], stands)
    else X.draw.clear(); X.grow, X.grow_t = 1, nil; X.lift, X.lift_t = 0, nil end
    local ask = others(o, t, now)
    -- (Dec 27) a door's name, and the arrow over it, go on the door itself
    X.draw.fixed()
    if O.ground and O.ground.door_name then
        local function door(id, index, kind)
            if kind ~= 'npc' then return end
            local m = windower.ffxi.get_mob_by_index(index)
            if not m or m.id ~= id then return end
            local e, n, h = O.ground.door_name(m)
            if e then X.draw.fixed(id, e, n, h) end
        end
        if t then door(t.id, t.index, kind) end
        for k in pairs({t = true, st = true}) do local s = windower.ffxi.get_mob_by_target(k); if s and (not t or s.id ~= t.id) and s.spawn_type ~= 16 then door(s.id, s.index, 'npc') end end
        for _, c in ipairs(crowd.l) do if X.plates[c.id] then door(c.id, c.index, c.kind) end end
    end
    -- the game's own: only left out while Libra's are really being drawn (they have been, and the scene is still going)
    if not X.proved and drew > X.drew0 then X.proved = true end
    if X.many > 0 and drew == X.drew0 then
        X.wait = X.wait or now
        if now - X.wait > 2 then fail('nothing of Libra\'s could be drawn') end
    end
    local hold = going or I.zoning() or now - (X.came or -1e9) < 10      -- (nothing is drawn on the way: the names don't go back for that)
    local id = t and X.proved and hold and t.id or 0
    flush(t and t.id, kind ~= 'mob', kind == 'npc')
    if not X.badged and windower.ffxi.get_player() then badges_back() end
    if X.gm then X.gm.tick(now) end
    badges(o, t, kind)
    quest_marks(o, t, kind, now)
    X.fest_draw(o, t, kind, now)
    X.jse_draw(o, t, kind, now)
    distances(o, t, kind)
    arrows(o, now, going)
    tell(kind == 'mob' and id or 0, id ~= 0 and X.up or 0, now)
    if not hold then ask = ''
    else
        local _, n = ask:gsub('%d+', '')
        for k in pairs(fresh) do if n >= ASKED then break end n = n + 1; ask = ask .. (ask ~= '' and ' ' or '') .. ('%d'):format(k) end
    end
    local gone = O.ground and O.ground.gone_names and O.ground.gone_names() or ''      -- (monsters that dissolved as they died: no name over nothing)
    if gone ~= '' then ask = gone .. (ask ~= '' and ' ' or '') .. ask end
    if not I.zoning() and id ~= 0 then X.held = ask .. (ask ~= '' and ' ' or '') .. ('%d'):format(id) elseif not I.zoning() then X.held = ask end
    local got, why = X.dll.hide(ask .. (ask ~= '' and ' ' or '') .. ('%d'):format(id))    -- (each frame: DressUpPlus puts the game's own back when it's done with it)
    if not got then fail(tostring(why)) end
end
-- the colours on the cards, taken from the pictures themselves: two a frame, so opening a page doesn't hold the game up
local tint, queue = {}, {}
local function card_colors(q)
    if q[9] then return q[9] end
    local c = tint[q[1]]
    if c == nil and helpers() then tint[q[1]] = false; queue[#queue + 1] = q end
    return c or nil
end
local function next_colors()
    for _ = 1, 2 do
        local q = table.remove(queue, 1)
        if not q then return end
        local h = files(q)
        if h then
            local ok, a, b, c, d, e, f, g, i, j = pcall(X.draw.colors, h.card)
            if ok and j then tint[q[1]] = {a, b, c, d, e, f, g, i, j} end
        end
    end
    local W = I.W()
    if #queue == 0 and W and W.open then W.dirty = true end
end
windower.register_event('prerender', function()
    if #queue > 0 then next_colors() end
    if not X.on then
        -- on by itself: a moment after you're in the game (each character by its own setting). If it couldn't, not again until you ask
        if not X.failed and I.st() and not I.zoning() and windower.ffxi.get_player() and set().world then
            X.auto_t = X.auto_t or os.clock()
            if os.clock() - X.auto_t > 3 then
                X.auto_t = nil
                X.switch(true, true)
                if X.on then return end
            end
        else X.auto_t = nil end
        -- off: the game's own arrow must be there. One that was hidden and couldn't be reached then (no target) is shown once it can be, after a reload too
        local now = os.clock()
        if now - (X.idle or -1e9) > 0.2 then
            X.idle = now
            if X.arrow == nil and not X.idle_tried then X.idle_tried = true; X.arrow = get('_LibraArrow2', 'hide') end
            if X.arrow then pcall(X.arrow.hide, false) end
        end
        return
    end
    local ok, why = pcall(frame)
    if ok and X.draw then X.draw.done() end              -- (the lists are whole now: the helper draws them from the next scene on)
    if not ok then X.failed = true; off((tostring(why):gsub('^.-:%d+: ', ''))) end
end)
-- the mouse on a !!: its quest's card
function X.card_click(t, x, y) return CARD and CARD.click(t, x, y) or false end
function X.card_where() return CARD and CARD.where() end
function X.card_heard() if CARD then CARD.heard() end end
function X.card_on(x, y) return CARD and CARD.on(x, y) or false end
windower.register_event('prerender', function()
    if not CARD then return end
    local st, now, W, at = I.st(), os.clock(), I.W(), nil
    local o = st and st.own_name
    if not st or not X.on or type(o) ~= 'table' or o.qcard == false or I.zoning() then return CARD.off() end
    if X.mx and not X.grab and not (W and W.open and W.geo and X.mx >= W.geo.x and X.mx < W.geo.x + W.geo.w and X.my >= W.geo.y and X.my < W.geo.y + W.geo.h) then
        for _, s in ipairs(spots) do
            if now - s.t < 0.3 and X.mx >= s.x and X.mx < s.x + s.z and X.my >= s.y and X.my < s.y + s.h then at = s break end
        end
    end
    local ok, why = pcall(CARD.frame, now, at, st, (windower.ffxi.get_player() or {}).name, X.mx, X.my, o.qstay)
    if not ok then pcall(CARD.destroy); CARD = nil; msg('The quest card stopped: ' .. tostring(why)) end
end)
windower.register_event('postrender', function() if CARD then CARD.drawn(os.clock()) end end)
windower.register_event('unload', function() if CARD then pcall(CARD.destroy) end off() end)
-- where a name of Libra's is on the screen, for what Libra puts by it. nil: not one of them, or not drawn yet
X.geos, X.asks = {}, {}
-- somebody Libra names, and the game isn't about to name just now: in another wing, too far away, out of its sight. What Libra puts by them would be flat on the screen then, right
-- through the walls. Only when it's known: they were asked about for a while, and the game does say whom it names
function X.gone(id)
    if not X.on or not X.heard or X.t == id or X.plates[id] then return false end
    local o, now = set(), os.clock()
    local q = X.asks[id]
    if o.unnamed == 'show' or not q or now - q.at > 1 or now - q.since < 0.5 or now - (seen_at[id] or -1e9) < 0.3 then return false end
    local me = windower.ffxi.get_player()
    return not (me and me.id == id)
end
function X.plate(id)
    if not X.on or not (X.t == id and X.proved or X.plates and X.plates[id]) then return nil end
    local g = X.geos[id]
    if g and g.fr == X.fr then return g end              -- (asked more than once a frame)
    local x, top, bottom, w, depth, vw, vh, ax, ay, bx, by, bw, bh, s = X.draw.where(id)
    if not x then return g and X.fr - g.fr < 30 and g or nil end
    local xres, yres = I.screen()
    SCALE = vh / yres
    local target = X.t == id
    local near = s * (target and (X.z or 1) or set().rest / 100)
    if X.geo_n and X.geo_n > 300 then X.geos, X.geo_n = {}, 0 end
    if not g then X.geo_n = (X.geo_n or 0) + 1 end
    g = {x = x * xres / vw, top = top * yres / vh, bottom = bottom * yres / vh, w = w * xres / vw, target = target, fr = X.fr, hangs = high[id] and high[id].stands == 0 or nil,
        bx = bx * xres / vw, by = by * yres / vh, bw = bw * xres / vw, bh = bh * yres / vh, k = bh * yres / vh / 6,
        near = near, small = math.min(near, 1.5)}          -- small: icons and the info line stop growing sooner, or a long row fills the screen
    X.geos[id] = g
    return g
end
function X.target() return X.on and X.t and X.kind == 'mob' and X.mob or nil end
X.basic = set                                            -- (for the Basics page)
function X.follow()                                      -- other settings came in: on or off as they say
    local w = set().world
    X.failed = nil
    if not w and X.on then off() elseif w and not X.on then X.auto_t = -1e9 end
end
-- on and off, from the page or by typing
function X.switch(on, quiet)
    if not quiet then set().world = on and true or false; X.failed = nil end      -- (kept: it comes on by itself next time, or stays off)
    if not on then off(); msg('Libra\'s names are off: the game shows its own again.'); return end
    if not helpers() then X.failed = true; msg('Libra can\'t draw the names: ' .. X.why .. '.'); return end
    local ok, how = pcall(X.draw.start)
    if not ok or how ~= 'running' then pcall(X.draw.stop); X.failed = true; msg('Libra can\'t draw the names: ' .. tostring(how) .. '.'); return end
    pcall(X.draw.colors, windower.addon_path .. 'img/bars/gem.png')      -- (the first picture read takes longest: here, not in a fight)
    local _, scenes, drew = X.draw.state()
    X.on, X.proved, X.drew0, X.scenes, X.seen, X.said, X.wait, X.plates, X.geos, X.many, crowd.t, crowd.asked = true, false, drew or 0, scenes, os.clock(), nil, nil, {}, {}, 0, -1e9, nil
    if not quiet then msg('Libra draws the names itself, from now on. Who gets one: //libra setup, On Target. //libra name again turns it off.') end
end
local function keep() I.save() local W = I.W(); if W and W.open then W.dirty = true end end
local function arrow_set(b, v)                            -- //libra name arrow size | speed | bounce | solid | when
    local o, n = set(), tonumber(v)
    if b == 'size' then if n then resize(o, U.round(n) - size_of(o)); keep() end return 'size ' .. size_of(o) .. '% (25 to 400)'
    elseif b == 'speed' then if n then o.aspeed = U.clamp(U.round(n), 25, 300); keep() end return 'speed ' .. o.aspeed .. '% (25 to 300)'
    elseif b == 'bounce' then if n then o.abounce = U.clamp(U.round(n), 25, 400); keep() end return 'bounce ' .. o.abounce .. '% (25 to 400)'
    elseif b == 'solid' then if n then o.aseen = U.clamp(U.round(n), 20, 100); keep() end return 'solid ' .. o.aseen .. '% (20 to 100)'
    elseif b == 'when' then
        if v == 'always' or v == 'fight' or v == 'calm' or v == 'locked' then o.awhen = v; keep() end
        return 'shows ' .. ({always = 'always', fight = 'only while you fight', calm = 'only out of a fight', locked = 'only locked on'})[o.awhen] .. ' (always | fight | calm | locked)'
    end
end
function X.command(cmd, args)
    if cmd ~= 'name' then return false end
    local a, b, o = (args[1] or ''):lower(), (args[2] or ''):lower(), set()
    if a == 'size' then
        local n = tonumber(b)
        if n then o.size = U.clamp(U.round(n), 50, 200); keep() end
        msg('Name size: ' .. o.size .. '%.' .. (n and '' or ' //libra name size 50 to 200.'))
    elseif a == 'unnamed' then
        if b == 'hide' or b == 'show' then o.unnamed = b; keep() end
        msg('HP bars and debuffs of anybody the game shows no name for ' .. (o.unnamed == 'show' and 'are drawn flat, through walls' or 'are hidden') .. '. //libra name unnamed hide | show.')
    elseif a == 'walls' and b == 'others' then
        local c = (args[3] or ''):lower()
        if WALLS[c] then o.walls_rest = c; keep() end
        msg('Behind walls everyone else\'s name ' .. ({fade = 'fades', hide = 'is hidden', show = 'shows as usual'})[o.walls_rest] .. '. //libra name walls others fade | hide | show.')
    elseif a == 'walls' then
        if WALLS[b] then o.walls = b; keep() end
        msg('Behind walls the name ' .. ({fade = 'fades', hide = 'is hidden', show = 'shows as usual'})[o.walls] .. '. //libra name walls fade | hide | show.')
    elseif (a == 'arrow' or a == 'cursor') and b == 'place' then
        local c, d = (args[3] or ''):lower(), tonumber(args[4])
        local q = place(o, true)
        if c == 'reset' then q.x, q.y = 0, 0; keep()
        elseif tonumber(c) and d then q.x, q.y = U.clamp(U.round(tonumber(c)), -REACH, REACH), U.clamp(U.round(d), -REACH, REACH); keep() end
        msg('Target arrow: ' .. q.x .. ' to the right and ' .. q.y .. ' up from its usual place. Drag it with the mouse, or //libra name arrow place <right> <up> | reset.')
    elseif (a == 'arrow' or a == 'cursor') and arrow_set(b) then msg('Target arrow: ' .. arrow_set(b, (args[3] or ''):lower()) .. '.')
    elseif a == 'arrow' or a == 'cursor' then
        local want = table.concat(args, ' ', 2):lower()
        local found
        for _, q in ipairs(ARROWS) do if q[1] == want or q[2]:lower() == want then found = q end end
        if want ~= '' then for _, q in ipairs(ARROWS) do if not found and q[2]:lower():find(want, 1, true) then found = q end end end
        if want == 'off' or want == 'game' or want == 'none' then
            found = ARROW.none
            X.arrow = X.arrow or get('_LibraArrow2', 'hide')
            if X.arrow then pcall(X.arrow.hide, false, true) end       -- (whoever hid it)
        end
        if found then o.arrow = found[1]; keep() elseif want ~= '' then msg('No arrow called "' .. want .. '".') end
        local names = {}
        for i, q in ipairs(ARROWS) do names[i] = q[1] end
        msg('Target arrow: ' .. ARROW[o.arrow][2] .. (X.on and '' or ' (once Libra draws the names: //libra name)') .. '. All of them: ' .. table.concat(names, ' ') .. '.')
    elseif a == 'check' then                             -- what your party's names are placed by, for when one looks wrong
        local pt = windower.ffxi.get_party() or {}
        for _, k in ipairs({'p0', 'p1', 'p2', 'p3', 'p4', 'p5'}) do
            local m = pt[k] and pt[k].mob and windower.ffxi.get_mob_by_index(pt[k].mob.index or 0)
            if m then
                local h, tall = high[m.id], O.game_h(m.index)
                msg(('%s: race %s, status %s, stands %s tall, name at %s%s'):format(pt[k].name or '?', tostring(m.race), tostring(m.status), type(tall) == 'number' and ('%.2f'):format(tall) or '?',
                    h and ('%.2f'):format(h.up) or '?', h and h.stands == 1 and ' (by its height)' or ''))
            end
        end
        local cam = {pcall(X.draw and X.draw.state or error)}
        if cam[1] and cam[12] then msg('The game\'s own camera: ' .. (cam[12] == 0 and 'not found, so the names go by the graphics card\'s alone, as before' or ('read %d times: the same as the graphics card\'s %d times, another %d, and used instead %d'):format(cam[13], cam[14], cam[15], cam[16])) .. '.') end
    elseif a == 'ride' then                              -- what the game keeps about you on a mount, to find where it hangs your name
        X.riding = not X.riding and {n = 0, t = 0} or nil
        msg(X.riding and 'Recording what the game knows about you on mounts. Get on a few, stand still about 3 seconds on each, then run a little. //libra name ride: done.' or 'Recording is done: data/ride_' .. (windower.ffxi.get_player() or {name = 'x'}).name .. '.txt')
    elseif a == 'gm' and X.gm then
        if not X.on then msg('Libra has to draw the names for this: //libra name') else X.gm.command(b) end
    elseif a == 'players' then
        if b == 'everyone' or b == 'on' then b = 'all' end
        if b == 'all' or b == 'party' or b == 'off' then o.players = b; keep() end
        msg('Libra\'s names over players: ' .. ({all = 'everyone', party = 'your party and alliance', off = 'nobody'})[o.players] .. '. //libra name players all | party | off.')
    elseif a == 'npcs' or a == 'monsters' then
        local k = a == 'npcs' and 'npcs' or 'mobs'
        if b == 'on' or b == 'off' then o[k] = b == 'on'; keep() end
        msg('Libra\'s names over ' .. (a == 'npcs' and 'NPCs' or 'the other monsters') .. ': ' .. (o[k] and 'on' or 'off') .. '. //libra name ' .. a .. ' on | off.')
    elseif a == 'back' or a == 'background' then
        local want = table.concat(args, ' ', 2):lower()
        if want == 'off' then want = 'none' end
        local plain = function(v) return (v:lower():gsub('[^%w]', '')) end
        local hit = KEY[want]
        if not hit and plain(want) ~= '' then              -- by its words: exactly, else the first that has them
            for pass = 1, 2 do
                for _, q in ipairs(ALL) do
                    if not hit and (pass == 1 and plain(q[2]) == plain(want) or pass == 2 and plain(q[2]):find(plain(want), 1, true)) then hit = q end
                end
            end
        end
        if hit then o.back = hit[1]; keep() end
        msg((hit and 'Living background: ' .. hit[2] or (want == '' and 'Living background: ' .. KEY[o.back][2] or 'No background called "' .. want .. '"')) .. '. All ' .. #ALL .. ' are in //libra setup, On Target.')
    elseif a == 'distance' then
        if b == 'target' or b == 'all' or b == 'off' then o.far = b; keep()
        elseif b == 'size' and tonumber(args[3]) then o.farsize = U.clamp(U.round(tonumber(args[3])), 50, 250); keep() end
        msg('Distance under the names of NPCs and players: ' .. ({target = 'your target\'s', all = 'everybody\'s', off = 'off'})[o.far] .. ', at ' .. o.farsize .. '%. //libra name distance target | all | off | size <percent>.')
    elseif a == 'festivals' or a == 'fest' then
        if b == 'on' or b == 'off' then o.fest = b == 'on'; crowd.t = -1e9; keep() end
        msg('Pins over those you marked in Festivals (//fest): ' .. (o.fest and 'on' or 'off') .. (X.fm and '' or ', but festmarks.lua is missing') .. '. Up now: ' .. (X.pins or 0) .. '. //libra name festivals on | off.')
    elseif a == 'upgrades' or a == 'jse' then
        if b == 'on' or b == 'off' then o.jse = b == 'on'; crowd.t = -1e9; keep() end
        msg('Your pieces being upgraded (JSEPlus), over the NPC who has them: ' .. (o.jse and 'on' or 'off') .. (X.jm and '' or ', but jsemarks.lua is missing') .. '. Up now: ' .. (X.jses or 0) .. '. //libra name upgrades on | off.')
    elseif a == 'quests' or a == 'quest' then
        if b == 'missions' then
            local c = (args[3] or ''):lower()
            if c == 'on' or c == 'off' then o.qmis = c == 'on'; X.qm = nil; keep() end
            msg('Red !! over NPCs with a part in the mission you\'re on: ' .. (o.qmis and 'on' or 'off') .. '. //libra name quests missions on | off.')
            return true
        end
        if b == 'card' then
            local c = (args[3] or ''):lower()
            if c == 'on' or c == 'off' then o.qcard = c == 'on'; keep()
            elseif c == 'click' then o.qstay = 0; keep()
            elseif tonumber(c) then o.qstay = U.clamp(U.round(tonumber(c)), 1, 120); keep() end
            msg('Pointing at a !! shows its quest: ' .. (o.qcard ~= false and 'on' or 'off') .. '. When they walk off it stays ' .. (o.qstay == 0 and 'until you click it' or o.qstay .. ' seconds') .. '. //libra name quests card on | off | <seconds> | click.')
            return true
        end
        if b == 'size' then
            local n = tonumber(args[3])
            if n then o.qsize = U.clamp(U.round(n), 50, 300); keep() end
            msg('Quest mark size: ' .. o.qsize .. '%. //libra name quests size 50 to 300.')
            return true
        end
        if b == 'on' or b == 'start' or b == 'off' then o.quests = b; X.qm = nil; keep() end
        msg('Quest marks over NPCs: ' .. ({on = 'quests you can start (green), and who has a part in those you\'re on (blue)', start = 'only quests you can start', off = 'off'})[o.quests] .. '. //libra name quests on | start | off.')
        if QM and not QM.known then msg('Your quest log isn\'t known yet: the game sends it when you change areas.')
        elseif QM and b == '' then
            local p, n = windower.ffxi.get_player(), 0
            for name, q in pairs(p and QM.here(windower.ffxi.get_info().zone, p.main_job_level or 0, not o.qmis) or {}) do n = n + 1; if n <= 15 then msg((q[1] == 'mission' and 'Mission: ' or q[1] == 'available' and 'Can start: ' or 'You\'re on: ') .. name .. ' - ' .. table.concat(q[2], ', ')) end end
            if n == 0 then msg('Nobody here, as far as Libra knows.') elseif n > 15 then msg('And ' .. n - 15 .. ' more.') end
        end
    elseif a == 'check' then
        if not helpers() then msg('The test can\'t run: ' .. X.why .. '.'); return true end
        local _, s = pcall(X.dll.state)
        local _, how, scenes, drew = pcall(X.draw.state)
        msg('Libra\'s names: ' .. (X.on and 'on' or 'off') .. '. Where the game draws names: ' .. tostring(s) .. '. Libra\'s own: ' .. tostring(how) .. ', drawn ' .. tostring(drew) .. ' of ' .. tostring(scenes) .. ' frames, ' .. (X.many or 0) .. ' others named, ' .. (X.sent or 0) .. ' pieces with them, ' .. (X.marked or 0) .. ' quest marks. Arrow: ' .. ARROW[o.arrow][2] .. (o.arrow ~= 'none' and ', the game\'s own is ' .. (X.arrow and tostring(X.arrow.state()) or tostring(X.arrow_why or 'not touched')) or '') .. '.')
    else X.switch(not X.on); keep() end
    return true
end
-- the On Target page of //libra setup
local function stays(now)                                -- (one you typed is in the list too)
    local l = {{0, 'Until Clicked', 'Wherever the mouse goes, until you click the card or point at another !!'}, {2, '2 Seconds'}, {4, '4 Seconds'}, {8, '8 Seconds'}, {15, '15 Seconds'}, {30, '30 Seconds'}, {60, '1 Minute'}}
    for _, q in ipairs(l) do if q[1] == now then return l end end
    l[#l + 1] = {now, now .. ' Seconds'}
    return l
end
local SECTIONS = {{'names', 'Names', 'Whose names Libra draws, how big, and behind walls'}, {'bar', 'HP Bar', 'Your target\'s HP bar on the monster: its numbers, size and color'}, {'arrow', 'Arrow', 'What points at your target'},
    {'backs', 'Backgrounds', 'What plays behind your target\'s name'}, {'quests', 'Quest Marks', 'The !! over NPCs, and the card about their quest'}}
function X.page(p, A)
    local o, st = set(), I.st()
    local GOLD = {230, 190, 90}
    local function num(k, d, lo, hi) return function() o[k] = U.clamp(I.step(o[k], d), lo, hi) end end
    if o.calm == nil then o.calm = true end
    X.sec = X.sec or 'names'
    A.choices(p, A.L1, A.Y0, 616, 'own_sec_', SECTIONS, X.sec, function(v) I.snd(false); X.sec = v; if v == 'arrow' then arrows_list() end A.changed() end)
    local top = A.Y0 + 28
    if X.sec == 'names' then
        local shown = {on = X.on}
        local also = o.mobs and (o.npcs and 'both' or 'mobs') or o.npcs and 'npcs' or 'none'
        local many = {{15, 'Up To 15'}, {30, 'Up To 30'}, {60, 'Up To 60'}}
        if o.most ~= 15 and o.most ~= 30 and o.most ~= 60 then many[4] = {o.most, 'Up To ' .. o.most} end
        local rows = {
            {'s', shown, 'on', 'Libra Draws Them', 'In the game\'s world, instead of the game\'s own names. Kept for each character', nil, function(v) X.switch(v) end},
            {'d', 'Players', {{'all', 'Everyone'}, {'party', 'Your Party', 'Your party and alliance, trusts and pets'}, {'off', 'Nobody'}}, o.players, function(v) o.players = v; crowd.t = -1e9 end, 'Whose names Libra draws'},
            {'d', 'Others Around You', {{'both', 'Monsters And NPCs'}, {'mobs', 'Monsters'}, {'npcs', 'NPCs'}, {'none', 'Nobody'}}, also,
                function(v) o.mobs, o.npcs = v == 'both' or v == 'mobs', v == 'both' or v == 'npcs'; crowd.t = -1e9 end, 'Besides your target, which always gets one when it\'s a monster'},
            {'d', 'Distance Under Names', {{'target', 'Your Target'}, {'all', 'Everybody', 'NPCs and players, in whole yalms'}, {'off', 'Nobody'}}, o.far, function(v) o.far = v end, 'NPCs and players. Green: melee range. White: casting range. Red: farther. A monster\'s is set in HP Bar'},
            {'n', 'Distance Size', o.farsize .. '%', num('farsize', -10, 50, 250), num('farsize', 10, 50, 250)},
            {'n', 'Fallen Players\' Names', o.fallen .. '%', num('fallen', -5, 10, 100), num('fallen', 5, 10, 100), 'How bright the name of somebody who\'s down is. Lower is darker'},
            {'d', 'How Many At Once', many, o.most, function(v) o.most = v; crowd.asked = nil; crowd.t = -1e9 end, 'The nearest ones. The rest keep the game\'s own names. Fewer is lighter in a crowded town'},
        }
        if X.gm then rows[#rows + 1] = {'s', {on = o.gmicon}, 'on', 'GM Icon On You', 'While a tool on this PC has GM mode on for you. Only you see it. First time: //libra name gm on, then off', nil, function(v) X.gm.switch(v) end} end
        A.part(p, A.L1, top, A.WD, 'Names And HP Bars In The World', rows)
        A.part(p, A.L2, top, A.WD, 'Size And Walls', {
            {'n', 'Your Target\'s Size', o.size .. '%', num('size', -10, 50, 200), num('size', 10, 50, 200)},
            {'n', 'While You Fight It', o.fight .. '%', num('fight', -10, 100, 200), num('fight', 10, 100, 200), 'It grows by this much when you draw your weapon. 100%: it stays as it is'},
            {'n', 'Higher While You Fight', o.flifty == 0 and 'Off' or (('+%g Yalm'):format(o.flifty) .. (o.flifty == 1 and '' or 's')), function() o.flifty = U.clamp(o.flifty - 0.5, 0, 6) end, function() o.flifty = U.clamp(o.flifty + 0.5, 0, 6) end, 'Lifted this far above the monster when you draw your weapon, so you can see the model; the arrow above it gets smaller. Off: where it always is'},
            {'s', o, 'flift_low', 'Lower On Tall Monsters', 'Higher While You Fight counts in full up to 3 yalms tall, less above that, and not at all from 5: there the name would leave the screen. Off: the same for every monster'},
            {'n', 'Everyone Else\'s Size', o.rest .. '%', num('rest', -10, 50, 200), num('rest', 10, 50, 200)},
            {'d', 'Target Behind Walls', {{'fade', 'Fades'}, {'hide', 'Hidden'}, {'show', 'Shows As Usual'}}, o.walls, function(v) o.walls = v end},
            {'d', 'Others Behind Walls', {{'fade', 'Fade'}, {'hide', 'Hidden'}, {'show', 'Show As Usual'}}, o.walls_rest, function(v) o.walls_rest = v; crowd.asked = nil end, 'Everybody but your target'},
            {'d', 'Bars Out Of Sight', {{'hide', 'Hidden'}, {'show', 'Flat, Through Walls'}}, o.unnamed, function(v) o.unnamed = v end, 'Somebody the game shows no name for: in another wing, or too far away. Your party too'},
            {'s', o, 'icons', 'Icons Before Names', 'The game\'s own: linkshell in its colour, away, looking for a party, bazaar, mentor ...'},
            {'n', 'Icon Size', o.iconsize .. '%', num('iconsize', -10, 50, 300), num('iconsize', 10, 50, 300)},
        })
        return
    elseif X.sec == 'bar' then
        local l, r, c = I.bar_parts()
        A.part(p, A.L1, top, A.WD, 'Your Target\'s HP Bar', l)
        local y = A.part(p, A.L2, top, A.WD, 'Level, Job And ID', r)
        A.part(p, A.L2, y, A.WD, 'Casts And Moves On It', c)
        return
    elseif X.sec == 'quests' then
        A.part(p, A.L1, top, A.WD, 'Quest Marks', {
            {'d', 'Quest Marks', {{'on', 'Start + Under Way', 'Green: you can start one there. Blue: somebody with a part in one you\'re on'}, {'start', 'Only To Start'}, {'off', 'None'}}, o.quests, function(v) o.quests = v; X.qm = nil end, 'The game\'s own !! over NPCs, from your quest log: it comes when you change areas. Point at one with the mouse to see its quest'},
            {'s', o, 'qmis', 'Mission Marks', 'Red: somebody with a part in the mission you\'re on, of your nation or a story. Which step you\'re at isn\'t known, so it can be more than one'},
            {'n', 'Quest Mark Size', o.qsize .. '%', num('qsize', -10, 50, 300), num('qsize', 10, 50, 300)},
            {'s', o, 'qfloat', 'Quest Marks Float', 'They bob up and down a little'},
            {'s', o, 'fest', 'Festivals Pins', 'A pin over the people and moogles you marked in Festivals (//fest). As big as the quest marks'},
            {'s', o, 'jse', 'Upgrades (JSEPlus)', 'Your piece over the NPC who is upgrading it: grey with the time left, green once it\'s ready'},
        })
        A.part(p, A.L2, top, A.WD, 'Quest Card', {
            {'s', o, 'qcard', 'Quest Card', 'Point at a !! with the mouse: which quest it is, what to bring and what you get'},
            {'d', 'Quest Card Stays', stays(o.qstay), o.qstay, function(v) o.qstay = v end, 'How long a quest\'s card stays when they walk off. Move the mouse away and it closes in a second; on the card, it stays'},
        })
        return
    elseif X.sec == 'arrow' then
        local kinds = {{'creatures', 'Creatures', 'Pointing their weapon at your target, or diving at it'}, {'attacks', 'Attacks'}, {'weapons', 'Weapons'}, {'own', 'Your Own', 'Pictures you put in Libra\'s arrows folder'}}
        X.kind_at = X.kind_at or ARROW[o.arrow] and ARROW[o.arrow][5] or 'creatures'
        A.card(p, A.L1, top, 616, 30 + 2 * 78 + 4, 'Target Arrow')
        A.choices(p, A.L1 + 140, top + 5, 340, 'own_kind_', kinds, X.kind_at, function(v) I.snd(false); X.kind_at = v; arrows_list(); A.changed() end, 'What points at your target. Click the one that\'s on again for the game\'s own')
        p.lab(A.L1 + 604, top + 15, A.cut(ARROW[o.arrow][2], 8.5, 116), 8.5, GOLD, 'r')
        local n = 0
        for _, a in ipairs(ARROWS) do
            if a[1] == 'none' or a[5] == X.kind_at then
                local x, yy, w = A.L1 + 9 + n % 6 * 100, top + 30 + math.floor(n / 6) * 78, 97
                local name, on = 'own_arrow_' .. a[1], o.arrow == a[1]
                local hot = p.hover == name
                n = n + 1
                p.fill(x, yy, w, 74, on and GOLD or hot and p.bcol or p.edge); p.fill(x, yy, w, 74, hot and p.hov or p.tile, on and 2 or 1)
                if a.card and windower.file_exists(a.card) then p.icon(x + 24, yy + 5, 49, a.card, hot and p.hov or p.tile)
                else p.lab(x + w / 2, yy + 30, a[1] == 'none' and 'v' or '--', 14, p.soft, 'c') end
                p.lab(x + w / 2, yy + 64, A.cut(a[2], 8, w - 6), 8, on and GOLD or {240, 240, 245}, 'c')
                p.hit(x, yy, w, 74, name, function() local out = o.arrow == a[1] or a[1] == 'none'; I.snd(out); o.arrow = out and 'none' or a[1]; A.changed() end, a[3])
            end
        end
        if X.kind_at == 'own' and n < 2 then p.lab(A.L1 + 120, top + 66, 'Put A .png In Libra\'s Arrows Folder, Then Open This Page Again', 8.5, p.soft) end
        local y = top + 30 + 2 * 78 + 12
        A.part(p, A.L1, y, A.WD, 'Its Look', {
            {'n', 'Size', size_of(o) .. '%', function() resize(o, -10) end, function() resize(o, 10) end, 'Up to 400%. Ctrl + mouse wheel over the arrow itself does the same'},
            {'d', 'Color', TINTS, o.acolor, function(v) o.acolor = v end, 'The one over somebody you\'re picking for a spell is blue'},
            {'d', 'Color By Distance', {{'both', 'Both Arrows', 'Your target\'s, and the one you\'re picking with. Red: too far. Yellow: nearly there. In range: its usual color'}, {'st', 'Only While Picking', 'As in the game: blue in range, yellow nearly, red too far'}, {'off', 'Off'}}, o.afar, function(v) o.afar = v end, 'Red: too far. Yellow: nearly there. In range: its usual color. On what you fight it goes by your weapon, else by casting range'},
            {'n', 'How Solid', o.aseen .. '%', num('aseen', -10, 20, 100), num('aseen', 10, 20, 100), 'Less: you see through it'},
            {'d', 'Movement', MOVES, o.amove, function(v) o.amove = v end, 'Locked on, it turns quicker and sits closer'},
            {'n', 'Speed', o.aspeed .. '%', num('aspeed', -25, 25, 300), num('aspeed', 25, 25, 300), 'How fast it moves or turns'},
            {'n', 'Bounce', o.abounce .. '%', num('abounce', -25, 25, 400), num('abounce', 25, 25, 400), 'How far it goes up and down when it floats'},
        })
        own_place(o)
        local spot = place(o)
        local function by(k, d) return function() local q = place(o, true); q[k] = U.clamp(q[k] + d, -REACH, REACH) end end
        A.part(p, A.L2, y, A.WD, 'Where And When', {
            {'n', 'Height', (('%+d'):format(spot.y):gsub('^%+0$', '0')), by('y', -5), by('y', 5), 'Or drag the arrow itself with the mouse, any time'},
            {'n', 'Left And Right', (('%+d'):format(spot.x):gsub('^%+0$', '0')), by('x', -5), by('x', 5), 'Or drag the arrow itself with the mouse, any time'},
            {'s', o, 'aall', 'Same Place And Size For All', 'Off: each arrow remembers its own'},
            {'b', 'Usual Place And Size', 'Put It Back', function() local q = place(o, true); q.x, q.y = 0, 0; resize(o, 100 - size_of(o)); A.changed() end, 'Right over your target, at 100%'},
            {'d', 'It Shows', {{'always', 'Always'}, {'fight', 'Only In A Fight'}, {'calm', 'Only Out Of A Fight'}, {'locked', 'Only Locked On'}}, o.awhen, function(v) o.awhen = v end, 'The rest of the time the game\'s own arrow is there'},
            {'s', o, 'ahide', 'Hide The Game\'s Arrow', 'The game\'s target box (name and bar by the party list) goes too: to the game they\'re one piece'},
        })
        return
    end
    -- the backgrounds (places by region)
    local pages = {{'elements', 'Elements'}, {'spells', 'Spells'}, PICTURES and {'moves', 'Blue Magic'} or nil, PICTURES and {'places', 'Places'} or nil}
    X.tab_at = X.tab_at or (o.back:sub(1, 3) == 'sp:' and 'spells' or o.back:sub(1, 3) == 'mv:' and 'moves' or (o.back:sub(1, 3) == 'pl:' or o.back == 'area') and 'places' or 'elements')
    A.card(p, A.L1, top, 616, 30 + 6 * 40 + 4, 'Target Background')
    A.choices(p, A.L1 + 140, top + 5, 340, 'own_page_', pages, X.tab_at, function(v) I.snd(false); X.tab_at = v; A.changed() end, 'What plays behind your target\'s name. Click the one that\'s on again to turn it off')
    if X.tab_at ~= 'places' then p.lab(A.L1 + 604, top + 15, A.cut(KEY[o.back][2], 8.5, 116), 8.5, GOLD, 'r') end
    local y = top + 30 + 6 * 40 + 12
    local how = {
        {'n', 'Background Strength', o.power .. '%', num('power', -10, 20, 100), num('power', 10, 20, 100)},
        {'n', 'Background Size', o.wide .. '%', num('wide', -10, 50, 200), num('wide', 10, 50, 200)},
        {'s', o, 'calm', 'Calmer Under AzureBook', 'While AzureBook shows a move this monster teaches over it, its background steps back'},
    }
    if not PICTURES then how[3] = nil end
    A.part(p, A.L1, y, A.WD, 'How It Looks', how)
    local function tile(i, name, on, there, c, words, click, tip)
        local w = 97
        local x, yy = A.L1 + 9 + (i - 1) % 6 * 100, top + 30 + math.floor((i - 1) / 6) * 40
        local hot = p.hover == name
        p.fill(x, yy, w, 37, on and GOLD or hot and p.bcol or p.edge); p.fill(x, yy, w, 37, hot and p.hov or p.tile, on and 2 or 1)
        -- its colours: top, middle and bottom, as in the picture
        p.fill(x + 4, yy + 4, w - 8, 16, {c[1], c[2], c[3]}); p.fill(x + 4, yy + 9, w - 8, 7, {c[4], c[5], c[6]}); p.fill(x + 4, yy + 16, w - 8, 4, {c[7], c[8], c[9]})
        p.lab(x + w / 2, yy + 28.5, A.cut(words, 8, w - 8), 8, on and GOLD or there and {240, 240, 245} or p.soft, 'c')
        p.hit(x, yy, w, 37, name, click, tip)
    end
    local l = B[X.tab_at]
    if X.tab_at == 'places' then
        local regions = {}
        for i, ar in ipairs(B.areas) do regions[i] = {i, ar[1]} end
        if not X.region then                              -- the region of the one that's on, or of where you are
            local f = o.back:match('^pl:(.+)') or B.zones[windower.ffxi.get_info().zone]
            for i, ar in ipairs(B.areas) do for k = 2, #ar do if ar[k][8] == f then X.region = i end end end
            X.region = X.region or 1
        end
        A.drop(p, A.L1 + 486, top + 5, 122, 'own_region', regions, X.region, function(v) X.region = v; A.changed() end, 'Which part of the world', 1)
        l = {HERE}
        for k = 2, #(B.areas[X.region] or {}) do l[#l + 1] = B.areas[X.region][k] end
    end
    for i, q in ipairs(l) do
        if i > 36 then break end
        local there = (q[7] or 0) == 0 or files(q) ~= nil
        tile(i, 'own_back_' .. q[1], o.back == q[1], there, there and card_colors(q) or {40, 40, 46, 48, 48, 55, 40, 40, 46}, q[2], function() local out = o.back == q[1] or q[1] == 'none'; I.snd(out); o.back = out and 'none' or q[1]; A.changed() end,
            there and q[3] or q[2] .. (q[1]:sub(1, 3) == 'sp:' and ': its pictures aren\'t in Libra\'s fx folder' or ': needs AzureBook\'s pictures'))
    end
end
X.opts = set
function X.item_icon(id) return CARD and CARD.icon and CARD.icon(id) end
return X

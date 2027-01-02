-- MiniMap: Copyright (c) 2026, Draylo. All rights reserved.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
--[[
    MiniMap - a map of the zone you're in, with everyone on it.   by Draylo

    Made in the spirit of Windower's FFXIDB minimap, with new code. The maps come from your own game: the
    sharpest version in your XIPivot map packs (Remapster, for one), else the game's. No map pictures are in
    this addon. It only shows things; the one exception is the right-click menu, where Track and Wide scan ask the
    game for exactly what its own Wide Scan menu does, when you click them.

    Mouse, over the map:
      drag            move it                     scroll          zoom
      Ctrl + scroll   resize it                   Shift + scroll  monsters, avatars and things bigger or smaller
      right-drag      look around ([o] comes back to you)
      double-click    the small map: open the big map. The big map: the shortest walk to that spot (double-click the flag to drop it)
      point at a dot  who it is, how far, HP, ID
      right-click     a monster or NPC: track it with wide scan; anywhere: wide scan, stop tracking, change shape

    Windower's FFXIDB plugin is unloaded when this loads, so there's only one map. (//load ffxidb brings it back)

    //mmp                  show or hide the map
    //mmp big              the big map (Esc closes it after you've clicked on it)
    //mmp paths            Abyssea - Attohwa's map with the ground you can walk on lit, the rest darkened (on/off)
    //mmp route clear      drop the route (double-click a spot on the big map for one, or right-click someone: Route To)
    //mmp pin <name>     a pin where you stand (or right-click the map: Add A Pin Here)
    //mmp bar            the compass bar, on or off
    //mmp moves          gates, lifts and ships as they are right now, on or off (//mmp gates: what it can read)
    //mmp crisp          the map cut for your real screen size, on or off
    //mmp mountbtn       the mount button beside the small map, on or off (right-click it to pick a mount)
    //mmp printed        crystals and books as Remapster's 2027 maps have them printed, or MiniMap's moving ones
    //mmp placesize 100  how big home points, books and places are (50 to 200)
    //mmp maps             the next version of this map (Remapster, Map Pack, the game's own)
    //mmp sortie <view>  Sortie's map: both (both floors at once), floor (the whole floor you're on) or game (its little pieces);
                         colours: every sector in its own colour, on or off
    //mmp rooms          Sortie: what's in each room, on or off
    //mmp painted on|off   painted maps (a separate download) or the original ones, in every zone; //mmp painted here on|off: only in this zone,
                           remembered. Also in the right-click menu: Map Style
    //mmp mobs|npcs|players|party|pets|places|names|line|scan    turn one of these on or off
    //mmp range <yalms>    a circle around you (//mmp range off)
    //mmp dots <n>         dot size, 50 to 250 (100 = normal)
    //mmp models <n>       how big monsters, avatars, chests and so on are, 50 to 300 (100 = normal); on the big map it sets the big map's
    //mmp settings       the settings window (or right-click the map > Settings): shapes, layouts, what shows and more
    //mmp shape <name>|next     18 of them: square, rounded, soft, circle, octagon, bevel... (the big map stays square)
    //mmp icon <who> <icon>    change an icon (or right-click the map, Change icons). Who: mob, aggro, nm, npc, pet, avatar,
                           player, party. Icons: pointer, face, skull, crown, star, paw, person, dot, square, diamond, and mine:
                           your own picture, data/icons/<who>.png. mob, aggro and nm also have itself: the monster's own picture, with an
                           arrow for the way it faces (NMs move; their picture is bigger)
    //mmp wear             you and your party drawn in your lockstyles (standing on a small arrow), not as arrows, on or off
    //mmp tidy             crowds: one model with a count for a bunch of the same, small arrows for the rest of a crowd, on or off
    //mmp moving           ordinary monsters move (the nearest 20, or 30 on the big map), on or off. NMs always move
    //mmp pulse            monsters attacking you or your party pulse red, on or off
    //mmp banner           the zone's name over a strip of its scenery (from Bryenne's Tourist addon, if you have it), on or off
    //mmp gather           gathering points show the tool they take (pickaxe, sickle, hatchet), on or off
    //mmp special          NPCs worth finding (Oboro, the Gobbie Mystery Box goblins, moogles...) show as themselves, on or off. Who: npcs.lua
    //mmp doors            doors, levers and elevators, on or off
    //mmp shops            shops (with what they sell), guilds, chocobo stables and delivery boxes, on or off
    //mmp trusts           your own trusts show as themselves, on or off. Other people's (even your party's) stay small arrows
    //mmp figure           the character or monster in the zone banner, on or off
    //mmp find <name>      shows where every monster (or NPC) of that name is, was last seen, or usually is; part of a name will do.
                           //mmp find alone stops. Also in the right-click menu: Find a Monster
    //mmp mine             your characters in your other windows show on the map (in their colour), party or not, on or off
    //mmp nmspots          every NM where it usually is (silver crown), and the ??? spots, until the real one is in sight, on or off. (Not on
                           Map Pack's maps, which have them written on.)
    //mmp sneakbtn        Sneak and Invisible beside the small map, on or off (a click: on you, with the best you have; right-click: for whom)
    //mmp links            where a map goes on into the zone's next one, on the big map: a click shows that map. On or off
                           Point at one for its name and how far around it can spawn
    //mmp seen             NMs stay on the map where they were last seen, under a silver crown (lying down where they died), on or off
    //mmp quests           the game's !! over NPCs with a quest for you (green: you can start it, blue: you're on it), on or off.
                           //mmp quests start: only ones you can start.  //mmp quests size <50 to 300>
    //mmp missions         red !! over NPCs with a part in the mission you're on, on or off
    //mmp nms              the NMs you've seen in this zone, and when
    //mmp loot             what each monster in that list may drop, with pictures (point at one for all of it), on or off
    //mmp legend           the list under the big map, of every monster on it, on or off
    Avatars show as themselves: your own data/icons/Ifrit.png (and so on) if there is one, else the one in img/avatars
    (from Nalfey's SMN-HUD), else a gem in the avatar's colour.
    //mmp theme <name>|next|prev
    //mmp demo             made-up characters, for testing and screenshots
    //mmp sync             copy this window's position, size and options to your other characters
    //mmp center | reset   back on you | back to where the map started on screen
    //mmp clear            throw away the cut-up map pieces (after changing a map pack)
    //mmp check            what it found: map files, map number, versions (useful if something looks off)
]]
_addon.name = 'MiniMap'
_addon.author = 'Draylo'
_addon.version = '5.49.0'
_addon.commands = {'minimap', 'mmp'}
-- Windower grows its room for text in steps, for every addon together, and the screen flashes for a frame when it does.
-- So hidden spare texts are made when the addon loads (when a reload flashes anyway), as many as this character's
-- busiest moment needed last time, and every text made later lets one spare go first: windows opening later fit in
-- the room already there instead of growing it. (The number is kept per character in data/textpeak_<name>.txt.)
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off minimap: Windower draws them)
do
    local T_ = require('texts')
    local real_new, real_destroy = T_.new, T_.destroy
    local live, peak, saved, spare, me_ = 0, 0, 0, {}, nil
    local DIR = windower.addon_path .. 'data/'
    local function path() return me_ and (DIR .. 'textpeak_' .. me_ .. '.txt') end
    local function fill()
        local p = windower.ffxi.get_player()
        if not p or me_ == p.name then return end
        me_ = p.name
        local h = io.open(path(), 'r')
        local n = h and tonumber(h:read('*l')) or 250
        if h then h:close() end
        saved = n
        n = math.min(400, math.max(0, n - live))
        for i = #spare + 1, n do
            local o = real_new('', {pos = {x = -6000, y = -6000}, text = {size = 1, alpha = 0}, bg = {visible = false, alpha = 0}, flags = {draggable = false}})
            o:hide(); spare[i] = o
        end
    end
    local function keep()
        if not me_ or peak <= saved then return end
        if not windower.dir_exists(DIR) then windower.create_dir(DIR) end
        local h = io.open(path(), 'w')
        if h then h:write(tostring(peak)); h:close(); saved = peak end
    end
    T_.new = function(...)
        local o = table.remove(spare)
        if o then real_destroy(o) end
        live = live + 1
        if live > peak then peak = live end
        return real_new(...)
    end
    T_.destroy = function(t) live = live - 1; return real_destroy(t) end
    fill()
    local last = os.clock()
    windower.register_event('login', function() coroutine.schedule(fill, 1) end)
    windower.register_event('logout', function() keep(); me_, peak = nil, live end)
    windower.register_event('unload', keep)
    windower.register_event('prerender', function()
        local now = os.clock()
        if now - last > 30 then last = now; keep() end
    end)
end


require('updatecheck')                          -- says when a newer version is out (//mmp updates off: don't)
local DAT = require('mapdat')
local THEMES = require('themes')
local TABLE = require('maptable')
for z, floors in pairs(require('limbus')) do TABLE[z] = floors end   -- Temenos and Apollyon: LimbusScout's maps
for z, floors in pairs(require('navmaps')) do TABLE[z] = TABLE[z] or floors end   -- the other zones the game has no map for
local POI = require('poi')
local MONSTERS = require('monsters')
local SHAPES = require('shapes')
local PICS = require('mobpics'); PICS.saved = DAT.saved
local DROPS = require('drops')
local SPECIAL = require('npcs')
local NPC_SPOTS = require('npcspots')
local MARKS = require('marks')
local ZONEPIC = require('zonepic')
local zones = require('resources').zones

local floor, min, max, abs, sqrt, pi = math.floor, math.min, math.max, math.abs, math.sqrt, math.pi
local IMG = windower.addon_path .. 'img/'
local prim, wtext = windower.prim, windower.text

---------------------------------------------------------------- settings: one file per character
local DEFAULT = {show = true, x = -1, y = -1, size = 280, big = 0, theme = 'slate', pack = 'auto', shape = 'square',
    mobs = true, npcs = true, players = true, party = true, pets = true, places = true, names = true, line = true, scan = true,
    range = 0, dots = 100,
    i_mob = 'itself', i_aggro = 'itself', i_nm = 'itself', looks = 2, models = 100, bigmodels = 100, ridesize = 100, legend = true, moving = true, tidy = true, paths = true, painted = true, paintin = '|', packin = '|', nmspots = true, chips = false, edges = true, mine = true, abystyle = 'duo', hide = '', wear = true, wear_on = true, pulse = true, loot = true, special = true, gather = true, doors = true, shops = true, trusts = true, seen = true, banner = true, figure = true, i_npc = 'square', i_pet = 'itself', i_avatar = 'itself', i_places = 'itself', i_player = 'pointer', i_party = 'pointer',
    newmaps = false, pan = true, mid = false, moves = true, crisp = true, printed = false, placesize = 100, pins = true, pinshare = true, pinsym = 'pin', pincol = 'red', bar = false, barx = -1, bary = 6, barw = 560, barspan = 180, bar_mob = true, bar_party = true, bar_pet = true, bar_player = false, bar_npc = false, range2 = 0, range3 = 0, range4 = 0, ringcol = 'grey', ringcol2 = 'gold', ringcol3 = 'red', ringcol4 = 'blue', z1 = 11, z2 = 11, z4 = 11, zb = 1, zone_zoom = true, zz = '|', zz_v = 0, kiline = true, quests = true, missions = true, questclick = true, queststart = false, questsize = 100, mog_at = 0, primers = 'both', bannerat = 'top', plate = 'always', plateat = 'bottom', zzbtn = true, menubox = 'off', shortmenu = true, edgecol = 'theme', fade = 100, wx = -1, wy = -1, wscale = 1, wsm = '', sortie = 'both', sortieplain = false}      -- zoom step of the small map (kept the same for the game's three map scales, so it stays as set when you zone)
local set, who = {}, nil
for k, v in pairs(DEFAULT) do set[k] = v end
local save_at = nil
local function chat(s) windower.add_to_chat(207, '[MiniMap] ' .. s) end
local function file() return windower.addon_path .. 'data/' .. who .. '.lua' end
local function accept(t)
    if (t.looks or 0) < 1 then t.i_mob, t.i_aggro, t.i_nm = nil, nil, nil end        -- from before 3.0: monsters now show as themselves
    if (t.looks or 0) < 2 then t.i_pet, t.looks = nil, nil; if t.i_places == 'game' then t.i_places = nil end end      -- before 4.2: so do pets and places
    for k, v in pairs(DEFAULT) do if type(t[k]) == type(v) then set[k] = t[k] end end
    if t.wear_on == nil then set.wear = true end          -- (5.8.0 saved it off for everyone; it's on by default from 5.8.1)
    -- before 2.1 there were half as many zoom steps, under other names
    for new, old in pairs({z1 = 'zoom1', z2 = 'zoom2', z4 = 'zoom4', zb = 'bzoom'}) do
        if not t[new] and tonumber(t[old]) then set[new] = t[old] * 2 - 1 end
    end
    set.z1, set.z4 = set.z2, set.z2                -- one zoom for every zone (before 5.20.8 each map scale had its own)
end
local function load_settings()
    local p = windower.ffxi.get_player()
    if not p then who = nil; return end
    who = p.name; DAT.who = who
    for k, v in pairs(DEFAULT) do set[k] = v end
    -- (or the ones from when this was called MiniMapPlus, the first time)
    local f = loadfile(file()) or loadfile(windower.addon_path .. '../MiniMapPlus/data/' .. who .. '.lua')
    if f then
        setfenv(f, {})                             -- the file is only data: nothing in it can run anything
        local ok, t = pcall(f)
        if ok and type(t) == 'table' then accept(t) end
    end
    if (set.zz_v or 0) < 1 then set.zone_zoom, set.zz_v = true, 1; save_at = os.clock() + 1.5 end   -- (5.26.6) Zoom Per Zone on for everyone, once; turn it off again and it stays off
    DAT.walk_on = set.paths ~= false
end
local function save_now()
    save_at = nil
    if not who then return end
    if not windower.dir_exists(windower.addon_path .. 'data') then windower.create_dir(windower.addon_path .. 'data') end
    local keys = {}
    for k in pairs(DEFAULT) do keys[#keys + 1] = k end
    table.sort(keys)
    local f = io.open(file(), 'w')
    if not f then return end
    f:write('return {\n')
    for _, k in ipairs(keys) do
        local v = set[k]
        f:write(('    %s = %s,\n'):format(k, type(v) == 'string' and ('%q'):format(v) or tostring(v)))
    end
    f:write('}\n'); f:close()
end
local function save() save_at = os.clock() + 1.5 end

---------------------------------------------------------------- things on screen (only told what changed)
-- When the map is made again (opened big, or back), the old one stays up until every picture of the new one has loaded: till then
-- the new ones are all but invisible and the new words wait. (A picture that's still loading shows as a plain white block.)
local VEIL = {held = {}}
local serial = 0
local function new_pic(tex)
    serial = serial + 1
    local n = ('mmp_%d_%d'):format(serial, floor(os.clock() * 1000))
    prim.create(n)
    prim.set_fit_to_texture(n, false)
    prim.set_visibility(n, false)
    prim.set_repeat(n, 1, 1)
    if tex then prim.set_texture(n, tex) end
    return {n = n, tex = tex, on = false}
end
-- What each picture and word belongs to, set while drawing: 'map' (a place on it), 'me', or somebody (a table). Everything is worked out
-- about 15 times a second; in the frames between, V.slide only moves these along, which costs next to nothing.
VEIL.T = {n = 0, live = {}}
function VEIL.tagged(o, x, y)
    local t = VEIL.T.at
    if t == 'near' then t = VEIL.T.sx and abs(x + (o.w or 0) / 2 - VEIL.T.sx) < 12 and abs(y + (o.h or 0) / 2 - VEIL.T.sy) < 12 and 'map' or nil end      -- (other files' things: on the spot they last asked for, or a button)
    o.tag = t
    if t then o.fx, o.fy = x, y; VEIL.T.n = VEIL.T.n + 1; VEIL.T.live[VEIL.T.n] = o end
end
local function put(o, x, y, w, h)
    if VEIL.T.at then VEIL.tagged(o, x, y) else o.tag = nil end
    x, y, w, h = floor(x + 0.5), floor(y + 0.5), floor(w + 0.5), floor(h + 0.5)
    if o.x ~= x or o.y ~= y then o.x, o.y = x, y; prim.set_position(o.n, x, y) end
    if o.w ~= w or o.h ~= h then o.w, o.h = w, h; prim.set_size(o.n, w, h) end
    if not o.on then o.on = true; prim.set_visibility(o.n, true) end
end
local function tint(o, a, r, g, b)
    if o.a ~= a or o.r ~= r or o.g ~= g or o.b ~= b then o.a, o.r, o.g, o.b = a, r, g, b; prim.set_color(o.n, VEIL.on and min(a, 1) or a, r, g, b); if VEIL.on then VEIL.held[o] = true end end
end
local function skin(o, tex) if o.tex ~= tex then o.tex = tex; prim.set_texture(o.n, tex) end end
local function off(o) if o and o.on then o.on = false; (o.text and wtext or prim).set_visibility(o.n, false) end end

local function new_text(bold, font)
    serial = serial + 1
    local n = ('mmpt_%d_%d'):format(serial, floor(os.clock() * 1000))
    wtext.create(n)
    wtext.set_font(n, font or 'Arial')
    wtext.set_bold(n, bold or false)
    wtext.set_stroke_width(n, 1.5)
    wtext.set_stroke_color(n, 220, 0, 0, 0)
    wtext.set_bg_visibility(n, false)
    wtext.set_visibility(n, false)
    return {n = n, text = true, on = false, font = font}
end
local function write(o, s, x, y, size, r, g, b)
    if VEIL.T.at then VEIL.tagged(o, x, y) else o.tag = nil end
    x, y = floor(x + 0.5), floor(y + 0.5)
    if o.size ~= size then o.size = size; wtext.set_font_size(o.n, size) end
    if o.s ~= s then o.s = s; wtext.set_text(o.n, s) end
    if o.r ~= r or o.g ~= g or o.b ~= b then o.r, o.g, o.b = r, g, b; wtext.set_color(o.n, 255, r, g, b) end
    if o.x ~= x or o.y ~= y then o.x, o.y = x, y; wtext.set_location(o.n, x, y) end
    if not o.on then o.on = true; if VEIL.on then VEIL.held[o] = true else wtext.set_visibility(o.n, true) end end
end

---------------------------------------------------------------- a log of the slow or risky steps
-- data/log_<name>.txt: each step is written down before it starts and again when it's done, so if the game ever
-- stalls the last line says where. If the last run stopped inside 'floors', that step is left out this time.
local LOG = {n = {}, off = {}}
local function log_file(tail) return windower.addon_path .. 'data/log_' .. who .. tail .. '.txt' end
local function log(line)
    local f = who and io.open(log_file(''), 'a')
    if f then f:write(('%.3f %s\n'):format(os.clock(), line)); f:close() end
end
local function open_log()
    if LOG.who == who then return end
    LOG.who, LOG.n, LOG.off = who, {}, {}
    if not windower.dir_exists(windower.addon_path .. 'data') then windower.create_dir(windower.addon_path .. 'data') end
    local f = io.open(log_file(''), 'r')
    local old = f and f:read('*a') or ''
    if f then f:close() end
    local last = old:match('([^\n]+)\n*$') or ''
    if last:find(' start ', 1, true) then
        local what = last:match(' start (%S+)')
        if what == 'floors' then LOG.off.floors = true end
        chat('Last time it stopped at: ' .. tostring(what) .. (LOG.off[what] and '. Leaving that out this time.' or '.'))
        f = io.open(log_file('_stall'), 'w'); if f then f:write(old); f:close() end
    end
    f = io.open(log_file(''), 'w')
    if f then f:write('MiniMap ' .. _addon.version .. '  ' .. os.date() .. '\n'); f:close() end
end
local LIMIT = {floors = 60, cut = 80, save = 80, draw = 4, look_around = 4}
local function step(name, fn, ...)
    local n = (LOG.n[name] or 0) + 1
    LOG.n[name] = n
    if n > (LIMIT[name] or 40) then return fn(...) end
    log('start ' .. name)
    local t = os.clock()
    local ok, a, b, c = pcall(fn, ...)
    log(('done %s %.0f ms%s'):format(name, (os.clock() - t) * 1000, ok and '' or '  ' .. tostring(a)))
    if ok then return a, b, c end
end
DAT.step = step

-- Centred words: how wide a text is on screen is only known once Windower has drawn it, so a new one starts at a good
-- guess and is put right two frames later. Widths are remembered, so each is only measured once.
local widths, n_widths, unsure = {}, 0, {}
local function wide(o, s, size)                    -- the width, and whether it's the real one
    local k = (o.font or '') .. size .. '|' .. s
    if widths[k] then return widths[k], true end
    unsure[o] = {k = k, s = s, size = size, f = 0}
    return #s * size * 0.68, false
end
local function centred(o, s, cx, y, size, r, g, b)
    local w, sure = wide(o, s, size)
    write(o, s, cx - w / 2, y, size, r, g, b)
    if not sure then unsure[o].w = w end
end
local function measure()                           -- every frame; true if a button's width turned out different
    local again = false
    for o, u in pairs(unsure) do
        if not o.on or o.s ~= u.s or o.size ~= u.size then unsure[o] = nil
        else
            u.f = u.f + 1
            local w = u.f >= 2 and wtext.get_extents(o.n)
            local twice = w == u.seen              -- the same two frames running: not left over from what it said (or its size) before
            u.seen = w
            if type(w) == 'number' and w > 0 and twice then
                if n_widths > 600 then widths, n_widths = {}, 0 end
                widths[u.k] = w; n_widths = n_widths + 1
                if u.w then write(o, o.s, o.x + (u.w - w) / 2, o.y, o.size, o.r, o.g, o.b) else again = true end
                unsure[o] = nil
            elseif u.f > 30 then unsure[o] = nil end
        end
    end
    return again
end

local ui = nil
local POOL = {ship = 140, cards = 24, loot = 180, range = 260, area = 64, glow = 40, poi = 220, rshade = 240, route = 240, trail = 18, scan = 40, dots = 160, mons = 150, films = 480, rider = 24, crown = 40, ring = 60, edge = 64, goal = 12, ppl = 40, me = 1, mark = 2, pick = 80}     -- drawn in this order
local ORDER = {'cards', 'loot', 'ship', 'range', 'area', 'poi', 'glow', 'rshade', 'route', 'trail', 'scan', 'dots', 'mons', 'films', 'rider', 'crown', 'ring', 'edge', 'goal', 'ppl', 'me', 'mark', 'pick'}
local FILMS, MONS, BLOCKS = {}, {}, {}                         -- moving pictures, and which monster has which still one
local function away(list) for _, l in pairs(list or {}) do for _, o in pairs(l) do if o.text then wtext.delete(o.n) else prim.delete(o.n) end end end end
local function lift()                              -- the new map is ready: show it, and take the old one away
    if not VEIL.on then return end
    VEIL.on = nil
    for o in pairs(VEIL.held) do
        if o.text then if o.on then pcall(wtext.set_visibility, o.n, true) end else pcall(prim.set_color, o.n, o.a, o.r, o.g, o.b) end
    end
    VEIL.held = {}
    away(VEIL.old); VEIL.old = nil
end
local function destroy(keep)                       -- keep: leave it on screen until the next one is ready
    if not keep then away(VEIL.old); VEIL.old, VEIL.on, VEIL.held = nil, nil, {} end
    if not ui then return end
    if keep and not VEIL.on then VEIL.old, VEIL.on = ui, os.clock(); VEIL.held = {}
    else away(ui); if VEIL.on then VEIL.on, VEIL.held = os.clock(), {} end end
    ui = nil; unsure = {}; FILMS, MONS = {}, {}; VEIL.T.n = 0
end
local function build()
    destroy(true)
    ui = {frame = {}, tiles = {}, texts = {}, names = {}, legend = {}}
    ui.frame[1] = new_pic()
    ui.frame[2] = new_pic()                        -- behind the map
    if DAT.pan then DAT.pan.make(new_pic, ui) end      -- the map that moves along smoothly (pan.lua)
    for i = 0, 161 do ui.tiles[i] = new_pic() end  -- (twice what a view needs: the next view's pictures load in the spare ones first)
    ui.rim = {new_pic()}                           -- the border of a round (or other) map, under the dots
    for _, k in ipairs(ORDER) do ui[k] = {}; for i = 1, POOL[k] do ui[k][i] = new_pic() end end
    BLOCKS = {}                                    -- the moving pictures' places: ten to a block, under you, your party and the marks
    for i = 0, POOL.films / 10 - 1 do BLOCKS[i + 1] = i * 10 end
    for i = 3, 6 do ui.frame[i] = new_pic() end    -- the border, over the map's edges
    -- your arrow, the monsters' and the dots, every way round: kept loaded (tiny, all but invisible), so none flashes when it's needed
    ui.warm, VEIL.seen = {}, {}
    for _, k in ipairs({'me_', 'me_h', 'arr_', 'dot_'}) do for i = 0, 35 do local p = IMG .. k .. ('%02d.png'):format(i); ui.warm[#ui.warm + 1] = new_pic(p); VEIL.seen[p] = -9 end end
    setmetatable(ui, {__index = {slots = {}}})     -- who has which picture (not a list of pictures itself, so out of the loops over those)
    ui.banner, ui.tag = {new_pic(IMG .. 'ban_fill.png'), new_pic(), new_pic(IMG .. 'ban_rim.png')}, {new_pic(IMG .. 'tag_fill.png'), new_pic(IMG .. 'tag_rim.png')}
    ui.zz = {new_pic(IMG .. 'dot.png'), new_pic(IMG .. 'ring.png'), new_pic(IMG .. 'zz_pin.png')}     -- the zoom-per-zone button beside the plate
    ui.setb = {new_pic(IMG .. 'tag_fill.png'), new_pic(IMG .. 'tag_rim.png')}      -- the Settings box under the small map
    ui.fitbox, ui.fitbtn, ui.fittext = {new_pic(), new_pic(), new_pic()}, {}, {}     -- Fit This Map's box, out beside the big map (flat lists, as away() wants)
    for i = 1, 6 do ui.fitbtn[i] = new_pic() end
    for i = 1, 11 do ui.fittext[i] = new_text(i == 1 or i >= 9, i == 1 and 'Palatino Linotype' or nil) end
    ui.sheet, ui.sicons, ui.swords = {}, {}, {}    -- the loot sheet, over everything else
    for i = 1, 3 do ui.sheet[i] = new_pic() end
    for i = 1, 40 do ui.sicons[i] = new_pic() end
    for _, k in ipairs({'title', 'foot', 'tip', 'help', 'b1', 'b2', 'b3', 'b4', 'b5', 'b6', 'b7', 'b8', 'b9', 'setb'}) do ui.texts[k] = new_text(true, k == 'title' and 'Palatino Linotype' or nil) end
    pcall(function()                                                     -- (5.31.2) tips get a dark backing, so nothing shows through them
        local n = ui.texts.tip.n
        wtext.set_bg_color(n, 200, 18, 16, 14); wtext.set_bg_border_size(n, 4); wtext.set_bg_visibility(n, true)
    end)
    ui.abyp = {new_pic(IMG .. 'aby_fill.png'), new_pic(IMG .. 'aby_rim.png'), new_pic(IMG .. 'aby_glow.png'), new_pic(),    -- plate: fill, rim, glow, the zone's boss
        new_pic(IMG .. 'aby_glow.png'), new_pic(), new_pic(IMG .. 'aby_stone.png')}                                  -- duo: the right glow and figure; stone
    ui.texts.aby, ui.texts.abygain = new_text(true, 'Impact'), new_text(true, 'Impact')      -- Abyssea: time left, and what a chest just added
    ui.kip = {}                                    -- (5.30) under the map: Rabao's moogle with his megaphone, Mhaura's two primers, 8 frames each
    for _, k in ipairs({'mog', 'book1', 'book2'}) do for i = 0, 7 do ui.kip[#ui.kip + 1] = new_pic(IMG .. 'ki_' .. k .. '_' .. i .. '.png') end end
    for _, k in ipairs({{'mogr', 24}, {'bopen1', 14}, {'bopen2', 14}, {'bflut1', 12}, {'bflut2', 12}, {'mogs', 16}}) do      -- (5.32) 101-116: asleep while the Moglophone cools down      -- (5.31) 25-48 the moogle sounding his horn, 49-76 the books opening, 77-100 their pages turning
        for i = 0, k[2] - 1 do ui.kip[#ui.kip + 1] = new_pic(IMG .. 'ki_' .. k[1] .. '_' .. i .. '.png') end
    end
    ui.texts.ki1, ui.texts.ki2 = new_text(true), new_text(true)
    ui.kin = {}; for i = 1, 12 do ui.kin[i] = new_text(true) end
    ui.kitip = {}; for i = 1, 12 do ui.kitip[i] = new_text(true, 'Consolas') end   -- (5.31.3) the key item tooltip: a line each, so each can have its colour             -- (5.31) under each primer: which of your characters here have it
end

---------------------------------------------------------------- the map for where you are
-- zoom steps: {map units per piece, pieces across}; the whole map is 512 units
local ZOOM = {}
for _, U in ipairs({64, 32, 16, 8}) do for n = 8, 5, -1 do ZOOM[#ZOOM + 1] = {U, n} end end
ZOOM[#ZOOM + 1] = {8, 4}
local V = {zone = nil, rec = nil, src = {}, si = 1, cx = 256, cy = 256, manual = false, tx = 0, ty = 0, n = 8, U = 64}
V.SORTIE = require('sortie')                         -- Sortie's whole map at once
V.loaded = {}                                      -- pictures already shown once: when (the game takes a moment to load one; shown before that, it's a white box)
function V.ready(p, now) return V.loaded[p] ~= nil and now - V.loaded[p] > 0.3 end
local big, demo, hover, in_focus = false, false, false, true
local geo, dirty = nil, true
local DEMO_ZONE = 101

local function zone_id()
    if demo then return DEMO_ZONE end
    local i = windower.ffxi.get_info()
    return i and i.logged_in and i.zone or nil
end
local function to_px(r, x, y) return r[3] / 5 * x - r[4], -r[3] / 5 * y - r[5] end

-- which of the zone's maps a spot is on: Windower asks the game, the way the game's own map does
local function rec_at(zone, x, y, z)
    local rs = TABLE[zone]
    if not rs then return nil end
    if #rs == 1 then return rs[1] end
    if rs[1].where then return V.floor_at(rs, x, y, z) end
    if demo or LOG.off.floors or not windower.ffxi.get_map_data then return nil end
    local id, px, py = step('floors', windower.ffxi.get_map_data, x, y, z)
    if not id then return nil end
    local best = nil
    for _, r in ipairs(rs) do if r[1] == id then best = r end end
    if px and py then                              -- and make sure the spot lands where the game says it does
        local function off_by(r) local a, b = to_px(r, x, y); return max(abs(a - px), abs(b - py)) end
        if not best or off_by(best) > 4 then
            for _, r in ipairs(rs) do if off_by(r) <= 2 then best = r; break end end
        end
    end
    return best
end

-- MiniMap's own floors (limbus.lua): which one's ground this spot is on - the one shown first, if it's on more than one
function V.floor_at(rs, x, y, z)
    if not x or not y then return nil end
    local HC = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'
    local function on(r)                           -- how well this floor fits the spot (nil: not at all)
        local w = r.where
        if r.zr and z and z ~= 0 and (z < r.zr[1] or z > r.zr[2]) then return nil end   -- (one floor above another: the height says which)
        local b = r.base or r                       -- (a fitted floor: the spot as the picture had it before fitting)
        local px, py = to_px(r, x, y)
        local ox, oy = (px + b[4]) * 5 / b[3], -(py + b[5]) * 5 / b[3]
        local i, j = floor((ox - w[1]) / w[3]), floor((oy - w[2]) / w[3])
        local row = w[4][j + 1]
        if not (i >= 0 and row ~= nil and row:sub(i + 1, i + 1) == '1') then return nil end
        if not r.hs then return 1.5 end
        local c = (r.hs[2][j + 1] or ''):sub(i + 1, i + 1)
        local n = c ~= '' and c ~= '-' and HC:find(c, 1, true)
        if not n then return 1 end                 -- ('-': this floor only comes near that spot)
        if not z or z == 0 then return 1.5 end
        local dz = math.abs(z - (r.hs[1] + (n - 1) * 3))   -- the ground's height there
        if dz > 8 then return nil end
        return 3 - dz / 8
    end
    local best, score = nil, 0
    for _, r in ipairs(rs) do
        local s = on(r)
        if s and r == V.rec then s = s + 0.3 end    -- (the one you're on keeps it in a tie, so it doesn't flicker)
        if s and s > score then best, score = r, s end
    end
    if best then return best end
    for _, r in ipairs(rs) do if V.limbus_named and r.key == V.limbus_named then return r end end   -- off every floor: the one the game names
    return nil
end

-- Painted or original map: one choice for every zone (set.painted), and the zones picked by themselves ("|zone=1|" painted, 0 original)
function V.paint_on(z)
    local p = (set.paintin or ''):match('|' .. (z or V.zone or 0) .. '=([01])|')
    if p then return p == '1' end
    return set.painted and true or false
end
function V.paint_in(z, on)
    local l = (set.paintin or '|'):gsub('|' .. z .. '=[01]|', '|')
    if l:sub(1, 1) ~= '|' then l = '|' .. l end
    set.paintin = l .. z .. '=' .. (on and 1 or 0) .. '|'
end
-- (5.42) which version of the maps, for one zone alone ("|174=Map Pack|"); nil: the same as everywhere
function V.pack_title(n) return n:lower() == DAT.NEW and 'Remapster 2027' or n end
function V.pack_of(z) return (set.packin or ''):match('|' .. (z or V.zone or 0) .. '=([^|]+)|') end
function V.pack_forget(z)
    local l = (set.packin or '|'):gsub('|' .. z .. '=[^|]*|', '|')
    set.packin = l:sub(1, 1) == '|' and l or '|' .. l
end
local function set_rec(r)
    if V.rec == r then return end
    DAT.drop(); DAT.close(V.src)
    V.rec, V.src, V.si = r, r and step('open_maps', DAT.sources, r[2]) or {}, 1
    if V.src[1] and V.src[1].painted and not V.paint_on() and #V.src > 1 then V.si = 2 end      -- (a painted map is always the first)
    if DAT.has_new == nil then DAT.packs() end
    if DAT.has_new and not set.newmaps then        -- Remapster's new maps were put in: they take the old ones' place, once. Pick the old ones again any time
        set.newmaps = true
        if set.pack == 'Remapster' then set.pack = DAT.NEW end
        save()
    end
    if not (V.src[1] and V.src[1].painted and V.paint_on()) then
        local found
        for i, s in ipairs(V.src) do if s.name == set.pack then V.si, found = i, true end end
        if not found and set.pack == DAT.NEW then for i, s in ipairs(V.src) do if s.name == 'Remapster' then V.si = i end end end      -- (one they haven't redrawn)
    end
    local own = V.pack_of()                        -- (5.42) a version picked for this zone alone
    for i, s in ipairs(own and V.src or {}) do if s.name == own then V.si = i end end
    V.S = V.src[V.si]
    V.placed, V.later, V.shown_src = nil, nil, nil
    dirty = true
end

local places = {}                                  -- {kind, x, y, height, label, rec}
local function load_places(zone)
    places = {}
    local rs = TABLE[zone] or {}
    for _, p in ipairs(POI[zone] or {}) do
        places[#places + 1] = {kind = p[1], x = p[2], y = p[3], z = p[4], label = p[5], rec = #rs == 1 and rs[1] or nil, ask = #rs > 1 and 0 or nil}
    end
    for _, p in ipairs(NPC_SPOTS[zone] or {}) do   -- NPCs worth finding: where they stand, for while the game hasn't loaded them
        local s = SPECIAL(p[1])
        if s then places[#places + 1] = {kind = 'npc', look = s[1], x = p[2], y = p[3], z = p[4], name = p[1], label = p[1] .. (s[2] and '  (' .. s[2] .. ')' or ''), rec = #rs == 1 and rs[1] or nil, ask = #rs > 1 and 0 or nil} end
    end
    local many = {}                                -- an NPC the zone has only one of: once the game shows it, the real one is where it is
    for _, p in ipairs(places) do if p.name then many[p.name] = (many[p.name] or 0) + 1 end end
    for _, p in ipairs(places) do if p.name and many[p.name] == 1 then p.only = true end end
end
-- Doors, levers, teleporters, shops, stables, delivery boxes, clamming points and ??? that take an item (marks.lua)
V.marks, V.mark_names = {}, {}
function V.load_marks(zone)
    V.marks, V.mark_names = {}, {}
    local rs = TABLE[zone] or {}
    for _, m in ipairs(MARKS[zone] or {}) do
        local p = {kind = m[1], x = m[2], y = m[3], z = m[4], label = m[5], item = m[6], rec = #rs == 1 and rs[1] or nil, ask = #rs > 1 and 0 or nil}
        if p.kind == 'qm' then                     -- "pops X|the items it takes"
            local pops, items = p.label:match('^(.-)|(.*)$')
            p.name, p.label = '???', '???' .. (pops ~= '' and '  (' .. pops .. ')' or '') .. '\nTrade: ' .. items
        else p.name = p.label:match('^(.-)  %(') or p.label end
        if p.kind == 'choc' then                   -- several people at one stable: one picture
            for _, o in ipairs(V.marks) do if o.kind == 'choc' and abs(o.x - p.x) < 14 and abs(o.y - p.y) < 14 then p.twin = true end end
        end
        V.marks[#V.marks + 1] = p
        V.mark_names[p.name] = V.mark_names[p.name] or {}
        table.insert(V.mark_names[p.name], p)
    end
    for _, r in ipairs(rs) do                      -- MiniMap's own floors: where each one's teleport is (Temenos)
        for _, t in ipairs(r.tp or {}) do
            local p = {kind = 'port', x = t[1], y = t[2], z = 0, label = 'Entrance', name = 'Entrance', rec = r}      -- (where you come in)
            V.marks[#V.marks + 1] = p
            V.mark_names[p.name] = V.mark_names[p.name] or {}
            table.insert(V.mark_names[p.name], p)
        end
        for _, t in ipairs(r.dead or {}) do         -- (navmaps.lua) where a way stops and leads nowhere
            V.marks[#V.marks + 1] = {kind = 'dead', x = t[1], y = t[2], z = 0, label = 'Dead End', name = 'Dead End', rec = r}
        end
    end
end
V.MARK = {lock = {'doors', 15}, dead = {'places', 15}, tp = {'places', 17}, door = {'doors', 12}, lever = {'doors', 15}, lift = {'doors', 14}, port = {'places', 17}, clam = {'places', 18}, qm = {'places', 21}, shop = {'shops', 19}, guild = {'shops', 21}, mail = {'shops', 18}, choc = {'shops', 22}}       -- what turns it off, size
-- Remapster's maps of these zones have every portal printed on them already
function V.portals_printed() return (V.zone == 288 or V.zone == 289 or V.zone == 291) and V.S and V.S.name:lower():find('remapster') and true or false end
-- Remapster's new maps have nearly everything printed on them, numbers and all: home points, guides, waypoints, telepoints, maws, auction houses
V.NEW_PRINTS = {hp = true, sg = true, wp = true, tp = true, maw = true, ah = true}
function V.printed_new(p)                          -- this one is, and big enough to see
    if not (V.S and V.S.name:lower() == DAT.NEW and V.NEW_PRINTS[p.kind]) or p.label and p.label:find('^Proto') then return false end
    if p.missing == nil then                       -- (not every one is printed on them: newmiss.lua)
        if V.NEW_MISS == nil then local ok, t = pcall(require, 'newmiss'); V.NEW_MISS = ok and type(t) == 'table' and t or {} end
        p.missing = (' ' .. (V.NEW_MISS[V.zone] or '') .. ' '):find((' %s:%d:%d '):format(p.kind, floor(p.x + 0.5), floor(p.y + 0.5)), 1, true) and true or false
    end
    return not p.missing and geo.ms / (V.n * V.U) >= 1
end
-- (5.48) where this one is printed on the new maps, measured (newprint.lua): ours, which moves, goes right there, and the printed one is taken out of the picture
function V.print_of(p)
    if not (V.S and V.S.name:lower() == DAT.NEW and V.NEW_PRINTS[p.kind]) then return nil end
    if p.print == nil then
        if V.NEW_AT == nil then local ok, t = pcall(require, 'newprint'); V.NEW_AT = ok and type(t) == 'table' and t.at and t or {at = {}, maps = {}} end
        local t = (' ' .. (V.NEW_AT.at[V.zone] or '')):match((((' %s:%d:%d:'):format(p.kind, floor(p.x + 0.5), floor(p.y + 0.5)):gsub('%-', '%%-'))) .. '([%d:-]+)')
        local x, y, m = (t or ''):match('^(%-?%d+):(%-?%d+):(%d+)$')
        p.print = x and {x = tonumber(x) / 10, y = tonumber(y) / 10, map = V.NEW_AT.maps[tonumber(m)]} or false
    end
    return p.print and p.print.map == V.S.rel and p.print or nil            -- (on another floor's map: not here)
end
V.PRINT_TALL = {hp = 16, sg = 11, wp = 13, tp = 16, maw = 17}      -- how tall the printed ones are, in map units
function V.plain_check()                           -- printed ones in the picture or not: goes by what's shown, and the map's pieces again when that changes
    local plain = set.places and set.i_places == 'itself' and not set.printed and true or false
    if DAT.plain ~= plain then DAT.plain = plain; if V.rec then V.again() end end
end
function V.mark_at(name, x, y)                     -- the one this is, if it's on the list
    for _, p in ipairs(places) do if p.kind == 'tp' and p.label == name and abs(p.x - x) < 8 and abs(p.y - y) < 8 then return p end end
    for _, p in ipairs(V.mark_names[name] or {}) do if abs(p.x - x) < 8 and abs(p.y - y) < 8 then return p end end
end
-- in a zone with several floors, which one an icon is on: one question at a time, so zoning stays quick
local AROUND = {{0, 0}, {4, 0}, {-4, 0}, {0, 4}, {0, -4}}      -- a doorway can sit a step outside the floor
local function ask_places()
    if LOG.off.floors then return end
    for _, list in ipairs({places, V.marks}) do for _, p in ipairs(list) do
        if p.ask then
            p.ask = p.ask + 1
            local d = AROUND[p.ask]
            if not d then p.ask = nil else
                p.rec = rec_at(V.zone, p.x + d[1], p.y + d[2], p.z)
                if p.rec then p.ask = nil end
                return
            end
        end
    end end
end

local function me_mob()
    if demo then
        local t = os.clock() * 0.35
        return {name = 'Adventurer', x = 255 + math.cos(t) * 14, y = -150 + math.sin(t) * 14, z = -20, facing = -(t + pi / 2), index = 1, id = 1, hpp = 100}
    end
    return windower.ffxi.get_mob_by_target('me')
end

local function zoom_key() return big and 'zb' or 'z' .. (V.rec and (V.rec[3] == 1 and 1 or V.rec[3] == 4 and 4 or 2) or 2) end
local function zoom_step()                         -- halves of a step too, when the map moves smoothly
    local z = max(1, min(#ZOOM, set[zoom_key()] or 5))
    return V.pan.can() and z or floor(z)
end
function V.zoom_wide(z)                            -- how many map units across, at this step (or between two)
    z = max(1, min(#ZOOM, z))
    local i = floor(z)
    local a, b = ZOOM[i], ZOOM[min(#ZOOM, i + 1)]
    return a[1] * a[2] * ((b[1] * b[2]) / (a[1] * a[2])) ^ (z - i)
end
function V.zoom_tick(now)                          -- the zoom glides to where you set it. True while it's on its way
    local to, key = V.zoom_wide(zoom_step()), zoom_key() .. (V.zone or 0) .. set.shape
    local dt = now - (V.zt or 0)
    V.zt = now
    if not V.zw or V.zkey ~= key or not in_focus or not V.pan.can() or V.znow then V.zw, V.zkey, V.znow = to, key, nil; return false end
    if V.zw == to then return false end
    V.zw = to * (V.zw / to) ^ math.exp(-min(dt, 0.1) * 16)
    if abs(V.zw / to - 1) < 0.004 then V.zw = to end
    return true
end

local function shape() return big and 'square' or SHAPES.half[set.shape] and set.shape or 'square' end
-- is a spot on the screen on the map, whatever its shape? (room: pixels to stay clear of the edge)
local function on_shape(x, y, room)
    if geo.ms <= 0 then return false end
    local h = geo.ms / 2
    return SHAPES.inside(shape(), (x - geo.mx - h) / h, (y - geo.my - h) / h, (room or 0) / h)
end

-- how fine the pieces are: goes by their size only, so the zoom steps that share a size share the pieces too
-- (5.47) counted in the screen's own pixels: with Windower's UI scaled up (a UI of 1680 across on a screen of 2560, say) the map is stretched as it's drawn,
-- and pieces cut for the smaller size came out soft, most of all on the big map
function V.ui_scale()
    local now = os.clock()
    if not V.uis or now - V.uis[2] > 5 then
        local w = windower.get_windower_settings() or {}
        local real, ui_ = tonumber(w.x_res) or tonumber(w.window_x_res) or 0, tonumber(w.ui_x_res) or 0
        V.uis = {real > 0 and ui_ > 0 and max(1, min(3, real / ui_)) or 1, now}
    end
    return V.uis[1]
end
local function detail(S, U) return DAT.detail(S, geo.ms * (set.crisp and V.ui_scale() or 1) / (6 * U)) end
local function origin(U, n, cx, cy)                -- the first column and row, to have a spot in the middle
    local all = 512 / U
    return max(0, min(all - n, floor(cx / U - n / 2 + 0.5))), max(0, min(all - n, floor(cy / U - n / 2 + 0.5)))
end
-- adds the pieces a view needs and doesn't have yet to a list
local function lacking(list, sh, tx, ty, U, n, d)
    local S = V.S
    local r, before = detail(S, U), #list
    for row = 0, n - 1 do for col = 0, n - 1 do
        local m, none
        if sh ~= 'square' then m, none = SHAPES.cell(sh, n, col, row, U * r) end
        if not none and not DAT.piece(S, r, U, tx + col, ty + row, m) then
            list[#list + 1] = {S, r, U, tx + col, ty + row, m, d = d + (col + 0.5 - n / 2) ^ 2 + (row + 0.5 - n / 2) ^ 2}
        end
    end end
    return #list - before
end
-- with the mouse on the map you may be about to scroll: have the next zoom steps ready, nearest first
local function next_zooms(list, sh)
    if not (hover and in_focus and V.S) then return end
    local z = floor(zoom_step())
    for i, k in ipairs({1, -1, 2, -2, 3, -3}) do
        local q = ZOOM[z + k]
        if q then
            local tx, ty = origin(q[1], q[2], V.cx, V.cy)
            lacking(list, sh, tx, ty, q[1], q[2], 10000 * i)
        end
    end
end

-- choose the pieces that show (and ask for the ones not cut yet)
-- The map's pieces as tiles on screen. A picture takes a moment to load after it's given to a tile, and until then the tile
-- still shows the one it had: on a round (or other) map, a piece from the middle would show for a moment where an edge
-- piece goes, past the map's outline. So a new view's pictures first load in spare tiles, all but invisible, and the map
-- only moves on once they all have: then every tile goes to its new place at once.
V.TILE_WAIT = 0.12
function V.front_of()
    if V.front_ui ~= ui then V.front_ui, V.front = ui, {} end
    return V.front
end
local function tiles_for(tx, ty, U, n, sh, want, fx, fy)   -- {p =, x =, y =, w =, h =} for each piece the view shows
    local S, list = V.S, {}
    local ts = geo.ms / n
    local r = S and detail(S, U) or 1
    local c0, r0 = floor(tx + 0.001), floor(ty + 0.001)
    local c1, r1 = math.ceil(tx + n - 0.001) - 1, math.ceil(ty + n - 0.001) - 1
    local function edge(v) return max(0, min(geo.ms, v)) end
    for py = r0, r1 do
        for px = c0, c1 do
            local m, none
            if sh ~= 'square' then m, none = SHAPES.cell(sh, n, px - tx, py - ty, U * r) end
            local p = S and not none and DAT.piece(S, r, U, px, py, m)
            if p then
                -- in mid-drag a piece half over the edge is squeezed into the half that's left, so nothing sticks out
                local x0, y0 = floor(geo.mx + edge((px - tx) * ts) + 0.5), floor(geo.my + edge((py - ty) * ts) + 0.5)
                local w, h = floor(geo.mx + edge((px + 1 - tx) * ts) + 0.5) - x0, floor(geo.my + edge((py + 1 - ty) * ts) + 0.5) - y0
                -- (one that's mostly off the edge would be squashed beyond recognition: plain map colour instead)
                if w > ts * 0.4 and h > ts * 0.4 then list[#list + 1] = {p = p, x = x0, y = y0, w = w, h = h} end
            elseif not none and S and want then
                want[#want + 1] = {S, r, U, px, py, m, d = (px + 0.5 - fx) ^ 2 + (py + 0.5 - fy) ^ 2}
            end
        end
    end
    return list, c0, r0, c1, r1, r
end
local function tile_loaded(o, front, now) return o.on and o.tex and (front[o] or o.pre and now - o.pre >= V.TILE_WAIT) end
function V.tiles_ready(list, now)                  -- starts loading what isn't loaded; true once everything in the list is
    local T, front, ok = ui.tiles, V.front_of(), true
    local have, loading, need = {}, {}, {}
    for _, t in ipairs(list) do need[t.p] = true end
    for i = 0, 161 do
        local o = T[i]
        if tile_loaded(o, front, now) then have[o.tex] = true elseif o.on and o.pre and not front[o] then loading[o.tex] = o end
    end
    for _, t in ipairs(list) do
        if not have[t.p] then
            ok = false
            if not loading[t.p] then
                for i = 0, 161 do                  -- a spare tile: not showing, and not loading something this view needs
                    local o = T[i]
                    if not front[o] and not (o.on and o.pre and need[o.tex]) then
                        skin(o, t.p); o.pre = now; tint(o, 1, 255, 255, 255); put(o, t.x, t.y, t.w, t.h)
                        loading[t.p] = o; break
                    end
                end
            end
        end
    end
    return ok
end
function V.tiles_show(list, now)                   -- every loaded tile to its place at once; any not loaded yet waits (out of sight)
    local T, front = ui.tiles, V.front_of()
    local by, nf, late = {}, {}, {}
    for i = 0, 161 do
        local o = T[i]
        if tile_loaded(o, front, now) and (not by[o.tex] or front[o]) then by[o.tex] = o end
    end
    for _, t in ipairs(list) do
        local o = by[t.p]
        if o and not nf[o] then nf[o] = true; o.pre = nil; tint(o, floor(255 * (big and 100 or set.fade) / 100), 255, 255, 255); put(o, t.x, t.y, t.w, t.h)
        else late[#late + 1] = t end
    end
    for i = 0, 161 do local o = T[i]; if front[o] and not nf[o] then off(o) end end
    V.front = nf
    if #late > 0 then V.tiles_ready(late, now); V.redo = true end
    return #late
end

local function place(how)                          -- how: 'move' = centre it again, 'fill' = same view, put in newly cut pieces
    if not (ui and geo and V.rec and geo.ms > 0) then return end
    if V.pan.place(how) then return end            -- (smoothly, a pixel at a time: pan.lua)
    local z = ZOOM[zoom_step()]
    local U, n = z[1], z[2]
    local all = 512 / U
    local tx, ty = V.tx, V.ty
    local fx, fy = V.cx / U, V.cy / U
    if how == 'free' then                          -- being dragged around: exactly where the mouse has it
        tx, ty = max(0, min(all - n, fx - n / 2)), max(0, min(all - n, fy - n / 2))
    elseif how ~= 'fill' and (V.U ~= U or V.n ~= n or abs(fx - (tx + n / 2)) > 0.75 or abs(fy - (ty + n / 2)) > 0.75 or how == 'move') then
        tx, ty = origin(U, n, V.cx, V.cy)
    end
    local sh = shape()
    if how ~= 'fill' and how ~= 'move' and V.placed and not V.later and V.tx == tx and V.ty == ty and V.U == U and V.n == n then return end
    -- The map only moves on (or zooms) once every piece of the new view is ready: until then the old one stays up, so
    -- there are no gaps. (Not while you drag it around: then the edges fill in as they come.)
    if how ~= 'free' and V.S and geo.shown == sh and V.shown_src == V.S then
        if how == 'fill' and V.later then tx, ty, U, n = V.later[1], V.later[2], V.later[3], V.later[4]; all = 512 / U; fx, fy = tx + n / 2, ty + n / 2 end
        if tx ~= V.tx or ty ~= V.ty or U ~= V.U or n ~= V.n then
            local miss = {}
            V.missing = lacking(miss, sh, tx, ty, U, n, 0)
            if V.missing > 0 then
                local same = V.later and V.later[1] == tx and V.later[2] == ty and V.later[3] == U and V.later[4] == n
                V.later = {tx, ty, U, n}
                if not same or how == 'fill' then table.sort(miss, function(a, b) return a.d < b.d end); DAT.want(miss) end
                return
            end
            if not V.tiles_ready((tiles_for(tx, ty, U, n, sh)), os.clock()) then   -- cut, but their pictures still loading: wait for them
                V.later, V.redo = {tx, ty, U, n}, true
                return
            end
        end
    end
    V.later = nil
    V.tx, V.ty, V.U, V.n, V.placed = tx, ty, U, n, true
    local S = V.S
    local want = {}
    if S then DAT.used(S) end
    local list, c0, r0, c1, r1, r = tiles_for(tx, ty, U, n, sh, want, fx, fy)
    local late = V.tiles_show(list, os.clock())
    V.missing, V.loading = #want, late             -- (pictures still loading aren't pieces to cut: no hurry to cut more)
    if #want == 0 then geo.shown, V.shown_src = sh, S end
    -- then the ones just outside the view, so they're ready by the time you get there
    if S and in_focus and sh == 'square' then
        for py = max(0, r0 - 1), min(all - 1, r1 + 1) do
            for px = max(0, c0 - 1), min(all - 1, c1 + 1) do
                if (py < r0 or py > r1 or px < c0 or px > c1) and not DAT.piece(S, r, U, px, py) then
                    want[#want + 1] = {S, r, U, px, py, d = 1000 + (px + 0.5 - fx) ^ 2 + (py + 0.5 - fy) ^ 2}
                end
            end
        end
    end
    if how ~= 'free' then next_zooms(want, sh) end
    table.sort(want, function(a, b) return a.d < b.d end)
    DAT.want(want)
end

local function screen(ux, uy)                      -- map units -> screen, and whether it's on the map shown
    local s = geo.ms / (V.n * V.U)
    local x, y = geo.mx + (ux - V.tx * V.U) * s, geo.my + (uy - V.ty * V.U) * s
    VEIL.T.sx, VEIL.T.sy = x, y
    return x, y, on_shape(x, y, shape() ~= 'square' and 6 or 0)
end

V.pan = require('pan')(V, {DAT = DAT, SHAPES = SHAPES, set = set, skin = skin, tint = tint, put = put, off = off, shape = shape, detail = detail, next_zooms = next_zooms,
    ui = function() return ui end, geo = function() return geo end, big = function() return big end, in_focus = function() return in_focus end,
    zoom = function() return ZOOM[floor(zoom_step())][1], V.zw or V.zoom_wide(zoom_step()) end, who = function() return who end, see = function() return not big and set.fade < 100 and shape() ~= 'square' end, easel = function() local e = package.loaded.easel; return type(e) == 'table' and e.on and true or false end}); DAT.pan = V.pan
---------------------------------------------------------------- the panel
local BTN = {{'x', '[x]'}, {'big', '[big]'}, {'zin', '[+]'}, {'zout', '[-]'}, {'me', '[o]'}, {'maps', '[map]'}, {'next', '[>]'}, {'prev', '[<]'}, {'set', '[settings]'}}
local TIPS = {x = 'Hide the map (//mmp shows it again)', big = 'The big map, and back (or double-click the small map)', zin = 'Zoom in (or scroll)', zout = 'Zoom out (or scroll)',
    me = 'Back on you', maps = 'Next version of this map', next = 'Next floor', prev = 'Previous floor', set = 'Shapes, layouts, icons and everything else'}
function V.zone_words(z) return zones[z] and zones[z].en or 'number ' .. z end
function V.edge_col(T)                             -- the border's colour: the theme's, or your own choice
    local b = T.border or {90, 90, 90, 160, 1}
    local own = not big and ({white = {240, 240, 240}, gold = {232, 192, 96}, black = {24, 24, 28}, silver = {176, 184, 198}, none = {0, 0, 0}})[set.edgecol]
    if set.edgecol == 'none' and not big then return {0, 0, 0, 0, 0} end
    return own and {own[1], own[2], own[3], 255, b[5] or 2} or b
end
function V.plate_off()
    for _, o in ipairs(ui.tag) do off(o) end
    for _, o in ipairs(ui.zz) do off(o) end
    for _, o in ipairs(ui.setb) do off(o) end
    off(ui.texts.setb); V.zz_btn, V.set_btn = nil, nil
    if V.side_off then V.side_off(ui) end
end
function V.below(fy, ff) return geo.under or geo.plain and fy + floor(ff * 1.7) or geo.y + geo.h + 4 end      -- where the lines under the map start
-- the small map's plate with where you are, the zoom button beside it, the Settings box, and (sneak.lua) the buttons along the edge
function V.plate_draw(foot, ff, now, over)
    local mouse = V.mouse
    local T, G, Z, tip = THEMES.list[set.theme] or THEMES.list.slate, ui.tag, ui.zz, nil
    local bd, bg = set.edgecol ~= 'none' and V.edge_col(T) or T.border or {150, 150, 150}, T.bg
    local hh, cx = geo.hh, geo.mx + geo.ms / 2
    if over or hover then V.near_t = now end
    local near = now - (V.near_t or -9) < 1.5                              -- (the mouse is on the map, or just was)
    local s = foot:match('^%u%-%d+') and ff + 4 or ff + 1
    local top = set.plateat == 'top' and (geo.band and geo.under_ and geo.top - hh * 0.65 or geo.top + 3) or geo.low - hh * 0.35
    local pw = 0
    local r = floor(hh * 0.5)
    if set.plate == 'always' or set.plate == 'hover' and near then
        local wd = wide(ui.texts.foot, foot, s)
        -- (5.48) as wide as the widest spot needs ("M-15  NW") and it stays so: it used to change as you ran, and pushed the buttons beside it along
        local K, key = V.plate_keep, set.size .. set.shape .. ff
        if not K or K.key ~= key then K = {key = key, w = 0}; V.plate_keep = K end
        if foot:match('^%u%-%d+  %u+$') then K.w = max(K.w, wd, wd * 8.6 / max(6, #foot)) end
        pw = max(geo.ms * 0.26, floor((max(wd, K.w) + ff * 3) / 12 + 0.99) * 12)
        tint(G[1], 255, bg[1], bg[2], bg[3]); put(G[1], cx - pw / 2, top, pw, hh)
        tint(G[2], 255, bd[1], bd[2], bd[3]); put(G[2], cx - pw / 2, top, pw, hh)
        centred(ui.texts.foot, foot, cx, top + hh / 2 - s * 0.86, s, 255, 240, 200)
    else off(G[1]); off(G[2]); off(ui.texts.foot) end
    local bx, by = pw > 0 and cx + pw / 2 + r + 3 or cx, top + hh / 2       -- the zoom-per-zone button, just right of the plate
    if set.zzbtn and (set.plate ~= 'hover' or pw > 0) then
        local lit = V.zz_over(mouse.x, mouse.y)
        tint(Z[1], 255, bg[1], bg[2], bg[3]); put(Z[1], bx - r, by - r, r * 2, r * 2)
        tint(Z[2], 255, bd[1], bd[2], bd[3]); put(Z[2], bx - r, by - r, r * 2, r * 2)
        local ic = set.zone_zoom and (lit and {255, 232, 150} or {255, 205, 90}) or (lit and {225, 225, 225} or {150, 150, 155})
        tint(Z[3], 255, ic[1], ic[2], ic[3]); put(Z[3], bx - r * 0.72, by - r * 0.72, r * 1.44, r * 1.44)
        V.zz_btn = {x = bx, y = by, r = r + 1}
        if lit then tip = set.zone_zoom and 'Zoom Per Zone: On\nClick: One Zoom Everywhere' or 'Zoom Per Zone: Off\nClick: Keep A Zoom For Each Zone' end
    else for _, o in ipairs(Z) do off(o) end; V.zz_btn = nil end
    -- under all that: the Settings box
    local plate_low = set.plateat ~= 'top' and (set.plate ~= 'off' or set.zzbtn) and top + hh or geo.low + (geo.plain and geo.ms * 0.03 or 0)
    local base = geo.plain and max(plate_low, geo.under_ and geo.band[2] or 0) + 3 or geo.y + geo.h + 4
    local S = ui.setb
    if set.menubox ~= 'off' then
        local fs2 = max(7, ff - 1)
        local bw, bh = floor(wide(ui.texts.setb, 'Settings', fs2) + fs2 * 2.4), floor(fs2 * 2.1)
        local q = V.set_btn
        local lit = q and mouse.x >= q.x and mouse.x < q.x + q.w and mouse.y >= q.y and mouse.y < q.y + q.h
        if lit then V.near_t = now end
        if set.menubox == 'always' or near or lit or V.win_open and V.win_open() then
            local on = lit or V.win_open and V.win_open()
            local k = on and 60 or 0
            tint(S[1], 255, min(255, bg[1] + k), min(255, bg[2] + k), min(255, bg[3] + k)); put(S[1], cx - bw / 2, base, bw, bh)
            tint(S[2], 255, bd[1], bd[2], bd[3]); put(S[2], cx - bw / 2, base, bw, bh)
            centred(ui.texts.setb, 'Settings', cx, base + bh / 2 - fs2 * 0.86, fs2, on and 255 or 225, on and 235 or 215, on and 160 or 185)
            V.set_btn = {x = floor(cx - bw / 2), y = floor(base), w = bw, h = bh}
        else off(S[1]); off(S[2]); off(ui.texts.setb); V.set_btn = nil end
        base = base + bh + 3
    else off(S[1]); off(S[2]); off(ui.texts.setb); V.set_btn = nil end
    geo.under = floor(base)
    if V.side_draw then tip = (V.side_all or V.side_draw)(ui, {cx = cx, cy = by, r = r, pw = pw, left = pw > 0 and cx - pw / 2 or set.zzbtn and cx - r or cx, wide = wide, near = near,
        bd = bd, bg = bg, zz = V.zz_btn, box = V.set_btn, plate = pw > 0 and {cx - pw / 2, top, cx + pw / 2, top + hh} or nil}) or tip end
    return tip
end
local function layout()
    dirty = false
    local remade = not ui
    if not ui then step('create', build); V.built = os.clock() end
    local T = THEMES.list[set.theme] or THEMES.list.slate
    local sw = windower.get_windower_settings()
    local W, H = sw.ui_x_res, sw.ui_y_res
    local ms = floor(max(140, min(900, set.size)) * SHAPES.grow[shape()] + 0.5)
    local lh = big and set.legend and (H >= 900 and 2 or 1) * 70 + 4 or 0                  -- room for the list under the big map
    if big then ms = max(260, min(min(W, H - lh) - (set.banner and 120 or 100), set.big > 0 and set.big or floor(H * 0.8))) end
    local fs = big and 11 or max(7, min(11, floor(ms / 34 + 0.5)))
    local pad = 4
    local th = floor(fs * 2) + 2
    local has = V.rec and V.S
    local bw, bh = floor(ms * (shape() == 'square' and 0.94 or 0.9)), 0        -- the banner: the zone's name over its scenery
    if has and set.banner then
        if big then bh = 46; bw = floor(bh * 4.35) else bw = min(bw, 435); bh = floor(bw / 4.35) end
        th = bh + (big and 10 or shape() == 'square' and 9 or 5)
    end
    -- (5.41) the zone's banner under the map instead, and a shape that doesn't reach all the way up or down
    local under = bh > 0 and not big and set.bannerat == 'bottom'
    local ends = SHAPES.ends[shape()] or SHAPES.ends.square
    local cut, low = floor(ms / 2 * (1 + ends[1])), floor(ms / 2 * (1 - ends[2]))
    local hh = floor((max(7, fs - 1) + 4) * 2.05)                              -- the plate's height (draw makes it the same)
    local has_plate = big or set.plate ~= 'off' or set.zzbtn
    if under then th = has_plate and set.plateat == 'top' and floor(hh * 0.65) + 4 or 5 end
    local ph = big and floor(fs * 1.9) or floor(fs * 2.6) + 4                  -- and the plate with where you are
    local w = ms + pad * 2
    if not has then lh = 0 end
    if not big and not (has_plate and set.plateat ~= 'top') then ph = 4 end
    local h = has and th + ms - cut - low + ph + pad + lh + (under and bh + 4 or 0) or th + 2
    if has and shape() ~= 'square' then th = th + 4; h = h + 8 end       -- room for the border
    local was = geo
    local x, y = set.x, set.y
    if big then x, y = floor((W - w) / 2) + (V.bx or 0), floor((H - h) / 2) + (V.by or 0)
    elseif x < 0 or y < 0 then x, y = W - w - 20, 60 end
    x = max(0, min(W - 60, x)); y = max(0, min(H - 30, y))
    geo = {x = x, y = y, w = w, h = h, pad = pad, fs = fs, th = th, mx = x + pad, my = y + th - cut, top = y + th, low = y + th + ms - cut - low, hh = hh, ms = has and ms or 0, btn = {}, lh = lh, ly = y + th + ms - cut - low + ph + 2, cells = {}, ph = ph, bh = bh, bw = bw}
    local sh = shape()
    if was and not remade and was.ms == geo.ms and was.shown == sh and V.placed then geo.shown = was.shown end       -- the same map still up: no gaps while it changes
    if bh > 0 then                                 -- where the banner is, from top to bottom
        local at = under and (has_plate and set.plateat ~= 'top' and geo.low + floor(hh * 0.65) + 4 or geo.low + (sh ~= 'square' and floor(ms * 0.03) or 0) + 5) or y
        geo.band, geo.under_ = {at, at + bh}, under
    end
    local plain = sh ~= 'square' and has           -- no panel behind it: just the map, its border, and the words
    geo.plain = plain
    local F, bg, bd = ui.frame, T.bg, V.edge_col(T)
    tint(F[1], big and 255 or max(bg[4], 150), bg[1], bg[2], bg[3]); put(F[1], x, y, w, h)
    if plain then off(F[1]) end
    if has and not plain and (big or set.fade >= 100) then tint(F[2], 255, 206, 176, 122); put(F[2], geo.mx, geo.my, ms, ms) else off(F[2]) end
    local b = bd[5]
    for i, s in ipairs({{x, y, w, b}, {x, y + h - b, w, b}, {x, y, b, h}, {x + w - b, y, b, h}}) do
        tint(F[i + 2], bd[4], bd[1], bd[2], bd[3]); put(F[i + 2], s[1], s[2], s[3], s[4])
        if plain or bd[4] == 0 then off(F[i + 2]) end
    end
    if plain and bd[4] > 0 then
        local rim, k = ui.rim[1], ms * 1.06
        skin(rim, IMG .. 'rim_' .. sh .. '.png'); tint(rim, 255, bd[1], bd[2], bd[3]); put(rim, geo.mx + ms / 2 - k / 2, geo.my + ms / 2 - k / 2, k, k)
    else off(ui.rim[1]) end
    local rs = TABLE[V.zone or -1] or {}
    local zn = zones[V.zone or -1]
    geo.name = (zn and zn.en or 'No zone') .. (#rs > 1 and has and (big or not hover) and (V.rec and V.rec.name and (big and '  -  ' .. V.rec.name or '  ' .. V.rec.name) or ('  %d/%d'):format(V.ri or 1, #rs)) or '')      -- (MiniMap's own floors say which)
    -- the buttons: always on the big map; on the small one only while the mouse is on it, in place of the name
    local row, total, gap = {}, 0, floor(fs * 0.6)
    for i, d in ipairs(BTN) do
        local o = ui.texts['b' .. i]
        local id = d[1]
        local use = (big or hover) and (has or id == 'x') and not ((id == 'next' or id == 'prev') and (#rs < 2 or not (big or ms >= 220)))
            and not (id == 'maps' and #V.src < 2) and not (id == 'set' and not big)
        if use then
            local bw = wide(o, d[2], fs)
            row[#row + 1] = {o = o, id = id, s = d[2], w = bw}
            total = total + bw + (#row > 1 and gap or 0)
        else off(o) end
    end
    local mid = x + w / 2
    local ty, B = y + 3, ui.banner
    if bh > 0 then
        local left, top = big and x + pad + 3 or mid - bw / 2, under and geo.band[1] or y + (big and 5 or shape() == 'square' and 6 or 1)
        if ZONEPIC.figures ~= set.figure then ZONEPIC.figures = set.figure; ZONEPIC.forget() end
        local p = ZONEPIC.path(V.zone)
        tint(B[1], 255, 30, 32, 40); put(B[1], left, top, bw, bh)
        if p then skin(B[2], p); tint(B[2], 255, 255, 255, 255); put(B[2], left, top, bw, bh) else off(B[2]) end
        tint(B[3], 255, bd[1], bd[2], bd[3]); put(B[3], left - bw * 0.015, top - bh * 0.065, bw * 1.03, bh * 1.13)
        ty = top + bh / 2 - fs * 0.85
    else for _, o in ipairs(B) do off(o) end end
    local bx = big and x + w - pad or mid + total / 2               -- (the list runs from the right)
    for _, b in ipairs(row) do
        bx = bx - b.w
        write(b.o, b.s, bx, ty, fs, 235, 225, 190)
        geo.btn[#geo.btn + 1] = {id = b.id, x = bx - gap / 2, y = under and geo.band[1] or y, w = b.w + gap, h = under and bh or th}
        bx = bx - gap
    end
    local room = bh > 0 and not big and ZONEPIC.room(V.zone) or 1                  -- (beside the character in it)
    local ts = bh == 0 and fs + 1 or big and 18 or max(min(fs, 8), min(floor(bh * 0.3), floor(bw * room * 0.9 / (#geo.name * 0.68))))       -- as big as fits
    if big and has then ts = max(8, min(ts, floor((bx - (bh > 0 and x + pad + bw + 18 or x + pad + 2)) / (#geo.name * 0.72)))) end      -- a long name on a small screen: smaller, not under the buttons
    local title_y = bh > 0 and (ty + fs * 0.85 - ts * 0.95) or y + 3
    if big or not has then write(ui.texts.title, geo.name, bh > 0 and x + pad + bw + 18 or x + pad + 2, title_y, has and ts or fs + 1, 255, 245, 215)
    elseif not hover then centred(ui.texts.title, geo.name, mid - bw * (1 - room) / 2, title_y, ts, 255, 245, 215)
    else off(ui.texts.title) end
    if not has then off(ui.texts.foot); off(ui.texts.help); off(ui.tag[1]); off(ui.tag[2]); V.plate_off() end
    if has then place('move') else for i = 0, 161 do off(ui.tiles[i]); ui.tiles[i].pre = nil end; V.front = {}; V.pan.clear(ui) end
end

---------------------------------------------------------------- who is around
local COL = {me = {255, 255, 255}, party = {95, 185, 255}, alliance = {90, 225, 200}, player = {200, 205, 225}, trust = {150, 205, 255}, mine = {255, 196, 110},
    npc = {110, 215, 110}, mob = {255, 214, 80}, ours = {255, 80, 70}, theirs = {205, 110, 255}, pet = {255, 160, 60}, otherpet = {215, 180, 140}, scan = {255, 235, 150}}
COL.aggro, COL.nm = {255, 140, 50}, {255, 225, 120}
local KINDS = {{'mob', 'Monsters'}, {'aggro', 'Aggressive'}, {'nm', 'Notorious (NM)'}, {'npc', 'NPCs'}, {'pet', 'Pets'}, {'avatar', 'Avatars'}, {'player', 'Other Players'}, {'party', 'Party'}, {'places', 'Places'}}
local MONSTER = {mob = true, aggro = true, nm = true}
local ICONS = {'pointer', 'face', 'skull', 'crown', 'star', 'paw', 'person', 'dot', 'square', 'diamond'}
local PIC = {face = 'i_face', skull = 'i_skull', crown = 'i_crown', star = 'i_star', paw = 'i_paw', person = 'i_person', dot = 'dot', square = 'sq', diamond = 'dia'}
local SIZE = {face = 14, skull = 14, crown = 13, star = 13, paw = 13, person = 13, dot = 12, square = 9, diamond = 13, mine = 17}
local own = {}                                     -- your own pictures: data/icons/<who>.png
local function mine(who_)
    if own[who_] == nil then
        local p = windower.addon_path .. 'data/icons/' .. who_ .. '.png'
        local f = io.open(p, 'rb')
        if f then f:close() end
        own[who_] = f and p or false
    end
    return own[who_]
end
-- avatars and spirits, and the colour of each one's element
local AVATAR = {carbuncle = {235, 235, 255}, caitsith = {235, 215, 255}, ifrit = {255, 95, 60}, shiva = {150, 220, 255}, garuda = {120, 230, 130}, titan = {215, 170, 80},
    ramuh = {205, 140, 255}, leviathan = {80, 140, 255}, fenrir = {130, 110, 190}, diabolos = {150, 80, 170}, siren = {110, 235, 170}, atomos = {120, 90, 140},
    odin = {140, 130, 170}, alexander = {255, 240, 190}, firespirit = {255, 95, 60}, icespirit = {150, 220, 255}, airspirit = {120, 230, 130}, earthspirit = {215, 170, 80},
    thunderspirit = {205, 140, 255}, waterspirit = {80, 140, 255}, lightspirit = {255, 250, 220}, darkspirit = {130, 90, 170}}
local function avatar(name) return AVATAR[name:lower():gsub('[^%l]', '') .. ''] end
-- what each one looks like, and the things on the map (see mobpics.lua). The numbers are the game's own for its models
local LOOK = {carbuncle = '1_97_66', fenrir = '1_97_67', ifrit = '1_97_68', titan = '1_97_69', leviathan = '1_97_70', garuda = '1_97_71', shiva = '1_97_72', ramuh = '1_97_73',
    diabolos = '1_159_51', odin = '1_238_46', alexander = '1_238_47', caitsith = '1_313_64', atomos = '1_317_121', siren = '1_363_22',
    firespirit = 'el_fire', icespirit = 'el_ice', airspirit = 'el_air', earthspirit = 'el_earth', thunderspirit = 'el_thunder', waterspirit = 'el_water', lightspirit = 'el_light', darkspirit = 'el_dark'}
local function avatar_look(name) return LOOK[name:lower():gsub('[^%l]', '') .. ''] end
local BOXES = {[960] = '1_8_113', [961] = '1_92_101', [962] = '1_92_102', [965] = '1_174_64', [966] = '1_184_21', [967] = '1_220_40', [968] = '1_220_41', [969] = '1_241_93', [2331] = '1_218_92',
    c_pyxis = '1_8_113', c_casket = '1_174_64', c_coffer = '1_92_101', c_chest = '1_8_113', c_crate = '1_92_101'}
local THINGS = {hp = {'hp', 2}, tp = {'tp', 2}, wp = {'1_288_107', 2}, sg = {'1_308_91', 6}, book = {'1_217_32', 6}, maw = {'1_250_54', 2}, mog = {'n_moogle', 2}}       -- look, which way round
-- printed on Remapster's maps, in map units: how far below the spot, width, height, how big ours has to be to cover it. false: not always in the same place
local PRINTED = {hp = {-3, 7, 11, 13, -0.7}, sg = {-1.2, 9.6, 8.6, 11}, wp = {-4, 8, 8.5, 10}, maw = false, tp = false}
local TOOL = {['Mining Point'] = 605, ['Excavation Point'] = 605, ['Harvesting Point'] = 1020, ['Logging Point'] = 1021}         -- the tool a gathering point takes: the item's own icon
local portraits = {}
local function portrait(name)                      -- its picture: your own, or the one that comes with the addon
    local k = name:gsub('[^%a]', '')
    if portraits[k] == nil then
        portraits[k] = false
        for _, p in ipairs({windower.addon_path .. 'data/icons/', IMG .. 'avatars/'}) do
            local f = io.open(p .. k .. '.png', 'rb')
            if f then f:close(); portraits[k] = p .. k .. '.png'; break end
        end
    end
    return portraits[k]
end
local function mine_of(name) local p = portrait(name); return p and p:find('data/icons/', 1, true) end        -- your own picture of it
local GAME_ART = {hp = true, sg = true, maw = true}         -- places the game has its own map picture for
local CHESTS = {{'Pyxis', 'pyxis'}, {'Casket', 'casket'}, {'Coffer', 'coffer'}, {'Chest', 'chest'}, {'Armoury Crate', 'crate'}, {'Strongbox', 'coffer'}}
local function chest(name) for _, c in ipairs(CHESTS) do if name:find(c[1], 1, true) then return 'c_' .. c[2] end end end

-- what kind of monster a name is in this zone: 'nm', 'aggro' (known to attack) or 'mob'
local breed = {}
local function breed_of(name)
    if breed.zone ~= V.zone then breed = {zone = V.zone} end
    local b = breed[name]
    if not b then
        local z, k = MONSTERS[V.zone or -1], '|' .. name:lower():gsub('[^%l%d]', '') .. '|'
        b = z and (z.n:find(k, 1, true) and 'nm' or z.a:find(k, 1, true) and 'aggro') or 'mob'
        breed[name] = b
    end
    return b
end

local SLOTS = {'p0', 'p1', 'p2', 'p3', 'p4', 'p5', 'a10', 'a11', 'a12', 'a13', 'a14', 'a15', 'a20', 'a21', 'a22', 'a23', 'a24', 'a25'}
local around, far, scans, track = {}, {}, {}, nil

local function demo_mobs(me)
    local t = os.clock()
    local function m(i, name, dx, dy, spawn, hpp, extra)
        local r = {index = i, id = i, name = name, x = 255 + dx, y = -150 + dy, z = -20, facing = t * 0.3 + i, spawn_type = spawn, hpp = hpp, valid_target = true, is_npc = spawn ~= 1, claim_id = 0}
        for k, v in pairs(extra or {}) do r[k] = v end
        return r
    end
    local s, u = t * 0.35, t * 0.25                -- two of them walk about
    local function way(c) return {facing = c > 0 and 0 or pi} end
    return {m(10, 'Forest Hare', 45 + math.sin(s) * 12, 38, 16, t % 16 > 8 and 0 or 100, way(math.cos(s))), m(11, 'Orcish Grappler', -46 + math.sin(u) * 14, 30, 16, 100, way(math.cos(u))), m(12, 'Swamfisk', 62, -22, 16, 100), m(13, 'Orcish Fodder', 20, 24, 16, 62, {claim_id = 1, status = 1}),
        m(14, 'Wild Rabbit', -40, -48, 16, 80, {claim_id = 77}), m(15, 'Signpost', 34, -54, 2, 100), m(16, 'Passerby', -66, -8, 1, 100), m(17, 'Treasure Casket', 8, 58, 2, 100),
        m(18, 'Carbuncle', -14 + math.cos(t) * 3, 8, 2, 100, {pet = 'pet'}), m(20, 'Ifrit', 46, 8, 2, 100, {pet = 'otherpet'}), m(21, 'Treasure Coffer', -44, 10, 2, 100), m(19, '???', -24, 52, 2, 100)}
end

-- Is this monster attacking you, your party or a pet of yours? Then how red it is right now, 0 to 1. It's fighting, and either your
-- party has the claim, or it did something to one of you in the last 12 seconds (one that aggroes you isn't claimed at first)
V.hit_by, V.friends, V.hot = {}, {}, {}
-- Monsters that died in front of you: they fall, and lie there until the game takes the body away (it says so: see 0x00E and 0x038)
V.dead, V.left, V.met = {}, {}, {}
function V.fell(a, now)
    if V.dead[a.i] or not MONSTER[a.cat] or a.kind == 'pet' or a.kind == 'otherpet' or now - (V.left[a.i] or -9) < 1.5 then return end
    V.dead[a.i] = {i = a.i, id = a.id, name = a.name, cat = a.cat, look = a.look, kind = a.kind, x = a.x, y = a.y, f = a.f, fell = now}
end
function V.body_gone(i)
    local now = os.clock()
    V.left[i] = now
    if V.dead[i] then V.dead[i].bye = V.dead[i].bye or now end
end
-- A pet that DressUpPlus shows as a monster: that monster's picture. Its real name stays in a.name; a.shown is what to call it
local DRESSED = require('dressed')
function V.worn(cat, name, models) return cat == 'avatar' and DRESSED.avatar(name, models) or nil end
function V.looks(models)                           -- a pet or trust: the ready-made picture, else one drawn from the game's files
    return PICS.look('', models) or DRESSED.look(models)
end
function V.shown(a)
    if a.worn or a.cat == 'pet' and DRESSED.number(a.look) then return DRESSED.name(a.look, who) end
end
function V.heat_of(a, now)
    if not set.pulse or a.st ~= 1 or not (a.kind == 'ours' or now - (V.hit_by[a.id] or -99) < 12) then V.hot[a.i] = nil; return nil end
    V.hot[a.i] = V.hot[a.i] or now; a.hot = V.hot[a.i]
    return min(1, (now - a.hot) * 3) * (0.5 - 0.5 * math.cos((now - a.hot) * 6))
end
-- Whose trust is it? Whoever was seen calling it (the ones you call are kept per character in data/trusts_<name>.txt, so they're
-- still yours after a reload); if that wasn't seen: yours only when there are no other people in your party
V.trust_by = {}
function V.plain(s) return (s or ''):lower():gsub('%(uc%)', ''):gsub('[^%l%d]', '') .. '' end
function V.trust_file()
    local p = windower.ffxi.get_player()
    return p and p.name and (windower.addon_path .. 'data/trusts_' .. p.name .. '.txt'), p
end
function V.trust_load()
    local path, p = V.trust_file()
    local f = path and io.open(path, 'r')
    if not f then return end
    for n in f:lines() do if n ~= '' and V.trust_by[n] == nil then V.trust_by[n] = p.id end end
    f:close()
end
function V.trust_save()
    local path, p = V.trust_file()
    if not path then return end
    local out = {}
    for n, by in pairs(V.trust_by) do if by == p.id then out[#out + 1] = n end end
    local f = io.open(path, 'w')
    if f then f:write(table.concat(out, '\n')); f:close() end
end
function V.my_trust(name, me, pt)
    if not V.trust_loaded then V.trust_loaded = true; V.trust_load() end
    local by = V.trust_by[V.plain(name)]
    if by then return by == me.id end
    for i = 1, 5 do local m = pt['p' .. i]; if m and not (m.mob and m.mob.is_npc) then return false end end
    return true
end
windower.register_event('action', function(act)
    if act and act.category == 4 and act.actor_id and (act.param or 0) >= 896 and act.param <= 1023 then
        local ok, sp = pcall(function() return require('resources').spells[act.param] end)
        if ok and sp and sp.type == 'Trust' then
            local n, p = V.plain(sp.party_name or sp.en), windower.ffxi.get_player()
            local was = V.trust_by[n]
            V.trust_by[n] = act.actor_id
            if p and (act.actor_id == p.id or was == p.id) then V.trust_save() end
        end
    end
end)
windower.register_event('login', function() V.trust_by, V.trust_loaded = {}, false end)
windower.register_event('action', function(act)
    if not act or not act.actor_id or V.friends[act.actor_id] then return end
    for _, t in pairs(act.targets or {}) do
        if V.friends[t.id] then V.hit_by[act.actor_id] = os.clock(); return end
    end
end)

-- Lots of one kind about (chests in Abyssea, a crowd of the same monster): a button for it outside the map, at a corner.
-- Clicking it hides that kind (its button stays, crossed out, to bring them back). Kept per character in set.hide.
V.chips, V.chip_spots = {}, {}
function V.hidden()
    if not set.chips then return {} end            -- (buttons off: nothing stays hidden with no button to bring it back)
    if not V.hidden_of or V.hidden_of[1] ~= set.hide then
        local t = {}
        for n in (set.hide or ''):gmatch('[^|]+') do t[n] = true end
        V.hidden_of = {set.hide, t}
    end
    return V.hidden_of[2]
end
function V.chip_list(counts, kinds, hidden)
    local l = {}
    if not set.chips then V.chips = l; return end   -- (off unless turned on: right-click > Turn On Hide Buttons)
    for name, n in pairs(counts) do
        if n >= 6 or hidden[name] then
            local cat, models = kinds[name][1], kinds[name][2]
            local look = MONSTER[cat] and PICS.look(name, models) or cat == 'chest' and (type(models) == 'table' and BOXES[models[1]] or BOXES[chest(name)]) or nil
            l[#l + 1] = {name = name, n = n, cat = cat, look = look, off = hidden[name] or nil}
        end
    end
    table.sort(l, function(a, b) if (a.off or false) ~= (b.off or false) then return a.off and true or false end return a.n > b.n end)
    for i = 5, #l do l[i] = nil end
    table.sort(l, function(a, b) return a.name < b.name end)      -- they keep their places as the counts change
    V.chips = l
end
function V.chip_toggle(name)
    local h, l = V.hidden(), {}
    h = setmetatable({}, {__index = h})
    local on = not V.hidden()[name]
    for n in pairs(V.hidden()) do if n ~= name then l[#l + 1] = n end end
    if on then l[#l + 1] = name end
    table.sort(l)
    set.hide = table.concat(l, '|'); save()
    for _, c in ipairs(V.chips) do if c.name == name then c.off = on or nil end end
    chat(name .. (on and ': hidden (click its button at the corner of the map to show them again).' or ': shown again.'))
    V.rescan = true
end
function V.chip_click(t, x, y)
    for _, c in ipairs(V.chip_spots) do
        if (x - c.x) ^ 2 + (y - c.y) ^ 2 <= c.r * c.r then
            if t == 1 then V.chip_toggle(c.name) end
            return t == 1 or t == 2 or t == 4 or t == 5
        end
    end
end
-- twice a second: the whole list (it's a big one); in between only the ones found are looked at again
local function scan_mobs()
    local me = me_mob()
    if not me or not V.rec then around = {}; return end
    local rs = TABLE[V.zone] or {}
    local multi = #rs > 1
    local arr = demo and demo_mobs(me) or windower.ffxi.get_mob_array()
    if not demo then V.see_all(arr, me, V.zone) end
    local pets, friends, grouped = {}, {}, {}
    V.party_pet = {}
    if not demo then
        local pt = windower.ffxi.get_party() or {}
        for _, s in ipairs(SLOTS) do
            local m = pt[s]
            if m and m.mob then
                friends[m.mob.id] = true; grouped[m.mob.index] = true
                if m.mob.pet_index and m.mob.pet_index > 0 then V.party_pet[m.mob.pet_index] = true; pets[m.mob.pet_index] = s == 'p0' and 'pet' or 'otherpet' end
            end
        end
    else friends[1] = true end
    if me.id then friends[me.id] = true end
    for _, m in pairs(arr) do
        if m.pet_index and m.pet_index > 0 and not pets[m.pet_index] then pets[m.pet_index] = 'otherpet' end
        if grouped[m.index] and m.pet_index and m.pet_index > 0 and m.index == me.index then pets[m.pet_index] = 'pet' end
    end
    local ids = {}                                 -- you, your party and alliance, and your pets
    for id in pairs(friends) do ids[id] = true end
    for _, m in pairs(arr) do if pets[m.index] and m.id then ids[m.id] = not demo and (pets[m.index] == 'pet' or V.party_pet[m.index]) or nil end end
    V.friends = ids
    local out = {}
    local counts, kinds = {}, {}
    local hidden = V.hidden()
    local tgt = not demo and windower.ffxi.get_mob_by_target('t')
    for _, m in pairs(arr) do
        local name = m.name or ''
        if m.index ~= me.index and not grouped[m.index] and name ~= '' and (m.hpp or 0) > 0 and m.valid_target ~= false then
            local d = (m.x - me.x) ^ 2 + (m.y - me.y) ^ 2
            if d < 4900 then
                local kind = m.pet or pets[m.index]
                if kind then if not set.pets then kind = nil end
                elseif m.spawn_type == 16 then
                    kind = set.mobs and ((m.claim_id or 0) == 0 and 'mob' or friends[m.claim_id] and 'ours' or 'theirs') or nil
                elseif not m.is_npc then kind = set.players and 'player' or nil
                elseif m.spawn_type ~= 34 then
                    kind = set.npcs and 'npc' or nil
                    if kind and name == '???' then kind = 'qm'
                    elseif kind and chest(name) then kind = 'chest'
                    elseif avatar(name) then kind = set.pets and 'otherpet' or nil end       -- someone's, whose owner is out of sight
                end
                if kind and multi then
                    local r = rec_at(V.zone, m.x, m.y, m.z)
                    if r and r ~= V.rec then kind = nil end
                end
                local cat = kind == 'qm' and 'qm' or kind == 'chest' and 'chest' or (kind == 'pet' or kind == 'otherpet') and (avatar(name) and 'avatar' or 'pet') or kind == 'npc' and 'npc'
                    or kind == 'player' and 'player' or kind and breed_of(name)
                local worn = kind and V.worn(cat, name, m.models) or nil
                if kind and kind ~= 'player' then counts[name] = (counts[name] or 0) + 1; kinds[name] = kinds[name] or {cat, m.models} end
                if kind and hidden[name] and kind ~= 'ours' and not (tgt and tgt.index == m.index) then kind = nil end         -- turned off at its corner button
                if kind then out[#out + 1] = {worn = worn, look = worn or MONSTER[cat] and PICS.look(name, m.models) or cat == 'avatar' and avatar_look(name) or cat == 'pet' and V.looks(m.models) or cat == 'npc' and (SPECIAL(name) or {})[1]
                        or cat == 'chest' and (type(m.models) == 'table' and BOXES[m.models[1]] or BOXES[chest(name)]) or nil, i = m.index, id = m.id, cat = cat, kind = kind, tool = kind == 'npc' and TOOL[name] or nil, name = name, x = m.x, y = m.y, f = m.facing, hpp = m.hpp, d = d} end
            end
        end
    end
    V.chip_list(counts, kinds, hidden)
    -- the nearest 80, but the NPCs worth finding always
    V.met = {}
    for _, a in ipairs(out) do if a.cat == 'npc' or a.cat == 'qm' then a.mark = not a.tool and not a.look and V.mark_at(a.name, a.x, a.y) or nil end if a.tool then a.first = true end if a.kind == 'npc' and a.look then a.first = true; V.met[a.name] = V.met[a.name] or {}; table.insert(V.met[a.name], a) end end
    table.sort(out, function(a, b) if a.first ~= b.first then return a.first and true or false end return a.d < b.d end)
    for i = 81, #out do out[i] = nil end
    local still_here = {}
    for _, a in ipairs(out) do still_here[a.i] = true end
    for _, a in ipairs(around) do                  -- one that's off the list because it just died
        if not demo and not a.gone and not still_here[a.i] and MONSTER[a.cat] then
            local m = windower.ffxi.get_mob_by_index(a.i)
            if m and m.name == a.name and m.hpp == 0 then V.fell(a, os.clock()) end
        end
    end
    around = out
end

-- (5.42) looking at another of the zone's maps: which one you're standing on, and whether something is on the one shown (asked twice a second)
V.on_floors = {}
function V.floor_now(key, x, y, z)
    local rs = TABLE[V.zone] or {}
    if #rs < 2 then return V.rec end
    local e, now = V.on_floors[key], os.clock()
    if not e or now - e.t > 0.5 or e.zone ~= V.zone or abs(e.x - x) + abs(e.y - y) > 4 then
        e = {t = now, zone = V.zone, x = x, y = y, r = rec_at(V.zone, x, y, z or 0)}
        V.on_floors[key] = e
    end
    return e.r
end
local function people(me)                          -- you, your party and alliance: the ones near, and your own far-off windows
    local out = {}
    local listed = {}
    if demo then
        local t = os.clock()
        for i, p in ipairs({{'Arcturus', 16, -12}, {'Beryl', -16, -18}, {'Corvina', -26, 12}, {'Dario', 130, 60}}) do
            out[i] = {name = p[1], x = 255 + p[2] + math.sin(t + i) * 2, y = -150 + p[3], f = t * 0.5 * (i % 2 == 0 and 1 or -1) + i, kind = 'party', hpp = 100 - i * 9}
        end
        if set.trusts then out[6] = {name = 'Shantotto', x = 247, y = -164, f = t * 0.4, kind = 'trust', hpp = 100, cat = 'trust', look = PICS.look('', {3000}), i = 9001} end
        out[5] = {name = 'Elowen', x = 300, y = -184, f = 2, kind = 'alliance', hpp = 100}
        return out
    end
    local pt = windower.ffxi.get_party() or {}
    local multi = #(TABLE[V.zone] or {}) > 1
    for i, s in ipairs(SLOTS) do
        local m = pt[s]
        if m and i > 1 then
            local b, f = m.mob, far[m.name or '']
            local e
            if b and b.x then e = {x = b.x, y = b.y, z = b.z, f = b.facing, kind = b.is_npc and 'trust' or i > 6 and 'alliance' or 'party', mob_i = not b.is_npc and b.index or nil}
            elseif f and f.zone == V.zone and os.clock() - f.t < 8 then e = {x = f.x, y = f.y, z = f.z, f = f.f, kind = i > 6 and 'alliance' or 'party', far = true} end
            if e then
                e.name, e.hpp, e.d = m.name, m.hpp, (e.x - me.x) ^ 2 + (e.y - me.y) ^ 2
                if e.kind == 'trust' and set.trusts and V.my_trust(m.name, me, pt) then       -- yours: as itself
                    local live = windower.ffxi.get_mob_by_index(b.index) or b
                    e.look, e.cat, e.i, e.id, e.st = V.looks(live.models), 'trust', b.index, b.id, live.status
                end
                local r = multi and rec_at(V.zone, e.x, e.y, e.z) or V.rec
                if not r or r == V.rec then out[#out + 1] = e end
            end
        end
        if m and m.name then listed[m.name] = true end
    end
    -- your other characters (in your other windows) in this zone, party or not: they tell this window where they are
    if set.mine then
        for n, f in pairs(far) do
            if not listed[n] and n ~= who and f.zone == V.zone and os.clock() - f.t < 8 then
                local b = windower.ffxi.get_mob_by_name and windower.ffxi.get_mob_by_name(n)
                local e = {name = n, x = f.x, y = f.y, z = f.z, f = f.f, kind = 'mine', hpp = 100, far = true}
                if b and b.valid_target ~= nil and b.x and b.models then e.x, e.y, e.z, e.f, e.mob_i = b.x, b.y, b.z, b.facing, b.index
                elseif f.models then e.wear = {x = f.x, y = f.y, z = f.z, facing = f.f, status = f.status, models = f.models, index = -1} end
                e.d = (e.x - me.x) ^ 2 + (e.y - me.y) ^ 2
                local r = multi and rec_at(V.zone, e.x, e.y, e.z) or V.rec
                if not r or r == V.rec then out[#out + 1] = e end
            end
        end
    end
    return out
end

---------------------------------------------------------------- drawing everyone
local COMPASS = {[0] = 'E', 'SE', 'S', 'SW', 'W', 'NW', 'N', 'NE'}
local mouse = {x = -1, y = -1}
V.mouse = mouse
local function turn(kind, f)
    if kind == 'me' then                           -- the arrows for you and your party turn in steps half as big
        local n = floor((f or 0) / (2 * pi) * 72 + 0.5) % 72
        if n % 2 == 1 then return IMG .. ('me_h%02d.png'):format((n - 1) / 2) end
    end
    return IMG .. kind .. ('_%02d.png'):format(floor((f or 0) / (2 * pi) * 36 + 0.5) % 36)
end

-- A moving picture: ten pictures, one showing at a time. They're all put up first, all but invisible, so each is loaded before its
-- turn comes (a new one can flash white). false = not ready: show the still one
local function end_film(slot)
    for _, o in ipairs(FILMS[slot].pics) do off(o) end
    BLOCKS[#BLOCKS + 1] = FILMS[slot].block
    FILMS[slot] = nil
end
local function film(slot, look, x, y, size, now, kind, pace)
    kind = kind or 'f'
    local f = FILMS[slot]
    if f and (f.look ~= look or f.kind ~= kind) then end_film(slot); f = nil end
    if not f then
        if not in_focus or V.menu_open or V.film_t == now or not PICS.has(look, kind) then return false end          -- (one new one at a time)
        V.film_t = now
        local files = PICS.frames(look, kind)
        if not files then return false end
        if #BLOCKS == 0 then                       -- all in use: the one that's been out of sight the longest makes room
            local old
            for k, q in pairs(FILMS) do if now - q.seen > 0.3 and (not old or q.seen < FILMS[old].seen) then old = k end end
            if not old then return false end
            end_film(old)
        end
        local bi = #BLOCKS                         -- (a block that showed this film last time still has its pictures loaded)
        for j, b in ipairs(BLOCKS) do if ui.films[b + 1].tex == files[1] then bi = j end end
        local block = table.remove(BLOCKS, bi)
        f = {block = block, look = look, kind = kind, pics = {}, t = now, secs = PICS.secs(look, kind), at = slot:sub(1, 1) == 'l' and 0 or math.random(), drawn = now}       -- (not all in step)
        local wait = 0                             -- (shown before: only what's left of letting it load. Turning back and forth shows at once)
        for i, p in ipairs(files) do
            local o = ui.films[block + i]
            -- a picture new to this tile loads again, even one shown before in another (that showed white for a moment)
            if o.tex ~= p then wait = max(wait, V.loaded[p] and max(0.15, V.loaded[p] + 0.3 - now) or 0.4) end
            skin(o, p); f.pics[i] = o
            V.loaded[p] = V.loaded[p] or now
        end
        f.t = now - 0.4 + min(0.4, wait)
        f.ok = wait <= 0 or nil
        f.files = files
        FILMS[slot] = f
    end
    f.seen = now
    if not in_focus and not f.ok then return false end
    if now - f.t < 0.4 and not f.ok then
        for _, o in ipairs(f.pics) do tint(o, 1, 255, 255, 255); put(o, x - size / 2, y - size / 2, size, size) end
        return false
    end
    if not f.ok then f.ok = true; for _, p in ipairs(f.files or {}) do V.loaded[p] = V.loaded[p] or now - 1 end end
    if kind:sub(1, 1) == 'd' then                  -- dying: once, then it stays down (pace = when it died)
        if not f.from then f.from = now - (pace or now) > f.secs + 1.5 and now - 99 or now end
        f.at = min(0.999, (now - f.from) / f.secs); f.drawn = now
    else f.at = (f.at + min(0.5, now - f.drawn) / f.secs * (pace or 1)) % 1; f.drawn = now end
    local n = floor(f.at * #f.pics) % #f.pics + 1
    if kind:sub(1, 1) == 'b' and look:sub(1, 1) ~= 'x' then n = f.at < 0.2 and 1 or f.at < 0.4 and 2 or min(8, 3 + floor((f.at - 0.4) * 10)) end        -- on guard, then a blow
    local gb = floor(255 * (1 - 0.55 * (V.heat or 0)))         -- (redder while it's attacking you)
    tint(f.pics[n], floor(255 * (V.fade or 1)), 255, gb, gb); put(f.pics[n], x - size / 2, y - size / 2, size, size)
    for i, o in ipairs(f.pics) do if i ~= n then off(o) end end
    return true
end
-- A monster on the map: turned the way it faces, walking while it walks, fighting while it fights. Until the pictures for a
-- change are loaded, it goes on as it was.
local GOING, ACT = {}, {}                          -- where each monster was and how fast it goes; which moving picture it has now
local function stride(i, x, y, f, now)
    local g = GOING[i]
    if not g then g = {x = x, y = y, t = now, v = 0}; GOING[i] = g end
    g.seen = now
    if now - g.t >= 0.24 then
        local v = sqrt((x - g.x) ^ 2 + (y - g.y) ^ 2) / (now - g.t)
        g.v = v < 40 and v or 0                    -- (a jump: it came into view, or was put somewhere else)
        g.x, g.y, g.t = x, y, now
    end
    -- one of eight ways, and it has to be well past halfway to the next before it turns
    local to = (f or 0) % (2 * pi) / (pi / 4)
    local off_by = g.dir and abs((to - g.dir + 4) % 8 - 4) or 9
    if off_by > 0.65 then g.dir = floor(to + 0.5) % 8 end
    return g.v > 0.4, g.dir, max(0.6, min(1.8, g.v / 4))
end
local function actor(slot, e, x, y, size, now, walks, dir, pace)
    local look = e.look
    walks = walks and PICS.has(look, 'w0')
    local kind = (e.fell and 'd' or walks and 'w' or e.st == 1 and 'b' or 'i') .. dir
    if not PICS.has(look, kind) then if e.fell then return false end kind = 'f' end
    if film(slot .. kind, look, x, y, size, now, kind, e.fell or walks and pace) then ACT[slot] = kind; return true end
    local was = ACT[slot]
    local f = was and was ~= kind and FILMS[slot .. was]
    return f and f.ok and f.look == look and film(slot .. was, look, x, y, size, now, was) or false
end
-- how big a monster, pet or avatar is drawn: the size you chose for this map, and a little more for one that fills little of its picture
function V.want(e, plain)
    local nm = e.cat == 'nm'
    return (big and (nm and 78 or 56) or nm and 46 or 34) * set.dots / 100 * (big and set.bigmodels or set.models) / 100 * (plain and 1 or e.look and PICS.grow(e.look) or 1)
end
-- a thing: a chest, a crystal, a book, a moogle. false: no picture of it
function V.thing(slot, look, x, y, size, dir, now, moves)
    local p = PICS.thing(look, dir)
    if not p then return false end
    if moves and film(slot, look, x, y, size, now, 'i' .. dir) then return true end
    return V.put_still(slot, look, x, y, size, 255, now, p)
end
-- Each monster keeps the same picture on screen for as long as it's around, so they don't swap with each other all the time
local function still(slot, look, x, y, size, a, now, own_pic)
    local p = own_pic or size == 64 and PICS.first(look) or PICS.still(look, size)
    if not p then return false end
    local m = MONS[slot]
    if not m then
        local taken = {}
        for _, q in pairs(MONS) do taken[q.n] = true end
        for i = 1, POOL.mons do if not taken[i] then m = {n = i}; break end end
        if not m then return false end
        MONS[slot] = m
    end
    m.seen = now
    local o = ui.mons[m.n]
    if o.tex ~= p then                             -- a new picture: hidden a moment while it loads, unless it's been shown already
        skin(o, p); V.loaded[p] = V.loaded[p] or now; m.t = max(V.loaded[p], now - 0.05)   -- (hidden until it's had time to load: new to this tile, at least a moment)
    end
    local gb = floor(255 * (1 - 0.55 * (V.heat or 0)))
    tint(o, now - (m.t or 0) < 0.15 and 1 or a or 255, 255, gb, gb)
    put(o, x - size / 2, y - size / 2, size, size)
    return true
end
V.put_still = still
-- someone in their lockstyle (//mmp wear), feet on the spot (x, y), running while they move. False: not drawn (then the arrow as before)
-- On a chocobo or a mount: the mount itself, running. Which mount: what the game says about others (0x00D), and what you asked for yourself
V.mounts = {}                                      -- index -> the game's mount number + 1 (0: a chocobo)
local MOUNT_NAMES = {[0] = 'Chocobo'}
V.birds = {}                                       -- index -> what the game says of their own chocobo: its colour and its looks (0x00D, yours 0x067)
-- What someone is on or using that isn't a mount, as libs/_MiniRide2 numbers them: a chocobo in its colour, a chair, a fishing rod. nil: nothing like that
V.ROD = {[38] = 2, [39] = 4, [40] = 10, [41] = 4, [42] = 4, [43] = 4, [50] = 1, [51] = 11, [52] = 12, [53] = 13, [56] = 1, [57] = 2, [58] = 4, [59] = 10, [60] = 4, [61] = 4, [62] = 4}
function V.own_bird(name, now)                      -- kept in a small file of each character's own
    local path = windower.addon_path .. 'data/bird_' .. name .. '.txt'
    if now then
        if now == V.bird_kept then return end
        V.bird_kept = now
        local f = io.open(path, 'w'); if f then f:write(now); f:close() end
    elseif V.bird_kept == nil then
        local f = io.open(path, 'r'); V.bird_kept = f and tonumber(f:read('*l') or '') or 0; if f then f:close() end
    end
    return V.bird_kept
end
function V.scene(m)
    local s = m.status or 0
    if s >= 63 and s <= 75 then return 2000 + s - 63 end
    if V.ROD[s] then
        local rod = type(m.models) == 'table' and (tonumber(m.models[9]) or 0) % 0x1000 or 0
        return 3000 + (rod < 32 and rod or 0) * 16 + V.ROD[s]
    end
    if s ~= 5 and s ~= 85 then return nil end
    local known = V.mounts[m.index]
    if known == 34 then return 1040 end            -- the white Noble Chocobo
    if s == 5 or known == 1 then
        local b = V.birds[m.index]
        local me = not b and windower.ffxi.get_player()
        if me and me.index == m.index then b = V.own_bird(me.name) end      -- (yours, after a reload: the game doesn't say it again)
        b = b or 0
        local color, look = floor(b / 512) % 8, b % 2 + (floor(b / 8) % 2) * 2 + (floor(b / 64) % 2) * 4      -- big beak, big feet, long tail
        return 1000 + (color < 5 and color or 0) * 8 + look
    end
end
function V.mount_look(m)
    local known = V.mounts[m.index]
    if m.status ~= 5 and not known then return false end      -- a mount, but which isn't known yet: you as usual, not a wrong one
    local n = m.status == 5 and 0 or known - 1
    if n < 0 then n = 0 end
    local name = MOUNT_NAMES[n]
    if name == nil then
        local ok, r = pcall(function() return require('resources').mounts[n] end)
        name = ok and r and (r.en or r.english) or false
        MOUNT_NAMES[n] = name
    end
    if n == 0 or name and name:lower():find('chocobo') then      -- a chocobo: the game's saddled one (drawn from its files), else the badge
        return (DRESSED.ride and DRESSED.ride() or DRESSED.open()) and 'x86' or nil
    end
    if (DRESSED.ride and DRESSED.ride() or DRESSED.open() and DRESSED.mounts) and n >= 1 and n < 300 then return 'x' .. (10000 + n) end      -- the mount's own model, colours and all
    if not name then return nil end
    return PICS.look(name) or name:find(' ') and PICS.look(name:match('(%a+)$')) or nil
end
-- the person on a mount or chocobo: drawn over it (its own pictures, a layer above the mount's), in the game's riding pose,
-- knees bent and hands on the reins. Until that's drawn (or with an older libs/_MiniLook): standing, as before
function V.rider(m, key, x, cy, size, dir, now, seat, rsize)
    local look = DRESSED.person(m)
    if not V.rider_noted and DRESSED.note then
        V.rider_noted = true
        pcall(function() DRESSED.note(('on a mount: you %s, status %s, models %s'):format(tostring(look), tostring(m.status), type(m.models) == 'table' and table.concat(m.models, ',') or '-')) end)
    end
    if not (look and V.pic) then return false end
    local p = DRESSED.rider_pic(look, dir)
    if p then V.pic('rider', p, x, cy - size * (seat or 0.26), rsize or size * 0.75); return true end      -- (big enough to see, sat on its back)
    p = DRESSED.person_pic(look, dir, false)
    if p then V.pic('rider', p, x, cy - size * 0.36, size * 0.8); return true end
    return false
end
-- While you ride: the mount's pictures and yours on it, all eight ways, drawn a bit at a time and each shown once (tiny, unseen),
-- so turning without stopping shows the new way at once, as on foot
V.rwarm = {}
function V.ride_warm(mlook, plook, key, x, y, now)
    if (V.rwarm_at or 0) == now then return end
    V.rwarm_at = now
    local id = mlook .. '|' .. (plook or '')
    local w = V.rwarm[id]
    if not w then
        w = {i = 1, tries = 0, files = {}, steps = {}}
        for d = 0, 7 do
            if plook and DRESSED.rides then w.steps[#w.steps + 1] = {'r', d} end
            w.steps[#w.steps + 1] = {'i', d}; if PICS.has(mlook, 'w' .. d) then w.steps[#w.steps + 1] = {'w', d} end
        end
        V.rwarm[id] = w
    end
    local s = w.steps[w.i]
    if s then
        local go = false
        if s[1] == 'r' then
            DRESSED.rider_pic(plook, s[2])
            local p = DRESSED.rider_ready(plook, s[2])
            if p then w.files[#w.files + 1] = p; go = true end
        elseif not PICS.has(mlook, s[1] .. s[2]) then go = true
        else
            local fr = PICS.frames(mlook, s[1] .. s[2])
            if fr then for _, p in ipairs(fr) do w.files[#w.files + 1] = p end; go = true
            elseif not DRESSED.mine(mlook) then go = true end
        end
        w.tries = w.tries + 1
        if go or w.tries > 300 then w.i, w.tries = w.i + 1, 0 end
    end
    for _, p in ipairs(w.files) do
        if not V.loaded[p] then
            still(key .. 'ld', nil, x, y, 2, 1, now, p)
            if VEIL.seen then VEIL.seen[p] = VEIL.seen[p] or now end
            break
        end
    end
end
function V.ride(m, key, x, y, size, now)
    local sc = V.scene(m)
    local look = (not sc or sc < 2000) and V.mount_look(m)
    if look == false and not sc then return false end
    if sc and not (DRESSED.ride and DRESSED.ride()) then sc = nil; if not look then return false end end
    if not look and not sc then                               -- a chocobo: there's no model of one to draw yet, so the chocobo badge
        local _, dir = stride(key, m.x, m.y, m.facing, now)
        local ok = still(key .. 'c', nil, x, y - size * 0.15, size * 0.85, nil, now, windower.addon_path .. 'img/m_choc.png')
        V.rider(m, key, x, y - size * 0.15, size * 0.85, dir, now)
        return ok or false
    end
    local walks, dir, pace = stride(key, m.x, m.y, m.facing, now)
    local both = sc and DRESSED.scene(sc, DRESSED.person(m)) or look and DRESSED.with_rider and DRESSED.with_rider(look, DRESSED.person(m)) or nil
    if sc and sc >= 2000 and not both then return false end
    if both then                                   -- the mount and you on it, drawn together as the game does: you sat on its back, both at their own sizes
        local sz = size * 1.5                      -- (one picture with both in it: bigger, so you on it can be made out)
        local cy = y - sz * 0.3
        local across, ox, oy = nil, nil, nil
        if DRESSED.room then across, ox, oy = DRESSED.room(both, dir) end
        if across then                             -- as the game has it: you a little bigger than on foot, the mount to match, the spot you're on under it. The biggest ones a good deal smaller than that, or they'd fill the map
            local on_foot = sc and sc >= 2000      -- (on a chair or fishing: exactly as big as on foot)
            local big_ = across * (on_foot and 0.91 or 1.05) / (DRESSED.TALL[m.race] or 1.78)
            sz = size * max(on_foot and 0.9 or 1.5, big_ <= 2 and big_ or 2 + (big_ - 2) * 0.28) * (on_foot and 100 or set.ridesize or 100) / 100
            sz = floor(sz + 0.5)
            x, cy = x - ox * sz, y + size * 0.14 - oy * sz
        end
        local kind = (walks and PICS.has(both, 'w0') and 'w' or 'i') .. dir
        if not PICS.has(both, kind) then kind = 'f' end
        local shown = film(key .. 'r' .. kind, both, x, cy, sz, now, kind, walks and pace)
            or V.turned_still(key .. 'r', both, dir, x, cy, sz, now) or false
        V.ride_warm(both, nil, key, x, cy, now)
        if shown or across and DRESSED.turned(both, dir) then return true end      -- (being loaded: nothing for a moment. Can't be drawn: the mount and you apart, as before)
    end
    if not look or look == nil then return false end
    local rs = size * 1.1                          -- (you on it: as big as before)
    size = rs * 0.8                                -- (the mount a little smaller than you'd think, so you on it don't look tiny)
    local cy = y - size * 0.2
    V.rider(m, key, x, cy, size, dir, now, look == 'x86' and 0.34, rs * 0.75)      -- (on its own layer, above the mount's, whichever is drawn first)
    local kind = (walks and PICS.has(look, 'w0') and 'w' or 'i') .. dir
    if not PICS.has(look, kind) then kind = 'f' end
    local shown = film(key .. 'r' .. kind, look, x, cy, size, now, kind, walks and pace)
        or V.turned_still(key .. 'r', look, dir, x, cy, size, now) or still(key .. 'r', look, x, cy, size, nil, now) or false
    if not both then V.ride_warm(look, DRESSED.person(m), key, x, cy, now) end      -- (the other ways after: the way it faces now comes first)
    return shown
end
function V.wear(m, key, x, y, size, now)
    if not set.wear or type(m) ~= 'table' or not m.x then return false end
    local md = type(m.models) == 'table' and m.models or {}
    local one = md[1] and (tonumber(md[2]) or 0) == 0 and (tonumber(md[3]) or 0) == 0      -- one model and no gear: a monster's or NPC's body
    if one then return V.body(m, key, x, y, size, now) end      -- turned into a monster or NPC (DressUpPlus): that body, and no mount
    if (m.status == 5 or m.status == 85 or V.ROD[m.status] or (m.status or 0) >= 63 and m.status <= 75) and V.ride(m, key, x, y, size, now) then return true end
    local look = DRESSED.person(m)
    if not look then return false end
    local walks, dir, pace = stride(key, m.x, m.y, m.facing, now)
    local cy = y - size * 0.3                      -- (the picture's middle, so the feet are on the spot)
    if walks and m.status ~= 1 and film(key .. 'w' .. dir, look, x, cy, size, now, 'w' .. dir, pace) then
        if DRESSED.warm and (V.warm_at or 0) ~= now then V.warm_at = now; DRESSED.warm(look) end
        V.preload(look, key, x, cy, now)
        return true
    end      -- (one film per way: turning while running shows at once; the other ways get drawn a bit each time)
    local p = DRESSED.person_pic(look, dir, m.status == 1)
    if p and DRESSED.warm and (V.warm_at or 0) ~= now then V.warm_at = now; DRESSED.warm(look) end      -- (the other ways, a bit each time)
    V.preload(look, key, x, cy, now)
    return p and still(key, nil, x, cy, size, nil, now, p) or false
end
-- while a drawn monster's or mount's moving pictures for that way aren't ready: it standing, turned the right way (or the last way
-- it was shown, until that one's drawn), instead of one facing you
V.turned_at = {}
function V.turned_still(slot, look, dir, x, y, size, now)
    if not (DRESSED.mine(look) and DRESSED.turned) then return false end
    local p = DRESSED.turned(look, dir) or V.turned_at[slot]
    if not p then return false end
    V.turned_at[slot] = p
    return still(slot, nil, x, y, size, nil, now, p)
end
-- someone wearing a monster's or NPC's body (one model, no gear): drawn as that monster, turned the way they face, walking while
-- they move. On a mount too, as DressUpPlus shows it: just the body, no mount
function V.body(m, key, x, y, size, now)
    if type(m.models) ~= 'table' or not m.models[1] or (tonumber(m.models[2]) or 0) > 0 then return false end
    local look = PICS.look('', m.models)
    if not look then return false end
    local walks, dir, pace = stride(key, m.x, m.y, m.facing, now)
    local cy = y - size * 0.3
    local kind = (walks and PICS.has(look, 'w0') and 'w' or 'i') .. dir
    if not PICS.has(look, kind) then kind = 'f' end
    if film(key .. 'm' .. kind, look, x, cy, size, now, kind, walks and pace) then return true end
    if V.turned_still(key .. 'm', look, dir, x, cy, size, now) then return true end
    return still(key .. 'm', look, x, cy, size, nil, now) or false
end
-- once someone's pictures are all drawn, each is shown once, too small to see, so the game has it loaded: then turning shows the
-- new way at once instead of hiding the model a moment while the picture loads
function V.preload(look, key, x, y, now)
    local all = DRESSED.warmed and DRESSED.warmed(look)
    if not all or (V.preload_at or 0) == now then return end
    V.preload_at = now
    V.preload_n = V.preload_n or {}
    local i = V.preload_n[look] or 1
    while all[i] and V.loaded[all[i]] do i = i + 1 end
    V.preload_n[look] = i
    if all[i] then still(key .. 'ld', nil, x, y, 2, 1, now, all[i]) end
end
local function tidy(now)                           -- what wasn't drawn this time
    for _, m in pairs(MONS) do if m.seen ~= now then off(ui.mons[m.n]) end end
    for k, m in pairs(MONS) do if now - m.seen > 3 then MONS[k] = nil end end
    for k, g in pairs(GOING) do if now - g.seen > 3 then GOING[k] = nil; ACT['m' .. k] = nil end end
    for k, f in pairs(FILMS) do
        if f.seen ~= now then
            for _, o in ipairs(f.pics) do off(o) end
            if now - f.seen > 3 then end_film(k) end
        end
    end
end

-- The list under the big map: every kind of monster on it, with its picture moving, its name and IDs. NMs first
-- an item's picture; a new one is all but invisible for a moment, while it loads
local shown_at = {}
function V.item_pic(pic, e, x, y, size, now)
    local p = DROPS.icon(e.id, now)
    if not p then return end
    shown_at[e.id] = shown_at[e.id] or now
    pic('loot', p, x, y, size, nil, now - shown_at[e.id] < 0.15 and 1 or 255)
end
-- The loot sheet: everything the monster the mouse is on in the list may drop, above its card
function V.loot_sheet(now)
    local c
    if big and geo.lh > 0 and not V.menu_open then
        for _, q in ipairs(geo.cells) do if q.loot and mouse.x >= q.x and mouse.x < q.x + q.w and mouse.y >= q.y and mouse.y < q.y + q.h then c = q end end
    end
    local S, I, W = ui.sheet, ui.sicons, ui.swords
    if not c then
        if S[3].on then for _, l in ipairs({S, I, W}) do for _, o in ipairs(l) do off(o) end end end
        return
    end
    local T = THEMES.list[set.theme] or THEMES.list.slate
    local bd, bg = T.border or {150, 150, 150, 255, 1}, T.bg
    local rows = max(3, min(14, floor((geo.ly - geo.my - 70) / 27)))
    local cols = min(#c.loot > rows and 2 or 1, max(1, floor((geo.ms - 10) / 320)))
    local n = min(#c.loot, rows * cols, 40)
    local left = #c.loot - n
    if cols == 2 then rows = math.ceil(n / 2) else rows = n end
    local ids = {}
    for j = 2, min(#c.all, 9) do ids[#ids + 1] = ('%03X'):format(c.all[j].i) end
    local head = 44 + (#ids > 0 and 15 or 0)
    local w, h = 320 * cols, head + rows * 27 + (left > 0 and 18 or 4)
    local x, y = max(geo.mx, min(geo.mx + geo.ms - w, c.x)), geo.ly - h - 5
    for i, s in ipairs({{3, 0, 0, 0}, {2, bd[1], bd[2], bd[3]}, {0, bg[1], bg[2], bg[3]}}) do
        tint(S[i], 255, s[2], s[3], s[4]); put(S[i], x - s[1], y - s[1], w + s[1] * 2, h + s[1] * 2)
    end
    local k = 0
    local function say(s, sx, sy, size, col)
        k = k + 1; W[k] = W[k] or new_text(true)
        write(W[k], s, sx, sy, size, col[1], col[2], col[3])
    end
    say(c.name .. (c.cat == 'nm' and '  (NM)' or c.cat == 'aggro' and '  (aggressive)' or ''), x + 8, y + 5, 11, COL[c.cat] or {255, 255, 255})
    say('Loot, with estimated chances before Treasure Hunter', x + 8, y + 24, 8, {190, 190, 190})
    if #ids > 0 then say('Also here: ' .. table.concat(ids, ', ') .. (#c.all > 9 and ' +' .. #c.all - 9 or ''), x + 8, y + 38, 8, {190, 190, 190}) end
    for i = 1, n do
        local e = c.loot[i]
        local ex, ey = x + floor((i - 1) / rows) * 320 + 8, y + head + (i - 1) % rows * 27
        local p = DROPS.icon(e.id, now)
        if p then
            shown_at[e.id] = shown_at[e.id] or now
            skin(I[i], p); tint(I[i], now - shown_at[e.id] < 0.15 and 1 or 255, 255, 255, 255); put(I[i], ex, ey, 24, 24)
        else off(I[i]) end
        local s = e.name .. (e.n > 1 and '  x' .. e.n or '')
        say(#s > 24 and s:sub(1, 23) .. '..' or s, ex + 30, ey + 4, 9, {240, 240, 240})
        say(e.word, ex + 198, ey + 5, 8, e.color)
    end
    if left > 0 then say(('and %d more'):format(left), x + 8, y + h - 17, 8, {190, 190, 190}) end
    for i = n + 1, #I do off(I[i]) end
    for i = k + 1, #W do off(W[i]) end
    for _, o in ipairs(ui.names) do                -- no map words through it
        if o.on and o.x < x + w and o.x + #o.s * o.size * 0.72 > x and o.y < y + h and o.y + o.size * 1.8 > y then off(o) end
    end
end
local CW = 212
local CARD = {mob = {214, 188, 138}, aggro = {226, 176, 122}, nm = {240, 208, 120}}
local function draw_legend(now, all, pic)
    local kinds, list = {}, {}
    for _, e in ipairs(all) do
        local q = kinds[e.name]
        if not q then q = {name = e.name, cat = e.cat, look = e.look, all = {}, d = e.d}; kinds[e.name] = q; list[#list + 1] = q end
        q.all[#q.all + 1] = e; q.look = q.look or e.look; q.d = min(q.d, e.d)
    end
    local cols, rows = max(1, floor(geo.ms / CW)), floor(geo.lh / 70)
    local room = cols * rows
    local more = #list - room
    if more > 0 then                               -- no room for all of them: the nearest
        table.sort(list, function(a, b) if (a.cat == 'nm') ~= (b.cat == 'nm') then return a.cat == 'nm' end return a.d < b.d end)
        for i = #list, room + 1, -1 do list[i] = nil end
    end
    local RANK = {nm = 1, aggro = 2}
    table.sort(list, function(a, b) local p, q = RANK[a.cat] or 3, RANK[b.cat] or 3; if p ~= q then return p < q end return a.name < b.name end)
    local w = geo.ms / cols
    geo.cells = {}
    for i, q in ipairs(list) do
        V.who = 'l' .. q.name
        local x, y = geo.mx + (i - 1) % cols * w, geo.ly + floor((i - 1) / cols) * 70
        pic('cards', nil, x + 34, y + 34, 66, CARD[q.cat] or CARD.mob)        -- map-coloured, so dark ones stand out too
        if q.look and not film('l' .. i, q.look, x + 34, y + 34, 64, now) then still('l' .. i, q.look, x + 34, y + 34, 64, 255, now) end
        table.sort(q.all, function(a, b) return a.d < b.d end)
        local e = q.all[1]
        local T = ui.legend
        for j = 1, #list * 3 do T[j] = T[j] or new_text(true) end
        local many = #q.all > 1 and '  x' .. #q.all or ''
        local fit = 20
        local c = COL[q.cat]
        local on = mouse.x >= x and mouse.x < x + w and mouse.y >= y and mouse.y < y + 70
        write(T[i * 2 - 1], (#q.name > fit and q.name:sub(1, fit - 2) .. '..' or q.name), x + 70, y + 8, 10, on and 255 or c[1], on and 255 or c[2], on and 255 or c[3])
        local ids, left = {}, #q.all - 1
        for j = 2, min(#q.all, 4) do ids[#ids + 1] = ('%03X'):format(q.all[j].i); left = left - 1 end
        local loot = set.loot and DROPS.list(V.zone, q.name)
        if loot then                               -- its loot instead of the other IDs (those are on the sheet)
            write(T[i * 2], ('%d (%03X)'):format(e.id, e.i) .. many, x + 70, y + 25, 8, 225, 225, 225)
            local fits = max(1, floor((w - 74) / 26))
            if #loot > fits then fits = max(1, floor((w - 74 - 22) / 26)) end
            for j = 1, min(#loot, fits) do V.item_pic(pic, loot[j], x + 82 + (j - 1) * 26, y + 54, 24, now) end
            local n = #list * 2 + i                -- how many more there are
            T[n] = T[n] or new_text(true)
            if #loot > fits then write(T[n], '+' .. #loot - fits, x + 72 + fits * 26, y + 48, 8, 255, 225, 130) else off(T[n]) end
        else off(T[#list * 2 + i])
        write(T[i * 2], ('%d (%03X)'):format(e.id, e.i) .. many .. (#ids > 0 and '\nand ' .. table.concat(ids, ', ') .. (left > 0 and ' +' .. left or '') or q.cat == 'nm' and '\nNotorious' or q.cat == 'aggro' and '\nAggressive' or ''),
            x + 70, y + 27, 8, 225, 225, 225)
        end
        geo.cells[i] = {x = x, y = y, w = w, h = 70, name = q.name, i = e.i, on = on, loot = loot, all = q.all, cat = q.cat}
    end
    if #list == 0 then
        ui.legend[1] = ui.legend[1] or new_text(true)
        write(ui.legend[1], 'No monsters near you on this map', geo.mx + 6, geo.ly + 8, 10, 200, 200, 200)
    end
    for i = max(#list * 3, #list == 0 and 1 or 0) + 1, #ui.legend do off(ui.legend[i]) end
    return more
end

function V.draw_marks(now, k, yalm, pic, hit)
    local q = k * max(0.6, min(1.15, 0.45 + yalm * 0.25))      -- (smaller with the whole zone in view)
    for n, p in ipairs(V.marks) do
        local M = V.MARK[p.kind]
        if p.rec and p.rec == V.rec and set[M[1]] and not p.twin and not (p.kind == 'port' and V.portals_printed()) and not (p.kind == 'dead' and V.dead_blocked(p)) then
            local x, y, on = screen(to_px(V.rec, p.x, p.y))
            local s = floor(M[2] * ((p.kind == 'qm' or p.kind == 'port' or p.kind == 'clam') and max(q, k * 0.95) or q) + 0.5)
            if on and x - s * 0.5 >= geo.mx and x + s * 0.5 <= geo.mx + geo.ms and y - s * 0.5 >= geo.my and y + s * 0.5 <= geo.my + geo.ms then
                V.who = 'k' .. n
                local item = p.item and DROPS.icon(p.item, now)
                if item then
                    pic('poi', IMG .. 'm_disc.png', x, y, s)
                    pic('poi', item, x, y, floor(s * 0.82 + 0.5))
                    if p.kind == 'qm' then pic('poi', IMG .. 'qm.png', x + s * 0.4, y - s * 0.36, floor(s * 0.55 + 0.5)) end
                elseif p.kind == 'fish' then pic('poi', IMG .. 'm_disc.png', x, y, s)      -- (its rod's icon is on the way)
                elseif not V.moving_mark(p, x, y, s, pic) then pic('poi', IMG .. (p.kind == 'qm' and 'qm' or 'm_' .. (p.kind == 'guild' and 'shop' or p.kind)) .. '.png', x, y, s) end
                hit(x, y, p.label .. V.moving_tip(p))
            end
        end
    end
    V.who = nil
end
function V.draw_places(now, k, lfs, yalm, pic, hit, label)       -- home points, guides, exits and so on
if true then
    local badge = (big and 20 or 15) * k * set.placesize / 100
    local most = badge * 2.8                       -- (the crystals, books and so on don't grow past this, however far in you zoom)
    for n, p in ipairs(places) do
        V.who = 'o' .. n
        local it = set.i_places == 'itself' and THINGS[p.kind]
        if it and p.label and (p.label:find('Fount') or p.label:find('Shattered')) then it = p.label:find('Shattered') and {'broken', 2} or nil
        elseif it and p.kind == 'tp' and p.label and p.label:find('Conflux') then it = {'1_240_111', 2} end
        -- Remapster's maps have some of these printed on them. Ours goes exactly over it, as big as it is, on a patch of the map's own
        -- colour; where the printed one isn't always in the same spot, only that one shows
        local print = it and V.S and V.S.name:find('Remapster') and PRINTED[p.kind]
        if print == false and (p.kind ~= 'tp' or p.label:find('Telepoint')) then it = nil end
        local s = it and floor(min(most, V.want({}) * 0.85 * set.placesize / 100 * max(0.55, min(1, 0.4 + yalm * 0.3))) + 0.5) or badge       -- (smaller with the whole zone in view)
        local art = set.i_places ~= 'badge' and (p.kind == 'ah' and 'm_ah' or p.kind == 'tp' and p.label and not (p.label:find('Telepoint') or p.label:find('Conflux')) and 'm_port') or nil
        if art then
            it, s = nil, floor(badge * 1.15 + 0.5)
            print = nil
            if p.kind == 'ah' and V.S and V.S.name:find('Remapster') or p.kind == 'tp' and V.portals_printed() then print = false end      -- (its maps have a gavel there, and portals)
        end
        local at = V.print_of(p)
        if at and (set.printed or not it) or not at and not it and V.printed_new(p) then it, art, print, at = nil, nil, false, nil end       -- (only its name, with the mouse on it)
        local skip
        if p.kind == 'npc' then skip = not (set.special and set.npcs) else skip = not set.places end
        for _, a in ipairs((p.kind == 'npc' or p.kind == 'mog') and set.special and V.met[p.name or 'Moogle'] or {}) do       -- it's there: shown as itself
            if p.only or abs(a.x - p.x) < 8 and abs(a.y - p.y) < 8 then skip = true end
        end
        if p.kind == 'npc' then it = {p.look, 2}; s = floor(V.want({}) + 0.5) end
        if not skip and (at or (not p.rec and not p.ask) or (p.rec and p.rec == V.rec)) then
            local ux0, uy0 = to_px(V.rec, p.x, p.y)
            local x, y, on = screen(ux0, uy0)
            if at then                             -- right where it's printed
                local u = geo.ms / (V.n * V.U)
                x, y, on = screen(ux0 + at.x, uy0 + at.y)
                s = floor(min(most, max(s, V.PRINT_TALL[p.kind] * 0.85 * u * set.placesize / 100)) + 0.5)
            end
            if print == false and not it then
                if on then hit(x, y, p.label) end
                on = false
            elseif print and on then
                local u = geo.ms / (V.n * V.U)         -- screen pixels per map unit
                local ux, uy = to_px(V.rec, p.x, p.y)
                p.tones = p.tones or {}
                p.tones[V.S] = p.tones[V.S] or DAT.tone(V.S, ux, uy + print[1], print[2] * 0.75, print[3] * 0.75)
                local w, h = print[2] * u * 1.35, print[3] * u * 1.35
                y = y + print[1] * u
                s = min(most, max(s * 0.8, print[4] * u * set.placesize / 100))
                if x - w / 2 >= geo.mx and x + w / 2 <= geo.mx + geo.ms and y - h / 2 >= geo.my and y + h / 2 <= geo.my + geo.ms then pic('poi', IMG .. 'patch.png', x + (print[5] or 0) * u, y, w, p.tones[V.S], 255, h) end
            end
            if on and x - s * 0.35 >= geo.mx and x + s * 0.35 <= geo.mx + geo.ms and y - s * 0.5 >= geo.my and y + s * 0.6 <= geo.my + geo.ms then
                if it and V.thing('p' .. n, it[1], x, y, s, it[2], now, true) then
                elseif p.kind == 'npc' then
                elseif art then pic('poi', IMG .. art .. '.png', x, y, s)
                elseif GAME_ART[p.kind] and set.i_places ~= 'badge' then pic('poi', IMG .. 'g_' .. p.kind .. '.png', x, y, badge * 1.35)
                else pic('poi', IMG .. 'p_' .. p.kind .. '.png', x, y, badge, nil, 245) end
                hit(x, y, p.kind == 'exit' and (p.label == 'Exit' and 'Way out' or 'To ' .. p.label .. (big and V.exit_seen(p, x, y, s) and '\nClick: Show Its Map' or '')) or p.label)
                if big and p.kind == 'exit' and p.label ~= 'Exit' and yalm > 0.6 and not (V.S and V.S.painted) then      -- (painted maps have the names on them)
                    label(p.label, x + s * 0.55, y - lfs, {255, 225, 190}, lfs) end
            end
        end
    end
    V.who = nil
end
end

-- Crowds. A bunch of the same thing (Norg's moogles, a camp of crabs) is one model with a count; past the nearest few, a model
-- that's too close to another is a small arrow. NMs, your target, monsters fighting you or your party, special NPCs, pets and
-- trusts always keep theirs. Zoom in and the models come back, as there's room for them
-- outside the map's frame, on the side away from the screen's edge: two from the top corner down, two from the bottom one up
-- Abyssea: every NM of the zone where it usually is (the spawn list's spot), faint, under a silver crown. Once it's in sight
-- (or one of your windows has seen it) the real one takes over.
local NM_ZONES = {[15] = true, [45] = true, [132] = true, [215] = true, [216] = true, [217] = true, [218] = true, [253] = true, [254] = true}
-- Painted maps have next to no writing on them. What's there is in paintspots.lua, by map: the NMs (a small picture where each
-- usually is; pointing at it shows its name and how far around it can spawn), landmarks (a small dot or icon), and which map a
-- lettered coin leads to. From the LandSandBoat project and the Vana'diel Atlas; the radius is that of the spawn area's outline.
function V.paint_notes()
    if not (V.S and V.S.painted and V.rec) then return nil end
    if not V.PAINT then local ok, t = pcall(require, 'paintspots'); V.PAINT = ok and type(t) == 'table' and t or {} end
    local id = V.rec[2]
    local t = V.PAINT[id]
    if type(t) == 'string' then
        local n = {nms = {}, spots = {}}
        for kind, x, y, r, name, ids in t:gmatch('(%a)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^;]*);') do
            local e = {x = tonumber(x), y = tonumber(y), r = tonumber(r), name = name}
            if kind == 'n' then
                e.also = {}
                for i in ids:gmatch('%d+') do if not e.i then e.i = tonumber(i) else e.also[#e.also + 1] = tonumber(i) end end
                local all = {}                     -- several that pop on the same spot: one picture, all their names
                for w in name:gmatch('[^/]+') do all[#all + 1] = w end
                e.name = all[1]
                if #all > 1 then e.names = table.concat(all, ', ', 1, min(#all, 3)) .. (#all > 3 and ' +' .. #all - 3 or '') end
                e.look = PICS.look(e.name); n.nms[#n.nms + 1] = e
            else
                e.kind = kind
                local low = name:lower()
                for _, w in ipairs(V.SPOT_ICON) do if not e.icon and kind == 'p' and low:find(w[1]) then e.icon = w[2] end end
                n.spots[#n.spots + 1] = e
            end
        end
        V.PAINT[id] = n; t = n
    end
    return t
end
V.SPOT_ICON = {{'auction', 'm_ah'}, {'transporter', 'm_port'}, {'conflux', 'm_port'}, {'telepoint', 'm_port'}, {'weapons', 'm_shop'}, {'^armor', 'm_shop'}, {'^items', 'm_shop'}, {'market', 'm_shop'}, {'merchandise', 'm_shop'}, {'posbei', 'm_shop'},
    {'lever', 'm_lever'}, {'portcullis', 'm_door'}, {'gateway', 'm_door'}, {'gate$', 'm_door'}, {'gate #', 'm_door'}, {'gate of', 'm_door'}, {'entrance', 'm_door'}, {'adit', 'm_door'}, {'residence', 'm_door'}, {'bed &', 'm_door'}, {'travel agency', 'm_door'}}
-- (5.42) every other zone: from nmspots.lua (LandSandBoat's lists). NMs that share a spot are one picture, with all their names
function V.nm_all(out)
    if V.NMS == nil then local ok, t = pcall(require, 'nmspots'); V.NMS = ok and type(t) == 'table' and t or false end
    local s = V.NMS and V.NMS[V.zone] or ''
    out.qm = {}
    for i, x, y, z, r, pop, name in s:gmatch('n:(%d+):([^:]*):([^:]*):([^:]*):([^:]*):(%d):([^;]*);') do
        local e = {i = tonumber(i), name = name, x = tonumber(x), y = tonumber(y), z = tonumber(z), r = tonumber(r), pop = pop == '1'}
        local with
        for _, o in ipairs(out) do if abs(o.z - e.z) < 6 and (o.x - e.x) ^ 2 + (o.y - e.y) ^ 2 < (o.has[name] and 400 or 36) then with = o; break end end
        if with then
            with.also[#with.also + 1] = e.i
            if not with.has[name] then with.has[name] = true; with.all[#with.all + 1] = name end
            with.pop = with.pop and e.pop
        else e.also, e.all, e.has = {}, {name}, {[name] = true}; out[#out + 1] = e end
    end
    for _, e in ipairs(out) do
        e.look = PICS.look(e.name)
        if #e.all > 1 then e.names = table.concat(e.all, ', ', 1, min(#e.all, 4)) .. (#e.all > 4 and ' +' .. #e.all - 4 or '') end
    end
    for x, y, z, who_ in s:gmatch('q:([^:]*):([^:]*):([^:]*):([^;]*);') do
        local q = {x = tonumber(x), y = tonumber(y), z = tonumber(z), name = who_}
        for _, m in ipairs(V.marks) do if m.kind == 'qm' and abs(m.x - q.x) < 6 and abs(m.y - q.y) < 6 then q = nil; break end end      -- (there already, with what it takes)
        if q then out.qm[#out.qm + 1] = q end
    end
end
local nm_spots = {}
function V.nm_here(e)                              -- is it on the map shown? (asked once; not known: not shown on a zone of several maps)
    if #(TABLE[V.zone] or {}) < 2 then return true end
    return V.floor_of(e) == V.rec
end
function V.nm_spots()
    if nm_spots.zone ~= V.zone then
        nm_spots = {zone = V.zone}
        if NM_ZONES[V.zone or -1] and V.spawn_of then
            V.spawn_of(0, '')
            local list, wide = {}, {}
            if not V.PAINT then local ok, t = pcall(require, 'paintspots'); V.PAINT = ok and type(t) == 'table' and t or {} end
            for i, r in (V.PAINT['z' .. V.zone] or ''):gmatch('(%d+):(%d+)') do wide[tonumber(i)] = tonumber(r) end
            for i, e in pairs(V.spawn_at()) do
                if e.x and e.name and breed_of(e.name) == 'nm' then list[#list + 1] = {i = i, name = e.name, x = e.x, y = e.y, z = e.z, r = wide[i]} end
            end
            table.sort(list, function(a, b) return a.i < b.i end)
            for _, e in ipairs(list) do        -- one per spot (some NMs have a few indexes at the same place)
                local dup = false
                for _, o in ipairs(nm_spots) do if o.name == e.name and (o.x - e.x) ^ 2 + (o.y - e.y) ^ 2 < 400 then dup = true; o.also = o.also or {}; o.also[#o.also + 1] = e.i; break end end
                if not dup then e.look = PICS.look(e.name); nm_spots[#nm_spots + 1] = e end
            end
        elseif V.zone then V.nm_all(nm_spots) end
    end
    return nm_spots
end
-- how far around a spot the NM under the mouse can spawn: a circle, or a dotted one where part of it is off the map
function V.draw_area(pic, e, k, yalm)
    local x, y = screen(to_px(V.rec, e.x, e.y))
    local r = max(17 * k, (e.r or 0) * yalm)
    V.who = 'area'
    local whole = x - r >= geo.mx and x + r <= geo.mx + geo.ms and y - r >= geo.my and y + r <= geo.my + geo.ms
    for i = 0, whole and shape() ~= 'square' and 15 or -1 do whole = whole and on_shape(x + math.cos(i * pi / 8) * r, y + math.sin(i * pi / 8) * r, 0) end
    if whole then pic('area', IMG .. (r < 75 and 'area_1' or r < 190 and 'area_2' or 'area_3') .. '.png', x, y, floor(r * 2 + 0.5))
    else
        local n = max(16, min(POOL.area, floor(2 * pi * r / (9 * k))))
        for i = 0, n - 1 do
            local px, py = x + math.cos(i * 2 * pi / n) * r, y + math.sin(i * 2 * pi / n) * r
            if on_shape(px, py, 3 * k) then pic('area', IMG .. 'dot.png', px, py, 6 * k, COL.nm, 235) end
        end
    end
    V.who = nil
end
function V.draw_nm_spots(pic, hit, k, now, yalm, here)
    local paint = V.paint_notes()
    if not set.nmspots or not (paint or here) then V.nm_over = nil; return end
    local spots = paint and paint.nms or V.nm_spots()
    local all = not paint and spots.qm             -- (from nmspots.lua)
    if all and V.S and V.S.name == 'Map Pack' then V.nm_over = nil; return end       -- (its maps have them printed on already)
    for n, p in ipairs(all or {}) do               -- the ??? spots
        if V.nm_here(p) then
            local x, y, on = screen(to_px(V.rec, p.x, p.y))
            if on then
                V.who = 'nq' .. n
                pic('poi', IMG .. 'qm.png', x, y, (big and 17 or 14) * k)
                hit(x, y, '???' .. (p.name ~= '' and '\nPops ' .. p.name or ''))
            end
        end
    end
    V.who = nil
    if all then paint = paint or {} end            -- (as small, and as far apart, as on a painted map)
    if #spots == 0 then V.nm_over = nil; return end
    local seen = V.sightings and V.sightings(V.zone) or {}
    local hidden = V.hidden()
    local size = floor((paint and (big and 26 or 22) or 32) * k + 0.5)
    local show, found = {}, false
    for n, e in ipairs(spots) do
        local up = e.i and (V.live[e.i] or seen[e.i])
        for _, j in ipairs(e.also or {}) do up = up or V.live[j] or seen[j] end
        if not up and not hidden[e.name] and (not all or V.nm_here(e)) then
            local x, y, on = screen(to_px(V.rec, e.x, e.y))
            if on then show[#show + 1] = {e = e, x = x, y = y, n = n} end
        end
    end
    -- several at (nearly) the same spot: side by side, so each can be pointed at
    if paint then
        local gap = size * 0.85
        for _ = 1, 8 do
            local moved = false
            for i = 1, #show do for j = i + 1, #show do
                local a, b = show[i], show[j]
                local dx, dy = b.x - a.x, b.y - a.y
                local d = sqrt(dx * dx + dy * dy)
                if d < gap then
                    if d < 0.5 then dx, dy, d = math.cos(j * 2.4), math.sin(j * 2.4), 1 end
                    local q = (gap - min(d, gap)) / 2 / d + 0.01
                    a.x, a.y, b.x, b.y = a.x - dx * q, a.y - dy * q, b.x + dx * q, b.y + dy * q
                    moved = true
                end
            end end
            if not moved then break end
        end
    end
    for _, w in ipairs(show) do
        local e, x, y = w.e, floor(w.x + 0.5), floor(w.y + 0.5)
        if on_shape(x, y, 0) then
            if V.nm_over == e then found = true; V.draw_area(pic, e, k, yalm) end
            V.who = 'nms' .. w.n .. (e.i or '')
            local p = e.look and (PICS.still(e.look, size) or PICS.first(e.look))
            if p and still(V.who, e.look, x, y, size, paint and 255 or 215, now, p) then pic('crown', IMG .. 'm_crown2.png', x, y - size * 0.5, (paint and 9 or 10) * k, nil, paint and 235 or 190)
            else pic('crown', IMG .. 'm_crown2.png', x, y, 17 * k) end      -- (no picture of it: just its crown)
            hit(x, y, (e.names or e.name) .. ((e.r or 0) > 0 and ('\nNM: Spawns Within About %d Yalms'):format(max(5, floor(e.r / 5 + 0.5) * 5)) or e.pop and (e.names and '\nNMs: Popped Here' or '\nNM: Popped Here') or paint and (e.names and '\nNMs: Appear On This Spot' or '\nNM: Appears On This Spot') or '\nNM: where it usually is'), e.i, e.name)
            V.hits[#V.hits].nm = e
        end
    end
    if not found then V.nm_over = nil end
    V.who = nil
end
function V.draw_spots(pic, hit, k)                 -- a painted map's landmarks, and where its lettered coins lead
    local paint = V.paint_notes()
    if not paint then return end
    for n, p in ipairs(paint.spots) do
        local x, y, on = screen(to_px(V.rec, p.x, p.y))
        if on and (p.kind == 'l' or set.places) then
            V.who = 'v' .. n
            if p.kind == 'e' then pic('poi', IMG .. 'p_exit.png', x, y, (big and 20 or 15) * k, nil, 245)
            elseif p.icon then pic('poi', IMG .. p.icon .. '.png', x, y, (big and 18 or 15) * k)
            elseif p.kind == 'p' then pic('poi', IMG .. 'dot.png', x, y, (big and 10 or 8) * k, {255, 214, 110}, 235) end
            hit(x, y, p.kind == 'e' and 'To ' .. p.name or p.name)
        end
    end
    V.who = nil
end
-- Edge markers (small map): a teleport, home point or survival guide, the ??? (Limbus), your party and your target, when off
-- the map but within 150 yalms: its icon on the map's edge where the line from you to it leaves the map, an arrow pointing to
-- it and how far. Fainter further away; one per direction (the nearest, with a count). Hover for the name, click for the way there
V.EDGE_FAR, V.edge_spots = 150, {}
V.EDGE_ICON = {port = 'm_port', tp = 'm_port', hp = 'g_hp', sg = 'g_sg', qm = 'qm', exit = 'p_exit', bcnm = 'm_bcnm'}
V.EXIT_NPC = {['Radiant Aureole'] = true}         -- Limbus's way out: shown as a door, not a green square
-- the way into a battlefield (BCNM): shown as crossed swords, with an edge marker (names as LandSandBoat has them)
V.BATTLE_NPC = {}
for n in ('Burning Circle|Shimmering Circle|Memento Circle|Moon Spiral|Spatial Displacement|Unstable Displacement|Transcendental Radiance|Hut Door|Airship Door|Wind Pillar|Fire Protocrystal|Ice Protocrystal|Wind Protocrystal|Earth Protocrystal|Lightning Protocrystal|Water Protocrystal'):gmatch('[^|]+') do V.BATTLE_NPC[n] = true end
function V.battle_npc(name)
    if not name or name == '' then return false end
    local n = name:gsub('_', ' '):gsub(' %d+$', '')
    return V.BATTLE_NPC[n] or false
end
function V.dead_blocked(p)                         -- a dead end that's really a way out (a zone line, a home point...) isn't one
    if p.blocked == nil then
        p.blocked = false
        for _, q in ipairs(places) do
            if (q.kind == 'exit' or q.kind == 'hp' or q.kind == 'tp' or q.kind == 'sg') and (q.x - p.x) ^ 2 + (q.y - p.y) ^ 2 < 15 ^ 2 then p.blocked = true end
        end
        for _, q in ipairs(V.marks) do
            if q ~= p and q.kind ~= 'dead' and (q.x - p.x) ^ 2 + (q.y - p.y) ^ 2 < 12 ^ 2 then p.blocked = true end
        end
    end
    if not p.blocked then                          -- (or the way into a battlefield, seen there now)
        for _, a in ipairs(around) do
            if V.battle_npc(a.name) and a.x and (a.x - p.x) ^ 2 + (a.y - p.y) ^ 2 < 15 ^ 2 then return true end
        end
    end
    return p.blocked
end
function V.exit_npc(name) return (V.zone == 37 or V.zone == 38) and V.EXIT_NPC[name] end
V.PORTAL_NPC = {['Matter Diffusion Module'] = true}  -- Limbus's way up to the next floor
function V.portal_npc(name, x, y)                   -- (not the one by the entrance, which is already a swirl)
    if not ((V.zone == 37 or V.zone == 38) and V.PORTAL_NPC[name]) then return false end
    for _, p in ipairs(V.marks or {}) do
        if p.kind == 'port' and x and (p.x - x) ^ 2 + (p.y - y) ^ 2 < 144 then return false end
    end
    return true
end
V.EDGE_COL = {port = {255, 215, 120}, tp = {255, 215, 120}, hp = {150, 220, 255}, sg = {255, 215, 120}, qm = {255, 235, 120}, exit = {255, 130, 110}, bcnm = {240, 110, 80}, target = {255, 90, 80}}
function V.edge_gather(me, now)                    -- what could have a marker: a few times a second
    local l, rs = {}, TABLE[V.zone or -1] or {}
    local multi = #rs > 1
    local function here(x, y, z) return not multi or rec_at(V.zone, x, y, z) == V.rec end
    local function near(x, y) return (x - me.x) ^ 2 + (y - me.y) ^ 2 <= V.EDGE_FAR ^ 2 end
    for _, list in ipairs({places, V.marks}) do
        for _, p in ipairs(list) do
            if V.EDGE_ICON[p.kind] and p.kind ~= 'qm' and near(p.x, p.y) and ((not p.rec and not p.ask) or p.rec == V.rec) then
                l[#l + 1] = {x = p.x, y = p.y, kind = p.kind, name = p.label or p.name or 'Teleport'}
            end
        end
    end
    local party = windower.ffxi.get_party() or {}
    for _, key in ipairs({'p1', 'p2', 'p3', 'p4', 'p5', 'a10', 'a11', 'a12', 'a13', 'a14', 'a15', 'a20', 'a21', 'a22', 'a23', 'a24', 'a25'}) do
        local m = party[key] and party[key].mob
        if m and m.x and near(m.x, m.y) and here(m.x, m.y, m.z) then l[#l + 1] = {i = m.index, kind = 'party', name = party[key].name} end
    end
    local limbus = V.zone == 37 or V.zone == 38      -- the way into a battlefield; in Limbus the ??? and the way out
    for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
        if type(m) == 'table' and m.index and m.x and m.name and m.valid_target ~= false and near(m.x, m.y) then
            local kind = V.battle_npc(m.name) and 'bcnm' or limbus and (m.name == '???' and 'qm' or V.EXIT_NPC[m.name] and 'exit' or V.portal_npc(m.name, m.x, m.y) and 'port')
            if kind and here(m.x, m.y, m.z) then
                l[#l + 1] = {i = m.index, kind = kind, name = kind == 'bcnm' and 'Battlefield Entrance (' .. m.name:gsub('_', ' ') .. ')'
                    or kind == 'exit' and 'Exit (' .. m.name .. ')' or kind == 'port' and 'Portal Up' or '???'}
            end
        end
    end
    V.edge_list, V.edge_t = l, now
end
function V.draw_edges(pic, hit, label, k, now, me)
    V.edge_spots = {}
    if big or not set.edges or not me or not geo or not V.rec then return end
    if not V.edge_list or now - (V.edge_t or 0) > 0.3 or V.edge_zone ~= V.zone then V.edge_zone = V.zone; V.edge_gather(me, now) end
    local mx, my, inside = screen(to_px(V.rec, me.x, me.y))
    if not inside then return end
    local list = {}
    for _, e in ipairs(V.edge_list) do list[#list + 1] = e end
    local t = windower.ffxi.get_mob_by_target('t')
    if t and t.x and t.index ~= me.index and t.hpp and t.hpp > 0 then list[#list + 1] = {i = t.index, kind = 'target', name = t.name} end
    local cand, size = {}, max(14, floor(17 * k + 0.5))
    for _, e in ipairs(list) do
        local x, y = e.x, e.y
        if e.i then local m = windower.ffxi.get_mob_by_index(e.i); if m and m.x then x, y = m.x, m.y else x = nil end end
        if x then
            local d = sqrt((x - me.x) ^ 2 + (y - me.y) ^ 2)
            local sx, sy = screen(to_px(V.rec, x, y))
            if d <= V.EDGE_FAR and not on_shape(sx, sy, size * 0.6) and (sx - mx) ^ 2 + (sy - my) ^ 2 > 1 then
                cand[#cand + 1] = {e = e, d = d, sx = sx, sy = sy, ang = math.atan2(sy - my, sx - mx)}
            end
        end
    end
    table.sort(cand, function(a, b) return a.d < b.d end)
    local taken = {}
    for _, c in ipairs(cand) do                    -- one per direction: the nearest, with how many more that way
        local way = floor(c.ang / (2 * pi) * 16 + 0.5) % 16
        if taken[way] then taken[way].more = (taken[way].more or 0) + 1 else taken[way] = c; c.first = true end
    end
    for _, c in ipairs(cand) do
        if c.first then
            local dx, dy = c.sx - mx, c.sy - my
            local key = floor(c.ang * 100 + 0.5) .. ':' .. size .. ':' .. floor(mx / 3) .. ':' .. floor(my / 3) .. ':' .. geo.mx .. ':' .. geo.my .. ':' .. shape()
            V.edge_cut = V.edge_cut or {}
            local lo = V.edge_cut[key]
            if not lo then                         -- how far along the line from you it can go and still be on the map, clear of its edge
                local hi = 1
                lo = 0
                for _ = 1, 9 do local m = (lo + hi) / 2; if on_shape(mx + dx * m, my + dy * m, size * 1.3) then lo = m else hi = m end end      -- (room for the arrow beyond it)
                lo = lo * sqrt(dx * dx + dy * dy)     -- (kept as a distance in pixels, so it holds while the thing moves along that line)
                V.edge_n = (V.edge_n or 0) + 1
                if V.edge_n > 400 then V.edge_cut, V.edge_n = {}, 0 end
                V.edge_cut[key] = lo
            end
            local len = sqrt(dx * dx + dy * dy)
            local ex, ey = floor(mx + dx / len * lo + 0.5), floor(my + dy / len * lo + 0.5)
            local a = c.d <= 100 and 255 or floor(255 - (c.d - 100) / 50 * 145)
            local kind = c.e.kind
            local col = kind == 'party' and (COL.party or {120, 200, 255}) or V.EDGE_COL[kind] or {255, 215, 120}
            V.who = 'edge' .. kind .. (c.e.i or (c.e.x .. ',' .. c.e.y))
            pic('edge', IMG .. ('arr_%02d.png'):format(floor(c.ang / (2 * pi) * 36 + 0.5) % 36), ex, ey, floor(size * 2.5 + 0.5), col, a)     -- (the arrow, on its outer side)
            if V.EDGE_ICON[kind] then pic('edge', IMG .. V.EDGE_ICON[kind] .. '.png', ex, ey, floor(size * (kind == 'hp' and 0.9 or 1) + 0.5), nil, a)
            else pic('edge', IMG .. 'dot.png', ex, ey, floor(size * 0.7 + 0.5), col, a) end
            local txt = ('%dy'):format(floor(c.d + 0.5)) .. (c.more and ('  +' .. c.more) or '')
            local fs = max(7, floor(size * 0.5))         -- the distance on its inner side, towards you, so it stays on the map
            local ux, uy = dx / len, dy / len
            local lx, ly = ex - ux * size * 1.2, ey - uy * size * 1.05
            label(txt, floor(lx - #txt * fs * 0.3 + 0.5), floor(ly - fs * 0.65 + 0.5), {255, 238, 200}, fs, true)
            hit(ex, ey, ('%s\n%d yalms that way%s\nClick: the way there'):format(c.e.name or '', floor(c.d + 0.5), c.more and (', and ' .. c.more .. ' more') or ''))
            V.edge_spots[#V.edge_spots + 1] = {x = ex, y = ey, r = size * 0.7, e = c.e}
        end
    end
    V.who = nil
end
function V.edge_click(t, x, y)
    for _, s in ipairs(V.edge_spots) do
        if (x - s.x) ^ 2 + (y - s.y) ^ 2 <= s.r * s.r then
            if t == 1 then
                local e, ex, ey, ez = s.e, s.e.x, s.e.y, nil
                if e.i then local m = windower.ffxi.get_mob_by_index(e.i); if m then ex, ey, ez = m.x, m.y, m.z end end
                if ex and V.route_to then pcall(windower.play_sound, windower.addon_path .. 'sounds/click.wav'); V.route_to(ex, ey, ez, e.name) end
            end
            return t == 1 or t == 2
        end
    end
end
function V.draw_chips(pic, hit, label, k, now)
    V.geo_now = geo
    V.chip_spots = {}
    if #V.chips == 0 or not geo then return end
    local sw = windower.get_windower_settings().ui_x_res
    local c = max(24, 30 * k)
    -- a column down the map's left side, level with its middle (the right side if the map is against the screen's left edge)
    local left = geo.mx - c - 6 >= 0
    local x = left and geo.mx - c / 2 - 6 or geo.mx + geo.ms + c / 2 + 6
    local y0 = geo.my + geo.ms / 2 - (#V.chips * c + (#V.chips - 1) * 5) / 2 + c / 2
    for i, ch in ipairs(V.chips) do
        local y = y0 + (i - 1) * (c + 5)
        pic('rshade', IMG .. 'dot.png', x, y, c * 1.15, {16, 16, 24}, 235)
        local p = ch.look and (PICS.still(ch.look, c) or PICS.first(ch.look))
        local shown = p and still('chip' .. i, ch.look, x, y, c * 1.05, ch.off and 110 or nil, now, p)
        if not shown and ch.look then           -- only moving pictures of it: standing, facing you
            for _, kind in ipairs({'i2', 'f'}) do
                if PICS.has(ch.look, kind) and film('chip' .. i .. kind, ch.look, x, y, c * 1.05, now, kind) then shown = true; break end
            end
        end
        if not shown then pic('dots', IMG .. 'dot.png', x, y, c * 0.55, COL[ch.cat] or {220, 220, 220}, ch.off and 110 or 255) end
        if ch.off then pic('ring', IMG .. 'off.png', x, y, c * 0.95, nil, 230) end
        label(tostring(ch.n), x + c * 0.12, y + c * 0.12, ch.off and {170, 170, 170} or {255, 238, 190}, max(7, floor(c * 0.36)), true)
        hit(x, y, ('%s: %d here\nClick: %s them'):format(ch.name, ch.n, ch.off and 'show' or 'hide'))
        V.chip_spots[#V.chip_spots + 1] = {x = x, y = y, r = c * 0.6, name = ch.name}
    end
end

V.merged, V.plain_i, V.group = {}, {}, {}
function V.tidy_plan(around, me, now)
    local merged, plain, group = {}, {}, {}
    V.merged, V.plain_i, V.group = merged, plain, group
    if not set.tidy or not me or not V.rec then return end
    local t = windower.ffxi.get_mob_by_target('t')
    local tgt = t and t.index
    local P = {}
    for _, a in ipairs(around) do
        if not a.gone and a.look and #P < 200 and (MONSTER[a.cat] and set['i_' .. a.cat] == 'itself' or a.kind == 'npc' and set.special) then
            local x, y, on = screen(to_px(V.rec, a.x, a.y))
            if on then
                local fight = MONSTER[a.cat] and a.st == 1 and (a.kind == 'ours' or now - (V.hit_by[a.id] or -99) < 12)
                P[#P + 1] = {a = a, x = x, y = y, s = V.want(a, true), d = (a.x - me.x) ^ 2 + (a.y - me.y) ^ 2,
                    keep = a.cat == 'nm' or a.i == tgt or fight or a.kind == 'ours'}
            end
        end
    end
    table.sort(P, function(p, q) return p.d < q.d end)
    for i, p in ipairs(P) do                       -- the nearest of a bunch stands for it
        if not merged[p.a.i] and not p.keep then
            local r = p.s * 1.1
            for j = i + 1, #P do
                local q = P[j]
                if not q.keep and not merged[q.a.i] and not group[q.a.i] and q.a.look == p.a.look and (q.a.name == p.a.name or p.a.kind == 'npc')
                    and abs(q.x - p.x) < r and abs(q.y - p.y) < r then
                    merged[q.a.i] = p.a.i
                    group[p.a.i] = group[p.a.i] or {p.a}
                    table.insert(group[p.a.i], q.a)
                end
            end
        end
    end
    local n, K = 0, big and 8 or 5
    for _, p in ipairs(P) do
        if not merged[p.a.i] and not p.keep and p.a.kind ~= 'npc' then
            n = n + 1
            if n > K then
                local near = 1e9
                for _, q in ipairs(P) do if q ~= p and not merged[q.a.i] then near = min(near, max(abs(q.x - p.x), abs(q.y - p.y))) end end
                if near < p.s * 0.8 then plain[p.a.i] = true end
            end
        end
    end
end

-- On a PC where saving a file is slow, monsters' moving pictures are only made while you stand still, where the hitch isn't felt
function PICS.may_save() return DAT.may_save() and (DAT.slow < 0.004 or os.clock() - (V.moved_at or 0) > 1) end
function V.centred_me(mx, my)                      -- in the very middle: exactly, so you don't tremble while the map goes by
    local a, b = V.pan.middle()
    return a and geo.mx + floor(geo.ms / 2) or mx, b and geo.my + floor(geo.ms / 2) or my
end
function V.slide(now)                              -- between two full drawings: everything goes along with the map. False: draw it all instead
    if VEIL.T.n == 0 or V.free or V.panning or VEIL.T.ui ~= ui or VEIL.T.U ~= V.U or VEIL.T.vn ~= V.n or VEIL.T.gx ~= geo.mx or VEIL.T.gy ~= geo.my then return false end
    local me = me_mob()
    if not me then return false end
    local ux, uy = to_px(V.rec, me.x, me.y)
    if not V.manual and not V.floor then V.cx, V.cy = ux, uy; place() end
    local ox, oy = V.pan.at()
    if not ox or VEIL.T.U ~= V.U or VEIL.T.vn ~= V.n then return false end
    local dx, dy, s = VEIL.T.ox - ox, VEIL.T.oy - oy, geo.ms / (V.n * V.U)
    local mx, my = V.centred_me(screen(ux, uy))
    local ex, ey = mx - VEIL.T.mx, my - VEIL.T.my
    VEIL.T.pass = (VEIL.T.pass or 0) + 1
    for i = 1, VEIL.T.n do
        local o = VEIL.T.live[i]
        local t = o.on and o.tag
        if t then
            local x, y
            if t == 'map' then x, y = o.fx + dx, o.fy + dy
            elseif t == 'me' then x, y = o.fx + ex, o.fy + ey
            else
                if t.pass ~= VEIL.T.pass then
                    t.pass = VEIL.T.pass
                    local a, b = V.pan.follow(t.k, now)
                    if a then a, b = to_px(V.rec, a, b); t.dx, t.dy = (a - t.x) * s, (b - t.y) * s else t.dx, t.dy = 0, 0 end
                end
                x, y = o.fx + dx + t.dx, o.fy + dy + t.dy
            end
            x, y = floor(x + 0.5), floor(y + 0.5)
            if x ~= o.x or y ~= o.y then
                o.x, o.y = x, y
                if o.text then wtext.set_location(o.n, x, y) else prim.set_position(o.n, x, y) end
            end
        end
    end
    return true
end
-- circles around you, up to four, each its own distance and colour. One that doesn't fit on the map shows dotted where it does
V.RINGS = {{'range', 'ringcol', 'grey'}, {'range2', 'ringcol2', 'gold'}, {'range3', 'ringcol3', 'red'}, {'range4', 'ringcol4', 'blue'}}
V.RINGCOL = {grey = {60, 60, 70}, white = {245, 245, 245}, gold = {240, 190, 60}, red = {235, 60, 50}, orange = {245, 140, 40}, green = {60, 190, 90}, blue = {70, 140, 245}, purple = {165, 95, 235}, pink = {245, 130, 190}, black = {10, 10, 14}}
function V.ring_colour(s)
    if V.RINGCOL[s] then return V.RINGCOL[s] end
    local a, b, c = tostring(s):match('^(%d+),(%d+),(%d+)$')
    return a and {min(255, tonumber(a)), min(255, tonumber(b)), min(255, tonumber(c))} or V.RINGCOL.grey
end
function V.draw_circles(pic, mx, my, yalm)
    for i, k in ipairs(V.RINGS) do
        local r = (set[k[1]] or 0) * yalm
        if r > 5 then
            local c, fits = V.ring_colour(set[k[2]]), true
            for a = 0, 15 do if not on_shape(mx + r * math.cos(a * pi / 8), my + r * math.sin(a * pi / 8), 2) then fits = false; break end end
            if fits then pic('range', IMG .. 'range.png', mx, my, r * 2, c, 215)
            else
                local n = max(24, min(120, floor(2 * pi * r / 7)))
                for a = 0, n - 1 do
                    local x, y = mx + r * math.cos(a * 2 * pi / n), my + r * math.sin(a * 2 * pi / n)
                    if on_shape(x, y, 3) then pic('range', IMG .. 'dot.png', x, y, big and 6 or 5, c, 235) end
                end
            end
        end
    end
end
-- //mmp range 21 | 21 red | 21 255 80 60 | 21 off | off
function V.ring_cmd(a, b, g, bl)
    local n = tonumber(a)
    local function list()
        local t = {}
        for _, k in ipairs(V.RINGS) do if set[k[1]] > 0 then t[#t + 1] = ('%s yalms (%s)'):format(set[k[1]], set[k[2]]) end end
        return #t > 0 and 'Circles: ' .. table.concat(t, ', ') .. '.' or 'No circles.'
    end
    if a == 'off' or a == 'clear' or n == 0 then for _, k in ipairs(V.RINGS) do set[k[1]] = 0 end
    elseif not n then chat(list() .. ' //mmp range 21 red adds one, range 21 off takes it away, range off takes all.'); return
    else
        n = max(1, min(50, floor(n * 10 + 0.5) / 10))
        local at, free
        for _, k in ipairs(V.RINGS) do if set[k[1]] == n then at = at or k elseif set[k[1]] == 0 then free = free or k end end
        if b == 'off' then if at then set[at[1]] = 0 end
        else
            local k = at or free
            if not k then chat('Four circles is the most. ' .. list()); return end
            set[k[1]] = n
            if tonumber(b) and tonumber(g) and tonumber(bl) then set[k[2]] = ('%d,%d,%d'):format(max(0, tonumber(b)), max(0, tonumber(g)), max(0, tonumber(bl)))
            elseif V.RINGCOL[b or ''] then set[k[2]] = b
            elseif b then
                local t = {}; for c in pairs(V.RINGCOL) do t[#t + 1] = c end
                table.sort(t); chat('Colours: ' .. table.concat(t, ', ') .. ', or three numbers (255 80 60).')
            end
        end
    end
    save(); t_draw = 0; chat(list())
end
function V.tag(k, x, y)                            -- what's drawn next belongs to this one, who is here now
    local a, b = to_px(V.rec, x, y)
    VEIL.T.at = {k = k, x = a, y = b}
end

function V.places_now() return places end
local function draw()
    VEIL.T.n, VEIL.T.at, VEIL.T.ui = 0, nil, nil
    V.exits_clear()
    if not (ui and geo and V.rec) or geo.ms == 0 then return end
    local now = os.clock()
    local listed, hi = {}, nil                     -- for the list under the big map, and the kind the mouse is on there
    for _, c in ipairs(geo.lh > 0 and geo.cells or {}) do
        if mouse.x >= c.x and mouse.x < c.x + c.w and mouse.y >= c.y and mouse.y < c.y + c.h then hi = c.name end
    end
    local me = me_mob()
    local k = set.dots / 100 * (big and 1.25 or 1)
    local used, nn = {}, 0
    V.who = nil
    local hits = {}
    V.hits = hits
    if ui.warm[1] and not ui.warm[1].on then for _, o in ipairs(ui.warm) do tint(o, 1, 255, 255, 255); put(o, geo.mx + geo.ms / 2, geo.my + geo.ms / 2, 2, 2) end end
    local function pic(pool, tex, x, y, size, c, a, h)
        -- Everyone keeps the same picture on screen for as long as they're around (V.who: whose this is). A picture that changes hands
        -- shows its old image for a moment, so when people came and went all of them flickered
        local who_ = V.who or '#'
        local P = used[pool]
        if not P then P = {}; used[pool] = P end
        P[who_] = (P[who_] or 0) + 1
        local key, S = who_ .. ':' .. P[who_], ui.slots[pool]
        if not S then S = {at = {}, by = {}}; ui.slots[pool] = S end
        local i, new = S.at[key], false
        if not i then
            for j = 1, POOL[pool] do if not S.by[j] then i = j; break end end
            if not i then return end
            S.at[key], S.by[i], new = i, key, true
        end
        local o = ui[pool][i]
        o.drawn = now
        if tex then
            if new and o.tex and o.tex ~= tex then o.wait = now end
            skin(o, tex)
            if o.wait then if now - o.wait < 0.06 then a = 1 else o.wait = nil end end
            VEIL.seen[tex] = VEIL.seen[tex] or now
            if now - VEIL.seen[tex] < 0.1 then a = 1 end       -- just loading
        end
        tint(o, a or 255, c and c[1] or 255, c and c[2] or 255, c and c[3] or 255)
        put(o, x - size / 2, y - (h or size) / 2, size, h or size)
    end
    V.pic = pic
    -- an icon as chosen for that kind; anything but the pointer gets a small beak behind it, to show which way they face
    local function icon(pool, cat, x, y, f, c, k2, a)
        local st = set['i_' .. cat]
        if st == 'itself' then st = cat == 'aggro' and 'face' or cat == 'nm' and 'crown' or 'pointer' end       -- no picture of it
        local own_pic = st == 'mine' and mine(cat)
        if not own_pic and not PIC[st] then pic(pool, turn('dot', f), x, y, 17 * k * k2, c, a); return end
        local s = SIZE[st] * k * k2
        if f and cat ~= 'npc' and cat ~= 'pet' and cat ~= 'avatar' then pic(pool, turn('dot', f), x, y, s * 1.6, c, a) end
        pic(pool, own_pic or IMG .. PIC[st] .. '.png', x, y, s, not own_pic and c or nil, a)
    end
    -- a monster as itself, with an arrow on the side it's facing. NMs are bigger, and move
    -- an NM wears a crown: gold while it's in sight, silver where it isn't any more
    function V.crown(look, kind, x, y, size, silver)
        local tx, ty = PICS.top(look, kind)
        local s = max(12, min(big and 26 or 22, floor(size * 0.3 + 0.5)))
        pic('crown', IMG .. (silver and 'm_crown2' or 'm_crown') .. '.png', x + tx * size, max(geo.my + s / 2, y + ty * size - s * 0.36), s)
    end
    local function itself(e, x, y, f, c, k2, a, slot)
        local nm = e.cat == 'nm'
        local size = floor(V.want(e) * k2 + 0.5)
        if f and now - (V.built or 0) > 0.15 then pic('dots', IMG .. ('arr_%02d.png'):format(floor(f / (2 * pi) * 36 + 0.5) % 36), x, y, V.want(e, true) * k2 * 1.3 + 2, c, a) end
        if nm and not a then                       -- (what it was doing last time round: near enough)
            V.crown(e.look, ACT[slot] and ACT[slot] ~= 'f' and ACT[slot] or 'i2', x, y, size)
        elseif nm then V.crown(e.look, 'i2', x, y, size, true) end
        local n_films = 0
        if not nm and set.moving and size >= 20 and not ACT[slot] then for _ in pairs(ACT) do n_films = n_films + 1 end end
        if (nm or set.moving and size >= 20 and n_films < (big and 30 or 20)) and not a and actor(slot, e, x, y, size, now, stride(e.i, e.x, e.y, e.f, now)) then return end
        still(slot, e.look, x, y, size, a, now)
    end
    local function label(s, x, y, c, size, stay)
        if V.no_labels then return end             -- (Go To's zone list is over the map: no names showing through it)
        local wb = V.win_box and V.win_box()       -- (the settings window is over it: no words showing through)
        if wb and x + #s * size * 0.8 > wb.x and x < wb.x + wb.w and y + size * 2 > wb.y and y < wb.y + wb.h then return end
        nn = nn + 1
        if nn > 60 then return end
        ui.names[nn] = ui.names[nn] or new_text(true)
        local w = #s * size * 0.72
        if not stay and x + w > geo.mx + geo.ms then x = x - w - 18 * k end          -- no room on the right: on the left of it
        write(ui.names[nn], s, x, y, size, c[1], c[2], c[3])
    end
    -- under the name: the ID, and the short one (the end of it, in hex, as they're numbered in a zone)
    local function id_text(id, i) return id and ('%d (%03X)  '):format(id, i) or '' end
    local function hit(x, y, s, i, name) hits[#hits + 1] = {x, y, s, i = i, name = name} end
    local lfs = max(7, geo.fs - 2)

    if me then
        local ux, uy = to_px(V.rec, me.x, me.y)
        -- Dragged somewhere: it stays there, but comes back to you when you walk off its edge. If you were out of sight
        -- when you let go you're looking at somewhere else, so then it waits until you've gone a good way.
        if V.manual and not V.floor and not V.free and not V.panning then
            local x, y = screen(ux, uy)
            local seen = on_shape(x, y, geo.ms * 0.07)
            local h = V.hold
            if not h then h = {x = me.x, y = me.y, t = now, seen = seen}; V.hold = h end
            local gone = sqrt((me.x - h.x) ^ 2 + (me.y - h.y) ^ 2)
            if not seen and (h.seen and gone > 2 or gone > 20 and now - h.t > 8) then V.manual = false end
        elseif not V.manual then V.hold = nil end
        if not V.manual and not V.floor then V.cx, V.cy = ux, uy; place() end
    end
    local yalm = V.rec[3] / 5 * geo.ms / (V.n * V.U)                 -- screen pixels per yalm
    if me and (me.x ~= V.was_x or me.y ~= V.was_y) then V.was_x, V.was_y, V.moved_at = me.x, me.y, os.clock() end
    VEIL.T.ox, VEIL.T.oy = V.pan.at()
    if VEIL.T.ox and me and not V.peek then
        VEIL.T.ui, VEIL.T.U, VEIL.T.vn, VEIL.T.gx, VEIL.T.gy = ui, V.U, V.n, geo.mx, geo.my
        local ux, uy = to_px(V.rec, me.x, me.y)
        VEIL.T.mx, VEIL.T.my = V.centred_me(screen(ux, uy))
    end
    VEIL.T.at = 'map'

    V.draw_moving(pic, hit, k)                     -- (moving.lua)
    if V.draw_cross then V.draw_cross(pic, hit, k, now) end      -- (zonefile.lua: the lines to other zones)
    V.draw_marks(now, k, yalm, pic, hit)
    V.draw_seen(now, k, pic, hit, still, me)
    V.plain_check()
    if set.places or set.special then V.draw_places(now, k, lfs, yalm, pic, hit, label) end
    V.draw_spots(pic, hit, k)
    V.draw_nm_spots(pic, hit, k, now, yalm, me and not V.peek)       -- NMs where they usually are, until the real one is in sight
    if V.draw_quests then V.draw_quests(pic, hit, k, now) end       -- the !! over NPCs with a quest or mission for you

    if V.draw_links then V.draw_links(pic, hit, label, k) end       -- where this map goes on into another one of the zone's (links.lua)
    if me and not V.peek then
        local mx, my, mon = screen(to_px(V.rec, me.x, me.y))
        mx, my = V.centred_me(mx, my)
        if V.floor and V.floor_now('me', me.x, me.y, me.z) ~= V.rec then mon = false end      -- (another map than the one you're on)
        VEIL.T.at = 'me'
        if mon then V.draw_circles(pic, mx, my, yalm) end
        VEIL.T.at = 'map'
        -- wide scan results you can't see yet, and the one you're tracking
        -- for 20 seconds after a scan everything it found is ringed, and what's off this view waits at the edge, in its direction
        if set.scan then
            local fresh = V.scan_at and now - V.scan_at < 20
            local beyond = {}
            for i, s in pairs(scans) do
                V.who = 's' .. i
                local near = nil
                for _, a in ipairs(around) do if a.i == i then near = a end end
                local away = not near and V.elsewhere(s)          -- on another map of this zone: not drawn on this one
                if fresh and not away then
                    local q = near or s
                    local x, y, on = screen(to_px(V.rec, q.x, q.y))
                    if on then pic('ring', IMG .. 'hi.png', x, y, (near and not near.look and 24 or 32 + 4 * math.sin(now * 5)) * k, s.npc and COL.npc or COL.scan, 230)
                    elseif not s.npc and not V.manual and not V.floor then beyond[#beyond + 1] = {s = s, i = i, x = x, y = y, d = (q.x - me.x) ^ 2 + (q.y - me.y) ^ 2} end
                end
                if not near and not away then
                    local x, y, on = screen(to_px(V.rec, s.x, s.y))
                    if on then
                        local b = s.npc and 'npc' or breed_of(s.name)
                        local look = not s.npc and PICS.look(s.name) or nil
                        if not s.npc then listed[#listed + 1] = {name = s.name, cat = b, look = look, i = i, id = 16777216 + V.zone * 4096 + i, d = (s.x - me.x) ^ 2 + (s.y - me.y) ^ 2} end
                        if hi == s.name then pic('ring', IMG .. 'hi.png', x, y, 34 * k) end
                        if look and set['i_' .. b] == 'itself' then itself({cat = b, look = look}, x, y, nil, COL[b], 0.8, 190, 's' .. i)
                        elseif b == 'npc' or b == 'mob' then pic('scan', IMG .. 'ring.png', x, y, 13 * k, s.npc and COL.npc or COL.scan, 220)
                        else icon('scan', b, x, y, nil, COL[b], 0.75, 200) end hit(x, y, s.name .. '\n' .. id_text(16777216 + V.zone * 4096 + i, i) .. 'wide scan', i, s.name) end
                end
            end
            table.sort(beyond, function(a, b) return a.d < b.d end)
            VEIL.T.at = nil
            local full = {}                        -- one per direction: the nearest
            for _, b in ipairs(beyond) do
                local cx, cy, e = geo.mx + geo.ms / 2, geo.my + geo.ms / 2, geo.ms / 2 - 12 * k
                local dx, dy = b.x - cx, b.y - cy
                local ang = math.atan2(dy, dx)
                local way = floor(ang / (2 * pi) * 16 + 0.5) % 16
                if not full[way] then
                    full[way] = true
                    local q = e / max(abs(dx), abs(dy), 0.01)
                    if shape() ~= 'square' then for _ = 1, 40 do if on_shape(cx + dx * q, cy + dy * q, 12 * k) then break end q = q * 0.97 end end
                    local ex, ey = cx + dx * q, cy + dy * q
                    local cat = breed_of(b.s.name)
                    local c, look = COL[cat], PICS.look(b.s.name)
                    local p = look and PICS.still(look, 20)
                    pic('edge', IMG .. ('arr_%02d.png'):format(floor(ang / (2 * pi) * 36 + 0.5) % 36), ex, ey, 34 * k, c)
                    pic('edge', p or IMG .. 'dot.png', ex, ey, p and 20 or 12 * k, not p and c or nil)
                    hit(ex, ey, b.s.name .. '\n' .. id_text(16777216 + V.zone * 4096 + b.i, b.i) .. ('%.0fy that way'):format(sqrt(b.d)), b.i, b.s.name)
                end
            end
        end
        -- a crowd gets smaller icons, so the map still shows between them
        local monsters = 0
        for _, a in ipairs(around) do if a.cat == 'mob' or a.cat == 'aggro' or a.cat == 'nm' then monsters = monsters + 1 end end
        local crowd = monsters > 20 and 0.75 or monsters > 10 and 0.87 or 1
        V.calm = set.tidy and monsters == 0 and #around > 20          -- a town: ordinary NPCs and players as small dots
        V.tidy_plan(around, me, now)
        -- pictures of monsters are bigger: how far apart they are on screen decides (zoomed out, they shrink)
        local apart, np = 0, 0
        for i, a in ipairs(around) do
            if MONSTER[a.cat] and a.look then
                local best = 90
                for j, b in ipairs(around) do if j ~= i and MONSTER[b.cat] and b.look then best = min(best, sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) * yalm) end end
                apart = apart + best; np = np + 1
            end
        end
        local tight = np > 1 and max(0.65, min(1, (apart / np) / (V.want({}) * 0.7))) or 1
        V.tight = tight
        local pretend = {}
        if demo then for _, m in ipairs(demo_mobs(me)) do pretend[m.index] = m end end
        for _, a in ipairs(around) do
            V.who = 'a' .. a.i
            if demo then
                local m = pretend[a.i]
                if m and m.hpp == 0 then a.gone = true; V.fell(a, now) elseif m then a.x, a.y, a.f, a.st = m.x, m.y, m.facing, m.status end
            else
                local m = windower.ffxi.get_mob_by_index(a.i)
                if m and m.name == a.name and (m.hpp or 0) > 0 then a.x, a.y = V.pan.glide(a.i, m.x, m.y, now); a.f, a.hpp, a.st = m.facing, m.hpp, m.status
                else if not a.gone and m and m.name == a.name and m.hpp == 0 then V.fell(a, now) end a.gone = true end
            end
            if not a.gone then
                if demo then VEIL.T.at = 'map' else V.tag(a.i, a.x, a.y) end
                local x, y, on = screen(to_px(V.rec, a.x, a.y))
                if on and a.kind == 'pet' and mon then       -- your pet stands right by you: drawn a little to the side, so it isn't on top of you
                    local dx, dy = x - mx, y - my
                    local d, want = sqrt(dx * dx + dy * dy), V.want({}, true) * 0.8
                    if d < want then
                        if d < 2 then dx, dy, d = 0.8, 0.6, 1 end
                        x, y = mx + dx / d * want, my + dy / d * want
                    end
                end
                if on and V.merged[a.i] then             -- one of a bunch: the nearest of them stands for it
                    if MONSTER[a.cat] then listed[#listed + 1] = {name = a.name, cat = a.cat, look = a.look, i = a.i, id = a.id, d = (a.x - me.x) ^ 2 + (a.y - me.y) ^ 2} end
                elseif on then
                    V.heat = MONSTER[a.cat] and V.heat_of(a, now) or nil
                    if V.heat then                 -- a soft red glow behind it, breathing with the red on the monster
                        local own_look = a.look and set['i_' .. a.cat] == 'itself'
                        local s = own_look and V.want(a, true) * tight or (a.cat == 'nm' and 40 or 27) * k * 0.85
                        pic('glow', IMG .. 'glow.png', x, y, s * (1.5 + 0.22 * V.heat), {255, 30, 20}, floor(min(1, (now - a.hot) * 3) * (60 + 115 * V.heat)))
                    end
                    if a.mark and set[V.MARK[a.mark.kind][1]] then       -- has its own picture there already
                    elseif V.exit_npc(a.name) then pic('dots', IMG .. 'p_exit.png', x, y, 22 * k)         -- the way out (Limbus)
                    elseif V.portal_npc(a.name, a.x, a.y) then pic('dots', IMG .. 'm_port.png', x, y, 22 * k)   -- the way up (Limbus)
                    elseif V.battle_npc(a.name) then pic('dots', IMG .. 'm_bcnm.png', x, y, 24 * k)       -- the way into a battlefield
                    elseif a.name == 'Clamming Point' then pic('dots', IMG .. 'm_clam.png', x, y, 18 * k)
                    elseif a.kind == 'qm' then pic('dots', IMG .. 'qm.png', x, y, 16 * k)
                    elseif a.kind == 'chest' and a.look and set.i_places ~= 'badge' and V.thing('m' .. a.i, a.look, x, y, floor(V.want(a, true) * 0.85 + 0.5), 3, now) then       -- (always turned towards you)
                    elseif a.kind == 'npc' and a.look and set.special and V.thing('m' .. a.i, a.look, x, y, floor(V.want(a, true) + 0.5), 2, now, true) then
                    elseif a.kind == 'chest' then pic('dots', IMG .. chest(a.name) .. '.png', x, y, 20 * k * (1 + 0.08 * math.sin(os.clock() * 4)))
                    elseif a.cat == 'avatar' and set.i_avatar == 'itself' and not (a.look and (a.worn or not mine_of(a.name))) then
                        local p, big_one = portrait(a.name), a.kind == 'pet' and 1 or 0.85       -- yours a little bigger than other people's
                        local c = avatar(a.name)
                        if p then                  -- on a pale disc of its element's colour, so it stands out
                            pic('dots', IMG .. 'dot.png', x, y, 30 * k * big_one, {floor((c[1] + 510) / 3), floor((c[2] + 510) / 3), floor((c[3] + 510) / 3)})
                            pic('dots', p, x, y, 25 * k * big_one)
                        else pic('dots', turn('dot', a.f), x, y, 24 * k * big_one, c) end
                    elseif a.tool and set.gather and DROPS.icon(a.tool, now) then
                        local s = floor(V.want(a, true) * 0.8 + 0.5)
                        pic('dots', IMG .. 'dot.png', x, y, s * 1.3, {250, 236, 196})       -- on a pale disc, so it stands out
                        pic('dots', DROPS.icon(a.tool, now), x, y, s * 0.95)
                    elseif a.look and set['i_' .. a.cat] == 'itself' and not V.plain_i[a.i] then itself(a, x, y, a.f, a.kind == 'mob' and COL[a.cat] or COL[a.kind], MONSTER[a.cat] and tight or a.kind == 'pet' and 1.1 or 0.95, nil, 'm' .. a.i)
                    elseif V.plain_i[a.i] then pic('dots', turn('dot', a.f), x, y, 15 * k, COL[a.cat])          -- one of a crowd: a small arrow
                    else icon('dots', a.cat, x, y, a.f, a.kind == 'mob' and COL[a.cat] or COL[a.kind],
                        (a.cat == 'mob' or a.cat == 'aggro' or a.cat == 'nm') and crowd or V.calm and (a.kind == 'npc' or a.kind == 'player') and 0.6 or 1) end
                    V.heat = nil
                    local g = V.group[a.i]
                    if g then                      -- how many: a small count at its foot
                        local s = V.plain_i[a.i] and 14 * k or V.want(a, true) * (MONSTER[a.cat] and tight or 1)
                        local bx, by = x + s * 0.3, y + s * 0.18
                        pic('dots', IMG .. 'dot.png', bx + lfs * 0.75, by + lfs * 0.62, lfs * 1.9, {25, 25, 35}, 215)
                        label('x' .. #g, bx, by, {255, 238, 190}, lfs)
                    end
                    local d = sqrt((a.x - me.x) ^ 2 + (a.y - me.y) ^ 2)
                    if MONSTER[a.cat] then
                        listed[#listed + 1] = {name = a.name, cat = a.cat, look = a.look, i = a.i, id = a.id, d = d * d}
                        if hi == a.name then pic('ring', IMG .. 'hi.png', x, y, V.want(a, true) * 1.4) end
                    end
                    hit(x, y, (a.mark and a.mark.label or V.exit_npc(a.name) and 'Exit (' .. a.name .. ')' or V.portal_npc(a.name, a.x, a.y) and 'Portal Up (' .. a.name .. ')' or V.battle_npc(a.name) and 'Battlefield Entrance (' .. a.name:gsub('_', ' ') .. ')' or V.shown(a) or a.name) .. (a.kind == 'npc' and a.look and (SPECIAL(a.name) or {})[2] and '  (' .. SPECIAL(a.name)[2] .. ')' or '') .. '\n' .. (a.kind ~= 'player' and id_text(a.id, a.i) or '') .. ('%.0fy'):format(d)
                        .. (a.kind ~= 'npc' and a.hpp and a.hpp < 100 and ('  %d%%'):format(a.hpp) or '')
                        .. (a.cat == 'aggro' and '  aggressive' or a.cat == 'nm' and '  NM' or '') .. (V.group[a.i] and ('\n%d of them here'):format(#V.group[a.i]) or ''), a.kind ~= 'player' and a.kind ~= 'pet' and a.kind ~= 'otherpet' and a.i or nil, a.name)
                end
            end
        end
        VEIL.T.at = 'map'
        for i, e in pairs(V.dead) do               -- the fallen
            local m = not demo and windower.ffxi.get_mob_by_index(i)
            if not demo and not (m and m.name == e.name) or now - e.fell > 60 or demo and (now % 16 < 8 or now % 16 > 13) then e.bye = e.bye or now end
            if m and (m.hpp or 0) > 0 or e.bye and now - e.bye >= 1 then V.dead[i] = nil; ACT['m' .. i] = nil
            else
                if m and m.hpp == 0 and not e.bye then e.x, e.y = m.x, m.y end
                local x, y, on = screen(to_px(V.rec, e.x, e.y))
                if on and e.look and set['i_' .. e.cat] == 'itself' then
                    local size, slot = floor(V.want(e) * tight + 0.5), 'm' .. i
                    local _, dir = stride(i, e.x, e.y, e.f, now)
                    V.fade = e.bye and max(0, 1 - (now - e.bye)) or 1
                    if not ((e.cat == 'nm' or set.moving) and size >= 20 and actor(slot, e, x, y, size, now, false, dir)) then still(slot, e.look, x, y, size, floor(120 * V.fade), now) end       -- (no such pictures: a faint one)
                    V.fade = nil
                    hit(x, y, e.name .. '\n' .. id_text(e.id, e.i) .. 'defeated', nil, e.name)
                end
            end
        end
        V.who = nil
        V.draw_route(pic, hit, me, k, now)         -- the way to where you double-clicked on the big map
        VEIL.T.at = nil
        V.draw_chips(pic, hit, label, k, now)      -- buttons to hide a kind there are lots of
        V.draw_edges(pic, hit, label, k, now, me)  -- teleports, your party and your target off the small map: at its edge
        VEIL.T.at, VEIL.T.sx = 'near', nil
        if V.draw_extra then V.draw_extra(pic, hit, k, now, big) end          -- (mine.lua: Fast Travel, Safe Travel)
        VEIL.T.at = 'map'
        -- your target: corners around it, and a dotted line from you
        local t = demo and {x = 275, y = -126, name = 'Orcish Fodder'} or windower.ffxi.get_mob_by_target('t')
        if t and t.x and t.index ~= me.index then
            local gx, gy = V.pan.where(t.index or 0)
            if not gx or demo then gx, gy = t.x, t.y end
            if not demo and t.index then V.tag(t.index, gx, gy) end
            local x, y, on = screen(to_px(V.rec, gx, gy))
            if on and V.floor and not demo and V.floor_now('t' .. (t.index or 0), t.x, t.y, t.z) ~= V.rec then on = false end
            if on then
                if set.line and mon then
                    local len = sqrt((x - mx) ^ 2 + (y - my) ^ 2)
                    local n = min(POOL.trail, floor(len / 9))
                    local ph = (os.clock() * 1.5) % 1
                    for i = 1, n do
                        local q = (i - 1 + ph) / n
                        pic('trail', IMG .. 'dot.png', mx + (x - mx) * q, my + (y - my) * q, 6 * k, {255, 120, 90}, 230)
                    end
                end
                local s = 22 * k
                for _, a in ipairs(around) do if (a.i == t.index or demo and a.name == t.name) and a.look and set['i_' .. a.cat] == 'itself' then s = V.want(a, true) * 1.2 * (MONSTER[a.cat] and tight or 1) end end
                pic('mark', IMG .. 'target.png', x, y, s + 2 * math.sin(os.clock() * 5) * k, {255, 70, 60})
            end
        end
        VEIL.T.at = 'map'
        if track and track.zone == V.zone and not demo then
            local x, y, on = screen(to_px(V.rec, track.x, track.y))
            local away = V.elsewhere({home = track})
            if on then pic('mark', IMG .. 'plus.png', x, y, 18 * k, {255, 90, 200}, away and 120 or 255); hit(x, y, 'Tracking ' .. (track.name or '') .. (away and '\nit\'s on another map of this zone' or '')) end
        end
        if set.party then
            for _, p in ipairs(people(me)) do
                V.who = 'p' .. p.name
                if not demo then p.x, p.y = V.pan.glide(p.mob_i or p.i or p.name, p.x, p.y, now, p.far and not p.mob_i and 0.9 or nil); V.tag(p.mob_i or p.i or p.name, p.x, p.y) end
                local x, y, on = screen(to_px(V.rec, p.x, p.y))
                local c = p.hpp == 0 and {130, 130, 130} or COL[p.kind]
                local d = sqrt((p.x - me.x) ^ 2 + (p.y - me.y) ^ 2)
                if on then
                    local sz = floor(V.want({}, true) * 1.1 + 0.5)
                    if p.look and p.hpp ~= 0 then itself(p, x, y, p.f, c, 0.9, nil, 'u' .. p.i)
                    elseif p.hpp ~= 0 and (p.mob_i and V.wear(windower.ffxi.get_mob_by_index(p.mob_i), 'w' .. p.name, x, y, sz, now) or p.wear and V.wear(p.wear, 'w' .. p.name, x, y, sz, now)) then
                        pic('dots', IMG .. 'dot.png', x, y, sz * 0.5, {0, 0, 0}, 80, sz * 0.18)      -- in their lockstyle: a shadow, on a small arrow of their colour
                        pic('dots', turn('me', p.f), x, y, 19 * k, c, 235)
                    else icon('ppl', 'party', x, y, p.f, c, p.kind == 'trust' and 1 or 1.22) end
                    if set.names and p.kind ~= 'trust' then label(p.name, x + 8 * k, y - lfs * 1.3, c, lfs) end
                    hit(x, y, ('%s\n%.0fy%s'):format(p.name, d, p.hpp and p.hpp < 100 and ('  %d%%'):format(p.hpp) or ''))
                elseif (p.kind == 'party' or p.kind == 'mine') and not V.manual and not V.floor then        -- off this view: an arrow at the edge, pointing at them
                    VEIL.T.at = nil
                    local cx, cy, e = geo.mx + geo.ms / 2, geo.my + geo.ms / 2, geo.ms / 2 - 9
                    local dx, dy = x - cx, y - cy
                    local q = e / max(abs(dx), abs(dy))
                    if shape() ~= 'square' then    -- come in from outside until it's on the shape
                        for _ = 1, 40 do if on_shape(cx + dx * q, cy + dy * q, 9) then break end q = q * 0.97 end
                    end
                    local ex, ey = cx + dx * q, cy + dy * q
                    pic('ppl', turn('me', math.atan2(dy, dx)), ex, ey, 16 * k, c, 235)
                    hit(ex, ey, ('%s\n%.0fy that way'):format(p.name, d))
                end
            end
        end
        VEIL.T.at = 'me'
        if mon then
            local sz = floor(V.want({}, true) * 1.2 + 0.5)
            if V.wear(me, 'wme', mx, my, sz, now) then         -- you in your lockstyle: a shadow, on a small white arrow
                pic('dots', IMG .. 'dot.png', mx, my, sz * 0.5, {0, 0, 0}, 80, sz * 0.18)
                pic('dots', turn('me', me.facing), mx, my, 22 * k, COL.me, 240)
            else pic('me', turn('me', me.facing), mx, my, 27 * k, COL.me) end
            hit(mx, my, me.name)
        end
    end
    VEIL.T.at = nil
    if V.peek and V.draw_extra then V.draw_extra(pic, hit, k, now, big) end         -- (Go To showing another zone: its buttons still)
    V.who = nil
    local more = big and geo.lh > 0 and draw_legend(now, listed, pic) or 0
    V.who = nil
    tidy(now)
    V.fit_draw(now)
    for p, S in pairs(ui.slots) do                 -- what wasn't drawn this time is free again
        for key, i in pairs(S.at) do if ui[p][i].drawn ~= now then off(ui[p][i]); S.at[key], S.by[i] = nil, nil end end
    end
    for i = nn + 1, #ui.names do if ui.names[i].on then off(ui.names[i]) else break end end

    -- the line under the map, and what the mouse is on
    local foot, tip = '', nil
    local over = on_shape(mouse.x, mouse.y)
    local ux, uy
    if over then
        local s = geo.ms / (V.n * V.U)
        ux, uy = (mouse.x - geo.mx) / s + V.tx * V.U, (mouse.y - geo.my) / s + V.ty * V.U
        local best, bd = nil, max(11 * k, V.want({}) * 0.35) ^ 2
        for _, h in ipairs(hits) do local d = (h[1] - mouse.x) ^ 2 + (h[2] - mouse.y) ^ 2; if d <= bd then best, bd = h, d end end
        tip = best and best[3]
        V.nm_over = best and best.nm or nil          -- (its spawn area is drawn next time round)
    elseif me then ux, uy = to_px(V.rec, me.x, me.y) end
    if not over then V.nm_over = nil end
    if ux then
        local gx, gy = floor((ux - 16) / 32), floor((uy - 16) / 32) + 1
        if gx >= 0 and gx < 16 and gy >= 1 and gy < 16 then foot = ('%s-%d'):format(string.char(65 + gx), gy) end
    end
    if me and not over then foot = foot .. '  ' .. COMPASS[floor((me.facing or 0) / (2 * pi) * 8 + 0.5) % 8] end
    if hover then for _, b in ipairs(geo.btn) do if mouse.x >= b.x and mouse.x < b.x + b.w and mouse.y >= b.y and mouse.y < b.y + b.h then foot = TIPS[b.id] end end end
    if (V.missing or 0) > 0 and not V.later and DAT.busy() and big and foot:match('^%u%-%d') then foot = foot .. '   drawing map...'
    elseif over and big and V.S then foot = foot .. '   map: ' .. V.pack_title(V.S.name) end
    if V.fitting and big then foot = 'Fitting This Map' end
    local ff, fy = max(7, geo.fs - 1), geo.low + (geo.plain and 8 or 2)
    geo.under = nil
    local G = ui.tag
    local help = over and not V.menu_open and 'Double click for full map' or nil
    if big then
        if help then foot = foot .. (V.peek and (V.goto_pick and '   Double click to go there' or '   Click an exit to go on') or '   Double click for the way there'); help = nil end
        if more > 0 then foot = foot .. ('   (%d more kinds of monster further away)'):format(more) end
        write(ui.texts.foot, foot, geo.x + geo.pad + 2, fy, ff + 1, 255, 240, 200)
        off(G[1]); off(G[2]); V.plate_off()
    else                                           -- a plate on the map's lower edge, bigger and in a border
        tip = V.plate_draw(foot, ff, now, over) or tip
    end
    if help then centred(ui.texts.help, help, geo.mx + geo.ms / 2, V.below(fy, ff), ff, 255, 235, 170)
    else off(ui.texts.help) end
    V.draw_aby(now, ff, fy, help)
    tip = V.draw_ki(now, ff, fy, help) or tip
    if tip and not V.menu_open then                -- (it would show through a menu that's up)
        local one, two = tip:match('^(.-)\n(.*)$')
        local tw = max(#(one or tip), #(two or '')) * geo.fs * 0.7 + (geo.plain and geo.ms * 0.06 or 0)
        local lines, long = 1, 0
        for ln in (tip .. '\n'):gmatch('(.-)\n') do lines = lines + 1; long = max(long, #ln) end
        if lines > 3 then                                                -- a longer list (who has the key items): below the mouse, clear of what's being pointed at
            tw = long * geo.fs * 0.55
            write(ui.texts.tip, tip, min(mouse.x + 18, max(geo.mx, geo.mx + geo.ms - tw)), mouse.y + geo.fs * 1.6, geo.fs, 255, 255, 255)
        else
            write(ui.texts.tip, tip, min(mouse.x + 14, max(geo.mx, geo.mx + geo.ms - tw)), max(geo.my, mouse.y - geo.fs * (two and 3.8 or 2.2) - (V.side_lit or 0)), geo.fs, 255, 255, 255)
        end
    else off(ui.texts.tip) end
    V.loot_sheet(now)
end

---------------------------------------------------------------- Abyssea: time left (5.11, calmer colours 5.13)
-- Under the map in Abyssea: the visitant time left counting down (soft blue, amber under 10 minutes, burning red in the
-- last five), and what a time chest adds rising up beside it in green. From the game's own lines ("will wear off in",
-- "extended by"); kept per character in data/aby_<name>.lua, so a reload doesn't lose it.
local ABY_ZONES = {[15] = true, [45] = true, [132] = true, [215] = true, [216] = true, [217] = true, [218] = true, [253] = true, [254] = true, [255] = true}
V.aby = {ends = nil, gains = {}}
local function aby_file() return who and (windower.addon_path .. 'data/aby_' .. who .. '.lua') or nil end
function V.aby_save()
    local p = aby_file()
    local f = p and io.open(p, 'w')
    if f then f:write(('return {ends = %d, off = %s}\n'):format(V.aby.ends or 0, V.aby.off and tostring(V.aby.off) or 'nil')); f:close() end
end
function V.aby_load()
    if V.aby.loaded == who then return end
    V.aby.loaded = who
    local p = aby_file()
    local fn = p and loadfile(p)
    local ok, t = false, nil
    if fn then ok, t = pcall(fn) end
    if ok and type(t) == 'number' then t = {ends = t} end                     -- (older versions kept just the time)
    if ok and type(t) == 'table' then
        if (t.ends or 0) > os.time() then V.aby.ends = t.ends end
        V.aby.off = tonumber(t.off)
    end
end
windower.register_event('incoming text', function(original)
    if not original:find('visitant', 1, true) and not original:find('extended', 1, true) then return end
    local t = original:gsub('\30.', ''):gsub('\31.', ''):gsub('\127.', ''):gsub('[%z\1-\31]', ' ')
    local n, unit = t:match('visitant status will wear off in (%d+) (%a+)')
    if n then
        V.aby.ends = os.time() + tonumber(n) * (unit:find('^min') and 60 or 1)
        V.aby.said = os.time()
        V.aby_calibrate()
        V.aby_save()
        return
    end
    local g, gu = t:match('visitant status has been extended by (%d+) (%a+)')
    if not g then g, gu = t:match('[Vv]isitant.-extended by (%d+) (%a+)') end
    if g then
        local sec = tonumber(g) * (gu:find('^min') and 60 or 1)
        if V.aby.ends then V.aby.ends = V.aby.ends + sec end
        V.aby.gains[#V.aby.gains + 1] = {s = sec, t = os.clock()}
        V.aby.grew = os.time()
        V.aby_save()
    end
end)
-- 5.14: the Visitant buff's own end time (packet 0x063, part 9: buff 285). If the game puts the real time there, the
-- countdown no longer needs the chat lines. Its gap from what the lines say (LandSandBoat adds a hidden 5 minutes, retail
-- may too) is learnt the first time both are seen, kept per character, and taken off. //mmp abycheck shows both.
local VISITANT = 285
function V.aby_buff(data)
    if #data < 0xC8 or (data:byte(5) or 0) + (data:byte(6) or 0) * 256 ~= 9 then return end
    local now_t = os.time()
    V.aby.buff_end = nil
    for i = 0, 31 do
        local lo, hi = data:byte(0x08 + i * 2 + 1, 0x08 + i * 2 + 2)
        if (lo or 0) + (hi or 0) * 256 == VISITANT then
            local a, b2, c, d = data:byte(0x48 + i * 4 + 1, 0x48 + i * 4 + 4)
            local raw = (a or 0) + (b2 or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
            local wrap = 4294967296 / 60
            local t = raw / 60 + 572662306 + 1009810800
            while t < now_t - wrap / 2 do t = t + wrap end
            while t > now_t + wrap / 2 do t = t - wrap end
            if t > now_t and t - now_t < 6 * 3600 then V.aby.buff_end = floor(t + 0.5) end
            break
        end
    end
    V.aby_calibrate()
    -- no line from the game yet (or the time ran past): go by the buff, less the gap learnt
    if V.aby.buff_end and V.aby.off and (not V.aby.ends or V.aby.ends <= now_t or (V.aby.grew and now_t - V.aby.grew < 5)) then
        V.aby.ends = V.aby.buff_end - V.aby.off
        V.aby_save()
    end
end
function V.aby_calibrate()                          -- right after a "will wear off in" line, both say the same moment
    if V.aby.buff_end and V.aby.ends and V.aby.said and os.time() - V.aby.said < 10 then
        local off = V.aby.buff_end - V.aby.ends
        if math.abs(off) < 90 then off = 0 elseif math.abs(off - 300) < 90 then off = 300 end      -- (the line gives whole minutes)
        V.aby.off = off
        V.aby.said = nil
    end
end
-- each Abyssea zone's boss (its best known Notorious Monster) and a colour for its plate
V.ABY_BOSS = {[15] = {'Kukulkan', {90, 220, 160}}, [45] = {'Glavoid', {240, 175, 70}}, [132] = {'Briareus', {175, 135, 255}},
    [215] = {'Itzpapalotl', {255, 115, 160}}, [216] = {'Cirein-croin', {80, 170, 255}}, [217] = {'Bukhis', {215, 195, 95}},
    [218] = {'Dragua', {255, 140, 60}}, [253] = {'Isgebind', {150, 225, 255}}, [254] = {'Azdaja', {120, 230, 130}},
    [255] = {'Shinryu', {255, 225, 140}}}
V.ABY_DEMO = {132, 15, 45, 215, 216, 217, 218, 253, 254, 255}
function V.aby_frame(boss, now, kind)               -- its idle movement (kind: 'f' facing you, 'i3' / 'i1' turned right / left), or a still
    if boss.look == nil then boss.look = PICS.look(boss[1]) or false end
    if not boss.look then return nil end
    boss.files = boss.files or {}
    if boss.files[kind] == nil then
        boss.files[kind] = PICS.has(boss.look, kind) and PICS.frames(boss.look, kind) or PICS.has(boss.look, 'f') and PICS.frames(boss.look, 'f') or false
        boss.secs = math.max(0.5, PICS.secs(boss.look, kind) or 2)
    end
    local l = boss.files[kind]
    local n = l and #l or 0
    if n > 0 then return l[floor(now / boss.secs * n) % n + 1] end
    return PICS.still(boss.look, 48)
end
-- the right side of 'duo': each zone's Caturae and Iron Giants (Scars and Heroes zones); other NMs where it has none
V.ABY_SIDE = {[15] = {'Turul', 'Bloodeye Vileberry', 'Keratyrannos'}, [45] = {'Chloris', 'Lacovie', 'Minhocao'}, [132] = {'Carabosse', 'Hadhayosh', 'Ovni'},
    [215] = {'Edifier', 'Overseer', 'Ravager Chariot', 'Vigilant Gear', 'Ironclad Cleaver'},
    [216] = {'Edifier', 'Overseer', 'Ravager Chariot', 'Vigilant Gear', 'Ironclad Observer', 'Ironclad Severer'},
    [217] = {'Edifier', 'Overseer', 'Ravager Chariot', 'Vigilant Gear', 'Ironclad Executioner'},
    [218] = {'Ironclad Smiter', 'Battle-Rigged Chariot', 'Long-Barreled Chariot'}, [253] = {'Ironclad Triturator', 'Impervious Chariot', 'Refitted Chariot'},
    [254] = {'Ironclad Sunderer', 'Assailer Chariot', 'Rencounter Chariot'}, [255] = {'Shinryu'}}
V.ABY_SIDEPIC = {}
V.ABY_STYLES = {'duo', 'plate', 'stone', 'plain'}
function V.draw_aby(now, ff, fy, help)
    local o, og = ui.texts.aby, ui.texts.abygain
    if not o then return end
    V.aby_load()
    local left = V.aby.ends and V.aby.ends - os.time()
    if demo then left = ({842, 422, 182})[floor(now / 30) % 3 + 1] - floor(now) % 30 end   -- 30s each: calm, amber, red
    if not left or left <= 0 or not (demo or ABY_ZONES[zone_id() or 0]) then off(o); off(og); for _, q in ipairs(ui.abyp or {}) do off(q) end; return end
    local str = ('%d:%02d'):format(floor(left / 60), left % 60)
    -- 5.13: calm until it matters. Over 10 minutes left: a steady, soft ice blue. 10 to 5 minutes: it warms to amber
    -- (a slow, gentle breath). Last five minutes: the burning red flame, flickering, with a white-hot flash now and then.
    local r, g, b
    if left >= 300 then
        local w = math.max(0, math.min(1, (600 - left) / 60))                     -- 10:00 -> 9:00 blends blue into amber
        local breath = left < 600 and (0.92 + 0.08 * math.sin(now * 1.6)) or 1
        r = floor((150 + (255 - 150) * w) * breath)
        g = floor((215 + (190 - 215) * w) * breath)
        b = floor((255 + (80 - 255) * w) * breath)
    else
        local f = 0.5 + 0.5 * math.sin(now * 9) * (0.75 + 0.25 * math.sin(now * 17))   -- a flame: quick flicker
        r, g, b = 255, floor(40 + 140 * f), floor(10 + 40 * f * f)
        if math.sin(now * 4.5) > 0.6 then r, g, b = 255, 255, 230 end              -- a white-hot flash now and then
    end
    local size = ff + (big and 4 or 6)
    local cx = geo.mx + geo.ms / 2
    local y = V.below(fy, ff)
    if help then y = y + floor(ff * 1.8) end
    local label = str
    local tw = #label * size * 0.62
    local tx, ty                                                          -- where the words go (top left)
    -- 5.15: how it looks (right-click > Abyssea Timer, or //mmp abystyle): all centred under the map.
    --   duo   the zone's boss on the left, its Caturae / Iron Giants (or other NMs) on the right, changing every 8 seconds
    --   plate the time on a plate in the zone's colour, the boss on its left
    --   stone a small traverser stone beside the time
    --   plain just the time
    local zid = zone_id()
    if demo and not ABY_ZONES[zid or 0] then zid = V.ABY_DEMO[floor(now / 30) % #V.ABY_DEMO + 1] end    -- demo: where you are, or each zone in turn
    local style = set.abystyle or 'duo'
    local boss = V.ABY_BOSS[zid or 0]
    if not boss and (style == 'duo' or style == 'plate') then style = 'stone' end
    local PL = ui.abyp or {}
    local cx2 = geo.mx + geo.ms / 2                                       -- centred, on the big map too
    local yy = big and fy + floor(ff * 1.8) or y
    local used = {}
    local function show(i) used[i] = true; return PL[i] end
    local tx, ty
    if style == 'plate' then
        local acc = boss[2]
        local h = floor(size * 1.9)
        local bs = floor(h * 1.3)
        local padx = floor(size * 0.55)
        local w = floor(bs * 0.8 + tw + padx * 2)
        local px = floor(cx2 - w / 2)
        local py = yy + floor(size * 0.7) - floor(h / 2)
        local rr, rg, rb = acc[1], acc[2], acc[3]
        if left < 300 then local k = 0.5 + 0.5 * math.sin(now * 4); rr, rg, rb = 255, floor(70 + 60 * k), floor(40 + 20 * k) end
        tint(show(1), 235, floor(acc[1] * 0.14), floor(acc[2] * 0.14), floor(acc[3] * 0.14)); put(PL[1], px, py, w, h)
        tint(show(2), 255, rr, rg, rb); put(PL[2], px, py, w, h)
        local bx, by = px - floor(bs * 0.12), py + h - bs + floor(h * 0.08)
        tint(show(3), 110, acc[1], acc[2], acc[3]); put(PL[3], bx - bs * 0.15, by - bs * 0.05, bs * 1.3, bs * 1.15)
        local f = V.aby_frame(boss, now, 'f')
        if f then skin(show(4), f); tint(PL[4], 255, 255, 255, 255); put(PL[4], bx, by, bs, bs) end
        tx, ty = px + bs * 0.8 + padx * 0.6, py + floor(h / 2) - floor(size * 0.72)
    elseif style == 'duo' then
        local acc = boss[2]
        local bs = floor(size * 2.7)
        local gap = floor(size * 0.35)
        local base = yy + floor(size * 0.75) + floor(bs / 2)              -- (5.15.1) centred on the time, level with it
        tx, ty = floor(cx2 - tw / 2), yy
        local lx, rx = tx - gap - bs, tx + tw + gap
        local lf = V.aby_frame(boss, now, 'i3')
        tint(show(3), 70, acc[1], acc[2], acc[3]); put(PL[3], lx - bs * 0.1, base - bs * 0.95, bs * 1.2, bs * 1.0)
        if lf then skin(show(4), lf); tint(PL[4], 255, 255, 255, 255); put(PL[4], lx, base - bs, bs, bs) end
        local list = V.ABY_SIDE[zid or 0]
        if list and #list > 0 then
            local k = floor(now / 8) % #list + 1
            local t = now % 8
            local fade = t < 0.5 and t / 0.5 or t > 7.5 and (8 - t) / 0.5 or 1        -- each fades in and out
            local side = V.ABY_SIDEPIC[list[k]] or {list[k]}
            V.ABY_SIDEPIC[list[k]] = side
            local rf = V.aby_frame(side, now, 'i1')
            tint(show(5), floor(70 * fade), acc[1], acc[2], acc[3]); put(PL[5], rx - bs * 0.1, base - bs * 0.95, bs * 1.2, bs * 1.0)
            if rf then skin(show(6), rf); tint(PL[6], floor(255 * fade), 255, 255, 255); put(PL[6], rx, base - bs, bs, bs) end
        end
    elseif style == 'stone' then
        local ss = floor(size * 1.6)
        local gap = floor(size * 0.3)
        local whole = ss + gap + tw
        local sx = floor(cx2 - whole / 2)
        local pulse = 0.85 + 0.15 * math.sin(now * 2)
        tint(show(7), 255, floor(255 * pulse), floor(255 * pulse), 255); put(PL[7], sx, yy + floor(size * 0.65) - floor(ss / 2), ss, ss)
        tx, ty = sx + ss + gap, yy
    else
        tx, ty = floor(cx2 - tw / 2), yy
    end
    for i, q in ipairs(PL) do if not used[i] then off(q) end end
    write(o, label, tx, ty, size, r, g, b)
    local last
    for i = #V.aby.gains, 1, -1 do local e = V.aby.gains[i]; if now - e.t > 4 then table.remove(V.aby.gains, i) elseif not last then last = e end end
    if last then
        local age = now - last.t
        local gs = ('+%d:%02d'):format(floor(last.s / 60), last.s % 60)
        local gx = tx + tw + 10 + ((set.abystyle or 'duo') == 'duo' and V.ABY_SIDE[zid or 0] and floor(size * 3) or 0)
        local gy = ty - age * 7                                           -- rises as it fades
        write(og, gs, gx, gy, size - 1, floor(120 * (1 - age / 4)), 255, floor(140 * (1 - age / 4)))
    else off(og) end
end

---------------------------------------------------------------- 5.30: key items, under the map
-- Rabao: when your next Moglophone (Odyssey's key item, from the ??? by the moogle) can be had, its cooldown is 20 hours.
-- Mhaura: which Ambuscade primers you have (Volume One, Volume Two), so you know before you go to the tome.
-- The Moglophone's time comes from: the moment the key item turns up (+20 hours), what the moogle says when it's too early
-- ("not for another 3 hours").
V.KI_ZONE = {[247] = 'mog', [249] = 'primer'}
V.KI_MOG, V.KI_P1, V.KI_P2, V.MOG_COOL = 3212, 3052, 3053, 20 * 3600
V.ki = {t = -9, have = {}, mt = -99}
function V.ki_scan(now)
    if now - V.ki.t < 1.5 then return end
    V.ki.t = now
    local have = {}
    for _, id in pairs(windower.ffxi.get_key_items() or {}) do have[id] = true end
    local was = V.ki.have[V.KI_MOG]
    if V.ki.known and not was and have[V.KI_MOG] then set.mog_at = os.time() + V.MOG_COOL; save() end    -- it just came in
    V.ki.have, V.ki.known = have, true
    local p1, p2 = have[V.KI_P1] and 1 or 0, have[V.KI_P2] and 1 or 0
    local mg, mat = have[V.KI_MOG] and 1 or 0, floor(math.max(set.mog_at or 0, V.ki.mat or 0))
    local key = p1 .. p2 .. mg .. ':' .. mat
    if who and V.ki.wk ~= key then                                      -- (5.31) your primers and Moglophone, for your other characters' maps: numbers only
        if not windower.dir_exists(windower.addon_path .. 'data') then windower.create_dir(windower.addon_path .. 'data') end
        local f = io.open(windower.addon_path .. 'data/ki_' .. who .. '.lua', 'w')
        if f then f:write(('return {p1 = %d, p2 = %d, mog = %d, mat = %d, at = %d}\n'):format(p1, p2, mg, mat, os.time())); f:close(); V.ki.wk = key end
    end
end
V.DEMO_PARTY = {{'Lyrin', 1, 1, 1, 0}, {'Davos', 1, 0, 0, -1}, {'Mikel', 1, 1, 0, 5400}, {'Seren', 1, 0, 0, 0}, {'Orla', 1, 1, 1, 0}}   -- (mog at: -1 ready, 0 not known, else seconds from now)
function V.ki_party(now)                          -- (5.31) you and your characters in the party (those whose map wrote a primer file), and their primers
    if V.ki.pt and now - V.ki.pt < 2 and not demo then return V.ki.party end
    V.ki.pt = now
    local out = {{who or 'You', V.ki.have[V.KI_P1] and 1 or 0, V.ki.have[V.KI_P2] and 1 or 0, V.ki.have[V.KI_MOG] and 1 or 0, floor(math.max(set.mog_at or 0, V.ki.mat or 0))}}
    if demo then
        out[1] = {who or 'You', 1, 0, 0, os.time() + 3 * 3600 + 720}
        for _, q in ipairs(V.DEMO_PARTY) do out[#out + 1] = {q[1], q[2], q[3], q[4], q[5] > 0 and os.time() + q[5] or q[5] < 0 and os.time() - 60 or 0} end
    else
        local pt = windower.ffxi.get_party() or {}
        for i = 1, 5 do
            local m = pt['p' .. i]
            local n = m and m.name
            if type(n) == 'string' and n:match('^%a+$') and n ~= who then
                local f = loadfile(windower.addon_path .. 'data/ki_' .. n .. '.lua')
                if f then
                    setfenv(f, {})                         -- data only: nothing in it can run anything
                    local ok, t = pcall(f)
                    if ok and type(t) == 'table' then out[#out + 1] = {n, tonumber(t.p1) == 1 and 1 or 0, tonumber(t.p2) == 1 and 1 or 0, tonumber(t.mog) == 1 and 1 or 0, tonumber(t.mat) or 0} end
                end
            end
        end
    end
    V.ki.party = out
    return out
end
function V.kin_off() for _, q in ipairs(ui.kin or {}) do off(q) end end
function V.kitip_off() for _, q in ipairs(ui.kitip or {}) do off(q) end end
-- (5.31.3) a box of coloured lines beside the map: below it if there's room, else above, else to the right, else the left, never over it
function V.kitip_show(lines)
    local T = THEMES.list[set.theme] or THEMES.list.slate
    local fs = max(9, geo.fs)
    local len = 0
    for _, l in ipairs(lines) do len = max(len, #l[1]) end
    local w, lh = floor((len + 2) * fs * 0.62), floor(fs * 1.5 + 2)
    local h = lh * #lines
    local sw = windower.get_windower_settings()
    local kb = V.ki_box or {geo.x, geo.y, geo.x + geo.w, geo.y + geo.h}
    local x0, y0 = min(geo.x, kb[1]), min(geo.y, kb[2])
    local x1, y1 = max(geo.x + geo.w, kb[3]), max(geo.y + geo.h, kb[4])
    local cx = floor((x0 + x1) / 2 - w / 2)
    local x, y
    if y1 + 6 + h <= sw.ui_y_res then x, y = cx, y1 + 6
    elseif y0 - 6 - h >= 0 then x, y = cx, y0 - 6 - h
    elseif x1 + 8 + w <= sw.ui_x_res then x, y = x1 + 8, floor((y0 + y1) / 2 - h / 2)
    else x, y = x0 - 8 - w, floor((y0 + y1) / 2 - h / 2) end
    x, y = max(0, min(sw.ui_x_res - w, x)), max(0, min(sw.ui_y_res - h, y))
    for i, o in ipairs(ui.kitip) do
        local l = lines[i]
        if l then
            if not o.bgset then
                wtext.set_bg_color(o.n, 235, T.bg[1], T.bg[2], T.bg[3]); wtext.set_bg_border_size(o.n, 2); wtext.set_bg_visibility(o.n, true); o.bgset = true
            end
            write(o, ' ' .. l[1] .. (' '):rep(len - #l[1] + 1), x, y + (i - 1) * lh, fs, l[2], l[3], l[4])
        else off(o) end
    end
end
function V.mog_file() end
function V.mog_chunk(id, data)                    -- the moogle's menu, when you ask him yourself
    if zone_id() ~= 247 then return end
    if id == 0x034 then
        local function u16(i) return data:byte(i) + data:byte(i + 1) * 256 end
        V.ki.menu = #data >= 46 and u16(41) == 151 and u16(45) == 2001
        return
    end
    if not V.ki.menu or #data < 16 then return end
    local function u32(i) return data:byte(i) + data:byte(i + 1) * 256 + data:byte(i + 2) * 65536 + data:byte(i + 3) * 16777216 end
    local kind, n, unit = u32(5), u32(9), u32(13)
    if not (n > 0 and n <= 60 and (unit == 1 or kind == 2 and (unit == 2 or unit == 0 and n <= 20))) then return end
    local size, now = unit == 0 and 3600 or unit == 1 and 60 or 1, os.time()
    local at = set.mog_at or 0
    if not (at >= now + n * size and at <= now + (n + 1) * size) then set.mog_at = now + n * size + 3; save() end   -- (he rounds down)
end
function V.span(s)
    if s >= 3600 then return ('%dh %02dm'):format(floor(s / 3600), floor(s % 3600 / 60)) end
    return ('%dm %02ds'):format(floor(s / 60), s % 60)
end
function V.draw_ki(now, ff, fy, help)
    local P, A, B = ui.kip or {}, ui.texts.ki1, ui.texts.ki2
    local kind = V.KI_ZONE[zone_id() or 0]
    if demo and not kind then kind = floor(now / 10) % 2 == 0 and 'mog' or 'primer' end
    if not (kind and set.kiline and A) or V.KI_ZONE[V.peek or 0] == nil and V.peek then for _, q in ipairs(P) do off(q) end; off(A); off(B); V.kin_off(); V.kitip_off(); V.ki_box = nil; return end
    V.ki_scan(now)
    local size = ff + (big and 3 or 4)
    local is = floor(size * 2.9)                                         -- icon size
    local y = V.below(fy, ff) + floor(size * 0.5)
    if help then y = y + floor(ff * 1.8) end
    if big then y = fy + floor(ff * 1.8) end
    y = y + floor(size * 0.9)                                            -- (5.30.1) room for the bigger pictures
    local cx = geo.mx + geo.ms / 2
    local mid = y + floor(size * 0.7)                                    -- the words' middle, the icons centred on it
    V.ki_box = {floor(cx - size * 12), y - floor(size * 1.5), floor(cx + size * 12), y + floor(size * 4.5)}
    local function inside(x0, y0, w, h) return hover and mouse.x >= x0 and mouse.x < x0 + w and mouse.y >= y0 and mouse.y < y0 + h end
    local tip
    if kind == 'mog' then
        off(B); V.kin_off()
        local has, label, r, g, b, about, ready, asleep
        local at = math.max(set.mog_at or 0, V.mog_file(now) or 0)
        local left = at - os.time()
        if demo then has, left, at = false, 3 * 3600 + 720 - floor(now) % 60, os.time() + 3 * 3600 + 720 end
        if not demo and V.ki.have[V.KI_MOG] then
            has, label, r, g, b = true, 'Have It', 170, 240, 140
            about = 'Moglophone: You Have One'; ready = true                 -- (5.31.3) he sounds his horn when you have it, too
        elseif left > 0 then
            label, r, g, b = V.span(left), 255, 225, 150
            about = 'Next Moglophone: ' .. os.date('%H:%M', at) .. ' (' .. V.span(left) .. ')'; asleep = true
        elseif at > 0 then
            local k = 0.85 + 0.15 * math.sin(now * 2.5)
            label, r, g, b = 'Ready', floor(150 * k), floor(255 * k), floor(150 * k)
            about = 'Moglophone: Ready At The ???'; ready = true
        else
            label, r, g, b = 'Ask The ???', 215, 215, 215
            about = 'Moglophone: Time Not Known Yet\nAsk At The ??? Once To Learn It'
        end
        local tw = #label * size * 0.6
        local is = floor(is * 1.6)                                       -- (the moogle and his megaphone, big enough to read)
        local whole = is + floor(size * 0.3) + tw
        local x0 = floor(cx - whole / 2)
        local n = floor(now / 0.29) % 8 + 1                              -- his idle (floating, wings going), a frame at a time
        local z = is
        if ready then n, z = 25 + floor(now / 0.1) % 24, floor(is * 1.6) end    -- (5.31) ready: he raises the horn and sounds off, like Excenmille's Stag Cry
        if asleep then n, z = 101 + floor(now / 0.15) % 16, floor(is * 1.6) end -- (5.32) cooling down: asleep, lying back in the air, the game's sleep Z's drifting up
        for i = 1, #P do if i ~= n then off(P[i]) end end
        tint(P[n], 255, 255, 255, 255); put(P[n], floor(x0 + is / 2 - z / 2), floor(mid - z / 2), z, z)
        write(A, label, x0 + is + floor(size * 0.3), y, size, r, g, b)
        if inside(x0, mid - is / 2, whole, is) then
            local lines = {}                                             -- (5.31.3) its own box beside the map, coloured: have it green, don't red, not known grey
            for ln in (about .. '\n'):gmatch('(.-)\n') do lines[#lines + 1] = {ln, 255, 235, 170} end
            local party = V.ki_party(now)
            if #party >= 2 then
                lines[#lines + 1] = {'', 255, 255, 255}
                for _, q in ipairs(party) do
                    if q[4] == 1 then lines[#lines + 1] = {q[1] .. ': Have It', 170, 240, 140}
                    elseif (q[5] or 0) <= 0 then lines[#lines + 1] = {q[1] .. ': Missing (Time Not Known)', 150, 150, 150}
                    elseif q[5] - os.time() > 0 then lines[#lines + 1] = {q[1] .. ': Missing (Ready In ' .. V.span(q[5] - os.time()) .. ')', 255, 110, 100}
                    else lines[#lines + 1] = {q[1] .. ': Missing (Ready Now)', 255, 110, 100} end
                end
            end
            V.kitip_show(lines)
        else V.kitip_off() end
    else
        V.kitip_off()
        for i = 1, 8 do off(P[i]) end
        for i = 25, 48 do off(P[i]) end
        for i = 101, 116 do off(P[i]) end
        local party = V.ki_party(now)
        V.kin_off()
        local zn = demo and ('d' .. floor(now / 10)) or zone_id()
        if V.bk_zone ~= zn then V.bk_zone, V.bk_t0 = zn, now end           -- (5.31) just arrived: the books you have open up (again)
        local f = floor(now / 0.2) % 8                                   -- the books float (their own idle), bobbing a little
        local h1, h2 = V.ki.have[V.KI_P1], V.ki.have[V.KI_P2]
        if demo then h1, h2 = true, false end
        local l1, l2 = 'Vol. 1', 'Vol. 2'
        local is = floor(is * 1.3)
        local tw = #l1 * size * 0.6
        local gap = floor(size * 1.6)
        local one = is + floor(size * 0.25) + tw
        local x0 = floor(cx - (one * 2 + gap) / 2)
        local function vol(i, base, txt, x, has)
            local n, z = base + f, is
            V.bk_got = V.bk_got or {}                                    -- (5.35) a book you have opens and stays open, its pages turning, for as long as you have it
            if not has then V.bk_got[i] = nil elseif not V.bk_got[i] or V.bk_got[i] < V.bk_t0 then V.bk_got[i] = now end
            local el = has and now - V.bk_got[i] - 0.6 - (i - 1) * 0.35 or -1
            if el >= 0 then
                local o, fl = (i == 1 and 49 or 63), (i == 1 and 77 or 89)
                if el < 1.3 then n = o + math.min(13, floor(el / 1.3 * 14)) else n = fl + floor((el - 1.3) / 0.1) % 12 end      -- opening (1.3s), then the pages
                z = floor(is * 1.6)
            end
            local all = #party >= 2                                      -- (5.31) every one of your characters here has it: the book pulses
            for _, q in ipairs(party) do if q[i + 1] ~= 1 then all = false end end
            if all then z = floor(z * (1 + 0.09 * math.sin(now * 5))) end
            for j = 0, 7 do off(P[base + j]) end
            for j = (i == 1 and 49 or 63), (i == 1 and 62 or 76) do off(P[j]) end
            for j = (i == 1 and 77 or 89), (i == 1 and 88 or 100) do off(P[j]) end
            local pic = P[n]
            if has then tint(pic, 255, 255, 255, 255) else tint(pic, 110, 150, 150, 150) end
            local bob = floor(math.sin(now * 2.2 + i * 1.7) * size * 0.18 + 0.5)
            put(pic, floor(x + is / 2 - z / 2), floor(mid - z / 2) + bob, z, z)
            local r, g, b = 170, 240, 140
            if not has then r, g, b = 150, 150, 150 end
            write(txt, (i == 1 and l1 or l2), x + is + floor(size * 0.25), y, size, r, g, b)
            if #party >= 2 then                                          -- the names under it: green has it, grey doesn't (rows of three)
                local fs = floor(size * 0.72)
                local base = (i - 1) * 6
                local gapw, maxw = floor(fs * 1.1), one + floor(size * 1.6)
                local rows, cur, cw = {}, {}, 0                          -- names in rows, each row no wider than the book and its label
                for k, q in ipairs(party) do
                    local w = floor(#q[1] * fs * 0.62)
                    if #cur > 0 and cw + gapw + w > maxw then rows[#rows + 1] = {cur, cw}; cur, cw = {}, 0 end
                    cw = cw + (#cur > 0 and gapw or 0) + w; cur[#cur + 1] = {k, q, w}
                end
                if #cur > 0 then rows[#rows + 1] = {cur, cw} end
                for ri, row in ipairs(rows) do
                    local nx = x + floor((one - row[2]) / 2)
                    local ny = mid + floor(is / 2) + floor(size * 0.2) + (ri - 1) * floor(fs * 1.35)
                    for _, e in ipairs(row[1]) do
                        local k, q, w = e[1], e[2], e[3]
                        if q[i + 1] == 1 then write(ui.kin[base + k], q[1], nx, ny, fs, 170, 240, 140) else write(ui.kin[base + k], q[1], nx, ny, fs, 135, 135, 135) end
                        nx = nx + w + gapw
                    end
                end
            end
            V.bk_hit[i] = {x, mid - is / 2, x + one, mid + is / 2}       -- (5.35) right-click a book to pick which volumes show
            if inside(x, mid - is / 2, one, is) then tip = 'Ambuscade Primer Volume ' .. (i == 1 and 'One' or 'Two') .. (has and ': You Have It' or ': Missing\nGorpa-Masorpa, Here In Mhaura') .. '\nRight-Click: Choose Which Volumes Show' end
        end
        V.bk_hit = {}
        local which = set.primers or 'both'                              -- (5.30.3) some only ever do Vol. 1 (or Vol. 2)
        if which == 'both' then
            vol(1, 9, A, x0, h1)
            vol(2, 17, B, x0 + one + gap, h2)
        else
            local i = which == '2' and 2 or 1
            local xs = floor(cx - one / 2)
            for k = (i == 1 and 17 or 9), (i == 1 and 24 or 16) do off(P[k]) end
            off(i == 1 and B or A)
            for k = 49, #P do off(P[k]) end
            vol(i, i == 1 and 9 or 17, i == 1 and A or B, xs, i == 1 and h1 or h2)
        end
    end
    return tip
end

---------------------------------------------------------------- keeping up
local function visible() return set.show and (demo or (who and zone_id() and me_mob())) and true or false end
local function follow()                            -- the zone and floor you're in (or the zone Go To is showing you)
    local z = V.peek or zone_id()
    if V.SORTIE.now ~= set.sortie or V.SORTIE.plain ~= set.sortieplain then               -- another view of Sortie was picked (or came with a sync)
        V.SORTIE.apply(TABLE, MARKS, set.sortie, set.sortieplain); set.sortie = V.SORTIE.now
        if V.SORTIE.zones[z] then V.zone = nil end
    end
    if z ~= V.zone then
        V.zone, V.manual, V.floor = z, false, nil
        around, scans, track = {}, {}, nil
        if z and not V.peek then V.zz_enter(z) end
        if not V.peek then V.limbus_named = nil end
        if V.fitting then V.fit_end('cancel') end
        if TABLE[z] and TABLE[z][1] and TABLE[z][1].where then V.fit_load() end
        set_rec(nil)
        load_places(z); V.load_marks(z)
        dirty = true
        if V.peek then V.floor = true; V.cx, V.cy = 256, 256; if TABLE[z] then set_rec(TABLE[z][1]); V.ri = 1 end end
    end
    if V.floor then return end
    local me = me_mob()
    if not me then return end
    local r = rec_at(z, me.x, me.y, me.z)
    if r and r ~= V.rec then
        set_rec(r)
        for i, q in ipairs(TABLE[z]) do if q == r then V.ri = i end end
    elseif not V.rec and not r and TABLE[z] then set_rec(TABLE[z][1]); V.ri = 1 end      -- no answer for this spot: the first map
end

-- cutting pieces: as much as a frame can spare while you're waiting for them, less for the ones got ready ahead of time
local function cut_some(now)
    if not DAT.busy() then return false end
    local waiting = (V.missing or 0) > 0
    if not in_focus and now - (V.cut_t or 0) < 0.1 then return false end
    V.cut_t = now
    return DAT.work(in_focus and (waiting and 3 or 1) or 1.5)
end
local t_scan, t_draw, t_ask, t_send, t_floor, shown = 0, 0, 0, 0, 0, false
local sent = ''
windower.register_event('prerender', function()
    local now = os.clock()
    if save_at and now > save_at then save_now() end
    if V.own and who then V.own.tick(now, zone_id()) end
    if now - t_floor > 0.4 then
        t_floor = now
        if not who then load_settings(); dirty = true end
        if who then open_log() end
        in_focus = not windower.has_focus or windower.has_focus() ~= false
        -- tell your other windows where you are, so they can show you when you're too far for them to see
        local me = who and not demo and windower.ffxi.get_mob_by_target('me')
        local z = windower.ffxi.get_info()
        if me and z and now - t_send > 0.75 then
            local mdl = {}
            for i = 1, 9 do mdl[i] = type(me.models) == 'table' and me.models[i] or 0 end
            local m = ('mmp|p|%s|%d|%.1f|%.1f|%.1f|%.2f|%d|%s'):format(who, z.zone, me.x, me.y, me.z, me.facing or 0, me.status or 0, table.concat(mdl, ','))
            if m ~= sent or now - t_send > 4 then sent, t_send = m, now; windower.send_ipc_message(m) end
        end
        if visible() then follow() end
    end
    if who and not demo and now - (V.kept or 0) > 2 then     -- (with the map hidden too, so nothing's missed)
        V.kept = now
        local z, me = zone_id(), me_mob()
        if z and me then
            V.seen_load(who)
            if not visible() then V.see_all(windower.ffxi.get_mob_array(), me, z) end
            if V.tell then V.tell(now, z) end
            V.seen_save(now)
        end
    end
    if not visible() then
        if shown then shown = false; V.close_menu(); DAT.drop(); destroy(); geo = nil end
        return
    end
    if not V.zone then t_floor = 0; return end      -- between two zones: nothing to draw until it knows where you are
    if not shown then shown, dirty = true, true end
    if V.keep_top then V.keep_top(now) end
    if V.remake and not VEIL.on then V.remake = nil; destroy(true); dirty = true end       -- (another number of pictures: see pan.lua)
    if dirty and not (V.want_x and ui) then layout() end
    V.glide(); V.fit_menu()
    if V.asked and now - V.asked.t > 5 then
        chat('The game didn\'t start tracking ' .. V.asked.name .. '. It may be too far for your job\'s wide scan.'); V.asked = nil
    end
    if V.scanning and V.scan_at and V.scan_at >= V.scanning and now - V.scan_at > 1 then
        local all, new, off_map = 0, 0, 0
        for i, s in pairs(scans) do
            all = all + 1
            if V.elsewhere(s) then off_map = off_map + 1 end
            local seen = false
            for _, a in ipairs(around) do if a.i == i then seen = true end end
            if not seen and not V.elsewhere(s) then new = new + 1 end
        end
        V.scanning = nil
        chat(('Wide scan found %d. %s%s Ringed for 20 seconds.'):format(all, new == 0 and 'Nothing you couldn\'t already see.' or new .. ' you couldn\'t see before.', off_map > 0 and (' %d left out: they\'re on other maps of this zone.'):format(off_map) or ''))
    elseif V.scanning and now - V.scanning > 5 then
        V.scanning = nil
        chat('The game didn\'t answer the wide scan.' .. (track and ' You\'re tracking ' .. (track.name or 'something') .. ': try Stop Tracking first.' or ' Nothing in range, or it wants a moment between scans.'))
    end
    if VEIL.on and (ui and V.placed and now - VEIL.on > 0.25 and (V.missing or 0) == 0 and (V.loading or 0) == 0 or now - VEIL.on > 1.2) then lift() end
    if measure() then dirty = true end
    if in_focus and ZONEPIC.work(0.003) then dirty = true end
    if cut_some(now) and (V.missing or 0) > 0 then V.redo = true end
    if V.redo and now - (V.redo_t or 0) > (V.later and 0.02 or 0.1) then V.redo, V.redo_t = false, now; place('fill') end
    if V.rec and #(TABLE[V.zone] or {}) > 1 and now - t_ask > 0.15 then t_ask = now; for _ = 1, 3 do ask_places() end end
    if V.rescan then V.rescan, t_scan = nil, 0 end
    if ui and geo and V.rec and geo.ms > 0 and V.zoom_tick(now) then place(); t_draw = 0 end
    if in_focus then V.pan.work() end
    if now - t_scan > (in_focus and 0.5 or 1.2) then t_scan = now; step('look_around', scan_mobs) end
    -- everything about 15 times a second (less if there's a great deal of it), and in the frames between it goes along with the map
    local every = not in_focus and 0.3 or set.pan == false and 0.08 or max(0.066, min(0.15, (V.draw_ms or 0.002) * 12))
    if now - t_draw >= every then
        t_draw = now
        step('draw', draw)
        V.draw_ms = (V.draw_ms or 0.002) * 0.9 + (os.clock() - now) * 0.1
    elseif in_focus and ui and geo and V.rec and geo.ms > 0 and V.pan.at() and VEIL.T.ui and not V.slide(now) then
        t_draw = 0
    end
end)

---------------------------------------------------------------- the game's wide scan
local function short(s, i) local a, b = s:byte(i, i + 1); local n = a + b * 256; return n > 32767 and n - 65536 or n end
local function float(s, i)
    local a, b, c, d = s:byte(i, i + 3)
    local e = d % 128 * 2 + floor(c / 128)
    if e == 0 or e == 255 then return 0 end
    return (d > 127 and -1 or 1) * (1 + (c % 128 * 65536 + b * 256 + a) / 8388608) * 2 ^ (e - 127)
end
local scan_t = 0
-- Wide scan only says where something is, not how high, and squeezes its name ("QiqirnEnterpris"). The spawn list knows both.
local born = {}
local function slug(s) return (s:lower():gsub('[^%l%d]', '')) end
local function alike(a, b) return #a > 2 and #b > 2 and (a:sub(1, #b) == b or b:sub(1, #a) == a) end
local function spawn_of(i, name)
    if born.zone ~= V.zone then
        born = {zone = V.zone, names = {}, at = {}}
        local ok, all = pcall(require, 'spawns')
        local z = ok and all[V.zone]
        for n in (z and z[1] or ''):gmatch('[^|]+') do born.names[#born.names + 1] = n end
        for a, more, n, at in (z and z[2] or ''):gmatch('(%d+)%+?(%d*):(%d+):?([^;]*);') do
            local e = {name = born.names[tonumber(n)]}
            local x, y, h = at:match('(%-?%d+),(%-?%d+),(%-?%d+)')
            if x then e.x, e.y, e.z = tonumber(x), tonumber(y), tonumber(h) end
            for k = tonumber(a), tonumber(a) + (tonumber(more) or 0) do born.at[k] = e end
        end
    end
    local e, k = born.at[i], slug(name)
    if e and e.name and alike(slug(e.name), k) then return e.name, e end
    if #k >= 12 then for _, n in ipairs(born.names) do if alike(slug(n), k) then return n end end end
    return name
end
V.spawn_of = spawn_of
function V.spawn_at() return born.at or {} end     -- index -> {name, x, y, z}: the zone's spawn list (after spawn_of)
function V.spawn_names()                           -- index -> name, of everything on the zone's spawn list
    spawn_of(0, '')
    local t = {}
    for i, e in pairs(born.at) do t[i] = e.name end
    return t
end
-- which of the zone's maps a thing is on: false while that isn't known
local function floor_of(e)
    if e.floor == nil then
        e.floor = false
        for _, d in ipairs(e.z and #(TABLE[V.zone] or {}) > 1 and AROUND or {}) do
            local q = rec_at(V.zone, e.x + d[1], e.y + d[2], e.z)
            if q then e.floor = q; break end
        end
    end
    return e.floor
end
V.floor_of = floor_of
function V.elsewhere(s)                            -- known to be on another map than the one shown
    local e = s.home
    if not e then return false end
    local q = floor_of(e)
    return q and q ~= V.rec or false
end
function V.mount_note(how, v)                     -- which mount the game says you're on (data/mounts_<name>.txt: the last few), to check the numbers
    local p = windower.ffxi.get_player()
    if not p then return end
    local path = windower.addon_path .. 'data/mounts_' .. p.name .. '.txt'
    local old, f = {}, io.open(path, 'r')
    if f then for l in f:lines() do old[#old + 1] = l end; f:close() end
    while #old > 30 do table.remove(old, 1) end
    local ok, r = pcall(function() return require('resources').mounts[v - 1] end)
    old[#old + 1] = ('%s %s %d = %s'):format(os.date('%H:%M:%S'), how, v, ok and r and (r.en or r.english) or '?')
    f = io.open(path, 'w')
    if f then f:write(table.concat(old, '\n') .. '\n'); f:close() end
end
windower.register_event('outgoing chunk', function(id, data)
    if id == 0x01A and #data >= 0x0E and data:byte(0x0B) + data:byte(0x0C) * 256 == 0x1A then        -- you called a mount
        local me = windower.ffxi.get_mob_by_target('me')
        if me then V.mounts[me.index] = data:byte(0x0D) + data:byte(0x0E) * 256 + 1; V.mount_note('called', V.mounts[me.index]) end
    end
end)
-- Temenos / Apollyon: the game names the floor you're on ("NW_Floor_#2", "North_Tower_F1") in its Limbus display (0x075)
function V.limbus_key(name)
    local n = (name or ''):lower()
    local b = n:match('_b(%d)')
    if b and n:find('^cent') then return 'TCB' .. b end
    local f = n:match('#(%d)') or n:match('_f(%d)') or n:match('(%d)$')
    if not f then return nil end
    for _, w in ipairs({{'nw', 'ANW'}, {'sw', 'ASW'}, {'ne', 'ANE'}, {'se', 'ASE'}}) do if n:find('^' .. w[1] .. '_') then return w[2] .. f end end
    for _, w in ipairs({{'north', 'TN'}, {'west', 'TW'}, {'east', 'TE'}, {'cent', 'TC'}}) do if n:find('^' .. w[1]) then return w[2] .. f end end
    return nil
end
windower.register_event('incoming chunk', function(id, data)
    if id == 0x075 and #data >= 84 then
        local nm = data:sub(65, 84):match('^[%w_#]+')
        local k = nm and V.limbus_key(nm)
        if k and k ~= V.limbus_named then V.limbus_named = k; t_floor = 0 end
    end
    if id == 0x063 then pcall(V.aby_buff, data) end
    if id == 0x034 or id == 0x05C then pcall(V.mog_chunk, id, data) end
    if id == 0x037 and #data >= 0x5C then                -- your own state: the mount you're on (its number + 1; 0 on a chocobo)
        local me = windower.ffxi.get_mob_by_target('me')
        local v = data:byte(0x5C)
        if me and v > 0 then
            if V.mounts[me.index] ~= v then V.mount_note('0x037', v) end
            V.mounts[me.index] = v
        end
    end
    if id == 0x067 and #data >= 0x1C and data:byte(5) % 64 == 2 then      -- you: what your own chocobo looks like
        local me = windower.ffxi.get_player()
        if me and me.index == data:byte(7) + data:byte(8) * 256 then
            local b = data:byte(0x19) + data:byte(0x1A) * 256
            V.birds[me.index] = b
            if b > 0 then V.own_bird(me.name, b) end
        end
    end
    if id == 0x00D and #data >= 0x38 and floor(data:byte(0x0B) / 4) % 2 == 1 then V.birds[data:byte(9) + data:byte(10) * 256] = data:byte(0x35) + data:byte(0x36) * 256 end      -- someone else's
    if id == 0x00D and #data >= 0x48 and data:byte(0x0B) % 0x20 >= 0x10 then       -- someone's looks changed: which mount (if any)
        local b1, b2 = data:byte(0x45), data:byte(0x46)
        V.mounts[data:byte(9) + data:byte(10) * 256] = math.floor(b1 / 16) + (b2 % 16) * 16
    end
    if id == 0x0F4 and #data >= 28 then
        local me = windower.ffxi.get_mob_by_target('me')
        if not me then return end
        if os.clock() - scan_t > 5 then scans = {} end            -- the first of a new scan
        scan_t = os.clock(); V.scan_at = scan_t
        local i = data:byte(5) + data:byte(6) * 256
        local m = windower.ffxi.get_mob_by_index(i)                -- the full name, if the game has it (the scan squeezes it: "SlimeMold")
        local said = data:sub(13, 28):gsub('%z.*', '')
        local full, home = spawn_of(i, m and m.name and m.name ~= '' and m.name or said)
        scans[i] = {npc = data:byte(8) % 8 == 1, x = me.x + short(data, 9), y = me.y + short(data, 11), name = full, home = home}
    elseif id == 0x00E and #data >= 11 then        -- something left: the body's gone
        if floor(data:byte(11) / 32) % 2 == 1 then V.body_gone(data:byte(9) + data:byte(10) * 256) end
    elseif id == 0x038 and #data >= 18 then        -- fading away
        if data:sub(13, 16) == 'kesu' then V.body_gone(data:byte(17) + data:byte(18) * 256) end
    elseif id == 0x0F5 and #data >= 24 then
        local i, st = data:byte(19) + data:byte(20) * 256, data:byte(21)
        if st == 1 and i > 0 then
            local s = scans[i]
            local m = windower.ffxi.get_mob_by_index(i)
            track = {zone = V.zone, i = i, x = float(data, 5), y = float(data, 13), z = float(data, 9), name = s and s.name or m and m.name or ''}
            V.asked = nil
        elseif st == 2 then track = nil end
    end
end)

---------------------------------------------------------------- what the buttons and commands do
local function zoom_by(n, mx, my)
    local key = zoom_key()
    local old = zoom_step()
    local z = max(1, min(#ZOOM, V.pan.can() and old + n / 2 or old + n))
    V.free, V.settle = nil, nil
    if z == old then return end
    if big and mx and (V.manual or V.floor) then           -- keep the spot under the mouse under the mouse
        local s = geo.ms / (V.n * V.U)
        local ux, uy = (mx - geo.mx) / s + V.tx * V.U, (my - geo.my) / s + V.ty * V.U
        local s2 = geo.ms / V.zoom_wide(z)
        V.znow = true
        V.cx, V.cy = ux - (mx - geo.mx - geo.ms / 2) / s2, uy - (my - geo.my - geo.ms / 2) / s2
    end
    if not big then V.ref = nil end                -- a zoom of your own: shapes are matched to this from now on
    set[key] = z
    if not big then set.z1, set.z2, set.z4 = z, z, z end    -- the same zoom in every zone, whatever its map scale
    if not big and set.zone_zoom and V.zone and not V.peek then V.zz_put(V.zone, z) end      -- (and kept for this zone, when that's on)
    save()
    if V.znow then V.zoom_tick(os.clock()) end
    place('move'); t_draw = 0
end
local function center() V.free, V.settle = nil, nil; V.manual, V.floor = false, nil; t_floor = 0; dirty = true end
-- Zoom per zone (the magnifier beside the plate under the small map): on, each zone keeps the zoom you last set there and
-- puts it back when you come in again; off, one zoom everywhere. Kept per character with the other settings ("|zone=step|").
function V.zz_get(z) return tonumber((set.zz or ''):match('|' .. z .. '=([%d%.]+)|')) end
function V.zz_put(z, n)
    local l = (set.zz or '|'):gsub('|' .. z .. '=[%d%.]+|', '|')
    if l:sub(1, 1) ~= '|' then l = '|' .. l end
    set.zz = l .. z .. '=' .. n .. '|'
end
function V.zz_enter(z)
    local n = set.zone_zoom and V.zz_get(z)
    if n then set.z1, set.z2, set.z4 = n, n, n end
end
function V.zz_toggle()
    set.zone_zoom = not set.zone_zoom
    if set.zone_zoom and V.zone and not V.peek then V.zz_put(V.zone, set.z2) end
    save()
    pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set.zone_zoom and 'click.wav' or 'remove.wav'))
    chat(set.zone_zoom and 'Zoom per zone: on - each zone keeps the zoom you set there.' or 'Zoom per zone: off - one zoom for every zone.')
    dirty = true
end
function V.zz_over(x, y)
    local b = V.zz_btn
    return b and (x - b.x) ^ 2 + (y - b.y) ^ 2 <= b.r * b.r
end
local function toggle_big()
    V.close_menu(); V.free, V.settle = nil, nil
    big = not big; V.manual, V.floor = false, nil
    t_floor, dirty = 0, true
    destroy(true)                                  -- made again, so it's drawn over every other addon's pictures
    if big then set.show = true; require('ontop').focus() end
end
function V.sortie_colours(on)                     -- every sector in its own colour, or all alike
    set.sortieplain = not on; save(); dirty = true
    pcall(windower.play_sound, windower.addon_path .. (on and 'sounds/click.wav' or 'sounds/remove.wav'))
    chat('Sortie sector colours: ' .. (on and 'on.' or 'off.'))
end
function V.sortie_view(how)                        -- both floors at once, the whole floor you're on, or the game's little pieces
    set.sortie = how; save()
    V.manual, V.floor, t_floor = false, nil, 0; dirty = true
    pcall(windower.play_sound, windower.addon_path .. 'sounds/click.wav')
    chat('Sortie map: ' .. V.SORTIE.names[how] .. '.')
end
function V.paint(on, here)                         -- painted maps or the original ones: in this zone (it's remembered), or in every zone
    if here and V.zone then V.paint_in(V.zone, on); V.pack_forget(V.zone) else set.painted, set.paintin, set.packin = on, '|', '|' end
    save()
    local r = V.rec; V.rec = nil; set_rec(r); dirty = true
    pcall(windower.play_sound, windower.addon_path .. 'sounds/click.wav')
    chat('Map style: ' .. (on and 'Painted' or 'Original') .. (here and ' in this zone. The others stay as they are.' or on and ' in every zone that has one.' or ' in every zone.'))
end
function V.again() local r = V.rec; V.rec = nil; set_rec(r); dirty = true end
function V.pack_everywhere(name) set.pack, set.packin = name, '|'; V.again() end
function V.pack_here(name)                         -- 'same': as everywhere else
    if not V.zone then return end
    V.pack_forget(V.zone)
    if V.src and V.src[1] and V.src[1].painted then
        if name == 'same' then set.paintin = ((set.paintin or '|'):gsub('|' .. V.zone .. '=[01]|', '|')) else V.paint_in(V.zone, name == 'Painted') end
    end
    if name ~= 'same' and name ~= 'Painted' then set.packin = set.packin .. V.zone .. '=' .. name .. '|' end
    V.again()
end
local function next_pack()
    if #V.src < 2 then chat('This map only comes in one version here' .. (V.S and ' (' .. V.S.name .. ').' or '.')); return end
    V.si = V.si % #V.src + 1; V.S = V.src[V.si]
    if V.src[1].painted and V.zone then V.paint_in(V.zone, V.S.painted) end
    if V.zone then V.pack_forget(V.zone) end
    if not V.S.painted then set.pack = V.S.name end
    save()
    DAT.drop(); dirty = true
    chat('Map: ' .. V.pack_title(V.S.name) .. (V.src[1].painted and ' (in this zone).' or ' (used wherever it has one).'))
end
function V.show_map(r, x, y)                       -- that map of this zone, with a spot in the middle; your own map: as ever, only moved there
    V.free, V.settle = nil, nil
    local me = me_mob()
    local yours = me and V.floor_now('me', me.x, me.y, me.z) == r
    for i, q in ipairs(TABLE[V.zone] or {}) do if q == r then V.ri = i end end
    V.floor, V.manual = not yours or nil, yours or false
    V.cx, V.cy = to_px(r, x, y)
    set_rec(r); t_scan, dirty = 0, true
end
local function step_floor(n)
    local rs = TABLE[V.zone or -1]
    if not rs or #rs < 2 then return end
    V.ri = ((V.ri or 1) - 1 + n) % #rs + 1
    V.floor = true; V.cx, V.cy = 256, 256
    set_rec(rs[V.ri]); t_scan, dirty = 0, true
end
local function press(id)
    if id == 'x' then if big then toggle_big() else set.show = false; save(); chat('Map hidden. //mmp shows it again.') end
    elseif id == 'big' then toggle_big()
    elseif id == 'zin' then zoom_by(1) elseif id == 'zout' then zoom_by(-1)
    elseif id == 'me' then center() elseif id == 'maps' then next_pack()
    elseif id == 'set' then V.win_toggle()
    elseif id == 'next' then step_floor(1) elseif id == 'prev' then step_floor(-1) end
end

local function cap(s) return s == 'mine' and 'My Picture' or s:sub(1, 1):upper() .. s:sub(2) end
-- A bigger outline also zooms out to match, so every shape shows as much map at the same size. Worked out from how things
-- were before you started trying shapes, so going round them all brings you back exactly where you were.
local function set_shape(name)
    local old = SHAPES.half[set.shape] and set.shape or 'square'
    if not V.ref then V.ref = {shape = old, z1 = set.z1, z2 = set.z2, z4 = set.z4, x = set.x, y = set.y, size = set.size} end
    local R = V.ref
    local q = SHAPES.grow[name] / SHAPES.grow[R.shape]
    for _, k in ipairs({'z1', 'z2', 'z4'}) do
        local want, best, off_by = V.zoom_wide(R[k]) * q, R[k], nil
        for i = 1, #ZOOM, set.pan == false and 1 or 0.5 do
            local d = abs(math.log(V.zoom_wide(i) / want))
            if not off_by or d < off_by - 0.0001 then best, off_by = i, d end
        end
        set[k] = name == R.shape and R[k] or best
    end
    if R.x >= 0 and R.y >= 0 then                  -- and it stays centred where it was
        local d = R.size * (SHAPES.grow[R.shape] - SHAPES.grow[name]) / 2
        set.x, set.y = max(0, floor(R.x + d + 0.5)), max(0, floor(R.y + d + 0.5))
    end
    set.shape = name
end
function V.next_shape(n, quiet)
    local at = 1
    for i, s in ipairs(SHAPES.names) do if s == set.shape then at = i end end
    if n ~= 0 then set_shape(SHAPES.names[(at - 1 + n) % #SHAPES.names + 1]) end
    V.later, V.placed, V.free = nil, nil, nil
    save(); dirty = true
    if not quiet then chat('Shape: ' .. (SHAPES.title[set.shape] or cap(set.shape)) .. '.' .. (big and ' (The big map stays square.)' or '')) end
end

---------------------------------------------------------------- the right-click menu
local menu = nil                                   -- {lines = {{o = text, s =, run =}}, x, y, w, h, lh}
local function close_menu()
    if not menu then return end
    for _, l in ipairs(menu.lines) do wtext.delete(l.o.n) end
    for _, b in ipairs(menu.box) do prim.delete(b.n) end
    menu = nil; V.menu_open = false
end
-- Wide Scan, as the game's own menu asks for it. Only ever sent by a click here, from the window you clicked in.
local function ask_game(id, fields)
    if demo then chat('Not in demo mode.'); return end
    local packets = require('packets')             -- (a big file, so only read when it's first needed)
    packets.inject(packets.new('outgoing', id, fields))
end
local PAD = 7
-- the panel behind the menu and its border, sized to the words once Windower has drawn them
local function fit_menu()
    if not menu or menu.fitted then return end
    menu.age = (menu.age or 0) + 1
    if menu.age >= 2 then
        local w = wtext.get_extents(menu.lines[1].o.n)
        if type(w) == 'number' and w > 20 then menu.w = floor(w + PAD * 2 + (menu.iw or 0) + 0.5); menu.fitted = true end
        if menu.age > 30 then menu.fitted = true end
        if menu.fitted and not big and not menu.here and menu.x < geo.x then     -- left of the map: keep it close
            local dx = geo.x - menu.w - 12 - menu.x
            menu.x = menu.x + dx
            for _, l in ipairs(menu.lines) do write(l.o, l.o.s, l.o.x + dx, l.o.y, l.o.size, l.o.r, l.o.g, l.o.b) end
        end
    end
    local T = THEMES.list[set.theme] or THEMES.list.slate
    local bd, x, y, w, h = T.border or {150, 150, 150, 255, 1}, menu.x, menu.y, menu.w, menu.h
    local b = max(2, bd[5])
    for i, s in ipairs({{x - b - 1, y - b - 1, w + b * 2 + 2, h + b * 2 + 2, 0, 0, 0}, {x - b, y - b, w + b * 2, h + b * 2, bd[1], bd[2], bd[3]}, {x, y, w, h, T.bg[1], T.bg[2], T.bg[3]}}) do
        tint(menu.box[i], 255, s[5], s[6], s[7]); put(menu.box[i], s[1], s[2], s[3], s[4])
    end
    for i, l in ipairs(menu.lines) do if l.pic then local n = menu.lh + (menu.big and -1 or -4); put(l.pic, x + PAD, y + PAD + (i - 1) * menu.lh + floor((menu.lh - n) / 2), n, n) end end
end
V.fit_menu = fit_menu
function V.resize(by)                              -- the models on this map (big or small): so much bigger or smaller, nil = back to normal
    local which = big and 'bigmodels' or 'models'
    set[which] = by and max(50, min(300, set[which] + by)) or 100
    save()
end
function V.menu_show(items, x, y)                -- the menu itself: {words, what it does, picked, picture, its own colour}
    close_menu()
    local len, pics = 0, false
    for _, it in ipairs(items) do len = max(len, #it[1]); pics = pics or it[4] end
    for _, it in ipairs(items) do if it.head then it[1] = (' '):rep(floor((len - #it[1]) / 2)) .. it[1] end end
    local fs = max(9, geo.fs)
    local T = THEMES.list[set.theme] or THEMES.list.slate
    local sw = windower.get_windower_settings()
    V.menu_open = true
    menu = {lines = {}, box = {new_pic(), new_pic(), new_pic()}, w = floor((len + 2) * fs * 0.735 + PAD * 2), lh = floor(fs * 1.65 + 3)}
    if pics then                                   -- (room for the pictures, left of the words. V.menu_big: a list where the pictures matter)
        local was = menu.lh
        menu.big = V.menu_big
        menu.lh = floor(menu.lh * (menu.big and 1.55 or 1.25)); menu.iw = menu.big and floor(menu.lh * 1.3) or menu.lh; menu.w = menu.w + menu.iw
        menu.down = menu.big and floor((menu.lh - was) / 2) or floor(menu.lh * 0.1)
    end
    menu.h = menu.lh * #items + PAD * 2; menu.here = V.menu_here
    local left = x + 4
    if not big and not V.menu_here then            -- beside the small map, so you can see it change as you pick
        left = geo.x + geo.w + 12
        if left + menu.w > sw.ui_x_res then left = geo.x - menu.w - 12 end
    end
    menu.x, menu.y = max(0, min(sw.ui_x_res - menu.w, left)), max(0, min(sw.ui_y_res - menu.h, y + 4))
    for i, it in ipairs(items) do                  -- texts with their own background, made now, so no other addon's text shows through
        local o = new_text(true)
        wtext.set_font(o.n, 'Consolas')
        wtext.set_bg_color(o.n, 245, T.bg[1], T.bg[2], T.bg[3])
        wtext.set_bg_border_size(o.n, 2)
        wtext.set_bg_visibility(o.n, true)
        write(o, ' ' .. it[1] .. (' '):rep(len - #it[1] + 1), menu.x + PAD + (menu.iw or 0), menu.y + PAD + (i - 1) * menu.lh + (menu.down or 0), fs, unpack(it[5] or {it[3] and 150 or 235, it[3] and 220 or 230, it[3] and 255 or 210}))
        menu.lines[i] = {o = o, run = it[2], cur = it[3], rgb = it[5]}
        if it[4] then local p = new_pic(it[4]); tint(p, 255, 255, 255, 255); menu.box[#menu.box + 1] = p; menu.lines[i].pic = p end
    end
    fit_menu()
    require('ontop').focus()
end
local open_menu
function open_menu(x, y, list, on)             -- list: which one is dropped down ('shape', 'icons', or 'mob' and so on); on: what was right-clicked
    close_menu()
    V.menu_xy = {x, y}
    local best, bd = on, max(14, V.want({}) * 0.35) ^ 2
    for _, h in ipairs(not list and V.hits or {}) do
        local d = (h[1] - x) ^ 2 + (h[2] - y) ^ 2
        if h.i and d <= bd then best, bd = h, d end
    end
    local items = {}
    if best and not (track and track.i == best.i) then
        items[#items + 1] = {'Track ' .. best.name, function()
            ask_game(0x0F5, {Index = best.i}); V.asked = not demo and {t = os.clock(), name = best.name} or nil
        end}
    end
    if track then
        items[#items + 1] = {'Stop Tracking ' .. (track.name or ''), function() ask_game(0x0F6, {}); track = nil; V.asked = nil end}
    end
    items[#items + 1] = {'Settings', function() V.win_show() end}
    items[#items + 1] = {'Wide Scan Now', function() ask_game(0x0F4, {Flags = 1}); V.scanning = not demo and os.clock() or nil end}
    for _, f in ipairs(V.menu_more) do f(items, best, list, function(l) open_menu(x, y, l, best) end) end
    local function head(name, text)                -- opens its list, or folds it up again
        local open = list == name or name == 'icons' and list and list ~= 'shape' and list ~= 'models' and list ~= 'find' and list ~= 'abystyle' and list ~= 'primers' and list ~= 'mapstyle' and list ~= 'sortie'
        items[#items + 1] = {(open and 'v ' or '> ') .. text, function() open_menu(x, y, not open and name or false, best) end}
        return open
    end
    -- (5.41) the short menu has only things to do right now: every on/off and choice is in the settings window
    local full = not set.shortmenu
    -- picking something leaves the list open, so you can try a few; a click anywhere else closes it
    if full and not big and head('shape', 'Change Shape') then              -- (the big map is always square)
        for _, n in ipairs(SHAPES.names) do
            items[#items + 1] = {(n == set.shape and '  * ' or '    ') .. (SHAPES.title[n] or cap(n)), function()
                set_shape(n); V.next_shape(0, true); open_menu(x, y, list, best)
            end, n == set.shape}
        end
    end
    if full and (demo or ABY_ZONES[zone_id() or 0]) and head('abystyle', 'Abyssea Timer: ' .. cap(set.abystyle or 'duo')) then
        local about = {duo = 'Duo (Boss And Caturae)', plate = 'Plate', stone = 'Traverser Stone', plain = 'Plain'}
        for _, n in ipairs(V.ABY_STYLES) do
            items[#items + 1] = {(n == set.abystyle and '  * ' or '    ') .. about[n], function() set.abystyle = n; save(); open_menu(x, y, list, best) end, n == set.abystyle}
        end
    end
    if (full or list == 'primers') and (demo or zone_id() == 249) and set.kiline and head('primers', 'Primers Shown: ' .. ({both = 'Both', ['1'] = 'Vol. 1', ['2'] = 'Vol. 2'})[set.primers or 'both']) then
        for _, q in ipairs({{'both', 'Both Volumes'}, {'1', 'Vol. 1 Only'}, {'2', 'Vol. 2 Only'}}) do
            local on = (set.primers or 'both') == q[1]
            items[#items + 1] = {(on and '  * ' or '    ') .. q[2], function() set.primers = q[1]; save()
                pcall(windower.play_sound, windower.addon_path .. 'sounds/click.wav'); open_menu(x, y, list, best) end, on}
        end
    end
    if full and big and set.legend then items[#items + 1] = {set.loot and 'Hide the Loot' or 'Show the Loot', function() set.loot = not set.loot; save() end} end
    if full and big then items[#items + 1] = {set.legend and 'Hide the List' or 'Show the List', function() set.legend = not set.legend; save(); dirty = true end} end
    if full then items[#items + 1] = {set.wear and 'Show Party As Arrows' or 'Show Party In Lockstyle', function() set.wear = not set.wear; save() end} end
    if full then items[#items + 1] = {set.tidy and 'Show Every Model' or 'Tidy Crowds', function() set.tidy = not set.tidy; save() end} end
    if V.SORTIE.zones[V.zone or 0] and head('sortie', 'Sortie Map: ' .. V.SORTIE.names[V.SORTIE.now]) then
        for _, q in ipairs(V.SORTIE.order) do
            local on = V.SORTIE.now == q
            items[#items + 1] = {(on and '  * ' or '    ') .. V.SORTIE.names[q], function()
                if not on then V.sortie_view(q) end; open_menu(x, y, list, best) end, on}
        end
        if full and V.SORTIE.now ~= 'game' then items[#items + 1] = {set.sortieplain and '    Turn On Sector Colours' or '    Turn Off Sector Colours', function() V.sortie_colours(set.sortieplain); open_menu(x, y, list, best) end} end
    end
    if V.has_painted == nil then V.has_painted = windower.dir_exists(windower.addon_path .. 'painted') and true or false end
    if full and V.has_painted then                 -- (5.37) in every zone, so it can be picked before you get to one with a painted map
        local has = V.src and V.src[1] and V.src[1].painted and V.zone      -- (this zone has one)
        local now = V.paint_on()
        if head('mapstyle', 'Map Style: ' .. (now and 'Painted' or 'Original')) then
            for _, q in ipairs({{true, 'Painted', true}, {false, 'Original', true}, {true, 'Painted'}, {false, 'Original'}}) do
                if has or not q[3] then
                    local on = q[3] and now == q[1]
                    items[#items + 1] = {(on and '  * ' or '    ') .. q[2] .. (q[3] and ' In This Zone' or ' In Every Zone'), function()
                        if not on then V.paint(q[1], q[3]) end; open_menu(x, y, list, best) end, on}
                end
            end
        end
        if V.S and V.S.painted then items[#items + 1] = {set.nmspots and 'Hide NM Spots' or 'Show NM Spots', function()
            set.nmspots = not set.nmspots; save(); dirty = true
            pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set.nmspots and 'click.wav' or 'remove.wav'))
        end} end
    end
    if full and V.S and DAT.has_walk(V.S) then
        items[#items + 1] = {set.paths and 'Plain Map' or 'Clearer Paths', function() set.paths = not set.paths; DAT.walk_on = set.paths; V.zone = nil; save() end}
    end
    if big and V.rec and V.rec.where then                -- MiniMap's own floors (Temenos, Apollyon): line the picture up by hand
        if V.fitting then
            items[#items + 1] = {'Done Fitting', function() V.fit_end('done') end}
            items[#items + 1] = {'Cancel Fitting', function() V.fit_end('cancel') end}
        else items[#items + 1] = {'Fit This Map', function() V.fit_start() end} end
        if V.fits[(V.zone or 0) .. ' ' .. V.rec[1]] then items[#items + 1] = {'Put This Map Back', function() V.fitting = V.fitting or {rec = V.rec, zone = V.zone}; V.fit_end('reset') end} end
    end
    if set.hide ~= '' and set.chips then items[#items + 1] = {'Show Every Kind Again', function() set.hide = ''; save(); t_scan = 0; chat('Every kind is shown again.') end} end
    if not full then V.menu_show(items, x, y); return end
    items[#items + 1] = {set.moving and 'Keep Monsters Still' or 'Let Monsters Move', function() set.moving = not set.moving; save() end}
    items[#items + 1] = {set.edges and 'Turn Off Edge Markers' or 'Turn On Edge Markers', function() set.edges = not set.edges; save(); V.edge_list = nil
        pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set.edges and 'click.wav' or 'remove.wav')); chat(set.edges and 'Edge markers on: teleports, your party and your target off the small map show at its edge.' or 'Edge markers off.') end}
    items[#items + 1] = {set.quests and 'Turn Off Quest Markers' or 'Turn On Quest Markers', function() set.quests = not set.quests; save(); if V.quest_reset then V.quest_reset() end
        pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set.quests and 'click.wav' or 'remove.wav')); chat(set.quests and 'Quest markers on: green over an NPC with a quest you can start, blue over one with a part in a quest you are on.' or 'Quest markers off.') end}
    items[#items + 1] = {set.missions and 'Turn Off Mission Markers' or 'Turn On Mission Markers', function() set.missions = not set.missions; save(); if V.quest_reset then V.quest_reset() end
        pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set.missions and 'click.wav' or 'remove.wav')); chat(set.missions and 'Mission markers on: red over an NPC with a part in your mission.' or 'Mission markers off.') end}
    if demo or V.KI_ZONE[zone_id() or 0] then items[#items + 1] = {set.kiline and 'Turn Off Key Item Line' or 'Turn On Key Item Line', function() set.kiline = not set.kiline; save()
        pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set.kiline and 'click.wav' or 'remove.wav')); chat(set.kiline and 'Key item line on: Rabao shows when your next Moglophone is ready, Mhaura which Ambuscade primers you have.' or 'Key item line off.') end} end
    items[#items + 1] = {set.chips and 'Turn Off Hide Buttons' or 'Turn On Hide Buttons', function() set.chips = not set.chips; save(); t_scan = 0; V.chips = {}
        pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set.chips and 'click.wav' or 'remove.wav')); chat(set.chips and 'Hide buttons on: when there are lots of one kind, a button beside the map hides them.' or 'Hide buttons off: everything is shown.') end}
    local which = big and 'bigmodels' or 'models'
    if head('models', 'Model Size: ' .. set[which] .. '%') then
        for _, b in ipairs({{'Bigger', 15}, {'Smaller', -15}, {'Normal'}}) do
            items[#items + 1] = {'    ' .. b[1], function() V.resize(b[2]); open_menu(x, y, list, best) end}
        end
    end
    if head('icons', 'Change Icons') then
        for _, q in ipairs(KINDS) do
            local here = list == q[1]
            items[#items + 1] = {(here and '  v ' or '  > ') .. q[2] .. ': ' .. cap(set['i_' .. q[1]]), function() open_menu(x, y, here and 'icons' or q[1], best) end}
            if here then
                own[q[1]] = nil                    -- look again, in case you just added a picture
                local names = {}
                if q[1] == 'avatar' or q[1] == 'pet' or MONSTER[q[1]] then names[1] = 'itself' end
                if q[1] == 'places' then names = {'itself', 'game', 'badge'}
                else for _, n in ipairs(ICONS) do names[#names + 1] = n end end
                portraits = {}
                if q[1] ~= 'places' and mine(q[1]) then names[#names + 1] = 'mine' end
                for _, n in ipairs(names) do
                    local cur = set['i_' .. q[1]] == n
                    items[#items + 1] = {(cur and '      * ' or '        ') .. cap(n), function()
                        set['i_' .. q[1]] = n; save(); open_menu(x, y, list, best)
                    end, cur}
                end
            end
        end
        for _, b in ipairs({{'Bigger', 15}, {'Smaller', -15}}) do
            items[#items + 1] = {'    ' .. b[1], function() set.dots = max(50, min(250, set.dots + b[2])); save(); open_menu(x, y, list, best) end}
        end
    end
    V.menu_show(items, x, y)
end
local function menu_line(x, y)
    if not menu or x < menu.x or y < menu.y or x >= menu.x + menu.w or y >= menu.y + menu.h then return nil end
    return menu.lines[max(1, min(#menu.lines, floor((y - menu.y - PAD) / menu.lh) + 1))]
end

-- moving the whole window: everything on it shifts together, once a frame
local function shift(dx, dy)
    if dx == 0 and dy == 0 then return end
    VEIL.T.n = 0
    for _, l in pairs(ui) do
        for _, o in pairs(l) do
            if o.on and o.x then o.x, o.y = o.x + dx, o.y + dy; if o.text then wtext.set_location(o.n, o.x, o.y) else prim.set_position(o.n, o.x, o.y) end end
        end
    end
    geo.x, geo.y, geo.mx, geo.my = geo.x + dx, geo.y + dy, geo.mx + dx, geo.my + dy
    geo.top, geo.low, geo.ly = geo.top + dy, geo.low + dy, geo.ly + dy
    if geo.band then geo.band = {geo.band[1] + dy, geo.band[2] + dy} end
    for _, b in ipairs(geo.btn) do b.x, b.y = b.x + dx, b.y + dy end
end
local function glide()                             -- every frame: a drag in progress, or settling after one
    if V.want_x and geo and ui then
        shift(V.want_x - geo.x, V.want_y - geo.y); V.want_x = nil
    elseif V.free and geo and ui and V.pan.can() then      -- it can stay anywhere: nothing to tidy
        V.free, V.settle, V.paused = nil, nil, nil
        place(); t_draw = 0
    elseif V.free and geo and ui then
        if V.panning and not V.settle and os.clock() - (V.pan_t or 0) > 0.15 then V.settle, V.paused = true, true end       -- held still: tidy the edges
        if V.settle then                           -- let go: ease onto whole pieces, where the map is exact to the edges
            local ax = floor(V.tx + 0.5) - V.tx; local ay = floor(V.ty + 0.5) - V.ty
            local near = abs(ax) < 0.02 and abs(ay) < 0.02
            local q = near and 1 or 0.3
            V.cx, V.cy = (V.tx + ax * q + V.n / 2) * V.U, (V.ty + ay * q + V.n / 2) * V.U
            if near then V.free, V.settle = nil, nil; place('move') else place('free') end
        else place('free') end
        draw()
    end
end
V.glide, V.close_menu = glide, close_menu

---------------------------------------------------------------- mouse and keys
local ctrl, drag, pan, held, last_click = false, nil, nil, false, {t = -1, x = 0, y = 0}
local function on_panel(x, y)
    if not (geo and shown and x >= geo.x and y >= geo.y and x < geo.x + geo.w and y < geo.y + geo.h) then return false end
    -- round the corners of a shaped map the mouse is the game's; the strip with the buttons counts while it's lit up
    return not geo.plain or on_shape(x, y) or (hover and not geo.under_ and y < geo.top + 4) or geo.band and y >= geo.band[1] and y < geo.band[2] and abs(x - geo.mx - geo.ms / 2) < geo.bw / 2
end
-- Fit This Map's box: slides out from the big map's side while you fit, with how to do it and Done / Cancel / Put Back
local FIT_HOW = {{'Drag', 'Move Everyone Onto Their Real Spots'}, {'Ctrl + Scroll', 'Spread Them Out Or Closer'}, {'Tip', 'Line Up Two Spots Far Apart'}}
function V.fit_draw(now)
    if not (ui and ui.fitbox) then return end
    local F = {box = ui.fitbox, btn = {{ui.fitbtn[1], ui.fitbtn[2]}, {ui.fitbtn[3], ui.fitbtn[4]}, {ui.fitbtn[5], ui.fitbtn[6]}}, t = ui.fittext}
    local fit = V.fitting
    if not (fit and big and shown and geo) then
        for _, o in ipairs(F.box) do off(o) end
        for _, b in ipairs(F.btn) do off(b[1]); off(b[2]) end
        for _, o in ipairs(F.t) do off(o) end
        V.fit_box, V.fit_btns = nil, nil
        return
    end
    fit.t0 = fit.t0 or now
    local T = THEMES.list[set.theme] or THEMES.list.slate
    local bd, bg = T.border or {150, 150, 150}, T.bg
    local sw = windower.get_windower_settings()
    local fs = max(11, geo.fs + 1)
    local lh, pad = floor(fs * 1.55), floor(fs * 0.9)
    local W = floor(fs * 24)
    local H = pad * 2 + floor(fs * 2.2) + lh * 2 * #FIT_HOW + floor(fs * 3)
    local grow = min(1, (now - fit.t0) / 0.22)            -- comes out from behind the map
    grow = 1 - (1 - grow) ^ 3
    local right = geo.x + geo.w + 6 + W <= sw.ui_x_res
    local w = floor(W * grow)
    local x = right and geo.x + geo.w + 2 or geo.x - 2 - w
    local y = geo.y + floor(geo.h * 0.12)
    V.fit_box = {x = x, y = y, w = w, h = H}
    for i, q in ipairs({{x - 2, y - 2, w + 4, H + 4, 0, 0, 0}, {x - 1, y - 1, w + 2, H + 2, bd[1], bd[2], bd[3]}, {x, y, w, H, bg[1], bg[2], bg[3]}}) do
        tint(F.box[i], i == 1 and 200 or 255, q[5], q[6], q[7]); put(F.box[i], q[1], q[2], q[3], q[4])
    end
    V.fit_btns = {}
    if grow < 1 then
        for _, o in ipairs(F.t) do off(o) end
        for _, b in ipairs(F.btn) do off(b[1]); off(b[2]) end
        dirty = true
        return
    end
    local tx = x + pad
    centred(F.t[1], 'Fit This Map', x + w / 2, y + pad * 0.6, fs + 3, 255, 214, 110)
    local ly = y + pad + floor(fs * 2.2)
    for i, h in ipairs(FIT_HOW) do
        write(F.t[i * 2], h[1], tx, ly, fs, 255, 205, 90)
        write(F.t[i * 2 + 1], h[2], tx + floor(fs * 0.8), ly + lh * 0.9, fs - 1, 235, 230, 220)
        ly = ly + lh * 2
    end
    local names = {{'Done', 'done'}, {'Cancel', 'cancel'}}
    if V.fits[(fit.zone or 0) .. ' ' .. fit.rec[1]] then names[3] = {'Put Back', 'reset'} end
    local bw, bh, gap = floor((w - pad * 2 - (#names - 1) * 6) / #names), floor(fs * 1.9), 6
    local by = y + H - pad - bh
    for i = 1, 3 do
        local b, nm = F.btn[i], names[i]
        if nm then
            local bx = tx + (i - 1) * (bw + gap)
            local lit = mouse.x >= bx and mouse.x < bx + bw and mouse.y >= by and mouse.y < by + bh
            tint(b[1], 255, bd[1], bd[2], bd[3]); put(b[1], bx - 1, by - 1, bw + 2, bh + 2)
            local c = i == 1 and {70, 110, 60} or {60, 55, 50}
            if lit then c = {c[1] + 40, c[2] + 40, c[3] + 30} end
            tint(b[2], 255, c[1], c[2], c[3]); put(b[2], bx, by, bw, bh)
            centred(F.t[8 + i], nm[1], bx + bw / 2, by + (bh - fs * 1.35) / 2, fs, 255, 240, 200)
            V.fit_btns[#V.fit_btns + 1] = {x = bx, y = by, w = bw, h = bh, how = nm[2]}
        else off(b[1]); off(b[2]); off(F.t[8 + i]) end
    end
end

-- Fit This Map (right-click, on MiniMap's own floors): drag everyone on the map onto where they really stand, Ctrl + scroll
-- to spread them out or bring them closer. Kept per character in data/fit_<name>.txt ("zone floor x-offset y-offset scale time" a line); every window reads
-- them all, the newest fit of each floor wins. Read as plain numbers, never run.
V.fits = {}
function V.fit_load()
    V.fits = {}
    for _, n in ipairs(windower.get_dir and windower.get_dir(windower.addon_path .. 'data') or {}) do
        if n:match('^fit_.+%.txt$') then
            local f = io.open(windower.addon_path .. 'data/' .. n, 'r')
            for l in (f and f:read('*a') or ''):gmatch('[^\n]+') do
                local z, k, a, b, c, t = l:match('^(%d+) (%d+) (%-?[%d%.]+) (%-?[%d%.]+) ([%d%.]+) (%d+)')
                local key = z and tonumber(t) > 1797863000 and z .. ' ' .. k   -- (fits from before 5.26's exact Limbus maps no longer apply)
                if key and (not V.fits[key] or V.fits[key][4] < tonumber(t)) then V.fits[key] = {tonumber(a), tonumber(b), tonumber(c), tonumber(t)} end
            end
            if f then f:close() end
        end
    end
    for z, rs in pairs(TABLE) do
        for _, r in ipairs(rs) do
            if r.where then
                r.base = r.base or {r[1], r[2], r[3], r[4], r[5]}
                local ft = V.fits[z .. ' ' .. r[1]]
                if ft then r[4], r[5], r[3] = ft[1], ft[2], ft[3] else r[3], r[4], r[5] = r.base[3], r.base[4], r.base[5] end
            end
        end
    end
end
function V.fit_save(r, z, reset)
    local mine = {}
    local file = windower.addon_path .. 'data/fit_' .. (who or 'x') .. '.txt'
    local f = io.open(file, 'r')
    for l in (f and f:read('*a') or ''):gmatch('[^\n]+') do
        if not l:match('^' .. z .. ' ' .. r[1] .. ' ') then mine[#mine + 1] = l end
    end
    if f then f:close() end
    local t = os.time()
    if reset then mine[#mine + 1] = ('%d %d %.3f %.3f %.5f %d'):format(z, r[1], r.base[4], r.base[5], r.base[3], t)
    else mine[#mine + 1] = ('%d %d %.3f %.3f %.5f %d'):format(z, r[1], r[4], r[5], r[3], t) end
    f = io.open(file, 'w')
    if f then f:write(table.concat(mine, '\n') .. '\n'); f:close() end
    V.fit_load()
end
function V.fit_start()
    if not (V.rec and V.rec.where) then return end
    V.fitting = {rec = V.rec, zone = V.zone, was = {V.rec[3], V.rec[4], V.rec[5]}}
    V.free, V.settle, V.manual = nil, nil, false
    chat('Fit This Map: how-to and buttons are in the box beside the map.')
    dirty = true
end
function V.fit_end(how)
    local F = V.fitting
    if not F then return end
    V.fitting, V.fit_drag = nil, nil
    local r = F.rec
    if how == 'cancel' then r[3], r[4], r[5] = F.was[1], F.was[2], F.was[3]
    else
        V.fit_save(r, F.zone, how == 'reset')
        pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (how == 'reset' and 'remove.wav' or 'click.wav'))
        chat(how == 'reset' and 'This floor is back the way it came.' or 'Saved: this floor now sits where you put it (for all your characters).')
    end
    dirty = true
end
function V.fit_mouse(t, x, y, delta)
    local F = V.fitting
    if not F or not big or V.rec ~= F.rec then return false end
    local r, k = F.rec, V.n * V.U / geo.ms              -- map units a screen pixel
    local fb = V.fit_box
    if fb and x >= fb.x and x < fb.x + fb.w and y >= fb.y and y < fb.y + fb.h and not V.fit_drag then     -- the box beside the map
        if t == 1 then
            for _, b in ipairs(V.fit_btns or {}) do
                if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then
                    if b.how == 'cancel' then pcall(windower.play_sound, windower.addon_path .. 'sounds/remove.wav') end
                    if b.how == 'reset' then V.fitting = V.fitting or {rec = r, zone = V.zone} end
                    V.fit_end(b.how)
                end
            end
        end
        if t == 0 then dirty = true end
        return t ~= 10 or true
    end
    if V.fit_drag then
        local d = V.fit_drag
        if t == 0 then r[4], r[5] = d.r4 - (x - d.x) * k, d.r5 - (y - d.y) * k; dirty = true; return true end     -- everyone goes with the mouse
        if t == 2 then V.fit_drag = nil; return true end
    end
    if not (on_panel(x, y) and on_shape(x, y)) then return false end
    if t == 1 then V.fit_drag = {x = x, y = y, r4 = r[4], r5 = r[5]}; return true end
    if t == 10 and ctrl then                          -- bigger or smaller, round you
        local me = me_mob()
        if me then
            local px, py = to_px(r, me.x, me.y)
            r[3] = r[3] * (delta > 0 and 1.03 or 1 / 1.03)
            r[4], r[5] = r[3] / 5 * me.x - px, -r[3] / 5 * me.y - py
            dirty = true
        end
        return true
    end
    return false
end

local function handler(t, x, y, delta, blocked)
    if t == 0 then mouse.x, mouse.y = x, y end
    if not menu and not drag and not pan and not blocked and V.bar_mouse(t, x, y, delta, ctrl) then held = t == 1; return true end      -- the compass bar (bar.lua)
    if not menu and not drag and not pan and V.win_mouse and V.win_mouse(t, x, y, delta, ctrl) then       -- the settings window: over the map
        if hover then hover = false; dirty = true end
        return true
    end
    if not (geo and shown) then V.quest_down, V.link_down = nil, nil; return end
    if V.link_down then V.link_mouse(t, x, y) end
    if V.quest_down then V.quest_mouse(t, x, y) end      -- (let go of a !! without dragging: it opens in Chronicle)
    if drag then
        if t == 0 then
            local sw = windower.get_windower_settings()
            local nx, ny = max(0, min(sw.ui_x_res - 60, drag.px + x - drag.x)), max(0, min(sw.ui_y_res - 30, drag.py + y - drag.y))
            if big then V.bx, V.by = drag.bx + nx - drag.px, drag.by + ny - drag.py else set.x, set.y = nx, ny end
            V.want_x, V.want_y = nx, ny
            return true
        elseif t == 2 then drag, held, V.ref = nil, false, nil; save(); return true end
    elseif pan then
        if t == 0 then
            local s = geo.ms / (V.n * V.U)
            local half = V.n * V.U / 2
            if abs(x - pan.x) + abs(y - pan.y) > 10 then pan.moved = true end
            V.pan_t = os.clock()
            if V.paused then pan.x, pan.y, pan.cx, pan.cy = x, y, V.cx, V.cy; V.paused = nil end
            if pan.moved then
                V.cx = max(half, min(512 - half, pan.cx - (x - pan.x) / s)); V.cy = max(half, min(512 - half, pan.cy - (y - pan.y) / s))
                V.manual, V.panning, V.hold = true, true, nil
                if geo.plain then place() else V.free, V.settle = true, nil end
            end
            return true
        elseif t == pan.up then
            local moved = pan.moved
            pan, held = nil, false; V.panning, V.paused = false, nil
            if moved then V.settle = V.free elseif t == 5 then open_menu(x, y) end
            return true
        end
    end
    if menu then                                   -- the menu is on top of everything here
        local l = menu_line(x, y)
        if t == 0 then
            for _, q in ipairs(menu.lines) do local on, c = q == l and q.run, q.rgb or {q.cur and 150 or 235, q.cur and 220 or 230, q.cur and 255 or 210}; write(q.o, q.o.s, q.o.x, q.o.y, q.o.size, on and 255 or c[1], on and 200 or c[2], on and 80 or c[3]) end
            if l then return end
        elseif t == 1 or t == 4 then
            held = t == 1
            close_menu()
            if l then if t == 1 and l.run then l.run() end; return true end
            if t == 1 and on_panel(x, y) then return true end
        elseif t == 10 then close_menu() end
    end
    if not blocked and V.fitting and V.fit_mouse(t, x, y, delta) then held = t == 1; return true end
    if not blocked and V.modal and V.modal(t, x, y, delta) then held = t == 1; return true end      -- (mine.lua's Go To zone list: on top)
    for _, rb in ipairs(blocked and {} or {V.route_button or false, unpack(V.travel_buttons or {})}) do
        if rb and x >= rb.x0 and x <= rb.x1 and y >= rb.y0 and y <= rb.y1 and (t == 1 or t == 2 or t == 4 or t == 5) then
            if t == 1 then rb.fn() end
            held = t == 1; return true
        end
    end
    if not blocked and V.chip_click(t, x, y) then held = t == 1; return true end
    if not blocked and V.edge_click(t, x, y) then held = t == 1; return true end
    if not blocked and not big and V.zz_over(x, y) then            -- the zoom-per-zone button
        if t == 1 then V.zz_toggle(); held = true end
        if t == 0 then dirty = true end
        if t == 1 or t == 2 or t == 4 or t == 5 then return true end
    end
    local sb = V.set_btn
    if not blocked and not big and sb and x >= sb.x and x < sb.x + sb.w and y >= sb.y and y < sb.y + sb.h then      -- the Settings box
        if t == 1 then V.win_toggle(); held = true end
        if t == 2 and held then held = false; return true end
        if t == 1 or t == 2 or t == 4 or t == 5 then return true end
    end
    if not blocked and not big and V.side_click and V.side_click(t, x, y) then            -- Sneak and Invisible (sneak.lua)
        if t == 1 then held = true end
        if t == 0 then dirty = true end
        if t == 1 or t == 2 or t == 4 or t == 5 then return true end
    end
    local over = on_panel(x, y) and not blocked
    local kb = V.ki_box                                                  -- (5.31.2) the key item line under the map: hovering it shows who has what
    local kio = kb and not blocked and x >= kb[1] and x < kb[3] and y >= kb[2] and y < kb[4]
    if t == 0 and (over or kio or false) ~= hover then hover = over or kio or false; dirty = true end
    if kio and (t == 4 or t == 5) then                                   -- (5.35) right-click on a primer: straight to Primers Shown
        for _, h in pairs((demo or zone_id() == 249) and V.bk_hit or {}) do
            if x >= h[1] and x < h[3] and y >= h[2] and y < h[4] then if t == 5 then open_menu(x, y, 'primers') end; return true end
        end
    end
    if t == 2 and held then held = false; return true end
    if not over then return end
    local on_map = on_shape(x, y)
    local function grab(up) return {x = x, y = y, cx = (V.tx + V.n / 2) * V.U, cy = (V.ty + V.n / 2) * V.U, up = up} end
    if t == 1 then
        held = true
        for _, b in ipairs(geo.btn) do if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then press(b.id); return true end end
        local now = os.clock()
        local mark = on_map and V.quest_click and V.quest_click(x, y)
        local link = not mark and big and on_map and V.link_at and V.link_at(x, y)
        if link then V.link_down, last_click.t = {x = x, y = y, e = link}, -1       -- (on to another map, once let go)
        elseif mark then V.quest_down, last_click.t = {x = x, y = y, e = mark}, -1      -- (a click on a !!, once let go; dragging still drags)
        elseif on_map and now - last_click.t < 0.4 and abs(x - last_click.x) + abs(y - last_click.y) < 8 then
            last_click.t = -1
            if big and V.peek and V.goto_pick then V.goto_pick(x, y) elseif big and V.peek then last_click.t = -1 elseif big then V.route_at(x, y) else toggle_big() end         -- on the big map: the way there
            return true
        end
        if not mark and not link then last_click = {t = now, x = x, y = y} end
        if big and on_map then pan = grab(2)
        else drag = {x = x, y = y, px = geo.x, py = geo.y, bx = V.bx or 0, by = V.by or 0} end
        return true
    elseif t == 4 then
        if on_map then pan = grab(5) end
        return true
    elseif t == 5 then
        for _, c in ipairs(geo.cells) do
            if x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h then open_menu(x, y, nil, {x, y, '', i = c.i, name = c.name}) end
        end
        return true
    elseif t == 2 then return true
    elseif t == 10 then
        if V.shift then V.resize(delta > 0 and 10 or -10)
        elseif ctrl then
            local key = big and 'big' or 'size'
            V.ref = nil
            set[key] = max(big and 260 or 140, min(big and 1400 or 900, (big and geo.ms or set.size) + (delta > 0 and 20 or -20)))
            save(); dirty = true
        else zoom_by(delta > 0 and 1 or -1, x, y) end
        return true
    end
end
local ONTOP = require('ontop')                     -- clicks stay with the window in use, not whatever is under it
V.top_opts = ({
    windows = function()
        local l = {}
        if menu then l[1] = {x = menu.x, y = menu.y, w = menu.w, h = menu.h} end
        local bb = V.bar_box()
        if bb then l[#l + 1] = bb end
        local wn = V.win_box and V.win_box()
        if wn then l[#l + 1] = wn end
        local sb = shown and V.set_btn
        if sb then l[#l + 1] = {x = sb.x, y = sb.y, w = sb.w, h = sb.h} end
        if shown and geo then l[#l + 1] = {x = geo.x, y = geo.y, w = geo.w, h = geo.h} end      -- the small map too (behind a window you open after it)
        for _, rb in ipairs(shown and {V.route_button or false, unpack(V.travel_buttons or {})} or {}) do
            if rb then l[#l + 1] = {x = rb.x0, y = rb.y0, w = rb.x1 - rb.x0, h = rb.y1 - rb.y0} end
        end
        for _, c in ipairs(shown and V.chip_spots or {}) do l[#l + 1] = {x = c.x - c.r, y = c.y - c.r, w = c.r * 2, h = c.r * 2} end
        local fb = shown and V.fit_box
        if fb then l[#l + 1] = {x = fb.x, y = fb.y, w = fb.w, h = fb.h} end
        local zb = shown and V.zz_btn
        if zb then l[#l + 1] = {x = zb.x - zb.r, y = zb.y - zb.r, w = zb.r * 2, h = zb.r * 2} end
        for _, b in ipairs(shown and V.side_btns or {}) do l[#l + 1] = {x = b.x - b.r, y = b.y - b.r, w = b.r * 2, h = b.r * 2} end
        return #l > 0 and l or nil
    end,
    panel = function(x, y) return not big and on_panel(x, y) end,
    raise = function() if big then destroy(true); dirty = true end; if V.win_raise then V.win_raise() end end,        -- clicked after another addon's window: over it again
    busy = function() return drag ~= nil or pan ~= nil or held or V.win_busy and V.win_busy() or false end,
    always = false,                                -- true only while the big map is open (V.keep_top): a window you open goes over the small one
})
windower.register_event('mouse', ONTOP.wrap(handler, V.top_opts))
-- Another addon's window came up over the map: its words leave a hole for the map (ontop.lua), and the map is made again a
-- moment later, so it's drawn over that window's pictures too
function V.keep_top(now)
    V.top_opts.always = (big and shown) and true or false    -- the big map stays in front of everything; the small one doesn't
    if not big then V.top_at, V.raise_at = nil, nil end
    if not (big and shown and ui and geo) or now - (V.top_t or 0) < 0.5 then return end
    V.top_t = now
    for _, c in ipairs(ONTOP.others()) do
        if c.at > (V.top_at or 0) and c.at < 1e6 and c.x1 < geo.x + geo.w and c.x2 > geo.x and c.y1 < geo.y + geo.h and c.y2 > geo.y then V.top_at, V.raise_at = c.at, {now + 1, now + 2.5} end
    end
    if V.raise_at and now >= V.raise_at[1] and not drag and not pan then
        table.remove(V.raise_at, 1); if #V.raise_at == 0 then V.raise_at = nil end
        destroy(true); dirty = true
    end
end
windower.register_event('keyboard', function(key, down)
    if (key == 42 or key == 54) then V.shift = down end
    if V.type_key(key, down) then return true end        -- a pin's name being typed (atlas.lua)
    if key == 29 or key == 157 then ctrl = down end
    if key == 42 or key == 54 then V.shift = down end
    if key == 1 and down and menu then close_menu(); return true end
    if key == 1 and down and V.win_esc and V.win_esc() then return true end
    if key == 1 and down and big and shown and ONTOP.focused() and V.goto_esc and V.goto_esc() then return true end      -- (Go To's zone list or zone map: back out of that first)
    if key == 1 and down and big and shown and ONTOP.focused() then toggle_big(); return true end
end)

---------------------------------------------------------------- your other windows
local NO_SYNC = {show = true, mog_at = true}         -- (mog_at: when each one's own Moglophone is ready)
V.NO_SYNC = NO_SYNC
require('sweep')(V, {in_focus = function() return in_focus end, saved = DAT})
windower.register_event('ipc message', function(msg)
    local n, z, x, y, h, f, rest = msg:match('^mmp|p|([^|]+)|(%d+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)(.*)$')
    if n then
        local st, mdl = rest:match('^|(%d+)|([%d,]+)$')
        local models
        if mdl then models = {}; for v in mdl:gmatch('%d+') do models[#models + 1] = tonumber(v) end end
        far[n] = {zone = tonumber(z), x = tonumber(x), y = tonumber(y), z = tonumber(h), f = tonumber(f), status = tonumber(st), models = models, t = os.clock()}
        return
    end
    local s = msg:match('^mmp|sync|(.+)$')
    if s and who then
        local t = {}
        for k, v in s:gmatch('([%w_]+)=([^;]*);') do
            local d = DEFAULT[k]
            if d ~= nil and not NO_SYNC[k] then
                if type(d) == 'number' then t[k] = tonumber(v) elseif type(d) == 'boolean' then t[k] = v == 'true' else t[k] = v end
            end
        end
        accept(t); V.ref = nil; V.placed = nil; dirty = true; save_now()
        if V.zone and not V.peek then V.zz_enter(V.zone) end      -- (5.39) somewhere else than the one it came from: this zone's zoom, now
        if V.rec then local r = V.rec; V.rec = nil; set_rec(r) end
        chat('Position, size, zoom and options copied from your other character.')
    end
end)

---------------------------------------------------------------- //mmp
local TOGGLE = {printed = 'Crystals and books as the map has them printed (off: the moving ones)', crisp = 'The map as sharp as the screen shows', moves = 'Gates, lifts and ships as they are right now', pins = 'Your pins', bar = 'The compass bar', pan = 'The map moves smoothly', mid = 'Always in the middle', questclick = 'Clicking a !! opens it in Chronicle', mobs = 'Monsters', npcs = 'NPCs', players = 'Other players', party = 'Party', pets = 'Pets', legend = 'List of monsters under the big map', moving = 'Moving monsters', tidy = 'Tidy crowds', mine = 'Your other characters on the map, party or not', nmspots = 'NMs where they usually are (Abyssea)', chips = 'Buttons beside the map to hide a kind there are lots of', quests = 'Quest markers (green: you can start one, blue: one you are on)', missions = 'Mission markers (red)', edges = 'Markers at the edge of the small map for teleports, your party and your target off the map', paths = 'Clearer paths (Abyssea - Attohwa)', wear = 'You and your party in your lockstyles', pulse = 'Red pulse on monsters attacking you', loot = 'Loot in the list under the big map', special = 'Special NPCs as themselves', banner = 'Zone banner', figure = 'Character in the zone banner', gather = 'Tools on gathering points', doors = 'Doors, levers and elevators', shops = 'Shops, guilds, stables and delivery', trusts = 'Your trusts as themselves', seen = 'NMs where they were last seen', places = 'Places (home points, exits...)', names = 'Party names', line = 'Line to your target', scan = 'Wide scan results'}
V.TOGGLE = TOGGLE
TOGGLE.zzbtn = 'The zoom button beside the plate'
function V.toggled(k)                              -- what changing one of these (or another setting) asks for
    if k == 'legend' or k == 'banner' or k == 'figure' or k == 'zzbtn' then dirty = true end
    if k == 'paths' then DAT.walk_on = set.paths; V.zone = nil end         -- the map's pieces again, with or without
    if (k == 'quests' or k == 'missions') and V.quest_reset then V.quest_reset() end
    if k == 'edges' or k == 'festivals' then V.edge_list = nil end
    if k == 'chips' then V.chips = {} end
    if k == 'mid' then dirty = true end
    if k == 'pan' then V.placed, V.free, V.settle, t_draw = nil, nil, nil, 0; dirty = true end
end
local api = {set = set, chat = chat, MONSTERS = MONSTERS, TABLE = TABLE, DAT = DAT, PICS = PICS, DEFAULT = DEFAULT, rec_at = rec_at, to_px = to_px, screen = screen, shape = shape, on_shape = on_shape, zone_id = zone_id, float = float, ask_game = ask_game,
    geo = function() return geo end, demo = function() return demo end, around = function() return around end, who = function() return who end, me = me_mob, big = function() return big end, save = save, set_rec = set_rec, THEMES = THEMES, SHAPES = SHAPES, KINDS = KINDS, ICONS = ICONS, MONSTER = MONSTER, mine = mine, cap = cap, name = function() return geo and geo.name end,
    redraw = function() dirty, t_scan = true, 0 end, shape_to = function(n) set_shape(n); V.next_shape(0, true) end, size_to = function(n) V.ref = nil; set.size = max(140, min(900, n)); save(); dirty = true end,
    kit = {put = put, tint = tint, off = off, write = write, skin = skin, pic = new_pic, text = new_text, mouse = mouse, ui = function() return ui end, hover = function() return hover end}}
require('find')(V, api)
require('route')(V, api)
require('links')(V, api)
require('questmap')(V, api)
require('sortieinfo')(V, api)
require('ownmap')(V, api)
require('setwin')(V, api)
require('sneak')(V, api)
local extras = loadfile(windower.addon_path .. 'mine.lua')       -- (only in the author's own copy)
if extras then extras()(V, api) end
function V.in_focus() return in_focus end
function V.bar_people(me) return people(me) end
require('mountbtn')(V, api)
require('atlas')(V, api)
require('bar')(V, api)
require('moving')(V, api)
require('zonefile')(V, api)
windower.register_event('addon command', function(cmd, a, b, ...)
    cmd = (cmd or ''):lower(); V.pin_raw = table.concat({a or '', b or '', ...}, ' '); a = a and a:lower()
    if require('updatecheck').command(cmd, a, b, ...) then return end
    if cmd == 'find' then V.find(table.concat({a or '', b or '', ...}, ' ')); return end
    if cmd == 'nms' then V.list_nms(); return end
    if cmd == 'settings' or cmd == 'setup' or cmd == 'options' or cmd == 'config' then V.win_toggle(); return end
    if cmd == '' or cmd == 'toggle' then set.show = not set.show; save(); if set.show then t_floor = 0 end
    elseif cmd == 'show' or cmd == 'hide' then set.show = cmd == 'show'; save()
    elseif cmd == 'big' then toggle_big()
    elseif cmd == 'route' then
        if a == 'clear' or a == 'off' or a == 'stop' then V.route_clear(true)
        else chat('Double-click a spot on the big map for the way there (or right-click someone: Route To). //mmp route clear drops it.') end
    elseif cmd == 'chronicle' then if V.chron_heard then V.chron_heard() end      -- (Chronicle's own answer: it has the page up)
    elseif cmd == 'maps' or cmd == 'map' then next_pack()
    elseif cmd == 'walk' and a == 'stop' and V.walk_stop then V.walk_stop('Stopped walking.')
    elseif cmd == 'questclick' and not (V.chron_opens and V.chron_opens()) then chat('That needs a copy of the Chronicle addon (by Jintawk) that can open a page when asked.')
    elseif cmd == 'sortie' then
        if V.SORTIE.names[a or ''] then V.sortie_view(a)
        elseif a == 'colours' or a == 'colors' or a == 'colour' or a == 'color' then V.sortie_colours(set.sortieplain)
        else chat('Sortie map: ' .. V.SORTIE.names[V.SORTIE.now] .. '. Change it with //mmp sortie both, floor or game; //mmp sortie colours turns the sector colours on or off') end
    elseif cmd == 'painted' and not windower.dir_exists(windower.addon_path .. 'painted') then chat('The painted maps are a separate download: see MiniMap on github.com/Draylo-Azure/FFXI-Windower-Addons.')
    elseif cmd == 'painted' then
        b = b and b:lower()
        if a == 'here' then V.paint(b == 'on' or b ~= 'off' and not V.paint_on(), true)
        elseif a == 'on' or a == 'off' then V.paint(a == 'on') else V.paint(not set.painted) end
    elseif TOGGLE[cmd] then
        if a == 'on' or a == 'off' then set[cmd] = a == 'on' else set[cmd] = not set[cmd] end
        V.toggled(cmd)
        if cmd == 'quests' and a == 'start' then set.quests, set.queststart = true, true elseif cmd == 'quests' then set.queststart = false end
        if cmd == 'quests' and a == 'size' then set.quests = true; set.questsize = max(50, min(300, tonumber(b) or 100)) end
        save(); t_scan = 0; chat(TOGGLE[cmd] .. ((cmd == 'questclick' or cmd == 'moving' or cmd == 'tidy' or cmd == 'paths' or cmd == 'walk' or cmd == 'nmspots' or cmd == 'mine' or cmd == 'wear' or cmd == 'pulse' or cmd == 'share' or cmd == 'ask' or cmd == 'pan' or cmd == 'mid' or cmd == 'pins' or cmd == 'bar' or cmd == 'moves' or cmd == 'crisp' or cmd == 'printed') and (set[cmd] and ': on.' or ': off.') or set[cmd] and ': shown.' or ': hidden.'))
    elseif cmd == 'placesize' and tonumber(a) then set.placesize = max(50, min(200, floor(tonumber(a)))); save(); chat('Crystals, books and places: ' .. set.placesize .. '%.')
    elseif cmd == 'gates' then V.moving_say()
    elseif cmd == 'pin' then V.pin_cmd(a, V.pin_raw)
    elseif cmd == 'disk' then                      -- how long this PC takes to save a picture (see mapdat.lua)
        chat(DAT.slow == 0 and 'Nothing has had to be saved yet: walk somewhere new, then ask again.' or ('Saving a picture takes about %.1f ms here. %s'):format(DAT.slow * 1000, DAT.slow < 0.004 and 'That\'s quick.' or 'That\'s slow, so they\'re made further apart.'))
        if DAT.parts then chat(('The last one: looking %.1f ms, writing %.1f ms, naming %.1f ms.'):format(unpack(DAT.parts))) end
    elseif cmd == 'range' or cmd == 'circle' then V.ring_cmd(a, b and b:lower(), ...)
    elseif cmd == 'models' or cmd == 'model' then
        local n = tonumber(a)
        if n then V.resize(max(50, min(300, floor(n))) - (big and set.bigmodels or set.models)) elseif a == 'reset' or a == 'normal' then V.resize() end
        chat(('Model size: %d%% on the small map, %d%% on the big one. //mmp models <50 to 300> sets the one that\'s up, or Shift + scroll over it.'):format(set.models, set.bigmodels))
    elseif cmd == 'dots' then set.dots = max(50, min(250, tonumber(a) or 100)); save(); chat('Dot size: ' .. set.dots .. '.')
    elseif cmd == 'size' and tonumber(a) then V.ref = nil; set.size = max(140, min(900, tonumber(a))); save(); dirty = true
    elseif cmd == 'icon' or cmd == 'icons' then
        b = b and b:lower()
        local ok = b == 'mine' and a and mine(a) or (a == 'avatar' or a == 'pet' or MONSTER[a or '']) and b == 'itself'
        for _, n in ipairs(ICONS) do ok = ok or n == b end
        if a == 'places' then ok = b == 'game' or b == 'badge' end
        if a and DEFAULT['i_' .. a] and ok then set['i_' .. a] = b; save(); chat('Icon for ' .. a .. ': ' .. b .. '.')
        else chat('//mmp icon <who> <icon>   Who: mob, aggro, nm, npc, pet, avatar, player, party, places (game or badge).   Icons: ' .. table.concat(ICONS, ', ') .. ', itself (mob, aggro, nm, avatar), mine (data/icons/<who>.png)') end
    elseif cmd == 'shape' or cmd == 'shapes' then
        if a == 'next' or a == 'prev' then V.next_shape(a == 'prev' and -1 or 1)
        elseif a == 'square' or SHAPES.half[a or ''] then set_shape(a); V.next_shape(0)
        else chat('Shapes: ' .. table.concat(SHAPES.names, ', ') .. '   (now: ' .. set.shape .. ')') end
    elseif cmd == 'theme' or cmd == 'themes' then
        local at = 1
        for i, n in ipairs(THEMES.names) do if n == set.theme then at = i end end
        if a == 'next' or a == 'prev' then a = THEMES.names[(at - 1 + (a == 'next' and 1 or -1)) % #THEMES.names + 1] end
        if a and THEMES.list[a] then set.theme = a; save(); dirty = true; chat('Theme: ' .. a .. '.')
        else chat('Themes: ' .. table.concat(THEMES.names, ', ') .. '   (now: ' .. set.theme .. ')') end
    elseif cmd == 'abystyle' then
        local n = a or ''
        local ok = false
        for _, k in ipairs(V.ABY_STYLES) do if k == n then ok = true end end
        if ok then set.abystyle = n; save(); chat('Abyssea timer: ' .. n .. '.')
        else chat('//mmp abystyle duo|plate|stone|plain  (or right-click the map > Abyssea Timer). Now: ' .. (set.abystyle or 'duo') .. '.') end
    elseif cmd == 'primers' then                                         -- (5.35)
        local n = ({['1'] = '1', ['2'] = '2', both = 'both', all = 'both'})[a or '']
        if n then set.primers = n; save() end
        chat((n and 'Primers shown: ' or '//mmp primers 1|2|both  (or right-click a primer under the map in Mhaura). Now: ') .. ({both = 'Both', ['1'] = 'Vol. 1 Only', ['2'] = 'Vol. 2 Only'})[set.primers or 'both'] .. '.')
    elseif cmd == 'abycheck' then
        local now_t = os.time()
        local function mmss(t) return t and ('%d:%02d'):format(floor((t - now_t) / 60), (t - now_t) % 60) or 'none' end
        chat('Abyssea time left - from the game\'s lines: ' .. mmss(V.aby.ends) .. ', from the Visitant buff: ' .. mmss(V.aby.buff_end)
            .. ', gap learnt: ' .. (V.aby.off and (V.aby.off .. 's') or 'not yet'))
    elseif cmd == 'demo' then
        demo = not demo; V.zone = nil; set.show = true; big = false; dirty = true; t_floor, t_scan = 0, 0
        chat(demo and 'Demo: made-up characters in East Ronfaure. //mmp demo again to stop.' or 'Demo off.')
    elseif cmd == 'center' then center()
    elseif cmd == 'reset' then V.ref = nil; set.x, set.y, set.size, set.big, V.bx, V.by = -1, -1, DEFAULT.size, 0, 0, 0; save(); dirty = true
    elseif cmd == 'clear' then
        DAT.drop(); DAT.clear(); DAT.pack_list = nil
        local r = V.rec; V.rec = nil; set_rec(r); dirty = true; chat('Map pieces thrown away. They are cut again as you look at them.')
    elseif cmd == 'sync' then
        save_now()
        local t = {}
        for k in pairs(DEFAULT) do if not NO_SYNC[k] then t[#t + 1] = k .. '=' .. tostring(set[k]) .. ';' end end
        windower.send_ipc_message('mmp|sync|' .. table.concat(t)); chat('Position, size and options sent to your other characters.')
    elseif cmd == 'check' then
        local me = me_mob()
        local ok, id, px, py = pcall(function() return windower.ffxi.get_map_data(me.x, me.y, me.z) end)
        chat(('Zone %s, map %s of %d, game says: %s %s %s'):format(tostring(V.zone), tostring(V.rec and V.rec[1]), #(TABLE[V.zone or -1] or {}), tostring(id), tostring(px), tostring(py)))
        if me and V.rec then chat(('Here: %.1f, %.1f'):format(to_px(V.rec, me.x, me.y))) end
        chat('Map packs: ' .. (#DAT.packs() > 0 and table.concat(DAT.packs(), ', ') or 'none found'))
        for i, s in ipairs(V.src) do chat(('%s %s  %dx%d  %s'):format(i == V.si and '>' or ' ', s.name, s.w, s.h, s.rel)) end
        if DAT.error then chat('Last problem: ' .. tostring(DAT.error)) end
    else
        chat('//mmp settings, (show/hide), big, maps, shape <name>, theme <name>, range <yalms>, dots <n>, demo, sync, center, reset, clear, check, find <name>, nms')
        chat('On or off: //mmp pan (the map moves smoothly), mid (always in the middle), mobs, npcs, players, party, pets, places, names, line, scan, legend, loot, special, gather, doors, shops, trusts, seen, banner, figure, moving, pulse' .. (TOGGLE.share and ', share, ask' or ''))
    end
end)

windower.register_event('zone change', function() V.close_menu(); V.hit_by, V.hot, V.dead, V.left = {}, {}, {}, {}; V.free, V.settle, V.asked = nil, nil, nil; V.pan.forget(); around, scans, track = {}, {}, nil; V.live, V.found = {}, nil; V.manual, V.floor = false, nil; if not demo then V.zone = nil end; t_floor = 0 end)
-- one map at a time: the FFXIDB plugin goes when this loads, and again a little later in case Windower was still starting it
-- (5.25.3) is the FFXIDB plugin loaded by something (Windower's settings or init script, or AddonManager)? Unloading a
-- plugin that isn't loaded only prints a red "not loaded" error
function V.ffxidb_loads()
    -- (5.29.3) only a real load counts: "load ffxidb" in the init script (comments left out) or <plugin>ffxidb</plugin> in a settings file
    local root = windower.windower_path or ''
    local function read(path)
        local f = io.open(path, 'r')
        if not f then return nil end
        local txt = (f:read('*a') or ''):lower()
        f:close()
        return txt
    end
    local init = read(root .. 'scripts/init.txt')
    if init then
        for line in init:gmatch('[^\r\n]+') do
            local code = line:gsub('//.*$', '')
            for part in code:gmatch('[^;]+') do
                if part:match('^%s*load%s+ffxidb%s*$') or part:match('^%s*load%s+ffxidb%s') then return true end
            end
        end
    end
    for _, path in ipairs({root .. 'settings.xml', windower.addon_path .. '../AddonManager/data/settings.xml'}) do
        local txt = read(path)
        if txt and txt:find('<plugin>%s*ffxidb%s*</plugin>') then return true end
    end
    return false
end
local function no_ffxidb() if V.ffxidb_loads() then windower.send_command('unload ffxidb') end end
no_ffxidb()
if not windower.ffxi.get_player() then coroutine.schedule(no_ffxidb, 15) end
windower.register_event('login', function() who = nil; t_floor = 0 end)
windower.register_event('logout', function() if save_at then save_now() end; who = nil end)
windower.register_event('unload', function() if save_at then save_now() end; V.close_menu(); DAT.drop(); DAT.close(V.src); destroy() end)
load_settings()

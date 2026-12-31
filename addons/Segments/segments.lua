-- Segments: Copyright (c) 2026, Draylo. All rights reserved.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
_addon.name     = 'Segments'
_addon.author   = 'Draylo'
_addon.version  = '5.0.3'
_addon.commands = {'segments', 'seg'}
-- Windower grows its room for text in steps, for every addon together, and the screen flashes for a frame when it does.
-- So hidden spare texts are made when the addon loads (when a reload flashes anyway), as many as this character's
-- busiest moment needed last time, and every text made later lets one spare go first: windows opening later fit in
-- the room already there instead of growing it. (The number is kept per character in data/textpeak_<name>.txt.)
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off segments: Windower draws them)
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

require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)

--[[
  Counts Moogle Segments in Odyssey (Sheol A, B, C).

  Stays dormant everywhere else: no display and nothing running until you
  zone into Sheol, where the box appears by itself. It disappears again when
  you leave. Put "lua load segments" in your Windower init file and forget it.

  On entering Sheol it reads your segment total (the same data as the
  Currencies menu), and again after you leave, then prints the difference -
  that includes the bonus from the vortex at the end.

  The panel shows: segments this run (live, from the game's messages, with
  a flash and "+N" when you gain some), how many you own now (what you had on
  entry plus this run), how many you had on entry, and your last / best run.
  Drag it from anywhere on the panel.

  The moogle picture is read from your own game files the first time (an
  item icon, by default the Moogle Masque). Try others with //seg icon <id>,
  or put your own picture in the folder as images/moogle.png.

  Commands
    //seg              show the numbers in chat
    //seg reset        start this run's count over
    //seg show | hide  hide the box in Sheol too (it stays hidden, still counting, until //seg show);
                       outside Sheol, show brings it up to position it. Never in Sheol Gaol.
    //seg izzat on|off the small Izzat counter on the right of the panel
    //seg summary      the last run's numbers (this run's, in Sheol) on screen until you click
                       them, press Esc or type it again, and in the chat
    //seg debug        show the last segment message the game sent
    //seg test [n]     play a pretend +n gain (shows the animation)
    //seg size <n>     text size of the panel (default 11, 5 to 24; or hold Ctrl
                       and scroll the wheel over the panel)
    //seg mog on|off   boss moogle + camera moogle projecting this run's
                       segments (images/mog_boss.png, mog_camera.png, mog_beam.png)
    //seg parade on|off  monsters chasing a moogle along the bottom
                       (images/parade/*.png, see below)
    //seg halo on|off  purple Agon halo in the bottom-right corner (images/halo.png)
    //seg rabao on|off   when Odyssey sends you back to Rabao, a moogle pops
                       up and throws a bomb (images/rabao/*.png, see below)
    //seg bomb         play the Rabao bomb now (to see it / test it); the POW
                       burst shows the run's segments and your total
    //seg bomb <n>     keep its numbers up for n seconds (8 by default)
    //seg bomb stay    keep them up until you click them, press Esc or change zone
    //seg agon on|off  the Agon Halo corner under "Last": a little animated
                       picture of the floor's Agon beastmen once one is near,
                       Unbroken / Breached / Shattered, and the picture falls
                       over when they're all defeated
    //seg agon demo    play the Agon corner through (for screenshots)
    //seg chest on|off open Sheol's chests, coffers and strongboxes by themselves
                       when the opener is next to one (the character you play)
    //seg chest <name> [on|off]  have another character open them (one that
                       doesn't fight, say), for all your windows
    //seg info on|off  what your target in Sheol is weak to: slashing, piercing, blunt, its
                       best element, and a skull if Cruel Joke works (SheolHelper's numbers)
    //seg info head    above the monster's head (only the one you target)
    //seg info box     in a small box instead, with every element
                       (drag either one, Ctrl + wheel resizes it, //seg info reset)
    //seg info demo    made-up numbers over your target or you, anywhere
    //seg icon <id>    item icon in the header when the moogles are off, e.g.
                       10429 Moogle Masque, 268 N. Moogle Statue,
                       10127 Cipher: Moogle, 10059 Moogle (mount)

  The parade runs there and back: the line of monsters chases the moogle to the
  right, a short pause, then the sunglasses moogle chases a new line of monsters
  (Medusa, a Troll, the Mamool Ja king, a Skeleton, a Quadav, a Flan, a Soulflayer, a Wyrm) back to the
  left, throwing Mog Bombs at them. Those pictures are in images/parade_back/
  (medusa_00.png ..., mog_run_00.png, mog_throw_00.png ...), facing left; the
  bomb and its explosion reuse images/rabao/bomb_XX and boom_XX. If images/parade_back
  is missing the parade just loops one way like before.

  Parade pictures: images/parade/<name>_00.png, _01.png ... (animation frames),
  or a single images/parade/mamool.png, lamia.png, orc.png, yagudo.png,
  bomb.png, mandragora.png, dvergr.png and moogle.png - square transparent PNGs,
  facing right, feet at the bottom. Any that are missing are simply skipped.

  Rabao bomb pictures (images/rabao/): mog_walk_XX, mog_idle_XX, mog_throw_XX
  (the moogle), bomb_XX (the Mog Bomb, spinning), boom_XX (the explosion) and
  pow.png (the comic burst behind the numbers). If any set is missing the
  bomb is quietly skipped. The POW also shows your gil and, in brackets, the
  gil of all your characters that use Segments (each one saves its own in
  data/<name>.lua, so it's whatever they had the last time they ran it).

  Agon pictures (images/agon/): <type>_idle_XX.png (battle stance, looping)
  and <type>_die_XX.png (falling over), for quadav, orc, yagudo, antica,
  sahagin, tonberry, lamia, troll and mamool.

  Playing several characters at once? Type //seg main on the one you play. Your other
  windows then show nothing and watch nothing: they only note their segments and gil when
  a run starts and when it ends, and the one you play prints everyone's total afterwards.
    //seg main         this is the character you play (the others only tally)
    //seg phone        the Moglophone window (the old Moglophone addon, now part of Segments): gets the Moglophone
                       from the ??? in Rabao for each character, as soon as its 20 hour wait is over. Off until
                       //seg phone on; then it works on every character with Segments loaded, the ones that
                       only tally included. //seg phone help for the rest
    //seg main off     every window shows everything again
    //seg tally        print everyone's last run again

  Multibox safe: each character keeps its own file (data/<name>.lua) and only
  counts its own segment messages.
]]

local texts = require('texts')
local images = require('images')
local icon_extractor = require('icon_extractor')
local files = require('files')
local res   = require('resources')
local packets = require('packets')

---------------------------------------------------------------- settings / per-character data
---------------------------------------------------------------- the panel
local function solid(r, g, b, a)
    return images.new({color = {alpha = a, red = r, green = g, blue = b},
                       texture = {fit = false}, size = {width = 10, height = 10}, draggable = false})
end
-- "Boss" look: a boss moogle beside the panel and a camera moogle on its
-- corner, projecting this run's segments as a hologram above it. Uses
-- images/mog_boss.png, mog_camera.png and mog_beam.png (cut-out PNGs).
local IMG = windower.addon_path .. 'images/'
local BOSS_W, BOSS_H, CAM_W, CAM_H, BACK_W, BACK_H = 432, 723, 277, 349, 313, 437
local bg     = solid(10, 13, 26, 225)       -- body
local head   = solid(46, 30, 78, 240)       -- header (Odyssey purple)
local glow   = solid(120, 70, 190, 70)      -- soft band under the title
local accent = solid(255, 196, 70, 255)     -- gold line
-- A picture that only bothers the game when something really changes: told to hide while hidden, or to stay where it is, it does
-- nothing. (The parade alone has some 180 pictures, and most are hidden at any moment.)
local function calm(im, names)
    for _, k in ipairs(names) do
        local real, a, b = im[k], nil, nil
        rawset(im, k, function(t, x, y)
            if x == nil then return real(t) end
            if x == a and y == b then return end
            a, b = x, y
            return real(t, x, y)
        end)
    end
    return im
end
local function picture()
    local im = calm(images.new({texture = {fit = false}, size = {width = 10, height = 10}, draggable = false}), {'pos', 'size', 'alpha'})
    local show, hide, on = im.show, im.hide, nil
    rawset(im, 'show', function(t) if on ~= true then on = true; show(t) end end)
    rawset(im, 'hide', function(t) if on ~= false then on = false; hide(t) end end)
    return im
end
local beam, camera, camera_back, boss = picture(), picture(), picture(), picture()
local pic    = images.new({texture = {fit = false}, size = {width = 40, height = 40}, draggable = false})
local function T(size, drag, bold)
    return texts.new('', {pos = {x = 0, y = 0},
        text = {font = 'Consolas', size = size, stroke = {width = 2, alpha = 235, red = 0, green = 0, blue = 0}},
        bg = {visible = false}, flags = {draggable = drag, bold = bold}})
end
local function H(size, bold)                -- hologram text: thin, glowing
    return texts.new('', {pos = {x = 0, y = 0},
        text = {font = 'Arial', size = size, alpha = 235, stroke = {width = 1, alpha = 150, red = 60, green = 25, blue = 0}},
        bg = {visible = false}, flags = {draggable = false, bold = bold}})
end
local title, subtitle, body = T(15, true, true), T(9, false, false), T(11, false, true)
local holo_label, holo_num, holo_sub = H(9, false), H(22, false), H(9, true)
local halo = picture()
-- the real Agon Halo, recorded from the game (seen from the front, spike on top):
-- images/halo_front/<width>/00.png, 01.png ... in a few widths; the width nearest the one wanted is used,
-- so it's never shrunk much (big shrinks look speckled in game). ASPECT = height / width.
-- Without them, the single images/halo.png picture is used instead.
local HALO = {imgs = {}, px = nil, cur = nil, live = false, FPS = 10, DIR = 'halo_glow', ASPECT = 0.593, SIZE = 1.25}
function HALO.sizes()
    if HALO.list == nil then
        HALO.list = {}
        for _, px in ipairs({100, 118, 139, 164, 193, 228, 268, 316, 373, 440, 519, 612}) do
            if windower.file_exists(('%s%s/%d/00.png'):format(IMG, HALO.DIR, px)) then HALO.list[#HALO.list + 1] = px end
        end
    end
    return HALO.list
end
function HALO.any() return #HALO.sizes() > 0 end
function HALO.load(hs)                           -- this size's frames, one picture each, loaded once
    local list = HALO.sizes()
    if #list == 0 then return end
    local px = list[#list]
    for _, p in ipairs(list) do if p >= hs then px = p break end end
    if px == HALO.px then return end
    for _, im in ipairs(HALO.imgs) do im:hide(); if im.destroy then im:destroy() end end
    HALO.imgs, HALO.cur, HALO.px = {}, nil, px
    for k = 0, 63 do
        local f = ('%s%s/%d/%02d.png'):format(IMG, HALO.DIR, px, k)
        if not windower.file_exists(f) then break end
        local im = picture(); im:path(f); im:hide()
        HALO.imgs[#HALO.imgs + 1] = im
    end
end
function HALO.place(cx, cy, w)                  -- w wide, centred on (cx, cy)
    local h = math.floor(w * HALO.ASPECT + 0.5)
    local x, y = cx - math.floor(w / 2), cy - math.floor(h / 2)
    HALO.load(w)
    if HALO.at ~= x .. ',' .. y .. ',' .. w then
        HALO.at = x .. ',' .. y .. ',' .. w
        for _, im in ipairs(HALO.imgs) do im:pos(x, y); im:size(w, h) end
    end
    HALO.live = true
end
function HALO.hide()
    HALO.live = false
    for _, im in ipairs(HALO.imgs) do im:hide() end
    HALO.cur = nil
end
function HALO.step(now)                          -- every frame: show the frame for this moment
    if not HALO.live or #HALO.imgs == 0 then return end
    local k = math.floor(now * HALO.FPS) % #HALO.imgs + 1
    if k == HALO.cur then return end
    if HALO.cur and HALO.imgs[HALO.cur] then HALO.imgs[HALO.cur]:hide() end
    HALO.imgs[k]:show(); HALO.cur = k
end
-- the parade: monsters chasing a moogle across the bottom of the panel
local PARADE = {'moogle', 'mamool', 'lamia', 'orc', 'yagudo', 'bomb', 'mandragora', 'dvergr'}
local PARADE_SCALE = {0.80, 1.0, 1.0, 1.05, 1.0, 0.85, 0.72, 1.35}   -- relative sizes (the Dvergr is big)
local parade_imgs, parade_loaded = {}, false   -- parade_imgs[i][k] = one picture per animation frame
local bang  = calm(T(12, false, true), {'size', 'text', 'pos'})     -- "!" over the moogle's head
local sweat = calm(T(10, false, true), {'size', 'text', 'pos'})     -- sweat drops
local parts = {bg, head, glow, accent, beam, camera, camera_back, boss, pic, title, subtitle, body, holo_label, holo_num, holo_sub, halo}
local parade_parts = {bang, sweat}
local boss_parts = {[beam] = true, [camera] = true, [boss] = true, [holo_label] = true, [holo_num] = true, [holo_sub] = true}

-- gain animation: the camera moogle turns round (back view), hops, the beam
-- flares and the number counts up; then he turns back to face you
local anim_start, anim_from = nil, 0
local cam_geo = {x = 0, y = 0, w = 10, h = 10, lens_y = 0}
local mog_loaded = false
local pic_ok = false

-- "box" keeps the old name for position/visibility so the rest of the code is unchanged
local box = {}
local agon_hide_ref = nil      -- set once the Agon corner is defined (further down)
local origin = {x = 400, y = 120}
local title_at = {x = 0, y = 0}
local sub_plain = 'Odyssey'     -- the subtitle without colour codes (to centre it)
function box:pos(x, y)
    if x then origin.x, origin.y = x, y else return origin.x, origin.y end
end
function box:hide()
    if agon_hide_ref then agon_hide_ref() end
    for _, o in ipairs(parts) do o:hide() end
    for _, o in ipairs(parade_parts) do o:hide() end
    HALO.hide()
end

-- Moogle Mastery is only ever shown in messages: "...your Moogle Mastery is now XX" when it
-- goes up, and the Pilgrim Moogle's report ("Sheol A: III" ...). Both are read when they come
-- in; //seg mastery <A|B|C> <n> sets it by hand.
local SG = {}   -- small helpers kept in one table (Lua allows only 200 top-level locals)
SG.ROMAN = {I = 1, V = 5, X = 10, L = 50}
SG.mastery_report_until = 0
function SG.roman(r)
    local n, prev = 0, 0
    for i = #r, 1, -1 do
        local v = SG.ROMAN[r:sub(i, i)] or 0
        if v < prev then n = n - v else n = n + v; prev = v end
    end
    return n
end
local data = {run = 0, total = nil, last_run = 0, best = 0, in_run = false,
              run_started = 0, start_total = nil, x = 400, y = 120, size = 11, icon = 10429, mog = true,
              parade = true, halo = true, rabao = true}
local data_file, char_name
local function mog_on()
    return data.mog ~= false and windower.file_exists(IMG .. 'mog_boss.png') and windower.file_exists(IMG .. 'mog_camera.png')
end

local function msg(t) windower.add_to_chat(207, '[Segments] ' .. t) end
-- The list of everyone around you is big in Odyssey and costs the most to ask for: the Agon corner and the map share one.
function SG.mobs(now)
    if not SG.mob_list or now - SG.mob_at >= 0.45 then SG.mob_list, SG.mob_at = windower.ffxi.get_mob_array() or {}, now end
    return SG.mob_list
end
-- your gil, without reading every bag for it
function SG.gil()
    local ok, g = pcall(windower.ffxi.get_items, 'gil')
    if ok and type(g) == 'number' then return g end
    local items = windower.ffxi.get_items()
    return items and items.gil or nil
end

---------------------------------------------------------------- the Agon Halo corner
-- Under "Last": the floor's Agon Halo. Its beastmen (Quadav, Orc, Yagudo in Sheol A;
-- Antica, Sahagin, Tonberry in B; Lamia, Troll, Mamool Ja in C) show as a little
-- animated picture once one is near enough for the game to send it, and the picture
-- falls over when they're all defeated. Unbroken = halo standing, Breached = halo
-- destroyed but beastmen left, Shattered = halo and beastmen all gone.
-- It only reads what's around you; nothing is sent to the server.
-- In game the halo is "Agon Halo" and its beastmen are "Agon <title>" (Agon Cleric,
-- Agon Phalanx, Agon Vizier ...): the title doesn't say which beastman it is, so the
-- type comes from the monster's model number. SG.BEASTMEN knows the game's own numbers,
-- the kings on the last floor included, so there's nothing to teach. (You can't target
-- them while the halo stands anyway.) If the game ever adds a new one,
-- //seg agon is <type> names the one it just asked about.
local AGON_DIR = IMG .. 'agon/'
SG.AGON_MODELS = {}            -- [model number] = 'lamia' ...
SG.agon_models_file = files.new('data/agon_models.lua')
function SG.agon_models_load()
    local f = loadfile(windower.addon_path .. 'data/agon_models.lua')
    local ok, t = pcall(f or function() return nil end)
    if ok and type(t) == 'table' then SG.AGON_MODELS = t end
    -- the halo's own models and a lynx: could only have been taught by mistake (the beastmen can't be targeted)
    for _, k in ipairs({2141, 2142, 2143, 2144, 2145, 2146, 2246}) do SG.AGON_MODELS[k] = nil end
end
function SG.agon_models_save()
    local parts_ = {}
    for k, v in pairs(SG.AGON_MODELS) do parts_[#parts_ + 1] = ('[%d] = %q'):format(k, v) end
    table.sort(parts_)
    SG.agon_models_file:write('return {' .. table.concat(parts_, ', ') .. '}')
end
SG.agon_models_load()
SG.KINGS = {[1863] = 'gulool', [3067] = 'gulool', [1865] = 'medusa', [3076] = 'medusa', [1867] = 'gurfurlur', [3072] = 'gurfurlur',
            [782] = 'adamantking', [1011] = 'bakgodek', [781] = 'tzeexicu'}
SG.KING_NAME = {gulool = 'Gulool Ja Ja', medusa = 'Medusa', gurfurlur = 'Gurfurlur', adamantking = "Za'Dha Adamantking",
                bakgodek = 'Bakgodek', tzeexicu = 'Tzee Xicu'}
SG.BEASTMEN = {             -- {first model, last model, type}
    {580, 611, 'yagudo'}, {1064, 1069, 'yagudo'}, {1081, 1091, 'yagudo'}, {2076, 2114, 'yagudo'}, {3112, 3113, 'yagudo'}, {3156, 3156, 'yagudo'},
    {612, 643, 'orc'}, {977, 1050, 'orc'}, {2036, 2075, 'orc'}, {3088, 3090, 'orc'},
    {644, 689, 'quadav'}, {1051, 1055, 'quadav'}, {2115, 2130, 'quadav'}, {2154, 2155, 'quadav'},
    {1177, 1254, 'tonberry'}, {2379, 2379, 'tonberry'}, {1255, 1297, 'antica'}, {1298, 1338, 'sahagin'}, {3071, 3071, 'sahagin'},
    {1584, 1585, 'mamool'}, {1600, 1639, 'mamool'}, {1781, 1781, 'mamool'}, {3068, 3069, 'mamool'}, {3110, 3110, 'mamool'}, {3995, 3995, 'mamool'},
    {1640, 1680, 'lamia'}, {1784, 1784, 'lamia'}, {3077, 3077, 'lamia'}, {1681, 1719, 'troll'}, {3073, 3074, 'troll'}}
-- model -> type (and true for a king)
function SG.beast_type(mdl)
    if not mdl then return nil end
    if SG.KINGS[mdl] then return SG.KINGS[mdl], true end
    for _, r in ipairs(SG.BEASTMEN) do if mdl >= r[1] and mdl <= r[2] then return r[3] end end
    return nil
end
function SG.mob_model(m) return m and m.models and m.models[1] or nil end
function SG.is_halo(n) return n:find('halo', 1, true) or n:find('fetter', 1, true) or n:find('gyve', 1, true) end
function SG.is_agon(n) return n:sub(1, 5) == 'agon ' and not SG.is_halo(n) end
local AGON_TYPES = {'quadav', 'orc', 'yagudo', 'antica', 'sahagin', 'tonberry', 'lamia', 'troll', 'mamool',
                    'medusa', 'gurfurlur', 'gulool', 'adamantking', 'bakgodek', 'tzeexicu'}
local AGON_WORD = {seek = 'Searching...', unbroken = 'Unbroken', breached = 'Breached', shattered = 'Shattered'}
local AGON_COL = {seek = {150, 150, 170}, unbroken = {255, 120, 90}, breached = {255, 214, 96}, shattered = {120, 255, 150}}
local agon_label, agon_word = T(9, false, true), T(9, false, true)
local AG = {state = 'seek', ids = {}, idle = {}, die = {}, shown = nil}
local agon_geo = nil              -- where the corner goes (set by layout)
local agon_last_scan, agon_px, agon_py = 0, nil, nil
local function agon_on() return data.agon ~= false end
local function agon_frames(kind, typ)
    local list = {}
    for k = 0, 31 do
        local f = ('%s%s_%s_%02d.png'):format(AGON_DIR, typ, kind, k)
        if not windower.file_exists(f) then break end
        list[#list + 1] = f
    end
    return list
end
local function agon_hide()
    agon_label:hide(); agon_word:hide()
    for _, o in ipairs(AG.idle) do o:hide() end
    for _, o in ipairs(AG.die) do o:hide() end
    AG.shown, AG.words = nil, nil
end
-- pictures for one beastman type (made once, re-pointed when the type changes)
local function agon_use(typ)
    if AG.loaded == typ then return end
    AG.loaded = typ
    for _, kind in ipairs({'idle', 'die'}) do
        local set, list = AG[kind], agon_frames(kind, typ)
        for k, f in ipairs(list) do
            if not set[k] then set[k] = picture() end
            set[k]:path(f); set[k]:hide()
        end
        for k = #list + 1, #set do set[k]:hide() end
        AG[kind .. '_n'] = #list
    end
end
local function agon_reset()
    AG.state, AG.ids, AG.type, AG.halo_id, AG.halo_dead, AG.hx, AG.hy, AG.die_start, AG.seen = 'seek', {}, nil, nil, false, nil, nil, nil, false
    AG.kings, AG.king_list, AG.unknown_at = {}, {}, nil
end
local function agon_dead(m) return m.hpp == 0 or m.status == 2 or m.status == 3 end
-- look at the monsters around you (a few times a second)
local function agon_scan(now)
    if AG.demo then return end
    AG.kings, AG.king_list = AG.kings or {}, AG.king_list or {}
    if now - (AG.models_read or 0) > 60 then AG.models_read = now; SG.agon_models_load() end   -- pick up what other windows taught
    local me = windower.ffxi.get_mob_by_target('me')
    if me then
        -- a big jump means a conflux or translocator took you to another floor: start over
        if agon_px and ((me.x - agon_px) ^ 2 + (me.y - agon_py) ^ 2) > 60 * 60 then agon_reset() end
        agon_px, agon_py = me.x, me.y
    end
    local mobs = SG.mobs(now)
    local halo_m
    for _, m in pairs(mobs) do
        if m.spawn_type == 16 and m.name and SG.is_halo(m.name:lower()) then
            if not halo_m or m.id == AG.halo_id then halo_m = m end
        end
    end
    if halo_m and halo_m.id ~= AG.halo_id then agon_reset(); AG.halo_id = halo_m.id end
    if halo_m then
        if agon_dead(halo_m) then AG.halo_dead = true end
        AG.hx, AG.hy = halo_m.x, halo_m.y
    end
    local counts, taught = {}, {}
    local unknown, unknown_name
    AG.near = 0
    for _, m in pairs(mobs) do
        local low = m.name and m.name:lower() or ''
        local typ, king
        if m.spawn_type == 16 then typ, king = SG.beast_type(SG.mob_model(m)) end
        -- a king counts whatever the game calls him
        if m.spawn_type == 16 and m.name and m.x and (SG.is_agon(low) or (king and not SG.is_halo(low))) then
            -- Agons get pulled away from their halo while you fight them, so be generous:
            -- near the halo (90 yalms) or near you (50 yalms)
            local near_halo = AG.hx and ((m.x - AG.hx) ^ 2 + (m.y - AG.hy) ^ 2) < 90 * 90
            local near_me = me and ((m.x - me.x) ^ 2 + (m.y - me.y) ^ 2) < 50 * 50
            if near_halo or near_me or not AG.hx then
                AG.ids[m.id] = not agon_dead(m)
                AG.seen = true
                AG.near = AG.near + 1
                local mdl = SG.mob_model(m)
                if king then
                    if not AG.kings[m.id] then AG.king_list[#AG.king_list + 1] = m.id end
                    AG.kings[m.id] = {type = typ, dead = agon_dead(m)}
                end
                if typ then counts[typ] = (counts[typ] or 0) + 1
                elseif SG.AGON_MODELS[mdl or -1] then taught[SG.AGON_MODELS[mdl]] = (taught[SG.AGON_MODELS[mdl]] or 0) + 1
                elseif mdl then unknown, unknown_name = mdl, m.name end
            end
        end
    end
    local best, bn = nil, 0
    if not next(counts) then counts = taught end     -- anything taught by hand only fills a gap
    for typ, c in pairs(counts) do if c > bn then best, bn = typ, c end end
    -- the last floor: the kings. A king still standing is the one shown (they take turns if there are several)
    local up = {}
    for _, id in ipairs(AG.king_list) do if not AG.kings[id].dead then up[#up + 1] = AG.kings[id].type end end
    if #up > 0 then best = up[math.floor(now / 4) % #up + 1]
    elseif #AG.king_list > 0 then best = AG.kings[AG.king_list[#AG.king_list]].type end
    if best then AG.type = best end
    AG.counts = counts
    AG.unknown = unknown
    if unknown and not AG.type then
        AG.unknown_at = AG.unknown_at or now
        if now - AG.unknown_at > 5 and AG.told ~= unknown then
            AG.told = unknown
            msg(("I don't know what %s is (model %d). No need to target it: type //seg agon is <type>, one of %s."):format(
                unknown_name, unknown, table.concat(AGON_TYPES, ', ')))
        end
    end
    local any, alive = false, false
    for _, a in pairs(AG.ids) do any = true; if a then alive = true end end
    local st
    if not AG.seen and not AG.halo_id then st = 'seek'
    elseif AG.halo_dead and any and not alive then st = 'shattered'
    elseif AG.halo_dead then st = 'breached'
    else st = 'unbroken' end
    if st ~= AG.state then
        if st == 'shattered' then AG.die_start = now end
        AG.state = st
    end
end
local function agon_demo()
    AG.demo = true
    agon_reset()
    AG.type = AGON_TYPES[math.random(#AGON_TYPES)]
    AG.seen = true
    local t0 = os.clock()
    AG.state = 'seek'
    coroutine.schedule(function() if AG.demo then AG.state = 'unbroken' end end, 1.5)
    coroutine.schedule(function() if AG.demo then AG.state = 'breached' end end, 5)
    coroutine.schedule(function() if AG.demo then AG.state = 'shattered'; AG.die_start = os.clock() end end, 8.5)
    coroutine.schedule(function() AG.demo = false end, 16)
    return AG.type
end
-- every frame: words and the picture
local function agon_step(now)
    if not (agon_on() and agon_geo) then if not AG.off then agon_hide(); AG.off = true end return end
    AG.off = nil
    if now - agon_last_scan >= 0.5 then agon_last_scan = now; agon_scan(now) end
    local g = agon_geo
    local c = AGON_COL[AG.state]
    local words = table.concat({AG.state, AG.type or '', g.x, g.y, g.cx, g.ts, g.rh}, ' ')
    if words ~= AG.words then AG.words, AG.words_till, AG.words_at = words, now + 1, 0 end
    if now < AG.words_till and now >= AG.words_at then      -- (again for a second: a new text's width is known a moment later)
        AG.words_at = now + 0.1
        agon_label:text('\\cs(190,160,235)' .. (AG.state ~= 'seek' and SG.KING_NAME[AG.type or ''] or 'Agon Halo') .. ':\\cr')
        agon_word:text(('\\cs(%d,%d,%d)%s\\cr'):format(c[1], c[2], c[3], AGON_WORD[AG.state]))
        agon_label:size(g.ts); agon_word:size(g.ts)
        agon_label:pos(g.x, g.y)
        local ww = agon_word:extents() or (#AGON_WORD[AG.state] * g.ts * 0.75)
        if ww == 0 then ww = #AGON_WORD[AG.state] * g.ts * 0.75 end
        agon_word:pos(math.floor(g.cx - ww / 2), g.y + g.rh)
        agon_label:show(); agon_word:show()
    end
    -- the beastman: battle stance on a loop, then falling over once (and staying down)
    local set, k
    if AG.type and AG.state ~= 'seek' then
        agon_use(AG.type)
        if AG.state == 'shattered' and (AG.die_n or 0) > 0 then
            set = AG.die
            k = math.max(1, math.min(AG.die_n, math.floor((now - (AG.die_start or now)) * 10) + 1))
        elseif (AG.idle_n or 0) > 0 then
            set = AG.idle
            k = math.floor(now * 8) % AG.idle_n + 1
        end
    end
    local want = set and (set == AG.die and 'd' or 'i') .. k or nil
    if want ~= AG.shown then
        for _, o in ipairs(AG.idle) do o:hide() end
        for _, o in ipairs(AG.die) do o:hide() end
        if set and set[k] then
            local o = set[k]
            o:size(g.ps, g.ps); o:pos(math.floor(g.cx - g.ps / 2), g.py)
            o:alpha(AG.state == 'unbroken' and 170 or 255)   -- see-through while the halo protects them
            o:show()
        end
        AG.shown = want
    end
end

agon_hide_ref = function() agon_hide(); SG.iz_hide() end

---------------------------------------------------------------- (4.9) Izzat
-- What you hold now. The game says it with every gain ("You receive 1 izzat, for a total of 14.") but not when you spend
-- some. Its own counter on screen (0x075) knows at once, so that is used too - once it has agreed with the chat twice.
SG.iz_label, SG.iz_num, SG.iz_ok, SG.iz_flash = T(9, false, true), T(9, false, true), 0, 0
function SG.iz_hide() SG.iz_label:hide(); SG.iz_num:hide(); SG.iz_words = nil end
function SG.iz_step(now)
    local g = SG.iz_geo
    if not g then if SG.iz_words then SG.iz_hide() end return end
    local str = SG.commas(data.izzat or 0)
    local hot = now < SG.iz_flash
    local words = table.concat({str, g.cx, g.y, g.ts, hot and 1 or 0}, ' ')
    if words ~= SG.iz_words then SG.iz_words, SG.iz_till, SG.iz_at = words, now + 1, 0 end
    if now >= SG.iz_till or now < SG.iz_at then return end       -- (again for a second: a new text's width is known a moment later)
    SG.iz_at = now + 0.1
    local function put(t, txt, plain, y)
        t:text(txt); t:size(g.ts)
        local w = t:extents()
        if not w or w == 0 then w = #plain * g.ts * 0.75 end
        t:pos(math.floor(g.cx - w / 2), y); t:show()
    end
    put(SG.iz_label, '\\cs(190,160,235)Izzat:\\cr', 'Izzat:', g.y)
    put(SG.iz_num, ('\\cs(%s)%s\\cr'):format(hot and '140,255,170' or '255,214,96', str), str, g.y + g.rh)
end
function SG.izzat_line(clean)
    local g, total = clean:match('^You receive ([%d,]+) izzat, for a total of ([%d,]+)')
    g, total = g and tonumber((g:gsub(',', ''))), total and tonumber((total:gsub(',', '')))
    if not (g and total) then return false end
    local was = data.izzat_chat or 0
    if total == was then return true end                         -- the same line again
    data.izzat_run = (data.izzat_run or 0) + (total > was and total - was or g)      -- (lower than before: some was spent)
    data.izzat, data.izzat_chat = total, total
    SG.iz_flash = os.clock() + 2
    coroutine.schedule(function()                                -- does the counter on screen say the same?
        if data.izzat_chat ~= total or not SG.iz_bar then return end
        SG.iz_ok = SG.iz_bar == total and SG.iz_ok + 1 or 0
    end, 1)
    SG.ctx.save()
    return true
end
function SG.izzat_bar(raw)
    if #raw < 0x8C then return end
    local part = raw:sub(0x29, 0x8C)
    if part == SG.iz_raw then return end                         -- (it comes many times a second, mostly the same)
    SG.iz_raw = part
    for i = 0, 4 do
        local a, b, c, d = part:byte(i * 20 + 1, i * 20 + 4)
        local name = part:sub(i * 20 + 5, i * 20 + 20):match('^[^%z]*')
        if name:lower():find('izzat', 1, true) then
            local n = tonumber(name:match('(%d+)%D*$')) or a + b * 256 + c * 65536 + d * 16777216
            SG.iz_bar = n
            if SG.iz_ok >= 2 and n < 100000 and n ~= data.izzat then
                if n < (data.izzat or 0) then data.izzat_chat = n end                 -- spent
                data.izzat = n; SG.ctx.save()
            end
            return
        end
    end
end

local parade_have = {}      -- [i] = true when the monster has a picture
local parade_frames = {}    -- [i] = list of animation frames (images/parade/<name>_00.png, _01 ...)
local parade_cur = {}       -- [i] = frame currently shown
local function parade_on()
    if data.parade == false then return false end
    if not parade_loaded then
        -- the halo's frames first, so the parade runs over it as before
        if data.halo ~= false then HALO.load(math.floor((data.size or 11) * 5.2 * 5)) end   -- about right; the first layout fixes it
        for i, n in ipairs(PARADE) do
            local list = {}
            for k = 0, 31 do
                local f = ('%sparade/%s_%02d.png'):format(IMG, n, k)
                if not windower.file_exists(f) then break end
                list[#list + 1] = f
            end
            if #list == 0 and windower.file_exists(IMG .. 'parade/' .. n .. '.png') then
                list[1] = IMG .. 'parade/' .. n .. '.png'
            end
            parade_frames[i] = list
            parade_have[i] = #list > 0
            parade_cur[i] = nil
            -- every frame gets its own picture, loaded once; animating just shows/hides them
            -- (no file reads while the parade runs)
            if not parade_imgs[i] then
                parade_imgs[i] = {}
                for k, f in ipairs(list) do
                    local im = picture(); im:path(f); im:hide()
                    parade_imgs[i][k] = im
                    parade_parts[#parade_parts + 1] = im
                end
            end
        end
        parade_loaded = true
    end
    return parade_have[1] == true     -- the moogle is the star; no moogle, no parade
end

-- the return leg: the sunglasses moogle chases a different line of monsters back (facing left)
local PB = {'medusa', 'troll', 'mamoolking', 'skeleton', 'quadav', 'flan', 'soulflayer', 'wyrm'}
local PB_SCALE = {1.05, 1.3, 1.1, 1.0, 1.0, 0.9, 1.05, 2.0}      -- relative sizes, leader first (the wyrm is big)
local PB_MOG_SCALE = 1.15
-- how much of each picture's width the body takes up (the wyrm and the flan are long, the moogle is small)
local PB_BODY = {0.65, 0.7, 0.9, 0.6, 0.7, 0.95, 0.75, 1.0}
local PB_MOG_BODY = 0.45
local pb_set, pb_run, pb_throw, pb_bomb, pb_boom = {}, {}, {}, {}, {}
local pb_loaded, pb_ok, pb_any = false, false, false
local pb_t0 = nil      -- when the parade started showing: every showing starts with the trip to the right
local function pb_frames(prefix)
    local list = {}
    for k = 0, 63 do
        local f = ('%s_%02d.png'):format(prefix, k)
        if not windower.file_exists(f) then break end
        list[#list + 1] = f
    end
    return list
end
local function pb_make(list)
    local set = {}
    for k, f in ipairs(list) do
        local im = picture(); im:path(f); im:hide()
        set[k] = im
        parade_parts[#parade_parts + 1] = im
    end
    return set
end
local function parade_back_on()
    if data.parade == false then return false end
    if not pb_loaded then
        pb_loaded = true
        local PBD = IMG .. 'parade_back/'
        local ok = true
        for i, n in ipairs(PB) do
            local list = pb_frames(PBD .. n)
            if #list == 0 then ok = false end
            pb_set[i] = pb_make(list)
        end
        pb_run, pb_throw = pb_make(pb_frames(PBD .. 'mog_run')), pb_make(pb_frames(PBD .. 'mog_throw'))
        pb_bomb, pb_boom = pb_make(pb_frames(IMG .. 'rabao/bomb')), pb_make(pb_frames(IMG .. 'rabao/boom'))
        pb_ok = ok and #pb_run > 0 and #pb_throw > 0
    end
    return pb_ok
end
local function pb_scale(i) return PB_SCALE[i] or PB_MOG_SCALE end
local function pb_body(i) return PB_BODY[i] or PB_MOG_BODY end
-- each runner's distance behind the leader (to its picture's back edge); the moogle is last.
-- Spaced by body width so big ones (the wyrm) don't run into the one in front.
local function pb_layout(sz, gap)
    local offs = {0}
    local n = #PB
    for i = 1, n do
        local a, b = math.floor(sz * pb_scale(i)), math.floor(sz * pb_scale(i + 1))
        offs[i + 1] = offs[i] - a * (1 - pb_body(i)) / 2 + b * (1 + pb_body(i + 1)) / 2 + gap * ((i == n) and 0.5 or 0.22)
    end
    return offs, offs[n + 1] + gap * 0.9
end
local function halo_on()
    return data.halo ~= false and (HALO.any() or windower.file_exists(IMG .. 'halo.png'))
end

local function commas(n)
    if not n then return '?' end
    local s = tostring(math.floor(n))
    while true do
        local k
        s, k = s:gsub('^(%d+)(%d%d%d)', '%1,%2')
        if k == 0 then break end
    end
    return s
end

-- the tables (mastery, pop kills ...) written as Lua so the file loads back with loadfile
function SG.ser(t)
    if type(t) ~= 'table' then return tostring(t) end
    local out = {}
    for k, v in pairs(t) do
        local key = type(k) == 'number' and ('[%d]'):format(k) or ('[%q]'):format(k)
        out[#out + 1] = key .. ' = ' .. (type(v) == 'table' and SG.ser(v) or (type(v) == 'string' and ('%q'):format(v) or tostring(v)))
    end
    table.sort(out)
    return '{' .. table.concat(out, ', ') .. '}'
end
function SG.extra_fields()
    local more = {}              -- where the map and pop box are, and the run's floor (so a reload keeps them)
    for _, k in ipairs({'map_x', 'map_y', 'map_size', 'map_zoom', 'pop_x', 'pop_y', 'pop_size', 'floor'}) do
        if tonumber(data[k]) then more[#more + 1] = (', %s = %d'):format(k, math.floor(data[k])) end
    end
    for _, k in ipairs({'info_x', 'info_y', 'info_size', 'info_hx', 'info_hy', 'info_hsize'}) do         -- (4.8) //seg info
        if tonumber(data[k]) then more[#more + 1] = (', %s = %d'):format(k, math.floor(data[k])) end
    end
    for _, k in ipairs({'izzat', 'izzat_run', 'izzat_chat', 'last_izzat', 'bomb_stay'}) do                -- (4.9)
        if tonumber(data[k]) then more[#more + 1] = (', %s = %d'):format(k, math.floor(data[k])) end
    end
    if data.hidden then more[#more + 1] = ', hidden = true' end
    if data.izzat_on == false then more[#more + 1] = ', izzat_on = false' end
    if data.info == false then more[#more + 1] = ', info = false' end
    if data.info_mode == 'box' then more[#more + 1] = ", info_mode = 'box'" end
    if data.map_spots == false then more[#more + 1] = ', map_spots = false' end
    if data.main then more[#more + 1] = (', main = %q'):format(data.main) end
    if data.run_seg then more[#more + 1] = (', run_seg = %d'):format(data.run_seg) end
    if data.map_open then more[#more + 1] = ', map_open = true' end
    more[#more + 1] = ', popped = ' .. SG.ser(data.popped or {})
    return ('mm = %s, pop_kills = %s, pop_less = %s, start_gil = %s, run_gil = %s, run_gil_at = %s'):format(
        SG.ser(data.mm or {}), SG.ser(data.pop_kills or {}), SG.ser(data.pop_less or {}),
        tostring(data.start_gil and math.floor(data.start_gil) or 'nil'), tostring(data.run_gil and math.floor(data.run_gil) or 'nil'),
        tostring(data.run_gil_at or 'nil')) .. table.concat(more)
end
local function save_now()
    SG.due, SG.due_by = nil, nil
    if not data_file then return end
    local x, y = box:pos()
    data.x, data.y = x, y
    data_file:write(('return {run = %d, total = %s, last_run = %d, best = %d, in_run = %s, run_started = %d, start_total = %s, x = %d, y = %d, size = %d, icon = %d, mog = %s, parade = %s, halo = %s, rabao = %s, agon = %s, gil = %d}'):format(
        data.run, data.total and tostring(data.total) or 'nil', data.last_run, data.best,
        tostring(data.in_run and true or false), data.run_started or 0,
        data.start_total and tostring(data.start_total) or 'nil', x or 400, y or 120,
        data.size or 11, data.icon or 10429, tostring(data.mog ~= false),
        tostring(data.parade ~= false), tostring(data.halo ~= false), tostring(data.rabao ~= false),
        tostring(data.agon ~= false), math.floor(data.gil or 0)):gsub('}$', ', ' .. SG.extra_fields() .. '}'))
end

-- Every gain used to write the file at once, in all game windows at the same moment: that was a short freeze after a kill. Now it
-- waits until it's quiet for a few seconds (30 at most), and not equally long in each window.
local function save()
    local now = os.clock()
    if not SG.wait then
        local n = 0
        for i = 1, #(char_name or '') do n = n + char_name:byte(i) end
        SG.wait = 3 + n % 12 * 0.25
    end
    SG.due_by = SG.due_by or now + 30
    SG.due = math.min(SG.due_by, now + SG.wait)
end
-- you play another character (//seg main there): this window only tallies
-- Who that is is also kept in data/_main.lua, for every character (one //seg main does it for all, loaded or not). With nobody
-- set yet, the window you're looking at (when it loads or changes zone) becomes the main one.
function SG.main_name()
    if data.main then return data.main end
    local now = os.clock()
    if not SG.shared_t or now - SG.shared_t > 10 then
        SG.shared_t = now
        local f = io.open(windower.addon_path .. 'data/_main.lua', 'r')
        local s = f and f:read('*a') or ''
        if f then f:close() end
        SG.shared = s:match('"(.-)"') or (s:find('nil', 1, true) and '' or nil)      -- ('': //seg main off was asked for)
    end
    return SG.shared ~= '' and SG.shared or nil
end
function SG.tally() local m = SG.main_name(); return m ~= nil and char_name ~= nil and m:lower() ~= char_name:lower() end

local function load_char()
    local p = windower.ffxi.get_player()
    if not p then return false end
    if char_name == p.name then return true end
    char_name = p.name; SG.wait = nil
    local path = 'data/' .. p.name:lower() .. '.lua'
    data_file = files.new(path)
    data = {run = 0, total = nil, last_run = 0, best = 0, in_run = false, run_started = 0, start_total = nil, x = 400, y = 120, size = 11, icon = 10429, mog = true, parade = true, halo = true, rabao = true}
    if data_file:exists() then
        local f = loadfile(windower.addon_path .. path)
        local ok, t = pcall(f or function() return {} end)
        if ok and type(t) == 'table' then for k, v in pairs(t) do data[k] = v end end
    end
    box:pos(data.x, data.y)
    pic_ok = false
    return true
end

---------------------------------------------------------------- zone detection
-- Sheol A/B/C are "Walk of Echoes [P1]/[P2]" zones, but so are other fights (Gaol, the Lilith battle...).
-- Being in the zone isn't enough: in_sheol() also needs find_sheol() (below) to see a Sheol A, B or C copy.
local function zone_name()
    local info = windower.ffxi.get_info()
    local z = info and res.zones[info.zone]
    return z and z.english or ''
end

local function in_echoes()
    return zone_name():find('Walk of Echoes [P', 1, true) ~= nil
end

local active, forced = false, false

-- Which Sheol (A, B or C): the IDs of monsters and NPCs in Odyssey carry the instance number
-- (the same check InfoBarPlus / SheolHelper use). Found from anything nearby (the floor's
-- moogle and Conflux count too, so it's known right after zoning in); re-checked every few
-- seconds until something is in range. Any other fight in these zones has other numbers.
local SHEOL_INSTANCES = {[1019] = 'A', [1020] = 'A', [1021] = 'B', [1022] = 'B', [1023] = 'C', [1024] = 'C'}
local sheol_letter, sheol_checked = nil, 0
-- (4.9) Sheol Gaol's bosses: one of them in sight means this is Gaol, whatever the numbers say
SG.GAOL = {}
for _, n in ipairs({'Dealan-dhe', 'Sgili', 'U Bnai', 'Gogmagog', 'Aristaeus', 'Raskovniche', 'Marmorkrebs', 'Gigelorum', 'Procne', 'Henwen',
    'Xevioso', 'Ngai', 'Kalunga', 'Ongo', 'Mboze', 'Arebati', 'Bumba', 'Porter Moogle'}) do SG.GAOL[n] = true end      -- (the Porter Moogle is in its lobby)
-- ... unless the game just said "Entering Sheol C." (SG.entered_here: 'A', 'B', 'C' or 'gaol'; nil after a reload in there)
function SG.is_gaol(m) return m.name ~= nil and SG.GAOL[m.name] == true and not (SG.entered_here and SG.entered_here ~= 'gaol') end
local function find_sheol()
    if sheol_letter or os.clock() - sheol_checked < 3 then return sheol_letter end
    sheol_checked = os.clock()
    if SG.gaol or SG.entered_here == 'gaol' or not in_echoes() then return nil end
    for _, m in pairs(SG.mobs(os.clock())) do            -- (all of them first: any sign of Gaol settles it)
        if SG.is_gaol(m) then SG.gaol = true; return nil end
    end
    for _, m in pairs(SG.mobs(os.clock())) do
        if m.id and m.is_npc then
            local letter = SHEOL_INSTANCES[math.floor(m.id / 4096) % 4096]
            if letter then sheol_letter = letter; break end
        end
    end
    return sheol_letter
end

-- the panel is up: in Sheol unless //seg hide, elsewhere only after //seg show (and never in Gaol or another Walk of Echoes fight)
function SG.showing() return (active and not data.hidden) or forced end
function SG.force()
    if in_echoes() and not find_sheol() then return false end
    forced = true
    return true
end
local function in_sheol()
    return in_echoes() and find_sheol() ~= nil
end

---------------------------------------------------------------- display
-- Moogle picture: images/moogle.png if you added one, otherwise an item icon
-- read from your game files into images/<id>.bmp (shared by all characters:
-- each writes its own temporary file and renames it into place).
local function picture_path()
    local own = windower.addon_path .. 'images/moogle.png'
    if windower.file_exists(own) then return own end
    local dir = windower.addon_path .. 'images'
    if not windower.dir_exists(dir) then windower.create_dir(dir) end
    local path = dir .. '/' .. data.icon .. '.bmp'
    if windower.file_exists(path) then return path end
    local tmp = dir .. '/tmp_' .. (char_name or 'x'):lower() .. '_' .. data.icon .. '.bmp'
    os.remove(tmp)
    local fn = icon_extractor.item_by_id_sync or icon_extractor.item_by_id
    if not pcall(fn, data.icon, tmp) or not windower.file_exists(tmp) then os.remove(tmp); return nil end
    if not os.rename(tmp, path) then os.remove(tmp) end
    return windower.file_exists(path) and path or nil
end

SG.commas = commas
local gain_shown, gain_until = 0, 0       -- "+N" flash after a gain

local function pad_left(str, n) return (' '):rep(math.max(0, n - #str)) .. str end
-- Segments you own right now: the count read on entry plus what this run has
-- added. Falls back to the last count read from the game.
local function owned_now()
    if data.in_run and data.start_total then return data.start_total + data.run end
    return data.total
end

-- Body text is one column of BODY_CH characters; each line is centred in it.
-- It widens when the Last / Best line needs more room, so big numbers stay inside the box.
local BODY_MIN = 22
local BODY_CH = BODY_MIN
local function centre(text, plain_len)
    return (' '):rep(math.max(0, math.floor((BODY_CH - plain_len) / 2))) .. text
end
local function cline(str, r, g, b)
    return centre(('\\cs(%d,%d,%d)%s\\cr'):format(r, g, b, str), #str)
end

local function row(label, value, lr, lg, lb, vr, vg, vb)
    return ('\\cs(%d,%d,%d)%-10s\\cr\\cs(%d,%d,%d)%s\\cr'):format(lr, lg, lb, label, vr, vg, vb, pad_left(value, 12))
end

local function rate_text()
    if not (data.in_run and data.run_started and data.run_started > 0) then return '-' end
    local hours = (os.time() - data.run_started) / 3600
    if hours < 1 / 60 or data.run <= 0 then return '-' end
    return commas(data.run / hours) .. '/h'
end

local panel_geo = nil
local function layout()
    local s = data.size or 11
    local cw, rh = s * 0.86, math.floor(s * 1.75)
    local pad = math.floor(s * 0.8)
    local big = mog_on()
    local icon_sz = math.floor(s * 3.8)
    local ts = s + 4
    local header_h = icon_sz + pad
    local body_w = BODY_CH * cw
    local title_w = 12 * ts * 0.86
    local rows = big and 6 or 8
    local strip = parade_on() and math.floor(s * 5.4) or 0     -- parade height (it runs under the panel)
    local W = math.floor(math.max(pad * 3 + (big and 0 or icon_sz) + title_w, pad * 2 + body_w))
    local H = header_h + 2 + pad + rows * rh + pad
    local x, y = origin.x, origin.y
    if big then
        -- hologram band floats above the panel; the camera moogle on the top-right corner projects it
        local holo_h = math.floor(s * 5.6)
        local holo_top = y - holo_h - 4
        local lens_y = holo_top + math.floor(holo_h / 2)
        local ch = math.floor(holo_h * 1.5)
        local cwid = math.floor(ch * CAM_W / CAM_H)
        local cam_x = x + W - math.floor(cwid * 0.55)
        local cam_y = lens_y - math.floor(ch * 0.45)
        local lens_x = cam_x + math.floor(cwid * 0.03)
        camera:pos(cam_x, cam_y); camera:size(cwid, ch)
        cam_geo = {x = cam_x, y = cam_y, w = cwid, h = ch, lens_y = lens_y}
        local bkh = math.floor(ch * 1.1)
        local bkw = math.floor(bkh * BACK_W / BACK_H)
        camera_back:size(bkw, bkh)
        cam_geo.bx, cam_geo.by = cam_x - math.floor(bkw * 0.05), lens_y - math.floor(bkh * 0.40)
        camera_back:pos(cam_geo.bx, cam_geo.by)
        beam:pos(x + pad, holo_top); beam:size(math.max(10, lens_x - (x + pad)), holo_h)
        local hx = x + pad + 6
        holo_label:size(math.max(5, math.floor(s * 0.85))); holo_num:size(math.floor(s * 2.0)); holo_sub:size(math.max(5, math.floor(s * 0.85)))
        holo_label:pos(hx, holo_top - 2)
        holo_num:pos(hx - 2, holo_top + math.floor(s * 0.9))
        holo_sub:pos(hx, holo_top + math.floor(s * 4.2))
        -- the boss stands beside the panel's left edge
        local bh = math.floor(H * 1.3)
        local bw = math.floor(bh * BOSS_W / BOSS_H)
        boss:pos(x - bw + pad, y + H - bh + 6); boss:size(bw, bh)
    end
    bg:pos(x, y); bg:size(W, H)
    head:pos(x, y); head:size(W, header_h)
    glow:pos(x, y + math.floor(header_h * 0.55)); glow:size(W, header_h - math.floor(header_h * 0.55))
    accent:pos(x, y + header_h); accent:size(W, 2)
    pic:pos(x + pad, y + math.floor((header_h - icon_sz) / 2)); pic:size(icon_sz, icon_sz)
    title:size(ts); subtitle:size(math.max(5, s - 2)); body:size(s)
    -- title and subtitle centred in the header (right of the icon when it shows)
    local area_l = big and x or (x + pad + icon_sz)
    local area_c = (area_l + x + W) / 2
    local function text_w(t, chars, size)
        local w = t:extents()
        if w and w > 0 then return w end
        return chars * size * 0.75             -- not drawn yet: estimate
    end
    local tw = text_w(title, 12, ts)
    local sw_ = text_w(subtitle, #sub_plain, math.max(5, s - 2))
    title_at.x = math.floor(area_c - tw / 2)
    title_at.y = y + math.floor(header_h / 2 - ts * 1.45)
    title:pos(title_at.x, title_at.y)
    subtitle:pos(math.floor(area_c - sw_ / 2), y + math.floor(header_h / 2 + 1))
    body:pos(x + math.floor((W - body_w) / 2), y + header_h + 2 + math.floor(pad / 2))
    -- the Agon corner: left of the centred numbers, from the line under "Last" down
    if agon_on() then
        local by = y + header_h + 2 + math.floor(pad / 2)
        local left = x + pad
        local right = x + math.floor(W / 2) - math.floor(5.5 * cw)
        local ts_ = math.max(5, s - 2)
        local ps = math.max(16, math.min(right - left, math.floor(rh * 2.8)))
        agon_geo = {x = left, y = by + 2 * rh, cx = math.floor((left + right) / 2), rh = math.floor(rh * 0.95),
                    ts = ts_, ps = ps, py = math.min(by + 4 * rh, y + H - pad - ps)}
    else
        agon_geo = nil
    end
    -- (4.9) Izzat: the same on the right, under "Best"
    if data.izzat_on ~= false then
        local left = x + math.ceil(W / 2) + math.floor(5.5 * cw)
        SG.iz_geo = {cx = math.floor((left + x + W - pad) / 2), y = y + header_h + 2 + math.floor(pad / 2) + 2 * rh, rh = math.floor(rh * 0.95), ts = math.max(5, s - 2)}
    else SG.iz_geo = nil end
    panel_geo = {x = x, y = y, w = W, h = H, strip = strip, s = s}
    if halo_on() then
        local hs = math.floor(s * 5.2)
        local hx, hy = x + W - math.floor(hs * 0.72), y + H - math.floor(hs * 0.72)
        -- the glowing halo about half the boss moogle's size (the picture has a lot of soft edge round it)
        if HALO.any() then HALO.place(hx + math.floor(hs / 2), hy + math.floor(hs / 2), math.floor(H * 1.3 * HALO.SIZE))
        else halo:size(hs, hs); halo:pos(hx, hy) end
    else
        HALO.hide()
    end
end

-- One frame of the gain animation (called every frame while it runs).
function animate_step(now)
    local t = now - anim_start
    if SG.has_back == nil then SG.has_back = windower.file_exists(IMG .. 'mog_camera_back.png') end
    local has_back = SG.has_back
    if t >= 1.75 then
        anim_start = nil
        camera_back:hide(); camera:show(); camera:pos(cam_geo.x, cam_geo.y); beam:alpha(255)
        return true                                   -- finished: caller re-renders once
    end
    local hop = (t > 0.09 and t < 0.45) and math.floor(7 * math.sin(math.pi * (t - 0.09) / 0.36) + 0.5) or 0
    if t < 0.85 and has_back then
        camera:hide(); camera_back:show(); camera_back:pos(cam_geo.bx, cam_geo.by - hop)
    else
        camera_back:hide(); camera:show(); camera:pos(cam_geo.x, cam_geo.y - hop)
    end
    -- the beam picture is drawn at ~70% and flares to full while he films
    beam:alpha((t > 0.09 and t < 0.85) and 255 or 180)
    local shown = math.min(data.run, anim_from + (data.run - anim_from) * math.max(0, math.min(1, (t - 0.09) / 0.36)))
    holo_num:text(('\\cs(255,250,200)+%s\\cr'):format(commas(shown)))
end

local function render()
    if not SG.showing() then box:hide(); return end
    local now = os.clock()
    local flash = now < gain_until
    title:text('\\cs(255,214,96)MOG\\cr \\cs(255,240,190)SEGMENTS\\cr')
    local letter = active and find_sheol()
    sub_plain = active and ('Odyssey - Sheol' .. (letter and (' ' .. letter) or '')) or 'Odyssey'
    local mm = data.mm and ((letter and data.mm[letter]) or data.mm.last)
    if mm then sub_plain = sub_plain .. ('  -  Mastery %d'):format(mm) end
    subtitle:text(('\\cs(190,160,235)%s\\cr'):format(sub_plain))
    local run_val = '+' .. commas(data.run)
    local big = mog_on()
    local last_s, best_s = '+' .. commas(data.last_run), '+' .. commas(data.best)
    local lb = ('\\cs(165,165,185)Last \\cr\\cs(255,214,96)%s\\cr\\cs(165,165,185)  Best \\cr\\cs(255,214,96)%s\\cr'):format(last_s, best_s)
    local lb_len = #('Last ' .. last_s .. '  Best ' .. best_s)
    BODY_CH = math.max((agon_on() or data.izzat_on ~= false) and 28 or BODY_MIN, lb_len + 2)   -- the Agon corner needs room on the left
    local lines = {centre(lb, lb_len), ''}
    if not big then                          -- without the moogles, this run is listed here
        local rv = run_val .. (flash and ('  +' .. commas(gain_shown)) or '')
        lines[#lines + 1] = cline('This run', 165, 165, 185)
        lines[#lines + 1] = flash and cline(rv, 255, 255, 140) or cline(rv, 110, 255, 150)
    end
    lines[#lines + 1] = cline('Segments', 165, 165, 185)
    lines[#lines + 1] = cline(commas(owned_now()), 240, 240, 250)
    lines[#lines + 1] = cline('On Entry', 165, 165, 185)
    lines[#lines + 1] = cline(commas(data.start_total), 170, 170, 190)
    if big then
        holo_label:text('\\cs(255,225,120)Sheol Haul:\\cr')
        local shown = anim_start and ('+' .. commas(math.min(data.run, anim_from +
            (data.run - anim_from) * math.max(0, math.min(1, (now - anim_start - 0.09) / 0.36))))) or run_val
        holo_num:text(flash and ('\\cs(255,250,200)%s\\cr'):format(shown) or ('\\cs(255,170,70)%s\\cr'):format(shown))
        holo_sub:text(flash and ('\\cs(255,240,140)+%s  SEGMENTS\\cr'):format(commas(gain_shown)) or '\\cs(255,110,80)SEGMENTS\\cr')
    end
    body:text(table.concat(lines, '\n'))
    if not pic_ok then
        local path = picture_path()
        if path then pic:path(path); pic_ok = true end
    end
    if big and not mog_loaded then
        boss:path(IMG .. 'mog_boss.png'); camera:path(IMG .. 'mog_camera.png')
        if windower.file_exists(IMG .. 'mog_camera_back.png') then camera_back:path(IMG .. 'mog_camera_back.png') end
        if windower.file_exists(IMG .. 'mog_beam.png') then beam:path(IMG .. 'mog_beam.png') end
        mog_loaded = true
    end
    layout()
    for _, o in ipairs(parts) do
        if o == pic then if pic_ok and not big then o:show() else o:hide() end
        elseif boss_parts[o] then if big then o:show() else o:hide() end
        elseif o == camera_back then o:hide()
        elseif o == halo then if halo_on() and not HALO.any() then o:show() else o:hide() end
        else o:show() end
    end
    if big and anim_start then animate_step(now) end
    AG.shown = nil
    agon_step(now)
    SG.iz_step(now)
end


local function pb_hide_all()
    for _, set in ipairs(pb_set) do for _, o in ipairs(set) do o:hide() end end
    for _, o in ipairs(pb_run) do o:hide() end
    for _, o in ipairs(pb_throw) do o:hide() end
    for _, o in ipairs(pb_bomb) do o:hide() end
    for _, o in ipairs(pb_boom) do o:hide() end
end
-- show frame k of a set (hiding the rest), centred at (cx, cy) with the given size
local function pb_put(set, k, cx, cy, w, a)
    for j, o in ipairs(set) do
        if j == k then
            o:size(math.floor(w), math.floor(w))
            o:pos(math.floor(cx - w / 2), math.floor(cy - w / 2))
            o:alpha(math.floor(255 * math.max(0, math.min(1, a or 1))))
            o:show()
        else
            o:hide()
        end
    end
end

-- tb = seconds into the return leg (nil = not running now)
local PB_FIRST, PB_EVERY, PB_THROW, PB_FLY, PB_BOOM = 0.0, 2.0, 0.8, 0.5, 0.7
local function parade_back_step(tb, now, g, sz, gap, base_y, speed)
    if not tb then
        if pb_any then pb_hide_all(); pb_any = false end
        return
    end
    pb_any = true
    local n = #PB
    local offs = pb_layout(sz, gap)
    local fade = sz * 0.8
    -- where runner i is (left edge, size, height off the ground) at leg time t
    local function where(i, t)
        local isz = math.floor(sz * pb_scale(i))
        local px = g.w - (t * speed - offs[i]) - isz
        local hop = math.abs(math.sin(t * ((i > n) and 11 or (7 + (i % 3))) + i)) * sz * ((i > n) and 0.08 or 0.03)
        return px, isz, hop
    end
    local function alpha_for(px, isz)
        local edge = math.min(px, g.w - (px + isz))
        return edge, math.max(0, math.min(1, (edge + sz * 0.2) / fade))
    end
    for i = 1, n do
        local px, isz, hop = where(i, tb)
        local edge, a = alpha_for(px, isz)
        local set = pb_set[i]
        if edge < -sz * 0.2 then
            for _, o in ipairs(set) do o:hide() end
        else
            local k = math.floor(now * 10 + i * 3) % #set + 1
            pb_put(set, k, g.x + px + isz / 2, base_y + sz - isz / 2 - hop, isz, a)
        end
    end

    -- the moogle (last in line): runs, and every few seconds throws a Mog Bomb at one of them
    local mpx, misz, mhop = where(n + 1, tb)
    local medge, ma = alpha_for(mpx, misz)
    local mcx, mcy = g.x + mpx + misz / 2, base_y + sz - misz / 2 - mhop
    local t0 = (offs[n + 1] - misz * 0.35) / speed + PB_FIRST   -- as soon as he is on screen
    local th = (tb >= t0) and math.floor((tb - t0) / PB_EVERY) or -1
    local lt = (th >= 0) and (tb - t0 - th * PB_EVERY) or -1     -- seconds since this throw began
    local have_bomb = #pb_bomb > 0 and #pb_boom > 0
    local throwing = have_bomb and lt >= 0 and lt < PB_THROW
    if medge < -sz * 0.2 then
        for _, o in ipairs(pb_run) do o:hide() end
        for _, o in ipairs(pb_throw) do o:hide() end
    elseif throwing then
        for _, o in ipairs(pb_run) do o:hide() end
        pb_put(pb_throw, math.min(#pb_throw, math.floor(lt / PB_THROW * #pb_throw) + 1), mcx, mcy, misz, ma)
    else
        for _, o in ipairs(pb_throw) do o:hide() end
        pb_put(pb_run, math.floor(now * 14) % #pb_run + 1, mcx, mcy, misz, ma)
    end

    if not have_bomb then return end
    local rel = PB_THROW * 0.58                      -- the bomb leaves his paws about here in the throw
    local carrying = (medge >= -sz * 0.2) and (lt < 0 or lt < rel or lt > rel + PB_FLY + 0.1)
    local flying, boom = false, false
    local tl = t0 + th * PB_EVERY + rel + PB_FLY      -- when the bomb lands
    -- aim at the nearest runner whose body is on screen when it lands; it goes off just behind
    -- their heels, so it looks like a near miss
    local tgt, tpx, tisz, thop = nil, 0, 0, 0
    if th >= 0 then
        for i = n, 1, -1 do
            local x, w, h = where(i, tl)
            local back = x + w * (1 + pb_body(i)) / 2
            if back > sz * 0.3 and back < g.w - sz * 0.2 then tgt, tpx, tisz, thop = i, x, w, h; break end
        end
    end
    local on_target = tgt ~= nil
    local function behind(x, w) return x + w * (1 + pb_body(tgt)) / 2 - sz * 0.05 end   -- right at their heels
    if on_target and lt >= rel and lt < rel + PB_FLY then
        flying = true
        local u = (lt - rel) / PB_FLY
        local hx, hy = mcx - misz * 0.25, mcy - misz * 0.15
        local cx2, cy2 = g.x + behind(tpx, tisz), base_y + sz - sz * 0.25
        local bx = hx + (cx2 - hx) * u
        local by = hy + (cy2 - hy) * u - math.sin(u * math.pi) * sz * 0.45
        pb_put(pb_bomb, math.floor(now * 16) % #pb_bomb + 1, bx, by, sz * 0.42, 1)
    elseif on_target and lt >= rel + PB_FLY and lt < rel + PB_FLY + PB_BOOM then
        boom = true
        local px2, isz2 = where(tgt, tb)              -- the blast stays at their heels as they run
        local u = (lt - rel - PB_FLY) / PB_BOOM
        pb_put(pb_boom, math.min(#pb_boom, math.floor(u * #pb_boom) + 1),
               g.x + behind(px2, isz2), base_y + sz - sz * 0.38, sz * 0.85, 1)
    end
    if not boom then for _, o in ipairs(pb_boom) do o:hide() end end
    if carrying then                                  -- the bomb in his paws, fuse spinning
        pb_put(pb_bomb, math.floor(now * 16) % #pb_bomb + 1, mcx - misz * 0.22, mcy - misz * 0.12, sz * 0.36, ma)
    elseif not flying then
        for _, o in ipairs(pb_bomb) do o:hide() end
    end
end

-- The parade: the moogle runs left-to-right along the bottom of the panel with
-- the monsters in a line behind him, looping round. Sprites fade in and out at
-- the panel's edges. Called every frame while the panel is up.
local function parade_step(now)
    if not (panel_geo and panel_geo.strip > 0 and parade_on()) then
        pb_t0 = nil
        if not SG.parade_down then SG.parade_down = true; for _, o in ipairs(parade_parts) do o:hide() end end
        return
    end
    SG.parade_down = nil
    local g = panel_geo
    local sz = math.floor(g.strip * 0.80)
    local gap = math.floor(sz * 0.85)
    local n = #PARADE
    local offs, acc = {}, 0                        -- each monster's distance behind the moogle
    for i = 1, n do
        offs[i] = acc
        acc = acc + gap * ((PARADE_SCALE[i] + (PARADE_SCALE[i + 1] or 1)) / 2)
    end
    local span = g.w + acc + sz * 1.5              -- one lap: the whole line passes through
    local speed = g.s * 4.5                        -- pixels per second
    local head_x = (now * speed) % span            -- the moogle's left edge, from the panel's left
    local tb = nil                                 -- seconds into the return leg, when it is running
    if parade_back_on() then
        -- there: the line chases the moogle to the right, a pause, then back: the moogle chases a new line
        local _, pacc = pb_layout(sz, gap)
        local L = (g.w + math.max(acc, pacc) + sz * 1.6) / speed
        local P = 2.5
        if not pb_t0 then pb_t0 = now end
        local tc = (now - pb_t0) % (2 * (L + P))
        head_x = math.min(tc, L) * speed           -- (past the far side everything is hidden)
        tb = tc - (L + P)
        if tb < 0 or tb > L then tb = nil end
    end
    local base_y = g.y + g.h + 2          -- just under the panel's bottom edge
    local fade = sz * 0.8
    for i = 1, n do
        local set = parade_imgs[i]
        if parade_have[i] and set then
            -- moogle first, then the monsters behind (to the left of) him
            local isz = math.floor(sz * PARADE_SCALE[i])
            local px = head_x - offs[i] - (i == 1 and 0 or gap * 0.25)
            local hop_speed = (i == 1) and 11 or (7 + (i % 3))
            local hop = math.abs(math.sin(now * hop_speed + i)) * sz * ((i == 1) and 0.10 or 0.03)
            local k = (#set > 1) and (math.floor(now * ((i == 1) and 14 or 10) + i * 3) % #set + 1) or 1
            if parade_cur[i] and parade_cur[i] ~= k and set[parade_cur[i]] then set[parade_cur[i]]:hide() end
            parade_cur[i] = k
            local im = set[k]
            local edge = math.min(px - 0, g.w - (px + isz))
            if edge < -sz * 0.2 then
                im:hide()
            else
                im:size(isz, isz)
                im:pos(math.floor(g.x + px), math.floor(base_y + sz - isz - hop))
                im:alpha(math.floor(255 * math.max(0, math.min(1, (edge + sz * 0.2) / fade))))
                im:show()
            end
            if i == 1 then
                local visible = edge > 0
                if visible then
                    local bx = g.x + px + isz * 0.55
                    local by = base_y + sz - isz - hop - g.s * 1.2
                    bang:size(math.floor(g.s * 1.2))
                    bang:text((math.floor(now * 4) % 2 == 0) and '\\cs(255,230,80)!\\cr' or '\\cs(255,120,60)!!\\cr')
                    bang:pos(math.floor(bx), math.floor(by)); bang:show()
                    sweat:size(math.max(7, math.floor(g.s * 0.9)))
                    local d = (now * 3) % 1
                    sweat:text('\\cs(140,200,255)\'\\cr')
                    sweat:pos(math.floor(g.x + px + isz * 0.15 - d * g.s), math.floor(by + g.s * 0.6 + d * g.s * 0.8))
                    sweat:alpha(math.floor(255 * (1 - d)))
                    sweat:show()
                else
                    bang:hide(); sweat:hide()
                end
            end
        elseif set then
            for _, o in ipairs(set) do o:hide() end
        end
    end
    if pb_ok then parade_back_step(tb, now, g, sz, gap, base_y, speed) end
end

---------------------------------------------------------------- the Rabao bomb
-- When Odyssey puts you back in Rabao, a Kupo d'Etat moogle walks right up to
-- the camera, steps back and throws a Mog Bomb at you. It goes off full-screen
-- with a POW showing the run's segments and your new total. Everything is
-- rendered from the game's own files (the henchman moogle 7/0/12 with the Mog Bomb throw
-- animation and effect from 7/0/2). Plays once per return, on this
-- character's own screen only.
local RB = IMG .. 'rabao/'
local rb = nil                   -- loaded pictures
local rb_start = nil             -- os.clock() when the scene started
local rb_shown = {}              -- pictures currently on screen
-- texts are made after the pictures (in rabao_load) so they draw on top of them
local rb_kupo, rb_pow_word, rb_pow_gain, rb_pow_total = nil, nil, nil, nil
local rb_pow = nil                -- images/rabao/pow.png, the comic "POW" burst behind the numbers
local rb_gain, rb_total = nil, nil   -- the run's result, filled in when your total is read after leaving
local rb_gil, rb_gil_all = nil, nil  -- your gil, and all your characters' together (nil = only you)
-- every character that uses Segments saves its gil in data/<name>.lua; add them up
-- (only reads the files, never writes another character's)
-- gil made this run: what you have now minus what you had going in. Your other characters'
-- runs that ended in the last 15 minutes are added up in brackets (read-only, from their files).
local function gil_totals(keep)                  -- keep: the finished run's, not counted again (you may have spent some since)
    local mine
    if keep and data.run_gil and data.run_gil_at then mine = data.run_gil
    else
        local now_gil = SG.gil() or data.gil or 0
        data.gil = now_gil
        if not data.start_gil then return nil, nil end
        mine = math.max(0, now_gil - data.start_gil)
        data.run_gil, data.run_gil_at = mine, os.time()
    end
    local sum, n = mine, 1
    local ok, list = pcall(windower.get_dir, windower.addon_path .. 'data')
    if ok and type(list) == 'table' then
        for _, f in ipairs(list) do
            local who = f:match('^(.+)%.lua$')
            if who and char_name and who ~= char_name:lower() then
                local fn = loadfile(windower.addon_path .. 'data/' .. f)
                local good, t = pcall(fn or function() return nil end)
                if good and type(t) == 'table' and tonumber(t.run_gil) and tonumber(t.run_gil_at)
                   and math.abs(data.run_gil_at - t.run_gil_at) < 15 * 60 then
                    sum = sum + t.run_gil; n = n + 1
                end
            end
        end
    end
    return mine, (n > 1) and sum or nil
end
local RB_READY = 7.5             -- the numbers are all there by now; then they stay data.bomb_stay seconds (-1: until closed)
local RB_LABEL = 'MOG SEGMENTS'
-- POW lettering: one picture per character (images/rabao/g_<char code>.png, white
-- with a black outline, tinted in game). Pictures scale smoothly, where
-- resizing game text every frame makes it stutter.
-- {advance, picture width} as fractions of the picture height
local GLYPH = {["i"] = {0.1967, 0.38}, ["("] = {0.318, 0.5333}, [")"] = {0.318, 0.4733}, ["!"] = {0.2614, 0.4467}, ["+"] = {0.4186, 0.6}, [","] = {0.1914, 0.3733}, ["0"] = {0.4347, 0.62}, ["1"] = {0.2506, 0.4333}, ["2"] = {0.3806, 0.5667}, ["3"] = {0.4033, 0.5867}, ["4"] = {0.4514, 0.6333}, ["5"] = {0.4333, 0.62}, ["6"] = {0.4247, 0.6067}, ["7"] = {0.3567, 0.54}, ["8"] = {0.432, 0.6133}, ["9"] = {0.41, 0.5933}, ["E"] = {0.3606, 0.5467}, ["G"] = {0.508, 0.6933}, ["M"] = {0.612, 0.7933}, ["N"] = {0.5014, 0.6867}, ["O"] = {0.524, 0.7067}, ["P"] = {0.416, 0.6}, ["S"] = {0.41, 0.5933}, ["T"] = {0.394, 0.58}, ["W"] = {0.7014, 0.8867}, ["a"] = {0.4527, 0.6333}, ["l"] = {0.1967, 0.38}, ["o"] = {0.4247, 0.6067}, ["t"] = {0.2706, 0.4533}, [' '] = {0.2, 0}}
local GLYPH_PAD = 0.0933         -- blank space left of each letter in its picture
-- measured from the rendered frames (see the frames' render settings)
local MOG_CY = 0.563             -- moogle's middle, as a fraction of the frame height
local FACE_CY = 0.50             -- his face
local THROW_RELEASE = 13         -- first throw frame (1-based) without the bomb in his paws
local HAND_X, HAND_Y = 0.345, 0.511   -- where the bomb is in the frame just before release
local BOMB_BODY = 0.16           -- bomb's width as a fraction of the moogle frame
local BOMB_PIC_BODY = 0.32       -- bomb's width as a fraction of a bomb_XX picture

local function frame_list(prefix)
    local list = {}
    for k = 0, 63 do
        local f = ('%s_%02d.png'):format(prefix, k)
        if not windower.file_exists(f) then break end
        list[#list + 1] = f
    end
    return list
end
local function load_set(list)
    local set = {}
    for k, f in ipairs(list) do local im = picture(); im:path(f); im:hide(); set[k] = im end
    return set
end
local function rabao_load()
    if rb then return rb.ok end
    local walk, throw, idle = frame_list(RB .. 'mog_walk'), frame_list(RB .. 'mog_throw'), frame_list(RB .. 'mog_idle')
    local bomb, boom = frame_list(RB .. 'bomb'), frame_list(RB .. 'boom')
    rb = {ok = #walk > 0 and #throw >= THROW_RELEASE and #idle > 0 and #bomb > 0 and #boom > 0}
    if rb.ok then
        rb.walk, rb.throw, rb.idle = load_set(walk), load_set(throw), load_set(idle)
        rb.bomb, rb.boom = load_set(bomb), load_set(boom)
        if windower.file_exists(RB .. 'pow.png') then rb_pow = picture(); rb_pow:path(RB .. 'pow.png'); rb_pow:hide() end
        rb_kupo, rb_pow_word, rb_pow_gain, rb_pow_total = T(54, false, true), T(30, false, true), T(48, false, true), T(22, false, true)
        local function pool(n) local p = {} for i = 1, n do p[i] = {im = picture()} ; p[i].im:hide() end return p end
        rb.g_pow, rb.g_label, rb.g_digits, rb.g_total = pool(4), pool(#RB_LABEL), pool(16), pool(24)
        rb.g_gil = pool(40)
    end
    return rb.ok
end
local function rb_hide_all()
    for im in pairs(rb_shown) do im:hide() end
    rb_shown = {}
    if rb_kupo then
        rb_kupo:hide(); rb_pow_word:hide(); rb_pow_gain:hide(); rb_pow_total:hide()

    end
end
local function rb_put(im, x, y, w, h, a)
    im:pos(math.floor(x), math.floor(y)); im:size(math.floor(w), math.floor(h or w))
    im:alpha(math.floor(255 * math.max(0, math.min(1, a or 1))))
    im:show(); rb_shown[im] = true
end

local function rabao_play()
    if data.rabao == false or not rabao_load() then return false end
    rb_hide_all()
    rb_start = os.clock()
    if not rb_gain then rb_gain, rb_total = data.in_run and data.run or data.last_run, owned_now() end
    rb_gil, rb_gil_all = gil_totals(not data.in_run)
    local stay = data.bomb_stay or 8
    SG.rb_only, SG.rb_hold, SG.rb_end = false, stay < 0, stay >= 0 and rb_start + RB_READY + stay or nil
    save_now()                               -- your own gil, for your other characters' POW
    return true
end
-- (4.9) //seg summary: just the numbers, until they're closed
function SG.rb_boom() return 3.7 + (THROW_RELEASE - 1) / #rb.throw * 1.4 + 0.55 end       -- when the bomb goes off
function SG.rb_up() return rb_start ~= nil and os.clock() - rb_start >= SG.rb_boom() + 0.12 end
function SG.rb_close() if rb_start then SG.rb_end = math.min(SG.rb_end or math.huge, os.clock() + 0.3) end end
function SG.rb_at(x, y)
    if not (SG.rb_up() and SG.rb_box) then return false end
    local b = SG.rb_box
    return (x - b.x) ^ 2 + (y - b.y) ^ 2 <= b.r ^ 2
end
function SG.summary()
    if rb_start and SG.rb_only then SG.rb_close(); return end
    local live = data.in_run
    local seg, iz = live and data.run or data.run_seg or data.last_run, live and data.izzat_run or data.last_izzat
    local mine, all = gil_totals(not live)
    msg(('%s: +%s segments%s%s | total %s'):format(live and 'This run' or 'Last run', commas(seg), iz and iz > 0 and (' | %s izzat earned'):format(commas(iz)) or '',
        mine and (' | +%s gil%s'):format(commas(mine), all and (' (all: +%s)'):format(commas(all)) or '') or '', commas(owned_now())))
    if not rabao_load() then return end
    rb_hide_all()
    rb_gain, rb_total, rb_gil, rb_gil_all = seg, owned_now(), mine, all
    rb_start = os.clock() - SG.rb_boom() - 0.12
    SG.rb_only, SG.rb_hold, SG.rb_end = true, true, nil
end

local function ease(t) t = math.max(0, math.min(1, t)); return t * t * (3 - 2 * t) end
local function lerp(a, b, u) return a + (b - a) * u end

-- One frame of the scene. Returns false once it's over.
local function rabao_step(now)
    local t = now - rb_start
    rb_hide_all()
    if SG.rb_end and now >= SG.rb_end then rb_start = nil; rb_gain, rb_total = nil, nil; return false end
    local ws = windower.get_windower_settings()
    local sw, sh = ws.ui_x_res or ws.x_res or 1920, ws.ui_y_res or ws.y_res or 1080
    local cx = sw / 2

    -- timeline (seconds)
    local A, B, C, D, E = 2.4, 2.9, 3.7, 5.1, 6.3      -- approach | close-up | step back | throw | idle (fades)
    local FAR, NEAR, BACK = 0.16, 2.5, 0.62            -- frame size, as a fraction of the screen height

    -- the moogle: frame set, frame index, frame size (fraction of screen height), alpha
    local set, k, size, a, cy
    if t < A then                                       -- walks straight at you, getting bigger
        local u = t / A
        size = FAR * (NEAR / FAR) ^ (u ^ 1.25)
        set, k, a = rb.walk, math.floor(t * 12) % #rb.walk + 1, math.min(1, t / 0.3)
        cy = lerp(0.42, 0.52, ease(u))
    elseif t < B then                                   -- right in your face
        size, cy, a = NEAR, 0.52, 1
        set, k = rb.idle, math.floor((t - A) * 12) % #rb.idle + 1
    elseif t < C then                                   -- steps back (walk played backwards)
        local u = ease((t - B) / (C - B))
        size, cy, a = lerp(NEAR, BACK, u), lerp(0.52, 0.50, u), 1
        set, k = rb.walk, #rb.walk - (math.floor((t - B) * 12) % #rb.walk)
    elseif t < D then                                   -- the Mog Bomb throw
        size, cy, a = BACK, 0.50, 1
        set, k = rb.throw, math.min(#rb.throw, math.floor((t - C) / (D - C) * #rb.throw) + 1)
    else                                                -- idles, then fades away behind the blast
        size, cy = BACK, 0.50
        a = 1 - math.max(0, math.min(1, (t - E) / 0.7))
        set, k = rb.idle, math.floor((t - D) * 12) % #rb.idle + 1
    end
    local fpx = size * sh
    -- the closer he gets, the more the camera centres on his face
    local anchor = lerp(MOG_CY, FACE_CY, math.max(0, math.min(1, (size - BACK) / (NEAR - BACK))))
    local fx, fy = cx - fpx / 2, cy * sh - anchor * fpx
    if a > 0 and not SG.rb_only then rb_put(set[k], fx, fy, fpx, fpx, a) end

    -- "Kupo!" while he's up close
    if t > A - 0.3 and t < C - 0.2 then
        local ks = math.floor(sh / 1080 * 54)
        rb_kupo:size(ks)
        rb_kupo:text('\\cs(255,235,120)Kupo!\\cr')
        rb_kupo:pos(math.floor(cx + sh * 0.22), math.floor(sh * 0.16))
        rb_kupo:show()
    end

    -- the bomb leaves his paws and flies at the camera, spinning
    local t_rel = C + (THROW_RELEASE - 1) / #rb.throw * (D - C)
    local FLY = 0.55
    if t >= t_rel and t < t_rel + FLY then
        local u = (t - t_rel) / FLY
        local bpx0 = BACK * sh
        local x0, y0 = cx - bpx0 / 2 + HAND_X * bpx0, 0.50 * sh - MOG_CY * bpx0 + HAND_Y * bpx0
        local body0, body1 = BOMB_BODY * bpx0, 0.42 * sh
        local body = body0 * (body1 / body0) ^ (u ^ 1.6)
        local x, y = lerp(x0, cx, ease(u)), lerp(y0, sh * 0.47, ease(u)) - math.sin(math.pi * u) * sh * 0.06
        local pic = body / BOMB_PIC_BODY
        rb_put(rb.bomb[math.floor(t * 24) % #rb.bomb + 1], x - pic / 2, y - pic / 2, pic, pic)
    end

    -- it goes off right in front of you
    local t_boom = t_rel + FLY
    if t >= t_boom and t < t_boom + 1.6 and not SG.rb_only then
        local u = (t - t_boom) / 1.6
        local ek = math.min(#rb.boom, math.floor(u * #rb.boom) + 1)
        local esz = sh * 1.25
        rb_put(rb.boom[ek], cx - esz / 2, sh * 0.47 - esz / 2, esz, esz)
    end

    -- POW! with "MOG SEGMENTS" (a golden shine runs through it), the run's
    -- segments flying together digit by digit, and your new total
    if t >= t_boom + 0.12 then
        local u = t - t_boom - 0.12
        local pop = (u < 0.25) and (0.4 + 0.75 * math.sin(math.pi / 2 * u / 0.25)) or (u < 0.4 and 1.15 - (u - 0.25)) or 1
        local left = SG.rb_end and SG.rb_end - now or 1
        local fade = left < 0.6 and math.max(0, left / 0.6) or 1
        local pw = sh * 0.78 * pop
        local pcx, pcy = cx, sh * 0.46
        SG.rb_box = {x = pcx, y = pcy, r = sh * 0.36}
        if rb_pow then rb_put(rb_pow, pcx - pw / 2, pcy - pw / 2, pw, pw, fade) end
        local gain = rb_gain or data.run
        local total = rb_total or owned_now()
        local kk = sh / 1080 * pop
        -- lay a line of letter pictures out centred on (x, y); each(i) may return
        -- extra dx, dy, scale, r, g, b, alpha for letter i
        local function word(pl, str, x, y, h, r, g, b, each)
            local width = 0
            for i = 1, #str do local gl = GLYPH[str:sub(i, i)]; width = width + (gl and gl[1] or 0.3) * h end
            local lx = x - width / 2
            for i = 1, math.min(#str, #pl) do
                local ch = str:sub(i, i)
                local gl = GLYPH[ch] or {0.3, 0}
                local slot = pl[i]
                if ch ~= ' ' and gl[2] > 0 then
                    if slot.ch ~= ch then slot.im:path(RB .. 'g_' .. ch:byte() .. '.png'); slot.ch = ch end
                    local dx, dy, sc, cr, cg, cb, al = 0, 0, 1, r, g, b, 1
                    if each then dx, dy, sc, cr, cg, cb, al = each(i, lx + gl[1] * h / 2) end
                    if al > 0.01 then
                        local hh = h * sc
                        local ccx = lx + gl[1] * h / 2 + dx
                        slot.im:color(cr, cg, cb)
                        rb_put(slot.im, ccx - gl[1] * hh / 2 - GLYPH_PAD * hh, y + dy - hh / 2, gl[2] * hh, hh, al * fade)
                    end
                end
                lx = lx + gl[1] * h
            end
        end

        -- the lines sit in the burst's pale middle, the amount right in its centre
        word(rb.g_pow, 'POW!', pcx, pcy - 0.225 * pw, 88 * kk, 215, 30, 25)

        -- MOG SEGMENTS: gold, with a bright band sweeping through it again and again
        local n = #RB_LABEL
        local band = ((u * 0.8) % 1.5) - 0.25
        word(rb.g_label, RB_LABEL, pcx, pcy - 0.14 * pw, 58 * kk, 232, 168, 40, function(i)
            local glow = math.exp(-(((i - 1) / (n - 1) - band) / 0.12) ^ 2)
            return 0, 0, 1 + 0.08 * glow, math.floor(232 + 23 * glow), math.floor(168 + 82 * glow), math.floor(40 + 170 * glow), 1
        end)

        -- the amount: each character flies in from its own direction, shrinking
        -- and fading in until they all lock together, then a gold flash
        local str = '+' .. commas(gain)
        local m = math.min(#str, #rb.g_digits)
        local START, STAG, DUR = 0.35, 0.09, 0.75
        local done_at = START + (m - 1) * STAG + DUR
        local flash = (u > done_at) and math.max(0, 1 - (u - done_at) / 0.5) or 0
        word(rb.g_digits, str, pcx, pcy - 0.04 * pw, 120 * kk, 255, 255, 255, function(i)
            local e = math.max(0, math.min(1, (u - START - (i - 1) * STAG) / DUR))
            if e <= 0 then return 0, 0, 1, 255, 255, 255, 0 end
            local ee = 1 - (1 - e) ^ 3
            local ang = i * 2.39996                        -- spread the starting points round a circle
            local dist = pw * 0.45 * (1 - ee)
            return math.cos(ang) * dist, math.sin(ang) * dist * 0.7, 1 + 1.3 * (1 - ee) + 0.12 * flash,
                255, math.floor(255 - 40 * flash), math.floor(255 - 200 * flash), ee
        end)
        for i = m + 1, #rb.g_digits do rb.g_digits[i].im:hide() end

        -- your new total fades in once the number has come together
        local ta = math.max(0, math.min(1, (u - done_at + 0.2) / 0.4))
        -- a bit bigger and higher, where the burst is wide enough: "Total" in gold, the number in white
        word(rb.g_total, 'Total ' .. commas(total), pcx, pcy + 0.07 * pw, 54 * kk, 255, 255, 255, function(i)
            if i <= 5 then return 0, 0, 1, 255, 205, 60, ta end
            return 0, 0, 1, 255, 255, 255, ta
        end)
        -- gil: "Gil" in gold, yours in white, all your characters' in light gold
        if rb_gil then
            local gs = 'Gil +' .. commas(rb_gil)
            local mine_len = #gs
            if rb_gil_all then gs = gs .. ' (+' .. commas(rb_gil_all) .. ')' end
            local m2 = math.min(#gs, #rb.g_gil)
            word(rb.g_gil, gs:sub(1, m2), pcx, pcy + 0.135 * pw, 44 * kk, 255, 255, 255, function(i)
                if i <= 3 then return 0, 0, 1, 255, 205, 60, ta end
                if i > mine_len then return 0, 0, 1, 255, 225, 140, ta end
                return 0, 0, 1, 255, 255, 255, ta
            end)
            for i = m2 + 1, #rb.g_gil do rb.g_gil[i].im:hide() end
        else
            for i = 1, #rb.g_gil do rb.g_gil[i].im:hide() end
        end
    end
    return true
end

-- dragging the title moves the whole panel
local function follow_drag()
    local tx, ty = title:pos()
    if tx ~= title_at.x or ty ~= title_at.y then
        origin.x = origin.x + (tx - title_at.x)
        origin.y = origin.y + (ty - title_at.y)
        layout()
        return true
    end
end

---------------------------------------------------------------- reading your segment total
-- Asks the game for the Currencies (2) data - the same request the Currencies
-- menu makes - and reads the segment count from the reply.
local pending, pending_at = nil, 0      -- 'start' / 'end' while waiting for the reply
local finish_run                        -- defined below

local read_total
read_total = function(purpose)
    pending, pending_at = purpose, os.clock()
    local ok, pk = pcall(packets.new, 'outgoing', 0x115, {})
    if ok and pk then pcall(packets.inject, pk) end
    coroutine.schedule(function()
        if pending == purpose and os.clock() - pending_at >= 7 then
            pending = nil
            if SG.tally() and (SG.tries or 0) < 3 and purpose ~= 'sync' then SG.tries = (SG.tries or 0) + 1; return read_total(purpose) end
            if purpose == 'end' then finish_run(nil) end   -- no reply: fall back to the live count
        end
    end, 8)
end

local function segments_from(pk)
    for k, v in pairs(pk) do
        if type(k) == 'string' and k:lower():find('segment', 1, true) and tonumber(v) then return tonumber(v) end
    end
end

windower.register_event('incoming chunk', function(id, raw)
    if id == 0x075 and active then SG.izzat_bar(raw) end
    if id ~= 0x118 then return end
    local ok, pk = pcall(packets.parse, 'incoming', raw)
    if not ok or not pk then return end
    local seg = segments_from(pk)
    if not seg then return end
    data.total = seg
    if pending == 'start' then
        pending = nil
        data.start_total = seg
        msg(('Segments on entry: %s'):format(commas(seg)))
        save()
    elseif pending == 'end' then
        pending = nil
        finish_run(seg)
    elseif pending == 'sync' then
        -- the check after a burst of gains: the game's own count corrects this run's
        -- number in case a chat line was missed (or misread)
        pending = nil
        if data.in_run and data.start_total then
            local real = seg - data.start_total
            if real >= 0 and real ~= data.run then data.run = real; save() end
        end
    end
    render()
end)

---------------------------------------------------------------- runs
local function start_run()
    if data.in_run then return false end      -- addon reloaded mid-run: keep counting
    data.run, data.in_run, data.run_started, data.start_total = 0, true, os.time(), nil
    data.izzat, data.izzat_run, data.izzat_chat = 0, 0, 0       -- (4.9) the game starts it over each run, too
    data.start_gil = SG.gil()          -- gil when you went in, for the POW's "gil this run"
    data.gil = data.start_gil or data.gil
    rb_gain, rb_total = nil, nil
    save_now()
    return true
end

-- Called after leaving Sheol, with the new total (or nil if it couldn't be read).
finish_run = function(end_total)
    if not data.in_run then return end
    data.in_run = false
    local earned
    if end_total and data.start_total then
        earned = end_total - data.start_total
        msg(('Sheol run: +%s segments  (%s -> %s)'):format(commas(earned), commas(data.start_total), commas(end_total)))
    else
        earned = data.run
        msg(('Sheol run: +%s segments (counted from messages - couldn\'t read your total)'):format(commas(earned)))
    end
    data.last_izzat = data.izzat_run or 0
    if data.last_izzat > 0 then msg(('Izzat earned this run: %s'):format(commas(data.last_izzat))) end
    rb_gain, rb_total = earned or 0, end_total or owned_now()
    if earned and earned > 0 then
        data.last_run = earned
        if earned > data.best then data.best = earned end
    end
    data.run_seg = earned or 0
    gil_totals()                             -- (notes the gil made this run)
    save_now(); render()
    if data.main and not SG.tally() then coroutine.schedule(function() SG.everyone(true) end, 20) end      -- by then the others are out, too
end
-- everyone's last run, read from each character's own file
function SG.everyone(auto)
    local list, seg, gil = {}, 0, 0
    local since = auto and (data.run_started or 0) or (data.run_gil_at or os.time()) - 15 * 60
    local function add(who, t)
        if not tonumber(t.run_seg) or not tonumber(t.run_gil_at) or t.run_gil_at < since then return end
        seg, gil = seg + t.run_seg, gil + (tonumber(t.run_gil) or 0)
        list[#list + 1] = ('%s +%s'):format(who, commas(t.run_seg))
    end
    if char_name then add(char_name, data) end
    local ok, dir = pcall(windower.get_dir, windower.addon_path .. 'data')
    for _, f in ipairs(ok and type(dir) == 'table' and dir or {}) do
        local who = f:match('^(%a+)%.lua$')
        if who and who:lower() ~= (char_name or ''):lower() then
            local good, t = pcall(loadfile(windower.addon_path .. 'data/' .. f) or function() end)
            if good and type(t) == 'table' then add(who:sub(1, 1):upper() .. who:sub(2), t) end
        end
    end
    if #list == 0 then if not auto then msg('No finished run to add up yet.') end return end
    msg(('All together (%d): +%s segments, +%s gil'):format(#list, commas(seg), commas(gil)))
    msg(table.concat(list, '  '))
end

-- every floor change goes through here: remembered, so a reload keeps it
function SG.set_floor(n)
    n = math.max(1, n)
    if n == SG.floor and n == data.floor then return end
    SG.floor, data.floor = n, n
    if SG.map then SG.map.floor_changed() end
    save()
    if SG.pop.is_open() then SG.pop.draw() end
end
local echo_tries = 0                             -- in a Walk of Echoes zone, but not sure yet that it's Sheol A/B/C
local function check_zone()
    if not load_char() then return end
    -- in a Walk of Echoes zone with nothing in range yet to tell which fight it is: change nothing (a run going on
    -- stays on, nothing starts) and look again every 3 seconds, for a minute at most
    if in_echoes() and not find_sheol() and echo_tries < 20 then
        echo_tries = echo_tries + 1
        coroutine.schedule(function() sheol_checked = 0; check_zone() end, 3)
        return
    end
    local now_in = in_sheol()
    if not SG.main_name() and SG.shared ~= '' and windower.has_focus() then      -- nobody set as the one you play: this window
        windower.send_ipc_message('segments main ' .. char_name)
        SG.set_main(char_name, true)
        msg(char_name .. ' is the one you play: your other windows only tally their segments and gil. (//seg main on another character changes it)')
        return
    end
    if SG.tally() then                           -- only the numbers going in and coming out
        active = false
        SG.tries = 0
        if now_in then if start_run() or not data.start_total then read_total('start') end
        elseif data.in_run then read_total('end') end
        if bg:visible() then box:hide() end
        return
    end
    if now_in and not active then
        active = true
        local fresh = start_run()
        if fresh then SG.set_floor(1); data.popped = {}
        else SG.set_floor(data.floor or 1) end
        SG.pop.restore(data.popped)
        msg('Sheol detected - counting segments.' .. (data.hidden and ' (The box is hidden: //seg show)' or ''))
        if fresh or not data.start_total then read_total('start') end
    elseif not now_in then
        active = false
        if data.in_run then read_total('end') end
    end
    render()
end

---------------------------------------------------------------- segment messages
-- The game's segment message includes how many you got and (usually) your
-- new total, e.g. "... obtained 120 segments ... total of 34,560". The exact
-- wording isn't documented, so this reads the numbers around the word
-- "segment" and takes the total whenever the line mentions one.
local CHAT_MODES = {}
for m = 1, 15 do CHAT_MODES[m] = true end      -- say/shout/tell/party/linkshell/emotes
for m = 211, 222 do CHAT_MODES[m] = true end   -- unity / linkshell 2 etc.

function SG.set_main(name, here)
    data.main = name
    SG.shared, SG.shared_t = name or '', os.clock()
    if here then                                 -- (only the window it was typed in writes the shared file)
        local f = io.open(windower.addon_path .. 'data/_main.lua', 'w')
        if f then f:write(name and ('return "%s"\n'):format(name) or 'return nil\n'); f:close() end
    end
    save_now()
    if SG.tally() then
        active, forced, anim_start = false, false, nil
        if rb_start then rb_start = nil; rb_hide_all() end
        SG.pop.close(); if SG.map.is_open() then SG.map.hide() end
        box:hide()
    end
    check_zone()
end
windower.register_event('ipc message', function(m)
    local who = type(m) == 'string' and m:match('^segments main (%S+)$')
    if who and load_char() then SG.set_main(who ~= '-' and who or nil) end
end)

local last_line
-- After segment messages stop for a few seconds, ask the game once for your real total
-- (the same request the Currencies menu makes). Only this character asks, and only once
-- per burst of gains, so in a busy fight it asks a few times at most, mostly between pulls.
local SYNC_AFTER = 5
local last_gain_at = 0
local function sync_later()
    last_gain_at = os.clock()
    local mine = last_gain_at
    coroutine.schedule(function()
        if last_gain_at == mine and active and data.in_run and data.start_total and not pending then
            read_total('sync')
        end
    end, SYNC_AFTER)
end

-- Moogle Mastery lines: "...your Moogle Mastery is now 12" (any Sheol, counted for the one
-- you're in) and the Pilgrim Moogle's report, one line per Sheol ("Sheol A: 12" / "XII").
function SG.read_mastery(clean)
    local low = clean:lower()
    -- (4.9.2) on the way in: "You receive the effects of Moogle Mastery level XIV."
    local lv = clean:match('Moogle Mastery level (%w+)')
    local n = lv and (tonumber(lv) or SG.roman(lv)) or not lv and low:match('moogle mastery[^%d]-(%d+)')
    if n then
        n = tonumber(n)
        if n and n >= 0 and n <= 99 then
            data.mm = data.mm or {}
            data.mm.last = n
            local L = active and find_sheol() or SG.entered_here ~= 'gaol' and SG.entered_here
            if L then data.mm[L] = n end
            return true
        end
    end
    local L2, v = clean:match('Sheol ([ABC])[%s:%-]+([%dIVXL]+)%s*$')
    if L2 and (low:find('mastery', 1, true) or SG.mastery_report_until > os.clock()) then
        local k = tonumber(v) or SG.roman(v)
        if k and k <= 99 then data.mm = data.mm or {}; data.mm[L2] = k; return true end
    end
    if low:find('moogle mastery', 1, true) then SG.mastery_report_until = os.clock() + 5 end
end

windower.register_event('incoming text', function(original, modified, mode)
    if CHAT_MODES[mode] then return end
    if original:find('Entering Sheol', 1, true) then              -- (4.9) said just before the zone change
        local where = original:match('Entering Sheol([%w%p ]*)')
        SG.entered, SG.entered_at = where:match('^ ([ABC])%f[%W]') or where:lower():find('gaol', 1, true) and 'gaol' or nil, os.clock()
    end
    if SG.tally() then return end
    if original:find('astery', 1, true) or (SG.mastery_report_until > os.clock() and original:find('Sheol', 1, true)) then
        local clean_m = original:gsub('[\30\31\127].', ''):gsub('[%z\1-\31\127-\255]', '')
        if SG.read_mastery(clean_m) then save(); render() end
    end
    if not active then return end
    local lower = original:lower()
    if lower:find('izzat', 1, true) then
        SG.izzat_line((original:gsub('[\30\31].', ''):gsub('[%z\1-\31\127-\255]', '')))
        return
    end
    if not lower:find('segment', 1, true) then return end
    local clean = original:gsub('[\30\31].', ''):gsub('[%z\1-\31\127-\255]', '')
    last_line = clean

    -- Only count lines about this character (or with no name at all)
    local p = windower.ffxi.get_player()
    local first_word = clean:match('^(%a+)')
    if p and first_word and first_word ~= p.name and first_word:lower() ~= 'you'
       and clean:find(first_word .. ' ', 1, true) == 1 and first_word:match('^%u%l+$')
       and not ({Moogle = true, Obtained = true, Received = true, Total = true, Your = true})[first_word] then
        return
    end

    local nums = {}
    for n in clean:gmatch('%d[%d,]*') do nums[#nums + 1] = tonumber((n:gsub(',', ''))) end
    if #nums == 0 then return end
    -- The first number is the amount gained. Other numbers in the line (counts,
    -- times, "total" figures) are ignored: your owned total comes from the
    -- game's currency data on entry plus this run's gains.
    local gained = nums[1]
    if gained and gained > 0 and gained < 100000 then
        anim_from = anim_start and anim_from or data.run
        anim_start = mog_on() and os.clock() or nil
        data.run = data.run + gained
        gain_shown, gain_until = gained, os.clock() + 3
        save(); render()
        sync_later()
    end
end)

---------------------------------------------------------------- loop / events
local last_tick = 0
local moved_at, was_flashing = nil, false
windower.register_event('prerender', function()
    if SG.due and os.clock() >= SG.due then save_now() end
    if rb_start then rabao_step(os.clock()) end
    if not SG.showing() then return end             -- dormant outside Sheol, or hidden
    local now = os.clock()
    if follow_drag() then moved_at = now end
    parade_step(now)
    HALO.step(now)
    agon_step(now)
    SG.iz_step(now)
    if anim_start then
        if animate_step(now) then render() end
        return
    end
    if moved_at and now - moved_at > 1 then moved_at = nil; save() end
    local flashing = now < gain_until
    if now - last_tick < 1 and flashing == was_flashing then return end
    last_tick, was_flashing = now, flashing
    render()
end)

windower.register_event('load', function()
    if windower.ffxi.get_info().logged_in then check_zone() end
end)
windower.register_event('login', function() coroutine.schedule(check_zone, 5) end)
windower.register_event('zone change', function(new_id, old_id)
    if SG.due then save_now() end
    local was_sheol = sheol_letter ~= nil         -- (the zone we just left was Sheol A, B or C)
    sheol_letter, sheol_checked, echo_tries = nil, 0, 0
    SG.gaol = nil
    SG.entered_here = SG.entered_at and os.clock() - SG.entered_at < 180 and SG.entered or nil
    SG.entered = nil
    SG.iz_raw, SG.iz_bar, SG.iz_ok = nil, nil, 0
    if forced then forced = false; render() end       -- (4.9) //seg show is for where you typed it
    agon_reset(); agon_px, agon_py = nil, nil
    SG.floor, SG.fx, SG.fy = 1, nil, nil
    SG.chest_tried = {}                               -- (4.7)
    SG.pop.zone()
    if rb_start then rb_start = nil; rb_hide_all() end
    coroutine.schedule(check_zone, 4)
    -- sent back to Rabao from Odyssey: the moogle and his bomb, once the zone has loaded
    local from = old_id and res.zones[old_id]
    local to = new_id and res.zones[new_id]
    if from and to and to.english == 'Rabao' and was_sheol and from.english:find('Walk of Echoes [P', 1, true) then
        coroutine.schedule(function()
            local info = windower.ffxi.get_info()
            if info and info.zone == new_id and not SG.tally() then rabao_play() end
        end, 7)
    end
end)
windower.register_event('logout', function() save_now(); active = false; box:hide(); if SG.info then SG.info.unload() end char_name = nil; rb_start = nil; rb_hide_all() end)
windower.register_event('unload', function() if SG.map then SG.map.save_spots() end if SG.info then SG.info.unload() end save_now() end)

-- Ctrl + mouse wheel over the panel resizes it (1 size step a notch, same as //seg size); a plain wheel
-- still zooms the camera. Each game window only sees its own mouse and keyboard.
local ctrl_down = false
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then ctrl_down = down end
end)
SG.wheel = function(type, x, y, delta, blocked)
    if blocked or type ~= 10 or not ctrl_down or not panel_geo or not bg:visible() then return end
    local g = panel_geo
    if x < g.x or y < g.y or x > g.x + g.w or y > g.y + g.h then return end
    local n = math.max(5, math.min(24, (data.size or 11) + (delta > 0 and 1 or -1)))
    if n ~= (data.size or 11) then data.size = n; save(); render() end
    return true
end

-- the pop box and the floor map live in their own files (segpop.lua, segmap.lua)
SG.pop = require('segpop')
SG.map = require('segmap')
SG.info = require('seginfo')                          -- (4.8) what the target is weak to
SG.phone = require('segphone')                        -- (5.0) the Moglophone, from the Rabao ??? (was its own addon)
SG.floor = 1
SG.ctx = {
    mobs = function(now) return SG.mobs(now) end,
    data = function() return data end, save = function() save() end, msg = msg,
    active = function() return active end,
    sheol = function() return active and find_sheol() or nil end,
    floor = function() return SG.floor end,
    set_floor = function(n) SG.set_floor(n) end,
    agon = function() return AG end,
    agon_name = function() return SG.KING_NAME[AG.type or ''] or 'Agon Halo' end,
}
function SG.ctx.windows()                                -- our own open windows
    local r = {}
    local ph = SG.phone.rect()
    if ph then r[#r + 1] = ph end
    local m, p = SG.map.rect(), SG.pop.rect()
    if m then r[#r + 1] = m end
    if p then r[#r + 1] = p end
    return r
end
SG.pop.init(SG.ctx); SG.map.init(SG.ctx); SG.info.init(SG.ctx)
-- (4.7) //seg chest: a chest, coffer or strongbox within reach (6 yalms) of the opener is opened by itself, as if clicked.
-- (4.7.1) Who opens them is shared by all your windows (data/_chest.lua, like //seg main): the character you play, or
-- one you name (//seg chest <name>), even one that only tallies. Only in Sheol A, B or C, never while a game screen or
-- cutscene is up, one chest at a time, each at most 3 times 8 s apart. Only that one window ever tries.
SG.chest_tried = {}
local CHEST_FILE = windower.addon_path .. 'data/_chest.lua'
function SG.chest_cfg(now)
    if not SG.chest_c or now - SG.chest_t > 5 then
        SG.chest_t = now
        local t = {}
        local fn = loadfile(CHEST_FILE)                       -- read as data only: no globals, so it can only build a table
        if fn then setfenv(fn, {}); local ok, r = pcall(fn); if ok and type(r) == 'table' then t = r end end
        SG.chest_c = {who = type(t.who) == 'string' and t.who:match('^%a+$') or nil, on = t.on == true}
    end
    return SG.chest_c
end
function SG.chest_save(who, on)
    if not windower.dir_exists(windower.addon_path .. 'data') then windower.create_dir(windower.addon_path .. 'data') end
    local f = io.open(CHEST_FILE, 'w')
    if not f then return end
    f:write(('return {who = %s, on = %s}\n'):format(who and ('%q'):format(who) or 'nil', tostring(on and true or false)))
    f:close()
    SG.chest_c, SG.chest_t = {who = who, on = on and true or false}, os.clock()
end
function SG.chest_who(now)                               -- the character that opens them (nil: nobody)
    local c = SG.chest_cfg(now)
    return c.who or SG.main_name() or char_name
end
function SG.chest_step(now)
    local c = SG.chest_cfg(now)
    if not c.on or not char_name then return end
    local who = SG.chest_who(now)
    if not who or who:lower() ~= char_name:lower() then return end
    local L = find_sheol()
    if not L then return end
    local p = windower.ffxi.get_player()
    if not p or p.status == 4 or p.status == 33 then return end          -- a game screen or cutscene is up
    local me = windower.ffxi.get_mob_by_target('me')
    if not me then return end
    for _, m in pairs(SG.mobs(now)) do
        local nm = m.name
        if nm and m.id and m.index and m.valid_target and m.x and (nm:find('Chest', 1, true) or nm:find('Coffer', 1, true) or nm:find('Strongbox', 1, true))
                and ((m.x - me.x) ^ 2 + (m.y - me.y) ^ 2 + ((m.z or 0) - (me.z or 0)) ^ 2) <= 36 then
            local t = SG.chest_tried[m.id]
            if not t or (t.n < 3 and now - t.t >= 8) then
                local ok, pk = pcall(packets.new, 'outgoing', 0x01A, {['Target'] = m.id, ['Target Index'] = m.index, ['Category'] = 0, ['Param'] = 0})
                if ok and pk then
                    pcall(packets.inject, pk)
                    if not t then msg('Opening the ' .. nm .. '.') end
                    SG.chest_tried[m.id] = {t = now, n = (t and t.n or 0) + 1}
                end
                return                                                    -- one at a time
            end
        end
    end
end

-- floor: back to 1 on entering, and a change whenever you're moved a long way at once
-- (a conflux or translocator), unless your position already says which floor it is.
SG.fx, SG.fy, SG.fcheck = nil, nil, 0
windower.register_event('prerender', function()
    local now = os.clock()
    SG.map.step(now)
    SG.pop.animate(now)
    SG.info.step(now)
    if now - SG.fcheck < 0.5 then return end
    SG.fcheck = now
    SG.chest_step(now)                                -- (4.7.1) //seg chest (runs in a window that only tallies, too)
    if (active or data.in_run and in_echoes() and SG.tally()) and now - (SG.gaol_at or 0) > 2 then       -- (4.9) a Gaol boss in sight: not a Sheol run after all
        SG.gaol_at = now
        for _, m in pairs(SG.mobs(now)) do
            if SG.is_gaol(m) then
                SG.gaol, sheol_letter, active, data.in_run = true, nil, false, false
                box:hide(); SG.pop.close(); save()
                break
            end
        end
    end
    if not active then SG.map.leave(); SG.map.save_spots(); return end
    local me = windower.ffxi.get_mob_by_target('me')
    if not me then return end
    if data.map_open and not SG.map.is_open() and find_sheol() then SG.map.open() end   -- left open last time
    -- where you stand says which floor this is; if it can't, a long jump counts as the next one
    local L = find_sheol()
    SG.map.watch(L, me, now)
    local f = L and SG.map.floor_at(L, me.x, me.y)
    if f then SG.set_floor(f)
    elseif L and SG.fx and ((me.x - SG.fx) ^ 2 + (me.y - SG.fy) ^ 2) > 60 * 60 then SG.set_floor(SG.floor + 1) end
    SG.fx, SG.fy = me.x, me.y
end)
windower.register_event('keyboard', function(dik, down, flags, blocked)
    if dik == 1 and down and not blocked and not SG.pop.auto_esc then        -- Esc: close the map / pop box it's aimed at
        if SG.rb_hold and SG.rb_up() then SG.rb_hold = false; SG.rb_close(); return true end
        if SG.map.escape() then return true end
        if SG.pop.escape() then return true end
    end
end)
SG.boxes = function(type, x, y, delta, blocked)
    if type == 1 or type == 2 then SG.pop.click_under(type, x, y, blocked) end
    if SG.phone.mouse(type, x, y, delta, blocked) then return true end      -- (5.0) the Moglophone window (it minds 'blocked' itself)
    if blocked then return end
    if type == 2 and SG.rb_click then SG.rb_click = nil; return true end
    if type == 1 and SG.rb_at(x, y) then SG.rb_click = true; SG.rb_close(); return true end
    if SG.map.mouse(type, x, y, delta, ctrl_down) then return true end
    if SG.pop.mouse(type, x, y, delta, ctrl_down) then return true end
    if SG.info.mouse(type, x, y, delta, ctrl_down) then return true end
    -- (4.9.1) the panel: from anywhere on it, so it can be moved even when its title is under another addon's window
    local g, d = panel_geo, SG.pd
    if d and type == 0 then
        origin.x, origin.y = x - d.x, y - d.y
        layout()
        return true
    elseif d and type == 2 then
        SG.pd = nil; save(); render()
        return true
    elseif type == 1 and g and bg:visible() and x >= g.x and y >= g.y and x <= g.x + g.w and y <= g.y + g.h then
        SG.pd = {x = x - origin.x, y = y - origin.y}
        return true
    end
end
windower.register_event('mouse', require('ontop').wrap(function(t, x, y, delta, blocked)
    if title then title:draggable(false) end            -- (4.9.1) the whole panel is grabbed below, not just its title
    local took = false
    for _, fn in ipairs({SG.wheel, SG.boxes}) do
        if fn(t, x, y, delta, blocked or took) then took = true end
    end
    if took then return true end
end, {   -- ontop.lua: clicks stay with the window in use, not whatever is under it
    windows = function() return SG.ctx.windows() end,     -- the map gets its clicks first, then the pop box
    panel = function(x, y)
        if SG.info.at(x, y) or SG.rb_at(x, y) then return true end
        local g = panel_geo
        return g and bg:visible() and x >= g.x and y >= g.y and x <= g.x + g.w and y <= g.y + g.h
    end,
    busy = function() return SG.pd ~= nil or SG.map.busy() or SG.pop.busy() or SG.info.busy() or SG.phone.busy() end,
    raise = function() SG.phone.raise() end,
}))

windower.register_event('addon command', function(cmd, ...)
    if require('updatecheck').command(cmd, ...) then return end
    local arg = select('#', ...) > 0 and table.concat({...}, ' ') or nil
    cmd = (cmd or ''):lower()
    if not load_char() then return msg('Not logged in.') end
    if cmd == 'reset' then
        data.run, data.run_started = 0, os.time(); save(); render(); msg('Run count reset.')
    elseif cmd == 'main' then
        local to = not (arg and arg:lower() == 'off') and char_name or nil
        windower.send_ipc_message('segments main ' .. (to or '-'))
        SG.set_main(to, true)
        msg(to and (to .. ' is the one you play: your other windows only tally their segments and gil. (//seg main off: all show everything.)')
            or 'Every window shows everything again.')
    elseif cmd == 'phone' or cmd == 'mphone' or cmd == 'moglophone' then
        SG.phone.command(arg or '')
    elseif cmd == 'tally' then
        SG.everyone()
    elseif cmd == 'show' then
        local was = data.hidden
        data.hidden = nil; save()
        if active then render(); msg(was and 'Box back.' or 'The box is already up.')
        elseif SG.force() then render(); msg('Box shown - drag it where you like, //seg hide when done.')
        else msg('The box only shows in Sheol A, B and C, not in this fight.') end
    elseif cmd == 'hide' then
        local preview = forced and not active
        forced = false
        if not preview then data.hidden = true end
        save(); render()
        msg(preview and 'Box put away. It comes up by itself in Sheol.' or 'Box hidden (still counting), in later runs too, until //seg show.')
    elseif cmd == 'size' and tonumber(arg) then
        data.size = math.max(5, math.min(24, math.floor(tonumber(arg)))); save(); render()
        msg('Panel size ' .. data.size .. ' (or hold Ctrl and scroll the wheel over the panel).')
    elseif cmd == 'icon' and tonumber(arg) then
        data.icon = math.floor(tonumber(arg)); pic_ok = false; save(); render()
        msg('Moogle picture: item ' .. data.icon .. (res.items[data.icon] and (' (' .. res.items[data.icon].english .. ')') or '') ..
            ' - //seg show to see it outside Sheol.')
    elseif cmd == 'test' then
        if not SG.force() then msg('Not in this fight.'); return end
        local gained = tonumber(arg) or 120
        anim_from = data.run
        anim_start = mog_on() and os.clock() or nil
        data.run = data.run + gained
        gain_shown, gain_until = gained, os.clock() + 3
        render()
        msg(('Test gain of +%d (//seg reset to clear the run count).'):format(gained))
    elseif cmd == 'parade' or cmd == 'halo' then
        if arg == 'on' then data[cmd] = true elseif arg == 'off' then data[cmd] = false else data[cmd] = (data[cmd] == false) end
        parade_loaded = false
        save(); render()
        local file = cmd == 'parade' and 'images/parade/moogle_00.png' or 'images/halo.png'
        msg(cmd .. ' ' .. (data[cmd] and 'on' or 'off') ..
            ((data[cmd] and not windower.file_exists(windower.addon_path .. file)) and (' - waiting for ' .. file) or ''))
    elseif cmd == 'chest' or cmd == 'chests' then      -- (4.7.1) //seg chest on|off, //seg chest <name> [on|off] (no word: switch it)
        local now = os.clock()
        local c = SG.chest_cfg(now)
        local w1, w2 = (arg or ''):match('^(%S*)%s*(%S*)')
        local who, on = c.who, c.on
        local l1 = (w1 or ''):lower()
        if l1 == 'on' then on = true
        elseif l1 == 'off' then on = false
        elseif l1 == 'main' or l1 == 'me' then who = nil; on = (w2 or ''):lower() ~= 'off'
        elseif l1 ~= '' and w1:match('^%a+$') then who = w1:sub(1, 1):upper() .. w1:sub(2):lower(); on = (w2 or ''):lower() ~= 'off'
        elseif l1 == '' then on = not on
        else msg('//seg chest on|off, or //seg chest <name> [on|off]'); return end
        SG.chest_save(who, on)
        local opener = who or SG.main_name() or char_name or '?'
        msg('Opening chests by themselves: ' .. (on and ('on - ' .. opener .. ' opens them when next to one') or 'off'))
    elseif cmd == 'info' then SG.info.command(arg)      -- (4.8)
    elseif cmd == 'pop' then
        if arg == 'demo' then SG.pop.demo() else SG.pop.command(arg) end
    elseif cmd == 'map' then
        local here = active and find_sheol()
        local L = arg and ({a = 'A', b = 'B', c = 'C'})[arg:lower()]
        local function look(letter)
            SG.map.open(false, letter)
            msg(('Not in a Sheol: showing Sheol %s\'s floors to look at. [<] [>] change floor; //seg map a, b or c for another Sheol.'):format(letter))
        end
        if arg == 'demo' then SG.map.open(true)
        elseif arg == 'off' or arg == 'close' then SG.map.close()
        elseif L then if here then SG.map.open() else look(L) end
        elseif arg == 'on' or (not arg and not SG.map.is_open()) then if here then SG.map.open() else look('A') end
        elseif arg == 'spots' then
            data.map_spots = data.map_spots == false
            save()
            local h, c = SG.map.count_spots()
            msg(('Faint spots on the map %s (%d halo and %d chest spots recorded so far).'):format(data.map_spots and 'on' or 'off', h, c))
        else SG.map.toggle() end
    elseif cmd == 'floor' and tonumber(arg) then
        SG.ctx.set_floor(math.floor(tonumber(arg))); msg('Floor set to ' .. SG.floor .. '.')
    elseif cmd == 'mastery' or cmd == 'mm' then
        local L, n = (arg or ''):upper():match('^([ABC])%s+(%d+)$')
        if L then
            data.mm = data.mm or {}; data.mm[L] = tonumber(n); save(); render()
            msg(('Moogle Mastery for Sheol %s set to %d.'):format(L, data.mm[L]))
        else
            local m = data.mm or {}
            msg(('Moogle Mastery - A: %s  B: %s  C: %s   (//seg mastery <A|B|C> <n> to set)'):format(
                m.A or '?', m.B or '?', m.C or '?'))
        end
    elseif cmd == 'agon' and arg and arg:lower() == 'why' then
        local parts_ = {}
        for typ, c in pairs(AG.counts or {}) do parts_[#parts_ + 1] = typ .. ' x' .. c end
        msg(('Agon: state %s, type %s, halo %s, Agons near %d (%s), unknown model %s'):format(
            AG.state, tostring(AG.type), AG.halo_id and 'seen' or 'not seen', AG.near or 0,
            #parts_ > 0 and table.concat(parts_, ', ') or 'none known', tostring(AG.unknown)))
    elseif cmd == 'agon' and arg and arg:lower():match('^is ') then
        local typ = arg:lower():match('^is%s+(%a+)')
        local t = windower.ffxi.get_mob_by_target('t')
        -- the monster it asked about, or the Agon you're targeting - never the halo or some other monster
        local mdl = t and t.name and SG.is_agon(t.name:lower()) and SG.mob_model(t) or AG.unknown or AG.told
        local ok = false
        for _, v in ipairs(AGON_TYPES) do if v == typ then ok = true end end
        if not ok then
            msg('Types: ' .. table.concat(AGON_TYPES, ', '))
        elseif not mdl then
            msg('Nothing to name: every Agon seen so far is already known.')
        elseif SG.beast_type(mdl) then
            msg(('Model %d is already known: %s.'):format(mdl, (SG.beast_type(mdl))))
        else
            SG.AGON_MODELS[mdl] = typ; SG.agon_models_save(); AG.type = nil
            msg(('Got it - model %d is a %s.'):format(mdl, typ))
        end
    elseif cmd == 'agon' then
        if arg == 'demo' then
            if not SG.force() then msg('Not in this fight.'); return end
            data.agon = true; render()
            msg('Agon corner demo: a ' .. agon_demo() .. ' (//seg hide when done).')
        else
            if arg == 'on' then data.agon = true elseif arg == 'off' then data.agon = false else data.agon = (data.agon == false) end
            save(); render()
            msg('Agon corner ' .. (data.agon and 'on' or 'off') ..
                ((data.agon and not windower.file_exists(AGON_DIR .. 'orc_idle_00.png')) and ' - missing pictures in images/agon/' or '') .. '.')
        end
    elseif cmd == 'rabao' then
        if arg == 'on' then data.rabao = true elseif arg == 'off' then data.rabao = false else data.rabao = (data.rabao == false) end
        save()
        msg('Rabao bomb ' .. (data.rabao and 'on' or 'off') ..
            ((data.rabao and not rabao_load()) and ' - missing pictures in images/rabao/' or '') .. '.')
    elseif cmd == 'summary' then SG.summary()            -- (4.9)
    elseif cmd == 'izzat' then
        if arg == 'on' then data.izzat_on = true elseif arg == 'off' then data.izzat_on = false else data.izzat_on = data.izzat_on == false end
        save(); render(); msg('Izzat counter ' .. (data.izzat_on and 'on' or 'off') .. '.')
    elseif cmd == 'bomb' and arg and (arg:lower() == 'stay' or tonumber(arg)) then
        data.bomb_stay = tonumber(arg) and math.max(1, math.min(120, math.floor(tonumber(arg)))) or -1
        save()
        msg(data.bomb_stay < 0 and 'The bomb\'s numbers stay up until you click them, press Esc or change zone.' or ('The bomb\'s numbers stay up for %d seconds.'):format(data.bomb_stay))
    elseif cmd == 'bomb' then
        if data.rabao == false then msg('The Rabao bomb is off (//seg rabao on).')
        elseif not rabao_play() then msg('Missing pictures: images/rabao/bomb_00.png and boom_00.png (and the parade moogle).') end
    elseif cmd == 'mog' then
        if arg == 'on' then data.mog = true elseif arg == 'off' then data.mog = false else data.mog = (data.mog == false) end
        save(); render()
        if data.mog and not mog_on() then
            msg('Moogles are on, but images/mog_boss.png or mog_camera.png is missing.')
        else
            msg('Moogles ' .. (data.mog and 'on' or 'off') .. '.')
        end
    elseif cmd == 'debug' then
        msg('last segment message: ' .. (last_line or '(none seen yet)'))
        local bars = {}
        for i = 0, SG.iz_raw and 4 or -1 do
            local a, b, c, d = SG.iz_raw:byte(i * 20 + 1, i * 20 + 4)
            bars[#bars + 1] = ('%s=%d'):format(SG.iz_raw:sub(i * 20 + 5, i * 20 + 20):match('^[^%z]*'):gsub('[^%w%p ]', '?'), a + b * 256 + c * 65536 + d * 16777216)
        end
        msg(('izzat: %s held, %s earned; game counter: %s (%s) | %s'):format(commas(data.izzat), commas(data.izzat_run), tostring(SG.iz_bar),
            SG.iz_ok >= 2 and 'used' or 'not used yet', table.concat(bars, ' | ')))
        msg('in Sheol: ' .. tostring(in_sheol()) .. ' (zone: ' .. zone_name() .. ')')
    else
        msg(('this run +%s | owned %s | last run +%s | best +%s'):format(
            commas(data.run), commas(owned_now()), commas(data.last_run), commas(data.best)))
        msg('commands: main [off], tally, phone [help], reset, show, hide, size <n>, mog on|off, parade on|off, halo on|off, agon on|off|demo, agon is <type>, pop [name|demo|reset], map [a|b|c|demo|spots], chest [<name>] on|off, info on|off|head|box|demo, floor <n>, mastery <A|B|C> <n>, rabao on|off, bomb [<seconds>|stay], summary, izzat on|off, icon <item id>, debug')
    end
end)

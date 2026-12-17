_addon.name     = 'Segments'
_addon.author   = 'Draylo'
_addon.version  = '3.2.1'
_addon.commands = {'segments', 'seg'}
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
  Drag it by the title.

  The moogle picture is read from your own game files the first time (an
  item icon, by default the Moogle Masque). Try others with //seg icon <id>,
  or put your own picture in the folder as images/moogle.png.

  Commands
    //seg              show the numbers in chat
    //seg reset        start this run's count over
    //seg show | hide  force the box on/off (e.g. to position it outside Sheol)
    //seg debug        show the last segment message the game sent
    //seg test [n]     play a pretend +n gain (shows the animation)
    //seg size <n>     text size of the panel (default 11)
    //seg mog on|off   boss moogle + camera moogle projecting this run's
                       segments (images/mog_boss.png, mog_camera.png, mog_beam.png)
    //seg parade on|off  monsters chasing a moogle along the bottom
                       (images/parade/*.png, see below)
    //seg halo on|off  purple Agon halo in the bottom-right corner (images/halo.png)
    //seg rabao on|off   when Odyssey sends you back to Rabao, a moogle pops
                       up and throws a bomb (images/rabao/*.png, see below)
    //seg bomb         play the Rabao bomb now (to see it / test it); the POW
                       burst shows the run's segments and your total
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
  bomb is quietly skipped.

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
local function picture() return images.new({texture = {fit = false}, size = {width = 10, height = 10}, draggable = false}) end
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
local bang  = T(12, false, true)     -- "!" over the moogle's head
local sweat = T(10, false, true)     -- sweat drops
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
local origin = {x = 400, y = 120}
local title_at = {x = 0, y = 0}
local sub_plain = 'Odyssey'     -- the subtitle without colour codes (to centre it)
function box:pos(x, y)
    if x then origin.x, origin.y = x, y else return origin.x, origin.y end
end
function box:hide()
    for _, o in ipairs(parts) do o:hide() end
    for _, o in ipairs(parade_parts) do o:hide() end
    HALO.hide()
end

local data = {run = 0, total = nil, last_run = 0, best = 0, in_run = false,
              run_started = 0, start_total = nil, x = 400, y = 120, size = 11, icon = 10429, mog = true,
              parade = true, halo = true, rabao = true}
local data_file, char_name
local function mog_on()
    return data.mog ~= false and windower.file_exists(IMG .. 'mog_boss.png') and windower.file_exists(IMG .. 'mog_camera.png')
end

local function msg(t) windower.add_to_chat(207, '[Segments] ' .. t) end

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

local function save()
    if not data_file then return end
    local x, y = box:pos()
    data.x, data.y = x, y
    data_file:write(('return {run = %d, total = %s, last_run = %d, best = %d, in_run = %s, run_started = %d, start_total = %s, x = %d, y = %d, size = %d, icon = %d, mog = %s, parade = %s, halo = %s, rabao = %s}'):format(
        data.run, data.total and tostring(data.total) or 'nil', data.last_run, data.best,
        tostring(data.in_run and true or false), data.run_started or 0,
        data.start_total and tostring(data.start_total) or 'nil', x or 400, y or 120,
        data.size or 11, data.icon or 10429, tostring(data.mog ~= false),
        tostring(data.parade ~= false), tostring(data.halo ~= false), tostring(data.rabao ~= false)))
end

local function load_char()
    local p = windower.ffxi.get_player()
    if not p then return false end
    if char_name == p.name then return true end
    char_name = p.name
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
-- Sheol A/B/C (and Gaol) are the "Walk of Echoes [P1]/[P2]" zones.
local function zone_name()
    local info = windower.ffxi.get_info()
    local z = info and res.zones[info.zone]
    return z and z.english or ''
end

local function in_sheol()
    return zone_name():find('Walk of Echoes [P', 1, true) ~= nil
end

local active, forced = false, false

-- Which Sheol (A, B or C): Odyssey monsters' IDs carry the instance number
-- (the same check InfoBarPlus / SheolHelper use). Found from any nearby
-- monster; re-checked every few seconds until one is in range.
local SHEOL_INSTANCES = {[1019] = 'A', [1020] = 'A', [1021] = 'B', [1022] = 'B', [1023] = 'C', [1024] = 'C'}
local sheol_letter, sheol_checked = nil, 0
local function find_sheol()
    if sheol_letter or os.clock() - sheol_checked < 3 then return sheol_letter end
    sheol_checked = os.clock()
    for _, m in pairs(windower.ffxi.get_mob_array()) do
        if m.id and m.is_npc and m.spawn_type == 16 then
            local letter = SHEOL_INSTANCES[math.floor(m.id / 4096) % 4096]
            if letter then sheol_letter = letter; break end
        end
    end
    return sheol_letter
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
        holo_label:size(math.max(7, math.floor(s * 0.85))); holo_num:size(math.floor(s * 2.0)); holo_sub:size(math.max(7, math.floor(s * 0.85)))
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
    title:size(ts); subtitle:size(math.max(8, s - 2)); body:size(s)
    -- title and subtitle centred in the header (right of the icon when it shows)
    local area_l = big and x or (x + pad + icon_sz)
    local area_c = (area_l + x + W) / 2
    local function text_w(t, chars, size)
        local w = t:extents()
        if w and w > 0 then return w end
        return chars * size * 0.75             -- not drawn yet: estimate
    end
    local tw = text_w(title, 12, ts)
    local sw_ = text_w(subtitle, #sub_plain, math.max(8, s - 2))
    title_at.x = math.floor(area_c - tw / 2)
    title_at.y = y + math.floor(header_h / 2 - ts * 1.45)
    title:pos(title_at.x, title_at.y)
    subtitle:pos(math.floor(area_c - sw_ / 2), y + math.floor(header_h / 2 + 1))
    body:pos(x + math.floor((W - body_w) / 2), y + header_h + 2 + math.floor(pad / 2))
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
    local has_back = windower.file_exists(IMG .. 'mog_camera_back.png')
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
    if not (active or forced) then box:hide(); return end
    local now = os.clock()
    local flash = now < gain_until
    title:text('\\cs(255,214,96)MOG\\cr \\cs(255,240,190)SEGMENTS\\cr')
    local letter = active and find_sheol()
    sub_plain = active and ('Odyssey - Sheol' .. (letter and (' ' .. letter) or '')) or 'Odyssey'
    subtitle:text(('\\cs(190,160,235)%s\\cr'):format(sub_plain))
    local run_val = '+' .. commas(data.run)
    local big = mog_on()
    local last_s, best_s = '+' .. commas(data.last_run), '+' .. commas(data.best)
    local lb = ('\\cs(165,165,185)Last \\cr\\cs(255,214,96)%s\\cr\\cs(165,165,185)  Best \\cr\\cs(255,214,96)%s\\cr'):format(last_s, best_s)
    local lb_len = #('Last ' .. last_s .. '  Best ' .. best_s)
    BODY_CH = math.max(BODY_MIN, lb_len + 2)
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
        for _, o in ipairs(parade_parts) do o:hide() end
        return
    end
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
local RB_LEN = 10.0
local RB_LABEL = 'MOG SEGMENTS'
-- POW lettering: one picture per character (images/rabao/g_<char code>.png, white
-- with a black outline, tinted in game). Pictures scale smoothly, where
-- resizing game text every frame makes it stutter.
-- {advance, picture width} as fractions of the picture height
local GLYPH = {["!"] = {0.2614, 0.4467}, ["+"] = {0.4186, 0.6}, [","] = {0.1914, 0.3733}, ["0"] = {0.4347, 0.62}, ["1"] = {0.2506, 0.4333}, ["2"] = {0.3806, 0.5667}, ["3"] = {0.4033, 0.5867}, ["4"] = {0.4514, 0.6333}, ["5"] = {0.4333, 0.62}, ["6"] = {0.4247, 0.6067}, ["7"] = {0.3567, 0.54}, ["8"] = {0.432, 0.6133}, ["9"] = {0.41, 0.5933}, ["E"] = {0.3606, 0.5467}, ["G"] = {0.508, 0.6933}, ["M"] = {0.612, 0.7933}, ["N"] = {0.5014, 0.6867}, ["O"] = {0.524, 0.7067}, ["P"] = {0.416, 0.6}, ["S"] = {0.41, 0.5933}, ["T"] = {0.394, 0.58}, ["W"] = {0.7014, 0.8867}, ["a"] = {0.4527, 0.6333}, ["l"] = {0.1967, 0.38}, ["o"] = {0.4247, 0.6067}, ["t"] = {0.2706, 0.4533}, [' '] = {0.2, 0}}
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
    return true
end

local function ease(t) t = math.max(0, math.min(1, t)); return t * t * (3 - 2 * t) end
local function lerp(a, b, u) return a + (b - a) * u end

-- One frame of the scene. Returns false once it's over.
local function rabao_step(now)
    local t = now - rb_start
    rb_hide_all()
    if t >= RB_LEN then rb_start = nil; rb_gain, rb_total = nil, nil; return false end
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
    if a > 0 then rb_put(set[k], fx, fy, fpx, fpx, a) end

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
    if t >= t_boom and t < t_boom + 1.6 then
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
        local fade = (t > RB_LEN - 0.6) and (RB_LEN - t) / 0.6 or 1
        local pw = sh * 0.78 * pop
        local pcx, pcy = cx, sh * 0.46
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
        word(rb.g_pow, 'POW!', pcx, pcy - 0.185 * pw, 92 * kk, 215, 30, 25)

        -- MOG SEGMENTS: gold, with a bright band sweeping through it again and again
        local n = #RB_LABEL
        local band = ((u * 0.8) % 1.5) - 0.25
        word(rb.g_label, RB_LABEL, pcx, pcy - 0.09 * pw, 60 * kk, 232, 168, 40, function(i)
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
        word(rb.g_digits, str, pcx, pcy + 0.028 * pw, 130 * kk, 255, 255, 255, function(i)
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
        word(rb.g_total, 'Total ' .. commas(total), pcx, pcy + 0.155 * pw, 58 * kk, 255, 255, 255, function(i)
            if i <= 5 then return 0, 0, 1, 255, 205, 60, ta end
            return 0, 0, 1, 255, 255, 255, ta
        end)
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

local function read_total(purpose)
    pending, pending_at = purpose, os.clock()
    local ok, pk = pcall(packets.new, 'outgoing', 0x115, {})
    if ok and pk then pcall(packets.inject, pk) end
    coroutine.schedule(function()
        if pending == purpose and os.clock() - pending_at >= 7 then
            pending = nil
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
    rb_gain, rb_total = nil, nil
    save()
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
    rb_gain, rb_total = earned or 0, end_total or owned_now()
    if earned and earned > 0 then
        data.last_run = earned
        if earned > data.best then data.best = earned end
    end
    save(); render()
end

local function check_zone()
    if not load_char() then return end
    local now_in = in_sheol()
    if now_in and not active then
        active = true
        local fresh = start_run()
        msg('Sheol detected - counting segments.')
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

windower.register_event('incoming text', function(original, modified, mode)
    if not active or CHAT_MODES[mode] then return end
    local lower = original:lower()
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
    if rb_start then rabao_step(os.clock()) end
    if not (active or forced) then return end       -- dormant outside Sheol
    local now = os.clock()
    if follow_drag() then moved_at = now end
    parade_step(now)
    HALO.step(now)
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
    sheol_letter, sheol_checked = nil, 0
    if rb_start then rb_start = nil; rb_hide_all() end
    coroutine.schedule(check_zone, 4)
    -- sent back to Rabao from Odyssey: the moogle and his bomb, once the zone has loaded
    local from = old_id and res.zones[old_id]
    local to = new_id and res.zones[new_id]
    if from and to and to.english == 'Rabao' and from.english:find('Walk of Echoes [P', 1, true) then
        coroutine.schedule(function()
            local info = windower.ffxi.get_info()
            if info and info.zone == new_id then rabao_play() end
        end, 7)
    end
end)
windower.register_event('logout', function() save(); active = false; box:hide(); char_name = nil; rb_start = nil; rb_hide_all() end)
windower.register_event('unload', save)

-- Ctrl + mouse wheel over the panel resizes it (1 size step a notch, same as //seg size); a plain wheel
-- still zooms the camera. Each game window only sees its own mouse and keyboard.
local ctrl_down = false
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then ctrl_down = down end
end)
windower.register_event('mouse', function(type, x, y, delta, blocked)
    if blocked or type ~= 10 or not ctrl_down or not panel_geo or not bg:visible() then return end
    local g = panel_geo
    if x < g.x or y < g.y or x > g.x + g.w or y > g.y + g.h then return end
    local n = math.max(8, math.min(24, (data.size or 11) + (delta > 0 and 1 or -1)))
    if n ~= (data.size or 11) then data.size = n; save(); render() end
    return true
end)

windower.register_event('addon command', function(cmd, arg)
    if require('updatecheck').command(cmd, arg) then return end
    cmd = (cmd or ''):lower()
    if not load_char() then return msg('Not logged in.') end
    if cmd == 'reset' then
        data.run, data.run_started = 0, os.time(); save(); render(); msg('Run count reset.')
    elseif cmd == 'show' then
        forced = true; render(); msg('Box shown - drag it where you like, //seg hide when done.')
    elseif cmd == 'hide' then
        forced = false; save(); render()
    elseif cmd == 'size' and tonumber(arg) then
        data.size = math.max(8, math.min(24, math.floor(tonumber(arg)))); save(); render()
        msg('Panel size ' .. data.size .. ' (or hold Ctrl and scroll the wheel over the panel).')
    elseif cmd == 'icon' and tonumber(arg) then
        data.icon = math.floor(tonumber(arg)); pic_ok = false; save(); render()
        msg('Moogle picture: item ' .. data.icon .. (res.items[data.icon] and (' (' .. res.items[data.icon].english .. ')') or '') ..
            ' - //seg show to see it outside Sheol.')
    elseif cmd == 'test' then
        forced = true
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
    elseif cmd == 'rabao' then
        if arg == 'on' then data.rabao = true elseif arg == 'off' then data.rabao = false else data.rabao = (data.rabao == false) end
        save()
        msg('Rabao bomb ' .. (data.rabao and 'on' or 'off') ..
            ((data.rabao and not rabao_load()) and ' - missing pictures in images/rabao/' or '') .. '.')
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
        msg('in Sheol: ' .. tostring(in_sheol()) .. ' (zone: ' .. zone_name() .. ')')
    else
        msg(('this run +%s | owned %s | last run +%s | best +%s'):format(
            commas(data.run), commas(owned_now()), commas(data.last_run), commas(data.best)))
        msg('commands: reset, show, hide, size <n>, mog on|off, parade on|off, halo on|off, rabao on|off, bomb, icon <item id>, debug')
    end
end)

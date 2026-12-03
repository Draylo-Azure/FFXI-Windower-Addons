_addon.name     = 'Segments'
_addon.author   = 'Draylo'
_addon.version  = '1.2'
_addon.commands = {'segments', 'seg'}

--[[
  Counts Moogle Segments in Odyssey (Sheol A, B, C).

  Stays dormant everywhere else: no display and nothing running until you
  zone into Sheol, where the box appears by itself. It disappears again when
  you leave. Put "lua load segments" in your Windower init file and forget it.

  On entering Sheol it reads your segment total (the same data as the
  Currencies menu), and again after you leave, then prints the difference -
  that includes the bonus from the vortex at the end.

  The panel shows: segments this run (live, from the game's messages, with
  a flash and "+N" when you gain some), your total, your
  total on entry, and your last / best run. Drag it by the title.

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
    //seg icon <id>    item icon in the header when the moogles are off, e.g.
                       10429 Moogle Masque, 268 N. Moogle Statue,
                       10127 Cipher: Moogle, 10059 Moogle (mount)

  Six-box safe: each character keeps its own file (data/<name>.lua) and only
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
local parts = {bg, head, glow, accent, beam, camera, camera_back, boss, pic, title, subtitle, body, holo_label, holo_num, holo_sub}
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
function box:pos(x, y)
    if x then origin.x, origin.y = x, y else return origin.x, origin.y end
end
function box:hide() for _, o in ipairs(parts) do o:hide() end end

local data = {run = 0, total = nil, last_run = 0, best = 0, in_run = false,
              run_started = 0, start_total = nil, x = 400, y = 120, size = 11, icon = 10429, mog = true}
local data_file, char_name
local function mog_on()
    return data.mog ~= false and windower.file_exists(IMG .. 'mog_boss.png') and windower.file_exists(IMG .. 'mog_camera.png')
end

local function msg(t) windower.add_to_chat(207, '[Segments] ' .. t) end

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
    data_file:write(('return {run = %d, total = %s, last_run = %d, best = %d, in_run = %s, run_started = %d, start_total = %s, x = %d, y = %d, size = %d, icon = %d, mog = %s}'):format(
        data.run, data.total and tostring(data.total) or 'nil', data.last_run, data.best,
        tostring(data.in_run and true or false), data.run_started or 0,
        data.start_total and tostring(data.start_total) or 'nil', x or 400, y or 120,
        data.size or 11, data.icon or 10429, tostring(data.mog ~= false)))
end

local function load_char()
    local p = windower.ffxi.get_player()
    if not p then return false end
    if char_name == p.name then return true end
    char_name = p.name
    local path = 'data/' .. p.name:lower() .. '.lua'
    data_file = files.new(path)
    data = {run = 0, total = nil, last_run = 0, best = 0, in_run = false, run_started = 0, start_total = nil, x = 400, y = 120, size = 11, icon = 10429, mog = true}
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
local function row(label, value, lr, lg, lb, vr, vg, vb)
    return ('\\cs(%d,%d,%d)%-10s\\cr\\cs(%d,%d,%d)%s\\cr'):format(lr, lg, lb, label, vr, vg, vb, pad_left(value, 12))
end

local function rate_text()
    if not (data.in_run and data.run_started and data.run_started > 0) then return '-' end
    local hours = (os.time() - data.run_started) / 3600
    if hours < 1 / 60 or data.run <= 0 then return '-' end
    return commas(data.run / hours) .. '/h'
end

local function layout()
    local s = data.size or 11
    local cw, rh = s * 0.86, math.floor(s * 1.75)
    local pad = math.floor(s * 0.8)
    local big = mog_on()
    local icon_sz = math.floor(s * 3.8)
    local ts = s + 4
    local header_h = icon_sz + pad
    local body_w = 22 * cw
    local title_w = 12 * ts * 0.86
    local rows = big and 3 or 4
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
    title_at.x = big and (x + pad) or (x + pad * 2 + icon_sz)
    title_at.y = y + math.floor(header_h / 2 - ts * 1.45)
    title:pos(title_at.x, title_at.y)
    subtitle:pos(title_at.x + 1, y + math.floor(header_h / 2 + 1))
    body:pos(x + pad, y + header_h + 2 + math.floor(pad / 2))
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
    subtitle:text(('\\cs(190,160,235)%s\\cr'):format(
        active and ('Odyssey - Sheol' .. (letter and (' ' .. letter) or '')) or 'Odyssey'))
    local run_val = '+' .. commas(data.run)
    local big = mog_on()
    local lines = {
        flash and row('This run', run_val .. '  ', 255, 255, 255, 255, 255, 140)
              or  row('This run', run_val .. '  ', 200, 255, 215, 110, 255, 150),
        row('Total', commas(data.total) .. '  ', 165, 165, 185, 240, 240, 250),
        row('On entry', commas(data.start_total) .. '  ', 165, 165, 185, 170, 170, 190),
        ('\\cs(165,165,185)Last \\cr\\cs(255,214,96)+%s\\cr\\cs(165,165,185)   Best \\cr\\cs(255,214,96)+%s\\cr'):format(
            commas(data.last_run), commas(data.best)),
    }
    if flash then lines[1] = lines[1] .. ('\\cs(255,230,120) +%s\\cr'):format(commas(gain_shown)) end
    if big then
        table.remove(lines, 1)               -- the hologram shows this run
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
        else o:show() end
    end
    if big and anim_start then animate_step(now) end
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
    end
    render()
end)

---------------------------------------------------------------- runs
local function start_run()
    if data.in_run then return false end      -- addon reloaded mid-run: keep counting
    data.run, data.in_run, data.run_started, data.start_total = 0, true, os.time(), nil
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
    local gained = nums[1]
    if clean:lower():find('total', 1, true) and #nums >= 2 then
        local total = nums[#nums]
        -- If we know the previous total, trust the difference (handles odd wording)
        if data.total and total > data.total then gained = total - data.total end
        data.total = total
    end
    if gained and gained > 0 and gained < 100000 then
        anim_from = anim_start and anim_from or data.run
        anim_start = mog_on() and os.clock() or nil
        data.run = data.run + gained
        gain_shown, gain_until = gained, os.clock() + 3
        save(); render()
    end
end)

---------------------------------------------------------------- loop / events
local last_tick = 0
local moved_at, was_flashing = nil, false
windower.register_event('prerender', function()
    if not (active or forced) then return end       -- dormant outside Sheol
    local now = os.clock()
    if follow_drag() then moved_at = now end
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
windower.register_event('zone change', function()
    sheol_letter, sheol_checked = nil, 0
    coroutine.schedule(check_zone, 4)
end)
windower.register_event('logout', function() save(); active = false; box:hide(); char_name = nil end)
windower.register_event('unload', save)

windower.register_event('addon command', function(cmd, arg)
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
        msg('Panel size ' .. data.size .. '.')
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
        msg(('this run +%s | total %s | last run +%s | best +%s'):format(
            commas(data.run), commas(data.total), commas(data.last_run), commas(data.best)))
        msg('commands: reset, show, hide, size <n>, mog on|off, icon <item id>, debug')
    end
end)

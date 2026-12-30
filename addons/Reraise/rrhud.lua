--[[
rrhud.lua - icon display for the Reraise addon (by Draylo, for a 6-box setup)

  * Your own Reraise as the game's Reraise status icon (pulled from your game
    files with icon_extractor.lua, Rubenator, BSD): glowing when you have it,
    dimmed with a red X when you don't, plus time left when the game sends it.
  * One chat line when Reraise wears off, or when you zone in without it.
  * Pulse + sound when it wears off.
  * Big warning for the first few seconds after entering Sortie, Odyssey,
    Omen or Dynamis [D] without Reraise.
  * Optional six-character row: every window tells the others its Reraise
    state over Windower IPC (no shared files), and the window with the row on
    shows all of them.

Settings are per character: data/hud_<name>.xml.
]]

local images  = require('images')
local texts   = require('texts')
local config  = require('config')
local packets = require('packets')
local res     = require('resources')
local ext_ok, icon_extractor = pcall(require, 'icon_extractor')

local hud = {}

local DIR       = windower.addon_path
local ICON_DIR  = DIR .. 'icons/'
local SOUND     = DIR .. 'sounds/rr_alert.wav'
local BUFF_ID   = 113                     -- Reraise

local defaults = {
    pos      = {x = 520, y = 60},
    row_pos  = {x = 520, y = 120},
    size     = 40,
    icon     = true,      -- this character's own icon
    row      = false,     -- the six-character row (turn on in one window)
    sound    = true,
    text     = false,     -- the old "You have / don't have Reraise" text
    zone_warn = true,
    locked   = false,
    last_source = '',
}

local s = nil              -- this character's settings
local me = nil             -- this character's name
local have = false         -- this character has Reraise
local source = nil
local ends_at = nil        -- os.time() when it wears off (if the game told us)

local others = {}          -- name -> {have=bool, seen=os.clock(), ends=number|nil}
local pulse_until = 0      -- pulse the icon until this os.clock()
local warn_until = 0       -- big zone warning until this os.clock()
local last_broadcast = 0
local quiet_until = 0       -- no 'wore off' alarms while zoning / logging in
-- zoning: everything is hidden from the moment the game says you're leaving the zone until you're
-- standing in the new one (like the game's own windows), then it all comes back by itself
local zoning = false
local zone_in = nil         -- os.clock() when the new zone's data arrived (still loading after that)
local check_after = false   -- look for Reraise once you're back (the zone-in chat line / warning)

-- prims (created after settings load)
local own = {}             -- glow, icon, x, label
local row = {}             -- list of {glow, icon, x, name}
local row_anchor = nil
local warn_text, warn_icon = nil, nil

---------------------------------------------------------------- icon file
local function make_dir(p)
    p = p:gsub('[/\\]+$', '')
    if not windower.dir_exists(p) then windower.create_dir(p) end
end

local icon_file = nil
local function reraise_icon()
    if icon_file then return icon_file end
    local path = ICON_DIR .. 'reraise_' .. BUFF_ID .. '.bmp'
    if windower.file_exists(path) then icon_file = path; return path end
    if ext_ok and icon_extractor.buff_by_id_sync then
        make_dir(ICON_DIR)
        -- own temp file + rename, so six windows never clash
        local tmp = ICON_DIR .. 'tmp_' .. (me or 'x'):lower() .. '_' .. BUFF_ID .. '.bmp'
        os.remove(tmp)
        local ok = pcall(icon_extractor.buff_by_id_sync, BUFF_ID, tmp)
        if ok and windower.file_exists(tmp) then
            if not os.rename(tmp, path) then os.remove(tmp) end
        else
            os.remove(tmp)
        end
        if windower.file_exists(path) then icon_file = path; return path end
    end
    icon_file = ICON_DIR .. 'reraise_fallback.png'      -- drawn stand-in
    return icon_file
end

---------------------------------------------------------------- building blocks
local function new_img(path, draggable)
    local im = images.new({draggable = draggable or false, texture = {fit = false}})
    if path then im:path(path) end
    return im
end

local function new_text(sz, bold)
    return texts.new('', {
        text = {font = 'Arial', size = sz, red = 255, green = 255, blue = 255,
                stroke = {width = 2, alpha = 220, red = 0, green = 0, blue = 0}},
        bg = {visible = false}, flags = {draggable = false, bold = bold or false}, padding = 0})
end

local function icon_set(draggable)
    return {
        glow = new_img(ICON_DIR .. 'rr_glow.png'),
        icon = new_img(reraise_icon(), draggable),
        x    = new_img(ICON_DIR .. 'rr_x.png'),
        label = new_text(9, true),
    }
end

local function hide_set(t)
    t.glow:hide(); t.icon:hide(); t.x:hide(); t.label:hide()
end

-- draw one icon set at x,y (top-left of the icon)
local function draw_set(t, x, y, size, has, pulsing, label)
    local g = math.floor(size * 0.35)
    t.glow:pos(x - g, y - g); t.glow:size(size + g * 2, size + g * 2)
    t.icon:pos(x, y); t.icon:size(size, size)
    t.x:pos(x, y); t.x:size(size, size)
    local pulse = pulsing and (0.5 + 0.5 * math.sin(os.clock() * 10)) or 1
    if has then
        t.glow:alpha(math.floor(150 + 80 * math.sin(os.clock() * 2))); t.glow:show()
        t.icon:alpha(255); t.icon:show()
        t.x:hide()
    else
        t.glow:hide()
        t.icon:alpha(math.floor(110 * pulse + 40)); t.icon:show()
        t.x:alpha(math.floor(255 * pulse)); t.x:show()
    end
    if label and label ~= '' then
        t.label:text(label)
        local w = t.label:extents() or 0
        t.label:pos(x + math.floor((size - w) / 2), y + size + 1)
        t.label:show()
    else
        t.label:hide()
    end
end

-- short name for where Reraise came from, for the label under your icon
local function short_source(src)
    if not src then return nil end
    local tier = src:match('^Reraise%s*(I*V?I*)$')
    if src == 'Reraise' then return 'RR' end
    if tier and tier ~= '' then return 'RR ' .. tier end
    if src == "Goddess's Hymnus" then return 'Hymnus' end
    if #src > 18 then return src:sub(1, 17) .. '.' end
    return src
end

local function fmt_left(ends)
    if not ends then return nil end
    local left = ends - os.time()
    if left <= 0 or left > 7200 then return nil end
    if left >= 60 then return math.floor(left / 60) .. 'm' end
    return left .. 's'
end

---------------------------------------------------------------- buff time
-- 0x063 order 9 lists your buffs and when each ends. The game counts time in
-- 1/60 s from an epoch that wraps every ~2.27 years, so pick the wrap that
-- lands closest to now.
local STEP = 0x100000000 / 60
local function read_buff_times(data)
    if data:byte(5) ~= 0x09 then return end
    local found = nil
    for i = 0, 31 do
        local id = data:byte(0x08 + i * 2 + 1) + data:byte(0x08 + i * 2 + 2) * 256
        if id == BUFF_ID then
            local o = 0x48 + i * 4 + 1
            local raw = data:byte(o) + data:byte(o + 1) * 256 + data:byte(o + 2) * 65536 + data:byte(o + 3) * 16777216
            local base = 1009810800 + raw / 60
            local k = math.floor((os.time() - base) / STEP + 0.5)
            local t = base + k * STEP
            if t < os.time() - 60 then t = t + STEP end
            found = math.floor(t)
            break
        end
    end
    ends_at = found
end

---------------------------------------------------------------- IPC
local function broadcast()
    if not me then return end
    last_broadcast = os.clock()
    windower.send_ipc_message(('rrhud|%s|%d|%d'):format(me, have and 1 or 0, ends_at or 0))
end

windower.register_event('ipc message', function(msg)
    local name, h, e = msg:match('^rrhud|([^|]+)|(%d)|(%d+)$')
    if name then
        others[name] = {have = h == '1', seen = os.clock(), ends = tonumber(e) ~= 0 and tonumber(e) or nil}
    elseif msg == 'rrhud_hello' then
        broadcast()
    end
end)

---------------------------------------------------------------- warnings
local function chat(t, red) windower.add_to_chat(red and 167 or 207, '[Reraise] ' .. t) end
local function play()
    if s and s.sound and windower.file_exists(SOUND) then windower.play_sound(SOUND) end
end

local DANGER = {"Outer Ra'Kaznar %[U", "Walk of Echoes %[P", 'Reisenjima Sanctorium', 'Dynamis %- .-%[D%]'}
local function danger_zone()
    local info = windower.ffxi.get_info()
    local z = info and res.zones[info.zone]
    local n = z and z.en or ''
    for _, p in ipairs(DANGER) do if n:find(p) then return n end end
end

---------------------------------------------------------------- public: called by reraise.lua
function hud.set(has, src)
    local before = have
    have = has and true or false
    source = src
    -- remember the source in this character's settings so a reload keeps it
    if s then
        local want = (have and src) or ''
        if s.last_source ~= want then s.last_source = want; config.save(s) end
    end
    if not have then ends_at = nil end
    if s and before and not have and os.clock() >= quiet_until then
        chat('Reraise wore off!', true)
        pulse_until = os.clock() + 6
        play()
    end
    broadcast()
end

local function zone_check()
        if not s or have then return end
        local zn = danger_zone()
        if zn and s.zone_warn then
            warn_until = os.clock() + 10
            pulse_until = os.clock() + 10
            chat('No Reraise in ' .. zn .. '!', true)
            play()
        else
            chat('You zoned in without Reraise.', true)
        end
end

function hud.zoned()
    quiet_until = os.clock() + 12
    zoning, check_after = true, true
    zone_in = zone_in or os.clock()
end
function hud.is_zoning() return zoning end
hud.on_login = nil                       -- set by reraise.lua: look for Reraise on the new character
hud.on_away, hud.on_back = nil, nil      -- set by reraise.lua: hide / show its old text display

local function hide_all()
    if not own.icon then return end
    hide_set(own)
    for _, t in ipairs(row) do hide_set(t) end
    if row_anchor then row_anchor:hide() end
    if warn_icon then warn_icon:hide(); warn_text:hide() end
end
local function zone_out()
    if not zoning then
        zoning = true
        hide_all()
        if hud.on_away then hud.on_away() end
    end
    zone_in = nil
    quiet_until = os.clock() + 12
end
-- back in the world: you're on the map again and a moment has passed for the screen to fade in
local function back_yet(now)
    if not zone_in then return false end
    if now - zone_in < 1.5 then return false end
    local me_mob = windower.ffxi.get_mob_by_target('me')
    return me_mob ~= nil and windower.ffxi.get_player() ~= nil
end

function hud.show_text() return s and s.text end

-- the source saved before the last reload (nil if none)
function hud.saved_source()
    if s and type(s.last_source) == 'string' and s.last_source ~= '' then return s.last_source end
end

---------------------------------------------------------------- per-character setup
local function plain(t)
    if type(t) ~= 'table' then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = plain(v) end
    return c
end

-- (1.2.3) throw the pictures away: another character logged in, or this one logged out. Before, a login made a second
-- icon and lost hold of the first, which then stayed on screen (character select too)
local function drop_pics()
    for _, t in ipairs({own, unpack(row)}) do for _, k in ipairs({'glow', 'icon', 'x', 'label'}) do if t[k] then t[k]:hide(); t[k]:destroy() end end end
    for _, o in ipairs({row_anchor or false, warn_icon or false, warn_text or false}) do if o then o:hide(); o:destroy() end end
    own, row, row_anchor, warn_icon, warn_text = {}, {}, nil, nil, nil
end

function hud.init()
    local p = windower.ffxi.get_player()
    if not p then return false end
    if s and me == p.name then return true end           -- already set up for this character
    drop_pics()
    have, source, ends_at, others = false, nil, nil, {}
    pulse_until, warn_until = 0, 0
    me = p.name
    quiet_until = os.clock() + 12
    local d = plain(defaults)
    s = config.load('data/hud_' .. me:lower() .. '.xml', d)
    if type(s.text) ~= 'boolean' then s.text = false end
    make_dir(ICON_DIR)
    own = icon_set(not s.locked)
    own.icon:pos(s.pos.x, s.pos.y)
    row_anchor = new_img(nil, not s.locked)
    row_anchor:color(0, 0, 0); row_anchor:alpha(90)
    row_anchor:pos(s.row_pos.x, s.row_pos.y)
    warn_icon = new_img(reraise_icon())
    warn_text = new_text(26, true)
    warn_text:color(255, 70, 60)
    warn_text:text('NO RERAISE')
    local last = windower.packets.last_incoming(0x063)
    if last then pcall(read_buff_times, last) end
    windower.send_ipc_message('rrhud_hello')
    broadcast()
    return true
end

local function save_positions()
    if not s then return end
    local x, y = own.icon:pos()
    local rx, ry = row_anchor:pos()
    if x ~= s.pos.x or y ~= s.pos.y or rx ~= s.row_pos.x or ry ~= s.row_pos.y then
        s.pos.x, s.pos.y, s.row_pos.x, s.row_pos.y = x, y, rx, ry
        config.save(s)
    end
end

---------------------------------------------------------------- drawing
-- Ctrl + mouse wheel over the icon or the row resizes them (4 px a notch, same range as //rr size);
-- a plain wheel still zooms the camera. Each game window only sees its own mouse and keyboard.
local ctrl_down = false
local row_w, row_h = 0, 0        -- the row's size on screen
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then ctrl_down = down end
end)
windower.register_event('mouse', function(type, x, y, delta, blocked)
    if blocked or type ~= 10 or not ctrl_down or not s then return end
    local over = false
    if s.icon and own.icon and own.icon:visible() then
        local ix, iy = own.icon:pos()
        if x >= ix and y >= iy and x <= ix + s.size and y <= iy + s.size + 16 then over = true end
    end
    if not over and s.row and row_anchor and row_anchor:visible() then
        local ax, ay = row_anchor:pos()
        local aw, ah = row_w, row_h
        if x >= ax and y >= ay and x <= ax + aw and y <= ay + ah then over = true end
    end
    if not over then return end
    local n = math.max(16, math.min(96, s.size + (delta > 0 and 4 or -4)))
    if n ~= s.size then s.size = n; config.save(s) end
    return true
end)

local last_save = 0
local next_try = 0
windower.register_event('prerender', function()
    local now = os.clock()
    if not s then                                        -- logged out, or just logged in: set up once the character is there
        if now < next_try then return end
        next_try = now + 1
        if not windower.ffxi.get_info().logged_in or not hud.init() then return end
        if hud.on_login then hud.on_login() end
    end
    if zoning then
        if not back_yet(now) then hide_all(); return end
        zoning, zone_in = false, nil
        quiet_until = math.max(quiet_until, now + 4)
        if check_after then check_after = false; coroutine.schedule(zone_check, 3) end   -- buffs arrive first
        if hud.on_back then hud.on_back() end
    end
    -- in a cutscene (or any event) the game hides its interface: so does the icon
    local pl = windower.ffxi.get_player()
    if pl and (pl.status == 4 or pl.status == 33) then hide_all(); return end
    if now - last_broadcast > 5 then broadcast() end

    local size = s.size
    local pulsing = now < pulse_until

    -- own icon
    if s.icon then
        local x, y = own.icon:pos()
        local label = nil
        if have then
            local src, left = short_source(source), fmt_left(ends_at)
            if src and left then label = src .. ' - ' .. left else label = src or left end
        end
        draw_set(own, x, y, size, have, pulsing, label)
    else
        hide_set(own)
    end

    -- six-character row
    if s.row then
        local list = {{name = me, have = have, ends = ends_at}}
        for name, o in pairs(others) do
            if name ~= me and now - o.seen < 20 then list[#list + 1] = {name = name, have = o.have, ends = o.ends} end
        end
        table.sort(list, function(a, b) return a.name < b.name end)
        local rs = math.floor(size * 0.8)
        -- wide enough for a 7-letter name; time goes on a second line
        local gap = math.max(rs + 22, math.floor(size * 1.7))
        local ax, ay = row_anchor:pos()
        row_w, row_h = #list * gap + 8, rs + 42
        row_anchor:size(row_w, row_h)
        row_anchor:show()
        for i, e in ipairs(list) do
            row[i] = row[i] or icon_set(false)
            local label = e.name:sub(1, 7)
            local left = e.have and fmt_left(e.ends)
            if left then label = label .. '\n' .. left end
            draw_set(row[i], ax + 4 + (i - 1) * gap + math.floor((gap - rs) / 2), ay + 6, rs, e.have, (not e.have) and pulsing, label)
        end
        for i = #list + 1, #row do hide_set(row[i]) end
    else
        row_anchor:hide()
        for _, t in ipairs(row) do hide_set(t) end
    end

    -- big zone warning
    if now < warn_until and not have then
        local ww = windower.get_windower_settings()
        local cx, cy = math.floor(ww.ui_x_res / 2), math.floor(ww.ui_y_res * 0.28)
        local isz = 64
        local a = math.floor(180 + 75 * math.sin(now * 8))
        warn_icon:pos(cx - isz / 2, cy - isz - 8); warn_icon:size(isz, isz); warn_icon:alpha(a); warn_icon:show()
        local w = warn_text:extents() or 200
        warn_text:pos(cx - math.floor(w / 2), cy)
        warn_text:alpha(a); warn_text:show()
    else
        warn_icon:hide(); warn_text:hide()
    end

    if now - last_save > 2 then last_save = now; save_positions() end
end)

windower.register_event('incoming chunk', function(id, data)
    if id == 0x063 then pcall(read_buff_times, data)
    elseif id == 0x00B then zone_out()                          -- leaving the zone: hide now
    elseif id == 0x00A then zone_out(); zone_in = os.clock() end  -- the new zone's data: still loading
end)
windower.register_event('logout', function()
    zone_out()
    if s then save_positions(); drop_pics(); s = nil end   -- nothing of this character's stays on the character select screen
    next_try = os.clock() + 2
end)
windower.register_event('login', function() zone_out(); zone_in = os.clock() end)

---------------------------------------------------------------- commands
function hud.command(cmd, arg)
    if not s then return false end
    if cmd == 'row' then s.row = not s.row; chat('Six-character row: ' .. (s.row and 'on' or 'off'))
    elseif cmd == 'icon' then s.icon = not s.icon; chat('Own icon: ' .. (s.icon and 'on' or 'off'))
    elseif cmd == 'sound' then s.sound = not s.sound; chat('Sound: ' .. (s.sound and 'on' or 'off'))
    elseif cmd == 'text' then s.text = not s.text; chat('Old text display: ' .. (s.text and 'on' or 'off'))
    elseif cmd == 'warn' then s.zone_warn = not s.zone_warn; chat('Zone warning: ' .. (s.zone_warn and 'on' or 'off'))
    elseif cmd == 'size' then
        local n = tonumber(arg)
        if n then s.size = math.max(16, math.min(96, math.floor(n))) end
        chat('Icon size: ' .. s.size .. '  (//rr size 16-96, or hold Ctrl and scroll the wheel over the icon)')
    elseif cmd == 'lock' or cmd == 'unlock' then
        s.locked = (cmd == 'lock')
        pcall(function() own.icon:draggable(not s.locked); row_anchor:draggable(not s.locked) end)
        chat(s.locked and 'Locked.' or 'Unlocked: drag the icon or the row.')
    elseif cmd == 'testwarn' then
        warn_until = os.clock() + 10; pulse_until = os.clock() + 10; play()
        local was = have; have = false
        coroutine.schedule(function() have = was end, 10)
    else
        return false
    end
    config.save(s)
    return true
end

function hud.unload()
    save_positions()
    for _, t in ipairs(row) do hide_set(t) end
    if own.icon then hide_set(own) end
end

return hud

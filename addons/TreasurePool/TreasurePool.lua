--[[Copyright © 2019, Kenshi
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
      notice, this list of conditions and the following disclaimer in the
      documentation and/or other materials provided with the distribution.
    * Neither the name of TreasurePool nor the
      names of its contributors may be used to endorse or promote products
      derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL KENSHI BE LIABLE FOR ANY
DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.]]

-- 3.0: modern panel with item icons, timer bars and per-character settings.
-- Item icons are read from your game files by icon_extractor.lua (Rubenator,
-- from Windower's EquipViewer, BSD licence - see that file).

_addon.name     = 'TreasurePool'
_addon.author   = 'Kenshi (3.0+ UI rework by Draylo)'
_addon.version  = '3.5.2'
_addon.commands = {'treasurepool', 'tpool'}
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off treasurepool: Windower draws them)
require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)

require('luau')
texts   = require('texts')
images  = require('images')
packets = require('packets')
local icon_extractor = require('icon_extractor')

---------------------------------------------------------------- settings (per character)
local defaults = {pos = {x = 100, y = 300}, scale = 1.0}
local settings
local items = T{}

local MAX_ROWS = 10
local POOL_TIME = 300          -- seconds an item stays in the pool

local function S(v) return math.floor(v * (settings and settings.scale or 1) + 0.5) end

---------------------------------------------------------------- icons
-- One shared cache (icons/<id>.bmp). Each character writes a new icon under
-- its own temporary name, then renames it into place in one step, so no
-- window ever sees a half-written file and six boxes never clash. If another
-- character got there first, the temporary copy is simply deleted.
local icon_dir
local char_tag = 'x'           -- this character's name, for temporary file names
local icon_ready = {}          -- [item id] = path, once the file exists
local icon_busy = {}
local icon_failed = {}         -- [item id] = error text
local icon_error_shown = false

local function tp_msg(t) windower.add_to_chat(207, '[TreasurePool] ' .. t) end

local function make_dir(path)
    -- Windower's create_dir doesn't like a trailing slash
    local clean = path:gsub('[/\\]+$', '')
    if not windower.dir_exists(clean) then windower.create_dir(clean) end
    return windower.dir_exists(clean)
end

-- Move icons from the old per-character folder (v3.0-3.2) into the shared one.
local function migrate_old_icons(old_dir)
    if not windower.dir_exists(old_dir) or not windower.get_dir then return end
    local list = windower.get_dir(old_dir) or {}
    for _, f in ipairs(list) do
        if f:match('^%d+%.bmp$') then
            local from, to = old_dir .. '/' .. f, icon_dir .. f
            if windower.file_exists(to) or not os.rename(from, to) then os.remove(from) end
        end
    end
end

-- Older versions could leave finished icons stuck as tmp_<name>_<id>.bmp.
-- Move this character's ones into place (or delete them if already there).
function rescue_tmp_icons()
    if not icon_dir or not windower.get_dir then return end
    local tag = 'tmp_' .. char_tag .. '_'
    for _, f in ipairs(windower.get_dir(icon_dir) or {}) do
        local id = f:sub(1, #tag) == tag and f:match('_(%d+)%.bmp$')
        if id then
            local from, to = icon_dir .. f, icon_dir .. id .. '.bmp'
            if windower.file_exists(to) or not os.rename(from, to) then os.remove(from) end
        end
    end
end

local function setup_icon_dir(name)
    char_tag = name:lower()
    local base = windower.addon_path .. 'icons'
    if make_dir(base) then
        icon_dir = base .. '/'
        migrate_old_icons(base .. '/' .. char_tag)
        rescue_tmp_icons()
    else
        icon_dir = nil
        tp_msg('Could not create the icon folder: ' .. base)
        tp_msg('If Windower is installed under Program Files, Windows may be blocking writes there.')
    end
end

local function extract_now(id, path)
    -- Write to a temporary file of our own, then rename it into place.
    -- Returns true or the error text.
    if windower.file_exists(path) then return true end
    local tmp = icon_dir .. 'tmp_' .. char_tag .. '_' .. id .. '.bmp'
    os.remove(tmp)
    -- item_by_id_sync = item_by_id without its pause, so the file is closed
    -- before we rename it (the pause left icons stuck as tmp_ files).
    local fn = icon_extractor.item_by_id_sync or icon_extractor.item_by_id
    local ok, err = pcall(fn, id, tmp)
    if not ok then os.remove(tmp); return tostring(err) end
    if not windower.file_exists(tmp) then return 'no file was written to ' .. tmp end
    if not os.rename(tmp, path) then
        os.remove(tmp)                                   -- another character finished it first
        if not windower.file_exists(path) then return 'could not save ' .. path end
    end
    return true
end

local function icon_path(id)
    if not icon_dir or not id then return nil end
    if icon_ready[id] then return icon_ready[id] end
    local path = icon_dir .. id .. '.bmp'
    if windower.file_exists(path) then icon_ready[id] = path; return path end
    if not icon_busy[id] and not icon_failed[id] then
        icon_busy[id] = true
        coroutine.schedule(function()
            local r = extract_now(id, path)
            if r == true then
                icon_ready[id] = path
            else
                icon_failed[id] = r
                if not icon_error_shown then
                    icon_error_shown = true
                    tp_msg('Icon for item ' .. id .. ' failed: ' .. r)
                    tp_msg('Type //tpool icons for a full check.')
                end
            end
            icon_busy[id] = nil
        end, 0.1)
    end
    return nil
end

---------------------------------------------------------------- UI objects
-- Created in back-to-front order: panel, then rows on top.
local panel  = images.new({color = {alpha = 200, red = 12, green = 15, blue = 26}, draggable = false})
local accent = images.new({color = {alpha = 255, red = 90, green = 170, blue = 255}, draggable = false})
panel:hide(); accent:hide()

local function txt(size, bold, draggable)
    local t = texts.new('', {
        text  = {font = 'Segoe UI', size = size, stroke = {width = 1, alpha = 180, red = 0, green = 0, blue = 0}},
        bg    = {visible = false},
        flags = {bold = bold, draggable = draggable or false},
    })
    t:hide()
    return t
end

local header = txt(11, true)
local count  = txt(10, false)

local rows = {}
for i = 1, MAX_ROWS do
    rows[i] = {
        card   = images.new({color = {alpha = 150, red = 26, green = 32, blue = 52}, draggable = false}),
        slot   = images.new({color = {alpha = 255, red = 40, green = 48, blue = 74}, draggable = false}),
        -- created after the slot frame so it's drawn on top of it
        icon   = images.new({draggable = false, texture = {fit = false}}),
        name   = txt(10, true),
        timer  = txt(10, true),
        lotter = txt(9, false),
        bar_bg = images.new({color = {alpha = 255, red = 40, green = 44, blue = 60}, draggable = false}),
        bar    = images.new({color = {alpha = 255, red = 90, green = 220, blue = 130}, draggable = false}),
        icon_id = nil,
    }
    for _, o in pairs(rows[i]) do if type(o) == 'table' and o.hide then o:hide() end end
end

-- Invisible drag handle over the whole panel: grab it anywhere to move it.
local anchor = images.new({color = {alpha = 1, red = 255, green = 255, blue = 255}, draggable = true})
anchor:hide()

local function hide_all()
    anchor:hide()
    panel:hide(); accent:hide(); header:hide(); count:hide()
    for _, r in ipairs(rows) do
        r.card:hide(); r.icon:hide(); r.slot:hide(); r.name:hide(); r.timer:hide()
        r.lotter:hide(); r.bar_bg:hide(); r.bar:hide()
    end
end

-- green > 3:00, orange 1:00-3:00, red < 1:00 (same thresholds as before)
local function time_color(left)
    if left < 60 then return 255, 90, 90 end
    if left <= 180 then return 255, 170, 60 end
    return 90, 220, 130
end

local function short(name, n)
    name = tostring(name)
    if #name > n then return name:sub(1, n - 2) .. '..' end
    return name
end

---------------------------------------------------------------- treasure pool tracking (original logic)
local function add_item(index, item_id, timestamp, temp)
    local name = res.items[item_id] and res.items[item_id].en or tostring(item_id)
    table.insert(items, {position = timestamp + index, index = index, name = name, id = item_id,
        timestamp = timestamp, temp = temp, lotter = nil, lot = nil})
    table.sort(items, function(a, b) return a and b and a.position < b.position end)
end

local function load_pool()
    items = T{}
    local treasure = windower.ffxi.get_items().treasure
    for i = 0, 9 do
        if treasure[i] and treasure[i].item_id then
            add_item(i, treasure[i].item_id, treasure[i].timestamp, treasure[i].timestamp + POOL_TIME)
        end
    end
end

windower.register_event('incoming chunk', function(id, data)
    if id == 0x0D2 then
        local packet = packets.parse('incoming', data)
        if packet.Item == 0xFFFF then return end                     -- gil
        for key, value in pairs(items) do                            -- double packet / leaving party
            if value and value.index == packet.Index then
                if value.timestamp == packet.Timestamp then return end
                table.remove(items, key)
            end
        end
        if packet.Item == 0 then return end
        local diff = os.difftime(packet.Timestamp + POOL_TIME, os.time())
        add_item(packet.Index, packet.Item, packet.Timestamp,
            diff <= POOL_TIME and packet.Timestamp + POOL_TIME or os.time() + POOL_TIME)
    elseif id == 0x0D3 then
        local packet = packets.parse('incoming', data)
        for key, value in pairs(items) do
            if value.index == packet.Index then
                if packet.Drop ~= 0 then
                    table.remove(items, key)
                else
                    value.lotter = packet['Highest Lotter Name']
                    value.lot = packet['Highest Lot']
                end
            end
        end
    elseif id == 0xB then
        items = T{}
    end
end)

---------------------------------------------------------------- drawing
local testing = false

local function draw()
    if not settings then return hide_all() end
    local now = os.time()
    for key = #items, 1, -1 do                                       -- drop expired items
        local v = items[key]
        if not v or not v.temp or os.difftime(v.temp, now) < 0 then table.remove(items, key) end
    end
    if items:empty() then return hide_all() end

    local ax, ay = anchor:pos()
    local W      = S(300)
    local pad    = S(8)
    local x0, y0 = ax + pad, ay + S(6)          -- content starts inside the panel edge
    local rowH   = S(44)
    local iconS  = S(32)
    local headH  = S(26)
    local n      = math.min(#items, MAX_ROWS)

    -- panel + accent stripe
    local ph = headH + n * rowH + pad
    panel:pos(ax, ay); panel:size(W + pad * 2, ph); panel:show()
    anchor:size(W + pad * 2, ph); anchor:show()
    header:pos(x0, y0)
    accent:pos(x0 - pad, y0 - S(6)); accent:size(S(3), headH + n * rowH + pad); accent:show()

    header:size(S(11)); header:text('TREASURE POOL'); header:color(120, 190, 255); header:show()
    count:size(S(10)); count:text(('%d / 10'):format(#items)); count:color(150, 155, 175)
    count:pos(x0 + W - S(48), y0 + S(1)); count:show()

    for i = 1, MAX_ROWS do
        local r, v = rows[i], items[i]
        if v and i <= n then
            local left = math.max(0, os.difftime(v.temp, now))
            local cr, cg, cb = time_color(left)
            local ry = y0 + headH + (i - 1) * rowH

            r.card:pos(x0, ry); r.card:size(W, rowH - S(6)); r.card:show()

            -- icon in a slot frame
            r.slot:pos(x0 + S(4), ry + S(3)); r.slot:size(iconS + S(2), iconS + S(2)); r.slot:show()
            local path = icon_path(v.id)
            if path then
                if r.icon_id ~= v.id then r.icon:path(path); r.icon_id = v.id end
                r.icon:pos(x0 + S(5), ry + S(4)); r.icon:size(iconS, iconS); r.icon:show()
            else
                r.icon:hide()
            end

            local tx = x0 + iconS + S(14)
            r.name:size(S(10)); r.name:text(short(v.name, 26)); r.name:color(235, 238, 248)
            r.name:pos(tx, ry + S(2)); r.name:show()

            r.timer:size(S(10)); r.timer:text(os.date('!%M:%S', left)); r.timer:color(cr, cg, cb)
            r.timer:pos(x0 + W - S(44), ry + S(2)); r.timer:show()

            if v.lotter and v.lot and v.lot > 0 then
                r.lotter:size(S(9)); r.lotter:text(('%s  %d'):format(v.lotter, v.lot)); r.lotter:color(110, 220, 255)
            else
                r.lotter:size(S(9)); r.lotter:text('no lots'); r.lotter:color(120, 125, 145)
            end
            r.lotter:pos(tx, ry + S(18)); r.lotter:show()

            -- time-left bar
            local bw = W - iconS - S(22)
            r.bar_bg:pos(tx, ry + rowH - S(12)); r.bar_bg:size(bw, S(3)); r.bar_bg:show()
            r.bar:pos(tx, ry + rowH - S(12)); r.bar:size(math.max(1, math.floor(bw * left / POOL_TIME)), S(3))
            r.bar:color(cr, cg, cb); r.bar:show()
        else
            r.card:hide(); r.icon:hide(); r.slot:hide(); r.name:hide(); r.timer:hide()
            r.lotter:hide(); r.bar_bg:hide(); r.bar:hide()
        end
    end
end

local last_draw, last_save = 0, 0
windower.register_event('prerender', function()
    local now = os.clock()
    if now - last_draw < 0.1 then return end
    last_draw = now
    draw()
    -- save position a moment after it's dragged
    if settings then
        local x, y = anchor:pos()
        if (x ~= settings.pos.x or y ~= settings.pos.y) and now - last_save > 2 then
            settings.pos.x, settings.pos.y = x, y
            config.save(settings)
            last_save = now
        end
    end
end)

---------------------------------------------------------------- load / login
local function init()
    local p = windower.ffxi.get_player()
    if not p then return end
    settings = config.load('data/' .. p.name:lower() .. '.xml', defaults)
    anchor:pos(settings.pos.x, settings.pos.y)
    setup_icon_dir(p.name)
    load_pool()
end

windower.register_event('load', function() if windower.ffxi.get_info().logged_in then init() end end)
windower.register_event('login', function() coroutine.schedule(init, 3) end)
windower.register_event('logout', function() items = T{}; settings = nil; hide_all() end)

windower.register_event('addon command', function(cmd, arg)
    if require('updatecheck').command(cmd, arg) then return end
    cmd = (cmd or ''):lower()
    if not settings then return end
    if cmd == 'size' and tonumber(arg) then
        settings.scale = math.max(0.6, math.min(2.5, tonumber(arg))); config.save(settings)
    elseif cmd == 'reset' then
        anchor:pos(defaults.pos.x, defaults.pos.y)
    elseif cmd == 'icons' then
        local ffxi = windower.ffxi_path
        tp_msg('Game folder: ' .. tostring(ffxi))
        local dat = ffxi and (ffxi .. '/ROM/118/106.DAT')
        tp_msg('Item data file readable: ' .. tostring(dat and io.open(dat, 'rb') ~= nil) .. ' (' .. tostring(dat) .. ')')
        tp_msg('Icon folder: ' .. tostring(icon_dir) .. (icon_dir and windower.dir_exists((icon_dir:gsub('/$', ''))) and ' (exists)' or ' (MISSING)'))
        if icon_dir then
            local test = icon_dir .. 'write_test.txt'
            local f = io.open(test, 'w')
            tp_msg('Can write to icon folder: ' .. tostring(f ~= nil))
            if f then f:close(); os.remove(test) end
            coroutine.schedule(function()
                -- test into a private file so the shared cache is never touched
                local path = icon_dir .. 'test_' .. char_tag .. '.bmp'
                os.remove(path)
                local ok, err = pcall(icon_extractor.item_by_id, 4116, path)
                local good = ok and windower.file_exists(path)
                tp_msg('Test icon (Hi-Potion): ' .. (good and 'OK' or ('FAILED - ' .. tostring(err or 'no file written'))))
                os.remove(path)
                if good then icon_failed = {}; icon_error_shown = false end
            end, 0.1)
        end
    elseif cmd == 'test' then
        testing = not testing
        if testing then
            local now = os.time()
            items = T{}
            add_item(0, 18270, now - 30, now + 270)     -- a weapon
            add_item(1, 4116, now - 150, now + 150)     -- a potion
            add_item(2, 13014, now - 260, now + 40)     -- armor
            items[1].lotter, items[1].lot = 'Player', 845
            windower.add_to_chat(207, '[TreasurePool] Test items shown - drag the panel anywhere to move it. //tpool test again to clear.')
        else
            load_pool()
        end
    else
        windower.add_to_chat(207, '[TreasurePool] //tpool size <0.6-2.5> | reset | test | icons')
    end
end)

-- Hoxne: Copyright (c) 2026, Draylo. All rights reserved.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
_addon.name     = 'Hoxne'
_addon.author   = 'Draylo'
_addon.version  = '1.9.1'
_addon.commands = {'hoxne'}
require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)

local res     = require('resources')
local extdata = require('extdata')
local texts   = require('texts')
local images  = require('images')
local config  = require('config')
local packets = require('packets')

-- Settings ---------------------------------------------------------------
local item_name      = 'Hoxne Ampulla'
local default_target = '<me>'
local max_wait       = 120      -- seconds; give up if it won't be ready by then
local after_cmd      = ''       -- optional, runs on //hoxne release, e.g. 'gs c update'
local idle_needed    = 2        -- seconds you must be idle (not casting/moving) before auto-reuse
local detect_wait    = 8        -- seconds after use to see the effect land before treating it as failed
local max_retries    = 3        -- auto-reuse attempts in a row that fail before giving up

-- Bags you can equip from: inventory + wardrobes 1-8
local equip_bags = {0, 8, 10, 11, 12, 13, 14, 15, 16}
local slot_names = {[0]='main', 'sub', 'range', 'ammo', 'head', 'body', 'hands', 'legs', 'feet',
                    'neck', 'waist', 'left_ear', 'right_ear', 'left_ring', 'right_ring', 'back'}

-- Per-character settings, one file each (data/<character>.xml), so six boxes never
-- overwrite each other's position, gil count or auto-reuse choice.
local own = require('charsettings')
local settings_changed          -- defined further down
local settings
settings = own.start({
    pos = {x = 400, y = 300}, icon_size = 32, font_size = 14,
    auto_reuse = true,
    buff_id = 0,          -- learned automatically the first time the effect lands
    effect_secs = 1800,
    last_used = 0,        -- os.time() of the last use (for the 60s reuse timer)   -- how long the effect lasts; corrected automatically after it wears off once
    show_gil = false,     -- //hoxne gil: show the gil-spent counter
    gil_spent = 0,        -- gil paid for Double Attack procs since the last //hoxne gil reset
    gil_procs = 0,
    gil_since = 0,        -- os.time() of the last reset
}, function(s) settings = s; settings_changed() end)

-- On-screen indicator ----------------------------------------------------
local icon_path
for _, f in ipairs({'hoxne.png', 'hoxne.bmp'}) do
    local p = windower.addon_path .. f
    if windower.file_exists(p) then icon_path = p; break end
end

local ICON_GAP = 4
local label = texts.new('', {
    pos   = {x = settings.pos.x + (icon_path and settings.icon_size + ICON_GAP or 0), y = settings.pos.y},
    text  = {font = 'Consolas', size = settings.font_size, stroke = {width = 2, alpha = 255}},
    bg    = {alpha = 160},
    flags = {draggable = true, bold = true},
})

-- Countdown is shown as a second line inside the label itself.
local base_text = ''
local last_timer_text
local effect_started, effect_until, ready_at = nil, nil, nil
local wait_started = nil
local equipped_at  = nil       -- os.time() when //hoxne equipped the item
local USE_DELAY, REUSE_DELAY = 5, 60   -- Hoxne Ampulla: usable 5s after equipping, 60s reuse
local resumed = false   -- watching picked up after a reload: real time left unknown

local icon = icon_path and images.new({
    pos       = {x = settings.pos.x, y = settings.pos.y},
    size      = {width = settings.icon_size, height = settings.icon_size},
    texture   = {path = icon_path, fit = false},
    draggable = false,
})

local STATES = {
    wait = {text = 'Hoxne: WAITING', r = 255, g = 210, b = 60},
    on   = {text = 'Hoxne: ON',      r = 80,  g = 255, b = 80},
    off  = {text = 'Hoxne: OFF',     r = 255, g = 70,  b = 70},
}
local state = nil

local function set_state(s)
    state = s
    if not s then
        label:hide()
        if icon then icon:hide() end
        return
    end
    local st = STATES[s]
    base_text = icon and (st.text:gsub('^Hoxne', '')) or st.text   -- with icon: just ": ON"
    label:text(base_text)
    last_timer_text = nil
    label:color(st.r, st.g, st.b)
    label:show()
    if icon then icon:show() end
end

-- Keep the icon glued to the left of the label when it is dragged.
local function mmss(sec)
    sec = math.max(0, math.floor(sec))
    return ('%d:%02d'):format(math.floor(sec / 60), sec % 60)
end

windower.register_event('prerender', function()
    if not state then return end
    local x, y = label:pos()
    if icon then
        local ix = x - settings.icon_size - ICON_GAP
        if ix ~= icon:pos_x() or y ~= icon:pos_y() then icon:pos(ix, y) end
    end

    -- Countdown line, only while WAITING for the Ampulla to be ready
    local now, t = os.time(), nil
    if state == 'wait' then
        -- Ready = the later of: 5s after equipping, 60s after the last use,
        -- or whatever the item's own timer says.
        local eta = math.max(ready_at or 0,
                             equipped_at and (equipped_at + USE_DELAY) or 0,
                             (settings.last_used or 0) + REUSE_DELAY)
        if eta > now then t = ('using in %ds'):format(eta - now) else t = 'using now' end
    end
    local full = t and (base_text .. '\n' .. t) or base_text
    if full ~= last_timer_text then label:text(full); last_timer_text = full end
end)

-- Gil spent ---------------------------------------------------------------
-- The Ampulla charges 1,000 gil per Double Attack proc while its effect is up.
-- We check your gil and count drops of 1,000-8,000 that happen while the
-- effect is on and you're fighting. Kept per character
-- until //hoxne gil reset, so it survives reloads and logouts.
local gil_text = texts.new('', {
    pos   = {x = settings.pos.x, y = settings.pos.y + 40},
    text  = {font = 'Consolas', size = math.max(9, settings.font_size - 3), stroke = {width = 2, alpha = 255}},
    bg    = {alpha = 160},
    flags = {draggable = false},
})
gil_text:color(255, 215, 90)
local gil_icon_path = windower.addon_path .. 'gil_toss.png'
local gil_icon = windower.file_exists(gil_icon_path) and images.new({
    pos = {x = settings.pos.x, y = settings.pos.y + 40},
    size = {width = settings.icon_size, height = settings.icon_size},
    texture = {path = gil_icon_path, fit = false},
    draggable = false,
})
local last_gil, last_fight = nil, 0
local gil_dirty_at = nil

local function commas(n)
    local s = tostring(math.floor(n))
    while true do
        local t, k = s:gsub('^(-?%d+)(%d%d%d)', '%1,%2')
        s = t
        if k == 0 then return s end
    end
end

local function gil_line()
    local since = settings.gil_since > 0 and os.date('\nSince: (%b %d %H:%M)', settings.gil_since) or ''
    return ('Gil spent: %s (%d procs)%s'):format(commas(settings.gil_spent), settings.gil_procs, since)
end

local function refresh_gil()
    -- only while the counter is turned on AND the Hoxne indicator is showing
    if settings.show_gil and state and windower.ffxi.get_info().logged_in then
        gil_text:text(gil_line()); gil_text:show()
        if gil_icon then gil_icon:show() end
    else
        gil_text:hide()
        if gil_icon then gil_icon:hide() end
    end
end

local function read_gil()
    local items = windower.ffxi.get_items()
    return items and items.gil
end

local save_settings   -- defined just below
local check_gil
local function my_buffs_now()
    local p = windower.ffxi.get_player()
    local set = {}
    for _, b in ipairs(p and p.buffs or {}) do set[b] = true end
    return set
end

local gil_shown_for = false
windower.register_event('prerender', function()
    if not settings.show_gil then return end
    -- follow the indicator: hide with it (//hoxne release etc.), show with it
    local want = state ~= nil
    if want ~= gil_shown_for then gil_shown_for = want; refresh_gil() end
    if not want then return end
    -- sit under the indicator (or where it would be when it's hidden)
    local x, y = label:pos()
    local h = state and select(2, label:extents()) or nil
    local gx = x - (icon and settings.icon_size + ICON_GAP or 0)
    local gy = y + ((h and h > 0) and h or math.floor(settings.font_size * 2.8)) + 2
    if gil_icon then
        if gx ~= gil_icon:pos_x() or gy ~= gil_icon:pos_y() then gil_icon:pos(gx, gy) end
        gx = gx + settings.icon_size + ICON_GAP
    end
    if gx ~= gil_text:pos_x() or gy ~= gil_text:pos_y() then gil_text:pos(gx, gy) end
    if gil_dirty_at and os.clock() - gil_dirty_at > 30 then gil_dirty_at = nil; save_settings() end
end)

-- Check your gil once a second. A drop of a whole number of thousands (up to
-- 8,000 at once) while the Ampulla effect is on you and you're fighting is a
-- Double Attack charge.
local next_gil_check = 0
local function effect_on()
    if settings.buff_id ~= 0 then return my_buffs_now()[settings.buff_id] == true end
    return state == 'on'
end
check_gil = function()
    local now_gil = read_gil()
    if not now_gil then return end
    if settings.show_gil and last_gil and now_gil < last_gil then
        local spent = last_gil - now_gil
        local me = windower.ffxi.get_player()
        local fighting = (me and me.status == 1) or (os.clock() - last_fight < 10)
        if spent % 1000 == 0 and spent <= 8000 and fighting and effect_on() then
            settings.gil_spent = settings.gil_spent + spent
            settings.gil_procs = settings.gil_procs + spent / 1000
            gil_dirty_at = gil_dirty_at or os.clock()
            refresh_gil()
        end
    end
    last_gil = now_gil
end

windower.register_event('prerender', function()
    if not settings.show_gil or os.clock() < next_gil_check then return end
    next_gil_check = os.clock() + 1
    check_gil()
end)

save_settings = function()
    if not own.ready() then return end
    local x, y = label:pos()
    settings.pos.x = x - (icon and settings.icon_size + ICON_GAP or 0)
    settings.pos.y = y
    own.save()
end

-- Startup report so you can see which version loaded and whether the icon was found.
windower.add_to_chat(207, '[Hoxne] v' .. _addon.version .. ' loaded. Icon: ' ..
    (icon_path and ('found (' .. icon_path .. ')') or ('NOT found - looked for hoxne.png / hoxne.bmp in ' .. windower.addon_path)))

-- State ------------------------------------------------------------------
local running   = false   -- equip/use sequence in progress
local token     = 0
local watching  = false   -- item used; watching for the effect to wear off
local wtoken    = 0       -- invalidates scheduled watch/reuse callbacks
local pre_buffs = {}      -- buffs right before use, to spot the new one
local used_at   = 0
local retries   = 0
local busy_until = 0      -- os.clock() until which we consider you mid-action
local zoning_until = 0

local function msg(text) windower.add_to_chat(207, '[Hoxne] ' .. text) end

-- Ctrl + mouse wheel over the indicator resizes it (text and icon together); a plain wheel still
-- zooms the camera. Each game window only sees its own mouse and keyboard, so only that window changes.
local function apply_size()
    label:size(settings.font_size)
    gil_text:size(math.max(9, settings.font_size - 3))
    if icon then icon:size(settings.icon_size, settings.icon_size) end
    if gil_icon then gil_icon:size(settings.icon_size, settings.icon_size) end
end
-- another character's settings were loaded: put everything where that character has it
settings_changed = function()
    label:pos(settings.pos.x + (icon and settings.icon_size + ICON_GAP or 0), settings.pos.y)
    apply_size()
    refresh_gil()
end
local ctrl_down = false
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then ctrl_down = down end
end)
windower.register_event('mouse', function(type, x, y, delta, blocked)
    if blocked or type ~= 10 or not ctrl_down or not label:visible() then return end
    local lx, ly = label:pos()
    local lw, lh = label:extents()
    local x0 = lx - (icon and settings.icon_size + ICON_GAP or 0)
    if x < x0 or y < ly or x > lx + lw or y > ly + math.max(lh, settings.icon_size) then return end
    local n = math.max(8, math.min(30, settings.font_size + (delta > 0 and 1 or -1)))
    if n == settings.font_size then return true end
    settings.font_size = n
    settings.icon_size = math.floor(n * 32 / 14 + 0.5)      -- the icon keeps pace with the text
    apply_size(); save_settings()
    return true
end)
local function warn(text) windower.add_to_chat(167, '[Hoxne] ' .. text) end

local function stop_watching()
    watching = false
    wtoken = wtoken + 1
end

local function unlock()
    stop_watching()
    windower.send_command('gs enable range ammo')
    if after_cmd ~= '' then windower.send_command(after_cmd) end
    set_state(nil)
end

local function finish(text)
    wait_started, equipped_at = nil, nil
    running = false
    token = token + 1
    unlock()
    if text then msg(text) end
end

local function after(seconds, fn)
    local t = token
    coroutine.schedule(function() if t == token and running then fn() end end, seconds)
end

local function wlater(seconds, fn)
    local t = wtoken
    coroutine.schedule(function() if t == wtoken and watching then fn() end end, seconds)
end

local function my_buffs()
    local p = windower.ffxi.get_player()
    local set = {}
    for _, b in ipairs(p and p.buffs or {}) do set[b] = true end
    return set
end

local function buff_label(id)
    local b = res.buffs[id]
    return b and b.english or ('buff #' .. id)
end

-- Find the item in an equippable bag. Returns bag, index, item id, slot id.
local function find_item()
    local target = item_name:lower()
    for _, bag in ipairs(equip_bags) do
        local items = windower.ffxi.get_items(bag)
        if items and items.enabled ~= false then
            for index, it in ipairs(items) do
                local r = it.id and it.id ~= 0 and res.items[it.id]
                if r and (r.english:lower() == target or (r.english_log or ''):lower() == target) then
                    local slot
                    for s in pairs(r.slots or {}) do slot = s; break end
                    return bag, index, it.id, slot
                end
            end
        end
    end
end

local function equipped_item(bag, index, slot)
    local eq = windower.ffxi.get_items().equipment
    local name = slot_names[slot]
    return eq[name] == index and eq[name .. '_bag'] == bag
end

local start, effect_dropped   -- forward declarations

-- Called after the item is used: confirm the effect landed and learn its buff id.
local function confirm_effect()
    if settings.buff_id ~= 0 and my_buffs()[settings.buff_id] then
        retries = 0
        if not resumed then effect_started = os.time(); effect_until = effect_started + settings.effect_secs end
        return msg('Effect active (' .. buff_label(settings.buff_id) .. '). Watching for it to wear off.')
    end
    -- Not learned yet (or not seen): look for a buff that wasn't there before use.
    local new = {}
    for b in pairs(my_buffs()) do if not pre_buffs[b] then new[#new + 1] = b end end
    if settings.buff_id == 0 and #new == 1 then
        settings.buff_id = new[1]
        save_settings()
        retries = 0
        if not resumed then effect_started = os.time(); effect_until = effect_started + settings.effect_secs end
        return msg('Learned the effect: ' .. buff_label(new[1]) .. '. Watching for it to wear off.')
    end
    if os.clock() - used_at < detect_wait then
        return wlater(1, confirm_effect)
    end
    if settings.buff_id == 0 then
        -- Couldn't tell which buff it is (none, or several appeared at once).
        warn('Could not identify the effect\'s buff, so I can\'t tell when it wears off. '
             .. 'Use it again with nothing else going on and I\'ll learn it.')
        return
    end
    -- Known buff never showed up: the use probably failed (interrupted, moved, etc.).
    effect_dropped('Use didn\'t seem to land.')
end

-- Auto-reuse: wait until you're idle, then run the normal equip-and-use sequence.
local last_pos, still_since = nil, 0
local function wait_for_idle()
    local p  = windower.ffxi.get_player()
    local me = windower.ffxi.get_mob_by_target('me')
    if not p or not me then return wlater(1, wait_for_idle) end

    local now = os.clock()
    local moved = last_pos and ((me.x - last_pos.x)^2 + (me.y - last_pos.y)^2) > 0.01
    last_pos = {x = me.x, y = me.y}
    if moved or now < busy_until or (p.status ~= 0 and p.status ~= 1) or now < zoning_until then
        still_since = now
    end
    if now - still_since >= idle_needed then
        stop_watching()
        return start(default_target, true)
    end
    wlater(0.5, wait_for_idle)
end

effect_dropped = function(reason)
    if effect_started and reason == 'Effect wore off.' then
        local dur = os.time() - effect_started
        if dur > 60 and dur < 7200 and math.abs(dur - settings.effect_secs) > 5 then
            settings.effect_secs = dur
            save_settings()
            msg(('Effect lasted %s - timer adjusted.'):format(mmss(dur)))
        end
    end
    effect_started, effect_until = nil, nil
    set_state('off')
    warn(reason .. ' ' .. item_name .. ' effect is OFF.')
    if not settings.auto_reuse then
        return msg('Auto-reuse is off. //hoxne to use it again, //hoxne release to unlock.')
    end
    retries = retries + 1
    if retries > max_retries then
        warn(('Auto-reuse failed %d times in a row - stopped. //hoxne to try again.'):format(max_retries))
        return
    end
    msg('Auto-reuse: will use it again once you\'re idle (//hoxne release to cancel).')
    last_pos, still_since = nil, os.clock()
    wlater(0.5, wait_for_idle)
end

local function begin_watching()
    watching = true
    wtoken = wtoken + 1
    set_state('on')
    wlater(1.5, confirm_effect)
end

local function wait_and_use(bag, index, slot, target, waited)
    if not equipped_item(bag, index, slot) then
        return finish(item_name .. ' is no longer equipped. Cancelled.')
    end

    local it = windower.ffxi.get_items(bag, index)
    local ok, ext = pcall(extdata.decode, it)
    if ok and ext then
        if ext.charges_remaining == 0 then
            return finish(item_name .. ' has no charges left.')
        end
        if ext.usable then
            wait_started, equipped_at = nil, nil
            settings.last_used = os.time()
            save_settings()
            msg('Using ' .. item_name .. '.')
            pre_buffs = my_buffs()
            used_at = os.clock()
            ready_at = nil
            resumed = false
            effect_started, effect_until = nil, nil
            windower.send_command('input /item "' .. item_name .. '" ' .. target)
            -- Stays equipped (slots left locked) so the effect keeps going.
            running = false
            token = token + 1
            begin_watching()
            return msg('Used. Range/ammo stay locked; //hoxne release to unlock.')
        end
        local later = math.max(ext.next_use_time or 0, ext.activation_time or 0)
        ready_at = (later > os.time()) and later or nil
        if waited == 0 and ext.next_use_time then
            local left = ext.next_use_time - os.time()
            if left > max_wait then
                return finish(('Recast too long (%dm %ds left).'):format(math.floor(left / 60), left % 60))
            elseif left > 0 then
                msg(('Ready in about %ds...'):format(left))
            end
        end
    end

    if waited >= max_wait then
        return finish('Timed out waiting for ' .. item_name .. ' to be ready.')
    end
    after(1, function() wait_and_use(bag, index, slot, target, waited + 1) end)
end

start = function(target, is_auto)
    if running then return msg('Already running. //hoxne stop to cancel.') end
    if not is_auto then retries = 0 end
    stop_watching()

    local bag, index, id, slot = find_item()
    if not bag then return finish(item_name .. ' not found in inventory or wardrobes.') end
    if not slot then return finish('Could not tell which slot ' .. item_name .. ' goes in.') end

    running = true
    token = token + 1
    ready_at = nil
    wait_started = os.time()
    -- Assume it gets equipped now so the countdown is right from the first frame;
    -- cleared below if it was already on.
    if equipped_item(bag, index, slot) then equipped_at = nil else equipped_at = os.time() + 1 end
    set_state('wait')
    windower.send_command('gs disable range ammo')

    after(0.5, function()
        if not equipped_item(bag, index, slot) then
            if slot == 2 then windower.ffxi.set_equip(0, 3, 0) end   -- clear ammo before a range item
            windower.ffxi.set_equip(index, slot, bag)
            equipped_at = os.time()
            msg('Equipped ' .. item_name .. ' (' .. slot_names[slot] .. ').')
        end
        after(1.5, function() wait_and_use(bag, index, slot, target, 0) end)
    end)
end

-- Effect wore off? Double-check a moment later (buffs can flicker on zoning).
windower.register_event('lose buff', function(id)
    if not watching or settings.buff_id == 0 or id ~= settings.buff_id then return end
    if os.clock() < zoning_until then return end
    wlater(1, function()
        if os.clock() < zoning_until then return end
        if not my_buffs()[settings.buff_id] then effect_dropped('Effect wore off.') end
    end)
end)

-- Track when you're mid-cast / mid-ability so auto-reuse doesn't step on it.
windower.register_event('action', function(act)
    local p = windower.ffxi.get_player()
    if not p or act.actor_id ~= p.id then return end
    local now, c = os.clock(), act.category
    if c == 1 or c == 3 then last_fight = now end           -- melee swing / weapon skill
    if c == 7 or c == 8 or c == 9 or c == 12 then          -- WS / spell / item / ranged starting
        busy_until = now + (act.param == 28787 and 1 or 10)  -- 28787 = interrupted
    elseif c == 3 or c == 4 or c == 5 or c == 6 or c == 2 or c == 11 or c == 14 or c == 15 then
        busy_until = now + 1.5                               -- finished; allow animation lock
    end
end)

windower.register_event('zone change', function()
    zoning_until = os.clock() + 15
    if running then return finish('Zoned, cancelled.') end
    if watching and state == 'on' then
        -- After zoning in, make sure the effect is still there.
        wlater(15, function()
            if settings.buff_id ~= 0 and not my_buffs()[settings.buff_id] then
                effect_dropped('Effect gone after zoning.')
            end
        end)
    end
end)

-- After a reload/login, pick up where we left off if the effect is still on.
local function resume_check()
    if running or watching or settings.buff_id == 0 then return end
    if not my_buffs()[settings.buff_id] then return end
    local bag, index, _, slot = find_item()
    if bag and slot and equipped_item(bag, index, slot) then
        resumed = true
        begin_watching()
        msg('Effect still active - watching it again (time left unknown until next use).')
    end
end
windower.register_event('load', function()
    last_gil = read_gil(); refresh_gil()
    coroutine.schedule(resume_check, 2)
end)
windower.register_event('login', function()
    coroutine.schedule(function() last_gil = read_gil(); refresh_gil() end, 5)
    coroutine.schedule(resume_check, 10)
end)
windower.register_event('logout', function()
    gil_dirty_at = nil
    save_settings(); own.release()
    gil_text:hide(); last_gil = nil
    if gil_icon then gil_icon:hide() end
end)

windower.register_event('addon command', function(cmd, ...)
    if require('updatecheck').command(cmd, ...) then return end
    cmd = cmd and cmd:lower() or ''
    if cmd == 'stop' then
        if running then finish('Cancelled.') else msg('Not running.') end
    elseif cmd == 'release' or cmd == 'off' then
        if running then finish('Cancelled and unlocked range/ammo.')
        else
            unlock()
            msg('Range/ammo unlocked; no longer watching the effect.')
        end
    elseif cmd == 'auto' then
        local arg = (... or ''):lower()
        if arg == 'on' then settings.auto_reuse = true
        elseif arg == 'off' then settings.auto_reuse = false
        else settings.auto_reuse = not settings.auto_reuse end
        save_settings()
        msg('Auto-reuse is now ' .. (settings.auto_reuse and 'ON' or 'OFF') .. ' for this character.')
    elseif cmd == 'buffs' then
        local p = windower.ffxi.get_player()
        msg('Your current buffs (id: name):')
        for _, b in ipairs(p and p.buffs or {}) do msg('  ' .. b .. ': ' .. buff_label(b)) end
        msg('Tracked effect: ' .. (settings.buff_id ~= 0 and (settings.buff_id .. ' (' .. buff_label(settings.buff_id) .. ')') or 'not learned yet'))
    elseif cmd == 'setbuff' then
        local id = tonumber((...))
        if not id then return msg('Usage: //hoxne setbuff <id>  (see //hoxne buffs)') end
        settings.buff_id = id
        save_settings()
        msg('Tracking buff ' .. id .. ' (' .. buff_label(id) .. ') as the ' .. item_name .. ' effect.')
        if not running and not watching and my_buffs()[id] then begin_watching() end
    elseif cmd == 'relearn' then
        settings.buff_id = 0
        save_settings()
        msg('Forgot the effect\'s buff; it will be learned again on the next use.')
    elseif cmd == 'center' or cmd == 'reset' then
        local ws = windower.get_windower_settings()
        local x = math.floor(ws.ui_x_res / 2) - 40
        local y = math.floor(ws.ui_y_res / 2) - 16
        label:pos(x, y)
        if icon then icon:pos(x - settings.icon_size - ICON_GAP, y) end
        save_settings()
        set_state(state or 'on')
        msg('Indicator moved to the center of the screen. Drag it, then //hoxne test to hide.')
    elseif cmd == 'gil' then
        local arg = (... or ''):lower()
        if arg == 'debug' then
            local me = windower.ffxi.get_player()
            return msg(('gil=%s last=%s effect_on=%s (buff %d) engaged=%s last_fight=%.0fs ago counter=%s'):format(
                tostring(read_gil()), tostring(last_gil), tostring(effect_on()), settings.buff_id,
                tostring(me and me.status == 1), os.clock() - last_fight, settings.show_gil and 'on' or 'off'))
        end
        if arg == 'reset' then
            settings.gil_spent, settings.gil_procs, settings.gil_since = 0, 0, os.time()
            msg('Gil counter reset.')
        elseif arg == 'on' then settings.show_gil = true
        elseif arg == 'off' then settings.show_gil = false
        else settings.show_gil = not settings.show_gil end
        if settings.show_gil and settings.gil_since == 0 then settings.gil_since = os.time() end
        last_gil = read_gil()
        save_settings(); refresh_gil()
        if arg ~= 'reset' then
            msg('Gil counter ' .. (settings.show_gil and 'ON - ' .. gil_line():gsub('\n', ' ') or 'OFF (total kept; //hoxne gil reset to clear).'))
        end
    elseif cmd == 'test' then
        set_state(state and nil or 'on')
        msg(state and 'Indicator shown - drag the text to move it, //hoxne test again to hide.' or 'Indicator hidden.')
    elseif cmd == 'help' then
        msg('//hoxne          - equip ' .. item_name .. ' and use it when ready')
        msg('//hoxne stop     - cancel before use and re-enable range/ammo')
        msg('//hoxne release  - unlock range/ammo and stop watching/auto-reuse')
        msg('//hoxne auto [on|off] - toggle auto-reuse when the effect wears off (now ' ..
            (settings.auto_reuse and 'ON' or 'OFF') .. ')')
        msg('//hoxne buffs    - list your current buffs with their ids')
        msg('//hoxne setbuff <id> - set which buff is the ' .. item_name .. ' effect')
        msg('//hoxne relearn  - forget which buff the effect is and learn it again')
        msg('//hoxne gil [on|off] - show/hide gil spent on Double Attack procs (now ' ..
            (settings.show_gil and 'ON' or 'OFF') .. ')')
        msg('//hoxne gil reset - set the gil counter back to 0')
        msg('//hoxne test     - show/hide the indicator so you can position it')
        msg('//hoxne center   - move the indicator to the middle of the screen')
        if not icon_path then msg('(Put hoxne.png in the addon folder to show the item icon.)') end
    else
        start(default_target)
    end
end)

windower.register_event('unload', function()
    if running then finish() end
    save_settings()
end)

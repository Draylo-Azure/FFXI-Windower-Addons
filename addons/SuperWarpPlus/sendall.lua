require('tables')
local texts = require('texts')
local screen_w = windower.get_windower_settings().ui_x_res
local screen_h = windower.get_windower_settings().ui_y_res
local status_box = texts.new({
    pos = {x = math.floor(screen_w / 3), y = math.floor(screen_h / 1.75)},
    text = {font = 'Consolas', size = 10,
        stroke = {
            alpha = 255,
            red = 0,
            green = 0,
            blue = 0,
            width = 1,
            padding = 1
        }
},
    bg = {alpha = 190, red = 0, green = 75, blue = 95},
    flags = {right = false, bottom = false, draggable = false},
})
status_box:hide()

-- =========================
-- Saved position / size (per character: data/display_<name>.lua, safe with many windows)
-- =========================
local box_size = 10
local default_pos = {x = math.floor(screen_w / 3), y = math.floor(screen_h / 1.75)}
local box_owner = nil
local box_dirty = false
local demo_until = nil

local function box_file(name)
    return windower.addon_path..'data/display_'..name..'.lua'
end

-- [Draylo] reads a plain Lua table of words and numbers (no code): anything with a call, a function or an
-- operator is refused, and it runs with nothing to reach. Used for the readout file and Limbus chest syncs, which
-- used to be run as code - a sync message from any addon could have run anything.
function sw_read_table(txt)
    if type(txt) ~= 'string' or #txt > 4000 then return nil end
    local body = txt:gsub('^%s*return%s+', '')
    if not body:match('^%s*{.*}%s*$') then return nil end
    -- outside quoted words, only table brackets, names, numbers, = , - and . may appear
    local bare = body:gsub('"[^"\n]*"', '""'):gsub("'[^'\n]*'", "''")
    if bare:find('[^%w%s_{}%[%]=,%-%.\'"]') or bare:find('function') or bare:find('%.%.') or bare:find('%-%-') then return nil end
    local fn = loadstring('return ' .. body)
    if not fn then return nil end
    setfenv(fn, {})                                  -- nothing to reach: no os, io, windower...
    local ok, t = pcall(fn)
    if ok and type(t) == 'table' then return t end
    return nil
end
local function save_box()
    if not box_owner then return end
    local x, y = status_box:pos()
    local f = io.open(box_file(box_owner), 'w')
    if f then
        f:write(('return {x = %d, y = %d, size = %d}\n'):format(math.floor(x), math.floor(y), box_size))
        f:close()
    end
    box_dirty = false
end

function load_status_box_position()
    local info = windower.ffxi.get_info()
    local me = info.logged_in and windower.ffxi.get_player()
    if not me then return end
    box_owner = me.name
    local x, y, size = default_pos.x, default_pos.y, 10
    local f = io.open(box_file(box_owner), 'r')
    if f then
        local txt = f:read('*a')
        f:close()
        local t = sw_read_table(txt)
        local ok = t ~= nil
        if ok and type(t) == 'table' then
            x = tonumber(t.x) or x
            y = tonumber(t.y) or y
            size = tonumber(t.size) or size
        end
    end
    box_size = math.max(6, math.min(30, size))
    status_box:pos(x, y)
    status_box:size(box_size)
end

function reset_status_box_position()
    status_box:pos(default_pos.x, default_pos.y)
    box_size = 10
    status_box:size(box_size)
    save_box()
end

-- Show the box with made-up names for a few seconds so it can be placed/resized.
function demo_status_box(seconds)
    demo_until = os.clock() + (seconds or 15)
    status_box:text(row_text('/', {expected = {'Alpha', 'Bravo', 'Charlie', 'Delta', 'Echo', 'Foxtrot'},
        received = {Alpha = true, Bravo = true, Delta = true, Echo = true}, failed = {Delta = 'Too Far'}}))
    status_box:show()
    coroutine.schedule(function()
        if demo_until and os.clock() >= demo_until - 0.05 then
            demo_until = nil
            status_box:hide()
        end
    end, seconds or 15)
end

-- [Draylo] the readout's clicks: called by swplus.lua's mouse handler (which keeps clicks off other addons' windows)
function readout_rect()
    if not status_box:visible() then return nil end
    local x, y = status_box:pos()
    local w, h = status_box:extents()
    if not w or w <= 0 then return nil end
    return {x = x, y = y, w = w, h = h}
end
local ro_drag = nil
function readout_mouse(type, x, y, delta, blocked)
    if not status_box:visible() then return end
    local over = status_box:hover(x, y)
    if type == 1 and over then
        local bx, by = status_box:pos()
        ro_drag = {dx = x - bx, dy = y - by}
        return true
    elseif type == 0 and ro_drag then
        status_box:pos(x - ro_drag.dx, y - ro_drag.dy)
        return true
    elseif type == 2 and ro_drag then
        ro_drag = nil
        save_box()
        return true
    elseif type == 10 and over and _G.__sw_ctrl_down then
        box_size = math.max(6, math.min(30, box_size + (delta > 0 and 1 or -1)))
        status_box:size(box_size)
        save_box()
        return true
    elseif (type == 4 or type == 5) and over then
        return true
    end
end
function readout_dragging() return ro_drag ~= nil end
-- the readout's colours from the picker's theme
function readout_theme(bg)
    if not bg then return end
    status_box:bg_color(bg[1], bg[2], bg[3])
    status_box:bg_alpha(math.max(170, bg[4] or 190))
end

windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then  -- left/right Ctrl
        _G.__sw_ctrl_down = down
    end
end)

windower.register_event('login', function()
    coroutine.schedule(load_status_box_position, 1)
end)
load_status_box_position()

-- =========================
-- Vars
-- =========================
local scans = {}
local scan_counter = 0
local last_known_count = 1
local max_timeout = 0.15
local quiet_time = 0.03
local pending_confirms = {}
local active_warp_id = nil
current_warp_id = nil
warp_sender = nil
local spinner_frames = {'|', '/', '-', '\\'}
local spinner_index = 1
-- =========================
-- Helper functionators
-- =========================

local function get_spinner()
    local frame = spinner_frames[spinner_index]
    spinner_index = (spinner_index % #spinner_frames) + 1
    return frame
end
-- One-row readout: ' SW[ / ] Waiting 3/6 | Ang  Dev  Imm '
-- Names are shortened to 3 letters and sorted so they don't jump around.
-- [Draylo] 1.2.0: every character in the row, sorted: waiting in white, warped in green, couldn't in red with why
function row_text(spin, entry)
    local names, done, waiting = {}, 0, 0
    for _, n in ipairs(entry.expected or {}) do names[#names + 1] = n end
    table.sort(names)
    local parts = {}
    for _, n in ipairs(names) do
        local s3 = tostring(n):sub(1, 3)
        local why = entry.failed and entry.failed[n]
        if why then
            parts[#parts + 1] = ('\\cs(255,110,110)%s: %s\\cr'):format(s3, why)
            done = done + 1
        elseif entry.received and entry.received[n] then
            parts[#parts + 1] = ('\\cs(120,230,120)%s\\cr'):format(s3)
            done = done + 1
        else
            parts[#parts + 1] = ('\\cs(235,235,235)%s\\cr'):format(s3)
            waiting = waiting + 1
        end
    end
    local head = waiting > 0 and ('SW [ %s ] %d/%d'):format(spin, done, #names) or ('SW  Done %d/%d'):format(done, #names)
    return ' ' .. head .. ' | ' .. table.concat(parts, '  ') .. ' '
end

local function get_player_name()
    local me = windower.ffxi.get_mob_by_target('me')
    return me and me.name
end

local function make_id()
    return tostring(os.clock()) .. '_' .. tostring(math.random(1000,9999))
end

local function exec(participant, msg)
    windower.send_ipc_message('execute '..participant..' '..msg)
end

local function get_missing_players(entry)
    local missing = {}
    if entry then
        for _, name in ipairs(entry.expected) do
            if not entry.received[name] then
                missing[#missing+1] = name
            end
        end
    end
    return missing
end

-- =========================
-- Scan System
-- =========================
local function start_scan()
    scan_counter = scan_counter + 1
    local id = scan_counter

    local player = get_player_name()
    if not player then return nil end

    scans[id] = {
        participants = {[player] = true}, -- dedup via keys
        start_time = os.clock(),
    }
    
    windower.send_ipc_message('marco '..player..' '..id)
    return id
end

function get_participants()
    local id = start_scan()
    if not id then return T{} end

    if last_known_count >= 7 then quiet_time = 0.06 -- about 6 passes; Increase required time since polo for larger multibox systems.
    elseif last_known_count <= 6 then quiet_time = 0.03 end --atleast 3 passes.
    local start = os.clock()
    local last_increase = os.clock()

    local last_count = 0
    while os.clock() - start < max_timeout do
        local scan = scans[id]
        if not scan then break end

        -- count participants
        local count = 0
        for _ in pairs(scan.participants) do
            count = count + 1
        end

        -- we detect the increase
        if count > last_count then
            last_count = count
            last_increase = os.clock()
        end

        -- early return if no new participants for quiet_time
        if os.clock() - last_increase >= quiet_time then
            local result = T{}
            for name,_ in pairs(scan.participants) do
                result:append(name)
            end

            last_known_count = math.max(last_known_count, count)
            scans[id] = nil
            return result
        end

        coroutine.sleep(0.01)
    end

    -- If we experience an unlikely scenario where responses have came in with delay we build the list after max timeout here.
    local scan = scans[id]
    local result = T{}

    if scan then
        local count = 0
        for name,_ in pairs(scan.participants) do
            result:append(name)
            count = count + 1
        end

        last_known_count = math.max(last_known_count, count)
        scans[id] = nil
    end

    return result
end

function receive_send_all(msg)
    print('receive_send_all not overridden! msg: '..msg)
end

-- =========================
-- Send All
-- =========================
function reset_all(delay, participants)
    if participants == nil then
        participants = get_participants()
    end

    local total_delay = 0
    local me = get_player_name()

    for _,c in ipairs(participants) do
        if c == me then
            reset:schedule(total_delay)
        else
            windower.send_ipc_message('reset '..c..' '..total_delay)
        end
        total_delay = total_delay + delay
    end
end

function send_all(msg, delay, participants)
    if participants == nil then
        participants = get_participants()
    end

    local total_delay = 0
    local me = get_player_name()

    for _,c in ipairs(participants) do
        if c == me then
            receive_send_all:schedule(total_delay, msg)
        else
            exec:schedule(total_delay, c, msg)
        end
        total_delay = total_delay + delay
    end
end

function send_all_with_confirm(msg, delay, participants, on_complete, readout)
    if participants == nil then
        participants = get_participants()
    end
    warp_sender = windower.ffxi.get_mob_by_target('me').name
    local warp_id = make_id()
    active_warp_id, current_warp_id = warp_id, warp_id

    pending_confirms[warp_id] = {
        expected = participants,
        received = {},
        failed = {},
        callback = on_complete
    }

    local total_delay = 0
    local me = get_player_name()

    for _,c in ipairs(participants) do
        if c == me then
            coroutine.schedule(function()
                receive_send_all(msg)
            end, total_delay)
        else
            coroutine.schedule(function()
                windower.send_ipc_message('execute '..warp_id..' '..c..' '..msg)
            end, total_delay)
        end

        total_delay = total_delay + delay
    end

    -- start completion watcher
    coroutine.schedule(function()
        local timeoutinator = os.clock() + 18
        local complete = true
        while pending_confirms[warp_id] and active_warp_id == warp_id and os.clock() < timeoutinator do
            local entry = pending_confirms[warp_id]
            if readout and entry then
                local missing = get_missing_players(entry)
                if #missing > 0 then
                    status_box:text(row_text(get_spinner(), entry))
                    status_box:show()
                end
            end
            complete = true
            for _,name in ipairs(entry.expected) do
                if not entry.received[name] then
                    complete = false
                    break
                end
            end

            if complete then
                local fails = {}
                for _, n in ipairs(entry.expected) do
                    if entry.failed[n] then fails[#fails + 1] = n .. ' (' .. entry.failed[n] .. ')' end
                end
                if #fails > 0 then
                    log("Couldn't warp: " .. table.concat(fails, ', '))
                    if readout then           -- the reasons stay up a few seconds (//sw readouthold <seconds>)
                        status_box:text(row_text('', entry))
                        status_box:show()
                        local hold_id = warp_id
                        coroutine.schedule(function() if active_warp_id == nil or active_warp_id == hold_id then status_box:hide() end end,
                            (readout_hold_seconds and readout_hold_seconds()) or 6)
                    end
                elseif entry.callback then
                    entry.callback(warp_id, entry)
                end
                if #fails == 0 then status_box:hide() end
                pending_confirms[warp_id] = nil
                active_warp_id = nil
                complete = 'shown'
                break
            end
            coroutine.sleep(0.1)
        end
        if not complete then
            local message = table.concat(get_missing_players(pending_confirms[warp_id]), ', ')
            if #message < 1 then
                log('Failed to warp.')
            else
                log('Failed to warp '..message)
            end
        end
        if complete ~= 'shown' then status_box:hide() end
        pending_confirms = {}
        active_warp_id = nil
    end, 0)
end

function warp_listener(confirm, player)
    if confirm and player == warp_sender and pending_confirms[current_warp_id] then
        local warp_id = current_warp_id
        local entry = pending_confirms[warp_id]
        entry.received[player] = true
    else
        active_warp_id = make_id()
        pending_confirms = {}
    end
end

windower.register_event('ipc message', function(msg)
    local args = msg:split(' ')
    local cmd = args[1]
    args:remove(1)

    local player = get_player_name()

    if cmd == 'marco' then
        local sender = args[1]
        local id = tonumber(args[2])

        if id then
            if player then
                windower.send_ipc_message('polo '..player..' '..id)
            else
                coroutine.schedule(function()
                    local retry_player = get_player_name()
                    if retry_player then
                        windower.send_ipc_message('polo '..retry_player..' '..id)
                    end
                end, 0.1)
            end
        end

    elseif cmd == 'polo' then
        local name = args[1]
        local id = tonumber(args[2])

        local scan = id and scans[id]
        if scan and name then
            scan.participants[name] = true -- dedup safe
        end
    elseif cmd == 'swfail' then          -- [Draylo] swfail <warp id> <name> <why>
        local warp_id, name = args[1], args[2]
        local entry = pending_confirms[warp_id]
        if entry and name then
            args:remove(1); args:remove(1)
            entry.received[name] = true
            entry.failed[name] = args:concat(' ')
        end
    elseif cmd == 'confirm' then
        local warp_id = args[1]
        local name = args[2]
        local entry = pending_confirms[warp_id]
        if entry and name then
            entry.received[name] = true
        end
    elseif cmd == 'sync_limbus_chests' then
        local chestdata = args[1]
        if chestdata then
            local chest_table = sw_read_table(chestdata)
            local success = chest_table ~= nil
            if success and type(chest_table) == 'table' then
                sync_chest_data(chest_table)
            end
        end
    elseif cmd == 'execute' then
        local warp_id = args[1]
        local target = args[2]
        if player and target == player then
            args:remove(1)
            args:remove(1)
            local msg = args:concat(' ')
            warp_sender = nil
            current_warp_id = warp_id
            -- execute command
            receive_send_all(msg)
        end
    elseif cmd == 'reset' then
        local target = args[1]
        local delayer = args[2]
        if player and target == player then
            reset:schedule(delayer)
        end
    end
end)

-- [Draylo] this window's own character couldn't warp (it sent the group warp)
function sw_mark_fail(name, why)
    local entry = current_warp_id and pending_confirms[current_warp_id]
    if entry and name then
        entry.received[name] = true
        entry.failed[name] = why
    end
end
-- [Draylo] //sw sync: the readout's place and size
function readout_box_values()
    local x, y = status_box:pos()
    return {x = math.floor(x), y = math.floor(y), size = box_size}
end
function readout_box_apply(b)
    if type(b) ~= 'table' then return end
    status_box:pos(tonumber(b.x) or default_pos.x, tonumber(b.y) or default_pos.y)
    box_size = math.max(6, math.min(30, tonumber(b.size) or box_size))
    status_box:size(box_size)
    save_box()
end

-- mountbtn.lua - a mount button beside the small map's plate, right of the zoom one: a click gets you on (or off), a right-click picks
-- which mount, or opens its music in RandomMountPlus. Part of MiniMap.
return function(V, q)
local set, kit = q.set, q.kit
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local IMG = windower.addon_path .. 'img/'
for k, v in pairs({mountbtn = true, mountall = false, mount = '', mountsize = 100}) do q.DEFAULT[k] = v; if set[k] == nil then set[k] = v end end
V.TOGGLE.mountbtn, V.TOGGLE.mountall = 'The mount button', 'Your other characters getting on and off with you'
local function sound(n) pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. n .. '.wav') end
local res = require('resources')
if not V.my_mounts then                            -- the mounts you have: a whistle (or the chocobo licence) for each among your key items
    function V.my_mounts()
        local own, out = {}, {}
        for _, id in ipairs(windower.ffxi.get_key_items and windower.ffxi.get_key_items() or {}) do
            local e = res.key_items and res.key_items[id]
            local n = e and (e.en or e.english)
            if n then own[n:lower()] = true end
        end
        for _, m in pairs(res.mounts or {}) do
            local n = type(m) == 'table' and (m.en or m.english)
            if n and (own['\226\153\170' .. n:lower() .. ' companion'] or n:lower() == 'chocobo' and own['chocobo license']) then out[#out + 1] = n end
        end
        table.sort(out)
        return out
    end
end
local PLUS = windower.addon_path .. '../RandomMountPlus/RandomMountPlus.lua'
local plus                                         -- RandomMountPlus is there
local function has_plus() if plus == nil then local f = io.open(PLUS, 'r'); plus = f and true or false; if f then f:close() end end return plus end
local songs                                        -- does this RandomMountPlus open a mount's music from outside? (2.3.1 on)
local function has_songs()
    if songs == nil then
        local f = io.open(PLUS, 'r')
        songs = f and f:read('*a'):find("cmd == 'songs'", 1, true) and true or false
        if f then f:close() end
    end
    return songs
end
local function number(name)
    for n, m in pairs(res.mounts or {}) do if type(n) == 'number' and (m.en or m.english or ''):lower() == name:lower() then return n end end
end
local function picture(name, size)                 -- its own model; the chocobo's picture while there's none
    local n = name ~= '' and name:lower() ~= 'chocobo' and number(name)
    local p = n and q.PICS.still('x' .. (10000 + n), size)
    return p or IMG .. (size > 24 and 'm_mount.png' or 'm_choc.png'), p and true or false
end
local seen = {}
local function portrait(name)                      -- for the list: from the side, filling its square (RandomMountPlus's pictures, trimmed)
    local k = name:lower():gsub('[^%a]', '')
    if seen[k] == nil then local f = io.open(IMG .. 'mounts/' .. k .. '.png', 'rb'); seen[k] = f and true or false; if f then f:close() end end
    return seen[k] and IMG .. 'mounts/' .. k .. '.png' or (picture(name, 48))
end
local function riding()
    local p = windower.ffxi.get_player()
    return p and (p.status == 5 or p.status == 85) or false
end
local function owned(name) for _, n in ipairs(V.my_mounts()) do if n:lower() == name:lower() then return true end end return false end
local function slash(c) windower.send_command('input ' .. c) end
local function get_on(name)                        -- this character: that one, or any
    if name ~= '' and owned(name) then slash('/mount "' .. name .. '"')
    elseif has_plus() then windower.send_command('rm random here')
    else local l = V.my_mounts(); if #l > 0 then slash('/mount "' .. l[math.random(#l)] .. '"') else q.chat('No mounts found.') end end
end
local function go(on)
    if on then get_on(set.mount) else slash('/dismount') end
    if set.mountall then windower.send_ipc_message(('mmp|mount|%s|%d|%s'):format(on and 'on' or 'off', q.zone_id() or 0, set.mount)) end
end
windower.register_event('ipc message', function(m)
    local how, z, name = m:match('^mmp|mount|(%l+)|(%d+)|([%w%s\'%-]*)$')
    if not how or tonumber(z) ~= q.zone_id() then return end
    if how == 'off' then if riding() then slash('/dismount') end elseif how == 'on' and not riding() then get_on(name) end
end)
local function click() if q.demo() then return end; sound('click'); go(not riding()) end
function V.mount_menu(x, y, page)
    local l, it = V.my_mounts(), {}
    page = page or 1
    if riding() then it[#it + 1] = {'  Get Off', function() go(false) end} end
    it[#it + 1] = {(set.mount == '' and '* ' or '  ') .. 'A Random One Each Time', function() set.mount = ''; q.save(); sound('click'); q.redraw() end, set.mount == '', IMG .. 'm_mount.png'}
    local per = 14
    local pages = max(1, math.ceil(#l / per))
    for i = (page - 1) * per + 1, min(#l, page * per) do
        local n = l[i]
        it[#it + 1] = {(set.mount == n and '* ' or '  ') .. n, function()
            set.mount = n; q.save(); sound('click'); q.redraw()
            if not riding() then go(true) end
        end, set.mount == n, portrait(n)}
    end
    if pages > 1 then it[#it + 1] = {('  More...  (%d of %d)'):format(page, pages), function() V.mount_menu(x, y, page % pages + 1) end} end
    if has_plus() then
        if set.mount ~= '' and has_songs() then it[#it + 1] = {'  Music For ' .. set.mount .. '...', function() windower.send_command('rm songs ' .. set.mount) end, nil, nil, {140, 225, 215}} end
        it[#it + 1] = {'  Open RandomMountPlus', function() windower.send_command('rm setup') end, nil, nil, {140, 225, 215}}
    end
    it[#it + 1] = {(set.mountall and '* ' or '  ') .. 'Everyone Gets On', function() set.mountall = not set.mountall; q.save(); sound(set.mountall and 'click' or 'remove'); V.mount_menu(x, y, page) end, set.mountall}
    it[#it + 1] = {'  Hide This Button', function() set.mountbtn = false; q.save(); sound('remove'); q.redraw(); q.chat('Mount button off. //mmp mountbtn shows it again.') end}
    V.menu_here, V.menu_big = true, true; V.menu_show(it, x, y); V.menu_here, V.menu_big = nil, nil
end
---------------------------------------------------------------- drawing it: after the Sneak and Invisible ones
local off_before, inside = V.side_off, false
local function mine_off(ui) for _, o in ipairs(ui.mount or {}) do kit.off(o) end end
function V.side_off(ui) off_before(ui); if not inside then mine_off(ui) end end
function V.side_all(ui, a)
    inside = true
    local ok, tip = pcall(V.side_draw, ui, a)
    inside = false
    if not ok then tip = nil end
    if not set.mountbtn or not a.plate and not a.zz then mine_off(ui); return tip end
    if not ui.mount then ui.mount = {kit.pic(IMG .. 'glow.png'), kit.pic(IMG .. 'm_mount.png')} end
    local r = max(6, floor(a.r * 1.35 * set.mountsize / 100 + 0.5))
    local geo = q.geo()
    local mid = geo.mx + geo.ms / 2
    local function after(side)                     -- beside the last button on that side of the plate, along the map's edge
        local last = side > 0 and a.zz and {a.zz.x, a.zz.y, a.zz.r} or nil
        for _, b in ipairs(V.side_btns or {}) do if (b.x - mid) * side > 0 then last = {b.x, b.y, b.r - 1} end end
        if set.plateat == 'top' or not (a.plate or last) then return V.side_spots(a.zz and side > 0 and 2 or 1, a, r, 0, side > 0 and 'edger' or 'edgel')[a.zz and side > 0 and 2 or 1] end
        if not last then return {side > 0 and a.plate[3] + r + 2 or a.plate[1] - r - 2, a.cy} end
        return V.edge_next(side, last[1], last[2], last[3], r, a)
    end
    local function free(p)
        if not p or p[1] + r > windower.get_windower_settings().ui_x_res + 2 or p[1] - r < 0 then return false end
        for _, b in ipairs(V.side_btns or {}) do if (b.x - p[1]) ^ 2 + (b.y - p[2]) ^ 2 < (b.r + r - 3) ^ 2 then return false end end
        return true
    end
    local p = after(1)
    if not free(p) then p = after(-1); if not free(p) then mine_off(ui); return tip end end
    local x, y = p[1], p[2]
    local lit, on = (kit.mouse.x - x) ^ 2 + (kit.mouse.y - y) ^ 2 <= (r + 1) ^ 2, riding()
    local M = ui.mount                             -- (just the mount, no ring round it. A soft light behind it while you ride, or point at it)
    if on or lit then kit.tint(M[1], on and 170 or 110, 255, 215, 120); kit.put(M[1], x - r * 1.5, y - r * 1.5, r * 3, r * 3) else kit.off(M[1]) end
    local pic = picture(set.mount, max(26, floor(r * 1.9)))
    local s = floor(r * 1.05 + 0.5)
    kit.skin(M[2], pic); kit.tint(M[2], 255, 255, 255, 255); kit.put(M[2], x - s, y - s, s * 2, s * 2)
    V.side_btns = V.side_btns or {}
    V.side_btns[#V.side_btns + 1] = {x = x, y = y, r = r + 1, fn = click, menu = function(mx, my) V.mount_menu(mx, my) end}
    if lit then
        tip = (on and 'Get Off' or 'Get On: ' .. (set.mount == '' and 'A Random Mount' or set.mount)) .. (set.mountall and '\nAnd Everyone With You' or '') .. (has_plus() and has_songs() and '\nRight-Click: Pick One, Music' or '\nRight-Click: Pick One')
        V.side_lit = r
    end
    return tip
end
end

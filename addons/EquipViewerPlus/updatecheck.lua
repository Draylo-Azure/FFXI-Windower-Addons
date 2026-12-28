--[[
    updatecheck - says in the chat log when newer versions of Draylo's addons are out. For Windower 4.
    Copyright (c) 2026, Draylo. Free to copy into any addon, with this notice.

    What it does, when you log in or load the addon:
      * reads one small text file, updates.txt, from github.com/Draylo-Azure/FFXI-Windower-Addons. Nothing about you or your
        characters is sent, and nothing is downloaded or installed: you get a message, the rest is up to you.
      * the file is read at most once an hour for all these addons and all your game windows together (a copy is kept in the
        PC's temp folder), and bit by bit, so the game doesn't stop for it. No internet: no message.
      * one message for all of them: every addon of Draylo's in your addons folder is looked at, also those that aren't loaded.
        Only its version number is read, as text; nothing in it is run. A folder counts only if this file is in it, so
        someone else's addon with the same name is left alone.
      * each new version is told once, in one game window (the one you're looking at if it can). What was told is kept in
        addons/draylo_updates_seen.txt.

    In game (with the addon's own command):
      updates            look now, for this addon
      updates all        look now, for all of them, with what changed
      updates demo       what the message looks like
      updates off | on   for this addon
      updates offall | onall   for every addon that uses this file
]]
local M = {}
local HOST, FILE = 'raw.githubusercontent.com', '/Draylo-Azure/FFXI-Windower-Addons/main/updates.txt'
local PAGE = 'github.com/Draylo-Azure/FFXI-Windower-Addons'
local HELP = 'Need help? Message Draylo on Discord: @Draylo'      -- under a new version, and under the addon's help
local HEAD = '# Draylo addon updates'            -- the file starts with this; anything else isn't used
local HOUR, SHOWN, LINES = 3600, 3, 8            -- how long a copy is good; the most versions described for one addon; the most addons in one message

local function name() return _addon and _addon.name or 'addon' end
local function command()                         -- the shortest one
    local best = _addon.command
    for _, c in ipairs(_addon.commands or {}) do if not best or #c < #best then best = c end end
    return '//' .. (best or name():lower())
end
local function say(s, color) windower.add_to_chat(color or 207, '[' .. name() .. '] ' .. s) end
local function line(s, color) windower.add_to_chat(color or 207, s) end

---------------------------------------------------------------- small files
local function temp(what)
    local dir = os.getenv('TEMP') or os.getenv('TMP')
    return dir and dir .. '/windower_draylo_' .. what .. '.txt'
end
local function read(p)
    local f = p and io.open(p, 'rb')
    if not f then return nil end
    local s = f:read('*a')
    f:close()
    return s
end
local function write(p, s)
    local f = p and io.open(p, 'wb')
    if not f then return false end
    f:write(s)
    f:close()
    return true
end
local function off_file(all) return windower.addon_path .. (all and '../draylo_updates_off.txt' or 'updates_off.txt') end
local function is_off() return read(off_file(true)) ~= nil or read(off_file()) ~= nil end
local function unique() return tostring(os.time()) .. '_' .. tostring({}):gsub('%W', '') .. '_' .. math.random(1e6) end

---------------------------------------------------------------- versions
-- 1.59.1 against 1.60: number by number, so letters between them don't matter (2.1.0-draylo.3)
function M.newer(a, b)                           -- is a newer than b?
    local x, y = {}, {}
    for n in tostring(a):gmatch('%d+') do x[#x + 1] = tonumber(n) end
    for n in tostring(b):gmatch('%d+') do y[#y + 1] = tonumber(n) end
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p > q end
    end
    return false
end
-- the versions of this addon that are newer than the one that's loaded, newest first
function M.list(text, who, mine)
    local l, on = {}, false
    for line in (text .. '\n'):gmatch('(.-)\r?\n') do
        local part = line:match('^%[(.-)%]%s*$')
        if part then on = part:lower() == who:lower()
        elseif on and line:sub(1, 1) ~= '#' then
            local v, what = line:match('^%s*(%S+)%s*|%s*(.-)%s*$')
            if v and M.newer(v, mine) then
                -- printable letters only: it can only ever show as words
                l[#l + 1] = {v = v:gsub('[^%w%.%-]', ''):sub(1, 24), what = what:gsub('[^\32-\126]', ''):sub(1, 300)}
            end
        end
    end
    table.sort(l, function(a, b) return M.newer(a.v, b.v) end)
    return l
end
-- what kind of update it is, from the words in its lines: "Fixed" and "New" (updates.txt says so to whoever writes them)
function M.kind(l)
    local fix, new
    for _, q in ipairs(l) do
        local w = ' ' .. q.what:lower() .. ' '
        fix = fix or w:find('%Wfixe[ds]%W')
        new = new or q.what:find('%f[%a]New%f[%A]') or w:find('first public version')
    end
    return fix and new and 'new features and bug fixes' or fix and 'bug fixes' or new and 'new features' or 'improvements'
end

---------------------------------------------------------------- all of them: which are in the addons folder, and how old
function M.version_in(n)                         -- the version in an addon's folder. Read as text, never run
    if not n:match('^[%w_%-]+$') then return nil end
    local dir = windower.addon_path .. '../' .. n .. '/'
    if not read(dir .. 'updatecheck.lua') or read(dir .. 'updates_off.txt') then return nil end
    local f = io.open(dir .. n .. '.lua', 'rb')
    local s = f and f:read(60000) or ''
    if f then f:close() end
    return ('\n' .. s):match('\n%s*_addon%.version%s*=%s*[\'"]([^\'"\r\n]+)')
end
function M.folder(text)                          -- {name, version, list of newer ones}, by name; how many are there in all
    local out, count = {}, 0
    for part in ('\n' .. text):gmatch('\n%[(.-)%]') do
        local v = M.version_in(part)
        if v then
            local l = M.list(text, part, v)
            count = count + 1
            if #l > 0 then out[#out + 1] = {n = part, v = v, l = l} end
            coroutine.sleep(0.03)                -- (one file a frame or so)
        end
    end
    table.sort(out, function(a, b) return a.n:lower() < b.n:lower() end)
    return out, count
end

---------------------------------------------------------------- reading the file, a little at a time
local function fetch()
    local ok, socket = pcall(require, 'socket')
    local ok2, ssl = pcall(require, 'ssl')
    if not ok or not ok2 or type(socket) ~= 'table' or type(ssl) ~= 'table' then return nil end
    local till = os.time() + 20
    local function wait() coroutine.sleep(0.1); return os.time() < till end
    local c = socket.tcp()
    if not c then return nil end
    c:settimeout(0)
    local function quit() pcall(function() c:close() end) end
    local done, err = c:connect(HOST, 443)
    if not done and err ~= 'timeout' and not tostring(err):find('progress') then quit(); return nil end
    while not done do                            -- being connected
        local _, w = socket.select(nil, {c}, 0)
        if w and w[1] then done = true elseif not wait() then quit(); return nil end
    end
    local s = ssl.wrap(c, {mode = 'client', protocol = 'any', options = {'all', 'no_sslv2', 'no_sslv3', 'no_tlsv1'}, verify = 'none'})
    if not s then quit(); return nil end
    c = s
    c:settimeout(0)
    if c.sni then c:sni(HOST) end
    while true do
        local good, why = c:dohandshake()
        if good then break end
        if why ~= 'wantread' and why ~= 'wantwrite' and why ~= 'timeout' or not wait() then quit(); return nil end
    end
    local ask, at = 'GET ' .. FILE .. ' HTTP/1.0\r\nHost: ' .. HOST .. '\r\nUser-Agent: Windower addon\r\nConnection: close\r\n\r\n', 1
    while at <= #ask do
        local sent, why, part = c:send(ask, at)
        at = (sent or part or at - 1) + 1
        if not sent and why ~= 'wantread' and why ~= 'wantwrite' and why ~= 'timeout' then quit(); return nil end
        if at <= #ask and not wait() then quit(); return nil end
    end
    local got, ended = '', false
    while true do
        local all, why, part = c:receive(8192)
        got = got .. (all or part or '')
        local head, body = got:match('^(.-)\r\n\r\n(.*)$')
        local long = head and tonumber(head:lower():match('\ncontent%-length:%s*(%d+)'))
        if long and #body >= long or ended or #got > 200000 then      -- all of it is here (or it isn't coming)
            quit()
            if not head or not head:match('^HTTP/%d%.%d 200') or long and #body < long or body:sub(1, #HEAD) ~= HEAD then return nil end
            return body
        end
        if not all then
            if why ~= 'wantread' and why ~= 'wantwrite' and why ~= 'timeout' then ended = why == 'closed' or long ~= nil; if not ended then quit(); return nil end
            elseif not wait() then quit(); return nil end
        end
    end
end

---------------------------------------------------------------- one copy for all addons and all game windows
local function copy()                            -- the text, and how old it is in seconds
    local s = read(temp('updates'))
    local t, text = (s or ''):match('^(%d+)\n(.*)$')
    if not t or text:sub(1, #HEAD) ~= HEAD then return nil end
    local age = os.time() - tonumber(t)
    return text, age >= 0 and age or 1e9
end
local function turn(again)                       -- mine to read it? Only one at a time: renaming fails when the name is taken
    local lock, mine = temp('updates_busy'), temp('updates_' .. unique())
    local t, failed = (read(lock) or ''):match('^(%d+)(.*)$')
    t = tonumber(t)
    if t and math.abs(os.time() - t) < (failed == '' and 25 or again and 0 or 600) then return false, failed ~= '' end      -- someone is at it, or it failed a moment ago
    if t or read(lock) then os.remove(lock) end
    if not write(mine, tostring(os.time())) then return false end
    if os.rename(mine, lock) then return true end
    os.remove(mine)
    return false
end
local function text(again)                       -- inside a coroutine. again: asked by hand, so a copy is good for a minute only
    local good = again and 60 or HOUR
    for _ = 1, 30 do
        local s, age = copy()
        if s and age < good then return s end
        local ours, failed = turn(again)
        if failed then return s end
        if ours then
            local new = fetch()
            if not new then write(temp('updates_busy'), os.time() .. ' failed'); return s end      -- nobody tries again by itself for ten minutes
            local p, tmp = temp('updates'), temp('updates_' .. unique())
            if write(tmp, os.time() .. '\n' .. new) then
                os.remove(p)
                if not os.rename(tmp, p) then os.remove(tmp) end
            end
            os.remove(temp('updates_busy'))
            return new
        end
        coroutine.sleep(1)
    end
    return (copy())
end

---------------------------------------------------------------- what was told already: each version once
local SEEN = windower.addon_path .. '../draylo_updates_seen.txt'
local function seen()
    local t = {}
    for n, v in ((read(SEEN) or '') .. '\n' .. (read(temp('updates_seen')) or '')):gmatch('([%w_%-]+) (%S+)') do
        if not t[n] or M.newer(v, t[n]) then t[n] = v end
    end
    return t
end
local function unseen(all)
    local t, out = seen(), {}
    for _, a in ipairs(all) do if not t[a.n] or M.newer(a.l[1].v, t[a.n]) then out[#out + 1] = a end end
    return out
end
local function remember(all)
    local t, l = seen(), {}
    for _, a in ipairs(all) do t[a.n] = a.l[1].v end
    for n, v in pairs(t) do l[#l + 1] = n .. ' ' .. v end
    table.sort(l)
    local s = table.concat(l, '\n') .. '\n'
    if not write(SEEN, s) then write(temp('updates_seen'), s) end      -- (the addons folder can't be written to)
end
local function claim()                           -- one at a time, of all addons in all game windows: renaming fails when the name is taken
    local lock, mine = temp('updates_telling'), temp('updates_' .. unique())
    if not lock then return true end
    local t = tonumber(read(lock) or '')
    if t and math.abs(os.time() - t) < 25 then return false end
    os.remove(lock)
    if not write(mine, tostring(os.time())) then return true end
    if os.rename(mine, lock) then return true end
    os.remove(mine)
    return false
end

---------------------------------------------------------------- saying it
local function changes(l, most)
    for i = 1, math.min(#l, most) do line('    ' .. l[i].v .. ': ' .. l[i].what) end
    if #l > most then line('    and ' .. #l - most .. ' more before that.') end
end
local function tell(l)                           -- this addon only, asked for
    say('Version ' .. l[1].v .. ' is out (you have ' .. tostring(_addon.version) .. ').', 158)
    changes(l, SHOWN)
    line('  Get it: ' .. PAGE)
    line('  ' .. HELP)
end
local function summary(all, demo)                -- by itself, at login: one line for each addon
    line('[Draylo\'s Addons] ' .. (demo and '(Demo) ' or '') .. (#all == 1 and 'There is an update for ' .. all[1].n .. ':' or 'There are updates for ' .. #all .. ' of your addons:'), 158)
    for i = 1, math.min(#all, LINES) do line('  ' .. all[i].n .. ' ' .. all[i].l[1].v .. ' - ' .. M.kind(all[i].l)) end
    if #all > LINES then line('  and ' .. #all - LINES .. ' more.') end
    line('  What changed: ' .. command() .. ' updates all   (' .. command() .. ' updates offall: don\'t tell me)')
    line('  Get ' .. (#all == 1 and 'it' or 'them') .. ': ' .. PAGE)
    line('  ' .. HELP)
end
local run = 0
local function look(how)                         -- how: nil = by itself, 'own', 'all' or 'demo'
    run = run + 1
    local this = run
    if not how then
        coroutine.sleep(5 + math.random() * 3)
        if this ~= run or is_off() or not windower.ffxi.get_info().logged_in then return end
    end
    local s = text(how ~= nil and how ~= 'demo')
    if this ~= run then return end
    if not s then if how then say('Couldn\'t read the list of updates. Try again later, or see ' .. PAGE, 123) end return end
    if how == 'demo' then
        local l = {}
        for part in ('\n' .. s):gmatch('\n%[(.-)%]') do if #l < 4 and M.version_in(part) then l[#l + 1] = {n = part, l = {M.list(s, part, '0')[1]}} end end
        if #l > 0 then summary(l, true) else say('None of the addons on the list are in your folder.') end
        return
    end
    local all, count = M.folder(s)
    if this ~= run then return end
    if how == 'all' then
        if #all == 0 then say('All ' .. count .. ' of Draylo\'s addons in your folder are up to date.', 158); line('  ' .. HELP); return end
        line('[Draylo\'s Addons] ' .. #all .. ' of ' .. count .. ' have an update:', 158)
        for _, a in ipairs(all) do
            line('  ' .. a.n .. ' ' .. a.l[1].v .. ' (you have ' .. a.v .. ')', 158)
            changes(a.l, #all > 4 and 1 or SHOWN)
        end
        line('  Get them: ' .. PAGE)
        line('  ' .. HELP)
        remember(all)
        return
    end
    if how == 'own' then
        local l, others = M.list(s, name(), _addon.version), 0
        for _, a in ipairs(all) do if a.n:lower() ~= name():lower() then others = others + 1 end end
        if #l > 0 then tell(l) else say('You have the newest version (' .. tostring(_addon.version) .. ').', 158); line('  ' .. HELP) end
        if others > 0 then line('  ' .. others .. (others == 1 and ' other addon has' or ' other addons have') .. ' an update too: ' .. command() .. ' updates all') end
        return
    end
    if #unseen(all) == 0 then return end
    if not windower.has_focus() then coroutine.sleep(4) end
    if this ~= run or not claim() then return end
    local l = unseen(all)                        -- (another one may have told it meanwhile)
    if #l > 0 then remember(l) end
    os.remove(temp('updates_telling') or '')
    if #l > 0 then summary(l) end
end
local function start(how) coroutine.schedule(function() look(how) end, 0.1) end

-- In the addon's command handler, first thing: if updatecheck.command(cmd, arg) then return end
function M.command(cmd, arg)
    if cmd and cmd:lower() == 'help' then coroutine.schedule(function() say(HELP) end, 0.3) end      -- after the addon's own lines
    if not cmd or cmd:lower() ~= 'updates' then return false end
    arg = (arg or ''):lower()
    if arg == 'off' then write(off_file(), 'off'); say('It won\'t tell you about new versions any more. ' .. command() .. ' updates on: again.')
    elseif arg == 'offall' then write(off_file(true), 'off'); say('None of Draylo\'s addons will tell you about new versions any more. ' .. command() .. ' updates onall: again.')
    elseif arg == 'on' or arg == 'onall' then
        os.remove(off_file())
        if arg == 'onall' then os.remove(off_file(true)) end
        say(is_off() and 'It\'s still off for all of them: ' .. command() .. ' updates onall' or 'It tells you when a new version is out.')
    elseif arg == 'all' or arg == 'demo' then start(arg)
    else say('Looking for a new version...'); start('own') end
    return true
end

windower.register_event('load', function() if windower.ffxi.get_info().logged_in then start() end end)
windower.register_event('login', function() start() end)
windower.register_event('logout', function() run = run + 1 end)
return M

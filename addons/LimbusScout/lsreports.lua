-- lsreports.lua - where players have reported this week's ??? on FFXIAH (part of LimbusScout).
--
-- Reads the last two pages of the community threads on ffxiah.com ("Temenos ??? Locations" and
-- "Apollyon ??? Locations") and keeps the reports for your server. Posts there mostly look like
--   Server: Asura / Floor: SE #2 / Location: by the exit
-- and free-form posts are read as well as they can be. Thanks to everyone who posts there.
--
-- Only asks ffxiah.com when you enter Temenos / Apollyon (at most every 20 minutes, only in the window
-- that shows the bar) or when you type //ls reports. Windower waits for the answer, so the game can
-- pause for a moment while it loads.

local M = {}

local THREADS = {
    Temenos  = {id = 58531, slug = 'temenos-locations'},
    Apollyon = {id = 58489, slug = 'apollyon-locations'},
}
local cache = {}            -- zone -> {t = os.time(), list = {...}, err = '...'}
local https_lib

local function get(url)
    if https_lib == nil then
        local ok, h = pcall(require, 'ssl.https')
        https_lib = ok and h or false
    end
    if not https_lib then return nil, 'no HTTPS library' end
    local ltn = require('ltn12')
    local chunks = {}
    https_lib.TIMEOUT = 5
    local ok, _, code = pcall(https_lib.request, {url = url, sink = ltn.sink.table(chunks),
        headers = {['User-Agent'] = 'Mozilla/5.0 (Windower; LimbusScout)', ['Accept'] = 'text/html'}})
    if not ok or code ~= 200 then return nil, 'no answer (' .. tostring(code) .. ')' end
    return table.concat(chunks)
end

local function plain(html)
    local s = html:gsub('<br%s*/?>', '\n'):gsub('<[^>]+>', ''):gsub('\r', '')
    s = s:gsub('&amp;', '&'):gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"'):gsub('&#039;', "'"):gsub('&nbsp;', ' ')
    -- plain printable text only: no control characters, no Windower text codes (${...}, \\cs(...)),
    -- so a post can only ever show as words
    s = s:gsub('[%z\1-\9\11-\31\127]', ''):gsub('%$%{', '$ {'):gsub('\\', '/')
    return s
end

-- which tower / sector and floor a post means: {part = 'north' (as in the bar), floor = 2}
local PARTS = {
    Apollyon = {
        {'north%s*%-?%s*west', 'nw'}, {'south%s*%-?%s*west', 'sw'}, {'north%s*%-?%s*east', 'ne'}, {'south%s*%-?%s*east', 'se'},
        {'%f[%a]nw', 'nw'}, {'%f[%a]sw', 'sw'}, {'%f[%a]ne', 'ne'}, {'%f[%a]se', 'se'},
    },
    Temenos = {
        {'north', 'north'}, {'west', 'west'}, {'east', 'east'}, {'cent', 'central'},
        {'%f[%a]n%f[%A]', 'north'}, {'%f[%a]w%f[%A]', 'west'}, {'%f[%a]e%f[%A]', 'east'}, {'%f[%a]c%f[%A]', 'central'},
        {'%f[%a]n%f[%d]', 'north'}, {'%f[%a]w%f[%d]', 'west'}, {'%f[%a]e%f[%d]', 'east'}, {'%f[%a]c%f[%d]', 'central'},
    },
}
local function floor_of(zone, text)
    local t = text:lower()
    for _, p in ipairs(PARTS[zone]) do
        local a, b = t:find(p[1])
        if a then
            -- after the name: any of  #2  F2  floor 2  $2  -2  (2)
            local rest = t:sub(b + 1, b + 22):gsub('^%W*', ''):gsub('^tower', ''):gsub('^wing', ''):gsub('^%W*', ''):gsub('^floor', ''):gsub('^fl', ''):gsub('^f', ''):gsub('^%W*', '')
            local n = tonumber(rest:match('^(%d)'))
            return p[2], n
        end
    end
    return nil, tonumber(t:match('floor%s*#?%s*(%d)') or t:match('%f[%a]f%s*(%d)'))
end

-- a server named anywhere in a free-form post ("Asura - West F3, ...")
local SERVERS
local function server_in(text)
    if not SERVERS then
        SERVERS = {}
        local ok, res = pcall(require, 'resources')
        if ok and res and res.servers then
            for _, sv in pairs(res.servers) do if sv.en then SERVERS[#SERVERS + 1] = sv.en end end
        end
    end
    local low = text:lower()
    for _, name in ipairs(SERVERS) do
        if low:find('%f[%a]' .. name:lower() .. '%f[%A]') then return name end
    end
end

local function parse(zone, html, out)
    -- one piece per post, from its start to the next one
    local starts = {}
    for pos, id in html:gmatch([[()class=['"]forum%-post['"] data%-post=['"](%d+)]]) do starts[#starts + 1] = {pos, id} end
    for i, st in ipairs(starts) do
        local id = st[2]
        local post = html:sub(st[1], starts[i + 1] and starts[i + 1][1] - 1 or #html)
        local who = post:match([[poster_name_%d+['"]>(%a+)%.]])
        local by = post:match([[poster_name_%d+['"]>.-<a[^>]*>([^<]+)</a>]])
        local date = post:match('(%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d)')
        local body = post:match([[class=['"]forum%-post%-body['"]>(.-)<div style=['"]margin%-bottom]])
                     or post:match([[class=['"]forum%-post%-body['"]>(.-)</div>]])
        if body and date then
            local text = plain(body)
            local server = text:match('[Ss]erver%s*:%s*(%a+)') or who or server_in(text)
            local fl_line = text:match('[Ff]loor%s*:%s*([^\n]+)')
            local part, n = floor_of(zone, fl_line or text)
            local loc = text:match('[Ll]ocation%s*:%s*([^\n]+)')
            if not loc then
                -- free-form: the whole post, without the server / floor lines
                loc = text:gsub('[Ss]erver%s*:[^\n]*', ''):gsub('[Ff]loor%s*:[^\n]*', ''):gsub('%s+', ' ')
            end
            loc = loc:gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ')
            if #loc > 90 then loc = loc:sub(1, 87) .. '...' end
            local y, mo, d, h, mi = date:match('(%d+)%-(%d+)%-(%d+) (%d+):(%d+)')
            local ts = os.time({year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi)})
            if server and (part or n) and server ~= '' then
                out[#out + 1] = {id = tonumber(id), server = server, part = part, floor = n, loc = loc, by = by,
                                 date = date:sub(1, 10), ts = ts}
            end
        end
    end
end

-- read the thread's last two pages again (blocking); returns the cache entry
function M.fetch(zone)
    local th = THREADS[zone]
    if not th then return nil end
    local base = ('https://www.ffxiah.com/forum/topic/%d/%s'):format(th.id, th.slug)
    local first, err = get(base)
    local c = {t = os.time(), list = {}}
    if not first then c.err = err; cache[zone] = c; return c end
    local last = 1
    for n in first:gmatch('/forum/topic/' .. th.id .. '/' .. th.slug:gsub('%-', '%%-') .. '/(%d+)') do
        last = math.max(last, tonumber(n))
    end
    local pages = {}
    if last <= 1 then pages[1] = first
    else
        for p = math.max(1, last - 1), last do
            local body = get(base .. '/' .. p) or ''
            pages[#pages + 1] = body
        end
    end
    c.last = last
    for _, body in ipairs(pages) do parse(zone, body, c.list) end
    table.sort(c.list, function(a, b) return (a.ts or 0) > (b.ts or 0) end)
    if #c.list == 0 then c.err = "couldn't read the reports" end
    cache[zone] = c
    return c
end

-- the cache, read again when older than max_age seconds (nil: never read again here)
function M.get(zone, max_age)
    local c = cache[zone]
    if max_age and (not c or os.time() - c.t > max_age) then c = M.fetch(zone) end
    return c
end

-- reports for one server, newest first, from the last `days` days
function M.for_server(zone, server, days)
    local c = cache[zone]
    if not (c and c.list) then return {} end
    local out, cut = {}, os.time() - (days or 7) * 86400
    for _, r in ipairs(c.list) do
        if r.server:lower() == (server or ''):lower() and (r.ts or 0) >= cut then out[#out + 1] = r end
    end
    return out
end

-- how many different players reported the same floor as r within two days of it
function M.agree(list, r)
    local who, n = {}, 0
    for _, o in ipairs(list) do
        if o.part == r.part and o.floor == r.floor and math.abs((o.ts or 0) - (r.ts or 0)) <= 2 * 86400 then
            local k = (o.by or ('#' .. o.id)):lower()
            if not who[k] then who[k] = true; n = n + 1 end
        end
    end
    return n
end

-- the thread's address (its last page, when known), for opening it to post a report
function M.url(zone)
    local th = THREADS[zone]
    if not th then return nil end
    local c = cache[zone]
    local u = ('https://www.ffxiah.com/forum/topic/%d/%s'):format(th.id, th.slug)
    if c and c.last and c.last > 1 then u = u .. '/' .. c.last end
    return u
end

return M

-- lsreports.lua - where players have reported the ??? on FFXIAH (part of LimbusScout).
--
-- Reads the last page of the community threads on ffxiah.com ("Temenos ??? Locations" and "Apollyon ???
-- Locations") and keeps the reports for your server. Posts there mostly look like
--   Server: Asura / Floor: SE #2 / Location: by the exit
-- and free-form posts are read as well as they can be. Thanks to everyone who posts there.
--
-- (1.31.0) These are the site's classic pages, which it gives to anyone not signed in to the new design.
-- Asked at most every 20 minutes, by one window only, while you're in Temenos / Apollyon and not fighting, or
-- when you type //ls reports. Windower waits for the answer, so the game can pause for a moment.
-- What comes back is only ever read as words: never run, and shown without any codes in it.

local M = {}

local THREADS = {
    Temenos  = {id = 58531, slug = 'temenos-locations', last = 9},
    Apollyon = {id = 58489, slug = 'apollyon-locations', last = 13},
}
local https_lib

function M.get(url)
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
    local s = html:gsub('[\r\n]', ' '):gsub('<br%s*/?>', '\n'):gsub('<[^>]+>', ' ')
    s = s:gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"'):gsub('&#0?39;', "'"):gsub('&nbsp;', ' '):gsub('&amp;', '&')
    -- plain printable text only: no control characters, no Windower text codes
    s = s:gsub('[%z\1-\9\11-\31\127]', ''):gsub('%$%{', '$ {'):gsub('\\', '/')
    return s
end

-- the inside of a <div>, given where its opening tag starts; and where it ends
local function div_inside(html, at)
    local open_end = html:find('>', at, true)
    if not open_end then return '', #html end
    local depth, p = 1, open_end + 1
    while true do
        local a, b, slash = html:find('<(/?)div[^>]*>', p)
        if not a then return html:sub(open_end + 1), #html end
        depth = depth + (slash == '/' and -1 or 1)
        if depth == 0 then return html:sub(open_end + 1, a - 1), b end
        p = b + 1
    end
end
-- without what it quotes from other posts ("SE #3, not SE #4" under a quote is about SE #3)
local function unquoted(body)
    while true do
        local a = body:find('<div class=[\'"]quote[\'"]')
        if not a then return body end
        local _, b = div_inside(body, a)
        body = body:sub(1, a - 1) .. ' ' .. body:sub(b + 1)
    end
end

-- which tower / sector and floor a post means
local PARTS = {
    Apollyon = {
        {'north%s*%-?%s*west', 'nw'}, {'south%s*%-?%s*west', 'sw'}, {'north%s*%-?%s*east', 'ne'}, {'south%s*%-?%s*east', 'se'},
        {'%f[%a]nw%f[%A]', 'nw'}, {'%f[%a]sw%f[%A]', 'sw'}, {'%f[%a]ne%f[%A]', 'ne'}, {'%f[%a]se%f[%A]', 'se'},
    },
    Temenos = {
        {'%f[%a]north%a*', 'north'}, {'%f[%a]west%a*', 'west'}, {'%f[%a]east%a*', 'east'}, {'%f[%a]cent%a*', 'central'},
        {'%f[%a]n%f[%A]', 'north'}, {'%f[%a]w%f[%A]', 'west'}, {'%f[%a]e%f[%A]', 'east'}, {'%f[%a]c%f[%A]', 'central'},
    },
}
local function floor_of(zone, text)
    local t = text:lower()
    local best, part, floor
    for _, p in ipairs(PARTS[zone]) do
        local from = 1
        while true do
            local a, b = t:find(p[1], from)
            if not a then break end
            -- after the name: any of  #2  F2  floor 2  tower 2  -2  (2)
            local rest = t:sub(b + 1, b + 24):gsub('^%W*', ''):gsub('^tower', ''):gsub('^wing', ''):gsub('^%W*', '')
                :gsub('^floor', ''):gsub('^fl', ''):gsub('^f', ''):gsub('^%W*', '')
            local n = tonumber(rest:match('^(%d)%f[%D]'))
            if n and (not best or a < best) then best, part, floor = a, p[2], n end      -- the first place named with its floor
            from = b + 1
        end
    end
    return part, floor
end

-- the site's clock is US Central: a post's time as os.time() counts it (UTC)
function M.utc(y, mo, d, h, mi)
    local yy, mm = mo <= 2 and y - 1 or y, (mo + 9) % 12
    local era = math.floor(yy / 400)
    local yoe = yy - era * 400
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + math.floor((153 * mm + 2) / 5) + d - 1
    local days = era * 146097 + doe - 719468
    local summer = mo >= 4 and mo <= 10                    -- (an hour out for a few days in March and November)
    return days * 86400 + h * 3600 + mi * 60 + (summer and 5 or 6) * 3600
end

function M.parse(zone, html, out)
    local starts = {}
    for pos in html:gmatch([[()class=['"]forum%-post['"] data%-post=['"]%d+]]) do starts[#starts + 1] = pos end
    for i, st in ipairs(starts) do
        local post = html:sub(st, starts[i + 1] and starts[i + 1] - 1 or #html)
        local who = post:match([[poster_name_%d+['"]>(%a+)%.]])
        local y, mo, d, h, mi = post:match('(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d):%d%d')
        local at = post:find([[<div class=['"]forum%-post%-body['"]>]])
        if at and y then
            local text = plain(unquoted((div_inside(post, at))))
            local server = text:match('[Ss]erver%s*:%s*(%a+)') or who
            local fl_line = text:match('[Ff]loor%s*:%s*([^\n]+)')
            local part, floor = floor_of(zone, fl_line or text)
            local loc = text:match('[Ll]ocation%s*:%s*([^\n]+)')
            if not loc and not fl_line then loc = text:gsub('[Ss]erver%s*:[^\n]*', '') end
            loc = (loc or ''):gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')
            local low = text:lower()
            local gone = low:find('no longer', 1, true) or low:find('not there', 1, true) or low:find('%f[%a]gone%f[%A]') or low:find('despawned', 1, true)
            if server and part and floor and not gone then
                out[#out + 1] = {server = server, part = part, floor = floor, loc = loc,
                                 ts = M.utc(tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi))}
            end
        end
    end
end

local function base(th) return ('https://www.ffxiah.com/forum/topic/%d/%s'):format(th.id, th.slug) end
local function newest_page(th, html)
    local last = th.last
    for n in html:gmatch('/forum/topic/' .. th.id .. '/' .. th.slug:gsub('%-', '%%-') .. '/(%d+)') do last = math.max(last, tonumber(n)) end
    return math.min(last, 9999)
end

-- the reports for one server, newest first (blocking: one page, now and then two); page: the last page known
function M.read(zone, server, page)
    local th = THREADS[zone]
    if not th then return nil, 'no thread' end
    th.last = math.max(th.last, tonumber(page) or 0)
    local all, at = {}, th.last
    local html, err = M.get(base(th) .. '/' .. at)
    if not html then return nil, err end
    M.parse(zone, html, all)
    local newest = newest_page(th, html)
    if newest > at then                                    -- the thread has grown a page
        local more = M.get(base(th) .. '/' .. newest)
        if more then th.last = newest; M.parse(zone, more, all) end
    end
    if #all == 0 and not html:find('forum%-post') then return nil, "couldn't read the thread" end
    local out = {}
    for _, r in ipairs(all) do if r.server:lower() == (server or ''):lower() then out[#out + 1] = r end end
    table.sort(out, function(a, b) return a.ts > b.ts end)
    return out, nil, th.last
end

function M.url(zone)
    local th = THREADS[zone]
    return th and (base(th) .. '/' .. th.last) or nil
end

return M

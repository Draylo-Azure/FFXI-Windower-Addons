--[[
    questmarks - which NPCs here have a quest for you. For MiniMap, by Draylo.
    The game sends your quest log when you log in and each time you change areas: which quests you're on, and which you've finished.
    quests.txt says who starts each one. Nothing here is sent or run: both are only read.
]]
local M = {cur = {}, done = {}, known = false}
local LOGS = {[0x50] = {0}, [0x58] = {1}, [0x60] = {2}, [0x68] = {3}, [0x70] = {4}, [0x78] = {5}, [0x80] = {6}, [0x88] = {7}, [0xE0] = {8}, [0xF0] = {9}, [0x100] = {10},
    [0x90] = {0, true}, [0x98] = {1, true}, [0xA0] = {2, true}, [0xA8] = {3, true}, [0xB0] = {4, true}, [0xB8] = {5, true}, [0xC0] = {6, true}, [0xC8] = {7, true}, [0xE8] = {8, true}, [0xF8] = {9, true}, [0x108] = {10, true}}
local DATA = windower.addon_path .. 'data/'
local quests, by_zone, me, save_at
M.mis = {}                                                   -- the mission you're on, by its story's log number
local function file() return DATA .. 'questlog_' .. me .. '.txt' end
local function bit(t, log, n) local d = t[log]; return d and math.floor((d:byte(math.floor(n / 8) + 1) or 0) / 2 ^ (n % 8)) % 2 == 1 or false end
local function load_list()
    quests, by_zone = {}, {}
    local f = io.open(windower.addon_path .. 'quests.txt', 'r')
    if not f then return end
    for l in f:lines() do
        local log, n, title, starts, others, before, level, fame, need, reward = l:gsub('\r$', ''):match('^(%d+)|(%d+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|(%d+)|(%d+)|([^|]*)|([^|]*)$')
        if log then
            local q = {log = tonumber(log), n = tonumber(n), title = title, before = {}, level = tonumber(level), fame = tonumber(fame), need = need, reward = reward}
            for a, b in before:gmatch('(%d+):(%d+)') do q.before[#q.before + 1] = {tonumber(a), tonumber(b)} end
            for k, s in pairs({starts = starts, others = others}) do
                for z, name in s:gmatch('(%d+):([^;]+)') do
                    z = tonumber(z)
                    by_zone[z] = by_zone[z] or {}
                    local t = by_zone[z][name] or {}
                    by_zone[z][name] = t
                    t[#t + 1] = {q = q, starts = k == 'starts'}
                end
            end
            quests[#quests + 1] = q
        end
    end
    f:close()
    f = io.open(windower.addon_path .. 'missions.txt', 'r')
    if not f then return end
    for l in f:lines() do
        local log, n, title, who = l:gsub('\r$', ''):match('^(%d+)|(%d+)|([^|]*)|([^|]*)$')
        if log then
            local q = {log = 'm' .. log, story = tonumber(log), n = tonumber(n), title = title, level = 0, fame = 0, need = '', reward = '', mission = true}
            for z, name in who:gmatch('(%d+):([^;]+)') do
                z = tonumber(z)
                by_zone[z] = by_zone[z] or {}
                by_zone[z][name] = by_zone[z][name] or {}
                table.insert(by_zone[z][name], {q = q})
            end
        end
    end
    f:close()
end
-- where those NPCs stand (questnpcs.txt), for a map: a list of {name, x, y, height}
local stand
function M.places(zone)
    if not stand then
        stand = {}
        local f = io.open(windower.addon_path .. 'questnpcs.txt', 'r')
        if f then
            for l in f:lines() do
                local z, name, x, y, h = l:gsub('\r$', ''):match('^(%d+)|([^|]+)|(-?[%d.]+)|(-?[%d.]+)|(-?[%d.]+)$')
                if z then z = tonumber(z); stand[z] = stand[z] or {}; table.insert(stand[z], {name = name, x = tonumber(x), y = tonumber(y), h = tonumber(h)}) end
            end
            f:close()
        end
    end
    return stand[zone] or {}
end
function M.packet(d)                                         -- 0x056
    if #d < 0x26 then return end
    local port = d:byte(0x25) + d:byte(0x26) * 256
    local function int(at) local a, b, c, e = d:byte(at + 1, at + 4); return a + b * 256 + c * 65536 + e * 16777216 end
    if port == 0xFFFF then                                   -- the missions: your nation's, then each story's
        local nation, small = int(4), int(0x18)
        for i = 0, 2 do M.mis[i] = nil end
        if nation <= 2 then M.mis[nation] = int(8) % 65536 end
        M.mis[3], M.mis[6] = int(0x0C), int(0x10)
        M.mis[9], M.mis[10], M.mis[11] = small % 16, math.floor(small / 16) % 16, math.floor(small / 256) % 16
        M.mis[12], M.mis[13] = int(0x1C), int(0x20)
        M.found, save_at = nil, os.clock() + 3
        return
    elseif port == 0x80 then M.mis[4], M.mis[5] = int(0x18), int(0x1C) end      -- (Aht Urhgan's and the Crystal War's come with Aht Urhgan's quests)
    local k = LOGS[port]
    if not k then return end
    M[k[2] and 'done' or 'cur'][k[1]] = d:sub(5, 36)
    M.known, M.found = true, nil
    save_at = os.clock() + 3
end
function M.start(name)                                       -- another character, or Libra was loaded: what was last seen, until the next area
    me = name
    M.cur, M.done, M.mis, M.known, M.found = {}, {}, {}, false, nil
    local f = me and (io.open(file(), 'r') or io.open(windower.addon_path .. '../Libra/data/questlog_' .. me .. '.txt', 'r'))      -- (none of its own yet: Libra's, if it has one)
    if not f then return end
    for l in f:lines() do
        local story, n = l:match('^mis (%d+) (%d+)')
        if story then M.mis[tonumber(story)] = tonumber(n) end
        local what, log, hex = l:match('^(%l+) (%d+) (%x+)')
        if (what == 'cur' or what == 'done') and #hex == 64 then M[what][tonumber(log)] = hex:gsub('%x%x', function(x) return string.char(tonumber(x, 16)) end); M.known = true end
    end
    f:close()
end
function M.tick(now)
    if not save_at or now < save_at or not me then return end
    save_at = nil
    local f = io.open(file() .. '.tmp', 'w')
    if not f then return end
    for _, what in ipairs({'cur', 'done'}) do for log, d in pairs(M[what]) do f:write(('%s %d %s\n'):format(what, log, (d:gsub('.', function(c) return ('%02x'):format(c:byte()) end)))) end end
    for story, n in pairs(M.mis) do f:write(('mis %d %d\n'):format(story, n)) end
    f:close()
    os.remove(file()); os.rename(file() .. '.tmp', file())
end
-- on it now, as your own quest log shows it. The game leaves most finished quests among the current ones: those don't count, unless it's one
-- you can do again (its name in the game's files begins with a +)
function M.under_way(q)
    if not bit(M.cur, q.log, q.n) then return false end
    if not bit(M.done, q.log, q.n) then return true end
    local d = M.text(q)
    return d and d.title and d.title:sub(1, 1) == '+' or false
end
-- name -> 'mission' (somebody with a part in the one you're on), 'available' or 'underway', and their names, for where you are. no_mis: leave missions out
function M.here(zone, level, no_mis)
    if not quests then load_list() end
    if M.found and M.zone == zone and M.level == level and M.no_mis == no_mis then return M.found end
    local found = {}
    M.found, M.zone, M.level, M.no_mis = found, zone, level, no_mis
    if not M.known and not next(M.mis) then return found end
    for name, l in pairs(by_zone[zone] or {}) do
        local can, on, all, mis = {}, {}, {}, {}
        for _, e in ipairs(l) do
            local q = e.q
            if q.mission then
                if not no_mis and M.mis[q.story] == q.n then mis[#mis + 1] = q.title end
            elseif M.under_way(q) then on[#on + 1] = q.title; all[#all + 1] = {q = q, on = true}
            elseif e.starts and M.cur[q.log] and M.done[q.log] and not bit(M.done, q.log, q.n) and level >= q.level then
                local ok = true
                for _, b in ipairs(q.before) do if not bit(M.done, b[1], b[2]) then ok = false end end
                if ok then can[#can + 1] = q.title .. (q.fame > 1 and ' (Fame ' .. q.fame .. ')' or ''); table.insert(all, 1 + #can - 1, {q = q}) end
            end
        end
        for _, e in ipairs(l) do if e.q.mission and not no_mis and M.mis[e.q.story] == e.q.n then table.insert(all, 1, {q = e.q, mission = true, on = true}) end end
        if #mis > 0 then found[name] = {'mission', mis, all} elseif #can > 0 then found[name] = {'available', can, all} elseif #on > 0 then found[name] = {'underway', on, all} end
    end
    return found
end
-- the game's own words for a quest: who it's for and what it's about. Its files (one for each log) hold 640 bytes a quest, each byte turned over
local FILES = {[0] = 55706, 55707, 55708, 55709, 55710, 55711, 55712, 55722, 55713, 55739, 55740,
    m0 = 55715, m1 = 55716, m2 = 55717, m3 = 55718, m6 = 55719, m4 = 55721, m5 = 55723, m9 = 55735, m10 = 55736, m11 = 55737, m12 = 55738, m13 = 55741}      -- (m: missions)
local books, words = {}, {}
local function int(s, i) local a, b, c, d = s:byte(i, i + 3); return d and a + b * 256 + c * 65536 + d * 16777216 or 0 end
local function turned(s) return (s:gsub('.', function(c) return string.char(255 - c:byte()) end)) end
local function book(log)
    if books[log] ~= nil then return books[log] end
    books[log] = false
    local root, id = tostring(windower.ffxi_path or ''):gsub('[\\/]+$', '') .. '/', FILES[log]
    if not id then return false end
    local function piece(file, at, n) local f = io.open(root .. file, 'rb'); if not f then return '' end f:seek('set', at); local s = f:read(n) or ''; f:close(); return s end
    if piece('VTABLE.DAT', id, 1) ~= '\1' then return false end
    local n = piece('FTABLE.DAT', id * 2, 2)
    if #n < 2 then return false end
    n = n:byte(1) + n:byte(2) * 256
    local f = io.open(('%sROM/%d/%d.DAT'):format(root, math.floor(n / 128), n % 128), 'rb')
    if not f then return false end
    local head = f:read(64) or ''
    local size, count = int(head, 33), int(head, 41)
    -- only if it's just as expected: this kind of file, no list of places, and as long as it says
    if head:sub(1, 5) ~= 'd_msg' or #head < 64 or int(head, 29) ~= 0 or head:byte(11) ~= 1 or size < 64 or size > 8192 or count < 1 or count > 1000 or f:seek('end') < 64 + size * count then f:close(); return false end
    local b = {file = f:seek('set', 64) and ('%sROM/%d/%d.DAT'):format(root, math.floor(n / 128), n % 128), size = size, at = {}}
    for i = 0, count - 1 do
        f:seek('set', 64 + i * size)
        local e = turned(f:read(12) or '')
        if int(e, 1) >= 3 and int(e, 9) == 1 then local at = int(e, 5); f:seek('set', 64 + i * size + at); b.at[int(turned(f:read(4) or ''), 1)] = i end
    end
    f:close()
    books[log] = b
    return b
end
function M.text(q)
    local key = q.log .. ':' .. q.n
    if words[key] ~= nil then return words[key] or nil end
    words[key] = false
    local b = book(q.log)
    local i = b and b.at[q.n]
    local f = i and io.open(b.file, 'rb')
    if not f then return nil end
    f:seek('set', 64 + i * b.size)
    local e = turned(f:read(b.size) or '')
    f:close()
    local function part(k) local at = int(e, 5 + k * 8); return at > 0 and at + 28 < #e and e:sub(at + 29):match('^%Z*') or '' end
    local s = part(2)
    local ok, u = pcall(windower.from_shift_jis, s)
    if ok and type(u) == 'string' then s = u end
    local function flat(t) return t and (t:gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')) or nil end
    s = s:gsub('^Mission Orders:', '')
    local client, about = s:match('^Client:(.-)Summary:(.*)$')
    words[key] = {title = part(1), client = flat(client), summary = flat(about or s)}
    return words[key]
end
return M

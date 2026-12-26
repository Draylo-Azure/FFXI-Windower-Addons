-- monthly.lua - this month's Records of Eminence objective for high-tier mission battlefields, and the gems it wants.
-- Part of PhantomGemPlus (Draylo). It changes with the monthly game update, so it's read from the game's own list on this PC
-- (two files, only read, a little at a time). File layout from Windower's ResourceExtractor, the same as RoePlus's reader.
local M = {}
local SIZE = 0x1400                              -- one entry
local FILES = {'ROM/307/16.DAT', 'ROM/307/24.DAT'}        -- English objectives, English categories
local ROT = {}
for i = 0, 255 do ROT[string.char(i)] = string.char(math.floor(i / 32) + (i % 32) * 8) end
local function rot(s) return (s:gsub('[%z\1-\255]', ROT)) end
local function u32(s, at) local a, b, c, d = s:byte(at + 1, at + 4); return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216 end
local function text(d, at, n)                    -- the n-th string of an entry (counted from 0)
    local count = u32(d, at)
    if n >= count or count > 20 then return '' end
    local off, kind = u32(d, at + 4 + n * 8), u32(d, at + 8 + n * 8)
    if kind ~= 0 or off > SIZE then return '' end
    local from = at + off + 0x1C
    local to = d:find('\0', from + 1, true) or #d + 1
    return (d:sub(from + 1, to - 1):gsub('\129\154', '*'):gsub('[^\n\32-\126]', ''):gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', ''))
end

-- rest(): called now and then, so the game isn't held up. -> {id, name, text, count}, or nil and why
function M.read(base, rest)
    local function open(n) return io.open((base:gsub('[\\/]+$', '')) .. '/' .. FILES[n], 'rb') end
    local g = open(2)
    if not g then return nil, 'files' end
    local want, i = nil, 0
    while not want do                            -- the category that holds this month's four
        g:seek('set', i * SIZE)
        local raw = g:read(0x400)
        if not raw or #raw < 0x400 then break end
        local d = rot(raw)
        if text(d, 0x238, 0):lower() == 'monthly objectives' then
            want = {}
            for k = 0, math.min(u32(d, 4), 28) - 1 do
                local child = u32(d, 8 + k * 20)
                if child >= 0xE000 and child < 0xF200 then want[child - 0xE000] = true end
            end
        end
        i = i + 1
        if rest and i % 32 == 0 then rest() end
    end
    g:close()
    if not want then return nil, 'files' end
    local f = open(1)
    if not f then return nil, 'files' end
    local found
    i = 0
    while not found and next(want) do
        f:seek('set', i * SIZE)
        local h = f:read(2)
        if not h or #h < 2 then break end
        h = rot(h)
        local id = h:byte(1) + h:byte(2) * 256 - 0xE000
        if want[id] then
            want[id] = nil
            f:seek('set', i * SIZE)
            local d = rot(f:read(SIZE) or '')
            local name = text(d, 0x20, 0)
            if name:lower():find('high%-tier') then found = {id = id, name = name, text = text(d, 0x20, 4), count = u32(d, 12)} end
        end
        i = i + 1
        if rest and i % 128 == 0 then rest() end
    end
    f:close()
    if not found then return nil, 'none' end
    return found
end

-- the gems an objective's words mean: the battlefields named after a star. list: gems.lua's
local TRIALS = {'trial by fire', 'trial by ice', 'trial by wind', 'trial by earth', 'trial by lightning', 'trial by water', 'high-tier avatar', 'avatar'}
local function squeeze(s) return (s:lower():gsub('[^%w%*]', '')) end
function M.gems(words, list, last)
    local out, label = {}, nil
    for part in words:gmatch('%*%s*([^%*]+)') do
        local a, b = part:lower():match('^ark angels? (%d)%s*%-%s*(%d)')
        if a then
            for n = tonumber(a), tonumber(b) do for i = 0, last do if list[i][5]:lower() == 'ark angels ' .. n then out[i] = true end end end
            label = label or 'Ark Angels ' .. a .. '-' .. b
        else
            local p, best, len = squeeze(part), nil, 0
            local function try(name, i)
                for _, s in ipairs({squeeze(name), (squeeze(name):gsub('^the', '')), (squeeze(name):gsub('^a', ''))}) do
                    if #s > len and (p:sub(1, #s) == s or p:gsub('^the', ''):sub(1, #s) == s) then best, len = i, #s end
                end
            end
            for i = 0, last do try(list[i][5], i); try(list[i][3], i) end
            for _, t in ipairs(TRIALS) do try(t, 14) end
            if best then out[best] = true; label = label or list[best][3] end
        end
    end
    local l = {}
    for i in pairs(out) do l[#l + 1] = i end
    table.sort(l)
    if #l > 1 and not (label or ''):find('Ark Angels') then label = #l .. ' Battles' end
    return l, label
end
-- this character's list, from what the game sends: 0x111 the objectives that are set (12 bits of number each), 0x112 the
-- completed ones, a bit each, 1024 to a page (for a monthly one: done this month)
local MAX = 30
local on, n, done = nil, 0, {}
function M.heard(id, d)
    if type(d) ~= 'string' then return end
    if id == 0x111 and #d >= 124 then
        on, n = {}, 0
        for i = 0, MAX - 1 do
            local a, b = d:byte(5 + i * 4, 6 + i * 4)
            local o = a + (b % 16) * 256
            if o > 0 then on[o] = true; n = n + 1 end
        end
    elseif id == 0x112 and #d >= 134 then done[d:byte(133) + d:byte(134) * 256] = d:sub(5, 132) end
end
function M.forget() on, n, done = nil, 0, {} end
function M.state(id)                             -- 'on', 'done', 'full', 'off', or nil when the game hasn't said
    local page = done[math.floor(id / 1024)]
    local b = id % 1024
    if page and math.floor(page:byte(1 + math.floor(b / 8)) / 2 ^ (b % 8)) % 2 == 1 then return 'done' end
    if not on then return nil end
    return on[id] and 'on' or n >= MAX and 'full' or 'off'
end
return M

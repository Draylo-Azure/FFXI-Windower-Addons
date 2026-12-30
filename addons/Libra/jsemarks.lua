-- jsemarks.lua - your pieces being upgraded (JSEPlus, //jsep): Libra shows each over the head of the NPC who has it, grey with the time left,
-- in colour with a green edge once it's done. JSEPlus writes the list and the pictures, one of each for every character; here the list is
-- only read as words, a line at a time, and nothing is sent. No JSEPlus, or nothing with an NPC: this does nothing.
local M = {list = {}}
local HOME = windower.addon_path:gsub('\\', '/') .. '../JSEPlus/data/'
local read_at, who, last = -1e9, nil, nil
-- {zone, ready (a time), id (of the NPC, or 0), names, label, wait and done (the pictures)}. Read once a second
function M.read(now, name)
    if not name or not name:match('^%a+$') then M.list, who, last = {}, nil, nil; return M.list end
    if name == who and now - read_at < 1 and now >= read_at then return M.list end
    if name ~= who then last = nil end
    read_at, who = now, name
    local f = io.open(HOME .. 'over_' .. name .. '.txt', 'r')
    local s = f and f:read(8000) or ''
    if f then f:close() end
    if s == last then return M.list end
    last, M.list = s, {}
    for l in s:gmatch('[^\r\n]+') do
        local z, item, ready, id, names, label = l:match('^(%d+)|(%d+)|(%d+)|(%d+)|([^|]+)|([^|]*)$')
        if z and #M.list < 20 then
            local m = {zone = tonumber(z), ready = tonumber(ready), id = tonumber(id), label = label:sub(1, 60), names = {}}
            for n in names:gmatch('[^;]+') do m.names[n] = true end
            local at = HOME .. 'over/' .. name .. '_' .. item
            m.wait, m.done = at .. '_wait.png', at .. '_done.png'
            M.list[#M.list + 1] = m
        end
    end
    table.sort(M.list, function(a, b) return a.ready < b.ready end)
    return M.list
end
-- who has them, among the people Windower knows of here: id of the NPC -> its pieces
function M.find(zone, mobs)
    local out, here = {}, {}
    for _, m in ipairs(M.list) do if m.zone == zone then here[#here + 1] = m end end
    if #here == 0 then return out end
    for _, a in pairs(mobs or {}) do
        if type(a) == 'table' and a.id and a.name and a.valid_target ~= false and (a.id >= 0x01000000) then
            for _, m in ipairs(here) do
                -- (one of many with that name, as the ??? in Ru'Lude Gardens: only that one)
                if m.id > 0 and a.id == m.id or a.name ~= '???' and m.names[a.name] then local t = out[a.id] or {}; out[a.id] = t; t[#t + 1] = m end
            end
        end
    end
    return out
end
-- '1h 05m', '23m', '40s', or nil once it's done
function M.left(m, t)
    local s = m.ready - t
    if s <= 0 then return nil end
    if s < 60 then return ('%ds'):format(s) end
    local n = math.ceil(s / 60)
    return n >= 60 and ('%dh %02dm'):format(math.floor(n / 60), n % 60) or n .. 'm'
end
return M

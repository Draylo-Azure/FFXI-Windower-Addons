-- festmarks.lua - the people and moogles you marked in Festivals (//fest): Libra puts a pin over their heads, MiniMap puts it on the map.
-- The same file in both. Festivals keeps your list in its data folder, one file for each character; it's only read as words here, a line at a
-- time, and nothing is sent. No Festivals, or nothing marked: this does nothing.
local M = {list = {}}
local HOME = windower.addon_path:gsub('\\', '/') .. '../Festivals/'
local read_at, who, last = -1e9, nil, nil
local function plain(s) return ' ' .. s:lower():gsub('[^%w]+', ' ') .. ' ' end
-- your marks: {zone, names, x, y, r, file, icon, label, note}. x and y are missing for those marked wherever they are. Read once a second
function M.read(now, name)
    if not name then M.list, who = {}, nil; return M.list end
    if name == who and now - read_at < 1 and now >= read_at then return M.list end
    read_at, who = now, name
    local f = io.open(HOME .. 'data/marks_' .. name .. '.txt', 'r')
    local s = f and f:read(20000) or ''
    if f then f:close() end
    if s == last then return M.list end
    last, M.list = s, {}
    for l in s:gmatch('[^\r\n]+') do
        local z, names, x, y, r, file, scene, label, note = l:match('^(%d+)|([^|]*)|(%-?[%d.]*)|(%-?[%d.]*)|(%d+)|(%d+)|(%l+)|([^|]*)|([^|]*)$')
        if z and #M.list < 60 then
            local m = {zone = tonumber(z), x = tonumber(x), y = tonumber(y), r = tonumber(r), file = tonumber(file), label = label:sub(1, 60), note = note:sub(1, 90), names = {}, icon = HOME .. 'icons/mark_' .. scene .. '.png'}
            if not m.y then m.x = nil end
            for n in names:gmatch('[^;]+') do m.names[#m.names + 1] = plain(n) end
            if m.x or #m.names > 0 then M.list[#M.list + 1] = m end
        end
    end
    return M.list
end
-- who that is among the people Windower knows of here: {mark = , mob = }, and the marks nobody was found for (no mob).
-- The very same name: wherever they stand, the nearest to the spot. One with the name in it (Moogle): only close to the spot
local ELSE = {}                                          -- moogles who are always about, with a job of their own
for n in ('nomad porter dealer curator statistic explorer pilgrim gobbiebag'):gmatch('%a+') do ELSE[' ' .. n .. ' moogle '] = true end
function M.find(zone, mobs)
    local out, here = {}, {}
    for _, m in ipairs(M.list) do if m.zone == zone or m.zone == 0 then here[#here + 1] = {mark = m} end end
    if #here == 0 then return out end
    local taken = {}
    for _, a in pairs(mobs or {}) do
        if type(a) == 'table' and a.name and a.name ~= '' and a.x and a.id and a.valid_target ~= false and (a.x ~= 0 or a.y ~= 0) then
            local n = plain(a.name)
            for _, h in ipairs(here) do
                local m = h.mark
                for _, w in ipairs(m.names) do
                    local same = n == w and w ~= ' moogle '      -- (there's one on every corner: only the one by the spot)
                    if same or m.x and n:find(w, 1, true) and not (w == ' moogle ' and ELSE[n]) then
                        if not m.x then out[#out + 1] = {mark = m, mob = a}
                        else
                            local d = math.sqrt((a.x - m.x) ^ 2 + (a.y - m.y) ^ 2) + (same and 0 or n == w and 1000 or 2000)
                            if (same or d % 1000 < 45 and d < 2045) and (not h.d or d < h.d) then h.d, h.mob = d, a end
                        end
                    end
                end
            end
        end
    end
    for _, h in ipairs(here) do
        if h.mark.x and not (h.mob and taken[h.mob.id]) then
            if h.mob then taken[h.mob.id] = true end
            out[#out + 1] = {mark = h.mark, mob = h.mob}
        end
    end
    return out
end
return M

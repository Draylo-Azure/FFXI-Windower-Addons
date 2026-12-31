-- Libra: a monster's level and how it would check, for the bars over heads (1.93).
-- The exact level comes from the game: a /check, or Widescan. Until then, the range its kind has in this area
-- (moblevels.txt, from the InfoBar addon's monster list) is used. moblevels.txt is only read as words, never run.
-- How it checks: what /check itself said, when you've checked it; otherwise worked out from its level and yours, by the
-- experience it would give (the game's own rule).
local L = {}
local known, said = {}, {}              -- monster index -> its level / its check, this zone
local zone, list = nil, {}
-- for levels 1-5, 6-10 ... 96-99: how many levels over (or under) you each one starts at: gives any exp, EP, DC, EM, T, VT, IT
local STEP = {{-6,-6,-2,0,1,5,6},{-8,-8,-2,0,1,5,6},{-9,-9,-2,0,1,5,6},{-9,-9,-2,0,1,5,6},{-10,-10,-2,0,1,5,6},{-10,-10,-2,0,1,5,6},
    {-11,-11,-3,0,1,5,5},{-12,-12,-3,0,1,5,5},{-13,-13,-4,0,1,5,5},{-14,-14,-4,0,1,6,6},{-15,-15,-5,0,1,6,7},{-16,-16,-5,0,1,7,8},
    {-17,-17,-6,0,1,7,8},{-18,-18,-6,0,1,7,8},{-20,-20,-7,0,1,7,8},{-43,-21,-7,0,1,8,9},{-43,-21,-7,0,1,8,9},{-43,-21,-7,0,1,8,9},
    {-43,-21,-7,0,1,8,9},{-43,-21,-7,0,1,2,2}}
L.COL = {TW = {165, 165, 170}, IEP = {120, 185, 255}, EP = {95, 170, 255}, DC = {110, 225, 130}, EM = {245, 245, 245},
    T = {255, 225, 90}, VT = {255, 160, 60}, IT = {255, 90, 80}, NM = {235, 120, 255}}
local SAYS = {[64] = 'TW', [65] = 'IEP', [66] = 'EP', [67] = 'DC', [68] = 'EM', [69] = 'T', [70] = 'VT', [71] = 'IT'}

function L.check(mob, you)
    local r = STEP[math.max(1, math.min(20, math.floor((you - 1) / 5) + 1))]
    local d = mob - you
    if d >= r[7] then return 'IT' elseif d >= r[6] then return 'VT' elseif d >= r[5] then return 'T' elseif d >= r[4] then return 'EM'
    elseif d >= r[3] then return 'DC' elseif d >= r[2] then return 'EP' elseif d >= r[1] and mob >= 56 then return 'IEP' end
    return 'TW'
end
function L.clear() known, said = {}, {} end
function L.gone(index) known[index], said[index] = nil, nil end
local function u16(d, i) return d:byte(i) + d:byte(i + 1) * 256 end
function L.on_chunk(id, data)
    if id == 0x0F4 and #data >= 7 then                          -- Widescan: index, then level
        local lv = data:byte(7)
        if lv > 0 and lv < 200 then known[u16(data, 5)] = lv end
    elseif id == 0x029 and #data >= 0x1A then                   -- /check: who, its level, what it said
        local m = u16(data, 0x19) % 32768
        local index = u16(data, 0x17)
        if m >= 170 and m <= 178 then
            local lv, s = u16(data, 0x0D), SAYS[u16(data, 0x11)]
            if lv > 0 and lv < 200 then known[index] = lv end
            if s then said[index] = {s, L.you} end
        elseif m == 249 then said[index] = {'NM'} end           -- impossible to gauge
    elseif id == 0x00E and #data >= 0x1F and math.floor(data:byte(0x0B) / 4) % 2 == 1 and data:byte(0x1F) == 0 then
        L.gone(u16(data, 9))                                    -- dead: the next one there can be another level
    end
end
local function load(name)
    zone, list = name, {}
    local f = io.open(windower.addon_path .. 'moblevels.txt', 'r')
    if not f then return end
    for line in f:lines() do
        local z, rest = line:match('^([^\t]+)\t(.*)$')
        if z == name then
            for n, v in rest:gmatch('([^=;]+)=([^;]+)') do
                local a, b = v:match('^(%d+)%-?(%d*)')
                a = tonumber(a)
                if a then list[n:sub(1, 23)] = {a, tonumber(b) or a} end
            end
            break
        end
    end
    f:close()
end
-- is this name in the zone's list? nil: the zone has none
function L.listed(name, zname)
    zname = (zname or ''):lower()
    if zname ~= zone then load(zname) end
    if next(list) == nil then return nil end
    return list[(name or ''):lower():sub(1, 23)] ~= nil
end
-- what to write for this monster: "EP 4-5", "TW-EP 3-6", "DC 43"; and its colour. nil: nothing known
function L.of(name, index, zname, you)
    L.you = you
    zname = (zname or ''):lower()
    if zname ~= zone then load(zname) end
    local s = said[index]
    if s and s[1] == 'NM' then return 'NM ???', L.COL.NM end
    local lv = known[index]
    if lv then
        local c = s and (s[2] == nil or s[2] == you) and s[1] or L.check(lv, you)
        return c .. ' ' .. lv, L.COL[c]
    end
    local r = list[(name or ''):lower():sub(1, 23)]
    if not r then return nil end
    local a, b = L.check(r[1], you), L.check(r[2], you)
    return (a == b and a or a .. '-' .. b) .. ' ' .. (r[1] == r[2] and r[1] or r[1] .. '-' .. r[2]), L.COL[b]
end
return L

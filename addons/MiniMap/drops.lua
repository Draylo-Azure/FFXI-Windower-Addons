--[[
    drops - what a monster may drop, with the items' pictures, for MiniMap.   by Draylo
    What drops what: loot.lua. The pictures come from your own game files (icon_extractor.lua, by Rubenator) and are kept in data/items.
]]
local D = {}
local DIR = windower.addon_path .. 'data/items/'
local LOOT, names, kept, where = nil, nil, {}, {}
local ICON = nil

local WORDS = {{99.95, 'Always', {255, 255, 255}}, {20, 'Very common', {190, 230, 190}}, {12.5, 'Common', {190, 230, 190}}, {7.5, 'Uncommon', {170, 215, 255}},
    {2.5, 'Rare', {255, 225, 130}}, {0.7, 'Very rare', {255, 190, 100}}, {0, 'Extremely rare', {255, 150, 120}}}
local function load()
    if LOOT == nil then
        local ok, l = pcall(require, 'loot')
        LOOT = ok and type(l) == 'table' and l or false
        names = {}
        if LOOT then for id, n in LOOT.items:gmatch('(%d+)=([^|]*)') do names[tonumber(id)] = n end; LOOT.items = nil end
    end
    return LOOT
end

-- the likeliest first, what can only be stolen last: {id =, name =, p = percent, n = up to this many, steal =, word =, color =}. nil: not known
function D.list(zone, name)
    local key = (zone or 0) .. '|' .. name
    if kept[key] ~= nil then return kept[key] or nil end
    kept[key] = false
    local l = load()
    local z = l and l.zones[zone or 0]
    local i = z and tonumber(z:match(';' .. name:lower():gsub('[^%w]', '') .. '=(%d+);'))
    if not i then return nil end
    local out = {}
    for id, what in l.lists[i]:gmatch('(%d+):([^,]+)') do
        local p, n = what:match('^([%d%.]+)x?(%d*)')
        local e = {id = tonumber(id), name = names[tonumber(id)] or 'Item ' .. id, p = tonumber(p) or 0, n = tonumber(n) or 1, steal = what == 's'}
        if e.steal then e.word, e.color = 'Steal', {215, 180, 255}
        elseif what == 'u' then e.word, e.color = 'Rate not known', {200, 200, 200}
        elseif e.p > 100 then e.word, e.color = ('About %.1f each time'):format(e.p / 100), {255, 255, 255}
        else for _, w in ipairs(WORDS) do if e.p >= w[1] then e.word, e.color = w[2] .. (e.p < 99.95 and ('  %g%%'):format(e.p) or ''), w[3]; break end end end
        out[#out + 1] = e
    end
    kept[key] = #out > 0 and out
    return kept[key] or nil
end

-- an item's picture: its path, or nil (not there yet, or none). Makes one at a time
local last = nil
function D.icon(id, now)
    if where[id] ~= nil then return where[id] or nil end
    local path = DIR .. id .. '.bmp'
    local f = io.open(path, 'rb')
    local size = f and f:seek('end')
    if f then f:close() end
    if size and size > 4000 then where[id] = path; return path end
    if last == now then return nil end
    last = now
    where[id] = false
    pcall(function()
        ICON = ICON or require('icon_extractor')
        for _, d in ipairs({windower.addon_path .. 'data/', DIR}) do if not windower.dir_exists(d) then windower.create_dir(d) end end
        -- several game windows may want the same one at once: each writes its own file, and the first one there wins
        local me = windower.ffxi.get_player()
        local tmp = DIR .. id .. '.' .. (me and me.name or tostring(os.clock())):lower() .. '.tmp'
        ICON.item_by_id_sync(id, tmp)
        if f then os.remove(path) end
        os.rename(tmp, path); os.remove(tmp)
        where[id] = path
    end)
    return where[id] or nil
end
return D

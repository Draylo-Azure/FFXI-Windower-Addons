--[[
    gameicons.lua (BuffBar 1.8.9): real icons for buffs the bundled icon set doesn't have.

    The bundled set (KenshiDRK's icons) ends at buff 639, and some of its entries are the same gold placeholder
    picture, so newer buffs (the Limbus ones, for example) would show that placeholder. For those, the real icon
    is pulled from a status icon file (ROM/119/57.DAT) once, with icon_extractor.lua (Rubenator), and kept in
    icons/game/<where>/<id>.bmp (<where>: game, or the XIPivot pack's name; so restoring a file or changing packs
    never leaves an old copy in the way).

    Where it reads from, first that has real pictures:
      1. the game's own file (it has the newest icons; icon mods are often older and keep the placeholder there),
      2. your XIPivot packs, in XIPivot's own order.
    A file whose pictures are all see-through (BuffBar's HideStatus pack, or a copy of it put into the game
    folder) is skipped, and an icon that comes out empty is never kept.

    It only reads those files. Several game windows can ask for the same icon at once: each writes to its own
    temporary file and only the first one to finish keeps it.
]]

local ok_ext, extractor = pcall(require, 'icon_extractor')

local M = {}

local DIR = windower.addon_path .. 'icons/game/'
local PLACEHOLDER_SIZE = 1753          -- byte size of the bundled set's gold placeholder picture
local MAX_ID = 0x400                   -- the status icon file holds icons 0 .. 1024
local XIP = windower.windower_path .. 'addons/XIPivot/'

local cache, sources = {}, nil
local pcache, psources = {}, nil      -- (BuffBar 1.11.0) Icons From: Your Icon Pack

local function size_of(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local n = f:seek('end')
    f:close()
    return n
end

-- does this status icon file have real pictures? (a few icons' alpha bytes are looked at)
local function dat_has_pictures(path)
    local f = io.open(path, 'rb')
    if not f then return false end
    local found = false
    for _, n in ipairs({1, 10, 40, 100}) do
        if f:seek('set', n * 0x1800 + 0x2BD) then
            local px = f:read(4096) or ''
            for i = 4, #px, 4 do if px:byte(i) ~= 0 then found = true; break end end
        end
        if found then break end
    end
    f:close()
    return found
end

-- is this extracted picture empty (every pixel see-through)?
local function bmp_empty(path)
    local f = io.open(path, 'rb')
    if not f then return true end
    local d = f:read('*a') or ''
    f:close()
    if #d < 4096 then return true end
    local px = d:sub(-4096)
    for i = 4, #px, 4 do if px:byte(i) ~= 0 then return false end end
    return true
end

-- the folders to read ROM/119/57.DAT from, best first
local function find_sources()
    local list = {}
    local game = windower.ffxi_path
    if game and dat_has_pictures(game .. '/ROM/119/57.DAT') then list[#list + 1] = {base = game, tag = 'game'} end
    local f = io.open(XIP .. 'data/settings.xml', 'r')
    local x = f and f:read('*a') or ''
    if f then f:close() end
    local overlays = x:match('<overlays>(.-)</overlays>') or ''
    for name in overlays:gmatch('[^,]+') do
        name = name:match('^%s*(.-)%s*$')
        local base = XIP .. 'data/DATs/' .. name
        if name ~= '' and name:match('^[%w _%-%.]+$') and dat_has_pictures(base .. '/ROM/119/57.DAT') then
            list[#list + 1] = {base = base, tag = 'xip_' .. name:gsub('[^%w]', '_')}
        end
    end
    return list
end

local function extract(id, list)
    if not ok_ext or not extractor.buff_by_id_sync or id > MAX_ID then return nil end
    if not list then sources = sources or find_sources(); list = sources end
    local p = windower.ffxi.get_player()
    local who = (p and p.name or tostring(os.clock())):lower()
    for _, src in ipairs(list) do
        local dir = DIR .. src.tag .. '/'
        local final = dir .. id .. '.bmp'
        if windower.file_exists(final) then
            if not bmp_empty(final) then return final end
            os.remove(final)                              -- an empty one from before: try again
        end
        if not windower.dir_exists(DIR) then windower.create_dir(DIR) end
        if not windower.dir_exists(dir) then windower.create_dir(dir) end
        local tmp = final .. '.' .. who .. '.tmp'
        pcall(extractor.ffxi_path, src.base)
        local ok = pcall(extractor.buff_by_id_sync, id, tmp)
        pcall(extractor.ffxi_path, nil)
        if ok and windower.file_exists(tmp) and not bmp_empty(tmp) then
            if not windower.file_exists(final) then os.rename(tmp, final) end
            os.remove(tmp)
            if windower.file_exists(final) then return final end
        end
        os.remove(tmp)
    end
    return nil
end

-- is the bundled picture at this path missing or the placeholder?
function M.needs_real(path)
    local n = size_of(path)
    return n == nil or n == PLACEHOLDER_SIZE
end

-- the real icon for a buff, or nil
function M.path(id)
    local hit = cache[id]
    if hit ~= nil then return hit or nil end
    local p = extract(id)
    cache[id] = p or false
    return p
end

-- (BuffBar 1.11.0) Icons From: Your Icon Pack. Every icon from your XIPivot packs, in XIPivot's own order (see-through
-- ones like HideStatus skipped), then the game's own file; nil when none of them has it
function M.pack_path(id)
    local hit = pcache[id]
    if hit ~= nil then return hit or nil end
    if not psources then
        local all = find_sources()
        psources = {}
        for _, s in ipairs(all) do if s.tag ~= 'game' then psources[#psources + 1] = s end end
        for _, s in ipairs(all) do if s.tag == 'game' then psources[#psources + 1] = s end end
    end
    local p = extract(id, psources)
    pcache[id] = p or false
    return p
end
-- do any of your XIPivot packs have status icons? (not counting see-through ones)
function M.has_pack()
    for _, s in ipairs(find_sources()) do if s.tag ~= 'game' then return true end end
    return false
end

return M

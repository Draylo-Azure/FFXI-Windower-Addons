--[[
	Buff icon files for XivParty (added by Draylo).

	XivParty's own icon pack (assets/buffIcons/<id>.png) ends at buff 639, and a few of its entries are the same
	gold placeholder picture, so newer buffs (the new Limbus ones, for example) showed that placeholder or nothing.
	For those, the real icon is pulled from your own game files (the status icon DAT, read with icon_extractor.lua)
	once and kept in assets/buffIcons/game/<id>.bmp; after that it loads like any other icon.

	Several game windows can ask for the same icon at once, so each writes to its own temporary file and only
	the first one to finish keeps it.
]]

local ok_ext, icon_extractor = pcall(require, 'icon_extractor')

local buffimages = {}

local GAME_DIR = 'assets/buffIcons/game/'
local PLACEHOLDER_SIZE = 1753          -- byte size of the pack's gold placeholder picture
local MAX_GAME_ID = 0x400              -- the status icon DAT holds icons 0 .. 1024

local cache = {}

local function fileSize(rel)
	local f = io.open(windower.addon_path .. rel, 'rb')
	if not f then return nil end
	local size = f:seek('end')
	f:close()
	return size
end

-- (Dec 21 2026) an extracted picture with every pixel see-through (read from a see-through status icon file,
-- e.g. BuffBar's HideStatus copy put into the game folder) is never kept or used
local function empty(path)
	local f = io.open(path, 'rb')
	if not f then return true end
	local d = f:read('*a') or ''
	f:close()
	if #d < 4096 then return true end
	local px = d:sub(-4096)
	for i = 4, #px, 4 do if px:byte(i) ~= 0 then return false end end
	return true
end

local function extract(id)
	if not ok_ext or not icon_extractor.buff_by_id_sync or id > MAX_GAME_ID then return false end
	local final = windower.addon_path .. GAME_DIR .. id .. '.bmp'
	if windower.file_exists(final) then
		if not empty(final) then return true end
		os.remove(final)
	end
	if not windower.dir_exists(windower.addon_path .. GAME_DIR) then windower.create_dir(windower.addon_path .. GAME_DIR) end
	local p = windower.ffxi.get_player()
	local tmp = final .. '.' .. (p and p.name or tostring(os.clock())):lower() .. '.tmp'
	local ok = pcall(icon_extractor.buff_by_id_sync, id, tmp)
	if not ok or not windower.file_exists(tmp) or empty(tmp) then os.remove(tmp) return false end
	if not windower.file_exists(final) then os.rename(tmp, final) end
	os.remove(tmp)
	return windower.file_exists(final)
end

-- the image path to show for a buff
function buffimages.path(packDir, id)
	local key = packDir .. '|' .. id
	local hit = cache[key]
	if hit then return hit end

	local packFile = packDir .. id .. '.png'
	local size = fileSize(packFile)
	local result = packFile
	if (size == nil or size == PLACEHOLDER_SIZE) and extract(id) then
		result = GAME_DIR .. id .. '.bmp'
	end
	cache[key] = result
	return result
end

return buffimages

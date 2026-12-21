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

-- (draylo.9) Icons From (//xp icons xivparty|pack|own): XivParty's own pack (the default), your icon pack through
-- XIPivot (every icon, in XIPivot's order, see-through ones like HideStatus skipped; then the game's own file),
-- or your own folder, data/icons/<id>.png or .bmp, which updates never touch. A buff the chosen place doesn't have
-- uses XivParty's own picture.
local OWN_DIR = 'data/icons/'
local XIP = windower.windower_path .. 'addons/XIPivot/'

local function hasPictures(path)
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

local packSources = nil
local function findPacks()
	local list = {}
	local f = io.open(XIP .. 'data/settings.xml', 'r')
	local x = f and f:read('*a') or ''
	if f then f:close() end
	for name in (x:match('<overlays>(.-)</overlays>') or ''):gmatch('[^,]+') do
		name = name:match('^%s*(.-)%s*$')
		local base = XIP .. 'data/DATs/' .. name
		if name ~= '' and name:match('^[%w _%-%.]+$') and hasPictures(base .. '/ROM/119/57.DAT') then
			list[#list + 1] = {base = base, dir = 'assets/buffIcons/xip_' .. name:gsub('[^%w]', '_') .. '/'}
		end
	end
	local game = windower.ffxi_path
	if game and hasPictures(game .. '/ROM/119/57.DAT') then list[#list + 1] = {base = game, dir = GAME_DIR} end
	return list
end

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

local function extract(id, src)
	if not ok_ext or not icon_extractor.buff_by_id_sync or id > MAX_GAME_ID then return false end
	local dir = src and src.dir or GAME_DIR
	local final = windower.addon_path .. dir .. id .. '.bmp'
	if windower.file_exists(final) then
		if not empty(final) then return true end
		os.remove(final)
	end
	if not windower.dir_exists(windower.addon_path .. 'assets/buffIcons/') then windower.create_dir(windower.addon_path .. 'assets/buffIcons/') end
	if not windower.dir_exists(windower.addon_path .. dir) then windower.create_dir(windower.addon_path .. dir) end
	local p = windower.ffxi.get_player()
	local tmp = final .. '.' .. (p and p.name or tostring(os.clock())):lower() .. '.tmp'
	if src and icon_extractor.ffxi_path then pcall(icon_extractor.ffxi_path, src.base) end
	local ok = pcall(icon_extractor.buff_by_id_sync, id, tmp)
	if src and icon_extractor.ffxi_path then pcall(icon_extractor.ffxi_path, nil) end
	if not ok or not windower.file_exists(tmp) or empty(tmp) then os.remove(tmp) return false end
	if not windower.file_exists(final) then os.rename(tmp, final) end
	os.remove(tmp)
	return windower.file_exists(final)
end

-- the image path to show for a buff
function buffimages.path(packDir, id)
	local from = Settings and Settings.buffIconSource or 'xivparty'
	local key = from .. '|' .. packDir .. '|' .. id
	local hit = cache[key]
	if hit then return hit end
	if from == 'own' then
		for _, ext in ipairs({'.png', '.bmp'}) do
			local rel = OWN_DIR .. id .. ext
			if windower.file_exists(windower.addon_path .. rel) then cache[key] = rel return rel end
		end
	elseif from == 'pack' then
		packSources = packSources or findPacks()
		for _, src in ipairs(packSources) do
			if extract(id, src) then cache[key] = src.dir .. id .. '.bmp' return cache[key] end
		end
	end

	local packFile = packDir .. id .. '.png'
	local size = fileSize(packFile)
	local result = packFile
	if (size == nil or size == PLACEHOLDER_SIZE) and extract(id) then
		result = GAME_DIR .. id .. '.bmp'
	end
	cache[key] = result
	return result
end

-- (draylo.9) after //xp icons: look the pictures up again
function buffimages.reset()
	cache, packSources = {}, nil
end

-- (draylo.9) any XIPivot pack with status icons? (see-through ones don't count)
function buffimages.hasPack()
	for _, s in ipairs(findPacks()) do if s.dir ~= GAME_DIR then return true end end
	return false
end

return buffimages

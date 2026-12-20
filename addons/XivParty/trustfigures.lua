--[[
	Animated trust figures for XivParty (added by Draylo).

	A trust in the party shows its own figure, moving in its idle pose, instead of a job moogle or helmet: just its
	head and chest, so it reads at the size of the job picture. They are rendered from the game's own models, seen
	from the front (12 idle frames per trust, framed on the head), packed in assets/trustheads.bin.
	Without that file, Hunter's own whole-body frames are used if Hunter is installed; otherwise trusts keep the
	job moogle.

	A frame is unpacked the first time it's needed, into assets/trusts/, and then loads like any other picture.
	Several game windows may want the same frame at once, so each writes its own temporary file and the first one
	to finish keeps it.
]]

local res = require('resources')

local trustfigures = {}

trustfigures.FRAMES = 12
local OWN = windower.addon_path .. 'assets/trustheads.bin'     -- head and chest, keys c<spell>_<frame>
local HUNTER = windower.addon_path .. '../Hunter/'
local BINS = { 'hunter_anims1.bin', 'hunter_anims2.bin', 'hunter_anims3.bin' }   -- whole body, keys i<spell>_<frame>
local PREFIX = 'c'
local OUT_DIR = 'assets/trusts/'

local index                      -- key -> { offset, length, bin }
local function loadIndex()
	index = {}
	local list = {}
	if windower.file_exists(OWN) then
		list, PREFIX = { OWN }, 'c'
	else
		for _, name in ipairs(BINS) do list[#list + 1] = HUNTER .. name end
		PREFIX = 'i'
	end
	for _, bin in ipairs(list) do
		local f = io.open(bin, 'rb')
		if f then
			local n = tonumber((f:read(12) or ''):match('^HICO(%d+)$'))
			local s = n and f:read(n) or ''
			f:close()
			for k, o, l in s:gmatch('([^=;]+)=(%d+):(%d+);') do index[k] = { 12 + n + tonumber(o), tonumber(l), bin } end
		end
	end
end

-- the trust spells, by the game's model number and by the name the party list shows
local byModel, byName
local function loadSpells()
	byModel, byName = {}, {}
	for id, s in pairs(res.spells) do
		if s.type == 'Trust' then
			if s.model then byModel[s.model] = id end
			local pn = (s.party_name or s.en or ''):lower()
			if pn ~= '' then byName[pn] = byName[pn] or {}; table.insert(byName[pn], id) end
		end
	end
end

-- the trust spell behind a party member (model first: it tells Lion from Lion II), or nil
function trustfigures.spellFor(name, model)
	if not byModel then loadSpells() end
	if not index then loadIndex() end
	local id = model and byModel[model]
	if id and index[('%s%d_00'):format(PREFIX, id)] then return id end
	local key = (name or ''):lower()
	for _, cand in ipairs(byName[key] or {}) do
		if index[('%s%d_00'):format(PREFIX, cand)] then return cand end
	end
	-- the party list can use a longer name than Windower's spell list ("BabbanMheillea" for Babban): take the one
	-- trust whose name the party name starts with (at least 5 letters, and only if exactly one fits)
	if #key >= 5 then
		local found
		for pn, ids in pairs(byName) do
			if #pn >= 5 and key:sub(1, #pn) == pn then
				for _, cand in ipairs(ids) do
					if index[('%s%d_00'):format(PREFIX, cand)] then
						if found and found ~= cand then return nil end
						found = cand
					end
				end
			end
		end
		return found
	end
	return nil
end

-- the picture path (relative to XivParty, for uiImage) of idle frame f (0-11) of a trust, unpacking it if needed
local ready = {}
function trustfigures.frame(spellId, f)
	if not index then loadIndex() end
	local key = ('%s%d_%02d'):format(PREFIX, spellId, f)
	if ready[key] ~= nil then return ready[key] or nil end
	local e = index[key]
	if not e then ready[key] = false return nil end

	local rel = OUT_DIR .. key .. '.png'
	local path = windower.addon_path .. rel
	local have = io.open(path, 'rb')
	local same = have and have:seek('end') == e[2]
	if have then have:close() end
	if not same then
		if not windower.dir_exists(windower.addon_path .. OUT_DIR) then windower.create_dir(windower.addon_path .. OUT_DIR) end
		local src = io.open(e[3], 'rb')
		if not src then ready[key] = false return nil end
		src:seek('set', e[1])
		local data = src:read(e[2])
		src:close()
		local p = windower.ffxi.get_player()
		local tmp = path .. '.' .. (p and p.name or tostring(os.clock())):lower() .. '.tmp'
		local o = data and io.open(tmp, 'wb')
		if not o then ready[key] = false return nil end
		o:write(data)
		o:close()
		if have then os.remove(path) end
		if not windower.file_exists(path) then os.rename(tmp, path) end
		os.remove(tmp)
	end
	ready[key] = rel
	return rel
end

return trustfigures

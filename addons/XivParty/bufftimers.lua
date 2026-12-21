--[[
	Buff timers for XivParty (added by Draylo): a small countdown on the buff icons, like the game's own status icons.

	The game only tells each character the time left on its OWN buffs (packet 0x063, order 9). When you multibox,
	every game window runs XivParty, so each one shares its own timers with the others (Windower IPC, same PC):
	that way every boxed character shows real timers on every list. Party members you don't play show no timers.

	//xp timers on|off              show or hide the timers
	//xp timers above|corner        just above each icon, or in its lower right corner
	//xp timers all                 a timer on every buff
	//xp timers only                only on the buffs in your list
	//xp timers add <name or ID>    add a buff (a spell name works too: "Protect V" adds Protect)
	//xp timers remove <name or ID> take one off the list
	//xp timers clear | list        empty the list / show it
]]

local res = require('resources')

local bufftimers = {}

-- data[lowercase character name] = { [buffId] = { endTime, endTime, ... } } (sorted, soonest first)
local data = {}
bufftimers.version = 0          -- goes up whenever any timer data changes, so the icons know to redraw

-- the 0x063 times are 1/60 s ticks from a fixed point, in 32 bits; this turns them into os.time() seconds
local EPOCH = 1009810800 + 572662306
local WRAP = 4294967296 / 60

local function toUnix(raw)
	local t = raw / 60 + EPOCH
	local now = os.time()
	while t < now - 60 do t = t + WRAP end
	while t > now + WRAP - 60 do t = t - WRAP end
	return t
end

local function myName()
	local p = windower.ffxi.get_player()
	return p and p.name and p.name:lower() or nil
end

local function u16(s, at) return s:byte(at) + s:byte(at + 1) * 256 end
local function u32(s, at) return s:byte(at) + s:byte(at + 1) * 256 + s:byte(at + 2) * 65536 + s:byte(at + 3) * 16777216 end

local function encode(t)
	local parts = {}
	for id, ends in pairs(t) do
		for _, e in ipairs(ends) do parts[#parts + 1] = id .. ':' .. math.floor(e) end
	end
	return table.concat(parts, ',')
end

local function decode(s)
	local t = {}
	for id, e in s:gmatch('(%d+):(%d+)') do
		id, e = tonumber(id), tonumber(e)
		t[id] = t[id] or {}
		t[id][#t[id] + 1] = e
	end
	for _, ends in pairs(t) do table.sort(ends) end
	return t
end

local function share()
	local me = myName()
	if me and data[me] then windower.send_ipc_message('xpbt|' .. me .. '|' .. encode(data[me])) end
end

-- own buff timers from the game
windower.register_event('incoming chunk', function(id, original)
	if id ~= 0x063 or #original < 0xC8 then return end
	if u16(original, 5) ~= 9 then return end          -- order 9: buff durations
	local me = myName()
	if not me then return end
	local t = {}
	for i = 0, 31 do
		local buff = u16(original, 0x08 + i * 2 + 1)
		local raw = u32(original, 0x48 + i * 4 + 1)
		if buff ~= 0 and buff ~= 255 and raw > 0 then
			t[buff] = t[buff] or {}
			t[buff][#t[buff] + 1] = toUnix(raw)
		end
	end
	for _, ends in pairs(t) do table.sort(ends) end
	data[me] = t
	bufftimers.version = bufftimers.version + 1
	share()
end)

-- the other game windows' timers
windower.register_event('ipc message', function(msg)
	if msg == 'xpbt?' then share() return end
	local name, body = msg:match('^xpbt|([^|]+)|(.*)$')
	if name then
		data[name] = decode(body)
		bufftimers.version = bufftimers.version + 1
	end
end)

-- just loaded: ask the other windows for theirs
windower.send_ipc_message('xpbt?')
windower.register_event('login', function() windower.send_ipc_message('xpbt?') end)

-- seconds left on the n-th copy of a buff (n counts from the soonest), or nil
function bufftimers.remaining(name, buffId, n)
	local d = name and data[name:lower()]
	local ends = d and d[buffId]
	local e = ends and ends[n or 1]
	if not e then return nil end
	local left = e - os.time()
	-- gone, or one of the game's "no time limit" buffs (draylo.8: up to 6 hours, as in BuffBar, so long ones like a
	-- capacity point bonus show)
	if left <= 0 or left > 6 * 3600 then return nil end
	return left
end

-- which buffs get a timer
local listCache, listSource = {}, nil
function bufftimers.wanted(buffId)
	if Settings.buffTimerMode ~= 'list' then return true end
	if listSource ~= Settings.buffTimerList then
		listSource = Settings.buffTimerList
		listCache = {}
		for part in tostring(listSource or ''):gmatch('%d+') do listCache[tonumber(part)] = true end
	end
	return listCache[buffId] == true
end

-- the text shown, at most three characters so it fits on one icon: 45 (seconds) / 12m / 1h
function bufftimers.format(left)
	left = math.ceil(left)
	if left >= 3600 then return math.min(6, math.floor(left / 3600)) .. 'h' end   -- pictures up to 6h
	-- whole minutes left, rounded DOWN like the game does (4:59 shows 4m, not 5m; rounding up made every timer read a minute long)
	if left >= 60 then return math.min(59, math.floor(left / 60)) .. 'm' end   -- one picture per text in assets/timers
	return tostring(left)
end

-- finds buff IDs by name (buff or spell or ability name) or number
local function findBuffs(text)
	local out, seen = {}, {}
	local function add(id) if id and not seen[id] then seen[id] = true; out[#out + 1] = id end end
	local n = tonumber(text)
	if n then add(n) return out end
	local want = text:lower()
	for id, b in pairs(res.buffs) do if b.en and b.en:lower() == want then add(id) end end
	for _, s in pairs(res.spells) do if s.en and s.en:lower() == want and s.status then add(s.status) end end
	for _, a in pairs(res.job_abilities) do if a.en and a.en:lower() == want and a.status then add(a.status) end end
	return out
end

local function listIds()
	local ids = {}
	for part in tostring(Settings.buffTimerList or ''):gmatch('%d+') do ids[#ids + 1] = tonumber(part) end
	return ids
end

local function setList(ids)
	local parts = {}
	for _, id in ipairs(ids) do parts[#parts + 1] = tostring(id) end
	Settings.buffTimerList = table.concat(parts, ';')
end

local function buffName(id) return res.buffs[id] and res.buffs[id].en or ('#' .. id) end

-- //xp timers ...; returns true when the party list needs rebuilding (timers turned on or off)
function bufftimers.command(args)
	local sub = args[2] and args[2]:lower() or ''
	local rest = {}
	for i = 3, #args do rest[#rest + 1] = args[i] end
	local what = table.concat(rest, ' ')

	if sub == 'on' or sub == 'off' or sub == '' then
		local on = (sub == 'on') or (sub == '' and not Settings.buffTimers)
		Settings.buffTimers = on
		Settings:save()
		log('Buff timers: ' .. (on and 'on' or 'off') .. (on and (' (' .. (Settings.buffTimerMode == 'list' and 'only the buffs in your list' or 'every buff') .. ')') or ''))
		return true
	elseif sub == 'above' or sub == 'corner' then
		Settings.buffTimerPos = sub
		Settings:save()
		log('Buff timers: ' .. (sub == 'above' and 'above each icon' or "in each icon's lower right corner"))
		return true
	elseif sub == 'all' then
		Settings.buffTimerMode = 'all'
		Settings:save()
		log('Buff timers on every buff')
	elseif sub == 'only' then
		Settings.buffTimerMode = 'list'
		Settings:save()
		log('Buff timers only on the buffs in your list (//xp timers add <name>)')
	elseif sub == 'add' or sub == 'remove' then
		local found = findBuffs(what)
		if #found == 0 then log('No buff or spell called "' .. what .. '"') return false end
		local ids, has = listIds(), {}
		for _, id in ipairs(ids) do has[id] = true end
		local names = {}
		for _, id in ipairs(found) do
			names[#names + 1] = buffName(id)
			if sub == 'add' and not has[id] then ids[#ids + 1] = id; has[id] = true end
		end
		if sub == 'remove' then
			local keep = {}
			for _, id in ipairs(ids) do
				local drop = false
				for _, f in ipairs(found) do if f == id then drop = true end end
				if not drop then keep[#keep + 1] = id end
			end
			ids = keep
		end
		setList(ids)
		if sub == 'add' then Settings.buffTimerMode = 'list' end
		Settings:save()
		log((sub == 'add' and 'Timer list + ' or 'Timer list - ') .. table.concat(names, ', ') ..
			(sub == 'add' and ' (showing only the list now; //xp timers all for every buff)' or ''))
	elseif sub == 'clear' then
		Settings.buffTimerList = ''
		Settings:save()
		log('Timer list cleared')
	elseif sub == 'list' then
		local names = {}
		for _, id in ipairs(listIds()) do names[#names + 1] = buffName(id) .. ' (' .. id .. ')' end
		log('Timers: ' .. (Settings.buffTimers and 'on' or 'off') .. ', ' .. (Settings.buffTimerMode == 'list' and 'only the list' or 'every buff') ..
			'. List: ' .. (#names > 0 and table.concat(names, ', ') or '(empty)'))
	elseif sub == 'debug' then
		local me = myName()
		local d = me and data[me]
		local out = {}
		for id, ends in pairs(d or {}) do out[#out + 1] = buffName(id) .. ' ' .. math.floor(ends[1] - os.time()) .. 's' end
		log('Own timers: ' .. (#out > 0 and table.concat(out, ', ') or 'none yet (they arrive when a buff changes)'))
	else
		log('Usage: //xp timers on|off | above | corner | all | only | add <name> | remove <name> | clear | list')
	end
	return false
end

return bufftimers

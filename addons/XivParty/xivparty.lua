--[[
	Copyright © 2023, Tylas
	All rights reserved.

	Redistribution and use in source and binary forms, with or without
	modification, are permitted provided that the following conditions are met:

		* Redistributions of source code must retain the above copyright
		  notice, this list of conditions and the following disclaimer.
		* Redistributions in binary form must reproduce the above copyright
		  notice, this list of conditions and the following disclaimer in the
		  documentation and/or other materials provided with the distribution.
		* Neither the name of XivParty nor the
		  names of its contributors may be used to endorse or promote products
		  derived from this software without specific prior written permission.

	THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
	ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
	WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
	DISCLAIMED. IN NO EVENT SHALL <your name> BE LIABLE FOR ANY
	DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
	(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
	LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
	ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
	(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
	SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
]]

_addon.name = 'XivParty'
_addon.author = 'Tylas'
_addon.version = '2.1.0-draylo.21' -- XivParty 2.1.0 by Tylas, with Draylo's changes
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off xivparty: Windower draws them)
XP_FRONT = (function() local E = package.loaded.easel; return type(E) == 'table' and E.layer and E.layer() or nil end)()      -- (what's made with it lies over the rest: the Settings window; nil when Windower draws)
AWAY = (function() local ok, m = pcall(require, 'away'); return ok and type(m) == 'table' and m.skip or function() return false end end)()      -- (draws less while this window isn't in focus)
_addon.commands = {'xp', 'xivparty'}
-- Windower grows its room for text in steps, for every addon together, and the screen flashes for a frame when it does.
-- So hidden spare texts are made when the addon loads (when a reload flashes anyway), as many as this character's
-- busiest moment needed last time, and every text made later lets one spare go first: windows opening later fit in
-- the room already there instead of growing it. (The number is kept per character in data/textpeak_<name>.txt.)
do
    local T_ = require('texts')
    local real_new, real_destroy = T_.new, T_.destroy
    local live, peak, saved, spare, me_ = 0, 0, 0, {}, nil
    local DIR = windower.addon_path .. 'data/'
    local function path() return me_ and (DIR .. 'textpeak_' .. me_ .. '.txt') end
    local function fill()
        local p = windower.ffxi.get_player()
        if not p or me_ == p.name then return end
        me_ = p.name
        local h = io.open(path(), 'r')
        local n = h and tonumber(h:read('*l')) or 250
        if h then h:close() end
        saved = n
        n = math.min(400, math.max(0, n - live))
        for i = #spare + 1, n do
            local o = real_new('', {pos = {x = -6000, y = -6000}, text = {size = 1, alpha = 0}, bg = {visible = false, alpha = 0}, flags = {draggable = false}})
            o:hide(); spare[i] = o
        end
    end
    local function keep()
        if not me_ or peak <= saved then return end
        if not windower.dir_exists(DIR) then windower.create_dir(DIR) end
        local h = io.open(path(), 'w')
        if h then h:write(tostring(peak)); h:close(); saved = peak end
    end
    T_.new = function(...)
        local o = table.remove(spare)
        if o then real_destroy(o) end
        live = live + 1
        if live > peak then peak = live end
        return real_new(...)
    end
    T_.destroy = function(t) live = live - 1; return real_destroy(t) end
    fill()
    local last = os.clock()
    windower.register_event('login', function() coroutine.schedule(fill, 1) end)
    windower.register_event('logout', function() keep(); me_, peak = nil, live end)
    windower.register_event('unload', keep)
    windower.register_event('prerender', function()
        local now = os.clock()
        if now - last > 30 then last = now; keep() end
    end)
end

require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)

-- windower library imports
local packets = require('packets')
local socket = require('socket')
local res = require('resources')
require('logger')
require('strings')
require('lists')
require('tables')

-- imports
local const = require('const')
local utils = require('utils')
local uiView = require('uiView')
local model = require('model').new()
local settings = require('settings')

-- local and global variables
local isInitialized = false
local isZoning = false
local lastFrameTimeMsec = 0

local view = nil
Settings = nil

local setupModel = nil
local previewMode = 'off' -- (draylo.12) 'off' | 'setup' | 'showcase', for the Settings window
local isSetupEnabled = false

math.randomseed(os.time())

-- debugging

RefCountImage = 0
RefCountText = 0

-- initialization / events

local function init()
	if not isInitialized then
		Settings = settings.new(model)
		Settings:load()
		-- (draylo.13) distance numbers are on by default now: switched on once for characters that had them off
		-- (unless they chose the near / far markers); //xp range off still hides them for good
		if not Settings.rangeNumDefault then
			if (tonumber(Settings.rangeIndicator) or 0) == 0 then Settings.rangeNumeric = true end
			Settings.rangeNumDefault = true
			Settings:save()
		end
		view = uiView.new(model) -- depends on settings, always create view after loading settings
		isInitialized = true
	end
end

local function dispose()
	if isInitialized then
		require('xpmenu').close() -- (draylo.12) the Settings window goes with the settings it shows
		if view then
			view:dispose()
		end
		view = nil
		Settings = nil
		isInitialized = false
	end
end

-- party buffs (Credit: Kenshi, PartyBuffs). 'only': ids to take, for a packet from before this addon was loaded
local function takePartyBuffs(data, only)
	for k = 0, 4 do
		if #data < k*48+5+47 then break end
		local playerId = data:unpack('I', k*48+5)

		if playerId ~= 0 and (not only or only[playerId]) then -- NOTE: main player buffs are not available here
			local buffsList = {}

			for i = 1, const.maxBuffs do -- starting at 1 to match the offset in windower.ffxi.get_player().buffs
				local buff = data:byte(k*48+5+16+i-1) + 256*( math.floor( data:byte(k*48+5+8+ math.floor((i-1)/4)) / 4^((i-1)%4) )%4) -- Credit: Byrth, GearSwap

				if buff == 255 then -- empty buff
					buff = nil
				end
				buffsList[i] = buff
			end

			local foundPlayer = model:getPlayer(nil, playerId, 'buffs')
			foundPlayer:updateBuffs(buffsList)
			utils:log('Updated buffs for player with ID ' .. tostring(playerId), 1)
		end
	end
end

-- the game only sends party buffs when they change, so after a reload they stayed empty until then (Draylo): the last
-- ones it sent are read again, for whoever is in the party now
local function restorePartyBuffs()
	local data = windower.packets.last_incoming(0x076)
	if not data then return end
	local party, ids = windower.ffxi.get_party() or {}, {}
	for i = 1, 5 do
		local m = party['p' .. i]
		if m and m.mob and m.mob.id then ids[m.mob.id] = true end
	end
	takePartyBuffs(data, ids)
end

windower.register_event('load', function()
	-- settings must only be loaded when logged in, as they are separate for every character
	if windower.ffxi.get_info().logged_in then
		init()
		restorePartyBuffs()
	end
end)

windower.register_event('login', function()
	init()
end)

windower.register_event('logout', function()
	dispose()
end)

windower.register_event('status change', function(status)
	if isInitialized then
		view:visible(not Settings.hideCutscene or status ~= 4, const.visCutscene) -- hide UI during cutscenes
	end
end)

local function isSolo()
	return windower.ffxi.get_party().party1_leader == nil
end

-- per frame updating

windower.register_event('prerender', function()
	if isZoning or not isInitialized then return end
	if AWAY('list', 0.3) then return end

	local timeMsec = socket.gettime() * 1000
	if timeMsec - lastFrameTimeMsec < Settings.updateIntervalMsec then return end
	lastFrameTimeMsec = timeMsec

	Settings:update()
	model:updatePlayers()

	view:visible(isSetupEnabled or not Settings.hideSolo or not isSolo(), const.visSolo)
	view:update()
end)

-- party actions (what each member is casting / using), shown above the MP bar
local partyActions = require('partyactions')

windower.register_event('action', function(act)
	if not isInitialized then return end
	partyActions.handle(act, model)
end)

-- packets

windower.register_event('incoming chunk',function(id,original,modified,injected,blocked)
	if id == 0xC8 then -- alliance update
		local packet = packets.parse('incoming', original)
		if packet then
			for i = 1, 18 do
				local playerId = packet['ID ' .. tostring(i)]
				local flags = packet['Flags ' .. tostring(i)]
				if flags and playerId and playerId > 0 then
					local foundPlayer = model:getPlayer(nil, playerId, 'alliance')
					foundPlayer:updateLeaderFromFlags(flags)
				end
			end
		end
	end

	if id == 0xDF then -- char update
		local packet = packets.parse('incoming', original)
		if packet then
			local playerId = packet['ID']
			if playerId and playerId > 0 then
				utils:log('PACKET: Char update for player ID: '..playerId, 0)

				local foundPlayer = model:getPlayer(nil, playerId, 'char')
				foundPlayer:updateJobFromPacket(packet)
			else
				utils:log('Char update: ID not found.', 1)
			end
		end
	end

	if id == 0xDD then -- party member update
		local packet = packets.parse('incoming', original)
		if packet then
			local name = packet['Name']
			local playerId = packet['ID']
			if name and playerId and playerId > 0 then
				utils:log('PACKET: Party member update for '..name, 0)

				local foundPlayer = model:getPlayer(name, playerId, 'party')
				foundPlayer:updateJobFromPacket(packet)
			else
				utils:log('Party update: name and/or ID not found.', 1)
			end
		end
	end

	if id == 0x076 then -- party buffs
		takePartyBuffs(original)
	end

	if id == 0xB then -- zoning, also happens on log out
		utils:log('Zoning...')
		isZoning = true
		model:clear() -- clear model only when zoning, this allows reloading the UI (for layout changes, etc) without losing party data
		if isInitialized then
			view:hide(const.visZoning)
		end
	elseif id == 0xA and isZoning then -- also happens on login
		utils:log('Zoning done.')
		isZoning = false
		coroutine.schedule(function()
			if isInitialized then
				view:show(const.visZoning)
			end
		end, 3) -- delay showing UI for 3 sec to hide pre-zoning party lists
	end
end)

-- commands / help

local function showHelp()
	log('Commands: //xivparty or //xp')
	log('sync - copies this character\'s whole party list look to your other characters (their XivParty must be loaded)')
	log('menu - opens the Settings window: bar sizes, text sizes, compact mode, theme and more, picked from lists')
	log('under distance|job|none - what shows under the job picture on the ffxi2 layout')
	log('compact on|off - HP, MP and TP stacked under each name instead of side by side, for a narrower list')
	log('look <setting> <value> | reset - the window\'s sizes typed: barwidth, barheight, barspace, valuesize, namesize, namechars, jobsize, actionsize, rowextra, iconscale, buffsize')
	log('filter - hides specified buffs in party list. Use command \"buffs\" to find out IDs.')
	log('   add <ID> - adds filter for a buff (e.g. //xp filter add 123)')
	log('   remove <ID> - removes filter for a buff')
	log('   clear - removes all filters')
	log('   list - shows list of currently set filters')
	log('   mode - switches between blacklist and whitelist mode (both use same filter list)')
	log('buffs <name> - shows list of currently active buffs and their IDs for a party member')
	log('range - display party member distances as icons or numeric values')
	log('   <near> <far> - shows a marker for each party member closer than the set distances (off or 0 to disable)')
	log('   num - numeric display mode, disables near/far markers.')
	log('   size <4-16> - shows the distance numbers at this size (size default = the layout\'s own)')
	log('customOrder - toggles custom buff order (customize in bufforder.lua)')
	log('hideSolo - hides the UI while solo')
	log('hideAlliance - hides alliance party lists')
	log('hideCutscene - hides the UI during cutscenes')
	log('mouseTargeting - toggles targeting party members using the mouse')
	log('trusts - toggles trusts\' own animated figures (needs Hunter\'s files) instead of job moogles')
	log('portraits big|small - big framed portraits in a party, in place of the small job pictures')
	log('release trusts - releases all your trusts (release <name> for just one, e.g. release babban)')
	log('moogles - toggles the animated moogles in AF1 hats as job icons (off = AF helmets)')
	log('anon - shows party names as Player1, Player2 ... for videos and screenshots (until the addon reloads)')
	log('solid - toggles a solid background box that can cover the game\'s own party list')
	log('cover - solid box on, buffs on the left, list snapped over the game\'s party list (lower right)')
	log('solo on|off - when you are on your own: a taller box with a bigger job picture and your target\'s name and HP')
	log('cover target on|off|<height> - the box also hides the game\'s target box while you have a target')
	log('theme <name> | next | prev - colour of the solid box (same themes as your other addons)')
	log('jobpictures moogles|helmets|own|framed - the job pictures; own: yours, from data/jobicons (WAR.png, MNK.png...), framed: those with the coloured box')
	log('icons xivparty|pack|own - where the buff pictures come from: XivParty\'s own, your XIPivot icon pack, or your own folder (data/icons, never touched by updates)')
	log('timers on|off | above | corner | all | only | add <name> | remove <name> | clear | list - countdowns on the buff icons (all buffs, or only the ones you pick)')
	log('buffbox - toggles a see-through box round each member\'s buff icons; buffbox <0-100> sets its opacity; buffbox attach joins it onto the solid box; buffbox theme <name>|next|prev|same gives it its own colours')
	log('buffs left | right - buff icons left of the job picture (growing leftwards) or right (original)')
	log('swapSingleAlliance - shows single alliance in the 2nd alliance list')
	log('alignBottom - expands the party list from bottom to top')
	log('showEmptyRows on|off|party - show empty rows in partially filled parties (party = only in a party, one row while solo)')
	log('leaderGlow pulse|steady|off - the gold border round the party leader\'s job picture')
	log('job - toggles job specific settings for current job')
	log('setup - move the UI using drag and drop, hold CTRL for grid snap, mouse wheel to scale the UI')
	log('layout <file> - loads a UI layout file')
end

local function handleCommand(currentValue, argsString, text, option1String, option1Value, option2String, option2Value, isNowText)
	local setValue
	if not isNowText then
		isNowText = 'is now'
	end

	if argsString and string.lower(argsString) == option1String then
		setValue = option1Value
	elseif argsString and string.lower(argsString) == option2String then
		setValue = option2Value
	elseif not argsString or argsString == '' then
		if currentValue == option1Value then
			setValue = option2Value
		else
			setValue = option1Value
		end
	else
		error('Unknown parameter \'' .. argsString .. '\'.')
		return currentValue
	end

	local setString = option1String
	if setValue == option2Value then
		setString = option2String
	end
	log(text .. ' ' .. isNowText .. ' ' .. setString .. '.')

	return setValue
end

local function handleCommandOnOff(currentValue, argsString, text, plural)
	local isNowText = nil
	if plural then
		isNowText = 'are now'
	end
	return handleCommand(currentValue, argsString, text, 'on', true, 'off', false, isNowText)
end

local function handlePartySettingsOnOff(settingsName, argsString1, argsString2, text)
	local partyIndex = tonumber(argsString1)
	if partyIndex ~= nil then
		if partyIndex < 0 or partyIndex > 2 then
			error('Invalid party index \'' .. argsString1 .. '\'. Valid values are 0 (main party), 1 (alliance 1), 2 (alliance 2).')
		else
			local partySettings = Settings:getPartySettings(partyIndex)
			local ret = handleCommandOnOff(partySettings[settingsName], argsString2, text .. ' (' .. Settings:partyIndexToName(partyIndex) .. ')')
			partySettings[settingsName] = ret
			Settings:save()
		end
	else
		local ret = handleCommandOnOff(Settings.party[settingsName], argsString1, text)
		for i = 0, 2 do
			Settings:getPartySettings(i)[settingsName] = ret
		end
		Settings:save()
	end
end

local function checkBuff(buffId)
	if buffId and res.buffs[buffId] then
		return true
	elseif not buffId then
		error('Invalid buff ID.')
	else
		error('Buff with ID ' .. buffId .. ' not found.')
	end

	return false
end

local function getBuffText(buffId)
	local buffData = res.buffs[buffId]
	if buffData then
		return buffData.en .. ' (' .. buffData.id .. ')'
	else
		return tostring(buffId)
	end
end

local function getRange(arg)
	if not arg then return nil end

	local range = string.lower(arg)
	if range == 'off' then
		range = 0
	else
		range = tonumber(range)
	end

	if not range then
		error('Invalid range \'' .. arg .. '\'.')
	end

	return range
end

local function setSetupEnabled(enabled)
	isSetupEnabled = enabled

	if not setupModel then
		setupModel = model.new()
		setupModel:createSetupData()
	end

	view:setModel(isSetupEnabled and setupModel or model) -- lua style ternary operator
	view:setUiLocked(not isSetupEnabled)
	if not isSetupEnabled then previewMode = 'off' elseif previewMode == 'off' then previewMode = 'setup' end
end

-- (draylo.12) the Settings window (//xp menu): what it needs from here
local menu = require('xpmenu')
-- a burst of quick changes (picking one setting after another) makes the list again once, a moment after the last
-- one, instead of tearing down and making every text and picture again for each change
local reloadToken = 0
local function reloadSoon()
	reloadToken = reloadToken + 1
	local mine = reloadToken
	coroutine.schedule(function()
		if mine == reloadToken and view and Settings then view:reload() end
	end, 0.25)
end
menu.ctx = {
	reload = reloadSoon,
	previewMode = function() return isSetupEnabled and previewMode or 'off' end,
	preview = function(mode)
		if mode == 'off' then
			if isSetupEnabled then setSetupEnabled(false) end
		elseif mode == 'showcase' then
			setupModel = model.new()
			setupModel:createShowcaseData()
			setSetupEnabled(true)
			previewMode = 'showcase'
			setupModel = nil -- next //xp setup builds the normal preview again
		else
			if isSetupEnabled then setSetupEnabled(false) end
			setupModel = nil
			setSetupEnabled(true)
			previewMode = 'setup'
		end
	end,
}

-- (draylo.12) //xp look <setting> <value> | reset: the Settings window's sizes, typed
local LOOK_NAMES = {
	barwidth = 'lookBarWidth', barlength = 'lookBarWidth', barheight = 'lookBarHeight', barthickness = 'lookBarHeight',
	barspace = 'lookBarSpace', valuesize = 'lookValueSize', numbersize = 'lookValueSize', namesize = 'lookNameSize',
	namechars = 'lookNameChars', namelength = 'lookNameChars', jobsize = 'lookJobSize', actionsize = 'lookActionSize',
	rowextra = 'lookRowExtra', rowheight = 'lookRowExtra', iconscale = 'lookIconScale', jobpicture = 'lookIconScale',
	buffsize = 'lookBuffSize',
}
local LOOK_RANGE = {
	lookBarWidth = {30, 300}, lookBarHeight = {30, 400}, lookBarSpace = {-40, 80}, lookValueSize = {0, 30},
	lookNameSize = {0, 30}, lookNameChars = {0, 40}, lookJobSize = {0, 20}, lookActionSize = {0, 24},
	lookRowExtra = {-20, 80}, lookIconScale = {40, 250}, lookBuffSize = {0, 48},
}
local function lookCommand(args)
	local look = require('look')
	local name = args[2] and args[2]:lower() or ''
	if name == 'reset' then
		for k, v in pairs(look.DEFAULTS) do Settings[k] = v end
		Settings:save(); view:reload(); menu.refresh()
		log('Look: every size back to the layout\'s own, compact mode off.')
		return
	end
	local key = LOOK_NAMES[name]
	local n = tonumber(args[3])
	if not key or not n then
		local now = {}
		for _, k in ipairs({'barwidth', 'barheight', 'barspace', 'valuesize', 'namesize', 'namechars', 'jobsize', 'actionsize', 'rowextra', 'iconscale', 'buffsize'}) do
			now[#now + 1] = k .. ' ' .. tostring(Settings[LOOK_NAMES[k]])
		end
		log('Usage: //xp look <setting> <value> | reset (or //xp menu). Now: ' .. table.concat(now, ', '))
		return
	end
	local r = LOOK_RANGE[key]
	n = math.max(r[1], math.min(r[2], math.floor(n)))
	Settings[key] = n
	Settings:save(); view:reload(); menu.refresh()
	log('Look: ' .. name .. ' ' .. n)
end

-- (draylo.14) //xp sync from another game window: 'xpsync|<character name>', nothing else is accepted
windower.register_event('ipc message', function(msg)
	if type(msg) ~= 'string' then return end
	local from = msg:match('^xpsync|(%a+)$')
	if not from or not Settings then return end
	local me = windower.ffxi.get_player()
	if not me or not me.name or me.name:lower() == from:lower() then return end
	if Settings:copyFrom(from) then
		reloadSoon()
		menu.refresh()
		log('Party list look copied from ' .. from .. '.')
	end
end)

windower.register_event('addon command', function(...)
	if require('updatecheck').command(...) then return end
	local args = T{...}
	local command
	if args[1] then
		command = string.lower(args[1])
	end

	if (command == 'menu' or command == 'settings' or command == 'config' or command == 'options' or command == 'compact' or command == 'look') and not Settings then
		log('Log in to a character first: the settings are kept for each character.')
	elseif command == 'menu' or command == 'settings' or command == 'config' or command == 'options' then
		menu.toggle()
	elseif command == 'sync' or command == 'copy' then
		-- (draylo.14) this character's look to every other character running XivParty
		local me = windower.ffxi.get_player()
		if me and me.name then
			Settings:save()
			windower.send_ipc_message('xpsync|' .. me.name)
			log('Sent this character\'s party list look (sizes, layout, position, theme, buffs) to your other characters running XivParty.')
		end
	elseif command == 'under' then                -- (draylo.21) under the job picture on ffxi2, without compact mode
		local v = ({distance = 'distance', job = 'job', jobs = 'job', none = 'none', nothing = 'none', off = 'none'})[(args[2] or ''):lower()]
		if not v then log('//xp under distance | job | none   (under the job picture, on the ffxi2 layout. In compact mode the Settings window picks it: //xp menu)')
		else
			Settings.lookUnder = v
			if v == 'distance' and not Settings.rangeNumeric then Settings.rangeNumeric = true end      -- (nothing to show without them)
			Settings:save()
			view:reload()
			log('Under the job picture: ' .. (v == 'job' and 'job and sub job' or v == 'none' and 'nothing' or v) .. (require('look').pick and '.' or '. Shows on the ffxi2 layout, without compact mode.'))
		end
	elseif command == 'compact' then
		local ret = handleCommandOnOff(Settings.lookCompact == true, args[2], 'Compact mode (HP, MP and TP stacked)')
		Settings.lookCompact = ret
		Settings:save()
		view:reload()
		menu.refresh()
	elseif command == 'look' then
		lookCommand(args)
	elseif command == 'setup' then
		local ret = handleCommandOnOff(isSetupEnabled, args[2], 'Setup mode')
		setSetupEnabled(ret)
	elseif command == 'showcase' then
		-- fake party of 6 Blue Mages for screenshots; type again to go back to your real party
		if isSetupEnabled then
			setSetupEnabled(false)
		else
			setupModel = model.new()
			setupModel:createShowcaseData()
			setSetupEnabled(true)
			previewMode = 'showcase'
			setupModel = nil -- next //xp setup builds the normal preview again
		end
	elseif command == 'hidesolo' then
		local ret = handleCommandOnOff(Settings.hideSolo, args[2], 'Party list hiding while solo')
		Settings.hideSolo = ret
		Settings:save()
	elseif command == 'hidealliance' then
		local ret = handleCommandOnOff(Settings.hideAlliance, args[2], 'Alliance list hiding')
		Settings.hideAlliance = ret
		Settings:save()
		view:reload()
	elseif command == 'hidecutscene' then
		local ret = handleCommandOnOff(Settings.hideCutscene, args[2], 'Party list hiding during cutscenes')
		Settings.hideCutscene = ret
		Settings:save()
	elseif command == 'anon' then
		local listItem = require('uiListItem')
		local ret = handleCommandOnOff(listItem.anon, args[2], 'Anonymous names (Player1, Player2 ...)')
		listItem.setAnon(ret)
	elseif command == 'solid' then
		local ret = handleCommandOnOff(Settings.solid, args[2], 'Solid background')
		Settings.solid = ret
		Settings:save()
	elseif command == 'theme' then
		local themes = require('solidthemes')
		local name = args[2] and args[2]:lower() or ''
		if name == 'next' or name == 'prev' then
			local cur = 1
			for i, n in ipairs(themes.order) do if n == Settings.solidTheme then cur = i end end
			cur = (cur - 1 + (name == 'next' and 1 or -1)) % #themes.order + 1
			name = themes.order[cur]
		end
		if themes[name] and name ~= 'order' then
			Settings.solidTheme = name
			Settings:save()
			log('Solid background theme: ' .. name .. (Settings.solid and '' or ' (shows when the solid background is on: //xp solid on)'))
		else
			log('Themes: ' .. table.concat(themes.order, ', '))
		end
	elseif command == 'icons' then                -- (draylo.9) where the buff pictures come from
		local v = ({xivparty = 'xivparty', own = 'own', mine = 'own', folder = 'own', pack = 'pack', xipivot = 'pack'})[(args[2] or ''):lower()]
		if not v then
			log('Buff icons from: ' .. (Settings.buffIconSource or 'xivparty') .. '  (//xp icons xivparty | pack | own)')
		else
			Settings.buffIconSource = v
			Settings:save()
			local bi = require('buffimages')
			if v == 'own' then
				if not windower.dir_exists(windower.addon_path .. 'data/icons/') then windower.create_dir(windower.addon_path .. 'data/icons/') end
				log('Buff icons from your own folder: put <buff id>.png (or .bmp) in addons\\XivParty\\data\\icons. Updates never touch it. A buff with no picture there uses XivParty\'s own.')
			elseif v == 'pack' then
				if not bi.hasPack() then log('No icon pack with status icons found in XIPivot: the game\'s own icons are used where they can be, else XivParty\'s.')
				else log('Buff icons from your icon pack (through XIPivot), in XIPivot\'s own order. A buff it doesn\'t have uses XivParty\'s own.') end
			else log('Buff icons: XivParty\'s own.') end
			bi.reset()
			view:reload()
		end
	elseif command == 'jobpictures' or command == 'jobicons' then      -- (draylo.20) moogles, helmets or your own pictures
		local v = (args[2] or ''):lower()
		if v == 'own' or v == 'framed' then
			local dir = windower.addon_path .. 'data/jobicons/'
			if not windower.dir_exists(dir) then windower.create_dir(dir) end
			require('uiJobIcon').resetOwn()
			local n = 0
			for _, j in pairs(res.jobs) do
				if j.ens and (windower.file_exists(dir .. j.ens .. '.png') or windower.file_exists(dir .. j.ens .. '.bmp')) then n = n + 1 end
			end
			Settings.jobPictures = v
			Settings:save()
			if n == 0 then log('Your own job pictures: none there yet. Put WAR.png, MNK.png, WHM.png... in addons\\XivParty\\data\\jobicons, then pick this again. Until then each job keeps its moogle or helmet.')
			else log(('Your own job pictures%s: %d found in addons\\XivParty\\data\\jobicons. A job without one keeps its moogle or helmet.'):format(v == 'framed' and ', in the frame' or '', n)) end
			view:reload()
		elseif v == 'moogles' or v == 'helmets' then
			Settings.jobPictures = ''
			Settings.moogles = v == 'moogles'
			Settings:save()
			log(v == 'moogles' and 'Job pictures: moogles in AF1 hats.' or 'Job pictures: AF helmets.')
		else
			log('//xp jobpictures moogles | helmets | own | framed   (own: your pictures in data\\jobicons, WAR.png, MNK.png...; framed: the same, with the coloured box and frame)')
		end
	elseif command == 'timers' or command == 'timer' then
		if require('bufftimers').command(args) then view:reload() end
	elseif command == 'buffbox' then
		local pct = tonumber(args[2])
		if args[2] and args[2]:lower() == 'debug' then
			require('uiBuffIcons').debug = true
			log('buffbox: on ' .. tostring(Settings.buffBox) .. ', attach ' .. tostring(Settings.buffBoxAttach) .. ', solid ' .. tostring(Settings.solid) .. ', opacity ' .. tostring(Settings.buffBoxOpacity))
		elseif args[2] and args[2]:lower() == 'theme' then   -- //xp buffbox theme <name>|next|prev|same
			local themes = require('solidthemes')
			local name = args[3] and args[3]:lower() or ''
			if name == 'next' or name == 'prev' then
				local curName = (Settings.buffBoxTheme ~= '' and Settings.buffBoxTheme) or Settings.solidTheme
				local cur = 1
				for i, n in ipairs(themes.order) do if n == curName then cur = i end end
				cur = (cur - 1 + (name == 'next' and 1 or -1)) % #themes.order + 1
				name = themes.order[cur]
			end
			if name == 'same' then
				Settings.buffBoxTheme = ''
				Settings:save()
				log('Buff box theme: same as the solid box (' .. tostring(Settings.solidTheme) .. ')')
			elseif themes[name] and name ~= 'order' then
				Settings.buffBoxTheme = name
				Settings.buffBox = true
				Settings:save()
				log('Buff box theme: ' .. name)
			else
				log('Usage: //xp buffbox theme <name> | next | prev | same. Themes: ' .. table.concat(themes.order, ', '))
			end
		elseif args[2] and args[2]:lower() == 'attach' then   -- //xp buffbox attach [on|off]: joined onto the solid box
			local ret = handleCommandOnOff(Settings.buffBoxAttach, args[3], 'Buff box joined onto the party box')
			Settings.buffBoxAttach = ret
			if ret then Settings.buffBox = true end
			Settings:save()
			if ret and not Settings.solid then log('It joins on while the solid box is on: //xp solid on') end
		elseif pct then   -- //xp buffbox <0-100>: how solid the box is (also turns it on)
			pct = math.max(0, math.min(100, math.floor(pct)))
			Settings.buffBoxOpacity = pct
			Settings.buffBox = true
			Settings:save()
			log('Box round the buff icons: ' .. pct .. '% opacity')
		else
			local ret = handleCommandOnOff(Settings.buffBox, args[2], 'Box round the buff icons')
			Settings.buffBox = ret
			Settings:save()
			if ret then log('Opacity ' .. tostring(Settings.buffBoxOpacity or 55) .. '%, change it with //xp buffbox <0-100>') end
		end
	elseif command == 'buffs' then
		local side = args[2] and args[2]:lower()
		if side == 'left' or side == 'right' then
			Settings.buffsLeft = side == 'left'
			Settings.buffsAlignRight = side == 'right'
			Settings:save()
			view:reload()
			log('Buff icons: ' .. side)
		else
			log('Usage: //xp buffs left | right (now: ' .. (Settings.buffsLeft and 'left' or Settings.buffsAlignRight and 'right' or 'the layout\'s own side') .. ')')
		end
	elseif command == 'solorefresh' then   -- sent by the list itself when you go from solo to a party or back
		view:reload()
	elseif command == 'menuroom' then
		local v = args[2] and args[2]:lower()
		Settings.menuRoom = (v == 'on') or (v == nil and not Settings.menuRoom)
		Settings:save()
		log('Make room for game menus: ' .. (Settings.menuRoom and 'on (note: the game also counts its target window as a menu)' or 'off'))
	elseif command == 'release' or command == 'disband' or command == 'dismiss' then
		-- uses the game's own /refa command (what the Release Trust menu does), only for trusts actually in the party
		local trusts = {}
		local party = windower.ffxi.get_party() or {}
		for i = 1, 5 do
			local m = party['p' .. i]
			if m and m.mob and m.mob.is_npc and m.name then trusts[#trusts + 1] = m.name end
		end
		local who = table.concat({ select(2, unpack(args)) }, ' '):lower()
		if #trusts == 0 then
			log('No trusts in your party.')
		elseif who == '' or who == 'trusts' or who == 'trust' or who == 'all' then
			windower.send_command('input /refa all')
			log('Releasing all your trusts (' .. #trusts .. ').')
		else
			local pick
			for _, n in ipairs(trusts) do
				if n:lower():sub(1, #who) == who then pick = n break end
			end
			if pick then
				windower.send_command('input /refa ' .. pick)
				log('Releasing ' .. pick .. '.')
			else
				log('No trust in your party called "' .. who .. '". In the party: ' .. table.concat(trusts, ', '))
			end
		end
	elseif command == 'portraits' or command == 'portrait' then
		local v = args[2] and args[2]:lower()
		if v == 'big' or v == 'on' then Settings.portraits = true
		elseif v == 'small' or v == 'off' then Settings.portraits = false
		else Settings.portraits = not Settings.portraits end
		Settings:save()
		view:reload()
		log('Portraits: ' .. (Settings.portraits and 'big (framed, in a party; the solo card keeps its own picture)' or 'small'))
	elseif command == 'solo' then
		local v = args[2] and args[2]:lower()
		Settings.soloCard = (v == 'on') or (v == nil and Settings.soloCard == false)
		Settings:save()
		view:reload()
		log('Solo card: ' .. (Settings.soloCard and 'on (bigger picture and your target when you are on your own)' or 'off'))
	elseif command == 'cover' and args[2] and args[2]:lower() == 'target' then
		-- //xp cover target on|off|<height>: also hide the game's target box while something is targeted
		local v = args[3] and args[3]:lower()
		local n = tonumber(v)
		if n then
			Settings.coverTargetHeight = math.max(0, math.floor(n))
			Settings.coverTarget = true
		else
			Settings.coverTarget = (v == 'on') or (v == nil and not Settings.coverTarget)
		end
		Settings:save()
		log('Cover the game\'s target box: ' .. (Settings.coverTarget and ('on, reaching ' .. tostring(Settings.coverTargetHeight or 40) .. ' up (//xp cover target <height> to adjust)') or 'off'))
	elseif command == 'cover' then
		-- solid box on, buffs on the left, bottom alignment, and the list's lower right corner in the screen's lower right
		local ws = windower.get_windower_settings()
		local scale = Settings:getUiScale(0).x
		if not scale or scale <= 0 then scale = utils:round(ws.ui_y_res / const.baseResY, 2) end
		local list = require('uiPartyList')
		local x = math.floor(ws.ui_x_res - (list.SOLID_RIGHT + (list.extraRight or 0)) * scale - 2)
		local y = math.floor(ws.ui_y_res - list.SOLID_BOTTOM * scale - 2)
		Settings.solid = true
		Settings.buffsLeft = true
		Settings.buffsAlignRight = false
		Settings.party.alignBottom = true
		Settings:setUiPosition(x, y, 0)
		Settings:save()
		view:reload()
		log('Party list placed over the game\'s party list. Drag it or CTRL + mouse wheel to fine-tune. //xp solid off to undo the box.')
	elseif command == 'trusts' or command == 'trust' then
		local ret = handleCommandOnOff(Settings.trustFigures ~= false, args[2], 'Animated trust figures', true)
		Settings.trustFigures = ret
		Settings:save()
	elseif command == 'moogle' or command == 'moogles' then
		local ret = handleCommandOnOff(Settings.moogles, args[2], 'Animated job moogles', true)
		Settings.moogles = ret
		Settings.jobPictures = ''
		Settings:save()
	elseif command == 'mousetargeting' then
		local ret = handleCommandOnOff(Settings.mouseTargeting, args[2], 'Targeting party members using the mouse')
		Settings.mouseTargeting = ret
		Settings:save()
	elseif command == 'swapsinglealliance' then
		local ret = handleCommandOnOff(Settings.swapSingleAlliance, args[2], 'Swapping UI for single alliance')
		Settings.swapSingleAlliance = ret
		Settings:save()
	elseif command == 'alignbottom' then
		handlePartySettingsOnOff("alignBottom", args[2], args[3], 'Bottom alignment')
	elseif command == 'showemptyrows' then
		local v = args[2] and args[2]:lower()
		if v == 'party' or v == 'solo' then       -- your own party's list only: its empty rows go while you're on your own
			Settings.party.showEmptyRows = true
			Settings.emptyRowsSolo = false
			Settings:save()
			log('Empty rows: shown in a party, one row while you are on your own.')
		else
			if v == 'on' or args[3] and args[2] == '0' and args[3]:lower() == 'on' then Settings.emptyRowsSolo = true end
			handlePartySettingsOnOff("showEmptyRows", args[2], args[3], 'Display of empty rows')
		end
	elseif command == 'leaderglow' then
		local v = args[2] and args[2]:lower()
		if v == 'on' then v = 'pulse' elseif not v then v = Settings.leaderGlow == 'off' and 'pulse' or 'off' end
		if v ~= 'pulse' and v ~= 'steady' and v ~= 'off' then
			error('Unknown leader glow \'' .. v .. '\'. Use pulse, steady or off.')
		else
			Settings.leaderGlow = v
			Settings:save()
			log('Party leader\'s gold border: ' .. v .. '.')
		end
	elseif command == 'customorder' then
		local ret = handleCommandOnOff(Settings.buffs.customOrder, args[2], 'Custom buff order')
		Settings.buffs.customOrder = ret
		Settings:save()
		if setupModel then setupModel:refreshFilteredBuffs() end
		model:refreshFilteredBuffs()
	elseif command == 'range' then
		if args[2] then
			if args[2] == 'num' or args[2] == 'numeric' then
				Settings.rangeNumeric = true
				Settings.rangeIndicator = 0
				Settings.rangeIndicatorFar = 0
				Settings:save(); if Settings.lookCompact and view then view:reload() end
				log('Range numeric display mode enabled.')
			elseif string.lower(args[2]) == 'size' then
				local arg = args[3] and string.lower(args[3])
				local size = tonumber(arg)
				if arg == 'default' or arg == 'reset' then
					Settings.rangeTextSize = 0
					Settings:save(); if Settings.lookCompact and view then view:reload() end
					log('Range text size: the layout\'s own.')
				elseif size and size >= 4 and size <= 16 then
					Settings.rangeTextSize = size
					local wasOff = not Settings.rangeNumeric
					if wasOff then -- a size for the numbers means they're wanted: the same as //xp range num
						Settings.rangeNumeric = true
						Settings.rangeIndicator = 0
						Settings.rangeIndicatorFar = 0
					end
					Settings:save(); if Settings.lookCompact and view then view:reload() end
					log('Range text size set to ' .. tostring(size) .. '.' .. (wasOff and ' Distance numbers are on now (//xp range off hides them).' or ''))
				else
					local now = Settings.rangeTextSize
					log('Range text size is ' .. (now and now > 0 and tostring(now) or 'the layout\'s own') .. '. Change it: //xp range size <4-16>, or //xp range size default')
				end
			else
				local range1 = getRange(args[2])
				local range2 = getRange(args[3])
				if range1 then
					Settings.rangeNumeric = false
					Settings.rangeIndicator = range1
					if range2 then
						Settings.rangeIndicatorFar = range2
						if Settings.rangeIndicator > Settings.rangeIndicatorFar then -- fix when swapped
							Settings.rangeIndicator = range2
							Settings.rangeIndicatorFar = range1
						end
						log('Range indicators set to near ' .. tostring(Settings.rangeIndicator) .. ', far ' .. tostring(Settings.rangeIndicatorFar) .. '.')
					else
						Settings.rangeIndicatorFar = 0
						if range1 > 0 then
							log('Range indicator set to ' .. tostring(Settings.rangeIndicator) .. '.')
						else
							log('Range indicator disabled.')
						end
					end
					Settings:save(); if Settings.lookCompact and view then view:reload() end
				end
			end
		else
			showHelp()
		end
	elseif command == 'filter' or command == 'filters' then
		local subCommand = string.lower(args[2])
		if subCommand == 'add' then
			local buffId = tonumber(args[3])
			if checkBuff(buffId) then
				Settings.buffFilters[buffId] = true
				Settings:save()
				if setupModel then setupModel:refreshFilteredBuffs() end
				model:refreshFilteredBuffs()
				log('Added buff filter for ' .. getBuffText(buffId))
			end
		elseif subCommand == 'remove' then
			local buffId = tonumber(args[3])
			if checkBuff(buffId) then
				Settings.buffFilters[buffId] = nil
				Settings:save()
				if setupModel then setupModel:refreshFilteredBuffs() end
				model:refreshFilteredBuffs()
				log('Removed buff filter for ' .. getBuffText(buffId))
			end
		elseif subCommand == 'clear' then
			Settings.buffFilters = T{}
			Settings:save()
			if setupModel then setupModel:refreshFilteredBuffs() end
			model:refreshFilteredBuffs()
			log('All buff filters cleared.')
		elseif subCommand == 'list' then
			log('Currently active buff filters (' .. Settings.buffs.filterMode .. '):')
			for buffId, doFilter in pairs(Settings.buffFilters) do
				if doFilter then
					log(getBuffText(buffId))
				end
			end
		elseif subCommand == 'mode' then
			local ret = handleCommand(Settings.buffs.filterMode, args[3], 'Filter mode', 'blacklist', 'blacklist', 'whitelist', 'whitelist')
			Settings.buffs.filterMode = ret
			Settings:save()
			if setupModel then setupModel:refreshFilteredBuffs() end
			model:refreshFilteredBuffs()
		else
			showHelp()
		end
	elseif command == 'buffs' then
		local playerName = args[2]
		local buffs
		if playerName then
			playerName = playerName:ucfirst()
			local foundPlayer = model:findPlayer(playerName)
			if foundPlayer then
				buffs = foundPlayer.buffs
				log(playerName .. '\'s active buffs:')
			else
				error('Player ' .. playerName .. ' not found.')
				return
			end
		else
			buffs = windower.ffxi.get_player().buffs
			log('Your active buffs:')
		end
		for i = 1, const.maxBuffs do
			if buffs[i] then
				log(getBuffText(buffs[i]))
			end
		end
	elseif command == 'layout' then
		if args[2] then
			if args[2]:endswith(const.xmlExtension) then
				args[2] = args[2]:slice(1, #args[2] - #const.xmlExtension) -- trim the file extension
			end

			local filename = const.layoutDir .. args[2] .. const.xmlExtension

			if windower.file_exists(windower.addon_path .. filename) then
				log('Loading layout \'' .. args[2] .. '\'.')

				Settings.layout = args[2]
				Settings:save()

				view:reload()
			else
				error('The layout file \'' .. filename .. '\' does not exist!')
			end
		else
			showHelp()
		end
	elseif command == 'job' then
		local job = windower.ffxi.get_player().main_job
		local ret = handleCommandOnOff(Settings.jobEnabled, args[2], 'Job specific settings for ' .. job, true)

		if ret then
			if not Settings.jobEnabled then
				Settings:load(true, true)
				log('Settings changes to range and buffs will now only affect this job.')
			end
		elseif Settings.jobEnabled then
			Settings.jobEnabled = false
			Settings:save()
			Settings:load()
			log('Global settings applied. The job specific settings for ' .. job .. ' will remain saved for later use.')
		end
	elseif command == 'debug' then
		local subCommand = string.lower(args[2])
		if subCommand == 'savelayout' then
			view:debugSaveLayout()
		elseif subCommand == 'refcount' then
			log('Images: ' .. RefCountImage .. ', Texts: ' .. RefCountText)
		elseif subCommand == 'setbar' and args[3] ~= nil and setupModel then -- example: //xp debug setbar hpp 50 0 2
			setupModel:debugSetBarValue(args[3], tonumber(args[4]), tonumber(args[5]), tonumber(args[6]))
		elseif subCommand == 'addplayer' and setupModel then
			setupModel:debugAddSetupPlayer(tonumber(args[3]))
		elseif subCommand == 'testbuffs' then
			setupModel:debugTestBuffs()
			setupModel:refreshFilteredBuffs()
		end
	else
		showHelp()
	end
end)

-- @param key DirectInput keyboard (DIK) code as integer. see: https://community.bistudio.com/wiki/DIK_KeyCodes
-- @param down true when the key is pressed, false when it is released
-- @returns true to mark the keyboard event handled (will not be passed on to the game)
windower.register_event('keyboard', function(key, down)
	if Settings and Settings.hideKeyCode > 0 and key == Settings.hideKeyCode then
		view:visible(not down, const.visKeyboard)
	end
end)
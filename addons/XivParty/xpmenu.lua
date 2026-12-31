--[[
	The Settings window for XivParty (//xp menu), added by Draylo (draylo.12).
	Every size and look setting in one place, in tabs. Each row shows its setting: click it to pick from a list
	(or to do it, for the buttons). Point at a row to read what it does at the bottom. Drag the window anywhere,
	Ctrl + mouse wheel over it to resize it, X (or //xp menu again) to close it. Every change is saved for this
	character and shows on the party list at once (turn on Preview Party to see a full party while you set it up).
]]

local images = require('images')
local texts = require('texts')
local look = require('look')

local M = {open = false, parts = {}, rows = {}, tabs = {}, tab = 'bars', pparts = {}, popt = {}, ctrl = false}

M.SND_ON = windower.addon_path .. 'sounds/click.wav'
M.SND_OFF = windower.addon_path .. 'sounds/remove.wav'
function M.sound(off)
	local f = off and M.SND_OFF or M.SND_ON
	if windower.file_exists(f) then windower.play_sound(f) end
end

-- what the window needs from XivParty: set by xivparty.lua
-- reload() makes the party list again with the new sizes; preview(mode) shows 'off' | 'setup' | 'showcase';
-- previewMode() says which is on
M.ctx = {reload = function() end, preview = function() end, previewMode = function() return 'off' end}

---------------------------------------------------------------- colours, from the 31 shared themes
local function palette()
	local themes = require('solidthemes')
	local t = themes[Settings.solidTheme or ''] or themes.ffwindow or themes.classic
	local bg = t.bg or {9, 16, 84}
	local b = t.border and {t.border[1], t.border[2], t.border[3]} or {150, 160, 180}
	local function mix(a, c, k) return {math.floor(a[1] * k + c[1] * (1 - k)), math.floor(a[2] * k + c[2] * (1 - k)), math.floor(a[3] * k + c[3] * (1 - k))} end
	return {
		bg = {math.max(bg[1], 14), math.max(bg[2], 14), math.max(bg[3], 20)},
		border = b,
		btn = {math.min(255, bg[1] + 30), math.min(255, bg[2] + 30), math.min(255, bg[3] + 34)},
		btn_on = mix(b, bg, 0.5),
	}
end

local function cap(s) return (s:gsub('^%l', string.upper)) end

---------------------------------------------------------------- the settings
local function num(key) local v = tonumber(Settings[key]); if v == nil then return look.DEFAULTS[key] end return v end
-- the file is written and the list made again a moment after the last of several quick changes
local saveToken = 0
local function saveLook()
	saveToken = saveToken + 1
	local mine = saveToken
	coroutine.schedule(function() if mine == saveToken and Settings then Settings:save() end end, 0.3)
	M.ctx.reload()
end
local function sizes(list, zeroLabel, suffix)
	local out = {}
	for _, v in ipairs(list) do
		out[#out + 1] = {v, (v == 0 and zeroLabel) or (tostring(v) .. (suffix or ''))}
	end
	return out
end
local function signed(list, zeroLabel)
	local out = {}
	for _, v in ipairs(list) do out[#out + 1] = {v, v == 0 and zeroLabel or ((v > 0 and '+' or '') .. tostring(v))} end
	return out
end
local OWN = 'The Layout\'s Own'

-- a command of XivParty's own, so it says in the log what it did, like typing it
local function cmd(s) windower.send_command('xp ' .. s); coroutine.schedule(function() if M.open then M.refresh() end end, 0.4) end

-- the rows of each tab: {label, list = {{value, label}...}, get, set, help} or {label, button = function, help}
function M.rows_of(tab)
	local R = {}
	local function pick(label, list, get, set, help) R[#R + 1] = {label = label, list = list, get = get, set = set, help = help} end
	local function button(label, fn, help) R[#R + 1] = {label = label, button = fn, help = help} end
	local function header(label) R[#R + 1] = {header = label} end
	local function lookPick(label, key, list, help)
		pick(label, list, function() return num(key) end, function(v) Settings[key] = v; saveLook() end, help)
		R[#R].key = key
	end
	local function onOff(label, get, onCmd, offCmd, help)
		pick(label, {{true, 'On'}, {false, 'Off'}}, get, function(v) cmd(v and onCmd or offCmd) end, help)
	end

	if tab == 'bars' then
		header('Layout')
		pick('Compact Mode', {{false, 'Off: Bars Side By Side'}, {true, 'On: Bars Stacked'}},
			function() return Settings.lookCompact == true end, function(v) Settings.lookCompact = v; saveLook() end,
			'On: HP, MP and TP stacked under each name, numbers beside them, for a much narrower list.' .. (tostring(Settings.layout):find('mirror') and ' Not for this mirrored layout.' or ''))
		if look.compact then
			pick('Under The Job Picture', {{'distance', 'Distance'}, {'job', 'Job And Sub Job'}},
				function() return Settings.lookCompactLeft == 'job' and 'job' or 'distance' end,
				function(v) Settings.lookCompactLeft = v; saveLook() end,
				'Each member\'s distance under their job picture (when distance numbers are on), or their job letters.')
		elseif look.pick then                                       -- (ffxi2: it shows neither by itself)
			pick('Under The Job Picture', {{'none', 'Nothing'}, {'distance', 'Distance'}, {'job', 'Job And Sub Job'}},
				function() local u = Settings.lookUnder; return (u == 'distance' or u == 'job') and u or 'none' end,
				function(v) cmd('under ' .. v) end,
				'Each member\'s distance or their job letters under their job picture. The rows get a little taller for it.')
		else
			R[#R + 1] = {label = 'Under The Job Picture', off = 'Compact Mode Only',
				help = 'Distance or job letters under the job picture: only in compact mode. This layout shows them beside the picture already.'}
		end
		header('The Bars')
		lookPick('Bar Length', 'lookBarWidth', sizes({50, 60, 70, 80, 90, 100, 110, 120, 130, 150, 175, 200}, nil, '%'),
			'How long the HP, MP and TP bars are. 100% is the layout\'s own; the party list gets wider or narrower with them.')
		lookPick('Bar Thickness', 'lookBarHeight', sizes({50, 75, 100, 125, 150, 175, 200, 250, 300}, nil, '%'),
			'How thick the bars are. 100% is the layout\'s own; thicker bars give each row a little more height.')
		lookPick('Space Between Bars', 'lookBarSpace', signed({-10, -5, 0, 5, 10, 15, 20, 30}, 'None Extra'),
			'Extra space between the HP, MP and TP bars (in compact mode: between the stacked bars).')
		lookPick('Number Size', 'lookValueSize', sizes({0, 7, 8, 9, 10, 11, 12, 13, 14, 16, 18}, OWN),
			'Size of the HP, MP and TP numbers.')
	elseif tab == 'text' then
		header('Names And Jobs')
		lookPick('Name Size', 'lookNameSize', sizes({0, 10, 11, 12, 13, 14, 15, 16, 18, 20}, OWN),
			'Size of the party members\' names. A bigger name moves the bars down to make room.')
		lookPick('Longest Name', 'lookNameChars', sizes({0, 8, 10, 12, 14, 17, 20, 24}, OWN, ' Letters'),
			'How many letters a name shows before it\'s cut short with ...')
		lookPick('Job Text Size', 'lookJobSize', sizes({0, 6, 7, 8, 9, 10, 11, 12}, OWN),
			'Size of the job and sub job letters next to the job picture.')
		lookPick('Job Picture Size', 'lookIconScale', sizes({60, 70, 80, 90, 100, 110, 120, 130, 150}, nil, '%'),
			'Size of the job picture (moogle, trust figure or job icon).')
		lookPick('Party Action Size', 'lookActionSize', sizes({0, 8, 9, 10, 11, 12, 13, 14}, OWN),
			'Size of the spell or ability a party member is using.')
		header('Rows And Buffs')
		lookPick('Extra Row Height', 'lookRowExtra', signed({-10, -5, 0, 5, 10, 15, 20, 30}, 'None'),
			'Extra space between the rows of the party list.')
		pick('Empty Rows', {{'off', 'Off'}, {'party', 'In A Party Only'}, {'on', 'Always, Solo Too'}},
			function() return not Settings.party.showEmptyRows and 'off' or Settings.emptyRowsSolo == false and 'party' or 'on' end,
			function(v) cmd(v == 'party' and 'showemptyrows party' or 'showemptyrows 0 ' .. v) end,
			'Your party\'s list keeps its full height, with room for everyone. In A Party Only: just your own row while you are on your own.')
		lookPick('Buff Icon Size', 'lookBuffSize', sizes({0, 12, 14, 16, 18, 20, 22, 24, 28, 32}, OWN),
			'Size of the buff icons.')
		pick('Buffs Side', {{'left', 'Left'}, {'right', 'Right'}},
			function() return Settings.buffsLeft and 'left' or 'right' end, function(v) cmd('buffs ' .. v) end,
			'Buff icons left of the job picture (growing leftwards) or on the right.')
	elseif tab == 'look' then
		header('Box')
		local themes = require('solidthemes')
		local list = {}
		local NICE = {vanadiel = 'Vana\'diel', sandoria = 'San d\'Oria', ahturhgan = 'Aht Urhgan', ffwindow = 'FF Window', moghouse = 'Mog House'}
		for _, n in ipairs(themes.order) do list[#list + 1] = {n, NICE[n] or cap(n)} end
		pick('Theme', list, function() return Settings.solidTheme end, function(v) cmd('theme ' .. v) end,
			'Colours of the solid box and of this window. Shared with your other addons: //adm theme <name>.')
		R[#R].swatch = function(v)                                 -- a little box in the theme's colours beside each name
			local t = themes[v]
			if not t then return nil end
			return t.bg, t.border and {t.border[1], t.border[2], t.border[3]} or {150, 160, 180}
		end
		onOff('Solid Box', function() return Settings.solid == true end, 'solid on', 'solid off',
			'A solid box behind the party list, in the theme\'s colours, that can cover the game\'s own party list.')
		onOff('Buff Box', function() return Settings.buffBox == true end, 'buffbox on', 'buffbox off',
			'A see-through box round each member\'s buff icons.')
		header('Pictures')
		pick('Job Pictures', {{'moogles', 'Moogles In AF1 Hats'}, {'helmets', 'AF Helmets'}, {'own', 'Your Own Pictures'}, {'framed', 'Your Own, In The Frame'}},
			function() local o = Settings.jobPictures; return (o == 'own' or o == 'framed') and o or Settings.moogles ~= false and 'moogles' or 'helmets' end,
			function(v) cmd('jobpictures ' .. v) end,
			'Your own: put WAR.png, MNK.png... in XivParty\\data\\jobicons; updates never touch it. In The Frame: with the coloured box behind them.')
		onOff('Trust Figures', function() return Settings.trustFigures ~= false end, 'trusts on', 'trusts off',
			'Trusts show their own animated figures instead of a job moogle.')
		pick('Portraits', {{true, 'Big'}, {false, 'Small'}}, function() return Settings.portraits == true end,
			function(v) cmd('portraits ' .. (v and 'big' or 'small')) end, 'Big framed portraits in a party, in place of the small job pictures.')
		pick('Leader Glow', {{'pulse', 'Pulsing'}, {'steady', 'Steady'}, {'off', 'Off'}},
			function() return Settings.leaderGlow or 'pulse' end, function(v) cmd('leaderglow ' .. v) end,
			'The gold border round the party leader\'s job picture. The small leader mark stays.')
		onOff('Solo Card', function() return Settings.soloCard ~= false end, 'solo on', 'solo off',
			'When you are on your own: a taller box with a bigger job picture and your target\'s name and HP.')
		pick('Buff Icons From', {{'xivparty', 'XivParty\'s Own'}, {'pack', 'Your Icon Pack (XIPivot)'}, {'own', 'Your Own Folder'}},
			function() return Settings.buffIconSource or 'xivparty' end, function(v) cmd('icons ' .. v) end,
			'Where the buff pictures come from. Your own folder: XivParty\\data\\icons, <buff id>.png; updates never touch it.')
	elseif tab == 'more' then
		header('Try It Out')
		pick('Preview Party', {{'off', 'Off: Your Real Party'}, {'setup', 'A Full Party'}, {'showcase', 'Showcase Party'}},
			function() return M.ctx.previewMode() end, function(v) M.ctx.preview(v) end,
			'A made-up party to try the settings on and take screenshots. While it shows, drag the list and mouse wheel to scale it.')
		header('Distance')
		pick('Party Distance', {{'num', 'Numbers'}, {'markers', 'Markers (Near 10, Far 20)'}, {'off', 'Off'}},
			function()
				if Settings.rangeNumeric then return 'num' end
				if (tonumber(Settings.rangeIndicator) or 0) > 0 then return 'markers' end
				return 'off'
			end,
			function(v) cmd(v == 'num' and 'range num' or v == 'markers' and 'range 10 20' or 'range off') end,
			'Each member\'s distance from you as a number, or a marker for members in range of your AoE spells (filled: near, hollow: far).')
		pick('Distance Number Size', sizes({0, 6, 8, 10, 12, 14, 16}, OWN),
			function() return tonumber(Settings.rangeTextSize) or 0 end,
			function(v) cmd(v == 0 and 'range size default' or ('range size ' .. v)) end,
			'Size of the distance numbers. Picking a size turns the numbers on.')
		header('Hiding')
		onOff('Hide While Solo', function() return Settings.hideSolo == true end, 'hidesolo on', 'hidesolo off', 'Hide the party list while you are on your own.')
		onOff('Hide In Cutscenes', function() return Settings.hideCutscene == true end, 'hidecutscene on', 'hidecutscene off', 'Hide the party list during cutscenes.')
		onOff('Hide Alliance', function() return Settings.hideAlliance == true end, 'hidealliance on', 'hidealliance off', 'Hide the alliance party lists.')
		onOff('Mouse Targeting', function() return Settings.mouseTargeting == true end, 'mousetargeting on', 'mousetargeting off', 'Click a party member to target them.')
		header('Tools')
		button('Reset All Sizes', function()
			for k, v in pairs(look.DEFAULTS) do Settings[k] = v end
			saveLook()
		end, 'Every size on the Bars and Text tabs back to the layout\'s own, and compact mode off.')
		button('Copy To All Characters', function() cmd('sync') end,
			'Your other characters running XivParty take this one\'s whole look: sizes, layout, position, theme and buffs.')
		button('Snap Over Game Party List', function() cmd('cover') end,
			'Solid box on, buffs on the left, and the list placed over the game\'s own party list (lower right).')
	end
	return R
end
M.TABS = {{'bars', 'Bars'}, {'text', 'Text And Rows'}, {'look', 'Look'}, {'more', 'More'}}

-- what a row does, and why it does nothing right now, if so
local function helpOf(row)
	local h = row.help or ''
	local lacks = row.key and look.lacks and look.lacks[row.key]
	if lacks then return ('This layout shows no %s%s.'):format(lacks, look.can and ', except in compact mode' or '') end
	return h
end

---------------------------------------------------------------- drawing
local function optLabel(list, v)
	for _, o in ipairs(list) do if o[1] == v then return o[2] end end
	return tostring(v)
end

local function clearPopup()
	for _, o in ipairs(M.pparts) do o:hide(); o:destroy() end
	for _, o in ipairs(M.under or {}) do o:show() end          -- the window's own words that were under the list
	M.pparts, M.popt, M.pgeo, M.pick, M.phover, M.under = {}, {}, nil, nil, nil, nil
end

function M.close()
	clearPopup()
	for _, o in ipairs(M.parts) do o:hide(); o:destroy() end
	M.parts, M.rows, M.tabs, M.open, M.geo, M.hover, M.drag = {}, {}, {}, false, nil, nil, nil
end

-- (draylo.20) with the graphics card drawing (Easel) the window lies over the party list, whose words would show through it
-- With Windower drawing, words lie over every picture: the party list's own words are put away while they're under the window
local H = {want = {}, gone = {}, mine = {}, size = {}, t = 0}
if not XP_FRONT then
	local W = windower.text
	local create, show, delete, right = W.create, W.set_visibility, W.delete, W.set_right_justified
	H.right = {}
	W.set_right_justified = function(n, v) H.right[n] = v and true or nil; return right(n, v) end
	W.create = function(n, ...) if H.making then H.mine[n] = true end return create(n, ...) end
	W.delete = function(n, ...) H.want[n], H.gone[n], H.mine[n], H.size[n], H.right[n] = nil, nil, nil, nil, nil; return delete(n, ...) end
	W.set_visibility = function(n, v)
		if H.mine[n] then return show(n, v) end
		H.want[n] = v and true or nil
		if v and H.gone[n] then return end
		return show(n, v)
	end
	function H.check(geo)
		for n in pairs(H.want) do
			local hide = false
			if geo then
				local ok, x, y = pcall(W.get_location, n)
				if ok and type(x) == 'number' and type(y) == 'number' then
					if not H.gone[n] then                          -- (a hidden text measures wrong: what was measured before counts)
						local ok2, w, h = pcall(W.get_extents, n)
						if ok2 and type(w) == 'number' and type(h) == 'number' then H.size[n] = {w, h} end
					end
					local s = H.size[n] or {1, 1}
					if H.right[n] then x = x - s[1] end
					hide = x < geo.x + geo.w and x + s[1] > geo.x and y < geo.y + geo.h and y + s[2] > geo.y
				end
			end
			if hide and not H.gone[n] then H.gone[n] = true; show(n, false)
			elseif not hide and H.gone[n] then H.gone[n] = nil; show(n, true) end
		end
	end
	windower.register_event('prerender', function()
		local now = os.clock()
		if now - H.t < 0.1 or not (M.open or next(H.gone)) then return end
		H.t = now
		H.check(M.open and M.geo or nil)
	end)
end
local function make(lib, ...)
	if XP_FRONT then return XP_FRONT(lib.new, ...) end
	H.making = true
	local o = lib.new(...)
	H.making = false
	return o
end
local function makeRect(store, x, y, w, h, c, a)
	local im = make(images, {color = {alpha = a or 255, red = c[1], green = c[2], blue = c[3]}, pos = {x = x, y = y},
		size = {width = math.max(1, w), height = math.max(1, h)}, draggable = false})
	im:show(); store[#store + 1] = im; return im
end
local function makeWord(store, txt, x, y, size, col, bold)
	local t = make(texts, txt, {pos = {x = x, y = y}, text = {font = 'Arial', size = size, red = col[1], green = col[2], blue = col[3],
		stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}}, bg = {visible = false}, flags = {bold = bold or false, draggable = false}, padding = 0})
	t:show(); store[#store + 1] = t; return t
end

function M.build()
	M.builtFor = M.layoutSig()
	clearPopup()
	for _, o in ipairs(M.parts) do o:hide(); o:destroy() end
	M.parts, M.rows, M.tabs = {}, {}, {}
	local th = palette()
	local k = tonumber(Settings.menuSize) or 1
	local Rn = function(n) return math.floor(n * k + 0.5) end
	local W, pad, top, tabh, rh, foot = Rn(460), Rn(10), Rn(26), Rn(28), Rn(24), Rn(46)
	local rows = M.rows_of(M.tab)
	local hh = Rn(26)
	local body = 0
	for i, r in ipairs(rows) do body = body + (r.header and (i == 1 and Rn(18) or hh) or rh) end
	local H = top + tabh + Rn(6) + body + Rn(6) + foot
	-- keep it on the screen
	local ws = windower.get_windower_settings()
	local sw, sh = ws.ui_x_res or 1920, ws.ui_y_res or 1080
	local x0 = math.max(0, math.min(sw - W, tonumber(Settings.menuX) or 360))
	local y0 = math.max(0, math.min(sh - H, tonumber(Settings.menuY) or 160))
	Settings.menuX, Settings.menuY = x0, y0
	local function rect(...) return makeRect(M.parts, ...) end
	local function word(...) return makeWord(M.parts, ...) end

	rect(x0, y0, W, H, th.bg, 248)
	local b = th.border
	rect(x0, y0, W, 1, b); rect(x0, y0 + H - 1, W, 1, b); rect(x0, y0, 1, H, b); rect(x0 + W - 1, y0, 1, H, b)
	rect(x0 + 1, y0 + 1, W - 2, top - 2, th.btn, 255)
	word('XivParty Settings', x0 + Rn(10), y0 + Rn(5), Rn(10), {255, 225, 140}, true)
	M.xbtn = {x = x0 + W - Rn(26), y = y0 + 1, w = Rn(25), h = top - 2}
	word('X', M.xbtn.x + Rn(8), y0 + Rn(5), Rn(10), {255, 255, 255}, true)
	-- the tabs
	local tw = math.floor((W - 2 * pad) / #M.TABS)
	for i, tdef in ipairs(M.TABS) do
		local tx, ty = x0 + pad + (i - 1) * tw, y0 + top + Rn(4)
		local on = M.tab == tdef[1]
		rect(tx + 1, ty, tw - 2, tabh - Rn(4), on and th.btn_on or th.btn, on and 255 or 150)
		if on then rect(tx + 1, ty + tabh - Rn(6), tw - 2, Rn(2), {255, 225, 140}, 255) end
		word(tdef[2], tx + Rn(10), ty + Rn(5), Rn(10), on and {255, 235, 150} or {225, 225, 232}, on)
		M.tabs[i] = {x = tx, y = ty, w = tw, h = tabh - Rn(4), key = tdef[1], on = on}
	end
	-- the rows
	local ry = y0 + top + tabh + Rn(6)
	local vw = Rn(210)
	local n = 0
	for i, r in ipairs(rows) do
		if r.header then
			local gap = i == 1 and 0 or Rn(8)
			word(r.header, x0 + pad, ry + gap + Rn(2), Rn(9), {255, 210, 110}, true)
			rect(x0 + pad, ry + gap + Rn(16), W - 2 * pad, 1, b, 120)
			ry = ry + (i == 1 and Rn(18) or hh)
		else
			n = n + 1
			local a = n % 2 == 0 and 70 or 40
			local hl = rect(x0 + Rn(4), ry, W - Rn(8), rh - Rn(2), th.btn, a)
			word(r.label, x0 + pad, ry + Rn(4), Rn(9), r.off and {130, 135, 150} or {235, 235, 240})
			local vx = x0 + W - pad - vw
			rect(vx, ry + Rn(2), vw, rh - Rn(6), r.button and th.btn_on or th.btn, r.off and 90 or r.button and 200 or 230)
			local tx = vx + Rn(8)
			local sw1, sw2
			if r.swatch then
				local c1, c2 = r.swatch(r.get())
				if c1 then
					sw2 = rect(vx + Rn(5), ry + Rn(5), Rn(14), rh - Rn(12), c2, 255)
					sw1 = rect(vx + Rn(7), ry + Rn(7), Rn(10), rh - Rn(16), c1, 255)
					tx = vx + Rn(24)
				end
			end
			local vt = word(r.off or r.button and 'Do It' or optLabel(r.list, r.get()), tx, ry + Rn(4), Rn(9), r.off and {130, 135, 150} or {255, 255, 255}, r.button)
			if not r.button and not r.off then word('v', vx + vw - Rn(14), ry + Rn(3), Rn(9), {200, 210, 230}) end
			M.rows[#M.rows + 1] = {x = x0, y = ry, w = W, h = rh, row = r, hl = hl, a = a, vx = vx, vy = ry + rh - Rn(3), vw = vw, vt = vt}
			ry = ry + rh
		end
	end
	-- the help line at the bottom
	local fy = y0 + H - foot
	M.room = {y0 + top + tabh + 1, fy - 2}                     -- where a pick list may open: between the tabs and the help line
	rect(x0 + Rn(4), fy, W - Rn(8), 1, b, 160)
	M.help = word('Point at a setting to see what it does.', x0 + pad, fy + Rn(6), Rn(8), {200, 205, 215})
	M.help2 = word('Drag the window anywhere, Ctrl + mouse wheel to resize it.', x0 + pad, fy + Rn(24), Rn(8), {150, 155, 170})
	M.geo = {x = x0, y = y0, w = W, h = H}
	M.k, M.th = k, th
end

function M.layoutSig() return tostring(look.compact) .. tostring(look.pick) end

-- after a change only the values shown are updated (no flicker); a new theme makes it again
function M.refresh()
	if not M.open then return end
	if M.builtTheme ~= Settings.solidTheme then M.builtTheme = Settings.solidTheme; M.build(); return end
	if M.builtFor ~= M.layoutSig() then M.build(); return end      -- (another layout or compact mode: other rows)
	for _, r in ipairs(M.rows) do
		if r.vt and not r.row.button and not r.row.off then r.vt:text(optLabel(r.row.list, r.row.get())) end
	end
end

function M.say(txt)
	if not M.help then return end
	local max = 82
	local a, b2 = txt, nil
	if #txt > max then
		local cut = txt:sub(1, max):match('^.*() ') or max
		a, b2 = txt:sub(1, cut - 1), txt:sub(cut + 1)
	end
	M.help:text(a)
	M.help2:text(b2 or 'Drag the window anywhere, Ctrl + mouse wheel to resize it.')
end

function M.shift(dx, dy)
	if dx == 0 and dy == 0 then return end
	for _, o in ipairs(M.parts) do local px, py = o:pos(); o:pos(px + dx, py + dy) end
	local function mv(r) if r then r.x, r.y = r.x + dx, r.y + dy; if r.vx then r.vx, r.vy = r.vx + dx, r.vy + dy end end end
	for _, r in ipairs(M.rows) do mv(r) end
	for _, r in ipairs(M.tabs) do mv(r) end
	mv(M.xbtn); mv(M.geo)
	if M.room then M.room[1], M.room[2] = M.room[1] + dy, M.room[2] + dy end
end

---------------------------------------------------------------- the pick list (opens under the row's value)
-- Words always lie over pictures, whatever was made last, so the window's own words under the list are put away while it's open.
-- It stays inside the window, between the tabs and the help line; long lists go into columns
function M.openPick(r)
	clearPopup()
	local row = r.row
	local th, k = M.th, M.k
	local Rn = function(n) return math.floor(n * k + 0.5) end
	local oh = Rn(20)
	local per = math.max(4, math.floor((M.room[2] - M.room[1] - Rn(6)) / oh))
	local cols = math.ceil(#row.list / per)
	local rowsN = math.ceil(#row.list / cols)
	local cw = cols == 1 and r.vw or math.min(Rn(130), math.floor((M.geo.w - Rn(14)) / cols))
	local w, h = cols * cw + Rn(6), rowsN * oh + Rn(6)
	local x = math.max(M.geo.x + Rn(4), r.vx + r.vw - w)
	local y = math.max(M.room[1], math.min(r.vy, M.room[2] - h))
	local function rect(...) return makeRect(M.pparts, ...) end
	rect(x, y, w, h, th.bg, 255)
	rect(x, y, w, 1, th.border); rect(x, y + h - 1, w, 1, th.border); rect(x, y, 1, h, th.border); rect(x + w - 1, y, 1, h, th.border)
	local cur = row.get()
	for i, o in ipairs(row.list) do
		local c = math.floor((i - 1) / rowsN)
		local ox, oy = x + Rn(3) + c * cw, y + Rn(3) + ((i - 1) % rowsN) * oh
		local on = o[1] == cur
		local hl = rect(ox, oy, cw, oh - 1, on and th.btn_on or th.btn, on and 230 or 0)
		local tx = ox + Rn(6)
		if row.swatch then
			local c1, c2 = row.swatch(o[1])
			if c1 then
				rect(ox + Rn(4), oy + Rn(3), Rn(14), oh - Rn(7), c2, 255)
				rect(ox + Rn(6), oy + Rn(5), Rn(10), oh - Rn(11), c1, 255)
				tx = ox + Rn(23)
			end
		end
		makeWord(M.pparts, o[2], tx, oy + Rn(3), Rn(9), on and {255, 235, 150} or {235, 235, 240}, on)
		M.popt[i] = {x = ox, y = oy, w = cw, h = oh, value = o[1], hl = hl, a = on and 230 or 0}
	end
	M.pgeo = {x = x, y = y, w = w, h = h}
	M.pick = row
	M.say(helpOf(row))
	M.under = {}
	for _, o in ipairs(M.parts) do
		if o.extents then                                      -- (a text, not a picture)
			local tx, ty = o:pos()
			local tw, th2 = o:extents()
			if tx < x + w and tx + (tw or 0) > x and ty < y + h and ty + (th2 or 0) > y then o:hide(); M.under[#M.under + 1] = o end
		end
	end
end

function M.choose(row, v)
	if row.get() == v then return end                          -- the same choice again: nothing changes, no sound
	row.set(v)
	M.sound(v == false or v == 'off')
	M.refresh()
end

---------------------------------------------------------------- the mouse
local function inR(g, x, y) return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
function M.inside(x, y) return M.open and (inR(M.geo, x, y) or inR(M.pgeo, x, y)) end
function M.rects()                                             -- for ontop: where this window is
	if not M.open then return nil end
	local w = {}
	if M.geo then w[#w + 1] = M.geo end
	if M.pgeo then w[#w + 1] = M.pgeo end
	return w
end

local function hoverAt(x, y)
	if M.pgeo then
		local n
		for i, o in ipairs(M.popt) do if inR(o, x, y) then n = i end end
		if n ~= M.phover then
			if M.phover and M.popt[M.phover] then M.popt[M.phover].hl:alpha(M.popt[M.phover].a) end
			M.phover = n
			if n then local o = M.popt[n]; o.hl:color(M.th.btn_on[1], M.th.btn_on[2], M.th.btn_on[3]); o.hl:alpha(170) end
		end
		return
	end
	local n
	for i, r in ipairs(M.rows) do if inR(r, x, y) then n = i end end
	if n == M.hover then return end
	if M.hover and M.rows[M.hover] then local r = M.rows[M.hover]; r.hl:color(M.th.btn[1], M.th.btn[2], M.th.btn[3]); r.hl:alpha(r.a) end
	M.hover = n
	if n then
		local r = M.rows[n]
		r.hl:color(M.th.btn_on[1], M.th.btn_on[2], M.th.btn_on[3]); r.hl:alpha(150)
		M.say(helpOf(r.row))
	else M.say('Point at a setting to see what it does.') end
end

-- true when the window took the mouse event
M.eat = {}                                                     -- a press taken here has its release taken too
function M.mouse(t, x, y, delta)
	if not Settings then if M.open then M.close() end return false end
	if M.drag then
		if t == 0 then
			-- it only moves once the mouse has really moved, so a click never shifts it
			if not M.drag.moving and math.abs(x - M.drag.sx) + math.abs(y - M.drag.sy) < 6 then return true end
			M.drag.moving = true
			local nx, ny = x - M.drag.dx, y - M.drag.dy
			local dx, dy = nx - Settings.menuX, ny - Settings.menuY
			Settings.menuX, Settings.menuY = nx, ny
			M.shift(dx, dy)
			return true
		end
		if t == 2 then M.drag = nil; Settings:save(); return true end
	end
	if (t == 2 or t == 5) and M.eat[t] then M.eat[t] = nil; return true end
	if not M.open then return false end
	-- an open pick list: a click on an option picks it, a click anywhere else closes the list
	if M.pgeo then
		if t == 0 then hoverAt(x, y); return inR(M.pgeo, x, y) or inR(M.geo, x, y) end
		if t == 1 or t == 4 then
			M.eat[t + 1] = true
			local row = M.pick
			for _, o in ipairs(M.popt) do
				if inR(o, x, y) then clearPopup(); M.choose(row, o.value); return true end
			end
			clearPopup()
			M.hover = nil
			return inR(M.geo, x, y) or nil
		end
		if inR(M.pgeo, x, y) or inR(M.geo, x, y) then return true end
		return false
	end
	if not inR(M.geo, x, y) then return false end
	if t == 0 then hoverAt(x, y); return true end
	if t == 1 then
		M.eat[2] = true
		local c = M.xbtn
		if inR(c, x, y) then M.close(); return true end
		for _, tb in ipairs(M.tabs) do
			if inR(tb, x, y) then
				if not tb.on then M.tab = tb.key; M.hover = nil; M.build(); M.sound() end
				return true
			end
		end
		for _, r in ipairs(M.rows) do
			if inR(r, x, y) then
				if r.row.off then return true                  -- (greyed: nothing to pick)
				elseif r.row.button then r.row.button(); M.sound(); M.refresh()
				else M.openPick(r) end
				return true
			end
		end
		M.drag = {dx = x - Settings.menuX, dy = y - Settings.menuY, sx = x, sy = y}
		return true
	elseif t == 10 and M.ctrl then
		Settings.menuSize = math.max(0.7, math.min(2, (tonumber(Settings.menuSize) or 1) + (delta > 0 and 0.05 or -0.05)))
		M.build()
		saveToken = saveToken + 1
		local mine = saveToken
		coroutine.schedule(function() if mine == saveToken and Settings then Settings:save() end end, 0.6)
		return true
	end
	if t == 4 then M.eat[5] = true end
	return true                                                -- anything else over the window is ours too
end

windower.register_event('keyboard', function(dik, down) if dik == 29 or dik == 157 then M.ctrl = down end end)

---------------------------------------------------------------- open / close
function M.show(tab)
	if tab then M.tab = tab end
	M.open = true
	M.builtTheme = Settings.solidTheme
	M.build()
	pcall(function() require('ontop').focus() end)
end
function M.toggle(tab) if M.open and not tab then M.close() else M.show(tab) end end

windower.register_event('unload', function() M.close() end)

return M

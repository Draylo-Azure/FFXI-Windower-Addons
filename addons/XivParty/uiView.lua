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

-- windower library imports
local config = require('config')

-- imports
local classes = require('classes')
local uiContainer = require('uiContainer')
local uiPartyList = require('uiPartyList')
local layoutDefaults = require('layout')
local const = require('const')
local utils = require('utils')
local look = require('look')     -- (draylo.12) bar sizes, text sizes, compact mode (//xp menu)

-- create the class, derive from uiContainer
local uiView = classes.class(uiContainer)

-- private functions
local function getLayoutFileNames(layoutName)
	local layoutFile = const.layoutDir .. layoutName .. const.xmlExtension
	local layoutAllianceFile = const.layoutDir .. layoutName .. const.layoutAllianceSuffix .. const.xmlExtension

	return layoutFile, layoutAllianceFile
end

local function checkLayout(layoutName)
	local layoutFile = getLayoutFileNames(layoutName)

	if not windower.file_exists(windower.addon_path .. layoutFile) then
		log('Layout \'' .. layoutName .. '\' not found. Reverting to default \'' .. const.defaultLayout .. '\'.')

		Settings.layout = const.defaultLayout
		Settings:save()
	end
end

local function loadLayout(layoutName)
	local layoutFile, layoutAllianceFile = getLayoutFileNames(layoutName)

	local layout = config.load(layoutFile, layoutDefaults)
	local layoutAlliance

	if windower.file_exists(windower.addon_path .. layoutAllianceFile) then
		layoutAlliance = config.load(layoutAllianceFile, layoutDefaults)
	else
		layoutAlliance = layout
	end

	return layout, layoutAlliance
end

-- Buff icons on the left (added by Draylo, //xp buffs left|right): for a list kept in the lower right corner,
-- the icons sit just left of the job picture and grow leftwards, so the list's right side stays put.
-- The layout file is never changed; its own values are kept aside and put back for 'right'.
local buffOriginals = setmetatable({}, {__mode = 'k'})
local BUFFS_LEFT_EDGE, BUFFS_PER_ROW = -27, 16  -- right edge of the icons (left of the job picture), icons per row
local BUFFS_RIGHT_GAP = 8  -- '//xp buffs right' on a layout made with them on the left: this far past the list's right edge
-- with the icons gone from the right, party actions move right to a clean column of their own: starting over
-- the end of the MP bar, so names have room, with the whole TP bar area free for long spell names
-- on the name's line, in the free space above the TP bar. The longest spell, ability or weapon skill in the game
-- (about 138 units at this size, e.g. "Goddess's Hymnus", "Cimicine Discharge") runs past the TP bar's end, so the
-- solid box is made ACTION_BOX_EXTRA longer on the right to hold it
-- (about 127 units at size 11). Starting at the TP bar's left end (282) it needs only a little more room
local ACTION_START_BUFFS_LEFT, ACTION_SIZE_BUFFS_LEFT, ACTION_Y_BUFFS_LEFT, ACTION_MAX_CHARS = 282, 11, 3, 0
local ACTION_BOX_EXTRA = 282 + 128 - 402 + 3
local ZONE_RIGHT_BUFFS_LEFT = 396 -- right edge of the zone name (the end of the TP bar)
local WIDE_LIST = 300 -- columnWidth from which a list counts as wide
local actionOriginals = setmetatable({}, {__mode = 'k'})

-- true for a layout made with the buffs on the left (ffxi2)
local function madeBuffsLeft(layout)
	local b = layout and layout.listItem and layout.listItem.buffIcons
	local o = b and buffOriginals[b] or b
	return o and o.alignRight and true or false
end

local function applyActionColumn(layout)
	local a = layout and layout.listItem and layout.listItem.txtAction
	if not a or a.alignRight then return end
	if not actionOriginals[a] then actionOriginals[a] = {startX = a.startX, pos = a.pos, size = a.size, maxChars = a.maxChars} end
	local o = actionOriginals[a]
	-- the column is measured for a wide list (xiv, ffxi): a narrow one, or a layout made that way, keeps its own places
	local moveColumn = Settings.buffsLeft and not madeBuffsLeft(layout) and (tonumber(layout.columnWidth) or 0) >= WIDE_LIST
	-- (draylo.12) measured from where the TP bar is now (bar length and spacing can move it, //xp menu)
	local tpEl = layout.listItem.tp
	local tpX = tpEl and tpEl.pos and utils:coord(tpEl.pos).x or 281
	local tpW = tpEl and tpEl.bar and tpEl.bar.scale and utils:coord(tpEl.bar.scale).x or 1
	local actionStart = tpX + (ACTION_START_BUFFS_LEFT - 281)
	if moveColumn then
		a.startX = actionStart
		a.pos = L{ actionStart, ACTION_Y_BUFFS_LEFT }
		a.size = ACTION_SIZE_BUFFS_LEFT
		a.maxChars = ACTION_MAX_CHARS   -- a very long name ends in ... rather than running out of the box
	else
		a.startX, a.pos, a.size, a.maxChars = o.startX, o.pos, o.size, o.maxChars
	end

	-- the zone name of a member in another zone: lined up against the right edge and running leftwards,
	-- so it stays inside the box when the list sits in the lower right corner
	local z = layout.listItem.txtZone
	if z then
		if not actionOriginals[z] then actionOriginals[z] = {alignRight = z.alignRight, pos = z.pos} end
		local oz = actionOriginals[z]
		if moveColumn then
			z.alignRight = true
			z.pos = L{ tpX + (ZONE_RIGHT_BUFFS_LEFT - 281) * tpW, utils:coord(oz.pos).y }
		else
			z.alignRight, z.pos = oz.alignRight, oz.pos
		end
	end
end

-- Spacing for party actions with the buffs on the left (//xp actions normal|line|wide), added by Draylo:
--   line = taller rows: each action gets its own thin line under the name, above the bars (names are never cut)
--   wide = a wider list: the MP and TP bars move right, so names and actions both get more room
-- Only the loaded layout tables are changed; the layout file stays as it is, and 'normal' puts everything back.
local LINE_EXTRA, WIDE_EXTRA = 14, 48
local spacingOriginals = setmetatable({}, {__mode = 'k'})

local function shiftPos(t, key, dx, dy)
	local el = t[key]
	if not el or not el.pos then return end
	local p = utils:coord(el.pos)
	el.pos = L{ p.x + dx, p.y + dy }
end

local function applySpacing(layout)
	local li = layout and layout.listItem
	if not li then return 0 end
	if not spacingOriginals[layout] then
		local o = { rowHeight = layout.rowHeight, columnWidth = layout.columnWidth, pos = {}, size = {} }
		for _, k in ipairs({'hp', 'mp', 'tp', 'range', 'jobIcon', 'txtJob', 'txtSubJob', 'leader'}) do
			if li[k] then o.pos[k] = li[k].pos end
		end
		for _, k in ipairs({'hover', 'cursor'}) do
			if li[k] then o.size[k] = li[k].size end
		end
		spacingOriginals[layout] = o
	end
	local o = spacingOriginals[layout]
	layout.rowHeight, layout.columnWidth = o.rowHeight, o.columnWidth
	for k, v in pairs(o.pos) do li[k].pos = v end
	for k, v in pairs(o.size) do li[k].size = v end

	local mode = 'normal'   -- line and wide were tried and set aside; kept here switched off
	if mode == 'line' then
		local d, half = LINE_EXTRA, LINE_EXTRA / 2
		layout.rowHeight = o.rowHeight + d
		for _, k in ipairs({'hp', 'mp', 'tp', 'range'}) do shiftPos(li, k, 0, d) end
		for _, k in ipairs({'jobIcon', 'txtJob', 'txtSubJob', 'leader', 'buffIcons'}) do shiftPos(li, k, 0, half) end
		for _, k in ipairs({'hover', 'cursor'}) do
			if li[k] and li[k].size then local s = utils:coord(li[k].size); li[k].size = L{ s.x, s.y + d } end
		end
		local a, n = li.txtAction, li.txtName
		if a and n then
			local np = utils:coord(n.pos)
			a.startX = np.x
			a.pos = L{ np.x, np.y + 17 }
			a.size = 11
			a.ownLine = true
		end
		return 0
	elseif mode == 'wide' then
		local w = WIDE_EXTRA
		layout.columnWidth = o.columnWidth + w
		shiftPos(li, 'mp', w / 2, 0)
		shiftPos(li, 'tp', w, 0)
		for _, k in ipairs({'hover', 'cursor'}) do
			if li[k] and li[k].size then local s = utils:coord(li[k].size); li[k].size = L{ s.x + w, s.y } end
		end
		if li.txtAction then
			li.txtAction.startX = (li.txtAction.startX or 0) + w
			shiftPos(li, 'txtAction', w, 0)
			li.txtAction.ownLine = nil
		end
		shiftPos(li, 'txtZone', w, 0)
		return w
	end
	if li.txtAction then
		-- an action written below the name, not beside it, can't run into it: long names stay whole
		local a, n = li.txtAction, li.txtName
		a.ownLine = n and utils:coord(a.pos).y >= utils:coord(n.pos).y + (tonumber(n.size) or 0) * 1.3 or nil
	end
	return 0
end

local TIMER_ICON_GAP = 0   -- the timers fit inside their icons, so no extra room is needed
-- solo card (//xp solo on|off): only you in the party. The job picture is doubled and reaches up into the box's
-- extra height; everything else on your row is squeezed a little (positions and size) to fit beside it, so the
-- box keeps its usual width.
local SOLO_SHIFT = 36
local SOLO_NARROW = 300              -- the solo card's right edge on a narrow layout (ffxi2)
local SOLO_LEFT = -16                -- the solid box's left edge
local soloOriginals = setmetatable({}, {__mode = 'k'})
local SOLO_KEYS = {'txtJob', 'txtSubJob', 'txtName', 'hp', 'mp', 'tp', 'range', 'txtAction', 'txtZone', 'hover', 'cursor', 'buffIcons'}

-- returns the factor the row was squeezed by (1 = not solo) and where your name now starts
local function applySolo(layout, on, boxRight)
	local li = layout and layout.listItem
	if not li then return 1, 95 end
	if not soloOriginals[layout] then
		local o = { jobPos = li.jobIcon and li.jobIcon.pos, jobScale = li.jobIcon and li.jobIcon.scale, pos = {}, scale = {} }
		for _, k in ipairs(SOLO_KEYS) do
			if li[k] then o.pos[k] = li[k].pos; o.scale[k] = li[k].scale end
		end
		if li.leader then o.pos.leader = li.leader.pos end
		soloOriginals[layout] = o
	end
	local o = soloOriginals[layout]
	if li.jobIcon then li.jobIcon.pos, li.jobIcon.scale = o.jobPos, o.jobScale end
	-- txtAction, txtZone and buffIcons positions were already reset by applyBuffSide / applyActionColumn
	for _, k in ipairs({'txtJob', 'txtSubJob', 'txtName', 'hp', 'mp', 'tp', 'range', 'leader', 'hover', 'cursor'}) do
		if li[k] then li[k].pos = o.pos[k] end
	end
	for k, v in pairs(o.scale) do li[k].scale = v end

	local nameX = li.txtName and utils:coord(li.txtName.pos).x or 95
	if not on then return 1, nameX end

	if li.jobIcon then
		local jp = utils:coord(o.jobPos)
		li.jobIcon.pos = L{ jp.x, jp.y - 38 }
		li.jobIcon.scale = L{ 2, 2 }
	end
	-- the leader mark keeps to the picture's top left corner (it moves up with the bigger picture)
	if li.leader and o.pos.leader then
		local lp = utils:coord(o.pos.leader)
		li.leader.pos = L{ lp.x, lp.y - 38 }
	end
	local newLeft = SOLO_LEFT + SOLO_SHIFT
	local k = (boxRight - newLeft) / (boxRight - SOLO_LEFT)
	local function squeeze(x) return newLeft + (x - SOLO_LEFT) * k end
	for _, key in ipairs(SOLO_KEYS) do
		local el = li[key]
		local skipLeftBuffs = (key == 'buffIcons' and (Settings.buffsLeft or el and el.alignRight))   -- buffs on the left sit outside the box
		if el and el.pos and not skipLeftBuffs then
			local p = utils:coord(el.pos)
			el.pos = L{ squeeze(p.x), p.y }
			local sc = el.scale and utils:coord(el.scale) or { x = 1, y = 1 }
			el.scale = L{ sc.x * k, sc.y * k }
		end
	end
	if li.txtAction and li.txtAction.startX then li.txtAction.startX = squeeze(li.txtAction.startX) end
	-- the smaller row brings the job text close to the HP bar: lift it a little
	for _, key in ipairs({'txtJob', 'txtSubJob'}) do
		if li[key] and li[key].pos then local p = utils:coord(li[key].pos); li[key].pos = L{ p.x, p.y - 3 } end
	end
	return k, squeeze(nameX)
end

-- big portraits (//xp portraits big|small), added by Draylo: in a party (not the solo card) the job picture grows
-- to a framed portrait. The rows get taller to fit it, everything else on the row moves down to stay centred, and
-- is squeezed a little to the right (like the solo card), so the box keeps its usual width. The frame itself is
-- drawn by uiListItem (listItem.portraitFrame tells it to). Runs after applySolo, which resets what it changes.
local PORTRAIT_SCALE = 1.75          -- 36 -> 63 pixels
local PORTRAIT_EXTRA = 20            -- extra row height
local function applyPortraits(layout, on, boxRight, narrow)
	local li = layout and layout.listItem
	if not li then return end
	li.portraitFrame = on or nil
	if not on or not li.jobIcon or not li.jobIcon.pos then return 0 end
	local jp = utils:coord(li.jobIcon.pos)
	local base = 36
	local was = li.jobIcon.scale and utils:coord(li.jobIcon.scale).x or 1      -- (ffxi2 has smaller pictures)
	local grow = math.floor(base * PORTRAIT_SCALE - base * was + 0.5)  -- 27 pixels wider and taller
	local shift = grow                                                 -- room for the wider picture and its frame
	local rh = tonumber(layout.rowHeight) or 46
	local extra = math.max(PORTRAIT_EXTRA, 66 - rh)
	local down = extra / 2
	layout.rowHeight = rh + extra
	li.jobIcon.pos = L{ jp.x - 3, jp.y - 2 }
	li.jobIcon.scale = L{ PORTRAIT_SCALE, PORTRAIT_SCALE }
	if li.leader and li.leader.pos then
		local lp = utils:coord(li.leader.pos)
		li.leader.pos = L{ lp.x - 3, lp.y - 2 }
	end
	local newLeft = SOLO_LEFT + shift
	local k = (boxRight - newLeft) / (boxRight - SOLO_LEFT)
	local wider = 0
	if narrow then                                                     -- a narrow list has no room to squeeze: it gets wider
		k, wider = 1, shift
		layout.columnWidth = (tonumber(layout.columnWidth) or 168) + shift
		for _, im in ipairs({'imgTop', 'imgMid', 'imgBottom'}) do
			local b = layout.background and layout.background[im]
			if b and b.size then local s = utils:coord(b.size); b.size = L{ s.x + shift, s.y } end
		end
	end
	local function squeeze(x) return newLeft + (x - SOLO_LEFT) * k end
	for _, key in ipairs(SOLO_KEYS) do
		local el = li[key]
		local leftBuffs = (key == 'buffIcons' and (Settings.buffsLeft or el and el.alignRight))   -- buffs on the left sit outside the box
		if el and el.pos then
			local p = utils:coord(el.pos)
			if key == 'hover' or key == 'cursor' then
				el.pos = L{ p.x, p.y }
				if el.size then local s = utils:coord(el.size); el.size = L{ s.x + wider, s.y + extra } end
			elseif leftBuffs then
				el.pos = L{ p.x, p.y + down }
			else
				el.pos = L{ squeeze(p.x), p.y + down }
				local sc = el.scale and utils:coord(el.scale) or { x = 1, y = 1 }
				el.scale = L{ sc.x * k, sc.y * k }
			end
		end
	end
	if li.txtAction and li.txtAction.startX then li.txtAction.startX = squeeze(li.txtAction.startX) end
	return wider
end

local function applyBuffSide(layout)
	local b = layout and layout.listItem and layout.listItem.buffIcons
	if not b then return end
	if not buffOriginals[b] then
		buffOriginals[b] = {alignRight = b.alignRight, pos = b.pos, numIconsByRow = b.numIconsByRow, offsetByRow = b.offsetByRow, spacing = b.spacing}
	end
	local o = buffOriginals[b]
	-- buff timers on (//xp timers): a few units between icons, so each icon's countdown has room of its own
	b.spacing = o.spacing
	if Settings.buffTimers and o.spacing then
		local s = utils:coord(o.spacing)
		b.spacing = L{ s.x + TIMER_ICON_GAP, s.y }
	end
	if Settings.buffsLeft and not o.alignRight then -- a layout that already grows its icons leftwards (xiv_mirror) is left alone
		-- with alignRight, the icons end (maxIcons - perRow) icons left of pos; place pos so they end at BUFFS_LEFT_EDGE
		local size = utils:coord(b.size)
		local spacing = utils:coord(b.spacing)
		local maxIcons = math.min(const.maxBuffs, BUFFS_PER_ROW * 2)
		b.alignRight = true
		b.numIconsByRow = L{ BUFFS_PER_ROW, BUFFS_PER_ROW }
		b.offsetByRow = L{ 0, 0 }
		b.pos = L{ BUFFS_LEFT_EDGE + (maxIcons - BUFFS_PER_ROW) * (size.x + spacing.x), utils:coord(o.pos).y }
	elseif Settings.buffsAlignRight and o.alignRight then
		b.alignRight, b.numIconsByRow, b.offsetByRow = false, o.numIconsByRow, o.offsetByRow
		b.pos = L{ (tonumber(layout.columnWidth) or 0) + BUFFS_RIGHT_GAP, utils:coord(o.pos).y }
	else
		b.alignRight, b.pos, b.numIconsByRow, b.offsetByRow = o.alignRight, o.pos, o.numIconsByRow, o.offsetByRow
	end
end

function uiView:init(model, isUiLocked)
	if isUiLocked == nil then isUiLocked = true end

	if self.super:init() then
		self.model = model
		self.isUiLocked = isUiLocked

		self.partyLists = T{} -- UI elements for each party

		self:reload()
	end
end

function uiView:reload()
	self:clearChildren(true) -- destroy previously loaded UI

	self.lastPartyIndex = 2
	if Settings.hideAlliance then
		self.lastPartyIndex = 0
	end

	checkLayout(Settings.layout)
	self.layout, self.layoutAlliance = loadLayout(Settings.layout)
	-- (draylo.20) the solid box is measured for a list 410 wide: on a narrow one (ffxi2) it ends where that one ends
	local own = tonumber(self.layout.partyList.columnWidth) or 410
	local narrow = own < WIDE_LIST
	-- (draylo.12) the look settings first: everything below builds on the sizes they set
	local lookExtra = look.apply(self.layout.partyList)  -- (the alliance lists keep their own small look)
	applyBuffSide(self.layout.partyList)
	applyActionColumn(self.layout.partyList)
	uiPartyList.extraRight = applySpacing(self.layout.partyList)   -- the solid box grows with a wider list
		+ (narrow and own - 410 or Settings.buffsLeft and ACTION_BOX_EXTRA or 0)      -- ...and with room for long actions
		+ lookExtra                                                 -- ...and with longer or shorter bars, or compact mode
	-- solo card: decided from the main party's size right now (the list rebuilds itself when that changes)
	local soloNow = false
	if Settings.soloCard ~= false and self.model and self.model.parties and self.model.parties[0] then
		local n = 0
		for i = 0, 5 do if self.model.parties[0][i] then n = n + 1 end end
		soloNow = (n == 1)
	end
	uiPartyList.soloOn = soloNow
	if soloNow and narrow then uiPartyList.extraRight = math.max(uiPartyList.extraRight, SOLO_NARROW - 402) end      -- room for the target's name
	local _, soloNameX = applySolo(self.layout.partyList, soloNow, 402 + uiPartyList.extraRight)
	uiPartyList.soloTextX = soloNameX           -- the target's name lines up with your name
	uiPartyList.extraRight = uiPartyList.extraRight
		+ (applyPortraits(self.layout.partyList, Settings.portraits and not soloNow, 402 + uiPartyList.extraRight, narrow) or 0)
	look.placeUnder(self.layout.partyList)
	if self.layoutAlliance ~= self.layout then
		applyBuffSide(self.layoutAlliance.partyList)
		applyActionColumn(self.layoutAlliance.partyList)
		applySpacing(self.layoutAlliance.partyList)
	end

	for i = 0, self.lastPartyIndex do
		self.partyLists[i] = self:addChild(uiPartyList.new(
			i == 0 and self.layout.partyList or self.layoutAlliance.partyList, -- lua style ternary operator
			i,
			self.model,
			self.isUiLocked))
	end

	-- initialize UI, as there is no parent element to call these for us
	self:layoutElement()
	self:createPrimitives()
	local menu = package.loaded.xpmenu                         -- (what the Settings window offers goes by the layout)
	if type(menu) == 'table' and menu.refresh then menu.refresh() end
end

function uiView:setModel(model)
	if not self.isEnabled then return end

	self.model = model

	for i = 0, self.lastPartyIndex do
		self.partyLists[i]:setModel(model)
	end
end

function uiView:setUiLocked(isUiLocked)
	if not self.isEnabled then return end

	self.isUiLocked = isUiLocked

	for i = 0, self.lastPartyIndex do
		self.partyLists[i]:setUiLocked(isUiLocked)
	end
end

function uiView:debugSaveLayout()
	if not self.isEnabled then return end

	self.layout:save()
	self.layoutAlliance:save();

	log('Layout saved.')
end

return uiView
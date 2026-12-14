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

-- imports
local classes = require('classes')
local uiContainer = require('uiContainer')
local uiImage = require('uiImage')
local const = require('const')
local utils = require('utils')
local uiText = require('uiText')
local bufftimers = require('bufftimers')
local buffimages = require('buffimages')

-- create the class, derive from uiContainer
local uiBuffIcons = classes.class(uiContainer)

-- see-through box behind the buff icons (added by Draylo, //xp buffbox): hugs however many icons are showing,
-- in the solid box's theme colours; PAD = space round the icons; the inside's opacity is Settings.buffBoxOpacity (0-100, //xp buffbox <0-100>)
local BOX = { PAD = 2, BASE = {12, 14, 20}, LINE = {190, 200, 220} }

function uiBuffIcons:init(layout, player)
	if self.super:init(layout) then
		self.layout = layout
		self.player = player

		self.spacing = utils:coord(layout.spacing)
		self.size = utils:coord(layout.size)

		self.currentBuffs = {}
        self.buffImages = {}

		if not self:validateLayout(self.layout) then
			self.isEnabled = false
			return
		end

		self.maxBuffCount = self:getMaxBuffCount()

		-- the box is made before the icons, so it draws underneath them
		self.boxFill = self:addChild(uiImage.create('', 0, 0, 0, 0))
		self.boxFill:hide(const.visFeature)
		self.boxEdges = {}
		for e = 1, 4 do
			self.boxEdges[e] = self:addChild(uiImage.create('', 0, 0, 0, 0))
			self.boxEdges[e]:hide(const.visFeature)
		end
		self.iconPos = {}

		for i = 1, self.maxBuffCount do
			-- row and column start at index 1
			local row = self:getRow(i)
			if not row then break end -- cut off any icons that exceed row definitions from the layout

			local column = self:getColumn(i, row)
			local iconOffset = tonumber(layout.offsetByRow[row]) * (self.size.x + self.spacing.x)

			local posX = iconOffset + (column - 1) * (self.size.x + self.spacing.x)
			if self.layout.alignRight then
				posX = posX - self.maxBuffCount * (self.size.x + self.spacing.x)
			end

			local posY = (row - 1) * self.size.y + (row - 1) * self.spacing.y
			local size = utils:coord(layout.size)
			local color = utils:colorFromHex(layout.color)

			self.iconPos[i] = { posX, posY }
			self.buffImages[i] = self:addChild(uiImage.create('', size.x, size.y, posX, posY))
			self.buffImages[i]:color(color)
			self.buffImages[i]:hide(const.visFeature)
        end

		-- buff timers (//xp timers): a small countdown on each icon, like the game's status icons. Drawn from
		-- ready-made pictures (assets/timers/<text>.png, crisp at this size, unlike tiny text) made after the icons
		-- so they sit on top of them; in the lower right corner, or just above the icon (//xp timers corner|above)
		if Settings.buffTimers then
			self.timerImgs = {}
			for i = 1, self.maxBuffCount do
				local p = self.iconPos[i]
				if not p then break end
				local ty = (Settings.buffTimerPos == 'above') and (p[2] - 11) or (p[2] + self.size.y - 7)
				self.timerImgs[i] = self:addChild(uiImage.create('', 22, 12, p[1] + self.size.x - 21, ty))
				self.timerImgs[i]:hide(const.visFeature)
			end
			self.slotBuff = {}
		end
	end
end

function uiBuffIcons:setPlayer(player)
	self.player = player
end

function uiBuffIcons:validateLayout(layout)
	-- the config library loads lists with single entires as numbers, apply a fix here as the rest of the code expects a list
	local singleEntry = false
	if type(layout.numIconsByRow) == 'number' then
		layout.numIconsByRow = L{ layout.numIconsByRow }
		singleEntry = true
	end
	if type(layout.offsetByRow) == 'number' then
		layout.offsetByRow = L{ layout.offsetByRow }
		singleEntry = true
	end
	if singleEntry then
		warning('To prevent the addon load warning when using a single buff icon row, add an empty row at the end. Example: 32,0')
	end

	-- check that number of rows in both lists is equal
	if layout.numIconsByRow:length() ~= layout.offsetByRow:length() then
		error('Layout invalid! Lists numIconsByRow and offsetByRow must have the same number of entries!')
		return false
	end

	return true
end

-- gets the row index for the specified icon index, returns nil if the icon won't fit in the defined rows
function uiBuffIcons:getRow(iconIndex)
	for row = 1, self.layout.numIconsByRow:length() do
		local numIcons = tonumber(self.layout.numIconsByRow[row]) -- numbers in L{} lists are loaded as strings by the config library

		if iconIndex <= numIcons then return row end
		iconIndex = iconIndex - numIcons
	end

	return nil
end

-- gets the column for the specified icon index, correct row must be set for this icon
function uiBuffIcons:getColumn(iconIndex, row)
	if not row then return nil end

	local column = iconIndex - self:getSumOfPreviousRows(row)
	return column
end

-- gets the sum of all icons in the rows before the specified row
function uiBuffIcons:getSumOfPreviousRows(row)
	local sum = 0
	if row > 1 then
		for r = 1, row - 1 do
			sum = sum + tonumber(self.layout.numIconsByRow[r])
		end
	end

	return sum
end

 -- maximum number of icons we can display, either capped by row definitions or the game's limit of 32
function uiBuffIcons:getMaxBuffCount()
	local count = 0
	for row = 1, self.layout.numIconsByRow:length() do
		local numIcons = tonumber(self.layout.numIconsByRow[row])
		count = count + numIcons
	end

	return math.min(const.maxBuffs, count)
end

-- the see-through box: around the icons that are showing right now, recoloured when the theme changes
function uiBuffIcons:updateBox()
	local x0, y0, x1, y1
	if Settings.buffBox then
		for i = 1, self.maxBuffCount do
			local img, p = self.buffImages[i], self.iconPos[i]
			if img and p and img:getVisibility() then
				x0 = x0 and math.min(x0, p[1]) or p[1]
				y0 = y0 and math.min(y0, p[2]) or p[2]
				x1 = x1 and math.max(x1, p[1] + self.size.x) or p[1] + self.size.x
				y1 = y1 and math.max(y1, p[2] + self.size.y) or p[2] + self.size.y
			end
		end
	end
	-- attached (//xp buffbox attach): with the solid box on, the buff box reaches over to it, like a tab
	-- coming out of the party block, and has no line on the side that joins it
	local joinSide
	if x0 and Settings.buffBoxAttach and Settings.solid then
		-- measured from where the solid box is actually drawn on screen
		local pl = self.parent
		while pl and not pl.solidFill do pl = pl.parent end
		local fill = pl and pl.solidFill
		local sx = self.absoluteScale.x
		if fill and sx and sx > 0 and fill.absolutePos and fill.absoluteWidth and fill.absoluteWidth > 0 then
			local function toLocal(screenX) return math.floor((screenX - self.absolutePos.x) / sx + 0.5) end
			if self.layout.alignRight then
				local lx = toLocal(fill.absolutePos.x) + 1    -- one pixel under the box's edge, so there is no seam
				if lx > x1 then x1 = lx; joinSide = 'right' end
			else
				local rx = toLocal(fill.absolutePos.x + fill.absoluteWidth) - 1
				if rx < x0 then x0 = rx; joinSide = 'left' end
			end
		end
		if uiBuffIcons.debug then
			uiBuffIcons.debug = false
			log(('buffbox attach: fill %s, fillX %s, fillW %s, myX %s, scale %s, icons %s..%s, join %s'):format(
				tostring(fill ~= nil), tostring(fill and fill.absolutePos and fill.absolutePos.x), tostring(fill and fill.absoluteWidth),
				tostring(self.absolutePos.x), tostring(sx), tostring(x0), tostring(x1), tostring(joinSide)))
		end
	end
	local sig = x0 and table.concat({ x0, y0, x1, y1, tostring(Settings.solidTheme), tostring(Settings.buffBoxTheme), tostring(Settings.buffBoxOpacity), tostring(joinSide) }, ',') or 'off'
	if sig == self.boxSig then return end
	self.boxSig = sig

	local on = x0 ~= nil
	self.boxFill:visible(on, const.visFeature)
	for e = 1, 4 do self.boxEdges[e]:visible(on, const.visFeature) end
	if not on then return end

	-- its own theme (//xp buffbox theme <name>), or the solid box's when none is set
	local themes = require('solidthemes')
	local bt = Settings.buffBoxTheme
	local theme = (bt and bt ~= '' and bt ~= 'order' and themes[bt]) or themes[Settings.solidTheme or ''] or {}
	local bg, line = theme.bg or BOX.BASE, theme.border or BOX.LINE
	local x, y = x0 - BOX.PAD, y0 - BOX.PAD
	local w, h = x1 - x0 + 2 * BOX.PAD, y1 - y0 + 2 * BOX.PAD
	if joinSide == 'right' then w = x1 - x end             -- joined side: no padding past the party box's edge
	if joinSide == 'left' then x = x0; w = x1 + BOX.PAD - x0 end
	self.boxFill:color(bg[1], bg[2], bg[3])
	local pct = math.max(0, math.min(100, tonumber(Settings.buffBoxOpacity) or 55))
	local fill = math.floor(255 * pct / 100 + 0.5)
	local edge = math.min(255, fill + 60)   -- the border line stays a little stronger than the inside
	self.boxFill:alpha(fill)
	self.boxFill:pos(x, y)
	self.boxFill:size(w, h)
	local edges = { {x, y, w, 1}, {x, y + h - 1, w, 1}, {x, y + 1, 1, h - 2}, {x + w - 1, y + 1, 1, h - 2} }
	if joinSide == 'right' then edges[4] = nil elseif joinSide == 'left' then edges[3] = nil end
	for e = 1, 4 do
		local img, r = self.boxEdges[e], edges[e]
		img:visible(r ~= nil, const.visFeature)
		if r then
			img:color(line[1], line[2], line[3])
			img:alpha(math.floor(edge * ((line[4] or 255) / 255)))
			img:pos(r[1], r[2])
			img:size(r[3], r[4])
		end
	end
end

-- the countdowns: redrawn once a second, or when the buffs or anyone's timer data change
function uiBuffIcons:updateTimers()
	if not self.timerImgs then return end
	local sig = os.time() .. '|' .. bufftimers.version .. '|' .. tostring(Settings.buffTimerMode) .. tostring(Settings.buffTimerList)
	if sig == self.timerSig then return end
	self.timerSig = sig

	local name = self.player and self.player.name
	for i, img in ipairs(self.timerImgs) do
		local s = self.slotBuff[i]
		local text
		if s and bufftimers.wanted(s[1]) then
			local left = bufftimers.remaining(name, s[1], s[2])
			if left then text = bufftimers.format(left) end   -- minutes white, the last minute in yellow seconds, red under 10 (in the pictures)
		end
		if text then img:path('assets/timers/' .. text .. '.png') end
		img:visible(text ~= nil, const.visFeature)
	end
end

function uiBuffIcons:update()
	if not self.isEnabled then return end

	local buffs = self.player.filteredBuffs
	if not buffs or self.player.isOutsideZone then
		buffs = T{}
	end

	if not table.equals(buffs, self.currentBuffs) then
		self.currentBuffs = table.copy(buffs)

		-- which copy of a buff each entry is (several songs can share one buff ID), for the timers
		local occ, seen = {}, {}
		for k = 1, buffs:length() do
			local id = buffs[k]
			seen[id] = (seen[id] or 0) + 1
			occ[k] = seen[id]
		end

		for i = 1, self.maxBuffCount do -- iterate through all images
			local buff
			local bufIndex
			local image = self.buffImages[i]

			-- right aligned: find the index of the buff to place in the current image
			if self.layout.alignRight then
				local row = self:getRow(i)
				if not row then break end -- cut off any icons that exceed row definitions from the layout

				local numIcons = self.layout.numIconsByRow[row] -- maximum number of icons that fit in this row
				local sumPreviousRows = self:getSumOfPreviousRows(row)

				local totalBuffCount = math.min(buffs:length(), self.maxBuffCount) -- total number of active buffs to display
				local buffCountInRow = math.min(totalBuffCount - sumPreviousRows, numIcons) -- number of active buffs to display in current row

				local indexOffset = buffCountInRow - numIcons -- offset between image index and buff index
				local index = i + indexOffset

				if index - sumPreviousRows > 0 then -- make sure that the indexOffset doesn't push us to the previous rows
					buff = buffs[index]
					bufIndex = index
				else
					buff = nil -- clear the image
				end
			else -- left aligned: buff index = image index
				buff = buffs[i]
				bufIndex = i
			end

			if self.slotBuff then self.slotBuff[i] = buff and { buff, occ[bufIndex] or 1 } or nil end
			self.timerSig = nil

			if buff then
				image:path(buffimages.path(self.layout.path, buff)) -- the game's own icon for buffs the pack lacks
				image:show(const.visFeature)
			else
				image:path('')
				image:hide(const.visFeature)
			end
		end
	end

	self:updateBox()
	self:updateTimers()

	self.super:update()
end

return uiBuffIcons
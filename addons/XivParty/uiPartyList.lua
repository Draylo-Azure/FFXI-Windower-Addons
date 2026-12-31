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
local uiBackground = require('uiBackground')
local uiListItem = require('uiListItem')
local uiImage = require('uiImage')
local const = require('const')
local utils = require('utils')
local solidThemes = require('solidthemes')
local uiText = require('uiText')

-- create the class
local uiPartyList = classes.class(uiContainer)

-- Solid background (added by Draylo): a fully opaque box behind the whole list, so it can sit on top of the
-- game's own party list and hide it (//xp solid on|off, //xp cover, //xp theme <name>|next|prev).
-- Box edges in the list's own (unscaled) units: from just left of the job picture to just past the TP bar.
local SOLID_LEFT, SOLID_RIGHT, SOLID_TOP, SOLID_BOTTOM = -16, 402, -12, 14
uiPartyList.SOLID_LEFT, uiPartyList.SOLID_RIGHT, uiPartyList.SOLID_BOTTOM = SOLID_LEFT, SOLID_RIGHT, SOLID_BOTTOM

-- solo card (added by Draylo, //xp solo on|off): with only you in the party the list becomes taller, so the box
-- always hides the game's target box above its party list; the job picture is doubled and your target's name and
-- HP fill the space. uiView sets uiPartyList.soloOn (and the layout changes) when it builds the list.
uiPartyList.SOLO_TOP = 40           -- how much taller the box is when solo
uiPartyList.soloOn = false
uiPartyList.PAIR_TOP = 16           -- how much taller the box is with two in the party
uiPartyList.TAB_W, uiPartyList.TAB_H = 230, 28   -- the target tab above the box in a party
uiPartyList.SOLO_NOTCH = 82         -- solo with a menu open: how wide the raised part beside the picture stays

-- is one of the game's menus open (its spell list, for example, puts an MP cost box just above its party list)
local function gameMenuOpen()
	-- off unless asked for (//xp menuroom on): the game also reports its target window as an open menu, so
	-- this fires whenever you are engaged too
	if not Settings.menuRoom then return false end
	local ok, info = pcall(windower.ffxi.get_info)
	if not (ok and info and info.menu_open) then return false end
	-- picking a target for a spell or ability also counts as a menu to the game, but then the game shows its
	-- target box right here (which should stay covered), not a menu's info box
	if windower.ffxi.get_mob_by_target('st') then return false end
	return true
end
uiPartyList.gameMenuOpen = gameMenuOpen

local isDebug = false

local resX = windower.get_windower_settings().ui_x_res
local resY = windower.get_windower_settings().ui_y_res

function uiPartyList:init(layout, partyIndex, model, isUiLocked)
	if self.super:init() then
		self.layout = layout
		self.partyIndex = partyIndex
		self.model = model
		self.isUiLocked = isUiLocked -- blocks mouse drag and scale

		self.listItems = T{} -- ordered list by party list position, index range 0..5

		local scale = Settings:getUiScale(self.partyIndex)
		local pos = Settings:getUiPosition(self.partyIndex)

		local saveSettings = false
		local isMainParty = partyIndex == 0

		-- initialize the UI scale based on the screen resolution
		if scale.x == 0 and scale.y == 0 then
			scale.x = utils:round(resY / const.baseResY, 2)
			scale.y = scale.x

			if isMainParty then
				log('Initializing UI scale: ' .. scale.x)
				log('Type "//xp setup" to change UI position and scale using drag & drop and the mouse wheel.')
			end

			Settings:setUiScale(scale.x, scale.y, self.partyIndex)
			saveSettings = true
		end

		-- UI out of bounds check
		if pos.x >= resX then
			pos.x = resX - layout.columns * layout.columnWidth * scale.x

			log('UI out of bounds! Adjusting \'' .. Settings:partyIndexToName(self.partyIndex) .. '\' X position to ' .. tostring(pos.x))
			Settings:setUiPosition(pos.x, pos.y, self.partyIndex)
			saveSettings = true
		end

		if pos.y >= resY then
			pos.y = resY - layout.rows * layout.rowHeight * scale.y

			log('UI out of bounds! Adjusting \'' .. Settings:partyIndexToName(self.partyIndex) .. '\' Y position to ' .. tostring(pos.y))
			Settings:setUiPosition(pos.x, pos.y, self.partyIndex)
			saveSettings = true
		end

		if saveSettings then
			Settings:save()
		end

        self.posX = pos.x
        self.posY = pos.y
		self.scaleX = scale.x
		self.scaleY = scale.y

		-- solid box: made before the background and the rows, so everything else draws on top of it
		self.solidFill = self:addChild(uiImage.create())
		self.solidNotch = self:addChild(uiImage.create())     -- the raised part beside the picture (solo, menu open)
		self.solidEdges = {}
		for i = 1, 6 do self.solidEdges[i] = self:addChild(uiImage.create()) end
		self.solidSig = nil

		self.background = self:addChild(uiBackground.new(layout.background))
		self.bgPos = utils:coord(layout.background.pos)

		-- your target's name, HP % and an HP bar (main list only): solo, in the extra space at the top; in a party,
		-- smaller, on a little tab sitting on the box's top border at the right
		if partyIndex == 0 then
			local big = uiPartyList.soloOn
			local nameSize, smallSize = big and 13 or 11, big and 10 or 9
			if not big then
				self.tabFill = self:addChild(uiImage.create())
				self.tabEdges = {}
				for i = 1, 3 do self.tabEdges[i] = self:addChild(uiImage.create()) end
				self.tabFill:hide(const.visFeature)
				for i = 1, 3 do self.tabEdges[i]:hide(const.visFeature) end
			end
			self.soloBarBg = self:addChild(uiImage.create())
			self.soloBarBg:color(0, 0, 0)
			self.soloBarBg:alpha(150)
			self.soloBar = self:addChild(uiImage.create())
			self.soloName = self:addChild(uiText.new({ enabled = true, pos = L{ 0, 0 }, font = 'Arial', size = nameSize,
				color = '#FFFFFFFF', stroke = '#000000C0', strokeWidth = 2 }))
			self.soloHpp = self:addChild(uiText.new({ enabled = true, alignRight = true, pos = L{ 0, 0 }, font = 'Arial', size = nameSize,
				color = '#FFFFFFFF', stroke = '#000000C0', strokeWidth = 2 }))
			-- distance on the left of the name, the target's ID (its index, in hex like the game's own tools) on its right
			self.soloDist = self:addChild(uiText.new({ enabled = true, alignRight = true, pos = L{ 0, 0 }, font = 'Arial', size = smallSize,
				color = '#C8CDD8FF', stroke = '#000000C0', strokeWidth = 2 }))
			self.soloId = self:addChild(uiText.new({ enabled = true, pos = L{ 0, 0 }, font = 'Arial', size = smallSize,
				color = '#9AA3B5FF', stroke = '#000000C0', strokeWidth = 2 }))
			for _, e in ipairs({ self.soloBarBg, self.soloBar, self.soloName, self.soloHpp, self.soloDist, self.soloId }) do e:hide(const.visFeature) end
		end
		self.soloSince, self.soloSeen = nil, nil

		self.imgMouse = self:addChild(uiImage.create())
		self.imgMouse:alpha(isDebug and 32 or 0)
		self.dragged = nil
		self.pressed = nil

		self.isCtrlDown = false

		-- register windower event handlers
		self.keyboardHandlerId = windower.register_event('keyboard', function(key, down)
			self:handleWindowerKeyboard(key, down)
		end)

		self.mouseHandlerId = windower.register_event('mouse', function(type, x, y, delta, blocked)
			return self:handleWindowerMouse(type, x, y, delta, blocked)
		end)
	end
end

function uiPartyList:dispose()
	if not self.isEnabled then return end

    windower.unregister_event(self.keyboardHandlerId)
    windower.unregister_event(self.mouseHandlerId)

	self.listItems:clear()

	self.super:dispose()
end

function uiPartyList:setModel(model)
	self.model = model
end

function uiPartyList:setUiLocked(isUiLocked)
	if not self.isEnabled then return end

	self.isUiLocked = isUiLocked
	for item in self.listItems:it() do
		item:setUiLocked(isUiLocked)
	end
end

function uiPartyList:update()
	if not self.isEnabled then return end

	local index = self.partyIndex
	if self.partyIndex > 0 and Settings.swapSingleAlliance and not self.model:hasAlliance2Members() then
		if self.partyIndex == 1 then -- swap index 1 and 2
			index = 2
		else
			index = 1
		end
	end

	-- update list items
	for i = 0, 5 do
		local player = self.model.parties[index][i]
		local item = self.listItems[i]

		if player then
			if not item then
				item = self:addChild(uiListItem.new(self.layout.listItem, player, self.isUiLocked, self.layout.columnWidth, self.layout.rowHeight))
				self.listItems[i] = item
			else
				item:setPlayer(player)
			end
		elseif item then
			item:dispose()
			self:removeChild(item)
			self.listItems[i] = nil
		end
	end

	local partySettings = Settings:getPartySettings(self.partyIndex)

	-- update the background
	local count = self.listItems:length()
	local rowCount = math.floor((count - 1) / self.layout.columns) + 1
	-- (draylo.16) empty rows only in a party: one row while you're on your own. Shrinking waits a moment, as zoning can briefly show you alone
	if self.partyIndex == 0 and count > 1 then self.partyAt = os.clock() end
	local alone = self.partyIndex == 0 and count == 1 and Settings.emptyRowsSolo == false
		and not (self.partyAt and os.clock() - self.partyAt < 1.5)
	if partySettings.showEmptyRows and not alone then
		rowCount = self.layout.rows
	end
	local contentHeight = rowCount * self.layout.rowHeight + (rowCount - 1) * partySettings.itemSpacing

	self.background:setContentHeight(contentHeight)
	self.background:visible(count > 0 and not Settings.solid, const.visFeature) -- with the solid box on, the see-through background steps aside
	self.imgMouse:size(self.layout.columns * self.layout.columnWidth, rowCount * self.layout.rowHeight)

	-- bottom alignment
	local alignBottomAdjustY = 0
	if partySettings.alignBottom then
		alignBottomAdjustY = -rowCount * self.layout.rowHeight
	end

	self.background:pos(self.bgPos.x, self.bgPos.y + alignBottomAdjustY)
	self.imgMouse:pos(0, alignBottomAdjustY)

	self.rowsShown = count
	self:updateSolid(count > 0, alignBottomAdjustY, contentHeight)
	self:updateSoloTarget(alignBottomAdjustY)
	self:checkSolo(count)

	-- update the grid
	for i = 0, 5 do
		local item = self.listItems[i]
		if item then
			local row = math.floor(i / self.layout.columns)
    		local column = i % self.layout.columns

			local x = column * (self.layout.columnWidth + partySettings.itemSpacing)
			local y = row * (self.layout.rowHeight + partySettings.itemSpacing)

			item:pos(x, y + alignBottomAdjustY)
		end
	end

	self.super:update()
end

-- solo card: rebuild the list (once it has been steady for a moment) when you go from solo to a party or back
function uiPartyList:checkSolo(count)
	if self.partyIndex ~= 0 then return end
	local solo = (count == 1) and Settings.soloCard ~= false
	if solo == uiPartyList.soloOn then self.soloSince, self.soloSent = nil, nil return end
	-- leaving solo (a trust or player joined): switch straight away, so the solo card's big picture doesn't hang
	-- around for a moment with the new member squeezed under it. Going back to solo still waits, as zoning can
	-- briefly show you alone.
	if not solo then
		if not self.soloSent or os.clock() - self.soloSent > 1 then
			self.soloSent = os.clock()
			windower.send_command('xp solorefresh')
		end
		return
	end
	if self.soloSeen ~= solo then self.soloSeen, self.soloSince = solo, os.clock() return end
	if self.soloSince and os.clock() - self.soloSince > 1.5 then
		self.soloSince = nil
		windower.send_command('xp solorefresh')
	end
end

-- solo card: the target's name (coloured like the game's: yellow unclaimed, red yours or your party's, purple
-- someone else's, white anything that isn't a monster), its HP % and a bar, in the space above your row
function uiPartyList:updateSoloTarget(adjustY)
	if not self.soloName then return end
	-- what to show: the target you're picking with the cursor right now, else your target unless that's yourself,
	-- else the monster you're fighting
	local mob = windower.ffxi.get_mob_by_target('st')
	if not mob then
		local tgt = windower.ffxi.get_mob_by_target('t')
		local me = windower.ffxi.get_mob_by_target('me')
		if tgt and not (me and tgt.id == me.id) then mob = tgt
		else mob = windower.ffxi.get_mob_by_target('bt') or tgt end
	end
	-- steps aside while one of the game's menus is open (its info box sits right here)
	local show = mob ~= nil and Settings.solid and self.solidTopNow ~= nil and not gameMenuOpen()
	for _, e in ipairs({ self.soloBarBg, self.soloBar, self.soloName, self.soloHpp, self.soloDist, self.soloId }) do e:visible(show, const.visFeature) end
	if self.tabFill then
		self.tabFill:visible(show, const.visFeature)
		for i = 1, 3 do self.tabEdges[i]:visible(show and self.tabBorder == true, const.visFeature) end
	end
	if not show then self.soloSig = nil return end

	local boxRight = SOLID_RIGHT + (uiPartyList.extraRight or 0)
	-- how wide a text came out (known once it has been drawn), in the list's own units
	local function widthOf(t, guess)
		if t and t.wrappedText then
			local w = t.wrappedText:extents()
			local sx = self.absoluteScale and self.absoluteScale.x or 1
			if w and w > 0 and sx > 0 then return math.floor(w / sx + 0.5) end
		end
		return guess
	end
	local nameW = widthOf(self.soloName, 0)
	local x0, right, y, barY, barH
	if self.tabFill then
		-- party: the tab sits on top of the box's border, at its right end. A long name widens it to the left,
		-- up to the box's own width, so the name, its ID and the HP % all fit
		local TH = uiPartyList.TAB_H
		local need = 36 + nameW + 6 + widthOf(self.soloId, 26) + 12 + widthOf(self.soloHpp, 34) + 8
		local TW = math.max(uiPartyList.TAB_W, math.min(need, math.max(240, boxRight - SOLID_LEFT)))
		local tabX, tabY = boxRight - TW, self.solidTopNow - TH
		x0, right, y = tabX + 36, boxRight - 8, tabY + 2
		barY, barH = tabY + TH - 7, 4
		self:drawTab(tabX, tabY, TW, TH)
	else
		x0 = uiPartyList.soloTextX or 131
		right = boxRight - 10
		y = adjustY + SOLID_TOP - uiPartyList.SOLO_TOP + 6
		barY, barH = y + 22, 7
	end
	local hpp = mob.hpp or 0

	local dist = mob.distance and math.sqrt(mob.distance) or 0
	local distText = ('%.1f'):format(dist)
	-- (where the name ends, so the ID can follow it: measured above)
	local sig = table.concat({ tostring(mob.id), tostring(mob.name), hpp, tostring(mob.claim_id), tostring(mob.spawn_type), x0, right, y, distText, nameW, tostring(Settings.solidTheme) }, ',')
	if sig == self.soloSig then return end
	self.soloSig = sig

	local r, g, b = 255, 255, 255
	if mob.spawn_type == 16 then
		if not mob.claim_id or mob.claim_id == 0 then r, g, b = 255, 240, 140
		else
			local mine = false
			local party = windower.ffxi.get_party()
			for _, k in ipairs({'p0', 'p1', 'p2', 'p3', 'p4', 'p5', 'a10', 'a11', 'a12', 'a13', 'a14', 'a15', 'a20', 'a21', 'a22', 'a23', 'a24', 'a25'}) do
				local m = party and party[k]
				if m and (m.id or (m.mob and m.mob.id)) == mob.claim_id then mine = true end
			end
			if mine then r, g, b = 255, 120, 110 else r, g, b = 220, 140, 255 end
		end
	end

	self.soloName:update(mob.name or '')
	self.soloName:color(r, g, b)
	self.soloName:pos(x0, y)
	self.soloHpp:update(hpp .. '%')
	self.soloHpp:pos(right, y)
	self.soloDist:update(distText)
	-- white within melee reach (its size plus a little), soft grey within spell range, dim grey beyond
	local reach = (tonumber(mob.model_size) or 2) + 3
	if dist <= reach then self.soloDist:color(255, 255, 255)
	elseif dist <= 21 then self.soloDist:color(160, 168, 182)
	else self.soloDist:color(95, 100, 112) end
	local smallDy = self.tabFill and 2 or 3
	self.soloDist:pos(x0 - 6, y + smallDy)
	self.soloId:update(mob.index and ('%03X'):format(mob.index) or '')
	self.soloId:pos(x0 + nameW + 6, y + smallDy)
	self.soloId:visible(nameW > 0, const.visFeature)

	local w = right - x0
	self.soloBarBg:pos(x0, barY)
	self.soloBarBg:size(w, barH)
	self.soloBar:pos(x0, barY)
	self.soloBar:size(math.max(0, math.floor(w * hpp / 100)), barH)
	-- green, then yellow under 50 %, red under 25 %
	if hpp < 25 then self.soloBar:color(235, 80, 70) elseif hpp < 50 then self.soloBar:color(240, 200, 70) else self.soloBar:color(110, 210, 110) end
end

-- the target tab's background and border (party), in the solid box's theme; no line along its bottom, where it
-- sits on the box's own border
function uiPartyList:drawTab(x, y, w, h)
	local theme = solidThemes[Settings.solidTheme or ''] or solidThemes.ffwindow
	local sig = table.concat({ x, y, w, h, tostring(Settings.solidTheme) }, ',')
	if sig == self.tabSig then return end
	self.tabSig = sig
	self.tabFill:color(theme.bg[1], theme.bg[2], theme.bg[3])
	self.tabFill:alpha(255)
	self.tabFill:pos(x, y)
	self.tabFill:size(w, h + 1)
	local b = theme.border
	self.tabBorder = b and true or false
	if b then
		local t = b[5]
		local rects = { { x, y, w, t }, { x, y, t, h + t }, { x + w - t, y, t, h + t } }
		for i = 1, 3 do
			local e, r = self.tabEdges[i], rects[i]
			e:color(b[1], b[2], b[3]); e:alpha(b[4]); e:pos(r[1], r[2]); e:size(r[3], r[4])
			e:visible(true, const.visFeature)
		end
	else
		for i = 1, 3 do self.tabEdges[i]:visible(false, const.visFeature) end
	end
end

-- the solid box: on with Settings.solid, coloured by Settings.solidTheme, sized to the rows shown
function uiPartyList:updateSolid(hasRows, adjustY, contentHeight)
	local on = Settings.solid and hasRows
	local theme = solidThemes[Settings.solidTheme or ''] or solidThemes.ffwindow
	local base, bottom = adjustY + SOLID_TOP, adjustY + contentHeight + SOLID_BOTTOM
	local top = base
	local main = self.partyIndex == 0
	-- while one of the game's menus is open, its info box (MP cost, recast...) sits just above its party list:
	-- the extra height steps aside for it
	local menu = main and (uiPartyList.soloOn or self.rowsShown == 2) and gameMenuOpen()
	local notch = nil
	if main and uiPartyList.soloOn then
		top = base - uiPartyList.SOLO_TOP
		-- solo: only the part beside the bigger picture stays raised
		if menu then notch = SOLID_LEFT + uiPartyList.SOLO_NOTCH end
	elseif main and self.rowsShown == 2 and not menu then
		-- two in the party: the game's target box peeks out just above, so the box reaches a little higher
		-- (from three members on, the list is tall enough to cover it anyway)
		top = base - uiPartyList.PAIR_TOP
	end
	-- //xp cover target: while something is targeted, grow upward to hide the game's target box too
	if on and main and not uiPartyList.soloOn and not menu and Settings.coverTarget and windower.ffxi.get_mob_by_target('t') then
		top = math.min(top, base - (tonumber(Settings.coverTargetHeight) or 40))
	end
	local right = SOLID_RIGHT + (uiPartyList.extraRight or 0)   -- wider with //xp actions wide
	self.solidTopNow = on and top or nil                         -- where the target tab sits (party)
	local sig = table.concat({ tostring(on), tostring(Settings.solidTheme), top, base, bottom, right, tostring(notch) }, ',')
	if sig == self.solidSig then return end
	self.solidSig = sig

	local fillTop = notch and base or top
	self.solidFill:visible(on, const.visFeature)
	self.solidNotch:visible(on and notch ~= nil, const.visFeature)
	if on then
		self.solidFill:color(theme.bg[1], theme.bg[2], theme.bg[3])
		self.solidFill:alpha(255)
		self.solidFill:pos(SOLID_LEFT, fillTop)
		self.solidFill:size(right - SOLID_LEFT, bottom - fillTop)
		if notch then
			self.solidNotch:color(theme.bg[1], theme.bg[2], theme.bg[3])
			self.solidNotch:alpha(255)
			self.solidNotch:pos(SOLID_LEFT, top)
			self.solidNotch:size(notch - SOLID_LEFT, base - top + 1)
		end
	end

	-- the border: a plain rectangle, or with a notch, an L shape (six lines)
	local b = theme.border
	local rects = {}
	if on and b then
		local t = b[5]
		if notch then
			rects = {
				{ SOLID_LEFT, top, notch - SOLID_LEFT, t },               -- top of the raised part
				{ notch - t, top, t, base - top + t },                    -- its right side, down to the step
				{ notch - t, base, right - notch + t, t },                -- the step, along the lower top
				{ SOLID_LEFT, bottom - t, right - SOLID_LEFT, t },        -- bottom
				{ SOLID_LEFT, top, t, bottom - top },                     -- left
				{ right - t, base, t, bottom - base },                    -- right
			}
		else
			rects = {
				{ SOLID_LEFT, top, right - SOLID_LEFT, t },
				{ SOLID_LEFT, bottom - t, right - SOLID_LEFT, t },
				{ SOLID_LEFT, top, t, bottom - top },
				{ right - t, top, t, bottom - top },
			}
		end
	end
	for i = 1, #self.solidEdges do
		local e, r = self.solidEdges[i], rects[i]
		e:visible(r ~= nil, const.visFeature)
		if r then
			e:color(b[1], b[2], b[3])
			e:alpha(b[4])
			e:pos(r[1], r[2])
			e:size(r[3], r[4])
		end
	end
end

function uiPartyList:handleWindowerKeyboard(key, down)
    if key == 29 then -- ctrl
        self.isCtrlDown = down
    end
end

-- handle mouse interaction
-- Always draggable: press on the party list and move the mouse a few pixels to drag it.
-- A plain click (no movement) still goes through to the party member, so click-targeting keeps working.
-- Mouse wheel scales the UI while in setup mode, or anytime while holding CTRL.
local covered = require('covered')
local dragThreshold = 4 -- pixels the mouse must move before a press becomes a drag

function uiPartyList:moveTo(x, y)
	local posX = x - self.dragged.x
	local posY = y - self.dragged.y

	if self.isCtrlDown then -- grid snap
		posX = math.floor(posX / 10) * 10
		posY = math.floor(posY / 10) * 10
	end

	if Settings:getPartySettings(self.partyIndex).alignBottom then
		self:pos(posX, posY + self.imgMouse.height)
	else
		self:pos(posX, posY)
	end
end

function uiPartyList:handleWindowerMouse(type, x, y, delta, blocked)
	if blocked then return end
	-- another addon's window is over the list here: its click, not ours
	if not self.dragged and not self.pressed and self.imgMouse:hover(x, y) and covered(type, x, y) then return false end

	-- mouse move
	if type == 0 then
		if self.pressed and not self.dragged then
			if math.abs(x - self.pressed.x) >= dragThreshold or math.abs(y - self.pressed.y) >= dragThreshold then
				self.dragged = { x = self.pressed.x - self.imgMouse.absolutePos.x, y = self.pressed.y - self.imgMouse.absolutePos.y }
			end
		end

		if self.dragged then
			self:moveTo(x, y)
			return true
		end

	-- mouse left click
	elseif type == 1 then
		if self.imgMouse:hover(x, y) then
			self.pressed = { x = x, y = y }
			if not self.isUiLocked then -- setup mode: drag right away
				self.dragged = { x = x - self.imgMouse.absolutePos.x, y = y - self.imgMouse.absolutePos.y }
			end
			return true
		end

	-- mouse left release
	elseif type == 2 then
		if self.dragged then
			Settings:setUiPosition(self.posX, self.posY, self.partyIndex)
			Settings:save()

			self.dragged = nil
			self.pressed = nil
			return true
		end

		-- plain click without dragging: let the party member below handle it (targeting)
		self.pressed = nil
		return false

	-- mouse scroll
	elseif type == 10 then
		if (not self.isUiLocked or self.isCtrlDown) and self.imgMouse:hover(x, y) then
			local sx = math.max(0.25, self.scaleX + delta / 100)
			local sy = math.max(0.25, self.scaleY + delta / 100)
			self:scale(sx, sy)

			Settings:setUiScale(sx, sy, self.partyIndex)
			-- (draylo.14) written to the file once the wheel stops, not on every notch
			self.scaleSaveToken = (self.scaleSaveToken or 0) + 1
			local mine = self.scaleSaveToken
			coroutine.schedule(function()
				if mine == self.scaleSaveToken and Settings then Settings:save() end
			end, 0.6)

			return true
		end
	end

	return false
end

return uiPartyList
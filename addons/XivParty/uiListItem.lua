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
local res = require('resources')

-- imports
local classes = require('classes')
local uiContainer = require('uiContainer')
local uiJobIcon = require('uiJobIcon')
local uiStatusBar = require('uiStatusBar')
local uiLeader= require('uiLeader')
local uiRange = require('uiRange')
local uiBuffIcons = require('uiBuffIcons')
local uiText = require('uiText')
local uiImage = require('uiImage')
local const = require('const')
local utils = require('utils')
local partyActions = require('partyactions')

-- create the class, derive from uiContainer
local uiListItem = classes.class(uiContainer)

-- the party leader's gold border (added by Draylo), in the row's own units: a frame around the job picture
-- (which sits at -11,-2 and is 36x36), an inner ring and a softer outer ring; alpha pulses between lo and hi
local LEADER_RING = { x = -11, y = -2, w = 36, h = 36, t = 2, lo = 110, hi = 255 }

-- big portraits (//xp portraits big): a frame in the solid box's theme colour round the picture (uiView sets
-- layout.portraitFrame); the party leader keeps the gold ring instead
local solidThemes = require('solidthemes')
local PORTRAIT_T = 2
local socket = require('socket')   -- real time for the leader's pulse (os.clock jumps unevenly)

local isDebug = false

function uiListItem:init(layout, player, isUiLocked, itemWidth, itemHeight)
	if self.super:init(layout) then
		self.layout = layout
		self.player = player
		self.isUiLocked = isUiLocked

		self.hover = self:addChild(uiImage.new(layout.hover))
		self.hover:hide(const.visFeature)

		self.cursor = self:addChild(uiImage.new(layout.cursor))
		self.cursor:opacity(0)

		self.hpBar = self:addChild(uiStatusBar.new(layout.hp, const.barTypeHp, player))
		self.mpBar = self:addChild(uiStatusBar.new(layout.mp, const.barTypeMp, player))
		self.tpBar = self:addChild(uiStatusBar.new(layout.tp, const.barTypeTp, player))

		self.jobIcon = self:addChild(uiJobIcon.new(layout.jobIcon, player))

		-- party leader: a pulsing gold border round the job picture (made after it, so it draws on top)
		self.leaderRing = {}
		local R = LEADER_RING
		if layout.jobIcon and layout.jobIcon.pos then         -- follows the job picture when rows are taller
			local jp = utils:coord(layout.jobIcon.pos)
			local js = layout.jobIcon.scale and utils:coord(layout.jobIcon.scale) or { x = 1, y = 1 }   -- doubled when solo
			R = { x = jp.x, y = jp.y, w = LEADER_RING.w * js.x, h = LEADER_RING.h * js.y, t = LEADER_RING.t }
		end
		for ring = 1, 2 do
			local o = R.t * ring          -- inner ring hugs the picture, the outer one sits just outside it
			local x0, y0, w, h = R.x - o, R.y - o, R.w + 2 * o, R.h + 2 * o
			for _, b in ipairs({ {x0, y0, w, R.t}, {x0, y0 + h - R.t, w, R.t}, {x0, y0 + R.t, R.t, h - 2 * R.t}, {x0 + w - R.t, y0 + R.t, R.t, h - 2 * R.t} }) do
				local img = self:addChild(uiImage.create('', b[3], b[4], b[1], b[2]))
				img:color(255, 205, 90)
				img:alpha(0)
				img:hide(const.visFeature)
				img.ringOuter = (ring == 2)
				self.leaderRing[#self.leaderRing + 1] = img
			end
		end

		-- portrait frame (big portraits only): same place as the leader's inner ring
		self.portraitRing = {}
		if layout.portraitFrame then
			local x0, y0, w, h = R.x - PORTRAIT_T, R.y - PORTRAIT_T, R.w + 2 * PORTRAIT_T, R.h + 2 * PORTRAIT_T
			local t = PORTRAIT_T
			for _, b in ipairs({ {x0, y0, w, t}, {x0, y0 + h - t, w, t}, {x0, y0 + t, t, h - 2 * t}, {x0 + w - t, y0 + t, t, h - 2 * t} }) do
				local img = self:addChild(uiImage.create('', b[3], b[4], b[1], b[2]))
				img:hide(const.visFeature)
				self.portraitRing[#self.portraitRing + 1] = img
			end
		end

		self.txtName = self:addChild(uiText.new(layout.txtName))
		self.txtZone = self:addChild(uiText.new(layout.txtZone))

		self.txtJob = self:addChild(uiText.new(layout.txtJob))
		self.txtSubJob = self:addChild(uiText.new(layout.txtSubJob))
		self.txtAction = self:addChild(uiText.new(layout.txtAction))
		if layout.txtAction then
			self.actionColors = {
				casting = utils:colorFromHex(layout.txtAction.castingColor or '#FFFFFFFF'),
				done = utils:colorFromHex(layout.txtAction.doneColor or '#FFD27AFF'),
				interrupted = utils:colorFromHex(layout.txtAction.interruptedColor or '#FF8C8CFF'),
			}
		end

		self.leader = self:addChild(uiLeader.new(layout.leader, player))


		self.range = self:addChild(uiRange.new(layout.range, player))
		self.buffIcons = self:addChild(uiBuffIcons.new(layout.buffIcons, player))

		self.imgMouse = self:addChild(uiImage.create())
		self.imgMouse:size(math.max(0, itemWidth - 1), math.max(0, itemHeight - 1)) -- reduce size by 1 to prevent hovering over two neighboring items at the same time
		self.imgMouse:alpha(isDebug and 32 or 0)

		self.mouseHandlerId = windower.register_event('mouse', function(type, x, y, delta, blocked)
			return self:handleWindowerMouse(type, x, y, delta, blocked)
		end)
	end
end

function uiListItem:dispose()
	if not self.isEnabled then return end

	if self.mouseHandlerId then
		windower.unregister_event(self.mouseHandlerId)
		self.mouseHandlerId = nil
	end

	self.super:dispose()
end

function uiListItem:setPlayer(player)
	if not self.isEnabled then return end
	if self.player == player then return end

	self.player = player

	self.hpBar:setPlayer(player)
	self.mpBar:setPlayer(player)
	self.tpBar:setPlayer(player)

	self.jobIcon:setPlayer(player)
	self.leader:setPlayer(player)
	self.range:setPlayer(player)
	self.buffIcons:setPlayer(player)
end

function uiListItem:setUiLocked(isUiLocked)
	if not self.isEnabled then return end

	self.isUiLocked = isUiLocked

	if not isUiLocked then
		self.hover:hide(const.visFeature)
	end
end

function uiListItem:update()
	if not self.isEnabled or not self.player then return end

	if self.player.name then
		-- (draylo.9) while an action shows and the name is already known to be cut, write the cut name straight away:
		-- writing the full name and then the cut one changed the text twice on every update for the whole action
		local shown = uiListItem.shownName(self.player.name)
		local cut = self.cutName
		if cut and cut.full == shown and cut.text and partyActions.current(self.player) then
			self.txtName:update(cut.text)
		else
			self.txtName:update(shown)
		end
	else
		self.txtName:update('???')
	end

	self:updateZone()
	self:updateJob()
	self:updateCursor()
	self:updateLeader()
	self:updateAction()

	self.super:update()
end

function uiListItem:updateZone()
	local zoneString = ''

	if self.player.zone and self.player.isOutsideZone then
		if self.layout.txtZone.short then
			zoneString = '('..res.zones[self.player.zone]['search']..')'
		else
			zoneString = '('..res.zones[self.player.zone].name..')'
		end
	end

	self.txtZone:update(zoneString)
end

function uiListItem:updateJob()
	local jobString = ''
	local subJobString = ''

	if not self.player.isOutsideZone then
		if self.player.job then
			jobString = self.player.job
			if self.player.jobLvl and not self.layout.jobShort then
				jobString = jobString .. ' ' .. tostring(self.player.jobLvl)
			end
		end

		if self.player.subJob and self.player.subJob ~= 'MON' then
			subJobString = self.player.subJob
			if self.player.subJobLvl and not self.layout.jobShort then
				subJobString = subJobString .. ' ' .. tostring(self.player.subJobLvl)
			end
		end
	end

	self.txtJob:update(jobString)
	self.txtSubJob:update(subJobString)
end

function uiListItem:updateAction()
	if not self.actionColors then return end

	local text, state = nil, nil
	if not self.player.isOutsideZone then
		text, state = partyActions.current(self.player)
	end

	self.txtAction:update(text or '')
	if state and self.actionColors[state] then
		self.txtAction:color(self.actionColors[state])
	end

	self:placeAction(text ~= nil)
end

-- Anonymous mode (//xp anon, added by Draylo): names show as Player1, Player2 ... in the order they first
-- appear, for videos and screenshots. Not saved; reloading the addon turns it off.
uiListItem.anon = false
local anonNames, anonCount = {}, 0

function uiListItem.setAnon(on)
	uiListItem.anon = on
	anonNames, anonCount = {}, 0
end

function uiListItem.shownName(name)
	if not uiListItem.anon or not name then return name end
	if not anonNames[name] then
		anonCount = anonCount + 1
		anonNames[name] = 'Player' .. anonCount
	end
	return anonNames[name]
end

-- Party action line: every row starts at the same x (just above the MP bar) and shows the
-- full text. While an action shows, a name long enough to reach it is cut short so it ends
-- before the action; with no action the full name is back.
local function textWidth(uiTextElement)
	local wrapped = uiTextElement.wrappedText
	if not wrapped then return 0 end
	local w = wrapped:extents() -- screen pixels, 0 until the text has been drawn once
	return w or 0
end

function uiListItem:placeAction(acting)
	local lay = self.layout.txtAction
	local scale = self.absoluteScale.x
	if not scale or scale <= 0 then return end

	local x = math.floor(lay.startX or 163)
	if x ~= self.txtAction.posX then
		self.txtAction:pos(x, self.txtAction.posY)
	end

	-- actions on their own line (//xp actions line): nothing to cut
	if lay.ownLine then self.cutName = nil return end

	-- cut a long name so it ends before the action (update() has just put the full name back)
	local name = self.player and self.player.name and uiListItem.shownName(self.player.name)
	if not acting or not name or #name < 2 then self.cutName = nil return end
	-- room for the name: normal layout = from the name's left edge to the action's start;
	-- mirrored layout (right-aligned action and name, //xp layout xiv_mirror) = from the action's end to the name's right edge
	local room
	if lay.alignRight then
		room = self.txtName.posX - x - (lay.nameGap or 6)
	else
		room = x - (lay.nameGap or 6) - self.txtName.posX
	end
	if self.cutName and self.cutName.full == name then           -- already worked out for this name
		if self.cutName.text then self.txtName:update(self.cutName.text) end
		return
	end
	local w = textWidth(self.txtName) / scale                  -- width of the full name, once it has been drawn
	if w <= 0 then return end
	local text = nil
	if w > room then
		local n = math.max(1, math.floor(#name * room / w) - 1)     -- characters that fit, from the average width
		text = name:sub(1, n) .. '.'
	end
	self.cutName = {full = name, text = text}
	if text then self.txtName:update(text) end
end

function uiListItem:updateLeader()
	local glow = Settings.leaderGlow or 'pulse'                            -- (draylo.16) pulse, steady or off (//xp leaderglow)
	local lead = self.player.isLeader and glow ~= 'off' or false
	local a = 0
	if lead and glow == 'steady' then a = LEADER_RING.hi
	elseif lead then   -- slow pulse
		a = math.floor(LEADER_RING.lo + (LEADER_RING.hi - LEADER_RING.lo) * (0.5 + 0.5 * math.sin(socket.gettime() * 2.5)))
	end
	for _, img in ipairs(self.leaderRing) do
		img:visible(lead, const.visFeature)
		if lead then img:alpha(img.ringOuter and math.floor(a * 0.4) or a) end
	end
	if #self.portraitRing > 0 then
		local show = not lead and self.player.job ~= nil and not self.player.isOutsideZone
		if show and self.portraitTheme ~= Settings.solidTheme then      -- colour follows the box's theme
			self.portraitTheme = Settings.solidTheme
			local th = solidThemes[Settings.solidTheme or ''] or solidThemes.ffwindow
			local c = th.border or { 150, 160, 180, 255 }
			for _, img in ipairs(self.portraitRing) do img:color(c[1], c[2], c[3]); img:alpha(c[4] or 255) end
		end
		if show ~= self.portraitShown then
			self.portraitShown = show
			for _, img in ipairs(self.portraitRing) do img:visible(show, const.visFeature) end
		end
	end
end

function uiListItem:updateCursor()
	local opacity = 0

	if not self.player.isOutsideZone then
		if self.player.isSelected then
			opacity = 1
		elseif self.player.isSubTarget then
			opacity = 0.5
		end
	end

	self.cursor:opacity(opacity)
end

local covered = require('covered') -- true where another addon's window is over the party list

-- handle mouse interaction
function uiListItem:handleWindowerMouse(type, x, y, delta, blocked)
    if blocked then return end

    if self.isUiLocked and Settings.mouseTargeting then
		if self.imgMouse:hover(x, y) and not self.player.isOutsideZone and self.player.isInTargetingRange and not covered(type, x, y) then
			-- mouse move
			if type == 0 then
				self.hover:show(const.visFeature)
			-- mouse left click
			elseif type == 1 then
				return true
			-- mouse left release
			elseif type == 2 then
				windower.send_command('input /ta ' .. self.player.name)
				return true
			end
		else
			self.hover:hide(const.visFeature)
		end
    else
		self.hover:hide(const.visFeature)
	end

    return false
end

return uiListItem
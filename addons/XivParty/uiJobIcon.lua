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
local jobs = require('jobs')
local const = require('const')
local afhelmets_ok, afhelmets = pcall(require, 'afhelmets')   -- random AF helmets (added)
local trustfigures = require('trustfigures')                     -- trusts' own animated figures (added)
local TRUST_FPS = 6
-- animation clock: real time (os.clock counts the game's processor time, which jumps unevenly and made them stutter)
local socket = require('socket')
local function now() return socket.gettime() end

-- Animated job moogles (added by Draylo): a moogle wearing the job's AF1 hat, 16 idle frames rendered from the
-- game's own models, in assets/jobIcons/moogle/<JOB>/00-15.png. Each icon loads its job's 16 frames once and
-- then only switches which one is visible, so nothing is read from disk while it animates.
local MOG_DIR, MOG_FRAMES, MOG_FPS = 'assets/jobIcons/moogle/', 16, 7
local mogHave = {}
local function mogPath(job)
	if not job then return nil end
	if mogHave[job] == nil then
		mogHave[job] = windower.file_exists(windower.addon_path .. MOG_DIR .. job .. '/00.png') and (MOG_DIR .. job .. '/') or false
	end
	return mogHave[job] or nil
end

-- (draylo.20) your own job pictures: data/jobicons/<JOB>.png (or .bmp). A job without one shows its moogle or helmet
local OWN_DIR = 'data/jobicons/'
local ownHave = {}
local function ownPath(job)
	if Settings.jobPictures ~= 'own' and Settings.jobPictures ~= 'framed' then return nil end
	if ownHave[job] == nil then
		ownHave[job] = false
		for _, ext in ipairs({'.png', '.bmp'}) do
			if windower.file_exists(windower.addon_path .. OWN_DIR .. job .. ext) then ownHave[job] = OWN_DIR .. job .. ext break end
		end
	end
	return ownHave[job] or nil
end

-- create the class, derive from uiContainer
local uiJobIcon = classes.class(uiContainer)

function uiJobIcon:init(layout, player)
	if self.super:init(layout) then
		self.layout = layout
		self.player = player

		self.jobHighlight = self:addChild(uiImage.new(layout.imgHighlight))
		self.jobHighlight:hide(const.visFeature)

		self.jobBg = self:addChild(uiImage.new(layout.imgBg))
		self.jobBg:hide(const.visFeature)

		self.jobGradient = self:addChild(uiImage.new(layout.imgGradient))
		self.jobGradient:hide(const.visFeature)

		self.jobIcon = self:addChild(uiImage.new(layout.imgIcon))
		self.jobIcon:hide(const.visFeature)

		self.mog = {}
		for i = 1, MOG_FRAMES do
			self.mog[i] = self:addChild(uiImage.new(layout.imgIcon))
			self.mog[i]:hide(const.visFeature)
		end

		-- a trust's own figure, 12 idle frames (//xp trusts on|off)
		self.tf = {}
		for i = 1, trustfigures.FRAMES do
			self.tf[i] = self:addChild(uiImage.new(layout.imgIcon))
			self.tf[i]:hide(const.visFeature)
		end

		self.jobFrame = self:addChild(uiImage.new(layout.imgFrame))
		self.jobFrame:hide(const.visFeature)
	end
end

function uiJobIcon.resetOwn() ownHave = {} end          -- looks in the folder again (//xp jobpictures)

function uiJobIcon:setPlayer(player)
	self.player = player
end

function uiJobIcon:update()
	if not self.isEnabled then return end

	local visibility = false
	local highlightVisibility = false
	local mog = nil
	local trust = nil
	local own = nil

	if not self.player.isOutsideZone and self.player.job then
		if self.player.isTrust and Settings.trustFigures ~= false then
			trust = trustfigures.spellFor(self.player.name, self.player.trustModel)
		end
		own = not trust and ownPath(self.player.job) or nil
		mog = not trust and not own and Settings.moogles and mogPath(self.player.job)
		if trust then
			if self.tfSpell ~= trust then                  -- a new trust: its frames are unpacked a couple at a time
				self.tfSpell, self.tfLoaded, self.tfGood = trust, 0, {}
			end
			if self.tfLoaded < trustfigures.FRAMES then
				for _ = 1, 2 do
					if self.tfLoaded >= trustfigures.FRAMES then break end
					local p = trustfigures.frame(trust, self.tfLoaded)
					self.tfLoaded = self.tfLoaded + 1
					if p then                              -- some trusts have fewer than 12 frames: only real ones play
						self.tf[self.tfLoaded]:path(p)
						self.tfGood[#self.tfGood + 1] = self.tfLoaded
					end
				end
			end
		elseif mog then
			if self.mogJob ~= self.player.job then          -- new job: point the 16 frames at its moogle (loaded once)
				self.mogJob = self.player.job
				for i = 1, MOG_FRAMES do self.mog[i]:path(mog .. string.format('%02d.png', i - 1)) end
			end
		else
			local af = own or afhelmets_ok and afhelmets.path(self.player.name, self.player.job)
			self.jobIcon:path(af or (self.layout.path .. self.player.job .. '.png'))
		end
		self.jobBg:color(jobs:getRoleColor(self.player.job, self.layout.colors))
		visibility = true

		if self.player.isSelected then
			highlightVisibility = true
		end
	end

	self.jobHighlight:visible(highlightVisibility, const.visFeature)
	local boxed = visibility and not (own and Settings.jobPictures == 'own')      -- your own as they are: no box, no frame
	self.jobBg:visible(boxed, const.visFeature)
	self.jobGradient:visible(boxed, const.visFeature)
	self.jobIcon:visible(visibility and not mog and not trust, const.visFeature)
	-- a trust's figure: once all its frames are ready it plays them, until then it holds the first
	local tshown = 0
	if visibility and trust then
		local good = self.tfGood or {}
		if self.tfLoaded >= trustfigures.FRAMES and #good > 0 then
			local offset = self.player.name and (#self.player.name * 3) or 0
			tshown = good[(math.floor(now() * TRUST_FPS) + offset) % #good + 1]
		else
			tshown = good[1] or 1
		end
	end
	if tshown ~= self.tfShown then
		self.tfShown = tshown
		for i = 1, trustfigures.FRAMES do self.tf[i]:visible(i == tshown, const.visFeature) end
	end
	-- show one moogle frame; each party member starts at a different frame so they don't bob in step
	local shown = 0
	if visibility and mog then
		local offset = self.player.name and (#self.player.name * 5) or 0
		shown = (math.floor(now() * MOG_FPS) + offset) % MOG_FRAMES + 1
	end
	if shown ~= self.mogShown then
		self.mogShown = shown
		for i = 1, MOG_FRAMES do self.mog[i]:visible(i == shown, const.visFeature) end
	end
	self.jobFrame:visible(boxed, const.visFeature)

	self.super:update()
end

return uiJobIcon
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
local const = require('const')

local defaults = {
	layout = const.defaultLayout, -- active UI layout, found in XivParty/layouts directory

	hideKeyCode = 207, -- DirectInput keyboard (DIK) code for holding down button to temporarily hide UI. set 0 to disable. default: "End" key
	hideSolo = false, -- hides the party list when you are not in a party
	hideAlliance = false, -- hides UI for alliance parties
	hideCutscene = true, -- hides UI during cutscenes or when talking to NPCs
	mouseTargeting = true, -- enables targeting party members using the mouse
	trustFigures = true, -- trusts show their own animated figure (from Hunter's files, if installed) (//xp trusts on|off)
	moogles = true, -- job icon = an animated moogle in that job's AF1 hat (assets/jobIcons/moogle/<JOB>/), else the AF helmet
	jobPictures = '', -- (draylo.20) 'own' = your own job pictures (data/jobicons/<JOB>.png) as they are, 'framed' = with the coloured box and frame, '' = moogles or helmets (//xp jobpictures)
	solid = false, -- solid background box behind the list (fully opaque, can cover the game's own party list)
	solidTheme = 'ffwindow', -- colour theme of the solid box, see solidthemes.lua (//xp theme <name>)
	buffBox = true, -- see-through box round each member's buff icons (//xp buffbox on|off)
	buffBoxOpacity = 55, -- how solid that box is, 0 (clear) to 100 (solid) (//xp buffbox <0-100>)
	buffBoxAttach = false, -- with the solid box on, the buff box joins onto it like a tab (//xp buffbox attach)
	buffBoxTheme = '', -- the buff box's own colour theme, '' = same as the solid box (//xp buffbox theme <name>|same)
	buffIconSource = 'xivparty', -- where buff pictures come from: 'xivparty' (its own pack), 'pack' (your XIPivot icon pack), 'own' (data/icons) (//xp icons)
	buffTimers = false, -- small countdowns on the buff icons (//xp timers on|off)
	buffTimerPos = 'corner', -- where the countdown sits: 'corner' (lower right of the icon) or 'above' (//xp timers above|corner)
	buffTimerMode = 'all', -- 'all' = every buff, 'list' = only the buffs in buffTimerList (//xp timers all|only)
	buffTimerList = '', -- buff IDs that get a timer in 'list' mode, separated by ; (//xp timers add|remove <name>)
	actionSpace = 'normal', -- room for party actions with the buffs on the left: normal | line | wide (//xp actions)
	coverTarget = false, -- the solid box also hides the game's target box above its party list (//xp cover target on|off)
	coverTargetHeight = 40, -- how far up it reaches for that (//xp cover target <height>)
	portraits = false, -- in a party: big framed portraits in place of the small job pictures, rows made taller to fit (//xp portraits big|small)
	leaderGlow = 'pulse', -- (draylo.16) the party leader's gold border: 'pulse', 'steady' or 'off' (//xp leaderglow)
	emptyRowsSolo = true, -- (draylo.16) with showEmptyRows on: also while you are on your own. false = only in a party (//xp showemptyrows party)
	soloCard = true, -- when solo: a taller box with a bigger job picture and your target's name and HP (//xp solo on|off)
	menuRoom = false, -- solo / two in party: the box steps aside while a game menu is open (//xp menuroom on|off)
	buffsLeft = false, -- buff icons left of the job picture, growing leftwards (for a list in the lower right corner)
	buffsAlignRight = false, -- '//xp buffs right' was asked for: also moves them right on layouts made with buffs on the left (ffxi2)
	swapSingleAlliance = false, -- when only one alliance party exists, show the members in the 2nd alliance list

	-- (draylo.12) look settings, changed in the Settings window (//xp menu) or with //xp look <setting> <value>.
	-- 0 (or 100 for the % ones) = the layout's own; see look.lua
	lookBarWidth = 100, -- bar length, % of the layout's own
	lookBarHeight = 100, -- bar thickness, %
	lookBarSpace = 0, -- extra space between the HP, MP and TP bars (may be negative)
	lookValueSize = 0, -- size of the numbers on the bars
	lookNameSize = 0, -- size of the names
	lookNameChars = 0, -- longest name before it's cut short
	lookJobSize = 0, -- size of the job / sub job text
	lookActionSize = 0, -- size of party actions
	lookRowExtra = 0, -- extra height for each row (may be negative)
	lookIconScale = 100, -- job picture size, %
	lookBuffSize = 0, -- buff icon size
	lookCompact = false, -- compact mode: HP, MP and TP stacked under the name instead of side by side (//xp compact)
	lookCompactLeft = 'distance', -- (draylo.14) compact mode, under the job picture: 'distance' (when distance numbers are on) or 'job'
	lookUnder = 'none', -- (draylo.21) ffxi2 layout without compact mode, under the job picture: 'none', 'distance' or 'job' (//xp under)
	menuX = 360, -- the Settings window's place and size (drag it, Ctrl + mouse wheel over it)
	menuY = 160,
	menuSize = 1,

	rangeNumeric = true, -- shows party member distances as numbers (draylo.13: on by default; //xp range off hides them)
	rangeNumDefault = false, -- (draylo.13) set once distance numbers have been switched on by default for this character
	rangeTextSize = 0, -- size of those numbers, 4 to 16. 0 = the layout's own size (//xp range size <n>|default)
	rangeIndicator = 0, -- if party members are closer than this distance, they will be marked. 0 = off
	rangeIndicatorFar = 0, -- a second distance for range indication, further away, displaying a hollow icon. 0 = off

	updateIntervalMsec = 30, -- the UI update interval in milliseconds, changing this will affect animation speeds and general performance

	party = {
		pos = L{ 0.015625, 0.4791666 }, -- relative coordinates, resolution independent (range 0.0 to 1.0)
		scale = L{ 0, 0 }, -- scale 0 will trigger screen resolution based autoscaling
		itemSpacing = 0, -- distance between party list items
		alignBottom = false, -- expands the party list from bottom to top
		showEmptyRows = false -- show empty rows in partially full parties
	},
	alliance1 = {
		pos = L{ 0.8671875, 0.5277777 },
		scale = L{ 0, 0 },
		itemSpacing = 0,
		alignBottom = false,
		showEmptyRows = false
	},
	alliance2 = {
		pos = L{ 0.8671875, 0.5972222 },
		scale = L{ 0, 0 },
		itemSpacing = 0,
		alignBottom = false,
		showEmptyRows = false
	},

	buffs = {
		filters = '', -- semicolon separated list of buff IDs to filter (e.g. '618;123;')
		filterMode = 'blacklist', -- 'blacklist' or 'whitelist', both use the same filter list
		customOrder = true -- sort buffs by a custom order defined in buffOrder.lua
	}
}

return defaults
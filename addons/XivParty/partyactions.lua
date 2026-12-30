--[[
	Party actions for XivParty: remembers what each party member is doing
	(casting a spell, using an item, readying a weapon skill, using an ability)
	so the party list can show it above the MP bar.

	Each game instance tracks this on its own from the 'action' events it receives,
	nothing is written to disk, so it is safe with several characters loaded.
]]

local res = require('resources')
local socket = require('socket')

local partyActions = {}

-- how long a finished or interrupted action stays visible (seconds)
partyActions.lingerDone = 3
-- safety timeout for a cast that never reports finishing (seconds)
partyActions.castTimeout = 12

-- abilities that finish the way weapon skills do (Jump, Shield Bash ...), by what the game says with them.
-- Their numbers mean something else there: Jump is ability 66, and weapon skill 66 is Gale Axe
local ABILITY_SAID, WS_SAID = {}, {}
for n in ('100 102 108 110 115 116 117 118 119 120 121 122 123 125 126 127 129 131 133 134 136 137 138 139 140 141 143 144 146 148 150 153 156 158 306 317 318 319 320 321 322 323 324 326 364 379 414 417 420 421 422 424 425 426 427 435 437 439 441 443 444 451 452 453 519 520 521 522 525 526 527 528 529 532 560 585 591 593 594 595 596 597 598 599 602 608 644 645 646 647 657 658 663 664 667 668 670 671 672 674 730 734 736 737 738 743 746 798 799 802 803 804'):gmatch('%d+') do ABILITY_SAID[tonumber(n)] = true end
for n in ('43 45 101 103 109 135 142 159 185 186 187 188 189 193 194 197 221 224 225 226 231 238 242 243 360 362 369 370 402 405 406 409 416 418 539 590 607 675 716 747 748 750 752 754 755 762 763 764 778 779 780 805 1023'):gmatch('%d+') do WS_SAID[tonumber(n)] = true end
local JUMPS = {[66] = true, [67] = true, [68] = true, [260] = true, [293] = true}
local readied = {}                          -- who -> {weapon skill, when}

local START = 24931
local INTERRUPT = 28787

local function now()
	return socket.gettime()
end

local function resName(tbl, id)
	local entry = id and tbl[id]
	if not entry then return nil end
	return entry.en or entry.name
end

local function findPlayerById(model, id)
	if not model or not model.parties or not id then return nil end
	for partyIndex = 0, 2 do
		local party = model.parties[partyIndex]
		if party then
			for i = 0, 5 do
				local p = party[i]
				if p and p.id == id then return p end
			end
		end
	end
	return nil
end

local function set(p, text, state)
	if not text then return end
	p.action = { text = text, state = state, t = now() }
end

local function interrupt(p)
	if p.action then
		p.action.state = 'interrupted'
		p.action.t = now()
	end
end

local function isAbility(act)
	for _, t in ipairs(act.targets or {}) do
		for _, a in ipairs(t.actions or {}) do
			if ABILITY_SAID[a.message or 0] then return true end
			if WS_SAID[a.message or 0] then return false end
		end
	end
	-- nothing said of either (a shadow took it): a weapon skill if they readied it
	local r = readied[act.actor_id]
	if r and r[1] == act.param and now() - r[2] < 10 then return false end
	return JUMPS[act.param] or not res.weapon_skills[act.param]
end

function partyActions.handle(act, model)
	local p = findPlayerById(model, act.actor_id)
	if not p then return end

	local category = act.category
	local first = act.targets and act.targets[1] and act.targets[1].actions and act.targets[1].actions[1]
	local subParam = first and first.param

	if category == 8 then -- spell begin / interrupt
		if act.param == START then
			set(p, resName(res.spells, subParam), 'casting')
		elseif act.param == INTERRUPT then
			interrupt(p)
		end
	elseif category == 4 then -- spell finish
		set(p, resName(res.spells, act.param), 'done')
	elseif category == 9 then -- item begin / interrupt
		if act.param == START then
			set(p, resName(res.items, subParam), 'casting')
		elseif act.param == INTERRUPT then
			interrupt(p)
		end
	elseif category == 5 then -- item finish
		set(p, resName(res.items, act.param), 'done')
	elseif category == 7 then -- weapon skill readying / interrupt
		readied[act.actor_id] = act.param == START and {subParam, now()} or nil
		if act.param == START then
			set(p, resName(res.weapon_skills, subParam), 'casting')
		elseif act.param == INTERRUPT then
			interrupt(p)
		end
	elseif category == 3 then -- weapon skill finish (some abilities also report here)
		if isAbility(act) then
			set(p, resName(res.job_abilities, act.param), 'done')
		else
			set(p, resName(res.weapon_skills, act.param), 'done')
		end
	elseif category == 6 or category == 14 or category == 15 then -- job ability, dancer steps etc., rune fencer
		set(p, resName(res.job_abilities, act.param), 'done')
	elseif category == 12 then -- ranged attack begin / interrupt
		if act.param == START then
			set(p, 'Ranged Attack', 'casting')
		elseif act.param == INTERRUPT then
			interrupt(p)
		end
	elseif category == 2 then -- ranged attack finish
		set(p, 'Ranged Attack', 'done')
	end
end

-- returns the text and state to show for a player right now, or nil
function partyActions.current(p)
	local a = p and p.action
	if not a then return nil end
	if a.sticky then return a.text, a.state end

	local age = now() - a.t
	if a.state == 'casting' then
		if age < partyActions.castTimeout then return a.text, a.state end
	elseif age < partyActions.lingerDone then
		return a.text, a.state
	end

	p.action = nil
	return nil
end

return partyActions

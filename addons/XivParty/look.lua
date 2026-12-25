--[[
	Look settings for XivParty, added by Draylo (draylo.12).
	Changes the loaded layout tables only, the moment a layout is read (uiView:reload): the layout files themselves
	are never touched, and every setting at its default leaves the layout exactly as its file has it.

	  lookBarWidth    bar length, % of the layout's own (100)
	  lookBarHeight   bar thickness, % of the layout's own (100)
	  lookBarSpace    extra space between the HP, MP and TP bars, in layout units (0; may be negative)
	  lookValueSize   size of the numbers on the bars (0 = the layout's own)
	  lookNameSize    size of the names (0 = the layout's own)
	  lookNameChars   longest name before it's cut short with ... (0 = the layout's own)
	  lookJobSize     size of the job / sub job text (0 = the layout's own)
	  lookActionSize  size of party actions (spells, abilities) (0 = the layout's own)
	  lookRowExtra    extra height for each row (0; may be negative)
	  lookIconScale   job picture size, % (100)
	  lookBuffSize    buff icon size (0 = the layout's own)
	  lookCompact     compact mode: the three bars stacked under the name instead of side by side, for a much
	                  narrower list (false)

	apply(partyList) returns how much wider (or narrower) the list became, so the solid box follows it.
]]

local utils = require('utils')

local look = {}

-- where the bar sits inside its picture: the xiv bar pictures are 128 x 64, the bar itself from y 28 to 36
-- and x 12 to 116. Other layouts' pictures are measured as the same share of their own size.
local STRIPE_TOP, STRIPE_BOT = 28 / 64, 36 / 64
local STRIPE_LEFT, STRIPE_RIGHT = 12 / 128, 116 / 128

look.DEFAULTS = {
	lookBarWidth = 100, lookBarHeight = 100, lookBarSpace = 0, lookValueSize = 0, lookNameSize = 0,
	lookNameChars = 0, lookJobSize = 0, lookActionSize = 0, lookRowExtra = 0, lookIconScale = 100,
	lookBuffSize = 0, lookCompact = false,
}

local function num(v, d) v = tonumber(v); if v == nil then return d end return v end
local function S(key) return num(Settings and Settings[key], look.DEFAULTS[key]) end
local function P(el) return utils:coord(el and el.pos) end
local function setPos(el, x, y) if el then el.pos = L{ x, y } end end
local function shift(el, dx, dy) if el and el.pos then local p = P(el); el.pos = L{ p.x + dx, p.y + dy } end end
local function size(el) return utils:coord(el and el.size) end

-- true when the layout has HP, MP and TP side by side, left to right (xiv, ffxi): Bar Length, Space Between Bars
-- and compact mode need that; the mirrored layout keeps its own bars
function look.across(li)
	local hp, mp, tp = li and li.hp, li and li.mp, li and li.tp
	if not (hp and mp and tp and hp.bar and mp.bar and tp.bar) then return false end
	local php, pmp, ptp = P(hp), P(mp), P(tp)
	return math.abs(pmp.y - php.y) < 1 and math.abs(ptp.y - php.y) < 1 and pmp.x > php.x and ptp.x > pmp.x
end

function look.isDefault()
	if Settings and Settings.lookCompact == true then return false end
	for k, v in pairs(look.DEFAULTS) do
		if k ~= 'lookCompact' and S(k) ~= v then return false end
	end
	return true
end

-- the bar picture's own width and height (the background picture, the widest part of the bar)
local function barBox(status)
	local b = status and status.bar
	local bg = b and b.imgBg and size(b.imgBg)
	if bg and bg.x > 0 and bg.y > 0 then return bg.x, bg.y end
	return 128, 64
end

local function textSize(el, key)
	local v = S(key)
	if el and v > 0 then el.size = v end
end

-- normal mode: longer / thicker bars, more or less space between them, everything over the MP and TP bars
-- (party actions, other zone names, buff icons) moving along with them
local function applyBars(layout, li)
	local hp, mp, tp = li.hp, li.mp, li.tp
	if not (hp and mp and tp and hp.bar and mp.bar and tp.bar) then return 0, 0 end
	local w, h = S('lookBarWidth') / 100, S('lookBarHeight') / 100
	local ownVs = hp.txtValue and num(hp.txtValue.size, 11) or 11      -- before the size setting changes it
	local space = S('lookBarSpace')
	local bw, bh = barBox(hp)
	local php, pmp, ptp = P(hp), P(mp), P(tp)
	local across = look.across(li)
	-- a layout with the bars in another order (the mirrored one) keeps its bars' length and places
	if not across then w = 1; space = 0 end
	local extra = 0
	local dMp, dTp = 0, 0
	if (w ~= 1 or space ~= 0) and across then
		local gap1, gap2 = pmp.x - php.x - bw, ptp.x - pmp.x - bw          -- the layout's own space between the bars
		-- the bars themselves never run into each other, however little space is asked for
		local minSpace = 2 - math.min(gap1, gap2) - bw * (1 - (STRIPE_RIGHT - STRIPE_LEFT)) * w
		space = math.max(space, minSpace)
		local nmp = php.x + bw * w + gap1 + space
		local ntp = nmp + bw * w + gap2 + space
		dMp, dTp = nmp - pmp.x, ntp - ptp.x
		setPos(mp, nmp, pmp.y)
		setPos(tp, ntp, ptp.y)
		extra = dTp + bw * (w - 1)
	end
	local grow = bh * (STRIPE_BOT - STRIPE_TOP) * (h - 1)        -- how much thicker the bar itself got
	for _, st in ipairs({hp, mp, tp}) do
		local b = st.bar
		if w ~= 1 or h ~= 1 then
			b.scale = L{ w, h }
			b.pos = L{ P(b).x, P(b).y - bh * STRIPE_TOP * (h - 1) }   -- the bar's top edge stays where it was; it grows downwards
		end
		if st.txtValue then
			local v = P(st.txtValue)
			-- the numbers keep to the bar's right end and its lower edge
			st.txtValue.pos = L{ v.x + bw * STRIPE_RIGHT * (w - 1), v.y + math.max(0, grow) }
			textSize(st.txtValue, 'lookValueSize')
		end
	end
	-- what sits over the MP and TP bars moves with them
	local a = li.txtAction
	if a and dMp ~= 0 then
		if a.startX then a.startX = num(a.startX, 0) + dMp end
		shift(a, dMp, 0)
	end
	if li.txtZone and dTp ~= 0 and not li.txtZone.alignRight then shift(li.txtZone, dTp, 0) end
	if li.buffIcons and dTp ~= 0 and not li.buffIcons.alignRight then shift(li.buffIcons, extra, 0) end
	-- thicker bars or bigger numbers need a taller row
	local down = math.max(0, grow)
	local vs = S('lookValueSize')
	if vs > 0 and vs > ownVs then down = down + (vs - ownVs) end
	return extra, down
end

-- compact mode: the name on top, the three bars stacked under it, each with its number at its right end
local COMPACT_LEFT = 30         -- the bars start here, under the job text, right of the job picture
local COMPACT_TOP = 20          -- the HP bar's top edge (under the name)
local COMPACT_STEP = 10         -- from one bar to the next
local COMPACT_THICK = 5         -- the bars' thickness
local COMPACT_LEN = 150         -- the bars' length at 100% (bar length setting changes it)
local COMPACT_NUM = 8           -- the numbers' size
local function applyCompact(layout, li)
	local hp, mp, tp = li.hp, li.mp, li.tp
	if not (hp and mp and tp and hp.bar and mp.bar and tp.bar) then return 0, 0 end
	local bw, bh = barBox(hp)
	local thick = COMPACT_THICK * S('lookBarHeight') / 100
	local step = math.max(COMPACT_STEP + S('lookBarSpace'), thick + 2)
	local len = COMPACT_LEN * S('lookBarWidth') / 100
	local sx = len / (bw * (STRIPE_RIGHT - STRIPE_LEFT))
	local sy = thick / (bh * (STRIPE_BOT - STRIPE_TOP))
	local vs = S('lookValueSize') > 0 and S('lookValueSize') or COMPACT_NUM
	local nameDown = math.max(0, look.nameGrow or 0)
	local top = COMPACT_TOP + nameDown
	local right = COMPACT_LEFT + len
	for i, st in ipairs({hp, mp, tp}) do
		local y = top + (i - 1) * step                       -- this bar's top edge, in row units
		st.pos = L{ COMPACT_LEFT - bw * STRIPE_LEFT * sx, y - bh * STRIPE_TOP * sy }
		st.bar.pos = L{ 0, 0 }
		st.bar.scale = L{ sx, sy }
		if st.txtValue then
			-- the number just right of the bar's end, centred on the bar
			st.txtValue.alignRight = false
			st.txtValue.size = vs
			st.txtValue.pos = L{ right - P(st).x + 5, y - P(st).y + thick / 2 - vs * 0.75 }
		end
	end
	local numW = vs * 3.2                                     -- room for "3000" or "99999"
	local listRight = right + 5 + numW + 22                   -- where the row (and the solid box) now ends
	-- the distance marker goes after the numbers, on the HP bar's line
	if li.range and li.range.pos then setPos(li.range, right + 5 + numW + 2, top - 3) end
	local lastBottom = top + 2 * step + thick
	local need = lastBottom + vs * 0.6 + 4
	local down = math.max(0, need - num(layout.rowHeight, 46))
	-- party actions on the name's line, a little right of the name's start (long names are cut short while acting)
	local a, n = li.txtAction, li.txtName
	-- the name starts right after the job picture (where the job letters were), and the job / sub job letters
	-- go under the picture, so names and actions both get room on the name's line
	if n then setPos(n, COMPACT_LEFT, P(n).y) end
	if li.txtJob then setPos(li.txtJob, -14, 35) end
	if li.txtSubJob then setPos(li.txtSubJob, 11, 35) end
	-- (draylo.14) under the job picture: the distance instead of the job letters (the default, while distance
	-- numbers are on), so the left side reads picture, then how far away they are
	if Settings.lookCompactLeft ~= 'job' and Settings.rangeNumeric and li.range and li.range.pos then
		setPos(li.range, -5, 33)
		if li.txtJob then li.txtJob.enabled = false end
		if li.txtSubJob then li.txtSubJob.enabled = false end
	end
	if a and n then
		local np = P(n)
		local ax = np.x + 75
		a.startX = ax
		a.pos = L{ ax, np.y + 3 }
		a.alignRight = false
		a.ownLine = nil
		-- a long spell or ability ends in ... at the box's right edge instead of running past it
		local asz = num(a.size, 11)
		a.maxChars = math.max(6, math.floor((listRight - 4 - ax) / (asz * 0.56)))
	end
	-- a member in another zone: the zone name at the row's right edge, on the name's line
	if li.txtZone then
		li.txtZone.alignRight = true
		li.txtZone.pos = L{ listRight - 18, P(li.txtZone).y }
	end
	-- buff icons on the right: just past the (narrower) box
	local oldRight = num(layout.columnWidth, 410) - 8
	if li.buffIcons and not li.buffIcons.alignRight then
		local bp = P(li.buffIcons)
		setPos(li.buffIcons, listRight + 6, bp.y)
	end
	return listRight - oldRight, down
end

function look.apply(layout)
	local li = layout and layout.listItem
	if not li or look.isDefault() then return 0 end

	-- text sizes and name length first: compact mode and the bars read them
	local ownNs = li.txtName and num(li.txtName.size, 15) or 15
	look.nameGrow = S('lookNameSize') > 0 and (S('lookNameSize') - ownNs) or 0
	textSize(li.txtName, 'lookNameSize')
	textSize(li.txtJob, 'lookJobSize')
	textSize(li.txtSubJob, 'lookJobSize')
	textSize(li.txtAction, 'lookActionSize')
	if li.txtName and S('lookNameChars') > 0 then li.txtName.maxChars = S('lookNameChars') end
	-- the job text's second line (sub job) keeps its distance below the first
	if li.txtJob and li.txtSubJob and S('lookJobSize') > 0 then
		local j, s = P(li.txtJob), P(li.txtSubJob)
		li.txtSubJob.pos = L{ s.x, j.y + S('lookJobSize') + 1 }
	end

	local extra, down
	if Settings.lookCompact == true and look.across(li) then
		extra, down = applyCompact(layout, li)
	else
		extra, down = applyBars(layout, li)
		-- a bigger name pushes the bars down
		local g = look.nameGrow
		if g > 0 then
			for _, k in ipairs({'hp', 'mp', 'tp', 'range'}) do shift(li[k], 0, g) end
			down = down + g
		end
	end
	down = down + S('lookRowExtra')

	-- job picture size: it stays centred where it was, the leader mark keeps to its top left corner
	local sc = S('lookIconScale') / 100
	if li.jobIcon and sc ~= 1 then
		local jp = P(li.jobIcon)
		local js = utils:coord(li.jobIcon.scale or L{1, 1})
		local half = 18
		li.jobIcon.scale = L{ js.x * sc, js.y * sc }
		li.jobIcon.pos = L{ jp.x + half * (1 - sc), jp.y + half * (1 - sc) }
		if li.leader then shift(li.leader, half * (1 - sc), half * (1 - sc)) end
	end
	-- buff icon size
	if li.buffIcons and S('lookBuffSize') > 0 then
		li.buffIcons.size = L{ S('lookBuffSize'), S('lookBuffSize') }
	end

	-- the row: taller, wider or narrower
	layout.rowHeight = math.max(20, num(layout.rowHeight, 46) + down)
	layout.columnWidth = math.max(120, num(layout.columnWidth, 410) + extra)
	for _, k in ipairs({'hover', 'cursor'}) do
		local el = li[k]
		if el and el.size then
			local s = size(el)
			el.size = L{ math.max(40, s.x + extra), math.max(20, s.y + down) }
		end
	end
	-- the see-through background pictures (when the solid box is off) follow the width
	local bg = layout.background
	if bg and extra ~= 0 then
		for _, k in ipairs({'imgTop', 'imgMid', 'imgBottom'}) do
			local im = bg[k]
			if im and im.size then local s = size(im); im.size = L{ math.max(40, s.x + extra), s.y } end
		end
	end
	return extra
end

return look

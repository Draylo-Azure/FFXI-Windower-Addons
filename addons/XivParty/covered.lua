-- covered(type, x, y): true where another addon's open window is over the party list (see ontop.lua), so that a
-- click on that window doesn't also target or drag the party member underneath. Added by Draylo.
-- (draylo.12) also true over XivParty's own Settings window (//xp menu), which gets its mouse events here: it is
-- the window ontop keeps on top, so its clicks never reach another addon underneath, and other addons' words
-- don't show through it.
local menu = require('xpmenu')

local look = require('ontop').wrap(function(type, x) return x ~= -9999 end, {
	windows = function() return menu.rects() end,
	panel = function() return true end,
})

local function coveredByOther(type, x, y)
	return not look(type, x, y, 0, false)
end

windower.register_event('mouse', function(type, x, y, delta, blocked)
	if not (menu.open or menu.drag or next(menu.eat)) then return end
	if menu.drag or next(menu.eat) or not coveredByOther(type, x, y) then
		return menu.mouse(type, x, y, delta) == true
	end
end)

return function(type, x, y)
	return menu.inside(x, y) or coveredByOther(type, x, y)
end

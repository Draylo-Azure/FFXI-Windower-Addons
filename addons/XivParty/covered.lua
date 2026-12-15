-- covered(type, x, y): true where another addon's open window is over the party list (see ontop.lua), so that a
-- click on that window doesn't also target or drag the party member underneath. Added by Draylo.
local look = require('ontop').wrap(function(type, x) return x ~= -9999 end, {
	windows = function() return nil end,
	panel = function() return true end,
})

return function(type, x, y)
	return not look(type, x, y, 0, false)
end

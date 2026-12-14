-- Colour themes for XivParty's solid background (//xp solid, //xp cover), added by Draylo.
-- The same 31 themes as AutoWS, EquipViewerPlus, InvSpacePlus and the others; //xp theme <name> | next | prev,
-- or //adm theme <name> to switch every themed addon at once. The solid box is always fully opaque (so it can
-- cover the game's own party list): each theme's background colour is laid over a dark base and made solid.
-- border = {r, g, b, alpha, width} or false for none.
local themes = {
	classic    = {bg = {9, 10, 14}, border = false},
	slate      = {bg = {15, 17, 23}, border = {150, 160, 180, 255, 2}},
	vanadiel   = {bg = {10, 19, 51}, border = {170, 190, 255, 255, 2}},
	azure      = {bg = {6, 20, 36}, border = {60, 180, 230, 255, 2}},
	gold       = {bg = {18, 14, 7}, border = {220, 180, 90, 255, 2}},
	crimson    = {bg = {26, 8, 11}, border = {200, 70, 70, 255, 2}},
	glass      = {bg = {39, 40, 46}, border = {255, 255, 255, 120, 1}},
	sandoria   = {bg = {35, 9, 14}, border = {200, 200, 215, 255, 2}},
	bastok     = {bg = {17, 24, 33}, border = {80, 150, 230, 255, 2}},
	windurst   = {bg = {9, 25, 15}, border = {220, 190, 80, 255, 2}},
	jeuno      = {bg = {26, 12, 31}, border = {225, 185, 90, 255, 2}},
	ahturhgan  = {bg = {6, 28, 31}, border = {215, 180, 110, 255, 2}},
	adoulin    = {bg = {29, 34, 39}, border = {225, 240, 225, 255, 2}},
	ffwindow   = {bg = {9, 16, 84}, border = {225, 230, 240, 255, 2}},
	promathia  = {bg = {9, 7, 13}, border = {190, 170, 230, 255, 2}},
	abyssea    = {bg = {22, 7, 28}, border = {220, 60, 200, 255, 2}},
	dynamis    = {bg = {15, 4, 7}, border = {170, 20, 30, 255, 2}},
	moghouse   = {bg = {35, 24, 17}, border = {235, 220, 180, 255, 2}},
	crystal    = {bg = {49, 62, 71}, border = {235, 250, 255, 200, 1}},
	fire       = {bg = {31, 9, 7}, border = {240, 90, 40, 255, 2}},
	ice        = {bg = {10, 23, 36}, border = {170, 230, 255, 255, 2}},
	wind       = {bg = {7, 27, 17}, border = {90, 220, 120, 255, 2}},
	earth      = {bg = {30, 22, 9}, border = {220, 160, 50, 255, 2}},
	lightning  = {bg = {22, 9, 36}, border = {190, 120, 255, 255, 2}},
	water      = {bg = {6, 12, 36}, border = {50, 120, 240, 255, 2}},
	light      = {bg = {33, 30, 23}, border = {255, 245, 200, 255, 2}},
	dark       = {bg = {9, 5, 15}, border = {120, 70, 170, 255, 2}},
	moogle     = {bg = {34, 30, 36}, border = {230, 50, 70, 255, 2}},
	chocobo    = {bg = {38, 32, 9}, border = {250, 210, 60, 255, 2}},
	mythril    = {bg = {25, 28, 34}, border = {200, 210, 225, 255, 2}},
	tonberry   = {bg = {14, 27, 20}, border = {255, 150, 40, 255, 2}},
}

themes.order = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok', 'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse', 'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo', 'mythril', 'tonberry'}

return themes

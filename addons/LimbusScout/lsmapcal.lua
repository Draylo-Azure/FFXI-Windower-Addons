-- lsmapcal.lua - map line-ups that come with LimbusScout (floors lined up in game).
-- Your own line-ups go in data/map_cal.lua and take priority over these.
return {
    s = {
        T = 1.282,
        TC = 1.371,
        TENT = 1.149,
    },
    at = {
        TC1 = {ox = -72.460, oy = -345.984},
        TC2 = {ox = 252.431, oy = -374.310},
        TC3 = {ox = 642.094, oy = -340.026},
        TE1 = {ox = 412.232, oy = 111.744},
        TE2 = {ox = 668.973, oy = 121.250},
        TE3 = {ox = 819.247, oy = 72.141},
        TE4 = {ox = 1077.904, oy = 79.413},
        TENT = {ox = -408.783, oy = 301.369},
        TN1 = {ox = 412.258, oy = 833.889},
        TN2 = {ox = 615.908, oy = 845.030},
        TN3 = {ox = 819.400, oy = 795.300},
        TN4 = {ox = 1022.592, oy = 799.687},
        TW1 = {ox = 410.307, oy = 468.812},
        TW2 = {ox = 615.732, oy = 480.436},
        TW3 = {ox = 819.518, oy = 430.693},
        TW4 = {ox = 1076.536, oy = 437.339},
    },
    learn = {},
    -- teleports found in game on maps that don't draw them
    pads = {
        TC1 = {{340, 332}},
        TC2 = {{229, 371}},
        TC3 = {{279, 340}},
    },
}

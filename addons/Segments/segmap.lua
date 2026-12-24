-- segmap.lua - the Sheol floor map for Segments (//seg map).
-- Maps: drawn by Deridjian for BG Wiki (bg-wiki.com, Category:Odyssey), used with credit.
-- Each floor is the same every run, so the map shows where you are on it, plus the
-- halo (coloured by state), the Ethereal Junctions, the confluxes and your party.
--
-- Where each floor sits in the game world comes from ffxicreator's Minimaps addon
-- (github.com/ffxicreator/minimaps), who recorded the confluxes and the floors' walls; both
-- copies of the Walk of Echoes use the same layout. So there is nothing to line up, and where you
-- stand says which floor you're on.

local images = require('images')
local texts = require('texts')
local files = require('files')
local M = {}
local ctx

local MAP_DIR
M.FLOORS = {A = 7, B = 6, C = 4}
-- part of each 512x512 map that's shown (x, y, size), filled in per map
M.CROP = {}
M.CROP_ALL = {48, 72, 416}      -- the maps are cut to the middle (the floors), which keeps them big
-- Zoom: scroll over the map. Windower pictures can't show part of a picture, so each map is
-- also cut into 13x13 tiles of 32 pixels (images/maps/<floor>/<row>_<col>.png) and a zoomed
-- view shows just the tiles that fit. Zoom steps = how many tiles across are shown.
-- Most tiles are plain parchment, the same on every map, so those are kept once in
-- images/maps/bg/ and each floor only has its own tiles (the ones with the floor drawn on).
M.OWN = {
    A1 = {"0_4", "0_5", "0_6", "0_7", "0_8", "4_5", "4_6", "4_7", "4_8", "5_1", "5_2", "5_3", "5_4", "5_5", "5_6", "5_7", "5_8", "6_2", "6_3", "6_4", "6_5", "6_6", "6_7", "6_8", "7_4", "7_5", "7_6", "7_7", "8_4"},
    A2 = {"0_4", "0_5", "0_6", "0_7", "0_8", "3_2", "3_3", "3_4", "3_5", "3_6", "3_7", "3_8", "4_4", "4_5", "4_6", "4_7", "4_8", "5_4", "5_5", "5_6", "5_7", "5_8", "6_4", "6_5", "6_6", "6_7", "6_8", "6_9", "6_10", "6_11", "7_4", "7_5", "7_6", "7_7", "7_8", "7_9", "7_10", "7_11"},
    A3 = {"0_4", "0_5", "0_6", "0_7", "0_8", "4_4", "4_5", "4_6", "4_7", "4_8", "4_9", "4_10", "5_4", "5_5", "5_6", "5_7", "5_8", "5_9", "5_10", "5_11", "6_4", "6_5", "6_6", "6_7", "6_8", "7_2", "7_3", "7_4", "7_5", "7_6"},
    A4 = {"0_4", "0_5", "0_6", "0_7", "0_8", "4_5", "4_6", "4_7", "4_8", "5_5", "5_6", "5_7", "5_8", "6_2", "6_3", "6_4", "6_5", "6_6", "6_7", "6_8", "6_9", "6_10", "6_11"},
    A5 = {"0_4", "0_5", "0_6", "0_7", "0_8", "3_1", "3_2", "3_3", "3_4", "3_5", "3_6", "3_7", "3_8", "3_9", "3_10", "3_11", "4_1", "4_2", "4_3", "4_4", "4_5", "4_6", "4_7", "4_8", "4_9", "4_10", "4_11", "5_5", "5_6", "5_7", "6_5", "6_6", "6_7", "7_6", "7_7", "7_8", "8_6", "8_7", "8_8", "8_9"},
    A6 = {"0_4", "0_5", "0_6", "0_7", "0_8", "3_6", "4_6", "4_7", "4_8", "4_9", "4_10", "5_1", "5_2", "5_3", "5_4", "5_5", "5_6", "5_7", "6_5", "6_6", "7_5", "7_6", "7_7"},
    A7 = {"0_4", "0_5", "0_6", "0_7", "0_8", "3_5", "3_6", "4_5", "4_6", "5_1", "5_2", "5_3", "5_4", "5_5", "5_6", "5_7", "5_8", "5_9", "5_10", "5_11", "5_12", "6_1", "6_2", "6_3", "6_4", "6_5", "6_6", "6_7", "6_8", "6_9", "6_10", "7_4", "7_5", "7_6", "7_8"},
    B1 = {"0_7", "3_4", "3_5", "3_7", "3_8", "4_5", "4_6", "4_7", "4_8", "4_9", "4_10", "5_5", "5_6", "5_7", "6_5", "6_6", "7_3", "7_4", "7_5", "7_6", "7_7", "8_6", "9_6"},
    B2 = {"0_7", "4_1", "4_2", "4_3", "4_4", "4_5", "4_7", "4_8", "5_4", "5_5", "5_6", "5_7", "5_8", "6_4", "6_5", "6_6", "6_7", "7_0", "7_1", "7_2", "7_3", "7_4"},
    B3 = {"0_7", "3_4", "3_6", "3_7", "3_8", "3_9", "3_10", "3_11", "4_4", "4_5", "4_6", "4_7", "5_0", "5_1", "5_2", "5_3", "5_4", "5_5", "5_6", "5_7", "5_8", "6_2", "6_3", "6_4", "6_5", "6_6", "6_7", "6_8", "7_4", "7_5", "7_6", "7_7"},
    B4 = {"0_7", "3_0", "3_1", "3_2", "3_3", "3_4", "3_7", "3_8", "4_4", "4_5", "4_6", "4_7", "4_8", "5_4", "5_5", "5_6", "5_7", "5_8", "6_4", "6_5", "6_6", "6_7", "6_8", "6_9", "6_10", "6_11", "6_12", "7_4", "7_5", "7_6", "7_7", "7_8"},
    B5 = {"0_7", "2_3", "2_4", "2_5", "2_6", "3_5", "3_6", "3_7", "4_4", "4_5", "4_6", "4_7", "5_4", "5_5", "5_6", "5_7", "5_8", "6_0", "6_1", "6_2", "6_3", "6_4", "6_5", "6_6", "6_7", "6_8", "7_4", "7_5", "7_6", "7_7", "7_8", "7_9", "7_10", "7_11", "8_6", "8_7", "8_9"},
    B6 = {"0_7", "4_4", "4_5", "4_6", "4_7", "4_8", "4_9", "4_10", "5_4", "5_5", "5_6", "5_7", "5_8", "6_4", "6_5", "6_6", "6_7", "6_8", "6_9", "6_10", "6_11", "6_12", "7_6"},
    C1 = {"0_7", "3_7", "3_8", "3_9", "3_10", "3_11", "4_6", "4_7", "4_8", "5_2", "5_3", "5_4", "5_5", "5_6", "5_7", "5_8", "6_4", "6_5", "6_6", "6_7", "6_8", "7_8"},
    C2 = {"0_7", "3_3", "3_4", "3_5", "3_6", "4_5", "4_6", "4_7", "5_1", "5_2", "5_3", "5_4", "5_5", "5_6", "5_7", "5_8", "5_9", "5_10", "5_11", "6_5", "6_6", "6_7"},
    C3 = {"0_7", "2_7", "2_8", "3_7", "3_8", "4_2", "4_3", "4_4", "4_5", "4_6", "4_7", "5_2", "5_3", "5_4", "5_5", "5_6", "5_7", "6_5", "6_6", "6_7", "7_5", "7_6", "7_7", "7_8", "7_9", "7_10", "8_4", "8_5", "9_4", "9_5"},
    C4 = {"0_7", "3_6", "4_5", "4_6", "4_7", "5_5", "5_6", "5_7", "6_1", "6_2", "6_3", "6_4", "6_5", "6_6", "6_7", "6_8", "6_9", "6_10", "6_11", "7_5", "7_6", "7_7", "7_8", "7_9"},
}
local own_set = {}
local function tile_path(key, r, c)
    if not own_set[key] then
        own_set[key] = {}
        for _, t in ipairs(M.OWN[key] or {}) do own_set[key][t] = true end
    end
    local t = r .. '_' .. c
    return MAP_DIR .. (own_set[key][t] and key or 'bg') .. '/' .. t .. '.png'
end
local ZOOM_N = {13, 10, 8, 6, 4}
local TILE = 32
local tiles = {}                   -- pool of tile pictures
local view = {tx = 0, ty = 0, n = 13, cx = 208, cy = 208, manual = false}   -- shown tiles, the centre (crop pixels), moved by hand?
local pan = nil                    -- right button held over the map: dragging the zoomed view
-- every conflux (V1 = "Veridical Conflux #1" ...), translocator (T) and the exit (X) on the maps:
-- {floor, x, y on the 512x512 map, where it goes}. E = where you start on floor 1 (rough).
M.PT = {
    A = {V1 = {1, 215.8, 266.2, 'Floor 2'}, V2 = {2, 313.5, 304.5, 'Floor 1'}, V3 = {2, 243.8, 194.1, 'Floor 3'}, V4 = {3, 249.4, 305.3, 'Floor 2'}, V5 = {3, 310.7, 258.6, 'Floor 4'}, V6 = {4, 254.8, 279.3, 'Floor 3'}, V7 = {4, 304.3, 283.3, 'Floor 5'}, V8 = {5, 221.2, 210.6, 'Floor 4'}, V9 = {5, 293.3, 210.5, 'Floor 6'}, V10 = {6, 214.3, 261.1, 'Floor 5'}, V11 = {6, 273.5, 219.8, 'Floor 7'}, V12 = {7, 210.5, 275.2, 'Floor 6'}, T1 = {1, 215.8, 296.2, 'Translocator'}, T2 = {3, 286.1, 258.7, 'Translocator'}, T3 = {5, 256.3, 319.8, 'Translocator'}, X = {7, 324.6, 261.4, 'Exit'}, E = {1, 205.3, 322.8, 'Start'}},
    B = {V1 = {1, 263.5, 226.9, 'Floor 2'}, V2 = {2, 193.4, 292.7, 'Floor 1'}, V3 = {2, 234.8, 229.6, 'Floor 3'}, V4 = {3, 198.3, 242.1, 'Floor 2'}, V5 = {3, 311.7, 194.1, 'Floor 4'}, V6 = {4, 196.9, 219.6, 'Floor 3'}, V7 = {4, 318.8, 301.3, 'Floor 5'}, V8 = {5, 270.3, 187.1, 'Floor 4'}, V9 = {5, 197.8, 279.5, 'Floor 6'}, V10 = {6, 331.0, 280.2, 'Floor 5'}, T1 = {1, 253.5, 311.1, 'Translocator'}, T2 = {3, 202.5, 285.3, 'Translocator'}, T3 = {6, 301.6, 220.6, 'Translocator'}, X = {5, 305.6, 307.3, 'Exit'}, E = {1, 242.9, 340.3, 'Start'}},
    C = {V1 = {1, 278.8, 203.2, 'Floor 2'}, V2 = {2, 226.7, 258.7, 'Floor 1'}, V3 = {2, 285.2, 258.6, 'Floor 3'}, V4 = {3, 241.9, 243.1, 'Floor 2'}, V5 = {3, 263.6, 303.7, 'Floor 4'}, V6 = {4, 209.6, 287.6, 'Floor 3'}, T1 = {1, 216.7, 255.1, 'Translocator'}, T2 = {2, 255.7, 215.4, 'Translocator'}, X = {4, 294.6, 280.2, 'Exit'}, E = {1, 186.1, 243.3, 'Start'}},
}
-- each floor in the game world: {game x, game y, the same spot on the 512x512 map (x, y), map pixels
-- per yalm, then the drawn floor's edges in game positions: west, east, south, north}
M.WORLD = {
    A1 = {160, 220, 216.05, 266.25, 0.5011, 132, 345, 111, 344},
    A2 = {-80, -660, 313.56, 303.91, 0.5011, -339, -71, -664, -425},
    A3 = {336, -600, 287.59, 258.91, 0.5011, 133, 429, -696, -534},
    A4 = {-140, -280, 254.4, 273.1, 0.5011, -227, -15, -304, -158},
    A5 = {-480, -20, 223.69, 209.9, 0.5441, -494, -345, -239, 18},
    A6 = {-640, 620, 214.04, 260.3, 0.5011, -650, -492, 493, 744},
    A7 = {-320, 580, 213.69, 275, 0.5011, -345, -96, 496, 750},
    B1 = {700, -640, 263.38, 229.02, 0.5038, 576, 816, -858, -537},
    B2 = {-700, -760, 193.74, 293.27, 0.5038, -705, -451, -769, -591},
    B3 = {180, 640, 197.77, 244.17, 0.5038, 176, 417, 493, 744},
    B4 = {520, 700, 195.41, 220.37, 0.5038, 525, 777, 496, 748},
    B5 = {280, -100, 267.97, 186.39, 0.5038, 131, 385, -383, -93},
    B6 = {-500, 200, 330.25, 281.25, 0.5038, -745, -497, 165, 343},
    C1 = {632, 340, 272.54, 203.05, 0.494, 459, 746, 140, 344},
    C2 = {-752, -420, 229.3, 258.25, 0.494, -742, -655, -464, -320},
    C3 = {648, -140, 246.1, 242.78, 0.494, 530, 787, -393, 28},
    C4 = {-352, 180, 210.18, 288.78, 0.494, -352, -176, 141, 376},
}
-- where the monster camps are (map pixels), from Logical's Sheol B and C maps (FFXIAH). An Agon Halo
-- always comes with a camp, so on a floor that has one these are the places to look.
M.CAMPS = {
    B1 = {{213.4, 187.9}, {295, 183.9}, {225.8, 250.2}, {272.7, 246.2}},
    B2 = {{203.7, 274.9}, {226.2, 271.2}, {241.8, 255.6}, {269.1, 250.1}, {287.3, 235.3}, {309.6, 236.3}},
    B3 = {{288.9, 206.8}, {208.5, 222.1}, {227.9, 223.3}, {293.5, 246}, {291.8, 260.7}, {293.3, 312.2}},
    B4 = {{292.9, 205}, {217.3, 221.9}, {215, 243.1}, {294.4, 270.5}, {282.2, 288.2}, {217.5, 313.1}},
    B5 = {{279.5, 200.8}, {216.4, 212.7}, {234, 213.4}, {232.6, 248.6}, {291, 273.5}, {226.9, 291}, {289.2, 317.6}},
    B6 = {{242.6, 217.9}, {266.1, 239}, {236.9, 265}, {262.9, 280.4}, {318, 263.4}},
    C1 = {{249.9, 211.3}, {318, 241.9}, {319.8, 269}, {274.8, 263.1}, {320.5, 296}, {227.2, 281.4}},
    C2 = {{269.2, 261}, {250.9, 278.4}, {240.4, 259}},
    C3 = {{303.4, 173.4}, {257.9, 250}, {280.8, 253.4}, {222.5, 274}, {245.3, 267.1}, {239.6, 290}, {197.3, 363.1}},
    C4 = {{249.9, 213.9}, {266.9, 213.9}, {227.3, 228.9}, {284.7, 229.4}, {227.3, 300.9}, {285.6, 297.1}},
}
M.HALO_FLOORS = {A = {[1] = true, [3] = true, [5] = true, [7] = true}, B = {[1] = true, [3] = true, [5] = true, [6] = true},
                 C = {[1] = true, [2] = true, [3] = true, [4] = true}}

-- Halo and chest spots you've actually come across: the chests pick from fixed places, so these fill
-- in run by run. Each character writes only its own data/spots_<name>.lua; every window reads them all.
local spots, mine = {}, {}         -- spots[key] = {{kind, x, y} ...} ('h' halo, 'c' chest), game positions
local live = {}                    -- chests in sight right now
local spots_for, spots_dirty, spots_saved = nil, false, 0
local function my_name()
    local p = windower.ffxi.get_player()
    return p and p.name:lower() or nil
end
local function read_spots(name)
    local f = loadfile(windower.addon_path .. 'data/' .. name)
    if f and setfenv then setfenv(f, {}) end          -- only data: nothing reachable from it
    local ok, t = pcall(function() return f and f() end)
    return ok and type(t) == 'table' and t or {}
end
-- add a spot unless it's (nearly) there already; true when it was new
local function put_spot(list, key, kind, x, y)
    list[key] = list[key] or {}
    for _, p in ipairs(list[key]) do
        if p[1] == kind and (p[2] - x) ^ 2 + (p[3] - y) ^ 2 < 36 then return false end
    end
    table.insert(list[key], {kind, x, y})
    return true
end
function M.load_spots()
    spots, mine = {}, {}
    spots_for = my_name()
    for _, name in ipairs(windower.get_dir(windower.addon_path .. 'data/') or {}) do
        if name:match('^spots_.+%.lua$') then
            local t = read_spots(name)
            local own = name == 'spots_' .. (spots_for or '') .. '.lua'
            for key, list in pairs(t) do
                if M.WORLD[key] and type(list) == 'table' then
                    for _, p in ipairs(list) do
                        if tonumber(p[2]) and tonumber(p[3]) then
                            put_spot(spots, key, p[1], p[2], p[3])
                            if own then put_spot(mine, key, p[1], p[2], p[3]) end
                        end
                    end
                end
            end
        end
    end
end
function M.save_spots()
    if not spots_dirty or not spots_for then return end
    spots_dirty = false
    local out = {}
    for key, list in pairs(mine) do
        local l = {}
        for _, p in ipairs(list) do l[#l + 1] = ('{%q, %.1f, %.1f}'):format(p[1], p[2], p[3]) end
        out[#out + 1] = ('    %s = {%s}'):format(key, table.concat(l, ', '))
    end
    table.sort(out)
    files.new('data/spots_' .. spots_for .. '.lua'):write('return {\n' .. table.concat(out, ',\n') .. '\n}\n')
end
-- twice a second inside a Sheol, map open or not
function M.watch(L, me, now)
    if not L then return end
    if spots_for ~= my_name() then M.load_spots() end
    live = {}
    local function seen(kind, x, y)
        local f = M.floor_at(L, x, y)
        if not f then return end
        local key = L .. f
        put_spot(spots, key, kind, x, y)
        if put_spot(mine, key, kind, x, y) then spots_dirty = true end
    end
    for _, m in pairs(ctx.mobs(now)) do
        local nm = m.name
        if nm and m.x and (m.x ~= 0 or m.y ~= 0) and m.valid_target and (m.x - me.x) ^ 2 + (m.y - me.y) ^ 2 < 2500 then
            if nm == 'Agon Halo' and (m.hpp or 0) > 0 then seen('h', m.x, m.y)
            elseif nm:find('Chest', 1, true) or nm:find('Coffer', 1, true) or nm:find('Strongbox', 1, true) then
                live[#live + 1] = {name = nm, x = m.x, y = m.y, z = m.z or 0, id = m.id, index = m.index}   -- (4.7: id and index, to open it)
                seen('c', m.x, m.y)
            else
                -- which way a conflux leads, by its number: odd goes up a floor, even goes back down
                local n = tonumber(nm:match('^Veridical Conflux #(%d+)') or '')
                local f = n and M.floor_at(L, m.x, m.y)
                if f then
                    local px, py = M.WORLD[L .. f][3] + (m.x - M.WORLD[L .. f][1]) * M.WORLD[L .. f][5], M.WORLD[L .. f][4] - (m.y - M.WORLD[L .. f][2]) * M.WORLD[L .. f][5]
                    local best, bd
                    for id, p in pairs(M.PT[L]) do
                        if p[1] == f and id:sub(1, 1) == 'V' then
                            local d = (p[2] - px) ^ 2 + (p[3] - py) ^ 2
                            if not bd or d < bd then best, bd = p, d end
                        end
                    end
                    if best and bd < 400 then
                        local to = 'Floor ' .. (n % 2 == 1 and f + 1 or f - 1)
                        if best[4] ~= to then          -- drawn the other way round: the floor's two confluxes trade names
                            for id, p in pairs(M.PT[L]) do
                                if p ~= best and p[1] == f and id:sub(1, 1) == 'V' and p[4] == to then p[4] = best[4] end
                            end
                            best[4] = to
                        end
                    end
                end
            end
        end
    end
    if spots_dirty and now - spots_saved > 10 then spots_saved = now; M.save_spots() end
end
function M.count_spots()
    local h, c = 0, 0
    for _, list in pairs(spots) do for _, p in ipairs(list) do if p[1] == 'h' then h = h + 1 else c = c + 1 end end end
    return h, c
end

local browse = nil                 -- looking at another floor with [<] [>]

-- the floor of Sheol L at a game position (no two floors of a Sheol share ground)
function M.floor_at(L, x, y)
    local best, bd
    for key, w in pairs(M.WORLD) do
        if key:sub(1, 1) == L then
            local dx = math.max(w[6] - x, 0, x - w[7])
            local dy = math.max(w[8] - y, 0, y - w[9])
            local d = math.max(dx, dy)
            if not bd or d < bd then best, bd = tonumber(key:sub(2)), d end
        end
    end
    return bd and bd < 25 and best or nil
end

---------------------------------------------------------------- pictures
local function pic(path, w)
    local p = images.new({texture = {fit = false}, size = {width = w or 10, height = w or 10}, draggable = false})
    if path then p:path(path) end
    return p
end
local function solid(r, g, b, a)
    return images.new({color = {alpha = a, red = r, green = g, blue = b}, texture = {fit = false},
        size = {width = 10, height = 10}, draggable = false})
end
local function txt(size, bold)
    return texts.new('', {pos = {x = 0, y = 0},
        text = {font = 'Consolas', size = size, stroke = {width = 2, alpha = 230, red = 0, green = 0, blue = 0}},
        bg = {visible = false}, flags = {draggable = false, bold = bold}})
end

local P = {}                       -- made on first open
local ui = {}                      -- pools of marker pictures and labels
local function make()
    if P.frame then return end
    P.frame = solid(10, 13, 26, 230)
    P.edge = solid(255, 196, 70, 255)
    P.map = pic(nil, 256)
    for i = 1, 100 do tiles[i] = pic(nil, 32) end      -- made before the marks, so the marks draw over them
    P.title = txt(10, true)
    P.btn = txt(9, false)
    P.credit = txt(7, false)
    P.hint = txt(9, true)
end
-- the i-th object of a pool, made the first time it's needed
local function pool(name, i, make_)
    ui[name] = ui[name] or {}
    if not ui[name][i] then ui[name][i] = make_() end
    return ui[name][i]
end

---------------------------------------------------------------- state
local open, demo = false, false
local preview = nil     -- outside Sheol: which Sheol's floors you're looking at ('A', 'B' or 'C')
local cur_key, shown_key = nil, nil
local geo = nil
local last = 0
local function size() return math.max(120, math.min(700, ctx.data().map_size or 260)) end
function M.key()
    local L = demo and 'A' or ctx.sheol() or preview
    if not L then return nil end
    return L .. math.max(1, math.min(M.FLOORS[L], browse or (demo and 1) or (preview and 1) or ctx.floor() or 1))
end

-- game (x, y) -> map picture pixels (512 space) for this floor
local function to_px(key, x, y)
    local w = M.WORLD[key]
    if not w then return nil end
    return w[3] + (x - w[1]) * w[5], w[4] - (y - w[2]) * w[5]
end
-- 512-space pixel -> screen
local function cur_crop()
    local base = M.CROP[geo.key] or M.CROP_ALL
    if view.n >= 13 then return base end
    return {base[1] + view.tx * TILE, base[2] + view.ty * TILE, view.n * TILE}
end
local function to_screen(px, py)
    local cr = cur_crop()
    local k = geo.ms / cr[3]
    return geo.mx + (px - cr[1]) * k, geo.my + (py - cr[2]) * k
end
local function from_screen(sx, sy)
    local cr = cur_crop()
    local k = geo.ms / cr[3]
    return cr[1] + (sx - geo.mx) / k, cr[2] + (sy - geo.my) / k
end

local function hide_marks()
    for _, list in pairs(ui) do for _, o in ipairs(list) do o:hide() end end
end

function M.layout()
    local d = ctx.data()
    local key = M.key() or shown_key or 'A1'
    local s = size()
    local pad = math.floor(s * 0.03) + 3
    local th = math.floor(s * 0.075) + 8
    local x, y = d.map_x, d.map_y
    if not x or not y then          -- never moved: the middle of the screen, clear of the panels at the sides
        local ws = windower.get_windower_settings()
        x = math.floor((ws.ui_x_res or 1280) / 2 - (s + pad * 2) / 2)
        y = math.floor((ws.ui_y_res or 720) / 2 - (s + pad * 2 + th * 2) / 2)
    end
    geo = {key = key, x = x, y = y, w = s + pad * 2, h = s + pad * 2 + th * 2, mx = x + pad, my = y + pad + th, ms = s, th = th, pad = pad}
    P.frame:pos(x, y); P.frame:size(geo.w, geo.h)
    P.edge:pos(x, y + th + pad - 2); P.edge:size(geo.w, 1)
    if shown_key ~= key then
        view.manual = false             -- new floor: follow you again
        P.map:path(MAP_DIR .. key .. '.png')
        shown_key = key
    end
    P.map:pos(geo.mx, geo.my); P.map:size(s, s)
    M.place_tiles(true)
    local fs = math.max(7, math.floor(s / 26))
    local L, fl = key:sub(1, 1), tonumber(key:sub(2))
    P.title:size(fs + 1)
    P.title:text(('\\cs(255,214,96)Sheol %s\\cr  Floor %d%s'):format(L, fl, (preview and not ctx.sheol()) and '  \\cs(150,200,255)(Preview)\\cr' or browse and '  \\cs(150,200,255)(Looking Around)\\cr' or ''))
    P.title:pos(x + pad, y + pad - 1)
    P.btn:size(fs)
    P.btn:text('[<] [>]  [Back To Me ]  [x]')
    P.btn:pos(x + pad, y + geo.h - th + 2)
    local cs = math.max(6, fs - 2)
    P.credit:size(cs)
    P.credit:text('\\cs(90,70,40)map: Deridjian, BG Wiki\\cr')
    local cw_ = P.credit:extents()
    if not cw_ or cw_ <= 0 then cw_ = cs * 0.75 * 22 end
    P.credit:pos(geo.mx + s - cw_ - 2, geo.my + s - cs * 1.9)
    geo.btn_y = y + geo.h - th
    geo.cw = fs * 1.1
    local bw = P.btn:extents()
    local mcw = bw and (bw - 4) / 27
    -- right after the text changes the game can report a wrong size: only trust a sane one
    if mcw and mcw > fs * 0.4 and mcw < fs * 3 then geo.cw = mcw
    elseif not M.remeasure then
        M.remeasure = true
        coroutine.schedule(function() M.remeasure = nil; if open then M.layout() end end, 0.2)
    end
end

-- show the map whole, or the tiles of the zoomed part
local function zoom_n() return ZOOM_N[math.max(1, math.min(#ZOOM_N, ctx.data().map_zoom or 3))] end
local placed = nil
function M.place_tiles(force)
    if not geo then return end
    local n = zoom_n()
    view.n = n
    if n >= 13 then
        if open then P.map:show() end
        for _, t in ipairs(tiles) do t:hide() end
        placed = nil
        return
    end
    local tx = math.max(0, math.min(13 - n, math.floor(view.cx / TILE - n / 2 + 0.5)))
    local ty = math.max(0, math.min(13 - n, math.floor(view.cy / TILE - n / 2 + 0.5)))
    local sig = geo.key .. n .. ':' .. tx .. ',' .. ty .. ':' .. geo.mx .. ',' .. geo.my .. ',' .. geo.ms
    if not force and placed == sig then return end
    placed = sig
    view.tx, view.ty = tx, ty
    P.map:hide()
    local ts = geo.ms / n
    local i = 0
    for r = 0, n - 1 do
        for c = 0, n - 1 do
            i = i + 1
            local t = tiles[i]
            if not t then t = pic(nil, 32); tiles[i] = t end
            t:path(tile_path(geo.key, ty + r, tx + c))
            t:pos(math.floor(geo.mx + c * ts + 0.5), math.floor(geo.my + r * ts + 0.5))
            local w = math.floor(geo.mx + (c + 1) * ts + 0.5) - math.floor(geo.mx + c * ts + 0.5)
            local h = math.floor(geo.my + (r + 1) * ts + 0.5) - math.floor(geo.my + r * ts + 0.5)
            t:size(w, h)
            if open then t:show() end
        end
    end
    for k = i + 1, #tiles do tiles[k]:hide() end
end

function M.draw_marks(now)
    if not geo then return end
    local key = geo.key
    local L, fl = key:sub(1, 1), tonumber(key:sub(2))
    local used = {}
    local pulse = 0.5 + 0.5 * math.sin(now * 5)
    local fs = math.max(7, math.floor(geo.ms / 34))
    local k = geo.ms / cur_crop()[3]                -- screen pixels per map pixel
    local function next_of(name, make_)
        used[name] = (used[name] or 0) + 1
        return pool(name, used[name], make_)
    end
    local function inside(sx, sy) return sx >= geo.mx and sy >= geo.my and sx <= geo.mx + geo.ms and sy <= geo.my + geo.ms end
    local function image(name, file, sx, sy, r, cr, cg, cb, a)
        local o = next_of(name, function() return pic(MAP_DIR .. 'marks/' .. file) end)
        o:pos(math.floor(sx - r), math.floor(sy - r)); o:size(math.floor(r * 2), math.floor(r * 2))
        o:color(cr, cg, cb); o:alpha(math.floor(a)); o:show()
        return o
    end
    local function label(text, sx, sy, cr, cg, cb)
        local l = next_of('labels', function()
            return texts.new('', {pos = {x = 0, y = 0}, text = {font = 'Arial', size = 8, stroke = {width = 0}},
                flags = {draggable = false, bold = true}, bg = {visible = true, alpha = 190, red = 20, green = 16, blue = 10}, padding = 1})
        end)
        l:size(fs); l:text(text); l:color(cr, cg, cb)
        -- keep the words on the map: left of the mark when there's no room on the right
        if sx + #text * fs * 0.8 > geo.mx + geo.ms then sx = sx - #text * fs * 0.8 - fs * 2.4 end
        l:pos(math.floor(sx), math.floor(sy - fs * 0.8)); l:show()
    end
    -- a pulsing ring with a name
    local function ring(px, py, cr, cg, cb, text, big)
        if not px then return end
        local sx, sy = to_screen(px, py)
        if not inside(sx, sy) then return end
        local r = math.max(big and 9 or 6, (big and 8 or 5) * k) * (1 + 0.25 * pulse)
        if big then image('glows', 'glow.png', sx, sy, r * 1.4, cr, cg, cb, 80 + 100 * pulse) end
        image('rings', 'ring.png', sx, sy, r, cr, cg, cb, 190 + 60 * pulse)
        if text then label(text, sx + r + 2, sy, cr, cg, cb) end
    end

    -- zoomed in: keep you in view (until you move it yourself)
    local me = not demo and not browse and windower.ffxi.get_mob_by_target('me') or nil
    local mpx, mpy
    if demo then mpx, mpy = 256 + math.cos(now * 0.4) * 30, 270 + math.sin(now * 0.4) * 22
    elseif me then mpx, mpy = to_px(key, me.x, me.y) end
    if mpx and view.n < 13 and not view.manual then
        local base = M.CROP[key] or M.CROP_ALL
        view.cx, view.cy = mpx - base[1], mpy - base[2]
        M.place_tiles(false)
    end

    if not mpx and view.n < 13 and not view.manual then      -- not found yet: the middle of the floor
        local n, x, y = 0, 0, 0
        for id, p in pairs(M.PT[L] or {}) do if p[1] == fl then n, x, y = n + 1, x + p[2], y + p[3] end end
        local base = M.CROP[key] or M.CROP_ALL
        if n > 0 then view.cx, view.cy = x / n - base[1], y / n - base[2]; M.place_tiles(false) end
    end
    local names = view.n < 13          -- the whole map already has the confluxes' names printed on it

    -- confluxes, translocators and the exit: where they are is drawn on the map itself
    for id, p in pairs(M.PT[L] or {}) do
        if p[1] == fl and id ~= 'E' then
            if id == 'X' then ring(p[2], p[3], 120, 255, 150, names and p[4])
            elseif id:sub(1, 1) == 'T' then ring(p[2], p[3], 200, 150, 255, names and 'Warp')
            else ring(p[2], p[3], 110, 200, 255, names and p[4]) end
        end
    end

    -- faint: monster camps (red), halo spots (orange ring) and chest spots (gold) seen on earlier runs
    local ag0 = not demo and not browse and ctx.agon() or nil
    if ctx.data().map_spots ~= false then
        local quiet = (ag0 and ag0.hx) and true or false          -- the halo's been found: fewer marks
        local function faint(file, px, py, r, cr, cg, cb, a)
            if not px then return end
            local sx, sy = to_screen(px, py)
            if inside(sx, sy) then image('spots_' .. file:sub(1, 1), file, sx, sy, math.max(3, r * k), cr, cg, cb, a) end
        end
        if not quiet and (M.HALO_FLOORS[L] or {})[fl] then
            for _, p in ipairs(M.CAMPS[key] or {}) do faint('dot.png', p[1], p[2], 2.2, 210, 40, 60, 120) end
        end
        for _, p in ipairs(spots[key] or {}) do
            local px, py = to_px(key, p[2], p[3])
            if p[1] == 'c' then faint('dot.png', px, py, 1.8, 255, 200, 40, 150)
            elseif not quiet then faint('ring.png', px, py, 4, 255, 120, 60, 130) end
        end
        if demo then
            faint('dot.png', 222, 235, 1.8, 255, 200, 40, 150); faint('dot.png', 265, 300, 1.8, 255, 200, 40, 150)
            faint('ring.png', 232, 258, 4, 255, 120, 60, 130)
        end
    end
    if not demo and not browse then
        for _, c in ipairs(live) do
            local px, py = to_px(key, c.x, c.y)
            ring(px, py, 255, 220, 70, c.name:find('Chest', 1, true) and 'Chest' or c.name:find('Coffer', 1, true) and 'Coffer' or 'Strongbox')
        end
    end

    local hx, hy
    if demo then
        ring(250, 240, 255, 214, 96, '#2')
        hx, hy = 275, 258
        ring(hx, hy, 255, 120, 90, 'Agon Halo', true)
    else
        local ag = ctx.agon()
        if ag and ag.hx and not browse then
            local c = ({unbroken = {255, 110, 80}, breached = {255, 214, 96}, shattered = {120, 255, 150}})[ag.state] or {200, 200, 200}
            hx, hy = to_px(key, ag.hx, ag.hy)
            ring(hx, hy, c[1], c[2], c[3], ctx.agon_name and ctx.agon_name() or 'Agon Halo', true)
            if ag.state == 'shattered' then hx = nil end
        end
        for _, m in pairs(ctx.mobs(now)) do
            local nm = m.name
            if nm and m.x and (m.x ~= 0 or m.y ~= 0) and m.valid_target ~= false and nm:find('Ethereal Junction', 1, true)
                and me and math.abs((m.z or 0) - (me.z or 0)) < 25 and (m.x - me.x) ^ 2 + (m.y - me.y) ^ 2 < 2500 then
                local px, py = to_px(key, m.x, m.y)
                ring(px, py, 255, 214, 96, nm:match('#%d+') or 'Junction')
            end
        end
    end

    -- a dotted line from you to the halo while it's there
    if mpx and hx then
        local ax, ay = to_screen(mpx, mpy)
        local bx, by = to_screen(hx, hy)
        local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        local gap = math.max(6, fs * 0.9)
        for i = 1, math.min(80, math.floor(len / gap)) do
            local t = (i - 1 + (now * 2) % 1) * gap / len
            local x, y = ax + (bx - ax) * t, ay + (by - ay) * t
            if t < 1 and inside(x, y) then image('line', 'dot.png', x, y, math.max(2, fs * 0.22), 255, 130, 90, 220) end
        end
    end

    -- you and your party: a dot, an arrow for the way they face, and their name
    local people = {}
    if demo then
        people[1] = {name = 'Mogu', px = mpx - 12, py = mpy + 8, dir = now * 0.4}
        people[2] = {name = 'Kupo', px = mpx, py = mpy, dir = now * 0.4 + 1.6, me = true}
    else
        local party = not browse and windower.ffxi.get_party() or {}
        for _, slot in ipairs({'p1', 'p2', 'p3', 'p4', 'p5', 'p0'}) do      -- you last, on top
            local m = party[slot]
            local b = m and m.mob
            if b and b.x then
                local is_me = slot == 'p0'
                if is_me or (me and (b.x - me.x) ^ 2 + (b.y - me.y) ^ 2 < 60 * 60 and math.abs((b.z or 0) - (me.z or 0)) < 25) then
                    local px, py = to_px(key, b.x, b.y)
                    if px then people[#people + 1] = {name = m.name, px = px, py = py, me = is_me, dir = b.facing and b.facing} end
                end
            end
        end
    end
    for _, p in ipairs(people) do
        local sx, sy = to_screen(p.px, p.py)
        if inside(sx, sy) then
            local r = p.me and math.max(6, fs * 0.65) or math.max(4, fs * 0.5)
            local cr, cg, cb = 120, 185, 255
            if p.me then cr, cg, cb = 255, 255, 255 end
            if p.dir then
                local n = math.floor(p.dir / (2 * math.pi) * 24 + 0.5) % 24
                local o = image('arrows', 'arrow/00.png', sx, sy, r * 3.4, cr, cg, cb, 255)
                M.arrow_n = M.arrow_n or {}
                if M.arrow_n[used.arrows] ~= n then
                    M.arrow_n[used.arrows] = n
                    o:path(MAP_DIR .. ('marks/arrow/%02d.png'):format(n))
                end
            end
            image('dots', 'dot.png', sx, sy, r, cr, cg, cb, 255)
            local l = next_of('names', function() return txt(8, true) end)
            l:size(fs); l:text(p.name or ''); l:color(cr, cg, cb)
            l:pos(math.floor(sx + r + 1), math.floor(sy - r - fs)); l:show()
        end
    end
    for name, list in pairs(ui) do
        for i = (used[name] or 0) + 1, #list do list[i]:hide() end
    end
end

function M.show_all(v)
    for _, k in ipairs({'frame', 'edge', 'map', 'title', 'btn', 'credit'}) do
        if v then P[k]:show() else P[k]:hide() end
    end
    if not v then
        hide_marks()
        for _, t in ipairs(tiles) do t:hide() end
        placed = nil
    else
        M.place_tiles(true)
    end
end

-- L: open outside Sheol to look at that Sheol's floors (stays open until you close it or go into a Sheol)
function M.open(is_demo, L)
    make()
    demo = is_demo and true or false
    preview = not demo and L or nil
    browse = preview and 1 or nil
    open = true
    if not demo and not preview and not ctx.data().map_open then ctx.data().map_open = true; ctx.save() end
    M.layout(); M.show_all(true)
end
function M.leave() if open and not demo and not preview then M.hide() end end
function M.hide() if open then open, demo, browse, preview = false, false, nil, nil; M.show_all(false) end end
function M.close() ctx.data().map_open = nil; ctx.save(); open, demo, browse, preview = false, false, nil, nil; if P.frame then M.show_all(false) end end
function M.previewing() return open and preview end
function M.toggle() if open then M.close() else M.open() end end
function M.is_open() return open end

-- every frame
function M.step(now)
    if not open then return end
    if now - last < 0.1 then return end
    last = now
    if preview and ctx.sheol() then preview, browse = nil, nil end      -- walked into a Sheol: follow you there
    if (M.key() or shown_key) ~= (geo and geo.key) then M.layout() end
    M.draw_marks(now)
end

---------------------------------------------------------------- mouse: drag, buttons, Ctrl+wheel
local drag = nil
-- look at another floor without changing which floor you're on
function M.look(f)
    local L = geo.key:sub(1, 1)
    browse = math.max(1, math.min(M.FLOORS[L], f))
    if not demo and not preview and browse == ctx.floor() then browse = nil end
    view.manual = false
    M.layout(); M.draw_marks(os.clock())
end
function M.floor_changed() browse = nil end
local focused, hover = false, false   -- clicked on last / mouse over it: Esc closes it then
function M.mouse(type, x, y, delta, ctrl)
    if not open or not geo then return false end
    local inside = x >= geo.x and y >= geo.y and x <= geo.x + geo.w and y <= geo.y + geo.h
    hover = inside
    if type == 1 or type == 4 then focused = inside end
    if type == 0 and drag then
        local d = ctx.data()
        d.map_x, d.map_y = x - drag.dx, y - drag.dy
        M.layout(); M.draw_marks(os.clock())
        return true
    elseif type == 1 and inside then
        if y >= geo.btn_y then
            local c = math.floor((x - geo.x - geo.pad) / geo.cw) + 1
            local L = (geo.key):sub(1, 1)
            local fl = tonumber(geo.key:sub(2))
            if c >= 1 and c <= 3 then M.look(fl - 1); return true end
            if c >= 5 and c <= 7 then M.look(fl + 1); return true end
            if c >= 10 and c <= 22 then
                browse, view.manual = preview and 1 or nil, false; M.layout(); M.draw_marks(os.clock())
                return true
            end
            if c >= 25 and c <= 27 then M.close(); return true end
        end
        drag = {dx = x - geo.x, dy = y - geo.y}
        return true
    elseif type == 2 and drag then
        drag = nil
        ctx.save()
        return true
    elseif type == 4 and x >= geo.mx and y >= geo.my and x <= geo.mx + geo.ms and y <= geo.my + geo.ms then
        if view.n < 13 then pan = {x = x, y = y, cx = view.cx, cy = view.cy} end
        return true                     -- the game doesn't get right-clicks on the map
    elseif type == 0 and pan then
        local k = geo.ms / (view.n * TILE)          -- screen pixels per map pixel
        view.cx = math.max(0, math.min(416, pan.cx - (x - pan.x) / k))
        view.cy = math.max(0, math.min(416, pan.cy - (y - pan.y) / k))
        view.manual = true
        M.place_tiles(false); M.draw_marks(os.clock())
        return true
    elseif type == 5 and (pan or (inside and x >= geo.mx and y >= geo.my)) then
        pan = nil
        return true
    elseif type == 10 and not ctrl and x >= geo.mx and y >= geo.my and x <= geo.mx + geo.ms and y <= geo.my + geo.ms then
        local d = ctx.data()
        local z = math.max(1, math.min(#ZOOM_N, (d.map_zoom or 3) + (delta > 0 and 1 or -1)))
        if z > 1 and not windower.file_exists(MAP_DIR .. 'bg/0_0.png') then
            ctx.msg('The zoom pictures are missing from images/maps/bg/.')
            return true
        end
        if z ~= (d.map_zoom or 3) then
            -- zoom around the spot under the mouse
            local px, py = from_screen(x, y)
            local base = M.CROP[geo.key] or M.CROP_ALL
            view.cx, view.cy = px - base[1], py - base[2]
            d.map_zoom = z
            if z == 1 then view.manual = false end
            ctx.save(); M.place_tiles(true); M.draw_marks(os.clock())
        end
        return true
    elseif type == 10 and inside and ctrl then
        local d = ctx.data()
        d.map_size = math.max(120, math.min(700, size() + (delta > 0 and 20 or -20)))
        ctx.save(); M.layout(); M.draw_marks(os.clock())
        return true
    end
    return inside and (type == 1 or type == 2)
end

-- Esc while the map has focus (you clicked on it last, or the mouse is over it) closes it
function M.escape()
    if open and (focused or hover) then M.close(); focused, hover = false, false; return true end
    return false
end

function M.init(c)
    ctx = c
    MAP_DIR = windower.addon_path .. 'images/maps/'
end
-- for ontop.lua: where the map is while it's open, and whether it's being dragged
function M.rect() return open and geo and geo.w and {x = geo.x, y = geo.y, w = geo.w + 1, h = geo.h + 1} or nil end
function M.busy() return (open and (drag or pan)) and true or false end
function M.chests() return live end              -- (4.7) the chests in sight right now (for //seg chest)
return M

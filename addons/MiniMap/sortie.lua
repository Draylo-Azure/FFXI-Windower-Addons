-- sortie.lua - Sortie's whole map at once. Part of MiniMap.
-- The game cuts Outer Ra'Kaznar [U] into 16 little maps and shows the one you're standing on. These four were drawn from the zone's
-- own walkable ground (the LandSandBoat navmesh) and checked against the game's two whole maps of Outer Ra'Kaznar.
-- The gates are where the zone's own file has them; which key opens which, and which never open, as players' maps have it (Remapster's,
-- Cerberus.Kylos's on FFXIAH, and the two sets on bg-wiki.com/ffxi/Category:Sortie). Sector letters stand where the game's warps land; the ground floor's Bitzers are where they were found in game.
local M = {zones = {[133] = true, [189] = true, [275] = true}, now = 'game', kept = {}}
M.names = {both = 'Both Floors', floor = 'One Floor', game = "The Game's Pieces"}
M.order = {'both', 'floor', 'game'}
local MAPS = {
    both = {{1, 'maps/sortie/both.dat', 1.30612, -256, -219.167, name = 'Both Floors', key = 'SORTIE'}},
    floor = {
        {1, 'maps/sortie/ground.dat', 2.56, -501.76, -245.76, name = 'Ground Floor', key = 'SORTIE1', where = {-1100, -600, 1200, {'1'}}},
        {2, 'maps/sortie/basement.dat', 3.03677, 83.208, -243.853, name = 'Basement', key = 'SORTIE2', where = {100, -560, 1200, {'1'}}},
        {3, 'maps/sortie/boss.dat', 4.01254, 112.351, 273.655, name = 'Boss Rooms', key = 'SORTIE3', where = {100, -1760, 1200, {'1'}}},
    },
}
M.marks = {{'port', -460, 31.5, -139.9, 'Diaphanous Bitzer  (Sector A)'}, {'port', -408.5, -20, -139.9, 'Diaphanous Bitzer  (Sector B)'},
    {'port', -460, -71.5, -139.9, 'Diaphanous Bitzer  (Sector C)'}, {'port', -511.5, -20, -139.9, 'Diaphanous Bitzer  (Sector D)'},
    {'door', -820, 203, -170, 'Gate #A1'}, {'door', -700, 363, -180, 'Gate #A2'}, {'door', -515, 380, -180, 'Gate #A3'},
    {'door', -60, 35, -180, 'Gate #B1'}, {'door', -155, -60, -170, 'Gate #B2'}, {'door', -100, 197, -170, 'Gate #B3'},
    {'door', -315, 20, -160, 'Gate #B4'}, {'door', -315, -60, -160, 'Gate #B5'}, {'door', -220, 5, -170, 'Gate #B6'},
    {'door', -60, -325, -190, 'Gate #C1'}, {'door', -220, -403, -180, 'Gate #C2'}, {'door', -340, -283, -160, 'Gate #C3'},
    {'door', -683, -380, -170, 'Gate #D1'}, {'door', -605, -60, -160, 'Gate #D2'}, {'lock', -260, 317, -160, "Locked Gate #A\nOpens With: Ra'Kaznar Key #A"},
    {'lock', -380, 125, -160, "Locked Gate #A\nOpens With: Ra'Kaznar Key #A"}, {'lock', -363, -100, -150, "Locked Gate #B\nOpens With: Ra'Kaznar Key #B"}, {'lock', -237, -140, -150, "Locked Gate #B\nOpens With: Ra'Kaznar Key #B"},
    {'lock', -123, -140, -160, "Locked Gate #B\nOpens With: Ra'Kaznar Key #B"}, {'lock', -500, -165, -160, "Locked Gate #C\nOpens With: Ra'Kaznar Key #C"}, {'lock', -460, -325, -170, "Locked Gate #C\nOpens With: Ra'Kaznar Key #C"},
    {'lock', -405, -420, -180, "Locked Gate #C\nOpens With: Ra'Kaznar Key #C"}, {'lock', -820, -237, -170, "Locked Gate #D\nOpens With: Ra'Kaznar Key #D"}, {'lock', -675, 20, -160, "Locked Gate #D\nOpens With: Ra'Kaznar Key #D"},
    {'lock', -660, 75, -160, "Locked Gate #D\nOpens With: Ra'Kaznar Key #D"}, {'lock', -580, 243, -160, "Locked Gate #D\nOpens With: Ra'Kaznar Key #D"}, {'lock', -460, 285, -170, "Locked Gate #D\nOpens With: Ra'Kaznar Key #D"},
    {'lock', -500, 125, -160, "Locked Gate #D\nOpens With: Ra'Kaznar Key #D"}, {'lock', -700, -45, -170, "Locked Gate #D\nOpens With: Ra'Kaznar Key #D"}, {'lock', -723, -140, -160, "Locked Gate #D\nOpens With: Ra'Kaznar Key #D"},
    {'dead', 700, -125, 100, 'Dead End\nThis Gate Never Opens'}, {'dead', 685, 100, 100, 'Dead End\nThis Gate Never Opens'}, {'dead', 420, 195, 100, 'Dead End\nThis Gate Never Opens'},
    {'dead', 460, 85, 100, 'Dead End\nThis Gate Never Opens'}, {'dead', 260, -75, 70, 'Dead End\nThis Gate Never Opens'}, {'door', 197, -20, 60, 'Gate To Gadget #?\nThe Way To Aminon'},
    {'dead', 940, 83, 80, 'Dead End\nThis Gate Never Opens'}, {'dead', 740, -235, 100, 'Dead End\nThis Gate Never Opens'}, {'door', 440, 140, 99, 'Naakual Gate #E\nShuts While The Naakuals Are Up'},
    {'door', 740, 120, 99, 'Naakual Gate #F\nShuts While The Naakuals Are Up'}, {'door', 720, -180, 99, 'Naakual Gate #G\nShuts While The Naakuals Are Up'}, {'door', 420, -160, 99, 'Naakual Gate #H\nShuts While The Naakuals Are Up'}}
-- the basement's gates that never open: routes keep away from them
M.sealed = {{700, -125, 100}, {685, 100, 100}, {420, 195, 100}, {460, 85, 100}, {260, -75, 70}, {940, 83, 80}, {740, -235, 100}}
-- which sector a spot is in (nil: none, or not on the ground): 10-yalm squares, row by row from the north, run-length packed
local SECT = {{-960, 480, '.404A4.84B4.8A4.81B7.8A4.81B7.8A4.36A12.33B2.1B4.8A3.1A5.1A14.16A12.24B5.1B6.12A24.9A26.10B19.12A24.9A26.10B19.13A15.4A4.9A2.5A12.5A2.10B2.5B12.16A12.5A2.1A4.4A4.4A12.5A2.9B4.4B12.16A11.6A15.5A10.6A2.5B8.5B10.17A11.6A15.5A10.6A2.5B8.4B11.17A12.8A4.4A4.4A12.5A2.5B8.5B11.16A11.10A3.5A3.4A12.4A4.4A4.1B19.16A11.10A3.5A3.4A12.4A12.1B19.16A11.10A3.5A3.4A12.4A12.1B19.16A5.1A2.1A2.10A3.5A3.4A12.4A4.4A4.1B10.1B2.1B5.17A2.6A2.9A4.4A4.8A1D2A1.1A3.5A2.6A2.18B2.18A2.6A2.9A12.9D2.2A3.5A2.6A2.18B2.18A2.6A2.9A12D2.4D2.1D2.2A3.5A2.6A2.18B2.18A2.6A2.9A4.4A4D8.1D2.2A3.5A2.6A2.18B2.18A2.1A4.1A2.17D12.1D2.2A3.4A4.4A4.16B4.17A10.17D15.2A3.4A12.13B7.17A10.17D15.2A3.4A12.13B7.17A7.24D8.5A3.4A4.4A4.13B2.1B4.21A2.1A12.12D8.4A12.12B4.4B4.25A15.13D6.5A12.12B12.25A15.13D6.5A12.12B12.28A12.12D8.4A8.16B4.4B4.29A2.6A2.13D8.4A8.17B2.6B2.30A2.6A2.13D8.4A8.17B2.6B2.30A2.6A2.13D8.4A8.17B2.6B2.30A2.6A2.13D8.4A8.17B2.6B2.29A4.4A4.13D2.1A3.1A4.1A3.1B2.14B7.4B4.21A23.9D2.1A12.1B2.13B19.18A23.9D2.1A12.1B2.13B19.18A2.5A12.1A3.9D2.5A4.5B2.13B8.4B4.1B2.18A2.17D2A1D13.4A4.4B4.4B5.2B7.11B2.18A2.17D16.4A4.4B22.11B2.18A2.17D16.4A4.4B21.12B2.18A2.17D8.4D4.4A4.4B4.4B13.12B2.15A7.2A13D11.9A4.12B13.3B5.2B7.12A23D11.8A4.8B17.3B14.13A22D11.9A2.9B18.2B13.14A13.8D12.20B9.2B7.2B13.7A4.3A14.15D4.5D1.8B1.5B4.9B2.4B14.7A27.9D10.8B10.9B21.6A27.9D10.8B10.9B21.6A21.4A2.9D4.4D2.8B2.4B4.15B15.13A13.2D4A1D2.3D4.1D2.22B2.1B8.8B13.14A13.2D17.22B32.14A13.3D16.9C4.9B33.13A6.2A5.3D13.13C3.12B8.8B4.3B7.15A2.12D21.5C3.4C4.4B8.17B2.17A3.12D21.5C3.4C4B12.16B3.17A3.11D22.5C3.4C4B12.16B3.17A3.11D7.2D5.4D4.5C3.4C4.4B8.16B3.17A3.1A4.4A4.1D2.14D2.5C7.2C2.10B2.1C12B7.17A16D3.14D2.2C10.2C2.10B3C12B7.17A16D3.14D2.2C10.2C2.10B3C12B7.21A4.4A4.17D2.2C2.1C4.1C2.2C2.13C4.4C4.29A2.6A2.17D6C1D1.4C8.13C2.6C2.30A2.6A2.17D8.4C8.13C2.6C2.30A2.6A2.17D8.4C8.13C2.6C2.30A2.6A2.17D8.4C8.13C2.6C2.29A4.4A4.16D8.4C8.12C4.4C7.25A12.13D11.5C6.13C15.25A12.13D11.5C6.13C15.25A4.4A4.13D2.1D8.4C8.12C4.4C7.21D8.12D4.4D4.5D2.5C8.24C7.17D8.12D12.5D2.2C14.18C10.17D8.12D12.5D2.2C14.18C10.17D4.16D4.4D4.5D2.2C2.1C8.1C2.18C2.1C7.18D2.18D2.6D2.6D2.2C2.1C12.4C4.9C2.5C3.18D2.18D2.6D2.6D2.2C2.1C2.6C12.9C2.5C3.18D2.18D2.6D2.6D2.2C2.9C12.9C2.5C3.18D2.18D2.6D2.6D2.1D1C2D1.8C4.4C4.9C2.5C3.17D5.1D1.2D10.1D4.4D4.4D12.4C4.4C4.9C2.2C1.1C5.16D19.1D12.4D12.4C4.4C4.9C11.16D19.1D12.4D12.4C4.4C4.9C11.16D19.1D4.4D4.4D12.4C4.4C4.9C11.16D12.4D4.1D2.6D2.5D12.4C4.4C7.6C11.16D11.5D7.6D2.6D10.5C15.5C11.17D11.5D7.6D2.6D10.5C15.6C10.17D12.4D4.9D2.5D12.4C4.4C7.5C12.16D19.10D2.5D12.5C2.9C4.4C12.16D19.10D19C7.9C23.13D19.10D19C7.9C23.13D6.1D5.24D12.16C4.4C6.1C5.1C2.9D4.1D3.32D12.36C4.8D8.42D2.36C4.8D8.80C4.8D4.84C4.404'},
    {80, 480, '.1228F4.4F4.88F16.84F16.84F4.4F8.72E8.5F3.5F12.2F5.4F4.4F4.4F8.32E8.5F3.5F19.1F27.32E8.5F3.5F19.1F27.32E8.5F3.5F3.1F15.1F2.1F4.4F4.4F8.32E8.4F4.4F4.4F12.1F2.2F2.6F2.5F8.32E8.4F12.4F15.2F2.6F2.5F8.32E8.4F12.4F15.2F2.6F2.5F8.32E8.4F4.4F4.4F5.2F8.2F2.6F2.5F8.33E2.9F7.25F4.4F4.45E2.9F7.25F12.45E2.9F7.25F12.45E2.10F6.14E2.9F4.4F4.44E4.4E4.4E1F2E5.6E8.7F2.13F4.4F4.28E12.4E11.3E8.7F2.10F15.28E12.4E11.4E6.8F2.10F15.28E4.4E4.4E8.1E2.3E8.7F2.10F7.4F4.29E2.6E2.5E8.1E2.1E12.4F5.2F5.1F3.1F2.6F2.30E2.6E2.6E6.2E18.1F16.1F2.6F2.30E2.6E2.6E6.2E18.1F16.1F2.6F2.30E2.6E2.5E8.4E12.1E2.1F12.5F2.6F2.29E4.4E4.4E8.6E8.3E2.1F12.4F4.4F4.28E24.7E6.4E3F12.4F12.28E24.8E4.5E4F11.4F12.28E4.4E16.8E4.8F5.2F5.4F4.4F4.29E6.14H2.10E2.18F2.10G6.30E6.10H6.10E2.14F6.10G6.30E6.10H6.10E2.14F6.10G6.30E6.10H6.10E2.14F6.10G6.29E8.8H4.13E3.12F4.8G8.32E8.8H4.12E4.12F4.8G8.32E8.4H2.1H6.12E2.12F6.1F2.4G8.32E8.4H10.24F10.4G8.24E4.4E8.4H12.5H1.8F1.5F12.4G9.22E16.4H19.8F19.4G8.22E16.4H19.8F19.4G8.23E16.4H12.4H2.8F2.4F12.4G9.31E8.4H10.24F10.4G8.32E8.4H2.1H6.26F6.1F2.4G8.32E8.8H4.12G4.12F4.8G8.32E8.8H4.13G3.12F4.8G8.29H6.14H2.14G3.13F2.10G6.30H6.10H6.14G3.9F6.10G6.30H6.10H6.14G3.9F6.10G6.30H6.10H2.18G3.9F2.14G6.29H4.4H4.4H5.2H5.8G4.8G2F1G13.4G4.28H12.4H12G3.5G4.8G24.28H12.4H12G3.4G6.7G24.28H4.4H4.4H12.1G2.3G8.6G8.4G4.4G4.29H2.6H2.5H12.1G2.1G12.4G8.5G2.6G2.30H2.6H2.2H15.1G18.2G6.6G2.6G2.30H2.6H2.2H15.1G18.2G6.6G2.6G2.30H2.6H2.2H2.1H5.2H5.4G12.1G2.1G8.5G2.6G2.29H4.4H4.1H2.10H2.7G8.3G2.1G8.4G12.28H15.10H2.8G6.4G11.4G12.28H15.10H2.7G8.3G11.4G12.28H15.10H2.7G8.6G8.4G4.4G4.44H4.4H4.9G2.14H6.10G2.45H12.25H6.10G2.45H12.25H6.10G2.45H4.4H4.25H6.10G2.33H8.5H2.6H2.5H5.2H5.4H4.4H4.4G8.32H8.5H2.6H2.2H15.4H12.4G8.32H8.5H2.6H2.2H15.4H12.4G8.32H8.5H2.6H2.2H15.4H4.4H4.4G8.32H8.4H4.4H4.1H18.1H4.4H4.4G8.32H43.1H4.4H4.4G8.32H43.1H4.4H4.4G8.32H8.4H4.4H4.4H5.2H5.1H2.1H4.4H4.4G8.73H2.1H4.4H4.85H15.85H15.88H4.4H4.1228'}}
function M.sector(x, y)
    if y < -560 then return nil end                -- (the boss rooms)
    local s = SECT[x < 100 and 1 or 2]
    if not s.at then s.at = s[3]:gsub('(%D)(%d+)', function(c, n) return c:rep(tonumber(n)) end) end
    local i, j = math.floor((x - s[1]) / 10), math.floor((s[2] - y) / 10)
    if i < 0 or i > 99 or j < 0 or j > 99 then return nil end
    local c = s.at:sub(j * 100 + i + 1, j * 100 + i + 1)
    return c ~= '.' and c or nil
end
local COLOURED = {}                                -- the same with every sector in its colour
for how, l in pairs(MAPS) do
    COLOURED[how] = {}
    for i, r in ipairs(l) do
        local c = {}
        for k, v in pairs(r) do c[k] = v end
        if not r[2]:find('boss') then c[2], c.key = r[2]:gsub('%.dat$', '_c.dat'), r.key .. 'C' end
        COLOURED[how][i] = c
    end
end
-- puts the chosen maps in the table of every zone's maps ('game': its own again)
function M.apply(TABLE, MARKS, how, plain)
    how = M.names[how] and how or 'both'
    for z in pairs(M.zones) do
        M.kept[z] = M.kept[z] or TABLE[z]
        TABLE[z] = (plain and MAPS or COLOURED)[how] or M.kept[z]
        MARKS[z] = MAPS[how] and M.marks or nil
    end
    M.now, M.plain = how, plain and true or false
end
return M

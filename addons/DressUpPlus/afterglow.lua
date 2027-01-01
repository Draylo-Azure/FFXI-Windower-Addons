-- afterglow.lua: other players' finished relic, mythic, empyrean and prime weapons without the glow (//dup glow off).
-- The game has two models of each of these, one that glows and one that doesn't; the second is shown instead. Only on your screen,
-- and never for you or your own characters. Aeonic weapons have no glow of their own.
-- Loaded by DressUpPlus.lua: afterglow(E, f), f = its functions
local HAND = {                                   -- main hand and off hand: the model that glows -> the same weapon without it
    [474] = 475, [494] = 500, [495] = 503, [496] = 502, [497] = 511, [544] = 334, [545] = 320, [546] = 319,
    [547] = 347, [548] = 339, [549] = 217, [550] = 338, [551] = 344, [552] = 340, [553] = 307, [554] = 342,
    [555] = 414, [556] = 415, [557] = 416, [558] = 420, [559] = 422, [560] = 426, [561] = 425, [562] = 413,
    [563] = 427, [564] = 424, [565] = 421, [566] = 423, [567] = 417, [568] = 419, [569] = 428, [570] = 429,
    [571] = 465, [572] = 466, [573] = 467, [574] = 468, [575] = 469, [576] = 470, [577] = 512, [578] = 513,
    [579] = 514, [580] = 515, [581] = 516, [833] = 706, [834] = 707, [918] = 907, [919] = 908, [920] = 909,
    [921] = 910, [922] = 911, [923] = 912, [924] = 913, [925] = 914, [926] = 915, [927] = 916, [928] = 917}
local SHIELD = {[59] = 51, [60] = 57, [676] = 675}      -- Aegis, Ochain, Duban
local RANGED = {
    [103] = 85, [104] = 86, [105] = 84, [106] = 96, [107] = 95, [108] = 98, [109] = 99, [110] = 100,
    [151] = 148, [152] = 149, [153] = 150}
local function back(t) local b = {}; for k, v in pairs(t) do b[v] = k end return b end
local HAND_B, SHIELD_B, RANGED_B = back(HAND), back(SHIELD), back(RANGED)

return function(E, f)
    local function num(w, i) local a, b = w:byte(i * 2 + 1, i * 2 + 2); return (a + b * 256) % 4096 end      -- i: 6 main, 7 sub, 8 ranged
    local function put(w, i, n) n = n + i * 4096; return w:sub(1, i * 2) .. string.char(n % 256, math.floor(n / 256)) .. w:sub(i * 2 + 3) end
    local function change(w, hand, shield, ranged)
        if #w ~= 18 or w:sub(17, 18) == '\255\255' then return w end      -- (a monster's body: no weapons in it)
        local a, b, c = num(w, 6), num(w, 7), num(w, 8)
        local x, y, z = hand[a], hand[b] or shield[b], ranged[c]
        if x then w = put(w, 6, x) end
        if y then w = put(w, 7, y) end
        if z then w = put(w, 8, z) end
        return w
    end
    function E.plain_arms(w) return change(w, HAND, SHIELD, RANGED) end
    -- you and your own characters: those heard from the other windows, and those that have used the addon on this PC
    function E.is_mine(name) return name == f.me() or E.mates[name] ~= nil or E.my_files()[name] == true end
    function E.dims(name) local st = f.st(); return st and st.on and E.opt('noglow') and not E.is_mine(name) or false end
    -- a look (18 bytes) as it should be drawn for that player
    function E.dim(name, w) if E.dims(name) then return E.plain_arms(w) end return w end
    -- those around you who look different now that the switch was turned. Only they are drawn again
    function E.glow_again()
        for i = 0x400, 0x6FF do
            local m = windower.ffxi.get_mob_by_index(i)
            local n = m and m.name
            if n and n ~= '' and n ~= f.me() then
                local seen, real = f.from_memory(m), E.worn[n]
                if seen then
                    if E.dims(n) then
                        if E.plain_arms(seen) ~= seen then E.again(n) end
                    elseif real then
                        if E.plain_arms(real) ~= real and E.plain_arms(seen) == seen then E.again(n) end
                    elseif change(seen, HAND_B, SHIELD_B, RANGED_B) ~= seen then E.again(n) end      -- (not heard of since the addon was loaded: may be one)
                end
            end
        end
    end
end

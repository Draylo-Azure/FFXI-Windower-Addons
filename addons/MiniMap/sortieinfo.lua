-- sortieinfo.lua - what's in Sortie's rooms, on MiniMap: a small picture of what lives there (point at it for how many), each sector's boss at
-- its Gadget, and where the ground floor's roaming NMs come to rest. From the players' maps on bg-wiki.com/ffxi/Category:Sortie. Part of MiniMap.
--   //mmp rooms    on or off (also in the right-click menu while in Sortie)
-- A room's picture steps aside while you're close enough to see what's really there.
return function(V, q)
local set = q.set
q.DEFAULT.rooms = true
if set.rooms == nil then set.rooms = true end
V.TOGGLE.rooms = "Sortie: what's in each room"
local PT1, PT2 = 'One Of Each: WAR MNK WHM BLM RDM THF', 'One Of Each: PLD DRK BST BRD RNG SAM NIN DRG'
-- {x, y, height, title, who to picture, lines}
local ROOMS = {
    {-820, 340, -190, 'Sector A', 'Abject Leech', '21 Leeches'},
    {-620, 300, -170, 'Sector A', 'Abject Acuex', '12 Acuex'},
    {-740, 140, -170, 'Sector A', 'Abject Acuex', '12 Acuex\nAbject Obdella Settles Here (South-West Corner)'},
    {-780, -180, -170, 'Sector A', 'Abject Acuex', '12 Acuex'},
    {-300, 260, -160, 'Sector A', 'Abject Acuex', '12 Acuex'},
    {-460, 320, -180, 'Sector A', 'Abject Hecteyes', '15 Hecteyes'},
    {-400, 160, -160, 'Sector A', 'Abject Hecteyes', '8 Hecteyes'},
    {-90, -20, -190, 'Sector B', 'el_dark', '8 Dark Elementals\n8 Earth Elementals'},
    {-254, 40, -170, 'Sector B', 'el_fire', '8 Fire Elementals\nBiune Porxie Settles Here'},
    {-280, -80, -170, 'Sector B', 'el_thunder', '6 Thunder Elementals\n5 Air Elementals'},
    {-140, 140, -170, 'Sector B', 'Biune Umbril', '12 Umbrils'},
    {-95, 340, -190, 'Sector B', 'el_light', '8 Light Elementals\n11 Water And 11 Ice Elementals'},
    {-180, -180, -190, 'Sector C', 'Cachaemic Ghost', '12 Ghosts'},
    {-300, -340, -180, 'Sector C', 'Cachaemic Ghost', '12 Ghosts'},
    {-400, -220, -170, 'Sector C', 'Cachaemic Corse', '15 Corses\nCachaemic Bhoot Settles Here'},
    {-100, -380, -200, 'Sector C', 'Cachaemic Skeleton', '20 Skeletons'},
    {-520, 200, -170, 'Sector D', 'Fomor', '2 Fomor Parties\n' .. PT1},
    {-640, 40, -170, 'Sector D', 'Fomor', '1 Fomor Party\n' .. PT1},
    {-670, -80, -170, 'Sector D', 'Fomor', '15 Fomors\nDemisang Deleterious Settles Here'},
    {-520, -200, -170, 'Sector D', 'Fomor', '1 Fomor Party\n' .. PT1},
    {-620, -300, -180, 'Sector D', 'Fomor', '12 Fomors: WAR, MNK, THF'},
    {-460, -380, -190, 'Sector D', 'Fomor', '15 Fomors: MNK, BLM, RDM'},
    {-820, -380, -190, 'Sector D', 'Fomor', '15 Fomors: WHM, BLM, RDM\nAnd 1 Party In The Side Passage'},
    {300, 140, 80, 'Sector E', 'Esurient Slime', '12 Foes: Slimes, With Slugs Or Flans'},
    {440, 150, 100, 'Sector E  (Naakual Room)', 'Esurient Slug', '8 Slimes, 8 Slugs\nNaakuals: 5 Minutes After You Enter The Sector'},
    {580, 140, 110, 'Sector E', 'Esurient Slug', '3 Slugs, 3 Slimes, 3 Flans'},
    {280, -20, 70, 'Sector E', 'Esurient Flan', '12 Flans\nThe Way West Leads To Gadget #? (Aminon)'},
    {420, 300, 80, 'Sector F', 'el_fire', '12 Elementals: Baelfyr, Byrgen, Gefyrst, Ungeweder'},
    {580, 280, 80, 'Sector F', 'Fetid Veela', '8 Veelas'},
    {740, 260, 80, 'Sector F', 'el_fire', '12 Elementals: Baelfyr, Byrgen, Gefyrst, Ungeweder'},
    {740, 120, 100, 'Sector F  (Naakual Room)', 'el_ice', '8 Baelfyrs, 8 Gefyrsts\nNaakuals: When Someone Leaves The Sector And Comes Back'},
    {900, 140, 80, 'Sector F', 'el_earth', '6 Byrgens, 6 Ungeweders'},
    {740, -20, 110, 'Sector F', 'Fetid Veela', '2 Veelas And About 8 Elementals'},
    {880, -20, 70, 'Sector G', 'Gyvewrapped Vampyr', '12 Vampyrs'},
    {580, -180, 110, 'Sector G', 'Gyvewrapped Vampyr', '3 Vampyrs, 3 Hounds, 3 Dullahans'},
    {720, -180, 100, 'Sector G  (Naakual Room)', 'Gyvewrapped Dullahan', '8 Dullahans, 8 Hounds\nNaakuals: When Both Halves Are Cleared'},
    {860, -180, 80, 'Sector G', 'Gyvewrapped Hound', '6 Hounds, 6 Dullahans'},
    {420, -20, 110, 'Sector H', 'Fomor', '1 Fomor Party\n' .. PT2},
    {260, -180, 80, 'Sector H', 'Fomor', '12 Fomors: PLD, DRK, BST'},
    {420, -160, 100, 'Sector H  (Naakual Room)', 'Fomor', '2 Fomor Parties\nNaakuals: Beat One Party In Order\nPLD DRK BST BRD RNG SAM NIN DRG'},
    {420, -300, 80, 'Sector H', 'Fomor', '12 Fomors: BRD, SAM, RNG'},
    {580, -320, 80, 'Sector H', 'Fomor', '10 Fomors: NIN, DRG'},
    {740, -340, 80, 'Sector H', 'Fomor', '1 Fomor Party, And DRK, RNG, DRG'},
    {-900, 416, -200, 'Gadget #A', false, 'Boss: Ghatjot', true}, {-24, 420, -200, 'Gadget #B', false, 'Boss: Leshonn', true},
    {-20, -456, -200, 'Gadget #C', false, 'Boss: Skomora', true}, {-896, -460, -200, 'Gadget #D', false, 'Boss: Degei', true},
    {280, 276, 70, 'Gadget #E', false, 'Boss: Dhartok', true}, {876, 280, 70, 'Gadget #F', false, 'Boss: Gartell', true},
    {880, -316, 70, 'Gadget #G', false, 'Boss: Triboulex', true}, {284, -320, 70, 'Gadget #H', false, 'Boss: Aita', true},
    {186.5, -20, 60, 'Gadget #?', false, 'Boss: Aminon\nNeeds All Four Ra\'Kaznar Fragments', true},
}
local looks = {}
local function look_of(n) if looks[n] == nil then looks[n] = n:find('^el_') and n or q.PICS.look(n) or false end return looks[n] or nil end
local places = {}
for i, r in ipairs(ROOMS) do places[i] = {x = r[1], y = r[2], z = r[3]} end
V.drawers[#V.drawers + 1] = function(now, k, pic, hit, drawn, on_map)
    if not set.rooms or not V.SORTIE.zones[V.zone or 0] or q.demo() then return end
    local me = V.zone == q.zone_id() and q.me() or nil
    local size = math.floor(20 * k + 0.5)
    for i, r in ipairs(ROOMS) do
        local p = places[i]
        local near = me and me.x and (me.x - p.x) ^ 2 + (me.y - p.y) ^ 2 < 3600
        if not near and on_map(p) then
            local x, y, on = q.screen(q.to_px(V.rec, p.x, p.y))
            if on then
                local look = r[5] and look_of(r[5])
                local s = look and q.PICS.still(look, size)
                V.who = 'room' .. i
                if s then pic('poi', s, x, y, size, nil, 205) elseif not r[7] then pic('poi', windower.addon_path .. 'img/dot.png', x, y, size * 0.4, {90, 60, 40}, 200) end
                hit(x, y, r[4] .. '\n' .. r[6])
            end
        end
    end
    V.who = nil
end
table.insert(V.menu_more, function(items)
    if set.shortmenu then return end               -- (in the settings window)
    if not V.SORTIE.zones[V.zone or 0] then return end
    items[#items + 1] = {set.rooms and 'Hide What\'s In Each Room' or 'Show What\'s In Each Room', function()
        set.rooms = not set.rooms; q.save()
        pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. (set.rooms and 'click.wav' or 'remove.wav'))
        q.chat(V.TOGGLE.rooms .. (set.rooms and ': shown.' or ': hidden.'))
    end}
end)
end

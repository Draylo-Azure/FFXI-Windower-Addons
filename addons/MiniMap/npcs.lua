--[[ npcs.lua - MiniMap: NPCs worth finding. They show as themselves on the map instead of a green square, facing you.
     name = {its picture (see mobpics.lua), what it's for}. To leave one out, put -- in front of its line. Where they stand is in npcspots.lua. ]]
local GOB, MOG, NOMAD, MAGIAN = 'n_goblin', 'n_moogle', '1_142_102', '1_239_65'
local N = {
    -- upgrades
    ['Oboro'] = {'n_oboro', 'weapon upgrades'},
    ['Monisette'] = {'n_monisette', 'armor reforging'},
    ['Nolan'] = {'n_nolan', 'gear augments'},
    ['Oseem'] = {'n_oseem', 'gear augments'},
    ['Magian Moogle'] = {MAGIAN, 'Trials of the Magians'},
    ['Runje Desaali'] = {'n_runjedesaali', 'bayld gear'},
    -- content
    ['Gorpa-Masorpa'] = {'n_gorpamasorpa', 'Ambuscade'},
    ['Sagheera'] = {'n_sagheera', 'Limbus'},
    ['Shami'] = {'n_shami', 'orbs'},
    ['Zurim'] = {'n_zurim'},
    ['Affi'] = {'n_affi', 'Escha'},
    ['Joachim'] = {'n_joachim', 'Abyssea'},
    ['Horst'] = {'n_horst', 'Abyssea'},
    ['Rytaal'] = {'n_rytaal', 'Assault'},
    ['Atmacite Refiner'] = {'n_atmaciterefiner', 'Voidwatch'},
    ['A.M.A.N. Reclaimer'] = {'n_amanreclaimer'},
    -- Unity Concord
    ['Urbiolaine'] = {'n_urbiolaine', 'Unity Concord'}, ['Igsli'] = {'n_igsli', 'Unity Concord'}, ['Yonolala'] = {'n_yonolala', 'Unity Concord'}, ['Teldro-Kesdrodo'] = {'n_teldrokesdrodo', 'Unity Concord'}, ['Nunaarl Bthtrogg'] = {'n_nunaarlbthtrogg', 'Unity Concord'},
    -- Records of Eminence
    ['Isakoth'] = {'n_isakoth', 'Records of Eminence'}, ['Rolandienne'] = {'n_rolandienne', 'Records of Eminence'}, ['Fhelm Jobeizat'] = {'n_fhelmjobeizat', 'Records of Eminence'},
    -- moogles
    ['Moogle'] = {MOG}, ['Green Thumb Moogle'] = {MOG, 'Mog Garden'}, ['Porter Moogle'] = {MOG, 'storage slips'}, ['Nomad Moogle'] = {NOMAD, 'job change'}, ['Dealer Moogle'] = {NOMAD},
}
for n in ('Mystrix Bountibox Specilox Arbitrix Funtrox Priztrix Sweepstox Wondrix Rewardox Winrix Habitox'):gmatch('%S+') do N[n] = {GOB, 'Gobbie Mystery Box'} end
for n in ('Emporox Shiftrix Temprix Coelestrox'):gmatch('%S+') do N[n] = {GOB, 'Reisenjima'} end
for n in ('Haggleblix Antiqix Lootblox'):gmatch('%S+') do N[n] = {GOB, 'Dynamis currency'} end
return function(name) return N[name] end

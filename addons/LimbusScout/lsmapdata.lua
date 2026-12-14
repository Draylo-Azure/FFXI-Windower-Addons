-- lsmapdata.lua - generated. Per floor: the picture it uses (images/maps/<img>/), the part of the
-- 512x512 BG Wiki map that is shown (x, y, size), and its teleports (teal pads) and arrival
-- markers, in map pixels. Tower floors: the teal pad on the map is where you arrive, the
-- grey one is the teleport you leave from (checked in game). Maps: Remapster, BG Wiki (bg-wiki.com), used with credit.
return {
    TN1 = {img = 'T1', zone = 'Temenos', name = 'North Tower F1', crop = {144, 152, 228}, tp = {{285, 347}}, arr = {{228, 344}}},
    TN2 = {img = 'T2', zone = 'Temenos', name = 'North Tower F2', crop = {144, 152, 228}, tp = {{229, 358}}, arr = {{285, 357}}},
    TN3 = {img = 'T3', zone = 'Temenos', name = 'North Tower F3', crop = {144, 152, 228}, tp = {{284, 309}}, arr = {{227, 307}}},
    TN4 = {img = 'T4', zone = 'Temenos', name = 'North Tower F4', crop = {144, 152, 228}, tp = {{228, 317}}, arr = {{284, 315}}},
    TW1 = {img = 'T1', zone = 'Temenos', name = 'West Tower F1', crop = {144, 152, 228}, tp = {{285, 347}}, arr = {{228, 344}}},
    TW2 = {img = 'T2', zone = 'Temenos', name = 'West Tower F2', crop = {144, 152, 228}, tp = {{229, 358}}, arr = {{285, 357}}},
    TW3 = {img = 'T3', zone = 'Temenos', name = 'West Tower F3', crop = {144, 152, 228}, tp = {{284, 309}}, arr = {{227, 307}}},
    TW4 = {img = 'T4', zone = 'Temenos', name = 'West Tower F4', crop = {144, 152, 228}, tp = {{228, 317}}, arr = {{284, 315}}},
    TE1 = {img = 'T1', zone = 'Temenos', name = 'East Tower F1', crop = {144, 152, 228}, tp = {{285, 347}}, arr = {{228, 344}}},
    TE2 = {img = 'T2', zone = 'Temenos', name = 'East Tower F2', crop = {144, 152, 228}, tp = {{229, 358}}, arr = {{285, 357}}},
    TE3 = {img = 'T3', zone = 'Temenos', name = 'East Tower F3', crop = {144, 152, 228}, tp = {{284, 309}}, arr = {{227, 307}}},
    TE4 = {img = 'T4', zone = 'Temenos', name = 'East Tower F4', crop = {144, 152, 228}, tp = {{228, 317}}, arr = {{284, 315}}},
    TC1 = {img = 'TC1', zone = 'Temenos', name = 'Central Tower F1', crop = {124, 136, 264}, tp = {}, arr = {{284, 345}}},
    TC2 = {img = 'TC2', zone = 'Temenos', name = 'Central Tower F2', crop = {124, 136, 264}, tp = {}, arr = {{284, 374}}},
    TC3 = {img = 'TC3', zone = 'Temenos', name = 'Central Tower F3', crop = {124, 136, 264}, tp = {}, arr = {{234, 340}}},
    TCB1 = {img = 'TCB1', zone = 'Temenos', name = 'Central Tower B1', crop = {124, 136, 264}, tp = {}, arr = {{285, 373}}},
    TENT = {img = 'TENT', zone = 'Temenos', name = 'Entrance', crop = {150, 104, 260}, tp = {}, arr = {}},
    ANW = {img = 'ANW', zone = 'Apollyon', name = 'North-west', crop = {44, 78, 424}, tp = {{364, 135}, {343, 215}, {284, 356}}, arr = {}},
    ASW = {img = 'ASW', zone = 'Apollyon', name = 'South-west', crop = {44, 78, 424}, tp = {{300, 183}, {380, 263}, {240, 302}}, arr = {}},
    ANE = {img = 'ANE', zone = 'Apollyon', name = 'North-east', crop = {44, 78, 424}, tp = {{162, 152}, {183, 231}, {243, 372}}, arr = {}},
    ASE = {img = 'ASE', zone = 'Apollyon', name = 'South-east', crop = {44, 78, 424}, tp = {{210, 182}, {129, 262}, {272, 304}}, arr = {}},
    AENT1 = {img = 'AENT1', zone = 'Apollyon', name = 'Entrance 1', crop = {176, 176, 240}, tp = {{304, 303}, {326, 325}}, arr = {}},
    AENT2 = {img = 'AENT2', zone = 'Apollyon', name = 'Entrance 2', crop = {176, 176, 240}, tp = {{206, 294}, {188, 321}}, arr = {}},
    order = {Temenos = {'TENT', 'TN1', 'TN2', 'TN3', 'TN4', 'TW1', 'TW2', 'TW3', 'TW4', 'TE1', 'TE2', 'TE3', 'TE4', 'TC1', 'TC2', 'TC3', 'TCB1'}, Apollyon = {'AENT1', 'AENT2', 'ANW', 'ASW', 'ANE', 'ASE'}},
}

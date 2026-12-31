--[[ ground.lua - Libra's rings and shadows on the ground: a ring under your target (or everything you fight), as wide as the monster is, and a soft
     shadow under what waits out of sight: up in the air, under the water or in the sand. libs/_LibraShade56b.dll draws them (source: src/LibraShade.cpp,
     built from TargetRing and its SceneHook by Broguypal, BSD 3-Clause). The moving pictures are the ones the backgrounds use. ]]
local I, msg = ...
local O, U, D, SND = I.O, I.U, I.D, I.snd
local X = {on = false, kinds = {}, sub = {}, list = {}, shades = {}, look_t = -1}
local HERE = windower.addon_path:gsub('\\', '/')
local CARDS = HERE .. 'rings/'
-- {key, words, page, how: 1 flat 2 standing, turning, strength, how high (of its width), the part of the picture: left, top, right, bottom}
local THEMES = {
    {'sp:Skillchain_Light', 'Light', 'skill', 2, 0.25, 1.1, 0.5, {0.301, 0.58, 0.773, 0}},
    {'sp:Skillchain_Darkness', 'Darkness', 'skill', 1, 0.5, 2.2, 0, {0.365, 0.114, 0.652, 0.564}},
    {'sp:Skillchain_Fusion', 'Fusion', 'skill', 1, 0.35, 1.1, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Fragmentation', 'Fragmentation', 'skill', 1, 0.5, 1.35, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Distortion', 'Distortion', 'skill', 1, 0.6, 1.5, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Gravitation', 'Gravitation', 'skill', 1, 0.3, 1.1, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Liquefaction', 'Liquefaction', 'skill', 1, 0.4, 1.1, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Impaction', 'Impaction', 'skill', 1, 0.5, 1.0, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Detonation', 'Detonation', 'skill', 1, 0.4, 1.3, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Scission', 'Scission', 'skill', 1, 0.8, 1.6, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Reverberation', 'Reverberation', 'skill', 1, 0.4, 1.4, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Induration', 'Induration', 'skill', 1, 0.5, 1.3, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Compression', 'Compression', 'skill', 1, 0.5, 1.8, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Skillchain_Transfixion', 'Transfixion', 'skill', 1, 0.6, 1.3, 0, {0.216, 0.027, 0.784, 0.92}},
    {'sp:Firaja', 'Firaja', 'spells', 2, 0.2, 0.9, 0.45, {0.295, 0.759, 0.909, 0}},
    {'sp:Impact', 'Impact', 'spells', 1, 0.5, 1.2, 0, {0.228, 0.014, 0.75, 0.834}},
    {'sp:Thundaja', 'Thundaja', 'spells', 2, 0.3, 1, 0.55, {0.301, 0.821, 0.886, 0}},
    {'sp:Waterja', 'Waterja', 'spells', 2, 0.2, 1, 0.45, {0.307, 0.643, 0.778, 0}},
    {'sp:Flood_II', 'Flood II', 'spells', 2, 0.2, 0.8, 0.4, {0.295, 0.027, 0.858, 0.812}},
    {'sp:Tornado_II', 'Tornado II', 'spells', 2, 0.6, 0.9, 0.55, {0.295, 0.045, 0.847, 0.902}},
    {'sp:Aeroja', 'Aeroja', 'spells', 2, 0.5, 1.3, 0.4, {0.295, 0.116, 0.943, 0.634}},
    {'sp:Hastega', 'Hastega', 'spells', 1, 0.6, 1.3, 0, {0.266, 0.167, 0.717, 0.877}},
    {'sp:Graviga', 'Graviga', 'spells', 1, 0.7, 1.8, 0, {0.285, 0.108, 0.698, 0.758}},
    {'sp:Protect_V', 'Protect V', 'spells', 1, 0.35, 0.9, 0, {0.179, 0, 0.815, 1}},
    {'sp:Shell_V', 'Shell V', 'spells', 1, 0.35, 1, 0, {0.173, 0, 0.81, 1}},
    {'sp:Curaga_V', 'Curaga V', 'spells', 1, 0.4, 1.1, 0, {0.119, 0, 0.756, 1}},
    {'mv:searingtempest', 'Searing Tempest', 'moves', 2, 0.15, 1.1, 0.45, {0.231, 0.167, 0.769, 0.823}},
    {'mv:maelstrom', 'Maelstrom', 'moves', 2, 0.2, 1.2, 0.45, {0.284, 0.177, 0.707, 0.885}},
    {'mv:silentstorm', 'Silent Storm', 'moves', 2, 0.4, 1, 0.5, {0.26, 0.146, 0.731, 0.844}},
    {'mv:thunderbolt', 'Thunderbolt', 'moves', 2, 0.2, 1.3, 0.4, {0.332, 0.198, 0.663, 0.844}},
    {'mv:spectralfloe', 'Spectral Floe', 'moves', 2, 0.2, 1.3, 0.4, {0.168, 0.167, 0.784, 0.771}},
    {'mv:leafstorm', 'Leafstorm', 'moves', 2, 0.5, 1.5, 0.4, {0.226, 0.167, 0.784, 0.792}},
    {'mv:whitewind', 'White Wind', 'moves', 2, 0.5, 1.1, 0.45, {0.202, 0.115, 0.822, 0.812}},
    {'mv:uproot', 'Uproot', 'moves', 2, 0.15, 1.3, 0.5, {0.284, 0.198, 0.712, 0.833}},
    {'mv:thermalpulse', 'Thermal Pulse', 'moves', 2, 0.4, 1.4, 0.4, {0.231, 0.125, 0.76, 0.812}},
    {'mv:rendingdeluge', 'Rending Deluge', 'moves', 2, 0.2, 1.2, 0.45, {0.293, 0.156, 0.707, 0.854}},
    {'mv:evryonegrudge', 'Evryone. Grudge', 'moves', 2, 0.15, 1.6, 0.5, {0.298, 0.177, 0.692, 0.844}},
    {'mv:gatesofhades', 'Gates Of Hades', 'moves', 2, 0.2, 1.3, 0.45, {0.255, 0.125, 0.745, 0.854}},
    {'mv:dreamflower', 'Dream Flower', 'moves', 2, 0.3, 1.7, 0.5, {0.096, 0.083, 0.913, 0.812}},
    {'mv:blastbomb', 'Blastbomb', 'moves', 1, 0.4, 1.1, 0, {0.217, 0.088, 0.783, 0.902}},
    {'mv:mysteriouslight', 'Mysterious Light', 'moves', 1, 0.6, 1.3, 0, {0.296, 0.057, 0.7, 0.932}},
    {'mv:eyesonme', 'Eyes On Me', 'moves', 1, 0.8, 1, 0, {0.376, 0.139, 0.619, 0.664}},
}
-- (Blue Magic rings are made of the pictures of another addon, AzureBook. Without it they aren't offered at all)
local AZURE = windower.file_exists(HERE .. '../AzureBook/ui/teach/fx/whitewind/00.png')
if not AZURE then for i = #THEMES, 1, -1 do if THEMES[i][1]:sub(1, 3) == 'mv:' then table.remove(THEMES, i) end end end
local KEY = {}
for _, q in ipairs(THEMES) do KEY[q[1]] = q end
local FIRST_N = #THEMES                                  -- (One Each goes by these: a monster keeps the ring it's always had)
for k, l in pairs({elem = 'Firaja Thundaja Waterja Flood_II Tornado_II Aeroja', dark = 'Impact Graviga', enh = 'Hastega Protect_V Shell_V', light = 'Curaga_V'}) do for n in l:gmatch('%S+') do if KEY['sp:' .. n] then KEY['sp:' .. n][3] = k end end end
for _, q in ipairs(THEMES) do if q[1]:sub(1, 3) == 'mv:' then q[3] = 'blue' end end
-- (Dec 28) every other spell and Blue Magic move: ringlib.txt, read as words and numbers only
X.CATS = {{'fav', 'Favorites', 'Right-click a ring to keep it here'}, {'skill', 'Skillchains'}, {'elem', 'Elemental', 'Black magic and the elements'}, {'light', 'Healing', 'Cures, Banish, Holy and other white magic'}, {'enh', 'Enhancing', 'Protect, Haste, Bar-spells, spikes, storms ...'}, {'dark', 'Dark', 'Dark and enfeebling magic'},
    {'song', 'Songs'}, {'nin', 'Ninjutsu'}, {'blue', 'Blue Magic'}, {'jobs', 'Jobs', 'One for each job, with its icon'}}
if not AZURE then for i = #X.CATS, 1, -1 do if X.CATS[i][1] == 'blue' then table.remove(X.CATS, i) end end end
do
    local CAT, f = {}, io.open(HERE .. 'ringlib.txt', 'r')
    for _, q in ipairs(X.CATS) do CAT[q[1]] = true end
    if f then
        for l in f:lines() do
            local k, words, page, how, turn, power, tall, a, b, c, d = l:match('^([sm][pv]:[%w_%-]+)|([^|]+)|(%l+)|([12])|([%d.]+)|([%d.]+)|([%d.]+)|(%-?[%d.]+),(%-?[%d.]+),(%-?[%d.]+),(%-?[%d.]+)%s*$')
            local q = k and {k, words, page, tonumber(how), tonumber(turn), tonumber(power), tonumber(tall), {tonumber(a), tonumber(b), tonumber(c), tonumber(d)}}
            if q and CAT[page] and not KEY[k] and q[5] and q[6] and q[7] and q[8][1] and q[8][2] and q[8][3] and q[8][4] then THEMES[#THEMES + 1] = q; KEY[k] = q end
        end
        f:close()
    end
end
-- (Dec 27) one for each job: one of the above that suits it, with the job's icon in it (rings/jobs)
local JOBS = {'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG', 'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN'}
local JOB_BASE = {WAR = 'sp:Skillchain_Fusion', MNK = 'sp:Skillchain_Impaction', WHM = 'mv:whitewind', BLM = 'sp:Impact', RDM = 'sp:Skillchain_Liquefaction', THF = 'sp:Aeroja', PLD = 'sp:Protect_V',
    DRK = 'sp:Skillchain_Darkness', BST = 'mv:uproot', BRD = 'mv:dreamflower', RNG = 'sp:Tornado_II', SAM = 'sp:Skillchain_Transfixion', NIN = 'sp:Skillchain_Compression', DRG = 'sp:Skillchain_Detonation',
    SMN = 'sp:Skillchain_Gravitation', BLU = 'mv:maelstrom', COR = 'sp:Skillchain_Fragmentation', PUP = 'mv:mysteriouslight', DNC = 'mv:silentstorm', SCH = 'sp:Curaga_V', GEO = 'sp:Skillchain_Scission', RUN = 'sp:Shell_V'}
if not AZURE then for j, k in pairs({WHM = 'sp:Skillchain_Light', BST = 'sp:Firaja', BRD = 'sp:Hastega', BLU = 'sp:Waterja', PUP = 'sp:Skillchain_Reverberation', DNC = 'sp:Skillchain_Induration'}) do JOB_BASE[j] = k end end
for _, j in ipairs(JOBS) do
    local b = KEY[JOB_BASE[j]]
    if b then
        local q = {'job:' .. j, j, 'jobs', b[4], b[5], b[6], b[7], b[8], base = b[1], job = j}
        THEMES[#THEMES + 1] = q; KEY[q[1]] = q
    end
end
local LINES = {{'name', 'As The Name', 'The color of the name over it: yours, claimed, free ...'}, {'hp', 'As Its HP', 'Green to red as it goes down'}, {'range', 'By Distance', 'Green: melee range. White: casting range. Red: farther'}, {'job', 'By Its Job', 'Purple for mages, orange for fighters, pink for NMs'}, {'white', 'White'}, {'gold', 'Gold'}, {'red', 'Red'}, {'green', 'Green'}, {'blue', 'Blue'}, {'purple', 'Purple'}, {'none', 'None', 'Only the theme. A plain ring keeps its line'}}
local LINE = {white = {255, 255, 255}, gold = {255, 210, 85}, red = {255, 75, 65}, green = {110, 240, 110}, blue = {95, 160, 255}, purple = {185, 110, 255}}

-- your choices, kept with the rest of Libra's
X.POOL = {all = true, fav = true, skill = true, elem = true, light = true, enh = true, dark = true, song = true, nin = true, blue = AZURE or nil, jobs = true}
local function set()
    local o = I.st().over
    if o.rings ~= 'ours' and o.rings ~= 'all' and o.rings ~= 'off' then o.rings = 'target' end
    if o.ring_theme ~= 'plain' and o.ring_theme ~= 'each' and o.ring_theme ~= 'random' and o.ring_theme ~= 'none' and not KEY[o.ring_theme] then o.ring_theme = 'sp:Firaja' end
    if not LINE[o.ring_line] and o.ring_line ~= 'none' and o.ring_line ~= 'hp' and o.ring_line ~= 'range' and o.ring_line ~= 'job' then o.ring_line = 'name' end
    o.ring_size = U.clamp(tonumber(o.ring_size) or 100, 50, 250)
    o.ring_power = U.clamp(tonumber(o.ring_power) or 100, 20, 200)
    o.ring_speed = U.clamp(tonumber(o.ring_speed) or 100, 0, 400)
    o.ring_tall = U.clamp(tonumber(o.ring_tall) or 100, 25, 300)
    if o.ring_door ~= 'on' and o.ring_door ~= 'floor' then o.ring_door = 'both' end
    if o.ring_dline == nil then o.ring_dline = false end
    if o.ring_up ~= 'up' and o.ring_up ~= 'flat' then o.ring_up = 'made' end
    for _, k in ipairs({'ring_cast', 'ring_hit', 'ring_aoe', 'ring_act', 'ring_sc', 'ring_low'}) do if o[k] == nil then o[k] = true end end
    for _, k in ipairs({'ring_by', 'ring_area', 'ring_mob'}) do if type(o[k]) ~= 'table' then o[k] = {} end end       -- kind, zone, name -> theme; not there: as normal
    if o.ring_others ~= 'me' and o.ring_others ~= 'party' and o.ring_others ~= 'players' and o.ring_others ~= 'every' then o.ring_others = 'target' end
    if not o.ring_v2 then                                -- (once: people and things start with one of their own)
        o.ring_v2 = true
        local by = o.ring_by
        by.me, by.party, by.pc = by.me or 'sp:Protect_V', by.party or 'sp:Protect_V', by.pc or 'sp:Shell_V'
        by.npc, by.door, by.thing = by.npc or 'sp:Curaga_V', by.door or 'sp:Skillchain_Distortion', by.thing or 'sp:Hastega'
        if o.ring_people == false then for _, k in ipairs({'me', 'party', 'pc', 'npc', 'door', 'thing'}) do by[k] = 'none' end end
        o.ring_people = nil
    end
    -- (Dec 27) your own ring: what's in it, for every job (ring_info) or kept for one (ring_jobs: job -> the same, and its ring)
    if type(o.ring_info) ~= 'table' then o.ring_info = {} end
    if type(o.ring_jobs) ~= 'table' then o.ring_jobs = {} end
    for _, c in pairs({o.ring_info, o.ring_jobs[X.job or '']}) do
        if c.icon ~= 'mid' and c.icon ~= 'off' then c.icon = 'edge' end
        c.isize = U.clamp(tonumber(c.isize) or 100, 50, 250)
        if c.orph ~= 'off' and c.orph ~= 'always' and c.orph ~= 'target' and c.orph ~= 'pick' then c.orph = 'worn' end
        if not c.olook_v2 or c.olook ~= 'round' and c.olook ~= 'both' and c.olook ~= 'in' then c.olook, c.olook_v2 = 'field', true end
        if c.chant ~= 'off' and c.chant ~= 'cast' then c.chant = 'on' end
        if c.elem == nil then c.elem = true end
        if c.reach == nil then c.reach = false end
        if c.ogear == nil then c.ogear = true end
    end
    if not o.ring_v4 then                                -- (once: yours is your job's, unless you had picked another)
        o.ring_v3, o.ring_v4 = true, true
        if not o.ring_by.me or o.ring_by.me == 'sp:Protect_V' then o.ring_by.me = 'job:auto' end
    end
    -- (Dec 27) one ring's own: ring_one[ring] = {up = 'made' | 'up' | 'flat', size, power, speed, tall}: percent, on top of those for all of them
    if not o.ring_thru_v2 then o.ring_thru_v2 = true; if o.ring_thru == 'faint' then o.ring_thru = 'hide' end end      -- (2.0.7, once: faint was how it started, and it showed over the body in the middle too)
    if o.ring_thru ~= 'faint' and o.ring_thru ~= 'full' then o.ring_thru = 'hide' end      -- (what a body, a wall or a hill in front hides of one)
    if type(o.ring_one) ~= 'table' then o.ring_one = {} end
    if type(o.ring_char) ~= 'table' then o.ring_char = {} end                               -- (Dec 28) name -> that character's ring
    if type(o.ring_fav) ~= 'table' then o.ring_fav = {} end
    if not X.POOL[o.ring_pool or ''] then o.ring_pool = 'all' end                           -- Random: which ones, and when it's another
    if o.ring_every ~= 10 and o.ring_every ~= 30 and o.ring_every ~= 60 then o.ring_every = 0 end
    for k, u in pairs(o.ring_one) do
        if type(u) ~= 'table' then o.ring_one[k] = nil
        else
            if u.up ~= 'made' and u.up ~= 'up' and u.up ~= 'flat' then u.up = nil end
            u.size, u.power, u.speed, u.tall = U.clamp(tonumber(u.size) or 100, 50, 250), U.clamp(tonumber(u.power) or 100, 20, 200), U.clamp(tonumber(u.speed) or 100, 0, 400), U.clamp(tonumber(u.tall) or 100, 25, 300)
        end
    end
    if X.shields then X.shields.set(o) end
    if X.holo then X.holo.set(o) end
    -- with several games open, which windows show them. focus: only the one you're in, last: also while you're in another program, holo: the holograms
    -- only where you are, all: every one
    if not o.ring_where_v2 then o.ring_where_v2 = true; if o.ring_where ~= 'holo' then o.ring_where = 'focus' end end
    if o.ring_where ~= 'holo' and o.ring_where ~= 'last' and o.ring_where ~= 'all' then o.ring_where = 'focus' end
    if o.shade == nil then o.shade = true end
    if o.shade_line == nil then o.shade_line = true end
    o.shade_dark = U.clamp(tonumber(o.shade_dark) or 100, 10, 100)
    o.shade_range = U.clamp(tonumber(o.shade_range) or 50, 10, 50)
    if type(o.shade_kind) ~= 'table' then o.shade_kind = {} end
    return o
end

---- how wide a monster is, and whether it hides: its model file keeps a box for waiting and one for fighting (read once each, as numbers only)
local function u16(s, o) local a, b = s:byte(o + 1, o + 2) return (a or 0) + (b or 0) * 256 end
local function u32(s, o) return u16(s, o) + u16(s, o + 2) * 65536 end
local function float(s, o)
    local a, b, c, e = s:byte(o + 1, o + 4)
    if not e then return 0 / 0 end
    local x, m = e % 128 * 2 + math.floor(c / 128), (c % 128 * 65536 + b * 256 + a) / 8388608
    local v = x == 0 and 0 or (1 + m) * 2 ^ (x - 127)
    return e >= 128 and -v or v
end
local SAND = {[1347] = true, [1348] = true, [2214] = true}      -- antlions: only their pose is under the sand, not their box
local FILES = {}                                         -- model -> its file
local function numbered(i)                               -- a file of the game's by its number: where it is
    local root = (windower.ffxi_path or ''):gsub('[/\\]+$', '') .. '/'
    for k = 1, 9 do
        local dir, no = k == 1 and '' or 'ROM' .. k .. '/', k == 1 and '' or k
        local v = io.open(root .. dir .. 'VTABLE' .. no .. '.DAT', 'rb')
        local is = v and v:seek('set', i) and v:read(1)
        if v then v:close() end
        if is and is:byte() == k then
            local f = io.open(root .. dir .. 'FTABLE' .. no .. '.DAT', 'rb')
            local q = f and f:seek('set', i * 2) and f:read(2)
            if f then f:close() end
            if q and #q == 2 then q = u16(q, 0); return ('%sROM%s/%d/%d.DAT'):format(root, no, math.floor(q / 128), q % 128) end
            return nil
        end
    end
end
-- the zone's own floor and walls, for what stands beside somebody (shadows, avatars): the helper reads them out of the game's file, once for a zone.
-- In your Mog House you're somewhere else than the zone says, so none there
local floor_of, floor_path
function X.floor()
    if not X.dll or not X.dll.floor then return end
    local w = windower.ffxi.get_info()
    local z = not w.mog_house and w.zone or 0
    if z ~= floor_of then floor_of = z; floor_path = z > 0 and numbered(z < 256 and 100 + z or 83635 + z) or '' end
    return X.dll.floor(floor_path)
end
local function read_kind(model)
    local root = (windower.ffxi_path or ''):gsub('[/\\]+$', '') .. '/'
    local i = model < 1500 and 1300 + model or model < 3000 and 50295 + model or model < 3500 and 96907 + model or 98239 + model
    local path
    for k = 1, 9 do
        local dir, no = k == 1 and '' or 'ROM' .. k .. '/', k == 1 and '' or k
        local v = io.open(root .. dir .. 'VTABLE' .. no .. '.DAT', 'rb')
        local is = v and v:seek('set', i) and v:read(1)
        if v then v:close() end
        if is and is:byte() == k then
            local f = io.open(root .. dir .. 'FTABLE' .. no .. '.DAT', 'rb')
            local q = f and f:seek('set', i * 2) and f:read(2)
            if f then f:close() end
            if q and #q == 2 then q = u16(q, 0); path = ('%sROM%s/%d/%d.DAT'):format(root, no, math.floor(q / 128), q % 128) end
            break
        end
    end
    FILES[model] = path
    local f = path and io.open(path, 'rb')
    if not f then return nil end
    local at, d = 0, nil
    for _ = 1, 5000 do
        f:seek('set', at)
        local h = f:read(8)
        if not h or #h < 8 then break end
        local w = u32(h, 4)
        local long = math.floor(w / 128) % 524288 * 16
        if long < 16 then break end
        if w % 128 == 0x29 then f:seek('set', at + 16); d = f:read(math.min(long - 16, 40000)); break end
        at = at + long
    end
    f:close()
    if not d then return nil end
    local refs = 4 + 30 * u16(d, 2)
    local box = refs + 4 + 26 * u16(d, refs)
    local function v(n, k) return float(d, box + 24 * n + 4 * k) end      -- (box 0: waiting, 1: fighting; top, bottom, then its sides. Down is +)
    local top, under, fight = -v(0, 0), v(0, 1), -v(1, 0)
    if top ~= top or under ~= under or fight ~= fight or math.abs(top) > 200 then return nil end
    local function wide(n)
        local s, m = 0, 0
        for k = 2, 5 do local e = math.abs(v(n, k)); if not (e < 60) then return nil end s, m = s + e / 4, math.max(m, e) end
        return s, m
    end
    local a, am = wide(0)
    local b, bm = wide(1)
    local kind = SAND[model] and 'ground' or under > 1 and 'ground' or fight > 0.2 and top > fight * 1.6 and top - fight > 4 and 'air' or 'none'
    local mean = kind ~= 'none' and (b or a) or a or b                    -- (the ones that hide: as they are when they fight)
    if not mean or mean < 0.05 then return nil end
    return {kind = kind, ring = U.clamp(mean * 0.9, 0.45, 7), shadow = U.clamp(math.max(am or 0, bm or 0) * 0.45, 1.4, 7), top = top, fight = fight}
end
function X.kind(model)
    local k = X.kinds[model]
    if k == nil then
        local ok, got = pcall(read_kind, model)
        k = ok and got or false
        X.kinds[model] = k
    end
    return k or nil
end
local function model_of(m)                               -- as the game last sent it; just after a reload, as Windower has it. nil: somebody wearing gear
    local model = O.model[m.index]
    if model then return O.plain[m.index] ~= false and model or nil end
    model = tonumber((type(m.models) == 'table' and m.models or {})[1])
    return model and model >= 256 and model < 9000 and model or nil
end
local function scale_of(m, k)                            -- bigger or smaller than its kind usually is: by the height the game has for it
    local h = O.game_h(m.index)
    local usual = m.status == 1 and k.fight > 0.2 and k.fight or k.top
    if h and k.kind == 'none' and k.fight > 0.2 and k.top > 0.2 then       -- (between the two, as a fight starts or ends, the game still has the other height for a moment)
        local other = usual == k.top and k.fight or k.top
        if math.abs(h / usual - 1) > 0.25 and math.abs(h / other - 1) < 0.08 then usual = other end
    end
    local s = h and usual > 0.2 and k.kind == 'none' and h / usual or tonumber(m.model_scale) or 1
    return s > 0.4 and s < 4 and s or 1
end
-- its model's file, and how big it is next to it: for the helper, which finds its eyes in there. nil: somebody wearing gear
function X.face(m)
    local model = model_of(m)
    if not model then return nil end
    local k = X.kind(model)
    return FILES[model], k and scale_of(m, k) or 1
end
-- how tall somebody shown as a monster stands, whatever box the game keeps round it in a fight. nil: not known
function X.stands(m, model)
    local k = X.kind(model)
    if not k or k.kind ~= 'none' or k.top < 0.2 then return nil end
    return k.top * scale_of(m, k)
end
local PEOPLE = {[5] = 0.45, [6] = 0.45, [8] = 0.8}
function X.radius(m)
    local model = model_of(m)
    local k = model and X.kind(model)
    if not k then return PEOPLE[m.race or 0] or 0.64 end
    return U.clamp(k.ring * scale_of(m, k), 0.4, 9)
end

---- somebody or something: 'mob', 'me', 'party', 'pc' (another player), 'npc', 'door', or 'thing' (a lamp, a chest, a ???)
-- The game sends what kind of look each one has: doors, gates and hatches have one of their own, with no model
X.look = {}                                              -- index -> that, as last sent
local THING = {}                                         -- models that are things, and not somebody
for n in ('50 51 52 53 814 815 816 817 960 961 962 963 964 965 966 967 968 969 970 1382 1509 1525 2224 2290 2321 2325 2326 2327 2331 2348 2402 2404 2415 2420 2422 2423 2424 2433 2447 2491'):gmatch('%d+') do THING[tonumber(n)] = true end
local WORDS = {'^%?%?%?', 'lamp', 'torch', 'brazier', 'lantern', 'chest', 'coffer', 'casket', 'pyxis', 'crate', 'home point', 'waypoint', 'survival guide', 'mining point', 'logging point', 'harvesting point', 'excavation point',
    'crystal', 'conflux', 'manual', 'tome', 'switch', 'lever', 'handle', 'statue', 'monument', 'stone', 'pillar', 'altar', 'furnace', 'banner', 'martello', 'footprint', 'portal #', 'reservoir', 'maw$', 'dial', 'trunk', 'box$', 'reliquary', 'rift$', 'telepoint', 'rune of', 'device', 'strange apparatus'}
local DOOR = {'door', 'gate', 'hatch', 'portcullis', 'grille', 'cermet portal', 'miasma', 'wall$', 'curtain', '^_'}
local NOT_DOOR = {'sentry', 'guard', 'keeper', 'lever', 'switch', 'handle', 'dial', 'crystal', 'investigat'}
local function says(name, list) for _, w in ipairs(list) do if name:find(w) then return true end end return false end
local party_ids, party_t = {}, -1
local function in_party(id, now)
    if now < party_t or now - party_t > 1 then
        party_t, party_ids = now, {}
        for k, m in pairs(windower.ffxi.get_party() or {}) do if type(m) == 'table' and m.mob and m.mob.id and k:sub(1, 1) == 'p' then party_ids[m.mob.id] = true end end
    end
    return party_ids[id]
end
function X.what(m, now)
    if m.spawn_type == 16 or I.monster and I.monster(m) then return 'mob' end
    local p = windower.ffxi.get_player()
    if p and m.id == p.id then return 'me' end
    if in_party(m.id, now or os.clock()) then return 'party' end
    if (m.id or 0) < 0x01000000 then return 'pc' end
    if m.spawn_type == 14 then return 'pc' end
    local look = X.look[m.index]
    local c = X.sort[m.index]                            -- (looked into once for each)
    if not c or c[1] ~= m.name or c[2] ~= look then c = {m.name, look, X.sort_out(m, look)}; X.sort[m.index] = c end
    return c[3]
end
X.sort = {}
function X.sort_out(m, look)
    local name = (m.name or ''):lower()
    if name:find('moogle') then return 'npc' end
    if look and look >= 2 and look <= 4 then return says(name, WORDS) and not says(name, DOOR) and 'thing' or 'door' end
    if look == 1 or look == 7 then return 'npc' end                -- (made of a race and gear: somebody)
    local model = O.model[m.index] or tonumber((type(m.models) == 'table' and m.models or {})[1])
    -- a gate that's only scenery, with a spot to target hung in front of it (the Imperial Whitegate): the name says it, and the spot has nothing to see
    if says(name, DOOR) and not says(name, NOT_DOOR) and (not model or model == 0 or model >= 50 and model <= 53 or not look and m.spawn_type == 34) then return 'door' end
    if says(name, WORDS) or model and THING[model] and look ~= 1 then return 'thing' end
    return 'npc'
end

---- which theme: this very monster's, else the notorious monsters', else this area's, else its job's, else the normal one
local MAGE = {WHM = true, BLM = true, RDM = true, BRD = true, SMN = true, SCH = true, GEO = true}
local FIGHT = {WAR = true, MNK = true, THF = true, PLD = true, DRK = true, BST = true, RNG = true, SAM = true, NIN = true, DRG = true, BLU = true, COR = true, PUP = true, DNC = true, RUN = true}
local nms
local function is_nm(name, listed)
    if listed then return true end
    if not nms then                                      -- (read once, as words only)
        nms = {}
        local f = io.open(HERE .. 'nms.txt', 'r')
        if f then for l in f:lines() do if l:sub(1, 1) ~= '#' then for w in l:gmatch('%w+') do nms[w] = true end end end f:close() end
    end
    return nms[(name or ''):lower():gsub('[^a-z0-9]', '')] or X.said[name or ''] or false
end
X.said, X.who = {}, {}                                   -- names /check couldn't gauge (notorious); name -> {job kind, notorious}
function X.about(name)                                   -- 'mage', 'fight' or nil; and whether it's notorious
    local w = X.who[name or '']
    if not w then
        local job, listed = D.known_job(name)
        local kind
        for j in (type(job) == 'string' and job or ''):gmatch('%u%u%u') do
            local k = MAGE[j] and 'mage' or FIGHT[j] and 'fight'
            if kind and k ~= kind then kind = nil; break end          -- (could be either: as normal)
            kind = k
        end
        w = {kind, is_nm(name, listed) and true or false}
        X.who[name or ''] = w
    end
    return w[1], w[2]
end
local function mine(o) return X.job and o.ring_jobs[X.job] or o.ring_info end      -- what's in your own ring just now
local function my_theme(o) local c = X.job and o.ring_jobs[X.job]; return X.my_name and o.ring_char[X.my_name] or c and c.theme or o.ring_by.me end
function X.theme_for(m, o)
    local by = o.ring_mob[(m.name or ''):lower()]
    local what = X.what(m)
    if by and what ~= 'me' and what ~= 'party' and what ~= 'pc' then return by end
    if what == 'me' then
        local k = my_theme(o) or o.ring_theme
        if k == 'job:auto' then k = KEY['job:' .. (X.job or '')] and 'job:' .. X.job or 'plain' end
        return k
    end
    if what ~= 'mob' then return (what == 'party' or what == 'pc') and o.ring_char[m.name or ''] or o.ring_by[what] or o.ring_theme end
    local kind, nm = X.about(m.name)
    return nm and o.ring_by.nm or o.ring_area[tostring(windower.ffxi.get_info().zone or 0)] or kind and o.ring_by[kind] or o.ring_theme
end

---- who hides near you (twice a second)
local function hides(m, o)
    if m.spawn_type ~= 16 or m.status ~= 0 or (m.hpp or 0) <= 0 then return nil end
    local model = model_of(m)
    local k = model and X.kind(model)
    if not k then return nil end
    local by = o.shade_kind[model]
    local kind = by or k.kind
    if kind == 'none' then return nil end
    local sub = X.sub[m.index]                           -- (its shape, as the game sends it: the ones that dive have one for being up)
    if kind == 'ground' and sub and not by and (SAND[model] and sub == 5 or not SAND[model] and (sub == 6 or sub == 3)) then return nil end
    return k.shadow
end
local function look_around(now, o)
    if now >= X.look_t and now - X.look_t < 0.5 then return end
    X.look_t, X.shades, X.list = now, {}, {}
    local more = o.rings == 'ours' or o.rings == 'all'
    local others = o.ring_others
    if not o.shade and not more and others == 'target' then return end
    if others ~= 'target' and o.rings ~= 'off' then
        for _, m in pairs(O.mob_array(now)) do
            if (m.distance or 1e9) < 2500 and m.spawn_type ~= 16 and m.valid_target ~= false and (m.name or '') ~= '' then
                local w = X.what(m, now)
                if w == 'me' or w == 'party' and others ~= 'me' or w == 'pc' and (others == 'players' or others == 'every') or others == 'every' then X.list[#X.list + 1] = {index = m.index, id = m.id, d = m.distance} end
            end
        end
    end
    for _, m in pairs(O.mob_array(now)) do
        local d = m.distance or 1e9
        if d < 2500 and m.spawn_type == 16 and (m.hpp or 0) > 0 then
            local r = o.shade and d < o.shade_range * o.shade_range and hides(m, o)
            if r then X.shades[#X.shades + 1] = {index = m.index, r = r, d = d}
            elseif more and m.valid_target and (o.rings == 'all' or O.is_ours(m, now)) then X.list[#X.list + 1] = {index = m.index, id = m.id, d = d} end
        end
    end
    local near = function(a, b) return a.d < b.d end
    table.sort(X.shades, near); table.sort(X.list, near)
end

local function rgb(c, a) return a * 16777216 + math.floor(c[1]) * 65536 + math.floor(c[2]) * 256 + math.floor(c[3]) end
-- (Dec 28) Random: another ring each time it's shown again, or every so many seconds. Out of the ones there are pictures for
X.rolled = {}
local function files(q) return I.files() and I.files()(q.base or q[1]) end
function X.roll(id, o)
    local now, w = os.clock(), X.rolled[id]
    if w and w.pool == o.ring_pool and now >= w.seen and now - w.seen < 1.5 and (o.ring_every == 0 or now - w.t < o.ring_every) then w.seen = now; return w.q end
    local pool = {}
    for _, q in ipairs(THEMES) do if o.ring_pool == 'fav' and o.ring_fav[q[1]] or q[3] == o.ring_pool or o.ring_pool == 'all' and q[3] ~= 'jobs' then pool[#pool + 1] = q end end
    if #pool == 0 then for i = 1, FIRST_N do pool[i] = THEMES[i] end end
    local q
    for _ = 1, 12 do q = pool[math.random(#pool)]; if (#pool < 2 or not w or w.q ~= q) and files(q) then break end end
    X.rolled[id] = {q = q, t = now, seen = now, pool = o.ring_pool}
    return q
end
local function theme_of(key, id) if key == 'random' then return X.roll(id, set()) end if key == 'each' then return THEMES[1 + id * 7 % FIRST_N] end if key == 'job:auto' then key = 'job:' .. (X.job or '') end return KEY[key] end
local n_themed = 0
local function line_of(m, o)
    local k = o.ring_line
    if LINE[k] then return LINE[k] end
    if k == 'hp' then return I.hp_color(m.hpp or 100) end
    if k == 'range' then local d = math.sqrt(m.distance or 0) - (tonumber(m.model_size) or 0); return d <= 3.5 and LINE.green or d <= 20.8 and LINE.white or LINE.red end
    if k == 'job' and m.spawn_type == 16 then
        local kind, nm = X.about(m.name)
        if nm then return {255, 130, 210} elseif kind then return kind == 'mage' and {185, 120, 255} or {255, 160, 70} end
    end
    return I.color_of(m)
end
X.sc_on = {}                                             -- monster id -> {theme, since}: the skillchain that just closed on it
local SC_LASTS = 8                                       -- (about as long as you can magic burst on it)
function X.skillchain(id, name)
    local key = 'sp:Skillchain_' .. tostring(name)
    if KEY[key] then X.sc_on[id] = {key, os.clock()} end
    if X.holo then X.holo.skillchain(id, tostring(name)) end
end
---- matching what it does, and what's done to it: each spell's own effect from the game (fx/spl), Blue Magic moves' (AzureBook's), and for the
-- rest the nearest thing: a weapon skill's skillchain, a breath's element
local MOVES = {everyonesgrudge = 'evryonegrudge', quadraticcontinuum = 'quadcontinuum', tempestuousupheaval = 'temupheaval', windsofpromyvion = 'windsofpromy', naturesmeditation = 'natmeditation', orcishcounterstance = 'ocounterstance', atramentouslibations = 'atralibations'}
local LIKE = {{'Fire_IV', 'fire', 'flame', 'heat', 'inferno', 'burn', 'blaz', 'magma', 'lava', 'pyr'}, {'Blizzard_IV', 'ice', 'frost', 'cold', 'freez', 'blizz', 'snow', 'glaci'}, {'Aero_IV', 'wind', 'gust', 'tornado', 'cyclone', 'gale', 'whirl', 'storm'},
    {'Stone_IV', 'stone', 'earth', 'quake', 'sand', 'rock', 'dust', 'mud'}, {'Thunder_IV', 'thunder', 'lightning', 'spark', 'electr', 'plasma', 'bolt'}, {'Water_IV', 'water', 'aqua', 'flood', 'tidal', 'maelstrom', 'bubble', 'spume', 'hydro'},
    {'Holy', 'holy', 'light', 'radian', 'divine', 'judg'}, {'Bio_III', 'dark', 'death', 'shadow', 'doom', 'abyss', 'curse', 'gloom', 'chaos'}, {'Poison_II', 'poison', 'venom', 'toxic', 'miasma', 'spore'}, {'Cure_IV', 'heal', 'regen', 'cure'}}
local WHOLE = {ice = true, sand = true, dust = true, rock = true, mud = true, heat = true, gust = true, dark = true}
local by_ws                                              -- weapon skill name -> its skillchain
local rf                                                 -- how each spell's pictures go round a ring (ringfx.txt)
local function round_of(key)
    if not rf then
        rf = {}
        local f = io.open(HERE .. 'ringfx.txt', 'r')
        if f then
            for l in f:lines() do
                local k, m, a, b, c, d, e = l:match('^([%w_]+) (%d) (%S+) (%S+) (%S+) (%S+) (%S+)')
                if k then rf[k] = {tonumber(m), {tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 1, tonumber(d) or 1}, tonumber(e) or 1} end
            end
            f:close()
        end
    end
    return rf[key]
end
local pics = {}                                          -- name -> {files, how, part of the picture, strength}, or false: looked for once each
local function spell_pic(key)
    local th = KEY['sp:' .. key]
    local h = th and {th[4], th[8], th[6]} or round_of(key)
    local f = h and I.files() and I.files()('sp:' .. key)
    return f and {f = f, how = h[1], cut = h[2], power = h[3]} or nil
end
function X.pic(name)
    if type(name) ~= 'string' or name == '' then return nil end
    local q = pics[name]
    if q == nil then
        local c = D.spell_clip and D.spell_clip(name)
        q = c and c.key and spell_pic(c.key)
        if not q then
            local k = name:lower():gsub('[^%w]', '')
            k = MOVES[k] or k
            local f = I.files() and I.files()('mv:' .. k)
            local th = KEY['mv:' .. k]
            if f then q = {f = f, how = th and th[4] or 2, cut = th and th[8] or {0.1, 0.06, 0.9, 0.98}, power = th and th[6] or 1.2} end
        end
        if not q then                                    -- (a weapon skill: its skillchain)
            if not by_ws then by_ws = {}; for _, w in pairs(require('resources').weapon_skills or {}) do if type(w) == 'table' and w.en and (w.skillchain_a or '') ~= '' then by_ws[w.en] = w.skillchain_a end end end
            if by_ws[name] then q = spell_pic('Skillchain_' .. by_ws[name]) end
        end
        if not q then
            local n = name:lower()
            for _, l in ipairs(LIKE) do for i = 2, #l do if not q and n:find(WHOLE[l[i]] and '%f[%a]' .. l[i] or l[i]) then q = spell_pic(l[1]) end end if q then break end end
        end
        pics[name] = q or false
    end
    return q or nil
end
X.hits, X.casts, X.temp = {}, {}, {}
local EL = {[0] = 'Fire_IV', 'Blizzard_IV', 'Aero_IV', 'Stone_IV', 'Thunder_IV', 'Water_IV', 'Holy', 'Bio_III'}
-- missed, or it never came off: 16-18 interrupted, 29 and 84 paralyzed, 106 intimidated
local MISSED = {[16] = true, [17] = true, [18] = true, [29] = true, [84] = true, [106] = true, [15] = true, [75] = true, [63] = true, [188] = true, [282] = true, [283] = true, [324] = true, [354] = true}
function X.hit(id, act, a)                               -- a spell, a weapon skill, an ability landed on somebody
    local cat, n = act.category, act.param
    if X.shields and not X.quiet and not D.away then
        local p = windower.ffxi.get_player()
        local me = p and id == p.id or false
        X.shields.hit(id, act, a, me or in_party(id, os.clock()) and true or false, me)
    end
    if n == 28787 or act.actor_id == id and cat ~= 4 or MISSED[a and a.message or 0] then return end
    local res, q = require('resources'), nil
    if cat == 4 then local sp = res.spells[n]; q = sp and X.pic(sp.en)
    elseif cat == 3 then
        local ws = res.weapon_skills[n]
        local sc = ws and ws.skillchain_a
        if sc and sc ~= '' then q = spell_pic('Skillchain_' .. sc) end
        q = q or ws and X.pic(ws.en)
    elseif cat == 6 or cat == 13 or cat == 14 or cat == 15 then
        local ja = res.job_abilities[n]
        if ja then q = X.pic(ja.en); if not q and (cat == 13 or ja.type == 'CorsairShot') and EL[ja.element or -1] then q = spell_pic(EL[ja.element]) end end
    elseif cat == 11 then local ma = res.monster_abilities and res.monster_abilities[n]; q = ma and X.pic(ma.en) end
    if q then
        X.hits[id] = {q, os.clock()}
        if #(act.targets or {}) > 1 then X.temp[id] = true end      -- landed on several (Hastega, Accession, Diffusion, a -ga ...): each of them gets a ring for it
    end
end
local HIT_LASTS = 2.6
local function matched(m, o, now)                        -- the effect it has just now, how strong, how big; nil: its own ring
    local h = o.ring_hit and X.hits[m.id]
    if h then
        local t = now - h[2]
        if t < 0 or t > HIT_LASTS then X.hits[m.id] = nil else return h[1], math.min(1, (HIT_LASTS - t) / 0.8) * (1 + 0.5 * math.max(0, 1 - t * 2)), 1 + 0.25 * math.max(0, 1 - t * 3) end
    end
    if o.ring_cast then
        local act = D.acts[m.id]
        if act and not act.done and now - (act.start or now) < 30 then
            local q = X.pic(act.text)
            if q then X.casts[m.id] = {q, now, act.start or now}; return q, math.min(1, 0.35 + (now - (act.start or now)) * 1.6) * 1.15, 1.04 + 0.03 * math.sin(now * 8) end
        end
        if act and act.fail then X.casts[m.id] = nil     -- (interrupted: nothing bursts out)
        elseif act and act.done and now - act.start < 1.2 and (X.did or {})[m.id] ~= act.start then      -- done, or an ability that's over at once
            X.did = X.did or {}; X.did[m.id] = act.start
            local q = X.pic(act.text)
            if q then X.casts[m.id] = {q, act.start, act.start, true} end
        end
        local c = X.casts[m.id]
        if c and not c[4] then X.casts[m.id] = nil       -- (it never got to its end)
        elseif c then
            local t = now - c[2]
            if t < 0 or t > 1.2 then X.casts[m.id] = nil else return c[1], (1.2 - t) / 1.2 * 1.3, 1.04 + 0.2 * math.min(1, t * 2) end      -- (done: it bursts out, and its own is back)
        end
    end
end
local function how_of(o, how, match, own)                -- 1 flat, 2 standing, 3 flat and standing, 4 standing laid flat. own: that ring's own choice
    local want = own or o.ring_up
    if want == 'flat' then return how == 2 and 4 or how end
    if (want == 'up' or match) and how == 1 then return 3 end
    return how
end
-- which way each door faces, how wide it is and where the floor before it is, by where it stands (doors.txt)
local doors, doors_z = {}, nil
function X.door_at(m)
    local z = windower.ffxi.get_info().zone or -1
    if doors_z ~= z then
        doors_z, doors = z, {}
        local f = io.open(HERE .. 'doors.txt', 'r')
        if f then
            local mine = z .. '|'
            for l in f:lines() do
                if l:sub(1, #mine) == mine then
                    local x, y, face, wide, mid, a, b = l:match('^%d+|(%-?[%d.]+)|(%-?[%d.]+)|(%-?[%d.]+)|(%-?[%d.]+)|(%-?[%d.]+)|(%-?[%d.]*)|(%-?[%d.]*)')
                    if x then doors[#doors + 1] = {x = tonumber(x), y = tonumber(y), face = tonumber(face), wide = tonumber(wide), mid = tonumber(mid), tonumber(a), tonumber(b)} end
                end
            end
            f:close()
        end
        for _, d in ipairs(doors) do if not (d.x and d.y and d.face and d.wide and d.mid) then doors = {}; break end end
    end
    for _, d in ipairs(doors) do
        if math.abs(d.x - (m.x or 1e9)) < 0.4 and math.abs(d.y - (m.y or 1e9)) < 0.4 then
            local me, a = windower.ffxi.get_mob_by_target('me'), math.rad(d.face)
            local nx, ny = math.cos(a), math.sin(a)
            local side = me and (me.x - d.x) * nx + (me.y - d.y) * ny < 0 and -1 or 1       -- (the side you're on)
            return d, d[side == 1 and 1 or 2], side, nx, ny
        end
    end
end
-- where a door's name goes: over the door itself, a little way out on your side. (The game has it by the door's sign, or further off.)
-- -> east, north, height; nil: not a door, or not one of those known
local UP = 2.3
function X.door_name(m)
    if X.what(m) ~= 'door' then return nil end
    local d, floor, side, nx, ny = X.door_at(m)
    if not d or not floor then return nil end
    return d.x + nx * side * 0.35 - ny * d.mid, d.y + ny * side * 0.35 + nx * d.mid, floor - UP
end
-- how high a door's spot is over the floor you stand on: some are on the ground, some hang half way up the gate. As seen from nearest by
X.high = {}
function X.door_high(m)
    local d, q = math.sqrt(m.distance or 0), X.high[m.id]
    if not q or d < q[1] - 2 then
        local me = windower.ffxi.get_mob_by_target('me')
        if not me then return q and q[2] or 0 end
        q = {d, (me.z or 0) - (m.z or 0)}
        X.high[m.id] = q
    end
    return q[2]
end
local AS_ALL = {size = 100, power = 100, speed = 100, tall = 100}
local function own_of(o, key, id) local q = theme_of(key, id); return o.ring_one[q and q[1] or key] or AS_ALL end      -- what's been set for that ring alone
local born = {}
local function ring(m, o, key, now, first, only)
    local power, hover = o.ring_power / 100, first and key
    if not hover and X.page_me and X.hover_me and m.id == X.page_me then hover = X.hover_me end      -- (choosing your own: it plays on you)
    key = hover or X.theme_for(m, o)
    if key == 'none' then return end
    local door = X.what(m) == 'door'
    local at, floor, side, nx, ny
    if door then at, floor, side, nx, ny = X.door_at(m) end
    local high = door and (floor and floor - (m.z or 0) or X.door_high(m)) or 0
    local r = (door and U.clamp(at and at.wide > 0 and at.wide * 0.65 or high < 8 and high * 0.45 or 0, 1.15, at and at.wide > 0 and U.clamp(at.wide * 0.9, 1.15, 2.4) or 2.4) or X.radius(m)) * o.ring_size / 100
    -- a new target: it opens out
    if first then
        if born.id ~= m.id then born.id, born.t = m.id, now end
        local q = (now - born.t) / 0.35
        if q < 1 then r = r * (1 - (1 - q) ^ 3 * math.cos(q * 5)) end
    end
    local sc = o.ring_sc and not hover and X.sc_on[m.id]
    if sc then
        local t = now - sc[2]
        if t > SC_LASTS or t < 0 then X.sc_on[m.id] = nil
        else key = sc[1]; power = power * (1 + 0.8 * math.max(0, 1 - t)) * math.min(1, (SC_LASTS - t) / 1.5); r = r * (1 + 0.35 * math.max(0, 1 - t * 2.5)) end
    end
    local mq, mp, ms
    if not hover then mq, mp, ms = matched(m, o, now) end
    if only and not mq then return end
    if mq then power = o.ring_power / 100 * mp; r = r * ms end
    local act = not mq and o.ring_act and D.acts[m.id]
    local up = mq or sc and X.sc_on[m.id] or act and not act.fail and now - (act.start or now) < (act.done and 1.2 or 30)      -- something's happening: it rises
    if act and not act.done and now - (act.start or now) < 30 then power = power * 1.6; r = r * (1.05 + 0.05 * math.sin(now * 9)) end      -- casting or readying: it flares up
    if o.ring_low and m.spawn_type == 16 and (m.hpp or 100) <= 25 then r = r * (1 + 0.05 * math.max(0, math.sin(now * 7))); power = power * (0.75 + 0.45 * math.max(0, math.sin(now * 7))) end
    local u = mq and AS_ALL or own_of(o, key, m.id)
    r, power = math.max(0.3, r * u.size / 100), power * u.power / 100
    if not door then                                     -- a job's icon in it: yours as you've set it, anybody else's on its edge
        local own = X.what(m) == 'me'
        local jq = theme_of(key, m.id)
        if own then X.me_ring = math.max(0.3, X.radius(m) * o.ring_size / 100 * u.size / 100) elseif jq and jq.job and not mq then X.badge(m.index, jq.job, r, 'edge', 100) end
    end
    local c = line_of(m, o)
    local q = theme_of(key, m.id)
    if mq then q = {key, key, '', mq.how, 0.3, mq.power, 0.5, mq.cut} end
    local f = q and n_themed < (mq and 18 or 8) and (mq and mq.f or not mq and files(q))            -- (the nearest eight get the moving pictures; the rest the line)
    if only and not f then return end
    if door then                                         -- a flat seal, standing in front of it and facing you
        local lift = math.max(0, r + 0.3 - math.max(0, high))      -- (clear of the floor; one that hangs up there already stays where it is)
        if f then n_themed = n_themed + 1 end
        local col, str = (o.ring_line ~= 'none' or not f) and rgb(c, f and 170 or 230) or 0, q and q[6] * power or 1
        local function lay(how, wide, deep, up, x, y, z, face)
            X.dll.theme(m.index, wide, str, (how == 5 or o.ring_dline or not f) and col or 0, how,      -- (the seal: only its effect, unless you want the line round it. A plain one is nothing but the line)
                f and f.file or '', f and f.n or 0, f and q[8][1] or 0, f and q[8][2] or 0, f and q[8][3] or 1, f and q[8][4] or 1, deep, f and q[5] * o.ring_speed / 100 * u.speed / 100 or 0, up, x, y, z, face)
        end
        if floor and o.ring_door ~= 'on' then            -- along the floor before it, from one side of the door to the other
            local wide, deep = at.wide > 0 and at.wide or 1.2, 1.3
            lay(5, wide, deep, 0, at.x + nx * side * (0.35 + deep / 2) - ny * at.mid, at.y + ny * side * (0.35 + deep / 2) + nx * at.mid, floor, side == 1 and at.face or at.face + 180)
        end
        if not floor or o.ring_door ~= 'floor' then lay(f and q[4] or 1, r, 1, lift, m.x or 0, m.y or 0, m.z or 0, at and at.face or 1000) end
    elseif f then
        n_themed = n_themed + 1
        local how = how_of(o, q[4], up, u.up)
        local tall = how == 3 and U.clamp(0.85 * r, 0.8, 3.2) or U.clamp((q[7] > 0 and q[7] or 0.45) * r, 0.5, 2.8)
        X.dll.theme(m.index, r, q[6] * power, o.ring_line ~= 'none' and rgb(c, 150) or 0, how, f.file, f.n, q[8][1], q[8][2], q[8][3], q[8][4], tall * o.ring_tall / 100 * u.tall / 100, q[5] * o.ring_speed / 100 * u.speed / 100)
    else X.dll.add(m.index, m.x or 0, m.y or 0, m.z or 0, r, rgb(c, 230)) end
end
---- what your own ring tells you (and your target's, as a Geomancer)
local who
local RINGS = HERE .. 'rings/'
function X.badge(index, job, r, at, size)                -- a job's icon: on the edge nearest you, or in the middle
    local h = U.clamp(r * 0.62, 0.45, 1.6) * size / 100
    X.dll.icon(index, RINGS .. 'jobs/' .. job .. '.png', h, at == 'mid' and 0 or r * 1.02, 180, 1, 1)
end
local SASH = 26359                                       -- Orpheus's Sash: +15% to elemental damage up to 1.93 yalms from the target, down to +1% at 13 (BG Wiki)
function X.sash_at(d) return d <= 1.93 and 15 or d >= 13 and 1 or math.max(1, math.floor(15 - (d - 1.93) / 11.07 * 14 + 0.5)) end
local function sash_on(now)
    if now - (X.sash_t or -1) >= 0.1 or now < X.sash_t then
        X.sash_t = now
        local eq = windower.ffxi.get_items('equipment')
        local it = eq and (eq.waist or 0) > 0 and windower.ffxi.get_items(eq.waist_bag or 0, eq.waist)
        X.sash = type(it) == 'table' and it.id == SASH
    end
    return X.sash
end
-- the spell you're casting, and the monster if it's one that deals elemental damage to it
local ORPH                                               -- which spells it does anything for, which one you're picking for, and whether your GearSwap file has it (sash.lua)
do local f = loadfile(HERE .. 'sash.lua'); local ok, m = pcall(f or function() end); ORPH = ok and type(m) == 'table' and m or {works = function() return false end, picked = function() end, in_gear = function() end, ok = function() end} end
local function works(sp) return ORPH.works(sp, set().ring_sash) end
local function nuke(p, now)
    local a = D.acts[p.id]
    if not a or a.fail or not a.sid or a.done and now - (X.nuke_t or -9) > 1.2 or now - (a.start or now) > 30 or now < (a.start or now) then return nil end
    local sp = require('resources').spells[a.sid]
    if not sp or (sp.element or 15) > 7 then return nil end
    local at
    for _, k in ipairs({'t', 'bt'}) do local m = who(k); if m and m.spawn_type == 16 and (not a.target or a.target == '' or a.target == m.name) then at = at or m end end
    if not a.done then X.nuke_t = now end
    return sp, works(sp) and at or nil
end
-- Cardinal Chant: which way your target is from you (BG Wiki): north Magic Critical Hits, east Magic Attack, south Magic Accuracy, west Magic Burst.
-- Shown where you'd stand for each, round your target: {way from it, word, colour}
local CHANT = {{180, 'crit', {70, 145, 255}}, {270, 'attack', {255, 75, 65}}, {0, 'acc', {75, 255, 120}}, {90, 'burst', {255, 225, 70}}}
function X.chant_at(dx, dy)                              -- dx, dy: your target from you, east and north. -> how much of each
    local mine_at, l = math.deg(math.atan2(-dx, -dy)) % 360, {}
    for i, q in ipairs(CHANT) do local off = math.abs((mine_at - q[1] + 180) % 360 - 180); l[i] = math.max(0, 1 - off / 90) end
    return l
end
local function has(p, id) for _, b in pairs(p.buffs or {}) do if b == id then return true end end return false end
-- who the sash is worked out for without a cast: your target, or only the one you're picking for a spell (when the game shows its area)
function X.sash_gear(c, now) return not c.ogear or ORPH.in_gear(X.my_name, X.job, now) == true end
function X.sash_mob(c, t, now)
    if X.quiet and c.olook == 'field' then return nil end
    if c.orph ~= 'pick' and c.orph ~= 'target' or not X.sash_gear(c, now) then return nil end
    local function mob(m) return m and m.spawn_type == 16 and (m.hpp or 0) > 0 and m or nil end
    local s = who('st') or who('stnpc')
    if s then return (X.picked == nil or works(X.picked)) and mob(s) or nil end      -- (nil: no way to tell which spell)
    local a = c.orph == 'target' and X.me_id and D.acts[X.me_id]
    if a and a.sid and not a.done and not a.fail and now - (a.start or now) < 30 and not works(require('resources').spells[a.sid]) then return nil end      -- (casting something it does nothing for)
    return c.orph == 'target' and mob(t) or nil
end
-- the sash as a forcefield that comes up out of your ring, with the number on it. It stays while you go from one monster to the next (the number opens
-- again), and sinks when there's nobody. n, col, q: the number, its colour, your ring's size; id: who it's for. No n: nobody
local RISES, SINKS = 0.45, 0.3
X.fld = {up = 0}
function X.field(p, o, c, now, n, col, q, id)
    local f = X.fld
    if n then
        if not f.on then f.on, f.from, f.at = true, f.up, now; f.born = now end
        if id ~= f.id then f.id = id; f.born = now end
        f.n, f.col, f.q = n, col, q
        local k = math.min(1, (now - f.at) / RISES) - 1
        f.up = f.from + (1 - f.from) * (1 + 2.4 * k * k * k + 1.4 * k * k)      -- (it springs a little)
    elseif f.up > 0 then
        if f.on then f.on, f.from, f.at, f.id = false, f.up, now, nil end
        f.up = f.from * math.max(0, 1 - (now - f.at) / SINKS)
    end
    if f.up <= 0.01 or not f.n then f.up = f.on and f.up or 0; return end
    local tall = U.clamp(f.q * 1.95, 0.9, 2.2) * o.ring_tall / 100
    X.dll.field(p.index, f.q * 1.1, tall, rgb(f.col, 255), RINGS .. 'field/p' .. f.n .. '.png', math.min(tall * 0.75, 0.42 * c.isize / 100), RINGS .. 'field/',
        f.up, math.max(0, now - (f.born or now)), f.n / 15, math.min(1, o.ring_power / 100) * (f.on and 1 or math.min(1, f.up * 1.4)))
end
function X.tells(p, o, now, t)
    local c = mine(o)
    local me = windower.ffxi.get_mob_by_index(p.index or 0)
    if not me or me.id ~= p.id then return end
    local r = X.me_ring
    local sp, at = nuke(p, now)
    X.theme_plain = not theme_of(X.hover_me or X.theme_for(me, o), p.id)
    local said = false                                   -- (the band has the sash's numbers: nothing else goes there)
    -- Orpheus's Sash: a gauge round your ring, and how much
    local mob = X.sash_mob(c, t, now) or c.orph ~= 'pick' and (c.orph == 'worn' or X.sash_gear(c, now)) and at or nil
    local sample = not mob and c.orph ~= 'off' and X.page_me and X.view_on() == 'you'        -- (its settings are open: how it looks)
    local field                                          -- (what the forcefield says)
    if mob or sample then
        if at and not (D.acts[p.id] or {}).done then
            if X.sash_for ~= D.acts[p.id].start then X.sash_for, X.sash_was, X.sash_t = D.acts[p.id].start, false, nil end
            if sash_on(now) then X.sash_was = true end
        end
        if sample or c.orph ~= 'off' and (X.sash_was and at or c.orph ~= 'worn') then
            local q = r or math.max(0.3, X.radius(me) * o.ring_size / 100)
            local n = sample and math.floor(8.5 + 7 * math.sin(now * 0.9)) or X.sash_at(math.sqrt(mob.distance or 0))
            local f = (n - 1) / 14
            local col = f < 0.5 and {255, 80 + 300 * f, 70} or {255 - 350 * (f - 0.5), 235, 95}
            local wide, far = U.clamp(q * 0.12, 0.09, 0.3), q * 1.3
            if c.olook == 'field' then field = {n, col, q, mob and mob.id or 0} end
            if c.olook == 'round' or c.olook == 'both' then
                X.dll.arc(p.index, far, wide, 180, 360, rgb({15, 20, 32}, 130), 1)
                X.dll.arc(p.index, far, wide, 180, 360 * n / 15, rgb(col, 245), 1)
            end
            if c.olook == 'round' then X.dll.icon(p.index, RINGS .. 'words/p' .. n .. '.png', U.clamp(q * 0.5, 0.42, 1.2), far + U.clamp(q * 0.38, 0.3, 0.9), 180, 1, 1)
            elseif c.olook ~= 'field' then               -- in the ring's own band, going round with it
                local pic = RINGS .. 'words/p' .. n .. '.png'
                if X.theme_plain then for i = 0, 3 do X.dll.icon(p.index, pic, q * 0.36 * c.isize / 100, q * 0.84, 45 + i * 90, 1, 3) end      -- (the normal one: between its marks, and it turns as you turn)
                else for i = 0, 2 do X.dll.icon(p.index, pic, q * 0.36 * c.isize / 100, q * 0.84, (180 + i * 120 - now * 40 * o.ring_speed / 100) % 360, 1, 2) end end
                said = true
            end
        end
    end
    if X.quiet then X.fld.up, X.fld.on = 0, false
    elseif field then X.field(p, o, c, now, unpack(field)) else X.field(p, o, c, now) end
    -- what's on its edge: the element you're casting, else your job
    if said then
    elseif sp and c.elem and (r or X.mine) then
        local q = r or math.max(0.3, X.radius(me) * o.ring_size / 100)
        X.dll.icon(p.index, HERE .. 'img/elements/' .. sp.element .. '.png', U.clamp(q * 0.55, 0.42, 1.4) * c.isize / 100, q * 1.02, 180, 1, 1)
        if r and c.icon == 'mid' and KEY['job:' .. (X.job or '')] then X.badge(p.index, X.job, r, 'mid', c.isize) end
    elseif r and c.icon ~= 'off' then
        local k = theme_of(X.hover_me or X.theme_for(me, o), p.id)
        local job = k and k.job or X.job
        if job and KEY['job:' .. job] then X.badge(p.index, job, r, c.icon, c.isize) end
    end
    if p.main_job == 'GEO' and c.chant ~= 'off' and (c.chant == 'on' or at and sp.skill == 36) then
        local m = at or t
        if m and m.spawn_type == 16 and (m.hpp or 0) > 0 and (m.distance or 1e9) < 2500 then
            local dx, dy = (m.x or 0) - (me.x or 0), (m.y or 0) - (me.y or 0)
            if dx * dx + dy * dy > 0.02 then
                local far = math.max(0.3, X.radius(m) * o.ring_size / 100) * 1.22 + 0.12
                local l = X.chant_at(dx, dy)
                local walls = X.holo and o.holo.chant and not X.quiet
                if walls then
                    if X.chant_id ~= m.id then X.chant_id, X.chant_t = m.id, now end
                    X.chant_s, X.chant_p, X.chant_c = X.holo.chant_look(o.holo)
                    far = (far * 1.1 + 0.25) * X.chant_s
                end
                for i, q in ipairs(CHANT) do
                    if walls then
                        local age = now - X.chant_t
                        X.dll.holo(m.index, 5, far, U.clamp(far * 0.72, 1.1, 4) * (0.45 + 0.55 * l[i]), math.min(1, age / 0.4), age, l[i], X.chant_p, q[1] - 40, 80, 0, 0, RINGS .. 'field/', rgb(X.chant_c and X.chant_c[1] or q[3], 255))
                    else X.dll.arc(m.index, far, 0.1 + 0.14 * l[i], q[1] - 43, 86, rgb(q[3], 70 + math.floor(180 * l[i])), 0) end
                    if l[i] > 0.12 then X.dll.icon(m.index, RINGS .. 'words/' .. q[2] .. '.png', U.clamp(far * 0.28, 0.4, 0.9), far + U.clamp(far * 0.22, 0.32, 0.7), q[1], math.min(1, 0.35 + l[i]), 0) end
                end
            end
        end
    end
    -- how far your bubbles reach: 6 yalms, 12 for one cast under Widened Compass
    local a = D.acts[p.id]
    if a and a.sid and a.start and now - a.start < 30 and now >= a.start then
        local s = require('resources').spells[a.sid]
        local which = s and (s.en or ''):match('^(%a+)%-')
        if which == 'Indi' or which == 'Geo' then
            if X.wc_for ~= a.start then X.wc_for, X.wc = a.start, false end
            if not a.done and has(p, 508) then X.wc = true end
            if a.done and X.wc_did ~= a.start then X.wc_did = a.start; if which == 'Geo' then X.wide_geo = X.wc elseif not has(p, 584) then X.wide_indi = X.wc end end
        end
    end
    if c.reach then
        if has(p, 612) then X.dll.arc(p.index, X.wide_indi and 12 or 6, 0.09, 0, 360, rgb({150, 225, 255}, 170), 0) else X.wide_indi = false end
        local pet = p.main_job == 'GEO' and windower.ffxi.get_mob_by_target('pet')
        if pet and pet.name == 'Luopan' and (pet.hpp or 0) > 0 then X.dll.arc(pet.index, X.wide_geo and 12 or 6, 0.09, 0, 360, rgb({255, 215, 120}, 190), 0) end
    end
end
local function card_of(key)                               -- its picture. The library's are packed in one file (rings/cards.bin), and each is taken out the first time it's needed
    local n = key:sub(1, 4) == 'job:' and 'job_' .. key:sub(5) or key:gsub('^%a%a:', '')
    local path = CARDS .. n .. '.png'
    if X.cards and X.cards[key] then return X.cards[key] end
    if windower.file_exists(path) then X.cards = X.cards or {}; X.cards[key] = path; return path end
    if not X.pack then
        X.pack = {}
        local f = io.open(CARDS .. 'cards.bin', 'rb')
        if f then
            if f:read('*l') == 'Libra ring cards 1' then
                f:seek('set', #'Libra ring cards 1\n')
                for _ = 1, 2000 do
                    local name, size = (f:read('*l') or 'END'):match('^([%w_%-]+)\t(%d+)$')
                    size = tonumber(size)
                    if not name or size > 60000 then break end
                    X.pack[name] = {f:seek(), size}
                    f:seek('cur', size)
                end
            end
            f:close()
        end
    end
    local w = X.pack[key:sub(1, 3) == 'mv:' and 'm_' .. n or n]
    if not w then return nil end
    path = CARDS .. 'lib/' .. (key:sub(1, 3) == 'mv:' and 'm_' .. n or n) .. '.png'
    local h = io.open(path, 'rb')
    local there = h and h:seek('end') == w[2]            -- (another of your games may have it out already)
    if h then h:close() end
    if not there then
        pcall(windower.create_dir, CARDS .. 'lib')
        local f = io.open(CARDS .. 'cards.bin', 'rb')
        local d = f and f:seek('set', w[1]) and f:read(w[2])
        if f then f:close() end
        local g = d and #d == w[2] and d:sub(2, 4) == 'PNG' and io.open(path, 'wb')
        if g then g:write(d); g:close(); there = true end
    end
    if not there then return nil end                     -- (looked for again next time)
    X.cards = X.cards or {}; X.cards[key] = path
    return path
end
local function norm(n) return ((n or ''):lower():gsub('[^%w]', '')) end
X.shields = (function() local f = loadfile(HERE .. 'shields.lua'); local ok, m = pcall(f or function() end, I, X, {rgb = rgb, face = function(m) return X.face(m) end, radius = function(m) return X.radius(m) end, stands = function(m, model) return X.stands(m, model) end, themes = function() return THEMES end, cats = X.CATS, card = card_of, norm = norm, moves = MOVES, pal = function(id) return in_party(id, os.clock()) end}); return ok and type(m) == 'table' and m or nil end)()
X.xiris = (function() local f = loadfile(HERE .. 'xiris.lua'); local ok, m = pcall(f or function() end, I, X, HERE); return ok and type(m) == 'table' and m or nil end)()      -- (what's on the body itself, with XIris)
X.holo = (function() local f = loadfile(HERE .. 'holo.lua'); local ok, m = pcall(f or function() end, I, X, {rgb = rgb, radius = function(m) return X.radius(m) end, who = function(k) return who(k) end, sash_up = function() return X.fld.up > 0.02 end}); return ok and type(m) == 'table' and m or nil end)()
function who(k) local t = windower.ffxi.get_mob_by_target(k); return t and (t.index or 0) > 0 and (t.id or 0) > 0 and t or nil end
local function load()
    if X.dll or X.why then return X.dll end
    package.cpath = package.cpath .. ';' .. HERE .. 'libs/?.dll'
    local ok, m = pcall(require, '_LibraShade56b')
    if ok and type(m) == 'table' and m.theme and m.shield then X.dll = m else X.why = 'libs/_LibraShade56b.dll could not be loaded' ; msg('Rings and shadows: ' .. X.why .. '.') end
    return X.dll
end
-- which of your games you're playing: the window you were last in, also while you're in another program. Each tells the others when you come to it
function X.here(last)
    local on = windower.has_focus()
    if on and not X.focused then X.last_in = true; windower.send_ipc_message('libra_window ' .. (X.my_name or '')) end
    X.focused = on
    return on or last and X.last_in == true or false
end
windower.register_event('ipc message', function(m) if type(m) == 'string' and m:sub(1, 13) == 'libra_window ' then X.last_in = false end end)
function X.stop() if X.xiris then pcall(X.xiris.stop) end if X.dll and X.on then X.on = false; pcall(X.dll.clear); pcall(X.dll.stop) end end
function X.frame(now)
    local st = I.st()
    local p = windower.ffxi.get_player()
    X.job = p and p.main_job or X.job
    local o = set()
    X.me_ring = nil
    local here = X.here(o.ring_where == 'last')          -- (said to the others even by one that shows them always)
    D.away = not here and (o.ring_where == 'focus' or o.ring_where == 'last')      -- (Libra's hit effects, moments ... go by this too)
    if o.rings == 'off' then X.fld.up, X.fld.on = 0, false end
    if o.rings == 'off' and not o.shade and not (X.holo and X.holo.any(o)) and not (X.shields and (X.shields.any(o) or X.on_page())) or not p then return X.stop() end
    if not load() then return end
    if not X.on then local ok, how = pcall(X.dll.start); X.on = ok and how == 'running'; if not X.on then X.why, X.dll = tostring(how), nil; msg('Rings and shadows can\'t be drawn: ' .. X.why .. '.'); return end end
    X.dll.clear()
    if X.xiris then X.xiris.tick() end
    X.quiet = o.ring_where ~= 'all' and not here         -- (another of your games has the visuals)
    if D.away then X.fld.up, X.fld.on = 0, false; return end
    if p.status == 4 or I.zoning() then return end      -- (an event)
    look_around(now, o)
    if o.shade then
        for i = 1, math.min(#X.shades, 20) do
            local q = X.shades[i]
            local m = windower.ffxi.get_mob_by_index(q.index)
            if m and m.status == 0 and (m.hpp or 0) > 0 then X.dll.shadow(q.index, q.r, o.shade_dark / 100, o.shade_line and 0x60FF6A3C or 0) end      -- (gone the moment it comes for somebody)
        end
    end
    n_themed = 0
    if o.rings == 'off' then
        local t = who('t')
        if X.holo and not X.quiet then X.holo.frame(p, o, now, t and t.spawn_type == 16 and (t.hpp or 0) > 0 and t or nil) end
        if X.shields and not X.quiet then X.shields.frame(p, o, now, t, X.on_page()) end
        return
    end
    local W = I.W()
    local view = X.view_on()
    local key = view == 'rings' and (W.hover or ''):match('^own_ring_(.+)$') or nil       -- (the card under the mouse plays on your target)
    if key == 'same' then key = nil end
    if not key and view == 'rings' and ((W.hover or ''):find('^This Ring') or W.drop and (W.drop.name or ''):find('^This Ring')) then key = X.one_of(o) end       -- (changing its own settings: it plays)
    X.page_me = (view == 'rings' and (X.slot == 'me' or not who('t')) or view == 'you' or (view == 'more' or view == 'sets') and not who('t')) and p.id or nil      -- (your own ring's settings are open: you see it)
    X.hover_me = X.page_me and (X.slot == 'me' or not who('t')) and key or nil
    if X.hover_me then key = nil end
    local t = who('t')
    if not t and (p.target_index or 0) > 0 then t = windower.ffxi.get_mob_by_index(p.target_index) end      -- (some doors)
    if t and (t.spawn_type ~= 16 or (t.hpp or 0) > 0) then ring(t, o, key, now, true) else t = nil; born.id = nil end
    for _, k in ipairs({'st', 'stpc', 'stnpc', 'stpt', 'stal'}) do       -- the one you're picking for a spell: a plain blue one
        local s = who(k)
        if s then if not t or s.id ~= t.id then X.dll.add(s.index, s.x or 0, s.y or 0, s.z or 0, X.radius(s) * o.ring_size / 100, 0xE64CC4FF) end break end
    end
    local mc = mine(o)
    X.my_name, X.me_id = p.name, p.id
    if mc.orph == 'pick' or mc.orph == 'target' then X.picked = ORPH.picked(now, (who('st') or who('stnpc')) ~= nil) end
    if (X.page_me or mc.olook ~= 'round' and (X.sash_mob(mc, t, now) or X.fld.up > 0)) and not (t and t.id == p.id) then      -- (the sash's numbers go in your ring: it's there for them)
        X.page_me = X.page_me or p.id
        local m = windower.ffxi.get_mob_by_index(p.index or 0)
        if m and m.id == p.id then ring(m, o, nil, now) end
    end
    -- you, without a ring of your own: one for as long as what you do lasts
    if o.ring_cast and o.ring_others == 'target' and not X.page_me and not (t and t.id == p.id) then
        local a = D.acts[p.id]
        if a and not a.fail and now - (a.start or now) < (a.done and 1.2 or 30) then X.mine = true end
        if X.mine then
            local m = windower.ffxi.get_mob_by_index(p.index or 0)
            if m and m.id == p.id then ring(m, o, nil, now, nil, true) end
            if not X.casts[p.id] and not X.hits[p.id] then X.mine = nil end
        end
    end
    if next(X.temp) then                                 -- everyone a spell for several landed on, those without a ring of their own
        local has = {[t and t.id or 0] = true, [X.mine and p.id or 0] = true, [X.page_me or 0] = true}
        for i = 1, math.min(#X.list, 30) do has[X.list[i].id] = true end
        for id in pairs(X.temp) do
            local h = X.hits[id]
            if not h or now - h[2] > HIT_LASTS or now < h[2] or not (o.ring_aoe and o.ring_hit) then X.temp[id] = nil
            elseif not has[id] then
                local m = windower.ffxi.get_mob_by_id(id)
                if m and (m.distance or 1e9) < 2500 and (m.spawn_type ~= 16 or (m.hpp or 0) > 0) then ring(m, o, nil, now, nil, true) end
            end
        end
    end
    for i = 1, math.min(#X.list, 30) do
        local q = X.list[i]
        if (not t or q.id ~= t.id) and q.id ~= X.page_me then
            local m = windower.ffxi.get_mob_by_index(q.index)
            if m and m.id == q.id and (m.spawn_type ~= 16 or (m.hpp or 0) > 0) then ring(m, o, nil, now) end
        end
    end
    X.tells(p, o, now, t)
    if X.holo and not X.quiet then X.holo.frame(p, o, now, t and t.spawn_type == 16 and t or nil, X.me_ring) end
    if X.shields and not X.quiet then X.shields.frame(p, o, now, t, X.on_page()) end
end
function X.view_on()                                     -- which of these pages is open
    local W = I.W()
    if not W or not W.open then return nil end
    return W.tab == 'rings' and (X.view or 'rings') or (W.tab == 'shields' or W.tab == 'kills') and 'shields' or W.tab == 'sets' and 'sets' or nil
end
function X.on_page() local v = X.view_on(); return v == 'shields' or v == 'sets' and I.sets and I.sets.play and 'tour' or false end
function X.gone_names() return X.shields and X.shields.gone_names and X.shields.gone_names() or '' end      -- monsters whose body has dissolved
function X.packet(id, data)
    if X.shields then X.shields.packet(id, data) end
    if X.holo then X.holo.packet(id, data) end
    if id == 0x029 and #data >= 0x1A and u16(data, 0x18) % 32768 == 249 then             -- impossible to gauge: a notorious one
        local m = windower.ffxi.get_mob_by_index(u16(data, 0x16))
        if m and m.name then X.said[m.name] = true; X.who[m.name] = nil end
        return
    end
    if id == 0x00E and #data >= 0x32 and math.floor(data:byte(0x0A + 1) / 16) % 2 == 1 then X.look[u16(data, 0x08)] = data:byte(0x31) end
    if id == 0x00E and #data >= 0x2C and data:byte(0x0A + 1) % 8 >= 4 then X.sub[u16(data, 0x08)] = data:byte(0x2A + 1) % 8
    elseif id == 0x00A or id == 0x00B then X.sub, X.shades, X.list, X.look_t, X.sc_on, X.look, X.sort, X.hits, X.casts, X.high, X.temp, X.rolled = {}, {}, {}, -1, {}, {}, {}, {}, {}, {}, {}, {} end
end
function X.fresh() X.look_t = -1 end

---- the page: the Rings tab
function X.card(key) return key ~= 'none' and card_of((key == 'each' or key == 'random') and 'plain' or key) or nil end
function X.words(key) return key == 'none' and 'No Ring' or key == 'plain' and 'Plain' or key == 'each' and 'One Each' or key == 'random' and 'Random' or key == 'job:auto' and 'My Job' or KEY[key] and KEY[key][2] or 'Plain' end
function X.themes() local l = {{'plain', 'Plain'}, {'each', 'One Each', 'Every monster gets one of its own, always the same one'}}; for _, q in ipairs(THEMES) do l[#l + 1] = {q[1], q[2]} end return l end
local GOLD = {230, 190, 90}
local function zone_name() local z = windower.ffxi.get_info().zone; local r = z and require('resources').zones[z]; return r and (r.en or r.name) or 'This Area' end
-- who gets which: {key, words, what it is}
local SLOTS = {{'normal', 'Monsters', 'Every monster, unless one of the next five says otherwise'}, {'mage', 'Mages', 'Monsters that are white, black and red mages, bards, summoners, scholars and geomancers'},
    {'fight', 'Fighters', 'Monsters of every other job: warriors, thieves, dark knights ...'}, {'nm', 'NMs', 'Notorious monsters'}, {'area', 'This Area', 'Every ordinary monster here'}, {'mob', 'Your Target', 'Only the kind you\'re targeting, monster, NPC or thing. It goes before all the others'},
    {'me', 'You', 'Yourself'}, {'party', 'Your Party', 'And your alliance, trusts and pets'}, {'pc', 'Other Players', 'Everybody who isn\'t in your party'}, {'npc', 'NPCs', 'People and moogles'},
    {'door', 'Doors', 'Doors, gates and hatches: a flat seal on it, and a strip along the floor before it'}, {'thing', 'Things', 'Lamps, chests, ???, home points ...: on the ground, as wide as they are'}}
X.EACH = {normal = 'A different ring for each monster, picked for you. Each one always keeps the same ring', mob = 'A different ring for each one of this kind. Each one always keeps the same ring',
    me = 'A ring picked for you, always the same one', party = 'A ring for each member, trust and pet, picked for you. Your members always keep the same one',
    pc = 'A different ring for each player, picked for you. Each one always keeps the same ring', npc = 'A different ring for each NPC, picked for you. Each one always keeps the same ring',
    door = 'A different seal for each door, picked for you. Each one always keeps the same one', thing = 'A different ring for each thing, picked for you. Each one always keeps the same ring'}
local function slot_get(o, k, name)
    if X.char and (k == 'party' or k == 'pc') then return o.ring_char[X.char] end
    if k == 'normal' then return o.ring_theme end
    if k == 'area' then return o.ring_area[tostring(windower.ffxi.get_info().zone or 0)] end
    if k == 'mob' then return name and o.ring_mob[name:lower()] end
    if k == 'me' then return my_theme(o) end
    return o.ring_by[k]
end
local function slot_set(o, k, name, v)
    if X.char and (k == 'party' or k == 'pc') then o.ring_char[X.char] = v; return end
    if k == 'me' and X.my_name then o.ring_char[X.my_name] = nil end
    if k == 'normal' then o.ring_theme = v or 'plain'
    elseif k == 'area' then o.ring_area[tostring(windower.ffxi.get_info().zone or 0)] = v
    elseif k == 'mob' then if name then o.ring_mob[name:lower()] = v end
    elseif k == 'me' and X.job and o.ring_jobs[X.job] then o.ring_jobs[X.job].theme = v or o.ring_theme      -- (kept for this job)
    else o.ring_by[k] = v end
end
-- the ring whose own settings are open: the one right-clicked, or the one it has now. nil: not one that has any
function X.one_of(o)
    local k = X.one or slot_get(o, X.slot or 'normal', (who('t') or {}).name) or o.ring_theme
    if k == 'same' then k = o.ring_theme end
    if k == 'job:auto' then k = 'job:' .. (X.job or '') end
    return (KEY[k] or k == 'plain') and k or nil
end
-- five pages: the rings, you and what they react to, shields, holograms, and the rest
X.view, X.at = 'rings', {}
local VIEWS = {{'rings', 'Rings', 'Which ring is under whom'}, {'you', 'You And Reactions', 'What your own ring tells you, and what they all do as things happen'}, {'holo', 'Holograms', 'Domes, zones, walls and scans of light'},
    {'more', 'Settings', 'Who has a ring, how big and bright, doors, shadows'}}
local function steps(o, k, d, lo, hi) return function() o[k] = U.clamp(I.step(o[k], d), lo, hi) end end
local function party_names(o)                            -- who's in your party, and whoever has one already
    local l, on = {}, {}
    local function add(n) if n and n ~= '' and n ~= X.my_name and not on[n] then on[n] = true; l[#l + 1] = n end end
    local q = windower.ffxi.get_party() or {}
    for i = 1, 5 do local m = q['p' .. i]; add(m and m.name) end
    local more = {}
    for n in pairs(o.ring_char) do more[#more + 1] = n end
    table.sort(more)
    for _, n in ipairs(more) do add(n) end
    return l
end
local function rings_page(p, A, o, y0)
    local t = who('t')
    local what = t and X.what(t)
    local name = t and what ~= 'me' and what ~= 'party' and what ~= 'pc' and t.name or nil
    local W = I.W()
    if X.slot == 'mob' and not name then X.slot = 'normal' end
    if X.slot ~= 'party' and X.slot ~= 'pc' then X.char = nil end
    ---- 1: who, each with the ring it has
    for i, q in ipairs(SLOTS) do
        local x, y, w = A.L1 + (i - 1) % 6 * 103, y0 + math.floor((i - 1) / 6) * 33, 101
        local id, on, hot = 'own_slot_' .. q[1], X.slot == q[1], p.hover == 'own_slot_' .. q[1]
        local char = X.char; X.char = nil
        local has = slot_get(o, q[1], name)
        X.char = char
        if on or hot then p.fill(x, y, w, 31, on and GOLD or p.bcol) end
        p.fill(x, y, w, 31, hot and p.hov or p.tile, on and 2 or 1)
        p.lab(x + 8, y + 10, A.cut(q[2], 8.5, 90), 8.5, on and GOLD or {240, 240, 245})
        p.lab(x + 8, y + 22, A.cut(q[1] == 'mob' and not name and 'Target One First' or has and X.words(has) or 'As Monsters', 7.5, 90), 7.5, p.soft)
        p.hit(x, y, w, 31, id, function() if q[1] == 'mob' and not name then return end SND(false); X.slot, X.char = q[1], nil; A.changed() end,
            q[1] == 'area' and 'Every ordinary monster in ' .. zone_name() or q[1] == 'mob' and name and 'Every ' .. name .. ', before all the others' or q[3])
    end
    local y = y0 + 69
    ---- 2: for a player: everyone, or one of them
    local S
    for _, q in ipairs(SLOTS) do if q[1] == X.slot then S = q end end
    if X.slot == 'party' or X.slot == 'pc' then
        local l = party_names(o)
        local n = math.min(#l, 6)
        local w = math.floor((616 - n * 4) / (n + 1))
        if n > 0 then
            p.button(A.L1, y, w, 22, 'own_char_', 'Everyone', function() SND(false); X.char = nil; A.changed() end, not X.char, not X.char and GOLD or nil, 'The ring for all of them who have none of their own', 8.5)
            for i = 1, n do
                local c = l[i]
                p.button(A.L1 + i * (w + 4), y, w, 22, 'own_char_' .. c, A.cut(c .. (o.ring_char[c] and ': ' .. X.words(o.ring_char[c]) or ''), 8, w - 8), function() SND(false); X.char = c; A.changed() end, X.char == c, X.char == c and GOLD or o.ring_char[c] and {240, 240, 245} or nil,
                    c .. ' alone' .. (o.ring_char[c] and ' has ' .. X.words(o.ring_char[c]) or ': the same as everyone, until you pick one'), 8)
            end
        else p.lab(A.L1 + 2, y + 11, 'With somebody in your party you can give each character a ring of their own here', 8.5, p.soft) end
        y = y + 27
    end
    ---- 3: which ring
    local cur = slot_get(o, X.slot, name)
    local top, H = y, 57 + 3 * 65 + 22
    p.fill(A.L1, top, 616, 1, p.edge); p.fill(A.L1, top + H - 1, 616, 1, p.edge); p.fill(A.L1, top, 1, H, p.edge); p.fill(A.L1 + 615, top, 1, H, p.edge)
    -- the ones that aren't one ring: a button each
    local quick = {}
    if X.slot ~= 'normal' then quick[1] = {'same', X.char and 'Same As Everyone' or 'Same As Monsters', X.char and 'The ring everyone in this group has' or 'Nothing of their own: the ring under Monsters'} end
    quick[#quick + 1] = {'none', 'No Ring', 'Nothing at all'}
    quick[#quick + 1] = {'plain', 'Plain Line', 'Only a circle, with a mark for where it faces'}
    if X.slot == 'me' then quick[#quick + 1] = {'job:auto', 'My Job\'s', 'The ring of whichever job you\'re on'}
    elseif not X.char then quick[#quick + 1] = {'each', 'One Each', X.EACH[X.slot] or X.EACH.normal} end
    quick[#quick + 1] = {'random', 'Random', 'Another ring each time it\'s shown again, or every few seconds. Pick from which below'}
    local bw = (604 - (#quick - 1) * 4) / #quick
    local function pick(key) slot_set(o, X.slot, name, key ~= 'same' and key or nil); A.changed() end
    for i, q in ipairs(quick) do
        local on = q[1] == 'same' and not cur or q[1] == cur
        p.button(A.L1 + 6 + (i - 1) * (bw + 4), top + 6, bw, 21, 'own_ring_' .. q[1], q[2], function() SND(q[1] == 'same' or q[1] == 'none'); X.one = q[1] == 'plain' and 'plain' or nil; pick(q[1]) end, on, on and GOLD or nil, q[3], 8.5)
    end
    if not X.tab then local q = KEY[cur or o.ring_theme]; X.tab = q and q[3] or 'skill' end
    local cw = (604 - (#X.CATS - 1) * 3) / #X.CATS
    for i, q in ipairs(X.CATS) do p.button(A.L1 + 6 + (i - 1) * (cw + 3), top + 31, cw, 20, 'own_rpage_' .. q[1], q[2], function() SND(false); X.tab = q[1]; A.changed() end, X.tab == q[1], X.tab == q[1] and GOLD or nil, q[3], 7.5) end
    local list = {}
    for _, q in ipairs(THEMES) do if X.tab == 'fav' and o.ring_fav[q[1]] or X.tab == q[3] then list[#list + 1] = q end end
    if X.tab ~= 'skill' and X.tab ~= 'jobs' then table.sort(list, function(a, b) return a[2] < b[2] end) end
    local jobs = X.tab == 'jobs'
    local cols, step, w = jobs and 9 or 7, jobs and 67 or 86, jobs and 63 or 82
    local each = cols * 3
    local pages = math.max(1, math.ceil(#list / each))
    local at = U.clamp(X.at[X.tab] or 1, 1, pages)
    for i = 1, each do
        local q = list[(at - 1) * each + i]
        if not q then break end
        local key = q[1]
        local x, yy = A.L1 + 7 + (i - 1) % cols * step, top + 57 + math.floor((i - 1) / cols) * 65
        local id, on = 'own_ring_' .. key, cur == key
        local hot, there = p.hover == id, files(q)
        -- (the whole card is a picture: as words it would cut the window's background into hundreds of pieces)
        p.icon(x + (w - 48) / 2, yy + 6, 48, card_of(key), hot and p.hov or p.tile, false, {w, 60, on and GOLD or hot and p.bcol or p.edge, p.bg})
        p.lab(x + w / 2, yy + 53, A.cut(q[2], 7.5, w - 4), 7.5, on and GOLD or there and {240, 240, 245} or p.soft, 'c')
        if o.ring_fav[key] then p.fill(x + w - 12, yy + 4, 8, 8, GOLD) end
        p.hit(x, yy, w, 62, id, function() SND(false); X.one = key; pick(key) end,
            not there and q[2] .. ': needs AzureBook\'s pictures' or q[2] .. (q.job and ': ' .. KEY[q.base][2] .. ', with its icon' or '') .. '. Right-click: ' .. (o.ring_fav[key] and 'out of' or 'into') .. ' your Favorites')
        W.alts[id] = function() SND(o.ring_fav[key]); o.ring_fav[key] = not o.ring_fav[key] or nil; A.changed() end
    end
    if #list == 0 then p.lab(A.L1 + 308, top + 140, 'Right-click any ring to keep it here. Random can pick from these alone', 9, p.soft, 'c') end
    if pages > 1 then A.pager(p, A.L1 + 200, top + H - 24, 216, 'own_rat', at, pages, function(n) X.at[X.tab] = n end)
    else p.lab(A.L1 + 308, top + H - 13, 'Point at a ring and it plays under your target, or under you', 8, p.soft, 'c') end
    ---- 4: the one it has: its own settings, or Random's
    y = top + H + 5
    if cur == 'random' then
        A.card(p, A.L1, y, 616, 28 + 23 * 2, 'Random')
        local pool = {{'all', 'All Of Them'}}
        for _, q in ipairs(X.CATS) do pool[#pool + 1] = {q[1], q[2]} end
        A.line(p, A.L1, y + 26, A.WD, {'d', 'Picks From', pool, o.ring_pool, function(v) o.ring_pool = v; X.rolled = {} end, 'For every Random, whoever has it'}, 'This Ring1')
        A.line(p, A.L2, y + 26, A.WD, {'d', 'Another One', {{0, 'Each Time It Shows'}, {10, 'Every 10 Seconds'}, {30, 'Every 30 Seconds'}, {60, 'Every Minute'}}, o.ring_every, function(v) o.ring_every = v end, 'Each Time It Shows: when you target it again'}, 'This Ring2')
        A.line(p, A.L1, y + 49, A.WD, {'b', 'Right Now', 'Roll Again', function() X.rolled = {} end, 'Another one at once'}, 'This Ring3')
        return
    end
    local one = X.one_of(o)
    if cur == 'none' or cur == 'each' or not one then
        A.card(p, A.L1, y, 616, 28 + 23, cur == 'none' and 'No Ring' or 'One Each')
        p.lab(A.L1 + 12, y + 36, cur == 'none' and 'Nothing is drawn under them' or X.EACH[X.slot] or X.EACH.normal, 8.5, p.soft)
        return
    end
    local u = o.ring_one[one] or AS_ALL
    local function put(k, v) o.ring_one[one] = o.ring_one[one] or {size = 100, power = 100, speed = 100, tall = 100}; o.ring_one[one][k] = v end
    local function by(k, d, lo, hi) return function() put(k, U.clamp(I.step(u[k], d), lo, hi)) end end
    A.card(p, A.L1, y, 616, 28 + 23 * 3, 'This Ring: ' .. X.words(one))
    p.lab(A.L1 + 604, y + 13, 'Only for this one ring. For all of them: Settings', 8, p.soft, 'r')
    local plain = one == 'plain'
    local lines = {not plain and {'d', 'Shape', {{'', 'As In Settings', 'Whatever Settings says for all of them'}, {'made', 'As Made', 'A round one lies flat, and rises while something happens'}, {'up', 'Raised', 'It stands up all the time'}, {'flat', 'Flat', 'All of it lies on the ground, whatever happens'}}, u.up or '', function(v) put('up', v ~= '' and v or nil) end, 'Whether it stands up from the ground'} or false,
        {'n', 'Size', u.size .. '%', by('size', -10, 50, 250), by('size', 10, 50, 250)},
        not plain and {'n', 'Brightness', u.power .. '%', by('power', -10, 20, 200), by('power', 10, 20, 200)} or false,
        not plain and {'n', 'Turning Speed', u.speed .. '%', by('speed', -25, 0, 400), by('speed', 25, 0, 400)} or false,
        not plain and {'n', 'Height When Raised', u.tall .. '%', by('tall', -25, 25, 300), by('tall', 25, 25, 300)} or false,
        {'b', 'As It Came', 'Put It Back', function() o.ring_one[one] = nil end, 'Nothing of its own any more'}}
    for i, q in ipairs(lines) do if q then A.line(p, i % 2 == 1 and A.L1 or A.L2, y + 26 + math.floor((i - 1) / 2) * 23, A.WD, q, 'This Ring' .. i) end end
end
local function you_page(p, A, o, y0)
    local c, J = mine(o), X.job or '?'
    A.part(p, A.L1, y0, A.WD, 'You', {
        {'d', 'These Are For', {{'all', 'All Jobs'}, {'job', 'Only ' .. J, 'Your ring and all of this, kept for ' .. J .. ' alone. Your other jobs keep theirs'}}, X.job and o.ring_jobs[J] and 'job' or 'all', function(v)
            if not X.job then return end
            if v == 'job' and not o.ring_jobs[J] then
                local q = {theme = o.ring_by.me or o.ring_theme}
                for k, x in pairs(o.ring_info) do q[k] = x end
                o.ring_jobs[J] = q
            elseif v == 'all' then o.ring_jobs[J] = nil end
        end, 'Your own ring, and what it shows'},
        {'d', 'Job Icon', {{'edge', 'On The Edge', 'Lying on the ground nearest you'}, {'mid', 'In The Middle'}, {'off', 'None'}}, c.icon, function(v) c.icon = v end, 'In your own ring, whichever ring that is'},
        {'n', 'Icon Size', c.isize .. '%', steps(c, 'isize', -10, 50, 250), steps(c, 'isize', 10, 50, 250), 'The sash\'s numbers inside the ring too'},
        {'d', 'Orpheus\'s Sash', {{'worn', 'When You Wear It', 'While you cast an elemental spell with the sash on'}, {'always', 'Every Nuke', 'While you cast any elemental spell, worn or not'}, {'target', 'While Targeting', 'All the time a monster is your target, worn or not: what the sash would give from where you stand'}, {'pick', 'While Picking A Target', 'Only while you choose who a spell goes on, when the game shows its area. Worn or not'}, {'off', 'Off'}}, c.orph, function(v) c.orph = v end, 'How much the sash gives from where you stand. +15% up close, +1% from 13 yalms'},
        {'d', 'Sash Shows As', {{'field', 'A Rising Forcefield', 'It comes up out of your ring with the number on it, and its rim fills up with the bonus'}, {'in', 'Inside The Ring', 'The number is in the ring\'s own band, and turns with it'}, {'round', 'A Gauge Round It', 'And the number in front of you'}, {'both', 'Ring And Gauge'}}, c.olook, function(v) c.olook = v end, 'How the sash\'s number is shown'},
        {'s', c, 'ogear', 'Only If GearSwap Has It', X.sash_file()},
        J == 'GEO' and {'d', 'Cardinal Chant', {{'on', 'While Targeting'}, {'cast', 'While Casting'}, {'off', 'Off'}}, c.chant, function(v) c.chant = v end, 'As a Geomancer: round your target, what your nukes gain from each side of it, and where you stand'}
            or {'s', c, 'elem', 'Element You\'re Casting', 'Takes your job icon\'s place while you cast'},
        J == 'GEO' and {'s', c, 'reach', 'Bubble Reach', 'A thin circle as far as your Indi- and Geo- bubbles reach'} or nil,
    })
    A.part(p, A.L2, y0, A.WD, 'What The Rings React To', {
        {'s', o, 'ring_cast', 'Spells Being Cast', 'It casts Fire IV: its ring is Fire IV\'s own effect until it\'s done. Moves too. You get one while you cast, even without a ring'},
        {'s', o, 'ring_hit', 'Spells And Moves That Land', 'Your spells, weapon skills and abilities burst out of its ring as they land. A weapon skill shows its skillchain'},
        {'s', o, 'ring_aoe', 'Area Spells, On Everyone', 'Hastega, a -ga, or a spell with Accession or Diffusion: it plays on everyone it landed on, even those without a ring'},
        {'s', o, 'ring_sc', 'Skillchains', 'A skillchain closes on it: its ring bursts into that one for 8 seconds, about as long as you can magic burst'},
        {'s', o, 'ring_act', 'Moves Without A Picture', 'Its ring flares up for the ones there are no pictures of'},
        {'s', o, 'ring_low', 'Nearly Dead', 'The ring beats at 25% HP or less'},
    })
end
-- each hologram has its own settings: pick one, and it plays while you change it
local function holo_page(p, A, o, y0)
    local H = X.holo
    local h = H and H.set(o)
    if not h then return end
    local W, WD, L1, L2 = I.W(), A.WD, A.L1, A.L2
    local PICS = RINGS .. 'shield/pick/'
    local pick = H.pick or 'burst'
    H.pick = pick
    A.card(p, L1, y0, WD, 488, 'Holograms')
    for i, q in ipairs(H.LIST) do
        local k, w, hh = q[1], 95, 92
        local x, y, id, on = L1 + 8 + (i - 1) % 3 * 97, y0 + 30 + math.floor((i - 1) / 3) * 95, 'holo_tile_' .. q[1], pick == q[1]
        local hot = p.hover == id
        p.icon(x + (w - 58) / 2, y + 8, 58, PICS .. 'h_' .. k .. '.png', hot and p.hov or p.tile, false, {w, hh, on and GOLD or hot and p.bcol or p.edge, p.bg, x, y})
        p.lab(x + w / 2, y + 79, A.cut(q[2], 7.8, w - 4), 7.8, h[k] and {240, 240, 245} or p.soft, 'c')
        p.fill(x + w - 13, y + 4, 9, 9, h[k] and {70, 200, 95} or p.edge)
        p.hit(x, y, w, hh, id, function() SND(false); H.pick = k; A.changed() end, q[2] .. (h[k] and ': On. ' or ': Off. ') .. q[3] .. '. Right-click: on or off')
        W.alts[id] = function() SND(h[k]); H.pick = k; h[k] = not h[k]; A.changed() end
    end
    local y = y0 + 30 + 3 * 95 + 14
    p.lab(L1 + WD / 2, y, 'Click one: its own settings are beside it,', 9, {240, 240, 245}, 'c')
    p.lab(L1 + WD / 2, y + 16, 'and it plays while you change them', 9, {240, 240, 245}, 'c')
    p.lab(L1 + WD / 2, y + 38, 'On the monster you target, or on you', 8.5, p.soft, 'c')
    p.lab(L1 + WD / 2, y + 54, 'Stoneskin and shadows are under Shields', 8.5, p.soft, 'c')
    local Q, e = nil, h.each[pick]
    for _, q in ipairs(H.LIST) do if q[1] == pick then Q = q end end
    A.card(p, L2, y0, WD, 488, Q[2])
    local yy, n = y0 + 30, 0
    local function line(q, id) n = n + 1; A.line(p, L2, yy, WD, q, 'Hologram' .. (id or 20 + n)); yy = yy + 23 end
    line({'s', h, pick, 'This One Is On', 'Right-clicking its picture does the same'})
    yy = yy + 4
    line({'n', 'Size', e.size .. '%', steps(e, 'size', -10, 50, 200), steps(e, 'size', 10, 50, 200), Q[5]:find('z') and 'Its words. The zone itself is always as big as the danger' or nil})
    line({'n', 'Brightness', e.power .. '%', steps(e, 'power', -10, 20, 100), steps(e, 'power', 10, 20, 100)})
    if Q[5]:find('w') then line({'s', e, 'words', ({burst = 'Words And Icons', zone = 'Words And Icons', low = 'HP As A Number', scan = 'What It\'s Weak To', level = 'Words And The Level'})[pick], ({burst = 'Magic Burst, and the elements', zone = 'Danger or Safe at your feet, and what it is'})[pick]}) end
    if pick == 'burst' then line({'d', 'What It Looks Like', H.BURST_LOOKS, h.burst_as, function(v) h.burst_as = v end, 'Point at one in the list and it plays'}, 7) end
    if pick == 'zone' then
        line({'d', 'For Whom', {{'ours', 'All We\'re Fighting'}, {'target', 'Only Your Target'}}, h.zone_for, function(v) h.zone_for = v end})
        line({'d', 'What The Danger Is', {{'danger', 'Under Danger', 'Its icon and name, what it does to you, who it\'s aimed at, and who\'s doing it'}, {'both', 'Danger And Safe'}, {'off', 'Just The Word'}}, h.note, function(v) h.note = v end, 'Under the word at your feet: which move or spell it is, and what it does'})
    end
    if pick == 'tp' then line({'d', 'It Shows', {{'fight', 'With Weapon Out'}, {'always', 'Always'}}, h.tp_when, function(v) h.tp_when = v end}) end
    if pick == 'low' then line({'n', 'Low HP At', h.low_at .. '%', steps(h, 'low_at', -5, 10, 75), steps(h, 'low_at', 5, 10, 75)}) end
    -- its colors
    local function swatch(field, words)
        local sw = {{'own', 'Its Own', {150, 150, 160}, {90, 90, 100}}}
        for _, q in ipairs(X.shields and X.shields.COLORS or {}) do if q[1] ~= 'elem' then sw[#sw + 1] = q end end
        local now_ = 'Its Own'
        for _, q in ipairs(sw) do if q[1] == e[field] then now_ = q[2] end end
        yy = yy + 6
        p.lab(L2 + 12, yy + 7, words .. ': ' .. now_, 8.5, p.soft); yy = yy + 17
        local each = 285 / #sw
        for i, q in ipairs(sw) do
            local xx, id, on = L2 + 10 + (i - 1) * each, 'holo_' .. field .. '_' .. q[1], e[field] == q[1]
            p.fill(xx, yy, each - 1.25, 20, on and {255, 255, 255} or p.hover == id and GOLD or p.edge)
            for j = 1, #q - 2 do p.fill(xx + 2, yy + 2 + (j - 1) * 16 / (#q - 2), each - 5.25, 16 / (#q - 2), q[2 + j]) end
            p.hit(xx, yy, each - 0.75, 20, id, function() SND(false); e[field] = q[1]; A.changed() end, q[1] == 'own' and 'As it came' or q[2])
        end
        yy = yy + 26
    end
    if pick == 'zone' then swatch('color', 'Color Of Danger'); swatch('safe', 'Color Of Safe') else swatch('color', 'Color') end
    yy = yy + 6
    line({'b', 'Size And Brightness', 'The Same For All', function() for _, v in pairs(h.each) do v.size, v.power = e.size, e.power end A.changed() end, 'The other holograms get these two as well'})
    line({'b', 'As It Came', 'Put It Back', function() h.each[pick] = {size = 100, power = 100, words = true, color = 'own', safe = 'own'}; A.changed() end, 'This one as it was when you got it'})
end
local function more_page(p, A, o, y0)
    A.part(p, A.L1, y0, A.WD, 'All Rings', {
        {'d', 'Which Monsters', {{'target', 'Your Target'}, {'ours', 'All We\'re Fighting', 'Any claimed by you or your party, or fighting one of you'}, {'all', 'Every Monster Near'}, {'off', 'Nobody: Rings Off'}}, o.rings, function(v) o.rings = v; X.fresh() end, 'As wide as the monster is: small under a rabbit, huge under a wyrm'},
        {'d', 'Always Shown For', {{'target', 'Nobody Else', 'Players, NPCs, doors and things have one while you target them'}, {'me', 'You'}, {'party', 'You And Your Party'}, {'players', 'Every Player Near'}, {'every', 'Everyone And Everything'}}, o.ring_others, function(v) o.ring_others = v; X.fresh() end, 'Players, NPCs, doors and things have one while you target them. Who has one all the time'},
        {'d', 'Shape', {{'made', 'As Made', 'The round ones lie flat, and rise while something is cast, done or closes on it'}, {'up', 'All Raised', 'The round ones too, all the time: Hastega\'s clocks stand all round it'}, {'flat', 'All Flat', 'Nothing stands up: all of it lies on the ground'}}, o.ring_up, function(v) o.ring_up = v end, 'Whether they rise from the ground. One ring can have its own: Rings, This Ring'},
        {'d', 'Thin Line Round It', LINES, o.ring_line, function(v) o.ring_line = v end, 'Its color', 2},
        {'n', 'Size', o.ring_size .. '%', steps(o, 'ring_size', -10, 50, 250), steps(o, 'ring_size', 10, 50, 250), '100%: as wide as whoever it\'s under'},
        {'n', 'Brightness', o.ring_power .. '%', steps(o, 'ring_power', -10, 20, 200), steps(o, 'ring_power', 10, 20, 200)},
        {'n', 'Turning Speed', o.ring_speed .. '%', steps(o, 'ring_speed', -25, 0, 400), steps(o, 'ring_speed', 25, 0, 400), '0%: they don\'t turn'},
        {'n', 'Height When Raised', o.ring_tall .. '%', steps(o, 'ring_tall', -25, 25, 300), steps(o, 'ring_tall', 25, 25, 300), 'Fire, water, wind ... round its edge'},
    })
    A.part(p, A.L1, y0 + 230, A.WD, 'With Several Games Open', {
        {'d', 'Effects Show In', {{'focus', 'Only In Focus', 'Rings, shields, holograms, hit effects and moments are off in any game window you\'re not in, and in all of them while you\'re in another program'}, {'last', 'Last Game Played', 'The same, but they stay on in the game you were last in while you\'re in another program'}, {'holo', 'Focus: Holograms', 'Only shields, holograms and the sash\'s forcefield go off'}, {'all', 'Every Game Window'}}, o.ring_where, function(v) o.ring_where = v end, 'For this character\'s window'},
    })
    A.part(p, A.L2, y0, A.WD, 'Doors', {
        {'d', 'Ring On Doors', {{'both', 'Seal And Floor'}, {'on', 'Seal On The Door'}, {'floor', 'Along The Floor'}}, o.ring_door, function(v) o.ring_door = v end, 'A round seal lying on the door, a strip across the floor before it as wide as the door, or both'},
        {'s', o, 'ring_dline', 'A Line Round The Seal', 'A circle round the effect on the door'},
    })
    A.part(p, A.L2, y0 + 92, A.WD, 'Hidden Monsters', {
        {'s', o, 'shade', 'A Shadow Under Them', 'Where a yovra waits in the sky, an hpemde or a phuabo under the water, an antlion in the sand', nil, X.fresh},
        {'s', o, 'shade_line', 'A Red Line Round It'},
        {'n', 'How Dark', o.shade_dark .. '%', steps(o, 'shade_dark', -10, 10, 100), steps(o, 'shade_dark', 10, 10, 100)},
        {'n', 'How Far Away', o.shade_range .. ' yalms', steps(o, 'shade_range', -10, 10, 50), steps(o, 'shade_range', 10, 10, 50)},
    })
    A.part(p, A.L2, y0 + 230, A.WD, 'Uneven Ground', {
        {'d', 'Hidden Ring Parts', {{'hide', 'Hidden'}, {'faint', 'Show Faintly'}, {'full', 'Show Fully'}}, o.ring_thru, function(v) o.ring_thru = v end, 'What a body, a wall or rising ground covers of a ring. Shown, it\'s drawn over them, so it\'s over whoever stands in it too'},
    })
end
function X.page(p, A)
    local o = set()
    X.slot = X.slot or 'normal'
    X.my_name = X.my_name or (windower.ffxi.get_player() or {}).name
    local W = I.W()
    W.alts = {}                                          -- right-clicks: what each does
    local tab = W.tab ~= 'rings' and W.tab or nil        -- (shields, kills and sets have tabs of their own)
    local bw = (616 - 4 * (#VIEWS - 1)) / #VIEWS
    for i, q in ipairs(tab and {} or VIEWS) do
        local on = X.view == q[1]
        p.button(A.L1 + (i - 1) * (bw + 4), 67, bw, 22, 'own_view_' .. q[1], q[2], function() SND(false); X.view = q[1]; A.changed() end, on, on and GOLD or nil, q[3], 8)
    end
    -- < 2 of 8 >, and the mouse wheel does it too
    function A.pager(p, x, y, w, id, at, pages, go)
        local function to(n) go((at - 1 + n) % pages + 1); W.dirty = true end
        p.button(x, y, 44, 19, id .. '-', '<', function() SND(false); to(-1) end, false, nil, 'The mouse wheel does the same', 9)
        p.lab(x + w / 2, y + 10, at .. ' of ' .. pages, 8.5, {240, 240, 245}, 'c')
        p.button(x + w - 44, y, 44, 19, id .. '+', '>', function() SND(false); to(1) end, false, nil, 'The mouse wheel does the same', 9)
        W.wheel = to
    end
    local y0 = 96
    if tab == 'sets' then if I.sets then I.sets.playing = X.shields and X.shields.playing; I.sets.page(p, A, 70, {gold = GOLD, snd = SND, h = 514}) end return end
    if tab then if X.shields then X.shields.page(p, A, 70, tab == 'kills', 514) end return end
    if X.view == 'shields' and X.shields then X.shields.page(p, A, y0)
    elseif X.view == 'you' then you_page(p, A, o, y0)
    elseif X.view == 'holo' then holo_page(p, A, o, y0)
    elseif X.view == 'sets' and I.sets then I.sets.page(p, A, y0, {gold = GOLD, snd = SND})
    elseif X.view == 'more' then more_page(p, A, o, y0)
    else rings_page(p, A, o, y0) end
end
-- each frame's rings are handed to the helper together, once they're all there
do
    local frame = X.frame
    -- (Dec 28) a list is open: what's under the mouse is tried on for as long as it's there, and put back after each frame
    local LISTS = {['All Rings1'] = 'rings', ['All Rings2'] = 'ring_others', ['All Rings3'] = 'ring_up', ['All Rings4'] = 'ring_line', ['Doors1'] = 'ring_door', ['Uneven Ground1'] = 'ring_thru'}
    local function try_on()
        local view, W = X.view_on(), I.W()
        local d = view and W.drop
        local q = d and d.list and d.list[tonumber((W.hover or ''):match('^drop_(%d+)$') or 0)]
        if not q then return end
        local o = set()
        local t, k, v = o, LISTS[d.name], q[1]
        if d.name == 'You2' or d.name == 'You5' then t, k = mine(o), d.name == 'You2' and 'icon' or 'olook'
        elseif d.name == 'This Ring1' then
            k = X.one_of(o)
            if not k then return end
            t = o.ring_one
            v = {}
            for a, b in pairs(t[k] or AS_ALL) do v[a] = b end
            v.up = q[1] ~= '' and q[1] or nil
        end
        if not k then return end
        local was = t[k]
        t[k] = v
        return function() t[k] = was end
    end
    local function all(now)
        frame(now)
        if X.dll and X.on then X.dll.done(({faint = 0.35, hide = 0, full = 1})[set().ring_thru] or 0) end
    end
    function X.frame(now)
        local back = try_on()
        local ok, why = pcall(all, now)
        if back then back() end
        if not ok then error(why, 0) end
    end
end
function X.sash_file()
    local p = windower.ffxi.get_player() or {}
    local has, file = ORPH.in_gear(p.name, p.main_job, os.clock())
    return has and file .. ' has the sash, so it shows' or has == false and file .. ' doesn\'t have the sash, so it stays hidden on this job' or 'No GearSwap file found for this job, so it stays hidden'
end
function X.sash_say(o, words)                            -- //libra ring sash: what it goes by | ok (after a game update) | <spell>: in or out
    if words == 'ok' then ORPH.ok(); msg('The magic menu is read again for the sash. If it shows for the wrong spells, tell @Draylo on Discord: the game moved it.'); return end
    if words == '' then
        msg(X.sash_file() .. '.')
        local l = ORPH.last
        if l then msg('Last picked for: ' .. (l.spell and l.spell.en .. (works(l.spell) and ' (the sash works on it)' or ' (the sash does nothing for it)') or l.spell == false and 'not a spell' or 'not known') .. ', from ' .. tostring(l.from) .. '.') end
        return
    end
    for id, sp in pairs(require('resources').spells) do
        if type(sp) == 'table' and (sp.en or ''):lower():gsub('[^%w]', '') == words:gsub('[^%w]', '') then
            o.ring_sash = type(o.ring_sash) == 'table' and o.ring_sash or {}
            local now_on = not works(sp)
            o.ring_sash[tostring(sp.id or id)] = now_on
            msg(sp.en .. (now_on and ': the sash shows for it now.' or ': the sash doesn\'t show for it any more.')); return
        end
    end
    msg('No spell called "' .. words .. '".')
end
function X.command(args)                                 -- //libra ring ... and //libra shadow ...
    local o = set()
    local what, a, b = args[1], (args[2] or ''):lower(), (args[3] or ''):lower()
    if what == 'sound' and X.shields and X.shields.sound then X.shields.sound(o, args, msg, I.save) return true end
    if what == 'shield' then if X.shields then X.shields.command(o, args, msg, I.save) end return true end
    if what == 'ring' then
        if a == 'sash' then X.sash_say(o, table.concat(args, ' ', 3):lower()); I.save(); return true end
        if a == 'window' then
            if b == 'all' or b == 'holo' or b == 'focus' or b == 'last' then o.ring_where = b; I.save() end
            msg('Effects show in: ' .. ({all = 'every game window', holo = 'every window, holograms only in the one in focus', focus = 'only the game window in focus', last = 'only the game you were last in'})[o.ring_where] .. '. //libra ring window focus | last | holo | all'); return true
        end
        if a == 'target' or a == 'ours' or a == 'all' or a == 'off' then o.rings = a
        elseif a == 'on' then o.rings = 'target'
        elseif a == 'door' and (b == 'both' or b == 'on' or b == 'floor') then o.ring_door = b
        elseif a == 'doorline' then o.ring_dline = not o.ring_dline
        elseif a == 'raised' and (b == 'all' or b == 'made' or b == 'flat' or b == '') then o.ring_up = b == 'flat' and 'flat' or b == 'made' and 'made' or 'up'
        elseif a == 'size' and tonumber(b) then o.ring_size = U.clamp(U.round(tonumber(b)), 50, 250)
        elseif a ~= '' then
            local want = (table.concat(args, ' ', 2)):lower():gsub('[^%w]', '')
            local hit = want == 'plain' and 'plain' or want == 'oneeach' and 'each' or want == 'random' and 'random'
            local slot = 'normal'
            for _, k in ipairs({'mages', 'fighters', 'nms', 'area', 'this', 'me', 'party', 'players', 'npcs', 'doors', 'things'}) do if a == k then slot = ({mages = 'mage', fighters = 'fight', nms = 'nm', area = 'area', this = 'mob', me = 'me', party = 'party', players = 'pc', npcs = 'npc', doors = 'door', things = 'thing'})[k]; want = (table.concat(args, ' ', 3)):lower():gsub('[^%w]', '') end end
            hit = hit or (want == 'none' or want == 'noring') and 'none' or want == 'plain' and 'plain' or want == 'oneeach' and 'each' or want == 'random' and 'random' or slot ~= 'normal' and (want == 'normal' or want == '') and 'same'
            if slot == 'me' and (want == 'job' or want == 'myjob') then hit = 'job:auto' end
            for _, q in ipairs(THEMES) do if q[2]:lower():gsub('[^%w]', '') == want then hit = q[1] end end
            if not hit then msg('No ring theme called "' .. table.concat(args, ' ', 2) .. '". They\'re all in //libra setup, Rings.'); return end
            local t = who('t')
            local w = t and X.what(t)
            if slot == 'mob' and (not t or w == 'me' or w == 'party' or w == 'pc') then msg('Target it first.'); return end
            slot_set(o, slot, t and t.name, hit ~= 'same' and hit or nil)
            I.save()
            if slot ~= 'normal' then msg('Rings for ' .. ({mage = 'mages', fight = 'fighters', nm = 'NMs', area = 'this area', mob = t and t.name or '', me = 'you', party = 'your party', pc = 'other players', npc = 'NPCs', door = 'doors', thing = 'things'})[slot] .. ': ' .. (hit == 'same' and 'as normal' or X.words(hit)) .. '.'); return end
        end
        msg('Rings: ' .. ({target = 'under your target', ours = 'under all we\'re fighting', all = 'under every monster near', off = 'off'})[o.rings] .. ', ' .. X.words(o.ring_theme) .. ', ' .. o.ring_size .. '%. //libra ring target | ours | all | off | size <percent> | raised all, made, flat | door both, on, floor | doorline | <theme>. For some of them: //libra ring mages | fighters | nms | area | this | me | party | players | npcs | doors | things <theme, none or normal>.')
    else
        if a == 'on' or a == 'off' then o.shade = a == 'on'
        elseif a == 'dark' and tonumber(b) then o.shade_dark = U.clamp(U.round(tonumber(b)), 10, 100)
        elseif a == 'line' then o.shade_line = b ~= 'off'
        elseif a == 'air' or a == 'ground' or a == 'none' or a == 'auto' then
            local m = who('t')
            local model = m and m.spawn_type == 16 and model_of(m)
            if not model then msg('Target that kind of monster first.'); return end
            o.shade_kind[model] = a ~= 'auto' and a or nil
            msg(m.name .. ': ' .. ({air = 'waits in the air, so it gets a shadow', ground = 'waits under the ground, so it gets a shadow', none = 'no shadow', auto = 'as its model says'})[a] .. '.')
        elseif a == '' then o.shade = not o.shade end
        X.fresh()
        msg('Shadows under hidden monsters: ' .. (o.shade and 'on' or 'off') .. ', ' .. o.shade_dark .. '% dark. //libra shadow on | off | dark <percent> | line on|off, or with one targeted: air | ground | none | auto.')
    end
    I.save()
end
X.set = set
function X.mouse(...) return X.shields and X.shields.mouse and X.shields.mouse(...) or false end
function X.grabbed() return X.shields and X.shields.grab ~= nil end
return X

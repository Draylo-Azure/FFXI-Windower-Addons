-- afhelmets.lua: random Artifact / Relic / Empyrean helmet job icons for XivParty.
-- Added by Draylo. Each zone, every party member's job icon becomes a
-- random one of that job's three AF helmets, pulled from your own game files by
-- icon_extractor.lua (Rubenator, BSD) and cached in assets/jobIcons/af/<item id>.bmp.
-- If a helmet can't be pulled, the normal XivParty icon is used.
-- To turn it off: //lua unload xivparty, delete afhelmets.lua, then //lua load xivparty.

local res = require('resources')
local ok_ext, icon_extractor = pcall(require, 'icon_extractor')

local afhelmets = {}
local REL = 'assets/jobIcons/af/'                 -- XivParty image paths are relative
local DIR = windower.addon_path .. REL

local AF_HEADS = {
    WAR={"Fighter's Mask","Warrior's Mask","Ravager's Mask"},
    MNK={"Temple Crown","Melee Crown","Tantra Crown"},
    WHM={"Healer's Cap","Cleric's Cap","Orison Cap"},
    BLM={"Wizard's Petasos","Sorcerer's Petas.","Goetia Petasos"},
    RDM={"Warlock's Chapeau","Duelist's Chapeau","Estq. Chappel"},
    THF={"Rogue's Bonnet","Assassin's Bonnet","Raider's Bonnet"},
    PLD={"Gallant Coronet","Valor Coronet","Creed Armet"},
    DRK={"Chaos Burgeonet","Abyss Burgeonet","Bale Burgeonet"},
    BST={"Beast Helm","Monster Helm","Ferine Cabasset"},
    BRD={"Choral Roundlet","Bard's Roundlet","Aoidos' Calot"},
    RNG={"Hunter's Beret","Scout's Beret","Sylvan Gapette"},
    SAM={"Myochin Kabuto","Saotome Kabuto","Unkai Kabuto"},
    NIN={"Ninja Hatsuburi","Koga Hatsuburi","Iga Zukin"},
    DRG={"Drachen Armet","Wyrm Armet","Lancer's Mezail"},
    SMN={"Evoker's Horn","Summoner's Horn","Caller's Horn"},
    BLU={"Magus Keffiyeh","Mirage Keffiyeh","Mavi Kavuk"},
    COR={"Corsair's Tricorne","Comm. Tricorne","Navarch's Tricorne"},
    PUP={"Puppetry Taj +1","Pantin Taj","Cirque Cappello"},
    DNC={"Dancer's Tiara","Etoile Tiara","Charis Tiara"},
    SCH={"Scholar's M.board","Argute M.board","Savant's Bonnet"},
    GEO={"Geomancy Galero","Bagua Galero","Azimuth Hood"},
    RUN={"Runeist Bandeau","Futhark Bandeau","Erilaz Galea"},
}

local head_ids = nil        -- JOB -> {item ids}
local chosen = {}           -- player name .. JOB -> { path } or { t = time of last failed try }, for this zone
local failed = {}           -- item id -> number of failed extraction attempts this zone

math.randomseed(os.time() + math.floor(os.clock() * 1000))

local function find_head_ids()
    head_ids = {}
    local want = {}
    for job, names in pairs(AF_HEADS) do
        for _, n in ipairs(names) do want[n:lower()] = job end
    end
    local seen = {}
    for id, item in pairs(res.items) do
        local n = type(item) == 'table' and item.en and item.en:lower()
        local job = n and want[n]
        if job and not seen[n] then
            seen[n] = true
            head_ids[job] = head_ids[job] or {}
            table.insert(head_ids[job], id)
        end
    end
end

local function extract(id, path)
    if not ok_ext or not icon_extractor.item_by_id_sync then return false end
    if not windower.dir_exists(DIR:sub(1, -2)) then windower.create_dir(DIR:sub(1, -2)) end
    -- write to this character's own temp file, then rename, so several windows never clash
    local me = windower.ffxi.get_player()
    local tmp = DIR .. 'tmp_' .. ((me and me.name or 'x'):lower()) .. '_' .. id .. '.bmp'
    os.remove(tmp)
    local ok = pcall(icon_extractor.item_by_id_sync, id, tmp)
    if not ok or not windower.file_exists(tmp) then os.remove(tmp); return false end
    if not os.rename(tmp, path) then os.remove(tmp) end
    return windower.file_exists(path)
end

local RETRY_SEC = 3          -- wait before trying again when no helmet could be shown
local MAX_TRIES = 3         -- extraction attempts per helmet before giving up on it (until next zone)

local function cached(ids)
    local have = {}
    for _, id in ipairs(ids) do
        if windower.file_exists(DIR .. id .. '.bmp') then table.insert(have, id) end
    end
    return have
end

-- Returns a helmet icon path for this player's job, or nil to use the normal icon.
-- Prefers helmets already saved on disk, so a reload shows helmets straight away.
-- If nothing could be shown, it tries again after a few seconds instead of waiting for a zone.
function afhelmets.path(player_name, job)
    if not job then return nil end
    local JOB = tostring(job):upper()
    if not AF_HEADS[JOB] then return nil end
    local key = tostring(player_name or '') .. JOB

    local c = chosen[key]
    if c and c.path then return c.path end
    if c and os.time() - c.t < RETRY_SEC then return nil end

    if not head_ids then pcall(find_head_ids) end
    local ids = head_ids and head_ids[JOB]
    if not ids or #ids == 0 then chosen[key] = { t = os.time() }; return nil end

    -- 1) a random helmet that is already saved
    local have = cached(ids)
    if #have > 0 then
        local id = have[math.random(#have)]
        chosen[key] = { path = REL .. id .. '.bmp' }
        return chosen[key].path
    end

    -- 2) nothing saved yet: pull one from the game files
    local id = ids[math.random(#ids)]
    if (failed[id] or 0) < MAX_TRIES and extract(id, DIR .. id .. '.bmp') then
        chosen[key] = { path = REL .. id .. '.bmp' }
        return chosen[key].path
    end
    failed[id] = (failed[id] or 0) + 1
    chosen[key] = { t = os.time() }
    return nil
end

function afhelmets.reroll() chosen = {}; failed = {} end

-- new helmets every zone
windower.register_event('zone change', function() chosen = {}; failed = {} end)

-- clean up this character's leftover temp files
pcall(function()
    local me = windower.ffxi.get_player()
    if not me or not windower.get_dir then return end
    local tag = 'tmp_' .. me.name:lower() .. '_'
    for _, f in ipairs(windower.get_dir(DIR) or {}) do
        if f:sub(1, #tag) == tag then os.remove(DIR .. f) end
    end
end)

return afhelmets

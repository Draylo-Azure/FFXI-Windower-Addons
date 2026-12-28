-- PeculiarFoes: Copyright (c) 2026, Draylo. All rights reserved.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
_addon.name     = 'PeculiarFoes'
_addon.author   = 'Draylo'
_addon.version  = '1.0.3.2'
_addon.commands = {'peculiarfoes', 'pfoes'}
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off peculiarfoes: Windower draws them)
require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)

--[[
  Peculiar Foes helper (Records of Eminence > Other > RoE Quests 4).

  - A panel with all 15 foes. Click one: its RoE objective is set on this character
    and on every other character running the addon, and the tracker points the way.
  - The tracker shows the zone, the quickest way there, and an arrow with the distance
    to the Peculiar Footprints. The arrow turns with your character.
  - When an objective completes, each character sets its own next one by itself.
  - Drag the panel anywhere. Click the title to fold the list away.
  - Party: every character running the addon shows its progress (one pip per foe) on each window.
    A name glows gold for a moment when that character finishes one.
  - If your Records of Eminence list is full, the panel lists your objectives so you can pick one to
    remove (click it twice); then the foe is set.

  The objective IDs aren't published, so the addon learns them: the first time, set any
  one Peculiar Foes objective yourself in the RoE menu. Each other ID is checked the first
  time it is set; if the game reports a different objective, it is removed again at once.

  Commands (//pfoes)
    //pfoes              show or hide the panel
    //pfoes set <1-15>   set that objective on every character and track it
    //pfoes next         set the next one not done yet
    //pfoes track <1-15> only point the tracker (sets nothing)
    //pfoes done <1-15>  / undone <1-15>   fix the done marks by hand
    //pfoes demo         play the kill celebration, chime and pip pulse on the tracked foe (for checking / videos)
    //pfoes anon         invented names in the party view, for screenshots and videos (this window only)
    //pfoes scan         read what's done from your Records of Eminence (it also does this by itself)
    //pfoes reset        clear all done marks (new month)
    //pfoes auto on|off  set the next objective by itself after a completion (default on)
    //pfoes sync [off]   share this panel's position, size and open sections with every character (same as the Sync button)
    //pfoes link party|view|all   who counts as "with you": your in-game party (default), party list only, or every window
    //pfoes picture | map | party on|off   show or hide the foe's picture, the map and arrow, the party list
    //pfoes simple on|off   just the title bar: the next foe is still set by itself and your party still links
    //pfoes size <0.5-2> panel size (or hold Ctrl and scroll over it)
    //pfoes ids          show what the addon knows about the objective IDs
]]

require('pack')
local texts   = require('texts')
local images  = require('images')
local res     = require('resources')
local packets = require('packets')

local PATH = windower.addon_path
local DATA = PATH .. 'data/'

----------------------------------------------------------------------------- foes
-- Positions of the Peculiar Footprints from LandSandBoat's NPC data (server x, height, z);
-- stored here as Windower x/y (ground) and z (height). npc = the footprints' entity ID.
local FOES = {
    {r = 'I',    foe = 'Awoken Hildesvini',   zone = 'Wajaom Woodlands',      grid = 'H-13',
     x = -80.69,  y = -638.19,  z = -8.00,   npc = 16986625,
     route = 'Unity warp (lv 135) to Wajaom Woodlands.'},
    {r = 'II',   foe = 'Awoken Mokkuralfi',   zone = 'Mount Zhayolm',         grid = 'I-10',
     x = 333.86,  y = -361.50,  z = -14.50,  npc = 17027520,
     route = 'Voidwatch warp to Mount Zhayolm. Or Home Point #2 Aht Urhgan Whitegate, Runic Portal to Halvung, then run to I-10.'},
    {r = 'III',  foe = 'Awoken Vampyr Jarl',  zone = 'Caedarva Mire',         grid = 'I-6, Hediva Isle',
     x = 784.87,  y = 647.17,   z = -12.25,  npc = 17101296,
     route = 'Unity warp (lv 135) to Caedarva Mire. No Unity: Nyzul Isle Staging Point, NE teleporter (H-8), then the east teleporter, exit to Caedarva Mire.'},
    {r = 'IV',   foe = 'Awoken Gorgimera',    zone = 'Beaucedine Glacier',    grid = 'K-6',
     x = 401.27,  y = 279.15,   z = 0.00,    npc = 17232180,
     route = "Home Point to Fei'Yin, cast Escape. Or Unity warp (lv 128) to Fei'Yin and run back out."},
    {r = 'V',    foe = 'Awoken Ariri Samariri', zone = 'Palborough Mines',    grid = 'G-10, map 3',
     x = 24.00,   y = -106.00,  z = -31.51,  npc = 17363324,
     route = 'Home Point #1 Palborough Mines.'},
    {r = 'VI',   foe = 'Awoken Hrungnir',     zone = 'Aydeewa Subterrane',    grid = 'E-7, map 2',
     x = -211.00, y = 96.00,    z = 8.50,    npc = 17056373,
     route = 'Survival Guide to Aydeewa Subterrane.'},
    {r = 'VII',  foe = 'Awoken Morbol Emperor', zone = 'Arrapago Reef',       grid = 'H-6, map 3',
     x = -391.00, y = 330.00,   z = -3.70,   npc = 16998902,
     route = 'Survival Guide to Caedarva Mire (Arrapago Islands), run east into Arrapago Reef.'},
    {r = 'VIII', foe = 'Awoken Stoorworm',    zone = 'Reisenjima',            grid = 'Ethereal Ingress #9',
     x = -584.50, y = -1051.55, z = -417.40, npc = 17969882,
     route = 'Dimensional Ring to Reisenjima, then Ethereal Ingress #9. No #9: Ingress #5 and walk south in the river along column J.'},
    {r = 'IX',   foe = 'Awoken Dendainsonne', zone = 'Western Altepa Desert', grid = 'I-6',
     x = -19.00,  y = 170.00,   z = 0.60,    npc = 17289721,
     route = 'Unity warp (lv 125) to Western Altepa Desert; the footprints are northwest of the zone-in.'},
    {r = 'X',    foe = 'Awoken Freke',        zone = 'Batallia Downs',        grid = 'J-7',
     x = 233.00,  y = 76.00,    z = 7.93,    npc = 17207798,
     route = 'Home Point Upper Jeuno #1, zone into Batallia Downs; on the road toward the middle of J-7.'},
    {r = 'XI',   foe = 'Awoken Tanngrisnir',  zone = 'Qufim Island',          grid = 'G-8',
     x = -190.72, y = 45.15,    z = -19.69,  npc = 17293681,
     route = 'Home Point to Qufim Island.'},
    {r = 'XII',  foe = 'Awoken Nihhus',       zone = 'Kamihr Drifts',         grid = 'F-8',
     x = -268.59, y = 67.50,    z = 20.05,   npc = 17871168,
     route = "Home Point Ra'Kaznar Inner Court, cast Escape. Or the Waypoint to Outer Ra'Kaznar and walk out the door."},
    {r = 'XIII', foe = 'Awoken Hakenmann',    zone = 'Rala Waterways',        grid = 'N-5',
     x = 307.00,  y = 107.00,   z = -5.77,   npc = 17834194,
     route = 'Home Point #1 Eastern Adoulin, enter Rala Waterways at F-7.'},
    {r = 'XIV',  foe = 'Awoken Andhrimnir',   zone = 'Newton Movalpolos',     grid = 'L-9',
     x = 350.40,  y = -48.35,   z = 26.00,   npc = 16826575,
     route = 'Home Point #1 Newton Movalpolos, short walk.'},
    {r = 'XV',   foe = 'Angantyr, Hjorvarth, Hrani', zone = 'Xarcabard',      grid = 'D-8',
     x = -424.15, y = -14.61,   z = -44.11,  npc = 17236256,
     route = 'Home Point Castle Zvahl Keep, cast Escape. Or Survival Guide to Castle Zvahl Baileys and run back. All three must die.'},
}
-- objective IDs: Peculiar Foes V is 3793 (seen in game 2026-12-08), so I = 3789 ... XV = 3803.
-- Each one is still checked against the game's own message the first time it is set.
local KNOWN_BASE = 3789
-- each foe's monster family, for its picture in foes/<Family>/00-09.png (idle animation, rendered by Draylo)
-- each foe's own Awoken model, rendered from the game's files: foes/Awoken_<roman>/{idl,atk,ded}_NN.png
local FAMILY = {}
for i, f in ipairs(FOES) do FAMILY[i] = 'Awoken_' .. f.r end
-- "Getting there" as short steps: plain lines are numbered steps, "or ..." is another way, "! ..." a note
local STEPS = {
    {'Unity warp (lv 135) to Wajaom Woodlands'},
    {'Voidwatch warp to Mount Zhayolm', 'or HP #2 Aht Urhgan, Runic Portal to Halvung'},
    {'Unity warp (lv 135) to Caedarva Mire', 'or Nyzul Isle: NE teleporter (H-8), then east'},
    {"HP to Fei'Yin", 'Cast Escape', "or Unity warp (lv 128) to Fei'Yin, run out"},
    {'HP #1 Palborough Mines'},
    {'Survival Guide to Aydeewa Subterrane'},
    {'Survival Guide to Caedarva Mire (Arrapago)', 'Run east into Arrapago Reef'},
    {'Dimensional Ring to Reisenjima', 'Ethereal Ingress #9', 'or Ingress #5, then south in the river (J)'},
    {'Unity warp (lv 125) to W. Altepa Desert', 'Head northwest of the zone-in'},
    {'HP #1 Upper Jeuno', 'Zone into Batallia Downs', 'Follow the road to the middle of J-7'},
    {'HP to Qufim Island'},
    {"HP Ra'Kaznar Inner Court", 'Cast Escape', "or Waypoint to Outer Ra'Kaznar, out the door"},
    {'HP #1 Eastern Adoulin', 'Enter Rala Waterways at F-7'},
    {'HP #1 Newton Movalpolos', 'Short walk to L-9'},
    {'HP Castle Zvahl Keep', 'Cast Escape', 'or Survival Guide to Zvahl Baileys, run back', '! All three must be defeated'},
}
local BY_ROMAN = {}
for i, f in ipairs(FOES) do f.n = i; f.fam = FAMILY[i]; BY_ROMAN[f.r] = i end

-- first run after an update: unpack foes_pack*.bin (all the foe pictures in a few files) into foes/.
-- With several game windows open, only the window that renames the pack first unpacks it.
for _, packname in ipairs({'foes_pack.bin', 'foes_pack1.bin', 'foes_pack2.bin', 'foes_pack3.bin', 'foes_pack4.bin'}) do
    local pack = PATH .. packname
    local mine = pack .. '.' .. tostring(math.random(1, 1e9))
    if windower.file_exists(pack) and os.rename(pack, mine) then
        local f = io.open(mine, 'rb')
        if f then
            local data = f:read('*a'); f:close()
            local i, made = 1, {}
            while i + 6 <= #data do
                local a, b = data:byte(i, i + 1); local nl = a + b * 256
                local name = data:sub(i + 2, i + 1 + nl); i = i + 2 + nl
                local c1, c2, c3, c4 = data:byte(i, i + 3); local dl = c1 + c2 * 256 + c3 * 65536 + c4 * 16777216
                local body = data:sub(i + 4, i + 3 + dl); i = i + 4 + dl
                local dir = name:match('^(.*)/[^/]+$')
                if dir and not made[dir] then windower.create_dir(PATH .. dir); made[dir] = true end
                local o = io.open(PATH .. name, 'wb')
                if o then o:write(body); o:close() end
            end
        end
        os.remove(mine)
    end
end

-- objective names, for choosing one to remove when the list is full
local NAMES = {}
do
    local fn = loadfile(PATH .. 'roe_names.lua')
    local ok, t = pcall(fn or function() return {} end)
    if ok and type(t) == 'table' then NAMES = t end
end
-- zone maps: maps/<zone>_<map>.png, with where each map sits in the zone (maps.lua)
local MAPS = {}
do
    local fn = loadfile(PATH .. 'maps.lua')
    local ok, t = pcall(fn or function() return {} end)
    if ok and type(t) == 'table' then MAPS = t end
end
-- close-ups around each foe's footprints (zoom.lua, maps/zoom_<n>.png)
local ZOOM = {}
do
    local fn = loadfile(PATH .. 'zoom.lua')
    local ok, t = pcall(fn or function() return {} end)
    if ok and type(t) == 'table' then ZOOM = t end
end
-- which map (floor) of a zone a position is on; nil when no box holds it (keep the last one then)
local function map_for(zone, x, y, z)
    local list = MAPS[zone]
    if not list or not x then return nil end
    z = z or 0
    for _, m in ipairs(list) do
        local r = m.r
        for i = 1, #r - 5, 6 do
            local x1, h1, y1, x2, h2, y2 = r[i], r[i + 1], r[i + 2], r[i + 3], r[i + 4], r[i + 5]
            if x >= math.min(x1, x2) and x <= math.max(x1, x2) and y >= math.min(y1, y2) and y <= math.max(y1, y2)
                and z >= math.min(h1, h2) and z <= math.max(h1, h2) then return m end
        end
    end
    return #list == 1 and list[1] or nil
end
for _, f in ipairs(FOES) do                     -- zone IDs from Windower's resources, by name
    for id, z in pairs(res.zones) do if z.en == f.zone then f.zone_id = id break end end
end

----------------------------------------------------------------------------- per-character data
-- Each character keeps its own small file (data/<name>.lua), so six windows never overwrite each other.
local me_name = nil
local st = nil
local party = {}          -- character name -> {mask = done foes as bits, track, flash = time a new one was done}
-- //pfoes anon: invented names in the party view (for screenshots and videos); each character keeps its stand-in
local ANON_POOL = {'Seravyn', 'Kirael', 'Tavros', 'Mylene', 'Oswin', 'Pellina', 'Corvane', 'Ysolde', 'Brannoc', 'Liraeth',
                   'Dunmar', 'Aveline', 'Rook', 'Talith', 'Merrow', 'Sabine', 'Quillon', 'Nerys', 'Hadrel', 'Ivetta'}
local anon = nil           -- nil = real names; otherwise real name -> invented name
local function shown_name(name)
    if not anon then return name:sub(1, 1):upper() .. name:sub(2) end
    if not anon[name] then
        local used = {}
        for _, v in pairs(anon) do used[v] = true end
        local free = {}
        for _, v in ipairs(ANON_POOL) do if not used[v] then free[#free + 1] = v end end
        anon[name] = #free > 0 and free[math.random(#free)] or ('Player' .. math.random(10, 99))
    end
    return anon[name]
end
local send_status         -- forward: tells the other windows this character's progress   -- {x, y, size, folded, shown, auto, track, done = {}, ids = {}, base, bad = {}}

local function defaults()
    return {x = 300, y = 200, size = 1, folded = false, shown = true, auto = true, track = nil, party_open = true,
            done = {}, ids = {}, base = nil, verified = {}, bad = {}, names = {}}
end

local function ser(v, ind)
    ind = ind or ''
    local t = type(v)
    if t == 'number' or t == 'boolean' then return tostring(v) end
    if t == 'string' then return ('%q'):format(v) end
    if t ~= 'table' then return 'nil' end
    local out, keys = {'{'}, {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
        local key = type(k) == 'number' and ('[' .. k .. ']') or ('[%q]'):format(k)
        out[#out + 1] = ind .. '  ' .. key .. ' = ' .. ser(v[k], ind .. '  ') .. ','
    end
    out[#out + 1] = ind .. '}'
    return table.concat(out, '\n')
end

-- Layout sync (off by default): the character with Sync on writes its panel layout to data/layout_shared.lua,
-- and every other character copies it when it loads. Only the Sync character ever writes that file.
local LAYOUT_KEYS = {'x', 'y', 'size', 'folded', 'party_open', 'showdone', 'showpending', 'townfold', 'snooze', 'snooze_n', 'shown', 'nopic', 'nonav', 'simple'}
local shared_last = nil   -- the layout this window last shared, so moving or resizing tells the others only when it changed
local function write_layout(on)
    local t = {on = on, from = me_name}
    if on then for _, k in ipairs(LAYOUT_KEYS) do t[k] = st[k] end end
    local text = 'return ' .. ser(t) .. '\n'
    if text == shared_last then return end
    local p = DATA .. 'layout_shared.lua'
    local f = io.open(p .. '.' .. me_name, 'w')
    if not f then return end
    f:write(text); f:close()
    os.remove(p)
    if not os.rename(p .. '.' .. me_name, p) then os.remove(p .. '.' .. me_name) end
    local changed = shared_last ~= nil
    shared_last = text
    if on and changed then windower.send_ipc_message('pfoes layout') end   -- the others follow a move or resize straight away
end

local function read_layout()
    local fn = loadfile(DATA .. 'layout_shared.lua')
    if not fn then return nil end
    local ok, t = pcall(fn)
    return ok and type(t) == 'table' and t or nil
end

local function save()
    if not me_name or not st then return end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    local p = DATA .. me_name .. '.lua'
    local tmp = p .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then return end
    f:write('return ' .. ser(st) .. '\n'); f:close()
    os.remove(p)
    if not os.rename(tmp, p) then os.remove(tmp) end
    if st.sync then write_layout(true) end
    if send_status then send_status() end
end

local function load_data()
    local me = windower.ffxi.get_player()
    if not me then return false end
    me_name = me.name:lower()
    st = defaults()
    local fn = loadfile(DATA .. me_name .. '.lua')
    if fn then
        local ok, t = pcall(fn)
        if ok and type(t) == 'table' then for k, v in pairs(t) do st[k] = v end end
    end
    for _, k in ipairs({'done', 'ids', 'verified', 'bad', 'names'}) do if type(st[k]) ~= 'table' then st[k] = {} end end
    -- another character shares its layout: take its size, position and what's open
    if not st.sync then
        local l = read_layout()
        if l and l.on and l.from ~= me_name then for _, k in ipairs(LAYOUT_KEYS) do st[k] = l[k] end end
    end
    if not st.base then st.base = KNOWN_BASE; st.ids[5] = 3793; st.verified[5] = true end
    -- Psyches belong to a round of foes (monthly update to monthly update), not a calendar month. A mark saved
    -- before rounds were tracked (no psyche_t) can be from the last round, so it is dropped: at worst the Elijah
    -- card shows once more, and collecting (or "Collected them?") closes it again
    if st.psyche and not st.psyche_t then st.psyche = nil end
    return true
end

local function msg(s, col) windower.add_to_chat(col or 207, '[PeculiarFoes] ' .. s) end

-- diagnostics (//pfoes debug): data/debug_<name>.txt gets the active objective IDs and any RoE chat lines
local function dbg(line)
    if not me_name or not (st and st.debug) then return end
    local f = io.open(DATA .. 'debug_' .. me_name .. '.txt', 'a')
    if f then f:write(os.date('%H:%M:%S ') .. line .. '\n'); f:close() end
end

----------------------------------------------------------------------------- RoE state
local active = {}          -- objective id -> progress (from packet 0x111)
local active_known = false -- a 0x111 has arrived, so `active` is the real list
local recent_new = nil     -- {id, t} an ID that just appeared in the active list
local pending_text = nil   -- {n, t} "undertaken Peculiar Foes N" seen, waiting for its ID
local checking = nil       -- {n, id, t} an inferred ID we just set, waiting for the game to name it
local full = nil           -- the list is full: {n = foe to set, confirm = id clicked once, removing = id}
local pending_set = nil    -- {n, id, t, why} a set request waiting to show up in the list (and any refusal the game printed)
local pending_name = nil   -- {name, t} "undertaken <objective>" seen, waiting for its ID
local redraw               -- forward
local start_cele           -- forward: the kill celebration
local npc_pkts, npc_count = {}, 0   -- mob index -> its last 0x00E update (for //pfoes grab)
local zoning = false       -- between leaving a zone and the next one loading: the panel is hidden
local fadein = nil         -- {t = start}: the panel fading back in after a zone
local cele = nil           -- the kill celebration while it plays: {n = foe, t = start, nx = next foe}
local nobj = nil           -- the "new objective" banner while it plays: {t = start} (declared up here: is_folded needs it too)
local lfade = nil          -- {n = foe, t = start}: a just-completed foe's row fading out of the list
local obj_name             -- forward

local function id_for(n)
    if st.ids[n] then return st.ids[n] end
    if st.base and not st.bad[n] then return st.base + n - 1 end
    return nil
end

local function count_active() local c = 0 for _ in pairs(active) do c = c + 1 end return c end

-- an objective's name (and goal, when known)
-- progress shared between windows (Windower's IPC: only game windows on this PC)

-- a short chime when you complete a foe: snd/complete.wav (swap the file for any sound you like)
local function play_complete_sound()
    local f = io.open(PATH .. 'snd/complete.wav', 'rb')
    if not f then return end
    f:close()
    windower.play_sound(PATH .. 'snd/complete.wav')
end

-- a few seconds on the "Monthly objectives complete" card, then it hides itself until the next monthly update
-- (like the Hide button); it comes back as the title bar when the new round starts, or with //pfoes
local function fold_later()
    coroutine.schedule(function()
        if st and st.psyche == os.date('!%Y-%m') and not st.snooze then
            st.folded, st.autofolded = true, true
            st.snooze, st.snooze_n = os.date('!%Y-%m'), 15
            save(); if redraw then redraw() end
            windower.add_to_chat(207, '[PeculiarFoes] Month complete: hidden until the next monthly update. Type //pfoes to bring it back sooner.')
        end
    end, 6)
end
local function all_done_now() for n = 1, 15 do if not st.done[n] then return false end end return true end
local function done_mask()
    local m = 0
    for n = 1, 15 do if st.done[n] then m = m + 2 ^ (n - 1) end end
    return m
end
local last_sent = nil
-- is the tracked foe's objective actually in this character's RoE list? 1 yes, 0 no, 2 can't tell / nothing to set
local function armed_state()
    if not st or not st.track or st.done[st.track] or not active_known then return 2 end
    local id = id_for(st.track)
    if not id then return 2 end
    return active[id] and 1 or 0
end

send_status = function()
    if not st or not me_name then return end
    local mask, trk, arm = done_mask(), st.track or 0, armed_state()
    party[me_name] = party[me_name] or {}
    party[me_name].mask, party[me_name].track, party[me_name].armed = mask, trk, arm
    local line = ('pfoes status %s %d %d %d'):format(me_name, mask, trk, arm)
    if line == last_sent then return end
    last_sent = line
    windower.send_ipc_message(line)
end
-- a character couldn't set its objective: tell every window (chat line + red row in the party view)
local function raise_alert(n, why)
    if not me_name then return end
    why = (why or 'the game did not set it'):gsub('[\r\n]', ' ')
    party[me_name] = party[me_name] or {}
    party[me_name].alert = {n = n, why = why}
    msg(('Couldn\'t set Peculiar Foes %s: %s'):format(FOES[n].r, why), 167)
    windower.send_ipc_message(('pfoes alert %s %d %s'):format(me_name, n, why))
    if redraw then redraw() end
end
local function clear_alert()
    if not me_name or not (party[me_name] and party[me_name].alert) then return end
    party[me_name].alert = nil
    windower.send_ipc_message('pfoes ok ' .. me_name)
    if redraw then redraw() end
end

-- Who counts as "with you": by default only characters in your in-game party or alliance (//pfoes link party).
-- //pfoes link view: the Party list follows your party, but setting a foe still reaches every window.
-- //pfoes link all: every game window on this PC running the addon, whatever the party (the old way).
local function in_party(name)
    if not name then return false end
    if name == me_name then return true end
    for _, pm in pairs(windower.ffxi.get_party() or {}) do
        if type(pm) == 'table' and pm.name and pm.name:lower() == name then return true end
    end
    return false
end
local function in_view(name) return (st and st.link == 'all') or in_party(name) end
-- an action another window sent (set / track / Set all): its sender's link setting says who it was meant for
local function accepts(from, mode)
    if not from or from == '' or mode == 'all' or mode == 'view' then return true end
    return in_party(from)
end

local function party_names()
    local out = {}
    for name in pairs(party) do if name ~= me_name and in_view(name) then out[#out + 1] = name end end
    table.sort(out)
    if me_name then table.insert(out, 1, me_name); party[me_name] = party[me_name] or {mask = done_mask(), track = st.track} end
    return out
end

obj_name = function(id)
    if st.names and st.names[id] then
        local e = NAMES[id]
        -- names learned from chat come wrapped in the game's own quote marks (two-byte Shift-JIS) and end in a
        -- full stop: show just the name
        local nm = st.names[id]:gsub('[\129-\159\224-\252][\64-\252]', '')
        nm = nm:gsub('^%s+', ''):gsub('[%s%.]+$', '')
        return nm, e and e[2]
    end
    for i = 1, 15 do if id_for(i) == id then return ('Peculiar Foes %s (M)'):format(FOES[i].r), 1 end end
    local e = NAMES[id]
    if e then return e[1], e[2] end
    return ('Objective #%d'):format(id), nil
end

local function learn(n, id)
    if st.ids[n] == id then return end
    st.ids[n] = id; st.verified[n] = true; st.bad[n] = nil
    if not st.base then
        st.base = id - n + 1
        msg(('Learned the objective IDs from Peculiar Foes %s. Every foe can be set from the panel now.'):format(FOES[n].r), 158)
        windower.send_ipc_message('pfoes base ' .. st.base)
    end
    save()
end

-- the same request the RoE menu sends: 0x10C sets an objective, 0x10D removes one
local function inject(id, start)
    packets.inject(packets.new('outgoing', start and 0x10C or 0x10D, {['RoE Quest'] = id}))
end

-- While this character's list is full, its objectives are shared so any window can pick one to remove for it:
-- data/full_<name>.lua (this character's own file, so windows never write each other's) + an IPC note to look.
-- There's no main window: whichever window you click in sends the pick, and only the character it's for acts on it.
local function share_full()
    if not me_name then return end
    local p = DATA .. 'full_' .. me_name .. '.lua'
    if not full then
        os.remove(p)
        windower.send_ipc_message('pfoes fullend ' .. me_name)
        return
    end
    local list = {}
    for id, pr in pairs(active) do
        local name, goal = obj_name(id)
        list[#list + 1] = {id = id, prog = pr or 0, goal = goal, name = name}
    end
    local f = io.open(p .. '.tmp', 'w')
    if not f then return end
    f:write('return ' .. ser({n = full.n, removing = full.removing, list = list}) .. '\n'); f:close()
    os.remove(p)
    if not os.rename(p .. '.tmp', p) then os.remove(p .. '.tmp') end
    windower.send_ipc_message('pfoes full ' .. me_name)
end

local function set_objective(n, quiet)
    local f = FOES[n]
    if not f then return end
    -- mid-celebration the dead foe stays on the panel; the new one takes over when the banners finish
    if cele and not cele.demo then cele.nx = n else st.track = n end
    save()
    local id = id_for(n)
    if not id then
        if st.base then msg(('Set Peculiar Foes %s once yourself in the RoE menu, so I can learn its ID.'):format(f.r), 167)
        else msg('Set any one Peculiar Foes objective yourself in the RoE menu once, so I can learn the IDs.', 167) end
        return
    end
    if active[id] then
        if not quiet then msg(('Peculiar Foes %s is already set.'):format(f.r)) end
        clear_alert()
        return
    end
    if count_active() >= 30 then
        if full then
            -- already waiting on a pick (maybe one is being removed right now): keep that, just aim at this foe
            full.n = n
            share_full()
            if redraw then redraw() end
            return
        end
        full = {n = n}
        st.shown = true
        msg(('Your Records of Eminence list is full (30/30). Pick one to remove in the PeculiarFoes panel, then Peculiar Foes %s is set.'):format(f.r), 167)
        raise_alert(n, 'Records of Eminence list is full (30/30), pick one to remove in any window')
        share_full()
        if redraw then redraw() end
        return
    end
    if not st.verified[n] then checking = {n = n, id = id, t = os.clock()} end
    pending_set = {n = n, id = id, t = os.clock()}
    inject(id, true)
    if not quiet then msg(('Setting Peculiar Foes %s: %s.'):format(f.r, f.foe)) end
end

-- after all fifteen: Elijah (Upper Jeuno F-6) gives a Voracious Psyche for every three, up to 5 a month.
-- His spot and look come from //pfoes grab (data/grab_elijah.lua) once someone has recorded him.
local ELIJAH = {r = '', foe = 'Elijah', zone = 'Upper Jeuno', zone_id = 244, grid = 'F-6', fam = 'Elijah', elijah = true,
    x = -80.54, y = 160, npc = 17776902}   -- recorded in game with //pfoes grab
local ELIJAH_STEPS = {'Home Point to Upper Jeuno', 'Elijah stands at F-6', '! One Voracious Psyche for every 3 foes (5 a month)'}
local function elijah_load()
    local fn = loadfile(DATA .. 'grab_elijah.lua')
    local ok, t = pcall(fn or function() end)
    if ok and type(t) == 'table' and t.mob then
        ELIJAH.x, ELIJAH.y, ELIJAH.npc = t.mob.x, t.mob.y, t.mob.id
    end
end
local function all_done() for n = 1, 15 do if not st.done[n] then return false end end return true end
local function month_key() return os.date('!%Y-%m') end
-- all fifteen done and the Psyches not collected yet this month (and no banner playing)
local function elijah_mode() return st and all_done() and st.psyche ~= month_key() and not cele end

local function next_undone(after)
    after = after or 0
    for k = 1, 15 do
        local n = (after + k - 1) % 15 + 1
        if not st.done[n] then return n end
    end
    return nil
end

----------------------------------------------------------------------------- resting between months / breaks
local function done_count() local c = 0 for n = 1, 15 do if st.done[n] then c = c + 1 end end return c end
local peek = false         -- opened by hand while Auto keeps it folded (until the next zone)

-- Auto (optional): stay folded except in the tracked foe's zone, or Upper Jeuno while Elijah is waiting
local function relevant_zone()
    local info = windower.ffxi.get_info()
    local z = info and info.zone
    if not z then return true end
    if elijah_mode() then return z == 244 end
    local f = st.track and FOES[st.track]
    return f and not st.done[st.track] and z == f.zone_id or false
end
-- while your party has the tracked foe claimed, the panel folds to its title bar; the kill opens it again
local fight = {on = false, seen = 0, check = 0, party = ''}
local function is_folded()
    if cele or nobj then return false end                 -- banners always get the full panel
    if fight.on then return true end
    if st.simple and not peek then return true end         -- simple: just the title bar (+ opens it until you zone)
    if st.folded then return true end
    return st.townfold and not peek and not relevant_zone() or false
end

-- snoozed: hidden until the next monthly update (or //pfoes)
local function snooze_wake()
    if not st or not st.snooze then return end
    -- wakes when the new round starts (the done marks drop); a Hide with nothing done yet also wakes in a new
    -- calendar month (the round can't be told apart by its done marks then)
    if done_count() < (st.snooze_n or 0) or ((st.snooze_n or 0) == 0 and month_key() ~= st.snooze) then
        st.snooze, st.snooze_n = nil, nil; st.folded = true; save()   -- comes back as the bar
        msg('Peculiar Foes is back for the new month. Click + on the bar to open the panel.')
        if redraw then redraw() end
    end
end

-- a new month: the done marks have just been cleared by the game
local function new_month()
    -- back as the folded title bar only (never the full panel by itself): + opens it
    if st.autofolded then st.folded, st.autofolded = true, nil end
    st.psyche, st.psyche_t = nil, nil                    -- a new round: its Psyches aren't collected yet
    st.track = next_undone(0) or st.track
    save()
    msg('The Peculiar Foes are back for the new month. Click + on the bar to open the panel.')
end

-- 0x111: the objectives that are set now, and their progress
local function read_active(data)
    local now = {}
    for i = 1, 30 do
        local off = 5 + (i - 1) * 4
        local id, progress = data:unpack('b12b20', off)
        if id and id > 0 then now[id] = progress end
    end
    local fresh = nil
    for id in pairs(now) do if not active[id] then fresh = id end end
    local list = {}
    for id, pr in pairs(now) do list[#list + 1] = id end
    table.sort(list)
    dbg('0x111 active: ' .. table.concat(list, ','))
    active = now; active_known = true
    if send_status then coroutine.schedule(function() if send_status then send_status() end; if redraw then redraw() end end, 0.3) end
    if fresh then
        recent_new = {id = fresh, t = os.clock()}
        if pending_text and os.clock() - pending_text.t < 4 then learn(pending_text.n, fresh); pending_text = nil end
        if pending_name and os.clock() - pending_name.t < 4 then st.names[fresh] = pending_name.name; pending_name = nil; save() end
    end
    if pending_set and now[pending_set.id] then pending_set = nil; clear_alert() end
    if full and full.removing and not now[full.removing] then
        local n = full.n
        full = nil
        share_full()
        coroutine.schedule(function() set_objective(n); if redraw then redraw() end end, 0.8)
    end
end

-- 0x112: the game's list of completed objectives, one bit per objective ID, 1024 IDs per page
-- (sent when you zone or log in). For monthly objectives a bit means "done this month", so this
-- keeps the done marks right after a reload and clears them by itself at the monthly update.
local log_seen = false
local function read_log(data)
    if not data or #data < 134 then return false end
    local page = data:byte(133) + data:byte(134) * 256   -- bits start at byte 5 (checked in game: I-IV done matched the RoE menu)
    local lo = page * 1024
    local found, changed, bits = false, false, {}
    local was_all = done_count() == 15 or st.autofolded
    for n = 1, 15 do
        local id = id_for(n)
        if id and id >= lo and id < lo + 1024 then
            local b = id - lo
            local byte = data:byte(5 + math.floor(b / 8)) or 0
            local on = math.floor(byte / 2 ^ (b % 8)) % 2 == 1
            if (st.done[n] or false) ~= on then changed = true end
            st.done[n] = on or nil
            bits[#bits + 1] = FOES[n].r .. '=' .. (on and '1' or '0')
            found = true
        end
    end
    if found then
        log_seen = true
        if was_all and changed and done_count() == 0 then new_month() end
        -- Psyches only come after all 15, so a Psyche mark with foes still to do is from the last round
        if st.psyche and not all_done_now() then st.psyche, st.psyche_t = nil, nil; changed = true end
        snooze_wake()
        dbg('0x112 page ' .. page .. ': ' .. table.concat(bits, ' '))
        if changed then save(); if redraw then redraw() end end
    end
    return found
end

windower.register_event('incoming chunk', function(id, data)
    if not st then return end
    if id == 0x00E and #data >= 10 then          -- NPC updates: kept briefly so //pfoes grab can record an NPC's look
        local idx = data:byte(9) + data:byte(10) * 256
        npc_pkts[idx] = data; npc_count = npc_count + 1
        if npc_count > 400 then npc_pkts = {}; npc_count = 0 end
    end
    if id == 0x00B then                         -- leaving the zone: hide until the next one has loaded
        zoning = true; fadein = nil
        if redraw then redraw() end
    elseif id == 0x111 then read_active(data)
    elseif id == 0x112 then read_log(data) end
end)

----------------------------------------------------------------------------- chat lines
local function clean(s)
    return (s:gsub('\30.', ''):gsub('\31.', ''):gsub('\239[\39\40]', ''):gsub('\127\49', ''))
end

windower.register_event('incoming text', function(original)
    if not st then return end
    local t = clean(original)
    if t:find('Eminence') or t:find('eculiar') or t:find('bjective') then dbg('text: ' .. t) end
    local first = t:match('^%s*(.)')
    if first == '(' or first == '<' or first == '[' or t:find('>>', 1, true) then return end   -- party, linkshell, tells
    -- Elijah's reward: "Obtained: Voracious Psyche." marks the month as collected (no click needed)
    do
        local low = t:lower()
        if low:find('voracious psyche', 1, true) and low:find('obtain', 1, true) and not low:find('cannot', 1, true)
            and not low:find('unable', 1, true) and st.psyche ~= os.date('!%Y-%m') and all_done_now() then
            st.psyche, st.psyche_t = os.date('!%Y-%m'), os.time(); save(); fold_later()
            msg('Voracious Psyche received. Peculiar Foes are done for this month.')
            if redraw then redraw() end
        end
    end
    if pending_set and not pending_set.why and os.clock() - pending_set.t < 6 and not t:find('[PeculiarFoes]', 1, true) then
        local low = t:lower()
        for _, w in ipairs({'cannot', 'unable', 'full', 'no room', 'not able', 'not possible', 'could not', 'too many'}) do
            if low:find(w, 1, true) then pending_set.why = 'the game said "' .. t:gsub('^%s+', ''):gsub('%s+$', '') .. '"'; break end
        end
    end
    local roman = t:match('Peculiar Foes ([IVX]+)')
    if not roman or not BY_ROMAN[roman] then
        -- any other objective being set: remember its name for the picker
        local name = t:match('^You have undertaken (.-)%.?%s*$')
        if name and #name > 0 then
            if recent_new and os.clock() - recent_new.t < 4 then st.names[recent_new.id] = name; recent_new = nil; save()
            else pending_name = {name = name, t = os.clock()} end
        end
        return
    end
    local n = BY_ROMAN[roman]
    local low = t:lower()
    if low:find('complet') then
        fight.on = false                                  -- open again: the celebration, then the next foe
        st.done[n] = true; save()
        party[me_name] = party[me_name] or {}
        party[me_name].flash, party[me_name].pulse = os.clock(), {k = n, t = os.clock()}
        play_complete_sound()
        msg(('Peculiar Foes %s done (%d/15).'):format(roman, (function() local c = 0 for _ in pairs(st.done) do c = c + 1 end return c end)()), 158)
        if not (n == st.track and st.shown) then lfade = {n = n, t = os.clock()} end   -- the celebration covers the tracked one
        local nx = st.auto and next_undone(n) or nil
        if st.auto then
            if nx then
                coroutine.schedule(function() set_objective(nx) ; redraw() end, 3 + math.random() * 2)
            else
                msg('All 15 Peculiar Foes are done. Speak with Elijah in Upper Jeuno (F-6) for the Voracious Psyches.', 158)
            end
        end
        if n == st.track and st.shown and not st.simple then
            start_cele(n, nx)                      -- it falls, "Victoire!", "Complete"; then the next foe comes in
        elseif nx then
            st.track = nx; save()
        end
        redraw()
    elseif low:find('cancel') or low:find('remov') then
        return
    elseif low:find('undertak') then
        -- "undertaken": the game names the objective, so a newly set ID now has a name
        st.done[n] = nil
        if checking and os.clock() - checking.t < 6 then
            if checking.n ~= n then st.bad[checking.n] = true end   -- the guess was another Peculiar Foe: remember which
            learn(n, checking.id)
            checking = nil
        elseif recent_new and os.clock() - recent_new.t < 4 then
            learn(n, recent_new.id); recent_new = nil
        else
            pending_text = {n = n, t = os.clock()}
        end
        save(); redraw()
    end
end)

-- an inferred ID the game didn't name as a Peculiar Foe: take it back off and stop guessing that one
windower.register_event('prerender', function()
    if checking and os.clock() - checking.t > 5 then
        local c = checking; checking = nil
        if active[c.id] then
            -- the game set something, but didn't call it a Peculiar Foe: remove it again
            inject(c.id, false)
            st.bad[c.n] = true; save()
            msg(('Peculiar Foes %s has a different ID than expected (removed what was set). Set it once yourself in the RoE menu and I\'ll remember it.'):format(FOES[c.n].r), 167)
        end
    end
    if pending_set and os.clock() - pending_set.t > 6 then
        local p = pending_set; pending_set = nil
        if not active[p.id] then
            raise_alert(p.n, p.why or 'the game did not set it (unlocked with Elijah? done already this month? inventory full?)')
        end
    end
end)

-- "Set all": every character whose tracked foe isn't in its RoE list sets it, one window after another
-- (1.5 s apart, in name order) so they don't all send at the same moment
local function set_mine_staggered()
    if not st or not st.track or st.done[st.track] or armed_state() == 1 then return end
    local all = {}
    for n in pairs(party) do all[#all + 1] = n end
    if me_name and not party[me_name] then all[#all + 1] = me_name end
    table.sort(all)
    local idx = 1
    for i, n in ipairs(all) do if n == me_name then idx = i end end
    coroutine.schedule(function() if st and st.track and armed_state() ~= 1 then set_objective(st.track) end end, (idx - 1) * 1.5)
end

----------------------------------------------------------------------------- other windows
windower.register_event('ipc message', function(m)
    if not st then return end
    local nm, mask, trk, arm = m:match('^pfoes status (%a+) (%d+) (%d+) ?(%d*)$')
    if nm then
        mask = tonumber(mask)
        local old = party[nm]
        party[nm] = party[nm] or {}
        if old and old.mask and mask > old.mask then
            party[nm].flash = os.clock()                          -- they just finished one: their name glows for a moment
            for k = 1, 15 do                                      -- and the new pip pulses
                local bit = 2 ^ (k - 1)
                if math.floor(mask / bit) % 2 == 1 and math.floor(old.mask / bit) % 2 == 0 then party[nm].pulse = {k = k, t = os.clock()} end
            end
            coroutine.schedule(function() if redraw then redraw() end end, 5.2)
        end
        party[nm].mask, party[nm].track, party[nm].armed = mask, tonumber(trk), tonumber(arm) or 2
        if redraw then redraw() end
        return
    end
    local sa_from, sa_mode = m:match('^pfoes setall ?(%a*) ?(%a*)$')
    if sa_from then if accepts(sa_from, sa_mode) then set_mine_staggered() end; return end
    local vis = m:match('^pfoes vis (%a+)$')
    if vis then
        -- the Sync character hid or showed its panel: follow it (only if Sync is on there, which is how it was sent)
        if st.sync then return end
        local l = read_layout()
        if not (l and l.on and l.from ~= me_name) then return end
        if vis == 'snooze' then st.snooze, st.snooze_n = month_key(), done_count()
        elseif vis == 'hide' then st.shown = false
        elseif vis == 'show' then st.shown = true; st.snooze, st.snooze_n = nil, nil end
        save(); if redraw then redraw() end
        return
    end
    if m == 'pfoes layout' then
        -- the Sync character just shared its layout: copy it now (unless this one is the Sync character itself)
        local l = read_layout()
        if st.sync then
            if not (l and l.on and l.from ~= me_name) then return end
            st.sync = false   -- another character turned Sync on: it is the one shared from now on
            msg(('Layout sync moved to %s.'):format(l.from:gsub('^%l', string.upper)))
        end
        if l and l.on and l.from ~= me_name then
            for _, k in ipairs(LAYOUT_KEYS) do st[k] = l[k] end
            save(); if redraw then redraw() end
        end
        return
    end
    local an, ann, why = m:match('^pfoes alert (%a+) (%d+) (.*)$')
    if an then
        party[an] = party[an] or {}
        party[an].alert = {n = tonumber(ann), why = why}
        local f = FOES[tonumber(ann)]
        if in_view(an) then msg(('%s couldn\'t set Peculiar Foes %s: %s'):format(shown_name(an), f and f.r or ann, why), 167) end
        if redraw then redraw() end
        return
    end
    local okn = m:match('^pfoes ok (%a+)$')
    if okn then if party[okn] then party[okn].alert = nil end; if redraw then redraw() end; return end
    if m == 'pfoes hello' then last_sent = nil; send_status(); if full then share_full() end; return end
    local fw = m:match('^pfoes full (%a+)$')
    if fw then                                       -- another character's list is full: show it beside the panel here too
        if fw ~= me_name then
            local fn = loadfile(DATA .. 'full_' .. fw .. '.lua')
            local ok, t = pcall(fn or function() end)
            if ok and type(t) == 'table' and type(t.list) == 'table' then
                party[fw] = party[fw] or {}
                party[fw].full = t
                if redraw then redraw() end
            end
        end
        return
    end
    local fe = m:match('^pfoes fullend (%a+)$')
    if fe then if party[fe] then party[fe].full = nil end; if redraw then redraw() end; return end
    local pt, pid = m:match('^pfoes fullpick (%a+) (%d+)$')
    if pt then                                       -- a window picked one of THIS character's objectives to remove
        pid = tonumber(pid)
        if pt == me_name and full and not full.removing and active[pid] then
            full.removing = pid
            inject(pid, false)
            msg(('Removing "%s" (picked in another window)...'):format((obj_name(pid))))
            share_full()
            if redraw then redraw() end
        end
        return
    end
    local pc = m:match('^pfoes fullcancel (%a+)$')
    if pc then
        if pc == me_name and full then full = nil; share_full(); if redraw then redraw() end end
        return
    end
    local gone = m:match('^pfoes bye (%a+)$')
    if gone then party[gone] = nil; if redraw then redraw() end; return end
    local cmd, arg, from, mode = m:match('^pfoes (%a+) ?(%-?%d*) ?(%a*) ?(%a*)$')
    if cmd and not accepts(from, mode) then return end   -- sent to its own party only, and we're not in it
    arg = tonumber(arg)
    if cmd == 'set' and arg then
        -- the other windows don't all send at once
        coroutine.schedule(function() set_objective(arg, true); redraw() end, 0.4 + math.random() * 2.5)
    elseif cmd == 'track' and arg then
        if cele and not cele.demo then cele.nx = arg else st.track = arg end
        save(); redraw()
    elseif cmd == 'base' and arg and not st.base then
        st.base = arg; save()
    end
end)

local function set_everywhere(n)
    set_objective(n)
    windower.send_ipc_message(('pfoes set %d %s %s'):format(n, me_name or '', st.link or 'party'))
    redraw()
end

----------------------------------------------------------------------------- the panel
local S = 1
local function s(v) return math.floor(v * S + 0.5) end
local W = 330
local ROW = 19
local DROW = 15           -- rows in the "list is full" picker

local ui = {built = false}
local arrow_shown = nil   -- which arrow picture is showing
local BASE = {}           -- text object -> font size at size 1
local hot = {}            -- clickable areas {x, y, w, h, fn}
local hover = nil
local panel_h = 0         -- full height of the panel as last drawn (for mouse hits)

-- every panel piece, so a redraw can touch only what changed: pieces placed this pass are marked,
-- the rest are hidden at the end (no hide-everything-then-show-again, which made dragging lag)
local OBJS, MARK, LIVEOBJ, LAST = {}, {}, {}, {}
local FRAME = 0
local function reg(o) OBJS[#OBJS + 1] = o; LAST[o] = {}; return o end
-- zoning: the panel hides while you zone and fades back in once the new zone has loaded
local BASEA = {}           -- object -> its normal alpha (for the fade)
local function set_all_alpha(f)
    for _, o in ipairs(OBJS) do
        local b = BASEA[o]
        if b and o.alpha then
            o:alpha(math.floor(b * f + 0.5))
            if o.stroke_alpha then o:stroke_alpha(math.floor(170 * f + 0.5)) end
        end
    end
end
local function rect(r, g, b, a)
    local o = images.new({color = {alpha = a, red = r, green = g, blue = b}, texture = {fit = false},
        size = {width = 1, height = 1}, draggable = false})
    o:hide(); BASEA[o] = a; return reg(o)
end
local function img(path)
    local o = images.new({texture = {path = path, fit = false}, size = {width = 1, height = 1}, draggable = false})
    BASEA[o] = 255
    o:hide(); return reg(o)
end
local function txt(size, bold, font)
    local t = texts.new('', {text = {font = font or 'Segoe UI', size = size, stroke = {width = 1, alpha = 170, red = 0, green = 0, blue = 0}},
        bg = {visible = false}, flags = {bold = bold or false, draggable = false}, padding = 0})
    t:hide(); BASE[t] = size; BASEA[t] = 255; return reg(t)
end
-- hover help: text with its own background. Windower draws newer text over older text, so it is made
-- again each time it appears (renew_tip): then no other addon's text shows through it.
local function new_tip()
    return texts.new('', {text = {font = 'Segoe UI', size = 9, stroke = {width = 0}},
        bg = {visible = true, alpha = 235, red = 24, green = 8, blue = 30}, flags = {draggable = false}, padding = 6})
end
local function renew_tip()
    local old, t = ui.tip, new_tip()
    t:hide()
    for i, o in ipairs(OBJS) do if o == old then OBJS[i] = t; break end end
    LAST[t], BASE[t], BASEA[t] = {}, BASE[old], BASEA[old]
    LAST[old], BASE[old], BASEA[old], MARK[old], LIVEOBJ[old] = nil, nil, nil, nil, nil
    old:destroy()
    ui.tip = t
    return t
end

-- kill celebration and "New Objective!" pieces. Made again each time a celebration starts, so they're
-- the newest pictures and draw on top of the foe's picture (Windower draws later pictures over earlier ones).
local function fx_build()
    local function drop(o)
        if not o then return end
        for i = #OBJS, 1, -1 do if OBJS[i] == o then table.remove(OBJS, i) end end
        LIVEOBJ[o], LAST[o], MARK[o] = nil, nil, nil
        if o.destroy then o:destroy() else o:hide() end
    end
    for _, o in ipairs({ui.band, ui.streak, ui.comp, ui.nobj}) do drop(o) end
    for _, o in ipairs(ui.vl or {}) do drop(o) end
    for _, o in ipairs(ui.spk or {}) do drop(o) end
    local FX = PATH .. 'fx/'
    ui.band   = rect(12, 4, 18, 255)
    ui.streak = img(FX .. 'streak.png')
    ui.vl     = {}
    for i = 1, 8 do ui.vl[i] = img(FX .. ('v%d.png'):format(i - 1)) end      -- V i c t o r y !
    ui.comp   = img(FX .. 'complete.png')
    ui.spk    = {img(FX .. 'sparkle.png'), img(FX .. 'sparkle.png'), img(FX .. 'sparkle.png')}
    ui.nobj   = img(FX .. 'newobj.png')
    for _, o in ipairs({ui.band, ui.streak, ui.comp, ui.nobj}) do LIVEOBJ[o] = true end
    for _, o in ipairs(ui.vl) do LIVEOBJ[o] = true end
    for _, o in ipairs(ui.spk) do LIVEOBJ[o] = true end
end

local function build()
    if ui.built then return end
    -- Voracious Resurgence look: deep violet, crimson energy, gold trim (art drawn for this addon, ui/)
    local UI = PATH .. 'ui/'
    ui.bg     = img(UI .. 'bg.png')
    -- the "list is full" picker opens beside the panel, on its own background
    ui.dbg    = img(UI .. 'bg.png')
    ui.dinner = {rect(40, 12, 30, 255), rect(40, 12, 30, 255), rect(40, 12, 30, 255), rect(40, 12, 30, 255)}
    ui.dframe = {rect(226, 184, 104, 255), rect(226, 184, 104, 255), rect(226, 184, 104, 255), rect(226, 184, 104, 255)}
    ui.dtabbg = rect(226, 184, 104, 60)      -- behind the chosen character's tab
    ui.head   = img(UI .. 'header.png')
    ui.sel    = img(UI .. 'rowsel.png')
    ui.hov    = rect(255, 170, 215, 30)
    ui.warn   = rect(190, 30, 60, 170)       -- "click again to remove"
    ui.trk    = img(UI .. 'track.png')
    ui.line   = img(UI .. 'rule.png')
    ui.pline  = img(UI .. 'rule.png')
    ui.picbg  = img(UI .. 'picbg.png')
    ui.picfr  = {rect(200, 60, 140, 170), rect(200, 60, 140, 170), rect(200, 60, 140, 170), rect(200, 60, 140, 170)}
    ui.inner  = {rect(40, 12, 30, 255), rect(40, 12, 30, 255), rect(40, 12, 30, 255), rect(40, 12, 30, 255)}
    ui.border = {rect(226, 184, 104, 255), rect(226, 184, 104, 255), rect(226, 184, 104, 255), rect(226, 184, 104, 255)}
    ui.corner = {img(UI .. 'corner_tl.png'), img(UI .. 'corner_tr.png'), img(UI .. 'corner_bl.png'), img(UI .. 'corner_br.png')}
    -- the minimise button at the top right: a small framed square with - / +
    ui.foldbg = rect(40, 12, 34, 255)
    ui.foldfr = {rect(226, 184, 104, 220), rect(226, 184, 104, 220), rect(226, 184, 104, 220), rect(226, 184, 104, 220)}
    ui.title  = txt(12, true, 'Georgia')
    ui.collect = txt(9, true)
    ui.count  = txt(10, true)
    ui.ptog   = txt(9, true)
    ui.sync   = txt(9, true)
    ui.fold   = txt(11, true)
    ui.ltog   = txt(8, true)          -- "+ 8 to go" / "- hide"
    ui.ltog2  = txt(8, true)          -- "+ 6 completed" / "- hide completed"
    ui.rows   = {}
    for i = 1, 15 do ui.rows[i] = {num = txt(9, true, 'Georgia'), name = txt(9), zone = txt(8)} end
    ui.ptitle = txt(9, true, 'Georgia')
    ui.setall = txt(8, true)
    ui.pring  = img(PATH .. 'fx/ring.png')            -- the ring that spreads from a freshly completed pip
    ui.phead = {}
    for k = 1, 15 do ui.phead[k] = txt(6, true) end   -- roman numerals over the party pips
    ui.party  = {}
    for i = 1, 6 do
        local r = {name = txt(8, true), count = txt(8, true), arm = txt(10, true), pips = {}}
        for k = 1, 15 do r.pips[k] = img(UI .. 'pip_off.png'); r.pips[k].on = false end
        ui.party[i] = r
    end
    ui.drows  = {}
    for i = 1, 30 do ui.drows[i] = {name = txt(8), prog = txt(8, true)} end
    ui.dhead  = {txt(9, true), txt(8)}
    ui.dtab   = {}
    for i = 1, 6 do ui.dtab[i] = txt(9, true) end
    ui.cancel = txt(9, true)
    ui.arrow  = {}
    for i = 0, 35 do ui.arrow[i] = img(PATH .. ('arrows/%02d.png'):format(i)) end
    ui.here   = img(PATH .. 'arrows/here.png')
    ui.picno  = txt(22, true)
    ui.t1     = txt(10, true)
    ui.t2     = txt(9)
    ui.t3     = txt(8)
    ui.dist   = txt(11, true)
    ui.dsub   = txt(8)
    ui.rlabel = txt(8, true, 'Georgia')
    ui.route  = {txt(9), txt(9), txt(9), txt(9)}
    ui.rnum   = {txt(9, true), txt(9, true), txt(9, true), txt(9, true)}
    -- framed boxes for the sections under the picture: where, which way, how to get there
    ui.boxes  = {}
    for i = 1, 3 do
        ui.boxes[i] = {bg = rect(16, 5, 22, 200),
            gold = {rect(226, 184, 104, 230), rect(226, 184, 104, 230), rect(226, 184, 104, 230), rect(226, 184, 104, 230)},
            dark = {rect(70, 20, 60, 255), rect(70, 20, 60, 255), rect(70, 20, 60, 255), rect(70, 20, 60, 255)},
            dot = {rect(255, 214, 122, 255), rect(255, 214, 122, 255), rect(255, 214, 122, 255), rect(255, 214, 122, 255)}}
    end
    -- the zone map, its markers and legend
    ui.mapbg  = img(UI .. 'picbg.png')
    ui.map    = img(UI .. 'picbg.png')
    ui.mapfr  = {rect(226, 184, 104, 255), rect(226, 184, 104, 255), rect(226, 184, 104, 255), rect(226, 184, 104, 255)}
    ui.foot   = img(UI .. 'foot.png')
    ui.me     = {}
    for i = 0, 35 do ui.me[i] = img(UI .. ('me_%02d.png'):format(i)) end
    ui.lgme   = img(UI .. 'me_00.png')
    ui.lgfoot = img(UI .. 'foot.png')
    ui.lg1    = txt(8, true)
    ui.lg2    = txt(8, true)
    ui.lg3    = txt(8)
    -- all fifteen done: the seal
    ui.sline  = img(UI .. 'rule.png')
    ui.seal   = img(UI .. 'seal.png')
    ui.rseal  = img(UI .. 'seal.png')                 -- the same seal, big, in the picture spot once the month is done
    ui.sealt  = txt(10, true, 'Georgia')
    ui.sealt2 = txt(8)
    -- the big map (double-click the small one): its own background, the whole floor, your marker and the footprints
    ui.bigbg  = img(UI .. 'bg.png')
    ui.bigin  = {rect(40, 12, 30, 255), rect(40, 12, 30, 255), rect(40, 12, 30, 255), rect(40, 12, 30, 255)}
    ui.bigfr  = {rect(226, 184, 104, 255), rect(226, 184, 104, 255), rect(226, 184, 104, 255), rect(226, 184, 104, 255)}
    ui.bigmap = img(UI .. 'picbg.png')
    ui.bigfoot = img(UI .. 'foot.png')
    ui.bigme  = {}
    for i = 0, 35 do ui.bigme[i] = img(UI .. ('me_%02d.png'):format(i)) end
    ui.bigt   = txt(10, true)
    ui.bigh   = txt(9)
    -- hover help for the title-bar buttons: made last so it sits over the rest of the panel
    ui.tip = reg(new_tip())
    ui.tip:hide(); BASE[ui.tip] = 9
    fx_build()
    for _, k in ipairs({'dist', 'dsub', 'here', 'map', 'foot', 'lg3'}) do LIVEOBJ[ui[k]] = true end
    for i = 0, 35 do LIVEOBJ[ui.arrow[i]] = true; LIVEOBJ[ui.me[i]] = true; LIVEOBJ[ui.bigme[i]] = true end
    -- the big map is drawn by map_tick, between redraws: the redraw's sweep must leave it alone
    for _, k in ipairs({'bigbg', 'bigmap', 'bigfoot', 'bigt', 'bigh'}) do LIVEOBJ[ui[k]] = true end
    for _, o in ipairs(ui.bigin) do LIVEOBJ[o] = true end
    for _, o in ipairs(ui.bigfr) do LIVEOBJ[o] = true end
    ui.built  = true
end

-- the foe's picture: per family, up to three animations rendered from the game's own model files:
-- idl (standing), atk (fighting) and ded (falling). The tracked foe's frames and the next foe's are
-- kept loaded (hidden), so switching foes shows the picture at once. At most 3 families stay loaded.
local pic = {fam = false, set = {all = {}, q = {}}, x = 0, y = 0, size = 0, on = false, cur = nil}
local pic_cache, pic_order = {}, {}
-- Frames are not loaded all at once (loading 24-72 pictures in one go made the game hitch when the
-- tracker moved on to the next foe): pic_load only queues them, and pic_step loads them one by one,
-- two per game frame (see the loader below the prerender), the foe on screen first.
local function pic_step(set)
    local q = set.q[1]
    if not q then return false end
    local p = q.old and PATH .. ('foes/%s/%02d.png'):format(set.fam, q.i)
        or PATH .. ('foes/%s/%s_%02d.png'):format(set.fam, q.name, q.i)
    if windower.file_exists(p) then
        local o = img(p); LIVEOBJ[o] = true
        local list = set[q.name]
        list[#list + 1] = o; set.all[#set.all + 1] = o
        q.i = q.i + 1
        if q.i > (q.old and 9 or 23) then table.remove(set.q, 1) end
    else
        table.remove(set.q, 1)
        -- older pictures: foes/<family>/00-09.png, standing only
        if q.name == 'idl' and not q.old and #set.idl == 0 then table.insert(set.q, 1, {name = 'idl', i = 0, old = true}) end
    end
    return true
end
local function pic_load(fam, full)
    if not fam then return {all = {}, q = {}} end
    local set = pic_cache[fam]
    if set and (set.full or not full) then return set end
    local fresh = not set
    if fresh then set = {fam = fam, all = {}, idl = {}, atk = {}, ded = {}, q = {}, queued = {}} end
    -- fighting and falling pictures are loaded only while you're in the foe's zone (or it just died),
    -- so six game windows don't each hold every animation of every foe
    for _, name in ipairs(full and {'idl', 'atk', 'ded'} or {'idl'}) do
        if not set.queued[name] then set.queued[name] = true; set.q[#set.q + 1] = {name = name, i = 0} end
    end
    set.full = full or set.full
    if not fresh then return set end
    -- playback speed from the game's own animation timing (foes/<family>/speed.txt: "idl 7.27" ...)
    set.fps = {idl = 9, atk = 9, ded = 9}
    local sf = io.open(PATH .. ('foes/%s/speed.txt'):format(fam), 'r')
    if sf then
        for line in sf:lines() do
            local k, v = line:match('^(%a+)%s+([%d%.]+)')
            if k and tonumber(v) then set.fps[k] = math.max(3, math.min(14, tonumber(v))) end
        end
        sf:close()
    end
    set.fps.ded = 9                               -- the fall takes about a second and a half, before the banners
    set.fps.atk = math.max(8, set.fps.atk)        -- fighting reads better a little quicker than the game's pace
    pic_cache[fam] = set
    pic_order[#pic_order + 1] = fam
    while #pic_order > 3 do
        local old = table.remove(pic_order, 1)
        if old == pic.fam then pic_order[#pic_order + 1] = old
        else
            local gone = {}
            for _, o in ipairs(pic_cache[old] and pic_cache[old].all or {}) do
                gone[o] = true
                LIVEOBJ[o], LAST[o], MARK[o] = nil, nil, nil
                if o.destroy then o:destroy() else o:hide() end
            end
            for i = #OBJS, 1, -1 do if gone[OBJS[i]] then table.remove(OBJS, i) end end   -- one pass, not one per frame
            pic_cache[old] = nil
        end
    end
    return set
end
local function pic_set(fam, full)
    if pic.fam == fam then
        if full and not pic.set.full then pic.set = pic_load(fam, true) end
        return
    end
    for _, o in ipairs(pic.set.all) do o:hide() end
    pic.set, pic.fam, pic.cur = pic_load(fam, full), fam, nil
    if #pic.set.all == 0 then while pic.set.q and pic.set.q[1] and #pic.set.all == 0 do pic_step(pic.set) end end
end
local function pic_hide() pic.on = false; pic.cur = nil; for _, o in ipairs(pic.set.all) do o:hide() end end
-- only the frame on screen is moved; the others are put in place when their turn comes (moving all
-- 40 hidden frames on every redraw made dragging the panel lag)
local function frame_at(o)
    local l = LAST[o]
    if not l then return end
    if l.x ~= pic.x or l.y ~= pic.y then o:pos(pic.x, pic.y); l.x, l.y = pic.x, pic.y end
    if l.w ~= pic.size then o:size(pic.size, pic.size); l.w = pic.size end
end
local function pic_place(x, y, size)
    pic.x, pic.y, pic.size, pic.on = x, y, size, true
    if pic.cur then frame_at(pic.cur) end
end
local function pic_show(o)
    if o == pic.cur then return end
    if o then frame_at(o) end
    if pic.cur then pic.cur:hide() end
    if o then o:show() end
    pic.cur = o
end

-- the kill celebration (death, "Victoire!", "Complete") and the "New Objective!" banner that follows
local CELE_LEN, NOBJ_LEN = 5.6, 2.8

local LIVE = {dist = true, dsub = true, here = true, map = true, mapbg = true, foot = true, lg3 = true}
-- the zone map as last placed: where it is, which map image shows, which player marker shows
local mapv = {on = false, x = 0, y = 0, size = 0, m = nil, me = nil, lg = nil, blank = false}
local function hide_all(keep_live)
    if not ui.built then return end
    for k, o in pairs(ui) do
        if type(o) == 'table' and o.hide and not (keep_live and LIVE[k]) then o:hide() end
    end
    for _, list in ipairs({ui.foldfr, ui.picfr, ui.border, ui.inner, ui.route, ui.rnum, ui.dhead, ui.corner, ui.mapfr, ui.dinner, ui.dframe, ui.dtab, ui.bigin, ui.bigfr}) do for _, o in ipairs(list) do o:hide() end end
    for _, t in ipairs(ui.phead) do t:hide() end
    for _, b in ipairs(ui.boxes or {}) do
        b.bg:hide()
        for _, list in ipairs({b.gold, b.dark, b.dot}) do for _, o in ipairs(list) do o:hide() end end
    end
    for _, o in ipairs(ui.vl or {}) do o:hide() end
    if ui.pring then ui.pring:hide() end
    for _, o in ipairs(ui.spk or {}) do o:hide() end
    for _, r in ipairs(ui.party) do r.name:hide(); r.count:hide(); r.arm:hide(); for _, p in ipairs(r.pips) do p:hide() end end
    for _, r in ipairs(ui.rows) do r.num:hide(); r.name:hide(); r.zone:hide() end
    for _, r in ipairs(ui.drows) do r.name:hide(); r.prog:hide() end
    if not keep_live then
        for i = 0, 35 do ui.arrow[i]:hide(); ui.me[i]:hide(); ui.bigme[i]:hide() end
        arrow_shown = nil; pic_hide(); mapv.on = false; mapv.me = nil
    end
end

-- Windower draws objects in the order they were made, so another addon's newer text (buff timers...)
-- lands on top of the panel. Making the panel's objects again puts it back on top: done after each
-- zone (while it's hidden anyway) and when you click the panel.
local function raise_all()
    if not ui.built then return end
    hide_all()
    for _, o in ipairs(OBJS) do if o.destroy then o:destroy() end end
    OBJS = {}; MARK = {}; LIVEOBJ = {}; LAST = {}; BASEA = {}; BASE = {}
    for k in pairs(ui) do ui[k] = nil end
    ui.built = false
    pic_cache, pic_order = {}, {}
    pic.fam, pic.set, pic.cur, pic.on = false, {all = {}, q = {}}, nil, false
    arrow_shown = nil; mapv.on = false; mapv.me = nil; mapv.lg = nil
    mapv.path, mapv.bigpath, mapv.bigme, mapv.bigr = nil, nil, nil, nil   -- new map pictures: set their texture again
end

local function place(o, x, y, w, h)
    local l = LAST[o] or {}
    if l.x ~= x or l.y ~= y then o:pos(x, y); l.x, l.y = x, y end
    if l.w ~= w or l.h ~= h then o:size(w, h); l.w, l.h = w, h end
    if not o:visible() then o:show() end
    MARK[o] = FRAME
end
local function put(t, str, x, y, r, g, b)
    if t == ui.tip and not t:visible() then t = renew_tip() end    -- appearing: made fresh, so it sits on top
    local l = LAST[t] or {}
    if l.t ~= str then t:text(str); l.t = str end
    if l.x ~= x or l.y ~= y then t:pos(x, y); l.x, l.y = x, y end
    local c = (r or 255) * 65536 + (g or 255) * 256 + (b or 255)
    if l.c ~= c then t:color(r or 255, g or 255, b or 255); l.c = c end
    if BASE[t] then
        local z = math.max(6, math.floor(BASE[t] * S + 0.5))
        if l.z ~= z then t:size(z); l.z = z end
    end
    if not t:visible() then t:show() end
    MARK[t] = FRAME
end
-- text width, estimated from its size (Windower can't measure text before it's drawn)
local function textw(t, str, bold)
    return #str * (BASE[t] or 9) * S * (bold and 0.72 or 0.6)
end
local function cput(t, str, cx, y, r, g, b, bold)
    put(t, str, math.floor(cx - textw(t, str, bold) / 2), y, r, g, b)
end
local function sweep()
    for _, o in ipairs(OBJS) do
        if MARK[o] ~= FRAME and not LIVEOBJ[o] and o:visible() then o:hide() end
    end
end
-- a frame of four thin bars around a box
local function frame(bars, x, y, w, h, t)
    place(bars[1], x, y, w, t); place(bars[2], x, y + h - t, w, t)
    place(bars[3], x, y, t, h); place(bars[4], x + w - t, y, t, h)
end

-- a section box: dark fill, a gold line with a dark line inside it, small gold studs in the corners
local function box(b, x, y, w, h)
    place(b.bg, x, y, w, h)
    frame(b.gold, x, y, w, h, s(1))
    frame(b.dark, x + s(1), y + s(1), w - s(2), h - s(2), s(1))
    local d = s(3)
    place(b.dot[1], x - s(1), y - s(1), d, d); place(b.dot[2], x + w - d + s(1), y - s(1), d, d)
    place(b.dot[3], x - s(1), y + h - d + s(1), d, d); place(b.dot[4], x + w - d + s(1), y + h - d + s(1), d, d)
end

local function wrap(str, width)
    local lines, line = {}, ''
    for word in str:gmatch('%S+') do
        if #line + #word + 1 > width and #line > 0 then lines[#lines + 1] = line; line = word
        else line = (#line > 0 and line .. ' ' or '') .. word end
    end
    if #line > 0 then lines[#lines + 1] = line end
    return lines
end
local function trunc(str, n) return #str > n and (str:sub(1, n - 1) .. '...') or str end

local track_y = nil      -- top of the tracker box, for the arrow ticker

local function in_zone(f)
    local info = windower.ffxi.get_info()
    return info and f.zone_id and info.zone == f.zone_id
end

-- distance and arrow: from you to the footprints (their live position once loaded)
local function aim(f)
    local me = windower.ffxi.get_mob_by_target('me')
    if not me then return nil end
    local tx, ty = f.x, f.y
    local live = f.npc and windower.ffxi.get_mob_by_id(f.npc)
    if live and live.x and not (live.x == 0 and live.y == 0) then tx, ty = live.x, live.y end
    if not tx then return nil end
    local dx, dy = tx - me.x, ty - me.y
    local d = math.sqrt(dx * dx + dy * dy)
    -- heading to the target in the game's facing convention (0 = east, turning clockwise)
    local want = -math.atan2(dy, dx)
    local rel = want - (me.facing or 0)
    while rel < 0 do rel = rel + 2 * math.pi end
    while rel >= 2 * math.pi do rel = rel - 2 * math.pi end
    local idx = math.floor(rel / (2 * math.pi) * 36 + 0.5) % 36      -- arrows/NN.png turn 10 degrees clockwise each
    local oct = math.floor(((math.atan2(dy, dx) % (2 * math.pi)) / (math.pi / 4)) + 0.5) % 8   -- 0 = east, counter-clockwise
    local compass = ({'E', 'NE', 'N', 'NW', 'W', 'SW', 'S', 'SE'})[oct + 1]
    return d, idx, compass
end

-- the zone map: which floor you're on, your marker (pointing where you face) and the footprints
local function big_hide()
    if not ui.bigmap then return end
    ui.bigbg:hide(); ui.bigmap:hide(); ui.bigfoot:hide(); ui.bigt:hide(); ui.bigh:hide()
    for _, o in ipairs(ui.bigin) do o:hide() end
    for _, o in ipairs(ui.bigfr) do o:hide() end
    if mapv.bigme then ui.bigme[mapv.bigme]:hide(); mapv.bigme = nil end
    mapv.bigr = nil
end
local function map_hide()
    for i = 0, 35 do ui.me[i]:hide() end
    mapv.me = nil
    ui.foot:hide()
    big_hide()
end
-- the big map: the whole floor you're on, beside the panel (left, or right when there's no room or the
-- "list is full" box is on the left), with your marker and the footprints. Open until you click it.
local function big_tick(f, me, m, fm, tx, ty, idx)
    local bs = s(st.bigmap or 420)                       -- scroll over it to make it bigger or smaller (saved)
    local ws = windower.get_windower_settings()
    local X, Y, w = st.x, st.y, s(W)
    local left = X - bs - s(16)
    local fly_left = ui.fly and ui.fly.x < X
    local bx = (left >= s(6) and not fly_left) and left or X + w + s(16)
    if bx + bs > (ws.ui_x_res or 1920) - s(6) then bx = left end
    local by = math.max(s(6), math.min(Y, (ws.ui_y_res or 1080) - bs - s(40)))
    local th = s(44)                                     -- title, the help line, then a gap above the map
    place(ui.bigbg, bx, by, bs, bs + th)
    frame(ui.bigin, bx - s(1), by - s(1), bs + s(2), bs + th + s(2), s(1))
    frame(ui.bigfr, bx - s(3), by - s(3), bs + s(6), bs + th + s(6), s(2))
    mapv.bigr = {x = bx - s(3), y = by - s(3), w = bs + s(6), h = bs + th + s(6)}
    local list = MAPS[f.zone_id]
    local title = (list and #list > 1) and ('%s  -  map %d of %d'):format(f.zone, m.id + 1, #list) or f.zone
    put(ui.bigt, title, bx + s(8), by + s(4), 242, 208, 138)
    local help = 'Double-click to close   -   scroll to zoom'
    if fm and fm ~= m then help = ('Footprints: map %d   -   double-click to close'):format(fm.id + 1) end
    put(ui.bigh, help, bx + s(8), by + s(22), 225, 210, 240)
    local my = by + th
    local path = PATH .. ('maps/%d_%d.png'):format(f.zone_id, m.id)
    if path ~= mapv.bigpath then mapv.bigpath = path; ui.bigmap:path(path) end
    place(ui.bigmap, bx, my, bs, bs)
    local function at(mm, x, y)
        local u = math.min(0.99, math.max(0.01, (mm.ox + mm.sx * x) * 2 / 512))
        local v = math.min(0.99, math.max(0.01, (mm.oy + mm.sy * y) * 2 / 512))
        return bx + u * bs, my + v * bs
    end
    local fs, ms = s(20), s(20)
    if fm == m then
        local fx, fy = at(m, tx, ty)
        place(ui.bigfoot, fx - fs / 2, fy - fs / 2, fs, fs)
    else ui.bigfoot:hide() end
    if mapv.bigme and mapv.bigme ~= idx then ui.bigme[mapv.bigme]:hide() end
    mapv.bigme = idx
    local px, py = at(m, me.x, me.y)
    place(ui.bigme[idx], px - ms / 2, py - ms / 2, ms, ms)
end
local function map_tick()
    if not mapv.on then return end
    local f = st.track and FOES[st.track]
    local me = windower.ffxi.get_mob_by_target('me')
    if not f or not me then map_hide(); return end
    local m = map_for(f.zone_id, me.x, me.y, me.z) or mapv.m
    if not m then map_hide(); return end
    -- a floor the map pack only has a blank "NO MAP" sheet for: no map at all, and the panel closes up the gap
    if (m.blank or false) ~= mapv.blank then mapv.blank = m.blank or false; mapv.m = m; mapv.relayout = true; return end
    if m.blank then big_hide(); return end
    local list = MAPS[f.zone_id]
    mapv.m = m
    local tx, ty, tz = f.x, f.y, f.z
    local live = windower.ffxi.get_mob_by_id(f.npc)
    if live and live.x and not (live.x == 0 and live.y == 0) then tx, ty, tz = live.x, live.y, live.z end
    local fm = map_for(f.zone_id, tx, ty, tz)
    -- on the footprints' floor: the close-up around them; on another floor: that whole floor
    local zm = ZOOM[st.track]
    local cx, cy, cw, ch, path = 0, 0, 512, 512, PATH .. ('maps/%d_%d.png'):format(f.zone_id, m.id)
    local vx, vy, vw, vh = mapv.x + (mapv.w - mapv.h) / 2, mapv.y, mapv.h, mapv.h   -- whole floor: square, centred
    if zm and fm == m and zm.map == m.id then
        cx, cy, cw, ch = zm.cx, zm.cy, zm.cw, zm.ch or zm.cw
        path = PATH .. ('maps/zoom_%d.png'):format(st.track)
        vx, vy, vw, vh = mapv.x, mapv.y, mapv.w, mapv.h
    end
    if path ~= mapv.path then mapv.path = path; ui.map:path(path) end
    place(ui.map, math.floor(vx), vy, vw, vh)
    local function at(mm, x, y)
        local u = math.min(0.97, math.max(0.03, ((mm.ox + mm.sx * x) * 2 - cx) / cw))
        local v = math.min(0.97, math.max(0.03, ((mm.oy + mm.sy * y) * 2 - cy) / ch))
        return vx + u * vw, vy + v * vh
    end
    -- footprints first, so your own marker sits on top when you're standing on them
    local fs = s(16)
    if fm == m then
        local fx, fy = at(m, tx, ty)
        place(ui.foot, fx - fs / 2, fy - fs / 2, fs, fs)
    else ui.foot:hide() end
    -- your marker: 0 = up (north) on the map, turning clockwise; the game's facing is 0 = east, clockwise
    local idx = math.floor(((me.facing or 0) + math.pi / 2) / (2 * math.pi) * 36 + 0.5) % 36
    if mapv.me and mapv.me ~= idx then ui.me[mapv.me]:hide() end
    mapv.me = idx
    local ms = s(16)
    local px, py = at(m, me.x, me.y)
    place(ui.me[idx], px - ms / 2, py - ms / 2, ms, ms)
    if mapv.big then big_tick(f, me, m, fm, tx, ty, idx) else big_hide() end
    -- the legend's last line: which map you're on, or where the footprints are
    local lg = ''
    if fm and fm ~= m then lg = ('Footprints: map %d'):format(fm.id + 1)
    elseif list and #list > 1 then lg = ('Map %d of %d'):format(m.id + 1, #list) end
    if lg ~= mapv.lg or not ui.lg3:visible() then
        mapv.lg = lg
        if lg == '' then ui.lg3:hide() else cput(ui.lg3, lg, mapv.lx, mapv.ly, 255, 150, 190) end
    end
end

-- the "list is full" picker, beside the panel (to the left, or to the right when there's no room on the left).
-- One tab per character whose list is full (this one first); the chosen tab lists that character's objectives,
-- the ones without progress first. Picking for another character sends it the pick: only that character removes.
local function draw_full(PX, PY, w)
    local tabs = {}
    if full then tabs[1] = me_name end
    local others = {}
    for nm, p in pairs(party) do if nm ~= me_name and p.full and in_view(nm) then others[#others + 1] = nm end end
    table.sort(others)
    for _, nm in ipairs(others) do tabs[#tabs + 1] = nm end
    if #tabs == 0 then return 0 end
    local who = tabs[1]
    for _, nm in ipairs(tabs) do if nm == ui.ftab then who = nm end end
    ui.ftab = who
    local mine = who == me_name
    local sec = mine and full or party[who].full
    local rows = {}
    if mine then
        for id in pairs(active) do
            local name, goal = obj_name(id)
            rows[#rows + 1] = {id = id, prog = active[id] or 0, goal = goal, name = name}
        end
    else
        for _, r in ipairs(sec.list) do rows[#rows + 1] = r end
    end
    table.sort(rows, function(a, b)
        if (a.prog == 0) ~= (b.prog == 0) then return a.prog == 0 end
        return tostring(a.name) < tostring(b.name)
    end)
    local nrow = math.min(#rows, 30)
    local tab_h = #tabs > 1 and s(20) or 0
    local fh = tab_h + s(38) + s(nrow * DROW) + s(4) + s(22)
    local ws = windower.get_windower_settings()
    local X = PX - w - s(16)
    if X < s(6) then X = PX + w + s(16) end
    local y = math.max(s(6), math.min(PY, (ws.ui_y_res or 1080) - fh - s(6)))
    place(ui.dbg, X, y, w, fh)
    frame(ui.dinner, X - s(1), y - s(1), w + s(2), fh + s(2), s(1))
    frame(ui.dframe, X - s(3), y - s(3), w + s(6), fh + s(6), s(2))
    ui.fly = {x = X - s(3), y = y - s(3), w = w + s(6), h = fh + s(6)}   -- for the mouse: this counts as the panel too
    if #tabs > 1 then
        local tx = X + s(6)
        for i, nm in ipairs(tabs) do
            if i > 6 then break end
            local label = shown_name(nm)
            local tw = s(#label * 7 + 12)
            if nm == who then place(ui.dtabbg, tx - s(2), y + s(2), tw, s(18)) end
            put(ui.dtab[i], label, tx + s(4), y + s(3), nm == who and 255 or 200, nm == who and 214 or 160, nm == who and 120 or 170)
            hot[#hot + 1] = {x = tx - s(2), y = y + s(2), w = tw, h = s(18), key = 'ftab' .. nm, fn = function() ui.ftab = nm; redraw() end}
            tx = tx + tw + s(4)
        end
    end
    local hy = y + tab_h
    local f = FOES[sec.n]
    local whose = mine and 'Records of Eminence' or (shown_name(who) .. "'s Records of Eminence")
    put(ui.dhead[1], whose .. ' list is full (30/30)', X + s(8), hy + s(4), 255, 150, 140)
    put(ui.dhead[2], ('Click one to remove it, then Peculiar Foes %s is set%s.'):format(f and f.r or '?', mine and '' or (' for ' .. shown_name(who))), X + s(8), hy + s(20), 220, 228, 245)
    local ry0 = hy + s(38)
    for i, row in ipairs(rows) do
        if i > 30 then break end
        local ry = ry0 + s((i - 1) * DROW)
        local r = ui.drows[i]
        local id, name, goal, prog = row.id, row.name, row.goal, row.prog
        if sec.confirm == id then place(ui.warn, X + s(3), ry, w - s(6), s(DROW))
        elseif hover == 'del' .. id then place(ui.hov, X + s(3), ry, w - s(6), s(DROW)) end
        if sec.removing == id then put(r.name, 'Removing: ' .. trunc(name, 30), X + s(8), ry + s(1), 255, 214, 120)
        elseif sec.confirm == id then put(r.name, 'Click again to remove: ' .. trunc(name, 26), X + s(8), ry + s(1), 255, 235, 235)
        else put(r.name, trunc(name, 40), X + s(8), ry + s(1), prog == 0 and 230 or 175, prog == 0 and 238 or 185, prog == 0 and 250 or 200) end
        put(r.prog, goal and ('%d/%d'):format(prog, goal) or tostring(prog), X + w - s(58), ry + s(1), prog == 0 and 140 or 255, prog == 0 and 220 or 210, prog == 0 and 150 or 120)
        hot[#hot + 1] = {x = X, y = ry, w = w, h = s(DROW), key = 'del' .. id, fn = function()
            if sec.removing then return end
            if sec.confirm ~= id then sec.confirm = id; redraw(); return end
            sec.removing = id
            if mine then
                inject(id, false)
                msg(('Removing "%s"...'):format(name))
                share_full()
            else
                windower.send_ipc_message(('pfoes fullpick %s %d'):format(who, id))
                msg(('Removing "%s" for %s...'):format(name, shown_name(who)))
            end
            redraw()
        end}
    end
    local cy = ry0 + s(nrow * DROW) + s(4)
    put(ui.cancel, 'Cancel', X + s(8), cy, 255, 214, 120)
    hot[#hot + 1] = {x = X, y = cy, w = s(80), h = s(18), key = 'cancel', fn = function()
        if mine then full = nil; share_full()
        else windower.send_ipc_message('pfoes fullcancel ' .. who); party[who].full = nil end
        redraw()
    end}
    return cy + s(22) - y
end

local draw_panel
redraw = function()
    if not st then return end
    build()
    FRAME = FRAME + 1
    draw_panel()
    if st.shown then sweep() end
end
draw_panel = function()
    S = st.size or 1
    hot = {}
    if not st.shown or st.snooze then hide_all(); panel_h = 0; return end
    if zoning then hide_all(); panel_h = 0; return end
    local folded = is_folded()
    local X, Y = st.x, st.y
    local w = s(W)
    local y = Y

    -- header (also the fold button)
    place(ui.head, X, y, w, s(28))
    put(ui.title, 'Peculiar Foes', X + s(10), y + s(4), 242, 208, 138)
    local c = 0 for _ in pairs(st.done) do c = c + 1 end
    -- Sync: this character's layout is copied by the others when they load
    local shov = hover == 'sync'
    if folded then
        -- folded bar: Auto (fold outside the foe's zone) and Snooze (hide until next month)
        local ahv, zhv = hover == 'auto', hover == 'snooze'
        if st.townfold then put(ui.sync, 'Auto', X + w - s(168), y + s(6), ahv and 255 or 140, ahv and 236 or 230, ahv and 180 or 150)
        else put(ui.sync, 'Auto', X + w - s(168), y + s(6), ahv and 230 or 150, ahv and 210 or 130, ahv and 240 or 170) end
        hot[#hot + 1] = {x = X + w - s(172), y = y, w = s(36), h = s(28), key = 'auto', fn = function()
            st.townfold = not st.townfold; peek = false; save(); redraw()
            msg(st.townfold and 'Auto on: the panel stays folded except in your current foe\'s zone (or Upper Jeuno for Elijah).'
                or 'Auto off: the panel stays as you leave it.')
        end}
        put(ui.ptog, 'Hide', X + w - s(124), y + s(6), zhv and 255 or 190, zhv and 236 or 170, zhv and 180 or 210)
        hot[#hot + 1] = {x = X + w - s(134), y = y, w = s(54), h = s(28), key = 'snooze', fn = function()
            st.snooze, st.snooze_n = month_key(), done_count(); save(); redraw()
            msg('Hidden until the next monthly update (it comes back as the title bar). Type //pfoes to bring it back sooner.')
            if st.sync then windower.send_ipc_message('pfoes vis snooze') end   -- the Sync character hides everyone's
        end}
    elseif st.sync then put(ui.sync, 'Sync', X + w - s(168), y + s(6), shov and 255 or 140, shov and 236 or 230, shov and 180 or 150)
    else put(ui.sync, 'Sync', X + w - s(168), y + s(6), shov and 230 or 150, shov and 210 or 130, shov and 240 or 170) end
    if not folded then hot[#hot + 1] = {x = X + w - s(172), y = y, w = s(36), h = s(28), key = 'sync', fn = function()
        st.sync = not st.sync
        if st.sync then msg('Layout sync on: your other characters copy this panel\'s size, position and open sections now and whenever they load.')
        else write_layout(false); msg('Layout sync off: each character keeps its own layout.') end
        save(); redraw()
        if st.sync then windower.send_ipc_message('pfoes layout') end   -- the others take it straight away
    end} end
    if not folded then put(ui.ptog, 'Party', X + w - s(126), y + s(6), st.party_open and 255 or 190, st.party_open and 160 or 160, st.party_open and 200 or 190) end
    if c >= 15 then put(ui.count, '15/15', X + w - s(74), y + s(5), 255, 214, 122)
    else put(ui.count, ('%d/15'):format(c), X + w - s(74), y + s(5), 255, 150, 190) end
    -- minimise / restore: everything under the header folds away, the header stays (and still drags)
    local bs = s(18)
    local bx, by = X + w - bs - s(6), y + s(5)
    local hov = hover == 'fold'
    place(ui.foldbg, bx, by, bs, bs)
    frame(ui.foldfr, bx, by, bs, bs, s(1))
    put(ui.fold, folded and '+' or '-', bx + s(folded and 4 or 6), by + s(folded and 0 or -1), hov and 255 or 242, hov and 236 or 208, hov and 180 or 138)
    hot[#hot + 1] = {x = bx - s(4), y = y, w = bs + s(10), h = s(28), key = 'fold', fn = function()
        if folded and not st.folded then peek = true            -- folded by Auto: open it until the next zone
        elseif folded then st.folded, st.autofolded = false, nil; peek = true
        else st.folded = true; peek = false end
        save(); redraw()
    end}
    if not folded then hot[#hot + 1] = {x = X + w - s(132), y = y, w = s(50), h = s(28), key = 'ptog', fn = function() st.party_open = not st.party_open; save(); redraw() end} end
    -- hover help
    local tip
    if hover == 'sync' then
        tip = st.sync and 'Sync is ON\nYour other characters copy this panel\'s size,\nposition and open sections when they load.\nClick to turn it off.'
            or 'Sync is off\nClick to share this panel\'s size, position and\nopen sections: your other characters copy\nthem when they load.'
    elseif hover == 'ptog' then
        tip = st.party_open and 'Party\nShows each party member\'s progress, I to XV.\nClick to hide it.'
            or 'Party\nShow each party member\'s progress, I to XV.\nClick to show it.'
    elseif hover == 'fold' then
        tip = folded and 'Click to open the panel again' or 'Minimise: fold the panel down to this bar'
    elseif hover == 'auto' then
        tip = st.townfold and 'Auto is ON\nThe panel stays folded except in your current\nfoe\'s zone (or Upper Jeuno for Elijah).\nClick to turn it off.'
            or 'Auto is off\nClick to keep the panel folded except in your\ncurrent foe\'s zone (or Upper Jeuno for Elijah).'
    elseif hover == 'snooze' then
        tip = 'Hide\nHide the panel until the next monthly update,\nwhen it comes back as this bar.\nType //pfoes to bring it back sooner.'
    end
    if tip then
        local tw = 0
        for line in tip:gmatch('[^\n]+') do tw = math.max(tw, textw(ui.tip, line)) end
        put(ui.tip, tip, math.max(X, X + w - math.floor(tw) - s(16)), y + s(30), 232, 222, 244)
    end
    y = y + s(28)

    ui.fly = nil
    draw_full(X, Y, w)
    if folded then
        -- minimised: just the header in its border; the picture, map and arrow stop drawing
        mapv.on = false; map_hide(); ui.map:hide()
        pic_hide()
        panel_h = s(28)
        frame(ui.inner, X - s(1), Y - s(1), w + s(2), panel_h + s(2), s(1))
        frame(ui.border, X - s(3), Y - s(3), w + s(6), panel_h + s(6), s(2))
        local cs = s(24)
        place(ui.corner[1], X - s(6), Y - s(6), cs, cs); place(ui.corner[2], X + w + s(6) - cs, Y - s(6), cs, cs)
        place(ui.corner[3], X - s(6), Y + panel_h + s(6) - cs, cs, cs); place(ui.corner[4], X + w + s(6) - cs, Y + panel_h + s(6) - cs, cs, cs)
        return
    end

    local list_h = 0
    do
        -- the list: just the foe you're on (a just-finished one fades out); the line at the bottom opens
        -- the ones still to go and, separately, the finished ones
        local rows, ndone, ntogo = {}, 0, 0
        local fade_a = 1
        if lfade then fade_a = 1 - math.min(1, (os.clock() - lfade.t) / 1.2) end
        local all_pending = st.showpending or not st.track
        -- the foe on the panel: while its kill celebration plays, still the one that just died, so its row
        -- stays put (as "Completed") and swaps for the next foe in the same spot - nothing jumps
        local cur = (cele and not cele.demo and cele.n) or st.track
        for i in ipairs(FOES) do
            if st.done[i] then ndone = ndone + 1 elseif i ~= cur then ntogo = ntogo + 1 end
            local keep
            if st.done[i] then keep = st.showdone or i == cur or (lfade and lfade.n == i and not cele)
            else keep = (i == cur) or all_pending end
            if keep then rows[#rows + 1] = i end
        end
        for j, i in ipairs(rows) do
            local f = FOES[i]
            local ry = y + s(3) + s((j - 1) * ROW)
            local done = st.done[i]
            if cur == i then place(ui.sel, X + s(3), ry, w - s(6), s(ROW)) end
            if hover == 'row' .. i then place(ui.hov, X + s(3), ry, w - s(6), s(ROW)) end
            local r = ui.rows[j]
            local dim = done and 0.45 or 1
            if i == cur then dim = 1
            elseif lfade and lfade.n == i and not st.showdone then dim = 0.45 * fade_a + 0.05 end
            put(r.num, f.r, X + s(10), ry + s(2), math.floor(230 * dim), math.floor(190 * dim), math.floor(120 * dim))
            put(r.name, f.foe, X + s(46), ry + s(2), math.floor(232 * dim), math.floor(220 * dim), math.floor(245 * dim))
            if done then put(r.zone, 'Completed', X + s(237), ry + s(3), math.floor(255 * math.max(dim, 0.45)), math.floor(214 * math.max(dim, 0.45)), math.floor(122 * math.max(dim, 0.45)))
            else put(r.zone, f.zone, X + s(206), ry + s(3), 180, 160, 205) end
            hot[#hot + 1] = {x = X, y = ry, w = w, h = s(ROW), key = 'row' .. i, fn = function() set_everywhere(i) end}
        end
        local ny = y + s(3) + s(#rows * ROW)
        if ntogo + ndone == 0 and #rows == 0 then
            cput(ui.ltog, 'All fifteen done this month', X + w / 2, ny + s(2), 255, 214, 122, true)
            ny = ny + s(ROW)
        elseif ntogo + ndone > 0 then
            -- two toggles side by side: [+ 8 to go]   [+ 6 completed]
            local half = w / 2
            if ntogo > 0 and st.track then
                local l1 = st.showpending and '-  hide the rest' or ('+  %d to go'):format(ntogo)
                cput(ui.ltog, l1, X + (ndone > 0 and half / 2 or half), ny + s(2), 200, 170, 120, true)
                hot[#hot + 1] = {x = X, y = ny, w = ndone > 0 and half or w, h = s(ROW), key = 'ltog',
                    fn = function() st.showpending = not st.showpending; save(); redraw() end}
            end
            if ndone > 0 then
                local l2 = st.showdone and '-  hide completed' or ('+  %d completed'):format(ndone)
                local only = not (ntogo > 0 and st.track)
                cput(ui.ltog2, l2, X + (only and half or half * 1.5), ny + s(2), 255, 214, 122, true)
                hot[#hot + 1] = {x = only and X or X + half, y = ny, w = only and w or half, h = s(ROW), key = 'ltog2',
                    fn = function() st.showdone = not st.showdone; save(); redraw() end}
            end
            ny = ny + s(ROW)
        end
        list_h = ny - y + s(4)
    end

    -- tracker, on a grid: picture on the left; name, zone, map square and distance in one column on the right;
    -- "Getting there" across the full width below, lined up with the picture
    local ty = y + list_h
    local f = st.track and FOES[st.track]
    local lines = f and (STEPS[st.track] or wrap(f.route, 54)) or {}
    local alldone = all_done() and not cele and not nobj
    if alldone and elijah_mode() then f = ELIJAH; lines = {unpack(ELIJAH_STEPS)}
    elseif alldone then f = nil; lines = {} end
    if #lines > 4 then for k = #lines, 5, -1 do lines[k] = nil end end
    local inz = f and in_zone(f) and MAPS[f.zone_id] and true or false
    -- the tracker: the foe's name, its picture big across the panel, then where it is (zone, map square,
    -- arrow and distance on the left, the map on the right), then how to get there
    -- options (//pfoes picture | map off): the picture still shows for the kill celebration
    local showpic = not st.nopic or cele ~= nil or nobj ~= nil
    local nav = not st.nonav                              -- the arrow, distance and map
    local PS = showpic and 250 or 0                       -- picture size
    local IY = 32 + (showpic and PS + 10 or 0)            -- top of the info block, under the picture
    local MW, MH = 200, 110                               -- the map slice
    if inz and mapv.zone ~= f.zone_id then mapv.blank = false end   -- a new zone: forget the last one's blank floor first
    local showmap = nav and inz and not mapv.blank
    local rl = IY + (showmap and 264 or nav and 108 or 48)    -- where the "Getting there" box starts
    local resting = not f and alldone                     -- Psyches collected: just the picture and a line or two
    local th = f and s(rl + 24 + #lines * 17 + 8 + 10 + (f.elijah and 22 or 0)) or resting and s(32 + 250 + 54) or s(40)
    place(ui.trk, X, ty, w, th)
    place(ui.line, X, ty, w, s(2))
    track_y = ty

    -- party: every character running the addon, one pip per foe they've finished
    local py0 = ty + th
    local party_h = 0
    if st.party_open then
        local names = party_names()
        place(ui.pline, X, py0, w, s(2))
        put(ui.ptitle, 'Party', X + s(10), py0 + s(3), 242, 208, 138)
        -- I to XV over the pip columns, staggered on two lines (odd above, even below) so the long ones don't touch
        local CW = {I = 2.4, V = 4.2, X = 4.2}
        for k = 1, 15 do
            local rn = FOES[k].r
            local wpx = 0
            for ch in rn:gmatch('.') do wpx = wpx + (CW[ch] or 4) end
            local cx = X + s(84) + s((k - 1) * 13) + s(6)
            put(ui.phead[k], rn, cx - math.floor(wpx * S / 2 + 0.5), py0 + s(k % 2 == 1 and 6 or 15), 230, 190, 120)
        end
        local nunset = 0
        pic.pulsing = false               -- (kept in pic: the big redraw is at Lua's 60-upvalue limit)
        for i, name in ipairs(names) do
            if i > 6 then break end
            local p = party[name]
            local r = ui.party[i]
            local ry = py0 + s(32) + s((i - 1) * 18)
            local flash = p.flash and os.clock() - p.flash < 5
            if p.alert then put(r.name, trunc(shown_name(name), 9), X + s(22), ry, 255, 90, 90)
            else put(r.name, trunc(shown_name(name), 9), X + s(22), ry, flash and 255 or 226, flash and 214 or 214, flash and 120 or 240) end
            local cnt = 0
            for k = 1, 15 do
                local on = p.mask and math.floor(p.mask / 2 ^ (k - 1)) % 2 == 1
                if on then cnt = cnt + 1 end
                local pul = p.pulse
                if pul and pul.demo and pul.k == k and os.clock() - pul.t < 4 then on = true end   -- //pfoes demo lights it for the pulse only
                local pip = r.pips[k]
                if pip.on ~= on then pip:path(PATH .. 'ui/' .. (on and 'pip_on.png' or 'pip_off.png')); pip.on = on end
                local pz = s(12)
                if pul and pul.k == k and os.clock() - pul.t < 4 then
                    -- just completed: the pip throbs and a gold ring spreads out from it
                    local age = os.clock() - pul.t
                    local beat = 0.5 + 0.5 * math.abs(math.sin(age * 5.5))
                    pz = s(12 + 8 * beat * math.max(0, 1 - age / 4))
                    local ring = (age % 1.0) / 1.0
                    local rz = s(14 + 26 * ring)
                    place(ui.pring, X + s(84) + s((k - 1) * 13) + s(6) - math.floor(rz / 2), ry + s(7) - math.floor(rz / 2), rz, rz)
                    ui.pring:alpha(math.floor(200 * (1 - ring) * math.max(0, 1 - age / 4)))
                    pic.pulsing = true
                end
                place(pip, X + s(84) + s((k - 1) * 13) + s(6) - math.floor(pz / 2), ry + s(7) - math.floor(pz / 2), pz, pz)
            end
            if p.alert then put(r.count, '! ' .. (FOES[p.alert.n] and FOES[p.alert.n].r or '?'), X + w - s(42), ry, 255, 90, 90)
            else put(r.count, ('%d/15'):format(cnt), X + w - s(42), ry, 255, cnt == 15 and 214 or 150, cnt == 15 and 120 or 190) end
            -- is their current foe set in their RoE? green = yes, red = no, grey = can't tell yet / nothing to set
            local a = p.armed or 2
            if a ~= 2 then nunset = nunset + (a == 0 and 1 or 0) end
            put(r.arm, '\226\151\143', X + s(8), ry - s(2), a == 1 and 90 or a == 0 and 255 or 120, a == 1 and 235 or a == 0 and 70 or 110, a == 1 and 120 or a == 0 and 80 or 130)
            hot[#hot + 1] = {x = X + s(4), y = ry - s(2), w = s(16), h = s(16), key = 'parm' .. i, who = name}
        end
        -- Set all: everyone whose current foe isn't in their RoE list sets it
        local shv = hover == 'setall'
        if nunset > 0 then put(ui.setall, ('Set all (%d)'):format(nunset), X + s(10), py0 + s(18), 255, shv and 236 or 110, shv and 180 or 100)
        else put(ui.setall, 'Set all', X + s(10), py0 + s(18), shv and 230 or 150, shv and 210 or 140, shv and 240 or 170) end
        hot[#hot + 1] = {x = X + s(4), y = py0 + s(16), w = s(72), h = s(14), key = 'setall', fn = function()
            windower.send_ipc_message(('pfoes setall %s %s'):format(me_name or '', st.link or 'party')); set_mine_staggered()
            msg(nunset > 0 and 'Setting the current foe on every character that hasn\'t got it in their RoE list.' or 'Everyone already has their current foe set.')
        end}
        party_h = s(32) + s(math.min(#names, 6) * 18) + s(6)
        local ptip
        if hover == 'setall' then
            ptip = 'Set all\nEvery character whose current foe isn\'t in their\nRecords of Eminence list sets it, one at a time.'
        elseif hover and hover:find('^parm') then
            ptip = 'Green: their current foe is set in RoE\nRed: it isn\'t set - click Set all\nGrey: not known yet (zone or reload that\ncharacter) or nothing left to set'
        end
        if ptip then
            local tw = 0
            for line in ptip:gmatch('[^\n]+') do tw = math.max(tw, textw(ui.tip, line)) end
            put(ui.tip, ptip, X + math.floor((w - tw) / 2) - 6, py0 + party_h + s(4), 232, 222, 244)   -- centred under the party list
        end
    end

    -- all fifteen done this month: the seal at the bottom
    local seal_h = 0
    if c >= 15 and not (st.psyche == month_key() and not cele and not nobj) then
        local sy = py0 + party_h
        place(ui.sline, X, sy, w, s(2))
        local sz = s(104)
        place(ui.seal, X + math.floor((w - sz) / 2), sy + s(8), sz, sz)
        local t1, t2 = 'All fifteen Peculiar Foes slain', st.psyche == month_key() and 'Psyches collected. See you next month' or 'Elijah awaits in Upper Jeuno (F-6)'
        put(ui.sealt, t1, X + math.floor((w - s(#t1 * 6.6)) / 2), sy + s(116), 255, 214, 122)
        put(ui.sealt2, t2, X + math.floor((w - s(#t2 * 4.9)) / 2), sy + s(134), 222, 210, 238)
        seal_h = s(154)
    end
    panel_h = (py0 + party_h + seal_h) - Y
    place(ui.bg, X, Y + s(28), w, panel_h - s(28))
    frame(ui.inner, X - s(1), Y - s(1), w + s(2), panel_h + s(2), s(1))     -- dark edge, then the gold border
    frame(ui.border, X - s(3), Y - s(3), w + s(6), panel_h + s(6), s(2))
    local cs = s(24)
    place(ui.corner[1], X - s(6), Y - s(6), cs, cs); place(ui.corner[2], X + w + s(6) - cs, Y - s(6), cs, cs)
    place(ui.corner[3], X - s(6), Y + panel_h + s(6) - cs, cs, cs); place(ui.corner[4], X + w + s(6) - cs, Y + panel_h + s(6) - cs, cs, cs)
    if not f then
        mapv.on = false; map_hide(); ui.map:hide(); ui.mapbg:hide(); ui.lg3:hide()
        if resting then
            -- the month is finished: Elijah's picture, and a word that it's all done
            local psz = s(250)
            local px, py = X + math.floor((w - psz) / 2), ty + s(32)
            place(ui.picbg, px, py, psz, psz)
            frame(ui.picfr, px, py, psz, psz, 1)
            pic_set(nil); pic_hide()
            local sz = s(176)                                 -- the completion seal where the picture was
            place(ui.rseal, px + math.floor((psz - sz) / 2), py + math.floor((psz - sz) / 2), sz, sz)
            cput(ui.t1, 'Monthly objectives complete', X + w / 2, ty + s(9), 255, 214, 122, true)
            cput(ui.sealt, 'All fifteen Peculiar Foes slain', X + w / 2, py + psz + s(10), 255, 214, 122, true)
            cput(ui.t3, 'Psyches collected - they return next month.', X + w / 2, py + psz + s(30), 200, 185, 225)
            return
        end
        pic_set(nil); pic_hide()
        put(ui.t1, 'Click a foe to set it and track it.', X + s(10), ty + s(10), 200, 220, 255)
        return
    end
    if showpic then
        local psz = s(PS)
        local px, py = X + math.floor((w - psz) / 2), ty + s(32)
        place(ui.picbg, px, py, psz, psz)
        frame(ui.picfr, px, py, psz, psz, 1)
        pic_set(f.fam, inz or cele ~= nil)
        if #pic.set.all > 0 then
            pic_place(px, py, psz)
            if not pic.cur then pic_show(pic.set.idl[1] or pic.set.all[1]) end   -- show a frame now, not on the next tick
            local nx = next_undone(st.track)
            if nx and FOES[nx].fam then pic_load(FOES[nx].fam) end       -- the next foe's picture, ready and hidden
        else pic_hide(); put(ui.picno, f.r, px + psz / 2 - s(#f.r * 6), py + psz / 2 - s(14), 200, 70, 140) end
    else pic_hide() end
    local title = f.elijah and 'Elijah  -  Voracious Psyches' or ('%s  %s'):format(f.r, trunc(f.foe, 34))
    put(ui.t1, title, X + math.floor((w - s(#title * 7.2)) / 2), ty + s(9), 242, 208, 138)
    -- everything under the picture is centred: zone, map square, arrow and distance, map, legend, route
    local iy = ty + s(IY)
    local cx = X + w / 2
    local bx0, bw0 = X + s(12), w - s(24)
    box(ui.boxes[1], bx0, iy, bw0, s(40))                         -- where: zone and map square
    cput(ui.t2, trunc(f.zone, 28), cx, iy + s(5), 222, 210, 238)
    cput(ui.t3, trunc(f.grid, 34), cx, iy + s(22), 170, 150, 195)
    if nav then box(ui.boxes[2], bx0, iy + s(48), bw0, s(52)) end    -- which way: arrow and distance / travel to
    box(ui.boxes[3], bx0, ty + s(rl), bw0, s(24 + #lines * 17 + 8)) -- how to get there
    if f.elijah then
        -- once you've had your Psyches: click, and the panel rests until the next monthly update
        local cy = ty + s(rl + 24 + #lines * 17 + 8 + 6)
        local hv = hover == 'psyche'
        cput(ui.collect, 'Collected them?  Click here', cx, cy, hv and 255 or 200, hv and 236 or 180, hv and 180 or 225, true)
        hot[#hot + 1] = {x = X + s(60), y = cy - s(2), w = w - s(120), h = s(18), key = 'psyche', fn = function()
            st.psyche, st.psyche_t = month_key(), os.time(); save(); redraw(); fold_later()
            msg('Enjoy the Psyches. The panel rests until the Peculiar Foes come back with the next monthly update.')
        end}
    end
    cput(ui.rlabel, 'Getting there', cx, ty + s(rl + 5), 242, 208, 138, true)
    -- the steps as a numbered list, left-aligned in a block that's centred under the picture
    local bw, n = 0, 0
    for _, line in ipairs(lines) do
        local text = line:gsub('^or ', ''):gsub('^! ', '')
        bw = math.max(bw, s(18) + textw(ui.route[1], text))
    end
    local bx = math.floor(cx - bw / 2)
    for i, line in ipairs(lines) do
        local ly = ty + s(rl + 24) + s((i - 1) * 17)
        if line:sub(1, 3) == 'or ' then
            put(ui.rnum[i], 'or', bx - s(2), ly + s(1), 170, 150, 195)
            put(ui.route[i], line:sub(4), bx + s(18), ly, 185, 170, 210)
        elseif line:sub(1, 2) == '! ' then
            put(ui.rnum[i], '!', bx + s(4), ly, 255, 150, 190)
            put(ui.route[i], line:sub(3), bx + s(18), ly, 255, 170, 200)
        else
            n = n + 1
            put(ui.rnum[i], tostring(n), bx + s(3), ly, 242, 208, 138)
            put(ui.route[i], line, bx + s(18), ly, 232, 222, 244)
        end
    end
    if inz and nav and mapv.blank then
        -- keep watching which floor you're on, so the map comes back when you walk onto a mapped one
        mapv.on = true
        if mapv.zone ~= f.zone_id or mapv.track ~= st.track then mapv.zone, mapv.track, mapv.m = f.zone_id, st.track, nil end
        map_tick()
        map_hide(); ui.map:hide(); ui.lg3:hide()
    elseif inz and nav then
        local mw, mh = s(MW), s(MH)
        local mx, my = X + math.floor((w - mw) / 2), iy + s(110)
        place(ui.mapbg, mx, my, mw, mh)
        frame(ui.mapfr, mx - s(2), my - s(2), mw + s(4), mh + s(4), s(2))
        -- legend under the map: [you] You   [footprints] Footprints, then which map
        local ly = my + mh + s(8)
        local w1, w2 = s(17) + textw(ui.lg1, 'You', true), s(17) + textw(ui.lg2, 'Footprints', true)
        local lx = math.floor(cx - (w1 + s(16) + w2) / 2)
        place(ui.lgme, lx, ly + s(1), s(12), s(12)); put(ui.lg1, 'You', lx + s(17), ly, 200, 235, 255)
        local lx2 = lx + w1 + s(16)
        place(ui.lgfoot, lx2, ly + s(1), s(12), s(12)); put(ui.lg2, 'Footprints', lx2 + s(17), ly, 255, 214, 122)
        mapv.on, mapv.x, mapv.y, mapv.w, mapv.h, mapv.lx, mapv.ly, mapv.lg = true, mx, my, mw, mh, cx, ly + s(16), nil
        if mapv.zone ~= f.zone_id or mapv.track ~= st.track then mapv.zone, mapv.track, mapv.m = f.zone_id, st.track, nil end
        map_tick()
    else
        mapv.on = false; map_hide()
        ui.map:hide(); ui.mapbg:hide(); ui.lg3:hide()
    end
    table.insert(hot, 1, {x = X, y = ty, w = w, h = th, key = 'trk', fn = function() end})   -- a plain click on the tracker does nothing (it used to rebuild the whole panel to bring it on top, which flashed)
end

-- "Victory!" dropping in letter by letter (as the game's own win banner does), "Hunt Complete" stamped in
-- under it, sparkles; then "New Objective!" sliding in. All over the foe's picture. Runs every frame while it plays.
local VL_W = {73, 48, 62, 53, 66, 57, 61, 52}          -- letter picture widths (V i c t o r y !), 96 tall
local VL_H = {96, 96, 96, 96, 96, 96, 96, 96}
local VL_OVER = 14                                     -- letters overlap this much (their glow)
local function fx_hide()
    ui.band:hide(); ui.streak:hide(); ui.comp:hide(); ui.nobj:hide()
    for _, o in ipairs(ui.vl) do o:hide() end
    for _, o in ipairs(ui.spk) do o:hide() end
end
local function clamp01(v) return v < 0 and 0 or (v > 1 and 1 or v) end
local function ease(v) v = clamp01(v); return 1 - (1 - v) * (1 - v) end
local function fx_put(o, x, y, w, h, a)
    o:pos(math.floor(x + 0.5), math.floor(y + 0.5)); o:size(math.max(1, math.floor(w + 0.5)), math.max(1, math.floor(h + 0.5)))
    o:alpha(math.floor(clamp01(a) * 255 + 0.5))
    if not o:visible() then o:show() end
end
local function fx_tick(now)
    if not ui.built or not st.shown or not track_y then fx_hide(); return end
    local X, w, ty = st.x, s(W), track_y
    local cx = X + w / 2
    if cele then
        local t = now - cele.t
        local fade = 1 - clamp01((t - 4.9) / 0.6)
        local pcy = ty + s(32 + 125)                       -- middle of the picture
        fx_put(ui.band, X + s(4), pcy - s(80), w - s(8), s(160), 0.55 * clamp01((t - 1.0) / 0.3) * fade)
        local k = 0.62 * S
        local total = 0
        for i = 1, 8 do total = total + (VL_W[i] - VL_OVER) * k end
        local x = cx - (total + VL_OVER * k) / 2
        local base = pcy - s(28)
        for i = 1, 8 do
            local p = clamp01((t - 1.3 - 0.08 * (i - 1)) / 0.22)
            local o = ui.vl[i]
            if p <= 0 then o:hide()
            else fx_put(o, x, base - VL_H[i] * k / 2 - (1 - ease(p)) * s(30), VL_W[i] * k, VL_H[i] * k, p * fade) end
            x = x + (VL_W[i] - VL_OVER) * k
        end
        local pc = clamp01((t - 2.15) / 0.18)
        if pc <= 0 then ui.comp:hide()
        else
            local sc = 1.5 - 0.5 * ease(pc)
            local cw, ch = s(230) * sc, s(42) * sc
            fx_put(ui.comp, cx - cw / 2, pcy + s(32) - ch / 2, cw, ch, pc * fade)
        end
        local spots = {{-0.38, -60}, {0.36, -40}, {0.08, 62}}
        for i, sp in ipairs(spots) do
            local ph = t - 2.2 - 0.35 * (i - 1)
            if ph < 0 or fade <= 0 then ui.spk[i]:hide()
            else
                local pulse = math.abs(math.sin(ph * 4.2))
                local sz = s(20 + 26 * pulse)
                fx_put(ui.spk[i], cx + sp[1] * w - sz / 2, pcy + s(sp[2]) - sz / 2, sz, sz, pulse * fade)
            end
        end
        ui.streak:hide(); ui.nobj:hide()
        if t >= CELE_LEN then
            local done = cele; cele = nil; fx_hide()
            if done.nx and not done.demo then st.track = done.nx; save() end
            if redraw then redraw() end              -- the next foe's picture first...
            if done.nx or done.demo then nobj = {t = now}; fx_build() end   -- ...then the banner over it
        end
    elseif nobj then
        local t = now - nobj.t
        local fade = 1 - clamp01((t - 2.2) / 0.6)
        local pin = ease(t / 0.35)
        local pcy = ty + s(32 + 125)
        fx_put(ui.band, X + s(4), pcy - s(34), w - s(8), s(68), 0.55 * clamp01(t / 0.2) * fade)
        local nw, nh = s(232), s(41)            -- fits inside the picture, glow and all
        fx_put(ui.nobj, cx - nw / 2 + (1 - pin) * s(70), pcy - nh / 2, nw, nh, pin * fade)
        local sp = clamp01((t - 0.1) / 0.6)
        if sp > 0 and sp < 1 then fx_put(ui.streak, X + (w - s(160)) * sp, pcy - s(20), s(160), s(40), math.sin(sp * math.pi))
        else ui.streak:hide() end
        for _, o in ipairs(ui.vl) do o:hide() end
        for _, o in ipairs(ui.spk) do o:hide() end
        ui.comp:hide()
        if t >= NOBJ_LEN then nobj = nil; fx_hide() end
    end
end
start_cele = function(n, nx, demo)
    cele = {n = n, t = os.clock(), nx = nx, demo = demo}; nobj = nil
    if ui.built then
        if st and st.track == n and FOES[n] then pic_load(FOES[n].fam, true) end   -- its fall, before the banners
        fx_build()
    end
end
windower.register_event('prerender', function()
    if fadein then
        local f = (os.clock() - fadein.t) / 0.7
        if f >= 1 or cele or nobj then set_all_alpha(1); fadein = nil else set_all_alpha(f) end
    end
    if (cele or nobj) and st then
        if is_folded() then fx_hide() else fx_tick(os.clock()) end
    end
    if lfade and st then
        if os.clock() - lfade.t > 1.2 then lfade = nil end
        if redraw then redraw() end
    end
end)

-- you're fighting this foe: engaged, and your target is it (XV: any of the three)
local function is_foe_name(f, name)
    if not name then return false end
    local tn = name:lower()
    for part in f.foe:lower():gmatch('[^,]+') do
        part = part:gsub('^%s+', ''):gsub('%s+$', '')
        if #part > 0 and tn:find(part, 1, true) then return true end
    end
    return false
end
local function fighting_foe(f)
    local t = windower.ffxi.get_mob_by_target('t')
    return t and is_foe_name(f, t.name) or false
end

-- at the spot with no footprints to examine: is the foe already up, and who has it?
-- nil = footprints are there (nothing to say); {state = 'claimed', who, party, hpp} / {state = 'up', hpp} / {state = 'gone'}
local claim_told = {}
local function foe_status(f)
    if f.elijah or not f.npc then return nil end
    local fp = windower.ffxi.get_mob_by_id(f.npc)
    if fp and fp.valid_target then return nil end
    local best
    for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
        if m.is_npc and m.valid_target and (m.hpp or 0) > 0 and is_foe_name(f, m.name) then
            if not best or (m.claim_id or 0) ~= 0 then best = m end
        end
    end
    if not best then return {state = 'gone'} end
    if (best.claim_id or 0) == 0 then return {state = 'up', hpp = best.hpp} end
    local who = windower.ffxi.get_mob_by_id(best.claim_id)
    local name = who and who.name
    local party = false
    for _, pm in pairs(windower.ffxi.get_party() or {}) do
        if type(pm) == 'table' and pm.name and name and pm.name == name then party = true end
    end
    if name and not party then
        local key = f.r .. ':' .. name
        if not claim_told[key] then
            claim_told[key] = true
            msg(('%s is being fought by %s. Send them a /tell to ask to join their party or alliance.'):format(f.foe, shown_name(name:lower())), 158)
        end
    end
    return {state = 'claimed', who = name, party = party, hpp = best.hpp}
end

-- picture loader: two frames per game frame, the foe on screen first, then the others waiting
windower.register_event('prerender', function()
    if not ui.built then return end
    for _ = 1, 2 do
        local set = (pic.set.q and pic.set.q[1]) and pic.set or nil
        if not set then
            for _, fam in ipairs(pic_order) do
                local c = pic_cache[fam]
                if c and c.q[1] then set = c; break end
            end
        end
        if not set or not pic_step(set) then break end
    end
end)

-- twice a second: is your party fighting the tracked foe (fold to the title bar), and did the in-game party change?
windower.register_event('prerender', function()
    if not st then return end
    local now = os.clock()
    if now < fight.check then return end
    fight.check = now + 0.5
    -- party changes: someone left or (re)joined, so the Party list shows them again with their latest progress
    local names = {}
    for _, pm in pairs(windower.ffxi.get_party() or {}) do
        if type(pm) == 'table' and pm.name then names[#names + 1] = pm.name:lower() end
    end
    table.sort(names)
    local sig = table.concat(names, ',')
    local changed = sig ~= fight.party
    fight.party = sig
    -- your party has the tracked foe claimed: fold; it's gone without a kill (lost, wiped) for 8 s: open again
    local f = st.track and FOES[st.track]
    local was = fight.on
    if f and not cele and in_zone(f) then
        local fs = foe_status(f)
        if fs and fs.state == 'claimed' and fs.party then fight.on, fight.seen = true, now
        elseif fight.on and now - fight.seen > 8 then fight.on = false end
    elseif fight.on and not cele then fight.on = false end
    if (changed or was ~= fight.on) and redraw then redraw() end
end)

-- the arrow, distance and picture frames update a few times a second without rebuilding the panel
local last_aim = 0
windower.register_event('prerender', function()
    if not st or not st.shown or not ui.built or zoning then return end
    local now = os.clock()
    if now - last_aim < 0.1 then return end
    if is_folded() or st.snooze then
        for i = 0, 35 do if ui.arrow[i]:visible() then ui.arrow[i]:hide() end end
        ui.here:hide(); ui.dist:hide(); ui.dsub:hide()
        return
    end
    last_aim = now
    local f = st.track and FOES[st.track]
    if all_done() and not cele and not nobj then f = elijah_mode() and ELIJAH or nil end
    -- picture: falling during the kill celebration, fighting when you're engaged near the footprints,
    -- otherwise standing
    if pic.on and #pic.set.all > 0 then
        local set, k
        local me = windower.ffxi.get_mob_by_target('me')
        local fps = pic.set.fps or {}
        if cele and cele.n == st.track and #pic.set.ded > 0 then
            set = pic.set.ded; k = math.min(#set, math.floor((now - cele.t) * (fps.ded or 9)) + 1)
        elseif f and #pic.set.atk > 0 and me and in_zone(f) and ((aim(f) or 999) < 30 or (me.status == 1 and fighting_foe(f))) then
            set = pic.set.atk; k = math.floor(now * (fps.atk or 9)) % #set + 1
        else
            set = #pic.set.idl > 0 and pic.set.idl or pic.set.all; k = math.floor(now * (fps.idl or 9)) % #set + 1
        end
        pic_show(set[k])
    end
    map_tick()
    for i = 0, 35 do if i ~= arrow_shown and ui.arrow[i]:visible() then ui.arrow[i]:hide() end end
    if not f or st.nonav then
        if arrow_shown then ui.arrow[arrow_shown]:hide(); arrow_shown = nil end
        ui.here:hide(); ui.dist:hide(); ui.dsub:hide(); return
    end
    local X = st.x
    local ty = track_y or st.y
    local cx = X + s(W) / 2
    local top = (st.nopic and not (cele or nobj)) and 32 or (32 + 250 + 10)   -- under the picture, or right under the name
    local ay, asz = ty + s(top + 52), s(44)
    -- arrow and the two lines beside it, centred as one block
    local function block(l1, l2)
        local bw = asz + s(8) + math.max(textw(ui.dist, l1, true), textw(ui.dsub, l2))
        local ax = math.floor(cx - bw / 2)
        return ax, ax + asz + s(8)
    end
    if not in_zone(f) then
        if arrow_shown then ui.arrow[arrow_shown]:hide(); arrow_shown = nil end
        ui.here:hide()
        cput(ui.dsub, 'Travel to', cx, ay + s(4), 170, 150, 195)
        cput(ui.dist, trunc(f.zone, 28), cx, ay + s(19), 255, 150, 190, true)
        return
    end
    local d, idx, compass = aim(f)
    local fs = d and d < 40 and foe_status(f)
    mapv.ask = nil                                       -- the clickable "ask to join" line, while it shows
    if fs then
        -- no footprints here: say what's going on instead (claimed by someone / up / not here)
        local l1, l2, c1
        if fs.state == 'claimed' and fs.party then l1, l2, c1 = 'Your party has it', ('%d%% HP left'):format(fs.hpp or 0), {140, 240, 160}
        elseif fs.state == 'claimed' then
            l1 = 'Claimed by ' .. (fs.who and shown_name(fs.who:lower()) or 'someone')
            l2, c1 = ('%d%% HP  -  click to /tell them'):format(fs.hpp or 0), {255, 170, 90}
            if fs.who then
                -- a click opens the chat line with "/tell <name> " typed in: you write the message and send it
                local tw = textw(ui.dsub, l2)
                mapv.ask = {x = cx - tw / 2 - s(4), y = ay + s(4), w = tw + s(8), h = s(40), who = fs.who}
            end
        elseif fs.state == 'up' then l1, l2, c1 = 'It\'s up, not claimed yet', ('%d%% HP  -  go!'):format(fs.hpp or 0), {255, 214, 122}
        else l1, l2, c1 = 'No footprints here', 'Someone may have it, or it\'s respawning', {255, 150, 190} end
        if arrow_shown then ui.arrow[arrow_shown]:hide(); arrow_shown = nil end
        ui.here:hide()
        cput(ui.dist, l1, cx, ay + s(6), c1[1], c1[2], c1[3], true)
        cput(ui.dsub, l2, cx, ay + s(25), 200, 180, 225)
        return
    end
    if not d then
        if f.elijah then cput(ui.dsub, 'Look for him at', cx, ay + s(4), 170, 150, 195); cput(ui.dist, 'F-6', cx, ay + s(19), 255, 150, 190, true) end
        return
    end
    if d < 6 then
        if arrow_shown then ui.arrow[arrow_shown]:hide(); arrow_shown = nil end
        local sub = f.elijah and 'Talk to Elijah' or 'Examine the footprints'
        local ax, tx = block('You\'re here', sub)
        place(ui.here, ax, ay, asz, asz)
        put(ui.dist, 'You\'re here', tx, ay + s(6), 140, 240, 160)
        put(ui.dsub, sub, tx, ay + s(25), 170, 150, 195)
        return
    end
    ui.here:hide()
    if arrow_shown ~= idx then
        if arrow_shown then ui.arrow[arrow_shown]:hide() end
        arrow_shown = idx
    end
    local DIR = {N = 'north', NE = 'northeast', E = 'east', SE = 'southeast', S = 'south', SW = 'southwest', W = 'west', NW = 'northwest'}
    local l1, l2 = ('%d yalms'):format(math.floor(d + 0.5)), 'to the ' .. DIR[compass]
    local ax, tx = block('000 yalms', 'to the northeast')      -- fixed width, so it doesn't shuffle as the numbers change
    place(ui.arrow[idx], ax, ay, asz, asz)
    put(ui.dist, l1, tx, ay + s(6), 242, 208, 138)
    put(ui.dsub, l2, tx, ay + s(25), 200, 180, 225)
end)

----------------------------------------------------------------------------- mouse: drag anywhere, click rows
local press, drag = nil, nil
local dirty = false        -- the panel needs a redraw; done once per frame, however many mouse moves came in
local last_drag_draw = 0
windower.register_event('prerender', function()
    if mapv.relayout then mapv.relayout = false; dirty = true end
    if pic.pulsing then dirty = true end
    if not dirty then return end
    local now = os.clock()
    if drag and now - last_drag_draw < 0.025 then return end
    dirty = false; last_drag_draw = now; redraw()
end)
local function hit(x, y)
    for i = #hot, 1, -1 do
        local h = hot[i]
        if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then return h end
    end
end
local ctrl_down = false
local function on_panel(x, y)
    if not st or not st.shown or not ui.built then return false end
    local fl = ui.fly
    if fl and x >= fl.x and x < fl.x + fl.w and y >= fl.y and y < fl.y + fl.h then return true end
    local bg = mapv.bigr
    if bg and x >= bg.x and x < bg.x + bg.w and y >= bg.y and y < bg.y + bg.h then return true end
    return x >= st.x - s(3) and x < st.x + s(W) + s(3) and y >= st.y - s(3) and y < st.y + panel_h + s(3)
end

windower.register_event('mouse', function(t, x, y, delta, blocked)
    if blocked or not st then return end
    if t == 0 then                                -- move
        if press then
            if not drag and (math.abs(x - press.x) > 4 or math.abs(y - press.y) > 4) then
                drag = {dx = press.x - st.x, dy = press.y - st.y}
            end
            if drag then st.x, st.y = x - drag.dx, y - drag.dy; dirty = true; return true end
        end
        local h = on_panel(x, y) and hit(x, y)
        local k = h and h.key or nil
        if k ~= hover then hover = k; dirty = true end
    elseif t == 1 then                            -- left down
        if on_panel(x, y) then press = {x = x, y = y}; return true end
    elseif t == 2 then                            -- left up
        if press then
            local was_drag = drag
            press, drag = nil, nil
            if was_drag then save()
            else
                local h = hit(x, y)
                local ask, bg = mapv.ask, mapv.bigr
                local onmap = mapv.on and not mapv.blank and x >= mapv.x and x < mapv.x + mapv.w and y >= mapv.y and y < mapv.y + mapv.h
                if bg and x >= bg.x and x < bg.x + bg.w and y >= bg.y and y < bg.y + bg.h then
                    -- double-click the big map closes it (a single click does nothing)
                    if mapv.bigclick and os.clock() - mapv.bigclick < 0.45 then mapv.bigclick = nil; mapv.big = false; big_hide()
                    else mapv.bigclick = os.clock() end
                elseif onmap then
                    -- double-click the small map: open (or close) the big one
                    if mapv.click and os.clock() - mapv.click < 0.45 then
                        mapv.click = nil; mapv.big = not mapv.big
                        if mapv.big then map_tick() else big_hide() end
                    else mapv.click = os.clock() end
                elseif ask and x >= ask.x and x < ask.x + ask.w and y >= ask.y and y < ask.y + ask.h then
                    windower.chat.input('/tell ' .. ask.who .. ' ')
                elseif h and h.fn then h.fn()
                end   -- a plain click does nothing; the panel comes back on top of other addons by itself after each zone
            end
            return true
        end
    elseif t == 10 then                           -- wheel: Ctrl + wheel over the panel resizes it, otherwise the game gets it
        local bg = mapv.bigr
        if bg and not ctrl_down and x >= bg.x and x < bg.x + bg.w and y >= bg.y and y < bg.y + bg.h then
            -- the wheel over the big map zooms it: the whole map window grows or shrinks (Windower can stretch a
            -- picture but not crop it, so this is the zoom), keeping the corner nearest the panel in place
            local n = (st.bigmap or 420) * (delta > 0 and 1.15 or 1 / 1.15)
            local ws = windower.get_windower_settings()
            local most = math.min(ws.ui_x_res or 1920, (ws.ui_y_res or 1080) - 60) / (st.size or 1)
            n = math.floor(math.max(240, math.min(most, n)) + 0.5)
            if n ~= st.bigmap then st.bigmap = n; save(); map_tick() end
            return true
        end
        if ctrl_down and on_panel(x, y) then
            local n = (st.size or 1) + (delta > 0 and 0.05 or -0.05)
            n = math.floor(math.max(0.5, math.min(2, n)) * 100 + 0.5) / 100
            if n ~= (st.size or 1) then st.size = n; save(); redraw() end
            return true
        end
        return false
    end
end)

-- Ctrl held? (left 29 / right 157) - only this window's own keyboard, so each window sizes its own panel
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then ctrl_down = down end
end)

----------------------------------------------------------------------------- start / commands
local function start()
    if not load_data() then return end
    elijah_load()
    zoning = false
    snooze_wake()
    party = {}
    last_sent = nil
    send_status()
    windower.send_ipc_message('pfoes hello')
    log_seen = false
    read_log(windower.packets.last_incoming(0x112))
    local last = windower.packets.last_incoming(0x111)
    if last then active = {}; read_active(last); recent_new = nil end
    redraw()
end

windower.register_event('load', function() if windower.ffxi.get_info().logged_in then start() end end)
windower.register_event('login', function() coroutine.schedule(start, 3) end)
windower.register_event('logout', function()
    if me_name then windower.send_ipc_message('pfoes bye ' .. me_name) end
    save(); hide_all(); st = nil
end)
windower.register_event('zone change', function()
    peek = false
    snooze_wake()
    coroutine.schedule(function()
        if not zoning then redraw(); return end
        zoning = false
        raise_all()                                   -- back on top of other addons' text
        redraw()
        if not (cele or nobj) then set_all_alpha(0); fadein = {t = os.clock()} end
    end, 1.5)
end)
windower.register_event('unload', function()
    if me_name then windower.send_ipc_message('pfoes bye ' .. me_name) end
    save(); hide_all()
end)

windower.register_event('addon command', function(cmd, arg)
    if require('updatecheck').command(cmd, arg) then return end
    if not st then return end
    cmd = (cmd or ''):lower()
    local n = tonumber(arg)
    if cmd == '' or cmd == 'show' or cmd == 'hide' then
        if st.snooze and cmd ~= 'hide' then st.snooze, st.snooze_n = nil, nil; st.shown = true   -- wake from a snooze
        else st.shown = (cmd == 'show') or (cmd == '' and not st.shown) end
        save(); redraw()
        if st.sync then windower.send_ipc_message(st.shown and 'pfoes vis show' or 'pfoes vis hide') end
    elseif cmd == 'set' and n and FOES[n] then
        set_everywhere(n)
    elseif cmd == 'next' then
        local nx = next_undone(st.track or 0)
        if nx then set_everywhere(nx) else msg('All 15 are done.') end
    elseif cmd == 'track' and n and FOES[n] then
        st.track = n; save(); windower.send_ipc_message(('pfoes track %d %s %s'):format(n, me_name or '', st.link or 'party')); redraw()
    elseif cmd == 'done' and n and FOES[n] then
        st.done[n] = true; save(); redraw()
    elseif cmd == 'undone' and n and FOES[n] then
        st.done[n] = nil; save(); redraw()
    elseif cmd == 'grab' then
        -- record an NPC's look (race, face, gear models) for the picture renderer: //pfoes grab [name], or your target
        local mob = arg and windower.ffxi.get_mob_by_name(arg) or windower.ffxi.get_mob_by_target('t')
        if not mob then msg('Target the NPC (or //pfoes grab <name>) and try again.', 167); return end
        local function dump(v, d)
            d = d or 0
            if type(v) ~= 'table' or d > 3 then return v end
            local o = {}; for k, x in pairs(v) do o[k] = dump(x, d + 1) end; return o
        end
        local info = windower.ffxi.get_info()
        local out = {name = mob.name, zone = info and info.zone, mob = dump(mob)}
        local pk = npc_pkts[mob.index]
        if pk then local h = {}; for i = 1, #pk do h[i] = ('%02X'):format(pk:byte(i)) end; out.pkt0e = table.concat(h, ' ') end
        local fn = DATA .. 'grab_' .. (mob.name or 'npc'):gsub('[^%w]', '_'):lower() .. '.lua'
        local f = io.open(fn, 'w')
        if f then f:write('return ' .. ser(out) .. '\n'); f:close() end
        if mob.name == 'Elijah' then elijah_load(); redraw() end
        msg(('Recorded %s%s. Saved to data/%s'):format(mob.name, pk and '' or ' (no update packet yet: zone out and back in near them, then grab again)', fn:match('[^/\\]+$')))
    elseif cmd == 'demo' then
        if st.track then
            start_cele(st.track, nil, true); play_complete_sound()
            if me_name then   -- your pip in the Party list lights up, throbs and sends out the gold ring (nothing is saved)
                party[me_name] = party[me_name] or {}
                party[me_name].flash, party[me_name].pulse = os.clock(), {k = st.track, t = os.clock(), demo = true}
                if redraw then redraw() end   -- starts the pulse: after this first draw it keeps itself going
            end
            msg('Playing the kill celebration, chime and pip pulse for the tracked foe (nothing is changed).')
        end
    elseif cmd == 'anon' then
        if anon then anon = nil; msg('Party view shows real names again.')
        else anon = {}; msg('Party view shows invented names (only on this window). //pfoes anon again to switch back.') end
        redraw()
    elseif cmd == 'scan' then
        if read_log(windower.packets.last_incoming(0x112)) or log_seen then
            local done, left = {}, {}
            for i, f in ipairs(FOES) do if st.done[i] then done[#done + 1] = f.r else left[#left + 1] = f.r end end
            msg(('From your Records of Eminence: done %s; left %s.'):format(#done > 0 and table.concat(done, ' ') or 'none', #left > 0 and table.concat(left, ' ') or 'none'))
            redraw()
        else
            msg('The game hasn\'t sent the completed list since this loaded. Zone once and I\'ll read it by itself.')
        end
    elseif cmd == 'reset' then
        st.done = {}; save(); redraw(); msg('Done marks cleared.')
    elseif cmd == 'link' then
        if arg == 'party' or arg == 'view' or arg == 'all' then st.link = arg; save() end
        local m = st.link or 'party'
        msg(m == 'all' and 'Linked with every window on this PC running PeculiarFoes, whatever the party.'
            or m == 'view' and 'Party list: your in-game party only. Setting a foe still reaches every window.'
            or 'Linked with your in-game party only: the Party list, and setting a foe, leave out anyone not in your party.')
        msg('//pfoes link party | view | all')
        if redraw then redraw() end
    elseif cmd == 'sync' then
        -- //pfoes sync: share this character's layout with every character now (and keep sharing it); //pfoes sync off: stop
        if arg == 'off' then
            if st.sync then st.sync = false; write_layout(false); save() end
            msg('Layout sync off: each character keeps its own layout.')
        else
            st.sync = true; save()
            windower.send_ipc_message('pfoes layout')
            msg('Layout sync on: your other characters copy this panel\'s size, position and open sections now, and follow it when you move or resize it.')
        end
        if redraw then redraw() end
    elseif cmd == 'picture' or cmd == 'map' or cmd == 'party' or cmd == 'simple' then
        -- what the panel shows (each character its own, Sync copies them): picture / map and arrow / party list,
        -- and simple: just the title bar, while setting the next foe and the party links keep working
        local now_on = (cmd == 'picture' and not st.nopic) or (cmd == 'map' and not st.nonav)
            or (cmd == 'party' and st.party_open) or (cmd == 'simple' and st.simple) or false
        local on = arg == 'on' or (arg ~= 'off' and not now_on)
        if cmd == 'picture' then st.nopic = not on or nil
        elseif cmd == 'map' then st.nonav = not on or nil
        elseif cmd == 'party' then st.party_open = on
        else st.simple = on or nil; peek = false end
        save(); if redraw then redraw() end
        local what = ({picture = 'Picture', map = 'Map and arrow', party = 'Party list', simple = 'Simple mode'})[cmd]
        msg(what .. (on and ' on.' or ' off.') .. (cmd == 'simple' and on and ' Just the title bar; the next foe is still set by itself and your party still links. Click + to look, or //pfoes simple off.' or ''))
    elseif cmd == 'auto' then
        st.auto = (arg == 'on') or (arg ~= 'off' and not st.auto); save()
        msg('Auto next ' .. (st.auto and 'on.' or 'off.'))
    elseif cmd == 'size' and n and n >= 0.5 and n <= 2 then
        st.size = n; save(); redraw()
    elseif cmd == 'debug' then
        st.debug = not st.debug; save(); msg('Diagnostics ' .. (st.debug and 'on (data/debug_' .. me_name .. '.txt).' or 'off.'))
    elseif cmd == 'ids' then
        if not st.base then msg('No IDs yet: set any Peculiar Foes objective yourself in the RoE menu once.') return end
        for i, f in ipairs(FOES) do
            local id = id_for(i)
            msg(('%s: %s %s'):format(f.r, id and tostring(id) or '?', st.verified[i] and '(checked)' or (st.bad[i] and '(wrong, set it once by hand)' or '(not checked yet)')))
        end
    else
        msg('//pfoes [show|hide] | set <1-15> | next | track <1-15> | scan | demo | anon | done/undone <1-15> | reset | auto on|off | sync [off] | link party|view|all | picture/map/party/simple on|off | size <0.5-2> | ids')
    end
end)

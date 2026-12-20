--[[
    SuperWarpPlus (swplus.lua) - Draylo's additions to superwarp (Akaden; maps and smart command by Staticvoid).

    * picker window (//sw menu): click a destination of the warp NPC you're at (swpicker.lua)
    * favorites: //sw fav add home hp port jeuno 2  ->  //sw home      (or right-click a destination in the picker)
    * //sw last (the last warp again), //sw back (the warp point you left from)   - with a or p in front for everyone
    * the group readout says who warped and why someone couldn't
    * waits out a cutscene before talking to the NPC, and clears a menu lock SuperWarp itself left behind
    * //sw walk on: walks up to a warp NPC that's a little too far away (//sw walkpause <command> can pause a follow addon)
    * themes (the shared 31), click sounds, //sw sync (AddonManager's //adm sync superwarp)
    Each character keeps its own file (data/sw_<Name>.lua), so six windows never write the same one.
]]
local texts = require('texts')
local THEMES = {
    {'classic',   {0,0,0,72},       nil,                   {38,48,78},   {50,130,210}},
    {'slate',     {16,18,24,190},   {150,160,180,255,2},   {44,48,60},   {96,112,150}},
    {'vanadiel',  {10,20,60,200},   {170,190,255,255,2},   {30,44,100},  {80,110,230}},
    {'azure',     {4,22,40,200},    {60,180,230,255,2},    {18,52,80},   {40,150,210}},
    {'gold',      {20,14,4,200},    {220,180,90,255,2},    {70,52,20},   {190,140,50}},
    {'crimson',   {30,6,8,200},     {200,70,70,255,2},     {80,24,28},   {190,60,60}},
    {'glass',     {255,255,255,28}, {255,255,255,120,1},   {60,62,72},   {90,130,190}},
    {'sandoria',  {40,8,12,205},    {200,200,215,255,2},   {90,24,30},   {180,50,60}},
    {'bastok',    {18,26,36,205},   {80,150,230,255,2},    {40,60,84},   {60,130,210}},
    {'windurst',  {8,28,14,205},    {220,190,80,255,2},    {28,70,36},   {70,150,60}},
    {'jeuno',     {30,12,34,205},   {225,185,90,255,2},    {70,34,78},   {160,90,170}},
    {'ahturhgan', {4,32,34,205},    {215,180,110,255,2},   {16,76,78},   {40,160,150}},
    {'adoulin',   {34,40,44,200},   {225,240,225,255,2},   {58,74,70},   {70,160,110}},
    {'ffwindow',  {8,16,96,215},    {225,230,240,255,2},   {28,44,150},  {70,100,220}},
    {'promathia', {8,6,12,215},     {190,170,230,255,2},   {36,28,48},   {110,90,150}},
    {'abyssea',   {24,6,30,210},    {220,60,200,255,2},    {64,20,74},   {170,50,160}},
    {'dynamis',   {16,2,4,215},     {170,20,30,255,2},     {60,10,14},   {150,25,35}},
    {'moghouse',  {40,26,16,210},   {235,220,180,255,2},   {84,58,36},   {170,120,70}},
    {'crystal',   {170,220,235,60}, {235,250,255,200,1},   {60,110,130}, {110,190,220}},
    {'fire',      {36,8,4,205},     {240,90,40,255,2},     {90,26,12},   {210,70,30}},
    {'ice',       {10,26,40,200},   {170,230,255,255,2},   {40,80,104},  {110,190,235}},
    {'wind',      {6,30,16,200},    {90,220,120,255,2},    {24,80,44},   {60,180,90}},
    {'earth',     {34,24,6,205},    {220,160,50,255,2},    {84,60,18},   {190,130,40}},
    {'lightning', {24,8,40,205},    {190,120,255,255,2},   {60,30,100},  {140,80,230}},
    {'water',     {4,12,40,205},    {50,120,240,255,2},    {16,40,100},  {40,100,220}},
    {'light',     {40,36,24,190},   {255,245,200,255,2},   {96,88,60},   {220,200,120}},
    {'dark',      {8,4,14,220},     {120,70,170,255,2},    {34,20,50},   {100,60,150}},
    {'moogle',    {40,34,40,200},   {230,50,70,255,2},     {120,70,96},  {225,110,150}},
    {'chocobo',   {44,36,6,205},    {250,210,60,255,2},    {110,90,20},  {220,180,40}},
    {'mythril',   {28,32,38,200},   {200,210,225,255,2},   {70,78,92},   {140,155,180}},
    {'tonberry',  {14,30,20,205},   {255,150,40,255,2},    {36,76,48},   {230,130,40}},
}
local THEME = {}
for i, t in ipairs(THEMES) do THEME[t[1]] = {i = i, name = t[1], bg = t[2], border = t[3], btn = t[4], btn_on = t[5]} end

-- warp systems as people call them (picker titles)
local SYSTEM_NAME = {homepoints = 'Home Points', waypoints = 'Waypoints', survivalguides = 'Survival Guides', unity = 'Unity',
    abyssea = 'Abyssea', escha = 'Escha', protowaypoints = 'Proto-Waypoints', portals = 'Runic Portals', voidwatch = 'Voidwatch',
    spd = 'Spatial Displacements', garden = 'Mog Garden', sortie = 'Sortie', odyssey = 'Odyssey', limbus = 'Limbus',
    campaign = 'Campaign', incursion = 'Incursion', walkofechoes = 'Walk Of Echoes',
    dynamis = 'Dynamis', tomes = 'Valor Tomes'}

return function(SW)
    local P = {THEMES = THEMES, THEME = THEME, SYSTEM_NAME = SYSTEM_NAME}
    local st = SW.st
    local maps = SW.maps
    local me = nil
    local D = {favs = {}, missing = {}}            -- this character's data file
    local function msg(s) windower.add_to_chat(207, 'SuperWarpPlus: ' .. s) end
    P.msg = msg
    local function cap(s) return (tostring(s):gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)) end
    P.cap = cap

    function P.short_of(map_key)
        local m = maps[map_key]
        if not m then return nil end
        return type(m.short_name) == 'table' and m.short_name[1] or m.short_name
    end
    function P.theme() return THEME[st().theme] or THEME.classic end

    ---------------------------------------------------------------- data/sw_<Name>.lua
    local function data_path(name) return windower.addon_path .. 'data/sw_' .. name .. '.lua' end
    local function ser(v, ind)
        ind = ind or ''
        if type(v) == 'table' then
            local keys, out = {}, {}
            for k in pairs(v) do keys[#keys + 1] = k end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            local arr = #v > 0
            for _, k in ipairs(keys) do
                local kk = arr and type(k) == 'number' and '' or ('[%s] = '):format(type(k) == 'number' and k or ('%q'):format(k))
                out[#out + 1] = ind .. '    ' .. kk .. ser(v[k], ind .. '    ')
            end
            return '{\n' .. table.concat(out, ',\n') .. '\n' .. ind .. '}'
        elseif type(v) == 'string' then return ('%q'):format(v)
        else return tostring(v) end
    end
    local function save_data()
        if not me then return end
        local f = io.open(data_path(me), 'w')
        if f then f:write('return ' .. ser(D) .. '\n'); f:close() end
    end
    P.save_data = save_data
    local function load_data(name)
        D = {favs = {}, missing = {}}
        local fn = loadfile(data_path(name))
        if fn then
            local ok, t = pcall(fn)
            if ok and type(t) == 'table' then D = t end
        end
        D.favs = type(D.favs) == 'table' and D.favs or {}
        D.missing = type(D.missing) == 'table' and D.missing or {}
    end
    function P.data() return D end

    ---------------------------------------------------------------- favorites
    local function fuzzy(s) return tostring(s or ''):lower():gsub('[%s%p]', '') end
    function P.fav_find(name)
        local f = fuzzy(name)
        if f == '' then return nil end
        for i, fv in ipairs(D.favs) do if fuzzy(fv.name) == f then return fv, i end end
        return nil
    end
    function P.fav_lookup(map_name, term)
        local fv = P.fav_find(term)
        if fv and fv.map == map_name then return fv.zone, (fv.sub ~= '' and fv.sub or nil) end
        return nil
    end
    function P.fav_of(map_name, zone, sub)
        for i, fv in ipairs(D.favs) do
            if fv.map == map_name and fv.zone == zone and (fv.sub or '') == (sub or '') then return fv, i end
        end
        return nil
    end
    function P.dest_label(zone, sub)
        if not sub or sub == '' then return zone end
        return zone .. (tostring(sub):match('^%d+$') and ' #' or ': ') .. sub
    end
    function P.fav_add(name, map_name, zone, sub, quiet)
        name = fuzzy(name)
        if name == '' then name = fuzzy(zone .. (sub or '')) end
        local old, i = P.fav_find(name)
        if old then table.remove(D.favs, i) end
        D.favs[#D.favs + 1] = {name = name, map = map_name, zone = zone, sub = sub or ''}
        save_data()
        if not quiet then msg(('Favorite "%s" = %s %s. Use: //sw %s'):format(name, SYSTEM_NAME[map_name] or map_name, P.dest_label(zone, sub), name)) end
        return name
    end
    function P.fav_del(name)
        local _, i = P.fav_find(name)
        if not i then return false end
        table.remove(D.favs, i)
        save_data()
        return true
    end
    function P.fav_toggle(map_name, zone, sub)
        local fv, i = P.fav_of(map_name, zone, sub)
        if fv then
            table.remove(D.favs, i); save_data()
            msg('Favorite removed: ' .. P.dest_label(zone, sub))
            P.sound(false)
            return false
        end
        local name = P.fav_add('', map_name, zone, sub)
        P.sound(true)
        return name
    end

    ---------------------------------------------------------------- exact warps: go map|zone|sub
    local function payload_args(map_name, zone, sub)
        local a = T{}
        for w in (map_name .. '|' .. zone .. '|' .. (sub or '')):gmatch('%S+') do a:append(w) end
        return a
    end
    -- who: nil = only me, 'p' = party, 'a' = all
    function P.go_send(who, map_name, zone, sub)
        if not (map_name and zone) then return end
        local a = payload_args(map_name, zone, sub)
        if who then a:insert(1, who) end
        if warp_listener then warp_listener() end
        SW.received_warp_command('go', a)
    end
    function P.go_local(args)
        local payload = args:concat(' ')
        local map_name, zone, sub = payload:match('^([^|]+)|([^|]*)|(.*)$')
        if not (map_name and maps[map_name] and zone and zone ~= '') then
            msg('Unknown destination: ' .. payload)
            P.report_fail('No Match')
            return
        end
        SW.do_warp(map_name, zone, (sub and sub ~= '') and sub or nil)
    end

    ---------------------------------------------------------------- last and back
    function P.started(map_name, exact)
        if not (exact and exact.zone) then return end
        local mob = windower.ffxi.get_mob_by_target('me')
        local info = windower.ffxi.get_info()
        D.last = {map = map_name, zone = exact.zone, sub = exact.sub or ''}
        if mob and info then D.back = {map = map_name, zone_id = info.zone, x = mob.x, y = mob.y} end
        save_data()
    end
    -- the destination of the same warp system nearest to where you were
    function P.back_target()
        local b = D.back
        if not (b and b.map and maps[b.map]) then return nil end
        local best, bd
        for zname, zd in pairs(maps[b.map].warpdata) do
            if type(zd) == 'table' and not zd.shortcut then
                if zd.index then
                    if zd.zone == b.zone_id then
                        local d = zd.x and ((zd.x - b.x) ^ 2 + (zd.y - b.y) ^ 2) or 1e9
                        if not bd or d < bd then best, bd = {zname}, d end
                    end
                else
                    for sname, sd in pairs(zd) do
                        if type(sd) == 'table' and sd.index and not sd.shortcut and sd.zone == b.zone_id then
                            local d = sd.x and ((sd.x - b.x) ^ 2 + (sd.y - b.y) ^ 2) or 1e9
                            if not bd or d < bd then best, bd = {zname, sname}, d end
                        end
                    end
                end
            end
        end
        if not best then return nil end
        return b.map, best[1], best[2]
    end
    local function who_of(dispatcher)
        if dispatcher == 'a' or dispatcher == 'p' then return dispatcher end
        return nil
    end
    -- //sw last, //sw back, //sw <favorite>: answered here (true) before SuperWarp looks for the nearest NPC
    function P.special(genArgs, dispatcher)
        if not genArgs or genArgs:length() ~= 1 then return false end
        local word = tostring(genArgs[1]):lower()
        if word == 'last' then
            if not D.last then msg('No last warp yet.'); return true end
            P.go_send(who_of(dispatcher), D.last.map, D.last.zone, D.last.sub)
            return true
        elseif word == 'back' then
            local m, z, sb = P.back_target()
            if not m then msg('Nowhere to go back to yet.'); return true end
            P.go_send(who_of(dispatcher), m, z, sb)
            return true
        end
        local fv = P.fav_find(word)
        if fv and maps[fv.map] and maps[fv.map].zone_npc_list then
            local npc, dist = SW.find_npc(maps[fv.map].zone_npc_list('warp'))
            if npc and dist <= 20 ^ 2 then          -- (walking closer, if on, is done by the warp itself)
                P.go_send(who_of(dispatcher), fv.map, fv.zone, fv.sub)
                return true
            end
        end
        return false
    end

    ---------------------------------------------------------------- what's unlocked (seen in each warp menu)
    function P.seen_menu(map_name, zone, p)
        local map = maps[map_name]
        if not (map and map.missing and p) then return end
        local ok, missing = pcall(map.missing, map.warpdata, zone, p)
        if not ok or type(missing) ~= 'table' then return end
        local set = {}
        for _, k in ipairs(missing) do set[k] = true end
        D.missing[map_name] = set
        D.missing_seen = D.missing_seen or {}
        D.missing_seen[map_name] = os.time()
        save_data()
    end
    -- false = known locked, true = known unlocked, nil = never seen this system's menu
    function P.unlocked(map_name, zone, sub)
        local set = D.missing[map_name]
        if not set then return nil end
        if sub and sub ~= '' then return not set[zone .. '-' .. sub] end
        return not set[zone]
    end

    ---------------------------------------------------------------- the group readout: why someone couldn't warp
    local REASONS = {{'cruor', 'No Cruor'}, {'not unlocked', 'Locked'}, {'not enough', 'No Currency'}, {'insufficient', 'No Currency'},
        {'already', 'Already There'}, {'not in an entry zone', 'Wrong Zone'}, {'not in an abyssea zone', 'Wrong Zone'},
        {'incorrect menu', 'Wrong Menu'}, {'tabs', 'No Tabs'}, {'gil', 'No Gil'}}
    function P.short_reason(text)
        local l = tostring(text or ''):lower()
        for _, r in ipairs(REASONS) do if l:find(r[1], 1, true) then return r[2] end end
        return 'Canceled'
    end
    function P.report_fail(why)
        why = why or 'Failed'
        local mob = windower.ffxi.get_mob_by_target('me')
        local name = mob and mob.name or me
        P.arm_watch()
        if not (name and current_warp_id) then return end
        if warp_sender == name then
            if sw_mark_fail then sw_mark_fail(name, why) end
        else
            windower.send_ipc_message(('swfail %s %s %s'):format(current_warp_id, name, why))
        end
    end
    function readout_hold_seconds() return tonumber(st().readout_hold) or 6 end

    ---------------------------------------------------------------- cutscenes and stuck menus
    -- The game's open-menu name, read from memory (the same helper as TimersPlus: libs/_TimersMenu3.dll, found with XiProbe).
    local MENU_DLL = nil
    pcall(function()
        package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
        MENU_DLL = require('_TimersMenu3')
    end)
    function P.menu_name()
        if not (MENU_DLL and MENU_DLL.name) then return nil end
        local ok, n = pcall(MENU_DLL.name)
        return ok and n or nil
    end
    local PLAYER_MENUS = {magic = true, mgcmenu = true, ability = true, inventor = true, bluequip = true, blusortw = true, mcr2long = true}
    local busy_tries = 0
    -- in a cutscene (or an NPC's event): wait for it to end before talking to the warp NPC
    function P.wait_ready(retry)
        local p = windower.ffxi.get_player()
        if p and p.status == 4 then
            busy_tries = busy_tries + 1
            if busy_tries == 1 then msg('In a cutscene or event: waiting for it to end...') end
            if busy_tries <= 20 then retry:schedule(0.5); return true end
            busy_tries = 0
            msg("Still in a cutscene or event, so the warp was canceled. If you're stuck: //sw reset")
            SW.timing.warp_cmd_time = nil
            P.report_fail('Busy')
            return true
        end
        busy_tries = 0
        return false
    end
    -- After a warp of ours failed or timed out: if the character is left in "event" with nothing on screen for a few
    -- seconds (no menu, no zone, no packets from an NPC), SuperWarp left the menu lock: it's cleared, like //sw reset.
    local W = {till = 0, since = nil, zone = nil, evt = 0}
    function P.arm_watch()
        local info = windower.ffxi.get_info()
        W.till, W.since, W.zone = os.clock() + 20, nil, info and info.zone
    end
    windower.register_event('incoming chunk', function(id)
        if id == 0x032 or id == 0x033 or id == 0x034 or id == 0x05C then W.evt = os.clock() end
    end)
    windower.register_event('zone change', function() W.till = 0 end)
    local function watch_tick()
        local now = os.clock()
        if now > W.till or SW.busy() then W.since = nil; return end
        local p = windower.ffxi.get_player()
        local info = windower.ffxi.get_info()
        if not (p and info) or info.zone ~= W.zone or p.status ~= 4 or now - W.evt < 4 then W.since = nil; return end
        local mn = P.menu_name()
        if mn and PLAYER_MENUS[mn] then W.since = nil; return end
        W.since = W.since or now
        if now - W.since >= 4 then
            W.till, W.since = 0, nil
            if reset then reset(true) end
            msg('Cleared a menu lock left by a warp that failed.')
        end
    end

    ---------------------------------------------------------------- walking up to the NPC (//sw walk on)
    -- a follow addon can be paused while walking: //sw walkpause <its command>, sent with on / off after it
    local function sm_hold(on)
        local c = st().walk_pause
        if type(c) == 'string' and c:match('%S') then windower.send_command(c .. ' ' .. (on and 'on' or 'off')) end
    end
    local WK = {on = false, last = -100}
    function P.walk_to(npc, after)
        if not st().auto_walk or WK.on or os.clock() - WK.last < 4 then return false end
        if not npc or not npc.distance or npc.distance > 20 ^ 2 then return false end
        WK.on = true
        sm_hold(true)
        local idx, t0 = npc.index, os.clock()
        msg('Walking to ' .. npc.name .. '...')
        local function step()
            local a = windower.ffxi.get_mob_by_target('me')
            local b = windower.ffxi.get_mob_by_index(idx)
            local done = not (a and b) or os.clock() - t0 > 8
            if not done then
                local d = math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
                if d <= 4.5 then done = true
                else windower.ffxi.run(math.atan2(-(b.y - a.y), b.x - a.x)) end
            end
            if done then
                windower.ffxi.run(false)
                sm_hold(false)
                WK.on, WK.last = false, os.clock()
                coroutine.schedule(after, 0.3)
            else
                coroutine.schedule(step, 0.1)
            end
        end
        step()
        return true
    end

    ---------------------------------------------------------------- sounds (the same as AutoWS / AzureBook)
    function P.sound(on)
        if not st().sounds then return end
        local f = windower.addon_path .. 'sounds/' .. (on and 'click.wav' or 'remove.wav')
        if windower.file_exists(f) then windower.play_sound(f) end
    end

    ---------------------------------------------------------------- themes
    function P.set_theme(name, quiet)
        local cur = (THEME[st().theme] or THEME.classic).i
        if name == 'next' then name = THEMES[cur % #THEMES + 1][1]
        elseif name == 'prev' then name = THEMES[(cur - 2) % #THEMES + 1][1] end
        if not THEME[name] then
            local l = {}
            for _, t in ipairs(THEMES) do l[#l + 1] = t[1] end
            msg('Themes: ' .. table.concat(l, ', '))
            return false
        end
        st().theme = name
        save_settings()
        if readout_theme then readout_theme(THEME[name].bg[4] > 100 and THEME[name].bg or {THEME[name].btn[1], THEME[name].btn[2], THEME[name].btn[3], 200}) end
        if P.picker then P.picker.restyle() end
        if not quiet then msg('Theme: ' .. cap(name)) end
        return true
    end

    ---------------------------------------------------------------- //sw sync (AddonManager: //adm sync superwarp)
    local SYNC_PATH = windower.addon_path .. 'data/_sync.lua'
    local SYNC_KEYS = {'theme', 'sounds', 'readout_hold', 'auto_walk', 'walk_pause', 'send_all_delay', 'send_all_display',
        'hp_legacy_defaults', 'target_npc', 'stop_autorun_before_warp'}
    function P.sync()
        if not me then return end
        local s = st()
        local out = {from = me, t = os.time(), st = {}, picker = {}, favs = D.favs}
        for _, k in ipairs(SYNC_KEYS) do out.st[k] = s[k] end
        for k, v in pairs(s.picker or {}) do out.picker[k] = v end
        local box = readout_box_values and readout_box_values()
        if box then out.box = box end
        s.synced = out.t
        save_settings()
        local f = io.open(SYNC_PATH, 'w')
        if not f then msg('Could not write data/_sync.lua.'); return end
        f:write('return ' .. ser(out) .. '\n'); f:close()
        windower.send_ipc_message(('superwarp sync %s %d'):format(me, out.t))
        msg('Synced: the other characters now have this one\'s SuperWarp setup, favorites and Limbus chests.')
    end
    local function sync_adopt()
        local fn = loadfile(SYNC_PATH)
        if not (fn and me) then return nil end
        local ok, t = pcall(fn)
        local s = st()
        if not ok or type(t) ~= 'table' or t.from == me or (tonumber(s.synced) or 0) >= (tonumber(t.t) or 0) then return nil end
        for _, k in ipairs(SYNC_KEYS) do if t.st and t.st[k] ~= nil then s[k] = t.st[k] end end
        if type(t.picker) == 'table' then for k, v in pairs(t.picker) do s.picker[k] = v end end
        if type(t.favs) == 'table' then D.favs = t.favs; save_data() end
        if t.box and readout_box_apply then readout_box_apply(t.box) end
        s.synced = t.t
        save_settings()
        P.set_theme(s.theme, true)
        return t.from
    end
    windower.register_event('ipc message', function(m)
        local from = m:match('^superwarp sync (%S+) %d+$')
        if from and from ~= me then
            local who = sync_adopt()
            if who then msg('Took on ' .. who .. "'s SuperWarp setup.") end
        end
    end)

    ---------------------------------------------------------------- help
    function P.help(topic)
        if topic and topic ~= '' then
            local t = topic:lower()
            for key, map in pairs(maps) do
                local shorts = type(map.short_name) == 'table' and map.short_name or {map.short_name}
                local hit = key:find(t, 1, true) == 1 or fuzzy(SYSTEM_NAME[key] or ''):find(fuzzy(t), 1, true) == 1
                for _, sn in ipairs(shorts) do if sn == t then hit = true end end
                if hit then windower.add_to_chat(207, map.help_text); return end
            end
            msg('No warp system called "' .. topic .. '". //sw help lists them.')
            return
        end
        local l = {
            '| SuperWarpPlus ' .. _addon.version:match('^%S+') .. ' |  //sw = the warp NPC you stand at',
            '  //sw menu .................. pick a destination with the mouse (Esc or X closes)',
            '  //sw <place> ............... e.g. //sw jeuno 2, //sw atto     (put a or p first: everyone / party)',
            '  //sw last / back ........... the last warp again / the warp point you left from',
            '  //sw fav add <name> [hp port jeuno 2] ... no destination = your last warp. //sw fav del <name>, //sw fav list',
            '  //sw theme <name> ........... or Theme in the menu.  //sw sync ... setup to the other characters',
            '  //sw walk on|off ............ walk to an NPC a little too far away (//sw walkpause <cmd>).  //sw sound on|off',
            '  //sw order .................. Sortie smart command ABC or CBA.   //sw exit ... leave the Mog Garden',
            '  //sw cancel, //sw reset ..... stop / clear a menu lock.   //sw demo ... the menu and readout with made-up names',
            '  //sw help <system> .......... hp wp sg un ab ew pw po vw spd mg so od li ca in we ds to.   //sw help all: everything',
        }
        for _, s in ipairs(l) do windower.add_to_chat(207, s) end
    end

    ---------------------------------------------------------------- commands (true = handled)
    local function on_off(word, key, label)
        local s = st()
        if word == 'on' then s[key] = true elseif word == 'off' then s[key] = false else s[key] = not s[key] end
        save_settings()
        msg(label .. ': ' .. (s[key] and 'On' or 'Off'))
    end
    function P.command(cmd, args)
        local a1 = args[1] and args[1]:lower() or nil
        if cmd == 'menu' or cmd == 'm' or cmd == 'pick' then
            if P.picker then P.picker.toggle() end
            return true
        elseif cmd == 'demo' then
            if P.picker then P.picker.open(true) end
            if demo_status_box then demo_status_box(15) end
            return true
        elseif cmd == 'theme' or cmd == 'themes' then
            if a1 then P.set_theme(a1) elseif P.picker then P.picker.open(false, 'theme') end
            return true
        elseif cmd == 'fav' or cmd == 'favs' or cmd == 'favorite' or cmd == 'favorites' then
            local sub = a1
            if sub == 'add' or sub == 'set' then
                local name = args[2]
                if not name then msg('//sw fav add <name> [hp port jeuno 2]   (no destination: your last warp)'); return true end
                if not args[3] then
                    if not D.last then msg('No last warp yet: give a destination, e.g. //sw fav add home hp port jeuno 2'); return true end
                    P.fav_add(name, D.last.map, D.last.zone, D.last.sub); P.sound(true)
                    return true
                end
                local short = args[3]:lower()
                local map_name
                for key, map in pairs(maps) do
                    local shorts = type(map.short_name) == 'table' and map.short_name or {map.short_name}
                    for _, sn in ipairs(shorts) do if sn == short then map_name = key end end
                end
                if not map_name then msg('Unknown warp system "' .. args[3] .. '" (hp, wp, sg, un, ab, ew...).'); return true end
                local rest = T{}
                for i = 4, #args do rest:append(args[i]) end
                local sub_zone
                local last = rest:last()
                if last and (last:match('^%d+$') or (maps[map_name].sub_zone_targets and maps[map_name].sub_zone_targets:contains(last:lower()))) and rest:length() > 1 then
                    sub_zone = last; rest:remove(rest:length())
                end
                local ws, _, exact = SW.resolve_warp(map_name, rest:concat(' '), sub_zone)
                if not (ws and exact and exact.zone) then msg('No such destination.'); return true end
                P.fav_add(name, map_name, exact.zone, exact.sub); P.sound(true)
                return true
            elseif sub == 'del' or sub == 'delete' or sub == 'remove' then
                if args[2] and P.fav_del(args[2]) then msg('Favorite removed: ' .. args[2]); P.sound(false)
                else msg('No favorite called "' .. tostring(args[2]) .. '".') end
                return true
            else
                if #D.favs == 0 then msg('No favorites yet. //sw fav add <name> [hp port jeuno 2], or right-click a destination in //sw menu.')
                else
                    msg('Favorites (type //sw <name>):')
                    for _, fv in ipairs(D.favs) do
                        windower.add_to_chat(207, ('   %s  -  %s %s'):format(fv.name, SYSTEM_NAME[fv.map] or fv.map, P.dest_label(fv.zone, fv.sub)))
                    end
                end
                return true
            end
        elseif cmd == 'walk' then on_off(a1, 'auto_walk', 'Walk to warp NPCs a little too far away'); return true
        elseif cmd == 'sound' or cmd == 'sounds' then on_off(a1, 'sounds', 'Click sounds'); return true
        elseif cmd == 'walkpause' then
            local c = T(args):concat(' ')
            if a1 == 'off' or a1 == 'none' then c = '' end
            if c ~= '' or a1 then st().walk_pause = c; save_settings() end
            msg(st().walk_pause ~= '' and ('While walking to an NPC: //' .. st().walk_pause .. ' on, then off.') or 'Walking to an NPC pauses nothing.')
            return true
        elseif cmd == 'readouthold' then
            local n = tonumber(a1)
            if n then st().readout_hold = math.max(1, math.min(30, n)); save_settings() end
            msg('The readout stays up ' .. readout_hold_seconds() .. 's when someone couldn\'t warp.')
            return true
        end
        return false
    end

    ---------------------------------------------------------------- login
    function P.login(name)
        me = name
        load_data(name)
        sync_adopt()
        local th = P.theme()
        if readout_theme then readout_theme(th.bg[4] > 100 and th.bg or {th.btn[1], th.btn[2], th.btn[3], 200}) end
        if P.picker then P.picker.close() end
    end

    ---------------------------------------------------------------- the picker, and the mouse for it and the readout
    P.picker = require('swpicker')(SW, P)
    local function ctrl() return _G.__sw_ctrl_down end
    windower.register_event('mouse', require('ontop').wrap(function(t, x, y, delta, blocked)
        if P.picker.mouse(t, x, y, delta, ctrl()) then return true end
        if readout_mouse and readout_mouse(t, x, y, delta, blocked) then return true end
    end, {
        windows = function()
            local w = {}
            local g = P.picker.geo()
            if g then w[#w + 1] = g end
            local r = readout_rect and readout_rect()
            if r then w[#w + 1] = r end
            return #w > 0 and w or nil
        end,
        busy = function() return P.picker.dragging() or (readout_dragging and readout_dragging()) end,
        raise = function() P.picker.raise() end,
    }))
    windower.register_event('keyboard', function(dik, down)
        if dik == 1 and down and P.picker.is_open() then P.picker.close(); return true end     -- Esc closes the picker
    end)
    windower.register_event('prerender', function() P.picker.tick() end)
    coroutine.schedule(function()
        while true do
            pcall(watch_tick)
            coroutine.sleep(1)
        end
    end, 2)

    local info = windower.ffxi.get_info()
    local pl = info.logged_in and windower.ffxi.get_player()
    if pl then P.login(pl.name) end
    return P
end

--[[
    BuffBar - your buffs as big as you like, for Windower 4.
    Copyright (c) 2026, Draylo.

    Draws your buffs with the bigger icons (XivParty's buff pictures), with the time left under each.
    Line it up over the game's own small icons once and it covers them; with no buffs it draws nothing,
    so that corner stays empty. Pick which buffs are shown big (your avatar's Favor, by default):
    right-click a buff and choose Show Big.

    Mouse:  drag the bar to move it, any time.  Ctrl + mouse wheel over it: bigger / smaller.
            Right-click a buff (or the bar): its menu - cancel it, Show Big / Small, first or last. The rest: Settings (//bb).

    //bb                          this help
    //bb big <buff name or id>     show that buff big        //bb small <name or id>   back to small
    //bb theme <name>|next|prev   the shared addon themes (also switched by //adm theme)
    //bb times                    the time left under each icon on / off
    //bb check                    what the game says about each buff's time (also in data/check_<name>.txt), for when one is missing
    //bb longtimes                the same for buffs with over 6 hours left (Emporox's Gift, Signet...) on / off
    //bb background               a theme box behind the icons on / off (off to start)
    //bb gameicons                the game's own icons hidden or shown
                                 (still there with the pack on? Set Icon Type to 2 in the game, Config > Misc, and zone)
    //bb size <0.5 - 3>           the size (or Ctrl + wheel)
    //bb demo                     made-up buffs, to place it and take pictures
    //bb snap                     straight over the game's own icons (where it starts, too)
    //bb pos <x> <y>              where it goes        //bb reset   back over the game's icons

    Credits: the buff pictures in icons/buffs are KenshiDRK's icons (github.com/KenshiDRK), made for the community
    and also used by XivParty. The game's own icons are hidden by libs/_BuffHide1.dll (buffhide.lua).
    Where that can't be (after a game update, say), the HideStatus pack for XIPivot by Heals (github.com/HealsCodes/XIPivot) still does it: see the XIPivot folder here.
]]
_addon.name = 'BuffBar'
_addon.author = 'Draylo'
_addon.version = '1.16.0'   -- 1.16.0: Cancel Food, with an Antacid; 1.15.0: a tidy right-click menu with only what's about that buff, everything else in Settings, Esc closes its windows; 1.14.0: the game's own icons and times hidden by BuffBar itself, no icon pack needed; 1.13.0: //bb cancel all, all except <buffs>, <buff>; Cancel All Buffs in the menu
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off buffbar: Windower draws them)
pcall(require, 'corner')      -- (corner.lua: drag a window's lower right corner to size it. Before anything listens to the keys)
AWAY = (function() local ok, m = pcall(require, 'away'); return ok and type(m) == 'table' and m.skip or function() return false end end)()      -- (draws less while this window isn't in focus)
_addon.commands = {'bb', 'buffbar'}

local config = require('config')
local images = require('images')
local texts = require('texts')
local res = require('resources')
local packets = require('packets')
require('updatecheck')                          -- says when a newer version is out (//bb updates off: don't)

local ICONS = windower.addon_path .. 'icons/buffs/'          -- (1.8.6) the buff pictures come with BuffBar (KenshiDRK's icons)
HIDE = (function() local ok, m = pcall(require, 'buffhide'); return ok and type(m) == 'table' and m or nil end)()      -- (1.14.0)
local set_game_hidden                -- (1.10.6) defined with the HideStatus check, below
local GI = (function() local ok, m = pcall(require, 'gameicons'); return ok and m or nil end)()   -- (1.8.9)
local XIVP = windower.windower_path .. 'addons/XivParty/assets/buffIcons/'   -- XivParty's copy, if you have it: for any picture missing here
-- (1.8.6) the pictures come packed in one file (icons/buffs.pack); the first load writes them out to icons/buffs/
do
    local pack = windower.addon_path .. 'icons/buffs.pack'
    local f = not windower.file_exists(ICONS .. '0.png') and io.open(pack, 'rb')
    if f then
        local head = f:read('*l') or ''
        local n = tonumber(head:match('^BUFFICONS (%d+)$'))
        if n then
            if not windower.dir_exists(ICONS) then windower.create_dir(ICONS) end
            for _ = 1, n do
                local name, len = (f:read('*l') or ''):match('^([%w_]+%.png)\t(%d+)$')
                if not name then break end
                local data = f:read(tonumber(len))
                local o = io.open(ICONS .. name, 'wb')
                if o then o:write(data); o:close() end
            end
        end
        f:close()
    end
end
local OWN = windower.addon_path .. 'icons/'                 -- (optional) own pictures, used first: icons/<buff id>.png
local MYICONS = windower.addon_path .. 'data/icons/'        -- (1.11.0) Icons From: Your Own Folder. Updates never touch data/
local STYLES = windower.addon_path .. 'icons/styles/'       -- picture styles for the avatars' Favors: styles/<style>/<id>.png
local FAVOR_IDS = {422, 423, 424, 425, 426, 427, 428, 429, 430, 577, 625}
local IS_FAVOR = {}
for _, id in ipairs(FAVOR_IDS) do IS_FAVOR[id] = true end
-- {folder, name in the window}; 'xivparty' = whatever XivParty's own buffIcons folder has
local STYLE_LIST = {{'xivparty', 'Same As XivParty'}, {'game', 'Game Original'}, {'menuorb', 'Menu Face On Orb'},
    {'inorb', 'Headshot In Orb'}, {'ringbehind', 'Headshot, Ring Behind'}, {'headonly', 'Headshot Only'},
    {'moving', 'Moving: The Avatar Itself'}}

-- the shared theme set of the addons (the same 31 as AutoWS, EquipViewerPlus, InvSpacePlus...)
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

-- the avatars' Favors (and Cait Sith's, Siren's) start big
local DEFAULT_BIG = '422,423,424,425,426,427,428,429,430,431,577,625'

local defaults = {
    pos = {x = 20, y = 18},
    size = 1,                       -- 1: small icons 24 px, big ones 44 px
    small = 24, big = 44,
    row = 16,                       -- small icons per row, then a new row under them (big ones stay at the front)
    -- (1.9.2) where each kind of small icon goes: first | refresh (right after Refresh) | game (the game's order) | last;
    -- songs can also be 'rolls' (right after the rolls). pins: single buffs put first or last ("id:first,id:last")
    order_rolls = 'refresh', order_songs = 'rolls', order_runes = 'game', order_am = 'last',
    order_top = true,               -- rolls and songs placed after Refresh still always fit on the top row
    pins = '',
    order_mode = 'rules',           -- (1.9.6) rules (the settings above) | custom (your own order, set in the Arrange window)
    no_cancel = '',                 -- (1.11.2) buffs the server refused to cancel, learned: ids separated by ;
    custom_order = '',              -- (1.9.6) buff ids in your own order, comma-separated
    arr_start = 'game',             -- (1.10.1) the Arrange window starts from: game (the game's own order) | rules (the bar's rules)
    arr_divider = false,            -- (1.10.1) Arrange window: "On You Now" and "Others You've Had" headings
    theme = 'classic',
    times = true,
    long_times = true,              -- (1.12.0) the time under buffs with over 6 hours left, too (Emporox's Gift, up to 72)
    big_ids = DEFAULT_BIG,
    panel = false,                  -- a theme box behind the icons (off: see-through, like the game's)
    backs = true,
    game_hidden = true,
    icon_source = 'buffbar',        -- (1.11.0) Icons From: buffbar (KenshiDRK's set) | pack (your XIPivot icon pack) | own (data/icons)
    menu_shrink = true,
    shrink_menus = '',              -- (1.8.4) more game windows to go small in, by name, comma-separated (//bb shrinkhere adds the open one)
    in_menus = 'small',             -- in the game's item and equipment menus (and search, status, quests... (1.12.3)): 'small' (the game's own size and spot; (1.12.1) left alone if you've moved the bar away from there), 'hide', or 'normal'
    synced = 0,
    favor_style = 'xivparty',       -- the avatars' Favor pictures (Icon Styles window)
    groups = 'songs,rolls',         -- buff groups kept together with a border round them ('' = none)
    glow_v = 0,                     -- (1: the blue glow default has been taken on)
    group_color = 'blue',           -- the glow round a group: blue, gold, purple, green, own (each group its own), theme, or th_<theme>
    -- (1.9.3) the border round a group: its look, its effect, how thick, and the tint behind the icons
    gb_style = 'glow', gb_effect = 'pulse', gb_size = 1, gb_fill = 'faint',
    in_macro = 'faded',             -- (1.9.4) while the macro bar is up (Ctrl or Alt held): faded (see-through) | hide | normal
    setw = {x = 320, y = 160, size = 1},      -- the Settings window
    arrw = {x = 360, y = 220, size = 1},      -- (1.9.6) the Arrange window
    sty = {x = 300, y = 200, size = 1},             -- in the game's buff menu: drop to the game's own size and spots, so its cursor lines up
    cover_timers = false,           -- dark covers over the game's own timers ((1.8.7) off to start: turn the game's timers off, Config > Misc. 3 > Timer Display)             -- the game's own icons are made see-through (XIPivot pack HideStatus): this bar can be any size                   -- a dark square behind each icon: the game's icons never show through
    placed = false,
    seen = '',                      -- buffs you've had: their pictures are loaded ahead of time                 -- moved by hand yet? (until then it sits over the game's own icons)
}

-- Where the game draws your status icons: its "buff" window starts at 142, 48 on the game's interface
-- (found with XiProbe in the game's window list), and its first icon at about 145, 52. Addons are placed on
-- that same interface grid, so the bar goes there, less its own edge, so its first icon sits on the game's.
local GAME_ICONS = {x = 145, y = 52}
local GAME_STEP, GAME_SIZE = 27.5, 20          -- the game's icons: one every 27.5, each 20 across (on the same grid)
local function game_icons_at()
    local edge = math.floor(4 * ((st and st.size) or 1) + 0.5)
    return GAME_ICONS.x - edge, GAME_ICONS.y - edge
end

local st                             -- this character's settings (data/<Name>.xml: AddonManager's //adm sync copies it)
local me                             -- whose settings
local function msg(s) windower.add_to_chat(207, '[BuffBar] ' .. s) end
local function round(n) return math.floor(n + 0.5) end

local BIG = {}
local function read_big()
    BIG = {}
    for id in tostring(type(st.big_ids) == 'table' and '' or st.big_ids or ''):gmatch('%d+') do BIG[tonumber(id)] = true end
end
-- for Libra: data/share_<character>.lua says which buffs are big and which Favor pictures to use
local function share()
    if not st or not me then return end
    local l = {}
    for id in pairs(BIG) do l[#l + 1] = id end
    table.sort(l)
    local f = io.open(windower.addon_path .. 'data/share_' .. me .. '.lua', 'w')
    if f then f:write(('return {style = %q, big = {%s}}\n'):format(st.favor_style or 'xivparty', table.concat(l, ', '))); f:close() end
end
local function write_big()
    local l = {}
    for id in pairs(BIG) do l[#l + 1] = id end
    table.sort(l)
    st.big_ids = table.concat(l, ',')
    config.save(st)
    share()
end

---------------------------------------------------------------- the game's buff timers
-- packet 0x063 part 9: your buffs, and when each ends (server time)
local ends = {}                      -- {id, end_c (os.clock) or nil}, in the game's order
local ends_t = nil                   -- when that list last came
local heard = nil                    -- (1.12.2) when the game last sent the times themselves (os.time)
local cancelled = {}                 -- buff id -> when you asked to cancel it (kept off the bar for a few seconds)
-- (1.11.2) Buffs that can't be cancelled (songs, rolls, Aftermath, Signet, Food, Colure Active...). The game's own
-- status file says so for each one: in its entry's header, byte 2 is 1 for "can cancel" and 0 for "can't" (a few
-- entries hold another value: those, and anything the file doesn't cover, are learned from the server instead: a
-- buff still there a few seconds after you cancelled it is remembered in no_cancel)
local CANT = {}
do
    local f = io.open(windower.ffxi_path .. '/ROM/119/57.DAT', 'rb')
    if f then
        for i = 0, 0x3FF do
            if not f:seek('set', i * 0x1800 + 2) then break end
            local b = f:read(2)
            if not b or #b < 2 then break end
            if b:byte(1) == 0 and b:byte(2) == 0 then CANT[i] = true end
        end
        f:close()
    end
end
local LEARNED = {}
local function cant_cancel(id) return CANT[id] or LEARNED[id] or false end
local function u16(d, o) local a, b = d:byte(o + 1, o + 2); return (a or 0) + (b or 0) * 256 end
local function u32(d, o) local a, b, c, e = d:byte(o + 1, o + 4); return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (e or 0) * 16777216 end
local REFRESH = {}                   -- buff id -> recent times its timer was topped up
-- the avatars' Favors: always auras (no countdown while the avatar is out)
local AURA_IDS = {[422] = true, [423] = true, [424] = true, [425] = true, [426] = true, [427] = true, [428] = true,
    [429] = true, [430] = true, [577] = true, [625] = true}
local function take_buffs(data)
    if not data or #data < 0xC8 or u16(data, 0x04) ~= 9 then return false end
    heard = os.time()
    local now_c, now_t = os.clock(), os.time()
    local seen_old = {}
    local function old_of(id)
        for i, e in ipairs(ends) do if not seen_old[i] and e.id == id then seen_old[i] = true; return e end end
    end
    local list = {}
    for i = 0, 31 do
        local id = u16(data, 0x08 + i * 2)
        if id ~= 0 and id ~= 255 and id ~= 0xFFFF then
            local raw = u32(data, 0x48 + i * 4)
            local wrap = 4294967296 / 60
            local t = raw / 60 + 572662306 + 1009810800
            while t < now_t - wrap / 2 do t = t + wrap end
            while t > now_t + wrap / 2 do t = t - wrap end
            local left = t - now_t
            -- (1.12.0) up to 30 days (it was 6 hours: Emporox's Gift lasts 72). 0x7FFFFFFF: a buff with no end
            local end_c = (raw ~= 0 and raw ~= 0x7FFFFFFF and left > 0 and left <= 30 * 86400) and (now_c + left) or nil
            -- an aura (an avatar's Favor, a Geo bubble you stand in...) keeps topping up a short timer: refreshed
            -- twice within half a minute = an aura, shown with no countdown (it lasts while its source does)
            local o = old_of(id)
            if end_c and o and o.raw and end_c > o.raw + 1.5 and left <= 120 then
                local r = REFRESH[id] or {}
                r[#r + 1] = now_c
                while r[1] and now_c - r[1] > 30 do table.remove(r, 1) end
                REFRESH[id] = r
            end
            local r_ = REFRESH[id]
            while r_ and r_[1] and now_c - r_[1] > 60 do table.remove(r_, 1) end
            local aura = AURA_IDS[id] or (r_ and #r_ >= 2 and left <= 120)
            list[#list + 1] = {id = id, end_c = (not aura) and end_c or nil, raw = end_c, n = raw}
        end
    end
    ends, ends_t = list, os.clock()
    return true
end
-- (1.12.2) The game sends the times only now and then (a buff comes or goes, you zone). After a reload they were gone until the next
-- time, so they are written down as the addon unloads and read back as it loads, if that's within ten minutes. Numbers only.
local function times_file(name) return windower.addon_path .. 'data/times_' .. name .. '.txt' end
local function keep_times(name)
    if not name or not heard or #ends == 0 then return end
    local f = io.open(times_file(name), 'w')
    if not f then return end
    f:write(os.time(), '\n')
    for _, e in ipairs(ends) do if e.n then f:write(e.id, ' ', ('%.0f'):format(e.n), '\n') end end
    f:close()
end
local function recall_times(name)
    local f = io.open(times_file(name), 'r')
    if not f then return end
    local at = tonumber(f:read('*l') or '')
    local ids, ns = {}, {}
    if at and os.time() - at >= 0 and os.time() - at < 600 then
        for l in f:lines() do
            local id, n = l:match('^(%d+) (%d+)%s*$')
            if id and #ids < 32 then ids[#ids + 1], ns[#ns + 1] = tonumber(id), tonumber(n) end
        end
    end
    f:close()
    if #ids == 0 then return end
    local p = windower.ffxi.get_player()                 -- only for the buffs you still have
    local have = {}
    for _, b in ipairs(p and p.buffs or {}) do have[b] = (have[b] or 0) + 1 end
    local function bytes(v, n) local s = '' for _ = 1, n do s = s .. string.char(v % 256); v = math.floor(v / 256) end return s end
    local a, b = '', ''
    for i = 1, 32 do
        local id = ids[i]
        if id and (have[id] or 0) > 0 then have[id] = have[id] - 1 else id = nil end
        a, b = a .. bytes(id or 255, 2), b .. bytes(id and ns[i] or 0, 4)
    end
    local was = heard
    take_buffs('\0\0\0\0' .. bytes(9, 2) .. '\0\0' .. a .. b)      -- (read the way the game's own list is)
    heard = was
    ends_t = nil                                         -- (which buffs you have still comes from the game)
end
local draw
-- A buff you cancel (or that wears off) goes from the game's list at once, but the timer list above only comes
-- again later: so the moment Windower says a buff was lost or gained, the list is changed here and drawn again.
windower.register_event('lose buff', function(id)
    for i, e in ipairs(ends) do
        if e.id == id then table.remove(ends, i); break end
    end
    if draw then draw() end
end)
windower.register_event('gain buff', function(id)
    cancelled[id] = nil
    local have = 0
    for _, e in ipairs(ends) do if e.id == id then have = have + 1 end end
    local p = windower.ffxi.get_player()
    local want = 0
    for _, b in ipairs(p and p.buffs or {}) do if b == id then want = want + 1 end end
    if have < math.max(1, want) then ends[#ends + 1] = {id = id}; ends_t = ends_t or os.clock() end
    if draw then draw() end
end)
windower.register_event('incoming chunk', function(id, data)
    if id == 0x063 and #data >= 0xC8 and u16(data, 0x04) == 9 then
        take_buffs(data)
        if draw then draw() end                          -- drawn right away, as the game draws its own
    elseif id == 0x037 and #data >= 0x54 then
        -- your character update: the game's own buff list, in the order it draws its icons. It often comes before
        -- the timers (0x063), so a new buff's place in the row is taken from here at once; times follow with 0x063.
        local list = {}
        for i = 0, 31 do
            local low = data:byte(0x04 + i + 1) or 255
            local byte = data:byte(0x4C + math.floor(i / 4) + 1) or 0
            local hi = math.floor(byte / 4 ^ (i % 4)) % 4
            local b = low + 256 * hi
            if b ~= 255 and b ~= 0 then list[#list + 1] = b end
        end
        local old, used = ends, {}
        local new = {}
        for _, b in ipairs(list) do
            local found
            for i, e in ipairs(old) do
                if not used[i] and e.id == b then used[i] = true; found = e; break end
            end
            new[#new + 1] = found or {id = b}
        end
        local same = #new == #old
        if same then for i = 1, #new do if new[i] ~= old[i] then same = false; break end end end
        if not same then
            ends, ends_t = new, os.clock()
            if draw then draw() end
        end
    end
end)

---------------------------------------------------------------- what to draw
local demo = nil                     -- the made-up buffs while //bb demo is on
local DEMO = {{425, 0}, {40, 1721}, {41, 1719}, {33, 171}, {43, 132}, {42, 47}, {116, 90}, {251, 1445}, {39, 300}, {580, 85},
    {198, 145}, {317, 290}, {198, 144}, {321, 288}, {214, 143}, {523, 88}, {523, 87}, {272, 95}, {618, 45 * 3600 + 1500}}     -- (1.9.3) songs, rolls, runes, Aftermath
-- //bb demo debuffs: made-up debuffs shown big (Amnesia, Paralysis, Silence, Doom...) next to a few buffs
local DEMO_BUFFS = DEMO
local DEMO_DEBUFFS = {{425, 0}, {16, 58}, {15, 27}, {4, 115}, {6, 64}, {13, 172}, {3, 88}, {135, 41}, {40, 1721}, {41, 1719},
    {33, 171}, {43, 132}, {116, 90}, {42, 74}, {37, 236}, {36, 290}, {39, 512}, {113, 3540}, {251, 1640},
    {196, 141}, {196, 139}, {214, 143}, {198, 145}, {198, 144}, {199, 146}, {195, 147}, {200, 148}}
local DEMO_KIND = nil                -- 'buffs' or 'debuffs' while a demo is on
local DEMO_BIG = {}                   -- shown big only while that demo is on (your own big list isn't touched)

local LONG = 6 * 3600                -- (1.12.0) over this is a long buff: its time shows only with long_times on
local function left_of(end_c, now)
    local left = end_c and math.max(0, end_c - now) or nil
    if left and left > LONG and st and st.long_times == false then return nil end
    return left
end
local function current()             -- {{id, left}} in the game's order
    if demo then
        local now, out = os.clock(), {}
        for _, b in ipairs(DEMO) do out[#out + 1] = {id = b[1], left = b[2] > 0 and left_of(demo + b[2], now) or nil} end
        return out
    end
    -- straight from the game's own buff list (packet 0x063), the moment it arrives: the same list, in the same
    -- order and at the same time as the game draws its icons. (Your character's buff list catches up a little later.)
    local now = os.clock()
    for b, t in pairs(cancelled) do
        if now - t > 4 then
            cancelled[b] = nil
            -- (1.11.2) still there: the server wouldn't cancel it. Remembered, so it isn't offered or hidden again
            local still = false
            for _, e in ipairs(ends) do if e.id == b then still = true end end
            local p = not still and windower.ffxi.get_player()
            if p then for _, x in ipairs(p.buffs or {}) do if x == b then still = true end end end
            local many = CXL and CXL.bulk[b]                 -- (1.13.0) one of many cancelled at once: may be back because it was
            if many then CXL.bulk[b] = nil end               -- cast again, so nothing is learned from that
            if still and not many and not LEARNED[b] and st then
                LEARNED[b] = true
                st.no_cancel = tostring(st.no_cancel or '') .. b .. ';'
                config.save(st)
            end
        end
    end
    if ends_t and now - ends_t < 30 then
        local out = {}
        for _, e in ipairs(ends) do
            if not cancelled[e.id] then out[#out + 1] = {id = e.id, left = left_of(e.end_c, now)} end
        end
        return out
    end
    local p = windower.ffxi.get_player()
    if not p then return {} end
    local out, used = {}, {}
    for _, id in ipairs(p.buffs or {}) do
        if id and id ~= 255 and id > 0 and not cancelled[id] then
            local left
            for i, e in ipairs(ends) do                       -- the time of the same buff (in order, for buffs you have twice)
                if not used[i] and e.id == id then
                    used[i] = true
                    left = left_of(e.end_c, os.clock())
                    break
                end
            end
            out[#out + 1] = {id = id, left = left}
        end
    end
    return out
end

local function fmt(left)
    if not left then return '' end
    if left >= 100 * 3600 then return math.floor(left / 86400) .. 'd' end
    if left >= 3600 then return math.floor(left / 3600) .. 'h' end
    if left >= 600 then return math.floor(left / 60) .. 'm' end
    if left >= 60 then return ('%d:%02d'):format(math.floor(left / 60), math.floor(left % 60)) end
    return tostring(math.floor(left))
end

local function style_file(style, id)
    if style == 'xivparty' then
        local p = XIVP .. id .. '.png'                       -- "Same As XivParty": your XivParty pictures, else BuffBar's own
        if windower.file_exists(p) then return p end
        return ICONS .. id .. '.png'
    end
    return STYLES .. style .. '/' .. id .. '.png'
end
local function picture(id)
    local own = OWN .. id .. '.png'
    if windower.file_exists(own) then return own end
    if IS_FAVOR[id] and st and st.favor_style and st.favor_style ~= 'xivparty' then
        local p = style_file(st.favor_style, id)
        if windower.file_exists(p) then return p end
    end
    -- (1.11.0) Icons From: your own folder (data/icons/<buff id>.png or .bmp), or your icon pack through XIPivot.
    -- A buff the chosen place doesn't have falls back to BuffBar's own picture.
    local src = st and st.icon_source or 'buffbar'
    if src == 'own' then
        for _, ext in ipairs({'.png', '.bmp'}) do
            local p = MYICONS .. id .. ext
            if windower.file_exists(p) then return p end
        end
    elseif src == 'pack' and GI and GI.pack_path then
        local p = GI.pack_path(id)
        if p then return p end
    end
    -- (1.8.9) the bundled picture, unless it's missing or the gold placeholder (newer buffs such as Limbus'):
    -- then the real icon from your icon pack or game files (gameicons.lua), else XivParty's, else the placeholder
    local mine = ICONS .. id .. '.png'
    if not GI or not GI.needs_real(mine) then
        if windower.file_exists(mine) then return mine end
    end
    local real = GI and GI.path(id)
    if real then return real end
    local xp = XIVP .. id .. '.png'
    if windower.file_exists(xp) and (not GI or not GI.needs_real(xp)) then return xp end
    if windower.file_exists(mine) then return mine end
    if windower.file_exists(xp) then return xp end
    return nil
end

-- (1.8.6) Is the HideStatus pack (the see-through status icons, in BuffBar's XIPivot folder) set up in XIPivot?
-- 'ok', 'noxipivot', 'nofolder' (not copied into XIPivot's DATs yet) or 'notlisted' (not in XIPivot's overlays)
local function hidestatus_state()
    if HIDE and HIDE.now(true) == 'yes' then return 'ok' end                -- (1.14.0) BuffBar keeps them off itself
    local root = windower.windower_path .. 'addons/XIPivot/'
    if not windower.file_exists(root .. 'XIPivot.lua') then return 'noxipivot' end
    if not windower.file_exists(root .. 'data/DATs/HideStatus/ROM/119/57.DAT') then return 'nofolder' end
    local f = io.open(root .. 'data/settings.xml', 'r')
    local x = f and f:read('*a') or ''
    if f then f:close() end
    local list = x:match('<overlays>(.-)</overlays>') or ''
    for name in list:gmatch('[^,]+') do
        if name:match('^%s*(.-)%s*$') == 'HideStatus' then return 'ok' end
    end
    return 'notlisted'
end
-- (1.14.0) is the see-through pack in use as well?
function XIP_HIDES() local f = io.open(windower.windower_path .. 'addons/XIPivot/data/settings.xml', 'r'); local x = f and f:read('*a') or ''; if f then f:close() end return ((x:match('<overlays>(.-)</overlays>') or ''):find('HideStatus', 1, true)) ~= nil end
-- (1.12.9) the pack only has the game's Type 2 icons: on Type 1 everything is set up right and the normal ones still show
local ICON_TYPE = 'Still see the game\'s small icons? Set Icon Type to 2 in the game (Menu > Config > Misc), then zone once. If they\'re still there, close the game and start it again.'
local HIDE_HELP = {
    noxipivot = 'The game\'s own small icons still show: hiding them needs the XIPivot addon (github.com/HealsCodes/XIPivot). See BuffBar\'s XIPivot folder, README.txt.',
    nofolder  = 'The game\'s own small icons still show: copy BuffBar\'s XIPivot\\HideStatus folder into XIPivot\\data\\DATs, then //pivot a HideStatus and zone. (README.txt there.)',
    notlisted = 'The game\'s own small icons still show: type //pivot a HideStatus and zone (or restart).',
}

---------------------------------------------------------------- buff groups
-- Songs, rolls and runes are kept side by side, with a border round each group (Group Borders in the right-click menu).
-- Which group a buff is in comes from its name, so new songs or rolls join by themselves.
local GROUPS = {
    {key = 'songs', label = 'Songs', color = {120, 200, 255}, words = {'paeon', 'ballad', 'minne', 'minuet', 'madrigal', 'prelude',
        'mambo', 'aubade', 'pastoral', 'hum', 'fantasia', 'operetta', 'capriccio', 'serenade', 'round', 'gavotte', 'fugue',
        'rhapsody', 'aria', 'march', 'etude', 'carol', 'hymnus', 'mazurka', 'sirvente', 'dirge', 'scherzo'}},
    {key = 'rolls', label = 'Rolls', color = {235, 170, 80}, ends = ' roll'},
    {key = 'runes', label = 'Runes', color = {160, 230, 140}, words = {'ignis', 'gelus', 'flabra', 'tellus', 'sulpor', 'unda', 'lux', 'tenebrae'}},
}
local AFTERMATH = {[270] = true, [271] = true, [272] = true, [273] = true}     -- (1.8.9) Last by default (see Icon Order)
-- (1.9.2) buffs put first or last by hand: st.pins = "id:first,id:last"
local PINS, PINS_SRC = {}, nil
local function pins_now()
    if st.pins ~= PINS_SRC then
        PINS, PINS_SRC = {}, st.pins
        for id, w in tostring(st.pins or ''):gmatch('(%d+):(%a+)') do
            if w == 'first' or w == 'last' then PINS[tonumber(id)] = w end
        end
    end
    return PINS
end
local function pin_set(id, w)
    local p = pins_now()
    p[id] = w
    local l = {}
    for k, v in pairs(p) do l[#l + 1] = k .. ':' .. v end
    table.sort(l)
    st.pins = table.concat(l, ',')
    PINS_SRC = st.pins
    config.save(st)
end
local ORDER_CHOICES = {
    {'first', 'First'}, {'refresh', 'Right After Refresh'}, {'game', 'In The Game\'s Order'}, {'last', 'Last'},
}
local ORDER_KINDS = {{'rolls', 'Rolls'}, {'songs', 'Songs'}, {'runes', 'Runes'}, {'am', 'Aftermath'}}
local function order_label(kind)
    local v = st['order_' .. kind]
    if kind == 'songs' and v == 'rolls' then return 'Right After The Rolls' end
    for _, c in ipairs(ORDER_CHOICES) do if c[1] == v then return c[2] end end
    return v
end
local GROUP_BY = {}
for _, g in ipairs(GROUPS) do
    GROUP_BY[g.key] = g
    g.set = {}
    for _, w in ipairs(g.words or {}) do g.set[w] = true end
end
local GROUP_OF = {}                  -- buff id -> group (false: none), worked out once
local function group_of(id)
    local g = GROUP_OF[id]
    if g == nil then
        g = false
        local r = res.buffs[id]
        local n = r and (r.en or r.english) and (r.en or r.english):lower() or ''
        local last = n:match('(%a+)$') or ''
        for _, gr in ipairs(GROUPS) do
            if (gr.ends and n:sub(-#gr.ends) == gr.ends) or (gr.set[last] and n:match('^%a+ ?%a*$')) then g = gr; break end
        end
        GROUP_OF[id] = g
    end
    return g or nil
end
local function group_on(key)
    for k in (type(st.groups) == 'string' and st.groups or ''):gmatch('[%a]+') do if k == key then return true end end
    return false
end
local GLOW_COLORS = {{'blue', 'Blue Aura', {70, 170, 255}}, {'gold', 'Gold', {255, 200, 80}}, {'purple', 'Purple', {190, 110, 255}},
    {'green', 'Green', {110, 240, 150}}, {'own', 'Each Group Its Own'}, {'theme', 'Same As The Bar\'s Theme'},
    {'day', 'Today\'s Element (Vana\'diel Day)'},
    {'el_fire', 'Fire Crystal', {255, 90, 50}}, {'el_ice', 'Ice Crystal', {120, 220, 255}}, {'el_wind', 'Wind Crystal', {110, 240, 120}},
    {'el_earth', 'Earth Crystal', {230, 180, 70}}, {'el_lightning', 'Lightning Crystal', {190, 120, 255}}, {'el_water', 'Water Crystal', {70, 140, 255}},
    {'el_light', 'Light Crystal', {255, 250, 220}}, {'el_dark', 'Dark Crystal', {150, 80, 200}},
    {'mythril', 'Mythril Silver', {200, 215, 235}}, {'gil', 'Gil Gold', {255, 215, 90}}, {'moogle', 'Moogle Pom Red', {240, 60, 90}},
    {'chocobo', 'Chocobo Yellow', {255, 225, 70}}, {'tonberry', 'Tonberry Lantern', {255, 160, 50}}, {'aura', 'Abyssea Aura Teal', {60, 230, 200}}}
-- (1.10.0) the element of each Vana'diel day: Firesday, Earthsday, Watersday, Windsday, Iceday, Lightningday, Lightsday, Darksday
local DAY_COLOR = {[0] = {255, 90, 50}, {230, 180, 70}, {70, 140, 255}, {110, 240, 120}, {120, 220, 255}, {190, 120, 255}, {255, 250, 220}, {150, 80, 200}}
-- (1.9.3) the 31 themes' border colours, for the borders alone
for _, t in ipairs(THEMES) do
    local b = t[3] or t[5]
    if b then GLOW_COLORS[#GLOW_COLORS + 1] = {'th_' .. t[1], t[1]:sub(1, 1):upper() .. t[1]:sub(2) .. ' Theme', {b[1], b[2], b[3]}} end
end
function glow_color(g)
    local want = st.group_color or 'blue'
    if want == 'own' then return g.color end
    if want == 'theme' then return (THEME[st.theme] or THEME.classic).border or {200, 200, 200} end
    if want == 'day' then
        local info = windower.ffxi.get_info()
        return DAY_COLOR[info and info.day or 0] or DAY_COLOR[0]
    end
    for _, c in ipairs(GLOW_COLORS) do if c[1] == want and c[3] then return c[3] end end
    return GLOW_COLORS[1][3]
end
local GB_STYLES = {{'glow', 'Soft Glow'}, {'solid', 'Solid Line'}, {'double', 'Double Line'}, {'corners', 'Corners Only'},
    {'under', 'Line Underneath'}, {'menu', 'Game Menu Window'}, {'crystal', 'Crystal Corners'}, {'brackets', 'Brackets'},
    {'pillars', 'Pillars (Sides Only)'}, {'banner', 'Banner (Thick Top)'}, {'dotted', 'Moogle Pom Dots'}, {'ticks', 'Rune Ticks'},
    {'ground', 'Ground Glow'}, {'halo', 'Halo (Wide Glow)'}, {'none', 'No Border'}}
local GB_EFFECTS = {{'still', 'Still'}, {'pulse', 'Pulse'}, {'slow', 'Slow Breathe'}, {'shimmer', 'Shimmer'}, {'twin', 'Twin Sparks'},
    {'sparkle', 'Crystal Sparkle'}, {'flicker', 'Flicker (Firelight)'}, {'wave', 'Wave (Water)'}, {'blink', 'Warning Blink'},
    {'elements', 'Elemental Cycle'}, {'rainbow', 'Rainbow'}, {'chase', 'Moogle Chase'}, {'chasedots', 'Moogle Chase (Eats The Dots)'}}
-- how many moving sparks each effect needs, per group
local GB_SPARKS = {shimmer = 1, twin = 2, sparkle = 3, chase = 2, chasedots = 2}
-- (1.10.1) Moogle Chase: a moogle face runs round the border with a goblin face after it, both mouths going.
-- The faces are pictures (icons/chase), kept in their own pools: one for the bar, one for the Settings preview.
local CHASE = {bar = {}, pv = {}, dir = windower.addon_path .. 'icons/chase/'}
local function chase_hide(pool, from) for i = from or 1, #pool do pool[i]:hide() end end
local GB_FILLS = {{'off', 'Off', 0}, {'faint', 'Faint', 40}, {'strong', 'Strong', 85}}
-- the pieces of one group's border: {x, y, w, h, alpha}, the fill first (pieces = 'fill' or 'ring')
local function gb_pieces(x1, y1, x2, y2, lw)
    local out = {}
    local fa = 40
    for _, f in ipairs(GB_FILLS) do if f[1] == (st.gb_fill or 'faint') then fa = f[3] end end
    if fa > 0 then out[#out + 1] = {x1, y1, x2 - x1, y2 - y1, fa, 'fill'} end
    local function ring(o, a)
        local ax, ay, bx, by = x1 - o, y1 - o, x2 + o, y2 + o
        out[#out + 1] = {ax, ay, bx - ax, lw, a}; out[#out + 1] = {ax, by - lw, bx - ax, lw, a}
        out[#out + 1] = {ax, ay + lw, lw, by - ay - 2 * lw, a}; out[#out + 1] = {bx - lw, ay + lw, lw, by - ay - 2 * lw, a}
    end
    local style = st.gb_style or 'glow'
    if st.gb_effect == 'chasedots' then style = 'pacdots' end         -- (1.10.4) the chase brings its own dots
    if style == 'glow' then
        for r, a in ipairs({230, 110, 45}) do ring((r - 1) * lw, a) end           -- sharp inside, softer outside
    elseif style == 'solid' then ring(0, 255)
    elseif style == 'double' then ring(0, 255); ring(2 * lw, 190)
    elseif style == 'corners' then
        local L = math.max(3 * lw, math.floor(math.min(x2 - x1, y2 - y1) / 3))
        for _, c in ipairs({{x1, y1, 1, 1}, {x2, y1, -1, 1}, {x1, y2, 1, -1}, {x2, y2, -1, -1}}) do
            local cx, cy, sx, sy = c[1], c[2], c[3], c[4]
            out[#out + 1] = {sx > 0 and cx or cx - L, sy > 0 and cy or cy - lw, L, lw, 255}
            out[#out + 1] = {sx > 0 and cx or cx - lw, sy > 0 and cy or cy - L, lw, L, 255}
        end
    elseif style == 'under' then out[#out + 1] = {x1, y2 - lw, x2 - x1, lw, 255}
    elseif style == 'menu' then                                  -- like the game's own windows: a bright edge, a dim one inside
        ring(0, 255); ring(-2 * lw, 110)
    elseif style == 'crystal' then                               -- a little crystal at each corner, thin lines between
        ring(0, 120)
        local d = 3 * lw
        for _, c in ipairs({{x1, y1}, {x2, y1}, {x1, y2}, {x2, y2}}) do
            out[#out + 1] = {c[1] - d, c[2] - math.floor(d / 3), 2 * d, math.max(lw, math.floor(2 * d / 3)), 255}
            out[#out + 1] = {c[1] - math.floor(d / 3), c[2] - d, math.max(lw, math.floor(2 * d / 3)), 2 * d, 255}
        end
    elseif style == 'brackets' then                              -- [ ] at the two ends
        local L = math.max(3 * lw, math.floor((x2 - x1) / 8))
        for _, sx in ipairs({1, -1}) do
            local ex = sx > 0 and x1 or x2 - lw
            out[#out + 1] = {ex, y1, lw, y2 - y1, 255}
            out[#out + 1] = {sx > 0 and x1 or x2 - L, y1, L, lw, 255}
            out[#out + 1] = {sx > 0 and x1 or x2 - L, y2 - lw, L, lw, 255}
        end
    elseif style == 'pillars' then
        out[#out + 1] = {x1 - lw, y1, 2 * lw, y2 - y1, 255}; out[#out + 1] = {x2 - lw, y1, 2 * lw, y2 - y1, 255}
    elseif style == 'banner' then
        out[#out + 1] = {x1, y1 - 2 * lw, x2 - x1, 3 * lw, 255}; ring(0, 120)
    elseif style == 'dotted' then                                -- round-ish dots all the way round
        local step = math.max(5 * lw, 6)
        for x = x1, x2 - lw, step do out[#out + 1] = {x, y1, 2 * lw, 2 * lw, 255}; out[#out + 1] = {x, y2 - 2 * lw, 2 * lw, 2 * lw, 255} end
        for y = y1 + step, y2 - step, step do out[#out + 1] = {x1, y, 2 * lw, 2 * lw, 255}; out[#out + 1] = {x2 - 2 * lw, y, 2 * lw, 2 * lw, 255} end
    elseif style == 'pacdots' then                               -- (1.10.4) bigger dots on the line, for the moogle to eat
        local d = math.max(3, 2 * lw + 1)
        local step = math.max(4 * d, 12)
        local function dot(cx, cy, k) local s_ = math.floor(d * (k or 1)); out[#out + 1] = {math.floor(cx - s_ / 2), math.floor(cy - s_ / 2), s_, s_, 255, 'dot', cx, cy} end
        for x = x1 + step / 2, x2 - step / 4, step do dot(x, y1); dot(x, y2) end
        for y = y1 + step / 2, y2 - step / 4, step do dot(x1, y); dot(x2, y) end
        dot(x1, y1, 2); dot(x2, y1, 2); dot(x2, y2, 2); dot(x1, y2, 2)          -- the big ones in the corners
    elseif style == 'ticks' then                                 -- short marks along the top and bottom, like runes
        ring(0, 90)
        local step = math.max(8 * lw, 10)
        for x = x1 + step / 2, x2 - lw, step do
            out[#out + 1] = {math.floor(x), y1 - 2 * lw, lw, 3 * lw, 255}
            out[#out + 1] = {math.floor(x), y2 - lw, lw, 3 * lw, 255}
        end
    elseif style == 'ground' then                                -- a glow rising from under the group
        for r, a in ipairs({255, 150, 80, 40}) do out[#out + 1] = {x1, y2 - r * lw, x2 - x1, lw, a} end
    elseif style == 'halo' then
        for r, a in ipairs({200, 120, 70, 40, 20}) do ring((r - 1) * lw, a) end
    end
    return out
end
local function group_set(key, on)
    local l = {}
    for _, g in ipairs(GROUPS) do
        if (g.key == key and on) or (g.key ~= key and group_on(g.key)) then l[#l + 1] = g.key end
    end
    st.groups = table.concat(l, ',')
end

---------------------------------------------------------------- drawing
local UI = {slots = {}, ready = false, geo = nil, rects = {}}
local FONT = {font = 'Arial', size = 9, alpha = 255, red = 255, green = 255, blue = 255, stroke = {width = 2, alpha = 220, red = 0, green = 0, blue = 0}}

-- pictures and words only told what changed (Windower redraws on every call, which costs frames)
local FAST = {'pos', 'size', 'path', 'text', 'color', 'alpha'}
local function fast(o)
    for _, n in ipairs(FAST) do
        local orig = o[n]
        if orig then
            local key = '_c_' .. n
            o[n] = function(self, a, b, c)
                if a == nil then return orig(self) end
                local k = c ~= nil and (tostring(a) .. ',' .. tostring(b) .. ',' .. tostring(c))
                    or (b ~= nil and (tostring(a) .. ',' .. tostring(b)) or a)
                if self[key] == k then return end
                self[key] = k
                return orig(self, a, b, c)
            end
        end
    end
    local show, hide = o.show, o.hide
    o.show = function(self) if self._c_vis ~= true then self._c_vis = true; show(self) end end
    o.hide = function(self) if self._c_vis ~= false then self._c_vis = false; hide(self) end end
    return o
end

local function plain(color)          -- a solid rectangle (no picture)
    local im = images.new({color = {alpha = color[4] or 255, red = color[1], green = color[2], blue = color[3]},
        pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false})
    fast(im); im:hide()
    return im
end

-- Each buff has its own picture object, loaded ahead of time (hidden) for the buffs you have big, the ones in the
-- demo, and every buff you've had before; so a new buff's icon is ready the moment the game shows its own.
local ICON = {}
local function icon(id, n)
    local key = (n and n > 1) and (id .. '#' .. n) or id          -- a buff you have twice (two bards' songs) gets a second one
    local o = ICON[key]
    if o == nil then
        local p = picture(id)
        if not p then ICON[key] = false; return nil end
        o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {path = p, fit = false},
            pos = {x = -200, y = -200}, size = {width = 24, height = 24}, draggable = false})
        fast(o); o:hide()
        o._wait, o._born = 2, os.clock()             -- a new picture shows white until loaded: it waits two frames
        ICON[key] = o
    end
    return o or nil, key
end
local SEEN = {}
local function preload()
    for id in pairs(BIG) do icon(id) end
    for _, b in ipairs(DEMO) do icon(b[1]) end
    SEEN = {}
    if type(st.seen) ~= 'string' then st.seen = '' end
    for s_ in st.seen:gmatch('%d+') do local id = tonumber(s_); SEEN[id] = true; icon(id) end
    LEARNED = {}
    for s_ in tostring(st.no_cancel or ''):gmatch('%d+') do LEARNED[tonumber(s_)] = true end   -- (1.11.2)
end
local seen_dirty = false
local function saw(id)
    if SEEN[id] then return end
    SEEN[id] = true
    local l = {}
    for x in (type(st.seen) == 'string' and st.seen or ''):gmatch('%d+') do l[#l + 1] = x end
    l[#l + 1] = tostring(id)
    while #l > 120 do table.remove(l, 1) end
    st.seen = table.concat(l, ',')
    seen_dirty = true
end

local function make()
    local th = THEME[st.theme] or THEME.classic
    UI.bg = plain(th.bg)
    UI.edge = {}
    for i = 1, 4 do UI.edge[i] = plain(th.border or {0, 0, 0, 0}) end
    UI.cover = {}
    for i = 1, 32 do UI.cover[i] = plain({16, 16, 22, 235}) end    -- over the game's own timers, when its icons are hidden
    -- the glow round a group: a faint fill and three rings, brightest inside; made before any icon, so it stays behind them
    UI.gb = {}
    for i = 1, 8 * 40 do UI.gb[i] = plain({255, 255, 255, 255}) end
    UI.glow = {}                                                     -- what's lit now: {image, its full alpha}
    for i = 1, 32 do
        local back = plain({12, 12, 16, 255})           -- behind the icon: hides the game's own icon under it
        local plate = plain({16, 16, 22, 235})          -- under the icon: covers the game's own timer there
        local t = texts.new('', {pos = {x = 0, y = 0}, text = FONT, bg = {visible = false}, flags = {bold = true, draggable = false}, padding = 0})
        fast(t); t:hide()
        UI.slots[i] = {t = t, plate = plate, back = back}
    end
end

local function paint_theme()
    local th = THEME[st.theme] or THEME.classic
    local c = th.bg
    UI.bg:color(c[1], c[2], c[3]); UI.bg:alpha(c[4])
    local b = th.border
    for i = 1, 4 do
        if b then UI.edge[i]:color(b[1], b[2], b[3]); UI.edge[i]:alpha(b[4]) end
    end
end

local function hide_all()
    UI.bg:hide()
    for i = 1, 4 do UI.edge[i]:hide() end
    for _, s in ipairs(UI.slots) do s.t:hide(); s.plate:hide(); s.back:hide() end
    for _, c in ipairs(UI.cover or {}) do c:hide() end
    for _, c in ipairs(UI.gb or {}) do c:hide() end
    chase_hide(CHASE.bar)
    UI.glow = {}
    for _, o in pairs(ICON) do if o then o:hide() end end
    UI.geo, UI.rects = nil, {}
end

local last_sig = nil
-- (1.11.0) after Icons From changes: every picture is made again from the new place
local function reload_icons()
    for key, o in pairs(ICON) do if o then o:hide(); o:destroy() end; ICON[key] = nil end
    preload(); last_sig = nil; draw()
end
local function set_icon_source(v)
    if (st.icon_source or 'buffbar') == v then return end
    st.icon_source = v; config.save(st)
    if v == 'own' then
        if not windower.dir_exists(MYICONS) then windower.create_dir(MYICONS) end
        msg('Icons from your own folder: put <buff id>.png (or .bmp) in addons\\BuffBar\\data\\icons. Updates never touch it. A buff with no picture there uses BuffBar\'s own.')
    elseif v == 'pack' then
        if GI and GI.has_pack and not GI.has_pack() then msg('No icon pack with status icons found in XIPivot: the game\'s own icons are used where they can be, else BuffBar\'s.')
        else msg('Icons from your icon pack (through XIPivot), in XIPivot\'s own order. A buff it doesn\'t have uses BuffBar\'s own.') end
    else msg('Icons: BuffBar\'s own (KenshiDRK\'s set).') end
    reload_icons()
end
-- (1.10.6) the Settings window and the right-click list change it here, at once: they used to send //bb gameicons,
-- which only ran a moment later, so the window still showed the old choice
set_game_hidden = function(v)
    if (st.game_hidden and true or false) == v then return end
    st.game_hidden = v; config.save(st); last_sig = nil; draw()
    local own = HIDE and HIDE.now(st.game_hidden) or 'no'
    if not st.game_hidden then
        return msg('The game\'s own icons: shown.' .. (XIP_HIDES() and ' They\'re still see-through because of the HideStatus pack: //pivot r HideStatus, then zone or restart.' or ''))
    end
    if own == 'yes' then return msg('The game\'s own icons and their times: hidden. Resize and move freely.') end
    local hs = hidestatus_state()
    if hs ~= 'ok' then msg(HIDE_HELP[hs]) else msg('The game\'s own icons: hidden by the HideStatus pack.'); msg(ICON_TYPE) end      -- (1.12.9)
end
-- (1.9.4) the macro bar: the game shows it while Ctrl or Alt is held, often right where the bar sits
local MAC = {ctrl = false, alt = false}
local function mac_up_why()
    if not (MAC.ctrl or MAC.alt) or not st or (st.in_macro or 'faded') == 'normal' then return false, 'no Ctrl/Alt held (or set to Stay As It Is)' end
    -- (1.9.6) a held key keeps repeating; when none came for a while it was let go where BuffBar couldn't see
    -- (Alt+Tab to another window, a click outside the game): never stuck see-through
    -- (1.10.1) Windower doesn't always repeat a held key, so the 1.2 s guess let the bar blink back for a frame now and
    -- then (a timer showing through the macro bar). Leaving the game window is what lets a key go unseen: that's
    -- checked instead. Only a Windower with no has_focus still guesses, and more patiently.
    if windower.has_focus then
        if windower.has_focus() == false then MAC.ctrl, MAC.alt = false, false; return false, 'the game window is not in front' end
    elseif os.clock() - (MAC.t or 0) > 6 then MAC.ctrl, MAC.alt = false, false; return false, 'no key seen for 6 s' end
    local info = windower.ffxi.get_info()
    if info and info.chat_open then return false, 'the chat line is open' end                    -- typing (Ctrl+V and so on): no macro bar
    if UI.mouse_on then return false, 'the mouse is on the bar' end                                -- the mouse is on the bar (Ctrl + wheel to resize)
    return true, 'Ctrl/Alt held'
end
-- (1.10.2) //bb macro debug: says in the chat log each time the macro bar is taken as up or down, and why
function MAC.up()
    local up, why = mac_up_why()
    if MAC.debug and up ~= MAC.last_up then
        MAC.last_up = up
        windower.add_to_chat(207, ('[BuffBar] %.2f macro bar %s: %s'):format(os.clock(), up and 'UP' or 'down', why or '?'))
    end
    return up
end
---------------------------------------------------------------- the game's buff menu
-- The game's cursor moves over its own (hidden) small icons, not these. While the game's buff menu is open, the icon
-- here that the game's cursor is on gets a glowing frame. The menu's name is read from game memory (libs/_BuffMenu1.dll);
-- the cursor itself is followed by the Left / Right keys (the game reopens the menu where its cursor was last).
local MENU_DLL
do
    package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
    for _, n in ipairs({'_BuffMenu2', '_BuffMenu1'}) do       -- newest first (the game keeps a loaded one locked)
        local ok, m = pcall(require, n)
        if ok and type(m) == 'table' and m.name then MENU_DLL = m; break end
    end
end
local CUR = {on = false, i = 1, bars = nil, keys = {}}
function CUR.make()
    CUR.kill()
    CUR.bars = {}
    for n = 1, 4 do                                  -- made when the menu opens: newest pictures draw on top
        local im = images.new({color = {alpha = 255, red = 255, green = 225, blue = 120}, pos = {x = 0, y = 0},
            size = {width = 1, height = 1}, draggable = false})
        im:hide()
        CUR.bars[n] = im
    end
end
function CUR.kill()
    for _, b in ipairs(CUR.bars or {}) do b:hide(); b:destroy() end
    CUR.bars = nil
end
function CUR.place(list)
    if not CUR.on or not CUR.bars then return end
    local n = #list
    if n == 0 then for _, b in ipairs(CUR.bars) do b:hide() end return end
    if CUR.i > n then CUR.i = n end          -- fewer buffs than before: the game's cursor is on the last one
    -- the buff the game's cursor is on (the k-th of its kind, for buffs you have twice), and its icon here
    local id, k = list[CUR.i].id, 0
    for j = 1, CUR.i do if list[j].id == id then k = k + 1 end end
    local r
    for _, q in ipairs(UI.rects or {}) do if q.id == id and q.occ == k then r = q; break end end
    if not r then for _, b in ipairs(CUR.bars) do b:hide() end return end
    local t = math.max(2, round(2 * st.size))
    local x, y, sz = r.x - t, r.y - t, r.isize + 2 * t
    CUR.bars[1]:pos(x, y);           CUR.bars[1]:size(sz, t)
    CUR.bars[2]:pos(x, y + sz - t);  CUR.bars[2]:size(sz, t)
    CUR.bars[3]:pos(x, y);           CUR.bars[3]:size(t, sz)
    CUR.bars[4]:pos(x + sz - t, y);  CUR.bars[4]:size(t, sz)
    for _, b in ipairs(CUR.bars) do b:show() end
end

function draw()
    if not UI.ready or not st then return end
    -- in a cutscene (or any event) the game hides its own interface: so does the bar
    local pl = windower.ffxi.get_player()
    if not demo and pl and (pl.status == 4 or pl.status == 33) then
        if not UI.hidden_cs then UI.hidden_cs = true; hide_all(); last_sig = nil end
        return
    end
    UI.hidden_cs = nil
    if CUR.other and st.in_menus == 'hide' and not demo then         -- an item or equipment menu is open: out of its way
        if not UI.hidden_menu then UI.hidden_menu = true; hide_all(); last_sig = nil end
        return
    end
    UI.hidden_menu = nil
    if MAC.up() and st.in_macro == 'hide' then                         -- (1.9.4) the macro bar is up: out of its way
        if not UI.hidden_macro then UI.hidden_macro = true; hide_all(); last_sig = nil end
        return
    end
    UI.hidden_macro = nil
    -- (1.10.3) see-through for the macro bar is settled once, here: timers, plates and borders are then never shown
    -- at all. Shown and hidden again within the same draw, a timer still got through for a frame now and then.
    local fading = MAC.up() and st.in_macro == 'faded'
    local function vis(o) if fading then o:hide() else o:show() end end
    local list = current()
    if #list == 0 then
        -- no buffs: nothing drawn, but the spot still takes a right-click (menu) or a drag; it shows faintly
        -- while the mouse is on it so you can find it
        hide_all(); last_sig = nil
        local k0 = st.size
        local pad0 = round(4 * k0)
        local x0, y0 = st.pos.x, st.pos.y
        UI.geo = {x = x0, y = y0, w = pad0 * 2 + round(st.small * k0) * 3, h = pad0 * 2 + round(st.small * k0) + (st.times and round(11 * k0) or 0)}
        UI.empty = true
        if UI.hover_empty then
            local th = THEME[st.theme] or THEME.classic
            local c = th.btn_on or {80, 120, 200}
            UI.bg:color(c[1], c[2], c[3]); UI.bg:alpha(90)
            UI.bg:pos(UI.geo.x, UI.geo.y); UI.bg:size(UI.geo.w, UI.geo.h); UI.bg:show()
        end
        return
    end
    if UI.empty then UI.empty = false; paint_theme() end
    -- in the game's buff menu (with Shrink In Buff Menu on): every icon at the game's own size and spot, in the
    -- game's order, so the game's own cursor box sits around the right one
    -- (1.12.1) in the item and equipment menus a bar you've moved somewhere else stays where you put it
    local moved = st.placed and (math.abs(st.pos.x - GAME_ICONS.x) > 40 or math.abs(st.pos.y - GAME_ICONS.y) > 40)
    local shrink = (CUR.on and st.menu_shrink or CUR.other and st.in_menus == 'small' and not moved) and not demo
    local k = shrink and (GAME_SIZE / st.small) or st.size
    local sm, bg_ = round(st.small * k), round(st.big * k)
    if shrink then bg_ = sm end
    local pad, gap = round(4 * k), round(3 * k)
    local th_ = st.times and round(11 * k) or 0                  -- room for the time under each icon
    -- the small icons wrap into rows of st.row (the big ones stay at the front, as tall as the rows beside them)
    local per_row = shrink and 99 or math.max(1, st.row or 16)
    -- the big ones first, then the small ones, each in the game's order
    local order = {}
    if shrink then for _, b in ipairs(list) do order[#order + 1] = {b = b, big = false} end
    else
            for _, b in ipairs(list) do if BIG[b.id] or (demo and DEMO_BIG[b.id]) then order[#order + 1] = {b = b, big = true} end end
        -- the small ones in the game's order, except that a group's buffs all go where its first one is
        local done, units = {}, {}
        for i, b in ipairs(list) do
            if not done[i] and not (BIG[b.id] or (demo and DEMO_BIG[b.id])) then
                local g = group_of(b.id)
                if g and group_on(g.key) then
                    local u = {}
                    for j = i, #list do
                        local c = list[j]
                        if not done[j] and group_of(c.id) == g and not (BIG[c.id] or (demo and DEMO_BIG[c.id])) then
                            done[j] = true; u[#u + 1] = {b = c, big = false, g = g}
                        end
                    end
                    units[#units + 1] = u
                else done[i] = true; units[#units + 1] = {{b = b, big = false}} end
            end
        end
        -- (1.9.2) the order of the small icons, set in the right-click menu (Icon Order) or with //bb order:
        -- buffs you put first, then each kind set to First, the everyday buffs in the game's order with the kinds
        -- set to After Refresh right after Refresh (or, without Refresh, as late as fits), then the kinds set to
        -- Last, the buffs you put last, and Aftermath (Last by default). Songs set to After The Rolls go right
        -- after the rolls, wherever those are.
        do
            local pins = pins_now()
            local KINDS = {'rolls', 'songs', 'runes', 'am'}
            local where = {rolls = st.order_rolls or 'refresh', songs = st.order_songs or 'rolls',
                runes = st.order_runes or 'game', am = st.order_am or 'last'}
            local by = {rolls = {}, songs = {}, runes = {}, am = {}}
            local pin_f, pin_l, normal = {}, {}, {}
            for _, u in ipairs(units) do
                local g, id = u[1].g, u[1].b.id
                local kind = (g and by[g.key] and g.key) or (AFTERMATH[id] and 'am') or nil
                if pins[id] == 'first' then pin_f[#pin_f + 1] = u
                elseif pins[id] == 'last' then pin_l[#pin_l + 1] = u
                elseif kind then by[kind][#by[kind] + 1] = u
                else normal[#normal + 1] = u end
            end
            local follow = where.songs == 'rolls'
            if follow then where.songs = (#by.rolls > 0) and 'attached' or (where.rolls == 'refresh' and 'refresh' or where.rolls) end
            local F, A, L = {}, {}, {}
            local function add(t, l) for _, u in ipairs(l) do t[#t + 1] = u end end
            local function place(kind, bucket)
                add(bucket, by[kind])
                if kind == 'rolls' and where.songs == 'attached' then add(bucket, by.songs) end
            end
            add(F, pin_f)
            for _, k in ipairs(KINDS) do if where[k] == 'first' then place(k, F) end end
            for _, k in ipairs(KINDS) do if where[k] == 'refresh' then place(k, A) end end
            for _, k in ipairs(KINDS) do if where[k] == 'last' and k ~= 'am' then place(k, L) end end
            add(L, pin_l)
            if where.am == 'last' then place('am', L) end
            -- kinds left in the game's order go back in among the everyday buffs, where the game has them
            local N = {}
            for _, u in ipairs(units) do
                local g, id = u[1].g, u[1].b.id
                local kind = (g and by[g.key] and g.key) or (AFTERMATH[id] and 'am') or nil
                if not pins[id] then
                    if not kind then N[#N + 1] = u
                    elseif where[kind] == 'game' and not u.placed then
                        u.placed = true; N[#N + 1] = u
                        if kind == 'rolls' and where.songs == 'attached' then
                            for _, su in ipairs(by.songs) do if not su.placed then su.placed = true; N[#N + 1] = su end end
                        end
                    end
                end
            end
            -- where the After Refresh ones go
            local after
            for i, u in ipairs(N) do if u[1].b.id == 43 then after = i; break end end
            local n = 0
            for _, u in ipairs(F) do n = n + #u end
            for _, u in ipairs(A) do n = n + #u end
            local room = math.max(0, math.min(#N, per_row - n))
            if not after then after = room
            elseif st.order_top ~= false and #A > 0 then after = math.min(after, room) end
            local out = {}
            add(out, F)
            for i = 1, after do out[#out + 1] = N[i] end
            add(out, A)
            for i = after + 1, #N do out[#out + 1] = N[i] end
            for _, u in ipairs(L) do u.last = true; out[#out + 1] = u end
            units = out
            -- (1.9.6) your own order (Arrange window): the buffs you placed go in that order, the others after them
            -- as the rules put them; a group goes where its first placed buff is
            if st.order_mode == 'custom' and (st.custom_order or '') ~= '' then
                local pos, n = {}, 0
                for id in tostring(st.custom_order):gmatch('%d+') do n = n + 1; pos[tonumber(id)] = pos[tonumber(id)] or n end
                for i, u in ipairs(units) do
                    local best
                    for _, o in ipairs(u) do local p_ = pos[o.b.id]; if p_ and (not best or p_ < best) then best = p_ end end
                    u.key = best or (100000 + i)
                    u.last = nil
                end
                table.sort(units, function(a, b) return a.key < b.key end)
            end
        end
        -- rows: a group is never split between two rows. When it won't fit in what's left of a row, the buffs after
        -- it that do fit move up to fill that row, and the group starts the next one (only a group longer than a
        -- whole row is split).
        local rem = per_row
        local function put(u) for _, o in ipairs(u) do order[#order + 1] = o end; rem = rem - #u end
        while #units > 0 do
            local u = units[1]
            if #u <= rem then table.remove(units, 1); put(u)
            elseif rem == per_row then                          -- longer than a whole row: split it
                table.remove(units, 1)
                for _, o in ipairs(u) do
                    if rem == 0 then o.newrow = true; rem = per_row end
                    order[#order + 1] = o; rem = rem - 1
                end
            else
                local i = 2
                while rem > 0 and i <= #units do
                    if #units[i] <= rem and not units[i].last then put(table.remove(units, i)) else i = i + 1 end
                end
                u[1].newrow = true; rem = per_row
            end
        end
    end
    local x0, y0 = st.pos.x, st.pos.y
    if shrink then x0, y0 = GAME_ICONS.x - pad, GAME_ICONS.y - pad end
    local x = x0 + pad
    local h = 0
    UI.pending = false
    local shown, occ = {}, {}
    UI.rects = {}
    local nsmall, row, xs, maxx = 0, 0, nil, x
    local row_h = sm + (st.times and round(11 * k) or 0) + round(2 * k)
    -- group borders: a box round each run of a group's icons (one per row, if a group goes on to the next row)
    local EX, IN = round(4 * k), round(2 * k)       -- room kept on each side of a group, and how far the box sits out
    local segs, seg = {}, nil
    local function seg_end()
        if seg then segs[#segs + 1] = seg; seg = nil end
    end
    for i, o in ipairs(order) do
        local s = UI.slots[i]
        if not s then break end
        local size = o.big and bg_ or sm
        if not o.big then
            nsmall = nsmall + 1
            if not xs then xs = x end
            if o.newrow and nsmall > 1 then row = row + 1; x = xs; seg_end() end
            if seg and seg.g ~= o.g then seg_end(); x = x + EX end            -- leaving a group: room for its border
            if o.g and not seg then
                if x > xs then x = x + EX end                                   -- room before the group's border
                seg = {g = o.g, x1 = x - IN, y1 = y0 + pad + row * row_h - IN}
            end
        end
        local yy = y0 + pad + (o.big and 0 or row * row_h)
        if seg and o.g then seg.x2 = x + size + IN; seg.y2 = yy + size + th_ + IN end
        -- the game moves its own icons a frame or two before it tells anyone (when you cancel one, say), and
        -- they'd show through this icon's see-through parts; a dark square behind each icon hides them
        -- (the game's icons are a little smaller than these and start at the same left/top: the square covers
        -- just their size, so it stays hidden behind this icon)
        if st.backs and not st.game_hidden then
            local gs = math.min(size, round(21 * k))
            s.back:pos(x, yy); s.back:size(gs, gs); vis(s.back)
        else s.back:hide() end
        occ[o.b.id] = (occ[o.b.id] or 0) + 1
        local ic, key = icon(o.b.id, occ[o.b.id])
        if ic then
            ic:pos(x, yy); ic:size(size, size)
            if (ic._wait or 0) > 0 and os.clock() - (ic._born or 0) > 1 then ic._wait = 0 end   -- loaded ahead of time
            if (ic._wait or 0) > 0 then ic._wait = ic._wait - 1; ic:hide(); UI.pending = true else ic:show() end
            shown[key] = true
        end
        saw(o.b.id)
        if st.times and o.b.left then
            local fs = round((o.big and 10 or 8) * k)
            local str = fmt(o.b.left)
            s.t:size(fs)
            s.t:text(str)
            -- centred under the icon. A new text's width is only known a frame later, so until then it's
            -- worked out from its letters (bold Arial digits); otherwise a new buff's time jumps sideways at first
            local w = s.t:extents()
            local guess = 0
            for ch in str:gmatch('.') do guess = guess + (ch == ':' and 0.36 or 0.74) * fs end
            guess = round(guess + 2)
            if not w or w <= 0 or math.abs(w - guess) > fs * 1.5 then w = guess end
            s.t:pos(x + round((size - w) / 2), yy + size - round(1 * k))
            s.covered = UI.over and UI.over(x, yy + size, size, round(14 * k)) or false      -- (1.15.0) under the open menu: words would show through it
            if s.covered then s.t:hide() else vis(s.t) end
        else
            s.t:hide()
        end
        -- a strip under each icon, the height of the game's timer, so its numbers don't show through
        -- (starts right under the icon, so no dark band shows behind the icon's own edge)
        local ph = round(11 * k)
        -- it reaches up a little behind the icon (the game's own icon is smaller, so its timer sits higher),
        -- but only as wide as a time, so the icon's see-through corners don't show a dark band
        local pw = math.min(size, round(size * 0.8))
        local up = round(3 * k)
        if st.game_hidden then s.plate:hide()                      -- (the game's timers get their own covers, below)
        else s.plate:pos(x + round((size - pw) / 2), yy + size - up); s.plate:size(pw, ph + up); vis(s.plate) end
        UI.rects[#UI.rects + 1] = {x = x, y = yy, w = size, h = size + ph, id = o.b.id, occ = occ[o.b.id], isize = size}
        x = shrink and round(GAME_ICONS.x + i * GAME_STEP) or (x + size + gap)
        maxx = math.max(maxx, x)
        h = math.max(h, (o.big and 0 or row * row_h) + size)
    end
    seg_end()
    for i = #order + 1, #UI.slots do UI.slots[i].t:hide(); UI.slots[i].plate:hide(); UI.slots[i].back:hide() end
    -- the group borders
    local n_gb = 0
    local glw = math.max(1, round(k * (tonumber(st.gb_size) or 1)))
    UI.glow, UI.shim = {}, {}
    for _, sg in ipairs(segs) do
        if n_gb + 4 > #UI.gb then break end
        local c = glow_color(sg.g)
        local x1, y1, x2, y2 = sg.x1, sg.y1, sg.x2, sg.y2
        for _, pc in ipairs(gb_pieces(x1, y1, x2, y2, glw)) do               -- (1.9.3) the look picked in the settings
            if n_gb >= #UI.gb - 3 then break end
            n_gb = n_gb + 1
            local b = UI.gb[n_gb]
            b:color(c[1], c[2], c[3]); b:pos(pc[1], pc[2]); b:size(math.max(1, pc[3]), math.max(1, pc[4])); b:alpha(pc[5]); vis(b)
            UI.glow[#UI.glow + 1] = {b, pc[5], c, pc[6] == 'fill', pc[6], pc[7], pc[8]}
        end
        for sp = 1, ((st.gb_style or 'glow') ~= 'none' or st.gb_effect == 'chasedots') and (GB_SPARKS[st.gb_effect or 'pulse'] or 0) or 0 do   -- bright sparks
            if n_gb >= #UI.gb then break end
            n_gb = n_gb + 1
            UI.shim[#UI.shim + 1] = {UI.gb[n_gb], x1, y1, x2, y2, glw, c, sp}
        end
        maxx = math.max(maxx, x2 + EX - IN)
    end
    for i = n_gb + 1, #UI.gb do UI.gb[i]:hide() end
    for id, o in pairs(ICON) do if o and not shown[id] then o:hide() end end
    -- the game still writes its own timer under each (now see-through) icon of its own: covered where it is
    if st.game_hidden and st.cover_timers and not demo then
        for n = 1, #UI.cover do
            local b = list[n]
            local c = UI.cover[n]
            if b and b.left then
                local gx = round(GAME_ICONS.x + (n - 1) * GAME_STEP)
                c:pos(gx - 3, GAME_ICONS.y + GAME_SIZE - 1); c:size(GAME_SIZE + 6, 12); c:show()
            else c:hide() end
        end
    else for _, c in ipairs(UI.cover) do c:hide() end end
    CUR.place(list)
    local w = math.max(x, maxx) - gap + pad - x0
    local hh = pad + h + th_ + pad
    UI.geo = {x = x0, y = y0, w = w, h = hh}
    if st.panel then UI.bg:pos(x0, y0); UI.bg:size(w, hh); vis(UI.bg) else UI.bg:hide() end
    local b = (THEME[st.theme] or THEME.classic).border
    if b and st.panel then
        local bw = b[5] or 1
        UI.edge[1]:pos(x0, y0); UI.edge[1]:size(w, bw)
        UI.edge[2]:pos(x0, y0 + hh - bw); UI.edge[2]:size(w, bw)
        UI.edge[3]:pos(x0, y0); UI.edge[3]:size(bw, hh)
        UI.edge[4]:pos(x0 + w - bw, y0); UI.edge[4]:size(bw, hh)
        for i = 1, 4 do vis(UI.edge[i]) end
    else
        for i = 1, 4 do UI.edge[i]:hide() end
    end
    -- (1.9.4) the macro bar is up and the bar is set to see-through: faint icons only, so the macros read through it
    if fading then
        for _, ic in pairs(ICON) do if ic then ic:alpha(60) end end
        for _, sl in ipairs(UI.slots) do sl.t:hide(); sl.plate:hide(); sl.back:hide() end
        for _, gb in ipairs(UI.gb) do gb:hide() end
        UI.bg:hide()
        for i = 1, 4 do UI.edge[i]:hide() end
        UI.faded = true
    elseif UI.faded then
        UI.faded = nil
        for _, ic in pairs(ICON) do if ic then ic:alpha(255) end end
    end
end

---------------------------------------------------------------- the right-click menu
-- built from words with their own background when it opens, so no other addon's words show through it
local MENU = {open = false, lines = {}, items = {}, hover = nil, geo = nil}
local SET = {open = false, parts = {}, rows = {}, tabs = {}, tab = 'look', hover = nil}     -- (1.9.3) the Settings window
local ARR                                                                                  -- (1.9.6) the Arrange window (below)

local function menu_close()
    if SET.ovr then SET.ovr = nil; if SET.pv_paint then SET.pv_paint() end end
    for _, l in ipairs(MENU.lines) do l:hide(); l:destroy() end
    for _, l in ipairs(MENU.extra or {}) do l:hide(); l:destroy() end
    local was = MENU.open
    for _, q in ipairs(MENU.under or {}) do                       -- (still there, and not made anew since)
        for _, o in ipairs(q[2]) do if o == q[1] then o:show(); break end end
    end
    MENU.under = nil
    MENU.lines, MENU.items, MENU.open, MENU.geo, MENU.hover, MENU.extra = {}, {}, false, nil, nil, {}
    if was and st and me then last_sig = nil; draw() end
end

UI.over = function(x, y, w, h) local g = MENU.open and MENU.geo; return g and x < g.x + g.w and x + w > g.x and y < g.y + g.h and y + h > g.y or false end
local function cap(s) return (s:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)) end
local function buff_name(id) local r = res.buffs[id]; return r and cap(r.en or r.english or ('Buff ' .. id)) or ('Buff ' .. id) end

-- the avatars' Favors, for the help page (the summoner's own is Avatar's Favor; the others are what the party gets)
local FAVORS = {{431, "Avatar's Favor"}, {422, "Carbuncle's Favor"}, {423, "Ifrit's Favor"}, {424, "Shiva's Favor"},
    {425, "Garuda's Favor"}, {426, "Titan's Favor"}, {427, "Ramuh's Favor"}, {428, "Leviathan's Favor"}, {429, "Fenrir's Favor"},
    {430, "Diabolos's Favor"}, {577, "Cait Sith's Favor"}, {625, "Siren's Favor"}}
-- buffs whose name doesn't say where they came from: {what gives it, the buff's name, its ids, other words for it}
-- (the source's name and its other words can be typed too: //bb big hoxne works)
local SOURCES = {
    {'Hoxne Ampulla (and other item enchantments)', 'Enchantment', {162}, {'hoxne', 'ampulla'}},
    {'Any food', 'Food', {251}, {'meal', 'eat'}},
    {'Utsusemi (by shadows left)', 'Copy Image', {66, 444, 445, 446}, {'utsusemi', 'utsu', 'shadows'}},
    {'Reraise items and spells', 'Reraise', {113}, {'hairpin', 'raiseearring'}},
    {'Signet (nation guards)', 'Signet', {253}, {}},
    {'Sanction (Aht Urhgan)', 'Sanction', {256}, {}},
    {'Sigil (Wings of the Goddess)', 'Sigil', {268}, {}},
    {'Ionis (Adoulin)', 'Ionis', {512}, {'adoulin'}},
    {'Abyssea time', 'Visitant', {285}, {'abyssea'}},
    {'Atmas (Abyssea)', 'Atma', {287}, {}},
    {'Inside a battlefield (BCNM etc.)', 'Battlefield', {254}, {'bcnm', 'ksnm'}},
    {'Level cap / level sync', 'Level Restriction', {143}, {'levelsync', 'levelcap', 'sync'}},
    {'Echad Ring and other EXP rings', 'Dedication', {249}, {'echad', 'expring'}},
    {'Capacity Ring and other CP rings', 'Commitment', {579}, {'capacityring', 'cpring', 'trizek', 'vocation', 'facility'}},
    {'Costume items', 'Costume', {127}, {}},
    {'Chocobo / mount', 'Mounted', {252}, {'chocobo', 'mount'}},
    {'Domain Invasion', 'Elvorseal', {603}, {'domain'}},
    {'Reives', 'Reive Mark', {511}, {'reive'}},
    {'Voidwatch', 'Voidwatcher', {475}, {}},
    {'Geomancer Indi- spell (on the caster)', 'Colure Active', {612}, {'indi', 'colure'}},
    {'After being raised', 'Weakness', {1}, {'raised'}},
}
-- the debuffs, for //bb big debuffs (all at once): ailments, -Down effects, DoTs and songs on you
local DEBUFFS = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 19, 20, 21, 28, 29, 31, 128, 129, 130, 131, 132,
    133, 134, 135, 136, 137, 138, 139, 140, 141, 142, 144, 145, 146, 147, 148, 149, 156, 167, 168, 174, 175, 186, 189, 192,
    193, 194, 217, 223, 259, 404, 540, 557, 558, 559, 560, 561, 562, 563, 564, 565, 566, 567, 572, 597}
local function debuffs_big()
    for _, b in ipairs(DEBUFFS) do if not BIG[b] then return false end end
    return true
end
local function set_debuffs(big)
    for _, b in ipairs(DEBUFFS) do BIG[b] = big or nil end
    write_big(); draw()
end
local menu_open
---------------------------------------------------------------- cancelling many buffs at once (1.13.0)
CXL = {bulk = {}}
function CXL.base(b) return (buff_name(b):lower():gsub('%s*%(%d+%+?%)$', '')) end
function CXL.list(except)                                       -- what can be cancelled now, and what's kept
    local out, kept, ids = {}, {}, {}
    if demo then for _, b in ipairs(DEMO) do ids[#ids + 1] = b[1] end
    else ids = (windower.ffxi.get_player() or {}).buffs or {} end
    for _, b in ipairs(ids) do
        if b > 0 and b ~= 255 and b ~= 251 and not cant_cancel(b) then   -- (251: Food, CXL.food)
            local to = except and except[b] and kept or out
            to[#to + 1] = b
        end
    end
    return out, kept
end
function CXL.names(ids)                                         -- each name once
    local t, seen = {}, {}
    for _, b in ipairs(ids) do local n = cap(CXL.base(b)); if not seen[n] then seen[n] = true; t[#t + 1] = n end end
    return table.concat(t, ', ')
end
function CXL.run(ids, kept)
    if CXL.busy then return msg('Still cancelling, one moment.') end
    local keep = kept and #kept > 0 and '  Kept: ' .. CXL.names(kept) .. '.' or ''
    if #ids == 0 then return msg('No buffs that can be cancelled.' .. keep) end
    if demo then return msg(('Demo: would cancel %d: %s.%s'):format(#ids, CXL.names(ids), keep)) end
    CXL.busy = true
    msg(('Cancelling %d: %s.%s'):format(#ids, CXL.names(ids), keep))
    for i, b in ipairs(ids) do
        coroutine.schedule(function()
            CXL.bulk[b] = st.game_hidden and true or nil        -- (gone from the bar at once: the outgoing chunk event below)
            packets.inject(packets.new('outgoing', 0x0F1, {['Buff'] = b}))
        end, (i - 1) * 0.1)
    end
    coroutine.schedule(function()                               -- the game has the last word: say what's still on
        CXL.busy = nil
        local asked, left = {}, {}
        for _, b in ipairs(ids) do asked[b] = true end
        for _, b in ipairs((windower.ffxi.get_player() or {}).buffs or {}) do if asked[b] then left[#left + 1] = b end end
        if #left > 0 then msg('Still on (not allowed by the game, or put back up): ' .. CXL.names(left) .. '.') end
    end, #ids * 0.1 + 3)
end

-- (1.16.0) Food can't be cancelled like other buffs: an Antacid (item 4153) takes it off. From the inventory, or the Satchel, Sack
-- or Case (one is brought over first)
CXL.FOOD, CXL.ANTACID = 251, 4153
function CXL.antacids()                                         -- how many: in the inventory, in all; and where one could come from
    local inv, all, from = 0, 0, nil
    for _, bag in ipairs({0, 5, 6, 7}) do
        local b = windower.ffxi.get_items(bag)
        if type(b) == 'table' and b.enabled ~= false then
            for i = 1, 80 do
                local it = b[i]
                if type(it) == 'table' and it.id == CXL.ANTACID and (it.status or 0) == 0 and (it.count or 0) > 0 then
                    all = all + it.count
                    if bag == 0 then inv = inv + it.count else from = from or {bag, i} end
                end
            end
        end
    end
    return inv, all, from
end
function CXL.fed()
    if demo then return true end
    for _, b in ipairs((windower.ffxi.get_player() or {}).buffs or {}) do if b == CXL.FOOD then return true end end
    return false
end
function CXL.food()
    if CXL.eating then return msg('Already using an Antacid, one moment.') end
    if demo then return msg('Demo: would use an Antacid to take your food off.') end
    if not CXL.fed() then return msg('You have no food on.') end
    local inv, all, from = CXL.antacids()
    if all == 0 then return msg('Food only comes off with an Antacid, and you have none in your Inventory, Satchel, Sack or Case.') end
    if inv == 0 then
        local b = windower.ffxi.get_items(0)
        if b and b.count and b.max and b.count >= b.max then return msg('Your Antacid is in another bag, and your inventory is full.') end
        windower.ffxi.get_item(from[1], from[2], 1)
    end
    CXL.eating = true
    local who, used, tries = windower.ffxi.get_player().name, false, 0
    local function look()
        tries = tries + 1
        local p = windower.ffxi.get_player()
        if not p or p.name ~= who then CXL.eating = nil; return end
        if not CXL.fed() then
            CXL.eating = nil
            local _, n = CXL.antacids()
            return msg(used and ('Food is off. Antacids left: %d.'):format(n) or 'Your food is already off, so no Antacid was used.')
        end
        if not used and CXL.antacids() > 0 then
            used, tries = true, 0
            windower.chat.input('/item "Antacid" <me>')         -- once: it's never tried again by itself
        elseif tries >= (used and 16 or 8) then
            CXL.eating = nil
            return msg(used and 'Your food is still on. Stand still, with nothing else going on, and try again.' or 'The Antacid didn\'t come over from your other bag. Try again.')
        end
        coroutine.schedule(look, 0.5)
    end
    look()
end
function CXL.food_line(label)                                   -- its line in a menu
    local _, n = CXL.antacids()
    if n == 0 and not demo then return {label = 'Needs An Antacid (You Have None)', title = true, dim = true} end
    return {label = label, right = demo and '12 Left' or n .. ' Left'}
end

local function menu_items(kind, id)
    local items = {}
    if kind == 'cancelall' then                                 -- (1.13.0) what would go, and a choice
        local all = CXL.list()
        items[#items + 1] = {label = '< Back', act = function(x, y) menu_open('main', id, x, y) end}
        local food = CXL.fed() and CXL.food_line(#all == 0 and 'Cancel Food (Antacid)' or 'Cancel All, And Food (Antacid)')
        if food and food.right then food.act = function() if #all > 0 then CXL.run((CXL.list())) end; CXL.food() end end
        if #all == 0 then
            items[#items + 1] = {label = 'No Buffs That Can Be Cancelled', title = true}
            if food and food.right then items[#items + 1] = food end
            return items
        end
        items[#items + 1] = {label = ('Cancel All Buffs (%d)'):format(#all), act = function() CXL.run((CXL.list())) end}
        if food and food.right then items[#items + 1] = food end
        local rr = false
        for _, b in ipairs(all) do if b == 113 then rr = true end end
        if rr and #all > 1 then items[#items + 1] = {label = 'All Except Reraise', act = function() CXL.run(CXL.list({[113] = true})) end} end
        items[#items + 1] = {label = 'These Would Go:', title = true}
        local seen, n = {}, 0
        for _, b in ipairs(all) do
            local name = cap(CXL.base(b))
            if not seen[name] then
                seen[name] = true; n = n + 1
                if n <= 16 then items[#items + 1] = {label = name, title = true, dim = true, icon = b} end
            end
        end
        if n > 16 then items[#items + 1] = {label = ('   +%d More'):format(n - 16), title = true, dim = true} end
        return items
    end
    if kind == 'pick' then                                      -- (1.9.3) a choice opened from the Settings window
        local sp = SET.pick or {}
        items[#items + 1] = {label = sp.title or 'Pick One', title = true}
        local cur = sp.get and sp.get()
        for _, o in ipairs(sp.list or {}) do
            local sw = sp.list == GLOW_COLORS and type(o[3]) == 'table' and o[3] or nil         -- colours get a swatch
            items[#items + 1] = {label = o[2], on = cur == o[1], swatch = sw, val = o[1], act = function() SET.choose(sp, o[1]) end}
        end
        return items
    end
    if kind == 'help2' then
        items[#items + 1] = {label = 'Buffs Named Differently (Click: Big / Small)', title = true}
        for _, src in ipairs(SOURCES) do
            local big = BIG[src[3][1]]
            items[#items + 1] = {label = src[1] .. '  ->  ' .. src[2], on = big, icon = src[3][1], right = big and 'Big' or 'Small',
                act = function(x, y)
                    for _, b in ipairs(src[3]) do BIG[b] = (not big) or nil end
                    write_big(); draw(); menu_open('help2', id, x, y)
                end}
        end
        items[#items + 1] = {label = 'Type the buff name or the source: //bb big hoxne', title = true, dim = true}
        return items
    end
    if kind == 'help' then
        items[#items + 1] = {label = 'Avatar Favors (Click: Big / Small)', title = true}
        for _, f in ipairs(FAVORS) do
            local fid, name = f[1], f[2]
            local typed = name:lower():gsub('[^%w]', '')
            items[#items + 1] = {label = name .. '  -  ' .. typed, on = BIG[fid], icon = fid, right = BIG[fid] and 'Big' or 'Small',
                act = function(x, y) BIG[fid] = (not BIG[fid]) or nil; write_big(); draw(); menu_open('help', id, x, y) end}
        end
        items[#items + 1] = {label = 'Type: //bb big <name>  or  //bb small <name>', title = true, dim = true}
        items[#items + 1] = {label = 'Spaces and \' don\'t matter; the start of a name is enough', title = true, dim = true}
        return items
    end
    if id then
        items[#items + 1] = {label = buff_name(id), title = true, icon = id}
        if id == CXL.FOOD then                                      -- (1.16.0)
            local l = CXL.food_line('Cancel Food (Antacid)')
            if l.right then l.act = CXL.food end
            items[#items + 1] = l
        elseif cant_cancel(id) then                                 -- (1.11.2)
            items[#items + 1] = {label = 'Can\'t Be Cancelled', title = true}
        else
            items[#items + 1] = {label = 'Cancel This Buff', act = function()
                packets.inject(packets.new('outgoing', 0x0F1, {['Buff'] = id}))
                if st.game_hidden then cancelled[id] = os.clock(); draw() end      -- gone from the bar at once (see below)
            end}
        end
        if BIG[id] then items[#items + 1] = {label = 'Show Small', act = function() BIG[id] = nil; write_big(); draw() end}
        else items[#items + 1] = {label = 'Show Big', act = function() BIG[id] = true; write_big(); draw() end} end
        local pin = pins_now()[id]
        if pin ~= 'first' then items[#items + 1] = {label = 'Put It First', act = function() pin_set(id, 'first'); last_sig = nil; draw() end} end
        if pin ~= 'last' then items[#items + 1] = {label = 'Put It Last', act = function() pin_set(id, 'last'); last_sig = nil; draw() end} end
        if pin then items[#items + 1] = {label = 'Back To Its Usual Place', act = function() pin_set(id, nil); last_sig = nil; draw() end} end
    end
    items[#items + 1] = {label = 'Cancel All Buffs >', act = function(x, y) menu_open('cancelall', id, x, y) end, keep = true}
    items[#items + 1] = {label = 'Settings...', act = function() SET.show() end}
    -- (1.15.0) everything that used to follow here is in the Settings window, and only there
    return items
end

-- (1.15.0) about how wide some words are, in pixels at that size (Arial)
MENU.THIN = {[' '] = 278, i = 222, j = 222, l = 222, I = 278, ['.'] = 278, [','] = 278, [':'] = 278, ["'"] = 191, ['('] = 333, [')'] = 333, ['-'] = 333, ['/'] = 278, f = 278, t = 278, r = 333, c = 500, k = 500, s = 500, v = 500, x = 500, y = 500, z = 500, J = 500, w = 722, m = 833, M = 833, W = 944, G = 778, O = 778, Q = 778, C = 722, D = 722, H = 722, N = 722, R = 722, U = 722}
function MENU.wide(s, size, bold)
    local w = 0
    for c in s:gmatch('.') do w = w + (MENU.THIN[c] or c:find('%u') and 667 or 556) end
    return math.ceil(w * size * (bold and 1.06 or 1) / 750)
end
-- One panel with an even edge, a line for each choice, a picture where there is one. Words lie over every picture, so BuffBar's own
-- words under it are put away while it's up (another addon's: ontop.lua does that)
function menu_open(kind, id, x, y)
    menu_close()
    local th = THEME[st.theme] or THEME.classic
    local items = menu_items(kind, id)
    local k = math.max(0.8, math.min(2, tonumber(type(st.setw) == 'table' and st.setw.size) or 1))
    local function R(n) return math.floor(n * k + 0.5) end
    local fs, lh, lead = R(10), R(23), false
    for _, it in ipairs(items) do lead = lead or it.icon ~= nil or it.swatch ~= nil end
    local left, w = R(lead and 34 or 12), 0
    for _, it in ipairs(items) do w = math.max(w, left + MENU.wide(it.label, fs, it.title and not it.dim) + (it.right and R(50) or 0) + R(14)) end
    w = math.max(w, R(150))
    local h = lh * #items + R(4)
    local ws = windower.get_windower_settings()
    local sw, sh = ws.ui_x_res or 1920, ws.ui_y_res or 1080
    x, y = math.floor(math.max(0, math.min(x, sw - w))), math.floor(math.max(0, math.min(y, sh - h)))
    MENU.extra = {}
    local function rect(rx, ry, rw, rh, c, a)
        local im = images.new({color = {alpha = a or 255, red = c[1], green = c[2], blue = c[3]}, pos = {x = rx, y = ry}, size = {width = math.max(1, rw), height = math.max(1, rh)}, draggable = false})
        im:show(); MENU.extra[#MENU.extra + 1] = im; return im
    end
    local function word(txt, tx, ty, c, bold)
        local t = texts.new(txt, {pos = {x = tx, y = ty}, text = {font = 'Arial', size = fs, red = c[1], green = c[2], blue = c[3], stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}},
            bg = {visible = false}, flags = {bold = bold or false, draggable = false}, padding = 0})
        t:show(); MENU.extra[#MENU.extra + 1] = t; return t
    end
    local bg, b = th.bg, th.border or th.btn_on
    rect(x, y, w, h, {math.max(bg[1], 14), math.max(bg[2], 14), math.max(bg[3], 20)})
    for i, it in ipairs(items) do
        local ry = y + R(2) + (i - 1) * lh
        local head = it.title and not it.dim
        local a = head and 255 or it.on and 235 or it.title and 0 or i % 2 == 0 and 70 or 40
        it.a = a
        it.hl = rect(x + 2, ry, w - 4, lh - 1, (it.on and not it.title) and th.btn_on or th.btn, a)
        if it.swatch then rect(x + R(10), ry + R(4), R(14), lh - R(9), it.swatch) end
        local f = it.icon and picture(it.icon)
        if f and windower.file_exists(f) then
            local im = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {path = f, fit = false}, pos = {x = x + R(8), y = ry + R(2)}, size = {width = R(18), height = R(18)}, draggable = false})
            im:show(); MENU.extra[#MENU.extra + 1] = im
        end
        word(it.label, x + ((lead and (it.icon or it.swatch or not it.title)) and left or R(12)), ry + R(3), it.dim and {190, 190, 200} or head and {255, 225, 140} or {235, 235, 240}, head)
        if it.right then word(it.right, x + w - R(46), ry + R(3), it.on and {255, 235, 150} or {160, 165, 180}) end
        MENU.items[i] = it
    end
    rect(x, y, w, 1, b); rect(x, y + h - 1, w, 1, b); rect(x, y, 1, h, b); rect(x + w - 1, y, 1, h, b)
    MENU.geo = {x = x, y = y, w = w, h = h, lh = lh, top = R(2)}
    MENU.open, MENU.kind, MENU.id = true, kind, id
    MENU.under = {}                                             -- BuffBar's own words under it
    for _, l in ipairs({SET.parts, UI.sty and UI.sty() or {}, ARR.parts}) do
        for _, o in ipairs(l) do
            if o.extents then
                local ox, oy = o:pos()
                local ow, oh = o:extents()
                if ox < x + w and ox + math.max(tonumber(ow) or 0, 8) > x and oy < y + h and oy + math.max(tonumber(oh) or 0, 10) > y then o:hide(); MENU.under[#MENU.under + 1] = {o, l} end
            end
        end
    end
    last_sig = nil; draw()
    pcall(function() require('ontop').focus() end)
end

local function menu_line(x, y)
    local g = MENU.geo
    if not g or x < g.x or x >= g.x + g.w or y < g.y or y >= g.y + g.h then return nil end
    return math.max(1, math.min(#MENU.items, math.floor((y - g.y - g.top) / g.lh) + 1))
end

local function menu_hover(n)
    if MENU.hover == n then return end
    local th = THEME[st.theme] or THEME.classic
    local was = MENU.hover and MENU.items[MENU.hover]
    if was and was.hl and not was.title then local c = was.on and th.btn_on or th.btn; was.hl:color(c[1], c[2], c[3]); was.hl:alpha(was.a) end
    MENU.hover = n
    if MENU.kind == 'pick' and SET.pv and SET.pick and SET.pick.key then         -- (1.9.9) the preview shows the option under the mouse
        local it = n and MENU.items[n]
        SET.ovr = (it and it.val ~= nil) and {[SET.pick.key] = it.val} or nil
        SET.pv_paint()
    end
    local it = n and MENU.items[n]
    if it and it.hl and not it.title then
        local c = th.btn_on
        it.hl:color(math.min(255, c[1] + 30), math.min(255, c[2] + 30), math.min(255, c[3] + 30)); it.hl:alpha(255)
    end
end

---------------------------------------------------------------- the Icon Styles window
-- Pick how the avatars' Favors look: one row per style with all eleven pictures. Click a row to use it.
-- Drag it anywhere, Ctrl + wheel to resize, x (or //bb styles) to close.
local STY = {open = false, parts = {}, geo = nil, rows = {}, hover = nil}
UI.sty = function() return STY.parts end
local function sty_close()
    for _, o in ipairs(STY.parts) do o:hide(); o:destroy() end
    STY.parts, STY.rows, STY.open, STY.geo, STY.hover = {}, {}, false, nil, nil
end
local function forget_favor_icons()
    for key, o in pairs(ICON) do
        local id = tonumber(tostring(key):match('^(%d+)'))
        if id and IS_FAVOR[id] then if o then o:hide(); o:destroy() end; ICON[key] = nil end
    end
end
local sty_open
local function sty_build()
    for _, o in ipairs(STY.parts) do o:hide(); o:destroy() end
    STY.parts, STY.rows = {}, {}
    local th = THEME[st.theme] or THEME.classic
    local k = st.sty.size or 1
    local R = function(n) return math.floor(n * k + 0.5) end
    local ic, gap, lw, rh, top, pad = R(26), R(4), R(160), R(34), R(26), R(8)
    local W = pad + lw + #FAVOR_IDS * (ic + gap) + pad
    local H = top + #STYLE_LIST * rh + R(22) + pad
    local x0, y0 = st.sty.x, st.sty.y
    local function rect(x, y, w, h, c, a)
        local im = images.new({color = {alpha = a or 255, red = c[1], green = c[2], blue = c[3]}, pos = {x = x, y = y},
            size = {width = w, height = h}, draggable = false})
        im:show(); STY.parts[#STY.parts + 1] = im; return im
    end
    local function word(txt, x, y, size, col, bold)
        local t = texts.new(txt, {pos = {x = x, y = y}, text = {font = 'Arial', size = size, red = col[1], green = col[2], blue = col[3],
            stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}}, bg = {visible = false}, flags = {bold = bold or false, draggable = false}, padding = 0})
        t:show(); STY.parts[#STY.parts + 1] = t; return t
    end
    rect(x0, y0, W, H, th.bg, 240)
    local b = th.border or {200, 200, 200}
    rect(x0, y0, W, 1, b); rect(x0, y0 + H - 1, W, 1, b); rect(x0, y0, 1, H, b); rect(x0 + W - 1, y0, 1, H, b)
    rect(x0, y0, W, top - R(4), th.btn, 255)
    word('BuffBar - Avatar Favor Icons', x0 + pad, y0 + R(4), R(10), {255, 225, 140}, true)
    STY.close = {x = x0 + W - R(22), y = y0, w = R(22), h = top - R(4)}
    word('X', STY.close.x + R(6), y0 + R(3), R(10), {255, 255, 255}, true)
    for r, sdef in ipairs(STYLE_LIST) do
        local ry = y0 + top + (r - 1) * rh
        local on = (st.favor_style or 'xivparty') == sdef[1]
        local hl = rect(x0 + R(3), ry, W - R(6), rh - R(2), on and th.btn_on or th.btn, on and 255 or 120)
        word((on and '> ' or '   ') .. sdef[2], x0 + pad, ry + math.floor((rh - R(12)) / 2), R(9), on and {255, 235, 150} or {230, 230, 235}, on)
        for i, id in ipairs(FAVOR_IDS) do
            local p = sdef[1] == 'moving' and MV and MV.still(MV.KEY[id]) or style_file(sdef[1], id)
            if windower.file_exists(p) then
                local im = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {path = p, fit = false},
                    pos = {x = x0 + pad + lw + (i - 1) * (ic + gap), y = ry + math.floor((rh - R(2) - ic) / 2)},
                    size = {width = ic, height = ic}, draggable = false})
                im:show(); STY.parts[#STY.parts + 1] = im
            end
        end
        STY.rows[r] = {x = x0, y = ry, w = W, h = rh, style = sdef[1], hl = hl, on = on}
    end
    word('Click a row to use it.  Drag to move, Ctrl + wheel to resize.', x0 + pad, y0 + top + #STYLE_LIST * rh + R(4), R(8), {190, 190, 200})
    STY.geo = {x = x0, y = y0, w = W, h = H}
end
function sty_open()
    STY.open = true
    sty_build()
    pcall(function() require('ontop').focus() end)
end
local function sty_pick(style)
    st.favor_style = style
    config.save(st)
    share()
    forget_favor_icons()
    preload(); draw()
    sty_build()
    local nm = style
    for _, sdef in ipairs(STYLE_LIST) do if sdef[1] == style then nm = sdef[2] end end
    msg('Avatar Favor icons: ' .. nm)
end

---------------------------------------------------------------- the mouse
local ctrl = false
---------------------------------------------------------------- the Settings window (1.9.3)
-- Every setting in one place, in tabs: Look, Borders, Order and Game. Each row shows its setting; click it to pick
-- from a list (or to do it, for the buttons). Point at a row to read what it does at the bottom. Drag the window
-- anywhere, Ctrl + wheel to resize it, X (or //bb setup) to close it.
SET.SND_ON = windower.addon_path .. 'sounds/click.wav'
SET.SND_OFF = windower.addon_path .. 'sounds/remove.wav'
function SET.sound(off)
    local f = off and SET.SND_OFF or SET.SND_ON
    if windower.file_exists(f) then windower.play_sound(f) end
end
function SET.onoff(key, on_label, off_label)
    return {{true, on_label or 'On'}, {false, off_label or 'Off'}}
end
local function opt_label(list, v)
    for _, o in ipairs(list) do if o[1] == v then return o[2] end end
    return tostring(v)
end
local function changed() config.save(st); share(); last_sig = nil; draw() end
-- the rows of each tab: {label, list = {{value, label}...}, get, set, help} or {label, button = function, help}
function SET.rows_of(tab)
    local R = {}
    local function pick(label, list, get, set, help, icon)
        R[#R + 1] = {label = label, list = list, get = get, set = set, help = help, icon = icon, key = R.key_next}
        R.key_next = nil
    end
    local function button(label, fn, help, icon) R[#R + 1] = {label = label, button = fn, help = help, icon = icon} end
    local function header(label) R[#R + 1] = {header = label} end          -- (1.9.9) a heading with space above it
    local function on_off(label, key, help, icon, inv)
        pick(label, {{true, 'On'}, {false, 'Off'}}, function() if inv then return st[key] == false and false or true end return st[key] and true or false end,
            function(v) st[key] = v end, help, icon)
    end
    if tab == 'look' then
        header('The Bar')
        local themes = {}
        for _, t in ipairs(THEMES) do themes[#themes + 1] = {t[1], cap(t[1])} end
        pick('Theme', themes, function() return st.theme end, function(v) st.theme = v; paint_theme() end,
            'The colours of the bar\'s box and its menus. Shared with your other addons: //adm theme <name>.')
        local sizes = {}
        for _, v in ipairs({0.75, 1, 1.25, 1.5, 1.75, 2, 2.5, 3}) do sizes[#sizes + 1] = {v, tostring(v)} end
        pick('Size', sizes, function() return st.size end, function(v) st.size = v end,
            'How big everything is (Ctrl + mouse wheel over the bar does it too). At 1, small icons are 24 pixels and big ones 44.')
        local rows = {}
        for _, v in ipairs({6, 8, 10, 12, 14, 16, 20, 24, 32}) do rows[#rows + 1] = {v, tostring(v)} end
        pick('Small Icons Per Row', rows, function() return st.row end, function(v) st.row = v end,
            'How many small icons go in a row before a new row starts. Big ones stay at the front.')
        header('Icons')
        pick('Icons From', {{'buffbar', 'BuffBar\'s Own (KenshiDRK)'}, {'pack', 'Your Icon Pack (XIPivot)'}, {'own', 'Your Own Folder'}},
            function() return st.icon_source or 'buffbar' end, function(v) set_icon_source(v) end,
            'Where the pictures come from. Icon pack: any XIPivot pack with status icons. Your own: BuffBar\\data\\icons\\<buff id>.png (updates never touch it).')
        on_off('Time Under Each Icon', 'times', 'The time left under each buff.')
        on_off('Times On Long Buffs', 'long_times', 'The time under buffs with more than 6 hours left too, like Emporox\'s Gift or Signet. Needs Time Under Each Icon.')
        on_off('Background Box', 'panel', 'A box in the theme\'s colours behind the icons. Off: see-through, like the game\'s own.')
        on_off('Dark Square Behind Icons', 'backs', 'A dark square behind each icon, so the game\'s own icon never shows through.')
        pick('All Debuffs', {{true, 'Big'}, {false, 'Small'}}, function() return debuffs_big() end, function(v) set_debuffs(v) end,
            'Show every debuff big, at the front of the bar, so you notice it when it lands. One at a time: right-click a debuff > Show Big.')
        button('Avatar Favor Icons...', function()
            local x, y = SET.place_beside(math.floor(560 * (st.sty.size or 1)), math.floor(330 * (st.sty.size or 1)))
            if x then st.sty.x, st.sty.y = x, y end
            sty_open(); SET.child_sty = true
        end, 'Pick a picture style for the avatars\' Favors.')
        header('Big Or Small')
        button('The Avatars\' Favors...', function() SET.list('help') end, 'Each avatar\'s Favor with the name it has in the game: click one to show it big or small.', 431)
        button('Buffs Named Differently...', function() SET.list('help2') end, 'Food, Hoxne Ampulla, Echad Ring and more: what the buff is called, and a click shows it big or small.', 251)
    elseif tab == 'borders' then
        header('Groups')
        for _, g in ipairs(GROUPS) do
            pick(g.label .. ' Kept Together', {{true, 'On, With A Border'}, {false, 'Off'}}, function() return group_on(g.key) end,
                function(v) group_set(g.key, v) end, 'Keep the ' .. g.label:lower() .. ' side by side with a border round them.',
                ({songs = 198, rolls = 317, runes = 523})[g.key])
        end
        header('The Border')
        R.key_next = 'gb_style'
        pick('Border Look', GB_STYLES, function() return st.gb_style or 'glow' end, function(v) st.gb_style = v end,
            'What the border looks like: a soft glow, a solid or double line, just the corners, a line underneath, or no border at all.')
        R.key_next = 'gb_effect'
        pick('Effect', GB_EFFECTS, function() return st.gb_effect or 'pulse' end, function(v) st.gb_effect = v end,
            'How the border moves: still, pulsing, breathing slowly, a bright spark running round it, or cycling through the rainbow.')
        R.key_next = 'group_color'
        pick('Colour', GLOW_COLORS, function() return st.group_color or 'blue' end, function(v) st.group_color = v end,
            'The border\'s colour: a few of its own, each group its own colour, the bar\'s theme, or any of the 31 themes\' colours.')
        R.key_next = 'gb_size'
        pick('Thickness', {{1, 'Thin'}, {2, 'Medium'}, {3, 'Thick'}}, function() return tonumber(st.gb_size) or 1 end, function(v) st.gb_size = v end,
            'How thick the border\'s lines are.')
        R.key_next = 'gb_fill'
        pick('Tint Behind The Icons', GB_FILLS, function() return st.gb_fill or 'faint' end, function(v) st.gb_fill = v end,
            'A light wash of the border\'s colour behind the group\'s icons.')
    elseif tab == 'order' then
        header('Where Each Kind Goes')
        local icons = {rolls = 317, songs = 198, runes = 523, am = 272}
        for _, kq in ipairs(ORDER_KINDS) do
            local k = kq[1]
            local list = {}
            for _, c in ipairs(ORDER_CHOICES) do list[#list + 1] = c end
            if k == 'songs' then table.insert(list, 3, {'rolls', 'Right After The Rolls'}) end
            pick(kq[2], list, function() return st['order_' .. k] end, function(v) st['order_' .. k] = v end,
                'Where the ' .. kq[2]:lower() .. ' go among the small icons: first, right after Refresh, in the game\'s order, or last.', icons[k])
        end
        header('Your Own Order')
        pick('Order Used', {{'rules', 'These Rules'}, {'custom', 'My Own Order (Arrange)'}}, function() return st.order_mode or 'rules' end,
            function(v) st.order_mode = v; if v == 'custom' and (st.custom_order or '') == '' then st.custom_order = table.concat(ARR.ids(), ',') end end,
            'These rules, or your own order: drag the icons where you want them in the Arrange window.')
        button('Arrange Icons Yourself...', function()
            st.arrw = type(st.arrw) == 'table' and st.arrw or {x = 360, y = 220, size = 1}
            local x, y = SET.place_beside(math.floor(500 * (tonumber(st.arrw.size) or 1)), math.floor(340 * (tonumber(st.arrw.size) or 1)))
            if x then st.arrw.x, st.arrw.y = x, y end
            ARR.show(); SET.child_arr = true
        end, 'Opens a list of every buff as icons: drag one to where you want it on the bar.')
        pick('Arrange Starts From', {{'game', 'The Game\'s Own Order'}, {'rules', 'The Bar\'s Rules'}}, function() return st.arr_start or 'game' end,
            function(v) st.arr_start = v; if ARR.open and not ARR.dirty then ARR.work = nil; ARR.build() end end,
            'Before you have your own order: the Arrange window lists your buffs as the game shows them, or as the bar\'s rules place them.')
        pick('Arrange Headings', {{false, 'Off'}, {true, 'On You Now / Others You\'ve Had'}}, function() return st.arr_divider == true end,
            function(v) st.arr_divider = v; if ARR.open then ARR.build() end end,
            'Splits the Arrange window into the buffs on you now and the others you\'ve had.')
        header('More')
        on_off('Keep Rolls And Songs On The Top Row', 'order_top', 'Rolls and songs placed after Refresh move earlier when needed, so they always fit on the top row.', nil, true)
        button('Clear Buffs Put First / Last', function() st.pins = '' end, 'Single buffs you put first or last (right-click a buff) go back to their usual place.')
        button('Reset Order', function() windower.send_command('bb order reset') end, 'Back to: everyday buffs, rolls right after Refresh, songs, the rest, Aftermath last.')
    elseif tab == 'game' then
        header('The Game\'s Own Icons')
        pick('Game\'s Own Icons', {{true, 'Hidden'}, {false, 'Shown'}}, function() return st.game_hidden and true or false end,
            function(v) set_game_hidden(v) end,
            'Hidden: BuffBar keeps them and their times off the screen by itself, no icon pack needed. Shown: BuffBar covers them.')
        if not (HIDE and HIDE.state == 'yes') then on_off('Cover The Game\'s Timers', 'cover_timers', 'Small dark covers over the game\'s own timer numbers. Best: turn the game\'s timers off (Config > Misc. 3 > Timer Display: Off).') end
        header('Game Menus And The Macro Bar')
        on_off('Shrink In The Buff Menu', 'menu_shrink', 'In the game\'s buff menu, the bar drops to the game\'s own size and spots, so the game\'s cursor lines up.')
        pick('In Game Windows', {{'small', 'Small'}, {'hide', 'Hide'}, {'normal', 'Stay As It Is'}}, function() return st.in_menus or 'small' end,
            function(v) st.in_menus = v end, 'Search, status, quests, trade, shops, items, equipment... Small: the game\'s own size and spot (if the bar sits there). Hide: gone until it closes.')
        pick('With The Macro Bar Up', {{'faded', 'See-Through'}, {'hide', 'Hide'}, {'normal', 'Stay As It Is'}}, function() return st.in_macro or 'faded' end,
            function(v) st.in_macro = v end, 'While you hold Ctrl or Alt the game shows its macro bar. See-through: the bar goes faint so the macros read through it.')
        header('Tools')
        button('Snap Over Game Icons', function() windower.send_command('bb snap') end, 'Put the bar back over the game\'s own icons, at their size.')
        button('Reset Size', function() st.size = 1 end, 'Size back to 1.')
        button('Demo: ' .. (demo and 'On' or 'Off'), function() windower.send_command('bb demo') end, 'Made-up buffs (songs, rolls, runes...) to try the settings and take screenshots.')
    end
    return R
end
SET.TABS = {{'look', 'Look', 40}, {'borders', 'Borders', 198}, {'order', 'Order', 317}, {'game', 'Game', 33}}
-- (1.10.0) windows opened from a Settings button belong to the tab they came from: they close when you change
-- tab or close the Settings window
-- (1.10.0) a window opened from Settings goes beside it: to the right when Settings is on the left half of the
-- screen, else to the left, at the same height, so it never opens behind it
-- a list of buffs to click big or small, beside the window
function SET.list(kind) local x, y = SET.place_beside(330, 420); menu_open(kind, nil, x or st.pos.x, y or st.pos.y) end
function SET.place_beside(w, h)
    local g = SET.geo
    if not g then return nil end
    local sw = windower.get_windower_settings().ui_x_res or 1920
    local sh = windower.get_windower_settings().ui_y_res or 1080
    local x = (g.x + g.w / 2 < sw / 2) and (g.x + g.w + 10) or (g.x - 10 - w)
    if SET.pv and SET.pv.geo and x < SET.pv.geo.x + SET.pv.geo.w and x + w > SET.pv.geo.x then      -- past the preview box too
        x = (x > g.x) and (SET.pv.geo.x + SET.pv.geo.w + 10) or (SET.pv.geo.x - 10 - w)
    end
    return math.max(0, math.min(sw - w, x)), math.max(0, math.min(sh - h, g.y))
end
function SET.close_children()
    if SET.child_sty then SET.child_sty = nil; if STY.open then sty_close() end end
    if SET.child_arr then SET.child_arr = nil; if ARR.open then ARR.close() end end
end
function SET.close()
    SET.close_children()
    chase_hide(CHASE.pv)
    for _, o in ipairs(SET.parts) do o:hide(); o:destroy() end
    SET.parts, SET.rows, SET.tabs, SET.open, SET.geo, SET.hover = {}, {}, {}, false, nil, nil
end
function SET.build()
    chase_hide(CHASE.pv)
    for _, o in ipairs(SET.parts) do o:hide(); o:destroy() end
    SET.parts, SET.rows, SET.tabs = {}, {}, {}
    local th = THEME[st.theme] or THEME.classic
    st.setw = type(st.setw) == 'table' and st.setw or {x = 320, y = 160, size = 1}
    local k = tonumber(st.setw.size) or 1
    local Rn = function(n) return math.floor(n * k + 0.5) end
    local W, pad, top, tabh, rh, foot = Rn(440), Rn(10), Rn(26), Rn(28), Rn(24), Rn(46)
    local rows = SET.rows_of(SET.tab)
    local hh = Rn(26)                                            -- a heading's height (space above it included)
    local body = 0
    for i, r in ipairs(rows) do body = body + (r.header and (i == 1 and Rn(18) or hh) or rh) end
    local H = top + tabh + Rn(6) + body + Rn(6) + foot
    local x0, y0 = st.setw.x, st.setw.y
    local function rect(x, y, w, h, c, a)
        local im = images.new({color = {alpha = a or 255, red = c[1], green = c[2], blue = c[3]}, pos = {x = x, y = y},
            size = {width = math.max(1, w), height = math.max(1, h)}, draggable = false})
        im:show(); SET.parts[#SET.parts + 1] = im; return im
    end
    -- (1.9.6) a picture shows as a white square until it has loaded: each one is made see-through and shown
    -- a moment later, so opening the window doesn't flash
    SET.gen = (SET.gen or 0) + 1
    local gen, later = SET.gen, {}
    local function pic(path, x, y, size)
        if not path or not windower.file_exists(path) then return end
        local im = images.new({color = {alpha = 0, red = 255, green = 255, blue = 255}, texture = {path = path, fit = false},
            pos = {x = x, y = y}, size = {width = size, height = size}, draggable = false})
        im:show(); SET.parts[#SET.parts + 1] = im; later[#later + 1] = im
    end
    coroutine.schedule(function()
        if SET.gen ~= gen or not SET.open then return end
        for _, im in ipairs(later) do im:alpha(255) end
    end, 0.12)
    local function word(txt, x, y, size, col, bold)
        local t = texts.new(txt, {pos = {x = x, y = y}, text = {font = 'Arial', size = size, red = col[1], green = col[2], blue = col[3],
            stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}}, bg = {visible = false}, flags = {bold = bold or false, draggable = false}, padding = 0})
        t:show(); SET.parts[#SET.parts + 1] = t; return t
    end
    local bg = th.bg
    rect(x0, y0, W, H, {math.max(bg[1], 14), math.max(bg[2], 14), math.max(bg[3], 20)}, 248)
    local b = th.border or th.btn_on
    rect(x0, y0, W, 1, b); rect(x0, y0 + H - 1, W, 1, b); rect(x0, y0, 1, H, b); rect(x0 + W - 1, y0, 1, H, b)
    rect(x0 + 1, y0 + 1, W - 2, top - 2, th.btn, 255)
    pic(picture(43), x0 + Rn(6), y0 + Rn(4), Rn(18))
    word('BuffBar Settings', x0 + Rn(30), y0 + Rn(5), Rn(10), {255, 225, 140}, true)
    SET.xbtn = {x = x0 + W - Rn(26), y = y0 + 1, w = Rn(25), h = top - 2}
    SET.xhl = rect(SET.xbtn.x, SET.xbtn.y, SET.xbtn.w, SET.xbtn.h, {160, 40, 40}, 0)
    word('X', SET.xbtn.x + Rn(8), y0 + Rn(5), Rn(10), {255, 255, 255}, true)
    -- the tabs
    local tw = math.floor((W - 2 * pad) / #SET.TABS)
    for i, tdef in ipairs(SET.TABS) do
        local tx, ty = x0 + pad + (i - 1) * tw, y0 + top + Rn(4)
        local on = SET.tab == tdef[1]
        local hl = rect(tx + 1, ty, tw - 2, tabh - Rn(4), on and th.btn_on or th.btn, on and 255 or 150)
        if on then rect(tx + 1, ty + tabh - Rn(6), tw - 2, Rn(2), {255, 225, 140}, 255) end
        pic(picture(tdef[3]), tx + Rn(8), ty + Rn(3), Rn(18))
        word(tdef[2], tx + Rn(32), ty + Rn(5), Rn(10), on and {255, 235, 150} or {225, 225, 232}, on)
        SET.tabs[i] = {x = tx, y = ty, w = tw, h = tabh - Rn(4), key = tdef[1], hl = hl, on = on}
    end
    -- the rows
    local ry = y0 + top + tabh + Rn(6)
    local vw = Rn(196)
    local n = 0
    for i, r in ipairs(rows) do
      if r.header then
        local top_gap = i == 1 and 0 or Rn(8)
        word(r.header, x0 + pad, ry + top_gap + Rn(2), Rn(9), {255, 210, 110}, true)
        rect(x0 + pad, ry + top_gap + Rn(16), W - 2 * pad, 1, th.border or th.btn_on, 120)
        ry = ry + (i == 1 and Rn(18) or hh)
      else
        n = n + 1
        local hl = rect(x0 + Rn(4), ry, W - Rn(8), rh - Rn(2), th.btn, n % 2 == 0 and 70 or 40)
        local lx = x0 + pad
        if r.icon then pic(picture(r.icon), lx, ry + Rn(2), Rn(18)); lx = lx + Rn(24) end
        word(r.label, lx, ry + Rn(4), Rn(9), {235, 235, 240})
        local vx = x0 + W - pad - vw
        local vb = rect(vx, ry + Rn(2), vw, rh - Rn(6), r.button and th.btn_on or th.btn, r.button and 200 or 230)
        local val = r.button and r.label:gsub('%.%.%.$', '') or opt_label(r.list, r.get())
        if r.button then val = r.label:find('%.%.%.$') and 'Open' or 'Do It' end
        local vt, sw_
        if r.list == GLOW_COLORS then                           -- a swatch of the colour
            local cc = glow_color(GROUPS[1])
            if (st.group_color or 'blue') == 'own' then cc = {200, 200, 200} end
            sw_ = rect(vx + Rn(4), ry + Rn(5), Rn(12), rh - Rn(12), cc, 255)
            vt = word(val, vx + Rn(22), ry + Rn(4), Rn(9), {255, 255, 255})
        else vt = word(val, vx + Rn(8), ry + Rn(4), Rn(9), {255, 255, 255}, r.button) end
        if not r.button then word('v', vx + vw - Rn(14), ry + Rn(3), Rn(9), {200, 210, 230}) end
        SET.rows[#SET.rows + 1] = {x = x0, y = ry, w = W, h = rh, row = r, hl = hl, a = n % 2 == 0 and 70 or 40, vx = vx, vy = ry + rh, vt = vt, sw = sw_}
        ry = ry + rh
      end
    end
    -- the help line at the bottom
    local fy = y0 + H - foot
    rect(x0 + Rn(4), fy, W - Rn(8), 1, b, 160)
    SET.help = word('Point at a setting to see what it does.', x0 + pad, fy + Rn(6), Rn(8), {200, 205, 215})
    SET.help2 = word('Drag the window anywhere, Ctrl + mouse wheel to resize it.', x0 + pad, fy + Rn(24), Rn(8), {150, 155, 170})
    SET.geo = {x = x0, y = y0, w = W, h = H}
    SET.k = k
    -- (1.9.9) the Borders tab: a preview box beside the window, with sample songs and rolls in the border you pick
    SET.pv = nil
    if SET.tab == 'borders' then
        local pw, ph = Rn(230), Rn(150)
        local sw = windower.get_windower_settings().ui_x_res or 1920
        local px = (x0 + W + Rn(8) + pw <= sw) and (x0 + W + Rn(8)) or (x0 - Rn(8) - pw)
        rect(px, y0, pw, ph, {math.max(bg[1], 14), math.max(bg[2], 14), math.max(bg[3], 20)}, 248)
        rect(px, y0, pw, 1, b); rect(px, y0 + ph - 1, pw, 1, b); rect(px, y0, 1, ph, b); rect(px + pw - 1, y0, 1, ph, b)
        rect(px + 1, y0 + 1, pw - 2, top - 2, th.btn, 255)
        word('Preview', px + Rn(10), y0 + Rn(5), Rn(10), {255, 225, 140}, true)
        SET.pv = {x = px, y = y0, k = k, pool = {}, icons = {}, geo = {x = px, y = y0, w = pw, h = ph}}
        for i = 1, 90 do
            local im = images.new({color = {alpha = 0, red = 255, green = 255, blue = 255}, pos = {x = px, y = y0}, size = {width = 1, height = 1}, draggable = false})
            im:hide(); SET.parts[#SET.parts + 1] = im; SET.pv.pool[i] = im
        end
        -- three songs and two rolls, like on the bar
        local ic, gp = Rn(28), Rn(4)
        local function sample(ids, ox, oy)
            for j, id in ipairs(ids) do pic(picture(id), px + ox + (j - 1) * (ic + gp), y0 + oy, ic) end
        end
        SET.pv.groups = {
            {g = GROUP_BY.songs, ox = Rn(18), oy = Rn(46), n = 3, ic = ic, gp = gp},
            {g = GROUP_BY.rolls, ox = Rn(18), oy = Rn(98), n = 2, ic = ic, gp = gp},
        }
        sample({198, 198, 214}, Rn(18), Rn(46))
        sample({317, 321}, Rn(18), Rn(98))
        SET.pv.note = word('', px + Rn(10), y0 + ph - Rn(18), Rn(8), {170, 175, 190})
        SET.pv_paint()
    end
end
-- (1.9.9) draws the preview's borders, with what's picked (or the option under the mouse in an open list)
function SET.pv_paint()
    local pv = SET.pv
    if not pv or not st then return end
    local keep = {}
    for k_, v in pairs(SET.ovr or {}) do keep[k_] = st[k_]; st[k_] = v end
    local k = pv.k
    local lw = math.max(1, math.floor(k * (tonumber(st.gb_size) or 1) + 0.5))
    local used = 0
    pv.glow, pv.shim = {}, {}
    for _, gr in ipairs(pv.groups) do
        local x1 = pv.x + gr.ox - math.floor(2 * k + 0.5)
        local y1 = pv.y + gr.oy - math.floor(2 * k + 0.5)
        local x2 = pv.x + gr.ox + gr.n * (gr.ic + gr.gp) - gr.gp + math.floor(2 * k + 0.5)
        local y2 = pv.y + gr.oy + gr.ic + math.floor(4 * k + 0.5)
        local c = glow_color(gr.g)
        for _, pc in ipairs(gb_pieces(x1, y1, x2, y2, lw)) do
            used = used + 1
            local im = pv.pool[used]
            if im then
                im:color(c[1], c[2], c[3]); im:pos(pc[1], pc[2]); im:size(math.max(1, pc[3]), math.max(1, pc[4])); im:alpha(pc[5]); im:show()
                pv.glow[#pv.glow + 1] = {im, pc[5], nil, nil, pc[6], pc[7], pc[8]}
            end
        end
        for sp = 1, ((st.gb_style or 'glow') ~= 'none' or st.gb_effect == 'chasedots') and (GB_SPARKS[st.gb_effect or 'pulse'] or 0) or 0 do
            used = used + 1
            if pv.pool[used] then pv.shim[#pv.shim + 1] = {pv.pool[used], x1, y1, x2, y2, lw, c, sp} end
        end
    end
    for i = used + 1, #pv.pool do pv.pool[i]:hide() end
    pv.effect = st.gb_effect or 'pulse'
    if pv.note then
        local function lab(list, v) for _, o in ipairs(list) do if o[1] == v then return o[2] end end return tostring(v) end
        pv.note:text(lab(GB_STYLES, st.gb_style or 'glow') .. ', ' .. lab(GB_EFFECTS, st.gb_effect or 'pulse'))
    end
    for k_, v in pairs(keep) do st[k_] = v end
end
-- the help text wraps onto two lines
function SET.say(txt)
    if not SET.help then return end
    local max = math.floor(78 / (SET.k or 1) * (SET.k or 1))
    local a, b2 = txt, nil
    if #txt > max then
        local cut = txt:sub(1, max):match('^.*() ') or max
        a, b2 = txt:sub(1, cut - 1), txt:sub(cut + 1)
    end
    -- (1.12.5) the second line stops at the window's edge too (a long hint ran out of the window)
    if b2 and #b2 > max then b2 = (b2:sub(1, max - 3):match('^(.*) ') or b2:sub(1, max - 3)) .. '...' end
    SET.help:text(a)
    SET.help2:text(b2 or 'Drag the window anywhere, Ctrl + mouse wheel to resize it.')
end
-- move every piece of the window (and its hit areas) by dx, dy
function SET.shift(dx, dy)
    if dx == 0 and dy == 0 then return end
    for _, o in ipairs(SET.parts) do local px, py = o:pos(); o:pos(px + dx, py + dy) end
    local function mv(r) if r then r.x, r.y = r.x + dx, r.y + dy; if r.vx then r.vx, r.vy = r.vx + dx, r.vy + dy end end end
    for _, r in ipairs(SET.rows) do mv(r) end
    for _, r in ipairs(SET.tabs) do mv(r) end
    mv(SET.xbtn); mv(SET.geo)
    if SET.pv then mv(SET.pv.geo); SET.pv.x, SET.pv.y = SET.pv.x + dx, SET.pv.y + dy; SET.pv_paint() end
end
---------------------------------------------------------------- the Arrange window (1.9.6)
-- Every buff BuffBar knows (the ones you have now, then every one you've had before) as icons in a grid, in the
-- order the small icons go. Drag an icon to where you want it: from then on the bar uses your order (buffs you
-- never placed follow the rules after them). Drag the title bar to move it, Ctrl + wheel to resize.
ARR = {open = false, parts = {}, cells = {}, list = {}}
-- (1.10.1) where a buff you don't have now would go by the bar's rules: {rank, place among the everyday buffs}
local function rule_rank(id)
    local pin = pins_now()[id]
    if pin == 'first' then return 0, id end
    if pin == 'last' then return 9, id end
    local g = group_of(id)
    local kind = g and g.key or (AFTERMATH[id] and 'am') or nil
    local where = kind and ({rolls = st.order_rolls or 'refresh', songs = st.order_songs or 'rolls',
        runes = st.order_runes or 'game', am = st.order_am or 'last'})[kind]
    if where == 'first' then return 1, id end
    if where == 'last' then return kind == 'am' and 8 or 7, id end
    if where == 'refresh' then return 2, 43.5 end                -- Refresh is buff 43
    if where == 'rolls' then return 2, 43.6 end
    return 2, id
end
-- Every buff for the Arrange window: your saved order if you have one, then the buffs on you now (in the game's
-- own order, or the bar's order with "Starts From: The Bar's Rules"), then the rest you've had (by number, or by the
-- rules). ARR.split = how many are "on you now".
function ARR.ids(no_custom)
    local out, have = {}, {}
    local function add(id) if id and not have[id] and #out < 120 then have[id] = true; out[#out + 1] = id end end
    local custom = not no_custom and tostring(st.custom_order or '') ~= ''
    if custom then for id in tostring(st.custom_order or ''):gmatch('%d+') do add(tonumber(id)) end end
    local rules = st.arr_start == 'rules'
    if rules then for _, r in ipairs(UI.rects or {}) do add(r.id) end
    else for _, b in ipairs(current()) do add(b.id) end end
    ARR.split = not custom and #out or nil
    local rest = {}
    for id in pairs(SEEN) do if not have[id] then rest[#rest + 1] = id end end
    if demo then for _, b in ipairs(DEMO) do if not have[b[1]] then rest[#rest + 1] = b[1] end end end
    if rules then
        table.sort(rest, function(a, b)
            local ra, sa = rule_rank(a); local rb, sb = rule_rank(b)
            if ra ~= rb then return ra < rb end
            if sa ~= sb then return sa < sb end
            return a < b
        end)
    else table.sort(rest) end
    for _, id in ipairs(rest) do add(id) end
    return out
end
function ARR.close()
    for _, o in ipairs(ARR.parts) do o:hide(); o:destroy() end
    if ARR.ghost then ARR.ghost:hide(); ARR.ghost:destroy(); ARR.ghost = nil end
    ARR.parts, ARR.cells, ARR.open, ARR.geo, ARR.drag = {}, {}, false, nil, nil
    if ARR.dirty then msg('Icon order not saved: the bar keeps its old order.') end
    ARR.work, ARR.dirty, ARR.cleared = nil, nil, nil
end
function ARR.build()
    for _, o in ipairs(ARR.parts) do o:hide(); o:destroy() end
    ARR.parts, ARR.cells = {}, {}
    local th = THEME[st.theme] or THEME.classic
    st.arrw = type(st.arrw) == 'table' and st.arrw or {x = 360, y = 220, size = 1}
    local k = tonumber(st.arrw.size) or 1
    local Rn = function(n) return math.floor(n * k + 0.5) end
    -- (1.9.8) drags change a working copy; nothing is kept until Save
    ARR.work = ARR.work or ARR.ids()
    ARR.list = ARR.work
    local cols, ic, gap, pad, top = 12, Rn(32), Rn(8), Rn(10), Rn(26)
    -- (1.10.1) with the divider on: "On You Now", then "Others You've Had" on a row of their own
    local split = st.arr_divider and ARR.split or nil
    if split and (split < 1 or split >= #ARR.list) then split = nil end
    local hd = split and Rn(18) or 0
    local rows1 = split and math.ceil(split / cols) or 0
    local rows = split and (rows1 + math.ceil((#ARR.list - split) / cols)) or math.max(1, math.ceil(#ARR.list / cols))
    local W = pad * 2 + cols * (ic + gap) - gap
    local info_h, foot = Rn(34), Rn(64)
    local H = top + info_h + rows * (ic + gap) + foot + hd * 2
    local x0, y0 = st.arrw.x, st.arrw.y
    ARR.gen = (ARR.gen or 0) + 1                       -- (1.9.7) its own count: opening it from Settings rebuilt that
    local gen, later = ARR.gen, {}
    local function rect(x, y, w, h, c, a)
        local im = images.new({color = {alpha = a or 255, red = c[1], green = c[2], blue = c[3]}, pos = {x = x, y = y},
            size = {width = math.max(1, w), height = math.max(1, h)}, draggable = false})
        im:show(); ARR.parts[#ARR.parts + 1] = im; return im
    end
    local function word(txt, x, y, size, col, bold)
        local t = texts.new(txt, {pos = {x = x, y = y}, text = {font = 'Arial', size = size, red = col[1], green = col[2], blue = col[3],
            stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}}, bg = {visible = false}, flags = {bold = bold or false, draggable = false}, padding = 0})
        t:show(); ARR.parts[#ARR.parts + 1] = t; return t
    end
    local bg = th.bg
    rect(x0, y0, W, H, {math.max(bg[1], 14), math.max(bg[2], 14), math.max(bg[3], 20)}, 248)
    local b = th.border or th.btn_on
    rect(x0, y0, W, 1, b); rect(x0, y0 + H - 1, W, 1, b); rect(x0, y0, 1, H, b); rect(x0 + W - 1, y0, 1, H, b)
    rect(x0 + 1, y0 + 1, W - 2, top - 2, th.btn, 255)
    word('BuffBar - Arrange Icons', x0 + pad, y0 + Rn(5), Rn(10), {255, 225, 140}, true)
    ARR.title = {x = x0, y = y0, w = W - Rn(26), h = top}
    ARR.xbtn = {x = x0 + W - Rn(26), y = y0 + 1, w = Rn(25), h = top - 2}
    word('X', ARR.xbtn.x + Rn(8), y0 + Rn(5), Rn(10), {255, 255, 255}, true)
    local custom = st.order_mode == 'custom' and (st.custom_order or '') ~= ''
    word(ARR.dirty and 'Not saved yet: press Save to use this order (closing without saving keeps the old one).'
        or (custom and 'Your own order is in use. Drag an icon to where you want it, then Save.'
        or 'The bar uses the order rules now. Drag icons where you want them, then Save.'), x0 + pad, y0 + top + Rn(6), Rn(9),
        ARR.dirty and {255, 220, 120} or {235, 235, 240})
    word('The small icons go in this order (big ones stay at the front).', x0 + pad, y0 + top + Rn(20), Rn(8), {170, 175, 190})
    local gy = y0 + top + info_h
    if split then
        word('On You Now', x0 + pad, gy, Rn(9), {255, 213, 74}, true)
        local y2 = gy + hd + rows1 * (ic + gap)
        word("Others You've Had", x0 + pad, y2, Rn(9), {255, 213, 74}, true)
        rect(x0 + pad, y2 - Rn(3), W - pad * 2, 1, b, 120)
    end
    for i, id in ipairs(ARR.list) do
        local j, extra = i, hd
        if split and i > split then j, extra = i - split, hd * 2 + rows1 * (ic + gap) end
        local c, r = (j - 1) % cols, math.floor((j - 1) / cols)
        local cx, cy = x0 + pad + c * (ic + gap), gy + extra + r * (ic + gap)
        local hl = rect(cx - Rn(2), cy - Rn(2), ic + Rn(4), ic + Rn(4), th.btn, 120)
        local p_ = picture(id)
        if p_ and windower.file_exists(p_) then
            local im = images.new({color = {alpha = 0, red = 255, green = 255, blue = 255}, texture = {path = p_, fit = false},
                pos = {x = cx, y = cy}, size = {width = ic, height = ic}, draggable = false})
            im:show(); ARR.parts[#ARR.parts + 1] = im; later[#later + 1] = im
        else word(tostring(id), cx + Rn(4), cy + Rn(10), Rn(8), {200, 200, 210}) end
        ARR.cells[i] = {x = cx, y = cy, w = ic, h = ic, id = id, hl = hl, i = i}
    end
    coroutine.schedule(function()
        if ARR.gen ~= gen or not ARR.open then return end
        for _, im in ipairs(later) do im:alpha(255) end
    end, 0.12)
    ARR.marker = rect(x0, y0, Rn(3), ic + Rn(6), {255, 225, 140}, 0)
    -- the bottom: the name under the mouse and the buttons
    local fy = y0 + H - foot
    rect(x0 + Rn(4), fy, W - Rn(8), 1, b, 160)
    ARR.name = word('Point at an icon to see its name.', x0 + pad, fy + Rn(6), Rn(9), {220, 225, 235})
    ARR.buttons = {}
    local bw, bh, by = Rn(150), Rn(22), fy + Rn(30)
    local defs = {
        {'Save', function()
            if not ARR.dirty then return end
            if ARR.cleared then st.custom_order = ''; st.order_mode = 'rules'
            else st.custom_order = table.concat(ARR.work, ','); st.order_mode = 'custom' end
            ARR.dirty, ARR.cleared = nil, nil
            SET.sound()
            msg(st.order_mode == 'custom' and 'Your icon order is saved and in use (//bb arrange to change it).' or 'Your own order is cleared: the bar uses the order rules.')
        end, ARR.dirty},
        {'Clear My Order', function() ARR.work = ARR.ids(true); ARR.dirty, ARR.cleared = true, true end},
        {custom and 'Use The Rules Instead' or 'Use My Order', function()
            if custom then st.order_mode = 'rules'; SET.sound(true)
            elseif (st.custom_order or '') ~= '' then st.order_mode = 'custom'; SET.sound()
            else msg('Drag the icons into your order and press Save first.') end
        end},
    }
    for i, d in ipairs(defs) do
        local bx = x0 + pad + (i - 1) * (bw + Rn(8))
        if d[3] then rect(bx - Rn(2), by - Rn(2), bw + Rn(4), bh + Rn(4), {255, 220, 120}, 255) end     -- Save, lit while there's something to save
        rect(bx, by, bw, bh, th.btn_on, (i == 1 and not d[3]) and 110 or 220)
        word(d[1], bx + Rn(8), by + Rn(4), Rn(9), {255, 255, 255}, true)
        ARR.buttons[i] = {x = bx, y = by, w = bw, h = bh, fn = d[2]}
    end
    ARR.geo = {x = x0, y = y0, w = W, h = H}
    ARR.k, ARR.ic, ARR.gap = k, ic, gap
end
function ARR.show() ARR.open = true; ARR.work, ARR.dirty, ARR.cleared = nil, nil, nil; ARR.build(); pcall(function() require('ontop').focus() end) end
function ARR.inside(x, y) local g = ARR.geo; return ARR.open and g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
local function hit(r, x, y) return r and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h end
-- the cell a drop at x, y goes before (#list + 1: at the end)
function ARR.target(x, y)
    local best, bd
    for i, c in ipairs(ARR.cells) do
        local d = math.abs(x - c.x) + math.abs(y - (c.y + c.h / 2)) * 2      -- to the cell's left edge, rows count more
        if not bd or d < bd then best, bd = i, d end
        local d2 = math.abs(x - (c.x + c.w)) + math.abs(y - (c.y + c.h / 2)) * 2
        if d2 < bd then best, bd = i + 1, d2 end
    end
    return best or 1
end
function ARR.mouse(t, x, y, delta)
    if ARR.wdrag then                                            -- moving the window by its title bar
        if t == 0 then
            if not ARR.wdrag.moving and math.abs(x - ARR.wdrag.sx) + math.abs(y - ARR.wdrag.sy) < 6 then return true end
            ARR.wdrag.moving = true
            st.arrw.x, st.arrw.y = x - ARR.wdrag.dx, y - ARR.wdrag.dy; ARR.build(); return true
        end
        if t == 2 then ARR.wdrag = nil; config.save(st); return true end
    end
    if ARR.drag then                                             -- dragging an icon
        local d = ARR.drag
        if t == 0 then
            if not d.moving and math.abs(x - d.sx) + math.abs(y - d.sy) < 5 then return true end
            if not d.moving then
                d.moving = true
                local p_ = picture(d.id)
                if p_ then
                    ARR.ghost = images.new({color = {alpha = 210, red = 255, green = 255, blue = 255}, texture = {path = p_, fit = false},
                        pos = {x = x - ARR.ic / 2, y = y - ARR.ic / 2}, size = {width = ARR.ic, height = ARR.ic}, draggable = false})
                    ARR.ghost:show()
                end
            end
            if ARR.ghost then ARR.ghost:pos(x - ARR.ic / 2, y - ARR.ic / 2) end
            local ti = ARR.target(x, y)
            local c = ARR.cells[math.min(ti, #ARR.cells)]
            if c then
                local mx = ti > #ARR.cells and (c.x + c.w + ARR.gap / 2) or (c.x - ARR.gap / 2)
                ARR.marker:pos(mx - 1, c.y - 3); ARR.marker:alpha(255)
            end
            return true
        end
        if t == 2 then
            ARR.drag = nil
            if ARR.ghost then ARR.ghost:hide(); ARR.ghost:destroy(); ARR.ghost = nil end
            if d.moving then
                local ti = ARR.target(x, y)
                local l = ARR.list
                local from = d.i
                if ti ~= from and ti ~= from + 1 then
                    local id = table.remove(l, from)
                    if ti > from then ti = ti - 1 end
                    table.insert(l, ti, id)
                    if ARR.split then                            -- (1.10.1) moved across the divider
                        if from > ARR.split and ti <= ARR.split then ARR.split = ARR.split + 1
                        elseif from <= ARR.split and ti > ARR.split then ARR.split = ARR.split - 1 end
                    end
                    ARR.dirty, ARR.cleared = true, nil                  -- (1.9.8) kept only when you press Save
                end
            end
            ARR.build()
            return true
        end
    end
    if not ARR.inside(x, y) or MENU.open then return nil end
    if t == 0 then
        local name
        for _, c in ipairs(ARR.cells) do if hit(c, x, y) then name = buff_name(c.id) end end
        if ARR.name then ARR.name:text(name or 'Point at an icon to see its name.') end
        return true
    end
    if t == 1 then
        if hit(ARR.xbtn, x, y) then ARR.close(); return true end
        for _, bt in ipairs(ARR.buttons or {}) do
            if hit(bt, x, y) then bt.fn(); changed(); ARR.build(); if SET.open then SET.build() end; return true end
        end
        for _, c in ipairs(ARR.cells) do
            if hit(c, x, y) then ARR.drag = {i = c.i, id = c.id, sx = x, sy = y}; return true end
        end
        if hit(ARR.title, x, y) or true then ARR.wdrag = {dx = x - st.arrw.x, dy = y - st.arrw.y, sx = x, sy = y} end
        return true
    elseif t == 10 and ctrl then
        st.arrw.size = math.max(0.6, math.min(2, (tonumber(st.arrw.size) or 1) + (delta > 0 and 0.05 or -0.05)))
        ARR.build(); config.save(st)
        return true
    end
    return true
end
function SET.show()
    SET.open = true
    SET.build()
    pcall(function() require('ontop').focus() end)
end
-- (1.10.0) after a change, the values shown are updated where they are (making the whole window again each time
-- made the mouse stutter); only a new theme makes it again
function SET.refresh()
    for _, r in ipairs(SET.rows) do
        local row = r.row
        if r.vt and not row.button then r.vt:text(opt_label(row.list, row.get())) end
        if r.sw then
            local cc = (st.group_color or 'blue') == 'own' and {200, 200, 200} or glow_color(GROUPS[1])
            r.sw:color(cc[1], cc[2], cc[3])
        end
    end
    if SET.pv then SET.pv_paint() end
end
function SET.choose(sp, v)
    local old = sp.get and sp.get()
    if old == v then return end                                 -- (1.9.6) the same choice again: nothing changes, no sound
    sp.set(v)
    changed()
    SET.sound(v == false or v == 'off' or v == 'none')
    if SET.open then if sp.title == 'Theme' or sp.title == 'Size' then SET.build() else SET.refresh() end end
    msg(sp.title .. ': ' .. opt_label(sp.list, v))
end
function SET.inside(x, y)
    if not SET.open then return false end
    for _, g in ipairs({SET.geo, SET.pv and SET.pv.geo}) do
        if g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h then return true end
    end
    return false
end
function SET.hover_at(x, y)
    local n
    for i, r in ipairs(SET.rows) do if y >= r.y and y < r.y + r.h and x >= r.x and x < r.x + r.w then n = i end end
    if n == SET.hover then return end
    local th = THEME[st.theme] or THEME.classic
    if SET.hover and SET.rows[SET.hover] then SET.rows[SET.hover].hl:alpha(SET.rows[SET.hover].a) end
    SET.hover = n
    if n then
        local r = SET.rows[n]
        r.hl:color(th.btn_on[1], th.btn_on[2], th.btn_on[3]); r.hl:alpha(150)
        SET.say(r.row.help or '')
    else SET.say('Point at a setting to see what it does.') end
end
-- a press in the window: true when it took it
function SET.mouse(t, x, y, delta)
    if SET.drag then
        if t == 0 then
            -- (1.9.6) it only moves once the mouse has really moved, so a click never shifts it; and it moves
            -- its pieces instead of making them again (no flicker)
            if not SET.drag.moving and math.abs(x - SET.drag.sx) + math.abs(y - SET.drag.sy) < 6 then return true end
            SET.drag.moving = true
            local nx, ny = x - SET.drag.dx, y - SET.drag.dy
            local ddx, ddy = nx - st.setw.x, ny - st.setw.y
            st.setw.x, st.setw.y = nx, ny
            SET.shift(ddx, ddy)
            return true
        end
        if t == 2 then SET.drag = nil; config.save(st); return true end
    end
    if not SET.inside(x, y) or MENU.open then return nil end
    if t == 0 then SET.hover_at(x, y); return true end
    if t == 1 then
        local c = SET.xbtn
        if x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h then SET.close(); return true end
        for _, tb in ipairs(SET.tabs) do
            if x >= tb.x and x < tb.x + tb.w and y >= tb.y and y < tb.y + tb.h then
                if not tb.on then SET.close_children(); SET.tab = tb.key; SET.hover = nil; SET.build() end
                return true
            end
        end
        for _, r in ipairs(SET.rows) do
            if y >= r.y and y < r.y + r.h and x >= r.x and x < r.x + r.w then
                local row = r.row
                if row.button then
                    row.button(); changed(); SET.sound()
                    if row.label:match('^Demo') then SET.build() else SET.refresh() end
                else
                    SET.pick = {title = row.label, list = row.list, get = row.get, set = row.set, key = row.key}
                    menu_open('pick', nil, r.vx, r.vy)
                end
                return true
            end
        end
        SET.drag = {dx = x - st.setw.x, dy = y - st.setw.y, sx = x, sy = y}
        return true
    elseif t == 10 and ctrl then
        st.setw.size = math.max(0.7, math.min(2, (tonumber(st.setw.size) or 1) + (delta > 0 and 0.05 or -0.05)))
        SET.build(); config.save(st)
        return true
    elseif t == 2 or t == 4 or t == 5 or t == 10 then return true end
    return true
end


windower.register_event('keyboard', function(dik, down, flags, blocked)
    if dik == 29 or dik == 157 then ctrl = down end
    if dik ~= 1 then return end                                 -- (1.15.0) Esc: the open list, then the window, if it's what you clicked or opened last
    if not down then local mine = SET.escd; SET.escd = nil; return mine end
    if SET.escd then return true end
    if blocked or not (MENU.open or STY.open or ARR.open or SET.open) or not require('ontop').esc_here() then return end
    SET.escd = true
    if MENU.open then menu_close() elseif STY.open then sty_close(); SET.child_sty = nil elseif ARR.open then ARR.close(); SET.child_arr = nil else SET.close() end
    SET.sound(true)
    return true
end)
-- (1.9.4) Ctrl (29, 157) or Alt (56, 184) held: the game's macro bar is up
windower.register_event('keyboard', function(dik, down)
    local was = MAC.ctrl or MAC.alt
    if dik == 29 or dik == 157 then MAC.ctrl = down
    elseif dik == 56 or dik == 184 then MAC.alt = down
    else return end
    if down then MAC.t = os.clock() end
    if (MAC.ctrl or MAC.alt) ~= was and st and (st.in_macro or 'faded') ~= 'normal' then last_sig = nil; draw() end
end)
-- (1.11.3) a Ctrl or Alt let go during a loading screen is never seen, so the bar stayed see-through after zoning
-- (into Limbus, say) until Ctrl or Alt was pressed again. Zoning lets both go, and again a moment later unless a new
-- press came since (the zone change can come before the loading screen ends).
windower.register_event('zone change', function()
    local z = os.clock()
    local function let_go()
        if not (MAC.ctrl or MAC.alt) then return end
        if (MAC.t or 0) > z then return end
        MAC.ctrl, MAC.alt = false, false
        if st then last_sig = nil; draw() end
    end
    let_go()
    coroutine.schedule(let_go, 3)
end)

local drag = nil
local function on_bar(x, y)
    local g = UI.geo
    return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h
end
local function icon_at(x, y)
    for _, r in ipairs(UI.rects) do
        if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then return r.id end
    end
end

local sty_drag = nil
local function in_sty(x, y) local g = STY.geo; return STY.open and g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
local EAT = {}     -- a press taken here has its release taken too (the game acting on a lone release walked you off)
local function mouse_inner(t, x, y, delta, blocked)
    if not st then return end
    -- (1.9.7) two quick clicks also send a double-click (3 left, 6 right): over BuffBar's windows, lists or bar it's
    -- ours too, or the game takes it as a press with no release and starts dragging the mouse
    if (t == 3 or t == 6) and (SET.inside(x, y) or ARR.inside(x, y) or (STY.open and in_sty(x, y)) or (MENU.open and menu_line(x, y)) or on_bar(x, y)) then
        return true
    end
    -- (1.9.6) the Arrange window first, then the Settings window
    if ARR.open or ARR.drag or ARR.wdrag then
        local r = ARR.mouse(t, x, y, delta)
        if r then return true end
    end
    if SET.open or SET.drag then
        local r = SET.mouse(t, x, y, delta)
        if r then return true end
    end
    -- the Icon Styles window first (it's on top of the bar)
    if sty_drag then
        if t == 0 then st.sty.x, st.sty.y = x - sty_drag.dx, y - sty_drag.dy; sty_build(); return true end
        if t == 2 then sty_drag = nil; config.save(st); return true end
    end
    if in_sty(x, y) and not MENU.open then
        if t == 1 then
            local c = STY.close
            if x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h then sty_close(); return true end
            for _, r in ipairs(STY.rows) do
                if y >= r.y and y < r.y + r.h then if not r.on then sty_pick(r.style) end; return true end
            end
            sty_drag = {dx = x - st.sty.x, dy = y - st.sty.y}
            return true
        elseif t == 10 and ctrl then
            st.sty.size = math.max(0.6, math.min(2.5, (st.sty.size or 1) + (delta > 0 and 0.05 or -0.05)))
            sty_build(); config.save(st)
            return true
        elseif t == 2 or t == 4 or t == 5 or t == 10 then return true end
        return
    end
    if t == 0 then
        local on_now = on_bar(x, y) or false                    -- (1.9.4) the bar stays whole under the mouse with Ctrl held
        if on_now ~= (UI.mouse_on or false) then
            UI.mouse_on = on_now
            if MAC.ctrl or MAC.alt then last_sig = nil; draw() end
        end
        if drag then
            st.pos.x, st.pos.y = x - drag.dx, y - drag.dy
            draw()
            return true
        end
        if MENU.open then menu_hover(menu_line(x, y)) end
        if UI.empty or UI.hover_empty then
            local on = UI.empty and on_bar(x, y) or false
            if on ~= (UI.hover_empty or false) then
                UI.hover_empty = on
                if not on then UI.bg:hide(); paint_theme() end
                draw()
            end
        end
        return
    end
    if MENU.open and (t == 1 or t == 4) then
        local n = menu_line(x, y)
        if n then
            local it = MENU.items[n]
            if it and it.act and not it.title then
                local gx, gy = MENU.geo.x, MENU.geo.y
                if not it.keep and it.label ~= '< Back' then menu_close() end
                it.act(gx, gy)
            end
            return true
        end
        menu_close()
        -- (1.10.1) a click in one of BuffBar's windows only closes the list: it went on to the game before, which took
        -- the press as the start of a mouse drag
        if SET.inside(x, y) or ARR.inside(x, y) or in_sty(x, y) then return true end
        if not on_bar(x, y) then return end
    end
    if MENU.open and (t == 2 or t == 5) and menu_line(x, y) then return true end
    if blocked then return end
    -- while one of the game's own menus is open (the buff menu, its "cancel this?" question...), clicks on the
    -- bar are the game's: the bar sits over the game's icons, and taking them would start a drag instead
    if not drag and CUR.in_buff and (t == 1 or t == 2 or t == 4 or t == 5) then return end
    if t == 1 and on_bar(x, y) then
        drag = {dx = x - st.pos.x, dy = y - st.pos.y}
        return true
    elseif t == 2 and drag then
        drag = nil
        st.placed = true
        config.save(st)
        return true
    elseif t == 4 and on_bar(x, y) then
        menu_open('main', icon_at(x, y), x + 4, y + 4)
        return true
    elseif t == 5 and on_bar(x, y) then
        return true
    elseif t == 10 and ctrl and on_bar(x, y) then
        st.size = math.max(0.5, math.min(3, st.size + (delta > 0 and 0.05 or -0.05)))
        draw()
        config.save(st)
        return true
    end
end
windower.register_event('mouse', require('ontop').wrap(function(t, x, y, delta, blocked)
    if (t == 2 or t == 5) and EAT[t] then
        EAT[t] = nil
        mouse_inner(t, x, y, delta, blocked)
        return true
    end
    local r = mouse_inner(t, x, y, delta, blocked)
    -- (1.10.1) anything in one of BuffBar's open windows is BuffBar's, empty space included: the game never gets it
    if not r and t ~= 0 and (SET.inside(x, y) or ARR.inside(x, y) or in_sty(x, y) or (MENU.open and MENU.geo
        and x >= MENU.geo.x and x < MENU.geo.x + MENU.geo.w and y >= MENU.geo.y and y < MENU.geo.y + MENU.geo.h)) then r = true end
    if r and (t == 1 or t == 4) then EAT[t + 1] = true end
    return r
end, {
    windows = function()
        local w = {}
        if MENU.open and MENU.geo then w[#w + 1] = MENU.geo end
        if STY.open and STY.geo then w[#w + 1] = STY.geo end
        if SET.open and SET.geo then w[#w + 1] = SET.geo end
        if SET.open and SET.pv and SET.pv.geo then w[#w + 1] = SET.pv.geo end
        if ARR.open and ARR.geo then w[#w + 1] = ARR.geo end
        return #w > 0 and w or nil
    end,
    panel = function(x, y) return on_bar(x, y) end,
    busy = function() return drag ~= nil or sty_drag ~= nil end,
}))

---------------------------------------------------------------- //bb sync (and //adm sync buffbar)
-- This character's setup is copied to the others: each keeps its own file; data/_sync.lua holds the setup and
-- who sent it when. Windows that are open take it on at once, the rest the next time they load. The list of
-- buffs each character has seen stays its own.
local LIVE = {on = false, t = 0}     -- see //bb live (at the end)
local SYNC_KEYS = {'groups', 'group_color', 'size', 'small', 'big', 'row', 'theme', 'times', 'long_times', 'panel', 'backs', 'game_hidden', 'icon_source', 'cover_timers',
    'menu_shrink', 'in_menus', 'favor_style', 'big_ids', 'placed',
    'in_macro', 'order_mode', 'custom_order', 'arr_start', 'arr_divider', 'order_rolls', 'order_songs', 'order_runes', 'order_am', 'order_top', 'pins', 'gb_style', 'gb_effect', 'gb_size', 'gb_fill'}
local SYNC_PATH = windower.addon_path .. 'data/_sync.lua'
local function sync_write()
    local l = {}
    for _, k in ipairs(SYNC_KEYS) do
        local v = st[k]
        if type(v) == 'string' then l[#l + 1] = ('%s = %q'):format(k, v)
        elseif type(v) == 'number' or type(v) == 'boolean' then l[#l + 1] = ('%s = %s'):format(k, tostring(v)) end
    end
    l[#l + 1] = ('pos = {x = %d, y = %d}'):format(st.pos.x, st.pos.y)
    l[#l + 1] = ('sty = {x = %d, y = %d, size = %s}'):format(st.sty.x, st.sty.y, tostring(st.sty.size or 1))
    local f = io.open(SYNC_PATH, 'w')
    if not f then return false end
    f:write(('return {from = %q, t = %d, st = {%s}}\n'):format(me, st.synced, table.concat(l, ', ')))
    f:close()
    return true
end
local function sync_adopt()
    local fn = loadfile(SYNC_PATH)
    if not fn or not st then return false end
    setfenv(fn, {})                                   -- (1.9.3) data only: the file can't reach anything else
    local ok, t = pcall(fn)
    if not ok or type(t) ~= 'table' or type(t.st) ~= 'table' or t.from == me or (tonumber(st.synced) or 0) >= (t.t or 0) then return false end
    for _, k in ipairs(SYNC_KEYS) do if t.st[k] ~= nil and type(t.st[k]) ~= 'table' then st[k] = t.st[k] end end
    if t.st.pos then st.pos.x, st.pos.y = t.st.pos.x, t.st.pos.y end
    if t.st.sty then st.sty.x, st.sty.y, st.sty.size = t.st.sty.x, t.st.sty.y, t.st.sty.size end
    st.synced = t.t
    config.save(st)
    return t.from
end

---------------------------------------------------------------- loading
local function load_for(name)
    if not name then return end
    if me == name and st then return end
    me = name
    st = config.load('data/' .. name .. '.xml', defaults)
    -- an empty setting is saved as <seen /> and Windower reads that back as a table, not text: with nothing seen
    -- yet, the next load stopped right here and the bar never drew (every character but Draylo, Dec 18 2026)
    for _, k in ipairs({'seen', 'big_ids', 'theme', 'favor_style', 'groups', 'group_color'}) do
        if type(st[k]) ~= 'string' and type(st[k]) ~= 'number' then st[k] = defaults[k] end
    end
    if type(st.big_ids) == 'number' then st.big_ids = tostring(st.big_ids) end
    if (tonumber(st.glow_v) or 0) < 1 then st.glow_v = 1; st.group_color = 'blue'; config.save(st) end   -- 1.8.1's plain borders -> the blue glow
    sync_adopt()                                      -- a //bb sync made while this character was logged out
    if not THEME[st.theme] then st.theme = 'classic' end
    read_big()
    share()
    if not st.placed then st.pos.x, st.pos.y = game_icons_at() end
    if not UI.bg then make() end
    preload()
    paint_theme()
    -- drawn only once the pictures had a moment to load, so nothing flashes white
    UI.ready = false
    hide_all()
    coroutine.schedule(function() UI.ready = true; draw() end, 0.6)
    if st.game_hidden then                            -- (1.8.6) the see-through pack isn't set up yet: say how, once a load
        local hs = hidestatus_state()
        if hs ~= 'ok' then coroutine.schedule(function() msg(HIDE_HELP[hs]) end, 3) end
    end
end

windower.register_event('load', function()
    local p = windower.ffxi.get_player()
    if p then
        load_for(p.name)
        if not take_buffs(windower.packets.last_incoming(0x063)) then recall_times(p.name) end
    end
end)
windower.register_event('login', function(name) coroutine.schedule(function() load_for(name) end, 2) end)
windower.register_event('logout', function() if UI.bg then hide_all() end; menu_close(); st, me = nil, nil end)

local tick, seen_at = 0, 0
-- the glow round a group breathes in and out (about every two seconds)
local glow_t = 0
-- (1.10.0) a border's effect, for the bar and the Settings preview alike. glow: {image, full alpha, ...};
-- shim: {image, x1, y1, x2, y2, line width, colour, which spark}
local EL_CYCLE = {{255, 90, 50}, {120, 220, 255}, {110, 240, 120}, {230, 180, 70}, {190, 120, 255}, {70, 140, 255}, {255, 250, 220}, {150, 80, 200}}
local function perim(x1, y1, x2, y2, p, L, lw)                 -- a spot p along the edge (clockwise from top left)
    local w, h = x2 - x1, y2 - y1
    local x, y, sw, sh_
    if p < w then x, y, sw, sh_ = x1 + p, y1, L, lw
    elseif p < w + h then x, y, sw, sh_ = x2 - lw, y1 + (p - w), lw, L
    elseif p < 2 * w + h then x, y, sw, sh_ = x2 - (p - w - h) - L, y2 - lw, L, lw
    else x, y, sw, sh_ = x1, y2 - (p - 2 * w - h) - L, lw, L end
    return math.max(x1, math.min(x, x2 - sw)), math.max(y1, math.min(y, y2 - sh_)), sw, sh_
end
local function chase_face(pool, i)
    local im = pool[i]
    if not im then
        im = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {path = CHASE.dir .. 'moogle_open_r.png', fit = false},
            pos = {x = 0, y = 0}, size = {width = 16, height = 16}, draggable = false})
        pool[i] = im
    end
    return im
end
local function GB_FX(glow, shim, fx, c, pool)
    glow, shim = glow or {}, shim or {}
    local faces = 0
    local chase = fx == 'chase' or fx == 'chasedots'
    local arcs = {}                                             -- (1.10.4) per group: where the moogle and goblin are
    if fx == 'pulse' or fx == 'slow' then
        local f = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(c * (fx == 'slow' and 1.2 or 3)))
        for _, e in ipairs(glow) do e[1]:alpha(math.floor(e[2] * f)) end
    elseif fx == 'flicker' then                                 -- like firelight: quick uneven changes
        local f = 0.6 + 0.25 * math.sin(c * 17) + 0.15 * math.sin(c * 41 + 1.3)
        for _, e in ipairs(glow) do e[1]:alpha(math.max(0, math.min(255, math.floor(e[2] * f)))) end
    elseif fx == 'wave' then                                    -- a ripple running through the pieces
        for i, e in ipairs(glow) do e[1]:alpha(math.floor(e[2] * (0.45 + 0.55 * (0.5 + 0.5 * math.sin(c * 4 - i * 0.6))))) end
    elseif fx == 'blink' then
        local on = (c % 1) < 0.6
        for _, e in ipairs(glow) do e[1]:alpha(on and e[2] or math.floor(e[2] * 0.15)) end
    elseif fx == 'rainbow' or fx == 'elements' then
        local rgb
        if fx == 'elements' then rgb = EL_CYCLE[math.floor(c / 1.5) % 8 + 1]
        else
            local h = (c * 0.12) % 1
            local i, f = math.floor(h * 6), h * 6 - math.floor(h * 6)
            local q, t = math.floor(255 * (1 - f)), math.floor(255 * f)
            rgb = ({{255, t, 0}, {q, 255, 0}, {0, 255, t}, {0, q, 255}, {t, 0, 255}, {255, 0, q}})[i + 1]
        end
        for _, e in ipairs(glow) do e[1]:color(rgb[1], rgb[2], rgb[3]) end
    end
    for _, sh in ipairs(shim) do
        local im, x1, y1, x2, y2, lw, col, n = sh[1], sh[2], sh[3], sh[4], sh[5], sh[6], sh[7], sh[8] or 1
        local per = 2 * ((x2 - x1) + (y2 - y1))
        local L = math.max(6, math.floor(per / 10))
        local x, y, sw, sh_
        if chase and not pool then im:hide()
        elseif chase then                              -- (1.10.1) n 1: the moogle in front, n 2: the goblin after it
            im:hide()
            local w, h = x2 - x1, y2 - y1
            local sz = math.max(16, math.min(34, math.floor(h * 0.65)))
            local gap = sz * 1.5
            local p = (c * math.max(40, per * 0.16) - (n - 1) * gap) % per
            local cx, cy, face
            if p < w then cx, cy, face = x1 + p, y1, 'r'
            elseif p < w + h then cx, cy, face = x2, y1 + (p - w), 'r'
            elseif p < 2 * w + h then cx, cy, face = x2 - (p - w - h), y2, 'l'
            else cx, cy, face = x1, y2 - (p - 2 * w - h), 'l' end
            local key = x1 .. ',' .. y1
            arcs[key] = arcs[key] or {x1 = x1, y1 = y1, x2 = x2, y2 = y2, per = per}
            arcs[key][n == 1 and 'pm' or 'pg'] = p
            local open = math.floor(c * 6 + (n - 1) * 0.5) % 2 == 0
            faces = faces + 1
            local f = chase_face(pool, faces)
            f:path(CHASE.dir .. (n == 1 and 'moogle_' or 'goblin_') .. (open and 'open_' or 'shut_') .. face .. '.png')
            f:pos(math.floor(cx - sz / 2), math.floor(cy - sz / 2)); f:size(sz, sz); f:alpha(255); f:show()
        elseif fx == 'sparkle' then                                     -- little crystals blinking in at random spots
            local slot = math.floor(c * 3 + n * 0.37)
            local r = ((slot * 7919 + n * 104729) % 1000) / 1000
            x, y, sw, sh_ = perim(x1, y1, x2, y2, r * per, math.max(2, 2 * lw), math.max(2, 2 * lw))
            local life = (c * 3 + n * 0.37) % 1
            im:alpha(math.floor(255 * math.sin(life * math.pi)))
        else
            local p = (c * per * 0.35 + (n - 1) * per / 2) % per
            if fx == 'twin' and n == 2 then p = per - p end
            x, y, sw, sh_ = perim(x1, y1, x2, y2, p, L, lw)
            im:alpha(255)
        end
        if x then
            im:color(math.min(255, col[1] + 120), math.min(255, col[2] + 120), math.min(255, col[3] + 120))
            im:pos(x, y); im:size(sw, sh_); im:show()
        end
    end
    if pool then chase_hide(pool, faces + 1) end
    -- (1.10.4) Eats The Dots: a dot the moogle has passed is gone until the goblin has gone by too
    if fx == 'chasedots' then
        for _, e in ipairs(glow) do
            if e[5] == 'dot' then
                local cx, cy, gone = e[6], e[7], false
                for _, a in pairs(arcs) do
                    if a.pm and a.pg and cx >= a.x1 - 2 and cx <= a.x2 + 2 and cy >= a.y1 - 2 and cy <= a.y2 + 2 then
                        local w, h = a.x2 - a.x1, a.y2 - a.y1
                        local dt, dr, db, dl = math.abs(cy - a.y1), math.abs(cx - a.x2), math.abs(cy - a.y2), math.abs(cx - a.x1)
                        local m, pp = math.min(dt, dr, db, dl)
                        if m == dt then pp = cx - a.x1 elseif m == dr then pp = w + (cy - a.y1)
                        elseif m == db then pp = w + h + (a.x2 - cx) else pp = 2 * w + h + (a.y2 - cy) end
                        if (pp - a.pg) % a.per < (a.pm - a.pg) % a.per then gone = true end
                    end
                end
                e[1]:alpha(gone and 0 or e[2])
            end
        end
    end
end
function SET.pv_tick(c) GB_FX(SET.pv.glow, SET.pv.shim, SET.pv.effect, c, CHASE.pv) end
local pv_t = 0
windower.register_event('prerender', function()          -- (1.10.1) the Settings preview box moves too
    if not (SET.open and SET.pv and SET.pv.glow) then return end
    local c = os.clock()
    if c - pv_t < 0.05 then return end
    pv_t = c
    SET.pv_tick(c)
end)
windower.register_event('prerender', function()
    local g = UI.glow
    if not g or #g == 0 or UI.faded or UI.hidden_macro then chase_hide(CHASE.bar); if not g or #g == 0 then return end end
    local c = os.clock()
    if c - glow_t < 0.05 or AWAY('glow', 0.5) then return end
    glow_t = c
    GB_FX(UI.glow, UI.shim, st.gb_effect or 'pulse', c, not (UI.faded or UI.hidden_macro) and CHASE.bar or nil)
end)

windower.register_event('prerender', function()
    if not st or not UI.ready or drag or AWAY('bar', 0.3) then return end
    local c = os.clock()
    if (UI.faded or UI.hidden_macro) and not MAC.up() then last_sig = nil; draw() return end    -- (1.9.6) let go: back at once
    if UI.pending then draw() return end             -- a new icon is loading: drawn again next frame
    if c - tick < 0.25 then return end
    tick = c
    if seen_dirty and c - (seen_at or 0) > 20 then seen_dirty, seen_at = false, c; config.save(st) end
    draw()
end)

---------------------------------------------------------------- commands
-- a buff by number or by name, typed loosely: case, spaces, apostrophes and dashes don't matter
-- ("altanas favor" = Altana's Favor); a whole name first, then one that starts with it, then one that has it
local function squash(t) return (t or ''):lower():gsub('[^%w]', '') end
local function find_buff(s)
    local n = tonumber(s)
    if n then return n end
    local want = squash(s)
    if want == '' then return nil end
    local starts, has, exact
    for id, b in pairs(res.buffs) do
        local name = squash(b.en)
        if name == want and (not exact or id < exact) then exact = id end   -- (two buffs with one name: the usual, lower one)
        -- of several, the shortest name: "altana" means Altana's Favor, not a longer name that also starts so
        local function better(cur) local cn = #squash(res.buffs[cur].en); return #name < cn or (#name == cn and id < cur) end
        if name:sub(1, #want) == want and (not starts or better(starts)) then starts = id end
        if name:find(want, 1, true) and (not has or better(has)) then has = id end
    end
    if exact then return exact end
    -- a source's name or one of its words ("hoxne" = Enchantment); all its ids (Copy Image has four)
    if #want >= 3 then
        local best, bl
        for _, src in ipairs(SOURCES) do
            local words = {(squash(src[1]))}
            for _, w in ipairs(src[4]) do words[#words + 1] = w end
            for _, w in ipairs(words) do
                if w == want then return src[3][1], nil, src[3] end
                if w:sub(1, #want) == want and (not bl or #w < bl) then best, bl = src, #w end
            end
        end
        if best and not starts then return best[3][1], nil, best[3] end
    end
    if starts or has then return starts or has end
    -- nothing spelt like it: the closest name, if it's close enough (a typo or two)
    local function dist(a, b)
        local prev = {}
        for j = 0, #b do prev[j] = j end
        for i = 1, #a do
            local cur = {[0] = i}
            for j = 1, #b do
                cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a:byte(i) == b:byte(j) and 0 or 1))
            end
            prev = cur
        end
        return prev[#b]
    end
    local l = {}
    for id, b in pairs(res.buffs) do
        local name = squash(b.en)
        if name ~= '' then l[#l + 1] = {id = id, d = dist(want, name), n = #name, name = name} end
    end
    table.sort(l, function(x, y) if x.d ~= y.d then return x.d < y.d end if x.n ~= y.n then return x.n < y.n end return x.id < y.id end)
    for i = #l, 2, -1 do if l[i].name == l[1].name then table.remove(l, i) end end   -- the same name twice counts once
    -- only a clear winner (a typo or two, and nothing else nearly as close); otherwise the nearest few, to choose from
    if l[1] and l[1].d <= math.max(1, math.floor(#want * 0.3)) and (not l[2] or l[2].d >= l[1].d + 2) then return l[1].id end
    local near = {}
    for i = 1, math.min(3, #l) do near[#near + 1] = res.buffs[l[i].id].en end
    return nil, near
end

windower.register_event('addon command', function(cmd, ...)
    if require('updatecheck').command(cmd, ...) then return end
    cmd = (cmd or 'setup'):lower()                              -- (1.9.5) //bb alone opens the Settings window
    local args = {...}
    if not st then return msg('Log in first.') end
    if (cmd == 'big' or cmd == 'small') and (args[1] or ''):lower():match('^debuff') then
        local big = cmd == 'big' and not debuffs_big()        -- (//bb big debuffs again undoes it)
        set_debuffs(big)
        msg('All debuffs (' .. #DEBUFFS .. ') are shown ' .. (big and 'big.' or 'small.'))
    elseif cmd == 'big' or cmd == 'small' then
        local id, near, ids = find_buff(table.concat(args, ' '))
        if not id then return msg('No buff by that name.' .. (near and #near > 0 and ('  Did you mean: ' .. table.concat(near, ', ') .. '?') or '')) end
        -- //bb big on one that's already big turns it back to small (so the same command undoes it)
        local make_big = cmd == 'big' and not BIG[id]
        for _, b in ipairs(ids or {id}) do BIG[b] = make_big or nil; icon(b) end
        cmd = make_big and 'big' or 'small'
        write_big(); draw()
        msg(buff_name(id) .. (cmd == 'big' and ' is shown big.' or ' is shown small.'))
    elseif cmd == 'cancel' then                               -- (1.13.0)
        local text = table.concat(args, ' ')
        local low = text:lower():gsub('^%s+', ''):gsub('%s+$', '')
        if low == '' then return msg('//bb cancel all   //bb cancel all except <buff>, <buff>   //bb cancel <buff>   //bb cancel food (uses an Antacid)') end
        if low == 'all' then return CXL.run((CXL.list())) end
        local rest = low:match('^all%s+except%s+(.+)$') or low:match('^all%s+but%s+(.+)$')
        local found = {}
        for part in (rest or low):gmatch('[^,]+') do
            local id, near, ids = find_buff((part:gsub('^%s+', ''):gsub('%s+$', '')))
            if not id then return msg('No buff called "' .. part:gsub('^%s+', '') .. '", so nothing was cancelled.' .. (near and #near > 0 and ('  Did you mean: ' .. table.concat(near, ', ') .. '?') or '')) end
            for _, b in ipairs(ids or {id}) do
                found[b] = true
                local name = CXL.base(b)                      -- (every buff with that name: Copy Image has four)
                for other in pairs(res.buffs) do if type(other) == 'number' and CXL.base(other) == name then found[other] = true end end
            end
        end
        if rest then return CXL.run(CXL.list(found)) end
        if found[CXL.FOOD] then                                 -- (1.16.0) an Antacid
            CXL.food()
            found[CXL.FOOD] = nil
            if not next(found) then return end
        end
        local _, those = CXL.list(found)                        -- only those
        if #those == 0 then return msg("You don't have that buff, or it can't be cancelled.") end
        CXL.run(those)
    elseif cmd == 'order' then                                -- (1.9.2) where each kind of small icon goes
        local k = (args[1] or ''):lower()
        if k == 'aftermath' or k == 'am' then k = 'am' elseif k ~= '' and k:sub(-1) ~= 's' then k = k .. 's' end
        if k == 'resets' or k == 'reset' then
            st.order_rolls, st.order_songs, st.order_runes, st.order_am, st.order_top = 'refresh', 'rolls', 'game', 'last', true
            config.save(st); last_sig = nil; draw()
            return msg('Icon order back to normal: everyday buffs, rolls right after Refresh, songs, the rest, Aftermath last.')
        end
        if k == 'tops' or k == 'top' then
            st.order_top = (st.order_top == false); config.save(st); last_sig = nil; draw()
            return msg('Keep rolls and songs on the top row: ' .. (st.order_top and 'on' or 'off'))
        end
        if not ({rolls = 1, songs = 1, runes = 1, am = 1})[k] then
            local l = {}
            for _, q in ipairs(ORDER_KINDS) do l[#l + 1] = q[2] .. ': ' .. order_label(q[1]) end
            return msg('Icon order - ' .. table.concat(l, ' | ') .. '.  //bb order <rolls|songs|runes|aftermath> <first|refresh|game|last' ..
                '|rolls (songs only)>, //bb order top, //bb order reset, //bb first|last|unpin <buff>')
        end
        local v = (args[2] or ''):lower()
        local ok = ({first = 1, refresh = 1, game = 1, last = 1})[v] or (k == 'songs' and v == 'rolls')
        if not ok then return msg('Places: first, refresh, game, last' .. (k == 'songs' and ', rolls' or '') .. '.') end
        st['order_' .. k] = v; config.save(st); last_sig = nil; draw()
        msg((k == 'am' and 'Aftermath' or (k:sub(1, 1):upper() .. k:sub(2))) .. ': ' .. order_label(k))
    elseif cmd == 'first' or cmd == 'last' or cmd == 'unpin' then
        local id = find_buff(table.concat(args, ' '))
        if not id then return msg('No buff by that name.') end
        pin_set(id, cmd ~= 'unpin' and cmd or nil); last_sig = nil; draw()
        msg(buff_name(id) .. (cmd == 'unpin' and ' is back in its usual place.' or (' always goes ' .. cmd .. '.')))
    elseif cmd == 'theme' then
        local want = (args[1] or ''):lower()
        local cur = (THEME[st.theme] or THEME.classic).i
        if want == 'next' then want = THEMES[cur % #THEMES + 1][1]
        elseif want == 'prev' then want = THEMES[(cur - 2) % #THEMES + 1][1] end
        if not THEME[want] then
            local l = {}
            for _, t in ipairs(THEMES) do l[#l + 1] = t[1] end
            return msg('Themes: ' .. table.concat(l, ' ') .. '  (now ' .. st.theme .. ')')
        end
        st.theme = want
        config.save(st)
        paint_theme(); draw()
        msg('Theme: ' .. want)
    elseif cmd == 'group' or cmd == 'groups' then
        local key = (args[1] or ''):lower()
        if key:sub(-1) ~= 's' then key = key .. 's' end              -- (//bb group song works too)
        local g = GROUP_BY[key]
        if not g then
            local l = {}
            for _, gr in ipairs(GROUPS) do l[#l + 1] = gr.key .. (group_on(gr.key) and ' (on)' or ' (off)') end
            return msg('Groups: ' .. table.concat(l, ', ') .. '.  //bb group <name> turns one on or off.')
        end
        group_set(g.key, not group_on(g.key)); config.save(st); draw()
        msg(g.label .. ' border ' .. (group_on(g.key) and 'on.' or 'off.'))
    elseif cmd == 'background' or cmd == 'bg' then
        st.panel = not st.panel; config.save(st); draw()
        msg('Background ' .. (st.panel and 'on.' or 'off: see-through, like the game\'s.'))
    elseif cmd == 'icons' then                     -- (1.11.0)
        local v = ({buffbar = 'buffbar', own = 'own', mine = 'own', folder = 'own', pack = 'pack', xipivot = 'pack'})[(args[1] or ''):lower()]
        if not v then return msg('Icons from: ' .. (st.icon_source or 'buffbar') .. '  (//bb icons buffbar|pack|own)') end
        set_icon_source(v)
    elseif cmd == 'gameicons' then
        set_game_hidden(not st.game_hidden)
    elseif cmd == 'row' then
        local n = tonumber(args[1] or '')
        if not n then return msg('Small icons per row: ' .. (st.row or 16) .. '  (//bb row <number>)') end
        st.row = math.max(1, math.min(32, math.floor(n))); config.save(st); draw()
        msg('Small icons per row: ' .. st.row)
    elseif cmd == 'live' then                      -- (from Libra's //libra demo bb) write what's shown, every second
        LIVE.on = (args[1] or 'on') ~= 'off'
        LIVE.t = -10
    elseif cmd == 'sync' then
        st.synced = os.time()
        config.save(st)
        if not sync_write() then return msg('Could not write data/_sync.lua.') end
        windower.send_ipc_message(('buffbar sync %s %d'):format(me, st.synced))
        msg('Copied this character\'s BuffBar setup to your other characters. Ones that are logged out take it on when they next load.')
    elseif cmd == 'arrange' then                                -- (1.9.6) the Arrange window
        if ARR.open then ARR.close() else ARR.show() end
    elseif cmd == 'macro' or cmd == 'macros' then             -- (1.9.4) //bb macro faded|hide|normal
        local v = (args[1] or ''):lower()
        if v == 'seethrough' or v == 'see-through' or v == 'fade' then v = 'faded' end
        if v == 'debug' then
            MAC.debug, MAC.last_up = not MAC.debug, nil
            return msg('Macro bar debug ' .. (MAC.debug and 'on: each change is written here, with the reason. //bb macro debug again stops it.' or 'off.'))
        end
        if not ({faded = 1, hide = 1, normal = 1})[v] then return msg('While the macro bar is up: //bb macro faded|hide|normal  (now ' .. (st.in_macro or 'faded') .. ')') end
        st.in_macro = v; config.save(st); last_sig = nil; draw()
        msg('While the macro bar is up (Ctrl or Alt held): ' .. ({faded = 'see-through', hide = 'hidden', normal = 'stays as it is'})[v] .. '.')
    elseif cmd == 'setup' or cmd == 'settings' or cmd == 'config' then        -- (1.9.3) the Settings window
        if SET.open then SET.close() else SET.show() end
    elseif cmd == 'border' or cmd == 'borders' then                            -- (1.9.3) //bb border <look|effect|colour|thickness|tint> <value>
        local what, v = (args[1] or ''):lower(), (args[2] or ''):lower()
        local spec = ({look = {'gb_style', GB_STYLES}, style = {'gb_style', GB_STYLES}, effect = {'gb_effect', GB_EFFECTS},
            colour = {'group_color', GLOW_COLORS}, color = {'group_color', GLOW_COLORS}, tint = {'gb_fill', GB_FILLS}, fill = {'gb_fill', GB_FILLS}})[what]
        if what == 'thickness' or what == 'size' then
            local n = tonumber(v)
            if not n or n < 1 or n > 3 then return msg('Thickness: 1, 2 or 3.') end
            st.gb_size = math.floor(n); config.save(st); last_sig = nil; draw()
            return msg('Border thickness: ' .. st.gb_size)
        end
        if not spec then return msg('//bb border look|effect|colour|thickness|tint <value>  (or //bb setup, Borders tab)') end
        local names = {}
        for _, o in ipairs(spec[2]) do
            names[#names + 1] = o[1]
            if o[1] == v or o[1] == 'th_' .. v then st[spec[1]] = o[1]; config.save(st); last_sig = nil; draw(); return msg('Border ' .. what .. ': ' .. o[2]) end
        end
        msg('Choices: ' .. table.concat(names, ', '))
    elseif cmd == 'styles' or cmd == 'style' or cmd == 'icons' then
        local want = (args[1] or ''):lower()
        for _, sdef in ipairs(STYLE_LIST) do if want == sdef[1] then sty_pick(want); return end end
        if STY.open then sty_close() else sty_open() end
    elseif cmd == 'menushrink' then
        st.menu_shrink = not st.menu_shrink; config.save(st); draw()
        msg('In the game\'s buff menu: ' .. (st.menu_shrink and 'shrinks to the game\'s own size and spots.' or 'stays as it is (gold frame only).'))
    elseif cmd == 'cursorlog' then
        if CUR.log then CUR.log:close(); CUR.log = nil; msg('Cursor log stopped.') return end
        if not (MENU_DLL and MENU_DLL.dump) then msg('Needs libs/_BuffMenu2.dll: restart the game once (the old one stays loaded until then).') return end
        local dir = windower.addon_path .. 'data/'
        local p = windower.ffxi.get_player()
        CUR.log = io.open(dir .. 'cursorlog_' .. (p and p.name or 'x') .. '.txt', 'w')
        msg('Cursor log on. Open the buff menu and TAP Left / Right slowly, one at a time (no holding), about 10 times. Then //bb cursorlog again.')
    elseif cmd == 'shrinkhere' then
        -- (1.8.4) the game window open right now: the bar goes small whenever it's open, from now on
        local low = (CUR.last_name or ''):lower()
        if low == '' then return msg('Open the game window first (e.g. examine someone), then //bb shrinkhere.') end
        if type(st.shrink_menus) ~= 'string' then st.shrink_menus = '' end
        local list = {}
        for n in st.shrink_menus:gmatch('[^,]+') do if n ~= low then list[#list + 1] = n end end
        local was = #list
        for n in st.shrink_menus:gmatch('[^,]+') do if n == low then was = -1 end end
        if was == -1 then st.shrink_menus = table.concat(list, ','); config.save(st); last_sig = nil; draw(); return msg('The bar no longer goes small in "' .. low .. '".') end
        list[#list + 1] = low
        st.shrink_menus = table.concat(list, ','); config.save(st); last_sig = nil; draw()
        msg('The bar now goes small while "' .. low .. '" is open. (//bb shrinkhere again in it to undo.)')
    elseif cmd == 'menudebug' then
        CUR.debug = not CUR.debug
        msg('Game menu names ' .. (CUR.debug and 'shown as they change.' or 'no longer shown.') .. (MENU_DLL and '' or '  (libs/_BuffMenu1.dll did not load!)'))
    elseif cmd == 'covers' then
        st.cover_timers = not st.cover_timers; config.save(st); draw()
        msg('Covers over the game\'s timers ' .. (st.cover_timers and 'on.' or 'off (for when the game\'s timers are turned off in its config).'))
    elseif cmd == 'backs' then
        st.backs = not st.backs; config.save(st); draw()
        msg('Solid backs ' .. (st.backs and 'on: the game\'s icons never show through.' or 'off.'))
    elseif cmd == 'times' then
        st.times = not st.times; config.save(st); draw()
        msg('Times ' .. (st.times and 'on.' or 'off.'))
    elseif cmd == 'check' then                             -- (1.12.2)
        local l = {('BuffBar %s, %s. Time Under Each Icon %s, Times On Long Buffs %s. The game last sent the times: %s.'):format(_addon.version, me or '?', st.times and 'on' or 'OFF',
            st.long_times ~= false and 'on' or 'OFF', heard and os.date('%H:%M:%S', heard) .. (' (%d min ago)'):format((os.time() - heard) / 60) or 'not since BuffBar loaded')}
        local p, list = windower.ffxi.get_player(), {}
        for _, e in ipairs(ends) do list[#list + 1] = e end
        if #list == 0 then for _, b in ipairs(p and p.buffs or {}) do if b ~= 255 then list[#list + 1] = {id = b} end end end
        for _, e in ipairs(list) do
            local left = e.end_c and e.end_c - os.clock()
            local b = res.buffs[e.id]
            l[#l + 1] = ('%s (%d): %s'):format(b and (b.en or b.english) or '?', e.id, not e.n and 'no time from the game yet'
                or ('%s, shown as "%s" (sent 0x%08X)'):format(left and ('%d:%02d hours left'):format(left / 3600, left / 60 % 60) or e.raw and 'an aura, no countdown' or 'no end time sent', fmt(left_of(e.end_c, os.clock())), e.n))
        end
        local f = io.open(windower.addon_path .. 'data/check_' .. (me or 'x') .. '.txt', 'w')
        if f then f:write(os.date('%Y-%m-%d %H:%M:%S'), '\n', table.concat(l, '\n'), '\n'); f:close() end
        for _, s in ipairs(l) do msg(s) end
    elseif cmd == 'longtimes' or cmd == 'long' then
        st.long_times = st.long_times == false; config.save(st); draw()
        msg('Times on buffs with over 6 hours left ' .. (st.long_times and 'on.' or 'off.') .. (st.long_times and not st.times and ' (All times are off now: //bb times)' or ''))
    elseif cmd == 'size' then
        local n = tonumber(args[1])
        if not n then return msg('Size now ' .. st.size .. ' (0.5 - 3). Or Ctrl + mouse wheel over the bar.') end
        st.size = math.max(0.5, math.min(3, n)); config.save(st); draw()
    elseif cmd == 'demo' then
        -- //bb demo, //bb demo debuffs: on, and the same again turns it off; "off" (anywhere) or "stop" always
        -- turns it off; the other kind while one is on switches to it
        local words = table.concat(args, ' '):lower()
        local deb = words:match('debuff') ~= nil
        local off = words:match('off') or words:match('stop')
        local kind = deb and 'debuffs' or 'buffs'
        if off or (demo and DEMO_KIND == kind) then demo = nil; DEMO_KIND = nil
        else
            DEMO_KIND = kind
            demo = os.clock()
            DEMO = deb and DEMO_DEBUFFS or DEMO_BUFFS
            DEMO_BIG = {}
            if deb then for _, d in ipairs({16, 15}) do DEMO_BIG[d] = true end end      -- Amnesia and Doom
            for _, b in ipairs(DEMO) do icon(b[1]) end
        end
        draw()
        msg('Demo ' .. (demo and (deb and 'on: made-up debuffs (Amnesia and Doom big) and two rows of buffs and songs. Same command again (or //bb demo off) stops it.' or 'on: made-up buffs. //bb demo again (or //bb demo off) stops it.') or 'off.'))
    elseif cmd == 'pos' then
        local x, y = tonumber(args[1]), tonumber(args[2])
        if not (x and y) then return msg(('At %d %d.'):format(st.pos.x, st.pos.y)) end
        st.pos.x, st.pos.y, st.placed = x, y, true; config.save(st); draw()
    elseif cmd == 'snap' or cmd == 'reset' then
        st.pos.x, st.pos.y = game_icons_at()
        st.placed = false
        if cmd == 'reset' then st.size = 1 end
        config.save(st); draw()
        msg(('Over the game\'s own icons, at %d %d.'):format(st.pos.x, st.pos.y))
    else
        msg('v' .. _addon.version .. '  //bb (settings)  big|small <buff>  cancel all|<buff>  order  border  macro  theme <name>|next|prev  times  longtimes  check  size <n>  demo  snap  pos <x> <y>  reset')
        msg('Drag the bar to move it; Ctrl + mouse wheel to resize; right-click a buff for its menu.')
    end
end)

-- (1.8.5) examining someone (yourself too): the server's answer (0x0C9, only ever for a player) says the window is
-- coming. The bar goes small at once, and the window's name, whatever the game calls it, is learned and kept in
-- shrink_menus, so it goes small there by name from then on.
local EX = {}
windower.register_event('incoming chunk', function(id)
    if id ~= 0x0C9 or not st then return end
    local now = os.clock()
    if not EX.at or now - EX.at > 2 then EX.base = CUR.last_name or '' end
    EX.at = now
    if not CUR.other then CUR.other = true; CUR.other_away = nil; last_sig = nil; if draw then draw() end end
end)
-- the game's buff menu: open / closed (checked a few times a second), the glow pulses, and Left / Right move it
local OVER_ICONS = {scresult = true, statcom2 = true, evitem = true, missionm = true, trade = true, bazaar = true,
    shop = true, post1 = true, delivery = true, cmbmenu = true, cmbhlst = true,
    mogcont = true, bank = true,
    faqmain = true, faqsub = true, flistmai = true, friend = true, msglist = true, olstat = true}    -- (1.12.7) help desk, friend list    -- (1.12.6) the Mog container list, and any bag opened from it (Storage, Locker, Case, Satchel, Sack, Wardrobes)
local cur_next, LEFT_K, RIGHT_K = 0, {[203] = true, [75] = true}, {[205] = true, [77] = true}
windower.register_event('prerender', function()
    if not MENU_DLL or not st then return end
    local now = os.clock()
    if now >= cur_next then
        cur_next = now + 0.05
        local ok, name = pcall(MENU_DLL.name)
        name = ok and name or ''
        if CUR.debug and name ~= CUR.last_name then msg('menu: "' .. name .. '"') end
        -- (1.11.1) the game also reports some fighting windows as open menus, so "a menu is open" took every click on
        -- the bar away in a fight (no right-click menu). Clicks are left to the game only from the moment its buff
        -- menu opens until you're back to what was open before it (nothing, or that fighting window): the buff
        -- menu itself and the question it asks (cancel this?) in between
        if name == 'buff' and not CUR.in_buff then CUR.in_buff, CUR.before_buff = true, CUR.last_name or '' end
        if CUR.in_buff and name ~= 'buff' and (name == '' or name == CUR.before_buff) then CUR.in_buff = false end
        CUR.last_name = name
        local open = name == 'buff'
        -- the item and equipment menus: the bar goes small (or away) while one is open, as the game's own icons are
        local low = name:lower()
        local other = (low:find('equip', 1, true) and not low:find('blu', 1, true)) or low:find('invent', 1, true) or low:find('item', 1, true)
            or low:find('iuse', 1, true) or low:find('sort', 1, true) or low:find('wardrob', 1, true) or low:find('satchel', 1, true) or low:find('sack', 1, true) or low:find('case', 1, true)
            -- (1.8.4) examining someone (their equipment window) and /checkparam: small there too
            or low:find('insp', 1, true) or low:find('exam', 1, true) or low:find('check', 1, true)
            -- (1.12.3) the other windows that open over the icons' corner, by the names the game gives them:
            -- search results, status, key items, quests, missions, linkshell lists, trade, bazaar, shops, delivery, synthesis
            or OVER_ICONS[low] or low:match('^quest%d+$') or low:match('^miss%d+$') or low:match('^link%d+$')
            or low:match('^guide%d+$') or low:match('^mcr')                    -- (1.12.7) help desk guides, macro editing
            or low:match('^auc')                                                -- (1.12.8) every Auction House window
        if not other and low ~= '' and type(st.shrink_menus) == 'string' and st.shrink_menus ~= '' then
            for n in st.shrink_menus:gmatch('[^,]+') do if low == n then other = true end end
        end
        -- (1.8.5) just examined someone: the first new window name is the examine window's, learned once
        if EX.at then
            if low ~= '' and low ~= (EX.base or ''):lower() then
                if not other and not low:find(',', 1, true) then
                    if type(st.shrink_menus) ~= 'string' then st.shrink_menus = '' end
                    st.shrink_menus = st.shrink_menus == '' and low or (st.shrink_menus .. ',' .. low)
                    config.save(st)
                    msg('Learned the examine window ("' .. low .. '"): the bar goes small there from now on.')
                end
                other, EX.at, EX.open = true, nil, nil
            elseif now - EX.at < 2 then other = true                            -- (the window's name can come a moment later)
            else EX.open, EX.at = EX.base or '', nil end                        -- no name of its own: small until the menu changes
        end
        if EX.open then
            if low ~= EX.open:lower() then EX.open = nil else other = true end
        end
        other = other and true or false
        if other then CUR.other_away = nil elseif CUR.other then CUR.other_away = CUR.other_away or now end
        if other ~= (CUR.other or false) and (other or now - CUR.other_away > 0.5) then CUR.other = other or nil; last_sig = nil; draw() end
        -- moving the cursor briefly brings up the buff's description line (another window): only a menu gone for
        -- a moment counts as closed, or every move would start over from the first buff
        if open then
            CUR.away = nil
            -- the game's own cursor: a byte in the open menu (found with //bb cursorlog, Dec 18 2026: menu + 0x4C,
            -- the buff's place counted from 1). When it reads well the keys aren't needed (holding a key works too).
            if CUR.on and MENU_DLL.dump then
                local ok2, d = pcall(MENU_DLL.dump, 0x50)
                local hex = ok2 and d and d:match('^%x+ %x+ (%x+)|')
                local v = hex and tonumber(hex:sub(0x4C * 2 + 1, 0x4C * 2 + 2), 16)
                local n = #current()
                if v and v >= 1 and v <= n then
                    CUR.read = true
                    if v ~= CUR.i then CUR.i = v; draw() end
                end
            end
            if not CUR.on then CUR.on = true; CUR.make(); draw(); if CUR.log then CUR.log_at = now + 0.3 end end     -- (the game opens it where its cursor was last)
        elseif CUR.on then
            CUR.away = CUR.away or now
            if now - CUR.away > 0.5 then CUR.on = false; CUR.kill(); draw() end
        end
    end
    -- //bb cursorlog: writes the open buff menu's memory on each move, to find where the game keeps its cursor
    if CUR.log and CUR.on and MENU_DLL.dump and CUR.log_at and now >= CUR.log_at then
        CUR.log_at = nil
        local ok, d = pcall(MENU_DLL.dump, 0x400)
        if ok and d then
            CUR.log:write(('%.3f i=%d n=%d %s\n'):format(now, CUR.i, #current(), d)); CUR.log:flush()
        end
    end
    if CUR.on and CUR.bars then
        local a = 170 + math.floor(85 * (0.5 + 0.5 * math.sin(now * 6)))
        for _, b in ipairs(CUR.bars) do b:alpha(a) end
    end
end)
windower.register_event('keyboard', function(dik, down)
    if dik == 1 and down and EX.open then EX.open = nil end              -- (1.8.5) Escape closes an examine window with no name
    if not (LEFT_K[dik] or RIGHT_K[dik]) then return end
    local was = CUR.keys[dik]
    CUR.keys[dik] = down
    if not down or was or not CUR.on or CUR.read then return end   -- (read from the game when it can; else one step per press)
    local info = windower.ffxi.get_info()
    if info and info.chat_open then return end
    -- past either end it goes round to the other, like the game's own cursor
    local n = #current()
    CUR.i = CUR.i + (RIGHT_K[dik] and 1 or -1)
    if n > 0 then CUR.i = (CUR.i - 1) % n + 1 end
    if CUR.log then CUR.log_at = os.clock() + 0.2 end
    draw()
end)
-- (1.14.0) twice a second, whatever else is going on: when it stops, the game's own come back
windower.register_event('prerender', function() if HIDE then HIDE.tick(st and st.game_hidden and windower.ffxi.get_info().logged_in and true or false) end end)
windower.register_event('unload', function() if HIDE then HIDE.stop() end keep_times(me); CUR.kill(); if MV then MV.clear() end end)

-- another window ran //bb sync: take on its setup
windower.register_event('ipc message', function(m)
    local from = m:match('^buffbar sync (%S+) %d+$')
    if not from or not st then return end
    local who = sync_adopt()
    if who then
        read_big(); share(); forget_favor_icons(); preload(); paint_theme(); draw()
        msg('Took on ' .. who .. '\'s BuffBar setup.')
    end
end)

-- Cancelling a buff (here, or in the game's buff menu): with the game's own icons hidden, nothing has to wait for
-- the server's answer to stay in step with them, so the icon goes at once. If the server keeps the buff
-- (it can't be cancelled), it comes back after a few seconds.
windower.register_event('outgoing chunk', function(id, data)
    if id ~= 0x0F1 or not st or not st.game_hidden or not data or #data < 6 then return end
    local b = data:byte(5) + data:byte(6) * 256
    if b > 0 and b ~= 0xFFFF and not cant_cancel(b) then cancelled[b] = os.clock(); if draw then draw() end end
end)

---------------------------------------------------------------- moving Favors
-- With the "Moving: The Avatar Itself" style, each Favor shows that avatar standing and moving (Avatar's Favor: the one
-- you have out), and its Astral Flow move while the mouse is on it. The frames are AvatarHUD's own (addons/AvatarHUD/anim),
-- taken out into BuffBar/frames the first time they're needed; without AvatarHUD the usual pictures stay.
MV = {lists = {}, n = 0, mx = -1, my = -1, hover = {}}
MV.KEY = {[422] = 'Carbuncle', [423] = 'Ifrit', [424] = 'Shiva', [425] = 'Garuda', [426] = 'Titan', [427] = 'Ramuh', [428] = 'Leviathan',
    [429] = 'Fenrir', [430] = 'Diabolos', [577] = 'CaitSith', [625] = 'Siren'}
MV.FLOW = {Carbuncle = 518, Fenrir = 536, Ifrit = 552, Titan = 568, Leviathan = 584, Garuda = 600, Shiva = 616, Ramuh = 632, Diabolos = 664,
    CaitSith = 527, Siren = 960, Odin = 670, Alexander = 671, Atomos = 668}
MV.HUD = windower.windower_path .. 'addons/AvatarHUD/'
MV.DIR = windower.addon_path .. 'frames/'
function MV.frames()                                     -- AvatarHUD's list of frames, read once
    if MV.index == nil then
        MV.index = false
        local f = loadfile(MV.HUD .. 'anims.lua')
        local ok, t = pcall(function() return f and f() end)
        if ok and type(t) == 'table' then MV.index = t end
    end
    return MV.index or nil
end
function MV.key_of(id)
    if id == 431 then                                    -- Avatar's Favor: whoever is out
        local p = windower.ffxi.get_mob_by_target('pet')
        return p and p.name and (p.name:gsub(' ', '')) or nil
    end
    return MV.KEY[id]
end
function MV.file(key, set, i)                            -- one frame as a file of its own
    local t = MV.frames()
    local at = t and t[key] and t[key][set] and t[key][set][i]
    if not at or at.play then return nil end
    local to = MV.DIR .. key .. '_' .. set .. '_' .. i .. '.png'
    if windower.file_exists(to) then return to end
    local src = io.open(MV.HUD .. 'anim/anim' .. t[key].pack .. '.pack', 'rb')
    if not src then return nil end
    src:seek('set', at[1]); local b = src:read(at[2]); src:close()
    if not b or #b ~= at[2] or b:sub(2, 4) ~= 'PNG' then return nil end
    if not windower.dir_exists(MV.DIR) then windower.create_dir(MV.DIR) end
    local tmp = to .. '.' .. (me or 'x') .. '.tmp'       -- each game window writes its own, then moves it into place
    local out = io.open(tmp, 'wb'); if not out then return nil end
    out:write(b); out:close()
    if not os.rename(tmp, to) then os.remove(tmp) end
    return to
end
function MV.still(key) return key and MV.file(key, 'idle', 1) or nil end
function MV.list(key, set, step)
    local t = MV.frames()
    local f = t and t[key] and t[key][set]
    if not f then return nil end
    local id = key .. ':' .. set
    local l = MV.lists[id]
    if not l then l = {key = key, set = set, f = f, step = step, n = math.ceil(#f / step), q = {}}; MV.lists[id] = l end
    l.used, l.wanted = os.clock(), MV.n
    return l
end
function MV.frame(key, set, t, step)                     -- the picture t seconds into a looping set (or the nearest one ready)
    local l = MV.list(key, set, step)
    if not l then return nil end
    local i = (math.floor(t * l.f.fps / l.step)) % l.n + 1
    for j = math.min(i, #l.q), 1, -1 do local q = l.q[j]; if os.clock() - q._born > 0.15 then return q end end
end
function MV.tick()
    local c = os.clock()
    local on = st and UI.ready and st.favor_style == 'moving' and MV.frames()
    local used = {}
    if on then
        for _, r in ipairs(UI.rects or {}) do
            local key = MV.key_of(r.id)
            if key then
                local over = MV.mx >= r.x and MV.mx < r.x + r.isize and MV.my >= r.y and MV.my < r.y + r.isize
                local h = MV.hover[key]
                if over and not h then h = c; MV.hover[key] = c elseif not over then MV.hover[key] = nil end
                local flow = over and MV.FLOW[key] and MV.frames()[key]['p' .. MV.FLOW[key]] and 'p' .. MV.FLOW[key]
                local q = flow and MV.frame(key, flow, c - h, 1) or MV.frame(key, 'idle', c + r.id * 0.37, 2)
                if q and not used[q] then
                    used[q] = true
                    q:pos(r.x, r.y); q:size(r.isize, r.isize); q:show()
                    local ic = ICON[(r.occ and r.occ > 1) and (r.id .. '#' .. r.occ) or r.id]
                    if ic then ic:hide() end
                end
            end
        end
    end
    local budget = 2
    for id, l in pairs(MV.lists) do
        for _, q in ipairs(l.q) do if not used[q] then q:hide() end end
        if l.wanted == MV.n then
            while budget > 0 and #l.q < l.n do
                local path = MV.file(l.key, l.set, #l.q * l.step + 1)
                if not path then l.n = #l.q; break end
                local q = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {path = path, fit = false},
                    pos = {x = -300, y = -300}, size = {width = 1, height = 1}, draggable = false})
                fast(q); q:hide(); q._born = c
                l.q[#l.q + 1] = q
                budget = budget - 1
            end
        elseif c - l.used > 60 then                      -- not wanted for a minute: let go
            for _, q in ipairs(l.q) do q:destroy() end
            MV.lists[id] = nil
        end
    end
    MV.n = MV.n + 1
end
function MV.clear()
    for _, l in pairs(MV.lists) do for _, q in ipairs(l.q) do q:destroy() end end
    MV.lists = {}
end
windower.register_event('prerender', function() if not AWAY('moving', 0.5) then MV.tick() end end)
windower.register_event('mouse', function(t, x, y) if t == 0 then MV.mx, MV.my = x, y end end)


-- //bb live on|off (Libra's demo asks for it): what the bar shows, written to data/live_<character>.lua each second
windower.register_event('prerender', function()
    if not LIVE.on or not st or not me then return end
    local now = os.clock()
    if now - LIVE.t < 1 then return end
    LIVE.t = now
    local l = {}
    for _, b in ipairs(current()) do
        local big = BIG[b.id] or (demo and DEMO_BIG[b.id])
        l[#l + 1] = ('{%d, %d, %s}'):format(b.id, b.left and math.floor(b.left) or -1, big and 'true' or 'false')
    end
    local f = io.open(windower.addon_path .. 'data/live_' .. me .. '.lua', 'w')
    if f then f:write(('return {at = %d, list = {%s}}\n'):format(os.time(), table.concat(l, ', '))); f:close() end
end)

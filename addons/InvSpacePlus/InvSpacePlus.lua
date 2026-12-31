--[[
        InvSpacePlus - a reworked InvSpace.
        Based on InvSpace 3.2, Copyright © 2016, Kenshi.
        All rights reserved.

        Redistribution and use in source and binary forms, with or without
        modification, are permitted provided that the following conditions are met:

            * Redistributions of source code must retain the above copyright
              notice, this list of conditions and the following disclaimer.
            * Redistributions in binary form must reproduce the above copyright
              notice, this list of conditions and the following disclaimer in the
              documentation and/or other materials provided with the distribution.
            * Neither the name of InvSpace nor the
              names of its contributors may be used to endorse or promote products
              derived from this software without specific prior written permission.

        THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
        ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
        WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
        DISCLAIMED. IN NO EVENT SHALL Kenshi BE LIABLE FOR ANY
        DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
        (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
        LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
        ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
        (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
        SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
]]
--[[
    What is new over InvSpace:
      * a panel with a border, and each bag (and gil) in its own bordered box with an icon
      * a fill bar in each box shows how full the bag is (full, thin or off)
      * box borders can take the bag's colour: green (room), orange (nearly full), red (full)
      * a full bag's border pulses
      * right-click the panel for a menu: tick bags, boxes, alerts and currencies on or off
      * a strip above the panel with your other characters' inventory space (each game window tells
        the others its own count through Windower's IPC; no shared file)
      * a "Carried" box with the free slots of every bag you carry, added up
      * an alert (chat line and/or chime) when a bag fills up
      * auto-hide: the panel only shows while a bag is nearly full
      * currency boxes (sparks, accolades, bayld...) next to gil
      * double-click Gil for every currency: show each under Gil or in its own box anywhere on screen
      * gil changes show briefly as +/- in the gil box
      * all 8 wardrobes, optionally combined into one "Wardrobes" box
      * drag the panel any time; Ctrl + mouse wheel over it resizes it
      * colour themes, as in EquipViewerPlus
      * settings are kept per character (data/<name>.lua), so several game windows never share a file
      * //isp demo fills the panel with made-up numbers for testing and screenshots
]]
_addon.name = 'InvSpacePlus'
_addon.version = '1.84.0'   -- 1.84.0: choose the font of its windows (seven, or //isp font); a Settings button in the bag window; its buttons have a background and a border; Open On FFXIAH beside Open In BG Wiki. 1.83.0: moving, tossing and selling are faster and the title row no longer jumps; hovering an item shows every bag it's in and how many; a shop NPC that doesn't answer is asked up to 3 times; crystals and clusters can be stored with the Ephemeral Moogle. 1.82.0: right-click an item: Open In BG Wiki, its page in your browser. 1.81.0: Sell This List When I Open A Shop, a switch on the Sell List page (off until you turn it on); the page says how to sell the list. 1.80.1: a sale or shop trip that can't go on really stops and says why; the junk, sell, protect and find lists fit the screen, and the bags no longer keep their width; no gaps between the bag window's frames and backgrounds. 1.80.0: sell what's marked on every character at once; a big sale sells the inventory first, follows items the game sorts, tries what failed again and says what didn't go. 1.79.1: sells to NPCs that open a menu before their shop (Curio Vendor Moogle), and learns others from you. 1.79.0: the panel can leave out the bags' names, the colors by how full a bag is, and every frame and padding; the Item Box counts item types too (Food, Reraise Items...). 1.78.0: Item Box: the items you choose, in a box of their own: icon, how many, and which bags; its own settings for each job if you like. 1.64.7: no red "InvSpace is not loaded" line once the old InvSpace folder is renamed. 1.62.0: hidden spare texts made at load, so the menu and the bag window don't flash the screen the first time they open
_addon.author = 'Draylo (InvSpace by Kenshi)'
_addon.commands = {'invspaceplus', 'isp'}
raise = error          -- Lua's own: the logger library (through luau) puts one in its place that only prints a line and goes on
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off invspaceplus: Windower draws them)
UNDER = (function() local E = package.loaded.easel; return type(E) == 'table' and E.layer and E.layer('under') or nil end)()      -- (what's made with it lies under the rest; nil when Windower draws)
require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)
require('retire').setup({'InvSpace'})          -- offers to rename the old addon this replaces (//<command> retire)

require('luau')
local images = require('images')
local texts = require('texts')
-- Windower grows its room for text in steps, for every addon together, and the screen flashes for a frame when it does.
-- So 320 hidden spare texts are made when the addon loads, and every text made later lets one spare go first:
-- the number of texts alive is reached at load (when a reload flashes anyway), not the first time a window opens.
do
    local real_new, spare = texts.new, {}
    for i = 1, 320 do
        local o = real_new('', {pos = {x = -6000, y = -6000}, text = {size = 1, alpha = 0}, bg = {visible = false, alpha = 0}, flags = {draggable = false}})
        o:hide(); spare[i] = o
    end
    texts = setmetatable({new = function(...)
        local o = table.remove(spare)
        if o then o:destroy() end
        return real_new(...)
    end, spare_left = function() return #spare end}, {__index = texts})
end
local packets = require('packets')

local PATH = windower.addon_path
local DATA = PATH .. 'data/'
local ICONS = PATH .. 'icons/'
local SOUND = PATH .. 'sounds/full.wav'

local function msg(s) windower.add_to_chat(207, '[InvSpacePlus] ' .. s) end

----------------------------------------------------------------------------- bags
local BAGS = {
    {key = 'inventory', label = 'Inventory'},
    {key = 'satchel',   label = 'Satchel'},
    {key = 'sack',      label = 'Sack'},
    {key = 'case',      label = 'Case'},
    {key = 'wardrobe',  label = 'Wardrobe'},
    {key = 'wardrobe2', label = 'Wardrobe 2'},
    {key = 'wardrobe3', label = 'Wardrobe 3'},
    {key = 'wardrobe4', label = 'Wardrobe 4'},
    {key = 'wardrobe5', label = 'Wardrobe 5'},
    {key = 'wardrobe6', label = 'Wardrobe 6'},
    {key = 'wardrobe7', label = 'Wardrobe 7'},
    {key = 'wardrobe8', label = 'Wardrobe 8'},
    {key = 'safe',      label = 'Mog Safe'},
    {key = 'safe2',     label = 'Mog Safe 2'},
    {key = 'storage',   label = 'Storage'},
    {key = 'locker',    label = 'Mog Locker'},
    {key = 'temporary', label = 'Temporary'},
}
local BAG_BY_KEY = {}
for _, b in ipairs(BAGS) do BAG_BY_KEY[b.key] = b end
local function is_wardrobe(key) return key:sub(1, 8) == 'wardrobe' end
-- the bags that travel with you: these make up the "Carried" box and the "carried" alert
local CARRIED = {inventory = true, satchel = true, sack = true, case = true}
for i = 1, 8 do CARRIED[i == 1 and 'wardrobe' or 'wardrobe' .. i] = true end

local GREEN  = {120, 230, 120}
local ORANGE = {255, 170, 60}
PLAIN = {215, 220, 230}
local RED    = {255, 80, 80}
local GOLD   = {255, 215, 90}
local TEAL   = {110, 210, 235}
local GREY   = {150, 150, 150}

----------------------------------------------------------------------------- currencies
-- every number in the game's two currency menus, read from Windower's packet descriptions
local CUR_PKT = nil         -- label -> incoming packet id (0x113 or 0x118)
local CUR_LABELS = {}       -- labels in menu order
local REQUEST = {[0x113] = 0x10F, [0x118] = 0x115}  -- the request the game sends when you open each menu
local CAPS = {['Sparks of Eminence'] = 99999, ['Unity Accolades'] = 99999}
local SHORT = {
    ['Sparks of Eminence'] = 'Sparks', ['Unity Accolades'] = 'Accolades', ['Resistance Credits'] = 'Res. Credits',
    ['Coalition Imprimaturs'] = 'Imprimaturs', ['A.M.A.N. Vouchers Stored'] = 'A.M.A.N. Vouchers',
    ['Ballista Points'] = 'Ballista', ['Imperial Standing'] = 'Imp. Standing',
}
local function cur_short(label) return SHORT[label] or (label:gsub(' Stored$', '')) end

local function cur_index()
    if CUR_PKT then return end
    CUR_PKT = {}
    for _, id in ipairs({0x113, 0x118}) do
        local fl = packets.fields('incoming', id)
        if fl then
            for f in fl:it() do
                if f.label and f.label:sub(1, 1) ~= '_' and f.type ~= 'data' and not CUR_PKT[f.label] then
                    CUR_PKT[f.label] = id
                    CUR_LABELS[#CUR_LABELS + 1] = f.label
                end
            end
        end
    end
end

local function norm(s) return s:lower():gsub('[%s%p]', '') end
-- all currencies whose name holds the text; an exact name wins on its own
local function cur_find(text)
    cur_index()
    local t, hits = norm(text), {}
    if t == '' then return hits end
    for _, l in ipairs(CUR_LABELS) do
        local n = norm(l)
        if n == t or norm(cur_short(l)) == t then return {l} end
        if n:find(t, 1, true) then hits[#hits + 1] = l end
    end
    return hits
end

----------------------------------------------------------------------------- settings (one file per character)
local themes = {
    classic    = {bg = {0, 0, 0, 72}, border = false, cells = false},
    slate      = {bg = {16, 18, 24, 190}, border = {150, 160, 180, 255, 2}, cells = {255, 255, 255, 18}},
    vanadiel   = {bg = {10, 20, 60, 200}, border = {170, 190, 255, 255, 2}, cells = {120, 150, 255, 30}},
    azure      = {bg = {4, 22, 40, 200}, border = {60, 180, 230, 255, 2}, cells = {90, 200, 255, 26}},
    gold       = {bg = {20, 14, 4, 200}, border = {220, 180, 90, 255, 2}, cells = {255, 210, 120, 24}},
    crimson    = {bg = {30, 6, 8, 200}, border = {200, 70, 70, 255, 2}, cells = {255, 120, 120, 24}},
    glass      = {bg = {255, 255, 255, 28}, border = {255, 255, 255, 120, 1}, cells = false},
    sandoria   = {bg = {40, 8, 12, 205}, border = {200, 200, 215, 255, 2}, cells = {255, 120, 120, 24}},
    bastok     = {bg = {18, 26, 36, 205}, border = {80, 150, 230, 255, 2}, cells = {120, 170, 240, 24}},
    windurst   = {bg = {8, 28, 14, 205}, border = {220, 190, 80, 255, 2}, cells = {140, 220, 120, 24}},
    jeuno      = {bg = {30, 12, 34, 205}, border = {225, 185, 90, 255, 2}, cells = {230, 180, 255, 24}},
    ahturhgan  = {bg = {4, 32, 34, 205}, border = {215, 180, 110, 255, 2}, cells = {100, 220, 210, 24}},
    adoulin    = {bg = {34, 40, 44, 200}, border = {225, 240, 225, 255, 2}, cells = {140, 220, 160, 24}},
    ffwindow   = {bg = {8, 16, 96, 215}, border = {225, 230, 240, 255, 2}, cells = {120, 140, 255, 28}},
    promathia  = {bg = {8, 6, 12, 215}, border = {190, 170, 230, 255, 2}, cells = {190, 170, 230, 20}},
    abyssea    = {bg = {24, 6, 30, 210}, border = {220, 60, 200, 255, 2}, cells = {220, 90, 220, 24}},
    dynamis    = {bg = {16, 2, 4, 215}, border = {170, 20, 30, 255, 2}, cells = {200, 40, 50, 24}},
    moghouse   = {bg = {40, 26, 16, 210}, border = {235, 220, 180, 255, 2}, cells = {240, 210, 160, 22}},
    crystal    = {bg = {170, 220, 235, 60}, border = {235, 250, 255, 200, 1}, cells = {255, 255, 255, 30}},
    fire       = {bg = {36, 8, 4, 205}, border = {240, 90, 40, 255, 2}, cells = {255, 120, 80, 24}},
    ice        = {bg = {10, 26, 40, 200}, border = {170, 230, 255, 255, 2}, cells = {190, 235, 255, 26}},
    wind       = {bg = {6, 30, 16, 200}, border = {90, 220, 120, 255, 2}, cells = {120, 240, 150, 24}},
    earth      = {bg = {34, 24, 6, 205}, border = {220, 160, 50, 255, 2}, cells = {240, 190, 90, 24}},
    lightning  = {bg = {24, 8, 40, 205}, border = {190, 120, 255, 255, 2}, cells = {200, 150, 255, 24}},
    water      = {bg = {4, 12, 40, 205}, border = {50, 120, 240, 255, 2}, cells = {90, 150, 255, 24}},
    light      = {bg = {40, 36, 24, 190}, border = {255, 245, 200, 255, 2}, cells = {255, 250, 220, 26}},
    dark       = {bg = {8, 4, 14, 220}, border = {120, 70, 170, 255, 2}, cells = {140, 90, 190, 20}},
    moogle     = {bg = {40, 34, 40, 200}, border = {230, 50, 70, 255, 2}, cells = {255, 170, 200, 26}},
    chocobo    = {bg = {44, 36, 6, 205}, border = {250, 210, 60, 255, 2}, cells = {255, 225, 110, 24}},
    mythril    = {bg = {28, 32, 38, 200}, border = {200, 210, 225, 255, 2}, cells = {220, 230, 245, 22}},
    tonberry   = {bg = {14, 30, 20, 205}, border = {255, 150, 40, 255, 2}, cells = {120, 200, 140, 24}},
}
local theme_names = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok', 'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse', 'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo', 'mythril', 'tonberry'}

local defaults = {
    x = 500, y = 400,
    size = 22,                  -- height of one box in pixels; text, icons, padding and borders scale with it
    theme = 'slate',
    pad = 4, gap = 3,
    bg = {red = 16, green = 18, blue = 24, alpha = 190},
    border = {on = true, width = 2, red = 150, green = 160, blue = 180, alpha = 255},
    cells = {on = true, red = 255, green = 255, blue = 255, alpha = 14},
    boxes = {style = 'status', width = 1, alpha = 200},    -- box borders: off | on | status
    bar = 'full',               -- full | thin | off
    bar_alpha = 70,
    numbers = 'both',           -- both | used | free
    warn = 10,                  -- this many free slots or fewer = orange
    font = 'Consolas',
    icons = true,
    box_names = true,           -- the bags' names beside their icons (a wardrobe's number stays)
    fill_colors = true,         -- green, orange and red by how full a bag is (off: one plain color)
    btn_frames = true,          -- the bag window's buttons have a background and a border
    bare = false,               -- no background, borders, boxes or padding: just the icons and numbers, on any theme
    gil = true,
    gil_delta = true,
    total = false,              -- the "Carried" box
    pulse = true,
    combine_wardrobes = false,
    hide_locked = true,
    autohide = false,           -- only show while a bag is nearly full
    others = false,             -- the strip with your other characters' inventory space
    others_show = 'free',       -- free | used
    anon = false,               -- show made-up names for characters (for videos and screenshots)
    wardrobes = false,          -- the bag window also shows a "Wardrobes" tab (view, move, drop, toss junk)
    item_tips = true,           -- hovering an item in the bag window shows its description
    hover = {on = true, x = -1, y = -1, scale = 1},  -- the game's item menu: who has the item under its cursor (-1 = above the panel)
    game_order = true,          -- the bag window lists items like the game's Auto sort (else as the owner tracked them)
    sort_at_auto = true,        -- the game's sort choices cursor was left on Auto (Sort from the bag window starts there)
    move_fx = 'combo',          -- the effect when an item is moved from the bag window: combo (whoosh, fly, warp), whoosh, warp, fly or off
    fx_v = 0,                   -- (settings version for the move effect)
    autotoss = false,           -- junk that arrives is dropped by itself (never protected or Rare/Ex items)
    autotoss_all = false,       -- ...from every carried bag (satchel, sack, case, wardrobes too), not just the inventory
    share_lists = false,        -- the junk and protect lists are the same on all your characters
    lists_stamp = 0,            -- when this character's lists last changed (the newest copy wins)
    menu = {x = -1, y = -1, scale = 1},     -- where the right-click menu was left (-1 = beside the panel) and its size
    peerwin = {x = -1, y = -1, scale = 1},  -- the window showing another character's bag: where it was left, its size
    junk = {},                  -- item ids "Toss junk" drops
    sell = {},                  -- item ids sold to a shop NPC as they come out of coffers (the Sell list)
    sell_open = false,          -- ...and whenever you open a shop, from the bags you carry
    open_watch = {},            -- item ids that stop opening when they come out
    open_auto = {},             -- item ids opened by themselves when they arrive (with that option on)
    protect = {},               -- item ids never dropped from the bag window
    alert = {mode = 'both', bags = 'inventory', at = 'full'},   -- mode off|chat|sound|both, bags inventory|carried|all, at full|warn
    bags = {inventory = true},
    collapsed = {},             -- box key -> true when folded into a strip
    currencies = {},            -- currency names, in the order shown
    cur_boxes = {},             -- currency name -> {x, y, size}: shown in its own box, away from the panel
    curwin = {x = -1, y = -1},  -- where the all-currencies window was left (-1 = beside the panel)
    cur_hide_zero = true,       -- the all-currencies window leaves out the ones at 0
    share_cur = false,          -- the same currencies (under Gil and own boxes, where and how big) on all your characters
    cur_stamp = 0,              -- when this character's currency choices last changed (the newest copy wins)
    locked = false,
    visible = true,
    hide_on_zone = true,
    hide_on_cutscene = true,
    shop_menus = {},            -- NPCs with a menu before their shop: name -> the answers that open it, as you gave them ("1,0;2,0")
    itembox = nil,              -- the Item Box (itembox.lua makes and checks its own settings)
    slip_bag = 'sack',          -- where Storage Slips go when a store job ends: sack, satchel, case, inventory, safe, safe2, storage, locker, or off (left where they are)
    synced = 0,
}
for _, b in ipairs(BAGS) do if defaults.bags[b.key] == nil then defaults.bags[b.key] = false end end

local st = nil              -- this character's settings
local me = nil              -- this character's name

local function copy(t)
    local o = {}
    for k, v in pairs(t) do o[k] = type(v) == 'table' and copy(v) or v end
    return o
end
local function overlay(base, over)
    for k, v in pairs(over) do
        if type(v) == 'table' and type(base[k]) == 'table' then overlay(base[k], v)
        elseif type(v) == type(base[k]) then base[k] = v end
    end
    return base
end
local function ser(v, ind)
    if type(v) == 'table' then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b)
            if type(a) == type(b) then return a < b end
            return type(a) == 'number'
        end)
        local out = {'{\n'}
        for _, k in ipairs(keys) do
            local kk = type(k) == 'number' and ('[' .. k .. ']') or ('[%q]'):format(k)
            out[#out + 1] = ind .. '    ' .. kk .. ' = ' .. ser(v[k], ind .. '    ') .. ',\n'
        end
        out[#out + 1] = ind .. '}'
        return table.concat(out)
    elseif type(v) == 'string' then
        return ('%q'):format(v)
    end
    return tostring(v)
end

local function save()
    if not st or not me then return end
    local file, tmp = DATA .. me .. '.lua', DATA .. me .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then return end
    f:write('return ' .. ser(st, '') .. '\n')
    f:close()
    os.remove(file)
    os.rename(tmp, file)
end

local function pick(v, ...)
    for _, ok in ipairs({...}) do if v == ok then return v end end
    return (...)
end
local function sanitize()
    if not themes[st.theme] then st.theme = 'slate' end
    st.boxes.style = pick(st.boxes.style, 'status', 'on', 'off')
    st.bar = pick(st.bar, 'full', 'thin', 'off')
    st.numbers = pick(st.numbers, 'both', 'used', 'free')
    st.alert.mode = pick(st.alert.mode, 'both', 'chat', 'sound', 'off')
    st.alert.bags = pick(st.alert.bags, 'inventory', 'carried', 'all')
    st.alert.at = pick(st.alert.at, 'full', 'warn')
    st.others_show = pick(st.others_show, 'free', 'used')
    st.menu.scale = math.max(0.6, math.min(1.8, tonumber(st.menu.scale) or 1))
    st.peerwin.scale = math.max(0.6, math.min(1.8, tonumber(st.peerwin.scale) or 1))
    st.size = math.max(14, math.min(60, st.size))
    st.itembox = require('itembox').clean(st.itembox)
    if st.fx_v ~= 2 then st.move_fx, st.fx_v = 'combo', 2 end   -- (1.30: the combined effect becomes the default once)
    if st.move_fx ~= 'combo' and st.move_fx ~= 'whoosh' and st.move_fx ~= 'warp' and st.move_fx ~= 'fly' and st.move_fx ~= 'off' then st.move_fx = 'combo' end
    for _, b in pairs(st.cur_boxes) do b.size = math.max(14, math.min(60, tonumber(b.size) or st.size)) end
end

-- settings loaded from a file: the plain values go over the defaults; the open-ended lists are taken whole
local function from_file(t)
    local s = overlay(copy(defaults), t)
    s.collapsed = {}
    -- (boxes folded by a click in 1.1 - 1.5.0 open again: folding was taken out)
    s.currencies = {}
    if type(t.currencies) == 'table' then for _, l in ipairs(t.currencies) do if type(l) == 'string' then s.currencies[#s.currencies + 1] = l end end end
    s.cur_boxes = {}
    if type(t.cur_boxes) == 'table' then
        for l, b in pairs(t.cur_boxes) do
            if type(l) == 'string' and type(b) == 'table' then
                s.cur_boxes[l] = {x = tonumber(b.x) or 300, y = tonumber(b.y) or 300, size = tonumber(b.size) or s.size}
            end
        end
    end
    for k, v in pairs(type(t.shop_menus) == 'table' and t.shop_menus or {}) do
        if type(k) == 'string' and type(v) == 'string' and v:match('^[%d,;]+$') then s.shop_menus[k] = v end
    end
    s.itembox = t.itembox                            -- (checked in sanitize)
    for _, k in ipairs({'junk', 'protect', 'sell', 'open_watch', 'open_auto'}) do   -- item id lists
        s[k] = {}
        if type(t[k]) == 'table' then for _, id in ipairs(t[k]) do if tonumber(id) then s[k][#s[k] + 1] = tonumber(id) end end end
    end
    return s
end

-- first time only: take this character's place and bag choices from the stock InvSpace
local function import_stock()
    local f = io.open(PATH .. '../InvSpace/data/settings.xml', 'r')
    if not f then return end
    local xml = f:read('*a'); f:close()
    local sec = xml:match('<' .. me:lower() .. '>(.-)</' .. me:lower() .. '>') or xml:match('<global>(.-)</global>')
    if not sec then return end
    local x, y = sec:match('<pos>.-<x>(%-?%d+)</x>.-<y>(%-?%d+)</y>')
    if x and y then st.x, st.y = tonumber(x), tonumber(y) end
    local size = sec:match('<text>.-<size>(%d+)</size>')
    if size then st.size = math.floor(tonumber(size) * 2.2 + 0.5) end
    local old = {Inventory = 'inventory', Satchel = 'satchel', Sack = 'sack', Case = 'case',
        Wardrobe = 'wardrobe', Wardrobe2 = 'wardrobe2', Wardrobe3 = 'wardrobe3', Wardrobe4 = 'wardrobe4',
        Safe = 'safe', Safe2 = 'safe2', Storage = 'storage', Locker = 'locker', Temporary = 'temporary'}
    for name, key in pairs(old) do
        local v = sec:match('<Show' .. name .. '>(%a+)</Show' .. name .. '>')
        if v then st.bags[key] = v == 'true' end
    end
    local g = sec:match('<ShowGil>(%a+)</ShowGil>')
    if g then st.gil = g == 'true' end
end

local function load_settings()
    local fn = loadfile(DATA .. me .. '.lua')
    local t = nil
    if fn then
        local ok, r = pcall(fn)
        if ok and type(r) == 'table' then t = r end
    end
    if t then st = from_file(t) else st = copy(defaults); import_stock() end
    sanitize()
end

-- //isp sync: one character's settings (position included) copied to the others. Each character still keeps
-- its own file; data/_sync.lua only says whose file to copy and when, and is written by the character that
-- typed the command. A character that wasn't loaded at the time picks the copy up when it next loads.
local SYNC_PATH = DATA .. '_sync.lua'
local function read_table(path)
    local fn = loadfile(path)
    if not fn then return nil end
    local ok, t = pcall(fn)
    return ok and type(t) == 'table' and t or nil
end
local function adopt(from, stamp)
    if not st or not me or from == me or (st.synced or 0) >= stamp then return false end
    local t = read_table(DATA .. from .. '.lua')
    if not t then return false end
    st = from_file(t)
    sanitize()
    st.synced = stamp
    save()
    return true
end
local function adopt_pending()
    local s = read_table(SYNC_PATH)
    if s and type(s.from) == 'string' and type(s.t) == 'number' then return adopt(s.from, s.t) end
    return false
end

local function step_theme(cur, dir)              -- 'next' / 'prev' through the list
    local at = 1
    for i, n in ipairs(theme_names) do if n == cur then at = i end end
    return theme_names[(at - 1 + dir) % #theme_names + 1]
end

local function apply_theme(name)
    local t = themes[name]
    if not t then return false end
    st.theme = name
    st.bg.red, st.bg.green, st.bg.blue, st.bg.alpha = t.bg[1], t.bg[2], t.bg[3], t.bg[4]
    st.border.on = t.border and true or false
    if t.border then
        st.border.red, st.border.green, st.border.blue, st.border.alpha, st.border.width =
            t.border[1], t.border[2], t.border[3], t.border[4], t.border[5]
    end
    st.cells.on = t.cells and true or false
    if t.cells then
        st.cells.red, st.cells.green, st.cells.blue, st.cells.alpha = t.cells[1], t.cells[2], t.cells[3], t.cells[4]
    end
    return true
end

----------------------------------------------------------------------------- data
local demo = false
local demo_bags = {
    inventory = {count = 77, max = 80}, satchel = {count = 31, max = 80}, sack = {count = 80, max = 80},
    case = {count = 12, max = 80}, wardrobe = {count = 80, max = 80}, wardrobe2 = {count = 74, max = 80},
    wardrobe3 = {count = 66, max = 80}, wardrobe4 = {count = 52, max = 80}, wardrobe5 = {count = 80, max = 80},
    wardrobe6 = {count = 41, max = 80}, wardrobe7 = {count = 9, max = 80}, wardrobe8 = {count = 0, max = 80},
    safe = {count = 120, max = 150}, safe2 = {count = 80, max = 80}, storage = {count = 40, max = 80},
    locker = {count = 63, max = 80}, temporary = {count = 2, max = 80},
}

----------------------------------------------------------------------------- currency help text
-- Hover over a currency for the game's own help text from its Currencies menus. It is read from your game
-- files (ROM/165/75.DAT, the English menu help), never shipped with the addon. Each currency's line in that
-- file, counted from the line that opens the Currencies menu; if an update moves the lines, that opening
-- line is looked for and everything moves with it.
local HELP_FILE, HELP_ANCHOR, HELP_ANCHOR_TEXT = 'ROM/165/75.DAT', 720, 'Displays the currencies'
local HELP_LINE = {
    ["Conquest Points (San d'Oria)"] = 722, ["Conquest Points (Bastok)"] = 723, ["Conquest Points (Windurst)"] = 724,
    ["Beastman Seals"] = 725, ["Kindred Seals"] = 726, ["Kindred Crests"] = 727, ["High Kindred Crests"] = 728,
    ["Sacred Kindred Crests"] = 729, ["Ancient Beastcoins"] = 730, ["Valor Points"] = 731, ["Scylds"] = 732,
    ["Guild Points (Fishing)"] = 733, ["Guild Points (Woodworking)"] = 734, ["Guild Points (Smithing)"] = 735,
    ["Guild Points (Goldsmithing)"] = 736, ["Guild Points (Weaving)"] = 737, ["Guild Points (Leathercraft)"] = 738,
    ["Guild Points (Bonecraft)"] = 739, ["Guild Points (Alchemy)"] = 740, ["Guild Points (Cooking)"] = 741,
    ["Cinders"] = 742, ["Synergy Fewell (Fire)"] = 743, ["Synergy Fewell (Ice)"] = 744,
    ["Synergy Fewell (Wind)"] = 745, ["Synergy Fewell (Earth)"] = 746, ["Synergy Fewell (Lightning)"] = 747,
    ["Synergy Fewell (Water)"] = 748, ["Synergy Fewell (Light)"] = 749, ["Synergy Fewell (Dark)"] = 750,
    ["Ballista Points"] = 751, ["Fellow Points"] = 752, ["Chocobucks (San d'Oria)"] = 753,
    ["Chocobucks (Bastok)"] = 754, ["Chocobucks (Windurst)"] = 755, ["Daily Tally"] = 809, ["Research Marks"] = 756,
    ["Wizened Tunnel Worms"] = 757, ["Wizened Morion Worms"] = 758, ["Wizened Phantom Worms"] = 759,
    ["Moblin Marbles"] = 760, ["Infamy"] = 761, ["Prestige"] = 762, ["Legion Points"] = 763,
    ["Sparks of Eminence"] = 764, ["Shining Stars"] = 765, ["Imperial Standing"] = 766,
    ["Assault Points (Leujaoam Sanctum)"] = 767, ["Assault Points (M.J.T.G.)"] = 768,
    ["Assault Points (Lebros Cavern)"] = 769, ["Assault Points (Periqia)"] = 770,
    ["Assault Points (Ilrusi Atoll)"] = 771, ["Nyzul Tokens"] = 772, ["Zeni"] = 773, ["Jettons"] = 774,
    ["Therion Ichor"] = 775, ["Allied Notes"] = 776, ["A.M.A.N. Vouchers Stored"] = 810, ["Login Points"] = 1000,
    ["Cruor"] = 783, ["Resistance Credits"] = 784, ["Dominion Notes"] = 785, ["5th Echelon Battle Trophies"] = 786,
    ["4th Echelon Battle Trophies"] = 787, ["3rd Echelon Battle Trophies"] = 788,
    ["2nd Echelon Battle Trophies"] = 789, ["1st Echelon Battle Trophies"] = 790, ["Cave Conservation Points"] = 791,
    ["Imperial Army ID Tags"] = 793, ["Op Credits"] = 794, ["Traverser Stones"] = 796, ["Voidstones"] = 797,
    ["Kupofried's Corundums"] = 798, ["Moblin Pheromone Sacks"] = 792, ["Rems Tale Chapter 1"] = 970,
    ["Rems Tale Chapter 2"] = 971, ["Rems Tale Chapter 3"] = 972, ["Rems Tale Chapter 4"] = 973,
    ["Rems Tale Chapter 5"] = 974, ["Rems Tale Chapter 6"] = 975, ["Rems Tale Chapter 7"] = 976,
    ["Rems Tale Chapter 8"] = 977, ["Rems Tale Chapter 9"] = 978, ["Rems Tale Chapter 10"] = 979,
    ["Reclamation Marks"] = 980, ["Unity Accolades"] = 893, ["Fire Crystals"] = 1001, ["Ice Crystals"] = 1002,
    ["Wind Crystals"] = 1003, ["Earth Crystals"] = 1004, ["Lightning Crystals"] = 1005, ["Water Crystals"] = 1006,
    ["Light Crystals"] = 1007, ["Dark Crystals"] = 1008, ["Deeds"] = 1012, ["Bayld"] = 777, ["Kinetic Units"] = 778,
    ["Coalition Imprimaturs"] = 795, ["Mystical Canteens"] = 1040, ["Obsidian Fragments"] = 779,
    ["Lebondopt Wings Stored"] = 780, ["Pulchridopt Wings Stored"] = 781, ["Mweya Plasm Corpuscles"] = 782,
    ["Ghastly Stones Stored"] = 839, ["Ghastly Stones +1 Stored"] = 840, ["Ghastly Stones +2 Stored"] = 841,
    ["Verdigris Stones Stored"] = 842, ["Verdigris Stones +1 Stored"] = 843, ["Verdigris Stones +2 Stored"] = 844,
    ["Wailing Stones Stored"] = 845, ["Wailing Stones +1 Stored"] = 846, ["Wailing Stones +2 Stored"] = 847,
    ["Snowslit Stones Stored"] = 848, ["Snowslit Stones +1 Stored"] = 849, ["Snowslit Stones +2 Stored"] = 850,
    ["Snowtip Stones Stored"] = 851, ["Snowtip Stones +1 Stored"] = 852, ["Snowtip Stones +2 Stored"] = 853,
    ["Snowdim Stones Stored"] = 854, ["Snowdim Stones +1 Stored"] = 855, ["Snowdim Stones +2 Stored"] = 856,
    ["Snoworb Stones Stored"] = 857, ["Snoworb Stones +1 Stored"] = 858, ["Snoworb Stones +2 Stored"] = 859,
    ["Leafslit Stones Stored"] = 860, ["Leafslit Stones +1 Stored"] = 861, ["Leafslit Stones +2 Stored"] = 862,
    ["Leaftip Stones Stored"] = 863, ["Leaftip Stones +1 Stored"] = 864, ["Leaftip Stones +2 Stored"] = 865,
    ["Leafdim Stones Stored"] = 866, ["Leafdim Stones +1 Stored"] = 867, ["Leafdim Stones +2 Stored"] = 868,
    ["Leaforb Stones Stored"] = 869, ["Leaforb Stones +1 Stored"] = 870, ["Leaforb Stones +2 Stored"] = 871,
    ["Duskslit Stones Stored"] = 872, ["Duskslit Stones +1 Stored"] = 873, ["Duskslit Stones +2 Stored"] = 874,
    ["Dusktip Stones Stored"] = 875, ["Dusktip Stones +1 Stored"] = 876, ["Dusktip Stones +2 Stored"] = 877,
    ["Duskdim Stones Stored"] = 878, ["Duskdim Stones +1 Stored"] = 879, ["Duskdim Stones +2 Stored"] = 880,
    ["Duskorb Stones Stored"] = 881, ["Duskorb Stones +1 Stored"] = 882, ["Duskorb Stones +2 Stored"] = 883,
    ["Pellucid Stones Stored"] = 981, ["Fern Stones Stored"] = 982, ["Taupe Stones Stored"] = 983,
    ["Mellidopt Wings Stored"] = 923, ["Escha Beads"] = 941, ["Escha Silt"] = 940, ["Potpourri"] = 984,
    ["Hallmarks"] = 1009, ["Total Hallmarks"] = 1010, ["Badges of Gallantry"] = 1011, ["Crafter Points"] = 1013,
    ["Fire Crystals Set"] = 1014, ["Ice Crystals Set"] = 1015, ["Wind Crystals Set"] = 1016,
    ["Earth Crystals Set"] = 1017, ["Lightning Crystals Set"] = 1018, ["Water Crystals Set"] = 1019,
    ["Light Crystals Set"] = 1020, ["Dark Crystals Set"] = 1021, ["MC-S-SR01s Set"] = 1022,
    ["MC-S-SR02s Set"] = 1023, ["MC-S-SR03s Set"] = 1024, ["Liquefaction Spheres Set"] = 1025,
    ["Induration Spheres Set"] = 1026, ["Detonation Spheres Set"] = 1027, ["Scission Spheres Set"] = 1028,
    ["Impaction Spheres Set"] = 1029, ["Reverberation Spheres Set"] = 1030, ["Transfixion Spheres Set"] = 1031,
    ["Compression Spheres Set"] = 1032, ["Fusion Spheres Set"] = 1033, ["Distortion Spheres Set"] = 1034,
    ["Fragmentation Spheres Set"] = 1035, ["Gravitation Spheres Set"] = 1036, ["Light Spheres Set"] = 1037,
    ["Darkness Spheres Set"] = 1038, ["Silver A.M.A.N. Vouchers Stored"] = 1039, ["Domain Points"] = 1041,
    ["Domain Points Earned Today"] = 1042, ["Mog Segments"] = 1087, ["Gallimaufry"] = 1086,
    ["Imperial Standing Accolades"] = 1093, ["Temenos Units"] = 1094, ["Apollyon Units"] = 1095,
}
local help_text = nil       -- currency name -> help text, once read; false = not to be had
local function read_help()
    help_text = false
    local base = windower.ffxi_path
    if not base then return end
    if not base:match('[/\\]$') then base = base .. '/' end
    local f = io.open(base .. HELP_FILE, 'rb')
    if not f then return end
    local d = f:read('*a'); f:close()
    if #d < 0x40 or d:sub(1, 5) ~= 'd_msg' then return end
    local function u32(at, xor)                   -- little-endian; the table and text are stored inverted
        local a, b, c, e = d:byte(at + 1, at + 4)
        if not e then return nil end
        if xor then a, b, c, e = 255 - a, 255 - b, 255 - c, 255 - e end
        return a + b * 256 + c * 65536 + e * 16777216
    end
    local hdr, toc = u32(0x18), u32(0x1C)
    local count = u32(0x28)
    if not hdr or not toc or not count then return end
    local function line(i)
        if i < 0 or i >= count then return nil end
        local off = u32(0x40 + i * 8, true)
        if not off then return nil end
        local e = hdr + toc + off
        local n = u32(e, true)
        if n ~= 1 then return nil end
        local so = u32(e + 4, true)
        if not so then return nil end
        local at, out = e + so + 28 + 1, {}
        while at <= #d do
            local ch = 255 - d:byte(at)
            if ch == 0 then break end
            out[#out + 1] = string.char(ch)
            at = at + 1
        end
        return table.concat(out)
    end
    local shift = 0
    local a = line(HELP_ANCHOR)
    if not (a and a:sub(1, #HELP_ANCHOR_TEXT) == HELP_ANCHOR_TEXT) then
        shift = nil
        for i = 0, count - 1 do
            local t = line(i)
            if t and t:sub(1, #HELP_ANCHOR_TEXT) == HELP_ANCHOR_TEXT then shift = i - HELP_ANCHOR; break end
        end
        if not shift then return end
    end
    help_text = {}
    for l, i in pairs(HELP_LINE) do
        local t = line(i + shift)
        if t and t ~= '' then
            t = t:gsub('\129\70', ': '):gsub('[\128-\255]', ''):gsub('%s+', ' ')
            help_text[l] = t
        end
    end
end
local function cur_help(l)
    if help_text == nil then pcall(read_help) end
    return help_text and help_text[l] or nil
end
local function wrap(text, width)
    local lines, cur = {}, ''
    for word in text:gmatch('%S+') do
        if cur ~= '' and #cur + 1 + #word > width then lines[#lines + 1] = cur; cur = word
        else cur = cur == '' and word or (cur .. ' ' .. word) end
    end
    if cur ~= '' then lines[#lines + 1] = cur end
    return lines
end
local demo_gil = 12345678
local demo_cur = {['Sparks of Eminence'] = 97450, ['Unity Accolades'] = 41200, ['Bayld'] = 1862340}

local cur_values = {}       -- currency name -> amount, from the last currency menu data

local function comma(n)
    local s = tostring(math.floor(math.abs(n)))
    s = s:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return (n < 0 and '-' or '') .. s
end

local function read_info()
    return demo and demo_bags or windower.ffxi.get_bag_info() or {}
end
local function unlocked(key, d)
    local max = d and d.max or 0
    return max > 0 and not (is_wardrobe(key) and d.enabled == false)
end

-- Your gil. Asking for it used to mean reading every item in every bag, twice a second in every game window. Now only the gil is
-- asked for; if this Windower can't do that, the game's own message about it is used (GIL.heard), and the bags are read once a minute
-- to be sure.
GIL = {now = nil, at = -99, alone = nil}
function GIL.read()
    if GIL.alone ~= false then
        local ok, g = pcall(windower.ffxi.get_items, 'gil')
        if ok and type(g) == 'number' then GIL.alone, GIL.now = true, g; return g end
        if not GIL.alone then GIL.alone = false end
    end
    local t = os.clock()
    if t - GIL.at >= ((GIL.now or 0) > 0 and 60 or 3) then
        GIL.at = t
        GIL.now = (windower.ffxi.get_items() or {}).gil or GIL.now
    end
    return GIL.now or 0
end
function GIL.heard(id, d)                        -- 0x01E, 0x020: how many of something are in a place now; gil is place 0 of the inventory
    local bag, slot
    if id == 0x01E then bag, slot = d:byte(9), d:byte(10) elseif id == 0x020 then bag, slot = d:byte(15), d:byte(16) end
    if bag == 0 and slot == 0 then local a, b, c, e = d:byte(5, 8); GIL.now = a + b * 256 + c * 65536 + e * 16777216 end
end

-- the boxes to show right now, top to bottom
local function current_rows(info)
    local rows = {}
    local wc, wm, any_w = 0, 0, false
    for _, b in ipairs(BAGS) do
        local d = info[b.key]
        local count, max = d and d.count or 0, d and d.max or 0
        local show = unlocked(b.key, d) or not st.hide_locked
        if st.combine_wardrobes and is_wardrobe(b.key) then
            if show and st.bags[b.key] then wc, wm, any_w = wc + count, wm + max, true end
            if b.key == 'wardrobe8' and any_w then
                rows[#rows + 1] = {key = 'wardrobes', label = 'Wardrobes', icon = 'wardrobe', count = wc, max = wm, bag = true}
            end
        elseif st.bags[b.key] and show then
            local icon = is_wardrobe(b.key) and 'wardrobe' or (b.key == 'safe2' and 'safe' or b.key)
            rows[#rows + 1] = {key = b.key, label = b.label, icon = icon, count = count, max = max, bag = true}
        end
    end
    if st.total then
        local c, m = 0, 0
        for key in pairs(CARRIED) do
            local d = info[key]
            if unlocked(key, d) then c, m = c + (d.count or 0), m + d.max end
        end
        rows[#rows + 1] = {key = 'total', label = 'Carried', icon = 'total', count = c, max = m, bag = true}
    end
    if st.gil then
        local g = demo and demo_gil or GIL.read()
        rows[#rows + 1] = {key = 'gil', label = 'Gil', icon = 'gil', gil = g}
    end
    for _, l in ipairs(st.currencies) do
        local own = norm(cur_short(l))
        local icon = windower.file_exists(ICONS .. own .. '.png') and own or 'currency'
        local v = demo and (demo_cur[l] or 1234) or cur_values[l]
        rows[#rows + 1] = {key = 'cur:' .. l, label = cur_short(l), icon = icon, cur = l, value = v, cap = CAPS[l]}
    end
    return rows
end

-- the currencies shown in boxes of their own, anywhere on the screen (sorted, so they keep their order)
local function own_rows()
    local list = {}
    for l, b in pairs(st.cur_boxes) do list[#list + 1] = l end
    table.sort(list)
    local out = {}
    for _, l in ipairs(list) do
        local own = norm(cur_short(l))
        local icon = windower.file_exists(ICONS .. own .. '.png') and own or 'currency'
        local v = demo and (demo_cur[l] or 1234) or cur_values[l]
        out[#out + 1] = {key = 'own:' .. l, label = cur_short(l), icon = icon, cur = l, value = v, cap = CAPS[l], box = st.cur_boxes[l]}
    end
    return out
end

local function status_col(r)
    if r.gil then return GOLD end
    if not st.fill_colors then return r.cur and TEAL or r.max == 0 and GREY or PLAIN end
    if r.cur then
        if r.cap and r.value then
            if r.value >= r.cap then return RED elseif r.value >= r.cap * 0.9 then return ORANGE end
        end
        return TEAL
    end
    if r.max == 0 then return GREY end
    local free = r.max - r.count
    if free <= 0 then return RED elseif free <= st.warn then return ORANGE end
    return GREEN
end
local function fill_ratio(r)
    if r.bag and r.max > 0 then return math.min(1, r.count / r.max) end
    if r.cur and r.cap and r.value then return math.min(1, r.value / r.cap) end
    return 0
end

----------------------------------------------------------------------------- alerts (each character only ever alerts about its own bags)
local alert_state = {}      -- bag key -> was it at the alert level last time; nil = not known yet (just loaded or zoned)
local alert_hush = 0        -- no full-bag alert until then: this character is moving things for the bag window

local function check_alerts(info)
    if demo or st.alert.mode == 'off' then return end
    for _, b in ipairs(BAGS) do
        local key, d = b.key, info[b.key]
        local watched = st.alert.bags == 'all' or (st.alert.bags == 'carried' and CARRIED[key]) or key == 'inventory'
        if watched and unlocked(key, d) then
            local free = d.max - (d.count or 0)
            local hit = free <= 0 or (st.alert.at == 'warn' and free <= st.warn)
            if hit and alert_state[key] == false and os.clock() >= alert_hush then
                local what = free <= 0 and ('is full (%d/%d)'):format(d.count, d.max)
                    or ('is nearly full (%d/%d, %d free)'):format(d.count, d.max, free)
                if st.alert.mode ~= 'sound' then windower.add_to_chat(167, '[InvSpacePlus] ' .. b.label .. ' ' .. what .. '.') end
                if st.alert.mode ~= 'chat' and windower.file_exists(SOUND) then windower.play_sound(SOUND) end
            end
            alert_state[key] = hit
        end
    end
end

----------------------------------------------------------------------------- currency requests
local last_request = 0
local function request_currencies(force, all)
    if not st or demo then return end
    if not all and #st.currencies == 0 and next(st.cur_boxes) == nil then return end
    if not windower.ffxi.get_info().logged_in then return end
    local now = os.clock()
    if not force and now - last_request < 10 then return end
    last_request = now
    cur_index()
    local need = {}
    for _, l in ipairs(st.currencies) do if CUR_PKT[l] then need[CUR_PKT[l]] = true end end
    for l in pairs(st.cur_boxes) do if CUR_PKT[l] then need[CUR_PKT[l]] = true end end
    if all then need[0x113], need[0x118] = true, true end
    for id in pairs(need) do packets.inject(packets.new('outgoing', REQUEST[id])) end
end

local function take_currency_packet(id, data)
    cur_index()
    local ok, p = pcall(packets.parse, 'incoming', data)
    if not ok or not p then return end
    for _, l in ipairs(CUR_LABELS) do
        if CUR_PKT[l] == id and type(p[l]) == 'number' then cur_values[l] = p[l] end
    end
end

----------------------------------------------------------------------------- ui objects
local ui = nil
local rows = {}             -- what the boxes show, same order as ui.rows
local orows = {}            -- the currencies in boxes of their own, same order as ui.own
local own_w = {}            -- measured width of each of those boxes
local signature = ''        -- which boxes exist; a change means rebuild
local snapshot = ''         -- what they last showed; no change means nothing to redraw
local own_signature = ''    -- which currencies have boxes of their own
local zoning, cutscene = false, false
local geo = {}
local fit_w = nil           -- inner width that fits the widest text, worked out once the text is drawn
local align_frames = 0      -- text is placed by its measured size, which shows up a frame after a change
local last_gil, gil_delta, gil_t = nil, 0, nil
local warn_any = false      -- is any bag box orange or red (auto-hide shows the panel then)

-- other characters' inventory, heard over IPC: name -> {count, max, t}
local peers = {}
local peer_list = {}        -- what the strip shows, sorted by name
local peer_w = {}           -- measured width of each strip box
local last_sent, last_sent_t = nil, 0
local DEMO_PEERS = {        -- made-up names for demo mode and screenshots
    {name = 'Aldric', count = 80, max = 80}, {name = 'Brienne', count = 71, max = 80},
    {name = 'Cairn', count = 33, max = 80}, {name = 'Dovra', count = 12, max = 80}, {name = 'Eshe', count = 78, max = 80},
}
-- two letters of each name; three where two letters would be the same for two characters
-- //isp anon: every character name shown is swapped for a made-up one (the same one all session);
-- the real names are still used between the game windows
local ANON = {'Aldric', 'Brienne', 'Cairn', 'Dovra', 'Eshe', 'Faro', 'Gwyn', 'Halden', 'Ilse', 'Joren', 'Kesh', 'Lunet'}
local anon_map, anon_n = {}, 0
local function shown_name(name)
    if not name or not st or not st.anon then return name end
    if not anon_map[name] then
        anon_n = anon_n + 1
        anon_map[name] = ANON[(anon_n - 1) % #ANON + 1] .. (anon_n > #ANON and tostring(math.floor((anon_n - 1) / #ANON) + 1) or '')
    end
    return anon_map[name]
end
local function short_names(list)
    local count = {}
    for _, p in ipairs(list) do p.disp = shown_name(p.name) end
    for _, p in ipairs(list) do local s2 = p.disp:sub(1, 2):lower(); count[s2] = (count[s2] or 0) + 1 end
    for _, p in ipairs(list) do
        local n = count[p.disp:sub(1, 2):lower()] > 1 and 3 or 2
        p.short = p.disp:sub(1, 1):upper() .. p.disp:sub(2, n):lower()
    end
end
local press, drag = nil, nil
local menu = {open = false}  -- the right-click menu
pv_box = require('itembox')  -- the Item Box: items you choose, in a box of their own

local function shown()
    return ui ~= nil and st.visible and not zoning and not cutscene
        and (not st.autohide or demo or warn_any or drag ~= nil or menu.open)
end

-- Windower works through text/picture changes a few frames behind when a lot happen at once, so a
-- window that has to stay invisible is made invisible from the start: while VEILING, new pieces are
-- created fully transparent and the look they should have is kept in VREC until the window is shown.
local VEILING = false
local VREC = setmetatable({}, {__mode = 'k'})
local function rect(r, g, b, a)
    local o = images.new({color = {alpha = VEILING and 0 or (a or 255), red = r or 255, green = g or 255, blue = b or 255},
        pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false})
    o:hide()
    if VEILING then VREC[o] = {alpha = a or 255} end
    return o
end
local function picture()
    local o = images.new({color = {alpha = VEILING and 0 or 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = 0, y = 0}, size = {width = 32, height = 32}, draggable = false})
    o:hide()
    if VEILING then VREC[o] = {alpha = 255} end
    return o
end
local function label()
    local o = texts.new('', {
        pos = {x = 0, y = 0},
        text = {font = st.font, size = 10, alpha = VEILING and 0 or 255, red = 235, green = 235, blue = 235,
            stroke = {width = 1, alpha = VEILING and 0 or 200, red = 0, green = 0, blue = 0}},
        bg = {visible = false, alpha = 0},
        flags = {draggable = false, bold = true},
        padding = 0,
    })
    o:hide()
    if VEILING then VREC[o] = {alpha = 255, stroke_alpha = 200} end
    return o
end

local ui_gen = 0             -- goes up whenever text is made (newer text draws over older)
local function destroy()
    if not ui then return end
    for _, o in ipairs(ui.all) do o:destroy() end
    for _, o in ipairs(ui.own_all or {}) do o:destroy() end
    ui = nil
end

-- the currencies in boxes of their own are made apart from the panel, so adding or taking one away
-- doesn't make the whole panel again (new text takes Windower a moment to draw)
local function build_own()
    ui_gen = ui_gen + 1
    for _, o in ipairs(ui.own_all or {}) do o:destroy() end
    ui.own_all, ui.own = {}, {}
    local function keep(o) ui.own_all[#ui.own_all + 1] = o; return o end
    for i, d in ipairs(orows) do
        local r = {edge = {}}
        r.bg = keep(rect())
        r.card = keep(rect())
        r.fill = keep(rect())
        for e = 1, 4 do r.edge[e] = keep(rect()) end
        r.icon = keep(picture())
        if windower.file_exists(ICONS .. d.icon .. '.png') then r.icon:path(ICONS .. d.icon .. '.png'); r.has_icon = true end
        r.name = keep(label())
        r.num = keep(label())
        ui.own[i] = r
    end
end

local function build()
    ui_gen = ui_gen + 1
    destroy()
    ui = {all = {}, border = {}, rows = {}}
    local function keep(o) ui.all[#ui.all + 1] = o; return o end
    ui.bg = keep(rect())
    for i = 1, 4 do ui.border[i] = keep(rect()) end
    for i, d in ipairs(rows) do
        local r = {edge = {}}
        r.card = keep(rect())
        r.fill = keep(rect())
        for e = 1, 4 do r.edge[e] = keep(rect()) end
        r.icon = keep(picture())
        if windower.file_exists(ICONS .. d.icon .. '.png') then r.icon:path(ICONS .. d.icon .. '.png'); r.has_icon = true end
        r.name = keep(label())
        r.num = keep(label())
        ui.rows[i] = r
    end
    build_own()
    ui.peers = {}
    for i = 1, #peer_list do
        local e = {edge = {}}
        e.bg = keep(rect())
        for j = 1, 4 do e.edge[j] = keep(rect()) end
        e.t = keep(label())
        ui.peers[i] = e
    end
end
if UNDER then                                    -- (the panel lies under the windows of this addon)
    local own, all = build_own, build
    build_own = function() UNDER(own) end
    build = function() UNDER(all) end
end

local function cs(c) return ('\\cs(%d,%d,%d)'):format(c[1], c[2], c[3]) end

-- where the bag window is while it's open. The bag window is made once and kept, so the panel's text
-- (redrawn as numbers change) can end up drawn on top of it; any panel text under it is hidden instead.
local bagwin = nil
local hooks = {}        -- filled in later by the bag window's code (the menu is defined before it)
local function under_bagwin(x, y, w, h)
    local b = bagwin
    return b ~= nil and not (UNDER and w > 1) and x < b.x + b.w and x + w > b.x and y < b.y + b.h and y + h > b.y      -- (graphics card: the window covers it by itself. w = 1: asked about the mouse)
end

-- what stands beside a box's icon: its name, or with the names off nothing (a wardrobe's or second safe's number; a name where the icon doesn't tell)
local function row_label(d, r)
    r.bare_name = not st.box_names and st.icons and r.has_icon and d.icon ~= 'currency'
    if not r.bare_name then return d.label end
    return d.bag and d.label:match('(%d+)$') or ''
end

local function row_texts(i)
    local d, r = rows[i], ui.rows[i]
    local c = status_col(d)
    if d.gil then
        local name, delta = row_label(d, r), gil_t and st.gil_delta
        if delta and not r.bare_name then
            r.name:text(cs(gil_delta >= 0 and GREEN or RED) .. (gil_delta >= 0 and '+' or '') .. comma(gil_delta) .. '\\cr')
        else
            r.name:text(name)
        end
        r.num:text(delta and r.bare_name and (cs(gil_delta >= 0 and GREEN or RED) .. (gil_delta >= 0 and '+' or '') .. comma(gil_delta) .. '\\cr')      -- (no name there: the change shows where the gil stands)
            or cs(GOLD) .. comma(d.gil) .. '\\cr')
    elseif d.cur then
        r.name:text(row_label(d, r))
        r.num:text(cs(c) .. (d.value and comma(d.value) or '...') .. '\\cr')
    else
        r.name:text(row_label(d, r))
        local free = d.max - d.count
        local s
        if st.numbers == 'used' then s = ('%d/%d'):format(d.count, d.max)
        elseif st.numbers == 'free' then s = ('%d free'):format(free)
        else s = ('%d/%d → %d'):format(d.count, d.max, free) end
        r.num:text(cs(c) .. s .. '\\cr')
    end
end

-- positions, sizes, colours and visibility of everything, from the settings and the numbers
local function redraw()
    if not ui then return end
    local vis = shown()
    local size = st.size
    local k = size / 22
    local bare = st.bare                                        -- (just the icons and numbers)
    local bw = st.border.on and not bare and math.max(1, math.floor(st.border.width * k + 0.5)) or 0
    local pad = bare and 0 or math.floor(st.pad * k + 0.5)
    local gap = math.floor(st.gap * k + 0.5)
    local rbw = st.boxes.style ~= 'off' and not bare and math.max(1, math.floor(st.boxes.width * k + 0.5)) or 0
    local strip = math.max(4, math.floor(size * 0.3 + 0.5))     -- height of a folded box
    local inner = fit_w or math.floor(size * 10.5)
    local n = #rows
    local rows_h = 0
    for _, d in ipairs(rows) do rows_h = rows_h + (st.collapsed[d.key] and strip or size) end
    local w = bw * 2 + pad * 2 + inner
    local h = bw * 2 + pad * 2 + rows_h + math.max(0, n - 1) * gap

    local ws = windower.get_windower_settings()
    st.x = math.max(0, math.min(st.x, ws.ui_x_res - w))         -- never off the screen
    st.y = math.max(0, math.min(st.y, ws.ui_y_res - h))
    local x, y = st.x, st.y
    geo.x, geo.y, geo.w, geo.h, geo.rbw, geo.k = x, y, w, h, rbw, k

    local function place(o, px, py, pw, ph, on)
        o:pos(px, py); o:size(math.max(1, pw), math.max(1, ph))
        if on then o:show() else o:hide() end
    end

    ui.bg:color(st.bg.red, st.bg.green, st.bg.blue); ui.bg:alpha(st.bg.alpha)
    place(ui.bg, x + bw, y + bw, w - bw * 2, h - bw * 2, vis and not bare)
    local b = st.border
    for i = 1, 4 do ui.border[i]:color(b.red, b.green, b.blue); ui.border[i]:alpha(b.alpha) end
    place(ui.border[1], x, y, w, bw, vis and b.on and not bare)
    place(ui.border[2], x, y + h - bw, w, bw, vis and b.on and not bare)
    place(ui.border[3], x, y + bw, bw, h - bw * 2, vis and b.on and not bare)
    place(ui.border[4], x + w - bw, y + bw, bw, h - bw * 2, vis and b.on and not bare)

    local fs = math.max(6, math.floor(size * 0.45 + 0.5))
    local isz = math.max(8, bare and size or math.floor((size - rbw * 2) * 0.82 + 0.5))
    local ry = y + bw + pad
    for i, d in ipairs(rows) do
        local r = ui.rows[i]
        local folded = st.collapsed[d.key] == true
        local rh = folded and strip or size
        local rx = x + bw + pad
        r.x, r.y, r.w, r.h, r.folded = rx, ry, inner, rh, folded
        local c = status_col(d)

        r.card:color(st.cells.red, st.cells.green, st.cells.blue); r.card:alpha(st.cells.alpha)
        place(r.card, rx, ry, inner, rh, vis and st.cells.on and not bare)

        local ec, ea = c, st.boxes.alpha
        if st.boxes.style == 'on' or (d.bag and not st.fill_colors) then ec, ea = {b.red, b.green, b.blue}, math.floor(b.alpha * 0.6) end
        for e = 1, 4 do r.edge[e]:color(ec[1], ec[2], ec[3]); r.edge[e]:alpha(ea) end
        local ebw = folded and math.min(rbw, 1) or rbw
        local eon = vis and ebw > 0
        place(r.edge[1], rx, ry, inner, ebw, eon)
        place(r.edge[2], rx, ry + rh - ebw, inner, ebw, eon)
        place(r.edge[3], rx, ry + ebw, ebw, rh - ebw * 2, eon and rh > ebw * 2)
        place(r.edge[4], rx + inner - ebw, ry + ebw, ebw, rh - ebw * 2, eon and rh > ebw * 2)
        r.full = (d.bag or d.cur) and c == RED

        local fw = math.floor((inner - ebw * 2) * fill_ratio(d) + 0.5)
        r.fill:color(c[1], c[2], c[3])
        if folded then                                  -- a folded box is all bar
            r.fill:alpha(math.max(st.bar_alpha, 150))
            place(r.fill, rx + ebw, ry + ebw, fw, rh - ebw * 2, vis and fw > 0 and st.bar ~= 'off')
        elseif st.bar == 'full' then
            r.fill:alpha(st.bar_alpha)
            place(r.fill, rx + rbw, ry + rbw, fw, rh - rbw * 2, vis and fw > 0 and not bare)
        else
            local th = math.max(2, math.floor(size * 0.12 + 0.5))
            r.fill:alpha(230)
            place(r.fill, rx + rbw, ry + rh - rbw - th, fw, th, vis and st.bar == 'thin' and fw > 0)
        end

        local icon_on = st.icons and r.has_icon
        local ip = bare and 0 or math.floor(4 * k + 0.5) + rbw
        place(r.icon, rx + ip, ry + math.floor((rh - isz) / 2), isz, isz, vis and icon_on and not folded)
        r.tx = rx + ip + (icon_on and (isz + math.floor(5 * k + 0.5)) or math.floor(2 * k + 0.5))

        local covered = under_bagwin(rx, ry, inner, rh)
        for _, t in ipairs({r.name, r.num}) do
            t:font(st.font); t:size(fs)
            if vis and not folded and not covered then t:show() else t:hide() end
        end
        row_texts(i)
        ry = ry + rh + gap
    end

    -- the other characters' strip: just above the panel, or just below if there is no room above
    geo.sx = nil
    if #peer_list > 0 then
        local ph = math.max(12, math.floor(size * 0.85 + 0.5))
        local pg = math.max(2, math.floor(3 * k + 0.5))
        local pbw = math.max(1, rbw)
        local sy = y - ph - pg
        if sy < 0 then sy = y + h + pg end
        local total = 0                                 -- the row is centred over the panel
        for _, pd in ipairs(peer_list) do total = total + (peer_w[pd.name] or math.floor(size * 2.6)) + pg end
        total = total - pg
        local sx = math.max(0, math.min(x + math.floor((w - total) / 2), ws.ui_x_res - total))
        for i, pd in ipairs(peer_list) do
            local e = ui.peers[i]
            local pw = peer_w[pd.name] or math.floor(size * 2.6)
            local free = pd.max - pd.count
            local c = pd.max == 0 and GREY or not st.fill_colors and PLAIN or (free <= 0 and RED) or (free <= st.warn and ORANGE) or GREEN
            e.x, e.y, e.w, e.h, e.name = sx, sy, pw, ph, pd.name
            e.bg:color(st.bg.red, st.bg.green, st.bg.blue); e.bg:alpha(math.max(st.bg.alpha, 170))
            place(e.bg, sx, sy, pw, ph, vis and not bare)
            for j = 1, 4 do e.edge[j]:color(c[1], c[2], c[3]); e.edge[j]:alpha(st.boxes.alpha) end
            place(e.edge[1], sx, sy, pw, pbw, vis and not bare)
            place(e.edge[2], sx, sy + ph - pbw, pw, pbw, vis and not bare)
            place(e.edge[3], sx, sy + pbw, pbw, ph - pbw * 2, vis and not bare)
            place(e.edge[4], sx + pw - pbw, sy + pbw, pbw, ph - pbw * 2, vis and not bare)
            local val = st.others_show == 'used' and ('%d/%d'):format(pd.count, pd.max) or tostring(free)
            e.t:text(pd.short .. ' ' .. cs(c) .. val .. '\\cr')
            e.t:font(st.font); e.t:size(math.max(6, math.floor(size * 0.4 + 0.5)))
            if vis and not under_bagwin(sx, sy, pw, ph) then e.t:show() else e.t:hide() end
            sx = sx + pw + pg
        end
        geo.sx, geo.sy, geo.sw, geo.sh = sx - pg - total, sy, total, ph
    end

    -- currencies in boxes of their own: each where it was dragged, each its own size (Ctrl + wheel over it)
    local ovis = ui ~= nil and st.visible and not zoning and not cutscene
    for i, d in ipairs(orows) do
        local r, bx = ui.own[i], d.box
        local osz = bx.size or size
        local ok = osz / 22
        local orbw = st.boxes.style ~= 'off' and not bare and math.max(1, math.floor(st.boxes.width * ok + 0.5)) or 0
        local obw = bare and 0 or math.max(1, math.floor(2 * ok + 0.5))
        local ow = own_w[d.key] or math.floor(osz * 7)
        local tw, th = ow + obw * 2, osz + obw * 2
        bx.x = math.max(0, math.min(bx.x, ws.ui_x_res - tw))
        bx.y = math.max(0, math.min(bx.y, ws.ui_y_res - th))
        r.ox, r.oy, r.ow, r.oh = bx.x, bx.y, tw, th
        local rx, ry = bx.x + obw, bx.y + obw
        r.x, r.y, r.w, r.h, r.k, r.rbw = rx, ry, ow, osz, ok, orbw
        local c = status_col(d)
        local ivis = ovis and own_w[d.key] ~= nil          -- the box waits for its text (no empty box first)
        r.bg:color(b.red, b.green, b.blue); r.bg:alpha(b.on and b.alpha or 0)
        place(r.bg, bx.x, bx.y, tw, th, ivis and not bare)
        r.card:color(st.bg.red, st.bg.green, st.bg.blue); r.card:alpha(math.max(st.bg.alpha, 200))
        place(r.card, rx, ry, ow, osz, ivis and not bare)
        for e = 1, 4 do r.edge[e]:color(c[1], c[2], c[3]); r.edge[e]:alpha(st.boxes.alpha) end
        local eon = ivis and orbw > 0
        place(r.edge[1], rx, ry, ow, orbw, eon)
        place(r.edge[2], rx, ry + osz - orbw, ow, orbw, eon)
        place(r.edge[3], rx, ry + orbw, orbw, osz - orbw * 2, eon)
        place(r.edge[4], rx + ow - orbw, ry + orbw, orbw, osz - orbw * 2, eon)
        local fw = math.floor((ow - orbw * 2) * fill_ratio(d) + 0.5)
        r.fill:color(c[1], c[2], c[3]); r.fill:alpha(st.bar_alpha)
        place(r.fill, rx + orbw, ry + orbw, fw, osz - orbw * 2, ivis and fw > 0 and st.bar == 'full' and not bare)
        local oisz = math.max(8, bare and osz or math.floor((osz - orbw * 2) * 0.82 + 0.5))
        local icon_on = st.icons and r.has_icon
        local ip = bare and 0 or math.floor(4 * ok + 0.5) + orbw
        place(r.icon, rx + ip, ry + math.floor((osz - oisz) / 2), oisz, oisz, ivis and icon_on)
        r.tx = rx + ip + (icon_on and (oisz + math.floor(5 * ok + 0.5)) or math.floor(2 * ok + 0.5))
        local covered = under_bagwin(rx, ry, ow, osz)
        local ofs = math.max(6, math.floor(osz * 0.45 + 0.5))
        for _, t in ipairs({r.name, r.num}) do
            t:font(st.font); t:size(ofs)
            if ovis and not covered then t:show() else t:hide() end
        end
        r.name:text(row_label(d, r))
        r.num:text(cs(c) .. (d.value and comma(d.value) or '...') .. '\\cr')
        if r.nw then                                    -- placed straight away (a dragged box keeps its text)
            local otp = math.floor(6 * ok + 0.5) + orbw
            r.name:pos(r.tx, ry + math.floor((osz - r.nh) / 2))
            r.num:pos(st.bare and r.bare_name and r.tx or rx + ow - otp - r.mw, ry + math.floor((osz - r.mh) / 2))
        end
    end
    align_frames = 10
end

-- text sits by its measured size: names after the icon, numbers on the right, both centred in the box.
-- Also widens or narrows the panel to fit the widest line.
local function name_size(r)                      -- (no name there: no width, and nothing to wait for)
    if r.bare_name and r.name:text() == '' then return 0, st.size end
    return r.name:extents()
end
local function num_x(r, nw, mw, tp, k)            -- the number: at the right edge, or with no names and no frames right beside the icon
    if st.bare and r.bare_name then return r.tx + nw + (nw > 0 and math.floor(8 * k) or 0) end
    return r.x + r.w - tp - mw
end
local function align()
    if not ui then return end
    if not shown() then
        for i, r in ipairs(ui.own or {}) do
            local d = orows[i]
            local nw, nh = name_size(r)
            local mw, mh = r.num:extents()
            if d and r.x and nw and (nw > 0 or r.name:text() == '') and mw and mw > 0 then
                local otp = math.floor(6 * r.k + 0.5) + r.rbw
                r.name:pos(r.tx, r.y + math.floor((r.h - nh) / 2))
                r.num:pos(num_x(r, nw, mw, otp, r.k), r.y + math.floor((r.h - mh) / 2))
            end
        end
        return
    end
    local tp = math.floor(6 * geo.k + 0.5) + geo.rbw
    local need, measured, any = 0, true, false
    for _, r in ipairs(ui.rows) do
        if not r.folded then
            any = true
            local nw, nh = name_size(r)
            local mw, mh = r.num:extents()
            if nw and (nw > 0 or r.name:text() == '') then r.name:pos(r.tx, r.y + math.floor((r.h - nh) / 2)) else measured = false end
            if mw and mw > 0 then r.num:pos(num_x(r, nw or 0, mw, tp, geo.k), r.y + math.floor((r.h - mh) / 2)) else measured = false end
            need = math.max(need, (r.tx - r.x) + (nw or 0) + (mw or 0) + tp + ((nw or 0) > 0 and math.floor(14 * geo.k) or 0))
        end
    end
    local ochanged = false
    for i, r in ipairs(ui.own or {}) do
        local d = orows[i]
        local nw, nh = name_size(r)
        local mw, mh = r.num:extents()
        if d and r.x and nw and (nw > 0 or r.name:text() == '') and mw and mw > 0 then
            local otp = math.floor(6 * r.k + 0.5) + r.rbw
            r.name:pos(r.tx, r.y + math.floor((r.h - nh) / 2))
            r.num:pos(num_x(r, nw, mw, otp, r.k), r.y + math.floor((r.h - mh) / 2))
            r.nw, r.nh, r.mw, r.mh = nw, nh, mw, mh
            local need_w = (r.tx - r.x) + nw + mw + otp + (nw > 0 and math.floor(14 * r.k) or 0)
            if not own_w[d.key] or math.abs(own_w[d.key] - need_w) > 2 then own_w[d.key] = need_w; ochanged = true end
        end
    end
    if ochanged then redraw(); return end
    local pchanged = false
    for _, e in ipairs(ui.peers or {}) do
        local tw, th = e.t:extents()
        if tw and tw > 0 then
            local pad = math.floor(5 * geo.k + 0.5) + 1
            e.t:pos(e.x + pad, e.y + math.floor((e.h - th) / 2))
            local need_w = tw + pad * 2
            if not peer_w[e.name] or math.abs(peer_w[e.name] - need_w) > 2 then peer_w[e.name] = need_w; pchanged = true end
        end
    end
    if any and measured and need > 0 then
        need = math.max(need, math.floor(st.size * (st.box_names and 5 or 2)))
        if not fit_w or math.abs(need - fit_w) > 2 then fit_w = need; redraw(); return end
    end
    if pchanged then redraw() end
end

local function refresh()
    if not st then return end
    local logged = windower.ffxi.get_info().logged_in and windower.ffxi.get_player()
    if not logged and not demo then return end
    local info = read_info()
    if not zoning then check_alerts(info) end
    local new = current_rows(info)
    local onew = own_rows()

    -- tell the other game windows this character's inventory: when it changes, and every 15 s
    local now = os.clock()
    if not demo and not zoning and me then
        local inv = windower.ffxi.get_bag_info().inventory
        if inv and inv.max and inv.max > 0 then
            local m = ('isp inv %s %d %d'):format(me, inv.count or 0, inv.max)
            if m ~= last_sent or now - last_sent_t > 15 then
                windower.send_ipc_message(m); last_sent, last_sent_t = m, now
            end
        end
    end
    local plist = {}
    if st.others then
        if demo then
            for i, p in ipairs(DEMO_PEERS) do plist[i] = {name = p.name, count = p.count, max = p.max} end
        else
            for name, p in pairs(peers) do
                if now - p.t < 60 then plist[#plist + 1] = {name = name, count = p.count, max = p.max}
                else peers[name] = nil end                  -- not heard from in a minute: gone
            end
            table.sort(plist, function(a, b) return a.name < b.name end)
        end
        short_names(plist)
    end
    peer_list = plist

    local g = nil
    for _, d in ipairs(new) do if d.gil then g = d.gil end end
    if g and not demo then
        if last_gil and g ~= last_gil then
            if gil_t and os.clock() - gil_t < 4 then gil_delta = gil_delta + (g - last_gil) else gil_delta = g - last_gil end
            gil_t = os.clock()
        end
        last_gil = g
    end

    local warn = false
    for _, d in ipairs(new) do
        if d.bag and d.key ~= 'total' and d.max > 0 and d.max - d.count <= st.warn then warn = true end
    end
    for _, p in ipairs(plist) do if p.max > 0 and p.max - p.count <= st.warn then warn = true end end
    warn_any = warn

    local sig, snap = {}, {}
    for _, d in ipairs(new) do
        sig[#sig + 1] = d.key
        snap[#snap + 1] = d.key .. ':' .. tostring(d.gil or d.value or (d.count and (d.count .. '/' .. d.max)))
    end
    local osig = {}
    for _, d in ipairs(onew) do
        osig[#osig + 1] = d.key
        snap[#snap + 1] = d.key .. ':' .. tostring(d.value) .. '@' .. d.box.x .. ',' .. d.box.y .. ',' .. d.box.size
    end
    local pn, pc = {}, {}
    for _, p in ipairs(plist) do pn[#pn + 1] = p.name; pc[#pc + 1] = p.count .. '/' .. p.max end
    sig = table.concat(sig, ',') .. '|' .. table.concat(pn, ',')
    snap = table.concat(snap, ',') .. (gil_t and ('|' .. gil_delta) or '') .. (warn and '|w' or '') .. '|' .. table.concat(pc, ',')
    rows, orows = new, onew
    osig = table.concat(osig, ',')
    if sig ~= signature or not ui then
        signature, own_signature, snapshot = sig, osig, snap
        build(); redraw()
    elseif osig ~= own_signature then                -- only the boxes of their own changed
        own_signature, snapshot = osig, snap
        build_own(); redraw()
    elseif snap ~= snapshot then
        snapshot = snap
        redraw()
    end
end

-- a setting changed: save it and show it
local function apply_change(rebuild)
    sanitize()
    save()
    if rebuild then signature = '' end
    snapshot = ''
    refresh()
    redraw()
end

----------------------------------------------------------------------------- right-click menu
-- Opens beside the panel. Three columns: bags; boxes, alert and more; currencies.
-- Tick a line to turn it on or off. Right-click the panel again, click elsewhere or press Esc to close it.
-- Same currencies on all characters: with it ticked, a change to which currencies show (under Gil or in
-- their own boxes, and where those boxes sit and how big they are) on any character is sent to the others
-- (Windower's messages between your game windows; no shared file). Each window saves the copy in its own
-- settings; the newest copy wins.
local cur_share = {sig = nil}
local function cur_sig()
    local b = {}
    for l, bx in pairs(st.cur_boxes) do b[#b + 1] = ('%s@%d,%d,%d'):format(l, bx.x, bx.y, bx.size or st.size) end
    table.sort(b)
    return table.concat(st.currencies, ';') .. '#' .. table.concat(b, ';')
end
local function cur_send(stamp)
    if not stamp then st.cur_stamp = os.time(); save(); stamp = st.cur_stamp end
    local sig = cur_sig()
    cur_share.sig = sig
    windower.send_ipc_message(('isp cs %s %d %s'):format(me, stamp, sig))
end
local function cur_share_set(on)
    st.share_cur = on and true or false
    save()
    windower.send_ipc_message(('isp curshare %s %s'):format(on and 'on' or 'off', me))
    if on then
        cur_send()                                  -- the others take this character's choices
        msg('Currencies are now the same on all your characters: they use this character\'s, and a change on any of them reaches all.')
    else
        msg('Currencies are no longer shared. Each character keeps what it shows now.')
    end
end
local function cur_adopt(stamp, data)
    local u, b = data:match('^(.-)#(.*)$')
    if not u then return end
    local list, boxes = {}, {}
    for l in u:gmatch('[^;]+') do list[#list + 1] = l end
    for l, x, y, sz in b:gmatch('([^;@]+)@(%-?%d+),(%-?%d+),(%d+)') do
        boxes[l] = {x = tonumber(x), y = tonumber(y), size = tonumber(sz)}
    end
    st.currencies, st.cur_boxes, st.cur_stamp = list, boxes, stamp
    for l in pairs(boxes) do own_w['own:' .. l] = nil end
    cur_share.sig = cur_sig()
    save()
    request_currencies(true)
    return true
end
local function cur_share_tick()                    -- a change made here goes to the others
    if not st.share_cur then cur_share.sig = nil; return end
    local sig = cur_sig()
    if cur_share.sig == nil then cur_share.sig = sig
    elseif sig ~= cur_share.sig then cur_send() end
end

local pv = {}                -- (the bag window's functions, filled further down)
local POPULAR = {'Sparks of Eminence', 'Unity Accolades', 'Bayld', 'Allied Notes', 'Imperial Standing', 'Resistance Credits',
    'Coalition Imprimaturs', 'Kinetic Units', 'Cruor', 'Mweya Plasm Corpuscles', 'Mystical Canteens'}

local function menu_entries()
    local info = read_info()
    local cols = {{}, {}, {}}
    local function add(c, e) cols[c][#cols[c] + 1] = e end
    local function opt(c, text, field, refit)
        add(c, {kind = 'check', text = text, on = function() return st[field] == true end,
            act = function() st[field] = not st[field]; if refit then fit_w = nil end end})
    end

    add(1, {kind = 'head', text = 'Bags'})
    for _, b in ipairs(BAGS) do
        local key = b.key
        local ok = unlocked(key, info[key])
        add(1, {kind = 'check', text = b.label .. (ok and '' or ' (locked)'), dim = not ok,
            on = function() return st.bags[key] == true end,
            act = function() st.bags[key] = not st.bags[key] end})
    end

    add(2, {kind = 'head', text = 'Boxes'})
    opt(2, 'Wardrobes in one box', 'combine_wardrobes', true)
    opt(2, 'Carried (all you carry, added up)', 'total')
    opt(2, 'Gil', 'gil')
    opt(2, 'Gil +/- when it changes', 'gil_delta')
    opt(2, 'Icons', 'icons', true)
    local function look(text, field)                -- (every box is measured again)
        add(2, {kind = 'check', text = text, on = function() return st[field] == true end,
            act = function() st[field] = not st[field]; fit_w = nil; for q in pairs(own_w) do own_w[q] = nil end; pv_box.redraw() end})
    end
    add(2, {kind = 'act', text = 'Font: ' .. st.font .. '...', pick = pv.font_pick})
    add(2, {kind = 'check', text = 'Button Frames In The Bag Window', on = function() return st.btn_frames end,
        act = function() st.btn_frames = not st.btn_frames; if pv.win_open() then pv.render() end end})
    look('Names Beside The Icons', 'box_names')
    look('Colors By How Full A Bag Is', 'fill_colors')
    look('No Frames Or Padding (Just Icons And Numbers)', 'bare')
    opt(2, 'Pulse when a bag is full', 'pulse')
    opt(2, 'Auto-hide until a bag is nearly full', 'autohide')
    opt(2, 'Other characters\' inventory (above)', 'others')
    add(2, {kind = 'check', text = 'Item Box (Items You Choose, Which Bags)', on = function() return pv_box.shown() end,
        act = function() pv_box.set(not pv_box.shown()) end})
    opt(2, 'Hide names (for videos)', 'anon')
    opt(2, 'Wardrobes tab in the bag window', 'wardrobes')
    opt(2, 'Item descriptions on hover (bag window)', 'item_tips')
    add(2, {kind = 'check', text = "Bag window in the game's Auto sort order", on = function() return st.game_order end,
        act = function() st.game_order = not st.game_order; save(); if hooks.refresh_order then hooks.refresh_order() end end})
    do
        local FX_NAME = {combo = 'Whoosh, fly, warp', whoosh = 'Whoosh', warp = 'Warp swirl', fly = 'Fly to the tab', off = 'Off'}
        local FX_NEXT = {combo = 'whoosh', whoosh = 'warp', warp = 'fly', fly = 'off', off = 'combo'}
        add(2, {kind = 'act', text = 'Move effect: ' .. FX_NAME[st.move_fx or 'combo'] .. '  (click to change)', keep_panel = true, restructure = true,
            act = function() st.move_fx = FX_NEXT[st.move_fx or 'combo'] or 'combo'; save() end})
    end
    opt(2, 'Sell my Sell List when I open a shop', 'sell_open')
    add(2, {kind = 'check', text = 'Auto-toss junk when it arrives', on = function() return st.autotoss == true end,
        act = function() st.autotoss = not st.autotoss; if st.autotoss and hooks.treasury_check then hooks.treasury_check() end end})
    opt(2, '  ...from every carried bag, not just the inventory', 'autotoss_all')
    add(2, {kind = 'act', text = '  ...turn it on for all characters', all_others = true, on = true})
    add(2, {kind = 'act', text = '  ...turn it off for all characters', all_others = true, on = false})
    add(2, {kind = 'head', text = 'Alert'})
    add(2, {kind = 'check', text = 'Alert when a bag fills',
        on = function() return st.alert.mode ~= 'off' end,
        act = function() alert_state = {}; st.alert.mode = st.alert.mode == 'off' and 'both' or 'off' end})
    add(2, {kind = 'check', text = 'Satchel, sack, case, wardrobes too',
        on = function() return st.alert.bags ~= 'inventory' end,
        act = function() alert_state = {}; st.alert.bags = st.alert.bags == 'inventory' and 'carried' or 'inventory' end})
    add(2, {kind = 'check', text = 'Alert when nearly full, too',
        on = function() return st.alert.at == 'warn' end,
        act = function() alert_state = {}; st.alert.at = st.alert.at == 'warn' and 'full' or 'warn' end})
    add(2, {kind = 'head', text = 'More'})
    add(2, {kind = 'act', text = 'Copy to my other characters', sync = true})
    add(2, {kind = 'act', text = 'Put this menu back beside the panel',
        act = function() st.menu.x, st.menu.y = -1, -1 end})
    add(2, {kind = 'act', text = 'Close', close = true})

    add(3, {kind = 'head', text = 'Currencies'})
    cur_index()
    local list, seen = {}, {}
    for _, l in ipairs(POPULAR) do if CUR_PKT[l] then list[#list + 1] = l; seen[l] = true end end
    for _, l in ipairs(st.currencies) do if not seen[l] then list[#list + 1] = l; seen[l] = true end end
    for _, l in ipairs(list) do
        local function index()
            for i, c in ipairs(st.currencies) do if c == l then return i end end
        end
        add(3, {kind = 'check', text = cur_short(l),
            on = function() return index() ~= nil end,
            act = function()
                local i = index()
                if i then table.remove(st.currencies, i); st.collapsed['cur:' .. l] = nil
                else st.currencies[#st.currencies + 1] = l; request_currencies(true) end
            end})
    end
    add(3, {kind = 'act', text = 'All currencies... (or double-click Gil)', light = true,
        act = function() menu.mode, menu.cw, menu.page = 'cur', nil, 1; request_currencies(true, true) end})
    return cols
end

-- the all-currencies window (double-click Gil): every currency the game's two currency menus hold, 20 to a
-- page, with a search. Each has a tick for 'under Gil' (a box in the panel, as before) and one for 'own box'
-- (a box of its own, dragged anywhere). Both can be on.
local CUR_PER = 20
local function new_own_box(l)
    local n = 0
    for _ in pairs(st.cur_boxes) do n = n + 1 end
    st.cur_boxes[l] = {x = math.max(0, (geo.x or 300) - math.floor(st.size * 9)), y = (geo.y or 300) + n * (st.size + 10), size = st.size}
end
local function under_index(l)
    for i, c in ipairs(st.currencies) do if c == l then return i end end
end
local function set_under(l, on)
    local i = under_index(l)
    if on and not i then st.currencies[#st.currencies + 1] = l
    elseif not on and i then table.remove(st.currencies, i); st.collapsed['cur:' .. l] = nil end
end
local function cur_value(l) return demo and (demo_cur[l] or ((#l * 1373) % 4000)) or cur_values[l] end
local function cur_entries()
    cur_index()
    local q = norm(menu.search or '')
    local list = {}
    for _, l in ipairs(CUR_LABELS) do
        local v = cur_value(l)
        if q ~= '' then                             -- searching: every match, 0 or not
            if norm(l):find(q, 1, true) or norm(cur_short(l)):find(q, 1, true) then list[#list + 1] = {l = l, v = v} end
        elseif not (st.cur_hide_zero and v == 0) then
            list[#list + 1] = {l = l, v = v}
        end
    end
    local pages = math.max(1, math.ceil(#list / CUR_PER))
    menu.page = math.max(1, math.min(menu.page or 1, pages))
    local cols = {{}, {}, {}}
    local function add(c, e) cols[c][#cols[c] + 1] = e end
    -- the search line
    local stext = menu.search or ''
    add(1, {kind = 'act', search = true, light = true, wide = true,
        text = menu.typing and (cs(GOLD) .. 'Search: ' .. stext .. '_' .. '\\cr') or ('Search: ' .. (stext ~= '' and stext or cs(GREY) .. '(click, then type)' .. '\\cr')),
        act = function() menu.typing = true end})
    add(2, {kind = stext ~= '' and 'act' or 'note', text = stext ~= '' and 'Clear' or '', blank = stext == '', light = true,
        act = function() menu.search, menu.typing, menu.page = '', false, 1 end})
    add(3, {kind = 'check', text = 'hide 0s', on = function() return st.cur_hide_zero end, keep_panel = true,
        act = function() st.cur_hide_zero = not st.cur_hide_zero end, restructure = true})
    add(1, {kind = 'head', text = 'Currency'})
    add(2, {kind = 'head', text = 'Under Gil'})
    add(3, {kind = 'head', text = 'Own box'})
    local base = (menu.page - 1) * CUR_PER
    for r = 1, CUR_PER do
        local it = list[base + r]
        if it then
            local l = it.l
            add(1, {kind = 'cur', text = cur_short(l), value = it.v, cap = CAPS[l], cur = l})
            add(2, {kind = 'check', text = 'under Gil', keep_panel = true, on = function() return under_index(l) ~= nil end,
                act = function() set_under(l, not under_index(l)) end})
            add(3, {kind = 'check', text = 'own box', keep_panel = true, on = function() return st.cur_boxes[l] ~= nil end,
                act = function() if st.cur_boxes[l] then st.cur_boxes[l] = nil else new_own_box(l) end end})
        elseif r == 1 then
            add(1, {kind = 'note', text = q ~= '' and 'No currency matches.' or (st.cur_hide_zero and 'Nothing above 0 yet.' or 'Waiting for the game...')})
            add(2, {kind = 'note', blank = true, text = ''}); add(3, {kind = 'note', blank = true, text = ''})
        else
            for c = 1, 3 do add(c, {kind = 'note', blank = true, text = ''}) end
        end
    end
    add(1, {kind = 'act', text = '< Prev', light = true, act = function() menu.page = (menu.page or 1) - 1 end})
    add(2, {kind = 'act', text = 'Next >', light = true, act = function() menu.page = (menu.page or 1) + 1 end})
    add(3, {kind = 'note', text = ('page %d/%d  (%d)'):format(menu.page, pages, #list)})
    add(1, {kind = 'act', text = 'Ask the game again', light = true, act = function() request_currencies(true, true) end})
    add(2, {kind = 'act', text = 'Settings menu', light = true, act = function() menu.mode, menu.cw, menu.typing = nil, nil, false end})
    add(3, {kind = 'act', text = 'Close', close = true})
    add(1, {kind = 'check', text = 'Same on all my characters (and where the boxes are)', keep_panel = true,
        on = function() return st.share_cur == true end, act = function() cur_share_set(not st.share_cur) end})
    return cols
end

-- right-click a currency (under Gil, or a box of its own): take it away or move it
local function cpop_entries()
    local t = menu.target or {}
    local l, where = t.l, t.where
    local col = {}
    local function add(e) col[#col + 1] = e end
    if not l then return {col} end
    local v = cur_value(l)
    add({kind = 'cur', text = cur_short(l), value = v, cap = CAPS[l], cur = l})
    if where == 'own' then
        add({kind = 'act', text = 'Remove this box', done = true, act = function() st.cur_boxes[l] = nil end})
        add({kind = 'act', text = 'Move it under Gil', done = true, act = function() st.cur_boxes[l] = nil; set_under(l, true) end})
        if not under_index(l) then add({kind = 'act', text = 'Also show it under Gil', done = true, act = function() set_under(l, true) end}) end
        add({kind = 'act', text = 'Back to the panel\'s size', done = true,
            act = function() if st.cur_boxes[l] then st.cur_boxes[l].size = st.size end end})
    else
        add({kind = 'act', text = 'Remove from under Gil', done = true, act = function() set_under(l, false) end})
        add({kind = 'act', text = 'Move it to its own box', done = true, act = function() set_under(l, false); if not st.cur_boxes[l] then new_own_box(l) end end})
        if not st.cur_boxes[l] then add({kind = 'act', text = 'Also show it in its own box', done = true, act = function() new_own_box(l) end}) end
    end
    add({kind = 'act', text = 'All currencies...', light = true,
        act = function() menu.mode, menu.cw, menu.page = 'cur', nil, 1; request_currencies(true, true) end})
    add({kind = 'act', text = 'Close', close = true})
    return {col}
end

local function menu_destroy(keep)
    -- keep: hidden, and used again next time (making texts is what makes the screen flash)
    if keep and menu.objs and menu.fit then
        for _, o in ipairs(menu.objs) do o:hide() end
        menu.kept = {menu.objs, menu.pool, menu.labels}
    else
        if menu.objs then for _, o in ipairs(menu.objs) do o:destroy() end end
        if menu.kept then for _, o in ipairs(menu.kept[1]) do o:destroy() end end
        menu.kept = nil
    end
    menu.objs, menu.cols, menu.hover, menu.press, menu.mdrag, menu.pool = nil, nil, nil, nil, nil, nil
    menu.typing = false
end

-- Windower always draws text above images, and newer text above older text. So the menu is made of
-- text only - even its background and border are "slabs": text objects whose characters are invisible
-- and whose background is the colour wanted. Made when the menu opens, they sit above other addons'
-- text and pictures (a party list, for one) instead of letting them show through.
local slab_m = nil          -- measured slab text: a line of n characters is wb + n * cw wide, l lines are lh + (l - 1) * step high
local function slab()
    local o = texts.new('', {
        pos = {x = 0, y = 0},
        text = {font = 'Consolas', size = 1, alpha = 0, red = 0, green = 0, blue = 0,
            stroke = {width = 0, alpha = 0, red = 0, green = 0, blue = 0}},
        bg = {visible = true, alpha = 0, red = 0, green = 0, blue = 0},
        flags = {draggable = false},
        padding = 0,
    })
    o:hide()
    if VEILING then VREC[o] = {bg_alpha = 0} end
    return o
end
-- a slab covering x, y, w, h: a line or two of invisible characters, padded out to the height wanted. Never short of it (a gap
-- would show the game): at most a pixel over. A frame's line (line = true) never sticks out at its end instead
local function slab_put(o, x, y, w, h, c, a, line)
    if w < 1 or h < 1 then o:hide(); return end
    local m = slab_m or {cw = 1, wb = 0, lh = 2, step = 2}
    local pad, lines, off
    for l = 1, 4 do                                 -- the number of lines whose height, with the padding, comes nearest
        local lh = m.lh + (l - 1) * m.step
        if l > 1 and lh > h then break end
        local q = math.max(0, math.ceil((h - math.floor(lh + 0.01)) / 2))
        local d = q * 2 + math.floor(lh + 0.01) - h; if d < 0 then d = 2 - d end
        if not off or d < off - 0.3 then pad, lines, off = q, l, d end
    end
    if w - pad * 2 < m.cw + m.wb then               -- taller than wide: stack lines instead
        pad = math.max(0, math.floor((w - m.cw - m.wb) / 2))
        lines = math.max(1, line and math.floor((h - pad * 2 - m.lh - 1.5) / m.step + 1) or math.ceil((h - pad * 2 - m.lh + 0.5) / m.step + 0.9))
    end
    local n = (w - pad * 2 - m.wb) / m.cw
    local dots = ('.'):rep(math.max(1, line and lines == 1 and math.floor(n - (1.5 + w / 800) / m.cw) or math.ceil(n + 0.5 / m.cw - 0.1)))
    o:pad(pad); o:text(dots .. ('\n' .. dots):rep(lines - 1))
    o:bg_color(c[1], c[2], c[3])
    if VREC[o] then VREC[o].bg_alpha = a else o:bg_alpha(a) end     -- a hidden window keeps it for later
    o:pos(x, y); o:show()
end
-- measuring slab text, once: lines of 100 and 700 characters (Windower adds a little at the ends, whatever the length, so one
-- length alone gives a character that's too wide), and 101 stacked lines (for the spacing between lines)
local function probe_make(keep)
    local pr = {}
    for i, t in ipairs({('.'):rep(100), ('.'):rep(700), ('.\n'):rep(100) .. '.'}) do
        local o = keep(slab())
        o:pad(0); o:text(t); o:bg_alpha(0); o:pos(0, 0); o:show()
        pr[i] = o
    end
    return pr
end
local function probe_read(pr)
    if slab_m or not pr then return false end
    local wa, ha = pr[1]:extents()
    local wb = pr[2]:extents()
    local _, hb = pr[3]:extents()
    if wa and wa > 0 and ha and ha > 0 and wb and wb > wa * 5 and wb < wa * 7.5 and hb and hb > ha * 10 then
        local cw = (wb - wa) / 600
        slab_m = {cw = cw, wb = math.max(0, wa - 100 * cw), lh = ha, step = (hb - ha) / 100}
        for _, o in ipairs(pr) do o:hide() end
        return true
    end
    return false
end

local function mpos()
    if menu.mode == 'cpop' then return menu.ppos end
    return menu.mode == 'cur' and st.curwin or st.menu
end
local function menu_layout()
    if not menu.objs or not geo.x then return end
    local ms = st.size * st.menu.scale                             -- the menu's own size (Ctrl + wheel over it)
    local k = ms / 22
    local mh = math.max(12, math.floor(ms * 0.85 + 0.5))           -- one line
    local fs = math.max(6, math.floor(ms * 0.42 + 0.5))
    local p = math.floor(6 * k + 0.5) + 2
    local bw = st.border.on and math.max(1, math.floor(st.border.width * k + 0.5)) or 1
    local cgap = p * 2
    local rows_n, cw, total_w = 0, {}, 0
    for c, col in ipairs(menu.cols) do
        rows_n = math.max(rows_n, #col)
        cw[c] = (menu.cw and menu.cw[c]) or math.floor(ms * 7)
        total_w = total_w + cw[c]
    end
    local function gap_after(c) return (menu.mode == 'cur' and c == 3) and cgap * 3 or cgap end
    local gaps = 0
    for c = 1, #menu.cols - 1 do gaps = gaps + gap_after(c) end
    local th = mh + math.floor(p / 2)                              -- title bar
    local w = bw * 2 + p * 2 + total_w + gaps
    local h = bw * 2 + p * 2 + th + rows_n * mh

    local ws = windower.get_windower_settings()
    local x, y
    local mp = mpos()
    if mp.x >= 0 then                                              -- where you dragged it
        x, y = mp.x, mp.y
    elseif menu.at and not menu.mode then                          -- from the Settings button
        x, y = menu.at.x - (menu.at.right and w or 0), menu.at.y
        if menu.at.gx and y + h > ws.ui_y_res then x = menu.at.gx - w - 6 end      -- (too tall to hang under the button: beside it)
    else                                                           -- beside the panel, on whichever side has room
        x = geo.x + geo.w + 6
        if x + w > ws.ui_x_res then x = geo.x - w - 6 end
        y = geo.y
    end
    x = math.max(0, math.min(x, ws.ui_x_res - w))
    y = math.max(0, math.min(y, ws.ui_y_res - h))
    menu.geo = {x = x, y = y, w = w, h = h}
    menu.gkey = ('%d,%d,%d,%d'):format(geo.x, geo.y, geo.w, geo.h)

    local b = st.border
    local bcol = {b.red, b.green, b.blue}
    menu.fit = slab_m ~= nil                         -- (its sizes are known, so the pieces can be kept for next time)
    local va = menu.revealed and 1 or 0              -- see-through until its text has been drawn and measured
    slab_put(menu.frame, x, y, w, h, bcol, 255 * va)                                -- border
    slab_put(menu.inner, x + bw, y + bw, w - bw * 2, h - bw * 2, {st.bg.red, st.bg.green, st.bg.blue}, 245 * va)
    slab_put(menu.bar, x + bw, y + bw, w - bw * 2, th, {math.floor(b.red * 0.35), math.floor(b.green * 0.35), math.floor(b.blue * 0.35)}, 255 * va)

    -- title bar: a strip to drag by, the name, and an X to close
    if menu.mode == 'cpop' then menu.title:text(cs(GOLD) .. 'Currency' .. '\\cr')
    else menu.title:text(cs(GOLD) .. (menu.mode == 'cur' and 'Currencies' or 'InvSpacePlus') .. '\\cr' .. cs(GREY) .. '  drag to move, Ctrl + wheel to resize' .. '\\cr') end
    menu.title:font(st.font); menu.title:size(math.max(6, fs - 1)); menu.title:show()
    menu.close_x:text(cs(menu.hover == 'x' and RED or GREY) .. 'X' .. '\\cr')
    menu.close_x:font(st.font); menu.close_x:size(fs); menu.close_x:show()
    menu.tgeo = {x = x + bw, y = y + bw, w = w - bw * 2, h = th, p = p}
    menu.xgeo = {x = x + w - bw - th, y = y + bw, w = th, h = th}

    local cx = x + bw + p
    for c, col in ipairs(menu.cols) do
        for i, e in ipairs(col) do
            local ey = y + bw + th + p + (i - 1) * mh
            e.x, e.y, e.w, e.h = cx - math.floor(p / 2), ey, cw[c] + p, mh
            e.tx = cx
            local body
            if e.blank then
                body = ''
            elseif e.kind == 'cur' then
                local vc = TEAL
                if e.value == nil then vc = GREY
                elseif e.cap and e.value >= e.cap then vc = RED
                elseif e.cap and e.value >= e.cap * 0.9 then vc = ORANGE end
                body = e.text .. '  ' .. cs(vc) .. (e.value and comma(e.value) or '...') .. '\\cr'
            elseif e.kind == 'check' then
                local on = e.on()
                local tick = on and (cs(e.dim and GREY or GREEN) .. '[x]' .. '\\cr') or (cs(GREY) .. '[ ]' .. '\\cr')
                body = tick .. ' ' .. (e.dim and (cs(GREY) .. e.text .. '\\cr') or e.text)
            else
                local col_txt = (e.kind == 'head' and GOLD) or (e.kind == 'act' and TEAL) or GREY
                body = cs(col_txt) .. e.text .. '\\cr'
            end
            e.t:text(body)
            e.t:font(st.font); e.t:size(e.kind == 'note' and math.max(6, fs - 2) or fs)
            if e.blank then e.t:hide() else e.t:show() end
        end
        cx = cx + cw[c] + gap_after(c)
    end

    local hv = menu.hover
    if type(hv) == 'table' and menu.revealed then
        slab_put(menu.hl, hv.x, hv.y, hv.w, hv.h, {255, 255, 255}, 40)
    else
        menu.hl:hide()
    end
    menu.align_frames = math.max(menu.align_frames or 0, 3)
end

-- The window's pieces are made once, when it opens, and kept: paging, searching and ticking only change
-- their text. It stays see-through until all its text has been drawn and measured (Windower takes a moment
-- with a lot of new text), so it never shows up as an empty box first.
local MENU_POOL = 72            -- lines made up front: enough for the biggest page
local function menu_reveal()
    if menu.revealed or not menu.objs then return end
    menu.revealed = true
    for _, t in ipairs(menu.labels) do t:alpha(255); t:stroke_alpha(200) end
    menu_layout()
end
local function menu_build()
    local function keep(o) menu.objs[#menu.objs + 1] = o; return o end
    local function hidden_label()
        local t = keep(label())
        if not menu.revealed then t:alpha(0); t:stroke_alpha(0) end
        menu.labels[#menu.labels + 1] = t
        return t
    end
    if not menu.objs and menu.kept then          -- the pieces from last time, unless another text may be above them by now
        if menu.gen == ui_gen and not menu.covered and os.clock() - menu.made_at < 900 and not require('ontop').newer(menu.made_at) then
            menu.objs, menu.pool, menu.labels = menu.kept[1], menu.kept[2], menu.kept[3]
            menu.kept, menu.revealed, menu.reveal_at = nil, false, os.clock() + 1.5
            for _, t in ipairs(menu.labels) do t:alpha(0); t:stroke_alpha(0) end
        else menu_destroy() end
    end
    if not menu.objs then
        ui_gen = ui_gen + 1
        menu.gen, menu.made_at, menu.covered = ui_gen, os.clock(), nil
        menu.objs, menu.pool, menu.labels, menu.revealed = {}, {}, {}, false
        menu.reveal_at = os.clock() + 1.5
        -- made in this order, so each is drawn over the one before
        if not slab_m then menu.probe = probe_make(keep) end   -- measures slab text, once
        menu.frame = keep(slab())
        menu.inner = keep(slab())
        menu.bar = keep(slab())
        menu.hl = keep(slab())
        menu.title = hidden_label()
        menu.close_x = hidden_label()
        for i = 1, MENU_POOL do menu.pool[i] = hidden_label() end
    end
    menu.hover, menu.press = nil, nil
    menu.cols = (menu.mode == 'cur' and cur_entries()) or (menu.mode == 'cpop' and cpop_entries()) or menu_entries()
    local n = 0
    for _, col in ipairs(menu.cols) do
        for _, e in ipairs(col) do
            n = n + 1
            if not menu.pool[n] then menu.pool[n] = hidden_label() end
            e.t = menu.pool[n]
            if e.text and not e.search and e.kind ~= 'cur' then e.text = pv.title_case(e.text):gsub('^(%s*%.%.%.)(%l)', function(q, c) return q .. c:upper() end) end
        end
    end
    for i = n + 1, #menu.pool do menu.pool[i]:hide() end
    menu.align_frames = 10
    menu_layout()
end

-- text sits by its measured size, and each column is as wide as its longest line
local function menu_align()
    if not menu.cols then return end
    if probe_read(menu.probe) then
        menu_layout()
    end
    if menu.tgeo then
        local tw, th = menu.title:extents()
        if th and th > 0 then menu.title:pos(menu.tgeo.x + menu.tgeo.p, menu.tgeo.y + math.floor((menu.tgeo.h - th) / 2)) end
        local xw, xh = menu.close_x:extents()
        if xw and xw > 0 then
            menu.close_x:pos(menu.xgeo.x + math.floor((menu.xgeo.w - xw) / 2), menu.xgeo.y + math.floor((menu.xgeo.h - xh) / 2))
        end
    end
    local need, measured = {}, true
    for c, col in ipairs(menu.cols) do
        need[c] = 0
        for _, e in ipairs(col) do
            local tw, th = e.t:extents()
            if e.blank then
            elseif tw and tw > 0 then
                e.t:pos(e.tx, e.y + math.floor((e.h - th) / 2))
                need[c] = math.max(need[c], (e.tx - e.x) + tw)
            else
                measured = false
            end
        end
    end
    if not measured then return end
    if not menu.revealed then menu.cw = nil end      -- (widths from the first measuring)
    menu.cw = menu.cw or {}
    local changed = false
    for c = 1, #menu.cols do
        if not menu.cw[c] or math.abs(menu.cw[c] - need[c]) > 2 then menu.cw[c] = need[c]; changed = true end
    end
    if changed then menu_layout(); return end      -- (shown only once the widths have settled)
    if not menu.revealed then menu_reveal() end
end

local function menu_item_at(x, y)
    if not menu.cols then return nil end
    for _, col in ipairs(menu.cols) do
        for _, e in ipairs(col) do
            if (e.kind == 'check' or e.kind == 'act') and x >= e.x and x < e.x + e.w and y >= e.y and y < e.y + e.h then
                return e
            end
        end
    end
    return nil
end
local function in_menu(x, y)
    local g = menu.geo
    return menu.open and g ~= nil and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h
end

local function menu_close()
    if not menu.open then return end
    menu.open = false
    menu_destroy(true)
    redraw()
end
local function menu_open(mode, target, mx, my)
    if not ui then return end
    if menu.mode ~= mode then menu.cw = nil end
    menu.mode, menu.typing = mode, false
    if mode == 'cur' then menu.page, menu.search = 1, ''; request_currencies(true, true) end
    if mode == 'cpop' then menu.target, menu.ppos = target, {x = (mx or 300) + 8, y = (my or 300) - 10} end
    menu.open = true
    redraw()
    menu_build()
end

local function sync_now()
    save()
    local stamp = os.time()
    local f = io.open(SYNC_PATH, 'w')
    if f then f:write(('return {from = %q, t = %d}\n'):format(me, stamp)); f:close() end
    st.synced = stamp
    windower.send_ipc_message(('isp sync %s %d'):format(me, stamp))
    msg('Your other characters now use these settings and this position.')
end

-- the other-characters strip on or off in every game window: each window changes only its own file
local function others_all(on)
    windower.send_ipc_message('isp others ' .. (on and 'on' or 'off'))
    msg("Other characters' inventory " .. (on and 'on' or 'off') .. ' for all your characters.')
end

local function menu_activate(e)
    if e.close then menu_close(); return end
    if e.all_others then
        st.others = e.on
        others_all(e.on)
        apply_change(true)
        if menu.open then menu_build() end
        return
    end
    if e.sync then sync_now(); return end
    if e.pick then local g = menu.geo; menu_close(); e.pick(g.x, g.y); return end
    if not e.search then menu.typing = false end
    if e.light then                                 -- pages, searching, switching windows: no settings changed
        local was = menu.mode
        e.act()
        if menu.mode ~= was then menu.cw = nil end
        menu_build(); return
    end
    e.act()
    apply_change(not e.keep_panel and not e.done)    -- (the panel sees for itself what changed)
    if e.done then menu_close(); return end         -- a right-click choice: done
    if menu.open then
        if e.keep_panel and not e.restructure then menu_layout() else menu_build() end   -- a tick: just the tick
    end
end

-- typing into the currencies window's search
local MKEYS = {[57] = ' ', [12] = '-', [52] = '.', [40] = "'"}
do
    for _, rk in ipairs({{2, '1234567890'}, {16, 'qwertyuiop'}, {30, 'asdfghjkl'}, {44, 'zxcvbnm'}}) do
        for i = 1, #rk[2] do MKEYS[rk[1] + i - 1] = rk[2]:sub(i, i) end
    end
end
local function menu_type(dik, down)
    if dik == 42 or dik == 54 or dik == 29 or dik == 157 then return false end
    if not down then return true end
    if dik == 1 then menu.typing, menu.search = false, ''              -- Esc: clear and stop
    elseif dik == 28 or dik == 156 then menu.typing = false            -- Enter: keep it
    elseif dik == 14 then menu.search = (menu.search or ''):sub(1, -2)
    else
        local ch = MKEYS[dik]
        if ch and #(menu.search or '') < 30 then menu.search = (menu.search or '') .. ch end
    end
    menu.page = 1
    menu_build()
    return true                                     -- the game doesn't see keys while you type here
end

----------------------------------------------------------------------------- mouse: drag to move, Ctrl + wheel to resize, right-click for the menu
local dirty = false
local last_draw, last_poll = 0, 0
local ctrl_down = false

local function on_panel(x, y)
    if not shown() or geo.x == nil then return false end
    if x >= geo.x and x < geo.x + geo.w and y >= geo.y and y < geo.y + geo.h then return true end
    return geo.sx ~= nil and x >= geo.sx and x < geo.sx + geo.sw and y >= geo.sy and y < geo.sy + geo.sh
end
local panel_click = {t = 0}  -- the last click on one of the panel's own boxes (for a double-click)
local function own_at(x, y)
    if not ui or not ui.own or not st.visible or zoning or cutscene then return nil end
    for i = #ui.own, 1, -1 do
        local r = ui.own[i]
        if r.ox and x >= r.ox and x < r.ox + r.ow and y >= r.oy and y < r.oy + r.oh then return i end
    end
    return nil
end
local opress, odrag = nil, nil     -- a currency box of its own: pressed, being dragged

-- the help text shown while the mouse is over a currency (one text with its own background: text is drawn
-- over pictures, so it sits above the panel; it is made again when newer text would cover it)
local tip = {}
local function tip_hide()
    if tip.o then tip.o:hide() end
    tip.l = nil
end
local function tip_show(l, x, y)
    if not l then return tip_hide() end
    local help = cur_help(l)
    if not help then return tip_hide() end
    if not tip.o or tip.gen ~= ui_gen then
        if tip.o then tip.o:destroy() end
        tip.o = texts.new('', {
            pos = {x = 0, y = 0},
            text = {font = st.font, size = 10, alpha = 255, red = 235, green = 235, blue = 235,
                stroke = {width = 1, alpha = 160, red = 0, green = 0, blue = 0}},
            bg = {visible = true, alpha = 235, red = st.bg.red, green = st.bg.green, blue = st.bg.blue},
            flags = {draggable = false, bold = true},
            padding = 6,
        })
        tip.gen, tip.l = ui_gen, nil
    end
    if tip.l ~= l then
        tip.l = l
        local lines = wrap(help, 46)
        tip.o:text(cs(GOLD) .. l .. '\\cr\n' .. table.concat(lines, '\n'))
        tip.o:size(math.max(8, math.floor(st.size * 0.42 + 0.5)))
        tip.o:font(st.font)
        tip.o:bg_color(st.bg.red, st.bg.green, st.bg.blue)
    end
    local ws = windower.get_windower_settings()
    local tw, th = tip.o:extents()
    tw, th = (tw and tw > 0) and tw or 360, (th and th > 0) and th or 80
    local px, py = x + 18, y + 22
    if px + tw > ws.ui_x_res then px = x - tw - 12 end
    if py + th > ws.ui_y_res then py = y - th - 12 end
    tip.o:pos(math.max(0, px), math.max(0, py))
    tip.o:show()
end
local function row_at(x, y)
    if not ui then return nil end
    for i, r in ipairs(ui.rows) do
        if r.x and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then return i end
    end
    return nil
end

----------------------------------------------------------------------------- another character's bags
-- Click a box in the other-characters strip to see that character's bag; right-click it to pick the bag
-- (inventory, satchel, sack or case). Double-click an item to mark it to move (blue), double right-click to mark it
-- to drop (red); marks stay while you switch bags, and the Drop N / Move N buttons act on them all.
-- Only the owner's game window ever touches its own items: this window asks, the owner checks and acts,
-- with the same requests the game's own menus send (0x029 move to inventory, 0x028 drop). Dropped items
-- go to the game's Recycle Bin, where they can be taken back until you zone or log out.
-- Everything lives in this block, behind the one name pv, to keep the file under Lua's 200-local limit.
local HV                    -- the game's item under its cursor (made further down, used by the mouse and frame code)

(function()      -- its own function: it has its own allowance of local names
    local BAG_ID = {inventory = 0, satchel = 5, sack = 6, case = 7, safe = 1, safe2 = 9, storage = 2, locker = 4}
    local BAG_ORDER = {'inventory', 'satchel', 'sack', 'case'}
    local MH_ORDER = {'safe', 'safe2', 'storage', 'locker'}     -- only while that character is in a Mog House
    local MH_BAG = {safe = true, safe2 = true, storage = true, locker = true}
    local BAG_LABEL = {inventory = 'Inventory', satchel = 'Satchel', sack = 'Sack', case = 'Case',
        safe = 'Safe', safe2 = 'Safe 2', storage = 'Storage', locker = 'Locker'}
    local WARD_ORDER = {'wardrobe', 'wardrobe2', 'wardrobe3', 'wardrobe4', 'wardrobe5', 'wardrobe6', 'wardrobe7', 'wardrobe8'}
    local WARD_BAG = {}
    for i, bk in ipairs(WARD_ORDER) do
        WARD_BAG[bk] = true
        BAG_ID[bk] = ({8, 10, 11, 12, 13, 14, 15, 16})[i]
        BAG_LABEL[bk] = 'Wardrobe ' .. i
    end
    local wd_of = {}                -- each character's unlocked wardrobes: {key, count, max} (it tells the window asking it)
    local function my_wardrobes()   -- this character's unlocked wardrobes, in order
        local bi, t = windower.ffxi.get_bag_info() or {}, {}
        for _, bk in ipairs(WARD_ORDER) do
            local d = bi[bk]
            if d and (d.max or 0) > 0 and d.enabled ~= false then t[#t + 1] = {bk, d.count or 0, d.max} end
        end
        return t
    end
    BAG_LABEL.wardrobes = 'Wardrobes'   -- all of a character's wardrobes in one list (each item knows its own wardrobe)
    BAG_ID.recycle, BAG_LABEL.recycle = 17, 'Recycle Bin'    -- what you dropped, until you zone (items can only come out)
    local mh_of = {}                -- which Mog House bags each character can use now (each tells the window asking it)
    local bc_of = {}             -- character -> bag -> {count, max}, sent with each list
    -- towns with a Nomad Moogle, which opens the safe, safe 2 and locker (never the storage) to someone
    -- standing next to it, as the game's own menu does: Selbina, Mhaura, Rabao, Kazham, Norg,
    -- Tavnazian Safehold, Nashmau
    local NOMAD_ZONES = {[248] = true, [249] = true, [247] = true, [250] = true, [252] = true, [26] = true, [53] = true}
    local NOMAD_RANGE = 6           -- yalms, as Windower's own Organizer checks
    local function near_nomad()
        local mobs = windower.ffxi.get_mob_list() or {}
        for idx, name in pairs(mobs) do
            if name == 'Nomad Moogle' then
                local m = windower.ffxi.get_mob_by_index(idx)
                if m and m.valid_target ~= false and m.distance and math.sqrt(m.distance) <= NOMAD_RANGE then return true end
            end
        end
        return false
    end
    local function mh_here()        -- the Mog House bags this character can use where it stands
        local i = windower.ffxi.get_info() or {}
        if i.mog_house then return {safe = true, safe2 = true, storage = true, locker = true} end
        if i.zone == 280 then return {safe = true, safe2 = true, storage = true, locker = true} end   -- the Mog Garden reaches them too
        if NOMAD_ZONES[i.zone] and near_nomad() then return {safe = true, safe2 = true, locker = true} end
        return {}
    end
    local function bags_for(name)   -- the bags that can be shown for a character now
        local t = {}
        for _, bk in ipairs(BAG_ORDER) do t[#t + 1] = bk end
        local ok = mh_of[name] or {}
        for _, bk in ipairs(MH_ORDER) do if ok[bk] then t[#t + 1] = bk end end
        for _, wd in ipairs(wd_of[name] or {}) do t[#t + 1] = wd[1] end
        return t
    end
    local PART = 20                 -- items per message between windows
    local ROWS = 20                 -- items per column in the window
    local LINE_CHARS = 32           -- the window's lists are wide enough for a line this long
    local DOUBLE = 0.45             -- seconds between the clicks of a double-click
    local MARK_TIME = 8             -- a mark is forgotten after this many seconds

    local res_items = nil
    local function item(id)
        if not res_items then
            local ok, r = pcall(require, 'resources')
            res_items = ok and r and r.items or {}
        end
        return res_items[id]
    end
    -- Storage Slips: porter.lua (the same file JobChangePlus uses; the Porter Moogle's menus are answered as
    -- PorterPacker by Ivaar does). Loaded the first time it's needed. slip_of(id): the slip number an item goes on.
    local SLIP = nil
    local function slips()
        if SLIP == nil then
            local ok, P = pcall(require, 'porter')
            if ok and type(P) == 'table' and P.load then
                local ok2 = pcall(P.load, windower.addon_path)
                SLIP = ok2 and P or false
            else SLIP = false end
        end
        return SLIP or nil
    end
    local function slip_of(id)
        local P = slips()
        local at = P and P.at[id]
        return at and at[1] or nil
    end
    -- the Porter Moogle's answers go to porter.lua only while it's trading with it (it never touches them otherwise)
    windower.register_event('incoming chunk', function(id, data)
        if SLIP and SLIP.st ~= 0 then return SLIP.incoming(id, data) end
    end)
    windower.register_event('outgoing chunk', function(id, data, modified, injected)
        if SLIP and SLIP.st ~= 0 then SLIP.outgoing(id, injected) end
    end)
    local res_desc = nil
    local function item_desc(id)                    -- the game's description (Windower's resources; loaded once)
        if res_desc == nil then
            local ok, r = pcall(require, 'resources')
            local okd, d = pcall(function() return ok and r and r.item_descriptions end)
            res_desc = okd and d or false
        end
        local d = res_desc and res_desc[id]
        return d and d.en or nil
    end

    local function item_name(id) local r = item(id); return r and r.en or ('Item ' .. tostring(id)) end
    -- The game's Auto sort order (the order its menu shows with Sort Auto): usable items and crystals first,
    -- then Maze Tabulae, then equipment by slot (weapons, shields, ranged, ammo, head, body, hands, legs, feet,
    -- neck, waist, ears, rings, back), then other Maze items (Storage Slips...), then everything else; inside
    -- each group by item number. (Checked against the game's own list, read from its memory.)
    local ORDER_RANK = {Usable = 1, Weapon = 2, Armor = 2, Automaton = 3, Maze = 4, Instinct = 5, General = 6}
    local function low_slot(n)                      -- the item's first equipment slot (0 = main ... 15 = back)
        if type(n) == 'table' then                  -- Windower's resources give the slots as a set of slot numbers
            local lo = 16
            for k, v in pairs(n) do
                local sl = tonumber(type(k) == 'number' and v == true and k or v)
                if sl and sl < lo then lo = sl end
            end
            return lo
        end
        n = tonumber(n) or 0
        for b = 0, 15 do if math.floor(n / 2 ^ b) % 2 == 1 then return b end end
        return 16
    end
    local function game_order(items)
        if not items or not st.game_order then return items end
        local key = {}
        for _, it in ipairs(items) do
            local r = item(it.id)
            local rank = r and ORDER_RANK[r.category] or 6
            if r and r.category == 'Maze' and (r.type == 22 or r.type == 23) then rank = 1.5 end   -- Maze Tabulae: before gear (seen in the game's list)
            -- gear: by slot, then higher level first (Herald's Gaiters, level 50, comes after level 99 feet), then number
            key[it] = {rank, rank == 2 and low_slot(r.slots) or 0, rank == 2 and -(tonumber(r.level) or 0) or 0, it.id, it.slot}
        end
        table.sort(items, function(a, b)
            local x, y = key[a], key[b]
            for i = 1, 5 do if x[i] ~= y[i] then return x[i] < y[i] end end
            return false
        end)
        return items
    end
    local function has_flag(id, f) local r = item(id); return r and r.flags and r.flags[f] and true or false end
    local function rex_label(id)
        local rare, ex = has_flag(id, 'Rare'), has_flag(id, 'Exclusive')
        return (rare and ex and 'Rare/Ex') or (rare and 'Rare') or (ex and 'Ex') or nil
    end
    local function listed(list, id)
        for i, v in ipairs(list or {}) do if v == id then return i end end
        return nil
    end
    LIST_WORD = {junk = 'junk', protect = 'protect', sell = 'sell'}
    local function send(to, m)                      -- to another window, or straight back to this one
        if to == me or to == me .. '#2' then pv.ipc(m) else windower.send_ipc_message(m) end   -- (me#2: its second bag window)
    end

    --------------------------------------------------------------- the owner's side: answers and acts
    local busy = false
    local function reply(to, ok, text) send(to, ('isp r %s %s %s %s'):format(to, me, ok and 'ok' or 'no', text)) end

    -- what an NPC pays for an item (sellprices.lua, from LandSandBoat's item table; nil if it can't be sold)
    local sell_prices = nil
    local function sell_price(id)
        if sell_prices == nil then
            local f = loadfile(windower.addon_path .. 'sellprices.lua')
            local ok, t = false, nil
            if f then ok, t = pcall(f) end
            sell_prices = (ok and type(t) == 'table') and t or {}
        end
        local v = sell_prices[id]
        return (v and v > 0) and v or nil
    end


    -- The game's menu shows a bag in its own order: an item that arrives goes to the bottom (even though
    -- the server puts it in the first free slot) until the bag is sorted. Windower only gives slot numbers,
    -- so each window follows its own bags about once a second and keeps that order the same way: items
    -- keep their place, new or changed ones go to the bottom, a sort starts again from the slots.
    -- (After a reload it starts from the slots, as it can't see what happened before.)
    local order = {}                -- bagkey -> {slots = {slot, ...} in menu order, id = {slot = item id}, reset_until}
    local function current(bagkey)
        local items = windower.ffxi.get_items(BAG_ID[bagkey])
        if type(items) ~= 'table' then return nil end
        local cur = {}
        for slot = 1, items.max or 80 do
            local it = items[slot]
            if type(it) == 'table' and it.id and it.id ~= 0 then cur[slot] = it.id end
        end
        return cur, items
    end
    local function track_bag(bagkey)
        local info = (windower.ffxi.get_bag_info() or {})[bagkey]
        if not info or (info.max or 0) == 0 then return end
        local cur = current(bagkey)
        if not cur then return end
        local o = order[bagkey]
        local fresh = not o or (o.reset_until and os.clock() < o.reset_until)
        local changed = 0
        if o and not fresh then for sl, id in pairs(cur) do if o.id[sl] ~= id then changed = changed + 1 end end end
        if fresh or changed >= 8 then                           -- new, just sorted, or so much moved that it was a sort
            -- the game's menu: the Auto sort as it was at the last sort (when that's the order shown), then
            -- whatever arrived since, at the bottom
            local its = {}
            for sl = 1, 80 do if cur[sl] then its[#its + 1] = {slot = sl, id = cur[sl]} end end
            game_order(its)
            local slots = {}
            for _, it in ipairs(its) do slots[#slots + 1] = it.slot end
            order[bagkey] = {slots = slots, id = cur, reset_until = o and o.reset_until}
            return
        end
        local keep, kept = {}, {}
        for _, sl in ipairs(o.slots) do
            if cur[sl] and cur[sl] == o.id[sl] then keep[#keep + 1] = sl; kept[sl] = true end
        end
        for sl = 1, 80 do if cur[sl] and not kept[sl] then keep[#keep + 1] = sl end end   -- arrived or changed: at the bottom
        o.slots, o.id = keep, cur
    end
    -- the bag's slots in the Auto sort order (the rules), to tell the game's real list from look-alikes
    function pv.rule_slots(bagkey)
        local cur = current(bagkey)
        if not cur then return nil end
        local its = {}
        for sl = 1, 80 do if cur[sl] then its[#its + 1] = {slot = sl, id = cur[sl]} end end
        local saved = st.game_order; st.game_order = true
        game_order(its)
        st.game_order = saved
        local out = {}
        for _, it in ipairs(its) do out[#out + 1] = it.slot end
        return out
    end
    -- the game's own list, read from its memory while that bag's menu is open: exact, so it's taken as it is
    function pv.exact_order(bagkey, slots)
        local cur = current(bagkey)
        if not cur then return end
        for _, sl in ipairs(slots) do if not cur[sl] then return end end      -- out of date already
        order[bagkey] = {slots = slots, id = cur, exact = true}
    end
    local function sorted_bag(bag_id)                            -- a sort was sent: follow the slots again for a moment
        for bk, id in pairs(BAG_ID) do
            if id == bag_id then order[bk] = {slots = {}, id = {}, reset_until = os.clock() + 3} end
        end
    end
    local last_track = 0
    local function track_all()
        local now = os.clock()
        if now - last_track < 1 or zoning or not windower.ffxi.get_info().logged_in then return end
        last_track = now
        for _, bk in ipairs(BAG_ORDER) do track_bag(bk) end
    end
    -- The game's own Sort (from its menu) re-orders its list on your PC, so the window starts again from the
    -- slots. The Stack button sends only the request half (combine split stacks): the game's menu keeps its
    -- order then, and so does the window.
    windower.register_event('outgoing chunk', function(id, data, modified, injected)
        if id == 0x03A and data and #data >= 5 and not injected then sorted_bag(data:byte(5)) end
    end)

    local send_list
    local function send_wardrobes(to, reqid)
        local list, cnt, mx = {}, 0, 0
        for _, wd in ipairs(my_wardrobes()) do
            local bk = wd[1]
            local _, items = current(bk)
            items = items or {}
            cnt, mx = cnt + (wd[2] or 0), mx + (wd[3] or 0)
            local done = {}
            local function add(slot)
                local it = items[slot]
                if not done[slot] and type(it) == 'table' and it.id and it.id ~= 0 then
                    done[slot] = true
                    list[#list + 1] = ('%d,%d,%d,%d,%s'):format(slot, it.id, it.count or 1, it.status or 0, bk)
                end
            end
            for _, slot in ipairs(order[bk] and order[bk].slots or {}) do add(slot) end
            for slot = 1, items.max or wd[3] or 80 do add(slot) end
        end
        local parts = math.max(1, math.ceil(#list / PART))
        for p = 1, parts do
            local chunk = {}
            for i = (p - 1) * PART + 1, math.min(#list, p * PART) do chunk[#chunk + 1] = list[i] end
            send(to, ('isp l %s %s %s %s %d %d %d %d %s'):format(to, me, 'wardrobes', reqid, p, parts, cnt, mx,
                #chunk > 0 and table.concat(chunk, ';') or '-'))
        end
    end
    send_list = function(to, bagkey, reqid)
        if bagkey == 'wardrobes' then return send_wardrobes(to, reqid) end
        local bag = BAG_ID[bagkey]
        local _, items = current(bagkey)
        items = items or {}
        local info = (windower.ffxi.get_bag_info() or {})[bagkey] or {}
        track_bag(bagkey)
        local list, done = {}, {}
        local function add(slot)
            local it = items[slot]
            if not done[slot] and type(it) == 'table' and it.id and it.id ~= 0 then
                done[slot] = true
                list[#list + 1] = ('%d,%d,%d,%d'):format(slot, it.id, it.count or 1, it.status or 0)
            end
        end
        for _, slot in ipairs(order[bagkey] and order[bagkey].slots or {}) do add(slot) end   -- in the menu's order
        for slot = 1, items.max or info.max or 80 do add(slot) end                           -- anything not followed yet
        local parts = math.max(1, math.ceil(#list / PART))
        for p = 1, parts do
            local chunk = {}
            for i = (p - 1) * PART + 1, math.min(#list, p * PART) do chunk[#chunk + 1] = list[i] end
            send(to, ('isp l %s %s %s %s %d %d %d %d %s'):format(to, me, bagkey, reqid, p, parts,
                info.count or #list, info.max or items.max or 0, #chunk > 0 and table.concat(chunk, ';') or '-'))
        end
        -- and how full each of its bags is, for the tabs and Move to:
        local bi, t = windower.ffxi.get_bag_info() or {}, {}
        for bk in pairs(BAG_ID) do
            local c, mx = nil, nil
            local inf = bi[bk]
            if demo or not (inf and inf.max) then
                local _, its = current(bk)
                if type(its) == 'table' then
                    c, mx = 0, its.max or 0
                    for slot = 1, mx do local it = its[slot]; if type(it) == 'table' and (it.id or 0) > 0 then c = c + 1 end end
                end
            else
                c, mx = inf.count or 0, inf.max
            end
            if c and mx and mx > 0 then t[#t + 1] = ('%s:%d:%d'):format(bk, c, mx) end
        end
        send(to, ('isp bc %s %s %s'):format(to, me, #t > 0 and table.concat(t, ',') or '-'))
    end

    -- While another window (or this one) shows one of this character's bags, the bag is checked once a
    -- second and sent again when anything in it changes (an item arrives, is dropped, moved or used), so
    -- the window stays up to date by itself. A watch ends when that window closes, or after 10 minutes.
    local watchers = {}
    local bag_sig
    bag_sig = function(bagkey)
        if bagkey == 'wardrobes' then
            local t = {}
            for _, wd in ipairs(WARD_ORDER) do t[#t + 1] = bag_sig(wd) end
            return table.concat(t, '|')
        end
        local items = windower.ffxi.get_items(BAG_ID[bagkey])
        if type(items) ~= 'table' then return '' end
        local t = {}
        for slot = 1, items.max or 80 do
            local it = items[slot]
            if type(it) == 'table' and (it.id or 0) > 0 then t[#t + 1] = slot .. ':' .. it.id .. ':' .. (it.count or 1) .. ':' .. (it.status or 0) end
        end
        return table.concat(t, ',')
    end
    function pv.watch(viewer, bagkey, req)
        watchers[viewer] = {bag = bagkey, req = req, sig = bag_sig(bagkey), ends = os.clock() + 600}
    end
    function pv.unwatch(viewer) watchers[viewer] = nil end
    local function watch_tick()
        local now = os.clock()
        for viewer, wt in pairs(watchers) do
            if now > wt.ends then watchers[viewer] = nil
            else
                local sig = bag_sig(wt.bag)
                if sig ~= wt.sig then wt.sig = sig; send_list(viewer, wt.bag, wt.req) end
            end
        end
    end
    pv.watch_tick = watch_tick

    -- drop one stack: straight from the inventory; from the satchel, sack or case it is moved to the
    -- inventory first (where it may join a stack already there), then that many are dropped
    -- Moves and drops sent but not seen in the bags yet. The next one goes right after, unless it has to know what they did:
    -- up to 8 at a time, never the same stack twice, and a bag counts as full with those still on their way to it
    pv.sent = {}
    function pv.sent_add(bag, slot, id, count, tbag) pv.sent[#pv.sent + 1] = {bag = bag, slot = slot, id = id, count = count, tbag = tbag, t = os.clock()} end
    function pv.sent_left(tbag, bag, slot, id)          -- how many are still on their way; to that bag; is it that stack; any of the same item?
        local left, to, same, kin = {}, 0, false, false
        for _, e in ipairs(pv.sent) do
            local it = windower.ffxi.get_items(e.bag, e.slot)
            if type(it) == 'table' and it.id == e.id and (it.count or 1) == e.count and os.clock() - e.t < 3 then
                left[#left + 1] = e
                if e.tbag == tbag then to = to + 1 end
                if e.bag == bag and e.slot == slot then same = true end
                if e.id == id then kin = true end
            end
        end
        pv.sent = left
        return #left, to, same, kin
    end
    local drop_one
    function drop_one(bagkey, slot, id, count, done, amount)
        local bag = BAG_ID[bagkey]
        local n = math.max(1, math.min(amount or count, count))     -- how many of the stack to drop
        local items = bag and windower.ffxi.get_items(bag)
        local it = items and items[slot]
        local name = item_name(id)
        if type(it) ~= 'table' or it.id ~= id or (it.count or 1) ~= count then
            return done(false, name .. ' has moved since the list was read. Refresh and try again.')
        end
        if (it.status or 0) ~= 0 then
            return done(false, name .. (it.status == 5 and ' is equipped.' or ' is in use (equipped, bazaar or similar).'))
        end
        if listed(st.protect, id) then return done(false, name .. ' is on the protect list.') end
        local left, _, same, kin = pv.sent_left(nil, bag, slot, id)
        local inv0 = (windower.ffxi.get_bag_info() or {}).inventory or {}
        if same or left >= 8 or bag ~= 0 and (kin or left > 0 and (inv0.count or 0) >= (inv0.max or 0)) then return coroutine.schedule(function() drop_one(bagkey, slot, id, count, done, amount) end, 0.05) end
        if bag == 0 then
            pv.sent_add(0, slot, id, count)
            packets.inject(packets.new('outgoing', 0x028, {['Count'] = n, ['Bag'] = 0, ['Inventory Index'] = slot}))
            return done(true, ('Dropped %s x%d.'):format(name, n))
        end
        local info = (windower.ffxi.get_bag_info() or {}).inventory or {}
        if (info.count or 0) >= (info.max or 0) then
            return done(false, ('Inventory is full, so %s can\'t come out of the %s to be dropped.'):format(name, BAG_LABEL[bagkey]:lower()))
        end
        local inv = windower.ffxi.get_items(0) or {}
        local before = {}
        for s = 1, inv.max or 80 do
            local i2 = inv[s]
            if type(i2) == 'table' and i2.id == id then before[s] = i2.count or 1 end
        end
        packets.inject(packets.new('outgoing', 0x029, {['Count'] = n, ['Bag'] = bag, ['Target Bag'] = 0,
            ['Current Index'] = slot, ['Target Index'] = 0x52}))
        local tries = 0
        local function look()
            tries = tries + 1
            local now_inv = windower.ffxi.get_items(0) or {}
            for s = 1, now_inv.max or 80 do
                local i2 = now_inv[s]
                if type(i2) == 'table' and i2.id == id and (i2.status or 0) == 0 then
                    local c = i2.count or 1
                    if (not before[s] and c >= n) or (before[s] and c >= before[s] + n) then
                        pv.sent_add(0, s, id, c)
                        packets.inject(packets.new('outgoing', 0x028, {['Count'] = n, ['Bag'] = 0, ['Inventory Index'] = s}))
                        return done(true, ('Took %s x%d out of the %s and dropped it.'):format(name, n, BAG_LABEL[bagkey]:lower()))
                    end
                end
            end
            if tries < 60 then coroutine.schedule(look, 0.05)
            else done(false, name .. ' was moved to the inventory but not dropped (it didn\'t show up in time).') end
        end
        coroutine.schedule(look, 0.3)
    end

    -- The Recycle Bin: items only come out (back to the inventory). InvSpacePlus only sends what it has
    -- seen the game's own Recycle Bin menu send: the first time you take an item out from the game's menu,
    -- it notes the request (an item move from bag 17 to the inventory) and from then on it may do the same.
    -- Until then, Take out is refused with a note saying so. The note is kept in data/_recycle_ok.lua.
    local RECYCLE_OK = DATA .. '_recycle_ok.lua'
    local function recycle_ok() return st.recycle_ok == true or windower.file_exists(RECYCLE_OK) end
    windower.register_event('outgoing chunk', function(id, data, modified, injected)
        if id ~= 0x029 or injected or not data or #data < 10 then return end
        if data:byte(9) ~= 17 then return end           -- from the Recycle Bin (bag 17)
        if not recycle_ok() then
            st.recycle_ok = true; save()
            if not windower.file_exists(RECYCLE_OK) then
                local tmp = RECYCLE_OK .. '.' .. (me or 'x') .. '.tmp'
                local f = io.open(tmp, 'w')
                if f then f:write('return true -- seen the game take an item out of the Recycle Bin\n'); f:close(); os.rename(tmp, RECYCLE_OK) end
            end
            msg('Seen how the game takes an item out of the Recycle Bin: "Take out" in the bag window works from now on.')
        end
    end)
    -- what was just dropped or tossed for each window that asked, so its Undo can take it all back out of the
    -- Recycle Bin. A drop more than 15 seconds after the last starts a new batch; a junk toss is a batch of its own.
    local dropped = {}                              -- viewer -> {t = os.clock(), list = {{id, count}, ...}}
    local function note_dropped(to, id, count, fresh)
        local d = dropped[to]
        if fresh or not d or os.clock() - d.t > 15 then d = {list = {}}; dropped[to] = d end
        d.t = os.clock()
        d.list[#d.list + 1] = {id, count}
    end
    local function handle_undrop(to)
        local d = dropped[to]
        if not d or #d.list == 0 then return reply(to, false, 'Nothing to put back.') end
        if not recycle_ok() then
            return reply(to, false, 'Take out isn\'t enabled yet: take any item out of the Recycle Bin once from the game\'s own menu (Items, Switch, Recycle Bin), so InvSpacePlus can see how the game does it.')
        end
        if busy then return reply(to, false, 'Still busy with the last request.') end
        dropped[to] = nil
        busy = true
        local back, missing, i = {}, {}, 0
        local function step()
            i = i + 1
            local e = d.list[i]
            if not e then
                busy = false
                local text = #back > 0 and ('Put back ' .. table.concat(back, ', ') .. '.') or 'Nothing put back.'
                if #missing > 0 then text = text .. ' Not in the Recycle Bin any more: ' .. table.concat(missing, ', ') .. '.' end
                return reply(to, #missing == 0, text)
            end
            local inv = (windower.ffxi.get_bag_info() or {}).inventory or {}
            if (inv.count or 0) >= (inv.max or 0) then
                missing[#missing + 1] = item_name(e[1]) .. ' (inventory full)'
                return coroutine.schedule(step, 0.1)
            end
            local bin = windower.ffxi.get_items(17) or {}
            local at = nil
            for sl = 1, bin.max or 10 do                    -- the same stack if it's there, else any of that item
                local it = bin[sl]
                if type(it) == 'table' and it.id == e[1] then
                    if (it.count or 1) == e[2] then at = sl; break end
                    at = at or sl
                end
            end
            if not at then missing[#missing + 1] = item_name(e[1]); return coroutine.schedule(step, 0.1) end
            local c = bin[at].count or 1
            packets.inject(packets.new('outgoing', 0x029, {['Count'] = c, ['Bag'] = 17, ['Target Bag'] = 0,
                ['Current Index'] = at, ['Target Index'] = 0x52}))
            back[#back + 1] = ('%s x%d'):format(item_name(e[1]), c)
            coroutine.schedule(step, 0.8)
        end
        step()
    end
    local function handle_takeout(to, slot, id, count)
        if not recycle_ok() then
            return reply(to, false, 'Take out isn\'t enabled yet: take any item out of the Recycle Bin once from the game\'s own menu (Items, Switch, Recycle Bin), so InvSpacePlus can see how the game does it.')
        end
        local items = windower.ffxi.get_items(17)
        local it = type(items) == 'table' and items[slot]
        local name = item_name(id)
        if type(it) ~= 'table' or it.id ~= id or (it.count or 1) ~= count then
            return reply(to, false, name .. ' isn\'t in the Recycle Bin any more (it empties when you zone). Refresh and try again.')
        end
        local inv = (windower.ffxi.get_bag_info() or {}).inventory or {}
        if (inv.count or 0) >= (inv.max or 0) then return reply(to, false, 'Inventory is full, so ' .. name .. ' can\'t come out.') end
        packets.inject(packets.new('outgoing', 0x029, {['Count'] = count, ['Bag'] = 17, ['Target Bag'] = 0,
            ['Current Index'] = slot, ['Target Index'] = 0x52}))
        reply(to, true, ('Took %s x%d out of the Recycle Bin.'):format(name, count))
    end

    -- the game's own Sort for one bag (the request its menu sends)
    local last_sort = 0
    local function mh_only(to, bagkey, bagkey2)        -- the Mog House bags can only be used inside one
        for _, bk in ipairs({bagkey, bagkey2}) do
            if MH_BAG[bk] and not mh_here()[bk] then
                reply(to, false, ('The %s can only be used %s.'):format(BAG_LABEL[bk]:lower(),
                    bk == 'storage' and 'in the Mog House' or 'in the Mog House or next to a Nomad Moogle'))
                return true
            end
        end
        return false
    end

    local function handle_sort(to, bagkey)
        if mh_only(to, bagkey) then return end
        if busy then return reply(to, false, 'Still busy with the last request.') end
        local now = os.clock()
        if now - last_sort < 2 then return reply(to, false, 'Sorted a moment ago.') end
        last_sort = now
        -- the inventory: this character's game does a real Sort through its own menu (so its menu order changes
        -- too), checked step by step; if a step doesn't work it stops and only combines split stacks
        if bagkey == 'inventory' and HV and HV.mem and HV.game_sort then
            busy = true
            reply(to, true, 'Sorting the inventory in the game\'s menu...')
            return HV.game_sort(function(ok, why)
                busy = false
                if ok then return reply(to, true, 'Sorted the inventory (the game\'s Auto sort).') end
                packets.inject(packets.new('outgoing', 0x03A, {['Bag'] = BAG_ID[bagkey]}))
                reply(to, false, 'Couldn\'t sort in the game\'s menu (' .. why .. '): split stacks combined only.')
            end)
        end
        packets.inject(packets.new('outgoing', 0x03A, {['Bag'] = BAG_ID[bagkey]}))
        reply(to, true, ('Sorted the %s (split stacks combined).'):format(BAG_LABEL[bagkey]:lower()))
    end

    local function handle_drop(to, bagkey, slot, id, count)
        if mh_only(to, bagkey) then return end
        if busy then return reply(to, false, 'Still busy with the last request.') end
        busy = true
        drop_one(bagkey, slot, id, count, function(ok, text)
            busy = false
            if ok then note_dropped(to, id, tonumber(text:match(' x(%d+)%.$')) or count) end
            reply(to, ok, text)
        end)
    end

    -- move one stack to another bag. The game only moves items in and out of the inventory, so a move
    -- between the satchel, sack and case goes through the inventory (it needs a free inventory space)
    local move_one
    function move_one(bagkey, slot, id, count, target, done, amount)
        local bag, tbag = BAG_ID[bagkey], BAG_ID[target]
        local stack = count                                  -- the stack as the viewer saw it
        count = math.max(1, math.min(amount or stack, stack))   -- how many to move
        local items = bag and windower.ffxi.get_items(bag)
        local it = items and items[slot]
        local name = item_name(id)
        if type(it) ~= 'table' or it.id ~= id or (it.count or 1) ~= stack then
            return done(false, name .. ' has moved since the list was read. Refresh and try again.')
        end
        if (it.status or 0) ~= 0 then
            return done(false, name .. (it.status == 5 and ' is equipped.' or ' is in use (equipped, bazaar or similar).'))
        end
        local bi = windower.ffxi.get_bag_info() or {}
        local tinfo = bi[target] or {}
        local left, coming, same, kin = pv.sent_left(tbag, bag, slot, id)
        if same or left >= 8 or bag ~= 0 and tbag ~= 0 and (kin or left > 0 and ((bi.inventory or {}).count or 0) >= ((bi.inventory or {}).max or 0)) or coming > 0 and (tinfo.count or 0) + coming >= (tinfo.max or 0) then
            return coroutine.schedule(function() move_one(bagkey, slot, id, stack, target, done, amount) end, 0.05)      -- (first what's on its way)
        end
        if (tinfo.count or 0) >= (tinfo.max or 0) then
            return done(false, ('The %s is full (or not available here).'):format(BAG_LABEL[target]:lower()))
        end
        local function put(from, s2)
            packets.inject(packets.new('outgoing', 0x029, {['Count'] = count, ['Bag'] = from, ['Target Bag'] = tbag,
                ['Current Index'] = s2, ['Target Index'] = 0x52}))
        end
        if bag == 0 or tbag == 0 then
            pv.sent_add(bag, slot, id, stack, tbag)
            put(bag, slot)
            return done(true, ('Moved %s x%d to the %s.'):format(name, count, BAG_LABEL[target]:lower()))
        end
        local inv = bi.inventory or {}
        if (inv.count or 0) >= (inv.max or 0) then
            return done(false, ('Inventory is full, so %s can\'t pass through it to the %s.'):format(name, BAG_LABEL[target]:lower()))
        end
        local now_inv = windower.ffxi.get_items(0) or {}
        local before = {}
        for s2 = 1, now_inv.max or 80 do
            local i2 = now_inv[s2]
            if type(i2) == 'table' and i2.id == id then before[s2] = i2.count or 1 end
        end
        local put_in = packets.new('outgoing', 0x029, {['Count'] = count, ['Bag'] = bag, ['Target Bag'] = 0,
            ['Current Index'] = slot, ['Target Index'] = 0x52})
        packets.inject(put_in)
        local tries = 0
        local function look()
            tries = tries + 1
            local inv2 = windower.ffxi.get_items(0) or {}
            for s2 = 1, inv2.max or 80 do
                local i2 = inv2[s2]
                if type(i2) == 'table' and i2.id == id and (i2.status or 0) == 0 then
                    local c = i2.count or 1
                    if (not before[s2] and c >= count) or (before[s2] and c >= before[s2] + count) then
                        pv.sent_add(0, s2, id, c, tbag)
                        put(0, s2)
                        return done(true, ('Moved %s x%d from the %s to the %s.'):format(name, count, BAG_LABEL[bagkey]:lower(), BAG_LABEL[target]:lower()))
                    end
                end
            end
            if tries < 60 then coroutine.schedule(look, 0.05)
            else done(false, name .. ' was moved to the inventory but no further (it didn\'t show up in time).') end
        end
        coroutine.schedule(look, 0.1)
    end

    local function handle_move(to, bagkey, slot, id, count, target, amount)
        if mh_only(to, bagkey, target) then return end
        if busy then return reply(to, false, 'Still busy with the last request.') end
        busy = true
        move_one(bagkey, slot, id, count, target, function(ok, text) busy = false; reply(to, ok, text) end, amount)
    end

    -- search: every bag this character can read (looking sends nothing to the server), matched by name
    local READ_ORDER = {}
    for _, l in ipairs({BAG_ORDER, MH_ORDER, WARD_ORDER, {'recycle'}}) do for _, bk in ipairs(l) do READ_ORDER[#READ_ORDER + 1] = bk end end
    local function handle_find(to, req, text)
        local low = text:lower()
        if not res_items then item(1) end
        local found, order, seen = {}, {}, {}
        for _, bk in ipairs(READ_ORDER) do
            local items = windower.ffxi.get_items(BAG_ID[bk])
            if type(items) == 'table' and items.max then
                for s2 = 1, items.max do
                    local it = items[s2]
                    if type(it) == 'table' and (it.id or 0) > 0 then
                        local hit = seen[it.id]
                        if hit == nil then
                            local r = res_items[it.id]
                            local en, enl = r and r.en and r.en:lower(), r and r.enl and r.enl:lower()
                            hit = (en and en:find(low, 1, true) or enl and enl:find(low, 1, true)) and true or false
                            seen[it.id] = hit
                        end
                        if hit then
                            local key = bk .. ':' .. it.id
                            if not found[key] then found[key] = 0; order[#order + 1] = key end
                            found[key] = found[key] + (it.count or 1)
                        end
                    end
                end
            end
        end
        local list = {}
        for _, key in ipairs(order) do if #list < 120 then list[#list + 1] = key .. ':' .. found[key] end end
        local parts = math.max(1, math.ceil(#list / PART))
        for p2 = 1, parts do
            local chunk = {}
            for i = (p2 - 1) * PART + 1, math.min(#list, p2 * PART) do chunk[#chunk + 1] = list[i] end
            send(to, ('isp fr %s %s %s %d %d %s'):format(to, req, me, p2, parts, #chunk > 0 and table.concat(chunk, ',') or '-'))
        end
    end

    -- gather: this character moves its own copies of an item into one of its bags (asked of every window)
    local function handle_gather(to, id, target, with_wardrobes, single)
        -- single: one character asked to bring all of it into one bag ("most": the bag holding the most),
        -- then the split stacks there are combined. Otherwise every character answers only if it moved some.
        local here = mh_here()
        local from = {}
        for _, bk in ipairs(BAG_ORDER) do from[#from + 1] = bk end
        for _, bk in ipairs(MH_ORDER) do if here[bk] then from[#from + 1] = bk end end
        if with_wardrobes then for _, wd in ipairs(my_wardrobes()) do from[#from + 1] = wd[1] end end
        if target == 'most' then                        -- the bag with the most of it (ties: the earlier bag, the inventory first)
            local best, bn = 'inventory', 0
            for _, bk in ipairs(from) do
                local items, n = windower.ffxi.get_items(BAG_ID[bk]) or {}, 0
                for s2 = 1, items.max or 0 do
                    local it = items[s2]
                    if type(it) == 'table' and it.id == id then n = n + (it.count or 1) end
                end
                if n > bn then best, bn = bk, n end
            end
            target = best
        end
        local function combine()                        -- the game's own "combine split stacks" for that bag
            if BAG_ID[target] then packets.inject(packets.new('outgoing', 0x03A, {['Bag'] = BAG_ID[target]})) end
        end
        local stacks = {}
        for _, bk in ipairs(from) do
            if bk ~= target then
                local items = windower.ffxi.get_items(BAG_ID[bk]) or {}
                for s2 = 1, items.max or 0 do
                    local it = items[s2]
                    if type(it) == 'table' and it.id == id and (it.status or 0) == 0 then stacks[#stacks + 1] = {bk, s2, it.count or 1} end
                end
            end
        end
        local name = item_name(id)
        if #stacks == 0 then                            -- nothing to gather: stays quiet (asked alone: says so)
            if single then combine(); reply(to, true, ('All the %s is already in the %s (stacks combined).'):format(name, BAG_LABEL[target]:lower())) end
            return
        end
        if MH_BAG[target] and not here[target] then
            return reply(to, false, ('has %s but can\'t reach the %s here.'):format(name, BAG_LABEL[target]:lower()))
        end
        if busy then return reply(to, false, 'Still busy with the last request, so ' .. name .. ' wasn\'t gathered.') end
        busy = true
        local moved, fails, i = 0, {}, 0
        local function step()
            i = i + 1
            local q = stacks[i]
            if not q then
                busy = false
                local text = moved > 0 and ('Gathered %s x%d into the %s%s.'):format(name, moved, BAG_LABEL[target]:lower(),
                    single and ' (stacks combined)' or '') or (name .. ' wasn\'t moved.')
                if #fails > 0 then text = text .. ' ' .. fails[1] end
                if single and moved > 0 then combine() end
                return reply(to, #fails == 0, text)
            end
            move_one(q[1], q[2], id, q[3], target, function(ok, text)
                if ok then moved = moved + q[3] else fails[#fails + 1] = text end
                if not ok and text:find('full') then i = #stacks end      -- the bag is full: stop
                coroutine.schedule(step, 0.05)
            end)
        end
        step()
    end

    -- Shared lists: with "Same junk and protect lists on all my characters" on, a change to either list
    -- on any character is sent to the others (Windower's messages between your game windows; no shared
    -- file), and each window saves the copy in its own settings. The newest copy wins, so a character
    -- that logs in later asks the others and takes theirs if it's newer.
    local share = {sig = nil, got = {}}
    local function lists_sig() return table.concat(st.junk or {}, ',') .. '|' .. table.concat(st.protect or {}, ',') .. '|' .. table.concat(st.sell or {}, ',') end
    local function share_send(stamp)
        if not stamp then st.lists_stamp = os.time(); save(); stamp = st.lists_stamp end
        for _, which in ipairs({'junk', 'protect', 'sell'}) do
            local ids = st[which] or {}
            local parts = math.max(1, math.ceil(#ids / 60))
            for p2 = 1, parts do
                local chunk = {}
                for i = (p2 - 1) * 60 + 1, math.min(#ids, p2 * 60) do chunk[#chunk + 1] = ids[i] end
                windower.send_ipc_message(('isp ls %s %d %s %d %d %s'):format(me, stamp, which, p2, parts, #chunk > 0 and table.concat(chunk, ',') or '-'))
            end
        end
    end
    function pv.share_set(on, quiet)
        st.share_lists = on and true or false
        save()
        windower.send_ipc_message(('isp share %s %s'):format(on and 'on' or 'off', me))
        if on then
            share.sig = lists_sig()
            share_send()                                -- the others take this character's lists
            if not quiet then msg('Junk and protect lists are now shared: your other characters use this character\'s lists, and a change on any of them reaches all.') end
        elseif not quiet then
            msg('Junk and protect lists are no longer shared. Each character keeps the lists it has now.')
        end
    end
    local function share_ipc(m)
        local on, from = m:match('^isp share (%a+) (%S+)$')
        if on then
            if from ~= me then st.share_lists = on == 'on'; save(); share.sig = lists_sig(); pv.render_if_open() end
            return true
        end
        local who = m:match('^isp lsreq (%S+)$')
        if who then
            if who ~= me and st.share_lists and (st.lists_stamp or 0) > 0 then share_send(st.lists_stamp) end
            return true
        end
        local lfrom, stamp, which, p2, parts, ids = m:match('^isp ls (%S+) (%d+) (%a+) (%d+) (%d+) (%S+)$')
        if lfrom then
            stamp, p2, parts = tonumber(stamp), tonumber(p2), tonumber(parts)
            if lfrom == me or not st.share_lists or (which ~= 'junk' and which ~= 'protect' and which ~= 'sell') then return true end
            if stamp < (st.lists_stamp or 0) then return true end      -- older than ours
            local key = lfrom .. stamp .. which
            local g = share.got[key] or {n = 0, parts = {}}
            share.got[key] = g
            if not g.parts[p2] then g.parts[p2] = ids; g.n = g.n + 1 end
            if g.n >= parts then
                local list = {}
                for i = 1, parts do for id in (g.parts[i] or ''):gmatch('%d+') do list[#list + 1] = tonumber(id) end end
                st[which] = list
                st.lists_stamp = stamp
                share.got[key] = nil
                share.sig = lists_sig()
                save()
                pv.render_if_open()
            end
            return true
        end
        return false
    end
    pv.share_ipc = share_ipc
    function pv.share_tick()                            -- a change made here goes to the others
        if not st.share_lists then share.sig = nil; return end
        local sig = lists_sig()
        if share.sig == nil then share.sig = sig
        elseif sig ~= share.sig then share.sig = sig; share_send() end
    end
    windower.register_event('login', function()
        coroutine.schedule(function() if st and st.share_lists then windower.send_ipc_message('isp lsreq ' .. me) end end, 8)
    end)
    windower.register_event('load', function()
        coroutine.schedule(function() if st and st.share_lists and me then windower.send_ipc_message('isp lsreq ' .. me) end end, 4)
    end)

    -- Auto-toss: once a second this window adds up how many of each item it holds across all its bags.
    -- When a junk item's total goes up (it arrived: a drop, a trade, a purchase), the new ones are dropped
    -- from the bag they landed in. Moving items between your own bags doesn't change the total, so it
    -- never counts as arriving, and what you already had is never touched. Protected and Rare/Ex items
    -- are never auto-tossed. After zoning or logging in it waits while the game loads your bags.
    local at = {totals = nil, per = nil, hold = os.clock() + 8, last = 0, queue = {}}
    local function at_hold(sec) at.totals, at.per, at.hold = nil, nil, os.clock() + (sec or 8) end
    pv.autotoss_hold = at_hold
    local function at_watched()
        local t = {'inventory'}
        if st.autotoss_all then
            for _, bk in ipairs({'satchel', 'sack', 'case'}) do t[#t + 1] = bk end
            for _, wd in ipairs(my_wardrobes()) do t[#t + 1] = wd[1] end
        end
        return t
    end
    local function at_count()
        local totals, per = {}, {}
        local watched = {}
        for _, bk in ipairs(at_watched()) do watched[bk] = true end
        for _, bk in ipairs(READ_ORDER) do
            local items = windower.ffxi.get_items(BAG_ID[bk])
            if type(items) == 'table' and items.max then
                for s2 = 1, items.max do
                    local it = items[s2]
                    if type(it) == 'table' and (it.id or 0) > 0 then
                        totals[it.id] = (totals[it.id] or 0) + (it.count or 1)
                        if watched[bk] then
                            per[bk] = per[bk] or {}
                            per[bk][it.id] = (per[bk][it.id] or 0) + (it.count or 1)
                        end
                    end
                end
            end
        end
        return totals, per
    end
    local function at_next()                            -- drop the next queued arrival (one at a time)
        if not st then at.queue = {}; return end      -- (logged out meanwhile)
        local q = table.remove(at.queue, 1)
        if not q then return end
        if busy then table.insert(at.queue, 1, q); return coroutine.schedule(at_next, 1) end
        local items = windower.ffxi.get_items(BAG_ID[q.bag]) or {}
        local slot, stack = nil, 0                      -- the stack it landed in (the biggest, if split)
        for s2 = 1, items.max or 0 do
            local it = items[s2]
            if type(it) == 'table' and it.id == q.id and (it.status or 0) == 0 and (it.count or 1) > stack then slot, stack = s2, it.count or 1 end
        end
        if not slot then return at_next() end           -- already gone: on to the next
        busy = true
        drop_one(q.bag, slot, q.id, stack, function(ok, text)
            busy = false
            local sp = sell_price(q.id)
            if ok then
                windower.add_to_chat(207, ('[InvSpacePlus] Auto-tossed %s x%d%s.'):format(item_name(q.id), math.min(q.n, stack),
                    sp and (' (~' .. comma(sp * math.min(q.n, stack)) .. 'g)') or ''))
            else
                windower.add_to_chat(167, '[InvSpacePlus] Auto-toss skipped: ' .. text)
            end
            coroutine.schedule(at_next, 0.6)
        end, q.n)
    end
    function pv.autotoss_tick()
        local now = os.clock()
        if now - at.last < 1 then return end
        at.last = now
        pv.share_tick()
        if not st.autotoss or demo then at.totals = nil; return end
        if now < at.hold then return end
        local totals, per = at_count()
        if not at.totals then at.totals, at.per = totals, per; return end      -- the starting point
        local arrived, kinds = {}, 0
        for id, c in pairs(totals) do
            local before = at.totals[id] or 0
            if c > before then arrived[id] = c - before; kinds = kinds + 1 end
        end
        if kinds > 12 then at_hold(5); return end      -- the bags were reloading (zone, login): start again
        for id, n in pairs(arrived) do
            if listed(st.junk, id) and not listed(st.protect, id) and not rex_label(id) then
                for bk, ids in pairs(per) do              -- the watched bag it landed in
                    local gain = (ids[id] or 0) - ((at.per[bk] or {})[id] or 0)
                    if gain > 0 then at.queue[#at.queue + 1] = {bag = bk, id = id, n = math.min(gain, n)}; break end
                end
            end
        end
        at.totals, at.per = totals, per
        if #at.queue > 0 and not at.running then
            at.running = true
            coroutine.schedule(function() at.running = false; at_next() end, 0.3)
        end
    end
    windower.register_event('incoming chunk', function(id)
        if id == 0x00A or id == 0x00B then at_hold(8) end    -- zoning: the bags reload
    end)
    windower.register_event('login', function() at_hold(10) end)

    -- Treasury (another addon) has its own auto-drop. With both on, the two would try to drop the same
    -- items, so turning auto-toss on turns Treasury's off for this character, and says so. It reads
    -- Treasury's settings file to see whether its auto-drop is on (this character's section, else global).
    function pv.treasury_check()
        if not st or not st.autotoss or not me then return end
        local f = windower.windower_path and io.open(windower.windower_path .. 'addons/Treasury/data/settings.xml', 'r')
        if not f then return end
        local xml = f:read('*a'); f:close()
        local function autodrop_in(section)
            local body = xml:match('<' .. section .. '>(.-)</' .. section .. '>')
            local v = body and body:match('<AutoDrop>%s*(%a+)%s*</AutoDrop>')
            return v and v:lower()
        end
        local on = autodrop_in(me:lower()) or autodrop_in('global')
        if on ~= 'true' then return end
        windower.send_command('treasury autodrop off')
        windower.add_to_chat(207, '[InvSpacePlus] Treasury\'s auto-drop was on, so it has been turned off for this character:'
            .. ' with both on, the two addons would drop the same items. InvSpacePlus\'s auto-toss handles junk now'
            .. ' (//tr autodrop on switches back).')
    end
    hooks.treasury_check = pv.treasury_check
    windower.register_event('login', function() coroutine.schedule(function() pv.treasury_check() end, 12) end)
    windower.register_event('load', function() coroutine.schedule(function() pv.treasury_check() end, 6) end)

    local function toss_junk(to, ids, with_wardrobes)
        if busy then return reply(to, false, 'Still busy with the last request.') end
        local want = {}
        for _, id in ipairs(ids) do if not listed(st.protect, id) then want[id] = true end end
        local queue = {}
        local bags = {}                                         -- inventory first, then the bags that need a move;
        for _, bk in ipairs(BAG_ORDER) do bags[#bags + 1] = bk end   -- the Mog House bags only where they can be used
        local here = mh_here()
        for _, bk in ipairs(MH_ORDER) do if here[bk] then bags[#bags + 1] = bk end end
        if with_wardrobes then for _, wd in ipairs(my_wardrobes()) do bags[#bags + 1] = wd[1] end end
        for _, bk in ipairs(bags) do
            local items = windower.ffxi.get_items(BAG_ID[bk]) or {}
            for s = 1, items.max or 80 do
                local it = items[s]
                if type(it) == 'table' and want[it.id] and (it.status or 0) == 0 then queue[#queue + 1] = {bk, s, it.id, it.count or 1} end
            end
        end
        if #queue == 0 then return reply(to, true, 'No junk found.') end
        busy = true
        local done_n, fails, got, i = 0, {}, {}, 0
        local function step()
            i = i + 1
            local q = queue[i]
            if not q then
                busy = false
                local parts = {}
                for id, c in pairs(got) do parts[#parts + 1] = ('%s x%d'):format(item_name(id), c) end
                table.sort(parts)
                local text = done_n > 0 and ('Tossed ' .. table.concat(parts, ', ') .. '.') or 'Nothing tossed.'
                if #fails > 0 then text = text .. ' Skipped: ' .. table.concat(fails, ' ') end
                return reply(to, #fails == 0, text)
            end
            drop_one(q[1], q[2], q[3], q[4], function(ok, text)
                if ok then done_n = done_n + 1; got[q[3]] = (got[q[3]] or 0) + q[4]; note_dropped(to, q[3], q[4], done_n == 1)
                else fails[#fails + 1] = text end
                coroutine.schedule(step, 0.6)
            end)
        end
        step()
    end

    --------------------------------------------------------------- the viewer's side: the window
    -- Built once for each list it shows (U), then only moved and recoloured as you hover, mark and drag,
    -- so it doesn't flicker. Backgrounds are text slabs (other addons' text doesn't show through them),
    -- except each list's icon strip: item icons are pictures, and Windower draws pictures under all text,
    -- so the strip is a picture background with the icons on it.
    local w = {open = false}        -- target, bag, req, items, max, count, marked, junk_mark, status
    local function ibag(it) return it and it.bag or w.bag end              -- the bag an item in the window is really in
    local function here(bag) return bag == w.bag or (w.bag == 'wardrobes' and WARD_BAG[bag]) end   -- shown in the window now?
    function pv.render_if_open() if w.open then pv.render() end end
    -- a new list while a drop or move effect plays waits for the effect to end (else the lines below
    -- would move up under it); the effect's end redraws the window anyway
    function pv.render_soon()
        if w.poof or (w.fx and not w.fx.ended) then return end
        pv.render()
    end
    local pop = nil                 -- a small right-click list: {x, y, entries = {{text, act}}}
    -- how full one of the shown character's bags is: {count, max}, or nil if not known yet
    local function bag_fill(name, bk)
        if w.target == name and w.bag == bk and w.max and w.max > 0 then return {w.count or 0, w.max} end
        local t = bc_of[name] and bc_of[name][bk]
        if t then return t end
        for _, wd in ipairs(wd_of[name] or {}) do if wd[1] == bk then return {wd[2], wd[3]} end end
        return nil
    end
    local function fill_col(f)
        if f[1] >= f[2] then return RED elseif f[1] >= f[2] * 0.9 then return ORANGE end
        return GREY
    end
    local P = nil                   -- the pop-up's objects
    local U = nil                   -- the window's objects
    local reqn = 0
    local last_up = {t = 0}         -- for double-clicks
    local cw_seen = {}              -- measured text width of each column
    local text_h = {}               -- measured height of a line of text, by font size
    local text_cw = {}              -- measured width of one character, by font size (item text is fixed-width)
    local help_w = {}               -- measured width of the help line, by font size
    local shift_down = false        -- for typing an item name into the junk / protect list
    local geo_w = nil               -- the window's place {x, y, w, h}
    local els = {}                  -- what can be clicked in the window
    local wdrag = nil

    local DEMO_ITEMS = {            -- demo mode: made-up contents, and nothing is ever dropped
        {1, 4096, 12, 0}, {2, 640, 3, 0}, {3, 847, 9, 0}, {4, 4112, 6, 0}, {5, 16588, 1, 5},
        {6, 18270, 1, 0}, {7, 1126, 1, 0}, {8, 13014, 1, 0}, {9, 4116, 12, 0}, {10, 857, 4, 0},
    }

    -- item icons, taken from the game's files once and kept in icons/items/<id>.bmp
    local ICON_DIR = PATH .. 'icons/items/'
    local extractor = nil
    local icon_queue, icon_queued = {}, {}
    local function icon_path(id)
        local p = ICON_DIR .. id .. '.bmp'
        return windower.file_exists(p) and p or nil
    end
    local function extract(id)
        if extractor == nil then
            local ok, m = pcall(require, 'icon_extractor')
            extractor = ok and m or false
        end
        if not extractor then return nil end
        if not windower.dir_exists(ICON_DIR) then windower.create_dir(ICON_DIR) end
        local p = ICON_DIR .. id .. '.bmp'
        if windower.file_exists(p) then return p end
        local tmp = p .. '.' .. me .. '.tmp'       -- each game window writes its own file, then moves it into place
        local ok = pcall(extractor.item_by_id, id, tmp)
        if ok and windower.file_exists(tmp) then
            if windower.file_exists(p) then os.remove(tmp) else os.rename(tmp, p) end
        else
            os.remove(tmp)
        end
        return icon_path(id)
    end

    local function set_status(ok, text, undo) w.status, w.status_ok, w.undo = text, ok, undo end   -- undo: {list, id, at}


    -- what a row says, and whether it can be dropped
    local function row_info(it)
        local name = item_name(it.id)
        local txt = name .. (it.count > 1 and (' x' .. it.count) or '')
        local can, why = true, nil
        local tags = {}
        if it.status == 5 then can, why = false, 'equipped'; tags[#tags + 1] = cs(GREY) .. '(equipped)' .. '\\cr'
        elseif it.status ~= 0 then can, why = false, 'in use'; tags[#tags + 1] = cs(GREY) .. '(in use)' .. '\\cr' end
        if listed(st.protect, it.id) then can, why = false, 'protected'; tags[#tags + 1] = cs(TEAL) .. '[protected]' .. '\\cr' end
        if listed(st.junk, it.id) then                  -- junk shows what an NPC would pay for the stack
            local sp = sell_price(it.id)
            tags[#tags + 1] = cs(ORANGE) .. '[junk' .. (sp and (' ~' .. comma(sp * it.count) .. 'g') or '') .. ']' .. '\\cr'
        end
        local rex = rex_label(it.id)
        if rex then tags[#tags + 1] = cs(RED) .. rex .. '\\cr' end
        local sn = w.slip_hl and slip_of(it.id)          -- "Highlight what goes on a Storage Slip"
        if sn then tags[#tags + 1] = cs(TEAL) .. ('[slip %02d]'):format(sn) .. '\\cr'; if can then txt = cs(TEAL) .. txt .. '\\cr' end end
        if it.bag and w.bag == 'wardrobes' then          -- the combined list: which wardrobe it's in
            local wn = it.bag:match('(%d)$') or '1'
            tags[#tags + 1] = cs(GREY) .. '(W' .. wn .. ')' .. '\\cr'
        end
        local body = (can and txt or (cs(GREY) .. txt .. '\\cr')) .. (#tags > 0 and (' ' .. table.concat(tags, ' ')) or '')
        return body, can, why
    end
    -- items marked to drop: any number, in any of that character's bags (switching bags keeps them), kept until
    -- dropped, unmarked, another character is opened, or three minutes without a click
    local function mark_key(it, bag) return (bag or ibag(it)) .. ':' .. it.slot .. ':' .. it.id end
    local function marks()
        if w.marked and w.marked_who ~= w.target then w.marked = nil end
        return w.marked
    end
    local function is_marked(it) local m = marks(); return m and m[mark_key(it)] ~= nil end
    local function mark_kind(it) local m = marks(); local e = m and m[mark_key(it)]; return e and e.kind end
    local function count_kind()
        local n, bags = 0, {}
        for _, e in pairs(marks() or {}) do n = n + 1; bags[e.bag] = true end
        local nb = 0; for _ in pairs(bags) do nb = nb + 1 end
        return n, nb
    end
    local BLUE = {90, 150, 255}
    -- mark or unmark an item: double left-click = to move (blue), double right-click = to drop (red)
    local function toggle_mark(it)
        local k = mark_key(it)
        local m = marks()
        if m and m[k] then
            m[k] = nil
            if w.marked_last == k then w.marked_last = nil end
            if not next(m) then w.marked = nil end
            local n = count_kind()
            set_status(true, n == 0 and (item_name(it.id) .. ' unmarked.') or ('%s unmarked; %d still marked.'):format(item_name(it.id), n))
        else
            local _, can, why = row_info(it)
            w.marked = m or {}
            w.marked_who = w.target
            w.marked[k] = {bag = ibag(it), slot = it.slot, id = it.id, count = it.count, can = can, why = why, t = os.clock()}
            w.marked_last = k
            local n, nb = count_kind()
            local where = nb > 1 and (' in ' .. nb .. ' bags') or ''
            local rex = rex_label(it.id)
            if rex then
                set_status(false, item_name(it.id) .. ' is ' .. rex .. ': marked. Fine to move; only drop it if you\'re sure (the Recycle Bin keeps it until you zone).')
            elseif not can then
                set_status(false, ('%s marked (it can\'t be dropped: %s, but it can be moved). %d marked%s.'):format(item_name(it.id), why, n, where))
            else
                set_status(true, ('%d marked%s. Press Drop or Move at the bottom left; double-click one again to unmark it. Other bags keep their marks.'):format(n, where))
            end
        end
        w.marked_t = os.clock()
        pv.decorate()
    end
    local function mark_count()
        local n, bags = 0, {}
        for _, e in pairs(marks() or {}) do n = n + 1; bags[e.bag] = true end
        local nb = 0; for _ in pairs(bags) do nb = nb + 1 end
        return n, nb
    end
    local LIST_LABEL = {junk = 'Junk list', protect = 'Protected', sell = 'Sell list'}
    local function plain(str) return (str:gsub('\\cs%b()', ''):gsub('\\cr', '')) end
    -- How wide some words are, in letters of Consolas: there it's their number, in the other fonts each letter has its own width
    -- (faces.lua). text_cw holds what one such letter measures in the game, whichever the font.
    pv.FACES = require('faces')
    function pv.face(name)
        name = name or st.font
        for _, f in ipairs(pv.FACES) do if f.name == name then return f end end
        if name:lower():find('mono', 1, true) or name:lower():find('cour', 1, true) or name:lower():find('consol', 1, true) then return pv.FACES[1] end
        return pv.FACES[2]                              -- (one typed in by name: taken as about as wide as Arial, then measured)
    end
    function pv.un(str, name)
        str = plain(str)
        local f = pv.face(name)
        if f.mono then return #str end
        local n = 0
        for i = 1, #str do
            local c = str:byte(i)
            n = n + (f.b[c - 31] or (c < 128 or c >= 192) and 560 or 0)
        end
        return n / 550
    end
    function pv.sp(n) return string.rep(' ', math.max(0, math.floor(n / pv.un(' ') + 0.5))) end      -- as many spaces as fill n letters
    -- a line cut to n letters, colors and all
    function pv.cut(str, n)
        if pv.un(str) <= n then return str end
        local out, left, i = {}, math.max(1, n - pv.un('..')), 1
        while i <= #str do
            local code = str:match('^\\cs%b()', i) or str:match('^\\cr', i)
            if code then out[#out + 1] = code; i = i + #code
            else
                left = left - pv.un(str:sub(i, i))
                if left < 0 then break end
                out[#out + 1] = str:sub(i, i); i = i + 1
            end
        end
        return table.concat(out) .. '..\\cr'
    end
    local function row_text(r)                          -- a marked row shows by its red bar (and the status line)
        if r.it.add and w.view == 'slips' then
            local sl = w.slips
            if not sl or not sl.got then return cs(GREY) .. 'Asking ' .. shown_name(w.target) .. ' what\'s on its slips...' .. '\\cr' end
            if #sl.have == 0 then return cs(GREY) .. shown_name(w.target) .. ' has no Storage Slips.' .. '\\cr' end
            local e = sl.list[w.slip_sel]
            return cs(GOLD) .. ('Storage Slip %02d'):format(w.slip_sel) .. '\\cr' .. cs(GREY) .. ('  %d stored, in the %s   (click: another slip)'):format(
                e and #e.ids or 0, e and BAG_LABEL[e.bag] and BAG_LABEL[e.bag]:lower() or '?') .. '\\cr'
        end
        if r.it.sliprow then return item_name(r.it.id) end
        if r.it.add then
            local find = w.view == 'find'
            if w.input then return cs(GOLD) .. '> ' .. w.input .. '_' .. '\\cr' .. cs(GREY) .. (find and '   Enter: search   Esc: cancel' or '   Enter: add   Esc: cancel') .. '\\cr' end
            if find and w.find then return cs(TEAL) .. 'Find: ' .. w.find.text .. '\\cr' .. cs(GREY) .. '   (click to search again)' .. '\\cr' end
            return cs(TEAL) .. (find and '+ Find an item on every character...' or '+ Add item...') .. '\\cr'
        end
        if r.it.sugg then                               -- a suggestion while typing
            local listed_already = listed(st[w.view] or {}, r.it.id)
            return item_name(r.it.id) .. cs(GREY) .. (listed_already and '  (already on the list)' or '  click to add') .. '\\cr'
        end
        if r.it.toggle == 'share_lists' then
            return cs(st.share_lists and GREEN or GREY) .. (st.share_lists and '[x]' or '[ ]') .. '\\cr'
                .. ' Same junk, sell and protect lists on all my characters'
        end
        if r.it.toggle == 'sell_open' then
            return cs(st.sell_open and GREEN or GREY) .. (st.sell_open and '[x]' or '[ ]') .. '\\cr' .. ' Sell This List When I Open A Shop'
        end
        if r.it.toggle == 'autotoss' then
            return cs(st.autotoss and GREEN or GREY) .. (st.autotoss and '[x]' or '[ ]') .. '\\cr' .. ' Auto-toss junk when it arrives'
                .. cs(GREY) .. '  (never protected or Rare/Ex items)' .. '\\cr'
        end
        if r.it.toggle == 'autotoss_all' then
            return '   ' .. cs(st.autotoss_all and GREEN or GREY) .. (st.autotoss_all and '[x]' or '[ ]') .. '\\cr'
                .. (st.autotoss and ' ' or cs(GREY) .. ' ') .. 'from every carried bag, not just the inventory' .. (st.autotoss and '' or '\\cr')
        end
        if r.it.listrow then
            local sp = w.view == 'junk' and sell_price(r.it.id)
            return item_name(r.it.id) .. (sp and (cs(GREY) .. ('  ~%sg each'):format(comma(sp)) .. '\\cr') or '')
        end
        if r.it.findrow then                            -- a search result: whose, and which bag
            local f = r.it.findrow
            return item_name(r.it.id) .. (r.it.count > 1 and (' x' .. r.it.count) or '')
                .. cs(GREY) .. '  ' .. shown_name(f.owner) .. ', ' .. BAG_LABEL[f.bag] .. '\\cr'
        end
        return (row_info(r.it))
    end
    -- the rows of the junk or protect list (first row: "+ Add item...")
    -- names matching what's being typed in "+ Add item...", best first: names that start with it, then
    -- shorter names (one line per name; up to 8)
    local sug_cache = {}
    local function suggest(text)
        text = (text or ''):gsub('^%s+', ''):gsub('%s+$', '')
        if #text < 2 then return {} end
        if sug_cache.text == text then return sug_cache.ids end
        if not res_items then item(1) end
        local low, out, seen = text:lower(), {}, {}
        for id, r in pairs(res_items or {}) do
            local en = r.en
            if en and en ~= '' and not seen[en] then
                local at = en:lower():find(low, 1, true)
                if at then seen[en] = true; out[#out + 1] = {id = id, pre = at == 1, en = en} end
            end
        end
        table.sort(out, function(a, b)
            if a.pre ~= b.pre then return a.pre end
            if #a.en ~= #b.en then return #a.en < #b.en end
            return a.en < b.en
        end)
        local ids = {}
        for i = 1, math.min(8, #out) do ids[i] = out[i].id end
        sug_cache.text, sug_cache.ids = text, ids
        return ids
    end
    pv.suggest = suggest

    local function list_rows(which)
        local rows = {{slot = 0, id = 0, count = 1, status = 0, add = true}}
        if (which == 'junk' or which == 'protect' or which == 'sell') and w.input then   -- suggestions while typing
            for i, id in ipairs(suggest(w.input)) do rows[#rows + 1] = {slot = -i, id = id, count = 1, status = 0, sugg = true} end
        end
        if which == 'junk' or which == 'protect' or which == 'sell' then    -- share the lists with every character
            rows[#rows + 1] = {slot = -22, id = 0, count = 1, status = 0, toggle = 'share_lists'}
        end
        if which == 'sell' then rows[#rows + 1] = {slot = -23, id = 0, count = 1, status = 0, toggle = 'sell_open'} end
        if which == 'junk' then                                              -- the auto-toss switches
            rows[#rows + 1] = {slot = -20, id = 0, count = 1, status = 0, toggle = 'autotoss'}
            rows[#rows + 1] = {slot = -21, id = 0, count = 1, status = 0, toggle = 'autotoss_all'}
        end
        if which == 'slips' then                        -- the slip's pieces (which slip: the line under the tabs)
            local e, out = w.slips and w.slip_sel and w.slips.list[w.slip_sel], {}
            for i, id in ipairs(e and e.ids or {}) do out[#out + 1] = {slot = i, id = id, count = 1, status = 0, sliprow = true} end
            return out
        end
        if which == 'find' then
            for i, f in ipairs(w.find and w.find.rows or {}) do
                rows[#rows + 1] = {slot = i, id = f.id, count = f.count, status = 0, findrow = f}
            end
            return rows
        end
        for i, id in ipairs(st[which] or {}) do rows[#rows + 1] = {slot = i, id = id, count = 1, status = 0, listrow = true} end
        return rows
    end
    -- an item by name (or id): exact name first, else the only name containing the text
    local function find_item(t)
        local id = tonumber(t)
        if id then return id, {} end
        if not res_items then item(1) end
        local low, hits = t:lower(), {}
        for rid, r in pairs(res_items) do
            local en, enl = r.en and r.en:lower(), r.enl and r.enl:lower()
            if en == low or enl == low then return rid, {} end
            if (en and en:find(low, 1, true)) or (enl and enl:find(low, 1, true)) then hits[#hits + 1] = rid end
        end
        if #hits == 1 then return hits[1], hits end
        return nil, hits
    end

    local function junk_here()
        local n = 0
        for _, it in ipairs(w.items or {}) do if listed(st.junk, it.id) and not listed(st.protect, it.id) and it.status == 0 then n = n + 1 end end
        return n
    end

    local function sizes()
        local ms = st.size * st.peerwin.scale
        local k = ms / 22
        local z = {ms = ms, k = k}
        z.mh = math.max(16, math.floor(ms * 0.98 + 0.5))      -- one row (also the icon size)
        z.fs = math.max(7, math.floor(ms * 0.47 * pv.face().size + 0.5))
        z.p = math.floor(6 * k + 0.5) + 2
        z.bw = st.border.on and math.max(1, math.floor(st.border.width * k + 0.5)) or 1
        local thin = slab_m and math.ceil(slab_m.lh - 0.25) or 2      -- a line can't be flatter than this: the upright ones are made alike
        z.bw = math.max(thin, z.bw)
        z.cb = math.max(thin, math.floor(k + 0.5))            -- each list's border
        return z
    end
    -- put text at its place: by its measured height when known, else by an estimate (no jump at the corner)
    local function place_text(t, x, y, h, fs, center_w)
        local th = text_h[fs] or math.floor(fs * 1.55 + 0.5)
        if center_w then
            local tw = t:extents()
            x = x + math.floor((center_w - ((tw and tw > 0) and tw or fs)) / 2)
        end
        t:pos(x, y + math.floor((h - th) / 2))
    end

    -- Windower draws a new text object from the frame after it is made, so a rebuilt window would blink
    -- for a frame. When the window is rebuilt, the old one stays up two more frames, then goes.
    local retired = {}
    local function destroy_U(now)
        if U then
            if now then for _, o in ipairs(U.all) do o:destroy() end
            else retired[#retired + 1] = {all = U.all, frames = 120} end
        end
        U, els = nil, {}
        if bagwin then bagwin = nil; redraw() end       -- the panel's text under it comes back
    end
    local function retire_tick()
        for i = #retired, 1, -1 do
            local r = retired[i]
            r.frames = r.frames - 1
            -- gone once the window replacing it is on screen (its text measured, one frame later), or after ~2 s
            if U and U.ready and not r.ready_seen then r.ready_seen = true; r.frames = math.min(r.frames, 1) end
            if r.frames <= 0 or not U then
                for _, o in ipairs(r.all) do o:destroy() end
                table.remove(retired, i)
            end
        end
        if U and U.veiled then                          -- never kept hidden for more than ~2 s
            U.veil_frames = (U.veil_frames or 0) - 1
            if U.veil_frames <= 0 then pv.veil_lift() end
        end
    end
    -- A new window is kept out of sight, far off the right of the screen, until its text is measured
    -- and its columns fit; then it is moved into place in one step and the old window goes. Moving is
    -- cheap for Windower, while changing every piece's transparency took it several frames to catch up.
    local VEIL_DX = 30000
    local function veil_push()                          -- anything just placed on screen goes back out of sight
        if not (U and U.veiled) then return end
        for _, o in ipairs(U.all) do
            local x, y = o:pos()
            if x and x < VEIL_DX / 2 then o:pos(x + VEIL_DX, y) end
        end
    end
    function pv.veil_lift()
        if not (U and U.veiled) then return end
        U.veiled = false
        for _, o in ipairs(U.all) do
            local x, y = o:pos()
            if x and x >= VEIL_DX / 2 then o:pos(x - VEIL_DX, y) end
        end
        for _, r in ipairs(retired) do r.frames = math.min(r.frames, 1) end   -- the old one goes next frame
    end
    local function destroy_P()
        if P and P.side then for _, o in ipairs(P.side) do o:destroy() end end
        if P then for _, o in ipairs(P.all) do o:destroy() end end
        P = nil
    end

    -- where everything goes: called after building, when columns are measured, while dragging, on resize
    -- an item just dropped from this window: kept out of sight until the owner's next list (or 4 s)
    local function is_gone(it)
        local g = w.gone
        if not g or not it or g.target ~= w.target or g.bag ~= ibag(it) then return false end
        if os.clock() > g.ends then w.gone = nil; return false end
        return it.slot == g.slot and it.id == g.id
    end
    local function layout()
        if not U then return end
        local z = sizes()
        local mh, fs, p, bw, cb, k = z.mh, z.fs, z.p, z.bw, z.cb, z.k
        local b = st.border
        local bcol = {b.red, b.green, b.blue}
        local bgc = {st.bg.red, st.bg.green, st.bg.blue}
        local areac = {math.min(255, st.bg.red + 10), math.min(255, st.bg.green + 12), math.min(255, st.bg.blue + 16)}
        local icw = mh                                         -- icon strip width
        local tpad = math.floor(5 * k + 0.5)
        local ncols = #U.cols
        local nrows = ROWS                                     -- always full height: the window keeps its size
        -- each list as wide as its longest line: worked out from the width of one character once that is
        -- known (fixed-width text), so a new list is the right size from its first frame
        local est = {}
        if text_cw[fs] and text_cw[fs] >= fs * 0.45 then
            for _, r in ipairs(U.rows) do
                local n = pv.un(row_text(r))
                est[r.col] = math.max(est[r.col] or 0, math.ceil(n * text_cw[fs]) + 2)
            end
        end
        -- every list the same width, room for a long line ("Chrono Bullet x97 (equipped) Ex"), so the
        -- window keeps one size from bag to bag and only its text changes when you switch (Windower is
        -- slow to redraw resized backgrounds). Only a longer line than that widens it, and it stays wide.
        -- The junk, sell, protect and find lists have long lines: two wide lists there, as wide together as a bag's four, and
        -- that width isn't kept for the bags. Never wider than the screen: what's longer then ends in ".."
        local ws = windower.get_windower_settings()
        local extra = cb * 2 + icw + tpad * 2
        local text_w = math.ceil(LINE_CHARS * (text_cw[fs] or fs * 0.6))
        U.text_ws = U.text_ws or {}
        if ncols < 4 then text_w = math.floor((4 * (extra + math.max(text_w, U.text_ws[4] or 0)) + p * 2 * (4 - ncols)) / ncols) - extra end
        for c = 1, ncols do text_w = math.max(text_w, cw_seen[c] or 0, est[c] or 0) end
        text_w = math.max(U.text_ws[ncols] or 0, text_w)
        U.text_ws[ncols] = math.min(text_w, math.floor((ws.ui_x_res - bw * 2 - p * 2 - p * 2 * (ncols - 1)) / ncols) - extra)
        U.text_w = U.text_ws[ncols]
        local colw, grid_w = {}, 0
        for c = 1, ncols do
            colw[c] = cb * 2 + icw + tpad * 2 + U.text_w
            grid_w = grid_w + colw[c]
        end
        local cgap = p * 2
        grid_w = grid_w + cgap * (ncols - 1)
        local grid_h = nrows * mh + cb * 2
        local th = mh + math.floor(p / 2)                      -- title bar
        local tabs_h = mh
        local fg = st.btn_frames and math.max(3, math.floor(p * 0.6)) or 0      -- (between the two rows of buttons)
        U.fg = fg
        local foot_h = mh * 4 + fg
        local hfs = math.max(6, fs - 1)
        local hw = help_w[hfs] or (text_cw[hfs] and math.ceil(pv.un(U.help:text()) * text_cw[hfs])) or 0
        local ntabs = 0
        for _, tb in ipairs(U.tabs) do if not tb.off and not tb.foot then ntabs = ntabs + (tb.wide and 1.7 or 1) end end
        local width = math.min(ws.ui_x_res, math.max(bw * 2 + p * 2 + grid_w, math.floor(z.ms * 26), bw * 2 + p * 4 + hw))
        -- the tabs, each as wide as its name and count plus a gap; onto a second line if they don't fit
        local tcw = text_cw[fs] or fs * 0.62
        local tavail = width - bw * 2 - p * 2
        local trow_x, trows = 0, 1
        U.tab_ws, U.tab_row, U.row_ws = {}, {}, {}
        for i, tb in ipairs(U.tabs) do
            if not tb.off and not tb.foot then
                local tw = math.ceil((pv.un(tb.t:text()) + 4) * tcw)
                if trow_x > 0 and trow_x + tw > tavail then trows, trow_x = trows + 1, 0 end
                U.tab_ws[i], U.tab_row[i] = tw, trows
                trow_x = trow_x + tw
                U.row_ws[trows] = trow_x
            end
        end
        U.tab_rows = trows
        tabs_h = mh * trows + (w.view == 'slips' and mh or 0)   -- the Slips page: a line under the tabs for the slip shown
        local height = bw * 2 + th + p + tabs_h + p + grid_h + p + foot_h + p

        local x, y
        if st.peerwin.x >= 0 then x, y = st.peerwin.x, st.peerwin.y
        else
            -- beside the panel: the side is chosen once when the window opens (where there's more room),
            -- and the window grows away from the panel, so it doesn't jump sides while its size settles
            local gx, gy, gw = geo.x or 100, geo.y or 100, geo.w or 200
            if not w.side then
                w.side = (gx - 6 >= ws.ui_x_res - (gx + gw + 6)) and 'left' or 'right'
            end
            if w.side == 'left' then x = gx - 6 - width else x = gx + gw + 6 end
            y = gy
        end
        x = math.max(0, math.min(x, ws.ui_x_res - width))
        y = math.max(0, math.min(y, ws.ui_y_res - height))
        geo_w = {x = x, y = y, w = width, h = height}
        if not bagwin or bagwin.x ~= x or bagwin.y ~= y or bagwin.w ~= width or bagwin.h ~= height then
            bagwin = {x = x, y = y, w = width, h = height}
            redraw()                                    -- hides the panel's text under the window
        end
        els = {}

        -- the window's border and background. The background is pieces around the lists, not one sheet,
        -- so the icon strips (pictures) aren't covered.
        local ix, iy, iw, ih = x + bw, y + bw, width - bw * 2, height - bw * 2
        slab_put(U.edge[1], x, y, width, bw, bcol, 255, true)
        slab_put(U.edge[2], x, y + height - bw, width, bw, bcol, 255, true)
        slab_put(U.edge[3], x, y, bw, height, bcol, 255, true)      -- (the upright ones close the corners)
        slab_put(U.edge[4], x + width - bw, y, bw, height, bcol, 255, true)
        local gx0, gy0 = ix + p, iy + th + p + tabs_h + p
        slab_put(U.top, ix, iy, iw, gy0 - iy + cb, bgc, 245)
        slab_put(U.bar, ix, iy, iw, th, {math.floor(b.red * 0.35), math.floor(b.green * 0.35), math.floor(b.blue * 0.35)}, 255)
        do                                              -- the status line's row is a picture, so icons can sit on it
            local fy0 = y + height - bw - p - foot_h
            local sy = fy0 + fg + mh * 2
            if U.fresh then
                slab_put(U.bottom, ix, gy0 + grid_h - cb, iw, iy + ih - (gy0 + grid_h) + cb, bgc, 245); U.bottom2:hide(); U.drop_back:hide()
            else
                slab_put(U.bottom, ix, gy0 + grid_h - cb, iw, sy - (gy0 + grid_h) + cb, bgc, 245)      -- (these reach under the frames' lines)
                slab_put(U.bottom2, ix, sy + mh, iw, iy + ih - (sy + mh), bgc, 245)
                U.drop_back:pos(ix, sy); U.drop_back:size(iw, mh); U.drop_back:show()
            end
        end
        slab_put(U.left, ix, gy0, p + cb, grid_h, bgc, 245)
        slab_put(U.right, gx0 + grid_w - cb, gy0, ix + iw - (gx0 + grid_w) + cb, grid_h, bgc, 245)

        -- each list: a bordered box, an icon strip on the left, the names on the right
        local cx = gx0
        for c, col in ipairs(U.cols) do
            local cw = colw[c]
            slab_put(col.edge[1], cx, gy0, cw, cb, bcol, 255, true)
            slab_put(col.edge[2], cx, gy0 + grid_h - cb, cw, cb, bcol, 255, true)
            slab_put(col.edge[3], cx, gy0, cb, grid_h, bcol, 255, true)
            slab_put(col.edge[4], cx + cw - cb, gy0, cb, grid_h, bcol, 255, true)
            local ax, ay, aw, ah = cx + cb + icw, gy0 + cb, cw - cb * 2 - icw, grid_h - cb * 2
            local pf = w.poof
            if pf and pf.col == c and U.poof_back then        -- a gap around the dropped line, for the poof
                local hy0 = math.max(ay, ay + (pf.row - 1) * mh - mh)
                local hy1 = math.min(ay + ah, ay + pf.row * mh + mh)
                slab_put(col.area, ax, ay, aw, hy0 - ay, areac, 250)
                slab_put(col.area2, ax, hy1, aw, ay + ah - hy1, areac, 250)
                U.poof_back:color(areac[1], areac[2], areac[3]); U.poof_back:alpha(250)
                U.poof_back:pos(ax, hy0); U.poof_back:size(aw, hy1 - hy0); U.poof_back:show()
                local ps = math.floor(mh * 3)
                pf.x = cx + cb + icw + tpad + math.floor(mh * 1.2) - math.floor(ps / 2)
                pf.y = ay + (pf.row - 1) * mh + math.floor(mh / 2) - math.floor(ps / 2)
                pf.s = ps
            else
                slab_put(col.area, ax, ay, aw, ah, areac, 250)
                if not (w.poof_tail and w.poof_tail.col == c) then col.area2:hide() end
            end
            col.strip:pos(cx + cb, gy0 + cb); col.strip:size(icw, grid_h - cb * 2)
            if U.fresh then col.strip:hide() else col.strip:show() end
            if c < ncols then slab_put(col.gap, cx + cw - cb, gy0, cgap + cb * 2, grid_h, bgc, 245) else col.gap:hide() end
            col.x, col.w, col.tx = cx, cw, cx + cb + icw + tpad
            col.right = cx + cw - cb - tpad                    -- where a line's text may end
            cx = cx + cw + cgap
        end
        if not w.poof and not w.poof_tail and U.poof_back then U.poof_back:hide() end
        for _, r in ipairs(U.rows) do
            local col = U.cols[r.col]
            r.x, r.y, r.w, r.h = col.x + cb, gy0 + cb + (r.row - 1) * mh, col.w - cb * 2, mh
            r.t:font(st.font); r.t:size(fs)
            place_text(r.t, col.tx, r.y, mh, fs)
            r.t:show()
            r.icon:pos(r.x + 1, r.y + 1); r.icon:size(icw - 2, mh - 2)
            local poofed = (w.poof and r.col == w.poof.col and r.row == w.poof.row) or is_gone(r.it)
            if r.has_icon and not U.fresh and not poofed then r.icon:show() else r.icon:hide() end
            els[#els + 1] = {kind = 'item', x = r.x, y = r.y, w = r.w, h = r.h, r = r}
        end

        -- title, X, tabs
        U.title:font(st.font); U.title:size(fs); place_text(U.title, ix + p, iy, th, fs); U.title:show()
        -- Sort, just after the title (moved to the title's measured end once that is known)
        local tw0 = U.title:extents()
        local sx = ix + p + ((tw0 and tw0 > 0) and tw0 or math.ceil(pv.un(U.title:text()) * (text_cw[fs] or fs * 0.75))) + p * 2
        U.sort:font(st.font); U.sort:size(fs); place_text(U.sort, sx, iy, th, fs)
        if w.view == 'bag' and w.items and w.bag ~= 'recycle' and w.bag ~= 'wardrobes' then        -- (the Recycle Bin can't be sorted)
            U.sort:show()
            U.sort_el = {kind = 'sort', x = sx - 4, y = iy, w = math.ceil(4 * (text_cw[fs] or fs * 0.75)) + 8, h = th}
            els[#els + 1] = U.sort_el
        else
            U.sort:hide(); U.sort_el = nil
        end
        U.title_x, U.title_y, U.title_h = ix + p, iy, th
        U.x:font(st.font); U.x:size(fs); place_text(U.x, x + width - bw - th, iy, th, fs, th); U.x:show()
        els[#els + 1] = {kind = 'x', x = x + width - bw - th, y = iy, w = th, h = th}
        local bpad = pv.bpad(fs)
        local gw = math.ceil(pv.un('Settings') * (text_cw[fs] or fs * 0.62)) + bpad * 2
        U.gear_el = {kind = 'gear', x = x + width - bw - th - gw, y = iy, w = gw, h = th}
        els[#els + 1] = U.gear_el
        U.gear_right = x + width - bw - th
        U.gear:font(st.font); U.gear:size(fs); place_text(U.gear, U.gear_el.x + bpad, iy, th, fs); U.gear:show()
        local ty0 = iy + th + math.floor(p / 2)
        local tavail2 = width - bw * 2 - p * 2
        local cur_row, tx, ty = 0, ix + p, ty0
        for i, tb in ipairs(U.tabs) do
            local tw = U.tab_ws[i] or math.floor(z.ms * 4.6)
            if not tb.foot then                          -- (the Recycle Bin sits at the bottom right, placed with the footer)
                local r = U.tab_row[i]
                if r and r ~= cur_row then             -- each row of tabs centred
                    cur_row = r
                    tx = ix + p + math.max(0, math.floor((tavail2 - (U.row_ws[r] or 0)) / 2))
                    ty = ty0 + mh * (r - 1)
                end
                tb.t:font(st.font); tb.t:size(fs); place_text(tb.t, tx, ty, mh, fs)
                if tb.off then
                    if tb.t:text() ~= '' then tb.t:text('') end      -- kept (empty), so it shows at once next time
                else
                    tb.t:show()
                    els[#els + 1] = {kind = 'tab', x = tx, y = ty, w = tw, h = mh, bag = tb.bag}
                    tx = tx + tw
                end
            end
        end
        if w.view == 'slips' and U.sliphead then         -- "<   Storage Slip 19 · 60 stored · in the sack   >"
            local sy2 = ty0 + mh * (U.tab_rows or 1)
            local sl = w.slips
            local txt
            if not sl or not sl.got then txt = cs(GREY) .. 'Asking ' .. shown_name(w.target) .. ' what\'s on its slips...' .. '\\cr'
            elseif #sl.have == 0 then txt = cs(GREY) .. shown_name(w.target) .. ' has no Storage Slips.' .. '\\cr'
            else
                local e = sl.list[w.slip_sel]
                txt = cs(TEAL) .. '<   ' .. '\\cr' .. cs(GOLD) .. ('Storage Slip %02d'):format(w.slip_sel) .. '\\cr'
                    .. cs(GREY) .. ('   %d stored   in the %s'):format(e and #e.ids or 0, e and BAG_LABEL[e.bag] and BAG_LABEL[e.bag]:lower() or '?')
                    .. '\\cr' .. cs(TEAL) .. '   >' .. '\\cr'
            end
            local tw2 = math.ceil(pv.un(txt) * tcw)
            local sx = ix + p + math.max(0, math.floor((tavail2 - tw2) / 2))
            U.sliphead:font(st.font); U.sliphead:size(fs); place_text(U.sliphead, sx, sy2, mh, fs); U.sliphead:text(txt); U.sliphead:show()
            if sl and sl.got and #sl.have > 0 then
                local aw = math.ceil(4 * tcw)
                els[#els + 1] = {kind = 'slipprev', x = sx - 4, y = sy2, w = aw + 4, h = mh}
                els[#els + 1] = {kind = 'slipnext', x = sx + tw2 - aw, y = sy2, w = aw + 4, h = mh}
                els[#els + 1] = {kind = 'sliphead', x = sx + aw, y = sy2, w = tw2 - aw * 2, h = mh}
            end
        elseif U.sliphead then U.sliphead:hide() end
        U.note:font(st.font); U.note:size(fs); place_text(U.note, gx0 + p, gy0 + cb, mh, fs)
        if U.note_on then U.note:show() else U.note:hide() end

        -- actions, status, help
        local fy = y + height - bw - p - foot_h
        U.junk:font(st.font); U.junk:size(fs); place_text(U.junk, ix + p, fy, mh, fs); U.junk:show()
        local jw = math.floor(z.ms * 15)
        els[#els + 1] = {kind = 'junk', x = ix + p, y = fy, w = jw, h = mh}
        U.refresh:font(st.font); U.refresh:size(fs); place_text(U.refresh, ix, fy, mh, fs, iw); U.refresh:show()    -- centred
        U.refresh_el = {kind = 'refresh', x = ix + math.floor((iw - z.ms * 4) / 2), y = fy, w = math.floor(z.ms * 4), h = mh}
        els[#els + 1] = U.refresh_el
        for _, tb in ipairs(U.tabs) do                  -- the Recycle Bin: bottom right
            if tb.foot then
                local tw = math.ceil((pv.un(tb.t:text()) + 2) * (text_cw[fs] or fs * 0.62))
                local bx = ix + iw - p - tw
                tb.t:font(st.font); tb.t:size(fs); place_text(tb.t, bx, fy, mh, fs); tb.t:show()
                els[#els + 1] = {kind = 'tab', x = bx, y = fy, w = tw, h = mh, bag = tb.bag}
                U.recycle_x = bx
            end
        end
        pv.sellhere_text()
        if #(st.sell or {}) > 0 and w.view == 'bag' and BAG_ID[w.bag] then   -- Sell Here (the sell list), left of the Recycle Bin
            local sw = math.ceil((pv.un(U.sellhere:text()) + 2) * (text_cw[fs] or fs * 0.62))
            local sx = (U.recycle_x or (ix + iw - p)) - sw - p * 3
            U.sellhere:font(st.font); U.sellhere:size(fs); place_text(U.sellhere, sx, fy, mh, fs); U.sellhere:show()
            els[#els + 1] = {kind = 'sellhere', x = sx, y = fy, w = sw, h = mh}
        else U.sellhere:hide() end
        -- the junk and protect lists, below Refresh
        local lw = math.floor(z.ms * 7)
        local lx = ix + math.floor((iw - lw * 5 - p * 8) / 2)
        for i, pair in ipairs({{U.ljunk, 'ljunk'}, {U.lsell, 'lsell'}, {U.lprot, 'lprot'}, {U.lfind, 'lfind'}, {U.lslips, 'lslips'}}) do
            local bx = lx + (i - 1) * (lw + p * 2)
            pair[1]:font(st.font); pair[1]:size(fs); place_text(pair[1], bx, fy + fg + mh, mh, fs, lw); pair[1]:show()
            els[#els + 1] = {kind = pair[2], x = bx, y = fy + fg + mh, w = lw, h = mh}
        end
        U.lgeo = {x = lx, w = lw, gap = p * 2}
        U.status:font(st.font); U.status:size(fs); place_text(U.status, ix + p, fy + fg + mh * 2, mh, fs)
        U.undo:font(st.font); U.undo:size(fs)
        local sw0 = math.ceil(pv.un(w.status or '') * (text_cw[fs] or fs * 0.6))
        place_text(U.undo, ix + p + sw0 + p, fy + fg + mh * 2, mh, fs)
        U.undo_el = {kind = 'undo', x = ix + p + sw0 + p - 2, y = fy + fg + mh * 2, w = math.ceil(6 * (text_cw[fs] or fs * 0.6)) + 4, h = mh}
        els[#els + 1] = U.undo_el
        U.undrop:font(st.font); U.undrop:size(fs); place_text(U.undrop, ix + p, fy + fg + mh, mh, fs)
        U.undrop_el = {kind = 'undrop', x = ix + p - 2, y = fy + fg + mh, w = 0, h = mh}
        els[#els + 1] = U.undrop_el
        U.mdrop:font(st.font); U.mdrop:size(fs); U.mmove:font(st.font); U.mmove:size(fs)
        U.mbtn_y, U.mbtn_x0, U.mbtn_h, U.mbtn_fs = fy + fg + mh, ix + p, mh, fs
        U.mdrop_el = {kind = 'mdrop', x = 0, y = fy + fg + mh, w = 0, h = mh}
        U.mmove_el = {kind = 'mmove', x = 0, y = fy + fg + mh, w = 0, h = mh}
        els[#els + 1] = U.mdrop_el; els[#els + 1] = U.mmove_el
        U.mdrop2:font(st.font); U.mdrop2:size(fs); U.mmove2:font(st.font); U.mmove2:size(fs)
        U.mbtn_xr = ix + iw - p
        U.mdrop2_el = {kind = 'mdrop', x = 0, y = fy + fg + mh, w = 0, h = mh}
        U.mmove2_el = {kind = 'mmove', x = 0, y = fy + fg + mh, w = 0, h = mh}
        els[#els + 1] = U.mdrop2_el; els[#els + 1] = U.mmove2_el
        U.help:font(st.font); U.help:size(hfs); place_text(U.help, ix, fy + fg + mh * 3, mh, hfs, iw); U.help:show()   -- centred
        U.inner = {x = ix, w = iw}
        U.fy = fy
        pv.decorate()
        if pv.place_real then pv.place_real() end
        pv.btn_fit()
        veil_push()
        pv.align_frames = 6
    end

    local function mh_icon() return sizes().mh end     -- the icon strip's width (the hover/mark bar starts after it)

    -- the small things that change as you hover and click: no new objects, nothing rebuilt
    function pv.decorate()
        if wdrag then return end                        -- redone by the layout when the window is let go
        if not U then return end
        U.x:text(cs(w.hover_x and RED or GREY) .. 'X' .. '\\cr')
        local hr, mr = nil, nil
        local mrs = {}
        local cw1 = text_cw[sizes().fs]
        for _, r in ipairs(U.rows) do
            if w.hover == r.it.slot then hr = r end
            if is_marked(r.it) then
                mrs[#mrs + 1] = r
                if not mr or mark_key(r.it) == w.marked_last then mr = r end
            end
            local t = is_gone(r.it) and '' or row_text(r)
            if cw1 then t = pv.cut(t, math.floor((U.text_w + 1) / cw1)) end
            if t ~= r.last then r.t:text(t); r.last = t; r.changed = pv.frame or 0 end
        end
        if mr then slab_put(U.mark, mr.x + mh_icon(mr), mr.y, mr.w - mh_icon(mr), mr.h, BLUE, 95) else U.mark:hide() end
        -- the other marked lines get their own bars (red to drop, blue to move)
        U.marks = U.marks or {}
        local k2 = 0
        for _, r in ipairs(mrs) do
            if r ~= mr then
                k2 = k2 + 1
                if not U.marks[k2] then U.marks[k2] = slab(); U.all[#U.all + 1] = U.marks[k2] end
                slab_put(U.marks[k2], r.x + mh_icon(r), r.y, r.w - mh_icon(r), r.h, BLUE, 95)
            end
        end
        for i = k2 + 1, #U.marks do U.marks[i]:hide() end
        -- "x2 to drop" at the right end of the marked line
        if false and mr and U.hint then                 -- (marks are acted on with the Drop / Move buttons now)
            local z = sizes()
            local col = U.cols[mr.col]
            local hw = U.hint:extents()
            if not hw or hw == 0 then hw = math.ceil(10 * (text_cw[z.fs] or z.fs * 0.75)) end
            local nw = mr.t:extents()
            if not nw or nw == 0 then nw = math.ceil(pv.un(mr.t:text()) * (text_cw[z.fs] or z.fs * 0.75)) end
            local gap = z.p * 2
            local hx = col.right - hw
            if col.tx + nw + gap > hx then
                -- a long name: the window never changes size for a mark. The hint sits on its own patch of the
                -- bar's red at the end of the line, over the last letters of the name while it is marked.
                local a = 95 / 255
                local ac = {math.min(255, st.bg.red + 10), math.min(255, st.bg.green + 12), math.min(255, st.bg.blue + 16)}
                local blend = {math.floor(ac[1] * (1 - a) + RED[1] * a), math.floor(ac[2] * (1 - a) + RED[2] * a), math.floor(ac[3] * (1 - a) + RED[3] * a)}
                slab_put(U.hint_bg, hx - z.p, mr.y, mr.x + mr.w - (hx - z.p), mr.h, blend, 255)
            else
                U.hint_bg:hide()
            end
            U.hint:font(st.font); U.hint:size(z.fs)
            place_text(U.hint, hx, mr.y, mr.h, z.fs); U.hint:show()
            U.hint_row = mr
        elseif U.hint then
            U.hint:hide(); U.hint_bg:hide(); U.hint_row = nil
        end
        if hr and w.poof and hr.col == w.poof.col and hr.row == w.poof.row then hr = nil end   -- (not over the poof)
        if hr and hr ~= mr then slab_put(U.hover, hr.x + mh_icon(hr), hr.y, hr.w - mh_icon(hr), hr.h, {255, 255, 255}, 35) else U.hover:hide() end
        local jn = junk_here()
        local nb = #bags_for(w.target)                  -- 4, or more in a Mog House / by a Nomad Moogle / with wardrobes
        local jval = 0                                  -- what the junk here would sell for
        for _, it in ipairs(w.items or {}) do
            if listed(st.junk, it.id) and not listed(st.protect, it.id) then jval = jval + (sell_price(it.id) or 0) * it.count end
        end
        U.junk:text(w.junk_mark and (cs(RED) .. ('Double-Click Again To Toss Junk From All %d Bags'):format(nb) .. '\\cr')
            or (cs(#st.junk > 0 and TEAL or GREY) .. ('Toss Junk (%d Here%s, All %d Bags)'):format(jn, jval > 0 and (', ~' .. comma(jval) .. 'g') or '', nb) .. '\\cr'))
        U.ljunk:text(cs(w.view == 'junk' and GOLD or TEAL) .. ('Junk List (%d)'):format(#st.junk) .. '\\cr')
        U.lprot:text(cs(w.view == 'protect' and GOLD or TEAL) .. ('Protected (%d)'):format(#st.protect) .. '\\cr')
        U.lsell:text(cs(w.view == 'sell' and GOLD or TEAL) .. ('Sell List (%d)'):format(#(st.sell or {})) .. '\\cr')
        pv.sellhere_text()
        U.lfind:text(cs(w.view == 'find' and GOLD or TEAL) .. 'Find' .. '\\cr')
        U.lslips:text(cs(w.view == 'slips' and GOLD or TEAL) .. 'Slips' .. '\\cr')
        -- the dropped items so far (this character): "Dropped: [icon] Name x3  [icon] Name ...", newest on the
        -- right; when it's longer than the line, the oldest drop off the left
        local dl = w.dlog and w.dlog.who == w.target and w.dlog.list
        local show_log = dl and #dl > 0 and not w.undo and U.inner and U.fy
            and (not w.status or (w.status_ok and w.status:match('^Asking .- to drop')))
        for _, o in ipairs(U.dicons or {}) do o:hide() end
        if show_log then
            local z4 = sizes()
            local cw4 = text_cw[z4.fs] or z4.fs * 0.6
            local isz = z4.mh - 4
            local gap = math.max(2, math.ceil((isz + 4) / cw4 / pv.un(' ')))   -- spaces left for an icon
            local room = math.floor((U.inner.w - z4.p * 2) / cw4)
            local function piece(e) return string.rep(' ', gap) .. item_name(e.id) .. (e.n > 1 and (' x' .. e.n) or '') .. '  ' end
            local first, len = #dl + 1, pv.un('Dropped: ')
            while first > 1 and len + pv.un(piece(dl[first - 1])) <= room and (#dl - first + 1) < #U.dicons do
                first = first - 1; len = len + pv.un(piece(dl[first]))
            end
            local txt, at, n = 'Dropped: ' .. (first > 1 and '... ' or ''), {}, 0
            for i = first, #dl do
                at[#at + 1] = {col = pv.un(txt), id = dl[i].id}
                txt = txt .. piece(dl[i])
            end
            U.status:text(cs(GREEN) .. txt .. '\\cr'); U.status:show()
            local sy = U.fy + U.fg + z4.mh * 2
            for _, a in ipairs(at) do
                n = n + 1
                local o, ip = U.dicons[n], icon_path(a.id)
                if o and ip then
                    o:path(ip); o:pos(U.inner.x + z4.p + math.floor(a.col * cw4) + 1, sy + 2); o:size(isz, isz); o:show()
                end
            end
        elseif w.status then
            -- an item named in the line ("Gathered Hexadrite x12 into the sack.", "Moved ...") gets its icon before the name:
            -- the item last asked about, else the longest name of an item in the list shown that the line mentions
            local txt = w.status
            local sid, at
            if w.ask_id and item_name(w.ask_id) ~= '' then at = txt:find(item_name(w.ask_id), 1, true); if at then sid = w.ask_id end end
            if not sid then
                local best = 0
                for _, it in ipairs(w.items or {}) do
                    local nm = item_name(it.id)
                    if #nm > best then
                        local a2 = txt:find(nm, 1, true)
                        if a2 then sid, at, best = it.id, a2, #nm end
                    end
                end
            end
            local ip = sid and icon_path(sid)
            if ip and U.inner and U.fy and U.dicons and U.dicons[1] then
                local z5 = sizes()
                local cw5 = text_cw[z5.fs] or z5.fs * 0.6
                local isz = z5.mh - 4
                local gap = math.max(2, math.ceil((isz + 4) / cw5 / pv.un(' ')))
                txt = txt:sub(1, at - 1) .. string.rep(' ', gap) .. txt:sub(at)
                local o = U.dicons[1]
                o:path(ip); o:pos(U.inner.x + z5.p + math.floor(pv.un(txt:sub(1, at - 1)) * cw5) + 1, U.fy + U.fg + z5.mh * 2 + 2); o:size(isz, isz); o:show()
            end
            U.status:text(cs(w.status_ok and GREEN or RED) .. txt .. '\\cr'); U.status:show()
        else
            U.status:hide()
        end
        if w.undrop and w.undrop.target == w.target and U.undrop_el then           -- "Undo" for what was just dropped
            U.undrop:text(cs({110, 175, 255}) .. 'Undo' .. '\\cr'); U.undrop:show()
            local z3 = sizes()
            U.undrop_el.x = U.inner and U.inner.x + z3.p or U.undrop_el.x
            U.undrop_el.w = math.ceil(pv.un('Undo') * (text_cw[z3.fs] or z3.fs * 0.6)) + pv.bpad(z3.fs) * 2
            place_text(U.undrop, U.undrop_el.x + pv.bpad(z3.fs), U.undrop_el.y, U.undrop_el.h, z3.fs)
        elseif U.undrop then
            U.undrop:hide()
            if U.undrop_el then U.undrop_el.w = 0 end
        end
        -- "Drop N" and "Move N" after it, while items are marked (in any of this character's bags)
        if U.mdrop_el and U.mbtn_y then
            local cw2 = text_cw[U.mbtn_fs] or U.mbtn_fs * 0.6
            local bp2 = pv.bpad(U.mbtn_fs)
            local mgap = st.btn_frames and sizes().p or math.ceil(cw2 * 2)
            local bx = U.mbtn_x0 + ((U.undrop_el and U.undrop_el.w > 0) and (U.undrop_el.w + mgap) or 0)
            local nd = count_kind(); local nm = nd
            local function btn(o, el, n, txt, col)
                if n > 0 and w.view == 'bag' then
                    local t = (st.btn_frames and '%s %d' or '[%s %d]'):format(txt, n)
                    o:text(cs(col) .. t .. '\\cr')
                    place_text(o, bx + bp2, U.mbtn_y, U.mbtn_h, U.mbtn_fs); o:show()
                    el.x, el.w = bx, math.ceil(pv.un(t) * cw2) + bp2 * 2
                    bx = bx + el.w + mgap
                else
                    o:hide(); el.w = 0
                end
            end
            btn(U.mdrop, U.mdrop_el, nd, 'Drop', RED)
            btn(U.mmove, U.mmove_el, nm, 'Move', BLUE)
            -- and at the bottom right, ending at the window's right edge
            if U.mdrop2_el and U.mbtn_xr then
                local td, tm = (st.btn_frames and 'Drop %d' or '[Drop %d]'):format(nd), (st.btn_frames and 'Move %d' or '[Move %d]'):format(nm)
                local wd, wm = math.ceil(pv.un(td) * cw2) + bp2 * 2, math.ceil(pv.un(tm) * cw2) + bp2 * 2
                bx = U.mbtn_xr - wm - mgap - wd
                btn(U.mdrop2, U.mdrop2_el, nd, 'Drop', RED)
                btn(U.mmove2, U.mmove2_el, nm, 'Move', BLUE)
            end
        end
        if w.status and w.undo then                     -- after the status text, by its measured width
            local z2 = sizes()
            local sw = U.status:extents()
            if not sw or sw <= 0 then sw = math.ceil(pv.un(w.status) * (text_cw[z2.fs] or z2.fs * 0.6)) end
            if U.undo_el and U.inner then
                local ux = U.inner.x + z2.p + sw + z2.p + pv.bpad(z2.fs)
                local _, uh = U.undo:extents()
                U.undo:pos(ux, U.fy + U.fg + z2.mh * 2 + math.floor((z2.mh - ((uh and uh > 0) and uh or z2.fs * 1.4)) / 2))
                U.undo_el.x, U.undo_el.w = ux - pv.bpad(z2.fs), math.ceil(pv.un('(Undo)') * (text_cw[z2.fs] or z2.fs * 0.6)) + pv.bpad(z2.fs) * 2
            end
            U.undo:show()
        else
            U.undo:hide()
            if U.undo_el then U.undo_el.w = 0 end
        end
        if not w.items then
            local late = os.clock() - (w.asked or 0) > 3
            U.note:text(cs(GREY) .. (late and ('No answer from ' .. shown_name(w.target) .. '. Is InvSpacePlus loaded there?')
                or ('Asking ' .. shown_name(w.target) .. '...')) .. '\\cr')
        end
        pv.btn_fit()
        veil_push()
    end

    -- The buttons: each one's border and background (st.btn_frames), as wide as its words, brighter under the mouse, gold when its
    -- list is the one shown. Run after anything moved or changed its words.
    function pv.bpad(fs) return st.btn_frames and math.max(5, math.floor((text_cw[fs] or fs * 0.62) * 0.9 + 0.5)) or 4 end
    pv.BTN = {junk = 'red', refresh = 1, sellhere = 1, ljunk = 1, lsell = 1, lprot = 1, lfind = 1, lslips = 1, sort = 1, gear = 1,
        undo = 1, undrop = 1, mdrop = 'red', mmove = 1, mtrade = 1}
    pv.VIEW_OF = {ljunk = 'junk', lsell = 'sell', lprot = 'protect', lfind = 'find', lslips = 'slips'}
    function pv.btn_fit()
        if not U or not U.bk or not U.inner or not U.fy or wdrag then return end
        local z = sizes()
        local fs, p, mh = z.fs, z.p, z.mh
        local cw, bp = text_cw[fs] or fs * 0.62, pv.bpad(fs)
        local ix, iw = U.inner.x, U.inner.w
        local function wide(o)                          -- measured, once that agrees with its words (it's a few frames behind them)
            local g, m = pv.un(o:text()) * cw, o:extents()
            return m and m > 0 and math.abs(m - g) <= g * 0.12 + 2 and m or math.ceil(g)
        end
        local rx = ix + iw - p                          -- the bottom row, from the right: Recycle Bin, Sell Here
        for _, e in ipairs(els) do
            local o
            if e.kind == 'junk' then o = U.junk; e.x = ix + p
            elseif e.kind == 'refresh' then o = U.refresh; e.x = ix + math.floor((iw - wide(o)) / 2) - bp
            elseif e.kind == 'tab' and e.y >= U.fy then
                for _, tb in ipairs(U.tabs) do if tb.foot and tb.bag == e.bag then o = tb.t end end
                if o then e.foot = true; e.x = rx - wide(o) - bp * 2; rx = e.x - p end
            elseif e.kind == 'sellhere' then o = U.sellhere; e.x = rx - wide(o) - bp * 2
            elseif e.kind == 'sort' then o = U.sort
            elseif e.kind == 'gear' then o = U.gear end
            if o then
                e.w = wide(o) + bp * 2
                if e.kind == 'gear' then e.x = U.gear_right - e.w end
                place_text(o, e.x + bp, e.y, e.h, fs)
            end
        end
        local lw = math.floor(z.ms * (st.btn_frames and 5 or 7))      -- the lists' buttons, alike and as wide as the widest needs
        local five = {{U.ljunk, 'ljunk'}, {U.lsell, 'lsell'}, {U.lprot, 'lprot'}, {U.lfind, 'lfind'}, {U.lslips, 'lslips'}}
        for _, q in ipairs(five) do lw = math.max(lw, wide(q[1]) + bp * 2) end
        local gap = st.btn_frames and p or p * 2
        local lx = ix + math.floor((iw - lw * 5 - gap * 4) / 2)
        U.lgeo = {x = lx, w = lw, gap = gap}
        for i, q in ipairs(five) do
            for _, e in ipairs(els) do
                if e.kind == q[2] then
                    e.x, e.w = lx + (i - 1) * (lw + gap), lw
                    place_text(q[1], e.x + math.floor((lw - wide(q[1])) / 2), e.y, e.h, fs)
                end
            end
        end
        pv.btn_draw()
        veil_push()
    end
    function pv.btn_draw()
        if not U or not U.bk then return end
        local b, n = st.border, 0
        if st.btn_frames then
            local function shade(k2, add) return {math.min(255, math.floor(b.red * k2 + (add or 0))), math.min(255, math.floor(b.green * k2 + (add or 0))), math.min(255, math.floor(b.blue * k2 + (add or 0)))} end
            for _, e in ipairs(els) do
                local kd = pv.BTN[e.kind] or (e.foot and 1)
                if kd and (e.w or 0) > 0 and n < #U.bk then
                    n = n + 1
                    local over = w.hover_btn == e.kind .. (e.bag or '') and not (e.x > (w.mx or 0) or e.x + e.w < (w.mx or 0))
                    local on = pv.VIEW_OF[e.kind] == w.view or (e.foot and w.view == 'bag' and w.bag == e.bag)
                    local red = kd == 'red' and (e.kind ~= 'junk' or #st.junk > 0)
                    local line = on and GOLD or red and {over and 230 or 160, 60, 60} or over and shade(1, 40) or shade(0.75, 10)
                    local fill = red and (over and {110, 34, 36} or {62, 24, 28}) or on and shade(0.45, 26) or over and shade(0.55, 22) or shade(0.28, 14)
                    local y, h = e.y + 1, e.h - 3
                    if e.kind == 'gear' or e.kind == 'sort' then y, h = e.y + 2, e.h - 4 end
                    local q = U.bk[n]
                    local key = table.concat({e.x, y, e.w, h, line[1], line[2], line[3], fill[1], fill[2], fill[3]}, ',')
                    if q.key ~= key then
                        q.key = key
                        slab_put(q[1], e.x, y, e.w, h, line, 255)
                        slab_put(q[2], e.x + 1, y + 1, e.w - 2, h - 2, fill, 255)
                    end
                end
            end
        end
        for i = n + 1, #U.bk do local q = U.bk[i]; if q.key then q.key = nil; q[1]:hide(); q[2]:hide() end end
    end

    -- The window's pieces are made once when it opens (room for a full 80-slot bag) and then kept:
    -- switching bag or character only changes their text and places. Windower is slow to draw text
    -- objects it hasn't drawn before, so a window rebuilt from new pieces showed half-drawn for a few
    -- frames; pieces it is already drawing just change in place. Made in this order: backgrounds,
    -- then bars, then text, so each sits on the one before.
    local POOF_FRAMES, POOF_STEP = 10, 0.05       -- frames of the drop animation, seconds each
    local function build(cap)
        menu.covered = true                      -- (the menu has to be made again to be above this)
        U = {all = {}, rows = {}, tabs = {}, cols = {}, pool_rows = {}, pool_cols = {}, cap = cap, align_left = 300}
        local function k(o) U.all[#U.all + 1] = o; return o end
        if not slab_m then U.probe = probe_make(k) end  -- measure slab text once (shared with the menu)
        U.top, U.bottom, U.left, U.right = k(slab()), k(slab()), k(slab()), k(slab())
        U.bottom2 = k(slab())                            -- below the status line (the line itself is a picture, for icons)
        U.drop_back = k(rect(st.bg.red, st.bg.green, st.bg.blue, 245))
        U.dicons = {}                                    -- the dropped items' icons (after drop_back, so drawn over it)
        for i = 1, 14 do U.dicons[i] = k(picture()) end
        U.bar = k(slab())
        for c = 1, math.ceil(cap / ROWS) do
            U.pool_cols[c] = {area = k(slab()), area2 = k(slab()), gap = k(slab()),
                strip = k(rect(math.floor(st.bg.red * 0.6), math.floor(st.bg.green * 0.6), math.floor(st.bg.blue * 0.6), 245))}
            U.pool_cols[c].edge = {k(slab()), k(slab()), k(slab()), k(slab())}
        end
        U.edge = {k(slab()), k(slab()), k(slab()), k(slab())}      -- (the frames after the backgrounds, so they lie over their ends)
        U.bk = {}                                        -- behind the buttons: a border and a background each
        for i = 1, 22 do U.bk[i] = {k(slab()), k(slab())} end
        U.mark = k(slab())
        U.hover = k(slab())
        U.title = k(label())
        U.x = k(label())
        U.gear = k(label()); U.gear:text(cs(TEAL) .. 'Settings' .. '\\cr')
        U.sort = k(label())
        U.sort:text(cs({110, 175, 255}) .. (st.game_order and 'Sort' or 'Stack') .. '\\cr')   -- (the window shows the game's Auto sort order)
        for _, bk in ipairs(BAG_ORDER) do U.tabs[#U.tabs + 1] = {bag = bk, t = k(label())} end
        for _, bk in ipairs(MH_ORDER) do U.tabs[#U.tabs + 1] = {bag = bk, t = k(label())} end
        U.tabs[#U.tabs + 1] = {bag = 'wardrobes', wide = true, t = k(label())}   -- one tab, a list of wardrobes when clicked
        U.tabs[#U.tabs + 1] = {bag = 'recycle', wide = true, foot = true, t = k(label())}   -- what was dropped, until you zone (bottom right)
        for _, tb in ipairs(U.tabs) do tb.t:show() end   -- drawn (empty or not) from the start
        U.note = k(label())
        for i = 1, cap do
            local t = k(label()); t:show()              -- shown (empty) from the start, so Windower is already drawing it
            U.pool_rows[i] = {icon = k(picture()), t = t}
        end
        U.fresh = true      -- just opened: pictures wait until the text is drawn (text takes Windower longer)
        U.hint_bg = k(slab())                           -- made after the lines: covers a long name's end under the hint
        U.hint = k(label())                             -- "x2 to drop", made after the lines so it sits on the red bar
        U.hint:text(cs({255, 215, 215}) .. 'x2 to drop' .. '\\cr')
        U.junk, U.refresh, U.status, U.help = k(label()), k(label()), k(label()), k(label())
        U.undo = k(label())                             -- "(Undo)" after the status line, when something was taken off a list
        U.undrop = k(label())                           -- blue "Undo" above the status line, after a drop or junk toss
        U.mdrop = k(label())                            -- "Drop N" (red) and "Move N" (blue): act on the marked items
        U.mmove = k(label())
        U.mdrop2 = k(label())                           -- the same two at the bottom right
        U.mmove2 = k(label())
        U.undo:text(cs(TEAL) .. '(Undo)' .. '\\cr')
        U.ljunk, U.lprot, U.lfind, U.lslips, U.lsell = k(label()), k(label()), k(label()), k(label()), k(label())
        U.sellhere = k(label())
        U.sliphead = k(label())                          -- the Slips page: which slip, under the tabs
        -- the poof when an item is dropped: pictures, made last so they sit over the icons. Pictures are
        -- drawn under all text, so the list's background opens up around that line while it plays.
        U.poof_back = k(rect(0, 0, 0, 250))
        U.poof = {}
        for i = 1, POOF_FRAMES do
            local o = k(picture())
            o:path(ICONS .. 'poof/poof_' .. i .. '.png')
            U.poof[i] = o
        end
        U.warp = {}
        for i = 1, POOF_FRAMES do
            local o = k(picture())
            o:path(ICONS .. 'warp/warp_' .. i .. '.png')
            U.warp[i] = o
        end
        -- the move effects' text pieces (text, so they show over the window's background anywhere):
        -- shown (empty) from the start, so Windower is already drawing them when an effect starts
        U.fx_streak = {}
        for i = 1, 5 do U.fx_streak[i] = k(slab()) end
        U.fx_name = k(label()); U.fx_name:show()
        U.fx_tag = k(label()); U.fx_tag:show()
        U.fx_tag:bg_visible(true); U.fx_tag:bg_alpha(0); U.fx_tag:pad(3)
        U.fx_plus = k(label()); U.fx_plus:show()
        U.itip = k(label()); U.itip:show()              -- an item's description, on hover
        U.itip:bg_visible(true); U.itip:bg_alpha(0); U.itip:pad(6)
        U.fx_dots = {}                                  -- the little swirl at the tab (text too, so it shows there)
        for i = 1, 9 do U.fx_dots[i] = k(slab()) end
        U.refresh:text(cs(TEAL) .. 'Refresh' .. '\\cr')
    end

    -- show the list it has now in the window's pieces (made first if the window isn't open yet)
    function pv.render()
        if not w.open then destroy_U(true); return end
        local listing = w.view == 'junk' or w.view == 'protect' or w.view == 'sell' or w.view == 'find' or w.view == 'slips'
        local items = listing and list_rows(w.view) or (w.items or {})
        if not listing and w.gone and not w.poof and not (w.fx and not w.fx.ended) then     -- the effect is over: the list closes up
            local kept = {}
            for _, it in ipairs(items) do if not is_gone(it) then kept[#kept + 1] = it end end
            items = kept
        end
        -- a list longer than the window (all the wardrobes at once, a long junk list): as many as fit, laid out
        -- row by row, and the mouse wheel scrolls it down and up a row at a time
        local ACROSS = (listing and w.view ~= 'slips') and 2 or 4
        local SHOW = ROWS * ACROSS
        w.across = ACROSS
        w.scroll_total = #items
        if #items > SHOW then
            local top = math.ceil((#items - SHOW) / ACROSS) * ACROSS
            w.scroll = math.max(0, math.min(w.scroll or 0, top))
            w.scroll_top = top
            local vis = {}
            for i = w.scroll + 1, math.min(#items, w.scroll + SHOW) do vis[#vis + 1] = items[i] end
            items = vis
        else
            w.scroll, w.scroll_top = 0, nil
        end
        local by_rows = w.scroll_top ~= nil
        if not U or (U.cap or 0) < #items then            -- opening (or a junk list longer than a bag)
            destroy_U(true)
            build(math.max(80, #items))
        end
        U.anon = st.anon == true
        cw_seen = {}                                    -- a new list: measured again (the estimate sizes it meanwhile)
        U.cols = {}                                     -- all of this page's lists shown, empty or not: the window keeps its size
        for c, col in ipairs(U.pool_cols) do
            if c <= ACROSS then U.cols[c] = col
            else
                for _, o in ipairs(col.edge) do o:hide() end
                col.area:hide(); col.area2:hide(); col.gap:hide(); col.strip:hide()
            end
        end
        if w.view == 'slips' then
            U.title:text(cs(GOLD) .. shown_name(w.target) .. '\\cr' .. cs(GREY) .. ('  Storage Slips%s'):format(w.slips and w.slips.got
                and ('  (%d)'):format(#w.slips.have) or '') .. '\\cr')
        elseif w.view == 'find' then
            local n = w.find and #w.find.rows or 0
            U.title:text(cs(GOLD) .. 'Find' .. '\\cr' .. cs(GREY) .. (w.find and ('  "%s": %d found%s'):format(w.find.text, n,
                os.clock() - w.find.asked < 1.5 and ' (still asking...)' or '') or '  type a name, every character searches all its bags') .. '\\cr')
        elseif listing then
            U.title:text(cs(GOLD) .. LIST_LABEL[w.view] .. '\\cr' .. cs(GREY) .. ('  %d item%s'):format(#st[w.view], #st[w.view] == 1 and '' or 's') .. '\\cr')
        else
            U.title:text(cs(GOLD) .. shown_name(w.target) .. '\\cr' .. cs(GREY) .. '  ' .. BAG_LABEL[w.bag]
                .. (w.max and ('  %d/%d'):format(w.count or 0, w.max) or '') .. '\\cr')
        end
        if by_rows then                                 -- which part of a long list is showing
            U.title:text(U.title:text() .. cs(TEAL) .. ('   %d-%d of %d (mouse wheel to scroll)'):format(w.scroll + 1,
                w.scroll + #items, w.scroll_total) .. '\\cr')
        end
        for _, tb in ipairs(U.tabs) do
            tb.off = MH_BAG[tb.bag] and not (mh_of[w.target] or {})[tb.bag]   -- Mog House bags: only where usable
            local lab = BAG_LABEL[tb.bag]
            local on = tb.bag == w.bag and not listing
            if tb.bag == 'recycle' then tb.off = false end
            if tb.bag == 'wardrobes' and w.bag == 'wardrobes' then on = not listing end
            if tb.bag == 'wardrobes' then                -- before the Recycle Bin; a click lists that character's wardrobes
                local n = #(wd_of[w.target] or {})
                tb.off = n == 0
                lab, on = ('Wardrobe (%d)'):format(n), (w.bag == 'wardrobes' or WARD_BAG[w.bag]) and not listing
                if on then lab = w.bag == 'wardrobes' and 'All wardrobes' or BAG_LABEL[w.bag] end   -- which one is open
            end
            local f = (tb.bag ~= 'wardrobes' and bag_fill(w.target, tb.bag))
                or (tb.bag == 'wardrobes' and on and WARD_BAG[w.bag] and bag_fill(w.target, w.bag)) or nil
            local cnt = f and (' ' .. cs(fill_col(f)) .. ('%d/%d'):format(f[1], f[2]) .. '\\cr') or ''
            local lit = w.fx and w.fx.flash and (w.fx.bag == tb.bag or (tb.bag == 'wardrobes' and WARD_BAG[w.fx.bag]))
            local want = tb.off and '' or (cs((on or lit) and GOLD or TEAL) .. (on and ('[' .. lab .. ']') or lab) .. '\\cr' .. cnt)
            if tb.t:text() ~= want then tb.t:text(want) end
        end
        U.note_on = not listing and (not w.items or #items == 0)
        if w.items and #items == 0 then U.note:text(cs(GREY) .. 'Empty.' .. '\\cr') end
        U.rows = {}
        for i, r in ipairs(U.pool_rows) do
            local it = items[i]
            r.last, r.has_icon = nil, false
            if it then
                if by_rows then r.it, r.col, r.row = it, (i - 1) % ACROSS + 1, math.floor((i - 1) / ACROSS) + 1
                else r.it, r.col, r.row = it, math.floor((i - 1) / ROWS) + 1, (i - 1) % ROWS + 1 end
                local ip = not it.add and not it.toggle and icon_path(it.id)
                if ip then r.icon:path(ip); r.has_icon = true
                elseif not it.add and not it.toggle and not icon_queued[it.id] then icon_queued[it.id] = true; icon_queue[#icon_queue + 1] = it.id end
                U.rows[i] = r
            else
                r.it = nil
                if r.t:text() ~= '' then r.t:text('') end   -- an unused line: kept, just empty
                r.icon:hide()
            end
        end
        U.help:text(cs(GREY) .. (w.view == 'slips'
            and 'What\'s stored on each Storage Slip.  < > or click the slip\'s name to pick another.  A bag tab goes back.'
            or w.view == 'find'
            and 'Click "Find", type part of a name, press Enter: every character searches all its bags.  Click a result to open that bag.'
            or (w.bag == 'recycle' and not listing) and 'Double-click an item (or right-click: Take out) to put it back in the inventory.  The Recycle Bin empties when you zone or log out.'
            or w.view == 'sell' and 'To sell these: stand by a shop NPC, open a bag page, click Sell Here (bottom right).  Double-click an item to take it off the list.'
            or listing and 'Double-click an item to take it off the list.  "+ Add item...": click it, type a name, press Enter.  A bag tab goes back.'
            or 'Double-click items to mark them (any bags), then right-click a marked one: Toss or Move.  Double-click empty space: unmark all.') .. '\\cr')
        U.age, U.ready, U.align_left = 0, nil, 300
        layout()
        if pop then pv.pop_build() end                  -- a pop-up stays over the window
    end

    -- the small right-click list (bag chooser, or junk / protect for an item)
    function pv.ui_sound(on)                            -- the junction sound to tick, the removal sound to untick
        local f = windower.addon_path .. (on and '../AutoWS/sounds/click.wav' or '../AzureBook/sounds/remove.wav')
        if windower.file_exists(f) then windower.play_sound(f) end
    end
    local function title_case(t)                        -- Each Word Capitalised (not "x12", colour codes or numbers)
        if type(t) ~= 'string' then return t end
        t = t:gsub('^(%l)(%w*)', function(a, b) if a == 'x' and (b == '' or b:match('^%d')) then return a .. b end return a:upper() .. b end)
        return (t:gsub('([%s%(%[\"/])(%l)(%w*)', function(sep, a, b)
            if a == 'x' and (b == '' or b:match('^%d')) then return sep .. a .. b end
            return sep .. a:upper() .. b
        end))
    end
    pv.title_case = title_case
    -- for the Item Box (itembox.lua): its lists use this window's list, icons and item names
    function pv.set_pop(p) pop = p; if p then pv.pop_build() else destroy_P() end end
    function pv.get_pop() return pop end
    function pv.char_w(fs) return text_cw[fs] or fs * 0.62 end
    pv.icon_of, pv.item_name, pv.slips = function(id) return icon_path(id) or extract(id) end, item_name, slips
    function pv.pop_build()
        destroy_P()
        if not pop then return end
        for _, en in ipairs(pop.entries) do if en.text and not en.no_tc then en.text = title_case(en.text) end end
        local z = sizes()
        local mh, fs, p = z.mh, z.fs, z.p
        local ws = windower.get_windower_settings()
        local b = st.border
        P = {all = {}, els = {}}
        local function k(o) P.all[#P.all + 1] = o; return o end
        if not slab_m and not (U and U.probe) then P.probe = probe_make(k) end
        local pw = math.floor(z.ms * 9)
        local longest = 0
        for _, en in ipairs(pop.entries) do if en.text then longest = math.max(longest, en.wide or 0, pv.un(en.text, en.font) + (en.tick ~= nil and 3 or 0) + (en.icon and 3 or 0)) end end
        pw = math.max(pw, math.floor(longest * (text_cw[fs] or fs * 0.62) + p * 2 + 4))
        local sh = math.max(4, math.floor(mh / 2))       -- a separator line's row
        local ph = p
        for _, en in ipairs(pop.entries) do ph = ph + (en.sep and sh or mh) end
        local px = math.max(0, math.min(pop.x, ws.ui_x_res - pw))
        local py = math.max(0, math.min(pop.y, ws.ui_y_res - ph))
        pop.geo = {x = px, y = py, w = pw, h = ph}
        slab_put(k(slab()), px, py, pw, ph, {b.red, b.green, b.blue}, 255)
        slab_put(k(slab()), px + 1, py + 1, pw - 2, ph - 2, {st.bg.red, st.bg.green, st.bg.blue}, 250)
        P.hl = k(slab())
        local ey = py + math.floor(p / 2)
        for _, en in ipairs(pop.entries) do
            if en.sep then                              -- a border-coloured line between groups
                slab_put(k(slab()), px + p, ey + math.floor(sh / 2) - 1, pw - p * 2, math.max(1, z.bw or 1), {b.red, b.green, b.blue}, 255)
                ey = ey + sh
            else
                local t = k(label())
                local col = en.head and GOLD or en.note and GREY
                t:text((col and cs(col) or '') .. en.text .. (col and '\\cr' or '')); t:font(en.font or st.font); t:size(fs)
                local tx = px + p
                if en.tick ~= nil then                  -- a drawn tick box: filled green when it's on
                    local s = math.max(8, math.floor(mh * 0.6))
                    local by, on = ey + math.floor((mh - s) / 2), en.tick
                    slab_put(k(slab()), tx, by, s, s, on and GREEN or GREY, 255)
                    slab_put(k(slab()), tx + 1, by + 1, s - 2, s - 2, {st.bg.red, st.bg.green, st.bg.blue}, 255)
                    if on then slab_put(k(slab()), tx + 3, by + 3, s - 6, s - 6, GREEN, 255) end
                    tx = tx + s + 6
                end
                if en.icon then                         -- an item's icon before its name
                    local s = mh - 4
                    local o = k(picture())
                    o:path(en.icon); o:size(s, s); o:pos(tx, ey + 2); o:show()
                    tx = tx + s + 6
                end
                place_text(t, tx, ey, mh, fs); t:show()
                P.els[#P.els + 1] = {kind = 'pop', x = px + 1, y = ey, w = pw - 2, h = mh, t = t, i = #P.els + 1, en = en, tx = tx}
                ey = ey + mh
            end
        end
        pv.align_frames = 6
    end
    -- beside the right-click list, while hovering a line that has one (Toss all marked on every character): each
    -- character's name, and under it their items with icon, name and count (1.61)
    local function side_clear()
        if P and P.side then for _, o in ipairs(P.side) do o:destroy() end end
        if P then P.side = nil end
    end
    local function side_build(en)
        side_clear()
        if not (P and pop and pop.geo and en and en.detail) then return end
        local list = en.detail()
        if #list == 0 then return end
        local z = sizes()
        local mh, fs, p = z.mh, z.fs, z.p
        local ic = math.max(12, mh - 4)
        local b = st.border
        local ws = windower.get_windower_settings()
        P.side = {}
        local function k(o) P.side[#P.side + 1] = o; return o end
        -- the lines: a header, then per character its name and its items
        local lines, who_now = {{head = en.detail_head or 'Will Be Tossed'}}, nil
        local MAX = 30
        local shown = 0
        for _, e in ipairs(list) do
            if shown >= MAX then break end
            if e.who ~= who_now then
                who_now = e.who
                local c = 0
                for _, e2 in ipairs(list) do if e2.who == e.who then c = c + 1 end end
                lines[#lines + 1] = {who = shown_name(e.who) .. (' (%d)'):format(c)}
            end
            lines[#lines + 1] = {it = e}
            shown = shown + 1
        end
        if #list > shown then lines[#lines + 1] = {note = ('+%d More'):format(#list - shown)} end
        local longest = 0
        for _, l in ipairs(lines) do
            local t = l.head or l.who or l.note or (item_name(l.it.id) .. (l.it.n > 1 and (' x' .. l.it.n) or ''))
            longest = math.max(longest, pv.un(t) + (l.it and 4 or 0))
        end
        local cw = text_cw[fs] or fs * 0.62
        local pw = math.floor(longest * cw + ic + p * 3 + 6)
        local ph = p + #lines * mh
        local g = pop.geo
        local px = g.x + g.w + 4
        if px + pw > ws.ui_x_res then px = math.max(0, g.x - pw - 4) end     -- no room on the right: on the left
        local py = math.max(0, math.min(g.y, ws.ui_y_res - ph))
        slab_put(k(slab()), px, py, pw, ph, {b.red, b.green, b.blue}, 255)
        slab_put(k(slab()), px + 1, py + 1, pw - 2, ph - 2, {st.bg.red, st.bg.green, st.bg.blue}, 250)
        local ey = py + math.floor(p / 2)
        for _, l in ipairs(lines) do
            local t = k(label())
            t:font(st.font); t:size(fs)
            if l.head then t:text(cs(RED) .. l.head .. '\\cr'); place_text(t, px + p, ey, mh, fs)
            elseif l.who then t:text(cs(GOLD) .. l.who .. '\\cr'); place_text(t, px + p, ey, mh, fs)
            elseif l.note then t:text(cs(GREY) .. l.note .. '\\cr'); place_text(t, px + p, ey, mh, fs)
            else
                local path = icon_path(l.it.id) or extract(l.it.id)
                if path then
                    local o = k(picture())
                    o:path(path); o:size(ic, ic); o:pos(px + p + 4, ey + math.floor((mh - ic) / 2)); o:show()
                end
                t:text(item_name(l.it.id) .. (l.it.n > 1 and (cs(GREY) .. ' x' .. l.it.n .. '\\cr') or ''))
                place_text(t, px + p + ic + 10, ey, mh, fs)
            end
            t:show()
            ey = ey + mh
        end
    end
    local function pop_hover(i)
        if not P or pop.hover == i then return end
        pop.hover = i
        local e = i and P.els[i]
        if e then slab_put(P.hl, e.x, e.y, e.w, e.h, {255, 255, 255}, 40) else P.hl:hide() end
        if e and e.en.detail then side_build(e.en) else side_clear() end
    end
    local function pop_close() pop = nil; destroy_P() end

    -- the title row, Refresh, the help line and the list buttons, by their real sizes. Done at the end of every redraw too, not
    -- only when measuring a frame later: else they jump to an estimated place and back each time (Sparks and Accolades did)
    function pv.place_real()
        local z, changed = sizes(), false
        local ttw = U.title:extents()
        local stw, sth = U.sort:extents()
        local tn = pv.un(U.title:text())
        if ttw and ttw > 0 and stw and stw > 0 and U.sort_el and ttw / math.max(tn, 1) >= z.fs * 0.45
            and sth and sth <= z.fs * 3 then
            local sx = U.title_x + ttw + z.p * 2
            U.sort:pos(sx, U.title_y + math.floor((U.title_h - sth) / 2))
            U.sort_el.x, U.sort_el.w = sx - 4, stw + pv.bpad(z.fs) * 2
        end
        local tw = U.x:extents()
        if tw and tw > 0 then
            local xe
            for _, e in ipairs(els) do if e.kind == 'x' then xe = e end end
            if xe then local _, th = U.x:extents(); U.x:pos(xe.x + math.floor((xe.w - tw) / 2), xe.y + math.floor((xe.h - th) / 2)) end
        end
        if U.inner and U.fy then                       -- Refresh and the help line, centred by their real width
            local hfs = math.max(6, z.fs - 1)
            local hw, hh = U.help:extents()
            if hw and hw > 0 then
                U.help:pos(U.inner.x + math.floor((U.inner.w - hw) / 2), U.fy + U.fg + z.mh * 3 + math.floor((z.mh - hh) / 2))
                if not help_w[hfs] or math.abs(help_w[hfs] - hw) > 2 then help_w[hfs] = hw; changed = true end
            end
        end
        return changed
    end
    -- text sits by its measured size; the lists grow to their longest line
    function pv.align()
        -- while the window is being dragged its stored places are out of date: measuring and placing
        -- would pull text back to where the window was, so it waits until the window is let go
        if wdrag then pv.align_frames = math.max(pv.align_frames or 0, 1); return end
        if probe_read((U and U.probe) or (P and P.probe)) then
            if U then layout() end
            if pop then pv.pop_build() end
            return
        end
        local z = sizes()
        local function fix(t, x, y, h, fs)
            local tw, th = t:extents()
            -- a believable height only (one taken mid-setup can be far off)
            if th and th >= fs * 0.8 and th <= fs * 3 then text_h[fs] = th; t:pos(x, y + math.floor((h - th) / 2)) end
            return tw
        end
        if U then
            local need, changed, waiting = {}, false, false
            for _, r in ipairs(U.rows) do
                local tw = fix(r.t, U.cols[r.col].tx, r.y, r.h, z.fs)
                local n = pv.un(r.t:text())
                -- a reading is only taken when it is believable for this font size: while Windower is still
                -- setting up a lot of new text it can report sizes far too small, not just zero. And not for
                -- a line whose text just changed: for a few frames Windower still reports the old text's
                -- width, which over the new text's length gave a far too wide character (and a wide window)
                local fresh_text = r.changed and (pv.frame or 0) - r.changed < 8
                if fresh_text then
                    waiting = true
                elseif tw and tw > 0 and (n < 4 or tw / n >= z.fs * 0.45) then
                    need[r.col] = math.max(need[r.col] or 0, tw)
                    local cw = n >= 8 and tw / n
                    -- (fixed-width text: once known, a reading far from it is a stale one, not a new truth)
                    local known = text_cw[z.fs]
                    if cw and cw <= z.fs * 1.4 and not (known and math.abs(cw - known) > known * 0.2) then text_cw[z.fs] = cw end
                else
                    waiting = true                      -- Windower hasn't drawn this text properly yet
                end
            end
            -- and for a while after each build it keeps measuring anyway, so a late correction still counts
            U.age = (U.age or 0) + 1
            if U.age < 90 then pv.align_frames = math.max(pv.align_frames or 0, 2) end
            -- a big window can take Windower several frames to set up: keep measuring until every line
            -- has been measured, so the lists always end up as wide as their text
            if waiting and (U.align_left or 0) > 0 then
                U.align_left = U.align_left - 1
                pv.align_frames = math.max(pv.align_frames or 0, 2)
            end
            if U.hint_row and U.hint:visible() then pv.decorate() end    -- place "x2 to drop" by its real width   -- Windower is drawing this window's text
            if pv.place_real() then changed = true end
            pv.btn_fit()
            for c, n in pairs(need) do
                if not cw_seen[c] or math.abs(cw_seen[c] - n) > 2 then cw_seen[c] = n; changed = true end
            end
            -- the new window only replaces the old one once its columns fit its own text: when the
            -- widths had to change this frame, it waits for the re-laid-out text to settle first
            local tw_t = U.title:extents()
            if changed then layout(); pv.align_frames = math.max(pv.align_frames or 0, 2)
            elseif not waiting and tw_t and tw_t > 0 then
                U.ready = true
                if U.fresh then U.fresh = false; layout() end   -- text drawn: now the pictures
            end
            veil_push()
        end
        if P then
            local wide = nil
            for _, e in ipairs(P.els) do
                local tw
                if e.en and e.en.font then              -- (a line in a font of its own: only centred, it says nothing about the others)
                    local _, th = e.t:extents()
                    if th and th > 0 then e.t:pos(e.tx, e.y + math.floor((e.h - th) / 2)) end
                else tw = fix(e.t, e.tx, e.y, e.h, z.fs) end
                local n = pv.un(e.t:text())
                if tw and n >= 8 then wide = math.max(wide or 0, tw / n) end
            end
            if wide and not text_cw[z.fs] and wide >= z.fs * 0.45 and wide <= z.fs * 1.4 then      -- (no bag window opened yet: the list learns its font's width here, and fits its words)
                if P.cw and math.abs(P.cw - wide) < 0.3 then text_cw[z.fs] = wide; pv.pop_build() else P.cw = wide; pv.align_frames = math.max(pv.align_frames or 0, 2) end
            end
        end
    end

    -- a glowing blue star on each row whose item is still waiting in the job going on (moves, drops, gathers,
    -- slips, selling): it's lined up to go
    local STARS = {}
    local STAR_PNG = windower.addon_path .. 'icons/star_queue.png'
    local function stars_tick()
        local j = w.sp
        local want = {}
        if w.open and U and U.rows and j and not j.done and #j.ids > 0 and (j.owner == w.target or j.owner == '*') and w.view ~= 'slips' then
            for i2, id in ipairs(j.ids) do if not j.state[i2] then want[id] = true end end
        end
        local n = 0
        if next(want) then
            local t = (math.sin(os.clock() * 5) + 1) / 2
            for _, row in ipairs(U.rows) do
                if row.it and want[row.it.id] and row.x and row.t:visible() then
                    n = n + 1
                    local o = STARS[n]
                    if not o then o = picture(); o:path(STAR_PNG); STARS[n] = o end
                    local sz = math.floor(row.h * (0.85 + 0.2 * t))
                    o:size(sz, sz)
                    o:pos(row.x + row.w - sz - 3, row.y + math.floor((row.h - sz) / 2))
                    o:alpha(math.floor(150 + 105 * t))
                    o:show()
                end
            end
        end
        for k2 = n + 1, #STARS do STARS[k2]:hide() end
    end
    function pv.tick()
        stars_tick()
        pv.slip_tick()                                  -- the owner's Storage Slip work, window open or not
        pv.sb_tick()                                    -- (learning to buy a slip)
        pv.sell_tick()                                  -- and its selling to an NPC
        pv.cry_tick()                                   -- and crystals to the Ephemeral Moogle
        pv.learn_tick()                                 -- and learning spells from scrolls
        pv.open_tick()                                  -- and opening coffers and such
        if pv.frame and pv.frame % 3 == 0 then pv.sp_follow() end
        pv.sp_pulse()
        pv.side_tick()
        pv.frame = (pv.frame or 0) + 1
        if wdrag and wdrag.nx then pv.drag_step() end    -- the window being moved: once per frame
        if w.poof and U and U.poof then                 -- the drop animation
            local pf = w.poof
            local f = math.floor((os.clock() - pf.t0) / POOF_STEP) + 1
            local frames = pf.frames or U.poof
            if f > POOF_FRAMES or not w.open then
                -- the list's background closes the gap again, but Windower takes a frame or two to redraw it,
                -- so the pieces that filled the gap stay a moment longer (same colour, underneath): no flash
                w.poof = nil
                for _, o in ipairs(frames) do o:hide() end
                w.poof_tail = w.open and {col = pf.col, ends = os.clock() + 0.5} or nil
                if w.open then pv.render() end           -- (closes the list up over the dropped item)
            elseif pf.x then
                for i, o in ipairs(frames) do
                    if i == f then o:pos(pf.x, pf.y); o:size(pf.s, pf.s); o:show() else o:hide() end
                end
            end
        end
        if w.poof_tail and U and (os.clock() > w.poof_tail.ends or not w.open) then
            local c = w.poof_tail.col
            w.poof_tail = nil
            if U.poof_back then U.poof_back:hide() end
            if U.cols[c] and U.cols[c].area2 then U.cols[c].area2:hide() end
        end
        if w.fx and U then pv.fx_tick() end              -- a move effect
        if U and U.itip then pv.tip_tick() end           -- an item's description on hover
        if U and U.veiled then pv.align_frames = math.max(pv.align_frames or 0, 1) end   -- measure until it can be shown
        retire_tick()
        if U and U.fresh then                           -- never holds the pictures back for more than ~1.5 s
            U.fresh_n = (U.fresh_n or 0) + 1
            if U.fresh_n > 90 then U.fresh = false; layout() end
        end
        track_all()                                     -- this character's own bags, in the menu's order
        if (pv.watch_last or 0) + 1 <= os.clock() then pv.watch_last = os.clock(); pv.watch_tick() end
        pv.autotoss_tick()                              -- junk that just arrived (when turned on)
        if (pv.align_frames or 0) > 0 then pv.align_frames = pv.align_frames - 1; pv.align() end
        -- some icons each frame, so opening a full bag doesn't stall the game
        for _ = 1, 12 do
            local id = table.remove(icon_queue, 1)
            if not id then break end
            local p = extract(id)
            if p and U then
                for _, r in ipairs(U.rows) do
                    if r.it.id == id then r.icon:path(p); r.has_icon = true; if r.x and not U.fresh then r.icon:show() end end
                end
            end
        end
        if w.open then
            local now = os.clock()
            if U and U.anon ~= (st.anon == true) then pv.render() end      -- names hidden or shown from the menu
            if w.marked and now - (w.marked_t or 0) > 900 then w.marked = nil; w.marks_by = nil; pv.decorate() end   -- (15 minutes untouched)
            if w.junk_mark and now - w.junk_mark > MARK_TIME then w.junk_mark = nil; pv.decorate() end
            if w.cw_probe then                          -- the font measuring line (first opening)
                local tw = w.cw_probe:extents()
                local cw = tw and tw / pv.un(string.rep('M', 32))
                if (cw and cw >= w.cw_fs * 0.45 and cw <= w.cw_fs * 1.4) or now > w.cw_until then
                    if cw and cw >= w.cw_fs * 0.45 and cw <= w.cw_fs * 1.4 then text_cw[w.cw_fs] = cw end
                    w.cw_probe:destroy(); w.cw_probe = nil
                    if w.items and not U then pv.render() end      -- the list was waiting for it
                end
            end
            if not U and w.first_wait and now >= w.first_wait and not w.cw_probe then w.first_wait = nil; pv.render() end   -- no answer yet: show "Asking..."
            if not w.items and not w.late_drawn and now - (w.asked or 0) > 3 then w.late_drawn = true; pv.render() end
        end
    end

    local function request(name, bagkey)
        reqn = reqn + 1
        if w.target ~= name then                             -- another character: this one's marks are kept for it, that one's come back
            w.marks_by = w.marks_by or {}
            if w.target and w.marked and w.marked_who == w.target and next(w.marked) then w.marks_by[w.target] = w.marked end
            w.marked = w.marks_by[name]; w.marks_by[name] = nil
            w.marked_who = w.marked and name or nil
            w.marked_t = os.clock()
        end
        w.open, w.target, w.bag, w.req = true, name, bagkey, tostring(reqn)
        w.items, w.got, w.parts, w.asked, w.max, w.count = nil, {}, nil, os.clock(), nil, nil
        w.junk_mark, w.hover = nil, nil
        if demo then
            w.items, w.count, w.max = {}, #DEMO_ITEMS, 80
            for _, d in ipairs(DEMO_ITEMS) do w.items[#w.items + 1] = {slot = d[1], id = d[2], count = d[3], status = d[4]} end
            game_order(w.items)
        else
            send(name, ('isp q %s %s %s %s'):format(me, name, bagkey, w.req))
        end
        -- while asking, the old list stays until the answer comes. A fresh opening shows nothing for up to
        -- 0.4 s, so it normally appears straight away with the list, not as a small "Asking..." box first.
        if not w.cw_probe and (w.items or (not U and not (w.first_wait and os.clock() < w.first_wait))) then pv.render() end
    end
    function pv.refresh_order() if w.open and w.target then request(w.target, w.bag) end end
    hooks.refresh_order = pv.refresh_order

    function pv.close()
        if w.open and w.target then send(w.target, ('isp uw %s %s'):format(me, w.target)) end   -- stop its updates
        pv.side_close()
        w.open = false
        w.dlog, w.dpend = nil, nil                      -- the "Dropped:" line starts over next time
        if w.cw_probe then w.cw_probe:destroy(); w.cw_probe = nil end
        pop_close()
        destroy_U(true)
        for _, r in ipairs(retired) do for _, o in ipairs(r.all) do o:destroy() end end
        retired = {}
        geo_w, wdrag = nil, nil
    end
    function pv.is_open() return w.open or pop ~= nil end

    function pv.open(name, bagkey)
        pop_close()
        if w.sp and w.sp.done then w.sp = nil end       -- a finished job's box closes when you go to another bag
        w.sp_show = nil
        if not w.open then
            w.side = nil; w.first_wait = os.clock() + 0.4                    -- a fresh opening
            -- the first opening also measures the list font (an invisible line of 32 letters) before the
            -- window is shown, so it opens at its real width instead of growing once the text is drawn
            local fs = sizes().fs
            if not text_cw[fs] and not w.cw_probe then
                local t = label()
                t:font(st.font); t:size(fs); t:alpha(0); t:stroke_alpha(0)
                t:text(string.rep('M', 32)); t:pos(0, 0); t:show()
                w.cw_probe, w.cw_fs, w.cw_until = t, fs, os.clock() + 1.5
            end
        end
        w.view, w.input = 'bag', nil
        if bagkey ~= w.bag or name ~= w.target then w.scroll = 0 end
        if name ~= w.target then w.dlog, w.dpend = nil, nil end
        w.late_drawn = false
        if name ~= w.target then cw_seen = {} end
        w.status = nil
        request(name, bagkey or 'inventory')
    end

    -- the Wardrobes tab: pick one of that character's unlocked wardrobes
    function pv.ward_pick(x, y)
        local name = w.target
        pop = {x = x, y = y, entries = {{text = 'Wardrobes', head = true}}}
        local tc, tm = 0, 0
        for _, wd in ipairs(wd_of[name] or {}) do tc, tm = tc + wd[2], tm + wd[3] end
        pop.entries[#pop.entries + 1] = {text = ('%sAll wardrobes  %d/%d'):format(w.bag == 'wardrobes' and '> ' or '', tc, tm),
            act = function() pv.open(name, 'wardrobes') end}
        pop.entries[#pop.entries + 1] = {sep = true}
        for _, wd in ipairs(wd_of[name] or {}) do
            local bk = wd[1]
            pop.entries[#pop.entries + 1] = {text = ('%s%s  %d/%d'):format(bk == w.bag and '> ' or '', BAG_LABEL[bk], wd[2], wd[3]),
                act = function() pv.open(name, bk) end}
        end
        pv.pop_build()
    end

    -- right-click a strip box: pick which bag to look at
    function pv.chooser(name, x, y)
        pop = {x = x, y = y, entries = {{text = shown_name(name), head = true}}}
        for _, bk in ipairs(bags_for(name)) do
            pop.entries[#pop.entries + 1] = {text = BAG_LABEL[bk], act = function() pv.open(name, bk) end}
        end
        pv.pop_build()
    end

    -- Move effects, when an item is moved from this window: "whoosh" (its name speeds off with a streak),
    -- "warp" (a swirl takes it), "fly" (a name tag arcs up into the bag's tab). With each, the bag's tab
    -- flashes gold and "+N" floats up next to it; a whole stack then leaves the list straight away.
    -- each effect is a timeline (seconds): its parts, when the bag's tab flashes, when "+N" starts,
    -- when the list closes up, and when it's all over
    local FX_PLAN = {
        whoosh = {whoosh = {0, 0.6, 11}, flash = {0.27, 0.72}, plus = 0.33, done = 0.6, over = 1.1},
        warp   = {shrink = {0, 0.6}, flash = {0.27, 0.72}, plus = 0.33, done = 0.6, over = 1.1},
        fly    = {fly = {0, 0.6}, flash = {0.27, 0.72}, plus = 0.33, done = 0.6, over = 1.1},
        combo  = {whoosh = {0, 0.35, 4}, fly = {0.22, 0.75}, swirl = {0.68, 1.1}, flash = {0.7, 1.2}, plus = 0.8, done = 1.1, over = 1.9},
        -- a drop: after the poof, a tag flies from the smoke into the Recycle Bin tab
        drop   = {fly = {0.3, 0.8}, swirl = {0.75, 1.15}, flash = {0.75, 1.25}, plus = 0.85, done = 0.5, over = 1.9},
    }
    local function fx_clear()
        if not U or not U.fx_name then return end
        U.fx_name:text(''); U.fx_tag:text(''); U.fx_tag:bg_alpha(0); U.fx_plus:text('')
        for _, o in ipairs(U.fx_streak) do o:hide() end
        for _, o in ipairs(U.fx_dots or {}) do o:hide() end
    end
    local function fx_start(it, bk, n)
        local kind = st.move_fx or 'combo'
        if not U or not U.fx_name or not FX_PLAN[kind] then return end
        for _, r in ipairs(U.rows) do
            if r.it and r.it.slot == it.slot and r.it.id == it.id and r.x and ibag(r.it) == ibag(it) then
                local tab
                for _, e in ipairs(els) do
                    if e.kind == 'tab' and (e.bag == bk or (e.bag == 'wardrobes' and WARD_BAG[bk])) then tab = e end
                end
                local full = n >= (it.count or 1)
                fx_clear()
                w.fx = {kind = kind, plan = FX_PLAN[kind], t0 = os.clock(), x0 = U.cols[r.col].tx, y0 = r.y, h = r.h, col = r.col, row = r.row,
                    name = (item_name(it.id) or '?') .. (n > 1 and (' x' .. n) or ''), n = n, bag = bk, tab = tab, full = full}
                if full then
                    w.gone = {target = w.target, bag = ibag(it), slot = it.slot, id = it.id, ends = os.clock() + 4}
                    r.t:text(''); r.last = ''; r.icon:hide()
                end
                if kind == 'warp' then                      -- the swirl: pictures, in a gap like the poof's
                    if w.poof_tail and U.cols[w.poof_tail.col] then U.cols[w.poof_tail.col].area2:hide() end
                    w.poof_tail = nil
                    w.poof = {col = r.col, row = r.row, t0 = os.clock(), frames = U.warp}
                    layout()
                end
                return
            end
        end
    end
    function pv.fx_drop(it, r)                         -- called by the poof (a drop goes to the Recycle Bin)
        if not U or not U.fx_name or (st.move_fx or 'combo') == 'off' or w.bag == 'recycle' then return end
        local tab
        for _, e in ipairs(els) do if e.kind == 'tab' and e.bag == 'recycle' then tab = e end end
        if not tab then return end
        fx_clear()
        local z = sizes()
        w.fx = {kind = 'drop', plan = FX_PLAN.drop, t0 = os.clock(), x0 = U.cols[r.col].tx, y0 = r.y, h = r.h, col = r.col, row = r.row,
            wx = U.cols[r.col].tx + math.floor(z.mh * 0.4),
            name = (item_name(it.id) or '?') .. ((it.count or 1) > 1 and (' x' .. it.count) or ''), n = it.count or 1, bag = 'recycle', tab = tab, full = false}
    end
    local function phase(t, span)                       -- 0..1 inside the span, nil outside it
        if not span or t < span[1] or t > span[2] then return nil end
        return (t - span[1]) / (span[2] - span[1])
    end
    -- an item's description: shown after the mouse rests on it a moment, hidden as soon as it moves off
    -- what the inventory's Sort does: the same words as its first click, shown while the mouse rests on it
    local function sort_help()
        return ("Click Sort again to sort %s's inventory in their game's own menu. "
            .. "It presses the keys for you, so leave that window's keyboard alone for a few seconds."):format(shown_name(w.target))
    end
    pv.sort_help = sort_help
    local aug_cache = {}                                -- owner:bag:slot:id -> {list} (false: asked, no answer yet)
    function pv.aug_got(from, bk, slot, id, text)
        local l = {}
        if text ~= '-' then for a in text:gmatch('[^|]+') do l[#l + 1] = a end end
        aug_cache[from .. ':' .. bk .. ':' .. slot .. ':' .. id] = l
        if w.tip_on and w.tip_slot == slot then w.tip_on, w.tip_at = false, 0; w.tip_slot = slot end   -- shown again with them
    end
    -- how many of an item its owner has in each bag: counted here for this character, else asked from the owner's window
    -- (which answers as for the box under the game's cursor) and kept for a few seconds
    pv.tip_c = {}                                       -- owner:id -> {t, c}
    function pv.tip_bags(it)
        if demo then return {[w.bag] = it.count or 1, safe = 22, satchel = 10} end
        if w.target == me then return (HV.counts(it.id)) end
        local key = w.target .. ':' .. it.id
        local h = pv.tip_c[key]
        if not h or os.clock() - h.t > 5 then
            pv.tip_c[key] = {t = os.clock(), c = h and h.c}
            windower.send_ipc_message(('isp hv %s tip%d %d'):format(me, it.id, it.id))
        end
        return pv.tip_c[key].c
    end
    function pv.tip_where(from, id, c)
        pv.tip_c[from .. ':' .. id] = {t = os.clock(), c = c}
        if not w.tip_on or from ~= w.target then return end
        for _, i2 in ipairs(w.items or {}) do if i2.slot == w.tip_slot and i2.id == id then w.tip_on, w.tip_at = false, 0 end end      -- shown again with them
    end
    function pv.tip_tick()
        local on_sort = w.open and w.hover_sort and w.bag == 'inventory' and w.view == 'bag' and not pop and not wdrag
        local on_tab = w.open and w.hover_tab and not pop and not wdrag and ('tab:' .. w.hover_tab) or nil
        local slot = on_sort and 'sort' or on_tab or (w.open and st.item_tips and not pop and not wdrag and not w.fx and not w.poof and w.view == 'bag'
            and w.hover and w.mx and geo_w and w.mx >= geo_w.x and w.mx < geo_w.x + geo_w.w and w.my >= geo_w.y and w.my < geo_w.y + geo_w.h and w.hover or nil)
        if slot ~= w.tip_slot then
            w.tip_slot, w.tip_at, w.tip_on = slot, os.clock() + 0.35, false
            U.itip:text(''); U.itip:bg_alpha(0)
            return
        end
        if not slot or w.tip_on or os.clock() < (w.tip_at or 0) then
            if w.tip_on and slot then             -- follows the mouse
                local tw, th = U.itip:extents()
                local ws = windower.get_windower_settings()
                local px, py = w.mx + 18, w.my + 22
                if tw and px + tw > ws.ui_x_res then px = w.mx - tw - 12 end
                if th and py + th > ws.ui_y_res then py = w.my - th - 12 end
                U.itip:pos(math.max(0, px), math.max(0, py))
            end
            return
        end
        if type(slot) == 'string' and slot:match('^tab:') then   -- a bag's tab: how many spaces are free
            w.tip_on = true
            local bk = slot:sub(5)
            local lines = {}
            local function one(b2)
                local f = bag_fill(w.target, b2)
                if f then
                    local free = f[2] - f[1]
                    lines[#lines + 1] = cs(GOLD) .. (BAG_LABEL[b2] or b2) .. '\\cr' .. '  ' .. cs(fill_col(f)) .. ('%d/%d'):format(f[1], f[2]) .. '\\cr'
                        .. '  ' .. cs(free == 0 and RED or GREEN) .. (free == 0 and 'full' or (free .. ' free')) .. '\\cr'
                end
            end
            if bk == 'wardrobes' then for _, wd in ipairs(wd_of[w.target] or {}) do one(wd[1]) end
            elseif bk == 'recycle' then lines[#lines + 1] = cs(GOLD) .. 'Recycle Bin' .. '\\cr' .. cs(GREY) .. '  what was dropped, until you zone' .. '\\cr'; one('recycle')
            else one(bk) end
            if #lines == 0 then lines[1] = cs(GREY) .. (BAG_LABEL[bk] or bk) .. ': not known yet' .. '\\cr' end
            local z = sizes()
            U.itip:font(st.font); U.itip:size(math.max(8, z.fs - 1))
            U.itip:text(table.concat(lines, '\n'))
            U.itip:bg_color(st.bg.red, st.bg.green, st.bg.blue); U.itip:bg_alpha(235)
            U.itip:pos(w.mx + 18, w.my + 22)
            return
        end
        if slot == 'sort' then                          -- the Sort button: what it does
            w.tip_on = true
            local lines = {cs(GOLD) .. 'Sort (click twice)' .. '\\cr'}
            for _, l in ipairs(wrap((sort_help():gsub('^Click Sort again', 'Click Sort twice')), 44)) do lines[#lines + 1] = l end
            local z = sizes()
            U.itip:font(st.font); U.itip:size(math.max(8, z.fs - 1))
            U.itip:text(table.concat(lines, '\n'))
            U.itip:bg_color(st.bg.red, st.bg.green, st.bg.blue); U.itip:bg_alpha(235)
            U.itip:pos(w.mx + 18, w.my + 22)
            return
        end
        local it
        for _, i2 in ipairs(w.items or {}) do if i2.slot == slot then it = i2 end end
        if not it then return end
        w.tip_on = true
        -- the full readout, as the game's item window has it: name and Rare/Ex, the description (stats included),
        -- weapon type with DMG and Delay, level and jobs, Item Level, slot, stack, what an NPC pays, its Storage Slip
        local r = item(it.id) or {}
        local rex = rex_label(it.id)
        local lines = {cs(GOLD) .. item_name(it.id) .. '\\cr' .. (rex and ('  ' .. cs(RED) .. rex .. '\\cr') or '')}
        if r.en and r.enl and r.enl:lower() ~= r.en:lower() then lines[#lines + 1] = cs(GREY) .. r.enl .. '\\cr' end
        local d = item_desc(it.id)
        if d then
            for para in (d .. '\n'):gmatch('([^\n]*)\n') do
                for _, l in ipairs(wrap(para, 44)) do lines[#lines + 1] = l end
            end
        end
        local okr, RS = pcall(require, 'resources')
        RS = okr and RS or {}
        if r.damage or r.delay then
            local sk = r.skill and RS.skills and RS.skills[r.skill]
            lines[#lines + 1] = cs(TEAL) .. ('(%s)'):format(sk and sk.en or 'Weapon') .. '\\cr'
                .. ((d and d:find('DMG:')) and '' or ((r.damage and ('  DMG:%d'):format(r.damage) or '') .. (r.delay and ('  Delay:%d'):format(r.delay) or '')))   -- (unless the description has them)
        end
        if r.level and r.level > 0 then
            local jl, nj = {}, 0
            if type(r.jobs) == 'table' then
                for jid in pairs(r.jobs) do
                    nj = nj + 1
                    local jr = RS.jobs and RS.jobs[jid]
                    if jr and jid > 0 then jl[#jl + 1] = {jid, jr.ens or jr.en} end
                end
            end
            table.sort(jl, function(a, b) return a[1] < b[1] end)
            local names = {}
            for _, e in ipairs(jl) do names[#names + 1] = e[2] end
            local jobs_txt = #names >= 22 and 'All Jobs' or table.concat(names, '/')
            for k2, l in ipairs(wrap(('Lv.%d %s'):format(r.level, jobs_txt), 44)) do lines[#lines + 1] = (k2 == 1 and cs(TEAL) or cs(TEAL) .. '  ') .. l .. '\\cr' end
        end
        if r.item_level and r.item_level > 0 then
            lines[#lines + 1] = cs(GOLD) .. ('<Item Level: %d>'):format(r.item_level) .. '\\cr'
                .. (r.superior_level and r.superior_level > 0 and (cs(GREY) .. ('  Su%d'):format(r.superior_level) .. '\\cr') or '')
        end
        local extra = {}
        if type(r.slots) == 'table' and next(r.slots) then
            local sl = {}
            for sid in pairs(r.slots) do local sr = RS.slots and RS.slots[sid]; if sr then sl[#sl + 1] = sr.en end end
            table.sort(sl)
            if #sl > 0 then extra[#extra + 1] = table.concat(sl, '/') end
        end
        if (r.stack or 1) > 1 then extra[#extra + 1] = ('Stack %d'):format(r.stack) end
        local sp = sell_price(it.id)
        if sp then
            local n = it.count or 1                     -- a stack: what all of it would fetch
            extra[#extra + 1] = ('NPC ~%sg each'):format(comma(sp)) .. (n > 1 and ('  (%d x %s = ' .. '\\cr' .. cs(GREEN) .. '~%sg' .. '\\cr' .. cs(GREY) .. ')'):format(n, comma(sp), comma(sp * n)) or '')
        elseif has_flag(it.id, 'No NPC Sale') then extra[#extra + 1] = 'no NPC sale' end
        if #extra > 0 then lines[#lines + 1] = cs(GREY) .. table.concat(extra, '   ') .. '\\cr' end
        if type(r.slots) == 'table' and next(r.slots) and BAG_ID[ibag(it)] then   -- gear: its augments, asked from the owner once
            local key = w.target .. ':' .. ibag(it) .. ':' .. it.slot .. ':' .. it.id
            local al = aug_cache[key]
            if al == nil and not demo then
                aug_cache[key] = false
                send(w.target, ('isp aug %s %s %s %d %d'):format(w.target, me, ibag(it), it.slot, it.id))
            elseif type(al) == 'table' and #al > 0 then
                lines[#lines + 1] = cs(GOLD) .. 'Augments:' .. '\\cr'
                for _, a in ipairs(al) do for _, l in ipairs(wrap(a, 42)) do lines[#lines + 1] = '  ' .. cs(GREEN) .. l .. '\\cr' end end
            end
        end
        do                                              -- in more places than this one: which bags, how many in each, and in all
            local c, parts, all = pv.tip_bags(it), {}, 0
            for _, b in ipairs(BAGS) do
                local n = c and c[b.key]
                if n then parts[#parts + 1] = b.label .. ' ' .. comma(n); all = all + n end
            end
            if #parts > 1 or all > (it.count or 1) then
                lines[#lines + 1] = cs(GOLD) .. 'In All Bags: ' .. '\\cr' .. comma(all)
                for _, l in ipairs(wrap(table.concat(parts, ', '), 42)) do lines[#lines + 1] = '  ' .. cs(TEAL) .. l .. '\\cr' end
            end
        end
        local sn = slip_of(it.id)
        if sn then lines[#lines + 1] = cs(TEAL) .. ('Goes on Storage Slip %02d'):format(sn) .. '\\cr' end
        local z = sizes()
        U.itip:font(st.font); U.itip:size(math.max(8, z.fs - 1))
        U.itip:text(table.concat(lines, '\n'))
        U.itip:bg_color(st.bg.red, st.bg.green, st.bg.blue); U.itip:bg_alpha(235)
        U.itip:pos(w.mx + 18, w.my + 22)
    end

    function pv.fx_tick()
        local fx = w.fx
        local plan = fx.plan
        local t = os.clock() - fx.t0
        if t >= plan.over or not w.open then
            w.fx = nil
            fx_clear()
            if w.open then pv.decorate() end
            return
        end
        local z = sizes()
        local mh, fs = z.mh, z.fs
        local WHITE_ = {235, 235, 235}
        -- 1. whoosh: the name speeds off to the right with a teal streak
        local pw = phase(t, plan.whoosh)
        if pw then
            local e = pw * pw
            local dx = math.floor(e * mh * plan.whoosh[3])
            fx.wx = fx.x0 + dx                          -- where the fly starts (combo)
            local a = math.floor(255 * (1 - pw))
            U.fx_name:font(st.font); U.fx_name:size(fs)
            U.fx_name:text(cs(WHITE_) .. fx.name .. '\\cr'); U.fx_name:alpha(a); U.fx_name:stroke_alpha(math.floor(a * 0.8))
            place_text(U.fx_name, fx.x0 + dx, fx.y0, fx.h, fs)
            local sw = math.floor(mh * 0.7)
            for k2, o in ipairs(U.fx_streak) do
                local sx = fx.x0 + dx - k2 * (sw + 2)
                if sx > fx.x0 - mh then
                    slab_put(o, sx, fx.y0 + math.floor(fx.h * 0.38), sw, math.max(2, math.floor(fx.h * 0.24)), TEAL, math.floor(170 * (1 - pw) * (1 - k2 / 6)))
                else
                    o:hide()
                end
            end
        elseif plan.whoosh and not fx.w_done and t > plan.whoosh[2] then
            fx.w_done = true
            U.fx_name:text('')
            for _, o in ipairs(U.fx_streak) do o:hide() end
        end
        -- (warp on its own) the name shrinks away while the swirl pictures play over its line
        local ps = phase(t, plan.shrink)
        if ps then
            local keep = math.max(0, math.ceil(#fx.name * (1 - ps * 1.3)))
            local a = math.floor(255 * math.max(0, 1 - ps * 1.2))
            U.fx_name:font(st.font); U.fx_name:size(fs)
            U.fx_name:text(keep > 0 and (cs({200, 220, 255}) .. fx.name:sub(1, keep) .. '\\cr') or '')
            U.fx_name:alpha(a); U.fx_name:stroke_alpha(math.floor(a * 0.8))
            place_text(U.fx_name, fx.x0, fx.y0, fx.h, fs)
        elseif plan.shrink and not fx.s_done and t > plan.shrink[2] then
            fx.s_done = true
            U.fx_name:text('')
        end
        -- 2. fly: a name tag arcs up into the bag's tab
        local pf = fx.tab and phase(t, plan.fly)
        if pf then
            local e = 1 - (1 - pf) * (1 - pf)
            local sx = fx.wx or fx.x0
            local tx, ty = fx.tab.x + math.floor(fx.tab.w * 0.25), fx.tab.y
            local x = sx + (tx - sx) * e
            local y = fx.y0 + (ty - fx.y0) * e - mh * 3 * math.sin(pf * math.pi)
            local a = math.floor(255 * math.min(1, pf * 5)) -- fades in (after the whoosh), fades out on arrival
            if pf > 0.85 then a = math.floor(255 * (1 - (pf - 0.85) / 0.15)) end
            U.fx_tag:font(st.font); U.fx_tag:size(math.max(6, math.floor(fs * (1 - 0.35 * pf))))
            U.fx_tag:text(cs(WHITE_) .. fx.name .. '\\cr')
            U.fx_tag:bg_color(40, 110, 150); U.fx_tag:bg_alpha(math.floor(a * 0.9))
            U.fx_tag:alpha(a); U.fx_tag:stroke_alpha(math.floor(a * 0.6))
            U.fx_tag:pos(math.floor(x), math.floor(y))
        elseif plan.fly and not fx.f_done and t > plan.fly[2] then
            fx.f_done = true
            U.fx_tag:text(''); U.fx_tag:bg_alpha(0)
        end
        -- 3. swirl at the tab: little sparks spin round it and close in
        local pd = fx.tab and phase(t, plan.swirl)
        if pd then
            local cx, cy = fx.tab.x + math.floor(fx.tab.w * 0.4), fx.tab.y + math.floor(fx.tab.h / 2)
            local r = mh * (0.4 + 1.3 * math.sin(math.min(1, pd * 1.2) * math.pi)) * (1 - 0.5 * pd)
            local a = pd < 0.6 and 230 or math.floor(230 * (1 - (pd - 0.6) / 0.4))
            local ds = math.max(3, math.floor(mh * 0.22))
            for i = 1, 8 do
                local ang = pd * 9 + i * (math.pi / 4)
                local x = cx + math.cos(ang) * r * 1.6
                local y = cy + math.sin(ang) * r * 0.6
                slab_put(U.fx_dots[i], math.floor(x - ds / 2), math.floor(y - ds / 2), ds, ds, {170, 210, 255}, a)
            end
            local gs = math.max(4, math.floor(mh * 0.5 * math.sin(pd * math.pi)))
            slab_put(U.fx_dots[9], cx - math.floor(gs / 2), cy - math.floor(gs / 2), gs, gs, {230, 242, 255}, math.floor(a * 0.8))
        elseif plan.swirl and not fx.d_done and t > plan.swirl[2] then
            fx.d_done = true
            for _, o in ipairs(U.fx_dots) do o:hide() end
        end
        -- the list closes up once the item has gone
        if not fx.ended and t >= plan.done then
            fx.ended = true
            if not w.poof then pv.render() end
        end
        -- the bag's tab flashes, and "+N" floats up above it
        local flash = phase(t, plan.flash) ~= nil
        if flash ~= fx.flash then fx.flash = flash; pv.decorate() end
        if fx.tab and t >= plan.plus then
            local q = (t - plan.plus) / (plan.over - plan.plus)
            local a = math.floor(255 * math.max(0, 1 - q))
            U.fx_plus:font(st.font); U.fx_plus:size(fs + 2)
            U.fx_plus:text(cs(GOLD) .. '+' .. fx.n .. '\\cr'); U.fx_plus:alpha(a); U.fx_plus:stroke_alpha(math.floor(a * 0.8))
            U.fx_plus:pos(fx.tab.x + math.floor(fx.tab.w * 0.35), fx.tab.y - math.floor(mh * 0.55) - math.floor(q * mh * 0.6))
        end
    end

    local function ask_move(it, bk, n)
        n = math.max(1, math.min(n or it.count, it.count))
        fx_start(it, bk, n)
        if demo then set_status(true, 'Demo: nothing is moved.'); return pv.decorate() end
        w.ask_id = it.id
        set_status(true, ('Asking %s to move %s x%d to the %s...'):format(shown_name(w.target), item_name(it.id), n, BAG_LABEL[bk]:lower()))
        send(w.target, ('isp m %s %s %s %d %d %d %s %d'):format(me, w.target, ibag(it), it.slot, it.id, it.count, bk, n))
        pv.decorate()
    end

    local function ask_takeout(it)
        if demo then set_status(true, 'Demo: nothing is taken out.'); return pv.decorate() end
        set_status(true, ('Asking %s to take %s out of the Recycle Bin...'):format(shown_name(w.target), item_name(it.id)))
        send(w.target, ('isp t %s %s %d %d %d'):format(me, w.target, it.slot, it.id, it.count))
        pv.decorate()
    end
    pv.ask_takeout = ask_takeout

    -- Store on Storage Slips (asked from the bag window). The owner needs a Porter Moogle within 6 yalms, as by hand.
    -- The items come into the inventory from the Satchel, Sack, Case (and the Mog House bags where they can be
    -- reached); porter.lua takes each slip out of its bag, trades it with its pieces (wardrobes too), and puts it back.
    ------------------------------------------------------------ buying a Storage Slip, learned once by hand
    -- The Porter Moogle sells slips through its menu; which answers buy which slip isn't known in advance. With
    -- "learn" on, buy a slip by hand: the menu answers your game sends to the Porter Moogle are recorded, with the
    -- slip that came. That slip can then be bought again the same way; with two different slips learned, the
    -- answers that change with the slip's number are worked out, so any slip can be bought. Each character keeps
    -- what it learned in data/slipbuy_<name>.lua, and every character reads all of them.
    local SB = {learn = nil, rec = nil}
    do
    local function le(v, n) local t = {}; for i = 1, n do t[i] = string.char(v % 256); v = math.floor(v / 256) end; return table.concat(t) end
    local function num(sd, at, n) local v = 0; for i = n, 1, -1 do v = v * 256 + (sd:byte(at + i) or 0) end; return v end
    SB.le, SB.num = le, num
    function SB.load()                                  -- every character's recordings: {slip = n, steps = {{option, auto}, ...}}
        local all = {}
        local dir = windower.addon_path .. 'data/'
        local ok, files = pcall(windower.get_dir, dir)
        for _, fname in ipairs(ok and files or {}) do
            if fname:match('^slipbuy_.+%.lua$') then
                local f = loadfile(dir .. fname)
                local ok2, t = false, nil
                if f then ok2, t = pcall(f) end
                if ok2 and type(t) == 'table' then for _, r in ipairs(t) do if type(r) == 'table' and r.slip and r.steps then all[#all + 1] = r end end end
            end
        end
        return all
    end
    function SB.save_mine(rec)                          -- adds one recording to this character's file
        local mine = {}
        local f0 = loadfile(windower.addon_path .. 'data/slipbuy_' .. me .. '.lua')
        if f0 then local ok, t = pcall(f0); if ok and type(t) == 'table' then mine = t end end
        for i = #mine, 1, -1 do if mine[i].slip == rec.slip then table.remove(mine, i) end end
        mine[#mine + 1] = rec
        local out = {'return {'}
        for _, r in ipairs(mine) do
            local st2 = {}
            for _, sp in ipairs(r.steps) do st2[#st2 + 1] = ('{%d, %d}'):format(sp[1], sp[2]) end
            out[#out + 1] = ('  {slip = %d, steps = {%s}},'):format(r.slip, table.concat(st2, ', '))
        end
        out[#out + 1] = '}'
        local tmp = windower.addon_path .. 'data/slipbuy_' .. me .. '.lua.tmp'
        local f = io.open(tmp, 'w')
        if not f then return end
        f:write(table.concat(out, '\n') .. '\n'); f:close()
        os.remove(windower.addon_path .. 'data/slipbuy_' .. me .. '.lua')
        os.rename(tmp, windower.addon_path .. 'data/slipbuy_' .. me .. '.lua')
    end
    -- Learned from buying Storage Slip 30 by hand (Dec 17 2026): the Porter Moogle takes one answer, the slip's
    -- number less one times 16, plus 1 (slip 30: 29 * 16 + 1 = 465). So every slip is known without learning;
    -- a recording in data/slipbuy_<name>.lua still comes first, and a wrong slip stops all buying.
    local function built_in(n) return {{(n - 1) * 16 + 1, 0}} end
    function SB.recipe(n)                               -- the answers that buy slip n
        local all = SB.load()
        for _, r in ipairs(all) do if r.slip == n then return r.steps end end
        if n >= 1 and n <= 40 then return built_in(n) end
        for i = 1, #all do                              -- two different slips with the same steps: answers = a * slip + b
            for k = i + 1, #all do
                local a1, a2 = all[i], all[k]
                if a1.slip ~= a2.slip and #a1.steps == #a2.steps then
                    local out, good = {}, true
                    for s2 = 1, #a1.steps do
                        local v1, v2 = a1.steps[s2][1], a2.steps[s2][1]
                        if a1.steps[s2][2] ~= a2.steps[s2][2] then good = false; break end
                        local d = (v2 - v1) / (a2.slip - a1.slip)
                        if d ~= math.floor(d) then good = false; break end
                        local v = v1 + d * (n - a1.slip)
                        if v < 0 then good = false; break end
                        out[s2] = {v, a1.steps[s2][2]}
                    end
                    if good then return out end
                end
            end
        end
        return nil
    end
    function SB.known()                                 -- for messages: which slips, and whether any can be bought
        local all, nums = SB.load(), {}
        for _, r in ipairs(all) do nums[#nums + 1] = ('%02d'):format(r.slip) end
        table.sort(nums)
        local any = false
        for i = 1, #all do for k = i + 1, #all do if all[i].slip ~= all[k].slip and #all[i].steps == #all[k].steps then any = true end end end
        return nums, any
    end
    local function porter_near()
        local m = windower.ffxi.get_mob_by_name('Porter Moogle')
        return m and m.valid_target ~= false and m.distance and math.sqrt(m.distance) <= 6 and m or nil
    end
    SB.porter_near = porter_near
    -- recording: the Porter Moogle's menu opening, every answer your game sends it, and the slip that arrives
    local function slips_held()
        local P = slips()
        local have = {}
        if not P then return have end
        for n in pairs(P.scan().slips) do have[n] = true end
        return have
    end
    windower.register_event('incoming chunk', function(id, data)
        if not SB.learn or SB.buying then return end
        if os.clock() > SB.learn.till then SB.learn, SB.rec = nil, nil; windower.add_to_chat(167, '[InvSpacePlus] Slip learning timed out (nothing was bought).'); return end
        if id == 0x034 or id == 0x032 then
            local npc = num(data, 0x04, 4)
            local m = windower.ffxi.get_mob_by_id and windower.ffxi.get_mob_by_id(npc)
            if m and m.name == 'Porter Moogle' then SB.rec = {steps = {}, before = slips_held(), npc = npc} end
        end
    end)
    windower.register_event('outgoing chunk', function(id, data, modified, injected)
        if id == 0x05B and not injected and SB.learn and SB.rec and not SB.buying then
            SB.rec.steps[#SB.rec.steps + 1] = {num(data, 0x08, 4), num(data, 0x0E, 2)}
            SB.rec.last = os.clock()
        end
    end)
    function SB.tick()                                  -- a new slip after the recorded answers: learned
        local r = SB.rec
        if not (SB.learn and r and r.last) or os.clock() - r.last < 0.8 then return end
        local now_have = slips_held()
        for n in pairs(now_have) do
            if not r.before[n] then
                SB.save_mine({slip = n, steps = r.steps})
                local nums, any = SB.known()
                SB.learn, SB.rec = nil, nil
                local msg = ('Learned how to buy Storage Slip %02d (%d answers to the Porter Moogle). Known: %s.%s'):format(n, #r.steps,
                    table.concat(nums, ', '), any and ' Any slip can be bought now.' or ' Buy one more, different slip with learning on and any slip can be bought.')
                windower.add_to_chat(207, '[InvSpacePlus] ' .. msg)
                if SB.learn_to then reply(SB.learn_to, true, msg) end
                return
            end
        end
        if os.clock() - r.last > 15 then r.last = nil end  -- answered, but no slip came (backed out): wait for the next try
    end
    end

    local slip_job = nil
    local function slip_reach(no_wardrobes)             -- every bag the pieces can be brought from, where this character stands
        local here = mh_here()
        local from = {BAG_ID.satchel, BAG_ID.sack, BAG_ID.case}
        for _, bk in ipairs({'safe', 'safe2', 'storage', 'locker'}) do if here[bk] then from[#from + 1] = BAG_ID[bk] end end
        if not no_wardrobes then for _, wd in ipairs(my_wardrobes()) do from[#from + 1] = BAG_ID[wd[1]] end end
        return from
    end
    -- what's on this character's Storage Slips (the slips it has, wherever they are): one message per slip,
    -- 60 ids a part. A bit set in the slip's extdata is a piece on it (Windower's slips library numbers them the same).
    local function slip_bit(ext, bit0) return math.floor((ext:byte(math.floor(bit0 / 8) + 1) or 0) / 2 ^ (bit0 % 8)) % 2 == 1 end
    local function handle_sliplist(to, req)
        local P = slips()
        if not P then return send(to, ('isp slh %s %s %s -'):format(to, me, req)) end
        local scan = P.scan()
        local have = {}
        for n, q in pairs(scan.slips) do have[#have + 1] = n end
        table.sort(have)
        local head = {}
        for _, n in ipairs(have) do
            local bname = 'inventory'
            for bk, id in pairs(BAG_ID) do if id == scan.slips[n][1] then bname = bk end end
            head[#head + 1] = n .. ':' .. bname
        end
        send(to, ('isp slh %s %s %s %s'):format(to, me, req, #head > 0 and table.concat(head, ',') or '-'))
        for _, n in ipairs(have) do
            local ext, items, ids = scan.slips[n][3] or '', P.slips[n].items, {}
            for i = 0, #items - 1 do if items[i + 1] ~= 0 and slip_bit(ext, i) then ids[#ids + 1] = items[i + 1] end end
            local parts = math.max(1, math.ceil(#ids / 60))
            for p2 = 1, parts do
                local chunk = {}
                for i = (p2 - 1) * 60 + 1, math.min(#ids, p2 * 60) do chunk[#chunk + 1] = ids[i] end
                send(to, ('isp slr %s %s %s %d %d %d %d %s'):format(to, me, req, n, #items, p2, parts, #chunk > 0 and table.concat(chunk, ',') or '-'))
            end
        end
    end
    -- ids: the item ids to store. from: the bag ids to bring them from (nil: every bag that can be reached).
    -- The window that asked gets a list of what will be tried (isp sp ... plan), then each piece as it goes on its
    -- slip (ok), what couldn't (no) or went back to its bag (back), and the end; it can ask to stop (isp sx).
    local function handle_slipstore(to, ids, from, label)
        local P = slips()
        if not P then return reply(to, false, 'Storage Slips: porter.lua is missing from the addon folder.') end
        if busy or slip_job then return reply(to, false, 'Still busy with the last request.') end
        if not P.npc() then return reply(to, false, 'No Porter Moogle within 6 yalms of ' .. me .. '.') end
        local set, n, prot = {}, 0, {}
        for _, id in ipairs(ids) do
            if P.at[id] and not set[id] then
                if listed(st.protect, id) then prot[#prot + 1] = id else set[id] = true; n = n + 1 end
            end
        end
        if n == 0 then
            if #prot == 1 then return reply(to, false, item_name(prot[1]) .. ' is protected: it won\'t go on a Storage Slip.') end
            if #prot > 1 then return reply(to, false, ('Those are protected (%d): they won\'t go on a Storage Slip.'):format(#prot)) end
            return reply(to, false, (label and ('Nothing in the ' .. label .. ' goes on a Storage Slip.')) or 'None of those go on a Storage Slip.')
        end
        from = from or slip_reach()
        -- what will be tried: one of each piece that isn't on its slip already, in the inventory or the bags it comes from
        local scan, plan, seen = P.scan(), {}, {}
        for _, b in ipairs({0, unpack(from)}) do
            for _, it in ipairs(windower.ffxi.get_items(b) or {}) do
                if type(it) == 'table' and set[it.id] and it.status == 0 and not seen[it.id] and not P.stored(scan, it.id) then
                    seen[it.id] = true; plan[#plan + 1] = it.id
                end
            end
        end
        if #plan == 0 then return reply(to, false, 'Everything there is on its Storage Slip already.') end
        local parts = math.ceil(#plan / 60)
        for p2 = 1, parts do
            local chunk = {}
            for k2 = (p2 - 1) * 60 + 1, math.min(#plan, p2 * 60) do chunk[#chunk + 1] = plan[k2] end
            send(to, ('isp sp %s %s plan %d %d %s'):format(to, me, p2, parts, table.concat(chunk, ',')))
        end
        busy = true
        local job = {to = to, set = set, plan = plan, came = {}, stored = {}, slip_bag = pv.slip_bag_req}
        pv.slip_bag_req = nil
        local function tell(what, id) send(to, ('isp sp %s %s %s %s'):format(to, me, what, id or '-')) end
        job.tell = tell
        local function note(what, name, all, id) if what == 'store' and id then job.stored[id] = true; tell('ok', id) end end
        P.say = function(t) tell('now', t) end           -- porter.lua tells each step (slip out, trade, slip back)
        job.co = coroutine.create(function()
            -- a slip that's needed and not held: bought first, when it's known how (and there's gil and room)
            -- a full inventory: some things that don't go on a slip are moved out for now (back at the end)
            do
                local want = 8
                if P.space(0) < want then
                    local dest = {BAG_ID.sack, BAG_ID.satchel, BAG_ID.case}
                    for bk, ok in pairs(mh_here()) do if ok and BAG_ID[bk] then dest[#dest + 1] = BAG_ID[bk] end end
                    local inv = windower.ffxi.get_items(0) or {}
                    local slots = {}
                    for s2, it in pairs(inv) do
                        if type(s2) == 'number' and type(it) == 'table' and (it.id or 0) > 0 and it.status == 0
                            and not set[it.id] and not P.slip_no[it.id] then slots[#slots + 1] = s2 end
                    end
                    table.sort(slots, function(a, b2) return a > b2 end)   -- the last ones in the inventory first
                    job.parked = {}
                    for _, s2 in ipairs(slots) do
                        if P.space(0) >= want then break end
                        local to2
                        for _, b in ipairs(dest) do if P.space(b) > 0 then to2 = b; break end end
                        if not to2 then break end
                        local it = windower.ffxi.get_items(0, s2)
                        if it and (it.id or 0) > 0 and it.status == 0 then
                            tell('now', ('Making room: %s to the %s for now'):format(item_name(it.id), (BAG_LABEL[(function() for bk, bid in pairs(BAG_ID) do if bid == to2 then return bk end end end)()] or 'bag'):lower()))
                            windower.ffxi.put_item(to2, s2, it.count or 1)
                            P.wait(function() local x = windower.ffxi.get_items(0, s2); return not x or x.id ~= it.id end, 4)
                            job.parked[#job.parked + 1] = {id = it.id, n = it.count or 1, b = to2}
                            P.step(0.3)
                        end
                    end
                end
            end
            local held = P.scan().slips
            local need = {}
            for _, id in ipairs(plan) do local sn = P.at[id] and P.at[id][1]; if sn and not held[sn] then need[sn] = true end end
            for sn in pairs(need) do
                local steps = SB.recipe(sn)
                local gil = (windower.ffxi.get_items() or {}).gil or 0
                if steps and gil >= 1000 and P.space(0) >= 2 then
                    tell('now', ('Buying Storage Slip %02d (1,000 gil)'):format(sn))
                    local ok = SB.buy(sn, steps, function(secs) P.pause(secs) end, function(c, secs) return P.wait(c, secs) end)
                    if ok then job.bought = (job.bought or 0) + 1 else job.buyfail = sn end
                    P.step(0.5)
                    local to2, tk2 = pv.slip_target(job)
                    if ok and to2 and to2 ~= 0 and P.space(to2) > 0 then   -- straight to where slips go: the room stays for the next one
                        local _, at2 = P.find(P.slips[sn].id, {0}, true)
                        if at2 then
                            tell('now', ('Putting Storage Slip %02d in the %s'):format(sn, (BAG_LABEL[tk2] or tk2):lower()))
                            windower.ffxi.put_item(to2, at2, 1)
                            P.wait(function() return not P.find(P.slips[sn].id, {0}) end, 4)
                            P.step(0.3)
                        end
                    end
                end
            end
            -- rounds until it's all stored: bring over what fits (one slot stays free for a slip), one slip's
            -- pieces after another, trade them in sevens, again with what's left
            local total, last_why, refused, left = 0, {}, {}, 0
            for _ = 1, 40 do
                local scan2, cand, have = P.scan(), {}, {}
                for _, it in ipairs(windower.ffxi.get_items(0) or {}) do if type(it) == 'table' and (it.id or 0) > 0 then have[it.id] = true end end
                for _, b in ipairs(from) do
                    for at, it in ipairs(windower.ffxi.get_items(b) or {}) do
                        if type(it) == 'table' and set[it.id] and it.status == 0 and not refused[it.id] and not have[it.id]
                            and not P.stored(scan2, it.id) then
                            have[it.id] = true
                            cand[#cand + 1] = {b = b, slot = it.slot or at, id = it.id, n = it.count or 1, sn = P.at[it.id][1]}
                        end
                    end
                end
                table.sort(cand, function(a, b2) if a.sn ~= b2.sn then return a.sn < b2.sn end; if a.b ~= b2.b then return a.b < b2.b end; return a.slot < b2.slot end)
                local pulled = 0
                for _, c in ipairs(cand) do
                    if P.space(0) <= 1 then break end
                    tell('now', ('Bringing %s from the %s'):format(item_name(c.id), (BAG_LABEL[(function() for bk, bid in pairs(BAG_ID) do if bid == c.b then return bk end end end)()] or 'bag'):lower()))
                    windower.ffxi.get_item(c.b, c.slot, c.n)
                    P.wait(function()                   -- until its slot in that bag is empty
                        local x = (windower.ffxi.get_items(c.b) or {})[c.slot]
                        return not (type(x) == 'table' and x.id == c.id)
                    end, 4)
                    pulled = pulled + 1
                    job.came[c.id] = c.b
                    P.step(0.3)
                end
                left = #cand - pulled
                local stored, _, why = P.work(set, {}, {wardrobes = false, keep = 0}, note)
                stored = stored or 0
                total, last_why = total + stored, why or {}
                for id in pairs(P.bad or {}) do refused[id] = true end
                if left == 0 or stored == 0 then break end   -- all of it, or nothing more goes (no room)
            end
            job.total, job.why, job.refused, job.left = total, last_why, refused, left
        end)
        slip_job = job
    end
    local function slip_put_back(job)                   -- brought over but not on a slip: back to the bag it came from
        local P = SLIP
        for id, b in pairs(job.came) do
            if not job.stored[id] then
                local _, at, it = P.find(id, {0}, true)
                if at and P.space(b) > 0 then
                    job.tell('now', ('Putting %s back'):format(item_name(id)))
                    windower.ffxi.put_item(b, at, it.count or 1)
                    P.wait(function() return not P.find(id, {0}) end, 4)
                    P.step(0.3)
                    job.tell('back', id)
                end
            end
        end
    end
    local function slip_target(job)                     -- where slips go when a store job ends (the asking window's slip_bag)
        local bk = (job and job.slip_bag) or st.slip_bag or 'sack'
        if bk == 'off' then return nil end
        local b = BAG_ID[bk]
        if not b then return BAG_ID.sack, 'sack' end
        if MH_BAG[bk] and not mh_here()[bk] then return nil end   -- a Mog House bag out of reach: left where they are
        return b, bk
    end
    pv.slip_target = slip_target
    local function slips_to_sack(job)                   -- when it's done: every Storage Slip it can reach goes in the chosen bag
        local P = SLIP
        if not P.slip_no then return end
        local to, tk = slip_target(job)
        if not to then return end
        local label = (BAG_LABEL[tk] or tk):lower()
        local from = {0, BAG_ID.satchel, BAG_ID.sack, BAG_ID.case}
        for bk, ok in pairs(mh_here()) do if ok and BAG_ID[bk] then from[#from + 1] = BAG_ID[bk] end end
        for _, b in ipairs(from) do
            if b ~= to then
                for at, it in ipairs(windower.ffxi.get_items(b) or {}) do
                    local sn = type(it) == 'table' and P.slip_no[it.id or 0]
                    if sn and it.status == 0 then
                        if P.space(to) < 1 then job.sack_full = label; return end
                        job.tell('now', ('Putting Storage Slip %02d in the %s'):format(sn, label))
                        local slot, id = it.slot or at, it.id
                        if b ~= 0 then                   -- through the inventory, the way the game moves it
                            if to ~= 0 and P.space(0) < 1 then job.sack_full = 'inv'; return end
                            windower.ffxi.get_item(b, slot, 1)
                            P.wait(function() return P.find(id, {0}) end, 4)
                            P.step(0.3)
                            local _, a2 = P.find(id, {0}, true)
                            slot = a2
                        end
                        if slot and to ~= 0 then
                            windower.ffxi.put_item(to, slot, 1)
                            P.wait(function() return not P.find(id, {0}) end, 4)
                            P.step(0.3)
                        end
                    end
                end
            end
        end
    end
    local function slip_unpark(job)                     -- what was moved out to make room: back in the inventory
        local P = SLIP
        for _, e in ipairs(job.parked or {}) do
            if P.space(0) < 1 then job.unparked_left = true; return end
            for at, it in pairs(windower.ffxi.get_items(e.b) or {}) do
                if type(at) == 'number' and type(it) == 'table' and it.id == e.id and (it.count or 1) == e.n and it.status == 0 then
                    job.tell('now', ('Putting %s back in the inventory'):format(item_name(e.id)))
                    windower.ffxi.get_item(e.b, at, e.n)
                    P.wait(function() local x = windower.ffxi.get_items(e.b, at); return not x or x.id ~= e.id end, 4)
                    P.step(0.3)
                    break
                end
            end
        end
    end
    -- buy slip n with the learned answers: talk to the Porter Moogle, answer as recorded, wait for the slip
    function SB.buy(n, steps, pause, wait)
        local npc = SB.porter_near()
        if not npc or SB.off then return false end
        local P0 = slips()
        local before = {}
        for k in pairs(P0 and P0.scan().slips or {}) do before[k] = true end
        SB.buying, SB.ev = true, nil
        local function hook(id, data)
            if (id == 0x034 or id == 0x032) and SB.buying and SB.num(data, 0x04, 4) == npc.id then
                local e = {npc = npc.id}
                if id == 0x034 then e.idx, e.zone, e.mid = SB.num(data, 0x28, 2), SB.num(data, 0x2A, 2), SB.num(data, 0x2C, 2)
                else e.idx, e.zone, e.mid = SB.num(data, 0x08, 2), SB.num(data, 0x0A, 2), SB.num(data, 0x0C, 2) end
                SB.ev = e
                return true                             -- kept from the game: no menu on screen while the addon answers
            end
        end
        SB.hook = hook
        packets.inject(packets.new('outgoing', 0x01A, {['Target'] = npc.id, ['Target Index'] = npc.index, ['Category'] = 0, ['Param'] = 0}))
        local got = wait(function() return SB.ev end, 5)
        local ok = false
        if got then
            local e = SB.ev
            for _, sp in ipairs(steps) do
                pause(0.6)
                windower.packets.inject_outgoing(0x05B, SB.le(0, 4) .. SB.le(e.npc, 4) .. SB.le(sp[1], 4) .. SB.le(e.idx, 2) .. SB.le(sp[2], 2) .. SB.le(e.zone, 2) .. SB.le(e.mid, 2))
            end
            ok = wait(function()
                local P = slips()
                return P and P.scan().slips[n] ~= nil
            end, 6) and true or false
            if not ok then                              -- nothing came: end the talk so the character isn't left in it
                windower.packets.inject_outgoing(0x05B, SB.le(0, 4) .. SB.le(e.npc, 4) .. SB.le(0x40000000, 4) .. SB.le(e.idx, 2) .. SB.le(0, 2) .. SB.le(e.zone, 2) .. SB.le(e.mid, 2))
                pause(1)
            end
            if not ok then                              -- another slip came instead: the menu isn't what was learned; no more buying
                local P = slips()
                for k in pairs(P and P.scan().slips or {}) do
                    if not before[k] then
                        SB.off = true
                        windower.add_to_chat(167, ('[InvSpacePlus] Bought Storage Slip %02d instead of %02d: the Porter Moogle\'s menu differs from what was learned. No more slips are bought until you reload.'):format(k, n))
                    end
                end
            end
        end
        SB.buying, SB.hook = false, nil
        return ok
    end
    windower.register_event('incoming chunk', function(id, data) if SB.hook then return SB.hook(id, data) end end)
    function pv.sb_tick() SB.tick() end
    function pv.sb_learn(to)                            -- learning on: buy a slip by hand within 3 minutes
        if not SB.porter_near() then return reply(to, false, 'No Porter Moogle within 6 yalms of ' .. me .. ': stand by one, then turn learning on.') end
        SB.learn, SB.rec, SB.learn_to = {till = os.clock() + 180}, nil, to
        reply(to, true, 'Learning: buy a Storage Slip from the Porter Moogle by hand now (within 3 minutes) and I\'ll remember how.')
    end

    function pv.slip_stop(from)                         -- the Stop button: after the step it's on
        if slip_job and SLIP then SLIP.halt = 'Stopped' .. (from and (' by ' .. from) or '') .. '.' end
    end
    function pv.slip_tick()                             -- each frame while it works
        if busy or slip_job then alert_hush = os.clock() + 3 end   -- (no "full" sound while it moves things: busy covers moves,
        local j = slip_job                                          --  gathers, drops and selling too)
        if not j then return end
        local P = SLIP
        if not j.tidying then
            local ok, e = coroutine.resume(j.co)
            if not ok then                              -- stopped (or a problem): the slip back in its bag first
                j.err = type(e) == 'table' and e.say or tostring(e)
            elseif coroutine.status(j.co) ~= 'dead' then return end
            j.tidying = true                            -- then what came over goes back
            j.co = coroutine.create(function()
                if j.err then pcall(P.tidy) end
                pcall(slip_put_back, j)
                pcall(slips_to_sack, j)
                pcall(slip_unpark, j)
            end)
            return
        end
        local ok = coroutine.resume(j.co)
        if ok and coroutine.status(j.co) ~= 'dead' then return end
        slip_job, busy = nil, false
        P.say = nil
        if j.err then                                   -- stopped mid-trade: what the moogle took anyway is on its slip
            local scan = P.scan()
            for _, id in ipairs(j.plan) do if not j.stored[id] and P.stored(scan, id) then j.stored[id] = true; j.tell('ok', id) end end
        end
        local nums, seen, got = {}, {}, 0
        for id in pairs(j.stored) do
            got = got + 1
            local sn = P.at[id] and P.at[id][1]
            if sn and not seen[sn] then seen[sn] = true; nums[#nums + 1] = sn end
        end
        for _, id in ipairs(j.plan) do if not j.stored[id] then j.tell('no', id) end end
        j.tell('end')
        table.sort(nums)
        for k2, sn in ipairs(nums) do nums[k2] = ('%02d'):format(sn) end
        local text = got > 0 and ('Stored %d on Storage Slip%s %s.'):format(got, #nums > 1 and 's' or '', table.concat(nums, ', '))
            or 'Nothing was stored.'
        local why, more = j.why or {}, {}
        if j.err then more[#more + 1] = j.err:gsub('%.$', '') .. '; what came over went back' end
        if j.unparked_left then more[#more + 1] = 'some things moved out to make room stayed out (the inventory filled up)' end
        if j.sack_full then more[#more + 1] = j.sack_full == 'inv' and 'some slips stayed put (no inventory space to pass them through)' or ('the ' .. j.sack_full .. ' is full, so some slips stayed where they were') end
        if why.worn then more[#more + 1] = why.worn .. ' being worn' end
        local buy = {}
        for sn, w2 in pairs(why.slip or {}) do
            if w2 == 'not found' then buy[#buy + 1] = ('%02d'):format(sn) else more[#more + 1] = ('slip %02d %s'):format(sn, w2) end
        end
        table.sort(buy)
        if #buy > 0 then more[#more + 1] = ('no Storage Slip %s yet: buy %s from the Porter Moogle (1,000 gil each) and run it again%s'):format(
            table.concat(buy, ', '), #buy == 1 and 'it' or 'them', '') end
        if (j.bought or 0) > 0 then more[#more + 1] = ('bought %d slip%s first'):format(j.bought, j.bought > 1 and 's' or '') end
        local rn = {}
        for id in pairs(j.refused or {}) do rn[#rn + 1] = P.name[id] or item_name(id) end
        if #rn > 0 then more[#more + 1] = 'the moogle wouldn\'t take ' .. table.concat(rn, ', ') end
        if (j.left or 0) > 0 then more[#more + 1] = j.left .. ' left: no room in the inventory' end
        if #more > 0 then text = text .. ' (' .. table.concat(more, '; ') .. ')' end
        reply(j.to, got > 0, text)
    end

    do ---------------------------------------------------------- selling to an NPC (asked from the bag window)
    -- As SellNPC (Ivaar) does: the sale goes while that character has a shop window open. With none open, it talks
    -- to the shop NPC itself, as you would: the NPC targeted, else the nearest within 6 yalms. If that NPC opens
    -- a menu instead of a shop, the menu is closed and it says so. Items in the Satchel, Sack or Case come into the
    -- inventory first. In Adoulin it puts on the Alliance Shirt +1 first (if it's there), the old body piece after.
    local function can_sell(id) return not has_flag(id, 'No NPC Sale') end
    local sell_job, shop_at = nil, -999
    local ADOULIN = {[256] = true, [257] = true}
    windower.register_event('incoming chunk', function(id, data)
        if id == 0x03C then shop_at = os.clock(); if sell_job then sell_job.shop = true end; pv.menu_learn()
            -- a shop you opened (not one the addon opened for a sale of its own): the sell list goes, once all of it has come in
            pv.list_due = st and st.sell_open and not demo and not sell_job and not busy and not slip_job and not pv.inline_open and not (pv.shop_closing and pv.shop_closing())
                and os.clock() + 1 or nil
        elseif (id == 0x032 or id == 0x034) and pv.menu_wait and data:byte(5) + data:byte(6) * 256 + data:byte(7) * 65536 + data:byte(8) * 16777216 == pv.menu_wait.npc then
            pv.menu_wait.event = {id = id, data = data}
            return true                                 -- (answered by the addon: no menu on screen)
        elseif id == 0x00B and sell_job then sell_job.halt = 'You zoned.'
        elseif (id == 0x032 or id == 0x034) and sell_job and sell_job.talked and not sell_job.shop then
            sell_job.event = {id = id, data = data}     -- a menu, not a shop: closed again below
        end
    end)
    local function le(v, n) local t = {}; for i = 1, n do t[i] = string.char(v % 256); v = math.floor(v / 256) end; return table.concat(t) end
    local function num(sd, at, n) local v = 0; for i = n, 1, -1 do v = v * 256 + (sd:byte(at + i) or 0) end; return v end
    -- Some NPCs open a menu first and their shop from it. The Curio Vendor Moogle asks for a kind of goods (1: medicine);
    -- any of them opens the same shop window to sell in. For other NPCs the answers you give by hand are remembered: open
    -- the shop once yourself (nothing bought on the way: the gil has to be the same), and it can be sold to from then on.
    local MENUS = {['Curio Vendor Moogle'] = '1,0'}
    function pv.menu_steps(name)
        local v = name and (st.shop_menus[name] or MENUS[name])
        if not v then return nil end
        local o = {}
        for a, b in v:gmatch('(%d+),(%d+)') do o[#o + 1] = {tonumber(a), tonumber(b)} end
        return #o > 0 and o or nil
    end
    local seen_menu = nil
    local function gil_now() return (windower.ffxi.get_items() or {}).gil end
    windower.register_event('incoming chunk', function(id, data)
        if (id == 0x032 or id == 0x034) and not sell_job and not pv.menu_wait then
            local m = windower.ffxi.get_mob_by_id and windower.ffxi.get_mob_by_id(num(data, 0x04, 4))
            seen_menu = m and m.name and {name = m.name, npc = m.id, steps = {}, gil = gil_now(), at = os.clock()} or nil
        elseif id == 0x00B then seen_menu = nil end
    end)
    windower.register_event('outgoing chunk', function(id, data, modified, injected)
        if id ~= 0x05B or not seen_menu then return end
        if injected or num(data, 0x04, 4) ~= seen_menu.npc then seen_menu = nil; return end
        seen_menu.steps[#seen_menu.steps + 1] = num(data, 0x08, 4) .. ',' .. num(data, 0x0E, 2)
        seen_menu.at = os.clock()
    end)
    function pv.menu_learn()                            -- a shop opened: from a menu you answered?
        local m = seen_menu
        seen_menu = nil
        if not m or #m.steps == 0 or #m.steps > 4 or os.clock() - m.at > 5 or m.gil ~= gil_now() then return end
        local v = table.concat(m.steps, ';')
        if (st.shop_menus[m.name] or MENUS[m.name]) == v then return end
        st.shop_menus[m.name] = v
        save()
        msg(('Learned how %s opens its shop: it can be sold to from the bag window now.'):format(m.name))
        windower.send_ipc_message(('isp smenu %s %s'):format(m.name:gsub(' ', '_'), v))
    end
    function pv.menu_ipc(m)                             -- learned by another character
        local name, v = m:match('^isp smenu (%S+) ([%d,;]+)$')
        if not name then return false end
        name = name:gsub('_', ' ')
        if st and st.shop_menus[name] ~= v then st.shop_menus[name] = v; save() end
        return true
    end
    local function answer(e, opt, mode)
        local d, idx, zone, mid = e.data, nil, nil, nil
        if e.id == 0x034 then idx, zone, mid = num(d, 0x28, 2), num(d, 0x2A, 2), num(d, 0x2C, 2)
        else idx, zone, mid = num(d, 0x08, 2), num(d, 0x0A, 2), num(d, 0x0C, 2) end
        windower.packets.inject_outgoing(0x05B, le(0, 4) .. le(num(d, 0x04, 4), 4) .. le(opt, 4) .. le(idx, 2) .. le(mode, 2) .. le(zone, 2) .. le(mid, 2))
    end
    -- talks to the NPC; true once its shop is open, through its menu where the answers are known (nil: they aren't).
    -- Otherwise false and what happened. waitf(job, cond, secs) is the job's own waiting.
    function pv.menu_drop()                             -- done with it; a talk left open is ended, so the character isn't stuck in it
        local w2 = pv.menu_wait
        pv.menu_wait = nil
        if w2 and w2.event and not w2.open then answer(w2.event, 0x40000000, 0) end
    end
    function pv.still(job, waitf)                       -- until this character has stood still for a moment (5 seconds at most)
        local x, y, since = nil, nil, os.clock()
        waitf(job, function()
            local pl = windower.ffxi.get_player()
            local m = pl and pl.index and windower.ffxi.get_mob_by_index(pl.index)
            if not m or not m.x then return true end
            if not x or math.abs(m.x - x) + math.abs(m.y - y) > 0.05 then x, y, since = m.x, m.y, os.clock() end
            return os.clock() - since >= 0.4
        end, 5)
    end
    function pv.talk_shop(job, npc, waitf, opened)
        local steps = pv.menu_steps(npc.name)
        local mw = steps and {npc = npc.id, till = os.clock() + 32 + #steps} or nil
        pv.menu_wait = mw
        -- an NPC ignores someone who's still walking, and now and then a talk goes unanswered: so it stands still first, and
        -- asks up to 3 times
        local t0 = os.clock()
        local function heard() return opened() or mw and mw.event or job.event or seen_menu and seen_menu.npc == npc.id and seen_menu.at >= t0 end
        for try = 1, 3 do
            pv.still(job, waitf)
            local now = windower.ffxi.get_mob_by_index(npc.index)
            if now and now.id == npc.id and now.distance and now.distance > 36 then pv.menu_drop(); return false, 'is more than 6 yalms away now' end
            packets.inject(packets.new('outgoing', 0x01A, {['Target'] = npc.id, ['Target Index'] = npc.index, ['Category'] = 0, ['Param'] = 0}))
            if waitf(job, heard, 5) then break end
        end
        if not heard() then pv.menu_drop(); return false, 'didn\'t answer, asked 3 times. If it is a shop\'s NPC, try again' end
        if not steps then return nil end
        if mw.event and not opened() then
            for _, sp in ipairs(steps) do
                waitf(job, function() return false end, 0.6)
                answer(mw.event, sp[1], sp[2])
            end
            waitf(job, opened, 4)
        end
        mw.open = opened() and true or false
        pv.menu_drop()
        if mw.open then return true end
        return false, mw.event and 'didn\'t open its shop from its menu. Open the shop by hand once and I\'ll remember how' or 'didn\'t answer'
    end
    local function shop_npc()                           -- the NPC targeted, else the nearest one within 6 yalms
        local t = windower.ffxi.get_mob_by_target('t')
        if t and t.is_npc and t.spawn_type ~= 16 and t.valid_target ~= false and t.distance and math.sqrt(t.distance) <= 6 then return t end
        local best, bd = nil, 36
        for idx in pairs(windower.ffxi.get_mob_list() or {}) do
            local m = windower.ffxi.get_mob_by_index(idx)
            if m and m.is_npc and m.valid_target ~= false and m.distance and m.distance < bd and m.spawn_type ~= 16 and (m.hpp or 100) > 0 then   -- (16: monsters)
                best, bd = m, m.distance
            end
        end
        if not best then                                -- (a zone whose list of names lacks them, as the Mog Garden's may)
            for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
                if m.is_npc and (m.index or 0x400) < 0x400 and m.valid_target ~= false and m.distance and m.distance < bd and m.spawn_type ~= 16 and (m.hpp or 100) > 0
                    and not (pv.no_shop and pv.no_shop[m.name]) then best, bd = m, m.distance end
            end
        end
        return best
    end
    local function cwait(job, cond, secs)               -- inside the job: until cond() or the time is up
        local till = os.clock() + secs
        while true do
            if job.halt then raise({say = job.halt}, 0) end
            local v = cond()
            if v then return v end
            if os.clock() > till then return nil end
            coroutine.yield()
        end
    end
    local function cpause(job, secs) cwait(job, function() return false end, secs) end
    local function handle_sell(to, spec)
        if busy or slip_job or sell_job then return reply(to, false, 'Still busy with the last request.') end
        local list, seen, prot = {}, {}, {}
        for bk, slot, id, n in spec:gmatch('(%w+):(%d+):(%d+):(%d+)') do
            slot, id = tonumber(slot), tonumber(id)
            local key = bk .. ':' .. slot
            local it = BAG_ID[bk] and windower.ffxi.get_items(BAG_ID[bk], slot)
            if not seen[key] and it and it.id == id and it.status == 0 and can_sell(id) then
                seen[key] = true
                if listed(st.protect, id) then prot[#prot + 1] = id
                else list[#list + 1] = {b = BAG_ID[bk], slot = slot, id = id, n = it.count or 1, ext = it.extdata} end
            end
        end
        if #list == 0 then
            if #prot == 1 then return reply(to, false, item_name(prot[1]) .. ' is protected: it won\'t be sold.') end
            if #prot > 1 then return reply(to, false, ('Those are protected (%d): they won\'t be sold.'):format(#prot)) end
            return reply(to, false, 'None of those can be sold to an NPC.')
        end
        do                                              -- the inventory's own first: that makes room for what comes from the other bags
            local first, rest = {}, {}
            for _, e in ipairs(list) do if e.b == 0 then first[#first + 1] = e else rest[#rest + 1] = e end end
            for _, e in ipairs(rest) do first[#first + 1] = e end
            list = first
        end
        local ids = {}
        for _, e in ipairs(list) do ids[#ids + 1] = e.id end
        local parts = math.ceil(#ids / 60)
        for p2 = 1, parts do
            local chunk = {}
            for k2 = (p2 - 1) * 60 + 1, math.min(#ids, p2 * 60) do chunk[#chunk + 1] = ids[k2] end
            send(to, ('isp sp %s %s plan %d %d %s sell'):format(to, me, p2, parts, table.concat(chunk, ',')))
        end
        busy = true
        local job = {to = to, list = list, sold = {}, shop = os.clock() - shop_at < 20, gil = 0}
        local function tell(what, id) send(to, ('isp sp %s %s %s %s'):format(to, me, what, id or '-')) end
        job.tell = tell
        job.co = coroutine.create(function()
            local info = windower.ffxi.get_info() or {}
            if ADOULIN[info.zone] then                  -- the Alliance Shirt +1 on for the sale, the old body piece back after
                local eq = (windower.ffxi.get_items() or {}).equipment or {}
                local cur = eq.body and eq.body > 0 and windower.ffxi.get_items(eq.body_bag or 0, eq.body)
                job.body = cur and cur.id and item(cur.id) and item(cur.id).en
                if job.body ~= 'Alliance Shirt +1' then
                    tell('now', 'Putting on the Alliance Shirt +1')
                    windower.send_command('input /equip body "Alliance Shirt +1"')
                    cpause(job, 1.2)
                else job.body = nil end
            end
            if not job.shop then                        -- no shop open: talk to the shop's NPC
                local npc = shop_npc()
                if not npc then raise({say = 'No NPC within 6 yalms of ' .. me .. ' (target the shop\'s NPC and try again).'}, 0) end
                job.talked = true
                tell('now', 'Talking to ' .. (npc.name or 'the NPC'))
                local via, what = pv.talk_shop(job, npc, cwait, function() return job.shop end)
                if via == false then raise({say = npc.name .. ' ' .. what .. '.'}, 0) end
                local got = via or cwait(job, function() return job.shop or job.event end, 5)
                if job.event and not job.shop then      -- a menu instead: closed, as Escape would
                    local e, d = job.event, job.event.data
                    local npcid = num(d, 0x04, 4)
                    local idx, zone, mid
                    if e.id == 0x034 then idx, zone, mid = num(d, 0x28, 2), num(d, 0x2A, 2), num(d, 0x2C, 2)
                    else idx, zone, mid = num(d, 0x08, 2), num(d, 0x0A, 2), num(d, 0x0C, 2) end
                    windower.packets.inject_outgoing(0x05B, le(0, 4) .. le(npcid, 4) .. le(0x40000000, 4) .. le(idx, 2) .. le(0, 2) .. le(zone, 2) .. le(mid, 2))
                    raise({say = (npc.name or 'That NPC') .. ' opened a menu, not a shop (menu closed). If it has a shop behind that menu, open it by hand once and I\'ll remember how; or target another shop\'s NPC.'}, 0)
                end
                if not got then raise({say = (npc.name or 'That NPC') .. ' didn\'t open a shop. Target a shop\'s NPC and try again.'}, 0) end
            end
            cpause(job, 0.5)
            -- where it is now: its slot, or if the game sorted the bag meanwhile the slot it went to (the same item exactly:
            -- same count and same augments)
            local function find(bag, e)
                local function same(it) return type(it) == 'table' and it.id == e.id and it.status == 0 and (it.count or 1) == e.n and it.extdata == e.ext end
                if bag == e.b and same(windower.ffxi.get_items(bag, e.slot)) then return e.slot end
                for s2, it in ipairs(windower.ffxi.get_items(bag) or {}) do if same(it) then return s2 end end
            end
            local NOROOM, GONE, REFUSED = 'no room in the inventory', 'not there any more', 'the shop didn\'t take them'
            local function one(e)                       -- nil: sold; else why not
                local slot = find(e.b, e)
                if not slot then return GONE end
                if e.b ~= 0 then                        -- into the inventory first
                    local inv = windower.ffxi.get_bag_info(0)
                    if not inv or inv.max - inv.count < 1 then return NOROOM end
                    tell('now', ('Bringing %s into the inventory'):format(item_name(e.id)))
                    windower.ffxi.get_item(e.b, slot, e.n)
                    slot = cwait(job, function() return find(0, e) end, 4)
                    if not slot then return NOROOM end
                    e.b, e.slot = 0, slot               -- (it's in the inventory from here on)
                    cpause(job, 0.25)
                    slot = find(0, e)
                    if not slot then return GONE end
                end
                tell('now', ('Selling %s%s'):format(item_name(e.id), e.n > 1 and (' x' .. e.n) or ''))
                windower.packets.inject_outgoing(0x084, string.char(0x84, 0x06, 0, 0, e.n % 256, math.floor(e.n / 256) % 256, 0, 0,
                    e.id % 256, math.floor(e.id / 256) % 256, slot, 0))
                windower.packets.inject_outgoing(0x085, string.char(0x85, 0x04, 0, 0, 1, 0, 0, 0))
                local gone = cwait(job, function()
                    local x = windower.ffxi.get_items(0, slot)
                    return not x or x.id ~= e.id or (x.count or 1) ~= e.n or x.extdata ~= e.ext
                end, 3)
                if not gone then return REFUSED end
                job.sold[#job.sold + 1] = true; e.gone = true
                job.gil = job.gil + (sell_price(e.id) or 0) * e.n
                tell('ok', e.id)
                cpause(job, 0.1)
            end
            local todo = job.list
            for try = 1, 2 do                           -- what didn't go is tried once more at the end
                local left, row = {}, 0
                job.left = left
                for k, e in ipairs(todo) do
                    if job.skip and job.skip[e.id] then e.why = nil
                    elseif row >= 4 then left[#left + 1] = e; e.why = REFUSED      -- four in a row refused: no use going through all the rest
                    else
                        job.doing = {todo, k}
                        e.why = one(e)
                        if e.why then left[#left + 1] = e end
                        row = e.why == REFUSED and row + 1 or 0
                    end
                end
                job.doing = nil
                if #left == 0 then break end
                todo = left
                if try == 1 then cpause(job, 1.5) end
            end
        end)
        sell_job = job
    end
    function pv.sell_tick()
        if pv.list_due and os.clock() >= pv.list_due then
            pv.list_due = nil
            if st.sell_open and not sell_job and not busy and not slip_job and not (pv.shop_closing and pv.shop_closing()) and os.clock() - shop_at < 5 then
                pv.handle_sellist(me, true)
            end
        end
        if pv.menu_wait and os.clock() > pv.menu_wait.till then pv.menu_drop() end      -- (a job that ended in the middle of the talk)
        local j = sell_job
        if not j then return end
        local ok, e = coroutine.resume(j.co)
        if ok and coroutine.status(j.co) ~= 'dead' then return end
        if not ok then j.err = type(e) == 'table' and e.say or tostring(e) end
        if pv.menu_wait then if j.halt == 'You zoned.' then pv.menu_wait = nil else pv.menu_drop() end end
        if j.shop and not j.keep then                   -- the shop it opened is closed, with Escape as you would by hand (keep: one you opened stays)
            coroutine.schedule(function()
                local function key(k)
                    windower.send_command('setkey ' .. k .. ' down'); coroutine.sleep(0.07)
                    windower.send_command('setkey ' .. k .. ' up'); coroutine.sleep(0.08)
                end
                local reader = HV and HV.mem and HV.mem.name
                if reader then                          -- until no menu is open (the shop, then the NPC's own menu)
                    for _ = 1, 6 do
                        local ok2, n = pcall(reader)
                        if not ok2 or (n or '') == '' then break end
                        key('escape'); coroutine.sleep(0.3)
                    end
                else
                    key('escape'); coroutine.sleep(0.4); key('escape')
                end
            end, 0.5)
        end
        if j.body then windower.send_command(('input /equip body "%s"'):format(j.body)) end
        sell_job, busy = nil, false
        local n = 0
        for _ in pairs(j.sold) do n = n + 1 end
        local why, total = {}, #j.list
        local function no(e) why[e.why] = (why[e.why] or 0) + 1; j.tell('no', e.id) end
        if j.doing then                                 -- it ended in the middle: this one and the ones after it too
            for k = j.doing[2], #j.doing[1] do local e = j.doing[1][k]; if not e.gone and not (j.skip and j.skip[e.id]) then e.why = 'not tried'; no(e) end end
        elseif not j.left then for _, e in ipairs(j.list) do j.tell('no', e.id) end end
        for _, e in ipairs(j.left or {}) do if e.why and e.why ~= 'not tried' then no(e) end end
        j.tell('end')
        local t = {}
        for w2, c in pairs(why) do t[#t + 1] = c .. ' ' .. w2 end
        table.sort(t)
        local not_sold = #t > 0 and ('  Not sold: ' .. table.concat(t, ', ') .. '.') or ''
        local err = j.err and (' ' .. j.err) or ''
        reply(j.to, n > 0, n > 0 and ('Sold %d%s to the NPC (~%sg).%s%s'):format(n, n < total and (' of ' .. total) or '', comma(j.gil), err, not_sold)
            or ('Nothing was sold.' .. err .. not_sold))
    end
    function pv.job_drop(id)                            -- the viewer took it off the list: left alone
        if slip_job and slip_job.set then slip_job.set[id] = nil; slip_job.off = slip_job.off or {}; slip_job.off[id] = true end
        if sell_job then sell_job.skip = sell_job.skip or {}; sell_job.skip[id] = true end
    end
    function pv.sell_stop(from) if sell_job then sell_job.halt = 'Stopped' .. (from and (' by ' .. from) or '') .. '.' end end
    pv.handle_sell = handle_sell
    pv.shop_npc, pv.can_sell = shop_npc, can_sell
    -- Sell Here: everything on the sell list this character can reach (inventory, satchel, sack, case, and the
    -- Mog House bags where they're open; never protected things) goes to the shop NPC it's standing by
    function pv.sell_how()
        return st.sell_open and 'Sold when you open a shop.' or 'By a shop NPC, Sell Here (bottom right of a bag page) sells the list.'
    end
    function pv.sell_open_text()
        return st.sell_open and 'On: open any shop and your sell list is sold there (never protected items). The shop stays open.'
            or 'Off: the sell list goes when you click Sell Here, or as things come out of coffers.'
    end
    function pv.handle_sellist(to, by_shop)             -- by_shop: you opened a shop with that switch on
        local spec = {}
        local bags = {'inventory', 'satchel', 'sack', 'case'}
        for bk, ok in pairs(mh_here()) do if ok and BAG_ID[bk] then bags[#bags + 1] = bk end end
        for _, bk in ipairs(bags) do
            for s2, it in ipairs(windower.ffxi.get_items(BAG_ID[bk]) or {}) do
                if type(it) == 'table' and (it.id or 0) > 0 and it.status == 0 and listed(st.sell, it.id) and not listed(st.protect, it.id) and can_sell(it.id) then
                    spec[#spec + 1] = ('%s:%d:%d:%d'):format(bk, it.slot or s2, it.id, it.count or 1)
                end
            end
        end
        if #spec == 0 then return not by_shop and reply(to, false, me .. ' has nothing from the sell list to sell.') or nil end
        handle_sell(to, table.concat(spec, ','))
        if by_shop and sell_job then sell_job.keep = true end
    end
    function pv.sellhere_text()                         -- Sell Here (N, ~gil): the sell-list items in this bag
        if not (U and U.sellhere) then return end
        local sn, sval = 0, 0
        for _, it in ipairs(w.items or {}) do
            if listed(st.sell, it.id) and not listed(st.protect, it.id) then sn = sn + 1; sval = sval + (sell_price(it.id) or 0) * (it.count or 1) end
        end
        U.sellhere:text(cs({90, 150, 255}) .. ('Sell Here (%d%s)'):format(sn, sval > 0 and (', ~' .. comma(sval) .. 'g') or '') .. '\\cr')
    end
    function pv.ask_sellist()
        if demo then set_status(true, 'Demo: nothing is sold.'); return pv.decorate() end
        if w.target == me and not shop_npc() then
            set_status(true, 'Stand by a shop NPC first (none within 6 yalms).'); return pv.decorate()
        end
        if pv.ui_sound then pv.ui_sound(true) end
        set_status(true, ('Asking %s to sell everything on the sell list...'):format(shown_name(w.target)))
        send(w.target, ('isp sellist %s %s'):format(w.target, me))
        pv.decorate()
    end
    -- Crystals and clusters to the Ephemeral Moogle (by the craft guilds, and in the Mog Garden once it's invited). It keeps up to
    -- 5,000 of each element, a cluster counting as 12. One element for each trade, up to 8 places of it. The trade opens the
    -- moogle's own few words on that character's screen: Enter is pressed for them, only while they're up.
    do
    local ELEMENT = {'Fire', 'Ice', 'Wind', 'Earth', 'Lightning', 'Water', 'Light', 'Dark'}
    local MOST = 5000
    local cry_job
    function pv.crystal(id)                             -- its element (1-8) and how many crystals it counts as; nil: not one it takes
        if id >= 4096 and id <= 4111 then return (id - 4096) % 8 + 1, id >= 4104 and 12 or 1 end
    end
    function pv.element(e) return ELEMENT[e] end
    function pv.eph_npc()                               -- the moogle, within 6 yalms; else nil and how far away it is, if it's in sight
        local best
        local function look(m)                          -- by the name it has now: the zone's own list of names can lack it (Mog Garden)
            if type(m) == 'table' and m.distance and (m.index or 0) < 0x400 and m.valid_target ~= false and tostring(m.name or ''):lower():find('ephemeral moogle', 1, true)
                and (not best or m.distance < best.distance) then best = m end
        end
        look(windower.ffxi.get_mob_by_target('t'))
        for _, m in pairs(windower.ffxi.get_mob_array() or {}) do look(m) end
        if not best then for idx, name in pairs(windower.ffxi.get_mob_list() or {}) do if name == 'Ephemeral Moogle' then look(windower.ffxi.get_mob_by_index(idx)) end end end
        if best and best.distance <= 36 then return best end
        return nil, best and math.sqrt(best.distance) or nil
    end
    local function far_note()                           -- why it can't be used now
        local _, d = pv.eph_npc()
        return cs(GREY) .. 'Store With The Ephemeral Moogle (' .. (d and ('%.1f Yalms Away, Needs 6'):format(d) or 'None Nearby') .. ')' .. '\\cr'
    end
    windower.register_event('incoming chunk', function(id)
        if id == 0x113 then pv.cur_t = os.clock() elseif id == 0x00B and cry_job then cry_job.halt = 'You zoned.' end
    end)
    local function stacks(want, bags)                   -- what's there of them: {b, slot, id, n, e, v}, clusters first
        local l = {}
        for _, bg in ipairs(bags) do
            for s2, it in ipairs(windower.ffxi.get_items(bg) or {}) do
                if type(it) == 'table' and (it.id or 0) > 0 and it.status == 0 and want(it.id) and not listed(st.protect, it.id) then
                    local e, v = pv.crystal(it.id)
                    l[#l + 1] = {b = bg, slot = it.slot or s2, id = it.id, n = it.count or 1, e = e, v = v}
                end
            end
        end
        table.sort(l, function(x, y) if x.v ~= y.v then return x.v > y.v elseif x.b ~= y.b then return x.b < y.b end return x.slot < y.slot end)
        return l
    end
    -- what: 'all', or the item ids; quiet: only its answer at the end (asked of every character at once)
    function pv.handle_crystal(to, what, quiet)
        if busy or slip_job then return reply(to, false, 'Still busy with the last request.') end
        local bags = {0, BAG_ID.satchel, BAG_ID.sack, BAG_ID.case}
        for bk, ok in pairs(mh_here()) do if ok and BAG_ID[bk] then bags[#bags + 1] = BAG_ID[bk] end end
        local ids = {}
        for id in what:gmatch('%d+') do ids[tonumber(id)] = true end
        local function want(id) return pv.crystal(id) and (what == 'all' or ids[id]) end
        local list = stacks(want, bags)
        if #list == 0 then return reply(to, false, 'No crystals or clusters to store (protected ones stay).') end
        if not pv.eph_npc() then return reply(to, false, 'No Ephemeral Moogle within 6 yalms of ' .. me .. '.') end
        local function tell(w2, id) if not quiet then send(to, ('isp sp %s %s %s %s'):format(to, me, w2, id or '-')) end end
        if not quiet then
            for p2 = 1, math.ceil(#list / 60) do
                local c = {}
                for k = (p2 - 1) * 60 + 1, math.min(#list, p2 * 60) do c[#c + 1] = list[k].id end
                send(to, ('isp sp %s %s plan %d %d %s crystal'):format(to, me, p2, math.ceil(#list / 60), table.concat(c, ',')))
            end
        end
        busy = true
        local job = {to = to, tell = tell, plan = list, gave = {}, full = {}, no = {}}
        job.co = coroutine.create(function()
            local t0 = os.clock()                       -- what it has already: the game's currency list
            request_currencies(true, true)
            tell('now', 'Asking how many are stored')
            cwait(job, function() return (pv.cur_t or -1) >= t0 end, 3)
            cpause(job, 0.1)
            local room = {}
            for e, n in ipairs(ELEMENT) do room[e] = math.max(0, MOST - (cur_values[n .. ' Crystals'] or 0)) end
            local function fits(e, r) return math.min(e.n, math.floor(r[e.e] / e.v)) end
            local refused, no_go = 0, 0
            for _ = 1, 100 do
                local r = {unpack(room)}
                local batch, more, one = {}, {}, nil      -- (one: the element of this trade, as the older trading addons do)
                local l = stacks(want, bags)
                for _, e in ipairs(l) do if not one and e.b == 0 and fits(e, r) > 0 then one = e.e end end      -- (what's in the inventory first: it needs no room there)
                for _, e in ipairs(l) do
                    local n = fits(e, r)
                    if n < 1 then if not table.concat(job.no, ' '):find(ELEMENT[e.e], 1, true) then job.full[e.e] = true end
                    elseif #batch + #more < 8 and (not one or one == e.e) then
                        one = e.e
                        r[e.e] = r[e.e] - n * e.v
                        e.give = n
                        if e.b == 0 then batch[#batch + 1] = e else more[#more + 1] = e end
                    end
                end
                if #batch + #more == 0 then break end
                if #more > 0 then                       -- from the other bags: into the inventory first, as many as there's room for
                    local bi = windower.ffxi.get_bag_info(0) or {}
                    local free = (bi.max or 0) - (bi.count or 0)
                    if free < 1 and #batch == 0 then raise({say = 'The inventory is full: nothing can come out of the other bags.'}, 0) end
                    local function inv() local n = 0; for _, e in ipairs(stacks(want, {0})) do n = n + e.n end return n end
                    local was, coming = inv(), 0
                    if free > 0 then tell('now', 'Bringing crystals into the inventory') end
                    for k = 1, math.min(free, #more) do
                        packets.inject(packets.new('outgoing', 0x029, {['Count'] = more[k].give, ['Bag'] = more[k].b, ['Target Bag'] = 0, ['Current Index'] = more[k].slot, ['Target Index'] = 0x52}))
                        coming = coming + more[k].give
                    end
                    if coming > 0 then
                        if not cwait(job, function() return inv() >= was + coming end, 5) and inv() == was and #batch == 0 then raise({say = 'The crystals didn\'t come out of the other bags.'}, 0) end
                        r, batch = {unpack(room)}, {}
                        for _, e in ipairs(stacks(want, {0})) do
                            local n = fits(e, r)
                            if n > 0 and #batch < 8 and e.e == one then r[e.e] = r[e.e] - n * e.v; e.give = n; batch[#batch + 1] = e end
                        end
                    end
                end
                if #batch == 0 then break end
                local function left()                   -- what of this trade is still in its places
                    local gone = 0
                    for _, e in ipairs(batch) do
                        local it = windower.ffxi.get_items(0, e.slot)
                        e.gone = e.n - (type(it) == 'table' and it.id == e.id and math.min(e.n, it.count or 1) or 0)
                        gone = gone + e.gone
                    end
                    return gone
                end
                local function talking() return (windower.ffxi.get_player() or {}).status == 4 end
                pv.still(job, cwait)
                local npc = pv.eph_npc()
                if not npc then raise({say = 'The Ephemeral Moogle is too far away.'}, 0) end
                tell('now', 'Trading ' .. #batch .. (#batch == 1 and ' stack' or ' stacks') .. ' to the Ephemeral Moogle')
                local pk = le(0, 4) .. le(npc.id, 4)
                for i = 1, 9 do pk = pk .. le(batch[i] and batch[i].give or 0, 4) end
                pk = pk .. le(0, 4)
                for i = 1, 9 do pk = pk .. le(batch[i] and batch[i].slot or 0, 1) end
                pk = pk .. le(0, 1) .. le(npc.index, 2) .. le(#batch, 4)
                windower.packets.inject_outgoing(0x036, pk)
                cwait(job, function() return talking() or left() > 0 end, 5)
                local presses, next_at = 0, os.clock() + 0.8
                cwait(job, function()                   -- its few words: Enter for each, only while they're up
                    if not talking() then return true end
                    if os.clock() >= next_at and presses < 14 then
                        presses, next_at = presses + 1, os.clock() + 0.7
                        windower.send_command('setkey enter down')
                        coroutine.schedule(function() windower.send_command('setkey enter up') end, 0.08)
                    end
                end, 14)
                if talking() then raise({say = 'The moogle is still talking on ' .. me .. '\'s screen: press Enter there, then try again.'}, 0) end
                cwait(job, function() return left() > 0 end, 2)
                cpause(job, 0.4)
                if left() == 0 then
                    refused = refused + 1
                    if refused >= 2 then                -- not this element (full, most likely): the others still go; two elements in a row and nothing stored: stop
                        no_go = no_go + 1
                        job.no[#job.no + 1] = ELEMENT[one]
                        if no_go >= 2 and not next(job.gave) then raise({say = 'The Ephemeral Moogle didn\'t take them.'}, 0) end
                        room[one], refused = 0, 0
                    end
                    cpause(job, 1)
                else
                    refused = 0
                    for _, e in ipairs(batch) do
                        if e.gone > 0 then
                            job.gave[e.e] = (job.gave[e.e] or 0) + e.gone * e.v
                            room[e.e] = math.max(0, room[e.e] - e.gone * e.v)
                            if e.gone >= e.n then tell('ok', e.id) end
                        end
                        if e.gone < e.give then room[e.e] = 0; job.full[e.e] = true end      -- (it gave some back: that element is full)
                    end
                end
            end
        end)
        cry_job = job
    end
    function pv.cry_stop(from) if cry_job then cry_job.halt = 'Stopped' .. (from and (' by ' .. from) or '') .. '.' end end
    function pv.cry_tick()
        local j = cry_job
        if not j then return end
        local ok, e = coroutine.resume(j.co)
        if ok and coroutine.status(j.co) ~= 'dead' then return end
        cry_job, busy = nil, false
        local err = not ok and (type(e) == 'table' and e.say or tostring(e)) or nil
        for _, x in ipairs(j.plan) do j.tell('no', x.id) end      -- (only lines still open take it)
        j.tell('end')
        local t, f, n = {}, {}, 0
        for k, nm in ipairs(ELEMENT) do
            if j.gave[k] then t[#t + 1] = nm .. ' ' .. comma(j.gave[k]); n = n + j.gave[k]; if cur_values[nm .. ' Crystals'] then cur_values[nm .. ' Crystals'] = math.min(MOST, cur_values[nm .. ' Crystals'] + j.gave[k]) end end
            if j.full[k] then f[#f + 1] = nm end
        end
        reply(j.to, n > 0, (n > 0 and ('Stored %s crystals with the Ephemeral Moogle: %s.'):format(comma(n), table.concat(t, ', ')) or 'Nothing was stored.')
            .. (#f > 0 and ('  Full (5,000): %s.'):format(table.concat(f, ', ')) or '') .. (#j.no > 0 and ('  Not taken (full?): %s.'):format(table.concat(j.no, ', ')) or '') .. (err and ('  ' .. err) or ''))
    end
    -- the lines in the right-click lists
    function pv.ask_crystal(what, everyone)
        if demo then set_status(true, 'Demo: nothing is stored.'); return pv.decorate() end
        if pv.ui_sound then pv.ui_sound(true) end
        if everyone then
            set_status(true, 'Asking every character to store their crystals...')
            local m = ('isp cry * %s %s q'):format(me, what)
            windower.send_ipc_message(m); pv.ipc(m)
        else
            set_status(true, ('Asking %s to store crystals with the Ephemeral Moogle...'):format(shown_name(w.target)))
            if what:find(',') then w.marked, w.marked_last = nil, nil end
            send(w.target, ('isp cry %s %s %s'):format(w.target, me, what))
        end
        pv.decorate()
    end
    local function near() return demo or w.target ~= me or pv.eph_npc() end      -- (another character's window looks for itself)
    function pv.crystal_entries(it)                     -- for one item: nil when it isn't one
        local e = pv.crystal(it.id)
        if not e then return nil end
        if listed(st.protect, it.id) then return {{text = cs(GREY) .. 'Store With The Ephemeral Moogle (Protected)' .. '\\cr', note = true}} end
        if not near() then return {{text = far_note(), note = true}} end
        local others = false
        for n in pairs(peers) do if n ~= me then others = true end end
        return {{text = ('Ephemeral Moogle: Store All %s Crystals And Clusters'):format(ELEMENT[e]), act = function() pv.ask_crystal((4095 + e) .. ',' .. (4103 + e)) end},
            {text = 'Ephemeral Moogle: Store All Crystals And Clusters', act = function() pv.ask_crystal('all') end},
            others and {text = 'Ephemeral Moogle: Store All, On Every Character', act = function() pv.ask_crystal('all', true) end} or nil}
    end
    function pv.crystal_marked(m)                       -- for the marked ones: false when there are none
        local ids, seen, n = {}, {}, 0
        for _, x in pairs(m or {}) do if pv.crystal(x.id) and not listed(st.protect, x.id) then n = n + 1; if not seen[x.id] then seen[x.id] = true; ids[#ids + 1] = x.id end end end
        if n == 0 then return false end
        if not near() then return {text = far_note(), note = true} end
        table.sort(ids)
        return {text = ('Ephemeral Moogle: Store These %d Kinds (Every Bag)'):format(#ids):gsub('These 1 Kinds', 'This Kind'), act = function() pv.ask_crystal(table.concat(ids, ',') .. ',') end}, ids
    end
    end
    -- Selling from inside another job (opening coffers): talks to the shop NPC as above, sells these inventory
    -- slots (never protected things), then closes the shop with Escape as you would, so items can be used again.
    -- Returns {id = how many} and the gil, or nil and why.
    function pv.sell_inline(job, slots, waitf)
        local npc = shop_npc()
        if not npc then return nil, 'no shop NPC within 6 yalms' end
        local function key(k)
            windower.send_command('setkey ' .. k .. ' down'); waitf(job, function() return false end, 0.07)
            windower.send_command('setkey ' .. k .. ' up'); waitf(job, function() return false end, 0.08)
        end
        local function close()
            local reader = HV and HV.mem and HV.mem.name
            if reader then
                for _ = 1, 6 do
                    local ok2, n = pcall(reader)
                    if not ok2 or (n or '') == '' then break end
                    key('escape'); waitf(job, function() return false end, 0.3)
                end
            else
                key('escape'); waitf(job, function() return false end, 0.4); key('escape')
            end
            shop_at = -999
            waitf(job, function() return false end, 0.6)
        end
        if os.clock() - shop_at > 20 then
            local t0 = os.clock()
            if job.tell then job.tell('now', 'Talking to ' .. (npc.name or 'the NPC') .. ' to sell') end
            local via, what = pv.talk_shop(job, npc, waitf, function() return shop_at > t0 end)
            if via == false or not via and not waitf(job, function() return shop_at > t0 end, 5) then close(); return nil, (npc.name or 'That NPC') .. ' ' .. (via == false and what or 'didn\'t open a shop') end
            waitf(job, function() return false end, 0.5)
        end
        local sold, gil = {}, 0
        for _, slot in ipairs(slots) do
            local it = windower.ffxi.get_items(0, slot)
            if it and (it.id or 0) > 0 and it.status == 0 and can_sell(it.id) and not listed(st.protect, it.id) then
                local n, id = it.count or 1, it.id
                if job.tell then job.tell('now', ('Selling %s%s'):format(item_name(id), n > 1 and (' x' .. n) or '')) end
                windower.packets.inject_outgoing(0x084, string.char(0x84, 0x06, 0, 0, n % 256, math.floor(n / 256) % 256, 0, 0,
                    id % 256, math.floor(id / 256) % 256, slot, 0))
                windower.packets.inject_outgoing(0x085, string.char(0x85, 0x04, 0, 0, 1, 0, 0, 0))
                if waitf(job, function() local x = windower.ffxi.get_items(0, slot); return not x or x.id ~= id end, 3) then
                    sold[id] = (sold[id] or 0) + n
                    gil = gil + (sell_price(id) or 0) * n
                end
                waitf(job, function() return false end, 0.3)
            end
        end
        close()
        return sold, gil
    end
    end

    local function P_space(b) local i = windower.ffxi.get_bag_info(b); return i and i.enabled and (i.max - i.count) or 0 end
    do ---------------------------------------------------------- learning spells from their scrolls
    -- Right-click a spell's scroll: "Learn it". That character brings the scroll into the inventory and uses it.
    -- If neither its main nor its support job is high enough, it changes job first (only where the game lets you:
    -- a Mog House, the Mog Garden, by a Nomad Moogle), picking a support job change when that's enough, and
    -- changes back after. Spells it already knows are skipped.
    local RES = nil
    local function rs() if RES == nil then local ok, r2 = pcall(require, 'resources'); RES = ok and r2 or false end; return RES or nil end
    local by_name = nil
    local function scroll_spell(id)                     -- the spell a scroll teaches, or nil
        local R = rs()
        if not R or not R.items or not R.spells then return nil end
        local it = R.items[id]
        if not it then return nil end
        if not by_name then
            by_name = {}
            for sid, sp in pairs(R.spells) do if sp.en then by_name[sp.en:lower()] = sid end end
        end
        local nm = (it.enl or ''):lower():match('^scroll of (.+)$')
        if nm and by_name[nm] then return by_name[nm] end
        local guess = R.spells[id - 4608]                -- the old scrolls: item id = 4608 + spell id
        if guess and guess.en and it.en and guess.en:lower() == it.en:lower() then return id - 4608 end
        return nil
    end
    local function job_ens(jid) local R = rs(); return R and R.jobs and R.jobs[jid] and R.jobs[jid].ens or '?' end
    local function known(sid) local t = windower.ffxi.get_spells() or {}; return t[sid] and true or false end
    -- how this character can learn it: 'now', or {main = job} / {sub = job}, or nil (no job high enough)
    local function learn_way(sid)
        local R = rs()
        local sp = R and R.spells[sid]
        local p = windower.ffxi.get_player()
        if not (sp and sp.levels and p) then return nil end
        local lm, ls = sp.levels[p.main_job_id], p.sub_job_id and sp.levels[p.sub_job_id]
        if (lm and (p.main_job_level or 0) >= lm) or (ls and (p.sub_job_level or 0) >= ls) then return 'now' end
        local jobs, best_sub, best_main = p.jobs or {}, nil, nil
        local half = math.floor((p.main_job_level or 0) / 2)
        for jid, lv in pairs(sp.levels) do
            local jl = jobs[job_ens(jid)] or jobs[job_ens(jid):lower()] or 0
            if p.sub_job_id and p.sub_job_id > 0 and jid ~= p.main_job_id and math.min(jl, half) >= lv then best_sub = best_sub or jid end
            if jl >= lv then best_main = best_main or jid end
        end
        if best_sub then return {sub = best_sub} end
        if best_main then return {main = best_main} end
        return nil
    end
    pv.scroll_spell, pv.learn_way, pv.spell_known = scroll_spell, learn_way, known
    local learn_job = nil
    local function lwait(job, cond, secs)
        local till = os.clock() + secs
        while true do
            if job.halt then raise({say = job.halt}, 0) end
            local v = cond()
            if v then return v end
            if os.clock() > till then return nil end
            coroutine.yield()
        end
    end
    local function change(job, what, jid)              -- one job change, as the moogle would: wait until it shows
        job.tell('now', ('Changing %s job to %s'):format(what == 'main' and 'main' or 'support', job_ens(jid)))
        packets.inject(packets.new('outgoing', 0x100, {[what == 'main' and 'Main Job' or 'Sub Job'] = jid}))
        local ok = lwait(job, function()
            local p = windower.ffxi.get_player()
            return p and ((what == 'main' and p.main_job_id == jid) or (what == 'sub' and p.sub_job_id == jid))
        end, 6)
        lwait(job, function() return false end, 1.5)
        if not ok then raise({say = 'The job change to ' .. job_ens(jid) .. ' didn\'t go through.'}, 0) end
        job.changed = true
    end
    local function set_jobs(job, tm, ts)               -- main tm, support ts (either may stay as it is)
        local p = windower.ffxi.get_player()
        if tm and p.main_job_id ~= tm then
            if p.sub_job_id == tm then                  -- the support job is in the way: moved first
                local x = (ts and ts ~= tm and ts ~= p.main_job_id and ts > 0) and ts or nil
                if not x then
                    for jid = 1, 22 do
                        if jid ~= tm and jid ~= p.main_job_id and ((p.jobs or {})[job_ens(jid)] or 0) > 0 then x = jid; break end
                    end
                end
                if x then change(job, 'sub', x) end
            end
            change(job, 'main', tm)
        end
        p = windower.ffxi.get_player()
        if ts and ts > 0 and ts ~= (tm or p.main_job_id) and p.sub_job_id ~= ts then change(job, 'sub', ts) end
    end
    local function handle_learn(to, spec)
        if busy or slip_job or learn_job then return reply(to, false, 'Still busy with the last request.') end
        local list, seen, skip_known = {}, {}, 0
        for bk, slot, id in spec:gmatch('(%w+):(%d+):(%d+)') do
            slot, id = tonumber(slot), tonumber(id)
            local it = BAG_ID[bk] and windower.ffxi.get_items(BAG_ID[bk], slot)
            local sid = scroll_spell(id)
            if sid and not seen[sid] and it and it.id == id and it.status == 0 then
                seen[sid] = true
                if known(sid) then skip_known = skip_known + 1
                else list[#list + 1] = {b = BAG_ID[bk], slot = slot, id = id, sid = sid} end
            end
        end
        if #list == 0 then
            return reply(to, false, skip_known > 0 and (me .. ' already knows ' .. (skip_known == 1 and 'that spell.' or 'those spells.')) or 'None of those are spell scrolls.')
        end
        local ids = {}
        for _, e in ipairs(list) do ids[#ids + 1] = e.id end
        send(to, ('isp sp %s %s plan 1 1 %s learn'):format(to, me, table.concat(ids, ',')))
        busy = true
        local p0 = windower.ffxi.get_player() or {}
        local job = {to = to, list = list, learned = {}, main0 = p0.main_job_id, sub0 = p0.sub_job_id, known0 = skip_known}
        local function tell(what, id) send(to, ('isp sp %s %s %s %s'):format(to, me, what, id or '-')) end
        job.tell = tell
        job.co = coroutine.create(function()
            -- the ones it can learn as it is first, then each job it has to change to in turn
            local now, later = {}, {}
            for _, e in ipairs(list) do
                local way = learn_way(e.sid)
                if way == 'now' then now[#now + 1] = e elseif way then e.way = way; later[#later + 1] = e
                else job.nojob = (job.nojob or 0) + 1; tell('no', e.id) end
            end
            table.sort(later, function(a, b2) local ka = (a.way.main or 0) * 100 + (a.way.sub or 0); local kb = (b2.way.main or 0) * 100 + (b2.way.sub or 0); return ka < kb end)
            local function use(e)
                if job.skip and job.skip[e.id] then return end
                local slot = e.slot
                if e.b ~= 0 then
                    if P_space(0) < 1 then return tell('no', e.id) end
                    tell('now', ('Bringing %s into the inventory'):format(item_name(e.id)))
                    windower.ffxi.get_item(e.b, e.slot, 1)
                    slot = lwait(job, function()
                        for s2, it in ipairs(windower.ffxi.get_items(0) or {}) do
                            if type(it) == 'table' and it.id == e.id and it.status == 0 then return it.slot or s2 end
                        end
                    end, 4)
                    if not slot then return tell('no', e.id) end
                    lwait(job, function() return false end, 0.4)
                end
                local R = rs()
                tell('now', ('Using %s'):format(item_name(e.id)))
                windower.send_command(('input /item "%s" <me>'):format(R.items[e.id].en))
                if lwait(job, function() return known(e.sid) end, 12) then
                    job.learned[#job.learned + 1] = R.spells[e.sid].en
                    tell('ok', e.id)
                else tell('no', e.id) end
                lwait(job, function() return false end, 1)
            end
            for _, e in ipairs(now) do use(e) end
            if #later > 0 and not next(mh_here()) then
                job.place = true
                for _, e in ipairs(later) do tell('no', e.id) end
                return
            end
            for _, e in ipairs(later) do
                if not (job.skip and job.skip[e.id]) then
                    local way = learn_way(e.sid)              -- (an earlier change may have done it already)
                    if way ~= 'now' then
                        local p = windower.ffxi.get_player()
                        if way and way.sub then set_jobs(job, nil, way.sub)
                        elseif way and way.main then set_jobs(job, way.main, p.sub_job_id) end
                    end
                    use(e)
                end
            end
        end)
        learn_job = job
    end
    local function learn_finish(j)                      -- back to the jobs it had (a coroutine of its own)
        j.err = j.err
        if j.changed and j.main0 then
            j.halt = nil
            j.back = coroutine.create(function() set_jobs(j, j.main0, j.sub0) end)
        end
    end
    function pv.learn_tick()
        local j = learn_job
        if not j then return end
        if j.back then
            local ok, e = coroutine.resume(j.back)
            if ok and coroutine.status(j.back) ~= 'dead' then return end
            if not ok then j.backerr = type(e) == 'table' and e.say or tostring(e) end
            j.back = nil; j.backdone = true
        elseif not j.backdone then
            local ok, e = coroutine.resume(j.co)
            if ok and coroutine.status(j.co) ~= 'dead' then return end
            if not ok then j.err = type(e) == 'table' and e.say or tostring(e) end
            learn_finish(j)
            if j.back then return end
            j.backdone = true
        end
        learn_job, busy = nil, false
        j.tell('end')
        local n = #j.learned
        local more = {}
        if j.known0 > 0 then more[#more + 1] = j.known0 .. ' already known' end
        if j.nojob then more[#more + 1] = j.nojob .. ' with no job high enough' end
        if j.place then more[#more + 1] = 'the rest need a job change: go to a Mog House, the Mog Garden or a Nomad Moogle' end
        if j.changed then more[#more + 1] = j.backerr and ('the change back didn\'t finish: ' .. j.backerr) or ('back on ' .. job_ens(j.main0) .. (j.sub0 and j.sub0 > 0 and ('/' .. job_ens(j.sub0)) or '')) end
        if j.err then more[#more + 1] = j.err:gsub('%.$', '') end
        reply(j.to, n > 0, (n > 0 and ('Learned %s.'):format(table.concat(j.learned, ', ')) or 'Nothing was learned.')
            .. (#more > 0 and (' (' .. table.concat(more, '; ') .. ')') or ''))
    end
    function pv.learn_drop(id) if learn_job then learn_job.skip = learn_job.skip or {}; learn_job.skip[id] = true end end
    function pv.learn_stop(from) if learn_job and not learn_job.back then learn_job.halt = 'Stopped' .. (from and (' by ' .. from) or '') .. '.' end end
    pv.handle_learn = handle_learn
    -- the viewer: right-click a scroll
    function pv.ask_learn(list)
        if demo then set_status(true, 'Demo: nothing is used.'); return pv.decorate() end
        local spec = {}
        for _, e in ipairs(list) do spec[#spec + 1] = ('%s:%d:%d'):format(e.bag, e.slot, e.id) end
        w.ask_id = list[1].id
        if #list > 1 then w.marked, w.marked_last = nil, nil end
        set_status(true, ('Asking %s to learn %s...'):format(shown_name(w.target), #list == 1 and item_name(list[1].id) or (#list .. ' spells')))
        send(w.target, ('isp learn %s %s %s'):format(w.target, me, table.concat(spec, ',')))
        pv.decorate()
    end
    function pv.learn_entry(it)                         -- the menu line for one scroll (nil: not a spell's scroll)
        local sid = scroll_spell(it.id)
        if not sid then return nil end
        local go = function() pv.ask_learn({{bag = ibag(it), slot = it.slot, id = it.id}}) end
        if w.target ~= me then return {text = 'Learn it (changes job if needed, then uses it)', act = go} end
        if known(sid) then return {text = cs(GREY) .. 'Learn it (already known)' .. '\\cr', note = true} end
        local way = learn_way(sid)
        if way == 'now' then return {text = 'Learn it: use the scroll', act = go} end
        if way and way.sub then return {text = ('Learn it: change support job to %s and use'):format(job_ens(way.sub)), act = go} end
        if way and way.main then return {text = ('Learn it: change to %s and use'):format(job_ens(way.main)), act = go} end
        return {text = cs(GREY) .. 'Learn it (no job high enough yet)' .. '\\cr', note = true}
    end
    end

    do ---------------------------------------------------------- opening coffers, pouches, cases... one after another
    -- Right-click something you open by using it (Old Case, coffers, pouches...): Open All, Open Some (pick how
    -- many), Open All And Sell, or Open All On Every Character. That character uses them one at a time with /item,
    -- as you would by hand, waiting for each to really open (one fewer) before the next. It brings more over from
    -- the satchel, sack, case (and the Mog House bags where they're open) when the inventory runs out.
    -- As things come out (each can be switched off, right-click > Opening Options):
    --   junk-list items are tossed right away; sell-list items are sold to a shop NPC within 6 yalms;
    --   a full inventory is cleared that way and opening goes on; something Rare, or on the watch list, stops it.
    -- At the end a summary box shows everything that came out with its icon, how many, what it sold for,
    -- and the augments of any gear (a capacity cape's bonus, for one).
    local RES = nil
    local function rs() if RES == nil then local ok, r2 = pcall(require, 'resources'); RES = ok and r2 or false end; return RES or nil end
    local WORDS = {'coffer', 'pouch', 'case', 'box', 'bag', 'chest', 'crate', 'purse', 'satchel', 'sack', 'casket', 'parcel', 'packet', 'kit', 'tin', 'egg'}
    local function openable(id)                         -- used on yourself to get what's inside
        local R = rs()
        local it = R and R.items and R.items[id]
        if not it or it.category ~= 'Usable' or not (it.targets and it.targets.Self) then return false end
        local d = R.item_descriptions and R.item_descriptions[id]
        local txt = ((d and d.en) or ''):lower()
        if txt:find('open') or txt:find('contain') then return true end
        local nm = ((it.enl or it.en or '')):lower()
        for _, w2 in ipairs(WORDS) do if nm:find(w2, 1, true) then return true end end
        return false
    end
    pv.openable = openable
    local function oflag(k) if st['open_' .. k] == nil then return k ~= 'auto_on' end; return st['open_' .. k] end   -- (all on, but auto-open)
    local open_job = nil
    local function owait(job, cond, secs)
        local till = os.clock() + secs
        while true do
            if job.halt then raise({say = job.halt}, 0) end
            local v = cond()
            if v then return v end
            if os.clock() > till then return nil end
            coroutine.yield()
        end
    end
    local function opause(job, secs) owait(job, function() return false end, secs) end
    local function free0() local i = windower.ffxi.get_bag_info(0); return i and (i.max - i.count) or 0 end
    local function inv_counts()
        local t = {}
        for s2, it in ipairs(windower.ffxi.get_items(0) or {}) do
            if type(it) == 'table' and (it.id or 0) > 0 then t[it.id] = (t[it.id] or 0) + (it.count or 1) end
        end
        return t
    end
    local function inv_slots()                          -- slot -> {id, count, status, extdata}
        local t = {}
        for s2, it in ipairs(windower.ffxi.get_items(0) or {}) do
            if type(it) == 'table' and (it.id or 0) > 0 then t[it.slot or s2] = it end
        end
        return t
    end
    local function other_bags()
        local l = {BAG_ID.satchel, BAG_ID.sack, BAG_ID.case}
        for bk, ok in pairs(mh_here()) do if ok and BAG_ID[bk] then l[#l + 1] = BAG_ID[bk] end end
        return l
    end
    local function total(id)                            -- how many it can reach
        local n = inv_counts()[id] or 0
        for _, b in ipairs(other_bags()) do
            for _, it in ipairs(windower.ffxi.get_items(b) or {}) do
                if type(it) == 'table' and it.id == id and it.status == 0 then n = n + (it.count or 1) end
            end
        end
        return n
    end
    pv.open_total = total
    local function augs_of(it)                          -- the augments of a piece of gear ('' when none)
        local okx, ext = pcall(require, 'extdata')
        if not (okx and ext) then return '' end
        local okd, d = pcall(ext.decode, it)
        if not (okd and type(d) == 'table') then return '' end
        local l = {}
        for _, a in ipairs(d.augments or {}) do
            a = tostring(a or '')
            if a ~= '' and a:lower() ~= 'none' then l[#l + 1] = a end
        end
        if d.path then l[#l + 1] = 'Path: ' .. tostring(d.path) end
        return table.concat(l, ', ')
    end
    local function rare(id) local r = item(id); return r and r.flags and r.flags.Rare and true or false end
    local function exclusive(id) local r = item(id); return r and r.flags and r.flags.Exclusive and true or false end
    local function handle_open(to, id, want, mode)
        local everyone = mode:find('q') ~= nil          -- asked of every character: no box of its own, no "has none"
        local auto = mode:find('a') ~= nil
        if busy or slip_job or open_job then return (not everyone and not auto) and reply(to, false, 'Still busy with the last request.') or nil end
        if not openable(id) then return (not everyone) and reply(to, false, item_name(id) .. ' isn\'t something you open.') or nil end
        local have = total(id)
        if have == 0 then return (not everyone and not auto) and reply(to, false, me .. ' has no ' .. item_name(id) .. ' it can reach.') or nil end
        local n = (want > 0 and want < have) and want or have
        local sell_all = mode:find('s') ~= nil
        if sell_all and not pv.shop_npc() then
            return reply(to, false, 'Stand by a shop NPC to open and sell (none within 6 yalms of ' .. me .. ').')
        end
        if not everyone then
            local ids = {}
            for _ = 1, n do ids[#ids + 1] = id end
            local parts = math.ceil(#ids / 60)
            for p2 = 1, parts do
                local chunk = {}
                for k2 = (p2 - 1) * 60 + 1, math.min(#ids, p2 * 60) do chunk[#chunk + 1] = ids[k2] end
                send(to, ('isp sp %s %s plan %d %d %s open'):format(to, me, p2, parts, table.concat(chunk, ',')))
            end
        end
        busy = true
        local job = {to = to, id = id, n = n, opened = 0, got = {}, order = {}, pieces = {}, sold = {}, tossed = {}, gil = 0,
            sell_all = sell_all, quiet = everyone, auto = auto}
        local function tell(what, x) if not job.quiet then send(to, ('isp sp %s %s %s %s'):format(to, me, what, x or '-')) end end
        job.tell = tell
        local function add(t, k2, c2) t[k2] = (t[k2] or 0) + c2 end
        -- what came out that's on the junk list: tossed (never protected, Rare or Ex things)
        local function toss_junk()
            if not oflag('toss') then return end
            for s2, it in pairs(inv_slots()) do
                if job.got[it.id] and it.status == 0 and listed(st.junk, it.id) and not listed(st.protect, it.id) and not rare(it.id) and not exclusive(it.id) then
                    tell('now', ('Tossing %s x%d (junk list)'):format(item_name(it.id), it.count or 1))
                    packets.inject(packets.new('outgoing', 0x028, {['Count'] = it.count or 1, ['Bag'] = 0, ['Inventory Index'] = s2}))
                    if owait(job, function() local x = windower.ffxi.get_items(0, s2); return not x or x.id ~= it.id end, 3) then add(job.tossed, it.id, it.count or 1) end
                    opause(job, 0.3)
                end
            end
        end
        -- to the shop NPC: sell-list items (any in the inventory), and with Open And Sell everything that came out
        local function sell_now(all_out)
            if not pv.shop_npc() then return false end
            local slots = {}
            for s2, it in pairs(inv_slots()) do
                if it.status == 0 and pv.can_sell(it.id) and not listed(st.protect, it.id) and it.id ~= id
                    and ((oflag('sell') and listed(st.sell, it.id)) or (all_out and job.got[it.id])) then slots[#slots + 1] = s2 end
            end
            if #slots == 0 then return false end
            local sold, gil = pv.sell_inline(job, slots, owait)
            for k2, c2 in pairs(sold or {}) do add(job.sold, k2, c2) end
            job.gil = job.gil + (gil or 0)
            return sold and next(sold) ~= nil
        end
        job.co = coroutine.create(function()
            local R = rs()
            local en = R.items[id].en
            local wait_use = (R.items[id].cast_time or 1) + 8
            local fails = 0
            while job.opened < n do
                local p = windower.ffxi.get_player()
                if not p or p.status ~= 0 then
                    job.why = (p and p.status == 1) and 'in a fight' or 'not standing idle'
                    break
                end
                if free0() < 3 then                     -- (nearly) full: make room with the lists, then go on
                    local before = free0()            -- (a coffer with two things in it needs two spaces)
                    if oflag('room') or job.sell_all then toss_junk(); sell_now(job.sell_all) end
                    if free0() < 1 or (free0() <= before and free0() < 2) then job.why = 'the inventory is full'; break end
                end
                local have0 = inv_counts()[id] or 0
                if have0 == 0 then                      -- the inventory ran out: more from the other bags
                    local from
                    for _, b in ipairs(other_bags()) do
                        for s2, it in ipairs(windower.ffxi.get_items(b) or {}) do
                            if type(it) == 'table' and it.id == id and it.status == 0 then from = {b = b, slot = it.slot or s2, n = it.count or 1}; break end
                        end
                        if from then break end
                    end
                    if not from then job.why = 'no more to open'; break end
                    tell('now', ('Bringing %s into the inventory'):format(item_name(id)))
                    windower.ffxi.get_item(from.b, from.slot, from.n)
                    if not owait(job, function() return (inv_counts()[id] or 0) > 0 end, 4) then job.why = 'couldn\'t bring more over'; break end
                    opause(job, 0.5)
                else
                    local before, bslots = inv_counts(), inv_slots()
                    tell('now', ('Opening %s (%d of %d)'):format(item_name(id), job.opened + 1, n))
                    windower.send_command(('input /item "%s" <me>'):format(en))
                    if owait(job, function() return (inv_counts()[id] or 0) < have0 end, wait_use) then
                        fails, job.roomed = 0, nil
                        job.opened = job.opened + 1
                        opause(job, 1.2)                -- what's inside arrives
                        local after = inv_counts()
                        local stop_for
                        for k2, c2 in pairs(after) do
                            local d = c2 - (before[k2] or 0)
                            if k2 ~= id and d > 0 then
                                if not job.got[k2] then job.order[#job.order + 1] = k2 end
                                add(job.got, k2, d)
                                if oflag('stop') and (rare(k2) or listed(st.open_watch, k2)) then stop_for = k2 end
                            end
                        end
                        for s2, it in pairs(inv_slots()) do  -- new gear: each piece with its augments
                            local was = bslots[s2]
                            if (not was or was.id ~= it.id) and it.id ~= id then
                                local r = item(it.id)
                                if r and (r.category == 'Armor' or r.category == 'Weapon') then
                                    job.pieces[#job.pieces + 1] = {id = it.id, aug = augs_of(it)}
                                end
                            end
                        end
                        tell('ok', id)
                        if stop_for then job.why = (listed(st.open_watch, stop_for) and 'on the watch list: ' or 'something Rare came out: ') .. item_name(stop_for); break end
                        toss_junk()
                        if free0() <= 3 then sell_now(job.sell_all) end   -- sold before the room runs out (Open And Sell: all that came out)
                        opause(job, 0.8)
                    else
                        if free0() < 3 and not job.roomed then   -- likely no room for what's inside: make room, try again
                            job.roomed = true
                            toss_junk(); sell_now(job.sell_all)
                        else
                            fails = fails + 1
                            if fails >= 2 then job.why = free0() < 3 and 'the inventory is full' or 'it wouldn\'t open'; break end
                        end
                        opause(job, 2)
                    end
                end
            end
            if not job.halt then sell_now(job.sell_all) end   -- what's left to sell, at the end
        end)
        open_job = job
    end
    pv.handle_open = handle_open
    function pv.open_tick()
        local j = open_job
        if not j then
            if pv.open_auto_tick then pv.open_auto_tick() end
            return
        end
        local ok, e = coroutine.resume(j.co)
        if ok and coroutine.status(j.co) ~= 'dead' then return end
        if not ok then j.why = type(e) == 'table' and e.say or tostring(e) end
        open_job, busy = nil, false
        if j.auto and j.why and j.why ~= 'no more to open' and pv.open_auto_hold then pv.open_auto_hold(j.id) end   -- stopped for a reason: left alone
        for _ = j.opened + 1, j.n do j.tell('no', j.id) end
        j.tell('end')
        local got = {}
        for _, k2 in ipairs(j.order) do got[#got + 1] = item_name(k2) .. (j.got[k2] > 1 and (' x' .. j.got[k2]) or '') end
        local why = j.why and j.why ~= 'no more to open' and (' (stopped: ' .. j.why:gsub('%.$', '') .. ')') or ''
        reply(j.to, j.opened > 0, ('Opened %d %s.%s%s%s'):format(j.opened, item_name(j.id), #got > 0 and (' Got: ' .. table.concat(got, ', ') .. '.') or '',
            j.gil > 0 and (' Sold for ~' .. comma(j.gil) .. 'g.') or '', why))
        -- the summary box: id~count~sold~tossed~gil~augments, ';' between (spaces as '_')
        if j.opened > 0 then
            local parts = {}
            local function enc(s2) return (tostring(s2 or ''):gsub('[;~|]', ' '):gsub(' ', '_')) end
            local pieced = {}
            for _, pc in ipairs(j.pieces) do pieced[pc.id] = (pieced[pc.id] or 0) + 1 end
            for _, k2 in ipairs(j.order) do
                local gil = (j.sold[k2] or 0) * (sell_price(k2) or 0)
                if (pieced[k2] or 0) > 0 and (j.sold[k2] or 0) == 0 and (j.tossed[k2] or 0) == 0 then
                    for _, pc in ipairs(j.pieces) do if pc.id == k2 then parts[#parts + 1] = ('%d~1~0~0~0~%s'):format(k2, enc(pc.aug)) end end
                else
                    parts[#parts + 1] = ('%d~%d~%d~%d~%d~'):format(k2, j.got[k2], j.sold[k2] or 0, j.tossed[k2] or 0, gil)
                end
            end
            local head = ('%d~%d~%d~%s'):format(j.id, j.opened, j.gil, enc(j.why and j.why ~= 'no more to open' and j.why or ''))
            local chunks, cur = {}, {}
            for _, p2 in ipairs(parts) do
                cur[#cur + 1] = p2
                if #table.concat(cur, ';') > 600 then chunks[#chunks + 1] = cur; cur = {} end
            end
            if #cur > 0 or #chunks == 0 then chunks[#chunks + 1] = cur end
            for i2, c2 in ipairs(chunks) do
                send(j.to, ('isp osum %s %s %d %d %s %s'):format(j.to, me, i2, #chunks, head, #c2 > 0 and table.concat(c2, ';') or '-'))
            end
        end
    end
    function pv.open_stop(from) if open_job then open_job.halt = 'Stopped' .. (from and (' by ' .. from) or '') .. '.' end end
    -- auto-open: what's on the auto-open list is opened when it shows up in the inventory (each window its own)
    local auto_next, auto_wait = 0, {}
    function pv.open_auto_hold(id) auto_wait[id] = os.clock() + 1e9 end   -- (until the addon is reloaded or it's opened by hand)
    function pv.open_auto_tick()
        if not oflag('auto_on') or busy or slip_job or os.clock() < auto_next then return end
        auto_next = os.clock() + 3
        local p = windower.ffxi.get_player()
        if not p or p.status ~= 0 or free0() < 1 then return end
        for k2 in pairs(inv_counts()) do
            if listed(st.open_auto, k2) and (auto_wait[k2] or 0) < os.clock() then
                auto_wait[k2] = os.clock() + 60     -- (if it won't open, it isn't tried again for a minute)
                handle_open(me, k2, 0, 'a')
                return
            end
        end
    end
    -- the viewer: the summary box at the end
    local sums = {}
    function pv.open_summary(from, p2, parts, head, body)
        local hid, hn, hgil, hwhy = head:match('^(%d+)~(%d+)~(%d+)~(.*)$')
        if not hid then return end
        local key = from .. hid
        local s = sums[key]
        if p2 == 1 or not s then s = {from = from, parts = {}, n = 0}; sums[key] = s end
        if not s.parts[p2] then s.parts[p2] = body; s.n = s.n + 1 end
        if s.n < parts then return end
        sums[key] = nil
        local everyone = w.open_all and os.clock() - w.open_all < 120
        local j = everyone and w.sp and w.sp.osum and w.sp.owner == '*' and w.sp or nil
        if not j then
            j = {title = everyone and ('Opened ' .. item_name(tonumber(hid)) .. ' (everyone)') or ('Opened ' .. hn .. ' ' .. item_name(tonumber(hid))),
                verb = 'got', owner = everyone and '*' or from, ids = {}, state = {}, lines = {}, counts = {}, tail = {}, done = true, osum = true,
                opened = 0, gil = 0, who = {}}
            w.sp_show = nil
            w.sp = j
            if pv.sp_keep then pv.sp_keep(j) end
        end
        j.opened = j.opened + tonumber(hn)
        j.gil = j.gil + tonumber(hgil)
        j.who[#j.who + 1] = shown_name(from)
        if everyone then j.title = ('Opened %d %s (%s)'):format(j.opened, item_name(tonumber(hid)), table.concat(j.who, ', ')) end
        local why = hwhy:gsub('_', ' ')
        for i2 = 1, parts do
            for ent in (s.parts[i2] or ''):gmatch('[^;]+') do
                local id2, c2, sold, toss, gil, aug = ent:match('^(%d+)~(%d+)~(%d+)~(%d+)~(%d+)~(.*)$')
                if id2 then
                    id2, c2, sold, toss, gil = tonumber(id2), tonumber(c2), tonumber(sold), tonumber(toss), tonumber(gil)
                    aug = aug:gsub('_', ' ')
                    local at
                    if aug == '' then for k3, v3 in ipairs(j.ids) do if v3 == id2 and not (j.augs and j.augs[k3]) then at = k3 end end end
                    if at and not (j.augs and j.augs[at]) then
                        j.counts[at] = j.counts[at] + c2
                        j.sold_n[at], j.toss_n[at], j.gil_n[at] = j.sold_n[at] + sold, j.toss_n[at] + toss, j.gil_n[at] + gil
                    else
                        j.ids[#j.ids + 1] = id2; at = #j.ids
                        j.state[at] = 'ok'
                        j.counts[at] = c2
                        j.sold_n, j.toss_n, j.gil_n, j.augs = j.sold_n or {}, j.toss_n or {}, j.gil_n or {}, j.augs or {}
                        j.sold_n[at], j.toss_n[at], j.gil_n[at] = sold, toss, gil
                        if aug ~= '' then j.augs[at] = aug end
                    end
                    local t = {}
                    if j.augs[at] then t[#t + 1] = j.augs[at] end
                    if j.sold_n[at] > 0 then t[#t + 1] = ('sold ~%sg'):format(comma(j.gil_n[at])) end
                    if j.toss_n[at] > 0 then t[#t + 1] = 'tossed' .. (j.toss_n[at] < j.counts[at] and (' ' .. j.toss_n[at]) or '') end
                    j.tail[at] = #t > 0 and table.concat(t, ', ') or 'kept'
                end
            end
        end
        if why ~= '' then j.lines[#j.lines + 1] = {text = shown_name(from) .. ': stopped, ' .. why, ok = false} end
        j.subtext = ('Opened %d.  %d kinds%s'):format(j.opened, #j.ids, j.gil > 0 and ('.  Sold for ~' .. comma(j.gil) .. 'g') or '')
        if w.open then pv.sp_draw() end
    end
    -- the viewer: asking
    function pv.ask_open(id, n, mode)
        if demo then set_status(true, 'Demo: nothing is opened.'); return pv.decorate() end
        auto_wait[id] = nil                             -- opened by hand: auto-open may pick it up again
        w.ask_id = id
        mode = mode or '-'
        if mode:find('q') then                          -- every character that has some
            w.open_all = os.clock()
            set_status(true, ('Asking every character to open their %s...'):format(item_name(id)))
            local m = ('isp open * %s %d %d %s'):format(me, id, n, mode)
            windower.send_ipc_message(m)
            pv.ipc(m)
            return pv.decorate()
        end
        w.open_all = nil
        set_status(true, ('Asking %s to open %s %s%s...'):format(shown_name(w.target), n > 0 and tostring(n) or 'every', item_name(id),
            mode:find('s') and ' and sell what comes out' or ''))
        send(w.target, ('isp open %s %s %d %d %s'):format(w.target, me, id, n, mode))
        pv.decorate()
    end
    function pv.open_pick(id, have, x, y, mode)         -- Open Some... (and sell): how many
        pop = {x = x, y = y, entries = {{text = 'Open How Many ' .. item_name(id) .. (mode == 's' and ', Then Sell?' or '?'), head = true}}}
        for _, k2 in ipairs({1, 5, 10, 25, 50, 100}) do
            if not have or k2 < have then pop.entries[#pop.entries + 1] = {text = '  ' .. k2, act = function() pv.ask_open(id, k2, mode) end} end
        end
        pop.entries[#pop.entries + 1] = {text = '  All' .. (have and have > 0 and (' ' .. have) or ''), act = function() pv.ask_open(id, 0, mode) end}
        pv.pop_build()
    end
    local OPTS = {
        {'toss', 'Toss Junk-List Items As They Come Out'},
        {'sell', 'Sell Sell-List Items As They Come Out (By A Shop NPC)'},
        {'room', 'Make Room When Full (Toss / Sell), Then Go On'},
        {'stop', 'Stop When Something Rare Or Watched Comes Out'},
        {'auto_on', 'Open Auto-Open Items When They Arrive'},
    }
    function pv.open_options(x, y, id)                  -- Opening Options...: switches, and this item's lists
        pop = {x = x, y = y, entries = {{text = 'Opening Options', head = true}}}
        for _, o in ipairs(OPTS) do
            local on = oflag(o[1])
            pop.entries[#pop.entries + 1] = {text = (on and (cs(GREEN) .. '[x] ' .. '\\cr') or (cs(GREY) .. '[ ] ' .. '\\cr')) .. o[2], act = function()
                st['open_' .. o[1]] = not on; save()
                if pv.ui_sound then pv.ui_sound(not on) end
                set_status(true, o[2] .. ': ' .. (not on and 'on' or 'off') .. '.')
                pv.open_options(x, y, id)
            end, keep = true}
        end
        if id then
            pop.entries[#pop.entries + 1] = {sep = true}
            local a = listed(st.open_auto, id)
            pop.entries[#pop.entries + 1] = {text = (a and 'Stop Auto-Opening ' or 'Auto-Open ') .. item_name(id), act = function()
                st.open_auto = st.open_auto or {}
                if a then table.remove(st.open_auto, a) else st.open_auto[#st.open_auto + 1] = id end
                save()
                set_status(true, item_name(id) .. (a and ' won\'t be opened by itself any more.' or (' will be opened when it arrives' .. (oflag('auto_on') and '.' or ' (turn on "Open Auto-Open Items When They Arrive").'))))
            end}
        end
        pv.pop_build()
    end
    function pv.open_entries(it, x, y)                  -- the menu lines for one item (nil: not something you open)
        if not openable(it.id) then return nil end
        local have = w.target == me and total(it.id) or nil
        local nn = (have and have > 0) and (' ' .. have) or ''
        local sell_ok = w.target ~= me or pv.shop_npc() ~= nil
        return {
            {text = 'Open All' .. nn, act = function() pv.ask_open(it.id, 0) end},
            {text = 'Open Some...', act = function() pv.open_pick(it.id, have, x, y) end},
            sell_ok and {text = 'Open All And Sell To The NPC', act = function() pv.ask_open(it.id, 0, 's') end}
                or {text = cs(GREY) .. 'Open All And Sell (Stand By A Shop NPC)' .. '\\cr', note = true},
            sell_ok and {text = 'Open Some And Sell To The NPC...', act = function() pv.open_pick(it.id, have, x, y, 's') end}
                or {text = cs(GREY) .. 'Open Some And Sell (Stand By A Shop NPC)' .. '\\cr', note = true},
            {text = 'Open All On Every Character', act = function() pv.ask_open(it.id, 0, 'q') end},
            {text = 'Opening Options...', act = function() pv.open_options(x, y, it.id) end},
        }
    end
    end

    -- right-click an item: "Gather it all into one bag": that character brings every stack of it into the bag
    -- picked (or the bag that already holds the most) and the game combines the split stacks there
    -- ids: one item id, or a list of them (the marked items); several are gathered one after another
    function pv.collect_pick(ids, x, y)
        if type(ids) ~= 'table' then ids = {ids} end
        local head = #ids == 1 and ('Gather every ' .. item_name(ids[1]) .. ' into:') or ('Gather all of these %d items, each into:'):format(#ids)
        pop = {x = x, y = y, entries = {{text = head, head = true},
            {text = #ids == 1 and '  The bag that holds the most' or '  The bag that holds the most of it', act = function() pv.ask_collect(ids, 'most') end},
            {sep = true}}}
        for _, bk in ipairs(bags_for(w.target)) do
            if BAG_ID[bk] then pop.entries[#pop.entries + 1] = {text = '  ' .. BAG_LABEL[bk], act = function() pv.ask_collect(ids, bk) end} end
        end
        pv.pop_build()
    end
    local function collect_one(id, bk)
        w.ask_id = id
        pv.sp_cur(id)
        set_status(true, ('Asking %s to gather every %s into %s...'):format(shown_name(w.target), item_name(id),
            bk == 'most' and 'the bag holding the most' or ('the ' .. BAG_LABEL[bk]:lower())))
        send(w.target, ('isp g1 %s %s %d %s %s'):format(w.target, me, id, bk, st.wardrobes and 'w' or '-'))
        pv.decorate()
    end
    function pv.ask_collect(ids, bk)
        if type(ids) ~= 'table' then ids = {ids} end
        if demo then set_status(true, 'Demo: nothing is moved.'); return pv.decorate() end
        if #ids > 1 then w.marked, w.marked_last = nil, nil end   -- the marked ones: they're about to change places
        local list = {}
        for i = 2, #ids do list[#list + 1] = ids[i] end
        w.collect_queue = #list > 0 and {target = w.target, bk = bk, list = list} or nil
        if #ids > 1 then pv.sp_begin('Gathering into ' .. (bk == 'most' and 'where there\'s most' or ('the ' .. BAG_LABEL[bk]:lower())), w.target, ids, 'gathered',
            function() w.collect_queue = nil end) end
        collect_one(ids[1], bk)
    end
    -- right-click a bag's tab: everything in it that goes on a Storage Slip, onto the slips
    function pv.tab_pop(bk, x, y)
        local bag = (bk == 'wardrobes' and WARD_BAG[w.bag]) and w.bag or bk
        local label = BAG_LABEL[bag] or bag
        local cnt = ''
        if (w.bag == bag) and w.view == 'bag' then          -- the bag shown: how many go on a slip
            local n = 0
            for _, it in ipairs(w.items or {}) do if slip_of(it.id) and it.status == 0 and not listed(st.protect, it.id) then n = n + 1 end end
            cnt = (' (%d)'):format(n)
        end
        local shown = w.bag == bag and w.view == 'bag'
        pop = {x = x, y = y, entries = {{text = label, head = true},
            {text = (w.slip_hl and 'Stop highlighting' or 'Highlight') .. ' what goes on a Storage Slip', act = function()
                w.slip_hl = not w.slip_hl
                if not shown and BAG_ID[bag] then pv.open(w.target, bag) else pv.render() end
            end},
            shown and {text = 'Mark everything here that goes on a Storage Slip' .. cnt, act = function()
                local n = 0
                w.marked = marks() or {}
                w.marked_who = w.target
                for _, it in ipairs(w.items or {}) do
                    if slip_of(it.id) and it.status == 0 and not listed(st.protect, it.id) and not is_marked(it) then
                        local _, can, why = row_info(it)
                        w.marked[mark_key(it)] = {bag = ibag(it), slot = it.slot, id = it.id, count = it.count, can = can, why = why, t = os.clock()}
                        n = n + 1
                    end
                end
                if not next(w.marked) then w.marked = nil end
                set_status(true, n > 0 and ('%d marked: right-click one of them, "Store on their Storage Slips".'):format(n) or 'Nothing here goes on a Storage Slip.')
                pv.decorate()
            end} or {text = cs(GREY) .. 'Mark what goes on a slip (open this bag first)' .. '\\cr', note = true},
            {sep = true},
            shown and {text = 'Gather everything here with the rest of it (where there\'s most)', act = function()
                -- each item in this bag joins the bag that holds the most of it (stacks combined there)
                local ids, seen = {}, {}
                for _, it in ipairs(w.items or {}) do
                    if it.status == 0 and not seen[it.id] then seen[it.id] = true; ids[#ids + 1] = it.id end
                end
                if #ids == 0 then set_status(true, 'Nothing here to gather.'); return pv.decorate() end
                pv.ask_collect(ids, 'most')
            end} or {text = cs(GREY) .. 'Gather with the rest of it (open this bag first)' .. '\\cr', note = true},
            {sep = true},
            {text = 'Store everything here on Storage Slips' .. cnt, act = function()
                if demo then set_status(true, 'Demo: nothing is stored.'); return pv.decorate() end
                set_status(true, ('Asking %s to store everything in the %s on Storage Slips (a Porter Moogle must be close)...'):format(shown_name(w.target), label:lower()))
                send(w.target, ('isp sb %s %s %s %s'):format(w.target, me, bag, st.slip_bag or 'sack'))
                pv.decorate()
            end},
            {text = 'Store everything in the wardrobes on Storage Slips', act = function()
                if demo then set_status(true, 'Demo: nothing is stored.'); return pv.decorate() end
                set_status(true, ('Asking %s to store everything in its wardrobes on Storage Slips (a Porter Moogle must be close)...'):format(shown_name(w.target)))
                send(w.target, ('isp sb %s %s wardrobes %s'):format(w.target, me, st.slip_bag or 'sack'))
                pv.decorate()
            end},
            {text = 'Store event items (level 1 gear) from every bag', act = function()
                if demo then set_status(true, 'Demo: nothing is stored.'); return pv.decorate() end
                set_status(true, ('Asking %s to store the event items (level 1 gear) from every bag on Storage Slips (a Porter Moogle must be close)...'):format(shown_name(w.target)))
                send(w.target, ('isp sb %s %s event %s'):format(w.target, me, st.slip_bag or 'sack'))
                pv.decorate()
            end},
            {text = 'Store everything in every bag on Storage Slips (not the wardrobes)', act = function()
                if demo then set_status(true, 'Demo: nothing is stored.'); return pv.decorate() end
                set_status(true, ('Asking %s to store everything that goes on a Storage Slip, from every bag but the wardrobes (a Porter Moogle must be close)...'):format(shown_name(w.target)))
                send(w.target, ('isp sb %s %s all %s'):format(w.target, me, st.slip_bag or 'sack'))
                pv.decorate()
            end},
            {sep = true},
            #w.sp_hist > 0 and {text = ('Past jobs (%d)'):format(#w.sp_hist), act = function() w.sp_show = 1; pv.sp_draw() end}
                or {text = cs(GREY) .. 'Past jobs (none yet)' .. '\\cr', note = true},
            {text = 'Storage Slips go to: ' .. ((BAG_LABEL[st.slip_bag or 'sack'] or (st.slip_bag == 'off' and 'where they are' or st.slip_bag or 'sack'))) .. '  (click to change)', act = function()
                local CYC = {sack = 'satchel', satchel = 'case', case = 'inventory', inventory = 'safe', safe = 'safe2', safe2 = 'storage', storage = 'locker', locker = 'off', off = 'sack'}
                st.slip_bag = CYC[st.slip_bag or 'sack'] or 'sack'; save()
                set_status(true, 'After storing, Storage Slips go to: ' .. (st.slip_bag == 'off' and 'nowhere (left where they are)' or (BAG_LABEL[st.slip_bag] or st.slip_bag)) .. '.  (right-click a tab again to change it)')
                pv.decorate()
            end},
            {text = 'Put in a separate window (to compare)', act = function() pv.side_open(w.target, bag) end}}}
        pv.pop_build()
    end
    -- sell to an NPC: entries {bag, slot, id, count}, sent in parts of 30
    function pv.ask_sell(list)
        if demo then set_status(true, 'Demo: nothing is sold.'); return pv.decorate() end
        if #list == 0 then set_status(false, 'None of those can be sold to an NPC.'); return pv.decorate() end
        local spec = {}
        for _, e in ipairs(list) do spec[#spec + 1] = ('%s:%d:%d:%d'):format(e.bag, e.slot, e.id, e.count or 1) end
        w.ask_id = list[1].id
        if #list > 1 then w.marked, w.marked_last = nil, nil end
        set_status(true, ('Asking %s to sell %s to an NPC...'):format(shown_name(w.target), #list == 1 and item_name(list[1].id) or (#list .. ' items')))
        local parts = math.ceil(#spec / 30)
        for p2 = 1, parts do
            local chunk = {}
            for k2 = (p2 - 1) * 30 + 1, math.min(#spec, p2 * 30) do chunk[#chunk + 1] = spec[k2] end
            send(w.target, ('isp sell %s %s %d %d %s'):format(w.target, me, p2, parts, table.concat(chunk, ',')))
        end
        pv.decorate()
    end
    -- what's marked on each character that an NPC buys: name -> entries {bag, slot, id, count}; how many, on how many characters, and the gil
    function pv.sell_marks()
        local by, n, who_n, gil = {}, 0, 0, 0
        local function add(who, m)
            local l = {}
            for _, e in pairs(m or {}) do
                if not has_flag(e.id, 'No NPC Sale') and BAG_ID[e.bag] and not WARD_BAG[e.bag] then
                    l[#l + 1] = {bag = e.bag, slot = e.slot, id = e.id, count = e.count or 1}
                    gil = gil + (sell_price(e.id) or 0) * (e.count or 1)
                end
            end
            table.sort(l, function(a, b2) if a.bag ~= b2.bag then return a.bag < b2.bag end return a.slot < b2.slot end)
            if #l > 0 then by[who] = l; n = n + #l; who_n = who_n + 1 end
        end
        add(w.target, w.marked)
        for who, m in pairs(w.marks_by or {}) do if who ~= w.target then add(who, m) end end
        return by, n, who_n, gil
    end
    -- each character is sent its own list and sells it at the shop NPC it's standing by, all at the same time; one box
    -- shows every item under its character, and it isn't done until every character has answered
    function pv.sell_everywhere()
        if demo then set_status(true, 'Demo: nothing is sold.'); return pv.decorate() end
        if w.sp and not w.sp.done then set_status(false, 'A job is still going: wait for it, or press Stop.'); return pv.decorate() end
        local by, n, who_n = pv.sell_marks()
        if n == 0 then set_status(false, 'None of those can be sold to an NPC.'); return pv.decorate() end
        pv.ui_sound(true)
        w.marked, w.marked_last, w.marks_by = nil, nil, nil
        pv.sp_begin('Selling On Every Character', '*', {}, 'sold')
        local j = w.sp
        j.remote, j.sell, j.many, j.whose, j.counts = true, true, {}, {}, {}
        local names = {}
        for who in pairs(by) do names[#names + 1] = who end
        table.sort(names)
        for _, who in ipairs(names) do
            j.many[who] = {}
            for _, e in ipairs(by[who]) do j.ids[#j.ids + 1] = e.id; j.whose[#j.ids] = who; j.counts[#j.ids] = e.count > 1 and e.count or nil end
        end
        set_status(true, ('Asking %d character%s to sell %d items...'):format(who_n, who_n == 1 and '' or 's', n))
        for _, who in ipairs(names) do
            local spec = {}
            for _, e in ipairs(by[who]) do spec[#spec + 1] = ('%s:%d:%d:%d'):format(e.bag, e.slot, e.id, e.count) end
            local parts = math.ceil(#spec / 30)
            for p2 = 1, parts do send(who, ('isp sell %s %s %d %d %s'):format(who, me, p2, parts, table.concat(spec, ',', (p2 - 1) * 30 + 1, math.min(#spec, p2 * 30)))) end
        end
        coroutine.schedule(function()                   -- a window that never answers doesn't keep it open
            for who, q in pairs(j.many) do if not q.heard and not q.over then pv.many_over(j, who, false, 'No answer.') end end
        end, 8)
        if w.open then pv.sp_draw() end
        pv.decorate()
    end
    function pv.many_over(j, who, ok, text)             -- one character is finished; the last one ends the job
        local q = j.many[who]
        if q.over then return end
        q.over = true
        for i2 = 1, #j.ids do if j.whose[i2] == who and not j.state[i2] then j.state[i2] = 'no' end end
        j.now = nil
        local going = false
        for _, q2 in pairs(j.many) do if not q2.over then going = true end end
        if not going then j.done = true end
        if text == 'No answer.' then windower.add_to_chat(167, ('[InvSpacePlus] %s: No answer.'):format(shown_name(who))) end
        if w.open and w.sp == j then pv.sp_draw() end
    end
    function pv.ask_slip(ids)                           -- these item ids onto their Storage Slips (on w.target)
        if demo then set_status(true, 'Demo: nothing is stored.'); return pv.decorate() end
        w.ask_id = ids[1]
        set_status(true, #ids == 1 and ('Asking %s to store %s on Storage Slip %02d (a Porter Moogle must be close)...'):format(shown_name(w.target), item_name(ids[1]), slip_of(ids[1]) or 0)
            or ('Asking %s to store %d items on their Storage Slips (a Porter Moogle must be close)...'):format(shown_name(w.target), #ids))
        if #ids > 1 then w.marked, w.marked_last = nil, nil end
        send(w.target, ('isp ss %s %s %s %s'):format(w.target, me, table.concat(ids, ','), st.slip_bag or 'sack'))
        pv.decorate()
    end
    function pv.collect_next()                          -- the next of several, once the last one is answered
        local q = w.collect_queue
        if not q or not w.open or w.target ~= q.target or #q.list == 0 then w.collect_queue = nil; return end
        local id = table.remove(q.list, 1)
        if #q.list == 0 then w.collect_queue = nil end
        collect_one(id, q.bk)
    end

    function pv.ask_gather(id, bk)
        if demo then set_status(true, 'Demo: nothing is moved.'); return pv.decorate() end
        w.ask_id = id
        set_status(true, ('Asking every character to gather %s into their %s...'):format(item_name(id), BAG_LABEL[bk]:lower()))
        pv.sp_begin('Gathering ' .. item_name(id), '*', {}, 'gathered')
        local job = w.sp
        coroutine.schedule(function()                   -- every character that moved some has answered by now
            if w.sp == job and not job.done then job.done = true; if w.open then pv.sp_draw() end end
        end, 4)
        local m = ('isp g * %s %d %s %s'):format(me, id, bk, st.wardrobes and 'w' or '-')
        windower.send_ipc_message(m)
        pv.ipc(m)
        pv.decorate()
    end

    -- the amount line under "Move to:" (a stack of more than one): click it and type a number
    local function amt_text()
        local a = pop and pop.amt
        if not a then return '' end
        if a.typing then return '  Amount: ' .. cs(TEAL) .. a.buf .. '_' .. '\\cr' end
        return '  Amount: ' .. cs(TEAL) .. (a.n and (a.n .. '/' .. a.max) or ('all ' .. a.max)) .. '\\cr'      -- teal: click to type
    end
    local function amt_refresh()
        if not (pop and P) then return end
        for _, e in ipairs(P.els) do if e.en.amt then e.en.text = amt_text(); e.t:text(e.en.text) end end
    end
    local function amt_take()                               -- what was typed so far counts too
        local a = pop and pop.amt
        if not a then return nil end
        if a.typing then
            local v = tonumber(a.buf)
            a.typing = false
            a.n = v and math.max(1, math.min(v, a.max)) or a.n
            if a.n == a.max then a.n = nil end
        end
        return a.n
    end

    -- the window's font: everything measured with the old one is forgotten
    function pv.font_set(name)
        st.font = name; fit_w = nil
        for q in pairs(own_w) do own_w[q] = nil end
        text_cw, text_h, help_w, cw_seen = {}, {}, {}, {}
        menu.cw = nil
        pv_box.refont()
        apply_change(true)
        if menu.open then menu_build() end
        if w.open then
            destroy_U(true)
            if w.cw_probe then w.cw_probe:destroy() end
            local t, fs = label(), sizes().fs
            t:font(st.font); t:size(fs); t:alpha(0); t:stroke_alpha(0)
            t:text(string.rep('M', 32)); t:pos(0, 0); t:show()
            w.cw_probe, w.cw_fs, w.cw_until = t, fs, os.clock() + 1.5
        end
    end
    function pv.win_open() return w.open end
    function pv.font_pick(x, y)                         -- each name written in its own font
        local e = {{text = 'Choose A Font', head = true}}
        for _, f in ipairs(pv.FACES) do
            e[#e + 1] = {text = f.name .. '  -  ' .. f.what, font = f.name, no_tc = true, tick = st.font == f.name, keep = true, act = function()
                if st.font ~= f.name then pv.ui_sound(true); pv.font_set(f.name) end
                pv.font_pick(x, y)
            end}
        end
        e[#e + 1] = {sep = true}
        e[#e + 1] = {text = 'Use This Font On All My Characters', act = function()
            pv.ui_sound(true); windower.send_ipc_message('isp font ' .. st.font); msg('Your other characters use ' .. st.font .. ' now too.')
        end}
        e[#e + 1] = {text = 'Back To The Settings', act = function() pv.gear(x, y) end}
        e[#e + 1] = {text = 'Close', act = function() end}
        pop = {x = x, y = y, entries = e, fonts = true}
        pv.pop_build()
    end
    function pv.font_ipc(m)                             -- one of the list's names, or nothing happens
        local n = m:match('^isp font (.+)$')
        if not n then return false end
        for _, f in ipairs(pv.FACES) do if f.name == n and st.font ~= n then pv.font_set(n) end end
        return true
    end
    -- the settings, from the Settings button: under it, unless the menu was dragged to a place of its own
    function pv.gear(x, y)
        if menu.open or os.clock() - (menu.shut_at or -9) < 0.5 then menu.shut_at = nil; return menu_close() end
        menu.at = {x = x, y = y}
        menu_open()
    end
    -- its page on FFXIAH, in your browser (the addon itself reads nothing there for this)
    function pv.ah_page(id)
        local url = ('https://www.ffxiah.com/item/%d'):format(id)
        pv.ui_sound(true)
        if not (windower.open_url and pcall(windower.open_url, url)) then msg('FFXIAH: ' .. url) end
    end
    function pv.ah_entry(id, named) return {text = named and ('Open %s On FFXIAH'):format(item_name(id)) or 'Open On FFXIAH', no_tc = true, act = function() pv.ah_page(id) end} end
    -- its page on BG Wiki, in your browser. The wiki names its pages as the game names the items (C. Palug Crown), and its
    -- search goes straight to a page of that name; without one it shows what it finds.
    function pv.wiki(id)
        local url = 'https://www.bg-wiki.com/index.php?search=' .. item_name(id):gsub('[^%w%-_%.~]', function(c) return ('%%%02X'):format(c:byte()) end)
        if pv.ui_sound then pv.ui_sound(true) end
        if not (windower.open_url and pcall(windower.open_url, url)) then msg('BG Wiki: ' .. url) end
    end
    function pv.wiki_entry(id, named) return {text = named and ('Open %s In BG Wiki'):format(item_name(id)) or 'Open In BG Wiki', no_tc = true, act = function() pv.wiki(id) end} end
    local function item_pop(it, x, y)
        local name = item_name(it.id)
        local j, p2 = listed(st.junk, it.id), listed(st.protect, it.id)
        local sp = sell_price(it.id)
        pop = {x = x, y = y, entries = {
            {text = name, head = true},
            {text = j and 'Remove from junk' or 'Add to junk', act = function()
                if j then table.remove(st.junk, j) else st.junk[#st.junk + 1] = it.id end
                save(); msg(name .. (j and ' taken off' or ' added to') .. ' the junk list.')
                if j then set_status(true, name .. ' taken off the junk list.', {list = 'junk', id = it.id, at = j}) end
            end},
            {text = p2 and 'Unprotect' or 'Protect (never drop)', act = function()
                if p2 then table.remove(st.protect, p2) else st.protect[#st.protect + 1] = it.id end
                save(); msg(name .. (p2 and ' is no longer protected.' or ' is protected: it won\'t be dropped from here.'))
                if p2 then set_status(true, name .. ' is no longer protected.', {list = 'protect', id = it.id, at = p2}) end
            end},
        }}
        do                                              -- the sell list (sold as it comes out of coffers) and the watch list
            local sl, wl = listed(st.sell, it.id), listed(st.open_watch, it.id)
            table.insert(pop.entries, 3, {text = sl and 'Remove From Sell List' or 'Add To Sell List', act = function()
                st.sell = st.sell or {}
                if sl then table.remove(st.sell, sl) else st.sell[#st.sell + 1] = it.id end
                save(); set_status(true, name .. (sl and ' taken off the sell list.' or ' added to the sell list. ' .. pv.sell_how()),
                    sl and {list = 'sell', id = it.id, at = sl} or nil)
            end})
            pop.entries[#pop.entries + 1] = {text = wl and 'Stop Watching For It' or 'Watch For It (Stop Opening Coffers)', act = function()
                st.open_watch = st.open_watch or {}
                if wl then table.remove(st.open_watch, wl) else st.open_watch[#st.open_watch + 1] = it.id end
                save(); set_status(true, name .. (wl and ' is no longer watched.' or ' is watched: opening coffers stops when one comes out.'))
            end}
            local ib = pv_box.has(it.id)
            local jb = pv_box.job()
            pop.entries[#pop.entries + 1] = {text = (ib and 'Take Out Of The Item Box' or 'Show In The Item Box') .. (jb and (' (' .. jb .. ')') or ''), act = function()
                if ib then pv_box.remove(it.id) else pv_box.add(it.id) end
                set_status(true, name .. (ib and ' is out of the Item Box.' or ' is in the Item Box: drag it where you like, right-click it for its options.'))
            end}
            pop.entries[#pop.entries + 1] = pv.wiki_entry(it.id)
            pop.entries[#pop.entries + 1] = pv.ah_entry(it.id)
        end
        if sp then table.insert(pop.entries, 2, {text = ('NPC: ~%sg each'):format(comma(sp)) .. ((it.count or 1) > 1 and ('  (%d x %s = ~%sg)'):format(it.count, comma(sp), comma(sp * it.count)) or ''), note = true}) end   -- what a shop pays
        if w.bag ~= 'recycle' and w.view == 'bag' then  -- up top, under Protect: this character gathers it into one bag
            for i, en in ipairs(pop.entries) do
                if en.text == 'Protect (never drop)' or en.text == 'Unprotect' then
                    table.insert(pop.entries, i + 1, {text = 'Gather it all into one bag...', act = function() pv.collect_pick(it.id, x, y) end})
                    local le2 = it.status == 0 and BAG_ID[ibag(it)] and pv.learn_entry(it)
                    if le2 then table.insert(pop.entries, i + 2, le2) end
                    local oe2 = it.status == 0 and BAG_ID[ibag(it)] and not WARD_BAG[ibag(it)] and pv.open_entries(it, x, y)
                    if oe2 then for k3, e3 in ipairs(oe2) do table.insert(pop.entries, i + 1 + (le2 and 1 or 0) + k3, e3) end end
                    local sn = slip_of(it.id)
                    local at2 = i + 2 + (le2 and 1 or 0) + (oe2 and #oe2 or 0)
                    local prot = listed(st.protect, it.id)
                    local ce = it.status == 0 and BAG_ID[ibag(it)] and ibag(it) ~= 'recycle' and pv.crystal_entries(it)
                    if ce then for _, e4 in ipairs(ce) do table.insert(pop.entries, at2, e4); at2 = at2 + 1 end end
                    if sn and prot then table.insert(pop.entries, at2, {text = cs(GREY) .. ('Store on Storage Slip %02d (protected)'):format(sn) .. '\\cr', note = true}); at2 = at2 + 1
                    elseif sn then table.insert(pop.entries, at2, {text = ('Store on Storage Slip %02d'):format(sn), act = function() pv.ask_slip({it.id}) end}); at2 = at2 + 1 end
                    if prot and not has_flag(it.id, 'No NPC Sale') then
                        table.insert(pop.entries, at2, {text = cs(GREY) .. 'Sell to an NPC (protected)' .. '\\cr', note = true})
                    elseif not has_flag(it.id, 'No NPC Sale') and it.status == 0 and (BAG_ID[ibag(it)] or 99) ~= 99 then
                        local sp = sell_price(it.id)
                        table.insert(pop.entries, at2, {text = 'Sell to an NPC' .. (sp and ('  (~%sg)'):format(comma(sp * (it.count or 1))) or ''),
                            act = function() pv.ask_sell({{bag = ibag(it), slot = it.slot, id = it.id, count = it.count}}) end})
                    end
                    break
                end
            end
        end
        if w.bag == 'recycle' and w.view == 'bag' then   -- items only come out of the Recycle Bin
            local e = pop.entries
            e[#e + 1] = {sep = true}
            e[#e + 1] = {text = 'Take out (to the inventory)', act = function() pv.ask_takeout(it) end}
        elseif w.view ~= 'junk' and w.view ~= 'protect' and w.view ~= 'sell' and BAG_ID[ibag(it)] then   -- move it to another of that character's bags
            local e = pop.entries
            e[#e + 1] = {sep = true}
            e[#e + 1] = {text = 'Move to:', head = true}
            if (it.count or 1) > 1 then
                pop.amt = {max = it.count, n = nil, typing = false, buf = ''}
                e[#e + 1] = {amt = true, keep = true, text = amt_text(), act = function()
                    pop.amt.typing, pop.amt.buf = true, ''
                    amt_refresh()
                end}
            end
            for _, bk in ipairs(bags_for(w.target)) do
                if bk ~= ibag(it) then
                    local f = bag_fill(w.target, bk)
                    local room = f and (f[1] >= f[2] and ('  %d/%d  full'):format(f[1], f[2]) or ('  %d/%d  (%d free)'):format(f[1], f[2], f[2] - f[1])) or ''
                    e[#e + 1] = {text = '  ' .. BAG_LABEL[bk] .. room, act = function(n) ask_move(it, bk, n) end}
                end
            end
            e[#e + 1] = {sep = true}
            e[#e + 1] = {text = 'Gather here (everyone)', act = function() pv.ask_gather(it.id, ibag(it)) end}   -- every character
        end
        pv.pop_build()
    end

    local function el_at(px, py, list, kinds)
        for i = #list, 1, -1 do
            local e = list[i]
            if (not kinds or kinds[e.kind]) and px >= e.x and px < e.x + e.w and py >= e.y and py < e.y + e.h then return e end
        end
        return nil
    end
    local function inside(g, px, py) return g and px >= g.x and px < g.x + g.w and py >= g.y and py < g.y + g.h end

    local function double(key)
        local now = os.clock()
        local is = last_up.key == key and now - last_up.t <= DOUBLE
        last_up.key, last_up.t = key, is and 0 or now
        return is
    end

    local function poof_start(it)
        if not U or not U.poof then return end
        for _, r in ipairs(U.rows) do
            if r.it and r.it.slot == it.slot and r.it.id == it.id and ibag(r.it) == ibag(it) then
                if w.poof_tail and U.cols[w.poof_tail.col] then U.cols[w.poof_tail.col].area2:hide() end
                w.poof_tail = nil
                w.poof = {col = r.col, row = r.row, t0 = os.clock()}
                w.gone = {target = w.target, bag = ibag(it), slot = it.slot, id = it.id, ends = os.clock() + 4}
                r.t:text(''); r.icon:hide()                  -- gone in a puff (the list catches up a moment later)
                layout()
                if pv.fx_drop then pv.fx_drop(it, r) end     -- ...and on into the Recycle Bin
                return
            end
        end
    end
    local function ask_drop(it, bag)
        bag = bag or ibag(it)
        if here(bag) then poof_start({slot = it.slot, id = it.id, bag = bag}) end          -- (the poof only where you can see it)
        if demo then                                    -- (it still goes on the "Dropped:" line, to see how it looks)
            if not w.dlog or w.dlog.who ~= w.target then w.dlog = {who = w.target, list = {}} end
            w.dlog.list[#w.dlog.list + 1] = {id = it.id, n = it.count or 1}
            w.status = nil
            return pv.decorate()
        end
        w.ask_id = it.id
        pv.sp_cur(it.id)
        set_status(true, ('Asking %s to drop %s...'):format(shown_name(w.target), item_name(it.id)))
        w.dpend = w.dpend or {}
        w.dpend[#w.dpend + 1] = {who = w.target, id = it.id, n = it.count}
        send(w.target, ('isp d %s %s %s %d %d %d'):format(me, w.target, bag, it.slot, it.id, it.count))
        pv.decorate()
    end

    -- drop every marked item, one at a time: the next is asked for when the owner answers the last
    function pv.drop_marked()
        local list = {}
        local m = marks() or {}
        local kept = 0
        for k, e in pairs(m) do
            if e.can == false then kept = kept + 1 else list[#list + 1] = e; m[k] = nil end
        end
        if kept > 0 and #list == 0 then set_status(false, 'None of the marked items can be dropped (equipped, in use or protected). They can still be moved.'); return pv.decorate() end
        table.sort(list, function(a, b) if a.bag ~= b.bag then return a.bag < b.bag end return a.slot > b.slot end)
        if not next(m) then w.marked = nil end
        w.marked_last = nil
        if #list == 0 then return pv.decorate() end
        w.drop_queue = {target = w.target, list = list, n = #list}
        if #list > 1 then
            local ids = {}
            for _, e in ipairs(list) do ids[#ids + 1] = e.id end
            pv.sp_begin('Dropping', w.target, ids, 'dropped', function() w.drop_queue = nil end)
        end
        local first = table.remove(list, 1)
        ask_drop(first, first.bag)
        if #list > 0 or kept > 0 then set_status(true, ('Dropping %d items: %s first...%s'):format(w.drop_queue.n, item_name(first.id),
            kept > 0 and (' (%d can\'t be dropped and stay marked)'):format(kept) or '')) end
        pv.decorate()
    end
    -- the marked items go on the sell list (sold to a shop NPC as they come out of coffers); protected ones are
    -- left off, like the junk list
    function pv.marked_to_sell()
        local added, prot, seen = 0, 0, {}
        st.sell = st.sell or {}
        for _, e in pairs(marks() or {}) do
            if not seen[e.id] then
                seen[e.id] = true
                if listed(st.protect, e.id) then prot = prot + 1
                elseif not listed(st.sell, e.id) then st.sell[#st.sell + 1] = e.id; added = added + 1 end
            end
        end
        save()
        set_status(true, ('%d added to the sell list%s. %s'):format(added, prot > 0 and (' (%d protected, left off)'):format(prot) or '', pv.sell_how()))
        pv.decorate()
    end
    -- the marked items, every one not on the protect list, go on the junk list (1.60)
    function pv.marked_to_junk()
        local added, prot, seen = 0, 0, {}
        for _, e in pairs(marks() or {}) do
            if not seen[e.id] then
                seen[e.id] = true
                if listed(st.protect, e.id) then prot = prot + 1
                elseif not listed(st.junk, e.id) then st.junk[#st.junk + 1] = e.id; added = added + 1 end
            end
        end
        save()
        set_status(true, ('%d added to the junk list%s.'):format(added, prot > 0 and (' (%d protected, left off)'):format(prot) or ''))
        pv.decorate()
    end
    -- toss what's marked on every character at once (1.60): each character is sent its own list and drops its own items,
    -- one after another; this window's character goes the usual way, with the poof and the "Dropped:" line
    function pv.drop_everywhere()
        local sent, n = 0, 0
        for who, m in pairs(w.marks_by or {}) do
            if who ~= w.target then
                local parts = {}
                for _, e in pairs(m) do
                    if e.can ~= false and BAG_ID[e.bag] then parts[#parts + 1] = ('%s:%d:%d:%d'):format(e.bag, e.slot, e.id, e.count or 1) end
                end
                if #parts > 0 then
                    if not demo then send(who, ('isp dl %s %s %s'):format(me, who, table.concat(parts, ';'))) end
                    sent, n = sent + 1, n + #parts
                end
                w.marks_by[who] = nil
            end
        end
        pv.drop_marked()
        if sent > 0 then
            windower.add_to_chat(207, ('[InvSpacePlus] %s%d marked items sent to toss on %d other character%s.'):format(demo and 'Demo: nothing tossed. ' or '', n, sent, sent == 1 and '' or 's'))
        end
    end
    -- move the items marked to move: pick a bag (with its free spaces); if it can't take them all, offer to move
    -- as many as fit. They go one at a time, the next when the owner answers the last.
    local function ask_move_mark(e, bk)
        if here(e.bag) and not w.fx then fx_start({slot = e.slot, id = e.id, count = e.count, bag = e.bag}, bk, e.count) end
        if demo then set_status(true, 'Demo: nothing is moved.'); return pv.decorate() end
        pv.sp_cur(e.id)
        set_status(true, ('Asking %s to move %s x%d to the %s...'):format(shown_name(w.target), item_name(e.id), e.count, BAG_LABEL[bk]:lower()))
        send(w.target, ('isp m %s %s %s %d %d %d %s %d'):format(me, w.target, e.bag, e.slot, e.id, e.count, bk, e.count))
        pv.decorate()
    end
    local function move_list(bk)
        local list = {}
        for _, e in pairs(marks() or {}) do if e.bag ~= bk then list[#list + 1] = e end end
        table.sort(list, function(a, b) if a.bag ~= b.bag then return a.bag < b.bag end return a.slot < b.slot end)
        return list
    end
    function pv.move_start(bk, list)
        local m = marks() or {}
        for _, e in ipairs(list) do m[mark_key(e, e.bag)] = nil end
        if not next(m) then w.marked = nil end
        w.marked_last = nil
        if #list == 0 then return pv.decorate() end
        w.move_queue = {target = w.target, bk = bk, list = list, n = #list}
        if #list > 1 then
            local ids = {}
            for _, e in ipairs(list) do ids[#ids + 1] = e.id end
            pv.sp_begin('Moving to the ' .. BAG_LABEL[bk]:lower(), w.target, ids, 'moved', function() w.move_queue = nil end)
        end
        local first = table.remove(list, 1)
        ask_move_mark(first, bk)
        if #list > 0 then set_status(true, ('Moving %d items to the %s: %s first...'):format(w.move_queue.n, BAG_LABEL[bk]:lower(), item_name(first.id))) end
    end
    function pv.move_marked(bk, x, y)
        local list = move_list(bk)
        if #list == 0 then set_status(true, 'Those are already in the ' .. BAG_LABEL[bk]:lower() .. '.'); return pv.decorate() end
        local f = bag_fill(w.target, bk)
        local free = f and math.max(0, f[2] - f[1]) or #list
        if free == 0 then set_status(false, ('The %s is full.'):format(BAG_LABEL[bk]:lower())); return pv.decorate() end
        if free < #list then
            pop = {x = x, y = y, entries = {{text = ('Only %d free in the %s (%d marked)'):format(free, BAG_LABEL[bk]:lower(), #list), head = true},
                {text = ('Move %d (as many as fit)'):format(free), act = function()
                    local some = {}
                    for i = 1, free do some[i] = list[i] end
                    pv.move_start(bk, some)
                end},
                {text = 'Cancel', act = function() end}}}
            return pv.pop_build()
        end
        pv.move_start(bk, list)
    end
    function pv.move_pick(x, y)
        local n = count_kind()
        if n == 0 then return end
        pop = {x = x, y = y, entries = {{text = ('Move %d marked to'):format(n), head = true}}}
        for _, bk in ipairs(bags_for(w.target)) do
            local f = bag_fill(w.target, bk)
            local free = f and (f[2] - f[1])
            pop.entries[#pop.entries + 1] = {text = ('%s%s'):format(BAG_LABEL[bk], free and ('  ' .. free .. ' free') or ''),
                act = function() pv.move_marked(bk, x, y) end}
        end
        pv.pop_build()
    end
    -- right-click on a marked item: toss them all, or move them all to a bag (with its free spaces)
    function pv.marked_pop(x, y, wid)
        local n, nb = count_kind()
        if n == 0 then return end
        pop = {x = x, y = y, entries = {{text = ('%d marked%s'):format(n, nb > 1 and (' in ' .. nb .. ' bags') or ''), head = true},
            {text = cs(RED) .. ('Toss %d'):format(n) .. '\\cr', act = function() pv.drop_marked() end},
            (function()                                 -- marks on other characters too: all of them at once
                local others, total = 0, n
                for who, m in pairs(w.marks_by or {}) do
                    local c = 0
                    for _, e in pairs(m) do if e.can ~= false then c = c + 1 end end
                    if c > 0 and who ~= w.target then others, total = others + 1, total + c end
                end
                if others == 0 then return false end
                -- hovering it shows what goes, with icons, under each character's name
                local function detail()
                    local list = {}
                    local function add(who, m) for _, e in pairs(m or {}) do if e.can ~= false then list[#list + 1] = {who = who, id = e.id, n = e.count or 1} end end end
                    add(w.target, marks())
                    for who, m in pairs(w.marks_by or {}) do if who ~= w.target then add(who, m) end end
                    table.sort(list, function(a, b2)
                        if a.who ~= b2.who then if a.who == w.target then return true elseif b2.who == w.target then return false end return a.who < b2.who end
                        return item_name(a.id) < item_name(b2.id)
                    end)
                    return list
                end
                return {text = cs(RED) .. ('Toss all marked on every character (%d on %d)'):format(total, others + 1) .. '\\cr', act = function() pv.drop_everywhere() end, detail = detail}
            end)(),
            {text = ('Add %d to the junk list'):format(n), act = function() pv.marked_to_junk() end},
            {text = ('Add %d to the sell list'):format(n), act = function() pv.marked_to_sell() end},
            {text = 'Gather them all into one bag...', act = function()
                local ids, seen = {}, {}
                for _, m in pairs(w.marked or {}) do if not seen[m.id] then seen[m.id] = true; ids[#ids + 1] = m.id end end
                table.sort(ids)
                pv.collect_pick(ids, x, y)
            end},
            (function()                                 -- the marked ones an NPC buys
                local list, gil = {}, 0
                for _, m in pairs(w.marked or {}) do
                    if not has_flag(m.id, 'No NPC Sale') and BAG_ID[m.bag] and not WARD_BAG[m.bag] then
                        list[#list + 1] = {bag = m.bag, slot = m.slot, id = m.id, count = m.count}
                        gil = gil + (sell_price(m.id) or 0) * (m.count or 1)
                    end
                end
                if #list == 0 then return {text = cs(GREY) .. 'Sell to an NPC (none of these can be)' .. '\\cr', note = true} end
                local _, all_n, all_who = pv.sell_marks()
                return {text = ('Sell %d to an NPC%s'):format(#list, gil > 0 and ('  (~%sg)'):format(comma(gil)) or '') .. (all_n > #list and ('  (Only %s)'):format(shown_name(w.target)) or ''),
                    act = function() pv.ask_sell(list) end}
            end)(),
            (function()                                 -- and what's marked on the other characters
                local by, n2, who_n, gil = pv.sell_marks()
                if who_n < 1 or (who_n == 1 and by[w.target]) then return false end
                return {text = cs({90, 150, 255}) .. ('Sell all marked on every character (%d on %d%s)'):format(n2, who_n, gil > 0 and (', ~' .. comma(gil) .. 'g') or '') .. '\\cr',
                    act = function() pv.sell_everywhere() end, detail_col = {90, 150, 255}, detail_head = 'Will Be Sold, Each At Its Own Shop NPC', detail = function()
                        local list = {}
                        for who, l in pairs(by) do for _, e in ipairs(l) do list[#list + 1] = {who = who, id = e.id, n = e.count} end end
                        table.sort(list, function(a, b2) if a.who ~= b2.who then return a.who < b2.who end return item_name(a.id) < item_name(b2.id) end)
                        return list
                    end}
            end)(),
            (function()                                 -- the marked spell scrolls
                local list = {}
                for _, m in pairs(w.marked or {}) do
                    if BAG_ID[m.bag] and not WARD_BAG[m.bag] and pv.scroll_spell(m.id) then list[#list + 1] = {bag = m.bag, slot = m.slot, id = m.id} end
                end
                if #list == 0 then return false end
                return {text = ('Learn %d spell%s (changes job if needed, then uses them)'):format(#list, #list == 1 and '' or 's'), act = function() pv.ask_learn(list) end}
            end)(),
            (function()                                 -- the marked ones that go on a Storage Slip
                local ids, seen = {}, {}
                for _, m in pairs(w.marked or {}) do if not seen[m.id] and slip_of(m.id) then seen[m.id] = true; ids[#ids + 1] = m.id end end
                if #ids == 0 and pv.crystal_marked(w.marked) then return false end
                if #ids == 0 then return {text = cs(GREY) .. 'Store on Storage Slips (none of these go on one)' .. '\\cr', note = true} end
                table.sort(ids)
                return {text = ('Store %d on their Storage Slips'):format(#ids), act = function() pv.ask_slip(ids) end}
            end)(),
            (pv.crystal_marked(w.marked)) or false,
            {sep = true}, {text = 'Move to:', head = true}}}
        do local t = {}; for k2 = 1, table.maxn(pop.entries) do if pop.entries[k2] then t[#t + 1] = pop.entries[k2] end end; pop.entries = t end   -- (lines left out: false)
        for _, bk in ipairs(bags_for(w.target)) do
            local f = bag_fill(w.target, bk)
            local room = f and (f[1] >= f[2] and '  full' or ('  (%d free)'):format(f[2] - f[1])) or ''
            pop.entries[#pop.entries + 1] = {text = '  ' .. BAG_LABEL[bk] .. room, act = function() pv.move_marked(bk, x, y) end}
        end
        pop.entries[#pop.entries + 1] = {sep = true}
        if wid then pop.entries[#pop.entries + 1] = pv.wiki_entry(wid, true); pop.entries[#pop.entries + 1] = pv.ah_entry(wid, true) end
        pop.entries[#pop.entries + 1] = {text = 'Unmark all', act = function() w.marked, w.marked_last = nil, nil; set_status(true, 'Marks cleared.'); pv.decorate() end}
        pv.pop_build()
    end
    function pv.move_next()
        local q = w.move_queue
        if not q or not w.open or w.target ~= q.target or #q.list == 0 then w.move_queue = nil; return end
        local e = table.remove(q.list, 1)
        if #q.list == 0 then w.move_queue = nil end
        ask_move_mark(e, q.bk)
    end
    function pv.drop_next()
        local q = w.drop_queue
        if not q or not w.open or w.target ~= q.target or #q.list == 0 then w.drop_queue = nil; return end
        local it = table.remove(q.list, 1)
        if #q.list == 0 then w.drop_queue = nil end
        ask_drop(it, it.bag)
    end
    local function click_item(r)
        local it = r.it
        if not double('item' .. it.slot .. ':' .. it.id) then return end
        if w.bag == 'recycle' then return pv.ask_takeout(it) end   -- the Recycle Bin: double-click takes it out
        if true then return toggle_mark(it) end                    -- double-click: mark it (then Drop or Move)
        local _, can, why = row_info(it)
        if not can then
            set_status(false, item_name(it.id) .. ' can\'t be dropped: ' .. why .. '.')
        elseif is_marked(it) then
            return pv.drop_marked()
        else
            w.marked = marks() or {}
            w.marked_who = w.target
            w.marked[mark_key(it)] = {bag = w.bag, slot = it.slot, id = it.id, count = it.count, t = os.clock()}
            w.marked_last, w.marked_t = mark_key(it), os.clock()
            local n, nb = mark_count()
            local rex = rex_label(it.id)
            if rex then
                set_status(false, item_name(it.id) .. ' is ' .. rex .. ': marked anyway. Only drop it if you\'re sure (the Recycle Bin keeps it until you zone).')
            elseif n == 1 then
                set_status(true, 'Double-click ' .. item_name(it.id) .. ' again to drop it, double-click others to mark them too, right-click a marked one to unmark it.')
            else
                set_status(true, ('%d items marked%s: double-click any marked item to drop them all, right-click one to unmark it. Other bags keep their marks.')
                    :format(n, nb > 1 and (' in ' .. nb .. ' bags') or ''))
            end
        end
        pv.decorate()
    end

    local function show_list(which)
        w.input = nil
        if w.view == which then w.view = 'bag' else w.view = which end
        w.marked, w.junk_mark, w.hover = nil, nil, nil
        pv.render()
    end
    -- search every character for an item: each window searches its own bags and answers (isp f / isp fr)
    local function start_find(text)
        w.view, w.input = 'find', nil
        w.marked, w.junk_mark, w.hover = nil, nil, nil
        w.find = {text = text, req = tostring(math.random(100000, 999999)), rows = {}, asked = os.clock()}
        local m = ('isp f * %s %s %s'):format(me, w.find.req, text)
        windower.send_ipc_message(m)                    -- the other windows
        pv.ipc(m)                                       -- and this one
        coroutine.schedule(function() if w.open and w.view == 'find' then pv.render() end end, 1.6)
        pv.render()
    end
    function pv.find_command(text)
        if text == '' then msg('//isp find <part of an item name>'); return end
        if not w.open then pv.open(me, 'inventory') end
        start_find(text)
    end

    local function add_typed()
        local text = (w.input or ''):gsub('^%s+', ''):gsub('%s+$', '')
        if text == '' then w.input = nil; return pv.render() end
        if w.view == 'find' then return start_find(text) end
        local id, hits = find_item(text)
        if not id and #hits > 1 then id = suggest(text)[1] end      -- Enter takes the top suggestion
        if not id then
            if #hits == 0 then set_status(false, 'No item called "' .. text .. '".')
            else
                local names = {}
                for i = 1, math.min(4, #hits) do names[i] = item_name(hits[i]) end
                set_status(false, ('%d items match "%s" (%s%s). Type more of the name.'):format(#hits, text, table.concat(names, ', '), #hits > 4 and ', ...' or ''))
            end
            return pv.decorate()
        end
        local list = st[w.view]
        if listed(list, id) then set_status(false, item_name(id) .. ' is already on the list.')
        else
            list[#list + 1] = id
            save()
            set_status(true, item_name(id) .. ' added to the ' .. (LIST_WORD[w.view] or w.view) .. ' list.')
        end
        w.input = nil
        pv.render()
    end
    ------------------------------------------------------------ the progress box while storing on slips
    -- Left of the window: every piece that will be tried, with its icon and how it went, a Stop button while it
    -- works (the slip and anything brought over go back to their bags), and a summary at the end (Close).
    do
    local SP = nil
    local SP_ROWS = 20
    -- w.sp: the job the box shows. {title, verb ('stored', 'moved'...), owner ('*': every character), ids (the
    -- items, in order), state[i] ('ok' / 'no' / 'back' / 'skip'), cur (the one waiting for its answer), lines
    -- (answers as text, for jobs without a list), done, stop (a function: Stop for a job run from this window)}
    local function sp_begin(title, owner, ids, verb, stop)
        w.sp_show = nil
        w.sp = {title = title, verb = verb or 'done', owner = owner, ids = ids or {}, state = {}, lines = {}, stop = stop}
        if w.open then pv.sp_draw() end
    end
    local function sp_cur(id)                           -- the next one asked for (a job run from this window)
        local j = w.sp
        if not j or j.done or j.remote then return end
        for i2, id2 in ipairs(j.ids) do
            if id2 == id and not j.state[i2] and i2 ~= j.cur then
                j.cur = i2
                if w.open then pv.sp_draw() end         -- "now..." on its row and the Now: line straight away
                return
            end
        end
    end
    local function sp_destroy() if SP then for _, o in ipairs(SP.all) do o:destroy() end; SP = nil end end
    -- past jobs: each finished one is kept (the last 10, this session); "< Older  Newer >" at the top of the box
    -- goes through them, and right-click a tab: "Past jobs" opens the box on the last one
    w.sp_hist = w.sp_hist or {}
    function pv.sp_view() return (w.sp_show and w.sp_hist[w.sp_show]) or w.sp end
    local function sp_build()
        sp_destroy()
        SP = {all = {}, rows = {}}
        local function k(o) SP.all[#SP.all + 1] = o; return o end
        SP.bg = k(rect(st.bg.red, st.bg.green, st.bg.blue, 240))
        SP.edge = {}
        for e = 1, 4 do SP.edge[e] = k(rect(st.border.red, st.border.green, st.border.blue, 255)) end
        SP.bk = {k(rect(0, 0, 0, 255)), k(rect(0, 0, 0, 255))}
        for r = 1, SP_ROWS do SP.rows[r] = {icon = k(picture()), t = k(label())} end   -- (icons after the back: drawn over it)
        SP.head, SP.sub, SP.btn, SP.now = k(label()), k(label()), k(label()), k(label())
        SP.nav = k(label())                              -- < Older  Newer >
        SP.done = k(label())                             -- DONE, big and glowing, when the job is over
    end
    function pv.sp_draw()
        local j = pv.sp_view()
        if not j or not w.open or not geo_w then sp_destroy(); return end
        if j.done and not j.hist then                    -- finished: into the past jobs
            j.hist = true
            table.insert(w.sp_hist, 1, j)
            while #w.sp_hist > 10 do table.remove(w.sp_hist) end
            if w.sp_show then w.sp_show = w.sp_show + 1 end
        end
        if not SP then sp_build() end
        local z = sizes()
        local mh, fs, p = z.mh, z.fs, z.p
        local cw = text_cw[fs] or fs * 0.6
        local bw2 = math.max(1, math.floor(2 * z.k + 0.5))
        -- where it fits: left of the window, else right; else a wide strip along the bottom of it (or the top),
        -- the items in columns from left to right; else the wider side (names cut shorter); else the left edge
        local full = mh + p * 3 + math.floor(cw * 46)
        local ws = windower.get_windower_settings()
        local lroom, rroom = geo_w.x - 6, ws.ui_x_res - (geo_w.x + geo_w.w + 6)
        local below, above = ws.ui_y_res - (geo_w.y + geo_w.h + 6), geo_w.y - 6
        local nrows, ncols, colw = SP_ROWS, 1, nil
        local wd, x, y, ht
        local function strip(space)                     -- rows that fit in that much height (with the 4 lines round them)
            return math.floor((space - p * 2) / mh) - 4
        end
        if lroom >= full then wd, x, y = full, geo_w.x - full - 6, geo_w.y
        elseif rroom >= full then wd, x, y = full, geo_w.x + geo_w.w + 6, geo_w.y
        elseif strip(below) >= 2 or strip(above) >= 2 then
            local space = strip(below) >= 2 and below or above
            wd = geo_w.w
            colw = mh + math.floor(cw * 34)
            ncols = math.max(1, math.floor((wd - p * 2) / colw))
            nrows = math.max(1, math.min(strip(space), math.ceil(SP_ROWS / ncols)))
            ht = mh * (nrows + 4) + p * 2
            x = geo_w.x
            y = (space == below) and (geo_w.y + geo_w.h + 6) or (geo_w.y - ht - 6)
        elseif math.max(lroom, rroom) >= mh + p * 3 + math.floor(cw * 24) then
            wd = math.max(lroom, rroom)
            if lroom >= rroom then x = geo_w.x - wd - 6 else x = geo_w.x + geo_w.w + 6 end
            y = geo_w.y
        else wd, x, y = full, 0, geo_w.y end
        ht = ht or (mh * (SP_ROWS + 4) + p * 2)
        y = math.max(0, math.min(y, ws.ui_y_res - ht))
        colw = colw or (wd - p * 2)
        local cells = math.min(SP_ROWS, nrows * ncols)  -- item rows shown (left to right, then down, in a strip)
        local function cell(r)                           -- where item line r goes
            local c, rr = (r - 1) % ncols, math.floor((r - 1) / ncols)
            return x + p + c * colw, y + p + mh * (rr + 2)
        end
        local room = math.floor((wd - p * 2) / cw)          -- characters a line can hold
        local rroom2 = math.floor((colw - mh - p) / cw)      -- ... in an item's place, next to its icon
        SP.gx, SP.gy = geo_w.x, geo_w.y
        SP.area = {x = x, y = y, w = wd, h = ht}
        SP.bg:pos(x, y); SP.bg:size(wd, ht); SP.bg:show()
        local eg = {{x, y, wd, bw2}, {x, y + ht - bw2, wd, bw2}, {x, y, bw2, ht}, {x + wd - bw2, y, bw2, ht}}
        for e = 1, 4 do SP.edge[e]:pos(eg[e][1], eg[e][2]); SP.edge[e]:size(eg[e][3], eg[e][4]); SP.edge[e]:show() end
        local function put(o, tx, ty, txt)
            o:font(st.font); o:size(fs); o:text(txt)
            o:pos(tx, ty + math.floor((mh - fs * 1.45) / 2)); o:show()
        end
        local nok, nback = 0, 0
        for i2 = 1, #j.ids do
            if j.state[i2] == 'ok' then nok = nok + 1 elseif j.state[i2] == 'back' then nback = nback + 1 end
        end
        local where = j.where or {}
        local who = j.owner == '*' and 'every character' or shown_name(j.owner)
        do
            local title = j.title .. (j.done and ': done' or '')
            if #title > room then title = title:sub(1, room - 3) .. '...' end
            put(SP.head, x + p, y + p, cs(GOLD) .. title .. '\\cr' .. ((#title + #who + 2 <= room) and (cs(GREY) .. '  ' .. who .. '\\cr') or ''))
        end
        do                                              -- past jobs: < Older  Newer >  (and which one this is)
            local n, at = #w.sp_hist, w.sp_show
            local older = (at or 0) < n and not (not at and n == 1 and w.sp_hist[1] == j)
            local newer = at ~= nil
            local tag = at and (cs(GREY) .. ('past %d/%d  '):format(at, n) .. '\\cr') or ''
            local txt = tag .. cs(older and TEAL or GREY) .. '< Older' .. '\\cr' .. '  ' .. cs(newer and TEAL or GREY) .. 'Newer >' .. '\\cr'
            local tw = math.ceil(pv.un(txt) * cw)
            local nx = x + wd - p - tw
            put(SP.nav, nx, y + p + mh, txt)
            local ow = math.ceil(7 * cw)
            local ox = nx + math.ceil(pv.un(tag) * cw)
            SP.older_el = older and {x = ox, y = y + p + mh, w = ow, h = mh} or nil
            SP.newer_el = newer and {x = ox + ow + math.ceil(2 * cw), y = y + p + mh, w = ow, h = mh} or nil
        end
        local sub
        if j.subtext then sub = cs(GREEN) .. j.subtext .. '\\cr'
        elseif #j.ids > 0 then
            sub = j.done and (cs(nok > 0 and GREEN or RED) .. ('%d %s, %d not%s'):format(nok, j.verb, #j.ids - nok,
                nback > 0 and (', ' .. nback .. ' back in their bags') or '') .. '\\cr')
                or (cs(TEAL) .. ('%d of %d %s...'):format(nok, #j.ids, j.verb) .. '\\cr')
        else
            sub = cs(j.done and GREEN or TEAL) .. (j.done and ((#j.lines > 0) and 'Done.' or 'Nothing to do.') or 'Working...') .. '\\cr'
        end
        put(SP.sub, x + p, y + p + mh, sub)
        local rows = {}                                 -- {id, state} or {line}
        if #j.ids > 0 then
            if j.done then                              -- at the end: what wasn't done first
                for i2, id in ipairs(j.ids) do if j.state[i2] ~= 'ok' then rows[#rows + 1] = {id = id, s = j.state[i2], i = i2} end end
                for i2, id in ipairs(j.ids) do if j.state[i2] == 'ok' then rows[#rows + 1] = {id = id, s = 'ok', where = where[i2], i = i2} end end
            else
                for i2, id in ipairs(j.ids) do rows[#rows + 1] = {id = id, s = j.state[i2], cur = i2 == j.cur, where = where[i2], i = i2} end
            end
        else
            for _, l in ipairs(j.lines) do rows[#rows + 1] = {line = l} end
        end
        local first = 1
        if not j.done and #j.ids > 0 then               -- while working: the part being done, a few finished ones above it
            local at = #rows + 1
            for i2, r in ipairs(rows) do if not r.s then at = i2; break end end
            first = math.max(1, math.min(at - math.min(4, cells - 1), #rows - cells + 1))
        end
        SP.row_el = {}
        for r = 1, SP_ROWS do
            local row, e = SP.rows[r], r <= cells and rows[first + r - 1] or nil
            local rx, ry = cell(r)
            if e and e.i and not e.s and not e.cur and not j.done and not w.sp_show then   -- waiting: double-click takes it off
                SP.row_el[#SP.row_el + 1] = {x = rx, y = ry, w = colw, h = mh, i = e.i}
            end
            if e and e.line then
                put(row.t, rx, ry, cs(e.line.ok and GREEN or RED) .. e.line.text:sub(1, math.floor((colw - p) / cw)) .. '\\cr'); row.icon:hide()
            elseif e then
                local mark = (e.s == 'ok' and j.tail and j.tail[e.i]) and (cs(j.augs and j.augs[e.i] and GOLD or GREEN) .. '  ' .. j.tail[e.i] .. '\\cr')
                    or e.s == 'ok' and (cs(GREEN) .. '  ' .. j.verb .. (e.where and (' to the ' .. e.where) or '') .. '\\cr') or e.s == 'no' and (cs(RED) .. '  not ' .. j.verb .. '\\cr')
                    or e.s == 'back' and (cs(GREY) .. '  back in its bag' .. '\\cr') or e.s == 'skip' and (cs(GREY) .. '  skipped (stopped)' .. '\\cr')
                    or e.s == 'off' and (cs(GREY) .. '  taken off the list' .. '\\cr')
                    or (cs(e.cur and GOLD or GREY) .. (e.cur and '  now...' or '  ...') .. '\\cr')
                local slip = j.slips and slip_of(e.id)
                local nm = (j.whose and e.i and (shown_name(j.whose[e.i]) .. ': ') or '') .. item_name(e.id) .. (j.counts and j.counts[e.i] and (' x' .. j.counts[e.i]) or '')
                local tail = pv.un(mark) + (slip and 5 or 0)
                if #nm + tail > rroom2 then nm = nm:sub(1, math.max(6, rroom2 - tail - 1)) .. '.' end
                put(row.t, rx + mh, ry, (e.s and e.s ~= 'ok' and (cs(GREY) .. nm .. '\\cr') or nm)
                    .. (slip and (cs(GREY) .. (' (%02d)'):format(slip) .. '\\cr') or '') .. mark)
                local ip = icon_path(e.id)
                if ip then row.icon:path(ip); row.icon:pos(rx, ry + 2); row.icon:size(mh - 4, mh - 4); row.icon:show() else row.icon:hide() end
            else
                row.t:hide(); row.icon:hide()
            end
        end
        local more = #rows - (first + cells - 1)
        local navw = pv.un(SP.nav:text() or '') + 2
        if more > 0 then
            local add = ('   (+%d more below)'):format(more)
            if pv.un(sub) + #add + navw > room then add = ('  +%d'):format(more) end
            if pv.un(sub) + #add + navw <= room then SP.sub:text(sub .. cs(GREY) .. add .. '\\cr') end
        end
        -- what it's doing right now, just above Stop
        local nowt = j.now or (j.cur and j.ids[j.cur] and (j.title .. ': ' .. item_name(j.ids[j.cur]))) or nil
        if not j.done and nowt then put(SP.now, x + p, y + p + mh * (math.ceil(cells / ncols) + 2), cs(GOLD) .. 'Now: ' .. '\\cr' .. nowt:sub(1, math.max(10, room - 6)))   -- (y: under the item lines)
        else SP.now:hide() end
        if j.done then                                  -- DONE in the middle of the bottom line (it glows: pv.sp_pulse)
            local dfs = math.floor(fs * 1.5)
            SP.done:font(st.font); SP.done:size(dfs); SP.done:text('DONE')
            SP.done:stroke_width(2)
            SP.done:pos(x + math.floor((wd - cw * 1.5 * 4) / 2), y + p + mh * (math.ceil(cells / ncols) + 2) + math.floor((mh - dfs * 1.45) / 2))
            SP.done:show()
            SP.pulse = true
        else SP.done:hide(); SP.pulse = false end
        local by = y + p + mh * (math.ceil(cells / ncols) + 3)
        local btxt = j.done and (cs(TEAL) .. 'Close' .. '\\cr') or j.stopping and (cs(GREY) .. 'Stopping...' .. '\\cr')
            or (j.stop or j.remote) and (cs(RED) .. 'Stop' .. '\\cr' .. cs(GREY) .. ((j.remote and j.slips) and '  (puts things back)' or '  (the rest stays)') .. '\\cr')
            or (cs(GREY) .. 'Waiting for answers...' .. '\\cr')
        local can = j.done or not j.stopping and (j.stop or j.remote)
        local bp = can and pv.bpad(fs) or 0
        SP.btn_el = {x = x + p, y = by, w = can and math.min(wd - p * 2, math.ceil(pv.un(btxt) * cw) + bp * 2) or math.floor(cw * 8), h = mh}
        if can and st.btn_frames then
            local c1, c2 = j.done and {math.floor(st.border.red * 0.75), math.floor(st.border.green * 0.75), math.floor(st.border.blue * 0.75)} or {160, 60, 60},
                j.done and {math.floor(st.border.red * 0.28) + 14, math.floor(st.border.green * 0.28) + 14, math.floor(st.border.blue * 0.28) + 14} or {62, 24, 28}
            local g = SP.btn_el
            SP.bk[1]:color(c1[1], c1[2], c1[3]); SP.bk[1]:pos(g.x, g.y + 1); SP.bk[1]:size(g.w, g.h - 2); SP.bk[1]:show()
            SP.bk[2]:color(c2[1], c2[2], c2[3]); SP.bk[2]:pos(g.x + 1, g.y + 2); SP.bk[2]:size(g.w - 2, g.h - 4); SP.bk[2]:show()
        else SP.bk[1]:hide(); SP.bk[2]:hide() end
        put(SP.btn, x + p + bp, by, btxt)
    end
    function pv.sp_reply(from, ok, text)                -- an owner's answer: ticks off a job run from this window
        local j = w.sp
        if j and j.many and j.many[from] and not j.done then return pv.many_over(j, from, ok, text) end
        if not j or j.done or j.remote then return end
        if j.owner ~= '*' and j.owner ~= from then return end
        if #j.ids > 0 then
            if j.cur then
                j.state[j.cur] = ok and 'ok' or 'no'
                local dest = text:match('into the ([%w ]-)[%.%(]') or text:match('already in the ([%w ]-)[%.%(]')   -- (gathers say where)
                    or text:match('^Moved .- to the ([%w ]-)%.')                                                -- (and moves)
                if dest then j.where = j.where or {}; j.where[j.cur] = dest:gsub('%s+$', '') end
                j.cur = nil
            end
            local left = 0
            for i2 = 1, #j.ids do if not j.state[i2] then left = left + 1 end end
            if left == 0 then j.done = true end
        else
            -- tossed junk: each piece on its own line, with its icon ("Tossed Bone Chip x3, Wild Onion x12.")
            local list = j.verb == 'tossed' and j.owner ~= '*' and text:match('^Tossed (.-)%.%s*') or nil
            local byname = {}
            if list then for _, id in ipairs(st.junk or {}) do byname[item_name(id):lower()] = id end end
            local got = {}
            for part in (list or ''):gmatch('[^,]+') do
                local nm, c = part:match('^%s*(.-) x(%d+)%s*$')
                local id = nm and byname[nm:lower()]
                if id then got[#got + 1] = {id, tonumber(c)} else got = nil; break end
            end
            if got and #got > 0 then
                j.counts = {}
                for i2, q in ipairs(got) do j.ids[i2] = q[1]; j.state[i2] = 'ok'; j.counts[i2] = q[2] end
                local skipped = text:match('Skipped: (.*)$')
                if skipped then j.lines[#j.lines + 1] = {text = 'Skipped: ' .. skipped, ok = false} end
                j.done = true
            else
                j.lines[#j.lines + 1] = {text = (j.owner == '*' and (shown_name(from) .. ': ') or '') .. text, ok = ok}
                if j.owner ~= '*' then j.done = true end
            end
        end
        if w.open then pv.sp_draw() end
    end
    function pv.sp_msg(from, what, rest)                -- the owner's news while it stores on slips
        local mj = w.sp and w.sp.many and w.sp
        if mj and mj.many[from] and not mj.many[from].over then             -- selling on every character: onto that one's lines
            mj.many[from].heard = true
            local id = tonumber(rest)
            if what == 'ok' or what == 'no' then
                for i2, id2 in ipairs(mj.ids) do if id2 == id and mj.whose[i2] == from and not mj.state[i2] then mj.state[i2] = what; break end end
            elseif what == 'now' then mj.now = shown_name(from) .. ': ' .. rest end
            if w.open then pv.sp_draw() end
            return
        end
        if what == 'plan' then
            local p2, parts, ids, kind = rest:match('^(%d+) (%d+) (%S+) ?(%a*)$')
            if not p2 then return end
            if p2 == '1' or not w.sp or w.sp.owner ~= from or w.sp.done or not w.sp.remote then
                w.sp_show = nil
                w.sp = kind == 'sell' and {title = 'Selling to an NPC', verb = 'sold', owner = from, ids = {}, state = {}, lines = {}, remote = true, sell = true}
                    or kind == 'learn' and {title = 'Learning spells', verb = 'learned', owner = from, ids = {}, state = {}, lines = {}, remote = true, learn = true}
                    or kind == 'open' and {title = 'Opening', verb = 'opened', owner = from, ids = {}, state = {}, lines = {}, remote = true, open = true}
                    or kind == 'crystal' and {title = 'Storing Crystals', verb = 'stored', owner = from, ids = {}, state = {}, lines = {}, remote = true}
                    or {title = 'Storing on Storage Slips', verb = 'stored', owner = from, ids = {}, state = {}, lines = {}, remote = true, slips = true}
            end
            for id in ids:gmatch('%d+') do w.sp.ids[#w.sp.ids + 1] = tonumber(id) end
        elseif w.sp and w.sp.remote and w.sp.owner == from then
            local id = tonumber(rest)
            if what == 'ok' or what == 'no' or what == 'back' then
                for i2, id2 in ipairs(w.sp.ids) do
                    if id2 == id and not (what == 'no' and (w.sp.state[i2] == 'back' or w.sp.state[i2] == 'off')) and w.sp.state[i2] ~= 'ok' then w.sp.state[i2] = what; break end
                end
            elseif what == 'now' then w.sp.now = rest
            elseif what == 'end' then w.sp.done = true; w.sp.now = nil end
        else return end
        if w.open then pv.sp_draw() end
    end
    function pv.sp_mouse(t, x, y)                       -- true: the box had it
        if not (SP and SP.area and pv.sp_view()) then return false end
        local a = SP.area
        if x < a.x or x >= a.x + a.w or y < a.y or y >= a.y + a.h then return false end
        local function on(e) return e and x >= e.x and x < e.x + e.w and y >= e.y and y < e.y + e.h end
        if t == 2 then                                  -- double-click an item still waiting: taken off the list
            for _, e in ipairs(SP.row_el or {}) do
                if on(e) then
                    local now = os.clock()
                    if SP.dbl and SP.dbl.i == e.i and now - SP.dbl.t < 0.45 then
                        SP.dbl = nil
                        pv.sp_remove(e.i)
                    else SP.dbl = {i = e.i, t = now} end
                    return true
                end
            end
        end
        if t == 2 and on(SP.older_el) then               -- an older job
            local n = #w.sp_hist
            local at = w.sp_show or 0
            if at == 0 and w.sp and w.sp_hist[1] == w.sp then at = 1 end   -- (the one shown is already the newest past one)
            w.sp_show = math.min(n, at + 1)
            pv.sp_draw(); return true
        end
        if t == 2 and on(SP.newer_el) then               -- a newer one (back to the job going on, at the end)
            local at = (w.sp_show or 1) - 1
            w.sp_show = at >= 1 and at or nil
            if not w.sp_show and not w.sp then w.sp_show = 1 end
            pv.sp_draw(); return true
        end
        if t == 2 and SP.btn_el and x >= SP.btn_el.x and x < SP.btn_el.x + SP.btn_el.w and y >= SP.btn_el.y and y < SP.btn_el.y + SP.btn_el.h then
            local j = pv.sp_view()
            if w.sp_show then                           -- a past job: back to the current one, or closed
                w.sp_show = nil
                if w.sp and not w.sp.done then pv.sp_draw() else w.sp = nil; sp_destroy() end
            elseif j.done then w.sp = nil; sp_destroy()
            elseif j.remote and not j.stopping then
                j.stopping = true
                if j.many then for who, q in pairs(j.many) do if not q.over then send(who, ('isp sx %s %s'):format(who, me)) end end
                else send(j.owner, ('isp sx %s %s'):format(j.owner, me)) end
                pv.sp_draw()
            elseif j.stop then                          -- a job from this window: nothing more is asked for
                j.stop()
                for i2 = 1, #j.ids do if not j.state[i2] and i2 ~= j.cur then j.state[i2] = 'skip' end end
                if not j.cur then j.done = true end
                j.stop = nil; j.stopping = j.cur ~= nil
                pv.sp_draw()
            end
        end
        return t ~= 0                                    -- clicks stay here; moves still reach the game
    end
    function pv.sp_remove(i2)                           -- one item off a job's list, before its turn
        local j = w.sp
        if not j or j.done or j.state[i2] or j.cur == i2 then return end
        local id = j.ids[i2]
        if j.remote then
            local to = j.whose and j.whose[i2] or j.owner
            send(to, ('isp sq %s %s %d'):format(to, me, id))
        else
            for _, q in ipairs({w.move_queue, w.drop_queue, w.collect_queue}) do
                if q and q.list then
                    for k2, e in ipairs(q.list) do
                        if (type(e) == 'table' and e.id or e) == id then table.remove(q.list, k2); if q.n then q.n = q.n - 1 end; break end
                    end
                end
            end
        end
        j.state[i2] = 'off'
        local left = 0
        for k2 = 1, #j.ids do if not j.state[k2] then left = left + 1 end end
        if left == 0 and not j.cur and not j.remote then j.done = true end
        set_status(true, item_name(id) .. ' taken off the list.')
        pv.sp_draw()
    end
    function pv.sp_pulse()                              -- DONE breathes between gold and green, with a soft glow round it
        if not (SP and SP.pulse) then return end
        local t = (math.sin(os.clock() * 4) + 1) / 2     -- 0..1, about 0.6 s a beat
        SP.done:color(math.floor(255 - 135 * t), math.floor(215 + 25 * t), math.floor(90 + 40 * t))
        SP.done:stroke_color(math.floor(40 + 60 * t), math.floor(120 + 100 * t), math.floor(40 + 30 * t))
        SP.done:stroke_alpha(math.floor(90 + 150 * t))
    end
    function pv.sp_follow()                             -- the window moved or closed: the box goes with it
        local j = pv.sp_view()
        if j and w.open and geo_w and (not SP or SP.gx ~= geo_w.x or SP.gy ~= geo_w.y) then pv.sp_draw()
        elseif SP and not (j and w.open) then sp_destroy() end
    end
    pv.sp_begin, pv.sp_cur = sp_begin, sp_cur
    end

    ------------------------------------------------------------ a second bag window, to compare
    -- One more bag beside the window (right-click a tab: "Put in a separate window"). Asked from the owner under
    -- the name <me>#2, so it has its own live updates and the main window keeps its own. Read-only: names, icons,
    -- counts. Drag it by its title; X closes it. It closes with the main window.
    do
    local SW = nil
    local SW_ROWS, SW_COLS = 20, 4
    local function sw_destroy() if SW then for _, o in ipairs(SW.all) do o:destroy() end; SW = nil end end
    local function sw_build()
        sw_destroy()
        SW = {all = {}, rows = {}}
        local function k(o) SW.all[#SW.all + 1] = o; return o end
        SW.bg = k(rect(st.bg.red, st.bg.green, st.bg.blue, 240))
        SW.edge = {}
        for e = 1, 4 do SW.edge[e] = k(rect(st.border.red, st.border.green, st.border.blue, 255)) end
        for r = 1, SW_ROWS * SW_COLS do SW.rows[r] = {icon = k(picture()), t = k(label())} end
        SW.title, SW.x = k(label()), k(label())
    end
    function pv.side_open(target, bag)
        pv.side_close()
        w.sidewin = {target = target, bag = bag, req = tostring(math.random(100000, 999999)), got = {}}
        if demo then
            local items = {}
            for _, d in ipairs(DEMO_ITEMS) do items[#items + 1] = {slot = d[1], id = d[2], count = d[3], status = d[4]} end
            for _, it in ipairs(items) do it.bag = bag end
            w.sidewin.items, w.sidewin.count, w.sidewin.max = items, #items, 80
        else
            send(target, ('isp q %s %s %s %s'):format(me .. '#2', target, bag, w.sidewin.req))
        end
        pv.side_draw()
    end
    function pv.side_close()
        local s2 = w.sidewin
        if s2 and not demo then send(s2.target, ('isp uw %s %s'):format(me .. '#2', s2.target)) end
        w.sidewin = nil
        sw_destroy()
    end
    function pv.side_list(from, bk, req, part, parts, cnt, mx, data)
        local s2 = w.sidewin
        if not s2 or s2.target ~= from or s2.bag ~= bk or s2.req ~= req then return end
        if part == 1 then s2.got = {} end
        s2.got[part] = data
        s2.parts, s2.count, s2.max = parts, cnt, mx
        for i = 1, parts do if not s2.got[i] then return end end
        local items = {}
        for i = 1, parts do
            for e in s2.got[i]:gmatch('[^;]+') do
                local sl, id, c, stt, ibk = e:match('^(%d+),(%d+),(%d+),(%d+),?(%w*)$')
                if sl then items[#items + 1] = {slot = tonumber(sl), id = tonumber(id), count = tonumber(c), status = tonumber(stt),
                    bag = (ibk ~= '' and WARD_BAG[ibk]) and ibk or s2.bag} end   -- (each item knows its bag: marks, moves, drops work)
            end
        end
        s2.items = items
        pv.side_draw()
    end
    function pv.side_draw()
        local s2 = w.sidewin
        if not s2 or not w.open or not geo_w then sw_destroy(); return end
        if not SW then sw_build() end
        local z = sizes()
        local mh, fs, p = z.mh, z.fs, z.p
        local cw = text_cw[fs] or fs * 0.6
        local bw2 = math.max(1, math.floor(2 * z.k + 0.5))
        local items = s2.items or {}
        local longest = 12
        for _, it in ipairs(items) do longest = math.max(longest, #item_name(it.id) + (it.count > 1 and #tostring(it.count) + 2 or 0)) end
        longest = math.min(longest, 30)
        local colw = mh + math.floor(cw * (longest + 2))
        local ncol = math.max(1, math.min(SW_COLS, math.ceil(#items / SW_ROWS)))
        local wd = p * 2 + colw * ncol
        local ht = p * 3 + mh * (SW_ROWS + 1)
        local ws = windower.get_windower_settings()
        local x, y
        if s2.x then x, y = s2.x, s2.y
        else
            x, y = geo_w.x + geo_w.w + 6, geo_w.y            -- beside the window: right if it fits, else left
            if x + wd > ws.ui_x_res then x = math.max(0, geo_w.x - wd - 6) end
        end
        s2.geo = {x = x, y = y, w = wd, h = ht}
        SW.bg:pos(x, y); SW.bg:size(wd, ht); SW.bg:show()
        local eg = {{x, y, wd, bw2}, {x, y + ht - bw2, wd, bw2}, {x, y, bw2, ht}, {x + wd - bw2, y, bw2, ht}}
        for e = 1, 4 do SW.edge[e]:pos(eg[e][1], eg[e][2]); SW.edge[e]:size(eg[e][3], eg[e][4]); SW.edge[e]:show() end
        local function put(o, tx, ty, txt)
            o:font(st.font); o:size(fs); o:text(txt)
            o:pos(tx, ty + math.floor((mh - fs * 1.45) / 2)); o:show()
        end
        put(SW.title, x + p, y + p, cs(GOLD) .. shown_name(s2.target) .. '\\cr' .. cs(GREY) .. '  ' .. (BAG_LABEL[s2.bag] or s2.bag)
            .. (s2.max and ('  %d/%d'):format(s2.count or 0, s2.max) or '') .. (s2.items and '' or '   asking...') .. '\\cr')
        put(SW.x, x + wd - p - math.ceil(cw * 2), y + p, cs(TEAL) .. 'X' .. '\\cr')
        SW.x_el = {x = x + wd - p - math.ceil(cw * 3), y = y + p, w = math.ceil(cw * 3) + p, h = mh}
        SW.title_el = {x = x, y = y, w = wd - math.ceil(cw * 3) - p, h = mh + p}
        SW.els = {}
        local same = s2.target == w.target               -- (marks and moves: only for the character the main window shows)
        for r = 1, SW_ROWS * SW_COLS do
            local row, it = SW.rows[r], items[r]
            if it and r <= SW_ROWS * ncol then
                local c, rr = math.floor((r - 1) / SW_ROWS), (r - 1) % SW_ROWS
                local rx, ry = x + p + c * colw, y + p * 2 + mh * (rr + 1)
                local rex = rex_label(it.id)
                local nm = item_name(it.id)
                local marked = same and is_marked(it)
                put(row.t, rx + mh, ry, (marked and (cs(BLUE) .. '> ') or (it.status ~= 0 and cs(GREY) or '')) .. nm:sub(1, 30) .. (it.count > 1 and (' x' .. it.count) or '')
                    .. ((marked or it.status ~= 0) and '\\cr' or '') .. (rex and (' ' .. cs(RED) .. rex .. '\\cr') or ''))
                SW.els[#SW.els + 1] = {x = rx, y = ry, w = colw, h = mh, it = it}
                local ip = icon_path(it.id)
                if ip then row.icon:path(ip); row.icon:pos(rx, ry + 2); row.icon:size(mh - 4, mh - 4); row.icon:show() else row.icon:hide() end
            else
                row.t:hide(); row.icon:hide()
            end
        end
    end
    function pv.side_mouse(t, x, y)                     -- true: the second window had it
        local s2 = w.sidewin
        if not (SW and s2 and s2.geo) then return false end
        if s2.drag then
            if t == 0 then s2.x, s2.y = x - s2.drag.dx, y - s2.drag.dy; s2.dirty = true; return true end
            if t == 2 then s2.drag = nil; pv.side_draw(); return true end
        end
        local g = s2.geo
        if x < g.x or x >= g.x + g.w or y < g.y or y >= g.y + g.h then return false end
        local function on(e) return e and x >= e.x and x < e.x + e.w and y >= e.y and y < e.y + e.h end
        if t == 1 and on(SW.title_el) then s2.drag = {dx = x - g.x, dy = y - g.y}; return true end
        if t == 2 and on(SW.x_el) then pv.side_close(); return true end
        local hit
        for _, e in ipairs(SW.els or {}) do if on(e) then hit = e.it end end
        if hit and (t == 2 or t == 4) then
            if s2.target ~= w.target then                -- another character than the main window: look only
                set_status(false, 'That window shows ' .. shown_name(s2.target) .. ': open them in the main window to move things.')
                pv.decorate(); return true
            end
            if t == 2 and double('side' .. hit.bag .. ':' .. hit.slot .. ':' .. hit.id) then   -- double-click: mark it, as in the main window
                if hit.bag == 'recycle' then pv.ask_takeout(hit) else toggle_mark(hit) end
                pv.decorate(); pv.side_draw()
            elseif t == 4 then                           -- right-click: the same menus as the main window
                if is_marked(hit) then pv.marked_pop(x, y, hit.id) else item_pop(hit, x, y) end
            end
            return true
        end
        return t ~= 0
    end
    function pv.side_tick()                             -- dragged (once a frame), or the main window closed
        local s2 = w.sidewin
        if s2 and not w.open then pv.side_close() return end
        if s2 and s2.dirty and pv.frame % 2 == 0 then s2.dirty = false; pv.side_draw() end
        if s2 and SW and pv.frame % 10 == 0 then           -- the marks changed (marked or moved in the main window)
            local sig = 0
            for _ in pairs(w.marked or {}) do sig = sig + 1 end
            if sig ~= s2.msig then s2.msig = sig; pv.side_draw() end
        end
        if s2 and not s2.x and SW and s2.geo and geo_w and pv.frame % 6 == 0 then   -- not placed by hand: follows the window
            local want = geo_w.x + geo_w.w + 6
            if s2.geo.x ~= want and s2.geo.x ~= geo_w.x - s2.geo.w - 6 then pv.side_draw() end
        end
    end
    end

    function pv.open_slips()                            -- the Slips page: ask the owner what's on its slips
        w.input, w.marked, w.junk_mark, w.hover = nil, nil, nil, nil
        if w.view == 'slips' then w.view = 'bag'; return pv.render() end
        w.view = 'slips'
        if demo then
            w.slips = {req = 'demo', owner = w.target, got = true, have = {1, 7, 12}, list = {
                [1] = {bag = 'sack', ids = {16588, 18270}}, [7] = {bag = 'sack', ids = {640, 847, 4096}}, [12] = {bag = 'case', ids = {}}}}
            w.slip_sel = w.slip_sel or 7
            return pv.render()
        end
        w.slips = {req = tostring(math.random(100000, 999999)), owner = w.target, list = {}, have = {}}
        send(w.target, ('isp sl %s %s %s'):format(w.target, me, w.slips.req))
        pv.render()
    end
    function pv.slip_pick(x, y) return pv._slip_pick(x, y) end
    local function slip_pick(x, y)
        local sl = w.slips
        if not sl or not sl.got or #sl.have == 0 then return end
        pop = {x = x, y = y, entries = {{text = 'Storage Slips', head = true}}}
        for _, n in ipairs(sl.have) do
            local e = sl.list[n]
            pop.entries[#pop.entries + 1] = {text = ('%s%02d   %d stored   %s'):format(n == w.slip_sel and '> ' or '  ', n, e and #e.ids or 0,
                e and BAG_LABEL[e.bag] or ''), act = function() w.slip_sel = n; w.scroll = 0; pv.render() end}
        end
        pv.pop_build()
    end
    pv._slip_pick = slip_pick
    local function click_list_row(r)
        if w.view == 'slips' then
            if r.it.add then slip_pick(w.mx or 0, w.my or 0) end
            return
        end
        if r.it.add then
            if not w.input then w.input = '' end      -- start typing
            return pv.decorate()
        end
        if r.it.findrow then return pv.open(r.it.findrow.owner, r.it.findrow.bag) end   -- open the bag it's in
        if r.it.toggle == 'share_lists' then            -- share the lists: every window follows
            pv.share_set(not st.share_lists)
            return pv.render()
        end
        if r.it.toggle then                             -- the auto-toss switches in the junk list
            st[r.it.toggle] = not st[r.it.toggle]
            if r.it.toggle == 'sell_open' then
                if pv.ui_sound then pv.ui_sound(st.sell_open) end
                save(); set_status(true, pv.sell_open_text()); return pv.render()
            end
            if r.it.toggle == 'autotoss_all' and st.autotoss_all then st.autotoss = true end
            save()
            if st.autotoss and hooks.treasury_check then hooks.treasury_check() end
            set_status(true, 'Auto-toss junk: ' .. (st.autotoss and ('on, ' .. (st.autotoss_all and 'every carried bag' or 'inventory only')) or 'off') .. '.')
            return pv.render()
        end
        if r.it.sugg then                               -- pick a suggestion: added to the list
            local list = st[w.view]
            if listed(list, r.it.id) then set_status(false, item_name(r.it.id) .. ' is already on the list.')
            else
                list[#list + 1] = r.it.id
                save()
                set_status(true, item_name(r.it.id) .. ' added to the ' .. (LIST_WORD[w.view] or w.view) .. ' list.')
            end
            w.input = nil
            return pv.render()
        end
        if not double('list' .. r.it.id) then return end
        local list = st[w.view]
        local at = listed(list, r.it.id)
        if at then
            table.remove(list, at)
            save()
            set_status(true, item_name(r.it.id) .. ' taken off the ' .. (LIST_WORD[w.view] or w.view) .. ' list.',
                {list = w.view, id = r.it.id, at = at})
            pv.render()
        end
    end

    local function click_junk()
        if not double('junk') then return end
        if #st.junk == 0 then set_status(false, 'The junk list is empty. Right-click an item to add it.'); return pv.decorate() end
        if not w.junk_mark then
            w.junk_mark = os.clock()
            local names = {}
            for _, bk in ipairs(bags_for(w.target)) do names[#names + 1] = BAG_LABEL[bk]:lower() end
            local list = #names > 1 and (table.concat(names, ', ', 1, #names - 1) .. ' and ' .. names[#names]) or names[1]
            set_status(true, 'Double-click again to toss every junk item from ' .. shown_name(w.target) .. '\'s ' .. list .. '.')
            return pv.decorate()
        end
        w.junk_mark = nil
        if demo then set_status(true, 'Demo: nothing is dropped.'); return pv.decorate() end
        local ids = {}
        for _, id in ipairs(st.junk) do if not listed(st.protect, id) then ids[#ids + 1] = tostring(id) end end
        set_status(true, 'Asking ' .. shown_name(w.target) .. ' to toss junk...')
        pv.sp_begin('Tossing junk', w.target, {}, 'tossed')
        send(w.target, ('isp j %s %s %s%s'):format(me, w.target, table.concat(ids, ','), st.wardrobes and ' w' or ''))
        pv.decorate()
    end

    -- one step of moving the window: the pieces on show are shifted by the distance moved; nothing is
    -- rebuilt or measured (hidden ones are placed by the full layout that follows when it's let go)
    function pv.drag_step()
        if not wdrag or not wdrag.nx or not geo_w or not U then return end
        local ddx, ddy = wdrag.nx - geo_w.x, wdrag.ny - geo_w.y
        wdrag.nx, wdrag.ny = nil, nil
        if ddx == 0 and ddy == 0 then return end
        for _, o in ipairs(U.all) do
            if o:visible() then
                local ox, oy = o:pos()
                if ox then o:pos(ox + ddx, oy + ddy) end
            end
        end
        geo_w.x, geo_w.y = geo_w.x + ddx, geo_w.y + ddy
        st.peerwin.x, st.peerwin.y = geo_w.x, geo_w.y
    end

    -- the mouse: returns true when the window or a pop-up used it
    function pv.dragging() return wdrag ~= nil end
    function pv.rects()                             -- the windows open now, the top one first (for ontop.lua)
        local r = {}
        if pop and pop.geo then r[#r + 1] = pop.geo end
        if menu.open and menu.geo then r[#r + 1] = menu.geo end
        if w.open and geo_w then r[#r + 1] = geo_w end
        return r
    end
    function pv.mouse(t, x, y, delta, ctrl)
        if t == 0 then w.mx, w.my = x, y end
        if not w.open and not pop then return false end
        local over_pop = pop and P and pop.geo and inside(pop.geo, x, y)   -- an open right-click list is on top of the boxes
        if not over_pop and pv.sp_mouse(t, x, y) then return true end     -- the storing box, left of the window
        if not over_pop and pv.side_mouse(t, x, y) then return true end   -- the second bag window
        if wdrag then
            if t == 0 then
                -- moving: only remember where it should go. The mouse can report hundreds of moves a
                -- second, so the pieces are shifted once per frame (pv.tick), not once per move
                local ws = windower.get_windower_settings()
                if wdrag.sx and (math.abs(x - wdrag.sx) > 3 or math.abs(y - wdrag.sy) > 3) then wdrag.moved = true end
                wdrag.nx = math.max(0, math.min(x - wdrag.dx, ws.ui_x_res - geo_w.w))
                wdrag.ny = math.max(0, math.min(y - wdrag.dy, ws.ui_y_res - geo_w.h))
                return true
            elseif t == 2 then
                if wdrag.sx and not wdrag.moved then     -- a click on empty space, not a drag
                    wdrag = nil
                    if double('empty') and marks() then  -- double-clicked: unmark everything
                        local n = count_kind()
                        w.marked, w.marked_last = nil, nil
                        set_status(true, ('Unmarked %d item%s.'):format(n, n == 1 and '' or 's'))
                        pv.decorate()
                    end
                    return true
                end
                pv.drag_step()
                wdrag = nil; pv.align_frames = math.max(pv.align_frames or 0, 2)
                if geo_w then st.peerwin.x, st.peerwin.y = geo_w.x, geo_w.y end
                save(); layout()
                return true
            end
        end
        -- the right-click list first
        if pop and P then
            if inside(pop.geo, x, y) then
                local e = el_at(x, y, P.els)
                if t == 0 then
                    pop_hover(e and not e.en.head and e.i or nil)
                elseif t == 2 and e and e.en.act then
                    if e.en.keep then e.en.act(); return true end   -- the amount line: the list stays open
                    local act = e.en.act
                    local n = amt_take()
                    pop_close(); act(n)
                    if U then pv.render() end           -- the lists' tags may have changed
                end
                return true
            elseif t == 1 or t == 4 then
                pop_close()
                if not inside(geo_w, x, y) then return false end
            end
        end
        if not w.open or not U or not inside(geo_w, x, y) then
            if w.hover_btn then w.hover_btn = nil; if U then pv.btn_draw(); veil_push() end end
            return false
        end
        if t == 0 then
            local e = el_at(x, y, els, {item = true})
            local hv = e and e.r.it.slot or nil
            w.hover_sort = el_at(x, y, els, {sort = true}) ~= nil          -- (the inventory's Sort explains itself)
            local tbh = el_at(x, y, els, {tab = true})                     -- a bag's tab: how full it is
            w.hover_tab = tbh and tbh.bag or nil
            local hx = el_at(x, y, els, {x = true}) ~= nil
            local hb = el_at(x, y, els)
            hb = hb and (pv.BTN[hb.kind] or hb.foot) and hb.kind .. (hb.bag or '') or nil
            if hb ~= w.hover_btn or hb then local was = w.hover_btn; w.hover_btn = hb; if was or hb then pv.btn_draw(); veil_push() end end
            if hv ~= w.hover or hx ~= w.hover_x then w.hover, w.hover_x = hv, hx; pv.decorate() end
        elseif t == 1 then
            if w.input and not el_at(x, y, els, {item = true}) then w.input = nil; pv.decorate() end
            if not el_at(x, y, els, {item = true, tab = true, x = true, gear = true, junk = true, refresh = true, sellhere = true, ljunk = true, lsell = true, lprot = true, lfind = true, lslips = true, slipprev = true, slipnext = true, sliphead = true, sort = true, undo = true, undrop = true, mdrop = true, mmove = true}) then
                wdrag = {dx = x - geo_w.x, dy = y - geo_w.y, sx = x, sy = y}   -- not on anything: move the window
            end
        elseif t == 2 then
            local e = el_at(x, y, els, {item = true, tab = true, x = true, gear = true, junk = true, refresh = true, sellhere = true, ljunk = true, lsell = true, lprot = true, lfind = true, lslips = true, slipprev = true, slipnext = true, sliphead = true, sort = true, undo = true, undrop = true, mdrop = true, mmove = true})
            if e then
                if e.kind == 'x' then pv.close()
                elseif e.kind == 'gear' then
                    pv.gear(e.x + e.w, e.y + e.h + 2)
                    if menu.at then menu.at.right, menu.at.gx = true, e.x; menu_layout() end
                elseif e.kind == 'mdrop' then pv.drop_marked()
                elseif e.kind == 'mmove' then pv.move_pick(x, y)
                elseif e.kind == 'undrop' and w.undrop and w.undrop.target == w.target then     -- take back what was just dropped
                    w.undrop = nil
                    if demo then set_status(true, 'Demo: nothing is put back.')
                    else
                        set_status(true, ('Asking %s to put it back from the Recycle Bin...'):format(shown_name(w.target)))
                        send(w.target, ('isp un %s %s'):format(me, w.target))
                    end
                    pv.decorate()
                elseif e.kind == 'tab' and e.bag == 'wardrobes' then pv.ward_pick(x, y)   -- all of them, or one of 1-8
                elseif e.kind == 'tab' then if e.bag ~= w.bag or w.view ~= 'bag' then pv.open(w.target, e.bag) end
                elseif e.kind == 'sort' then
                    -- the inventory is sorted in that character's own game, by pressing its keys: a second click
                    -- confirms, so it never starts by accident
                    local now_c = os.clock()
                    local armed = w.sort_armed and w.sort_armed.bag == w.bag and w.sort_armed.who == w.target and now_c - w.sort_armed.t < 4
                    if w.bag == 'inventory' and not armed then
                        w.sort_armed = {bag = w.bag, who = w.target, t = now_c}
                        set_status(true, pv.sort_help())
                        pv.decorate()
                    elseif demo then w.sort_armed = nil; set_status(true, 'Demo: nothing is sorted.'); pv.decorate()
                    else
                        w.sort_armed = nil
                        set_status(true, ('Asking %s to sort the %s...'):format(shown_name(w.target), BAG_LABEL[w.bag]:lower()))
                        send(w.target, ('isp s %s %s %s'):format(me, w.target, w.bag))
                        pv.decorate()
                    end
                elseif e.kind == 'ljunk' then show_list('junk')
                elseif e.kind == 'lsell' then show_list('sell')
                elseif e.kind == 'undo' and w.undo then      -- put back what was just taken off a list
                    local u = w.undo
                    local list = st[u.list]
                    if not listed(list, u.id) then table.insert(list, math.min(u.at, #list + 1), u.id); save() end
                    set_status(true, item_name(u.id) .. (u.list == 'protect' and ' is protected again.' or (' is back on the ' .. (LIST_WORD[u.list] or u.list) .. ' list.')))
                    pv.render()
                elseif e.kind == 'lprot' then show_list('protect')
                elseif e.kind == 'lslips' then pv.open_slips()   -- what's on the Storage Slips
                elseif e.kind == 'sliphead' then pv.slip_pick(x, y)
                elseif e.kind == 'slipprev' or e.kind == 'slipnext' then   -- the slip before / after
                    local have, at = w.slips and w.slips.have or {}, 1
                    for i2, n2 in ipairs(have) do if n2 == w.slip_sel then at = i2 end end
                    at = ((at - 1 + (e.kind == 'slipnext' and 1 or -1)) % math.max(1, #have)) + 1
                    if have[at] then w.slip_sel, w.scroll = have[at], 0; pv.render() end
                elseif e.kind == 'lfind' then                -- the search view, ready to type
                    if w.view ~= 'find' then show_list('find') end
                    w.input = ''; pv.decorate()
                elseif e.kind == 'item' and w.view ~= 'bag' then click_list_row(e.r)
                elseif e.kind == 'refresh' then local s1, s2 = w.status, w.status_ok; pv.open(w.target, w.bag); w.status, w.status_ok = s1, s2
                elseif e.kind == 'junk' then click_junk()
                elseif e.kind == 'sellhere' then pv.ask_sellist()
                elseif e.kind == 'item' then click_item(e.r) end
            end
        elseif t == 4 then
            local tb = el_at(x, y, els, {tab = true})
            if tb and tb.bag and tb.bag ~= 'recycle' and (BAG_ID[tb.bag] or tb.bag == 'wardrobes') then pv.tab_pop(tb.bag, x, y); return true end   -- (true: the game never sees the right button, or it turns the camera)
            local e = el_at(x, y, els, {item = true})
            if e and w.view == 'bag' and is_marked(e.r.it) then pv.marked_pop(x, y, e.r.it.id)   -- a marked item: act on all the marked
            elseif e and w.view == 'bag' then item_pop(e.r.it, x, y)
            elseif e and type(e.r.it.id) == 'number' and e.r.it.id > 0 then      -- in the junk, sell, protect and find lists
                pop = {x = x, y = y, entries = {{text = item_name(e.r.it.id), head = true, no_tc = true}, pv.wiki_entry(e.r.it.id), pv.ah_entry(e.r.it.id)}}
                pv.pop_build()
            end
        elseif t == 10 and not ctrl and w.scroll_top then  -- the wheel: a long list up or down a row
            local n = math.max(0, math.min(w.scroll_top, (w.scroll or 0) + (w.across or 4) * (delta > 0 and -1 or 1)))
            if n ~= w.scroll then w.scroll = n; pv.render() end
        elseif t == 10 and ctrl then
            local n = math.max(0.6, math.min(1.8, st.peerwin.scale + (delta > 0 and 0.05 or -0.05)))
            if n ~= st.peerwin.scale then st.peerwin.scale = n; cw_seen = {}; text_h = {}; save(); layout() end
        end
        return true                                     -- nothing under the window gets the mouse
    end

    -- typing an item name: letters, digits, space and the punctuation item names use
    local KEYS = {[57] = ' ', [12] = '-', [13] = '=', [39] = ';', [40] = "'", [51] = ',', [52] = '.', [53] = '/'}
    local SHIFTED = {['='] = '+', ["'"] = '"', ['9'] = '(', ['0'] = ')', [';'] = ':', ['1'] = '!', ['/'] = '?'}
    do
        local rowsk = {{2, '1234567890'}, {16, 'qwertyuiop'}, {30, 'asdfghjkl'}, {44, 'zxcvbnm'}}
        for _, rk in ipairs(rowsk) do
            for i = 1, #rk[2] do KEYS[rk[1] + i - 1] = rk[2]:sub(i, i) end
        end
    end
    local function type_key(dik, down)
        if dik == 42 or dik == 54 then shift_down = down; return true end
        if not down then return true end
        if dik == 1 then w.input = nil
        elseif dik == 28 or dik == 156 then return add_typed()
        elseif dik == 14 then w.input = w.input:sub(1, -2)
        else
            local ch = KEYS[dik]
            if ch then
                if shift_down then ch = SHIFTED[ch] or ch:upper() end
                if #w.input < 40 then w.input = w.input .. ch end
            end
        end
        if w.view == 'junk' or w.view == 'protect' or w.view == 'sell' then pv.render() else pv.decorate() end   -- suggestions follow the typing
        return true                                     -- the game doesn't see keys while you type here
    end

    local NUMPAD = {[71] = '7', [72] = '8', [73] = '9', [75] = '4', [76] = '5', [77] = '6', [79] = '1', [80] = '2', [81] = '3', [82] = '0'}
    local function amt_key(dik, down)
        if not down then return true end
        local a = pop.amt
        if dik == 1 then a.typing = false                       -- Esc: stop typing, keep the last amount
        elseif dik == 28 or dik == 156 then amt_take()
        elseif dik == 14 then a.buf = a.buf:sub(1, -2)
        else
            local ch = NUMPAD[dik] or KEYS[dik]
            if ch and ch:match('%d') and #a.buf < 4 then a.buf = a.buf .. ch end
        end
        amt_refresh()
        return true                                     -- the game doesn't see keys while you type here
    end

    pv.find_item = find_item
    function pv.typing() return pop and (pop.on_key or pop.amt and pop.amt.typing) or w.open and w.input end
    function pv.key(dik, down)
        if pop and pop.on_key then                      -- a list that takes typing (the Item Box: Add An Item)
            local ch = KEYS[dik] or (NUMPAD[dik])
            if dik == 42 or dik == 54 then shift_down = down; return true end
            local took = pop.on_key(dik, down, ch)
            if took ~= nil then return took end
        end
        if pop and pop.amt and pop.amt.typing then return amt_key(dik, down) end
        if w.open and w.input then return type_key(dik, down) end
        if dik ~= 1 or not pv.is_open() then return false end
        if down then
            if pop then pop_close() else pv.close() end
        end
        return true
    end

    -- messages between game windows. Each is addressed to one character: only that window acts on it.
    function pv.ipc(m)
        if not st or not me then return false end
        local to, from, bk, req = m:match('^isp q (%S+) (%S+) (%w+) (%S+)$')       -- viewer asks owner for a bag
        if to then
            if from == me and (BAG_ID[bk] or bk == 'wardrobes') then
                local here = {}
                for _, b in ipairs(MH_ORDER) do if mh_here()[b] then here[#here + 1] = b end end
                send(to, ('isp mh %s %s %s'):format(to, me, #here > 0 and table.concat(here, ',') or '-'))   -- its Mog House tabs
                local wl = {}
                for _, wd in ipairs(my_wardrobes()) do wl[#wl + 1] = ('%s:%d:%d'):format(wd[1], wd[2], wd[3]) end
                send(to, ('isp wd %s %s %s'):format(to, me, #wl > 0 and table.concat(wl, ',') or '-'))     -- and its wardrobes
                send_list(to, bk, req)
                pv.watch(to, bk, req)                   -- and again whenever that bag changes, while it's shown
            end
            return true
        end
        local uto, ufrom = m:match('^isp uw (%S+) (%S+)$')
        if uto then if ufrom == me then pv.unwatch(uto) end; return true end     -- the viewer closed its window
        local rto, rfrom, rbk, rreq, part, parts, cnt, mx, data = m:match('^isp l (%S+) (%S+) (%w+) (%S+) (%d+) (%d+) (%d+) (%d+) (%S+)$')
        if rto and rto == me .. '#2' then                                        -- for the second bag window
            pv.side_list(rfrom, rbk, rreq, tonumber(part), tonumber(parts), tonumber(cnt), tonumber(mx), data)
            return true
        end
        if rto then                                                              -- owner's answer, in parts
            if rto == me and w.open and rfrom == w.target and rbk == w.bag and rreq == w.req then
                if tonumber(part) == 1 then w.got = {} end      -- a fresh copy (the owner resends when the bag changes)
                w.got[tonumber(part)] = data
                w.parts, w.count, w.max = tonumber(parts), tonumber(cnt), tonumber(mx)
                local all = true
                for i = 1, w.parts do if not w.got[i] then all = false end end
                if all then
                    local items = {}
                    for i = 1, w.parts do
                        for e in w.got[i]:gmatch('[^;]+') do
                            local sl, id, c, stt, ibk = e:match('^(%d+),(%d+),(%d+),(%d+),?(%w*)$')
                            if sl then items[#items + 1] = {slot = tonumber(sl), id = tonumber(id), count = tonumber(c), status = tonumber(stt),
                                bag = (ibk ~= '' and WARD_BAG[ibk]) and ibk or nil} end
                        end
                    end
                    -- as the owner sent them: its game's menu order (the Auto sort at its last sort, arrivals at the
                    -- bottom; exact whenever that bag's menu was opened there)
                    w.items = items
                    if not w.cw_probe then pv.render_soon() end      -- (else shown once the font is measured)
                end
            end
            return true
        end
        if m:match('^isp ls') or m:match('^isp share ') then return pv.share_ipc(m) end
        local fto, freq, ftext = m:match('^isp f %* (%S+) (%S+) (.+)$')
        if fto then handle_find(fto, freq, ftext); return true end                -- every window searches its own bags
        local rto2, rreq2, rown, rp, rps, rdata = m:match('^isp fr (%S+) (%S+) (%S+) (%d+) (%d+) (%S+)$')
        if rto2 then                                                             -- search results from one character
            if rto2 == me and w.find and w.find.req == rreq2 then
                for bk, id, c in rdata:gmatch('(%w+):(%d+):(%d+)') do
                    if BAG_ID[bk] then w.find.rows[#w.find.rows + 1] = {owner = rown, bag = bk, id = tonumber(id), count = tonumber(c)} end
                end
                local order = {}
                for i, bk in ipairs(READ_ORDER) do order[bk] = i end
                table.sort(w.find.rows, function(a, b)
                    local na, nb2 = item_name(a.id), item_name(b.id)
                    if na ~= nb2 then return na < nb2 end
                    if a.owner ~= b.owner then return a.owner < b.owner end
                    return (order[a.bag] or 0) < (order[b.bag] or 0)
                end)
                if w.open and w.view == 'find' then pv.render() end
            end
            return true
        end
        local gto, gid, gbag, gw = m:match('^isp g %* (%S+) (%d+) (%w+) ([w%-])$')
        if gto then                                                              -- every window gathers its own copies
            if BAG_ID[gbag] then handle_gather(gto, tonumber(gid), gbag, gw == 'w') end
            return true
        end
        local sswho, ssto, ssids, ssbag = m:match('^isp ss (%S+) (%S+) ([%d,]+) ?(%w*)$')
        if sswho then                                                            -- onto the Storage Slips
            if sswho == me then
                local l = {}
                for id in ssids:gmatch('%d+') do l[#l + 1] = tonumber(id) end
                pv.slip_bag_req = ssbag ~= '' and ssbag or nil
                handle_slipstore(ssto, l)
            end
            return true
        end
        local agwho, agto, agbk, agslot, agid = m:match('^isp aug (%S+) (%S+) (%w+) (%d+) (%d+)$')
        if agwho then                                                            -- an item's augments (for the hover)
            if agwho == me and BAG_ID[agbk] then
                local list = {}
                local it = windower.ffxi.get_items(BAG_ID[agbk], tonumber(agslot))
                if it and it.id == tonumber(agid) then
                    local okx, ext = pcall(require, 'extdata')
                    local okd, d = false, nil
                    if okx and ext then okd, d = pcall(ext.decode, it) end
                    if okd and type(d) == 'table' then
                        for _, a in ipairs(d.augments or {}) do
                            a = tostring(a or '')
                            if a ~= '' and a ~= 'none' and a:lower() ~= 'none' then list[#list + 1] = a:gsub('|', '/') end
                        end
                        if d.path then list[#list + 1] = 'Path: ' .. tostring(d.path) end
                        if d.rank then list[#list + 1] = 'Rank ' .. tostring(d.rank) end
                    end
                end
                send(agto, ('isp augr %s %s %s %s %s %s'):format(agto, me, agbk, agslot, agid, #list > 0 and table.concat(list, '|') or '-'))
            end
            return true
        end
        local arto, arfrom, arbk, arslot, arid, artext = m:match('^isp augr (%S+) (%S+) (%w+) (%d+) (%d+) (.+)$')
        if arto then
            if arto == me then pv.aug_got(arfrom, arbk, tonumber(arslot), tonumber(arid), artext) end
            return true
        end
        local lnwho, lnto = m:match('^isp sblearn (%S+) (%S+)$')
        if lnwho then                                                            -- learn how to buy a slip
            if lnwho == me then pv.sb_learn(lnto) end
            return true
        end
        local sqwho, sqfrom, sqid = m:match('^isp sq (%S+) (%S+) (%d+)$')
        if sqwho then                                                            -- one item off the slip / selling list
            if sqwho == me then pv.job_drop(tonumber(sqid)); pv.learn_drop(tonumber(sqid)) end
            return true
        end
        local sxwho, sxfrom = m:match('^isp sx (%S+) (%S+)$')
        if sxwho then                                                            -- Stop, from the progress box
            if sxwho == me then pv.slip_stop(sxfrom); pv.cry_stop(sxfrom); pv.sell_stop(sxfrom); pv.learn_stop(sxfrom); pv.open_stop(sxfrom) end
            return true
        end
        local spto, spfrom, spwhat, sprest = m:match('^isp sp (%S+) (%S+) (%a+) ?(.*)$')
        if spto then                                                             -- how the storing goes
            if spto == me then pv.sp_msg(spfrom, spwhat, sprest) end
            return true
        end
        local cywho, cyto, cywhat, cyq = m:match('^isp cry (%S+) (%S+) ([%w,]+) ?(q?)$')
        if cywho then                                                            -- crystals to the Ephemeral Moogle
            if cywho == me or cywho == '*' then pv.handle_crystal(cyto, cywhat, cyq == 'q') end
            return true
        end
        local slwho, slto = m:match('^isp sellist (%S+) (%S+)$')
        if slwho then                                                            -- Sell Here: the sell list to the NPC
            if slwho == me then pv.handle_sellist(slto) end
            return true
        end
        local oswho, osfrom, osp, osparts, oshead, osbody = m:match('^isp osum (%S+) (%S+) (%d+) (%d+) (%S+) (%S+)$')
        if oswho then                                                            -- what came out of the coffers: the summary box
            if oswho == me then pv.open_summary(osfrom, tonumber(osp), tonumber(osparts), oshead, osbody == '-' and '' or osbody) end
            return true
        end
        local opwho, opto, opid, opn, opmode = m:match('^isp open (%S+) (%S+) (%d+) (%d+) (%S+)$')
        if opwho then                                                            -- open these one after another
            if opwho == me or opwho == '*' then pv.handle_open(opto, tonumber(opid), tonumber(opn), opwho == '*' and (opmode:gsub('q', '') .. 'q') or opmode) end
            return true
        end
        local lewho, leto, lespec = m:match('^isp learn (%S+) (%S+) (%S+)$')
        if lewho then                                                            -- learn these spells from their scrolls
            if lewho == me then pv.handle_learn(leto, lespec) end
            return true
        end
        local sewho, seto, sep, separts, sespec = m:match('^isp sell (%S+) (%S+) (%d+) (%d+) (%S+)$')
        if sewho then                                                            -- sell these to an NPC (in parts)
            if sewho == me then
                pv.sell_parts = pv.sell_parts or {}
                if sep == '1' then pv.sell_parts[seto] = {} end
                local t = pv.sell_parts[seto] or {}
                pv.sell_parts[seto] = t
                t[#t + 1] = sespec
                if tonumber(sep) == tonumber(separts) then pv.sell_parts[seto] = nil; pv.handle_sell(seto, table.concat(t, ',')) end
            end
            return true
        end
        local slwho, slto, slreq = m:match('^isp sl (%S+) (%S+) (%S+)$')
        if slwho then                                                            -- what's on the slips
            if slwho == me then handle_sliplist(slto, slreq) end
            return true
        end
        local shto, shfrom, shreq, shlist = m:match('^isp slh (%S+) (%S+) (%S+) (%S+)$')
        if shto then                                                             -- the slips that character has
            if shto == me and w.slips and w.slips.req == shreq and w.slips.owner == shfrom then
                w.slips.got, w.slips.have = true, {}
                for n, bk in shlist:gmatch('(%d+):(%w+)') do
                    n = tonumber(n)
                    w.slips.have[#w.slips.have + 1] = n
                    w.slips.list[n] = w.slips.list[n] or {bag = bk, ids = {}, parts = {}}
                    w.slips.list[n].bag = bk
                end
                if not w.slip_sel or not w.slips.list[w.slip_sel] then w.slip_sel = w.slips.have[1] end
                if w.open and w.view == 'slips' then pv.render_soon() end
            end
            return true
        end
        local srto, srfrom, srreq, srn, srcap, srp, srparts, srids = m:match('^isp slr (%S+) (%S+) (%S+) (%d+) (%d+) (%d+) (%d+) (%S+)$')
        if srto then                                                             -- one slip's pieces (a part)
            if srto == me and w.slips and w.slips.req == srreq and w.slips.owner == srfrom then
                local n = tonumber(srn)
                local e = w.slips.list[n] or {bag = '?', ids = {}, parts = {}}
                w.slips.list[n] = e
                e.cap, e.parts[tonumber(srp)], e.nparts = tonumber(srcap), srids, tonumber(srparts)
                local ids = {}
                for p2 = 1, e.nparts do for id in (e.parts[p2] or ''):gmatch('%d+') do ids[#ids + 1] = tonumber(id) end end
                e.ids = ids
                if w.open and w.view == 'slips' and n == w.slip_sel then pv.render_soon() end
            end
            return true
        end
        local sbwho, sbto, sbbag, sbto_bag = m:match('^isp sb (%S+) (%S+) (%w+) ?(%w*)$')
        if sbwho then                                                            -- everything in one bag onto the slips
            if sbwho == me then
                pv.slip_bag_req = sbto_bag ~= '' and sbto_bag or nil
                local bags, ids_from = {}, nil
                if sbbag == 'all' or sbbag == 'event' then bags = slip_reach(true); ids_from = {0}; for _, b in ipairs(bags) do ids_from[#ids_from + 1] = b end   -- (the wardrobes: an option of their own)
                elseif sbbag == 'wardrobes' then for _, wd in ipairs(my_wardrobes()) do bags[#bags + 1] = BAG_ID[wd[1]] end
                elseif BAG_ID[sbbag] then bags = {BAG_ID[sbbag]} end
                local l = {}
                for _, b in ipairs(ids_from or bags) do
                    for _, it in ipairs(windower.ffxi.get_items(b) or {}) do
                        if type(it) == 'table' and (it.id or 0) > 0 and it.status == 0 then
                            local r = sbbag == 'event' and item(it.id)        -- event items: gear you can wear from level 1
                            if sbbag ~= 'event' or (r and r.level == 1 and r.slots) then l[#l + 1] = it.id end
                        end
                    end
                end
                if #bags == 0 then reply(sbto, false, 'That bag can\'t be reached here.')
                else handle_slipstore(sbto, l, bags, sbbag == 'all' and 'bags you can reach here'
                    or sbbag == 'event' and 'bags you can reach here (event items)' or (BAG_LABEL[sbbag] or sbbag):lower()) end
            end
            return true
        end
        local g1who, g1to, g1id, g1bag, g1w = m:match('^isp g1 (%S+) (%S+) (%d+) (%w+) ([w%-])$')
        if g1who then                                                            -- one character: all of it into one bag
            if g1who == me and (BAG_ID[g1bag] or g1bag == 'most') then handle_gather(g1to, tonumber(g1id), g1bag, g1w == 'w', true) end
            return true
        end
        local cto, cfrom, cv = m:match('^isp bc (%S+) (%S+) (%S+)$')
        if cto then                                                              -- how full the owner's bags are
            if cto == me then
                local t = {}
                for bk, c, mx in cv:gmatch('(%w+):(%d+):(%d+)') do t[bk] = {tonumber(c), tonumber(mx)} end
                bc_of[cfrom] = t
                if w.open and w.target == cfrom and not pop then pv.render_soon() end
            end
            return true
        end
        local wto, wfrom, wv = m:match('^isp wd (%S+) (%S+) (%S+)$')
        if wto then                                                              -- owner lists its unlocked wardrobes
            if wto == me then
                local t = {}
                for bk, c, mx in wv:gmatch('(%w+):(%d+):(%d+)') do
                    if WARD_BAG[bk] then t[#t + 1] = {bk, tonumber(c), tonumber(mx)} end
                end
                wd_of[wfrom] = t
            end
            return true
        end
        local hto, hfrom, hv = m:match('^isp mh (%S+) (%S+) (%S+)$')
        if hto then                                                              -- owner says which Mog House bags it can use
            if hto == me then
                local ok = {}
                for b in hv:gmatch('%w+') do if MH_BAG[b] then ok[b] = true end end
                mh_of[hfrom] = ok
            end
            return true
        end
        local dto, dfrom, dbk, slot, id, c = m:match('^isp d (%S+) (%S+) (%w+) (%d+) (%d+) (%d+)$')
        if dto then                                                              -- viewer asks owner to drop
            if dfrom == me and BAG_ID[dbk] then handle_drop(dto, dbk, tonumber(slot), tonumber(id), tonumber(c)) end
            return true
        end
        local lto, lfrom, llist = m:match('^isp dl (%S+) (%S+) (%S+)$')
        if lto then                                                              -- viewer asks owner to drop a whole list (marked on every character)
            if lfrom == me then
                local q = {}
                for b, sl, i, c in llist:gmatch('(%w+):(%d+):(%d+):(%d+)') do if BAG_ID[b] then q[#q + 1] = {b, tonumber(sl), tonumber(i), tonumber(c)} end end
                table.sort(q, function(a, b2) if a[1] ~= b2[1] then return a[1] < b2[1] end return a[2] > b2[2] end)   -- (last slots first: the others don't move)
                for k, e in ipairs(q) do coroutine.schedule(function() handle_drop(lto, e[1], e[2], e[3], e[4]) end, (k - 1) * 0.9) end
            end
            return true
        end
        local uto, ufrom = m:match('^isp un (%S+) (%S+)$')                    -- put back what was just dropped
        if uto then
            if ufrom == me then handle_undrop(uto) end
            return true
        end
        local tto, tfrom, tslot, tid, tc = m:match('^isp t (%S+) (%S+) (%d+) (%d+) (%d+)$')
        if tto then                                                              -- viewer asks owner to take an item out of its Recycle Bin
            if tfrom == me then handle_takeout(tto, tonumber(tslot), tonumber(tid), tonumber(tc)) end
            return true
        end
        local mto, mfrom, mbk, mslot, mid, mc, mtg, mn = m:match('^isp m (%S+) (%S+) (%w+) (%d+) (%d+) (%d+) (%w+) ?(%d*)$')
        if mto then                                                              -- viewer asks owner to move (some of) a stack
            if mfrom == me and BAG_ID[mbk] and BAG_ID[mtg] and mbk ~= mtg then
                handle_move(mto, mbk, tonumber(mslot), tonumber(mid), tonumber(mc), mtg, tonumber(mn))
            end
            return true
        end
        local sto, sfrom, sbk = m:match('^isp s (%S+) (%S+) (%w+)$')
        if sto then                                                              -- viewer asks owner to sort a bag
            if sfrom == me and BAG_ID[sbk] then handle_sort(sto, sbk) end
            return true
        end
        local jto, jfrom, ids, jw = m:match('^isp j (%S+) (%S+) ([%d,]+) ?(w?)$')
        if jto then                                                              -- viewer asks owner to toss junk
            if jfrom == me then
                local list = {}
                for n in ids:gmatch('%d+') do list[#list + 1] = tonumber(n) end
                toss_junk(jto, list, jw == 'w')
            end
            return true
        end
        local ato, afrom, ok, text = m:match('^isp r (%S+) (%S+) (%a+) (.*)$')
        if ato then                                                              -- owner's result
            if ato == me then
                windower.add_to_chat(ok == 'ok' and 207 or 167, ('[InvSpacePlus] %s: %s'):format(shown_name(afrom), text))
                pv.sp_reply(afrom, ok == 'ok', text)
                if w.open and afrom == w.target then
                    if ok ~= 'ok' and w.gone then w.gone = nil; pv.render() end   -- it wasn't dropped after all
                    set_status(ok == 'ok', text)
                    -- a drop's answer: onto the running "Dropped:" line (the oldest drop asked for is the one answered)
                    local isdrop = text:match('^Dropped ') or text:match('^Took .- and dropped it')
                    if isdrop or (ok ~= 'ok' and w.dpend and w.dpend[1] and w.dpend[1].who == afrom) then
                        local q = w.dpend and w.dpend[1]
                        if q and q.who == afrom then table.remove(w.dpend, 1) end
                        if ok == 'ok' and q and q.who == afrom then
                            if not w.dlog or w.dlog.who ~= afrom then w.dlog = {who = afrom, list = {}} end
                            local l = w.dlog.list
                            l[#l + 1] = {id = q.id, n = tonumber(text:match(' x(%d+)')) or q.n}
                            while #l > 40 do table.remove(l, 1) end
                            w.status = nil                -- the line shows it
                        end
                    elseif ok == 'ok' and text:match('^Put back') and w.dlog and w.dlog.who == afrom then
                        table.remove(w.dlog.list)         -- put back: off the line again
                    end
                    if ok == 'ok' and (text:match('^Dropped') or text:match('^Tossed')) then w.undrop = {target = afrom}
                    elseif text:match('^Put back') or text:match('^Nothing put back') then w.undrop = nil end
                    if w.drop_queue then coroutine.schedule(function() pv.drop_next() end, 0.1) end   -- the next marked item
                    if w.move_queue then coroutine.schedule(function() pv.move_next() end, 0.05) end
                    if w.collect_queue then coroutine.schedule(function() pv.collect_next() end, 0.05) end
                    w.ref_need = true                 -- a new list a moment later: one for many answers close together
                    if not w.ref_on then
                        w.ref_on = true
                        local function again()
                            w.ref_on = nil
                            if not w.ref_need or not w.open then w.ref_need = nil; return end
                            w.ref_need = nil
                            local keep_status, keep_ok = w.status, w.status_ok
                            request(w.target, w.bag); w.status, w.status_ok = keep_status, keep_ok; pv.decorate()
                        end
                        coroutine.schedule(again, 0.8)
                    end
                    pv.decorate()
                end
            end
            return true
        end
        return false
    end

    -- //isp junk|protect add|remove|list <item name or id>
    function pv.list_command(which, sub, text)
        local list = st[which]
        local function find(t)
            local id = tonumber(t)
            if id then return id end
            if not res_items then item(1) end
            local low, hits = t:lower(), {}
            for rid, r in pairs(res_items) do
                if r.en and r.en:lower() == low then return rid end
                if r.en and r.en:lower():find(low, 1, true) then hits[#hits + 1] = rid end
            end
            if #hits == 1 then return hits[1] end
            return nil, #hits
        end
        if sub == 'list' or sub == '' then
            if #list == 0 then msg(('The %s list is empty.'):format(which)); return end
            local names = {}
            for _, id in ipairs(list) do names[#names + 1] = item_name(id) end
            msg(('%s: %s'):format(which == 'junk' and 'Junk' or 'Protected', table.concat(names, ', ')))
            return
        end
        if sub ~= 'add' and sub ~= 'remove' and sub ~= 'rm' then
            msg(('//isp %s add <item> | remove <item> | list'):format(which)); return
        end
        local id, n = find(text)
        if not id then msg(n and n > 1 and ('%d items match "%s": type more of the name.'):format(n, text) or ('No item called "' .. text .. '".')); return end
        local at = listed(list, id)
        if sub == 'add' then
            if at then msg(item_name(id) .. ' is already on the list.') return end
            list[#list + 1] = id
            msg(item_name(id) .. ' added to the ' .. which .. ' list.')
        else
            if not at then msg(item_name(id) .. ' isn\'t on the list.') return end
            table.remove(list, at)
            msg(item_name(id) .. ' taken off the ' .. which .. ' list.')
        end
        save()
        if w.open then pv.render() end
    end

    function pv.peer_name_at(px, py)
        if not ui or not ui.peers or not geo.sx then return nil end
        for _, e in ipairs(ui.peers) do
            if e.x and px >= e.x and px < e.x + e.w and py >= e.y and py < e.y + e.h then return e.name end
        end
        return nil
    end
end)()

pv_box.setup({st = function() return st end, me = function() return me end, demo = function() return demo end, save = save, msg = msg, cs = cs, comma = comma,
    BAGS = BAGS, CARRIED = CARRIED, texts = texts, rect = rect, picture = picture, label = label, shown_name = shown_name,
    gen = function() return ui_gen end, char_w = function(fs) return pv.char_w(fs) end, under = under_bagwin,
    panel = function() return geo end,
    under_sig = function() local b = bagwin; return b and ('%d,%d,%d,%d'):format(b.x, b.y, b.w, b.h) or '' end,
    visible = function() return st ~= nil and st.visible and not zoning and not cutscene end, zoning = function() return zoning end,
    bags_at = function() return HV.bags_at or 0 end, slips = pv.slips, icon_of = pv.icon_of, item_name = pv.item_name, wiki_entry = pv.wiki_entry, ah_entry = pv.ah_entry,
    find_item = pv.find_item, suggest = pv.suggest, sound = pv.ui_sound, pop = pv.get_pop, set_pop = pv.set_pop,
    bag_icon = function(key)
        if key == 'slips' then return pv.icon_of(29312) end                  -- (Storage Slip 01's own icon)
        if is_wardrobe(key) then key = 'wardrobe' elseif key == 'safe2' then key = 'safe' end
        local p = ICONS .. key .. '.png'
        return windower.file_exists(p) and p or nil
    end})

local function tip_update(x, y)
    if not st or not ui or press or opress or menu.mdrag or (bagwin and under_bagwin(x, y, 1, 1)) then return tip_hide() end
    local l = nil
    if in_menu(x, y) and menu.cols then
        for _, col in ipairs(menu.cols) do
            for _, e in ipairs(col) do
                if e.cur and e.x and x >= e.x and x < e.x + e.w and y >= e.y and y < e.y + e.h then l = e.cur end
            end
        end
    elseif own_at(x, y) then
        local d = orows[own_at(x, y)]
        l = d and d.cur
    elseif on_panel(x, y) then
        local i = row_at(x, y)
        l = i and rows[i] and rows[i].cur
    end
    tip_show(l, x, y)
end

-- moves (type 0) are never kept from the game: the game hides its cursor after a few seconds when it
-- stops hearing that the mouse moves, so a cursor resting over a window here used to vanish
local function moves_pass(f) return function(t, ...) local r = f(t, ...); if t == 0 then return false end; return r end end
windower.register_event('mouse', require('ontop').wrap(moves_pass(function(t, x, y, delta, blocked)
    if t == 0 then tip_update(x, y) elseif t == 1 or t == 4 then tip_hide() end
    if st and HV.mouse(t, x, y, delta) then pv_box.left(); return true end                -- the game's item: who has it
    if st and not pv_box.busy() and not (menu.open and not pv.get_pop() and (menu.mdrag or menu.press or in_menu(x, y)))      -- (the settings menu lies over the window)
        and pv.mouse(t, x, y, delta, ctrl_down) then
        if menu.open and (t == 1 or t == 4) then menu_close(); menu.shut_at = os.clock() end      -- (a click beside the menu closes it)
        pv_box.left(); return true
    end     -- another character's bag window
    if not st or not ui then return end
    if not (menu.open and (menu.mdrag or menu.press or in_menu(x, y))) and not press and not opress
        and pv_box.mouse(t, x, y, delta, ctrl_down, blocked) then       -- the Item Box
        if menu.open and (t == 1 or t == 4) then menu_close() end
        return true
    end
    if menu.open then
        local function on_x(px, py)
            local g = menu.xgeo
            return g and px >= g.x and px < g.x + g.w and py >= g.y and py < g.y + g.h
        end
        if menu.mdrag then                               -- moving the menu
            if t == 0 then
                local mp = mpos()
                mp.x, mp.y = math.max(0, x - menu.mdrag.dx), math.max(0, y - menu.mdrag.dy)   -- -1 would mean 'beside the panel'
                local now = os.clock()
                if now - (menu.mdrag.t or 0) >= 0.02 then menu.mdrag.t = now; menu_layout() end
                return true
            elseif t == 2 then
                menu.mdrag = nil
                local mp = mpos()
                mp.x, mp.y = menu.geo.x, menu.geo.y                  -- where it ended up, kept on screen
                save(); menu_layout()
                return true
            end
        end
        if t == 2 and menu.press then                   -- left up: a click on the line it went down on
            local e, was = menu_item_at(x, y), menu.press
            menu.press = nil
            if was == 'x' and on_x(x, y) then menu_close()
            elseif e and e == was then menu_activate(e) end
            return true
        end
        if in_menu(x, y) then
            if t == 0 then
                local e = on_x(x, y) and 'x' or menu_item_at(x, y)
                if e ~= menu.hover then menu.hover = e; menu_layout() end
                return
            elseif t == 1 then
                if on_x(x, y) then menu.press = 'x'
                else
                    local e = menu_item_at(x, y)
                    if e then menu.press = e
                    else menu.mdrag = {dx = x - menu.geo.x, dy = y - menu.geo.y} end      -- not on a line: drag the menu
                end
            elseif t == 4 then menu_close()
            elseif t == 10 and ctrl_down then             -- Ctrl + wheel: the menu bigger or smaller
                local n = math.max(0.6, math.min(1.8, st.menu.scale + (delta > 0 and 0.05 or -0.05)))
                if n ~= st.menu.scale then st.menu.scale = n; menu.cw = nil; save(); menu_layout() end
            end
            return true                                  -- nothing under the menu gets its clicks or wheel
        end
        if t == 0 and menu.hover then menu.hover = nil; menu_layout() end
        if t == 1 and not on_panel(x, y) and not own_at(x, y) then menu_close() end      -- clicked elsewhere: close, and let the click through
    end
    -- right button (4 down, 5 up): the menu. Kept from the game, so it doesn't turn the camera.
    if t == 4 and on_panel(x, y) then
        local peer = pv.peer_name_at(x, y)
        if peer then pv.chooser(peer, x, y); return true end           -- a strip box: which of their bags to see
        local ri = row_at(x, y)
        local rk = ri and rows[ri] and rows[ri].key
        if rk and rk:sub(1, 4) == 'cur:' then menu_open('cpop', {l = rows[ri].cur, where = 'gil'}, x, y); return true end
        if menu.open and menu.mode == nil then menu_close() else menu.at = nil; menu_open() end
        return true
    end
    if (t == 5 or t == 6) and on_panel(x, y) then return true end
    -- a currency in a box of its own: drag it, Ctrl + wheel to resize, right-click or double-click for all currencies
    if t == 4 and own_at(x, y) then
        local d = orows[own_at(x, y)]
        if d then menu_open('cpop', {l = d.cur, where = 'own'}, x, y) end
        return true
    end
    if (t == 5 or t == 6) and own_at(x, y) then return true end
    if t == 2 and opress then
        local was, d = odrag, opress
        opress, odrag = nil, nil
        if was then save()
        else
            local now = os.clock()
            if panel_click.key == d.key and now - panel_click.t <= 0.45 then
                panel_click.key = nil
                menu_open('cur')
            else
                panel_click.key, panel_click.t = d.key, now
            end
        end
        return true
    end
    if t == 0 and opress then
        local bx = st.cur_boxes[opress.cur]
        if not bx then opress, odrag = nil, nil; return end
        if not odrag and (math.abs(x - opress.x) > 3 or math.abs(y - opress.y) > 3) then
            odrag = {dx = opress.x - bx.x, dy = opress.y - bx.y}
        end
        if odrag then bx.x, bx.y = x - odrag.dx, y - odrag.dy; dirty = true end
        return true
    end
    if t == 2 and press then                        -- left up: finish a drag
        local was_drag, at = drag, press
        press, drag = nil, nil
        if was_drag then save()
        else
            local peer = pv.peer_name_at(at.x, at.y)                    -- clicked a strip box: their inventory
            if peer then pv.open(peer, 'inventory')
            else                                                        -- double-clicked one of your own bags: yours
                local i = row_at(at.x, at.y)
                local key = i and rows[i] and rows[i].key
                local OWN_BAG = {inventory = 'inventory', satchel = 'satchel', sack = 'sack', case = 'case', total = 'inventory'}
                local now = os.clock()
                local is_cur = key and (key == 'gil' or key:sub(1, 4) == 'cur:')
                if key and (OWN_BAG[key] or is_cur) and panel_click.key == key and now - panel_click.t <= 0.45 then
                    panel_click.key = nil
                    if is_cur then menu_open('cur') else pv.open(me, OWN_BAG[key]) end
                else
                    panel_click.key, panel_click.t = key, now
                end
            end
        end
        return true
    end
    if blocked then return end
    if t == 0 then                                  -- move
        if press then
            if not drag and (math.abs(x - press.x) > 3 or math.abs(y - press.y) > 3) then
                drag = {dx = press.x - st.x, dy = press.y - st.y}
            end
            if drag then st.x, st.y = x - drag.dx, y - drag.dy; dirty = true; return true end
        end
    elseif t == 1 then                              -- left down
        local oi = not on_panel(x, y) and own_at(x, y)
        if oi then
            local d = orows[oi]
            if d and not st.locked then opress = {x = x, y = y, key = d.key, cur = d.cur} end
            return true
        end
        if not st.locked and on_panel(x, y) then press = {x = x, y = y}; return true end
    elseif t == 10 then                             -- wheel
        local oi = ctrl_down and not on_panel(x, y) and own_at(x, y)
        if oi and orows[oi] then
            local bx = orows[oi].box
            local n = math.max(14, math.min(60, (bx.size or st.size) + (delta > 0 and 1 or -1)))
            if n ~= bx.size then bx.size = n; own_w[orows[oi].key] = nil; save(); redraw() end
            return true
        end
        if ctrl_down and on_panel(x, y) then
            local n = math.max(14, math.min(60, st.size + (delta > 0 and 1 or -1)))
            if n ~= st.size then st.size = n; fit_w = nil; save(); redraw() end
            return true
        end
    end
end), {   -- ontop.lua: clicks stay with the window in use, not whatever is under it
    windows = function() return st and pv.rects() or nil end,
    panel = function(x, y) return st and ui and (on_panel(x, y) or own_at(x, y) or pv_box.over(x, y)) and true or false end,
    busy = function() return press or drag or opress or odrag or pv.dragging() or pv_box.busy() or (menu.open and (menu.mdrag or menu.press)) end,
}))

-- Ctrl held? (left 29 / right 157) - each game window only hears its own keyboard
require('keylock').watch(function() return st and (menu.open and menu.typing or pv.typing()) end)        -- keys typed into a box stay out of the game
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then ctrl_down = down end
    if st and menu.open and menu.typing and menu_type(dik, down) then return true end
    if st and pv.key(dik, down) then return true end                -- Esc closes the bag window first
    if dik == 1 and menu.open then                  -- Esc closes the menu
        if down then menu_close() end
        return true
    end
end)

windower.register_event('prerender', function()
    if not st then return end
    pv.tick()
    HV.tick()
    pv_box.tick()
    local now = os.clock()
    if now - last_poll >= 0.5 then last_poll = now; refresh(); if not (odrag or opress) then cur_share_tick() end end
    if not ui then return end
    if dirty and now - last_draw >= 0.02 then dirty = false; last_draw = now; redraw() end
    if align_frames > 0 then align_frames = align_frames - 1; align() end
    if menu.open then
        if geo.x and menu.gkey ~= ('%d,%d,%d,%d'):format(geo.x, geo.y, geo.w, geo.h) then menu_layout() end   -- the panel moved or changed size
        if (menu.align_frames or 0) > 0 then menu.align_frames = menu.align_frames - 1; menu_align() end
        if not menu.revealed and menu.reveal_at and now > menu.reveal_at then menu_reveal() end
    end

    if gil_t and now - gil_t > 4 then             -- the +/- gil note has had its time
        gil_t, gil_delta = nil, 0
        snapshot = ''
    end

    if st.pulse and st.boxes.style ~= 'off' and shown() then    -- a full bag's border pulses
        local a = math.floor(110 + 145 * math.abs(math.sin(now * 3)))
        for _, r in ipairs(ui.rows) do
            if r.full then for e = 1, 4 do r.edge[e]:alpha(a) end end
        end
    end
end)


----------------------------------------------------------------------------- the item under the game's cursor
-- When the game's item menu is open, a small box shows who has the item its cursor is on, and in which bags,
-- across all your characters (each window counts its own bags and answers). A small helper reads the game:
-- libs/_ISPMenu.dll gives the open menu's name and the item under the cursor ([FFXiMain+0x579398]+0x5A4).
HV = {box = nil, id = nil, req = nil, rows = {}, t = 0, last_check = 0}
do
    package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll'
    for _, n in ipairs({'_ISPMenu5', '_ISPMenu4', '_ISPMenu3', '_ISPMenu2', '_ISPMenu'}) do            -- newest first (the game keeps a loaded one locked)
        local ok, m = pcall(require, n)
        if ok and type(m) == 'table' and m.name then HV.mem = m; break end
    end
end
local res_items_any = nil                   -- the item list, loaded the first time it's needed
local function hv_item(id)
    if not res_items_any then
        local ok, r = pcall(require, 'resources')
        res_items_any = ok and r and r.items or {}
    end
    return res_items_any[id]
end
local HV_DEMO = {{'Aldric', {inventory = 12, satchel = 3}}, {'Brienne', {safe = 40}}, {'Cairn', {sack = 1}}}

function HV.counts(id)                      -- this character's bags: bag key -> how many of the item
    local out, any = {}, false
    local all = windower.ffxi.get_items() or {}
    for _, b in ipairs(BAGS) do
        local bag = all[b.key]
        if type(bag) == 'table' then
            for i = 1, bag.max or 80 do
                local it = bag[i]
                if type(it) == 'table' and it.id == id then out[b.key] = (out[b.key] or 0) + (it.count or 1); any = true end
            end
        end
    end
    return out, any
end
local function hv_scale() return (st.hover and st.hover.scale) or 1 end
function HV.destroy()
    if HV.box then for _, o in ipairs(HV.box.all) do o:destroy() end end
    HV.box = nil
end
function HV.hide()
    if HV.box then for _, o in ipairs(HV.box.all) do o:hide() end end
    HV.shown = false
end
function HV.lines()
    local lines = {}
    local list = {}
    for who, c in pairs(HV.rows) do list[#list + 1] = {who = who, c = c} end
    table.sort(list, function(a, b) if a.who == me then return true elseif b.who == me then return false end return a.who < b.who end)
    local total = 0
    for _, e in ipairs(list) do
        local parts = {}
        for _, b in ipairs(BAGS) do
            local n = e.c[b.key]
            if n then parts[#parts + 1] = ('%s: %s'):format(b.label, comma(n)); total = total + n end
        end
        if #parts > 0 then lines[#lines + 1] = {shown_name(e.who), table.concat(parts, '  ')} end
    end
    return lines, total
end
function HV.draw()
    if not HV.id or not st or not st.hover or not st.hover.on then return HV.hide() end
    local lines, total = HV.lines()
    local sc = hv_scale()
    local fs = math.max(7, math.floor(10 * sc + 0.5))
    local cw, lh, pad = fs * 0.62, math.floor(fs * 1.7), math.floor(6 * sc)
    local name = (hv_item(HV.id) and hv_item(HV.id).en) or ('Item ' .. HV.id)
    local title = name .. (total > 0 and ('  (%s in all)'):format(comma(total)) or '')
    if #lines == 0 then lines = {{'', os.clock() - HV.t < 1 and 'asking...' or 'none of your characters has one'}} end
    local namew = 0
    for _, l in ipairs(lines) do namew = math.max(namew, pv.un(l[1])) end
    local maxw = pv.un(title)
    for _, l in ipairs(lines) do maxw = math.max(maxw, namew + 2 + pv.un(l[2])) end
    local w = math.floor(maxw * cw) + pad * 2
    if HV.fit and HV.fit.fs == fs and HV.fit.sig == title .. #lines then w = math.max(w, HV.fit.w + pad * 2) end   -- measured
    local h = lh * (#lines + 1) + pad * 2
    local x, y = st.hover.x, st.hover.y
    if x < 0 or y < 0 then x, y = (geo.x or 500), math.max(0, (geo.y or 400) - h - 6) end
    local need = #lines + 1
    if not HV.box or HV.box.n < need then
        HV.destroy()
        local b = {all = {}, edge = {}, t = {}, n = need}
        local function keep(o) b.all[#b.all + 1] = o; return o end
        b.bg = keep(rect())
        for i = 1, 4 do b.edge[i] = keep(rect()) end
        for i = 1, need do b.t[i] = keep(label()) end
        HV.box = b
    end
    local b = HV.box
    b.x, b.y, b.w, b.h = x, y, w, h
    local bg = st.bg
    b.bg:color(bg.red, bg.green, bg.blue); b.bg:alpha(math.max(bg.alpha, 200)); b.bg:pos(x, y); b.bg:size(w, h); b.bg:show()
    local bw = (st.border.on and st.border.width) or 0
    local ed = {{x, y, w, bw}, {x, y + h - bw, w, bw}, {x, y, bw, h}, {x + w - bw, y, bw, h}}
    for i = 1, 4 do
        local e = b.edge[i]
        if bw > 0 then e:color(st.border.red, st.border.green, st.border.blue); e:alpha(st.border.alpha); e:pos(ed[i][1], ed[i][2]); e:size(ed[i][3], ed[i][4]); e:show()
        else e:hide() end
    end
    local function put(o, text, ty)
        o:font(st.font); o:size(fs); o:text(text); o:pos(x + pad, ty); o:show()
    end
    put(b.t[1], cs(GOLD) .. title .. '\\cr', y + pad)
    for i, l in ipairs(lines) do
        put(b.t[i + 1], cs(TEAL) .. l[1] .. pv.sp(namew - pv.un(l[1]) + 2) .. '\\cr' .. cs({235, 235, 235}) .. l[2] .. '\\cr', y + pad + lh * i)
    end
    for i = need + 1, b.n do b.t[i]:hide() end
    HV.shown = true
    HV.measure = {fs = fs, sig = title .. #lines, n = need, tries = 0}   -- the text's real width shows up a frame later
end
function HV.ask(id)
    HV.id, HV.rows, HV.t = id, {}, os.clock()
    HV.req = tostring(math.random(100000, 999999))
    if demo then
        for _, d in ipairs(HV_DEMO) do HV.rows[d[1]] = d[2] end
    else
        local mine, any = HV.counts(id)
        if any then HV.rows[me] = mine end
        windower.send_ipc_message(('isp hv %s %s %d'):format(me, HV.req, id))
    end
    HV.draw()
    coroutine.schedule(function() if HV.id == id then HV.draw() end end, 1.1)   -- "asking..." -> the answer
end
function HV.tick()
    -- fit the box to the text once it has been drawn (the font is wider than a guess)
    if HV.measure and HV.box and HV.shown then
        local m, mw = HV.measure, 0
        m.tries = m.tries + 1
        for i = 1, m.n do
            local ew = HV.box.t[i]:extents()
            if ew and ew > mw then mw = ew end
        end
        if mw > 0 then
            HV.measure = nil
            local pad = math.floor(6 * hv_scale())
            if mw + pad * 2 > HV.box.w then HV.fit = {fs = m.fs, sig = m.sig, w = mw + 4}; HV.draw(); HV.measure = nil end
        elseif m.tries > 30 then HV.measure = nil end
    end
    if not st or not HV.mem then return end
    local now = os.clock()
    if now - HV.last_check < 0.1 then return end
    HV.last_check = now
    local name = HV.mem.name()
    local open = name and name ~= ''
    if open then HV.read_order(name, now) end                        -- (the bag order is read even with the box off)
    if not st.hover or not st.hover.on then if HV.shown then HV.hide() end return end
    if not open then
        if HV.shown or HV.id then HV.id = nil; HV.hide() end
        HV.menu, HV.start = nil, nil
        return
    end
    local id = HV.mem.chain(0x579398, 0x5A4)
    if name ~= HV.menu then                                          -- the cursor keeps its last item: wait until it moves...
        HV.menu, HV.start = name, id
        if HV.id then HV.id = nil; HV.hide() end
    end
    local item_menu = name:find('invent') or name:find('item')       -- ...unless it's the item menu itself
    if id ~= HV.start then HV.moved = true end
    if not (item_menu or id ~= HV.start) then return end
    HV.start = -1                                                    -- from here on, follow it
    if id and id > 0 and id ~= 0xFFFF and hv_item(id) then
        if id ~= HV.id then HV.ask(id) end
    elseif HV.id then HV.id = nil; HV.hide() end
end
-- While a bag's menu is open the game keeps that bag's menu order in memory: read it, so this character's bag
-- window order is exact (the helper finds it by the bag's slot numbers). Tried once a second, and for a menu
-- where it wasn't found, not again until the menu or the bag changes.
local ORDER_BAGS = {'inventory', 'satchel', 'sack', 'case', 'safe', 'safe2', 'storage', 'locker'}
HV.ORDER_ID = {inventory = 0, satchel = 5, sack = 6, case = 7, safe = 1, safe2 = 9, storage = 2, locker = 4}
-- The menu's memory holds several lists of the bag's slots; the one the menu shows is the Auto sort as it was at
-- the last sort, with what arrived since at the bottom, so it agrees with the sort rules more than any other.
-- Each candidate gets a point for every place it matches the rules' order; the best wins if it matches enough.
function HV.best_order(bagkey, csv)
    if not HV.mem.orders then
        local one = HV.mem.order and HV.mem.order(csv)
        if not one then return nil end
        local t = {}; for v in one:gmatch('%d+') do t[#t + 1] = tonumber(v) end
        return t
    end
    local all = HV.mem.orders(csv)
    local rule = pv.rule_slots and pv.rule_slots(bagkey)
    if not all or not rule then return nil end
    local best, best_score = nil, -1
    for list in all:gmatch('[^;]+') do
        local t = {}; for v in list:gmatch('%d+') do t[#t + 1] = tonumber(v) end
        local score = 0
        for i = 1, #t do if t[i] == rule[i] then score = score + 1 end end
        if score > best_score then best, best_score = t, score end
    end
    if best and best_score >= math.max(3, math.floor(#rule * 0.3)) then return best end
    return nil
end
local NOT_BAG_MENUS = {magic = true, mgcmenu = true, ability = true, bluequip = true, blusortw = true}
function HV.read_order(name, now)
    if not HV.mem.order or NOT_BAG_MENUS[name] or now - (HV.ord_t or 0) < 1 then return end
    HV.ord_t = now
    -- looked already in this menu, and nothing moved in the bags since: the answer is still no
    if HV.ord_none and HV.ord_name == name and (HV.bags_at or -99) < HV.ord_read - 1 then return end
    HV.ord_name, HV.ord_read = name, now
    local all = {}
    for _, bk in ipairs(ORDER_BAGS) do all[bk] = windower.ffxi.get_items(HV.ORDER_ID[bk]) end
    local lists, sig = {}, {name}
    for _, bk in ipairs(ORDER_BAGS) do
        local bag = all[bk]
        if type(bag) == 'table' then
            local sl = {}
            for i = 1, bag.max or 80 do local it = bag[i]; if type(it) == 'table' and (it.id or 0) > 0 then sl[#sl + 1] = i end end
            if #sl >= 4 then lists[#lists + 1] = {bk, table.concat(sl, ',')}; sig[#sig + 1] = lists[#lists][2] end
        end
    end
    sig = table.concat(sig, '|')
    if HV.ord_none == sig then return end                            -- looked already: no list for this menu
    for _, l in ipairs(lists) do
        local slots = HV.best_order(l[1], l[2])
        if slots then
            if pv.exact_order then pv.exact_order(l[1], slots) end
            HV.ord_none = nil
            return
        end
    end
    HV.ord_none = sig
end

-- A real Sort of the inventory, done in this character's own game the way you'd do it by hand: close any menu,
-- open the item menu, numpad + (the sort choices), Auto, Up to Yes, Enter, then close the menu.
-- Every step waits for the game's menu to be the one expected (by its name); if it isn't within a moment, it
-- closes what it opened and stops (never tries again by itself).
function HV.game_sort(done)
    if HV.sorting then return done(false, 'already sorting') end
    local p = windower.ffxi.get_player()
    if not p or p.status == 4 then return done(false, 'in a cutscene') end
    HV.sorting = true
    coroutine.schedule(function()
        local function name() return HV.mem.name() or '' end
        local function key(k)
            windower.send_command('setkey ' .. k .. ' down'); coroutine.sleep(0.07)
            windower.send_command('setkey ' .. k .. ' up'); coroutine.sleep(0.08)
        end
        local function wait(want, t)
            local ends = os.clock() + (t or 1.5)
            while os.clock() < ends do
                if name() == want then return true end
                coroutine.sleep(0.05)
            end
            return false
        end
        local function close_all(n)
            for _ = 1, n do
                if name() == '' then return true end
                key('escape'); coroutine.sleep(0.25)
            end
            return name() == ''
        end
        local function finish(ok, why)
            close_all(6)
            HV.sorting = false
            done(ok, why)
        end
        if not close_all(8) then HV.sorting = false; return done(false, 'a menu wouldn\'t close') end
        -- the item menu: Ctrl+I, or else the main menu (numpad -) and its Items line
        windower.send_command('setkey ctrl down'); coroutine.sleep(0.05)
        key('i')
        windower.send_command('setkey ctrl up'); coroutine.sleep(0.05)
        if not wait('inventor', 1.2) then
            close_all(4)
            key('numpad-')
            if not wait('menuwind', 1.2) then return finish(false, 'the main menu didn\'t open') end
            -- the main menu remembers the line you last used (normally Items, from sorting by hand): one Enter
            -- there; anything else opens, it's closed and this stops (no searching through the main menu)
            key('enter')
            if not wait('inventor', 1.0) then return finish(false, 'the item menu didn\'t open (Ctrl+I, or the main menu\'s last line)') end
        end
        -- numpad + : the sort choices (Auto / Manual / Recycle Bin). The cursor starts where it was last time,
        -- so: move it, Enter, and only Auto brings up the yes/no. Anything else opened is closed back to the item
        -- menu and the next try moves the cursor differently (Up once, not at all, Up twice) - 3 tries at most.
        local chose = false
        -- The cursor starts on the line picked last time (the game remembers it), and that is remembered here
        -- too, in this character's settings: after a sort it's on Auto, so no move. If something else opens,
        -- the cursor is now on that line (Manual or Recycle Bin, both below Auto), so each next try is one Up:
        -- Recycle Bin -> Manual -> Auto. Four tries at most.
        local chose = false
        for t = 1, 4 do
            local ups = (t == 1 and st.sort_at_auto ~= false) and 0 or 1
            coroutine.sleep(0.25)
            key('numpad+')
            if not wait('itmsort2') then return finish(false, 'the sort choices didn\'t open') end
            coroutine.sleep(0.15)
            for _ = 1, ups do key('up'); coroutine.sleep(0.05) end
            key('enter')
            if wait('sortyn', 1.0) then chose = true; break end
            st.sort_at_auto = false
            -- Manual or the Recycle Bin opened: back to the item menu
            for _ = 1, 4 do
                if name() == 'inventor' then break end
                key('escape'); coroutine.sleep(0.3)
            end
            if name() ~= 'inventor' then save(); return finish(false, 'couldn\'t get back to the item menu') end
        end
        if chose then st.sort_at_auto = true end
        save()
        if not chose then return finish(false, 'couldn\'t pick Auto') end
        coroutine.sleep(0.15)
        key('up'); coroutine.sleep(0.1)                          -- Yes
        key('enter')
        if not wait('inventor') then return finish(false, 'the sort wasn\'t confirmed') end
        -- still in the item menu: read the game's new order (once the server's answer has settled the slots, so
        -- the same list twice in a row) and take it as this bag's exact order
        local last, got = nil, nil
        for _ = 1, 12 do
            coroutine.sleep(0.3)
            local all = windower.ffxi.get_items(0) or {}
            local sl = {}
            for i = 1, all.max or 80 do local it = all[i]; if type(it) == 'table' and (it.id or 0) > 0 then sl[#sl + 1] = i end end
            local t = #sl >= 4 and HV.best_order('inventory', table.concat(sl, ',')) or nil
            local now_list = t and table.concat(t, ',') or nil
            if now_list and now_list == last then got = t; break end
            last = now_list
        end
        if got then
            if pv.exact_order then pv.exact_order('inventory', got) end
            HV.log_sort(got)
        end
        finish(true)
    end, 0)
end

-- the inventory right after a real Auto sort, item by item, to check InvSpacePlus's copy of the sort rules
function HV.log_sort(slots)
    local items = windower.ffxi.get_items(0) or {}
    local out = {'== the game\'s Auto sort, ' .. os.date('%Y-%m-%d %H:%M')}
    for i, sl in ipairs(slots) do
        local it = items[sl]
        local r = type(it) == 'table' and hv_item(it.id)
        local eq = {}
        if r and type(r.slots) == 'table' then for k in pairs(r.slots) do eq[#eq + 1] = tostring(k) end end
        table.sort(eq)
        out[#out + 1] = ('%2d. slot %2d  id %5d  %-28s %-10s type %-3s lv %-3s ilv %-3s slots %s'):format(i, sl, it and it.id or 0,
            r and r.en or '?', r and r.category or '?', r and tostring(r.type) or '-', r and tostring(r.level or '-') or '-',
            r and tostring(r.item_level or '-') or '-', table.concat(eq, ','))
    end
    local f = io.open(windower.addon_path .. 'data/' .. me .. '_lastsort.txt', 'w')
    if f then f:write(table.concat(out, '\n'), '\n'); f:close() end
end
-- another window asks: how many of this item do you have?
function HV.ipc(m)
    local from, req, id = m:match('^isp hv (%S+) (%S+) (%d+)$')
    if from then
        if from ~= me then
            local c, any = HV.counts(tonumber(id))
            if any then
                local parts = {}
                for k, n in pairs(c) do parts[#parts + 1] = k .. ':' .. n end
                windower.send_ipc_message(('isp hvr %s %s %s %s'):format(from, req, me, table.concat(parts, ',')))
            end
        end
        return true
    end
    local to, rq, who, data = m:match('^isp hvr (%S+) (%S+) (%S+) (%S+)$')
    if to then
        local tid = to == me and tonumber(rq:match('^tip(%d+)$'))
        if tid then
            local c = {}
            for k, n in data:gmatch('(%w+):(%d+)') do c[k] = tonumber(n) end
            pv.tip_where(who, tid, c)
        elseif to == me and rq == HV.req then
            local c = {}
            for k, n in data:gmatch('(%w+):(%d+)') do c[k] = tonumber(n) end
            HV.rows[who] = c
            HV.draw()
        end
        return true
    end
    return false
end
-- drag to move, Ctrl + wheel to resize; clicks never go through it
function HV.mouse(t, x, y, delta)
    local b = HV.box
    if HV.drag then
        if t == 0 then st.hover.x, st.hover.y = math.max(0, x - HV.drag.dx), math.max(0, y - HV.drag.dy); HV.draw(); return true end
        if t == 2 then HV.drag = nil; save(); return true end
    end
    if not HV.shown or not b or not (x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h) then return false end
    if t == 1 then HV.drag = {dx = x - b.x, dy = y - b.y}; return true end
    if t == 10 and ctrl_down then
        st.hover.scale = math.max(0.6, math.min(2, hv_scale() + (delta > 0 and 0.05 or -0.05)))
        save(); HV.draw(); return true
    end
    return t ~= 0
end

----------------------------------------------------------------------------- start / stop
-- The stock InvSpace draws its own text over the same spot, so it is unloaded as this addon starts,
-- and again a few seconds later in case Windower's autoload comes after us.
-- Only when something loads it (Windower's init script / settings, AddonManager or PluginManager): otherwise
-- Windower prints "Addon invspace is not loaded" in red.
local function stock_autoloaded()
    local root = windower.windower_path or ''
    local files = {root .. 'scripts/init.txt', root .. 'settings.xml', windower.addon_path .. '../AddonManager/data/settings.xml',
        windower.addon_path .. '../PluginManager/data/settings.xml', windower.addon_path .. '../plugin_manager/data/settings.xml'}
    for _, path in ipairs(files) do
        local f = io.open(path, 'r')
        if f then
            local txt = (f:read('*a') or ''):lower()
            f:close()
            for at in txt:gmatch('()invspace') do
                if not txt:sub(at + 8, at + 8):match('[%w_]') then return true end
            end
        end
    end
    return false
end
local stock_loads = nil
local function retire_stock()
    -- (1.64.7) only while the old folder still has its old name: renamed (e.g. to InvSpaceOLD) it can't load
    if stock_loads == nil then stock_loads = windower.dir_exists(windower.addon_path .. '../InvSpace') and stock_autoloaded() end
    if stock_loads then windower.send_command('lua u invspace') end
end

local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    load_settings()
    adopt_pending()
    retire_stock()
    coroutine.schedule(retire_stock, 5)
    zoning, cutscene, demo = false, (p and p.status == 4 and st.hide_on_cutscene) or false, false
    last_gil, gil_delta, gil_t = nil, 0, nil
    GIL.now, GIL.at = nil, -99
    signature, snapshot, fit_w = '', '', nil
    alert_state, cur_values = {}, {}
    for _, id in ipairs({0x113, 0x118}) do           -- currency numbers the game already sent this session
        local last = windower.packets.last_incoming(id)
        if last then take_currency_packet(id, last) end
    end
    coroutine.schedule(function() request_currencies(true) end, 3)
    coroutine.schedule(function() if st and st.share_cur and me then windower.send_ipc_message('isp csreq ' .. me) end end, 5)
    peers, peer_list, last_sent = {}, {}, nil
    windower.send_ipc_message('isp who')
    refresh()
end

local function stop()
    pv.close()
    if me then windower.send_ipc_message('isp bye ' .. me) end
    press, drag, opress, odrag = nil, nil, nil, nil
    if tip.o then tip.o:destroy(); tip.o = nil end
    tip.l = nil
    HV.destroy(); HV.id = nil
    pv_box.reset()
    menu.open = false
    menu_destroy()
    save()
    destroy()
    st, me = nil, nil
end

windower.register_event('load', function()
    if windower.ffxi.get_info().logged_in then start() end
end)
windower.register_event('login', function(name)
    coroutine.schedule(function() start(name) end, 2)
end)
windower.register_event('logout', stop)
windower.register_event('unload', stop)

windower.register_event('incoming chunk', function(id, data)
    if not st then return end
    if id >= 0x01D and id <= 0x020 then HV.bags_at = os.clock(); GIL.heard(id, data) return end
    if id == 0x113 or id == 0x118 then              -- currency menu data
        take_currency_packet(id, data)
        snapshot = ''
        if menu.open and menu.mode then coroutine.schedule(function() if menu.open and menu.mode then menu_build() end end, 0.1) end
    elseif id == 0x00A then                         -- finished zoning
        zoning = false
        last_gil = nil                              -- don't count the first gil read after a zone as a change
        alert_state = {}                            -- nor the first bag read
        coroutine.schedule(request_currencies, 4)
        redraw()
    elseif id == 0x00B then                         -- zoning
        menu_close()
        tip_hide()
        zoning = true
        if st.hide_on_zone then press, drag = nil, nil end
        redraw()
    end
end)

windower.register_event('ipc message', function(m)
    if not st then return end
    if pv.menu_ipc(m) then return end
    if pv_box.ipc(m) then return end                            -- the Item Box: how many everyone has (itembox.lua)
    if pv.ipc(m) then return end                                -- bag window requests and answers
    if pv.font_ipc(m) then return end                           -- the font, from another character
    if HV.ipc(m) then return end                                -- who has the item under the game's cursor
    local name, c, mx = m:match('^isp inv (%S+) (%d+) (%d+)$')
    if name then
        if name ~= me then peers[name] = {count = tonumber(c), max = tonumber(mx), t = os.clock()} end
        return
    end
    if m == 'isp who' then last_sent = nil; return end
    local oa = m:match('^isp others (%a+)$')                    -- the strip turned on or off for all characters
    if oa == 'on' or oa == 'off' then
        st.others = oa == 'on'
        save(); signature = ''; refresh()
        if menu.open then menu_build() end
        return
    end         -- someone just loaded: say our count now
    local gone = m:match('^isp bye (%S+)$')
    if gone then peers[gone] = nil; pv_box.gone(gone); return end
    local from, stamp = m:match('^isp sync (%S+) (%d+)$')
    if from and adopt(from, tonumber(stamp)) then fit_w = nil; signature = ''; refresh() end
    local con, cfrom = m:match('^isp curshare (%a+) (%S+)$')        -- currency sharing turned on or off everywhere
    if con then
        if cfrom ~= me then st.share_cur = con == 'on'; cur_share.sig = nil; save(); if menu.open then menu_build() end end
        return
    end
    local csfrom, cstamp, cdata = m:match('^isp cs (%S+) (%d+) (.*)$')
    if csfrom then
        cstamp = tonumber(cstamp)
        if csfrom ~= me and st.share_cur and cstamp >= (st.cur_stamp or 0) and cur_adopt(cstamp, cdata) then
            refresh(); redraw()
            if menu.open then menu_build() end
        end
        return
    end
    local csreq = m:match('^isp csreq (%S+)$')                      -- a character just loaded: send ours if shared
    if csreq then
        if csreq ~= me and st.share_cur and (st.cur_stamp or 0) > 0 then cur_send(st.cur_stamp) end
        return
    end
end)

windower.register_event('status change', function(new)
    if not st then return end
    cutscene = new == 4 and st.hide_on_cutscene
    if cutscene then press, drag = nil, nil; menu_close() end
    redraw()
end)

----------------------------------------------------------------------------- commands
local function alpha_arg(v)
    v = tonumber(v)
    if not v then return nil end
    if v > 0 and v <= 1 then return math.floor(255 * v) end
    return math.max(0, math.min(255, math.floor(v)))
end
local function colour_args(t, a)
    local r, g, b = tonumber(a[1]), tonumber(a[2]), tonumber(a[3])
    if not (r and g and b) then return false end
    t.red, t.green, t.blue = math.max(0, math.min(255, r)), math.max(0, math.min(255, g)), math.max(0, math.min(255, b))
    if a[4] then t.alpha = alpha_arg(a[4]) or t.alpha end
    return true
end
local function onoff(v) return v and 'on' or 'off' end
local function toggle(v, arg)
    if arg == 'on' then return true elseif arg == 'off' then return false end
    return not v
end

-- 'inv', 'wardrobe 3', 'wardrobe3', 'w3', 'safe2', 'mog safe 2' ...
local function find_bag(words)
    local s = table.concat(words, ''):lower():gsub('[%s_]', ''):gsub('^mog', '')
    if s == 'inv' then s = 'inventory' end
    s = s:gsub('^w(%d)$', 'wardrobe%1'):gsub('^wardrobe1$', 'wardrobe')
    if BAG_BY_KEY[s] then return s end
    for _, b in ipairs(BAGS) do if b.key:sub(1, #s) == s and #s >= 3 then return b.key end end
    return nil
end

local function help()
    msg('Drag the panel to move it. Ctrl + mouse wheel over it to resize.')
    msg('Right-click the panel (or //isp menu) for a menu: tick bags, boxes, alerts and currencies on or off.')
    msg('//isp bag <name|all|wardrobes> [on|off]   //isp bags   //isp combine   //isp total')
    msg('//isp currency add <name> | remove <name> | box <name> | find <text> | list | refresh   //isp currencies (all, in a window)')
    msg('//isp alert <off|chat|sound|both> | alert bags <inventory|carried|all> | alert at <full|warn> | alert test')
    msg('//isp autohide (only show while a bag is nearly full)')
    msg("//isp others [on|off|free|used] | others all [on|off]  (your other characters' inventory, above the panel)")
    msg('Click a strip box for that character\'s inventory, right-click it to pick satchel/sack/case.  //isp view <name|me> [bag]')
    msg('//isp items [on|off] | add <item> | remove <item> | types | list | jobs [on|off]   (the Item Box: items or item types you choose, how many and in which bags)')
    msg('//isp junk add|remove|list <item>   //isp protect add|remove|list <item>   //isp anon (made-up names, for videos)')
    msg('//isp theme <name> | theme next | theme prev  (//isp theme lists all ' .. #theme_names .. ')   //isp icons')
    msg('//isp names | colors | bare  (names beside the icons; colors by how full a bag is; no frames or padding)')
    msg('//isp border [on|off] | border <r> <g> <b> [a] | border width <1-8>')
    msg('//isp boxes <off|on|status> | boxes width <1-4>   //isp bar <full|thin|off> | bar alpha <0-255>')
    msg('//isp bg <r> <g> <b> [a]   //isp cells [on|off] | cells <r> <g> <b> [a]')
    msg('//isp numbers <both|used|free>   //isp warn <0-40>   //isp font <name>')
    msg('//isp size <14-60> | pad <0-16> | gap <0-16> | pos <x> <y>')
    msg('//isp gil | gildelta | pulse | lock | hidelocked | hideonzone | hideoncutscene')
    msg('//isp slipbag sack | satchel | case | inventory | safe | safe2 | storage | locker | off  (where Storage Slips go after storing)')
    msg('//isp show | hide | demo | reset | sync (copy these settings and this position to your other characters)')
end

local function currency_command(a)
    local sub = (a[1] or ''):lower()
    local rest = {}
    for i = 2, #a do rest[#rest + 1] = a[i] end
    local text = table.concat(rest, ' ')
    if sub == 'add' or sub == 'remove' or sub == 'rm' then
        if sub ~= 'add' then
            for i, l in ipairs(st.currencies) do
                if norm(l):find(norm(text), 1, true) or norm(cur_short(l)) == norm(text) then
                    table.remove(st.currencies, i)
                    st.collapsed['cur:' .. l] = nil
                    msg('Removed ' .. l .. '.')
                    return true
                end
            end
            msg('Not showing a currency called "' .. text .. '".'); return false
        end
        local hits = cur_find(text)
        if #hits == 0 then msg('No currency called "' .. text .. '". //isp currency find <text> to look one up.'); return false end
        if #hits > 1 then
            local show = {}
            for i = 1, math.min(8, #hits) do show[i] = hits[i] end
            msg('Which one? ' .. table.concat(show, ', ') .. (#hits > 8 and ', ...' or '')); return false
        end
        for _, l in ipairs(st.currencies) do if l == hits[1] then msg(l .. ' is already shown.'); return false end end
        st.currencies[#st.currencies + 1] = hits[1]
        msg('Added ' .. hits[1] .. '.')
        request_currencies(true)
        return true
    elseif sub == 'find' or sub == 'search' then
        local hits = cur_find(text)
        if #hits == 0 then msg('Nothing matches "' .. text .. '".') else msg(table.concat(hits, ', ')) end
        return false
    elseif sub == 'list' then
        if #st.currencies == 0 then msg('No currencies shown. //isp currency add sparks, for example.'); return false end
        for _, l in ipairs(st.currencies) do
            msg(l .. ': ' .. (cur_values[l] and comma(cur_values[l]) or 'not read yet'))
        end
        return false
    elseif sub == 'refresh' then
        request_currencies(true); msg('Asked the game for your currency totals.')
        return false
    elseif sub == 'box' then                        -- a box of its own, on or off
        local hits = cur_find(text)
        if #hits ~= 1 then msg(#hits == 0 and ('No currency called "' .. text .. '".') or ('Which one? ' .. table.concat(hits, ', ', 1, math.min(8, #hits)))); return false end
        local l = hits[1]
        if st.cur_boxes[l] then st.cur_boxes[l] = nil; msg(l .. ': own box off.')
        else
            local n = 0
            for _ in pairs(st.cur_boxes) do n = n + 1 end
            st.cur_boxes[l] = {x = geo.x or 300, y = (geo.y or 300) + (geo.h or 100) + 8 + n * (st.size + 10), size = st.size}
            msg(l .. ': own box on. Drag it where you like; Ctrl + wheel over it to resize.')
            request_currencies(true)
        end
        return true
    elseif sub == '' or sub == 'all' or sub == 'window' then
        menu_open('cur'); return false
    end
    msg('//isp currency add <name> | remove <name> | box <name> | find <text> | list | refresh')
    return false
end

windower.register_event('addon command', function(cmd, ...)
    if require('updatecheck').command(cmd, ...) then return end
    if require('retire').command(cmd, ...) then return end
    if not st then msg('Log in to a character first.'); return end
    cmd = (cmd or ''):lower()
    local a = {...}
    local v = (a[1] or ''):lower()
    local rebuild = false

    if cmd == '' or cmd == 'help' then help(); return

    elseif cmd == 'menu' then
        if menu.open then menu_close() else menu.at = nil; menu_open() end
        return

    elseif cmd == 'bag' then
        if v == '' then msg('//isp bag <name|all|wardrobes> [on|off]'); return end
        local last = (a[#a] or ''):lower()
        local set = (last == 'on' or last == 'off') and last or nil
        local words = {}
        for i = 1, #a - (set and 1 or 0) do words[#words + 1] = a[i] end
        local which = table.concat(words, ''):lower()
        if which == 'all' or which == 'wardrobes' then
            local on = set ~= 'off'
            for _, b in ipairs(BAGS) do
                if which == 'all' or is_wardrobe(b.key) then st.bags[b.key] = on end
            end
            msg((which == 'all' and 'All bags ' or 'All wardrobes ') .. onoff(on))
        else
            local key = find_bag(words)
            if not key then msg('No bag called "' .. table.concat(words, ' ') .. '". //isp bags lists them.'); return end
            st.bags[key] = toggle(st.bags[key], set)
            msg(BAG_BY_KEY[key].label .. ' ' .. onoff(st.bags[key]))
        end
        rebuild = true

    elseif cmd == 'bags' then
        local on, off = {}, {}
        for _, b in ipairs(BAGS) do
            if st.bags[b.key] then on[#on + 1] = b.label else off[#off + 1] = b.label end
        end
        msg('Shown: ' .. (#on > 0 and table.concat(on, ', ') or 'none'))
        msg('Hidden: ' .. (#off > 0 and table.concat(off, ', ') or 'none'))
        return

    elseif cmd == 'combine' then
        st.combine_wardrobes = toggle(st.combine_wardrobes, v)
        msg('Wardrobes in one box: ' .. onoff(st.combine_wardrobes)); rebuild = true

    elseif cmd == 'total' or cmd == 'carried' then
        st.total = toggle(st.total, v)
        msg('"Carried" box (all the bags you carry, added up): ' .. onoff(st.total)); rebuild = true

    elseif cmd == 'currency' or cmd == 'cur' or cmd == 'currencies' then
        if not currency_command(a) then return end
        rebuild = true

    elseif cmd == 'alert' then
        local w = (a[2] or ''):lower()
        alert_state = {}                            -- a new setting starts from what the bags hold now
        if v == 'off' or v == 'chat' or v == 'sound' or v == 'both' then st.alert.mode = v
        elseif v == 'bags' and (w == 'inventory' or w == 'inv' or w == 'carried' or w == 'all') then
            st.alert.bags = w == 'inv' and 'inventory' or w
        elseif v == 'at' and (w == 'full' or w == 'warn') then st.alert.at = w
        elseif v == 'test' then
            if st.alert.mode ~= 'sound' then windower.add_to_chat(167, '[InvSpacePlus] Inventory is full (80/80). (test)') end
            if st.alert.mode ~= 'chat' and windower.file_exists(SOUND) then windower.play_sound(SOUND) end
            return
        elseif v ~= '' then
            msg('//isp alert <off|chat|sound|both> | alert bags <inventory|carried|all> | alert at <full|warn> | alert test'); return
        end
        msg(('Alert: %s, for %s, when %s'):format(st.alert.mode,
            st.alert.bags == 'inventory' and 'inventory' or (st.alert.bags .. ' bags'),
            st.alert.at == 'full' and 'full' or ('down to ' .. st.warn .. ' free')))

    elseif cmd == 'view' then
        local who = a[1] or ''
        if who == '' then msg('//isp view <character|me> [inventory|satchel|sack|case]'); return end
        if who:lower() == 'me' then who = me else who = who:sub(1, 1):upper() .. who:sub(2):lower() end
        local bk = (a[2] or 'inventory'):lower()
        if bk ~= 'inventory' and bk ~= 'satchel' and bk ~= 'sack' and bk ~= 'case' then bk = 'inventory' end
        pv.open(who, bk)
        return

    elseif cmd == 'anon' then
        st.anon = toggle(st.anon, v)
        msg('Made-up character names: ' .. onoff(st.anon) .. (st.anon and ' (your real items still show; //isp demo makes up those too)' or ''))
        rebuild = true
        if pv.is_open() then pv.render() end

    elseif cmd == 'items' or cmd == 'itembox' then          -- the Item Box
        pv_box.command(a)
        if menu.open then menu_build() end
        return

    elseif cmd == 'find' or cmd == 'search' then
        pv.find_command(table.concat(a, ' '))
        return

    elseif cmd == 'sharelists' or cmd == 'share' then
        local on = (v == 'on') or (v ~= 'off' and not st.share_lists)
        pv.share_set(on)
        if pv.is_open() then pv.render() end
        return

    elseif cmd == 'sellopen' then                       -- //isp sellopen [on|off]: the sell list goes whenever you open a shop
        st.sell_open = toggle(st.sell_open, v)
        save()
        if pv.is_open() then pv.render() end
        msg('Sell the Sell List when you open a shop. ' .. pv.sell_open_text())
        return

    elseif cmd == 'autotoss' then
        if v == 'all' then st.autotoss, st.autotoss_all = true, true
        elseif v == 'inventory' or v == 'inv' then st.autotoss, st.autotoss_all = true, false
        else st.autotoss = toggle(st.autotoss, v) end
        save()
        if st.autotoss then pv.treasury_check() end
        msg('Auto-toss junk: ' .. onoff(st.autotoss) .. (st.autotoss and (st.autotoss_all and ' (every carried bag)' or ' (inventory only)') or '')
            .. (st.autotoss and '. Only junk that arrives from now on; protected and Rare/Ex items are never tossed.' or ''))
        return

    elseif cmd == 'hover' then
        -- //isp hover [on|off|reset]: the box showing who has the item under the game's item menu cursor
        st.hover = st.hover or {on = true, x = -1, y = -1, scale = 1}
        if v == 'reset' then st.hover.x, st.hover.y, st.hover.scale = -1, -1, 1
        else st.hover.on = toggle(st.hover.on, v) end
        save(); HV.hide(); HV.id = nil
        msg('Item under the game\'s cursor: ' .. onoff(st.hover.on) .. (HV.mem and '' or ' (the helper libs/_ISPMenu.dll did not load)'))
    elseif cmd == 'order' then
        if v == 'game' or v == 'auto' or v == 'on' then st.game_order = true elseif v == 'tracked' or v == 'off' then st.game_order = false
        else st.game_order = not st.game_order end
        msg(st.game_order and "Bag window: the game's Auto sort order." or 'Bag window: the order items arrived in (like Sort Manual).')
        if pv.is_open() then pv.refresh_order() end

    elseif cmd == 'movefx' or cmd == 'moveeffect' then
        local NEXT = {combo = 'whoosh', whoosh = 'warp', warp = 'fly', fly = 'off', off = 'combo'}
        if v == 'combo' or v == 'whoosh' or v == 'warp' or v == 'fly' or v == 'off' then st.move_fx = v else st.move_fx = NEXT[st.move_fx or 'combo'] end
        msg('Move effect: ' .. st.move_fx .. '  (combo = whoosh, fly and warp | whoosh | warp | fly | off)')

    elseif cmd == 'slipbag' or cmd == 'slips' then
        local OK = {sack = 1, satchel = 1, case = 1, inventory = 1, safe = 1, safe2 = 1, storage = 1, locker = 1, off = 1}
        if v == 'safe 2' then v = 'safe2' end
        if v and OK[v] then st.slip_bag = v; save() end
        msg('Storage Slips go to: ' .. (st.slip_bag or 'sack') .. ' when a store job ends  (//isp slipbag sack | satchel | case | inventory | safe | safe2 | storage | locker | off)')

    elseif cmd == 'wardrobes' or cmd == 'wardrobe' then
        st.wardrobes = toggle(st.wardrobes, v)
        msg('Wardrobes tab in the bag window: ' .. onoff(st.wardrobes) .. (st.wardrobes and ' (also used by Move to: and Toss junk)' or ''))
        if pv.is_open() then pv.render() end

    elseif cmd == 'junk' or cmd == 'protect' then
        local rest = {}
        for i = 2, #a do rest[#rest + 1] = a[i] end
        pv.list_command(cmd, v, table.concat(rest, ' '))
        return

    elseif cmd == 'others' then
        if v == 'all' then
            local w = (a[2] or 'on'):lower()
            st.others = w ~= 'off'
            others_all(st.others)
        elseif v == 'free' or v == 'used' then st.others_show = v; st.others = true
        else st.others = toggle(st.others, v) end
        msg("Other characters' inventory " .. onoff(st.others) .. ' (showing ' .. (st.others_show == 'used' and 'used/max' or 'free slots') .. ')')
        rebuild = true

    elseif cmd == 'autohide' then
        st.autohide = toggle(st.autohide, v)
        msg('Auto-hide ' .. onoff(st.autohide) .. (st.autohide and (' - shows while a bag has ' .. st.warn .. ' free slots or fewer.') or ''))

    elseif cmd == 'icons' then
        st.icons = toggle(st.icons, v); fit_w = nil
        msg('Icons ' .. onoff(st.icons))

    elseif cmd == 'names' or cmd == 'colors' or cmd == 'bare' then
        local field = cmd == 'names' and 'box_names' or cmd == 'colors' and 'fill_colors' or 'bare'
        st[field] = toggle(st[field], v); fit_w = nil
        for q in pairs(own_w) do own_w[q] = nil end
        pv_box.redraw()
        msg((cmd == 'names' and 'Names beside the icons ' or cmd == 'colors' and 'Colors by how full a bag is ' or 'No frames or padding ') .. onoff(st[field]))

    elseif cmd == 'theme' then
        if v == 'next' or v == 'prev' then v = step_theme(st.theme, v == 'next' and 1 or -1) end
        if not apply_theme(v) then msg('Themes: ' .. table.concat(theme_names, ', ') .. '   (now: ' .. st.theme .. ')'); return end
        msg('Theme: ' .. v)

    elseif cmd == 'border' then
        if v == 'on' or v == 'off' then st.border.on = v == 'on'
        elseif v == 'width' and tonumber(a[2]) then
            st.border.width = math.max(1, math.min(8, math.floor(tonumber(a[2])))); st.border.on = true
        elseif colour_args(st.border, a) then st.border.on = true
        elseif v == '' then st.border.on = not st.border.on
        else msg('//isp border [on|off] | border <r> <g> <b> [a] | border width <1-8>'); return end
        msg('Border ' .. onoff(st.border.on))

    elseif cmd == 'boxes' or cmd == 'box' then
        if v == 'off' or v == 'on' or v == 'status' then st.boxes.style = v
        elseif v == 'width' and tonumber(a[2]) then st.boxes.width = math.max(1, math.min(4, math.floor(tonumber(a[2]))))
        elseif v == 'alpha' and alpha_arg(a[2]) then st.boxes.alpha = alpha_arg(a[2])
        else msg('//isp boxes <off|on|status> | boxes width <1-4> | boxes alpha <0-255>'); return end
        msg('Box borders: ' .. st.boxes.style)

    elseif cmd == 'bar' then
        if v == 'full' or v == 'thin' or v == 'off' then st.bar = v
        elseif v == 'alpha' and alpha_arg(a[2]) then st.bar_alpha = alpha_arg(a[2])
        else msg('//isp bar <full|thin|off> | bar alpha <0-255>'); return end
        msg('Fill bar: ' .. st.bar)

    elseif cmd == 'bg' then
        if colour_args(st.bg, a) then
        elseif alpha_arg(v) then st.bg.alpha = alpha_arg(v)
        else msg('//isp bg <r> <g> <b> [a] | bg <a>'); return end

    elseif cmd == 'cells' then
        if v == 'on' or v == 'off' or v == '' then st.cells.on = toggle(st.cells.on, v)
        elseif not colour_args(st.cells, a) then msg('//isp cells [on|off] | cells <r> <g> <b> [a]'); return
        else st.cells.on = true end
        msg('Box backgrounds ' .. onoff(st.cells.on))

    elseif cmd == 'numbers' then
        if v ~= 'both' and v ~= 'used' and v ~= 'free' then msg('//isp numbers <both|used|free>'); return end
        st.numbers = v; fit_w = nil

    elseif cmd == 'warn' then
        local n = tonumber(v)
        if not n then msg('Orange at ' .. st.warn .. ' free slots or fewer.'); return end
        st.warn = math.max(0, math.min(40, math.floor(n)))
        msg('Orange at ' .. st.warn .. ' free slots or fewer.')

    elseif cmd == 'font' then
        if v == '' then local n = {}; for _, q in ipairs(pv.FACES) do n[#n + 1] = q.name end; msg('Font: ' .. st.font .. '.   //isp font <name>: ' .. table.concat(n, ', ')); return end
        local want = table.concat(a, ' ')
        for _, q in ipairs(pv.FACES) do if q.name:lower():sub(1, #want) == want:lower() then want = q.name; break end end
        pv.font_set(want); msg('Font: ' .. st.font .. '. (Not on this PC? Then Windows shows another one.)'); return

    elseif cmd == 'size' or cmd == 'scale' then
        local n = tonumber(v)
        if not n then msg(('Size: %d px a box'):format(st.size)); return end
        if cmd == 'scale' then n = n * 22 end
        st.size = math.max(14, math.min(60, math.floor(n + 0.5))); fit_w = nil

    elseif cmd == 'pad' or cmd == 'gap' then
        local n = tonumber(v)
        if not n then msg(cmd .. ': ' .. st[cmd]); return end
        st[cmd] = math.max(0, math.min(16, math.floor(n)))

    elseif cmd == 'pos' or cmd == 'position' then
        local x, y = tonumber(a[1]), tonumber(a[2])
        if not (x and y) then msg(('Position: %d %d'):format(st.x, st.y)); return end
        st.x, st.y = x, y

    elseif cmd == 'gil' then st.gil = toggle(st.gil, v); msg('Gil ' .. onoff(st.gil)); rebuild = true
    elseif cmd == 'gildelta' then st.gil_delta = toggle(st.gil_delta, v); msg('Gil +/- notes ' .. onoff(st.gil_delta))
    elseif cmd == 'pulse' then st.pulse = toggle(st.pulse, v); msg('Pulse on full bags ' .. onoff(st.pulse))
    elseif cmd == 'lock' or cmd == 'locked' then st.locked = toggle(st.locked, v); msg('Locked ' .. onoff(st.locked))
    elseif cmd == 'hidelocked' then st.hide_locked = toggle(st.hide_locked, v); msg('Hide bags you have not unlocked ' .. onoff(st.hide_locked)); rebuild = true
    elseif cmd == 'hideonzone' then st.hide_on_zone = toggle(st.hide_on_zone, v); msg('Hide while zoning ' .. onoff(st.hide_on_zone))
    elseif cmd == 'hideoncutscene' then st.hide_on_cutscene = toggle(st.hide_on_cutscene, v); msg('Hide in cutscenes ' .. onoff(st.hide_on_cutscene))

    elseif cmd == 'show' then st.visible = true
    elseif cmd == 'hide' then st.visible = false

    elseif cmd == 'demo' then
        demo = not demo
        msg(demo and 'Demo on: made-up numbers. //isp demo again to go back.'
            or ('Demo off.' .. (st.anon and ' Character names are still made up (that is "Hide names"): //isp anon off shows the real ones.' or '')))
        alert_state = {}
        rebuild = true

    elseif cmd == 'reset' then
        local x, y = st.x, st.y
        st = copy(defaults); st.x, st.y = x, y
        fit_w = nil; rebuild = true
        msg('Settings reset (the panel stays where it is).')

    elseif cmd == 'sync' then
        sync_now()

    else
        help(); return
    end

    apply_change(rebuild)
    if menu.open then menu_build() end
end)

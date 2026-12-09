--Copyright (c) 2013-2014, Byrthnoth
--All rights reserved.

--Redistribution and use in source and binary forms, with or without
--modification, are permitted provided that the following conditions are met:

--    * Redistributions of source code must retain the above copyright
--      notice, this list of conditions and the following disclaimer.
--    * Redistributions in binary form must reproduce the above copyright
--      notice, this list of conditions and the following disclaimer in the
--      documentation and/or other materials provided with the distribution.
--    * Neither the name of <addon name> nor the
--      names of its contributors may be used to endorse or promote products
--      derived from this software without specific prior written permission.

--THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
--ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
--WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
--DISCLAIMED. IN NO EVENT SHALL <your name> BE LIABLE FOR ANY
--DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
--(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
--LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
--ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
--(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
--SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

--[[
AddonManager 3.0 - a rework of Byrth's plugin_manager (it was called
PluginManager up to 2.0): the same auto-loading, plus an in-game window for
choosing what loads on which character (window by Draylo).

It still reads and writes data/settings.xml in the same format. The first
time it runs it copies your lists over from PluginManager or plugin_manager
if you had either, so nothing has to be set up again. The first time you change something, the old
file is copied to data/settings.xml.bak.

  //am                        open / close the window   (//pm still works too)
  //am find <text>            open the window with that search
  //am load [name]            load a character's list (default: you)
  //am unload [name]          unload a character's list
  //am cat <addon> <tab>      move an addon to another tab
  //am desc <addon> <text>    change the note shown next to an addon
  //am click single|double    whether a box needs one click or two
  //am reload                 unload and load again every addon on your list
  //am deletelist <name>      delete a character's list (they use Global)
  //am demo                   made-up characters and addons (for screenshots)
  //am size <n>               text size of the window (default 10)
  //am resetpos               move the window back to the top-left

In the window:
  * Tabs along the top sort the addons into groups. "All" shows everything.
  * One row per addon, with a box for each character and one for Global.
    Double-click a box to add the addon to / remove it from that character's
    list (one click only highlights it). [Unlocked] / [Locked] in the title
    bar locks the boxes so nothing can be changed by accident, and
    [Click: double] / [Click: single] picks how many clicks a box needs.
  * The All box on each row adds the addon to, or removes it from, Global
    and every character at once (green = on for everyone, green
    ring = on for some, grey = on for no one).
  * [R] on each row restarts that one addon in every game window where
    it's ticked, without changing any list.
    It's saved at once, and (if "Load now" is on) loaded or unloaded right
    away on that character - even in another game window.
  * Global is used by any character without a list of their own. Clicking a
    box for such a character first makes them a list, copied from Global.
  * Mouse wheel scrolls 3 rows; [Up] / [Down] move a page.
  * Click the search box and type to filter by name or note. Esc clears it.
  * Right-click an addon, then click a tab, to move it to that tab.
  * Double-click an addon's note to type your own (Enter saves, Esc
    cancels). Notes come from, in this order: ones you typed (saved in
    data/catalog.txt), the built-in catalog.lua, Windower's own addon
    descriptions, then the first describing line of the addon's readme.
  * Drag a character's name left or right to change the order of the
    columns (Global and All stay put).
  * Drag the window from anywhere that isn't a button, box or name.
  * [Reload my addons] (or //am reload) restarts every addon on this
    character's list. Reloading AddonManager itself touches nothing;
    //am load loads whatever on your list isn't running yet.

Multibox safe: every change re-reads the file from disk first and changes
only that one entry, then tells the other windows to re-read it. The window's
position and options are saved per character in data/gui.xml. Tabs and notes
you change are saved in data/catalog.txt (shared by all characters).
]]

_addon.version = '3.0'
_addon.author = 'Byrth (GUI: Draylo)'
_addon.name = 'AddonManager'
_addon.commands = {'am', 'pm', 'addonmanager'}

require 'tables'
local xml    = require 'xml'
local texts  = require 'texts'
local images = require 'images'
local config = require 'config'

local SELF = 'addonmanager'
local OLD  = {plugin_manager = true, pluginmanager = true}   -- the addons this replaces
local LIST_PATH = windower.addon_path .. 'data/settings.xml'
local USER_PATH = windower.addon_path .. 'data/catalog.txt'
local CMD = {addon = {l = 'lua l ', u = 'lua u '}, plugin = {l = 'load ', u = 'unload '}}

-- First run under the new name: bring the lists, notes and window settings
-- over from PluginManager (or the lists from plugin_manager). Copies only;
-- the old folders are left as they are.
do
    local function slurp(p) local f = io.open(p, 'rb'); if not f then return nil end local s = f:read('*a'); f:close(); return s end
    if not slurp(LIST_PATH) then
        if windower.create_dir then pcall(windower.create_dir, windower.addon_path .. 'data') end
        for _, from in ipairs({'PluginManager', 'plugin_manager'}) do
            local src = windower.windower_path .. 'addons\\' .. from .. '\\data\\'
            local lists = slurp(src .. 'settings.xml')
            if lists then
                for _, name in ipairs({'settings.xml', 'catalog.txt', 'gui.xml'}) do
                    local s = (from == 'PluginManager' or name == 'settings.xml') and slurp(src .. name)
                    if s then
                        local f = io.open(windower.addon_path .. 'data/' .. name, 'wb')
                        if f then f:write(s); f:close() end
                    end
                end
                break
            end
        end
        -- nothing to bring over: start with an empty Global list
        if not slurp(LIST_PATH) then
            local f = io.open(LIST_PATH, 'w')
            if f then f:write('<settings>\n\t<global>\n\t</global>\n</settings>\n'); f:close() end
        end
    end
end

local gs = config.load('data/gui.xml', {pos = {x = 120, y = 120}, size = 10, apply_now = true, only_used = false, locked = false, double_click = true})

---------------------------------------------------------------- the lists
local model                         -- {order = {keys}, profiles = {key = {name, items, has}}}
local blocked = {addon = {}, plugin = {}}
local official_note = {}            -- addon name -> Windower's description of it
local common_loaded = {}            -- 'addon:name' loaded once for everyone

local function read_all(p)
    local f = io.open(p, 'r'); if not f then return nil end
    local s = f:read('*a'); f:close(); return s
end

local function new_profile(name) return {name = name, items = {}, has = {}} end

local function add_item(p, kind, name)
    local k = kind .. ':' .. name:lower()
    if p.has[k] then return end
    p.has[k] = true
    p.items[#p.items + 1] = {kind = kind, name = name}
end

local function parse(s)
    local inner = s:gsub('<!%-%-.-%-%->', ''):match('<settings>(.*)</settings>')
    if not inner then return nil end
    local m = {order = {}, profiles = {}}
    for tag, body in inner:gmatch('<([%w_%-]+)>(.-)</%1>') do
        local key = tag:lower()
        local p = m.profiles[key]
        if not p then p = new_profile(tag); m.profiles[key] = p; m.order[#m.order + 1] = key end
        for raw, name in body:gmatch('<(%a+)>%s*([^<]-)%s*</%a+>') do
            local kind = raw:lower()
            if (kind == 'addon' or kind == 'plugin') and name ~= '' then add_item(p, kind, name) end
        end
    end
    return m
end

local function serialize(m)
    local out = {'<settings>'}
    for _, key in ipairs(m.order) do
        local p = m.profiles[key]
        out[#out + 1] = '\t<' .. p.name .. '>'
        if key == 'global' then
            out[#out + 1] = '\t\t<!-- Used for every character that has no list of its own -->'
        end
        for _, it in ipairs(p.items) do
            out[#out + 1] = '\t\t<' .. it.kind .. '>' .. it.name .. '</' .. it.kind .. '>'
        end
        out[#out + 1] = '\t</' .. p.name .. '>'
    end
    out[#out + 1] = '</settings>'
    return table.concat(out, '\n') .. '\n'
end

local function load_model()
    local s = read_all(LIST_PATH)
    local m = s and parse(s)
    if not m then
        if not model then windower.add_to_chat(123, 'AddonManager: data/settings.xml is missing or has an error in it.') end
        m = model or {order = {}, profiles = {}}
    end
    if not m.profiles.global then
        m.profiles.global = new_profile('global'); table.insert(m.order, 1, 'global')
    end
    model = m
end

local function save_model()
    if not windower.file_exists(LIST_PATH .. '.bak') then
        local old = read_all(LIST_PATH)
        if old then local f = io.open(LIST_PATH .. '.bak', 'w'); if f then f:write(old); f:close() end end
    end
    local text = serialize(model)
    local tmp = LIST_PATH .. '.tmp'
    local f = io.open(tmp, 'w')
    if f then
        f:write(text); f:close()
        os.remove(LIST_PATH)
        if os.rename(tmp, LIST_PATH) then return true end
        os.remove(tmp)
    end
    local g = io.open(LIST_PATH, 'w')
    if not g then windower.add_to_chat(123, 'AddonManager: could not save data/settings.xml') return false end
    g:write(text); g:close()
    return true
end

-- Addons/plugins Windower marks "autoload = false" are never auto-loaded (as before).
local function read_blacklist()
    local man = xml.read('../../updates/manifest.xml')
    if man then
        man = man:undomify()
        for child in man:it() do for child2 in child:it() do
            local block, name = false
            for c3 in child2:it() do
                if c3.name == 'autoload' and c3.children[1] == 'false' then block = true end
                if c3.name:lower() == 'name' then name = c3.children[1]:lower() end
            end
            if block and name then blocked.plugin[name] = true end
        end end
    end
    local add = xml.read('../../updates/addons.xml')
    if add then
        add = add:undomify()
        for child in add:it() do
            local block, name, note = false
            for c2 in child:it() do
                if c2.name == 'autoload' and c2.children[1] == 'false' then block = true end
                if c2.name:lower() == 'name' then name = c2.children[1]:lower() end
                if c2.name:lower() == 'description' then note = c2.children[1] end
            end
            if block and name then blocked.addon[name] = true end
            -- Windower's own one-line description of its addons, used as a note
            if name and type(note) == 'string' and note ~= '' then official_note[name] = note end
        end
    end
end

local function profile_key(name)
    if name then name = name:lower()
    else local p = windower.ffxi.get_player(); name = p and p.name:lower() end
    if not name or name == '' or not model.profiles[name] then return 'global' end
    return name
end

local function usable(kind, name)
    local n = name:lower()
    return n ~= SELF and not OLD[n] and not blocked[kind][n]
end

local function send_list(key, which)
    local p = model.profiles[key]; if not p then return end
    local cmd = which == 'l' and '@' or ''
    for _, it in ipairs(p.items) do
        if usable(it.kind, it.name) and not common_loaded[it.kind .. ':' .. it.name:lower()] then
            cmd = cmd .. CMD[it.kind][which] .. it.name .. ';'
        end
    end
    if cmd ~= '' and cmd ~= '@' then windower.send_command(cmd) end
end

---------------------------------------------------------------- tabs and notes
local CATS = {'Combat', 'Job HUDs', 'Targeting', 'Content', 'Craft/Items', 'Chat/UI', 'Misc'}
local CAT_KEY = {}
for _, c in ipairs(CATS) do CAT_KEY[c:lower()] = c end

local ok_cat, catalog = pcall(require, 'catalog')
if not ok_cat or type(catalog) ~= 'table' then catalog = {} end

local user = {}                     -- your own changes: name -> {cat, desc}

local function load_user()
    user = {}
    local s = read_all(USER_PATH); if not s then return end
    for line in s:gmatch('[^\r\n]+') do
        local n, c, d = line:match('^([^|]*)|([^|]*)|(.*)$')
        if n and n ~= '' then
            user[n:lower()] = {cat = CAT_KEY[c:lower()], desc = (d ~= '' and d or nil)}
        end
    end
end

-- Changes one addon's tab and/or note. Re-reads the file first so two game
-- windows can't undo each other's changes.
local function save_user(name, cat, desc)
    load_user()
    local k = name:lower()
    local u = user[k] or {}
    if cat then u.cat = cat end
    if desc then u.desc = (desc ~= '' and desc or nil) end
    user[k] = u
    local keys = {}
    for n, e in pairs(user) do if e.cat or e.desc then keys[#keys + 1] = n end end
    table.sort(keys)
    local out = {}
    for _, n in ipairs(keys) do
        out[#out + 1] = n .. '|' .. (user[n].cat or '') .. '|' .. (user[n].desc or '')
    end
    local text = table.concat(out, '\n') .. '\n'
    local tmp = USER_PATH .. '.tmp'
    local f = io.open(tmp, 'w')
    if f then
        f:write(text); f:close()
        os.remove(USER_PATH)
        if os.rename(tmp, USER_PATH) then return true end
        os.remove(tmp)
    end
    local g = io.open(USER_PATH, 'w')
    if not g then windower.add_to_chat(123, 'AddonManager: could not save data/catalog.txt') return false end
    g:write(text); g:close()
    return true
end

-- Picks a one-line description out of an addon's readme, if it has one.
local SKIP_START = {'author', 'version', 'by ', 'command', 'usage', 'install', 'download', 'copyright',
    'license', 'licence', 'credit', 'thanks', 'note:', 'requirement', 'changelog', 'update', 'http', 'www.'}
local function clean_line(t)
    t = t:gsub('[\128-\255]', '')                       -- letters the game font can't show
    t = t:gsub('%[([^%]]*)%]%b()', '%1')                 -- [text](link) -> text
    t = t:gsub('%*%*', ''):gsub('__', ''):gsub('`', '')
    t = t:gsub('^%s+', ''):gsub('%s+$', '')
    return t
end
local function readme_note(dir, lname)
    local s
    for _, n in ipairs({'readme.md', 'readme.txt', 'readme'}) do
        local f = io.open(dir .. n, 'r')
        if f then s = f:read(3000); f:close(); break end
    end
    if not s or s == '' then return nil end
    local ls = {}
    for line in s:gmatch('[^\r\n]+') do ls[#ls + 1] = clean_line(line) end
    for i, t in ipairs(ls) do
        local low = t:lower()
        local nxt = ls[i + 1] or ''
        local ok = #t >= 15 and t:find('%a')
            and not t:find('^[#=%-!<|>/%[%*_~]')          -- headings, pictures, tables, commands, bullets
            and not nxt:find('^[=%-][=%-][=%-]+$')        -- a title underlined on the next line
            and low ~= lname and not low:find('^' .. lname:gsub('%p', '%%%0') .. '%s*v?[%d%.]*$')
        if ok then
            for _, w in ipairs(SKIP_START) do if low:sub(1, #w) == w then ok = false end end
        end
        if ok then
            local first = t:match('^(.-[%.!?])%s') or t   -- first sentence only
            first = first:gsub('[%.:]$', '')
            if #first >= 10 then return first:sub(1, 90) end
        end
    end
end

local readme_cache = {}             -- addon name -> note, or false when it has none (read once)
local function auto_note(k, name)
    if official_note[k] then return official_note[k] end
    if readme_cache[k] == nil then
        local ok, note = pcall(readme_note, windower.windower_path .. 'addons\\' .. name .. '\\', k)
        readme_cache[k] = (ok and note) or false
    end
    return readme_cache[k] or nil
end

-- Where a note comes from, first one that exists wins: one you typed, the
-- built-in catalog, Windower's own description, then the addon's readme.
local function info(name)
    local k = name:lower()
    local u, c = user[k], catalog[k]
    local cat = (u and u.cat) or (c and c[1] and CAT_KEY[c[1]:lower()]) or 'Misc'
    local desc = (u and u.desc) or (c and c[2] ~= '' and c[2]) or auto_note(k, name) or ''
    return cat, desc
end

-- "craft" or "job" is enough to name a tab
local function find_cat(s)
    s = (s or ''):lower()
    if s == '' then return nil end
    if CAT_KEY[s] then return CAT_KEY[s] end
    for _, c in ipairs(CATS) do if c:lower():sub(1, #s) == s then return c end end
    for _, c in ipairs(CATS) do if c:lower():find(s, 1, true) then return c end end
end

---------------------------------------------------------------- the window
local ROWS, MAXCOLS = 16, 12
local gui = {open = false, tab = 1, top = 1, search = '', focus = false, moving = nil, shift = false}
local objs, imgs = {}, {}   -- every text / image, for show/hide
local buttons = {}          -- {obj, x, y, w, h, text, fn}
local tabs, rows, heads = {}, {}, {}
local cols = {}             -- one per character list, then Global
local addon_list, shown = {}, {}
local bg, head, tabhl, rowhl, sbox
local title, h_name, h_desc, search_txt, pos_lbl, footer
local b_close, b_clear, b_used, b_apply, b_up, b_dn, b_reload, b_lock, b_click
local h_all, h_rl, legend
local leg = {}               -- the colour blocks in the key at the bottom
local leg_mark
local ghost, ghost_bg, grab_line   -- shown while a character's name is being dragged
local lines = {}             -- thin borders around each section
local W, H = 0, 0
local L = {}                -- layout numbers from the last draw
local drag, hov_row, hov_col

local function metrics()
    local cw = gs.size * 0.86
    local rh = math.floor(gs.size * 1.9)
    return cw, rh, 8
end

local function T()
    local t = texts.new('', {pos = {x = 0, y = 0},
        text = {size = gs.size, font = 'Consolas', stroke = {width = 1, alpha = 220}},
        bg = {visible = false}, flags = {draggable = false}})
    objs[#objs + 1] = t
    return t
end

local function I(r, g, b, a)
    local i = images.new({color = {alpha = a, red = r, green = g, blue = b}, texture = {fit = false},
                          size = {width = 10, height = 10}, draggable = false})
    imgs[#imgs + 1] = i
    return i
end

local function refresh_info()
    for _, e in ipairs(addon_list) do e.cat, e.desc = info(e.name) end
end

local function scan_addons()
    local seen, list = {}, {}
    local dir = windower.windower_path .. 'addons\\'
    for _, n in ipairs(windower.get_dir(dir) or {}) do
        local l = n:lower()
        if not n:find('%.') and l ~= SELF and not OLD[l] and l ~= 'libs' and windower.file_exists(dir .. n .. '\\' .. n .. '.lua') then
            seen[l] = true; list[#list + 1] = {name = n, lname = l}
        end
    end
    for _, key in ipairs(model.order) do
        for _, it in ipairs(model.profiles[key].items) do
            local l = it.name:lower()
            if it.kind == 'addon' and not seen[l] and l ~= SELF and not OLD[l] then
                seen[l] = true; list[#list + 1] = {name = it.name, lname = l, missing = true}
            end
        end
    end
    table.sort(list, function(a, b) return a.lname < b.lname end)
    addon_list = list
    refresh_info()
end

local function build_cols()
    cols = {{key = 'global', name = 'Global'}}
    local me = windower.ffxi.get_player()
    local mekey = me and me.name:lower()
    for _, key in ipairs(model.order) do
        if key ~= 'global' and #cols < MAXCOLS then
            cols[#cols + 1] = {key = key, name = model.profiles[key].name, me = (key == mekey)}
        end
    end
    if mekey and not model.profiles[mekey] and #cols < MAXCOLS then
        cols[#cols + 1] = {key = mekey, name = me.name, virtual = true, me = true}
    end
    for i, col in ipairs(cols) do              -- //am demo: made-up names, for screenshots
        col.label = (gui.demo and i > 1 and gui.demo[i - 1]) or col.name
    end
end

-- //am demo: a made-up addon list with made-up ticks, for screenshots.
-- Nothing in demo mode reads from or writes to your real lists.
local DEMO = {
    {'Combat', 'BurstClock', 'Shows the magic burst window'},
    {'Combat', 'ChainLink', 'Suggests the next weapon skill'},
    {'Combat', 'SpellQueue', 'Queues your next spell'},
    {'Combat', 'TPMeter', 'TP gained per hit'},
    {'Combat', 'WardWatch', 'Warns when a buff is about to drop'},
    {'Job HUDs', 'BardBoard', 'Song timers for the party'},
    {'Job HUDs', 'NinTools', 'Ninja tool counter'},
    {'Job HUDs', 'PupPanel', 'Automaton status HUD'},
    {'Job HUDs', 'RuneRing', 'Rune and ward timers'},
    {'Targeting', 'AggroLines', 'Shows who each mob is after'},
    {'Targeting', 'FocusFrame', 'Keeps a second target on screen'},
    {'Targeting', 'MarkTarget', 'Marks a target for the party'},
    {'Targeting', 'NearestFoe', 'Targets the closest enemy'},
    {'Targeting', 'RangeRing', 'Distance to target, by range'},
    {'Targeting', 'TargetCard', 'Extra details about your target'},
    {'Content', 'BossNotes', 'Notes for the fight you are in'},
    {'Content', 'RunTimer', 'Timer and splits for a run'},
    {'Content', 'SegTally', 'Counts points earned per run'},
    {'Content', 'WeeklyList', 'Checklist of weekly content'},
    {'Craft/Items', 'BagCount', 'Shows free bag space'},
    {'Craft/Items', 'LootLog', 'Keeps a log of drops'},
    {'Craft/Items', 'SynthRepeat', 'Repeats your last synth'},
    {'Craft/Items', 'TradeFast', 'Trades common items to NPCs'},
    {'Chat/UI', 'ChatStamp', 'Timestamps in chat'},
    {'Chat/UI', 'ClockBar', 'Game time and day'},
    {'Chat/UI', 'PartyFrames', 'Party list with bars and buffs'},
    {'Chat/UI', 'TellKeeper', 'Keeps tells you got while away'},
    {'Misc', 'MountPick', 'Random mount'},
    {'Misc', 'QuickWarp', 'Warps by command'},
    {'Misc', 'WindowGrid', 'Arranges the game windows'},
}

local function start_demo()
    math.randomseed(os.time())
    local pool = {'Aldric', 'Brisa', 'Corwin', 'Delphi', 'Elowen', 'Faros', 'Garnet', 'Hollis', 'Isolde', 'Jorah', 'Kestrel', 'Lumen'}
    for i = #pool, 2, -1 do local j = math.random(i); pool[i], pool[j] = pool[j], pool[i] end
    local rates = {0.95, 0.95, 0.9, 0.5, 0.2, 0.1}
    local list = {}
    for _, d in ipairs(DEMO) do
        list[#list + 1] = {name = d[2], lname = d[2]:lower(), cat = d[1], desc = d[3], rate = rates[math.random(#rates)], on = {}}
    end
    table.sort(list, function(a, b) return a.lname < b.lname end)
    gui.demo, gui.demo_list = pool, list
end

-- is this addon ticked for this column?
local function is_on(e, col)
    if gui.demo then
        if e.on[col.key] == nil then e.on[col.key] = math.random() < e.rate end
        return e.on[col.key]
    end
    local p = model.profiles[col.key] or model.profiles.global
    return p.has['addon:' .. e.lname]
end

local function filtered()
    local used
    if gs.only_used and not gui.demo then
        used = {}
        for _, key in ipairs(model.order) do
            for k in pairs(model.profiles[key].has) do used[k] = true end
        end
    end
    local q = gui.search:lower()
    local cat = gui.tab > 1 and CATS[gui.tab - 1] or nil
    local out = {}
    for _, e in ipairs(gui.demo and gui.demo_list or addon_list) do
        local ok = not used or used['addon:' .. e.lname]
        if ok and q ~= '' then
            ok = e.lname:find(q, 1, true) or e.desc:lower():find(q, 1, true)
        elseif ok and cat then
            ok = (e.cat == cat)
        end
        if ok then out[#out + 1] = e end
    end
    return out
end

local function clamp_top()
    local max = math.max(1, #shown - ROWS + 1)
    if gui.top > max then gui.top = max end
    if gui.top < 1 then gui.top = 1 end
end

local function button(fn)
    local b = {obj = T(), fn = fn, text = '', x = 0, y = 0}
    buttons[#buttons + 1] = b
    return b
end

-- Where everything sits inside the window, so dragging only has to move
-- things instead of redrawing them.
local rel = {}
local function place(obj, x, y)
    local r = rel[obj]
    if r then r[1], r[2] = x, y else rel[obj] = {x, y} end
    obj:pos(gs.pos.x + x, gs.pos.y + y)
end
-- centres a text in a strip w wide (L.gw = real width of one letter)
local function center(obj, str, x, w, y)
    place(obj, x + math.floor((w - #str * L.gw) / 2), y)
end
local function move_all()
    local px, py = gs.pos.x, gs.pos.y
    for obj, r in pairs(rel) do obj:pos(px + r[1], py + r[2]) end
end

local function cut(s, n)
    if #s > n then return s:sub(1, n - 1) .. '~' end
    return s
end

local function any_on(e)
    for _, col in ipairs(cols) do
        if not col.virtual and is_on(e, col) then return true end
    end
    return false
end

-- is this addon ticked in every list?
local function all_on(e)
    for _, col in ipairs(cols) do
        if not col.virtual and not is_on(e, col) then return false end
    end
    return true
end

local paint_row
paint_row = function(i)
    local cw, rh, pad, bs = L.cw, L.rh, L.pad, L.bs
    local mine = cols[1]
    for _, col in ipairs(cols) do if col.me then mine = col end end
    local r = rows[i]
    local e = shown[gui.top + i - 1]
    local y = L.y_list + (i - 1) * rh
    r.entry, r.y = e, y
    if e then
        local nm = cut(e.name, 19) .. (e.missing and ' ?' or '')
        r.name:text(nm)
        if e.missing then r.name:color(230, 120, 120)
        elseif gui.moving == e.name then r.name:color(255, 220, 130)
        elseif is_on(e, mine) then r.name:color(140, 235, 140)
        else r.name:color(225, 225, 225) end
        center(r.name, nm, L.name_x, L.name_w, y); r.name:show()
        local editing = gui.edit and gui.edit.name == e.name
        if editing then
            r.desc:text(gui.edit.text .. '_'); r.desc:color(255, 255, 255)
        else
            r.desc:text(cut(e.desc, 40)); r.desc:color(160, 160, 160)
        end
        place(r.desc, L.desc_x + 6, y)
        if editing or e.desc ~= '' then r.desc:show() else r.desc:hide() end
        if hov_row == i then
            place(rowhl, 2, y); rowhl:size(W - 4, rh); rowhl:show()
        end
        -- the Reload button: restarts this one addon wherever it's ticked
        r.rl:text('[R]')
        if gui.armed and gui.armed.lname == e.lname and gui.armed.key == '*reload' then r.rl:color(255, 220, 130)
        elseif hov_row == i and hov_col == -1 then r.rl:color(255, 255, 255)
        elseif any_on(e) then r.rl:color(140, 200, 255)
        else r.rl:color(90, 100, 125) end
        center(r.rl, '[R]', L.rl_x, L.rl_w, y); r.rl:show()
        -- the All box: green = on for everyone, green ring = on for some, grey = on for no one
        local ab = r.allbox
        if not ab then ab = I(58, 64, 84, 255); r.allbox = ab end
        local hot0 = (hov_row == i and hov_col == 0)
        local full, some = all_on(e), any_on(e)
        if gui.armed and gui.armed.lname == e.lname and gui.armed.key == '*all' then ab:color(255, 255, 255)
        elseif full then ab:color(hot0 and 150 or 95, hot0 and 255 or 220, hot0 and 165 or 115)    -- green: everyone
        elseif some then ab:color(hot0 and 150 or 95, hot0 and 255 or 220, hot0 and 165 or 115)    -- green too, hollow (below)
        elseif hot0 then ab:color(105, 115, 150)
        else ab:color(58, 64, 84) end                                                              -- grey: no one
        local ax = L.all_x + math.floor((L.all_w - bs) / 2)
        place(ab, ax, y + 3)
        ab:size(bs, bs); ab:show()
        -- "some but not everyone": a dark centre, so the box reads as a green ring
        local mk = r.allmark
        if not mk then mk = I(14, 18, 30, 255); r.allmark = mk end
        if some and not full then
            local t = math.max(2, math.floor(bs / 4))
            place(mk, ax + t, y + 3 + t); mk:size(bs - t * 2, bs - t * 2); mk:show()
        else
            mk:hide()
        end
        for c, col in ipairs(cols) do
            local ck = r.checks[c]
            if not ck then ck = I(60, 66, 84, 255); r.checks[c] = ck end
            local on = is_on(e, col)
            local hot = (hov_row == i and hov_col == c)
            local a = gui.armed
            if a and a.lname == e.lname and a.key == col.key then ck:color(255, 255, 255)   -- clicked once
            elseif on and col.virtual then ck:color(215, 195, 110)
            elseif on then ck:color(hot and 150 or 95, hot and 255 or 220, hot and 165 or 115)
            elseif hot then ck:color(105, 115, 150)
            else ck:color(58, 64, 84) end
            place(ck, col.x + math.floor((col.w - bs) / 2), y + 3)
            ck:size(bs, bs); ck:show()
        end
        for c = #cols + 1, #r.checks do r.checks[c]:hide() end
    else
        if i == 1 and #shown == 0 then
            r.name:text('No addons match.'); r.name:color(170, 170, 170); place(r.name, L.name_x + 6, y); r.name:show()
        else
            r.name:hide()
        end
        r.desc:hide(); r.rl:hide()
        if r.allbox then r.allbox:hide() end
        if r.allmark then r.allmark:hide() end
        for c = 1, #r.checks do r.checks[c]:hide() end
    end
end

local draw
draw = function()
    if not gui.open then return end
    local cw, rh, pad = metrics()
    local gw = gs.size * 0.745                 -- real width of one letter, for centring
    local gap = 6
    -- boxed parts side by side: Addon | What It Does | Reload | All | characters
    local name_x, name_w = pad, math.floor(cw * 21)
    local desc_x, desc_w = name_x + name_w + gap, math.floor(cw * 37)
    local rl_x, rl_w = desc_x + desc_w + gap, math.floor(cw * 8)
    local all_x, all_w = rl_x + rl_w + gap, math.floor(cw * 5)
    local chars_x = all_x + all_w + gap
    local cx = chars_x + 4
    for _, col in ipairs(cols) do              -- each column is as wide as its name
        col.x, col.w = cx, math.floor(cw * (math.max(#col.label, 4) + 1.5))
        cx = cx + col.w
    end
    local chars_w = cx + 4 - chars_x
    W = math.max(chars_x + chars_w + pad, math.floor(cw * 97) + pad * 2)
    local y_tabs  = pad + math.floor(rh * 1.4)
    local y_tools = y_tabs + math.floor(rh * 1.5)
    local y_head  = y_tools + math.floor(rh * 1.6)
    local y_list  = y_head + rh + 5
    local y_bot   = y_list + ROWS * rh + 3
    local y_foot  = y_bot + 7
    H = y_foot + math.floor(rh * 3.2) + pad
    local bs = rh - 6
    L.y_list, L.y_head, L.rh, L.pad, L.cw, L.gw, L.bs = y_list, y_head, rh, pad, cw, gw, rh - 6
    L.name_x, L.name_w, L.desc_x, L.all_x, L.all_w = name_x, name_w, desc_x, all_x, all_w
    L.rl_x, L.rl_w, L.desc_w, L.y_bot = rl_x, rl_w, desc_w, y_bot
    L.sx, L.sy, L.sw, L.sh = pad, y_tools - 2, math.floor(cw * 27), rh

    shown = filtered()
    clamp_top()

    place(bg, 0, 0); bg:size(W, H); bg:alpha(gui.demo and 255 or 225); bg:show()
    place(head, 0, 0); head:size(W, pad + rh + 2); head:show()

    -- a border around each part of the list, with a line under its heading
    local top, under = y_head - 4, y_head + rh + 1
    local function line(n, x, y, w, h) local l = lines[n]; place(l, x, y); l:size(w, h); l:show() end
    local function box(n, x, w)
        local b = (n - 1) * 5
        line(b + 1, x, top, w, 1); line(b + 2, x, y_bot, w, 1)
        line(b + 3, x, top, 1, y_bot - top + 1); line(b + 4, x + w - 1, top, 1, y_bot - top + 1)
        line(b + 5, x, under, w, 1)
    end
    box(1, name_x, name_w); box(2, desc_x, desc_w); box(3, all_x, all_w); box(4, chars_x, chars_w)
    box(5, rl_x, rl_w)

    title:text('AddonManager'); title:color(255, 220, 130); place(title, pad, pad); title:show()
    b_close.text = '[X]'; b_close.x, b_close.y = W - pad - cw * 3, pad
    b_reload.text = gui.confirm_reload and '[Sure? Click again]' or '[Reload my addons]'
    b_reload.x, b_reload.y = b_close.x - cw * (#b_reload.text + 2), pad
    b_lock.text = gs.locked and '[Locked]' or '[Unlocked]'
    b_lock.x, b_lock.y = b_reload.x - cw * (#b_lock.text + 2), pad
    b_click.text = gs.double_click and '[Click: double]' or '[Click: single]'
    b_click.x, b_click.y = b_lock.x - cw * (#b_click.text + 2), pad

    -- tabs
    local searching = gui.search ~= ''
    local total = 0
    for _, t in ipairs(tabs) do total = total + (#t.label + 2) * cw end
    local x = math.floor((W - total) / 2)      -- the row of tabs sits in the middle
    tabhl:hide()
    for i, t in ipairs(tabs) do
        t.x, t.y, t.w, t.h = x, y_tabs, (#t.label + 2) * cw, rh
        t.obj:text(t.label); center(t.obj, t.label, x, t.w, y_tabs)
        if gui.moving then
            if i == 1 then t.obj:color(110, 110, 110) else t.obj:color(255, 220, 130) end
        elseif searching then
            t.obj:color(130, 130, 130)
        elseif i == gui.tab then
            t.obj:color(255, 255, 255)
            place(tabhl, x, y_tabs - 2); tabhl:size(t.w, rh + 2); tabhl:show()
        else
            t.obj:color(140, 200, 255)
        end
        t.obj:show()
        x = x + t.w
    end

    -- search box and options
    place(sbox, L.sx, L.sy); sbox:size(L.sw, L.sh)
    if gui.focus then sbox:color(60, 80, 130) else sbox:color(34, 40, 62) end
    sbox:show()
    if gui.focus then
        search_txt:text('Search: ' .. gui.search .. '_'); search_txt:color(255, 255, 255)
    elseif searching then
        search_txt:text('Search: ' .. gui.search); search_txt:color(255, 255, 255)
    else
        search_txt:text('Search: (click, then type)'); search_txt:color(150, 150, 150)
    end
    place(search_txt, pad + 4, y_tools); search_txt:show()

    b_clear.text = searching and '[clear]' or ''
    b_clear.x, b_clear.y = pad + cw * 28, y_tools
    b_used.text = gs.only_used and '[Show: in use]' or '[Show: all]'
    b_used.x, b_used.y = pad + cw * 37, y_tools
    b_apply.text = gs.apply_now and '[Load now: on]' or '[Load now: off]'
    b_apply.x, b_apply.y = b_used.x + cw * (#b_used.text + 2), y_tools
    b_dn.text = '[Down]'; b_dn.x, b_dn.y = W - pad - cw * 6, y_tools
    b_up.text = '[Up]';   b_up.x, b_up.y = b_dn.x - cw * 5, y_tools
    local last = math.min(#shown, gui.top + ROWS - 1)
    local pl = #shown == 0 and '0 of 0' or ('%d-%d of %d'):format(gui.top, last, #shown)
    pos_lbl:text(pl); pos_lbl:color(200, 200, 200)
    place(pos_lbl, b_up.x - cw * (#pl + 1), y_tools); pos_lbl:show()

    for _, b in ipairs(buttons) do
        b.w, b.h = #b.text * cw, rh
        b.obj:text(b.text); place(b.obj, b.x, b.y)
        if b == b_reload and gui.confirm_reload then b.obj:color(255, 110, 110)
        elseif b == b_lock and gs.locked then b.obj:color(255, 220, 130)
        else b.obj:color(140, 200, 255) end
        if b.text ~= '' then b.obj:show() else b.obj:hide() end
    end

    -- column headings
    h_name:text('Addon'); h_name:color(200, 200, 200); center(h_name, 'Addon', name_x, name_w, y_head); h_name:show()
    h_desc:text('What It Does'); h_desc:color(200, 200, 200); center(h_desc, 'What It Does', desc_x, desc_w, y_head); h_desc:show()
    h_all:text('All'); h_all:color(200, 200, 200); center(h_all, 'All', all_x, all_w, y_head); h_all:show()
    h_rl:text('Reload'); h_rl:color(200, 200, 200); center(h_rl, 'Reload', rl_x, rl_w, y_head); h_rl:show()
    for c, col in ipairs(cols) do
        local h = heads[c]
        if not h then h = T(); heads[c] = h end
        h:text(col.label); center(h, col.label, col.x, col.w, y_head)
        if gui.grab == c then h:color(85, 95, 120)              -- being moved: its copy follows the mouse
        elseif col.me then h:color(255, 220, 130)
        elseif col.key == 'global' then h:color(150, 170, 200)
        else h:color(220, 220, 220) end
        h:show()
    end
    for c = #cols + 1, #heads do heads[c]:hide() end

    rowhl:hide()
    for i = 1, ROWS do paint_row(i) end
    if not gui.grab then
        ghost:hide()
        if ghost_bg then ghost_bg:hide(); grab_line:hide() end
    end

    -- key: a colour block, then what it means
    local key = {{95, 220, 115, 'On'}, {95, 220, 115, 'On for some'}, {58, 64, 84, 'Off'}}
    local kx = pad + 2
    for n, k in ipairs(key) do
        leg[n]:color(k[1], k[2], k[3])
        place(leg[n], kx, y_foot + 3); leg[n]:size(bs, bs); leg[n]:show()
        if n == 2 then                             -- the ring, as in the All column
            local t = math.max(2, math.floor(bs / 4))
            place(leg_mark, kx + t, y_foot + 3 + t); leg_mark:size(bs - t * 2, bs - t * 2); leg_mark:show()
        end
        legend[n]:text(k[4]); legend[n]:color(170, 170, 170); place(legend[n], kx + bs + 5, y_foot); legend[n]:show()
        kx = kx + bs + 5 + math.floor(cw * (#k[4] + 2))
    end

    if gui.edit then
        footer:text(('Typing a note for %s: Enter saves it, Esc cancels.\nLeave it empty and press Enter to go back to the automatic note.'):format(gui.edit.name))
        footer:color(255, 220, 130)
    elseif gui.moving then
        footer:text(('Moving %s: click the tab to put it under.\nRight-click or Esc to cancel.'):format(gui.moving))
        footer:color(255, 220, 130)
    else
        if gs.locked then
            footer:text('Locked: boxes can\'t be changed. Click [Locked] at the top to unlock.')
        else
            footer:text((gs.double_click and 'Double-click' or 'Click') .. ' a box to change it - saved at once. [R] restarts that addon. Red ? = folder missing.\n' ..
                'Right-click an addon: change its tab. Double-click a note: edit it. Drag a character\'s name: reorder.')
        end
        if gs.locked and gui.flash_lock then footer:color(255, 220, 130) else footer:color(170, 170, 170) end
    end
    place(footer, pad, y_foot + rh); footer:show()
end

local function hide_all()
    for _, o in ipairs(objs) do o:hide() end
    for _, i in ipairs(imgs) do i:hide() end
end

local function close_window()
    gui.open, gui.focus, gui.moving, drag, hov_row, hov_col = false, false, nil, nil, nil, nil
    gui.edit, gui.grab, gui.armed = nil, nil, nil
    hide_all()
end

---------------------------------------------------------------- editing
local function apply_change(key, which, name)
    if profile_key() ~= key or not usable('addon', name) then return end
    if which == 'u' then common_loaded['addon:' .. name:lower()] = nil end
    windower.send_command(CMD.addon[which] .. name)
end

local function toggle(entry, col)
    if gui.demo then                              -- demo: flip the made-up tick only
        entry.on[col.key] = not is_on(entry, col)
        draw(); return
    end
    load_model()                                  -- fresh copy from disk
    local p = model.profiles[col.key]
    if not p then
        p = new_profile(col.name)
        for _, it in ipairs(model.profiles.global.items) do add_item(p, it.kind, it.name) end
        model.profiles[col.key] = p; model.order[#model.order + 1] = col.key
        windower.add_to_chat(207, ('[am] Made %s their own list, copied from Global.'):format(col.name))
    end
    local k = 'addon:' .. entry.lname
    local which
    if p.has[k] then
        for i = #p.items, 1, -1 do
            if p.items[i].kind == 'addon' and p.items[i].name:lower() == entry.lname then table.remove(p.items, i) end
        end
        p.has[k] = nil; which = 'u'
    else
        add_item(p, 'addon', entry.name); which = 'l'
    end
    if not save_model() then return end
    windower.send_ipc_message('am|reload')
    if gs.apply_now then
        apply_change(col.key, which, entry.name)
        windower.send_ipc_message(('am|apply|%s|%s|%s'):format(col.key, which, entry.name))
    end
    build_cols(); draw()
end

-- "+ all" / "- all": add the addon to, or remove it from, Global and every
-- character's list in one go.
local function set_all(entry, on)
    if gui.demo then
        for _, col in ipairs(cols) do entry.on[col.key] = on end
        draw(); return
    end
    load_model()                                  -- fresh copy from disk
    local k = 'addon:' .. entry.lname
    local changed = {}
    for _, key in ipairs(model.order) do
        local p = model.profiles[key]
        if on and not p.has[k] then
            add_item(p, 'addon', entry.name); changed[#changed + 1] = key
        elseif not on and p.has[k] then
            for i = #p.items, 1, -1 do
                if p.items[i].kind == 'addon' and p.items[i].name:lower() == entry.lname then table.remove(p.items, i) end
            end
            p.has[k] = nil; changed[#changed + 1] = key
        end
    end
    if #changed > 0 then
        if not save_model() then return end
        windower.send_ipc_message('am|reload')
        if gs.apply_now then
            local which = on and 'l' or 'u'
            for _, key in ipairs(changed) do
                apply_change(key, which, entry.name)
                windower.send_ipc_message(('am|apply|%s|%s|%s'):format(key, which, entry.name))
            end
        end
    end
    build_cols(); draw()
end

-- [R]: restarts one addon, in every game window where it's ticked for that
-- character. The lists aren't touched.
local function reload_here(name)
    local p = model.profiles[profile_key()]
    if p and p.has['addon:' .. name:lower()] and usable('addon', name) then
        windower.send_command('lua r ' .. name)
        return true
    end
end

local function reload_addon(entry)
    if gui.demo then return end
    load_model()
    local k, used = 'addon:' .. entry.lname, false
    for _, key in ipairs(model.order) do if model.profiles[key].has[k] then used = true end end
    if not used then
        windower.add_to_chat(207, ('[am] %s isn\'t ticked for anyone, so there\'s nothing to reload.'):format(entry.name))
        return
    end
    reload_here(entry.name)
    windower.send_ipc_message('am|rl|' .. entry.name)
    windower.add_to_chat(207, ('[am] Reloading %s wherever it\'s ticked.'):format(entry.name))
end

local function delete_list(name)
    load_model()
    local key = (name or ''):lower()
    if key == '' or key == 'global' or not model.profiles[key] then
        windower.add_to_chat(207, '[am] No list by that name. Use //am deletelist <character>.')
        return
    end
    local shown_name = model.profiles[key].name
    model.profiles[key] = nil
    for i = #model.order, 1, -1 do if model.order[i] == key then table.remove(model.order, i) end end
    if save_model() then
        windower.send_ipc_message('am|reload')
        windower.add_to_chat(207, ('[am] Deleted %s\'s list - they use Global from their next login.'):format(shown_name))
    end
    if gui.open then build_cols(); draw() end
end

local function set_cat(name, cat)
    if not save_user(name, cat, nil) then return end
    refresh_info()
    windower.send_ipc_message('am|reload')
    windower.add_to_chat(207, ('[am] %s is now under %s.'):format(name, cat))
end

local function make_window()
    if bg then return end
    bg    = I(14, 18, 30, 225)
    head  = I(35, 45, 75, 235)
    for n = 1, 25 do lines[n] = I(70, 92, 145, 255) end
    tabhl = I(60, 80, 130, 235)
    sbox  = I(34, 40, 62, 255)
    rowhl = I(120, 160, 255, 45)
    title = T()
    b_close = button(function() close_window() end)
    b_lock = button(function() gs.locked = not gs.locked; gui.armed = nil; gs:save() end)
    b_click = button(function() gs.double_click = not gs.double_click; gui.armed = nil; gs:save() end)
    b_reload = button(function()
        if gui.confirm_reload then gui.confirm_reload = false; windower.send_command('am reloadaddons')
        else gui.confirm_reload = true end
    end)
    local labels = {'All'}
    for _, c in ipairs(CATS) do labels[#labels + 1] = c end
    for i, label in ipairs(labels) do tabs[i] = {obj = T(), label = label} end
    search_txt = T()
    b_clear = button(function() gui.search = ''; gui.top = 1 end)
    b_used  = button(function() gs.only_used = not gs.only_used; gui.top = 1; gs:save() end)
    b_apply = button(function() gs.apply_now = not gs.apply_now; gs:save() end)
    b_up    = button(function() gui.top = gui.top - ROWS end)
    b_dn    = button(function() gui.top = gui.top + ROWS end)
    pos_lbl, h_name, h_desc, h_all, h_rl = T(), T(), T(), T(), T()
    for i = 1, ROWS do rows[i] = {name = T(), desc = T(), rl = T(), checks = {}} end
    footer, legend = T(), {}
    for n = 1, 3 do leg[n] = I(58, 64, 84, 255); legend[n] = T() end
    leg_mark = I(14, 18, 30, 255)
    ghost = T()
end

local function open_window()
    load_model(); load_user(); scan_addons(); make_window(); build_cols()
    gui.open = true; gui.top = 1; gui.moving = nil; gui.focus = false
    draw()
end

local function hit(b, x, y)
    local bx, by = gs.pos.x + b.x, gs.pos.y + b.y
    return b.w and b.w > 0 and x >= bx and x <= bx + b.w and y >= by and y <= by + b.h
end

-- which character heading is under the mouse (never Global, never a character without a list)
local function head_at(x, y)
    if not L.rh then return nil end
    local rx, ry = x - gs.pos.x, y - gs.pos.y
    if ry < L.y_head - 2 or ry > L.y_head + L.rh then return nil end
    for n, col in ipairs(cols) do
        if n > 1 and not col.virtual and col.x and rx >= col.x and rx < col.x + col.w then return n end
    end
end

-- While a name is dragged: which column it would land on. Global and All are
-- off limits; "limit" is the first column a character may take.
local function grab_target(x)
    local rx = x - gs.pos.x
    local first, last
    for n, col in ipairs(cols) do
        if n > 1 and not col.virtual then first = first or n; last = n end
    end
    if not first then return nil end
    if rx < cols[first].x then return nil, first end          -- over Global / All: not allowed
    for n = first, last do
        if rx < cols[n].x + cols[n].w then return n end
    end
    return last
end

-- The name follows the mouse; a line shows where it will go (blue), or a red
-- line at the edge of Global when it can't go any further left.
local function paint_grab(x)
    local from = gui.grab
    local col = cols[from]
    if not col then return end
    if not ghost_bg then ghost_bg = I(35, 45, 75, 245); grab_line = I(120, 230, 255, 255) end
    local rx = x - gs.pos.x
    local tw = math.floor(#col.label * L.gw) + 12
    local gx, gy = rx - math.floor(tw / 2), L.y_list + 1
    place(ghost_bg, gx, gy - 1); ghost_bg:size(tw, L.rh); ghost_bg:show()
    ghost:text(col.label); ghost:color(120, 230, 255); place(ghost, gx + 4, gy - 1); ghost:show()
    local to, limit = grab_target(x)
    local top = L.y_head - 4
    local lx
    if limit then
        grab_line:color(255, 70, 70); lx = cols[limit].x - 2
    elseif to and to > from then
        grab_line:color(120, 230, 255); lx = cols[to].x + cols[to].w - 2
    elseif to and to < from then
        grab_line:color(120, 230, 255); lx = cols[to].x - 2
    end
    if lx then
        place(grab_line, lx, top); grab_line:size(3, L.y_bot - top + 1); grab_line:show()
    else
        grab_line:hide()
    end
end

-- moves one character's column to where another one is; the order is the order
-- of the lists in settings.xml, so every window shows the same
local function reorder(from, to)
    if gui.demo then
        table.insert(gui.demo, to - 1, table.remove(gui.demo, from - 1))
        build_cols(); return
    end
    local fkey, tkey = cols[from].key, cols[to].key
    load_model()                                  -- fresh copy from disk
    local fi, ti
    for i, key in ipairs(model.order) do
        if key == fkey then fi = i elseif key == tkey then ti = i end
    end
    if fi and ti then
        table.remove(model.order, fi)
        table.insert(model.order, ti, fkey)
        if save_model() then windower.send_ipc_message('am|reload') end
    end
    build_cols()
end

local function row_col_at(x, y)
    if not L.rh then return nil end
    local rx, ry = x - gs.pos.x, y - gs.pos.y - L.y_list
    if rx < 0 or rx > W or ry < 0 or ry >= ROWS * L.rh then return nil end
    local i = math.floor(ry / L.rh) + 1
    if not rows[i] or not rows[i].entry then return nil end
    local c
    if rx >= L.rl_x and rx < L.rl_x + L.rl_w then c = -1 end         -- the [R] reload button
    if rx >= L.all_x and rx < L.all_x + L.all_w then c = 0 end       -- the "+ all / - all" button
    for n, col in ipairs(cols) do
        if col.x and rx >= col.x and rx < col.x + col.w then c = n end
    end
    return i, c
end

windower.register_event('mouse', function(t, x, y, delta, blocked)
    if not gui.open or blocked then return end
    local inside = x >= gs.pos.x and x <= gs.pos.x + W and y >= gs.pos.y and y <= gs.pos.y + H

    if t == 0 then                                   -- move
        if drag then
            gs.pos.x, gs.pos.y = x - drag.dx, y - drag.dy
            local now = os.clock()
            if now - (drag.t or 0) >= 0.016 then drag.t = now; move_all() end
            return true
        end
        if gui.grab then paint_grab(x); return true end
        local i, c
        if inside then i, c = row_col_at(x, y) end
        if i ~= hov_row or c ~= hov_col then
            local old = hov_row
            hov_row, hov_col = i, c
            gui.armed = nil
            if not i then rowhl:hide() end
            if old and old ~= i then paint_row(old) end
            if i then paint_row(i) end
        end
        return
    end
    if t == 1 then                                   -- left down
        if not inside then
            if gui.focus then gui.focus = false; draw() end
            return
        end
        local was_focus = gui.focus or gui.edit ~= nil
        gui.focus = false
        gui.edit = nil                               -- clicking anywhere drops a half-typed note
        gui.flash_lock = false
        local was_confirm = gui.confirm_reload
        for _, b in ipairs(buttons) do
            if b.fn and b.text ~= '' and hit(b, x, y) then
                if b ~= b_reload then gui.confirm_reload = false end
                b.fn(); if gui.open then draw() end
                return true
            end
        end
        gui.confirm_reload = false
        for i, tb in ipairs(tabs) do
            if hit(tb, x, y) then
                if gui.moving then
                    if i > 1 then
                        local name = gui.moving
                        gui.moving = nil
                        if gui.demo then
                            for _, e in ipairs(gui.demo_list) do if e.name == name then e.cat = CATS[i - 1] end end
                        else
                            set_cat(name, CATS[i - 1])
                        end
                    end
                else
                    gui.tab, gui.top, gui.search = i, 1, ''
                end
                draw(); return true
            end
        end
        local sx, sy = gs.pos.x + L.sx, gs.pos.y + L.sy
        if x >= sx and x <= sx + L.sw and y >= sy and y <= sy + L.sh then
            gui.focus = true; draw(); return true
        end
        local hc = head_at(x, y)
        if hc then gui.grab = hc; gui.armed = nil; draw(); paint_grab(x); return true end   -- start moving a character
        local i, c = row_col_at(x, y)
        if i and c then
            -- boxes do nothing while locked; otherwise one click or two, as chosen
            local e, now = rows[i].entry, os.clock()
            local key = (c == -1 and '*reload') or (c == 0 and '*all') or cols[c].key
            local a = gui.armed
            if gs.locked then
                gui.armed = nil; gui.flash_lock = true; draw()
            elseif not gs.double_click or (a and a.lname == e.lname and a.key == key and now - a.t <= 0.6) then
                gui.armed = nil
                if c == -1 then reload_addon(e); paint_row(i)
                elseif c == 0 then set_all(e, not all_on(e)) else toggle(e, cols[c]) end
            else
                gui.armed = {lname = e.lname, key = key, t = now}; paint_row(i)
            end
            return true
        end
        if i and not gs.locked then                  -- double-click a note to type your own
            local rx = x - gs.pos.x
            if rx >= L.desc_x and rx < L.desc_x + L.desc_w then
                local e, now = rows[i].entry, os.clock()
                local d = gui.dclick
                if d and d.name == e.name and now - d.t <= 0.6 then
                    gui.dclick, gui.armed = nil, nil
                    gui.edit = {name = e.name, text = e.desc}
                    draw(); return true
                end
                gui.dclick = {name = e.name, t = now}
            end
        end
        if gui.armed then gui.armed = nil; draw() end
        drag = {dx = x - gs.pos.x, dy = y - gs.pos.y}
        if was_focus or was_confirm then draw() end
        return true
    end
    if t == 2 then                                   -- left up
        if gui.grab then
            local from, to = gui.grab, grab_target(x)
            gui.grab = nil
            if to and to ~= from then reorder(from, to) end
            draw(); return true
        end
        if drag then drag = nil; move_all(); gs:save(); return true end
        if inside then return true end
        return
    end
    if t == 3 and inside then                        -- right down: pick an addon to move
        local i = row_col_at(x, y)
        if gui.moving then gui.moving = nil
        elseif i and gs.locked then gui.flash_lock = true
        elseif i then gui.moving = rows[i].entry.name end
        draw(); return true
    end
    if t == 10 and inside then                       -- wheel: 3 rows a notch
        gui.top = gui.top + (delta > 0 and -3 or 3)
        draw(); return true
    end
    if inside and (t == 4 or t == 5 or t == 6) then return true end
end)

-- typing in the search box or in a note
local KEYS = {[2]='1',[3]='2',[4]='3',[5]='4',[6]='5',[7]='6',[8]='7',[9]='8',[10]='9',[11]='0',[12]='-',[13]='=',
    [16]='q',[17]='w',[18]='e',[19]='r',[20]='t',[21]='y',[22]='u',[23]='i',[24]='o',[25]='p',[26]='[',[27]=']',
    [30]='a',[31]='s',[32]='d',[33]='f',[34]='g',[35]='h',[36]='j',[37]='k',[38]='l',[39]=';',[40]="'",
    [44]='z',[45]='x',[46]='c',[47]='v',[48]='b',[49]='n',[50]='m',[51]=',',[52]='.',[53]='/',[57]=' '}
local SHIFTED = {['1']='!',['2']='@',['3']='#',['4']='$',['5']='%',['6']='^',['7']='&',['8']='*',['9']='(',['0']=')',
    ['-']='_',['=']='+',['[']='{',[']']='}',[';']=':',["'"]='"',[',']='<',['.']='>',['/']='?'}
local PASS = {[29]=true,[157]=true,[56]=true,[184]=true,[15]=true,[219]=true,[220]=true}   -- ctrl, alt, tab, win

local function typed(dik)
    local ch = KEYS[dik]
    if ch and gui.shift then ch = SHIFTED[ch] or ch:upper() end
    return ch
end

local function save_note()
    local ed = gui.edit
    gui.edit = nil
    if gui.demo then
        for _, e in ipairs(gui.demo_list) do if e.name == ed.name then e.desc = ed.text end end
        return
    end
    if save_user(ed.name, nil, ed.text) then
        refresh_info()
        windower.send_ipc_message('am|reload')
    end
end

windower.register_event('keyboard', function(dik, pressed, flags, blocked)
    if dik == 42 or dik == 54 then gui.shift = pressed; return end
    if not gui.open or not pressed then return end
    if gui.edit then                                 -- typing a note
        if PASS[dik] then return end
        if dik == 1 then gui.edit = nil
        elseif dik == 28 or dik == 156 then save_note()
        elseif dik == 14 then gui.edit.text = gui.edit.text:sub(1, -2)
        else
            local ch = typed(dik)
            if ch and #gui.edit.text < 40 then gui.edit.text = gui.edit.text .. ch end
        end
        draw()
        return true
    end
    if dik == 1 and gui.moving then gui.moving = nil; draw(); return true end
    if not gui.focus or PASS[dik] then return end
    if dik == 1 then                                 -- Esc: clear, then leave the box
        if gui.search ~= '' then gui.search = '' else gui.focus = false end
    elseif dik == 28 or dik == 156 then              -- Enter
        gui.focus = false
    elseif dik == 14 then                            -- Backspace
        gui.search = gui.search:sub(1, -2)
    else
        local ch = typed(dik)
        if ch and #gui.search < 18 then gui.search = gui.search .. ch:lower() end
    end
    gui.top = 1
    draw()
    return true
end)

---------------------------------------------------------------- other windows
windower.register_event('ipc message', function(msg)
    if msg == 'am|reload' then
        load_model(); load_user()
        if gui.open then refresh_info(); build_cols(); draw() end
        return
    end
    local rl = msg:match('^am|rl|(.+)$')
    if rl then reload_here(rl); return end
    local key, which, name = msg:match('^am|apply|([^|]+)|([lu])|(.+)$')
    if key then apply_change(key, which, name) end
end)

---------------------------------------------------------------- loading (as the original)
windower.register_event('load', function()
    windower.send_command('lua unload plugin_manager; lua unload PluginManager')   -- never run two of these
    load_model()
    load_user()
    read_blacklist()
    -- Already logged in means AddonManager itself was just reloaded: leave every
    -- addon exactly as it is. //am load loads anything on your list that isn't
    -- running; //am reload (or [Reload my addons]) restarts them all.
    if windower.ffxi.get_player() then return end
    -- Game just started: whatever is in every list is loaded once and left loaded
    local n, count = #model.order, {}
    for _, key in ipairs(model.order) do
        for _, it in ipairs(model.profiles[key].items) do
            local k = it.kind .. ':' .. it.name:lower()
            count[k] = (count[k] or 0) + 1
        end
    end
    local cmd = '@'
    for _, it in ipairs(model.profiles.global.items) do
        local k = it.kind .. ':' .. it.name:lower()
        if count[k] == n and usable(it.kind, it.name) then
            cmd = cmd .. CMD[it.kind].l .. it.name .. ';'
            common_loaded[k] = true
        end
    end
    if cmd ~= '@' then windower.send_command(cmd) end
end)

-- Unloads every addon on this character's list, then loads them all again
-- (what reloading plugin_manager used to do). Only this game window.
local function reload_mine()
    local p = model.profiles[profile_key()]; if not p then return end
    local u, l = '', '@'
    for _, it in ipairs(p.items) do
        if usable(it.kind, it.name) then
            u = u .. CMD[it.kind].u .. it.name .. ';'
            l = l .. CMD[it.kind].l .. it.name .. ';'
        end
    end
    if u == '' then return end
    windower.add_to_chat(207, '[am] Reloading this character\'s addons...')
    windower.send_command(u)
    coroutine.sleep(3)
    windower.send_command(l)
end

windower.register_event('login', function(name)
    coroutine.sleep(3)
    send_list(profile_key(name), 'l')
end)

windower.register_event('logout', function(name)
    close_window()
    send_list(profile_key(name), 'u')
end)

local function find_addon(name)
    local l = (name or ''):lower()
    for _, e in ipairs(addon_list) do if e.lname == l then return e end end
end

windower.register_event('addon command', function(cmd, ...)
    cmd = (cmd or ''):lower()
    local args = {...}
    local arg = args[1]
    if cmd == 'load' then send_list(profile_key(arg), 'l')
    elseif cmd == 'unload' then send_list(profile_key(arg), 'u')
    elseif cmd == 'size' and tonumber(arg) then
        gs.size = tonumber(arg); gs:save()
        for _, o in ipairs(objs) do o:size(gs.size) end
        draw()
    elseif cmd == 'resetpos' then
        gs.pos.x, gs.pos.y = 120, 120; gs:save(); draw()
    elseif cmd == 'find' or cmd == 'search' then
        if not gui.open then open_window() end
        gui.search = table.concat(args, ' '):lower():sub(1, 18); gui.top = 1
        draw()
    elseif cmd == 'cat' or cmd == 'desc' then
        load_model(); load_user(); scan_addons()
        local e = find_addon(arg)
        local rest = table.concat(args, ' ', 2)
        if not e then
            windower.add_to_chat(207, '[am] No addon by that name. //am cat <addon> <tab>  or  //am desc <addon> <text>')
        elseif cmd == 'cat' then
            local cat = find_cat(rest)
            if cat then set_cat(e.name, cat)
            else windower.add_to_chat(207, '[am] Tabs: ' .. table.concat(CATS, ', ')) end
        else
            if save_user(e.name, nil, (rest:gsub('|', '/'))) then
                refresh_info()
                windower.send_ipc_message('am|reload')
                windower.add_to_chat(207, ('[am] Note for %s saved.'):format(e.name))
            end
        end
        if gui.open then draw() end
    elseif cmd == 'click' and (arg == 'single' or arg == 'double') then
        gs.double_click = (arg == 'double'); gs:save()
        windower.add_to_chat(207, '[am] Boxes now need a ' .. arg .. ' click.')
        draw()
    elseif cmd == 'demo' then
        -- made-up characters, addons and ticks (nothing is saved or changed) so a
        -- screenshot gives nothing away; //am demo again turns it off
        if gui.demo then gui.demo, gui.demo_list = nil, nil else start_demo() end
        gui.top, gui.moving = 1, nil
        if not gui.open then open_window() else build_cols(); draw() end
    elseif cmd == 'reloadaddons' or cmd == 'reload' then
        load_model(); reload_mine()
    elseif cmd == 'deletelist' then
        delete_list(arg)
    elseif cmd == '' or cmd == 'gui' or cmd == 'show' then
        if gui.open then close_window() else open_window() end
    else
        windower.add_to_chat(207, '[am] //am (window), //am find <text>, //am load|unload [name], //am cat <addon> <tab>, ' ..
            '//am desc <addon> <text>, //am reloadaddons, //am deletelist <name>, //am demo, //am size <n>, //am resetpos')
    end
end)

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

  //adm                        open / close the window   (//pm still works too)
  //adm find <text>            open the window with that search
  //adm load [name]            load a character's list (default: you)
  //adm unload [name]          unload a character's list
  //adm add <addon> [who]      add an addon to a list, so it loads next time (same as
                               double-clicking its box). who: nothing = you, a
                               character's name (one or more), global, or all
  //adm remove <addon> [who]   take it off those lists the same way
  //adm cat <addon> <tab>      move an addon to another tab
  //adm desc <addon> <text>    change the note shown next to an addon
  //adm click single|double    whether a box needs one click or two
  //adm sync on|off            share this window's position, size and options with every character
  //adm sync <addon>           copy this character's position/size for that addon to every character
  //adm sync all               the same for every addon in use. Characters that aren't logged in get it too
                               (like others on the same account, which can never be on together)
  //adm sync alts              only those that aren't logged in, every addon in use
  //adm sync from <name>       the other way round: the character you are on takes that one's look and options
  //adm reload                 unload and load again every addon on your list
  //adm reloadall              the same, in every game window at once
  //adm theme <name>           switch every themed addon (EquipViewerPlus, InvSpacePlus)
                               to that colour theme, in every game window. //adm theme lists them;
                               //adm theme <name> here = only this window
  //adm all <command>          run a command in every game window, e.g. //adm all theme water,
                               //adm all evp theme next, //adm all isp theme next. An AddonManager command
                               (theme, reload, size...) runs as //adm in each window; anything else
                               runs as it is (an addon's command)
  //adm deletelist <name>      delete a character's list (they use Global)
  //adm demo                   made-up characters and addons (for screenshots)
  //adm size <n>               text size of the window (default 10)
  //adm resetpos               move the window back to the top-left

In the window:
  * Tabs along the top sort the addons into groups. "All" shows everything.
    "Recently Added" lists addons that appeared in your addons folder in the
    last 30 days; "Recently Adjusted" lists ones whose code (an update) or
    data/settings.xml changed in the last 30 days. Both start empty: they
    count from the first time this version runs.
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
  * [S] on each row copies that addon's display settings (position, size,
    fonts, colours) from the character you are on to every character.
    Addons keep these in different places, so it looks for them:
      - files named after the character, in any form (Name.xml,
        settings_name.xml, display_pos_Name.lua...), XML or Lua, if
        they hold position or size settings - each other character's
        matching file gets the same values;
      - otherwise the shared data/settings.xml: Global gets this
        character's values and the others' own values for those are
        removed, so everyone shares them.
    Settings inside groups are found too (XivParty's party / alliance
    lists). On/off choices and everything else are left alone, and each
    changed file gets a copy beside it ending in .adm-backup. A character
    with no file for the addon yet is skipped, and the chat line says so.
    The addon is unloaded in every window while this happens, then loaded
    again.
  * [Sync: on] in the title bar shares THIS window's position, size and
    options: your other characters copy them straight away and whenever
    they load. Only one character can be the Sync character at a time.
    It's saved at once, and (if "Load now" is on) loaded or unloaded right
    away on that character - even in another game window.
  * Global is used by any character without a list of their own. Clicking a
    box for such a character first makes them a list, copied from Global.
  * Mouse wheel scrolls 3 rows; [Up] / [Down] move a page. When the list is
    longer than the window, a scroll bar appears on the right: drag its
    handle, or click above or below it to move a page. Hold Ctrl and
    turn the wheel over the window to make it bigger or smaller.
  * Esc closes the window (unless you're typing in the game's chat line).
  * Click the search box and type to filter by name or note. Esc clears it
    (a second Esc closes the window).
  * The A-Z row under the search box shows only the addons whose names
    start with that letter, from every tab (# = names starting with a
    number). Or just press the letter while the mouse is over the window.
    Click the letter again, press Esc, or click a tab to show everything.
  * Right-click an addon, then click a tab, to move it to that tab.
  * Double-click an addon's note to type your own (Enter saves, Esc
    cancels). Notes come from, in this order: ones you typed (saved in
    data/catalog.txt), the built-in catalog.lua, Windower's own addon
    descriptions, then the first describing line of the addon's readme.
  * Drag a character's name left or right to change the order of the
    columns (Global and All stay put).
  * Double-click a name to show only the addons that character loads,
    with everyone else's boxes still alongside. Double-click it again to
    show everything.
  * The Outside column marks addons Windower loads by itself ("launcher",
    "init.txt" or "both"), and they count as in use for [Show: in use].
  * The last line at the bottom counts the addons Windower loads by itself
    (switched on in the launcher, or "lua load" lines in scripts/init.txt).
    Those load whatever is ticked here, so switch them off there if you want
    to manage them here. [Open init.txt] opens that file.
  * Rest the mouse on a title-bar button, [R], [S] or an All box for a short
    explanation of what it does.
  * Drag the window from anywhere that isn't a button, box or name.
  * [Reload my addons] (or //adm reload) restarts every addon on this
    character's list. [Reload everyone] (or //adm reloadall) does that in
    every game window, each for its own character. Reloading AddonManager itself touches nothing;
    //adm load loads whatever on your list isn't running yet.

Multibox safe: every change re-reads the file from disk first and changes
only that one entry, then tells the other windows to re-read it. The window's
position and options are saved per character in data/gui.xml. Tabs and notes
you change are saved in data/catalog.txt (shared by all characters).
]]

_addon.version = '3.1.1'
_addon.author = 'Byrth (GUI: Draylo)'
_addon.name = 'AddonManager'
_addon.commands = {'adm', 'pm', 'addonmanager'}   -- not 'am': Windower's AnsweringMachine uses that
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off addonmanager: Windower draws them)
require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)
require('retire').setup({'plugin_manager', 'PluginManager'})          -- offers to rename the old addon this replaces (//<command> retire)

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

local gs = config.load('data/gui.xml', {pos = {x = 120, y = 120}, size = 10, apply_now = true, only_used = false, locked = false, double_click = true, sync = false, layout_t = 0})

-- Window sync (off by default). The character with [Sync: on] writes this
-- window's position, size and options to data/layout_shared.txt whenever they
-- change; every other character copies them at once and when it loads. Only
-- the Sync character ever writes that file.
local LAYOUT_PATH = windower.addon_path .. 'data/layout_shared.txt'
local function publish_layout()
    gs.layout_t = os.time()
    local text = table.concat({gs.layout_t, gs.pos.x, gs.pos.y, gs.size, tostring(gs.double_click),
        tostring(gs.only_used), tostring(gs.apply_now)}, '|')
    local tmp = LAYOUT_PATH .. '.tmp'
    local f = io.open(tmp, 'w')
    if f then
        f:write(text); f:close()
        os.remove(LAYOUT_PATH)
        if not os.rename(tmp, LAYOUT_PATH) then os.remove(tmp) end
    end
    windower.send_ipc_message('am|layout|' .. text)
end

local function save_gs()
    if gs.sync then publish_layout() end
    config.save(gs)
end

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
    'license', 'licence', 'credit', 'thanks', 'note', 'requirement', 'requires', 'changelog', 'update', 'http', 'www.',
    -- setup instructions say how to install it, not what it does
    'to install', 'to use', 'to load', 'to get', 'to start', 'place ', 'copy ', 'put ', 'unzip', 'extract', 'drop ',
    'move ', 'load ', 'type ', 'run ', 'open ', 'simply ', 'just ', 'first', 'step ', 'see ', 'for more', 'please',
    'if you', 'you can', 'you need', 'you must', 'you will', 'make sure', 'in order', 'warning', 'todo', 'lua ',
    'this addon requires', 'this requires', 'once ', 'after ', 'then ', 'next'}
local SKIP_HAS = {'addons folder', 'addons directory', 'windower/addons', 'windower\\addons', '.lua', '.zip', 'init.txt',
    'lua load', 'lua l ', 'github.com'}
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
            for _, w in ipairs(SKIP_HAS) do if low:find(w, 1, true) then ok = false end end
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
local first_letter, pick_letter
local gui = {open = false, tab = 1, top = 1, search = '', letter = nil, focus = false, moving = nil, shift = false}
local objs, imgs = {}, {}   -- every text / image, for show/hide
local buttons = {}          -- {obj, x, y, w, h, text, fn}
local tabs, rows, heads = {}, {}, {}
local cols = {}             -- one per character list, then Global
local addon_list, shown = {}, {}
local bg, head, tabhl, rowhl, sbox
gui.abc = {list = {}}         -- the A-Z row: .hl highlight, .lbl label, .list buttons
local title, h_name, h_desc, search_txt, pos_lbl, footer
local b_close, b_clear, b_used, b_apply, b_up, b_dn, b_reload, b_lock, b_click, b_reall, b_init, b_sync
local outside                -- the line about addons loaded outside AddonManager
local n_launcher, n_init = 0, 0
local outside_of = {}        -- addon name -> 'launcher', 'init.txt' or 'both': loads outside AddonManager
local h_all, h_rl, h_out, legend, legend_more
local leg = {}               -- the colour blocks in the key at the bottom
local leg_mark
local focus_hl
local ghost, ghost_bg, grab_line   -- shown while a character's name is being dragged
local sb_track, sb_thumb           -- the scroll bar beside the list
local lines = {}             -- thin borders around each section
local W, H = 0, 0
local L = {}                -- layout numbers from the last draw
local drag, hov_row, hov_col
local tip_txt, tip_bg, tip_key   -- hover help

local function metrics()
    local cw = gs.size * 0.86
    local rh = math.floor(gs.size * 1.9)
    return cw, rh, 8
end

local function T()
    gui.made = (gui.made or 0) + 1
    local t = texts.new('', {pos = {x = 0, y = 0},
        text = {size = gs.size, font = 'Consolas', stroke = {width = 1, alpha = 220}},
        bg = {visible = false}, flags = {draggable = false}})
    -- setting the same text again still makes Windower rebuild it, and the window resets every
    -- row on each redraw, so an unchanged text is skipped
    local last
    t.text = function(self, str)
        if str == nil then return texts.text(self) end
        if str == last then return end
        last = str
        return texts.text(self, str)
    end
    objs[#objs + 1] = t
    return t
end

-- Windower always draws text above images, and newer text above older text, so a background made as an
-- image lets every addon's text show through it. Every box here is a "slab" instead: a line of invisible
-- characters whose background is the colour wanted, padded out to the size wanted. Text made after a
-- slab sits on it; other addons' older text and all images stay below the window.
local I     -- makes one box (a slab); its helpers live in this block so they don't use up the file's 200 locals
do
    local slab_m = nil                      -- measured size of one slab character: {cw = width, lh = line height}
    local slabs_live = setmetatable({}, {__mode = 'k'})
    local slab_probe = texts.new(('.'):rep(100), {pos = {x = 0, y = 0},
        text = {font = 'Consolas', size = 1, alpha = 0, stroke = {width = 0, alpha = 0}},
        bg = {visible = false, alpha = 0}, flags = {draggable = false}, padding = 0})
    slab_probe:show()
    -- 11 stacked lines: stacked lines sit closer together than one line is tall, so their spacing is measured too
    local slab_probe2 = texts.new(('.\n'):rep(10) .. '.', {pos = {x = 0, y = 0},
        text = {font = 'Consolas', size = 1, alpha = 0, stroke = {width = 0, alpha = 0}},
        bg = {visible = false, alpha = 0}, flags = {draggable = false}, padding = 0})
    slab_probe2:show()
    local function slab_render(o)
        if not o.vis or o.w < 1 or o.h < 1 or not slab_m then o.t:hide(); return end
        local cw, lh, step = slab_m.cw, slab_m.lh, slab_m.step or slab_m.lh
        local pad = math.max(0, math.floor((o.h - lh) / 2))
        local lines = 1
        if o.w - pad * 2 < cw then                  -- taller than wide: stack lines instead
            pad = math.max(0, math.floor((o.w - cw) / 2))
            lines = math.max(1, math.floor((o.h - pad * 2 - lh) / step + 1 + 0.5))   -- one line, then 'step' for each more
        end
        local n = math.max(1, math.floor((o.w - pad * 2) / cw + 0.5))
        local line, t = ('.'):rep(n), {}
        for i = 1, lines do t[i] = line end
        o.t:pad(pad); o.t:text(table.concat(t, '\n'))
        o.t:bg_color(o.c[1], o.c[2], o.c[3]); o.t:bg_alpha(o.a)
        o.t:pos(o.x, o.y); o.t:show()
        o.rw, o.rh, o.rm = o.w, o.h, slab_m        -- what the text was built for
    end
    local Slab = {}
    Slab.__index = Slab
    function Slab:pos(x, y)
        if x == nil then return self.x, self.y end
        self.x, self.y = x, y; self.t:pos(x, y)
    end
    function Slab:size(w, h)
        w, h = math.floor(w + 0.5), math.floor(h + 0.5)
        if w ~= self.w or h ~= self.h then self.w, self.h = w, h; slab_render(self) end
    end
    function Slab:color(r, g, b) self.c = {r, g, b}; self.t:bg_color(r, g, b) end
    function Slab:alpha(a) self.a = a; self.t:bg_alpha(a) end
    function Slab:show()
        if self.vis then return end
        self.vis = true
        -- same size as when its text was built: just switch it back on (rebuilding the text is the slow part)
        if self.rw == self.w and self.rh == self.h and self.rm == slab_m and self.w >= 1 and self.h >= 1 then
            self.t:pos(self.x, self.y); self.t:show()
        else
            slab_render(self)
        end
    end
    function Slab:hide() self.vis = false; self.t:hide() end
    function Slab:visible() return self.vis end
    function Slab:hover(x, y) return self.vis and x >= self.x and x < self.x + self.w and y >= self.y and y < self.y + self.h end
    function Slab:width() return self.w end
    function Slab:height() return self.h end
    function Slab:destroy() slabs_live[self] = nil; self.t:destroy() end
    local function new_slab(r, g, b, a)
        local o = setmetatable({x = 0, y = 0, w = 0, h = 0, a = a, c = {r, g, b}, vis = false,
            t = texts.new('', {pos = {x = 0, y = 0},
                text = {font = 'Consolas', size = 1, alpha = 0, stroke = {width = 0, alpha = 0}},
                bg = {visible = true, alpha = a, red = r, green = g, blue = b}, flags = {draggable = false}, padding = 0})}, Slab)
        o.t:hide()
        slabs_live[o] = true
        return o
    end
    windower.register_event('prerender', function()    -- measure a slab character once, then draw the slabs
        if slab_m then return end
        local w, h = slab_probe:extents()
        local _, h2 = slab_probe2:extents()
        if w and w > 0 and h and h > 0 and h2 and h2 > h then
            slab_m = {cw = w / 100, lh = h, step = (h2 - h) / 10}
            slab_probe:hide(); slab_probe2:hide()
            for o in pairs(slabs_live) do slab_render(o) end
        end
    end)

    I = function(r, g, b, a)
        gui.made = (gui.made or 0) + 1                -- Windower draws newer things on top: see show_tip
        local i = new_slab(r, g, b, a)
        imgs[#imgs + 1] = i
        return i
    end
end

local function refresh_info()
    for _, e in ipairs(addon_list) do e.cat, e.desc = info(e.name) end
end

local function scan_addons(noinfo)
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
    -- keep what's already known about each addon (notes, dates), so a rescan costs nothing more
    local old = {}
    for _, e in ipairs(addon_list or {}) do old[e.lname] = e end
    for _, e in ipairs(list) do
        local o = old[e.lname]
        if o then e.cat, e.desc, e.t_added, e.t_code, e.t_set = o.cat, o.desc, o.t_added, o.t_code, o.t_set end
    end
    addon_list = list
    if not noinfo then refresh_info() end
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
    for i, col in ipairs(cols) do              -- //adm demo: made-up names, for screenshots
        col.label = (gui.demo and i > 1 and gui.demo[i - 1]) or col.name
    end
end

-- "Recently Added" / "Recently Adjusted": Windower can't tell us a file's
-- date, so we keep our own record (data/seen.txt) of each addon's size the
-- last time the window was opened: its .lua files (an update) and its
-- data/settings.xml (a settings change). A different size = adjusted.
local SEEN_PATH = windower.addon_path .. 'data/seen.txt'
local RECENT = 30 * 86400           -- how long something stays "recent": 30 days
local TAB_ADDED, TAB_ADJUSTED       -- tab numbers, set when the tabs are made

local function fsize(p)
    local f = io.open(p, 'rb'); if not f then return 0 end
    local n = f:seek('end'); f:close()
    return n or 0
end

local function addon_sizes(name)
    local dir = windower.windower_path .. 'addons\\' .. name .. '\\'
    local code = 0
    for _, fn in ipairs(windower.get_dir(dir) or {}) do
        if fn:lower():match('%.lua$') then code = code + fsize(dir .. fn) end
    end
    return code, fsize(dir .. 'data\\settings.xml')
end

local function update_seen(list, step)
    local now = os.time()
    local rec, first_run = {}, true
    local s = read_all(SEEN_PATH)
    if s then
        first_run = false
        for line in s:gmatch('[^\r\n]+') do
            local n, a, b, c, d, e = line:match('^([^|]+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)$')
            if n then rec[n] = {tonumber(a), tonumber(b), tonumber(c), tonumber(d), tonumber(e)} end
        end
    end
    local dirty = first_run
    for i, e in ipairs(list) do
        if step then step(i) end                    -- the background pass: a few at a time, so the game never stalls
        if not e.missing then
            local code, set = addon_sizes(e.name)
            local r = rec[e.lname]
            if not r then
                -- the very first run only notes what is there, so not everything counts as new
                r = {first_run and 0 or now, code, set, 0, 0}; rec[e.lname] = r; dirty = true
            else
                if r[2] ~= code then r[2] = code; r[4] = now; dirty = true end
                if r[3] ~= set then r[3] = set; r[5] = now; dirty = true end
            end
            e.t_added, e.t_code, e.t_set = r[1], r[4], r[5]
        end
    end
    if not dirty then return end
    local keys = {}
    for n in pairs(rec) do keys[#keys + 1] = n end
    table.sort(keys)
    local out = {}
    for _, n in ipairs(keys) do out[#out + 1] = n .. '|' .. table.concat(rec[n], '|') end
    local tmp = SEEN_PATH .. '.tmp'
    local f = io.open(tmp, 'w')
    if f then
        f:write(table.concat(out, '\n') .. '\n'); f:close()
        os.remove(SEEN_PATH)
        if not os.rename(tmp, SEEN_PATH) then os.remove(tmp) end
    end
end

-- newest of "updated" and "settings changed", and which one it was
local function adjusted(e)
    local c, st = e.t_code or 0, e.t_set or 0
    if c >= st then return c, 'update' end
    return st, 'settings'
end

local function ago(t)
    local d = math.floor((os.time() - t) / 86400)
    if d <= 0 then return 'today' end
    return d .. 'd ago'
end

-- //adm demo: a made-up addon list with made-up ticks, for screenshots.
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
        local e = {name = d[2], lname = d[2]:lower(), cat = d[1], desc = d[3], rate = rates[math.random(#rates)], on = {}}
        local now = os.time()
        if math.random() < 0.15 then e.t_added = now - math.random(0, 20) * 86400 end
        if math.random() < 0.2 then e.outside = (math.random() < 0.75) and 'launcher' or 'init.txt' end
        if math.random() < 0.25 then
            if math.random() < 0.5 then e.t_code = now - math.random(0, 25) * 86400 else e.t_set = now - math.random(0, 25) * 86400 end
        end
        list[#list + 1] = e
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

-- the character whose name was double-clicked (the list then shows only what they load)
local function focus_col()
    if not gui.fchar then return nil end
    for _, col in ipairs(cols) do if col.key == gui.fchar then return col end end
    gui.fchar = nil
end

local function loads_outside(e)
    if gui.demo then return e.outside end
    return outside_of[e.lname]
end

-- 'a'..'z', or '#' for a name that starts with anything else
first_letter = function(lname)
    local c = lname:sub(1, 1)
    return c:match('%a') and c or '#'
end

local function filtered()
    local used
    if gs.only_used and not gui.demo then
        used = {}
        for n in pairs(outside_of) do used['addon:' .. n] = true end   -- loaded by Windower itself counts as in use
        for _, e in ipairs(addon_list) do                                -- and so does one added in the last 30 days
            if (e.t_added or 0) > 0 and os.time() - e.t_added <= RECENT then used['addon:' .. e.lname] = true end
        end
        for _, key in ipairs(model.order) do
            for k in pairs(model.profiles[key].has) do used[k] = true end
        end
    end
    local q = gui.search:lower()
    local cat = gui.tab > 1 and CATS[gui.tab - 1] or nil
    local fc = focus_col()
    local now = os.time()
    local special = (gui.tab == TAB_ADDED or gui.tab == TAB_ADJUSTED) and gui.tab or nil
    local out, counts, letter = {}, {}, gui.letter
    for _, e in ipairs(gui.demo and gui.demo_list or addon_list) do
        local ok = not used or used['addon:' .. e.lname]
        if ok and fc then ok = is_on(e, fc) end
        local first = first_letter(e.lname)
        if ok then counts[first] = (counts[first] or 0) + 1 end
        if ok and letter then                       -- A-Z row: one letter, from every tab
            ok = (first == letter)
        elseif ok and q ~= '' then
            ok = e.lname:find(q, 1, true) or (e.desc or ''):lower():find(q, 1, true)
        elseif ok and special == TAB_ADDED then
            ok = (e.t_added or 0) > 0 and now - e.t_added <= RECENT
        elseif ok and special == TAB_ADJUSTED then
            local t = adjusted(e)
            ok = t > 0 and now - t <= RECENT
        elseif ok and cat then
            ok = (e.cat == cat)
        end
        if ok then out[#out + 1] = e end
    end
    gui.abc_count = counts
    if letter then special = nil end
    if q == '' and special == TAB_ADDED then            -- newest first
        table.sort(out, function(a, b) if a.t_added ~= b.t_added then return a.t_added > b.t_added end return a.lname < b.lname end)
    elseif q == '' and special == TAB_ADJUSTED then
        table.sort(out, function(a, b)
            local ta, tb = adjusted(a), adjusted(b)
            if ta ~= tb then return ta > tb end
            return a.lname < b.lname
        end)
    end
    return out
end

local function clamp_top()
    local max = math.max(1, #shown - ROWS + 1)
    if gui.top > max then gui.top = max end
    if gui.top < 1 then gui.top = 1 end
end

-- A-Z row: pick a letter, or the same one again to show everything
pick_letter = function(ch)
    if gui.letter == ch then gui.letter = nil else gui.letter = ch end
    gui.search, gui.focus, gui.top = '', false, 1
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

-- While the window is dragged only its background, title bar and title move:
-- moving the hundreds of other pieces on every mouse move dropped the frame
-- rate. They are hidden when the window starts to move and shown again, in
-- their new place, when it is let go.
function gui.drag_begin(keep)
    gui.drag_hidden, gui.drag_keep = {}, keep
    for obj in pairs(rel) do
        if not keep[obj] and obj.visible and obj:visible() then obj:hide(); gui.drag_hidden[#gui.drag_hidden + 1] = obj end
    end
end
function gui.drag_move()
    local px, py = gs.pos.x, gs.pos.y
    for obj in pairs(gui.drag_keep) do
        local r = rel[obj]
        if r then obj:pos(px + r[1], py + r[2]) end
    end
end
function gui.drag_end()
    move_all()
    for _, obj in ipairs(gui.drag_hidden or {}) do obj:show() end
    gui.drag_hidden, gui.drag_keep = nil, nil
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
    mine = focus_col() or mine                   -- names are tinted for the focused character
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
            local note = e.desc
            if gui.search == '' and not gui.letter and gui.tab == TAB_ADDED then
                note = '[' .. ago(e.t_added) .. '] ' .. note
            elseif gui.search == '' and not gui.letter and gui.tab == TAB_ADJUSTED then
                local t, what = adjusted(e)
                note = '[' .. what .. ', ' .. ago(t) .. '] ' .. note
            end
            r.desc:text(cut(note, 40)); r.desc:color(160, 160, 160)
        end
        place(r.desc, L.desc_x + 6, y)
        r.desc:show()
        if hov_row == i then
            place(rowhl, 2, y); rowhl:size(W - 4, rh); rowhl:show()
        end
        -- [S]: copies this character's position/size for this addon to every character
        r.sy:text('[S]')
        if gui.armed and gui.armed.lname == e.lname and gui.armed.key == '*sync' then r.sy:color(255, 220, 130)
        elseif hov_row == i and hov_col == -2 then r.sy:color(255, 255, 255)
        elseif any_on(e) or loads_outside(e) then r.sy:color(140, 200, 255)
        else r.sy:color(90, 100, 125) end
        center(r.sy, '[S]', L.rl_x + math.floor(L.rl_w / 2), math.floor(L.rl_w / 2), y); r.sy:show()
        -- the Reload button: restarts this one addon wherever it's ticked
        r.rl:text('[R]')
        if gui.armed and gui.armed.lname == e.lname and gui.armed.key == '*reload' then r.rl:color(255, 220, 130)
        elseif hov_row == i and hov_col == -1 then r.rl:color(255, 255, 255)
        elseif any_on(e) then r.rl:color(140, 200, 255)
        else r.rl:color(90, 100, 125) end
        center(r.rl, '[R]', L.rl_x, math.floor(L.rl_w / 2), y); r.rl:show()
        -- Outside: Windower loads this one itself (launcher / init.txt), whatever is ticked here
        local ow = loads_outside(e)
        if ow then
            r.out:text(ow); r.out:color(200, 170, 110); center(r.out, ow, L.out_x, L.out_w, y); r.out:show()
        else
            r.out:hide()
        end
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
        r.name:hide(); r.rl:hide(); r.sy:hide(); r.out:hide()
        if i == 1 and #shown == 0 then
            -- the "nothing here" line goes in the wide What It Does box, where it fits
            local msg = gui.letter and ('No addons start with ' .. gui.letter:upper() .. '.') or 'No addons match.'
            if gui.letter then
            elseif gui.search == '' and gui.tab == TAB_ADDED then msg = 'No new addons in the last 30 days.'
            elseif gui.search == '' and gui.tab == TAB_ADJUSTED then msg = 'Nothing changed in the last 30 days.' end
            r.desc:text(msg); r.desc:color(170, 170, 170); place(r.desc, L.desc_x + 6, y); r.desc:show()
        else
            r.desc:hide()
        end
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
    local rl_x, rl_w = desc_x + desc_w + gap, math.floor(cw * 10)
    local out_x, out_w = rl_x + rl_w + gap, math.floor(cw * 10)
    local all_x, all_w = out_x + out_w + gap, math.floor(cw * 5)
    local chars_x = all_x + all_w + gap
    local cx = chars_x + 4
    for _, col in ipairs(cols) do              -- each column is as wide as its name
        col.x, col.w = cx, math.floor(cw * (math.max(#col.label, 4) + 1.5))
        cx = cx + col.w
    end
    local chars_w = cx + 4 - chars_x
    local sb_x, sb_w = chars_x + chars_w + 5, 10           -- scroll bar, right of the boxes
    W = math.max(sb_x + sb_w + pad, math.floor(cw * 124) + pad * 2)
    local y_tabs  = pad + math.floor(rh * 1.4)
    local y_tools = y_tabs + math.floor(rh * 1.5)
    local y_abc   = y_tools + math.floor(rh * 1.3)
    local y_head  = y_abc + math.floor(rh * 1.5)
    local y_list  = y_head + rh + 5
    local y_bot   = y_list + ROWS * rh + 3
    local y_foot  = y_bot + 7
    H = y_foot + math.floor(rh * 4.4) + pad
    local bs = rh - 6
    L.y_list, L.y_head, L.rh, L.pad, L.cw, L.gw, L.bs = y_list, y_head, rh, pad, cw, gw, rh - 6
    L.name_x, L.name_w, L.desc_x, L.all_x, L.all_w = name_x, name_w, desc_x, all_x, all_w
    L.rl_x, L.rl_w, L.desc_w, L.y_bot = rl_x, rl_w, desc_w, y_bot
    L.out_x, L.out_w = out_x, out_w
    L.sb_x, L.sb_w, L.sb_y, L.sb_h = sb_x, sb_w, y_list, ROWS * rh
    L.sx, L.sy, L.sw, L.sh = pad, y_tools - 2, math.floor(cw * 27), rh
    L.y_abc = y_abc

    shown = filtered()
    clamp_top()

    place(bg, 0, 0); bg:size(W, H); bg:alpha(255); bg:show()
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
    box(5, rl_x, rl_w); box(6, out_x, out_w)

    title:text('AddonManager'); title:color(255, 220, 130); place(title, pad, pad); title:show()
    b_close.text = '[X]'; b_close.x, b_close.y = W - pad - cw * 3, pad
    b_reall.text = gui.confirm_all and '[Sure? Click again]' or '[Reload everyone]'
    b_reall.x, b_reall.y = b_close.x - cw * (#b_reall.text + 2), pad      -- everyone sits at the end
    b_reload.text = gui.confirm_reload and '[Sure? Click again]' or '[Reload my addons]'
    b_reload.x, b_reload.y = b_reall.x - cw * (#b_reload.text + 2), pad
    b_lock.text = gs.locked and '[Locked]' or '[Unlocked]'
    b_lock.x, b_lock.y = b_reload.x - cw * (#b_lock.text + 2), pad
    b_click.text = gs.double_click and '[Click: double]' or '[Click: single]'
    b_click.x, b_click.y = b_lock.x - cw * (#b_click.text + 2), pad
    b_sync.text = gs.sync and '[Sync: on]' or '[Sync: off]'
    b_sync.x, b_sync.y = b_click.x - cw * (#b_sync.text + 2), pad

    -- tabs
    local searching = gui.search ~= '' or gui.letter ~= nil
    local total = 0
    for _, t in ipairs(tabs) do total = total + (#t.label + 2) * cw end
    local x = math.floor((W - total) / 2)      -- the row of tabs sits in the middle
    tabhl:hide()
    for i, t in ipairs(tabs) do
        t.x, t.y, t.w, t.h = x, y_tabs, (#t.label + 2) * cw, rh
        t.obj:text(t.label); center(t.obj, t.label, x, t.w, y_tabs)
        if gui.moving then
            if i == 1 or i > #CATS + 1 then t.obj:color(110, 110, 110) else t.obj:color(255, 220, 130) end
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

    -- A-Z row, under the search box
    gui.abc.lbl:text('Starts with:'); gui.abc.lbl:color(170, 170, 170); place(gui.abc.lbl, pad + 4, L.y_abc); gui.abc.lbl:show()
    gui.abc.hl:hide()
    local ax = pad + 4 + cw * 13
    for _, b in ipairs(gui.abc.list) do
        b.text = b.ch:upper(); b.x, b.y = ax + math.floor(cw * 0.5), L.y_abc
        if b.ch == gui.letter then
            place(gui.abc.hl, ax, L.y_abc - 2); gui.abc.hl:size(math.floor(cw * 2), rh + 2); gui.abc.hl:show()
        end
        ax = ax + math.floor(cw * 2)
    end

    for _, b in ipairs(buttons) do
        b.w, b.h = #b.text * cw, rh
        b.obj:text(b.text); place(b.obj, b.x, b.y)
        if (b == b_reload and gui.confirm_reload) or (b == b_reall and gui.confirm_all) then b.obj:color(255, 110, 110)
        elseif (b == b_lock and gs.locked) or (b == b_sync and gs.sync) then b.obj:color(255, 220, 130)
        elseif b.ch and b.ch == gui.letter then b.obj:color(255, 255, 255)
        elseif b.ch and not (gui.abc_count or {})[b.ch] then b.obj:color(85, 85, 95)      -- no addons start with it
        else b.obj:color(140, 200, 255) end
        if b.text ~= '' then b.obj:show() else b.obj:hide() end
    end

    -- column headings
    h_name:text('Addon'); h_name:color(200, 200, 200); center(h_name, 'Addon', name_x, name_w, y_head); h_name:show()
    h_desc:text('What It Does'); h_desc:color(200, 200, 200); center(h_desc, 'What It Does', desc_x, desc_w, y_head); h_desc:show()
    h_all:text('All'); h_all:color(200, 200, 200); center(h_all, 'All', all_x, all_w, y_head); h_all:show()
    focus_hl:hide()
    h_rl:text('Tools'); h_rl:color(200, 200, 200); center(h_rl, 'Tools', rl_x, rl_w, y_head); h_rl:show()
    h_out:text('Outside'); h_out:color(200, 200, 200); center(h_out, 'Outside', out_x, out_w, y_head); h_out:show()
    for c, col in ipairs(cols) do
        local h = heads[c]
        if not h then h = T(); heads[c] = h end
        h:text(col.label); center(h, col.label, col.x, col.w, y_head)
        if gui.fchar == col.key then
            place(focus_hl, col.x, y_head - 3); focus_hl:size(col.w, rh + 4); focus_hl:show()
        end
        if gui.fchar == col.key and gui.grab ~= c then h:color(255, 255, 255)
        elseif gui.grab == c then h:color(85, 95, 120)              -- being moved: its copy follows the mouse
        elseif col.me then h:color(255, 220, 130)
        elseif col.key == 'global' then h:color(150, 170, 200)
        else h:color(220, 220, 220) end
        h:show()
    end
    for c = #cols + 1, #heads do heads[c]:hide() end

    rowhl:hide()
    for i = 1, ROWS do paint_row(i) end
    -- scroll bar: only when the list is longer than the window shows
    if #shown > ROWS then
        local th = math.max(24, math.floor(L.sb_h * ROWS / #shown))
        local ty = L.sb_y + math.floor((L.sb_h - th) * (gui.top - 1) / (#shown - ROWS))
        L.sb_th, L.sb_ty = th, ty
        place(sb_track, L.sb_x, L.sb_y); sb_track:size(L.sb_w, L.sb_h); sb_track:show()
        place(sb_thumb, L.sb_x, ty); sb_thumb:size(L.sb_w, th)
        if gui.sdrag then sb_thumb:color(170, 205, 255) else sb_thumb:color(110, 140, 200) end
        sb_thumb:show()
    else
        L.sb_th = nil
        sb_track:hide(); sb_thumb:hide()
    end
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
    legend_more:text('Red ? = folder missing.   Ctrl + wheel = resize.'); legend_more:color(170, 170, 170)
    place(legend_more, kx + math.floor(cw * 2), y_foot); legend_more:show()

    if gui.edit then
        footer:text(('Typing a note for %s: Enter saves it, Esc cancels.\nLeave it empty and press Enter to go back to the automatic note.'):format(gui.edit.name))
        footer:color(255, 220, 130)
    elseif gui.moving then
        footer:text(('Moving %s: click the tab to put it under.\nRight-click or Esc to cancel.'):format(gui.moving))
        footer:color(255, 220, 130)
    else
        local fc = focus_col()
        if fc and not gs.locked then
            footer:text(('Showing only what %s loads, with everyone else alongside. Double-click the name again to show everything.\n'):format(fc.label) ..
                (gs.double_click and 'Double-click' or 'Click') .. ' a box to change it - saved at once. [R] restarts that addon.')
        elseif gs.locked then
            footer:text('Locked: boxes can\'t be changed. Click [Locked] at the top to unlock.')
        else
            footer:text((gs.double_click and 'Double-click' or 'Click') .. ' a box to change it - saved at once. [R] restarts that addon. [S] gives every character this one\'s position and size for it.\n' ..
                'Right-click an addon: change its tab. Double-click a note: edit it. Drag a name: reorder. Double-click a name: only their addons.')
        end
        if gs.locked and gui.flash_lock then footer:color(255, 220, 130) else footer:color(170, 170, 170) end
    end
    place(footer, pad, y_foot + rh); footer:show()

    -- what loads outside AddonManager, and a way to open init.txt
    local y_out = y_foot + math.floor(rh * 3.2)
    if n_launcher + n_init > 0 and not gui.demo then      -- demo keeps your real numbers out of screenshots
        outside:text(('Outside column: %d addons load from the Windower launcher and %d from init.txt, whatever is ticked here. Turn them off there to manage them here.'):format(n_launcher, n_init))
    else
        outside:text('Outside column: addons switched on in the Windower launcher or in init.txt load anyway - turn them off there to manage them here.')
    end
    outside:color(200, 170, 110); place(outside, pad, y_out); outside:show()
    b_init.text = '[Open init.txt]'; b_init.x, b_init.y = W - pad - cw * 15, y_foot   -- on the key's row, clear of the long line
    b_init.obj:text(b_init.text); place(b_init.obj, b_init.x, b_init.y); b_init.w, b_init.h = #b_init.text * cw, rh
    b_init.obj:color(140, 200, 255); b_init.obj:show()
end

local function hide_all()
    for _, o in ipairs(objs) do o:hide() end
    for _, i in ipairs(imgs) do i:hide() end
end

local function close_window()
    gui.open, gui.focus, gui.moving, drag, hov_row, hov_col = false, false, nil, nil, nil, nil
    gui.edit, gui.grab, gui.armed = nil, nil, nil
    tip_key = nil
    gui.sdrag = nil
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
        windower.add_to_chat(207, ('[adm] Made %s their own list, copied from Global.'):format(col.name))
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

local find_addon   -- defined further down

-- //adm add|remove <addon> [who...]: the same as double-clicking a box, by text.
-- who: nothing (you), a character's name, global, or all. Sets the box on/off
-- (doesn't flip it), so typing it twice does no harm.
local function set_one(entry, key, display, on)
    load_model()                                  -- fresh copy from disk
    local p = model.profiles[key]
    if not p then
        if not on then return 'not' end          -- no list of their own: nothing to take off
        p = new_profile(display)
        for _, it in ipairs(model.profiles.global.items) do add_item(p, it.kind, it.name) end
        model.profiles[key] = p; model.order[#model.order + 1] = key
        windower.add_to_chat(207, ('[adm] Made %s their own list, copied from Global.'):format(display))
    end
    local k = 'addon:' .. entry.lname
    if on == (p.has[k] and true or false) then return 'same' end
    if on then
        add_item(p, 'addon', entry.name)
    else
        for i = #p.items, 1, -1 do
            if p.items[i].kind == 'addon' and p.items[i].name:lower() == entry.lname then table.remove(p.items, i) end
        end
        p.has[k] = nil
    end
    if not save_model() then return 'fail' end
    windower.send_ipc_message('am|reload')
    if gs.apply_now then
        local which = on and 'l' or 'u'
        apply_change(key, which, entry.name)
        windower.send_ipc_message(('am|apply|%s|%s|%s'):format(key, which, entry.name))
    end
    return 'done'
end

local function add_remove(on, args)
    local verb = on and 'add' or 'remove'
    if gui.demo then
        windower.add_to_chat(207, '[adm] Demo mode is on (nothing real changes). //adm demo to turn it off first.')
        return
    end
    load_model(); load_user(); scan_addons()
    local e = find_addon(args[1])
    if not e then
        windower.add_to_chat(207, ('[adm] No addon by that name. //adm %s <addon> [character|global|all]'):format(verb))
        return
    end
    local who = {}
    for i = 2, #args do who[#who + 1] = args[i] end
    if #who == 0 then
        local me = windower.ffxi.get_player()
        if not me then windower.add_to_chat(207, '[adm] Log in first, or name a character: //adm ' .. verb .. ' ' .. e.name .. ' <character>'); return end
        who[1] = me.name
    end
    for _, w in ipairs(who) do
        local lw = w:lower()
        if lw == 'all' then
            set_all(e, on)
            windower.add_to_chat(207, ('[adm] %s %s %s Global and every character.'):format(on and 'Added' or 'Removed', e.name, on and 'to' or 'from'))
        else
            local key = lw
            local display = (lw == 'global') and 'global'
                or (model.profiles[lw] and model.profiles[lw].name)
                or (w:sub(1, 1):upper() .. w:sub(2):lower())
            local res = set_one(e, key, display, on)
            local label = (lw == 'global') and 'Global' or display
            if res == 'done' then
                windower.add_to_chat(207, ('[adm] %s %s %s %s\'s list.'):format(on and 'Added' or 'Removed', e.name, on and 'to' or 'from', label))
            elseif res == 'same' then
                windower.add_to_chat(207, ('[adm] %s is already %s %s\'s list.'):format(e.name, on and 'on' or 'off', label))
            elseif res == 'not' then
                windower.add_to_chat(207, ('[adm] %s has no list of their own (they use Global), so nothing to remove.'):format(label))
            end
        end
    end
    if e.missing then
        windower.add_to_chat(207, ('[adm] Note: there is no %s folder in your addons folder.'):format(e.name))
    end
    if gui.open then build_cols(); draw() end
end

-- [R]: restarts one addon, in every game window where it's ticked for that
-- character. The lists aren't touched.
---------------------------------------------------------------- settings sync
-- Copying one character's display settings (position, size, fonts, colours)
-- of another addon to every character. The addon's data/settings.xml is read
-- into a small tree, changed, and written back in the same layout; everything
-- that isn't a display setting is left exactly as it was.
local SYNC_EXACT = {x = true, y = true, bg = true, text = true, texts = true, flags = true, display = true, box = true,
    window = true, background = true, ui = true, gui = true, hud = true, icon = true, icons = true, bar = true,
    bars = true, stroke = true,
    solid = true, buffsleft = true, buffbox = true, buffboxattach = true,
    bufftimers = true, bufftimermode = true, bufftimerlist = true, bufftimerpos = true, covertarget = true, covertargetheight = true, solocard = true, menuroom = true, trustfigures = true}   -- XivParty: the solid cover box and buffs on the left
local SYNC_PART = {'pos', 'scale', 'size', 'font', 'color', 'colour', 'alpha', 'opacity', 'width', 'height', 'offset',
    'padding', 'anchor', 'align', 'layout', 'theme', 'style', 'zoom', 'spacing', 'margin', '_text', 'text_', '_bg', 'bg_'}
-- groups of on/off choices, not looks: never looked into (InfobarPlus <show><position>)
local SYNC_SKIP = {show = true, hide = true, enable = true, enabled = true, toggles = true, options = true,
    filters = true, buffs = true, debuffs = true, camera = true, colorblind = true}
local function is_display_key(k)
    k = tostring(k):lower()
    if SYNC_SKIP[k] then return false end
    if SYNC_EXACT[k] then return true end
    for _, part in ipairs(SYNC_PART) do if k:find(part, 1, true) then return true end end
    return false
end

local function xml_parse(text)
    local root = {kids = {}}
    local stack = {root}
    local pos, len = 1, #text
    while pos <= len do
        local top = stack[#stack]
        local lt = text:find('<', pos, true)
        local chunk = text:sub(pos, (lt or len + 1) - 1)
        if chunk ~= '' then top.text = (top.text or '') .. chunk end   -- kept as is, blank lines included
        if not lt then break end
        if text:sub(lt, lt + 3) == '<!--' then
            local e = text:find('-->', lt, true); if not e then return nil end
            top.kids[#top.kids + 1] = {raw = text:sub(lt, e + 2)}; pos = e + 3
        elseif text:sub(lt, lt + 8) == '<![CDATA[' then
            local e = text:find(']]>', lt, true); if not e then return nil end
            top.text = (top.text or '') .. text:sub(lt, e + 2); pos = e + 3
        elseif text:sub(lt, lt + 1) == '<?' then
            local e = text:find('?>', lt, true); if not e then return nil end
            top.kids[#top.kids + 1] = {raw = text:sub(lt, e + 1)}; pos = e + 2
        elseif text:sub(lt, lt + 1) == '</' then
            local gt = text:find('>', lt, true); if not gt or #stack < 2 then return nil end
            if text:sub(lt + 2, gt - 1):match('^%s*(.-)%s*$') ~= top.tag then return nil end
            stack[#stack] = nil; pos = gt + 1
        else
            local gt = text:find('>', lt, true); if not gt then return nil end
            local open = text:sub(lt, gt)
            local node = {tag = open:match('^<([^%s/>]+)'), open = open, kids = {}}
            if not node.tag then return nil end
            top.kids[#top.kids + 1] = node
            if open:sub(-2) == '/>' then node.selfclose = true else stack[#stack + 1] = node end
            pos = gt + 1
        end
    end
    if #stack ~= 1 then return nil end
    return root
end

local function has_elements(node)
    for _, k in ipairs(node.kids) do if k.tag then return true end end
    return false
end

local function xml_lines(node, depth, out)
    local ind = string.rep('    ', depth)
    if node.raw then out[#out + 1] = ind .. node.raw
    elseif node.selfclose then out[#out + 1] = ind .. node.open
    elseif #node.kids > 0 then
        out[#out + 1] = ind .. node.open
        for _, k in ipairs(node.kids) do xml_lines(k, depth + 1, out) end
        out[#out + 1] = ind .. '</' .. node.tag .. '>'
    else
        out[#out + 1] = ind .. node.open .. (node.text or '') .. '</' .. node.tag .. '>'
    end
end

local function xml_text(root, nl, final_nl)
    local out = {}
    for _, k in ipairs(root.kids) do xml_lines(k, 0, out) end
    return table.concat(out, nl) .. (final_nl and nl or '')
end

local function child(node, tag)
    for i, k in ipairs(node.kids) do if k.tag == tag then return k, i end end
end

local function deep_copy(node)
    local c = {}
    for k, v in pairs(node) do c[k] = v end
    if node.kids then
        c.kids = {}
        for i, k in ipairs(node.kids) do c.kids[i] = deep_copy(k) end
    end
    return c
end

-- lays "over" on top of "base": matching parts are replaced, the rest of base stays
local function merge_into(base, over)
    if has_elements(over) and has_elements(base) then
        for _, k in ipairs(over.kids) do
            if k.tag then
                local b = child(base, k.tag)
                if b then merge_into(b, k) else base.kids[#base.kids + 1] = deep_copy(k) end
            end
        end
    else
        local c = deep_copy(over)
        base.open, base.text, base.selfclose, base.kids = c.open, c.text, c.selfclose, c.kids
    end
end

local NOT_STANDARD = 'its settings file isn\'t in the usual Windower layout'

-- This character's display settings in a settings file: Global's values with
-- the character's own laid over them. A list of ready-to-use parts, or nil and why not.
-- Finds the display settings in Global and in this character's section. A
-- group that isn't a display setting itself (XivParty's <party>, <alliance1>)
-- is looked into, so its pos / scale are found too. Each value is
-- {path = {'party', 'pos'}, node = ...}.
local function display_values(text, my_name)
    local root = xml_parse(text)
    local settings = root and child(root, 'settings')
    if not settings then return nil, NOT_STANDARD end
    local global, mine
    local me = my_name:lower()
    for _, k in ipairs(settings.kids) do
        if k.tag and k.tag:lower() == 'global' then global = k
        elseif k.tag and k.tag:lower() == me then mine = k end
    end
    if not global and settings.kids then global = settings end      -- a flat file: no sections at all
    if not global then return nil, NOT_STANDARD end
    local vals = {}
    local function walk(g, m, path, depth)
        local seen = {}
        for _, sec in ipairs({g, m}) do
            for _, k in ipairs(sec and sec.kids or {}) do
                if k.tag and not seen[k.tag] then
                    seen[k.tag] = true
                    local gk, mk = g and child(g, k.tag), m and child(m, k.tag)
                    local here = {}
                    for _, p in ipairs(path) do here[#here + 1] = p end
                    here[#here + 1] = k.tag
                    if is_display_key(k.tag) then
                        local node = gk and deep_copy(gk)
                        if mk then
                            if node then merge_into(node, mk) else node = deep_copy(mk) end
                        end
                        vals[#vals + 1] = {path = here, node = node}
                    elseif depth < 3 and not SYNC_SKIP[k.tag:lower()]
                        and ((gk and has_elements(gk)) or (mk and has_elements(mk))) then
                        walk(gk, mk, here, depth + 1)
                    end
                end
            end
        end
    end
    walk(global, mine, {}, 1)
    if #vals == 0 then return nil, 'it has no position or size settings to copy' end
    return vals
end

-- Gives a settings file those values: they go into Global, and every
-- character's own value for the same settings is removed, so all share them.
local function apply_values(text, vals)
    local root = xml_parse(text)
    local settings = root and child(root, 'settings')
    local global
    for _, k in ipairs(settings and settings.kids or {}) do
        if k.tag and k.tag:lower() == 'global' then global = k end
    end
    if not global and settings then global = settings end            -- a flat file
    if not global then return nil end
    local function put(parent, tag, node)          -- replace, or add keeping a-z order
        local _, gi = child(parent, tag)
        if gi then parent.kids[gi] = node; return node end
        local at = #parent.kids + 1
        for i, k in ipairs(parent.kids) do if k.tag and k.tag > tag then at = i; break end end
        table.insert(parent.kids, at, node)
        return node
    end
    for _, v in ipairs(vals) do
        local parent = global
        for d = 1, #v.path - 1 do
            parent = child(parent, v.path[d]) or put(parent, v.path[d], {tag = v.path[d], kids = {}})
        end
        put(parent, v.path[#v.path], deep_copy(v.node))
    end
    local function drop(sec, path, d)               -- take the value out of a character's section
        local _, ki = child(sec, path[d])
        if not ki then return end
        if d == #path then table.remove(sec.kids, ki); return end
        local k = sec.kids[ki]
        drop(k, path, d + 1)
        if not has_elements(k) then table.remove(sec.kids, ki) end
    end
    for i = #settings.kids, 1, -1 do
        local sec = settings.kids[i]
        if sec.tag and sec ~= global and global ~= settings then
            for _, v in ipairs(vals) do drop(sec, v.path, 1) end
            if not has_elements(sec) then table.remove(settings.kids, i) end
        end
    end
    local nl = text:find('\r\n', 1, true) and '\r\n' or '\n'
    return xml_text(root, nl, text:sub(-1) == '\n')
end

local function read_bin(path)
    local f = io.open(path, 'rb'); if not f then return nil end
    local t = f:read('*a'); f:close()
    return t
end

-- Works out what copying would change. Two layouts are understood:
--   data/settings.xml        one file, with a section per character
--   data/<character>.xml     one file per character (multibox-safe addons;
--   also settings_<character>.xml and <character>_settings.xml)
-- Returns the list of files to rewrite ({path, old, new}) and the settings
-- copied; an empty list means everyone already matches; nil and a reason if
-- it can't be done.
local LS = {}   -- helpers for [S]: Lua settings files and per-character files

-- Settings kept as a Lua file ("return { x = 450, y = 160, ... }"). Only the
-- top level is read: each entry's key and where its value sits in the text,
-- so a value can be swapped without touching anything else in the file.
function LS.lua_entries(text)
    local open = text:match('^%s*return%s*()%{')
    if not open then return nil end
    local list, depth, i, n = {}, 0, open, #text
    local start                                       -- where the current top-level entry began
    while i <= n do
        local c = text:sub(i, i)
        if c == '"' or c == "'" then                  -- skip a string
            local j = i + 1
            while j <= n do
                local d = text:sub(j, j)
                if d == '\\' then j = j + 2 elseif d == c then break else j = j + 1 end
            end
            i = j
        elseif text:sub(i, i + 1) == '--' then        -- skip a comment
            local e = text:find('\n', i, true); i = e or n
        elseif text:sub(i, i + 1) == '[[' or text:sub(i, i + 1) == '[=' then
            local e = text:find(']]', i, true) or text:find(']=]', i, true); i = e and e + 1 or n
        elseif c == '{' then
            depth = depth + 1
            if depth == 1 then start = i + 1 end
        elseif c == '}' or (c == ',' and depth == 1) or (c == ';' and depth == 1) then
            if depth == 1 and start then
                local piece = text:sub(start, i - 1)
                local k, vs = piece:match('^%s*%[%s*["\']([^"\']+)["\']%s*%]%s*=%s*()')
                if not k then k, vs = piece:match('^%s*([%a_][%w_]*)%s*=%s*()') end
                if k then
                    local ve = #piece
                    while ve >= vs and piece:sub(ve, ve):match('%s') do ve = ve - 1 end
                    list[#list + 1] = {key = k, vs = start + vs - 1, ve = start + ve - 1,
                        value = piece:sub(vs, ve), keytext = piece:match('^%s*(.-)%s*=')}
                end
                start = i + 1
            end
            if c == '}' then
                depth = depth - 1
                if depth == 0 then return list, open end
            end
        end
        i = i + 1
    end
    return nil
end

function LS.lua_display(text)
    local list = LS.lua_entries(text)
    if not list then return nil end
    local vals = {}
    for _, e in ipairs(list) do
        if is_display_key(e.key) and not SYNC_SKIP[e.key:lower()] then vals[#vals + 1] = e end
    end
    return vals
end

function LS.lua_apply(text, vals)
    local list, open = LS.lua_entries(text)
    if not list then return nil end
    local have = {}
    for _, e in ipairs(list) do have[e.key] = e end
    local edits = {}
    for _, v in ipairs(vals) do
        local e = have[v.key]
        if e then
            if e.value ~= v.value then edits[#edits + 1] = {at = e.vs, to = e.ve, text = v.value} end
        else                                          -- not there yet: add it at the top
            local nl = text:sub(open + 1, open + 1):match('[\r\n]') and '\n    ' or ' '
            edits[#edits + 1] = {at = open + 1, to = open, text = nl .. v.keytext .. ' = ' .. v.value .. ',' .. (nl == ' ' and ' ' or '')}
        end
    end
    table.sort(edits, function(x, y) return x.at > y.at end)
    for _, ed in ipairs(edits) do text = text:sub(1, ed.at - 1) .. ed.text .. text:sub(ed.to + 1) end
    return text
end

-- Where an addon keeps its settings varies, so plan_sync looks:
--   * every file in its data folder named after this character (Name.xml,
--     settings_name.xml, display_pos_Name.lua, Name_BLU.xml...) that
--     actually holds display settings, and copies into the same file of each
--     other character;
--   * otherwise the shared data/settings.xml, with a section per character.
-- Returns the files to rewrite ({path, old, new}), the settings copied, and
-- the characters that have no file yet; or nil and a reason.
function LS.per_char_files(dir, mykey)
    local out, real = {}, {}                        -- real: lower-case name -> the name as it is on disk
    local ok, names = pcall(windower.get_dir, dir)     -- no data folder: nothing
    for _, f in ipairs(ok and type(names) == 'table' and names or {}) do real[f:lower()] = f end
    for _, f in ipairs(ok and type(names) == 'table' and names or {}) do
        local lf = f:lower()
        local ext = lf:match('%.(xml)$') or lf:match('%.(lua)$')
        if ext and lf ~= 'settings.xml' then
            local from = 1
            while true do
                local a, b = lf:find(mykey, from, true)
                if not a then break end
                local before, after = lf:sub(a - 1, a - 1), lf:sub(b + 1, b + 1)
                if (a == 1 or not before:match('%w')) and not after:match('%w') then
                    out[#out + 1] = {file = f, ext = ext, pre = lf:sub(1, a - 1), post = lf:sub(b + 1)}
                    break
                end
                from = a + 1
            end
        end
    end
    table.sort(out, function(x, y) return x.file:lower() < y.file:lower() end)
    return out, real
end

local function plan_sync(name)
    local me = windower.ffxi.get_player()
    if not me then return nil, 'you need to be logged in' end
    local dir = windower.windower_path .. 'addons\\' .. name .. '\\data\\'
    local mykey = me.name:lower()
    local others = {}
    for _, key in ipairs(model.order) do
        if key ~= 'global' and key ~= mykey then others[#others + 1] = key end
    end
    local writes, keys, seenkey, has_file = {}, {}, {}, {}
    local used = 0
    local mine, real = LS.per_char_files(dir, mykey)
    for _, m in ipairs(mine) do
        local src = read_bin(dir .. m.file)
        local vals
        if src and m.ext == 'xml' then
            local ok, v = pcall(display_values, src, me.name); vals = ok and v or nil
        elseif src then
            local ok, v = pcall(LS.lua_display, src); vals = ok and v or nil
        end
        if vals and #vals > 0 then
            used = used + 1
            local label = (m.pre .. '*' .. m.post):gsub('%.%a+$', '')
            local these = {}
            for _, v in ipairs(vals) do these[#these + 1] = v.path and table.concat(v.path, '.') or v.key end
            table.sort(these)
            local k = table.concat(these, ', ')
            if #mine > 1 and label ~= '*' then k = label .. ' (' .. k .. ')' end   -- several files: say which
            if not seenkey[k] then seenkey[k] = true; keys[#keys + 1] = k end
            for _, key in ipairs(others) do
                local fname = m.pre .. key .. m.post
                local path = dir .. (real[fname] or fname)
                local old = read_bin(path)
                if old then
                    has_file[key] = true
                    local ok, new
                    if m.ext == 'xml' then ok, new = pcall(apply_values, old, vals)
                    else ok, new = pcall(LS.lua_apply, old, vals) end
                    if ok and new and new ~= old then writes[#writes + 1] = {path = path, old = old, new = new, who = key} end
                end
            end
        end
    end
    if used == 0 then                                 -- the shared settings.xml
        local src = read_bin(dir .. 'settings.xml')
        if not src then
            if #mine > 0 then return nil, 'its files for this character hold no position or size settings' end
            return nil, 'it has no settings file this can read'
        end
        local ok, vals, why = pcall(display_values, src, me.name)
        if not ok then return nil, 'its settings file couldn\'t be read' end
        if not vals then return nil, why end
        for _, v in ipairs(vals) do keys[#keys + 1] = table.concat(v.path, '.') end
        local ok2, new = pcall(apply_values, src, vals)
        if ok2 and new and new ~= src then writes[1] = {path = dir .. 'settings.xml', old = src, new = new} end
        for _, key in ipairs(others) do has_file[key] = true end   -- one file covers everyone
    end
    table.sort(keys)
    local missing = {}
    for _, key in ipairs(others) do
        if not has_file[key] then missing[#missing + 1] = (model.profiles[key] and model.profiles[key].name) or key end
    end
    if #missing == #others and #others > 0 then
        return nil, 'none of your other characters has a settings file for it yet (they get one the first time they load it)'
    end
    return writes, keys, missing
end

-- does this game window have the addon running? (ticked for this character, or loaded by Windower itself)
local function runs_here(name)
    local l = name:lower()
    local p = model.profiles[profile_key()]
    return ((p and p.has['addon:' .. l]) or outside_of[l]) and usable('addon', name)
end

-- An addon that is running holds its settings in memory and writes them back
-- later, which would undo the copy. So: unload it in every window, change the
-- file, then load it again where it was.
local sync_unloaded = {}
local function sync_unload(joined)
    local cmd = ''
    for name in joined:gmatch('[^,]+') do
        if runs_here(name) then sync_unloaded[name:lower()] = name; cmd = cmd .. 'lua u ' .. name .. ';' end
    end
    if cmd ~= '' then windower.send_command(cmd) end
end
local function sync_reload(joined)
    local cmd = '@'
    for name in joined:gmatch('[^,]+') do
        if sync_unloaded[name:lower()] then sync_unloaded[name:lower()] = nil; cmd = cmd .. 'lua l ' .. name .. ';' end
    end
    if cmd ~= '@' then windower.send_command(cmd) end
end

local refresh_outside   -- defined further down

-- Addons that keep one settings file per character (no shared settings.xml) and have their own
-- command to copy this character's layout to the others: sync just runs that command.
local OWN_SYNC = {equipviewerplus = 'evp sync', peculiarfoes = 'pfoes sync', invspaceplus = 'isp sync'}

-- (3.1.0) characters that aren't logged in: their settings files are changed (see altsync.lua)
LS.alts = require('altsync')({read = read_bin,
    listed = function() local l = {}; for _, k in ipairs(model and model.order or {}) do if k ~= 'global' then l[#l + 1] = k end end return l end,
    files = function(dir, key) return LS.per_char_files(dir, key) end, is_display = is_display_key,
    xml_parse = xml_parse, xml_text = xml_text, child = child, deep_copy = deep_copy, merge_into = merge_into, has_elements = has_elements,
    lua_entries = function(t) return LS.lua_entries(t) end, lua_apply = function(t, v) return LS.lua_apply(t, v) end})
LS.here = {}                                       -- which characters have a game window open right now: name -> when it answered
function LS.write_all(writes, name)
    local n = 0
    for _, wr in ipairs(writes) do
        local b = wr.old and io.open(wr.path .. '.adm-backup', 'wb')
        if b then b:write(wr.old); b:close() end
        local w = io.open(wr.path, 'wb')
        if w then w:write(wr.new); w:close(); n = n + 1
        else windower.add_to_chat(123, ('[adm] %s: could not write %s.'):format(name, wr.path)) end
    end
    return n
end
function LS.sync_away(names, wait)          -- (sleeps: only from a command)
    local me = windower.ffxi.get_player()
    if not me then return end
    LS.here = {}
    windower.send_ipc_message('am|who')
    coroutine.sleep(wait or 1.5)
    local away, told = {}, {}
    for _, c in ipairs(LS.alts.known()) do if c:lower() ~= me.name:lower() and not LS.here[c:lower()] then away[#away + 1] = c end end
    for _, c in ipairs(away) do
        local n = 0
        for _, name in ipairs(names) do
            if name:lower() ~= SELF and not OLD[name:lower()] then
                local ok, writes = pcall(LS.alts.plan, name, me.name, c)
                if ok and #writes > 0 and LS.write_all(writes, name) > 0 then n = n + 1 end
            end
        end
        if n > 0 then told[#told + 1] = ('%s (%d addon%s)'):format(c, n, n == 1 and '' or 's') end
    end
    if #told > 0 then windower.add_to_chat(207, '[adm] Also copied to characters that aren\'t logged in: ' .. table.concat(told, ', ') .. '. They have it at their next login.')
    elseif #away > 0 then windower.add_to_chat(207, '[adm] Not logged in, and already the same: ' .. table.concat(away, ', ') .. '.') end
    return #away
end
function LS.in_use()                               -- every addon ticked for someone
    build_cols()
    local names = {}
    for _, e in ipairs(addon_list) do if not e.missing and (outside_of[e.lname] or any_on(e)) then names[#names + 1] = e.name end end
    return names
end
function LS.sync_from(from)                        -- //adm sync from <name>
    local me = windower.ffxi.get_player()
    if not me then windower.add_to_chat(207, '[adm] Log in first.'); return end
    local who
    for _, c in ipairs(LS.alts.known()) do if c:lower() == from:lower() then who = c end end
    if not who or who:lower() == me.name:lower() then
        windower.add_to_chat(207, '[adm] No settings here for "' .. from .. '". Characters: ' .. table.concat(LS.alts.known(), ', ') .. '.')
        return
    end
    load_model(); refresh_outside()
    local todo = {}
    for _, name in ipairs(LS.in_use()) do
        if name:lower() ~= SELF and not OLD[name:lower()] then
            local ok, w = pcall(LS.alts.plan, name, who, me.name)
            if ok and #w > 0 then todo[#todo + 1] = name end
        end
    end
    if #todo == 0 then windower.add_to_chat(207, '[adm] ' .. me.name .. ' already looks like ' .. who .. '.'); return end
    windower.add_to_chat(207, ('[adm] Taking %s\'s look and options for %d addons...'):format(who, #todo))
    local joined = table.concat(todo, ',')
    sync_unload(joined)
    coroutine.sleep(2.5)                           -- (they save as they go: planned again from the files as they are after that)
    local n = 0
    for _, name in ipairs(todo) do
        local ok, w = pcall(LS.alts.plan, name, who, me.name)
        if ok and LS.write_all(w, name) > 0 then n = n + 1 end
    end
    sync_reload(joined)
    windower.add_to_chat(207, ('[adm] Done: %d addons now look like %s\'s. Each changed file has a copy beside it ending in .adm-backup.'):format(n, who))
end

-- names: the addons to do. quiet: don't list every addon that was skipped.
local function sync_addons(names, quiet)
    if not windower.ffxi.get_player() then
        windower.add_to_chat(207, '[adm] Log in first: the copy is taken from the character you are on.')
        return
    end
    load_model(); refresh_outside()
    local todo = {}
    for _, name in ipairs(names) do
        local l = name:lower()
        if OWN_SYNC[l] then                       -- keeps a file per character and copies them itself
            windower.send_command(OWN_SYNC[l])
        elseif l ~= SELF and not OLD[l] then
            local writes, keys, missing = plan_sync(name)
            local note = (missing and #missing > 0) and (' (' .. table.concat(missing, ', ') .. (#missing == 1 and ' has' or ' have') .. ' no settings file for it yet, so ' .. (#missing == 1 and 'was' or 'were') .. ' skipped)') or ''
            if not writes then
                if not quiet then windower.add_to_chat(207, ('[adm] %s: nothing copied, %s.'):format(name, keys)) end
            elseif #writes == 0 then
                if not quiet then windower.add_to_chat(207, ('[adm] %s: already the same for every character%s. Checked: %s.'):format(name, note, table.concat(keys, ', '))) end
            else
                todo[#todo + 1] = name
            end
        end
    end
    if #todo == 0 then
        LS.sync_away(names, 2.5)                  -- (the addons' own sync saves first)
        if quiet then windower.add_to_chat(207, '[adm] Nothing to copy: every addon in use already matches, or has no position/size settings.') end
        return
    end
    local joined = table.concat(todo, ',')
    windower.add_to_chat(207, ('[adm] Copying this character\'s position and size for %d addon%s to every character...'):format(#todo, #todo == 1 and '' or 's'))
    windower.send_ipc_message('am|sync_u|' .. joined)
    sync_unload(joined)
    coroutine.sleep(2.5)                          -- let them unload (some save as they go)
    local done = {}
    for _, name in ipairs(todo) do
        local writes, keys, missing = plan_sync(name)      -- again, from the files as they are now
        local wrote = 0
        for _, wr in ipairs(writes or {}) do
            local b = io.open(wr.path .. '.adm-backup', 'wb')
            if b then b:write(wr.old); b:close() end
            local w = io.open(wr.path, 'wb')
            if w then w:write(wr.new); w:close(); wrote = wrote + 1
            else windower.add_to_chat(123, ('[adm] %s: could not write %s.'):format(name, wr.path)) end
        end
        if wrote > 0 then
            done[#done + 1] = name
            if not quiet then
                local note = (missing and #missing > 0) and (' Skipped ' .. table.concat(missing, ', ') .. ': no settings file for it yet.') or ''
                windower.add_to_chat(207, ('[adm] %s: copied %s.%s'):format(name, table.concat(keys, ', '), note))
            end
        end
    end
    LS.sync_away(names)
    windower.send_ipc_message('am|sync_l|' .. joined)
    sync_reload(joined)
    if quiet then
        windower.add_to_chat(207, ('[adm] Done: %s. Each changed file has a copy beside it ending in .adm-backup.'):format(#done > 0 and table.concat(done, ', ') or 'nothing changed'))
    end
end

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
        windower.add_to_chat(207, ('[adm] %s isn\'t ticked for anyone, so there\'s nothing to reload.'):format(entry.name))
        return
    end
    reload_here(entry.name)
    windower.send_ipc_message('am|rl|' .. entry.name)
    windower.add_to_chat(207, ('[adm] Reloading %s wherever it\'s ticked.'):format(entry.name))
end

local function delete_list(name)
    load_model()
    local key = (name or ''):lower()
    if key == '' or key == 'global' or not model.profiles[key] then
        windower.add_to_chat(207, '[adm] No list by that name. Use //adm deletelist <character>.')
        return
    end
    local shown_name = model.profiles[key].name
    model.profiles[key] = nil
    for i = #model.order, 1, -1 do if model.order[i] == key then table.remove(model.order, i) end end
    if save_model() then
        windower.send_ipc_message('am|reload')
        windower.add_to_chat(207, ('[adm] Deleted %s\'s list - they use Global from their next login.'):format(shown_name))
    end
    if gui.open then build_cols(); draw() end
end

local function set_cat(name, cat)
    if not save_user(name, cat, nil) then return end
    refresh_info()
    windower.send_ipc_message('am|reload')
    windower.add_to_chat(207, ('[adm] %s is now under %s.'):format(name, cat))
end

-- How many addons Windower loads by itself, whatever is ticked here: the ones
-- switched on in the launcher (scripts/autoload/autoload.txt, which Windower
-- rewrites at every start) and any "lua load" lines in scripts/init.txt.
local INIT_PATH = windower.windower_path .. 'scripts\\init.txt'
local function count_loads(path, where)
    local s = read_all(path); if not s then return 0 end
    local n = 0
    for line in s:gmatch('[^\r\n]+') do
        local name = line:lower():match('^%s*lua%s+l%a*%s+([%w_%-]+)')
        if name and name ~= SELF and not OLD[name] then
            n = n + 1
            local had = outside_of[name]
            outside_of[name] = (had and had ~= where) and 'both' or where
        end
    end
    return n
end

local function open_init()
    -- opens init.txt in whatever Windows uses for text files (normally Notepad)
    local ok = pcall(function() os.execute('start "" "' .. INIT_PATH .. '"') end)
    if not ok and windower.open_url then pcall(windower.open_url, INIT_PATH) end
    windower.add_to_chat(207, '[adm] Opening ' .. INIT_PATH)
end

local function make_window()
    if bg then return end
    bg    = I(14, 18, 30, 255)          -- fully solid: the window is the focus while it's open
    head  = I(35, 45, 75, 255)
    for n = 1, 30 do lines[n] = I(70, 92, 145, 255) end
    tabhl = I(60, 80, 130, 255)
    gui.abc.hl = I(60, 80, 130, 255)
    focus_hl = I(45, 110, 70, 255)
    sbox  = I(34, 40, 62, 255)
    rowhl = I(120, 160, 255, 45)
    title = T()
    b_close = button(function() close_window() end)
    b_lock = button(function() gs.locked = not gs.locked; gui.armed = nil; save_gs() end)
    b_click = button(function() gs.double_click = not gs.double_click; gui.armed = nil; save_gs() end)
    b_sync = button(function() windower.send_command('adm sync ' .. (gs.sync and 'off' or 'on')) end)
    b_reload = button(function()
        gui.confirm_all = false
        if gui.confirm_reload then gui.confirm_reload = false; windower.send_command('adm reloadaddons')
        else gui.confirm_reload = true end
    end)
    b_reall = button(function()
        gui.confirm_reload = false
        if gui.confirm_all then gui.confirm_all = false; windower.send_command('adm reloadall')
        else gui.confirm_all = true end
    end)
    local labels = {'All'}
    for _, c in ipairs(CATS) do labels[#labels + 1] = c end
    labels[#labels + 1] = 'Recently Added';    TAB_ADDED = #labels
    labels[#labels + 1] = 'Recently Adjusted'; TAB_ADJUSTED = #labels
    for i, label in ipairs(labels) do tabs[i] = {obj = T(), label = label} end
    search_txt = T()
    b_clear = button(function() gui.search, gui.letter = '', nil; gui.top = 1 end)
    gui.abc.lbl, gui.abc.list = T(), {}
    for ch in ('abcdefghijklmnopqrstuvwxyz#'):gmatch('.') do
        local b = button(function() pick_letter(ch) end)
        b.ch = ch
        b.tip = function()
            local n = (gui.abc_count or {})[ch] or 0
            local what = ch == '#' and 'a number or symbol' or ch:upper()
            if ch == gui.letter then return 'Showing addons that start with ' .. what .. '.\nClick again (or Esc) to show everything.' end
            return ('Show the %d addon%s starting with %s, from every tab.\nTip: press the letter while the mouse is over this window.'):format(n, n == 1 and '' or 's', what)
        end
        gui.abc.list[#gui.abc.list + 1] = b
    end
    b_used  = button(function() gs.only_used = not gs.only_used; gui.top = 1; save_gs() end)
    b_apply = button(function() gs.apply_now = not gs.apply_now; save_gs() end)
    b_up    = button(function() gui.top = gui.top - ROWS end)
    b_dn    = button(function() gui.top = gui.top + ROWS end)
    pos_lbl, h_name, h_desc, h_all, h_rl, h_out = T(), T(), T(), T(), T(), T()
    for i = 1, ROWS do rows[i] = {name = T(), desc = T(), rl = T(), sy = T(), out = T(), checks = {}} end
    tip_bg = I(24, 32, 56, 255)                      -- before its text, so the text sits on it
    tip_txt = T()
    gui.tip_made = gui.made
    b_sync.tip = function()
        return gs.sync and 'Window sync is ON\nYour other characters copy this window\'s position,\nsize and options now and whenever they load.\nClick to turn it off.  (//adm sync off)'
            or 'Window sync is off\nClick to share this window\'s position, size and\noptions with your other characters: they copy\nthem now and whenever they load.  (//adm sync on)'
    end
    b_click.tip = function() return 'Whether a box needs one click or two.\n(//adm click single  or  //adm click double)' end
    b_lock.tip = function() return 'Locked: the boxes, [R] and [S] ignore clicks,\nso nothing gets changed by accident.' end
    b_reload.tip = function() return 'Unloads every addon on THIS character\'s list and\nloads them again.  (//adm reload)' end
    b_reall.tip = function() return 'The same in every game window, each one for its\nown character.  (//adm reloadall)' end
    b_used.tip = function() return 'all: every addon in your addons folder.\nin use: only those ticked for someone, or loaded\nby Windower itself.' end
    b_apply.tip = function() return 'on: ticking a box also loads or unloads the addon\non that character straight away.\noff: it only changes the list.' end
    footer, legend, outside = T(), {}, T()
    b_init = button(function() open_init() end)
    b_init.tip = function() return 'Opens scripts\\init.txt in Notepad.' end
    for n = 1, 3 do leg[n] = I(58, 64, 84, 255); legend[n] = T() end
    legend_more = T()
    leg_mark = I(14, 18, 30, 255)
    ghost_bg = I(35, 45, 75, 255); grab_line = I(120, 230, 255, 255)   -- before the ghost text
    ghost = T()
    gui.ghost_made = gui.made
    sb_track = I(30, 36, 56, 255)
    sb_thumb = I(110, 140, 200, 255)
end

refresh_outside = function()
    outside_of = {}
    n_launcher = count_loads(windower.windower_path .. 'scripts\\autoload\\autoload.txt', 'launcher')
    n_init = count_loads(INIT_PATH, 'init.txt')
end

-- Measuring every addon's files is slow (many file reads, OneDrive may sync them), so it's done in the
-- background, a few addons per frame, a little after loading and again every 10 minutes. Opening the window
-- only uses what's known; an addon the background pass hasn't seen yet is measured on its own.
gui.seen = {cache = {}, at = 0, every = 600}
function gui.apply_seen()
    local c, new = gui.seen, {}
    for _, e in ipairs(addon_list) do
        local k = c.cache[e.lname]
        if k then e.t_added, e.t_code, e.t_set = k[1], k[2], k[3]
        elseif not e.missing and c.at > 0 then new[#new + 1] = e end
    end
    if #new > 0 and #new <= 10 then                  -- just added: measure those few now
        pcall(update_seen, new)
        for _, e in ipairs(new) do c.cache[e.lname] = {e.t_added, e.t_code, e.t_set} end
    end
end
function gui.warm()                                  -- in a coroutine: notes and file sizes, bit by bit
    if gui.warming then return end
    gui.warming = true
    local ok, err = pcall(function()
        load_model(); load_user(); scan_addons(true)
        local list = {}
        for i, e in ipairs(addon_list) do
            list[i] = e
            if not e.desc then e.cat, e.desc = info(e.name) end   -- a readme may be read here
            if i % 4 == 0 then coroutine.sleep(0.03) end
        end
        update_seen(list, function(i) if i % 3 == 0 then coroutine.sleep(0.03) end end)
        local c = gui.seen
        for _, e in ipairs(list) do c.cache[e.lname] = {e.t_added, e.t_code, e.t_set} end
        c.at = os.time()
    end)
    gui.warming = false
    if not ok then windower.add_to_chat(167, '[adm] background scan: ' .. tostring(err)) end
    if gui.open then gui.apply_seen(); draw() end
end
function gui.refresh_seen()
    gui.apply_seen()
    if os.time() - gui.seen.at >= gui.seen.every and not gui.warming then coroutine.schedule(gui.warm, 0) end
end

local function open_window()
    refresh_outside()
    load_model(); load_user(); scan_addons(true)
    for _, e in ipairs(addon_list) do if not e.desc then e.cat, e.desc = info(e.name) end end   -- (known ones cost nothing)
    gui.refresh_seen(); make_window(); build_cols()
    gui.open = true; gui.top = 1; gui.moving = nil; gui.focus = false
    draw()
end

-- hover help: a small box of text next to the mouse
local function hide_tip()
    if not tip_key then return end
    tip_key = nil
    tip_txt:hide()
    if tip_bg then tip_bg:hide() end
end
local function show_tip(text, x, y)
    if text == tip_key then return end           -- already showing this one
    tip_key = text
    -- Boxes made after the tooltip (row checkboxes are made the first time a row needs them) would be
    -- drawn on top of it, so if anything newer exists the tooltip is made again, on top of everything.
    if not tip_bg or (gui.made or 0) > (gui.tip_made or 0) then
        if tip_bg then tip_bg:hide() end
        if tip_txt then tip_txt:hide() end
        tip_bg = I(24, 32, 56, 255); tip_txt = T()
        gui.tip_made = gui.made
    end
    local lines, w = 0, 0
    for line in (text .. '\n'):gmatch('(.-)\n') do
        lines = lines + 1
        if #line > w then w = #line end
    end
    local pw = math.floor(w * (L.gw or 7.5)) + 16
    local ph = math.floor(lines * gs.size * 1.65) + 10
    local px, py = x + 16, y + 22
    local ok, ws = pcall(windower.get_windower_settings)   -- keep it on the screen
    if ok and type(ws) == 'table' and ws.ui_x_res then
        if px + pw > ws.ui_x_res then px = math.max(0, x - pw - 8) end
        if py + ph > ws.ui_y_res then py = math.max(0, y - ph - 8) end
    end
    tip_bg:pos(px, py); tip_bg:size(pw, ph); tip_bg:show()
    tip_txt:text(text); tip_txt:color(235, 235, 235); tip_txt:pos(px + 7, py + 4); tip_txt:show()
end

-- what to say about the row part under the mouse (c: -1 [R], -2 [S], 0 All)
local function row_tip(e, c)
    if c == -1 then
        return ('Reload %s\nRestarts it in every game window where it is\nticked. Your lists are not changed.'):format(e.name)
    elseif c == -2 then
        return ('Sync %s\nCopies its position, size, fonts and colours from\nthe character you are on to every character.\nNothing else in its settings is touched, and the\nold file is kept beside it as an .adm-backup copy.\nThe addon restarts in every window.\nBy command: //adm sync %s'):format(e.name, e.name)
    elseif c == 0 then
        return 'All\nAdds this addon to Global and every character,\nor removes it from all of them if it is already\non for everyone.'
    end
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
    if not ghost_bg or (gui.made or 0) > (gui.ghost_made or 0) then   -- on top of everything, like the tooltip
        if ghost_bg then ghost_bg:hide(); grab_line:hide() end
        if ghost then ghost:hide() end
        ghost_bg = I(35, 45, 75, 255); grab_line = I(120, 230, 255, 255); ghost = T()
        gui.ghost_made = gui.made
    end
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

-- any heading under the mouse, Global included
local function head_any_at(x, y)
    if not L.rh then return nil end
    local rx, ry = x - gs.pos.x, y - gs.pos.y
    if ry < L.y_head - 2 or ry > L.y_head + L.rh then return nil end
    for n, col in ipairs(cols) do
        if col.x and rx >= col.x and rx < col.x + col.w then return n end
    end
end

-- A second click on the same name within a moment: show only what that
-- character loads (All tab, everyone's boxes still shown). Again to undo.
local function name_clicked(c)
    local col, now = cols[c], os.clock()
    if not col then return end
    local h = gui.hclick
    if h and h.key == col.key and now - h.t <= 0.6 then
        gui.hclick = nil
        if gui.fchar == col.key then gui.fchar = nil
        else gui.fchar = col.key; gui.tab, gui.search = 1, '' end
        gui.top = 1
    else
        gui.hclick = {key = col.key, t = now}
    end
end

local function row_col_at(x, y)
    if not L.rh then return nil end
    local rx, ry = x - gs.pos.x, y - gs.pos.y - L.y_list
    if rx < 0 or rx > W or ry < 0 or ry >= ROWS * L.rh then return nil end
    local i = math.floor(ry / L.rh) + 1
    if not rows[i] or not rows[i].entry then return nil end
    local c
    if rx >= L.rl_x and rx < L.rl_x + L.rl_w then                    -- Tools: [R] on the left, [S] on the right
        c = (rx < L.rl_x + L.rl_w / 2) and -1 or -2
    end
    if rx >= L.all_x and rx < L.all_x + L.all_w then c = 0 end       -- the "+ all / - all" button
    for n, col in ipairs(cols) do
        if col.x and rx >= col.x and rx < col.x + col.w then c = n end
    end
    return i, c
end

windower.register_event('mouse', function(t, x, y, delta, blocked)
    if not gui.open or blocked then return end
    local inside = x >= gs.pos.x and x <= gs.pos.x + W and y >= gs.pos.y and y <= gs.pos.y + H
    gui.over = inside

    if t == 0 then                                   -- move
        if drag then
            local nx, ny = x - drag.dx, y - drag.dy
            if not drag.moved then                   -- a click that hasn't moved yet: leave everything showing
                if math.abs(nx - gs.pos.x) + math.abs(ny - gs.pos.y) < 3 then return true end
                drag.moved = true
                hide_tip(); gui.drag_begin({[bg] = true, [head] = true, [title] = true})
            end
            gs.pos.x, gs.pos.y = nx, ny
            gui.drag_move()
            return true
        end
        if gui.sdrag then                            -- dragging the scroll bar
            hide_tip()
            local span = L.sb_h - L.sb_th
            local frac = span > 0 and (y - gs.pos.y - L.sb_y - gui.sdrag.dy) / span or 0
            local top = 1 + math.floor(frac * (#shown - ROWS) + 0.5)
            top = math.max(1, math.min(math.max(1, #shown - ROWS + 1), top))
            if top ~= gui.top then gui.top = top; draw() end
            return true
        end
        if gui.grab then hide_tip(); paint_grab(x); return true end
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
        local tip                                    -- hover help
        if inside then
            for _, b in ipairs(buttons) do
                if b.tip and b.text ~= '' and hit(b, x, y) then tip = b.tip(); break end
            end
            if not tip and i and c and c <= 0 then tip = row_tip(rows[i].entry, c) end
        end
        if tip then show_tip(tip, x, y) else hide_tip() end
        return
    end
    if t ~= 0 then hide_tip() end
    if t == 1 then                                   -- left down
        if not inside then
            if gui.focus then gui.focus = false; draw() end
            return
        end
        local was_focus = gui.focus or gui.edit ~= nil
        gui.focus = false
        gui.edit = nil                               -- clicking anywhere drops a half-typed note
        gui.flash_lock = false
        local was_confirm = gui.confirm_reload or gui.confirm_all
        for _, b in ipairs(buttons) do
            if b.fn and b.text ~= '' and hit(b, x, y) then
                if b ~= b_reload and b ~= b_reall then gui.confirm_reload, gui.confirm_all = false, false end
                b.fn(); if gui.open then draw() end
                return true
            end
        end
        gui.confirm_reload, gui.confirm_all = false, false
        for i, tb in ipairs(tabs) do
            if hit(tb, x, y) then
                if gui.moving then
                    if i > 1 and i <= #CATS + 1 then
                        local name = gui.moving
                        gui.moving = nil
                        if gui.demo then
                            for _, e in ipairs(gui.demo_list) do if e.name == name then e.cat = CATS[i - 1] end end
                        else
                            set_cat(name, CATS[i - 1])
                        end
                    end
                else
                    gui.tab, gui.top, gui.search, gui.letter = i, 1, '', nil
                end
                draw(); return true
            end
        end
        local sx, sy = gs.pos.x + L.sx, gs.pos.y + L.sy
        if x >= sx and x <= sx + L.sw and y >= sy and y <= sy + L.sh then
            gui.focus = true; draw(); return true
        end
        local ha = head_any_at(x, y)
        if ha and not head_at(x, y) then name_clicked(ha); draw(); return true end   -- Global: click only, no dragging
        if L.sb_th then                              -- the scroll bar: drag the handle, or click above / below it
            local rx, ry = x - gs.pos.x, y - gs.pos.y
            if rx >= L.sb_x - 3 and rx <= L.sb_x + L.sb_w + 3 and ry >= L.sb_y and ry <= L.sb_y + L.sb_h then
                if ry < L.sb_ty then gui.top = gui.top - ROWS
                elseif ry > L.sb_ty + L.sb_th then gui.top = gui.top + ROWS
                else gui.sdrag = {dy = ry - L.sb_ty} end
                gui.armed = nil
                draw(); return true
            end
        end
        local hc = head_at(x, y)
        if hc then gui.grab = hc; gui.armed = nil; draw(); paint_grab(x); return true end   -- start moving a character
        local i, c = row_col_at(x, y)
        if i and c then
            -- boxes do nothing while locked; otherwise one click or two, as chosen
            local e, now = rows[i].entry, os.clock()
            local key = (c == -1 and '*reload') or (c == -2 and '*sync') or (c == 0 and '*all') or cols[c].key
            local a = gui.armed
            if gs.locked then
                gui.armed = nil; gui.flash_lock = true; draw()
            elseif not gs.double_click or (a and a.lname == e.lname and a.key == key and now - a.t <= 0.6) then
                gui.armed = nil
                if c == -2 then
                    if not gui.demo then windower.send_command('adm sync ' .. e.name) end
                    paint_row(i)
                elseif c == -1 then reload_addon(e); paint_row(i)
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
            if to and to ~= from then reorder(from, to)
            else name_clicked(from) end              -- let go where it started: a click, not a drag
            draw(); return true
        end
        if gui.sdrag then gui.sdrag = nil; draw(); return true end
        if drag then
            local moved = drag.moved
            drag = nil
            if moved then gui.drag_end(); save_gs() end
            return true
        end
        if inside then return true end
        return
    end
    if t == 4 and inside then                        -- right down (Windower: 4 down, 5 up): pick an addon to move
        local i = row_col_at(x, y)
        if gui.moving then gui.moving = nil
        elseif i and gs.locked then gui.flash_lock = true
        elseif i then gui.moving = rows[i].entry.name end
        draw(); return true
    end
    if t == 10 and inside then
        if gui.ctrl then                             -- Ctrl + wheel: bigger / smaller
            local size = math.max(7, math.min(18, gs.size + (delta > 0 and 1 or -1)))
            if size ~= gs.size then
                gs.size = size; save_gs()
                for _, o in ipairs(objs) do o:size(size) end
            end
        else                                         -- wheel: 3 rows a notch
            gui.top = gui.top + (delta > 0 and -3 or 3)
        end
        draw(); return true
    end
    if inside and (t == 3 or t == 5 or t == 6) then return true end   -- the other button events over the window stay out of the game
end)

-- typing in the search box or in a note
local KEYS = {[2]='1',[3]='2',[4]='3',[5]='4',[6]='5',[7]='6',[8]='7',[9]='8',[10]='9',[11]='0',[12]='-',[13]='=',
    [16]='q',[17]='w',[18]='e',[19]='r',[20]='t',[21]='y',[22]='u',[23]='i',[24]='o',[25]='p',[26]='[',[27]=']',
    [30]='a',[31]='s',[32]='d',[33]='f',[34]='g',[35]='h',[36]='j',[37]='k',[38]='l',[39]=';',[40]="'",
    [44]='z',[45]='x',[46]='c',[47]='v',[48]='b',[49]='n',[50]='m',[51]=',',[52]='.',[53]='/',[57]=' '}
local SHIFTED = {['1']='!',['2']='@',['3']='#',['4']='$',['5']='%',['6']='^',['7']='&',['8']='*',['9']='(',['0']=')',
    ['-']='_',['=']='+',['[']='{',[']']='}',[';']=':',["'"]='"',[',']='<',['.']='>',['/']='?'}
local PASS = {[29]=true,[157]=true,[56]=true,[184]=true,[15]=true,[219]=true,[220]=true}   -- ctrl, alt, tab, win

local function chat_open()           -- typing into the game's chat line: leave the keys alone
    local ok, info = pcall(windower.ffxi.get_info)
    return ok and info and info.chat_open
end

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

require('keylock').watch(function() return gui.open and (gui.focus or gui.edit) end)        -- keys typed into a box stay out of the game
windower.register_event('keyboard', function(dik, pressed, flags, blocked)
    if dik == 42 or dik == 54 then gui.shift = pressed; return end
    if dik == 29 or dik == 157 then gui.ctrl = pressed; return end      -- Ctrl + wheel resizes the window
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
    if not gui.focus and gui.over and not gui.ctrl and not chat_open() then
        -- mouse over the window: a letter jumps to that letter, Esc / Backspace shows everything
        local ch = KEYS[dik]
        if ch and ch:match('%a') then pick_letter(ch); draw(); return true end
        if (dik == 1 or dik == 14) and gui.letter then gui.letter = nil; gui.top = 1; draw(); return true end
    end
    if dik == 1 and not gui.focus and not chat_open() then   -- Esc closes the window
        hide_tip(); close_window()
        return true
    end
    if not gui.focus or PASS[dik] then return end
    if dik == 1 then                                 -- Esc: clear, then leave the box
        if gui.search ~= '' then gui.search = '' else gui.focus = false end
    elseif dik == 28 or dik == 156 then              -- Enter
        gui.focus = false
    elseif dik == 14 then                            -- Backspace
        gui.search = gui.search:sub(1, -2)
    else
        local ch = typed(dik)
        if ch and #gui.search < 18 then gui.search = gui.search .. ch:lower(); gui.letter = nil end
    end
    gui.top = 1
    draw()
    return true
end)

---------------------------------------------------------------- other windows
local reload_mine   -- defined further down

-- takes on the Sync character's window position, size and options
local function adopt_layout(text)
    local t, x, y, size, dbl, used, apply = text:match('^(%d+)|([%-%d%.]+)|([%-%d%.]+)|(%d+)|(%a+)|(%a+)|(%a+)$')
    if not t then return end
    gs.layout_t = tonumber(t)
    gs.pos.x, gs.pos.y, gs.size = tonumber(x), tonumber(y), tonumber(size)
    gs.double_click, gs.only_used, gs.apply_now = (dbl == 'true'), (used == 'true'), (apply == 'true')
    config.save(gs)
    for _, o in ipairs(objs) do o:size(gs.size) end
    if gui.open then gui.top = 1; draw() end
end

-- on loading: copy the shared layout if it is newer than what this character last took
local function check_shared_layout()
    if gs.sync or not windower.ffxi.get_player() then return end
    local f = io.open(LAYOUT_PATH, 'r'); if not f then return end
    local text = f:read('*a'); f:close()
    local t = tonumber(text:match('^(%d+)|'))
    if t and t > (tonumber(gs.layout_t) or 0) then adopt_layout(text) end
end

-- //adm theme: the addons that take '<command> theme <name>', and the theme names they share.
-- (Kept on the gui table: the main chunk is at Lua's 200-local limit.) To add another themed addon,
-- add its folder name and its command here.
gui.THEMED = {equipviewerplus = 'evp', invspaceplus = 'isp', xivparty = 'xp'}
gui.THEME_NAMES = 'classic slate vanadiel azure gold crimson glass sandoria bastok windurst jeuno ahturhgan adoulin ffwindow promathia abyssea dynamis moghouse crystal fire ice wind earth lightning water light dark moogle chocobo mythril tonberry'
function gui.theme_here(name)               -- switch the themed addons running in this window
    load_model(); load_user(); scan_addons(); refresh_outside()   -- the addon list, even if the window was never opened
    local cmd, done = '', {}
    for _, e in ipairs(addon_list) do
        local short = gui.THEMED[e.lname]
        if short and not e.missing and runs_here(e.name) then
            cmd = cmd .. short .. ' theme ' .. name .. ';'
            done[#done + 1] = e.name
        end
    end
    if cmd ~= '' then windower.send_command(cmd) end
    return done
end

-- //adm all: run one command in this window. AddonManager's own words run as //adm (with the
-- ones that already reach every window turned into their this-window form, so nothing runs twice);
-- anything else is run as typed, e.g. 'evp theme next'.
gui.ADM_WORDS = {theme = true, themes = true, reload = true, reloadaddons = true, reloadall = true, load = true,
    unload = true, size = true, resetpos = true, click = true, demo = true, gui = true, show = true, find = true}
function gui.run_here(text)
    text = text:gsub('^%s*//', ''):gsub('^%s+', '')
    local first = (text:match('^(%S+)') or ''):lower()
    if first == 'adm' or first == 'am' or first == 'pm' then
        text = text:gsub('^%S+%s*', ''); first = (text:match('^(%S+)') or ''):lower()
    end
    if gui.ADM_WORDS[first] then
        if first == 'theme' or first == 'themes' then
            if not text:lower():find('%shere%s*$') then text = text .. ' here' end
        elseif first == 'reloadall' then
            text = 'reload'
        end
        windower.send_command('adm ' .. text)
    elseif text ~= '' then
        windower.send_command(text)
    end
end

windower.register_event('ipc message', function(msg)
    if msg == 'am|who' then local p = windower.ffxi.get_player(); if p then windower.send_ipc_message('am|me|' .. p.name) end return end
    local mn = msg:match('^am|me|(%a+)$')
    if mn then LS.here[mn:lower()] = os.clock(); return end
    local all = msg:match('^am|all|(.+)$')       -- //adm all from another window
    if all then gui.run_here(all); return end
    local th = msg:match('^am|theme|(%w+)$')     -- //adm theme from another window
    if th then gui.theme_here(th); return end
    if msg == 'am|reload' then
        load_model(); load_user()
        if gui.open then refresh_info(); build_cols(); draw() end
        return
    end
    if msg == 'am|reloadall' then                -- [Reload everyone]: each window restarts its own list
        coroutine.sleep(math.random() * 2)       -- not all in the same instant
        load_model(); reload_mine()
        return
    end
    local rl = msg:match('^am|rl|(.+)$')
    if rl then reload_here(rl); return end
    local su = msg:match('^am|sync_u|(.+)$')     -- a settings copy is starting: unload those addons here too
    if su then load_model(); refresh_outside(); sync_unload(su); return end
    local sl = msg:match('^am|sync_l|(.+)$')     -- ...and it's done: load them again
    if sl then sync_reload(sl); return end
    if msg == 'am|syncowner' then                -- another character took over [Sync: on]
        if gs.sync then gs.sync = false; config.save(gs); if gui.open then draw() end end
        return
    end
    local lay = msg:match('^am|layout|(.+)$')    -- the Sync character's window changed
    if lay then if not gs.sync then adopt_layout(lay) end return end
    local key, which, name = msg:match('^am|apply|([^|]+)|([lu])|(.+)$')
    if key then apply_change(key, which, name) end
end)

---------------------------------------------------------------- loading (as the original)
windower.register_event('load', function()
    -- never run two of these. (3.0.5) Only while their folders still have their old names: renamed (e.g. to ...OLD)
    -- they can't load, and unloading one that isn't loaded only prints a red "not loaded" error
    for _, old in ipairs({'plugin_manager', 'PluginManager'}) do
        if windower.dir_exists(windower.addon_path .. '../' .. old) then windower.send_command('lua unload ' .. old) end
    end
    coroutine.schedule(gui.warm, 8)                  -- notes and dates for the window, quietly in the background
    load_model()
    load_user()
    read_blacklist()
    refresh_outside()
    check_shared_layout()
    -- Already logged in means AddonManager itself was just reloaded: leave every
    -- addon exactly as it is. //adm load loads anything on your list that isn't
    -- running; //adm reload (or [Reload my addons]) restarts them all.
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
reload_mine = function()
    local p = model.profiles[profile_key()]; if not p then return end
    local u, l = '', '@'
    for _, it in ipairs(p.items) do
        if usable(it.kind, it.name) then
            u = u .. CMD[it.kind].u .. it.name .. ';'
            l = l .. CMD[it.kind].l .. it.name .. ';'
        end
    end
    if u == '' then return end
    windower.add_to_chat(207, '[adm] Reloading this character\'s addons...')
    windower.send_command(u)
    coroutine.sleep(3)
    windower.send_command(l)
end

windower.register_event('login', function(name)
    coroutine.sleep(3)
    check_shared_layout()
    send_list(profile_key(name), 'l')
end)

windower.register_event('logout', function(name)
    close_window()
    send_list(profile_key(name), 'u')
end)

-- an addon by its folder name, its short command (//adm sync pfoes), or the start of its name if only one fits
-- (the short names live inside the function: the main chunk is at Lua's 200-local limit)
find_addon = function(name)
    local l = (name or ''):lower()
    if l == '' then return nil end
    l = ({pfoes = 'peculiarfoes', evp = 'equipviewerplus', adm = 'addonmanager'})[l] or l
    for _, e in ipairs(addon_list) do if e.lname == l then return e end end
    local hit
    for _, e in ipairs(addon_list) do
        if e.lname:sub(1, #l) == l then
            if hit then return nil end            -- more than one starts that way: say nothing rather than guess
            hit = e
        end
    end
    return hit
end

windower.register_event('addon command', function(cmd, ...)
    if require('updatecheck').command(cmd, ...) then return end
    if require('retire').command(cmd, ...) then return end
    cmd = (cmd or ''):lower()
    local args = {...}
    local arg = args[1]
    if cmd == 'load' then send_list(profile_key(arg), 'l')
    elseif cmd == 'unload' then send_list(profile_key(arg), 'u')
    elseif cmd == 'size' and tonumber(arg) then
        gs.size = tonumber(arg); save_gs()
        for _, o in ipairs(objs) do o:size(gs.size) end
        draw()
    elseif cmd == 'resetpos' then
        gs.pos.x, gs.pos.y = 120, 120; save_gs(); draw()
    elseif cmd == 'find' or cmd == 'search' then
        if not gui.open then open_window() end
        gui.search = table.concat(args, ' '):lower():sub(1, 18); gui.top = 1
        draw()
    elseif cmd == 'cat' or cmd == 'desc' then
        load_model(); load_user(); scan_addons()
        local e = find_addon(arg)
        local rest = table.concat(args, ' ', 2)
        if not e then
            windower.add_to_chat(207, '[adm] No addon by that name. //adm cat <addon> <tab>  or  //adm desc <addon> <text>')
        elseif cmd == 'cat' then
            local cat = find_cat(rest)
            if cat then set_cat(e.name, cat)
            else windower.add_to_chat(207, '[adm] Tabs: ' .. table.concat(CATS, ', ')) end
        else
            if save_user(e.name, nil, (rest:gsub('|', '/'))) then
                refresh_info()
                windower.send_ipc_message('am|reload')
                windower.add_to_chat(207, ('[adm] Note for %s saved.'):format(e.name))
            end
        end
        if gui.open then draw() end
    elseif cmd == 'sync' and (arg == 'on' or arg == 'off') then
        -- this window's own position, size and options, shared with every character
        gs.sync = (arg == 'on')
        if gs.sync then
            windower.send_ipc_message('am|syncowner')
            save_gs()
            windower.add_to_chat(207, '[adm] Window sync on: your other characters copy this window\'s position, size and options now, and whenever they load.')
        else
            config.save(gs)
            windower.add_to_chat(207, '[adm] Window sync off: each character keeps its own window layout.')
        end
        draw()
    elseif cmd == 'sync' and arg and (arg:lower() == 'alts' or arg:lower() == 'alt') then
        load_model(); load_user(); scan_addons(); refresh_outside()
        if not windower.ffxi.get_player() then windower.add_to_chat(207, '[adm] Log in first: the copy is taken from the character you are on.'); return end
        local n = LS.sync_away(LS.in_use())
        if n == 0 then windower.add_to_chat(207, '[adm] Every character with settings here is logged in: //adm sync all does those.') end
        if gui.open then build_cols(); draw() end
    elseif cmd == 'sync' and arg and arg:lower() == 'from' then
        load_model(); load_user(); scan_addons(); refresh_outside()
        LS.sync_from(tostring(args[2] or ''))
        if gui.open then build_cols(); draw() end
    elseif cmd == 'sync' and arg then
        -- another addon's position/size: this character's copied to everyone
        load_model(); load_user(); scan_addons(); refresh_outside()
        if arg:lower() == 'all' then
            build_cols()                          -- (the lists are only filled in once the window has been opened)
            local names = {}
            for _, e in ipairs(addon_list) do
                if not e.missing and (outside_of[e.lname] or any_on(e)) then names[#names + 1] = e.name end
            end
            sync_addons(names, true)
        else
            local e = find_addon(arg)
            if e and not e.missing then sync_addons({e.name}, false)
            else windower.add_to_chat(207, '[adm] No addon by that name. //adm sync <addon>, //adm sync all, or //adm sync on|off for this window.') end
        end
        if gui.open then build_cols(); draw() end
    elseif cmd == 'add' or cmd == 'remove' or cmd == 'rem' then
        add_remove(cmd == 'add', args)
    elseif cmd == 'click' and (arg == 'single' or arg == 'double') then
        gs.double_click = (arg == 'double'); save_gs()
        windower.add_to_chat(207, '[adm] Boxes now need a ' .. arg .. ' click.')
        draw()
    elseif cmd == 'demo' then
        -- made-up characters, addons and ticks (nothing is saved or changed) so a
        -- screenshot gives nothing away; //adm demo again turns it off
        if gui.demo then gui.demo, gui.demo_list = nil, nil else start_demo() end
        gui.top, gui.moving = 1, nil
        if not gui.open then open_window() else build_cols(); draw() end
    elseif cmd == 'reloadaddons' or cmd == 'reload' then
        load_model(); reload_mine()
    elseif cmd == 'reloadall' then
        windower.send_ipc_message('am|reloadall')
        load_model(); reload_mine()
    elseif cmd == 'all' then
        local text = table.concat(args, ' ')
        if text:match('^%s*$') then
            windower.add_to_chat(207, '[adm] //adm all <command> runs it in every window, e.g. //adm all theme water, //adm all evp theme next')
            return
        end
        windower.send_ipc_message('am|all|' .. text)
        gui.run_here(text)
        windower.add_to_chat(207, '[adm] Sent to every window: ' .. text)
    elseif cmd == 'theme' or cmd == 'themes' then
        local name = (arg or ''):lower()
        if name == '' or not (' ' .. gui.THEME_NAMES .. ' '):find(' ' .. name .. ' ', 1, true) then
            windower.add_to_chat(207, '[adm] //adm theme <name> switches EquipViewerPlus and InvSpacePlus in every window. Themes:')
            windower.add_to_chat(207, '[adm] ' .. gui.THEME_NAMES:gsub(' ', ', '))
            return
        end
        local only_here = (args[2] or ''):lower() == 'here'
        if not only_here then windower.send_ipc_message('am|theme|' .. name) end
        local done = gui.theme_here(name)
        windower.add_to_chat(207, ('[adm] Theme %s: %s%s'):format(name,
            #done > 0 and table.concat(done, ', ') or 'no themed addon is running here',
            only_here and ' (this window only)' or ' (and the same in your other windows)'))
    elseif cmd == 'deletelist' then
        delete_list(arg)
    elseif cmd == '' or cmd == 'gui' or cmd == 'show' then
        if gui.open then close_window() else open_window() end
    else
        windower.add_to_chat(207, '[adm] //adm (window), //adm find <text>, //adm load|unload [name], //adm cat <addon> <tab>, ' ..
            '//adm add|remove <addon> [character|global|all], //adm desc <addon> <text>, //adm reloadaddons, //adm theme <name>, //adm all <command>, //adm deletelist <name>, //adm demo, //adm size <n>, //adm resetpos')
    end
end)

--[[
    Libra - your target, big and clear, for Windower 4.
    Copyright (c) 2026, Draylo. All rights reserved.

    Redistribution and use in source and binary forms, with or without modification, are permitted
    provided that the copyright notice, this list of conditions and the following disclaimer are kept.
    THIS SOFTWARE IS PROVIDED "AS IS" AND WITHOUT ANY WARRANTY.

    The look of FocusTarget (Dean James / Xurion of Bismarck: claim colours, the thin HP bar, the element
    icons in img/elements, used with credit) with the target parts of Bars:
      * the target's name, big, in its claim colour, and its HP
      * under it: what it is doing - casting, readying a TP move, using an item - and on whom,
        or who it is fighting when it's idle
      * the debuffs on it (yours, your party's and others'), with icons and time left
      * everything centred, so it grows outwards from the middle
      * a bar of your own actions: what you're casting (with its cast time filling up), your weapon
        skills and abilities, and what they did
      * a smaller bar for your sub target (<st>), while you're picking one
      * an aggro list: every monster on you, your party or alliance, and who it's on (aggro.lua)
      * monsters' jobs in Dynamis - Divergence: by the target's name, in the aggro list, over their heads
      * //libra setup: a settings window, everything in it is a click
      * drag it anywhere, any time; Ctrl + mouse wheel over it makes it bigger or smaller
      * 31 colour themes (the same set as the other addons; //adm theme switches them together)
      * learns real debuff durations: when one wears off, its time is remembered for next time
      * settings are kept per character (data/<name>.lua); each game window acts only for itself
      * //libra demo shows a made-up target, for testing and screenshots
    The target's level and ID: //libra level, //libra id (off to start; InfoBarPlus can show them too).
]]
_addon.name = 'Libra'
_addon.version = '2.0.1'
_addon.author = 'Draylo'
_addon.commands = {'libra'}
-- Windower grows its room for text in steps, for every addon together, and the screen flashes for a frame when it does.
-- So hidden spare texts are made when the addon loads (when a reload flashes anyway), as many as this character's
-- busiest moment needed last time, and every text made later lets one spare go first: windows opening later fit in
-- the room already there instead of growing it. (The number is kept per character in data/textpeak_<name>.txt.)
do
    local T_ = require('texts')
    local real_new, real_destroy = T_.new, T_.destroy
    local live, peak, saved, spare, me_ = 0, 0, 0, {}, nil
    local DIR = windower.addon_path .. 'data/'
    local function path() return me_ and (DIR .. 'textpeak_' .. me_ .. '.txt') end
    local function fill()
        local p = windower.ffxi.get_player()
        if not p or me_ == p.name then return end
        me_ = p.name
        local h = io.open(path(), 'r')
        local n = h and tonumber(h:read('*l')) or 250
        if h then h:close() end
        saved = n
        n = math.min(400, math.max(0, n - live))
        for i = #spare + 1, n do
            local o = real_new('', {pos = {x = -6000, y = -6000}, text = {size = 1, alpha = 0}, bg = {visible = false, alpha = 0}, flags = {draggable = false}})
            o:hide(); spare[i] = o
        end
    end
    local function keep()
        if not me_ or peak <= saved then return end
        if not windower.dir_exists(DIR) then windower.create_dir(DIR) end
        local h = io.open(path(), 'w')
        if h then h:write(tostring(peak)); h:close(); saved = peak end
    end
    T_.new = function(...)
        local o = table.remove(spare)
        if o then real_destroy(o) end
        live = live + 1
        if live > peak then peak = live end
        return real_new(...)
    end
    T_.destroy = function(t) live = live - 1; return real_destroy(t) end
    -- (1.92.56) Text Outline (Bars + Look > All Of It, or //libra outline): 'glow' draws the words as they were made
    -- (names edged in their claim colour), 'black' gives every word a thin black edge, 'none' leaves plain text. Each
    -- text's own outline is remembered, so a change shows at once on what's already on screen.
    local real_sc, real_sw, made = T_.stroke_color, T_.stroke_width, T_.new
    local asked = setmetatable({}, {__mode = 'k'})
    local function put(o, a)
        local m = LIBRA_EDGE or 'glow'
        if m == 'none' then real_sw(o, 0); return end
        real_sw(o, m == 'black' and math.min(a.w or 1, 1) or (a.w or 0))
        if m == 'black' then real_sc(o, 0, 0, 0) elseif a.r then real_sc(o, a.r, a.g, a.b) end
    end
    T_.stroke_color = function(o, r, g, b)
        if r == nil then return real_sc(o) end
        local a = asked[o] or {}; asked[o] = a; a.r, a.g, a.b = r, g, b
        if (LIBRA_EDGE or 'glow') == 'glow' then return real_sc(o, r, g, b) end
        put(o, a)
    end
    T_.stroke_width = function(o, w)
        if w == nil then return real_sw(o) end
        local a = asked[o] or {}; asked[o] = a; a.w = w
        if (LIBRA_EDGE or 'glow') == 'glow' then return real_sw(o, w) end
        put(o, a)
    end
    T_.new = function(str, set, ...)
        local o = made(str, set, ...)
        local sk = type(set) == 'table' and type(set.text) == 'table' and set.text.stroke
        local a = {w = 0}
        if type(sk) == 'table' then a.w, a.r, a.g, a.b = sk.width or 0, sk.red or 0, sk.green or 0, sk.blue or 0 end
        asked[o] = a
        if (LIBRA_EDGE or 'glow') ~= 'glow' then put(o, a) end
        return o
    end
    local gone = T_.destroy
    T_.destroy = function(t) asked[t] = nil; return gone(t) end
    function LIBRA_EDGE_APPLY()
        for o, a in pairs(asked) do pcall(put, o, a) end
    end
    fill()
    local last = os.clock()
    windower.register_event('login', function() coroutine.schedule(fill, 1) end)
    windower.register_event('logout', function() keep(); me_, peak = nil, live end)
    windower.register_event('unload', keep)
    windower.register_event('prerender', function()
        local now = os.clock()
        if now - last > 30 then last = now; keep() end
    end)
end


pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card, when Easel is there
LIFT = (function() local E = package.loaded.easel; return type(E) == 'table' and E.lift and E.lift() or nil end)()      -- (lifts a pop-up over the page, so it covers what's under it; nil when Windower draws)
require('luau')
-- (1.92.22) //libra perf: how long each part of Libra takes, to find what lags. Every event handler is timed while a
-- sample runs (10 seconds), then the slowest are said in the chat log, in milliseconds per frame.
do
    local P = {on = false, t = {}, c = {}, frames = 0}
    rawset(_G, 'LIBRA_PERF', P)
    local reg, clock, getinfo = windower.register_event, os.clock, debug.getinfo
    windower.register_event = function(ev, fn, ...)
        if type(ev) ~= 'string' or type(fn) ~= 'function' then return reg(ev, fn, ...) end
        local i = getinfo(fn, 'S')
        local key = ev .. ' (line ' .. tostring(i and i.linedefined or '?') .. ')'
        return reg(ev, function(...)
            if not P.on then return fn(...) end
            local t0 = clock()
            local r = {fn(...)}
            P.t[key] = (P.t[key] or 0) + clock() - t0
            P.c[key] = (P.c[key] or 0) + 1
            return unpack(r)
        end, ...)
    end
end
require('updatecheck')                          -- says when a newer version is out (//libra updates off: don't)
local images = require('images')
local texts = require('texts')
local res = require('resources')

local PATH = windower.addon_path
local DATA = PATH .. 'data/'
local IMG = PATH .. 'img/'
local ICON_DIR = PATH .. 'icons/'
local XIV_ICONS = PATH .. '../XivParty/assets/buffIcons/'
local DIA_SHOT = 1134                            -- (not a real effect: Dia made stronger by Light Shot, for its own icon)
local TMR_ICONS = PATH .. '../TimersPlus/icons/'

local function msg(s) windower.add_to_chat(207, '[Libra] ' .. s) end

----------------------------------------------------------------------------- themes (the shared 31)
local themes = {
    classic    = {bg = {0, 0, 0, 72}, border = false, cells = false, btn = {38, 48, 78}, btn_on = {50, 130, 210}},
    slate      = {bg = {16, 18, 24, 190}, border = {150, 160, 180, 255, 2}, cells = {255, 255, 255, 18}, btn = {44, 48, 60}, btn_on = {96, 112, 150}},
    vanadiel   = {bg = {10, 20, 60, 200}, border = {170, 190, 255, 255, 2}, cells = {120, 150, 255, 30}, btn = {30, 44, 100}, btn_on = {80, 110, 230}},
    azure      = {bg = {4, 22, 40, 200}, border = {60, 180, 230, 255, 2}, cells = {90, 200, 255, 26}, btn = {18, 52, 80}, btn_on = {40, 150, 210}},
    gold       = {bg = {20, 14, 4, 200}, border = {220, 180, 90, 255, 2}, cells = {255, 210, 120, 24}, btn = {70, 52, 20}, btn_on = {190, 140, 50}},
    crimson    = {bg = {30, 6, 8, 200}, border = {200, 70, 70, 255, 2}, cells = {255, 120, 120, 24}, btn = {80, 24, 28}, btn_on = {190, 60, 60}},
    glass      = {bg = {255, 255, 255, 28}, border = {255, 255, 255, 120, 1}, cells = false, btn = {60, 62, 72}, btn_on = {90, 130, 190}},
    sandoria   = {bg = {40, 8, 12, 205}, border = {200, 200, 215, 255, 2}, cells = {255, 120, 120, 24}, btn = {90, 24, 30}, btn_on = {180, 50, 60}},
    bastok     = {bg = {18, 26, 36, 205}, border = {80, 150, 230, 255, 2}, cells = {120, 170, 240, 24}, btn = {40, 60, 84}, btn_on = {60, 130, 210}},
    windurst   = {bg = {8, 28, 14, 205}, border = {220, 190, 80, 255, 2}, cells = {140, 220, 120, 24}, btn = {28, 70, 36}, btn_on = {70, 150, 60}},
    jeuno      = {bg = {30, 12, 34, 205}, border = {225, 185, 90, 255, 2}, cells = {230, 180, 255, 24}, btn = {70, 34, 78}, btn_on = {160, 90, 170}},
    ahturhgan  = {bg = {4, 32, 34, 205}, border = {215, 180, 110, 255, 2}, cells = {100, 220, 210, 24}, btn = {16, 76, 78}, btn_on = {40, 160, 150}},
    adoulin    = {bg = {34, 40, 44, 200}, border = {225, 240, 225, 255, 2}, cells = {140, 220, 160, 24}, btn = {58, 74, 70}, btn_on = {70, 160, 110}},
    ffwindow   = {bg = {8, 16, 96, 215}, border = {225, 230, 240, 255, 2}, cells = {120, 140, 255, 28}, btn = {28, 44, 150}, btn_on = {70, 100, 220}},
    promathia  = {bg = {8, 6, 12, 215}, border = {190, 170, 230, 255, 2}, cells = {190, 170, 230, 20}, btn = {36, 28, 48}, btn_on = {110, 90, 150}},
    abyssea    = {bg = {24, 6, 30, 210}, border = {220, 60, 200, 255, 2}, cells = {220, 90, 220, 24}, btn = {64, 20, 74}, btn_on = {170, 50, 160}},
    dynamis    = {bg = {16, 2, 4, 215}, border = {170, 20, 30, 255, 2}, cells = {200, 40, 50, 24}, btn = {60, 10, 14}, btn_on = {150, 25, 35}},
    moghouse   = {bg = {40, 26, 16, 210}, border = {235, 220, 180, 255, 2}, cells = {240, 210, 160, 22}, btn = {84, 58, 36}, btn_on = {170, 120, 70}},
    crystal    = {bg = {170, 220, 235, 60}, border = {235, 250, 255, 200, 1}, cells = {255, 255, 255, 30}, btn = {60, 110, 130}, btn_on = {110, 190, 220}},
    fire       = {bg = {36, 8, 4, 205}, border = {240, 90, 40, 255, 2}, cells = {255, 120, 80, 24}, btn = {90, 26, 12}, btn_on = {210, 70, 30}},
    ice        = {bg = {10, 26, 40, 200}, border = {170, 230, 255, 255, 2}, cells = {190, 235, 255, 26}, btn = {40, 80, 104}, btn_on = {110, 190, 235}},
    wind       = {bg = {6, 30, 16, 200}, border = {90, 220, 120, 255, 2}, cells = {120, 240, 150, 24}, btn = {24, 80, 44}, btn_on = {60, 180, 90}},
    earth      = {bg = {34, 24, 6, 205}, border = {220, 160, 50, 255, 2}, cells = {240, 190, 90, 24}, btn = {84, 60, 18}, btn_on = {190, 130, 40}},
    lightning  = {bg = {24, 8, 40, 205}, border = {190, 120, 255, 255, 2}, cells = {200, 150, 255, 24}, btn = {60, 30, 100}, btn_on = {140, 80, 230}},
    water      = {bg = {4, 12, 40, 205}, border = {50, 120, 240, 255, 2}, cells = {90, 150, 255, 24}, btn = {16, 40, 100}, btn_on = {40, 100, 220}},
    light      = {bg = {40, 36, 24, 190}, border = {255, 245, 200, 255, 2}, cells = {255, 250, 220, 26}, btn = {96, 88, 60}, btn_on = {220, 200, 120}},
    dark       = {bg = {8, 4, 14, 220}, border = {120, 70, 170, 255, 2}, cells = {140, 90, 190, 20}, btn = {34, 20, 50}, btn_on = {100, 60, 150}},
    moogle     = {bg = {40, 34, 40, 200}, border = {230, 50, 70, 255, 2}, cells = {255, 170, 200, 26}, btn = {120, 70, 96}, btn_on = {225, 110, 150}},
    chocobo    = {bg = {44, 36, 6, 205}, border = {250, 210, 60, 255, 2}, cells = {255, 225, 110, 24}, btn = {110, 90, 20}, btn_on = {220, 180, 40}},
    mythril    = {bg = {28, 32, 38, 200}, border = {200, 210, 225, 255, 2}, cells = {220, 230, 245, 22}, btn = {70, 78, 92}, btn_on = {140, 155, 180}},
    tonberry   = {bg = {14, 30, 20, 205}, border = {255, 150, 40, 255, 2}, cells = {120, 200, 140, 24}, btn = {36, 76, 48}, btn_on = {230, 130, 40}},
}
local theme_names = {'classic', 'slate', 'vanadiel', 'azure', 'gold', 'crimson', 'glass', 'sandoria', 'bastok', 'windurst', 'jeuno', 'ahturhgan', 'adoulin', 'ffwindow', 'promathia', 'abyssea', 'dynamis', 'moghouse', 'crystal', 'fire', 'ice', 'wind', 'earth', 'lightning', 'water', 'light', 'dark', 'moogle', 'chocobo', 'mythril', 'tonberry'}

----------------------------------------------------------------------------- FocusTarget's colours
-- name and bar colour, the name's outline, and the empty part of the bar, by who the target is
local CLAIM = {
    player     = {fill = {233, 255, 253}, edge = {30, 107, 176}, empty = {33, 54, 73}},
    npc        = {fill = {185, 255, 163}, edge = {82, 227, 36},  empty = {50, 87, 38}},
    unclaimed  = {fill = {252, 245, 173}, edge = {173, 150, 54}, empty = {58, 53, 25}},
    claimed    = {fill = {255, 189, 193}, edge = {190, 84, 84},  empty = {95, 25, 27}},
    outclaimed = {fill = {252, 173, 252}, edge = {156, 44, 156}, empty = {71, 16, 71}},
    defeated   = {fill = {152, 152, 152}, edge = {72, 72, 72},   empty = {40, 40, 40}},
}
local ELEMENT = {
    [0] = {240, 110, 110}, [1] = {77, 212, 219}, [2] = {126, 211, 33}, [3] = {237, 161, 34},
    [4] = {212, 57, 198}, [5] = {69, 134, 210}, [6] = {255, 255, 255}, [7] = {150, 120, 190},
    [15] = {255, 255, 255}, tp = {255, 120, 90}, item = {205, 150, 90}, ja = {235, 235, 235},
}
local WHITE, GREY, DIM, ORANGE, RED = {235, 235, 235}, {150, 150, 155}, {175, 175, 180}, {255, 170, 60}, {255, 80, 80}

----------------------------------------------------------------------------- settings (one file per character)
local defaults = {
    x = 700, y = 120,
    scale = 1.2,                -- Ctrl + wheel over it
    width = 380,                -- at scale 1
    font = 'Arial',
    theme = 'water',            -- (1.92.18) Draylo's own setup as the starting look; //libra setup changes any of it
    bg = {4, 12, 40, 205}, border = {50, 120, 240, 255, 2}, cells = {90, 150, 255, 24}, btn = {16, 40, 100}, btn_on = {40, 100, 220},
    panel = false,              -- a theme background behind it (off: just the text and bar, like FocusTarget)
    hpp = true,                 -- HP % at the right of the name
    dist = true,                -- distance at the left end, small
    anon = false,               -- anonymous mode (for videos): players' names replaced by You / Party 2 / Adventurer
    action = true,              -- what it is doing
    fighting = true,            -- who it is fighting, while it isn't doing anything else
    lock_target = false,        -- the main target bar locked in place: no dragging or resizing, clicks go to the game
    windows = 'top',            -- 'hide' = the whole target bar steps aside while you're using another addon's window over it
    over_windows = true,        -- true: its words are drawn over other addons' windows; off: an open window covers them
    deb_place = 'above',        -- (1.92.57) the target's buff/debuff icons: 'above' the HP bar (under the name) or 'under' it
    act_place = 'under',        -- (1.92.57) the target's "what it's doing" line: 'under' the HP bar, 'above' it, or (1.92.59) 'free': its own box
    text_edge = 'glow',         -- (1.92.56) words' outline: glow (as made: names edged in their claim colour), black (thin), none (plain)
    chunk_src = true,           -- what took each HP chunk, after its number: -12,345 (SB)
    abbr = {},                  -- your own short names: weapon skill / spell (lower case) -> short
    debuffs = true,
    party_buffs = true,         -- targeting a party member or a trust: their buffs, like a mob's debuffs
    my_buffs = true,            -- targeting yourself: your buffs
    timers = true,              -- time left under each debuff icon
    deb_fx = true,              -- (1.92) a burst when a debuff lands, smoke when it wears off
    bb_big = true,              -- buffs BuffBar shows big are big here too (and its Avatar Favor pictures)
    mob_buffs = true,           -- the buffs a monster gives itself (which ones: over.no_mbuff)
    mine_only = false,          -- only the debuffs you (and your pet) put on
    icon_set = 'auto',          -- auto | xipivot | xivparty | game
    learn = true,
    dur = {}, learned = {},     -- debuff name (lower case) -> seconds
    lhist = {},                 -- name, or name@monster, (lower case) -> its last 8 real times
    locked = false,
    visible = true,
    show_self = true,           -- the bar of your own actions
    cast_look = 'bar',
    bar_style = 'classic',      -- the target's HP bar: classic, crystal, cells, trail, gold, divider, ring, pulse
    heal_fx = 'rise',           -- healing on bars over heads: 'rise' (the piece floats up) or 'motes' (green motes gather into the bar)
    match = {},                 -- Match The Attack, your own pick per kind of hit (Hit Effects tab): kind -> effect; missing = the usual one
    anim_size = 200,            -- Animated effects (1.77): their size, in percent
    sound_on = true,            -- (1.80) click sounds in the settings window, like AutoWS: sounds/click.wav (a choice), sounds/remove.wav (off / removed)
    -- moments on the bars (1.78, Moments tab): a Resist bouncing off, a miss's whoosh, parry/block/counter marks,
    -- Stoneskin/Phalanx soaking a hit, the killing blow bursting the bar, an enfeeble's icon stamped on, cures and songs glowing
    moments = {resist = true, miss = true, guard = true, shield = true, kill = true, stamp = true, cure = true, song = true, blu_caster = true},
    chunk_fx = 'match',         -- how the HP a hit takes comes off (target bar and bars over heads): fall, match (by what hit it), or one of
                                --   split, shatter, slash, impact, pierce, flame, ice, wind, earth, lightning, water, light, dark, azure, skillchain
    move_clips = true,          -- a monster's TP move shown as a moving picture (AzureBook's clips) when there is one
    target_arrows = true,       -- pulsing arrows either side of what your target is doing
    act_frame = 'clear',        -- the box behind what a monster is doing: clear (none) | box
    incoming = true,            -- a monster that isn't your target casting or readying on you shows in the sub target box          -- how a monster's spell target is shown: tag | chevrons | bar | classic
    self_idle_hide = true,      -- ...shown only while you're casting, readying or waiting to act again
    self = {x = 760, y = 700, scale = 1, width = 300},
    tact = {x = 760, y = 330, scale = 1, placed = false},   -- (1.92.59) the target's "what it's doing" line, when it's on its own (Layout: Line Anywhere)
    show_target = true,         -- the target bar itself. Off: nothing of it, everything else goes on
    show_sub = true,            -- the smaller sub target bar
    focus = {x = 900, y = 100, scale = 0.9, width = 340, show = true, title = true, icons = true, same = true},   -- (Dec 27) the focus target's bar: //libra focus
    show_over = true,           -- little HP bars over your party members' heads (needs libs/_LibraEyes.dll)
    over = {scale = 1, lift = 0.1, self = true, names = false, below = true, pbar_up = 0, mobs = true, mob_lift = 0, fx_y = 0, pbar_w = 'fixed',
        mob_h = {},             -- monster name (lower case) -> how high its + / - sits, set with //libra overhead mobheight
        idle_h = {},            -- monster name (lower case), or 'm' .. its model, -> the game's height while idle, learned
        grow = {},              -- monster name or 'm' .. model -> how much taller the game makes it while fighting
        bars = true,            -- party members' HP bars
        jobs = true,            -- a monster's job next to its HP bar
        jobs_all = true,        -- ...and over ones close by that have no bar showing
        mob_bars = true,        -- HP bars over monsters: while they're taking damage, and always at 25% or below
        mob_ours = false,       -- ...or over every one you or your party have claimed, or that's on you, for as long as it's below 100%
        mob_all = false,        -- (1.93) ...or over every monster close by, before you pull
        mob_level = false,      -- (1.93) how it checks and its level, on the left of the bar (moblevel.lua)
        mob_pct = false,        -- (1.93) HP % inside the bar
        tinfo = false,          -- (1.95) your target's level, job and ID right on it, under its HP bar
        tinfo_bar = true,       -- (1.95.1) ...and its HP bar stays up with it, hurt or not (even with monsters' HP bars off)
        tb_dist_at = 'left',    -- your target's bar on the monster: where its distance goes: left, right, under, over (above its name), off
        tb_pct_at = 'mid',      -- ...and its HP %: mid (in the bar), left, right, under, over, off
        tb_num = 100, tb_w = 100, tb_h = 100,      -- ...how big those numbers are, and how long and how thick the bar is, in %
        tb_col = 'hp',          -- ...its colour: by its HP, as its name, or one of your own
        casts = 'ours',         -- what a monster casts or readies, on the monster: 'ours' (any fighting you or your party), 'target' (only yours), 'all', 'off'
        casts_on = 'under',     -- ...under everything it has there, or 'name': above its name
        cast_bar = true, cast_who = true, cast_size = 100,
        cast_stay = 3,          -- ...and once it's done, what it did stays under it this many seconds (0: not shown)
        mbuff_end = 'dim',      -- ...once their time is up: 'dim' (faint for half a minute), 'off' (gone at once), 'stay' (until a hit shows it's gone)
        mob_buffs = true,       -- monsters' own buffs, after their debuffs
        tb_fade = 0,            -- ...its HP % fades away after this many seconds without damage (0: it stays), and is back with the next hit
        tb_from = 'mid',        -- ...and where it empties: 'mid' from both ends toward the middle, 'right' from the right, as usual
        tinfo_on = 'bar',       -- (1.97) where it is: 'bar' just under its HP bar, 'name' above its name, 'body' on its body (dragging it picks)
        mbar_dx = 0, mbar_dy = 0,      -- (1.99) monsters' HP bars moved from just under their names (dragged): right and down, in pixels at 1080 from 12 yalms
        tinfo_y = 0,            -- ...bar, name: how many pixels higher (negative = lower)
        tinfo_x = 0,            -- ...and to the right (negative = left)
        tinfo_side = 'mid',     -- ...of its middle ('mid'), its left edge ('right') or its right edge ('left'), so a longer one grows away from the monster
        tinfo_by = 0.8, tinfo_bf = 0, tinfo_bl = 0,      -- body: yalms down from its name, forward and left on the body
        bar_style = 'classic',  -- the bars over heads: classic, crystal, cells, trail, gold, divider, ring, pulse (as the target's)
        fx = true,              -- + / - over party members
        fx_self = true,         -- + / - over your own head
        fx_max = '6',           -- debuff icons under a monster's bar: '4', '6', '8' or 'all'
        fx_wrap = 'row'},       -- 'row': all in one row; 'two': 6 a row, the rest on rows under it   -- fx_y: + / - icons, pixels lower (negative = higher)
    sub = {x = 760, y = 280, scale = 0.75, width = 300},
    aggro = {show = false, x = 40, y = 300, scale = 1, width = 300, max = 8, grow = 'down', bg = false, jobs = false,
        face = {none = 0}},     -- every monster on you and yours, and who it's on. face: how often each place the game says who one faces was right (aggro.lua)
    jobs = true,                -- a monster's job after its name (Dynamis - Divergence and other listed ones)
    job_where = 'dynamis',      -- dynamis: only there | all: anywhere a name in mobjobs.lua turns up | every: (1.94) every monster with a known job (mobinfo_jobs.txt)
    tlevel = false,             -- (1.94) the target's level, on a small line above its name
    tid = false,                -- (1.94) the target's ID (its index, in hex), there too
    info_place = 'above',       -- (1.99) where those go: 'above' the name on a small line, or 'beside' it (level on its left; job and ID on its right)
    win = {x = -1, y = -1, scale = 1, sm = {cw = 0}},   -- the settings window; sm: how big its background's characters are on this screen
    synced = 0,
    lite = false,               -- (1.92.19) //libra lite: no animations on this character; its HP bars (over heads too) stay, plain (kept through //libra sync)
}

local st, me = nil, nil
local U = {}
function U.copy(t)
    local o = {}
    for k, v in pairs(t) do o[k] = type(v) == 'table' and U.copy(v) or v end
    return o
end
function U.overlay(base, over)
    for k, v in pairs(over) do
        if type(v) == 'table' and type(base[k]) == 'table' and next(base[k]) ~= nil and #base[k] == 0 then
            U.overlay(base[k], v)
        else
            base[k] = type(v) == 'table' and U.copy(v) or v
        end
    end
    return base
end
function U.ser(v, ind)
    local t = type(v)
    if t == 'string' then return ('%q'):format(v) end
    if t ~= 'table' then return tostring(v) end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local out, ni = {}, ind .. '    '
    for _, k in ipairs(keys) do
        local ks = type(k) == 'number' and ('[' .. k .. ']') or (k:match('^[%a_][%w_]*$') and k or ('[' .. ('%q'):format(k) .. ']'))
        out[#out + 1] = ni .. ks .. ' = ' .. U.ser(v[k], ni)
    end
    return '{\n' .. table.concat(out, ',\n') .. '\n' .. ind .. '}'
end
function U.clamp(v, a, b) return math.max(a, math.min(b, v)) end
function U.round(v) return math.floor(v + 0.5) end
function U.nice(s) return (s or ''):gsub('(%a)([%w\']*)', function(a, b) return a:upper() .. b:lower() end) end

local S = {}
function S.save()
    if not st or not me then return end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    local file, tmp = DATA .. me .. '.lua', DATA .. me .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then return end
    f:write('return ' .. U.ser(st, '') .. '\n')
    f:close()
    os.remove(file)
    os.rename(tmp, file)
end
S.save_at = nil
function S.later() S.save_at = os.clock() + 3 end
-- (1.92.19) a settings file read as data only: no globals, so it can only build tables
function S.read_table(path)
    local fn = loadfile(path)
    if not fn then return nil end
    setfenv(fn, {})
    local ok, t = pcall(fn)
    if ok and type(t) == 'table' then return t end
    return nil
end
-- (1.92.19) //libra lite: the animations (animated hits, moments, debuff bursts, moving clips) off on this character.
-- (1.92.21) The HP bars, over heads too, stay: just plain, a falling chunk instead of an effect
S.LITE_KEYS = {'chunk_fx', 'anim_size', 'deb_fx', 'move_clips', 'target_arrows', 'moments'}
function S.apply_lite()
    if not st.lite then return end
    if not st.lite_v2 then st.show_over, st.lite_v2 = true, true end   -- (1.92.21) lite used to turn the bars over heads off: back on, once
    st.chunk_fx, st.anim_size, st.deb_fx, st.move_clips, st.target_arrows = 'fall', 100, false, false, false
    for k in pairs(st.moments) do st.moments[k] = false end
    st.moments.noeffect, st.moments.blu_caster, st.moments.blu_mode = false, false, 'off'
end
-- (Dec 27) the focus target's bar starts beside the target bar, or where this character had moved the FocusTarget addon's
-- (that addon's file is only read, as text)
function S.old_focus()
    local q = st.focus
    q.placed = true
    local ws = windower.get_windower_settings()
    q.x, q.y = math.floor(st.x + st.width * st.scale + 40), math.floor(st.y)
    if q.x + q.width * q.scale > (ws and ws.ui_x_res or 1920) then q.x = math.max(0, math.floor(st.x - q.width * q.scale - 40)) end
    local f = io.open(windower.addon_path .. '../FocusTarget/data/settings.xml', 'r')
    if not f then return end
    local s = f:read('*a'):lower()
    f:close()
    local x, y = (s:match('<' .. me:lower() .. '>(.-)</' .. me:lower() .. '>') or ''):match('<pos>%s*<x>(%-?%d+)</x>%s*<y>(%-?%d+)</y>')
    if x then q.x, q.y = tonumber(x), tonumber(y) end
end
function S.first()                                       -- how Libra starts for somebody new: start.lua, read as data
    if S.first_ == nil then S.first_ = windower.file_exists(PATH .. 'start.lua') and S.read_table(PATH .. 'start.lua') or false end
    if type(S.first_) == 'table' and type(S.first_.own_name) == 'table' and not S.first_ok then      -- (its background is one of AzureBook's pictures: without that addon, one Libra makes itself)
        S.first_ok = true
        local b = tostring(S.first_.own_name.back)
        if b:sub(1, 3) == 'mv:' and not windower.file_exists(PATH .. '../AzureBook/ui/teach/fx/' .. b:sub(4) .. '/00.png') then S.first_.own_name.back = 'azure' end
    end
    return type(S.first_) == 'table' and type(S.first_.over) == 'table' and S.first_ or nil
end
function S.load()
    st = U.copy(defaults)
    local t = S.read_table(DATA .. me .. '.lua')
    local first = S.first()
    if t then
        U.overlay(st, t)
        if first and type(t.own_name) ~= 'table' and not (type(t.over) == 'table' and (t.over.rings or t.over.shields)) then      -- (from before Libra had these: how they start. Yours stays as it is)
            st.own_name = U.copy(first.own_name)
            for k, v in pairs(first.over) do if k:sub(1, 4) == 'ring' or k:sub(1, 5) == 'shade' or k == 'holo' or k == 'shields' or k == 'points' then st.over[k] = type(v) == 'table' and U.copy(v) or v end end
            S.hello, S.save_soon = 'more', true
        end
    elseif first then U.overlay(st, U.copy(first)); S.hello, S.save_soon = true, true end      -- (nobody's own settings yet)
    LIBRA_EDGE = st.text_edge; if LIBRA_EDGE_APPLY then LIBRA_EDGE_APPLY() end     -- (1.92.56)
    if not st.ontop_v1 then                                                  -- 1.62.2: the target bar on top of other addons' windows
        st.over_windows, st.windows, st.ontop_v1 = true, 'top', true
    end
    if not st.over_v2 then st.over.self = true; st.over_v2 = true end      -- 1.29: your own bar on by default
    if not st.over_v4 then                                                   -- 1.45: bars under players' names, no label
        st.over.below, st.over.names, st.over.pbar_up = true, false, st.over.pbar_up or 0
        st.over_v4 = true
    end
    if not st.over_v5 then                                                   -- 1.92.17: players' bars back to just under the name, once
        st.over.pbar_y, st.over.far_y, st.over_v5 = nil, nil, true
        S.save_soon = true
    end
    if not st.over_casts then st.over_casts = true; if st.over.casts == 'target' then st.over.casts = 'ours' end end      -- (once: casts show on all we're fighting now)
    if not st.over_v6 then                                                   -- 1.97: the info on your target starts under its HP bar, off the name
        local ov = st.over
        ov.tinfo_on, ov.tinfo_x, ov.tinfo_y, ov.tinfo_side = 'bar', 0, 0, 'mid'
        st.over_v6, S.save_soon = true, true
    end
    if not st.over_v3 then                                                   -- 1.30.1: bars sit lower, just over the name
        if st.over.lift == 0.35 then st.over.lift = 0.1 end
        st.over_v3 = true
    end
    st.scale = U.clamp(tonumber(st.scale) or 1, 0.5, 2.5)
    st.width = U.clamp(math.floor(tonumber(st.width) or 380), 200, 900)
    if not themes[st.theme] then st.theme = 'classic' end
    st.aggro.max = U.clamp(math.floor(tonumber(st.aggro.max) or 8), 1, 15)
    for _, k in ipairs({'self', 'sub', 'aggro', 'focus'}) do
        local b = st[k]
        b.scale = U.clamp(tonumber(b.scale) or defaults[k].scale, 0.4, 2.5)
        b.width = U.clamp(math.floor(tonumber(b.width) or defaults[k].width), 150, 900)
    end
    st.win.scale = U.clamp(tonumber(st.win.scale) or 1, 0.6, 2)
    if not st.focus.placed then S.old_focus() end
    S.apply_lite()
end
function S.apply_theme(name)
    local t = themes[name]
    if not t then return false end
    st.theme = name
    st.bg = U.copy(t.bg)
    st.border = t.border and U.copy(t.border) or false
    st.cells = t.cells and U.copy(t.cells) or false
    st.btn, st.btn_on = U.copy(t.btn), U.copy(t.btn_on)
    return true
end
-- //libra sync (and //adm sync libra): this character's setup copied to the others. Each character keeps
-- its own file; data/_sync.lua only says whose file to copy and when, written by the window that asked.
-- Learned and set durations stay each character's own.
local SYNC_PATH = DATA .. '_sync.lua'
function S.adopt(from, stamp)
    if not st or not me or from == me or (st.synced or 0) >= stamp then return false end
    if type(from) ~= 'string' or not from:match('^%a+$') then return false end     -- (1.92.19) a character's name, nothing else
    local t = S.read_table(DATA .. from .. '.lua')
    if not t then return false end
    local keep_learned, keep_dur, keep_hist, keep_ct, keep_lite = st.learned, st.dur, st.lhist, st.ctime, st.lite
    st = U.overlay(U.copy(defaults), t)
    st.learned, st.dur, st.lhist, st.synced, st.ctime, st.lite = keep_learned, keep_dur, keep_hist, stamp, keep_ct, keep_lite
    S.apply_lite()
    LIBRA_EDGE = st.text_edge; if LIBRA_EDGE_APPLY then LIBRA_EDGE_APPLY() end     -- (1.92.56)
    S.save()
    return true
end
function S.adopt_pending()
    local t = S.read_table(SYNC_PATH)
    if type(t) == 'table' and type(t.from) == 'string' and type(t.t) == 'number' then return S.adopt(t.from, t.t) end
    return false
end
function S.step_theme(dir)
    local at = 1
    for i, n in ipairs(theme_names) do if n == st.theme then at = i end end
    return theme_names[(at - 1 + dir) % #theme_names + 1]
end

-- Learned times: each real duration seen (the game saying it wore off) is kept, the last 8 per spell and
-- the last 8 per spell on each kind of monster. A timer uses the middle one of those (so one resist or
-- one odd time doesn't throw it): for that monster once it's been seen twice there, else for the spell.
local function middle(list)
    local t = {}
    for i, v in ipairs(list) do t[i] = v end
    table.sort(t)
    local n = #t
    if n == 0 then return nil end
    if n % 2 == 1 then return t[(n + 1) / 2] end
    return U.round((t[n / 2] + t[n / 2 + 1]) / 2)
end
local function dur_of(name, fallback, mob)
    local k = (name or ''):lower()
    if st.dur[k] then return st.dur[k] end                          -- one you set yourself wins
    local h = mob and st.lhist[k .. '@' .. mob:lower()]
    local l = h and #h >= 2 and middle(h) or st.learned[k]
    if l and fallback and l < fallback * 0.5 then l = nil end      -- a learned time far short of the spell's: not trusted
    return l or fallback
end
local function remember(key, v)
    st.lhist = st.lhist or {}
    local h = st.lhist[key]
    if not h then h = {}; st.lhist[key] = h end
    h[#h + 1] = v
    while #h > 8 do table.remove(h, 1) end
    return h
end
local function learn(name, start, now, expected, mob)
    if not st.learn or not name or not start then return end
    local d = now - start
    if d < 2 or d > 3 * 3600 then return end   -- (short ones count too: a stun is a few seconds)
    if expected and d < expected * 0.5 then return end   -- far shorter than expected: it ended early, not learned
    local k = name:lower()
    local v = U.round(d)
    st.learned[k] = middle(remember(k, v))
    if mob and mob ~= '' then remember(k .. '@' .. mob:lower(), v) end
    S.later()
end
-- (1.92.7) real cast times: how long each monster (or player) really takes for each spell, timed from the start of the
-- cast to its end; the cast bar fills over that, once it's been seen. The middle of the last few, so one odd one doesn't throw it
function S.cast_of(who, spell, base)
    local k = (spell or ''):lower() .. '@' .. (who or ''):lower()
    local h = st.ctime and st.ctime[k]
    if not h or #h == 0 then return base end
    local t = {}
    for i, v in ipairs(h) do t[i] = v end
    table.sort(t)
    return t[math.floor((#t + 1) / 2)]
end
function S.cast_learn(who, spell, start, now, base)
    if not who or not spell or not start then return end
    local d = now - start
    if d < 0.3 or d > math.max(30, (base or 0) * 3) then return end
    st.ctime = st.ctime or {}
    local k = spell:lower() .. '@' .. who:lower()
    local h = st.ctime[k]
    if not h then h = {}; st.ctime[k] = h end
    h[#h + 1] = math.floor(d * 10 + 0.5) / 10
    while #h > 5 do table.remove(h, 1) end
    S.later()
end

----------------------------------------------------------------------------- icons (pulled from the game's files once)
-- The same places TimersPlus uses: an XIPivot pack with its own status icons (your "Icons" pack), else
-- XivParty's icons, else the game's own. Icons TimersPlus already pulled out are used as they are.
local R = {queue = {}, queued = {}, have = {}, miss = {}}
local XIP_DATS = PATH .. '../XIPivot/data/DATs/'
function R.pick()
    R.have, R.miss, R.queue, R.queued = {}, {}, {}, {}
    R.xip = nil
    local want = st and st.icon_set or 'auto'
    if want == 'auto' or want == 'xipivot' then
        local packs = windower.dir_exists(XIP_DATS) and (windower.get_dir(XIP_DATS) or {}) or {}
        table.sort(packs, function(x, y)
            local ix, iy = x:lower():find('icon') ~= nil, y:lower():find('icon') ~= nil
            if ix ~= iy then return ix end
            return x < y
        end)
        for _, n in ipairs(packs) do
            if windower.file_exists(XIP_DATS .. n .. '/ROM/119/57.DAT') then R.xip = XIP_DATS .. n; R.xip_name = n; break end
        end
    end
    local xiv_ok = windower.dir_exists(XIV_ICONS)
    R.mode = (R.xip and 'xipivot') or ((want == 'auto' or want == 'xivparty') and xiv_ok and 'xivparty') or 'game'
    R.sub = R.mode == 'xipivot' and ('xip_' .. R.xip_name:gsub('[^%w]', '') .. '/') or ''
    R.dir = ICON_DIR .. R.sub
    R.set_path = false
end
-- (1.92.54) XivParty's icons are the ones XivParty itself shows: its Icons From choice (//xp icons own: its
-- data/icons folder; pack: the pictures it took from your icon pack), and its layout's own icon folder, read from
-- this character's XivParty settings. Before, Libra always took XivParty's stock pictures, so custom icons never showed.
-- (Read as plain text, with patterns: nothing in those files is run.)
R.XV = {t = -100, dirs = nil, sig = '', have = {}, DIR = PATH .. '../XivParty/'}
function R.XV.read(path)
    local f = io.open(path, 'r')
    if not f then return nil end
    local x = f:read('*a'); f:close()
    return x
end
function R.XV.refresh()
    local XV, XIV_DIR, xv_read = R.XV, R.XV.DIR, R.XV.read
    local now = os.clock()
    if XV.dirs and now - XV.t < 10 then return end
    XV.t = now
    local p = windower.ffxi.get_player()
    local name = p and p.name and p.name:lower()
    local x = ((name and xv_read(XIV_DIR .. 'data/settings_' .. name .. '.xml')) or xv_read(XIV_DIR .. 'data/settings.xml') or ''):lower()
    -- (1.92.55) Windower's settings files keep a character's own choices in a section named after the character,
    -- after <global>, holding only what differs from it: look there first, then in <global>
    local mine = name and name:match('^%a+$') and x:match('<' .. name .. '>(.-)</' .. name .. '>') or ''
    local glob = x:match('<global>(.-)</global>') or x
    local function key(k) return mine:match('<' .. k .. '>%s*(.-)%s*</' .. k .. '>') or glob:match('<' .. k .. '>%s*(.-)%s*</' .. k .. '>') end
    local src = key('bufficonsource') or 'xivparty'
    local lay = key('layout') or ''
    local pack = 'assets/buffIcons/'
    if lay:match('^[%w _%-%.]+$') and not lay:find('..', 1, true) then
        local lx = (xv_read(XIV_DIR .. 'layouts/' .. lay .. '.xml') or ''):lower()
        local b = lx:match('<bufficons>(.-)</bufficons>') or ''
        local pth = b:match('<path>%s*(.-)%s*</path>')
        if pth and pth:match('^[%w _%-%./\\]+$') and not pth:find('..', 1, true) and not pth:find(':', 1, true) then
            pack = pth:gsub('\\', '/')
            if not pack:find('/$') then pack = pack .. '/' end
        end
    end
    local dirs = {}
    if src == 'own' then
        dirs[#dirs + 1] = {XIV_DIR .. 'data/icons/', '.png'}; dirs[#dirs + 1] = {XIV_DIR .. 'data/icons/', '.bmp'}
    elseif src == 'pack' then
        local xs = xv_read(PATH .. '../XIPivot/data/settings.xml') or ''
        for each in (xs:match('<overlays>(.-)</overlays>') or ''):gmatch('[^,]+') do
            local n = each:match('^%s*(.-)%s*$')
            if n ~= '' and n:match('^[%w _%-%.]+$') then dirs[#dirs + 1] = {XIV_DIR .. 'assets/buffIcons/xip_' .. (n:gsub('[^%w]', '_')) .. '/', '.bmp'} end
        end
        dirs[#dirs + 1] = {XIV_DIR .. 'assets/buffIcons/game/', '.bmp'}
    end
    dirs[#dirs + 1] = {XIV_DIR .. pack, '.png'}
    if pack ~= 'assets/buffIcons/' then dirs[#dirs + 1] = {XIV_ICONS, '.png'} end
    local sig = {}
    for _, d in ipairs(dirs) do sig[#sig + 1] = d[1] .. d[2] end
    sig = table.concat(sig, '|')
    XV.dirs = dirs
    if sig ~= XV.sig then                       -- XivParty's choice changed: look every picture up again
        XV.sig, XV.have = sig, {}
        R.have_x, R.have = {}, {}
        if XV.on_change then XV.on_change() end
    end
end
-- the picture XivParty shows for this buff, or nil
function R.XV.path(id)
    local XV = R.XV
    XV.refresh()
    local h = XV.have[id]
    if h == nil then
        h = false
        for _, d in ipairs(XV.dirs) do
            local f = d[1] .. id .. d[2]
            if windower.file_exists(f) then h = f; break end
        end
        XV.have[id] = h
    end
    return h or nil
end
-- debuffs: XivParty's icon first (as TimersPlus does): the XIPivot pack has see-through or blank icons
-- for many debuffs; XivParty's are solid and clear
R.have_x = {}
-- the avatars' Favors: XivParty's pictures first too (the faces); the ones pulled from the game's files are only
-- 32 across and come out faint
local FAVOR = {[422] = true, [423] = true, [424] = true, [425] = true, [426] = true, [427] = true, [428] = true,
    [429] = true, [430] = true, [577] = true, [625] = true}
-- BuffBar's choices, shared (BuffBar writes data/share_<character>.lua): its Favor picture style, and which
-- buffs it shows big; Libra shows those big too (on you and party members) when "Big Like BuffBar" is on
local BB = {t = -10, d = nil}
local BB_DIR = PATH .. '../BuffBar/'
function BB.get()
    local now = os.clock()
    if now - BB.t > 3 then
        BB.t = now
        local p = windower.ffxi.get_player()
        BB.d = p and S.read_table(BB_DIR .. 'data/share_' .. p.name .. '.lua') or nil   -- (1.92.19) read as data only
        if BB.d then
            local b = {}
            for _, id in ipairs(BB.d.big or {}) do b[id] = true end
            BB.d.bigset = b
        end
    end
    return BB.d
end
function R.icon(id, debuff)
    if id == DIA_SHOT then return IMG .. 'dia_shot.png' end          -- Dia with a Corsair's Light Shot on it
    if not id or id <= 0 or id >= 0x400 then return nil end
    if FAVOR[id] then
        local d = BB.get()
        if d and d.style and d.style ~= 'xivparty' then
            local p = BB_DIR .. 'icons/styles/' .. d.style .. '/' .. id .. '.png'
            if windower.file_exists(p) then return p end
        end
    end
    -- (1.92.13) buffs too, unless the icon set is picked by hand: the pack's Stoneskin (and others) are partly see-through
    if debuff or FAVOR[id] or not st or (st.icon_set or 'auto') == 'auto' then
        local h = R.XV.path(id)                -- (1.92.54) what XivParty itself shows
        if h then return h end
    end
    if R.have[id] then return R.have[id] end
    if not R.mode then R.pick() end
    if R.mode == 'xivparty' then
        local p = R.XV.path(id)                -- (1.92.54) XivParty's own choice, your custom icons too
        if p then R.have[id] = p; return p end
    end
    local now = os.clock()
    if R.miss[id] and now - R.miss[id] < 3 then return nil end
    for _, p in ipairs({R.dir .. id .. '.bmp', TMR_ICONS .. R.sub .. id .. '.bmp'}) do
        if windower.file_exists(p) then R.have[id] = p; return p end
    end
    R.miss[id] = now
    if not R.queued[id] then R.queued[id] = true; R.queue[#R.queue + 1] = id end
    return nil
end
function R.extract_next()
    local id = table.remove(R.queue, 1)
    if not id then return false end
    R.miss[id] = nil
    if R.extractor == nil then
        local ok, m = pcall(require, 'icon_extractor')
        R.extractor = ok and m or false
    end
    if not R.extractor then return false end
    if not R.set_path then
        R.set_path = true
        pcall(R.extractor.ffxi_path, R.mode == 'xipivot' and R.xip or nil)
    end
    if not windower.dir_exists(ICON_DIR) then windower.create_dir(ICON_DIR) end
    if not windower.dir_exists(R.dir) then windower.create_dir(R.dir) end
    local p = R.dir .. id .. '.bmp'
    if windower.file_exists(p) then return true end
    local tmp = p .. '.' .. (me or 'x') .. '.tmp'      -- each game window writes its own file, then moves it into place
    local ok = pcall(R.extractor.buff_by_id, id, tmp)
    if ok and windower.file_exists(tmp) then
        if windower.file_exists(p) then os.remove(tmp) else os.rename(tmp, p) end
    else
        os.remove(tmp)
    end
    return true
end

----------------------------------------------------------------------------- what's on the mobs, and what they're doing
-- your own effects that count as debuffs (everything else on you is a buff)
local DEBUFF = {}
for id = 1, 31 do DEBUFF[id] = true end
for id = 128, 149 do DEBUFF[id] = true end
for id = 557, 567 do DEBUFF[id] = true end
for _, id in ipairs({156, 167, 168, 174, 175, 177, 186, 189, 192, 193, 194, 223, 259, 404, 540, 572}) do DEBUFF[id] = true end

-- target debuffs: from what lands (anyone's), until it wears off, the mob dies or its time is up
-- Blue magic: the game data has no durations for most of it, so these are rough base times (seconds)
-- for the debuffs it lands; anything not listed gets 60s. As with everything else, once one wears off
-- the real time is learned and used from then on, and //libra dur <spell> <seconds> sets it yourself.
local BLU_DUR = {
    ['Sheep Song'] = 60, ['Yawn'] = 90, ['Dream Flower'] = 90, ['Soporific'] = 90, ['Pinecone Bomb'] = 10,
    ['Frightful Roar'] = 180, ['Filamented Hold'] = 90, ['Cimicine Discharge'] = 90, ['Embalming Earth'] = 180,
    ['Sound Blast'] = 30, ['Lowing'] = 60, ['Mortal Ray'] = 63, ['Cruel Joke'] = 60, ['Infrasonics'] = 60,
    ['Enervation'] = 30, ['Sandspin'] = 30, ['Maelstrom'] = 30, ['Foul Waters'] = 30, ['Retinal Glare'] = 12,
    ['Light of Penance'] = 30, ['Silent Storm'] = 300, ['Chaotic Eye'] = 180, ['Auroral Drape'] = 60,
    ['Sandspray'] = 90, ['Tourbillion'] = 60, ['Barbed Crescent'] = 120, ['Benthic Typhoon'] = 60,
    ['Tenebral Crush'] = 180, ['Paralyzing Triad'] = 30, ['Venom Shell'] = 45, ['Mysterious Light'] = 30,
    ['Stinking Gas'] = 60, ['Bad Breath'] = 30, ['Sweeping Gouge'] = 90, ['Corrosive Ooze'] = 60,
    ['Awful Eye'] = 60, ['Demoralizing Roar'] = 30, ['Feather Storm'] = 30, ['Searing Tempest'] = 30,
    ['Cold Wave'] = 30, ['Subduction'] = 30, ['Polar Roar'] = 30, ['Delta Thrust'] = 40, ['Blistering Roar'] = 60,
    ['Absolute Terror'] = 10, ['Jettatura'] = 5, ['Actinic Burst'] = 12, ['Blinding Fulgor'] = 12,
    ['Scouring Spate'] = 30, ['Entomb'] = 60, ['Grand Slam'] = 5, ['Dark Orb'] = 60, ['Saurian Slide'] = 60,
    ['Palling Salvo'] = 60, ['Osmosis'] = 60, ['Atra. Libations'] = 60, ['Disseverment'] = 180,
    ['Frenetic Rip'] = 5, ['Mind Blast'] = 30, ['Head Butt'] = 5, ['Sudden Lunge'] = 7, ['Thunderbolt'] = 5, ['Tail Slap'] = 5, ['Whirl of Rage'] = 5, ['Frypan'] = 5,
    ['Spiral Spin'] = 60, ['Silent Storm'] = 60,
    ['Blitzstrahl'] = 5, ['Anvil Lightning'] = 5, ['Feather Tickle'] = 60, ['Regurgitation'] = 30,
    ['Smite of Rage'] = 30, ['Queasyshroom'] = 90, ['Ice Break'] = 30, ['Cursed Sphere'] = 30,
    -- added effects of damage spells (BG Wiki minimums where it gives one, else 30s)
    ['Water Bomb'] = 30, ['Blastbomb'] = 30, ['Magnetite Cloud'] = 30, ['Gates of Hades'] = 30,
    ['Spectral Floe'] = 10, ['Embalming Earth'] = 180, ['Frost Breath'] = 30, ['Hecatomb Wave'] = 30,
    ['Thermal Pulse'] = 30, ['Radiant Breath'] = 30, ['Poison Breath'] = 30, ['Acrid Stream'] = 120,
    ['Tem. Upheaval'] = 30, ['Bilgestorm'] = 30, ['Sub-zero Smash'] = 180,
    -- physical spells (BG Wiki minimums; "varies with TP" ones: 30s)
    ['Seedspray'] = 90, ['Terror Touch'] = 60, ['Battle Dance'] = 30, ['Wild Oats'] = 30, ['Sprout Smack'] = 30,
}
-- weapon skills, job abilities, steps, pet and trust moves that debuff: rough base times (seconds);
-- anything not listed gets 60s, and the real time is learned once one wears off
local ABIL_DUR = {
    ['Armor Break'] = 180, ['Shield Break'] = 180, ['Weapon Break'] = 180, ['Full Break'] = 180,
    ['Shell Crusher'] = 180, ['Tachi: Kasha'] = 60, ['Tachi: Gekko'] = 60, ['Tachi: Ageha'] = 180,
    ['Tachi: Hobaku'] = 5, ['Smash Axe'] = 5, ['Brainshaker'] = 5, ['Shoulder Tackle'] = 5, ['Leg Sweep'] = 5,
    ['Infernal Scythe'] = 180, ['Guillotine'] = 60, ['Blade: Yu'] = 90, ['Flaming Arrow'] = 60,
    ['Angon'] = 90, ['Tomahawk'] = 90, ['Weapon Bash'] = 5, ['Shield Bash'] = 5, ['Violent Flourish'] = 5,
    ['Gambit'] = 96, ['Rayke'] = 47, ['Bully'] = 30, ['Feint'] = 60, ['Swordplay'] = 60,
    ['Lethargic Daze'] = 60, ['Sluggish Daze'] = 60, ['Weakened Daze'] = 60, ['Bewildered Daze'] = 60,
}
-- messages that say a debuff landed: 236/237/268/271 (single), 242/267/270/272/277/278 (the other mobs
-- of an AoE: "<mob> is asleep" is 267), 127/141 (abilities)
local DEBUFF_MSG = {[127] = true, [141] = true, [236] = true, [237] = true, [242] = true, [267] = true,
    [268] = true, [270] = true, [271] = true, [272] = true, [277] = true, [278] = true,
    [320] = true, [645] = true, [754] = true, [755] = true, [804] = true, [243] = true}     -- (243: a monster's move. 320, 645, 804: a pet's ward lands, e.g. a Blood Pact)
-- added-effect messages that are damage, drains or skillchains, not a debuff
local function not_debuff_msg(m)
    return m == nil or m == 0 or m == 163 or m == 229 or m == 152 or m == 161 or m == 162
        or (m >= 288 and m <= 302) or (m >= 385 and m <= 399) or (m >= 767 and m <= 770)
end
for id = 386, 400 do DEBUFF[id] = true end            -- Lethargic / Sluggish / Weakened Daze 1-5
for id = 448, 452 do DEBUFF[id] = true end            -- Bewildered Daze 1-5
DEBUFF[217] = true                                     -- Threnody
local DAZE = {[519] = 386, [520] = 391, [521] = 396, [591] = 448}   -- step message -> its daze, level 1
local function daze_family(status)
    for _, base in pairs(DAZE) do if status >= base and status <= base + 4 then return base end end
end
-- damage blue magic whose added effect the game doesn't report: the debuff it usually gives, assumed
-- when the damage lands (an approximation: a resisted effect still shows until its time is up)
-- Blood Pacts (and other pet moves) whose damage brings an effect the game doesn't report, as blue magic does: given when the damage lands
local PET_ADD = {
    ['Somnolence'] = 12, ['Geocrush'] = 10, ['Rock Throw'] = 13, ['Rock Buster'] = 11, ['Megalith Throw'] = 13,
    ['Mountain Buster'] = 11, ['Crag Throw'] = 12, ['Thunderspark'] = 4, ['Shock Strike'] = 10, ['Chaotic Strike'] = 10,
    ['Volt Strike'] = 10, ['Conflag Strike'] = 128, ['Diamond Storm'] = 148, ['Tidal Roar'] = 147,
}
local PET_DUR = {['Somnolence'] = 60, ['Geocrush'] = 5, ['Rock Throw'] = 180, ['Rock Buster'] = 30, ['Megalith Throw'] = 180,
    ['Mountain Buster'] = 30, ['Crag Throw'] = 60, ['Thunderspark'] = 120, ['Shock Strike'] = 5, ['Chaotic Strike'] = 5,
    ['Volt Strike'] = 5, ['Conflag Strike'] = 60, ['Diamond Storm'] = 180, ['Tidal Roar'] = 90,
    ['Nightmare'] = 90, ['Sleepga'] = 90, ['Slowga'] = 180, ['Mewing Lullaby'] = 60, ['Lunar Cry'] = 180, ['Ultimate Terror'] = 60,
    ['Eerie Eye'] = 60, ['Lunatic Voice'] = 90, ['Bitter Elegy'] = 180}
local BLU_ADD = {
    ['Water Bomb'] = 6, ['Regurgitation'] = 11, ['Ice Break'] = 11, ['Blastbomb'] = 11, ['Mysterious Light'] = 12,
    ['Magnetite Cloud'] = 12, ['Subduction'] = 12, ['Corrosive Ooze'] = 147, ['Searing Tempest'] = 128,
    ['Gates of Hades'] = 128, ['Blinding Fulgor'] = 156, ['Tenebral Crush'] = 149, ['Benthic Typhoon'] = 149,
    ['Entomb'] = 7, ['Spectral Floe'] = 28, ['Embalming Earth'] = 13, ['Frost Breath'] = 4, ['Mind Blast'] = 4,
    ['Hecatomb Wave'] = 5, ['Thermal Pulse'] = 5, ['Radiant Breath'] = 13, ['Poison Breath'] = 3,
    ['Acrid Stream'] = 167, ['Cold Wave'] = 129, ['Cursed Sphere'] = 3, ['Feather Storm'] = 3,
    ['Disseverment'] = 3, ['Scouring Spate'] = 147, ['Sweeping Gouge'] = 149, ['Saurian Slide'] = 147,
    ['Polar Roar'] = 11, ['Tem. Upheaval'] = 148, ['Barbed Crescent'] = 146, ['Tourbillion'] = 149,
    ['Paralyzing Triad'] = 4, ['Delta Thrust'] = 31, ['Head Butt'] = 10,
    ['Sudden Lunge'] = 10, ['Anvil Lightning'] = 10, ['Thunderbolt'] = 10, ['Blitzstrahl'] = 10,
    ['Frenetic Rip'] = 10,
    ['Bilgestorm'] = 147, ['Sub-zero Smash'] = 4,                   -- (Heavy Strike, Grand Slam, Smite of Rage: no added effect in game, Dec 22)
    ['Seedspray'] = 149, ['Terror Touch'] = 147, ['Battle Dance'] = 137, ['Wild Oats'] = 138, ['Sprout Smack'] = 13,
    ['Pinecone Bomb'] = 2, ['Queasyshroom'] = 3, ['Bad Breath'] = 13,
    ['Sandspin'] = 146, ['Maelstrom'] = 136, ['Foul Waters'] = 133, ['Palling Salvo'] = 135, ['Retinal Glare'] = 156,      -- Accuracy Down, STR Down, Drown, Bio, Flash
    -- stuns and others that were missing (Dec 16)
    ['Tail Slap'] = 10, ['Whirl of Rage'] = 10, ['Frypan'] = 10, ['Spiral Spin'] = 146,
    ['Silent Storm'] = 6,
}
DEBUFF[10] = true
DEBUFF[309] = true                                     -- Bust

local D = {
    me_id = nil,
    mobs = {},          -- mob id -> status id -> {spell, family, name, base, status, start, end_c, total, mine, party}
    acts = {},          -- actor id -> {text, el, target, start, done, fail}
    demo = false, demo_t0 = 0,
}
-- Blue Magic that gives several at once: the game only announces one of them. The one it tries first says the rest came too;
-- a later one on its own means the first didn't (resisted, or on already), so then it's just that one. any: whichever it says, all of them
D.BLU_ALL = {
    ['Auroral Drape'] = {6, 5},                          -- Silence, Blind
    ['Light of Penance'] = {5, 11, any = true},          -- Blind, Bind
    ['Bad Breath'] = {13, 3, 6, 4, 12, 11, 5, any = true, one = true},      -- Slow, Poison, Silence, Paralysis, Weight, Bind, Blind: on one short timer
    ['Corrosive Ooze'] = {147, 149, any = true},         -- Attack and Defense Down
    ['Benthic Typhoon'] = {149, 167, any = true},        -- Defense and Magic Defense Down
    ['Enervation'] = {149, 167, any = true},             -- Defense Down, Magic Defense Down
    ['Bilgestorm'] = {147, 149, 146, any = true},        -- Attack, Defense and Accuracy Down
    ['Radiant Breath'] = {13, 6, any = true},            -- Slow, Silence
}
local function u16(data, o) local a, b = data:byte(o + 1, o + 2); return (a or 0) + (b or 0) * 256 end
local function u32(data, o)
    local a, b, c, d = data:byte(o + 1, o + 4)
    return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
end

local PARTY_KEYS = {'p1', 'p2', 'p3', 'p4', 'p5', 'a10', 'a11', 'a12', 'a13', 'a14', 'a15', 'a20', 'a21', 'a22', 'a23', 'a24', 'a25'}
-- who did it: 'me' (you or your pet), 'party' (party/alliance, trusts, their pets), 'ally' (another player), nil (a mob)
function D.friendly(id)
    if id == D.me_id then return 'me' end
    local m = windower.ffxi.get_mob_by_id(id)
    local mine = windower.ffxi.get_mob_by_target('me')
    if m and mine and mine.pet_index and mine.pet_index ~= 0 and m.index == mine.pet_index then return 'me' end
    local party = windower.ffxi.get_party()
    if party then
        for _, k in ipairs(PARTY_KEYS) do
            local pm = party[k]
            if pm and pm.mob then
                if pm.mob.id == id then return 'party' end
                if m and pm.mob.pet_index and pm.mob.pet_index ~= 0 and pm.mob.pet_index == m.index then return 'party' end
            end
        end
    end
    if m and (m.in_party or m.in_alliance) then return 'party' end
    if id < 0x01000000 then return 'ally' end
    if not m then return nil end
    if m.spawn_type == 14 then return 'party' end
    return nil
end
function D.is_enemy(id)
    if not id or id < 0x01000000 then return false end
    return D.friendly(id) == nil
end

function D.put_debuff(target, status, src, actor_kind)
    local m = D.mobs[target]
    if not m then m = {}; D.mobs[target] = m end
    if src.id then
        for eff, e in pairs(m) do                 -- a stronger one already on stops this one; a weaker one is replaced
            local stronger = e.spell and res.spells[e.spell] and res.spells[e.spell].overwrites or {}
            for _, v in ipairs(stronger) do if v == src.id then return end end
            for _, v in ipairs(src.overwrites or {}) do if e.spell == v then m[eff] = nil end end
        end
    end
    local now = os.clock()
    local mobn = windower.ffxi.get_mob_by_id(target)
    mobn = mobn and mobn.name
    -- Stun gets weaker each time it lands on the same monster: its times are learned by how many have landed
    -- (1st, 2nd, 3rd, 4th or later; counting starts again after a minute without one). A later one with nothing
    -- learned yet starts from three quarters of the one before.
    local key = src.base
    if status == 10 and src.base then
        D.stun_n = D.stun_n or {}
        local sn = D.stun_n[target]
        if not sn or now - sn.t > 60 then sn = {n = 0} end
        sn.n, sn.t = sn.n + 1, now
        D.stun_n[target] = sn
        local n = math.min(sn.n, 4)
        local fb = src.fallback
        for i = 1, n do
            local k_i = i == 1 and src.base or (src.base .. ' #' .. i)
            fb = dur_of(k_i, i == 1 and src.fallback or fb * 0.75, mobn)
        end
        key = n == 1 and src.base or (src.base .. ' #' .. n)
        src.fallback = fb
    end
    local d = (key ~= src.base) and src.fallback or dur_of(src.base, src.fallback, mobn)
    if src.family then                            -- a daze: the next step adds 30s (to 2 minutes) and replaces the level
        local old = nil
        for eff, e in pairs(m) do if e.family == src.family then old = e; m[eff] = nil end end
        if old and old.end_c then
            local end_c = math.min(old.end_c + 30, now + 120)
            d = end_c - now
            src.start = old.start
        else
            d = 60
        end
    end
    local name = src.name or src.base
    -- what stops anybody stops what it was doing, whether or not the game says so (silence: only a spell; amnesia: only a move)
    local doing = D.STOPS[status] and D.acts[target]
    if doing and not doing.done and not ((status == 6 or status == 29) and doing.verb ~= 'casting') and not (status == 16 and doing.verb ~= 'readies') then D.stopped(target, D.STOPS[status], status) end
    m[status] = {spell = src.id, family = src.family, name = name, base = key, status = status,
        start = src.start or now, end_c = d and (now + d) or nil, total = d, mine = actor_kind == 'me',
        party = actor_kind == 'party'}
end
function D.add_debuff(target, sp, actor_kind, status)
    status = status or sp.status
    local fallback = sp.duration
    if sp.type == 'BlueMagic' then fallback = BLU_DUR[sp.en] or sp.duration or 60 end
    D.put_debuff(target, status, {id = sp.id, base = sp.en, fallback = fallback or 60, overwrites = sp.overwrites}, actor_kind)
end
local function landed(a, own_status, loose)
    local ok = function(p) return p and p > 0 and p < 1024 and (DEBUFF[p] or p == own_status or (loose and res.buffs[p] ~= nil)) end
    if DEBUFF_MSG[a.message] and ok(a.param) then return a.param end
    if a.has_add_effect and ok(a.add_effect_param) and not not_debuff_msg(a.add_effect_message) then
        return a.add_effect_param
    end
end
-- Debuffs monsters give your pets (avatars, wyverns, jug pets, luopans...): the game keeps no list of a pet's effects for you, so they're
-- worked out from the monster's moves, like the ones you give monsters, and learned the same way (the real time each time one wears
-- off, per move and per pet). Until a time is learned: the usual time for that effect (BG-Wiki's typical durations for monster moves)
local MOB_FX_DUR = {[2] = 30, [3] = 60, [4] = 60, [5] = 60, [6] = 60, [7] = 30, [8] = 120, [9] = 120, [10] = 5, [11] = 30, [12] = 60,
    [13] = 60, [14] = 30, [15] = 10, [16] = 60, [17] = 60, [19] = 30, [20] = 120, [21] = 60, [28] = 10, [31] = 60, [134] = 60, [135] = 60,
    [128] = 60, [129] = 60, [130] = 60, [131] = 60, [132] = 60, [133] = 60, [136] = 60, [137] = 60, [138] = 60, [139] = 60, [140] = 60,
    [141] = 60, [142] = 60, [144] = 60, [145] = 60, [146] = 60, [147] = 60, [148] = 60, [149] = 60, [156] = 30, [167] = 60, [168] = 60,
    [174] = 60, [175] = 60, [177] = 60, [186] = 60, [189] = 60, [192] = 60, [193] = 30, [194] = 60, [404] = 60, [540] = 60}
local function ability_name(cat, param)
    local r
    if cat == 3 then r = res.weapon_skills[param]
    elseif cat == 11 then r = res.monster_abilities and res.monster_abilities[param]
    else r = res.job_abilities[param] end
    return r and (r.en or r.english) or nil
end

-- a monster's job, by its name (mobjobs.lua): 'WAR|DRK' when the name only says it's one of the two; second: a notorious monster
local JOBS = require('mobjobs')
local JOB_COL, NM_COL = {150, 210, 255}, {255, 205, 70}
local in_dyna = {t = -1e9}
-- (1.94) every other monster's job: mobinfo_jobs.txt (BG Wiki, FFXIclopedia, InfoBar's list), read once, when it's first asked
-- for. It's only read as words, never run. Names there are in small letters and 23 long at most, as the game's are.
function D.any_job(name)
    if not D.all_jobs then
        D.all_jobs = {}
        local f = io.open(windower.addon_path .. 'mobinfo_jobs.txt', 'r')
        if f then
            for line in f:lines() do
                local j, names = line:match('^([%u|/%?]+)\t(.*)$')
                if j then for n in names:gmatch('[^;\r]+') do D.all_jobs[n] = j end end
            end
            f:close()
        end
    end
    return D.all_jobs[(name or ''):lower():sub(1, 23)]
end
function D.known_job(name)                            -- (1.95) whatever 'Where' is set to: the job, and whether it's a notorious monster
    local j = name and JOBS[name]
    if not j then return D.any_job(name) end
    local nm = j:sub(1, 1) == '*'
    return nm and j:sub(2) or j, nm
end
function D.listed_job(name) return name and JOBS[name] and true or false end
function D.job_of(name, demo, not_mob)
    local j = name and JOBS[name]
    if not j then
        if demo then return name == 'Demo Bztavian' and 'NIN|BLU' or nil end
        return st.job_where == 'every' and not not_mob and D.any_job(name) or nil
    end
    if not demo and st.job_where ~= 'all' and st.job_where ~= 'every' then
        local now = os.clock()
        if now - in_dyna.t > 2 then
            local z = res.zones[windower.ffxi.get_info().zone]
            in_dyna.t, in_dyna.v = now, z and (z.en or z.english or ''):find('Dynamis', 1, true) ~= nil
        end
        if not in_dyna.v then return nil end
    end
    local nm = j:sub(1, 1) == '*'
    return nm and j:sub(2) or j, nm
end

-- what the actor is doing: begun (casting, readying), then done (shown a moment longer), or interrupted
local function is_player(m) return m and (m.spawn_type == 1 or m.spawn_type == 13) end
-- anonymous mode: a player's name becomes "You", "Party 2"... (by party slot) or "Adventurer";
-- mobs, NPCs and trusts keep theirs
local ANON_KEYS = {'p0', 'p1', 'p2', 'p3', 'p4', 'p5', 'a10', 'a11', 'a12', 'a13', 'a14', 'a15', 'a20', 'a21', 'a22', 'a23', 'a24', 'a25'}
function D.anon(name, id)
    local dn = D.dup_pet_name and D.dup_pet_name(name, id)
    if dn then return dn end
    if not st or not st.anon or not name or not id or id >= 0x01000000 then return name end
    if id == D.me_id then return 'You' end
    local party = windower.ffxi.get_party()
    if party then
        for n, k in ipairs(ANON_KEYS) do
            local m = party[k]
            if m and m.mob and m.mob.id == id then
                return n <= 6 and ('Party ' .. n) or ('Alliance ' .. (n - 6))
            end
        end
    end
    return 'Adventurer'
end
local function short_name(id, actor)
    if id == actor then return nil end
    local m = windower.ffxi.get_mob_by_id(id)
    return m and m.name or nil
end
function D.set_act(actor, text, el, target, done, fail, cast, result, cat)
    local who = windower.ffxi.get_mob_by_id(actor)
    D.acts[actor] = {text = text, el = el, target = target, start = os.clock(), done = done, fail = fail,
        cast = cast, result = result, cat = cat, tid = D._tid, who = who and who.name}
end
-- how long after an action before you can act again (seconds), by the kind of action that finished
local LOCK = {[2] = 1.5, [3] = 2.5, [4] = 3.0, [5] = 3.0, [6] = 1.5, [11] = 2.0, fail = 2.5}
-- what a finished action did: damage (all its targets together), healing, or a miss / resist
local DMG = {[1] = true, [2] = true, [67] = true, [77] = true, [110] = true, [157] = true, [185] = true, [197] = true,
    [252] = true, [264] = true, [317] = true, [352] = true, [353] = true, [522] = true, [576] = true, [577] = true,
    [227] = true,                                     -- (227: Drain's "HP drained" is damage to the target)
    [379] = true, [265] = true, [747] = true, [648] = true, [650] = true, [413] = true}   -- (379: a Blood Pact's Magic Burst; 747: a weapon skill's)
local MP_DRAIN = {[228] = true, [276] = true}         -- Aspir's "MP drained": a number, not an effect (its param was taken for one)
local HEAL = {[7] = true, [24] = true, [102] = true, [103] = true, [238] = true, [263] = true, [306] = true,
    [318] = true, [367] = true, [539] = true, [587] = true}
local MISS = {[15] = true, [158] = true, [188] = true, [245] = true, [282] = true, [324] = true, [354] = true}
local RESIST = {[85] = true, [284] = true, [653] = true, [654] = true, [655] = true, [656] = true}
local function commas(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub('^(%d+)(%d%d%d)', '%1,%2')
        s = r
        if k == 0 then return s end
    end
end
-- what a finished action did, like Bars: damage or healing (total, and on how many targets), effects that
-- landed out of how many, misses and resists, and a skillchain's damage
local LANDED = {[243] = true, [320] = true, [645] = true, [754] = true, [755] = true, [804] = true, [127] = true, [141] = true, [236] = true, [237] = true, [242] = true, [267] = true, [268] = true,
    [270] = true, [271] = true, [272] = true, [277] = true, [278] = true, [230] = true, [266] = true, [319] = true,
    [194] = true, [203] = true, [205] = true, [186] = true}
local NOEFF = {[75] = true, [156] = true, [189] = true, [323] = true, [655] = true, [656] = true}
local function cs(c) return ('\\cs(%d,%d,%d)'):format(c[1], c[2], c[3]) end
local function sc_msg(m) return m and ((m >= 288 and m <= 302) or (m >= 385 and m <= 399) or (m >= 767 and m <= 770)) end
-- Corsair rolls: the message's param is the number rolled, not a status. 420/421/424/425 land the roll's
-- own effect; 422/426 are a bust (status 309).
local ROLL_ON = {[420] = true, [421] = true, [424] = true, [425] = true}
local ROLL_BUST = {[422] = true, [426] = true}
local function roll_status(act, a)
    if act.category ~= 6 then return nil end
    if ROLL_BUST[a.message] then return 309 end
    if ROLL_ON[a.message] then
        local r = res.job_abilities[act.param]
        return r and r.status and r.status > 0 and r.status or nil
    end
end
-- what a roll gives at each number (no job bonus, no gear), lucky and unlucky numbers: from Windower's RollTracker
-- (Copyright (c) 2013-2014, Thomas Rogers; BSD licence, see THIRD_PARTY_NOTICES.txt). /1024: shown as a %
local ROLLS = {
    ['Allies\''] = {{6,7,17,9,11,13,15,17,17,5,17}, '% Skillchain Damage', 3, 10}, ['Beast'] = {{64,80,96,256,112,128,160,32,176,192,320}, '% Pet: Attack', 4, 8, 1024},
    ['Blitzer\'s'] = {{2,3.4,4.5,11.3,5.3,6.4,7.2,8.3,1.5,10.2,12.1}, '% Attack Delay Down', 4, 9}, ['Bolter\'s'] = {{0.3,0.3,0.8,0.4,0.4,0.5,0.5,0.6,0.2,0.7,1.0}, ' Movement Speed', 3, 9},
    ['Caster\'s'] = {{6,15,7,8,9,10,5,11,12,13,20}, '% Fast Cast', 2, 7}, ['Chaos'] = {{64,80,96,256,112,128,160,32,176,192,320}, '% Attack', 4, 8, 1024},
    ['Choral'] = {{8,42,11,15,19,4,23,27,31,35,50}, ' Spell Interruption Down', 2, 6}, ['Corsair\'s'] = {{10,11,11,12,20,13,15,16,8,17,24}, '% Experience', 5, 9},
    ['Dancer\'s'] = {{3,4,12,5,6,7,1,8,9,10,16}, ' Regen', 3, 7}, ['Drachen'] = {{10,13,15,40,18,20,25,5,28,30,50}, ' Pet: Accuracy', 4, 8},
    ['Evoker\'s'] = {{1,1,1,1,3,2,2,2,1,3,4}, ' Refresh', 5, 9}, ['Fighter\'s'] = {{2,2,3,4,12,5,6,7,1,9,18}, '% Double Attack', 5, 9},
    ['Gallant\'s'] = {{48,60,200,72,88,104,32,120,140,160,240}, '% Defense', 3, 7, 1024}, ['Healer\'s'] = {{3,4,12,5,6,7,1,8,9,10,16}, '% Cure Potency Received', 3, 7},
    ['Hunter\'s'] = {{10,13,15,40,18,20,25,5,28,30,50}, ' Accuracy', 4, 8}, ['Magus\'s'] = {{5,20,6,8,9,3,10,13,14,15,25}, ' Magic Defense', 2, 6},
    ['Miser\'s'] = {{30,50,70,90,200,110,20,130,150,170,250}, ' Save TP', 5, 7}, ['Monk\'s'] = {{8,10,32,12,14,15,4,20,22,24,40}, ' Subtle Blow', 3, 7},
    ['Naturalist\'s'] = {{6,7,15,8,9,10,5,11,12,13,20}, '% Enhancing Duration', 3, 7}, ['Ninja'] = {{10,13,15,40,18,20,25,5,28,30,50}, ' Evasion', 4, 8},
    ['Puppet'] = {{5,8,35,11,14,18,2,22,26,30,40}, ' Pet: Magic Attack', 3, 7}, ['Rogue\'s'] = {{2,2,3,4,12,5,6,6,1,8,14}, '% Critical Hit Rate', 5, 9},
    ['Runeist\'s'] = {{10,13,15,40,18,20,25,5,28,30,50}, ' Magic Evasion', 4, 8}, ['Samurai'] = {{8,32,10,12,14,4,16,20,22,24,40}, ' Store TP', 2, 6},
    ['Scholar\'s'] = {{2,10,3,4,4,1,5,6,7,7,12}, '% Conserve MP', 2, 6}, ['Tactician\'s'] = {{10,10,10,10,30,10,10,0,20,20,40}, ' Regain', 5, 8},
    ['Warlock\'s'] = {{10,13,15,40,18,20,25,5,28,30,50}, ' Magic Accuracy', 4, 8}, ['Wizard\'s'] = {{4,6,8,10,25,12,14,17,2,20,30}, ' Magic Attack', 5, 9},
}
local BAR = {fir = 'Fire', bliz = 'Ice', aer = 'Wind', sto = 'Earth', thu = 'Thunder', wat = 'Water', sle = 'Sleep', poi = 'Poison',      -- (Barfire, Barfira ...: by how they start)
    par = 'Paralysis', blin = 'Blind', sil = 'Silence', pet = 'Petrify', vir = 'Disease', amn = 'Amnesia'}
-- someone's buffs: yours (0x063) or a party member's (0x076)
local function has_buff(id, b)
    if id == D.me_id then for _, q in ipairs(D.self_buffs or {}) do if q.id == b then return true end end return false end
    for _, q in ipairs(D.pbuffs and D.pbuffs[id] or {}) do if q == b then return true end end
    return false
end
-- what a buff that landed does, in a few words: a roll's number and what it gives, a bar spell's resistance, a Boost's stat
local function buff_words(act, roll_n)
    local G2, Y = cs({150, 235, 160}), cs({255, 218, 110})
    if act.category == 6 and roll_n then
        local r = res.job_abilities[act.param]
        local name = r and (r.en or r.english or ''):gsub(' Roll$', '')
        local q = name and ROLLS[name]
        if not q then return Y .. tostring(roll_n) .. '\\cr' end
        local v = q[1][roll_n]
        if not v then return Y .. tostring(roll_n) .. '\\cr' end
        if q[5] then v = ('%.1f'):format(v / q[5] * 100) end
        local luck = roll_n == q[3] and ' Lucky!' or roll_n == q[4] and ' Unlucky' or roll_n == 11 and ' XI!' or ''
        return Y .. roll_n .. luck .. '\\cr' .. G2 .. '  +' .. tostring(v) .. q[2] .. '\\cr'
    end
    if act.category ~= 4 then return nil end
    local sp = res.spells[act.param]
    local n = sp and (sp.en or sp.english) or ''
    local bar = n:match('^Bar(%a+)')
    if bar then bar = bar:lower(); local e = BAR[bar:sub(1, 3)] or BAR[bar:sub(1, 4)]; return e and G2 .. 'Resist ' .. e .. '\\cr' or nil end
    local stat = n:match('^Boost%-(%u+)') or n:match('^Gain%-(%u+)')
    if stat then
        if act.actor_id ~= D.me_id then return G2 .. stat .. ' +5 to +25\\cr' end
        local p = windower.ffxi.get_player()
        local skill = p and p.skills and p.skills.enhancing_magic or 0
        return G2 .. stat .. ' +' .. U.clamp(math.floor((skill - 300) / 10) + 5, 5, 25) .. '\\cr'      -- (BG-Wiki: floor((skill - 300) / 10) + 5, gear not counted)
    end
end
-- + when something lands (green for a buff, purple for an affliction), red - when it wears off
local FX_BUFF, FX_DEBUFF, FX_OFF = {120, 235, 130}, {200, 125, 255}, {255, 90, 80}
local function fx_col(fx) return fx.off and FX_OFF or (fx.bad and FX_DEBUFF or FX_BUFF) end
local function result_of(act)
    local n, dmg, heal, hit_d, hit_h, landed, missed, resisted, sc = 0, 0, 0, 0, 0, 0, 0, 0, 0
    local mp = 0
    local status, roll_n = nil, nil
    local dmg_me = nil                                -- what it did to you, when you were one of its targets
    for _, t in ipairs(act.targets or {}) do
        n = n + 1
        local d, h, l, m, r = false, false, false, false, false
        for _, a in ipairs(t.actions or {}) do
            local rs = roll_status(act, a)
            if rs then l = true; status = status or rs; if ROLL_ON[a.message] then roll_n = roll_n or a.param end
            elseif DMG[a.message] then
                dmg = dmg + (a.param or 0); d = true
                if t.id == D.me_id then dmg_me = (dmg_me or 0) + (a.param or 0) end
            elseif HEAL[a.message] then heal = heal + (a.param or 0); h = true
            elseif MP_DRAIN[a.message] then mp = mp + (a.param or 0); d = true
            elseif LANDED[a.message] then l = true; if a.param and a.param > 0 and a.param < 1024 then status = status or a.param end
            elseif MISS[a.message] then if act.category ~= 1 and act.category ~= 2 and D.friendly(t.id) and D.friendly(act.actor_id) then r, D.no_eff = true, act else m = true end
            elseif RESIST[a.message] or NOEFF[a.message] then r = true end
            if a.has_add_effect and sc_msg(a.add_effect_message) then sc = sc + (a.add_effect_param or 0) end
        end
        if d then hit_d = hit_d + 1 end
        if h then hit_h = hit_h + 1 end
        if l then landed = landed + 1 end
        if m and not d then missed = missed + 1 end
        if r and not l and not d then resisted = resisted + 1 end
        -- a spell with an effect (Ice Spikes, Protect...) whose message isn't one of the usual "gains the
        -- effect" ones: it landed when nothing says it missed, was resisted or did damage
        if not (d or h or l or m or r) then
            -- any other message that names a status (Cocoon's Defense Boost, a mob's own buffs, an item's...)
            -- counts as that effect landing; else a spell's own status
            local a1 = t.actions and t.actions[1]
            local p = a1 and a1.param
            if act.category == 5 then
                landed = landed + 1; status = status or 'item'     -- an item used (Trust Primer...): the item sign, not
                                                                     -- whatever buff its number happens to match
            elseif p and p > 0 and p < 1024 and res.buffs[p] and act.category ~= 1 and act.category ~= 2 then
                landed = landed + 1; status = status or p
            elseif act.category == 4 then
                local sp = res.spells[act.param]
                if sp and sp.status and sp.status > 0 then landed = landed + 1; status = status or sp.status end
            end
        end
    end
    local parts = {}
    local W, G, Gr = cs({255, 85, 85}), cs({120, 235, 130}), cs({150, 150, 155})      -- damage red, healing green
    local function count(k) return n > 1 and (Gr .. ' (' .. k .. '/' .. n .. ')\\cr') or '' end
    if mp > 0 and dmg == 0 then hit_d = 0 end         -- (Aspir alone: just the MP)
    if (dmg > 0 or hit_d > 0) and n > 1 and dmg_me then
        -- an AoE that hit you: your damage first, then the total and how many it hit
        parts[#parts + 1] = W .. commas(dmg_me) .. '\\cr' .. Gr .. ' (' .. commas(dmg) .. ' total, ' .. hit_d .. '/' .. n .. ')\\cr'
    elseif dmg > 0 or hit_d > 0 then parts[#parts + 1] = W .. commas(dmg) .. '\\cr' .. count(hit_d) end
    if heal > 0 then parts[#parts + 1] = G .. '+' .. commas(heal) .. '\\cr' .. count(hit_h) end
    local solace = heal > 0 and act.category == 4 and has_buff(act.actor_id, 417)      -- Afflatus Solace: cures give Stoneskin too
    if solace then
        local sp = res.spells[act.param]
        if sp and (sp.en or ''):find('^Cur') then parts[#parts + 1] = G .. '+ Stoneskin\\cr' else solace = false end
    end
    if mp > 0 then parts[#parts + 1] = cs({110, 170, 255}) .. commas(mp) .. ' MP\\cr' end
    local plus = landed > 0 and dmg == 0 and heal == 0       -- shown as + and the effect's icon
    if plus and not status then parts[#parts + 1] = G .. (n > 1 and ('landed ' .. landed .. '/' .. n) or 'landed') .. '\\cr' end
    if sc > 0 then parts[#parts + 1] = cs({255, 215, 120}) .. 'SC ' .. commas(sc) .. '\\cr' end
    if #parts == 0 and not (plus and status) then
        if missed > 0 then parts[1] = Gr .. (n > 1 and ('miss ' .. missed .. '/' .. n) or 'miss') .. '\\cr'
        elseif resisted > 0 then parts[1] = Gr .. (D.no_eff == act and 'no effect' or n > 1 and ('resist ' .. resisted .. '/' .. n) or 'resist') .. '\\cr'
        else return nil end
    elseif resisted > 0 and landed > 0 then
        parts[#parts + 1] = Gr .. (D.no_eff == act and 'no effect ' or 'resist ') .. resisted .. '\\cr'
    end
    local R = cs({255, 95, 95})
    if plus and status then
        -- "+ [icon] 3/4": the buff it gave, as its own icon ("- [icon]" for a debuff)
        local bad = status ~= 'item' and DEBUFF[status] or false
        local tail = (n > 1 and (Gr .. ' ' .. landed .. '/' .. n .. '\\cr') or '')
        local words = not bad and buff_words(act, roll_n)
        if words then tail = tail .. '  ' .. words end
        if #parts > 0 then tail = tail .. '  ' .. table.concat(parts, '  ') end
        return {s = (bad and cs(FX_DEBUFF) or G) .. '+\\cr', icon = status, bad = bad, tail = tail, raw = true, n = n, dmg = dmg > 0}
    end
    -- a damage spell or move that also debuffed (Tenebral Crush's Defense Down...): "1,234  - [icon] 2/3"
    local gave, gn, gs = D._gave or {}, 0, nil
    for _, tg in ipairs(act.targets or {}) do
        if gave[tg.id] then gn = gn + 1; gs = gs or gave[tg.id] end
    end
    if gs and #parts > 0 then
        return {s = table.concat(parts, '  ') .. '  ' .. cs(FX_DEBUFF) .. '+\\cr', icon = gs, bad = true,
            tail = gn < n and (Gr .. ' ' .. gn .. '/' .. n .. '\\cr') or '', raw = true, n = n, dmg = dmg > 0}
    end
    return {s = table.concat(parts, '  '), raw = true, n = n, dmg = dmg > 0, heal = heal > 0 and dmg == 0}
end
local BLU_HEAL = {['Pollen'] = true, ['Healing Breeze'] = true, ['Wild Carrot'] = true, ['Magic Fruit'] = true,
    ['Plenilune Embrace'] = true, ['White Wind'] = true, ['Restoral'] = true, ['Exuviation'] = true}
local function is_heal_spell(r)
    if not r then return false end
    if BLU_HEAL[r.en] then return true end
    local n = r.en or ''
    return r.skill == 33 and (n:find('^Cur') ~= nil or n:find('^Full Cure') ~= nil)
end
-- a pet's Blood Pact or Ready move: the game numbers those like job abilities, and read as a monster's move the number is another one
-- (until 1.59.1 Crimson Howl said Blindeye, and Fire IV said Eyes On Me)
local PACT = {BloodPactRage = true, BloodPactWard = true, Monster = true}
function D.pact(actor, id)
    local m, r = windower.ffxi.get_mob_by_id(actor), res.job_abilities[id]
    if not (m and r and PACT[r.type]) or m.spawn_type == 16 or is_player(m) then return nil end
    return r
end
-- a cast or a move that was stopped, and by what: the stun (sleep, terror ...) that has just landed, or the game saying it's paralyzed
D.STOPS = {[10] = 'Stunned', [2] = 'Asleep', [19] = 'Asleep', [193] = 'Asleep', [28] = 'Terrorized', [7] = 'Petrified', [6] = 'Silenced', [29] = 'Muted', [16] = 'Amnesia'}
D.held = {}                                              -- id -> {when, word, effect}: the game said so (paralyzed, intimidated)
function D.stopped(id, word, eff)
    local cur, now = D.acts[id], os.clock()
    if not cur then return end
    if cur.done then                                     -- stopped a moment ago, and only now it's known by what
        if cur.fail and word and not cur.why and now - cur.start < 1.5 then cur.why, cur.why_id = word, eff end
        return
    end
    if not word then
        local h, best = D.held[id], -1e9
        if h and now - h[1] < 1.5 then word, eff = h[2], h[3] end
        for s, w in pairs(D.STOPS) do
            local e = D.mobs[id] and D.mobs[id][s]
            if type(e) == 'table' and not word and now - (e.start or 0) < 2.5 and e.start > best then best, cur.why, cur.why_id = e.start, w, s end
        end
    end
    if word then cur.why, cur.why_id = word, eff end
    local est = cur.cast or cur.est
    cur.got = est and est > 0 and U.clamp((now - (cur.start or now)) / est, 0, 1) or nil      -- (how far it got)
    cur.done, cur.fail, cur.start = true, true, now
end
function D.hold(id, word, eff) D.held[id] = {os.clock(), word, eff}; D.stopped(id, word, eff) end
function D.ready_time(id)
    if not D.rdy then
        D.rdy = {}
        local f = io.open(windower.addon_path .. 'mobready.txt', 'r')         -- (only read as numbers)
        if f then
            for l in f:lines() do
                local ms, list = l:match('^(%d+)|([%d,%-]+)')
                for a, b in (list or ''):gmatch('(%d+)%-?(%d*)') do for i = tonumber(a), math.min(tonumber(b) or tonumber(a), 9999) do D.rdy[i] = tonumber(ms) / 1000 end end
            end
            f:close()
        end
    end
    return D.rdy[id] or 1
end
function D.track_action(act)
    local actor, cat = act.actor_id, act.category
    local t1 = act.targets and act.targets[1]
    local said = t1 and t1.actions and t1.actions[1] and t1.actions[1].message
    if said == 29 or said == 84 then D.hold(actor, 'Paralyzed', 4); return elseif said == 106 then D.hold(actor, 'Intimidated'); return end
    D._tid = t1 and t1.id
    local a1 = t1 and t1.actions and t1.actions[1]
    local tname = t1 and short_name(t1.id, actor)
    if cat == 7 or cat == 8 or cat == 9 then                       -- begins (or is interrupted)
        local cur = D.acts[actor]
        if act.param == 28787 then
            D.stopped(actor)
            return
        end
        if not a1 then return end
        local id = a1.param
        if cat == 7 then
            local r = is_player(windower.ffxi.get_mob_by_id(actor)) and res.weapon_skills[id] or D.pact(actor, id) or (res.monster_abilities and res.monster_abilities[id])
            if r then D.set_act(actor, r.en or r.english, 'tp', tname); D.acts[actor].verb, D.acts[actor].mid = 'readies', id
                local base = D.ready_time(id)
                D.acts[actor].base, D.acts[actor].est = base, S.cast_of(D.acts[actor].who, 'tp ' .. (r.en or r.english or ''), base > 0 and base or nil)
            end
        elseif cat == 8 then
            local r = res.spells[id]
            local cm = windower.ffxi.get_mob_by_id(actor)
            local ct = S.cast_of(cm and cm.name, r and r.en, r and r.cast_time)      -- (1.92.7) the time it really takes, once seen
            if r then D.set_act(actor, r.en, r.element, tname, false, false, ct); D.acts[actor].verb = 'casting'; D.acts[actor].base = r.cast_time; D.acts[actor].heal = is_heal_spell(r); D.acts[actor].sid = id; if D.on_cast then pcall(D.on_cast, r) end end
        else
            local r = res.items[id]
            if r then D.set_act(actor, r.en, 'item', tname, false, false, r.cast_time); D.acts[actor].verb = 'using' end
        end
        -- a monster that isn't your target starts something on you: it pops up in the sub target box
        local me_p = windower.ffxi.get_player()
        if me_p and t1 and t1.id == me_p.id and actor ~= me_p.id and D.acts[actor] and not D.acts[actor].done then
            local am = windower.ffxi.get_mob_by_id(actor)
            if am and am.spawn_type == 16 then D.incoming = {id = actor, t = os.clock()} end
        end
    elseif cat == 12 then                                           -- ranged attack begins
        if act.param == 28787 then D.stopped(actor); return end
        D.set_act(actor, 'Ranged Attack', 'ja', tname)
    elseif cat == 2 then
        D.set_act(actor, 'Ranged Attack', 'ja', tname, true, false, nil, result_of(act), 2)
    elseif cat == 3 or cat == 4 or cat == 5 or cat == 6 or cat == 11 or cat == 13 then   -- finishes
        if act.param == 28787 or cat == 4 and (said == 16 or said == 17 or said == 18) then D.stopped(actor); return end
        if D.incoming and D.incoming.id == actor and not D.incoming.done then D.incoming.done = os.clock() end
        local name, el
        if cat == 4 then local r = res.spells[act.param]; name = r and r.en; el = r and r.element
        elseif cat == 5 then local r = res.items[act.param]; name = r and r.en; el = 'item'
        else name = ability_name(cat, act.param); el = (cat == 6) and 'ja' or 'tp' end
        if not name then D.acts[actor] = nil; return end
        local cur = D.acts[actor]                       -- (1.92.7) a cast that ran to its end: its real time learned
        if cat == 4 and cur and not cur.done and cur.verb == 'casting' and cur.sid == act.param then
            S.cast_learn(cur.who, name, cur.start, os.clock(), cur.base)
        elseif cat == 11 and cur and not cur.done and cur.verb == 'readies' and cur.text == name then
            S.cast_learn(cur.who, 'tp ' .. name, cur.start, os.clock(), cur.base)
        end
        local r = result_of(act)
        if r and r.n > 1 then tname = nil end
        D.set_act(actor, name, el, tname, true, false, nil, r, cat)
        D.acts[actor].heal = (r and r.heal) or (cat == 4 and is_heal_spell(res.spells[act.param])) or false
        if cat == 4 then D.acts[actor].sid = act.param end
    end
end

-- damage and healing each one takes (from anyone's actions), for the little numbers on the HP bar
D.hits = {}             -- id -> list of {t, n, heal}
D.fx = {}               -- character id -> {status, t, bad}: the last buff or debuff that landed on them
-- a buff's + waits until the spell's animation has played out (a debuff's - shows straight away)
local FX_WAIT = {[4] = 1.4, [3] = 0.9, [5] = 0.9, [6] = 0.9, [11] = 0.9, [13] = 0.9, [14] = 0.6, [15] = 0.6}
-- short names for what took a chunk: the usual ones people use, else worked out from the name
local ABBR = {
    ['savage blade'] = 'SB', ['expiacion'] = 'Expa', ['chant du cygne'] = 'CdC', ['requiescat'] = 'Req',
    ['sanguine blade'] = 'Sang', ['black halo'] = 'BH', ["rudra's storm"] = 'Rudra', ['evisceration'] = 'Evis',
    ['aeolian edge'] = 'AE', ['torcleaver'] = 'Torc', ['resolution'] = 'Reso', ['upheaval'] = 'Uph',
    ["ukko's fury"] = 'Ukko', ['leaden salute'] = 'Leaden', ['last stand'] = 'LS', ['wildfire'] = 'WF',
    ['trueflight'] = 'TF', ['judgment'] = 'Judg', ['hexa strike'] = 'Hexa', ['realmrazer'] = 'Realm',
    ['knights of round'] = 'KoR', ['atonement'] = 'Atone', ['victory smite'] = 'VS', ['shijin spiral'] = 'Shijin',
    ['asuran fists'] = 'AF', ['impulse drive'] = 'ID', ['stardiver'] = 'Star', ['camlann\'s torment'] = 'Camlann',
    ['circle blade'] = 'CB', ['vorpal blade'] = 'VB', ['swift blade'] = 'Swift', ['dimidiation'] = 'Dimi',
    ['mistral axe'] = 'Mistral', ['decimation'] = 'Deci', ['cloudsplitter'] = 'Cloud', ['ruinator'] = 'Ruin',
    ['fell cleave'] = 'Fell', ['steel cyclone'] = 'Cyclone', ['insurgency'] = 'Insurg', ['entropy'] = 'Entropy',
    ['cross reaper'] = 'CR', ['catastrophe'] = 'Cata', ['retribution'] = 'Retri', ['shattersoul'] = 'Shatter',
    ['myrkr'] = 'Myrkr', ['spinning slash'] = 'SpinS', ['ground strike'] = 'GS', ['coronach'] = 'Coro',
    ['jishnu\'s radiance'] = 'Jishnu', ['empyreal arrow'] = 'EA', ['detonator'] = 'Deto', ['hot shot'] = 'HotS',
    ['tenebral crush'] = 'TC', ['sinker drill'] = 'SD', ['spectral floe'] = 'Floe', ['entomb'] = 'Entomb',
    ['subduction'] = 'Subd', ['anvil lightning'] = 'Anvil', ['silent storm'] = 'SStorm', ['searing tempest'] = 'Sear',
    ['blinding fulgor'] = 'Fulgor', ['scouring spate'] = 'Spate', ['charged whisker'] = 'Whisk',
    ['skillchain'] = 'SC', ['ranged attack'] = 'RA',
}
local ROMAN = {I = true, II = true, III = true, IV = true, V = true, VI = true}
function D.short(name)
    if not name or name == '' then return nil end
    local key = name:lower()
    if st and st.abbr and st.abbr[key] then return st.abbr[key] end
    if ABBR[key] then return ABBR[key] end
    local after = name:match(':%s*(.+)$')                   -- Tachi: Fudo -> Fudo, Blade: Shun -> Shun
    if after then return after end
    local words = {}
    for w in name:gmatch('[^%s]+') do words[#words + 1] = w end
    if #words >= 2 and ROMAN[words[#words]] then              -- Fire V, Thunder IV: kept, short
        local b = words[1]; return (#b > 5 and b:sub(1, 4) or b) .. ' ' .. words[#words]
    end
    if #words >= 2 then                                       -- Savage Blade -> SB, Chant du Cygne -> CdC
        local out = ''
        for _, w in ipairs(words) do
            local c = w:sub(1, 1)
            out = out .. ((#w <= 2 and w:lower() == w) and c or c:upper())
        end
        return out
    end
    return #name > 6 and name:sub(1, 4) or name               -- one word: as it is, or its first 4 letters
end
-- what an action is called, for the chunk it takes (melee has none)
local function act_name(act)
    if act.dup_name then return act.dup_name end
    local cat = act.category
    if cat == 3 then local r = res.weapon_skills[act.param]; return r and (r.en or r.english) end
    if cat == 4 then local r = res.spells[act.param]; return r and r.en end
    if cat == 2 then return 'Ranged Attack' end
    if cat == 6 or cat == 14 or cat == 15 then local r = res.job_abilities[act.param]; return r and (r.en or r.english) end
    if cat == 11 then local r = res.monster_abilities and res.monster_abilities[act.param]; return r and (r.en or r.english) end
    if cat == 13 then local r = res.job_abilities[act.param]; return r and (r.en or r.english) end
end
D.fxq = {}              -- character id -> marks waiting their turn behind the one showing
local FX_SHOW = 1.3
function D.set_fx(id, fx)
    local now = os.clock()
    local cur = D.fx[id]
    local function same(a) return a and a.status == fx.status and (a.off or false) == (fx.off or false)
        and math.abs(a.t - fx.t) < 1 end
    if same(cur) then return end
    for _, q in ipairs(D.fxq[id] or {}) do if same(q) then return end end
    if cur and math.max(now, cur.t) + FX_SHOW * 0.8 > fx.t and now - cur.t < FX_SHOW then
        local q = D.fxq[id] or {}                        -- still showing (or about to): this one goes next
        q[#q + 1] = fx
        D.fxq[id] = q
    else
        D.fx[id] = fx
    end
    if fx.mob then D.new_mob_fx = true end
end
function D.next_fx(now)                               -- from prerender: the next mark once one has had its turn
    for id, q in pairs(D.fxq) do
        local cur = D.fx[id]
        if not cur or now - cur.t >= FX_SHOW * 0.8 then
            local nx = table.remove(q, 1)
            if nx then
                if nx.t < now then nx.t = now end
                D.fx[id] = nx
                if nx.mob then D.new_mob_fx = true end
            end
            if #q == 0 then D.fxq[id] = nil end
        end
    end
end
-- what kind of hit it was, for "Match The Attack" (1.74): spells by their element (Blue Magic: its own azure one),
-- weapon skills by their weapon (slash, blunt, pierce) or element when they're magical, melee by the weapon (yours) or
-- claws and fists (monsters: impact), ranged: pierce. Also whether it was a critical hit or a Magic Burst.
local SKILL_FX = {[1] = 'blunt', [2] = 'pierce', [3] = 'slash', [4] = 'slash', [5] = 'slash', [6] = 'slash', [7] = 'slash',
    [8] = 'pierce', [9] = 'slash', [10] = 'slash', [11] = 'blunt', [12] = 'blunt', [25] = 'pierce', [26] = 'pierce'}
local ELEM_FX = {[0] = 'fire', [1] = 'ice', [2] = 'wind', [3] = 'earth', [4] = 'thunder', [5] = 'water', [6] = 'light', [7] = 'dark'}   -- (kinds)
D.ELEM_FX = ELEM_FX
-- (1.75) drains (the piece flows back to the caster), breath attacks, and the ultimate weapons' weapon skills
local DRAIN_SP = {['Digest'] = 'hp', ['Blood Saber'] = 'hp', ['Blood Drain'] = 'hp', ['MP Drainkiss'] = 'mp', ['Osmosis'] = 'hp',
    ['Magic Hammer'] = 'mp', ['Atra. Libations'] = 'hp', ['Death Touch'] = 'hp', ['Retinal Glare'] = nil}
-- (1.92.38) Sudden Lunge was in this list, but it doesn't drain (damage and Stun): it plays its Blue Magic effect like the others
local ULTIMATE_WS = {}
for _, n in ipairs({'Knights of Round', 'Scourge', 'Onslaught', 'Metatron Torment', 'Catastrophe', 'Geirskogul', 'Blade: Metsu',
    'Tachi: Kaiten', 'Randgrith', 'Gate of Tartarus', 'Namas Arrow', 'Coronach', 'Mercy Stroke', 'Final Heaven', 'Death Blossom',
    'Expiacion', 'Mandalic Stab', 'Atonement', 'Mordant Rime', 'Insurgency', 'Drakesbane', 'Blade: Kamu', 'Tachi: Rana',
    'Mystic Boon', 'Vidohunir', 'Garland of Bliss', 'Omniscience', 'Trueflight', 'Leaden Salute', 'Victory Smite', 'Rudra\'s Storm',
    'Chant du Cygne', 'Torcleaver', 'Ukko\'s Fury', 'Cloudsplitter', 'Quietus', 'Camlann\'s Torment', 'Blade: Hi', 'Tachi: Fudo',
    'Dagan', 'Myrkr', 'Jishnu\'s Radiance', 'Wildfire', 'Shijin Spiral', 'Exenterator', 'Requiescat', 'Resolution', 'Upheaval',
    'Entropy', 'Stardiver', 'Blade: Shun', 'Tachi: Shoha', 'Realmrazer', 'Shattersoul', 'Apex Arrow', 'Last Stand', 'Dimidiation',
    'Ruinator'}) do ULTIMATE_WS[n] = true end
local BREATH_EL = {{'flame', 0}, {'heat', 0}, {'fire', 0}, {'frost', 1}, {'ice', 1}, {'wind', 2}, {'cyclone', 2}, {'sand', 3}, {'earth', 3},
    {'thunder', 4}, {'lightning', 4}, {'water', 5}, {'aqua', 5}, {'radiant', 6}, {'light', 6}, {'dark', 7}, {'poison', 7}, {'bad', 7}}
local function breath_of(name)
    local low = (name or ''):lower()
    if not low:find('breath') then return nil end
    for _, e in ipairs(BREATH_EL) do if low:find(e[1], 1, true) then return e[2] end end
    return 0
end
local MAGIC_WS = {['Red Lotus Blade'] = 0, ['Burning Blade'] = 0, ['Seraph Blade'] = 6, ['Shining Blade'] = 6, ['Sanguine Blade'] = 7,
    ['Uriel Blade'] = 6, ['Aeolian Edge'] = 2, ['Cyclone'] = 2, ['Gust Slash'] = 2, ['Energy Steal'] = 7, ['Energy Drain'] = 7,
    ['Frostbite'] = 1, ['Freezebite'] = 1, ['Herculean Slash'] = 1, ['Cloudsplitter'] = 4, ['Primal Rend'] = 6, ['Earth Crusher'] = 3,
    ['Rock Crusher'] = 3, ['Starburst'] = 6, ['Sunburst'] = 6, ['Cataclysm'] = 7, ['Vidohunir'] = 7, ['Garland of Bliss'] = 6,
    ['Omniscience'] = 7, ['Leaden Salute'] = 7, ['Wildfire'] = 0, ['Hot Shot'] = 0, ['Trueflight'] = 6, ['Flash Nova'] = 6,
    ['Seraph Strike'] = 6, ['Shining Strike'] = 6, ['Infernal Scythe'] = 7, ['Shadow of Death'] = 7, ['Dark Harvest'] = 7,
    ['Thunder Thrust'] = 4, ['Raiden Thrust'] = 4, ['Tachi: Jinpu'] = 2, ['Tachi: Koki'] = 6, ['Tachi: Goten'] = 4, ['Tachi: Kagero'] = 0,
    ['Blade: Ei'] = 7, ['Blade: Yu'] = 5, ['Blade: Chi'] = 3, ['Blade: Teki'] = 5, ['Blade: To'] = 1, ['Spirit Taker'] = 7,
    ['Flaming Arrow'] = 0, ['Myrkr'] = 7, ['Atonement'] = 6, ['Aeolian Edge'] = 2}
local PIERCE_JA = {['Jump'] = true, ['High Jump'] = true, ['Spirit Jump'] = true, ['Soul Jump'] = true, ['Eagle Eye Shot'] = true}
local CRIT_MSG = {[67] = true, [353] = true}
local MB_MSG = {[252] = true, [265] = true}
function D.my_weapon_fx()
    local now = os.clock()
    if D.wk and now - (D.wk_t or 0) < 5 then return D.wk end
    D.wk_t = now
    -- (1.92.35) the weapon's kind is only looked up again when the main hand really changed
    local eq = windower.ffxi.get_items('equipment')
    if not eq then return D.wk or 'slash' end
    local key = (eq.main_bag or 0) * 1000 + (eq.main or 0)
    if D.wk and key == D.wk_key then return D.wk end
    D.wk_key, D.wk = key, 'slash'
    if (eq.main or 0) > 0 then
        local it = windower.ffxi.get_items(eq.main_bag, eq.main)
        local r = it and res.items[it.id]
        if r and r.skill then D.wk = SKILL_FX[r.skill] or 'slash' end
    else D.wk = 'blunt' end                             -- no weapon: fists
    return D.wk
end
-- (1.77) the picture animation that fits a hit (Animated effects): sp_<element> or sp_<element>_big for spells by tier,
-- meteor, comet, and the skillchains by name (the level 1 ones play their element's spell)
do
local ELN = {[0] = 'fire', [1] = 'ice', [2] = 'wind', [3] = 'earth', [4] = 'thunder', [5] = 'water', [6] = 'light', [7] = 'dark'}
D.ELN = ELN
local ANCIENT = {Flare = true, Freeze = true, Tornado = true, Quake = true, Burst = true, Flood = true, Holy = true}
local function spell_an(sp)
    local en = sp.en or ''
    if en == 'Meteor' then return 'meteor' end
    if en:find('^Comet') then return 'comet' end
    local el = ELN[sp.element]
    if not el then return nil end
    local base = en:gsub(' [IVX]+$', '')
    local tier = en:match(' ([IVX]+)$')
    local big = ANCIENT[base] or base:find('ga$') or base:find('ja$') or tier == 'IV' or tier == 'V' or tier == 'VI'
        or (base:find('ga$') == nil and en:find('ga ') ~= nil)
    return 'sp_' .. el .. (big and '_big' or '')
end
D.spell_an = spell_an
local SC_AN = {'light', 'darkness', 'gravitation', 'fragmentation', 'distortion', 'fusion', 'sp_dark', 'sp_fire', 'sp_ice',
    'sp_water', 'sp_light', 'sp_earth', 'sp_wind', 'sp_thunder', 'light', 'darkness'}     -- add_effect_animation 1-16 (libs/actions.lua)
D.SC_AN = SC_AN
-- (1.92.10) the skillchain itself, by the same number: its own effect from the game files (fx/spl, "Skillchain: Fusion")
D.SC_NAME = {'Light', 'Darkness', 'Gravitation', 'Fragmentation', 'Distortion', 'Fusion', 'Compression', 'Liquefaction', 'Induration',
    'Reverberation', 'Transfixion', 'Scission', 'Detonation', 'Impaction', 'Light', 'Darkness'}
function D.hit_fx(act, a)
    local f, crit, mb, el, mp = D.hit_fx0(act, a)
    local an, bm, sn
    local cat, prm = act.category, act.param
    if cat == 4 and f ~= 'blue' then local sp = res.spells[prm]; sn = sp and sp.en end      -- (1.92) the spell itself: its own effect
    if f == 'blue' then                                 -- (1.79) Blue Magic: its own Azure animation, and the spell (AzureBook's clip)
        an = 'azure'
        local sp = res.spells[prm]; bm = sp and sp.en
    elseif f == 'breath' then an = el and ELN[el] and ('sp_' .. ELN[el])
    elseif cat == 4 and f and f ~= 'drain' then local sp = res.spells[prm]; an = sp and spell_an(sp)
    elseif el and ELN[el] and f ~= 'ultimate' then an = 'sp_' .. ELN[el] end
    return f, crit, mb, el, mp, an, bm, sn
end
end
function D.hit_fx0(act, a)
    local cat, prm = act.category, act.param
    local crit, mb = CRIT_MSG[a.message] or nil, MB_MSG[a.message] or nil
    if cat == 4 then                                    -- magic
        local sp = res.spells[prm]
        if not sp then return nil end
        if sp.en == 'Meteor' then return 'fire', crit, mb, 0 end
        local dk = DRAIN_SP[sp.en] or (sp.en:find('^Drain') and 'hp') or (sp.en:find('^Aspir') and 'mp')
        if dk then return 'drain', crit, mb, sp.element, dk == 'mp' end
        if sp.type == 'BlueMagic' then return 'blue', crit, mb, sp.element end      -- (1.92.5) breaths too (Bad Breath): the monster's own move
        local be = breath_of(sp.en)
        if be then return 'breath', crit, mb, be end
        return ELEM_FX[sp.element] or 'blunt', crit, mb, sp.element
    elseif cat == 3 then                                -- weapon skill
        local ws = res.weapon_skills[prm]
        if not ws then return 'slash', crit end
        if ULTIMATE_WS[ws.en] then return 'ultimate', crit, nil, MAGIC_WS[ws.en] end
        local el = MAGIC_WS[ws.en]
        if el then return ELEM_FX[el], crit, mb, el end
        return SKILL_FX[ws.skill] or 'slash', crit
    elseif cat == 1 then                                -- melee
        local me = windower.ffxi.get_player()
        if me and act.actor_id == me.id then return D.my_weapon_fx(), crit end
        if D.is_enemy(act.actor_id) then return 'blunt', crit end
        return 'slash', crit
    elseif cat == 2 then return 'pierce', crit         -- ranged
    elseif cat == 6 or cat == 13 or cat == 14 or cat == 15 then     -- job abilities, pets' abilities (Blood Pacts...)
        local ja = res.job_abilities[prm]
        if ja and PIERCE_JA[ja.en] then return 'pierce', crit end
        if ja and ja.element and ELEM_FX[ja.element] and (ja.type == 'CorsairShot' or cat == 13) then return ELEM_FX[ja.element], crit, mb, ja.element end
        return 'blunt', crit
    elseif cat == 11 then                               -- a monster's move: a breath, or a blow
        local be = breath_of(ability_name(11, prm))
        if be then return 'breath', crit, nil, be end
        return 'blunt', crit
    end
    return nil
end
-- (1.78) moments: what happened to a target besides HP, kept a moment for its bars to show (G.marks_draw)
D.marks = {}
D.GUARD_MSG = {[70] = 'Parry', [33] = 'Counter', [536] = 'Counter'}
function D.add_mark(id, m)
    if D.away then return end                            -- (a window you're not in)
    local l = D.marks[id] or {}
    l[#l + 1] = m
    while #l > 4 do table.remove(l, 1) end
    D.marks[id] = l
end
-- (1.89) "... has no effect on <target>." / "No effect on <target>." (Windower's action messages; rolls and pets left out)
D.NO_EFFECT = {[75] = true, [156] = true, [189] = true, [248] = true, [283] = true, [323] = true, [355] = true, [408] = true, [423] = true, [659] = true}
function D.moment_from(act, t, a, now)
    local mo = st and st.moments
    if type(mo) ~= 'table' then return end
    local msg, id = a.message, t.id
    if D.NO_EFFECT[msg] then                            -- (1.89) "No effect on <target>": spells, abilities, weapon skills, items...
        if mo.noeffect ~= false then D.add_mark(id, {k = 'noeffect', t = now}) end
    elseif MISS[msg] and act.category ~= 1 and act.category ~= 2 and D.friendly(id) and D.friendly(act.actor_id) then      -- Random Deal with nothing to reset says it missed: nobody misses their own party
        if mo.noeffect ~= false then D.add_mark(id, {k = 'noeffect', t = now}) end
    elseif MISS[msg] then
        if mo.miss ~= false then D.add_mark(id, {k = 'miss', w = (msg == 282 or msg == 324) and 'Evade' or 'Miss', t = now}) end
    elseif RESIST[msg] then
        if mo.resist ~= false then D.add_mark(id, {k = 'resist', w = 'Resist', t = now}) end
    elseif D.GUARD_MSG[msg] then
        if mo.guard ~= false then D.add_mark(id, {k = 'guard', w = D.GUARD_MSG[msg], t = now}) end
    elseif DMG[msg] then
        -- a shield block: the hit's reaction has the block bit (4)
        if mo.guard ~= false and act.category == 1 and a.reaction and math.floor(a.reaction / 4) % 2 == 1 then
            D.add_mark(id, {k = 'guard', w = 'Block', t = now})
        end
        if mo.shield ~= false then
            local mb = D.mobs[id]
            local ss = has_buff(id, 37) or (mb and mb[37])
            local ph = has_buff(id, 116) or (mb and mb[116])
            if ss or ph then D.add_mark(id, {k = 'shield', ss = ss and true or nil, t = now}) end
        end
    elseif HEAL[msg] then
        if mo.cure ~= false and act.category == 4 then
            local sp = res.spells[act.param]
            D.add_mark(id, {k = 'cure', clip = sp and D.spell_clip(sp.en), t = now})          -- (1.92) the cure's own effect first
        end
    elseif (LANDED[msg] or DEBUFF_MSG[msg]) and a.param and a.param > 0 and a.param < 1024 then
        local sp = act.category == 4 and res.spells[act.param]
        if D.is_enemy(id) and DEBUFF[a.param] then
            -- (1.90) the spell's own element animation plays first, then the icon stamps down
            local an = sp and sp.element and D.ELN[sp.element] and ('sp_' .. D.ELN[sp.element]) or nil
            if mo.stamp ~= false then D.add_mark(id, {k = 'stamp', icon = R.icon(a.param, true), an = an, clip = sp and D.enf_clip(sp.en), t = now}) end
        elseif sp and sp.type == 'BardSong' then
            if mo.song ~= false then D.add_mark(id, {k = 'song', clip = D.spell_clip(sp.en), t = now}) end
        elseif sp and not D.is_enemy(id) then           -- (1.92.3) a buff spell on you, a party member or a trust: its own effect, then a soft glow
            if mo.buff ~= false then D.add_mark(id, {k = 'buff', clip = D.spell_clip(sp.en), t = now}) end
        end
    end
    -- (1.92.3) a spell that hit: noted, so a bar whose HP doesn't visibly move (a big monster, a small hit) still plays the spell's effect
    if DMG[msg] and act.category == 4 then D.spell_hit[id] = now end
    -- (1.92.3) a debuff given as an added effect (Blue Magic's Stun, Sudden Lunge...): its icon stamps on too
    if a.has_add_effect and mo.stamp ~= false and not not_debuff_msg(a.add_effect_message) and D.is_enemy(id) then
        local ap = a.add_effect_param
        if ap and ap > 0 and ap < 1024 and DEBUFF[ap] then D.add_mark(id, {k = 'stamp', icon = R.icon(ap, true), t = now + 0.3}) end
    end
end
D.spell_hit = {}
-- (1.92.3) the bar of one a spell hit, whose HP didn't visibly move: a piece with no width at the HP's end, so the effect plays there
function D.spell_hit_check(hs, id, cur, now)
    local sh = D.spell_hit[id]
    if not sh or hs.sh_seen == sh then return end
    if hs.drop and hs.drop.t0 >= sh - 0.3 then hs.sh_seen = sh; return end     -- the HP moved: that piece plays it
    if now - sh < 0.7 then return end                                           -- (the HP can come a moment after the hit)
    hs.sh_seen = sh
    if now - sh < 2 then hs.drop = {from = cur, to = cur, t0 = now} end
end
function D.blu_mode()                                  -- (1.92.15) off | target | caster (the old switch on: on who it lands on)
    local mo = type(st.moments) == 'table' and st.moments or {}
    return mo.blu_mode or (mo.blu_caster and 'target' or 'off')
end
function D.note_hits(act)
    local src = act_name(act)
    local now = os.clock()
    -- Blue Magic moves on the bars over heads (Moments tab), (1.92.15) two ways:
    --   'target': on whoever it lands on (Sudden Lunge: the monster's bar; Cocoon, or a party member's spell on you: yours)
    --   'caster' (1.92.6): on the caster's bar, you or a party member, whoever it was cast on
    local bmode = D.blu_mode()
    if act.category == 4 and bmode ~= 'off' and D.clip_of then
        local sp = res.spells[act.param]
        local c = sp and sp.type == 'BlueMagic' and D.clip_of(sp.en)
        if c then
            local mk = function(id) D.add_mark(id, {k = 'bluecast', clip = {key = c.key, frames = c.frames, style = 'clip'}, over_only = true, t = now}) end
            if bmode == 'caster' then
                local fr = D.friendly(act.actor_id)
                if fr == 'me' or fr == 'party' then mk(act.actor_id) end
            else
                local seen = {}
                for _, tg in ipairs(act.targets or {}) do
                    if tg.id and not seen[tg.id] then seen[tg.id] = true; mk(tg.id) end
                end
            end
        end
    end
    local wait = FX_WAIT[act.category] or 0.5
    for _, t in ipairs(act.targets or {}) do
        for _, a in ipairs(t.actions or {}) do
            local status_msg = (LANDED[a.message] or DEBUFF_MSG[a.message]) and a.param and a.param > 0
                and a.param < 1024 and res.buffs[a.param]
            local rs = roll_status(act, a)
            if rs then                                  -- a roll: its effect (or Bust) over whoever got it
                local bad = rs == 309
                D.set_fx(t.id, {status = rs, t = now + (bad and 0 or wait), bad = bad})
                status_msg = false
            end
            if status_msg and (t.id < 0x01000000 or D.friendly(t.id) == 'party') then     -- a player or a trust
                local bad = DEBUFF[a.param] or false
                D.set_fx(t.id, {status = a.param, t = now + (bad and 0 or wait), bad = bad})
            elseif status_msg and D.is_enemy(t.id) then                                   -- a mob: over its name
                local mb = windower.ffxi.get_mob_by_id(t.id)
                if mb and mb.index then
                    local bad = DEBUFF[a.param] or false
                    D.set_fx(t.id, {status = a.param, t = now + (bad and 0 or wait), bad = bad, mob = true,
                        index = mb.index, size = mb.model_size, name = mb.name})
                    D.new_mob_fx = true                     -- look for its head straight away
                end
            end
            -- asleep (Sleep, or Lullaby's) or petrified and hit for damage: it ends, before whatever the hit gave it
            if DMG[a.message] and (a.param or 0) > 0 and D.is_enemy(t.id) then
                D.mob_hit = D.mob_hit or {}
                if not D.mob_hit[t.id] then D.new_mob_fx = true end      -- a new one: look for its head straight away
                D.mob_hit[t.id] = now
                D.hp_was = D.hp_was or {}          -- its HP as the hit lands: a bar that only shows now (the first hit) still breaks off its chunk
                local hm = windower.ffxi.get_mob_by_id(t.id)
                if hm and hm.hpp and not (D.hp_was[t.id] and now - D.hp_was[t.id].t < 1) then D.hp_was[t.id] = {hpp = hm.hpp, t = now} end
                local mb = D.mobs[t.id]
                for _, slp in ipairs({2, 19, 7}) do
                    local e = mb and mb[slp]
                    if e and e.start and now - e.start > 0.5 then
                        mb[slp] = nil
                        D.fx_off(t.id, slp)
                    end
                end
            end
            local g = D._gave and D._gave[t.id]
            if g then
                local mb = windower.ffxi.get_mob_by_id(t.id)
                if mb and mb.index then
                    D.set_fx(t.id, {status = g, t = now, bad = true, mob = true, index = mb.index, size = mb.model_size, name = mb.name})
                    D.new_mob_fx = true
                end
            end
            local n, heal = nil, false
            if DMG[a.message] then n = a.param elseif HEAL[a.message] then n, heal = a.param, true end
            if n and n > 0 then
                local l = D.hits[t.id] or {}
                local fx, crit, mb, el, mp, an, bm
                local sn
                if not heal then fx, crit, mb, el, mp, an, bm, sn = D.hit_fx(act, a) end
                l[#l + 1] = {t = now, n = n, heal = heal, src = src, fx = fx, crit = crit, mb = mb, el = el, mp = mp, an = an, bm = bm, sn = sn}
                while l[1] and now - l[1].t > 5 do table.remove(l, 1) end
                D.hits[t.id] = l
            end
            if D.ground then D.ground.hit(t.id, act, a) end
            if a.has_add_effect and sc_msg(a.add_effect_message) and D.ground then D.ground.skillchain(t.id, D.SC_NAME[a.add_effect_animation or 0]) end
            if a.has_add_effect and sc_msg(a.add_effect_message) and (a.add_effect_param or 0) > 0 then
                local l = D.hits[t.id] or {}
                l[#l + 1] = {t = now, n = a.add_effect_param, heal = false, src = 'Skillchain', fx = 'skillchain',
                    an = D.SC_AN[a.add_effect_animation or 0] or 'light',
                    sn = D.SC_NAME[a.add_effect_animation or 0] and ('Skillchain: ' .. D.SC_NAME[a.add_effect_animation])}
                D.hits[t.id] = l
            end
            D.moment_from(act, t, a, now)
        end
    end
end
function D.pet_debuffs(act)
    local am = windower.ffxi.get_mob_by_id(act.actor_id)
    if not am or am.spawn_type ~= 16 or not D.is_pet then return end
    local cat, name, own = act.category, nil, nil
    if cat == 11 then name = ability_name(11, act.param)
    elseif cat == 4 then local sp = res.spells[act.param]; name, own = sp and sp.en, sp and sp.status
    elseif cat == 1 then name = 'Attack'
    else return end
    if not name then return end
    for _, t in ipairs(act.targets or {}) do
        local tm = windower.ffxi.get_mob_by_id(t.id)
        if D.is_pet(tm) then
            for _, a in ipairs(t.actions or {}) do
                local status = landed(a, own)
                if status then
                    D.put_debuff(t.id, status, {base = name, fallback = MOB_FX_DUR[status] or 60}, 'mob')
                    D.set_fx(t.id, {status = status, t = os.clock(), bad = true})
                end
            end
        end
    end
end
function D.hits_near(id, t0, heal)                -- what it took around the moment its HP bar moved
    local sum, big, src = 0, 0, nil                 -- and what did the most of it (its name, if it has one)
    for _, h in ipairs(D.hits[id] or {}) do
        if h.heal == heal and h.t >= t0 - 1.2 and h.t <= t0 + 0.4 then
            sum = sum + h.n
            if h.n > big then big, src = h.n, h.src end
        end
    end
    return sum, src
end
-- buffs your side puts on pets (Haste, a Blood Pact: Ward, Warcry from Crimson Howl...): kept with their debuffs, learned the same way
local BUFF_MSG = {[230] = true, [266] = true, [319] = true, [320] = true, [186] = true, [194] = true, [205] = true, [375] = true}
function D.pet_buffs(act)
    if not D.is_pet or not D.friendly(act.actor_id) then return end
    local cat, name, fallback = act.category, nil, nil
    if cat == 4 then local sp = res.spells[act.param]; name, fallback = sp and sp.en, sp and sp.duration
    elseif cat == 6 or cat == 13 or cat == 14 or cat == 15 then local r = res.job_abilities[act.param]; name, fallback = r and (r.en or r.english), r and r.duration
    elseif cat == 5 then local r = res.items[act.param]; name = r and r.en
    elseif cat == 3 then local r = res.weapon_skills[act.param]; name = r and (r.en or r.english)
    else return end
    if not name then return end
    local kind = D.friendly(act.actor_id)
    for _, t in ipairs(act.targets or {}) do
        local tm = windower.ffxi.get_mob_by_id(t.id)
        if D.is_pet(tm) then
            for _, a in ipairs(t.actions or {}) do
                local b = a.param
                if BUFF_MSG[a.message] and b and b > 0 and b < 1024 and not DEBUFF[b] and res.buffs[b] then
                    D.put_debuff(t.id, b, {base = name, fallback = (fallback and fallback > 0) and fallback or 180}, kind)
                    D.mobs[t.id][b].buff = true
                    D.set_fx(t.id, {status = b, t = os.clock() + 0.6, bad = false})
                end
            end
        end
    end
end
-- the buffs monsters give themselves (or each other): the game says which when a spell or most moves land, and mobbuffs.txt has how long each
-- move's lasts, with the ones the game says nothing about (Mighty Strikes, Perfect Dodge). Only read as words, never run
D.MOB_GAIN = {[186] = true, [194] = true, [205] = true, [230] = true, [266] = true, [280] = true, [319] = true}
D.TAKEN = {[159] = true, [168] = true, [321] = true, [322] = true, [341] = true, [342] = true, [343] = true, [344] = true, [378] = true}
function D.mob_moves()
    if D.mbt then return D.mbt end
    D.mbt = {}
    local f = io.open(windower.addon_path .. 'mobbuffs.txt', 'r')
    if not f then return D.mbt end
    for l in f:lines() do
        local name, list = l:match('^([^#|][^|]*)|([%d:;*]+)')
        if name then
            local m = {}
            for s, t, silent in list:gmatch('(%d+):(%d+)(%*?)') do m[tonumber(s)] = {t = tonumber(t) > 0 and tonumber(t) or nil, silent = silent == '*'} end
            D.mbt[name:lower()] = m
        end
    end
    f:close()
    return D.mbt
end
function D.usual(b)
    local l = {}
    for _, m in pairs(D.mob_moves()) do if m[b] and m[b].t then l[#l + 1] = m[b].t end end
    table.sort(l)
    return l[math.floor((#l + 1) / 2)] or 180
end
-- The game never says when a monster's own buff wears off, but hits do: spikes answer every blow that lands, so blows with no answer mean
-- they're gone (and an answer from one nobody saw go up means it has them); damage getting through means no Stoneskin, shadows, Invincible ...
D.SPIKES = {[1] = 34, [2] = 35, [3] = 173, [5] = 38}
D.on_us = {}                                             -- monsters that did something to one of us: when, last
function D.mob_proof(act)
    local cat, now = act.category, os.clock()
    local who = D.friendly(act.actor_id)
    if not who then
        local t1 = act.targets and act.targets[1]
        local on = t1 and t1.id ~= act.actor_id and D.friendly(t1.id)
        if on == 'me' or on == 'party' then D.on_us[act.actor_id] = now end
        return
    end
    if cat ~= 1 and cat ~= 3 and cat ~= 4 then return end
    for _, t in ipairs(act.targets or {}) do
        local enemy
        for _, a in ipairs(t.actions or {}) do
            local mb = D.mobs[t.id]
            local spike = cat == 1 and a.has_spike_effect and D.SPIKES[a.spike_effect_animation] or nil
            if (mb or spike) and enemy == nil then enemy = D.is_enemy(t.id) end
            if enemy and spike then
                for _, s in pairs(D.SPIKES) do if s ~= spike and mb and mb[s] and mb[s].buff then mb[s] = nil end end
                local e = mb and mb[spike]
                if not e then
                    local r = res.buffs[spike]
                    D.put_debuff(t.id, spike, {base = r and (r.en or r.english) or 'Spikes'}, 'mob')
                    e = D.mobs[t.id][spike]
                    e.buff, e.mob_own, e.found = true, true, true         -- (went up before you saw it: no telling for how long)
                end
                e.seen, e.miss = now, 0
            elseif enemy and mb and DMG[a.message] and (a.param or 0) > 0 then
                local function gone(s, after)
                    local e = mb[s]
                    if not e or not e.buff or now - (e.start or 0) < 1.5 then return end
                    e.miss = (e.miss or 0) + 1
                    if e.miss < (after or 1) then return end
                    if e.seen and now - e.seen < 6 and not e.found then      -- (still there moments ago: that's how long it really lasts)
                        local m = windower.ffxi.get_mob_by_id(t.id)
                        learn(e.base or e.name, e.start, now, e.total, m and m.name)
                    end
                    mb[s] = nil
                    D.fx_off(t.id, s)
                end
                gone(37)                                 -- Stoneskin
                if cat == 1 then
                    if not a.has_spike_effect then for _, s in pairs(D.SPIKES) do gone(s, 2) end end
                    gone(49); gone(50); gone(66); gone(150); gone(36, 2)          -- Perfect Dodge, Invincible, shadows, Physical Shield; Blink lets some through
                elseif cat == 4 then gone(152) end       -- Magic Shield
            end
        end
    end
end
function D.mbuff_past(e, now)                            -- its time is up: nil, or how it shows meanwhile ('dim' or 'stay'), or 'gone'
    if not e.buff then return nil end
    if e.seen and now - e.seen < 20 then return nil end  -- (a hit has just shown it's there)
    local over = e.end_c and now - e.end_c or now - (e.seen or e.start or now) - 180
    if over <= 0 then return nil end
    local how = st.over.mbuff_end or 'dim'
    return how == 'off' and 'gone' or how == 'dim' and (over > 30 and 'gone' or 'dim') or over > 600 and 'gone' or 'stay'
end
function D.mbuff_on(id) return not (type(st.over.no_mbuff) == 'table' and st.over.no_mbuff[id]) end
function D.mob_buff(act)
    local now = os.clock()
    for _, t in ipairs(act.targets or {}) do             -- dispelled (or erased): off it at once
        local mb = D.mobs[t.id]
        if mb and D.is_enemy(t.id) then
            for _, a in ipairs(t.actions or {}) do
                if D.TAKEN[a.message] and a.param then mb[a.param] = nil end
                if a.has_add_effect and D.TAKEN[a.add_effect_message] and a.add_effect_param then mb[a.add_effect_param] = nil end
                if a.message == 231 or a.message == 401 then       -- "2 of its effects disappear": known which only when that's all of them
                    local n = 0
                    for _, e in pairs(mb) do if e.buff then n = n + 1 end end
                    if (a.param or 0) >= n then for eff, e in pairs(mb) do if e.buff then mb[eff] = nil end end end
                end
            end
        end
    end
    if not D.is_enemy(act.actor_id) then return end
    local cat, name, secs = act.category, nil, nil
    if cat == 4 then local sp = res.spells[act.param]; name, secs = sp and sp.en, sp and sp.duration
    elseif cat == 3 or cat == 6 or cat == 11 or cat == 13 or cat == 14 or cat == 15 then name = ability_name(cat, act.param) or 'Move ' .. tostring(act.param) end      -- (a move Windower has no name for yet)
    if not name then return end
    local move = cat ~= 4 and D.mob_moves()[name:lower()] or {}
    local function give(id, b, d)
        local r = res.buffs[b]
        if not r then return end
        d = d or D.usual(b)                              -- (not known: as long as it lasts from most moves)
        D.put_debuff(id, b, {base = name .. ': ' .. (r.en or r.english or b), name = name, fallback = d}, 'mob')
        D.mobs[id][b].buff, D.mobs[id][b].mob_own = true, true
    end
    local none = false                                   -- ("no effect": it had it already)
    for _, t in ipairs(act.targets or {}) do
        for _, a in ipairs(t.actions or {}) do
            local b = a.param
            if a.message == 189 then none = true end
            if D.MOB_GAIN[a.message] and b and b > 0 and b < 1024 and not DEBUFF[b] and D.is_enemy(t.id) then
                give(t.id, b, move[b] and move[b].t or secs and secs > 0 and secs or nil)
            end
        end
    end
    for b, q in pairs(none and {} or move) do if q.silent then give(act.actor_id, b, q.t) end end
end
-- moves that can kill outright (Death, Odin's Zantetsuken, Diabolos' Pavor Nocturnus on a sleeping one): when the monster
-- dies right after one, a skull pops up over it
local INSTANT_DEATH = {['Death'] = true, ['Zantetsuken'] = true, ['Pavor Nocturnus'] = true}
D.death_try = {}
-- A Corsair's Light Shot on a monster with Dia makes its Defense Down stronger (+2.73%) and its damage +1, once (BG-Wiki), even when the
-- shot itself misses. The game keeps calling it Dia, so Libra marks it: Dia's icon with a gold card on it
function D.light_shot(act)
    if act.category ~= 6 and act.category ~= 14 then return end
    if ability_name(act.category, act.param) ~= 'Light Shot' or not D.friendly(act.actor_id) then return end
    for _, t in ipairs(act.targets or {}) do
        local e = D.mobs[t.id] and D.mobs[t.id][134]
        if type(e) == 'table' then e.shot = true end
    end
end
-- some abilities finish the way weapon skills do (Jump and High Jump, Shield Bash, Chi Blast ...), under their own numbers: Jump is ability 66, and
-- weapon skill 66 is Gale Axe. What the game says with it tells which. With nothing said of either (a shadow took it): it's a weapon skill if they readied it
D.SAYS_JA, D.SAYS_WS, D.readied = {}, {}, {}
for n in ('100 102 108 110 115 116 117 118 119 120 121 122 123 125 126 127 129 131 133 134 136 137 138 139 140 141 143 144 146 148 150 153 156 158 306 317 318 319 320 321 322 323 324 326 364 379 414 417 420 421 422 424 425 426 427 435 437 439 441 443 444 451 452 453 519 520 521 522 525 526 527 528 529 532 560 585 591 593 594 595 596 597 598 599 602 608 644 645 646 647 657 658 663 664 667 668 670 671 672 674 730 734 736 737 738 743 746 798 799 802 803 804'):gmatch('%d+') do D.SAYS_JA[tonumber(n)] = true end
for n in ('43 45 101 103 109 135 142 159 185 186 187 188 189 193 194 197 221 224 225 226 231 238 242 243 360 362 369 370 402 405 406 409 416 418 539 590 607 675 716 747 748 750 752 754 755 762 763 764 778 779 780 805 1023'):gmatch('%d+') do D.SAYS_WS[tonumber(n)] = true end
D.JUMPS = {[66] = true, [67] = true, [68] = true, [260] = true, [293] = true}
function D.true_cat(act)
    local cat = act.category
    if cat == 7 then
        local a = act.targets and act.targets[1] and act.targets[1].actions and act.targets[1].actions[1]
        D.readied[act.actor_id] = act.param == 24931 and a and {a.param, os.clock()} or nil
    end
    if cat ~= 3 or act.param == 28787 then return cat end
    for _, t in ipairs(act.targets or {}) do for _, a in ipairs(t.actions or {}) do
        if D.SAYS_JA[a.message or 0] then return 6 elseif D.SAYS_WS[a.message or 0] then return 3 end
    end end
    local r = D.readied[act.actor_id]
    if r and r[1] == act.param and os.clock() - r[2] < 10 then return 3 end
    return (D.JUMPS[act.param] or not res.weapon_skills[act.param]) and 6 or 3
end
function D.on_action(act)
    if act then act.category = D.true_cat(act) end
    if not act or not D.me_id then return end
    if act.category == 4 or act.category == 13 or act.category == 11 then
        local nm = act.category == 4 and res.spells[act.param] and res.spells[act.param].en
            or (res.job_abilities[act.param] or {}).en
        if act.category == 11 and not nm then nm = ability_name(11, act.param) end
        if nm and INSTANT_DEATH[nm] then
            for _, t in ipairs(act.targets or {}) do D.death_try[t.id] = os.clock() end
        end
    end
    if D.debug then
        local tg = windower.ffxi.get_mob_by_target('t')
        if act.actor_id == D.me_id or (tg and act.actor_id == tg.id) or D.friendly(act.actor_id) == 'me' then     -- (your pet too)
            for _, t in ipairs(act.targets or {}) do
                for _, a in ipairs(t.actions or {}) do
                    windower.add_to_chat(207, ('[Libra debug] cat %d id %d -> %s: msg %s param %s | add %s msg %s param %s'):format(
                        act.category, act.param or 0, tostring(t.id), tostring(a.message), tostring(a.param),
                        tostring(a.has_add_effect), tostring(a.add_effect_message), tostring(a.add_effect_param)))
                end
            end
        end
    end
    D.pet_debuffs(act)                           -- (these were inside the debug lines: pets' effects only came with //libra debug on)
    D.pet_buffs(act)
    D.mob_proof(act)
    D.mob_buff(act)
    D.light_shot(act)
    D._gave_list, D._gave = D.debuffs_of(act)
    if D.aggro then D.aggro.on_action(act) end
    D.track_action(act)
    D.buff_landed(act)
    D.note_hits(act)
    for _, g in ipairs(D._gave_list) do D.put_debuff(g.tid, g.status, g.src, g.kind) end
end
-- the debuffs a friendly action gave the mobs it hit: from the game's "is afflicted" messages, an added
-- effect, a step's daze, or (blue magic whose added effect the game doesn't report) the debuff it usually
-- gives when its damage lands. Worked out once per action, before the result line and the - over heads.
function D.debuffs_of(act)
    local list, map = {}, {}
    local function give(tid, status, src, kind)
        list[#list + 1] = {tid = tid, status = status, src = src, kind = kind}
        if not map[tid] then map[tid] = status end
    end
    local kind = D.friendly(act.actor_id)
    local cat = act.category
    if not kind then return list, map end
    if cat == 3 or cat == 6 or cat == 11 or cat == 13 or cat == 14 or cat == 15 then
        local name = ability_name(cat, act.param)
        for _, t in ipairs(act.targets or {}) do
            if D.is_enemy(t.id) then
                for _, a in ipairs(t.actions or {}) do
                    if cat == 14 and DAZE[a.message] and a.param and a.param >= 1 then
                        local base = DAZE[a.message]
                        local lvl = math.min(a.param, 10)
                        local status = base + math.min(lvl, 5) - 1
                        local r = res.buffs[base]
                        local fam = r and U.nice((r.en or r.english):gsub('%s*%d+$', '')) or 'Daze'
                        give(t.id, status, {base = fam, name = fam .. ' ' .. lvl, fallback = 60, family = base}, kind)
                    else
                        local status = landed(a)
                        local hit = a.message == 317 or a.message == 379 or a.message == 110 or a.message == 522
                        if not status and hit and cat == 13 and name and PET_ADD[name] then status = PET_ADD[name] end
                        if status and name then
                            give(t.id, status, {base = name, fallback = ABIL_DUR[name] or PET_DUR[name] or 60}, kind)
                        end
                    end
                end
            end
        end
    elseif cat == 4 then
        local sp = res.spells[act.param]
        if not sp then return list, map end
        local fallback = sp.duration
        if sp.type == 'BlueMagic' then fallback = BLU_DUR[sp.en] or sp.duration or 60 end
        for _, t in ipairs(act.targets or {}) do
            if D.is_enemy(t.id) then
                for _, a in ipairs(t.actions or {}) do
                    local m = a.message
                    local status = landed(a, sp.status, true)
                    local hit = m == 2 or m == 252 or m == 264 or m == 1 or m == 67 or m == 185 or m == 197
                    if not status and hit and sp.status then status = sp.status end
                    if not status and hit and sp.type == 'BlueMagic' then status = BLU_ADD[sp.en] end
                    if status then
                        give(t.id, status, {id = sp.id, base = sp.en, fallback = fallback or 60, overwrites = sp.overwrites}, kind)
                        local all = sp.type == 'BlueMagic' and D.BLU_ALL[sp.en]
                        if all and (all.any or status == all[1]) then
                            for _, more in ipairs(all) do       -- (each learns its own time: they don't wear off together)
                                local r = more ~= status and res.buffs[more]
                                if r then give(t.id, more, {id = sp.id, name = sp.en, base = all.one and sp.en or sp.en .. ' (' .. (r.en or r.english):gsub('^%l', string.upper) .. ')', fallback = fallback or 60}, kind) end
                            end
                        end
                    end
                end
            end
        end
    end
    return list, map
end

local DEATH = {[6] = true, [20] = true, [97] = true, [113] = true, [406] = true, [605] = true, [646] = true}
local WEAR = {[64] = true, [204] = true, [206] = true, [350] = true, [531] = true}
-- something wore off someone: a - with its icon over them (red for a debuff, green for a buff)
function D.fx_off(id, status)
    if D.zoning or not id or not status or status == 0 then return end
    if D.fbuffs[id] then D.fbuffs[id][status] = nil end      -- (a watched buff's icon goes with it)
    local now = os.clock()
    local bad = DEBUFF[status] or false
    if D.is_enemy(id) then
        local mb = windower.ffxi.get_mob_by_id(id)
        if not (mb and mb.index) then return end
        D.set_fx(id, {status = status, t = now, bad = bad, off = true, mob = true, index = mb.index, size = mb.model_size, name = mb.name})
    else
        D.set_fx(id, {status = status, t = now, bad = bad, off = true})
    end
end
function D.on_message(data)
    local target = u32(data, 0x08)
    local param = u32(data, 0x0C)
    local m = u16(data, 0x18) % 32768
    if m == 29 or m == 84 then D.hold(u32(data, 0x04), 'Paralyzed', 4) elseif m == 106 then D.hold(u32(data, 0x04), 'Intimidated') end
    if DEATH[m] then
        local dt = D.death_try[target]
        if dt and os.clock() - dt < 3 then                  -- killed outright: a skull over it
            D.death_try[target] = nil
            local mb = windower.ffxi.get_mob_by_id(target)
            if mb and mb.index then
                D.set_fx(target, {status = 0, icon = IMG .. 'death.png', sign = '', t = os.clock(), bad = true, off = true, mob = true,
                    index = mb.index, size = mb.model_size, name = mb.name})
            end
        end
        D.mobs[target] = nil
        D.acts[target] = nil
        D.on_us[target] = nil
        if D.aggro then D.aggro.gone(target) end
    elseif WEAR[m] then
        D.fx_off(target, param)
        local mb = D.mobs[target]
        if mb and not mb[param] and daze_family(param) then
            for eff, e in pairs(mb) do if e.family == daze_family(param) then param = eff end end
        end
        if mb and mb[param] then
            local e = mb[param]
            local breaks = param == 11   -- (sleep and petrify ended by damage are already taken off when the hit lands, so one still here wore off by itself and is learned; bind can break at random)   -- damage can end those early
            local mobn = windower.ffxi.get_mob_by_id(target)
            if not e.family and not breaks then learn(e.base or e.name, e.start, os.clock(), e.total, mobn and mobn.name) end
            mb[param] = nil
            -- several from one spell on one timer (Bad Breath): the first to go takes the rest along (not Bind: that can break by itself)
            if not breaks and D.BLU_ALL[e.name] and D.BLU_ALL[e.name].one then
                for eff, q in pairs(mb) do if q.name == e.name and math.abs((q.start or 0) - (e.start or 0)) < 1 then mb[eff] = nil end end
            end
        end
    end
end
function D.expire(now)
    for id, mb in pairs(D.mobs) do
        local any = false
        for eff, e in pairs(mb) do
            -- past its expected time it stays (the time may be a guess) until the game says it wore off,
            -- the mob dies, or it's well past: as long again as it was meant to last, 30s to 5 minutes
            local grace = math.min(300, math.max(30, e.total or 30))
            if e.mob_own then if D.mbuff_past(e, now) == 'gone' then mb[eff] = nil else any = true end
            elseif e.end_c and now > e.end_c + grace then mb[eff] = nil else any = true end
        end
        if not any then D.mobs[id] = nil end
    end
    for id, a in pairs(D.acts) do
        if (a.done and now - a.start > 3.5) or now - a.start > 30 then D.acts[id] = nil end
    end
end
-- buffs on you and your party (to show when you target them)
D.self_buffs = {}       -- from 0x063: {id, end_c}
D.pbuffs = {}           -- party member id -> list of buff ids (0x076)
D.fbuffs = {}           -- character id -> buff id -> end_c (from spells seen landing on them)
-- (1.93.1) Buffs on others: the game says how long a buff lasts only on yourself, so a buff seen landing on someone
-- else got the spell's base time (Haste 3:00, Regen V 1:00, songs 2:00), whatever the caster's gear. Now each
-- character notes, for every buff that lands on it, how long it really lasts (the game's own end time), filed under
-- who cast it and the spell: data/lengths_<you>.lua (each character writes only its own file). A buff on someone
-- else then takes the caster's real time from your notes or your party members' notes (read as data only).
D.LEN = {mine = nil, files = {}, pend = {}}
function D.LEN.load()
    if not D.LEN.mine then D.LEN.mine = (me and S.read_table(DATA .. 'lengths_' .. me .. '.lua')) or {} end
    return D.LEN.mine
end
function D.LEN.save()
    if not me then return end
    if not windower.dir_exists(DATA) then windower.create_dir(DATA) end
    local file, tmp = DATA .. 'lengths_' .. me .. '.lua', DATA .. 'lengths_' .. me .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then return end
    f:write('return ' .. U.ser(D.LEN.mine, '') .. '\n')
    f:close()
    os.remove(file); os.rename(tmp, file)
end
-- (1.93.2) Your other windows: each sends its own buffs' exact time left (from the game) whenever the game updates
-- them: "libra buffs <character id> <buff>:<seconds>,...". Read as numbers only (nothing in it is run).
function D.LEN.share(list, now_c)
    if not D.me_id then return end
    local parts = {}
    for _, b in ipairs(list) do
        if b.end_c and #parts < 32 then parts[#parts + 1] = ('%d:%d'):format(b.id, math.max(0, U.round(b.end_c - now_c))) end
    end
    windower.send_ipc_message(('libra buffs %d %s'):format(D.me_id, table.concat(parts, ',')))
end
function D.LEN.take(m)
    local id, rest = m:match('^libra buffs (%d+) ([%d:,]*)$')
    id = tonumber(id)
    if not id or id == D.me_id then return false end
    local now = os.clock()
    local f = {}
    for bs, ss in rest:gmatch('(%d+):(%d+)') do
        local b, sec = tonumber(bs), tonumber(ss)
        if b and sec and b > 0 and b < 1024 and sec <= 6 * 3600 then
            local e = now + sec
            if not f[b] or e < f[b] then f[b] = e end        -- (two of a kind, two Marches: the one that ends first)
        end
    end
    D.exact[id] = {t = now, ends = f}
    local fb = D.fbuffs[id] or {}
    D.fbuffs[id] = fb
    for b, e in pairs(f) do fb[b] = e end
    return true
end
D.exact = {}            -- (1.93.2) character id -> {t, ends}: exact times your other windows sent
D.fland = {}            -- (1.93.2) character id -> buff -> {key, t, base}: when a buff was seen landing on them
function D.LEN.key(caster, spell) return (caster or '?'):lower() .. '|' .. (spell or ''):lower() end
-- how long caster's spell really lasts, from anyone's notes in your party (nil: never seen)
function D.LEN.get(caster, spell)
    if not caster or not spell then return nil end
    local k = D.LEN.key(caster, spell)
    local v = D.LEN.load()[k]
    if v then return v end
    local party = windower.ffxi.get_party()
    local now = os.clock()
    for _, slot in ipairs({'p1', 'p2', 'p3', 'p4', 'p5'}) do
        local pm = party and party[slot]
        local n = pm and pm.name
        if n and n:match('^%a+$') then
            local c = D.LEN.files[n]
            if not c or now - c.t > 20 then
                c = {t = now, d = S.read_table(DATA .. 'lengths_' .. n .. '.lua') or {}}
                D.LEN.files[n] = c
            end
            if type(c.d[k]) == 'number' then return c.d[k] end
        end
    end
    return nil
end
function D.take_self(data)
    if not data or #data < 0xC8 or u16(data, 0x04) ~= 9 then return end
    local now_c, now_t = os.clock(), os.time()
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
            list[#list + 1] = {id = id, end_c = (left > 0 and left <= 6 * 3600) and (now_c + left) or nil}
        end
    end
    -- (1.93.1) a buff that just landed on you: how long it really lasts, noted under its caster and spell
    local changed = false
    for _, b in ipairs(list) do
        local pd = D.LEN.pend[b.id]
        if pd and b.end_c and now_c - pd.t < 6 then
            local d = U.round(b.end_c - pd.t)
            local mine = D.LEN.load()
            if d >= 10 and d <= 3 * 3600 and mine[pd.key] ~= d then mine[pd.key] = d; changed = true end
            D.LEN.pend[b.id] = nil
        end
    end
    for id, pd in pairs(D.LEN.pend) do if now_c - pd.t > 6 then D.LEN.pend[id] = nil end end
    if changed then D.LEN.save() end
    D.LEN.share(list, now_c)                                -- (1.93.2) your exact times, to your other windows
    local had = D.self_had
    local have = {}
    for _, b in ipairs(list) do have[b.id] = true end
    if had and D.me_id then for b in pairs(had) do if not have[b] then D.fx_off(D.me_id, b) end end end
    D.self_had = have
    D.self_buffs = list
end
function D.take_party(data, only)                          -- only: just these ids (a packet from before a reload)
    for k = 0, 4 do
        local base = k * 48 + 5
        if #data < base + 47 then break end
        local id = data:byte(base) + data:byte(base + 1) * 256 + data:byte(base + 2) * 65536 + data:byte(base + 3) * 16777216
        if id ~= 0 and (not only or only[id]) then
            local list, have = {}, {}
            for i = 1, 32 do
                local lo = data:byte(base + 16 + i - 1)
                local hi = math.floor(data:byte(base + 8 + math.floor((i - 1) / 4)) / 4 ^ ((i - 1) % 4)) % 4
                local b = lo + 256 * hi
                if b ~= 255 and b ~= 0 then list[#list + 1] = b; have[b] = true end
            end
            local old = D.pbuffs[id]
            if old then for _, b in ipairs(old) do if not have[b] then D.fx_off(id, b) end end end
            -- (1.93.2) a buff gone from them: the time since it landed is how long it really lasts. Not learned when
            -- everything went at once (they zoned, died, or the list was emptied) or when it ended well before its
            -- base time (dispelled, overwritten), or for one of your own characters (their windows send exact times)
            local fl = D.fland[id]
            if fl and old and #list > 0 and not (D.exact[id] and os.clock() - D.exact[id].t < 600) then
                local m = windower.ffxi.get_mob_by_id(id)
                local alive = not m or (m.hpp or 1) > 0
                local now, changed = os.clock(), false
                for b, ld in pairs(fl) do
                    if not have[b] then
                        local d = U.round(now - ld.t)
                        local base = tonumber(ld.base) or 0
                        if alive and d >= 10 and d <= 3 * 3600 and d >= base * 0.9 then
                            local mine = D.LEN.load()
                            if mine[ld.key] ~= d then mine[ld.key] = d; changed = true end
                        end
                        fl[b] = nil
                    end
                end
                if changed then D.LEN.save() end
            end
            D.pbuffs[id] = list
            local f = D.fbuffs[id]
            if f then for b in pairs(f) do if not have[b] then f[b] = nil end end end
        end
    end
end
-- a buff spell seen landing on a friendly character: its time, for the timer under its icon
local BUFF_MSG = {[230] = true, [266] = true, [319] = true, [237] = false}
function D.buff_landed(act)
    if act.category ~= 4 then return end
    local sp = res.spells[act.param]
    if not sp then return end
    local now = os.clock()
    for _, t in ipairs(act.targets or {}) do
        for _, a in ipairs(t.actions or {}) do
            if BUFF_MSG[a.message] and a.param and a.param > 0 and not D.is_enemy(t.id) then
                local cm = windower.ffxi.get_mob_by_id(act.actor_id)
                local cname = cm and cm.name
                if t.id == D.me_id and cname then D.LEN.pend[a.param] = {key = D.LEN.key(cname, sp.en), t = now} end   -- (1.93.1) its real length comes with the game's buff times
                local k = sp.en:lower()
                local d = st.dur[k] or D.LEN.get(cname, sp.en) or dur_of(sp.en, sp.duration)   -- (1.93.1) the caster's real time, when known
                D.fbuffs[t.id] = D.fbuffs[t.id] or {}
                local ex = D.exact[t.id]
                if not (ex and now - ex.t < 1 and ex.ends[a.param]) then        -- (1.93.2) (its own window's exact time came first: kept)
                    D.fbuffs[t.id][a.param] = d and (now + d) or true      -- true: on, its time not known
                end
                -- (1.93.2) on anyone but you: when it lands, to learn its real length when it wears off
                if t.id ~= D.me_id and cname then
                    D.fland[t.id] = D.fland[t.id] or {}
                    D.fland[t.id][a.param] = {key = D.LEN.key(cname, sp.en), t = now, base = sp.duration}
                end
            end
        end
    end
end
function D.friend_buffs(t, now)
    local list = {}
    local function add(id, end_c)
        local r = res.buffs[id]
        if end_c and end_c < now then end_c = nil end
        if FAVOR[id] then end_c = nil end       -- an aura: the game keeps topping up a few seconds; it lasts while the avatar's out
        list[#list + 1] = {status = id, name = r and (r.en or r.english) or tostring(id), end_c = end_c,
            party = true, mine = true, bad = DEBUFF[id] or false}
    end
    if t.id == D.me_id then
        local p = windower.ffxi.get_player()
        if #D.self_buffs > 0 then for _, b in ipairs(D.self_buffs) do add(b.id, b.end_c) end
        elseif p and p.buffs then for _, id in ipairs(p.buffs) do if id ~= 255 then add(id) end end end
    else
        local f = D.fbuffs[t.id] or {}
        for _, id in ipairs(D.pbuffs[t.id] or {}) do add(id, type(f[id]) == 'number' and f[id] or nil) end
    end
    return list
end

function D.fx_preview()
    D.fx_test = os.clock()
    if D.me_id then D.fx[D.me_id] = {status = 33, t = os.clock(), bad = false} end
end
function D.clear()
    D.mobs, D.acts, D.hits, D.fx, D.fxq = {}, {}, {}, {}, {}
    if D.aggro then D.aggro.clear() end
    in_dyna.t = -1e9
end

-- the made-up target of //libra demo: names that aren't anyone's
local DEMO_DEBUFFS = {
    {134, 'Dia III', 180, 'me'}, {13, 'Slow II', 180, 'me'}, {4, 'Paralyze II', 120, 'party'},
    {6, 'Silence', 40, 'party'}, {194, 'Carnage Elegy', 180, 'me'}, {149, 'Armor Break', 180, 'ally'},
    {148, 'Erratic Flutter', 25, 'party'}, {386, 'Lethargic Daze 3', 90, 'party'},
}
local DEMO_ACTS = {
    {'Firaga III', 0, 'Adventurer', 'casting'}, {'Tidal Slash', 'tp', 'Moogle', 'readies'}, {'Silencega', 4, nil, 'casting'},
    {'Abrasive Tantara', 'tp', nil, 'readies'}, {'Breakga', 3, 'Chocobo', 'casting'},
}
local DEMO_BUFFS = {{33, 180}, {43, 150}, {40, 1800}, {41, 1800}, {42, 60}, {214, 120}, {195, 240}, {4, 30}}
local DEMO_PET = {      -- what the demo pet has: debuffs from monsters, buffs from you
    {4, 'Paralyzing Roar', 60, 'mob'}, {13, 'Slowga', 90, 'mob'}, {147, 'Tail Roar', 45, 'mob'}, {3, 'Poison Breath', 30, 'mob'},
    {33, 'Haste', 180, 'me'}, {68, 'Crimson Howl', 90, 'me'}, {39, 'Aquaveil', 120, 'party'},
}
function D.demo_pet_fx(now, off)
    local t = now - D.demo_t0 + (off or 0)
    local list = {}
    for i, d in ipairs(DEMO_PET) do
        local left = d[3] - ((t + i * 13) % d[3])
        list[#list + 1] = {status = d[1], name = d[2], base = d[2], end_c = now + left, total = d[3], start = i,
            mine = d[4] == 'me', party = d[4] == 'party', buff = d[4] ~= 'mob'}
    end
    return list
end
-- //libra demo bb: a made-up party member wearing exactly what BuffBar shows right now (its demo, or your own
-- buffs): BuffBar writes the list to data/live_<character>.lua every second while asked to
function D.bb_list(now)
    local p = windower.ffxi.get_player()
    local d = p and S.read_table(BB_DIR .. 'data/live_' .. p.name .. '.lua')       -- (1.92.19) read as data only
    if type(d) ~= 'table' or type(d.list) ~= 'table' then return {} end
    local gone = os.time() - (d.at or os.time())
    local list = {}
    for i, b in ipairs(d.list) do
        local r = res.buffs[b[1]]
        local left = b[2] and b[2] >= 0 and (b[2] - gone) or nil
        list[#list + 1] = {status = b[1], name = r and r.en or '?', end_c = left and left > 0 and (now + left) or nil,
            party = true, mine = true, bad = DEBUFF[b[1]] or false, big = b[3] or nil}
    end
    return list
end
-- //libra demo bars: made-up hits, about one a second, for trying the bar styles and chunk effects (1.73)
-- //libra demo moments (1.78.1): every moment in turn, 1.6 seconds each, the same on every bar
D.MO_STEPS = {{'noeffect', 'No Effect'}, {'resist', 'Resist', w = 'Resist'}, {'miss', 'Miss', w = 'Miss'}, {'miss', 'Evade', w = 'Evade'},
    {'guard', 'Parry', w = 'Parry'}, {'guard', 'Block', w = 'Block'}, {'guard', 'Counter', w = 'Counter'},
    {'shield', 'Stoneskin', ss = true}, {'shield', 'Phalanx'}, {'stamp', 'Enfeeble Lands'}, {'cure', 'Cure'}, {'song', 'Song'},
    {'buff', 'Buff Lands'}, {'kill', 'Killing Blow'}}
function D.mo_step(now)
    local t = now - (D.demo_t0 or 0)
    local n = math.floor(t / 1.6)
    return D.MO_STEPS[n % #D.MO_STEPS + 1], n, now - (t - n * 1.6), math.floor(n / #D.MO_STEPS)
end
function D.demo_hits(now, seed)
    if D.demo_mo then
        local sp, n = D.mo_step(now)
        local i = n % #D.MO_STEPS + 1
        if sp[1] == 'kill' then return 0 end
        return i >= 9 and 64 or 70                    -- (Phalanx, the 9th: a smaller hit still lands)
    end
    local t = now - D.demo_t0 + (seed or 0) * 1.7
    local n = math.floor(t / 1.1)                        -- hit number
    local hp = 100
    for i = 1, n % 12 do hp = hp - (6 + (i * 5 + (seed or 0) * 3) % 7) end   -- 6-12% a hit, back to full after 12
    if n % 12 == 11 then return 0 end                   -- (1.78) the 12th: a killing blow
    return math.max(3, hp)
end
-- (1.90) the demos' enfeebles: Paralyze (ice), Slow (earth), Silence (wind), Blind (dark), Poison (water)
D.STAMP_DEMO = {{4, 'sp_ice', 'Paralyze'}, {13, 'sp_earth', 'Slow'}, {6, 'sp_wind', 'Silence'}, {5, 'sp_dark', 'Blind'}, {3, 'sp_water', 'Poison'}}
function D.stamp_demo(i, now)                           -- (1.91) one of the demos' enfeebles, its own effect loaded ahead
    local d = D.STAMP_DEMO[i]
    local c = D.enf_clip(d[3]); D.enf_ready(c, now)
    return R.icon(d[1], true), d[2], c
end
D.DEMO_MO = {'noeffect', 'resist', 'miss', 'guard', 'shield', 'stamp', 'cure', 'song', 'buff'}
-- (1.92.12) the demos' cures, songs and buffs play a real spell's own effect first; and (with that switch on) Blue Magic over the caster
D.DEMO_BLU = {'Cocoon', 'Sudden Lunge', 'Bad Breath', 'Occultation'}
function D.demo_mark_extra(m, kk, n, id, mo)
    if (kk == 'cure' or kk == 'song' or kk == 'buff') and D.mo_demo_clip then m.clip = D.mo_demo_clip(kk, n) end
    return m
end
function D.demo_marks(id, now)
    local mo = type(st.moments) == 'table' and st.moments or {}
    if D.demo_mo then
        local sp, n, t0, round = D.mo_step(now)
        if sp[1] == 'kill' or mo[sp[1]] == false then return {} end
        local m = {k = sp[1], t = t0 + 0.1, w = sp.w, ss = sp.ss}
        if sp[1] == 'stamp' then m.icon, m.an, m.clip = D.stamp_demo(round % 5 + 1, now) end
        return {D.demo_mark_extra(m, sp[1], round, id, mo)}
    end
    local t = now - (D.demo_t0 or 0) + math.abs(id or 0) * 0.37 + 0.6
    local n = math.floor(t / 1.4)
    local kk = D.DEMO_MO[n % #D.DEMO_MO + 1]
    if mo[kk] == false then return {} end
    local m = {k = kk, t = now - (t - n * 1.4)}
    if kk == 'miss' then m.w = n % 2 == 0 and 'Miss' or 'Evade'
    elseif kk == 'resist' then m.w = 'Resist'
    elseif kk == 'guard' then m.w = ({'Parry', 'Block', 'Counter'})[math.floor(n / 7) % 3 + 1]
    elseif kk == 'shield' then m.ss = n % 2 == 0 or nil
    elseif kk == 'stamp' then m.icon, m.an, m.clip = D.stamp_demo(math.floor(n / 7) % 5 + 1, now) end
    D.demo_mark_extra(m, kk, math.floor(n / 9), id, mo)
    -- (1.92.12) Blue Magic Over The Caster on: every third moment over a party member's head is one of their Blue Magic moves
    if D.blu_mode() ~= 'off' and D.clip_of and n % 3 == 0 then
        local c = D.clip_of(D.DEMO_BLU[math.floor(n / 3) % #D.DEMO_BLU + 1])
        if c then m = {k = 'bluecast', clip = {key = c.key, frames = c.frames, style = 'clip'}, over_only = true, t = m.t} end
    end
    return {m}
end
function D.demo_target(now)
    local t = now - D.demo_t0
    if D.demo_bars then return {id = -1, name = 'Demo Bztavian', hpp = D.demo_hits(now, 0), spawn_type = 16, status = 1, claim = 'claimed'} end
    if D.demo_bb then
        return {id = -3, name = 'Adventurer', hpp = 87, spawn_type = 1, status = 1, claim = 'player', friend = true, demo_buffs = D.bb_list(now)}
    end
    if D.demo_pet or t % 45 >= 30 then       -- a pet: its debuffs and buffs (//libra demo pet: only that)
        return {id = -4, name = 'Ifrit', hpp = 92 - math.floor((t * 2) % 40), spawn_type = 2, status = 1, claim = 'unclaimed',
            demo_debuffs = D.demo_pet_fx(now)}
    end
    if t % 45 >= 15 then
        local list = {}
        for i, b in ipairs(DEMO_BUFFS) do
            local r = res.buffs[b[1]]
            list[#list + 1] = {status = b[1], name = r and r.en or '?', end_c = now + b[2] - ((t + i * 11) % b[2]),
                party = true, mine = true, bad = DEBUFF[b[1]] or false}
        end
        return {id = -3, name = 'Adventurer', hpp = 87, spawn_type = 1, status = 1, claim = 'player', friend = true, demo_buffs = list}
    end
    local hpp = 100 - math.floor((t * 3) % 100 / 8) * 8
    return {id = -1, index = 0x1A3, name = 'Demo Bztavian', hpp = hpp, spawn_type = 16, status = 1, claim = 'claimed'}
end
function D.demo_debuffs(now)
    local t = now - D.demo_t0
    local list = {}
    for i, d in ipairs(DEMO_DEBUFFS) do
        local total = d[3]
        local ph = (t + i * 17) % total
        -- (1.92) each wears off when its time is up and lands again a couple of seconds later, so the demo shows both
        if ph >= 2.5 then
            local left = total - ph
            list[#list + 1] = {status = d[1], name = d[2], end_c = now + left, total = total - 2.5, start = now - (ph - 2.5), mine = d[4] == 'me', party = d[4] == 'party'}
        end
    end
    list[#list + 1] = {status = 33, name = 'Refueling', end_c = now + 180 - t % 180, total = 180, start = now - t % 180, buff = true}      -- (a buff of its own)
    return list
end
function D.demo_act(now)
    if D.demo_mo then
        local sp, n, t0, round = D.mo_step(now)
        local words = sp[2] .. ((sp[1] == 'kill' and round % 2 == 1) and ' (Notorious Monster)' or '')
        if type(st.moments) == 'table' and st.moments[sp[1]] == false then words = words .. ' (Off)' end
        return {text = words, el = 6, start = t0, done = true}
    end
    local t = now - D.demo_t0
    local i = math.floor(t / 4) % #DEMO_ACTS + 1
    local a = DEMO_ACTS[i]
    local done = (t % 4) > 3
    return {text = a[1], el = a[2], target = a[3], start = now - (t % 4), done = done, verb = not done and a[4] or nil,
        est = a[4] == 'readies' and 3 or nil, cast = a[4] == 'casting' and 3 or nil}          -- (1.92.12) a 3-second cast, so the cast bar fills in the demo
end

-- the demo's own actions and sub target
local DEMO_SELF = {
    {'Firaga III', 0, 'Demo Bztavian', 2.4, '24,816'}, {'Savage Blade', 'tp', 'Demo Bztavian', nil, '41,207'},
    {'Cure IV', 6, 'Adventurer', 1.8, '+1,284', true}, {'Head Butt', 3, 'Demo Bztavian', 0.6, 'resist'},
}
function D.demo_self(now)
    local t = now - D.demo_t0
    local i = math.floor(t / 4) % #DEMO_SELF + 1
    local a, p = DEMO_SELF[i], t % 4
    local cast = a[4]
    if cast and p < cast then return {text = a[1], el = a[2], target = a[3], start = now - p, cast = cast, heal = a[6]} end
    return {text = a[1], el = a[2], target = a[3], start = now - (p - (cast or 0)), done = true, cat = cast and 4 or 3, heal = a[6],
        result = {s = a[5], c = a[5]:sub(1, 1) == '+' and {120, 235, 130} or (a[5] == 'resist' and GREY or {255, 85, 85}),
            dmg = a[5]:match('^%d') ~= nil}}
end
function D.demo_sub(now)
    local t = now - D.demo_t0
    return {id = -2, name = 'Demo Apkallu', hpp = 100 - math.floor((t * 5) % 100), spawn_type = 16, status = 0, claim = 'unclaimed'}
end

function D.demo_focus(now)
    local t = now - (D.demo_t0 or now)
    return {id = -3, name = 'Demo Pixie', hpp = 100 - math.floor((t * 3) % 100), spawn_type = 16, status = 1, claim = 'claimed', distance = 150,
        demo_debuffs = {{status = 2, start = 1, end_c = now + 60 - t % 60, mine = true, name = 'sleep'}, {status = 13, start = 2, end_c = now + 120 - t % 120, mine = true, name = 'slow'}}}
end

----------------------------------------------------------------------------- drawing
local FAST = {'text', 'size', 'font', 'pos', 'path', 'alpha', 'color', 'stroke_color', 'stroke_alpha', 'stroke_width'}
local function fast(o)
    if LIBRA_PERF.on then LIBRA_PERF.f_new = (LIBRA_PERF.f_new or 0) + 1 end     -- (1.92.41) made this frame
    -- (1.92.25) Windower's pictures and texts swallow any new field set on them (they keep it as a text placeholder
    -- and redo the whole object), so the wrappers below and every note Libra keeps on a picture (_want, _wait, _n,
    -- _on_t, ...) were lost: nothing was cached, every position/size/alpha went to Windower each frame and every icon
    -- reloaded its picture file each frame. Each object now gets a copy of its class's metatable that stores new
    -- fields plainly. Libra uses no ${...} text placeholders, so nothing else changes.
    local mt = getmetatable(o)
    local cache = images._libra_mt or {}; images._libra_mt = cache
    local own = mt and cache[mt]
    if mt and not own then
        own = {}; for k, v in pairs(mt) do own[k] = v end
        own.__newindex = rawset; cache[mt] = own
    end
    if own then setmetatable(o, own) end
    for _, n in ipairs(FAST) do
        local orig = o[n]
        if orig then
            -- (1.92.30) the last values are kept as they are and compared directly: building a "x,y" string on every
            -- call made thousands of throwaway strings a frame, and cleaning those up caused stutters
            local ca, cb, cc, seen = nil, nil, nil, false
            o[n] = function(self, a, b, c)
                if a == nil then return orig(self) end
                if seen and ca == a and cb == b and cc == c then return end
                seen, ca, cb, cc = true, a, b, c
                if n == 'path' and LIBRA_PERF.on then LIBRA_PERF.f_path = (LIBRA_PERF.f_path or 0) + 1 end   -- (1.92.41)
                local PF = LIBRA_PERF
                if PF.on then if self._is_text then PF.texts = (PF.texts or 0) + 1 else PF.prims = (PF.prims or 0) + 1 end end
                -- (1.92.26) pass on only what was given: texts.font takes extra names as fallback fonts, and nils there error
                if c ~= nil then return orig(self, a, b, c) elseif b ~= nil then return orig(self, a, b) end
                return orig(self, a)
            end
        end
    end
    local show, hide = o.show, o.hide
    o.show = function(self) if self._c_vis ~= true then self._c_vis = true; images._libra_vis = (images._libra_vis or 0) + 1; show(self) end end
    o.hide = function(self) if self._c_vis ~= false then if self._c_vis then images._libra_vis = (images._libra_vis or 0) - 1 end self._c_vis = false; hide(self) end end
    local dst = o.destroy
    if dst then o.destroy = function(self, ...)
        if self._gone then return end; self._gone = true                         -- (1.92.31) only once
        images._libra_alive = (images._libra_alive or 0) - 1
        if self._c_vis then images._libra_vis = (images._libra_vis or 0) - 1 end self._c_vis = false; return dst(self, ...) end end
    images._libra_alive = (images._libra_alive or 0) + 1                        -- (1.92.31) all Libra's pictures and texts, for //libra perf
    images._libra_n = (images._libra_n or 0) + 1; o._n = images._libra_n      -- (1.81.1) the order it was made in: newer ones are drawn on top
    return o
end
D.scene = {}                           -- (your own overname.lua) while .on is set, pieces are made there instead: they're drawn in the game's scene
local function rect()
    if D.scene.on then return D.scene.new('rect') end
    local o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, pos = {x = 0, y = 0},
        size = {width = 1, height = 1}, draggable = false})
    fast(o); o:hide()
    return o
end
local function picture()
    if D.scene.on then return D.scene.new('picture') end
    local o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = 0, y = 0}, size = {width = 16, height = 16}, draggable = false})
    fast(o); o:hide()
    return o
end
local function label(right, bold)
    if D.scene.on then return D.scene.new('label', bold) end
    local o = texts.new('', {
        pos = {x = 0, y = 0},
        text = {font = 'Arial', size = 10, alpha = 255, red = 235, green = 235, blue = 235,
            stroke = {width = 1, alpha = 255, red = 0, green = 0, blue = 0}},
        bg = {visible = false, alpha = 0},
        flags = {draggable = false, bold = bold or false, right = right or false},
        padding = 0,
    })
    fast(o); o._is_text = true; o:hide()                  -- (1.92.24) counted apart in //libra perf
    return o
end
local function box_at(o, x, y, w, h, c, a)
    o:pos(x, y); o:size(math.max(1, w), math.max(1, h))
    o:color(c[1], c[2], c[3]); o:alpha(a or c[4] or 255); o:show()
end
local SCR = {t = -1e9}
local function screen()                -- the screen size, asked of Windower once a second
    local now = os.clock()
    if now - SCR.t > 1 then
        local ws = windower.get_windower_settings()
        SCR.x, SCR.y, SCR.t = ws.ui_x_res, ws.ui_y_res, now
    end
    return SCR.x, SCR.y
end
local function cs(c) return ('\\cs(%d,%d,%d)'):format(c[1], c[2], c[3]) end
local function plain(s) return (s or ''):gsub('\\cs%(%d+,%d+,%d+%)', ''):gsub('\\cr', '') end

-- how wide a text is: the real width once the game has drawn it (the frame after a change), a good
-- guess until then. Centring uses this, so a new text can sit a pixel off for one frame at most.
local MEAS = setmetatable({}, {__mode = 'k'})      -- text object -> {key, seen} (kept outside the object)
local SHAPE = {}                                    -- "0:00|size|font" -> width, for any text of that shape
-- (1.92.61) what is really on screen: with Anon on, a name is drawn as another one, often longer or shorter, so
-- that's what is measured (a width kept for the real name put a shown name off centre)
function D.shown(txt)
    local a = package.loaded['anon_names']
    if type(a) == 'table' and a.on and type(a.change) == 'function' then
        local ok, s = pcall(a.change, txt)
        if ok and type(s) == 'string' then return s end
    end
    return txt
end
local function width_of(o, size, bold)
    if o._scene then return o:extents(), true end
    local txt = D.shown(tostring(o:text() or ''))
    local key = txt .. '|' .. tostring(size)
    -- every digit is as wide as every other, so "4:05" measures the same as "4:04": a shape measured once is
    -- known at once from then on (a countdown no longer shifts a pixel each second, while its new text is measured)
    local shape = txt:gsub('%d', '0') .. '|' .. tostring(size) .. (bold and 'b' or '') .. tostring(o:font() or '')
    -- (1.93.3) the second value says whether it's the real width (false: a guess, for the frame or two before the game reports it)
    if SHAPE[shape] then return SHAPE[shape], true end
    local m = MEAS[o]
    if not m or m.key ~= key then m = {key = key, seen = 0}; MEAS[o] = m end
    if m.w then return m.w, true end                   -- measured already: no need to ask again
    m.seen = m.seen + 1
    if m.seen > 1 then
        local w = o:extents()
        if w and w > 0 then m.w = w; SHAPE[shape] = w; return w, true end
    end
    return #plain(txt) * size * (bold and 0.62 or 0.56), m.seen > 4     -- (never reported: the guess stands, after a few frames)
end

local MAXDEB = 32
-- three boxes: your target, your sub target (smaller) and your own actions. Each can be dragged and
-- resized on its own.
local W                     -- the settings window (made further down)
local BOX = {target = {key = 'target'}, sub = {key = 'sub'}, focus = {key = 'focus'}, self = {key = 'self'}, tact = {key = 'tact'}}   -- (1.92.59) tact: the target's line on its own (only dragged and sized; drawn with the target)
local ORDER = {'target', 'sub', 'focus', 'self'}
local function bset(b)                 -- the box's place and size in the settings
    if b.key == 'target' then return st end
    return st[b.key]
end
local function new_ui(debuffs)
    local u = {}
    u.bg = rect(); u.edge = {rect(), rect(), rect(), rect()}         -- the theme background: made first, so it's under everything
    u.act_bg = rect(); u.act_edge = {rect(), rect(), rect(), rect()}     -- the box around what it's doing (under it)
    u.act_icon = picture(); u.act_icon2 = picture(); u.act = label(false, false); u.verb = label(false, false); u.dots = label(false, false)
    u.res_icon = picture(); u.res_tail = label(false, false)
    u.slash_tail = rect(); u.slash = rect()            -- the hit: a red streak shooting through the line
    u.tag_bg = rect(); u.tag_edge = {rect(), rect(), rect(), rect()}   -- the cast looks: the target's tag, the cast bar,
    u.cb_bg = rect(); u.cb_fill = rect(); u.mark = {rect(), rect(), rect(), rect(), rect()}   -- and the crosshair
    u.res_pop = label(false, true)                     -- what it did (damage, resist...), popping in on its own
    u.arr_l = label(false, true); u.arr_r = label(false, true)   -- your target's action: an arrow either side, pulsing
    local more = {
        name = label(false, false), job = label(false, true), info = label(false, true), hpp = label(true, false), dist = label(false, false),
        glow_o = rect(), glow_i = rect(), lock_ring = rect(),             -- the bar's glow while it readies a move (under the bar)
        bar_edge = rect(), bar_empty = rect(), bar_chunk = rect(), bar_fill = rect(), bar_drop = rect(), bar_drop2 = rect(), chunk_txt = label(false, true),
        lock_l = label(false, true), lock_r = label(false, true), engaged = rect(), name_line = rect(),
        cell = {}, dicon = {}, dtime = {}}
    for key, v in pairs(more) do u[key] = v end
    for i = 1, (debuffs and MAXDEB or 0) do u.cell[i] = rect(); u.dicon[i] = picture(); u.dtime[i] = label(false, true) end
    return u
end
local function each(u, f)
    f(u.bg); for i = 1, 4 do f(u.edge[i]) end
    f(u.name); f(u.job); f(u.info); f(u.hpp); f(u.dist); f(u.glow_o); f(u.glow_i); f(u.lock_ring); f(u.bar_edge); f(u.bar_empty); f(u.bar_chunk); f(u.bar_fill); f(u.bar_drop); f(u.bar_drop2); f(u.chunk_txt); f(u.act_icon); f(u.act)
    f(u.lock_l); f(u.lock_r); f(u.engaged); f(u.name_line); f(u.act_bg); for i = 1, 4 do f(u.act_edge[i]) end; f(u.verb); f(u.dots); f(u.res_icon); f(u.res_tail); f(u.slash_tail); f(u.slash)
    for i = 1, #u.cell do f(u.cell[i]); f(u.dicon[i]); f(u.dtime[i]) end
    if u.act_icon2 then f(u.act_icon2) end
    if u.tag_bg then
        f(u.tag_bg); f(u.cb_bg); f(u.cb_fill); for i = 1, 4 do f(u.tag_edge[i]) end; for i = 1, 5 do f(u.mark[i]) end
    end
    if u.res_pop then f(u.res_pop) end
    if u.arr_l then f(u.arr_l); f(u.arr_r) end
    for _, p in pairs(u.clip or {}) do f(p) end
    for _, p in ipairs(u.sty or {}) do f(p) end
    for _, p in ipairs(u.cfx or {}) do f(p) end
    for _, p in ipairs(u.gpic or {}) do f(p) end         -- (1.92) debuffs wearing off
end
local G = {}
-- (1.93.4) a picture given a new file shows as a white square until that file has loaded, and loading can take more
-- than a frame when several new ones come at once (a buff landing, Tenebral Crush, Boost-STR...). Over heads the
-- pictures were shown straight away, so the + pop and the buff icons flashed white. Now a picture with a new file
-- stays on but clear (so it still loads) for 0.2 s, then shows. Every over-head picture goes through here.
-- (1.93.5) is an animation's set of pictures loaded? A spell that lands on several monsters at once (Dreamflower) makes
-- a new set for each, all loading together, and 0.15 s wasn't enough: they showed as white boxes. Now a new set waits
-- 0.4 s and at least 4 drawings. A set loaded earlier (at the start of your cast, say) plays at once, as before.
function G.an_ready(a, now)
    if a._ok then return true end
    if a._dn_t ~= now then a._dn_t = now; a._dn = (a._dn or 0) + 1 end
    if now - a.t_load > 0.4 and a._dn >= 4 then a._ok = true end
    return a._ok or false
end
function G.tex(p, path, a)
    local now = os.clock()
    if p._want ~= path then p._want = path; p._tw = now; p:path(path) end
    if p._tw and now - p._tw < 0.2 and not p._scene then p:alpha(0); G.popping = true
    else p._tw = nil; p:alpha(a or 255) end
    p:show()
end
R.XV.on_change = function() G.dirty = true end     -- (1.92.54) XivParty's icon choice changed: redraw
function G.build()
    for _, k in ipairs(ORDER) do
        local b = BOX[k]
        if not b.ui and k ~= 'focus' then b.ui = new_ui(k == 'target') end      -- (the focus target's: made the first time there is one)
    end
end
function G.hide_box(b)
    if b.ui and G.deb_off then G.deb_off(b.ui) end         -- (1.92) the debuff bursts and smoke go too
    if b.ui then each(b.ui, function(o) o:hide() end) end
    if b.old_ui then each(b.old_ui, function(o) o:destroy() end); b.old_ui, b.fresh = nil, nil end
    b.geo = nil
end
-- A freshly made box needs a couple of draws before its words and pictures have loaded; shown at once it
-- flashes empty bars and white squares. So it's drawn hidden while the old one stays up, then they swap.
function G.settle(b)
    if not b.fresh then return end
    if b.fresh > 0 then
        b.fresh = b.fresh - 1
        if b.ui then each(b.ui, function(o) o:hide() end) end
    else
        if b.old_ui then each(b.old_ui, function(o) o:destroy() end) end
        b.old_ui, b.fresh = nil, nil
    end
end
function G.hide() for _, k in ipairs(ORDER) do G.hide_box(BOX[k]) end; D.aggro.hide() end
function G.destroy()
    for _, k in ipairs(ORDER) do
        local b = BOX[k]
        if b.ui then each(b.ui, function(o) o:destroy() end) end
        if b.old_ui then each(b.old_ui, function(o) o:destroy() end) end
        b.ui, b.geo, b.old_ui, b.fresh = nil, nil, nil, nil
    end
    D.aggro.destroy()
end

-- who has it: FocusTarget's colour names
local function claim_of(t)
    if t.claim then return t.claim end
    if is_player(t) then return 'player' end
    if t.spawn_type == 2 or t.spawn_type == 14 or t.spawn_type == 34 then return 'npc' end
    if t.hpp == 0 or t.status == 2 or t.status == 3 then return 'defeated' end
    local cid = t.claim_id or 0
    if cid == 0 then return 'unclaimed' end
    if cid == D.me_id then return 'claimed' end
    return D.friendly(cid) == 'party' and 'claimed' or 'outclaimed'
end
-- short, so each fits under its small icon: 45 / 1:50 / 12m / 1h (minutes and seconds under 10 minutes,
-- like TimersPlus, so the two read the same)
local function fmt_left(s)
    if s >= 3600 then return math.floor(s / 3600) .. 'h' end
    if s >= 600 then return math.floor(s / 60) .. 'm' end
    if s >= 60 then return ('%d:%02d'):format(math.floor(s / 60), math.floor(s % 60)) end
    return tostring(math.max(0, math.floor(s)))
end

-- the aggro list: its own box (aggro.lua), dragged and resized like the others
D.aggro = require('aggro')({D = D, U = U, st = function() return st end, rect = rect, label = label, box_at = box_at, screen = screen,
    fmt_left = fmt_left, job_of = D.job_of, later = function() S.later() end, JOB = JOB_COL, NM = NM_COL})
BOX.aggro = D.aggro.box

-- the box's place: clamped to the screen; the theme background behind it when "panel" is on
local function frame(b, w, h, pad, up)
    -- up: room added above the name (the debuff rows): the box grows upwards, the bar stays put
    b.up = up or 0
    local bs = bset(b)
    local xres, yres = screen()
    local x = U.clamp(bs.x, 0, math.max(0, xres - w - pad * 2))
    local y = U.clamp(bs.y - b.up, 0, math.max(0, yres - h - pad * 2))
    b.geo = {x = x, y = y, w = w + pad * 2, h = h + pad * 2}
    local u = b.ui
    if st.panel then
        local bw = st.border and st.border[5] or 0
        box_at(u.bg, x + bw, y + bw, b.geo.w - bw * 2, b.geo.h - bw * 2, st.bg)
        if st.border then
            local c = st.border
            box_at(u.edge[1], x, y, b.geo.w, bw, c); box_at(u.edge[2], x, y + b.geo.h - bw, b.geo.w, bw, c)
            box_at(u.edge[3], x, y + bw, bw, b.geo.h - bw * 2, c); box_at(u.edge[4], x + b.geo.w - bw, y + bw, bw, b.geo.h - bw * 2, c)
        else
            for i = 1, 4 do u.edge[i]:hide() end
        end
    else
        u.bg:hide(); for i = 1, 4 do u.edge[i]:hide() end
    end
    return x + pad, y + pad, xres
end

-- a spell's picture: the status icon it puts on (the XivParty / XIPivot set), a heal's Regen, or for a
-- damage spell the "En-" icon of its element; nil leaves the element sign
local EN_ICON = {[0] = 94, [1] = 95, [2] = 96, [3] = 97, [4] = 98, [5] = 99, [6] = 274, [7] = 288}   -- fire ice wind earth thunder water light dark
G.spell_icons = {}
-- the magic menu's own pictures, from your XIPivot Icons pack (saved in img/): each avatar, the elemental
-- spirits' crystal, Drain's red figure and Aspir's blue one
function G.own_icon(name, kind)
    local n = (name or ''):lower()
    local f
    if n:find('^drain') then f = 'drain.png'
    elseif n:find('^aspir') then f = 'aspir.png'
    elseif kind == 'SummonerPact' then
        f = n:find('spirit', 1, true) and G.spirit_file(name) or ('avatars/' .. name .. '.png')
    elseif G.AVATARS[name] then f = 'avatars/' .. name .. '.png'              -- an avatar (its moves)
    elseif not kind and n:find('spirit$') then f = G.spirit_file(name) end   -- an elemental spirit (as a pet)
    if f and windower.file_exists(IMG .. f) then return IMG .. f end
    -- an avatar the game's menu has no picture for (Siren): its element's icon
    local el = G.AVATAR_EL[name]
    if el and (kind == 'SummonerPact' or G.AVATARS[name]) and windower.file_exists(IMG .. 'elements/' .. el .. '.png') then
        return IMG .. 'elements/' .. el .. '.png'
    end
end
G.AVATARS = {Alexander = true, Carbuncle = true, Fenrir = true, Garuda = true, Ifrit = true, Leviathan = true,
    Odin = true, Ramuh = true, Shiva = true, Titan = true, ['Cait Sith'] = true, Atomos = true, Diabolos = true, Siren = true}
G.AVATAR_EL = {Siren = 2}
-- each elemental spirit's own picture (img/avatars/FireSpirit.png..., from SMN-HUD by Nalfey); the crystal if one is missing
function G.spirit_file(name)
    local f = 'avatars/' .. (name or ''):gsub('%s', '') .. '.png'
    if windower.file_exists(IMG .. f) then return f end
    return 'avatars/spirit.png'
end
-- the icon the game's magic menu shows for a spell (the game's own ROM/280/15, copied to img/menu): Fire II gets the
-- Fire icon, not Enfire's. Checked in order, by the start of the spell's name
G.MENU_TYPE = {BardSong = 'misc_song32', BlueMagic = 'misc_blue', Ninjutsu = 'menu_ninj2'}
G.MENU_ICONS = {
    {'storm$', false},           -- the storms (Firestorm...): their weather icon, not the element's spell icon
    {'^poisona', 'white_paralyna'}, {'^blindna', 'white_paralyna'}, {'^stona', 'white_paralyna'}, {'^esuna', 'white_paralyna'},
    {'^paralyga', 'white_paralyze'}, {'^meteor', 'black_comet'}, {'^impact', 'custom_impact'}, {'^kaustra', 'custom_kaustra'},
    {'^stoneskin', 'white_stoneski'}, {'^flare', 'black_flare'}, {'^freeze', 'black_freeze'}, {'^tornado', 'black_tornado'},
    {'^quake', 'black_quake'}, {'^burst', 'black_burst'}, {'^flood', 'black_flood'},
    {'^fir', 'black_fire'}, {'^blizz', 'black_blizzard'}, {'^aer', 'black_aero'}, {'^ston', 'black_stone'},
    {'^thund', 'black_thunder'}, {'^wat', 'black_water'}, {'^comet', 'black_comet'}, {'^death', 'black_death'},
    {'^absorb', 'black_absorb'}, {'^bio', 'black_bio'}, {'^poison', 'xiv:3'}, {'^blind', 'black_blind'},
    {'^bind', 'black_bind'}, {'^grav', 'black_gravity'}, {'^sleep', 'black_sleep'}, {'^stun', 'black_stun'},
    {'^dispel', 'black_dispel'}, {'^break', 'black_break'}, {'^distract', 'black_distract'}, {'^frazzle', 'black_frazzle'},
    {'^warp', 'black_warp'}, {'^retrace', 'black_warp'}, {'^escape', 'black_warp'}, {'^tractor', 'black_tractor'},
    {'^burn', 'black_rasp'}, {'^frost', 'black_rasp'}, {'^choke', 'black_rasp'}, {'^rasp', 'black_rasp'},
    {'^shock$', 'black_rasp'}, {'^drown', 'black_rasp'}, {'spikes$', 'black_spike'},
    {'^curaga', 'white_curaga'}, {'^cura', 'white_cura'}, {'^full cure', 'white_fullcare'}, {'^cure', 'white_cure'},
    {'^reraise', 'white_reraise'}, {'^raise', 'white_raise'}, {'^arise', 'white_raise'}, {'^protect', 'white_protect'},
    {'^shell', 'white_shell'}, {'^haste', 'white_haste'}, {'^flurry', 'white_haste'}, {'^slow', 'white_slow'},
    {'^paralyze', 'white_paralyze'}, {'^silence', 'white_silence'}, {'^regen', 'white_regen'}, {'^refresh', 'white_refresh'},
    {'^banish', 'white_banish'}, {'^holy', 'white_holy'}, {'^dia', 'white_dia'}, {'^flash', 'white_flash'},
    {'^erase', 'white_erase'}, {'^poisona', 'white_paralyna'}, {'^paralyna', 'white_paralyna'}, {'^blindna', 'white_paralyna'},
    {'^silena', 'white_paralyna'}, {'^stona', 'white_paralyna'}, {'^viruna', 'white_paralyna'}, {'^cursna', 'white_paralyna'},
    {'^blink', 'white_blink'}, {'^aquaveil', 'white_aquaveil'}, {'^phalanx', 'white_phalanx'}, {'^bar', 'white_barstonr'},
    {'^boost', 'white_boost'}, {'^gain', 'white_gain'}, {'^auspice', 'white_auspice'}, {'^reprisal', 'white_reprisal'},
    {'^sacrifice', 'white_sacrific'}, {'^addle', 'white_addle'}, {'^repose', 'white_repose'}, {'^teleport', 'white_teleport'},
    {'^recall', 'white_recall'}, {'^sneak', 'white_sneak'}, {'^invisible', 'white_invisibl'}, {'^deodorize', 'white_deodoriz'},
    {'^inundation', 'white_inundati'}, {'^en', 'white_enrthund'},
}
G.HELIX = {[0] = 'black_fire', [1] = 'black_blizzard', [2] = 'black_aero', [3] = 'black_stone', [4] = 'black_thunder',
    [5] = 'black_water', [6] = 'white_holy', [7] = 'black_comet'}
function G.menu_icon(r)
    if not r then return nil end
    -- the icon as your magic menu draws it: the game's icon on an orb of the spell's element, with its tier numeral (img/spells/<id>.png)
    if G.spell_map == nil then
        local f = loadfile(IMG .. 'spells/map.lua')
        local ok, t = pcall(f or error)
        G.spell_map = ok and type(t) == 'table' and t or false
    end
    local n = G.spell_map and r.id and G.spell_map[r.id]
    local own = n and (IMG .. 'spells/' .. n .. '.png')
    if own and windower.file_exists(own) then return own end
    local f = G.MENU_TYPE[r.type]
    local n = (r.en or ''):lower()
    if not f and n:find('helix') then f = r.element and ('helix_' .. r.element)   -- a helix: its element's icon with the helix HP badge
    elseif not f and (r.type == 'BlackMagic' or r.type == 'WhiteMagic') then
        for _, m in ipairs(G.MENU_ICONS) do if n:find(m[1]) then f = m[2]; break end end
    end
    local xn = f and f:match('^xiv:(%d+)$')       -- XivParty's debuff icon instead (Poison)
    local path = f and (xn and (R.XV.path(tonumber(xn)) or (XIV_ICONS .. xn .. '.png')) or (IMG .. 'menu/' .. f .. '.png'))
    if path and windower.file_exists(path) then return path end
end
function G.pact_spell_icon(name)
    if not name then return nil end
    if not G.spell_by_name then
        G.spell_by_name = {}
        for id, sp in pairs(res.spells) do
            if sp.en and (sp.type == 'BlackMagic' or sp.type == 'WhiteMagic') then G.spell_by_name[sp.en:lower()] = id end
        end
    end
    local sid = G.spell_by_name[name:lower()]
    return sid and G.spell_icon(sid)
end
function G.spell_icon(sid, heal)
    local key = sid .. (heal and 'h' or '')
    local c = G.spell_icons[key]
    if c ~= nil then return c or nil end
    local r = res.spells[sid]
    local own = r and (G.own_icon(r.en, r.type) or G.menu_icon(r))
    if own then G.spell_icons[key] = own; return own end
    local bid = r and r.status
    if not bid and r and r.type == 'Geomancy' and (r.en or ''):find('^Geo%-') then       -- Geo-X: Indi-X's icon
        G.indi = G.indi or {}
        local want = 'Indi-' .. r.en:sub(5)
        if G.indi[want] == nil then
            G.indi[want] = false
            for _, sp in pairs(res.spells) do if sp.en == want then G.indi[want] = sp.status or false; break end end
        end
        bid = G.indi[want] or nil
    end
    if not bid and r then
        local n = (r.en or ''):lower()
        if heal or n:find('^cur') then bid = 42
        elseif n:find('^stoneskin') then bid = 37
        elseif r.element and EN_ICON[r.element] and (r.type == 'BlackMagic' or r.type == 'BlueMagic' or r.skill == 36 or n:find('^banish') or n:find('^holy')) then bid = EN_ICON[r.element] end
    end
    local p = bid and R.icon(bid, DEBUFF and DEBUFF[bid] or false) or false     -- (a debuff: XivParty's solid icon, as on the bars)
    G.spell_icons[key] = p or false
    return p or nil
end
-- a monster's move as a little moving picture: AzureBook's clips of the Blue Magic it teaches (rendered from
-- the game's own models), found by the move's name; nil when there is none
G.clips = {}
function G.clip_of(name)
    if not name or st.move_clips == false or D.away then return nil end
    local c = G.clips[name]
    if c == nil then
        local dir = windower.addon_path .. '../AzureBook/skills/' .. name:gsub('[^%w]+', '_'):gsub('^_+', ''):gsub('_+$', '') .. '/'
        local frames = {}
        for k = 0, 63 do
            local f = ('%s%02d.png'):format(dir, k)
            if windower.file_exists(f) then frames[#frames + 1] = f else break end
        end
        c = #frames > 0 and {frames = frames, key = name} or false
        G.clips[name] = c
    end
    return c or nil
end
D.clip_of = G.clip_of                               -- (1.92.6 for the code before G exists)
local function hide_clip(u) for _, p in pairs(u.clip or {}) do p:hide() end; u.clip_key = nil end
-- the "doing" line: icon and text together, centred on cx
local function action_line(u, a, cx, cy, is, fa, k, show_result, under_ok)
    local line, icon = nil, nil
    if a then
        a._under, a._res2 = nil, nil
        local c = ELEMENT[a.el] or WHITE
        local heal = a.heal and not a.fail
        if heal then c = {120, 235, 130} end           -- a heal: all of it green (name, target and amount)
        if a.done and not heal then c = a.fail and GREY or {math.floor(c[1] * 0.7 + 60), math.floor(c[2] * 0.7 + 60), math.floor(c[3] * 0.7 + 60)} end
        line = cs(c) .. a.text .. '\\cr'
        if a.fail then line = line .. cs(GREY) .. ' (' .. (a.why or 'Interrupted') .. ')\\cr' end
        if a.target then
            local tn = D.anon(a.target, a.tid) or a.target
            if (st.cast_look or 'tag') == 'classic' then line = line .. cs(heal and c or WHITE) .. ' > ' .. tn .. '\\cr'
            elseif not a.done and under_ok then a._under = tn       -- shown under the name, in the chosen look
            elseif a.done and under_ok then                           -- (on the row under the name: below)
            else line = line .. cs(GREY) .. ' on ' .. '\\cr' .. cs(heal and c or WHITE) .. tn .. '\\cr' end
        end
        if under_ok and a.done and (st.cast_look or 'tag') ~= 'classic' then
            -- boxed: the name alone on top; who it hit and what it did on the row under it
            local tgt = ''
            if a.target then
                tgt = cs(GREY) .. 'on ' .. '\\cr' .. cs(heal and c or WHITE) .. (D.anon(a.target, a.tid) or a.target) .. '\\cr'
            end
            if show_result and a.result then
                local rs = a.result.raw and a.result.s or (cs(a.result.c) .. a.result.s .. '\\cr')
                if a.result.icon then
                    a._res2 = {raw = true, s = tgt .. (tgt ~= '' and '  ' or '') .. rs, icon = a.result.icon, bad = a.result.bad, tail = a.result.tail}
                else
                    local plain = (a.result.s or ''):gsub('\\cs%b()', ''):gsub('\\cr', ''):lower()
                    local kind = (plain:find('resist') or plain:find('miss') or plain:find('no effect')) and 'miss'
                        or (a.result.heal and 'heal') or 'hit'
                    do                                    -- "Resist", "Miss": the first letter after any colour codes
                        local i = 1
                        while rs:sub(i, i + 2) == '\\cs' do local j = rs:find(')', i, true); if not j then break end; i = j + 1 end
                        local ch = rs:sub(i, i)
                        if ch:match('%l') then rs = rs:sub(1, i - 1) .. ch:upper() .. rs:sub(i + 1) end
                    end
                    a._res2 = {raw = true, s = tgt, pop = rs, t0 = a.start or os.clock(), kind = kind}
                end
            elseif tgt ~= '' then
                a._res2 = {raw = true, s = tgt}
            end
        elseif show_result and a.result then
            line = line .. '  ' .. (a.result.raw and a.result.s or (cs(a.result.c) .. a.result.s .. '\\cr'))
        end
        local img = (type(a.el) == 'number' and a.el <= 7) and tostring(a.el) or ((a.el == 'tp' or a.el == 'item') and a.el or nil)
        icon = img and (IMG .. 'elements/' .. img .. '.png')
        local si = a.sid and G.spell_icon(a.sid, heal)
        if si then icon = si end
        if a.el == 'tp' and a.who and G.AVATARS[a.who] then
            -- a Blood Pact named like a spell (Tornado II, Fire IV...): that spell's menu icon; others: the avatar
            icon = G.pact_spell_icon(a.text) or G.own_icon(a.who) or icon
        end
    end
    return line, icon
end
local function hide_look(u)
    if not u.tag_bg then return end
    u.tag_bg:hide(); u.cb_bg:hide(); u.cb_fill:hide()
    for i = 1, 4 do u.tag_edge[i]:hide() end
    for i = 1, 5 do u.mark[i]:hide() end
end
local function hide_frame(u) u.act_bg:hide(); for i = 1, 4 do u.act_edge[i]:hide() end; u.verb:hide(); u.dots:hide(); hide_look(u) end
-- the POW pop (as in Segments): something starts casting or readying and its box bursts out a bit
-- bigger, then settles back to its normal size
local POP_TIME = 0.45
G.popping = false
local function pop_of(a, now)
    if not a or a.done or not a.start then return 1 end
    local u = (now - a.start) / POP_TIME
    if u < 0 or u >= 1 then return 1 end
    G.popping = true
    if u < 0.25 then return 0.4 + 0.75 * math.sin(math.pi / 2 * u / 0.25) end
    if u < 0.4 then return 1.15 - (u - 0.25) end
    return 1
end
local function hide_res(u) u.res_icon:hide(); u.res_tail:hide() end
-- "+", the effect's icon, then the rest ("3/4  resist 1"), starting at x; returns the width used
local function put_res(u, r, x, y, fs)
    local is = U.round(fs * 1.5)
    local p = u.res_icon
    local path = r.icon == 'item' and (IMG .. 'elements/item.png') or R.icon(r.icon, r.bad)   -- an item used: the item sign
    local w = 0
    if path then
        p:path(path); p:pos(U.round(x), U.round(y + (fs * 1.55 - is) / 2)); p:size(is, is); p:alpha(255); p:show()
        w = is + U.round(fs * 0.2)
    else
        p:hide()
    end
    local o = u.res_tail
    local tail = r.tail or ''
    if not path then local b = res.buffs[r.icon]; tail = cs({120, 235, 130}) .. (b and (b.en or b.english) or '') .. '\\cr' .. tail end
    if tail ~= '' then
        o:font(st.font); o:size(fs); o:color(235, 235, 235); o:text(tail); o:show()
        o:pos(U.round(x + w), U.round(y))
        w = w + width_of(o, fs, false)
    else
        o:hide()
    end
    return w
end
-- the height of the "doing" area: the icon, or the name with "readies . . ." under it
local function line_h(is, fa) return math.max(is, U.round(fa * 1.55 + U.round(fa * 0.8) * 1.45 + fa * 0.3)) end   -- (room for the tag's edge)
-- damage landing: G.hit (0 to 1) is set just before put_line while it plays
G.hit = nil
local HIT_TIME = 0.5
local function hit_of(a, now)
    if not (a and a.done and a.result and a.result.dmg) then return nil end
    local h = (now - a.start) / HIT_TIME
    if h < 0 or h >= 1 then return nil end
    G.popping = true                                   -- keep redrawing quickly while it plays
    return h
end
local function put_line(u, line, icon, dim, cx, cy, is, fa, k, framed, verb, result, inline_res)
    local hit = G.hit
    G.hit = nil
    if not line then hide_clip(u); u.act:hide(); u.act_icon:hide(); if u.act_icon2 then u.act_icon2:hide() end; u.res_pop:hide(); if u.arr_l then u.arr_l:hide(); u.arr_r:hide() end; G.arrows = nil; hide_frame(u); hide_res(u); u.slash:hide(); u.slash_tail:hide(); G.look = nil; return end
    local look = G.look                              -- {target=, el colour, heal, start, cast, verb}: drawn under the name
    G.look = nil
    local clip = G.clip                              -- a monster's move: its moving picture instead of the icons
    G.clip = nil
    if not framed then clip = nil end
    local clip_h = clip and math.max(line_h(is, fa), U.round(fa * 2.8)) or 0
    local clip_w = clip and U.round(clip_h * 176 / 112) or 0
    if clip then icon = nil end
    if not (framed and verb) then look = nil end
    if look then verb = nil end                      -- the look takes the place of "casting . . ."
    if not look then hide_look(u) end
    local o = u.act
    o:font(st.font); o:size(fa); o:color(235, 235, 235); o:text(line); o:show()
    local tw = width_of(o, fa, false)
    local sp = icon and (is + U.round(5 * k)) or (clip and (clip_w + U.round(4 * k))) or 0
    -- an effect icon (and what follows it) at the end of the line: its room, as it was last drawn
    local extra = inline_res and ((u._inl_w or fa * 1.8) + U.round(fa * 0.15)) or 0
    local two = framed and icon and true or false     -- boxed lines: the icon on both sides of the name
    local spw = two and sp * 2 or sp
    local left = U.round(cx - (spw + tw + extra) / 2)
    local off2 = ((icon and not two) or clip) and sp / 2 or 0   -- where rows under the name centre
    local ub = nil                                    -- what the row under the name covers: {x0, x1, y1}
    verb = framed and verb or nil
    if look and framed then verb = nil end            -- (1.92.10) the chosen look (tag, chevrons, cast bar) instead of "casting . . ."
    result = framed and not verb and result or nil
    local under = verb or result or look            -- a second line under the name
    local ch = under and line_h(is, fa) or is
    local arrows = G.arrows
    G.arrows = nil
    local function draw_arrows(x0, x1, y0, y1, col)
        if not u.arr_l then return end
        if not arrows then u.arr_l:hide(); u.arr_r:hide(); return end
        local now = os.clock()
        local pulse = 0.5 + 0.5 * math.sin(now * 6)
        local fz = math.max(8, U.round(fa * 1.1))
        local al = U.round(120 + 135 * pulse)
        local push = U.round(3 * k * pulse)              -- they breathe in towards the words and out again
        local ty = U.round((y0 + y1) / 2 - fz * 0.8)
        local gap = U.round(10 * k)
        for i, o in ipairs({u.arr_l, u.arr_r}) do
            o:font(st.font); o:size(fz); o:color(col[1], col[2], col[3]); o:alpha(al); o:stroke_alpha(al)
            o:text(i == 1 and '>' or '<'); o:show()
        end
        local aw = width_of(u.arr_l, fz, true)
        u.arr_l:pos(U.round(x0 - gap - aw + push), ty)
        u.arr_r:pos(U.round(x1 + gap - push), ty)
        G.popping = true
    end
    local function draw_frame()
        do
            local x0, x1, y1 = left, left + U.round(spw + tw + extra), cy + ch
            if ub then x0, x1, y1 = math.min(x0, ub[1]), math.max(x1, ub[2]), math.max(y1, ub[3]) end
            draw_arrows(x0, x1, cy, y1, G.arrow_c or {255, 215, 120})
            G.arrow_c = nil
        end
        if not framed then hide_frame(u); return end
        if (st.act_frame or 'clear') == 'clear' then              -- no box: just the words (they have an outline)
            u.act_bg:hide(); for i = 1, 4 do u.act_edge[i]:hide() end
            return
        end
        -- an opaque box with a theme-coloured border, so it reads on any background; wide and tall enough
        -- for the name and for whatever is under it
        local px, py = U.round(7 * k), U.round(3 * k)
        local bw = math.max(1, U.round(1.5 * k))
        local x0, x1, y1 = left, left + U.round(spw + tw + extra), cy + ch
        if ub then x0, x1, y1 = math.min(x0, ub[1]), math.max(x1, ub[2]), math.max(y1, ub[3]) end
        local fx, fy = x0 - px, cy - py
        local fw, fh = (x1 - x0) + px * 2, (y1 - cy) + py * 2
        local bg = st.bg
        box_at(u.act_bg, fx, fy, fw, fh, {math.floor(bg[1] * 0.5 + 6), math.floor(bg[2] * 0.5 + 6), math.floor(bg[3] * 0.5 + 8)}, 240)
        local c = st.border or st.btn_on
        if hit then c = {255, 70, 60} end                -- the border flashes red as the hit lands
        box_at(u.act_edge[1], fx, fy, fw, bw, c, 255); box_at(u.act_edge[2], fx, fy + fh - bw, fw, bw, c, 255)
        box_at(u.act_edge[3], fx, fy + bw, bw, fh - bw * 2, c, 255); box_at(u.act_edge[4], fx + fw - bw, fy + bw, bw, fh - bw * 2, c, 255)
    end
    o:pos(left + sp, under and cy or (cy + U.round((is - fa * 1.55) / 2)))
    if result then
        -- what it did (damage, hits, misses...), centred under the name
        local fv = U.round(fa * 0.85)
        local v = u.verb
        local txt = result.raw and result.s or (cs(result.c) .. result.s .. '\\cr')
        v:font(st.font); v:size(fv); v:color(235, 235, 235); v:italic(false); v:text(txt); v:show()
        local vw = width_of(v, fv, false)
        local extra = 0
        if result.icon then          -- room for the icon and what follows it: measured as it was last drawn
            extra = (u._res_w or (fv * 1.8))
        end
        local vy = cy + U.round(fa * 1.5)
        if result.s == '' then v:hide(); vw = 0 end
        if result.pop then extra = 0 end
        -- the result on its own, animated: it drops in big and settles; a resist or miss shakes
        local pw, gap, fp = 0, 0, U.round(fa * 0.95)
        local q = u.res_pop
        local ry = vy                                  -- the result's own row: under the target's name
        if result.pop then
            q:font(st.font); q:size(fp); q:text(result.pop)
            pw = width_of(q, fp, true)
            if vw > 0 then ry = vy + U.round(fv * 1.45) end
        else
            q:hide()
        end
        local vx = U.round(cx - (vw + extra) / 2 + off2)
        v:pos(vx, vy)
        local px0 = U.round(cx - pw / 2 + off2)
        ub = {math.min(vx, px0), math.max(U.round(vx + vw + extra), px0 + U.round(pw)), (result.pop and ry + U.round(fp * 1.5)) or (vy + U.round(fv * 1.45))}
        if result.icon then u._res_w = put_res(u, result, vx + vw + U.round(fv * 0.15), vy, fv) else hide_res(u) end
        if result.pop then
            local age = os.clock() - (result.t0 or 0)
            local sc = 1      -- (1.92.44) one size: it was set to two sizes each frame of its first 0.14 s, a font rebuilt each frame
            local fz = U.round(fp * sc)
            local dx, dy = 0, 0
            if age < 0.22 then dy = -U.round(10 * k * (1 - age / 0.22)) end
            if result.kind == 'miss' and age < 0.5 then dx = U.round(math.sin(age * 45) * 3 * k * (1 - age / 0.5)) end
            if age < 0.6 then G.popping = true end
            local al = 255
            if result.kind == 'miss' then al = U.round(150 + 105 * (0.5 + 0.5 * math.cos(age * 7))); G.popping = true end   -- a resist pulses
            q:size(fz); q:alpha(al); q:stroke_alpha(al); q:show()
            local grow = (width_of(q, fz, true) - pw) / 2
            q:pos(U.round(px0 - grow + dx), U.round(ry - (fz - fp) * 0.75 + dy))
        end
        u.dots:hide()
    elseif verb then
        hide_res(u); u.res_pop:hide()
        -- "readies" (or casting / using) under the name, centred, with . . . coming and going after it
        local fv = U.round(fa * 0.8)
        local vy = cy + U.round(fa * 1.5)
        local v = u.verb
        v:font(st.font); v:size(fv); v:color(200, 200, 210); v:italic(true); v:text(verb); v:show()
        local vw = width_of(v, fv, false)
        local vx = U.round(cx - vw / 2 + off2)
        v:pos(vx, vy)
        ub = {vx, U.round(vx + vw + fv * 1.3), vy + U.round(fv * 1.45)}
        local d = u.dots
        local n = math.floor(os.clock() * 3) % 4
        d:font(st.font); d:size(fv); d:color(200, 200, 210); d:text(n > 0 and (' .'):rep(n) or ' '); d:show()
        d:pos(vx + U.round(vw), vy)
    elseif look then
        hide_res(u); u.dots:hide(); u.res_pop:hide()
        local fv = U.round(fa * 0.8)
        local vy = cy + U.round(fa * 1.5)
        local mid = U.round(cx + off2)
        local col = look.c
        local now = os.clock()
        local v = u.verb
        v:font(st.font); v:size(fv); v:italic(false)
        if look.style == 'chevrons' then
            -- three chevrons light up one after another, then the target
            hide_look(u)
            local n = math.floor(now * 6) % 4
            local t = ''
            for i = 1, 3 do t = t .. cs(i <= n and col or {70, 70, 80}) .. '>' .. '\\cr' end
            t = t .. ' ' .. cs(look.heal and col or WHITE) .. look.target .. '\\cr'
            v:color(235, 235, 235); v:text(t); v:show()
            local vw = width_of(v, fv, false)
            v:pos(U.round(mid - vw / 2), vy)
            ub = {U.round(mid - vw / 2), U.round(mid + vw / 2), vy + U.round(fv * 1.45)}
        elseif look.style == 'bar' then
            -- the cast filling up over its cast time, and a small target mark before the name
            local tgt = look.target                     -- (1.92.10) nil: a cast on oneself, just the bar
            if tgt then v:color(225, 225, 230); v:text(tgt); v:show() else v:hide() end
            local vw = tgt and width_of(v, fv, false) or 0
            local ms = tgt and math.max(6, U.round(fv * 0.9)) or 0
            local gap = tgt and U.round(fv * 0.4) or 0
            local bh = math.max(2, U.round(fa * 0.22))
            local bw = math.max(U.round(fa * 6), U.round(vw + ms + gap))
            local by = vy - U.round(bh * 0.6)
            box_at(u.cb_bg, U.round(mid - bw / 2), by, bw, bh, {58, 38, 32}, 230)
            local p = 1
            if look.cast and look.cast > 0 then p = U.clamp((now - look.start) / look.cast, 0, 1)
            else p = 0.5 + 0.5 * math.sin(now * 5) end   -- no cast time known: it breathes instead
            box_at(u.cb_fill, U.round(mid - bw / 2), by, math.max(1, U.round(bw * p)), bh, col, 255)
            local tx = U.round(mid - (ms + gap + vw) / 2)
            local my = vy + U.round((fv * 1.55 - ms) / 2) + U.round(bh * 0.4)
            local th = math.max(1, U.round(ms / 6))
            local red = {255, 106, 90}
            box_at(u.mark[1], tx, my, ms, th, red); box_at(u.mark[2], tx, my + ms - th, ms, th, red)
            box_at(u.mark[3], tx, my, th, ms, red); box_at(u.mark[4], tx + ms - th, my, th, ms, red)
            local d = math.max(1, U.round(ms / 4))
            box_at(u.mark[5], tx + U.round((ms - d) / 2), my + U.round((ms - d) / 2), d, d, red)
            if not tgt then for i = 1, 5 do u.mark[i]:hide() end end          -- (1.92.10) no one's name: no mark either
            v:pos(tx + ms + gap, vy + U.round(bh * 0.4))
            ub = {math.min(U.round(mid - bw / 2), tx), math.max(U.round(mid + bw / 2), U.round(tx + ms + gap + vw)), vy + U.round(bh * 0.4 + fv * 1.45)}
            u.tag_bg:hide(); for i = 1, 4 do u.tag_edge[i]:hide() end
        else
            -- the target in a tag whose edge glows in the spell's colour, pulsing
            v:color(255, 255, 255); v:text(look.target); v:show()
            local vw = width_of(v, fv, false)
            local px, py = U.round(fv * 0.6), U.round(fv * 0.12)
            local tw2, th2 = U.round(vw) + px * 2, U.round(fv * 1.5) + py * 2
            local tx, ty = U.round(mid - tw2 / 2), vy - py
            local pulse = 0.5 + 0.5 * math.sin(now * 6)
            box_at(u.tag_bg, tx, ty, tw2, th2, {math.floor(col[1] * 0.18 + 12), math.floor(col[2] * 0.18 + 10), math.floor(col[3] * 0.18 + 10)},
                (st.act_frame or 'clear') == 'clear' and 150 or 245)
            local e = math.max(1, U.round(1.5 * k))
            local ea = U.round(150 + 105 * pulse)
            box_at(u.tag_edge[1], tx, ty, tw2, e, col, ea); box_at(u.tag_edge[2], tx, ty + th2 - e, tw2, e, col, ea)
            box_at(u.tag_edge[3], tx, ty + e, e, th2 - e * 2, col, ea); box_at(u.tag_edge[4], tx + tw2 - e, ty + e, e, th2 - e * 2, col, ea)
            v:pos(tx + px, vy)
            ub = {tx, tx + tw2, ty + th2}
            u.cb_bg:hide(); u.cb_fill:hide(); for i = 1, 5 do u.mark[i]:hide() end
        end
        G.popping = true                              -- keep redrawing while it animates
    elseif inline_res then
        -- one-line boxes (your actions bar): the icon and the rest right after the text
        u.verb:hide(); u.dots:hide(); u.res_pop:hide()
        u._inl_w = put_res(u, inline_res, left + sp + tw + U.round(fa * 0.15), cy + U.round((is - fa * 1.55) / 2), fa)
    else
        u.verb:hide(); u.dots:hide(); hide_res(u); u.res_pop:hide()
    end
    draw_frame()
    local iy = under and (cy + U.round((fa * 1.55 - is) / 2)) or (cy + U.round((ch - is) / 2))   -- level with the name
    if icon then
        local p = u.act_icon
        p:pos(left, iy); p:size(is, is); G.tex(p, icon, dim and 170 or 255)
    else
        u.act_icon:hide()
    end
    if clip then
        -- the clip, left of the words: every frame stays loaded (shown see-through) so it plays without flashing
        u.clip = u.clip or {}
        local now = os.clock()
        local new = u.clip_key ~= clip.key
        if new then u.clip_key, u.clip_t0 = clip.key, now end
        local n = #clip.frames
        local fi = math.floor((now - u.clip_t0) * 14) % n + 1
        local ready = now - u.clip_t0 > 0.3                 -- (1.93.4) a moment to load the pictures first (0.12 s was too short for 55)
        local cx0, cy0 = left, cy + U.round((math.max(ch, (ub and ub[3] or cy + ch) - cy) - clip_h) / 2)
        for i = 1, math.max(n, #u.clip) do
            local p = u.clip[i]
            if i <= n then
                if not p then p = picture(); u.clip[i] = p end
                if new then p:path(clip.frames[i]) end
                p:pos(cx0, cy0); p:size(clip_w, clip_h)
                p:alpha((ready and i == fi) and (dim and 200 or 255) or 0); p:show()
            elseif p then p:hide() end
        end
        G.popping = true
    else
        hide_clip(u)
    end
    if two then
        local p = u.act_icon2
        p:pos(U.round(left + sp + tw + extra + 5 * k), iy); p:size(is, is); G.tex(p, icon, dim and 170 or 255)
    elseif u.act_icon2 then
        u.act_icon2:hide()
    end
    -- the hit: a bright red streak shoots through the line from left to right, a see-through trail behind it
    if hit then
        local x0, span = left - U.round(6 * k), spw + tw + extra + U.round(12 * k)
        local ly = U.round((under and cy or (cy + (is - fa * 1.55) / 2)) + fa * 0.8)
        local th = math.max(2, U.round(3 * k))
        local head = x0 + span * hit
        local tail0 = math.max(x0, head - span * 0.45)
        box_at(u.slash_tail, U.round(tail0), ly - math.floor(th / 2), math.max(1, U.round(head - tail0)), th, {255, 70, 60}, U.round(140 * (1 - hit * 0.5)))
        box_at(u.slash, U.round(head), ly - th, math.max(3, U.round(10 * k)), th * 2, {255, 225, 210}, 255)
    else
        u.slash:hide(); u.slash_tail:hide()
    end
end

-- HP bar styles (1.68). Picked in the settings (Bars > Look > HP Bar Style) or with //libra barstyle <name>.
-- classic: FocusTarget's thin bar. crystal: ten crystals that fill from the bottom and go dark as HP drops, a glint
-- running along them. cells: ten cells; one that empties cracks in two and falls away. trail: the HP lost stays
-- behind, white-hot for a moment, then red, and drains slowly down. gold: a gold frame with jewels at the ends and a
-- shining fill. divider (1.93): a rounded bar with a thin gold rim, under a gold line with a gem. ring: dots all round the name and bar, going out as HP drops. pulse: the classic bar, glowing and
-- pulsing at 25% or less (red and faster at 10%).
local BAR_STYLES = {{'classic', 'Classic'}, {'crystal', 'Crystals'}, {'cells', 'Breaking Cells'}, {'trail', 'Damage Trail'},
    {'gold', 'Gold Frame'}, {'divider', 'Gold Divider'}, {'ring', 'Ring'}, {'pulse', 'Low-HP Pulse'}}
G.BAR_STYLES = BAR_STYLES
-- (1.92.48) fonts to pick from (Look > Font): ones every Windows PC has. The game draws its own text from pictures in
-- its files, not from a Windows font, so it can't be used here; Trebuchet is the one the XIView UI mod puts in its
-- place, the closest look. Any other installed font: //libra font <name>
G.FONTS = {
    {'Trebuchet MS', 'Game-Style (Trebuchet)', 'Trebuchet MS: what the XIView UI mod uses for the game\'s own text'},
    {'Arial', 'Arial'}, {'Segoe UI', 'Segoe UI'}, {'Tahoma', 'Tahoma'}, {'Verdana', 'Verdana'}, {'Calibri', 'Calibri'},
    {'Candara', 'Candara'}, {'Corbel', 'Corbel'}, {'Franklin Gothic Medium', 'Franklin Gothic'},
    {'Consolas', 'Consolas', 'Every letter the same width: numbers and timers don\'t shift as they count'},
    {'Lucida Console', 'Lucida Console', 'Every letter the same width, like Consolas'}, {'Courier New', 'Courier New'},
    {'Georgia', 'Georgia'}, {'Cambria', 'Cambria'}, {'Palatino Linotype', 'Palatino'}, {'Book Antiqua', 'Book Antiqua'},
    {'Constantia', 'Constantia'}, {'Impact', 'Impact'},
}
function G.set_font(name)
    st.font = name
    S.save(); G.dirty = true
end
local function mix(c, m, f) return {math.floor(c[1] + (m[1] - c[1]) * f), math.floor(c[2] + (m[2] - c[2]) * f), math.floor(c[3] + (m[3] - c[3]) * f)} end
-- the piece a hit takes, coming off a bar (p: 0 to 1 over its time). "Chunk Effect" in the settings (Bars page) or
-- //libra chunk <name>: fall (it drops away, the default), split (cracks in two, the halves drift apart as they fall),
-- lightning (a bolt strikes it, it flashes white-blue and bursts into sparks), flame (it catches fire and burns away to
-- nothing, embers rising), shatter (it breaks into shards that fly out and fall), slash (a sword cut streaks across it
-- and the two halves slide apart along the cut, then fall). o1: the bar's own falling piece;
-- the other effects draw with a small pool of their own (holder.cfx).
-- (1.74) ice, wind, earth, water, light, dark: the other elements; impact (blunt: a punch), pierce (a stab);
-- azure (Blue Magic); skillchain; and "match": each hit gets the one that fits what did it (see D.hit_fx).
G.CHUNK_FX = {{'fall', 'Fall'}, {'match', 'Match The Attack'}, {'split', 'Split'}, {'shatter', 'Shatter'}, {'slash', 'Slash'},
    {'impact', 'Impact'}, {'pierce', 'Pierce'}, {'flame', 'Flame'}, {'ice', 'Ice'}, {'wind', 'Wind'}, {'earth', 'Earth'},
    {'lightning', 'Lightning'}, {'water', 'Water'}, {'light', 'Light'}, {'dark', 'Dark'}, {'azure', 'Azure (Blue Magic)'},
    {'skillchain', 'Skillchain'}, {'drain', 'Drain'}, {'breath', 'Breath'}, {'ultimate', 'Ultimate'},
    {'anim_drawn', 'Animated: Drawn'}, {'anim_game', 'Animated: Game Art'}, {'anim_mix', 'Animated: Mix'},
    {'anim_clip', 'Monster Move'}}
local CHUNK_LEN = {anim_drawn = 0.85, anim_game = 0.85, anim_mix = 0.85, anim_clip = 1.6, anim_spell = 1.5, fall = 0.6, split = 0.8, lightning = 0.7, flame = 0.9, shatter = 0.8, slash = 0.9, ice = 0.9, wind = 0.8,
    earth = 0.9, water = 1.0, light = 0.8, dark = 0.9, impact = 0.6, pierce = 0.7, azure = 1.0, skillchain = 0.9,
    drain = 1.0, breath = 0.9, ultimate = 1.2}
-- the kinds of hit Match The Attack tells apart, and the effect each gets unless you pick another (Hit Effects tab)
G.HIT_KINDS = {{'slash', 'Slashing'}, {'blunt', 'Blunt'}, {'pierce', 'Piercing'}, {'skillchain', 'Skillchain'},
    {'ultimate', 'Ultimate Weapons'}, {'breath', 'Breath Attacks'}, {'drain', 'Drain And Aspir'},
    {'fire', 'Fire'}, {'ice', 'Ice'}, {'wind', 'Wind'}, {'earth', 'Earth'}, {'thunder', 'Thunder'}, {'water', 'Water'},
    {'light', 'Light'}, {'dark', 'Dark'}, {'blue', 'Blue Magic'}}
-- (1.81) the full effects by default: skillchains play their skillchain, spells their element's animation by tier
-- (Meteor, Comet), Blue Magic the monster's move (AzureBook) or the Azure swirl; weapons, drains, breaths and ultimate
-- weapon skills their own
local KIND_FX = {slash = 'slash', blunt = 'impact', pierce = 'pierce', skillchain = 'anim_spell', ultimate = 'ultimate',
    breath = 'breath', drain = 'drain', fire = 'anim_spell', ice = 'anim_spell', wind = 'anim_spell', earth = 'anim_spell', thunder = 'anim_spell',
    water = 'anim_spell', light = 'anim_spell', dark = 'anim_spell', blue = 'anim_clip'}       -- (1.92.2) the elements: each spell's own effect
G.KIND_FX = KIND_FX
G.SPELL_KINDS = {skillchain = true, fire = true, ice = true, wind = true, earth = true, thunder = true, water = true, light = true, dark = true}
G.SPELL_PICK = {'anim_spell', "Spell's Own Effect"}     -- (1.92.2) only offered for the magic kinds; without its own effect: the element's animation
-- when an animation can't play (no picture for that hit, or the pictures aren't unpacked yet): the drawn effect instead
G.BASIC_FX = {slash = 'slash', blunt = 'impact', pierce = 'pierce', skillchain = 'skillchain', ultimate = 'ultimate', breath = 'breath',
    drain = 'drain', fire = 'flame', ice = 'ice', wind = 'wind', earth = 'earth', thunder = 'lightning', water = 'water', light = 'light',
    dark = 'dark', blue = 'azure'}
function G.kind_fx(kind) return (type(st.match) == 'table' and st.match[kind]) or KIND_FX[kind] or 'fall' end
function G.chunk_len(fx) return CHUNK_LEN[fx or st.chunk_fx or 'fall'] or 0.6 end
local ELEM_COL = {[0] = {255, 110, 40}, [1] = {150, 225, 255}, [2] = {120, 240, 150}, [3] = {205, 155, 85}, [4] = {200, 150, 255},
    [5] = {80, 150, 255}, [6] = {255, 245, 200}, [7] = {160, 80, 210}}
local FX_ELEM = {flame = 0, ice = 1, wind = 2, earth = 3, lightning = 4, water = 5, light = 6, dark = 7,
    fire = 0, thunder = 4}
-- the demo (//libra demo bars) with "Match The Attack": each hit a different kind, in turn
local DEMO_KINDS = {'slash', 'blunt', 'pierce', 'fire', 'ice', 'wind', 'earth', 'thunder', 'water', 'light', 'dark', 'blue',
    'skillchain', 'drain', 'breath', 'ultimate'}
function G.drop_kind(dr, id, now)
    if dr.nm == nil and D.demo_mo then local _, _, _, round = D.mo_step(dr.t0 or now); dr.nm = round % 2 == 1 end
    if dr.nm == nil then                                -- a notorious monster: its killing blow is bigger (1.78)
        local mb = id and windower.ffxi.get_mob_by_id(id)
        local _, nm = D.job_of(mb and mb.name or (D.demo and 'Demo Bztavian') or '', D.demo)
        dr.nm = nm and true or false
    end
    if dr.fx then return dr.fx end
    if D.away then dr.fx = 'fall'; return 'fall' end      -- (a window you're not in: no effects)
    local pick = st.chunk_fx or 'fall'
    if pick ~= 'match' then dr.fx = pick; return pick end
    if D.demo then
        local n = math.floor((dr.t0 - (D.demo_t0 or 0)) / 1.1)
        local kind = DEMO_KINDS[n % #DEMO_KINDS + 1]
        dr.kind, dr.fx = kind, G.kind_fx(kind)
        dr.crit = (n % 5 == 3) or nil
        dr.mb = (FX_ELEM[kind] and n % 3 == 0) or nil
        dr.el = FX_ELEM[kind] or (kind == 'breath' and (n % 8)) or nil
        dr.mp = kind == 'drain' and n % 2 == 1 or nil
        dr.an = G.demo_an(kind, n, dr.el)
        if kind == 'blue' then dr.bm = G.DEMO_BM[n % #G.DEMO_BM + 1] end
        local dsn = G.DEMO_SN[kind] and G.DEMO_SN[kind][n % 2 + 1]                  -- (1.92) a real spell's own effect
        if dsn and dr.fx == 'anim_spell' and G.spell_clip(dsn) then dr.sn = dsn
        elseif dr.fx == 'anim_spell' then dr.fx = 'anim_mix' end
        return dr.fx
    end
    local best
    for _, h in ipairs(D.hits[id] or {}) do
        if not h.heal and h.fx and h.t >= dr.t0 - 1.2 and h.t <= dr.t0 + 0.4 and (not best or h.n > best.n) then best = h end
    end
    if best then
        dr.kind, dr.fx, dr.crit, dr.mb, dr.el, dr.mp, dr.an, dr.bm = best.fx, G.kind_fx(best.fx), best.crit, best.mb, best.el, best.mp, best.an, best.bm
        -- (1.92) a spell with its own effect plays that instead of its element's animation
        local own = dr.fx == 'anim_spell' or (best.fx == 'drain' and dr.fx == 'drain')
        if best.sn and own and G.spell_clip(best.sn) then dr.fx, dr.sn = 'anim_spell', best.sn
        elseif dr.fx == 'anim_spell' then dr.fx = 'anim_mix' end
        return dr.fx
    end
    if now - dr.t0 > 0.15 then dr.fx = 'fall'; return 'fall' end     -- (nothing known about it: the plain one)
    return 'fall'
end
-- (1.80) click sounds, like AutoWS's: the junction sound for a choice or switching something on, the removal sound
-- (AzureBook's) for switching it off or taking it away
function G.snd(off)
    if st and st.sound_on == false then return end
    local f = windower.addon_path .. 'sounds/' .. (off and 'remove.wav' or 'click.wav')
    if windower.file_exists(f) then windower.play_sound(f) end
end
-- (1.77) Animated effects: short picture animations (16 frames) played over the piece, from fx/<style>/<key>/01-16.png.
-- Those come packed in fx_pack.bin and are unpacked into fx/ the first time Libra loads (one character does it; the others
-- wait for it). Each animation's 16 pictures stay loaded and see-through, and only the frame due is shown, so nothing flashes;
-- they're shared by every bar (up to 6 of the same one playing at once, e.g. one -ga spell on six monsters).
do
local ELN = D.ELN
local ANIM_N = 16
local FX_DIR = windower.addon_path .. 'fx/'
local FX_MARK = FX_DIR .. 'ready_6.txt'         -- (2: with the Blue Magic animation; 3: the enfeebles' own effects; 4: every spell's own effect and the debuffs' burst and smoke; 5: buffs too; 6: skillchains. A new pack unpacks again)
G.fx_ok = windower.file_exists(FX_MARK)
local AN = {}
G.AN = AN                                               -- (1.92.33) for //libra perf (AN is local to this block)
G.DEMO_BM = {'Head Butt', 'Sudden Lunge', 'Tenebral Crush', 'Sinker Drill', 'Bilgestorm', 'Delta Thrust', 'Glutinous Dart'}
function G.demo_an(kind, n, el)
    if kind == 'skillchain' then return ({'light', 'darkness', 'fusion', 'fragmentation', 'distortion', 'gravitation', 'sp_fire', 'sp_ice'})[n % 8 + 1] end
    if kind == 'fire' and n % 5 == 4 then return 'meteor' end
    if kind == 'dark' and n % 5 == 4 then return 'comet' end
    for _, e in pairs(ELN) do if e == kind then return 'sp_' .. e .. (n % 2 == 0 and '_big' or '') end end
    if kind == 'blue' then return 'azure' end
    if kind == 'breath' then return 'sp_' .. (ELN[el or (n % 8)] or 'fire') end
    return nil
end
-- (1.92.20) an animation frame that's see-through is switched off, not just made clear: Windower draws every picture
-- that's on, clear or not, every frame, and the preloaded animations are well over a thousand pictures. A new frame
-- stays on for its first second (its picture loads meanwhile, so the first hit doesn't start late), then goes off
-- whenever it's clear and back on when it plays.
function G.anim_vis(pic)
    local al = pic.alpha
    pic._on_t = os.clock()
    pic.alpha = function(self, a, ...)
        if a ~= nil then
            if a > 0 then self:show() elseif os.clock() - self._on_t > 1 then self:hide() end
        end
        return al(self, a, ...)
    end
    return pic
end
local function anim_set(style, key, holder, now, frames)
    -- (1.92.28) no animation for this one (e.g. every copy of an enfeeble's clip is busy over other heads and the
    -- fallback has no key): play nothing this frame instead of erroring
    if not style or not key then return nil end
    local full = style .. '/' .. key
    local kept = D.scene.on and '*' .. full or full
    local list = AN[kept]
    if not list then list = {}; AN[kept] = list end
    if holder then
        for _, a in ipairs(list) do if a.owner == holder then return a end end
        for _, a in ipairs(list) do if not a.owner or now - a.last > 0.25 then a.owner = holder; G.warm_flush(a); return a end end
    elseif list[1] then return list[1] end
    if #list >= 6 then return nil end
    local a = {pics = {}, paths = {}, t_load = now, last = now, owner = holder}
    -- (1.92.41) the one-picture-a-frame loading of 1.92.40 taken back out: loading was measured at ~20 ms, not the freeze
    for i = 1, frames and #frames or ANIM_N do
        local pic = picture()
        a.paths[i] = frames and frames[i] or ('%s%s/%02d.png'):format(FX_DIR, full, i)
        pic:path(a.paths[i]); pic:pos(0, 0); pic:size(8, 8); pic:alpha(0); pic:show()
        a.pics[i] = G.anim_vis(pic)
    end
    a.born = images._libra_n or 0
    a._ok = D.scene.on                         -- (in the scene a picture is there the moment it's asked for)
    list[#list + 1] = a
    return a
end
-- (1.92.40) load the next waiting picture (or all of one animation's, when it's needed now)
function G.warm_one(a, i)
    local pic = a.pics[i]
    if pic then pic:path(a.paths[i]); pic._on_t = os.clock(); pic:show() end
end
function G.warm_flush(a)
    if not a.warm then return end
    for _, i in ipairs(a.warm) do G.warm_one(a, i) end
    a.warm = nil
    if a.t_load > os.clock() then a.t_load = os.clock() end
    a._ok, a._dn = nil, 0
end
function G.warm_step()
    local q = G.warmq
    if not q or #q == 0 then return end
    local a = q[1]
    if not a.warm or #a.warm == 0 or not a.pics[1] then a.warm = nil; table.remove(q, 1); return end
    G.warm_one(a, table.remove(a.warm, 1))
    if #a.warm == 0 then a.warm = nil; table.remove(q, 1) end
end
local function anim_free(holder)
    local a = holder.anim
    if a then
        for _, pic in ipairs(a.pics) do pic:alpha(0) end
        if a.old then for _, pic in ipairs(a.old) do pic:destroy() end a.old = nil end      -- (1.81.1)
        if a.owner == holder then a.owner = nil end
        holder.anim = nil
    end
end
-- the animations the current picks can play, loaded ahead so the first one doesn't miss its start
local function anim_keys_for(kind)
    if kind == 'skillchain' then return {'light', 'darkness', 'fusion', 'fragmentation', 'distortion', 'gravitation', 'sp_fire', 'sp_ice',
        'sp_wind', 'sp_earth', 'sp_thunder', 'sp_water', 'sp_light', 'sp_dark'} end
    if kind == 'blue' then return {'azure'} end
    if kind == 'breath' then local t = {}; for _, e in pairs(ELN) do t[#t + 1] = 'sp_' .. e end return t end
    for _, e in pairs(ELN) do
        if e == kind then
            local t = {'sp_' .. e, 'sp_' .. e .. '_big'}
            if e == 'fire' then t[3] = 'meteor' elseif e == 'dark' then t[3] = 'comet' end
            return t
        end
    end
    return {}
end
function G.anim_preload(now)
    if not G.fx_ok then return end
    local want = {}
    for _, kd in ipairs(G.HIT_KINDS) do
        local f = (st.chunk_fx == 'match' or (W and W.open)) and G.kind_fx(kd[1]) or st.chunk_fx
        if f == 'anim_clip' or f == 'anim_spell' then f = 'anim_mix' end        -- (its stand-in when a spell has no clip)
        if type(f) == 'string' and f:sub(1, 5) == 'anim_' then
            for _, key in ipairs(anim_keys_for(kd[1])) do want[f:sub(6) .. '/' .. key] = true end
        end
    end
    if type(st.moments) ~= 'table' or st.moments.stamp ~= false then           -- (1.90) enfeebles' element animations
        for e = 0, 7 do want['mix/sp_' .. D.ELN[e]] = true end
    end
    want['deb/land'], want['deb/puff'] = true, true          -- (1.92) debuffs landing and wearing off
    for full in pairs(want) do
        if not AN[full] then local style, key = full:match('^(%w+)/(.+)$'); anim_set(style, key, nil, now) end
    end
    -- (1.92.31) animations not played for 20 s are thrown away (their pictures deleted): every new spell's effect used
    -- to load 16 pictures and keep them for good, up to 6 copies, so a long fight piled up thousands of pictures.
    -- The first copy of each preloaded one stays, so the first hit still plays on time.
    for full, list in pairs(AN) do
        for i = #list, 1, -1 do
            local an = list[i]
            -- (1.92.40) the first copy stays 10 minutes (a spell cast again needn't load again); extra copies 20 s
            local idle = now - (an.last or 0)
            if (i == 1 and idle > 600 or i > 1 and idle > 20) and not (want[full] and i == 1) and not an.warm then
                if an.owner and an.owner.anim == an then an.owner.anim = nil end
                for _, pic in ipairs(an.pics) do pic:destroy() end
                if an.old then for _, pic in ipairs(an.old) do pic:destroy() end end
                table.remove(list, i)
            end
        end
        if #list == 0 then AN[full] = nil end
    end
    local t = os.clock()                                 -- (1.92.20) ones nobody is playing: switched off once loaded
    for _, list in pairs(AN) do
        for _, an in ipairs(list) do
            if not an.owner then
                for _, pic in ipairs(an.pics) do if pic._on_t and t - pic._on_t > 1 then pic:hide() end end
            end
        end
    end
end
-- unpacking fx_pack.bin, a few dozen files a frame. Only one character unpacks: the one that gets fx/lock (renaming onto a
-- file that's already there fails on Windows); the others wait for ready_1.txt
local UNP
function G.fx_unpack_step(now)
    if G.fx_ok then return end
    if not UNP then
        local f = io.open(windower.addon_path .. 'fx_pack.bin', 'rb')
        if not f then G.fx_ok = false; UNP = {gone = true}; return end
        local data = f:read('*a'); f:close()
        local parts = {data}                                     -- (1.92) the pack comes in parts (fx_pack_2.bin, _3...): joined back together
        for n = 2, 9 do
            local f2 = io.open(windower.addon_path .. 'fx_pack_' .. n .. '.bin', 'rb')
            if not f2 then break end
            parts[#parts + 1] = f2:read('*a'); f2:close()
        end
        data = table.concat(parts); parts = nil
        if not windower.dir_exists(FX_DIR) then windower.create_dir(FX_DIR) end
        local pl = windower.ffxi.get_player()
        local tmp = FX_DIR .. 'lock_' .. ((pl and pl.name) or '') .. tostring({}):gsub('%W', '') .. tostring(os.clock()):gsub('%W', '') .. '.tmp'
        local tf = io.open(tmp, 'w'); if tf then tf:write(tostring(os.time())); tf:close() end
        local mine = os.rename(tmp, FX_DIR .. 'lock') and true or false
        if not mine then os.remove(tmp) end
        UNP = {data = data, pos = (data:find('\n', 1, true) or 0) + 1, mine = mine, t0 = now, dirs = {}}
    end
    if UNP.gone then return end
    if not UNP.mine then                                    -- another character is unpacking: wait for it
        if windower.file_exists(FX_MARK) then G.fx_ok = true; UNP = nil
        elseif now - UNP.t0 > 60 then os.remove(FX_DIR .. 'lock'); UNP = nil end     -- it stopped: try again
        return
    end
    local d = UNP.data
    for _ = 1, 40 do
        local e = d:find('\n', UNP.pos, true)
        if not e then break end
        local line = d:sub(UNP.pos, e - 1)
        if line == 'END' then
            local mf = io.open(FX_MARK, 'w'); if mf then mf:write('ok'); mf:close() end
            os.remove(FX_DIR .. 'lock')
            G.fx_ok, UNP = true, {gone = true}
            return
        end
        local rel, len = line:match('^(.-)\t(%d+)$')
        len = tonumber(len)
        if not rel or not len then UNP = {gone = true}; os.remove(FX_DIR .. 'lock'); return end
        local dir = FX_DIR
        for part in rel:gmatch('([^/]+)/') do
            dir = dir .. part .. '/'
            if not UNP.dirs[dir] then if not windower.dir_exists(dir) then windower.create_dir(dir) end; UNP.dirs[dir] = true end
        end
        local of = io.open(FX_DIR .. rel, 'wb')
        if of then of:write(d:sub(e + 1, e + len)); of:close() end
        UNP.pos = e + len + 1
    end
end
windower.register_event('prerender', function()
    local now = os.clock()
    if not G.fx_ok then return G.fx_unpack_step(now) end
    if not st then return end
    if not G.anim_t or now - G.anim_t > 1 then G.anim_t = now; G.anim_preload(now) end
    -- (1.81.3) An animation is put away by the bar it plays on, when that bar is drawn after the animation's end. A bar that
    -- stops being drawn in the middle of one (its monster died or left the list) never did that, and the frame it was at
    -- stayed on the screen for good, like a little flame. One that nobody has drawn for a moment is put away here
    for _, list in pairs(AN) do
        for _, a in ipairs(list) do
            if a.owner and now - a.last > 0.3 then
                for _, pic in ipairs(a.pics) do pic:alpha(0) end
                if a.old then for _, pic in ipairs(a.old) do pic:destroy() end a.old = nil end
                if a.owner.anim == a then a.owner.anim = nil end
                a.owner = nil
            end
        end
    end
end)
G.anim_set, G.anim_free, G.ANIM_N = anim_set, anim_free, ANIM_N
-- (1.91) the enfeebles' own effects, rendered from the game's files with the model viewer: fx/enf/<family>/00-23.png
G.ENF_FAMILY = {Paralyga = 'Paralyze', Slowga = 'Slow', Silencega = 'Silence', Bindga = 'Bind', Blindga = 'Blind', Poisonga = 'Poison',
    Sleepga = 'Sleep', Diaga = 'Dia', Breakga = 'Break', Dispelga = 'Dispel'}
G.ENF_SONGS = {'Lullaby', 'Elegy', 'Threnody', 'Nocturne', 'Finale'}
G.enf_cache = {}
-- (1.92) every spell that hits the target (not Blue Magic or Geomancy) has its own effect too: fx/spl/<key>/00-23.png,
-- and fx/spl/index.txt says which spell plays which (spells that look the same share one)
G.spl_cache = {}
function G.spell_clip(en)
    if type(en) ~= 'string' or not G.fx_ok then return nil end
    if not G.spl_index then
        G.spl_index = {}
        local f = io.open(FX_DIR .. 'spl/index.txt', 'r')
        if f then
            for line in f:lines() do
                local nm, kk = line:match('^(.-)\t([%w_]+)')
                if nm then G.spl_index[nm] = kk end
            end
            f:close()
        end
    end
    local c = G.spl_cache[en]
    if c == nil then
        local key = G.spl_index[en]
        local frames = {}
        if key then
            for i = 0, 47 do
                local f = ('%sspl/%s/%02d.png'):format(FX_DIR, key, i)
                if windower.file_exists(f) then frames[#frames + 1] = f else break end
            end
        end
        c = #frames > 0 and {key = key, frames = frames, style = 'spl'} or false
        G.spl_cache[en] = c
    end
    return c or nil
end
G.MO_DEMO_SP = {cure = {'Cure IV', 'Curaga III'}, song = {'Valor Minuet IV', "Army's Paeon V"}, buff = {'Protect V', 'Enthunder II', 'Haste', 'Utsusemi: Ni'}}
function D.mo_demo_clip(kk, n)
    local l = G.MO_DEMO_SP[kk]
    if not l then return nil end
    for _, sn in ipairs(l) do G.enf_ready(G.spell_clip(sn)) end
    return G.spell_clip(l[n % #l + 1])
end
G.DEMO_SN = {skillchain = {'Skillchain: Light', 'Skillchain: Fusion', 'Skillchain: Darkness', 'Skillchain: Distortion'}, fire = {'Fire V', 'Flare II'}, ice = {'Blizzard V', 'Freeze II'}, wind = {'Aero V', 'Tornado II'}, earth = {'Stone V', 'Quake II'},
    thunder = {'Thunder V', 'Burst II'}, water = {'Water V', 'Flood II'}, light = {'Banish III', 'Holy II'}, dark = {'Comet', 'Drain II'}}
function G.enf_clip(en)
    if type(en) ~= 'string' or not G.fx_ok then return nil end
    local sc = G.spell_clip(en)                         -- (1.92) the spell's own effect first; else its family's
    if sc then return sc end
    local c = G.enf_cache[en]
    if c == nil then
        local fam = en:match('^(%a+)')
        fam = fam and (G.ENF_FAMILY[fam] or fam)
        for _, w in ipairs(G.ENF_SONGS) do if en:find(w, 1, true) then fam = w end end
        local frames = {}
        if fam then
            for i = 0, 47 do
                local f = ('%senf/%s/%02d.png'):format(FX_DIR, fam, i)
                if windower.file_exists(f) then frames[#frames + 1] = f else break end
            end
        end
        c = #frames > 0 and {key = fam, frames = frames} or false
        G.enf_cache[en] = c
    end
    return c or nil
end
-- (1.91) loaded ahead: when the cast begins (or for the demos), so it plays from its first frame when the spell lands
function G.enf_ready(c, now) if c then anim_set('enf', c.key, nil, now or os.clock(), c.frames) end end
function G.enf_ready(c, now) if c then anim_set(c.style or 'enf', c.key, nil, now or os.clock(), c.frames) end end
D.enf_clip, D.enf_ready, D.spell_clip = G.enf_clip, G.enf_ready, G.spell_clip      -- (for the code before G exists)
-- (1.81.1) a monster move's pictures are loaded when the Blue Magic cast begins, so the move is ready when it lands
function G.clip_ready(name, now)
    local c = G.clip_of(name)
    if c and (st.chunk_fx == 'match' and G.kind_fx('blue') == 'anim_clip' or st.chunk_fx == 'anim_clip') then anim_set('clip', c.key, nil, now or os.clock(), c.frames) end
end
D.on_cast = function(r)
    if r and r.type == 'BlueMagic' and r.en then G.clip_ready(r.en) end
    if r and r.en and type(st.moments) == 'table' and st.moments.stamp ~= false then G.enf_ready(G.enf_clip(r.en)) end    -- (1.91)
    if r and r.en and r.type ~= 'BlueMagic' then G.enf_ready(G.spell_clip(r.en)) end          -- (1.92) any spell's own effect
end
-- (1.81.1) the newest piece of a bar (its own effects left out: they're meant to be over the animation)
G.FX_KEYS = {anim = true, cfx = true, hfx = true, mk = true, mki = true, mkt = true, sty = true, under = true}
function G.newest_in(t, n)
    n = n or 0
    if type(t) ~= 'table' then return n end
    for key, v in pairs(t) do
        if type(v) == 'table' and not G.FX_KEYS[key] then
            if type(v._n) == 'number' then n = math.max(n, v._n)
            elseif v[1] ~= nil then for _, x in ipairs(v) do if type(x) == 'table' and type(x._n) == 'number' then n = math.max(n, x._n) end end end
        end
    end
    return n
end
-- (1.81.1) a set made before the bar it plays on would be drawn under it: made again, so it's on top
-- The old pictures keep playing until the new ones are loaded, so the animation doesn't start late. Once a hit at most.
function G.anim_on_top(a, newest, now, dr)
    -- (1.92.26) off: it never actually ran before 1.92.25 (the _n notes were lost), so Libra has always looked this way,
    -- and once it could run it rebuilt 16 pictures per hit. Kept for later.
    if true then return end
    if not a or (a.born or 0) >= (newest or 0) or (dr and a.remade_for == dr) then return end
    a.remade_for = dr
    if a.old then for _, pic in ipairs(a.old) do pic:destroy() end end
    a.old = a.pics
    a.pics = {}
    for i in ipairs(a.old) do
        local q = picture()
        q:path(a.paths[i]); q:pos(0, 0); q:size(8, 8); q:alpha(0); q:show()
        a.pics[i] = G.anim_vis(q)
    end
    a.born, a.t_load = images._libra_n or 0, now
    a._ok, a._dn = nil, 0
end
end

function G.chunk_off(holder) for _, o in ipairs(holder.cfx or {}) do o:hide() end; if holder.anim then G.anim_free(holder) end end
-- (1.92.5) bars over heads: Blue Magic plays no move there (you see the move itself on the monster), just the plain piece falling;
-- what it gives (Stun, Slow...) still stamps on
-- (1.92.32) the id of your current target, looked up once a frame
function G.target_id(now)
    if G.tid_t ~= now then
        G.tid_t = now
        local t = windower.ffxi.get_mob_by_target('t')
        G.tid = t and t.id
    end
    return G.tid
end
-- (1.92.36) is this id a monster? (party members, trusts and pets keep their effects; asked once a second per id)
function G.is_monster(id, now)
    G.mon_c = G.mon_c or {}
    local c = G.mon_c[id]
    if c and now - c[2] < 1 then return c[1] end
    local mb = id and windower.ffxi.get_mob_by_id(id)
    local v = mb ~= nil and mb.spawn_type == 16
    G.mon_c[id] = {v, now}
    return v
end
function G.drop_kind_over(dr, id, now)
    local f = G.drop_kind(dr, id, now)
    if dr.kind == 'blue' and f ~= 'fall' then dr.fx = 'fall'; f = 'fall' end
    -- (1.92.32) over heads, only your target plays the picture animations; everyone else gets the drawn effect for
    -- that kind of hit (slash, impact...), which costs next to nothing
    if type(f) == 'string' and f:sub(1, 5) == 'anim_' and id ~= G.target_id(now) and G.is_monster(id, now) then
        f = G.BASIC_FX[dr.kind or ''] or 'fall'; dr.fx = f
    end
    return f
end
function G.drop_piece(holder, o1, o2, x1, x2, y, h, p, k, amul, dr)
    local fx = (dr and dr.fx) or st.chunk_fx or 'fall'
    if fx == 'match' then fx = 'fall' end
    local anim_style
    local clip
    if fx == 'anim_clip' then                           -- (1.79) AzureBook's clip of the monster's move; none: the Azure animation
        clip = dr and dr.bm and G.clip_of(dr.bm)
        if not clip then fx = 'anim_mix' end
    end
    local sclip
    if fx == 'anim_spell' then                          -- (1.92) the spell's own effect from the game files; none: its element's animation
        sclip = dr and dr.sn and G.spell_clip(dr.sn)
        if sclip then clip = sclip else fx = 'anim_mix' end
    end
    if clip then anim_style = 'clip'
    elseif fx:sub(1, 5) == 'anim_' then
        if dr and dr.an and G.fx_ok then anim_style = fx:sub(6)
        else fx = (dr and G.BASIC_FX[dr.kind or '']) or 'fall' end     -- nothing to play for this kind of hit: its drawn effect
    end
    amul = amul or 1
    local pool = holder.cfx
    if not pool then pool = {}; holder.cfx = pool end
    local n = 0
    local function R(px, py, pw, ph, c, a)
        n = n + 1
        local o = pool[n]
        if not o then o = rect(); pool[n] = o end
        box_at(o, U.round(px), U.round(py), math.max(1, U.round(pw)), math.max(1, U.round(ph)), c, math.floor(U.clamp((a or 255) * amul, 0, 255)))
    end
    local wd = math.max(1, x2 - x1)
    local seed = (x1 * 7 + x2 * 13) % 97                     -- the same jags and shards all through one piece's fall
    local function rnd(i) return (math.sin(seed * 12.9898 + i * 78.233) * 43758.5453) % 1 end
    local c = {255, math.floor(255 - 120 * p), math.floor(255 - 150 * p)}
    local a = 255 * (1 - p)
    o1:hide(); o2:hide()
    if anim_style then
        -- the piece flashes white and fades where it is, and the animation plays over it
        R(x1, y, wd, h, mix(c, {255, 255, 255}, U.clamp(1 - p * 3, 0, 1)), 255 * (1 - U.clamp(p / 0.45, 0, 1)))
        local now = os.clock()
        local a = clip and G.anim_set(sclip and 'spl' or 'clip', clip.key, holder, now, clip.frames) or G.anim_set(anim_style, dr.an, holder, now)
        if holder.anim and holder.anim ~= a then G.anim_free(holder) end
        if a then
            holder.anim, a.owner, a.last = a, holder, now
            G.anim_on_top(a, math.max(o1 and o1._n or 0, o2 and o2._n or 0, G.newest_in(holder), G.newest_in(holder.under)), now, dr)
            local ready = G.an_ready(a, now)
            if ready and a.old then for _, pic in ipairs(a.old) do pic:destroy() end a.old = nil end
            local nf = #a.pics
            local fi = math.min(nf, math.floor(p * nf) + 1)
            local sz = (tonumber(st.anim_size) or 100) / 100
            local aw, ah = U.round(120 * k * sz), U.round(60 * k * sz)
            local ax, ay = U.round(x1 + wd / 2 - aw / 2), U.round(y + h / 2 - ah / 2)
            if sclip then                               -- (1.92) the spell's effect, centred on the piece, in the clip's own shape
                ah = U.round(70 * k * sz); aw = U.round(ah * 176 / 112)
                ax, ay = U.round(x1 + wd / 2 - aw / 2), U.round(y + h / 2 - ah / 2)
            elseif clip then                            -- the monster stands on the bar, over the piece, in the clip's own shape
                ah = U.round(64 * k * sz); aw = U.round(ah * 176 / 112)
                ax, ay = U.round(x1 + wd / 2 - aw / 2), U.round(y + h - ah * 0.78)
                if p < 0.6 then R(x1 - 3 * k, y - 2 * k, wd + 6 * k, h + 4 * k, {90, 150, 255}, 120 * (1 - p / 0.6)) end   -- a blue glow under it
            end
            -- (1.92.26) only the frame on show is moved and sized (before it shows); the 15 hidden ones are left alone
            local al = math.floor(U.clamp(255 * amul, 0, 255))
            for i, pic in ipairs(a.pics) do
                if ready and i == fi then pic:pos(ax, ay); pic:size(aw, ah); pic:alpha(al) else pic:alpha(0) end
            end
            for i, pic in ipairs(a.old or {}) do         -- (1.81.1) still loading the new ones: the old ones play meanwhile
                if i == fi then pic:pos(ax, ay); pic:size(aw, ah); pic:alpha(al) else pic:alpha(0) end
            end
        end
    elseif fx == 'split' then
        local fall, spread = p * p * 20 * k, p * 7 * k
        local half = math.max(1, math.floor(wd / 2) - 1)
        R(x1 - spread, y + fall, half, h, c, a)
        R(x2 - half + spread, y + fall * 1.2, half, h, c, a)
    elseif fx == 'lightning' then
        local cx = x1 + wd / 2
        if p < 0.4 and math.floor(p * 40) % 3 ~= 1 then           -- the bolt, flickering: six jagged steps down from above
            local top, steps = y - 30 * k, 6
            local seg = (y - top) / steps
            local bx = cx + (rnd(0) - 0.5) * 10 * k
            for i = 1, steps do
                local nx = (i == steps) and cx or (cx + (rnd(i) - 0.5) * 12 * k)
                local sy = top + (i - 1) * seg
                R(math.min(bx, nx), sy, math.abs(nx - bx) + math.max(1, 2 * k), math.max(1, 1.5 * k), {200, 230, 255}, 255 * (1 - p / 0.4))   -- across
                R(nx, sy, math.max(1, 2 * k), seg + 1, {235, 245, 255}, 255 * (1 - p / 0.4))                                            -- down
                bx = nx
            end
            R(cx - 4 * k, y - 4 * k, 8 * k, h + 8 * k, {120, 180, 255}, 120 * (1 - p / 0.4))                -- the flash where it hits
        end
        local cc = p < 0.3 and {240, 248, 255} or {120, 170, 255}                                            -- white-hot, then blue
        R(x1, y, wd, h, cc, 255 * (1 - p) ^ 0.6)
        if p > 0.15 then                                                                                   -- sparks fly off
            local q = (p - 0.15) / 0.85
            for i = 1, 6 do
                local ang = rnd(10 + i) * math.pi * 2
                local d = q * (10 + 10 * rnd(20 + i)) * k
                R(cx + math.cos(ang) * d * 1.6, y + h / 2 + math.sin(ang) * d + q * q * 6 * k, math.max(1, 2 * k), math.max(1, 2 * k), {200, 225, 255}, 255 * (1 - q))
            end
        end
    elseif fx == 'flame' then
        local burn = U.clamp(p * 1.15, 0, 1)                                     -- it burns in from both ends, rising a little
        local w2 = wd * (1 - burn)
        local bx = x1 + (wd - w2) / 2
        local by2 = y - p * 3 * k
        local cc = p < 0.35 and {255, 200, 90} or (p < 0.7 and {255, 110, 30} or {120, 40, 20})
        if w2 >= 1 then R(bx, by2, w2, h, cc, 255 * (1 - p * 0.5)) end
        local tongues = math.max(2, math.min(6, math.floor(wd / (4 * k))))
        for i = 1, tongues do                                                    -- the flames, flickering up off it
            local fxp = x1 + (i - 0.5) * wd / tongues
            local fl = 0.5 + 0.5 * math.sin(p * 40 + i * 2.1)
            local th = (4 + 6 * fl) * k * (1 - p)
            R(fxp - k, by2 - th, math.max(1, 2 * k), th, i % 2 == 0 and {255, 230, 120} or {255, 140, 40}, 230 * (1 - p))
        end
        for i = 1, 4 do                                                          -- embers drifting up
            local q = U.clamp((p - rnd(30 + i) * 0.4) / 0.6, 0, 1)
            if q > 0 then R(x1 + rnd(40 + i) * wd, y - q * 18 * k, math.max(1, 1.5 * k), math.max(1, 1.5 * k), {255, 170, 60}, 255 * (1 - q)) end
        end
    elseif fx == 'shatter' then
        local cols, rows = 3, 2                                                  -- six shards fly out and fall
        local sw, sh = wd / cols, h / rows
        for r = 0, rows - 1 do for cI = 0, cols - 1 do
            local i = r * cols + cI + 1
            local ang = -math.pi / 2 + (rnd(50 + i) - 0.5) * 2.6
            local spd = (8 + 10 * rnd(60 + i)) * k
            local px = x1 + cI * sw + math.cos(ang) * spd * p * 1.5
            local py = y + r * sh + math.sin(ang) * spd * p + p * p * 26 * k
            local sz = 1 - p * 0.5
            R(px, py, math.max(1, sw * sz - 1), math.max(1, sh * sz), p < 0.2 and {255, 255, 255} or c, a)
        end end
    elseif fx == 'slash' then
        -- the cut: a white streak sweeps down across the piece from top left to bottom right (first quarter)
        local h2 = math.max(1, h / 2)
        local ext = 14 * k                                                       -- the streak runs well past the piece
        local sx1, sy1, sx2, sy2 = x1 - ext, y - ext * 0.8, x2 + ext, y + h + ext * 0.8
        if p < 0.45 then
            local q = U.clamp(p / 0.25, 0, 1)                                    -- how far the blade has gone
            local fade = p < 0.25 and 1 or (1 - (p - 0.25) / 0.2)
            local steps = math.max(6, math.floor(wd / (2 * k)) + 6)
            for i = 0, steps do
                local t = i / steps
                if t <= q then
                    local px, py = sx1 + (sx2 - sx1) * t, sy1 + (sy2 - sy1) * t
                    local tail = q - t                                           -- brightest at the blade's edge
                    local sz = math.max(2, (tail < 0.15 and 5 or 3) * k)
                    R(px - sz / 2, py - sz / 2, sz, sz, tail < 0.15 and {255, 255, 255} or {200, 230, 255}, 255 * fade * (1 - tail * 0.6))
                end
            end
        end
        -- the halves: hold still while the blade crosses, then slide apart along the cut and drop
        local q = U.clamp((p - 0.2) / 0.8, 0, 1)
        local slide = q * 11 * k
        local cc = p < 0.25 and {255, 255, 255} or c
        R(x1 + slide, y - slide * 0.35 + q * q * 10 * k, wd, h2, cc, 255 * (1 - q))                 -- the top half: up and right,
        R(x1 - slide, y + h2 + slide * 0.35 + q * q * 18 * k, wd, h - h2, cc, 255 * (1 - q))        -- the bottom half: down and left
    elseif fx == 'ice' then
        -- it frosts over pale blue with glinting frost, then shatters into ice that drops straight down
        local ic = {200, 240, 255}
        if p < 0.3 then
            R(x1, y, wd, h, mix(c, ic, U.clamp(p / 0.15, 0, 1)), 255)
            for i = 1, 4 do if (math.floor(p * 30) + i) % 2 == 0 then R(x1 + rnd(i) * wd, y + rnd(i + 4) * h, math.max(1, 1.5 * k), math.max(1, 1.5 * k), {255, 255, 255}, 255) end end
            for i = 1, 3 do                                                     -- icicles growing up off it
                local hh = U.clamp(p / 0.3, 0, 1) * (4 + 4 * rnd(20 + i)) * k
                R(x1 + (i - 0.5) * wd / 3 - k / 2, y - hh, math.max(1, k), hh, {230, 248, 255}, 230)
            end
        else
            local q = (p - 0.3) / 0.7
            local n2 = 5
            for i = 1, n2 do
                local sw = wd / n2
                R(x1 + (i - 1) * sw + (rnd(30 + i) - 0.5) * 6 * k * q, y + q * q * (22 + 10 * rnd(40 + i)) * k, math.max(1, sw - 1), h, i % 2 == 0 and ic or {255, 255, 255}, 255 * (1 - q))
            end
        end
    elseif fx == 'wind' then
        -- it's torn into strips that blow away sideways, green-tinged, with gusts streaking past
        local wc = {190, 255, 210}
        local strips = math.max(2, math.min(3, math.floor(h / (2 * k))))
        local sh2 = h / strips
        for i = 1, strips do
            local q = U.clamp(p * 1.3 - (i - 1) * 0.12, 0, 1)
            R(x1 + q * q * (30 + 10 * i) * k, y + (i - 1) * sh2 - q * (i - 1) * 2 * k, wd * (1 - q * 0.6), math.max(1, sh2), mix(c, wc, q), 255 * (1 - q))
        end
        for i = 1, 3 do                                                         -- the gusts
            local q = U.clamp(p * 1.5 - i * 0.15, 0, 1)
            if q > 0 and q < 1 then
                local gy = y + (i - 2) * (h + 4 * k)
                R(x1 - 10 * k + q * (wd + 40 * k), gy, (12 + 6 * rnd(50 + i)) * k, math.max(1, k * 0.8), {230, 255, 235}, 200 * (1 - q))
            end
        end
    elseif fx == 'earth' then
        -- it turns to stone, cracks, and crumbles into falling pebbles and a puff of dust
        local ec = {160, 120, 70}
        if p < 0.25 then
            R(x1, y, wd, h, mix(c, ec, U.clamp(p / 0.12, 0, 1)), 255)
            if p > 0.12 then for i = 1, 2 do R(x1 + wd * (i / 3), y, math.max(1, k), h, {60, 40, 20}, 255) end end     -- the cracks
        else
            local q = (p - 0.25) / 0.75
            for i = 1, 8 do
                local px = x1 + rnd(60 + i) * wd + (rnd(70 + i) - 0.5) * 8 * k * q
                local py = y + rnd(80 + i) * h + q * q * (24 + 14 * rnd(90 + i)) * k
                local sz = math.max(1, (1.5 + 2 * rnd(100 + i)) * k)
                R(px, py, sz, sz, i % 3 == 0 and {110, 80, 45} or ec, 255 * (1 - q))
            end
            R(x1 - q * 6 * k, y + h + q * 4 * k, wd + q * 12 * k, math.max(1, 2 * k), {190, 160, 120}, 110 * (1 - q))    -- dust
        end
    elseif fx == 'water' then
        -- it turns to water and drains away downward, dripping, with a ripple spreading out under the bar
        local wc = {90, 160, 255}
        local drain = U.clamp(p * 1.2, 0, 1)
        local hh = h * (1 - drain)
        if hh >= 1 then R(x1, y + h - hh, wd, hh, mix(c, wc, U.clamp(p / 0.15, 0, 1)), 255 * (1 - p * 0.4)) end
        for i = 1, 4 do                                                         -- drops
            local q = U.clamp((p - rnd(110 + i) * 0.5) / 0.5, 0, 1)
            if q > 0 and q < 1 then R(x1 + rnd(120 + i) * wd, y + h + q * q * 22 * k, math.max(1, 1.5 * k), math.max(1, 3 * k), {150, 200, 255}, 255 * (1 - q)) end
        end
        if p > 0.45 then                                                        -- the ripple
            local q = (p - 0.45) / 0.55
            local rw = wd + q * 24 * k
            R(x1 + wd / 2 - rw / 2, y + h + 16 * k, rw, math.max(1, k), {170, 210, 255}, 200 * (1 - q))
        end
    elseif fx == 'light' then
        -- it flares white-gold, rays shoot up from it and it fades out in a glow
        local lc = {255, 245, 200}
        R(x1 - 3 * k, y - 3 * k, wd + 6 * k, h + 6 * k, lc, 120 * (1 - p))      -- glow
        R(x1, y, wd, h, mix(c, {255, 255, 255}, U.clamp(p / 0.15, 0, 1)), 255 * (1 - p))
        for i = 1, 5 do
            local q = U.clamp(p * 1.4 - rnd(130 + i) * 0.3, 0, 1)
            if q > 0 and q < 1 then
                local rh = q * (14 + 10 * rnd(140 + i)) * k
                R(x1 + (i - 0.5) * wd / 5 - k / 2, y - rh - q * 4 * k, math.max(1, k), rh, i % 2 == 0 and lc or {255, 255, 255}, 230 * (1 - q))
            end
        end
    elseif fx == 'dark' then
        -- it turns to shadow and is swallowed into a void, purple wisps pulled in after it
        local dc = {95, 35, 135}
        local sq = U.clamp(p * 1.15, 0, 1)
        local w2 = wd * (1 - sq)
        R(x1 + wd / 2 - (wd + 8 * k) / 2, y - 3 * k, wd + 8 * k, h + 6 * k, {10, 0, 20}, 140 * (1 - p))   -- the void's shadow
        if w2 >= 1 then R(x1 + (wd - w2) / 2, y, w2, h, mix(c, dc, U.clamp(p / 0.2, 0, 1)), 255) end
        for i = 1, 6 do                                                         -- wisps spiralling in
            local ang = rnd(150 + i) * 6.283 + p * 5
            local d = (1 - p) * (10 + 8 * rnd(160 + i)) * k
            R(x1 + wd / 2 + math.cos(ang) * d * 1.6, y + h / 2 + math.sin(ang) * d * 0.7, math.max(1, 1.5 * k), math.max(1, 1.5 * k), {190, 110, 255}, 230 * (1 - p))
        end
    elseif fx == 'impact' then
        -- a punch: it squashes in a white flash, shockwaves ring out and the pieces burst sideways
        if p < 0.18 then
            local q = p / 0.18
            local sw, sh2 = wd * (1 + 0.35 * q), h * (1 - 0.4 * q)
            R(x1 + wd / 2 - sw / 2, y + (h - sh2) / 2, sw, math.max(1, sh2), {255, 255, 255}, 255)
        else
            local q = (p - 0.18) / 0.82
            for i = 1, 4 do                                                     -- the pieces
                local dir = (i <= 2) and -1 or 1
                local px = x1 + (i - 1) * wd / 4 + dir * q * (10 + 8 * rnd(170 + i)) * k
                R(px, y + q * q * (14 + 8 * rnd(180 + i)) * k - q * 3 * k, math.max(1, wd / 4 - 1), h, c, 255 * (1 - q))
            end
        end
        for r = 1, 2 do                                                         -- shockwave rings
            local q = U.clamp((p - (r - 1) * 0.12) / 0.6, 0, 1)
            if q > 0 and q < 1 then
                local gx, gy = q * (10 + 6 * r) * k, q * (5 + 3 * r) * k
                local ax, ay, bx, by2 = x1 - gx, y - gy, x2 + gx, y + h + gy
                local ra = 220 * (1 - q)
                R(ax, ay, bx - ax, math.max(1, k), {255, 240, 220}, ra); R(ax, by2 - math.max(1, k), bx - ax, math.max(1, k), {255, 240, 220}, ra)
                R(ax, ay, math.max(1, k), by2 - ay, {255, 240, 220}, ra); R(bx - math.max(1, k), ay, math.max(1, k), by2 - ay, {255, 240, 220}, ra)
            end
        end
    elseif fx == 'pierce' then
        -- a stab: a spear streaks in from the left and runs through it, punching a hole, and it tears apart there
        local q = U.clamp(p / 0.22, 0, 1)
        local sx0, sx1 = x1 - 30 * k, x2 + 8 * k
        local tip = sx0 + (sx1 - sx0) * q
        if p < 0.4 then
            local fade = p < 0.22 and 1 or (1 - (p - 0.22) / 0.18)
            local th = math.max(1, h * 0.35)
            R(math.max(sx0, tip - 26 * k), y + h / 2 - th / 2, math.min(26 * k, tip - sx0), th, {220, 235, 255}, 230 * fade)    -- the shaft
            R(tip - 3 * k, y + h / 2 - th, 4 * k, th * 2, {255, 255, 255}, 255 * fade)                                          -- the point
        end
        local mid = x1 + wd / 2
        if tip < mid then R(x1, y, wd, h, c, 255)                               -- whole until the spear reaches it
        else
            local r2 = U.clamp((p - 0.15) / 0.85, 0, 1)
            local hole = math.max(1, wd * 0.25)
            R(x1 - r2 * 4 * k, y + r2 * r2 * 18 * k, math.max(1, wd / 2 - hole / 2), h, c, 255 * (1 - r2))                     -- the left piece drops
            R(mid + hole / 2 + r2 * 12 * k, y + r2 * r2 * 12 * k, math.max(1, wd / 2 - hole / 2), h, c, 255 * (1 - r2))         -- the right one is carried on
            R(mid - hole / 2, y, hole, h, {40, 10, 10}, 200 * (1 - r2))                                                         -- the hole
        end
    elseif fx == 'azure' then
        -- Blue Magic: it glows azure inside a flashing rune and dissolves into blue motes that spiral up and away
        local ac = {80, 175, 255}
        if p < 0.35 then
            local g = 2 * k + math.sin(p * 30) * k
            local ax, ay, bx, by2 = x1 - g * 2, y - g * 2, x2 + g * 2, y + h + g * 2
            R(ax, ay, bx - ax, math.max(1, k), {150, 220, 255}, 220); R(ax, by2 - math.max(1, k), bx - ax, math.max(1, k), {150, 220, 255}, 220)
            R(ax, ay, math.max(1, k), by2 - ay, {150, 220, 255}, 220); R(bx - math.max(1, k), ay, math.max(1, k), by2 - ay, {150, 220, 255}, 220)
        end
        R(x1, y, wd, h, mix(c, ac, U.clamp(p / 0.2, 0, 1)), 255 * (1 - U.clamp((p - 0.2) / 0.5, 0, 1)))
        for i = 1, 8 do
            local q = U.clamp((p - 0.15 - rnd(190 + i) * 0.2) / 0.65, 0, 1)
            if q > 0 and q < 1 then
                local bx2 = x1 + rnd(200 + i) * wd + math.sin(q * 9 + i) * 5 * k
                R(bx2, y - q * (20 + 10 * rnd(210 + i)) * k, math.max(1, 2 * k), math.max(1, 2 * k), i % 2 == 0 and {170, 230, 255} or ac, 255 * (1 - q))
            end
        end
    elseif fx == 'skillchain' then
        -- a skillchain: a bright burst, colours flying out every way and a ring spreading from it
        local cols = {{255, 90, 60}, {90, 200, 255}, {255, 230, 90}, {180, 110, 255}}
        R(x1, y, wd, h, {255, 255, 255}, 255 * (1 - U.clamp(p / 0.3, 0, 1)))
        local cx2, cy2 = x1 + wd / 2, y + h / 2
        for i = 1, 8 do
            local ang = (i - 1) / 8 * 6.283
            local d = p * (16 + 6 * rnd(220 + i)) * k
            R(cx2 + math.cos(ang) * d * 1.6 - k, cy2 + math.sin(ang) * d - k, math.max(1, 2.5 * k), math.max(1, 2.5 * k), cols[(i - 1) % 4 + 1], 255 * (1 - p))
        end
        local q = U.clamp(p / 0.8, 0, 1)
        local gx, gy = q * 22 * k, q * 10 * k
        local ax, ay, bx, by2 = cx2 - gx - wd / 2, cy2 - gy - h / 2, cx2 + gx + wd / 2, cy2 + gy + h / 2
        R(ax, ay, bx - ax, math.max(1, k), {255, 250, 220}, 200 * (1 - q)); R(ax, by2 - math.max(1, k), bx - ax, math.max(1, k), {255, 250, 220}, 200 * (1 - q))
        R(ax, ay, math.max(1, k), by2 - ay, {255, 250, 220}, 200 * (1 - q)); R(bx - math.max(1, k), ay, math.max(1, k), by2 - ay, {255, 250, 220}, 200 * (1 - q))
    elseif fx == 'drain' then
        -- Drain / Aspir: it darkens, then unravels into a stream that flows up and away to whoever drained it
        local dc = dr and dr.mp and {90, 140, 255} or {220, 40, 70}
        local tx, ty = x1 - 38 * k, y - 26 * k                                  -- off towards the caster
        R(x1, y, wd, h, mix(c, dc, U.clamp(p / 0.2, 0, 1)), 255 * (1 - U.clamp((p - 0.25) / 0.5, 0, 1)))
        for i = 1, 10 do
            local q = U.clamp((p - 0.15 - (i - 1) * 0.04) / 0.55, 0, 1)
            if q > 0 and q < 1 then
                local sx2 = x1 + rnd(230 + i) * wd
                local px = sx2 + (tx - sx2) * q
                local py = y + h / 2 + (ty - y - h / 2) * q - math.sin(q * 3.14) * 10 * k       -- an arc
                local sz = math.max(1, (2.2 - q) * k)
                R(px, py, sz, sz, i % 3 == 0 and {255, 255, 255} or dc, 255 * (1 - q * 0.7))
            end
        end
    elseif fx == 'breath' then
        -- a breath: a cone of its element's colour sweeps across from the left, and the piece is carried off in it
        local bc = ELEM_COL[(dr and dr.el) or 0] or {255, 150, 60}
        local front = x1 - 30 * k + p * 1.6 * (wd + 50 * k)
        local cols2 = 9
        for i = 1, cols2 do
            local cxp = x1 - 30 * k + (i - 1) * (wd + 50 * k) / (cols2 - 1)
            if cxp <= front then
                local age = (front - cxp) / ((wd + 50 * k) * 0.6)
                local hh = h * (0.6 + i * 0.35)
                R(cxp, y + h / 2 - hh / 2 + math.sin(p * 20 + i) * k, (wd + 50 * k) / cols2 + 1, hh, mix(bc, {255, 255, 255}, 0.2 * (i % 2)), 170 * U.clamp(1 - age, 0, 1))
            end
        end
        local gone = U.clamp((front - x1) / math.max(1, wd), 0, 1)
        if gone < 1 then R(x1 + wd * gone, y, wd * (1 - gone), h, c, 255) end
        for i = 1, 5 do                                                         -- bits of it blown along
            local q = U.clamp((p - 0.2 - rnd(240 + i) * 0.3) / 0.5, 0, 1)
            if q > 0 and q < 1 then R(x1 + rnd(250 + i) * wd + q * 30 * k, y + (rnd(260 + i) - 0.5) * h * 2, math.max(1, 2 * k), math.max(1, 2 * k), c, 255 * (1 - q)) end
        end
    elseif fx == 'ultimate' then
        -- an ultimate weapon's weapon skill: a pillar of light, the piece turns gold and bursts in gold and colour, two rings
        local gold = {255, 210, 90}
        if p < 0.45 then
            local q = p / 0.45
            local ph = (1 - math.abs(q * 2 - 1)) * 44 * k
            R(x1 + wd / 2 - wd * 0.4, y - ph, wd * 0.8, ph, {255, 250, 220}, 150 * (1 - q))     -- the pillar
            R(x1 + wd / 2 - wd * 0.15, y - ph * 1.1, wd * 0.3, ph * 1.1, {255, 255, 255}, 200 * (1 - q))
        end
        if p < 0.3 then R(x1, y, wd, h, mix(c, gold, p / 0.3), 255)
        else
            local q = (p - 0.3) / 0.7
            local cx2, cy2 = x1 + wd / 2, y + h / 2
            local rainbow = {{255, 90, 60}, {255, 210, 90}, {120, 240, 150}, {90, 200, 255}, {190, 120, 255}, {255, 255, 255}}
            for i = 1, 12 do
                local ang = (i - 1) / 12 * 6.283 + rnd(270 + i) * 0.4
                local d = q * (18 + 12 * rnd(280 + i)) * k
                R(cx2 + math.cos(ang) * d * 1.7 - k, cy2 + math.sin(ang) * d + q * q * 6 * k - k, math.max(1, (3 - q * 2) * k), math.max(1, (3 - q * 2) * k), rainbow[(i - 1) % 6 + 1], 255 * (1 - q))
            end
            for r = 1, 2 do
                local qq = U.clamp(q * 1.2 - (r - 1) * 0.2, 0, 1)
                if qq > 0 and qq < 1 then
                    local gx, gy = qq * (26 + 8 * r) * k, qq * (11 + 4 * r) * k
                    local ax, ay, bx, by2 = cx2 - wd / 2 - gx, cy2 - h / 2 - gy, cx2 + wd / 2 + gx, cy2 + h / 2 + gy
                    local lw = math.max(1, 1.5 * k)
                    R(ax, ay, bx - ax, lw, gold, 230 * (1 - qq)); R(ax, by2 - lw, bx - ax, lw, gold, 230 * (1 - qq))
                    R(ax, ay, lw, by2 - ay, gold, 230 * (1 - qq)); R(bx - lw, ay, lw, by2 - ay, gold, 230 * (1 - qq))
                end
            end
        end
    else                                                                         -- fall: the bar's own piece, as before
        local shrink = U.round(wd * p * 0.3)
        box_at(o1, x1 + U.round(shrink / 2), y + U.round(p * p * 14 * k), math.max(1, wd - shrink), h, c, math.floor(a * amul))
    end
    if dr and dr.from == 0 and type(st.moments) == 'table' and st.moments.kill ~= false and not D.away then
        -- (1.78) the killing blow: a white flash, the rest of the bar bursts into shards every way, a ring spreads; bigger on an NM
        local big = dr.nm and 1.6 or 1
        if p < 0.25 then R(x1 - 2 * k, y - 2 * k, wd + 4 * k, h + 4 * k, {255, 255, 255}, 255 * (1 - p / 0.25)) end
        local cx2, cy2 = x1 + wd / 2, y + h / 2
        local cols = dr.nm and {{255, 215, 90}, {255, 255, 255}, {255, 120, 60}} or {{255, 90, 70}, {255, 255, 255}, {255, 190, 160}}
        for i = 1, math.floor(16 * big) do
            local ang = rnd(300 + i) * 6.283
            local sx2 = x1 + rnd(320 + i) * wd
            local d = p * (14 + 22 * rnd(340 + i)) * k * big
            local sz = math.max(1, (2.6 - p * 1.6) * k * (0.7 + rnd(360 + i) * 0.6) * (dr.nm and 1.2 or 1))
            R(sx2 + math.cos(ang) * d * 1.5 - sz / 2, cy2 + math.sin(ang) * d + p * p * 14 * k - sz / 2, sz, sz, cols[(i - 1) % 3 + 1], 255 * (1 - p))
        end
        local q = U.clamp(p / 0.7, 0, 1)
        if q < 1 then
            local gx, gy = q * 26 * k * big, q * 12 * k * big
            local ax, ay, bx, by2 = x1 - gx, cy2 - h / 2 - gy, x1 + wd + gx, cy2 + h / 2 + gy
            local lw = math.max(1, 1.5 * k)
            local rc = cols[1]
            R(ax, ay, bx - ax, lw, rc, 220 * (1 - q)); R(ax, by2 - lw, bx - ax, lw, rc, 220 * (1 - q))
            R(ax, ay, lw, by2 - ay, rc, 220 * (1 - q)); R(bx - lw, ay, lw, by2 - ay, rc, 220 * (1 - q))
        end
    end
    if dr and dr.crit and p < 0.5 then                                          -- a critical hit: gold sparkles at its corners
        local q = p / 0.5
        local gd = q * 8 * k
        for i, cn in ipairs({{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}) do
            local px = (cn[1] < 0 and x1 or x2) + cn[1] * gd
            local py = (cn[2] < 0 and y or y + h) + cn[2] * gd * 0.6
            local sz = (2.5 - q) * k
            R(px - sz, py - sz / 3, sz * 2, math.max(1, sz * 0.66), {255, 215, 90}, 255 * (1 - q))
            R(px - sz / 3, py - sz, math.max(1, sz * 0.66), sz * 2, {255, 235, 140}, 255 * (1 - q))
        end
    end
    if dr and dr.mb and p < 0.7 then                                            -- a Magic Burst: a ring in its element's colour
        local q = p / 0.7
        local ec = ELEM_COL[dr.el or FX_ELEM[fx] or 6] or {255, 255, 255}
        local gx, gy = 4 * k + q * 18 * k, 3 * k + q * 9 * k
        local ax, ay, bx, by2 = x1 - gx, y - gy, x2 + gx, y + h + gy
        local lw = math.max(1, 1.5 * k)
        R(ax, ay, bx - ax, lw, ec, 230 * (1 - q)); R(ax, by2 - lw, bx - ax, lw, ec, 230 * (1 - q))
        R(ax, ay, lw, by2 - ay, ec, 230 * (1 - q)); R(bx - lw, ay, lw, by2 - ay, ec, 230 * (1 - q))
    end
    for i = n + 1, #pool do pool[i]:hide() end
end

-- (1.78) moments on a bar: holder.mk (a small pool), holder.mkt (the word), holder.mki (an enfeeble's icon).
-- Holders not drawn for a moment are tidied away (G.marks_sweep), so nothing is left behind when a bar goes.
G.MARK_LEN = {noeffect = 1.0, resist = 0.9, miss = 0.6, guard = 0.9, shield = 0.85, stamp = 1.1, stamp_an = 1.9, stamp_clip = 2.4, cure = 1.0, song = 1.2, buff = 1.0, glow_clip = 2.2, bluecast = 1.6}
G.MARK_HOLD = {}
function G.wobble(id, now, k)
    for _, m in ipairs(D.marks[id] or {}) do
        local age = now - m.t
        if m.k == 'miss' and age >= 0 and age < 0.4 then return U.round(math.sin(age * 45) * 3 * (k or 1) * (1 - age / 0.4)) end
    end
    return 0
end
function G.marks_off(holder)
    for _, o in ipairs(holder.mk or {}) do o:hide() end
    if holder.mkt then holder.mkt:hide() end
    if holder.mki then holder.mki:hide() end
    G.mark_anim_off(holder)                             -- (1.90)
    G.MARK_HOLD[holder] = nil
end
function G.marks_sweep(now)
    for h, t in pairs(G.MARK_HOLD) do if now - t > 0.15 then G.marks_off(h) end end
end
-- (1.90) an enfeeble's element animation, centred on (cx, cy), from the animated sets (its own little holder on the bar,
-- so it never fights the HP chunk's animation)
function G.mark_anim(holder, m, cx, cy, k, pa, amul, now)
    local hh = holder.mk_an
    if not hh then hh = {}; holder.mk_an = hh end
    local a = m.clip and G.anim_set(m.clip.style or 'enf', m.clip.key, hh, now, m.clip.frames) or G.anim_set('mix', m.an, hh, now)
    if hh.anim and hh.anim ~= a then G.anim_free(hh) end
    if not a then return end
    hh.anim, a.owner, a.last = a, hh, now
    G.anim_on_top(a, G.newest_in(holder), now, m)
    local ready = G.an_ready(a, now)
    if ready and a.old then for _, pic in ipairs(a.old) do pic:destroy() end a.old = nil end
    local sz = (tonumber(st.anim_size) or 100) / 100
    local aw, ah = U.round(120 * k * sz), U.round(60 * k * sz)
    if m.clip then ah = U.round(70 * k * sz); aw = U.round(ah * 176 / 112) end      -- (1.91) the clips' own shape
    local ax, ay = U.round(cx - aw / 2), U.round(cy - ah / 2)
    local fi = math.min(#a.pics, math.floor(pa * #a.pics) + 1)
    local al = math.floor(U.clamp(255 * (amul or 1), 0, 255))
    -- (1.92.26) only the frame on show is moved and sized
    for i, pic in ipairs(a.pics) do if ready and i == fi then pic:pos(ax, ay); pic:size(aw, ah); pic:alpha(al) else pic:alpha(0) end end
    for i, pic in ipairs(a.old or {}) do if i == fi then pic:pos(ax, ay); pic:size(aw, ah); pic:alpha(al) else pic:alpha(0) end end
end
function G.mark_anim_off(holder)
    local hh = holder.mk_an
    if hh and hh.anim then G.anim_free(hh) end
end
-- how long a Blue Magic move plays on a bar: by how many pictures it has, so a long one isn't rushed
function G.blu_len(m) return U.clamp((m.clip and #(m.clip.frames or {}) or 0) / 21, G.MARK_LEN.bluecast, 2.4) end
function G.marks_draw(holder, id, x, y, w, h, k, amul, now, fw)
    local list = D.marks[id]
    -- (1.92.32) over heads: animations on your target only; (1.92.36) monsters only, so buffs on you and your party still play
    local no_an = holder.is_over and id ~= G.target_id(now) and G.is_monster(id, now)
    -- the demos: made-up moments on every bar, the target box's and the bars over heads (party members' and monsters')
    if D.demo and D.demo_bars and type(id) == 'number' then list = D.demo_marks(id, now) end
    local pool = holder.mk
    if not pool then pool = {}; holder.mk = pool end
    local n = 0
    amul = amul or 1
    local function R(px, py, pw, ph, c, a)
        n = n + 1
        local o = pool[n]
        if not o then o = rect(); pool[n] = o end
        box_at(o, U.round(px), U.round(py), math.max(1, U.round(pw)), math.max(1, U.round(ph)), c, math.floor(U.clamp((a or 255) * amul, 0, 255)))
    end
    local function ring(e, lw, c, a)                    -- a frame around the bar, e out from it
        R(x - e, y - e, w + 2 * e, lw, c, a); R(x - e, y + h + e - lw, w + 2 * e, lw, c, a)
        R(x - e, y - e, lw, h + 2 * e, c, a); R(x + w + e - lw, y - e, lw, h + 2 * e, c, a)
    end
    local word, wc, wy, wa
    local wmid, wshake                                  -- (1.89) a word in the middle of the bar instead of at the HP's end; a sideways shake
    holder.mk_an_used = nil                             -- (1.90) set while an enfeeble's animation plays this frame
    local icon, isz, ix, iy, ia
    local live = false
    -- a Blue Magic move that also gives something (Infrasonics, Sound Blast, Cocoon ...): the move has the bar to itself first, then
    -- the icon stamps on, or the glow comes. (they shared one place, and the debuff's own effect hid the monster until its move was over)
    local blu
    if holder.is_over then for _, m in ipairs(list or {}) do if m.k == 'bluecast' and m.clip and now >= m.t and now - m.t < 5 then blu = m end end end
    for _, m in ipairs(list or {}) do
        local after = blu and m ~= blu and (m.k == 'stamp' or m.k == 'cure' or m.k == 'buff') and math.abs(m.t - blu.t) < 0.5 and G.blu_len(blu) * 0.85 or nil
        local L = after and (G.MARK_LEN[m.k] or 1) or m.k == 'bluecast' and G.blu_len(m) or (m.k == 'stamp' and G.fx_ok and (m.clip and G.MARK_LEN.stamp_clip or m.an and G.MARK_LEN.stamp_an))
            or ((m.k == 'cure' or m.k == 'song' or m.k == 'buff') and m.clip and G.fx_ok and G.MARK_LEN.glow_clip) or G.MARK_LEN[m.k] or 0.9
        if m.over_only and not holder.is_over then L = 0 end   -- (1.92.38) back: the main bar plays the move as the hit's own effect
        local age = now - m.t - (after or 0)
        if after and age < 0 then live = true end           -- (its turn is coming)
        if age >= 0 and age < L then
            live = true
            local p = age / L
            local lw = math.max(1, U.round(1.2 * k))
            if m.k == 'noeffect' then                   -- (1.89) "No Effect": grey, in the middle of the bar, shakes side to side and fades
                word, wc, wa = 'No Effect', {200, 200, 210}, 255 * (1 - U.clamp((p - 0.6) / 0.4, 0, 1))
                wy, wmid = y - 6 * k, true
                wshake = p < 0.5 and math.sin(p * 44) * 3 * k * (1 - p / 0.5) or 0
                if p < 0.35 then R(x, y, w, h, {120, 120, 135}, 120 * (1 - p / 0.35)) end      -- the bar dims grey for a moment
            elseif m.k == 'resist' then                     -- the word bounces up off the bar, twice, and fades
                word, wc, wa = 'Resist', {160, 205, 255}, 255 * (1 - U.clamp((p - 0.6) / 0.4, 0, 1))
                wy = y - (4 + 10 * math.abs(math.sin(p * 6.283)) * (1 - p)) * k
            elseif m.k == 'miss' then                   -- a whoosh streaks across (and the bar wobbles: G.wobble)
                for i = 1, 3 do
                    local q = U.clamp(p * 1.6 - (i - 1) * 0.18, 0, 1)
                    if q > 0 and q < 1 then
                        local sx = x - 10 * k + q * (w + 20 * k)
                        R(sx - 18 * k, y + (i - 2) * (h * 0.6 + 2 * k) + h / 2, 18 * k, math.max(1, k), {235, 240, 255}, 200 * (1 - q))
                    end
                end
                word, wc, wa, wy = m.w or 'Miss', {225, 225, 235}, 255 * (1 - p), y - (4 + 6 * p) * k
            elseif m.k == 'guard' then                  -- a little mark at the bar's left end: crossed blades, a shield, a turning arrow
                local a = 255 * (1 - U.clamp((p - 0.6) / 0.4, 0, 1))
                local gx, gy, u = x - 9 * k, y + h / 2, math.max(1, U.round(1.4 * k))
                if m.w == 'Parry' then
                    for i = -3, 3 do R(gx + i * u, gy + i * u, u, u, {255, 220, 120}, a); R(gx + i * u, gy - i * u, u, u, {255, 240, 190}, a) end
                elseif m.w == 'Block' then
                    R(gx - 3 * u, gy - 4 * u, 6 * u, 5 * u, {150, 175, 210}, a); R(gx - 2 * u, gy + u, 4 * u, 2 * u, {150, 175, 210}, a)
                    R(gx - u / 2, gy + 3 * u, u, u, {150, 175, 210}, a); R(gx - 3 * u, gy - 4 * u, 6 * u, u, {235, 240, 255}, a)
                else
                    R(gx - 4 * u, gy, 7 * u, u, {255, 150, 110}, a)
                    for i = 1, 2 do R(gx - 4 * u + i * u, gy - i * u, u, u, {255, 150, 110}, a); R(gx - 4 * u + i * u, gy + i * u, u, u, {255, 150, 110}, a) end
                end
                word, wc, wa = m.w, m.w == 'Counter' and {255, 165, 120} or (m.w == 'Block' and {185, 205, 240} or {255, 225, 140}), a
                wy = y - (4 + 5 * (1 - (1 - p) ^ 3)) * k
            elseif m.k == 'shield' and not m.ss then
                -- (1.78.2) Phalanx: it only lessens the hit, so HP still comes off (the bar's own chunk effect plays as usual).
                -- A blue barrier softens it: a film flashes over the bar, ripples spread out, the frame lights up thin and blue
                local bc, bh2 = {120, 185, 255}, {210, 235, 255}
                if p < 0.35 then R(x, y, w, h, bc, 150 * (1 - p / 0.35)) end                          -- the film
                if p < 0.12 then R(x, y, w, math.max(1, U.round(h * 0.35)), bh2, 200 * (1 - p / 0.12)) end
                ring(math.max(1, U.round(1 * k)), lw, bc, 230 * (1 - p))
                for r = 1, 2 do                                                                      -- ripples
                    local q = U.clamp(p * 1.3 - (r - 1) * 0.25, 0, 1)
                    if q > 0 and q < 1 then ring(U.round((2 + q * 9) * k), lw, r == 1 and bh2 or bc, 170 * (1 - q)) end
                end
                for i = 1, 5 do                                                                      -- a few motes, drifting out
                    local q = U.clamp((p - 0.05) / 0.6, 0, 1)
                    if q > 0 and q < 1 then
                        local ang = (i - 1) / 5 * 6.283 + 0.4
                        R(x + w / 2 + math.cos(ang) * (w / 2 + 4 * k) * q, y + h / 2 + math.sin(ang) * (h + 6 * k) * q,
                            math.max(1, 1.6 * k), math.max(1, 1.6 * k), bh2, 230 * (1 - q))
                    end
                end
            elseif m.k == 'shield' then
                -- (1.78.1) Stoneskin took the hit: the bar holds firm, its HP turned to stone (like a crab's Metallic Body,
                -- in earth's colours). A flash where it struck, the frame lights up thick, the HP is coated stone (light on
                -- top, darker below) in studded slabs, a warm sheen slides across it, and stone chips glance off the top
                local sc = {215, 180, 120}
                local hi = {250, 232, 190}
                local steel = {160, 125, 82}
                local x = x + (holder.moff or 0)
                local fwid = math.max(1, math.min(w, fw or w) - (holder.moff or 0))
                local hold = 1 - U.clamp((p - 0.55) / 0.45, 0, 1)          -- full, then fading over the last part
                if p < 0.18 then R(x, y, fwid, h, {255, 255, 255}, 190 * (1 - p / 0.18)) end
                local tl = math.max(2, U.round(2 * k))
                ring(math.max(1, U.round(1 * k)), tl, p < 0.15 and hi or sc, 255 * hold)
                ring(U.round(3 * k), lw, sc, 110 * hold * (1 - p * 0.5))
                R(x, y, fwid, h, steel, 215 * hold)                                -- coated in metal
                R(x, y + h * 0.6, fwid, math.max(1, h * 0.4), {80, 58, 36}, 130 * hold)   -- darker underneath
                R(x, y, fwid, math.max(1, U.round(h * 0.3)), hi, 150 * hold)      -- the shine along the top
                local plate = math.max(4, U.round(10 * k))
                local px = x + plate
                local rv = math.max(1, U.round(1.2 * k))
                while px < x + fwid - 1 do
                    R(px, y, lw, h, {62, 44, 28}, 220 * hold)                       -- a seam
                    R(px - rv - 1, y + 1, rv, rv, hi, 230 * hold); R(px - rv - 1, y + h - rv - 1, rv, rv, hi, 230 * hold)   -- rivets
                    px = px + plate
                end
                local sh = U.clamp((p - 0.08) / 0.6, 0, 1)                         -- the sheen sliding across
                if sh > 0 and sh < 1 then
                    local band = math.max(2, U.round(6 * k))
                    local bx2 = x - band + sh * (fwid + band)
                    for j = 0, band - 1 do
                        local cxp = bx2 + j
                        if cxp >= x and cxp < x + fwid then
                            local off = U.round((band - j) * 0.6)
                            R(cxp, y, 1, h, {255, 238, 200}, 170 * (1 - math.abs(j - band / 2) / (band / 2)) * hold)
                        end
                    end
                end
                local ix = x + fwid * 0.55
                for i = 1, 7 do
                    local q = U.clamp((p - 0.02) / 0.5, 0, 1)
                    if q > 0 and q < 1 then
                        local ang = -0.35 - (i - 1) / 6 * 2.45                -- up and out, both ways
                        local sp = (16 + (i * 7) % 9) * k
                        local px2 = ix + math.cos(ang) * sp * q * 1.4
                        local py2 = y + math.sin(ang) * sp * q + q * q * 9 * k
                        R(px2, py2, math.max(1, 1.8 * k), math.max(1, 1.8 * k), i % 2 == 0 and {190, 150, 100} or hi, 255 * (1 - q))
                    end
                end
            elseif m.k == 'stamp' and m.icon then       -- the icon drops where the HP ends (1.90), big to small, with a ring
                local hx = x + math.max(0, math.min(w, fw or w))
                if (m.clip or m.an) and G.fx_ok and not after then    -- (1.90) first the enfeeble's own effect (1.91) or its element's animation; then the stamp
                    local pa = p / 0.55
                    if pa < 1 then if not no_an then G.mark_anim(holder, m, hx, y + h / 2, k, pa, amul, now); holder.mk_an_used = true end end
                    p = U.clamp((p - 0.45) / 0.55, 0, 1)
                end
                local q = U.clamp(p / 0.3, 0, 1)
                local base = U.round(14 * k)
                isz = U.round(base * (1 + 1.6 * (1 - q) ^ 2))
                ix, iy = U.round(hx - isz / 2), U.round(y + h / 2 - isz / 2)
                ia, icon = 255 * U.clamp(q * 2, 0, 1) * (1 - U.clamp((p - 0.8) / 0.2, 0, 1)), m.icon
                if p > 0.3 and p < 0.7 then
                    local r2 = (p - 0.3) / 0.4
                    local e = U.round(base / 2 + r2 * 8 * k)
                    local cx2, cy2 = hx, y + h / 2
                    R(cx2 - e, cy2 - e, 2 * e, lw, {255, 255, 255}, 200 * (1 - r2)); R(cx2 - e, cy2 + e - lw, 2 * e, lw, {255, 255, 255}, 200 * (1 - r2))
                    R(cx2 - e, cy2 - e, lw, 2 * e, {255, 255, 255}, 200 * (1 - r2)); R(cx2 + e - lw, cy2 - e, lw, 2 * e, {255, 255, 255}, 200 * (1 - r2))
                end
            elseif m.k == 'bluecast' then               -- (1.92.6) the Blue Magic move, over the middle of the caster's bar
                if not no_an then G.mark_anim(holder, m, x + w / 2, y + h / 2, k, p, amul, now); holder.mk_an_used = true end
            elseif m.k == 'cure' or m.k == 'song' or m.k == 'buff' then  -- a soft glow round the bar; sparkles for a cure (blue for a buff), little notes for a song
                if m.clip and G.fx_ok and not after then              -- (1.92) first the spell's own effect, in the middle of the bar; then the glow
                    local pa = p / 0.55
                    if pa < 1 then if not no_an then G.mark_anim(holder, m, x + w / 2, y + h / 2, k, pa, amul, now); holder.mk_an_used = true end end
                    p = U.clamp((p - 0.45) / 0.55, 0, 1)
                end
                local gc = m.k == 'cure' and {120, 255, 150} or (m.k == 'buff' and {140, 195, 255}) or {255, 185, 225}
                local pulse = math.sin(p * 3.14)
                for i = 1, 3 do ring(U.round((i * 1.6 + p * 2) * k), lw, gc, (130 / i) * pulse) end
                for i = 1, 4 do
                    local q = U.clamp(p * 1.3 - (i - 1) * 0.12, 0, 1)
                    if q > 0 and q < 1 then
                        local px = x + w * (0.15 + 0.23 * (i - 1)) + math.sin(q * 6 + i) * 3 * k
                        local py = y - q * 14 * k
                        if m.k == 'cure' or m.k == 'buff' then R(px, py, math.max(1, 2 * k), math.max(1, 2 * k), m.k == 'buff' and {200, 225, 255} or {200, 255, 210}, 255 * (1 - q))
                        else
                            R(px, py, math.max(1, 2.4 * k), math.max(1, 2 * k), {255, 210, 240}, 255 * (1 - q))
                            R(px + 1.8 * k, py - 4 * k, math.max(1, 0.8 * k), 4.5 * k, {255, 210, 240}, 255 * (1 - q))
                        end
                    end
                end
            end
        end
    end
    for i = n + 1, #pool do pool[i]:hide() end
    if not holder.mk_an_used then G.mark_anim_off(holder) end      -- (1.90) its animation is over (or there was none)
    if word then
        local t = holder.mkt
        if not t then t = label(false, true); holder.mkt = t end
        -- (1.78.4) in the chunk numbers' style: your font, their size, a thick outline, rising off where the HP ends
        local fs = math.max(7, U.round(11 * k))
        local wa2 = math.floor(U.clamp(wa * amul, 0, 255))
        t:font(st.font or 'Arial'); t:size(fs); t:color(wc[1], wc[2], wc[3]); t:alpha(wa2)
        t:stroke_color(0, 0, 0); t:stroke_width(2); t:stroke_alpha(math.floor(wa2 * 0.86)); t:text(word)
        local tw = width_of(t, fs, true)
        local at = wmid and (x + w / 2) or (x + math.max(0, math.min(w, fw or w)))
        local nx = U.clamp(at - tw / 2, x, math.max(x, x + w - tw)) + (wshake or 0)
        t:pos(U.round(nx), U.round(y - fs * 1.5 - (y - wy) * 1.4)); t:show()
    elseif holder.mkt then holder.mkt:hide() end
    if icon then
        local pic = holder.mki
        if not pic then pic = picture(); holder.mki = pic end
        if pic._want ~= icon then pic._want = icon; pic._wait = 2; pic:path(icon) end      -- (a new picture waits two drawings to load)
        pic:pos(ix, iy); pic:size(isz, isz); pic:alpha(math.floor(U.clamp(ia * amul, 0, 255)))
        if (pic._wait or 0) > 0 then pic._wait = pic._wait - 1; pic:hide() else pic:show() end
    elseif holder.mki then holder.mki:hide() end
    if live then G.MARK_HOLD[holder] = now; G.popping = true else G.MARK_HOLD[holder] = nil end
    return live
end

-- healing on the bars over heads with "Green Motes": motes drift in from around the bar and gather into the piece that
-- came back, which glows green as it fills in (1.75). holder.hfx: its own small pool.
function G.heal_piece(holder, x1, x2, y, h, p, k, amul)
    local pool = holder.hfx
    if not pool then pool = {}; holder.hfx = pool end
    local n = 0
    local function R(px, py, pw, ph, c, a)
        n = n + 1
        local o = pool[n]
        if not o then o = rect(); pool[n] = o end
        box_at(o, U.round(px), U.round(py), math.max(1, U.round(pw)), math.max(1, U.round(ph)), c, math.floor(U.clamp((a or 255) * (amul or 1), 0, 255)))
    end
    local wd = math.max(1, x2 - x1)
    local seed = (x1 * 5 + x2 * 11) % 89
    local function rnd(i) return (math.sin(seed * 12.9898 + i * 78.233) * 43758.5453) % 1 end
    local fill = U.clamp((p - 0.35) / 0.4, 0, 1)
    if fill > 0 then R(x1, y, wd * fill, h, {120 + math.floor(100 * (1 - fill)), 255, 150}, 230 * (1 - U.clamp((p - 0.8) / 0.2, 0, 1))) end
    for i = 1, 8 do
        local q = U.clamp((p - rnd(i) * 0.25) / 0.5, 0, 1)
        if q < 1 then
            local ang = rnd(10 + i) * 6.283
            local d = (1 - q) * (14 + 8 * rnd(20 + i)) * k
            local tx = x1 + rnd(30 + i) * wd
            R(tx + math.cos(ang) * d * 1.5 - k, y + h / 2 + math.sin(ang) * d - k, math.max(1, 2 * k), math.max(1, 2 * k), i % 2 == 0 and {200, 255, 210} or {110, 240, 140}, 255 * (0.4 + 0.6 * q))
        end
    end
    for i = n + 1, #pool do pool[i]:hide() end
end
function G.heal_off(holder) for _, o in ipairs(holder.hfx or {}) do o:hide() end end

-- the live preview on the settings window's Hit Effects tab (1.76): a sample bar in a hole left in the window,
-- taking a hit every 1.3 seconds. The kind of hit under the mouse, or each kind in turn; with Chunk Effect set to
-- one effect (not Match The Attack), that one.
local PV = {}
function G.preview_off(keep_cover)
    if PV.bg then for _, o in ipairs({PV.bg, PV.edge, PV.empty, PV.fill}) do o:hide() end end
    if PV.txt then PV.txt:hide() end
    if PV.frame then PV.frame:hide() end
    if PV.o1 then PV.o1:hide(); PV.o2:hide() end
    if not keep_cover and PV.cv then for _, o in ipairs(PV.cv) do o:hide() end end
    G.chunk_off(PV); G.marks_off(PV)
end
function G.preview_cover(hole)
    -- (1.81) a list open on the Hit Effects tab: the preview's gap is covered solid instead of the window being remade
    if not PV.cv then PV.cv = {rect(), rect(), rect()} end
    local b = W.drop and W.drop_box
    if not hole or not b then for _, o in ipairs(PV.cv) do o:hide() end; return false end
    local k0, gx, gy = W.k or 1, W.geo.x, W.geo.y
    box_at(PV.cv[1], hole.x, hole.y, hole.w, hole.h, W.pv_card or {30, 32, 44}, 255)
    local lx, ly = gx + U.round(b.x * k0), gy + U.round(b.y * k0)
    local lw, lh = U.round(b.w * k0), U.round(b.h * k0)
    local ax, ay = math.max(lx, hole.x), math.max(ly, hole.y)
    local bx, by = math.min(lx + lw, hole.x + hole.w), math.min(ly + lh, hole.y + hole.h)
    if bx > ax and by > ay then
        box_at(PV.cv[2], ax, ay, bx - ax, by - ay, b.e, 255)                         -- the list's edge...
        local i = math.max(1, U.round(k0))
        local cx, cy = math.max(lx + i, ax), math.max(ly + i, ay)
        local dx, dy = math.min(lx + lw - i, bx), math.min(ly + lh - i, by)
        if dx > cx and dy > cy then box_at(PV.cv[3], cx, cy, dx - cx, dy - cy, b.c, 255) else PV.cv[3]:hide() end   -- ...and inside
    else PV.cv[2]:hide(); PV.cv[3]:hide() end
    return true
end
-- (1.92.11) an HP Bar Style list open (the target's, or the bars over heads): the style under the mouse plays on a sample bar
-- beside the window, to its left (no room there: its right), level with the list. Its HP comes down in steps, so the hits show
G.SPV = nil
function G.style_preview(now)
    local P = G.SPV
    local l = W and W.open and W.drop and W.drop.list
    local is_style = false
    if l and W.geo and #l == #G.BAR_STYLES and l[1][1] == G.BAR_STYLES[1][1] and l[2][1] == G.BAR_STYLES[2][1] then is_style = true end      -- (not the Theme list)
    if not is_style or W.ghosting or (W.away and W.away()) then
        if P and P.on then for _, o in ipairs(P.parts) do o:hide() end; P.txt:hide(); G.style_off(P.h); P.on = false end
        return
    end
    if not P then
        P = {h = {}, hs = {}, last = 100}
        P.frame, P.bg, P.edge, P.empty, P.fill = rect(), rect(), rect(), rect(), rect()
        P.parts = {P.frame, P.bg, P.edge, P.empty, P.fill}
        P.txt = texts.new('', {pos = {x = 0, y = 0}, text = {font = 'Segoe UI', size = 10, red = 255, green = 215, blue = 90,
            stroke = {width = 1, alpha = 220, red = 0, green = 0, blue = 0}}, bg = {visible = false}, flags = {draggable = false}})
        G.SPV = P
    end
    P.on = true
    local i = tonumber((W.hover or ''):match('^drop_(%d+)$'))
    local style = i and l[i] and l[i][1] or W.drop.cur or 'classic'
    local words = style
    for _, q in ipairs(l) do if q[1] == style then words = q[2] end end
    local k0 = W.k or 1
    local fw, fh = U.round(300 * k0), U.round(80 * k0)
    local sw, sh = screen()
    local x0 = W.geo.x - fw - U.round(8 * k0)
    if x0 < 0 then x0 = math.min(W.geo.x + W.geo.w + U.round(8 * k0), math.max(0, sw - fw)) end
    local y0 = U.clamp(W.geo.y + U.round(((W.drop.y or 0) + 22) * k0), 0, math.max(0, sh - fh))
    box_at(P.frame, x0 - 2, y0 - 2, fw + 4, fh + 4, W.bcol or {200, 170, 90}, 255)
    box_at(P.bg, x0, y0, fw, fh, {12, 14, 22}, 255)
    P.txt:text(words); P.txt:size(math.max(7, U.round(9.5 * k0))); P.txt:pos(x0 + U.round(10 * k0), y0 + U.round(6 * k0)); P.txt:show()
    -- the HP: down a step every second, back up to full after a few
    local step = math.floor(now) % 6
    local cur = step >= 5 and 100 or (100 - step * 17)
    if cur < P.last then P.hs.drop = {from = cur, to = P.last, t0 = now} end
    P.last = cur
    local col = CLAIM.claimed
    local x, w = x0 + U.round(18 * k0), fw - U.round(36 * k0)
    local barh = math.max(4, U.round(9 * k0))
    local by = y0 + U.round(fh * 0.58)
    local fwid = U.round((w - 2) * cur / 100)
    box_at(P.edge, x, by, w, barh, col.edge)
    box_at(P.empty, x + 1, by + 1, w - 2, barh - 2, col.empty)
    if fwid > 0 then box_at(P.fill, x + 1, by + 1, fwid, barh - 2, col.fill) else P.fill:hide() end
    G.style_core(P.h, P.hs, style, x, by, w, barh, fwid, cur, col, now, k0, U.round(12 * k0 * 1.55),
        function(all) if all then P.edge:hide(); P.empty:hide(); P.fill:hide() end end)
end
-- (1.92.49) the Font tab's own words: each font's name in that font, over its tile, and a sample in yours. Made once
-- each (a font is set when a text is made, never each frame), and made again only when the window makes a new set of
-- its own pieces, which would otherwise be drawn over them
G.FT = nil
function G.font_tab(now)
    local T = G.FT
    local show = W and W.open and W.tab == 'font' and W.geo and G.FT_AT and not W.ghosting and not (W.away and W.away())
    if not show then
        if T and T.on then for _, t in ipairs(T.all) do t:hide() end; T.on = false end
        return
    end
    local cur = st.font or 'Arial'
    if not T or T.set ~= W.slabs or T.cur ~= cur then
        if T then for _, t in ipairs(T.all) do t:destroy() end end
        local function mk(font) return texts.new('', {pos = {x = -9999, y = -9999}, text = {font = font, size = 10, red = 235, green = 235, blue = 235,
            stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}}, bg = {visible = false}, flags = {draggable = false}}) end
        T = {set = W.slabs, cur = cur, names = {}, sample = {}, all = {}}
        for i, f in ipairs(G.FONTS) do T.names[i] = mk(f[1]); T.all[#T.all + 1] = T.names[i] end
        for i = 1, 3 do T.sample[i] = mk(cur); T.all[#T.all + 1] = T.sample[i] end
        G.FT = T
    end
    T.on = true
    local k, gx, gy = W.k or 1, W.geo.x, W.geo.y
    T.last = T.last or {}
    local function at(o, x, y, size, c, txt)
        local fs = math.max(6, U.round(size * k))
        local key = fs .. '|' .. c[1] .. ',' .. c[2] .. ',' .. c[3] .. '|' .. txt
        if T.last[o] ~= key then o:size(fs); o:color(c[1], c[2], c[3]); o:text(txt); T.last[o] = key end   -- (1.92.53) only when changed
        o:pos(U.round(gx + x * k), U.round(gy + y * k)); o:show()
    end
    local ss = {{'Apollyon Hound   87%', 13, {235, 235, 235}}, {'Readying Thrashing Assault', 10, {200, 200, 210}},
        {'-12,345     0:59     1h     0123456789', 10, {255, 107, 90}}}
    -- (1.92.51) pointing at a font's tile shows the sample in that font (set only when the tile under the mouse changes)
    local hi = tonumber((W.hover or ''):match('^font_(%d+)$'))
    local sf = hi and G.FONTS[hi] and G.FONTS[hi][1] or cur
    if T.sfont ~= sf then for _, o in ipairs(T.sample) do o:font(sf) end; T.sfont = sf end
    -- (1.92.52) centred in its box. (1.92.53) Each line is measured once per font and size and kept: measured every
    -- frame, its width now and then came back wrong for a frame and the line jumped to the left. A measure far from the
    -- guess is ignored, and text, size and colour are only set when they change
    T.wc = T.wc or {}
    local y = G.FT_AT.sample_y
    for i, q in ipairs(ss) do
        local o = T.sample[i]
        local fs = math.max(6, U.round(q[2] * k))
        local was = T.sw and T.sw[i]
        if not was or was.fs ~= fs or was.f ~= sf then
            o:size(fs); o:color(q[3][1], q[3][2], q[3][3]); o:text(q[1])
            T.sw = T.sw or {}; T.sw[i] = {fs = fs, f = sf}
        end
        local key = sf .. '|' .. i .. '|' .. fs
        local guess = #q[1] * fs * 0.56
        local w = T.wc[key]
        if not w then
            local e = o:extents()
            if e and e > guess * 0.5 and e < guess * 1.8 then T.wc[key] = e; w = e else w = guess end
        end
        o:pos(U.round(gx + 320 * k - w / 2), U.round(gy + y * k)); o:show()
        y = y + q[2] * 1.75
    end
    for i, f in ipairs(G.FONTS) do
        local c, r = (i - 1) % 3, math.floor((i - 1) / 3)
        local on = (cur:lower() == f[1]:lower()) or (f[1] == 'Trebuchet MS' and cur:lower() == 'trebuchet')
        at(T.names[i], 12 + c * 206 + 12, G.FT_AT.y0 + r * 38 + 8, 11, on and {255, 213, 74} or {235, 235, 235}, f[2])
    end
end
-- (1.92.48) the Font list open: the font under the mouse shown on a sample (a name, what it's doing, numbers)
G.FPV = nil
function G.font_preview(now)
    local P = G.FPV
    local l = W and W.open and W.drop and W.drop.list
    local is_font = l and W.geo and l[1] and l[1][1] == G.FONTS[1][1] and l[2] and l[2][1] == G.FONTS[2][1]
    if not is_font or W.ghosting or (W.away and W.away()) then
        if P and P.on then P.frame:hide(); P.bg:hide(); for _, t in ipairs(P.t) do t:hide() end; P.on = false end
        return
    end
    if not P then
        P = {frame = rect(), bg = rect(), t = {}}
        for i = 1, 4 do
            P.t[i] = texts.new('', {pos = {x = 0, y = 0}, text = {font = 'Arial', size = 10, red = 235, green = 235, blue = 235,
                stroke = {width = 1, alpha = 220, red = 0, green = 0, blue = 0}}, bg = {visible = false}, flags = {draggable = false}})
        end
        G.FPV = P
    end
    P.on = true
    local i = tonumber((W.hover or ''):match('^drop_(%d+)$'))
    local font = i and l[i] and l[i][1] or W.drop.cur or 'Arial'
    local k0 = W.k or 1
    local fw, fh = U.round(300 * k0), U.round(96 * k0)
    local sw, sh = screen()
    local x0 = W.geo.x - fw - U.round(8 * k0)
    if x0 < 0 then x0 = math.min(W.geo.x + W.geo.w + U.round(8 * k0), math.max(0, sw - fw)) end
    local y0 = U.clamp(W.geo.y + U.round(((W.drop.y or 0) + 22) * k0), 0, math.max(0, sh - fh))
    box_at(P.frame, x0 - 2, y0 - 2, fw + 4, fh + 4, W.bcol or {200, 170, 90}, 255)
    box_at(P.bg, x0, y0, fw, fh, {12, 14, 22}, 255)
    local lines = {
        {'Apollyon Hound', 13, {235, 235, 235}},
        {'Readying Thrashing Assault', 10, {200, 200, 210}},
        {'-12,345   0:59   1h   87%', 10, {255, 107, 90}},
        {'0123456789  Aa Bb Cc', 9, {150, 150, 160}},
    }
    local y = y0 + U.round(6 * k0)
    for n, q in ipairs(lines) do
        local t = P.t[n]
        t:font(font); t:size(math.max(7, U.round(q[2] * k0))); t:color(q[3][1], q[3][2], q[3][3])
        t:text(q[1]); t:pos(x0 + U.round(12 * k0), y); t:show()
        y = y + U.round((q[2] * 1.75) * k0)
    end
end
function G.preview(now)
    local r = W.open and (W.tab == 'effects' or W.tab == 'moments') and W.pv and W.spaces and W.spaces[1]
    local hole = r
    -- (1.80) a list of effects open: the preview moves out beside the window and plays the option under the mouse
    -- (1.92.11) the Chunk Effect list on any tab gets it too
    local chunk_list = W.open and W.drop and W.drop.list and W.drop.list[2] and W.drop.list[2][1] == 'match' and W.drop.list[1][1] == 'fall'
    local d = W.open and W.drop and W.drop.list and W.geo and ((W.tab == 'effects' and W.pv_rows and W.pv_rows[W.drop.name]) or chunk_list)
    local pick_fx, pick_kind
    if r and W.drop and W.tab == 'effects' then
        G.preview_cover(hole)                           -- any list open: the gap is covered, the preview (if any) moves out
        if not d then return G.preview_off(true) end
    else G.preview_cover(nil) end
    if d then
        local k0 = W.k or 1
        local fw, fh = U.round(300 * k0), U.round(92 * k0)
        local sw, sh = screen()
        -- (1.92.8) to the window's left, level with the list that's open (no room there: the right)
        local fx0 = W.geo.x - fw - U.round(8 * k0)
        if fx0 < 0 then fx0 = math.min(W.geo.x + W.geo.w + U.round(8 * k0), math.max(0, sw - fw)) end
        local fy0 = U.clamp(W.geo.y + U.round(((W.drop.y or 0) + 22) * k0), 0, math.max(0, sh - fh))
        r = {x = fx0, y = fy0, w = fw, h = fh}
        local i = tonumber((W.hover or ''):match('^drop_(%d+)$'))
        pick_fx = i and W.drop.list[i] and W.drop.list[i][1] or W.drop.cur
        local rk = W.pv_rows and W.pv_rows[W.drop.name]
        pick_kind = rk and rk ~= 'any' and rk or nil
    end
    if not r or W.ghosting or (W.away and W.away()) then return G.preview_off() end
    if PV.tab ~= W.tab then PV.tab, PV.n, PV.hp, PV.dr = W.tab, nil, 100, nil; D.marks.pv = nil end
    if not PV.bg then
        PV.frame = rect()                               -- (1.80) a frame, for the preview beside the window
        PV.bg, PV.edge, PV.empty, PV.fill = rect(), rect(), rect(), rect()
        PV.o1, PV.o2 = rect(), rect()                   -- (1.81) the bar's own piece, for effects like Fall (made last: on top)
        PV.txt = texts.new('', {pos = {x = 0, y = 0}, text = {font = 'Segoe UI', size = 10, red = 255, green = 215, blue = 90,
            stroke = {width = 1, alpha = 220, red = 0, green = 0, blue = 0}}, bg = {visible = false}, flags = {draggable = false}})
    end
    local k = W.k or 1
    if d then box_at(PV.frame, r.x - 2, r.y - 2, r.w + 4, r.h + 4, W.bcol or {200, 170, 90}, 255) else PV.frame:hide() end
    box_at(PV.bg, r.x, r.y, r.w, r.h, {12, 14, 22}, 255)
    local step = 1.3
    local n = math.floor(now / step)
    if W.tab == 'effects' then                  -- (1.81.1) the demo's monster moves, loaded ahead (cheap once loaded)
        G.clip_ready(G.DEMO_BM[n % #G.DEMO_BM + 1], now); G.clip_ready(G.DEMO_BM[(n + 1) % #G.DEMO_BM + 1], now)
    end
    local hp = 100 - (n % 11) * 9
    local hov = W.pv_rows and W.pv_rows[W.hover or '']
    local MO = {'noeffect', 'resist', 'miss', 'guard', 'shield', 'kill', 'stamp', 'cure', 'song', 'buff'}
    local moment = W.tab == 'moments' and (hov or MO[n % #MO + 1]) or nil
    local kind = moment and 'slash' or pick_kind or (hov ~= 'any' and hov) or G.HIT_KINDS[n % #G.HIT_KINDS + 1][1]
    if moment then hp = (PV.hp or 100) <= 0 and 100 or ((moment == 'kill') and 0 or (PV.hp or 100)) end
    if pick_fx and PV.pick ~= pick_fx then              -- another option under the mouse: its hit now
        PV.pick, PV.n, PV.hp = pick_fx, nil, 100
        if hp >= 100 then hp = 88 end
    elseif not pick_fx then PV.pick = nil end
    if moment and PV.n ~= n then                        -- a new moment
        local mm = {k = moment, t = now}
        if moment == 'miss' then mm.w = n % 2 == 0 and 'Miss' or 'Evade'
        elseif moment == 'resist' then mm.w = 'Resist'
        elseif moment == 'guard' then mm.w = ({'Parry', 'Block', 'Counter'})[math.floor(n / 8) % 3 + 1]
        elseif moment == 'shield' then mm.ss = n % 2 == 0 or nil
        elseif moment == 'stamp' then mm.icon, mm.an, mm.clip = D.stamp_demo(math.floor(n / 8) % 5 + 1, now)
        elseif moment == 'cure' or moment == 'song' or moment == 'buff' then    -- (1.92.3) a real spell's own effect first
            local l = G.MO_DEMO_SP[moment]
            mm.clip = G.spell_clip(l[math.floor(n / 8) % #l + 1])
            for _, sn in ipairs(l) do G.enf_ready(G.spell_clip(sn), now) end
        end
        if moment ~= 'kill' and st.moments[moment] ~= false then D.marks.pv = {mm} end
        if moment == 'shield' and not mm.ss then hp = math.max(20, (PV.hp or 100) - 6) end         -- Phalanx: a smaller hit still lands
        if moment == 'kill' and (PV.hp or 100) < 30 then hp = 100 end     -- (a little HP first, so there's a piece to burst)
    end
    if PV.n ~= n then                                   -- a new hit
        local prev = PV.hp or 100
        PV.n, PV.hp = n, hp
        if hp < prev then
            local fx = st.chunk_fx ~= 'match' and (st.chunk_fx or 'fall') or G.kind_fx(kind)
            if pick_fx then fx = pick_fx == 'match' and G.kind_fx(kind) or pick_fx end
            PV.dr = {t0 = now, from = hp, to = prev, fx = fx, kind = kind, crit = (n % 5 == 2) or nil,
                el = FX_ELEM[kind] or (kind == 'breath' and n % 8) or nil, mb = (FX_ELEM[kind] and n % 4 == 1) or nil,
                mp = kind == 'drain' and n % 2 == 1 or nil}
            PV.dr.an = G.demo_an(kind, n, PV.dr.el)
            if kind == 'blue' then
                PV.dr.bm = G.DEMO_BM[n % #G.DEMO_BM + 1]
                G.clip_ready(G.DEMO_BM[(n + 1) % #G.DEMO_BM + 1], now)      -- (1.81.1) the next one, loaded ahead
            end
            local dsn = G.DEMO_SN[kind] and G.DEMO_SN[kind][n % 2 + 1]     -- (1.92) a real spell's own effect, when the pick is an animation
            if dsn and fx == 'anim_spell' and G.spell_clip(dsn) then
                PV.dr.sn = dsn
                for _, sn in ipairs(G.DEMO_SN[kind]) do G.enf_ready(G.spell_clip(sn), now) end
            elseif fx == 'anim_spell' then PV.dr.fx = 'anim_mix' end
        end
    end
    local bw2 = r.w - U.round(36 * k)
    local x, by = r.x + U.round(18 * k), r.y + U.round(r.h * 0.58)
    local barh = math.max(4, U.round(9 * k))
    local fill = {245, 95, 85}
    box_at(PV.edge, x, by, bw2, barh, {70, 14, 12})
    box_at(PV.empty, x + 1, by + 1, bw2 - 2, barh - 2, {55, 22, 22})
    local inner = bw2 - 2
    local fw = U.round(inner * PV.hp / 100)
    if fw > 0 then box_at(PV.fill, x + 1, by + 1, fw, barh - 2, fill) else PV.fill:hide() end
    if W.tab == 'moments' then G.marks_draw(PV, 'pv', x + 1, by + 1, inner, barh - 2, k, 1, now, fw) else G.marks_off(PV) end
    local dr = PV.dr
    if dr and now - dr.t0 < G.chunk_len(dr.fx) then
        local p = (now - dr.t0) / G.chunk_len(dr.fx)
        G.drop_piece(PV, PV.o1, PV.o2, x + 1 + U.round(inner * dr.from / 100), x + 1 + U.round(inner * dr.to / 100), by + 1, barh - 2, p, k, 1, dr)
    else G.chunk_off(PV); PV.o1:hide(); PV.o2:hide() end
    local words = 'Preview'
    if moment then
        local MW = {noeffect = 'No Effect', blu_caster = 'Blue Magic Over The Caster', resist = 'Resists', miss = 'Misses And Evades', guard = 'Parry, Block And Counter', shield = 'Stoneskin And Phalanx',
            kill = 'Killing Blow', stamp = 'Enfeebles Landing', cure = 'Cures', song = 'Songs', buff = 'Buffs Landing'}
        words = (MW[moment] or tostring(moment)) .. ((type(st.moments) == 'table' and st.moments[moment] == false) and '  (Off)' or '')
    elseif dr then
        local kn, fn = dr.kind, dr.fx
        for _, q in ipairs(G.HIT_KINDS) do if q[1] == dr.kind then kn = q[2] end end
        for _, q in ipairs(G.CHUNK_FX) do if q[1] == dr.fx then fn = q[2] end end
        if dr.fx == 'anim_spell' then
            local sc = dr.sn and dr.sn:match('^Skillchain: (.+)$')
            fn = sc and ("Skillchain's Own Effect: " .. sc) or (G.SPELL_PICK[2] .. (dr.sn and (': ' .. dr.sn) or ''))
        end
        words = (st.chunk_fx == 'match' and (kn .. '  >  ') or '') .. fn .. (dr.crit and '  (Critical)' or '') .. (dr.mb and '  (Magic Burst)' or '')
    end
    PV.txt:text(words); PV.txt:size(math.max(7, U.round(9.5 * k))); PV.txt:pos(r.x + U.round(10 * k), r.y + U.round(6 * k)); PV.txt:show()
end

-- the drawing itself, for any bar: holder.sty is its own pool of rects; off(all) hides the bar's classic parts
-- (all = false: only its pale chunk and the falling piece); amul fades it all (bars over heads fade out)
function G.style_core(holder, hs, style, x, by, w, barh, fw, cur, col, now, k, fh, off, amul, n_dots)
    local pool = holder.sty
    if not pool then pool = {}; holder.sty = pool end
    if holder.sty_of ~= style then                          -- (1.93) another style: its pieces made afresh (some are pictures)
        for _, o in ipairs(pool) do o:destroy() end
        pool = {}; holder.sty, holder.sty_of = pool, style
    end
    local n = 0
    amul = amul or 1
    local function R(px, py, pw, ph, c, a, pic)
        n = n + 1
        local o = pool[n]
        if not o then
            if pic then o = picture(); o:path(windower.addon_path .. 'img/bars/' .. pic .. '.png') else o = rect() end
            pool[n] = o
        end
        box_at(o, U.round(px), U.round(py), math.max(1, U.round(pw)), math.max(1, U.round(ph)), c, math.floor(U.clamp((a or 255) * amul, 0, 255)))
    end
    local function classic_off() off(true) end
    local fill, WHITE, BLACK = col.fill, {255, 255, 255}, {0, 0, 0}
    local inner = w - 2
    local hx = col.half and (inner - math.min(fw, inner)) / 2 or 0      -- (emptying toward the middle: where the HP starts)
    local e = math.max(1, U.round(k))
    if style == 'crystal' then
        classic_off()
        local N, gap = 10, math.max(2, U.round(3 * k))
        local cw, ch = (w - gap * (N - 1)) / N, barh * 2.2
        local y0 = by + barh / 2 - ch / 2
        local glint = (now * 0.7) % 1.8 * N                  -- the glint runs along, then rests a moment
        for i = 1, N do
            local cx0 = x + (i - 1) * (cw + gap)
            local f = U.clamp((cur - (i - 1) * 10) / 10, 0, 1)
            R(cx0, y0, cw, ch, {18, 16, 26}, 210)                                   -- the setting
            R(cx0 + e, y0 + e, cw - 2 * e, ch - 2 * e, mix(fill, BLACK, 0.72), 170)   -- dark glass
            if f > 0 then
                local fh2 = (ch - 2 * e) * f
                local top = y0 + e + (ch - 2 * e - fh2)
                R(cx0 + e, top, cw - 2 * e, fh2, fill, 245)                           -- lit from the bottom up
                R(cx0 + e, top, math.max(1, (cw - 2 * e) * 0.32), fh2, mix(fill, WHITE, 0.55), 215)   -- the facet's light
                if f >= 1 and math.abs(glint - i + 0.5) < 0.7 then R(cx0 + cw * 0.55, y0 + 2 * e, math.max(1, cw * 0.18), ch * 0.4, WHITE, 230) end
            end
            R(cx0 + cw / 2 - e, y0 - 2 * e, 2 * e, 2 * e, mix(fill, WHITE, 0.3), f > 0 and 230 or 70)   -- the point on top
        end
        G.popping = true
    elseif style == 'cells' then
        classic_off()
        local N, gap = 10, math.max(2, U.round(2 * k))
        local cw, ch = (w - gap * (N - 1)) / N, math.max(barh, U.round(barh * 1.4))
        local y0 = by + barh / 2 - ch / 2
        local lit = math.ceil(cur / 10 - 0.0001)
        local c = hs.cells
        if not c then c = {lit = lit, falls = {}}; hs.cells = c end
        if lit < c.lit then for i = lit + 1, c.lit do c.falls[#c.falls + 1] = {i = i, t0 = now} end end
        c.lit = lit
        for i = 1, N do
            local cx0 = x + (i - 1) * (cw + gap)
            local f = U.clamp((cur - (i - 1) * 10) / 10, 0, 1)
            R(cx0, y0, cw, ch, col.edge, 230)
            R(cx0 + e, y0 + e, cw - 2 * e, ch - 2 * e, col.empty, 230)
            if f > 0 then
                R(cx0 + e, y0 + e, (cw - 2 * e) * f, ch - 2 * e, fill, 255)
                R(cx0 + e, y0 + e, (cw - 2 * e) * f, math.max(1, (ch - 2 * e) * 0.3), mix(fill, WHITE, 0.45), 230)
            end
        end
        for j = #c.falls, 1, -1 do
            local fl = c.falls[j]
            local p = (now - fl.t0) / 0.8
            if p >= 1 then table.remove(c.falls, j)
            else
                local cx0 = x + (fl.i - 1) * (cw + gap)
                local drop, spread = p * p * 34 * k, p * 7 * k
                local fc = mix(fill, WHITE, 0.5 * (1 - p))
                R(cx0 - spread, y0 + drop, cw / 2 - e, ch, fc, 255 * (1 - p))                  -- it cracks in two...
                R(cx0 + cw / 2 + e + spread, y0 + drop * 1.2, cw / 2 - e, ch, fc, 255 * (1 - p)) -- ...and both halves fall
                G.popping = true
            end
        end
    elseif style == 'trail' then
        off(false)
        local tr = hs.trail
        if not tr then tr = {v = cur, last = cur, hold = 0, t = now}; hs.trail = tr end
        local dt = math.min(0.2, now - tr.t); tr.t = now
        if cur > tr.v then tr.v = cur end
        if cur < tr.last then
            tr.flash = now
            if tr.v <= tr.last + 0.01 then tr.hold = now + 0.9 end    -- a pause only when nothing was draining (fast hits don't stop it)
        end
        tr.last = cur
        if now > tr.hold and tr.v > cur then tr.v = math.max(cur, tr.v - 25 * dt) end     -- drains slowly, after a pause
        if tr.v > cur + 0.01 then
            local x0 = x + 1 + hx + fw
            local tw = inner * tr.v / 100 - fw
            local hot = tr.flash and now - tr.flash < 0.35
            if col.half then tw = tw / 2 end
            R(x0, by + 1, tw, barh - 2, hot and {255, 248, 215} or {215, 55, 40}, 240)
            if col.half then R(x + 1 + hx - tw, by + 1, tw, barh - 2, hot and {255, 248, 215} or {215, 55, 40}, 240); R(x + 1 + hx - tw, by - e, 2 * e, barh + 2 * e, {255, 225, 150}, 220) end
            R(x0 + tw - 2 * e, by - e, 2 * e, barh + 2 * e, {255, 225, 150}, 220)           -- a spark at its end
            G.popping = true
        end
    elseif style == 'gold' then
        classic_off()
        local GOLD, DEEP = {226, 186, 92}, {78, 56, 20}
        R(x - 2 * e, by - 2 * e, w + 4 * e, barh + 4 * e, DEEP, 235)
        R(x - e, by - e, w + 2 * e, barh + 2 * e, GOLD, 255)
        R(x, by, w, barh, {14, 11, 16}, 245)
        if fw > 0 then
            local h3 = math.max(1, (barh - 2) / 3)
            R(x + 1 + hx, by + 1, fw, h3, mix(fill, WHITE, 0.5), 255)                 -- shine on top,
            R(x + 1 + hx, by + 1 + h3, fw, h3, fill, 255)                             -- the colour,
            R(x + 1 + hx, by + 1 + 2 * h3, fw, barh - 2 - 2 * h3, mix(fill, BLACK, 0.35), 255)   -- and shade under it
        end
        local js = barh + 6 * e
        local sp = 0.5 + 0.5 * math.sin(now * 2.2)
        for _, jx in ipairs({x - js * 0.75, x + w + js * 0.75 - js}) do              -- the jewels at the ends
            local jy = by + barh / 2 - js / 2
            R(jx, jy, js, js, GOLD, 255)
            R(jx + 1.5 * e, jy + 1.5 * e, js - 3 * e, js - 3 * e, {150, 22, 34}, 255)
            R(jx + js * 0.25, jy + js * 0.22, js * 0.22, js * 0.22, WHITE, 110 + 130 * sp)
        end
        G.popping = true
    elseif style == 'divider' then
        classic_off()
        local GOLD = {226, 186, 92}
        local lead = holder.lead or 0                       -- (over monsters: the level's part, joined on at the left)
        local x0, w0 = x - lead, w + lead
        local r = math.max(2, math.floor(barh / 2))         -- the ends are round
        local function pill(px, py, pw, ph, rr, c, a)
            R(px + rr, py, pw - 2 * rr, ph, c, a); R(px, py, rr, ph, c, a, 'cap_l'); R(px + pw - rr, py, rr, ph, c, a, 'cap_r')
        end
        pill(x0 - e, by - e, w0 + 2 * e, barh + 2 * e, r + e, GOLD, 255)
        pill(x0, by, w0, barh, r, {16, 15, 22}, 255)
        -- the HP (every piece is always asked for, so each one keeps its place in the pool; none left: see-through)
        local fl = lead == 0 and r or 0
        local mid = math.max(0, math.min(fw, w - r) - fl)
        local mx, capl, capr = x + fl, fl > 0 and fw > 0, fw > w - r
        if col.half then                                    -- (its ends are square until it's full again)
            local full = fw >= w - 1
            mx, mid = full and x + r or x + (w - fw) / 2, full and w - 2 * r or math.max(0, fw)
            if not full and mid > w - 2 * r then mx, mid = x + r, w - 2 * r end
            capl, capr = full, full
        end
        local h1 = math.max(1, U.round(barh * 0.4))
        R(mx, by, mid, barh, fill, mid > 0 and 255 or 0)
        R(mx, by, mid, h1, mix(fill, WHITE, 0.3), mid > 0 and 255 or 0)
        R(x, by, math.min(r, fw), barh, fill, capl and 255 or 0, 'cap_l')
        R(x + w - r, by, fw - (w - r), barh, fill, capr and 255 or 0, 'cap_r')
        R(x - e, by, e, barh, GOLD, lead > 0 and 255 or 0)
        -- the gold line over it, fading out to both sides, with a gem in the middle
        local ccx, ly = x0 + w0 / 2, by - e - math.max(3, U.round(4 * k))
        local g = math.max(6, U.round(8 * k))
        local seg = w0 * 0.42 / 3
        if fh > 0 then ly = by + barh; g = math.max(6, U.round(6 * k)) end          -- (the target's bar: its name is right above, so only the gem, on the rim)
        for i, a in ipairs(fh > 0 and {} or {245, 170, 80}) do
            local d = g / 2 + 2 * e + (i - 1) * seg
            R(ccx + d, ly, seg, e, GOLD, a); R(ccx - d - seg, ly, seg, e, GOLD, a)
        end
        R(ccx - g / 2, ly + e / 2 - g / 2, g, g, {150, 185, 255}, 255, 'gem')
    elseif style == 'ring' then
        classic_off()
        local N = n_dots or 48
        local ccx, ccy = x + w / 2, by - fh / 2 + barh / 2
        local rx, ry = w / 2 + 8 * k, (fh + barh) / 2 + 9 * k
        if fh == 0 then rx, ry = w / 2 + 4 * k, barh / 2 + 4 * k end      -- (over heads: round the bar alone)
        local d = math.max(2, U.round(3 * k))
        local lit = cur / 100 * N
        for i = 0, N - 1 do
            local a = -math.pi / 2 + 2 * math.pi * (i + 0.5) / N
            local px, py = ccx + rx * math.cos(a) - d / 2, ccy + ry * math.sin(a) - d / 2
            if i < lit then R(px, py, d, d, fill, 245) else R(px, py, d, d, mix(col.empty, WHITE, 0.25), 170) end
        end
        if cur > 0 and cur < 100 then                       -- the end of the lit part glows
            local a = -math.pi / 2 + 2 * math.pi * lit / N
            local px, py = ccx + rx * math.cos(a), ccy + ry * math.sin(a)
            local pg = 0.5 + 0.5 * math.sin(now * 6)
            R(px - d * 1.5, py - d * 1.5, d * 3, d * 3, mix(fill, WHITE, 0.5), 90 + 90 * pg)
            G.popping = true
        end
    elseif style == 'pulse' then
        if cur > 0 and cur <= 25 then
            local fast = cur <= 10
            local p = 0.5 + 0.5 * math.sin(now * (fast and 10 or 5))
            local c = fast and {255, 70, 50} or fill
            local g1, g2 = U.round(7 * k), U.round(3 * k)
            R(x - g1, by - g1, w + 2 * g1, barh + 2 * g1, c, 55 * p)
            R(x - g2, by - g2, w + 2 * g2, barh + 2 * g2, c, 120 * p)
            R(x, by, w, barh, col.edge, 255)
            R(x + 1, by + 1, w - 2, barh - 2, col.empty, 255)
            if fw > 0 then R(x + 1 + hx, by + 1, fw, barh - 2, mix(c, WHITE, 0.55 * p), 255) end
            G.popping = true
        end
    end
    for i = n + 1, #pool do pool[i]:hide() end
end
function G.style_bar(u, x, by, w, barh, fw, cur, col, now, k, hs, fh)
    G.style_core(u, hs, st.bar_style or 'classic', x, by, w, barh, fw, cur, col, now, k, fh, function(all)
        if all then u.bar_edge:hide(); u.bar_empty:hide(); u.bar_fill:hide() end
        u.bar_chunk:hide(); u.bar_drop:hide(); u.bar_drop2:hide()
    end)
end
function G.style_off(holder) for _, o in ipairs(holder.sty or {}) do o:hide() end; G.chunk_off(holder); G.heal_off(holder); G.marks_off(holder) end
function G.style_gone(holder)
    for _, o in ipairs(holder.sty or {}) do o:destroy() end; holder.sty = nil
    for _, o in ipairs(holder.cfx or {}) do o:destroy() end; holder.cfx = nil
    for _, o in ipairs(holder.hfx or {}) do o:destroy() end; holder.hfx = nil
    G.marks_off(holder)
    for _, o in ipairs(holder.mk or {}) do o:destroy() end; holder.mk = nil
    if holder.mkt then holder.mkt:destroy(); holder.mkt = nil end
    if holder.mki then holder.mki:destroy(); holder.mki = nil end
end

-- (1.92) debuff icons come and go with a show: one that lands drops in big and settles with a burst of its colour,
-- one that wears off rises away in a puff of smoke, and the others slide over to fill the gap.
-- A new target shows its debuffs straight away (none of them "lands" just because you looked at it).
G.DEB_LAND, G.DEB_GONE = 0.55, 0.85
G.DEB_C = {bad = {255, 95, 120}, good = {120, 235, 150}, smoke = {215, 210, 228}}
function G.deb_begin(u, tid, now)
    local same = u.deb_tid == tid and now - (u.deb_t or -1e9) < 0.5      -- (drawn a moment ago, same mob: else start fresh)
    if st.deb_fx == false or D.away then same = false end                  -- (switched off: they just appear and go)
    if not same then
        G.deb_off(u)
        u.deb_last, u.deb_pos, u.deb_born, u.deb_st = {}, {}, {}, {}
    end
    u.deb_tid, u.deb_t, u.deb_same = tid, now, same
    u.deb_seen = {}
    return same
end
-- where one icon goes this frame: slid from where it was, and big while it lands. Returns x, y, size, alpha
function G.deb_place(u, e, path, ix, iy, di, bad, now)
    local key = e.status
    u.deb_seen[key] = {path = path, x = ix, y = iy, sz = di, bad = bad}
    local lp = u.deb_pos[key]
    local x, y = ix, iy
    if lp and u.deb_same then                                    -- slide: most of the way each frame, quick but smooth
        local f = 1 - math.exp(-(now - lp.t) * 16)
        x, y = lp.x + (ix - lp.x) * f, lp.y + (iy - lp.y) * f
        if math.abs(x - ix) < 0.6 and math.abs(y - iy) < 0.6 then x, y = ix, iy end
    end
    u.deb_pos[key] = {x = x, y = y, t = now}
    u.deb_st = u.deb_st or {}
    if u.deb_born[key] == nil then                               -- first seen: did it just land?
        local fresh = u.deb_same and (not e.start or now - e.start < 1.5)
        u.deb_born[key] = fresh and now or false
    elseif e.start and u.deb_st[key] and math.abs(e.start - u.deb_st[key]) > 1 and now - e.start < 1 then
        u.deb_born[key] = now                                    -- cast again on top of itself: it lands again
    end
    u.deb_st[key] = e.start
    local born = u.deb_born[key]
    local land = born and now - born < G.DEB_LAND and (now - born) / G.DEB_LAND
    if not land then G.deb_burst(u, key, nil); return U.round(x), U.round(y), di, 255 end
    -- drops in at twice the size and settles, overshooting a touch (an "ease out back")
    local q = land - 1
    local e2 = 1 + 2.7 * q * q * q + 1.7 * q * q
    local s = 2.1 - 1.1 * e2
    local sz = math.max(2, U.round(di * s))
    G.deb_burst(u, key, {cx = x + di / 2, cy = y + di / 2, sz = di, p = land, c = bad and G.DEB_C.bad or G.DEB_C.good}, now)
    return U.round(x + (di - sz) / 2), U.round(y + (di - sz) / 2), sz, math.floor(255 * math.min(1, land * 5))
end
function G.deb_frame(a, h, cx, cy, size, p, c, al, now)
    local ready = G.an_ready(a, now)
    if ready and a.old then for _, pic in ipairs(a.old) do pic:destroy() end a.old = nil end
    local sz = U.round(size)
    local ax, ay = U.round(cx - sz / 2), U.round(cy - sz / 2)
    local fi = math.min(#a.pics, math.floor(p * #a.pics) + 1)
    -- (1.92.26) only the frame on show is moved, sized and coloured
    for i, pic in ipairs(a.pics) do if ready and i == fi then pic:pos(ax, ay); pic:size(sz, sz); pic:color(c[1], c[2], c[3]); pic:alpha(al) else pic:alpha(0) end end
    for i, pic in ipairs(a.old or {}) do if i == fi then pic:pos(ax, ay); pic:size(sz, sz); pic:color(c[1], c[2], c[3]); pic:alpha(al) else pic:alpha(0) end end
end
function G.deb_burst(u, key, b, now)
    u.deb_h = u.deb_h or {}
    local h = u.deb_h[key]
    if not b then if h and h.anim then G.anim_free(h) end return end
    if not G.fx_ok then return end
    if not h then h = {}; u.deb_h[key] = h end
    local a = G.anim_set('deb', 'land', h, now)
    if h.anim and h.anim ~= a then G.anim_free(h) end
    if not a then return end
    h.anim, a.owner, a.last = a, h, now
    G.anim_on_top(a, G.newest_in(u), now, h)
    G.deb_frame(a, h, b.cx, b.cy, b.sz * 2.9, b.p, b.c, 255, now)
end
-- after the icons: the ones that were there last frame and aren't now wear off where they were
function G.deb_end(u, now)
    u.deb_gh = u.deb_gh or {}
    if u.deb_same then
        for key, w in pairs(u.deb_last or {}) do
            if not u.deb_seen[key] and w.path then
                local pos = u.deb_pos[key]
                u.deb_gh[#u.deb_gh + 1] = {path = w.path, x = pos and pos.x or w.x, y = pos and pos.y or w.y, sz = w.sz, bad = w.bad, t0 = now, h = {}}
            end
        end
    end
    for key in pairs(u.deb_last or {}) do
        if not u.deb_seen[key] then u.deb_pos[key] = nil; u.deb_born[key] = nil; if u.deb_st then u.deb_st[key] = nil end; G.deb_burst(u, key, nil) end
    end
    u.deb_last = u.deb_seen
    u.gpic = u.gpic or {}
    local n = 0
    for j = #u.deb_gh, 1, -1 do
        local g = u.deb_gh[j]
        local p = (now - g.t0) / G.DEB_GONE
        if p >= 1 or #u.deb_gh - j >= 6 then                     -- done (or too many at once: the oldest go)
            if g.h.anim then G.anim_free(g.h) end
            table.remove(u.deb_gh, j)
        end
    end
    for _, g in ipairs(u.deb_gh) do
        local p = (now - g.t0) / G.DEB_GONE
        n = n + 1
        local o = u.gpic[n]
        if not o then o = picture(); u.gpic[n] = o end
        -- the icon: greys, swells a little and floats up as it fades
        local s = 1 + 0.3 * p
        local sz = math.max(2, U.round(g.sz * s))
        local rise = g.sz * 0.75 * (1 - (1 - p) * (1 - p))
        local grey = math.floor(255 - 115 * math.min(1, p * 2))
        if o._want ~= g.path then o._want = g.path; o:path(g.path) end
        o:pos(U.round(g.x + (g.sz - sz) / 2), U.round(g.y + (g.sz - sz) / 2 - rise)); o:size(sz, sz)
        o:color(grey, grey, grey); o:alpha(math.floor(255 * (1 - p) ^ 1.7)); o:show()
        -- the smoke: pale, with a hint of the debuff's colour
        if G.fx_ok then
            local a = G.anim_set('deb', 'puff', g.h, now)
            if g.h.anim and g.h.anim ~= a then G.anim_free(g.h) end
            if a then
                g.h.anim, a.owner, a.last = a, g.h, now
                G.anim_on_top(a, G.newest_in(u), now, g)
                local tint = g.bad and G.DEB_C.bad or G.DEB_C.good
                local c = {math.floor(G.DEB_C.smoke[1] * 0.8 + tint[1] * 0.2), math.floor(G.DEB_C.smoke[2] * 0.8 + tint[2] * 0.2), math.floor(G.DEB_C.smoke[3] * 0.8 + tint[3] * 0.2)}
                G.deb_frame(a, g.h, g.x + g.sz / 2, g.y + g.sz / 2 - g.sz * 0.2, g.sz * 2.6, p, c, 255, now)
            end
        end
        if n > 0 then G.popping = true end
    end
    for m = n + 1, #u.gpic do u.gpic[m]:hide() end
end
function G.deb_off(u)
    for _, h in pairs(u.deb_h or {}) do if h.anim then G.anim_free(h) end end
    for _, g in ipairs(u.deb_gh or {}) do if g.h.anim then G.anim_free(g.h) end end
    u.deb_h, u.deb_gh = {}, {}
    for _, o in ipairs(u.gpic or {}) do o:hide() end
end

-- a mob box: name (centred), HP, the thin bar, what it's doing, and (target only) its debuffs
function G.draw_mob(b, t, now)
    local bs = bset(b)
    local u = b.ui
    local k = bs.scale
    local full, foc = b.key == 'target', b.key == 'focus'
    local w = U.round(bs.width * k)
    local pad = st.panel and U.round(6 * k) or 0
    local fn = U.round(17 * k)
    local fh = U.round(fn * 1.55)
    local barh = math.max(3, U.round(9 * k))
    local is = U.round(22 * k)
    local fa = U.round(13 * k)
    local di = U.round(22 * k)
    local ft = math.max(6, U.round(8 * k))
    local th = st.timers and U.round(ft * 1.6) or 0
    local gap = U.round(4 * k)

    local list = {}
    local friend = t.spawn_type ~= 16 and (t.id == D.me_id or t.in_party or t.in_alliance or t.spawn_type == 14 or t.friend)
    local show_buffs = ((t.id == D.me_id) and st.my_buffs or (t.id ~= D.me_id and st.party_buffs)) and not G.equip_open
    local icons = full or foc and st.focus.icons ~= false
    if icons and friend and show_buffs then
        -- yourself, a party member or a trust: their buffs, in the game's own order (as its icons are)
        list = t.demo_buffs or D.friend_buffs(t, now)
    elseif icons and (st.debuffs or st.mob_buffs) and not friend then
        if D.demo or t.demo_debuffs then
            for _, e in ipairs(t.demo_debuffs or D.demo_debuffs(now)) do if e.buff and st.mob_buffs or not e.buff and st.debuffs then list[#list + 1] = e end end
        else
            for _, e in pairs(D.mobs[t.id] or {}) do
                if e.buff then if st.mob_buffs and D.mbuff_on(e.status) then list[#list + 1] = e end
                elseif st.debuffs and (not st.mine_only or e.mine) then list[#list + 1] = e end
            end
        end
        -- a mob: in the order they landed, as the game adds icons (oldest first)
        table.sort(list, function(a, c)
            if not a.buff ~= not c.buff then return not a.buff end           -- (its own buffs after them)
            if (a.start or 0) ~= (c.start or 0) then return (a.start or 0) < (c.start or 0) end
            return (a.status or 0) < (c.status or 0)
        end)
    end
    -- small icons, all on one row: they shrink further when there are many, so they always fit
    local nd = math.min(#list, #u.cell)
    local igap = math.max(4, U.round(6 * k))
    di = U.round(15 * k)
    if nd > 0 then di = math.max(6, math.min(di, math.floor((w + igap) / nd) - igap)) end
    -- the timer font: two or three characters must fit in an icon's width (plus the gap)
    ft = math.max(6, math.min(U.round(di * 0.5), math.floor((di + igap) / 1.75)))
    th = st.timers and U.round(ft * 1.5) or 0
    -- with times under them, each icon gets the room its time needs ("4:05" is wider than a small icon), so
    -- two times never run into each other
    local istep = di + igap
    if st.timers then istep = math.max(istep, U.round(ft * 3.4) + math.max(3, U.round(3 * k))) end   -- (a point of font is 1.33 pixels)
    -- buffs BuffBar shows big are big here too (on friends: you and your party), at the front of the row
    -- nearest the bar
    local bigset = friend and st.bb_big and (BB.get() or {}).bigset or nil
    local nbig = 0
    if friend and st.bb_big then for n = 1, nd do if list[n].big or (bigset and bigset[list[n].status]) then nbig = nbig + 1 end end end
    local bd = U.round(di * 2)
    local bigw = nbig > 0 and nbig * (bd + igap) or 0
    local per = math.max(1, math.floor((w - bigw + igap) / istep))
    local drows = (nd - nbig) > 0 and math.ceil((nd - nbig) / per) or (nbig > 0 and 1 or 0)
    local a = nil
    if st.action then
        if D.demo then a = full and D.demo_act(now) or nil else a = D.acts[t.id] end
    end

    local bblk = barh + 2 + math.max(2, U.round(2 * k)) + U.round(2 * k)   -- the bar and what's just under it
    local free = full and st.act_place == 'free'      -- (1.92.59) the line in its own box, anywhere
    local ah = (st.action and not free) and (gap + line_h(is, fa) + U.round(6 * k)) or 0  -- the "what it's doing" line
    -- (1.94) the small line above the name: level, job and ID (its room is kept while you've a monster targeted)
    local beside, left_s, right_s = full and not friend and st.info_place == 'beside', nil, nil      -- (1.99) level | name | job (ID), on one line
    if beside then left_s, right_s = D.info_line(t, false, true); beside = (left_s or right_s) and true or false end
    local info = full and not friend and not beside and D.info_line(t) or nil
    if foc and st.focus.title ~= false then info = cs({255, 215, 120}) .. 'Focus Target\\cr' end
    local js = U.round(fn * 0.62)
    local ih = info and U.round(js * 1.7) or 0
    local h = fh + bblk + ah + ih
    local dh = drows > 0 and (drows * (di + th) + (drows - 1) * igap + gap) or 0
    if nbig > 0 then dh = math.max(dh, bd + th + gap) end      -- room for the big ones
    h = h + dh
    -- (1.92.57) where the icons and the line go. (1.92.58) A line on top goes above the name, so the name and the icons
    -- always stay right by the bar (its room, kept even while the monster does nothing, no longer pushes them up):
    -- [line above], name, [icons above], bar, [line under], [icons under]. What sits above the bar grows the box
    -- upwards, so the bar stays put.
    local deb_up = (st.deb_place or 'above') ~= 'under'
    local act_up = full and st.act_place == 'above'
    local x, y, xres = frame(b, w, h, pad, (deb_up and dh or 0) + (act_up and ah or 0) + ih)
    local act_y
    local cur = y
    if act_up then act_y = cur; cur = cur + ah end
    local iy = cur
    cur = cur + ih
    local ny = cur                                    -- the name's top
    cur = cur + fh
    local dy0
    if deb_up then dy0 = cur; cur = cur + dh end
    local by = cur
    cur = by + bblk
    if not act_up then act_y = cur; cur = cur + ah end
    if not deb_up then dy0 = cur + gap end            -- under: a gap, then the rows going down
    y = by - fh                                       -- (the rest below works from y + fh = the bar's top)
    local cx = x + w / 2

    -- the name, centred; HP % at the right end
    local col = CLAIM[claim_of(t)]
    local hpp_s = st.hpp and (tostring(t.hpp or 0) .. '%') or ''
    local o = u.name
    o:font(st.font); o:size(fn); o:color(col.fill[1], col.fill[2], col.fill[3])
    o:stroke_color(col.edge[1], col.edge[2], col.edge[3]); o:stroke_width(1); o:stroke_alpha(255)
    local room = math.floor((w - 2 * (#hpp_s + 1) * fn * 0.55) / (fn * 0.56))     -- centred, so it keeps clear of the HP on both sides
    local nm = D.anon(t.name, t.id) or ''
    local job, is_nm = nil, false
    if st.jobs and not friend and (foc or not info) and not beside then job, is_nm = D.job_of(t.name, D.demo, t.spawn_type ~= 16) end
    if info then
        local io, ok = u.info, true
        io:font(st.font); io:size(js); io:color(225, 225, 230); io:stroke_color(0, 0, 0); io:stroke_width(1)
        io:text(info); io:show()
        local iw
        iw, ok = width_of(io, js, true)
        io:pos(U.round(cx - iw / 2), iy); io:alpha(ok and 255 or 0); io:stroke_alpha(ok and 255 or 0)
    elseif not left_s then u.info:hide() end
    local lw_, rw_, sok, room0, room1, sgap = 0, 0, true, x, x + w, U.round(fn * 0.45)
    if beside then                                       -- each as wide as it is; the name keeps the middle unless it would run into them
        -- the name in full comes first: when they don't all fit, the difficulty's letters go (its colour says it too), then these get smaller
        local d0 = st.dist and D.aggro.wide("20.0'", U.round(fn * 0.6)) + fn * 0.3 or 0
        local h0 = st.hpp and D.aggro.wide(hpp_s, U.round(fn * 0.8)) + fn * 0.3 or 0
        local function bare(s) return s and s:gsub('\\cs%(%d+, ?%d+, ?%d+%)', ''):gsub('\\cr', '') or '' end
        local need, js0 = w - d0 - h0 - D.aggro.wide(D.shown(nm), fn), js
        local function takes(size) return (left_s and D.aggro.wide(bare(left_s), size) * 1.05 + sgap or 0) + (right_s and D.aggro.wide(bare(right_s), size) * 1.05 + sgap or 0) end
        if takes(js) > need and left_s then left_s = left_s:gsub('(Lv [%d%-]+) %u+', '%1') end
        for _, f in ipairs({0.88, 0.76}) do if takes(js) > need then js = math.max(7, U.round(js0 * f)) end end
        local function part(o, txt)
            o:font(st.font); o:size(js); o:color(225, 225, 230); o:stroke_color(0, 0, 0); o:stroke_width(1); o:text(txt); o:show()
            local pw, ok = width_of(o, js, true)
            sok = sok and ok
            return pw
        end
        if left_s then lw_ = part(u.info, left_s) + sgap end
        if right_s then rw_ = part(u.job, right_s) + sgap end
        room0, room1 = U.round(x + d0 + lw_), U.round(x + w - h0 - rw_)
        nm = D.aggro.cut_name(nm, fn, room1 - room0)
    elseif job then nm = D.aggro.cut_name(nm, fn, w - 2 * (math.max(D.aggro.wide(hpp_s, fn * 0.8), D.aggro.wide("20.0'", fn * 0.6)) + fn * 0.4) - D.aggro.wide(job, js) - fn * 0.4)
    elseif #nm > room and room > 4 then nm = nm:sub(1, room - 1) .. '.' end
    o:text(nm); o:show()
    -- (1.92.60) never less than the aggro list's letter-by-letter guess: until the game reports the name's width
    -- (and when it doesn't), the quick guess came out about a quarter too narrow and the job sat on the name
    local nw0, nok = width_of(o, fn, false)
    local nw = math.max(nw0, D.aggro.wide(D.shown(nm), fn))
    local jok = true
    -- the job: small, right after the name, the two centred together
    local ncx = cx
    if job then
        local c, jo = is_nm and NM_COL or JOB_COL, u.job
        jo:font(st.font); jo:size(js); jo:color(c[1], c[2], c[3]); jo:stroke_color(0, 0, 0); jo:stroke_width(1); jo:stroke_alpha(255)
        jo:text(job); jo:show()
        local jw0
        jw0, jok = width_of(jo, js, true)
        local jw = math.max(jw0, D.aggro.wide(job, js) * 1.08)    -- (1.92.60) (bold)
        ncx = cx - (jw + fn * 0.4) / 2
        jo:pos(U.round(ncx + nw / 2 + fn * 0.4), ny + fh - U.round(js * 1.6))
    elseif not right_s then u.job:hide() end
    if beside then
        local tw = nok and nw0 or nw
        ncx = U.clamp(cx, room0 + tw / 2, math.max(room0 + tw / 2, room1 - tw / 2))
        local mid = ny + U.round((fn - js) * 0.73)       -- (the middle of the capitals, on both)
        if left_s then u.info:pos(U.round(ncx - tw / 2 - lw_), mid) end
        if right_s then u.job:pos(U.round(ncx + tw / 2 + sgap), mid) end
        nw, jok = tw, sok
    end
    o:pos(U.round(ncx - nw / 2), ny)
    -- (1.93.3) a new target's name (and job): drawn see-through for the frame or two until the game says how wide it is, so
    -- it shows up already in its place instead of jumping a little once measured
    local na = (nok and jok) and 255 or 0
    o:alpha(na); o:stroke_alpha(na)
    if job or right_s then u.job:alpha(na); u.job:stroke_alpha(na) end
    if left_s then u.info:alpha(na); u.info:stroke_alpha(na) end
    -- locked on while the name sits up above a buff/debuff row (away from the » « at the bar): underline it
    if t.locked and by - ny > fh then
        box_at(u.name_line, U.round(ncx - nw / 2), ny + U.round(fn * 1.4), U.round(nw), math.max(2, U.round(2 * k)), col.fill, 255)
    else
        u.name_line:hide()
    end
    if st.hpp then
        o = u.hpp
        local hs = U.round(fn * 0.8)
        o:font(st.font); o:size(hs); o:color(col.fill[1], col.fill[2], col.fill[3])
        o:stroke_color(col.edge[1], col.edge[2], col.edge[3]); o:stroke_width(1); o:stroke_alpha(255)
        o:text(hpp_s); o:pos(-(xres - (x + w)), ny + fh - U.round(hs * 1.55)); o:show()
    else
        u.hpp:hide()
    end
    -- distance, small, at the other end: green in melee range, white in casting range, red beyond it
    local dd = D.demo and 7.3 or (t.distance and math.sqrt(t.distance))
    if st.dist and dd then
        o = u.dist
        local ds = U.round(fn * 0.6)
        local dc = dd <= 5 and {130, 235, 140} or (dd <= 21.8 and {225, 225, 230} or {255, 110, 100})
        o:font(st.font); o:size(ds); o:color(dc[1], dc[2], dc[3])
        o:stroke_color(0, 0, 0); o:stroke_width(1); o:stroke_alpha(255)
        o:text(('%.1f\''):format(dd)); o:pos(x, ny + fh - U.round(ds * 1.6)); o:show()
    else
        u.dist:hide()
    end
    -- readying a TP move: the bar glows, pulsing, in the move's colour
    if a and not a.done and a.verb == 'readies' then
        local gc = ELEMENT[a.el] or ELEMENT.tp
        local pulse = 0.55 + 0.45 * math.sin(now * 9)
        local g1, g2 = U.round(6 * k), U.round(3 * k)
        box_at(u.glow_o, x - g1, by - g1, w + g1 * 2, barh + g1 * 2, gc, U.round(70 * pulse))
        box_at(u.glow_i, x - g2, by - g2, w + g2 * 2, barh + g2 * 2, gc, U.round(150 * pulse))
        G.popping = true
    else
        u.glow_o:hide(); u.glow_i:hide()
    end
    -- locked on: the bar's outline turns red, with a faint red ring around it
    local LOCK_RED = {255, 107, 90}
    if t.locked then
        local r = math.max(2, U.round(3 * k))
        box_at(u.lock_ring, x - r, by - r, w + r * 2, barh + r * 2, LOCK_RED, 90)
    else
        u.lock_ring:hide()
    end
    box_at(u.bar_edge, x, by, w, barh, t.locked and LOCK_RED or col.edge)
    box_at(u.bar_empty, x + 1, by + 1, w - 2, barh - 2, col.empty)
    local fw = U.round((w - 2) * U.clamp(t.hpp or 0, 0, 100) / 100)
    if fw > 0 then box_at(u.bar_fill, x + 1, by + 1, fw, barh - 2, col.fill) else u.bar_fill:hide() end

    -- HP going down: the lost piece breaks off and falls away, and a pale chunk is left where it was,
    -- which drains down to the new HP a moment later
    local hs = b.hp
    local cur = U.clamp(t.hpp or 0, 0, 100)
    if not hs or hs.id ~= t.id then
        local hw = D.hp_was and D.hp_was[t.id]
        local was = hw and now - hw.t < 2 and hw.hpp > cur and hw.hpp or cur
        hs = {id = t.id, lag = was, last = was, t = now}; b.hp = hs
    end
    local dt = math.min(0.2, now - (hs.t or now)); hs.t = now
    if cur < hs.last then
        hs.drop = {from = cur, to = hs.last, t0 = now}
        hs.hold = now + 0.4
        hs.num = {t0 = now, heal = false, pct = hs.last - cur, at = (cur + hs.last) / 2}
    elseif cur > hs.last then
        hs.num = {t0 = now, heal = true, pct = cur - hs.last, at = cur}
    end
    if cur > hs.lag then hs.lag = cur end
    hs.last = cur
    if not D.demo then D.spell_hit_check(hs, t.id, cur, now) end       -- (1.92.3)
    if now > (hs.hold or 0) and hs.lag > cur then hs.lag = math.max(cur, hs.lag - 45 * dt) end
    local inner = w - 2
    if hs.lag > cur + 0.01 then
        local x0 = x + 1 + fw
        local cw = U.round(inner * hs.lag / 100) - fw
        local pale = {math.floor(col.fill[1] * 0.4 + 153), math.floor(col.fill[2] * 0.4 + 153), math.floor(col.fill[3] * 0.4 + 153)}
        if cw > 0 then box_at(u.bar_chunk, x0, by + 1, cw, barh - 2, pale, 230) else u.bar_chunk:hide() end
        G.popping = true
    else
        u.bar_chunk:hide()
    end
    local dr = hs.drop
    local dlen = dr and G.chunk_len(G.drop_kind(dr, t.id, now))
    if dr and now - dr.t0 < dlen then
        local p = (now - dr.t0) / dlen
        local x1, x2 = x + 1 + U.round(inner * dr.from / 100), x + 1 + U.round(inner * dr.to / 100)
        G.drop_piece(u, u.bar_drop, u.bar_drop2, x1, x2, by + 1, barh - 2, p, k, 1, dr)
        G.popping = true
    else
        hs.drop = nil
        u.bar_drop:hide(); u.bar_drop2:hide(); G.chunk_off(u)
    end
    G.marks_draw(u, t.id, x + 1, by + 1, w - 2, barh - 2, k, 1, now, fw)
    G.style_bar(u, x, by, w, barh, fw, cur, col, now, k, hs, fh)
    -- the little number: -1,234 rising off the chunk that broke away, or +567 in green when healed
    -- (the real amount from the actions that hit it; the share of HP when that isn't known)
    local nm = hs.num
    if nm and now - nm.t0 < 1 then
        local p = (now - nm.t0) / 1
        local amt, src
        if D.demo then amt, src = nm.pct * 431, 'Savage Blade' else amt, src = D.hits_near(t.id, nm.t0, nm.heal) end
        local txt = amt > 0 and ((nm.heal and '+' or '-') .. commas(amt)) or ((nm.heal and '+' or '-') .. nm.pct .. '%')
        if st.chunk_src and src and amt > 0 then
            local sh = D.short(src)
            if sh then txt = txt .. ' (' .. sh .. ')' end
        end
        local o = u.chunk_txt
        local fs = math.max(7, U.round(11 * k))
        local c = nm.heal and {120, 235, 130} or {255, 95, 85}
        o:font(st.font); o:size(fs); o:color(c[1], c[2], c[3]); o:alpha(math.floor(255 * (1 - p * p)))
        o:stroke_color(0, 0, 0); o:stroke_width(2); o:stroke_alpha(math.floor(220 * (1 - p * p))); o:text(txt); o:show()
        local nx = x + 1 + U.round(inner * nm.at / 100) - width_of(o, fs, true) / 2
        o:pos(U.round(U.clamp(nx, x, x + w - width_of(o, fs, true))), U.round(by - fs * 1.5 - p * 14 * k))
        G.popping = true
    else
        hs.num = nil
        u.chunk_txt:hide()
    end
    local cy = by + barh + 2

    -- engaged on it: a line under the bar in the theme's colour (its border, or its lit-button colour)
    if t.engaged then
        local c = st.border or st.btn_on
        local uh = math.max(2, U.round(2 * k))
        local uw = U.round(w * 0.6)
        box_at(u.engaged, U.round(cx - uw / 2), by + barh + U.round(2 * k), uw, uh, c, 255)
    else
        u.engaged:hide()
    end
    cy = cy + math.max(2, U.round(2 * k)) + U.round(2 * k)

    -- locked on: arrows at both ends of the bar, like Bars (» bar «), in the claim colour
    if t.locked then
        local ls = U.round(22 * k)
        local ly = U.round(by + barh / 2 - ls * 0.84)
        local lgap = U.round(5 * k)
        for side, o in pairs({l = u.lock_l, r = u.lock_r}) do
            -- red chevrons: › on the left, ‹ on the right, pointing in at the bar
            o:font(st.font); o:size(ls); o:color(255, 107, 90)
            o:stroke_color(90, 20, 15); o:stroke_width(2); o:stroke_alpha(255)
            o:text(side == 'l' and '\226\128\186' or '\226\128\185'); o:show()
            local lw = width_of(o, ls, true)
            o:pos(side == 'l' and U.round(x - lw - lgap) or (x + w + lgap), ly)
        end
    else
        u.lock_l:hide(); u.lock_r:hide()
    end

    -- what it's doing, centred (or who it's fighting)
    if full then b.cap_name, b.cap_deb, b.cap_act = ny, nd > 0 and dy0 or false, false end   -- (1.92.59) for the demo's captions
    if st.action then
        cy = act_y + gap                              -- (1.92.57) its place: under the bar, or above it
        local cx, is, fa, k = cx, is, fa, k
        if free then                                  -- (1.92.59) on its own: where it was dragged, at its own size
            local tb = st.tact
            k = k * (tb.scale or 1)
            is, fa = U.round(22 * k), U.round(13 * k)
            local lw, lh = w, line_h(is, fa) + U.round(6 * k)
            local xres, yres = screen()
            tb.x, tb.y = U.clamp(tb.x, 0, math.max(0, xres - lw)), U.clamp(tb.y, 0, math.max(0, yres - lh))
            BOX.tact.geo = {x = tb.x, y = tb.y, w = lw, h = lh}
            cx, cy = tb.x + lw / 2, tb.y
        end
        if full then b.cap_act = cy end
        local line, icon = action_line(u, a, cx, cy, is, fa, k, true, true)
        if not line and st.fighting and not D.demo and t.status == 1 and t.target_index and t.target_index > 0 then
            local tt = windower.ffxi.get_mob_by_index(t.target_index)
            if tt and tt.name and tt.id ~= t.id then line = cs(GREY) .. 'fighting ' .. '\\cr' .. cs(DIM) .. D.anon(tt.name, tt.id) .. '\\cr' end
        end
        if free and not line and (W.open or D.demo) then line = cs(DIM) .. 'What it\'s doing shows here (drag it anywhere)' .. '\\cr' end   -- (1.92.59) so it can be found
        cy = cy + U.round(3 * k)
        local p = pop_of(a, now)
        local pis, pfa, pk = U.round(is * p), fa, k * p           -- words keep their size: only the icon pops
        local pcy = cy + U.round((line_h(is, fa) - line_h(pis, pfa)) / 2)      -- grows from its middle
        G.hit = hit_of(a, now)
        -- (1.92.10) the cast bar shows for a cast on oneself too (no one's name under it then)
        if a and not a.done and (a._under or ((st.cast_look or 'tag') == 'bar' and a.verb == 'casting')) then
            local c = ELEMENT[a.el] or WHITE
            if a.heal and not a.fail then c = {120, 235, 130} end
            G.look = {target = a._under, c = c, heal = a.heal, start = a.start or now, cast = a.cast, style = st.cast_look or 'tag'}
        end
        local r2 = a and a.done and a._res2 or nil
        if a and a.el == 'tp' and not (t.spawn_type and t.spawn_type ~= 16) then G.clip = G.clip_of(a.text) end
        if b == BOX.target and a and st.target_arrows ~= false and not D.away then
            G.arrows = true
            local c = ELEMENT[a.el] or {255, 215, 120}
            if a.heal and not a.fail then c = {120, 235, 130} end
            G.arrow_c = c
        end
        put_line(u, line, icon, a and a.done, cx, pcy, pis, pfa, pk, true, a and not a.done and (a.verb or (a._under and 'casting')), r2,
            not r2 and a and a.done and a.result and a.result.icon and a.result or nil)
        cy = cy + line_h(is, fa) + U.round(3 * k)
    else
        u.act:hide(); u.act_icon:hide(); hide_frame(u)
    end

    -- debuffs: above the bar, starting from its left end; the row nearest the bar fills first
    local i = 0
    G.deb_begin(u, t.id, now)
    if nd > 0 then
        -- the big ones (BuffBar's), then the rest in rows
        local big_l, rest = {}, {}
        for n = 1, nd do
            if friend and st.bb_big and (list[n].big or (bigset and bigset[list[n].status])) then big_l[#big_l + 1] = list[n] else rest[#rest + 1] = list[n] end
        end
        local rows_h = drows * (di + th) + (drows - 1) * igap
        local bottom = dy0 + math.max(rows_h, nbig > 0 and (bd + th) or 0) - th   -- the icons' bottom edge, nearest the bar
        local slots = {}
        if deb_up then
            for j, e in ipairs(big_l) do slots[#slots + 1] = {e = e, ix = x + (j - 1) * (bd + igap), iy = bottom - bd, sz = bd} end
            for n, e in ipairs(rest) do
                local row = math.floor((n - 1) / per)
                local col = (n - 1) % per
                slots[#slots + 1] = {e = e, ix = x + bigw + col * istep, iy = bottom - di - row * (di + th + igap), sz = di}
            end
        else                                          -- (1.92.57) under the bar: the first row at the top, the next ones under it
            for j, e in ipairs(big_l) do slots[#slots + 1] = {e = e, ix = x + (j - 1) * (bd + igap), iy = dy0, sz = bd} end
            for n, e in ipairs(rest) do
                local row = math.floor((n - 1) / per)
                local col = (n - 1) % per
                slots[#slots + 1] = {e = e, ix = x + bigw + col * istep, iy = dy0 + row * (di + th + igap), sz = di}
            end
        end
        for _, sl in ipairs(slots) do
            do
                local e, ix, iy, di = sl.e, sl.ix, sl.iy, sl.sz
                local path = R.icon(e.shot and e.status == 134 and DIA_SHOT or e.status, not friend and not e.buff or e.bad)
                local tx, ty, tdi = ix, iy, di                 -- (1.92) its timer stays put under its place
                local ial
                ix, iy, di, ial = G.deb_place(u, e, path, ix, iy, di, not friend and not e.buff or e.bad, now)
                local sp = u.deb_pos[e.status]
                if sp then tx, ty = U.round(sp.x), U.round(sp.y) end
                local faded = not e.mine and not e.party
                i = i + 1
                -- a solid square behind each icon (the theme's border colour, darkened), so nothing shows through
                u.cell[i]:hide()                    -- no background: just the icon
                if path then
                    o = u.dicon[i]
                    -- a picture just given a new file shows as a white square until it has loaded: so it waits
                    -- out two drawings hidden, then appears (a new buff's icon no longer pops in white)
                    if o._want ~= path then o._want = path; o._wait = 2; o:path(path) end
                    o:pos(ix, iy); o:size(di, di); o:alpha(e.mob_own and D.mbuff_past(e, now) == 'dim' and 80 or ial)
                    if (o._wait or 0) > 0 then o._wait = o._wait - 1; o:hide() else o:show() end
                else
                    u.dicon[i]:hide()
                end
                o = u.dtime[i]
                local left = e.end_c and (e.end_c - now)
                if st.timers and left and left <= 0 then     -- past its expected time, not worn off yet: +seconds over
                    o:font(st.font); o:size(ft); o:color(GREY[1], GREY[2], GREY[3]); o:text('+' .. math.floor(-left))
                    o:show()
                    o:pos(U.round(tx + (tdi - width_of(o, ft, true)) / 2), ty + tdi)
                elseif st.timers and left and left > 0 then
                    local tc = e.buff and not friend and {150, 235, 160} or faded and GREY or (e.bad and {255, 120, 120} or WHITE)
                    if left <= 10 then tc = left <= 3 and RED or ORANGE end
                    local s = fmt_left(left)
                    o:font(st.font); o:size(ft); o:color(tc[1], tc[2], tc[3]); o:text(s); o:show()
                    o:pos(U.round(tx + (tdi - width_of(o, ft, true)) / 2), ty + tdi)
                elseif not path then          -- no icon yet: its name, small
                    o:font(st.font); o:size(ft); o:color(DIM[1], DIM[2], DIM[3]); o:text((e.name or ''):sub(1, 4)); o:show()
                    o:pos(tx, ty + U.round(tdi / 3))
                else
                    o:hide()
                end
            end
        end
    end
    for n = i + 1, #u.cell do u.cell[n]:hide(); u.dicon[n]:hide(); u.dtime[n]:hide() end
    G.deb_end(u, now)
end

-- your own actions: what you're doing, centred, over a bar that fills with the cast time. The bar is
-- always there (empty while you're idle), so you can grab it and move it.
local SILVER = {205, 212, 225}
local SELF_BAR = {fill = {200, 200, 210}, edge = {70, 70, 80}, empty = {25, 25, 30}}
function G.draw_self(b, now)
    local bs = bset(b)
    local u = b.ui
    local k = bs.scale
    local w = U.round(bs.width * k)
    local pad = st.panel and U.round(6 * k) or 0
    local is = U.round(22 * k)
    local fa = U.round(13 * k)
    local barh = math.max(3, U.round(7 * k))
    local gap = U.round(3 * k)
    local h = is + gap + barh
    local x, y = frame(b, w, h, pad)
    local cx = x + w / 2
    u.name:hide(); u.hpp:hide()

    local a = D.acts[D.me_id]
    if D.demo or (not a and W and W.open) then a = D.demo_self(now) end      -- the demo, or a sample in the settings
    local line, icon = action_line(u, a, cx, y, is, fa, k, true)
    local p = pop_of(a, now)
    -- (1.92.44) words keep their size, only the icon pops (as on the target bar): a new font size every frame of the pop
    -- made Windower rebuild the font each frame, a drop of 7-15 FPS each time you started a cast
    local pis, pfa = U.round(is * p), fa
    G.hit = hit_of(a, now)
    put_line(u, line, icon, a and a.done, cx, y + U.round((is - pis) / 2), pis, pfa, k * p, false, nil, nil,
        a and a.done and a.result and a.result.icon and a.result or nil)

    -- the bar fills from the middle outwards: in the spell's colour while casting, then in silver until
    -- you can act again; then it's empty
    local by = y + is + gap
    local c = SELF_BAR
    local fill, fc = 0, c.fill
    if a then
        if not a.done and a.cast and a.cast > 0 then
            fill, fc = U.clamp((now - a.start) / a.cast, 0, 1), a.heal and {120, 235, 130} or ELEMENT[a.el] or c.fill
        elseif a.done then
            local lock = a.fail and LOCK.fail or (LOCK[a.cat] or 2)
            local f = (now - a.start) / lock
            if f < 1 then fill, fc = U.clamp(f, 0, 1), SILVER end
        end
    end
    box_at(u.bar_edge, x, by, w, barh, c.edge)
    box_at(u.bar_empty, x + 1, by + 1, w - 2, barh - 2, c.empty)
    local fw = U.round((w - 2) * fill)
    if fw > 0 then box_at(u.bar_fill, U.round(x + 1 + ((w - 2) - fw) / 2), by + 1, fw, barh - 2, fc, 255) else u.bar_fill:hide() end
end

-- is your actions bar doing anything? Casting or readying, or the moment after (the result and the wait until
-- you can act again). With "hide when idle" it's only shown then - and always while the settings are open,
-- so it can still be moved
function G.self_active(now)
    if D.demo or not st.self_idle_hide or (W and W.open) then return true end
    local a = D.acts[D.me_id]
    if not a then return false end
    if not a.done then return true end
    local lock = a.fail and LOCK.fail or (LOCK[a.cat] or 2)
    return now - a.start < math.max(lock, 2.5)
end
function G.draw_self_only(now)
    local p = windower.ffxi.get_player()
    if not st.show_self or not st.visible or not p or p.status == 4 or D.zoning then return end
    if G.self_active(now) then G.draw_self(BOX.self, now) else G.hide_box(BOX.self) end
end
-- (Dec 27) the focus target: one you pick with //libra focus, on its own bar whatever you target next. It stays until you
-- clear it, it dies and is gone, or you change area; out of sight, the bar waits hidden and is back when it is
function G.focus_ui()                                    -- its pieces, made the first time they're needed
    local b = BOX.focus
    if b.ui then return end
    b.ui, b.fresh = new_ui(true), 3
end
function G.focus_set(m)
    G.focus_id, G.focus_name, G.focus_dead = m and m.id, m and m.name, nil
    BOX.focus.hp = nil
    G.dirty = true
end
function G.draw_focus(now, off, setup, t)
    local b, m = BOX.focus, nil
    if not off and st.focus.show ~= false then
        if D.demo then m = D.demo_focus(now)
        elseif G.focus_id then
            m = windower.ffxi.get_mob_by_id(G.focus_id)
            if m and m.name ~= G.focus_name then m = nil; G.focus_set(nil) end           -- (its number belongs to another one now)
            if m and not m.valid_target then m = nil end
            if m and (m.hpp or 0) == 0 then G.focus_dead = true
            elseif m then G.focus_dead = nil
            elseif G.focus_dead then G.focus_set(nil) end
            if m and st.focus.same == false and t and t.id == m.id then m = nil end
            if m then m.locked, m.engaged = false, false end
        end
        if setup and not m and not G.focus_id then m = D.demo_focus(now) end
    end
    if not m then
        if b.geo then G.hide_box(b) end
        return
    end
    G.focus_ui()
    G.draw_mob(b, m, now)
    G.settle(b)
end
function G.draw(now)
    if not st then return end
    local p = windower.ffxi.get_player()
    local off = not D.demo and (not st.visible or not p or p.status == 4 or D.zoning)
    -- your target
    local t = nil
    if not off then
        if D.demo then t = D.demo_target(now); t.locked = (now - D.demo_t0) % 10 < 6; t.engaged = (now - D.demo_t0) % 10 >= 3
        else
            t = windower.ffxi.get_mob_by_target('t')
            if t and not t.valid_target then t = nil end
            if t then
                t.locked = p and p.target_locked or false
                local bt = p and p.status == 1 and windower.ffxi.get_mob_by_target('bt')
                t.engaged = (bt and bt.id == t.id) or false
            end
        end
    end
    -- (1.92.45) a killing blow that takes it out at once (Thrashing Assault one-shotting it): it stops being a valid
    -- target that moment, and the bar stopped being drawn in the middle of the hit's animation, so the move's clip
    -- stood still on its first picture. The bar now stays up, defeated, until that last hit's animation is over
    if not off and not D.demo and not t and G.last_t then
        local hs = BOX.target.hp
        local dr = hs and hs.id == G.last_t and hs.drop
        if dr and now - dr.t0 < 3 then
            local m = windower.ffxi.get_mob_by_id(G.last_t)
            if m then m.hpp, m.locked, m.engaged = 0, false, false; t = m end
        end
    end
    G.last_t = t and t.id or nil
    -- while the settings are open, an empty bar shows a sample (like the demo), so each one can be seen and moved
    local setup = not off and not D.demo and W and W.open
    if setup then D.demo_t0 = D.demo_t0 or now end
    if setup and not t then t = D.demo_target(now); t.locked, t.engaged = false, true end
    BOX.tact.geo = nil                               -- (1.92.59) set again while the target draws its line on its own
    if t and (st.show_target ~= false or G.no_names and G.no_names()) and not G.under_window(BOX.target) then G.draw_mob(BOX.target, t, now) else G.hide_box(BOX.target) end
    G.settle(BOX.target)
    -- your sub target, while you're picking one
    local s = nil
    if not off and st.show_sub then
        if D.demo then s = D.demo_sub(now) else s = windower.ffxi.get_mob_by_target('st') end
    end
    if setup and st.show_sub and not s then s = D.demo_sub(now) end
    -- something else casting or readying on you: shown here until a moment after it lands
    local inc = D.incoming
    if not s and not off and st.show_sub and st.incoming ~= false and inc and not D.demo then
        local c0 = os.clock()
        local live = (not inc.done and c0 - inc.t < 15) or (inc.done and c0 - inc.done < 2.5)
        local m = live and windower.ffxi.get_mob_by_id(inc.id)
        if m and m.valid_target and (m.hpp or 0) > 0 and not (t and t.id == m.id) and not (BOX.focus.geo and G.focus_id == m.id) then s = m      -- (nor the focus target: its own bar says it)
        elseif not live then D.incoming = nil end
    end
    if s then G.draw_mob(BOX.sub, s, now) else G.hide_box(BOX.sub) end
    G.draw_focus(now, off, setup, t)
    if off then D.aggro.hide() else D.aggro.draw(now, D.demo or setup) end
    -- your own actions
    if not off and st.show_self and G.self_active(now) then G.draw_self(BOX.self, now) else G.hide_box(BOX.self) end
    G.captions(D.demo and not off)                   -- (1.92.59)
end
-- (1.92.59) the line on its own, the first time: it starts just under the target bar, where it was
function G.tact_start()
    local tb = st.tact
    if st.act_place ~= 'free' or tb.placed then return end
    local g = BOX.target.geo
    if g then tb.x, tb.y = g.x, g.y + g.h + 4 end
    tb.placed = true
end
-- (1.92.59) the demo: small gold words beside each part, saying what it is
G.CAP = {}
function G.captions(on)
    local want = {}
    if on then
        local function at(words, g, y)
            if g and y ~= false then want[#want + 1] = {words = words, x = g.x, w = g.w, y = y or g.y} end
        end
        local tb, tg = BOX.target, BOX.target.geo
        at('Your Target: Name, HP % And Distance', tg, tb.cap_name)
        at(tb.cap_deb and (st.debuffs and 'Its Debuffs (Buffs On A Friend)') or 'Its Debuffs', tg, tb.cap_deb or false)
        if BOX.tact.geo then at('What It\'s Doing (On Its Own: Drag It Anywhere)', BOX.tact.geo)
        else at('What It\'s Doing', tg, tb.cap_act or false) end
        at('Sub Target: The One You\'re Picking', BOX.sub.geo)
        at('Focus Target: One You Keep An Eye On', BOX.focus.geo)
        at('Your Actions: What You Cast Or Use', BOX.self.geo)
        at('Aggro: Monsters On You And Your Party', D.aggro.box.geo)
    end
    local xres = screen()
    for i, c in ipairs(want) do
        local o = G.CAP[i]
        if not o then o = label(false, true); G.CAP[i] = o end
        local fs = 9
        o:font(st.font); o:size(fs); o:color(255, 215, 120); o:text('\226\128\185 ' .. c.words); o:show()     -- ‹ points at the part
        local tw = width_of(o, fs, true)
        local x = c.x + c.w + 10
        local fg = BOX.focus.geo                             -- (on the other side of its part where the focus target's bar is in the way)
        local hit = fg and c.x ~= fg.x and x < fg.x + fg.w and x + tw > fg.x and c.y < fg.y + fg.h and c.y + 18 > fg.y
        if x + tw > xres or hit then o:text(c.words .. ' \226\128\186'); tw = width_of(o, fs, true); x = c.x - tw - 10 end
        o:pos(U.round(x), U.round(c.y))
    end
    for i = #want + 1, #G.CAP do G.CAP[i]:hide() end
end

----------------------------------------------------------------------------- HP bars over party members' heads
-- Lua can't see the game's camera, so a small helper (libs/_LibraEyes.dll, built on Broguypal's
-- SceneHook like TargetRing) works out each frame where the heads are on screen; the bars are drawn here.
local O = {eyes = nil, tried = false, ui = {}, last_watch = -1e9, hp = {}, raw_h = {}}
-- head height by race (yalms): Hume m/f, Elvaan m/f, Tarutaru m/f, Mithra, Galka
local HEAD = {[1] = 2.0, [2] = 1.9, [3] = 2.3, [4] = 2.2, [5] = 1.05, [6] = 1.05, [7] = 1.85, [8] = 2.45}
function O.load()
    if O.tried then return O.eyes end
    O.tried = true
    local path = PATH:gsub('\\', '/')
    package.cpath = package.cpath .. ';' .. path .. 'libs/?.dll'
    -- the newest build there is (a new one gets a new name, since the game keeps the loaded one locked)
    local ok, m
    for n = 9, 1, -1 do
        local name = n == 1 and '_LibraEyes' or ('_LibraEyes' .. n)
        ok, m = pcall(require, name)
        if ok and type(m) == 'table' then break end
    end
    if ok and type(m) == 'table' then O.eyes = m else O.eyes = nil; msg('Overhead bars: the helper (libs/_LibraEyes.dll) could not be loaded.') end
    return O.eyes
end
function O.start()
    local e = O.load()
    if e then local ok, s = pcall(e.start); if ok and s and s ~= 'running' then msg('Overhead bars: ' .. tostring(s)) end end
end
function O.stop()
    if O.eyes then pcall(O.eyes.stop) end
    O.hide()
end
function O.bar(i)
    local b = O.ui[i]
    if not b then
        b = {edge = rect(), empty = rect(), chunk = rect(), fill = rect(), drop = rect(), drop2 = rect(), rise = rect(), name = label(false, true),
            fx_sign = label(false, true), fx_icon = picture(), num = label(false, true), ic = {}}
        O.ui[i] = b
    end
    return b
end
function O.hide()
    for id, u in pairs(O.mui or {}) do u.sign:destroy(); u.icon:destroy() end
    O.mui = {}
    if O.tinfo then O.tinfo.o:destroy(); O.tinfo = nil end
    O.tinfo_id = nil
    for id, u in pairs(O.mbar or {}) do for _, o in pairs(u.o) do o:destroy() end; O.drop_fx_icons(u.ic); G.style_gone(u) end
    for _, b in pairs(O.ui) do O.hide_fx_icons(b.ic); O.points_hide(b) end
    O.mbar = {}
    for _, b in pairs(O.ui) do b.edge:hide(); b.empty:hide(); b.chunk:hide(); b.fill:hide(); b.drop:hide(); b.drop2:hide(); b.rise:hide(); b.name:hide(); b.fx_sign:hide(); b.fx_icon:hide(); if b.num then b.num:hide() end; b.geo = nil; G.style_off(b) end
end
function O.bar_gone(b)
    G.chunk_off(b)
    for _, k in ipairs({'edge', 'empty', 'chunk', 'fill', 'drop', 'drop2', 'rise', 'name', 'fx_sign', 'fx_icon', 'num'}) do if b[k] then b[k]:destroy() end end
    for _, o in ipairs(b.pts or {}) do o.w:destroy(); o.i:destroy() end
    b.pts = nil
    O.drop_fx_icons(b.ic); G.style_gone(b)
end
function O.destroy()
    for _, b in pairs(O.ui) do for _, o in ipairs(b.pts or {}) do o.w:destroy(); o.i:destroy() end; b.edge:destroy(); b.empty:destroy(); b.chunk:destroy(); b.fill:destroy(); b.drop:destroy(); b.drop2:destroy(); b.rise:destroy(); b.name:destroy(); b.fx_sign:destroy(); b.fx_icon:destroy(); G.style_gone(b) end
    O.ui = {}
end
local function hp_color(p)
    if p > 75 then return {110, 225, 120} elseif p > 50 then return {235, 220, 90} elseif p > 25 then return {255, 160, 60} end
    return {255, 80, 70}
end
-- who to draw: party members in this zone (you too if asked), with their entity index and HP %
O.race = {}                             -- entity index -> race (it doesn't change)
O.trust = {}                            -- entity index -> is a trust (its name has an icon before it)
O.list, O.list_t = {}, -1e9
-- somebody whose bar would be flat on the screen, through every wall there is: too far away, or out of the game's own sight. (With Libra's names, whoever has one is
-- in the scene, and walls cover it all.) How far: st.over.reach, in yalms; 0: any distance
function O.far_off(m)
    if D.demo or O.place or m.me or O.drag and O.drag.index == m.index then return false end
    local r = st.over.reach or 50
    if r > 0 and (m.d or 0) > r * r then return true end
    return O.own and O.own.gone and O.own.gone(m.id) or false
end
function O.members()
    local now = os.clock()
    if now - O.list_t < 0.1 then return O.list end
    O.list_t = now
    local list = {}
    O.list = list
    local party = windower.ffxi.get_party()
    if not party then return list end
    for _, k in ipairs({'p0', 'p1', 'p2', 'p3', 'p4', 'p5'}) do
        local m = party[k]
        -- you're always watched, so a + / - lands over your own head too; your HP bar only with "overhead self"
        -- (left behind when you're moved, or hidden: still in the list where they last were, but not there to be seen)
        if m and m.mob and m.mob.index and m.mob.index > 0 and (k == 'p0' or m.mob.valid_target ~= false) then
            -- the party list has no race: it comes from the character itself (Tarutaru get a low bar)
            local race = O.race[m.mob.index]
            if not race or race == 0 then                -- (not known yet: asked again)
                local full = windower.ffxi.get_mob_by_index(m.mob.index)
                race = (full and full.race) or m.mob.race or false
                O.race[m.mob.index] = race ~= 0 and race or false
            end
            local tr = O.trust[m.mob.index]
            -- their pet: a bar of its own (and the debuffs monsters gave it)
            local pi = m.mob.pet_index
            local pm = pi and pi > 0 and windower.ffxi.get_mob_by_index(pi)
            if D.demo_pet and k == 'p0' and not pm then          -- //libra demo pet with no pet out: a made-up one beside you
                list[#list + 1] = {pet = true, index = m.mob.index, id = -4, name = 'Ifrit', hpp = 80, demo_i = #list, shift = 170}
            end
            if pm and pm.id and (pm.hpp or 0) > 0 and pm.valid_target ~= false then
                list[#list + 1] = {pet = true, index = pi, id = pm.id, name = pm.name or '', hpp = pm.hpp or 0, demo_i = #list, d = pm.distance,
                    nobar = not st.over.bars and not (k == 'p0' and st.over.self)}
            end
            if tr == nil then
                local full = windower.ffxi.get_mob_by_index(m.mob.index)
                tr = (full and full.spawn_type == 14) or false
                O.trust[m.mob.index] = tr
            end
            list[#list + 1] = {trust = tr or nil, index = m.mob.index, id = m.mob.id, name = m.name or m.mob.name or '', hpp = m.hpp or m.mob.hpp or 0,
                race = race or nil, demo_i = #list, nobar = (k == 'p0') and not st.over.self or (k ~= 'p0' and not st.over.bars),
                me = k == 'p0', d = m.mob.distance}
        end
    end
    return list
end
-- where a party member's bar hangs: just over the head (the old way), or at the game's name with the bar
-- just under it, as the monsters' bars are
-- how far the camera is from you (your zoom), read from the game's camera, the way XICamera finds it (read only):
-- the camera manager from its signature, then its camera task, which holds the camera's position (0x44/0x48/0x4C)
-- and the point it looks at, you (0x50/0x54/0x58). Checked when first read: anything odd and it's left off.
O.CAM_SIG, O.CAM_OFF = 'A1????????0594020000C39090909090A1????????8B4050C3', 0x11
function O.cam_dist()
    local now = os.clock()
    if O.cam_t == now then return O.cam_d end
    O.cam_t, O.cam_d = now, nil
    if O.cam_off then return nil end
    if not O.mem then
        local path = PATH:gsub('\\', '/')
        package.cpath = package.cpath .. ';' .. path .. 'libs/?.dll;' .. path .. '../XICamera/libs/?.dll'
        local ok, m = pcall(require, '_WindowerMemory')
        if not ok or type(m) ~= 'table' or not m.find or not m.read_uint32 or not m.read_float then O.cam_off = 'no memory helper'; return nil end
        O.mem = m
        local hit = select(2, pcall(m.find, 'FFXiMain.dll', 0, O.CAM_SIG, 0, 0))
        if type(hit) ~= 'number' or hit == 0 then O.cam_off = 'camera not found'; return nil end
        O.cam_mgr = m.read_uint32(hit + O.CAM_OFF)
        if not O.cam_mgr or O.cam_mgr < 0x10000 then O.cam_off = 'camera not found'; return nil end
    end
    local m = O.mem
    local ok, d = pcall(function()
        local mgr = m.read_uint32(O.cam_mgr)
        if not mgr or mgr < 0x10000 then return nil end
        local task = m.read_uint32(mgr + 0x50)
        if not task or task < 0x10000 then return nil end
        local r = m.read_float
        local dx, dy, dz = r(task + 0x44) - r(task + 0x50), r(task + 0x48) - r(task + 0x54), r(task + 0x4C) - r(task + 0x58)
        return math.sqrt(dx * dx + dy * dy + dz * dz)
    end)
    if not ok or type(d) ~= 'number' or d ~= d or d > 500 then             -- not a real distance: the layout isn't what was expected
        O.cam_bad = (O.cam_bad or 0) + 1
        if O.cam_bad > 30 then O.cam_off = 'camera layout not as expected'; msg('Overhead bars: the camera\'s distance can\'t be read here, so bars won\'t switch above names when zoomed out.') end
        return nil
    end
    O.cam_bad = 0
    O.cam_d = d
    -- the zoom: the camera's lens (its projection's height scale, which the mouse wheel changes, found with
    -- //libra camprobe: 4.69 zoomed in, 1.26 zoomed out), as how many pixels a yalm by you takes on a 1080p screen
    local okp, lens = pcall(function() return m.read_float(m.read_uint32(O.cam_mgr) + 0x168) end)
    O.cam_px = (okp and type(lens) == 'number' and lens > 0.1 and lens < 50 and d > 0.3) and (540 * lens / d) or nil
    O.cam_lens = O.cam_px and lens or nil
    return d
end
function O.cam_zoom() O.cam_dist(); return O.cam_px end
-- whether a player has an icon in front of their name (POL, away, seeking party, mentor ...): the game centres icon and
-- name together, so with one the name's letters sit to the right of the head and the bar goes with them
O.icon, O.iconraw, O.badge = {}, {}, {}
-- which one: the game shows only the first of these that's so. (Bits as in github.com/atom0s/XiPackets)
function O.which(q)
    return q.gm and 'gm' or q.dead and 'dead' or q.pol and 'pol' or q.away and 'away' or q.trial and 'trial' or q.auto and 'auto' or q.master and 'master' or q.lfg and 'lfg'
        or q.new and 'new' or q.mentor and 'mentor' or q.bazaar and 'bazaar' or q.ls and 'ls' or nil
end
function O.take_icon(id, data)
    local function bit_on(b, m) return b and math.floor(b / m) % 2 == 1 end
    local function u8(off) return data:byte(off + 1) end
    if id == 0x00D then                              -- another player: only when the packet carries their flags
        if #data < 0x2C or not bit_on(u8(0x0A), 0x04) then return end
        local pid = u8(0x04) + u8(0x05) * 256 + u8(0x06) * 65536 + u8(0x07) * 16777216
        local f1, f2 = u8(0x21), u8(0x22)
        O.iconraw[pid] = ('0x00D  21:%02X 22:%02X 28:%02X 2A:%02X 2B:%02X'):format(f1, f2, u8(0x28), u8(0x2A), u8(0x2B))
        O.icon[pid] = bit_on(f2, 0x01) or bit_on(f2, 0x02) or bit_on(f2, 0x04) or bit_on(f1, 0x08) or bit_on(f1, 0x40)
            or bit_on(u8(0x28), 0x02) or bit_on(u8(0x2A), 0x80) or bit_on(u8(0x2B), 0x01)
        local f3, f7 = u8(0x23), u8(0x27)
        local k = O.which({gm = f3 % 8 >= 3 and not bit_on(f7, 0x10), dead = bit_on(f2, 0x04), pol = bit_on(f2, 0x01), away = bit_on(f1, 0x40), trial = #data >= 0x34 and bit_on(u8(0x33), 0x02), auto = bit_on(f7, 0x80),
            master = bit_on(u8(0x28), 0x02), lfg = bit_on(f1, 0x08), new = bit_on(u8(0x2A), 0x80), mentor = bit_on(u8(0x2B), 0x01), bazaar = bit_on(f3, 0x80), ls = bit_on(f2, 0x02)})
        O.badge[pid] = k and {k, u8(0x24), u8(0x25), u8(0x26)} or nil
        O.icon[pid] = k ~= nil
    else                                             -- you
        if #data < 0x2C then return end
        local pid = u8(0x24) + u8(0x25) * 256 + u8(0x26) * 65536 + u8(0x27) * 16777216
        local f1, f2 = u8(0x28), u8(0x2B)
        O.iconraw[pid] = ('0x037  28:%02X 29:%02X 2B:%02X 2F:%02X 37:%02X'):format(f1, u8(0x29), f2, u8(0x2F) or 0, u8(0x37) or 0)
        O.icon[pid] = bit_on(f2, 0x01) or bit_on(f2, 0x02) or bit_on(f2, 0x04) or bit_on(f1, 0x10)      -- (0x02: the pearl icon, seen in game Dec 2026) or bit_on(f1, 0x80)
        if #data >= 0x39 then
            local f6 = u8(0x38)
            local k = O.which({gm = math.floor(f2 / 32) >= 3 and not bit_on(u8(0x2F), 0x80), dead = bit_on(f2, 0x04), pol = bit_on(f2, 0x01), away = bit_on(f1, 0x80), trial = bit_on(f6, 0x02), auto = bit_on(u8(0x34), 0x04),
                master = bit_on(f6, 0x01), lfg = bit_on(f1, 0x10), new = bit_on(f6, 0x08), mentor = bit_on(f6, 0x10), bazaar = bit_on(u8(0x2F), 0x20), ls = bit_on(f2, 0x02)})
            O.badge[pid] = k and {k, u8(0x31), u8(0x32), u8(0x33)} or nil
            O.icon[pid] = k ~= nil
        end
    end
end
O.NAME_DOWN = 0.16                                -- the game's name sits about this much under the old point (0.10 put the bar on the name's letters)
-- DressUpPlus shows someone as a monster, but the game still puts their name where their own body's head is,
-- whatever the monster's size: so for them the bar uses their own height (read before they changed, or by race)
O.real_h = {}
-- where the game's name sits on someone: their height, or for a DressUpPlus monster about 0.55 of the height read
-- (that one reaches the tips of wings and horns; the name goes by the head: measured on two monsters, Dec 2026)
O.look_of, O.calm_h = {}, {}
function O.name_h(m)
    if m.pet or m.trust then return O.game_h(m.index) end
    local look = O.dup_look(m.name)
    if O.look_of[m.name or ''] ~= look then              -- a new look (another monster, or back to themselves): read the height again now
        O.look_of[m.name or ''] = look
        O.gh[m.index] = nil; O.last_watch = -1e9
    end
    if not look then                                     -- (riding: right under the name, wherever the mount puts it)
        local on = windower.ffxi.get_mob_by_index(m.index)
        local ride = O.ride_up(on, O.RACE_AT[m.race or 0] and m.race or on and on.race)
        if ride then return ride - 0.1 end
    end
    local gh = O.game_h(m.index)
    -- the game reports a taller height while fighting (weapon out) and in some poses, but its name doesn't move:
    -- so the height used is the one from standing still, learned whenever they are, kept through the fight
    local mob = windower.ffxi.get_mob_by_index(m.index)
    local idle = mob and (mob.status == 0 or mob.status == 5 or mob.status == 85)
    local key = m.index .. (look or '')
    if gh and idle then O.calm_h[key] = gh end
    gh = O.calm_h[key] or gh
    if look then                                     -- a monster: by its head (a frog's name sits low, a dragon's high)
        O.raw_h[m.index] = gh                        -- (1.87) the height before the look's share, for dragging its bar
        local own = math.min(O.real_h[m.index] or HEAD[m.race] or 2.1, 2.8)
        gh = math.max(0.5, (gh or own) * O.mon_k(look, gh))
    elseif gh and gh < 2.8 then O.real_h[m.index] = gh end      -- (a person's height only: not a monster's, read in the moment it changes back)
    return gh
end
-- how far up a monster's height its name sits: each monster is shaped differently (wings, horns, tails), so it can be
-- set for each one (//libra overhead big name up|down while shown as it), else the usual 0.55
function O.mon_k(look, gh)
    local t = type(st.over.mon_k_by) == 'table' and st.over.mon_k_by
    local k = t and look and tonumber(t[look])
    if k then return k end
    return O.mon_k_base(look, gh)
end
function O.mon_x(look)                               -- (1.92.14) how far sideways its name sits, in yalms (+ right), for a look
    local t = type(st.over.mon_x_by) == 'table' and st.over.mon_x_by
    return t and look and tonumber(t[look]) or 0
end
-- (1.93.6) a look's sideways move is kept on the monster's body (forward, left), not on the screen: saved as
-- "yalms to the screen's right", it was only right from the camera angle it was set at, and turning the camera or
-- yourself left the bar off to one side. The camera's own direction is read from memory and matched to the world by
-- where you stand (the camera looks at you), so it needs no fixed layout. 1.92.14's screen-side numbers are left unused.
function O.cam_right()
    O.cam_dist()
    if not O.mem or not O.cam_mgr then return nil end
    local me = windower.ffxi.get_mob_by_target('me')
    if not me then return nil end
    local m = O.mem
    local ok, P, A = pcall(function()
        local task = m.read_uint32(m.read_uint32(O.cam_mgr) + 0x50)
        local r = m.read_float
        return {r(task + 0x44), r(task + 0x48), r(task + 0x4C)}, {r(task + 0x50), r(task + 0x54), r(task + 0x58)}
    end)
    if not ok or type(P) ~= 'table' or type(A) ~= 'table' then return nil end
    local ax = O.cam_ax
    local function err(c) return math.abs(c[2] * A[c[1]] - me.x) + math.abs(c[4] * A[c[3]] - me.y) end
    if not ax or err(ax) > 8 then                        -- which of the camera's numbers are the world's x and y (and their signs)
        ax = nil
        local best
        for i = 1, 3 do for j = 1, 3 do if i ~= j then for _, si in ipairs({1, -1}) do for _, sj in ipairs({1, -1}) do
            local c = {i, si, j, sj}
            local e = err(c)
            if e == e and e < 6 and (not best or e < best) then best, ax = e, c end
        end end end end end
        O.cam_ax = ax
    end
    if not ax then return nil end
    local fx, fy = ax[2] * (A[ax[1]] - P[ax[1]]), ax[4] * (A[ax[3]] - P[ax[3]])
    local l = math.sqrt(fx * fx + fy * fy)
    if l ~= l or l < 0.05 then return nil end            -- looking straight down: no sideways
    fx, fy = fx / l, fy / l
    return fy, -fx
end
-- the look's move on its body {forward, left} in yalms, and how many screen pixels to the right that is from here
function O.mon_xy(look)
    local t = type(st.over.mon_xy_by) == 'table' and look and st.over.mon_xy_by[look]
    if type(t) == 'table' then return tonumber(t[1]) or 0, tonumber(t[2]) or 0 end
    return 0, 0
end
function O.body_dirs(index)                              -- the monster's forward and left, as world directions
    local mb = index and windower.ffxi.get_mob_by_index(index)
    local th = mb and tonumber(mb.facing)
    if not th then return nil end
    return math.cos(th), -math.sin(th), math.sin(th), math.cos(th)
end
function O.look_dx(look, index, ppy)
    local a, b = O.mon_xy(look)
    if a == 0 and b == 0 then return 0 end
    local rx, ry = O.cam_right()
    local fx, fy, sx, sy = O.body_dirs(index)
    if not rx or not fx then return 0 end
    local wx, wy = a * fx + b * sx, a * fy + b * sy
    return U.round((wx * rx + wy * ry) * ppy)
end
function O.look_add(look, index, yalms, base)            -- move a look's bar this many yalms to the screen's right, from 'base' ({a, b})
    local rx, ry = O.cam_right()
    local fx, fy, sx, sy = O.body_dirs(index)
    if not rx or not fx then return false end
    local wx, wy = yalms * rx, yalms * ry
    local a0, b0 = base and base[1] or 0, base and base[2] or 0
    if not base then a0, b0 = O.mon_xy(look) end
    local a, b = a0 + wx * fx + wy * fy, b0 + wx * sx + wy * sy
    local l = math.sqrt(a * a + b * b)
    if l > 6 then a, b = a * 6 / l, b * 6 / l end
    if type(st.over.mon_xy_by) ~= 'table' then st.over.mon_xy_by = {} end
    st.over.mon_xy_by[look] = {math.floor(a * 1000 + 0.5) / 1000, math.floor(b * 1000 + 0.5) / 1000}
    return true
end
function O.mon_k_base(look, gh)                      -- (1.91.1) the share without one set for the look
    local p = look and O.name_point and O.name_point(tonumber(look:match('%d+')) or 0)      -- (its own model says where a name goes: over Shiva's horns, not at her knees)
    if p and p.idle > 0.2 then return U.clamp(p.name / p.idle, 0.3, 1.4) end
    if gh and gh < 2.6 then return 1 end             -- person-sized (an NPC look): the name over the head, as for a person
    return st.over.mon_k or 0.55
end
function O.dup_look(name)                            -- the monster DressUpPlus shows them as ('m1829'), or nil
    local ds = D.dup_settings and D.dup_settings()
    if not name or not ds or not ds.on or type(ds.looks) ~= 'table' then return nil end
    local look = ds.looks[name]
    look = type(look) == 'string' and look:match('^m%d+$') and look or nil
    if look and not O.look_shown(name) then return nil end      -- (1.92.16) saved, but not on screen (left over from a crash): themselves
    return look
end
-- (1.92.16) is DressUpPlus really showing them as a monster? Its saved file can say so when it isn't (a crash in the middle
-- of trying a look on). The game's own height for them says: still their own height (their race's, or theirs as last seen
-- as themselves) means they're themselves. Asked at most twice a second for each one.
O.shown_c = {}
function O.look_shown(name)
    local now = os.clock()
    local c = O.shown_c[name]
    if c and now - c.t < 0.5 then return c.v end
    local v = true
    local mob = windower.ffxi.get_mob_by_name(name)
    if mob and mob.index then
        local e = O.eyes
        local h = e and e.height and select(2, pcall(e.height, mob.index))
        local own = O.real_h[mob.index] or HEAD[mob.race]
        if type(h) == 'number' and own and h > own - 0.15 and h < own + 0.35 then v = false end
    end
    O.shown_c[name] = {t = now, v = v}
    return v
end
function O.dup_morphed(name) return O.dup_look(name) ~= nil end
-- where the game hangs a person's name: a point marked in their race's own model file, over the head ({it, how tall they stand}).
-- Its Job Master stars go right over it, so a name put by the body's height sat in them (Hume, Mithra) or far under them (Tarutaru)
O.RACE_AT = {{2.0, 1.9}, {2.0, 2.0}, {2.4, 2.26}, {2.4, 2.26}, {1.3, 1.04}, {1.3, 1.04}, {2.0, 2.0}, {2.6, 2.5}}
O.odd, O.size_of = {}, {}
-- (2.0.1) riding: people sit on a seat marked in the mount's own model file (one for each race), and their name stays as far over that
-- seat as it is over the ground on foot. For each mount: how tall the game has it, then its seat for each race, at the size its file
-- gives a mount. How tall it is on screen then says how big the rider is (Draylo on the Bomb: 2.42 of 2.30, so 1.05 of the usual)
O.RIDES = {
    [1] = {2.465, 1.33, 1.33, 1.33, 1.33, 1.30, 1.30, 1.32, 1.33}, [2] = {2.142, 1.24, 1.21, 1.22, 1.26, 1.24, 1.24, 1.21, 1.25}, [3] = {1.190, 0.91, 0.84, 0.81, 0.81, 0.86, 0.86, 0.88, 0.81},
    [4] = {1.190, 0.91, 0.84, 0.81, 0.81, 0.86, 0.86, 0.88, 0.81}, [5] = {2.300, 1.52, 1.50, 1.49, 1.55, 1.48, 1.43, 1.47, 1.53}, [6] = {1.785, 1.60, 1.53, 1.54, 1.55, 1.56, 1.56, 1.54, 1.52},
    [7] = {3.562, 2.36, 2.39, 2.44, 2.37, 2.42, 2.42, 2.46, 2.39}, [8] = {2.032, 0.61, 0.59, 0.59, 0.59, 0.59, 0.59, 0.59, 0.57}, [9] = {1.860, 1.20, 1.16, 1.19, 1.18, 1.17, 1.17, 1.18, 1.17},
    [10] = {2.353, 1.40, 1.41, 1.36, 1.38, 1.41, 1.41, 1.41, 1.36}, [11] = {3.000, 2.65, 2.63, 2.63, 2.63, 2.58, 2.58, 2.63, 2.62}, [12] = {2.805, 3.47, 3.49, 3.63, 3.59, 2.88, 2.88, 3.49, 3.43},
    [13] = {4.500, 2.04, 2.04, 2.04, 1.92, 2.01, 2.01, 2.06, 1.76}, [14] = {3.120, 1.04, 1.04, 0.87, 1.04, 1.08, 1.08, 1.16, 0.98}, [15] = {1.960, 1.58, 1.58, 1.51, 1.55, 1.52, 1.52, 1.54, 1.55},
    [16] = {2.565, 1.32, 1.31, 1.29, 1.30, 1.24, 1.24, 1.25, 1.31}, [17] = {3.570, 2.02, 2.02, 2.02, 2.03, 2.02, 2.02, 2.04, 2.03}, [18] = {2.400, 2.13, 2.13, 2.08, 2.13, 2.13, 2.13, 2.20, 2.23},
    [19] = {4.800, 3.44, 3.44, 3.37, 3.44, 3.44, 3.44, 3.37, 3.41}, [20] = {2.610, 1.23, 1.22, 1.16, 1.15, 1.20, 1.20, 1.16, 1.22}, [21] = {4.326, 3.61, 3.63, 3.71, 3.68, 3.68, 3.68, 3.65, 3.58},
    [22] = {1.658, 1.24, 1.23, 1.28, 1.28, 1.28, 1.28, 1.33, 1.23}, [23] = {5.175, 3.31, 3.31, 3.35, 3.35, 2.66, 2.66, 3.33, 3.23}, [24] = {4.250, 3.91, 3.86, 3.83, 3.78, 3.89, 3.89, 3.88, 3.90},
    [25] = {3.840, 2.13, 2.13, 2.07, 2.12, 2.21, 2.21, 2.16, 1.56}, [26] = {3.298, 2.44, 2.41, 2.48, 2.47, 2.48, 2.37, 2.56, 2.48}, [27] = {2.300, 1.52, 1.50, 1.49, 1.55, 1.48, 1.43, 1.47, 1.53},
    [28] = {4.420, 2.00, 2.03, 2.01, 2.07, 2.08, 2.08, 2.04, 2.68}, [29] = {4.250, 2.47, 2.47, 2.47, 2.44, 2.47, 2.47, 2.43, 2.42}, [30] = {2.465, 1.30, 1.31, 1.31, 1.31, 1.25, 1.25, 1.32, 1.28},
    [31] = {3.655, 3.11, 3.11, 3.12, 3.13, 3.12, 3.12, 3.08, 3.13}, [32] = {2.142, 1.24, 1.22, 1.22, 1.24, 1.24, 1.24, 1.25, 1.25}, [34] = {4.000, 1.49, 1.60, 1.43, 1.56, 1.52, 1.52, 1.60, 1.52},
    [35] = {2.925, 2.38, 2.42, 2.36, 2.38, 2.38, 2.38, 2.40, 2.38}, [36] = {1.530, 1.39, 1.45, 1.35, 1.40, 1.48, 1.48, 1.44, 1.44}, [37] = {4.000, 1.49, 1.60, 1.43, 1.56, 1.52, 1.52, 1.60, 1.52},
    [38] = {1.190, 0.91, 0.84, 0.81, 0.81, 0.86, 0.86, 0.88, 0.81}}
O.mount_of = {}                                          -- index -> the mount's number + 1, as the game last said (0: a chocobo)
function O.mount_on(id, data)
    if id == 0x037 and #data >= 0x5C then
        local me = windower.ffxi.get_player()
        if me and me.index then O.mount_of[me.index] = data:byte(0x5C) end
    elseif id == 0x00D and #data >= 0x48 and data:byte(0x0B) % 0x20 >= 0x10 then
        O.mount_of[data:byte(9) + data:byte(10) * 256] = math.floor(data:byte(0x45) / 16) + data:byte(0x46) % 16 * 16
    elseif id == 0x00A then O.mount_of = {} end
end
function O.ride_up(m, race)                              -- how high a rider's name is; nil: not riding
    if not m or m.status ~= 5 and m.status ~= 85 then return nil end
    local at, tall = O.RACE_AT[race or 0], O.game_h(m.index)
    if not at then at, race = O.RACE_AT[1], 1 end
    local z = O.size_of[m.id or m.index]
    local own = z and z.v or 1
    if m.status == 85 then
        local me = windower.ffxi.get_player()
        if not O.mount_of[m.index] and me and me.index == m.index and windower.packets and windower.packets.last_incoming then      -- (just loaded, already riding)
            local ok, d = pcall(windower.packets.last_incoming, 0x037)
            if ok and type(d) == 'string' then O.mount_on(0x037, d) end
        end
        local r = O.RIDES[(O.mount_of[m.index] or 0) - 1]
        if not r and tall and not O.mount_of[m.index] then      -- (not said yet: the one whose height fits best)
            local near = 0.03
            for _, q in pairs(O.RIDES) do local off = math.abs(tall / own / q[1] - 1); if off < near then near, r = off, q end end
        end
        if r then
            local big = tall and tall / r[1] or own
            if big < 0.75 or big > 1.2 then big = own end
            return big * (r[1 + race] + at[1])
        end
    end
    local n = O.mount_of[m.index]
    if m.status == 5 or n == 0 or n == 1 or n == 34 then return own * (1.7 + at[1]) end      -- (a chocobo: its file marks no seat, so this one is an estimate)
    return (tall or 2.5) + 1.0 * own                     -- (a mount that isn't on the list: about as far over it as on most)
end
function O.person_up(t, own)                             -- nil: not known. own: it's a trust or a pet, with a look of its own
    if own then local up = O.name_up(t); if up then return up end
    elseif O.dup_look(t.name) then return nil end        -- (shown as a monster by DressUpPlus: that has its own rules)
    local m = t.index and windower.ffxi.get_mob_by_index(t.index)
    local ride = O.ride_up(m, O.RACE_AT[t.race or 0] and t.race or m and m.race)
    if ride then return ride end
    local at = O.RACE_AT[t.race or 0] or O.RACE_AT[m and m.race or 0]
    local live = m and m.status == 0 and O.game_h(t.index) or nil
    -- the race can be wrong or missing (read while they were still loading in): a Tarutaru stands half as tall as anybody else, so
    -- when what's on screen says otherwise for over half a second, that counts
    local who, now = t.id or t.index, os.clock()
    if live and (not at or at[2] < 1.4 and live > 1.7 or at[2] > 1.4 and live < 1.35) and live > 0.75 and live < 2.8 then
        local odd = O.odd[who]
        if not odd or now - odd[2] > 3 then odd = {now, now}; O.odd[who] = odd end
        odd[2] = now
        if not at or now - odd[1] > 0.5 then
            at = nil
            for _, q in ipairs(O.RACE_AT) do if not at or math.abs(q[2] - live) < math.abs(at[2] - live) then at = q end end
        end
    elseif m and m.status == 0 then O.odd[who] = nil end
    if not at then return nil end
    -- small and large ones: their name goes by how big they are. A bow, a jump or a cast changes the height for a moment, so a size counts once
    -- it has held for over a second (a small Tarutaru is 0.82 of the usual: it was taken for one of those, and got the name far over the head)
    local z = O.size_of[who]
    if not z or z.at ~= at then z = {at = at, v = 1}; O.size_of[who] = z end
    local s = live and live / at[2]
    if s and s > 0.7 and s < 1.2 then
        if not z.s or math.abs(s - z.s) > 0.03 then z.s, z.since = s, now end
        if not z.known and s > 0.75 and s < 1.09 or now - z.since > 1.2 then z.v = z.s end
        if now - z.since > 1.2 then z.known = true end
    elseif live then z.s = nil end
    return at[1] * z.v
end
-- the points you earn rise over your own head, one after the other (as they do from PointWatchPlus's bar). Off until switched on
O.PTS = {[8] = {'xp'}, [105] = {'xp'}, [253] = {'xp', true}, [371] = {'lp'}, [372] = {'lp', true}, [718] = {'cp'}, [735] = {'cp', true}, [809] = {'ep'}, [810] = {'ep', true}}
O.PT_LOOK = {xp = {'EXP', {255, 222, 141}}, lp = {'LP', {158, 219, 255}}, cp = {'CP', {216, 174, 255}}, ep = {'EP', {255, 158, 145}}}
O.pts = {}
function O.points_add(kind, words)
    local l, now = O.pts, os.clock()
    if #l >= 6 then table.remove(l, 1) end
    l[#l + 1] = {kind = kind, words = words, t = math.max(now, #l > 0 and l[#l].t + 0.75 or 0)}
end
function O.points_on(id, data)                           -- 0x02D and 0x029: what the game says you got
    if not st.over.points or D.away or #data < 0x1A then return end
    local function n32(o) local a, b, c, d = data:byte(o + 1, o + 4); return a + b * 256 + c * 65536 + d * 16777216 end
    local p = windower.ffxi.get_player()
    if not p or n32(4) ~= p.id and (id == 0x02D or n32(8) ~= p.id) then return end
    local at = id == 0x02D and 0x10 or 0x0C
    local msg, a, b = (data:byte(0x19) + data:byte(0x1A) * 256) % 32768, n32(at), n32(at + 4)
    local m = O.PTS[msg]
    if m then
        if a <= 0 then a, b = b, 0 end
        if a > 0 and a <= 1000000 then
            O.points_add(m[1], ('+%s %s%s'):format(commas(a), O.PT_LOOK[m[1]][1], m[2] and b > 1 and b < 10000 and '  #' .. b or ''))
        end
    elseif (msg == 50 or msg == 368) and a > 0 and a < 1000 then O.points_add('lp', 'Merit Point! ' .. a)
    elseif msg == 719 and a > 0 and a <= 500 then O.points_add('cp', 'Job Point! ' .. a) end
end
-- PointWatchPlus floats them up from its bar too: told every few seconds that they're shown here, it leaves them to Libra
-- (a little file of this character's own in the temp folder, with only the time in it; 0: not any more)
function O.points_say(on, now)
    if on == O.pts_said and (not on or now - O.pts_said_t < 3 and now >= O.pts_said_t) then return end
    if not on and not O.pts_said then O.pts_said = on; return end
    local p, dir = windower.ffxi.get_player(), os.getenv('TEMP') or os.getenv('TMP')
    if not p or not dir then return end
    O.pts_said, O.pts_said_t = on, now
    local f = io.open(('%s/windower_points_%s.txt'):format(dir, p.name), 'w')
    if f then f:write(('%d\n'):format(on and os.time() or 0)); f:close() end
end
function O.points_hide(b, busy)
    for i, o in ipairs(b.pts or {}) do if not (busy and busy[i]) then o.w:hide(); o.i:hide() end end
end
function O.points_draw(b, cx, foot, k, yres, now)        -- foot: over their name and its stars
    local busy = {}
    for _, f in ipairs(O.pts) do if f.slot then busy[f.slot] = true end end      -- (each keeps its own pieces to the end)
    for i = #O.pts, 1, -1 do
        local f = O.pts[i]
        local q = (now - f.t) / 1.8
        if q >= 1 or q < -4 then table.remove(O.pts, i); if f.slot then busy[f.slot] = nil end
        else
            G.popping = true
            if q >= 0 then
                b.pts = b.pts or {}
                if not f.slot then f.slot = 1; while busy[f.slot] do f.slot = f.slot + 1 end busy[f.slot] = true end
                for j = #b.pts + 1, f.slot do b.pts[j] = {w = label(false, true), i = picture()} end
                local o = b.pts[f.slot]
                local c, a = O.PT_LOOK[f.kind][2], math.floor(255 * math.min(1, q * 8) * math.min(1, (1 - q) * 2.2))
                local big = 1 + 0.4 * math.max(0, 1 - q * 9)
                local fs = math.max(7, U.round(12 * k * big))
                local size = U.round(20 * k * yres / 1080 * big)
                o.w:font(st.font); o.w:size(fs); o.w:color(c[1], c[2], c[3]); o.w:text(f.words)
                o.w:stroke_color(0, 0, 0); o.w:stroke_width(2); o.w:alpha(a); o.w:stroke_alpha(a); o.w:show()
                local w = width_of(o.w, fs, true)
                local x, y = U.round(cx - (w + size + 3) / 2), U.round(foot - (size + 4) - q * 60 * k * yres / 1080)
                o.i:pos(x, y); o.i:size(size, size); G.tex(o.i, PATH .. 'points/' .. f.kind .. '.png', a); o.i:show()
                o.w:pos(x + size + 3, y + U.round((size - fs * 1.55) / 2))
            end
        end
    end
    O.points_hide(b, busy)
end
function O.pbar_up(m)
    local gh = O.name_h(m)
    local up = (gh or HEAD[m.race] or 2.1)
    if st.over.below then up = up + (st.over.pbar_up or 0)   -- the game's own point for the name: no lift, so zooming doesn't move the bar against the name
    else up = up + st.over.lift end         -- (the bar then goes a set number of pixels under this point: the game puts its name that way, so it stays put when the camera moves)
    return up
end
function O.draw(now)
    local sd = O.settle                                  -- (1.91.1) never left unsaved if its bar stops being drawn
    if sd and os.clock() > (sd.until_t or 0) + 0.5 then O.settle = nil; if S then S.save() end end
    if not st or not st.show_over or D.zoning then O.hide(); return end
    local e = O.eyes
    if not e then O.hide(); return end
    local list = O.members()
    if now - O.last_watch > 0.5 or D.new_mob_fx then
        D.new_mob_fx = false                      -- tell the helper whose heads to look for
        O.last_watch = now
        pcall(e.clear)
        for _, m in ipairs(list) do pcall(e.watch, m.index, O.pbar_up(m)) end
        local tm = O.info_target()                -- (1.95)
        O.barw = {}                               -- (1.98) whose point is their bar's, and how high it is
        local function bar_of(mb) local up = O.mbar_up(mb); O.barw[mb.index] = up; pcall(e.watch, mb.index, up) end
        if tm then bar_of(tm) end
        for _, mb in ipairs(O.mob_list(now)) do if not tm or mb.index ~= tm.index then bar_of(mb) end end
        if st.over.mobs then
            for id, fx in pairs(D.fx) do
                if fx.mob and now - fx.t < 1.5 and fx.t - now < 3 then
                    if not fx.learned then O.learn(windower.ffxi.get_mob_by_index(fx.index)); fx.learned = true end
                    local h = O.name_up(fx)              -- (1.98) over its name's real place, when that's known
                    local up = h and h + 0.3 + (st.over.mob_lift or 0) or O.mob_up(fx)
                    fx.lift = O.barw[fx.index] and up - O.barw[fx.index] or 0      -- (one point for each: its bar's stays, or the bar would jump while the mark shows)
                    if not O.barw[fx.index] then pcall(e.watch, fx.index, up) end
                    if O.log and not fx.logged then O.log_h(fx, up); fx.logged = true end
                end
            end
        end
    end
    local xres, yres = screen()
    local used = {}
    local ow = O.own and O.own.plate
    for i, m in ipairs(list) do
        local hs0, fx0 = O.hp[m.index], D.fx[m.id]
        local fxi = st.over.fx_icons ~= false and O.fx_ids(m.id, false) or {}
        local need = D.demo or not hs0 or m.hpp ~= hs0.last or (hs0.lag or 0) > m.hpp or hs0.drop or hs0.rise or hs0.num
            or (now - (hs0.changed or -1e9)) < 4 or (fx0 and now - fx0.t < 1.5 and fx0.t - now < 3) or #fxi > 0
            or m.me and #O.pts > 0 or O.place or O.drag or O.settle or st.over.always  -- (1.88.1 always: every bar stays up, to top everyone off)  (1.88) placing bars (//libra overhead setup): every bar shows, to be dragged into place
        local ok, sx, sy, depth, vw, vh = false
        if need then ok, sx, sy, depth, vw, vh = pcall(e.get, m.index) end
        if ok and sx and m.shift then sx = sx + m.shift * st.over.scale end      -- (the demo's made-up pet, beside you)
        local pl = ow and ow(m.id) or nil                -- (your own overname.lua draws this one's name: what Libra puts by it goes into the scene too)
        if ok and not pl and O.far_off(m) then ok = false end
        D.scene.on = pl and m.id or nil
        if O.ui[i] and O.ui[i].sc ~= D.scene.on then O.bar_gone(O.ui[i]); O.ui[i] = nil end
        local b = O.bar(i)
        b.sc = D.scene.on
        used[i] = true
        if ok and sx and vw and vw > 0 then
            if D.demo then m.hpp = D.demo_bars and D.demo_hits(now, i) or math.floor(55 + 45 * math.sin(now * 0.7 + i)) end
            -- smaller with distance, like the game's own names
            local near = U.clamp(12 / math.max(depth or 12, 1), 0.65, 1.15)
            -- a big hit: the bar pops out a little, then settles
            local hs = O.hp[m.index] or {last = m.hpp, lag = m.hpp, t = now}
            O.hp[m.index] = hs
            if m.hpp <= hs.last - 10 then hs.pop = now end
            if m.hpp < hs.last then hs.hold = now + 0.4; hs.drop = {from = m.hpp, to = hs.last, t0 = now} end
            if not D.demo and m.id then D.spell_hit_check(hs, m.id, m.hpp, now) end      -- (1.92.3)
            if m.hpp > hs.last then
                hs.rise = {from = hs.last, to = m.hpp, t0 = now}
                hs.num = {t0 = now, at = (m.hpp + hs.last) / 2, pct = m.hpp - hs.last}     -- healed: +1,234 off the bar
            end
            if m.hpp > hs.lag then hs.lag = m.hpp end
            local dt = math.min(0.2, now - hs.t); hs.t = now
            if now > (hs.hold or 0) and hs.lag > m.hpp then hs.lag = math.max(m.hpp, hs.lag - 45 * dt) end
            if m.hpp ~= hs.last then hs.changed = now end
            hs.last = m.hpp
            -- only while their HP is moving: gone 3s after the last change (1.5s once they're back to full),
            -- fading out over half a second
            local life = m.hpp >= 100 and 1.5 or 3
            local age = now - (hs.changed or -1e9)
            if hs.lag > m.hpp then age = 0 end            -- still draining
            local fade = D.demo and 1 or (age < life and 1 or math.max(0, 1 - (age - life) / 0.5))
            if (fxi.nd or 0) > 0 and st.over.fx_bars ~= false then fade = 1 end     -- a debuff on them: the bar stays
            if O.place or st.over.always or (O.drag and O.drag.index == m.index) or (O.settle and O.settle.index == m.index) then fade = 1 end
            if m.nobar then fade = 0 end
            if fade > 0 and fade < 1 then G.popping = true end      -- only while it's fading out
            local pop = 1
            if hs.pop and now - hs.pop < 0.45 then
                local u = (now - hs.pop) / 0.45
                pop = u < 0.25 and (1 + 0.35 * math.sin(math.pi / 2 * u / 0.25)) or (u < 0.4 and 1.35 - (u - 0.25) * 2.33 or 1)
            end
            local k = st.over.scale * near * pop
            local w, h = U.round(64 * k), math.max(3, U.round(6 * k))
            if st.over.pbar_w == 'fixed' then                         -- the same size at any distance, as the game's names are
                w = U.round(64 * st.over.scale * pop * yres / 1080)
            elseif st.over.pbar_w == 'name' then                      -- as wide as the name over it (the game's name letters are about 13.5 pixels apart at 1080p)
                local nm = D.demo and ('Member ' .. i) or m.name or ''      -- (the game's own name, not Libra's 'No Player Names' ones)
                w = U.round(math.max(3, #nm) * 13.5 * pop * yres / 1080)
                if (st.over.pbar_align or 'all') == 'all' and not m.trust and not m.pet and (O.icon[m.id] or D.demo) and not pl then
                    w = w + U.round(39 * pop * yres / 1080)              -- under the icon too (it and the gap after it: about 39 pixels at 1080p)
                end
            end
            local cx, cy = sx * xres / vw, sy * yres / vh
            local x, y = U.round(cx - w / 2), U.round(cy - h)
            x = x + G.wobble(m.id, now, k)
            if st.over.below then
                y = U.round(cy + (st.over.pbar_y or 6) * yres / 1080)       -- just under the name: pixels, not yalms, as the game does
                -- zoomed out, the head comes up close under the name: the bar goes over the name (and its stars) instead
                local px = (st.over.far or 'above') == 'above' and O.cam_zoom()
                if px then
                    local fz = st.over.far_px or 90                   -- zoomed out: a yalm by you takes fewer pixels than this
                    if px < fz then hs.far = true elseif px > fz * 1.1 then hs.far = false end      -- (a little gap, so it doesn't flicker at the edge)
                end
                -- someone very big (a large DressUpPlus monster): over the name, as when zoomed out
                local gh = not m.pet and O.name_h(m)
                local lk = not m.pet and not m.trust and O.dup_look(m.name)
                if lk and O.raw_h[m.index] then gh = O.raw_h[m.index] * (O.raw_h[m.index] < 2.6 and 1 or st.over.mon_k or 0.55) end   -- (1.91.1) a look's size by its usual share, so dragging its bar never flips it over / under the name
                local big = gh and gh > (st.over.big_h or 3.5)
                hs.above = hs.far or big or nil
                local dk = O.drag or O.settle
                if dk and dk.index == m.index then hs.above = dk.above end    -- (it doesn't flip over / under while being dragged)
                O.cam_dist()
                local ppy0 = O.cam_lens and depth and depth > 0.3 and (O.cam_lens * yres / 2 / depth) or (60 * yres / 1080)
                local od = b.od or {}; b.od = od          -- (what a drag of this bar needs to know)
                od.index, od.name, od.ppy, od.above, od.own = m.index, m.name, ppy0, hs.above, not m.pet and not m.trust
                od.look = od.own and O.dup_look(m.name) or nil
                if (st.over.bar_style or 'classic') == 'divider' then y = y + U.round(8 * k) end      -- (1.93) room for its gold line
                if hs.above then                             -- over the name and its stars: they sit higher over the point the closer the camera is,
                    -- so part of it is in yalms (pixels a yalm takes there, from the camera's lens and how far they are) and part in pixels
                    O.cam_dist()
                    local ppy = O.cam_lens and depth and depth > 0.3 and (O.cam_lens * yres / 2 / depth) or (60 * yres / 1080)
                    y = U.round(cy - ppy * (st.over.far_w or 0.55) - (st.over.far_y or -2) * yres / 1080 - h)
                end
                if pl and pl.hangs and not hs.above then          -- (its name is where the game has it: the bar goes right under its letters)
                    y = U.round(pl.bottom + ((st.over.pbar_y or 6) - 12) * yres / 1080 - (st.over.pbar_up or 0) * ppy0)
                end
                -- (1.92.14) a look whose name sits off to one side (a big monster's): its bar moves sideways too, in yalms so it holds at any zoom
                if od.look then x = x + O.look_dx(od.look, m.index, ppy0) end     -- (1.93.6) on its body, so it holds as the camera turns
                od.x, od.ppy0 = x, ppy0
                od.y = y                                     -- (1.91.1) where the bar really is, for grabbing it
                local dg = O.drag or O.settle
                if dg and dg.look and dg.index == m.index and dg.tgt then y = O.follow(dg, y) end
                if m.trust and not pl then x = x + U.round((st.over.trust_x or 16) * near * yres / 1080) end   -- a trust's name starts after its icon
                if not pl and not m.trust and not m.pet and (O.icon[m.id] or D.demo) and (st.over.pbar_align or 'all') == 'name' then x = x + U.round((st.over.pbar_x or 16) * yres / 1080) end   -- (the game's names don't shrink with distance, so neither does this)   -- a player's name, too, starts after the icon in front of it
            end
            if pl and pl.target then                     -- (your target: its bar is the big one under its name)
                k, near, hs.above = pl.k, pl.small, nil
                x, y, w, h = U.round(pl.bx), U.round(pl.by), U.round(pl.bw), math.max(3, U.round(pl.bh))
                cx = pl.x
            end
            local c = hp_color(m.hpp)
            local edge = st.border or {20, 20, 25}
            if fade <= 0 then
                b.edge:hide(); b.empty:hide(); b.chunk:hide(); b.fill:hide(); b.drop:hide(); b.drop2:hide(); b.rise:hide(); b.name:hide(); b.fx_sign:hide(); b.fx_icon:hide(); b.geo = nil
                G.style_off(b)
            else
            local A = function(v) return math.floor(v * fade) end
            box_at(b.edge, x - 1, y - 1, w + 2, h + 2, edge, A(230))
            box_at(b.empty, x, y, w, h, {25, 25, 30}, A(210))
            local fw = U.round(w * U.clamp(m.hpp, 0, 100) / 100)
            local lw = U.round(w * U.clamp(hs.lag, 0, 100) / 100)
            if lw > fw then box_at(b.chunk, x + fw, y, lw - fw, h, {255, 235, 225}, A(220)) else b.chunk:hide() end
            if fw > 0 then box_at(b.fill, x, y, fw, h, c, A(255)) else b.fill:hide() end
            -- the lost piece breaks off and falls away, as on the target bar (no numbers here)
            local dr = hs.drop
            local dlen = dr and G.chunk_len(G.drop_kind_over(dr, m.id, now))
            if dr and now - dr.t0 < dlen then
                local p = (now - dr.t0) / dlen
                local x1, x2 = x + U.round(w * dr.from / 100), x + U.round(w * dr.to / 100)
                G.drop_piece(b, b.drop, b.drop2, x1, x2, y, h, p, k, fade, dr)
                G.popping = true
            else
                hs.drop = nil
                b.drop:hide(); b.drop2:hide(); G.chunk_off(b)
            end
            b.is_over = true                            -- (1.92.6) Blue Magic moves over the caster show only on these bars
            G.marks_draw(b, m.id, x, y, w, h, k, fade, now, fw)
            -- healed: the gained piece flashes green and floats up off the bar as it fades
            local ri = hs.rise
            if ri and st.heal_fx == 'motes' and now - ri.t0 < 0.9 then
                b.rise:hide()
                G.heal_piece(b, x + U.round(w * ri.from / 100), x + U.round(w * ri.to / 100), y, h, (now - ri.t0) / 0.9, k, fade)
                G.popping = true
            elseif ri and now - ri.t0 < 0.6 then
                G.heal_off(b)
                local p = (now - ri.t0) / 0.6
                local x1, x2 = x + U.round(w * ri.from / 100), x + U.round(w * ri.to / 100)
                local shrink = U.round((x2 - x1) * p * 0.3)
                box_at(b.rise, x1 + U.round(shrink / 2), y - U.round(p * p * 12 * k), math.max(1, x2 - x1 - shrink), h,
                    {math.floor(210 - 90 * p), 255, math.floor(215 - 85 * p)}, A(math.floor(255 * (1 - p))))
                G.popping = true
            else
                hs.rise = nil
                b.rise:hide(); G.heal_off(b)
            end
            G.style_core(b, hs, st.over.bar_style or 'classic', x, y, w, h, fw, U.clamp(m.hpp, 0, 100), {fill = c, edge = edge, empty = {25, 25, 30}},
                now, k, 0, function(all) if all then b.edge:hide(); b.empty:hide(); b.fill:hide() end; b.chunk:hide(); b.drop:hide(); b.drop2:hide() end, fade, 28)
            if st.over.names then
                local fs = math.max(7, U.round(9 * st.over.scale * (math.floor(near * 4 + 0.5) / 4)))   -- steady size
                local o = b.name
                o:font(st.font); o:size(fs); o:color(235, 235, 235); o:text(D.demo and (m.pet and (m.id == -4 and 'Ifrit' or 'Pet') or ('Member ' .. i)) or D.anon(m.name, m.id))
                o:alpha(A(255)); o:stroke_alpha(A(255)); o:show()
                o:pos(U.round(cx - width_of(o, fs, true) / 2), y - U.round(fs * 1.6))
            else
                b.name:hide()
            end
            b.geo = {x = x - 2, y = y - 2, w = w + 4, h = h + 4}
            end
            -- healed: "+1,234" in green rising off the piece that came back, as the monster bars do
            local nm = hs.num
            if nm and now - nm.t0 < 1 and st.over.heal_nums ~= false then
                local p = now - nm.t0
                local amt = D.hits_near(m.id, nm.t0, true)
                local txt = amt > 0 and ('+' .. commas(amt)) or ('+' .. math.floor(nm.pct + 0.5) .. '%')
                local tx = b.num
                local fs = math.max(7, U.round(10 * st.over.scale * (math.floor(near * 4 + 0.5) / 4)))   -- steady size
                local a2 = math.floor(255 * (1 - p * p))
                tx:font(st.font); tx:size(fs); tx:color(120, 235, 130); tx:alpha(a2)
                tx:stroke_color(0, 0, 0); tx:stroke_width(2); tx:stroke_alpha(math.floor(a2 * 0.86)); tx:text(txt); tx:show()
                local tw = width_of(tx, fs, true)
                local nx = x + U.round(w * nm.at / 100) - tw / 2
                tx:pos(U.round(U.clamp(nx, x - tw / 2, x + w - tw / 2)), U.round(y + h + 2 - p * 14 * k))
                G.popping = true
            else
                hs.num = nil; b.num:hide()
            end
            -- debuffs (asleep, paralysed...): small icons over the name while they last
            if #fxi > 0 then O.put_fx_icons(b.ic, fxi, U.round(x + w / 2), y, k, near, yres, st.over.below and hs.above) else O.hide_fx_icons(b.ic) end
            -- a buff or debuff just landed on them: "+ icon" (green) or "- icon" (red) pops up over the
            -- head and floats away
            local fx = D.fx[m.id]
            if fx and not (m.me and st.over.fx_self or (not m.me and st.over.fx)) then fx = nil end
            if D.demo and not fx then
                local ph = (now + i * 1.3) % 6
                if ph < 0.05 then D.fx[m.id or -i] = {status = i % 2 == 0 and 33 or 13, t = now, bad = i % 2 ~= 0} end
                fx = D.fx[m.id or -i]
            end
            if fx and now < fx.t and fx.t - now < 3 then G.popping = true end     -- waiting for the animation
            if fx and now >= fx.t and now - fx.t < 1.3 then
                local p = (now - fx.t) / 1.3
                local pop = p < 0.15 and (0.5 + 0.7 * math.sin(math.pi / 2 * p / 0.15)) or (p < 0.3 and 1.2 - (p - 0.15) * 1.33 or 1)
                local isz = U.round(16 * st.over.scale * near * pop)
                local fs = math.max(7, U.round(12 * st.over.scale * (math.floor(near * 4 + 0.5) / 4)))   -- steady: no new font each frame
                local alpha = p < 0.7 and 255 or math.floor(255 * (1 - (p - 0.7) / 0.3))
                local bar_up = fade > 0
                local top = bar_up and (y - U.round((st.over.names and 9 * k * 1.6 or 0) + isz + 4 + p * 12 * k))
                    or (y + U.round(isz * 0.25 - p * 12 * k))
                if bar_up and st.over.below then top = top - U.round(16 * k) end   -- over the game's name, not on it
                top = top + U.round((st.over.fx_y or 0) * st.over.scale)
                local sg = b.fx_sign
                local sc = fx_col(fx)
                sg:font(st.font); sg:size(fs); sg:color(sc[1], sc[2], sc[3]); sg:text(fx.sign or (fx.off and '-' or '+'))
                sg:stroke_color(0, 0, 0); sg:stroke_width(2); sg:alpha(alpha); sg:stroke_alpha(alpha); sg:show()
                local sw = width_of(sg, fs, true)
                local left = U.round(cx - (sw + 2 + isz) / 2)
                sg:pos(left, top + U.round((isz - fs * 1.55) / 2))
                local path = fx.icon or R.icon(fx.status, fx.bad)
                if path then
                    local ic = b.fx_icon
                    ic:pos(left + U.round(sw) + 2, top); ic:size(isz, isz); G.tex(ic, path, alpha)
                else
                    b.fx_icon:hide()
                end
                G.popping = true
            else
                b.fx_sign:hide(); b.fx_icon:hide()
            end
            if m.me and D.demo and st.over.points and now % 5 < 0.1 and #O.pts == 0 then O.points_add('xp', '+1,482 EXP  #7'); O.points_add('cp', '+1,210 CP  #7') end
            if m.me and #O.pts > 0 then
                local foot = (pl and pl.top or cy - 16 * yres / 1080) - 34 * yres / 1080      -- (their name, then the stars over it)
                if fade > 0 and y < foot + 6 then foot = y - 4 * k end
                O.points_draw(b, cx, foot, st.over.scale * near, yres, now)
            else O.points_hide(b) end
        else
            O.points_hide(b)
            b.edge:hide(); b.empty:hide(); b.chunk:hide(); b.fill:hide(); b.drop:hide(); b.drop2:hide(); b.rise:hide(); b.name:hide(); b.fx_sign:hide(); b.fx_icon:hide(); b.geo = nil; G.style_off(b)
            b.num:hide(); O.hide_fx_icons(b.ic)
        end
    end
    D.scene.on = nil
    D.scene.fx = true; O.draw_mob_fx(now); D.scene.fx = nil          -- (.fx: numbers and hits that fly about)
    O.draw_target_info(now)
    O.draw_mob_bars(now)
    for i, b in pairs(O.ui) do
        if not used[i] then G.style_off(b); b.drop2:hide(); b.edge:hide(); b.empty:hide(); b.chunk:hide(); b.fill:hide(); b.drop:hide(); b.rise:hide(); b.name:hide(); b.fx_sign:hide(); b.fx_icon:hide(); b.num:hide(); O.hide_fx_icons(b.ic); b.geo = nil end
    end
end
-- how high a mob's name sits: bigger models are taller (a rough guess; //libra overhead moblift adjusts it)
-- Families the guess gets wrong have their own height below, and //libra overhead mobheight sets one
-- for the monster you're targeting (kept by name, so every one of that kind gets it).
local MOB_FAMILY_H = {
    -- low, long bodies the size guess puts too low (flyers are left to the guess, which suits them)
    {'scorpion', 3.4}, {'crab', 2.4}, {'beetle', 2.6}, {'spider', 2.6}, {'crawler', 1.8}, {'eruca', 1.8},
    {'worm', 2.2}, {'leech', 1.6}, {'slime', 1.8}, {'rabbit', 1.4}, {'sheep', 2.2},
    {'tiger', 2.6}, {'coeurl', 2.6},
}
-- how tall the game itself has this player or monster (the top of the box it keeps around the
-- model), read by the helper and kept a few seconds per entity; nil when the helper can't
O.gh = {}
function O.game_h(index)
    if not index then return nil end
    local c = O.gh[index]
    local now = os.clock()
    if c and now - c.t < 0.5 then return c.h end         -- (read again often: DressUpPlus can make someone a monster of another height at any moment)
    local e = O.eyes
    local h = e and e.height and select(2, pcall(e.height, index))
    if type(h) ~= 'number' then h = nil end
    O.gh[index] = {h = h, t = now}
    return h
end
-- //libra overhead log: each monster mark writes what it was placed by to data/heights.txt
function O.log_h(fx, up)
    local e = O.eyes
    local r = e and e.height and {pcall(e.height, fx.index)} or {}
    local mb = windower.ffxi.get_mob_by_index(fx.index)
    local f = io.open(windower.addon_path .. 'data/heights.txt', 'a')
    if not f then return end
    f:write(('%s %s idx %d model %s size %s | mark at %.2f | game avg %s corners %s %s %s %s | status %s\n'):format(
        os.date('%H:%M:%S'), fx.name or '?', fx.index or 0, tostring(O.model[fx.index]), tostring(fx.size), up,
        tostring(r[2]), tostring(r[3]), tostring(r[4]), tostring(r[5]), tostring(r[6]),
        tostring(mb and mb.status)))
    f:close()
end
function O.mob_h_of(name)
    local n = (name or ''):lower()
    if n == '' then return nil end
    local set = st.over.mob_h and st.over.mob_h[n]
    if set then return set, true end
    for _, f in ipairs(MOB_FAMILY_H) do if n:find(f[1], 1, true) then return f[2] end end
end
-- The game makes a monster's box taller while it's fighting (an Ashen Tiger: 2.52 idle, 3.76
-- engaged), so its height is learned while it's idle (when you target it, and whenever a mark goes
-- over an idle one) and kept by name; engaged ones use that.
O.model = {}                                            -- entity index -> its model, from the game's updates
local function keys_of(name, index)                     -- what a monster's learning is kept under
    local k = {}
    if name then k[#k + 1] = name:lower() end
    local m = index and O.model[index]
    if m then k[#k + 1] = 'm' .. m end                  -- every monster with the same look shares this one
    return k
end
local function first(t, ks) for _, k in ipairs(ks) do if t[k] then return t[k] end end end
function O.learn(mb)
    if not mb or mb.spawn_type ~= 16 or not mb.name or O.fixed_h(mb.name) or O.made_race(mb.index) then return end
    local h = O.game_h(mb.index)
    if not h then return end
    st.over.idle_h = st.over.idle_h or {}
    st.over.grow = st.over.grow or {}
    h = math.floor(h * 100 + 0.5) / 100
    local ks = keys_of(mb.name, mb.index)
    if mb.status == 0 then                              -- idle: its height
        local two = O.two_boxes(O.model[mb.index] and O.name_point(O.model[mb.index]))
        for _, k in ipairs(ks) do
            local old = st.over.idle_h[k]
            -- (Dec 27) idle, but still as tall as while it fights: that's not its idle height
            if not (old and two and math.abs(h / old - two) < 0.04) and (not old or math.abs(old - h) > 0.05) then st.over.idle_h[k] = h; O.learn_dirty = true end
        end
    elseif mb.status == 1 then                          -- fighting: how much it grew, if its idle height is known
        local idle = first(st.over.idle_h, ks)
        if idle and idle > 0 then
            local g = math.floor(U.clamp(h / idle, 1, 2.5) * 100 + 0.5) / 100
            for _, k in ipairs(ks) do
                local old = st.over.grow[k]
                if not old or math.abs(old - g) > 0.03 then st.over.grow[k] = g; O.learn_dirty = true end
            end
        end
    end
end
-- families whose height can't be learned: worms sink into the ground while idle, so what was learned was
-- far too low (their bars and icons sat well under the name)
local MOB_FIXED_H = {{'worm', 3.6}}
function O.fixed_h(name)
    local n = (name or ''):lower()
    for _, f in ipairs(MOB_FIXED_H) do if n:find(f[1], 1, true) then return f[2] end end
end
function O.mob_up(fx)
    local own = st.over.mob_h and fx.name and st.over.mob_h[fx.name:lower()]
    if own then return own + (st.over.mob_lift or 0) end   -- one you set yourself wins
    local fixed = O.fixed_h(fx.name)
    if fixed then return fixed + (st.over.mob_lift or 0) end
    local ks = keys_of(fx.name, fx.index)
    local nu, hides = O.name_up(fx)
    if nu and hides then return nu + (st.over.mob_lift or 0) end          -- (what's learned of these can be from the sky)
    local idle = first(st.over.idle_h or {}, ks)            -- by name, else by look
    if idle then return idle + 0.3 + (st.over.mob_lift or 0) end
    local g = O.game_h(fx.index)                            -- the game's own height for it
    if g then                                               -- fighting and never seen idle: take off how
        local mb = windower.ffxi.get_mob_by_index(fx.index) -- much its kind grows, once that's known
        local grow = mb and mb.status == 1 and first(st.over.grow or {}, ks)
        if grow then return g / grow + 0.3 + (st.over.mob_lift or 0) end
    end
    if g then return g + 0.3 + (st.over.mob_lift or 0) end
    local h = O.mob_h_of(fx.name)
    if h then return h + (st.over.mob_lift or 0) end
    local sz = tonumber(fx.size) or 0
    local up = sz > 0 and U.clamp(sz * 1.7, 1.6, 12) or 2.8
    return up + 0.2 + (st.over.mob_lift or 0)
end

-- the debuffs that matter at a glance, most important first: a small icon over the name while they last
local OVER_FX = {2, 19, 193, 7, 10, 28, 14, 17, 11, 4, 6, 16, 12, 13, 5, 15, 31, 21, 3, 194, 192, 134, 135,
    -- the stat-downs moves and spells add (Tenebral Crush's and Benthic Typhoon's Defense Down, Blinding Fulgor's...)
    149, 147, 146, 148, 167, 175, 174, 404, 156, 144, 145, 136, 137, 138, 139, 140, 141, 142, 186, 189, 168, 177,
    128, 129, 130, 131, 132, 133}     -- (Burn, Frost, Choke, Rasp, Shock, Drown: Conflag Strike's and the like)
-- steps' dazes (Lethargic, Sluggish, Weakened, Bewildered: each level 1-5), after the others
for _, first in ipairs({386, 391, 396, 448}) do for lv = 0, 4 do OVER_FX[#OVER_FX + 1] = first + lv end end
local OVER_FX_SET = {}
for i, id in ipairs(OVER_FX) do OVER_FX_SET[id] = i end
OVER_FX_SET[DIA_SHOT] = OVER_FX_SET[134]
O.OVER_FX = OVER_FX
-- (1.80) the buffs offered in the picker (with whatever you already watch, and BuffBar's big ones)
O.PICK_BUFFS = {'Chocobo Jig', 'Flee', 'Haste', 'Regen', 'Refresh', 'Phalanx', 'Stoneskin', 'Aquaveil', 'Blink', 'Copy Image',
    'Protect', 'Shell', 'Reraise', 'Sneak', 'Invisible', 'Deodorize', 'Food', 'Embrava', 'Haste Samba', 'Berserk', 'Aggressor',
    'Warcry', 'Last Resort', 'Hasso', 'Seigan', 'Third Eye', 'Sentinel', 'Rampart', 'Defender', 'Composure', 'Saboteur',
    'Minuet', 'March', 'Madrigal', 'Ballad', 'Paeon', 'Minne', 'Prelude', 'Mambo', 'Etude', 'Carol', 'Mazurka', 'Enlight',
    'Enfire', 'Enblizzard', 'Enaero', 'Enstone', 'Enthunder', 'Enwater', 'Barfire', 'Barblizzard', 'Baraero', 'Barstone', 'Barthunder',
    'Barwater', 'Auspice', 'Afflatus Solace', 'Sublimation: Activated', 'Klimaform', 'Divine Seal', 'Elemental Seal'}
function O.fx_ids(id, mob)
    local have, ends = {}, {}                       -- ends: effect -> when it wears off (os.clock), when known
    if D.demo and not mob and (id == -4 or D.is_pet and D.is_pet(windower.ffxi.get_mob_by_id(id))) then     -- the demo: a pet with made-up effects
        local now, out, bl = os.clock(), {}, {}
        for _, e in ipairs(D.demo_pet_fx(now, id % 7)) do
            if e.buff then bl[#bl + 1] = e.status elseif #out < 4 then out[#out + 1] = e.status end
            ends[e.status] = e.end_c
        end
        out.nd = #out
        for _, b in ipairs(bl) do out[#out + 1] = b end
        out.ends = ends
        return out
    end
    if mob then                                     -- a monster: every debuff it has (the usual ones first)
        for eff, e in pairs(st.over.fx_icons ~= false and D.mobs[id] or {}) do
            if not (type(e) == 'table' and e.buff) and not O.fx_hidden(eff) then
                local k = eff == 134 and type(e) == 'table' and e.shot and DIA_SHOT or eff
                have[#have + 1] = k; ends[k] = type(e) == 'table' and e.end_c or nil
            end
        end
    else
        if id == D.me_id then
            for _, b in ipairs(D.self_buffs or {}) do if OVER_FX_SET[b.id] and not O.fx_hidden(b.id) then have[#have + 1] = b.id; ends[b.id] = b.end_c end end
        else for _, b in ipairs(D.pbuffs[id] or {}) do if OVER_FX_SET[b] and not O.fx_hidden(b) then have[#have + 1] = b end end end
        for b, ec in pairs(D.fbuffs[id] or {}) do
            if OVER_FX_SET[b] and not O.fx_hidden(b) then have[#have + 1] = b; if not ends[b] and type(ec) == 'number' then ends[b] = ec end end
        end
    end
    table.sort(have, function(a, b) return (OVER_FX_SET[a] or 500 + a) < (OVER_FX_SET[b] or 500 + b) end)
    local out, seen = {}, {}
    local most = mob and O.fx_most() or 4
    for _, b in ipairs(have) do if not seen[b] and #out < most then seen[b] = true; out[#out + 1] = b end end
    out.nd = #out                                   -- how many are debuffs (they keep the bar up)
    out.mob = mob
    if mob then                                     -- its own buffs, after them
        if st.over.mob_buffs ~= false then
            local bl, mb = {}, D.mobs[id] or {}
            for eff, e in pairs(mb) do if type(e) == 'table' and e.buff and D.mbuff_on(eff) then bl[#bl + 1] = eff; ends[eff] = e.end_c; if e.mob_own and D.mbuff_past(e, os.clock()) == 'dim' then out.old = out.old or {}; out.old[eff] = true end end end
            table.sort(bl, function(a, b) return (mb[a].start or 0) < (mb[b].start or 0) or mb[a].start == mb[b].start and a < b end)
            for i = 1, math.min(#bl, 6) do out[#out + 1] = bl[i] end
        end
        out.ends = ends
        return out
    end
    -- buffs: the ones you chose to watch (//libra watch regen), or all of them
    local mode = st.over.buff_mode or 'watched'
    local watch = O.watched()
    if G.equip_open and not mob then mode = 'off' end                               -- the equipment menu is open: buffs step aside
    if mode == 'picked' or mode == 'buffbar' then mode = 'watched' end
    if mode ~= 'off' and (mode == 'all' or next(watch)) then
        local bl = {}
        local function want(b) return b and not OVER_FX_SET[b] and not seen[b] and (mode == 'all' or watch[b]) end
        do
            if id == D.me_id then
                for _, b in ipairs(D.self_buffs or {}) do if want(b.id) then bl[#bl + 1] = b.id; ends[b.id] = b.end_c end end
            else for _, b in ipairs(D.pbuffs[id] or {}) do if want(b) then bl[#bl + 1] = b end end end
            for eff, e in pairs(D.mobs[id] or {}) do if want(eff) then bl[#bl + 1] = eff; ends[eff] = type(e) == 'table' and e.end_c or nil end end   -- (a pet's)
            local fb = D.fbuffs[id] or {}
            for b, ec in pairs(fb) do
                if type(ec) == 'number' and os.clock() > ec + 3 and not D.pbuffs[id] then fb[b] = nil       -- worn off (trusts get no list)
                elseif want(b) then bl[#bl + 1] = b; if not ends[b] and type(ec) == 'number' then ends[b] = ec end end
            end
        end
        table.sort(bl, function(a, b) local wa, wb = watch[a] and 0 or 1, watch[b] and 0 or 1; if wa ~= wb then return wa < wb end return a < b end)
        for _, b in ipairs(bl) do if not seen[b] and #out < 6 then seen[b] = true; out[#out + 1] = b end end
    end
    out.ends = ends
    return out
end
-- with nothing watched yet, these show over heads (movement buffs like Chocobo Jig, and the everyday ones)
local DEFAULT_WATCH = {'Chocobo Jig', 'Flee', 'Haste', 'Regen', 'Refresh', 'Phalanx', 'Reraise', 'Sneak', 'Invisible', 'Aquaveil', 'Stoneskin'}
-- (1.80) which buffs show over heads: Only My Picks ('picked', as before 1.66), The Usual Ones + My Picks ('watched'),
-- BuffBar's Big Ones + My Picks ('buffbar'), All, or None
function O.watched()
    local mode = st.over.buff_mode or 'watched'
    local picks = type(st.over.watch) == 'table' and st.over.watch or {}
    if mode == 'picked' then return picks end
    local w = {}
    for id in pairs(picks) do w[id] = true end
    if mode == 'buffbar' then
        local d = BB.get()
        for id in pairs(d and d.bigset or {}) do w[id] = true end
    else
        for id in pairs(O.default_watch()) do w[id] = true end
    end
    return w
end
function O.fx_hidden(b) return type(st.over.no_fx) == 'table' and st.over.no_fx[b] and true or false end
function O.default_watch()
    if not O.dw then
        O.dw = {}
        for _, n in ipairs(DEFAULT_WATCH) do
            local low = n:lower()
            for id, b in pairs(res.buffs) do
                if ((b.en or b.english or '')):lower() == low then O.dw[id] = true end
            end
        end
    end
    return O.dw
end
-- a buff by name ("regen", "haste", "protect"): its id
function O.buff_id(name)
    local q = (name or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
    if q == '' then return nil end
    local best
    for id, b in pairs(res.buffs) do
        local n = ((b.en or b.english or '')):lower()
        if n == q then return id, b.en or b.english end
        if not best and n:find(q, 1, true) == 1 then best = {id, b.en or b.english} end
    end
    if best then return best[1], best[2] end
end
-- draw them centred over a bar's spot (cx, y = the bar's top), above the game's name
-- how many icons go under a monster's bar (Settings, Over Heads: How Many)
function O.fx_most()
    local m = st.over.fx_max or '6'
    return m == 'all' and 32 or tonumber(m) or 6
end
function O.put_fx_icons(pool, ids, cx, y, k, near, yres, over)       -- over: the bar is over the name, so the icons go over the bar, off the name
    local isz = math.max(12, U.round(18 * st.over.scale * near * yres / 1080))
    local nameh = U.round(17 * near * yres / 1080)
    local gap = math.max(1, U.round(2 * k))
    local timers = st.over.fx_timers ~= false
    -- the time left over each icon: a steady size (a new size each frame would mean a new font)
    local fs = math.max(7, U.round(9 * st.over.scale * (math.floor(near * 4 + 0.5) / 4)))
    local tw0 = U.round(fs * 2.2)                                  -- the least room right of an icon for its time
    local now0 = os.clock()
    local has = {}
    for i, b in ipairs(ids) do local ec = timers and ids.ends and ids.ends[b]; has[i] = ec and ec - now0 > 0 end
    local most = ids.mob and math.max(6, O.fx_most()) + #ids - (ids.nd or #ids) or 6      -- (party members: 6, as always)
    local n = math.min(#ids, most)
    local per = st.over.fx_wrap == 'two' and 6 or n      -- icons a row: all in one, or 6 a row
    -- (Dec 28) each time gets the room it really takes: "12:23" ran over the next icon (Mighty Guard's, after Haste's)
    pool.t = pool.t or {}
    local room, words = {}, {}
    for i = 1, n do
        if has[i] then
            local sec, t = math.ceil(ids.ends[ids[i]] - now0), pool.t[i]
            if not t then t = label(false, true); pool.t[i] = t end
            words[i] = sec >= 60 and ('%d:%02d'):format(math.floor(sec / 60), sec % 60) or tostring(sec)
            t:font(st.font); t:size(fs); t:text(words[i])
            room[i] = math.max(tw0, math.ceil((width_of(t, fs, true))) + 2)
        end
    end
    local function row_start(first)                     -- where the row that starts with icon 'first' begins (centred)
        local total = 0
        for i = first, math.min(n, first + per - 1) do total = total + isz + (room[i] or 0) + (i > first and gap * 3 or 0) end
        return U.round(cx - total / 2)
    end
    local x0 = row_start(1)
    local barh = math.max(3, U.round(6 * k))
    local iy0 = U.round(y + barh + 2 * k + 1 + (st.over.icon_y or 0) * st.over.scale)   -- just under the bar
    if over then
        local rows = per > 0 and math.ceil(n / per) or 1
        iy0 = U.round(y - 2 * k - 1 - rows * (isz + gap * 2) + gap * 2)               -- just over the bar (all its rows)
    end
    local iy = iy0
    for i = 1, math.max(n, #pool) do
        if i <= n and per > 0 and i > 1 and (i - 1) % per == 0 then      -- a new row under the last one
            x0 = row_start(i); iy = iy0 + math.floor((i - 1) / per) * (isz + gap * 2)
        end
        local p, t = pool[i], pool.t[i]
        local path = i <= n and ids[i] and R.icon(ids[i], i <= (ids.nd or #ids))
        if path then
            if not p then p = picture(); pool[i] = p end
            local ix = x0
            x0 = x0 + isz + (room[i] or 0) + gap * 3
            p:pos(ix, iy); p:size(isz, isz); G.tex(p, path, ids.old and ids.old[ids[i]] and 80 or 235)
            local ec = timers and ids.ends and ids.ends[ids[i]]
            local left = ec and (ec - now0)
            if words[i] then
                local c = left <= 10 and {255, 122, 106} or (i > (ids.nd or #ids) and {150, 235, 160} or {255, 255, 255})   -- red in the last 10 s; buffs green
                t:color(c[1], c[2], c[3]); t:alpha(255)
                t:stroke_color(0, 0, 0); t:stroke_width(2); t:stroke_alpha(230); t:show()
                t:pos(U.round(ix + isz + 1), U.round(iy + (isz - fs * 1.5) / 2))
            elseif t then t:hide() end
        else
            if p then p:hide() end
            if t then t:hide() end
        end
    end
    if n > 0 then return over and iy0 or iy + isz end          -- (their far edge from the bar)
end
function O.drop_fx_icons(pool)
    for _, p in ipairs(pool or {}) do p:destroy() end
    for _, t in pairs(pool and pool.t or {}) do t:destroy() end
end
function O.hide_fx_icons(pool)
    for _, p in ipairs(pool or {}) do p:hide() end
    for _, t in pairs(pool and pool.t or {}) do t:hide() end
end

-- HP bars over monsters' names: shown while a monster is taking damage (gone 6 seconds after the last hit, or
-- as soon as it's asleep), and always while it's at 25% or below. The nearest 12 at most.
O.mbar = {}
O.barw = {}
O.mlist, O.mlist_t = {}, -1e9
-- the game's own HP colour (the salmon of its HP gauge), turning redder as it gets low: unchanged down to
-- 60%, then blending smoothly to a deep red at 0
local MOB_HP_FULL, MOB_HP_LOW = {245, 160, 120}, {225, 35, 30}
local function mob_hp_color(p)
    local t = U.clamp((60 - p) / 60, 0, 1)
    t = t * t * (3 - 2 * t)
    return {math.floor(MOB_HP_FULL[1] + (MOB_HP_LOW[1] - MOB_HP_FULL[1]) * t),
            math.floor(MOB_HP_FULL[2] + (MOB_HP_LOW[2] - MOB_HP_FULL[2]) * t),
            math.floor(MOB_HP_FULL[3] + (MOB_HP_LOW[3] - MOB_HP_FULL[3]) * t)}
end
-- (1.92.35) Windower's list of everything nearby is slow to build (about 12 ms in a busy place), so it's asked for at most
-- once a second and shared; anything that needs fresh HP asks for that one monster by id
function O.mob_array(now)
    if not O.marr or now - (O.marr_t or -1e9) >= 1 then O.marr_t, O.marr = now, windower.ffxi.get_mob_array() or {} end
    return O.marr
end
O.mob_hp_color = mob_hp_color
-- claimed by you, your party or alliance, or doing something to one of you lately
function O.is_ours(mb, now)
    return now - (D.on_us[mb.id] or -1e9) < 30 or (mb.claim_id or 0) ~= 0 and (mb.claim_id == D.me_id or D.friendly(mb.claim_id) == 'party')
end
function O.casts_of() return st.over.casts or 'ours' end
function O.mob_list(now)
    local bars, jobs = st.over.mob_bars, st.over.jobs and st.over.jobs_all
    local tgt = O.own and O.own.target and O.own.target() or st.over.tinfo_bar ~= false and O.info_target() or nil      -- (1.95.1) your target, with its info on it
    local cast = O.casts_of()
    cast = (cast == 'ours' or cast == 'all') and cast or nil
    if not bars and not st.over.jobs and not tgt and not cast then return {} end
    if now - O.mlist_t < 0.25 then return O.mlist end
    O.mlist_t = now
    local list, seen = {}, {}
    local function asleep(id) local m = D.mobs[id]; return m and (m[2] or m[19]) and true or false end
    local function add(mb, why)
        if not mb or seen[mb.id] or not mb.valid_target or (mb.hpp or 0) <= 0 or not mb.index or mb.index == 0 then return end
        if (mb.distance or 0) > 50 * 50 then return end
        seen[mb.id] = true
        list[#list + 1] = {id = mb.id, index = mb.index, name = mb.name, hpp = mb.hpp, model_size = mb.model_size, d = mb.distance or 0,
            job = st.over.jobs and {D.job_of(mb.name)} or nil,
            tgt = why == 'tgt' or nil,
            cast = cast and (cast == 'all' or O.is_ours(mb, now)) or nil,
            nobar = why == 'cast' or why == 'job' or (why == 'fx' and st.over.fx_bars == false) or nil, last = why == 'job' or why == 'all'}
    end
    if tgt then add(tgt, 'tgt') end
    for id, t in pairs(D.mob_hit or {}) do
        local mb = windower.ffxi.get_mob_by_id(id)
        if not mb or (mb.hpp or 0) <= 0 or now - t > 120 then D.mob_hit[id] = nil
        elseif bars and ((now - t < 6 and not asleep(id)) or mb.hpp <= 25) then add(mb) end
    end
    -- any monster close by at 25% or below (yours or not)
    local arr = O.mob_array(now)
    for _, mb in pairs(arr) do
        if bars and mb.spawn_type == 16 and (mb.hpp or 0) > 0 and mb.hpp <= 40 and (mb.distance or 1e9) < 32 * 32 then
            local f = windower.ffxi.get_mob_by_id(mb.id)                   -- (1.92.35) the list can be a second old: fresh HP
            if f and f.spawn_type == 16 and (f.hpp or 0) > 0 and f.hpp <= 25 and (f.distance or 1e9) < 30 * 30 then add(f) end
        end
    end
    -- close by with a debuff worth showing (asleep, bound...): its icons only
    if bars and st.over.fx_icons ~= false then
        for id in pairs(D.mobs) do
            if not seen[id] and (O.fx_ids(id, true).nd or 0) > 0 then
                local mb = windower.ffxi.get_mob_by_id(id)
                if mb and mb.spawn_type == 16 and (mb.distance or 1e9) < 30 * 30 then add(mb, 'fx') end
            end
        end
    end
    -- yours (claimed by you, your party or alliance, or fighting one of you) and hurt: its bar stays up until it dies or is full again
    if bars and st.over.mob_ours then
        for _, mb in pairs(arr) do
            if mb.spawn_type == 16 and not seen[mb.id] and (mb.hpp or 0) > 0 and (mb.distance or 1e9) < 50 * 50
                and O.is_ours(mb, now) then
                local f = windower.ffxi.get_mob_by_id(mb.id)
                if f and (f.hpp or 0) > 0 and f.hpp < 100 then add(f, 'ours') end
            end
        end
    end
    -- (1.93) every monster close by: its bar before anything hits it
    if bars and (st.over.mob_all or D.demo) then
        for _, mb in pairs(arr) do
            if mb.spawn_type == 16 and not seen[mb.id] and (mb.distance or 1e9) < 40 * 40 then add(mb, 'all') end
        end
    end
    -- casting or readying something, with no bar of its own up: just that
    if cast then
        for id, a in pairs(D.acts) do
            local mb = not seen[id] and id >= 0x01000000 and (not a.done or now - (a.start or now) < 9) and windower.ffxi.get_mob_by_id(id)
            if mb and mb.spawn_type == 16 and (cast == 'all' or O.is_ours(mb, now)) then add(mb, 'cast') end
        end
    end
    -- close by with a job worth showing: just the job
    if jobs then
        for _, mb in pairs(arr) do
            if mb.spawn_type == 16 and not seen[mb.id] and (mb.distance or 1e9) < 30 * 30 and D.listed_job(mb.name) and D.job_of(mb.name) then add(mb, 'job') end      -- (1.94: not every monster's, that would cover the screen)
        end
    end
    table.sort(list, function(a, b) if a.tgt ~= b.tgt then return a.tgt == true end if a.last ~= b.last then return b.last end return a.d < b.d end)     -- ones with a bar first
    while #list > (jobs and 16 or 12) do table.remove(list) end
    for _, m in ipairs(list) do                             -- (1.93) the shared list can be a second old: fresh HP for the few shown
        if m.last then local f = windower.ffxi.get_mob_by_id(m.id); if f then m.hpp = f.hpp or m.hpp end end
    end
    O.mlist = list
    return list
end
-- where a monster's HP bar goes: at its name, worked out the same way as the + / - marks (its height while
-- idle, learned by name and look - the game's box grows a lot while it fights, the name doesn't), then
-- //libra overhead mobbar moves all of them up or down, in yalms (so it holds at any distance)
-- families whose name the game puts lower than the top of the model (bats' wings reach above it), so the
-- bar went over the name instead of under it
local MOB_NAME_ADJ = {{'bat', -0.2}, {'bats', -0.2}, {'bird', -0.15}, {'colibri', -0.15}}
-- (1.98) where the game really puts a monster's name: a point marked in its model's own file (the skeleton's third marked point,
-- straight over its feet, whatever it's doing). Its boxes are in the file too, so the height the game gives now says how big this
-- one is next to its model (a Cicatricose Raaz: 1.66 against 1.95, so its name is at 2.3 x 0.85). Only a few numbers are read, once per
-- model. nil when the file can't be read or doesn't look as expected: the bar then goes by the height learned, as before.
O.pts = {}
function O.name_point(model)
    local c = O.pts[model]
    if c ~= nil then return c or nil end
    O.pts[model] = false
    local ok, r = pcall(function()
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
        local f = path and io.open(path, 'rb')
        if not f then return nil end
        local at, d = 0, nil
        for _ = 1, 5000 do                               -- (one part after the other: its name, its kind and how long it is)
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
        local function num(o)                            -- a 4-byte number with decimals
            local a, b, c3, e = d:byte(o + 1, o + 4)
            if not e then return 0 / 0 end
            local x, m = e % 128 * 2 + math.floor(c3 / 128), (c3 % 128 * 65536 + b * 256 + a) / 8388608
            local v = x == 0 and 0 or (1 + m) * 2 ^ (x - 127)
            return e >= 128 and -v or v
        end
        local refs = 4 + 30 * u16(d, 2)
        local n = u16(d, refs)
        if n < 3 then return nil end
        local pt, box = refs + 4 + 26 * 2, refs + 4 + 26 * n
        if u16(d, pt) ~= 0 then return nil end           -- (kept on the root: straight over its feet)
        local r = {name = -num(pt + 2 + 16), idle = -num(box), fight = -num(box + 24)}      -- (down is + in the files)
        if not (r.idle > 0.2 and r.idle < 60) then return nil end
        -- some hide until they come for you: a yovra 32 yalms up in the sky (8 once it's down), a phuabo or an hpemde under the ground.
        -- Its box jumps from one height to the other, and only the lower one is ever its height where you fight it
        local up = r.fight > 0.2 and r.fight < 60 and r.fight or r.idle
        local low, high = math.min(r.idle, up), math.max(r.idle, up)
        r.hides = high > low * 1.6 and up or nil
        if math.abs(r.name) < 0.01 then                  -- (no point marked: phuabos, hpemdes)
            if not r.hides and high < low * 1.1 then return nil end
            r.name = low
        end
        if not (r.name > 0.2 and r.name < 40) then return nil end
        if r.name < low * 0.35 or r.name > r.idle * 3 and r.name > up * 3 then return nil end      -- (Bahamut: 3 of 14, not where his name shows)
        return r
    end)
    if ok and r then O.pts[model] = r end
    return O.pts[model] or nil
end
-- (Dec 27) how much taller its model's file makes it while it fights; nil: the same, or one that hides
function O.two_boxes(p) local by = p and not p.hides and p.fight > 0.2 and p.fight < 60 and p.fight / p.idle; return by and by > 1.04 and by or nil end
-- What was learned as its idle height can be its fighting one (Temenos Antica: 3.4, which is 0.85 of 4.0 and not 1.21 of 2.8: its name was
-- over a yalm too high). Seen by it not growing in a fight though its file says it does (Temenos Aern too)
O.box_odd = {}
function O.learned_fighting(key, p, idle)
    if not O.two_boxes(p) then return false end
    local grow, now = st.over.grow and st.over.grow[key], os.clock()
    local odd = grow ~= nil and grow < 1.04
    local q = O.box_odd[key]
    if not q then q = {odd, -1e9}; O.box_odd[key] = q elseif q[1] ~= odd then q[1], q[2] = odd, now end      -- (as a fight starts it hasn't grown yet: a moment's wait)
    return odd and now - q[2] > 1.5
end
-- the Agon Halo: only light, and its file has the name at the tip of the spike on top (5). With that broken there's nothing up there but its core, at 2.5
O.LOWER = {['agon halo'] = 0.8}
-- monsters made as players are, of a race and gear (Demisang, the beastmen's hirelings): one name can be an Elvaan here and a Tarutaru there,
-- so they go by their own race, and nothing is learned by name
O.made, O.made_s = {}, {}                                -- entity index -> its race, as the game last sent it; -> {id, how big for its race, since when, the size that held}
function O.made_race(index)
    if not index then return nil end
    local r = O.made[index]
    if not r and not O.model[index] then                 -- (just after a reload: as Windower has it)
        local m = windower.ffxi.get_mob_by_index(index)
        local l = m and type(m.models) == 'table' and m.models or {}
        if m and m.spawn_type == 16 and (tonumber(l[1]) or 256) < 256 then
            for i = 2, 9 do local v = (tonumber(l[i]) or 0) % 0x1000; if v > 0 and v < 0xFFF then r = m.race; break end end
        end
    end
    return r and O.RACE_AT[r] and r or nil
end
function O.made_up(index)
    local r = O.made_race(index)
    if not r then return nil end
    local at, m, now = O.RACE_AT[r], windower.ffxi.get_mob_by_index(index), os.clock()
    if not m or m.spawn_type ~= 16 then return nil end   -- (trusts and townspeople have their own rules)
    local z = O.made_s[index]
    if not z or z[1] ~= m.id then z = {m.id, nil, now, 1}; O.made_s[index] = z end
    local h = m.status == 0 and O.game_h(index)    -- (a stance or a cast makes them taller for a while: only as they stand, and once it has held)
    local v = h and h / at[2]
    if v and v > 0.7 and v < 5 then
        if not z[2] or math.abs(v - z[2]) > 0.03 then z[2], z[3] = v, now elseif now - z[3] > 1.2 then z[4] = v end
    else z[2] = nil end
    return at[1] * z[4]
end
function O.name_up(mb)                                   -- how high its name is, in yalms; nil: not known
    local key = mb.name and mb.name:lower()
    if not key or not mb.index or st.over.mob_h and st.over.mob_h[key] then return nil end     -- (one you set yourself wins)
    local made = O.made_up(mb.index)
    if made then return made, true end
    local model = O.model[mb.index]                      -- its model, as the game last sent it; just after a reload, as Windower has it
    if model and O.plain[mb.index] == false then return nil end
    if not model then
        local m = windower.ffxi.get_mob_by_index(mb.index)
        local l = m and type(m.models) == 'table' and m.models or {}
        model = tonumber(l[1])
        if model and model < 256 then                    -- (a small number can also be a face: somebody made of a race and gear, as a player is)
            for i = 2, 9 do local v = (tonumber(l[i]) or 0) % 0x1000; if v > 0 and v < 0xFFF then model = nil; break end end
        end
        if model and (model < 1 or model > 9000) then model = nil end
    end
    local p = model and O.name_point(model)
    if not p then return nil end
    local size = 1
    local idle = st.over.idle_h and st.over.idle_h[key]
    local function by(h)                                 -- learned (or seen) hidden or not: whichever makes it nearest its model's own size
        local a, b = h / p.idle, p.hides and h / p.hides
        return b and math.abs(math.log(b)) < math.abs(math.log(a)) and b or a
    end
    if idle and idle > 0 then size = O.learned_fighting(key, p, idle) and idle / p.fight or by(idle)
    elseif p.hides then
        local g = O.game_h(mb.index)
        if g and g > 0 then size = by(g) end
    else
        local g = O.game_h(mb.index)
        local m = windower.ffxi.get_mob_by_index(mb.index)
        local box = m and m.status == 1 and p.fight and p.fight > 0.2 and p.fight or p.idle
        if g then size = g / box end
    end
    if not (size > 0.25 and size < 6) then return nil end
    if math.abs(size - 1) < 0.02 then size = 1 end
    return p.name * size * (O.LOWER[key] or 1), p.hides
end
O.exact = {}                                             -- entity index -> how high its bar's point is, when that's its name's real place
-- the bar this far under that point (pixels at 1080): just clear of the name, which the game draws bigger the closer it is
-- (1.98.1: measured from an Ashen Tiger's at 3 to 19 yalms; a fixed gap touched its letters close by)
-- (1.99: a little more, clear of a g's tail too)
function O.name_s(depth) return U.clamp(12 / math.max(depth or 12, 1), 0.6, 3) end
function O.name_gap(depth) return 5.5 + 11.4 * O.name_s(depth) end
O.plain = {}                                             -- entity index -> false: made of gear, like a player: no file of its own
function O.mbar_up(mb)
    local h = O.name_up(mb)
    if h then h = h + (st.over.mbar_up or 0); O.exact[mb.index] = h; return h end
    if mb.index then O.exact[mb.index] = nil end
    local adj = 0
    local n = (mb.name or ''):lower()
    for _, f in ipairs(MOB_NAME_ADJ) do if n:find(f[1], 1, true) then adj = f[2]; break end end
    return O.mob_up({index = mb.index, name = mb.name, size = mb.model_size}) - 0.3 + adj + (st.over.mbar_up or 0)
end
-- (1.93) what stands inside a monster's bar: how tall that makes it, and how wide the level's part is.
-- o: the bar's pieces (lvbg, lv, pct); returns the letters' size, the bar's height, the level part's width
O.LV = require('moblevel')
function O.level_text(m, now)
    if not O.lv_z or now - O.lv_z.t > 1 then
        local z = res.zones[windower.ffxi.get_info().zone]
        local p = windower.ffxi.get_player()
        O.lv_z = {t = now, z = z and (z.en or z.english) or '', lv = p and p.main_job_level or 1}
    end
    return O.LV.of(m.name, m.index, O.lv_z.z, O.lv_z.lv)
end
-- (1.94) the line above the target's name: "Lv 80-89 EP    WAR    (1A3)". nil: nothing to say (or both switched off)
-- (1.95) over: the short one, right on the monster: "Lv 80-89  WAR  (1A3)", whatever is switched on for the target bar
-- (1.99) parts: the level, and the job with the ID, apart (for beside the name)
function D.info_line(t, over, parts)
    if not over and not st.tlevel and not st.tid and not (parts and st.jobs) then return nil end
    local mob = t.spawn_type == 16
    if not mob and not (not over and t.id and t.id >= 0x01000000 and t.index) then return nil end       -- a monster, or an NPC (only its ID)
    local function put(c, s) return ('\\cs(%d,%d,%d)%s\\cr'):format(c[1], c[2], c[3], s) end
    local l = {}
    local only = over and O.tinfo_says() or 'lji'         -- (on the monster: any of the three)
    if (over or st.tlevel) and mob and only:find('l') then
        local s, c
        if D.demo or t.id < 0 then s, c = 'EP 78-80', O.LV.COL.EP else s, c = O.level_text(t, os.clock()) end
        local how, lv = (s or ''):match('^(%S+) ([%d%-]+)$')
        if how then l[#l + 1] = put(c, 'Lv ' .. lv .. (over and '' or ' ' .. how)) else l[#l + 1] = put(c or {150, 150, 155}, s or 'Lv ?') end
    end
    local lvl = parts and table.remove(l) or nil
    if (over or st.jobs) and mob and only:find('j') then
        local j, nm = D.job_of(t.name, D.demo or t.id < 0)
        if not j and over then j, nm = D.known_job(t.name) end
        if j then l[#l + 1] = put(nm and NM_COL or JOB_COL, j) end
    end
    if (over or st.tid) and t.index and only:find('i') then l[#l + 1] = put({200, 200, 205}, ('(%03X)'):format(t.index)) end
    if parts then return lvl, #l > 0 and table.concat(l, '  ') or nil end
    return #l > 0 and table.concat(l, over and '  ' or '    ') or nil
end
-- (1.95) your target's level, job and ID right on it, just under its HP bar (off to start: over.tinfo). Its own small text, so
-- it shows whether or not the monster has an HP bar over it
O.SAYS = {{'lji', 'Level, Job And ID'}, {'l', 'Only The Level'}, {'i', 'Only The ID'}, {'j', 'Only The Job'}, {'lj', 'Level And Job'}, {'li', 'Level And ID'}, {'ji', 'Job And ID'}}
function O.tinfo_says() local v = st.over.tinfo_what; for _, q in ipairs(O.SAYS) do if q[1] == v then return v end end return 'lji' end
function O.info_target()
    local t = st.over.tinfo and windower.ffxi.get_mob_by_target('t')
    if t and t.valid_target and t.spawn_type == 16 and (t.hpp or 0) > 0 and (t.index or 0) > 0 and (t.distance or 1e9) < 50 * 50 then return t end
end
function O.draw_target_info(now)
    local t, I = O.info_target(), O.tinfo
    O.tinfo_id = t and t.id or nil                       -- (its HP bar then leaves out the level and job it would say twice)
    local ok, sx, sy, depth, vw, vh
    if t then ok, sx, sy, depth, vw, vh = pcall(O.eyes.get, t.index) end
    if not (ok and sx and vw and vw > 0) then if I then I.o:hide(); I.geo = nil end if not t and O.tdrag and not O.tdrag.bar then O.tinfo_drop() end return end
    local pl = O.own and O.own.plate and O.own.plate(t.id) or nil
    local sc = pl and t.id or nil
    if I and I.sc ~= sc then I.o:destroy(); I = nil end
    if not I then D.scene.on = sc; I = {o = label(false, true), sc = sc}; D.scene.on = nil; O.tinfo = I end
    -- 'pct': beside the HP %, as part of the bar's own row of numbers (O.draw_mob_bars), when there is one outside the bar
    if st.over.tinfo_on == 'pct' and O.mbar[t.id] and now - (O.mbar[t.id].info_t or -1e9) < 0.3 then I.o:hide(); I.geo, I.push = nil, nil; return end
    if I.id ~= t.id or now - (I.t or -1e9) > 0.25 then I.id, I.t, I.txt = t.id, now, D.info_line(t, true) or '' end
    local xres, yres = screen()
    local near = pl and pl.small or U.clamp(12 / math.max(depth or 12, 1), 0.6, 1.15)
    local fs = math.max(7, U.round(9 * st.over.scale * (math.floor(near * 4 + 0.5) / 4)))       -- in steps, so the size holds steady
    local o = I.o
    o:font(st.font); o:size(fs); o:color(225, 225, 230); o:stroke_color(0, 0, 0); o:stroke_width(2); o:text(I.txt); o:show()
    local w, known = width_of(o, fs, true)
    o:alpha(known and 255 or 0); o:stroke_alpha(known and 230 or 0)
    -- (1.97) kept in one of three places, by where it was dropped, so it holds as the camera zooms and turns, like the HP bars:
    --   'bar':  just under its HP bar (or beside it): pixels from the bar's bottom edge, the same gap at any zoom
    --   'name': above its name, which the game puts higher over the bar the closer the camera is: part yalms, part pixels
    --   'body': on its body: yalms down from its name, and sideways on the body itself (forward, left), so it stays on that
    --           part when the camera or the monster turns
    local K, ov = yres / 1080, st.over
    O.cam_dist()
    local ppy = (O.cam_lens or 1.5) * yres / 2 / math.max(depth or 12, 0.5)      -- pixels a yalm takes there: the camera's lens and how far it is
    local cx, cy, k = sx * xres / vw, sy * yres / vh, st.over.scale * near
    local u = O.mbar[t.id]
    local real = O.exact[t.index]
    local first = real and U.round(O.name_gap(depth) * K) or U.round(2 * k)
    local top_, bot = u and u.dyt or first - 1, u and u.dyb or first + math.max(3, U.round(6 * k)) + 1
    if pl and not (u and u.sc) then top_, bot = U.round(pl.top - cy), U.round(pl.bottom - cy) end
    local rh = fs * 1.75
    local up, bx = u and not pl and u.up, cx + (u and not pl and u.dxb or 0)   -- (1.99) the bar was dragged: the info goes with it (over it, when it's over the name)
    local slot, over = up and U.round(cy + top_ - rh) or U.round(cy) + bot + 1, real and cy - 6 * K - rh or cy + 4 * K - 0.27 * ppy - 9 * K - rh
    if up then over = slot end
    local dr = O.tdrag
    if dr and dr.bar then dr = nil end
    if dr and dr.id ~= t.id then O.tinfo_drop(); dr = nil end          -- (another target meanwhile: it stays where it got to)
    if dr and dr.moved and known then                    -- held: it stays on the cursor, however the monster moves
        local l, y = dr.x - dr.gx - cx, dr.y - dr.gy
        local v = l + w / 2
        if math.abs(v) < 7 * K then v = 0 end             -- (near the middle: right in the middle)
        local r3 = function(n) return math.floor(n * 1000 + 0.5) / 1000 end
        ov.tinfo_side = 'mid'
        if y > math.max(slot, cy + bot) + 14 * K then
            ov.tinfo_on = 'body'
            ov.tinfo_by = r3(U.clamp((y + rh / 2 - cy) / ppy, -12, 12))
            local a, b = O.tinfo_body(t.index, U.clamp(v / ppy, -8, 8))
            ov.tinfo_bf, ov.tinfo_bl = r3(a), r3(b)
        else
            ov.tinfo_on = not up and y + rh / 2 < cy + top_ and 'name' or 'bar'
            if ov.tinfo_on == 'bar' then l = dr.x - dr.gx - bx; v = l + w / 2; if math.abs(v) < 7 * K then v = 0 end end
            if l > 10 * K then v, ov.tinfo_side = l, 'right' elseif l + w < -10 * K then v, ov.tinfo_side = l + w, 'left' end
            ov.tinfo_x = r3(v / near / K)
            ov.tinfo_y = r3(((ov.tinfo_on == 'name' and over or slot) - y) / K)
        end
    end
    local x, y, on, side = cx, slot, ov.tinfo_on, ov.tinfo_side
    if on == 'body' then
        x = cx + O.tinfo_across(t.index, ov.tinfo_bf or 0, ov.tinfo_bl or 0) * ppy - w / 2
        y = cy + (ov.tinfo_by or 0) * ppy - rh / 2
        if math.abs(x + w / 2 - cx) < w / 2 + 36 * k and not up then y = math.max(y, slot) end       -- (far away: never up over its own HP bar)
    else
        x = (on == 'name' and cx or bx) + (ov.tinfo_x or 0) * near * K
        if side == 'left' then x = x - w elseif side ~= 'right' then x = x - w / 2 end
        y = (on == 'name' and over or slot) - (ov.tinfo_y or 0) * K
    end
    x, y = U.round(x), U.round(y)
    o:pos(x, y)
    I.geo, I.seen = known and {x = x - 4, y = y - 2, w = w + 8, h = rh + 4} or nil, now
    -- in the way of the debuff icons under its HP bar: they go under it
    local near_x = on ~= 'name' and x < bx + 36 * k and x + w > bx - 36 * k
    if up then I.push = near_x and y + rh / 2 < cy + top_ and y > slot - 20 * K and U.round(cy + top_ - y) or nil
    else I.push = near_x and y + rh / 2 > cy + bot and y < slot + 20 * K and U.round(y + rh - 2 * K - (cy + bot)) or nil end
end
-- yalms to the screen's right, as a move on the monster's body (forward, left), and back
function O.tinfo_body(index, yalms)
    if yalms == 0 then return 0, 0 end
    local rx, ry = O.cam_right()
    local fx, fy, lx, ly = O.body_dirs(index)
    if not rx or not fx then return 0, 0 end
    return yalms * (rx * fx + ry * fy), yalms * (rx * lx + ry * ly)
end
function O.tinfo_across(index, f, l)
    if f == 0 and l == 0 then return 0 end
    local rx, ry = O.cam_right()
    local fx, fy, lx, ly = O.body_dirs(index)
    if not rx or not fx then return 0 end
    return (f * fx + l * lx) * rx + (f * fy + l * ly) * ry
end
O.MBAR_OVER = -30                                        -- (1.99) just above the name
function O.mbar_put(v) st.over.mbar_dx, st.over.mbar_dy, st.over.mbar_up = 0, v == 'over' and O.MBAR_OVER or 0, 0; O.last_watch = -1e9 end
function O.mbar_place()
    local o = st.over
    if (o.mbar_dx or 0) == 0 and (o.mbar_dy or 0) == 0 then return 'under' end
    return (o.mbar_dx or 0) == 0 and o.mbar_dy == O.MBAR_OVER and 'over' or 'moved'
end
function O.tinfo_place(on)                               -- one of the three, as it comes
    local ov = st.over
    ov.tinfo_on, ov.tinfo_x, ov.tinfo_y, ov.tinfo_side = on, 0, 0, 'mid'
    ov.tinfo_by, ov.tinfo_bf, ov.tinfo_bl = 0.8, 0, 0
end
function O.tinfo_nudge(dx, dy)                           -- a little right / up (negative: left / down)
    local ov = st.over
    if ov.tinfo_on == 'body' then
        local t = O.info_target()
        local a, b = 0, 0
        if t then a, b = O.tinfo_body(t.index, dx * 0.025) end
        ov.tinfo_by, ov.tinfo_bf, ov.tinfo_bl = U.clamp((ov.tinfo_by or 0) - dy * 0.025, -12, 12), (ov.tinfo_bf or 0) + a, (ov.tinfo_bl or 0) + b
    else ov.tinfo_x, ov.tinfo_y = U.clamp((ov.tinfo_x or 0) + dx, -1500, 1500), U.clamp((ov.tinfo_y or 0) + dy, -1500, 1500) end
end
-- dragging it, any time: the words themselves are the handle (a click anywhere else on the monster is the game's)
function O.tinfo_at(x, y)
    local I = O.tinfo
    local g = I and I.geo
    return g and st.show_over and os.clock() - (I.seen or -1e9) < 0.5          -- (1.96.1: also while Libra's boxes are locked)
        and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h or false
end
-- (1.99) your target's HP bar on the monster: a handle too. Anyone else's: the click is the game's
function O.mbar_at(x, y)
    if not st.show_over or not next(O.mbar) then return nil end
    local t = windower.ffxi.get_mob_by_target('t')
    local g = t and O.mbar[t.id] and O.mbar[t.id].geo
    if g and os.clock() - g.t < 0.5 and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h then return t.id, g end
end
function O.over_at(x, y) return O.mbar_at(x, y) ~= nil or O.tinfo_at(x, y) end
function O.tinfo_drop()
    local d = O.tdrag
    O.tdrag = nil
    if d and d.moved then S.save(); G.snd(); if W.open then W.dirty = true end end
end
function O.tinfo_mouse(t, x, y)
    local d = O.tdrag
    if not d then
        local id, bg = O.mbar_at(x, y)
        if id then O.tdrag = {bar = true, id = id, x0 = x, y0 = y, x = x, y = y, gx = x - bg.x - 3, gy = y - bg.y - 3, t = os.clock()}; return true end
        local g = O.tinfo.geo
        O.tdrag = {id = O.tinfo.id, x0 = x, y0 = y, x = x, y = y, gx = x - g.x - 4, gy = y - g.y - 2, t = os.clock()}
        return true
    end
    if (t ~= 0 and t ~= 2 and t ~= 10) or os.clock() - d.t > 20 then O.tinfo_drop(); return t == 0 end     -- any other click, or a lost let-go: over
    if t == 0 then
        d.x, d.y = x, y
        if math.abs(x - d.x0) > 3 or math.abs(y - d.y0) > 3 then d.moved = true end
    elseif t == 2 then O.tinfo_drop() end
    return true
end
-- your target's bar: where its HP % and distance go (nil: not your target)
function O.tb_place(mine)
    if not mine then return nil end
    local o = st.over
    local p, d = o.tb_pct_at or o.tb_pct == false and 'off' or 'mid', o.tb_dist_at or o.tb_dist == false and 'off' or 'left'
    if d == 'before' then return p, (p == 'mid' or p == 'off') and 'left' or p, true end      -- (at the left of the HP %)
    return p, d
end
-- the parts of the On Target page about that bar (overname.lua draws the page). For its places: where a number can go
function O.step(v, d)                                    -- up or down to the next round one: 105 goes down to 100, not 95
    local s = math.abs(d)
    return d > 0 and (math.floor(v / s + 1e-6) + 1) * s or (math.ceil(v / s - 1e-6) - 1) * s
end
function O.bar_parts()
    local o = st.over
    local function num(k, d, lo, hi) return function() o[k] = U.clamp(O.step(tonumber(o[k]) or 100, d), lo, hi) end end
    local function pc(k) return (o[k] or 100) .. '%' end
    local pat, dat, bef = O.tb_place(true)
    if bef then dat = 'before' end
    local places = {{'left', 'Left Of The Bar'}, {'right', 'Right Of The Bar'}, {'under', 'Under The Bar', 'The level, job and ID go under it'}, {'over', 'Above Its Name'}, {'off', 'Nowhere'}}
    local inside = {{'mid', 'In The Bar'}}
    for _, q in ipairs(places) do inside[#inside + 1] = q end
    local near = {{'before', 'Left Of The HP %', 'Wherever that is: under the bar, beside it, above the name. With the HP % in the bar: left of the bar'}}
    for _, q in ipairs(places) do near[#near + 1] = q end
    local cols = {{'hp', 'By Its HP', 'As it goes down'}, {'name', 'As Its Name', 'Yours, claimed, free ...'}}
    for _, c in ipairs({'white', 'red', 'orange', 'gold', 'green', 'teal', 'blue', 'purple', 'pink'}) do cols[#cols + 1] = {c, c:sub(1, 1):upper() .. c:sub(2)} end
    return {
        {'d', 'HP %', inside, pat, function(v) o.tb_pct_at = v end, 'Two in the same place stand side by side'},
        {'d', 'HP % Fades', {{0, 'Never'}, {2, 'After 2 Seconds'}, {3, 'After 3 Seconds'}, {5, 'After 5 Seconds'}, {10, 'After 10 Seconds'}, {20, 'After 20 Seconds'}}, tonumber(o.tb_fade) or 0,
            function(v) o.tb_fade = v end, 'When nothing damages it for that long. The next hit brings it back'},
        {'d', 'Distance', near, dat, function(v) o.tb_dist_at = v end, 'Green: melee range. White: casting range. Red: too far'},
        {'n', 'Size Of Those Numbers', pc('tb_num'), num('tb_num', -10, 60, 250), num('tb_num', 10, 60, 250)},
        {'d', 'HP Bar Empties', {{'mid', 'Toward The Middle', 'From both ends'}, {'right', 'From The Right', 'As usual'}}, o.tb_from or 'mid', function(v) o.tb_from = v end, 'The Crystal, Cells and Ring looks always empty their own way'},
        {'d', 'HP Bar Color', cols, o.tb_col or 'hp', function(v) o.tb_col = v end, 'Only your target\'s'},
        {'n', 'HP Bar Length', pc('tb_w'), num('tb_w', -10, 50, 250), num('tb_w', 10, 50, 250)},
        {'n', 'HP Bar Thickness', pc('tb_h'), num('tb_h', -10, 50, 300), num('tb_h', 10, 50, 300)},
    }, {
        {'s', o, 'tinfo', 'Level, Job And ID', 'Under its HP bar in the world: Lv 78-80  WAR  (1A3). Drag it where you want it. Uses the helper in libs (turns Over Heads on)', nil, function(v)
            if v and not st.show_over then st.show_over = true; O.start() end
            O.last_watch = -1e9 end},
        {'s', o, 'tinfo_bar', 'Its HP Bar Stays Up', 'With the line above: your target\'s HP bar on the monster shows all the time, not only while it\'s hurt', true},
        {'d', 'What It Says', O.SAYS, O.tinfo_says(), function(v) o.tinfo_what = v; if O.tinfo then O.tinfo.t = nil end for _, u in pairs(O.mbar) do u.say = nil end end, 'All three, or just the one you want'},
        {'d', 'Level And ID Go', {{'bar', 'Under Its HP Bar'}, {'name', 'Above Its Name'}, {'body', 'On Its Body'}, {'pct', 'Next To The HP %', 'When the HP % is under the bar, beside it or above the name. With the HP % in the bar, it goes under the bar'}}, o.tinfo_on or 'bar', function(v) O.tinfo_place(v) end, 'Or drag the words themselves, any time: they keep that spot on every target as the camera zooms and turns'},
        {'b', 'As It Was', 'Put It All Back', function() for _, k in ipairs({'tb_num', 'tb_w', 'tb_h'}) do o[k] = 100 end o.tb_pct_at, o.tb_dist_at, o.tb_from, o.tb_col, o.tb_fade, o.tb_pct, o.tb_dist = 'mid', 'left', 'mid', 'hp', 0, nil, nil; S.save() end, 'Everything on the left, as it came'},
    }, {
        {'d', 'Show Them', {{'ours', 'On All We\'re Fighting', 'Any claimed by you or your party, or fighting one of you'}, {'target', 'On Your Target'}, {'all', 'On Every Monster'}, {'off', 'Off'}}, O.casts_of(), function(v) o.casts = v end, 'The spell it\'s casting or the move it\'s readying, on the monster itself'},
        {'d', 'They Go', {{'under', 'Under Everything', 'Under its HP bar, numbers and icons, so nothing moves out of the way'}, {'name', 'Above Its Name'}}, o.casts_on or 'under', function(v) o.casts_on = v end},
        {'s', o, 'cast_bar', 'Casting Bar', 'Fills over the time it should take. A guess at first; the real time once Libra has seen that monster do it', true},
        {'s', o, 'cast_who', 'Who It\'s On', 'Firaga III > Adventurer', true},
        {'d', 'What It Did Stays', {{0, 'Not Shown'}, {2, '2 Seconds'}, {3, '3 Seconds'}, {5, '5 Seconds'}, {8, '8 Seconds'}}, tonumber(o.cast_stay) or 3, function(v) o.cast_stay = v end, 'Once it\'s done: the damage, or what it gave, under its name'},
        {'n', 'Their Size', pc('cast_size'), num('cast_size', -10, 60, 250), num('cast_size', 10, 60, 250)},
    }
end
O.TB_COLORS = {white = {235, 238, 245}, red = {235, 70, 60}, orange = {250, 145, 55}, gold = {255, 210, 85}, green = {100, 220, 110}, teal = {70, 215, 200}, blue = {90, 150, 255}, purple = {180, 110, 250}, pink = {255, 130, 200}}
function O.tb_color(m)
    local c = st.over.tb_col or 'hp'
    if c == 'name' then
        local t = windower.ffxi.get_mob_by_target('t')
        if t then return CLAIM[claim_of(t)].fill end
    end
    return O.TB_COLORS[c] or mob_hp_color(m.hpp)
end
function O.target_far()
    local t = windower.ffxi.get_mob_by_target('t')
    return t and t.distance and math.sqrt(t.distance) or nil
end
function O.bar_words(o, k, sz, txt, c, pct, snug)
    local h = math.max(3, U.round(6 * k))
    if not txt and not pct then return 0, h, 0 end
    local fs = math.max(7, U.round(7.5 * sz))
    h = math.max(U.round(fs * 1.55), U.round(11 * k))
    if snug then                                       -- (your target's: the number fits the bar instead of making it nearly twice as tall)
        fs = math.max(7, U.round(4.6 * (math.floor(k * 4 + 0.5) / 4) * snug))
        h = math.max(U.round(6 * k), U.round(fs * 1.45))
    end
    if not txt then return fs, h, 0 end
    local t = o.lv
    t:font(st.font); t:size(fs); t:color(c[1], c[2], c[3]); t:stroke_color(0, 0, 0); t:stroke_width(1); t:stroke_alpha(230); t:text(txt)
    return fs, h, U.round(width_of(t, fs, true) + 8 * k)
end
-- the room between the level and the bar: for the styles with something at the bar's ends
function O.lead_gap(style, h, k)
    local e = math.max(1, U.round(k))
    return style == 'gold' and U.round((h + 6 * e) * 0.75 + 2 * e) or style == 'ring' and U.round(6 * k) or style == 'crystal' and U.round(2 * k) or 0
end
function O.bar_words_at(o, u, x, y, w, h, fs, lead, pct, edge, style, k)
    u.lead = lead
    local gap = lead > 0 and O.lead_gap(style, h, k) or 0
    if lead > 0 then
        lead, x = lead - gap, x - gap
        if style == 'divider' then o.lvbg:hide(); o.lvedge:hide()
        else box_at(o.lvedge, x - lead - 1, y - 1, lead, h + 2, edge, 230); box_at(o.lvbg, x - lead, y, lead - 1, h, {16, 18, 28}, 235) end
        o.lv:pos(U.round(x - lead / 2 - width_of(o.lv, fs, true) / 2), U.round(y + h / 2 - fs * 0.84)); o.lv:show()
    else o.lvbg:hide(); o.lvedge:hide(); o.lv:hide() end
    x = x + gap
    if pct then
        local t = o.pct
        local a = u.pa or 255                            -- (your target's can fade)
        t:font(st.font); t:size(fs); t:color(255, 255, 255); t:alpha(a); t:stroke_color(0, 0, 0); t:stroke_width(1); t:stroke_alpha(math.floor(a * 0.9)); t:text(pct .. '%')
        t:pos(U.round(x + w / 2 - width_of(t, fs, true) / 2), U.round(y + h / 2 - fs * 0.84)); t:show()
    else o.pct:hide() end
end
-- how much of your target's HP % shows: all of it, or fading once nothing has hurt it for a while. Back in full with the next hit
-- (also one too small to move the %), and when it becomes your target
function O.pct_shows(u, id, now)
    local wait = tonumber(st.over.tb_fade) or 0
    if not u.mine_t then u.mine_t = now end
    if wait <= 0 then return 255 end
    local t = math.max(u.mine_t, u.hurt_t or 0)
    for _, h in ipairs(D.hits[id] or {}) do if not h.heal and (h.n or 0) > 0 and h.t > t then t = h.t end end
    local gone = U.clamp(now - t - wait, 0, 1)
    if gone > 0 and gone < 1 then G.popping = true end
    return math.floor(255 * (1 - gone) + 0.5)
end
-- what it's casting or readying, on the monster itself: the name (and who it's on), and a bar that fills over the time it should take.
-- The time is a guess until that monster has been seen doing it: the spell's own, or the move's usual one; then the middle of its real ones
function O.cast_row(u, m, mine, now, cx, foot, top, k, near, pl, made)          -- made: the settings' example gives its own
    local o, ov = u.o, st.over
    local a = (m.cast or O.casts_of() ~= 'off' and (mine or made ~= nil)) and (D.demo and mine and D.demo_act(now) or D.acts[m.id]) or nil
    if made ~= nil then a = made or nil end
    if not a and u.cres and made == nil and (m.cast or mine) and O.casts_of() ~= 'off' then a = u.cres end        -- (Libra's done with it, but its result is still up)
    if not a or not a.done then u.cres = nil end
    local est = a and (a.cast or a.est) or nil
    if est and est <= 0 then est = nil end
    local age, al = a and now - (a.start or now) or 0, 1
    if a and not a.done then
        if age > (est and est * 1.5 + 4 or 8) then a = nil else u.cseen = now end       -- (stopped without the game saying so)
    elseif a then
        local r = a.result
        u.cres = not a.fail and (tonumber(ov.cast_stay) or 3) > 0 and r and (r.s and r.s ~= '' or r.icon) and a or nil
        local stays = a.fail and 2 or u.cres and (tonumber(ov.cast_stay) or 3) or 0.6                -- it came off, or was stopped: a moment more, going
        local seen = u.cseen and a.start - u.cseen <= 0.6 or u.cres and (a.cat == 4 or a.cat == 11)
        local going = u.cres and 0.5 or stays / 2
        if not seen or age > stays then a, u.cres = nil, nil else al = 1 - math.max(0, age - (stays - going)) / going end
    end
    if not a then
        for _, n in ipairs({'ctxt', 'csec', 'cedge', 'cempty', 'cfill', 'cicon', 'cres', 'ctail', 'cricon'}) do if o[n] then o[n]:hide() end end
        return
    end
    if not o.ctxt then
        o.cedge, o.cempty, o.cfill = rect(), rect(), rect()
        o.ctxt, o.csec, o.cicon = label(false, true), label(false, true), picture()
        o.cres, o.ctail, o.cricon = label(false, true), label(false, true), picture()
    end
    G.popping = true
    local z = (ov.cast_size or 100) / 100
    local kk = math.min(k, pl and pl.small * 1.6 or k)
    local step = math.floor((pl and pl.small or near) * 4 + 0.5) / 4
    local fs = math.max(7, U.round(9.5 * ov.scale * step * z))
    local c = a.fail and {170, 170, 178} or a.heal and {120, 235, 130} or ELEMENT[a.el] or {255, 215, 120}
    local on = ov.cast_who ~= false and not a.fail and a.target and D.anon(a.target, a.tid) or nil
    local t = o.ctxt
    t:font(st.font); t:size(fs); t:color(c[1], c[2], c[3]); t:stroke_color(0, 0, 0); t:stroke_width(2)
    t:text(('\\cs(%d,%d,%d)%s\\cr'):format(c[1], c[2], c[3], a.text) .. (a.fail and ('\\cs(255,125,110) ' .. (a.why or 'Interrupted') .. '!\\cr') or '') .. (on and ('\\cs(235,235,240) > ' .. on .. '\\cr') or ''))
    local tw, known = width_of(t, fs, true)
    t:alpha(known and math.floor(255 * al) or 0); t:stroke_alpha(known and math.floor(230 * al) or 0)
    local res = u.cres == a and a.done and a.result or nil          -- what it did, where the bar was
    local bars = ov.cast_bar ~= false and est and not res and (not a.fail or a.got)
    local rowh, bh = U.round(fs * 1.7), math.max(3, U.round(4 * kk * z))
    local all = rowh + (bars and bh + U.round(3 * kk) or res and U.round(fs * 1.9) or 0)
    local y
    if ov.casts_on == 'name' then
        local _, dat = O.tb_place(mine)
        local pat = O.tb_place(mine)
        y = top - all - 2 * kk
        if mine and (pat == 'over' or dat == 'over') then y = y - U.round(6 * step * (ov.tb_num or 100) / 100 * 2.6) end
        if mine and ov.tinfo and ov.tinfo_on == 'name' then y = y - U.round(9 * ov.scale * step * 1.75) end
    elseif u.up then y = foot - all - 2 * kk
    else y = foot + 2 * kk end
    y = U.round(y)
    -- stopped: the icon of what did it, in front
    local path = a.fail and a.why_id and R.icon(a.why_id, true)
    local is = path and U.round(fs * 1.5) or 0
    if path then o.cicon:pos(U.round(cx - (tw + is + 3) / 2), U.round(y + (fs * 1.6 - is) / 2)); o.cicon:size(is, is); G.tex(o.cicon, path, math.floor(255 * al)); is = is + 3 else o.cicon:hide() end
    t:pos(U.round(cx - (tw + is) / 2 + is), y); t:show()
    if res then
        local big = math.max(7, U.round(fs * 1.12))
        local function words(l, s)
            if not s or s == '' then l:hide(); return 0 end
            l:font(st.font); l:size(big); l:color(225, 225, 230); l:stroke_color(0, 0, 0); l:stroke_width(2); l:text(s)
            local w, ok = width_of(l, big, true)
            l:alpha(ok and math.floor(255 * al) or 0); l:stroke_alpha(ok and math.floor(230 * al) or 0)
            return w
        end
        local ip = res.icon and (res.icon == 'item' and IMG .. 'elements/item.png' or R.icon(res.icon, res.bad)) or nil
        local iz = ip and U.round(big * 1.6) or 0
        local w1, w2 = words(o.cres, res.s), words(o.ctail, res.icon and res.tail or nil)
        local g1, g2 = w1 > 0 and iz > 0 and 3 or 0, w2 > 0 and 3 or 0
        local x, ry = U.round(cx - (w1 + g1 + iz + g2 + w2) / 2), y + rowh
        if w1 > 0 then o.cres:pos(x, ry); o.cres:show() end
        if ip then o.cricon:pos(U.round(x + w1 + g1), U.round(ry + (big * 1.65 - iz) / 2)); o.cricon:size(iz, iz); G.tex(o.cricon, ip, math.floor(255 * al)) else o.cricon:hide() end
        if w2 > 0 then o.ctail:pos(U.round(x + w1 + g1 + iz + g2), ry); o.ctail:show() end
    else o.cres:hide(); o.ctail:hide(); o.cricon:hide() end
    if bars then
        local w = U.round(math.max(70 * kk, math.min(tw, 110 * kk)) * z)
        local x, by = U.round(cx - w / 2), y + rowh
        local part = a.fail and a.got or a.done and 1 or U.clamp(age / est, 0, 1)         -- (stopped: it stays where it got to)
        box_at(o.cedge, x - 1, by - 1, w + 2, bh + 2, st.border or {20, 20, 25}, math.floor(230 * al)); box_at(o.cempty, x, by, w, bh, {25, 25, 30}, math.floor(210 * al))
        local f = U.round(w * part)
        if f > 0 then box_at(o.cfill, x, by, f, bh, c, math.floor(255 * al)) else o.cfill:hide() end
        local left = est - age
        if not a.done and left > 0.05 then                 -- about how long is left
            local s, sz = o.csec, math.max(7, U.round(7 * ov.scale * step * z))
            s:font(st.font); s:size(sz); s:color(235, 235, 240); s:alpha(255); s:stroke_color(0, 0, 0); s:stroke_width(2); s:stroke_alpha(230); s:text(('%.1f'):format(left))
            s:pos(U.round(x + w + 4 * kk), U.round(by + bh / 2 - sz * 0.84)); s:show()
        else o.csec:hide() end
    else for _, n in ipairs({'csec', 'cedge', 'cempty', 'cfill'}) do o[n]:hide() end end
end
function O.draw_mob_bars(now)
    local e = O.eyes
    local xres, yres = screen()
    local seen = {}
    local ow = O.own and O.own.plate
    D.scene.on = nil
    if (st.over.mob_bars or st.over.jobs or st.over.tinfo or ow or O.casts_of() == 'ours' or O.casts_of() == 'all') and e then
        for _, m in ipairs(O.mob_list(now)) do
            local ok, sx, sy, depth, vw, vh = pcall(e.get, m.index)
            if ok and sx and vw and vw > 0 and ((ow and ow(m.id)) or not O.far_off(m)) then
                local pl = ow and ow(m.id) or nil         -- (your own overname.lua draws this one's name; its bar and all go there, in the scene)
                D.scene.on = pl and m.id or nil
                local u = O.mbar[m.id]
                if u and u.sc ~= D.scene.on then O.mbar_gone(u); O.mbar[m.id] = nil; u = nil end
                if not u then
                    local hw = D.hp_was and D.hp_was[m.id]
                    local was = hw and now - hw.t < 2 and hw.hpp > m.hpp and hw.hpp or m.hpp
                    u = {o = {lvedge = rect(), lvbg = rect(), lv = label(false, true), pct = label(false, true), dist = label(false, true), pct2 = label(false, true), info = label(false, true), edge = rect(), empty = rect(), chunk = rect(), fill = rect(), drop = rect(), drop2 = rect(), rise = rect(), num = label(false, true), job = label(false, true)},
                        lag = was, last = was, t = now, ic = {}, sc = D.scene.on}
                    O.mbar[m.id] = u
                end
                u.ic = u.ic or {}
                seen[m.id] = true
                local o = u.o
                if pl and not m.pl then m.pl, m.nb0, m.nobar = true, m.nobar, nil elseif m.pl and not pl then m.pl, m.nobar = nil, m.nb0 end
                -- the lost piece hangs on in white a moment, then drains; a big piece breaks off and falls
                if m.hpp < u.last then
                    u.hurt_t = now
                    u.hold = now + 0.4; u.drop = {from = m.hpp, to = u.last, t0 = now}
                    u.num = {t0 = now, heal = false, at = (m.hpp + u.last) / 2, pct = u.last - m.hpp}
                elseif not D.demo and D.spell_hit[m.id] then D.spell_hit_check(u, m.id, m.hpp, now)       -- (1.92.3)
                elseif m.hpp > u.last then
                    u.rise = {from = u.last, to = m.hpp, t0 = now}
                    u.num = {t0 = now, heal = true, at = (m.hpp + u.last) / 2, pct = m.hpp - u.last}
                end
                if m.hpp > u.lag then u.lag = m.hpp end
                local dt = math.min(0.2, now - u.t); u.t = now
                if now > (u.hold or 0) and u.lag > m.hpp then u.lag = math.max(m.hpp, u.lag - 45 * dt); G.popping = true end
                u.last = m.hpp
                local near = U.clamp(12 / math.max(depth or 12, 1), 0.6, 1.15)
                if pl then near = pl.near end
                local k = pl and pl.k or st.over.scale * near
                local cx, cy = sx * xres / vw, sy * yres / vh
                -- (1.93) its level and how it checks on the left, HP % inside: the bar is taller then, and all of it stays centred
                local sty = st.over.bar_style or 'classic'
                local ltxt, lcol
                if st.over.mob_level and not m.nobar and m.id ~= O.tinfo_id then ltxt, lcol = O.level_text(m, now) end
                local mine = m.id == G.target_id(now) and not m.nobar or nil      -- (your target: its distance, %, and which way it empties)
                local pat, dat, bef = O.tb_place(mine)
                u.pa = nil
                if mine then u.pa = O.pct_shows(u, m.id, now) else u.mine_t = nil end
                local pct = not m.nobar and (mine and pat == 'mid' or not mine and st.over.mob_pct) and m.hpp or nil
                local half = mine and (st.over.tb_from or 'mid') == 'mid' and (sty == 'classic' or sty == 'trail' or sty == 'pulse' or sty == 'gold' or sty == 'divider')
                local fs_in, h, lead = O.bar_words(o, k, st.over.scale * (math.floor(near * 4 + 0.5) / 4), ltxt, lcol, pct, mine and not ltxt and (st.over.tb_num or 100) / 100)
                if mine then h = math.max(2, U.round(h * (st.over.tb_h or 100) / 100)) end
                if lead > 0 then lead = lead + O.lead_gap(sty, h, k) end
                local w = U.round(70 * k * (mine and (st.over.tb_w or 100) / 100 or 1))
                -- just under that point (the name's height)
                local x, y = U.round(cx - (w + lead) / 2) + lead, U.round(cy + (O.exact[m.index] and U.round(O.name_gap(depth) * yres / 1080) or U.round(2 * k)))      -- (1.98) just under the name at any zoom
                if sty == 'divider' and not m.nobar then y = y + U.round(8 * k) end       -- (room for its gold line)
                -- (1.99) moved: dragged on your target, the same on every monster; it grows and shrinks with the name, so it keeps its place by it
                local ns, dr = O.name_s(depth) * yres / 1080, O.tdrag
                if dr and dr.bar and dr.id == m.id and dr.moved then
                    local dx, dy = (dr.x - dr.gx - x) / ns, (dr.y - dr.gy - y) / ns
                    if math.abs(dx) < 7 then dx = 0 end          -- (near the middle: right in the middle)
                    if math.abs(dx) < 1 and math.abs(dy) < 3 then dy = 0 end      -- (and near its usual place: right there)
                    st.over.mbar_dx, st.over.mbar_dy = U.clamp(U.round(dx * 10) / 10, -400, 400), U.clamp(U.round(dy * 10) / 10, -400, 400)
                end
                local mdx = U.round((st.over.mbar_dx or 0) * ns)
                x, y, cx = x + mdx, y + U.round((st.over.mbar_dy or 0) * ns), cx + mdx
                if pl then
                    mdx, cx, w, y = 0, pl.x, U.round(pl.bw * (mine and (st.over.tb_w or 100) / 100 or 1)), U.round(pl.by) + (sty == 'divider' and U.round(6 * k) or 0)
                    x = U.round(pl.bx + (U.round(pl.bw) - w) / 2)
                end
                u.dxb, u.up = mdx, not pl and O.exact[m.index] and y + h <= cy + 3 * yres / 1080 or nil      -- up: over the name, so what goes under it goes over it instead
                u.geo = not m.nobar and not pl and {x = x - 3, y = y - 3, w = w + 6, h = h + 6, t = now} or nil
                x = x + G.wobble(m.id, now, k)
                local edge = st.border or {20, 20, 25}
                u.dyt, u.dyb = not m.nobar and y - 1 - U.round(cy) or nil, not m.nobar and y + h + 1 - U.round(cy) or nil      -- (1.97) where the bar is, for the info under it
                local push = m.id == O.tinfo_id and O.tinfo and O.tinfo.push or 0
                -- numbers under the bar: the level, job and ID go under them, and so do the debuffs (over it, when the bar is over the name)
                local fd = mine and math.max(7, U.round(6 * (math.floor(k * 4 + 0.5) / 4) * (st.over.tb_num or 100) / 100)) or 0
                local row = mine and (pat == 'under' or dat == 'under') and U.round(fd * 1.6) or 0
                if row > 0 then
                    if u.up then u.dyt = u.dyt - row else u.dyb = u.dyb + row end
                    push = push + row
                end
                local foot
                if st.over.fx_icons ~= false or st.over.mob_buffs ~= false then foot = O.put_fx_icons(u.ic, O.fx_ids(m.id, true), cx, u.up and y - push or y + h + push - math.max(3, U.round(6 * k)), k, pl and pl.small or near, yres, u.up) else O.hide_fx_icons(u.ic) end
                if m.nobar then
                    for _, ob in pairs(o) do ob:hide() end
                    G.style_off(u)
                else
                box_at(o.edge, x - 1, y - 1, w + 2, h + 2, edge, 230)
                box_at(o.empty, x, y, w, h, {25, 25, 30}, 210)
                local fw = U.round(w * U.clamp(m.hpp, 0, 100) / 100)
                local lw = U.round(w * U.clamp(u.lag, 0, 100) / 100)
                -- emptying toward the middle: the HP sits in the middle, and what's just been lost shows at both its ends (under it)
                local fx = half and x + U.round((w - fw) / 2) or x
                if lw > fw then
                    if half then box_at(o.chunk, x + U.round((w - lw) / 2), y, lw, h, {255, 235, 225}, 220) else box_at(o.chunk, x + fw, y, lw - fw, h, {255, 235, 225}, 220) end
                else o.chunk:hide() end
                if fw > 0 then box_at(o.fill, fx, y, fw, h, mine and O.tb_color(m) or mob_hp_color(m.hpp), 255) else o.fill:hide() end
                local function at(v) return U.round(half and w / 2 + w * v / 200 or w * v / 100) end      -- where that much HP ends (toward the middle: its right end)
                local dr = u.drop
                local dlen = dr and G.chunk_len(G.drop_kind_over(dr, m.id, now))
                if dr and now - dr.t0 < dlen then
                    local p = (now - dr.t0) / dlen
                    local x1, x2 = x + at(dr.from), x + at(dr.to)
                    u.under = o                 -- (1.81.1) the bar's pieces are kept apart from u here
                    G.drop_piece(u, o.drop, o.drop2, x1, x2, y, h, p, k, 1, dr)
                    G.popping = true
                else
                    u.drop = nil; o.drop:hide(); o.drop2:hide(); G.chunk_off(u)
                end
                u.is_over = true                        -- (1.92.15) Blue Magic moves on who it lands on: monsters' bars too
                u.moff = half and fx - x or nil
                G.marks_draw(u, m.id, x, y, w, h, k, 1, now, half and fx - x + fw or fw)
                -- healed: the gained piece flashes green and floats up, as on the party bars
                local ri = u.rise
                if ri and st.heal_fx == 'motes' and now - ri.t0 < 0.9 then
                    o.rise:hide()
                    G.heal_piece(u, x + at(ri.from), x + at(ri.to), y, h, (now - ri.t0) / 0.9, k)
                    G.popping = true
                elseif ri and now - ri.t0 < 0.6 then
                    G.heal_off(u)
                    local p = (now - ri.t0) / 0.6
                    local x1, x2 = x + at(ri.from), x + at(ri.to)
                    local shrink = U.round((x2 - x1) * p * 0.3)
                    box_at(o.rise, x1 + U.round(shrink / 2), y - U.round(p * p * 12 * k), math.max(1, x2 - x1 - shrink), h,
                        {math.floor(210 - 90 * p), 255, math.floor(215 - 85 * p)}, math.floor(255 * (1 - p)))
                    G.popping = true
                else
                    u.rise = nil; o.rise:hide(); G.heal_off(u)
                end
                O.bar_words_at(o, u, x, y, w, h, fs_in, lead, pct, edge, sty, k)
                -- how far it is, on the left: green in melee range, white in casting range, red beyond it (as on the target bar)
                local far = mine and dat ~= 'off' and (D.demo and 7.3 or O.target_far()) or nil
                do
                    local ends = (sty == 'gold' or sty == 'ring') and U.round(9 * k) or sty == 'divider' and U.round(3 * k) or 0
                    local list, wide, gap = {}, {}, 4 * k
                    local function put(ob, txt, c, where)
                        if not txt then ob:hide() return end
                        local a = ob == o.pct2 and u.pa or 255          -- (faded: its room stays, so nothing beside it moves)
                        ob:font(st.font); ob:size(fd); ob:color(c[1], c[2], c[3]); ob:alpha(a); ob:stroke_color(0, 0, 0); ob:stroke_width(2); ob:stroke_alpha(math.floor(a * 0.9)); ob:text(txt)
                        list[#list + 1] = {ob, where, width_of(ob, fd, true)}
                    end
                    put(o.pct2, mine and pat ~= 'mid' and pat ~= 'off' and m.hpp .. '%' or nil, {240, 240, 245}, pat)      -- (the HP % nearest the bar, the distance past it)
                    put(o.dist, far and ('%.1f\''):format(far) or nil, far and (far <= 5 and {130, 235, 140} or far <= 21.8 and {225, 225, 230} or {255, 110, 100}), dat)
                    local say = mine and st.over.tinfo and st.over.tinfo_on == 'pct' and pat ~= 'mid' and pat ~= 'off' and not (O.tdrag and not O.tdrag.bar) and m.id == O.tinfo_id
                    if say then
                        local t = not (u.say and now - u.say_t < 0.25) and O.info_target()
                        if t then u.say, u.say_t = D.info_line(t, true) or '', now end
                        say = u.say ~= '' and u.say or nil
                        u.info_t = now
                    end
                    put(o.info, say or nil, {225, 225, 230}, pat)
                    if say and #list > 1 and list[#list - 1][1] == o.dist then list[#list], list[#list - 1] = list[#list - 1], list[#list] end      -- (next to the HP %, the distance past it)
                    if bef and pat ~= 'left' and #list > 1 and list[#list][1] == o.dist then table.insert(list, 1, table.remove(list)) end
                    for _, q in ipairs(list) do wide[q[2]] = (wide[q[2]] or -gap * 1.5) + q[3] + gap * 1.5 end
                    local mid = U.round(y + h / 2 - fd * 0.84)
                    local at_ = {left = x - lead - ends - gap, right = x + w + ends + gap, under = x + w / 2 - (wide.under or 0) / 2, over = x + w / 2 - (wide.over or 0) / 2}
                    local ys = {left = mid, right = mid, under = u.up and y - 1 - row or y + h + 1, over = U.round((pl and pl.top or u.up and y - row or y) - fd * 1.7)}
                    for _, q in ipairs(list) do
                        local v = q[2]
                        if v == 'left' then q[1]:pos(U.round(at_.left - q[3]), ys.left); at_.left = at_.left - q[3] - gap * 1.5
                        else q[1]:pos(U.round(at_[v]), ys[v]); at_[v] = at_[v] + q[3] + gap * 1.5 end
                        q[1]:show()
                    end
                end
                G.style_core(u, u, sty, x, y, w, h, fw, U.clamp(m.hpp, 0, 100), {fill = mine and O.tb_color(m) or mob_hp_color(m.hpp), edge = edge, empty = {25, 25, 30}, half = half},
                    now, k, 0, function(all) if all then o.edge:hide(); o.empty:hide(); o.fill:hide() end; o.chunk:hide(); o.drop:hide(); o.drop2:hide() end, 1, 28)
                -- the chunk's number, as on the target bar: -1,234 (and what did it, e.g. (SB)) rising off the
                -- piece that broke away, or +567 in green when it heals
                local nm = u.num
                if nm and now - nm.t0 < 1 then
                    local p = now - nm.t0
                    local amt, src = D.hits_near(m.id, nm.t0, nm.heal)
                    local txt = amt > 0 and ((nm.heal and '+' or '-') .. commas(amt)) or ((nm.heal and '+' or '-') .. math.floor(nm.pct + 0.5) .. '%')
                    if st.chunk_src and src and amt > 0 then
                        local sh = D.short(src)
                        if sh then txt = txt .. ' (' .. sh .. ')' end
                    end
                    local tx = o.num
                    local fs = math.max(7, U.round(10 * st.over.scale * (math.floor(near * 4 + 0.5) / 4)))   -- steady size
                    local c = nm.heal and {120, 235, 130} or {255, 95, 85}
                    tx:font(st.font); tx:size(fs); tx:color(c[1], c[2], c[3]); tx:alpha(math.floor(255 * (1 - p * p)))
                    tx:stroke_color(0, 0, 0); tx:stroke_width(2); tx:stroke_alpha(math.floor(220 * (1 - p * p))); tx:text(txt); tx:show()
                    local tw = width_of(tx, fs, true)
                    local nx = x + at(nm.at) - tw / 2
                    tx:pos(U.round(U.clamp(nx, x - tw / 2, x + w - tw / 2)), U.round(y - fs * 1.5 - p * 14 * k))
                    G.popping = true
                else
                    u.num = nil; o.num:hide()
                end
                end                                           -- (icons only: no bar)
                O.cast_row(u, m, mine, now, cx, foot or u.up and y - push or y + h + push, pl and pl.top or O.exact[m.index] and cy - 6 * yres / 1080 or cy - 14 * yres / 1080, k, near, pl)
                -- its job: right of the bar, or where the bar would be when there is none
                local jb = m.id ~= O.tinfo_id and m.job and m.job[1]
                if jb then
                    local fs = math.max(7, U.round(9 * st.over.scale * (math.floor(near * 4 + 0.5) / 4)))
                    local c, tx = m.job[2] and NM_COL or JOB_COL, o.job
                    tx:font(st.font); tx:size(fs); tx:color(c[1], c[2], c[3]); tx:stroke_color(0, 0, 0); tx:stroke_width(2); tx:stroke_alpha(230)
                    tx:text(jb)
                    tx:pos(U.round(m.nobar and cx - width_of(tx, fs, true) / 2 or x + w + 5 * k), U.round(y + h / 2 - fs * 0.85)); tx:show()
                else o.job:hide() end
            end
        end
    end
    D.scene.on = nil
    if O.tdrag and O.tdrag.bar then local t = windower.ffxi.get_mob_by_target('t'); if not seen[O.tdrag.id] or not t or t.id ~= O.tdrag.id then O.tinfo_drop() end end      -- (gone, or another target: it stays where it got to)
    for id, u in pairs(O.mbar) do
        if not seen[id] then O.mbar_gone(u); O.mbar[id] = nil end
    end
end
function O.mbar_gone(u)
    G.chunk_off(u)
    for _, ob in pairs(u.o) do ob:destroy() end; O.drop_fx_icons(u.ic); G.style_gone(u)
end
-- pointing at a line of Over Heads or On Target: an example of it beside the window (overshow.lua)
do
    local f = loadfile(windower.addon_path .. 'overshow.lua')
    local ok, show = pcall(f or function() end, {O = O, G = G, D = D, R = R, U = U, CLAIM = CLAIM, JOB = JOB_COL, W = function() return W end, st = function() return st end, boxes = BOX, rect = rect, label = label,
        picture = picture, box_at = box_at, width_of = width_of, screen = screen})
    G.monster_preview = ok and show or function() end
end
-- the +/- over mobs' names: its own small pool, one per mob that just got something
O.mui = {}
function O.draw_mob_fx(now)
    local e = O.eyes
    local xres, yres = screen()
    local seen = {}
    if st.over.mobs and e then
        for id, fx in pairs(D.fx) do
            if fx.mob and now < fx.t and fx.t - now < 3 then G.popping = true end
            if fx.mob and now >= fx.t and now - fx.t < 1.3 then
                local ok, sx, sy, depth, vw, vh = pcall(e.get, fx.index)
                if ok and sx and vw and vw > 0 and (O.own and O.own.plate and O.own.plate(id) or not O.far_off({id = id})) then
                    local u, sc = O.mui[id], O.own and O.own.plate and O.own.plate(id) and id or nil
                    if u and u.sc ~= sc then u.sign:destroy(); u.icon:destroy(); u = nil end
                    if not u then D.scene.on = sc; u = {sign = label(false, true), icon = picture(), sc = sc}; D.scene.on = nil; O.mui[id] = u end
                    seen[id] = true
                    local near = U.clamp(12 / math.max(depth or 12, 1), 0.65, 1.15)
                    local p = (now - fx.t) / 1.3
                    local pop = p < 0.15 and (0.5 + 0.7 * math.sin(math.pi / 2 * p / 0.15)) or (p < 0.3 and 1.2 - (p - 0.15) * 1.33 or 1)
                    local isz = U.round(18 * st.over.scale * near * pop)
                    local fs = math.max(7, U.round(13 * st.over.scale * (math.floor(near * 4 + 0.5) / 4)))   -- steady: no new font each frame
                    local alpha = p < 0.7 and 255 or math.floor(255 * (1 - (p - 0.7) / 0.3))
                    local cx = sx * xres / vw
                    local up = 0
                    if fx.lift and fx.lift ~= 0 then O.cam_dist(); up = fx.lift * (O.cam_lens or 1.5) * yres / 2 / math.max(depth or 12, 0.5) end
                    local top = U.round(sy * yres / vh - up + isz * 0.25 - p * 12 * st.over.scale + (st.over.fx_y or 0) * st.over.scale)
                    local sc = fx_col(fx)
                    local sg = u.sign
                    sg:font(st.font); sg:size(fs); sg:color(sc[1], sc[2], sc[3]); sg:text(fx.sign or (fx.off and '-' or '+'))
                    sg:stroke_color(0, 0, 0); sg:stroke_width(2); sg:alpha(alpha); sg:stroke_alpha(alpha); sg:show()
                    local sw = width_of(sg, fs, true)
                    local left = U.round(cx - (sw + 2 + isz) / 2)
                    sg:pos(left, top + U.round((isz - fs * 1.55) / 2))
                    local path = fx.icon or R.icon(fx.status, fx.bad)
                    if path then u.icon:pos(left + U.round(sw) + 2, top); u.icon:size(isz, isz); G.tex(u.icon, path, alpha)
                    else u.icon:hide() end
                    G.popping = true
                end
            end
        end
    end
    for id, u in pairs(O.mui) do
        if not seen[id] then
            u.sign:destroy(); u.icon:destroy(); O.mui[id] = nil
        end
    end
end
function O.at(x, y)
    for _, b in pairs(O.ui) do
        local g = b.geo
        if g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h then return b end
    end
end

-- (1.87) dragging a bar over a head into place, (1.88) only while placing bars (//libra overhead setup): otherwise
-- clicks over heads always go to the game (targeting, disengaging).
-- A DressUpPlus look (a monster or NPC): where its name sits is saved for that look, in yalms up its body, so it
-- stays on the same spot at any zoom, close up (under the name) and far out (over it). Everyone else: the gap
-- under the name (or over it, zoomed out) for all players' bars, in pixels, as the game places names.
-- (1.88) placing bars: //libra overhead setup turns it on (again, or Esc, turns it off). Every bar over a head shows
-- and can be dragged; nothing else changes, and once it's off clicks over heads go to the game as always.
-- (1.91.1) the dragged look's bar: drawn on the cursor, while the look's height is nudged each frame by how far the
-- real bar (where the game's point puts it) still is from there. It measures itself, so a wrong pixels-per-yalm guess
-- only makes it settle slower; if it swings back and forth the steps get smaller.
function O.follow(d, real)
    local err = d.tgt - real                             -- pixels the real bar still has to go down
    local raw = O.raw_h[d.index] or d.raw
    if raw and raw > 0 and math.abs(err) > 0.5 then
        if d.last_err and (d.last_err > 0) ~= (err > 0) and math.abs(d.last_err) > 1 then d.gain = math.max(0.04, d.gain * 0.6) end
        d.last_err = err
        if type(st.over.mon_k_by) ~= 'table' then st.over.mon_k_by = {} end
        local k = tonumber(st.over.mon_k_by[d.look]) or O.mon_k(d.look, raw)
        local step = U.clamp(err / d.ppy * d.gain, -0.25, 0.25)        -- yalms, a little at a time
        st.over.mon_k_by[d.look] = math.floor(U.clamp((k * raw - step) / raw, 0.05, 2.5) * 10000 + 0.5) / 10000
        O.last_watch = -1e9                              -- (the helper looks at the new height now)
    end
    if O.settle == d and (os.clock() > d.until_t or math.abs(err) <= 1) then
        O.settle = nil
        S.save(); G.snd()
        msg(('Saved for this look (%s): its bar stays there at any zoom.  //libra overhead big name reset puts it back.'):format(d.look))
        return real
    end
    return d.tgt
end
function O.place_mode(on, quiet)
    if on and not (st.show_over and st.over.below) then
        return msg('The bars over heads have to be on, set to go by the name (Party Members in //libra setup), to place them.')
    end
    O.place, O.drag = on or nil, nil
    if O.settle then O.settle.until_t = 0 end            -- (1.91.1) one still settling is saved where it got to
    O.last_watch = -1e9
    if not quiet then G.snd(not on) end
    if on then
        msg('Placing bars: every bar over a head shows now. Drag one where it should be:')
        msg('  on a monster or NPC look (up, down, left or right), that look keeps it at any zoom; on anyone else, all players\' bars move up or down.')
        msg('  Done: //libra overhead setup again, or Esc.  (//libra overhead big name reset: the look you wear back to normal)')
    else msg('Done placing bars.') end
end
function O.over_drag(t, x, y)
    local d = O.drag
    if d and (t ~= 0 and t ~= 2 or os.clock() - d.t > 20) then O.drag, d = nil, nil end   -- (1.87.1) any other click, or a lost let-go: the drag is over, never stuck
    if t == 1 then
        if not O.place then return false end             -- only while placing bars: otherwise a click over a head goes to the game as always
        local b = O.at(x, y)
        local od = b and b.geo and b.od
        if not od or not od.own then return false end
        local raw = od.look and O.raw_h[od.index]
        d = {index = od.index, name = od.name, look = od.look, ppy = math.max(od.ppy or 60, 5), above = od.above, y0 = y, grab = y - (od.y or y), gain = 0.5,
            x0 = x, xy0 = od.look and {O.mon_xy(od.look)} or nil,
            t = os.clock(), raw = raw, k0 = od.look and raw and O.mon_k(od.look, raw), py0 = st.over.pbar_y or 6, fy0 = st.over.far_y or -2}
        if od.look and not (raw and raw > 0) then return false end
        O.drag = d
        return true
    end
    if not d then return false end
    local _, yres = screen()
    local dy = y - d.y0
    if t == 0 then
        if math.abs(dy) > 2 or math.abs(x - (d.x0 or x)) > 2 then d.moved = true end
        if d.moved then
            if d.look then                                   -- (1.91.1) the bar stays on the cursor; O.follow moves the look's height until the real bar is there too
                d.tgt = y - d.grab                           -- (the old way, pixels / a guessed pixels-per-yalm, threw it far past the cursor)
                -- (1.92.14) and sideways: straight from how far the mouse went, in yalms at that distance
                local dx = x - (d.x0 or x)
                if math.abs(dx) > 2 or d.xmoved then
                    d.xmoved = true
                    O.look_add(d.look, d.index, dx / d.ppy, d.xy0)
                end
            elseif d.above then st.over.far_y = U.clamp(U.round(d.fy0 - dy * 1080 / yres), -60, 120)
            else st.over.pbar_y = U.clamp(U.round(d.py0 + dy * 1080 / yres), -60, 80) end
        end
        return true
    end
    if t == 2 then
        O.drag = nil
        if d.moved and d.look and d.tgt then             -- (1.91.1) a moment more to settle where it was let go, then saved
            d.until_t = os.clock() + 1.2; O.settle = d
            return true
        end
        if d.moved then
            S.save(); G.snd()
            if d.look then msg(('Saved for this look (%s): its bar stays there at any zoom.  //libra overhead big name reset puts it back.'):format(d.look))
            else msg(('Players\' bars: %d pixels %s the name.'):format(d.above and st.over.far_y or st.over.pbar_y, d.above and 'over (zoomed out)' or 'under')) end
        end
        return true
    end
    return true                                          -- (no wheel or other clicks reach anything else meanwhile)
end

----------------------------------------------------------------------------- the settings window (//libra setup)
-- Drawn by view.lua (SynergyPlus's window, as in TimersPlus): Windower texts only, so it sits above other addons' words.
W = require('view')
W.WIDTH, W.HEIGHT, W.MINI, W.PAGE, W.DY = 640, 676, 200, 650, 0      -- (1.92.54) 60 taller: Over Heads' Monsters part was under the buttons
W.roomy = true          -- (1.92.9) the help at the bottom wraps onto a second line instead of being cut off (the window is 14 taller for it)
W.tab, W.top = 'basics', 0
W.TITLE = 31                                        -- the title bar's height: ontop.lua always leaves that to this window
function W.use()                                    -- the window's own place, size and theme
    if not st then return end
    st.win.theme, st.win.font = st.theme, 'Segoe UI'
    if W.sm then st.win.sm = W.sm end
    W.settings(st.win)
end
W.on_measured = function() S.later() end
-- something was drawn after it: another addon's window, or the target bar where it lies over this one (making the whole window
-- again is hundreds of pieces, a real stall: only when it's needed)
function W.under_bar()
    local a, b = W.geo, BOX.target.geo
    return a and b and st and st.show_target ~= false and a.x < b.x + b.w + 40 and a.x + a.w > b.x - 40 and a.y < b.y + b.h + 60 and a.y + a.h > b.y - 60 or false
end
W.newer = function(t) return require('ontop').newer(t) or (G.raised or 0) > t and W.under_bar() end
function W.open_up()
    if not st then return end
    W.use()
    W.drop, W.top = nil, 0
    if st.focus.show ~= false then G.focus_ui() end      -- (its sample's pieces before the window's, so they're under it)
    W.show()
    require('ontop').focus()
    G.dirty = true
end
do local park = W.close
    function W.close()
        W.drop = nil
        if W.open and D.demo then D.demo = false; G.hide() end        -- the demo ends with the window
        park()
    end
end
do
    local C, V = W.C, W.U
    local sure = nil
    local function changed() S.save(); W.use(); W.dirty = true; O.mlist_t = -1e9; O.last_watch = -1e9; G.dirty = true end
    local function flip(t, k) return function() if t[k] == false then t[k] = true elseif t[k] == nil then t[k] = false else t[k] = not t[k] end; changed() end end
    local A = {changed = changed}
    ---- the pieces
    local function card(p, x, y, w, h, title)        -- a framed part of the page
        p.fill(x, y, w, h, p.edge); p.fill(x, y, w, h, V.mix(p.bg, p.bcol, 0.05), 1)
        if title then p.lab(x + 12, y + 13, title, 9.5, C.GOLD) end
    end
    local function switch(p, x, y, w, name, label, on, act, tip)
        if p.hover == name then p.fill(x + 4, y, w - 8, 21, p.hov) end
        p.lab(x + 12, y + 10.5, label, 9, on and C.WHITE or C.GREY)
        p.fill(x + w - 44, y + 4, 32, 13, on and {60, 160, 80} or p.edge)
        p.fill(on and x + w - 25 or x + w - 43, y + 5, 12, 11, on and C.WHITE or C.GREY)
        p.hit(x + 4, y, w - 8, 21, name, act, tip)
    end
    local function stepper(p, x, y, w, name, value, less, more, tip)
        p.button(x, y, 22, 20, name .. '-', '-', less, false, nil, tip, 9)
        p.fill(x + 22, y, w - 44, 20, p.edge); p.fill(x + 22, y + 1, w - 44, 18, p.bg)
        p.lab(x + w / 2, y + 10, value, 9, C.WHITE, 'c')
        p.button(x + w - 22, y, 22, 20, name .. '+', '+', more, false, nil, tip, 9)
    end
    local function stepped(t, k, d, lo, hi, after)
        return function() t[k] = V.clamp(t[k] + d, lo, hi); if after then after() end A.changed() end
    end
    local function choices(p, x, y, w, name, list, cur, pick, tip)      -- a few side by side, one lit
        local bw = (w - (#list - 1) * 4) / #list
        for i, q in ipairs(list) do
            p.button(x + (i - 1) * (bw + 4), y, bw, 20, name .. q[1], q[2], function() pick(q[1]) end, cur == q[1], nil, q[3] or tip)
        end
    end
    -- a dropdown: what's chosen, and a list that opens over the page. list: {value, words}
    local function drop(p, x, y, w, name, list, cur, pick, tip, cols)
        local words = '?'
        for _, q in ipairs(list) do if q[1] == cur then words = q[2] end end
        local open = W.drop and W.drop.name == name
        local hot = open or p.hover == name
        p.fill(x, y, w, 20, hot and p.bcol or p.edge); p.fill(x, y, w, 20, hot and p.hov or p.tile, 1)
        p.lab(x + 8, y + 10, V.cut(words, 8.5, w - 28), 8.5, C.WHITE)
        p.lab(x + w - 11, y + 9.5, 'v', 8, hot and C.GOLD or C.GREY, 'c')
        p.hit(x, y, w, 20, name, function() W.drop = not open and {name = name} or nil end, tip)
        if open then W.drop = {name = name, x = x, y = y, w = w, list = list, cur = cur, pick = pick, cols = cols or 1} end
    end
    local function drop_list(p)                      -- drawn last, over the rest
        local d = W.drop
        if not d or not d.list then return end
        local each = math.min(math.max(d.w, d.cols > 1 and 96 or 0), (p.w - 24) / d.cols)
        local lines = math.ceil(#d.list / d.cols)
        local w, h = each * d.cols + 8, lines * 20 + 8
        local x = V.clamp(d.x, 6, p.w - w - 6)
        local y = d.y + 22
        if y + h > W.HEIGHT - W.DY - 6 then y = math.max(34 - W.DY, d.y - h - 2) end
        if y + h > W.HEIGHT - W.DY - 6 then y = math.max(34 - W.DY, W.HEIGHT - W.DY - 6 - h) end
        p.cover(x - 2, y - 2, w + 4, h + 4)
        p.fill(x, y, w, h, p.bcol); p.fill(x, y, w, h, V.mix(p.bg, {0, 0, 0}, 0.25), 1)
        W.drop_box = {x = x, y = y + W.DY, w = w, h = h, c = V.mix(p.bg, {0, 0, 0}, 0.25), e = p.bcol}     -- (for the preview's cover)
        p.hit(x, y, w, h, 'drop_back')
        for i, q in ipairs(d.list) do
            local cx, cy = x + 4 + math.floor((i - 1) / lines) * each, y + 4 + (i - 1) % lines * 20
            local name, on = 'drop_' .. i, q[1] == d.cur
            if p.hover == name then                    -- (1.92.8) the one under the mouse: a bright frame and a lit fill, so it's plain which it is
                p.fill(cx, cy, each, 20, V.mix(p.bcol, {255, 255, 255}, 0.55)); p.fill(cx, cy, each, 20, p.hov, 1)
            elseif on then p.fill(cx, cy, each, 20, p.edge) end
            p.lab(cx + 8, cy + 10, V.cut(q[2], 8.5, each - 12), 8.5, (p.hover == name or on) and C.GOLD or C.WHITE)
            p.hit(cx, cy, each, 20, name, function() W.drop = nil; G.snd(false); d.pick(q[1]) end, q[3])     -- (1.92.7) an option can have its own help
        end
    end
    local function row(p, x, y, label, tip_name) p.lab(x + 12, y + 10, label, 9, p.soft) end
    -- a framed part: a title and lines. {'s', table, key, words, tip, missing means on}, {'d', words, list, now, pick, tip, cols}, {'n', words, text, less, more, tip}
    local LINE = 23
    local function part(p, x, y, w, title, lines)
        card(p, x, y, w, 30 + #lines * LINE + 4, title)
        for i, q in ipairs(lines) do
            local yy = y + 27 + (i - 1) * LINE
            local name = title .. i
            W.part_lines[name] = {q, y + W.DY, title}            -- (for the example beside the window)
            A.line(p, x, yy, w, q, name)
        end
        return y + 30 + #lines * LINE + 12
    end
    function A.line(p, x, yy, w, q, name)                -- one line of a part: what `part` above says
        do
            if q[1] == 's' then
                local on = q[2][q[3]]
                if on == nil then on = q[6] or false end
                switch(p, x, yy, w, name, q[4], on, function() q[2][q[3]] = not on; G.snd(on); if q[7] then q[7](not on) end; changed() end, q[5])
            else
                row(p, x, yy, q[2])
                if q[1] == 'd' then drop(p, x + w - 162, yy, 150, name, q[3], q[4], function(v) q[5](v); changed() end, q[6], q[7])
                elseif q[1] == 'n' then stepper(p, x + w - 122, yy, 110, name, q[3], function() q[4](); changed() end, function() q[5](); changed() end, q[6])
                elseif q[1] == 'b' then p.button(x + w - 162, yy, 150, 20, name, q[3], function() G.snd(false); q[4](); W.dirty = true end, false, C.GOLD, q[5], 8.5) end
            end
        end
    end
    local function num(t, k, d, lo, hi) return function() t[k] = math.floor(V.clamp((t[k] or 0) + d, lo, hi) * 100 + 0.5) / 100 end end
    local function size(t, words, lo, hi) return {'n', words or 'Size', ('%d%%'):format(t.scale * 100 + 0.5), num(t, 'scale', -0.05, lo or 0.4, hi or 2.5), num(t, 'scale', 0.05, lo or 0.4, hi or 2.5), 'Ctrl + mouse wheel over it does the same'} end
    local function width(t) return {'n', 'Width', tostring(t.width), num(t, 'width', -10, 150, 900), num(t, 'width', 10, 150, 900)} end
    local L1, L2, WD, Y0 = 12, 324, 304, 70

    local function target_page(p)
        local y = part(p, L1, Y0, WD, 'What It Shows', {
            {'s', st, 'show_target', 'Show The Target Bar', 'Off: the whole bar is gone, with its icons and what it\'s doing. The bars on monsters and the rest stay. //libra targetbar', true, function() G.dirty = true end},
            {'s', st, 'hpp', 'HP %'},
            {'s', st, 'dist', 'Distance'},
            {'s', st, 'jobs', 'Job', 'After the name, or with the level and ID. Where: the Aggro tab'},
            {'s', st, 'tlevel', 'Level And Difficulty', 'Lv 78-80 EP. A range until you /check it or Widescan shows it'},
            {'s', st, 'tid', 'ID', 'Its number in this area, in hex: (1A3)'},
            {'d', 'Where They Go', {{'above', 'Above The Name', 'On a small line of their own'}, {'beside', 'Beside The Name', 'Level on the left, job and ID on the right'}},
                st.info_place or 'above', function(v) st.info_place = v end, 'Where the level, job and ID go on the target bar'},
            {'s', st, 'action', 'What It\'s Doing', 'Casting, readying a move, using an item'},
            {'s', st, 'fighting', 'Who It\'s Fighting', 'While it isn\'t doing anything else'},
            {'s', st, 'chunk_src', 'What Took Each HP Chunk', '-12,345 (SB). Your own short names: //libra abbr'},
        })
        part(p, L1, y, WD, 'Its Place', {
            size(st), width(st),
            {'s', st, 'lock_target', 'Locked In Place', 'No dragging or resizing, and clicks go to the game'},
            {'s', st, 'over_windows', 'Stays Above Other Windows', 'Off: another addon\'s open window covers it', nil, function() st.windows = 'top' end},
        })
        y = part(p, L2, Y0, WD, 'What It\'s Doing', {
            {'d', 'Spell Target', {
                {'tag', 'Tag', 'The name of who it casts on, in a little box whose edge pulses in the spell\'s colour'},
                {'chevrons', 'Chevrons', '> > > light up one after another in the spell\'s colour, then the name of who it casts on'},
                {'bar', 'Cast Bar', 'A thin bar fills up over the cast time (learned from real casts), with a red mark before the name'},
                {'classic', 'Classic', 'All on one line: Firaga III > Adventurer'}},
                st.cast_look or 'tag', function(v) st.cast_look = v end, 'The line under the bar says what the monster is doing (Firaga III). This picks how the one it casts on is shown under it'},
            {'s', st, 'target_arrows', 'Arrows Beside It', 'Pulsing arrows on either side of the "what it\'s doing" line, in the spell\'s colour (gold for a TP move)', true},
            {'s', st, 'move_clips', 'Moves As Moving Pictures', 'A monster\'s TP move (readies ...) shows as a little moving picture of the move. Needs AzureBook', true},
            {'s', {box = (st.act_frame or 'clear') == 'box'}, 'box', 'A Box Behind It', 'A dark box behind the "what it\'s doing" line, so it reads well over bright places. Off: just the words', nil, function(v) st.act_frame = v and 'box' or 'clear' end},
        })
        y = part(p, L2, y, WD, 'Debuffs And Buffs', {
            {'d', 'Layout', {                         -- (1.92.58) where the icons and the "what it's doing" line go, as one choice
                {'above_under', 'Icons Above, Line Under', 'Name, icons, HP bar, then what it\'s doing (the usual)'},
                {'under_above', 'Icons Under, Line Above', 'What it\'s doing, name, HP bar, then the icons'},
                {'under_under', 'Icons Under, Line Under', 'Name, HP bar, what it\'s doing, then the icons'},
                {'above_above', 'Icons Above, Line Above', 'What it\'s doing, name, icons, then the HP bar'},
                {'above_free', 'Icons Above, Line Anywhere', 'The line in its own box: drag it anywhere, Ctrl + mouse wheel to size it'},
                {'under_free', 'Icons Under, Line Anywhere', 'The line in its own box: drag it anywhere, Ctrl + mouse wheel to size it'}},
                (st.deb_place or 'above') .. '_' .. (st.act_place or 'under'),
                function(v) st.deb_place, st.act_place = v:match('^(%a+)_(%a+)$'); G.tact_start(); G.dirty = true end,
                'Where the buff and debuff icons and the "what it\'s doing" line sit. //libra place icons|action above|under'},
            {'s', st, 'debuffs', 'Debuffs On It'},
            {'s', st, 'timers', 'Time Left'},
            {'s', st, 'deb_fx', 'Landing And Wearing Off', 'A burst when one lands, smoke when it wears off', true},
            {'s', st, 'mine_only', 'Only My Debuffs'},
            {'s', st, 'mob_buffs', 'Buffs Monsters Have', 'From their own moves and spells, with a green time. Which ones: Over Heads, Choose Icons, Monster Buffs', true},
            {'s', st, 'party_buffs', 'Buffs On Party Members', 'When you target one, or a trust'},
            {'s', st, 'my_buffs', 'Buffs On You', 'When you target yourself'},
            {'s', st, 'bb_big', 'Big Like BuffBar', 'Buffs BuffBar shows big are big here too'},
        })
    end
    local function bars_page(p)
        local y = part(p, L1, Y0, WD, 'Your Actions', {
            {'s', st, 'show_self', 'Show It', 'A bar of what you\'re casting or using, and what it did'},
            {'s', st, 'self_idle_hide', 'Only While Doing Something'},
            size(st.self), width(st.self),
        })
        part(p, L1, y, WD, 'Sub Target', {
            {'s', st, 'show_sub', 'Show It', 'A smaller bar while you pick a target'},
            {'s', st, 'incoming', 'Pops Up When One Acts On You', 'A monster that isn\'t your target casting or readying something on you', true},
            size(st.sub), width(st.sub),
        })
        local fo, ft = st.focus, windower.ffxi.get_mob_by_target('t')
        part(p, L1, 70 + 2 * (30 + 4 * LINE + 12), WD, 'Focus Target', {
            {'s', fo, 'show', 'Show It', 'One you pick keeps its own bar, whatever you target next. //libra focus on your target, again to let it go'},
            {'b', G.focus_id and V.cut(D.anon(G.focus_name, G.focus_id) or '', 9, 120) or 'Nobody Now', G.focus_id and 'Let It Go' or 'Focus My Target',
                function() if G.focus_id then G.focus_set(nil) elseif ft then G.focus_set(ft) else msg('Target something first.') end end, 'The same as //libra focus'},
            {'s', fo, 'title', 'Its Title', 'The words Focus Target over its name', true},
            {'s', fo, 'icons', 'Debuffs And Buffs On It', 'With the time left, as on the target bar', true},
            {'s', fo, 'same', 'Also While It\'s Your Target', 'Off: its bar goes while you target it, as your target bar shows it then', true},
            size(fo), width(fo),
        })
        y = part(p, L2, Y0, WD, 'Look', {
            {'d', 'Theme', (function() local t = {}; for _, n in ipairs(theme_names) do t[#t + 1] = {n, (U.nice(n))} end return t end)(), st.theme, function(v) S.apply_theme(v) end, nil, 4},
            {'s', st, 'panel', 'Theme Background', 'Behind the bars. Off: only the words and the bar'},
            {'d', 'Chunk Effect', (function() local t = {}; for _, c2 in ipairs(G.CHUNK_FX) do t[#t + 1] = {c2[1], c2[2]} end return t end)(), st.chunk_fx or 'fall', function(v) st.chunk_fx = v end, 'How the HP a hit takes comes off: here and over heads', 4},
            {'d', 'HP Bar Style', (function() local t = {}; for _, s2 in ipairs(G.BAR_STYLES) do t[#t + 1] = {s2[1], s2[2]} end return t end)(), st.bar_style or 'classic', function(v) st.bar_style = v; G.dirty = true end, 'The target\'s HP bar. Try them with //libra demo', 4},
            {'d', 'Font', (function()                           -- (1.92.48)
                local t, have = {}, false
                for _, f in ipairs(G.FONTS) do t[#t + 1] = {f[1], f[2], f[3]}; if f[1] == st.font then have = true end end
                if st.font and not have then t[#t + 1] = {st.font, st.font, 'Your own pick (//libra font)'} end
                return t end)(), st.font or 'Arial', function(v) G.set_font(v) end, 'All of Libra\'s words and numbers. Any other font: //libra font <name>', 3},
        })
        part(p, L2, y, WD, 'All Of It', {
            {'d', 'Buff Icons', {{'auto', 'Solid (Best)', 'XivParty\'s solid icons first, the icon pack for the rest'},
                {'xipivot', 'Icon Pack', 'The XIPivot icon pack (some icons, like Stoneskin, are partly see-through)'},
                {'xivparty', 'XivParty', 'The icons XivParty shows (its Icons From choice: your own icons too)'}, {'game', 'From The Game', 'Taken from the game\'s own files'}},
                st.icon_set or 'auto', function(v) st.icon_set = v; R.have_x = {}; R.pick(); G.dirty = true end,
                'Where the buff and debuff icons come from (here and over heads)'},       -- (1.92.13)
            {'d', 'Text Outline', {{'glow', 'Coloured Glow', 'Names edged in their claim colour, numbers with a dark edge (as before)'},
                {'black', 'Thin Black', 'Every word with a thin black edge, no colour'}, {'none', 'None (Plain)', 'Plain words, no edge at all'}},
                st.text_edge or 'glow', function(v) st.text_edge = v; LIBRA_EDGE = v; LIBRA_EDGE_APPLY(); G.dirty = true end,
                'The edge around Libra\'s words and numbers. //libra outline glow|black|none'},     -- (1.92.56)
            {'s', st, 'locked', 'Locked: No Dragging', 'Unless this window is open'},
            {'s', st, 'anon', 'No Player Names', 'For videos: You, Party 2, Adventurer'},
        })
    end
    local function head_page(p)
        local o = st.over
        card(p, L1, Y0, 616, 40)
        if W.picker then return O.picker_page(p, card, part, drop, L1, L2, WD, Y0) end
        switch(p, L1, Y0 + 9, 446, 'over_all', 'Everything Over Heads', st.show_over, function() st.show_over = not st.show_over; if st.show_over then O.start() else O.stop() end; changed() end, 'Uses the helper in libs. Off: nothing on this page shows')
        -- (1.88) placing the bars over heads: every one shows and can be dragged into place (also //libra overhead setup)
        p.button(L1 + 454, Y0 + 9, 150, 21, 'place_bars', O.place and 'Done Placing' or 'Place The Bars', function() G.snd(O.place); O.place_mode(not O.place, true); W.dirty = true end,
            O.place, C.GOLD, 'Every bar over a head shows: drag one where it should be. On a monster look, that look keeps it at any zoom', 9)
        local y = part(p, L1, 118, WD, 'Party Members', {
            {'d', 'HP Bars', {{'off', 'Off'}, {'changes', 'When HP Changes'}, {'always', 'Always'}}, not o.bars and 'off' or o.always and 'always' or 'changes',
                function(v) o.bars = v ~= 'off'; o.always = v == 'always' or nil end, 'When HP Changes: up for a few seconds after. Always: to see who to top off. //libra overhead show'},
            {'s', o, 'self', 'One Over You Too'},
            {'s', o, 'below', 'Just Under The Names', 'Off: over the heads'},
            {'d', 'Line Up Under', {{'all', 'Icon And Name'}, {'name', 'Just The Name'}}, o.pbar_align or 'all', function(v) o.pbar_align = v end, 'With an icon in front of a name (a linkshell ...): under both, or under the name only'},
            {'d', 'Zoomed Out', {{'above', 'Bar Goes Above'}, {'under', 'Stays Under'}}, o.far or 'above', function(v) o.far = v end, 'With the camera zoomed out, over the name and its stars. //libra overhead far <number> sets when'},
            {'d', 'Shown Within', {{20, '20 Yalms'}, {30, '30 Yalms'}, {40, '40 Yalms'}, {50, '50 Yalms'}, {0, 'Any Distance'}}, o.reach or 50, function(v) o.reach = v end, 'Farther away than that, a party member\'s bar isn\'t drawn'},
            {'d', 'Bar Width', {{'shrink', 'Smaller Far Away'}, {'fixed', 'Same Size Always'}, {'name', 'As Wide As The Name'}}, o.pbar_w or 'shrink', function(v) o.pbar_w = v end, 'Players\' bars. The game\'s names stay the same size at any distance'},
            {'s', o, 'names', 'Names Over The Bars', 'For when the game\'s own names are off'},
            {'s', o, 'heal_nums', 'Heal Numbers', nil, true},
            {'d', 'Bar Style', (function() local t = {}; for _, s2 in ipairs(G.BAR_STYLES) do t[#t + 1] = {s2[1], s2[2]} end return t end)(), o.bar_style or 'classic', function(v) o.bar_style = v end, 'Party members\' and monsters\' bars. Try them with //libra demo', 4},
        })
        part(p, L1, y, WD, 'Other Monsters', {
            {'d', 'HP Bars', {{'off', 'Off'}, {'hurt', 'While Hurt', 'While they take damage, and always at 25% or less'}, {'ours', 'Ours, Below 100%', 'Claimed by you or your party, or fighting one of you: stays up as long as it\'s below 100%'}, {'all', 'Every One Close By', 'Before you pull too: the nearest 12'}},
                not o.mob_bars and 'off' or o.mob_all and 'all' or o.mob_ours and 'ours' or 'hurt', function(v) o.mob_bars = v ~= 'off'; o.mob_all = v == 'all'; o.mob_ours = v == 'ours'; O.mlist_t = -1e9 end, 'Over monsters. While Hurt: gone 6 seconds after the last hit'},
            {'s', o, 'mob_level', 'Level And Difficulty', 'On the left of the bar: EP 43. A range (EP 41-43) until you /check it or Widescan shows it'},
            {'s', o, 'mob_pct', 'HP % Inside Their Bars', 'The ones around you. Your target\'s is set in On Target, HP Bar'},
            {'s', o, 'jobs', 'Job Next To The HP Bar', 'In Dynamis - Divergence, or everywhere (Aggro and jobs)'},
            {'s', o, 'jobs_all', 'Job Over Ones With No Bar Too', 'Close by: to see who\'s who before you pull'},
        })
        y = part(p, L2, 118, WD, 'Icons', {
            {'s', o, 'fx_icons', 'Debuffs They Have', nil, true},
            {'s', o, 'mob_buffs', 'Buffs Monsters Have', 'From their own moves and spells: Haste, Defense Boost ... with a green time. Which ones: Choose Icons', true},
            {'d', 'When Time Is Up', {{'dim', 'Dim It A While', 'Faint for 30 seconds, then gone: the time can be a guess'}, {'off', 'Take It Off'}, {'stay', 'Leave It On', 'Until a hit shows it\'s gone, or 10 minutes'}}, o.mbuff_end or 'dim', function(v) o.mbuff_end = v end, 'Buffs monsters have: the game doesn\'t say when they wear off. A hit that shows it\'s gone (no spikes answer it) takes it off at once'},
            {'s', o, 'fx_timers', 'Time Left Over Each Icon', nil, true},
            {'s', o, 'fx_bars', 'Bars Stay Up While Debuffed', nil, true},
            {'d', 'How Many', {{'4', '4'}, {'6', '6'}, {'8', '8'}, {'all', 'All'}}, o.fx_max or '6', function(v) o.fx_max = v end, 'Debuff icons under a monster\'s bar (the usual ones first). Try them with //libra demo'},
            {'d', 'Layout', {{'row', 'One Row'}, {'two', 'Rows Of 6'}}, o.fx_wrap or 'row', function(v) o.fx_wrap = v end, 'One long row, or 6 a row with the rest on rows under it'},
            {'b', 'Buffs And Debuffs', 'Choose Icons', function() W.picker, W.pick_tab = true, W.pick_tab or 'buffs' end, 'Pick, with their icons, which buffs and debuffs show over heads'},
        })
        y = part(p, L2, y, WD, '+ And - As Things Land Or Wear Off', {
            {'s', o, 'fx', 'Over Party Members'},
            {'s', o, 'fx_self', 'Over You'},
            {'s', o, 'points', 'EXP And Points You Earn', '+1,482 EXP rises over your own head: EXP, LP, CP (job points) and EP, with the chain'},
            {'s', o, 'mobs', 'Over Monsters'},
            {'n', 'Height', tostring((o.fx_y or 0) == 0 and 0 or -o.fx_y), function() o.fx_y = V.clamp((o.fx_y or 0) + 4, -80, 80); D.fx_preview() end, function() o.fx_y = V.clamp((o.fx_y or 0) - 4, -80, 80); D.fx_preview() end, '+ is higher. Each click shows one over you'},
            size(o, 'Size Of All Of These', 0.5),
        })
        part(p, L2, y, WD, 'Where Monsters\' HP Bars Go', {
            {'d', 'Their Place', O.mbar_place() == 'moved' and {{'under', 'Under The Name'}, {'over', 'Above The Name'}, {'moved', 'Where You Put It'}} or {{'under', 'Under The Name'}, {'over', 'Above The Name'}},
                O.mbar_place(), function(v) if v ~= 'moved' then O.mbar_put(v) end end, 'Or drag the HP bar on your target, any time: every monster\'s moves with it'},
        })
    end
    local function effects_page(p)
        if type(st.match) ~= 'table' then st.match = {} end
        local fx_list = {}
        for _, c2 in ipairs(G.CHUNK_FX) do if c2[1] ~= 'match' then fx_list[#fx_list + 1] = {c2[1], c2[2]} end end
        local spell_list = {G.SPELL_PICK}                 -- (1.92.2) the magic kinds: Spell's Own Effect first
        for _, c2 in ipairs(fx_list) do spell_list[#spell_list + 1] = c2 end
        local sc_list = {{'anim_spell', "Skillchain's Own Effect", 'The skillchain\'s own effect from the game\'s files (Fusion, Light...)'}}     -- (1.92.10)
        for _, c2 in ipairs(fx_list) do sc_list[#sc_list + 1] = c2 end
        local function pick(kind, label)
            return {'d', label, kind == 'skillchain' and sc_list or G.SPELL_KINDS[kind] and spell_list or fx_list, G.kind_fx(kind), function(v) if v == G.KIND_FX[kind] then st.match[kind] = nil else st.match[kind] = v end end, nil, 3}
        end
        local y = part(p, L1, Y0, WD, 'How The HP Comes Off', {
            {'d', 'Chunk Effect', (function() local t = {}; for _, c2 in ipairs(G.CHUNK_FX) do t[#t + 1] = {c2[1], c2[2]} end return t end)(), st.chunk_fx or 'fall', function(v) st.chunk_fx = v end, 'Match The Attack: each hit gets the effect picked below for its kind', 3},
            {'d', 'Healing', {{'rise', 'Rise'}, {'motes', 'Green Motes'}}, st.heal_fx or 'rise', function(v) st.heal_fx = v end, 'Bars over heads, when HP comes back'},
            {'d', 'Animation Size', {{50, '50%'}, {75, '75%'}, {100, '100%'}, {125, '125%'}, {150, '150%'}, {200, '200%'}, {250, '250%'}, {300, '300%'}}, tonumber(st.anim_size) or 100, function(v) st.anim_size = v end, 'Every animated effect: hits, spells, enfeebles, cures, buffs'},
        })
        local left, right = {}, {}
        for i, kd in ipairs(G.HIT_KINDS) do
            local line = pick(kd[1], kd[2])
            if i <= 7 then left[#left + 1] = line else right[#right + 1] = line end
        end
        part(p, L1, y, WD, 'Match The Attack: Weapons And More', left)
        local y2 = part(p, L2, Y0, WD, 'Match The Attack: Magic', right)
        -- the preview: a bar taking hits with the effects picked here (the one under the mouse, or each in turn)
        W.pv_rows = {}
        for i = 1, #left do W.pv_rows['Match The Attack: Weapons And More' .. i] = G.HIT_KINDS[i][1] end
        for i = 1, #right do W.pv_rows['Match The Attack: Magic' .. i] = G.HIT_KINDS[7 + i][1] end
        local ph = W.PAGE - 76 - y2
        card(p, L2, y2 - 6, WD, ph, nil)
        p.hole(L2 + 6, y2, WD - 12, ph - 12)            -- (1.81: always; a list over it is covered by G.preview, not by remaking the window)
        W.pv_card = V.mix(p.bg, p.bcol, 0.05)
        W.pv = {x = L2 + 6, y = y2, w = WD - 12, h = ph - 12}
        W.pv_rows['How The HP Comes Off1'] = 'any'
    end
    local function moments_page(p)
        if type(st.moments) ~= 'table' then st.moments = {} end
        local mo = st.moments
        local rows = {
            {'s', mo, 'noeffect', 'No Effect', 'Grey No Effect shakes in the middle of the bar', true},
            {'s', mo, 'resist', 'Resists', 'A Resist bounces off the bar', true},
            {'s', mo, 'miss', 'Misses And Evades', 'A whoosh across, and bars over heads wobble', true},
            {'s', mo, 'guard', 'Parry, Block And Counter', 'A small mark and the word at the bar\'s end', true},
            {'s', mo, 'shield', 'Stoneskin And Phalanx', 'Stoneskin: the bar turns to stone and holds. Phalanx: a blue barrier softens the hit', true},
            {'s', mo, 'kill', 'Killing Blow', 'The bar bursts; bigger and gold on a notorious monster', true},
            {'s', mo, 'stamp', 'Enfeebles Landing', "The spell's own effect, then its icon stamps on where the HP ends", true},
            {'s', mo, 'cure', 'Cures', 'The bar glows green with sparkles', true},
            {'s', mo, 'song', 'Songs', 'The bar glows pink with little notes', true},
            {'s', mo, 'buff', 'Buffs Landing', "The spell's own effect, then a soft blue glow", true},
            {'d', 'Blue Magic Moves', {
                {'off', 'Off', 'No Blue Magic moves on the bars over heads'},
                {'target', 'On Who It Lands On', 'Sudden Lunge on a monster: on its bar. Cocoon, or a party member\'s spell on you: on yours'},
                {'caster', 'Over The Caster', 'On the bar of whoever cast it (you or a party member), whoever it was cast on'}},
                D.blu_mode(), function(v) mo.blu_mode = v; mo.blu_caster = v ~= 'off' end,
                'Blue Magic moves (from AzureBook) on the bars over heads'},
        }
        part(p, L1, Y0, WD, 'Moments On The Bars', rows)
        W.pv_rows = {}
        for i, kk in ipairs({'noeffect', 'resist', 'miss', 'guard', 'shield', 'kill', 'stamp', 'cure', 'song', 'buff'}) do W.pv_rows['Moments On The Bars' .. i] = kk end
        card(p, L2, Y0, WD, W.PAGE - 76 - Y0, 'Preview')
        p.hole(L2 + 6, Y0 + 30, WD - 12, W.PAGE - 76 - Y0 - 42)
        W.pv = {x = L2 + 6, y = Y0 + 30, w = WD - 12, h = W.PAGE - 76 - Y0 - 42}
    end
    local function aggro_page(p)
        local a = st.aggro
        local y = part(p, L1, Y0, WD, 'Aggro List', {
            {'s', a, 'show', 'Show It', 'Every monster on you, your party or alliance, and who it\'s on'},
            {'s', a, 'jobs', 'Their Jobs'},
            {'s', a, 'bg', 'Background'},
            {'d', 'Grows', {{'down', 'Down'}, {'up', 'Up'}}, a.grow, function(v) D.aggro_grow(v) end, 'It stays where it is when you change this'},
            {'n', 'At Most', tostring(a.max), num(a, 'max', -1, 1, 15), num(a, 'max', 1, 1, 15), 'Monsters shown. The rest are counted under the list'},
            size(a), width(a),
        })
        y = part(p, L2, Y0, WD, 'Monsters\' jobs', {
            {'d', 'Where', {{'dynamis', 'Only In Dynamis'}, {'all', 'Dynamis, Orbs, Trials', 'Dynamis - Divergence, some orb battlefields and Master Trials'}, {'every', 'Every Monster', 'Every monster BG Wiki or FFXIclopedia lists a job for, anywhere'}}, st.job_where, function(v) st.job_where = v; O.mlist_t = -1e9 end, 'Every Monster: from BG Wiki and FFXIclopedia, about 5,000 of them'},
            {'s', st, 'jobs', 'After The Target\'s Name'},
            {'s', a, 'jobs', 'In The Aggro List'},
            {'s', st.over, 'jobs', 'Next To HP Bars Over Heads', 'Needs Over heads on'},
            {'s', st.over, 'jobs_all', 'Over Ones With No Bar Too'},
        })
        local facts, verdict = D.aggro.report()
        card(p, L2, y, WD, 106, 'Who Each Monster Is On')
        local yy = y + 34
        for _, t in ipairs(V.wrap('Now: ' .. verdict .. '.', 8.5, WD - 28, 2)) do p.lab(L2 + 12, yy, t, 8.5, D.aggro.source() and C.GREEN or p.soft); yy = yy + 14 end
        for _, t in ipairs(V.wrap(facts, 8, WD - 28, 3)) do p.lab(L2 + 12, yy, t, 8, C.GREY); yy = yy + 13 end
    end
    -- (1.92.49) the Font tab: every font as a tile, its name written in that font (those words are Libra's own texts,
    -- laid over the tiles by G.font_tab: the window's words all share one font), and a sample in the one you use
    function G.font_on(f)
        local cur = (st.font or 'Arial'):lower()
        return cur == f:lower() or (f == 'Trebuchet MS' and cur == 'trebuchet')
    end
    function G.font_page(p)
        local now_name = st.font or 'Arial'
        for _, f in ipairs(G.FONTS) do if G.font_on(f[1]) then now_name = f[2] end end
        card(p, L1, Y0, 616, 92, 'Your Font: ' .. now_name)
        local y0 = Y0 + 104
        for i, f in ipairs(G.FONTS) do
            local c, r = (i - 1) % 3, math.floor((i - 1) / 3)
            local x, y = L1 + c * 206, y0 + r * 38
            local name, on = 'font_' .. i, G.font_on(f[1])
            local hot = p.hover == name
            p.fill(x, y, 200, 34, on and C.GOLD or hot and p.bcol or p.edge); p.fill(x, y, 200, 34, hot and p.hov or p.tile, 1)
            p.hit(x, y, 200, 34, name, function()
                if not G.font_on(f[1]) then G.snd(false); G.set_font(f[1]) end
            end, f[3] or ('Use ' .. f[2] .. ' for all of Libra\'s words and numbers'))
        end
        local ye = y0 + math.ceil(#G.FONTS / 3) * 38 + 6
        p.lab(L1 + 2, ye + 6, 'Any other font installed in Windows:  //libra font <its name>', 8.5, p.soft)
        G.FT_AT = {y0 = y0 + W.DY, sample_y = Y0 + 30 + W.DY}
    end
    W.part_lines = {}
    function W.content(p)
        W.part_lines, W.wheel, W.alts = {}, nil, {}
        local w = p.w
        p.lab(14, 16, 'Libra', 12, C.GOLD)
        p.lab(60, 17.5, _addon.version, 8.5, C.GREY)
        p.lab(w / 2, 17, D.demo and 'Demo: made-up targets and names' or 'Samples show while this is open', 8.5, D.demo and C.TEAL or C.DIM, 'c')
        local hot = p.hover == 'x'
        p.fill(w - 34, 5, 28, 22, hot and C.RED or p.edge); p.fill(w - 34, 5, 28, 22, hot and {120, 30, 34} or p.tile, 1)
        p.lab(w - 20, 15, 'x', 11, C.WHITE, 'c'); p.hit(w - 40, 1, 39, 30, 'x', function() W.close() end, 'Close (Esc does it too)')
        local own = O.own and O.own.page                      -- (overname.lua's page)
        local rows = {{{'basics', 'Basics'}, {'target', 'Target'}, {'bars', 'Look'}, {'heads', 'Over Heads'}, {'aggro', 'Aggro'}, {'font', 'Font'}}, {{'effects', 'Hit Effects'}, {'moments', 'Moments'}}}
        if own then table.insert(rows[1], 5, {'own', O.own.tab}) end
        if O.ground then
            table.insert(rows[2], {'rings', 'Rings'})
            if O.ground.shields then table.insert(rows[2], {'shields', 'Shields'}); table.insert(rows[2], {'kills', 'Kills'}) end
            if D.sets then table.insert(rows[2], {'sets', 'Sets'}) end
        end
        if not O.basics then table.remove(rows[1], 1); if W.tab == 'basics' then W.tab = 'target' end end
        for k, l in ipairs(rows) do
            local tw = 616 / #l
            for i, t in ipairs(l) do
                local on = W.tab == t[1]
                p.button(12 + (i - 1) * tw, 36 + (k - 1) * 27, tw - 3, 24, 'tab_' .. t[1], t[2], function() W.tab, W.drop = t[1], nil end, on, on and C.GOLD or nil, nil, 8.5)
            end
        end
        W.DY = 26                                        -- the page itself, under the two rows
        W.HEIGHT = W.PAGE + W.DY
        local p0 = p
        do
            local q, d = {}, W.DY
            for k, v in pairs(p0) do q[k] = v end
            for _, k in ipairs({'fill', 'lab', 'hit', 'button', 'meter', 'hole', 'cover'}) do local f = p0[k]; q[k] = function(x, y, ...) return f(x, y + d, ...) end end
            function q.icon(x, y, sz, id, back, dim, cell) if cell and cell[6] then cell[6] = cell[6] + d end return p0.icon(x, y + d, sz, id, back, dim, cell) end
            p = q
        end
        if W.tab ~= 'effects' and W.tab ~= 'moments' then W.pv = nil end
        ;(({basics = O.basics and function(q) O.basics.page(q, {card = card, choices = choices, drop = drop, stepper = stepper, cut = V.cut, changed = changed, L1 = L1}) end, target = target_page, bars = bars_page, heads = head_page, effects = effects_page, moments = moments_page, aggro = aggro_page, font = G.font_page, [({shields = 'shields', kills = 'kills', sets = 'sets'})[W.tab] or 'rings'] = O.ground and function(q) O.ground.page(q, {part = part, card = card, choices = choices, drop = drop, line = A.line, cut = V.cut, changed = changed, L1 = L1, L2 = L2, WD = WD}) end, own = own and function(q) own(q, {part = part, card = card, drop = drop, choices = choices, cut = V.cut, changed = changed, L1 = L1, L2 = L2, WD = WD, Y0 = Y0}) end})[W.tab] or target_page)(p)
        p, W.DY = p0, 0
        local y = W.HEIGHT - 58                  -- (1.92.54) the buttons sit at the bottom, whatever the height
        p.button(12, y, 130, 24, 'demo', D.demo and 'Demo: on' or 'Demo', function() windower.send_command('libra demo') end, D.demo, nil, 'Made-up targets and names, to try things out or for pictures')
        p.button(148, y, 290, 24, 'sync', 'Copy To My Other Characters', function() windower.send_command('libra sync') end, false, nil, 'Everything here. What each one has learned stays its own')
        local again = sure and os.clock() - sure < 4
        p.button(444, y, 184, 24, 'reset', again and 'Sure? Click Again' or 'Reset Places And Sizes', function()
            if sure and os.clock() - sure < 4 then sure = nil; windower.send_command('libra reset') else sure = os.clock() end
        end, again, C.RED)
        W.foot = 'Drag to move.  Ctrl + mouse wheel: size.'
        W.DY = 26
        do local q = {}; for k, v in pairs(p0) do q[k] = v end for _, k in ipairs({'fill', 'lab', 'hit', 'cover'}) do local f = p0[k]; q[k] = function(x, y, ...) return f(x, y + 26, ...) end end drop_list(q) end
        return W.HEIGHT
    end
end

----------------------------------------------------------------------------- mouse: drag any time, Ctrl + wheel resizes
local M = {ctrl = false, press = nil, drag = nil, dirty = false}
local function inside(g, x, y) return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
-- which way the aggro list grows; it stays where it is when that changes
function D.aggro_grow(v)
    local g = D.aggro.box.geo
    if g and v ~= st.aggro.grow then st.aggro.y = v == 'up' and g.y + g.h or g.y end
    st.aggro.grow = v
end
local function box_at_mouse(x, y)
    if inside(BOX.tact.geo, x, y) and not (st.lock_target and not W.open) then return BOX.tact end    -- (1.92.59) on its own, over the rest
    for _, k in ipairs(ORDER) do
        local b = BOX[k]
        if inside(b.geo, x, y) and not (k == 'target' and st.lock_target and not W.open) then return b end   -- locked: not grabbable (except in the settings)
    end
    if inside(BOX.aggro.geo, x, y) then return BOX.aggro end
end
windower.register_event('mouse', require('ontop').wrap(function(t, x, y, delta, blocked)
    if O.own then O.own.mx, O.own.my = x, y end
    if O.own and O.own.card_click and (t == 1 and not blocked or t == 2) and O.own.card_click(t, x, y) then return true end
    if t == 0 and not M.press and not O.drag and not O.tdrag and not W.open and not (O.own and O.own.grab) then return end      -- a plain mouse move costs nothing
    if not st then return end
    -- the window first: nothing under it gets its clicks or wheel
    if W.open and W.geo then
        if W.drag then
            if t == 0 then
                if not W.ghosting and (math.abs(x - W.drag.x0) > 3 or math.abs(y - W.drag.y0) > 3) then W.ghost_on() end
                if W.ghosting then W.ghost_move(x - W.drag.dx, y - W.drag.dy) end
            elseif t == 2 then
                local moved = W.ghosting
                W.drag = nil
                if moved then W.ghost_off(); S.save() end
            end
            return true
        end
        if t == 2 and W.press then
            local was, h = W.press, W.hit(x, y)
            W.press = nil
            if h and h.name == was and h.act then W.dirty = true; h.act() end
            return true
        end
        if inside(W.geo, x, y) then
            local h = W.hit(x, y)
            if t == 0 then
                local name = h and h.name or 'window'
                if name ~= W.hover then W.hover = name; W.dirty = true end
                return true
            elseif t == 1 or t == 3 then
                if W.drop and not (h and h.name:find('^drop_')) and not (h and h.name == W.drop.name) then   -- a click beside an open list closes it
                    W.drop = nil; W.dirty = true
                elseif h and h.act then W.press = h.name
                elseif not (h and h.name == 'drop_back') then W.drag = {dx = x - W.geo.x, dy = y - W.geo.y, x0 = x, y0 = y} end    -- not on a button: move the window
            elseif t == 10 and M.ctrl then
                local n = U.clamp(U.round((st.win.scale + (delta > 0 and 0.05 or -0.05)) * 100) / 100, 0.6, 2)
                if n ~= st.win.scale then st.win.x, st.win.y, st.win.scale = W.geo.x, W.geo.y, n; S.later(); W.dirty = true end
            elseif t == 10 and W.wheel and not W.drop then W.wheel(delta > 0 and -1 or 1)      -- (a page of pictures: the next, the last)
            elseif t == 4 then
                if W.drop then W.drop = nil; W.dirty = true elseif h and W.alts and W.alts[h.name] then W.dirty = true; W.alts[h.name]()     -- (its own options)
                else W.close() end
            end
            return true
        end
        if t == 0 and W.hover then W.hover = nil; W.dirty = true end
    end
    if W.open and D.ground and D.ground.mouse and (D.ground.grabbed() or not blocked) and D.ground.mouse(t, x, y, delta, M.ctrl) then W.dirty = true; return true end      -- (an effect, dragged to where you want it)
    if O.own and O.own.mouse and (O.own.grab or not blocked and (not st.locked or W.open) and not M.press and not O.drag and not O.tdrag and not box_at_mouse(x, y)) then
        if O.own.mouse(t, x, y, delta, M.ctrl) then W.dirty = true; return true end
    end
    if O.tdrag or (t == 1 and not blocked and O.over_at(x, y) and not box_at_mouse(x, y)) then return O.tinfo_mouse(t, x, y) end   -- (1.96)
    if O.drag or (t == 1 and O.place and not blocked and st.show_over and st.over.below) then
        if O.over_drag(t, x, y) then return true end
    end
    if t == 0 and not M.press then return end
    if t == 0 then
        if not M.drag and (math.abs(x - M.press.x) > 3 or math.abs(y - M.press.y) > 3) then
            M.drag = {dx = M.press.x - M.press.gx, dy = M.press.y - M.press.gy}
        end
        if M.drag then
            local bs = bset(M.press.box)
            bs.x, bs.y = x - M.drag.dx, y - M.drag.dy + (M.press.box.up or 0)
            M.dirty = true
        end
        return true
    end
    if t == 2 and M.press then
        local was, dragged = M.press, M.drag
        M.press, M.drag = nil, nil
        if dragged and was.box.geo then
            local bs = bset(was.box)
            bs.x, bs.y = was.box.geo.x, was.box.geo.y + (was.box.up or 0)
            S.save()
        end
        return true
    end
    if blocked then return end
    -- Ctrl + wheel over an overhead bar: all of them bigger / smaller
    if t == 10 and M.ctrl and st.show_over and (O.at(x, y) or O.over_at(x, y) and not box_at_mouse(x, y)) then
        st.over.scale = U.clamp(st.over.scale + (delta > 0 and 0.05 or -0.05), 0.5, 2.5)
        S.later()
        return true
    end
    local b = box_at_mouse(x, y)
    if not b then return end
    if t == 1 then
        if st.locked and not W.open then return end            -- locked, unless the settings are open
        M.press = {x = x, y = y, gx = b.geo.x, gy = b.geo.y, box = b}
        return true
    elseif t == 10 and M.ctrl then
        local bs = bset(b)
        local n = U.clamp(bs.scale + (delta > 0 and 0.05 or -0.05), 0.4, 2.5)
        if n ~= bs.scale then bs.scale = n; S.later(); M.dirty = true end
        return true
    end
end, {   -- ontop.lua: clicks stay with the window in use, not whatever is under it
    windows = function()                         -- the settings, and the quest card
        if not st then return nil end
        local a, b = W.open and W.revealed and W.geo or nil, O.own and O.own.card_where and O.own.card_where() or nil
        return a and {a, b} or b and {b} or nil
    end,
    panel = function(x, y) return st and (box_at_mouse(x, y) ~= nil or O.over_at(x, y) or O.own and O.own.card_on and O.own.card_on(x, y) or O.own and O.own.over and (not st.locked or W.open) and O.own.over(x, y) or (O.place and st.show_over and st.over.below and O.at(x, y) ~= nil)) end,
    busy = function() return W.drag or M.press or O.drag or O.tdrag or O.own and O.own.grab end,
    first = function(x, y) return st and W.open and W.geo and W.revealed and y < W.geo.y + W.TITLE * (W.k or 1) and inside(W.geo, x, y) end,   -- its title bar and x: always ours
    raise = function() W.raise() end,
}))
windower.register_event('postrender', function() if st and W.open then W.after_draw(os.clock(), function() end) end end)
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then
        M.ctrl = down
    end
    if O.place and not W.open and dik == 1 and down then O.place_mode(false); return true end     -- (1.88) Esc: done placing bars
    if W.open and dik == 1 and down then                                 -- Esc closes the open list, then the window
        if W.drop then W.drop = nil; W.dirty = true else W.close() end
        return true
    end
end)

local last = {draw = 0, tick = 0, extract = 0}
-- moments left on a bar that's gone: tidied away
windower.register_event('prerender', function() if next(G.MARK_HOLD) then G.marks_sweep(os.clock()) end end)
-- (1.80) the Over Heads page's icon picker: which buffs (and debuffs) show over heads, chosen by their icons.
-- Gold frame: shown. Click one to add or take it away (with the junction / removal sounds).
O.BUFF_MODES = {{'picked', 'Only My Picks'}, {'watched', 'Usual Ones + My Picks'}, {'buffbar', 'BuffBar Big + My Picks'},
    {'all', 'All Buffs'}, {'off', 'No Buffs'}}
function O.picker_page(p, card, part, drop, L1, L2, WD, Y0)
    local C = W.C                                   -- (the window's colours)
    local o = st.over
    if type(o.watch) ~= 'table' then o.watch = {} end
    if type(o.no_fx) ~= 'table' then o.no_fx = {} end
    local tab = W.pick_tab or 'buffs'
    card(p, L1, Y0, 616, 364, tab == 'buffs' and 'Buffs Over Heads' or tab == 'mbuffs' and 'Monster Buffs' or 'Debuffs Over Heads')
    p.button(L1 + 616 - 96, Y0 + 6, 84, 22, 'pick_done', 'Done', function() G.snd(false); W.picker = nil; W.dirty = true end, false, C.GOLD, 'Back to the Over Heads page', 9)
    for i, t in ipairs({{'buffs', 'Buffs'}, {'debuffs', 'Debuffs'}, {'mbuffs', 'Monster Buffs'}}) do
        local on = tab == t[1]
        p.button(L1 + 160 + (i - 1) * 104, Y0 + 6, 100, 22, 'pick_tab_' .. t[1], t[2], function() W.pick_tab = t[1]; W.dirty = true end, on, on and C.GOLD or nil, nil, 9)
    end
    local list, words = {}, ''
    if tab == 'buffs' then
        p.lab(L1 + 12, Y0 + 46, 'Show', 9, p.soft)
        drop(p, L1 + 60, Y0 + 36, 200, 'pick_mode', O.BUFF_MODES, o.buff_mode or 'watched', function(v) o.buff_mode = v; S.later(); O.last_watch = -1e9 end, 'Which buffs show over heads', 1)
        local seen, have = {}, O.watched()
        local function add(id) if id and not seen[id] then seen[id] = true; list[#list + 1] = id end end
        for _, n in ipairs(O.PICK_BUFFS) do add(O.buff_id(n)) end
        for id in pairs(o.watch) do add(id) end
        local d = BB.get()
        for id in pairs(d and d.bigset or {}) do add(id) end
        local mode = o.buff_mode or 'watched'
        words = mode == 'all' and 'All buffs show now. Gold ones come first.' or mode == 'off' and 'No buffs show now (debuffs still do).'
            or mode == 'buffbar' and 'Gold: shown (your picks, and the ones BuffBar shows big). Click to add or take away.'
            or mode == 'watched' and 'Gold: shown (your picks and the usual ones). Click to add or take away.'
            or 'Gold: shown. Click to add or take away.'
        W.pick_on = function(id) return have[id] and true or false end
    elseif tab == 'mbuffs' then
        if type(o.no_mbuff) ~= 'table' then o.no_mbuff = {} end
        local seen = {}
        for _, id in ipairs({33, 40, 41, 42, 43, 36, 37, 39, 116, 34, 35, 38, 173}) do seen[id] = true end       -- (the usual spells)
        for _, m in pairs(D.mob_moves()) do for id in pairs(m) do seen[id] = true end end
        for id in pairs(o.no_mbuff) do seen[id] = true end
        for id in pairs(seen) do if res.buffs[id] then list[#list + 1] = id end end
        table.sort(list)
        words = 'Gold: shows on monsters that have it, over them and on the target bar. Click to hide or show again.'
        W.pick_on = D.mbuff_on
    else
        local seen = {}
        for _, id in ipairs(O.OVER_FX) do
            local r = res.buffs[id]
            local n = r and (r.en or r.english) or ''
            if not seen[id] and not (id > 386 and id < 401) and not (id > 448 and id < 453) then seen[id] = true; list[#list + 1] = id end
        end
        words = 'Gold: shows over heads when they have it. Click to hide or show again. (Steps: their first level stands for all five.)'
        W.pick_on = function(id) return not o.no_fx[id] end
    end
    p.lab(L1 + 12, Y0 + 350, words, 8.5, p.soft)
    local cols, cell = 17, 35
    local x0, y0 = L1 + 10, Y0 + (tab == 'buffs' and 70 or 40)
    for i, id in ipairs(list) do
        local cx, cy = x0 + ((i - 1) % cols) * cell, y0 + math.floor((i - 1) / cols) * cell
        if cy + cell > Y0 + 340 then break end
        local on = W.pick_on(id)
        local path = R.icon(id, tab == 'debuffs')
        local r = res.buffs[id]
        local name = r and (r.en or r.english) or ('Buff ' .. id)
        local hot = p.hover == 'pick_' .. id                -- (1.92.8) under the mouse: a white frame
        if path then p.icon(cx + 5, cy + 5, 24, path, nil, not on, {32, 32, hot and {255, 255, 255} or on and C.GOLD or p.edge}) end
        p.hit(cx, cy, 34, 34, 'pick_' .. id, function()
            if tab == 'buffs' then
                local now_on = W.pick_on(id)
                local mode = o.buff_mode or 'watched'
                if now_on and not o.watch[id] and (mode == 'watched' or mode == 'buffbar') then
                    -- one of the usual ones (or BuffBar's) taken away: everything else shown stays, as your own picks
                    for b in pairs(O.watched()) do o.watch[b] = true end
                    o.buff_mode = 'picked'
                end
                if now_on then o.watch[id] = nil else o.watch[id] = true end
                if mode == 'off' or mode == 'all' then o.buff_mode = 'picked' end
                G.snd(now_on)
            elseif tab == 'mbuffs' then
                local now_on = D.mbuff_on(id)
                o.no_mbuff[id] = now_on or nil
                G.snd(now_on); G.dirty = true
            else
                local now_on = not o.no_fx[id]
                o.no_fx[id] = now_on or nil
                G.snd(now_on)
            end
            S.later(); O.last_watch = -1e9; W.dirty = true      -- (1.92.8) saved a moment later, not on every click
        end, name .. (on and '  (shown)' or ''))
    end
end

-- the Hit Effects preview in the settings window (only while that tab is showing)
windower.register_event('prerender', function()
    if W and (W.open or G.pv_was) then G.pv_was = W.open; G.preview(os.clock()); G.style_preview(os.clock()); G.monster_preview(os.clock()); G.font_preview(os.clock()); G.font_tab(os.clock()) end
end)

-- the game's equipment menu: while it's open, the buff lists step aside (on the target bar and over heads). Its name is
-- read with BuffBar's little helper (BuffBar/libs/_BuffMenu*.dll), the same one BuffBar uses for the buff menu.
G.menu_t = 0
function G.menu_dll()
    if G.mdll ~= nil then return G.mdll or nil end
    G.mdll = false
    local p = (PATH:gsub('\\', '/')) .. '../BuffBar/libs/?.dll'
    package.cpath = package.cpath .. ';' .. p
    for _, n in ipairs({'_BuffMenu2', '_BuffMenu1'}) do
        local ok, m = pcall(require, n)
        if ok and type(m) == 'table' and m.name then G.mdll = m; break end
    end
    return G.mdll or nil
end
windower.register_event('prerender', function()
    local now = os.clock()
    if now - G.menu_t < 0.15 then return end
    G.menu_t = now
    local m = G.menu_dll()
    if not m then return end
    local ok, name = pcall(m.name)
    name = ok and type(name) == 'string' and name or ''
    local open = name:find('equip') ~= nil and not name:find('blu')      -- (the Blue Magic set menu is "bluequip")
    if open ~= (G.equip_open or false) then G.equip_open = open or nil; G.dirty = true; if W then W.dirty = true end; O.last_watch = -1e9 end
end)

windower.register_event('prerender', function()
    if next(D.fxq) then D.next_fx(os.clock()) end
    if W.open and st then
        local now = os.clock()
        -- its texts are made after the screen is drawn (below); if Windower never says it has, then here
        W.waited = (W.posts or 0) > 0 and 0 or (W.waited or 0) + 1
        if W.waited > 30 then W.posts = 0; W.after_draw(now, function() end); W.posts = 0 end
        if W.objs then
            W.align(now)
            if G.raised > (W.made_at or 0) and G.raised ~= W.seen_raise and W.revealed and not W.drag and not W.press and not W.new and not W.staged and not BOX.target.fresh then
                W.seen_raise = G.raised; if W.under_bar() then W.raise() end                  -- the target bar was made again, over the window: back on top
            end
            if W.dirty and not W.drag and now - (W.drawn_at or 0) >= 0.05 then W.drawn_at = now; W.layout() end
        end
    end
    G.watch_windows(os.clock())
    if st and st.show_over and O.eyes then                -- your target teaches its height every 2 seconds
        local now = os.clock()
        if not O.learn_tt or now - O.learn_tt > 2 then
            O.learn_tt = now
            local tg = windower.ffxi.get_mob_by_target('t')
            if tg then O.learn(tg) end
        end
        -- and idle monsters close by, a few each time (their idle height puts HP bars and marks at the name,
        -- even on kinds whose box grows a lot when they fight, like tigers)
        if (st.over.mob_bars or st.over.jobs or st.over.tinfo) and (not O.learn_near_t or now - O.learn_near_t > 3) then
            O.learn_near_t = now
            local n = 0
            for _, mb in pairs(O.mob_array(now)) do       -- (1.92.35) the shared list
                if n >= 4 then break end
                if mb.spawn_type == 16 and mb.status == 0 and mb.valid_target and (mb.distance or 1e9) < 25 * 25 then
                    local ks = mb.name and mb.name:lower()
                    if ks and not (st.over.idle_h and st.over.idle_h[ks]) and not O.made_race(mb.index) then O.learn(mb); n = n + 1 end
                end
            end
        end
    end
    -- (1.92.42) learned heights are saved out of combat only, at most once a minute (and when Libra unloads, logs out or
    -- zones): saving the whole settings file every 10 s mid-fight froze the game for a moment after nearly every cast
    if O.learn_dirty then
        local now = os.clock()
        local p = (not O.learn_t or now - O.learn_t > 60) and now - (D.fight_t or -1e9) > 15 and windower.ffxi.get_player()
        if p and p.status ~= 1 then O.learn_t = now; O.learn_dirty = false; S.save() end
    end
    if not st then return end
    local now = os.clock()
    if now - last.tick >= 1 then last.tick = now; D.expire(now) end
    -- quicker while something is moving (a cast filling up, a drag)
    local busy = M.drag or D.demo or G.popping or BOX.target.fresh
    G.popping = false
    local every = busy and 0.03 or 0.1
    if G.dirty then G.dirty = nil; M.dirty = true end
    if (M.dirty and now - last.draw >= 0.03) or now - last.draw >= every then
        M.dirty = false; last.draw = now; last.self = now
        G.draw(now)
    elseif D.acts[D.me_id] and now - (last.self or 0) >= 0.03 then
        last.self = now
        G.draw_self_only(now)                             -- a cast filling, the silver lockout: just that bar
    end
    if O.ground then
        local ok, why = pcall(O.ground.frame, now)
        if not ok then pcall(O.ground.stop); O.ground, D.ground, D.away = nil, nil, nil; msg('Rings and shadows stopped: ' .. tostring(why)) end
    end
    O.points_say(st.show_over and st.over.points and O.eyes and true or false, now)
    if st.show_over then
        O.draw(now)                                       -- every frame: heads move with the camera
    end
    local PF = LIBRA_PERF
    if PF.on then
        PF.frames = PF.frames + 1
        -- (1.92.39) frame times split into "the 2 s after you start a cast" and the rest, to measure a casting dip
        if PF.lastf then
            local dt = now - PF.lastf
            if PF.cast_until and now <= PF.cast_until then PF.cw_t, PF.cw_n = PF.cw_t + dt, PF.cw_n + 1; if dt > PF.cw_max then PF.cw_max = dt end
            else PF.ot_t, PF.ot_n = PF.ot_t + dt, PF.ot_n + 1; if dt > PF.ot_max then PF.ot_max = dt end end
        end
        -- (1.92.41) the slowest frames, with what Libra did in the frame before (that's what was drawn in it)
        if PF.lastf then
            local dt = now - PF.lastf
            local rec = {dt, PF.p_new or 0, PF.p_path or 0, PF.p_chg or 0, now - (PF.t0 or now)}
            local sl = PF.slow
            if #sl < 5 then sl[#sl + 1] = rec; table.sort(sl, function(x, y) return x[1] > y[1] end)
            elseif dt > sl[5][1] then sl[5] = rec; table.sort(sl, function(x, y) return x[1] > y[1] end) end
        end
        PF.p_new, PF.p_path, PF.p_chg = PF.f_new or 0, PF.f_path or 0, (PF.prims or 0) + (PF.texts or 0) - (PF.chg0 or 0)
        PF.f_new, PF.f_path, PF.chg0 = 0, 0, (PF.prims or 0) + (PF.texts or 0)
        PF.lastf = now
        if now >= PF.till then
            PF.on = false
            for _, o in ipairs(PF.orig or {}) do o[1][o[2]] = o[3] end     -- (1.92.23) the timed functions put back
            PF.orig = nil
            local list = {}
            for k, v in pairs(PF.t) do list[#list + 1] = {k, v} end
            table.sort(list, function(a, b) return a[2] > b[2] end)
            local total = 0
            for _, e in ipairs(list) do if not e[1]:find('%.') then total = total + e[2] end end      -- (events only: functions are inside them)
            local f = math.max(PF.frames, 1)
            local lines = {}                              -- (1.92.29) also saved to data/perf_<name>.txt, for //send @all libra perf
            local function out(t) msg(t); lines[#lines + 1] = t end
            out(('Perf: %d frames in %.0f s (%.0f fps). Libra used %.2f ms a frame in all. Pictures on screen: %d.'):format(
                f, PF.secs, f / PF.secs, total * 1000 / f, images._libra_vis or 0))
            for i = 1, math.min(6, #list) do
                out(('  %.2f ms a frame - %s, %d calls'):format(list[i][2] * 1000 / f, list[i][1], PF.c[list[i][1]] or 0))
            end
            local own = {}
            for k2, v in pairs(PF.self or {}) do own[#own + 1] = {k2, v} end
            table.sort(own, function(a, b) return a[2] > b[2] end)
            out(('Own time (without what they call). Changes sent to Windower: %.0f pictures, %.0f texts a frame.'):format(
                (PF.prims or 0) / f, (PF.texts or 0) / f))
            for i = 1, math.min(10, #own) do
                out(('  %.2f ms a frame - %s, %d calls'):format(own[i][2] * 1000 / f, own[i][1], PF.c[own[i][1]] or 0))
            end
            local sets = 0; for _, list in pairs(G.AN or {}) do sets = sets + #list end
            if PF.casts > 0 and PF.cw_t > 0 then
                out(('Casting: %d cast%s. FPS in the 2 s after each cast start: %.0f (slowest frame %.0f ms). Rest of the time: %.0f FPS (slowest frame %.0f ms).'):format(
                    PF.casts, PF.casts == 1 and '' or 's', PF.cw_n / PF.cw_t, PF.cw_max * 1000, PF.ot_t > 0 and PF.ot_n / PF.ot_t or 0, PF.ot_max * 1000))
            else out('Casting: no casts started during the sample.') end
            for i, r in ipairs(PF.slow or {}) do
                out(('Slow frame %d: %.0f ms at %.1f s. Libra just before: %d pictures made, %d picture files loaded, %d changes sent.'):format(
                    i, r[1] * 1000, r[5], r[2], r[3], r[4]))
            end
            out(('Pictures Libra holds: %d (%d animations loaded).'):format(images._libra_alive or 0, sets))
            out(('Settings: lite %s, bars over heads %s, effects %s, animation size %s.'):format(
                st.lite and 'on' or 'off', st.show_over and 'on' or 'off', tostring(st.chunk_fx), tostring(st.anim_size)))
            local fh = io.open(windower.addon_path .. 'data/perf_' .. tostring(me or 'unknown'):gsub('[^%w]', '') .. '.txt', 'w')
            if fh then fh:write(os.date('%Y-%m-%d %H:%M:%S') .. '\n' .. table.concat(lines, '\n') .. '\n'); fh:close() end
        end
    end
    if #R.queue > 0 and now - last.extract > 0.05 then last.extract = now; R.extract_next() end
    -- (1.92.43) a save asked for during a fight (learned cast times and debuff lengths ask after nearly every cast) waits
    -- until 15 s after the last action involving you: saving the whole settings file mid-fight froze the game each time
    if S.save_at and now >= S.save_at then
        local p = now - (D.fight_t or -1e9) <= 15 and true or windower.ffxi.get_player()
        if p == true or (p and p.status == 1) then S.save_at = now + 2
        else S.save_at = nil; S.save(); O.learn_dirty = false; O.learn_t = now end
    end
end)

----------------------------------------------------------------------------- start / stop
local function start(name)
    local p = windower.ffxi.get_player()
    me = name or (p and p.name)
    if not me then return end
    D.me_id = p and p.id
    S.load()
    if S.save_soon then S.save_soon = nil; S.save() end      -- (1.92.17) a one-time change made as it loaded: kept
    S.adopt_pending()                                     -- a sync made while this character was logged out
    R.pick()
    if windower.dir_exists(R.dir) then                    -- this window's unfinished icons
        for _, f in ipairs(windower.get_dir(R.dir) or {}) do
            if f:sub(-4) == '.tmp' and f:find('.' .. me .. '.', 1, true) then os.remove(R.dir .. f) end
        end
    end
    D.clear()
    D.zoning, D.demo = false, false
    G.build()
    if st.show_over then O.start() end
    M.dirty = true
    if S.hello then
        local more = S.hello == 'more'                   -- (Libra was here before these parts: its own settings stay)
        S.hello = nil
        coroutine.schedule(function()
            if not st then return end
            msg(more and 'New in Libra 2: names, rings, shields, kills and holograms drawn right in the game\'s world, some of them on to try. Your own settings stayed. //libra opens them all; Basics is the first page.'
                or 'Welcome! //libra opens the settings. Basics, the first page, has what most people change.')
            if D.sets then
                msg('Whole looks to try: //libra set final fantasy vii, or zantetsuken, moogle party, everything ... //libra set list names them all, or click them on the Sets page.')
                msg(more and 'Seen enough? //libra set back is what you had before you tried one, and //libra set names and bars only leaves the effects out.' or 'Seen enough? //libra set normal (or off) puts it back to how Libra starts.')
            end
        end, 6)
    end
end
local function stop()
    if O.pts_said then pcall(O.points_say, false, os.clock()) end
    if O.ground then O.ground.stop() end
    M.press, M.drag = nil, nil
    W.close(); W.destroy()
    if st then S.save() end
    G.destroy()
    O.stop(); O.destroy()
    st, me = nil, nil
end
-- (1.93.7) the game sends buffs only when they change, so after a reload they stayed empty until then: the last ones it sent are
-- read again, the party's for whoever is in it now
function D.restore_buffs()
    if not st then return end
    local own = windower.packets.last_incoming(0x063)
    if own then D.take_self(own) end
    local data = windower.packets.last_incoming(0x076)
    if data then
        local party, ids = windower.ffxi.get_party() or {}, {}
        for i = 1, 5 do
            local m = party['p' .. i]
            if m and m.mob and m.mob.id then ids[m.mob.id] = true end
        end
        D.take_party(data, ids)
    end
    M.dirty = true
end
windower.register_event('load', function()
    windower.send_command('alias scan input /ja "Libra" <t>')      -- (the Scholar's own Libra: //libra is this addon)
    if windower.ffxi.get_info().logged_in then start(); D.restore_buffs() end
end)
windower.register_event('login', function(name)
    coroutine.schedule(function() start(name) end, 2)
end)
windower.register_event('logout', stop)
windower.register_event('unload', stop)

-- DressUpPlus (a character shown as a monster) plays your weapon skills, job abilities and pet commands as monster moves: it sends the
-- game a copy of the message as a monster move (category 11) that still carries the real ability's number. Read as a monster move that
-- number is some other move. So the real one is remembered, and a copy like that is read as what it really was. When DressUpPlus held
-- the real one back (to show it later), Libra waits for the copy too, so the name comes when the move plays
D.real_acts = {}        -- actor id -> {cat, param, t, act, done}
local REAL_CATS = {[3] = true, [6] = true, [13] = true, [14] = true, [15] = true}
local function not_monster(id)
    local m = windower.ffxi.get_mob_by_id(id)
    return m and m.spawn_type ~= 16
end
-- the move DressUpPlus plays instead (its monster's own): the animation number it put in, named from DressUpPlus's monsters.lua
local DUP_NAMES, DUP_BY
local DUP_DIR = (windower.addon_path or ''):gsub('[/\\]+$', ''):gsub('[^/\\]+$', '') .. 'DressUpPlus/'
local function dup_zoo()
    if DUP_NAMES == nil then
        DUP_NAMES, DUP_BY = false, {}
        if windower.file_exists(DUP_DIR .. 'monsters.lua') then
            local t = S.read_table(DUP_DIR .. 'monsters.lua')                      -- (1.92.19) read as data only
            if type(t) == 'table' then
                if type(t.names) == 'table' then DUP_NAMES = t.names end
                for _, e in ipairs(type(t.list) == 'table' and t.list or {}) do      -- model number -> its shortest name, as DressUpPlus says it
                    if not DUP_BY[e[2]] or #e[1] < #DUP_BY[e[2]] then DUP_BY[e[2]] = e[1] end
                end
            end
        end
    end
end
-- your pets as DressUpPlus shows them: Libra calls them by that monster's name (the game, and so GearSwap, still knows the real one)
local DUP_ST = {t = -1e9}
local function dup_settings()
    local now = os.clock()
    if now - DUP_ST.t < 1 then return DUP_ST.st end
    DUP_ST.t, DUP_ST.st = now, nil
    if not me or not windower.file_exists(DUP_DIR .. 'data/' .. me .. '.lua') then return end
    local f = loadfile(DUP_DIR .. 'data/' .. me .. '.lua')
    if not f then return end
    setfenv(f, {})
    local ok, t = pcall(f)
    if ok and type(t) == 'table' then DUP_ST.st = t end
    return DUP_ST.st
end
D.dup_settings = dup_settings
local function is_pet(m)
D.is_pet = is_pet
    if not m or not m.index or m.spawn_type == 16 then return false end
    local party = windower.ffxi.get_party()
    for _, k in ipairs(ANON_KEYS) do                -- (you too: p0)
        local pm = party and party[k]
        if pm and pm.mob and pm.mob.pet_index and pm.mob.pet_index ~= 0 and pm.mob.pet_index == m.index then return true end
    end
    return false
end
function D.dup_pet_name(name, id)
    if not st or st.dup_names == false or not name or not id then return nil end
    local m = windower.ffxi.get_mob_by_id(id)
    if not is_pet(m) then return nil end
    local ds = dup_settings()
    if not ds or not ds.on or type(ds.looks) ~= 'table' then return nil end
    local who = '@~' .. name:lower():gsub('[^%w]', '')
    local look = ds.looks[who]
    if not look and not (type(ds.plain) == 'table' and ds.plain[who]) then look = ds.looks['@~'] end
    if type(look) ~= 'string' or look == '' then return nil end
    for k, v in pairs(type(ds.sets) == 'table' and ds.sets or {}) do if v == look then return k end end      -- a look you saved and named
    local n = tonumber(look:match('^m(%d+)$'))
    if not n then return nil end                     -- (dressed in gear: still itself)
    dup_zoo()
    return DUP_BY[n]
end
local function dup_name(anim)
    if not anim or anim <= 0 then return end
    dup_zoo()
    local n = DUP_NAMES and DUP_NAMES[anim]
    return n and (n:gsub(' I(i+)$', function(i) return ' I' .. i:upper() end):gsub(' Iv$', ' IV')) or nil
end
local function first_anim(act)
    local t = act.targets and act.targets[1]
    local a = t and t.actions and t.actions[1]
    return a and a.animation
end
-- the name DressUpPlus says it showed (//libra dupmove): put on that one's line, whether the move came before or after the word
D.dup_said = {}
function D.apply_dup(id)
    local q, cur = D.dup_said[id], D.acts[id]
    if not q then return end
    local now = os.clock()
    if now - q.t > 4 then D.dup_said[id] = nil; return end
    if cur and (cur.done or cur.verb == 'readies') and math.abs((cur.start or 0) - q.t) < 4 then cur.text = q.name; D.dup_said[id] = nil; M.dirty = true end
end
local DUP_POSES = {[702] = true, [698] = true, [694] = true, [695] = true}      -- (1.92.3) DressUpPlus's E.POSE_FILE numbers
function D.take_action(act, injected, blocked)
    local who = act.actor_id
    if injected and act.category == 11 and not_monster(who) then act.dup_name = dup_name(first_anim(act)) end
    if not injected and REAL_CATS[act.category] and not_monster(who) then
        local q = {cat = act.category, param = act.param, t = os.clock(), act = act, done = not blocked}
        D.real_acts[who] = q
        if blocked then          -- held back: the copy shows it. If none comes, the real one after all
            coroutine.schedule(function() if not q.done then q.done = true; D.on_action(q.act); M.dirty = true end end, 3)
            return
        end
    elseif injected and act.category == 11 then
        local q = D.real_acts[who]
        if q and q.param == act.param and os.clock() - q.t < 10 then
            if q.done then return end               -- shown already: this is only DressUpPlus playing it once more
            q.done = true
            act.category, act.dup_name = q.cat, nil       -- (the real move's name, as in the log: a monster's animation number names different moves on different bodies)
        elseif not_monster(who) then                -- no real move behind it: one DressUpPlus plays by itself (//dup play), or one we can't name
            -- (1.92.3) DressUpPlus's cast poses (a twirl after a spell...) are played as moves never seen on these bodies (the Exoplates'
            -- Phase Shifts): only a motion, not something being done, so nothing is shown for them
            if DUP_POSES[first_anim(act)] then return end
            if act.dup_name then
                local t1 = act.targets and act.targets[1]
                D.set_act(who, act.dup_name, 'tp', t1 and short_name(t1.id, who), true, false, nil, nil, 11)
            end
            return
        end
    end
    D.on_action(act)
    if D.dup_said[who] then D.apply_dup(who) end
    local cur = act.dup_name and D.acts[who]
    if cur and cur.done then cur.text = act.dup_name end
end
windower.register_event('incoming chunk', function(id, data, modified, injected, blocked)
    if not st then return end
    if O.ground and (id == 0x00E or id == 0x00A or id == 0x00B or id == 0x029 or id == 0x0DD or id == 0x0DF) then O.ground.packet(id, data) end
    if (id == 0x02D or id == 0x029) and not injected then O.points_on(id, data) end
    if id == 0x037 or id == 0x00D or id == 0x00A then O.mount_on(id, data) end
    if id == 0x0F4 or id == 0x029 or id == 0x00E then O.LV.on_chunk(id, data) end      -- (1.93) monsters' levels
    if id == 0x028 then
        local ok, act = pcall(windower.packets.parse_action, data)
        if ok and act then
            D.take_action(act, injected, blocked); M.dirty = true
        end
    elseif id == 0x029 then
        D.on_message(data); M.dirty = true
    elseif id == 0x063 then
        D.take_self(data)
    elseif id == 0x076 then
        D.take_party(data); M.dirty = true
    elseif id == 0x00D or id == 0x037 or id == 0x051 then
        if id ~= 0x051 then O.take_icon(id, data) end
        -- a new look (gear, or DressUpPlus making them a monster): their height is read again, and the bars follow it at once
        local index = id == 0x00D and #data >= 0x0B and math.floor(data:byte(0x0B) / 0x10) % 2 == 1 and (data:byte(0x09) + data:byte(0x0A) * 256)
        if id == 0x051 then local me = windower.ffxi.get_mob_by_target('me'); index = me and me.index end
        if index then O.gh[index] = nil; O.last_watch = -1e9 end
    elseif id == 0x00E then
        D.aggro.on_update(data)
        -- an NPC / monster update: index at 0x08, what it carries at 0x0A (0x10 = its look), model at 0x32
        if #data >= 0x34 and math.floor(data:byte(0x0B) / 0x10) % 2 == 1 then
            local index = data:byte(0x09) + data:byte(0x0A) * 256
            local model = data:byte(0x33) + data:byte(0x34) * 256
            if index > 0 and model > 0 then O.model[index] = model; local kind = data:byte(0x31); O.plain[index] = kind == 0 or kind == 5 or kind == 6; O.made[index] = kind == 1 and data:byte(0x34) or nil end
        end
    elseif id == 0x00B then
        O.model, O.plain, O.exact, O.made, O.made_s = {}, {}, {}, {}, {}
        O.LV.clear()
        D.zoning = true; D.clear(); G.hide()
    elseif id == 0x00A then
        D.zoning = false
    end
end)
windower.register_event('zone change', function() O.race, O.trust, O.calm_h, O.real_h, O.gh, O.odd, O.size_of = {}, {}, {}, {}, {}, {}, {}      -- (the numbers they go by belong to others in the next area)
    O.place, O.drag, O.tdrag = nil, nil, nil; D.zoning = false; D.clear(); G.focus_set(nil); M.dirty = true
    if (O.learn_dirty or S.save_at) and st then O.learn_dirty = false; O.learn_t = os.clock(); S.save_at = nil; S.save() end end)     -- (1.92.42) learned heights kept
-- the target box always on top: Windower draws things in the order they were made, so each new target
-- makes the target box afresh (at most once a second), putting its name and bar above everything else
G.raised = 0
function G.raise()
    local b = BOX.target
    if b.fresh then return end                          -- still settling the last one
    G.raised = os.clock()
    b.old_ui = b.ui                                     -- stays up until the new one has loaded
    b.ui = new_ui(true)
    b.fresh = 3
    M.dirty = true
end
windower.register_event('target change', function(index)
    M.dirty = true
    if not st or index == 0 then return end
    if st.show_over and O.eyes then O.learn(windower.ffxi.get_mob_by_index(index)) end
    if st.over.tinfo then O.last_watch, O.mlist_t = -1e9, -1e9 end            -- (1.95) its head is looked for at once
    if st.show_target == false or os.clock() - G.raised < 1 then return end      -- (no target bar: nothing to make again)
    G.raise()
end)
-- Another addon's window opening or coming to the front (it says so through ontop.lua) is drawn over the
-- target bar; once a second Libra looks, and draws the bar again on top of it.
local OT = require('ontop')
G.raise_seen = 0
function G.watch_windows(now)
    if not st or not st.over_windows or st.windows == 'hide' then   -- an open window covers the bar's words (ontop.lua does that)
        if G.above and OT.below then OT.below(); G.above = nil end
        return
    end
    G.above = true
    if G.ww_t and now - G.ww_t < 1 then return end
    G.ww_t = now
    local name, t = OT.last_raise()
    if not (name and t) or t <= G.raise_seen then return end
    G.raise_seen = t
    if name ~= _addon.name and t > G.raised and BOX.target.ui then G.raise() end
end
-- 'hide': while the mouse is on another addon's window that the target bar overlaps, the bar steps aside
function G.under_window(b)
    if b.geo then b.last_geo = b.geo end                 -- where it was last drawn (hiding forgets geo)
    if not st or st.windows ~= 'hide' or not b.last_geo then return false end
    local n = OT.note()
    if not n or n.name == _addon.name then return false end
    local g = b.last_geo
    return g.x < n.x2 and g.x + g.w > n.x1 and g.y < n.y2 and g.y + g.h > n.y1
end

----------------------------------------------------------------------------- commands
local function help()
    msg('v' .. _addon.version .. ' - //libra ...')
    msg('  (drag any of its bars any time; Ctrl + mouse wheel over one: bigger / smaller)')
    msg('  setup        - the settings window')
    msg('  lock | unlock - the target bar fixed in place (no dragging or resizing)')
    msg('  windows under | top | hide - other addons\' windows cover the target bar, it goes over them, or all of it hides while you use one')
    msg('  theme <name> | next | prev   -  ' .. table.concat(theme_names, ' '))
    msg('  panel        - the theme background behind it on / off (off: like FocusTarget)')
    msg('  self | sub   - your actions bar / the sub target bar on / off')
    msg('  focus        - your target gets its own bar, whatever you target next (again: let it go); focus clear | on | off | title')
    msg('  overhead  - HP bars and + / - over heads on / off; overhead bars | self | names | fx | selffx | mobs  - each part')
    msg('  overhead lift <yalms> | moblift <yalms> | iconheight <pixels> | status')
    msg('  overhead moball | level | percent  - monsters\' bars: over every one close by, their level and difficulty, HP % inside')
    msg('  overhead mobbar under | over | up | down | left | right | reset  - where monsters\' HP bars go (or drag the one on your target)')
    msg('  overhead target [bar | under | name | body | beside | level | id | job | all | up | down | left | right | reset]  - your target\'s level, job and ID on the monster; its HP bar staying up; its place (or drag it)')
    msg('  overhead mobheight up | down | <yalms> | reset  (the monster you\'re targeting)')
    msg('  size <0.4-2.5> | width <150-900> [target|sub|self|focus] | pos <x> <y> | reset')
    msg('  hp | action | fighting | debuffs | buffs (party) | mybuffs | timers | mine  - turn each part on / off')
    msg('  chunknames   - what took each HP chunk after its number: -12,345 (SB);  abbr <name> = <short>  - your own')
    msg('  aggro [on|off|up|down|jobs|bg|max <1-15>|check]  - the list of monsters on your party, and on whom')
    msg('  level | id   - the target\'s level and difficulty / its ID;  beside | above: left and right of its name, or on a small line above it')
    msg('  jobs [target|overhead|nearby|dynamis|listed|everywhere]  - monsters\' jobs: after the target\'s name, by the HP bars over heads, and where')
    msg('  dur <debuff name> <seconds>  - set a debuff\'s duration yourself (0 = forget it)')
    msg('  lock | show | hide | demo | anon (no player names, for videos)')
    msg('  sync         - copy this character\'s setup to your other characters')
    msg('  set <name> | list | normal | back | next | save <name>  - whole looks: ready-made ones to try, and your own')
end
local function toggle(field, label)
    st[field] = not st[field]
    S.save(); M.dirty = true
    if W.open then W.use(); W.dirty = true end
    msg(label .. ': ' .. (st[field] and 'on' or 'off'))
end
-- the names, HP bars and arrows in the game's world: overname.lua
do
    local f = loadfile(windower.addon_path .. 'overname.lua')
    local ok, x = pcall(f or function() end, msg, {SCENE = D.scene, shown = function(s) return D.shown(s) end, person = function(n, id) return D.anon(n, id) end, O = O, st = function() return st end, U = U, screen = screen, hp_color = mob_hp_color, name_color = function(t) return CLAIM[claim_of(t)].fill end, zoning = function() return D.zoning end, W = function() return W end, save = function() S.save() end, later = function() S.later() end, bar_parts = function() return O.bar_parts() end, step = O.step, redraw = function() O.last_watch, O.mlist_t = -1e9, -1e9 end, snd = function(off) G.snd(off) end})
    O.own = ok and type(x) == 'table' and x or nil
    -- (Dec 28) sets: everything kept under a name (setbook.lua: a sets.lua here would stand in for Windower's own library)
    do
        local ok3, z = pcall(loadfile(windower.addon_path .. 'setbook.lua') or function() end, {U = U, st = function() return st end, W = function() return W end, msg = msg, save = function() S.save() end, read_table = S.read_table, ground = function() return O.ground end, shields = function() return O.ground and O.ground.shields end, start = S.first, wrap = W.U.wrap, pictures = function(k) return O.own and O.own.files and O.own.files(k) or false end,
            snd = function(off) G.snd(off) end, zoning = function() return D.zoning end, notorious = function(n) return O.ground and O.ground.about and select(2, O.ground.about(n)) or false end,
            fresh = function(t, keep)                    -- take these settings on (nil: only the effects changed, and they're in already)
                if t then
                    st = U.overlay(U.copy(defaults), t)
                    keep(st)
                    for k, v in pairs(defaults) do if type(v) == 'table' and type(st[k]) ~= 'table' then st[k] = U.copy(v) end end
                    S.apply_lite()
                    LIBRA_EDGE = st.text_edge; if LIBRA_EDGE_APPLY then LIBRA_EDGE_APPLY() end
                    G.destroy(); G.build()
                    if st.show_over then O.start() else O.stop() end
                    M.dirty = true
                end
                if O.ground and O.ground.shields then O.ground.shields.recheck = true; O.ground.shields.clear() end
                if t and O.own and O.own.follow then O.own.follow() end
                if W.open then W.use(); W.dirty = true end
            end})
        D.sets = ok3 and type(z) == 'table' and z or nil
    end
    function G.no_names() return O.own and O.own.failed or false end
    -- the rings and shadows on the ground (ground.lua)
    f = loadfile(windower.addon_path .. 'ground.lua')
    local ok2, y = pcall(f or function() end, {O = O, U = U, D = D, st = function() return st end, W = function() return W end, snd = function(off) G.snd(off) end, step = O.step, zoning = function() return D.zoning end,
        color_of = function(t) return t.spawn_type == 16 and CLAIM[claim_of(t)].fill or t.is_npc and {185, 255, 163} or {150, 220, 255} end, files = function() return O.own and O.own.files end, save = function() S.save() end, hp_color = mob_hp_color, shown = function(s) return s end, icon = function(id) return R.icon(id) end, spell_icon = function(id) return G.spell_icon(id) end, sets = D.sets}, msg)
    O.ground = ok2 and type(y) == 'table' and y or nil
    D.ground = O.ground
    f = loadfile(windower.addon_path .. 'basics.lua')     -- the first page of the settings
    local ok4, b = pcall(f or function() end, {O = O, U = U, G = G, st = function() return st end, W = function() return W end, sets = D.sets, apply_theme = function(n) S.apply_theme(n) end,
        theme_list = function() local t = {}; for _, n in ipairs(theme_names) do t[#t + 1] = {n, (U.nice(n))} end return t end})
    O.basics = ok4 and type(b) == 'table' and b or nil
end
windower.register_event('addon command', function(cmd, ...)
    if O.own and O.own.command((cmd or ''):lower(), {...}) then return end
    if O.ground and st and ((cmd or ''):lower() == 'ring' or (cmd or ''):lower() == 'rings' or (cmd or ''):lower() == 'shadow' or (cmd or ''):lower() == 'shadows' or (cmd or ''):lower() == 'shield' or (cmd or ''):lower() == 'shields' or (cmd or ''):lower() == 'sound' or (cmd or ''):lower() == 'sounds') then O.ground.command({(cmd:lower():gsub('s$', '')), ...}); if W.open then W.dirty = true end return end
    if require('updatecheck').command(cmd, ...) then return end
    if (cmd or ''):lower() == 'chronicle' then if O.own and O.own.card_heard then O.own.card_heard() end return end      -- (Chronicle's answer to a quest card's double click)
    if not st then return end
    cmd = (cmd or 'settings'):lower()                 -- //libra on its own: the settings window
    local args = {...}
    local which = BOX[(args[2] or ''):lower()] and (args[2]):lower() or 'target'
    if cmd == 'setup' or cmd == 'settings' or cmd == 'config' or cmd == '' then
        if W.open then W.close() else W.open_up() end
    elseif cmd == 'theme' then
        local n = (args[1] or ''):lower()
        if n == 'next' then n = S.step_theme(1) elseif n == 'prev' then n = S.step_theme(-1) end
        if S.apply_theme(n) then
            S.save(); M.dirty = true
            if W.open then W.use(); W.dirty = true end
            msg('Theme: ' .. n .. (st.panel and '' or '  (the background shows with //libra panel)'))
        else
            msg('Themes: ' .. table.concat(theme_names, ' '))
        end
    elseif cmd == 'lock' or cmd == 'unlock' then
        if cmd == 'unlock' then st.lock_target = false elseif args[1] == 'off' then st.lock_target = false
        elseif args[1] == 'on' then st.lock_target = true else st.lock_target = not st.lock_target end
        S.save()
        msg('Target bar: ' .. (st.lock_target and 'locked in place (//libra unlock to move it again)' or 'unlocked: drag it, Ctrl + wheel to resize'))
    elseif cmd == 'windows' or cmd == 'ontop' then
        local a = (args[1] or ''):lower()
        if a == '' then a = st.over_windows and 'under' or 'top' end
        st.windows, st.over_windows = a == 'hide' and 'hide' or 'top', a == 'top'
        S.save(); M.dirty = true
        msg(st.windows == 'hide' and 'Target bar: hides while you use another addon\'s window over it'
            or st.over_windows and 'Target bar: stays on top of other addons\' windows' or 'Target bar: other addons\' windows cover it')
    elseif cmd == 'panel' or cmd == 'bg' then toggle('panel', 'Background')
    elseif cmd == 'self' then toggle('show_self', 'Your actions bar')
    elseif cmd == 'sub' then toggle('show_sub', 'Sub target bar')
    elseif cmd == 'focus' then
        -- //libra focus: your target gets its own bar. Again on the same one, or with no target: let go
        local a, m = (args[1] or ''):lower(), windower.ffxi.get_mob_by_target('t')
        if a == 'on' or a == 'off' then
            st.focus.show = a == 'on'; S.save(); G.dirty = true
            msg('Focus target bar: ' .. a)
        elseif a == 'title' then
            st.focus.title = st.focus.title == false; S.save(); G.dirty = true
            msg('The words Focus Target: ' .. (st.focus.title and 'on' or 'off'))
        elseif a == 'clear' or a == '' and (not m or m.id == G.focus_id) then
            if G.focus_id then G.focus_set(nil); G.snd(true) elseif a == '' then msg('Target something first, then //libra focus.') end
        elseif a == '' then
            G.focus_set(m); G.snd()
            if st.focus.show == false then st.focus.show = true; S.save() end
        else msg('//libra focus: your target gets its own bar (again: let it go).  focus clear | on | off | title') end
        if W.open then W.dirty = true end
    elseif cmd == 'targetbar' then toggle('show_target', 'The target bar'); G.dirty = true
    elseif cmd == 'watch' then
        -- //libra watch <buff>: show that buff (with its time) over whoever has it; again to stop.
        -- //libra watch list | clear | all | off | watched
        local rest = table.concat(args, ' ')
        local low = rest:lower()
        st.over.watch = st.over.watch or {}
        if low == '' or low == 'list' then
            local names = {}
            for id in pairs(st.over.watch) do local b = res.buffs[id]; names[#names + 1] = b and (b.en or b.english) or tostring(id) end
            table.sort(names)
            msg('Buffs over heads: ' .. (st.over.buff_mode or 'watched') .. '.  Watching: ' .. (#names > 0 and table.concat(names, ', ') or 'nothing yet')
                .. '.  //libra watch <buff>  |  //libra watch all | watched | off | clear')
        elseif low == 'clear' then st.over.watch = {}; S.save(); msg('No buffs watched now.')
        elseif low == 'all' or low == 'off' or low == 'watched' then
            st.over.buff_mode = low; S.save()
            msg(({all = 'Every buff shows over heads.', off = 'No buffs over heads (debuffs still show).', watched = 'Only the buffs you watch show over heads.'})[low])
        else
            local id, name = O.buff_id(rest)
            if not id then return msg('No buff called "' .. rest .. '".  e.g. //libra watch regen') end
            if st.over.watch[id] then st.over.watch[id] = nil; msg('Stopped watching ' .. name .. '.')
            else
                st.over.watch[id] = true
                if (st.over.buff_mode or 'watched') == 'off' then st.over.buff_mode = 'watched' end
                msg('Watching ' .. name .. ': it shows over whoever has it, with its time when Libra saw it cast.')
            end
            S.save()
        end
    elseif (cmd == 'chunk' or cmd == 'chunks') and (args[1] or ''):lower() == 'set' then
        local kind, v = (args[2] or ''):lower(), (args[3] or ''):lower()
        if type(st.match) ~= 'table' then st.match = {} end
        local okk, okv = G.KIND_FX[kind] ~= nil, false
        for _, c2 in ipairs(G.CHUNK_FX) do if c2[1] == v and v ~= 'match' then okv = true end end
        if v == 'anim_spell' and G.SPELL_KINDS[kind] then okv = true end
        if not okk or not okv then
            local ks = {}
            for _, kd in ipairs(G.HIT_KINDS) do ks[#ks + 1] = kd[1] end
            return msg('//libra chunk set <kind> <effect>   kinds: ' .. table.concat(ks, ' '))
        end
        st.match[kind] = (v ~= G.KIND_FX[kind]) and v or nil; S.save()
        msg(('Match The Attack: %s hits get %s.'):format(kind, v))
    elseif cmd == 'chunk' or cmd == 'chunks' or cmd == 'split' then
        local v = cmd == 'split' and 'split' or (args[1] or ''):lower()
        local names, i_now = {}, 1
        for i, c2 in ipairs(G.CHUNK_FX) do names[#names + 1] = c2[1]; if c2[1] == (st.chunk_fx or 'fall') then i_now = i end end
        if v == 'next' then v = names[i_now % #names + 1] elseif v == 'prev' then v = names[(i_now - 2) % #names + 1] end
        local ok = false
        for _, nme in ipairs(names) do if nme == v then ok = true end end
        if not ok then return msg('//libra chunk ' .. table.concat(names, '|') .. '|next|prev   (now: ' .. (st.chunk_fx or 'fall') .. ')') end
        st.chunk_fx = v; S.save()
        msg('Chunk effect: ' .. v .. '.')
    elseif cmd == 'barstyle' or cmd == 'bar' then
        local v = (args[1] or ''):lower()
        local names, i_now = {}, 1
        for i, s2 in ipairs(G.BAR_STYLES) do names[#names + 1] = s2[1]; if s2[1] == (st.bar_style or 'classic') then i_now = i end end
        if v == 'next' then v = names[i_now % #names + 1] elseif v == 'prev' then v = names[(i_now - 2) % #names + 1] end
        local ok = false
        for _, nme in ipairs(names) do if nme == v then ok = true end end
        if not ok then return msg('//libra barstyle ' .. table.concat(names, '|') .. '|next|prev   (now: ' .. (st.bar_style or 'classic') .. ')') end
        st.bar_style = v; S.save(); G.dirty = true
        msg('HP bar style: ' .. v .. '.')
    elseif cmd == 'look' or cmd == 'castlook' then
        local m = {tag = 'tag', chevrons = 'chevrons', chev = 'chevrons', bar = 'bar', classic = 'classic'}
        local v = m[(args[1] or ''):lower()]
        if not v then return msg('//libra look tag|chevrons|bar|classic   (now: ' .. (st.cast_look or 'tag') .. ')') end
        st.cast_look = v; S.save()
        msg('Spell target look: ' .. v .. '.')
    elseif cmd == 'overhead' or cmd == 'over' then
        local sub = (args[1] or ''):lower()
        local function flip(field, label) st.over[field] = not st.over[field]; S.save(); msg(label .. ': ' .. (st.over[field] and 'on' or 'off')) end
        if sub == 'style' or sub == 'barstyle' then
            local v = (args[2] or ''):lower()
            local names, i_now = {}, 1
            for i, s2 in ipairs(G.BAR_STYLES) do names[#names + 1] = s2[1]; if s2[1] == (st.over.bar_style or 'classic') then i_now = i end end
            if v == 'next' then v = names[i_now % #names + 1] elseif v == 'prev' then v = names[(i_now - 2) % #names + 1] end
            local ok = false
            for _, nme in ipairs(names) do if nme == v then ok = true end end
            if not ok then return msg('//libra overhead style ' .. table.concat(names, '|') .. '|next|prev   (now: ' .. (st.over.bar_style or 'classic') .. ')') end
            st.over.bar_style = v; S.save()
            return msg('Bars over heads: ' .. v .. '.')
        end
        if sub == 'self' then flip('self', 'Your own HP bar')
        elseif sub == 'bars' then flip('bars', 'Party members\' HP bars')
        elseif sub == 'fx' then flip('fx', '+ / - over party members')
        elseif sub == 'points' then flip('points', 'The EXP, LP, CP and EP you earn, over your own head')
        elseif sub == 'selffx' then flip('fx_self', '+ / - over your own head')
        elseif sub == 'iconheight' or sub == 'fxheight' then
            local n = tonumber(args[2])
            if n then st.over.fx_y = U.clamp(math.floor(n), -80, 80); S.save(); D.fx_preview() end
            msg('+ / - icons sit ' .. (st.over.fx_y or 0) .. ' pixels lower than normal (negative = higher).')
        elseif sub == 'mobs' then st.over.mobs = not st.over.mobs; S.save(); msg('+ / - over monsters: ' .. (st.over.mobs and 'on' or 'off'))
        elseif sub == 'mobours' then st.over.mob_ours = not st.over.mob_ours; if st.over.mob_ours then st.over.mob_bars, st.over.mob_all = true, false end; O.mlist_t = -1e9; S.save(); msg('Monsters\' HP bars: ' .. (st.over.mob_ours and 'over yours, whenever they\'re below 100%' or 'while hurt'))
        elseif sub == 'moball' then st.over.mob_all = not st.over.mob_all; if st.over.mob_all then st.over.mob_bars = true end; O.mlist_t = -1e9; S.save(); msg('Monsters\' HP bars: ' .. (st.over.mob_all and 'over every one close by' or 'while hurt'))
        elseif sub == 'level' then flip('mob_level', 'Level and difficulty on monsters\' bars')
        elseif sub == 'target' or sub == 'info' then         -- (1.95) //libra overhead target [bar|under|name|body|up|down|left|right|reset]
            local v = (args[2] or ''):lower()
            if v == 'bar' then flip('tinfo_bar', 'Your target\'s HP bar staying up on the monster')
            elseif v == '' then
                flip('tinfo', 'Your target\'s level, job and ID on the monster')
                if st.over.tinfo and not st.show_over then st.show_over = true; O.start(); S.save() end
            else
                local o = st.over
                if v == 'left' or v == 'right' then O.tinfo_nudge(v == 'left' and -4 or 4, 0)
                elseif v == 'up' or v == 'down' then O.tinfo_nudge(0, v == 'up' and 4 or -4)
                elseif v == 'reset' or v == 'under' then O.tinfo_place('bar')
                elseif v == 'name' or v == 'above' then O.tinfo_place('name')
                elseif v == 'body' then O.tinfo_place('body')
                elseif v == 'beside' then O.tinfo_place('pct')
                elseif ({all = 1, level = 1, id = 1, job = 1})[v] then o.tinfo_what = ({all = 'lji', level = 'l', id = 'i', job = 'j'})[v]; if O.tinfo then O.tinfo.t = nil end for _, u in pairs(O.mbar) do u.say = nil end
                else return msg('//libra overhead target [bar | under | name | body | beside | level | id | job | all | up | down | left | right | reset], or just drag the words') end
                S.save(); if W.open then W.dirty = true end
                msg('Your target\'s info: ' .. (o.tinfo_on == 'body' and 'on its body' or o.tinfo_on == 'pct' and 'next to its HP %' or o.tinfo_on == 'name' and 'above its name' or 'under its HP bar') .. '. Drag the words to put them anywhere.')
            end
            O.last_watch, O.mlist_t = -1e9, -1e9
        elseif sub == 'hpbar' then                 -- //libra overhead hpbar distance | percent | middle | right
            local v = (args[2] or ''):lower()
            local at = (args[3] or ''):lower()
            at = ({middle = 'mid', ['in'] = 'mid', inside = 'mid', above = 'over', none = 'off'})[at] or at
            local ok = {left = true, right = true, under = true, over = true, off = true, mid = v == 'percent' or nil, before = v == 'distance' or nil}
            local n, size = tonumber(args[3]), ({size = 'tb_num', length = 'tb_w', thickness = 'tb_h'})[v]
            if (v == 'distance' or v == 'percent') and ok[at] then st.over[v == 'distance' and 'tb_dist_at' or 'tb_pct_at'] = at
            elseif v == 'fade' and (n or at == 'off') then st.over.tb_fade = n and U.clamp(U.round(n), 0, 60) or 0
            elseif v == 'middle' or v == 'right' then st.over.tb_from = v == 'right' and 'right' or 'mid'
            elseif size and n then st.over[size] = U.clamp(U.round(n), v == 'size' and 60 or 50, v == 'thickness' and 300 or 250)
            else return msg('//libra overhead hpbar percent in|left|right|under|above|off, distance before|left|right|under|above|off, middle | right, fade off|<seconds>, size | length | thickness <percent>: your target\'s HP bar on the monster.') end
            S.save(); O.last_watch, O.mlist_t = -1e9, -1e9; if W.open then W.dirty = true end
            local a, b, bef = O.tb_place(true)
            local say = {mid = 'in the bar', left = 'on its left', right = 'on its right', under = 'under it', over = 'above the name', off = 'off'}
            msg(('Your target\'s HP bar: HP %% %s, distance %s, empties %s.'):format(say[a] or a, bef and 'left of the HP %' or say[b] or b, st.over.tb_from == 'right' and 'from the right' or 'toward the middle'))
        elseif sub == 'casts' then                 -- //libra overhead casts target|all|off
            local v = (args[2] or ''):lower()
            if v == 'ours' or v == 'target' or v == 'all' or v == 'off' then st.over.casts = v; S.save(); if W.open then W.dirty = true end end
            msg('Casts and moves on monsters: ' .. ({ours = 'of all we\'re fighting', target = 'your target\'s', all = 'every monster\'s', off = 'off'})[O.casts_of()] .. '.  //libra overhead casts ours | target | all | off')
        elseif sub == 'mobbuffs' then flip('mob_buffs', 'Monsters\' own buffs over them')
        elseif sub == 'percent' then flip('mob_pct', 'HP % inside monsters\' bars')
        elseif sub == 'mobbars' then st.over.mob_bars = not st.over.mob_bars; S.save(); msg('Monsters\' HP bars: ' .. (st.over.mob_bars and 'on' or 'off'))
        elseif sub == 'mobbar' then                -- //libra overhead mobbar up|down|<yalms>|reset
            local v = (args[2] or ''):lower()
            local mv = ({up = {0, -2}, down = {0, 2}, left = {-2, 0}, right = {2, 0}})[v]
            if mv or v == 'reset' or v == 'under' or v == 'over' or v == 'above' then      -- (1.99) small steps, or one of its places; or just drag it
                if mv then st.over.mbar_dx, st.over.mbar_dy = U.clamp((st.over.mbar_dx or 0) + mv[1], -400, 400), U.clamp((st.over.mbar_dy or 0) + mv[2], -400, 400)
                else O.mbar_put((v == 'over' or v == 'above') and 'over' or 'under') end
                S.save(); if W.open then W.dirty = true end
                return msg('Monsters\' HP bars: ' .. (({under = 'just under the name', over = 'just above the name'})[O.mbar_place()] or ('%d pixels right, %d down from their usual place'):format(st.over.mbar_dx, st.over.mbar_dy)) .. '. Or drag the one on your target.')
            end
            if v == '' or not tonumber(v) then return msg('//libra overhead mobbar under|over|up|down|left|right|reset, or drag the HP bar on your target.') end
            st.over.mbar_up = -tonumber(v)    -- a number: that many yalms lower
            st.over.mbar_up = math.floor((st.over.mbar_up or 0) * 100 + 0.5) / 100
            st.over.mbar_y = nil
            S.save(); O.last_watch = -1e9
            local u2 = st.over.mbar_up
            msg(('Monsters\' HP bars: %s (//libra overhead mobbar up|down|<yalms lower>|reset)'):format(
                u2 == 0 and 'at the name' or (('%.1f yalms %s'):format(math.abs(u2), u2 < 0 and 'lower' or 'higher'))))
        elseif sub == 'moblift' then
            local n = tonumber(args[2])
            if n then st.over.mob_lift = U.clamp(n, -5, 10); S.save() end
            msg('Monsters\' + / - sit ' .. (st.over.mob_lift or 0) .. ' yalms higher than the guess.')
        elseif sub == 'log' then
            O.log = not O.log
            msg('Logging each monster mark to Libra/data/heights.txt: ' .. (O.log and 'on' or 'off'))
        elseif sub == 'mobheight' or sub == 'mobh' then
            -- how high the + / - sits over the monster you're targeting (and every one of that name)
            local tg = windower.ffxi.get_mob_by_target('t')
            if not tg or not D.is_enemy(tg.id) then msg('Target a monster first.'); return end
            local key = tg.name:lower()
            st.over.mob_h = st.over.mob_h or {}
            local cur = O.mob_up({size = tg.model_size, name = tg.name, index = tg.index}) - (st.over.mob_lift or 0)
            local a = (args[2] or ''):lower()
            local n = tonumber(a)
            if a == 'up' then n = cur + 0.3 elseif a == 'down' then n = cur - 0.3 end
            if a == 'reset' then st.over.mob_h[key] = nil; S.save()
            elseif n then st.over.mob_h[key] = math.floor(U.clamp(n, 0.3, 15) * 10 + 0.5) / 10; S.save() end
            local h, own = O.mob_h_of(tg.name)
            msg(tg.name .. ': + / - sits ' .. (own and h or math.floor(cur * 100 + 0.5) / 100) .. ' yalms up' .. (own and ' (set by you)' or (first(st.over.idle_h or {}, keys_of(tg.name, tg.index)) and ' (the game\'s height while idle)' or (O.game_h(tg.index) and ' (the game\'s own height)' or (h and ' (family default)' or ' (guess)'))))
                .. '. //libra overhead mobheight up | down | <yalms> | reset')
            D.fx[tg.id] = {status = 6, t = os.clock(), bad = true, mob = true, index = tg.index, size = tg.model_size, name = tg.name}
            D.new_mob_fx = true                     -- a preview over it
        elseif sub == 'names' then st.over.names = not st.over.names; S.save(); msg('Overhead names: ' .. (st.over.names and 'on' or 'off'))
        elseif sub == 'trustx' then
            local n = tonumber(args[2])
            if n then st.over.trust_x = U.clamp(n, -60, 60); S.save() end
            msg('Trusts\' bars sit ' .. (st.over.trust_x or 16) .. ' pixels right (their names start after an icon).  //libra overhead trustx <n>')
        elseif sub == 'width' then               -- //libra overhead width shrink|fixed|name
            local v = (args[2] or ''):lower()
            if v == 'shrink' or v == 'fixed' or v == 'name' then st.over.pbar_w = v; S.save() end
            msg('Players\' bars: ' .. ({shrink = 'smaller far away', fixed = 'the same size always', name = 'as wide as the name'})[st.over.pbar_w or 'shrink'] .. '.  //libra overhead width shrink|fixed|name')
        elseif sub == 'align' then               -- //libra overhead align all|name
            local v = (args[2] or ''):lower()
            if v == 'all' or v == 'name' then st.over.pbar_align = v; S.save() end
            msg('Players\' bars line up under ' .. ((st.over.pbar_align or 'all') == 'all' and 'the icon and name' or 'just the name') .. '.  //libra overhead align all|name')
        elseif sub == 'far' then                 -- //libra overhead far <yalms> | up | down | on | off
            local v = (args[2] or ''):lower()
            if tonumber(v) then st.over.far_px = U.clamp(tonumber(v), 10, 1000)
            elseif v == 'up' then st.over.far_y = U.clamp((st.over.far_y or -2) + 2, 0, 120)
            elseif v == 'down' then st.over.far_y = U.clamp((st.over.far_y or -2) - 2, -60, 120)
            elseif v == 'on' or v == 'off' then st.over.far = v == 'on' and 'above' or 'under' end
            S.save()
            local px = O.cam_zoom()
            msg(('Zoom now: %s (pixels a yalm takes by you). Under %g the bar %s, %d pixels over the name.  //libra overhead far <number>|up|down|on|off'):format(
                px and ('%d'):format(px + 0.5) or ('? ' .. (O.cam_off or '')), st.over.far_px or 90, (st.over.far or 'above') == 'above' and 'goes above' or 'stays under', st.over.far_y or -2))
        elseif sub == 'big' then                 -- //libra overhead big <yalms>: taller than this, the bar goes over the name
            local n = tonumber(args[2])
            if n then st.over.big_h = U.clamp(n, 1, 50); S.save() end
            local me2 = windower.ffxi.get_mob_by_target('me')
            local raw = me2 and O.game_h(me2.index)
            local gh = me2 and O.name_h({index = me2.index, name = me2.name})
            local look = me2 and O.dup_look(me2.name)
            local a3 = (args[3] or ''):lower()
            if args[2] == 'name' and look and (a3 == 'up' or a3 == 'down' or tonumber(a3)) then       -- for the monster you are now
                if type(st.over.mon_k_by) ~= 'table' then st.over.mon_k_by = {} end
                local k = tonumber(a3) or (O.mon_k(look, raw) + (a3 == 'up' and 0.03 or -0.03))
                st.over.mon_k_by[look] = math.floor(U.clamp(k, 0.05, 2.5) * 100 + 0.5) / 100
                S.save(); O.last_watch = -1e9
                gh = O.name_h({index = me2.index, name = me2.name})
            elseif args[2] == 'name' and look and (a3 == 'left' or a3 == 'right') then      -- (1.92.14) sideways, for the monster you are now
                local n2 = tonumber(args[4]) or 0.1
                if O.look_add(look, me2.index, a3 == 'right' and n2 or -n2) then S.save()
                else msg('The camera\'s direction can\'t be read here, so the bar can\'t be moved sideways.') end
            elseif args[2] == 'name' and look and a3 == 'reset' then                       -- (1.87) back to the usual for this look
                if type(st.over.mon_k_by) == 'table' then st.over.mon_k_by[look] = nil end
                if type(st.over.mon_x_by) == 'table' then st.over.mon_x_by[look] = nil end
                if type(st.over.mon_xy_by) == 'table' then st.over.mon_xy_by[look] = nil end
                S.save(); O.last_watch = -1e9; G.snd(true)
                gh = O.name_h({index = me2.index, name = me2.name})
            end
            msg(('Taller than %g yalms (your name now at %s, height read %s), the bar goes over the name.'):format(st.over.big_h or 3.5, gh and ('%.1f'):format(gh) or '?', raw and ('%.1f'):format(raw) or '?'))
            msg(look and ('As this monster (%s) its name sits at %.2f of the height read, %.2f yalms %s.  //libra overhead big name up|down|left|right|reset, or drag its bar (for this monster)'):format(
                look, O.mon_k(look, raw), math.sqrt(select(1, O.mon_xy(look)) ^ 2 + select(2, O.mon_xy(look)) ^ 2), 'off its middle')
                or 'You aren\'t shown as a monster now.  //libra overhead big <yalms>')
        elseif sub == 'setup' or sub == 'place' then O.place_mode(not O.place)
        elseif sub == 'players' and (args[2] or ''):lower() == 'reset' then     -- (1.92.16) players' bars back to just under the name
            st.over.pbar_y, st.over.far_y = nil, nil
            S.save(); O.last_watch = -1e9; G.snd(true)
            msg('Players\' bars: back to just under the name (and just over it zoomed out).')
        elseif sub == 'show' then                -- (1.88.1) //libra overhead show [on|off]: everyone's bar always up, or only when HP changes
            local v = (args[2] or ''):lower()
            local on = v == 'on' or (v ~= 'off' and not st.over.always)
            st.over.always = on or nil
            if on then st.over.bars = true end
            S.save(); G.snd(not on)
            msg(on and 'Bars over heads: always up (//libra overhead show again: only when HP changes).' or 'Bars over heads: up only when HP changes.')
        elseif sub == 'icon' then                -- //libra overhead icon: what Libra read about the icon in front of your name
            local me = windower.ffxi.get_player()
            local id = me and me.id
            msg('Icon in front of your name: ' .. tostring(id and O.icon[id]) .. '   (' .. tostring(id and O.iconraw[id] or 'nothing read yet') .. ')')
        elseif sub == 'below' or sub == 'under' then
            st.over.below = not st.over.below; O.last_watch = -1e9; S.save()
            msg('Party bars: ' .. (st.over.below and 'just under the name' or 'over the head, as before'))
        elseif sub == 'bar' or sub == 'pbar' then
            -- //libra overhead bar up|down|reset: nudge players' bars (0.05 yalms a step)
            local d = (args[2] or ''):lower()
            if d == 'up' then st.over.pbar_y = U.clamp((st.over.pbar_y or 6) - 2, -60, 80)
            elseif d == 'down' then st.over.pbar_y = U.clamp((st.over.pbar_y or 6) + 2, -60, 80)
            elseif d == 'higher' then st.over.pbar_up = (st.over.pbar_up or 0) + 0.02      -- in the world: shows most up close
            elseif d == 'lower' then st.over.pbar_up = (st.over.pbar_up or 0) - 0.02
            elseif d == 'reset' then st.over.pbar_up = 0; st.over.pbar_x = nil; st.over.pbar_y = nil
            elseif d == 'right' or d == 'left' then st.over.pbar_x = U.clamp((st.over.pbar_x or 16) + (d == 'right' and 2 or -2), -60, 60)
            elseif d == 'x' and tonumber(args[3]) then st.over.pbar_x = U.clamp(tonumber(args[3]), -60, 60)
            elseif tonumber(d) then st.over.pbar_up = U.clamp(tonumber(d), -2, 2) end
            st.over.pbar_up = math.floor(st.over.pbar_up * 100 + 0.5) / 100
            O.last_watch = -1e9; S.save()
            local px = O.cam_zoom()
            msg(('Players\' bars: %d pixels under the name\'s point (up|down: set it zoomed far out), %+.2f yalms (higher|lower: set it zoomed right in), %d pixels right.  //libra overhead bar up|down|higher|lower|left|right|reset'):format(st.over.pbar_y or 6,
                st.over.pbar_up or 0, st.over.pbar_x or 16))
            msg(('Zoom now: %s; under %g the bar goes above the name (//libra overhead far <number>).'):format(px and ('%d'):format(px + 0.5) or ('? ' .. (O.cam_off or '')), st.over.far_px or 90))
        elseif sub == 'lift' then
            local n = tonumber(args[2])
            if n then st.over.lift = U.clamp(n, -2, 3); O.last_watch = -1e9; S.save() end
            msg('Overhead bars sit ' .. st.over.lift .. ' yalms above heads.')
        elseif sub == 'status' then
            local e = O.load()
            msg('Overhead helper: ' .. (e and tostring(select(2, pcall(e.status))) or 'not loaded'))
        else
            st.show_over = not st.show_over
            if st.show_over then O.start() else O.stop() end
            S.save()
            msg('HP bars over party members\' heads: ' .. (st.show_over and 'on' or 'off'))
        end
    elseif cmd == 'hp' or cmd == 'hpp' then toggle('hpp', 'HP %')
    elseif cmd == 'dist' or cmd == 'distance' then toggle('dist', 'Distance')
    elseif cmd == 'action' or cmd == 'actions' then toggle('action', 'What it is doing')
    elseif cmd == 'level' or cmd == 'lv' then toggle('tlevel', 'The target\'s level and difficulty')
    elseif cmd == 'id' or cmd == 'hexid' then toggle('tid', 'The target\'s ID')
    elseif cmd == 'beside' or cmd == 'above' then         -- (1.99) where they go
        st.info_place = cmd; S.save(); M.dirty = true
        msg(cmd == 'beside' and 'Target bar: the level goes left of the name, the job and ID right of it.' or 'Target bar: the level, job and ID go on a small line above the name.')
        if not (st.tlevel or st.tid or st.jobs) then msg('They\'re all off: //libra level, //libra id, //libra jobs everywhere') end
    elseif cmd == 'fighting' then toggle('fighting', 'Who it is fighting')
    elseif cmd == 'chunkname' or cmd == 'chunknames' or cmd == 'chunk' then toggle('chunk_src', 'What took each HP chunk')
    elseif cmd == 'place' and ((args[1] or ''):lower() == 'icons' or (args[1] or ''):lower() == 'action' or (args[1] or ''):lower() == 'line') then    -- (1.92.57)
        local k2 = (args[1] or ''):lower() == 'icons' and 'deb_place' or 'act_place'
        local v = (args[2] or ''):lower()
        if k2 == 'act_place' and (v == 'free' or v == 'anywhere') then v = 'free' end
        if v ~= 'above' and v ~= 'under' and not (v == 'free' and k2 == 'act_place') then msg('//libra place icons above|under    //libra place action above|under|anywhere'); return end
        st[k2] = v; G.tact_start(); G.dirty = true; W.dirty = true; S.save()
        msg((k2 == 'deb_place' and 'Buff and debuff icons: ' .. (v == 'above' and 'above the HP bar' or 'under the HP bar')
            or 'What it\'s doing: ' .. (v == 'free' and 'on its own (drag it anywhere, Ctrl + mouse wheel to size it)' or v == 'above' and 'above the name' or 'under the HP bar')))
    elseif cmd == 'outline' or cmd == 'edge' or cmd == 'plain' then   -- (1.92.56) //libra outline glow|black|none (//libra plain = none)
        local v = cmd == 'plain' and 'none' or (args[1] or ''):lower()
        if v ~= 'glow' and v ~= 'black' and v ~= 'none' then msg('Text outline: ' .. (st.text_edge or 'glow') .. '   (//libra outline glow | black | none)'); return end
        st.text_edge, LIBRA_EDGE = v, v; LIBRA_EDGE_APPLY(); G.dirty = true; W.dirty = true; S.save()
        msg('Text outline: ' .. ({glow = 'Coloured Glow', black = 'Thin Black', none = 'None (plain text)'})[v])
    elseif cmd == 'abbr' then
        -- //libra abbr Savage Blade = SB   (or //libra abbr Savage Blade = to go back to the usual one)
        local line = table.concat(args, ' ')
        local name, short = line:match('^(.-)%s*=%s*(.-)%s*$')
        if not name or name == '' then msg('//libra abbr <weapon skill or spell> = <short name>   (nothing after = to undo)'); return end
        st.abbr = st.abbr or {}
        st.abbr[name:lower()] = short ~= '' and short or nil
        S.save()
        msg(name .. ' shows as (' .. (D.short(name) or '?') .. ')')
    elseif cmd == 'aggro' then
        local a = (args[1] or ''):lower()
        if a == 'up' or a == 'down' then D.aggro_grow(a); msg('Aggro list: grows ' .. a .. '.')
        elseif a == 'jobs' then st.aggro.jobs = not st.aggro.jobs; msg('Jobs in the aggro list: ' .. (st.aggro.jobs and 'on' or 'off'))
        elseif a == 'bg' then st.aggro.bg = not st.aggro.bg; msg('Aggro list background: ' .. (st.aggro.bg and 'on' or 'off'))
        elseif a == 'max' and tonumber(args[2]) then st.aggro.max = U.clamp(math.floor(tonumber(args[2])), 1, 15); msg('Aggro list: up to ' .. st.aggro.max .. ' monsters.')
        elseif a == '' or a == 'on' or a == 'off' then
            if a == '' then st.aggro.show = not st.aggro.show else st.aggro.show = a == 'on' end
            msg('Aggro list: ' .. (st.aggro.show and 'on' or 'off'))
        elseif a == 'check' then
            local facts, verdict = D.aggro.report()
            return msg('Who each monster is on: ' .. verdict .. '. ' .. facts .. '.')
        else return msg('//libra aggro [on|off|up|down|jobs|bg|max <1-15>|check]') end
        S.save(); M.dirty = true
        if W.open then W.use(); W.dirty = true end
    elseif cmd == 'jobs' or cmd == 'job' then
        local a = (args[1] or ''):lower()
        if a == 'dynamis' or a == 'dyna' then st.job_where = 'dynamis'; msg('Monsters\' jobs: only in Dynamis.')
        elseif a == 'all' or a == 'every' or a == 'everywhere' then st.job_where = 'every'; msg('Monsters\' jobs: every monster with a known job, anywhere.')
        elseif a == 'listed' then st.job_where = 'all'; msg('Monsters\' jobs: Dynamis, some orb battlefields and Master Trials.')
        elseif a == 'overhead' or a == 'over' then st.over.jobs = not st.over.jobs; msg('Jobs next to monsters\' HP bars: ' .. (st.over.jobs and 'on' or 'off') .. (st.over.jobs and not st.show_over and '  (needs //libra overhead)' or ''))
        elseif a == 'nearby' then st.over.jobs_all = not st.over.jobs_all; msg('...also over ones with no bar: ' .. (st.over.jobs_all and 'on' or 'off'))
        elseif a == '' or a == 'target' then st.jobs = not st.jobs; msg('Job after the target\'s name: ' .. (st.jobs and 'on' or 'off'))
        else return msg('//libra jobs [target|overhead|nearby|dynamis|listed|everywhere]') end
        S.save(); M.dirty = true; O.mlist_t = -1e9
        if W.open then W.use(); W.dirty = true end
    elseif cmd == 'debuffs' then toggle('debuffs', 'Debuffs')
    elseif cmd == 'timers' then toggle('timers', 'Debuff timers')
    elseif cmd == 'bbbig' then toggle('bb_big', 'Big like BuffBar')
    elseif cmd == 'mine' then toggle('mine_only', 'Only your debuffs')
    elseif cmd == 'buffs' or cmd == 'partybuffs' then toggle('party_buffs', 'Buffs on party members')
    elseif cmd == 'mybuffs' then toggle('my_buffs', 'Buffs on you')
    elseif cmd == 'lock' then toggle('locked', 'Locked')
    elseif cmd == 'show' then st.visible = true; S.save(); M.dirty = true
    elseif cmd == 'hide' then                           -- a second //libra hide brings it back
        if st.visible == false then st.visible = true; S.save(); M.dirty = true; msg('Shown again (//libra hide to hide it)')
        else st.visible = false; S.save(); G.hide(); msg('Hidden (//libra hide again, or //libra show, to bring it back)') end
    elseif cmd == 'size' or cmd == 'scale' then
        local bs = bset(BOX[which])
        local n = tonumber(args[1])
        if n then bs.scale = U.clamp(n, 0.4, 2.5); S.save(); M.dirty = true end
        msg(which .. ' size: ' .. bs.scale)
    elseif cmd == 'width' then
        local bs = bset(BOX[which])
        local n = tonumber(args[1])
        if n then bs.width = U.clamp(math.floor(n), 150, 900); S.save(); M.dirty = true end
        msg(which .. ' width: ' .. bs.width)
    elseif cmd == 'pos' then
        local x, y = tonumber(args[1]), tonumber(args[2])
        if x and y then st.x, st.y = x, y; S.save(); M.dirty = true end
        msg(('Position: %d, %d'):format(st.x, st.y))
    elseif cmd == 'reset' then
        st.x, st.y, st.scale, st.width = defaults.x, defaults.y, 1, defaults.width
            st.self, st.sub, st.tact = U.copy(defaults.self), U.copy(defaults.sub), U.copy(defaults.tact)
        for _, k in ipairs({'x', 'y', 'scale', 'width'}) do st.focus[k] = defaults.focus[k] end
        S.old_focus()
        G.tact_start()
        for _, k in ipairs({'x', 'y', 'scale', 'width'}) do st.aggro[k] = defaults.aggro[k] end
        st.aggro.grow = 'down'
        st.over.ring_size = nil
        if type(st.own_name) == 'table' then st.own_name.apos, st.own_name.asize, st.own_name.asizes = nil, nil, nil end
        S.save(); M.dirty = true
        msg('Positions and sizes reset.')
    elseif cmd == 'dur' then
        local secs = tonumber(args[#args])
        local name = table.concat(args, ' ', 1, math.max(0, #args - 1))
        if not secs or name == '' then msg('//libra dur <debuff name> <seconds>'); return end
        st.dur[name:lower()] = secs > 0 and secs or nil
        S.save()
        msg(name .. ': ' .. (secs > 0 and (secs .. 's') or 'back to the normal time'))
    elseif cmd == 'anon' or cmd == 'anonymous' then
        toggle('anon', 'Anonymous mode (players shown as You / Party 2 / Adventurer)')
    elseif (cmd == 'set' or cmd == 'sets') and D.sets then D.sets.command(args)
    elseif cmd == 'sync' then
        st.synced = os.time()
        S.save()
        local f = io.open(SYNC_PATH, 'w')
        if f then f:write(('return {from = %q, t = %d}\n'):format(me, st.synced)); f:close() end
        windower.send_ipc_message(('libra sync %s %d'):format(me, st.synced))
        msg('Copied this character\'s setup to your other characters. Ones that are logged out take it on when they next load.')
    elseif cmd == 'perf' then                        -- (1.92.22) //libra perf [seconds]: time each part, then say the slowest
        local PF = LIBRA_PERF
        PF.t, PF.c, PF.frames = {}, {}, 0
        PF.lastf, PF.cast_until, PF.casts = nil, nil, 0          -- (1.92.39) the casting dip
        PF.slow, PF.t0, PF.f_new, PF.f_path, PF.p_new, PF.p_path, PF.p_chg, PF.chg0 = {}, os.clock(), 0, 0, 0, 0, 0, 0   -- (1.92.41)
        PF.cw_t, PF.cw_n, PF.cw_max, PF.ot_t, PF.ot_n, PF.ot_max = 0, 0, 0, 0, 0, 0
        PF.secs = math.max(3, math.min(60, tonumber(args[1]) or 10))
        PF.till = os.clock() + PF.secs
        PF.on = true
        -- (1.92.23) every function of Libra's own parts timed too (time inside it, what it calls included)
        PF.orig, PF.self, PF.stack, PF.prims, PF.texts = {}, {}, {0}, 0, 0
        local clock = os.clock
        -- (1.92.34) the game lookups (windower.ffxi) and the head helper (O.eyes) too: their cost hides inside O.draw's own time
        local parts = {G = G, O = O, D = D, W = W, S = S, R = R, M = M, ffxi = windower.ffxi}
        if type(O.eyes) == 'table' then parts.eyes = O.eyes end
        for tn, tbl in pairs(parts) do
            for fname, fn in pairs(tbl) do
                if type(fn) == 'function' and type(fname) == 'string' then
                    local key = tn .. '.' .. fname
                    PF.orig[#PF.orig + 1] = {tbl, fname, fn}
                    tbl[fname] = function(...)
                        local stk = PF.stack
                        stk[#stk + 1] = 0
                        local t0 = clock()
                        local r = {fn(...)}
                        local dt = clock() - t0
                        local child = table.remove(stk)
                        if #stk > 0 then stk[#stk] = stk[#stk] + dt end
                        PF.t[key] = (PF.t[key] or 0) + dt
                        PF.self[key] = (PF.self[key] or 0) + dt - child      -- (1.92.24) its own time, without what it called
                        PF.c[key] = (PF.c[key] or 0) + 1
                        return unpack(r)
                    end
                end
            end
        end
        msg(('Timing Libra for %d seconds: play as usual (a fight is best)...'):format(PF.secs))
    elseif cmd == 'font' then                        -- (1.92.48) //libra font <any installed font>
        local name = table.concat(args, ' '):gsub('^%s+', ''):gsub('%s+$', '')
        if name == '' then return msg('Font: ' .. tostring(st.font or 'Arial') .. '  (//libra font <name>, or Look > Font in //libra setup)') end
        G.set_font(name)
        msg('Font: ' .. name .. '. (If it isn\'t installed, Windows uses a stand-in.)')
    elseif cmd == 'lite' then                        -- (1.92.19) //libra lite [on|off]: no effects on this character
        local v = (args[1] or ''):lower()
        local on = (v == 'on') or (v ~= 'off' and not st.lite)
        st.lite = on
        if on then st.lite_v2 = true; S.apply_lite()          -- (turned on now: the bars over heads are left as they are)
        else for _, k in ipairs(S.LITE_KEYS) do st[k] = type(defaults[k]) == 'table' and U.copy(defaults[k]) or defaults[k] end end
        S.save()
        G.destroy(); G.build()
        if st.show_over then O.start() else O.stop() end
        M.dirty = true
        if W.open then W.use(); W.dirty = true end
        msg(on and 'Lite on this character: no animations, the HP bars stay plain (//libra lite off brings the animations back).'
               or 'Lite off: effects back to the usual ones.')
    elseif cmd == 'dupmove' then
        -- from DressUpPlus: //libra dupmove <id> <name>, the monster move it really showed for that one's last move (silent)
        local id, name = tonumber(args[1]), table.concat(args, ' ', 2)
        if id and name ~= '' then D.dup_said[id] = {name = name, t = os.clock()}; D.apply_dup(id) end
        return
    elseif cmd == 'debug' then
        D.debug = not D.debug
        msg('Debug ' .. (D.debug and 'on: your and your target\'s actions go to the chat log.' or 'off.'))
    elseif cmd == 'demo' and ((args[1] or ''):lower() == 'bb' or (args[1] or ''):lower() == 'buffbar') then
        D.demo_bb = not (D.demo and D.demo_bb)
        D.demo, D.demo_pet = D.demo_bb, false
        D.demo_t0 = os.clock()
        windower.send_command('bb live ' .. (D.demo_bb and 'on' or 'off'))
        M.dirty = true
        if not D.demo then G.hide() end
        msg(D.demo_bb and 'Demo on: a made-up party member with what BuffBar shows (try //bb demo debuffs). //libra demo bb again to stop.' or 'Demo off.')
    elseif cmd == 'demo' and ((args[1] or ''):lower() == 'moments' or (args[1] or ''):lower() == 'moment') then
        if D.demo_bb then windower.send_command('bb live off') end
        D.demo_bb, D.demo_pet = false, false
        D.demo_mo = not (D.demo and D.demo_mo)
        D.demo, D.demo_bars = D.demo_mo, D.demo_mo
        D.demo_t0 = os.clock()
        M.dirty = true
        if not D.demo then G.hide() end
        msg(D.demo_mo and 'Demo on: every moment in turn (Resist, Miss, Evade, Parry, Block, Counter, Stoneskin, Phalanx, Enfeeble, Cure, Song, Killing Blow), named on the target box. //libra demo moments again to stop.' or 'Demo off.')
    elseif cmd == 'demo' and (args[1] or ''):lower() == 'bars' then
        if D.demo_bb then windower.send_command('bb live off') end
        D.demo_bb, D.demo_pet, D.demo_mo = false, false, false
        D.demo_bars = not (D.demo and D.demo_bars)
        D.demo = D.demo_bars
        D.demo_t0 = os.clock()
        M.dirty = true
        if not D.demo then G.hide() end
        msg(D.demo_bars and ('Demo on: made-up hits about once a second, on the target bar and the bars over heads (bar style: %s, over heads: %s, chunk effect: %s). //libra demo bars again to stop.')
            :format(st.bar_style or 'classic', st.over.bar_style or 'classic', st.chunk_fx or 'fall') or 'Demo off.')
    elseif cmd == 'demo' then
        if D.demo_bb then windower.send_command('bb live off') end
        D.demo_bb, D.demo_bars, D.demo_mo = false, false, false
        local pet = (args[1] or ''):lower() == 'pet'
        if pet and not (D.demo and D.demo_pet) then D.demo, D.demo_pet = false, true
        elseif not pet and D.demo and D.demo_pet then D.demo, D.demo_pet = false, false
        else D.demo_pet = false end
        D.demo = not D.demo
        D.demo_t0 = os.clock()
        M.dirty = true
        if W.open then W.use(); W.dirty = true end
        if not D.demo then G.hide() end
        if not D.demo then D.demo_pet = false end
        msg('Demo ' .. (not D.demo and 'off.' or D.demo_pet and 'on: a made-up pet (Ifrit) with debuffs and buffs, in the target box and over its head. //libra demo pet again to stop.'
            or 'on (made-up targets). //libra demo again to stop (//libra demo pet: only a pet).'))
    else
        help()
    end
end)

-- another window ran //libra sync: take on its setup (places, sizes, options, theme)
windower.register_event('ipc message', function(m)
    if D.LEN.take(m) then return end                        -- (1.93.2) another window's exact buff times
    if st and D.sets and m:sub(1, 10) == 'libra set ' then local n = D.sets.heard(m); if n then msg('Set: ' .. n .. '.') end return end
    local from, stamp = m:match('^libra sync (%S+) (%d+)$')
    if from and st and S.adopt(from, tonumber(stamp)) then
        G.destroy(); G.build()
        if st.show_over then O.start() else O.stop() end
        M.dirty = true
        if W.open then W.use(); W.dirty = true end
        msg('Took on ' .. from .. '\'s setup.')
    end
end)

-- (1.92.39) //libra perf: note when you start a cast (or a weapon skill or ability), to measure the frames after it
windower.register_event('action', function(act)
    local PF = LIBRA_PERF
    if not PF.on or not act or (act.category ~= 8 and act.category ~= 7 and act.category ~= 9) then return end
    if act.category == 8 and act.param == 28787 then return end              -- an interrupted cast
    local p = windower.ffxi.get_player()
    if not p or act.actor_id ~= p.id then return end
    PF.cast_until, PF.casts = os.clock() + 2, PF.casts + 1
end)

-- (1.92.40) animations made ahead of time load one picture a frame
windower.register_event('prerender', function() if G.warm_step then G.warm_step() end end)

-- (1.92.42) the last moment you or your party were in an action (cast, swing, being hit): heights are saved after a lull
windower.register_event('action', function(act)
    if not act then return end
    local p = windower.ffxi.get_player()
    if not p then return end
    if act.actor_id == p.id then D.fight_t = os.clock(); return end
    for _, t in ipairs(act.targets or {}) do if t.id == p.id then D.fight_t = os.clock(); return end end
end)

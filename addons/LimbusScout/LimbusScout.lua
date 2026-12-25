-- LimbusScout: Copyright (c) 2026, Draylo. All rights reserved.
-- BSD 3-Clause License, in the LICENSE file. You may use, change and share this addon, changed or not, as long as
-- this notice and the license stay with it. Original: github.com/Draylo-Azure/FFXI-Windower-Addons
--[[
LimbusScout - Limbus data cards, progress bars and the ??? (Temenos and Apollyon).

  * Chat alert (once per ???) when one comes into range.
  * The ??? card: "??? 23.4y  ahead-right (NE)", updated as you move, and who
    still needs this week's Code.
  * Auto-targets the ??? when it is close (if you're not fighting).
  * //ls go runs you to it in a straight line (stops if stuck).
  * Touches the ??? by itself when you're close and this character still needs
    this week's Code (walks the last few yalms; a movement key stops it).
  * If you /check a monster and it is "impossible to gauge", it is marked as
    the ??? monster; when it dies you get an alert that the ??? spawns there.

Multibox safe: settings are per character, and when one window posts an alert
it tells the other windows (IPC) so the same ??? isn't announced in every window.

Commands (//ls or //limbusscout):
  //ls             show status
  //ls on|off      turn the addon on or off
  //ls go          run to the nearest ???
  //ls stop        stop running
  //ls target      put your cursor on the nearest ???
  //ls auto        toggle auto-targeting when close
  //ls touch       toggle touching the ??? by itself when close (off by default), for
                   characters who still need this week's Code; your windows take turns
  //ls touch walk <y>   walk up to the ??? from this many yalms away first (default 10,
                   0 = only touch when already in reach); W A S D / arrows / number pad stop it
  //ls range <y>   auto-target distance (default 20)
  //ls disengage   toggle: stop attacking (/attack off) on every character the moment
                   the last one gets this floor's card (off by default)
  //ls box         show/hide the ??? card
  //ls test        show the ??? card for 10 seconds (to place it)
  //ls scan        list every NPC/object around you (to see what the ??? is called)
  //ls debug       toggle a chat line whenever anything with '?' in its name loads

Data bar (Temenos / Apollyon): one icon per floor/sector data card, with a row
per character underneath (short names, like InvSpacePlus). A character's cell
lights green when they carry that card; the icon lights up gold once every
character has it. The other game windows report their cards over IPC, so load
LimbusScout on every character for their rows to show.
  //ls bar          show/hide the data bar
  //ls bar size <n> cell size (or hold Ctrl and scroll over the bar)
  //ls bar reset    put the bar back in the middle of the screen
  //ls theme <name> | next | prev   colour theme (the same 31 as the other addons;
                   //adm theme <name> switches this one with the others)
  //ls floors <part> <n>   how many cards a part has (north west east central
                   nw sw ne se). Defaults: Temenos towers 4, Central 3;
                   Apollyon NW/NE 5, SW/SE 4
  //ls post         write the ??? you just saw as a post for the FFXIAH thread: copied to
                   your clipboard, and the thread opens for you to paste it and post
  //ls reports      read the FFXIAH ??? thread for your server now and list this week's reports
                   (the newest shows under the bar); //ls reports off / on
  //ls tline        in-game line from you to a ??? within 50y (on/off); drawn with the
                   TargetLines renderer by MogSafe (MIT) - see TargetLines_LICENSE.md
  //ls cap <t> <a>  your Temenos / Apollyon Units caps from Currencies 2, shown in the
                   full grid (each chest you open adds 3,000 by itself)
  //ls bonus        where each character's 5k chest can be (chests that gave 3,000 rule
                   their tower out); //ls bonus <part> 3|5 notes one by hand, //ls bonus reset
  //ls minimap      show/hide the zoomed-in map on the left of the full grid
  //ls monsters     show/hide the animated monsters in the corners (Temenos: Aern
                   and Ultima; Apollyon: Spheroid and Omega)
  The bar is compact (two lines) by default: every card as a small square
  (gold = everyone has it, green = most, dark green = some, dim = nobody) and
  every character with their progress bar and how many cards they hold.
  Point at a square to see who's missing that card.
  Double-click the bar (or click [+] / [-] at the top right) to switch between
  compact and the full grid.
  //ls progress     show/hide each character's floor progress bar beside their name
  //ls record       records what the game sends while you fight, to
                   data/record_<name>.txt (for working out new game messages)
  //ls demo         made-up characters and cards (for testing and screenshots);
                   //ls demo full = everyone has every card (the bar pulses, the chest opens);
                   //ls demo code = you hold a Code (the chest shows with no cards);
                   //ls demo open = play the chest opening
  //ls show / hide  show or hide the bar, card and alerts in this window only,
                   whoever is //ls main (//ls show auto follows //ls main again)
  //ls main         only this character shows the bar, the ??? card and alerts
                   (the others keep reporting); //ls main <name>, //ls main all
  Left of the zone name: how many more times you may collect data this week
  (x/5), from the Operator's "You may collect data N more times" after a chest.
  //ls map          map of the floor you are on, teleports marked in pulsing gold
                   (maps: Remapster, BG Wiki). Scroll over it to zoom in/out, hold
                   the right button to move around a zoomed map, drag it anywhere,
                   Ctrl + scroll to resize. [<] [>] pick another floor.
                   Set my spot: click where you stand, and you and your party show
                   on it (first floor of a kind: twice, 20+ yalms apart).
                   Tower floors also line up by themselves as you go through
                   them: each teleport gives a point (the pad you left from and
                   the arrival spot you land on).
                   [+ Teleport]: click the map to add your own teleport marker.
  //ls map demo     the map with made-up party members
  //ls map center   move the picture inside the map back onto you (after dragging it)
  //ls map reset [all]   forget this floor's line-up (or all of them)
  //ls code         who has this week's Temenos / Apollyon Code (from the ???);
                   //ls code reset clears this character's mark
  The ??? card pulses gold, faster as you get closer, and lists who still needs
  this week's Code (reset: conquest tally, Sunday 00:00 JST). Once everyone has it,
  there's just a chat line and no card, and it stops auto-targeting.
  Drag the bar or the ??? box anywhere with the mouse. Right-click the bar to lay it
  out Across or Down, with Full or Short names (//ls layout across|down and
  //ls names full|short do the same).
]]

_addon.name     = 'LimbusScout'
_addon.author   = 'Draylo'
_addon.version  = '1.27.0'
_addon.commands = {'limbusscout', 'ls'}
require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)

local config  = require('config')
local texts   = require('texts')
local packets = require('packets')
local res     = require('resources')

local defaults = {
    enabled = true,
    auto_target = true,
    touch = false,          -- touch the ??? by itself when close and this character needs the Code (//ls touch)
    touch_walk = 10,        -- ... walking up to it from this many yalms away (//ls touch walk <y>, 0 = don't walk)
    target_range = 20,
    auto_disengage = false,
    stop_at = 3,
    show_box = true,
    main = '',              -- //ls main: only this character shows the bar, card and alerts ('' = all)
    debug = false,
    box = {pos = {x = 400, y = 250}, scale = 1},
    -- when this character last got a Temenos / Apollyon Code (os.time); one a week
    code = {temenos = 0, apollyon = 0},
    bonus = {temenos = '', apollyon = ''},
    cap = {temenos = 0, apollyon = 0},                 -- your Units caps (//ls cap); each chest raises it by 3,000
    targetline = true,                                 -- ask TargetLines for a line to a close ??? (//ls tline)
    reports = true,                                    -- FFXIAH ??? reports for your server under the bar (//ls reports)
    here = '',                                        -- '' follow //ls main, 'show' / 'hide' this window only             -- chests that gave 3,000 since the last 5,000 (see 'the 5k chest')
    -- "You may collect data N more times" (Temenos / Apollyon Operator), and when it was said (UTC)
    left = {temenos = -1, apollyon = -1, t_temenos = 0, t_apollyon = 0},
    bar = {show = true, x = -1, y = -1, size = 20, collapsed = false, full = false, theme = 'slate', monsters = true, progress = true, minimap = true, layout = 'across', names = 'full', size_down = 0},
    map = {x = -1, y = -1, size = 300, zoom = 1, last_t = '', last_a = ''},
    -- how many floor/sector cards each part has (as played: Temenos towers 4, Central 3);
    -- //ls floors <part> <n> to change
    floors = {north = 4, west = 4, east = 4, central = 3, nw = 5, sw = 4, ne = 5, se = 4},
}
-- Settings: one file per character (data/settings_<name>.xml), so several game
-- windows never write over each other. The first time, the old shared
-- data/settings.xml is copied in.
local settings
local QB = {shown_here = function() return true end, all_have = function() return false end,
            code_line = function() return nil end, left_text = function() return nil end,
            holding_code = function() return false end,
            left_of = function() return nil end, code_of = function() return nil end}   -- the ??? card (filled in further down)
local function load_settings()
    local p = windower.ffxi.get_player()
    if not (windower.ffxi.get_info().logged_in and p and p.name) then return config.load(defaults) end
    local rel = ('data/settings_%s.xml'):format(p.name:lower())
    local fresh = not windower.file_exists(windower.addon_path .. rel)
    local s = config.load(rel, defaults)
    if fresh and windower.file_exists(windower.addon_path .. 'data/settings.xml') then
        local ok, old = pcall(config.load, 'data/settings.xml', defaults)
        if ok and type(old) == 'table' then
            for _, k in ipairs({'enabled', 'auto_target', 'target_range', 'stop_at', 'show_box', 'debug'}) do
                if old[k] ~= nil then s[k] = old[k] end
            end
            if old.box and old.box.pos then s.box.pos.x, s.box.pos.y = old.box.pos.x, old.box.pos.y end
            config.save(s)
        end
    end
    return s
end
local function init_settings()
    if QB.destroy then QB.destroy() end
    settings = load_settings()
    -- settings saved before the Temenos counts were corrected still say 7 / 4: fix them once
    if (tonumber(settings.floors_set) or 0) < 2 then
        settings.floors.north, settings.floors.west, settings.floors.east, settings.floors.central = 4, 4, 4, 3
        settings.floors_set = 2
        pcall(function() settings:save() end)
    end
end
init_settings()

local LIMBUS = {Temenos = true, Apollyon = true}
local announced = {}     -- ??? ids already announced (here or by another window)
local targeted  = {}     -- ??? ids already auto-targeted
local gauge_mob = nil    -- {id, name, x, y} of the "impossible to gauge" monster
local going = nil        -- {id, started, best, best_t}
local last_scan = 0
local test_until = 0
local logged = {}       -- ids already shown by debug mode

local function chat(t) windower.add_to_chat(207, '[LimbusScout] ' .. t) end
-- lines typed by players (say, shout, tell, party, linkshells, emotes, yell, unity...), never game
-- messages: someone typing "3000 units" or "obtained Temenos code" in party must not count
local function said_by_player(mode)
    mode = tonumber(mode) or 0
    return mode <= 15 or (mode >= 204 and mode <= 222)
end

local function in_limbus()
    local info = windower.ffxi.get_info()
    local z = info and res.zones[info.zone]
    if not z then return false end
    for name in pairs(LIMBUS) do if z.en:find(name) then return true end end
    return false
end

---------------------------------------------------------------- geometry
-- Windower angles: 0 = east, increasing clockwise (same as mob.facing).
local function angle_to(fx, fy, tx, ty)
    return math.atan2 and math.atan2(-(ty - fy), tx - fx) or math.atan(-(ty - fy), tx - fx)
end

local SIDES = {'ahead', 'ahead-right', 'right', 'behind-right',
               'behind', 'behind-left', 'left', 'ahead-left'}
local function side_of(me, mob)
    local rel = angle_to(me.x, me.y, mob.x, mob.y) - me.facing
    rel = (rel + math.pi) % (2 * math.pi) - math.pi          -- -pi..pi, + = right
    return SIDES[math.floor((rel + math.pi / 8) / (math.pi / 4)) % 8 + 1]
end

local COMPASS = {'E', 'SE', 'S', 'SW', 'W', 'NW', 'N', 'NE'}  -- clockwise from east
local function compass_of(me, mob)
    local a = angle_to(me.x, me.y, mob.x, mob.y) % (2 * math.pi)
    return COMPASS[math.floor((a + math.pi / 8) / (math.pi / 4)) % 8 + 1]
end

local function yalms(mob) return mob and mob.distance and math.sqrt(mob.distance) or 999 end

-- A ??? counts if its name is question marks (spaces ignored). It no longer has
-- to be "valid_target": some ??? sit in the list untargetable until shown.
-- Targetable ones are preferred; an untargetable one is returned only if no
-- targetable one is around, and is flagged as hidden.
local function is_qqq(m)
    if not (m and m.name and m.x) then return false end
    if m.spawn_type == 16 or m.in_party or m.in_alliance then return false end
    local n = m.name:gsub('%s', '')
    return n ~= '' and n:match('^%?+$') ~= nil
end

-- (1.24.1) everyone around you, asked for at most twice a second and shared by the ??? search and the seen list:
-- the list is slow to build in a busy place (about 12 ms) and was asked for some seven times a second in Limbus
local MOBS_C = {t = -1, list = {}}
local function mob_array()
    local now = os.clock()
    if now - MOBS_C.t >= 0.5 then MOBS_C.t, MOBS_C.list = now, windower.ffxi.get_mob_array() or {} end
    return MOBS_C.list
end
local function nearest_qqq()
    local best, best_d, hid, hid_d = nil, 999, nil, 999
    for _, m in pairs(mob_array()) do
        if is_qqq(m) then
            local d = yalms(m)
            if m.valid_target then
                if d < best_d then best, best_d = m, d end
            elseif d < hid_d then hid, hid_d = m, d end
        end
    end
    if best then return best, best_d, false end
    if hid then return hid, hid_d, true end
    return nil, 999, false
end

---------------------------------------------------------------- targeting
local function set_target(mob)
    local me = windower.ffxi.get_player()
    if not (me and mob) then return end
    packets.inject(packets.new('incoming', 0x058, {
        ['Player'] = me.id, ['Target'] = mob.id, ['Player Index'] = me.index,
    }))
end

---------------------------------------------------------------- running
local function stop_going(why)
    if going then windower.ffxi.run(false) end
    going = nil
    if why then chat(why) end
end

local function step_going(me)
    local mob = windower.ffxi.get_mob_by_id(going.id)
    if not is_qqq(mob) then return stop_going('The ??? is gone - stopped.') end
    local player = windower.ffxi.get_player()
    if player and player.status == 1 then return stop_going('You engaged - stopped running.') end
    local d = yalms(mob)
    if d <= settings.stop_at then
        stop_going()
        windower.ffxi.turn(angle_to(me.x, me.y, mob.x, mob.y))
        set_target(mob)
        chat('At the ??? - it is targeted.')
        return
    end
    local now = os.clock()
    if d < going.best - 0.5 then going.best, going.best_t = d, now end
    if now - going.best_t > 2.5 then
        return stop_going(('Stuck (wall or corner?) %.1fy away - stopped.'):format(d))
    end
    if now - going.started > 60 then return stop_going('Took over 60s - stopped.') end
    windower.ffxi.run(angle_to(me.x, me.y, mob.x, mob.y))
end

---------------------------------------------------------------- main loop
local bar_tick      -- the data bar, further down
windower.register_event('prerender', function()
    local now = os.clock()
    if bar_tick then bar_tick(now) end
    if QB.tick then QB.tick(now) end
    if now - last_scan < 0.2 then return end
    last_scan = now

    local me = windower.ffxi.get_mob_by_target('me')
    if not me then QB.hide() return end

    if now < test_until then
        QB.show({dist = 6 + (test_until - now) * 2.5, dir = 'ahead-right (NE)', test = true})   -- walks closer
        return
    end

    if not settings.enabled or not in_limbus() then
        if going then stop_going() end
        QB.hide()
        return
    end

    -- the "impossible to gauge" monster: alert when it dies
    if gauge_mob then
        local m = windower.ffxi.get_mob_by_id(gauge_mob.id)
        if m then gauge_mob.x, gauge_mob.y = m.x, m.y end
        if not m or (m.hpp or 0) == 0 or m.status == 2 or m.status == 3 then
            chat(('%s defeated - the ??? should appear where it died.'):format(gauge_mob.name))
            gauge_mob = nil
        end
    end

    local q, d, hidden = nearest_qqq()
    if going then step_going(me) end

    -- debug: report every new entity whose name has a '?' in it
    if settings.debug then
        for _, m in pairs(windower.ffxi.get_mob_array()) do
            if m.name and m.name:find('?', 1, true) and not logged[m.id] then
                logged[m.id] = true
                chat(('[debug] "%s" id %d idx %d  %.1fy  targetable=%s  type=%s')
                    :format(m.name, m.id, m.index, yalms(m), tostring(m.valid_target), tostring(m.spawn_type)))
            end
        end
    end

    if not q then
        if gauge_mob then
            if settings.show_box then QB.show({gauge = gauge_mob.name}) else QB.hide() end
        else
            QB.hide()
        end
        return
    end

    local tag = hidden and ' (not targetable yet)' or ''
    local showing = QB.shown_here()
    local all_have = QB.all_have()
    if showing and not announced[q.id] then
        announced[q.id] = true
        windower.send_ipc_message('ls|seen|' .. q.id)
        if all_have then
            windower.add_to_chat(207, ('[LimbusScout] ??? nearby (%.1fy %s) - %s'):format(d, compass_of(me, q), QB.code_line()))
        else
            windower.add_to_chat(167, ('[LimbusScout] ??? nearby%s! %.1fy %s (%s). %s')
                :format(tag, d, side_of(me, q), compass_of(me, q), QB.code_line() or '//ls go to run to it.'))
        end
    end

    local player = windower.ffxi.get_player()
    if not hidden and settings.auto_target and not targeted[q.id] and d <= settings.target_range
       and not (QB.i_have_code and QB.i_have_code())
       and player and player.status == 0 then
        targeted[q.id] = true
        set_target(q)
    end

    if settings.show_box and showing and not all_have then
        QB.show({dist = d, dir = ('%s (%s)'):format(side_of(me, q), compass_of(me, q)), hidden = hidden})
    else QB.hide() end
end)

---------------------------------------------------------------- data bar
-- The floor/sector data cards (Temporary items). Each part: label, settings key, first item id.
-- The game's items go up to F7 / #5; how many each part really has is settings.floors.
local DATA_SETS = {
    Temenos  = {{'North', 'north', 9956}, {'West', 'west', 9963}, {'East', 'east', 9970}, {'Central', 'central', 9977}},
    Apollyon = {{'NW', 'nw', 9981}, {'SW', 'sw', 9986}, {'NE', 'ne', 9990}, {'SE', 'se', 9995}},
}
local MAX_FLOORS = {north = 7, west = 7, east = 7, central = 4, nw = 5, sw = 4, ne = 5, se = 4}
local ZONE_SET = {[37] = 'Temenos', [38] = 'Apollyon'}
-- left corner, right corner: each corner takes turns through its list (12 s each)
local MONSTERS = {Temenos = {{'aern'}, {'ultima'}}, Apollyon = {{'spheroid'}, {'omega'}}}
local SPRITE_FRAMES, SPRITE_FPS = 12, 8
local CHEST_SEQ = {0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11,
                   10, 9, 8, 7, 6, 5, 4, 3, 2, 1}
local DEMO_NAMES = {'Aldric', 'Brienne', 'Cairn', 'Dovra', 'Eshe', 'Faro'}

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

local images = require('images')
local MAP              -- the map module (lsmap.lua), set further down
local BONUS = {}       -- the 5k chest helpers, filled in further down
local B = {
    peers = {},          -- other windows: name -> {zone, ids = {[id] = true}, t}
    mine = {}, mine_sig = '', sent_t = -100,
    demo = false,
    ui = nil, sig = '',  -- the objects on screen, and what they were made for
    geo = nil,           -- {x, y, w, h} of the bar; btn = the fold button
    drag = nil, press_btn = false, ctrl = false, dirty = true, check_t = 0,
    icons = {}, icon_queue = {}, extractor = nil, frame = -1,
    prog = {},           -- floor progress (0-100) heard from the other windows: name -> {pct, t}
    my_pct = nil,        -- this character's progress, once the game's message for it is known
    rec = nil,           -- the recorder: {file, lines, seen = {id -> last payload}}
}
local ICON_DIR = windower.addon_path .. 'icons/items/'

local function theme() return themes[settings.bar.theme] or themes.slate end
-- the small bar keeps its own size for each layout (Down starts at the Across size until resized)
local function is_down() return not settings.bar.full and settings.bar.layout == 'down' end
local function bar_size()
    if is_down() and (tonumber(settings.bar.size_down) or 0) > 0 then return tonumber(settings.bar.size_down) end
    return settings.bar.size
end
local function set_bar_size(v)
    v = math.max(12, math.min(48, math.floor(v)))
    if is_down() then settings.bar.size_down = v else settings.bar.size = v end
    return v
end
local function floors(key)
    local n = tonumber(settings.floors and settings.floors[key]) or MAX_FLOORS[key]
    return math.max(1, math.min(MAX_FLOORS[key], math.floor(n)))
end

local function my_name() local p = windower.ffxi.get_player(); return p and p.name end
local function my_zone() local i = windower.ffxi.get_info(); return i and i.zone end

-- the cards this character carries (Temporary bag)
local function read_mine()
    local out, list = {}, {}
    local bag = windower.ffxi.get_items(3)
    if type(bag) == 'table' then
        for _, it in ipairs(bag) do
            if type(it) == 'table' and it.id and it.id >= 9956 and it.id <= 9998 then
                out[it.id] = true; list[#list + 1] = it.id
            end
        end
    end
    table.sort(list)
    return out, table.concat(list, ',')
end

local function send_mine(force)
    local name = my_name()
    if not name then return end
    windower.send_ipc_message(('ls|data|%s|%d|%s'):format(name, my_zone() or 0, B.mine_sig ~= '' and B.mine_sig or '-'))
    B.sent_t = os.clock()
end

-- icons: taken from the game's files once and kept in icons/items/<id>.bmp
-- Units (Temenos / Apollyon) come with the game's second currency page (0x118), which it sends when
-- asked (0x115, the same as opening Currencies 2). Matter: Alabaster (Temenos), Murky (Apollyon),
-- counted across all of this character's bags.
local MATTER = {Temenos = 9999, Apollyon = 10000}
local CODE_IDS = {Temenos = 10044, Apollyon = 10045}      -- the weekly Code (its icon marks who got it)
local MATTER_BAGS = {0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16}
B.units, B.matter, B.units_t, B.matter_t = {}, {}, -100, -100
local function commas(n)
    local s = tostring(math.floor(n))
    local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
    return (out:gsub('^,', ''))
end
local function count_matter(set_name)
    local id = MATTER[set_name]
    if not id then return nil end
    local n = 0
    for _, b in ipairs(MATTER_BAGS) do
        local bag = windower.ffxi.get_items(b)
        if type(bag) == 'table' then
            for _, it in ipairs(bag) do
                if type(it) == 'table' and it.id == id then n = n + (it.count or 0) end
            end
        end
    end
    return n
end
local function ask_units()
    local ok = pcall(function() packets.inject(packets.new('outgoing', 0x115, {})) end)
    if not ok then
        windower.packets.inject_outgoing(0x115, string.char(0x15, 0x03, 0, 0))
    end
end

local function icon_for(id)
    if B.icons[id] ~= nil then return B.icons[id] or nil end
    local p = ICON_DIR .. id .. '.bmp'
    if windower.file_exists(p) then B.icons[id] = p; return p end
    if not B.icon_queue[id] then B.icon_queue[id] = true; B.icon_queue[#B.icon_queue + 1] = id end
    return nil
end
local function extract_one()          -- one icon a frame, so the first showing doesn't stall
    local id = table.remove(B.icon_queue, 1)
    if not id then return false end
    if B.extractor == nil then
        local ok, m = pcall(require, 'icon_extractor')
        B.extractor = ok and m or false
    end
    if not B.extractor then B.icons[id] = false; return true end
    if not windower.dir_exists(windower.addon_path .. 'icons') then windower.create_dir(windower.addon_path .. 'icons') end
    if not windower.dir_exists(ICON_DIR) then windower.create_dir(ICON_DIR) end
    local p = ICON_DIR .. id .. '.bmp'
    if not windower.file_exists(p) then
        local tmp = p .. '.' .. (my_name() or 'x') .. '.tmp'    -- each window writes its own file, then moves it in
        local ok = pcall(B.extractor.item_by_id, id, tmp)
        if ok and windower.file_exists(tmp) then
            if windower.file_exists(p) then os.remove(tmp) else os.rename(tmp, p) end
        else
            os.remove(tmp)
        end
    end
    B.icons[id] = windower.file_exists(p) and p or false
    B.dirty = true
    return true
end

local function sprite_path(name, k)
    return ('%simages/%s/%02d.png'):format(windower.addon_path, name, k)
end

-- two letters of each name; three where two would be the same for two characters
local function short_names(list)
    local count = {}
    for _, c in ipairs(list) do local k = c.name:sub(1, 2):lower(); count[k] = (count[k] or 0) + 1 end
    for _, c in ipairs(list) do
        local n = count[c.name:sub(1, 2):lower()] > 1 and 3 or 2
        c.short = c.name:sub(1, 1):upper() .. c.name:sub(2, n):lower()
    end
end

-- what the bar shows now: the zone's set and the characters (or nil)
local function current()
    local set_name = B.demo and (ZONE_SET[my_zone()] or 'Temenos') or ZONE_SET[my_zone()]
    if not set_name then return nil end
    local chars = {}
    if B.demo then
        for i, n in ipairs(DEMO_NAMES) do
            local ids = {}
            for id = 9956, 9998 do if B.demo == 'full' or id % 3 == 0 or (id * 7 + i * 13) % 10 < 6 then ids[id] = true end end
            chars[#chars + 1] = {name = n, ids = ids, pct = math.floor((os.clock() * 6 + i * 23) % 101), mat = (i * 7) % 23}
        end
    else
        local me, zone, now = my_name(), my_zone(), os.clock()
        if me then chars[1] = {name = me, ids = B.mine} end
        for n, pr in pairs(B.peers) do
            if now - pr.t > 45 then B.peers[n] = nil
            elseif pr.zone == zone and n ~= me then chars[#chars + 1] = {name = n, ids = pr.ids} end
        end
        table.sort(chars, function(a, b) return a.name < b.name end)
        for _, c in ipairs(chars) do
            if c.name == me then c.pct = B.my_pct; c.mat = B.matter[set_name]
            else
                local pg = B.prog[c.name]; c.pct = pg and now - pg.t < 120 and pg.pct or nil
                local pm = B.peer_mat and B.peer_mat[c.name]; c.mat = pm and pm[set_name]
            end
        end
    end
    for _, c in ipairs(chars) do c.code = QB.code_of(c.name, set_name) end
    short_names(chars)
    return set_name, chars
end

local function rect(r, g, b, a)
    local o = images.new({color = {alpha = a or 255, red = r, green = g, blue = b},
        pos = {x = 0, y = 0}, size = {width = 1, height = 1}, draggable = false})
    o:hide(); return o
end
local function picture()
    local o = images.new({color = {alpha = 255, red = 255, green = 255, blue = 255}, texture = {fit = false},
        pos = {x = 0, y = 0}, size = {width = 32, height = 32}, draggable = false})
    o:hide(); return o
end
local function label(sz)
    local o = texts.new('', {pos = {x = 0, y = 0},
        text = {font = 'Arial', size = sz, stroke = {width = 1, alpha = 220, red = 0, green = 0, blue = 0}},
        bg = {visible = false}, flags = {draggable = false, bold = true}, padding = 0})
    o:hide(); return o
end

local function destroy_ui()
    if not B.ui then return end
    for _, o in ipairs(B.ui.all) do o:destroy() end
    B.ui = nil
end

-- the columns of a set: {id, group, n}, with the floors each part really has
local function set_cols(set_name)
    local cols = {}
    for gi, g in ipairs(DATA_SETS[set_name]) do
        for k = 1, floors(g[2]) do cols[#cols + 1] = {id = g[3] + k - 1, group = gi, n = k} end
    end
    return cols
end

-- (re)makes every piece for this set and these characters
local function build(set_name, chars)
    destroy_ui()
    local ui = {all = {}, groups = {}, cols = {}, rows = {}, spr = {}}
    local function keep(o) ui.all[#ui.all + 1] = o; return o end
    local fs = math.max(6, math.floor(bar_size() * 0.42))
    local first_full = #ui.all
    ui.glow = keep(rect(255, 205, 80, 0))                    -- the gold pulse once every card is in
    ui.glow:hide()
    ui.bg = keep(rect(0, 0, 0, 200))
    ui.edge = {keep(rect(255, 255, 255)), keep(rect(255, 255, 255)), keep(rect(255, 255, 255)), keep(rect(255, 255, 255))}
    ui.chest = keep(picture())
    ui.chest_lbl = keep(label(math.max(6, math.floor(bar_size() * 0.36))))
    ui.hband = keep(rect(255, 255, 255, 18))                  -- a faint band behind the title
    for k, list in ipairs(MONSTERS[set_name]) do ui.spr[k] = {names = list, img = keep(picture())} end
    ui.title = keep(label(math.max(7, fs + 2)))
    ui.sub = keep(label(math.max(6, fs - 1)))
    ui.uf = keep(label(math.max(6, fs - 1)))                -- full grid: "Temenos Units: 12,345"
    ui.mf_img = keep(picture())                               -- and the matter icon with "Alabaster Matter: 37"
    ui.mf = keep(label(math.max(6, fs - 1)))
    ui.uf2 = keep(label(math.max(6, fs - 1)))                -- the other zone's Units, under this zone's
    ui.mf2_img = keep(picture())                              -- the other zone's matter, under it
    ui.mf2 = keep(label(math.max(6, fs - 1)))
    ui.btn = keep(label(math.max(6, fs)))
    for gi, g in ipairs(DATA_SETS[set_name]) do
        ui.groups[gi] = {t = keep(label(fs)), line = keep(rect(255, 255, 255, 180))}
    end
    for _, c in ipairs(set_cols(set_name)) do
        c.glow = keep(rect(80, 215, 110, 255))                  -- green frame: everyone has this card
        c.back = keep(rect(40, 44, 58, 255))
        c.img = keep(picture())
        c.num = keep(label(math.max(6, fs - 1)))
        c.cells = {}
        for ri = 1, #chars do c.cells[ri] = keep(rect(50, 54, 66, 255)) end
        ui.cols[#ui.cols + 1] = c
    end
    for ri = 1, #chars do local pe = keep(rect(255, 255, 255, 120)); ui.rows[ri] = {t = keep(label(fs)), pe = pe, pb = keep(rect(30, 30, 40, 255)), pf = keep(rect(80, 200, 110, 255)), mi = keep(picture()), mn = keep(label(math.max(6, fs - 1))), bk = keep(label(math.max(6, fs - 2))), cd = keep(picture()), ck = keep(picture())} end
    -- which pieces belong to the full grid only (the frame, monsters and button are shared)
    ui.full_objs = {ui.hband, ui.title, ui.sub, ui.uf, ui.mf_img, ui.mf, ui.uf2, ui.mf2_img, ui.mf2}
    for _, gr in ipairs(ui.groups) do ui.full_objs[#ui.full_objs + 1] = gr.t; ui.full_objs[#ui.full_objs + 1] = gr.line end
    for _, c in ipairs(ui.cols) do
        for _, o in ipairs({c.glow, c.back, c.img, c.num}) do ui.full_objs[#ui.full_objs + 1] = o end
        for _, o in ipairs(c.cells) do ui.full_objs[#ui.full_objs + 1] = o end
    end
    for _, rw in ipairs(ui.rows) do for _, o in ipairs({rw.t, rw.pe, rw.pb, rw.pf, rw.mi, rw.mn, rw.bk, rw.cd, rw.ck}) do ui.full_objs[#ui.full_objs + 1] = o end end
    -- the compact bar's own pieces
    local C = {objs = {}, letters = {}, pips = {}, chars = {}}
    local function keepc(o) keep(o); C.objs[#C.objs + 1] = o; return o end
    C.left = keepc(label(math.max(7, fs)))
    C.title = keepc(label(math.max(7, fs + 2)))
    C.count = keepc(label(math.max(6, fs)))
    C.hl = keepc(rect(255, 255, 255, 255))
    C.div = keepc(rect(255, 255, 255, 70))
    C.div2 = keepc(rect(255, 255, 255, 70))                   -- the Down layout's second divider
    C.units = keepc(label(math.max(6, fs - 1)))              -- "Units: 12,345", bottom left
    C.mat_img = keepc(picture())                               -- the zone's matter and how many you have, bottom right
    C.mat_n = keepc(label(math.max(6, fs - 1)))
    C.selbg = keepc(rect(255, 210, 90, 40))                   -- the part you're in: a faint fill and a gold frame
    C.sel = {keepc(rect(255, 210, 90)), keepc(rect(255, 210, 90)), keepc(rect(255, 210, 90)), keepc(rect(255, 210, 90))}
    C.fl_ul = keepc(rect(235, 60, 60, 255))                   -- the floor you're on: a red line under its square
    C.fl_n = keepc(texts.new('', {pos = {x = 0, y = 0}, text = {font = 'Arial', size = math.max(6, fs - 1), stroke = {width = 0}},
        bg = {alpha = 235, red = 30, green = 12, blue = 12, visible = true}, flags = {draggable = false, bold = true}, padding = 0}))   -- and its number above it
    for gi = 1, #DATA_SETS[set_name] do C.letters[gi] = keepc(label(math.max(6, fs - 1))) end
    for ci = 1, #ui.cols do C.pips[ci] = keepc(rect(50, 54, 66, 255)) end
    for ri = 1, #chars do
        C.chars[ri] = {t = keepc(label(fs)), pe = keepc(rect(255, 255, 255, 140)), pb = keepc(rect(18, 18, 26, 255)),
                       pf = keepc(rect(80, 200, 110, 255)), n = keepc(label(math.max(6, fs - 1))),
                       mi = keepc(picture()), mn = keepc(label(math.max(6, fs - 1))), cd = keepc(picture()), ck = keepc(picture())}
    end
    -- the "who's missing it" popup: text with its own background, so nothing shows through it
    C.tip = keepc(texts.new('', {pos = {x = 0, y = 0}, text = {font = 'Arial', size = math.max(7, fs),
        stroke = {width = 0}}, bg = {alpha = 235, red = 10, green = 12, blue = 20, visible = true},
        flags = {draggable = false, bold = true}, padding = 3}))
    C.tip:hide()
    ui.c = ui.c or C
    B.ui, B.frame = ui, -1
    B.ui_gen = (B.ui_gen or 0) + 1                            -- the mini map redraws itself on top of new pieces
end

local function place(o, x, y, w, h) o:pos(math.floor(x), math.floor(y)); if w then o:size(math.max(1, math.floor(w)), math.max(1, math.floor(h))) end; o:show() end

-- which part you are in now (index into DATA_SETS[set_name]), from the floor name the game sends
-- (e.g. "North_Tower_F2"); the demo pretends you're in the first part
local function current_part(set_name)
    if B.demo then return 1 end
    -- Temenos: the map knows the floor from where you stand too (the game stops naming it in the lobby)
    if set_name == 'Temenos' and MAP and MAP.where then
        local k = MAP.where()
        local part = k and k ~= 'TENT' and ({TN = 'north', TW = 'west', TE = 'east', TC = 'central'})[k:sub(1, 2)]
        if k then
            for gi, g in ipairs(DATA_SETS[set_name]) do if g[2] == part then return gi end end
            return nil                                     -- the entrance: no part
        end
    end
    -- Apollyon: the game keeps the wing's name in the lobby, so ask the map where you stand
    if set_name == 'Apollyon' and MAP and MAP.where then
        local k = MAP.where()
        if k and k:match('^AENT') then return nil end              -- the lobby: no sector
        local w = k and k:match('^A([NS][EW])')
        if w then
            for gi, g in ipairs(DATA_SETS[set_name]) do if g[2] == w:lower() then return gi end end
        end
    end
    local n = (B.floor_name or ''):lower()
    if n == '' then return nil end
    local key
    if set_name == 'Apollyon' then
        if n:find('north_?west') or n:find('%f[%a]nw%f[%A]') then key = 'nw'
        elseif n:find('south_?west') or n:find('%f[%a]sw%f[%A]') then key = 'sw'
        elseif n:find('north_?east') or n:find('%f[%a]ne%f[%A]') then key = 'ne'
        elseif n:find('south_?east') or n:find('%f[%a]se%f[%A]') then key = 'se' end
    else
        if n:find('cent') then key = 'central'
        elseif n:find('north') then key = 'north'
        elseif n:find('west') then key = 'west'
        elseif n:find('east') then key = 'east' end
    end
    for gi, g in ipairs(DATA_SETS[set_name] or {}) do if g[2] == key then return gi end end
    return nil
end

-- the floor you're on (1, 2, ...) in the part you're in, or nil
local function current_floor(set_name)
    if B.demo then return 2 end
    local fl = tonumber((B.floor_name or ''):lower():match('f(%d)'))
    if not fl and MAP and MAP.where then
        local k = MAP.where()
        fl = k and tonumber(k:match('^T[NWEC](%d)$') or k:match('^A[NS][EW](%d)$'))
    end
    return fl
end

local function hide_bar()
    if MAP then MAP.mini_off() end
    if B.menu then for _, it in ipairs(B.menu.items) do it.o:destroy() end; B.menu = nil end
    if B.ui then for _, o in ipairs(B.ui.all) do o:hide() end end
    B.geo = nil
end

-- full or short names on the small bar (right-click menu, or //ls names full|short)
local function bar_name(c) return settings.bar.names == 'short' and c.short or c.name end

-- the Code icon in front of a character's name: shown once they got this week's Code
local function code_mark(o, c, set_name, x, y, size, ck)
    local p = c.code and icon_for(CODE_IDS[set_name])
    if p then o:path(p); place(o, x, y, size, size) else o:hide() end
    if ck then                                              -- the green tick, like the full grid
        if p then
            local ks = math.max(7, math.floor(size * 0.75))
            ck:path(windower.addon_path .. 'images/check.png')
            place(ck, x + size - ks + math.floor(ks * 0.25), y + size - ks + math.floor(ks * 0.25), ks, ks)
        else ck:hide() end
    end
end
local function any_code(chars)
    for _, c in ipairs(chars) do if c.code then return true end end
    return false
end

-- what the popup says for the thing under the mouse (a card square, a character, the chest...)
local function tip_text(h, set_name, chars, held, ncols, nchar, done, has_code, opening, left_n)
    local ui = B.ui
    local txt
    if h.chest then
        local me = my_name() or 'You'
        if opening then txt = 'Chest opened!'
        elseif done and has_code then txt = ('Every card is in, and %s holds the %s Code - two chests to open'):format(me, set_name)
        elseif done then txt = 'Every card is in - open a chest'
        else txt = ('%s holds the %s Code - it opens a chest'):format(me, set_name) end
        -- where each character's 5k chest can be
        local where = {}
        for _, c in ipairs(chars) do
            local bk = BONUS.text and BONUS.text(c.name, set_name, false)
            if bk then where[#where + 1] = c.short .. ' ' .. bk end
        end
        if #where > 0 then txt = txt .. ' | 5k: ' .. table.concat(where, ', ') end
    elseif h.left then
        local me = my_name() or 'You'
        if left_n then txt = ('%s may collect data %d more time%s this week'):format(me, left_n, left_n == 1 and '' or 's')
        else txt = 'Times left to collect data this week: not known yet (shown after opening a chest)' end
    elseif h.char then
        -- a character: full name, cards held, and the floor's data bar
        local c = chars[h.char]
        txt = ('%s: %d/%d cards'):format(c.name, held[h.char], ncols)
        local lo = QB.left_of(c.name, set_name)
        if lo then txt = txt .. (', data %d/5 left'):format(lo) end
        if c.pct then txt = txt .. (', data bar %d%%'):format(c.pct) end
        if c.code == true then txt = txt .. ', has this week\'s Code' elseif c.code == false then txt = txt .. ', still needs this week\'s Code' end
        local missing = {}
        for _, col in ipairs(ui.cols) do
            if not c.ids[col.id] then
                local g = DATA_SETS[set_name][col.group][1]
                missing[#missing + 1] = ((#g <= 2) and (g .. '-#') or (g:sub(1, 1) .. '-F')) .. col.n
            end
        end
        if #missing > 0 and #missing <= 8 then txt = txt .. ' - needs ' .. table.concat(missing, ' ') end
        local bk = BONUS.text and BONUS.text(c.name, set_name, true)
        if bk then txt = txt .. ' - 5k chest: ' .. bk end
    else
        local col = ui.cols[h.ci]
        local miss = {}
        for _, c in ipairs(chars) do if not c.ids[col.id] then miss[#miss + 1] = c.name end end
        local where = (#h.part <= 2) and (h.part .. ' #' .. h.n) or (h.part .. ' F' .. h.n)
        if nchar == 0 then txt = where
        elseif #miss == 0 then txt = where .. ': everyone has it'
        elseif #miss == nchar then txt = where .. ': nobody has it yet'
        else txt = where .. ': missing ' .. table.concat(miss, ', ') end
    end
    return txt
end

-- the compact bar: line 1 = zone, count and one square per card; line 2 = each character
local function hide_list(list) for _, o in ipairs(list) do o:hide() end end
local function draw_compact(set_name, chars)
    local ui, T = B.ui, theme()
    local C = ui.c
    hide_list(ui.full_objs)
    C.div2:hide()
    local s = settings.bar.size
    local pad = math.max(3, math.floor(s * 0.25))
    local fs = math.max(7, math.floor(s * 0.42) + 2)
    local nfs = math.max(6, math.floor(s * 0.42))
    local l1, l2 = math.floor(s * 1.0), math.floor(s * 0.9)
    local H = pad * 2 + l1 + l2
    local mon = settings.bar.monsters
    local ms = mon and (H - 4) or 0
    local ps, pg, gg = math.max(4, math.floor(s * 0.42)), math.max(1, math.floor(s * 0.1)), math.max(3, math.floor(s * 0.3))
    local ncols, ngroups = #ui.cols, #DATA_SETS[set_name]
    local nchar = #chars

    -- who has what
    local full = 0
    for _, col in ipairs(ui.cols) do
        local n = 0
        for _, c in ipairs(chars) do if c.ids[col.id] then n = n + 1 end end
        col.count = n
        if nchar > 0 and n == nchar then full = full + 1 end
    end
    local held = {}
    for ri, c in ipairs(chars) do
        local n = 0
        for _, col in ipairs(ui.cols) do if c.ids[col.id] then n = n + 1 end end
        held[ri] = n
    end
    local done = full == ncols

    -- sizes
    local title = set_name:upper() .. (B.demo and ' (demo)' or '')
    local count = ('%d/%d'):format(full, ncols)
    -- text widths: a guess the first time, then the real width once the game has drawn it
    local function measured(o, txt, guess)
        if o:text() == txt then
            local w = o:extents()
            if w and w > 0 then return math.max(math.floor(w), math.floor(guess * 0.85)) end
        else
            B.dirty_again = true                                 -- measure on the next pass
        end
        return guess
    end
    local tw = measured(C.title, title, math.floor(#title * fs * 1.0))
    -- "3/5": how many more times this character may collect data this week
    local left_txt, left_n = QB.left_text(set_name)
    local lw0 = left_txt and (measured(C.left, left_txt, math.floor(#left_txt * nfs * 0.9)) + pad + 2) or 0
    local cw = measured(C.count, count, math.floor(#count * nfs * 0.8))
    local lw = math.floor(nfs * 0.95)                        -- a part's letter (N, W, NW...)
    local pips_w = 0
    local function letter_w(key) return math.floor(((#key <= 2) and 2.3 or 1.15) * nfs) + 3 end
    for _, g in ipairs(DATA_SETS[set_name]) do pips_w = pips_w + letter_w(g[2]) + floors(g[2]) * (ps + pg) + gg end
    local line1_w = lw0 + tw + pad + cw + pad * 2 + pips_w
    -- progress bars only once a character's progress is known (no empty boxes)
    local prog = false
    if settings.bar.progress then for _, c in ipairs(chars) do if c.pct then prog = true; break end end end
    local name_w, bar_w, cnt_w = math.floor(nfs * 2.2), prog and math.floor(s * 1.5) or 0, math.floor(nfs * 2.1)
    for ri, c in ipairs(chars) do                               -- wide enough for the longest name shown
        local nm = bar_name(c)
        name_w = math.max(name_w, measured(C.chars[ri].t, nm, math.floor(#nm * nfs * 0.72)) + math.floor(nfs * 0.6))
    end
    local any_mat = false
    for _, c in ipairs(chars) do if c.mat then any_mat = true; break end end
    local mat_w = any_mat and math.floor(nfs * 3.4) or 0          -- each character's matter: icon + number
    local cdw = any_code(chars) and math.floor(nfs * 1.7) + 2 or 0   -- the Code icon in front of the name
    local ew = cdw + name_w + (prog and bar_w + 4 or 0) + cnt_w + mat_w + math.floor(s * 0.7)
    local line2_w = math.max(0, nchar * ew - math.floor(s * 0.7))
    -- the corners of line 2: Units on the left, the zone's matter on the right; the names sit
    -- centred between them
    local units_n, mat_n = B.units[set_name], B.matter[set_name]
    if B.demo then units_n, mat_n = units_n or 12450, mat_n or 37 end
    local units_txt = units_n and ('Units: ' .. commas(units_n)) or nil
    local mat_txt = mat_n and commas(mat_n) or nil
    local mi = math.floor(nfs * 1.6)                            -- matter icon size
    local uw = units_txt and measured(C.units, units_txt, math.floor(#units_txt * nfs * 0.72)) or 0
    local mw = mat_txt and (mi + 3 + measured(C.mat_n, mat_txt, math.floor(#mat_txt * nfs * 0.75))) or 0
    local cgap = math.floor(s * 0.9)
    local side = math.max(uw, mw)                               -- same room both sides keeps the names centred
    local line2_full = (side > 0) and (side * 2 + cgap * 2 + line2_w) or line2_w
    local content_w = math.max(line1_w, line2_full)
    local btn_w = math.floor(fs * 1.6)
    -- the chest: once every card is in, or while this character holds an unused Code
    local has_code = QB.holding_code(set_name)
    -- the chest opening plays for a few seconds after you open a real one
    local opening = B.chest_open_t and (os.clock() - B.chest_open_t) < 4
    local can_open = done or has_code or opening
    local lfs = math.max(6, math.floor(s * 0.36))
    local lbl_h = math.floor(lfs * 1.35)
    local cs = math.floor(H - 4 - lbl_h)
    local W = pad + (mon and ms + pad or 0) + content_w + pad + (can_open and cs + pad or 0) + (mon and ms + pad or 0) + btn_w

    local ws = windower.get_windower_settings()
    if B.anchor then settings.bar.x, settings.bar.y = math.floor(B.anchor.cx - W / 2), B.anchor.y; B.anchor = nil; settings:save() end
    if MAP then MAP.mini_off() end
    if settings.bar.x < 0 then settings.bar.x, settings.bar.y = math.floor((ws.ui_x_res - W) / 2), math.floor(ws.ui_y_res * 0.12) end
    settings.bar.x = math.max(0, math.min(settings.bar.x, ws.ui_x_res - W))
    settings.bar.y = math.max(0, math.min(settings.bar.y, ws.ui_y_res - H))
    local x, y = settings.bar.x, settings.bar.y

    -- frame
    local bg, bd, cel = T.bg, T.border, T.cells
    ui.bg:color(bg[1], bg[2], bg[3]); ui.bg:alpha(bg[4]); place(ui.bg, x, y, W, H)
    for _, e in ipairs(ui.edge) do if bd then e:color(bd[1], bd[2], bd[3]); e:alpha(bd[4]) else e:hide() end end
    if bd then
        local bw = bd[5] or 1
        place(ui.edge[1], x, y, W, bw); place(ui.edge[2], x, y + H - bw, W, bw)
        place(ui.edge[3], x, y, bw, H); place(ui.edge[4], x + W - bw, y, bw, H)
    end
    local acc = bd or {200, 210, 235}
    local empty = cel and {math.floor(cel[1] * 0.3), math.floor(cel[2] * 0.3), math.floor(cel[3] * 0.3)} or {50, 54, 66}

    -- monsters: one each side, as tall as the bar
    for k, sp in ipairs(ui.spr) do
        if mon then
            local sx = (k == 1) and (x + pad) or (x + W - pad - btn_w - ms)
            sp.img:size(ms, ms); sp.img:pos(math.floor(sx), math.floor(y + 2)); sp.img:show()
        else sp.img:hide() end
    end
    B.frame = -1

    -- line 1
    local x0 = x + pad + (mon and ms + pad or 0)
    local y1, y2 = y + pad, y + pad + l1
    C.title:text(title)
    if done then C.title:color(140, 235, 140) else C.title:color(255, 222, 150) end
    place(C.title, x0, y1 + (l1 - fs * 1.35) / 2)
    C.count:text(count)
    if done then C.count:color(140, 235, 140) else C.count:color(200, 200, 210) end
    place(C.count, x0 + tw + pad, y1 + (l1 - nfs * 1.35) / 2 + 1)
    local off1 = math.floor((content_w - line1_w) / 2)
    if left_txt then
        C.left:text(left_txt)
        if left_n == 0 then C.left:color(255, 120, 110) elseif left_n then C.left:color(150, 215, 255) else C.left:color(160, 160, 170) end
        place(C.left, x0 + off1, y1 + (l1 - fs * 1.35) / 2 + 1)
    else
        C.left:hide()
    end
    off1 = off1 + lw0
    C.title:pos(math.floor(x0 + off1), math.floor(y1 + (l1 - fs * 1.35) / 2))
    C.count:pos(math.floor(x0 + off1 + tw + pad), math.floor(y1 + (l1 - nfs * 1.35) / 2 + 1))
    local px = x0 + off1 + tw + pad + cw + pad * 2
    local py = y1 + math.floor((l1 - ps) / 2)
    local hit = {}
    if can_open then hit[#hit + 1] = {x = x0 + content_w + pad, y = y + 1, w = cs, h = cs + lbl_h, chest = true, idx = #hit + 1} end
    if left_txt then hit[#hit + 1] = {x = x0 + off1 - lw0, y = y1, w = lw0, h = l1, left = true, idx = #hit + 1} end
    local ci = 0
    local hov = B.hover
    C.hl:hide()
    local cur = current_part(set_name)
    C.selbg:hide(); for _, e in ipairs(C.sel) do e:hide() end
    C.fl_ul:hide(); C.fl_n:hide()
    local cur_fl = cur and current_floor(set_name)
    for gi, g in ipairs(DATA_SETS[set_name]) do
        local le = C.letters[gi]
        local gx0 = px
        le:text(g[2]:upper():sub(1, (#g[2] <= 2) and 2 or 1))
        if gi == cur then le:color(255, 220, 110) else le:color(acc[1], acc[2], acc[3]) end
        place(le, px, y1 + (l1 - (nfs - 1) * 1.35) / 2)
        px = px + letter_w(g[2])
        for k = 1, floors(g[2]) do
            ci = ci + 1
            local col, pip = ui.cols[ci], C.pips[ci]
            local n = col.count
            if nchar > 0 and n == nchar then pip:color(80, 215, 110)             -- everyone: solid green
            elseif n >= math.max(1, math.ceil(nchar * 0.6)) then pip:color(240, 200, 70)   -- most: yellow
            elseif n > 0 then pip:color(140, 115, 45)                             -- some: dim yellow
            else pip:color(empty[1], empty[2], empty[3]) end
            if hov == #hit + 1 then place(C.hl, px - 1, py - 1, ps + 2, ps + 2) end
            place(pip, px, py, ps, ps)
            if gi == cur and k == cur_fl then
                place(C.fl_ul, px - 1, py + ps + 1, ps + 2, 2)
                -- the number sits on the top of the gold frame, on its own dark patch
                local nfs2 = math.max(6, nfs - 1)
                C.fl_n:size(nfs2); C.fl_n:text(tostring(k)); C.fl_n:color(255, 110, 100)
                place(C.fl_n, px + ps / 2 - nfs2 * 0.4, math.max(y + 1, py - 3 - nfs2 * 0.8))
            end
            hit[#hit + 1] = {x = px - 1, y = py - 2, w = ps + pg + 1, h = ps + 4, ci = ci, part = g[1], n = k, idx = #hit + 1}
            px = px + ps + pg
        end
        if gi == cur then
            local fx0, fx1 = gx0 - 3, px - pg + 3
            local fy0 = math.max(y + 1, math.min(py - 3, y1 + (l1 - nfs * 1.35) / 2 - 1))
            local fy1 = math.min(y2 - 2, math.max(py + ps + 3, y1 + (l1 + nfs * 1.35) / 2 + 1))
            place(C.selbg, fx0, fy0, fx1 - fx0, fy1 - fy0)
            place(C.sel[1], fx0, fy0, fx1 - fx0, 1); place(C.sel[2], fx0, fy1 - 1, fx1 - fx0, 1)
            place(C.sel[3], fx0, fy0, 1, fy1 - fy0); place(C.sel[4], fx1 - 1, fy0, 1, fy1 - fy0)
        end
        px = px + gg
    end

    -- line 2: each character
    -- a faint line between the two rows
    C.div:color(acc[1], acc[2], acc[3]); C.div:alpha(70)
    place(C.div, x0, y2 - 1, content_w, 1)
    local ex = x0 + math.floor((content_w - line2_w) / 2)
    if units_txt then
        C.units:text(units_txt); C.units:color(200, 215, 235)
        place(C.units, x0, y2 + (l2 - (nfs - 1) * 1.35) / 2 + 1)
    else C.units:hide() end
    if mat_txt then
        local p = icon_for(MATTER[set_name])
        local mx = x0 + content_w - mw
        if p then C.mat_img:path(p); place(C.mat_img, mx, y2 + math.floor((l2 - mi) / 2), mi, mi) else C.mat_img:hide() end
        C.mat_n:text(mat_txt); C.mat_n:color(235, 225, 200)
        place(C.mat_n, mx + mi + 3, y2 + (l2 - (nfs - 1) * 1.35) / 2 + 1)
    else C.mat_img:hide(); C.mat_n:hide() end
    local bh = math.max(4, math.floor(s * 0.38))
    for ri, c in ipairs(chars) do
        local e = C.chars[ri]
        local exc = ex
        local cds = math.floor(nfs * 1.7)
        if cdw > 0 then code_mark(e.cd, c, set_name, exc, y2 + math.floor((l2 - cds) / 2), cds, e.ck) else e.cd:hide(); e.ck:hide() end
        ex = ex + cdw
        e.t:text(bar_name(c))
        if held[ri] == ncols then e.t:color(120, 230, 120) else e.t:color(230, 230, 230) end
        place(e.t, ex, y2 + (l2 - nfs * 1.35) / 2)
        e.n:text(tostring(held[ri]))
        if held[ri] == ncols then e.n:color(120, 230, 120) else e.n:color(190, 190, 200) end
        place(e.n, ex + name_w, y2 + (l2 - (nfs - 1) * 1.35) / 2 + 1)
        local bx = ex + name_w + cnt_w
        if prog and c.pct then
            local by = y2 + math.floor((l2 - bh) / 2)
            e.pe:color(acc[1], acc[2], acc[3]); e.pe:alpha(170)
            place(e.pe, bx - 1, by - 1, bar_w + 2, bh + 2)
            place(e.pb, bx, by, bar_w, bh)
            if c.pct > 0 then
                if c.pct >= 100 then e.pf:color(255, 210, 90) else e.pf:color(80, 200, 110) end
                place(e.pf, bx, by, math.max(1, bar_w * math.min(100, c.pct) / 100), bh)
            else e.pf:hide() end
        else
            e.pe:hide(); e.pb:hide(); e.pf:hide()
        end
        if c.mat then
            local mx2 = bx + (prog and bar_w + 4 or 0)
            local mis = math.floor(nfs * 1.3)
            local mp = icon_for(MATTER[set_name])
            if mp then e.mi:path(mp); place(e.mi, mx2, y2 + math.floor((l2 - mis) / 2), mis, mis) else e.mi:hide() end
            e.mn:text(tostring(c.mat)); e.mn:color(235, 225, 200)
            place(e.mn, mx2 + mis + 2, y2 + (l2 - (nfs - 1) * 1.35) / 2 + 1)
        else e.mi:hide(); e.mn:hide() end
        hit[#hit + 1] = {x = exc - 2, y = y2, w = ew - math.floor(s * 0.3), h = l2, char = ri, idx = #hit + 1}
        ex = exc + ew
    end

    -- fold button: [+] opens the full grid
    ui.btn:text('[+]'); ui.btn:color(acc[1], acc[2], acc[3])
    local bx, by = x + W - pad - btn_w + 2, y + pad
    place(ui.btn, bx, by)

    -- who's missing the card under the mouse
    if hov and hit[hov] then
        local h = hit[hov]
        local txt = tip_text(h, set_name, chars, held, ncols, nchar, done, has_code, opening, left_n)
        C.tip:text(' ' .. txt .. ' ')
        C.tip:color(255, 235, 190)
        local ty = h.char and (y + H + 2) or (y - math.floor(fs * 2.1))
        if ty < 0 then ty = y + H + 2 end
        local tx = h.x
        if h.chest then                                         -- right-align next to the chest
            local tw2 = C.tip:extents()
            if not tw2 or tw2 <= 0 or C.tip:text() ~= ' ' .. txt .. ' ' then tw2 = #txt * fs * 0.62 end
            tx = math.max(x, h.x + h.w - tw2)
        end
        place(C.tip, tx, ty)
    else
        C.tip:hide()
    end

    B.geo = {x = x, y = y, w = W, h = H, btn = {x = bx - 3, y = by - 2, w = btn_w + 4, h = fs * 1.6}, pips = hit}
    if can_open then
        ui.done = {chest = {x = x0 + content_w + pad, y = y + 2 + lbl_h, s = cs}, opening = opening}
        -- what the chest is for, above it
        local lbl = opening and 'Opened!' or (done and has_code and 'Code + Cards') or (has_code and 'Code') or 'All Cards'
        ui.chest_lbl:text(lbl)
        if opening then ui.chest_lbl:color(140, 235, 140) else ui.chest_lbl:color(255, 215, 110) end
        place(ui.chest_lbl, x0 + content_w + pad + cs / 2 - #lbl * lfs * 0.33, y + 1)
    else
        ui.done = nil; ui.chest:hide(); ui.chest_lbl:hide(); ui.glow:hide()
    end
    B.frame = -1
end

-- the compact bar standing up (//ls layout down): a monster, the zone, one row per part
-- with its card squares, one row per character, Units and matter, the chest, the other monster
local function draw_down(set_name, chars)
    local ui, T = B.ui, theme()
    local C = ui.c
    hide_list(ui.full_objs)
    C.div:hide(); C.div2:hide()
    local s = bar_size()
    local pad = math.max(3, math.floor(s * 0.25))
    local fs = math.max(7, math.floor(s * 0.42) + 2)
    local nfs = math.max(6, math.floor(s * 0.42))
    local lh = math.floor(s * 0.9)                              -- one line
    local ps, pg = math.max(4, math.floor(s * 0.42)), math.max(1, math.floor(s * 0.1))
    local gap = math.max(2, math.floor(s * 0.2))
    local mon = settings.bar.monsters
    local ms = mon and math.floor(s * 3.2) or 0
    local ms1 = (mon and ui.spr[1].names[1] == 'spheroid') and math.floor(ms * 0.8) or ms   -- the pod a little smaller
    local ncols, nchar = #ui.cols, #chars
    local groups = DATA_SETS[set_name]

    local full = 0
    for _, col in ipairs(ui.cols) do
        local n = 0
        for _, c in ipairs(chars) do if c.ids[col.id] then n = n + 1 end end
        col.count = n
        if nchar > 0 and n == nchar then full = full + 1 end
    end
    local held = {}
    for ri, c in ipairs(chars) do
        local n = 0
        for _, col in ipairs(ui.cols) do if c.ids[col.id] then n = n + 1 end end
        held[ri] = n
    end
    local done = full == ncols

    local function measured(o, txt, guess)
        if o:text() == txt then
            local w = o:extents()
            if w and w > 0 then return math.max(math.floor(w), math.floor(guess * 0.85)) end
        else
            B.dirty_again = true
        end
        return guess
    end
    local title = set_name:upper() .. (B.demo and ' (demo)' or '')
    local count = ('%d/%d'):format(full, ncols)
    local tw = measured(C.title, title, math.floor(#title * fs * 1.0))
    local cw = measured(C.count, count, math.floor(#count * nfs * 0.8))
    local left_txt, left_n = QB.left_text(set_name)
    local lwid = left_txt and measured(C.left, left_txt, math.floor(#left_txt * nfs * 0.9)) or 0
    local function letter_w(key) return math.floor(((#key <= 2) and 2.3 or 1.15) * nfs) + 3 end
    local lw_max, most = 0, 0
    for _, g in ipairs(groups) do lw_max = math.max(lw_max, letter_w(g[2])); most = math.max(most, floors(g[2])) end
    local numw = math.floor(nfs * 1.6) + 8                                         -- room for the floor number at the row's end
    local cards_w = lw_max + most * (ps + pg) - pg + numw
    local prog = false
    if settings.bar.progress then for _, c in ipairs(chars) do if c.pct then prog = true; break end end end
    local name_w, bar_w, cnt_w = math.floor(nfs * 2.2), prog and math.floor(s * 1.5) or 0, math.floor(nfs * 2.1)
    -- full names here: the name column is as wide as the longest one
    for ri, c in ipairs(chars) do
        local nm = bar_name(c)
        name_w = math.max(name_w, measured(C.chars[ri].t, nm, math.floor(#nm * nfs * 0.72)) + math.floor(nfs * 0.6))
    end
    local any_mat = false
    for _, c in ipairs(chars) do if c.mat then any_mat = true; break end end
    local mat_w = any_mat and math.floor(nfs * 4.4) or 0
    local cdw = any_code(chars) and math.floor(nfs * 1.7) + 3 or 0   -- the Code icon in front of the name
    local row_w = cdw + name_w + cnt_w + (prog and bar_w + 4 or 0) + mat_w
    local units_n, mat_n = B.units[set_name], B.matter[set_name]
    if B.demo then units_n, mat_n = units_n or 12450, mat_n or 37 end
    local units_txt = units_n and ('Units: ' .. commas(units_n)) or nil
    local mat_txt = mat_n and commas(mat_n) or nil
    local mi = math.floor(nfs * 2.1)
    local uw = units_txt and measured(C.units, units_txt, math.floor(#units_txt * nfs * 0.72)) or 0
    local mw = mat_txt and (mi + 3 + measured(C.mat_n, mat_txt, math.floor(#mat_txt * nfs * 0.75))) or 0
    local um_gap = (uw > 0 and mw > 0) and math.floor(s * 0.8) or 0
    local um_w = uw + um_gap + mw
    local btn_w = math.floor(fs * 1.6)
    local has_code = QB.holding_code(set_name)
    local opening = B.chest_open_t and (os.clock() - B.chest_open_t) < 4
    local can_open = done or has_code or opening
    local lfs = math.max(6, math.floor(s * 0.36))
    local lbl_h = math.floor(lfs * 1.35)
    local cs = math.floor(s * 2.3)
    local content_w = math.max(tw + pad + cw + btn_w * 2, lwid, cards_w, row_w, um_w, ms, can_open and cs or 0)
    local W = pad * 2 + content_w
    local rh = math.max(ps + 8, math.floor((nfs + 1) * 1.35) + 4)    -- one part's row of cards
    local H = pad + (mon and ms1 + gap or 0) + lh + (left_txt and lh or 0)
            + gap + 1 + gap + #groups * rh + gap + 1 + gap + nchar * lh
            + ((units_txt or mat_txt) and gap + lh or 0) + (can_open and gap + lbl_h + math.floor(cs * 0.2) + cs or 0)
            + (mon and gap + ms or 0) + pad

    local ws = windower.get_windower_settings()
    if B.anchor then settings.bar.x, settings.bar.y = math.floor(B.anchor.cx - W / 2), B.anchor.y; B.anchor = nil; settings:save() end
    if MAP then MAP.mini_off() end
    if settings.bar.x < 0 then settings.bar.x, settings.bar.y = math.floor((ws.ui_x_res - W) / 2), math.floor(ws.ui_y_res * 0.12) end
    settings.bar.x = math.max(0, math.min(settings.bar.x, ws.ui_x_res - W))
    settings.bar.y = math.max(0, math.min(settings.bar.y, ws.ui_y_res - H))
    local x, y = settings.bar.x, settings.bar.y
    local x0, cx = x + pad, x + W / 2

    local bg, bd, cel = T.bg, T.border, T.cells
    ui.bg:color(bg[1], bg[2], bg[3]); ui.bg:alpha(bg[4]); place(ui.bg, x, y, W, H)
    for _, e in ipairs(ui.edge) do if bd then e:color(bd[1], bd[2], bd[3]); e:alpha(bd[4]) else e:hide() end end
    if bd then
        local bw = bd[5] or 1
        place(ui.edge[1], x, y, W, bw); place(ui.edge[2], x, y + H - bw, W, bw)
        place(ui.edge[3], x, y, bw, H); place(ui.edge[4], x + W - bw, y, bw, H)
    end
    local acc = bd or {200, 210, 235}
    local empty = cel and {math.floor(cel[1] * 0.3), math.floor(cel[2] * 0.3), math.floor(cel[3] * 0.3)} or {50, 54, 66}

    local yy = y + pad
    local hit = {}
    -- the first monster on top
    if mon then place(ui.spr[1].img, cx - ms1 / 2, yy, ms1, ms1); yy = yy + ms1 + gap else ui.spr[1].img:hide() end
    -- zone and count
    C.title:text(title)
    if done then C.title:color(140, 235, 140) else C.title:color(255, 222, 150) end
    local tx = cx - (tw + pad + cw) / 2
    place(C.title, tx, yy + (lh - fs * 1.35) / 2)
    C.count:text(count)
    if done then C.count:color(140, 235, 140) else C.count:color(200, 200, 210) end
    place(C.count, tx + tw + pad, yy + (lh - nfs * 1.35) / 2 + 1)
    yy = yy + lh
    if left_txt then
        C.left:text(left_txt)
        if left_n == 0 then C.left:color(255, 120, 110) elseif left_n then C.left:color(150, 215, 255) else C.left:color(160, 160, 170) end
        place(C.left, cx - lwid / 2, yy + (lh - fs * 1.35) / 2 + 1)
        hit[#hit + 1] = {x = cx - lwid / 2, y = yy, w = lwid, h = lh, left = true, idx = #hit + 1}
        yy = yy + lh
    else C.left:hide() end
    yy = yy + gap
    C.div:color(acc[1], acc[2], acc[3]); C.div:alpha(70); place(C.div, x0, yy, content_w, 1)
    yy = yy + 1 + gap

    -- the cards: one row per part
    local hov = B.hover
    C.hl:hide()
    local cur = current_part(set_name)
    C.selbg:hide(); for _, e in ipairs(C.sel) do e:hide() end
    C.fl_ul:hide(); C.fl_n:hide()
    local cur_fl = cur and current_floor(set_name)
    local bx0 = cx - cards_w / 2
    local ci = 0
    for gi, g in ipairs(groups) do
        local ry = yy + (gi - 1) * rh
        local le = C.letters[gi]
        le:text(g[2]:upper():sub(1, (#g[2] <= 2) and 2 or 1))
        if gi == cur then le:color(255, 220, 110) else le:color(acc[1], acc[2], acc[3]) end
        place(le, bx0, ry + (rh - (nfs - 1) * 1.35) / 2)
        local px = bx0 + lw_max
        local py = ry + math.floor((rh - ps) / 2)
        for k = 1, floors(g[2]) do
            ci = ci + 1
            local col, pip = ui.cols[ci], C.pips[ci]
            local n = col.count
            if nchar > 0 and n == nchar then pip:color(80, 215, 110)
            elseif n >= math.max(1, math.ceil(nchar * 0.6)) then pip:color(240, 200, 70)
            elseif n > 0 then pip:color(140, 115, 45)
            else pip:color(empty[1], empty[2], empty[3]) end
            if hov == #hit + 1 then place(C.hl, px - 1, py - 1, ps + 2, ps + 2) end
            place(pip, px, py, ps, ps)
            if gi == cur and k == cur_fl then
                place(C.fl_ul, px - 1, py + ps + 1, ps + 2, 2)
                local nfs2 = math.max(7, nfs + 1)            -- the floor number at the end of the row
                C.fl_n:size(nfs2); C.fl_n:text(tostring(k)); C.fl_n:color(255, 110, 100)
                place(C.fl_n, bx0 + cards_w - numw + 6, ry + (rh - nfs2 * 1.35) / 2)
            end
            hit[#hit + 1] = {x = px - 1, y = py - 2, w = ps + pg + 1, h = ps + 4, ci = ci, part = g[1], n = k, idx = #hit + 1}
            px = px + ps + pg
        end
        if gi == cur then
            local fx0, fx1, fy0, fy1 = bx0 - 3, bx0 + cards_w + 3, ry + 1, ry + rh - 1
            place(C.selbg, fx0, fy0, fx1 - fx0, fy1 - fy0)
            place(C.sel[1], fx0, fy0, fx1 - fx0, 1); place(C.sel[2], fx0, fy1 - 1, fx1 - fx0, 1)
            place(C.sel[3], fx0, fy0, 1, fy1 - fy0); place(C.sel[4], fx1 - 1, fy0, 1, fy1 - fy0)
        end
    end
    yy = yy + #groups * rh + gap
    C.div2:color(acc[1], acc[2], acc[3]); C.div2:alpha(70); place(C.div2, x0, yy, content_w, 1)
    yy = yy + 1 + gap

    -- the characters: one row each
    local ex = math.floor(cx - row_w / 2) + cdw
    local bh = math.max(4, math.floor(s * 0.38))
    for ri, c in ipairs(chars) do
        local e = C.chars[ri]
        local cds = math.floor(nfs * 1.7)
        if cdw > 0 then code_mark(e.cd, c, set_name, ex - cdw, yy + math.floor((lh - cds) / 2), cds, e.ck) else e.cd:hide(); e.ck:hide() end
        e.t:text(bar_name(c))
        if held[ri] == ncols then e.t:color(120, 230, 120) else e.t:color(230, 230, 230) end
        place(e.t, ex, yy + (lh - nfs * 1.35) / 2)
        e.n:text(tostring(held[ri]))
        if held[ri] == ncols then e.n:color(120, 230, 120) else e.n:color(190, 190, 200) end
        place(e.n, ex + name_w, yy + (lh - (nfs - 1) * 1.35) / 2 + 1)
        local bx = ex + name_w + cnt_w
        if prog and c.pct then
            local by = yy + math.floor((lh - bh) / 2)
            e.pe:color(acc[1], acc[2], acc[3]); e.pe:alpha(170)
            place(e.pe, bx - 1, by - 1, bar_w + 2, bh + 2)
            place(e.pb, bx, by, bar_w, bh)
            if c.pct > 0 then
                if c.pct >= 100 then e.pf:color(255, 210, 90) else e.pf:color(80, 200, 110) end
                place(e.pf, bx, by, math.max(1, bar_w * math.min(100, c.pct) / 100), bh)
            else e.pf:hide() end
        else
            e.pe:hide(); e.pb:hide(); e.pf:hide()
        end
        if c.mat then
            local mx2 = bx + (prog and bar_w + 6 or 0)
            local mis = math.floor(nfs * 1.9)
            local mp = icon_for(MATTER[set_name])
            if mp then e.mi:path(mp); place(e.mi, mx2, yy + math.floor((lh - mis) / 2), mis, mis) else e.mi:hide() end
            e.mn:text(tostring(c.mat)); e.mn:color(235, 225, 200)
            place(e.mn, mx2 + mis + 2, yy + (lh - (nfs - 1) * 1.35) / 2 + 1)
        else e.mi:hide(); e.mn:hide() end
        hit[#hit + 1] = {x = x0, y = yy, w = content_w, h = lh, char = ri, idx = #hit + 1}
        yy = yy + lh
    end

    -- Units and the zone's matter on one line
    if units_txt or mat_txt then
        yy = yy + gap
        local ux = cx - um_w / 2
        if units_txt then
            C.units:text(units_txt); C.units:color(200, 215, 235)
            place(C.units, ux, yy + (lh - (nfs - 1) * 1.35) / 2 + 1)
        else C.units:hide() end
        if mat_txt then
            local p = icon_for(MATTER[set_name])
            local mx = ux + uw + um_gap
            if p then C.mat_img:path(p); place(C.mat_img, mx, yy + math.floor((lh - mi) / 2), mi, mi) else C.mat_img:hide() end
            C.mat_n:text(mat_txt); C.mat_n:color(235, 225, 200)
            place(C.mat_n, mx + mi + 3, yy + (lh - (nfs - 1) * 1.35) / 2 + 1)
        else C.mat_img:hide(); C.mat_n:hide() end
        yy = yy + lh
    else C.units:hide(); C.mat_img:hide(); C.mat_n:hide() end

    -- the chest, centred
    local chest_y
    if can_open then
        yy = yy + gap
        chest_y = yy
        hit[#hit + 1] = {x = cx - cs / 2, y = yy, w = cs, h = cs + lbl_h + math.floor(cs * 0.2), chest = true, idx = #hit + 1}
        yy = yy + lbl_h + math.floor(cs * 0.2) + cs
    end
    -- the other monster at the bottom
    if mon then
        yy = yy + gap
        -- Omega is wide and short (long legs), so it's drawn bigger to match the pod; its picture
        -- is mostly empty above and below, so the extra size doesn't run into anything
        local mz = ms
        if ui.spr[2].names[1] == 'omega' then mz = math.min(math.floor(ms * 1.8), content_w) end
        place(ui.spr[2].img, cx - mz / 2, yy + (ms - mz) / 2, mz, mz)
    else ui.spr[2].img:hide() end
    B.frame = -1

    -- fold button, top right
    ui.btn:text('[+]'); ui.btn:color(acc[1], acc[2], acc[3])
    local bx, by = x + W - pad - btn_w + 2, y + pad
    place(ui.btn, bx, by)

    -- the popup sits beside the bar, level with what's under the mouse
    if hov and hit[hov] then
        local h = hit[hov]
        local txt = tip_text(h, set_name, chars, held, ncols, nchar, done, has_code, opening, left_n)
        C.tip:text(' ' .. txt .. ' ')
        C.tip:color(255, 235, 190)
        local tw2 = C.tip:extents()
        if not tw2 or tw2 <= 0 then tw2 = #txt * fs * 0.62 end
        local tx2 = x + W + 4
        if tx2 + tw2 > ws.ui_x_res then tx2 = math.max(0, x - tw2 - 4) end
        place(C.tip, tx2, h.y)
    else
        C.tip:hide()
    end

    B.geo = {x = x, y = y, w = W, h = H, btn = {x = bx - 3, y = by - 2, w = btn_w + 4, h = fs * 1.6}, pips = hit}
    if can_open then
        ui.done = {chest = {x = cx - cs / 2, y = chest_y + lbl_h + math.floor(cs * 0.2), s = cs}, opening = opening}
        local lbl = opening and 'Opened!' or (done and has_code and 'Code + Cards') or (has_code and 'Code') or 'All Cards'
        ui.chest_lbl:text(lbl)
        if opening then ui.chest_lbl:color(140, 235, 140) else ui.chest_lbl:color(255, 215, 110) end
        place(ui.chest_lbl, cx - #lbl * lfs * 0.33, chest_y)
    else
        ui.done = nil; ui.chest:hide(); ui.chest_lbl:hide(); ui.glow:hide()
    end
    B.frame = -1
end

local function draw(set_name, chars)
    if not settings.bar.full then
        if settings.bar.layout == 'down' then return draw_down(set_name, chars) end
        return draw_compact(set_name, chars)
    end
    hide_list(B.ui.c.objs)
    local ui, T = B.ui, theme()
    local s = settings.bar.size
    local folded = false
    local pad, cg, gg = math.max(3, math.floor(s * 0.25)), math.max(1, math.floor(s * 0.1)), math.max(4, math.floor(s * 0.45))
    local prog = settings.bar.progress
    local fmat = false
    for _, c in ipairs(chars) do if c.mat then fmat = true; break end end
    -- full names here: the name column is as wide as the longest one
    local lfs = math.max(6, math.floor(s * 0.42))
    local nmw = math.floor(s * 1.35)
    for ri, c in ipairs(chars) do
        local o, w0 = ui.rows[ri] and ui.rows[ri].t, math.floor(#c.name * lfs * 0.72)
        if o and o:text() == c.name then
            local w1 = o:extents()
            if w1 and w1 > 0 then w0 = math.max(math.floor(w1), math.floor(w0 * 0.8)) end
        else B.dirty_again = true end
        nmw = math.max(nmw, w0 + math.floor(s * 0.35))
    end
    local cdz = math.floor(s * 0.75)                       -- the Code icon (with a tick once got), before the matter
    local barz = prog and math.floor(s * 2.1) or 0
    local name_w = nmw + barz + cdz + math.floor(s * 0.2) + (fmat and math.floor(s * 2.0) or 0) + math.floor(s * 2.7)   -- + the 5k column
    local mon = settings.bar.monsters
    local hh = mon and math.floor(s * 4.0) or math.floor(s * 2.4)       -- the title band (monsters fit its height)
    local grp_h, num_h = math.floor(s * 0.7), math.floor(s * 0.6)
    local row_h = math.max(5, math.floor(s * 0.55))
    local ncols, ngroups = #ui.cols, #DATA_SETS[set_name]
    local fs = math.max(7, math.floor(s * 0.42) + 2)

    -- who has what
    local full = 0
    for _, col in ipairs(ui.cols) do
        local n = 0
        for _, c in ipairs(chars) do if c.ids[col.id] then n = n + 1 end end
        col.count = n
        if #chars > 0 and n == #chars then full = full + 1 end
    end
    local have_all = {}
    for ri, c in ipairs(chars) do
        local all = true
        for _, col in ipairs(ui.cols) do if not c.ids[col.id] then all = false; break end end
        have_all[ri] = all
    end
    local done = full == ncols

    local title = set_name:upper() .. (B.demo and ' (demo)' or '')
    local btn_w = math.floor(fs * 1.6)
    local grid_w = pad * 2 + name_w + ncols * (s + cg) - cg + (ngroups - 1) * gg
    local title_w = math.floor(#title * fs * 0.95) + pad * 2
    local sub_w = math.floor(30 * (fs - 1) * 0.55)
    -- the chest (every card in, or holding an unused Code), left of the right-hand monster
    local has_code = QB.holding_code(set_name)
    local opening = B.chest_open_t and (os.clock() - B.chest_open_t) < 4
    local can_open = (done and #chars > 0) or has_code or opening
    local lfs = math.max(6, math.floor(s * 0.36))
    local lbl_h = math.floor(lfs * 1.35)
    local cs = math.floor(hh - lbl_h)
    -- the third line of the title band: this zone's Units and matter
    local un, mn = B.units[set_name], B.matter[set_name]
    if B.demo then un, mn = un or 12450, mn or 37 end
    local MNAME = {Temenos = 'Alabaster Matter', Apollyon = 'Murky Matter'}
    local function capped(zone, n)
        local c = settings.cap and tonumber(settings.cap[zone:lower()]) or 0
        if B.demo then c = zone == 'Temenos' and 63000 or 48000 end
        return c > 0 and (commas(n) .. ' / ' .. commas(c)) or commas(n)
    end
    local ut = un and (set_name .. ' Units: ' .. capped(set_name, un)) or nil
    local mt = mn and (MNAME[set_name] .. ': ' .. commas(mn)) or nil
    local lfs3 = fs - 1
    local function tw3(o, t) local e = o:text() == t and o:extents(); return (e and e > 0) and e or #t * lfs3 * 0.62 end
    local ico = math.floor(lfs3 * 1.7)
    local gap3 = math.floor(fs * 1.5)
    -- the other zone's Units under this zone's
    local other3 = set_name == 'Temenos' and 'Apollyon' or 'Temenos'
    local un2 = B.units[other3]
    if B.demo then un2 = un2 or 8300 end
    local ut2 = un2 and (other3 .. ' Units: ' .. capped(other3, un2)) or nil
    local uw3 = math.max(ut and tw3(ui.uf, ut) or 0, ut2 and tw3(ui.uf2, ut2) or 0)
    local mw3 = mt and (ico + 4 + tw3(ui.mf, mt)) or 0
    local total3 = uw3 + mw3 + ((ut and mt) and gap3 or 0)
    local head_w = math.max(title_w, sub_w, total3 + pad * 2) + (mon and hh * 2 or 0) + (can_open and cs + pad or 0) + btn_w * 2 + pad * 2
    local w = folded and head_w or math.max(grid_w, head_w)
    local h = pad * 2 + hh + (folded and 0 or (grp_h + s + num_h + #chars * (row_h + cg)))
    -- a zoomed-in map of your floor down the left side
    local mini = settings.bar.minimap and MAP and not folded
    local mm = mini and (h - pad * 2) or 0
    local W = w + (mini and mm + pad or 0)
    local ws = windower.get_windower_settings()
    if B.anchor then settings.bar.x, settings.bar.y = math.floor(B.anchor.cx - W / 2), B.anchor.y; B.anchor = nil; settings:save() end
    if settings.bar.x < 0 then settings.bar.x, settings.bar.y = math.floor((ws.ui_x_res - W) / 2), math.floor(ws.ui_y_res * 0.18) end
    settings.bar.x = math.max(0, math.min(settings.bar.x, ws.ui_x_res - W))
    settings.bar.y = math.max(0, math.min(settings.bar.y, ws.ui_y_res - h))
    local X0, y = settings.bar.x, settings.bar.y
    local x = X0 + (mini and mm + pad or 0)                -- the grid's part of the panel

    -- frame, in the theme's colours
    local bg = T.bg
    ui.bg:color(bg[1], bg[2], bg[3]); ui.bg:alpha(bg[4]); place(ui.bg, X0, y, W, h)
    local bd = T.border
    for _, e in ipairs(ui.edge) do
        if bd then e:color(bd[1], bd[2], bd[3]); e:alpha(bd[4]) else e:hide() end
    end
    if bd then
        local bw = bd[5] or 1
        place(ui.edge[1], X0, y, W, bw); place(ui.edge[2], X0, y + h - bw, W, bw)
        place(ui.edge[3], X0, y, bw, h); place(ui.edge[4], X0 + W - bw, y, bw, h)
    end
    if mini then MAP.mini(X0 + pad, y + pad, mm, B.ui_gen) else MAP.mini_off() end
    local acc = bd or {200, 210, 235}                         -- accent: the border colour
    local cel = T.cells

    -- title band: monsters in the corners, the zone name in the middle, the fold button top right
    if cel then ui.hband:color(cel[1], cel[2], cel[3]); ui.hband:alpha(math.min(255, cel[4] * 2)) else ui.hband:color(255, 255, 255); ui.hband:alpha(14) end
    place(ui.hband, x + 2, y + 2, w - 4, pad + hh - 2)
    for k, sp in ipairs(ui.spr) do
        if mon then
            local sx = (k == 1) and (x + pad) or (x + w - pad - hh - btn_w)
            sp.x, sp.y = sx, y + pad
            sp.img:size(hh, hh); sp.img:pos(math.floor(sx), math.floor(y + pad)); sp.img:show()
        else
            sp.img:hide()
        end
    end
    B.frame = -1                                              -- the next tick sets the pictures
    local lt = QB.left_text(set_name)
    ui.title:text(lt and (lt .. '   ' .. title) or title)
    if done then ui.title:color(140, 235, 140) else ui.title:color(255, 222, 150) end
    -- centred in the space between the left monster and the chest (or the right monster)
    local le = x + pad + (mon and hh or 0)
    local re = x + w - pad - btn_w - (mon and hh + pad or 0) - (can_open and cs + pad or 0)
    local tcx = (le + re) / 2
    place(ui.title, tcx - title_w / 2 + pad, y + pad + hh / 2 - fs * 2.3)
    local sub = ('%d/%d cards everyone has'):format(full, ncols)
    if #chars == 1 and not B.demo then sub = sub .. ' - only this window reports' end
    ui.sub:text(sub)
    if done then ui.sub:color(140, 235, 140) else ui.sub:color(190, 190, 200) end
    place(ui.sub, tcx - #sub * (fs - 1) * 0.26, y + pad + hh / 2 - fs * 1.0)
    local lx = tcx - total3 / 2
    local ly = y + pad + hh / 2 + fs * 0.3
    local ly2 = ly + math.floor(lfs3 * 1.45)
    if ut then ui.uf:text(ut); ui.uf:color(200, 215, 235); place(ui.uf, lx, ly) else ui.uf:hide() end
    if ut2 then ui.uf2:text(ut2); ui.uf2:color(185, 195, 215); place(ui.uf2, lx, ly2) else ui.uf2:hide() end
    if ut or ut2 then lx = lx + uw3 + gap3 end
    if mt then
        local p = icon_for(MATTER[set_name])
        if p then ui.mf_img:path(p); place(ui.mf_img, lx, ly + (lfs3 * 1.35 - ico) / 2, ico, ico) else ui.mf_img:hide() end
        ui.mf:text(mt); ui.mf:color(235, 225, 200); place(ui.mf, lx + ico + 4, ly)
        -- and the other zone's matter right under it
        local other = set_name == 'Temenos' and 'Apollyon' or 'Temenos'
        local on = B.matter[other]
        if B.demo then on = on or 12 end
        if on then
            local p2 = icon_for(MATTER[other])
            if p2 then ui.mf2_img:path(p2); place(ui.mf2_img, lx, ly2 + (lfs3 * 1.35 - ico) / 2, ico, ico) else ui.mf2_img:hide() end
            ui.mf2:text(MNAME[other] .. ': ' .. commas(on)); ui.mf2:color(205, 200, 215); place(ui.mf2, lx + ico + 4, ly2)
        else ui.mf2_img:hide(); ui.mf2:hide() end
    else ui.mf_img:hide(); ui.mf:hide(); ui.mf2_img:hide(); ui.mf2:hide() end
    if (ut and ui.uf:text() ~= ut) or (mt and ui.mf:text() ~= mt) then B.dirty_again = true end
    ui.btn:text('[-]'); ui.btn:color(acc[1], acc[2], acc[3])
    local bx, by = x + w - pad - btn_w + 2, y + pad
    place(ui.btn, bx, by)
    B.geo = {x = X0, y = y, w = W, h = h, btn = {x = bx - 3, y = by - 2, w = btn_w + 4, h = fs * 1.6}}
    if can_open then
        local cx = x + w - pad - btn_w - (mon and hh + pad or 0) - cs
        ui.done = {chest = {x = cx, y = y + pad + lbl_h, s = cs}, opening = opening}
        local lbl = opening and 'Opened!' or (done and has_code and 'Code + Cards') or (has_code and 'Code') or 'All Cards'
        ui.chest_lbl:text(lbl)
        if opening then ui.chest_lbl:color(140, 235, 140) else ui.chest_lbl:color(255, 215, 110) end
        place(ui.chest_lbl, cx + cs / 2 - #lbl * lfs * 0.33, y + pad - 1)
    else
        ui.done = nil; ui.chest:hide(); ui.chest_lbl:hide(); ui.glow:hide()
    end

    if folded then
        for _, gr in ipairs(ui.groups) do gr.t:hide(); gr.line:hide() end
        for _, col in ipairs(ui.cols) do
            col.glow:hide(); col.back:hide(); col.img:hide(); col.num:hide()
            for _, c in ipairs(col.cells) do c:hide() end
        end
        for _, r in ipairs(ui.rows) do r.t:hide(); r.pb:hide(); r.pf:hide(); r.pe:hide() end
        return
    end

    local empty = cel and {math.floor(cel[1] * 0.3), math.floor(cel[2] * 0.3), math.floor(cel[3] * 0.3)} or {55, 58, 72}
    local cx = x + pad + name_w + math.floor((w - grid_w) / 2)
    local iy = y + pad + hh + grp_h
    local gstart = {}
    for ci, col in ipairs(ui.cols) do
        if ci > 1 and col.group ~= ui.cols[ci - 1].group then cx = cx + gg end
        if not gstart[col.group] then gstart[col.group] = {x0 = cx} end
        gstart[col.group].x1 = cx + s
        local all = #chars > 0 and col.count == #chars
        local g = math.max(1, math.floor(s * 0.08))
        if all then place(col.glow, cx - g, iy - g, s + g * 2, s + g * 2) else col.glow:hide() end
        col.back:color(empty[1], empty[2], empty[3]); place(col.back, cx, iy, s, s)
        local p = icon_for(col.id)
        if p then
            col.img:path(p); col.img:alpha(all and 255 or (col.count > 0 and 150 or 60)); place(col.img, cx, iy, s, s)
        else
            col.img:hide()
        end
        col.num:text(tostring(col.n))
        if all then col.num:color(120, 235, 140) elseif col.count > 0 then col.num:color(240, 200, 70) else col.num:color(170, 170, 180) end
        place(col.num, cx + s / 2 - s * 0.12, iy + s + 1)
        for ri, c in ipairs(chars) do
            local cell = col.cells[ri]
            if c.ids[col.id] then cell:color(80, 210, 110); cell:alpha(255)
            else cell:color(empty[1], empty[2], empty[3]); cell:alpha(255) end
            place(cell, cx + 1, iy + s + num_h + (ri - 1) * (row_h + cg), s - 2, row_h)
        end
        cx = cx + s + cg
    end
    local cur = current_part(set_name)
    for gi, gr in ipairs(ui.groups) do
        local st = gstart[gi]
        local here = gi == cur                     -- the part you're in: gold name and a thicker gold line
        gr.t:text(DATA_SETS[set_name][gi][1] .. (here and '  <' or ''))
        if here then gr.t:color(255, 220, 110) else gr.t:color(acc[1], acc[2], acc[3]) end
        place(gr.t, st.x0, y + pad + hh + 2)
        if here then gr.line:color(255, 210, 90); gr.line:alpha(255) else gr.line:color(acc[1], acc[2], acc[3]); gr.line:alpha(150) end
        place(gr.line, st.x0, iy - math.max(2, math.floor(s * 0.12)), st.x1 - st.x0, here and 2 or 1)
    end
    local nx = x + pad + math.floor((w - grid_w) / 2)
    for ri, c in ipairs(chars) do
        local t = ui.rows[ri].t
        t:text(c.name)
        if have_all[ri] then t:color(120, 230, 120) else t:color(230, 230, 230) end
        local ry = iy + s + num_h + (ri - 1) * (row_h + cg)
        place(t, nx, ry - math.floor(s * 0.08))
        local rw = ui.rows[ri]
        if prog then
            -- this character's data bar for the floor they're on: empty outline until it's known
            local bx, bw = nx + nmw, math.floor(s * 1.85)
            rw.pe:color(acc[1], acc[2], acc[3]); rw.pe:alpha(c.pct and 160 or 70)
            place(rw.pe, bx - 1, ry - 1, bw + 2, row_h + 2)
            rw.pb:color(18, 18, 26); place(rw.pb, bx, ry, bw, row_h)
            if c.pct and c.pct > 0 then
                local full = c.pct >= 100
                if full then rw.pf:color(255, 210, 90) else rw.pf:color(80, 200, 110) end
                place(rw.pf, bx, ry, math.max(1, bw * math.min(100, c.pct) / 100), row_h)
            else
                rw.pf:hide()
            end
        else
            rw.pb:hide(); rw.pf:hide(); rw.pe:hide()
        end
        -- the Code: bright with a green tick once they got this week's, faint until then
        local cx2 = nx + nmw + barz
        local cds = math.max(8, math.floor(s * 0.62))
        local cdy = ry + math.floor((row_h - cds) / 2)
        local cp = icon_for(CODE_IDS[set_name])
        if cp then
            rw.cd:path(cp); place(rw.cd, cx2, cdy, cds, cds); rw.cd:alpha(c.code and 255 or 90)
            if c.code then
                local ks = math.max(7, math.floor(cds * 0.75))
                rw.ck:path(windower.addon_path .. 'images/check.png')
                place(rw.ck, cx2 + cds - ks + math.floor(ks * 0.25), cdy + cds - ks + math.floor(ks * 0.25), ks, ks)
            else rw.ck:hide() end
        else rw.cd:hide(); rw.ck:hide() end
        if c.mat then                                        -- this character's matter
            local mx2 = cx2 + cdz + math.floor(s * 0.2)
            local mis = math.max(8, math.floor(row_h * 1.3))
            local mp = icon_for(MATTER[set_name])
            if mp then rw.mi:path(mp); place(rw.mi, mx2, ry + (row_h - mis) / 2, mis, mis) else rw.mi:hide() end
            rw.mn:text(tostring(c.mat)); rw.mn:color(235, 225, 200)
            place(rw.mn, mx2 + mis + 2, ry - math.floor(s * 0.08))
        else rw.mi:hide(); rw.mn:hide() end
        local bk = BONUS.text and BONUS.text(c.name, set_name, false)
        if bk then                                           -- where this character's 5k chest can be
            local one = not bk:find(' ')
            rw.bk:text('5k ' .. bk); if one then rw.bk:color(255, 215, 110) else rw.bk:color(200, 200, 210) end
            place(rw.bk, nx + name_w - math.floor(s * 2.6), ry - math.floor(s * 0.05))
        else rw.bk:hide() end
    end
end

-- called every frame from prerender: cheap unless something changed
bar_tick = function(now)
    if not settings then return end
    if #B.icon_queue > 0 and extract_one() then end
    local u = B.ui
    if u and B.geo and u.done then                             -- every card in: pulse gold, chest opens
        local g, p = B.geo, (math.sin(now * 2 * math.pi / 1.3) + 1) / 2
        local k = math.floor(3 + 6 * p)
        u.glow:alpha(math.floor(50 + 130 * p)); place(u.glow, g.x - k, g.y - k, g.w + k * 2, g.h + k * 2)
        local bd = theme().border or {150, 160, 180}
        for _, e in ipairs(u.edge) do
            e:color(math.floor(bd[1] + (255 - bd[1]) * p), math.floor(bd[2] + (205 - bd[2]) * p), math.floor(bd[3] + (80 - bd[3]) * p))
            e:alpha(255)
        end
        local c = u.done.chest
        if c then
            local f, dx, dy = 0, 0, 0
            if B.chest_open_t and now - B.chest_open_t < 4 then
                f = math.min(11, math.floor((now - B.chest_open_t) * 9))  -- the lid opens once, then stays open
            else
                if u.done.opening then B.dirty = true end                 -- the opening has finished: redraw
                local t = now % 1.8                                       -- a short rumble every 1.8 s
                if t < 0.5 then
                    local k = math.max(1, math.floor(c.s / 24))
                    dx = math.floor(math.sin(now * 70) * 1.6 * k + 0.5)
                    dy = math.floor(math.sin(now * 53) * 0.8 * k + 0.5)
                end
            end
            if f ~= u.chest_f then u.chest_f = f; u.chest:path(sprite_path('chest', f)) end
            local D = math.floor(c.s * 1.2)                         -- the box sits low in its picture: draw it a bit bigger,
            place(u.chest, c.x + (c.s - D) / 2 + dx, c.y + c.s - D + dy, D, D)   -- standing on the slot's bottom
        end
    end
    if B.ui and B.geo and settings.bar.monsters then           -- the corner monsters move all the time
        local f = math.floor(now * SPRITE_FPS) % SPRITE_FRAMES
        if f ~= B.frame then
            B.frame = f
            local turn = math.floor(now / 12)
            for _, sp in ipairs(B.ui.spr) do sp.img:path(sprite_path(sp.names[turn % #sp.names + 1], f)) end
        end
    end
    if B.demo and settings.bar.progress and now - B.check_t >= 0.5 then B.dirty = true end
    if now - B.check_t < 0.5 and not B.dirty then return end
    B.check_t = now
    local p = windower.ffxi.get_player()
    -- the bar stays up through menus and events (e.g. picking a floor at a teleport); it only shows in Limbus anyway
    if not B.demo and p then
        local m, sig = read_mine()
        if sig ~= B.mine_sig then
            if B.mine_sig ~= '' and sig == '' and ZONE_SET[my_zone()] then B.chest_open_t = now end   -- cards used on a chest
            B.mine, B.mine_sig = m, sig; send_mine(); B.dirty = true
        elseif now - B.sent_t > 10 then send_mine() end
    end
    local set_name, chars = current()
    if not settings.bar.show or not set_name or not p or not (B.demo or QB.shown_here()) then hide_bar(); return end
    local sig = set_name .. '|' .. bar_size() .. '|' .. tostring(is_down())
    for _, g in ipairs(DATA_SETS[set_name]) do sig = sig .. ',' .. floors(g[2]) end
    for _, c in ipairs(chars) do sig = sig .. '|' .. c.name end
    if sig ~= B.sig or not B.ui then B.sig = sig; build(set_name, chars); B.dirty = true end
    if B.dirty or not B.geo then B.dirty_again = false; draw(set_name, chars) end
    B.dirty = B.dirty_again or false; B.dirty_again = false
end

local function save_bar() if settings then settings:save() end end

windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then B.ctrl = down end
    if dik == 1 and MAP and MAP.key(dik, down) then return true end
end)

-- the right-click menu: Across / Down. Each line is text with its own background, so
-- nothing shows through it.
local LAYOUTS = {{'layout', 'across', 'Across'}, {'layout', 'down', 'Down'},
                 {'names', 'full', 'Full Names'}, {'names', 'short', 'Short Names'}}
local MENU_DEFAULT = {layout = 'across', names = 'full'}
local function menu_close()
    if B.menu then for _, it in ipairs(B.menu.items) do it.o:destroy() end end
    B.menu = nil
end
local function menu_draw()
    local m = B.menu
    if not m then return end
    local fs = math.max(8, math.floor(bar_size() * 0.5))
    local lh, w = math.floor(fs * 1.9), math.floor(fs * 7)
    local yy, last = m.y, nil
    for i, it in ipairs(m.items) do
        if last and last ~= it.set then yy = yy + math.floor(lh / 3) end   -- a small gap between the two groups
        last = it.set
        local on = (settings.bar[it.set] or MENU_DEFAULT[it.set]) == it.key
        local hot = m.hover == i
        it.o:size(fs)
        it.o:text((on and '> ' or '   ') .. it.label)
        if hot then it.o:bg_color(70, 60, 30) elseif on then it.o:bg_color(30, 34, 48) else it.o:bg_color(12, 14, 22) end
        if on then it.o:color(255, 215, 110) else it.o:color(230, 230, 235) end
        it.box = {x = m.x, y = yy, w = w, h = lh}
        it.o:pos(m.x, yy); it.o:show()
        yy = yy + lh
    end
    m.geo = {x = m.x, y = m.y, w = w, h = yy - m.y}
end
local function menu_open(x, y)
    menu_close()
    local m = {x = x, y = y, items = {}}
    for _, l in ipairs(LAYOUTS) do
        local o = texts.new('', {pos = {x = x, y = y}, text = {font = 'Arial', size = 10, stroke = {width = 0}},
            bg = {alpha = 240, red = 12, green = 14, blue = 22, visible = true},
            flags = {draggable = false, bold = true}, padding = 4})
        m.items[#m.items + 1] = {set = l[1], key = l[2], label = l[3], o = o}
    end
    B.menu = m
    menu_draw()
    local ws = windower.get_windower_settings()          -- keep it on screen
    if m.geo.x + m.geo.w > ws.ui_x_res then m.x = ws.ui_x_res - m.geo.w end
    if m.geo.y + m.geo.h > ws.ui_y_res then m.y = ws.ui_y_res - m.geo.h end
    menu_draw()
end
local function click_sound()
    local f = windower.addon_path .. 'sounds/click.wav'
    if windower.file_exists(f) then windower.play_sound(f) end
end
local function set_choice(set, v)
    if settings.bar[set] == v then return end
    B.anchor = B.geo and {cx = B.geo.x + B.geo.w / 2, y = B.geo.y}
    settings.bar[set] = v; B.hover = nil; save_bar(); B.dirty = true
end
B.menu_mouse = function(t, x, y)
    local m = B.menu
    if not m then return false end
    local g = m.geo
    local inside = g and x >= g.x and x <= g.x + g.w and y >= g.y and y <= g.y + g.h
    local over
    if inside then for i, it in ipairs(m.items) do local b = it.box; if y >= b.y and y < b.y + b.h then over = i end end end
    if t == 0 then
        if over ~= m.hover then m.hover = over; menu_draw() end
        return inside
    end
    if t == 1 or t == 4 then
        if over then
            click_sound()
            set_choice(m.items[over].set, m.items[over].key)
            menu_close(); B.menu_eat = true; return true
        end
        menu_close()                                       -- a click anywhere else just closes it
        return false
    end
    return inside
end

B.mouse_bar = function(t, x, y, delta, blocked)
    if B.menu_eat and (t == 2 or t == 5) then B.menu_eat = nil; return true end
    if B.menu and B.menu_mouse(t, x, y) then return true end
    local g0 = B.geo
    if g0 and not blocked and (t == 4 or t == 5) and x >= g0.x and x <= g0.x + g0.w and y >= g0.y and y <= g0.y + g0.h then
        if t == 4 then menu_open(x + 2, y + 2) end              -- right-click: the layout menu
        return true
    end
    local g = B.geo
    if not g then B.drag = nil; return end
    if t == 2 and B.press_btn and not B.drag then
        local b = g.btn
        B.press_btn = false
        if b and x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
            B.anchor = B.geo and {cx = B.geo.x + B.geo.w / 2, y = B.geo.y}; settings.bar.full = not settings.bar.full; B.hover = nil; save_bar(); B.dirty = true
        end
        return true
    end
    if B.drag then
        if t == 0 then
            settings.bar.x, settings.bar.y = x - B.drag.dx, y - B.drag.dy
            B.dirty = true; return true
        elseif t == 2 then
            B.drag = nil; save_bar(); return true
        end
    end
    local inside = x >= g.x and x <= g.x + g.w and y >= g.y and y <= g.y + g.h
    if t == 0 then                                             -- pointing at a card square: who's missing it
        local hv
        if inside and g.pips and not blocked then
            for _, h in ipairs(g.pips) do
                if x >= h.x and x < h.x + h.w and y >= h.y and y < h.y + h.h then hv = h.idx; break end
            end
        end
        if hv ~= B.hover then B.hover = hv; B.dirty = true end
    end
    if blocked then return end
    if not inside then return end
    local b = g.btn
    local on_btn = b and x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h
    if t == 1 then
        if on_btn then B.press_btn = true; return true end
        -- double-click anywhere on the bar: switch compact <-> full grid
        local now = os.clock()
        local lc = B.last_click
        if lc and now - lc.t < 0.4 and math.abs(x - lc.x) < 6 and math.abs(y - lc.y) < 6 then
            B.last_click = nil
            B.anchor = B.geo and {cx = B.geo.x + B.geo.w / 2, y = B.geo.y}; settings.bar.full = not settings.bar.full; B.hover = nil
            save_bar(); B.dirty = true
            return true
        end
        B.last_click = {t = now, x = x, y = y}
        B.drag = {dx = x - g.x, dy = y - g.y}; return true
    elseif t == 2 then
        if B.press_btn and on_btn then
            B.anchor = B.geo and {cx = B.geo.x + B.geo.w / 2, y = B.geo.y}; settings.bar.full = not settings.bar.full; B.hover = nil
            save_bar(); B.dirty = true
        end
        B.press_btn = false
        return true
    elseif t == 10 and B.ctrl then
        set_bar_size(bar_size() + (delta > 0 and 1 or -1))
        B.dirty = true; save_bar(); return true
    end
end



---------------------------------------------------------------- floor progress
-- This character's data bar: set_progress(pct) shows it here and tells the other windows.
local function set_progress(pct)
    pct = math.max(0, math.min(100, math.floor(pct + 0.5)))
    if pct == B.my_pct then return end
    B.my_pct, B.dirty = pct, true
    local me = my_name()
    if me then windower.send_ipc_message(('ls|prog|%s|%d'):format(me, pct)) end
end

-- The game's Limbus display message (0x075) carries the data bar: after "Temenos_Lv135" /
-- "Apollyon_Lv..." (from byte 45) comes the bar value (bytes 61-64, 0-100: about 12 a kill),
-- then the floor's name (from byte 65, e.g. "Center_Tower_F1").
windower.register_event('incoming chunk', function(id, data)
    if id ~= 0x075 or #data < 80 then return end
    local zone_tag = data:sub(45, 52)
    if not (zone_tag:find('^Temenos') or zone_tag:find('^Apollyon')) then return end
    local v = data:byte(61) + data:byte(62) * 256 + data:byte(63) * 65536 + data:byte(64) * 16777216
    if v > 1000 then return end                       -- not a bar value
    local floor_name = data:sub(65, 84):match('^[%w_]+')
    if floor_name and floor_name ~= B.floor_name then B.floor_name = floor_name; B.dirty = true end
    set_progress(math.min(100, v))
end)

-- the recorder: everything the game sends while in Limbus, minus the constant chatter
-- (positions, other players, the chat itself is written as text), each message only
-- when its contents change, with a KILL line whenever a monster is defeated
local REC_SKIP = {[0x00D] = true, [0x00E] = true, [0x015] = true, [0x017] = true, [0x01F] = true, [0x020] = true,
    [0x028] = true, [0x037] = true, [0x038] = true, [0x044] = true, [0x067] = true, [0x068] = true,
    [0x076] = true, [0x0DD] = true, [0x0DF] = true, [0x0E2] = true}
local function rec_write(line)
    local R = B.rec
    if not R then return end
    R.f:write(('%.2f %s\n'):format(os.clock() - R.t0, line)); R.f:flush()
    R.lines = R.lines + 1
    if R.lines >= 4000 then
        R.f:close(); B.rec = nil
        chat('Recorder stopped by itself (4000 lines). Send me data/record_' .. (my_name() or ''):lower() .. '.txt')
    end
end
local function hex(data)
    local t = {}
    for i = 1, #data do t[i] = ('%02X'):format(data:byte(i)) end
    return table.concat(t, ' ')
end
windower.register_event('incoming chunk', function(id, data)
    if not B.rec or REC_SKIP[id] then return end
    if id == 0x029 then
        local p = packets.parse('incoming', data)
        local m = p and p['Message']
        if m == 6 or m == 20 or m == 97 or m == 646 then
            local mob = windower.ffxi.get_mob_by_id(p['Target'])
            rec_write(('KILL %s (msg %d)'):format(mob and mob.name or '?', m))
        end
    end
    local body = data:sub(5)                 -- leave out the header (it changes every time)
    if B.rec.seen[id] == body then return end
    B.rec.seen[id] = body
    rec_write(('IN 0x%03X len %d: %s'):format(id, #data, hex(data)))
end)
windower.register_event('incoming text', function(original, modified, mode)
    if B.rec then rec_write(('TEXT mode %d: %s'):format(mode, (original or ''):gsub('[%c]', ' '))) end
end)


---------------------------------------------------------------- the ??? card
-- A small card for the ???: an animated Aern (Temenos) / Spheroid (Apollyon), the distance
-- and direction, and who still needs this week's Code. Its border and glow pulse gold,
-- faster the closer you get; once everyone has their Code it turns grey and stops pulsing.
local CODE_ITEM = {Temenos = 10044, Apollyon = 10045}
local CODE_KEY = {Temenos = 'temenos', Apollyon = 'apollyon'}
local CARD_MON = {Temenos = 'aern', Apollyon = 'spheroid'}
local Q = {state = nil, ui = nil, codes = {}, scan_t = -100, drag = nil, geo = nil, frame = -1}

-- the weekly reset: conquest tally, Sunday 00:00 JST = Saturday 15:00 UTC
local function last_reset()
    local now = os.time(os.date('!*t'))          -- UTC seconds
    local anchor = 2 * 86400 + 15 * 3600         -- 1970-01-03 (a Saturday) 15:00 UTC
    return now - ((now - anchor) % (7 * 86400))
end
local function utc_now() return os.time(os.date('!*t')) end

-- this character: holding a Code now (any bag), or got one since the reset
local function holding(item)
    local all = windower.ffxi.get_items()
    if type(all) ~= 'table' then return false end
    for _, bag in pairs(all) do
        if type(bag) == 'table' then
            for _, it in ipairs(bag) do
                if type(it) == 'table' and it.id == item then return true end
            end
        end
    end
    return false
end
local function mark_got(key)
    if not settings.code then settings.code = {temenos = 0, apollyon = 0} end
    if (tonumber(settings.code[key]) or 0) < last_reset() then
        settings.code[key] = utc_now(); settings:save()
    end
end
local function my_codes()
    local reset, out = last_reset(), {}
    for zone, key in pairs(CODE_KEY) do
        out[zone] = (tonumber(settings.code and settings.code[key]) or 0) >= reset
    end
    return out
end
local function send_codes()
    local me = my_name()
    if not me then return end
    local c = my_codes()
    windower.send_ipc_message(('ls|code|%s|%d|%d'):format(me, c.Temenos and 1 or 0, c.Apollyon and 1 or 0))
    local lt, la = QB.my_left('Temenos'), QB.my_left('Apollyon')
    windower.send_ipc_message(('ls|left|%s|%d|%d'):format(me, lt or -1, la or -1))
end
Q.hold = {}                 -- this character holds an unused Code right now (zone -> true)
local function scan_codes()
    for zone, item in pairs(CODE_ITEM) do
        local h = holding(item)
        if h then mark_got(CODE_KEY[zone]) end
        if (Q.hold[zone] or false) ~= h then
            if Q.hold[zone] and not h and ZONE_SET[my_zone()] then B.chest_open_t = os.clock() end   -- Code used on a chest
            Q.hold[zone] = h; B.dirty = true
        end
    end
    send_codes()
end
QB.holding_code = function(zone)
    if B.demo then return B.demo == 'code' end
    return Q.hold[zone] or false
end
-- backup: the chat line "Obtained temporary item: Temenos code."
windower.register_event('incoming text', function(original, modified, mode)
    if said_by_player(mode) then return end
    if not original or not original:find('Obtained', 1, true) then return end
    local low = original:lower()
    for zone, key in pairs(CODE_KEY) do
        if low:find(key .. ' code', 1, true) then mark_got(key); send_codes(); B.dirty = true end
    end
end)
windower.register_event('add item', function(bag, index, id, count)
    for zone, item in pairs(CODE_ITEM) do
        if id == item then mark_got(CODE_KEY[zone]); Q.hold[zone] = true; send_codes(); B.dirty = true end
    end
end)
windower.register_event('remove item', function(bag, index, id, count)
    for zone, item in pairs(CODE_ITEM) do
        if id == item then Q.scan_t = -100 end                 -- check the bags again on the next frame
    end
end)

-- who in this zone still needs the Code: list of short names; nil when nothing is known
local function needs(set_name)
    local _, chars = current()
    if not chars or #chars == 0 then return nil end
    local list, unknown = {}, 0
    local me = my_name()
    for _, c in ipairs(chars) do
        local has
        if B.demo then has = (#c.name % 2 == 0)
        elseif c.name == me then has = my_codes()[set_name]
        else
            local pc = Q.codes[c.name]
            if pc and os.clock() - pc.t < 300 then has = pc[set_name] end
        end
        if has == nil then unknown = unknown + 1; list[#list + 1] = c.short .. '?'
        elseif not has then list[#list + 1] = c.short end
    end
    return list, #chars
end

-- did this character get this week's Code here? true / false / nil (not heard yet)
QB.code_of = function(name, set_name)
    if B.demo then return (#name % 2 == 0) end
    if name == my_name() then return my_codes()[set_name] end
    local pc = Q.codes[name]
    if pc and os.clock() - pc.t < 300 then return pc[set_name] end
    return nil
end

QB.shown_here = function()
    -- this window's own choice (//ls show / //ls hide) wins over //ls main
    if settings.here == 'show' then return true end
    if settings.here == 'hide' then return false end
    local m = tostring(settings.main or '')
    return m == '' or (my_name() or ''):lower() == m:lower()
end
QB.all_have = function()
    local set_name = ZONE_SET[my_zone()]
    if not set_name then return false end
    local list = needs(set_name)
    return list ~= nil and #list == 0
end
-- times this character may still collect data this week (nil = not known yet)
local LEFT_MAX = 5
Q.left = {}
QB.my_left = function(zone)
    local key = CODE_KEY[zone]
    if not key or not settings.left then return nil end
    local v, t = tonumber(settings.left[key]), tonumber(settings.left['t_' .. key]) or 0
    if not v or v < 0 then return nil end
    if t < last_reset() then return LEFT_MAX end             -- a new week since it was said
    return v
end
QB.left_of = function(name, zone)
    if name == my_name() then return QB.my_left(zone) end
    local pl = Q.left[name]
    if pl and os.clock() - pl.t < 300 then return pl[zone] end
    return nil
end
QB.left_text = function(zone)
    if B.demo then return '3/5', 3 end
    local n = QB.my_left(zone)
    return (n and tostring(n) or '?') .. '/' .. LEFT_MAX, n
end
-- "Temenos Operator : You may collect data 3 more times."
windower.register_event('incoming text', function(original, modified, mode)
    if not original or said_by_player(mode) then return end
    local n = original:match('may collect data (%d+) more time')
    if not n then return end
    local zone = original:find('Apollyon', 1, true) and 'Apollyon' or (original:find('Temenos', 1, true) and 'Temenos') or ZONE_SET[my_zone()]
    local key = zone and CODE_KEY[zone]
    if not key then return end
    settings.left = settings.left or {}
    settings.left[key] = tonumber(n); settings.left['t_' .. key] = utc_now()
    settings:save(); send_codes(); B.chest_open_t = os.clock(); B.dirty = true
end)

QB.i_have_code = function()
    local set_name = ZONE_SET[my_zone()]
    return set_name and my_codes()[set_name] or false
end
QB.code_line = function()
    local set_name = ZONE_SET[my_zone()]
    if not set_name then return nil end
    local list = needs(set_name)
    if not list then return nil end
    if #list == 0 then return ('Everyone has this week\'s %s Code - you can skip it.'):format(set_name) end
    return ('Needs the %s Code: %s.'):format(set_name, table.concat(list, ', '))
end

---------------------------------------------------------------- touching the ??? (the way Moglophone does it)
-- Each window looks after its own character: if they still need this week's Code and stand close to
-- a targetable ???, they touch it (from up to settings.touch_walk yalms they walk up to it first).
-- Only when free: not fighting, not in a menu or event, standing still, and not just busy with something
-- else. The windows take turns (alphabetical, a moment apart), never two at once. 3 tries per ???.
local TOUCH = {REACH = 5.5, STOP = 3, run = nil, tries = {}, other = nil, moved = 0, spot = nil,
               own = -99, zoned = -99, since = nil, next = 0, t = 0}
local MOVE_KEYS = {[17] = true, [30] = true, [31] = true, [32] = true, [200] = true, [203] = true, [205] = true, [208] = true,
                   [71] = true, [72] = true, [73] = true, [75] = true, [77] = true, [79] = true, [80] = true, [81] = true}
local function touch_say(s) windower.send_ipc_message('ls|touch|' .. s) end
local function touch_rank()                    -- this character's place in line: the others here before it alphabetically
    local me, z, n = my_name() or '', my_zone(), 0
    for name, p in pairs(B.peers) do
        if name < me and p.zone == z and os.clock() - (p.t or -999) < 60 then n = n + 1 end
    end
    return n
end
function TOUCH.over(why)
    local r = TOUCH.run
    if not r then return end
    if r.phase == 'walk' then windower.ffxi.run(false) end
    TOUCH.run = nil
    touch_say('free')
    if why then chat(why) end
end
function TOUCH.touch(q)
    local r = TOUCH.run
    r.phase, r.t = 'wait', os.clock()
    TOUCH.tries[q.id] = (TOUCH.tries[q.id] or 0) + 1
    touch_say('busy')
    set_target(q)
    packets.inject(packets.new('outgoing', 0x01A, {['Target'] = q.id, ['Target Index'] = q.index, ['Category'] = 0, ['Param'] = 0}))
end
function TOUCH.tick(now)
    if not settings then return end
    local info, p = windower.ffxi.get_info(), windower.ffxi.get_player()
    local set = info and ZONE_SET[info.zone]
    local r = TOUCH.run
    if r then
        local q = windower.ffxi.get_mob_by_id(r.id)
        if not set or not settings.enabled or not settings.touch then return TOUCH.over() end
        if my_codes()[set] then return TOUCH.over(('Got this week\'s %s Code.'):format(set)) end
        if not is_qqq(q) then return TOUCH.over() end
        local d = yalms(q)
        if r.phase == 'walk' then
            local me = windower.ffxi.get_mob_by_target('me')
            if not me or not p or p.status ~= 0 then TOUCH.next = now + 5; return TOUCH.over() end
            if d < r.best - 0.5 then r.best, r.best_t = d, now end
            if d <= TOUCH.STOP then windower.ffxi.run(false); r.phase, r.t = 'arrive', now
            elseif now - r.best_t > 2.5 or now - r.t > 12 then
                TOUCH.next = now + 30
                TOUCH.over(('Couldn\'t walk to the ??? (%.1fy), something is in the way. Trying again in 30s.'):format(d))
            else windower.ffxi.run(angle_to(me.x, me.y, q.x, q.y)) end
        elseif r.phase == 'arrive' then                -- stand still a moment first
            if now - r.t > 0.8 then
                if d > TOUCH.REACH then TOUCH.next = now + 10; return TOUCH.over() end
                TOUCH.touch(q)
            end
        elseif r.phase == 'wait' then                  -- the Code comes in (or a menu / event is yours to read)
            if now - r.t > 6 then
                TOUCH.next = now + 8
                TOUCH.over((TOUCH.tries[r.id] or 0) >= 3 and 'Touched the ??? 3 times and no Code came - leaving it to you.' or nil)
            end
        end
        return
    end
    if not (settings.enabled and settings.touch and set and p) or going then TOUCH.since = nil; return end
    if my_codes()[set] or now < TOUCH.next or now - TOUCH.zoned < 5 then return end
    local me = windower.ffxi.get_mob_by_target('me')
    if not (me and me.x) then return end
    if not TOUCH.spot or math.abs(TOUCH.spot[1] - me.x) + math.abs(TOUCH.spot[2] - me.y) > 0.1 then TOUCH.moved = now end
    TOUCH.spot = {me.x, me.y}
    local q, d, hidden = nearest_qqq()
    if not q or hidden or (TOUCH.tries[q.id] or 0) >= 3 then TOUCH.since = nil; return end
    local walk = math.max(0, tonumber(settings.touch_walk) or 0)
    if d > math.max(TOUCH.REACH, walk) then TOUCH.since = nil; return end
    if p.status ~= 0 or info.menu_open or now - TOUCH.moved < 1.5 or now - TOUCH.own < 4 then TOUCH.since = nil; return end
    TOUCH.since = TOUCH.since or now
    if (TOUCH.other and now - TOUCH.other < 10) or now < TOUCH.since + 0.5 + touch_rank() * 1.5 then return end
    TOUCH.since = nil
    TOUCH.run = {id = q.id, index = q.index, t = now, best = d, best_t = now}
    if d > TOUCH.REACH then
        TOUCH.run.phase = 'walk'
        pcall(windower.ffxi.follow, -1)             -- let go of /follow, or it pulls back
        touch_say('busy')
    else
        TOUCH.touch(q)
    end
end
windower.register_event('prerender', function()
    local now = os.clock()
    if now - TOUCH.t < 0.2 then return end
    TOUCH.t = now
    TOUCH.tick(now)
end)
windower.register_event('outgoing chunk', function(id)
    if (id == 0x01A or id == 0x05B or id == 0x036) and not TOUCH.run then TOUCH.own = os.clock() end   -- you (or another addon) are busy
end)
windower.register_event('keyboard', function(dik, down)      -- a movement key while walking: you're taking over
    if down and MOVE_KEYS[dik] and TOUCH.run and TOUCH.run.phase == 'walk' and not windower.ffxi.get_info().chat_open then
        TOUCH.over('Stopped walking to the ???, you moved. Trying again in 5s.')
        TOUCH.next = os.clock() + 5
    end
end)
windower.register_event('ipc message', function(msg)
    if msg == 'ls|touch|busy' then TOUCH.other = os.clock()
    elseif msg == 'ls|touch|free' then TOUCH.other = nil; if TOUCH.since then TOUCH.since = os.clock() end end   -- the line moves up
end)
windower.register_event('zone change', function()
    if TOUCH.run then TOUCH.over() end
    TOUCH.zoned, TOUCH.tries, TOUCH.next, TOUCH.since, TOUCH.spot = os.clock(), {}, 0, nil, nil
end)
windower.register_event('unload', function() TOUCH.over() end)
QB.touch_toggle = function(arg, arg2)
    if arg == 'walk' then
        local n = tonumber(arg2)
        if not n then return chat(('Walks to the ??? from %dy (//ls touch walk <yalms>, 0 = don\'t walk).'):format(tonumber(settings.touch_walk) or 0)) end
        settings.touch_walk = math.max(0, math.min(30, n)); settings:save()
        return chat(settings.touch_walk > 0 and ('Walks up to the ??? from %dy away, then touches it.'):format(settings.touch_walk)
            or 'Doesn\'t walk: touches the ??? only when already in reach.')
    end
    if arg == 'on' then settings.touch = true elseif arg == 'off' then settings.touch = false else settings.touch = not settings.touch end
    settings:save()
    if not settings.touch then TOUCH.over() end
    chat(settings.touch and 'Auto-touch on: characters who still need this week\'s Code touch the ??? when close.' or 'Auto-touch off.')
end

local function q_build()
    if Q.ui then return end
    local ui = {all = {}}
    local function keep(o) ui.all[#ui.all + 1] = o; return o end
    ui.glow = keep(rect(255, 205, 80, 0))
    ui.bg = keep(rect(0, 0, 0, 200))
    ui.edge = {keep(rect(255, 255, 255)), keep(rect(255, 255, 255)), keep(rect(255, 255, 255)), keep(rect(255, 255, 255))}
    ui.mon = keep(picture())
    local k = tonumber(settings.box.scale) or 1
    ui.main = keep(label(math.floor(13 * k)))
    ui.dir = keep(label(math.floor(9 * k)))
    ui.code = keep(label(math.floor(9 * k)))
    Q.ui, Q.k = ui, k
end
local function q_destroy()
    if Q.ui then for _, o in ipairs(Q.ui.all) do o:destroy() end end
    Q.ui, Q.geo = nil, nil
end
QB.destroy = q_destroy
QB.hide = function()
    Q.state = nil
    if Q.ui then for _, o in ipairs(Q.ui.all) do o:hide() end end
    Q.geo = nil
end
QB.show = function(st) Q.state = st end

local function q_draw(now)
    local st = Q.state
    if (tonumber(settings.box.scale) or 1) ~= Q.k then q_destroy() end
    q_build()
    local ui, k, T = Q.ui, Q.k, theme()
    local set_name = ZONE_SET[my_zone()] or 'Temenos'

    -- texts
    local main, dir, code_txt, done
    if st.gauge then
        main, dir = '??? monster', st.gauge .. ' - the ??? appears where it dies'
    else
        main = ('???  %.1fy'):format(st.dist or 0)
        dir = (st.dir or '') .. (st.hidden and '  (not targetable yet)' or '')
    end
    local list, n = needs(set_name)
    if list then
        if #list == 0 then code_txt, done = 'Everyone has this week\'s Code - skip it', true
        else code_txt = 'Needs Code: ' .. table.concat(list, ', ') end
    else
        code_txt = QB.i_have_code() and 'You have this week\'s Code' or 'Code: not yet this week'
        done = QB.i_have_code()
    end

    -- size
    local fs_main, fs_small = math.floor(13 * k), math.floor(9 * k)
    local pad = math.floor(5 * k)
    local H = math.floor(52 * k)
    local ms = H - 4
    local tw = math.max(#main * fs_main * 0.85, #dir * fs_small * 0.78, #code_txt * fs_small * 0.78)
    local W = math.floor(pad + ms + pad + tw + pad * 2)
    local ws = windower.get_windower_settings()
    local x = math.max(0, math.min(settings.box.pos.x, ws.ui_x_res - W))
    local y = math.max(0, math.min(settings.box.pos.y, ws.ui_y_res - H))

    -- pulse: faster when closer; none once everyone has the Code
    local p = 0
    if not done and st.dist then
        local period = math.max(0.35, math.min(1.6, st.dist / 25))
        p = (math.sin(now * 2 * math.pi / period) + 1) / 2
    elseif not done then
        p = (math.sin(now * 2 * math.pi / 1.2) + 1) / 2
    end
    local bg, bd = T.bg, T.border or {150, 160, 180, 255, 2}
    ui.bg:color(bg[1], bg[2], bg[3]); ui.bg:alpha(math.max(bg[4], 170)); place(ui.bg, x, y, W, H)
    local er, eg, eb
    if done then er, eg, eb = 110, 110, 120
    else er = math.floor(bd[1] + (255 - bd[1]) * p); eg = math.floor(bd[2] + (205 - bd[2]) * p); eb = math.floor(bd[3] + (80 - bd[3]) * p) end
    local bw = math.max(2, bd[5] or 2)
    for _, e in ipairs(ui.edge) do e:color(er, eg, eb); e:alpha(255) end
    place(ui.edge[1], x, y, W, bw); place(ui.edge[2], x, y + H - bw, W, bw)
    place(ui.edge[3], x, y, bw, H); place(ui.edge[4], x + W - bw, y, bw, H)
    if done then ui.glow:hide()
    else
        local g = math.floor((3 + 5 * p) * k)
        ui.glow:alpha(math.floor(40 + 110 * p)); place(ui.glow, x - g, y - g, W + g * 2, H + g * 2)
    end

    -- the monster
    local f = math.floor(now * SPRITE_FPS) % SPRITE_FRAMES
    ui.mon:path(sprite_path(CARD_MON[set_name] or 'aern', f))
    ui.mon:alpha(done and 120 or 255)
    place(ui.mon, x + pad, y + 2, ms, ms)

    -- words
    local tx = x + pad + ms + pad
    ui.main:text(main)
    if done then ui.main:color(170, 170, 180) else ui.main:color(255, 222, 150) end
    place(ui.main, tx, y + pad - 1)
    ui.dir:text(dir); ui.dir:color(done and 150 or 215, done and 150 or 220, done and 160 or 235)
    place(ui.dir, tx, y + pad + fs_main * 1.45)
    ui.code:text(code_txt)
    if done then ui.code:color(140, 200, 140) else ui.code:color(255, 190, 110) end
    place(ui.code, tx, y + pad + fs_main * 1.45 + fs_small * 1.4)
    Q.geo = {x = x, y = y, w = W, h = H}
end

QB.tick = function(now)
    if not settings then return end
    if now - Q.scan_t > 15 and windower.ffxi.get_player() then Q.scan_t = now; scan_codes() end
    if not Q.state then return end
    if not Q.state.test and not QB.shown_here() then QB.hide(); return end
    q_draw(now)
end

-- drag the card anywhere; Ctrl + scroll over it to resize
B.mouse_box = function(t, x, y, delta, blocked)
    local g = Q.geo
    if not g then Q.drag = nil; return end
    if Q.drag then
        if t == 0 then settings.box.pos.x, settings.box.pos.y = x - Q.drag.dx, y - Q.drag.dy; return true
        elseif t == 2 then Q.drag = nil; settings:save(); return true end
    end
    if blocked then return end
    if x < g.x or x > g.x + g.w or y < g.y or y > g.y + g.h then return end
    if t == 1 then Q.drag = {dx = x - g.x, dy = y - g.y}; return true
    elseif t == 2 then return true
    elseif t == 10 and B.ctrl then
        settings.box.scale = math.max(0.6, math.min(2.5, (tonumber(settings.box.scale) or 1) + (delta > 0 and 0.1 or -0.1)))
        settings:save(); return true
    end
end

---------------------------------------------------------------- /check result
windower.register_event('incoming chunk', function(id, data)
    if id ~= 0x029 or not settings.enabled then return end
    local p = packets.parse('incoming', data)
    if p and p['Message'] == 249 then
        local m = windower.ffxi.get_mob_by_id(p['Target'])
        if m and (not gauge_mob or gauge_mob.id ~= m.id) then
            gauge_mob = {id = m.id, name = m.name, x = m.x, y = m.y}
            windower.add_to_chat(167, ('[LimbusScout] %s is the ??? monster! Kill it and the ??? spawns where it dies.')
                :format(m.name))
        end
    end
end)

---------------------------------------------------------------- Units and matter
-- Only the window that shows the bar asks for Units (once a minute in Limbus), so they don't all ask.
windower.register_event('prerender', function()
    local now = os.clock()
    local z = ZONE_SET[my_zone()]
    if not z or not settings or B.demo then return end
    -- every window counts its own character's matter and tells the others
    -- (1.24.1) your bags are read only when an item came or went (or once a minute): reading several bags for both
    -- zones every 3 s was slow, and it landed in the middle of fights
    if now - B.matter_t > 3 and (B.matter_dirty ~= false or now - B.matter_t > 60) then
        B.matter_t, B.matter_dirty = now, false
        local n = count_matter(z)
        local other = z == 'Temenos' and 'Apollyon' or 'Temenos'
        local n2 = count_matter(other)                          -- the other zone's matter too (shown in the full grid)
        if n2 ~= B.matter[other] then B.matter[other] = n2; B.dirty = true end
        local me = my_name()
        if n ~= B.matter[z] or now - (B.mat_sent or 0) > 30 then
            if n ~= B.matter[z] then B.dirty = true end
            B.matter[z] = n
            B.mat_sent = now
            if me then windower.send_ipc_message(('ls|mat|%s|%s|%d'):format(me, z, n)) end
        end
    end
    if not QB.shown_here() then return end
    -- after a menu or event closes (the furnace, an NPC, a chest), ask again a second later
    local p = windower.ffxi.get_player()
    local st = p and p.status
    if B.last_status == 4 and st ~= 4 then B.units_t = now - 59 end
    B.last_status = st
    if now - B.units_t > 60 then B.units_t = now; ask_units() end
end)

windower.register_event('incoming chunk', function(id, data)
    if id ~= 0x118 or #data < 0xA0 then return end
    local function int(at)
        local v = data:byte(at) + data:byte(at + 1) * 256 + data:byte(at + 2) * 65536 + data:byte(at + 3) * 16777216
        if v >= 2147483648 then v = v - 4294967296 end
        return v
    end
    local t, a = int(0x98 + 1), int(0x9C + 1)
    -- keep the whole message once (data/units_<name>.txt) to find where the game keeps the Units cap
    if false and not B.units_dumped then
        B.units_dumped = true
        local me = my_name() or 'x'
        local f = io.open(windower.addon_path .. 'data/units_' .. me .. '.txt', 'w')
        if f then
            local hex = {}
            for i = 1, #data do hex[#hex + 1] = ('%02X'):format(data:byte(i)) end
            f:write(('length %d (Temenos %d, Apollyon %d)\n'):format(#data, t, a))
            for i = 1, #hex, 16 do f:write(('%04X  %s\n'):format(i - 1, table.concat(hex, ' ', i, math.min(#hex, i + 15)))) end
            f:close()
        end
    end
    if t ~= B.units.Temenos or a ~= B.units.Apollyon then
        B.units.Temenos, B.units.Apollyon = math.max(0, t), math.max(0, a)
        B.dirty = true
    end
end)

---------------------------------------------------------------- the 5k chest
-- Each character has one bonus chest per zone (one tower in Temenos, one sector in Apollyon) that
-- gives 5,000 Units instead of 3,000, with a much better chance of matter. It stays the same chest
-- (even over the weekly reset) until it's opened, then moves at random (it can stay put). So every
-- chest that gave 3,000 since the last 5,000 can't be it. We read the Units message when a chest
-- opens, note which tower/sector you're in, and keep that per character.
local BONUS_KEY = {Temenos = 'temenos', Apollyon = 'apollyon'}
B.bonus = {}                              -- other characters: name -> {Temenos = {north = true}, ...}

local function parts_of(set_name)
    local list = {}
    for _, g in ipairs(DATA_SETS[set_name] or {}) do list[#list + 1] = g[2] end
    return list
end
local function my_misses(set_name)            -- this character's 3k chests, as a set
    local out = {}
    local str = settings and settings.bonus and settings.bonus[BONUS_KEY[set_name]] or ''
    for p in tostring(str):gmatch('[%a]+') do out[p] = true end
    return out
end
local function misses_of(name, set_name)
    if name == my_name() then return my_misses(set_name) end
    local b = B.bonus[name]
    return b and b[set_name] or nil
end
-- where the 5k chest can be: the parts not ruled out (all four if nothing is known yet)
local function bonus_candidates(name, set_name)
    local miss = misses_of(name, set_name)
    if not miss then return nil end
    local out = {}
    for _, p in ipairs(parts_of(set_name)) do if not miss[p] then out[#out + 1] = p end end
    return out
end
local PART_LETTER = {north = 'N', west = 'W', east = 'E', central = 'C', nw = 'NW', sw = 'SW', ne = 'NE', se = 'SE'}
local PART_NAME = {north = 'North', west = 'West', east = 'East', central = 'Central', nw = 'NW', sw = 'SW', ne = 'NE', se = 'SE'}
function BONUS.text(name, set_name, long)
    if B.demo then                                   -- made-up 5k chests for the demo
        local parts = parts_of(set_name)
        local k = #name % 3
        local pick = k == 0 and {parts[2]} or (k == 1 and {parts[1], parts[3]} or {parts[2], parts[3], parts[4]})
        local w = {}
        for _, p in ipairs(pick) do w[#w + 1] = long and PART_NAME[p] or PART_LETTER[p] end
        return table.concat(w, long and ' or ' or ' ')
    end
    local c = bonus_candidates(name, set_name)
    if not c or #c == 0 or #c == #parts_of(set_name) then return nil end
    local words = {}
    for _, p in ipairs(c) do words[#words + 1] = long and PART_NAME[p] or PART_LETTER[p] end
    return table.concat(words, long and ' or ' or ' ')
end
local function send_bonus()
    local me = my_name()
    if not me or not settings then return end
    local function enc(set_name)
        local t = {}
        for p in pairs(my_misses(set_name)) do t[#t + 1] = p end
        return #t > 0 and table.concat(t, '.') or '-'
    end
    windower.send_ipc_message(('ls|bonus|%s|%s|%s'):format(me, enc('Temenos'), enc('Apollyon')))
end
local function set_misses(set_name, set)
    local t = {}
    for p in pairs(set) do t[#t + 1] = p end
    table.sort(t)
    settings.bonus = settings.bonus or {temenos = '', apollyon = ''}
    settings.bonus[BONUS_KEY[set_name]] = table.concat(t, ',')
    settings:save(); send_bonus(); B.dirty = true
end

-- "... 3,000 ... units" / "... 5,000 ... units" when a chest opens (kills give a few hundred)
windower.register_event('incoming text', function(original, modified, mode)
    if not settings or said_by_player(mode) or mode == 207 then return end
    local set_name = ZONE_SET[my_zone()]
    if not set_name then return end
    local t = (original or ''):gsub('[%z\1-\31]', ' ')
    local low = t:lower()
    if not low:find('unit') then return end
    -- never our own chat lines (they mention Units too and would set this off again and again),
    -- and never Units being spent (the Furnace: "Fusing your ... with 15000 Apollyon Units")
    if low:find('limbusscout', 1, true) or low:find('fusing', 1, true) or low:find('furnace', 1, true)
        or low:find(' with ', 1, true) then return end
    -- the game's own line: "Acquired Temenos Units: 3000. Remaining Temenos Units: ..."
    local num = t:match('[Aa]cquired %a+ [Uu]nits: ([%d,]+)') or t:match('(%d[%d,]*)%s*%a*%s*[Uu]nits?')
    local n = num and tonumber((num:gsub(',', '')))
    if not n or n < 1000 or n > 5000 then return end                -- a chest gives 3,000 or 5,000 at most
    -- only our own chest (a party member's line would name them)
    for name in pairs(B.peers) do if name ~= my_name() and t:find(name, 1, true) then return end end
    local gi = current_part(set_name)
    local part = gi and DATA_SETS[set_name][gi][2]
    if not part then
        return chat(('%s Units from a chest, but I could not tell which %s - //ls bonus <part> 3 or 5 to note it.')
            :format(commas(n), set_name == 'Temenos' and 'tower' or 'sector'))
    end
    local ck = set_name:lower()
    if settings.cap and (tonumber(settings.cap[ck]) or 0) > 0 then
        settings.cap[ck] = tonumber(settings.cap[ck]) + 3000; settings:save(); B.dirty = true
    end
    local miss = my_misses(set_name)
    if n == 5000 then
        set_misses(set_name, {})
        chat(('5,000 Units from the %s chest - the bonus chest moves now (it can stay on %s, 1 in 4).'):format(PART_NAME[part], PART_NAME[part]))
    elseif n == 3000 then
        miss[part] = true
        local all = true
        for _, p in ipairs(parts_of(set_name)) do if not miss[p] then all = false end end
        if all then miss = {[part] = true} end              -- can't all be ruled out: start again from this one
        set_misses(set_name, miss)
        local left = BONUS.text(my_name(), set_name, true)
        chat(('3,000 Units from the %s chest - your 5k chest is %s.'):format(PART_NAME[part], left and ('now ' .. left) or 'one of the others'))
    else
        chat(('%s Units from the chest (near your cap?) - not counted for the 5k chest.'):format(commas(n)))
    end
end)

---------------------------------------------------------------- auto-disengage
-- //ls disengage: when the last of your characters gets this floor's card, each window stops
-- attacking (/attack off) - only at that moment, so you can still fight a floor everyone has done.
-- A card landing in this character's bags is sent to the other windows at once. (A window in the
-- background draws only a few frames a second, so waiting for the next frame made it look missing.)
local function card_changed(bag, index, id)
    if bag ~= 3 or not id or id < 9956 or id > 9998 or B.demo then return end
    local function push()
        local m, sig = read_mine()
        if sig ~= B.mine_sig then B.mine, B.mine_sig = m, sig; B.dirty = true end
        send_mine()
    end
    push()
    coroutine.schedule(push, 0.3)          -- again a moment later, once the game has filed it in the bag
end
windower.register_event('add item', card_changed)
windower.register_event('remove item', card_changed)
local DIS = {all = {}, t = 0}
windower.register_event('prerender', function()
    local now = os.clock()
    if now - DIS.t < 0.1 then return end
    DIS.t = now
    -- check our own cards often while auto-disengage is on, and tell the others at once
    if settings and settings.auto_disengage and not B.demo and ZONE_SET[my_zone()] then
        local m, sig = read_mine()
        if sig ~= B.mine_sig then
            if B.mine_sig ~= '' and sig == '' then B.chest_open_t = now end
            B.mine, B.mine_sig = m, sig; send_mine(); B.dirty = true
        end
    end
    if not settings or not settings.auto_disengage or B.demo then return end
    local set_name, chars = current()
    if not set_name or not chars or #chars == 0 then return end
    local gi = current_part(set_name)
    local fl = tonumber((B.floor_name or ''):lower():match('f(%d)'))
    -- Apollyon only names the wing ("NW_Floor_"): the map knows which floor (island) you're on
    if not fl and set_name == 'Apollyon' and MAP and MAP.where then
        local k = MAP.where()
        fl = k and tonumber(k:match('^A[NS][EW](%d)$'))
    end
    if not gi or not fl then return end
    local g = DATA_SETS[set_name][gi]
    if fl > floors(g[2]) then return end
    local id = g[3] + fl - 1
    local all = true
    for _, c in ipairs(chars) do if not (c.ids and c.ids[id]) then all = false; break end end
    local was = DIS.all[id]
    DIS.all[id] = all
    -- someone has been missing this card for a while (not just a blink while the game resends
    -- everyone's key items, as it does when you arrive on a floor)
    DIS.missing = DIS.missing or {}
    if not all then DIS.missing[id] = DIS.missing[id] or now end
    local missing_since = DIS.missing[id]
    if all then DIS.missing[id] = nil end
    -- the last card just came in: for the next 30 seconds, stop attacking whenever this character
    -- is engaged (the game can ignore one /attack off, and the next monster may already be pulled)
    if all and was == false and missing_since and now - missing_since >= 5 then
        DIS.until_t, DIS.sent, DIS.told = now + 30, 0, false
    end
    if DIS.until_t and now < DIS.until_t then
        local p = windower.ffxi.get_player()
        if p and p.status == 1 and now - (DIS.sent or 0) >= 1.5 then
            DIS.sent = now
            windower.send_command('input /attack off')
            if not DIS.told then
                DIS.told = true
                chat(('Everyone has the %s F%d card - stopped attacking.'):format(g[1], fl))
            end
        end
    elseif DIS.until_t then
        DIS.until_t = nil
    end
end)

---------------------------------------------------------------- ??? spots for the map
-- Every ??? seen this visit (and the monster that drops one), kept after you walk away so the map
-- can still show it; one you're close to that has gone (opened) is dropped.
local REP = require('lsreports')      -- ??? spots players report on FFXIAH (read only when asked or on entering)
local LINE = require('lsline')        -- the in-game line to the ??? (renderer from TargetLines, credited there)
local SEEN = {list = {}, t = 0}
windower.register_event('prerender', function()
    local now = os.clock()
    if now - SEEN.t < 0.5 then return end
    SEEN.t = now
    if not ZONE_SET[my_zone()] then SEEN.list = {}; return end
    local me = windower.ffxi.get_mob_by_target('me')
    if not me then return end
    local here = {}
    for _, m in pairs(mob_array()) do
        if is_qqq(m) then
            here[m.id] = true; SEEN.list[m.id] = {x = m.x, y = m.y, label = '???'}
            -- the last one seen, for //ls post
            SEEN.last = {zone = ZONE_SET[my_zone()], key = MAP and MAP.where and MAP.where(), x = m.x, y = m.y, t = os.time()}
        end
    end
    if gauge_mob and gauge_mob.x then
        here[gauge_mob.id] = true
        SEEN.list[gauge_mob.id] = {x = gauge_mob.x, y = gauge_mob.y, label = gauge_mob.name .. ' (???)'}
    end
    for id, q in pairs(SEEN.list) do
        if not here[id] and math.sqrt((q.x - me.x) ^ 2 + (q.y - me.y) ^ 2) < 35 then SEEN.list[id] = nil end
    end
    -- TargetLines draws a line from you to the nearest ??? within 50 yalms (only told when it changes)
    local want
    -- only while you're still after the ???: the finder is on and someone still needs this week's Code
    if settings.targetline ~= false and settings.enabled and not QB.all_have() then
        local q, d = nearest_qqq()
        if q and d <= 50 then want = q.id end
    end
    if want ~= SEEN.line_id then SEEN.line_id = want; LINE.set(want) end
end)
windower.register_event('prerender', function() LINE.tick() end)
windower.register_event('unload', function() LINE.stop() end)
windower.register_event('zone change', function() SEEN.list = {} end)

---------------------------------------------------------------- FFXIAH reports under the bar
-- The newest ??? report for your server from the community thread for this zone, in a strip under
-- the bar: "FFXIAH ??? (Asura): SE F4 - Exit  (Dec 13)". Read when you enter (only the window showing
-- the bar, at most every 20 minutes) or with //ls reports.
local RS = {t = 0}
local MONTHS = {'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'}
local function my_server()
    local i = windower.ffxi.get_info()
    local sv = i and res.servers and res.servers[i.server]
    return sv and sv.en or nil
end
local function part_label(zone, part)
    if not part then return '' end
    if zone == 'Apollyon' then return part:upper() end
    return part:sub(1, 1):upper() .. part:sub(2)
end
local function report_text(zone, r)
    local where = part_label(zone, r.part) .. (r.floor and (' F' .. r.floor) or '')
    local y, m, d = r.date:match('(%d+)%-(%d+)%-(%d+)')
    local when = m and (MONTHS[tonumber(m)] .. ' ' .. tonumber(d)) or r.date
    return ('%s - %s  (%s)'):format(where ~= '' and where or '?', r.loc ~= '' and r.loc or 'no details', when)
end
local function fetch_reports(zone, force)
    if not zone then return end
    local c = REP.get(zone, force and 0 or 1200)
    B.dirty = true
    return c
end
windower.register_event('zone change', function(new_id)
    local zone = ZONE_SET[new_id]
    if not zone or not settings or settings.reports == false then return end
    coroutine.schedule(function()
        if ZONE_SET[my_zone()] == zone and QB.shown_here() then fetch_reports(zone) end
    end, 8)
end)
windower.register_event('prerender', function()
    local now = os.clock()
    if now - RS.t < 0.5 then return end
    RS.t = now
    local zone = ZONE_SET[my_zone()]
    local g = B.geo
    local list = zone and settings and settings.reports ~= false and REP.for_server(zone, my_server(), 7) or {}
    if not (g and zone and #list > 0) then if RS.box then RS.box:hide() end; return end
    if not RS.box then
        RS.box = texts.new('', {pos = {x = 0, y = 0}, text = {font = 'Arial', size = 9, stroke = {width = 0}},
            bg = {alpha = 215, red = 14, green = 16, blue = 24, visible = true}, flags = {draggable = false, bold = true}, padding = 3})
    end
    local fs = math.max(7, math.floor((bar_size() or 20) * 0.42))   -- the bar's small text size (also under the full grid)
    local n = REP.agree(list, list[1])
    local lines = {('FFXIAH ??? (%s): %s%s'):format(my_server() or '?', report_text(zone, list[1]),
        n > 1 and ('  [%d reports]'):format(n) or '')}
    if list[2] then lines[2] = '   before: ' .. report_text(zone, list[2]) end
    -- never wider than the bar: long locations are cut
    local maxc = math.max(30, math.floor(g.w / (fs * 0.62)))
    for i, l in ipairs(lines) do if #l > maxc then lines[i] = l:sub(1, maxc - 3) .. '...' end end
    RS.box:size(fs); RS.box:text(table.concat(lines, '\n')); RS.box:color(225, 190, 255)
    RS.box:pos(g.x, g.y + g.h + 2); RS.box:show()
end)

---------------------------------------------------------------- floor map (lsmap.lua)
MAP = require('lsmap')
MAP.init({
    data = function() return settings.map end,
    save = function() settings:save() end,
    theme = theme,
    floor_name = function() return B.floor_name end,
    qqq = function() local out = {} for _, q in pairs(SEEN.list) do out[#out + 1] = q end return out end,
    want_line = function() return settings.enabled and not QB.all_have() end,   -- still after the ???
    msg = chat,
    ctrl = function() return B.ctrl end,
    demo = function() return B.demo end,
    -- the one window that writes automatic map line-ups: your //ls main, or else the first of
    -- your characters here by name
    writer = function()
        local me = my_name()
        if not me then return false end
        if settings.main and settings.main ~= '' then return settings.main == me end
        local _, chars = current()
        for _, c in ipairs(chars or {}) do if c.name < me then return false end end
        return true
    end,
})
windower.register_event('prerender', function() MAP.tick(os.clock()) end)
windower.register_event('mouse', require('ontop').wrap(function(t, x, y, delta, blocked)
    local took = false
    for _, fn in ipairs({B.mouse_bar, B.mouse_box, MAP.mouse}) do
        if fn(t, x, y, delta, blocked or took) then took = true end
    end
    if took then return true end
end, {   -- ontop.lua: clicks stay with the window in use, not whatever is under it
    windows = function() local m = MAP.rect(); return m and {m} or nil end,
    panel = function(x, y)
        for _, g in ipairs({B.geo or false, Q.geo or false, (B.menu and B.menu.geo) or false}) do
            if g and x >= g.x and x <= g.x + g.w and y >= g.y and y <= g.y + g.h then return true end
        end
        return false
    end,
    busy = function() return B.menu or (B.geo and (B.drag or B.press_btn)) or (Q.geo and Q.drag) or MAP.busy() end,
}))

---------------------------------------------------------------- IPC
windower.register_event('ipc message', function(msg)
    if MAP.ipc(msg) then return end
    local name, zone, ids = msg:match('^ls|data|(%a+)|(%d+)|(.*)$')
    if name then
        local set = {}
        for id in ids:gmatch('%d+') do set[tonumber(id)] = true end
        local old = B.peers[name]
        B.peers[name] = {zone = tonumber(zone), ids = set, t = os.clock()}
        DIS.t = 0                                            -- auto-disengage: look again on the next frame
        if not old or old.zone ~= tonumber(zone) or old.sig ~= ids then B.dirty = true end
        B.peers[name].sig = ids
        return
    end
    local pn, pv = msg:match('^ls|prog|(%a+)|(%d+)$')
    if pn then B.prog[pn] = {pct = tonumber(pv), t = os.clock()}; B.dirty = true; return end
    local mn = msg:match('^ls|main|(%a*)$')
    if mn then settings.main = mn; settings:save(); B.dirty = true; return end
    local ln, lt, la = msg:match('^ls|left|(%a+)|(%-?%d+)|(%-?%d+)$')
    if ln then
        lt, la = tonumber(lt), tonumber(la)
        Q.left[ln] = {Temenos = lt >= 0 and lt or nil, Apollyon = la >= 0 and la or nil, t = os.clock()}
        B.dirty = true; return
    end
    local cn, ct, ca = msg:match('^ls|code|(%a+)|(%d)|(%d)$')
    if cn then Q.codes[cn] = {Temenos = ct == '1', Apollyon = ca == '1', t = os.clock()}; return end
    local mname, mz, mcount = msg:match('^ls|mat|(%a+)|(%a+)|(%d+)$')
    if mname then
        B.peer_mat = B.peer_mat or {}
        B.peer_mat[mname] = B.peer_mat[mname] or {}
        if B.peer_mat[mname][mz] ~= tonumber(mcount) then B.peer_mat[mname][mz] = tonumber(mcount); B.dirty = true end
        return
    end
    local bn, bt, ba = msg:match('^ls|bonus|(%a+)|([%a%.%-]+)|([%a%.%-]+)$')
    if bn then
        local function dec(str) local o = {} for p in str:gmatch('%a+') do o[p] = true end return o end
        B.bonus[bn] = {Temenos = dec(bt), Apollyon = dec(ba)}
        B.dirty = true
        return
    end
    if msg == 'ls|who' then send_mine(); send_codes(); send_bonus(); B.mat_sent = 0; return end
    local kind, id = msg:match('^ls|(%a+)|(%d+)$')
    if kind == 'seen' then announced[tonumber(id)] = true end
end)

windower.register_event('zone change', function()
    B.dirty = true; B.floor_name = nil
    B.units_t = os.clock() - 50                        -- ask for Units about 10 seconds after arriving
    coroutine.schedule(function() send_mine(); windower.send_ipc_message('ls|who') end, 6)
    stop_going()
    announced, targeted, gauge_mob, logged = {}, {}, nil, {}
end)

windower.register_event('unload', function() MAP.close(); stop_going(); destroy_ui(); if B.rec then B.rec.f:close(); B.rec = nil end end)
windower.register_event('login', function()
    init_settings(); B.sig = ''; B.dirty = true
    coroutine.schedule(function() windower.send_ipc_message('ls|who') end, 5)
end)
windower.register_event('logout', function() hide_bar() end)
windower.send_ipc_message('ls|who')

---------------------------------------------------------------- commands
windower.register_event('addon command', function(cmd, arg, arg2)
    if require('updatecheck').command(cmd, arg) then return end
    cmd = (cmd or ''):lower()
    if cmd == 'on' or cmd == 'off' then
        settings.enabled = (cmd == 'on'); settings:save()
        chat('Turned ' .. cmd .. '.')
    elseif cmd == 'go' then
        if not in_limbus() then return chat('Only works in Temenos or Apollyon.') end
        local q, d = nearest_qqq()
        if not q then return chat('No ??? in range.') end
        going = {id = q.id, started = os.clock(), best = d, best_t = os.clock()}
        chat(('Running to the ??? (%.1fy). //ls stop to cancel.'):format(d))
    elseif cmd == 'stop' then
        if TOUCH.run then TOUCH.over('Stopped.'); TOUCH.next = os.clock() + 30 end
        stop_going(going and 'Stopped.' or nil)
    elseif cmd == 'target' or cmd == 't' then
        local q = nearest_qqq()
        if q then set_target(q) else chat('No ??? in range.') end
    elseif cmd == 'touch' then
        QB.touch_toggle((arg or ''):lower(), arg2)
    elseif cmd == 'auto' then
        settings.auto_target = not settings.auto_target; settings:save()
        chat('Auto-target ' .. (settings.auto_target and 'on' or 'off') .. '.')
    elseif cmd == 'disengage' or cmd == 'dis' then
        settings.auto_disengage = not settings.auto_disengage; settings:save()
        chat('Auto-disengage ' .. (settings.auto_disengage and 'on: when the last character gets this floor\'s card, each one stops attacking.' or 'off.'))
    elseif cmd == 'range' and tonumber(arg) then
        settings.target_range = tonumber(arg); settings:save()
        chat('Auto-target range: ' .. arg .. 'y.')
    elseif cmd == 'box' then
        settings.show_box = not settings.show_box; settings:save()
        chat('Box ' .. (settings.show_box and 'shown' or 'hidden') .. '.')
    elseif cmd == 'scan' then
        local list = {}
        for _, m in pairs(windower.ffxi.get_mob_array()) do
            if m.name and m.name ~= '' and m.spawn_type ~= 16 and not m.in_party
               and not m.in_alliance and m.spawn_type ~= 13 and yalms(m) <= 60 then
                list[#list + 1] = m
            end
        end
        table.sort(list, function(a, b) return yalms(a) < yalms(b) end)
        chat(('Scan: %d NPCs/objects within 60y (in Limbus: %s)'):format(#list, tostring(in_limbus())))
        for i = 1, math.min(#list, 20) do
            local m = list[i]
            chat(('  "%s"  %.1fy  targetable=%s  type=%s  idx %d%s'):format(m.name, yalms(m),
                tostring(m.valid_target), tostring(m.spawn_type), m.index, is_qqq(m) and '  <- counts as ???' or ''))
        end
    elseif cmd == 'debug' then
        settings.debug = not settings.debug; settings:save()
        logged = {}
        chat('Debug ' .. (settings.debug and 'on' or 'off') .. '.')
    elseif cmd == 'bar' then
        local a = (arg or ''):lower()
        if a == 'size' and tonumber(arg2) then
            local v = set_bar_size(tonumber(arg2))
            chat('Bar size ' .. v .. (is_down() and ' (Down layout).' or ' (Across).'))
        elseif a == 'reset' then
            settings.bar.x, settings.bar.y, settings.bar.size, settings.bar.size_down = -1, -1, 20, 0
            chat('Bar put back in the middle, size 20.')
        else
            settings.bar.show = not settings.bar.show
            chat('Data bar ' .. (settings.bar.show and 'shown (in Temenos and Apollyon)' or 'hidden') .. '.')
        end
        settings:save(); B.dirty = true
    elseif cmd == 'names' then
        local v = (arg or ''):lower()
        if v == 'full' or v == 'short' then
            B.anchor = B.geo and {cx = B.geo.x + B.geo.w / 2, y = B.geo.y}
            settings.bar.names = v; settings:save(); B.dirty = true
            chat('Names on the bar: ' .. (v == 'full' and 'Full' or 'Short') .. '.')
        else
            chat('Names on the bar now: ' .. (settings.bar.names == 'short' and 'Short' or 'Full') .. '. //ls names full  or  //ls names short  (or right-click the bar)')
        end
    elseif cmd == 'layout' then
        local v = (arg or ''):lower()
        if v == 'across' or v == 'down' then
            B.anchor = B.geo and {cx = B.geo.x + B.geo.w / 2, y = B.geo.y}
            settings.bar.layout = v; settings:save(); B.dirty = true
            chat('Bar layout: ' .. (v == 'down' and 'Down' or 'Across') .. '.')
        else
            chat('Bar layout now: ' .. (settings.bar.layout == 'down' and 'Down' or 'Across') .. '. //ls layout across  or  //ls layout down  (or right-click the bar)')
        end
    elseif cmd == 'theme' or cmd == 'themes' then
        local v = (arg or ''):lower()
        if v == 'next' or v == 'prev' then
            local at = 1
            for i, n in ipairs(theme_names) do if n == settings.bar.theme then at = i end end
            v = theme_names[(at - 1 + (v == 'next' and 1 or -1)) % #theme_names + 1]
        end
        if themes[v] then
            settings.bar.theme = v; settings:save(); B.dirty = true
            chat('Theme: ' .. v .. '.')
        else
            chat('Themes: ' .. table.concat(theme_names, ', ') .. '   (now: ' .. settings.bar.theme .. ')')
        end
    elseif cmd == 'floors' then
        local key, n = (arg or ''):lower(), tonumber(arg2)
        if MAX_FLOORS[key] and n then
            settings.floors[key] = math.max(1, math.min(MAX_FLOORS[key], math.floor(n)))
            settings:save(); B.dirty = true
            chat(('%s: %d cards.'):format(key, settings.floors[key]))
        else
            local t = {}
            for _, k in ipairs({'north', 'west', 'east', 'central', 'nw', 'sw', 'ne', 'se'}) do t[#t + 1] = k .. ' ' .. floors(k) end
            chat('Cards per part: ' .. table.concat(t, ', ') .. '.  //ls floors <part> <n>')
        end
    elseif cmd == 'show' or cmd == 'hide' then
        -- only this window: show (or hide) the bar, the ??? card and alerts, whoever is //ls main
        local a = (arg or ''):lower()
        if a == 'auto' or a == 'main' then settings.here = '' else settings.here = cmd end
        settings:save(); B.sig = ''; B.dirty = true
        if settings.here == '' then chat('This window follows //ls main again.')
        elseif cmd == 'show' then chat('Showing here, whoever is //ls main. //ls hide to hide it, //ls show auto to follow //ls main again.')
        else chat('Hidden here (still reporting to the others). //ls show to bring it back.') end
    elseif cmd == 'main' then
        settings.here = ''                                   -- the main window shows, and follows //ls main from now on
        local a = (arg or ''):lower()
        if a == 'all' or a == 'off' then settings.main = ''
        elseif a ~= '' then settings.main = arg:sub(1, 1):upper() .. arg:sub(2):lower()
        else settings.main = my_name() or '' end
        settings:save(); B.dirty = true
        windower.send_ipc_message('ls|main|' .. settings.main)
        if settings.main == '' then chat('Every window shows the bar, the ??? card and alerts again.')
        else chat(('Only %s shows the bar, the ??? card and alerts; the other windows keep reporting in the background. //ls main all to undo.'):format(settings.main)) end
    elseif cmd == 'code' or cmd == 'codes' then
        if (arg or ''):lower() == 'reset' then
            settings.code = {temenos = 0, apollyon = 0}; settings:save(); send_codes()
            chat('This character\'s Code marks cleared.')
        else
            local c = my_codes()
            chat(('This character: Temenos Code %s, Apollyon Code %s (this week).'):format(
                c.Temenos and 'yes' or 'no', c.Apollyon and 'yes' or 'no'))
            local line = QB.code_line()
            if line then chat(line) end
        end
    elseif cmd == 'progress' then
        settings.bar.progress = not settings.bar.progress; settings:save(); B.dirty = true
        chat('Progress bars ' .. (settings.bar.progress and 'on' or 'off') .. '.')
    elseif cmd == 'record' then
        if B.rec then
            B.rec.f:close(); B.rec = nil
            chat('Recorder off. Send me data/record_' .. (my_name() or ''):lower() .. '.txt (in the LimbusScout folder).')
        else
            local me = my_name() or 'unknown'
            local path = windower.addon_path .. 'data/record_' .. me:lower() .. '.txt'
            local f = io.open(path, 'a')
            if not f then return chat('Could not open ' .. path) end
            B.rec = {f = f, lines = 0, seen = {}, t0 = os.clock()}
            f:write(('==== %s, zone %s, %s\n'):format(me, tostring(my_zone()), os.date('%Y-%m-%d %H:%M:%S')))
            chat('Recorder on: fight until the data bar fills once (you get the card), then //ls record again.')
        end
    elseif cmd == 'pos' or cmd == 'where' then
        -- where you stand (for lining up the map): shown in chat and kept in data/pos.txt
        local me = windower.ffxi.get_mob_by_target('me')
        local info = windower.ffxi.get_info()
        if me then
            local line = ('%s  zone %s  x %.1f  y %.1f  z %.1f  floor %s  map %s'):format(os.date('%H:%M:%S'),
                tostring(info and info.zone), me.x, me.y, me.z, tostring(B.floor_name or ''), tostring(MAP and MAP.where and MAP.where() or '-'))
            chat(line)
            local f = io.open(windower.addon_path .. 'data/pos.txt', 'a')
            if f then f:write((windower.ffxi.get_player() or {}).name or '?', '  ', line, '\n'); f:close() end
        end
    elseif cmd == 'post' then
        -- write this visit's ??? as a post for the FFXIAH thread: copied, and the thread opened
        local q = SEEN.last
        if not q or not q.zone then return chat("I haven't seen a ??? yet this visit - it can only be posted once the game has shown it to you.") end
        local k = q.key or ''
        local fl
        if q.zone == 'Apollyon' then
            local w, n = k:match('^A([NS][EW])(%d)$')
            fl = w and (w .. n) or (k:match('^AENT') and 'Entrance') or '?'
        else
            local parts = {TN = 'North', TW = 'West', TE = 'East', TC = 'Central'}
            local p2, n = k:match('^(T[NWEC])(%d)$')
            fl = p2 and (parts[p2] .. ' #' .. n) or (k == 'TCB1' and 'Central B1') or (k == 'TENT' and 'Entrance') or '?'
        end
        local where = MAP.describe and MAP.describe(k, q.x, q.y)
        local loc = (where and (where:sub(1, 1):upper() .. where:sub(2)) or 'Here') .. (' (x %d, y %d)'):format(math.floor(q.x + 0.5), math.floor(q.y + 0.5))
        local off = os.time() - os.time(os.date('!*t'))
        local tz = ('UTC%s%d'):format(off >= 0 and '+' or '-', math.floor(math.abs(off) / 3600 + 0.5))
        local text = ('Server: %s\nFloor: %s\nLocation: %s\nTime: %s %s'):format(
            my_server() or '?', fl, loc, os.date('%Y-%m-%d %H:%M', q.t), tz)
        windower.copy_to_clipboard(text)
        for line in text:gmatch('[^\n]+') do chat('  ' .. line) end
        local url = REP.url(q.zone)
        if url and windower.open_url then pcall(windower.open_url, url) end
        chat('Copied. ' .. (url and 'The thread is opening in your browser - log in, paste it into a reply and post it.' or 'Paste it into the thread on FFXIAH.'))
    elseif cmd == 'reports' or cmd == 'report' then
        local a = (arg or ''):lower()
        if a == 'off' or a == 'on' then
            settings.reports = (a == 'on'); settings:save()
            return chat('FFXIAH ??? reports under the bar ' .. a .. '.')
        end
        local zone = ZONE_SET[my_zone()] or (a == 'temenos' and 'Temenos') or (a == 'apollyon' and 'Apollyon')
        if not zone then return chat('In Temenos or Apollyon (or //ls reports temenos / apollyon).') end
        chat('Reading the ' .. zone .. ' ??? thread on FFXIAH...')
        local c = fetch_reports(zone, true)
        if c and c.err then return chat('FFXIAH: ' .. c.err) end
        local list = REP.for_server(zone, my_server(), 7)
        if #list == 0 then return chat(('No %s ??? reports for %s in the last week.'):format(zone, my_server() or 'your server')) end
        chat(('%s ??? reports for %s (newest first):'):format(zone, my_server()))
        for i = 1, math.min(6, #list) do chat('  ' .. report_text(zone, list[i])) end
    elseif cmd == 'tline' or cmd == 'targetline' then
        settings.targetline = settings.targetline == false
        settings:save()
        if settings.targetline == false and SEEN.line_id then SEEN.line_id = nil; LINE.set(nil) end
        if LINE.available() then chat('In-game line to a close ??? ' .. (settings.targetline and 'on.' or 'off.'))
        else chat('The in-game line can\'t be drawn: ' .. tostring(LINE.error())) end
    elseif cmd == 'cap' then
        -- your Units caps, as Currencies 2 shows them; from then on each chest adds 3,000
        settings.cap = settings.cap or {temenos = 0, apollyon = 0}
        local t = tonumber(((arg or ''):gsub(',', '')))
        local a = tonumber(((arg2 or ''):gsub(',', '')))
        if t then settings.cap.temenos = t end
        if a then settings.cap.apollyon = a end
        if t or a then settings:save(); B.dirty = true end
        local function show(v) v = tonumber(v) or 0; return v > 0 and commas(v) or 'not set' end
        chat(('Units caps here: Temenos %s, Apollyon %s. //ls cap <temenos> <apollyon> to set them (each chest adds 3,000).')
            :format(show(settings.cap.temenos), show(settings.cap.apollyon)))
    elseif cmd == 'bonus' or cmd == '5k' then
        local set_name = ZONE_SET[my_zone()] or 'Temenos'
        local a, b = (arg or ''):lower(), (arg2 or ''):lower()
        if a == 'reset' then set_misses(set_name, {}); return chat('5k chest record cleared for ' .. set_name .. '.') end
        local part
        for _, p in ipairs(parts_of(set_name)) do if p == a or PART_LETTER[p]:lower() == a then part = p end end
        if part and (b == '3' or b == '3000') then local m = my_misses(set_name); m[part] = true; set_misses(set_name, m)
        elseif part and (b == '5' or b == '5000') then set_misses(set_name, {}) end
        local txt = BONUS.text(my_name(), set_name, true)
        chat(('%s 5k chest: %s. (//ls bonus <part> 3|5 to note a chest, //ls bonus reset)'):format(set_name, txt or 'not known yet (any of them)'))
    elseif cmd == 'minimap' then
        settings.bar.minimap = not settings.bar.minimap; settings:save(); B.dirty = true
        chat('Mini map in the full grid ' .. (settings.bar.minimap and 'on' or 'off') .. '.')
    elseif cmd == 'monsters' then
        settings.bar.monsters = not settings.bar.monsters; settings:save(); B.dirty = true
        chat('Corner monsters ' .. (settings.bar.monsters and 'on' or 'off') .. '.')
    elseif cmd == 'demo' then
        local a = (arg or ''):lower()
        if a == 'open' then B.chest_open_t = os.clock(); B.dirty = true; return end
        if a == 'full' or a == 'code' then B.demo = (B.demo ~= a) and a or false
        else B.demo = not B.demo end
        B.sig = ''; B.dirty = true
        if B.demo then test_until = os.clock() + 15 end
        chat(B.demo and 'Demo on: made-up characters and cards, shown anywhere (Temenos unless you are in Apollyon). //ls demo again to stop.' or 'Demo off.')
    elseif cmd == 'map' then
        local a = (arg or ''):lower()
        if a == 'demo' then MAP.toggle(true)
        elseif a == 'here' or a == 'set' then MAP.set_mode()
        elseif a == 'center' or a == 'centre' then MAP.center()
        elseif a == 'reset' then MAP.forget((arg2 or ''):lower() == 'all'); chat('Map line-up cleared.')
        elseif a == 'size' and tonumber(arg2) then settings.map.size = math.max(160, math.min(800, tonumber(arg2))); settings:save(); MAP.layout()
        else MAP.toggle(false) end
    elseif cmd == 'test' then
        test_until = os.clock() + 10
        chat('Showing a test box for 10 seconds - drag it where you want it.')
    else
        chat(('%s | auto-target %s at %dy | %s%s'):format(
            settings.enabled and 'On' or 'Off', settings.auto_target and 'on' or 'off',
            settings.target_range, in_limbus() and 'in Limbus' or 'not in Limbus',
            gauge_mob and (' | ??? monster: ' .. gauge_mob.name) or ''))
        chat('Commands: on/off, go, stop, target, auto, range <y>, box, test, scan, debug, bar [size <n>|reset], theme, floors, monsters, progress, record, map [demo|center|reset], disengage, main, show, hide, bonus, code, demo')
    end
end)

-- (1.24.1) matter is counted again only after an item comes or goes, or you zone
windower.register_event('add item', function() B.matter_dirty = true end)
windower.register_event('remove item', function() B.matter_dirty = true end)
windower.register_event('zone change', function() B.matter_dirty = true end)
windower.register_event('login', function() B.matter_dirty = true end)

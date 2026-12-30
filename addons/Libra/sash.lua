--[[
    sash - when Orpheus's Sash matters, for the rings (ground.lua). Part of Libra.
      * works(spell): does the sash do anything for that spell? Only elemental damage: no physical blue magic, nothing that deals no damage
        or always the same (1000 Needles), no Dia, no Drain ...
      * picked(now, picking): the spell you're choosing a target for, from the magic menu or a macro with <stnpc>
      * in_gear(name, job): does your GearSwap file for this job have the sash anywhere (files it includes count too)? The files are only
        read as words, never run
    Which spell the menu's cursor is on comes from _LibraMenu.dll (src/LibraMenu.cpp), the same small reader TimersPlus has. It reads a fixed
    place in the game: after a game update it isn't trusted until //libra ring sash ok (gamebuild.lua).
]]
local M = {}
local HERE = windower.addon_path
local res = require('resources')
local NIN = {Katon = true, Hyoton = true, Huton = true, Doton = true, Raiton = true, Suiton = true}
local DOTS = {Burn = true, Frost = true, Choke = true, Rasp = true, Shock = true, Drown = true}
-- blue magic with an element that the sash does nothing for: no damage, always the same damage (1000 Needles), and the breaths, whose damage comes
-- from your HP (BG Wiki has them apart from the magical ones; //libra ring sash <spell> puts one in or out)
local BLUE_NOT = {}
for id in ([[513 521 533 535 536 537 548 555 561 563 565 572 573 575 576 579 582 584 588 591 592 595 598 604 605 606 608 610 612 616 621 629 633 634 645 647 650 655 658 659 660 661 662 664 668 671 672 674 678 679 681 684 685 686 690 694 695 696 698 700 710 711 737 738 741 745 746 750 751]]):gmatch('%d+') do BLUE_NOT[tonumber(id)] = true end
function M.works(sp, own)                                -- own: your say about some, id -> true or false
    if not sp then return false end
    if own and own[tostring(sp.id)] ~= nil then return own[tostring(sp.id)] end
    if (sp.element or 15) > 7 then return false end      -- (no element: physical blue magic, Meteor)
    local en = sp.en or ''
    if sp.skill == 36 then return not DOTS[en] end
    if sp.skill == 32 then return en:find('^Holy') ~= nil or en:find('^Banish') ~= nil end
    if sp.skill == 37 then return en == 'Kaustra' or en == 'Death' end
    if sp.skill == 43 then return not BLUE_NOT[sp.id] end
    if sp.skill == 39 then return NIN[en:match('^%a+') or ''] or false end
    return false
end
---- the spell you're picking a target for
local MENU, build
do
    package.cpath = package.cpath .. ';' .. HERE .. 'libs/?.dll'
    local ok, m = pcall(require, '_LibraMenu')
    MENU = ok and type(m) == 'table' and m.spell and m or nil
    local f = loadfile(HERE .. 'gamebuild.lua')
    local ok2, b = pcall(f or function() end)
    build = ok2 and type(b) == 'table' and b or nil
end
local function build_file() local p = windower.ffxi.get_player(); return p and p.name and p.name:match('^%a+$') and HERE .. 'data/gamebuild_' .. p.name .. '.txt' or nil end
local trusted, trusted_t = nil, nil
local function trust(now)
    if not MENU or not build then return MENU ~= nil end
    if trusted == nil or trusted == false and now - trusted_t > 30 then
        local at = build_file()
        if not at then return false end
        trusted, trusted_t = build.check(MENU.read, at) ~= false, now
    end
    return trusted
end
function M.ok() local at = build_file(); if MENU and build and at and build.accept(MENU.read, at) then trusted = true end return trusted end
local typed, magic_t, other_t, cursor = {}, -9, -9, nil
local pick = {on = false}
windower.register_event('outgoing text', function(_, text)
    local cmd, rest = tostring(text or ''):match('^%s*/(%a+)%s*(.*)$')
    if not cmd or not rest:lower():find('<st', 1, true) then return end
    local name = (rest:match('^"([^"]+)"') or rest:match('^(.-)%s*<') or ''):lower()
    cmd = cmd:lower()
    typed = {t = os.clock(), spell = false}
    if cmd ~= 'ma' and cmd ~= 'magic' and cmd ~= 'ninjutsu' and cmd ~= 'nin' then return end
    for _, sp in pairs(res.spells) do if type(sp) == 'table' and (sp.en or ''):lower() == name then typed.spell = sp; return end end
end)
-- each frame. picking: is somebody being picked just now? -> the spell; false: something that isn't a spell; nil: not known which
function M.picked(now, picking)
    if MENU then
        local ok, name = pcall(MENU.name)
        name = ok and name or ''
        if name:find('mag', 1, true) or name:find('mgc', 1, true) then magic_t = now elseif name:find('abil', 1, true) or name:find('inven', 1, true) then other_t = now end
        cursor = trust(now) and MENU.spell() or nil
    end
    if not picking then
        if pick.on and now - pick.seen > 0.15 then pick.on = false end
        return nil
    end
    if not pick.on then
        pick = {on = true}
        if typed.t and now - typed.t < 1.5 then pick.spell, pick.from = typed.spell, 'a macro or a command'
        elseif MENU and trusted then
            if now - other_t < 1.5 and other_t > magic_t then pick.spell, pick.from = false, 'another menu'
            elseif now - magic_t < 1.5 then pick.spell, pick.from = cursor and res.spells[cursor] or false, 'the magic menu'
            else pick.spell, pick.from = false, 'not a spell' end
        else pick.spell, pick.from = nil, MENU and 'the menu isn\'t read since the game update: //libra ring sash ok' or 'the menu can\'t be read' end
        M.last = pick
    end
    pick.seen = now
    return pick.spell
end
---- your GearSwap file
local JOB_LONG
local function dirs(name)
    local gs = windower.windower_path .. 'addons/GearSwap/'
    local app = (os.getenv('APPDATA') or '') .. '/Windower/GearSwap/'
    return {gs .. 'libs-dev/', gs .. 'libs/', gs .. 'data/' .. name .. '/', gs .. 'data/common/', gs .. 'data/', app .. name .. '/', app .. 'common/', app}
end
local function find(name, files)                         -- in GearSwap's own order
    for _, d in ipairs(dirs(name)) do for _, f in ipairs(files) do if windower.file_exists(d .. f) then return d .. f, f end end end
end
local function words_of(path)                            -- without its comments
    local f = io.open(path, 'r')
    if not f then return '' end
    local s = f:read(600000) or ''
    f:close()
    return (s:gsub('%-%-%[%[.-%]%]', ' '):gsub('%-%-[^\n]*', ' '))
end
local function has_sash(name, path, seen, deep)
    if seen[path] or deep > 4 then return false end
    seen[path] = true
    local s = words_of(path)
    if s:lower():find('orpheus..?s sash') then return true end
    for f in s:gmatch('include%s*%(?%s*[\'"]([^\'"\n]+)[\'"]') do
        if not f:lower():find('%.lua$') then f = f .. '.lua' end
        local p = find(name, {f})
        if p and has_sash(name, p, seen, deep + 1) then return true end
    end
    return false
end
local known = {}
function M.in_gear(name, job, now)                       -- true, false, or nil: no GearSwap file for it
    if not name or not name:match('^%a+$') or not job then return nil end
    local k = name .. job
    local q = known[k]
    if q and now - q.t < 60 and now >= q.t then return q.has, q.file end
    if not JOB_LONG then JOB_LONG = {}; for _, j in pairs(res.jobs) do if type(j) == 'table' and j.ens then JOB_LONG[j.ens] = j.en end end end
    local long = JOB_LONG[job] or job
    local ok, path, file = pcall(find, name, {name .. '_' .. job .. '.lua', name .. '-' .. job .. '.lua', name .. '_' .. long .. '.lua', name .. '-' .. long .. '.lua', name .. '.lua', job .. '.lua', long .. '.lua', 'default.lua'})
    q = {t = now}
    if ok and path then
        local ok2, has = pcall(has_sash, name, path, {}, 0)
        if ok2 then q.has, q.file = has, file end
    end
    known[k] = q
    return q.has, q.file
end
return M

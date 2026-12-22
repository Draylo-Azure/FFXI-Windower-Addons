--[[
charsettings - one settings file per character (data/<character>.xml), so several game windows
never write over each other's settings. Draylo.

The old shared data/settings.xml is read once, the first time a character has no file of its own,
and is never written again.

    local own = require('charsettings')
    local settings = own.start(defaults, function(s) settings... end)

start returns this character's settings, or the defaults while nobody is logged in. The function
is called with the new settings each time a character's file is loaded after that (login, or
another character on the same window).
]]

local config = require('config')
local DATA = windower.addon_path .. 'data/'
local OLD = 'data/settings.xml'

local own = {}
local defaults, on_change
local owner, current                -- the character whose settings these are, and the settings
local waiting = 0                   -- raised to cancel an older wait

-- an ordinary table with the same values (config.load can't take loaded settings as defaults)
local function plain(t)
    local r = {}
    for k, v in pairs(t) do
        if type(v) == 'table' then r[k] = plain(v) elseif type(v) ~= 'function' then r[k] = v end
    end
    return r
end

-- the old shared file is there and complete (not caught half written by another window)
local function old_file_ready()
    for _ = 1, 20 do
        local f = io.open(DATA .. 'settings.xml', 'r')
        if not f then return false end
        local text = f:read('*a'); f:close()
        if text and text:find('</settings>', 1, true) then return true end
        local t = os.clock() + 0.02
        while os.clock() < t do end
    end
    return false
end

local function load_for(name)
    local rel = 'data/' .. name:lower() .. '.xml'
    local first = plain(defaults)
    if not windower.file_exists(windower.addon_path .. rel) and old_file_ready() then
        first = plain(config.load(OLD, first))
    end
    owner, current = name, config.load(rel, first)
    return current
end

-- the character playing now; nil while the game isn't ready to say
local function playing(name)
    local info, p = windower.ffxi.get_info(), windower.ffxi.get_player()
    if info and info.logged_in and p and p.name and (not name or p.name == name) then return p.name end
end

-- the player can lag behind the login by a moment, so wait for it
local function wait_for(name)
    waiting = waiting + 1
    local mine, tries = waiting, 0
    local function look()
        if mine ~= waiting then return end
        local who = playing(name)
        if who then
            if who ~= owner then on_change(load_for(who)) end
            return
        end
        tries = tries + 1
        if tries < 240 then coroutine.schedule(look, 0.5) end
    end
    look()
end

function own.start(defs, fn)
    defaults, on_change = defs, fn or function() end
    local who = playing()
    if who then return load_for(who) end
    if windower.ffxi.get_info().logged_in then coroutine.schedule(wait_for, 0.5) end
    current = plain(defaults)
    return current
end

-- Saves to the character's own file. Nothing is written while nobody's settings are loaded.
function own.save()
    if owner then config.save(current, 'all') end
end

-- Call this at logout, after the last save.
function own.release()
    owner = nil
    waiting = waiting + 1
end

function own.ready() return owner ~= nil end

windower.register_event('login', function(name) if defaults then wait_for(name) end end)

return own

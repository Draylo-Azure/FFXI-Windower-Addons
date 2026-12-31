--[[ xiris.lua: Libra's effects on the body itself (stone, ice, melting away, dozing off ...) with the XIris renderer. Part of Libra.
     XIris draws everybody itself, so those effects had nothing to work on. libs/_LibraBody1.dll (source: src/LibraBody.cpp) has the game draw the one that needs it, for as long as
     it does; XIris goes on drawing everybody else. Without XIris nothing here does anything. ]]
local I, X, HERE = ...
local M = {}
local dll, said, looked, is = nil, false, -99, nil
local function S() local st = I.st and I.st(); return st and type(st.over) == 'table' and type(st.over.shields) == 'table' and st.over.shields or nil end
local function on() local s = S(); return not (s and s.xiris == false) end
local function load()
    if dll ~= nil then return dll end
    if not (package.cpath:find(HERE .. 'libs/?.dll', 1, true)) then package.cpath = package.cpath .. ';' .. HERE .. 'libs/?.dll' end
    local ok, m = pcall(require, '_LibraBody1')
    dll = ok and type(m) == 'table' and m.give and m or false
    return dll
end
-- how it is: 'none' (no XIris), 'ready', 'free' (XIris leaves bodies to the game already), or why it can't. Asked again every 5 seconds at most
function M.state()
    if not load() then return 'libs/_LibraBody1.dll could not be loaded' end
    local now = os.clock()
    if not is or now - looked > 5 or now < looked then is, looked = dll.state(), now end
    return is
end
function M.here() return dll ~= false and M.state() ~= 'none' and dll ~= false end      -- (XIris is running)
-- this one's body is being changed: the game's to draw for the next moment
function M.give(index)
    if dll == false or not index or not on() or M.state() ~= 'ready' then return false end
    return dll.give(index) == 'yes'
end
function M.tick() if dll then dll.tick() end end
function M.stop() if dll then dll.stop(); is = nil end end
function M.command(args, msg, save)
    local a = (args[1] or ''):lower()
    if a == 'on' or a == 'off' then
        local st = I.st and I.st(); if not st then return msg('Log in first.') end
        if type(st.over) ~= 'table' then st.over = {} end
        if type(st.over.shields) ~= 'table' then st.over.shields = {} end
        st.over.shields.xiris = a == 'on'
        if a == 'off' then M.stop() end
        save()
    elseif a ~= '' then return msg('//libra xiris on, or //libra xiris off') end
    is = nil
    local s = M.state()
    msg('Body effects with XIris: ' .. (on() and 'on' or 'off') .. '. ' .. (s == 'none' and 'XIris isn\'t running, so Libra works as always.' or s == 'ready' and 'XIris is running and this works with it. Drawn by the game so far: ' .. (dll.info():match('(%d+) drawn') or 0) .. '.'
        or s == 'free' and 'XIris leaves bodies to the game already, so nothing is needed.' or 'It can\'t be used: ' .. s .. '.'))
end
return M

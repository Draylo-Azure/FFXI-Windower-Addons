--[[
    buffhide.lua (BuffBar 1.14.0): keeps the game's own status icons and their times off the screen while BuffBar shows yours.

    libs/_BuffHide1.dll does it (source in src/BuffHide.cpp): the game draws every window by one function, and the one with
    the status icons is left out of the drawing. What's in it goes on being worked out as before, so the buff menu, cancelling
    buffs and everything else stay as they are. No see-through icon file is needed for it any more.
    It's told "still wanted" twice a second. When BuffBar is unloaded or stops, the game's icons come back by themselves.
    If the game's code isn't what's expected (after an update, say) nothing is touched, and the HideStatus pack still works.
]]
local M = {state = 'off'}
local dll, tried, last = nil, false, -9

local function load()
    if tried then return dll end
    tried = true
    if not package.cpath:find(windower.addon_path .. 'libs/?.dll', 1, true) then package.cpath = package.cpath .. ';' .. windower.addon_path .. 'libs/?.dll' end
    local ok, d = pcall(require, '_BuffHide1')
    if ok and type(d) == 'table' and d.want then
        dll = d
        if newproxy then                                 -- (the addon is gone, however that happened: so is this)
            M.keep = newproxy(true)
            getmetatable(M.keep).__gc = function() pcall(d.stop) end
        end
    else M.why = 'libs/_BuffHide1.dll can\'t be loaded' end
    return dll
end
-- wanted: are they to be hidden? -> 'off', 'yes', or why it can't be done
function M.now(wanted)
    last = os.clock()
    if not wanted then if dll then dll.stop() end M.state = 'off'; return M.state end
    if not load() then M.state = M.why; return M.state end
    M.state = tostring(dll.want(1))
    return M.state
end
function M.tick(wanted) local now = os.clock(); if now - last >= 0.5 or now < last then M.now(wanted) end end
function M.stop() if dll then dll.stop() end M.state = 'off' end
return M

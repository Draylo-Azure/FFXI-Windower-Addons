--[[
    ontop - keeps clicks on the addon window you're using, for Windower 4.
    Copyright (c) 2026, Draylo. Free to copy into any addon, with this notice.

    Windower hands every click to every addon in turn, so with two addons' windows or panels over each other,
    both react. Addons that use this file settle it between them:
      * while the mouse is on an addon's open window, that addon leaves a one-line note in the PC's temp folder
        (one note per character, so several game windows never mix): whose window, where, and since when it has
        had the focus. The other addons leave the mouse alone there.
      * the window you clicked or opened last has the focus and wins where two windows overlap.
      * a focused window gets its clicks even when an addon that doesn't use this file claimed them first.

    Use:  windower.register_event('mouse', require('ontop').wrap(handler, {
              windows = function() return {{x =, y =, w =, h =}, ...} end,   -- open windows and menus (nil: none)
              panel = function(x, y) return true end,                       -- on an always-there panel of yours?
              busy = function() return dragging end,                        -- in the middle of a click or drag
              raise = function() end}))                                     -- optional: draw your window again, on top
]]
local M = {}
local NAME = _addon and _addon.name or 'addon'
local S = {on = false, focus = false, at = 0, n = 0, read = -1, away = false}
local o = nil                                    -- the addon's functions, from wrap()

local function who()
    if not S.me then
        local p = windower.ffxi.get_player()
        S.me = p and p.name or nil
    end
    return S.me
end
windower.register_event('login', function(name) S.me = name end)
windower.register_event('logout', function() M.release(); S.me = nil end)

local function file()
    local dir = os.getenv and (os.getenv('TEMP') or os.getenv('TMP'))
    return dir and who() and (dir .. '/windower_ontop_' .. S.me .. '.txt') or nil
end
local function read()
    local p = file()
    local f = p and io.open(p, 'r')
    local l = f and f:read('*l')
    if f then f:close() end
    local name, x1, y1, x2, y2, t, focus, at = (l or ''):match('^(%S+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+) (%d+) (%d) ([%d%.]+)')
    if not name or os.time() - tonumber(t) > 3 then return nil end       -- nobody, or left behind by a crash
    return {name = name, x1 = tonumber(x1), y1 = tonumber(y1), x2 = tonumber(x2), y2 = tonumber(y2),
        focus = focus == '1', at = tonumber(at)}
end
-- another addon's note covering x, y (a mouse move looks at most 5 times a second, a click always)
local function other(x, y, now)
    local c = os.clock()
    if now or c - S.read > 0.2 then
        S.read = c
        local n = read()
        S.note = n and n.name ~= NAME and n or nil
    end
    local n = S.note
    return n and x >= n.x1 and x < n.x2 and y >= n.y1 and y < n.y2 and n or nil
end
local function windows()
    local ok, r = pcall(o.windows)
    return ok and r and #r > 0 and r or nil
end
local function inside(r, x, y)
    for _, b in ipairs(r or {}) do
        if x >= b.x and x < b.x + b.w and y >= b.y and y < b.y + b.h then return b end
    end
    return nil
end
local function claim(r)
    local p = file()
    local f = p and io.open(p, 'w')
    if not f then return end
    f:write(('%s %d %d %d %d %d %d %.3f'):format(NAME, r.x, r.y, r.x + r.w, r.y + r.h, os.time(), S.focus and 1 or 0, S.at))
    f:close()
    S.on, S.t, S.rect = true, os.clock(), r
end
function M.release()
    if not S.on then return end
    S.on, S.rect = false, nil
    local n = read()
    if n and n.name == NAME then                 -- only our own note: the mouse may be on someone else's window by now
        local f = io.open(file(), 'w')
        if f then f:close() end
    end
end
function M.focused() return S.focus end
function M.focus()                               -- this window just came to the front
    S.focus, S.at = true, os.clock()
end

-- who gets the mouse at x, y: true = leave it to the other addon
local function yields(over, n)
    if not n then return false end
    if not over then return true end             -- our panel, their window
    return not (S.focus and (not n.focus or S.at >= n.at))
end
local function settle(x, y, now)                 -- shared by the mouse and the once-a-second check
    local r = windows()
    local n_open = r and #r or 0                 -- a window or menu just opened: it's the newest, so it has the focus
    if n_open > (S.n or 0) then M.focus() elseif not r then S.focus = false end
    S.n = n_open
    local over = inside(r, x, y)
    local n = nil
    if over or (o.panel and o.panel(x, y)) then n = other(x, y, now) end
    local lose = yields(over, n)
    if over and not lose then
        local q = S.rect
        if not S.on or now or q.x ~= over.x or q.y ~= over.y or q.w ~= over.w or q.h ~= over.h then claim(over) end
    else M.release() end
    return over, lose
end

function M.wrap(handler, opts)
    o = opts
    return function(t, x, y, delta, blocked, ...)
        if x and x >= 0 then S.x, S.y = x, y end
        if o.busy and o.busy() then return handler(t, x, y, delta, false, ...) end
        local click = t == 1 or t == 4
        local over, lose = settle(x, y, t ~= 0 and t ~= 2)
        if lose then
            if click then S.focus = false end
            if t == 0 and not S.away then        -- let go of whatever was lit up under the mouse
                S.away = true
                handler(0, -9999, -9999, 0, false, ...)
            end
            return
        end
        S.away = false
        if click then
            if not over then S.focus = false
            elseif not S.focus and not blocked then
                M.focus(); claim(over)
                if o.raise then pcall(o.raise) end
            end
        end
        return handler(t, x, y, delta, blocked and not (over and S.focus), ...)
    end
end

local last = 0
windower.register_event('prerender', function()  -- keeps the note fresh, and notices windows opening or closing
    local now = os.clock()
    if not o or not S.x or now - last < 1 then return end
    last = now
    if S.on or windows() then settle(S.x, S.y, true) else S.n, S.focus = 0, false end
end)
windower.register_event('unload', function() M.release() end)

return M

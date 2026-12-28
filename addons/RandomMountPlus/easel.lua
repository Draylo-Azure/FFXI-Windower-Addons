--[[
    easel - draws an addon's texts and pictures on the graphics card, instead of Windower drawing them one by one. Windower 4.
    Copyright (c) 2026, Draylo. The hook in the game's frame comes from jintawk's nui (BSD 3-Clause, github.com/jintawk/nui).

    An addon loads this first (pcall(require, 'easel')), and so do libs/texts.lua and libs/images.lua where they have that line. An
    addon can bring it along: this file beside its own, the engine in its libs folder. It's then on for that addon, nothing else is
    needed, and however many addons bring it, one engine does the drawing. Otherwise it's in addons/libs: for an addon on the list (libs/easel/addons.txt). It puts its own functions
    in windower.text and windower.prim: the same names, the same sizes and places, so the addon itself doesn't change. For every
    other addon it does nothing. If the engine can't start, the addon is drawn by Windower, as always.

    With it, an addon's window lies over the others when it's the one you clicked or opened last: ontop.lua says when that is.
    //easel (the addon of that name) turns it on and off, for one addon or for all of them.
]]
local M = {on = false}
local ORDER = 0                                  -- where this addon's window lies among the others
local function place(v)
    ORDER = v
    M.E.order(M.id, M.under and v + 0.5 or v)
    if M.front_id then M.E.order(M.front_id, M.under and v or v + 0.5) end      -- (its pop-ups: just over it, under the next window)
end
local DLL = 'v11-easel'                          -- (a new version gets a new name: the game holds on to the old file)
local LIBS = (windower.windower_path or windower.addon_path .. '../../') .. 'addons/libs/'
local name = (windower.addon_path:gsub('\\', '/'):match('([^/]+)/*$') or ''):lower()

local OWN = windower.addon_path .. 'libs/'
local function there(p) local f = io.open(p, 'rb'); if f then f:close() end return f ~= nil end
M.own = there(OWN .. DLL .. '.dll')              -- the addon brings the engine along
local OFF = OWN .. 'easel_off.txt'               -- (there when it was turned off for this addon)

local function listed()                          -- one addon to a line; "off" behind it turns it off, "* off" all of them. Only read as words
    local yes, all = M.own and not there(OFF), true
    local f = io.open(LIBS .. 'easel/addons.txt', 'r')
    if not f then return yes end
    for l in f:lines() do
        local n, w = l:lower():match('^%s*([^%s#]+)%s*(%a*)')
        if n == '*' then all = w ~= 'off' elseif n == name then yes = w ~= 'off' end
    end
    f:close()
    return yes and all
end
local function say(s) windower.add_to_chat(207, '[Easel] ' .. s) end

function M.start()
    if M.on or not listed() then return end
    package.cpath = package.cpath .. ';' .. LIBS .. 'easel/?.dll;' .. OWN .. '?.dll'
    local ok, E = pcall(require, DLL)
    if not ok or type(E) ~= 'table' or not E.open then M.why = tostring(E):match('^[^\r\n]*'); return end
    M.E = E
    local ws = windower.get_windower_settings() or {}
    local going, why, again = E.start(ws.ui_x_res or 0, ws.ui_y_res or 0)
    if not going and not again then M.why = why; if tostring(why):find('twice') then say((_addon and _addon.name or name) .. ' is drawn by Windower: ' .. why) end return end
    local id, text, prim = E.open(name)
    for n, f in pairs(text) do windower.text[n] = f end
    for n, f in pairs(prim) do windower.prim[n] = f end
    M.on, M.id = true, id
    -- the addon is gone: so are its texts and pictures
    if newproxy then
        local p = newproxy(true)
        getmetatable(p).__gc = function() E.close(id); if M.front_id then E.close(M.front_id) end end
        M.keep = p
    end
    windower.register_event('unload', function() M.closed = true; E.close(id); if M.front_id then E.close(M.front_id) end end)

    -- which window lies on top: ontop.lua knows which one was opened or clicked last
    local windows
    local function patch(o)
        if M.ontop or type(o) ~= 'table' or not o.wrap then return end
        M.ontop = o
        local wrap, focus = o.wrap, o.focus
        o.wrap = function(h, opts) windows = opts and opts.windows; return wrap(h, opts) end
        o.focus = function(...) M.up = true; if not M.above then place(os.clock() * 1000) end return focus(...) end
        local last_raise, below = o.last_raise, o.below      -- (Libra's bar: asked to stay above every window, or not any more)
        if last_raise and below then
            o.last_raise = function(...) if not M.above then M.above = true; place(1e12) end return last_raise(...) end
            o.below = function(...) M.above = nil; place(0); return below(...) end
        end
    end
    if package.loaded.ontop then patch(package.loaded.ontop) end
    local req = require
    function require(n, ...) local r = req(n, ...); if n == 'ontop' then patch(r) elseif M.saw then M.saw(n, r) end return r end

    local last, seen, idle, begun, look, shown = 0, 0, 0, os.clock(), 0, 0
    windower.register_event('prerender', function()
        idle = idle + 1
        local now = os.clock()
        if M.closed then return end
        if windows and now - look > 0.1 then     -- a window that just opened is on top at once; when the last one shuts, what stays on
            look = now                           -- the screen goes back under the other addons' windows
            local ok, w = pcall(windows)
            local n = ok and w and #w or 0
            if n > shown then M.up = true; if not M.above then place(now * 1000) end
            elseif n == 0 and M.up then M.up = false; if not M.above then place(0) end end
            shown = n
        end
        if now - last < 0.5 then return end
        last = now
        if not going then                        -- the game's drawing code wasn't ready yet
            going = E.start(ws.ui_x_res or 0, ws.ui_y_res or 0)
            if not going and now - begun < 10 then return end
        end
        local s = windower.get_windower_settings()
        if s and s.ui_x_res then ws = s; E.screen(s.ui_x_res, s.ui_y_res) end
        local drawn = E.drawn()
        if drawn ~= seen then seen, idle = drawn, 0
        elseif idle > 600 and now - begun > 10 then      -- frames go by and nothing is drawn: back to Windower
            M.closed = true
            E.giveup()
            say((_addon and _addon.name or name) .. ' goes back to being drawn by Windower.')
            windower.send_command('lua r ' .. name)
        end
    end)
end
-- A second layer for the addon's own window: a picture hides the words under it there, which it never does within one layer.
-- Each of these is called once, before texts and images are loaded, and gives nothing when Windower does the drawing.
--   layer()        a function: what is made while it runs (texts.new, images.new) lies over the rest from then on
--   layer('under') the same, but what's made while it runs lies under the rest
--   lift()         a function that's given what a pop-up is made of now, in order: lift({a text, an image, ...}, 'which'). These lie
--                  over the rest until they aren't on the list anymore: for windows that use the same pieces again and again
local function second(under)
    if M.front_id then return nil end
    local id, text, prim = M.E.open(name)
    M.front_id, M.under = id, under
    place(ORDER)
    return {text = text, prim = prim}
end
function M.layer(under)
    if not M.on then return end
    if M.in_front then return M.in_front end
    local both = second(under and true or false)
    if not both then return end
    local making = false
    for kind, fs in pairs(both) do
        local W, up = windower[kind], {}         -- (up: the names of what lies on the second layer)
        for n, f in pairs(fs) do
            local low = W[n]
            if n == 'create' then W[n] = function(k, ...) if making then up[k] = true; return f(k, ...) end return low(k, ...) end
            elseif n == 'delete' then W[n] = function(k, ...) if up[k] then up[k] = nil; return f(k, ...) end return low(k, ...) end
            else W[n] = function(k, ...) if up[k] then return f(k, ...) end return low(k, ...) end end
        end
    end
    function M.in_front(f, ...)
        local was = making
        making = true
        local ok, r = pcall(f, ...)
        making = was
        if not ok then error(r, 0) end
        return r
    end
    return M.in_front
end
function M.lift()
    if not M.on then return end
    if M.lifter then return M.lifter end
    local both = second(false)
    if not both then return end
    local last, of = {}, setmetatable({}, {__mode = 'k'})      -- of: which name an object of the libraries has
    local K = {}
    for kind, fs in pairs(both) do
        local W, up, st, low = windower[kind], {}, {}, {}      -- st: what each was last told, to say it again on the other layer
        for n in pairs(fs) do low[n] = W[n] end
        local function tell(to, k)
            local s = st[k]
            for n, q in pairs(s) do if n ~= 'set_visibility' then to[n](k, q[1], q[2], q[3], q[4]) end end
            local v = s.set_visibility
            if v then to.set_visibility(k, v[1]) end
        end
        for n, f in pairs(fs) do
            local g = low[n]
            if n == 'create' then W[n] = function(k)
                if up[k] then up[k] = nil; fs.delete(k) end
                last[kind] = k; st[k] = {}
                return g(k)
            end
            elseif n == 'delete' then W[n] = function(k) if up[k] then up[k] = nil; f(k) end st[k] = nil; return g(k) end
            elseif n:sub(1, 4) == 'get_' then W[n] = function(k) if up[k] then return f(k) end return g(k) end
            else W[n] = function(k, a, b, c, d)
                local s = st[k]
                if s then
                    local q = s[n]
                    if q then q[1], q[2], q[3], q[4] = a, b, c, d else s[n] = {a, b, c, d} end
                end
                if up[k] then return f(k, a, b, c, d) end
                return g(k, a, b, c, d)
            end end
        end
        K[kind] = {
            up = function(k) if not st[k] then return end; low.set_visibility(k, false); fs.create(k); tell(fs, k); up[k] = true end,
            down = function(k) if up[k] then up[k] = nil; fs.delete(k); if st[k] then tell(low, k) end end end,
            is = function(k) return up[k] end}
    end
    local function watch(lib, kind)
        if type(lib) ~= 'table' or not lib.new or M['saw_' .. kind] then return end
        M['saw_' .. kind] = true
        local new = lib.new
        lib.new = function(...) last[kind] = nil; local o = new(...); if o and last[kind] then of[o] = {K[kind], last[kind]} end return o end
    end
    watch(package.loaded.texts, 'text'); watch(package.loaded.images, 'prim')
    M.saw = function(n, r) if n == 'texts' then watch(r, 'text') elseif n == 'images' then watch(r, 'prim') end end
    local on = {}                                -- which -> the ones lifted now, in the order they lie
    function M.lifter(list, which)
        which = which or 1
        local was, now, same = on[which] or {}, {}, 0
        for _, o in ipairs(list or {}) do local q = of[o]; if q then now[#now + 1] = q end end
        while was[same + 1] and was[same + 1] == now[same + 1] and was[same + 1][1].is(was[same + 1][2]) do same = same + 1 end
        if same == #was and same == #now then return end
        for i = #was, same + 1, -1 do was[i][1].down(was[i][2]) end      -- (from the first that differs on: down, and up again in order)
        for i = same + 1, #now do now[i][1].down(now[i][2]); now[i][1].up(now[i][2]) end
        on[which] = now
    end
    return M.lifter
end
-- //easel off | on | reset, or //easel off <addon>, for an addon that brings the engine along. Windower only passes this on when no
-- addon has the command, so where the Easel addon is loaded, that one answers instead
if M.own then
    windower.register_event('unhandled command', function(cmd, what, who)
        cmd, what, who = tostring(cmd or ''):lower(), tostring(what or ''):lower(), tostring(who or ''):lower()
        if cmd ~= 'easel' or (who ~= '' and who ~= name) then return end
        local n = _addon and _addon.name or name
        if what == 'off' then
            local f = io.open(OFF, 'w')
            if not f then return say(n .. ': its libs folder can\'t be written.') end
            f:write('Drawn by Windower. //easel on ', name, ' turns the graphics card on again.\n'); f:close()
        elseif what == 'on' then os.remove(OFF)
        elseif what == 'reset' then if M.E then M.E.reset() end
        else return say(n .. (M.on and ': the graphics card draws it.' or ': Windower draws it' .. (M.why and ' (' .. M.why .. ')' or '') .. '.') .. '   //easel off ' .. name .. ' | on ' .. name) end
        say(n .. (what == 'off' and ': Windower draws it.' or ': the graphics card draws it.'))
        windower.send_command('lua r ' .. name)
    end)
end
local ok, err = pcall(M.start)
if not ok then M.why = tostring(err) end
return M

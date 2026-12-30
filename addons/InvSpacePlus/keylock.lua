-- While you type into a box of this addon, the game doesn't get the keyboard. (Windower shows an addon every key, but the game reads
-- them all the same: letters walked the character about.) keyboard_blockinput is Windower's own switch for that. It's on only
-- while a box is being typed in, and goes off again however that ends: Enter, Esc, a click elsewhere, the window closing,
-- zoning, logging out, a reload, or a while without a key.
--     require('keylock').watch(function() return typing end, stop)
-- stop (optional): ends the typing after half a minute without a key. Without it the keyboard goes back to the game after 10
-- seconds, and the next letter takes it again. Load it before the addon's own keyboard event.
-- Copyright (c) 2026, Draylo. Free to copy into any addon, with this notice.
local K = {on = false, down = {}, last = 0, sent = 0}
local MOD = {[29] = true, [157] = true, [42] = true, [54] = true, [56] = true, [184] = true}      -- Ctrl, Shift, Alt: not typing
local function send(on) K.sent = os.clock(); windower.send_command('keyboard_blockinput ' .. (on and 1 or 0)) end
local function switch(on)
    if K.on == on then return end
    K.on, K.off_at = on, nil
    send(on)
end
function K.key(dik, down)                               -- every key goes by here
    K.down[dik] = down or nil
    if down and not MOD[dik] then
        K.last, K.idle = os.clock(), nil
        if K.on and not K.off_at and K.last - K.sent > 1 then send(true) end       -- (another addon's box may have let go of it meanwhile)
    end
end
function K.tick(typing)                                 -- every frame
    local now = os.clock()
    if typing then
        K.off_at = nil
        if not K.on and not K.idle then
            if windower.ffxi.get_info().chat_open then return end                  -- you're in the game's own chat line
            K.last = now; switch(true)
        elseif K.on and now - K.last > (K.stop and 30 or 10) then
            K.down, K.idle = {}, true
            switch(false)
            if K.stop then K.stop() end
        end
        return
    end
    K.idle = nil
    if K.on then                                        -- not before the key that ended it is up: the game would take that Enter for its own
        K.off_at = K.off_at or now
        if not next(K.down) and now - K.off_at > 0.05 or now - K.off_at > 1.5 then K.down = {}; switch(false) end
    end
end
function K.release() K.down, K.idle = {}, true; switch(false) end
function K.watch(typing, stop)
    K.stop = stop
    windower.register_event('keyboard', function(dik, down) K.key(dik, down) end)
    windower.register_event('prerender', function() K.tick(typing()) end)
    windower.register_event('unload', 'logout', 'zone change', K.release)
end
return K

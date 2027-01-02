-- borrowpage.lua - the Effects page of DressUpPlus's window: find a move, see what it plays and when, try it on a move of your own, keep it
return function(c, L, U, E)
    local ICONS = {ws = {16385, 16448, 16535, 16583, 16640, 16704, 16768, 16833, 16896, 16966, 17024, 17088, 17152, 17216}, spell = {[0] = 4096, 4097, 4098, 4099, 4100, 4101, 4102, 4103, 4102}}
    local TABS = {{'ws', 'Weapon Skills'}, {'spell', 'Spells'}, {'ja', 'Abilities'}, {'mob', 'Monsters'}, {'kept', 'Kept'}}
    local LANES = {{'Movement', {130, 215, 240}}, {'Lights', {255, 218, 110}}, {'Sounds', {190, 160, 255}}, {'Target', {255, 120, 110}}}
    local S = {tab = 'ws', text = '', top = 0}
    L.BW = S
    local function B() return E.B end
    local function reset() S.hits, S.top, S.key = nil, 0, nil; L.dirty = true end
    local function withs()
        local n = L.demo_look == nil and c.beast() or nil
        if S.for_n ~= (n or 0) then S.for_n, S.with, S.choosing = n or 0, nil, nil end
        local l = B().withs(n)
        local is = l[1]
        for _, q in ipairs(l) do if q[1] == S.with then is = q end end
        S.with = is[1]
        return l, is[2], n
    end
    local function shown()                       -- the one picked: what it plays, read once
        if not S.e then return nil end
        local k = S.e[2] .. S.e[3]
        if S.looked ~= k then S.looked, S.see = k, B().look(S.e[2], S.e[3], B().race() or 1) end
        return S.see
    end
    local function icon(e)
        if e[2] == 'ws' then return ICONS.ws[e[4]] elseif e[2] == 'spell' then return ICONS.spell[e[4]] or 4102 elseif e[2] == 'ja' then return 4102 end
        return 1126                              -- (Beastmen's Seal)
    end
    function S.wheel(up) S.top = math.max(0, S.top + (up and -2 or 2)); L.dirty = true end
    function S.key_in(dik, ch)                   -- typing in the search line. true: taken
        if not S.typing then return false end
        if dik == 1 then if S.text ~= '' then S.text = '' else S.typing = nil end
        elseif dik == 28 or dik == 156 then S.typing = nil; if S.hits and S.hits[1] and S.tab ~= 'kept' then S.e = S.hits[1] end
        elseif dik == 14 then S.text = S.text:sub(1, -2)
        elseif ch and #S.text < 24 then S.text = S.text .. ch end
        S.choosing = nil
        reset()
        return true
    end
    function S.draw(d, v)                        -- v: button, box, frame, icon and the colours of this moment
        local C, bcol, bg = v.C, v.bcol, v.bg
        local demo = L.demo_look ~= nil
        local function head(y, h, s) v.box(10, y, 422, h); d.fill(11, y + 1, 420, 22, U.mix(bg, bcol, 0.2)); d.fill(11, y + 23, 420, 1, v.rim); d.lab(221, y + 12, U.cut(s, 9, 404), 9, C.GOLD, 'c') end
        local moves, own, n = withs()
        head(40, 236, S.choosing and 'Which Of Your Moves Gets It' or 'Pick An Effect')
        for i, q in ipairs(TABS) do
            local is = S.tab == q[1] and not S.choosing
            v.button(17 + (i - 1) * 82, 69, 79, 22, 'bt' .. q[1], q[2], function() S.tab, S.choosing, S.typing = q[1], nil, nil; reset() end, is, is and C.GOLD,
                q[1] == 'kept' and 'The ones you kept, and where' or 'Any of these can lend its lights and sounds to a move of yours')
        end
        -- the line to search with
        local y = 96
        if S.choosing or S.tab == 'kept' then d.lab(221, y + 11, S.choosing and 'Its movement stays, the lights and sounds come from the other' or 'Click one: it\'s played. The x takes it away again', 8.5, v.soft, 'c')
        else
            local hot = d.over('bsearch') or S.typing
            d.fill(17, y, 407, 22, hot and bcol or v.edge); d.fill(17, y, 407, 22, v.deep, 1)
            d.lab(221, y + 11, S.typing and S.text .. '|' or S.text ~= '' and 'Search: ' .. S.text or 'Click Here To Search', 9, (S.typing or S.text ~= '') and C.WHITE or C.DIM, 'c')
            d.hit(17, y, 407, 22, 'bsearch', function() if S.typing then S.typing = nil else S.typing = true end end, S.typing and 'Type. Enter takes the first, Esc clears it' or 'Click, then type a name')
        end
        -- twelve at a time, two side by side
        local l = S.choosing and moves or S.tab == 'kept' and (demo and {} or B().kept_list()) or nil
        if not l then S.hits = S.hits or B().search(S.text, S.tab); l = S.hits end
        S.top = U.clamp(S.top, 0, math.max(0, math.ceil(#l / 2) * 2 - 12))
        if #l == 0 then d.lab(221, 195, S.tab == 'kept' and not S.choosing and 'Nothing Kept Yet' or 'Nothing Is Called That', 9.5, C.GREY, 'c') end
        for k = 1, 12 do
            local e = l[S.top + k]
            if e then
                local x, yy = 17 + (k - 1) % 2 * 205, 123 + math.floor((k - 1) / 2) * 24
                if S.choosing then
                    v.button(x, yy, 202, 22, 'bi' .. k, U.cut(e[2], 9, 190), function() S.with, S.choosing = e[1], nil; reset() end, e[1] == S.with, e[1] == S.with and C.GREEN or nil, 'Click: this one of yours')
                elseif S.tab == 'kept' then
                    v.button(x, yy, 177, 22, 'bi' .. k, U.cut(e.at .. ': ' .. e.name, 8.5, 168), function() S.say = B().replay(e) end, false, nil, e.at .. ' looks like ' .. e.name .. '. Click: shows it now')
                    v.button(x + 180, yy, 22, 22, 'bx' .. k, 'x', function() B().drop(e); c.undo(); reset() end, false, d.over('bx' .. k) and C.RED or nil, 'Not any more: it looks as it always did')
                else
                    local is = S.e and S.e[2] == e[2] and S.e[3] == e[3] and S.e[1] == e[1]
                    v.button(x, yy, 202, 22, 'bi' .. k, '', function() S.e, S.say = e, nil end, is, nil, 'Click: what it plays is shown below')
                    v.frame(x + 2, yy + 1, 20, v.icon(icon(e)), is)
                    d.lab(x + 112, yy + 11, U.cut(e[1], 9, 170), 9, is and C.GREEN or C.WHITE, 'c')
                end
            end
        end
        if #l > 12 then d.lab(221, 269, ('%d To %d Of %d, Wheel For More'):format(S.top + 1, math.min(#l, S.top + 12), #l), 8, v.soft, 'c') end
        -- what it plays, and when: one lane for each sort, the white line is where it hits
        local see = shown()
        head(280, 98, S.e and (S.e[1] .. (see and (':  %.1f Seconds, %d Lights'):format(see.long / 60, see.lights) or '')) or 'What It Plays, And When')
        if not see then d.lab(221, 340, S.e and 'The game has no script for this one' or 'Pick one above', 9, C.GREY, 'c')
        else
            local x0, w = 84, 340
            local function px(t) return math.floor(math.min(1, t / see.long) * w) end
            for i, lane in ipairs(LANES) do
                local yy = 308 + (i - 1) * 14
                d.lab(78, yy + 6, lane[1], 8, v.soft, 'r')
                d.fill(x0, yy, w, 12, v.deep)
                local done, drawn = -1, 0
                for _, q in ipairs(see.lanes[i]) do   -- (what overlaps is one bar: fewer pieces to draw)
                    local a, b = math.max(px(q[1]), done + 1), px(q[1] + q[2])
                    if b < a + 2 then b = a + 2 end
                    if a < w and b > done + 1 and drawn < 14 then d.fill(x0 + a, yy + 2, math.min(b, w) - a, 8, lane[2]); done, drawn = math.min(b, w), drawn + 1 end
                end
            end
            if see.hit then d.fill(x0 + math.min(px(see.hit), w - 2), 306, 2, 58, C.WHITE) end
            d.lab(x0, 371, '0', 7.5, C.DIM); d.lab(x0 + w, 371, ('%.1f s'):format(see.long / 60), 7.5, C.DIM, 'r')
            d.lab(x0 + w / 2, 371, see.hit and ('White Line: It Hits, After %.1f s'):format(see.hit / 60) or 'It Doesn\'t Hit Anybody', 7.5, v.soft, 'c')
        end
        -- what to do with it
        v.box(10, 382, 422, 64)
        v.button(17, 388, 190, 26, 'bwith', 'Put It On: ' .. U.cut(own, 9, 104), function() S.choosing = not S.choosing or nil; S.typing = nil; S.top = 0 end, S.choosing, nil, 'Which of your own moves gets these effects. Click: pick another')
        local can = S.e and see and not demo
        v.button(211, 388, 104, 26, 'btry', 'Try It', function() if can then S.say = B().play(S.e, S.with); if not S.say then L.minimize(true) end end end, false, can and C.GREEN or C.DIM, 'Shows it now, on your target or on the spot. The window makes itself small so you can see it')
        v.button(319, 388, 105, 26, 'bkeep', 'Keep It', function()
            if not can then return end
            if not n then S.say = B().use(S.e, S.with); c.undo(); return end
            local a, why = B().make(S.e[2], S.e[3], S.e[1], S.with, n)
            S.say = a and B().keep(a) or why; c.undo()
        end, false, can and C.GREEN or C.DIM, n and 'One of this look\'s moves from now on, in your fights too' or 'Your weapon skill looks like this from now on, on your own screens')
        d.lab(221, 430, U.cut(S.say or (n and 'Kept ones join the moves of ' .. (E.monsters().by[n] or 'this body') or 'Kept ones change how your own weapon skill looks'), 8.5, 406), 8.5, S.say and C.WHITE or v.soft, 'c')
    end
    return S
end

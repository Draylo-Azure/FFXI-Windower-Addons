--[[
    itembox - the Item Box of InvSpacePlus: the items you choose to keep an eye on, in a box of their own.
    Copyright (c) 2026, Draylo.

    Each item shows its icon with how many you have on it, and beside it the places it's in (a bag's icon and the number
    there). Hover one for the full list, on every character. Settings can be kept per job.
    Nothing here moves or uses an item: it only reads your own bags, and asks your other game windows what theirs hold.
]]
local M = {}
local C                                         -- what InvSpacePlus lends it (see M.setup)
local SLIP = {key = 'slips', label = 'Storage Slip'}
local DEMO = {
    {id = 4116, own = {inventory = 12, satchel = 36, safe = 24}},
    {id = 4112, own = {inventory = 4, sack = 12}},
    {id = 4096, own = {sack = 144, case = 60, safe = 96, storage = 12, locker = 24}},
    {id = 'food', own = {inventory = 14, satchel = 24}},
    {id = 847, own = {}},
}
local DEMO_PEERS = {{'Aldric', 12}, {'Brienne', 40}, {'Cairn', 3}}
local WHITE, GREEN, ORANGE, RED, GOLD, TEAL, GREY = {240, 240, 240}, {120, 230, 120}, {255, 170, 60}, {255, 95, 95}, {255, 215, 90}, {110, 210, 235}, {150, 150, 150}
local MAX_ITEMS = 40
-- item types: counted together, as one item is (Food: everything you can eat). An entry's id is the type's short name then
local TYPES, TYPE = require('itemtypes'), {}
for _, t in ipairs(TYPES) do
    t.set = {}
    for a, b in t.ids:gmatch('(%d+)%-?(%d*)') do for i = tonumber(a), tonumber(b) or tonumber(a) do t.set[i] = true end end
    TYPE[t.key] = t
end
local function name_of(id) return TYPE[id] and TYPE[id].label or C.item_name(id) end
local function icon_for(id) return C.icon_of(TYPE[id] and TYPE[id].icon or id) end

local job, ui, geo, tip = nil, nil, nil, {}
local peers = {}                                -- character -> {t = when it answered, [item id] = {bag key -> count}}
local press, drag, dirty, align = nil, nil, true, 0
local quiet_until, last_ask, last_look, last_sig = 0, -99, 0, ''
local mx, my = -1, -1

---------------------------------------------------------------- settings
local function fresh()
    return {items = {}, x = -1, y = -1, size = 34, bags = true, across = 6, across_bags = 1, everyone = false, carried = false}
end
local function clean_cfg(t)
    local c = fresh()
    if type(t) ~= 'table' then return c end
    for k, v in pairs(c) do if k ~= 'items' and type(t[k]) == type(v) then c[k] = t[k] end end
    c.off = t.off == true or nil
    c.size = math.max(18, math.min(90, math.floor(c.size)))
    c.across = math.max(1, math.min(20, math.floor(c.across)))
    c.across_bags = math.max(1, math.min(20, math.floor(c.across_bags)))
    local seen = {}
    for _, e in ipairs(type(t.items) == 'table' and t.items or {}) do
        local id = type(e) == 'table' and (TYPE[e.id] and e.id or tonumber(e.id))
        if id and not seen[id] and #c.items < MAX_ITEMS then seen[id] = true; c.items[#c.items + 1] = {id = id, low = tonumber(e.low) or 0} end
    end
    return c
end
-- settings read from a file (or copied from another character)
local CLEAN = setmetatable({}, {__mode = 'k'})
function M.clean(t)
    if CLEAN[t or 0] then return t end                                      -- (checked before: the same table goes on)
    t = type(t) == 'table' and t or {}
    local o = {on = t.on == true, per_job = t.per_job == true, base = clean_cfg(t.base), jobs = {}}
    for j, c in pairs(type(t.jobs) == 'table' and t.jobs or {}) do
        if type(j) == 'string' and type(c) == 'table' then o.jobs[j] = clean_cfg(c) end
    end
    CLEAN[o] = true
    return o
end
local function all() local s = C.st(); if not s then return nil end; s.itembox = s.itembox or M.clean(); return s.itembox end
-- the settings in use: this job's own, when that's on (a job seen for the first time starts as a copy of what was there)
local function cfg()
    local a = all()
    if not a then return nil end
    if a.per_job and job then
        if not a.jobs[job] then a.jobs[job] = clean_cfg(a.base) end
        return a.jobs[job]
    end
    return a.base
end
local function items() if C.demo() then return DEMO end local c = cfg(); return c and c.items or {} end
local function find(id)
    local c = cfg()
    for i, e in ipairs(c and c.items or {}) do if e.id == id then return i end end
    return nil
end
local function is_on()
    local a, c = all(), cfg()
    return a ~= nil and (a.on or C.demo()) and not (a.per_job and c.off)
end
local function changed() C.save(); dirty = true end

---------------------------------------------------------------- counting
local idx = nil                                 -- item id -> {bag key -> how many}, of everything this character holds
local idx_at, idx_for = -99, -1
local function index()
    local now = os.clock()
    local bags_at = C.bags_at()
    if idx and (now < quiet_until or now - idx_at < 1 or (bags_at == idx_for and now - idx_at < 20)) then return idx end
    local got = windower.ffxi.get_items()
    if type(got) ~= 'table' then return idx or {} end
    local o, P, slips = {}, C.slips(), {}
    for _, b in ipairs(C.BAGS) do
        local bag = got[b.key]
        if type(bag) == 'table' then
            for i = 1, bag.max or 80 do
                local it = bag[i]
                if type(it) == 'table' and it.id and it.id > 0 then
                    local e = o[it.id]
                    if not e then e = {}; o[it.id] = e end
                    e[b.key] = (e[b.key] or 0) + math.max(1, it.count or 1)
                    if P and P.slip_no and P.slip_no[it.id] then slips[P.slip_no[it.id]] = {b.key, i, it.extdata or ''} end
                end
            end
        end
    end
    idx, idx_at, idx_for, M.on_slips = o, now, bags_at, {slips = slips}
    return o
end
-- this character's: bag key -> count (a piece put away on a Storage Slip too)
local function mine(id)
    local o = {}
    if TYPE[id] then
        for i, t in pairs(index()) do if TYPE[id].set[i] then for k, n in pairs(t) do o[k] = (o[k] or 0) + n end end end
        return o
    end
    for k, n in pairs(index()[id] or {}) do o[k] = n end
    local P = C.slips()
    if P and P.stored and M.on_slips then
        local ok, n = pcall(P.stored, M.on_slips, id)
        if ok and n then o.slips = 1 end
    end
    return o
end
local function carried_only(c, t)
    if not c.carried then return t end
    local o = {}
    for k, n in pairs(t) do if C.CARRIED[k] then o[k] = n end end
    return o
end
-- what a tile shows: the total, and bag key -> count
local function count(e)
    local c = cfg()
    local sum, total = {}, 0
    local function add(t) for k, n in pairs(carried_only(c, t)) do sum[k] = (sum[k] or 0) + n; total = total + n end end
    if C.demo() then add(e.own)
        if c.everyone then for _, p in ipairs(DEMO_PEERS) do add({inventory = p[2]}) end end
    else
        add(mine(e.id))
        if c.everyone then for _, p in pairs(peers) do if p[e.id] then add(p[e.id]) end end end
    end
    return total, sum
end
local function ask(ids)
    if C.demo() or #ids == 0 then return end
    last_ask = os.clock()
    windower.send_ipc_message(('isp ibq %s %s'):format(C.me(), table.concat(ids, ',')))
end
local function want_ids() local t = {}; for i, e in ipairs(items()) do t[i] = e.id end return t end

function M.ipc(m)
    local from, ids = m:match('^isp ibq (%S+) ([%w,]+)$')
    if from then
        if from ~= C.me() then
            local head = ('isp ibr %s %s '):format(from, C.me())
            local part, len = {}, 0
            local function send() if #part > 0 then windower.send_ipc_message(head .. table.concat(part, ';')); part, len = {}, 0 end end
            for id in ids:gmatch('%w+') do
                local t = {}
                for k, n in pairs(mine(tonumber(id) or id)) do t[#t + 1] = k .. ':' .. n end
                local s = id .. '=' .. (#t > 0 and table.concat(t, ',') or '-')
                if len + #s > 400 then send() end
                part[#part + 1] = s; len = len + #s + 1
            end
            send()
        end
        return true
    end
    local to, who, data = m:match('^isp ibr (%S+) (%S+) (%S+)$')
    if to then
        if to == C.me() then
            local p = peers[who] or {}
            peers[who] = p
            p.t = os.clock()
            for id, l in data:gmatch('(%w+)=([^;]+)') do
                local t = {}
                for k, n in l:gmatch('(%w+):(%d+)') do t[k] = tonumber(n) end
                p[tonumber(id) or id] = t
            end
            dirty = true
            if tip.id then M.tip_draw() end
        end
        return true
    end
    return false
end
function M.gone(name) if peers[name] then peers[name] = nil; dirty = true end end

---------------------------------------------------------------- drawing
local seen_w = {}                               -- font size -> a letter's measured width (fixed-width font), and the last reading
local function char_w(fs) return seen_w[fs] and seen_w[fs].w or C.char_w(fs) end
local function learn(n, fs, tw)                 -- true: the width wasn't what was thought. (taken once it reads the same twice: new text can read wrong for a frame)
    if n < 2 then return false end
    local w, e = tw / n, seen_w[fs] or {}
    seen_w[fs] = e
    local same = e.last and math.abs(e.last - w) < 0.3
    e.last = w
    if not same or e.w and math.abs(e.w - w) < 0.6 or w < fs * 0.45 or w > fs * 1.4 then return false end
    local was = e.w or C.char_w(fs)
    e.w = w
    return math.abs(was - w) > 0.3
end
local function short(n) if n >= 100000 then return math.floor(n / 1000) .. 'k' end return C.comma(n) end
local function hide_tip() if tip.o then tip.o:hide() end; tip.id = nil end
local function destroy()
    if ui then for _, o in ipairs(ui.all) do o:destroy() end end
    ui, geo = nil, nil
end
local function visible() return is_on() and C.visible() end
local function make(tiles, chips)
    destroy()
    ui = {all = {}, edge = {}, tiles = {}, chips = {}, nt = tiles, nc = chips}
    local function k(o) ui.all[#ui.all + 1] = o; return o end
    local function go()
        ui.bg = k(C.rect())
        for i = 1, 4 do ui.edge[i] = k(C.rect()) end
        for i = 1, tiles do ui.tiles[i] = {card = k(C.rect()), icon = k(C.picture())} end
        for i = 1, chips do ui.chips[i] = {icon = k(C.picture())} end
        for i = 1, tiles do ui.tiles[i].num = k(C.label()) end
        for i = 1, chips do ui.chips[i].num = k(C.label()) end
        ui.hint = k(C.label())
    end
    go()
end
-- a picture in place; false if there is no such file
local function pic(o, path, x, y, s, a)
    if not path then o:hide(); return end
    if o ~= nil then
        if ui.paths == nil then ui.paths = {} end
        if ui.paths[o] ~= path then ui.paths[o] = path; o:path(path) end
        o:pos(x, y); o:size(s, s); o:alpha(a or 255); o:show()
    end
end
local function say(o, text, col, fs, x, y, w, h, how)
    o:font(C.st().font); o:size(fs); o:text(C.cs(col) .. text .. '\\cr')
    ui.put[#ui.put + 1] = {o = o, x = x, y = y, w = w, h = h, how = how, n = #text, fs = fs}
end
-- words sit by their measured size, so they're centred or right against the edge whatever the font
local function settle()
    for _, p in ipairs(ui and ui.put or {}) do
        local tw, th = p.o:extents()
        if tw and tw > 0 and learn(p.n, p.fs, tw) then dirty = true end
        if not tw or tw <= 0 or tw > p.n * p.fs * 1.6 + 8 then tw = p.n * char_w(p.fs) end
        if not th or th <= 0 or th > p.fs * 3 then th = p.fs * 1.6 end
        local x = p.how == 'right' and p.x + p.w - tw or p.how == 'mid' and p.x + (p.w - tw) / 2 or p.x
        local y = p.how == 'right' and p.y + p.h - th or p.y + (p.h - th) / 2
        x, y = math.floor(x + 0.5), math.floor(y + 0.5)
        p.o:pos(x, y)
        if C.under(x, y, tw, th) then p.o:hide() else p.o:show() end
    end
end
local function draw()
    if not visible() then
        if ui then for _, o in ipairs(ui.all) do o:hide() end end
        geo = nil; hide_tip()
        return
    end
    local s, c, list = C.st(), cfg(), items()
    -- what goes in it
    local cells, nchips = {}, 0
    for i, e in ipairs(list) do
        local total, by = count(e)
        local ch = {}
        if c.bags then
            for _, b in ipairs(C.BAGS) do if by[b.key] then ch[#ch + 1] = {b, by[b.key]} end end
            if by.slips then ch[#ch + 1] = {SLIP, by.slips} end
        end
        cells[i] = {e = e, total = total, chips = ch}
        nchips = nchips + #ch
    end
    if not ui or ui.nt < #cells or ui.nc < nchips then make(math.max(#cells, 1), nchips + (c.bags and 6 or 0)) end
    ui.put, ui.cells = {}, cells
    local S = c.size
    local bare = s.bare                                                     -- (no frames or padding, as on the panel)
    local bw = s.border.on and not bare and s.border.width or 0
    local pad, gap = bare and 0 or math.max(3, math.floor(S * 0.14)) + bw, math.max(2, math.floor(S * 0.1))
    local fs = math.max(7, math.floor(S * 0.32 + 0.5))
    local cs_, cfs = math.max(10, math.floor(S * 0.47)), math.max(6, math.floor(S * 0.27 + 0.5))      -- a bag's icon, and its number
    local cgap = math.max(3, math.floor(S * 0.12))
    -- the places beside each icon: two rows of them, every column as wide as its widest number
    local colw, most = {}, 0
    for _, q in ipairs(cells) do
        q.rows = #q.chips > 2 and 2 or 1
        local k = math.ceil(#q.chips / q.rows)
        most = math.max(most, k)
        for i, ch in ipairs(q.chips) do
            local col = math.floor((i - 1) / q.rows) + 1
            colw[col] = math.max(colw[col] or 0, cs_ + 3 + #short(ch[2]) * char_w(cfs))
        end
    end
    local side = 0
    if c.bags then
        for i = 1, most do side = side + cgap + colw[i] end
        side = math.max(side, cgap + 4 * char_w(cfs))                     -- (room for "None")
    end
    local cw = math.ceil(S + side)
    local across = math.max(1, math.min(c.bags and c.across_bags or c.across, #cells))
    local down = math.max(1, math.ceil(#cells / across))
    local hint = #cells == 0 and 'Right-Click To Add Items' or nil
    local w = across * cw + (across - 1) * gap * (c.bags and 2 or 1) + pad * 2
    if hint then w = math.ceil(#hint * char_w(cfs)) + pad * 2 + 8 end
    local h = down * S + (down - 1) * gap + pad * 2
    local ws = windower.get_windower_settings()
    local wx, wy = c.x, c.y
    if wx < 0 or wy < 0 then                                                -- not moved yet: just above the panel (or under it)
        local g = C.panel()
        wx, wy = g.x or 300, (g.y or 300) - h - 8
        if wy < 0 then wy = (g.y or 0) + (g.h or 0) + 8 end
    end
    local x = math.max(0, math.min(wx, math.max(0, ws.ui_x_res - w)))
    local y = math.max(0, math.min(wy, math.max(0, ws.ui_y_res - h)))
    geo = {x = x, y = y, w = w, h = h}
    ui.bg:color(s.bg.red, s.bg.green, s.bg.blue); ui.bg:alpha(s.bg.alpha); ui.bg:pos(x, y); ui.bg:size(w, h); if bare and not hint then ui.bg:hide() else ui.bg:show() end
    for i, r in ipairs({{x, y, w, bw}, {x, y + h - bw, w, bw}, {x, y, bw, h}, {x + w - bw, y, bw, h}}) do
        local e = ui.edge[i]
        if bw > 0 then e:color(s.border.red, s.border.green, s.border.blue); e:alpha(s.border.alpha); e:pos(r[1], r[2]); e:size(r[3], r[4]); e:show() else e:hide() end
    end
    local n = 0
    for i, t in ipairs(ui.tiles) do
        local q = cells[i]
        if not q then t.card:hide(); t.icon:hide(); t.num:hide()
        else
            local qx = x + pad + ((i - 1) % across) * (cw + gap * (c.bags and 2 or 1))
            local qy = y + pad + math.floor((i - 1) / across) * (S + gap)
            q.x, q.y, q.w, q.h = qx, qy, cw, S
            local none, low = q.total == 0, q.e.low and q.e.low > 0 and q.total <= q.e.low
            t.card:color(none and 150 or low and 160 or 255, none and 40 or low and 100 or 255, none and 40 or low and 30 or 255)
            t.card:alpha((none or low) and 70 or 22); t.card:pos(qx, qy); t.card:size(S, S); if bare then t.card:hide() else t.card:show() end
            pic(t.icon, icon_for(q.e.id), qx + (bare and 0 or 1), qy + (bare and 0 or 1), S - (bare and 0 or 2), none and 110 or 255)
            say(t.num, short(q.total), none and RED or low and ORANGE or WHITE, fs, qx, qy, S - 1, S, 'right')
            if c.bags and #q.chips == 0 then
                n = n + 1
                local ch = ui.chips[n]
                if ch then ch.icon:hide(); say(ch.num, 'None', GREY, cfs, qx + S + cgap, qy, side - cgap, S, 'left') end
            end
            local cx = {}
            local at = qx + S
            for k = 1, most do cx[k] = at + cgap; at = at + cgap + colw[k] end
            for k, v in ipairs(q.chips) do
                n = n + 1
                local ch = ui.chips[n]
                local col, row = math.floor((k - 1) / q.rows) + 1, (k - 1) % q.rows
                local rh = S / q.rows
                local ry = qy + row * rh
                if ch then
                    pic(ch.icon, C.bag_icon(v[1].key), cx[col], math.floor(ry + (rh - cs_) / 2), cs_)
                    say(ch.num, short(v[2]), WHITE, cfs, cx[col] + cs_ + 3, ry, 1, rh, 'left')
                end
            end
        end
    end
    for i = n + 1, #ui.chips do ui.chips[i].icon:hide(); ui.chips[i].num:hide() end
    if hint then say(ui.hint, hint, GREY, cfs, x, y, w, h, 'mid') else ui.hint:hide() end
    align = 12
    settle()
end
local function cell_at(x, y)
    for i, q in ipairs(geo and ui and ui.cells or {}) do
        if q.x and x >= q.x and x < q.x + q.w and y >= q.y and y < q.y + q.h then return i, q end
    end
    return nil
end
local function over(x, y) return geo ~= nil and x >= geo.x and x < geo.x + geo.w and y >= geo.y and y < geo.y + geo.h end

-- hovering an item: where every one of them is, on every character
function M.tip_draw()
    local q = tip.q
    if not tip.id or not q or not geo then return hide_tip() end
    local who = {}
    if C.demo() then
        who[1] = {C.me(), q.e.own}
        for i, p in ipairs(DEMO_PEERS) do who[i + 1] = {p[1], {inventory = p[2]}} end
    else
        who[1] = {C.me(), mine(tip.id)}
        local names = {}
        for n in pairs(peers) do names[#names + 1] = n end
        table.sort(names)
        for _, n in ipairs(names) do if peers[n][tip.id] then who[#who + 1] = {n, peers[n][tip.id]} end end
    end
    local lines, total = {}, 0
    for _, p in ipairs(who) do
        local rows = {}
        for _, b in ipairs(C.BAGS) do if p[2][b.key] then rows[#rows + 1] = {b.label, p[2][b.key]} end end
        if p[2].slips then rows[#rows + 1] = {SLIP.label, p[2].slips} end
        if #rows > 0 and TYPE[tip.id] and p[1] == C.me() and not C.demo() then      -- a type: which of its items this character has
            lines[#lines + 1] = C.cs(TEAL) .. C.shown_name(p[1]) .. '\\cr'
            local own = {}
            for i, t in pairs(index()) do if TYPE[tip.id].set[i] then local n = 0; for _, v in pairs(t) do n = n + v end; own[#own + 1] = {C.item_name(i), n} end end
            table.sort(own, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
            for i, r in ipairs(own) do
                total = total + r[2]
                if i <= 12 then lines[#lines + 1] = ('  %-20s'):format(r[1]) .. C.cs(WHITE) .. ('%6s'):format(C.comma(r[2])) .. '\\cr' end
            end
            if #own > 12 then lines[#lines + 1] = C.cs(GREY) .. ('  And %d More'):format(#own - 12) .. '\\cr' end
        elseif #rows > 0 then
            lines[#lines + 1] = C.cs(TEAL) .. C.shown_name(p[1]) .. '\\cr'
            for _, r in ipairs(rows) do lines[#lines + 1] = ('  %-13s'):format(r[1]) .. C.cs(WHITE) .. ('%7s'):format(C.comma(r[2])) .. '\\cr'; total = total + r[2] end
        end
    end
    if total == 0 then lines[1] = C.cs(GREY) .. 'None, On Any Character' .. '\\cr' end
    table.insert(lines, 1, C.cs(GOLD) .. name_of(tip.id) .. '\\cr' .. (total > 0 and ('  ' .. C.comma(total) .. ' In All') or ''))
    local s = C.st()
    if not tip.o or tip.gen ~= C.gen() then
        if tip.o then tip.o:destroy() end
        tip.o = C.texts.new('', {pos = {x = 0, y = 0},
            text = {font = s.font, size = 10, alpha = 255, red = 235, green = 235, blue = 235, stroke = {width = 1, alpha = 160, red = 0, green = 0, blue = 0}},
            bg = {visible = true, alpha = 240, red = s.bg.red, green = s.bg.green, blue = s.bg.blue}, flags = {draggable = false, bold = true}, padding = 6})
        tip.gen = C.gen()
    end
    local fs = math.max(8, math.floor(s.size * 0.42 + 0.5))
    tip.o:font(s.font); tip.o:size(fs); tip.o:bg_color(s.bg.red, s.bg.green, s.bg.blue)
    tip.o:text(table.concat(lines, '\n'))
    local ws = windower.get_windower_settings()
    local tw, th = tip.o:extents()
    if not tw or tw <= 0 then tw, th = 26 * char_w(fs) + 12, #lines * fs * 1.6 + 12 end
    local x = geo.x + geo.w + 6                                             -- beside the box, on the side with room
    if x + tw > ws.ui_x_res then x = geo.x - tw - 6 end
    tip.o:pos(math.max(0, math.floor(x)), math.max(0, math.min(math.floor(q.y), math.floor(ws.ui_y_res - th))))
    tip.o:show()
end
local function hover(x, y)
    local _, q = cell_at(x, y)
    if not q or press or C.pop() then if tip.id then hide_tip() end return end
    if tip.id == q.e.id then return end
    tip.id, tip.q = q.e.id, q
    if os.clock() - last_ask > 2 then ask({q.e.id}) end
    M.tip_draw()
end

---------------------------------------------------------------- its lists
local menu
local function open(entries, x, y, more)
    local p = {x = x, y = y, entries = entries}
    for k, v in pairs(more or {}) do p[k] = v end
    hide_tip()
    C.set_pop(p)
end
function M.add(id, quiet)
    local c = cfg()
    if not id or not c then return false end
    if find(id) then return false end
    if #c.items >= MAX_ITEMS then C.msg(('The Item Box holds %d items.'):format(MAX_ITEMS)); return false end
    c.items[#c.items + 1] = {id = id, low = 0}
    local a = all()
    a.on, c.off = true, nil
    if not quiet then C.sound(true) end
    last_ask = -99
    changed()
    return true
end
function M.remove(id)
    local i = find(id)
    if not i then return false end
    table.remove(cfg().items, i)
    C.sound(false); changed()
    return true
end
M.has = function(id) return find(id) ~= nil end
M.job = function() local a = all(); return a and a.per_job and job or nil end
function M.shown() return is_on() end
function M.set(on)
    local a, c = all(), cfg()
    if on then a.on, c.off = true, nil elseif a.per_job then c.off = true else a.on = false end
    C.sound(on); changed()
end
-- type a name, pick from what matches
local function add_list(x, y, buf)
    buf = buf or ''
    local got = C.suggest(buf)
    local e = {{text = 'Add To The Item Box', head = true},
        {text = 'Name: ' .. C.cs(TEAL) .. buf .. '_' .. '\\cr', no_tc = true, wide = 34}, {sep = true}}
    if #got == 0 then e[#e + 1] = {text = #buf < 2 and 'Type Part Of An Item\'s Name' or 'No Item Has That In Its Name', note = true} end
    for i, id in ipairs(got) do
        e[#e + 1] = {text = C.item_name(id) .. (find(id) and (C.cs(GREY) .. '  (In The Box)' .. '\\cr') or i == 1 and (C.cs(GREY) .. '  (Enter)' .. '\\cr') or ''), no_tc = true, icon = C.icon_of(id),
            act = function() M.add(id); menu(x, y, id) end}
    end
    open(e, x, y, {on_key = function(dik, down, ch)
        if dik == 1 then return nil end                                     -- Esc closes it, as everywhere
        if not down then return true end
        if dik == 28 or dik == 156 then
            if got[1] then M.add(got[1]); menu(x, y, got[1]) end
        elseif dik == 14 then add_list(x, y, buf:sub(1, -2))
        elseif ch and #buf < 40 then add_list(x, y, buf .. ch) end
        return true
    end})
end
-- the item types, each with its picture and a tick when it's in the box
local type_list
function type_list(x, y)
    local e = {{text = 'Item Types', head = true}}
    for _, t in ipairs(TYPES) do
        local has = find(t.key) ~= nil
        e[#e + 1] = {text = t.label, tick = has, icon = icon_for(t.key), keep = true, act = function()
            if has then M.remove(t.key) else M.add(t.key) end
            type_list(x, y)
        end}
    end
    e[#e + 1] = {sep = true}
    e[#e + 1] = {text = 'Back', act = function() menu(x, y) end}
    open(e, x, y)
end
local function pick(title, list, now, x, y, back, set)
    local e = {{text = title, head = true}}
    for _, v in ipairs(list) do
        e[#e + 1] = {text = v[2] or tostring(v[1]), tick = v[1] == now, act = function() C.sound(true); set(v[1]); changed(); menu(x, y, back) end}
    end
    e[#e + 1] = {sep = true}
    e[#e + 1] = {text = 'Back', act = function() menu(x, y, back) end}
    open(e, x, y)
end
function menu(x, y, id)
    local a, c = all(), cfg()
    local e, i = {}, id and find(id)
    local function tick(text, on, set) e[#e + 1] = {text = text, tick = on, keep = true, act = function() C.sound(not on); set(not on); changed(); menu(x, y, id) end} end
    if i then
        local it = c.items[i]
        e[1] = {text = name_of(id), head = true, no_tc = true, icon = icon_for(id)}
        e[#e + 1] = {text = 'Warn When Low: ' .. C.cs(TEAL) .. (it.low > 0 and (it.low .. ' Or Fewer') or 'Off') .. '\\cr', act = function()
            pick('Orange At Or Below', {{0, 'Off'}, {1}, {3}, {5}, {10}, {12}, {20}, {24}, {50}, {99}, {200}, {500}}, it.low, x, y, id, function(v) it.low = v end)
        end}
        if i > 1 then e[#e + 1] = {text = 'Move It Earlier', keep = true, act = function() C.sound(true); c.items[i], c.items[i - 1] = c.items[i - 1], c.items[i]; changed(); menu(x, y, id) end} end
        if i < #c.items then e[#e + 1] = {text = 'Move It Later', keep = true, act = function() C.sound(true); c.items[i], c.items[i + 1] = c.items[i + 1], c.items[i]; changed(); menu(x, y, id) end} end
        if type(id) == 'number' and C.wiki_entry then e[#e + 1] = C.wiki_entry(id); e[#e + 1] = C.ah_entry(id) end
        e[#e + 1] = {text = 'Take It Out Of The Box', act = function() M.remove(id) end}
        e[#e + 1] = {sep = true}
    end
    e[#e + 1] = {text = 'Item Box' .. (a.per_job and job and (': ' .. job) or ''), head = true}
    e[#e + 1] = {text = 'Add An Item...', act = function() add_list(x, y) end}
    e[#e + 1] = {text = 'Add An Item Type (Food, Reraise...)', act = function() type_list(x, y) end}
    tick('Show Which Bags They Are In', c.bags, function(v) c.bags = v end)
    tick('Count Every Character', c.everyone, function(v) c.everyone = v; last_ask = -99 end)
    tick('Only Count What Is Carried', c.carried, function(v) c.carried = v end)
    local key = c.bags and 'across_bags' or 'across'
    e[#e + 1] = {text = 'Items In A Row: ' .. C.cs(TEAL) .. c[key] .. '\\cr', act = function()
        pick('Items In A Row', {{1}, {2}, {3}, {4}, {5}, {6}, {8}, {10}, {12}, {20}}, c[key], x, y, id, function(v) c[key] = v end)
    end}
    e[#e + 1] = {sep = true}
    tick('Own Settings For Each Job', a.per_job, function(v)
        if not v then a.base.x, a.base.y = c.x, c.y end                       -- (the box doesn't jump away when it's turned off)
        a.per_job = v
    end)
    if a.per_job then
        local others = {}
        for j in pairs(a.jobs) do if j ~= job then others[#others + 1] = j end end
        table.sort(others)
        if #others > 0 then
            e[#e + 1] = {text = 'Copy From Another Job...', act = function()
                local l = {{text = ('Copy To %s From'):format(job or '?'), head = true}}
                for _, j in ipairs(others) do
                    l[#l + 1] = {text = ('%s (%d Item%s)'):format(j, #a.jobs[j].items, #a.jobs[j].items == 1 and '' or 's'), act = function()
                        a.jobs[job] = clean_cfg(a.jobs[j]); C.sound(true); last_ask = -99; changed()
                    end}
                end
                l[#l + 1] = {sep = true}
                l[#l + 1] = {text = 'Back', act = function() menu(x, y, id) end}
                open(l, x, y)
            end}
        end
    end
    e[#e + 1] = {text = a.per_job and job and ('Hide The Box On ' .. job) or 'Hide The Box', act = function()
        M.set(false); C.msg('Item Box hidden. //isp items brings it back (or right-click the panel: Item Box).')
    end}
    open(e, x, y)
end

---------------------------------------------------------------- mouse, frames, commands
function M.over(x, y) return over(x, y) end
function M.busy() return press ~= nil end
function M.left() if tip.id then hide_tip() end end
function M.mouse(t, x, y, delta, ctrl, blocked)
    mx, my = x, y
    if press then
        if t == 0 then
            if not drag and not C.st().locked and (math.abs(x - press.x) > 3 or math.abs(y - press.y) > 3) then drag = {dx = press.x - press.gx, dy = press.y - press.gy} end
            if drag then local c = cfg(); c.x, c.y = math.max(0, x - drag.dx), math.max(0, y - drag.dy); dirty = true end
            return true
        elseif t == 2 then
            if drag then if geo then local c = cfg(); draw(); c.x, c.y = geo.x, geo.y end; C.save() end
            press, drag = nil, nil
            return true
        end
    end
    if not over(x, y) then if tip.id then hide_tip() end return false end
    if t == 0 then hover(x, y); return false end
    if blocked then return false end
    if t == 1 then press = {x = x, y = y, gx = geo.x, gy = geo.y}; hide_tip()
    elseif t == 4 then
        if C.demo() then menu(x, y) else local _, q = cell_at(x, y); menu(x, y, q and q.e.id) end
    elseif t == 10 and ctrl then
        local c = cfg()
        local n = math.max(18, math.min(90, c.size + (delta > 0 and 2 or -2)))
        if n ~= c.size then c.size = n; hide_tip(); changed() end
    elseif t == 10 then return false end                                    -- (a plain wheel is the game's)
    return true
end
function M.redraw() dirty = true end
function M.refont() seen_w = {}; last_sig = ''; dirty = true end
function M.tick()
    local now = os.clock()
    if C.zoning() then quiet_until = now + 5 end                            -- the bags fill in again after a zone: the last numbers stay meanwhile
    local seen = visible()
    if seen ~= M.seen then M.seen = seen; dirty = true end                  -- (zoning, a cutscene: gone at once)
    if now - last_look >= 0.5 then
        last_look = now
        local p = windower.ffxi.get_player()
        local j = p and p.main_job
        if j and j ~= job then job = j; dirty = true; last_ask = -99; press, drag = nil, nil; hide_tip() end
        local vis = visible()
        if vis then
            local c = cfg()
            if c.everyone and now >= quiet_until and now - last_ask > (windower.has_focus and not windower.has_focus() and 30 or 6) then ask(want_ids()) end
            for n, p2 in pairs(peers) do if now - (p2.t or 0) > 100 and c.everyone then peers[n] = nil end end
        end
        local pg = C.panel()
        local g = C.under_sig() .. (vis and cfg().x < 0 and ('|%s,%s'):format(tostring(pg.x), tostring(pg.y)) or '')
        local s = C.st()
        local sig = tostring(vis) .. '|' .. tostring(C.demo()) .. '|' .. g .. '|' .. s.theme .. s.font .. tostring(s.bare) .. tostring(s.border.on) .. s.border.width .. ',' .. s.bg.red .. ',' .. s.bg.alpha .. ',' .. s.border.red
        if vis then
            for _, e in ipairs(items()) do
                local n, by = count(e)
                sig = sig .. ';' .. e.id .. ':' .. n
                for _, b in ipairs(C.BAGS) do if by[b.key] then sig = sig .. ',' .. b.key .. by[b.key] end end
                if by.slips then sig = sig .. ',s' end
            end
        end
        if sig ~= last_sig then last_sig = sig; dirty = true; if tip.id then M.tip_draw() end end
    end
    if dirty and now - (M.drawn or -1) >= 0.02 then dirty = false; M.drawn = now; draw() end
    if align > 0 then align = align - 1; if ui and geo then settle() end end
end
function M.reset()                                                          -- logged out, or the addon stops
    destroy(); hide_tip()
    if tip.o then tip.o:destroy() end
    seen_w = {}
    tip, peers, idx, job, press, drag, dirty, last_sig, last_ask, idx_at = {}, {}, nil, nil, nil, nil, true, '', -99, -99
end
function M.command(a)
    local v = (a[1] or ''):lower()
    local rest = table.concat(a, ' ', 2)
    local s = all()
    if v == '' or v == 'toggle' then M.set(not is_on()); C.msg('Item Box ' .. (is_on() and 'on' or 'off') .. (s.per_job and job and (' for ' .. job) or '') .. '.')
    elseif v == 'on' or v == 'off' then M.set(v == 'on')
    elseif v == 'add' or v == 'remove' then
        if rest == '' then C.msg('//isp items ' .. v .. ' <item name>'); return end
        local id, hits
        local want = rest:lower():gsub('[^%a]', '')
        for _, t in ipairs(TYPES) do if want == t.key or want == t.label:lower():gsub('[^%a]', '') then id = t.key end end
        if not id then id, hits = C.find_item(rest) end
        if not id then C.msg(#hits == 0 and ('No item called "%s".'):format(rest) or ('%d items have "%s" in their name: type more of it, or use Add An Item in the box\'s menu.'):format(#hits, rest)); return end
        local ok
        if v == 'add' then ok = M.add(id) else ok = M.remove(id) end
        C.msg(name_of(id) .. (v == 'add' and (ok and ' is in the Item Box.' or ' was already in the Item Box.') or (ok and ' is out of the Item Box.' or ' wasn\'t in the Item Box.')))
    elseif v == 'types' then
        local t = {}
        for i, q in ipairs(TYPES) do t[i] = q.key end
        C.msg('Item types: ' .. table.concat(t, ', ') .. '   (//isp items add food)')
    elseif v == 'list' then
        local t = {}
        for i, e in ipairs(cfg().items) do t[i] = name_of(e.id) .. ' x' .. (count(e)) end
        C.msg('Item Box' .. (s.per_job and job and (' (' .. job .. ')') or '') .. ': ' .. (#t > 0 and table.concat(t, ', ') or 'empty'))
    elseif v == 'jobs' then
        local w = (a[2] or ''):lower()
        s.per_job = w == 'on' or (w ~= 'off' and not s.per_job)
        changed(); C.msg('Own Item Box settings for each job: ' .. (s.per_job and 'on' or 'off') .. '.')
    elseif v == 'size' and tonumber(a[2]) then cfg().size = math.max(18, math.min(90, math.floor(tonumber(a[2])))); changed()
    else C.msg('//isp items [on|off] | add <item> | remove <item> | types | list | jobs [on|off] | size <18-90>') end
end

function M.setup(env) C = env; return M end
return M

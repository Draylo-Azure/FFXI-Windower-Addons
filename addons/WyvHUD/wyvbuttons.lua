--[[ wyvbuttons.lua - WyvHUD's buttons: Steady Wing, Spirit Link, Restoring Breath, Spirit Surge.
     To the right of the HP % (or in a row under the HUD, with their names), each with its recast; Spirit Surge asks "Sure?" and goes on the second click. While the wyvern's HP is low there is
     also a big Spirit Link button above its name, and a click on its picture does the same.
     With the matching GearSwap (data/core/DRG.lua) Steady Wing and Spirit Surge go through it: wyvern HP gear on first, a wait, then the ability.
     Without it they are simply used. One click is one ability; nothing here is used by itself.
     Load this before the images and texts libraries: it has to see a click before they start dragging the HUD. ]]
local B = {}
local floor, max, min = math.floor, math.max, math.min
local PIC = windower.addon_path .. 'images/'
B.list = {
    {key = 'steady', color = {165, 235, 120}, short = 'SW', id = 70, level = 95, words = {'Steady', 'Wing'}, cmd = 'input /pet "Steady Wing" <me>', gs = 'gs c steady',
        tip = 'Steady Wing\nBarrier: 30% Of Max HP Plus The HP Missing'},
    {key = 'link', color = {120, 205, 255}, short = 'SL', id = 162, level = 25, words = {'Spirit', 'Link'}, cmd = 'input /ja "Spirit Link" <me>', tip = 'Spirit Link\nYour HP Heals Your Wyvern'},
    {key = 'breath', color = {175, 255, 225}, short = 'HP+', id = 239, level = 90, words = {'Restoring', 'Breath'}, cmd = 'input /pet "Restoring Breath" <me>', tip = 'Restoring Breath\nYour Wyvern Heals You With Its Breath'},
    {key = 'surge', color = {255, 215, 110}, short = 'SS', id = 0, level = 1, words = {'Spirit', 'Surge'}, cmd = 'input /ja "Spirit Surge" <me>', gs = 'gs c surge', sure = true,
        tip = 'Spirit Surge\nTwo Clicks. Your Wyvern Is Gone Until It Wears Off'},
}
local by = {}
for _, b in ipairs(B.list) do by[b.key] = b end
local H                                            -- the HUD's side: see B.start
local ui, geo, hover, held = nil, {}, nil, nil
local sure_till, wait_till = 0, {}
local GOLD, GREY, WHITE, RED = {255, 205, 90}, {70, 80, 95}, {235, 235, 235}, {235, 60, 50}

-- does the GearSwap file know these? (only read as text)
local function gearswap_knows()
    local f = io.open(windower.addon_path .. '../GearSwap/data/core/DRG.lua', 'r')
    local s = f and f:read('*a') or ''
    if f then f:close() end
    return s:find('gs c steady', 1, true) ~= nil
end
local function left(b)
    if H.testing() then return b.key == 'breath' and 42 or 0 end
    return (windower.ffxi.get_ability_recasts() or {})[b.id] or 0
end
local function clock(s) s = math.ceil(s); return s >= 60 and ('%d:%02d'):format(floor(s / 60), s % 60) or tostring(s) end
local function sound(n) pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. n .. '.wav') end

function B.use(key)
    local b = by[key]
    if not b then return end
    local p = windower.ffxi.get_player()
    if not H.testing() then
        if not p or p.main_job ~= 'DRG' or p.main_job_level < b.level then return H.msg('You need to be a level ' .. b.level .. ' Dragoon for that.') end
        if p.status ~= 0 and p.status ~= 1 then return H.msg('Not now.') end          -- (down, resting, in a scene)
        if not H.out() then return H.msg('Your wyvern isn\'t out.') end
    end
    local now = os.clock()
    if B.waiting(key) then                         -- its gear is going on: another click calls it off
        wait_till[key] = nil; sound('remove')
        if not H.testing() then windower.send_command(b.gs) end
        return
    end
    local l = left(b)
    if l > 0 then sound('remove'); return H.msg(('%s %s: ready in %s.'):format(b.words[1], b.words[2], clock(l))) end
    if b.gs and B.gs and (B.waiting('steady') or B.waiting('surge')) then return H.msg('One at a time: the other one is on its way.') end
    if b.sure and now > sure_till then sure_till = now + 5; sound('click'); return true end
    sure_till = 0
    sound('click')
    if b.gs and B.gs then wait_till[key] = now + 5 end
    if H.testing() then return end
    windower.send_command(b.gs and B.gs and b.gs or b.cmd)
end
function B.waiting(key) return wait_till[key] and os.clock() < wait_till[key] or false end
function B.sure() return os.clock() < sure_till end

local function inside(g, x, y) return g and x >= g.x and x < g.x + g.w and y >= g.y and y < g.y + g.h end
local function at(x, y)
    for k, g in pairs(geo) do if k ~= 'pic' and inside(g, x, y) then return k end end
end
function B.over(x, y) return H and H.shown() and at(x, y) ~= nil end
windower.register_event('mouse', function(t, x, y, delta, blocked)
    if not H or not H.shown() then hover, held = nil, nil; return end
    if t == 0 then
        hover = not blocked and at(x, y) or nil
        if held and held.pic and (math.abs(x - held.x) > 4 or math.abs(y - held.y) > 4) then held = nil end      -- that's a drag
        return
    end
    if t == 1 then
        if blocked then return end
        local k = at(x, y)
        if k then held = {key = k}; return true end
        if inside(geo.pic, x, y) then held = {pic = true, x = x, y = y} end      -- (dragging the HUD by the picture still works)
    elseif t == 2 and held then
        local h = held
        held = nil
        if h.pic then if geo.pic then B.use('link') end return end
        if at(x, y) == h.key then B.use(h.key == 'low' and geo.low.what or h.key) end
        return true
    end
end)

----------------------------------------------------------------------------- drawing
local images, texts
local function rect()
    local o = images.new({draggable = false})
    o:hide()
    return o
end
local function icon(key)
    local o = images.new({texture = {path = PIC .. key .. '.png', fit = false}, size = {width = 32, height = 32}, draggable = false})
    o:hide()
    return o
end
local function label()
    local o = texts.new('', {text = {font = 'Arial', size = 8, stroke = {width = 2, alpha = 230, red = 0, green = 10, blue = 20}}, bg = {visible = false}, flags = {draggable = false, bold = true}})
    o:hide()
    return {o = o}
end
local function box(o, x, y, w, h, c, a) o:pos(floor(x), floor(y)); o:size(max(1, floor(w)), max(1, floor(h))); o:color(c[1], c[2], c[3]); o:alpha(floor(a)); o:show() end
local function centred(t, s, size, cx, y, c)        -- by its real width, known once Windower has drawn it
    if t.s ~= s or t.size ~= size then t.s, t.size, t.w = s, size, nil; t.o:text(s); t.o:size(size); t.frames = 0 end
    if not t.w then
        t.frames = t.frames + 1
        local w = t.frames > 2 and t.o:extents()
        if w and w > 0 then t.w = w end
    end
    t.o:color(c[1], c[2], c[3])
    t.o:pos(floor(cx - (t.w or #s * size * 0.72) / 2), floor(y))
    t.o:show()
end
local function build()
    ui = {}
    for _, b in ipairs(B.list) do ui[b.key] = {edge = rect(), back = rect(), icon = icon(b.key), one = label(), two = label(), mid = label()} end
    ui.low = {edge = rect(), back = rect(), icon = icon('link'), icon2 = icon('steady'), one = label()}
    ui.tip = texts.new('', {text = {font = 'Arial', size = 9}, bg = {visible = true, alpha = 235, red = 18, green = 20, blue = 28}, padding = 4, flags = {draggable = false, bold = true}})
    ui.tip:hide()
end
local function hide(t) for _, o in pairs(t) do (o.o or o):hide() end end
function B.hide()
    if not ui or ui.off then return end
    ui.off = true
    for _, b in ipairs(B.list) do hide(ui[b.key]) end
    hide(ui.low); ui.tip:hide()
    geo, hover, held = {}, nil, nil
end

-- g: {x, y, w = the row, right = {x, w} where the name is, name_y, pic = {x, y, w, h}}
function B.draw(g, low, now)
    local set, S = H.settings(), H.S
    if not ui then build() end
    ui.off = nil
    local new = {}
    if set.buttons ~= false then
        local under = set.buttons_at == 'under'
        local gap, is, b1, fs = S(8), S(50), max(1, S(2)), max(6, S(10))
        local w = floor((g.w - gap * 3) / 4)
        local long = false
        local x0, y0 = g.x, g.y
        if not under then                          -- right-aligned over the HP bar, beside the HP %
            gap = max(4, S(14))
            is = min(S(30), floor((g.right.w - g.text_w - S(12) - gap * 3) / 4))
            long = g.name_w > g.right.w - is * 4 - gap * 3 - S(8)                      -- (a long name: smaller, and the letters go on the icons)
            if long then is = min(is, S(24)) end
            w, b1 = is, max(1, S(1.5))
            x0, y0 = g.right.x + g.right.w - is * 4 - gap * 3, g.hp_y - is - S(4)
        end
        for i, b in ipairs(B.list) do
            local u = ui[b.key]
            local x, y = x0 + (i - 1) * (w + gap), y0
            local l, wait = left(b), B.waiting(b.key)
            local ask = b.sure and B.sure()
            local on = hover == b.key
            local ix = x + floor((w - is) / 2)
            box(u.edge, ix, y, is, is, ask and RED or wait and GOLD or on and WHITE or GREY, 255)
            box(u.back, ix + b1, y + b1, is - b1 * 2, is - b1 * 2, {16, 18, 26}, 255)
            u.icon:pos(ix + b1, y + b1); u.icon:size(is - b1 * 2, is - b1 * 2)
            u.icon:alpha((ask or wait or l > 0) and 75 or 255); u.icon:show()
            local mid = ask and 'Sure?' or wait and tostring(math.ceil(wait_till[b.key] - now)) or l >= 600 and math.ceil(l / 60) .. 'm' or l > 0 and clock(l) or nil
            if mid then
                local ms = max(6, floor(is * (#mid > 4 and 0.21 or #mid > 2 and 0.27 or 0.34)))
                centred(u.mid, mid, ms, ix + is / 2, y + is / 2 - ms * 0.85, ask and {255, 120, 110} or wait and GOLD or WHITE)
            else u.mid.o:hide() end
            local c = (l > 0 and not wait) and {150, 155, 165} or on and WHITE or {200, 215, 235}
            if under then
                centred(u.one, b.words[1], fs, x + w / 2, y + is + S(1), c)
                centred(u.two, b.words[2], fs, x + w / 2, y + is + S(1) + floor(fs * 1.35), c)
            else                                   -- its letters over it, in its own colour
                local ls = max(8, S(12))
                centred(u.one, b.short, ls, x + w / 2, long and y + is - ls * 1.35 or y - ls * 1.5, (l > 0 and not wait) and {150, 155, 165} or on and WHITE or b.color)
                if long and mid then u.one.o:hide() end
                u.two.o:hide()
            end
            new[b.key] = {x = x, y = y, w = w, h = under and S(80) or is}
            if not under and not long then new[b.key].y, new[b.key].h = y - S(14), is + S(14) end      -- (the letters can be clicked, too)
        end
    else for _, b in ipairs(B.list) do hide(ui[b.key]) end end
    if low and set.low_button ~= false then         -- big, above the name: Spirit Link; while that isn't ready, Steady Wing if it is
        local u, what = ui.low, 'link'
        if left(by.link) > 0 and (left(by.steady) <= 0 or B.waiting('steady')) then what = 'steady' end
        local l, wait = left(by[what]), B.waiting(what)
        local pulse = (math.sin(now * 7) + 1) / 2
        local h = S(44)
        local x, y, w = g.right.x, g.name_y - h - S(6), g.right.w
        local b1 = max(1, S(2))
        local ready = l <= 0
        box(u.edge, x, y, w, h, hover == 'low' and WHITE or ready and {255, 90, 70} or GREY, 255)
        box(u.back, x + b1, y + b1, w - b1 * 2, h - b1 * 2, ready and {floor(110 + 70 * pulse), 24, 22} or {40, 42, 50}, 245)
        local is = h - S(10)
        local pic, other = what == 'link' and u.icon or u.icon2, what == 'link' and u.icon2 or u.icon
        other:hide()
        pic:pos(x + S(6), y + S(5)); pic:size(is, is); pic:alpha(ready and 255 or 90); pic:show()
        local name = by[what].words[1] .. ' ' .. by[what].words[2]
        local fs = max(7, S(16))
        centred(u.one, wait and name .. ' ' .. math.ceil(wait_till[what] - now) or ready and name or name .. ' ' .. clock(l), fs, x + S(6) + is + (w - S(12) - is) / 2, y + h / 2 - fs * 0.85, ready and WHITE or {170, 170, 175})
        new.low = {x = x, y = y, w = w, h = h, what = what}
    else hide(ui.low) end
    if low then new.pic = g.pic end
    geo = new
    if hover and not geo[hover] then hover = nil end
    local tb = hover and by[hover == 'low' and geo.low.what or hover]
    if tb and set.tips ~= false then
        local words = tb.tip .. (tb.gs and B.gs and '\nWyvern HP Gear Goes On First, 5 Seconds' or '')
        if ui.tip_s ~= words then ui.tip_s = words; ui.tip:text(' ' .. words:gsub('\n', ' \n ') .. ' ') end
        local tw, th = ui.tip:extents()
        local sw = windower.get_windower_settings()
        tw, th = tw and tw > 0 and tw or 260, th and th > 0 and th or 50
        local ty = g.y + (set.buttons_at == 'under' and S(86) or 0)
        if ty + th > sw.ui_y_res then ty = g.top - th - S(56) end
        ui.tip:pos(floor(max(0, min(g.x, sw.ui_x_res - tw - 4))), floor(ty)); ui.tip:show()
    else ui.tip:hide(); ui.tip_s = nil end
end
-- anything on it moving by itself? (then it is drawn again)
function B.key(now)
    local k = {tostring(hover), tostring(B.sure())}
    for _, b in ipairs(B.list) do k[#k + 1] = B.waiting(b.key) and 'w' .. math.ceil(wait_till[b.key] - now) or math.ceil(left(b)) end
    return table.concat(k, ',')
end
function B.start(hud)
    H, images, texts = hud, require('images'), require('texts')
    B.gs = gearswap_knows()
end
return B

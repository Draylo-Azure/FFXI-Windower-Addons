--[[
Based on SMN-HUD, Copyright © 2025, Nalfey of Asura. All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
      notice, this list of conditions and the following disclaimer in the
      documentation and/or other materials provided with the distribution.
    * Neither the name of smn_hud nor the
      names of its contributors may be used to endorse or promote products
      derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL Nalfey BE LIABLE FOR ANY
DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
]]

_addon.name     = 'WyvHUD'
_addon.author   = 'Draylo (based on SMN-HUD by Nalfey)'
_addon.version  = '2.3.2'
_addon.commands = {'wyvhud', 'wyv'}
local BUTTONS = require('wyvbuttons')      -- (first: it sees a click before the libraries start a drag)
pcall(require, 'easel')      -- draws this addon's texts and pictures on the graphics card (//easel off wyvhud: Windower draws them)
require('updatecheck')                          -- says when a newer version is out (//<command> updates off: don't)

--[[
  Dragoon wyvern HUD: a picture of your wyvern with large HP and TP bars.
  Shows only while you're DRG (main job) and your wyvern is out.

  Put a picture of the wyvern at  addons/wyvhud/images/wyvern.png
  (any square PNG; it is scaled to the image size setting).
  Optional: images/wyvern_low.png is shown instead while HP is low, and images/wyvern_glow.png
  is the glow around it (the shape in white, blurred, with a quarter of its size to spare on each side).

  Each character has its own settings file (data/<character>.xml), so six boxes never
  overwrite each other.

  Commands
    Drag the HUD anywhere: click and hold on the picture, the name or the bars.

    //wyv test         show/hide the HUD with sample values so you can place it
    //wyv tp           show/hide the TP bar (saved per character)
    //wyv size <n>     scale the whole HUD (1 = default, 1.5 = 50% bigger)
    //wyv color r g b  change the name colour (default 150 200 255)
    //wyv learn        remember the pet that's out now as your wyvern (normally automatic)
    //wyv warn <n>     flash a red LOW HP warning at or below n% (default 25, 0 = off)
    //wyv warnlook glow|box   how it looks: the wyvern glows red (default), or the old red square
    //wyv line on|off  while HP is low, a red line in the game from you to your wyvern (default on)
    //wyv buttons right|under|off   Steady Wing, Spirit Link, Restoring Breath, Spirit Surge: small, to the right of the HP % (default),
                              or a row with their names under the HUD
    //wyv lowbutton on|off    at low HP, a big button above the wyvern's name (a click on the picture does the same)
    //wyv steady | link | breath | surge     the same as clicking one, for a macro or a key (surge: twice)
    //wyv save         save the position now (also saved on logout/unload)
    //wyv reset        move it back to the default position
]]

local config  = require('config')
local texts   = require('texts')
local images  = require('images')
local packets = require('packets')

-- (Dec 26) Every server message is handed to every addon that listens for them, and each one costs a little time.
-- Gear swaps bring 150-230 messages per cast, so this addon only listens while it has something to do.
local LISTEN = {fns = {}, ids = nil}
local function listen_add(f) LISTEN.fns[#LISTEN.fns + 1] = f end
local function listen(on)
    if on and not LISTEN.ids then
        LISTEN.ids = {}
        for _, f in ipairs(LISTEN.fns) do LISTEN.ids[#LISTEN.ids + 1] = windower.register_event('incoming chunk', f) end
    elseif not on and LISTEN.ids then
        for _, id in ipairs(LISTEN.ids) do windower.unregister_event(id) end
        LISTEN.ids = nil
    end
end
local res     = require('resources')
local LINE    = require('wyvline')        -- the in-game line (renderer from TargetLines, credited there)

local defaults = {
    pos   = {x = 300, y = 300},
    scale = 1,
    show_tp = true,
    warn_at = 25,
    warn_look = 'glow',   -- or 'box'
    line = true,          -- low HP: a red line in the game from you to the wyvern
    buttons = true,
    buttons_at = 'right', -- of the HP %, or 'under' the HUD
    low_button = true,    -- low HP: the big one above the name
    wyvern_name = '',     -- learned from Call Wyvern; HUD only shows for this pet
    name_color = {red = 150, green = 200, blue = 255},   -- light blue, like pet names in game
}
local own = require('charsettings')
local settings_changed          -- defined further down
local settings
settings = own.start(defaults, function(s) settings = s; settings_changed() end)

local IMAGE_PATH = windower.addon_path .. 'images/wyvern.png'
local has_image  = windower.file_exists(IMAGE_PATH)
-- Optional second picture shown while the low HP warning is up (e.g. a resting wyvern)
local LOW_PATH   = windower.addon_path .. 'images/wyvern_low.png'
local has_low    = has_image and windower.file_exists(LOW_PATH)
local showing_low = false

-- Base sizes (multiplied by settings.scale)
local BASE = {
    img      = 128,   -- picture size
    gap      = 12,    -- space between picture and bars
    bar_w    = 260,
    bar_h    = 18,
    name_h   = 30,    -- room for the name above the bars
    row_h    = 46,    -- distance between the HP row and the TP row
    font     = 16,
    name_font= 18,
}

-- the bars are a little longer with the buttons beside the HP %, so those have room to breathe
local function bar_width() return BASE.bar_w + (settings.buttons ~= false and settings.buttons_at ~= 'under' and 44 or 0) end

---------------------------------------------------------------- UI objects
local function S(v) return math.floor(v * settings.scale + 0.5) end

local name_text = texts.new('', {
    text  = {font = 'Lucida Console', size = BASE.name_font,
             stroke = {width = 2, alpha = 255, red = 0, green = 38, blue = 62}},
    bg    = {visible = false},
    flags = {draggable = false, bold = true},
})

local function new_label()
    return texts.new('', {
        text  = {font = 'Lucida Console', size = BASE.font,
                 stroke = {width = 2, alpha = 255, red = 0, green = 38, blue = 62}},
        bg    = {visible = false},
        flags = {draggable = false, bold = true},
    })
end
local hp_label, tp_label = new_label(), new_label()

-- Low HP: a soft red glow behind the picture, in the wyvern's own shape
local GLOW_PATH = windower.addon_path .. 'images/wyvern_glow.png'
local glow = has_low and windower.file_exists(GLOW_PATH) and images.new({
    texture = {path = GLOW_PATH, fit = false},
    size = {width = BASE.img * 1.5, height = BASE.img * 1.5},
    draggable = false,
}) or nil
if glow then glow:color(255, 40, 30); glow:hide() end

local portrait = has_image and images.new({
    texture = {path = IMAGE_PATH, fit = false},
    size = {width = BASE.img, height = BASE.img},
    draggable = false,
}) or nil

-- A bar = dark background + coloured fill + thin 1000-TP markers (TP only)
local function new_rect(r, g, b, a)
    local im = images.new({draggable = false})
    im:color(r, g, b)
    im:alpha(a)
    return im
end

local bars = {
    hp = {bg = new_rect(20, 20, 30, 200), fg = new_rect(255, 149, 151, 255), cur = 0, target = 0},
    tp = {bg = new_rect(20, 20, 30, 200), fg = new_rect(142, 180, 249, 255), cur = 0, target = 0},
}
local tp_marks = {new_rect(255, 255, 255, 140), new_rect(255, 255, 255, 140)}

-- Low HP warning: red pulse over the picture + flashing text
local warn_tint = new_rect(255, 0, 0, 0)
local warn_text = texts.new('LOW HP!', {
    text  = {font = 'Lucida Console', size = 20, red = 255, green = 60, blue = 60,
             stroke = {width = 3, alpha = 255, red = 40, green = 0, blue = 0}},
    bg    = {visible = false},
    flags = {draggable = false, bold = true},
})
warn_tint:hide(); warn_text:hide()
local warned = false   -- chat alert already sent for this drop

-- Invisible drag handle covering the whole HUD. Everything else is placed
-- relative to it, so dragging anywhere on the HUD moves all of it.
local anchor = images.new({
    pos = {x = settings.pos.x, y = settings.pos.y},
    color = {alpha = 1, red = 255, green = 255, blue = 255},
    draggable = true,
})

local function hud_size()
    local img = has_image and S(BASE.img) or 0
    local gap = has_image and S(BASE.gap) or 0
    local w = img + gap + S(bar_width())
    local rows_h = S(BASE.name_h) + S(18) + (settings.show_tp and S(BASE.row_h) or 0) + S(BASE.bar_h)
    local h = math.max(img, rows_h)
    return w, h
end

---------------------------------------------------------------- state
local hpp, tp, wyv_name = 0, 0, 'Wyvern'
local wyv_id                  -- the wyvern that's out
local shown, testing = false, false

local function hp_color(p)
    if p > 75 then return 240, 255, 255
    elseif p > 50 then return 243, 243, 124
    elseif p > 25 then return 248, 186, 128
    else return 252, 129, 130 end
end

local function tp_fill_color(v)
    if v >= 3000 then return 255, 215, 90
    elseif v >= 1000 then return 80, 180, 250
    else return 142, 180, 249 end
end

local all_objects = {name_text, hp_label, tp_label}

local reddened = false
local function warning_off()
    warn_tint:hide(); warn_text:hide()
    if glow then glow:hide() end
    if reddened then reddened = false; portrait:color(255, 255, 255) end
end

local function swap_picture(low)
    if not has_low or low == showing_low then return end
    showing_low = low
    portrait:path(low and LOW_PATH or IMAGE_PATH)
end

BUTTONS.start({settings = function() return settings end, S = function(v) return S(v) end, shown = function() return shown end, testing = function() return testing end,
    out = function() return wyv_id ~= nil end, msg = function(t) windower.add_to_chat(207, '[WyvHUD] ' .. t) end})
local last_key = nil          -- what the HUD showed last frame (see prerender)
local function set_visible(v)
    shown = v
    last_key = nil
    if not v then warning_off(); swap_picture(false); BUTTONS.hide() end
    if v then anchor:show() else anchor:hide() end
    local tpv = v and settings.show_tp
    name_text:visible(v); hp_label:visible(v); tp_label:visible(tpv)
    if portrait then portrait:visible(v) end
    bars.hp.bg:visible(v); bars.hp.fg:visible(v)
    bars.tp.bg:visible(tpv); bars.tp.fg:visible(tpv)
    for _, m in ipairs(tp_marks) do m:visible(tpv) end
end

local BGEO                  -- where the buttons go
-- Lay everything out relative to the (draggable) name text.
local function layout()
    local ax, ay = anchor:pos()
    local w, h = hud_size()
    anchor:size(w, h)
    anchor:alpha(testing and 50 or 1)       -- faint outline while placing it
    local img = has_image and S(BASE.img) or 0
    local gap = has_image and S(BASE.gap) or 0
    if portrait then
        portrait:pos(ax, ay)
        portrait:size(img, img)
    end
    local x0, y0 = ax + img + gap, ay      -- name and bars to the right of the picture
    local bw, bh = S(bar_width()), S(BASE.bar_h)
    local hp_y = y0 + S(BASE.name_h) + S(18)
    if not settings.show_tp and has_image then
        -- TP bar hidden: drop the HP bar to the bottom edge of the picture,
        -- and the name with it (same spacing as the normal layout).
        hp_y = math.max(hp_y, ay + img - bh)
    end
    name_text:pos(x0, hp_y - S(BASE.name_h) - S(18))
    local rows = {
        {bar = bars.hp, label = hp_label, y = hp_y},
        {bar = bars.tp, label = tp_label, y = y0 + S(BASE.name_h) + S(18) + S(BASE.row_h)},
    }
    for _, r in ipairs(rows) do
        r.label:pos(x0, r.y - S(BASE.font) - S(8))
        r.bar.bg:pos(x0, r.y);  r.bar.bg:size(bw, bh)
        r.bar.fg:pos(x0, r.y);  r.bar.fg:size(math.floor(bw * r.bar.cur + 0.5), bh)
    end
    local w2, h2 = hud_size()
    BGEO = {x = ax, y = ay + h2 + S(10), w = w2, top = ay, right = {x = x0, w = bw}, name_y = hp_y - S(BASE.name_h) - S(18), hp_y = hp_y, name_w = #tostring(wyv_name) * S(BASE.name_font) * 0.88, text_w = 8 * S(BASE.font) * 0.88, pic = has_image and {x = ax, y = ay, w = img, h = img} or nil}
    -- markers at 1000 and 2000 TP
    for i, m in ipairs(tp_marks) do
        m:pos(x0 + math.floor(bw * i / 3), rows[2].y)
        m:size(math.max(1, S(2)), bh)
    end

    name_text:size(S(BASE.name_font))
    hp_label:size(S(BASE.font))
    tp_label:size(S(BASE.font))
end

local function refresh_text()
    name_text:text(wyv_name)
    local nc = settings.name_color
    name_text:color(nc.red, nc.green, nc.blue)
    local r, g, b = hp_color(hpp)
    hp_label:text(('HP  %3d%%'):format(hpp))
    hp_label:color(r, g, b)
    tp_label:text(('TP  %4d'):format(tp))
    if tp >= 1000 then tp_label:color(80, 180, 250) else tp_label:color(240, 255, 255) end
    bars.tp.fg:color(tp_fill_color(tp))
end

local function save()
    if not own.ready() then return end
    local x, y = anchor:pos()
    settings.pos.x, settings.pos.y = x, y
    own.save()
end

---------------------------------------------------------------- data
local function is_drg()
    local p = windower.ffxi.get_player()
    return p and p.main_job == 'DRG'
end

-- Pets that are never the wyvern (DRG/SMN avatars and spirits).
local NOT_WYVERN = {}
for _, n in ipairs({'Carbuncle','Cait Sith','Ifrit','Shiva','Garuda','Titan','Ramuh','Leviathan',
        'Fenrir','Diabolos','Siren','Atomos','Alexander','Odin','Phoenix','Light Spirit','Fire Spirit',
        'Ice Spirit','Air Spirit','Earth Spirit','Thunder Spirit','Water Spirit','Dark Spirit'}) do
    NOT_WYVERN[n] = true
end

local function is_my_wyvern(pet)
    if settings.wyvern_name ~= '' then return pet.name == settings.wyvern_name end
    -- Not learned yet: accept anything that isn't obviously another kind of pet.
    return not NOT_WYVERN[pet.name] and not (pet.name or ''):find('Familiar', 1, true)
end

local function learn_wyvern(quiet)
    local pet = windower.ffxi.get_mob_by_target('pet')
    if not pet or not pet.name then
        if not quiet then windower.add_to_chat(207, '[WyvHUD] No pet out to learn.') end
        return
    end
    if settings.wyvern_name ~= pet.name then
        settings.wyvern_name = pet.name
        own.save()
        windower.add_to_chat(207, '[WyvHUD] Your wyvern is ' .. pet.name .. ' - the HUD will only show for it.')
    end
end

-- Learn the wyvern's name automatically whenever you use Call Wyvern.
windower.register_event('action', function(act)
    local me = windower.ffxi.get_player()
    if not me or act.actor_id ~= me.id or act.category ~= 6 then return end
    local ja = res.job_abilities[act.param]
    if ja and ja.en == 'Call Wyvern' then
        coroutine.schedule(function() learn_wyvern(true) end, 3)
    end
end)

local function poll()
    if testing then return end
    local pet = is_drg() and windower.ffxi.get_mob_by_target('pet')
    if pet and not is_my_wyvern(pet) then pet = nil end
    if not pet or (pet.hpp or 0) == 0 then
        if shown then set_visible(false) end
        hpp, tp, wyv_id = 0, 0, nil
        return
    end
    wyv_name, wyv_id = pet.name or 'Wyvern', pet.id
    hpp = pet.hpp or hpp
    if pet.tp and pet.tp > 0 then tp = pet.tp end   -- packets below are the main TP source
    if not shown then
        bars.hp.cur, bars.tp.cur = hpp / 100, math.min(tp, 3000) / 3000
        set_visible(true)
    end
end

-- Pet status packets (same approach as SMN-HUD): carry the pet's HP% and TP.
listen_add(function(id, data)
    if testing or (id ~= 0x067 and id ~= 0x068) then return end
    local pk = packets.parse('incoming', data)
    if not pk or pk['Message Type'] ~= 0x04 then return end
    local pet_idx, own_idx = pk['Pet Index'], pk['Owner Index']
    if id == 0x067 then pet_idx, own_idx = own_idx, pet_idx end
    local me = windower.ffxi.get_player()
    if not me or own_idx ~= me.index or pet_idx == 0 then return end
    if pk['Current HP%'] then hpp = pk['Current HP%'] end
    if pk['Pet TP'] and pk['Pet TP'] >= 0 then tp = pk['Pet TP'] end
end)

---------------------------------------------------------------- render loop
local function update_warning()
    local low = settings.warn_at > 0 and hpp > 0 and hpp <= settings.warn_at
    swap_picture(low)
    if not low then
        warning_off()
        if hpp > settings.warn_at + 10 then warned = false end
        return
    end
    if not warned and not testing then
        warned = true
        windower.add_to_chat(167, ('[WyvHUD] %s is at %d%% HP!'):format(wyv_name, hpp))
    end
    local pulse = (math.sin(os.clock() * 7) + 1) / 2          -- 0..1, ~1 flash per second
    local ax, ay = anchor:pos()
    local img = has_image and S(BASE.img) or 0
    local fs  = S(20)
    warn_text:size(fs)
    local tw = math.floor(7 * fs * 0.62)                       -- approx width of "LOW HP!"
    local real = warn_text.extents and warn_text:extents()      -- the real width, once it has been drawn
    if real and real > 0 then tw = real end
    if has_image then
        if settings.warn_look == 'box' then
            if glow then glow:hide() end
            if reddened then reddened = false; portrait:color(255, 255, 255) end
            warn_tint:pos(ax, ay); warn_tint:size(img, img)
            warn_tint:alpha(math.floor(30 + 70 * pulse)); warn_tint:show()
        else                                                   -- the wyvern itself turns red, with a glow around it
            warn_tint:hide()
            local k = math.floor(255 - 130 * pulse)
            portrait:color(255, k, k); reddened = true
            if glow then
                glow:pos(ax - math.floor(img / 4), ay - math.floor(img / 4)); glow:size(math.floor(img * 1.5), math.floor(img * 1.5))
                glow:alpha(math.floor(60 + 170 * pulse)); glow:show()
            end
        end
        -- the resting picture is empty at the top: the words go there, not over the wyvern
        local ty = has_low and math.floor(img * 0.13 - fs * 0.5) or math.floor((img - fs) / 2)
        warn_text:pos(ax + math.floor((img - tw) / 2), ay + ty)
    else
        warn_tint:hide()
        warn_text:pos(ax, ay - fs - S(10))                     -- no picture: above the HUD
    end
    warn_text:alpha(math.floor(120 + 135 * pulse))
    warn_text:show()
end

local frame = 0
local last_ax, last_ay, moved_at = nil, nil, nil
local last_bkey, settle_till = nil, 0
windower.register_event('prerender', function()
    frame = frame + 1
    if shown then
        local ax, ay = anchor:pos()
        if ax ~= last_ax or ay ~= last_ay then
            if last_ax then moved_at = os.clock() end
            last_ax, last_ay = ax, ay
        elseif moved_at and os.clock() - moved_at > 1 then
            moved_at = nil
            save()                              -- auto-save 1s after you stop dragging
        end
    end
    if frame % 6 == 0 then
        poll()
        if testing then                         -- the sample HP, but a real wyvern if one is out
            local pet = is_drg() and windower.ffxi.get_mob_by_target('pet')
            wyv_id = pet and is_my_wyvern(pet) and pet.id or nil
        end
    end
    LINE.set(settings.line ~= false and wyv_id and settings.warn_at > 0 and hpp > 0 and hpp <= settings.warn_at and wyv_id or nil)
    LINE.tick()
    if testing then hpp = 100 - math.floor((os.clock() * 10) % 92) end   -- sweep 100% -> 9%
    if not shown then return end

    bars.hp.target = math.max(0, math.min(100, hpp)) / 100
    bars.tp.target = math.max(0, math.min(3000, tp)) / 3000
    for _, b in pairs(bars) do
        local d = b.target - b.cur
        if math.abs(d) > 0.001 then b.cur = b.cur + d * 0.15 else b.cur = b.target end
    end
    -- redraw only when something shown changed (bars still sliding, numbers, position, size...);
    -- doing it every frame cost frame rate for nothing. The LOW HP pulse still animates every frame.
    local ax, ay = anchor:pos()
    local nc = settings.name_color
    local key = table.concat({tostring(wyv_name), hpp, tp, bars.hp.cur, bars.tp.cur, ax or 0, ay or 0,
        settings.scale, bar_width(), tostring(settings.show_tp), tostring(testing), nc.red, nc.green, nc.blue}, ',')
    local changed = key ~= last_key
    if changed then last_key = key; refresh_text(); layout() end
    local low = settings.warn_at > 0 and hpp > 0 and hpp <= settings.warn_at
    if changed or low then update_warning() end
    local now = os.clock()
    local bkey = BUTTONS.key(now)
    if changed or low or bkey ~= last_bkey or now < settle_till then
        if changed or bkey ~= last_bkey then settle_till = now + 0.5 end       -- (a few more, for the words' real widths)
        last_bkey = bkey
        BUTTONS.draw(BGEO, low, now)
    end
end)

---------------------------------------------------------------- events/commands
local function msg(t) windower.add_to_chat(207, '[WyvHUD] ' .. t) end

-- Ctrl + mouse wheel over the HUD resizes it (5% a notch); a plain wheel still zooms the camera.
-- Each game window only sees its own mouse and keyboard, so only the window you scroll in changes.
local ctrl_down = false
windower.register_event('keyboard', function(dik, down)
    if dik == 29 or dik == 157 then ctrl_down = down end
end)
windower.register_event('mouse', function(type, x, y, delta, blocked)
    if blocked or type ~= 10 or not ctrl_down or not anchor:visible() then return end
    local ax, ay = anchor:pos()
    local w, h = hud_size()
    if (x < ax or y < ay or x > ax + w or y > ay + h) and not BUTTONS.over(x, y) then return end
    local n = settings.scale + (delta > 0 and 0.05 or -0.05)
    n = math.floor(math.max(0.5, math.min(3, n)) * 100 + 0.5) / 100
    if n ~= settings.scale then settings.scale = n; save(); layout() end
    return true
end)

windower.register_event('load', function()
    if not has_image then
        msg('No picture found - put a PNG at ' .. IMAGE_PATH .. ' and //lua reload wyvhud.')
    end
end)
-- (2.0.3) only a DRG has a wyvern: listen to the server only then
local function listen_job()
    local p = windower.ffxi.get_player()
    listen(p ~= nil and p.main_job == 'DRG')
end
windower.register_event('job change', 'zone change', function() coroutine.schedule(poll, 2); coroutine.schedule(listen_job, 2) end)
windower.register_event('login', function() coroutine.schedule(listen_job, 3) end)
windower.register_event('load', function() if windower.ffxi.get_info().logged_in then listen_job() end end)
windower.register_event('logout', function() save(); own.release() end)
-- another character's settings were loaded: move the HUD to where that character has it
settings_changed = function()
    anchor:pos(settings.pos.x, settings.pos.y)
    last_ax, last_ay, moved_at = settings.pos.x, settings.pos.y, nil
    set_visible(shown)
end
windower.register_event('unload', function() save(); LINE.stop() end)
windower.register_event('zone change', 'logout', function() wyv_id = nil; LINE.set(nil) end)

windower.register_event('addon command', function(cmd, word, ...)      -- (not called arg: with a ... after it, Lua 5.1 empties a name like that)
    if require('updatecheck').command(cmd, word) then return end
    cmd = (cmd or 'help'):lower()
    if cmd == 'test' then
        testing = not testing
        if testing then
            wyv_name, hpp, tp = 'Wyvern', 72, 1450
            bars.hp.cur, bars.tp.cur = 0, 0
            set_visible(true)
            msg('Test mode on - drag the HUD where you want it, //wyv test again to finish.')
        else
            save()
            set_visible(false)
            hpp, tp = 0, 0
            poll()
            msg('Test mode off, position saved.')
        end
    elseif cmd == 'tp' then
        settings.show_tp = not settings.show_tp
        save()
        set_visible(shown)
        msg('TP bar ' .. (settings.show_tp and 'shown.' or 'hidden.'))
    elseif cmd == 'color' or cmd == 'colour' then
        local g, b = ...
        local r = tonumber(word); g = tonumber(g); b = tonumber(b)
        if not (r and g and b) then
            local nc = settings.name_color
            return msg(('Usage: //wyv color <r> <g> <b>  (0-255, now %d %d %d)'):format(nc.red, nc.green, nc.blue))
        end
        local function c(v) return math.max(0, math.min(255, math.floor(v))) end
        settings.name_color = {red = c(r), green = c(g), blue = c(b)}
        save()
        msg(('Name colour set to %d %d %d.'):format(c(r), c(g), c(b)))
    elseif cmd == 'learn' then
        if not is_drg() then return msg('Switch to DRG with your wyvern out first.') end
        learn_wyvern(false)
    elseif cmd == 'warn' then
        local n = tonumber(word)
        if not n or n < 0 or n > 99 then
            return msg('Usage: //wyv warn <0-99>  (now ' .. settings.warn_at .. '%, 0 = off)')
        end
        settings.warn_at = math.floor(n)
        save()
        msg(settings.warn_at == 0 and 'Low HP warning off.' or ('Low HP warning at ' .. settings.warn_at .. '% or below.'))
    elseif cmd == 'warnlook' then
        local how = (word or ''):lower()
        if how ~= 'glow' and how ~= 'box' then return msg('Usage: //wyv warnlook glow|box  (now ' .. settings.warn_look .. ')') end
        settings.warn_look = how
        save()
        msg(how == 'box' and 'Low HP: the red square.' or 'Low HP: the wyvern glows red.')
    elseif cmd == 'line' then
        local how = (word or ''):lower()
        if how == 'on' or how == 'off' then settings.line = how == 'on' else settings.line = settings.line == false end
        save()
        if settings.line and not LINE.available() then msg('The in-game line can\'t be drawn: ' .. tostring(LINE.error()))
        else msg('Low HP: the red line to your wyvern is ' .. (settings.line and 'on.' or 'off.')) end
    elseif cmd == 'buttons' or cmd == 'lowbutton' then
        local k = cmd == 'buttons' and 'buttons' or 'low_button'
        local how = (word or ''):lower()
        if k == 'buttons' and (how == 'right' or how == 'under') then
            settings.buttons, settings.buttons_at = true, how
            save(); last_key = nil
            return msg('The buttons are ' .. (how == 'right' and 'to the right of the HP.' or 'under the HUD.'))
        end
        if how == 'on' or how == 'off' then settings[k] = how == 'on' else settings[k] = settings[k] == false end
        save(); last_key = nil
        msg((k == 'buttons' and 'The buttons are ' or 'The big button at low HP is ') .. (settings[k] and 'on.' or 'off.'))
    elseif cmd == 'steady' or cmd == 'link' or cmd == 'breath' or cmd == 'surge' then
        if BUTTONS.use(cmd) then msg('Spirit Surge: sure? The same again within 5 seconds uses it.') end
    elseif cmd == 'size' then
        local n = tonumber(word)
        if not n or n < 0.5 or n > 3 then return msg('Usage: //wyv size <0.5-3>, or hold Ctrl and scroll the wheel over the HUD  (now ' .. settings.scale .. ')') end
        settings.scale = n
        save()
        msg('Size set to ' .. n .. '.')
    elseif cmd == 'save' then
        save(); msg('Position saved.')
    elseif cmd == 'reset' then
        anchor:pos(defaults.pos.x, defaults.pos.y)
        save(); msg('Position reset.')
    else
        msg('//wyv test | tp | learn | warn <n> | warnlook glow/box | line on/off | buttons right/under/off | lowbutton on/off | steady | link | breath | surge | size <n> | color <r> <g> <b> | save | reset')
    end
end)

-- segpop.lua - the //seg pop box for Segments.
-- Lists the Notorious Monsters you can pop in this Sheol, the item each one takes,
-- how many you have (inventory + satchel/sack/case) and how many it needs. Clicking one
-- (or //seg pop <name>) moves the items into your inventory if they're elsewhere and trades
-- them to the numbered Ethereal Junction or ??? you're standing next to. It doesn't need to be targeted:
-- the nearest one within 6 yalms is used.
--
-- How many items an NM takes goes down the more you've killed it, and the game doesn't say
-- the number. So the first time, it trades the floor's starting amount; if the junction
-- won't take that, one less, and so on. Whatever works is remembered (per character, per NM)
-- and tried first next time.
--
-- Only the window you click or type in does anything.

local texts = require('texts')
local P = {}
local packets
local ctx                         -- set by P.init: data(), save(), msg(), sheol(), floor(), active()

---------------------------------------------------------------- the NMs (BG Wiki, Category:Odyssey)
P.NMS = {
    A = {
        {'Aegypius', 'Lesser Bird', "Abyssdiver's Feather"},
        {'Ailuros', 'Coeurl', "Voso's Hide"},
        {'Brachys', 'Crab', "Arthro's Shell"},
        {'Cynara', 'Sabotender', "Veloz's Needle"},
        {'Damysus', 'Goobbue', "Joyous's Moss"},
        {'Dione', 'Flytrap', "Orcfeltrap's Leaf"},
        {'Eurytus', 'Goobbue', "Heiligtum's Moss"},
        {'Gloios', 'Slime', "Garbage Gel's Mucus"},
        {'Harpe', 'Evil Weapon', "Malatrix's Shard"},
        {'Kusarikku', 'Bugard', "Immanibugard's Hide"},
        {'Leucippe', 'Bat', "Tiyanak's Fang"},
        {'Megaera', 'Cockatrice', "Warblade's Hide"},
        {'Physis', 'Morbol', "Samantha's Vine"},
        {'Ptelea', 'Treant', "Mender's Log"},
        {'Salmandra', 'Eft', "Intuila's Hide"},
        {'Tipuli', 'Fly', "Imperator's Wing"},
    },
    B = {
        {'Akidu', 'Fly', "Vermillion Fishfly's Wing"},
        {'Allergorhai', 'Worm', "Chunk of Specter's Ore"},
        {'Apollinaris VII-II', 'Antica', "Centurio's Armor"},
        {'Azdaha', 'Wyvern', "Coca's Wing"},
        {'Bendigeidfran', 'Golem', "Largantua's Shard"},
        {'Bes', 'Hecteyes', "Azrael's Eye"},
        {'Chelamma', 'Scorpion', "Mephitas's Claw"},
        {'Chnubis', 'Manticore', "Glazemane's Fang"},
        {'Count Malefis', 'Vampyr', "Vidmapire's Claw"},
        {'Fleet-footed Lokberry', 'Tonberry', "Clawberry's Coat"},
        {'Fornax', 'Cluster', "Volatile Cluster's Ash"},
        {'Gandji', 'Greater Bird', "Arke's Wing"},
        {'Gravehaunter', 'Corse', "Muut's Vestment"},
        {'Ishum', 'Bomb', "Grand Grenade's Ash"},
        {'Kuk', 'Dark Dragon', "Beist's Blood"},
        {'Langmeidong', 'Greater Bird', "Vedrfolnir's Wing"},
        {'Man-kheper-re', 'Beetle', "Lumber Jill's Spittle"},
        {'Maverick Maude', 'Morbol', "Celine's Vine"},
        {'Nerites', 'Crab', "Ayapec's Shell"},
        {'Ptesan Wi', 'Buffalo', "Camahueto's Fur"},
        {'Shara', 'Evil Weapon', "Douma's Shard"},
        {'Simir', 'Colibri', "Mhuufya's Beak"},
        {'Spyrysyon', 'Fomor', 'Ethereal Incense'},
        {'Tabitjet', 'Scorpion', "Uropygid's Needle"},
        {'Taniwha', 'Sea Monk', "Bakunawa's Ink"},
        {'Tripix', 'Goblin', "Bambrox's Shawl"},
        {'Zacatzontli', 'Greater Bird', "Strix's Tailfeather"},
    },
    C = {
        {'Asena', 'Cerberus', "Sarama's Hide"},
        {'Bygul', 'Khimaira', "Shedu's Mane"},
        {'Chaos Steward', 'Dvergr', "Tumult's Blood"},
        {'Dabbat al-Ard', 'Behemoth', "Sovereign's Hide"},
        {'Kurmajara', 'Adamantoise', "Tolba's Shell"},
        {'Lotanu', 'Wyrm', "Hidhaegg's Scale"},
        {'Wayra Tata', 'Hydra', "Thu'ban's Scale"},
    },
}
-- items an NM takes on each floor before any discount
P.START = {A = {1, 3, 5, 10, 15, 20, 25}, B = {1, 3, 5, 10, 15, 20}, C = {1, 3, 5, 10}}
-- words people use for a family that isn't the family's name
local ALIAS = {dragon = {'Wyrm', 'Dark Dragon', 'Wyvern'}, dog = {'Cerberus'}, turtle = {'Adamantoise'},
               behe = {'Behemoth'}, bird = {'Lesser Bird', 'Greater Bird'}, cactus = {'Sabotender'}}

local BAGS = {0, 5, 6, 7}        -- inventory, satchel, sack, case
local BAG_NAME = {[0] = 'inventory', [5] = 'satchel', [6] = 'sack', [7] = 'case'}

---------------------------------------------------------------- item ids
local item_ids = {}               -- [item name lower] = {id, id ...}
local function norm(s)
    local r = (s or ''):lower():gsub('^chunk of ', ''):gsub('^pinch of ', ''):gsub('^a ', ''):gsub("[%s'%.%-]", '')
    return r                     -- just the text (gsub also returns a count)
end
local name_index = nil            -- [normalised name] = {ids}, built once
local function ids_for(name)
    local key = name:lower()
    if item_ids[key] then return item_ids[key] end
    local res = require('resources')
    if not name_index then
        name_index = {}
        for id, it in pairs(res.items) do
            for _, n in ipairs({norm(it.en), norm(it.enl)}) do
                if n ~= '' then
                    name_index[n] = name_index[n] or {}
                    local t = name_index[n]
                    if t[#t] ~= id then t[#t + 1] = id end
                end
            end
        end
    end
    local want = norm(name)
    local found = name_index[want] or {}
    if #found == 0 then          -- short names in the item list ("Specter's Ore" ...)
        for n, list in pairs(name_index) do
            if #n > 5 and want:find(n, 1, true) then for _, id in ipairs(list) do found[#found + 1] = id end end
        end
    end
    item_ids[key] = found
    return found
end

-- {total, inv, where = {{bag, index, count} ...}} for an item name
local function count_item(name)
    local ids, out = ids_for(name), {total = 0, inv = 0, spots = {}}
    if #ids == 0 then return out end
    local idset = {}
    for _, id in ipairs(ids) do idset[id] = true end
    for _, bag in ipairs(BAGS) do
        local items = windower.ffxi.get_items(bag)
        if items and (bag == 0 or items.enabled ~= false) then
            for i = 1, (items.max or 80) do
                local it = items[i]
                if it and idset[it.id] and (it.status or 0) == 0 and (it.count or 0) > 0 then
                    out.total = out.total + it.count
                    if bag == 0 then out.inv = out.inv + it.count end
                    out.spots[#out.spots + 1] = {bag = bag, index = i, count = it.count}
                end
            end
        end
    end
    return out
end

---------------------------------------------------------------- how many it needs
local function letter() return ctx.sheol() end
local function floor_now() return ctx.floor() or 1 end
local function start_count(L, fl)
    local t = P.START[L]
    return t and t[math.max(1, math.min(#t, fl))] or 1
end
local function disc_tbl(L)
    local d = ctx.data()
    d.pop_less = d.pop_less or {}
    d.pop_less[L] = d.pop_less[L] or {}
    return d.pop_less[L]
end
function P.need(L, nm, fl)
    local s = start_count(L, fl or floor_now())
    return math.max(1, s - (disc_tbl(L)[nm] or 0)), s
end

---------------------------------------------------------------- the box
local box = {open = false, rows = {}, L = nil, popped = {}, busy = nil, hover = nil}
-- The box is a grid of tiles, one per NM: the monster big and moving, its name under it, and
-- the item's icon with how many you have / need. Hover a tile to see the item's name below.
-- Windower draws text above pictures, so the name/count strips and the header have solid
-- text backgrounds (other addons' text can't show through those); the monster sits on a
-- plain tile picture.
local T = {}                     -- header + footer text blocks
local deco = {}                  -- base, border, gold line
local tiles = {}                 -- tiles[i] = {bg, hl, name, cnt}
local pics = {}                  -- pics[i] = {frame pictures ...}
local icons = {}                 -- icons[i] = item picture (false = none)
local images = require('images')
local BG = {10, 13, 26}
local function new_text(size, bg, rgb, pad_)
    rgb = rgb or BG
    return texts.new('', {pos = {x = 0, y = 0},
        text = {font = 'Consolas', size = size, stroke = {width = 1, alpha = 200, red = 0, green = 0, blue = 0}},
        bg = {visible = bg, alpha = 245, red = rgb[1], green = rgb[2], blue = rgb[3]},
        padding = pad_ or 0, flags = {draggable = false, bold = false}})
end
local function solid(r, g, b, a)
    return images.new({color = {alpha = a, red = r, green = g, blue = b}, texture = {fit = false},
        size = {width = 10, height = 10}, draggable = false})
end
local function picture(path)
    local p = images.new({texture = {fit = false}, size = {width = 16, height = 16}, draggable = false})
    if path then p:path(path) end
    return p
end
local function clear_rows()
    for _, set in pairs(pics) do for _, p in ipairs(set) do p:destroy() end end
    for _, p in pairs(icons) do if p then p:destroy() end end
    for _, t in pairs(tiles) do t.bg:destroy(); t.hl:destroy(); t.name:destroy(); t.cnt:destroy() end
    pics, icons, tiles = {}, {}, {}
end
local function make()            -- made when the box opens, so it sits over other addons' text
    for _, t in pairs(T) do t:destroy() end
    for _, p in pairs(deco) do p:destroy() end
    clear_rows()
    T, deco = {}, {}
    deco.base = solid(BG[1], BG[2], BG[3], 245)
    deco.t = solid(255, 196, 70, 220)             -- gold border
    deco.b = solid(255, 196, 70, 220)
    deco.l = solid(255, 196, 70, 220)
    deco.r = solid(255, 196, 70, 220)
    deco.line = solid(255, 196, 70, 255)          -- gold line under the purple header
    T.head = new_text(10, true, {46, 30, 78}, 4)  -- purple header, like the main panel
    T.foot = new_text(10, true, nil, 4)
end
-- shorter names where the full one won't fit a tile
local SHORT = {['Fleet-footed Lokberry'] = 'Lokberry', ['Apollinaris VII-II'] = 'Apollinaris'}
local NAME_W = 14                -- characters across a tile
-- little monsters: images/pop/<family>_0..7.png, the family's own model idling
local POP_DIR = windower.addon_path .. 'images/pop/'
local FAMILY_PIC = {['Lesser Bird'] = 'lesser_bird', Coeurl = 'coeurl', Crab = 'crab', Sabotender = 'sabotender',
    Goobbue = 'goobbue', Flytrap = 'flytrap', Slime = 'slime', ['Evil Weapon'] = 'evil_weapon', Bugard = 'bugard',
    Bat = 'bat', Cockatrice = 'cockatrice', Morbol = 'morbol', Treant = 'treant', Eft = 'eft', Fly = 'fly',
    Worm = 'worm', Antica = 'antica', Wyvern = 'wyvern', Golem = 'golem', Hecteyes = 'hecteyes', Scorpion = 'scorpion',
    Manticore = 'manticore', Vampyr = 'vampyr', Tonberry = 'tonberry', Cluster = 'cluster', ['Greater Bird'] = 'greater_bird',
    Corse = 'corse', Bomb = 'bomb', ['Dark Dragon'] = 'dark_dragon', Beetle = 'beetle', Buffalo = 'buffalo',
    Colibri = 'colibri', Fomor = 'fomor', ['Sea Monk'] = 'sea_monk', Goblin = 'goblin', Cerberus = 'cerberus',
    Khimaira = 'khimaira', Dvergr = 'dvergr', Behemoth = 'behemoth', Adamantoise = 'adamantoise', Wyrm = 'wyrm', Hydra = 'hydra'}
local PIC_FRAMES, PIC_FPS = 8, 6
local PIC_ASPECT = {lesser_bird = 0.713, coeurl = 1.339, crab = 0.962, sabotender = 0.624, goobbue = 0.726, flytrap = 0.62, slime = 1.274, evil_weapon = 1.006, bugard = 1.795, bat = 1.026, cockatrice = 1.699, morbol = 2.079, treant = 0.768, eft = 1.756, fly = 0.835, worm = 0.62, antica = 0.759, wyvern = 1.505, golem = 0.949, hecteyes = 0.633, scorpion = 1.129, manticore = 1.58, vampyr = 0.911, tonberry = 1.026, cluster = 1.202, greater_bird = 1.234, corse = 0.766, bomb = 0.937, dark_dragon = 1.962, beetle = 1.564, buffalo = 1.612, colibri = 0.624, fomor = 0.658, sea_monk = 1.339, goblin = 0.975, cerberus = 2.026, khimaira = 1.013, dvergr = 0.701, behemoth = 1.717, adamantoise = 0.924, wyrm = 2.135, hydra = 2.194}   -- width / height of each picture

-- item icons: pulled from the game once into images/icons/<id>.bmp (a per-character temp
-- name first, so two windows making the same icon don't trip over each other)
local icon_extractor = require('icon_extractor')
local function icon_path(id)
    local dir = windower.addon_path .. 'images/icons'
    if not windower.dir_exists(dir) then windower.create_dir(dir) end
    local path = dir .. '/' .. id .. '.bmp'
    if windower.file_exists(path) then return path end
    local p = windower.ffxi.get_player()
    local tmp = dir .. '/tmp_' .. ((p and p.name) or 'x'):lower() .. '_' .. id .. '.bmp'
    os.remove(tmp)
    local fn = icon_extractor.item_by_id_sync or icon_extractor.item_by_id
    if not pcall(fn, id, tmp) or not windower.file_exists(tmp) then os.remove(tmp); return nil end
    if not os.rename(tmp, path) then os.remove(tmp) end
    return windower.file_exists(path) and path or nil
end

local function size() return math.max(6, math.min(20, (ctx.data().pop_size or 10))) end
local function col(r, g, b, s) return ('\\cs(%d,%d,%d)%s\\cr'):format(r, g, b, s) end

local function pad(s, n) s = tostring(s); return #s >= n and s:sub(1, n) or s .. (' '):rep(n - #s) end

function P.draw()
    if not box.open then return end
    local d = ctx.data()
    local L = box.L or letter() or 'A'
    if box.rows_for ~= L then clear_rows(); box.rows_for = L end
    box.L = L
    local fl = floor_now()
    local s = size()
    local list = P.NMS[L] or {}
    local cols = (#list > 20) and 6 or 4
    local W = cols * NAME_W + (cols - 1)          -- characters across the whole box
    local title = ('Pop an NM - Sheol %s, floor %d'):format(L, fl)
    T.head:text(col(255, 214, 96, pad(title, W)) .. '\n' ..
        col(190, 180, 220, pad('[A] [B] [C]   floor [-] [+]', W - 3) .. '[x]'))
    T.head:size(s); T.foot:size(s)

    -- sizes: characters and lines measured from the header once the game has laid it out
    local cw, lh = s * 1.1, s * 2.4
    local hw, hh = T.head:extents()
    local mcw, mlh = hw and (hw - 8) / W, hh and (hh - 8) / 2
    -- right after the text changes the game can report just the padding: only trust a sane size
    if mcw and mlh and mcw > s * 0.4 and mcw < s * 3 and mlh > s * 0.8 and mlh < s * 6 then
        cw, lh = mcw, mlh
        box.measures = (box.measures or 0) + 1
    end
    if (box.measures or 0) < 2 and not box.remeasure then   -- measure again shortly (twice, to settle)
        box.remeasure = true
        coroutine.schedule(function() box.remeasure = nil; if box.open then P.draw() end end, 0.2)
    end
    local x, y = d.pop_x or 300, d.pop_y or 200
    local B, gap = 3, math.max(2, math.floor(cw * 0.5))
    local tw = NAME_W * cw
    local ph = math.floor(lh * 3.2 + 0.5)                       -- the monster's space: tile-wide, this tall
    local ps = ph
    local th = ph + 2 * lh + 4                                  -- picture, name, count
    local rows = math.max(1, math.ceil(#list / cols))
    local head_h = 2 * lh + 8
    local gx = x + B + 4
    local gy = y + B + head_h + 4
    local grid_w = cols * tw + (cols - 1) * gap
    local bw = grid_w + 2 * (B + 4)
    local foot_y = gy + rows * (th + gap) + 2
    local bh = (foot_y + lh + 8 + B) - y
    T.head:pos(x + B, y + B)
    T.foot:pos(x + B, foot_y)

    -- tiles
    box.rows = {}
    for i, e in ipairs(list) do
        local nm, fam, item = e[1], e[2], e[3]
        box.rows[i] = nm
        local cx, cy = (i - 1) % cols, math.floor((i - 1) / cols)
        local tx, ty = gx + cx * (tw + gap), gy + cy * (th + gap)
        local t = tiles[i]
        if not t then
            t = {}
            t.hl = solid(255, 196, 70, 230)       -- gold edge when hovered (made first: behind the tile)
            t.bg = solid(22, 24, 44, 245)
            t.name = new_text(s, true, {16, 18, 34})
            t.cnt = new_text(s, true, {16, 18, 34})
            tiles[i] = t
        end
        local need = P.need(L, nm, fl)
        local have = box.demo and ((i * 7) % 13) or count_item(item).total
        local r, g, b = 150, 150, 160
        local cnt = ('%d/%d'):format(have, need)
        if box.popped[nm] then r, g, b = 100, 100, 110; cnt = 'done'
        elseif have >= need then r, g, b = 120, 255, 150
        elseif have > 0 then r, g, b = 255, 200, 90 end
        local shown = SHORT[nm] or nm
        shown = #shown > NAME_W and shown:sub(1, NAME_W) or shown
        local lp = math.floor((NAME_W - #shown) / 2)
        t.name:text(col(r, g, b, (' '):rep(lp) .. shown .. (' '):rep(NAME_W - #shown - lp)))
        -- count: right half of the bottom strip (the icon sits on the left half)
        local cp = NAME_W - 3 - #cnt              -- the strip starts after the icon (3 characters)
        t.cnt:text(col(r, g, b, (' '):rep(math.max(0, cp - 1)) .. cnt .. ' '))
        t.name:size(s); t.cnt:size(s)
        t.bg:pos(tx, ty); t.bg:size(tw, th)
        local hov = box.hover == i
        t.hl:pos(tx - 2, ty - 2); t.hl:size(tw + 4, th + 4)
        if hov then t.hl:show() else t.hl:hide() end
        t.name:pos(tx, ty + ps + 2)
        t.cnt:pos(tx + 3 * cw, ty + ps + 2 + lh)
        t.bg:show(); t.name:show(); t.cnt:show()
        -- the monster
        local key = FAMILY_PIC[fam]
        if key and not pics[i] then
            pics[i] = {}
            for k = 0, PIC_FRAMES - 1 do
                local f = POP_DIR .. key .. '_' .. k .. '.png'
                if windower.file_exists(f) then pics[i][#pics[i] + 1] = picture(f) end
            end
        end
        local asp = PIC_ASPECT[key or ''] or 1
        local pw_, ph_ = tw - 6, ph - 4                 -- fit the picture in its space, keeping its shape
        if pw_ / ph_ > asp then pw_ = math.floor(ph_ * asp) else ph_ = math.floor(pw_ / asp) end
        for _, p in ipairs(pics[i] or {}) do
            p:size(pw_, ph_); p:pos(math.floor(tx + (tw - pw_) / 2), math.floor(ty + 2 + (ph - 4 - ph_) / 2))
            p:alpha(box.popped[nm] and 90 or 255)
        end
        -- the item icon, left side of the bottom strip (on the tile, so it's above nothing but the tile)
        if icons[i] == nil then
            local id = ids_for(item)[1]
            local path = id and icon_path(id)
            icons[i] = path and picture(path) or false
        end
        if icons[i] then
            local is = math.floor(lh * 0.95 + 0.5)
            icons[i]:size(is, is); icons[i]:pos(math.floor(tx + cw * 0.6), math.floor(ty + ps + 2 + lh + (lh - is) / 2))
            icons[i]:alpha(box.popped[nm] and 90 or 255)
            icons[i]:show()
        end
        t.icon_hole = true
    end
    for k = #list + 1, #tiles do local t = tiles[k]; t.bg:hide(); t.hl:hide(); t.name:hide(); t.cnt:hide() end

    -- footer: what you're doing, or the hovered NM's item in full
    local function fit(tx_) return #tx_ > W - 2 and (tx_:sub(1, W - 5) .. '...') or tx_ end
    local foot
    if box.busy then foot = col(255, 214, 96, pad(' ' .. fit(box.busy), W))
    elseif box.hover and list[box.hover] then
        local e = list[box.hover]
        local need = P.need(L, e[1], fl)
        local have = box.demo and ((box.hover * 7) % 13) or count_item(e[3]).total
        foot = col(255, 255, 255, pad(fit((' %s (%s) - needs %d %s, you have %d'):format(e[1], e[2], need, e[3], have)), W))
    else foot = col(150, 150, 175, pad(' Click a monster by a numbered Ethereal Junction to pop it.', W)) end
    T.foot:text(foot)
    for _, t_ in pairs(T) do t_:show() end

    deco.base:pos(x, y); deco.base:size(bw, bh)
    deco.t:pos(x, y); deco.t:size(bw, 1)
    deco.b:pos(x, y + bh - 1); deco.b:size(bw, 1)
    deco.l:pos(x, y); deco.l:size(1, bh)
    deco.r:pos(x + bw - 1, y); deco.r:size(1, bh)
    deco.line:pos(x + B, y + B + head_h + 1); deco.line:size(bw - 2 * B, 1)
    for _, p in pairs(deco) do p:show() end

    box.geo = {x = x, y = y, w = bw, h = bh, cw = cw, row_h = lh, list_y = gy,
               head_tx = x + B + 4, head_y2 = y + B + 4 + lh,
               gx = gx, gy = gy, tw = tw, th = th, gap = gap, cols = cols, n = #list}
    P.animate(os.clock(), true)
end

-- which tile is at (x, y)?
local function tile_at(x, y)
    local g = box.geo
    if not g or not g.tw or y < g.gy or x < g.gx then return nil end
    local cx = math.floor((x - g.gx) / (g.tw + g.gap))
    local cy = math.floor((y - g.gy) / (g.th + g.gap))
    if cx >= g.cols then return nil end
    if (x - g.gx) - cx * (g.tw + g.gap) > g.tw or (y - g.gy) - cy * (g.th + g.gap) > g.th then return nil end
    local i = cy * g.cols + cx + 1
    return (i >= 1 and i <= g.n) and i or nil
end

-- every frame while open: step the little monsters (one picture shown per row)
local last_anim, anim_k = 0, -1
function P.animate(now, force)
    if not box.open then return end
    local k = math.floor(now * PIC_FPS) % PIC_FRAMES
    if not force and k == anim_k then return end
    anim_k = k
    for _, set in pairs(pics) do
        local m = #set
        for j, p in ipairs(set) do
            if m > 0 and j == (k % m) + 1 then p:show() else p:hide() end
        end
    end
end

function P.open(L)
    make()
    box.open = true
    box.measures = 0
    box.rows_for = nil
    box.L = L or letter() or box.L
    P.draw()
end
function P.close()
    box.open = false
    box.demo = nil
    for _, t in pairs(T) do t:hide() end
    for _, p in pairs(deco) do p:hide() end
    clear_rows(); box.rows_for = nil
end
function P.toggle() if box.open then P.close() else P.open() end end
function P.is_open() return box.open end

---------------------------------------------------------------- popping
-- (4.6) the numbered Ethereal Junction or ??? nearest to you: it doesn't need to be targeted
local function junction()
    local me = windower.ffxi.get_mob_by_target('me')
    if not me then return nil end
    local best, bd
    for _, m in pairs(windower.ffxi.get_mob_array()) do
        local n = m.name or ''
        local spot = n:find('Ethereal Junction', 1, true) and n:find('#', 1, true) or n == '???' and m.spawn_type == 2
        if spot and m.valid_target ~= false and m.x and me.x then
            local dd = (m.x - me.x) ^ 2 + (m.y - me.y) ^ 2
            if not bd or dd < bd then best, bd = m, dd end
        end
    end
    if best and bd <= 6 * 6 then return best end
    return nil, best and math.sqrt(bd)
end

local function say(t) box.busy = t; ctx.msg(t); P.draw() end

-- move items into the inventory until it holds n of them
local function gather(item, n)
    local c = count_item(item)
    if c.inv >= n then return true end
    local inv = windower.ffxi.get_items(0)
    if inv and (inv.max - inv.count) < 1 then return false, 'Your inventory is full.' end
    local short = n - c.inv
    for _, s in ipairs(c.spots) do
        if s.bag ~= 0 and short > 0 then
            local k = math.min(short, s.count)
            windower.ffxi.get_item(s.bag, s.index, k)
            say(('Moving %d %s from your %s...'):format(k, item, BAG_NAME[s.bag]))
            short = short - k
            coroutine.sleep(1.2)
        end
    end
    return count_item(item).inv >= n
end

local function trade(target, item, n)
    local ids = {}
    for _, id in ipairs(ids_for(item)) do ids[id] = true end
    local inv = windower.ffxi.get_items(0)
    local p = packets.new('outgoing', 0x036, {['Target'] = target.id, ['Target Index'] = target.index})
    local slot, left = 0, n
    for i = 1, inv.max do
        local it = inv[i]
        if left > 0 and it and ids[it.id] and (it.status or 0) == 0 and slot < 8 then
            slot = slot + 1
            local k = math.min(left, it.count)
            p['Item Index ' .. slot] = i
            p['Item Count ' .. slot] = k
            left = left - k
        end
    end
    if left > 0 then return false end
    p['Number of Items'] = slot
    packets.inject(p)
    return true
end

-- is the game showing a screen of its own (the junction's dialogue, or a menu)?
local function in_event()
    local p = windower.ffxi.get_player()
    return p and p.status == 4
end
local function screen_up()
    local i = windower.ffxi.get_info()
    return i.logged_in and not i.chat_open and (in_event() or i.menu_open)
end

-- after a pop: press Esc for you until the junction's screen is gone. Only presses while a
-- screen is really up, only in this window, and gives up after a few tries.
local function esc_out()
    local waited, presses = 0, 0
    while waited < 5 and presses < 5 do
        if screen_up() then
            presses = presses + 1
            P.auto_esc = true         -- so this Esc reaches the game, not our map / pop box
            windower.send_command('setkey escape down')
            coroutine.sleep(0.1)
            windower.send_command('setkey escape up')
            coroutine.sleep(0.6)
            P.auto_esc = false
            waited = waited + 0.7
        elseif presses > 0 then
            return
        else
            coroutine.sleep(0.25)
            waited = waited + 0.25
        end
    end
end

function P.pop(L, e)
    if box.busy then return ctx.msg('Already popping - wait a moment.') end
    local nm, item = e[1], e[3]
    if not ctx.active() then return ctx.msg('You need to be inside a Sheol.') end
    if box.popped[nm] then return ctx.msg(nm .. ' was already popped this run.') end
    local j, dist = junction()
    if not j then
        return ctx.msg(dist and ('Get closer to the Ethereal Junction or ??? (%.0f yalms away).'):format(dist)
            or 'Stand next to a numbered Ethereal Junction (one that was there from the start) or a ???.')
    end
    local fl = floor_now()
    local n, start = P.need(L, nm, fl)
    coroutine.schedule(function()
        local tries = 0
        while n >= 1 and tries < 30 do
            tries = tries + 1
            local c = count_item(item)
            if c.total < n then
                box.busy = nil
                return say(('%s needs %d %s here; you have %d.'):format(nm, n, item, c.total)), P.done()
            end
            local ok, why = gather(item, n)
            if not ok then box.busy = nil; return say(why or ('Could not move enough ' .. item .. ' to your inventory.')), P.done() end
            local before = count_item(item).inv
            say(('Trading %d %s to the %s for %s...'):format(n, item, j.name == '???' and '???' or 'junction', nm))
            if not trade(j, item, n) then box.busy = nil; return say('Could not put the trade together.'), P.done() end
            local after, waited = before, 0
            while waited < 3.5 or (in_event() and waited < 30) do   -- never re-trade while a screen is up
                coroutine.sleep(0.25)
                waited = waited + 0.25
                after = count_item(item).inv
                if after <= before - n then break end
            end
            if after <= before - n then           -- taken: that's the amount
                local t = disc_tbl(L)
                t[nm] = math.max(t[nm] or 0, start - n)
                box.popped[nm] = true
                ctx.data().popped = box.popped
                ctx.save()
                box.busy = nil
                P.close()                          -- the pop box goes away too
                say(('%s popped with %d %s.'):format(nm, n, item))
                P.done()
                return esc_out()
            end
            n = n - 1                              -- not taken: try one less
            coroutine.sleep(1.0)
        end
        box.busy = nil
        say(('The junction would not take %s for %s - it may already be up, or out of reach.'):format(item, nm))
        P.done()
    end, 0)
end
function P.done() coroutine.schedule(function() box.busy = nil; P.draw() end, 4) end

-- //seg pop <words>: by NM, family or item, this Sheol first
function P.find(words)
    words = (words or ''):lower()
    local hits = {}
    local order = {letter() or 'A'}
    for _, L in ipairs({'A', 'B', 'C'}) do if L ~= order[1] then order[#order + 1] = L end end
    local fams = ALIAS[words]
    for _, L in ipairs(order) do
        for _, e in ipairs(P.NMS[L]) do
            local hit = e[1]:lower():find(words, 1, true) or e[2]:lower():find(words, 1, true) or e[3]:lower():find(words, 1, true)
            if fams then for _, f in ipairs(fams) do if e[2] == f then hit = true end end end
            if hit then hits[#hits + 1] = {L, e} end
        end
        if #hits > 0 then break end
    end
    return hits
end
function P.command(words)
    if not words or words == '' then return P.toggle() end
    if words == 'close' then return P.close() end
    if words == 'reset' then
        local d = ctx.data(); d.pop_less = {}; ctx.save()
        return ctx.msg('Forgot the learned pop amounts for this character.')
    end
    local hits = P.find(words)
    if #hits == 0 then return ctx.msg('No NM matches "' .. words .. '".') end
    if #hits > 1 then
        local names = {}
        for _, h in ipairs(hits) do names[#names + 1] = h[2][1] end
        return ctx.msg('Which one? ' .. table.concat(names, ', '))
    end
    P.pop(hits[1][1], hits[1][2])
end

function P.escape()
    if box.open and (box.focused or box.hover_box) then P.close(); box.focused, box.hover_box = false, false; return true end
    return false
end

-- NMs already popped this run, after a reload
function P.restore(t) box.popped = type(t) == 'table' and t or {} end
function P.zone() box.popped = {}; box.busy = nil; if box.open then P.draw() end end

---------------------------------------------------------------- mouse: drag, click, Ctrl+wheel
local drag = nil
function P.mouse(type, x, y, delta, ctrl)
    if not box.open or not box.geo then return false end
    local g = box.geo
    local s = size()
    local w = g.w or ((W + 2) * g.cw + 12)
    local h = g.h or ((g.n + 5) * g.row_h + 12)
    local inside = x >= g.x and y >= g.y and x <= g.x + w and y <= g.y + h
    box.hover_box = inside
    if type == 1 or type == 4 then box.focused = inside end
    if type == 0 then
        if drag then
            local d = ctx.data()
            d.pop_x, d.pop_y = x - drag.dx, y - drag.dy
            P.draw()
            return true
        end
        local row = inside and tile_at(x, y) or nil
        if row ~= box.hover then box.hover = row; P.draw() end
        return false
    elseif type == 1 and inside then
        local d = ctx.data()
        if y < g.list_y then
            -- header buttons: [A] [B] [C]  floor [-] [+]  [x]
            local cx = math.floor((x - g.head_tx) / g.cw) + 1
            if y > g.head_y2 then
                if cx >= 1 and cx <= 3 then box.L = 'A'; P.draw(); return true end
                if cx >= 5 and cx <= 7 then box.L = 'B'; P.draw(); return true end
                if cx >= 9 and cx <= 11 then box.L = 'C'; P.draw(); return true end
                if cx >= 21 and cx <= 23 then ctx.set_floor(math.max(1, floor_now() - 1)); P.draw(); return true end
                if cx >= 25 and cx <= 27 then ctx.set_floor(floor_now() + 1); P.draw(); return true end
                if x >= g.x + g.w - 4 * g.cw - 6 then P.close(); return true end
            end
            drag = {dx = x - g.x, dy = y - g.y}
            return true
        end
        local row = tile_at(x, y)
        local L = box.L
        local e = row and P.NMS[L] and P.NMS[L][row]
        if e then P.pop(L, e) else drag = {dx = x - g.x, dy = y - g.y} end
        return true
    elseif type == 2 and drag then
        drag = nil
        ctx.save()
        return true
    elseif type == 10 and inside and ctrl then
        local d = ctx.data()
        d.pop_size = math.max(6, math.min(20, size() + (delta > 0 and 1 or -1)))
        box.measures = 0              -- new font size: measure again
        ctx.save(); P.draw()
        return true
    end
    return inside and (type == 1 or type == 2)
end

-- a draggable bar from another addon (a target bar, say) can sit over a tile and take the click
-- first. Press and release on the same spot still pops; if the mouse moved, you were dragging
-- that other bar, so nothing pops.
local under = nil
function P.click_under(type, x, y, blocked)
    if type == 1 then
        local i = blocked and box.open and box.geo and tile_at(x, y)
        under = i and {x = x, y = y, i = i, L = box.L} or nil
    elseif type == 2 and under then
        local u = under
        under = nil
        if not box.open or box.L ~= u.L or math.abs(x - u.x) > 4 or math.abs(y - u.y) > 4 then return end
        local e = P.NMS[u.L] and P.NMS[u.L][u.i]
        if e then P.pop(u.L, e) end
    end
end

-- demo: a made-up list so you can try the box anywhere
function P.demo()
    box.demo = true
    P.open('C')
end

function P.init(c) ctx = c; packets = require('packets') end
-- for ontop.lua: where the box is while it's open, and whether it's being dragged
function P.rect()
    local g = box.open and box.geo
    return g and {x = g.x, y = g.y, w = (g.w or ((W + 2) * g.cw + 12)) + 1, h = (g.h or ((g.n + 5) * g.row_h + 12)) + 1} or nil
end
function P.busy() return (box.open and drag) and true or false end
return P

--[[
    anon_names - lets the Anon addon change the names other addons show. Windower 4.
    Copyright (c) 2026, Draylo.

    libs/texts.lua and libs/functions.lua load this, so it runs inside nearly every addon. While Anon is off it only looks once a
    second whether Anon's list is there. While Anon is on, names are swapped as they're drawn or printed, and nowhere
    else: the addon itself keeps working with the real names (settings files, //send, targeting...).

    The list is there as soon as Anon is loaded, with your own characters, so nobody has to catch up when it's turned on.
    It's <temp folder>/windower_anon_<character>.txt, one per character, so several game windows never mix.
        line 1   <epoch, 8 digits> <time, 10 digits> <1 or 0: names in the game's memory can be changed too> <1 or 0: on>
        others   <real> <shown> <kind>     o = your own character, n = anyone, w = also an ordinary word
        @<id> <real>       the id of one of your own characters
    New names are added at the end; anything else starts a new epoch. A list not touched for 30 seconds is ignored.
]]
local M = {on = false, map = {}, back = {}, own = {}, n = 0}
local HEAD = 23                                  -- length of line 1 without its line end

function M.path(name)
    local dir = os.getenv and (os.getenv('TEMP') or os.getenv('TMP'))
    return dir and name and (dir .. '/windower_anon_' .. name .. '.txt') or nil
end
function M.clear() M.wide, M.vague, M.ids = {}, {}, {}; M.map, M.back, M.own, M.low, M.n, M.v = {}, {}, {}, {}, 0, (M.v or 0) + 1 end
M.clear()
function M.add(real, shown, kind)
    if not M.map[real] then M.n = M.n + 1 end
    M.map[real], M.back[shown] = {shown, kind}, real
    -- In some places the game has no more room than the real name took: "Jabba" for a four-letter name is "Jabb" there. That's
    -- still the same person, not someone new.
    local cut = #shown > #real and shown:sub(1, #real)
    if cut and not M.map[cut] and not M.back[cut] then M.back[cut] = real end
    if M.wide[real] then M.back[real], M.wide[real] = nil, nil end       -- (someone is really called what we took for a cut name)
    M.wide[shown] = nil
    -- Elsewhere it's cut to 8 letters, whoever it is ("Johnsmit" for Johnsmith), and there may be other sizes. So for your own
    -- characters any length from 7 letters on is known, unless two of them start the same that far. These are "wide": a stranger
    -- can really be called that ("Immortal"), so they only count for someone with your character's id.
    if kind == 'o' then
        for k = 7, #shown - 1 do
            local c = shown:sub(1, k)
            if M.wide[c] and M.back[c] ~= real then M.back[c], M.wide[c], M.vague[c] = nil, nil, true
            elseif not M.back[c] and not M.vague[c] and not M.map[c] then M.back[c], M.wide[c] = real, true end
        end
        M.own[#M.own + 1] = {real, shown}
        M.low[real:lower()], M.low[real:upper()] = shown:lower(), shown:upper()
    end
    M.v = M.v + 1
end

----------------------------------------------------------------------------- changing a text
-- An ordinary word that is also someone's name ("Cure", "Light") is only changed where a name must be: in the chat log
-- at the start of a line or just inside ( < [ or >>, and in an addon's text when there's nothing else in it.
local function plain(s, chat)
    local whole = #s
    return (s:gsub('()(%a+)(%.?%.?)', function(at, w, dots)
        local e = M.map[w]
        if e then
            if e[2] ~= 'w' then return e[1] .. dots end
            local b = s:byte(at - 1)
            if chat and (at == 1 or b == 10 or b == 40 or b == 60 or b == 62 or b == 91) or not chat and #w == whole then return e[1] .. dots end
            return nil
        end
        if M.low[w] then return M.low[w] .. dots end
        if #w >= 4 or (#w >= 3 and dots == '..') then                     -- your own name, cut short to fit somewhere
            for _, o in ipairs(M.own) do if #w < #o[1] and o[1]:sub(1, #w) == w then return o[2]:sub(1, #w) .. dots end end
        end
        if dots == '..' and #w >= 3 and w:find('^%u%l+$') then            -- someone else's
            if not M.cuts or M.cuts.v ~= M.v then M.cuts = {v = M.v} end
            local c = M.cuts[w]
            if c == nil then
                c = false
                for r, q in pairs(M.map) do if q[2] ~= 'w' and #r > #w and r:sub(1, #w) == w then c = q[1]:sub(1, #w); break end end
                M.cuts[w] = c
            end
            if c then return c .. dots end
        end
    end))
end
-- The chat log has colour codes (two bytes, the second can look like a letter), Japanese (the same) and
-- auto-translate phrases (six bytes): only what's between those is looked at.
local function log_text(s)
    if not s:find('[\30\31\127\129-\159\224-\253]') then return plain(s, true) end
    local out, i, from, n = {}, 1, 1, #s
    while i <= n do
        local b, len = s:byte(i), 0
        if b == 30 or b == 31 or b == 127 or b >= 129 and b <= 159 or b >= 224 and b <= 252 then len = 2
        elseif b == 253 then len = s:byte(i + 5) == 253 and 6 or 1 end
        if len > 0 then
            if i > from then out[#out + 1] = s:sub(from, i - 1) end
            out[#out + 1] = {s:sub(i, i + len - 1)}
            i = i + len; from = i
        else i = i + 1 end
    end
    if from <= n then out[#out + 1] = s:sub(from) end
    local first = true                           -- (a word that's also a name counts at the start of the line only)
    for k, p in ipairs(out) do
        if type(p) == 'table' then out[k] = p[1]
        else
            local r = plain(first and p or '\1' .. p, true)
            out[k] = first and r or r:sub(2)
            first = first and not p:find('%S')
        end
    end
    return table.concat(out)
end
function M.change(s, chat)
    if type(s) ~= 'string' or M.n == 0 or not s:find('%a%a') then return s end
    if chat then return log_text(s) end
    -- a tab with the first letters of one of your names and a number (InvSpacePlus: "Dr 5")
    local a, w, rest = s:match('^(%s*)(%u%l%l?)(%A.*)$')
    if not w and #s <= 3 then a, w, rest = '', s:match('^%u%l%l?$'), '' end
    if w and not rest:gsub('\\cs%b()', ''):gsub('\\cr', ''):find('%a') then
        for _, o in ipairs(M.own) do if o[1]:sub(1, #w) == w then return a .. o[2]:sub(1, #w) .. rest end end
    end
    if s:find('\\cr', 1, true) then              -- Windower's colour mark: "\crDraylo" isn't one word
        return (plain(s:gsub('\\cr', '\\\3'), false):gsub('\\\3', '\\cr'))
    end
    return plain(s, false)
end

----------------------------------------------------------------------------- reading the list
function M.read(text)                            -- lines of the list
    for real, shown, kind in text:gmatch('(%a+) (%a+) (%a)\n') do M.add(real, shown, kind) end
    for id, real in text:gmatch('@(%d+) (%a+)\n') do M.ids[real] = tonumber(id) end
end
function M.head(line)
    local epoch, t, mem, on = (line or ''):match('^(%d%d%d%d%d%d%d%d) (%d%d%d%d%d%d%d%d%d%d) (%d) (%d)')
    if not epoch or math.abs(os.time() - tonumber(t)) > 30 then return nil end
    return epoch, mem == '1', on == '1'
end
if _addon and _addon.name == 'Anon' then return M end    -- Anon fills the list itself, and its own window shows real names

----------------------------------------------------------------------------- inside every other addon
local W, F = windower.text, windower.ffxi
local set, print_chat, cache, kept = W.set_text, windower.add_to_chat, {}, 0
local function put(name, s)
    local c = cache[name]
    if not c then
        if kept > 3000 then cache, kept = {}, 0 end
        c = {}; cache[name] = c; kept = kept + 1
    end
    if c[1] ~= s or c[3] ~= M.v then
        local ok, r = pcall(M.change, s)
        c[1], c[2], c[3] = s, ok and r or s, M.v
    end
    return set(name, c[2])
end
local function redraw(f)                         -- texts that are up already
    for _, t in ipairs(W.saved_texts or {}) do
        pcall(function()
            local s = t:text()
            if type(s) == 'string' and s:find('%a%a') then f(t._name, s) end
        end)
    end
end

-- The game's own copy of the names is changed too while Anon is on. Addons are still given the real ones: these stand in
-- front of Windower's functions from the moment the addon loads, and only do something while M.unmasked is set.
local me                                         -- your real name
-- Only players are ever given another name, so a trust, NPC or monster that is really called the same as a shown name
-- (trust Prishe when one of your characters is shown as "Prishe") keeps its own name. Their IDs are 0x01000000 and up.
local function npc(t) return type(t) == 'table' and (t.is_npc or (t.id and t.id >= 0x1000000)) end
local function real(t)
    local r = type(t) == 'table' and t.name and M.back[t.name]
    if r and not npc(t) and not (M.wide[t.name] and (t.id or t.mob and t.mob.id) ~= M.ids[r]) then t.name = r end
    return t
end
local HOW = {
    get_player = function(t) if t and me then t.name = me end return t end,
    get_mob_by_id = real, get_mob_by_index = real, get_mob_by_target = real,
    get_mob_array = function(t) for _, m in pairs(t or {}) do real(m) end return t end,
    get_mob_list = function(t) for i, n in pairs(t or {}) do if M.back[n] and not M.wide[n] and i < 0x700 then t[i] = M.back[n] end end return t end,   -- (players only)
    get_party = function(t)
        for _, m in pairs(t or {}) do if type(m) == 'table' and not npc(m.mob) then real(m); real(m.mob) end end
        return t
    end,
}
for n, f in pairs(HOW) do
    local orig = F[n]
    if orig then F[n] = function(...) if M.unmasked then return f(orig(...)) end return orig(...) end end
end
if F.get_mob_by_name then
    local orig = F.get_mob_by_name
    F.get_mob_by_name = function(n)
        local m = orig(n)
        if not M.unmasked then return m end
        if not m and M.map[n] then m = orig(M.map[n][1]) end
        return real(m)
    end
end
local function unmask(on) M.unmasked = on end
-- Shortcuts (//raise devi, //cure4 john) looks the name up among the real ones, so a shown name found nobody. For Shortcuts only, a
-- shown name at the end of a command becomes the real one before it looks; the first letters do for your own characters.
local CMD = {ma = 1, magic = 1, ja = 1, jobability = 1, ws = 1, weaponskill = 1, ra = 1, range = 1, item = 1, pet = 1, so = 1, song = 1, nin = 1, ninjutsu = 1,
    ta = 1, target = 1, assist = 1, as = 1, follow = 1, check = 1, c = 1}
function M.typed(s)
    local slash = s:match('^/(%S+)')
    if s:sub(1, 1) == '/' and not (slash and CMD[slash:lower()]) then return s end      -- (never the words you say)
    local head, w, tail = s:match('^(.+%s)(%a+)(%s*)$')
    if not w or #w < 3 then return s end
    w = w:lower()
    for real, q in pairs(M.map) do if real:lower() == w then return s end end
    for real, q in pairs(M.map) do if q[2] ~= 'w' and q[1]:lower() == w then return head .. real .. tail end end
    for _, o in ipairs(M.own) do if o[1]:sub(1, #w):lower() == w then return s end end
    local one
    for _, o in ipairs(M.own) do if o[2]:sub(1, #w):lower() == w then if one then return s end; one = o[1] end end   -- (two of them: not clear who)
    return one and head .. one .. tail or s
end
if _addon and tostring(_addon.name):lower() == 'shortcuts' and windower.convert_auto_trans then
    local orig = windower.convert_auto_trans
    windower.convert_auto_trans = function(s, ...)
        local t = orig(s, ...)
        if not M.on or type(t) ~= 'string' then return t end
        local ok, r = pcall(M.typed, t)
        return ok and r or t
    end
end
local function switch(on)
    if M.on == on then return end
    M.on = on
    if on then
        set, print_chat = W.set_text, windower.add_to_chat
        W.set_text = put
        windower.add_to_chat = function(mode, s, ...) return print_chat(mode, M.change(s, true), ...) end
    else
        W.set_text, windower.add_to_chat = set, print_chat
        redraw(set)
        cache, kept = {}, 0
    end
end
local epoch, at
local function look()
    if not me then
        local i = F.get_info()
        local p = i and i.logged_in and F.get_player()
        me = p and p.name
        if not me then return end
    end
    local p = M.path(me)
    local f = p and io.open(p, 'rb')
    local e, mem, on
    if f then e, mem, on = M.head(f:read('*l')) end
    if not e then
        if f then f:close() end
        unmask(false); switch(false)
        if epoch then M.clear(); epoch = nil end
        return
    end
    if e ~= epoch then epoch, at = e, HEAD + 1; M.clear() end
    f:seek('set', at)
    local new = f:read('*a') or ''
    f:close()
    local cut = new:match('^.*\n()')             -- (whole lines only)
    if cut then at = at + cut - 1; M.read(new:sub(1, cut - 1)) end
    unmask(mem)
    if mem and M.back[me] then me = M.back[me] end       -- (loaded while Anon is on: that was the other name)
    if not on then switch(false)
    elseif not M.on then switch(true); redraw(put)
    elseif cut then redraw(put) end
end
pcall(look)                                      -- right away: an addon reads its settings by your name as it loads
local next_look = os.clock() + math.random()     -- (not every addon in the same frame)
windower.register_event('prerender', function()
    local now = os.clock()
    if now < next_look then return end
    next_look = now + ((epoch and 0.5 or 1) * ((not windower.has_focus or windower.has_focus()) and 1 or 2))
    pcall(look)
end)
windower.register_event('login', function(name) me, epoch = name, nil end)
windower.register_event('logout', function() me, epoch = nil, nil; unmask(false); switch(false); M.clear() end)
return M

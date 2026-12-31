-- tiptoe.lua - Sneak or Invisible on yourself with the best thing you have right now, for the buttons beside the small map (sneak.lua).
-- The same order and way as the Tiptoes addon (//tt; by Lili, rewrite by Draylo), which isn't needed for it.
-- Each character only ever acts on itself: when you click in its own window, or pick Everyone in another of yours.
return function(V, q)
local set = q.set
local floor = math.floor
q.DEFAULT.sn_items = true
if set.sn_items == nil then set.sn_items = true end
local ID = {sneak = 71, invis = 69}
local NAME = {sneak = 'Sneak', invis = 'Invisible'}
local TOOLS = {['Monomi: Ichi'] = {'Sanjaku-Tenugui', 'Inoshishinofuda'}, ['Tonko: Ni'] = {'Shinobi-Tabi', 'Inoshishinofuda'}, ['Tonko: Ichi'] = {'Shinobi-Tabi', 'Inoshishinofuda'}}
local function A(type_, name, jobs, level, both)
    local j = {}
    for w in (jobs or ''):gmatch('%u+') do j[w] = true end
    return {type = type_, name = name, jobs = jobs and j or nil, level = level, both = both}
end
-- the order they're tried in, first one that can be used now
local JIG, EVA = A('ja', 'Spectral Jig', 'DNC', 25, true), A('item', 'Evanessence', nil, 1, true)
local ACTS = {
    sneak = {JIG, A('ma', 'Sneak', 'WHM RDM SCH', 20), A('ma', 'Monomi: Ichi', 'NIN', 25), A('item', 'Silent Oil'), EVA},
    invis = {JIG, A('ma', 'Invisible', 'WHM RDM SCH', 25), A('ma', 'Tonko: Ni', 'NIN', 34), A('ma', 'Tonko: Ichi', 'NIN', 9),
        A('item', 'Prism Powder'), A('item', 'Rainbow Powder'), EVA},
}
local TIMEOUT, LOCK = {ja = 2.5, ma = 7, item = 5}, {ja = 1, ma = 2.5}
local res
local function ids()                               -- their numbers, looked up once, the first time they're needed
    if res then return end
    res = require('resources')
    local function num(list, name) for id, e in pairs(res[list] or {}) do if type(e) == 'table' and (e.en or e.english) == name then return id, e end end end
    for _, l in pairs(ACTS) do for _, a in ipairs(l) do if not a.id then
        local id, e = num(a.type == 'ja' and 'job_abilities' or a.type == 'ma' and 'spells' or 'items', a.name)
        a.id = id or -1
        a.recast = e and e.recast_id or id
        a.mp = e and e.mp_cost or 0
        if TOOLS[a.name] then a.tools = {}; for _, t in ipairs(TOOLS[a.name]) do local i = num('items', t); if i then a.tools[i] = true end end end
    end end end
end
local bags
local function carried()                           -- the bags you have with you everywhere, inventory first
    if not bags then
        bags = {}
        for id, b in pairs(require('resources').bags or {}) do if type(b) == 'table' and b.access == 'Everywhere' and (b.en or b.english) ~= 'Recycle' then bags[#bags + 1] = b.id or id end end
        table.sort(bags)
        if #bags == 0 then bags = {0} end
    end
    return bags
end
local function where(id)
    for _, bag in ipairs(carried()) do
        local items = windower.ffxi.get_items(bag)
        if type(items) == 'table' and items.enabled ~= false then
            for slot, it in ipairs(items) do if type(it) == 'table' and it.id == id and (it.count or 0) > 0 then return bag, slot end end
        end
    end
end
local function has(p, id) for _, b in ipairs(p and p.buffs or {}) do if b == id then return true end end return false end
local function any(p, list) for _, b in ipairs(list) do if has(p, b) then return true end end return false end
local failed = {}
local function can(a, p)
    if failed[a.name] or a.id < 0 then return false end
    if a.jobs and not (a.jobs[p.main_job] and (p.main_job_level or 0) >= a.level or p.sub_job and a.jobs[p.sub_job] and (p.sub_job_level or 0) >= a.level) then return false end
    if a.type == 'ja' then return not any(p, {16, 261}) and ((windower.ffxi.get_ability_recasts() or {})[a.recast] or 0) == 0 end      -- (Amnesia, Impairment)
    if a.type == 'ma' then
        if any(p, {6, 29}) or not (windower.ffxi.get_spells() or {})[a.id] or (p.vitals and p.vitals.mp or 0) < a.mp then return false end      -- (Silence, Mute)
        if a.tools then
            local have = false
            for _, it in ipairs(windower.ffxi.get_items(0) or {}) do if type(it) == 'table' and a.tools[it.id] and (it.count or 0) > 0 then have = true end end
            if not have then return false end
        end
        return ((windower.ffxi.get_spell_recasts() or {})[a.recast] or 0) == 0
    end
    return set.sn_items and where(a.id) ~= nil
end
local function best(what, p)
    ids()
    for _, a in ipairs(ACTS[what]) do if can(a, p) then return a end end
end
local from = nil                                   -- which of your characters asked (Everyone); it hears how it goes
local function chat(s)
    if from then windower.send_ipc_message(('mmpx|sr|%s|%s: %s'):format(from, q.who() or '?', (s:gsub('|', '/')))) else q.chat(s) end
end
local function sound(f) if from then return end pcall(windower.play_sound, windower.addon_path .. 'sounds/' .. f) end

---------------------------------------------------------------- doing it
local want, J = {}, nil                            -- want: what's still to put up; J = {a, what, tries, sent}: the one being used
local busy_till, casting, last, moved, told, since = 0, false, nil, 0, false, 0
local function done() want, J, failed, told = {}, nil, {}, false; from = nil end
local function next_(p)
    J = nil
    for _, w in ipairs({'sneak', 'invis'}) do      -- (Sneak first: a spell or an item takes Invisible off again)
        if want[w] then
            if has(p, ID[w]) then want[w] = nil
            else
                local a = best(w, p)
                if a then J = {a = a, what = w, tries = 0}; return end
                want[w] = nil
                chat('Nothing to use for ' .. NAME[w] .. ' right now.')
            end
        end
    end
    done()
end
-- one or 'both'; by: the character that asked, if it wasn't a click here. What's on already is left alone
function V.tip_ask(what, by)
    local p = windower.ffxi.get_player()
    if not p then return end
    local todo = {}
    for _, w in ipairs({'sneak', 'invis'}) do if (what == w or what == 'both') and not has(p, ID[w]) and not want[w] then todo[#todo + 1] = w end end
    if #todo == 0 then if not by then sound('click.wav'); q.chat((what == 'both' and 'Sneak and Invisible are' or NAME[what] .. ' is') .. ' already on here.') end return end
    for _, w in ipairs(todo) do if V.tip_start(w, by) == nil then return end end
end
function V.tip_start(what, by)                     -- a click; true: it's on it, false: nothing to use, nil: it can't act
    if not next(want) then from = by end
    local p = windower.ffxi.get_player()
    if not p or not ACTS[what] then return end
    if want[what] then return end
    local no = (p.status == 2 or p.status == 3 or (p.vitals and p.vitals.hp or 1) <= 0) and 'You\'re down.' or (p.status == 5 or p.status == 85 or has(p, 252)) and 'You\'re on a mount.'
        or any(p, {2, 7, 10, 14, 17, 19, 28}) and 'You can\'t act right now.' or has(p, ID[what]) and NAME[what] .. ' is already on.' or nil
    if no then sound('remove.wav'); chat(no); if not next(want) then from = nil end return end
    if not next(want) then failed = {} end
    if not best(what, p) then sound('remove.wav'); chat('Nothing to use for ' .. NAME[what] .. ' right now.'); if not next(want) then from = nil end return false end
    sound('click.wav')
    want[what], since = true, os.clock()
    return true
end
function V.tip_busy(what) return want[what] and true or false end
local seen = {}
function V.tip_words(what)                         -- for the tooltip: looked up once a second, only while the mouse is on it
    local now, s = os.clock(), seen[what]
    if s and now - s.t < 1 and now >= s.t then return s.w end
    local p = windower.ffxi.get_player()
    local w = 'Not Logged In'
    if p then
        if has(p, ID[what]) then w = 'It\'s On'
        else local a = best(what, p); w = a and ('Click: %s%s'):format(a.name, a.both and ' (Sneak And Invisible)' or '') or 'Nothing To Use Right Now' end
    end
    seen[what] = {t = now, w = w}
    return w
end
windower.register_event('prerender', function()
    if not next(want) then return end
    local p, now = windower.ffxi.get_player(), os.clock()
    local me = windower.ffxi.get_mob_by_target('me')
    if not p or not me then done(); return end
    if last and ((me.x - last[1]) ^ 2 + (me.y - last[2]) ^ 2) > 0.0004 then moved = now end
    last = {me.x, me.y}
    if p.status == 2 or p.status == 3 or p.status == 5 or p.status == 85 then done(); return end
    if now - since > 30 then chat('Gave up on ' .. (want.sneak and want.invis and 'Sneak and Invisible' or want.sneak and 'Sneak' or 'Invisible') .. '.'); done(); return end
    if not J then next_(p); if not J then return end end
    local a = J.a
    local landed = has(p, ID[J.what])
    if landed and a.both and J.sent and want.sneak and want.invis then landed = has(p, 71) and has(p, 69) end
    if landed then
        want[J.what] = nil
        next_(p)
        return
    end
    if J.sent then
        if now - J.sent < TIMEOUT[a.type] then return end
        if J.tries >= 2 then failed[a.name] = true; next_(p); return end      -- (didn't land twice: the next best)
        J.sent = nil
    end
    if p.status > 1 or casting and now < busy_till or now < busy_till then return end
    if a.type ~= 'ja' and now - moved < 0.3 then   -- spells and items need you standing still
        if not told and now - since > 1.2 then told = true; chat('Stand still a moment: ' .. a.name .. ' needs it.') end
        return
    end
    if a.both and has(p, 71) then q.ask_game(0x0F1, {['Buff'] = 71}); busy_till = now + 0.4; return end      -- (it won't take over a Sneak that's on)
    if a.type == 'item' then
        local bag, slot = where(a.id)
        if not bag then failed[a.name] = true; next_(p); return end
        if bag ~= 0 then                           -- in another bag: one is moved to your inventory first
            local inv = windower.ffxi.get_bag_info(0)
            if inv and inv.count >= inv.max then failed[a.name] = true; chat('Your inventory is full: ' .. a.name .. ' can\'t be taken out of the other bag.'); next_(p); return end
            windower.ffxi.get_item(bag, slot, 1)
            busy_till = now + 0.6
            J.pulls = (J.pulls or 0) + 1
            if J.pulls > 5 then failed[a.name] = true; next_(p) end
            return
        end
    end
    if not from then q.chat('Using ' .. a.name .. (J.tries > 0 and ' again.' or '.')) end
    windower.send_command(('input /%s "%s" <me>'):format(a.type, a.name))
    J.sent, J.tries, busy_till = now, J.tries + 1, now + 0.5
end)
windower.register_event('action', function(act)
    if not next(want) then return end
    local p = windower.ffxi.get_player()
    if not p or act.actor_id ~= p.id then return end
    local now, c = os.clock(), act.category
    if c == 7 or c == 8 or c == 9 or c == 12 then  -- starting something
        if act.param == 28787 then casting, busy_till = false, now + 1; if J and J.sent then J.sent = now - TIMEOUT[J.a.type] + 1 end      -- (interrupted)
        else casting, busy_till = true, now + 10 end
    elseif c >= 2 and c <= 5 then casting, busy_till = false, now + LOCK.ma
    elseif c == 6 or c == 14 or c == 15 then busy_till = now + LOCK.ja end
end)
windower.register_event('zone change', 'job change', 'logout', function() done(); casting, busy_till, seen = false, 0, {} end)
end

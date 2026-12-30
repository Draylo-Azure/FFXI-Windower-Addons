-- gmicon.lua: the GM icon before your own name while a tool on this PC has GM mode on for you. (c) 2026 Draylo, BSD 3-Clause.
-- Off until you turn it on. The server doesn't know about that mode, so it can't be seen in what the
-- game is sent: it's read from the flags the game keeps about you (libs/_LibraMe.dll, which only reads). Which flag it is gets learned
-- once: 2 seconds with the mode on, 2 with it off, and what was there only while it was on is it.
local H = ...                                            -- set(), keep(), msg(words), words(index, id)
local G = {}
local LONG, MOST = 2, 12                                 -- seconds of looking; more flags than this can't all be it (you moved)
local BIT = {}
for d = 0, 15 do BIT[('%X'):format(d)] = {math.floor(d / 8) % 2, math.floor(d / 4) % 2, math.floor(d / 2) % 2, d % 2} end
local look                                               -- while it looks: {on, till, n, seen = {place -> times}}
local got = {}                                           -- what each look found: on / off -> {n, seen}
local seen_t, at, rule, rule_of = -1e9, -1e9, nil, nil
-- a flag's place: which letter (1 to 512) and which bit of it, as one number
local function bits(s, f) for p = 1, #s do local b = BIT[s:sub(p, p)]; if b then for k = 1, 4 do if b[k] == 1 then f(p * 4 + k) end end end end end
local function read()
    local me = windower.ffxi.get_mob_by_target('me')
    if not me or (me.index or 0) == 0 then return nil end
    local ok, s = pcall(H.words, me.index, me.id)
    return ok and type(s) == 'string' and #s == 512 and s or nil
end
local function rules()                                   -- the learned one, from the settings: "0x12C:31 0x12C:30"
    local o = H.set()
    if rule_of ~= o.gmflag then
        rule_of, rule = o.gmflag, nil
        local l = {}
        for a, b in tostring(o.gmflag or ''):gmatch('0x(%x+):(%d+)') do
            a, b = tonumber(a, 16), tonumber(b)
            if a >= 0x100 and a < 0x200 and a % 4 == 0 and b < 32 then l[#l + 1] = {(a - 0x100) * 2 + 8 - math.floor(b / 4), 4 - b % 4} end
        end
        if #l > 0 and #l <= MOST then rule = l end
    end
    return rule
end
local function name_of(p) local c, k = math.floor((p - 1) / 4), (p - 1) % 4 + 1; return ('0x%X:%d'):format(0x100 + math.floor((c - 1) / 8) * 4, (7 - (c - 1) % 8) * 4 + 4 - k) end
local function finish()
    local a, b = got.on, got.off
    if not a or not b then
        H.msg('Seen with GM mode ' .. (a and 'on' or 'off') .. '. Now turn it ' .. (a and 'off' or 'on') .. ', stand still and type //libra name gm ' .. (a and 'off' or 'on'))
        return
    end
    local l = {}
    for p, n in pairs(a.seen) do if n >= a.n / 2 and not b.seen[p] then l[#l + 1] = p end end
    got = {}
    if #l == 0 then H.msg('Nothing was different between the two. Was GM mode really on, and then off? Start again with //libra name gm on'); return end
    if #l > MOST then H.msg('Too much was different (' .. #l .. '), so you may have moved. Stand still and start again with //libra name gm on'); return end
    table.sort(l)
    for i, p in ipairs(l) do l[i] = name_of(p) end
    local o = H.set()
    o.gmflag = table.concat(l, ' ')
    H.keep()
    H.msg('Learned (' .. o.gmflag .. '). The GM icon is ' .. (o.gmicon and 'on: turn GM mode on and it comes before your name.' or 'still off. //libra name gm switches it on.'))
end
function G.tick(now)
    if look then
        local s = read()
        if s then look.n = look.n + 1; bits(s, function(p) look.seen[p] = (look.seen[p] or 0) + 1 end) end
        if now >= look.till then
            local q = look
            look = nil
            if q.n < 10 then H.msg('Your character couldn\'t be read. Try again in a moment.') else got[q.on and 'on' or 'off'] = {n = q.n, seen = q.seen}; finish() end
        end
        return
    end
    if not H.set().gmicon or now - at < 0.1 then return end
    at = now
    local l = rules()
    local s = l and read()
    if not s then return end
    for _, q in ipairs(l) do if BIT[s:sub(q[1], q[1])][q[2]] ~= 1 then return end end
    seen_t = now
end
function G.on(now) return H.set().gmicon and rules() ~= nil and now - seen_t < 1 end        -- (held a second: the game's updates can clear it for a moment)
function G.switch(v)
    local o = H.set()
    o.gmicon = v and true or false
    seen_t = -1e9
    if o.gmicon and not rules() then H.msg('First it has to learn which flag it is, once: turn GM mode on, stand still and type //libra name gm on') end
end
function G.command(b)
    if b == 'on' or b == 'off' then
        look = {on = b == 'on', till = os.clock() + LONG, n = 0, seen = {}}
        H.msg('Looking for 2 seconds, with GM mode ' .. b .. ': stand still.')
        return
    end
    G.switch(not H.set().gmicon)
    H.keep()
    H.msg('The GM icon before your own name: ' .. (H.set().gmicon and 'on' or 'off') .. '.' .. (rules() and ' To learn the flag again: //libra name gm on (with GM mode on), then //libra name gm off.' or ''))
end
return G

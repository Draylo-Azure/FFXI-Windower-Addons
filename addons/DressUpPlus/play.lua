-- //dup play: what you (or a trust) can do, shown without a fight. Only a message to this window's own game, as the server would
-- send it; your other windows are told, so they see it on you, too. Nothing goes to the server
local SKILL_NAMES = {[1]="Fast Blade",[2]="Burning Blade",[3]="Red Lotus Blade",[4]="Shining Blade",[5]="Seraph Blade",[6]="Flat Blade",[7]="Circle Blade",[8]="Spirits Within",[9]="Vorpal Blade",[10]="Swift Blade",[11]="Savage Blade",[12]="Knights of Round",[13]="Death Blossom",[14]="Atonement",[15]="Expiacion",[16]="Combo",[17]="Shoulder Tackle",[18]="One Inch Punch",[19]="Backhand Blow",[20]="Raging Fists",[21]="Spinning Attack",[22]="Howling Fist",[23]="Dragon Kick",[24]="Asuran Fists",[25]="Final Heaven",[26]="Ascetics Fury",[27]="Stringing Pummel",[28]="Tornado Kick",[29]="Victory Smite",[30]="Shijin Spiral",[31]="Wasp Sting",[32]="Viper Bite",[33]="Shadowstitch",[34]="Gust Slash",[35]="Cyclone",[36]="Energy Steal",[37]="Energy Drain",[38]="Dancing Edge",[39]="Shark Bite",[40]="Evisceration",[41]="Mercy Stroke",[42]="Mandalic Stab",[43]="Mordant Rime",[44]="Pyrrhic Kleos",[45]="Aeolian Edge",[46]="Raging Axe",[47]="Smash Axe",[48]="Gale Axe",[49]="Avalanche Axe",[50]="Spinning Axe",[51]="Rampage",[52]="Calamity",[53]="Mistral Axe",[54]="Decimation",[55]="Onslaught",[56]="Primal Rend",[57]="Bora Axe",[58]="Cloudsplitter",[59]="Ruinator",[61]="Slice",[62]="Dark Harvest",[63]="Shadow of Death",[64]="Nightmare Scythe",[65]="Spinning Scythe",[66]="Vorpal Scythe",[67]="Guillotine",[68]="Cross Reaper",[69]="Spiral Hell",[70]="Catastrophe",[71]="Insurgency",[72]="Infernal Scythe",[73]="Quietus",[74]="Entropy",[76]="Shining Strike",[77]="Seraph Strike",[78]="Brainshaker",[79]="Starlight",[80]="Moonlight",[81]="Skullbreaker",[82]="True Strike",[83]="Judgment",[84]="Hexa Strike",[85]="Black Halo",[86]="Randgrith",[87]="Mystic Boon",[88]="Flash Nova",[89]="Dagan",[90]="Realmrazer",[91]="Shield Break",[92]="Iron Tempest",[93]="Sturmwind",[94]="Armor Break",[95]="Keen Edge",[96]="Weapon Break",[97]="Raging Rush",[98]="Full Break",[99]="Steel Cyclone",[100]="Metatron Torment",[101]="Kings Justice",[102]="Fell Cleave",[103]="Ukkos Fury",[104]="Upheaval",[106]="Hard Slash",[107]="Power Slash",[108]="Frostbite",[109]="Freezebite",[110]="Shockwave",[111]="Crescent Moon",[112]="Sickle Moon",[113]="Spinning Slash",[114]="Ground Strike",[115]="Scourge",[116]="Herculean Slash",[117]="Torcleaver",[118]="Resolution",[119]="Dimidiation",[121]="Double Thrust",[122]="Thunder Thrust",[123]="Raiden Thrust",[124]="Leg Sweep",[125]="Penta Thrust",[126]="Vorpal Thrust",[127]="Skewer",[128]="Wheeling Thrust",[129]="Impulse Drive",[130]="Geirskogul",[131]="Drakesbane",[132]="Sonic Thrust",[133]="Camlanns Torment",[134]="Stardiver",[136]="Heavy Swing",[137]="Rock Crusher",[138]="Earth Crusher",[139]="Starburst",[140]="Sunburst",[141]="Shell Crusher",[142]="Full Swing",[143]="Spirit Taker",[144]="Retribution",[145]="Gate of Tartarus",[146]="Vidohunir",[147]="Garland of Bliss",[148]="Omniscience",[149]="Tartarus Torpor",[150]="Myrkr",[151]="Blade Rin",[152]="Blade Retsu",[153]="Blade Teki",[154]="Blade To",[155]="Blade Chi",[156]="Blade Ei",[157]="Blade Jin",[158]="Blade Ten",[159]="Blade Ku",[160]="Blade Metsu",[161]="Blade Kamu",[162]="Blade Yu",[163]="Blade Hi",[164]="Blade Shun",[166]="Tachi Enpi",[167]="Tachi Hobaku",[168]="Tachi Goten",[169]="Tachi Kagero",[170]="Tachi Jinpu",[171]="Tachi Koki",[172]="Tachi Yukikaze",[173]="Tachi Gekko",[174]="Tachi Kasha",[175]="Tachi Kaiten",[176]="Tachi Rana",[177]="Tachi Ageha",[178]="Tachi Fudo",[179]="Tachi Shoha",[191]="Flaming Arrow",[192]="Piercing Arrow",[193]="Dulling Arrow",[195]="Sidewinder",[196]="Hot Shot",[197]="Split Shot",[198]="Sniper Shot",[200]="Slug Shot",[219]="Blast Arrow",[220]="Arching Arrow",[221]="Empyreal Arrow",[222]="Blast Shot",[223]="Heavy Shot",[224]="Detonator",[225]="Namas Arrow",[226]="Coronach",[227]="Trueflight",[228]="Leaden Salute",[229]="Numbing Shot",[230]="Sanguine Blade",[231]="Cataclysm",[232]="Refulgent Arrow",[233]="Chant Du Cygne",[234]="Jishnus Radiance",[235]="Wildfire",[236]="Rudras Storm",[237]="Requiescat",[238]="Exenterator",[239]="Shattersoul",[240]="Apex Arrow",[241]="Last Stand",[242]="Glory Slash",[243]="Uriel Blade"}     -- players' weapon skills, by the number of their animation (LandSandBoat's table)
return function(E, c)
    local P = {ends = {}, at = {}, was = {}}               -- show: {list, n, at, loop, w}; ends: spells to finish; at: where each one is in their list
    E.P = P
    P.SKILLS = SKILL_NAMES
    local st, me, msg, four = c.st, c.me, c.msg, c.four
    P.MARK = 0x50505544                          -- "this is for show": own_move leaves it alone
    -- (0.77.3) the game doesn't play an attack spell on oneself: the cast never got its end then, and they stood there casting on and on.
    -- So without a monster to cast it on it's one that's cast on oneself: Blaze Spikes, Utsusemi, Valor Minuet
    local ONESELF = {black = {'cabk', 249, 249}, ninjutsu = {'canj', 338, 338}, song = {'caso', 394, 394}}
    local CASTS = {white = {'cawh', 1, 1}, black = {'cabk', 144, 144}, summon = {'casm', 296, 288}, song = {'caso', 368, 368}, ninjutsu = {'canj', 320, 320}}

    -- whoever you have targeted gets it; nobody, yourself or somebody dead: it's done on the spot, as before
    local function aimed()
        local t = windower.ffxi.get_mob_by_target('t')
        if not t or not t.id or t.id == 0 or t.valid_target == false or t.hpp == 0 or t.status == 2 or t.status == 3 then return nil end
        return t
    end
    function P.message(id, kind, arg, k, anim, to)   -- to: on whom (nil: on themselves)
        if kind == 11 and E.as_shown then anim = E.as_shown(id, anim) end      -- (0.70.62: a move of its own made again for the body shown)
        local d = '\40\18\0\0\36' .. ('\0'):rep(31)
        for _, q in ipairs({{40, 32, id}, {72, 10, 1}, {82, 4, kind}, {86, 32, arg}, {118, 32, (kind == 4 or kind == 8) and 0 or P.MARK}, {150, 32, to or id}, {182, 4, 1}, {189, 2, k}, {191, 12, anim}}) do
            d = c.with_bits(d, q[1], q[2], q[3])
        end
        return d
    end
    function P.act(...) windower.packets.inject_incoming(0x028, P.message(...)) end
    function P.told(f)                           -- one of your other windows shows something
        local id, kind, arg, k, anim = tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), tonumber(f[6]), tonumber(f[7])
        if not (id and kind and arg and k and anim) or not st().on or not st().share then return end
        local m = windower.ffxi.get_mob_by_id(id)
        if not m or not m.name or m.name == me() then return end
        local t = E.trusts[id]
        local n = t and E.trust_look(t) or not t and c.beast_now(m.name)
        if kind == 11 and not n and not (E.B and anim >= E.B.ROOM[1] and anim <= E.B.ROOM[2]) then return end  -- (here they look like somebody else)
        local to = tonumber(f[8])
        local late = kind == 11 and E.B and E.B.told(anim) or 0      -- (0.85: a borrowed one this window hasn't got yet)
        local function go() P.act(id, kind, arg, k, anim, to and windower.ffxi.get_mob_by_id(to) and to or nil) end      -- (the same target, if this window sees it)
        if late > 0 then coroutine.schedule(function() if st() and st().on then go() end end, late) else go() end
    end
    local function face(to)                      -- turn towards it: a real turn, like one of your own, so everybody sees it
        local p, m, t = windower.ffxi.get_player(), windower.ffxi.get_mob_by_target('me'), windower.ffxi.get_mob_by_id(to)
        if not E.opt('turn') or not p or p.status ~= 0 or not m or not t or not (m.x and m.y and t.x and t.y) then return end      -- (not in a fight or while resting)
        local x, y = t.x - m.x, t.y - m.y
        if x * x + y * y > 0.01 then windower.ffxi.turn(-math.atan2(y, x)) end
    end
    -- (0.81) The attacks of some monsters (the Leafkin's, Rosulatia's) aren't played by the game on oneself: without a target nothing was seen.
    -- So with nothing targeted a costume of theirs does them at whoever stands nearest: a monster, an NPC, a trust. Only on your screen
    local function nearest(w)
        local from, best, far = windower.ffxi.get_mob_by_id(w.id), nil, 30 * 30
        if not from or not from.x then return nil end
        for _, m in pairs(windower.ffxi.get_mob_array() or {}) do
            if m.id and m.id ~= w.id and m.valid_target and m.hpp ~= 0 and (m.spawn_type == 16 or m.spawn_type == 2 or m.spawn_type == 14) and (m.name or '') ~= '' and m.x then
                local d = (m.x - from.x) ^ 2 + (m.y - from.y) ^ 2
                if d < far then best, far = m, d end
            end
        end
        return best
    end
    local function needs_one(n) local D = E.F and E.F.DRESSED or {}; for k, q in pairs(D) do if n == k or n == q.of then return true end end return false end
    local function act(w, kind, arg, k, anim, to)
        if not to then local t = aimed(); to = t and t.id ~= w.id and t.id or nil end
        if not to and kind == 11 and w.name and needs_one(w.me and c.beast_now(me()) or E.trusts[w.id] and E.trust_look(E.trusts[w.id])) and not E.move_kind(anim) then
            local t = nearest(w)
            if not t then return msg('This move needs somebody to hit: target someone, or stand near a monster or an NPC.') end
            P.act(w.id, kind, arg, k, anim, t.id)
            if st().share then c.say('act', w.id, kind, ('%d'):format(arg), k, anim, t.id) end
            return
        end
        if to == w.id then to = nil end
        if to and w.me then face(to) end
        P.act(w.id, kind, arg, k, anim, to)
        if st().share then c.say('act', w.id, kind, ('%d'):format(arg), k, anim, to or '') end
    end

    -- (0.74) how you come and go: on yourself, whatever you have targeted, and in your other windows
    function P.mine(kind, arg, k, anim) local p = windower.ffxi.get_player(); if p then act({id = p.id}, kind, arg, k, anim, p.id) end end

    -- who, and what they can do
    local function myself()
        local p = windower.ffxi.get_player()
        return p and {id = p.id, name = me(), me = true}
    end
    local function body(w)                       -- the monster's number, or nil: a person
        if w.me then return c.beast_now(me()) end
        return E.trusts[w.id] and E.trust_look(E.trusts[w.id])
    end
    local function name_of(n, a) return E.move_name(n, a) or 'Move ' .. a end
    function P.moves(w)                          -- {name, message kind, argument, result kind, animation, seconds}
        local n, l = body(w), {}
        if n then
            for _, a in ipairs(E.fitting(n) or {}) do l[#l + 1] = {name_of(n, a), 11, 1, 2, a, n} end
            return l, n
        end
        local a, b
        if w.me then a, b = E.my_skills() else local look = E.trust_wears(E.trusts[w.id]); if look then a, b = E.trust_skills(look) end end
        for i = a or 1, b or 0 do if SKILL_NAMES[i] then l[#l + 1] = {SKILL_NAMES[i], 3, 1, 3, i} end end
        return l, nil
    end
    local function swings(w)
        local n, l = body(w), {}
        if n then for k, i in ipairs(E.swings(n)) do l[k] = {'Attack ' .. k, 1, E.swing_name(n, i) or four('atk0'), 1, i, n} end
        else l[1] = {'Attack', 1, four('atk0'), 1, 0} end
        return l
    end
    local function long(q)
        if q[2] == 11 then return E.lasts(q[6], q[5]) elseif q[2] == 1 then return math.max(1.5, q[6] and E.swings(q[6]).long or 0) end
        return 4
    end
    local function go(w, q, to)                  -- -> how much later it comes
        -- (0.70.100) a taught NPC with a body of its own for a fight (the Star Sybil): its teacher's moves only fit that one. So that one first
        local late = w.me and q[6] and (q[2] == 11 or q[2] == 1) and E.fight_for(q[6], q[2] == 11 and q[5] or -1, long(q)) or 0
        if late > 0 then
            coroutine.schedule(function()
                if not st() or not st().on or body(w) ~= q[6] then return end
                if q[2] == 11 then E.watch(w.id, w.name .. ' (played)', q[6], q[5]) end
                act(w, q[2], q[3], q[4], q[5], to)
            end, late)
            return late
        end
        if w.me and q[2] == 11 then E.watch(w.id, w.name .. ' (played)', q[6], q[5]) end
        act(w, q[2], q[3], q[4], q[5], to)
        return 0
    end
    function P.show_move(a, n)                   -- (0.85) a borrowed move, on your target or on the spot
        local w = myself()
        if w and n then go(w, {name_of(n, a), 11, 1, 2, a, n}) elseif w then act(w, 11, 1, 2, a) end
    end
    function P.show_skill(i) local w = myself(); if w then act(w, 3, 1, 3, i) end end      -- (0.85.2) a weapon skill of yours, the same way
    local function find(w, text)                 -- a move by name: their own first, then any other monster's that their body can do
        local s = E.squash(text)
        local own, n = P.moves(w)
        for _, how in ipairs({'same', 'start', 'in'}) do
            for k, q in ipairs(own) do
                local at = E.squash(q[1]):find(s, 1, true)
                if how == 'same' and E.squash(q[1]) == s or how == 'start' and at == 1 or how == 'in' and at then return q, k end
            end
        end
        local near = E.close_to(text, own)
        if near[1] then for k, q in ipairs(own) do if q == near[1][1] then return q, k end end end
        if not n then return nil, 'No weapon skill of this weapon is called that. //dup play list names them.' end
        P.all = P.all or {}
        if #P.all == 0 then for a, name in pairs(E.monsters().names or {}) do P.all[#P.all + 1] = {name, a} end; table.sort(P.all, function(a, b) return a[2] < b[2] end) end
        local m, known = E.dll(), false
        local function try(a, name)
            known = true
            if m and m.fits(tostring(n), tostring(a)) == '2' then return {name, 11, 1, 2, a, n} end
        end
        for _, how in ipairs({'same', 'start', 'in'}) do
            for _, e in ipairs(P.all) do
                local q = E.squash(e[1])
                local at = q:find(s, 1, true)
                if how == 'same' and q == s or how == 'start' and at == 1 or how == 'in' and at then
                    local r = try(e[2], e[1])
                    if r then return r end
                end
            end
        end
        for i, e in ipairs(E.close_to(text, P.all)) do if i > 12 then break end; local r = try(e[1][2], e[1][1]); if r then return r end end
        return nil, known and 'There is a move called that, but this body can\'t do it.' or 'No move is called that. //dup play list names this monster\'s own.'
    end

    function P.stop(quiet)
        local had = P.show ~= nil
        P.show = nil
        for id, e in pairs(P.ends) do P.ends[id] = nil; act(e.w, 4, e[2], 0, e[3], e.to) end      -- (a spell always gets its end, or they'd stay in that pose)
        if not quiet then msg(had and 'Stopped.' or 'Nothing is playing.') end
    end
    local function cast(w, kind)
        local q = CASTS[kind]
        if not q then return msg('//dup play cast white | black | summon | song | ninjutsu') end
        if P.ends[w.id] then return end
        local t = aimed()
        if ONESELF[kind] and not (t and t.spawn_type == 16 and t.id ~= w.id) then q, t = ONESELF[kind], nil end
        act(w, 8, four(q[1]), 0, 0)
        P.ends[w.id] = {q[1], q[2], q[3], w = w, to = t and t.id or w.id, at = os.clock() + 2.5}
        msg(w.name .. ': ' .. kind .. ' magic.')
    end
    function P.tick(now)
        for id, e in pairs(P.ends) do if now >= e.at then P.ends[id] = nil; act(e.w, 4, e[2], 0, e[3], e.to) end end
        local s = P.show
        if not s or now < s.at then return end
        local p = windower.ffxi.get_player()
        if not st().on and s.n0 or body(s.w) ~= s.n0 or s.w.me and p and p.status ~= 0 and p.status ~= s.status or not s.w.me and not E.trusts[s.w.id] then P.show = nil; return end
        local q = s.list[s.k]
        if not q then
            if not s.loop then P.show = nil; return end
            s.k, q = 1, s.list[1]
        end
        s.k = s.k + 1; P.at[s.w.id] = s.k - 1
        s.at = now + go(s.w, q) + long(q) + 0.7
    end
    local function random(w)
        local l = P.moves(w)
        if #l == 0 then return nil end
        local k = math.random(#l)
        if #l > 1 and k == P.at[w.id] then k = k % #l + 1 end
        P.at[w.id] = k
        return l[k]
    end
    function P.surprise(to) local w = myself(); local q = w and random(w); if q then go(w, q, to) end end      -- (another window asked everybody; to: on its target)

    function P.command(a, i, who)                -- a: the words, from i on. who: a trust, or nil for you
        local cmd, arg = (a[i] or ''):lower(), (a[i + 1] or ''):lower()
        local text = table.concat(a, ' ', i)
        local trusts = {}
        for _, t in ipairs(E.trust_list('all')) do if who == '@' and not t.pet or who == '@~' and t.pet or t.who == who then trusts[#trusts + 1] = {id = t.id, name = t.name} end end
        if who and #trusts == 0 then return msg(who:sub(1, 2) == '@~' and 'No such pet is out.' or 'No trust of that name is here.') end
        if cmd == 'stop' then return P.stop() end
        if not who and (cmd == 'trusts' or cmd == 'trust') then return P.command(a, i + 1, '@') end
        if not who and (cmd == 'pet' or cmd == 'pets') then return P.command(a, i + 1, '@~') end
        if not who and (cmd == 'party' or cmd == 'everyone' or cmd == 'together') then
            P.surprise()
            for _, t in ipairs(E.trust_list('all')) do local w = {id = t.id, name = t.name}; local q = random(w); if q then go(w, q) end end
            local t = aimed()
            c.say('actnow', t and t.id or '')
            return msg('Everyone at once' .. (t and ', on ' .. t.name or '') .. '.')
        end
        if (who == '@' or who == '@~') and (#trusts > 1 or cmd == '') then         -- all of them
            if cmd == 'attack' or cmd == 'cast' then for _, w in ipairs(trusts) do if cmd == 'cast' then cast(w, arg == '' and 'white' or arg) else go(w, swings(w)[1] or {}) end end return end
            local l = {}
            for _, w in ipairs(trusts) do
                local q
                if cmd == '' or cmd == 'random' or cmd == 'next' or cmd == 'all' then q = random(w) else q = find(w, text) end
                if q then go(w, q); l[#l + 1] = w.name .. ': ' .. q[1] end
            end
            return msg(#l > 0 and table.concat(l, ', ') .. '.' or 'None of them can do that.')
        end
        local w = trusts[1] or myself()
        if not w then return end
        local l, n = P.moves(w)
        if P.was[w.id] ~= (n or 0) then P.was[w.id], P.at[w.id] = n or 0, nil end      -- (somebody else now: from the first one)
        local whose = w.me and '' or w.name .. ': '
        if cmd == 'cast' then return cast(w, arg == '' and 'white' or arg) end
        if cmd == 'attack' or cmd == 'attacks' or cmd == 'swing' then
            l = swings(w)
            if #l == 0 then return msg(whose .. 'No normal attacks, only moves.') end
            P.hit = (P.hit or 0) % #l + 1
            local q = l[tonumber(arg) or P.hit] or l[1]
            go(w, q); return msg(whose .. q[1] .. ' of ' .. #l .. '.')
        end
        if #l == 0 then return msg(whose .. (n and 'This monster has no moves of its own. //dup play attack, or //dup play <move> for another one\'s.' or 'Nothing to play: no monster, and no weapon with weapon skills.')) end
        if cmd == 'list' then
            local s = {}
            for k, q in ipairs(l) do s[k] = k .. ' ' .. q[1] .. (n and (' (%.0f s)'):format(long(q)) or '') end
            return msg(whose .. table.concat(s, ', '))
        end
        if cmd == 'all' or cmd == 'loop' then
            P.show = {list = l, k = 1, at = 0, loop = cmd == 'loop', w = w, n0 = n, status = (windower.ffxi.get_player() or {}).status}
            local s = 0
            for _, q in ipairs(l) do s = s + long(q) + 0.7 end
            return msg(('%s%d moves, about %d seconds%s. //dup play stop ends it.'):format(whose, #l, s, cmd == 'loop' and ', over and over' or ''))
        end
        local k, q, why = P.at[w.id] or 0, nil, nil
        if k > #l then k = 0 end
        if cmd == '' or cmd == 'next' then k = k % #l + 1
        elseif cmd == 'prev' or cmd == 'back' then k = (k - 2) % #l + 1
        elseif cmd == 'again' then k = math.max(k, 1)
        elseif cmd == 'random' then q = random(w); k = P.at[w.id]
        elseif tonumber(cmd) then k = math.floor(tonumber(cmd)); if not (k >= 1 and k <= #l) then return msg('1 to ' .. #l .. ', please.') end
        else q, why = find(w, text); if not q then return msg(whose .. why) end; k = why end
        P.show = nil
        q = q or l[k]
        if type(k) == 'number' then P.at[w.id] = k end
        go(w, q)
        local t = aimed()
        msg(('%s%s%s%s%s'):format(whose, q[1], t and t.id ~= w.id and ' on ' .. (t.name or 'your target') or '', type(k) == 'number' and (' (%d of %d)'):format(k, #l) or ', another monster\'s move', n and (', %.1f seconds.'):format(long(q)) or '.'))
    end
    return P
end

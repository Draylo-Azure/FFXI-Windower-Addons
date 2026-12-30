-- altsync.lua - //adm sync for characters that aren't logged in, like the others on the same account. Part of AddonManager (Draylo).
--
-- The usual sync reaches the game windows that are open. Two characters on one account can never be on at the same time, so a character
-- that isn't logged in gets its settings files changed instead: this character's look and options go in, and what is that character's own
-- (gear sets, plans, favourites, mounts, learned times, collections...) stays as it was. It finds them ready at its next login.
-- Files are only ever read as text here; nothing in them is run.
return function(d)
    local M = {}
    local ROOT = windower.windower_path .. 'addons\\'
    local function set(s) local t = {}; for w in s:gmatch('%S+') do t[w:lower()] = true end return t end
    -- keep: everything is copied except these.   only: just these.   also: these besides position, size, theme and fonts.   Addons not listed: position, size, theme and fonts only
    local RULE = {
        anon = {keep = set 'ids lsitems mine party titled members open on'},
        avatarhud = {keep = {}},
        buffbar = {only = set 'groups group_color size small big row theme times long_times panel backs game_hidden icon_source cover_timers menu_shrink in_menus favor_style big_ids placed in_macro order_mode custom_order arr_start arr_divider arrw setw order_rolls order_songs order_runes order_am order_top pins gb_style gb_effect gb_size gb_fill'},
        dressupplus = {only = set 'favs pool never x y scale theme way mount share job sets opt blink swaps fit small sm'},
        equipviewerplus = {keep = set 'synced'},
        hoxne = {only = set 'pos font_size icon_size show_gil auto_reuse'},
        infobarplus = {keep = {}},
        invspaceplus = {keep = set 'synced curwin'},
        libra = {keep = set 'learned dur lhist ctime lite synced'},
        minimap = {keep = set 'show mog_at'},
        randommountplus = {only = set 'mode auto sounds music_on blocked favs music theme scale x y font anim fsongs sm'},
        reraise = {keep = set 'last_source'},
        skillchainsplus = {keep = {}},
        timersplus = {keep = set 'learned lhist selfdur naked_skill3 skill_base synced'},
        treasurepool = {keep = {}},
        vanish = {also = set 'sm'},
        wyvhud = {keep = set 'wyvern_name'},
        xivparty = {keep = {}},
    }
    M.RULE = RULE
    -- a character's other files in there (logs, histories, places...), never settings
    local NOT_SETTINGS = {'^ki_', '^aby_', '^atma_', '^share_', '^live_', '^lengths_', '^history_', '^grab_', '^sw_', '^views_', '^display_', '^fit_', '_chat%.', '^places_', '^pages_'}
    local function wanted(rule, key)
        key = key:lower()
        if not rule then return d.is_display(key) end
        if rule.also then return rule.also[key] or d.is_display(key) end
        if rule.only then return rule.only[key] or false end
        return not rule.keep[key]
    end
    local function names_in(dir) local ok, l = pcall(windower.get_dir, dir); return ok and type(l) == 'table' and l or {} end

    ---- xml: <settings><global>..</global><name>..</name></settings>. What this character really uses (its own section over global)
    ---- goes into the other's <global>, and the same things leave the other's own section
    local function sections(text)
        local root = d.xml_parse(text)
        local st = root and d.child(root, 'settings')
        if not st then return nil end
        local by = {}
        for _, k in ipairs(st.kids) do if k.tag then by[k.tag:lower()] = k end end
        return root, st, by
    end
    local function xml_new(src, old, from, rule)
        local _, _, a = sections(src)
        if not a or not a.global then return nil end
        local base = d.deep_copy(a.global)
        if a[from] then d.merge_into(base, a[from]) end
        old = old or ('<?xml version="1.1" ?>\n<settings>\n    <global>\n    </global>\n</settings>\n'):gsub('\n', src:find('\r\n', 1, true) and '\r\n' or '\n')
        local root, st, b = sections(old)
        if not b then return nil end
        local g = b.global
        if not g then g = {tag = 'global', open = '<global>', kids = {}}; table.insert(st.kids, 1, g) end
        for _, n in ipairs(base.kids) do
            if n.tag and wanted(rule, n.tag) then
                local _, at = d.child(g, n.tag)
                if at then g.kids[at] = d.deep_copy(n)
                else
                    local pos = #g.kids + 1
                    for i, k in ipairs(g.kids) do if k.tag and k.tag > n.tag then pos = i; break end end
                    table.insert(g.kids, pos, d.deep_copy(n))
                end
                for i = #st.kids, 1, -1 do
                    local sec = st.kids[i]
                    if sec.tag and sec ~= g then
                        local _, si = d.child(sec, n.tag)
                        if si then table.remove(sec.kids, si) end
                        if not d.has_elements(sec) then table.remove(st.kids, i) end
                    end
                end
            end
        end
        return d.xml_text(root, old:find('\r\n', 1, true) and '\r\n' or '\n', old:sub(-1) == '\n')
    end
    local function lua_new(src, old, rule)
        local l = d.lua_entries(src)
        if not l or not old or not d.lua_entries(old) then return nil end
        local vals = {}
        for _, e in ipairs(l) do if wanted(rule, e.key) then vals[#vals + 1] = e end end
        return d.lua_apply(old, vals)
    end

    -- what would change for one addon: a list of {path, old, new}, and whether it has files for each character at all
    function M.plan(name, from, to)
        local dir = ROOT .. name .. '\\data\\'
        local fk, tk = from:lower(), to:lower()
        local mine, real = d.files(dir, fk)
        local rule, out, has = RULE[name:lower()], {}, false
        for _, m in ipairs(mine) do
            local skip = false
            for _, p in ipairs(NOT_SETTINGS) do if m.file:lower():find(p) then skip = true end end
            local src = not skip and d.read(dir .. m.file)
            if src and #src < 3000000 then
                local a = m.file:lower():find(fk, 1, true)
                local cap = m.file:sub(a, a):match('%u')
                local who = cap and to:sub(1, 1):upper() .. to:sub(2):lower() or tk
                local fname = real[m.pre .. tk .. m.post] or (m.file:sub(1, a - 1) .. who .. m.file:sub(a + #fk))
                local old = d.read(dir .. fname)
                local ok, new
                if m.ext == 'xml' then ok, new = pcall(xml_new, src, old, fk, rule) else ok, new = pcall(lua_new, src, old, rule) end
                if ok and new then
                    has = true
                    if new ~= old then out[#out + 1] = {path = dir .. fname, old = old, new = new} end
                end
            end
        end
        return out, has
    end

    -- characters with settings on this PC: those with a list in AddonManager, and names with a file of their own in two or more of these
    local LOOK = {'MiniMap', 'Libra', 'InvSpacePlus', 'TimersPlus', 'EquipViewerPlus', 'Vanish', 'DressUpPlus', 'RandomMountPlus', 'Anon', 'AvatarHUD',
        'PhantomGemPlus', 'XivParty', 'WyvHUD', 'Reraise', 'BuffBar', 'PeculiarFoes', 'SkillchainsPlus', 'Hoxne'}
    local NOT_NAMES = set 'settings default defaults global auto data shared layout'
    local cache, cached = nil, -99
    function M.known()
        if cache and os.clock() - cached < 10 then return cache end
        local n, list, have = {}, {}, {}
        for _, a in ipairs(LOOK) do
            local here = {}
            for _, f in ipairs(names_in(ROOT .. a .. '\\data\\')) do
                local w = f:match('^(%a+)%.lua$') or f:match('^(%a+)%.xml$') or f:match('^settings_(%a+)%.xml$') or f:match('^hud_(%a+)%.xml$')
                if w and #w >= 3 and #w <= 15 and not NOT_NAMES[w:lower()] then here[w:lower()] = true end
            end
            for w in pairs(here) do n[w] = (n[w] or 0) + 1 end
        end
        local function add(w) if not have[w] then have[w] = true; list[#list + 1] = w:sub(1, 1):upper() .. w:sub(2) end end
        for w, c in pairs(n) do if c >= 2 then add(w) end end
        for _, w in ipairs(d.listed()) do add(w:lower()) end
        table.sort(list)
        cache, cached = list, os.clock()
        return list
    end
    return M
end

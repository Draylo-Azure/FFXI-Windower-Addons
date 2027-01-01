-- sweep.lua - empties the two folders MiniMap used until now (data/maps and data/mobs: thousands of files each), a few at a time. Part of MiniMap.
-- Only files with MiniMap's own names, only in its own data folder, and only the game window in front does it.
return function(V, q)
local todo, at, t0 = nil, 1, os.clock()
local DIRS = {{'data/maps/', {'^mm_[%w_%.]+%.tmp$', '^mmp_[%w_]+%.%a+$'}}, {'data/mobs/', {'^v[%da-e]_[%w_]+%.%a+$', '^v[%da-e]_[%w_]+%.%a+%.%w+%.?%a*$'}}}
local function gather()
    todo = {}
    for _, d in ipairs(DIRS) do
        local dir = windower.addon_path .. d[1]
        local l = windower.get_dir and windower.dir_exists(dir) and windower.get_dir(dir)
        for _, n in pairs(l or {}) do
            if type(n) == 'string' then for _, m in ipairs(d[2]) do if n:match(m) then todo[#todo + 1] = dir .. n; break end end end
        end
    end
end
windower.register_event('prerender', function()
    if todo and at > #todo or os.clock() - t0 < 60 or not q.in_focus() then return end
    if not todo then gather(); return end
    local stop = os.clock() + 0.0004
    repeat os.remove(todo[at]); todo[at] = false; at = at + 1 until at > #todo or os.clock() >= stop
end)
end

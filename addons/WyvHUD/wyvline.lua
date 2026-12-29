-- wyvline.lua - the red in-game line from you to your wyvern while its HP is low (part of WyvHUD).
--
-- Drawn in the 3D world by the renderer from TargetLines by MogSafe (MIT License), which includes
-- SceneHook by Broguypal (BSD 3-Clause License). libs/_TargetLines.dll is their unmodified
-- module, and the code below that feeds it follows TargetLines.lua. Their licence texts are in
-- TargetLines_LICENSE.md, next to this file. Thank you, MogSafe and Broguypal.
--
-- Works with or without the TargetLines addon loaded: WyvHUD keeps its own copy of the module
-- and draws under its own name, so the two don't overwrite each other's lines.
-- The module is only loaded the first time a line is wanted: without a wyvern in trouble nothing of it runs.

local M = {}

local native, load_error, looked
local function load_module()
    if looked then return end
    looked = true
    local path = windower.addon_path:gsub('\\', '/'):gsub('/+$', '')
    package.cpath = path .. '/libs/?.dll;' .. package.cpath
    local ok, result = pcall(require, '_TargetLines')
    if ok and type(result) == 'table' then
        for _, f in ipairs({'start', 'stop', 'bind_state', 'replace_state', 'version'}) do
            if type(result[f]) ~= 'function' then load_error = 'module is missing ' .. f end
        end
        if not load_error then
            local vok, v = pcall(result.version)
            if not vok or not tostring(v):match('^2%.') then load_error = 'module version ' .. tostring(v) end
        end
        if not load_error then native = result end
    else
        load_error = tostring(result)
    end
end

local started, bound_id, last_state = false, nil, ''
local target_id, uid, uid_t, write_t, start_t = nil, 0, 0, 0, -10
local COLOR = 0xFFFF2A20                 -- red

local function json_escape(v)
    return tostring(v):gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('[%c]', ' ')
end
local function model(m)
    if type(m and m.models) == 'table' then return tonumber(m.models[1]) or 0 end
    return tonumber(m and m.model) or 0
end
local function point(m)
    return ('{"id":%u,"index":%u,"name":"%s","x":%.4f,"y":%.4f,"z":%.4f,"hpp":%u,"facing":%.6f,"npc":%s,"race":%u,"model":%u,"model_size":%.3f,"model_scale":%.3f,"short_anchor":false,"floating_anchor":false}')
        :format(tonumber(m.id) or 0, tonumber(m.index) or 0, json_escape(m.name or ''),
            tonumber(m.x) or 0, tonumber(m.y) or 0, tonumber(m.z) or 0, tonumber(m.hpp) or 100,
            tonumber(m.facing) or 0, m.is_npc and 'true' or 'false', tonumber(m.race) or 0, model(m),
            tonumber(m.model_size) or 0, tonumber(m.model_scale) or 1)
end
local function encode(lines)
    local info = windower.ffxi.get_info() or {}
    local parts = {('"zone":%u,"settings":{"opacity":0.800,"timeout":1.500,"width":1.000,"glow":1.000,"sourceheight":-0.750,"targetheight":-1.350},"boneprobe":false,"lines":['):format(tonumber(info.zone) or 0)}
    for i, l in ipairs(lines) do
        if i > 1 then parts[#parts + 1] = ',' end
        parts[#parts + 1] = ('{"uid":%u,"source":%s,"target":%s,"kind":"special","color":%u,"timeout":%.3f}')
            :format(l.uid, point(l.source), point(l.target), COLOR, l.timeout)
    end
    parts[#parts + 1] = '],"rings":[],"probe_lines":[]}'
    return '{' .. table.concat(parts) .. '\n'
end

-- our own name for the module's state, so TargetLines' lines (same character) aren't replaced
local function state_id()
    local p = windower.ffxi.get_player()
    local info = windower.ffxi.get_info() or {}
    if not (p and p.name) or info.logged_in ~= true then return nil end
    return ('WyvHUD-%s-%s'):format(tostring(info.server or 0), p.name:gsub('[^%w]', '_'))
end

local function write(lines)
    if not (native and started and bound_id) then return end
    local s = encode(lines)
    if s == last_state then return end
    local ok, r = pcall(native.replace_state, s)
    if ok and tostring(r) == 'state replaced' then last_state = s else last_state = '' end
end

function M.available() load_module(); return native ~= nil end
function M.error() return load_error end

-- the mob id to draw to, or nil for no line
function M.set(id)
    if id then load_module() end
    target_id = id
end

function M.tick()
    if not native then return end
    local now = os.clock()
    if not started and now - start_t >= 2 then
        start_t = now
        local ok, r = pcall(native.start)
        started = ok and not tostring(r):lower():match('fail') and not tostring(r):lower():match('error')
    end
    if not started then return end
    local id = state_id()
    if id ~= bound_id then
        if bound_id then pcall(native.bind_state, 'off') end
        bound_id = nil
        if id then
            local ok, r = pcall(native.bind_state, id)
            if ok and tostring(r) == 'state bound' then bound_id = id; last_state = '' end
        end
    end
    if now - write_t < 0.05 then return end
    write_t = now
    local me = windower.ffxi.get_mob_by_target('me')
    local q = target_id and windower.ffxi.get_mob_by_id(target_id)
    if not (me and q and q.x) then write({}); return end
    if now - uid_t >= 1.2 then uid, uid_t = uid + 1, now end     -- a fresh line now and then, so it never fades out
    write({{uid = uid, source = me, target = q, timeout = 1.5}})
end

function M.stop()
    if not native then return end
    pcall(native.replace_state, encode({}))
    if bound_id then pcall(native.bind_state, 'off') end
    bound_id = nil
    -- (1.28.6) let go of the game's drawing before the module is unloaded, and wait for a line being drawn, as TargetLines does
    pcall(native.stop)
    started = false
end

return M

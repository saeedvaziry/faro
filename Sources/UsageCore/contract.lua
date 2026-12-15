-- Each call runs in a fresh state. Do not expose file access, dynamic loading,
-- hooks, or a way to catch the instruction-limit error to a provider.
local source, stage, text, json = ...
local yield = coroutine.yield
coroutine, dofile, loadfile, load, print, warn, collectgarbage = nil, nil, nil, nil, nil, nil, nil
pcall, xpcall, getmetatable, setmetatable, string.dump = nil, nil, nil, nil, nil

-- Helpers for CLI panels in which the heading, meter and reset can span rows.
function meter(block, default_remaining)
    if not block then return end
    local value, unit = block:lower():match("(%d+%.?%d*)%%%s*(%a*)")
    if not value then return end
    local left = unit == "left" or unit == "remaining" or (unit ~= "used" and default_remaining)
    local reset = block:match("[Rr]esets?%s*:?%s*([^\n│]+)")
    if reset then
        reset = reset:gsub("%s+$", ""):gsub("%)$", function(s)
            if not reset:find("%(") then return "" end
            return s
        end)
    end
    return { used = left and 100 - tonumber(value) or tonumber(value), reset = reset }
end

function section(text, heading, stop)
    local lower = text:lower()
    local first, last = lower:find(heading)
    if not first then return end
    local next_start = lower:find(stop, last + 1)
    return text:sub(first, next_start and next_start - 1 or last + 300)
end

local function describe(invocation, usage)
    local mode
    if invocation.rpc then
        assert(type(invocation.rpc) == "function" and not usage)
        mode = "rpc"
    elseif usage then
        assert(type(usage) == "function")
        mode = "interactive"
    end
    return { args = invocation.args, steps = invocation.steps, finish = invocation.finish, mode = mode }
end

local p = source()
if stage == "describe" then
    assert(p.read or p.usage)
    assert(p.usage or type(p.five_hour) == "function" or type(p.weekly) == "function" or type(p.windows) == "function")
    return { id = p.id, name = p.name, icon = p.icon, cli = p.cli,
             read = describe(p.read or {}, p.usage), canReset = type(p.reset) == "function" }
end
if stage == "reset" then return describe(p.reset()) end

-- Only the live session can yield to Swift. Loading and inspecting a script
-- never starts a CLI. The host checks each operation before writing anything.
if stage == "fetch" and p.usage then
    local terminal, screen = {}, nil
    function terminal:slash(name)
        screen = nil
        yield({ op = "slash", value = "/" .. name })
    end
    function terminal:waitForIdle(ms)
        screen = yield({ op = "idle", milliseconds = ms })
        return screen
    end
    function terminal:screen() return screen or self:waitForIdle() end
    local result = p.usage(terminal)
    if type(result) == "table" then return result end
    text = result or terminal:screen()
elseif stage == "fetch" or stage == "redeem" then
    local terminal = { idempotencyKey = stage == "redeem" and text or nil }
    function terminal:request(method, params)
        return yield({ op = "request", value = method, params = params })
    end
    function terminal:notify(method, params)
        yield({ op = "notify", value = method, params = params })
    end
    function terminal:fail(reason) yield({ op = "fail", value = reason }) end
    if stage == "redeem" then return p.reset().rpc(terminal) end
    json = p.read.rpc(terminal)
end

local limits = {}
local function add(id, label, value)
    if not value then return end
    if type(value) == "number" then value = { used = value } end
    limits[#limits+1] = { id = id, label = value.label or label, used = value.used,
                          reset = value.reset, resetAt = value.reset_at, window = value.window }
end
if p.five_hour then add("5h", "5 hours", p.five_hour(text, json)) end
if p.weekly then add("weekly", "Weekly", p.weekly(text, json)) end
if p.windows then
    for _, v in ipairs(p.windows(text, json) or {}) do add(v.id, v.label, v) end
end
local count, detail
if p.resets then count, detail = p.resets(text, json) end
return { limits = limits, resets = count, resetDetail = detail }

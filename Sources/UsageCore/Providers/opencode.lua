-- The CLI retrieves the workspace's allowance, not the local `stats` totals.
local function window(json, key)
    local data = json and (json.data or json)
    local m = data and data.go and data.go[key]
    if m then return { used = m.percent, reset_at = m.resetsAt and m.resetsAt / 1000 } end
end

return {
    id = "opencode", name = "OpenCode Go", icon = "opencode", cli = "opencode",
    read = { args = { "api", "experimental.usage.limits" } },
    five_hour = function(_, json) return window(json, "rolling") end,
    weekly = function(_, json) return window(json, "weekly") end,
    windows = function(_, json)
        local m = window(json, "monthly")
        if m then m.id, m.label = "monthly", "Monthly"; return { m } end
    end,
}

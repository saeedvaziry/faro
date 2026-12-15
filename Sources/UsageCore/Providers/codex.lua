-- Use the CLI's stdio protocol, not the interactive login or analytics picker.
local function connect(terminal)
    terminal:request("initialize", [[{
        "clientInfo":{"name":"ai-usage","version":"1.0"},
        "capabilities":{"explicitGatewayOauth":true}
    }]])
    terminal:notify("initialized")
    -- Older servers may silently ignore the capability. Don't poll those.
    local gateway = terminal:request("account/gatewayOAuth/read", "{}")
    if type(gateway) ~= "table" or type(gateway.required) ~= "boolean" then terminal:fail("unsupported") end
    if gateway.required and gateway.status ~= "succeeded" then terminal:fail("signIn") end
end

local function window(w, key)
    local mins = w.windowDurationMins
    local id, label = key, key == "primary" and "Primary" or "Secondary"
    if mins == 300 then id, label = "5h", "5 hours"
    elseif mins == 10080 then id, label = "weekly", "Weekly"
    elseif mins == 43200 then id, label = "monthly", "Monthly"
    elseif mins and mins > 0 then
        if mins % 1440 == 0 then label = (mins // 1440) .. " days"
        elseif mins % 60 == 0 then label = (mins // 60) .. " hours"
        else label = mins .. " min" end
    end
    return { id = id, label = label, used = w.usedPercent, reset_at = w.resetsAt,
             window = type(mins) == "number" and mins * 60 or nil }
end

return {
    id = "codex", name = "Codex", icon = "openai", cli = "codex",
    read = {
        args = { "app-server" },
        rpc = function(terminal)
            connect(terminal)
            return terminal:request("account/rateLimits/read", [[{"excludeResetCreditDetails":true}]])
        end,
    },
    windows = function(_, json)
        local limits = json and ((json.rateLimitsByLimitId or {}).codex or json.rateLimits)
        local result = {}
        for _, key in ipairs({ "primary", "secondary" }) do
            if limits and limits[key] then result[#result+1] = window(limits[key], key) end
        end
        return result
    end,
    resets = function(_, json)
        local summary = json and json.rateLimitResetCredits
        if summary then return summary.availableCount end
    end,
    reset = function()
        return {
            args = { "app-server" }, finish = { "reset" },
            rpc = function(terminal)
                connect(terminal)
                local reply = terminal:request("account/rateLimitResetCredit/consume",
                    '{"idempotencyKey":"' .. terminal.idempotencyKey .. '"}')
                if reply.outcome ~= "reset" then terminal:fail(reply.outcome or "unknown") end
                return reply.outcome
            end,
        }
    end,
}

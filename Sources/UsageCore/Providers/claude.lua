return {
    id = "claude", name = "Claude Code", icon = "claude", cli = "claude",
    read = {
        args = { "--safe-mode" },
        finish = { "% used", "% remaining" },
    },
    usage = function(terminal)
        terminal:slash("usage")
        terminal:waitForIdle()
        return terminal:screen()
    end,
    five_hour = function(text)
        return meter(section(text, "current session", "current week"))
    end,
    weekly = function(text)
        return meter(section(text, "current week %(all models%)", "current week")
                  or section(text, "current week[ \n]", "current week"))
    end,
    -- Per-model weeks, such as "Current week (Fable)" or "Current week (Sonnet only)".
    windows = function(text)
        local result, seen = {}, {}
        for name in text:gmatch("[Cc]urrent week %(([^)\n]+)%)") do
            local model = name:gsub("%s+only$", "")
            local id = "weekly_" .. model:lower():gsub("[^%w]+", "_")
            if model:lower() ~= "all models" and not seen[id] then
                seen[id] = true
                local heading = "current week %(" .. name:lower():gsub("%p", "%%%0") .. "%)"
                local limit = meter(section(text, heading, "current week"))
                if limit then
                    limit.id, limit.label, limit.window = id, model .. " · Weekly", 604800
                    result[#result+1] = limit
                end
            end
        end
        return result
    end,
    resets = function(text)
        local count = text:lower():match("(%d+) [^\n]-resets? available")
                   or text:match("/limit%-reset[^\n]-(%d+) left")
        return tonumber(count)
    end,
    -- /reset clears chat, not quota. Only surface the dedicated /limit-reset
    -- command after a grant was advertised and the user confirmed in the app.
    reset = function()
        return {
            args = { "--safe-mode" },
            steps = { { command = "/limit-reset" } },
            finish = { "Your limit has been reset", "Limit reset applied", "Your usage has been reset" },
        }
    end,
}

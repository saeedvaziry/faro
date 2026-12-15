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

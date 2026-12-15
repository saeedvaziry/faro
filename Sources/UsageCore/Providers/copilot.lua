-- Only interactive /usage displays account allowances. In particular, do not
-- send /usage as a -p prompt, or infer usage from session credit counters.
return {
    id = "copilot", name = "GitHub Copilot", icon = "copilot", cli = "copilot",
    read = {
        steps = { { command = "/usage" } },
        finish = { "% used", "% remaining", "% left" },
    },
    windows = function(text)
        local values = {}
        for line in text:gmatch("[^\n]+") do
            local heading = line:lower():gsub("^%s*", ""):gsub("^│%s*", "")
            local id, label
            if heading:match("^5[%s%-]*h") or heading:match("^session.-5[%s%-]*h") then
                id, label = "5h", "5 hours"
            elseif heading:match("^session[%s:]") then
                id, label = "session", "Session"
            elseif heading:match("^week[%s:]") or heading:match("^weekly[%s:]") then
                id, label = "weekly", "Weekly"
            elseif heading:match("^plan[%s:]") or heading:match("^monthly[%s:]") then
                id, label = "monthly", "Monthly"
            end
            if id and not heading:find("context") and not heading:find("tokens") and
               (heading:match("%%%s*used") or heading:match("%%%s*remaining") or heading:match("%%%s*left")) then
                local value = meter(line)
                if value then
                    value.id, value.label = id, label
                    values[id] = value
                end
            end
        end
        local result = {}
        for _, id in ipairs({ "5h", "session", "weekly", "monthly" }) do
            if values[id] then result[#result+1] = values[id] end
        end
        return result
    end,
}

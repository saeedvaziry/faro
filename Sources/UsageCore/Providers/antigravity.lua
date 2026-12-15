-- Each model family has its own allowance. Give the first family the
-- conventional IDs, and keep the others separately selectable in the menu.
return {
    id = "antigravity", name = "Antigravity", icon = "antigravity", cli = "agy",
    read = { args = { "usage", "--json" } },
    windows = function(_, json)
        local data = json and json.command and json.command.data
        local groups = data and data.groups or {}
        local result = {}
        for i, group in ipairs(groups) do
            for _, window in ipairs({ "5h", "weekly" }) do
                for _, b in ipairs(group.buckets or {}) do
                    if b.window == window and type(b.remaining_fraction) == "number" then
                        local name = (group.name or ""):gsub(" [Mm]odels$", "")
                        local label = window == "5h" and "5 hours" or "Weekly"
                        if #groups > 1 then label = name .. " · " .. label end
                        result[#result+1] = {
                            id = i == 1 and window or (b.id or i .. window), label = label,
                            used = 100 * (1 - b.remaining_fraction), reset = b.reset_time,
                            window = window == "5h" and 18000 or 604800,
                        }
                    end
                end
            end
        end
        return result
    end,
}

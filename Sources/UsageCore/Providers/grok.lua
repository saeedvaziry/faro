return {
    id = "grok", name = "Grok", icon = "grok", cli = "grok",
    read = {
        steps = { { command = "/usage" } },
        finish = { "Resets:", "% used", "% left" },
    },
    five_hour = function(text) return meter(section(text, "5%-hour limit", "weekly limit")) end,
    weekly = function(text) return meter(section(text, "weekly limit", "monthly limit")) end,
    windows = function(text)
        local m = meter(section(text, "monthly limit", "pay as you go"))
        if m then m.id, m.label = "monthly", "Monthly"; return { m } end
    end,
}

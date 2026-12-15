-- Replace the CLI name and field names with the ones your provider reports.
-- Expected output: {"session":34,"week":70,"weekly_reset":1800000000,"resets":1}
return {
    id = "my_assistant", name = "My Assistant", icon = "sparkles",
    cli = "my-assistant",
    read = { args = { "usage", "--json" } },
    five_hour = function(_, json)
        if json then return json.session end
    end,
    weekly = function(_, json)
        if json and json.week then return { used = json.week, reset_at = json.weekly_reset } end
    end,
    resets = function(_, json)
        if json then return json.resets end
    end,
    -- Optional. Only add this if the provider supports a real quota reset.
    -- reset = function()
    --     return { args = { "redeem-reset" }, finish = { "Reset applied" } }
    -- end,
}

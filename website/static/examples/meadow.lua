return {
  id = "meadow", name = "Meadow",
  icon = "leaf", cli = "printf",
  read = { args = { '{"session":34}' } },
  five_hour = function(_, json)
    if json then return json.session end
  end,
}

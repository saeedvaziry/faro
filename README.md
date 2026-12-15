# Bar

A menu bar app for macOS 26 or later, at [usebar.app](https://usebar.app). See how much of each AI coding tool's limits you have left, whether you are using it faster than the window refills, and when it refills. No Dock window, account setup in the app, token counts, or cost estimates.

## Run

With Xcode 26 or later and Swift 6.2 or later:

```sh
./Scripts/build.sh          # dist/Bar.app, com.usebar.app
./Scripts/build.sh debug    # dist/Bar Dev.app, com.usebar.dev
open dist/Bar.app
```

The script builds for this Mac and signs the app locally. You can move `dist/Bar.app` to Applications. The dev build keeps its own settings and support folder (`Bar Dev`), so it never touches the release app's data. Run `swift test` for the offline tests.

Click the menu bar item or press **Control–Option–U**. Escape goes back or closes the menu. Command–R refreshes it.

- **Overview** lists your tools in your order, each with one bar per window you chose to show (the most urgent window by default) and when it refills. Rows keep their size while readings load, so the menu does not jump.
- **Right-click a bar** to show or hide that window in the menu bar or the overview. Right-click the menu bar item for **Check for Updates…** and **Quit**.
- **Select a tool** for every window it reports, the forecast and available resets.
- **Settings** switches between used and remaining percentages, turns pace colours, alerts and menu bar icons on or off, and sets the refresh interval (15 minutes by default) and the shortcut. Drag tools to reorder them, switch them off, or open one to choose which windows appear in the menu bar and the overview, and its pace alerts. A tool shown nowhere is not polled.

Reset times are shown one way everywhere: a countdown under a day ("in 3h 8m"), then weekday and time ("Fri 9 AM"), then a date. The app reads the reset phrase each CLI prints when it takes the reading. If it can't, it shows the CLI's own text and no pace.

The first launch copies settings and Lua providers from the earlier `ai-usage` app. A tool whose CLI isn’t installed is left out of the overview; Settings marks it **Not installed**.

## Where the numbers come from

Install each CLI you want to use and sign in there. The app runs one CLI at a time in a native macOS pseudo-terminal and closes it after each check. It doesn’t launch a shell or Terminal.app.

The CLI handles authentication. The app doesn’t open auth files, read Keychain entries, or call provider services directly. It keeps readings and terminal output in memory. The CLIs may write their usual logs and session data.

| Provider | Terminal command | Limits when reported |
| --- | --- | --- |
| Claude Code | `claude --safe-mode` → `/usage` | Current session, all-model week |
| Codex | `codex app-server` → `account/rateLimits/read` | Reported windows, reset times and credit count |
| Grok | `grok` → `/usage` | Plan window, often weekly or monthly |
| Antigravity | `agy usage --json` (1.5.22+) | 5 hours and weekly per model group |
| OpenCode Go | `opencode api experimental.usage.limits` | Rolling 5 hours, weekly, monthly |
| GitHub Copilot | `copilot` → interactive `/usage` | Session, weekly and monthly plan limits |

Availability depends on the CLI version, language, and plan. Parsers target English output. The app never estimates a missing limit from activity. For example, a Copilot session is not called a five-hour window unless the CLI identifies it as such. OpenCode needs a CLI version with the experimental usage-limits operation.

**Interactive commands.** The app opens the CLI first. It waits for the CLI to control input, types `/`, and checks the new menu for the exact command. If the list is truncated, it types a partial name to filter it. It presses Return only after seeing the completed command in the input line. A prompt character or echoed text alone is not enough.

**Codex.** The app sets `explicitGatewayOauth: true` to disable automatic browser sign-in. It checks `account/gatewayOAuth/read` before reading limits. It never requests login or falls back to the interactive picker. If the CLI can’t confirm support, update Codex. If sign-in is required, do it in Codex and refresh.

If a row says **Check CLI**, select it for the specific error. For a folder trust prompt, run the CLI yourself in the folder its details show (`~/Library/Application Support/Bar/Terminal`, or the earlier `ai-usage/Terminal` folder if you used that app, so CLIs keep trusting it). If the menu or usage panel can’t be identified, the app stops rather than guessing. Interactive checks still count toward any provider rate limits.

A reset time is not a reset credit. **Use reset** appears only for a reported credit and a provider with a reset function. Confirming can spend a real credit. Codex selects the next available credit. Claude Code uses `/limit-reset`, not `/reset` (which clears a conversation).

If the CLI asks for another confirmation or doesn’t confirm success, check the result there before trying again. The app never retries a reset automatically.

## Add a Lua provider

1. Copy [Examples/provider.lua](Examples/provider.lua) and adapt it to your CLI. Lua 5.4 is built in.
2. In **Settings**, choose **Lua providers** at the bottom, then **Open folder**, save it as a `.lua` file. The folder is `~/Library/Application Support/Bar/Providers`.
3. Click **Reload**, review the file, and choose **Trust and enable**. Changes require approval again on reload.

**Only enable scripts you trust.** Lua does not get `io`, `os`, `require`, or the debug library. Enabled providers can still launch a program with their own arguments as your user. Use only a provider's own CLI and read-only usage commands in `read`.

### Contract

Return one table. `id` must be unique, use lowercase letters, digits, `_` or `-`, and start with a letter or digit. Set `name`, `icon` (an SF Symbol name or a built-in icon ID), `cli` (executable name, not a path), and `read` or `usage`.

Provide a limit parser from the first three rows below. Each parser receives `(text, json)`, where `json` is the decoded object or `nil`.

| Function | Return value |
| --- | --- |
| `five_hour(text, json)` | Percentage **used** from 0 to 100, a limit table, or `nil` |
| `weekly(text, json)` | Same format as `five_hour` |
| `windows(text, json)` | Array of extra limit tables with unique `id` and `label` |
| `resets(text, json)` | Available count, optionally followed by a short description; `nil` if unknown |
| `reset()` | An invocation with an explicit success phrase in `finish`; called only after confirmation |

A limit table is `{ used = 42, reset = "Friday 9am" }`. Instead of text, pass `reset_at` as Unix **seconds**. Add `window`, the window's length in seconds, so the app can show pace; `5h`, `weekly` and `monthly` IDs get one by default. `5h` and `weekly` are the IDs assigned by the first two functions. Keep the same IDs across refreshes.

For a command that exits, use `read = { args = { "usage", "--json" } }`. For an interactive CLI, put only launch arguments in `read.args`. Use `usage` to interact with the running CLI:

```lua
read = { finish = { "% used", "% remaining" } },
usage = function(terminal)
    terminal:slash("usage")
    terminal:waitForIdle()
    return terminal:screen()
end,
```

`slash` takes a command name without the `/` or arguments. `waitForIdle(ms)` waits for a new, stable screen (default 400 ms, range 50–5000). If supplied, one of the `finish` phrases must appear in a new row. `screen()` returns the latest settled screen, waiting if needed. Return its text for the parsers, or a complete `{ limits = ... }` result.

For a fixed interaction, `steps = { { command = "/usage" } }` in `read` uses the same checks. Steps require `finish`. A `when` list adds a text guard, and `require` adds a second required phrase. `key` steps (`up`, `down`, `enter`, `tab`, `escape`) must have a `when` guard.

For newline-delimited CLI protocols, `read.rpc` can call `terminal:request(method, params)` or `terminal:notify(method, params)`. Pass parameters as a JSON object string. A request returns its decoded result. See [codex.lua](Sources/UsageCore/Providers/codex.lua).

Each invocation has one 15-second deadline, a 1 MiB output cap and at most 12 operations. See [the bundled providers](Sources/UsageCore/Providers) for examples.

Built with [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm), [LuaSwift](https://github.com/tomsci/LuaSwift), and [Lobe Icons](https://github.com/lobehub/lobe-icons). Third-party licenses are in [Licenses](Licenses).

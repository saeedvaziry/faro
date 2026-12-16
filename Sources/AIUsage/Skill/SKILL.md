---
name: faro-provider
description: Write, test and fix Lua providers for Faro, the macOS menu bar app that shows AI coding tool limits. Use when asked to add a tool or CLI to Faro, make or change a .lua provider in Faro's Providers folder, or work out why a provider shows "Check CLI".
---

# Faro providers

<!-- Faro writes this file each time it starts. Edits here are replaced. -->

A provider is one Lua 5.4 file in this folder: `{{FOLDER}}`. Faro runs the provider's CLI in a pseudo-terminal, hands the output to the script, and shows the limits it returns. The `.lua` files next to this skill are the built-in providers. Read the one closest to the new tool before writing anything:

| Tool's output | Example |
| --- | --- |
| A command that prints JSON and exits | `antigravity.lua`, `opencode.lua` |
| An interactive CLI with a `/usage` panel | `claude.lua`, `grok.lua`, `copilot.lua` |
| A newline-delimited JSON-RPC server | `codex.lua` |

## Workflow

1. Find the CLI and the read-only command that reports its limits. Run it yourself and save the output, for example `tool usage --json > /tmp/tool-usage.txt`. Ask the user if the tool needs a sign-in you can't do.
2. Write `<id>.lua` in this folder. Keep the file under 64 KB.
3. Test the parsers on the saved output. This doesn't start the CLI:
   ```sh
   "{{FARO}}" parse <id>.lua /tmp/tool-usage.txt
   ```
4. Test the whole provider against the real CLI, the way Faro runs it:
   ```sh
   "{{FARO}}" check <id>.lua
   ```
   Both print JSON: the limits Faro would show, or `{"error": …}` with a non-zero exit status. Fix the script until `check` reports every limit the CLI shows, with sensible `used` values from 0 to 100 and a reset time.
5. Tell the user to open Faro, choose **Settings → Lua providers → Reload**, then **Review** and **Trust and enable** the new provider. Any later change to the file needs approval again.

Never call a command that spends or redeems a reset while testing. Never read auth files or tokens: the CLI handles sign-in.

## Contract

Return one table:

| Field | Value |
| --- | --- |
| `id` | Unique. Lowercase letters, digits, `_` or `-`, starting with a letter or digit, at most 48 characters |
| `name` | Shown in the menu, at most 48 characters |
| `icon` | An SF Symbol name, or a built-in icon: `claude`, `codex`, `grok`, `antigravity`, `opencode`, `copilot`, `openai` |
| `cli` | The executable's name, not a path. Faro finds it on the user's `PATH` |
| `read` | How to run the CLI (below) |

Then at least one limit parser. Each receives `(text, json)`: the CLI's output, and that output from its first `{` to its last `}` decoded as JSON, or `nil`.

| Function | Return value |
| --- | --- |
| `five_hour(text, json)` | Percentage **used**, 0 to 100, a limit table, or `nil`. Its id is `5h` |
| `weekly(text, json)` | Same as `five_hour`. Its id is `weekly` |
| `windows(text, json)` | Array of extra limit tables, each with a unique `id` and a `label` |
| `resets(text, json)` | Number of reset credits available, optionally followed by a short description; `nil` if unknown |
| `reset()` | Optional. An invocation with a success phrase in `finish`. Faro calls it only after the user confirms |

A limit table is `{ used = 42, reset = "Friday 9am" }`. Instead of reset text, give `reset_at` in Unix **seconds**. Add `window`, the window's length in seconds, so Faro can show pace; ids `5h`, `weekly` and `monthly` get one by default. Keep the same ids across refreshes. Never guess a limit the CLI doesn't report.

Two helpers are global: `meter(block, default_remaining)` reads `"42% used"` or `"58% left"` and a `Resets …` phrase from a block of text, and `section(text, heading, stop)` cuts the text from `heading` to `stop` (Lua patterns, matched in lower case).

### A command that exits

```lua
return {
    id = "my_tool", name = "My Tool", icon = "sparkles", cli = "my-tool",
    read = { args = { "usage", "--json" } },
    five_hour = function(_, json)
        if json then return json.session end
    end,
    weekly = function(_, json)
        if json and json.week then return { used = json.week, reset_at = json.weekly_reset } end
    end,
}
```

### An interactive CLI

Put only launch arguments in `read.args`, and drive the running CLI from `usage`:

```lua
read = { finish = { "% used", "% remaining" } },
usage = function(terminal)
    terminal:slash("usage")
    terminal:waitForIdle()
    return terminal:screen()
end,
```

`slash` takes a command's name without the `/`. Faro types `/`, checks the menu for the exact command, and presses Return only once the input line shows it. `waitForIdle(ms)` waits for a new, stable screen (400 ms by default, 50 to 5000). One of the `finish` phrases must then appear in a new row. `screen()` returns the latest settled screen. Return its text for the parsers, or a complete `{ limits = … }` result.

For a fixed interaction, `read.steps = { { command = "/usage" } }` does the same checks and requires `finish`. A step's `when` list adds a text guard and `require` a second required phrase. `key` steps (`up`, `down`, `enter`, `tab`, `escape`) need a `when` guard.

### A JSON-RPC CLI

For a newline-delimited protocol, `read.rpc = function(terminal) … end` can call `terminal:request(method, params)` and `terminal:notify(method, params)`. Pass `params` as a JSON object string. A request returns its decoded result, and `rpc` returns the object the parsers receive as `json`. See `codex.lua`.

### Limits

Each run has one 15-second deadline, a 1 MiB output cap and at most 12 operations. Scripts get no `io`, `os`, `require`, `load` or debug library: all they can do is run their own CLI with their own arguments.

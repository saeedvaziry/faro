<p align="center">
  <img src="Scripts/AppIcon.svg" width="128" height="128" alt="Faro app icon">
</p>

<h1 align="center">Faro</h1>

<p align="center">
  AI coding limits in your Mac's menu bar.<br>
  <a href="https://github.com/saeedvaziry/faro/releases/latest">Download</a> ·
  <a href="https://withfaro.app/guide">Guide</a> ·
  <a href="https://withfaro.app/lua">Lua providers</a>
</p>

Faro shows how much of each AI coding tool's limits you have left, whether you're using it faster than the window refills, and when it refills. It works with Claude Code, Codex, Grok, Antigravity, OpenCode and GitHub Copilot. Needs macOS 26 or later.

## Why Faro

- **No extra sign-in.** Faro never asks you to log in to Claude or anything else. It uses the CLIs you already signed in to.
- **Hands off your credentials.** No Keychain access, no tokens, no auth files. Faro never sees how you sign in.
- **Straight from the tool.** Faro asks each CLI for its usage the way you would, with `/usage`, so the numbers are the tool's own.
- **Any tool, with Lua.** Add a provider with a short Lua script, or let your coding agent write one for you.

## Build

```sh
./Scripts/build.sh          # dist/Faro.app
./Scripts/build.sh debug    # dist/Faro Dev.app, with its own settings
swift test
```

Releases: [docs/releasing.md](docs/releasing.md). Built with [Sparkle](https://sparkle-project.org), [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm), [LuaSwift](https://github.com/tomsci/LuaSwift) and [Lobe Icons](https://github.com/lobehub/lobe-icons). Licenses are in [Licenses](Licenses).

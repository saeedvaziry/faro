<p align="center">
  <img src="Scripts/AppIcon.svg" width="128" height="128" alt="Bar app icon">
</p>

<h1 align="center">Bar</h1>

<p align="center">
  AI coding limits in your Mac's menu bar.<br>
  <a href="https://github.com/saeedvaziry/bar/releases/latest">Download</a> ·
  <a href="https://usebar.app/guide">Guide</a> ·
  <a href="https://usebar.app/lua">Lua providers</a>
</p>

Bar shows how much of each AI coding tool's limits you have left, whether you're using it faster than the window refills, and when it refills. It reads Claude Code, Codex, Grok, Antigravity, OpenCode and GitHub Copilot through their own CLIs, and never touches your credentials. Add any other tool with a Lua script.

Needs macOS 26 or later.

## Build

```sh
./Scripts/build.sh          # dist/Bar.app
./Scripts/build.sh debug    # dist/Bar Dev.app, with its own settings
swift test
```

Releases: [docs/releasing.md](docs/releasing.md). Built with [Sparkle](https://sparkle-project.org), [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm), [LuaSwift](https://github.com/tomsci/LuaSwift) and [Lobe Icons](https://github.com/lobehub/lobe-icons). Licenses are in [Licenses](Licenses).

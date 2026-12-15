# Bar website

The homepage at `/` includes a simulated macOS menu bar with day and night views. The [user guide](guide.mjs) lives at `/guide` and the [Lua scripting guide](lua.mjs) at `/lua`. The demo uses sample readings and never runs local programs.

## Deploy to Cloudflare Pages

Connect [saeedvaziry/bar](https://github.com/saeedvaziry/bar) to [Cloudflare Pages](https://developers.cloudflare.com/pages/framework-guides/deploy-anything/). Use the repository root so the build can read the app’s artwork and bundled providers.

| Setting | Value |
| --- | --- |
| Framework preset | None |
| Production branch | Choose the branch you publish from |
| Root directory | Leave blank for the repository root |
| Build command | `node website/build.mjs && node website/check.mjs` |
| Build output directory | `website/dist` |

The build uses Node.js built-ins. It needs no package install, Swift compiler, API token, or app binary. Publish only the output directory. It contains the [Pages header rules](https://developers.cloudflare.com/pages/configuration/headers/) for Lua downloads and a [custom 404 page](https://developers.cloudflare.com/pages/configuration/serving-pages/) for unknown paths.

The Mac download buttons point to [the latest GitHub release](https://github.com/saeedvaziry/bar/releases/latest). Before launch, check that a public release with the Mac app is available at that URL. [GitHub updates the destination](https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases) when the latest release changes. The example download links save individual Lua files.

## Preview and check

Run the following from the repository root with Node.js 22 or later. The final command runs Cloudflare’s local Pages emulator.

```sh
node website/build.mjs
node website/check.mjs
npx wrangler pages dev website/dist --ip 127.0.0.1 --port 8788
```

Open [the homepage](http://127.0.0.1:8788/), [the guide](http://127.0.0.1:8788/guide), or [the Lua tutorial](http://127.0.0.1:8788/lua). The site uses root-relative links and extensionless routes. Rebuild after changing source files. The check verifies internal links, section anchors, the release URL and the contents of the downloadable examples.

## Editing

- [layout.mjs](layout.mjs) defines navigation, the theme, the release link, and provider metadata.
- [home.mjs](home.mjs) and [static/demo.js](static/demo.js) implement the menu preview and pace slider. Use `/?theme=night` or `/?theme=day` to preview either appearance. Add `&view=settings#preview` to open Settings.
- The build reads the [app icon](../Scripts/AppIcon.svg), [provider icons](../Sources/AIUsage/Icons), [Lua providers](../Sources/UsageCore/Providers), [CLI template](../Examples/provider.lua) and [Meadow example](static/examples/meadow.lua) directly. Update the source files and rebuild.
- The generated `license.txt` includes the [MIT license](../LICENSE) and the separate notices for Lobe Icons and DM Sans.


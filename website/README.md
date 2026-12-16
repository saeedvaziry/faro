# Faro website

The homepage at `/` includes a simulated macOS menu bar with day and night views. The [user guide](guide.mjs) lives at `/guide` and the [Lua scripting guide](lua.mjs) at `/lua`. The demo uses sample readings and never runs local programs.

## Deploy to Cloudflare

The site is a Cloudflare Worker that serves `dist/` as static assets ([wrangler.jsonc](wrangler.jsonc)). Connect [saeedvaziry/faro](https://github.com/saeedvaziry/faro) to it under **Workers & Pages → Settings → Build**:

| Setting | Value |
| --- | --- |
| Root directory | `website`, or blank: the root package.json and wrangler.jsonc hand off to `website/` |
| Build command | `npm run build` |
| Deploy command | `npx wrangler deploy` |

The build uses Node.js 22 built-ins: no install, Swift compiler or app binary. It reads the app's artwork and bundled providers from the rest of the repository. **Deploy Website** under Actions deploys any ref by hand; it needs a `CLOUDFLARE_API_TOKEN` secret from the **Edit Cloudflare Workers** template.

The download buttons point to [the latest GitHub release](https://github.com/saeedvaziry/faro/releases/latest).

## Preview and check

Run the following from the repository root with Node.js 22 or later. The final command serves the site the way Cloudflare does.

```sh
node website/build.mjs
node website/check.mjs
npx wrangler dev --cwd website
```

Open [the homepage](http://localhost:8787/), [the guide](http://localhost:8787/guide), or [the Lua tutorial](http://localhost:8787/lua). The site uses root-relative links and extensionless routes. Rebuild after changing source files. The check verifies internal links, section anchors, the release URL and the contents of the downloadable examples.

## Editing

- [layout.mjs](layout.mjs) defines navigation, the theme, the release link, and provider metadata.
- [home.mjs](home.mjs) and [static/demo.js](static/demo.js) implement the menu preview and pace slider. Use `/?theme=night` or `/?theme=day` to preview either appearance. Add `&view=settings#preview` to open Settings.
- The build reads the [app icon](../Scripts/AppIcon.svg), [provider icons](../Sources/AIUsage/Icons), [Lua providers](../Sources/UsageCore/Providers), [CLI template](../Examples/provider.lua) and [Meadow example](static/examples/meadow.lua) directly. Update the source files and rebuild.
- The generated `license.txt` includes the [MIT license](../LICENSE) and the separate notices for Lobe Icons and DM Sans.


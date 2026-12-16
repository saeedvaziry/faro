import { readFileSync } from 'node:fs'

export const repository = 'https://github.com/saeedvaziry/faro'
export const download = repository + '/releases/latest'
export const read = (filename) => readFileSync(new URL(filename, import.meta.url), 'utf8').trim()
export const html = (s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')
export const providers = [
  ['claude', 'Claude Code', 'claude', 'Current session and all-model week', 'claude --safe-mode', '/usage'],
  [
    'codex',
    'Codex',
    'openai',
    'Reported windows, refill times and reset credits',
    'codex app-server',
    'account/rateLimits/read',
  ],
  ['copilot', 'GitHub Copilot', 'copilot', 'Session, weekly and monthly plan limits', 'copilot', '/usage'],
  ['grok', 'Grok', 'grok', 'Plan windows, often weekly or monthly', 'grok', '/usage'],
  [
    'opencode',
    'OpenCode Go',
    'opencode',
    'Rolling five hours, weekly and monthly',
    'opencode api experimental.usage.limits',
  ],
  ['antigravity', 'Antigravity', 'antigravity', 'Five hours and weekly per model group', 'agy usage --json'],
]
const drawings = {
  folder:
    '<path d="M2 7V5a1 1 0 0 1 1-1h6l2 2h10a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1V7zm0 2h20"/>',
  buds: '<g fill="currentColor" stroke="none"><path d="M6 3a5 5 0 0 0-1 9.9V20a1.5 1.5 0 0 0 3 0v-8a5 5 0 0 0-2-9Zm12 0a5 5 0 0 0-2 9v8a1.5 1.5 0 0 0 3 0v-7.1A5 5 0 0 0 18 3Z"/></g><path d="m3.7 8.3 1.1 1.1m3-3.7.7.7m7 0 .7-.7m3 3.7 1.1-1.1" stroke="var(--dot)"/>',
  apple:
    '<path stroke="none" fill="currentColor" d="M17.08 12.64c-.03-2.78 2.26-4.13 2.36-4.19a5.04 5.04 0 0 0-3.98-2.15c-1.68-.17-3.31 1.01-4.16 1.01-.87 0-2.19-1-3.6-.97-1.84.03-3.57 1.09-4.51 2.76-1.94 3.36-.49 8.29 1.36 11.01.94 1.32 2.02 2.81 3.44 2.76 1.38-.06 1.9-.88 3.57-.88 1.65 0 2.13.88 3.57.85 1.49-.02 2.42-1.32 3.32-2.65 1.07-1.52 1.5-3.03 1.52-3.1-.04-.01-2.87-1.09-2.89-4.45ZM14.36 4.52c.77-.95 1.31-2.24 1.16-3.52-1.12.05-2.53.78-3.34 1.71-.72.83-1.37 2.17-1.2 3.4 1.27.1 2.58-.64 3.38-1.59Z"/>',
  sun: '<circle cx="12" cy="12" r="4.3"/><path d="M12 1.5v2m0 17v2M1.5 12h2m17 0h2M4.6 4.6l1.5 1.5M18 18l1.5 1.5M4.6 19.4l1.5-1.5m11.8-11.8 1.5-1.5"/>',
  moon: '<path d="M20.7 14.5A9.1 9.1 0 0 1 9.5 3.3a9 9 0 1 0 11.2 11.2Z"/>',
  arrow: '<path d="M5 12h14m-6-6 6 6-6 6"/>',
  next: '<path d="m9 5 7 7-7 7"/>',
  back: '<path d="m15 5-7 7 7 7"/>',
  download: '<path d="M12 3v12m-5-5 5 5 5-5M4 15v4a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-4"/>',
  wifi: '<path stroke-width="2.8" d="M2 8q10-8.5 20 0M5.5 12q6.5-5.5 13 0m-9.5 4q3-2.5 6 0"/><circle fill="currentColor" cx="12" cy="19" r="1"/>',
  control:
    '<rect x="3" y="2.5" width="18" height="7.5" rx="3.75" fill="currentColor" stroke="none"/><circle cx="7.1" cy="6.25" r="2.2" stroke="none" fill="var(--dot,#fff)"/><rect x="3.75" y="14" width="16.5" height="6.3" rx="3.15"/><circle cx="16.8" cy="17.1" r="1.25" fill="currentColor"/>',
  search: '<circle cx="10.5" cy="10.5" r="7"/><path d="m16 16 5 5" stroke-width="2.4"/>',
  battery:
    '<rect x=".8" y="6.4" width="19.8" height="11.2" rx="3" stroke-width="1.2" opacity=".7"/><rect x="2.4" y="8" width="15.5" height="8" rx="1.5" stroke="none" fill="currentColor"/><path d="M22.4 10.5q1 1.5 0 3" stroke-width="1.3"/>',
  refresh: '<path d="M19.5 10A7.8 7.8 0 1 1 12 4.25h5.5m-4-3 4 3-4 3.8"/>',
  sliders:
    '<path d="M3 5.5h9m5 0h4M3 12h3m5 0h10M3 18.5h11m5 0h2"/><circle cx="14.5" cy="5.5" r="2.3"/><circle cx="8.5" cy="12" r="2.3"/><circle cx="16.5" cy="18.5" r="2.3"/>',
  gauge:
    '<path d="M4.5 19a10 10 0 1 1 15 0M12 13l5-6M5 13h1m1-5 .6.6M12 6V5m6 8h1"/><circle cx="12" cy="13" r="1.5"/>',
  book: '<path d="M12 6q-4-3.5-10-1v14q5-2.5 10 1 5-3.5 10-1V5q-6-2.5-10 1v14"/>',
  code: '<path d="m7 7-5 5 5 5m10-10 5 5-5 5M14 4l-4 16"/>',
  copy: '<rect x="8" y="8" width="12.5" height="13" rx="2.4"/><path d="M15.5 5V4.5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v9A2 2 0 0 0 5 15.5h.3"/>',
  mouse:
    '<path d="m4 3 6 17 2.4-7.5L20 10Z" fill="currentColor" stroke-width="1.3"/><path d="m12 12 8.3 8.3" stroke-width="2.2"/>',
  close: '<path d="m6 6 12 12M6 18 18 6"/>',
  person: '<circle cx="12" cy="8" r="4"/><path d="M4.5 20.5a7.5 7.5 0 0 1 15 0"/>',
  lock: '<rect x="4.5" y="10.5" width="15" height="10" rx="2.2"/><path d="M8 10.5v-3a4 4 0 0 1 8 0v3"/>',
  terminal: '<rect x="2.5" y="4" width="19" height="16" rx="2.5"/><path d="m7 9 3 3-3 3m5 0h5"/>',
  menu: '<path d="M4 8h16M4 16h16"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2"/>',
  info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5m0-9v.4"/>',
  sparkle: '<path d="m10 5 2 7 7 2-7 2-2 6-2-6-6-2 6-2ZM18 2v6m-3-3h6"/>',
}
for (const [, , icon] of providers) {
  const logo = read('../Sources/AIUsage/Icons/' + icon + '.svg')
  const paths = logo.match(/<\/title>([\s\S]*)<\/svg>/)?.[1]
  if (!paths) throw Error('Cannot read ' + icon + ' logo')
  drawings[icon] = `<g fill="currentColor" fill-rule="evenodd" stroke="none">${paths}</g>`
}
const svgDefs = `<svg xmlns="http://www.w3.org/2000/svg" aria-hidden="true" width="0" height="0" class="defs"><defs>${Object.entries(
  drawings,
)
  .map(([id, path]) => `<symbol viewBox="0 0 24 24" id="i-${id}">${path}</symbol>`)
  .join('')}</defs></svg>`
export function i(id, cl = '') {
  return `<svg class="${cl ? 'icon ' + cl : 'icon'}" aria-hidden="true" focusable="false"><use href="#i-${id}"></use></svg>`
}

const themes = `<div class="modes" role="group" aria-label="Appearance">
  <button type="button" data-mode="day" title="Day" aria-label="Day">${i('sun')}</button><button type="button" data-mode="night" title="Night" aria-label="Night">${i('moon')}</button>
</div>`
const logo = `<a href="/" class="brand" aria-label="Faro home"><img alt="" src="/assets/faro.svg" width="50" height="50">Faro</a>`
export const keyset = `<span class="keys" aria-label="Control Option U"><kbd>⌃</kbd><kbd>⌥</kbd><kbd>U</kbd></span>`

function header(path) {
  const links = [
    [path === '/' ? '#tour' : '/#tour', 'How it works'],
    ['/guide', 'User guide'],
    ['/lua', 'Lua scripting'],
  ]
  return `<header class="mast"><div class="wrap head-inner">${logo}
   <nav id="site-nav" aria-label="Main">
     ${links.map(([href, t]) => `<a href="${href}"${path === href ? ' aria-current="page"' : ''}>${t}</a>`).join('')}
     <a class="source" href="${repository}">GitHub ${i('arrow')}</a>
   </nav>
   ${themes}<button id="nav-switch" aria-label="Menu" aria-expanded="false" aria-controls="site-nav">${i('menu')}${i('close')}</button>
 </div></header>`
}
const footer = `<footer class="end"><div class="wrap">
 <div>${logo}<span>For macOS 26 or later</span></div>
 <nav aria-label="More from Faro"><a href="${download}">Download</a><a href="/guide">User guide</a><a href="/lua">Lua scripting</a><a href="/guide#privacy">Privacy</a></nav>
 <div><a href="${repository}">Source on GitHub</a><a href="/license.txt">MIT license</a></div>
 </div></footer>`

// Read the preference before the stylesheets load, so navigation never flashes daylight.
export function page(path, heading, summary, body) {
  const home = path === '/'
  return `<!doctype html>
<html lang="en" data-theme="day">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${heading}</title>
<meta name="description" content="${html(summary).replaceAll('"', '&quot;')}">
<link rel="icon" type="image/svg+xml" href="/assets/faro.svg">
<link rel="preload" href="/assets/dmsans.ttf" as="font" type="font/ttf" crossorigin>
<script>
try {
  const theme = new URLSearchParams(location.search).get('theme') || localStorage.getItem('bar-tide')
  if (theme === 'day' || theme === 'night') document.documentElement.dataset.theme = theme
} catch {}
</script>
<style>html{background:#fbfcfb}html[data-theme=night]{background:#091e29;color-scheme:dark}</style>
<link rel="stylesheet" href="/base.css">
${home ? '<link rel="stylesheet" href="/menu.css"><link rel="stylesheet" href="/home.css">' : path === '/404' ? '' : '<link rel="stylesheet" href="/docs.css">'}
<script defer src="/site.js"></script>
${home ? '<script defer src="/demo.js"></script>' : ''}
</head>
<body class="${home ? 'home' : path === '/404' ? 'missing' : 'documentation'}">
<a class="skip" href="#main">Skip to content</a>
${svgDefs}
${header(path)}
${body}
${footer}
<div class="announce" role="status" aria-live="polite"></div>
</body></html>`
}

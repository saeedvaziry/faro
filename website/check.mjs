// Check the actual static output, including the text the copy buttons put on the clipboard.
import assert from 'node:assert/strict'
import { readFileSync, readdirSync, statSync } from 'node:fs'

const output = new URL('./dist/', import.meta.url)
const files = readdirSync(output, { recursive: true })
const text = (name) => readFileSync(new URL(name, output), 'utf8')
const routes = new Set()
const ids = new Map()
const pages = new Map()

for (const file of files) {
  if (!statSync(new URL(file, output)).isFile()) continue
  const path = '/' + file
  if (!path.endsWith('.html')) {
    routes.add(path)
    continue
  }
  const route = path === '/index.html' ? '/' : path.slice(0, -5)
  const markup = text(path.slice(1))
  const names = Array.from(markup.matchAll(/ id="([^"]+)"/g), (match) => match[1])
  assert.equal(names.length, new Set(names).size, 'Duplicate id in ' + route)
  assert.equal(markup.match(/<h1(?:>| )/g)?.length, 1, 'Expected one h1 in ' + route)
  pages.set(route, markup)
  routes.add(route)
  ids.set(route, new Set(names))
}

const repo = 'https://github.com/saeedvaziry/faro'
const latest = repo + '/releases/latest'
let checked = 0,
  scripts = 0
function checkLink(route, href) {
  const target = new URL(href, 'https://bar.test' + route)
  const message = route + ' links to ' + href
  if (target.origin !== 'https://bar.test') {
    assert([repo, latest].includes(target.href), message)
    return
  }
  assert(routes.has(target.pathname), message)
  if (target.hash) assert(ids.get(target.pathname)?.has(target.hash.slice(1)), message)
  checked++
}

for (const [route, markup] of pages) {
  for (const [, href] of markup.matchAll(/(?:href|src)="([^"]+)"/g)) checkLink(route, href)
  assert(markup.includes(`href="${latest}"`), 'Missing release link on ' + route)
  for (const [, name, source] of markup.matchAll(
    /download="([^"]+\.lua)"[\s\S]*?<pre tabindex="0"><code>([\s\S]*?)<\/code>/g,
  )) {
    const stripped = source
      .replace(/<[^>]+>/g, '')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&')
    assert.equal(stripped, text('examples/' + name).trim(), name + ' differs from the download')
    scripts++
  }
}
for (const route of routes) {
  if (!route.endsWith('.css')) continue
  for (const [, href] of text(route.slice(1)).matchAll(/url\(["']?([^)"']+)["']?\)/g)) checkLink(route, href)
}
assert(pages.get('/').includes(`class="primary" href="${latest}"`), 'Check the homepage download button')
assert.equal(scripts, readdirSync(new URL('examples/', output)).filter((f) => f.endsWith('.lua')).length)
console.log(`Checked ${pages.size} pages, ${checked} local references and ${scripts} Lua downloads.`)

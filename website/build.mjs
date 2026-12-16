import { copyFileSync, cpSync, writeFileSync } from 'node:fs'
import { page, providers, read } from './layout.mjs'
import { home } from './home.mjs'
import { guide } from './guide.mjs'
import { luaGuide } from './lua.mjs'
import { markdown, llms } from './llms.mjs'

const source = (path) => new URL(path, import.meta.url)
const output = (path) => source('dist/' + path)
const copy = (from, to) => copyFileSync(source(from), output(to))

cpSync(source('static/'), output(''), { recursive: true, filter: (path) => !path.endsWith('.DS_Store') })
copy('../Scripts/AppIcon.svg', 'assets/faro.svg')
copy('../Examples/provider.lua', 'examples/provider.lua')
for (const [id] of providers) {
  copy(`../Sources/UsageCore/Providers/${id}.lua`, `examples/${id}.lua`)
}

const license = [
  read('../LICENSE'),
  'Provider icons\n\n' + read('../Licenses/LobeIcons.txt'),
  'DM Sans\n\n' + read('static/assets/dmsans-OFL.txt'),
].join('\n\n----------------------------------------\n\n')
writeFileSync(output('license.txt'), license + '\n')

const missing = page(
  '/404',
  'Page not found | Faro for Mac',
  'This page could not be found.',
  `<main class="wrap" id="main">
     <h1>Page not found</h1>
     <p>Try the user guide or return to the menu bar preview.</p>
     <a class="primary" href="/">Back to Faro</a>
   </main>`,
)
for (const [name, markup] of Object.entries({
  index: home(),
  guide: guide(),
  lua: luaGuide(),
  404: missing,
})) {
  writeFileSync(output(name + '.html'), markup + '\n')
}
const documents = [
  ['/guide', 'User guide', 'Install Faro, read the menu, settings, providers, privacy and troubleshooting', guide()],
  ['/lua', 'Write a Lua provider', 'The provider contract, building one with an agent, testing it, and the built-in examples', luaGuide()],
].map(([path, title, summary, markup]) => {
  const text = markdown(markup, path)
  writeFileSync(output(path.slice(1) + '.md'), text)
  return [path, title, summary, text]
})
const { index, full } = llms(documents)
writeFileSync(output('llms.txt'), index)
writeFileSync(output('llms-full.txt'), full)
console.log('Built Faro in website/dist')

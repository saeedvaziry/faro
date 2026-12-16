import { page, i, keyset, providers, download, read } from './layout.mjs'
import { highlight } from './guide.mjs'

function demo() {
  return `<div class="monitor">
   <div class="wall" aria-hidden="true">
     <img src="/assets/tide-day.webp" class="day" alt="">
     <img src="/assets/tide-night.webp" class="night" alt="">
   </div>
   <div class="demo" id="preview" role="region" aria-label="Interactive Faro preview with sample readings">
     <div class="menubar">
       <div class="finder" aria-hidden="true">${i('apple')}<b>Finder</b><span>File</span><span>Edit</span><span>View</span><span>Go</span><span>Window</span><span>Help</span></div>
       <div class="status">
         <button class="readings" aria-expanded="true" aria-controls="panel" title="Toggle Faro (Control Option U)" aria-label="Toggle sample usage menu">${i('claude')} 45% ${i('openai')} 9%</button>
         <div class="mac-tools" aria-hidden="true">${i('buds', 'buds')}${i('battery', 'battery')}${i('wifi', 'wifi')}${i('search', 'spot')}${i('control', 'cc')}<time class="clock">09:24</time></div>
       </div>
     </div>
     <div class="panel-wrap">
       <section class="panel" id="panel" aria-label="Usage preview" aria-live="polite"></section>
       <div class="tour-tip" role="status" hidden></div>
     </div>
   </div>
 </div>`
}

function hero() {
  return `<section class="hero wrap">
   <div class="pitch">
     <h1>AI usage in your menu bar.</h1>
     <p>Faro shows what’s left across your coding tools and warns you before you run out.</p>
     <div class="actions">
       <a class="primary" href="${download}" aria-label="Download Faro for Mac from GitHub">${i('apple')}<span>Download<span class="for-mac"> for Mac</span></span></a>
       <button class="secondary" data-tour>${i('mouse')}Try the menu</button>
     </div>
   </div>
   ${demo()}
   <div class="caption"><span>${i('mouse')}Click a tool to explore sample readings</span><button data-toggle>Toggle menu ${keyset}</button></div>
 </section>`
}

// Why Faro, in the same words as the README.
export const reasons = [
  ['person', 'No extra sign-in', 'Faro never asks you to log in to Claude or anything else. It uses the CLIs you already signed in to.'],
  ['lock', 'Hands off your credentials', 'No Keychain access, no tokens, no auth files. Faro never sees how you sign in.'],
  ['terminal', 'Straight from the tool', 'Faro asks each CLI for its usage the way you would, with /usage, so the numbers are the tool’s own.'],
  ['code', 'Any tool, with Lua', 'Add a provider with a short Lua script, or let your coding agent write one for you.'],
]

function why() {
  return `<section class="why wrap" aria-labelledby="why">
   <h2 id="why">Why Faro</h2>
   <ul class="reasons">${reasons
     .map(([icon, title, text]) => `<li>${i(icon)}<h3>${title}</h3><p>${text.replace('/usage', '<code>/usage</code>')}</p></li>`)
     .join('')}</ul>
 </section>`
}

function tour() {
  return `<section class="tour wrap" id="tour">
   <div class="tour-text"><h2>Will it last until the refill?</h2>
   <p>The little mark on each bar shows an even pace. With half of a five-hour window gone, you’d have half your allowance left if you used it evenly.</p>
   <p>Drag the slider to see when Faro would warn you. The forecast assumes you keep going at the same rate.</p>
   <a class="text-link" href="/guide#pace">How pace alerts work ${i('next')}</a></div>
   <div class="simulator">
     <div class="sim-top">${i('openai')}Codex<span>5 hours</span></div>
     <div class="sim-value"><output for="amount" class="amount">42% left</output><span>Refills in 2h 30m</span></div>
     <div class="slide"><input aria-label="Percent remaining" id="amount" type="range" min="0" max="100" step="1" value="42"></div>
     <div class="ticks" aria-hidden="true"><span>0%</span><span>Even pace</span><span>100%</span></div>
     <div class="conclusion">${i('clock')}<output for="amount" id="forecast">Runs out in 1h 48m</output></div>
   </div>
 </section>
 <section class="connect"><div class="wrap">
    <h2>Which tools do you use?</h2>
    <p>Sign in through the command-line tools you already use. Faro reads their limits from your Mac, one tool at a time.</p>
    <div class="tool-strip">${providers.map(([id, n, icon]) => `<a href="/guide#${id}">${i(icon)}${n}</a>`).join('')}</div>
    <a href="/guide#providers" class="text-link">Check supported limits ${i('next')}</a>
 </div></section>
 <section class="tour wrap scripts">
    <div class="tour-text"><h2>Add your own tool with Lua.</h2><p>A provider is a small file that tells Faro which command to run and how to read the result. Start with a working example, then adapt it to your CLI.</p>
      <a class="primary" href="/lua">${i('code')}Lua scripting guide</a>
    </div>
    <a class="sample" href="/lua#first" aria-label="Open the sample provider tutorial">
      <div>${i('code')} meadow.lua ${i('arrow')}</div>
      <pre><code>${highlight(read('static/examples/meadow.lua'))}</code></pre>
    </a>
 </section>`
}
export function home() {
  return page(
    '/',
    'Faro for Mac · AI usage in your menu bar',
    'Track AI coding limits and refill times in your Mac menu bar. Faro is open source and supports custom Lua providers.',
    `<main id="main">${hero()}${why()}${tour()}</main>`,
  )
}

import { page, i, providers, html, keyset, download, repository } from './layout.mjs'

const tag = (kind, s) => `<span class="${kind}">${html(s)}</span>`
export function highlight(text) {
  // Syntax styling preserves the exact text for the Copy button.
  let last = 0,
    out = ''
  for (const token of text.matchAll(
    /--[^\n]*|"[^"\n]*"|'[^'\n]*'|\b(?:return|function|end|if|then|nil|local|and|or|true|false|for|in|do|else|elseif)\b|\b\d+(?:\.\d+)?\b/g,
  )) {
    const s = token[0]
    out +=
      html(text.slice(last, token.index)) +
      tag(
        s.startsWith('--') ? 'comment' : /^["']/.test(s) ? 'literal' : /^\d/.test(s) ? 'number' : 'keyword',
        s,
      )
    last = token.index + s.length
  }
  return out + html(text.slice(last))
}
export function code(label, text, download = '', language = 'lua') {
  return `<figure class="codeblock"><figcaption><span>${label}</span>
   ${download ? `<a href="/examples/${download}" download="${download}" title="Download ${download}" aria-label="Download ${download}">${i('download')}<span>Download</span></a>` : ''}
   <button data-copy aria-label="Copy ${label}">${i('copy')}Copy</button></figcaption>
   <pre tabindex="0"><code>${language === 'lua' ? highlight(text) : html(text)}</code></pre></figure>`
}
export const note = (body) => `<div class="notice">${i('info')}<p>${body}</p></div>`
export const list = (rows) =>
  `<dl class="reference">${rows.map(([t, d]) => `<div><dt>${t}</dt><dd>${d}</dd></div>`).join('')}</dl>`
export const faq = (rows) =>
  rows.map(([t, d]) => `<details><summary>${t}${i('next')}</summary><p>${d}</p></details>`).join('')
export function documentPage(file, title, lead, sections) {
  const lua = file === '/lua',
    label = lua ? 'Lua scripting' : 'User guide'
  const sibling = lua ? ['/guide', 'User guide', 'book'] : ['/lua', 'Lua scripting', 'code']
  const links = sections.map(([id, text]) => `<a href="#${id}">${text}</a>`).join('')
  const body = `
 <main class="doc-main wrap" id="main">
   <nav class="contents" aria-label="On this page">
     <div class="landscape" aria-hidden="true"><img src="/assets/tide-day.webp" class="sunlit" alt=""><img src="/assets/tide-night.webp" class="moonlit" alt=""></div>
     <b>${label}</b>${links}
     <a class="other" href="${sibling[0]}">${i(sibling[2])}${sibling[1]}${i('next')}</a>
   </nav>
   <div class="quick-jump"><label for="jump">${label}</label><select id="jump" aria-label="Jump to section">
     ${sections.map(([id, text]) => `<option value="#${id}">${text}</option>`).join('')}
   </select></div>
   <article><h1>${title}</h1><p class="lead">${lead}</p>
   ${sections.map(([id, text, content, full = text]) => `<section id="${id}"><h2><a href="#${id}">${full}</a></h2>${content}</section>`).join('\n')}
   <div class="doc-end"><a href="#main">Back to top</a><a href="${sibling[0]}" class="text-link">${sibling[1]} ${i('next')}</a></div>
   </article>
 </main>`
  return page(file, `${label} | Faro for Mac`, lead, body)
}
export function guide() {
  const sections = [
    [
      'install',
      'Get started',
      `<p>You need a Mac running <strong>macOS 26 or later</strong>. <a href="${download}">Download Faro for Mac</a> from the latest GitHub release. Move <strong>Faro.app</strong> to Applications and open it. Look for Faro at the top right of your screen, in the menu bar.</p>
 <details class="build"><summary>Building from source ${i('next')}</summary>
   <p>Install Xcode 26 or later with Swift 6.2 or later. Clone <a href="${repository}">Faro on GitHub</a>, open Terminal in the repository folder and run these commands.</p>
   ${code('Terminal', './Scripts/build.sh\nopen dist/Faro.app', '', 'sh')}
   <p>The build script creates a locally signed app for this Mac. You can move <code>dist/Faro.app</code> to Applications. The optional <code>./Scripts/build.sh debug</code> build creates Faro Dev with separate settings and a separate providers folder.</p>
 </details>
 <h3>Connect your first tool</h3>
 <ol>
  <li>Install a <a href="#providers">supported command-line tool</a> (CLI). In Terminal, open it and sign in with the account whose limits you want to see.</li>
  <li>Click the percentages or gauge in the menu bar, or press ${keyset} <span class="quiet">(Control–Option–U)</span>.</li>
  <li>Click ${i('refresh')} <strong>Refresh</strong>. Once the reading appears, click the tool’s name to see all its limits.</li>
 </ol>
 <p>For example, if you use Claude Code, run <code>claude</code> in Terminal and complete sign-in there. Once the CLI can show your usage, refresh Faro. You don’t need a separate Faro account.</p>
 <a href="/" class="text-link">Try the sample menu ${i('next')}</a>`,
    ],
    [
      'menu',
      'Read the menu',
      `<p>Faro shows the percentage you have <strong>left</strong> by default. The interactive preview starts in <strong>Used</strong> mode. You can switch between the two in Settings. A usage window is the period covered by one limit. A tool can give you a five-hour allowance and a weekly one at the same time.</p>
 <div class="example-row">
   <div>${i('openai')}Codex <b>42% left</b></div><div class="example-bar"></div><div><span>Runs out in 1h 48m</span><span>Refills in 2h 30m</span></div>
 </div>
 <p>Here, Codex would run out about 42 minutes before the limit refills. The estimate changes as you work. Click the row to compare the other windows and check the time of the last reading.</p>
 <p>Faro counts down to refills less than a day away. For later refills, look for a weekday and time or a date. If the CLI’s reset text is unclear, you may see its wording without a forecast.</p>
 <p>Faro shows plan limits reported by your CLI. It doesn’t count tokens or estimate costs.</p>
 <a href="/?view=detail#preview" class="text-link">Explore Claude Code’s two windows ${i('next')}</a>`,
    ],
    [
      'pin',
      'Choose what to show',
      `<p>Right-click a bar in the overview or details. Choose <strong>Show in Menu Bar</strong> to keep the figure visible while the menu is closed, or <strong>Show in Overview</strong> to see it inside the menu.</p>
 <ol>
  <li>Click ${i('sliders')} <strong>Settings</strong>. Under <strong>Providers</strong>, drag a tool to change its position or turn it off.</li>
  <li>Click a provider’s name. Choose a window in each column, or enable <strong>Most urgent</strong> to follow the limit that needs attention first. The other window names appear after the first reading.</li>
  <li>To show only a particular window, turn off <strong>Most urgent</strong> in that column. If you choose several, Faro separates menu bar values with a slash.</li>
 </ol>
 <p>For a quieter setup, keep just Codex’s weekly figure in the menu bar and both windows in the overview. A tool hidden in both places skips automatic checks. With nothing pinned, click the gauge to reopen Faro.</p>
 <p>Use <strong>Settings → Percentages</strong> to switch between <strong>Used</strong> and <strong>Left</strong>. Turn off <strong>Show icons</strong> to save space.</p>
 <a href="/?view=settings#preview" class="text-link">Try Settings in the preview ${i('next')}</a>`,
    ],
    [
      'pace',
      'Pace and alerts',
      `<p>The vertical mark shows where the bar would end if you used the allowance evenly. In <strong>Left</strong> mode, a bar past the mark means you have more than that amount remaining. In <strong>Used</strong> mode, a bar past the mark means you’ve used more.</p>
 ${list([
   ['<span class="dot green"></span>Green', 'Under pace. At this rate, your allowance should last until the refill.'],
   ['<span class="dot yellow"></span>Yellow', 'On pace. Usage is tracking close to an even pace across the window.'],
   [
     '<span class="dot red"></span>Red',
     'Over pace. At this rate, the allowance will run out before the refill, no matter how much time is left.',
   ],
   [
     '<span class="dot gray"></span>Gray',
     'Faro lacks enough timing information for pace, or you turned off pace colors.',
   ],
 ])}
 <p>Faro projects the average rate of use so far. It needs a window length and a future refill time, and waits until at least 5% of the window has elapsed before estimating when you’ll run out.</p>
 <p>Turn on <strong>Alert when a tool will run out</strong> in Settings and allow notifications in macOS. Faro notifies when a limit’s forecast falls before the refill.</p>
 <p>To hear about a fixed level instead, or as well, choose a percentage in <strong>Alert at</strong>. Faro alerts once when a limit reaches it, and again only after the limit drops below it, usually at the refill. To mute one provider, open its settings and turn off <strong>Alerts</strong>.</p>
 <a class="text-link" href="/#tour">Experiment with the pace meter ${i('next')}</a>`,
    ],
    [
      'providers',
      'Supported tools',
      `<p>Faro looks for these installed CLIs. The available limits depend on your version and plan. The built-in parsers expect English output.</p>
 <div class="provider-list">${providers.map(([id, n, icon, desc, command, after]) => `<div id="${id}">${i(icon)}<div><h3>${n}</h3><p>${desc}</p><p><code>${command}</code>${after ? ` then <code>${after}</code>` : ''}</p></div></div>`).join('')}</div>
 <p>Use Antigravity 1.5.22 or later. OpenCode needs a version that supports its experimental usage-limits command. If Codex can’t confirm support for a usage check, update Codex and sign in there.</p>
 <p>Missing a tool? <a href="/lua">Add a provider with Lua</a>.</p>`,
    ],
    [
      'shortcuts',
      'Refresh and shortcuts',
      `<p>Faro refreshes every 15 minutes by default. In <strong>Settings → Refresh</strong>, choose 5, 15, 30 or 60 minutes, or <strong>Manually</strong>. Frequent checks can count toward your provider’s rate limits.</p>
 ${list([
   [keyset, 'Open or close Faro from any app.'],
   [
     '<kbd>⌘</kbd> <kbd>R</kbd>',
     'Refresh all tools while the menu is open. Click the circular arrow in a tool’s details to refresh just that tool.',
   ],
   ['<kbd>Esc</kbd>', 'Go back one page, close the overview or cancel shortcut recording.'],
   ['Right-click', 'Right-click the menu bar item and choose <strong>Check for Updates…</strong> or <strong>Quit Faro</strong>.'],
 ])}
 <p>Faro checks for updates by itself. To check now, right-click the menu bar item and choose <strong>Check for Updates…</strong>. Settings has an option to download updates automatically. A beta build stays on betas.</p>
 <p>To change the global shortcut, click <strong>Open menu</strong> in Settings and press your new keys. Use Command, Control or Option with a letter, a digit or Space. You can include Shift.</p>`,
    ],
    [
      'resets',
      'Use a reset credit',
      `<p>A scheduled refill happens automatically. A reset credit lets you request a refill early. A provider must report a credit and support spending it for <strong>Use a reset…</strong> to appear.</p>
 ${note('<strong>Confirming spends a real credit and can’t be undone.</strong> If you only need a fresh reading, use Refresh.')}
 <p>Select the tool, check <strong>Options → Resets</strong>, then choose <strong>Use a reset…</strong>. Review the confirmation before selecting <strong>Use one reset</strong>. Codex chooses the eligible window. Claude Code uses <code>/limit-reset</code>. Its <code>/reset</code> command clears a conversation.</p>
 <p>If success is unclear, check your remaining credits in the CLI before doing anything else. Faro never retries a reset on its own.</p>`,
    ],
    [
      'privacy',
      'Privacy and sign-in',
      `<p>Faro starts one CLI at a time in a macOS pseudo-terminal and closes it after the check. The CLI handles sign-in and communication with your provider. Faro doesn’t open authentication files, read Keychain entries or contact provider services directly.</p>
 <p>Readings and terminal output stay in memory. Faro saves your preferences and script approvals locally. Each CLI may keep its usual logs and session data. Only enable <a href="/lua#trust">scripts you’ve reviewed</a> because a provider can launch a program with your permissions.</p>`,
    ],
    [
      'help',
      'Troubleshooting',
      faq([
        [
          'I can’t find my tool',
          'Open Settings. If the tool says <strong>Not installed</strong>, install its CLI and run it in Terminal first. If it’s off or hidden, enable it and choose a window for the overview. Then refresh.',
        ],
        [
          'The menu says “Sign in” or “Review”',
          'Select the row. For sign-in, open the CLI in Terminal and authenticate. Faro runs each CLI in its own empty folder, usually <code>~/Library/Application Support/Faro/Terminal</code>, and answers the CLI’s “trust this folder” question for that folder itself. If a folder prompt still appears, run the CLI from the directory in the details and review the prompt there.',
        ],
        [
          'A value looks old or says “Check CLI”',
          'Click the tool to see the last successful reading and the latest error. After a failed refresh, Faro can keep the earlier value visible. Confirm that the CLI reports a plan limit in English. Update it if required and try again.',
        ],
        [
          'My tool says “Paused”',
          'The provider is rate limiting checks. Wait before refreshing again. Try a longer interval or manual refresh.',
        ],
        [
          'My Lua file isn’t in the overview',
          'Check <strong>Settings → Lua providers</strong> for an error or a Review button. See <a href="/lua#errors">Lua troubleshooting</a> for common causes.',
        ],
      ]),
    ],
  ]
  return documentPage(
    '/guide',
    'Using Faro',
    'Check how much of each AI coding limit you have left, see when it refills and choose what stays in your menu bar.',
    sections,
  )
}

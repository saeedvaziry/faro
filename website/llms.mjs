// Markdown for language models: /llms.txt lists the pages, /llms-full.txt is all of them, and each
// document page is also at its path plus .md. Made from the built HTML, so it says what the site says.
const site = 'https://withfaro.app'

const entities = { amp: '&', lt: '<', gt: '>', quot: '"', '#39': "'", nbsp: ' ' }
const decode = (text) => text.replace(/&(amp|lt|gt|quot|#39|nbsp);/g, (_, name) => entities[name])

// Inline markup to Markdown. Icons, buttons and the download links next to code are dropped.
function inline(markup, base = site + '/') {
  return decode(
    markup
      .replace(/<svg[\s\S]*?<\/svg>/g, '')
      .replace(/<button[\s\S]*?<\/button>/g, '')
      .replace(/<code>([\s\S]*?)<\/code>/g, (_, c) => '`' + c.replace(/<[^>]+>/g, '') + '`')
      .replace(/<kbd>([\s\S]*?)<\/kbd>/g, '$1')
      .replace(/<(strong|b)>([\s\S]*?)<\/\1>/g, '**$2**')
      .replace(/<em>([\s\S]*?)<\/em>/g, '*$1*')
      .replace(/<a [^>]*href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/g, (_, href, text) => {
        const label = text.replace(/<[^>]+>/g, '').trim()
        return label ? `[${label}](${new URL(href, base).href})` : ''
      })
      .replace(/<[^>]+>/g, ''),
  )
    .replace(/[ \t\n]+/g, ' ')
    .trim()
}

// One document page's article to Markdown.
export function markdown(page, path) {
  const base = site + path
  const text = (markup) => inline(markup, base)
  const article = page.match(/<article>([\s\S]*?)<div class="doc-end">/)[1]
  const blocks = []
  const pattern =
    /<h([123])>([\s\S]*?)<\/h\1>|<p( class="lead")?>([\s\S]*?)<\/p>|<figure class="codeblock"><figcaption><span>([\s\S]*?)<\/span>[\s\S]*?<pre[^>]*><code>([\s\S]*?)<\/code><\/pre><\/figure>|<(ol|ul)>([\s\S]*?)<\/\7>|<dt>([\s\S]*?)<\/dt><dd>([\s\S]*?)<\/dd>|<summary>([\s\S]*?)<\/summary>/g
  for (const m of article.matchAll(pattern)) {
    if (m[1]) blocks.push('#'.repeat(Number(m[1])) + ' ' + inline(m[2].replace(/<\/?a[^>]*>/g, '')))
    else if (m[4] !== undefined) blocks.push(text(m[4]))
    else if (m[6] !== undefined) blocks.push(`${text(m[5])}:\n\n\`\`\`\n${decode(m[6].replace(/<[^>]+>/g, ''))}\n\`\`\``)
    else if (m[8] !== undefined) {
      const items = Array.from(m[8].matchAll(/<li>([\s\S]*?)<\/li>/g), (li, n) => (m[7] === 'ol' ? `${n + 1}. ` : '- ') + text(li[1]))
      blocks.push(items.join('\n'))
    } else if (m[9] !== undefined) blocks.push(`- **${text(m[9])}**: ${text(m[10])}`)
    else if (m[11] !== undefined) blocks.push('**' + text(m[11]) + '**')
  }
  return blocks.filter(Boolean).join('\n\n') + '\n'
}

export function llms(pages) {
  const index = `# Faro

> Faro is an open-source macOS menu bar app (macOS 26 or later) that shows how much of each AI coding tool's usage limits is left, whether you are using it faster than the window refills, and when it refills. It reads Claude Code, Codex, Grok, Antigravity, OpenCode and GitHub Copilot through their own CLIs, and other tools through Lua provider scripts.

Faro runs each CLI in a pseudo-terminal and never reads credentials or calls provider services itself. Providers are Lua files in \`~/Library/Application Support/Faro/Providers\`, next to a \`faro-provider\` agent skill. \`Faro check <file.lua>\` and \`Faro parse <file.lua> [output]\` test a provider from Terminal.

## Docs

${pages.map(([path, title, summary]) => `- [${title}](${site}${path}.md): ${summary}`).join('\n')}

## Optional

- [Download](https://github.com/saeedvaziry/faro/releases/latest): the latest release, a notarized disk image
- [Source code](https://github.com/saeedvaziry/faro): Swift, MIT license
- [Everything in one file](${site}/llms-full.txt)
`
  const full = pages.map(([, , , text]) => text.trim()).join('\n\n---\n\n') + '\n'
  return { index, full }
}

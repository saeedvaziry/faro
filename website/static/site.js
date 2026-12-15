;(() => {
  const root = document.documentElement
  const modes = document.querySelectorAll('button[data-mode]')
  function updateMode() {
    modes.forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.mode === root.dataset.theme)))
    document.dispatchEvent(new Event('appearance'))
  }
  // Keep explicit day and night preview URLs consistent with the next page.
  if (new URLSearchParams(location.search).has('theme')) {
    try {
      localStorage.setItem('bar-tide', root.dataset.theme)
    } catch {}
  }
  updateMode()
  addEventListener('pageshow', (event) => {
    if (!event.persisted || new URLSearchParams(location.search).has('theme')) return
    try {
      const theme = localStorage.getItem('bar-tide')
      if (theme === 'day' || theme === 'night') root.dataset.theme = theme
    } catch {}
    updateMode()
  })
  modes.forEach((b) =>
    b.addEventListener('click', () => {
      root.dataset.theme = b.dataset.mode
      try {
        localStorage.setItem('bar-tide', b.dataset.mode)
        const next = new URL(location.href)
        if (next.searchParams.has('theme')) {
          next.searchParams.delete('theme')
          history.replaceState(null, '', next.href)
        }
      } catch {}
      updateMode()
    }),
  )
  const toggle = document.getElementById('nav-switch')
  const nav = document.getElementById('site-nav')
  function menu(show) {
    nav?.classList.toggle('open', show)
    toggle?.setAttribute('aria-expanded', String(show))
  }
  toggle?.addEventListener('click', () => menu(!nav.classList.contains('open')))
  document.addEventListener('click', (e) => {
    if (!toggle?.contains(e.target)) menu(false)
  })
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && nav?.classList.contains('open')) {
      e.stopImmediatePropagation()
      menu(false)
      toggle.focus()
    }
  })
  let timer
  function message(text) {
    const el = document.querySelector('.announce')
    el.textContent = text
    clearTimeout(timer)
    timer = setTimeout(() => (el.textContent = ''), 2600)
  }
  document.querySelectorAll('[data-copy]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      const code = btn.closest('.codeblock').querySelector('code')
      try {
        await navigator.clipboard.writeText(code.textContent)
        message('Copied to clipboard')
      } catch {
        const range = document.createRange()
        range.selectNodeContents(code)
        const selection = window.getSelection()
        selection.removeAllRanges()
        selection.addRange(range)
        if (document.execCommand('copy')) {
          message('Copied to clipboard')
          selection.removeAllRanges()
        } else message('Text selected. Press ⌘C to copy.')
      }
    }),
  )
  const contents = document.querySelector('.contents')
  if (contents) {
    const map = [...contents.querySelectorAll('a[href^="#"]')].map((link) => [
      link,
      document.getElementById(link.hash.slice(1)),
    ])
    function track() {
      const active =
        map.filter(([, el]) => el.getBoundingClientRect().top <= Math.max(145, innerHeight * 0.22)).at(-1) ||
        map[0]
      for (const row of map) {
        if (row === active) row[0].setAttribute('aria-current', 'location')
        else row[0].removeAttribute('aria-current')
      }
      const dropdown = document.querySelector('#jump')
      if (dropdown && active) dropdown.value = active[0].hash
    }
    document.querySelector('#jump')?.addEventListener('change', (e) => {
      location.hash = e.target.value
    })
    track()
    addEventListener('scroll', track, { passive: true })
    addEventListener('resize', track)
  }
})()

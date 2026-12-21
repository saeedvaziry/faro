// An in-page simulation only. It never invokes a CLI or touches Mac settings.
;(() => {
  const demo = document.querySelector('.demo')
  const panel = demo.querySelector('.panel')
  const trigger = demo.querySelector('.readings')
  const tip = demo.querySelector('.tour-tip')
  const showPanel = () => {
    const r = panel.getBoundingClientRect()
    if (r.bottom > innerHeight - 8 || r.top < 0)
      demo.scrollIntoView({
        block: 'start',
        behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth',
      })
  }
  const svg = (name) => `<svg class="icon" aria-hidden="true"><use href="#i-${name}"></use></svg>`
  const chip = (icon) => `<span class="tile">${svg(icon)}</span>`
  const button = (label, icon, action) =>
    `<button type="button" class="mac-btn ${action}" aria-label="${label}" title="${label}" data-do="${action}">${svg(icon)}</button>`
  const standard = { code: 'KeyU', ctrl: true, alt: true, shift: false, meta: false, label: '⌃⌥U' }
  // Sample readings include the percent used,
  // share of the window elapsed, refill text, and optional run-out estimate.
  const hour = (used, elapsed, refill, ends) => ({ name: '5 hours', used, elapsed, refill, ends })
  const week = (used, elapsed, refill, ends) => ({ name: 'Weekly', used, elapsed, refill, ends })
  // Faro ships six providers. The preview keeps three, so every screen fits the same frame.
  const shipped = 6
  const tool = (name, icon, cmd, windows, urgent, pinned = false, visible = false, credits = 0) => ({
    name,
    icon,
    cmd,
    windows,
    urgent,
    credits,
    enabled: true,
    alerts: true,
    pin: pinned ? [-1] : [],
    shown: visible ? [-1] : [],
  })
  function initial() {
    return {
      tools: [
        tool(
          'Claude Code',
          'claude',
          'claude --safe-mode (interactive)',
          [hour(19, 59, 'in 2h 3m'), week(45, 46.6, 'Sat 15:00')],
          1,
          true,
          true,
        ),
        tool(
          'Codex',
          'openai',
          'codex app-server',
          [hour(6, 42, 'in 2h 54m'), week(9, 12.5, '22. Dec')],
          1,
          true,
          true,
          1,
        ),
        tool(
          'Antigravity',
          'antigravity',
          'agy usage --json',
          [hour(24, 52, 'in 2h 24m'), week(82, 58.2, 'Fri 19:36', '22h 5m')],
          1,
          false,
          true,
        ),
      ],
      prefs: { left: false, colors: true, icons: true, alerts: false, alertAt: 0, minutes: 15, shortcut: standard },
      script: 'empty',
      toolName: '',
      fresh: false,
    }
  }
  let state = initial(),
    selected = 0,
    open = true,
    busy = false,
    recording = false
  const stack = ['usage']
  const status = (text) => {
    const live = document.querySelector('.announce')
    live.textContent = text
    clearTimeout(status.timer)
    status.timer = setTimeout(() => (live.textContent = ''), 3000)
  }
  const duration = (m) =>
    [m >= 60 && Math.floor(m / 60) + 'h', m % 60 > 0 && (m % 60) + 'm'].filter(Boolean).join(' ')
  function paceState(usedPct, elapsedPct) {
    if (elapsedPct == null) return 'gray'
    const used = Math.min(Math.max(usedPct, 0), 100) / 100
    const fraction = elapsedPct / 100
    if (used >= 1) return 'red'
    if (used <= 0 || fraction < 0.05) return 'green'
    const band = Math.min(0.05, fraction * 0.15)
    if (used > fraction + band) return 'red'
    if (used >= fraction - band) return 'yellow'
    return 'green'
  }
  function forecast(remaining, elapsed, window) {
    const used = (100 - remaining) / 100
    const fraction = elapsed / window
    const severity = paceState(100 - remaining, fraction * 100)
    const total = used && fraction >= 0.05 ? elapsed / used : Infinity
    const runsOut = severity === 'red' ? (used >= 1 ? 0 : Math.floor(total - elapsed)) : null
    return {
      severity,
      phrase:
        runsOut === null
          ? severity === 'yellow'
            ? 'On pace'
            : 'Lasts until it refills'
          : runsOut > 0
            ? 'Runs out in ' + duration(runsOut)
            : 'Limit reached',
    }
  }
  const percent = (w) => (state.prefs.left ? 100 - w.used : w.used) + '%'
  const unit = () => (state.prefs.left ? 'left' : 'used')
  const slots = (t, key) => {
    if (!t.enabled) return []
    const picks = t[key]
      .slice()
      .sort((a, b) => a - b)
      .map((n) => (n < 0 ? t.urgent : n))
    return Array.from(new Set(picks)).map((n) => t.windows[n])
  }
  function meter(w) {
    const color = !state.prefs.colors || w.elapsed == null ? 'gray' : paceState(w.used, w.elapsed)
    const tick = state.prefs.left ? 100 - w.elapsed : w.elapsed
    return `<span class="meter ${color} ${w.elapsed == null ? 'untimed' : ''}" style="--pct:${percent(w)};--tick:${tick}%" title="${w.elapsed == null ? 'No refill time' : 'Even pace at ' + Math.round(tick) + '% ' + unit()}"><span></span></span>`
  }
  function numbers(w, detail = false, multi = false) {
    const stateName = paceState(w.used, w.elapsed)
    const outlook = w.ends
      ? 'Runs out in ' + w.ends
      : detail
        ? w.refill
          ? stateName === 'yellow'
            ? 'On pace'
            : 'Lasts until it refills'
          : 'No refill time'
        : multi
          ? stateName === 'yellow'
            ? 'On pace'
            : 'Under pace'
          : w.name + (w.refill ? (stateName === 'yellow' ? ', on pace' : ', under pace') : '')
    return `<span class="numbers"><span>${outlook}</span><span>${w.refill ? 'Refills ' + w.refill : ''}</span></span>`
  }
  function heading(title, main = false, hasRefresh = false, withIcon = false) {
    return `<div class="mac-head">${main ? '' : button('Back', 'back', 'back')}${withIcon ? chip(state.tools[selected].icon) : ''}<strong>${title}</strong>
     ${main || hasRefresh ? button('Refresh sample readings', 'refresh', 'refresh') : ''}${main ? button('Settings', 'sliders', 'settings') : ''}</div>`
  }
  const footer = (left, right = '') => `<div class="mac-foot"><span>${left}</span>${right}</div>`
  const group = (title, body, hint = '') =>
    `<div class="subhead">${title}<span>${hint}</span></div><div class="mac-group">${body}</div>`
  function usage() {
    const rows = state.tools
      .map((t, n) => {
        const visible = slots(t, 'shown')
        if (!visible.length) return ''
        const multi = visible.length > 1
        const amount = (w) => `<b>${percent(w)} ${unit()}</b>`
        return `<button class="mac-row" data-do="detail" data-index="${n}" title="Explore ${t.name} · sample data">
     <span class="readout"><span class="r-name r-head">${chip(t.icon)}${t.name}${t.credits ? '<small>1 reset</small>' : ''}${multi ? '' : amount(visible[0])}</span>
     ${visible.map((w) => `${multi ? `<span class="r-name mini">${w.name}${amount(w)}</span>` : ''}${meter(w)}${numbers(w, false, multi)}`).join('')}</span></button>`
      })
      .join('')
    return (
      heading('Usage', true) +
      `<div class="rows">${rows || '<p class="empty">No tools shown. Choose a provider in Settings.</p>'}</div>` +
      footer(
        '',
        `<span>${busy ? 'Checking limits…' : state.fresh ? 'Updated just now' : 'Updated 2 min ago'}</span>`,
      )
    )
  }
  function detail(t) {
    const urgent = t.windows[t.urgent]
    const alert = urgent.ends
      ? `<div class="warning">${svg('clock')}<div><b>Runs out in ${urgent.ends}.</b><div>At this pace the weekly limit will run out before it refills.</div></div></div>`
      : ''
    const windows = t.windows
      .map(
        (
          w,
        ) => `<div class="detail-block"><div class="r-name"><span><b>${percent(w)}</b> ${unit()}</span>${w.name}</div>
     ${meter(w)}${numbers(w, true)}</div>`,
      )
      .join('')
    const credits =
      t.icon === 'openai'
        ? `<div class="option">Resets <span class="opt-right">${t.credits} available</span>${t.credits ? '<button class="small-btn" data-do="reset">Use a reset…</button>' : ''}</div>`
        : ''
    const options =
      credits +
      `<button class="option" data-do="provider" data-index="${selected}">Menu bar, overview and alerts ${svg('next')}</button>`
    const night = document.documentElement.dataset.theme === 'night'
    return (
      heading(t.name, false, true, true) +
      `<div class="rows detail">${alert}${windows}${group('Options', options)}</div>` +
      footer('Read at ' + (night ? '21' : '09') + (state.fresh ? ':24' : ':22'), `<span>${t.cmd}</span>`)
    )
  }
  function confirmReset() {
    return (
      heading('Use a reset', false, false, true) +
      `<div class="rows"><div class="note"><b>Use one reset?</b><p>This preview uses a sample credit only. In Faro, spending one Codex reset can’t be undone. Codex chooses the window.</p></div><div class="pair"><button data-do="back" class="small-btn">Cancel</button><button data-do="consume" class="small-btn">Use one sample reset</button></div></div>` +
      footer('Preview only')
    )
  }
  const control = (label, action, checked, extra = '') =>
    `<button type="button" role="switch" aria-label="${label}" aria-checked="${checked}" data-do="${action}" ${extra}><span class="switch"></span></button>`
  const toggle = (key, label) =>
    `<button data-do="${key}" class="option" role="switch" aria-checked="${state.prefs[key]}">${label}<span class="switch"></span></button>`
  function settings() {
    const p = state.prefs
    const general = `<div class="option">Percentages <div class="segment">${['Used', 'Left'].map((v, n) => `<button aria-pressed="${p.left === !!n}" data-do="${v}">${v}</button>`).join('')}</div></div>
     ${toggle('colors', 'Color bars by pace')}${toggle('alerts', 'Alert when a tool will run out')}
     <label class="option">Alert at<select aria-label="Alert at" data-pref="alertAt">${[0, 50, 75, 80, 90, 95].map((u) => `<option value="${u}" ${p.alertAt === u ? 'selected' : ''}>${!u ? 'Never' : p.left ? 100 - u + '% left' : u + '% used'}</option>`).join('')}</select></label>
     <label class="option">Refresh<select aria-label="Refresh interval" data-pref="minutes">${[0, 5, 15, 30, 60].map((m) => `<option value="${m}" ${p.minutes === m ? 'selected' : ''}>${m ? 'Every ' + m + ' min' : 'Manually'}</option>`).join('')}</select></label>
     <div class="option">Open menu <div class="shortcuts">${p.shortcut && !recording ? '<button data-do="clear" class="remove-key" aria-label="Remove shortcut">×</button>' : ''}
     <button class="small-btn" data-do="record">${recording ? 'Press keys…' : p.shortcut?.label || 'Record'}</button></div></div>`
    const rows = state.tools
      .map((t, n) => {
        const summary = !t.enabled
          ? 'Off'
          : !t.pin.length
            ? t.shown.length
              ? 'Overview only'
              : 'Hidden'
            : t.pin.map((i) => (i < 0 ? 'Most urgent' : t.windows[i].name)).join(', ')
        return `<div class="option tool-option" data-pos="${n}" draggable="true">
     <button class="tool-open" data-do="provider" data-index="${n}" title="Open ${t.name} settings. Use Option and an arrow key to reorder.">${chip(t.icon)}${t.name}<span class="opt-right">${summary}</span>${svg('next')}</button>
     ${control('Use ' + t.name, 'enable', t.enabled, `data-index="${n}"`)}</div>`
      })
      .join('')
    return (
      heading('Settings') +
      `<div class="rows settings-body">${group('General', general)}${group('Menu bar', toggle('icons', 'Show icons'))}${group('Providers', rows, 'Drag to reorder')}</div>` +
      footer(
        'Faro 0.1.0',
        '<button data-do="scripts">Lua providers</button><button data-do="quit">Quit</button>',
      )
    )
  }
  function provider(t) {
    const choices = ['Most urgent', ...t.windows.map((w) => w.name)]
      .map((label, n) => {
        const choice = (key, name) =>
          control(
            label + ' in ' + name,
            'slot',
            t[key].includes(n - 1),
            `data-slot="${n - 1}" data-place="${key}"`,
          )
        return `<div class="option pin-option"><div>${label}${n === 0 ? '<small>Follows the tightest window</small>' : ''}</div>
      ${choice('pin', 'menu bar')}${choice('shown', 'overview')}</div>`
      })
      .join('')
    const on = state.prefs.alerts || state.prefs.alertAt > 0
    const alert = `<div class="option">Alerts${on ? '' : '<span class="opt-right">Off in Settings</span>'}${control('Alerts', 'mute', on && t.alerts, on ? '' : 'disabled')}</div>`
    return (
      heading(t.name, false, false, true) +
      `<div class="rows">
    <div class="pin-option pin-label"><span>Window</span><span>Menu bar</span><span>Overview</span></div><div class="mac-group">${choices}</div>
    ${group('Alerts', alert)}</div>` +
      footer('Right-click a bar to change this anywhere')
    )
  }
  function scripts() {
    const review = state.script === 'review'
    const builtins = state.tools.filter((t) => t.icon !== 'sparkle')
    const script = ['found', 'review', 'trusted'].includes(state.script)
      ? group(
          'Your scripts',
          `<div class="option">${chip('sparkle')}Meadow
   <button class="small-btn opt-right" data-do="${state.script === 'trusted' ? 'disable' : 'review'}">${state.script === 'trusted' ? 'Disable' : 'Review'}</button></div>
   ${
     review
       ? `<div class="review"><p>This preview can add a sample row. In Faro, check the program and arguments before trusting a script.</p>
   <div class="pair"><a class="small-btn" href="/lua#first">Show file</a><button class="small-btn" data-do="trust">Trust and enable</button></div></div>`
       : ''
   }`,
          '1',
        )
      : ''
    // The app lists every built-in provider; the preview shows a few, to keep the panel short.
    const shown = builtins.slice(0, 3),
      more = shipped - shown.length
    const built = group(
      'Built in',
      shown
        .map(
          (t) =>
            `<div class="option lua-option">${chip(t.icon)}${t.name}<span class="opt-right">${t.cmd.split(' ')[0]}</span></div>`,
        )
        .join('') + (more > 0 ? `<div class="option more">and ${more} more</div>` : ''),
      shipped,
    )
    const make = group(
      'Make your own',
      `<label class="option">Tool<input class="opt-right tool-name" data-field="tool" placeholder="CLI name, optional" value="${state.toolName.replaceAll('&', '&amp;').replaceAll('"', '&quot;').replaceAll('<', '&lt;')}" autocomplete="off" spellcheck="false"></label>
   <div class="option">Claude Code<button class="small-btn opt-right" data-do="agent" data-agent="Claude Code">Start</button></div>
   <div class="option">Codex<button class="small-btn opt-right" data-do="agent" data-agent="Codex">Start</button></div>
   <div class="option">Prompt for any agent<button class="small-btn opt-right" data-do="prompt">Copy</button></div>`,
    )
    return (
      heading('Lua providers') +
      `<div class="rows scripts-body">
    <p>Every provider is a .lua file in the providers folder. Enable only scripts you trust: they can run commands as you.</p>
    <div class="pair"><button class="small-btn" data-do="folder">${svg('folder')}Open folder</button><button class="small-btn" data-do="reload">${svg('refresh')}Reload</button></div>
    ${script}${built}${make}
   </div>` +
      footer('~/Library/Application Support/Faro/Providers')
    )
  }
  function folder() {
    return (
      heading('Providers folder') +
      `<div class="rows"><div class="note"><b>This is a demo folder.</b>
    <p>Try the Meadow example without opening files or running a command on your Mac.</p></div>
    <div class="pair"><a class="small-btn" href="/lua#first">Read the guide</a>
    <button class="small-btn" data-do="add">${state.script === 'empty' ? 'Add meadow.lua' : 'Back to Lua providers'}</button></div></div>` +
      footer('Preview only')
    )
  }

  const views = { usage, detail, settings, provider, scripts, folder, reset: confirmReset }
  let step = -1,
    saved
  const tour = [
    'The menu bar shows weekly usage for Claude Code and Codex. The red bar warns that Antigravity may run out early.',
    'Claude Code has used 19% of its five-hour allowance and 45% of its weekly one. The small ticks show an even pace.',
    'Turn on 5 hours in the Menu bar column. Faro can show the weekly and five-hour figures side by side.',
  ]
  function endTour(restore) {
    if (step < 0) return
    step = -1
    tip.hidden = true
    tip.innerHTML = ''
    if (restore) state = saved
  }
  function advanceTour() {
    if (step === -1) {
      saved = state
      state = initial()
    }
    open = true
    selected = 0
    recording = false
    stack.length = 1
    if (++step === tour.length) {
      endTour(true)
      render('back')
      return
    }
    if (step > 0) stack.push('detail')
    if (step > 1) stack.push('provider')
    render()
    tip.hidden = false
    tip.innerHTML = `<div><b>Menu tour · ${step + 1} of 3</b><button aria-label="End tour" data-exit>${svg('close')}</button></div>
     <p>${tour[step]}</p><button class="advance">${step === 2 ? 'Finish' : 'Next'} ${svg('arrow')}</button>`
    tip.querySelector('.advance').focus({ preventScroll: true })
  }
  document.querySelectorAll('[data-tour]').forEach(
    (b) =>
      (b.onclick = () => {
        endTour(true)
        advanceTour()
      }),
  )
  tip.addEventListener('click', (e) => {
    if (e.target.closest('[data-exit]')) {
      endTour(true)
      stack.length = 1
      render('back')
    } else if (e.target.closest('.advance')) advanceTour()
  })
  function render(focus) {
    const active = document.activeElement,
      key = active?.dataset.do,
      idx = active?.dataset.index
    const page = stack.at(-1),
      t = state.tools[selected]
    const pins = state.tools.filter((t) => slots(t, 'pin').length)
    trigger.innerHTML =
      pins
        .map(
          (t) =>
            `<span>${state.prefs.icons ? svg(t.icon) : ''}${slots(t, 'pin').map(percent).join(' / ')}</span>`,
        )
        .join('') || svg('gauge')
    trigger.setAttribute('aria-expanded', String(open))
    demo.classList.toggle('many-pins', pins.reduce((n, t) => n + slots(t, 'pin').length, 0) > 2)
    demo.querySelector('.clock').textContent =
      document.documentElement.dataset.theme === 'night' ? '21:24' : '09:24'
    demo.querySelector('.status').title = pins
      .map(
        (t) =>
          t.name +
          ' ' +
          slots(t, 'pin')
            .map((w) => percent(w) + ' ' + unit())
            .join(', '),
      )
      .join(' • ')
    panel.hidden = !open
    panel.classList.toggle('busy', busy)
    panel.dataset.view = open ? page : 'closed'
    const short = state.prefs.shortcut
    const keys = document.querySelectorAll('[data-toggle] .keys')
    keys.forEach((el) => {
      el.innerHTML = short
        ? Array.from(short.label)
            .map((k) => `<kbd>${k}</kbd>`)
            .join('')
        : ''
      el.setAttribute('aria-label', short?.label || '')
    })
    trigger.title = short ? 'Toggle Faro (' + short.label + ')' : 'Toggle Faro'
    if (!open) return
    const top = focus === 'keep' ? panel.querySelector('.rows')?.scrollTop : 0
    panel.innerHTML = views[page](t)
    const area = panel.querySelector('.rows')
    if (area) area.scrollTop = top || 0
    const target =
      focus === 'back'
        ? panel.querySelector('.back,.refresh')
        : focus === 'keep' && key
          ? [...panel.querySelectorAll('[data-do]')].find(
              (el) =>
                el.dataset.do === key &&
                el.dataset.index === idx &&
                el.dataset.slot === active.dataset.slot &&
                el.dataset.place === active.dataset.place,
            )
          : null
    target?.focus({ preventScroll: true })
  }
  function goBack() {
    recording = false
    if (stack.length > 1) {
      stack.pop()
      render('back')
    } else {
      open = false
      render()
      trigger.focus({ preventScroll: true })
    }
  }
  function toggleMenu() {
    endTour(false)
    recording = false
    if (stack.at(-1) === 'reset') stack.pop()
    open = !open
    render()
    if (!open) trigger.focus({ preventScroll: true })
  }
  trigger.addEventListener('click', toggleMenu)
  document.querySelectorAll('[data-toggle]').forEach((btn) => btn.addEventListener('click', toggleMenu))
  document.addEventListener('appearance', () => render())
  let refreshTimer
  function refresh() {
    busy = true
    clearTimeout(refreshTimer)
    refreshTimer = setTimeout(() => {
      busy = false
      state.fresh = true
      render('keep')
    }, 620)
  }
  panel.addEventListener('click', (e) => {
    const btn = e.target.closest('button[data-do]')
    if (!btn) return
    const act = btn.dataset.do
    const data = btn.dataset
    if (!['slot', 'mute'].includes(act)) endTour(false)
    if (act !== 'record') recording = false
    const { tools, prefs } = state,
      t = tools[selected]
    switch (act) {
      case 'back':
        goBack()
        return
      case 'quit':
        stack.length = 1
        toggleMenu()
        return
      case 'detail':
      case 'settings':
      case 'provider':
      case 'scripts':
      case 'folder':
      case 'reset':
        if (data.index !== undefined) selected = Number(data.index)
        stack.push(act)
        render('back')
        showPanel()
        return
      case 'refresh':
        refresh()
        break
      case 'Left':
      case 'Used':
        prefs.left = act === 'Left'
        break
      case 'colors':
      case 'icons':
      case 'alerts':
        prefs[act] = !prefs[act]
        if (act === 'alerts' && prefs.alerts) status('Preview only. No notifications will be sent.')
        break
      case 'record':
        recording = !recording
        break
      case 'clear':
        prefs.shortcut = null
        break
      case 'enable':
        tools[data.index].enabled = !tools[data.index].enabled
        break
      case 'mute':
        t.alerts = !t.alerts
        break
      case 'slot': {
        const place = data.place,
          n = Number(data.slot)
        t[place] = t[place].includes(n) ? t[place].filter((i) => i !== n) : [...t[place], n]
        break
      }
      case 'add':
        if (state.script === 'empty') {
          state.script = 'added'
          status('Sample added. Click Reload to review it.')
        }
        goBack()
        return
      case 'reload':
        if (state.script === 'added' || state.script === 'review') state.script = 'found'
        status(
          state.script === 'empty' ? 'No extra scripts. Use Open folder to try Meadow.' : 'Preview reloaded',
        )
        break
      case 'review':
        state.script = state.script === 'review' ? 'found' : 'review'
        break
      case 'trust':
        state.script = 'trusted'
        tools.push(tool('Meadow', 'sparkle', 'printf', [{ name: '5 hours', used: 34 }], 0, false, true))
        status('Meadow added to the sample overview')
        break
      case 'agent':
        status(`Preview only. In Faro, this opens Terminal with ${data.agent} and the faro-provider skill.`)
        return
      case 'prompt': {
        const name = state.toolName.trim() || 'a CLI I use (ask me which one)'
        navigator.clipboard
          ?.writeText(
            `Use the faro-provider skill to make a Faro provider for ${name}. Test it with Faro's check command before you finish.`,
          )
          .then(
            () => status('Prompt copied. Paste it into your coding agent in the providers folder.'),
            () => status('Copying needs clipboard access in this browser.'),
          )
        return
      }
      case 'disable':
        state.script = 'found'
        state.tools = tools.filter((t) => t.icon !== 'sparkle')
        selected = 0
        break
      case 'consume':
        t.credits = 0
        t.windows[1] = week(0, 0, '22. Dec')
        t.urgent = 0
        status('Sample reset complete. Your account is unchanged.')
        goBack()
        return
    }
    render('keep')
  })
  panel.addEventListener('input', (e) => {
    if (e.target.dataset.field === 'tool') state.toolName = e.target.value
  })
  panel.addEventListener('change', (e) => {
    if (e.target.dataset.pref === 'minutes') {
      state.prefs.minutes = Number(e.target.value)
      status('Preview interval changed. Checks are simulated.')
    }
    if (e.target.dataset.pref === 'alertAt') {
      state.prefs.alertAt = Number(e.target.value)
      if (state.prefs.alertAt) status('Preview only. No notifications will be sent.')
      render('keep')
    }
  })
  panel.addEventListener('contextmenu', (e) => {
    const row = e.target.closest('.mac-row')
    if (!row && !e.target.closest('.detail-block')) return
    e.preventDefault()
    endTour(false)
    if (row) selected = Number(row.dataset.index)
    stack.push('provider')
    render('back')
  })
  let drag = null
  function moveTo(from, to) {
    if (from === to || to < 0 || to >= state.tools.length) return
    state.tools.splice(to, 0, state.tools.splice(from, 1)[0])
    render()
    panel.querySelector(`[data-pos="${to}"] .tool-open`)?.focus({ preventScroll: true })
  }
  panel.addEventListener('dragstart', (e) => {
    const row = e.target.closest('[data-pos]')
    if (!row) return
    drag = Number(row.dataset.pos)
    e.dataTransfer.setData('text/plain', state.tools[drag].name)
    e.dataTransfer.effectAllowed = 'move'
  })
  panel.addEventListener('dragover', (e) => {
    if (drag === null) return
    const row = e.target.closest('[data-pos]')
    if (!row) return
    e.preventDefault()
    panel.querySelectorAll('[data-pos]').forEach((r) => r.classList.toggle('drop', r === row))
  })
  panel.addEventListener('drop', (e) => {
    const row = e.target.closest('[data-pos]')
    if (drag === null || !row) return
    e.preventDefault()
    moveTo(drag, Number(row.dataset.pos))
    drag = null
  })
  panel.addEventListener('dragend', () => {
    drag = null
    panel.querySelector('.drop')?.classList.remove('drop')
  })
  document.addEventListener('keydown', (e) => {
    const key = state.prefs.shortcut
    if (recording) {
      e.preventDefault()
      if (e.key === 'Escape') {
        recording = false
        render('keep')
        return
      }
      if (!(e.ctrlKey || e.altKey || e.metaKey) || !/^Key[A-Z]$|^Digit\d$|^Space$/.test(e.code)) return
      if (e.metaKey || (e.ctrlKey && /Key[WRLTN]/.test(e.code))) {
        status('Choose a shortcut available in the browser, such as ⌃⌥U.')
        return
      }
      state.prefs.shortcut = {
        code: e.code,
        ctrl: e.ctrlKey,
        alt: e.altKey,
        shift: e.shiftKey,
        meta: e.metaKey,
        label:
          (e.ctrlKey ? '⌃' : '') +
          (e.altKey ? '⌥' : '') +
          (e.shiftKey ? '⇧' : '') +
          (e.code === 'Space' ? '␣' : e.code.at(-1)),
      }
      recording = false
      render('keep')
      return
    }
    if (
      key &&
      key.ctrl === e.ctrlKey &&
      key.alt === e.altKey &&
      key.meta === e.metaKey &&
      key.shift === e.shiftKey &&
      e.code === key.code
    ) {
      e.preventDefault()
      toggleMenu()
      return
    }
    const row = e.target.closest?.('[data-pos]')
    if (row && e.altKey && ['ArrowUp', 'ArrowDown'].includes(e.key)) {
      e.preventDefault()
      const n = Number(row.dataset.pos)
      moveTo(n, n + (e.key === 'ArrowUp' ? -1 : 1))
      return
    }
    if (e.key === 'Escape' && step !== -1) {
      endTour(true)
      stack.length = 1
      render('back')
      return
    }
    if (
      e.key === 'Escape' &&
      open &&
      !document.querySelector('#site-nav.open') &&
      demo.getBoundingClientRect().bottom >= 0
    ) {
      if (!e.target.matches('select')) goBack()
    }
  })
  const view = new URLSearchParams(location.search).get('view')
  if (view === 'settings' || view === 'scripts') stack.push('settings')
  if (view === 'scripts' || view === 'detail') stack.push(view)
  render()
  if (view && !location.hash) requestAnimationFrame(showPanel)
  const slider = document.getElementById('amount')
  function simulate() {
    const left = Number(slider.value)
    const { severity, phrase } = forecast(left, 150, 300)
    const name = left + '% left'
    document.querySelector('.amount').textContent = name
    document.getElementById('forecast').textContent = phrase
    slider.setAttribute('aria-valuetext', name)
    slider.style.setProperty('--left', left + '%')
    slider
      .closest('.simulator')
      .style.setProperty('--meter', { green: '#26aa68', red: '#f25048', yellow: '#e5b800' }[severity])
  }
  slider.addEventListener('input', simulate)
  simulate()
})()

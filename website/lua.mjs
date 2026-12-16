import { i, providers, read } from './layout.mjs'
import { code, note, list, faq, documentPage } from './guide.mjs'
export function luaGuide() {
  const sections = [
    [
      'first',
      'Your first provider',
      `<p>Lua 5.4 comes with Faro. This first file uses the <code>printf</code> program included with macOS to print a fixed JSON object. You can try it without a provider account.</p>
 <a class="text-link" href="/?view=scripts#preview">Try adding Meadow in the preview ${i('next')}</a>
 ${code('meadow.lua', read('static/examples/meadow.lua'), 'meadow.lua')}
 <ol>
  <li>Download the file above, or copy it into a plain-text file named <code>meadow.lua</code>. In the browser preview you can use the built-in sample instead.</li>
  <li>Open Faro and click ${i('sliders')} <strong>Settings</strong>. Choose <strong>Lua providers</strong> at the bottom, then <strong>Open folder</strong>. Put the file directly in this folder. In the preview, click <strong>Add meadow.lua</strong>.</li>
  <li>Click <strong>Reload</strong>. Under <strong>Your scripts</strong>, choose <strong>Review</strong> next to Meadow. Use <strong>Show file</strong> to inspect the command and its arguments. Choose <strong>Trust and enable</strong> only if you understand them.</li>
  <li>Return to the overview. The file reports <strong>34% used</strong>, so the default view shows <strong>66% left</strong>. There’s no refill time in the sample, so the bar is gray.</li>
 </ol>
 <p>Try changing <code>34</code> to <code>80</code>. Save, reload and approve the edited file. You should now see <strong>20% left</strong>. Choose <strong>Disable</strong> when you’re done experimenting.</p>
 ${code('Providers folder', '~/Library/Application Support/Faro/Providers', '', 'text')}`,
    ],
    [
      'trust',
      'Review and trust',
      `${note('<strong>Read every script before enabling it.</strong> A provider can run a program as your user with arguments chosen by the author. Limit reads to the tool’s own read-only usage commands.')}
 <p>Faro inspects the file on reload without starting its CLI. A change to the script requires a new review. To revoke trust, go to <strong>Settings → Lua providers</strong> and choose <strong>Disable</strong>. To remove a script, move its file out of the folder and reload.</p>
 <p>The built-in providers are files in the same folder. Unchanged, they need no review, and new versions of Faro update them. If you edit one, it becomes yours: Faro stops updating it and asks you to review it. Delete one you don’t use. <strong>Restore</strong> under <strong>Built in</strong> puts deleted ones back.</p>
 <p>Each call runs in a fresh Lua state. You can’t share globals between checks. Faro leaves out <code>io</code>, <code>os</code>, <code>require</code> and the debug library. Keep sign-in in your CLI and secrets out of the script.</p>
 <p>Faro Dev uses <code>~/Library/Application Support/Faro Dev/Providers</code>. Use <strong>Open folder</strong> in the app you’re testing.</p>`,
    ],
    [
      'agent',
      'Build one with an agent',
      `<p>The providers folder includes the <code>faro-provider</code> skill. It gives Claude Code, Codex and other coding agents the provider contract, the built-in examples and the commands for testing a script. Faro writes the skill to <code>.claude/skills</code> and <code>.agents/skills</code> each time it starts.</p>
 <ol>
  <li>In <strong>Settings → Lua providers</strong>, go to <strong>Make your own</strong> and type the tool’s CLI name.</li>
  <li>Choose <strong>Start</strong> next to Claude Code or Codex. Terminal opens in the providers folder with the agent and a prompt. For another agent, choose <strong>Terminal</strong>, then paste the prompt from <strong>Copy</strong>.</li>
  <li>When the agent is done, choose <strong>Reload</strong>, then <strong>Review</strong> and <strong>Trust and enable</strong>.</li>
 </ol>
 <h3>Test a script</h3>
 <p>Faro’s own executable can test a provider without the menu. <code>parse</code> runs the parsers on saved output. <code>check</code> runs the real CLI the way Faro does. Each prints the limits Faro would show, or an error, as JSON.</p>
 ${code(
   'Terminal',
   `/Applications/Faro.app/Contents/MacOS/Faro parse my-tool.lua saved-output.txt
/Applications/Faro.app/Contents/MacOS/Faro check my-tool.lua`,
   '',
   'text',
 )}`,
    ],
    [
      'json',
      'Connect a CLI',
      `<p>First run the real usage command in Terminal and inspect its output. For example, suppose a tool named <code>my-assistant</code> prints the following object when you run <code>my-assistant usage --json</code>.</p>
 ${code('Example output', '{"session":34,"week":70,"weekly_reset":1800000000,"resets":1}', '', 'json')}
 <p>The numbers in this example are percentages used. The reset timestamp is in seconds since the Unix epoch. Replace the executable name and field names in this template to match your own CLI.</p>
 ${code('provider.lua', read('../Examples/provider.lua'), 'provider.lua')}
 <p>Faro launches the executable named by <code>cli</code> and passes each string in <code>args</code> as one argument. It captures the result, extracts a JSON object when possible, then asks each parser for its reading.</p>
 <p>Each parser receives <code>(text, json)</code>. The underscore in <code>function(_, json)</code> is an unused argument. If decoding fails, <code>json</code> is <code>nil</code>. Return <code>nil</code> for a missing reading. Zero means the CLI actually reported zero usage.</p>
 <h3>Convert remaining to used</h3>
 <p>If the CLI says 72% remains, return 28. Faro handles the user’s preferred display direction.</p>
 ${code(
   'Inside the provider table',
   `five_hour = function(_, json)
  if json and type(json.left) == "number" then
    return 100 - json.left
  end
end,`,
 )}
 <p>For a fraction remaining between 0 and 1, use <code>100 * (1 - json.remaining_fraction)</code>. Convert timestamps in milliseconds with <code>json.resetsAt / 1000</code>.</p>`,
      'Connect a command-line tool',
    ],
    [
      'fields',
      'Provider fields',
      `<p>Return a single Lua table. Use a unique provider ID and include a reading method. A normal provider needs at least one of <code>five_hour</code>, <code>weekly</code> or <code>windows</code>.</p>
 ${list([
   [
     '<code>id</code>',
     '1–48 lowercase letters, digits, underscores or hyphens. Start with a letter or digit. Keep it stable so existing preferences still apply.',
   ],
   ['<code>name</code>', 'The display name in the menu, 1–48 characters on one line.'],
   [
     '<code>icon</code>',
     'An SF Symbol name such as <code>leaf</code> or <code>sparkles</code>, or a built-in icon ID such as <code>openai</code>. No paths.',
   ],
   [
     '<code>cli</code>',
     'The executable name, such as <code>agy</code>, without a directory or arguments. Faro searches for the executable directly. Shell aliases and pipelines won’t run.',
   ],
   [
     '<code>read</code>',
     'A table describing a command. Set <code>args</code> for startup arguments. For a CLI that exits by itself this is usually all you need.',
   ],
   [
     '<code>usage</code>',
     'A function for an interactive terminal session. Can run without a <code>read</code> table. Return the screen for parsing, or a complete result.',
   ],
   [
     '<code>five_hour</code>',
     'Returns a number from 0 to 100 or a limit table. Faro supplies the ID <code>5h</code> and label <strong>5 hours</strong>.',
   ],
   [
     '<code>weekly</code>',
     'Same return format. Faro supplies <code>weekly</code> and <strong>Weekly</strong>.',
   ],
   [
     '<code>windows</code>',
     'Returns an array of extra limit tables with unique IDs and labels. Use this for other intervals and model groups.',
   ],
   [
     '<code>resets</code>',
     'Optional parser returning a count of available credits, optionally followed by a short description. Return <code>nil</code> when unknown.',
   ],
   [
     '<code>reset</code>',
     'Optional function that returns a separate invocation. Faro uses it only after the user confirms spending a real reset.',
   ],
 ])}`,
    ],
    [
      'windows',
      'Limits and timing',
      `<p>A simple parser can return <code>42</code> for 42% used. To include a refill, return a table such as <code>{ used = 42, reset = "Friday 9am" }</code>. Prefer <code>reset_at</code> when your CLI provides an exact timestamp.</p>
 ${code(
   'A custom window',
   `windows = function(_, json)
  if not json or type(json.day_used) ~= "number" then
    return {}
  end
  return {
    {
      id = "daily", label = "Daily",
      used = json.day_used,
      reset_at = json.day_reset,
      window = 86400
    }
  }
end,`,
 )}
 <p><code>window</code> is the full length in seconds. Faro uses five hours for <code>5h</code>, seven days for <code>weekly</code> and 30 days for <code>monthly</code> by default. Supply an explicit length for other windows. Pace also needs a readable refill time.</p>
 <p>Use a stable ID for each window. If <code>weekly</code> already returns a value, don’t repeat that ID in <code>windows</code>. A successful reading contains 1–32 limits. Keep IDs and labels within 64 characters and reset text within 120 characters.</p>`,
    ],
    [
      'interactive',
      'Interactive tools',
      `<p>When usage is a slash command inside a running CLI, put startup arguments in <code>read.args</code>. Use <code>usage</code> for the steps after launch. This pattern comes from the built-in Claude Code provider.</p>
 ${code(
   'Interactive fields',
   `read = {
  args = { "--safe-mode" },
  finish = { "% used", "% remaining" }
},
usage = function(terminal)
  terminal:slash("usage")
  terminal:waitForIdle()
  return terminal:screen()
end,
five_hour = function(text)
  return meter(section(text, "current session", "current week"))
end,`,
 )}
 ${list([
   [
     '<code>slash(name)</code>',
     'Pass the command name without a slash or arguments. Faro checks the CLI’s menu and input line before submitting it.',
   ],
   [
     '<code>waitForIdle(ms)</code>',
     'Wait for the new screen to settle. The default is 400 ms and the range is 50–5000 ms. If you specify <code>finish</code>, at least one phrase must appear in a new row.',
   ],
   [
     '<code>screen()</code>',
     'Return the settled text, waiting if necessary. Return this string from <code>usage</code> to feed the text parsers.',
   ],
   [
     '<code>section(text, start, stop)</code>',
     'Find a block using lowercase Lua patterns for its headings. The helper keeps the original text.',
   ],
   [
     '<code>meter(block)</code>',
     'Read a percentage and an optional reset phrase. The helper converts “left” and “remaining” to used. Pass <code>true</code> as a second argument if a bare percentage means remaining.',
   ],
 ])}
 <h3>Return a complete result</h3>
 <p>If <code>usage</code> builds its own result, the normal parsers are skipped. Return a table with a <code>limits</code> array. In this direct result use <code>resetAt</code>, the final field name. The <code>reset_at</code> spelling applies to parser returns.</p>
 ${code(
   'Inside usage',
   `return {
  limits = {
    { id = "5h", label = "5 hours", used = 34 }
  }
}`,
 )}
 <h3>Use fixed steps</h3>
 <p>For a fixed interaction, replace the <code>usage</code> function with <code>read.steps</code> and keep your parser. Include the leading slash in a command step and always specify <code>finish</code>.</p>
 ${code(
   'Fixed command',
   `read = {
  steps = { { command = "/usage" } },
  finish = { "% used", "% remaining" }
},`,
 )}
 <p>A step’s <code>when</code> list matches any of its phrases. Add <code>require</code> for a second required phrase. Key steps must have a <code>when</code> guard. The keys are <code>up</code>, <code>down</code>, <code>enter</code>, <code>tab</code> and <code>escape</code>.</p>`,
    ],
    [
      'rpc',
      'Line-based RPC',
      `<p>For a CLI that exchanges newline-delimited JSON messages, supply <code>read.rpc</code>. A request returns its decoded result. A notification sends a message without waiting for a reply. Pass parameters as a JSON object string.</p>
 ${code(
   'Illustrative protocol',
   `read = {
  args = { "serve" },
  rpc = function(terminal)
    terminal:notify("ready", "{}")
    return terminal:request("usage/read", "{}")
  end
},
weekly = function(_, json)
  if json then return json.week_used end
end,`,
 )}
 <p>Substitute your CLI’s actual methods and any required initialization. Pass the result of <code>read.rpc</code> to parsers by returning it as shown. Don’t combine RPC with <code>usage</code> or <code>steps</code>. See the <a href="#sources">Codex provider</a> for a complete example.</p>`,
    ],
    [
      'credits',
      'Reset credits',
      `<p>Keep reads free of side effects. A scheduled refill timestamp belongs on the limit. A count of reset credits belongs in <code>resets(text, json)</code>. Reporting a count by itself doesn’t enable spending.</p>
 <p>Only implement <code>reset()</code> when the service supports a real quota reset. Return a separate invocation with a nonempty <code>finish</code> list of unambiguous success phrases. Faro requires an available credit and user confirmation. With RPC, return an exact success string listed in <code>finish</code>.</p>
 ${note('Never put a reset command in <code>read</code> or <code>usage</code>. If a reset result is uncertain, check the CLI before attempting another one.')}`,
    ],
    [
      'sources',
      'Built-in examples',
      `<p>Open any file below to inspect or copy the actual provider. The same files are in your providers folder. To make your own version next to a built-in one, give it a new ID.</p>
 <div class="sources">${providers
   .map(
     ([
       id,
       n,
       icon,
       desc,
     ]) => `<details id="source-${id}"><summary>${i(icon)}${n}<span>${id}.lua</span>${i('next')}</summary>
 ${code(id + '.lua', read('../Sources/UsageCore/Providers/' + id + '.lua'), id + '.lua')}</details>`,
   )
   .join('')}</div>`,
    ],
    [
      'errors',
      'Troubleshooting',
      `<p>Start in <strong>Settings → Lua providers</strong>. For a script that loads but fails on refresh, click its row in the overview and compare the error with the CLI’s output in Terminal.</p>
 ${faq([
   [
     'The file doesn’t appear',
     'Use <strong>Open folder</strong> to check the location. Save a regular UTF-8 file ending in <code>.lua</code>, up to 64 KiB, directly inside the folder. Faro skips hidden files and rejects symbolic links. Reload after saving. To see what Faro makes of it, run <code>Faro check</code> from <a href="#agent">Test a script</a>.',
   ],
   [
     'Invalid Lua provider or duplicate ID',
     'Make sure the file returns one table, with commas between fields. Check the <a href="#fields">required fields</a> and choose an unused ID. Use a parser or return a complete result from <code>usage</code>.',
   ],
   [
     'The CLI is missing',
     'Use only the executable name in <code>cli</code>. Run the same command directly in Terminal. If you rely on an alias or shell function, find the actual executable and pass its arguments individually.',
   ],
   [
     'No plan limits reported',
     'Verify the keys in a real response, the percentage units and the active plan. The CLI must report a usable limit. If a number is a string, convert it with <code>tonumber</code> before returning it.',
   ],
   [
     'Invalid limits or no pace',
     'Check for duplicate IDs, missing labels and values outside 0–100. Verify timestamp units and the full window duration. A missing refill time can leave a valid bar gray.',
   ],
   [
     'A check times out',
     'Each invocation has 15 seconds, a 1 MiB output budget and at most 12 operations. Check the CLI for sign-in or folder prompts and confirm that your finish phrases match new output. Lua also has an 8 MiB memory limit and an instruction budget.',
   ],
 ])}`,
    ],
  ]
  return documentPage(
    '/lua',
    'Write a Lua provider',
    'Teach Faro how to read a new tool. A provider names the command to run and turns its output into the limits you see in the menu.',
    sections,
  )
}

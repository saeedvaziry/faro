#!/bin/sh
# Offline PTY fixtures. Install copies named claude, codex, grok, agy, opencode and copilot.
set -eu
[ -t 0 ] && [ -t 1 ] && [ -t 2 ] || exit 1
expect() {
  expected=$(printf '%b' "$1")
  received=$(dd bs=1 count="${#expected}" 2>/dev/null)
  [ "$received" = "$expected" ] || exit 1
}
usage_menu() {
  stty raw -echo
  printf 'Welcome\r\n%s' "$1"
  expect '/'
  if [ "$2" = filter ]; then
    printf '\033[2J\033[H%s/\r\n  /agents    Agents\r\n  /help    Help' "$1"
    expect usag
    printf '\033[2J\033[H%s/usag\r\n  /usage    Plan limits' "$1"
    expect e
  else
    printf '\033[2J\033[H%s/\r\n  /usage    Plan limits' "$1"
    expect usage
  fi
  printf '\033[2J\033[H%s/usage\r\n  /usage    Plan limits' "$1"
  expect '\r'
  printf '\033[2J\033[H'
}
case "${0##*/}" in
  claude)
    [ "$*" = --safe-mode ] || exit 1
    usage_menu 'λ ' filter
    printf 'Current session\r\n███ 34%% used\r\nResets 3:30pm (US/Pacific)\r\nCurrent week (all models)\r\n█████ 58%% used\r\nResets Fri 9am (US/Pacific)\r\n'
    ;;
  codex)
    [ "$*" = app-server ] || exit 1
    IFS= read -r line
    case "$line" in *'"method":"initialize"'*'"explicitGatewayOauth":true'*) ;; *) exit 1 ;; esac
    printf '%s\n' '{"id":"1","result":{"userAgent":"offline"}}'
    IFS= read -r line
    [ "$line" = '{"method":"initialized"}' ] || exit 1
    IFS= read -r line
    case "$line" in *'"method":"account/gatewayOAuth/read"'*) ;; *) exit 1 ;; esac
    printf '%s\n' '{"id":"2","result":{"required":false,"status":null}}'
    IFS= read -r line
    case "$line" in *'"method":"account/rateLimits/read"'*'"excludeResetCreditDetails":true'*) ;; *) exit 1 ;; esac
    printf '%s\n' '{"method":"account/rateLimits/updated","params":{}}' '{"id":"other","result":{}}'
    printf '%s' '{"id":"3","result":{"rateLimits":{"primary":{"windowDurationMins":300,"usedPercent":72,"resetsAt":1797379200},'
    printf '%s\n' '"secondary":{"windowDurationMins":10080,"usedPercent":41,"resetsAt":1797811200}},"rateLimitResetCredits":{"availableCount":2}}}'
    ;;
  grok)
    [ "$#" = 0 ] || exit 1
    usage_menu '' direct
    printf 'Weekly limit (SuperGrok)\r\n████░░ 24%%\r\nResets: Dec 19, 00:00\r\n'
    ;;
  agy)
    [ "$*" = 'usage --json' ] || exit 1
    printf '%s\n' '{"command":{"data":{"groups":[{"name":"Gemini Models","buckets":[{"window":"5h","remaining_fraction":0.87,"reset_time":"2026-12-15T20:20:00Z"},{"window":"weekly","remaining_fraction":0.56,"reset_time":"2026-12-20T05:30:00Z"}]}]}}}'
    ;;
  opencode)
    [ "$*" = 'api experimental.usage.limits' ] || exit 1
    printf '%s\n' '{"data":{"go":{"rolling":{"percent":61,"resetsAt":1797379200000},"weekly":{"percent":85,"resetsAt":1797811200000},"monthly":{"percent":48,"resetsAt":1798329600000}}}}'
    ;;
  copilot)
    [ "$#" = 0 ] || exit 1
    usage_menu 'Input: ' direct
    printf 'Session  ███░░ 46%% used • resets in 2 hours\r\nWeekly   ██░░░ 19%% used • resets on Dec 21\r\nPlan     ███░░ 39%% used • resets in 16 days\r\n'
    ;;
  *) exit 1 ;;
esac

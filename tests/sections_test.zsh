#!/bin/zsh
# Behaviour tests for scripts/lib/sections.sh: groups of settings that run one by one,
# where a failure ends its own group but not the ones after it.
#
# The groups here only print, so the tests write nothing and change no setting.
#
# Usage: zsh tests/sections_test.zsh [repository root]

emulate -L zsh

readonly ROOT="${1:-${0:A:h:h}}"
typeset -i pass=0 fail=0

ok() { pass+=1; print -r -- "  ok   $1" }
ng() { fail+=1; print -r -- "  FAIL $1"; [[ -n "$2" ]] && print -r -- "         $2" }

# expect <label> <expected> <actual>
expect() {
  if [[ "$2" == "$3" ]]; then ok "$1"; else ng "$1" "期待: ${(q+)2} / 実際: ${(q+)3}"; fi
}

typeset -gA _MSG
_MSG[sections_failed]="failed: %s"
source "$ROOT/scripts/lib/sections.sh" 2>/dev/null

# Stand-ins for groups of settings.
works() { print works-1; print works-2 }
breaks_midway() { print breaks-1; false; print breaks-2 }
tolerates() { false || true; print tolerates-1 }
ends_false() { print ends-1; [[ a == b ]] }
changes_state() { LEAKED=yes; cd /; print changes-1 }

# lines <line...>: the given lines joined the way the output is compared.
lines() { print -rl -- "$@" }

# under_errexit <commands>: what a script that uses `set -e`, as system_config.sh does, prints.
under_errexit() {
  ( set -e; eval "$1" ) 2>&1
}

print -r -- "[run_section: まとまりを 1 つずつ実行する]"
if (( ! $+functions[run_section] || ! $+functions[report_failed_sections] )); then
  ng "scripts/lib/sections.sh から関数を読み込める"
else
  ok "scripts/lib/sections.sh から関数を読み込める"

  expect "成功するまとまりは最後まで実行される" "$(lines '==> A' works-1 works-2 'end')" \
    "$(under_errexit 'run_section A works; print end')"
  expect "失敗したまとまりは失敗した所で止まり、次のまとまりは実行される" \
    "$(lines '==> A' works-1 works-2 '==> B' breaks-1 '==> C' works-1 works-2 'end')" \
    "$(under_errexit 'run_section A works; run_section B breaks_midway; run_section C works; print end')"
  expect "|| true で受けた失敗は失敗に数えない" "$(lines '==> A' tolerates-1 'failed=')" \
    "$(under_errexit 'run_section A tolerates; print "failed=${(j:,:)FAILED_SECTIONS}"')"
  expect "最後のコマンドが失敗で終わるまとまりは失敗に数える" "$(lines '==> A' ends-1 'failed=A')" \
    "$(under_errexit 'run_section A ends_false; print "failed=${(j:,:)FAILED_SECTIONS}"')"
  expect "まとまりの中の変数やフォルダの変更は外に漏れない" "$(lines '==> A' changes-1 "leaked=unset dir=$PWD")" \
    "$(under_errexit 'run_section A changes_state; print "leaked=${LEAKED-unset} dir=$PWD"')"

  print -r -- $'\n'"[report_failed_sections: 失敗したまとまりを最後に知らせる]"
  expect "失敗が無ければ何も出さず、成功を返す" "status=0" \
    "$(under_errexit 'run_section A works >/dev/null; report_failed_sections && print status=0')"
  expect "失敗したまとまりの名前を、実行した順に並べて知らせる" "$(lines 'failed: Dock, Sleep settings' 'status=1')" \
    "$(under_errexit 'run_section Finder works >/dev/null; run_section Dock breaks_midway >/dev/null; run_section "Sleep settings" ends_false >/dev/null; report_failed_sections || print status=1')"
fi

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

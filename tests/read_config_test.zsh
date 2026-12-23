#!/bin/zsh
# Behaviour tests for read_config in scripts/lib/common.sh.
#
# Reads config.ini.example as its sample, never the real config.ini, and writes nothing.
#
# Usage: zsh tests/read_config_test.zsh [repository root]

emulate -L zsh

readonly ROOT="${1:-${0:A:h:h}}"
typeset -i pass=0 fail=0

ok() { pass+=1; print -r -- "  ok   $1" }
ng() { fail+=1; print -r -- "  FAIL $1"; [[ -n "$2" ]] && print -r -- "         $2" }

# expect <label> <expected> <actual>
expect() {
  if [[ "$2" == "$3" ]]; then ok "$1"; else ng "$1" "期待: ${(q+)2} / 実際: ${(q+)3}"; fi
}

source "$ROOT/scripts/lib/common.sh" 2>/dev/null
# common.sh points CONFIG_FILE at the real config.ini; the tests read the template instead.
CONFIG_FILE="$ROOT/config.ini.example"

print -r -- "[read_config: config.ini.example を見本にして]"
if (( ! $+functions[read_config] )); then
  ng "scripts/lib/common.sh から read_config を読み込める"
else
  ok "scripts/lib/common.sh から read_config を読み込める"

  expect "[name] の値を読める" "MyMac" "$(read_config name computer_name)"
  expect "別のキーと前方一致しても取り違えない（local_hostname と hostname）" "MyMac" "$(read_config name local_hostname)"
  expect "[options] の値を読める" "off" "$(read_config options sharing)"
  expect "[options] の 2 つ目の値を読める" "off" "$(read_config options never_sleep)"

  print -r -- $'\n'"[read_config: 見つからない場合は空]"
  expect "無いキーは空" "" "$(read_config name no_such_key)"
  expect "無いセクションは空" "" "$(read_config no_such_section computer_name)"
  expect "キー名の途中までは一致としない" "" "$(read_config name host)"
  expect "後ろのセクションにあるキーを拾わない" "" "$(read_config name sharing)"
  expect "前のセクションにあるキーを拾わない" "" "$(read_config options hostname)"
fi

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

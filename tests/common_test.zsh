#!/bin/zsh
# Behaviour tests for scripts/lib/common.sh: read_config and use_homebrew.
#
# Reads config.ini.example as its sample, never the real config.ini, and writes nothing.
# use_homebrew is checked with `brew shellenv`, which only prints settings.
#
# Usage: zsh tests/common_test.zsh [repository root]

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

print -r -- $'\n'"[use_homebrew: Homebrew のコマンドを PATH に入れる]"
if (( ! $+functions[use_homebrew] )); then
  ng "scripts/lib/common.sh から use_homebrew を読み込める"
else
  ok "scripts/lib/common.sh から use_homebrew を読み込める"

  expect "Homebrew が無ければ何も変えず、成功を返す" "/usr/bin:/bin status=0" \
    "$(PATH=/usr/bin:/bin; BREW_BIN=/nonexistent/brew; use_homebrew; print -r -- "$PATH status=$?")"
  if [[ -x "$BREW_BIN" ]]; then
    expect "Homebrew があれば、その bin が PATH の先頭に入る" "${BREW_BIN:h}" \
      "$(PATH=/usr/bin:/bin; use_homebrew; print -r -- "${path[1]}")"
    # zsh itself starts with a couple of aliases, so the count is compared with the one before the call
    expect "対話用の設定（別名や noclobber）は持ち込まない" "added aliases=0 noclobber=off" \
      "$(PATH=/usr/bin:/bin; integer before=${#aliases}; use_homebrew; print -r -- "added aliases=$(( ${#aliases} - before )) noclobber=${options[noclobber]}")"
  else
    ok "Homebrew があれば、その bin が PATH の先頭に入る（この Mac に Homebrew が無いので確認していない）"
  fi
fi

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

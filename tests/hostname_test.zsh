#!/bin/zsh
# Behaviour tests for scripts/lib/hostname.sh: the default host name made from a
# computer name, and the checks config.sh applies before it saves a host name.
#
# Pure functions on strings: the tests write nothing and change no setting.
#
# Usage: zsh tests/hostname_test.zsh [repository root]

emulate -L zsh

readonly ROOT="${1:-${0:A:h:h}}"
typeset -i pass=0 fail=0

ok() { pass+=1; print -r -- "  ok   $1" }
ng() { fail+=1; print -r -- "  FAIL $1"; [[ -n "$2" ]] && print -r -- "         $2" }

# expect <label> <expected> <actual>
expect() {
  if [[ "$2" == "$3" ]]; then ok "$1"; else ng "$1" "期待: ${(q+)2} / 実際: ${(q+)3}"; fi
}

# accepts <function> <value> / rejects <function> <value>
accepts() { if "$1" "$2"; then ok "$1 は「$2」を通す"; else ng "$1 は「$2」を通す"; fi }
rejects() { if "$1" "$2"; then ng "$1 は「$2」を断る"; else ok "$1 は「$2」を断る"; fi }

source "$ROOT/scripts/lib/hostname.sh" 2>/dev/null

print -r -- "[hostname_default: コンピュータ名から初期値を作る]"
if (( ! $+functions[hostname_default] || ! $+functions[is_hostname] || ! $+functions[is_local_hostname] )); then
  ng "scripts/lib/hostname.sh から関数を読み込める"
else
  ok "scripts/lib/hostname.sh から関数を読み込める"

  expect "小文字にして空白をハイフンにする" "test-mac" "$(hostname_default "Test Mac")"
  expect "アポストロフィを捨てる" "taros-macbook-pro" "$(hostname_default "Taro's MacBook Pro")"
  expect "日本語を捨てて、残った部分を使う" "mac" "$(hostname_default "書斎のMac")"
  expect "日本語だけなら空になる" "" "$(hostname_default "書斎")"
  expect "全角の英字も捨てる" "" "$(hostname_default "Ｍａｃ")"
  expect "記号とピリオドを捨てる" "mymac-2" "$(hostname_default "My_Mac. (2)")"
  expect "アクセント付きの文字を捨てる" "caf-mac" "$(hostname_default "Café Mac")"
  expect "前後のハイフンを残さない" "mac" "$(hostname_default " - Mac - ")"
  expect "作った初期値はローカルホスト名として通る" "ok" "$(is_local_hostname "$(hostname_default "Taro's MacBook Pro")" && print ok)"

  print -r -- $'\n'"[is_local_hostname: 英数字とハイフンだけの 1 語]"
  for value in test-mac Mac1 a 9; do accepts is_local_hostname "$value"; done
  accepts is_local_hostname "${(l:63::a:)}"
  for value in "" "my mac" my_mac -mac mac- my.mac 書斎 Ｍａｃ café $'mac\n'; do rejects is_local_hostname "$value"; done
  rejects is_local_hostname "${(l:64::a:)}"

  print -r -- $'\n'"[is_hostname: 上の語をピリオドでつないだもの]"
  for value in test-mac mac.local a.b.c Mac1.example.com; do accepts is_hostname "$value"; done
  for value in "" .mac mac. a..b "my mac.local" 書斎.local my_mac.local -mac.local; do rejects is_hostname "$value"; done
fi

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

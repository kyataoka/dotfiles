#!/bin/zsh
# Behaviour tests for scripts/lib/confirm.sh.
#
# Answers are fed through a pipe, so the tests need no terminal, write nothing and
# run none of the setup scripts.
#
# Usage: zsh tests/confirm_test.zsh [repository root]

emulate -L zsh

readonly ROOT="${1:-${0:A:h:h}}"
readonly HINT="<hint>"
typeset -i pass=0 fail=0

ok() { pass+=1; print -r -- "  ok   $1" }
ng() { fail+=1; print -r -- "  FAIL $1"; [[ -n "$2" ]] && print -r -- "         $2" }

# expect <label> <expected> <actual>
expect() {
  if [[ "$2" == "$3" ]]; then ok "$1"; else ng "$1" "期待: ${(q+)2} / 実際: ${(q+)3}"; fi
}

typeset -gA _MSG
_MSG[confirm_hint]="$HINT"
source "$ROOT/scripts/lib/confirm.sh" 2>/dev/null

# transcript <input> <number of questions>: one line per question ("yes" or "no"), with the
# hints printed in between, then what a following line-read receives ("rest=...").
# head bounds the output, so a confirm that never stops asking ends the test instead of hanging it.
transcript() {
  print -rn -- "$1" | {
    repeat $2; do
      if confirm "question? "; then print -r -- yes; else print -r -- no; fi
    done
    IFS= read -r rest
    print -r -- "rest=$rest"
  } 2>/dev/null | head -c 2000
}

# lines <line...>: the given lines joined the way transcript prints them.
lines() { print -rl -- "$@" }

print -r -- "[confirm: 答えの読み取り]"
if (( ! $+functions[confirm] )); then
  ng "scripts/lib/confirm.sh から confirm を読み込める"
else
  ok "scripts/lib/confirm.sh から confirm を読み込める"

  for answer in y Y yes YES Yes ｙ Ｙ; do
    expect "「$answer」は はい" "$(lines yes rest=)" "$(transcript "$answer"$'\n' 1)"
  done
  for answer in n N no NO ｎ Ｎ; do
    expect "「$answer」は いいえ" "$(lines no rest=)" "$(transcript "$answer"$'\n' 1)"
  done
  expect "前後の空白は無視する" "$(lines yes rest=)" "$(transcript $'  y \n' 1)"

  print -r -- $'\n'"[confirm: y / n 以外]"
  expect "Enter だけなら案内を出して聞き直す" "$(lines $HINT yes rest=)" "$(transcript $'\ny\n' 1)"
  expect "y / n 以外なら案内を出して聞き直す" "$(lines $HINT $HINT no rest=)" "$(transcript $'maybe\nyy\nn\n' 1)"
  expect "入力が尽きたら いいえ として終わる" "$(lines no rest=)" "$(transcript '' 1)"
  expect "聞き直しの途中で入力が尽きても終わる" "$(lines $HINT no rest=)" "$(transcript $'x\n' 1)"

  print -r -- $'\n'"[confirm: 次の入力に何も残さない]"
  expect "続けて 2 回聞くと、それぞれ 1 行ずつ読む" "$(lines yes no rest=)" "$(transcript $'y\nn\n' 2)"
  expect "y のあとの Enter が次の質問の答えにならない" "$(lines yes yes rest=)" "$(transcript $'y\ny\n' 2)"
  expect "答えの次の行は、次の読み取りにそのまま渡る" "$(lines yes 'rest=My Mac')" "$(transcript $'y\nMy Mac\n' 1)"
fi

print -r -- $'\n'"結果: ok $pass / FAIL $fail"
(( fail == 0 ))

#!/bin/zsh

# Yes/no questions, answered with a whole line: y or n, then Enter.
# source して confirm 関数を利用する。事前に messages.sh が source されている前提
#
# `read -q` takes a single key and leaves the Enter that usually follows in the
# terminal's input queue, where it answers the next question (or confirms the first
# page of the package selection). Reading the whole line leaves nothing behind.

# confirm <prompt>
# 戻り値: 0=はい, 1=いいえ（入力が尽きた場合も 1）。y / n 以外は聞き直す
confirm() {
  local answer
  while true; do
    read -r "answer?$1" || return 1
    case "$answer" in
      y|Y|yes|YES|Yes|ｙ|Ｙ) return 0 ;;
      n|N|no|NO|No|ｎ|Ｎ) return 1 ;;
    esac
    print -r -- "${_MSG[confirm_hint]}"
  done
}

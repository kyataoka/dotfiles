#!/bin/zsh

# 設定のまとまり（関数）を 1 つずつ独立に実行する。source して利用する
# 事前に messages.sh が source されている前提
#
# set -e の下でコマンドを順に並べると、1 つの失敗でそれより後ろが全部実行されない。
# run_section はまとまりごとにサブシェルで実行する。失敗したまとまりは失敗したコマンドで止まり、
# 次のまとまりは実行される。失敗したまとまりの名前は FAILED_SECTIONS に残る

typeset -ga FAILED_SECTIONS=()

# run_section <名前> <関数>
run_section() {
  # 呼び出し側の set -e を、この関数の中だけ外す。サブシェルを `( … ) || …` の形で受けると、
  # サブシェルの中でも失敗が無視されて、まとまりが最後まで実行されてしまう
  setopt local_options no_err_exit
  local name="$1" function_name="$2"
  print -r -- "==> $name"
  ( set -e; "$function_name" )
  if (( $? != 0 )); then
    FAILED_SECTIONS+=("$name")
  fi
}

# report_failed_sections
# 戻り値: 0=失敗なし, 1=失敗あり（失敗したまとまりの名前を、実行した順に表示する）
report_failed_sections() {
  (( ${#FAILED_SECTIONS} == 0 )) && return 0
  printf "${_MSG[sections_failed]}\n" "${(j:, :)FAILED_SECTIONS}"
  return 1
}

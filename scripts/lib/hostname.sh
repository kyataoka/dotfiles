#!/bin/zsh

# ホスト名の初期値と検証。source して利用する
#
# ローカルホスト名に使えるのは英数字とハイフンだけで、ほかの文字を含む値を
# scutil --set LocalHostName に渡すと system_config.sh がそこで止まる。
# config.sh が保存する前にここで確かめる

# hostname_default <コンピュータ名>
# ホスト名にもローカルホスト名にも使える初期値を出力する
# （小文字にし、空白をハイフンに変え、英数字とハイフン以外を捨てる。何も残らなければ空）
hostname_default() {
  # C ロケールにすると日本語などは 1 バイトずつ「英数字以外」として捨てられる
  local LC_ALL=C
  local name="${1:l}"
  name="${name// /-}"
  name="${name//[^a-z0-9-]/}"
  while [[ "$name" == -* ]]; do name="${name#-}"; done
  while [[ "$name" == *- ]]; do name="${name%-}"; done
  print -r -- "$name"
}

# is_local_hostname <名前>
# 戻り値: 0=英数字とハイフンだけの 1 語（先頭と末尾は英数字、63 文字まで）
is_local_hostname() {
  local LC_ALL=C
  [[ "$1" =~ '^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$' ]] && (( ${#1} <= 63 ))
}

# is_hostname <名前>
# 戻り値: 0=上の形の語を 1 つ以上、ピリオドでつないだもの
is_hostname() {
  local label
  [[ -n "$1" && "$1" != .* && "$1" != *. && "$1" != *..* ]] || return 1
  for label in "${(@s:.:)1}"; do
    is_local_hostname "$label" || return 1
  done
}

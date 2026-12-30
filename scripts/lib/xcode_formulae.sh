#!/bin/zsh

# Xcode 本体が無いと導入に失敗する formula を、Xcode が入るまで待たせる。source して利用する
# 事前に common.sh・messages.sh・confirm.sh が source されている前提
#
# Xcode は Apple ID の入力が要るので手順の最後に入れる。その前の brew.sh では飛ばして名前を
# BREW_AFTER_XCODE_FILE に書き留め、xcode.sh が Xcode のあとに入れる

XCODE_FORMULAE=(swiftlint meta/fb/idb-companion)

# has_xcode
# 戻り値: 0=Xcode 本体が選択されている, 1=無い（Command Line Tools だけ）
has_xcode() {
  [[ "$(xcode-select -p 2>/dev/null)" == *.app/Contents/Developer ]]
}

# defer_xcode_formulae
# Xcode が無ければ、選ばれている XCODE_FORMULAE を brew bundle の「飛ばす指定」に加え、書き留める
defer_xcode_formulae() {
  rm -f "$BREW_AFTER_XCODE_FILE"
  if has_xcode; then return 0; fi
  local -a skipped deferred
  skipped=(${=HOMEBREW_BUNDLE_BREW_SKIP})
  deferred=(${XCODE_FORMULAE:|skipped})
  if (( ${#deferred} == 0 )); then return 0; fi
  print -rl -- $deferred >| "$BREW_AFTER_XCODE_FILE"
  export HOMEBREW_BUNDLE_BREW_SKIP="${(j: :)${(@)skipped}} ${(j: :)deferred}"
  HOMEBREW_BUNDLE_BREW_SKIP="${HOMEBREW_BUNDLE_BREW_SKIP# }"
  printf "${_MSG[xcode_formulae_deferred]}\n" "${(j: :)deferred}"
}

# install_xcode_formulae
# 書き留めた formula を、Brewfile の行（trusted などのオプション付き）のまま brew bundle で入れる。
# 戻り値: 0=完了・対象なし・Xcode がまだ無い・失敗後に続行, 1=失敗して続行を断られた
install_xcode_formulae() {
  if [[ ! -f "$BREW_AFTER_XCODE_FILE" ]]; then return 0; fi
  local -a names=(${(f)"$(<"$BREW_AFTER_XCODE_FILE")"})
  if ! has_xcode; then
    printf "${_MSG[xcode_formulae_waiting]}\n" "${(j: :)names}"
    return 0
  fi
  local name lines=""
  for name in $names; do
    lines+="$(grep -F "brew \"$name\"" "$BREWFILE")"$'\n'
  done
  if print -rn -- "$lines" | brew bundle --verbose --file=-; then
    rm -f "$BREW_AFTER_XCODE_FILE"
    return 0
  fi
  echo "${_MSG[brew_bundle_failed]}"
  if ! confirm "${_MSG[continue_prompt]}"; then return 1; fi
}

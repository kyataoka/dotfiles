#!/bin/zsh

# パッケージ選択の結果を、brew bundle の「飛ばす指定」（HOMEBREW_BUNDLE_*_SKIP）として
# config.sh から brew.sh へ渡す。source して利用する
#
# 受け渡しの形は 3 行: 「brew 名前…」「cask 名前…」「mas ID…」（空白区切り。無ければ種類名だけ）
# App Store アプリは名前に空白が入り、空白区切りの指定では書けないので ID で渡す

# brew_skip_lines
# 次の配列から、外された項目を 3 行で出力する:
#   brew_items / selected_brew、cask_items / selected_cask、
#   mas_items / selected_mas、mas_ids（アプリ名 → ID の連想配列）
brew_skip_lines() {
  local -a skipped_brew skipped_cask skipped_mas_ids
  local item
  # ${a:|b}（a にあって b に無い要素）は、引用符の中に書くと配列が 1 つの文字列に連結されて効かない
  skipped_brew=(${brew_items:|selected_brew})
  skipped_cask=(${cask_items:|selected_cask})
  for item in "${(@)mas_items:|selected_mas}"; do
    skipped_mas_ids+=("${mas_ids[$item]}")
  done
  print -r -- "brew ${(j: :)skipped_brew}"
  print -r -- "cask ${(j: :)skipped_cask}"
  print -r -- "mas ${(j: :)skipped_mas_ids}"
}

# brew_skip_export
# 標準入力から上の 3 行を読み、brew bundle が見る環境変数に入れる
brew_skip_export() {
  local kind names
  while read -r kind names; do
    case "$kind" in
      brew) export HOMEBREW_BUNDLE_BREW_SKIP="$names" ;;
      cask) export HOMEBREW_BUNDLE_CASK_SKIP="$names" ;;
      mas) export HOMEBREW_BUNDLE_MAS_SKIP="$names" ;;
    esac
  done
}

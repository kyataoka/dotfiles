#!/bin/zsh

# 既存のファイルを退避してからリンクを張る。source して利用する
# 事前に common.sh と messages.sh が source されている前提

# Files that get replaced by a link are kept here (backup/ is ignored by git)
BACKUP_DIR="$ROOT_DIR/backup/dotfiles_$(date +%Y%m%d%H%M%S)"

# link <file> <destination>
# ln -sf would replace a file that is already there without a trace, and ln -s stops when one
# is there. A regular file or folder is moved to BACKUP_DIR first. An existing link is simply
# replaced: what it points to stays where it is.
link() {
  local file="$1" destination="$2"
  if [[ -e "$destination" && ! -L "$destination" ]]; then
    # The place below the home folder is kept: several apps have a file called settings.json
    local kept="$BACKUP_DIR/${destination#$HOME/}"
    mkdir -p "${kept:h}"
    mv "$destination" "$kept"
    printf "${_MSG[backed_up]}\n" "$destination" "$kept"
  fi
  ln -sf "$file" "$destination"
}

# link_prezto_runcoms
# Prezto の runcoms（zshrc・zprofile など）を、ホームの .zshrc・.zprofile などへリンクする。
# 既にリンクになっているものは触らない（link.sh がこのリポジトリのファイルへ張り替えたものと、
# 前回の実行で張ったもの）。通常のファイルがあれば退避してからリンクする
link_prezto_runcoms() {
  setopt local_options extended_glob
  local rcfile destination
  for rcfile in "${ZDOTDIR:-$HOME}"/.zprezto/runcoms/^README.md(.N); do
    destination="${ZDOTDIR:-$HOME}/.${rcfile:t}"
    if [[ ! -L "$destination" ]]; then
      link "$rcfile" "$destination"
    fi
  done
}

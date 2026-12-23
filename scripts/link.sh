#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"

# Files that get replaced by a link are kept here (backup/ is ignored by git)
BACKUP_DIR="$ROOT_DIR/backup/dotfiles_$(date +%Y%m%d%H%M%S)"

# link <file> <destination>
# ln -sf would replace a file that is already there without a trace, so a regular file or
# folder is moved to BACKUP_DIR first. An existing link is simply replaced: what it points
# to stays where it is.
link() {
  local file="$1" destination="$2"
  if [[ -e "$destination" && ! -L "$destination" ]]; then
    mkdir -p "$BACKUP_DIR"
    mv "$destination" "$BACKUP_DIR/"
    printf "${_MSG[backed_up]}\n" "$destination" "$BACKUP_DIR"
  fi
  ln -sf "$file" "$destination"
}

link "$ROOT_DIR"/files/vim/vimrc ~/.vimrc
link "$ROOT_DIR"/files/tmux/tmux.conf ~/.tmux.conf
link "$ROOT_DIR"/files/zsh/zshrc ~/.zshrc
link "$ROOT_DIR"/files/zsh/zpreztorc ~/.zpreztorc
link "$ROOT_DIR"/files/git/gitconfig ~/.gitconfig
link "$ROOT_DIR"/files/git/gitignore ~/.gitignore
mkdir -p ~/.config/mise
link "$ROOT_DIR"/files/mise/config.toml ~/.config/mise/config.toml

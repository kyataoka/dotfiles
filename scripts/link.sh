#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/backup_link.sh"

# link (scripts/lib/backup_link.sh) moves a file that is already there to backup/ before linking
link "$ROOT_DIR"/files/vim/vimrc ~/.vimrc
link "$ROOT_DIR"/files/tmux/tmux.conf ~/.tmux.conf
link "$ROOT_DIR"/files/zsh/zshrc ~/.zshrc
link "$ROOT_DIR"/files/zsh/zpreztorc ~/.zpreztorc
link "$ROOT_DIR"/files/git/gitconfig ~/.gitconfig
link "$ROOT_DIR"/files/git/gitignore ~/.gitignore
mkdir -p ~/.config/mise
link "$ROOT_DIR"/files/mise/config.toml ~/.config/mise/config.toml

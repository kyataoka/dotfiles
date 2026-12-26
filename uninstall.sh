#!/bin/zsh

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/scripts/lib/messages.sh"
source "$SCRIPT_DIR/scripts/lib/confirm.sh"

# Nothing below can be undone, so nothing runs before this answer
echo "${_MSG[uninstall_warning]}"
if ! confirm "${_MSG[uninstall_prompt]}"; then
  echo "${_MSG[exit]}"
  exit 1
fi

source ~/.zshrc || true

# Keep a list of the Homebrew packages before they are removed
brew bundle dump \
	--formula \
	--cask \
	--tap \
	--mas \
	--force \
	--file="$SCRIPT_DIR/backup/Brewfile_backup_$(date +%Y%m%d%H%M%S)"

# Uninstall Mac App Store apps
# mas is a Homebrew formula, so this comes before Homebrew is emptied. Uninstalling needs root.
mas_app_ids=($(mas list | awk '{print $1}'))
for id in $mas_app_ids; do
	sudo mas uninstall $id
done

# Uninstall Homebrew packages and dependencies
brew uninstall --ignore-dependencies $(brew list)

# Remove global npm packages
npm ls -gp --depth=0 | awk -F/ '/node_modules/ && !/\/npm$/ {print $NF}' | xargs npm -g rm

# Remove Homebrew and related files
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/uninstall.sh)"

# Remove other configuration files, and the runtimes installed through mise
# (Rust keeps its toolchains and packages in ~/.rustup and ~/.cargo)
rm -rf ~/.tmux.conf \
	~/.vimrc \
	~/.zprezto \
	~/.zlogin \
	~/.zlogout \
	~/.zpreztorc \
	~/.zprofile \
	~/.zshenv \
	~/.zshrc \
	~/.gitconfig \
	~/.gitignore \
	~/.config/mise/config.toml \
	~/.config/cmux/cmux.json \
	~/.config/zed/settings.json \
	~/.config/ccstatusline/settings.json \
	~/.local/share/mise \
	~/.local/state/mise \
	~/Library/Caches/mise \
	~/.rustup \
	~/.cargo

#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/confirm.sh"

source ~/.zshrc || true

# mise is missing when it was left out of the package selection or failed to install
if ! command -v mise &> /dev/null; then
  echo "${_MSG[mise_missing]}"
  exit 0
fi

# Install the tools listed in ~/.config/mise/config.toml (linked from files/mise/config.toml)
if ! mise install; then
  echo "${_MSG[mise_install_failed]}"
  if ! confirm "${_MSG[continue_prompt]}"; then
    exit 1
  fi
fi

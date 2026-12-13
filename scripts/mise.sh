#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"

source ~/.zshrc || true

# Install the tools listed in ~/.config/mise/config.toml (linked from files/mise/config.toml)
mise install

#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/confirm.sh"
source "$ROOT_DIR/scripts/lib/xcode.sh"

source ~/.zshrc || true

# Install Xcode with xcodes when it was asked for in config.sh ([options] xcode = on)
install_xcode

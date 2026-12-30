#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/confirm.sh"
source "$ROOT_DIR/scripts/lib/xcode.sh"
source "$ROOT_DIR/scripts/lib/xcode_formulae.sh"

use_homebrew

# Install Xcode with xcodes when it was asked for in config.sh ([options] xcode = on)
install_xcode

# Install the formulae that brew.sh left out because they need Xcode
install_xcode_formulae

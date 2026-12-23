#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/confirm.sh"
source "$ROOT_DIR/scripts/lib/brew_skip.sh"

source ~/.zshrc || true

brew update

# Packages left out in the selection screen are passed to brew bundle as its own skip lists,
# so the Brewfile is used as it is (tap lines and lines with options stay in effect)
if [[ -f "$BREW_SKIP_FILE" ]]; then
  brew_skip_export < "$BREW_SKIP_FILE"
fi

brew_exit=0
brew bundle --verbose --file="$BREWFILE" || brew_exit=$?

if [[ $brew_exit -ne 0 ]]; then
  echo "${_MSG[brew_bundle_failed]}"
  brew bundle check --verbose --file="$BREWFILE" || true
  if ! confirm "${_MSG[continue_prompt]}"; then
    exit 1
  fi
fi

rm -f "$BREW_SKIP_FILE"

# Accept Xcode license with agreement
sudo xcodebuild -license accept || true

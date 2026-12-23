#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/confirm.sh"

source ~/.zshrc || true

brew update

brewfile="$BREWFILE"
if [[ -f "$SELECTED_BREWFILE" ]]; then
  brewfile="$SELECTED_BREWFILE"
fi

brew_exit=0
brew bundle --verbose --file="$brewfile" || brew_exit=$?

if [[ $brew_exit -ne 0 ]]; then
  echo "${_MSG[brew_bundle_failed]}"
  brew bundle check --verbose --file="$brewfile" || true
  if ! confirm "${_MSG[continue_prompt]}"; then
    exit 1
  fi
fi

if [[ "$brewfile" == "$SELECTED_BREWFILE" ]]; then
  rm -f "$SELECTED_BREWFILE"
fi

# Accept Xcode license with agreement
sudo xcodebuild -license accept || true

#!/bin/zsh
set -e
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BREWFILE="$ROOT_DIR/files/brew/Brewfile"

brew update
brew bundle dump \
  --formula \
  --cask \
  --tap \
  --mas \
  --force \
  --file="$BREWFILE"

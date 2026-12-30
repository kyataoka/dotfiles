#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/backup_link.sh"

# Install Xcode command line tools
xcode-select --install || true
# The command above only opens the installer and returns. git, which the steps below use,
# does not work until the tools are in place.
if ! xcode-select -p &> /dev/null; then
  echo "${_MSG[clt_waiting]}"
  until xcode-select -p &> /dev/null; do
    sleep 5
  done
fi

# When a full Xcode is already selected (a Mac that was set up before), git refuses to run
# until its license is accepted. On a new Mac there is no Xcode yet and this does nothing;
# xcode.sh installs it at the end.
sudo xcodebuild -license accept || true

# Install Rosetta 2 for Apple Silicon
if [ "$(uname -m)" = "arm64" ]; then
  softwareupdate --install-rosetta --agree-to-license
fi

# Install Prezto
if [ ! -d "${ZDOTDIR:-$HOME}/.zprezto" ]; then
  git clone --recursive https://github.com/sorin-ionescu/prezto.git "${ZDOTDIR:-$HOME}/.zprezto"
fi
# Prezto's modules are git submodules. When an earlier run was interrupted while cloning, the folder
# exists but some of them are missing; this fetches what is missing and does nothing otherwise.
git -C "${ZDOTDIR:-$HOME}/.zprezto" submodule update --init --recursive
# Link Prezto's runcoms (.zshrc, .zprofile, ...) into the home folder. A plain `ln -s` stops when
# such a file is already there (another app may have created ~/.zprofile), and a second run would
# then skip the rest; this backs the file up, and completes the links on every run.
link_prezto_runcoms

# Install Homebrew
if ! command -v brew &> /dev/null; then
  yes "" | /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  # Nothing is appended to ~/.zprofile: it is a link into the Prezto checkout, whose own zprofile
  # already puts Homebrew's bin and sbin at the front of PATH (after that, `brew shellenv` prints nothing).
fi

# Set up Homebrew environment
eval "$(/opt/homebrew/bin/brew shellenv)"

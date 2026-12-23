#!/bin/zsh
ROOT_DIR=$(cd "$(dirname "$0")" && pwd)
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/confirm.sh"

# Check Terminal Full Disk Access permission
if ! plutil -lint /Library/Preferences/com.apple.TimeMachine.plist &>/dev/null; then
  open "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
  echo "${_MSG[terminal_fda_guide]}"
  exit 1
fi

# Ask user to sync iCloud Drive
open "x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings:icloud"
if ! confirm "${_MSG[icloud_sync]}"; then
  echo "${_MSG[exit]}"
  exit 1
fi

# Function to run scripts and handle errors
run_script() {
  local script_path="$1"
  if ! "$ROOT_DIR/scripts/$script_path"; then
    printf "${_MSG[failed_to_run]}\n" "$script_path"
    exit 1
  fi
}

# Check if sudo is available
sudo -v || { echo "${_MSG[sudo_failed]}"; exit 1; }

SUDOERS_TMP="/etc/sudoers.d/dotfiles_nopasswd"

# Cleanup on exit
cleanup() {
  # A second Ctrl-C must not stop the removal below; sudo and rm inherit the ignored signals
  trap '' INT TERM HUP
  if [[ -n "$SUDO_PID" ]]; then
    kill "$SUDO_PID" 2>/dev/null
  fi
  if [ -f "$SUDOERS_TMP" ]; then
    sudo rm -f "$SUDOERS_TMP"
    echo "${_MSG[nopasswd_removed]}"
  fi
}
# Armed before the sudoers file can exist. zsh skips the EXIT trap when Ctrl-C or kill
# ends the script, so both become a normal exit (closing the window already runs it).
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# A run that was killed outright (kill -9, power loss) leaves the file behind
if [ -f "$SUDOERS_TMP" ]; then
  sudo rm -f "$SUDOERS_TMP"
  echo "${_MSG[nopasswd_stale_removed]}"
fi

# Ask user to skip password prompts during setup
if confirm "${_MSG[nopasswd_prompt]}"; then
  # The rule expires on its own, so a file that outlives this script stops working.
  # It is checked as a draft first: a broken file in /etc/sudoers.d disables sudo itself.
  sudoers_draft=$(mktemp)
  echo "$USER ALL=(ALL) NOTAFTER=$(date -u -v+24H +%Y%m%d%H%M%SZ) NOPASSWD: ALL" > "$sudoers_draft"
  if visudo -c -q -f "$sudoers_draft" && sudo install -m 0440 -o root -g wheel "$sudoers_draft" "$SUDOERS_TMP"; then
    echo "${_MSG[nopasswd_enabled]}"
  else
    echo "${_MSG[nopasswd_failed]}"
  fi
  rm -f "$sudoers_draft"
fi

# Start sudo keep-alive in the background
# -n: non-interactive (never prompt), avoids blocking in background
# kill -0 "$$": exit loop when parent script finishes
while true; do sudo -n true; sleep 30; kill -0 "$$" || exit; done 2>/dev/null &
SUDO_PID=$!

# Keep system awake in the background
caffeinate -dim -w $SUDO_PID &

# List of scripts to be run
scripts=(
  "init.sh"
  "config.sh"
  "link.sh"
  "brew.sh"
  "mise.sh"
  "system_config.sh"
  "xcode.sh"
)

# Run each script in the list
for script in "${scripts[@]}"; do
  run_script "$script"
done

# Ask user to restart the system
if confirm "${_MSG[restart_prompt]}"; then
  cleanup
  sudo reboot
fi

#!/bin/zsh

# macOS の権限の確認。source して利用する

# Files that can only be opened with Full Disk Access. The first one, the database where macOS
# keeps the permissions of the user, is the one expected on every Mac; the second one is the file
# this check used on its own before, which may be missing on a Mac that never set up Time Machine.
typeset -ga FULL_DISK_ACCESS_PROBES=(
  "$HOME/Library/Application Support/com.apple.TCC/TCC.db"
  "/Library/Preferences/com.apple.TimeMachine.plist"
)

# has_full_disk_access [確認に使うファイル...]
# 戻り値: 0=どれか 1 つでも開ける（フルディスクアクセスがある）, 1=どれも開けない
has_full_disk_access() {
  local -a probes=("$@")
  (( ${#probes} )) || probes=("${FULL_DISK_ACCESS_PROBES[@]}")
  local probe
  for probe in "${probes[@]}"; do
    if { : < "$probe" } 2>/dev/null; then
      return 0
    fi
  done
  return 1
}

# open_full_disk_access_settings
# 設定アプリの「プライバシーとセキュリティ > フルディスクアクセス」を開く。
# macOS 27.3 以降は、その 1 つ手前の「システムとアプリの保護の上書き」を開く
open_full_disk_access_settings() {
  local pane="x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"
  local page="Privacy_AllFiles"
  # On 27.3.1 Full Disk Access sits inside "System & App Protection Override" and Privacy_AllFiles
  # no longer opens anything. Privacy_Accessibility opens that page (27.2.1 still has the old layout).
  autoload -Uz is-at-least
  if is-at-least 27.3 "$(sw_vers -productVersion)"; then
    page="Privacy_Accessibility"
  fi
  # A single open stopped at Privacy & Security. System Settings may drop the page name while it
  # is still starting, so it is opened first and sent to the page once it is up.
  open "$pane"
  sleep 3
  open "$pane?$page"
}
